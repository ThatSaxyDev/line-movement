extends Node2D

const TILE_W := 256.0
const TILE_H := 128.0
const MOVE_SPEED := 120.0

var current_node := 4
var dot_position: Vector2
var is_moving := false
var move_start: Vector2
var move_end: Vector2
var move_target := 0
var move_t := 0.0

const NODES := {
	0: Vector2i(0, 0), 1: Vector2i(1, 0), 2: Vector2i(2, 0),
	3: Vector2i(0, 1), 4: Vector2i(1, 1), 5: Vector2i(2, 1),
	6: Vector2i(0, 2), 7: Vector2i(1, 2), 8: Vector2i(2, 2),
}

const EDGES := [
	[0, 1], [1, 2], [3, 4], [4, 5], [6, 7], [7, 8],  # rows
	[0, 3], [3, 6], [1, 4], [4, 7], [2, 5], [5, 8],  # columns
]

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	position = get_viewport_rect().size * 0.5
	dot_position = isometric_grid(NODES[current_node])
	move_to(5)
	


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if not is_moving:
		return
	
	var distance := move_start.distance_to(move_end) 
	move_t += (MOVE_SPEED * delta) / distance
	
	if move_t >= 1.0:
		move_t = 1.0
		is_moving = false
		current_node = move_target
	
	dot_position = move_start.lerp(move_end, move_t)
	queue_redraw()
	
func isometric_grid(cell: Vector2i) -> Vector2:
	return Vector2((cell.x - cell.y) * TILE_W * 0.5, (cell.x + cell.y) * TILE_H * 0.5)

func _draw() -> void:
	
	for edge in EDGES:
		var from: Vector2 = isometric_grid(NODES[edge[0]])
		var to: Vector2 = isometric_grid(NODES[edge[1]])
		
		draw_line(from, to, Color.DARK_GOLDENROD, 6)
		
	for id in NODES:
		draw_circle(isometric_grid(NODES[id]), 8.0, Color(0.9, 0.92, 1.0))
		
	draw_circle(dot_position, 16.0, Color.BLACK)
	
func move_to(node_id: int) -> void:
	if is_moving or node_id == current_node:
		return
		
	move_start = isometric_grid(NODES[current_node])
	move_end = isometric_grid(NODES[node_id])
	move_target = node_id
	move_t = 0.0
	is_moving =  true
	
	
