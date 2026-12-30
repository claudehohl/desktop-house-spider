# Architecture

A life-size spider walks over your open windows, and its look, its gait and its hairs all come from code.

[Behaviour](#it-sits-for-a-long-time-then-it-sprints) ·
[Escape](#before-it-flees-it-examines-32-targets) ·
[Gait](#two-groups-of-four-legs-take-turns) ·
[Leg](#hip-and-foot-are-fixed-the-rest-is-calculated) ·
[Body](#rings-become-skin-and-hairs-grow-on-the-skin) ·
[Shadow](#sharp-at-the-foot-soft-further-up) ·
[Light](#at-night-it-is-a-hole-in-the-light) ·
[Operation](#rest-costs-almost-nothing) ·
[Files](#five-scripts-five-shaders)

## From the pointer to the pixel

![One frame: the behaviour decides, the gait moves the legs, two cameras and two shaders make the picture](img/overview.svg)

The behaviour moves the body, and the gait finds the feet and joints that fit this movement. Both calculate in millimetres and know nothing about the picture. The pixel density of the screen then gives the real-life size. The cameras follow the spider and only see a square of 92 × 92 mm, so the rest of the screen costs almost nothing.

Code: [`main.gd`](../main/main.gd)

## It sits for a long time, then it sprints

![States of the spider, and its speed over 26 seconds](img/behaviour.svg)

Each action ends in `SIT`. When the time there is over, the spider rolls the dice for the next action. The changes are abrupt on purpose, because real house spiders move like this: a sprint gets to 300 mm/s in less than a tenth of a second.

Code: [`behavior.gd`](../spider/behavior.gd)

## Before it flees, it examines 32 targets

![The pointer comes close, the spider compares random targets and runs to the best one](img/escape.svg)

The spider picks random targets, roughly away from the pointer. A target gets points for its distance from the pointer, and the path to it counts four times as much. Thus the spider does not run through the pointer if there is a better way out of a corner. If the pointer follows, the spider selects a new target.

Code: [`behavior.gd`](../spider/behavior.gd), `_flee()`

## Two groups of four legs take turns

![Walking spider from above, with the step pattern of its eight legs](img/gait.svg)

The step pattern advances with the distance, not with the time, so faster runs have faster steps. A foot lands where it will be correct in the middle of the next stance. After that nothing moves it, so the spider does not seem to slide. Small offsets in each group make the gait look natural.

Code: [`gait.gd`](../spider/gait.gd)

## Hip and foot are fixed, the rest is calculated

![Side view of a leg: the knee sinks as the hip moves away from the foot](img/leg.svg)

The gait only knows where the hip and the foot are. The distance between them sets the angles of the short segments at both ends. A triangle remains in the middle, which leaves only one position for the knee. The plane of each leg is slightly tilted, so the legs look curved from above.

Code: [`gait.gd`](../spider/gait.gd), `_solve()`

## Rings become skin, and hairs grow on the skin

![The abdomen: rings, skin, hairs and the flat shadow copy](img/body.svg)

At the start, the program builds each of the 70 parts like this, with 20,582 hairs in total. After that the meshes do not change, and each frame only moves the parts. There are no texture files: a shader calculates the pattern of the skin from noise.

Code: [`body.gd`](../spider/body.gd), [`chitin.gdshader`](../spider/chitin.gdshader), [`hair.gdshader`](../spider/hair.gdshader)

## Sharp at the foot, soft further up

![A leg at different heights and its shadow, from the side and from above](img/shadow.svg)

The shadow must fall on the windows below, and these are not part of the 3D world. For this reason a second camera records a copy of the spider, pressed flat along the light. The colour of this copy holds the height above the screen. For each pixel, a shader takes samples in a circle that grows with this height.

Code: [`shadow_caster.gdshader`](../spider/shadow_caster.gdshader), [`shadow.gdshader`](../main/shadow.gdshader)

## At night it is a hole in the light

![Three layers by day, in the evening and at night: desktop, shadow and body](img/light.svg)

In a dark room, only the screen gives light, and it comes from behind the spider. The spider is then black, and it is slightly transparent where it reflects this light, mostly at the rim. Thus the window behind it shines through in its real colours. The evening mixes both: a dim, warm lamp, and a part of the screen light from a third camera.

Code: [`main.gd`](../main/main.gd), [`backlight.gdshaderinc`](../spider/backlight.gdshaderinc), [`composite.gdshader`](../main/composite.gdshader)

## Rest costs almost nothing

| Value | Meaning |
|---|---|
| 120 frames/s | at most, while something moves |
| 30 frames/s | when all feet are down and the spider does not turn |
| 0.05 s | longest time step, so the spider does not jump after a hitch |
| 1.2 s | until the spider first runs in from the edge. After that it stays on the screen. |
| 1.0 s | grace period. After it, a key or a click quits the program. |

These switches come after `--`, for example `godot --path . -- --fps`:

| Switch | Effect |
|---|---|
| `--evening` | dim, warm lamp with a weak shadow |
| `--night` | dark room, no shadow |
| `--fps` | shows the frame rate, the state and the speed |
| `--large` | four times the size |
| `--state=<name>` | repeats `sit`, `probe`, `creep`, `run` or `flee` |
| `--capture=<folder>` | saves `sheet.png` with 10 pictures and quits. With `--large` it is one picture. |

The test runs without a window. It simulates 200 s with 120 steps per second, and a pointer comes close every 20 s. It counts feet that slide, legs that stretch too far and feet outside the screen. It prints the numbers but does not judge them.

Code: [`main.gd`](../main/main.gd), [`test_gait.gd`](../tests/test_gait.gd)

## Five scripts, five shaders

| File | Task |
|---|---|
| **Frame** | |
| [`main.gd`](../main/main.gd) | Window, scale, light, cameras, input, switches |
| [`main.tscn`](../main/main.tscn), [`project.godot`](../project.godot) | Start scene with a single node, transparent window |
| **Movement** | |
| [`behavior.gd`](../spider/behavior.gd) | States, targets, speed, escape |
| [`gait.gd`](../spider/gait.gd) | Steps, body posture, leg joints |
| **Picture** | |
| [`body.gd`](../spider/body.gd) | Builds skin and hairs, and places the parts by the joints |
| [`chitin.gdshader`](../spider/chitin.gdshader) | Colour and pattern of the legs, back, abdomen and eyes |
| [`hair.gdshader`](../spider/hair.gdshader) | Colour of the hairs. At night their tips let some light through. |
| [`backlight.gdshaderinc`](../spider/backlight.gdshaderinc) | Tells the two shaders above if a camera records the screen light |
| [`shadow_caster.gdshader`](../spider/shadow_caster.gdshader) | Presses the shadow copy flat and stores the height in red |
| [`shadow.gdshader`](../main/shadow.gdshader) | Makes the shadow soft |
| [`composite.gdshader`](../main/composite.gdshader) | Puts the body into the window, by day and at night |
| **Test** | |
| [`test_gait.gd`](../tests/test_gait.gd) | Checks the gait and the behaviour without a window |
