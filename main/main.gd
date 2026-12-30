extends Node2D
## Window, scale, light and input. Any key or click quits the program.
## On a touch screen without a mouse, a finger scares the spider and "back" quits.
## There, a tap with two fingers changes the light, because a phone cannot pass switches.
##
## Switches, with or without "--" before them:
##   --evening             dim, warm lamp: weak shadow, the screen shines through a little
##   --night               dark room: backlit by the screen, no shadow
## Test switches:
##   --fps                 shows the frame rate
##   --large               four times the size
##   --state=<name>        sit, probe, creep, run or flee
##   --capture=<folder>    saves a contact sheet on a light background and quits

const Gait := preload("res://spider/gait.gd")
const Behavior := preload("res://spider/behavior.gd")
const Spider := preload("res://spider/body.gd")

enum Mode { DAY, EVENING, NIGHT }

## Phones reach this only with the OpenGL renderer, see project.godot. With Vulkan, a Mali-G57
## stops at 90.
const MAX_FPS := 120
const IDLE_FPS := 30
const GRACE_SECONDS := 1.0
const SUPERSAMPLING := 2
## Above this pixel density, as on phones, supersampling costs a lot and shows no difference.
const FINE_DPI := 300
## Pixels per mm of the shadow above FINE_DPI. The shadow shader reads many pixels for each pixel
## that it draws: at the full density of a phone, the shadow takes more than half of the frame time.
const COARSE_SHADOW := 4.0
## Edge length of the view around the spider: stretched legs and shadow reach 35 mm.
const VIEW_MM := 76.0
## Hairs and penumbra around the leg joints, and the half length of the body.
const EDGE_MM := 2.8
const BODY_MM := 14.0
## Shadow offset per mm of height. The light comes from the top left.
const SHADOW_OFFSET := Vector2(0.38, -0.55)

## Light per mode: day, evening, night.
const LAMP_ENERGY: Array[float] = [2.45, 0.6, 0.0]
const LAMP_COLOR: Array[Color] = [Color(1.0, 0.97, 0.92), Color(1.0, 0.88, 0.74), Color.BLACK]
const AMBIENT_ENERGY: Array[float] = [0.45, 0.06, 0.0]
const AMBIENT_COLOR: Array[Color] = [Color(0.85, 0.9, 1.0), Color(1.0, 0.92, 0.84), Color.BLACK]
## How much of the screen light that the spider reflects is visible. It adds to the lamp: with
## more of both, the evening spider looks brighter than by day.
const BACKLIGHT: Array[float] = [0.0, 0.55, 1.0]
## Shadow opacity per unit of light energy: a weaker light casts a weaker shadow.
const SHADOW_PER_LIGHT := 0.10
const LIGHT_FILE := "user://light.cfg"
const RECORD_FRAMES := 10
const RECORD_COLUMNS := 5
const RECORD_STEP := 1.0 / 60.0

var _behavior: Behavior
var _gait := Gait.new()
var _spider := Spider.new()
var _pixels_per_mm := 4.2
var _view_pixels := 384
var _supersampling := SUPERSAMPLING
var _fine := false
var _body_view: SubViewport
var _shadow_view: SubViewport
var _cameras: Array[Camera3D] = []
## Holds all views and sprites, so that _change_light() can replace them.
var _stage: Node2D
var _body_sprite: Sprite2D
var _shadow_sprite: Sprite2D
var _label: Label

var _age := 0.0
var _mode := Mode.DAY
var _show_fps := false
var _zoom := 1.0
var _forced := -1
var _record_folder := ""


func _ready() -> void:
	_load_light()
	_read_arguments()
	if _record_folder != "":
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = Vector2i(1500, 1000) if _zoom > 1.0 else Vector2i(900, 600)
	elif OS.get_name() == "macOS":
		_cover_screen()
	get_window().grab_focus()
	# Only draws when something moves.
	OS.low_processor_usage_mode = _record_folder == ""

	# The pixel density gives the real-life size. Implausible values are clamped.
	var dpi := clampf(_screen_dpi(), 72.0, 600.0)
	_pixels_per_mm = dpi / 25.4 * _zoom
	_fine = dpi > FINE_DPI
	if _fine:
		_supersampling = 1
	_view_pixels = ceili(VIEW_MM * _pixels_per_mm * 0.5) * 2
	_build_views()

	_behavior = Behavior.new(Vector2(get_window().size) / _pixels_per_mm)
	_behavior.forced = _forced
	if _forced >= 0 or _record_folder != "":
		_behavior.start_inside()
	if _record_folder != "":
		_record()


