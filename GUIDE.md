# Line Movement: full build guide and explanation

A small isometric scene in Godot 4.7 where a dot moves along a connected network of lines.
This file explains the project from an empty folder to the finished behaviour, and doubles as the Task 2 submission note.

- **Project:** `line-movement/`
- **Engine:** Godot 4.7 (GDScript)
- **Owner:** I write the code; AI acts as a guide and reviewer.

---

## What the task asked

Build a small isometric scene in Godot containing a connected network of lines, with a dot that moves along those lines.

The finished project does exactly that, with one clear interaction: click a node, and the dot walks there along the network.

## What the finished project does

- Draws a 3 by 3 isometric grid of nine nodes joined by twelve lines.
- Places a red dot on the centre node when the scene starts.
- Hovering a node draws a pale ring around it.
- Clicking a node sends the dot there along the shortest route through the network.
- While the dot is moving, extra clicks are ignored, so it never starts two moves at once.
- Clicking empty space, a line between nodes, or the node the dot is already on does nothing.

## How to run it

1. Open Godot 4.7.
2. Import the `line-movement` folder as a project.
3. Press F5, or the Play button. `main.tscn` is already set as the main scene, so no scene selection is needed.

## How to explain it in two minutes

> The project is one `Node2D` scene with one script. The script stores the network as a dictionary of node ids to grid cells, plus a list of edges. A helper converts a grid cell to an isometric screen position. `_draw` renders the edges, then the nodes, then the dot. Clicking is handled in `_unhandled_input`, which converts the click to local space, finds the nearest node within 30 pixels, and runs a breadth-first search over the edges to get the shortest route. The dot then follows that route one edge at a time, using `lerp` with a progress value advanced by speed times delta divided by edge length, so the speed is constant. When a hop finishes, the next hop in the route starts. There is no physics and no scene objects per node, because the whole scene is a small, static graph and drawing it directly keeps everything explicit.

---

## 1. Project setup

### 1.1 What a Godot project is

A Godot project is a folder with a `project.godot` file and the assets and scenes inside it. Opening the folder in Godot loads the project. The relevant project settings here are:

- `run/main_scene` points at `main.tscn`. That is what F5 runs.
- `config/name` is `line-movement`, used as the window title and project name.
- `window/stretch/mode="canvas_items"` scales 2D content when the window changes size.
- `window/stretch/aspect="expand"` shows more area instead of black bars.
- The Jolt physics setting and the Windows rendering driver are defaults from project creation. This task uses no physics, and the app runs on macOS, so neither affects the scene.

### 1.2 Scene and node

`main.tscn` contains a single root node: a `Node2D` named `Main`, with `main.gd` attached.

`Node2D` is the right base because the scene is drawn in 2D space and needs no UI layout. A `Control` would be for buttons and panels. A `Node2D` has a transform (position, rotation, scale) and can draw itself.

The scene file is intentionally tiny. There are no child nodes for lines or points. Everything is drawn by the script.

### 1.3 The script lifecycle

Godot calls specific functions on a script when things happen:

- `_ready()` runs once, when the node and its children enter the scene tree. Here it centres the node and places the dot on the starting node.
- `_process(delta)` runs every rendered frame. Here it advances an in-progress move.
- `_draw()` runs when the node needs repainting. It is never called directly by the script; you ask for it with `queue_redraw()`.
- `_unhandled_input(event)` runs when an input event has not been consumed by the UI or earlier input handlers. Here it handles hovering and clicking.

### 1.4 Why draw in code instead of using nodes

A scene with one `Sprite2D` or `Line2D` per line and one per node would need dozens of nodes and a lot of scene wiring. The network here is nine nodes and twelve edges. Drawing it directly with `draw_line` and `draw_circle` keeps the data in one place, makes the graph easy to change, and avoids keeping scene objects in sync with the data.

This is immediate-mode drawing. Nothing is retained between frames except the data in variables. Each `_draw` paints the current state from scratch.

---

## 2. Coordinates

### 2.1 Screen space

In Godot 2D:

- The origin `(0, 0)` is the top-left corner of the viewport.
- `+x` points right.
- `+y` points down.

This is the opposite of the maths classroom, where `+y` points up. It matters because a "lower" cell on screen has a larger `y`.

### 2.2 Local and global space

The `Main` node has a `position`. Everything drawn inside it uses coordinates local to that node. Moving the node moves the drawing without changing any of the stored positions.

