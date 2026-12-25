# Layers from one picture

How a flat picture becomes cut-out layers with something between them: a clock behind a mountain, a widget behind a tree.
All of it runs locally, on the CPU, once per picture. The code is `scripts/wallmap` (making the layers) and
`components/shaders/subject.frag` (using them). Nothing in the method is about desktops, so this page is also for other projects.

## The idea

No single method cuts every picture. Each one is good where another fails:

| Method | Good at | Fails at |
|---|---|---|
| Color key | line art, logos, anything on one flat color: exact to the pixel | any real background |
| Subject model | one clear figure: person, animal, object | landscapes, line art |
| Depth model | landscapes, cities, rooms: many layers, not one | flat drawings, collage, patterns |
| Watershed on edges | a sharp closed outline, once you know roughly where it is | knowing what the thing is |
| Hull of the lines | the body of a drawing that has only lines | shapes with deep holes |

So the models say **what** and the picture's own edges say **exactly where**.

```
picture ─┬─ flat ground all around? ── yes ─► color key ─► hull of the lines ──► body + lines
         │
         └─ no ─┬─► subject model ─► checks ─► guided filter ─────────────────► subject
                └─► depth model ─► find the clear steps ─► watershed snap ────► near, middle, far
```

## Models

| | Subject | Subject, drawn | Depth |
|---|---|---|---|
| Model | BiRefNet general lite | ISNet anime | Depth Anything V2 **Small** |
| License | MIT | Apache 2.0 | Apache 2.0 |
| File | ONNX, 224 MB | ONNX, 176 MB | ONNX, 99 MB |
| Input | 1024 x 1024 | 1024 x 1024 | short side 924, both sides a multiple of 14 |
| Load and one run, 2 threads, i7-1355U | 13 s | 2 s | 10 s |
| Peak memory | **6.7 GB** | 1.0 GB | 2.4 GB |
| Loaded by | `rembg` | `rembg` | `onnxruntime` directly |

- Depth Anything V2 Base, Large and Giant are CC-BY-NC: not for commercial use. Only Small is free for everything.
- The depth file is `onnx/model.onnx` of `onnx-community/depth-anything-v2-small` on Hugging Face. `scripts/wallmap` pins the
  revision and checks the SHA-256.
- The depth model is made for a short side of 518, but takes more. At 518 a mast is one pixel wide and a cluster of stars becomes a
  thing in the sky; at 924 both are right. At 1288 it takes 35 s and 6.8 GB and looks nearly the same.
- BiRefNet is the heavy one. Run one at a time and check the free memory first; `wait_for_room` does that. If memory is
  short and the pictures are mostly landscapes, the depth model alone does most of the work.

Tools: `onnxruntime` (MIT), `rembg` (MIT), OpenCV (Apache 2.0), SciPy (BSD, only for Delaunay), NumPy, Pillow.

```sh
python3 -m venv venv
venv/bin/pip install rembg onnxruntime opencv-python-headless scipy numpy pillow
```

## The steps

### 1. Is the ground one color? (`keyed`)

Take a thin frame of the picture in CIELAB, not RGB: distances there match what an eye sees. The median is the ground. It is flat when 98 % of the
frame is within 6 units of it, and 50 to 99.6 % of the whole picture too. Then the key is a ramp over the distance:

```python
alpha = clip((distance - 5) / 17, 0, 1)
```

The ramp keeps the antialiasing of the drawing. Drop specks under 24 pixels: they are JPEG noise.

### 2. The body of line art (`hull`)

A figure drawn in lines on black has a body of the same black. Closing the gaps with a round brush leaves the arcs of the
brush in the outline. An alpha shape does not: take the outline points, triangulate them (Delaunay), keep each triangle whose circumscribed
circle is smaller than 3 % of the picture's width, and fill what is enclosed. Its edges are straight, from one tip of hair to the next.

This gives two masks. **Body** hides what is behind the figure. **Lines** hides only behind the ink, so what is behind shines through.

### 3. Subject (`subject`)

Ask BiRefNet. When its answer looks bad (covers over 40 % or under 0.4 %, over 30 % unsure points, a ragged outline), ask ISNet anime too.
Refuse an outline along which the picture has little contrast. Then a guided filter with the picture as guide moves the soft edge
to the real one; hair stays soft.

### 4. Steps in depth (`layers`)

Do not cut depth into equal parts: the cut then runs through the middle of the ground. Look for **steps**:

1. For 70 levels, take the outline of "nearer than this".
2. Score it: how much of the outline lies on a jump in depth, 0 to 1. A slope scores low, the edge of a roof scores high.
3. Keep levels over 0.85. Of two that are nearly the same (overlap over 80 %), keep the better. At most three.

In 16 test pictures this split useful layers from useless ones with one more rule: Depth Anything gives the sky exactly 0. When over 10 % of the
picture is 0, "all that is not 0" is always the far layer, also when a pale mountain is only 0.02 above it.