func _process(delta: float) -> void:
	_age += delta
	if _record_folder == "":
		# The spider must not jump after a hitch.
		_advance(minf(delta, 0.05))
	if _show_fps and Engine.get_process_frames() % 30 == 0:
		_label.text = "%d fps, %s, %.0f mm/s" % [Engine.get_frames_per_second(),
				Behavior.State.keys()[_behavior.state], _behavior.speed]
		print(_label.text)


func _input(event: InputEvent) -> void:
	if _record_folder != "":
		return
	if event is InputEventMouseMotion:
		_behavior.pointer_moved(_to_mm(event.position), event.velocity.length() / _pixels_per_mm)
	elif event is InputEventScreenTouch and event.pressed and event.index == 1:
		_change_light()
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		_behavior.pointer_moved(_to_mm(event.position), 0.0)
	elif event.is_pressed() and _age > GRACE_SECONDS:
		get_tree().quit()


func _load_light() -> void:
	var file := ConfigFile.new()
	if OS.has_feature("mobile") and file.load(LIGHT_FILE) == OK:
		_mode = clampi(file.get_value("light", "mode", Mode.DAY), Mode.DAY, Mode.NIGHT) as Mode


## Day, evening, night, and day again. The next start uses the same light.
func _change_light() -> void:
	_mode = (_mode + 1) % Mode.size() as Mode
	_body_view.remove_child(_spider)
	_stage.queue_free()
	_cameras.clear()
	_build_views()
	var file := ConfigFile.new()
	file.set_value("light", "mode", _mode)
	file.save(LIGHT_FILE)


## Android rounds the density that Godot returns to a step such as 480, and the user can change it
## in the settings. The real one is only in the text form of the display metrics, because Godot
## cannot read the fields of a Java object.
func _screen_dpi() -> float:
	var dpi := float(DisplayServer.screen_get_dpi(get_window().current_screen))
	if not Engine.has_singleton("AndroidRuntime"):
		return dpi
	var activity: Object = Engine.get_singleton("AndroidRuntime").getActivity()
	var metrics: String = activity.getResources().getDisplayMetrics().toString()
	var found := RegEx.create_from_string("xdpi=([0-9.]+)").search(metrics)
	var real := found.get_string(1).to_float() if found else 0.0
	# Some devices report nonsense.
	return real if real > dpi * 0.5 and real < dpi * 2.0 else dpi


## Full screen on macOS moves the window to an empty space of its own, without the other windows.
func _cover_screen() -> void:
	var window := get_window()
	var screen := window.current_screen
	window.position = DisplayServer.screen_get_position(screen)
	window.size = DisplayServer.screen_get_size(screen)


func _advance(delta: float) -> void:
	_behavior.step(delta)
	if _behavior.relocated:
		_behavior.relocated = false
		_gait.place(_behavior.position, _behavior.heading)
	var seen := _behavior.is_visible()
	_body_sprite.visible = seen
	# A glowing screen shows no shadow in a dark room.
	_shadow_sprite.visible = seen and LAMP_ENERGY[_mode] > 0.0
	if not seen:
		Engine.max_fps = IDLE_FPS
		return
	_gait.probe_amount = _behavior.probe_amount
	_gait.step(delta, _behavior.position, _behavior.heading, _behavior.speed, _behavior.omega)
	_spider.update_pose(_gait, _behavior.omega, delta)
	var still := _gait.is_settled() and absf(_behavior.speed) < 0.1 and absf(_behavior.omega) < 0.01
	Engine.max_fps = IDLE_FPS if still else MAX_FPS

	# The view snaps to whole pixels, otherwise the hairs shimmer.
	var pixel := _to_pixels(_behavior.position).round()
	var center := _to_mm(pixel)
	for camera in _cameras:
		camera.position = Vector3(center.x, center.y, 50.0)
	_body_sprite.position = pixel
	_shadow_sprite.position = pixel
	_crop_sprites()