The mouse event gives `event.position` in viewport space. `to_local(event.position)` converts it into the node's local space, so clicks can be compared directly with the same numbers used by `_draw`.

With only a position offset and no rotation or scale, `to_local` is effectively "subtract the node position". Using `to_local` anyway is correct and keeps working if the node is ever moved, rotated, or scaled.

### 2.3 Centring the diamond

The grid's cells run from `(0, 0)` to `(2, 2)`. After projection:

- The top cell maps to `y = 0`.
- The bottom cell maps to `y = 256`.
- The horizontal range is symmetric around `x = 0`.

So the diamond's vertical centre is 128 pixels below its local origin. Setting the node position to the viewport centre plus `(0, -128)` puts the diamond's centre in the middle of the window.

```gdscript
position = get_viewport_rect().size * 0.5 + Vector2(0, -128)
```

This runs once in `_ready`. If the window is resized later, the diamond does not re-centre itself. Re-centring on resize would need a `size_changed` signal or a check in `_process`, and is listed as a next step.

---

## 3. Isometric projection

### 3.1 The problem

A normal square grid draws cell `(x, y)` at `(x * tile, y * tile)`. That looks like a flat top-down floor.

An isometric view rotates that square grid by 45 degrees and squashes it vertically, so a square becomes a diamond. The result reads as a floor seen from an angle, without any 3D.

### 3.2 The derivation

Start with a square cell `(x, y)`.

Rotating a point by 45 degrees mixes the two axes: moving one step along `x` should move the point down-right, and moving one step along `y` should move it down-left.

That gives two combined values:

- `x - y` controls horizontal position. Moving `+x` pushes right, moving `+y` pushes left.
- `x + y` controls vertical position. Moving either axis pushes down.

Scale each by half a tile to get pixels:

```gdscript
screen.x = (cell.x - cell.y) * TILE_W * 0.5
screen.y = (cell.x + cell.y) * TILE_H * 0.5
```

This is the whole projection. There is no trigonometry in the code because the 45 degree case reduces to simple addition and subtraction.

### 3.3 The numbers used

`TILE_W = 256` and `TILE_H = 128`. That is a 2:1 diamond, the common isometric ratio.

| Cell | Screen | Where it appears |
| --- | --- | --- |
| `(0, 0)` | `(0, 0)` | top |
| `(1, 0)` | `(128, 64)` | upper right |
| `(2, 0)` | `(256, 128)` | right |
| `(0, 1)` | `(-128, 64)` | upper left |
| `(1, 1)` | `(0, 128)` | centre |
| `(2, 2)` | `(0, 256)` | bottom |

A step along either grid axis moves `128` pixels horizontally and `64` vertically. Because both directions produce the same length, every edge in this grid has the same on-screen length, about `143` pixels. That equality is why one movement speed works for every edge.

### 3.4 Why `Vector2i` for cells and `Vector2` for pixels

Grid cells are whole numbers. `Vector2i` stores integers and gives exact dictionary keys. Pixel positions can be fractional, especially during interpolation, so they use `Vector2`. Keeping the two spaces in different types prevents accidental mixing.

---

## 4. Network data

### 4.1 Nodes

```gdscript
const NODES := {
	0: Vector2i(0, 0), 1: Vector2i(1, 0), 2: Vector2i(2, 0),
	3: Vector2i(0, 1), 4: Vector2i(1, 1), 5: Vector2i(2, 1),
	6: Vector2i(0, 2), 7: Vector2i(1, 2), 8: Vector2i(2, 2),
}
```

A dictionary maps a small integer id to a grid cell. The id is what the rest of the code uses. The cell is only needed for drawing and distance.

Using ids instead of raw cells means:

- Edges can be written as simple pairs like `[4, 5]`.
- The current node is one integer, not a pair.
- The graph could be re-laid out by changing cells without touching any pathfinding code.

### 4.2 Edges

```gdscript
const EDGES := [
	[0, 1], [1, 2], [3, 4], [4, 5], [6, 7], [7, 8],
	[0, 3], [3, 6], [1, 4], [4, 7], [2, 5], [5, 8],
]
```

Each pair is an undirected connection. The first six pairs are the three rows, the last six are the three columns. The grid has loops, so there are often several routes between two nodes.

### 4.3 Why not store the graph as a 2D array

A 2D array would work for a perfect grid, but it makes non-grid edges and missing cells awkward. A node list plus an edge list describes any graph, so the search code does not need to know that this particular one is a grid.

