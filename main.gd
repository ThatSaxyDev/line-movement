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