## Draws only the part of the views that the spider covers. On a phone, empty pixels cost time too.
func _crop_sprites() -> void:
	var low := Vector2.ONE * -BODY_MM
	var high := Vector2.ONE * BODY_MM
	for leg in _gait.legs:
		for joint: Vector3 in leg.points:
			var point := Vector2(joint.x, joint.y) - _behavior.position
			var shadow := point + SHADOW_OFFSET * maxf(joint.z, 0.0)
			low = low.min(point).min(shadow)
			high = high.max(point).max(shadow)
	var covered := Rect2(low.x, -high.y, high.x - low.x, high.y - low.y).grow(EDGE_MM)
	for sprite: Sprite2D in [_body_sprite, _shadow_sprite]:
		var size := sprite.texture.get_size()
		var density := _pixels_per_mm / sprite.scale.x
		var region := Rect2(covered.position * density + size * 0.5, covered.size * density)
		region = region.intersection(Rect2(Vector2.ZERO, size))
		sprite.region_rect = Rect2(region.position.floor(), region.size.ceil())
		sprite.offset = sprite.region_rect.position - size * 0.5


func _to_pixels(point: Vector2) -> Vector2:
	return Vector2(point.x * _pixels_per_mm, get_window().size.y - point.y * _pixels_per_mm)


func _to_mm(pixel: Vector2) -> Vector2:
	return Vector2(pixel.x, get_window().size.y - pixel.y) / _pixels_per_mm


func _build_views() -> void:
	_stage = Node2D.new()
	add_child(_stage)
	var shadow_scaling := minf(COARSE_SHADOW / _pixels_per_mm, 1.0) if _fine else 1.0
	_shadow_view = _make_view(shadow_scaling, Spider.LAYER_SHADOW)
	var body_layers := Spider.LAYER_BODY | Spider.LAYER_LAMP
	if _mode == Mode.NIGHT:
		body_layers |= Spider.LAYER_BACKLIGHT
	_body_view = _make_view(_supersampling, body_layers)
	# At night the body view already holds the backlight. Only the evening needs both pictures.
	var backlight_view := _body_view
	if _mode == Mode.EVENING:
		# On a fine screen, half the density shows no difference, and a phone gets more frames.
		var backlight_scaling := 0.5 if _fine else float(_supersampling)
		backlight_view = _make_view(backlight_scaling, Spider.LAYER_BODY | Spider.LAYER_BACKLIGHT)
	var world := World3D.new()
	_body_view.world_3d = world
	_shadow_view.world_3d = world
	backlight_view.world_3d = world
	_body_view.add_child(_spider)
	_spider.set_light(SHADOW_OFFSET)

	var light := DirectionalLight3D.new()
	_body_view.add_child(light)
	light.look_at_from_position(Vector3.ZERO, Vector3(SHADOW_OFFSET.x, SHADOW_OFFSET.y, -1.0))
	light.light_energy = LAMP_ENERGY[_mode]
	light.light_color = LAMP_COLOR[_mode]
	light.light_angular_distance = 3.0
	light.layers = Spider.LAYER_LAMP
	light.shadow_enabled = true
	light.visible = LAMP_ENERGY[_mode] > 0.0
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 80.0

	_shadow_sprite = _make_sprite(_shadow_view, "res://main/shadow.gdshader", 1.0)
	_shadow_sprite.material.set_shader_parameter("pixels_per_mm", _shadow_view.size.x / _cameras[0].size)
	_shadow_sprite.material.set_shader_parameter("strength", LAMP_ENERGY[_mode] * SHADOW_PER_LIGHT)
	if _fine:
		_shadow_sprite = _soften_in_view(_shadow_sprite)
	_body_sprite = _make_sprite(_body_view, "res://main/composite.gdshader", 1.0 / _supersampling)
	_body_sprite.material.set_shader_parameter("lamp", LAMP_ENERGY[_mode] > 0.0)
	_body_sprite.material.set_shader_parameter("backlight", BACKLIGHT[_mode])
	if BACKLIGHT[_mode] > 0.0:
		_body_sprite.material.set_shader_parameter("backlight_view", backlight_view.get_texture())
	if _show_fps:
		_label = Label.new()
		_label.position = Vector2(20, 60)
		_stage.add_child(_label)