---

## 5. Drawing

### 5.1 Draw order

`_draw` paints in call order. Later calls sit on top.

1. Edges first, so lines sit behind everything.
2. Nodes second, so each circle covers the end of the lines.
3. The hover ring next to its node.
4. The dot last, so it is always visible.

```gdscript
for edge in EDGES:
	var from: Vector2 = isometric_grid(NODES[edge[0]])
	var to: Vector2 = isometric_grid(NODES[edge[1]])
	draw_line(from, to, Color.BLACK, 6)

for id in NODES:
	var p := isometric_grid(NODES[id])
	draw_circle(p, 8.0, Color.WHITE)
	if id == hover_node:
		draw_arc(p, 16.0, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)

draw_circle(dot_position, 16.0, Color.RED)
```

`TAU` is one full turn in radians, so the arc is a complete ring. `draw_arc` takes the centre, radius, start angle, end angle, number of segments, colour, and width.

The first version used a bigger, more decorated palette with shadows. That was removed because flat named colours read more clearly at this scale, and the extra drawing had no gameplay purpose.

### 5.2 Redraws

Godot calls `_draw` once when the node first appears. After that, the script must ask for a repaint with `queue_redraw()`. Multiple requests in one frame are merged into one repaint.

- `_process` calls `queue_redraw` every frame while the dot is moving.
- Hover calls it only when the hovered node changes.
- A click that starts a move does not need its own redraw, because `_process` repaints on the next frame.

### 5.3 Hover

`_unhandled_input` handles `InputEventMouseMotion`. It converts the mouse position with `to_local`, finds the nearest node, and stores it in `hover_node`. If the value changed, it redraws.

The check is important. Mouse motion fires constantly while the pointer moves, and repainting every event for no visual change wastes work. Repainting only on change keeps it cheap.

The hover ring uses the same 30 pixel snap distance as clicking, so the ring appears exactly on the nodes that are clickable.

---

## 6. Movement

### 6.1 The state of a move

A move is described by:

- `move_start`: the pixel position where the dot is.
- `move_end`: the pixel position of the target node.
- `move_target`: the target node id.
- `move_t`: progress from `0.0` to `1.0`.
- `is_moving`: whether a move is active.

`current_node` stays on the old node until the move finishes. That keeps the logical position honest: the dot is between nodes, so it is still "on" the node it left.

### 6.2 Starting a move

```gdscript
func move_to(node_id: int) -> void:
	if is_moving or node_id == current_node:
		return

	move_start = isometric_grid(NODES[current_node])
	move_end = isometric_grid(NODES[node_id])
	move_target = node_id
	move_t = 0.0
	is_moving = true
```

The guard prevents two moves overlapping and prevents a zero-length move to the current node.

### 6.3 Interpolation

`Vector2.lerp` blends two points:

```gdscript
dot_position = move_start.lerp(move_end, move_t)
```

At `move_t = 0` the dot is at the start. At `move_t = 1` it is at the end. Values in between are a straight line between them, which is exactly what an edge is.

### 6.4 Constant speed

If `move_t` increased by a fixed amount per frame, a long edge would take longer than a short one. To keep the speed constant, progress is scaled by the edge length:

```gdscript
var distance := move_start.distance_to(move_end)
move_t += (MOVE_SPEED * delta) / distance
```

- `MOVE_SPEED * delta` is the number of pixels to travel this frame.
- Dividing by `distance` converts that into a fraction of the whole edge.

An edge is about 143 pixels and the speed is 350 pixels per second, so a hop takes about 0.41 seconds. Since all edges here have the same length, all hops feel the same.

`delta` is the time since the previous frame in seconds. Using it makes the movement framerate independent: at 30 frames per second or 120, the dot moves the same distance per second.

### 6.5 Arriving

```gdscript
if move_t >= 1.0:
	move_t = 1.0
	is_moving = false
	current_node = move_target
	if path.size() > 0:
		move_to(path.pop_front())
```

`move_t` is clamped so the dot cannot overshoot. `current_node` now commits to the target, because the dot has arrived. If the route still has nodes, the next hop starts immediately.

The order matters. `is_moving` is set to `false` before `move_to` is called for the next hop, because `move_to` refuses to start while `is_moving` is true.

After this block, `dot_position` is recomputed. If a new hop just started, `move_t` is 0 and the new `move_start` is the node just reached, so the dot stays exactly where it is. There is no visible jump.

