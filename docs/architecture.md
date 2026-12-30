# Architecture

A life-size spider walks over your open windows, and its look, its gait and its hairs all come from code.

[Overview](#from-the-pointer-to-the-pixel) ·
[Behaviour](#it-sits-for-a-long-time-then-it-sprints) ·
[Escape](#before-it-flees-it-examines-32-targets) ·
[Gait](#two-groups-of-four-legs-take-turns) ·
[Leg](#hip-and-foot-are-fixed-the-rest-is-calculated) ·
[Body](#rings-become-skin-and-hairs-grow-on-the-skin) ·
[Shadow](#sharp-at-the-foot-soft-further-up) ·
[Picture](#only-a-small-square-is-drawn) ·
[Night](#at-night-it-is-a-hole-in-the-light) ·
[Operation](#rest-costs-almost-nothing) ·
[Files](#five-scripts-five-shaders)

## From the pointer to the pixel

![One frame: the behaviour decides, the gait moves the legs, two cameras and two shaders make the picture](img/overview.svg)

`main.gd` makes each frame in this order:

1. `behavior.gd` decides where the body goes and how fast.
2. `gait.gd` finds the feet and joints that fit this movement.
3. `body.gd` places the 70 parts of the spider in a 3D world.
4. Two small cameras record the body and its shadow.
5. Two shaders put both pictures into a transparent window.

Behaviour and gait calculate in millimetres and know nothing about the picture.\
`main.gd` converts millimetres to pixels with the pixel density of the screen.\
Thus the spider has its real-life size on each screen.

Code: [`main.gd`](../main/main.gd)

## It sits for a long time, then it sprints

![States of the spider, and its speed over 26 seconds](img/behaviour.svg)

The spider has seven states, and each action ends in `SIT`.\
When the time in `SIT` is over, `_choose()` rolls the dice for the next action:

| Chance | State | Action |
|---|---|---|
| 27 % | `PROBE` | lifts the front legs and feels the air for 1.5–5 s |
| 35 % | `CREEP` | walks slowly to a target 15–110 mm away |
| 38 % | `RUN` | sprints to a target 50–260 mm away |

The changes are abrupt on purpose, because real house spiders move like this.\
In a sprint, the spider accelerates at 3600 mm/s² and brakes at 6000 mm/s².\
Thus it gets to 300 mm/s in less than a tenth of a second.

| Value | Meaning |
|---|---|
| 18–55 mm/s | creep, with hesitation |
| 150–300 mm/s | run |
| 280–320 mm/s | flee |
| 0.15–0.7 s | short stop after 35 % of the runs |
| 1.5–9 s | normal pause. One in five takes 9–24 s. |

Code: [`behavior.gd`](../spider/behavior.gd)

## Before it flees, it examines 32 targets

![The pointer comes close, the spider compares random targets and runs to the best one](img/escape.svg)

A pointer nearer than 42 mm startles the spider.\
If the pointer is faster than 500 mm/s, 75 mm is enough.

`_flee()` then selects a target:

1. It picks 32 random targets, roughly away from the pointer and 80–260 mm away.
2. It drops targets that are nearer than 38 mm to the edge of the screen.
3. It gives points to the others:\
   **4 × distance from path to pointer + distance from target to pointer + random up to 60**
4. It runs to the target with the most points.

The path counts four times.\
Thus the spider does not run through the pointer if there is a better way out of a corner.\
If the pointer follows, the spider selects a new target.

| Value | Meaning |
|---|---|
| 0.04–0.11 s | freezes before it runs |
| 280–320 mm/s | speed of the escape |
| 3–11 s | pause after the escape |

Code: [`behavior.gd`](../spider/behavior.gd), `_flee()`

## Two groups of four legs take turns

![Walking spider from above, with the step pattern of its eight legs](img/gait.svg)

The counter `phase` advances with the distance, not with the time.\
Each leg has its own place in this cycle.

A step of one leg:

1. The counter gets to the place of the leg, and the foot lifts off.
2. The leg swings for 45 % of the cycle.
3. During the swing, `_landing()` calculates where the foot is correct in the middle of the next stance.
4. The foot lands there and stays until its next step.

Nothing moves a foot on the ground, so the spider does not seem to slide.\
If a leg is stretched to more than 93 %, its foot lifts off at once.\
At rest, the spider corrects feet that are more than 3.5 mm off, one by one.

| Value | Meaning |
|---|---|
| 13–31 mm | distance per cycle, grows with the speed |
| 35–240 ms | duration of a swing |
| 1.6–3.6 mm | height of a swing, grows with the speed |

The place of each leg in the cycle, from front (1) to back (4):

| Group | Legs and their places |
|---|---|
| First | L1 0 %, R2 4 %, L3 5 %, R4 97 % |
| Second | L4 47 %, R1 50 %, L2 54 %, R3 55 % |

The groups are half a cycle apart.\
The small offsets in each group make the gait look natural.

Code: [`gait.gd`](../spider/gait.gd)

## Hip and foot are fixed, the rest is calculated

![Side view of a leg: the knee sinks as the hip moves away from the foot](img/leg.svg)

`_solve()` only knows two points: the hip and the foot.\
From these it finds the six joints between them:

1. It sets the short segments at both ends. The more the leg is stretched, the flatter they lie.
2. A triangle remains in the middle.
3. The law of cosines gives the angle at the knee.

Femur and patella are one stiff piece with a small bend (0.35 rad).

The triangle lies in a slightly tilted plane.\
Thus the legs look curved from above.

Seven segments, share of the leg length in %:

![Bar with the share of each segment, from the hip to the foot](img/leg-segments.svg)

Coxa 6 %, Trochanter 4 %, Femur 27 %, Patella 9 %, Tibia 24 %, Metatarsus 20 %, Tarsus 10 %

The leg pairs are 33, 29, 25.5 and 34 mm long, from front to back.

Code: [`gait.gd`](../spider/gait.gd), `_solve()`

## Rings become skin, and hairs grow on the skin

![The abdomen: rings, skin, hairs and the flat shadow copy](img/body.svg)

At the start, `body.gd` builds each part from a few ellipses:

1. `_loft()` puts a smooth skin over the ellipses.
2. It sets hairs at random places on the skin. A hair is two crossed triangles, so you see it from all directions.
3. `_add_part()` adds a second copy of the skin, which only makes the shadow.

After that the meshes do not change.\
Each frame only moves the 70 parts, and the abdomen lags slightly in turns.

| Value | Meaning |
|---|---|
| 3 × 70 | skin, hairs and shadow copy of each part. Only the eight eyes are single. |
| 28 | meshes for the 56 leg segments. Left and right share them. |
| 0 | texture files. `chitin.gdshader` calculates the pattern from noise. |

The 20,582 hairs:

| Legs | Abdomen | Carapace | Palps | Jaws | Spinnerets |
|---|---|---|---|---|---|
| 14,432 | 4,200 | 1,100 | 710 | 90 | 50 |

Code: [`body.gd`](../spider/body.gd), [`chitin.gdshader`](../spider/chitin.gdshader), [`hair.gdshader`](../spider/hair.gdshader)

## Sharp at the foot, soft further up

![A leg at different heights and its shadow, from the side and from above](img/shadow.svg)

The shadow must fall on the windows below, and these are not part of the 3D world.\
For this reason a second camera records only the shadow copy.

`shadow_caster.gdshader` prepares the copy:

1. It presses the copy flat onto the screen.
2. It moves each point by 0.38 mm to the right and 0.55 mm down per millimetre of height. The light comes from the top left.
3. It stores the height in the red channel.

`shadow.gdshader` then calculates each pixel:

1. It takes 48 samples (16 on a phone) in a radius of 2.6 mm and finds the average height.
2. It calculates the radius of the soft edge:\
   **radius = 0.12 mm + 0.24 × height, at most 2.6 mm**
3. It takes 128 samples in this radius (48 on a phone). The more samples hit the spider, the darker the pixel.

A foot touches the screen, so its shadow is sharp.\
The body is higher, so its shadow has a wide, soft edge.

Code: [`shadow_caster.gdshader`](../spider/shadow_caster.gdshader), [`shadow.gdshader`](../main/shadow.gdshader)

## Only a small square is drawn

![Three layers by day, in the evening and at night: desktop, shadow and body](img/light.svg)

The window covers the whole screen, but the spider only needs a small part of it:

1. The cameras follow the spider and only see 76 × 76 mm.
2. The square snaps to whole pixels, otherwise the hairs shimmer.
3. The body camera draws in double size, and the picture then shrinks to half. This gives fine hairs.
4. The shadow lies below the body, and the rest of the window stays transparent.

An example with 109 dpi and 2560 × 1440 pixels:

| Value | Meaning |
|---|---|
| 4.29 pixels | per millimetre |
| 328 × 328 | pixels in the square on the screen |
| 656 × 656 | pixels in the body camera |
| 2.9 % | of the screen area |

Code: [`main.gd`](../main/main.gd), `_build_views()`

### At night it is a hole in the light

With `--night`, only the screen gives light, and it comes from behind the spider:

1. `chitin.gdshader` and `hair.gdshader` calculate how much screen light each spot reflects. The rim reflects the most.
2. `composite.gdshader` paints the spider black.
3. It makes the spider more transparent where it reflects light:\
   **alpha = body − reflected light**

Thus the window behind shines through at the rim, in its real colours.

The evening mixes lamp and screen light.\
For this, a third camera records the picture with the screen light.

| Light | Lamp | Darkest shadow | Visible part of the reflected light |
|---|---|---|---|
| Day | bright | 24.5 % | 0 % |
| Evening | dim and warm | 6 % | 55 % |
| Night | none | none | 100 % |

Code: [`backlight.gdshaderinc`](../spider/backlight.gdshaderinc), [`composite.gdshader`](../main/composite.gdshader)

## Rest costs almost nothing

| Value | Meaning |
|---|---|
| 120 frames/s | at most, while something moves |
| 30 frames/s | when all feet are down and the spider does not turn |
| 0.05 s | longest time step, so the spider does not jump after a hitch |
| 1.2 s | until the spider first runs in from the edge. After that it stays on the screen. |
| 1.0 s | grace period. After it, a key or a click quits the program. |

Add these switches at the end, for example `godot --path . --fps`:

| Switch | Effect |
|---|---|
| `--evening` | dim, warm lamp with a weak shadow |
| `--night` | dark room, no shadow |
| `--fps` | shows the frame rate, the state and the speed |
| `--large` | four times the size |
| `--state=<name>` | repeats `sit`, `probe`, `creep`, `run` or `flee` |
| `--capture=<folder>` | saves `sheet.png` with 10 pictures and quits. With `--large` it is one picture. |

`test_gait.gd` simulates 200 s without a window, and a pointer comes close every 20 s.\
It prints these numbers, but it does not judge them:

| Number | Meaning |
|---|---|
| slipped | feet that moved while they were on the ground |
| overstretched | legs that had to reach further than their length |
| feet outside | feet that left the screen |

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
| [`color.gdshaderinc`](../spider/color.gdshaderinc) | Converts the colours for the OpenGL renderer on phones |
| [`shadow_caster.gdshader`](../spider/shadow_caster.gdshader) | Presses the shadow copy flat and stores the height in red |
| [`shadow.gdshader`](../main/shadow.gdshader) | Makes the shadow soft |
| [`composite.gdshader`](../main/composite.gdshader) | Puts the body into the window, by day and at night |
| **Test** | |
| [`test_gait.gd`](../tests/test_gait.gd) | Checks the gait and the behaviour without a window |
