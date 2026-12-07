# Line Movement: build guide and log

A small isometric scene in Godot 4.7 where a dot moves along a connected network of lines.
This file is compiled as we build, so it doubles as the Task 2 submission note.

- **Project:** `line-movement/`
- **Engine:** Godot 4.7 (GDScript)
- **Owner:** I write the code; AI acts as a guide and reviewer.

---

## Progress

- [x] Project and empty scene
- [x] Isometric projection helper
- [x] Godot 2D coordinate system understood
- [x] Three test dots drawn
- [x] Network data (nodes and edges)
- [x] Draw all lines and nodes
- [x] Dot placed on a node
- [x] Smooth movement along one edge
- [ ] Click a node to walk the shortest path
- [ ] Polish (depth, hover, colour)
- [ ] Note, test, package

---

## Concepts

### Isometric projection

An isometric view is a flat grid drawn as a diamond. A grid cell `(x, y)` becomes a screen point:

```gdscript
screen.x = (x - y) * TILE_W * 0.5
screen.y = (x + y) * TILE_H * 0.5
```

With `TILE_W = 64`, `TILE_H = 32` (a 2:1 diamond):

| Cell | Screen | Direction |
| --- | --- | --- |
| `(0, 0)` | `(0, 0)` | origin |
| `(1, 0)` | `(32, 16)` | right and down |
| `(0, 1)` | `(-32, 16)` | left and down |

That is the whole trick: `+x` goes down-right, `+y` goes down-left, so a square grid looks like a diamond floor.

### Godot 2D coordinates

- `(0, 0)` is the **top-left corner** of the viewport, not the centre.
- `+y` points **down**.
- The node's `position` shifts everything it draws. Setting `position = get_viewport_rect().size * 0.5` in `_ready()` centres the drawing.
- Coordinates passed to `_draw()` are **local to the node**.

### Grid space vs screen space

| Space | Type | Meaning |
| --- | --- | --- |
| Grid | `Vector2i` | whole-number cell, e.g. `(1, 1)` |
| Screen | `Vector2` | pixel position, may be fractional |

`isometric_grid(cell: Vector2i) -> Vector2` converts one to the other. Using `Vector2i` for cells keeps dictionary keys exact (floats can compare unreliably).

### Data model for the network

- **Nodes:** a dictionary mapping an id to a grid cell.
- **Edges:** an array of id pairs, each pair a connection.

```gdscript
const NODES := {
	0: Vector2i(0, 0), 1: Vector2i(1, 0), 2: Vector2i(2, 0),
	3: Vector2i(0, 1), 4: Vector2i(1, 1), 5: Vector2i(2, 1),
	6: Vector2i(0, 2), 7: Vector2i(1, 2), 8: Vector2i(2, 2),
}

const EDGES := [
	[0, 1], [1, 2], [3, 4], [4, 5], [6, 7], [7, 8],  # rows
	[0, 3], [3, 6], [1, 4], [4, 7], [2, 5], [5, 8],  # columns
]
```

A 3x3 grid with loops, so some pairs have more than one route between them.

### Movement

A move has a start pixel, an end pixel, and a progress value `t` from 0 to 1:

```gdscript
dot_position = start.lerp(end, t)
```

To keep the speed constant no matter how long the edge is, advance `t` by distance over time:

```gdscript
t += (SPEED * delta) / start.distance_to(end)
```

`delta` is the time since the last frame, so this runs at any framerate. After changing `dot_position`, call `queue_redraw()`.

---

## Step log

### Step 1: project and scene

Fresh Godot 4.7 project in `line-movement/`, root `Node2D` named `Main`, saved as `main.tscn`, set as the main scene, with `main.gd` attached.

### Step 2: isometric projection and test dots

Added `TILE_W` and `TILE_H`, the `isometric_grid` helper, and three `draw_circle` calls in `_draw()`:

```gdscript
func _draw() -> void:
	draw_circle(isometric_grid(Vector2i(0, 0)), 6.0, Color.WHITE)
	draw_circle(isometric_grid(Vector2i(1, 0)), 6.0, Color.RED)
	draw_circle(isometric_grid(Vector2i(0, 1)), 6.0, Color.BLUE)
```

First run showed only the red dot. Cause: `(0, 0)` is the top-left corner, so white sat in the corner and blue was off-screen left. Fixed by centring the node in `_ready()`.

### Step 3: draw the network

Added `NODES` (id to cell) and `EDGES` (id pairs). `_draw()` loops the edges first with `draw_line`, then loops the nodes with `draw_circle`, so nodes sit on top of the line ends.

```gdscript
for edge in EDGES:
	var from := isometric_grid(NODES[edge[0]])
	var to := isometric_grid(NODES[edge[1]])
	draw_line(from, to, Color.DARK_GOLDENROD, 4)

for id in NODES:
	draw_circle(isometric_grid(NODES[id]), 4.0, Color(0.9, 0.92, 1.0))
```

### Step 4: the dot

Added `current_node` (the logical node) and `dot_position` (the pixel position). `_ready()` sets `dot_position` from `NODES[current_node]`, and `_draw()` draws a larger circle at that point.

```gdscript
func _ready() -> void:
	position = get_viewport_rect().size * 0.5
	dot_position = isometric_grid(NODES[current_node])

func _draw() -> void:
	# lines, then nodes ...
	draw_circle(dot_position, 9.0, Color.BLACK)
```

### Step 5: movement along an edge

`move_to(id)` records the start and end pixels in `_process`, `move_t` advances by `(MOVE_SPEED * delta) / distance`, and `dot_position` is `move_start.lerp(move_end, move_t)`. Dividing by the edge length keeps the speed constant. When `move_t` reaches 1, `current_node` commits to the target. A scripted `move_to(5)` in `_ready()` proved it: the dot slides from the centre to the lower-right node.

### Step 6: click to walk a path

_In progress._ Next: listen for mouse clicks, find the nearest node, run a shortest-path search over `EDGES`, and queue the dot through each node on the route.

---

## Gotchas

- `draw_circle(position, radius, color)` needs three arguments.
- `isometric_grid` takes a `Vector2i` cell and returns a `Vector2` pixel position. Do not return `Vector2i`.
- Draw order matters: first drawn is behind. Lines before nodes.
- No `queue_redraw()` needed for fixed content; the first draw happens automatically.

---

## AI help

AI was used as a guide on this task: explaining the isometric math, the coordinate system, the grid vs screen types, and reviewing each step. The code was written by hand.