---

## 7. Input

### 7.1 Why `_unhandled_input`

Godot passes input through stages: `_input`, then the UI, then `_unhandled_input`. This scene has no UI, so every event reaches `_unhandled_input`. Using it means a future button or panel would automatically take priority over world clicks without extra code.

### 7.2 Reading the click

```gdscript
if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
```

Three checks:

- It is a mouse button event, not motion or a key.
- `pressed` is true. Godot sends a second event when the button is released, and that one must be ignored or every click would count twice.
- It is the left button.

The click position is converted to local space and passed to `nearest_node`.

### 7.3 Finding the nearest node

```gdscript
func nearest_node(local_pos: Vector2) -> int:
	var best_id := -1
	var best_dist := INF
	for id in NODES:
		var d := local_pos.distance_to(isometric_grid(NODES[id]))
		if d < best_dist:
			best_dist = d
			best_id = id
	return best_id if best_dist <= 30.0 else -1
```

The function scans all nine nodes and keeps the closest. If the closest is further than 30 pixels, it returns `-1`, meaning "nothing clicked". This makes clicks on empty space and on the middle of long lines do nothing, which avoids accidental moves.

`INF` is a built-in constant for infinity, so the first distance always wins.

The scan is linear. With nine nodes that is irrelevant. With thousands, a spatial index or a direct screen-to-grid conversion would be better. Because the dot radius is 16 and the snap distance is 30, clicking anywhere on the dot still selects its node.

---

## 8. Pathfinding

### 8.1 The graph view

The network is an undirected graph:

- Nodes are the nine ids.
- Edges are the twelve pairs.
- Every edge costs the same: one hop.

The goal is the fewest hops from the current node to the clicked node.

### 8.2 Building a neighbour list on demand

```gdscript
func neighbors_of(id: int) -> Array[int]:
	var result: Array[int] = []
	for edge in EDGES:
		var a: int = edge[0]
		var b: int = edge[1]
		if a == id:
			result.append(b)
		elif b == id:
			result.append(a)
	return result
```

Because edges are undirected, the other end is the neighbour whether the id is first or second.

This scans all twelve edges for each call. For this graph that is trivial. The alternative is to build an adjacency dictionary once in `_ready`, which would be the next step for a large graph.

### 8.3 Breadth-first search

```gdscript
func find_path(from_id: int, to_id: int) -> Array[int]:
	var queue: Array[int] = [from_id]
	var came_from := {from_id: -1}

	while queue.size() > 0:
		var current: int = queue.pop_front()
		if current == to_id:
			break
		for n in neighbors_of(current):
			if not came_from.has(n):
				came_from[n] = current
				queue.append(n)

	if not came_from.has(to_id):
		return []

	var route: Array[int] = []
	var step := to_id
	while step != from_id:
		route.append(step)
		step = came_from[step]
	route.reverse()
	return route
```

BFS explores in rings:

1. Start node.
2. Everything one edge away.
3. Everything two edges away.
4. And so on.

The queue enforces this. `pop_front` takes the oldest entry, and new neighbours are appended at the back. Close nodes are processed before far ones.

`came_from` serves two purposes:

- It records how each node was first reached, so the route can be rebuilt.
- It marks nodes as seen, so loops in the graph cannot cause an infinite search.

The start is seeded with `-1` as a placeholder parent. The rebuild loop stops when it reaches the start, so the `-1` is never followed.

If the target was never reached, the function returns an empty list. The current grid is fully connected, so this cannot happen here, but the guard keeps the function safe if the data changes.

### 8.4 Rebuilding the route

BFS finds the target but not the path directly. `came_from` is a chain of parents pointing back toward the start. Starting at the target and following parents gives the route backwards. Appending each step and reversing at the end gives start-to-target order.

The route excludes the start and includes the target. That is exactly what the movement code needs, because the dot is already at the start.

### 8.5 Why BFS gives the shortest route

All edges cost one hop. BFS finishes every node at distance 1 before any node at distance 2, and so on. Therefore the first time it sees the target, that target must be at the smallest possible distance. Any shorter route would have been found in an earlier ring.

This guarantee only holds when every edge costs the same. If edges had different lengths or travel times, BFS would minimise the number of hops, not the total cost, and Dijkstra's algorithm or A* would be the right tool.

### 8.6 Ties

BFS can find several routes of the same length. Which one it returns depends on the order neighbours are added, which depends on the order of pairs in `EDGES`.