Then **peel** (`peel`): next to a tower in a cloud, depth has a faint halo. A point goes when its depth is under the middle of the nearest
step *and* its color is that of the ground beside it (under 10 in CIELAB), in patches wider than a mast. Both must hold: depth
alone would take the hill behind a tree, color alone a gray tower before a gray cloud. A color model by itself (nearest neighbors, whole
flat shapes) was tried and lost the spire.

**Clouds**: the model gives some a little depth. In the far layer a point goes when it is faint (under 0.05) *and* has wide open sky below it.
A bird is much nearer, and a tower stands on something. "Wide" matters: the gaps in the crown of a tree are sky too.

### 5. Snap to the edge (`snap`)

A depth map is soft and a few pixels off. Mark what is surely inside and surely outside, leave a band between them, and let a **watershed** run on
the picture: the two sides meet at the strongest edge, and the result is always a closed loop. Canny finds the same edges but leaves
gaps that must be closed afterwards; the watershed cannot leave one.

Thin things (birds, masts, fence posts) vanish if "surely inside" only means "far from the edge". Their middle line counts too:

```python
deep  = distanceTransform(mask)
ridge = deep >= 0.6 * dilate(deep, disc(reach))
seeds = (deep > reach) | (ridge & (deep > 1))
```

A small guided filter afterwards gives the one or two soft pixels of a clean edge.

Closed-form matting (`pymatting`) was tried in the same place. It is better for loose hair and single wires, and worse where both
sides have nearly the same color: a black cat at night dissolved. It suits a photo studio more than paintings.

### 6. Thinner than the model sees (`fine`)

A mast of three points or a twig with sky between is lost in any depth map. Near an edge each point is a **mix** of the color outside and the
color inside, and its share of the second is how much it covers:

```python
way   = inside - outside                              # blurred means of both sides, in CIELAB
share = clip(dot(color - outside, way) / dot(way, way), 0, 1)
```

Four guards keep it from doing harm. It works only where the two colors are clearly apart, where the point lies on the line between
them, where the picture has thin dark lines (a black-hat of nine points), and it takes a point away only when that has the color of the ground
itself. The color inside is that of the lines, not of the whole crown, or the crown would count its own sky. A lone mast is then followed
upwards from the mask as long as its line goes on. What was never part of the mask and hangs loose is dropped.

### 7. The files

For each cut, two pictures:

| File | Channel | Content |
|---|---|---|
| `X.cut.png`, up to 2560 px | R | how much each point is covered |
| | G | covered by lines only |
| | B | 255 for line art |
| `X.png`, up to 1280 px | B | signed distance to the outline, ±16 px around 128 |
| | R, G | the order of the "outline" transition |

The distance is what makes the edge adjustable later, without running a model again.

## Drawing something between the layers

Draw the thing over the whole picture, less what is nearer. No layer has to be painted a second time, and there are no holes to fill:

```glsl
float covered = texture(cut, at).r;
fragColor = texture(thing, uv) * (1.0 - covered);   // premultiplied
```

For several things, each takes the mask of the layer it is behind. Because "nearer than" masks contain each other, the order is always right.

| Look | How |
|---|---|
| Clean cut | the mask as it is |
| Grow or shrink the outline | compare the signed distance with an offset; -1 to -2 px hides a light rim |
| Soft edge | fade in over some pixels of the distance, inwards only, so nothing glows |
| Soft body, sharp ink | fade the body, then take the maximum with the lines |
| See-through figure | the lines mask only |
| Weight | a soft shadow of the thing, cut by the same mask |

To place text by itself, make the mask small (about 96 cells wide) and look for a box where each digit is hidden a little and none is hidden much
(`components/place.js`: `best` for the clock). A widget may be hidden at a side but not in its middle (`cover`); `behind` finds its layer by its
place, `seek` the nearest place where an edge crosses it.

**Things that move** between the layers are planes: one in front, one behind what is near, one behind all but the sky, each with its own size and
speed. One shader draws all three and takes both masks. What the pointer does is a second small picture (240 points wide) that each step
makes from the one before: it holds a push, how much mist is cleared and how much smoke there is, and drifts along a slow current.

**Parallax** of the things between the layers is free: the masks stand still, and what is behind them moves a few pixels less than what is in front.
Moving the picture itself needs one more step that this does not do: when layers move against each other, what was hidden behind them shows, and has to be
painted in. `cv2.inpaint` is enough for a few pixels in sky or fog; larger moves need an inpainting model such as LaMa.

## Known limits

- One object with a long depth (a tree that leans towards you) can be cut where its own depth passes a step.
- The depth model takes patterns for things: a patch of stars beside a tower became part of the tower.
- Collage and flat pop art have no depth. The subject model does better there.
- The numbers above come from wallpapers, mostly painted. For photos, check the 0.85 and the reach of the snap first.

A picture that comes out wrong takes masks by hand: black and white, white covers, in `masks/` beside it: `<name>.png` for the subject,
`<name>.near.png`, `.middle.png` and `.far.png` for the layers. `scripts/wallmap edit IMAGE` writes what was found there, to paint over in
any editor; `latticectl layers` then shows it in the running shell.