## Moves the shadow shader into a small view of its own. Returns a sprite that enlarges the result.
func _soften_in_view(shadow: Sprite2D) -> Sprite2D:
	shadow.region_enabled = false
	var view := SubViewport.new()
	view.size = _shadow_view.size
	view.transparent_bg = true
	view.disable_3d = true
	_stage.add_child(view)
	shadow.reparent(view, false)
	# Godot draws inner views first. Side by side, the shadow would be one frame late.
	_shadow_view.reparent(view)
	var sprite := _make_sprite(view, "", float(_view_pixels) / view.size.x)
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	sprite.material = material
	return sprite


func _make_view(scaling: float, layer: int) -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i.ONE * ceili(_view_pixels * scaling)
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_8X if scaling > 1.0 else Viewport.MSAA_4X
	# Also draws while hidden at first, so the first appearance does not stutter.
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().create_timer(GRACE_SECONDS).timeout.connect(
			view.set.bind("render_target_update_mode", SubViewport.UPDATE_WHEN_VISIBLE))
	_stage.add_child(view)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT_COLOR[_mode]
	environment.ambient_light_energy = AMBIENT_ENERGY[_mode]
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _view_pixels / _pixels_per_mm
	camera.near = 1.0
	camera.far = 80.0
	camera.cull_mask = layer
	camera.environment = environment
	view.add_child(camera)
	camera.current = true
	_cameras.append(camera)
	return view


func _make_sprite(view: SubViewport, shader: String, factor: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = view.get_texture()
	sprite.scale = Vector2.ONE * factor
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# See _crop_sprites().
	sprite.region_enabled = true
	sprite.centered = false
	if shader != "":
		var material := ShaderMaterial.new()
		material.shader = load(shader)
		sprite.material = material
	_stage.add_child(sprite)
	return sprite


func _read_arguments() -> void:
	# Without "--", Godot mixes in switches of its own. An unknown one is not an error there.
	for argument in OS.get_cmdline_args():
		_read_argument(argument)
	for argument in OS.get_cmdline_user_args():
		if not _read_argument(argument):
			push_error("Unknown switch: " + argument)


## Returns false if the switch is unknown.
func _read_argument(argument: String) -> bool:
	if argument == "--evening":
		_mode = Mode.EVENING
	elif argument == "--night":
		_mode = Mode.NIGHT
	elif argument == "--fps":
		_show_fps = true
	elif argument == "--large":
		_zoom = 4.0
	elif argument.begins_with("--capture="):
		_record_folder = argument.trim_prefix("--capture=")
	elif argument.begins_with("--state="):
		var state_name := argument.trim_prefix("--state=")
		if Behavior.NAMES.has(state_name):
			_forced = Behavior.NAMES[state_name]
		else:
			push_error("--state expects: " + ", ".join(Behavior.NAMES.keys()))
	else:
		return false
	return true


## Uses a fixed time step and lays the frames side by side on a light grey background.
func _record() -> void:
	var count := 1 if _zoom > 1.0 else RECORD_FRAMES
	var columns := mini(count, RECORD_COLUMNS)
	var cell := Vector2i.ONE * mini(_view_pixels, get_window().size.y)
	var sheet := Image.create_empty(cell.x * columns, cell.y * ceili(float(count) / columns), false, Image.FORMAT_RGBA8)
	for i in 110:
		_advance(RECORD_STEP)
	for n in count:
		for i in 3:
			_advance(RECORD_STEP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		var corner := Vector2i(_body_sprite.position) - cell / 2
		sheet.blit_rect(image, Rect2i(corner, cell), Vector2i(n % columns, n / columns) * cell)
	var data := sheet.get_data()
	for p in range(0, data.size(), 4):
		var rest := 255 - data[p + 3]
		if rest > 0:
			for c in 3:
				data[p + c] = mini(data[p + c] + rest * 232 / 255, 255)
			data[p + 3] = 255
	Image.create_from_data(sheet.get_width(), sheet.get_height(), false, Image.FORMAT_RGBA8, data) \
			.save_png(_record_folder.path_join("sheet.png"))
	get_tree().quit()