From node 4, the neighbours are discovered in the order 3, 5, 1, 7. So:

- Clicking node 8 returns 4, 5, 8.
- Clicking node 0 returns 4, 3, 0.

The other corners have equally short routes, for example 4, 7, 8. BFS does not prefer one; the edge order breaks the tie. That is worth knowing for an interview, because "shortest" does not mean "unique".

### 8.7 Complexity

With `V` nodes and `E` edges, BFS visits each node and each edge once, so it is `O(V + E)`. Here that is at most 9 nodes and 12 edges, effectively instant.

`neighbors_of` rescans all edges per node, which adds a constant factor for this size. A prebuilt adjacency list would make each neighbour lookup proportional to the node's degree instead.

### 8.8 BFS compared with other searches

- **BFS:** queue, ring by ring. Shortest in hops when all edges cost the same.
- **DFS:** stack, goes deep first. Finds a route, not necessarily a short one. Good for "is there any route".
- **Best-first:** picks the node that looks closest to the goal using a guess. Often faster, but the guess can lead into dead ends and it does not guarantee the shortest route.
- **A*:** best-first plus the cost already paid, so it stays fast and still finds the shortest route when the guess is admissible.

For this graph, BFS is the simplest correct choice. There are no weights and no coordinates needed for a heuristic.

---

## 9. Following the route

### 9.1 Storing the route

`path` is a queue of node ids. A click replaces it with a fresh route and starts the first hop:

```gdscript
path = find_path(current_node, id)
if path.size() > 0:
	move_to(path.pop_front())
```

`pop_front` removes the first hop and returns it, so `path` is left holding the rest.

### 9.2 Chaining hops

When a hop finishes, `_process` checks `path`. If it is not empty, it pops the next node and calls `move_to`. Each new hop starts from the node just reached, because `move_to` reads `current_node` at call time.

The result is a dot that walks edge by edge, pausing only at nodes, never cutting across the diamond.

### 9.3 Preventing overlapping moves

Two guards keep movement sane:

- A click is ignored while `is_moving` is true.
- `move_to` itself refuses to start if `is_moving` is true.

The second guard matters for chaining: the arrival block clears `is_moving` first, then calls `move_to` for the next hop. If the order were reversed, the chain would stop after one hop.

Ignoring clicks during a move is a deliberate choice. The alternatives are to queue the click after the current route, or to recompute the route from the dot's current position. Both are reasonable, and re-routing mid-edge would be the next enhancement.

---

## 10. Testing

The project was run headless to catch script errors, then played for the visual and interaction checks. Headless only proves the script loads and runs; it cannot judge the picture, so the interaction list below was checked by hand.

| Check | Expected result |
| --- | --- |
| Launch | Nine white nodes, twelve black lines, red dot on the centre node |
| Hover a node | Pale ring appears, disappears when the pointer leaves |
| Click an adjacent node | Dot slides directly to it in about 0.4 seconds |
| Click node 8 from node 4 | Dot walks 4, then 5, then 8 |
| Click node 0 from node 4 | Dot walks 4, then 3, then 0 |
| Click a far corner | Dot passes through intermediate nodes, never cuts across |
| Click the current node | Nothing happens |
| Click empty space | Nothing happens |
| Click while moving | Nothing happens, the current move finishes cleanly |
| Rapid double click | Only one move starts |
| Click a line between nodes | Nothing happens, because the click is more than 30 pixels from a node |

Known limitation: the diamond is centred once in `_ready`. Resizing the window can shift it. A `size_changed` handler or a recentre check in `_process` would fix that.

---

## 11. Tradeoffs and next steps

- **Resize handling:** recentre on viewport size change.
- **Weighted edges:** give each edge a cost and switch BFS to Dijkstra or A*.
- **Adjacency list:** build neighbours once in `_ready` instead of scanning edges per lookup.
- **Queue efficiency:** `Array.pop_front` shifts the array. For a large graph, use an index pointer over the array or a proper deque.
- **Clicking anywhere on a line:** invert the isometric projection to turn a screen point into a cell, then snap to the nearest point on the nearest edge.
- **Diagonal edges:** add the four corner-to-corner pairs to `EDGES`. The drawing and search need no other changes.
- **Touch:** handle `InputEventScreenTouch` or map the click through the Input Map.
- **Multiple dots:** move this logic into a reusable class with its own state, and let the scene own a list.
- **Movement leftover:** when a hop ends, leftover frame time is discarded. With 0.41 second hops the effect is invisible, but a precise version would carry the remainder into the next hop.
- **Re-routing mid-move:** allow a new click to replace the tail of the route from the next node.
- **Camera:** a `Camera2D` would allow panning and zooming if the network grew.

---

## 12. Interview questions and answers

**Why isometric instead of top-down or 3D?**
Isometric reads as depth with pure 2D maths. It needs no models, lighting, or camera projection, which suits a small task and keeps every screen position easy to compute and reason about.

**Why one script and code drawing instead of nodes?**
The scene is a small graph. Drawing from data keeps the graph as the single source of truth and avoids dozens of nodes that would need to stay in sync. It is also easy to change the network by editing two constants.

**What does `_ready` do?**
It runs once when the scene loads. It centres the drawing and places the dot on the starting node.

**What is `delta`?**
The time since the previous frame, in seconds. Multiplying speed by `delta` makes movement framerate independent.

**How is the speed kept constant?**
Progress is advanced by `speed * delta / edge_length`. Dividing by length turns a pixel distance into a fraction of that specific edge, so long and short edges take time proportional to their length.

**Why does the dot not change `current_node` until the end?**
Until it arrives, the dot is between nodes. Keeping `current_node` as the node it left means pathfinding always starts from a real node and the visual position is the only thing in between.

**Why BFS?**
Every edge costs one hop, so BFS guarantees the fewest hops. It is simple, exact for this graph, and needs no weights or heuristic.

**Why not best-first or A*?**
There is nothing to estimate. The graph is tiny and unweighted, so a heuristic adds complexity without improving the result. BFS already finds the shortest route.

**How do you know it is the shortest route?**
BFS explores by distance rings. The first time it reaches the target, no shorter route can exist, because all shorter distances were fully explored first.

**Why did the dot take 4, 5, 8 and not 4, 7, 8?**
Both are two hops. BFS does not define which equal route wins. The neighbour discovery order comes from the edge list, and 5 is discovered before 7, so 5 becomes the parent of 8.

**What happens if two clicks arrive quickly?**
The first starts a move and sets `is_moving`. The second is ignored by the input handler and by `move_to`, so two moves never overlap.

**What happens if the target is unreachable?**
`find_path` returns an empty list and no move starts. The current grid is fully connected, so this is a defensive path for future data.

**How is a click mapped to a node?**
The viewport position is converted to local space with `to_local`, then compared with every node's local screen position. The nearest within 30 pixels wins; otherwise the click is ignored.

**Why 30 pixels?**
It is larger than the dot radius of 16, so clicking the dot always selects its node, and small enough that clicks in the middle of long lines do not trigger a move.

**What is the complexity?**
BFS is `O(V + E)`, here at most 9 nodes and 12 edges. The nearest-node scan is `O(V)`. Both are trivial at this size.

**What was the hardest part?**
Two things: getting the click into the same coordinate space as the drawing, and chaining hops without the movement guard blocking the next hop. Both came down to ordering: convert before comparing, and clear `is_moving` before starting the next move.

**What would you change with more time?**
Recentre on resize, build an adjacency list, support weighted edges with Dijkstra or A*, allow clicks anywhere on a line by inverting the projection, and re-route mid-move.

**Was AI used?**
Yes, as a tutor and reviewer. It explained the projection, coordinates, input flow, and breadth-first search, and supplied reference implementations for the pathfinding step and the polish pass. I reviewed and tested those, and wrote the rest of the code by hand.

---

## 13. Step log

1. **Project and scene:** fresh Godot 4.7 project, `Node2D` root named `Main`, `main.tscn` set as the main scene, `main.gd` attached.
2. **Projection and test dots:** added `TILE_W`, `TILE_H`, `isometric_grid`, and three coloured test dots. First run showed only one dot; the cause was the top-left origin, fixed by centring the node in `_ready`.
3. **Network:** added `NODES` and `EDGES`, and drew lines then nodes.
4. **Dot:** added `current_node` and `dot_position`, and drew a larger circle at the starting node.
5. **Movement:** added `move_to`, the `_process` progress update, `lerp`, and the arrival commit. A scripted move proved it.
6. **Click and path:** added `_unhandled_input`, `nearest_node`, `neighbors_of`, `find_path`, and the `path` queue. Clicks now walk the shortest route.
7. **Polish:** added hover detection and a hover ring, then simplified to flat named colours with no shadows.

---

## 14. AI help

AI was used as a guide on this task: explaining the isometric maths, the coordinate system, grid versus screen types, input events, and breadth-first search, and reviewing each step.

AI supplied reference implementations for the pathfinding step and the visual polish pass. I read, reviewed, and tested them before using them. The rest of the code was written by hand.

This guide was drafted with AI assistance from the actual working files, so the code shown here matches the project.

---

## Appendix: the final script

```gdscript
extends Node2D

const TILE_W := 256.0
const TILE_H := 128.0
const MOVE_SPEED := 350.0

var current_node := 4
var dot_position: Vector2
var is_moving := false
var move_start: Vector2
var move_end: Vector2
var move_target := 0
var move_t := 0.0
var path: Array[int] = []
var hover_node := -1

const NODES := {
	0: Vector2i(0, 0), 1: Vector2i(1, 0), 2: Vector2i(2, 0),
	3: Vector2i(0, 1), 4: Vector2i(1, 1), 5: Vector2i(2, 1),
	6: Vector2i(0, 2), 7: Vector2i(1, 2), 8: Vector2i(2, 2),
}

const EDGES := [
	[0, 1], [1, 2], [3, 4], [4, 5], [6, 7], [7, 8],
	[0, 3], [3, 6], [1, 4], [4, 7], [2, 5], [5, 8],
]

func _ready() -> void:
	position = get_viewport_rect().size * 0.5 + Vector2(0, -128)
	dot_position = isometric_grid(NODES[current_node])

func _process(delta: float) -> void:
	if not is_moving:
		return

	var distance := move_start.distance_to(move_end)
	move_t += (MOVE_SPEED * delta) / distance

	if move_t >= 1.0:
		move_t = 1.0
		is_moving = false
		current_node = move_target
		if path.size() > 0:
			move_to(path.pop_front())

	dot_position = move_start.lerp(move_end, move_t)
	queue_redraw()

func isometric_grid(cell: Vector2i) -> Vector2:
	return Vector2((cell.x - cell.y) * TILE_W * 0.5, (cell.x + cell.y) * TILE_H * 0.5)

func _draw() -> void:
	for edge in EDGES:
		var from: Vector2 = isometric_grid(NODES[edge[0]])
		var to: Vector2 = isometric_grid(NODES[edge[1]])
		draw_line(from, to, Color.BLACK, 6)

	for id in NODES:
		var p := isometric_grid(NODES[id])
		draw_circle(p, 8.0, Color.WHITE)
		if id == hover_node:
			draw_arc(p, 16.0, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)

	draw_circle(dot_position, 16.0, Color.RED)

func move_to(node_id: int) -> void:
	if is_moving or node_id == current_node:
		return

	move_start = isometric_grid(NODES[current_node])
	move_end = isometric_grid(NODES[node_id])
	move_target = node_id
	move_t = 0.0
	is_moving = true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var new_hover := nearest_node(to_local(event.position))
		if new_hover != hover_node:
			hover_node = new_hover
			queue_redraw()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_moving:
			return
		var local := to_local(event.position)
		var id := nearest_node(local)
		if id == -1:
			return
		path = find_path(current_node, id)
		if path.size() > 0:
			move_to(path.pop_front())

func nearest_node(local_pos: Vector2) -> int:
	var best_id := -1
	var best_dist := INF
	for id in NODES:
		var d := local_pos.distance_to(isometric_grid(NODES[id]))
		if d < best_dist:
			best_dist = d
			best_id = id
	return best_id if best_dist <= 30.0 else -1

func neighbors_of(id: int) -> Array[int]:
	var result: Array[int] = []
	for edge in EDGES:
		var a: int = edge[0]
		var b: int = edge[1]
		if a == id:
			result.append(b)
		elif b == id:
			result.append(a)
	return result

func find_path(from_id: int, to_id: int) -> Array[int]:
	var queue: Array[int] = [from_id]
	var came_from := {from_id: -1}

	while queue.size() > 0:
		var current: int = queue.pop_front()
		if current == to_id:
			break
		for n in neighbors_of(current):
			if not came_from.has(n):
				came_from[n] = current
				queue.append(n)

	if not came_from.has(to_id):
		return []

	var route: Array[int] = []
	var step := to_id
	while step != from_id:
		route.append(step)
		step = came_from[step]
	route.reverse()
	return route
```
