class_name VaultObstacle
extends Node2D

## Obstáculo bóveda (HVAC, chimenea baja o tinaco) en capa 3 (SignalBus.LAYER_VAULT_ANDAMIOS).
## Grosor mínimo estricto >= 24 px anti-tunneling y borde superior-frontal blanco/cian para lectura < 150 ms.

const MIN_THICKNESS_PX: float = 24.0
const COLOR_EDGE_WHITE: Color = Color("#F5FCFF")
const COLOR_EDGE_CYAN: Color = Color("#00E5FF")

@export var obstacle_size: Vector2 = Vector2(56.0, 44.0)
@export var visual_variant: String = "hvac"

var _body: StaticBody2D = null
var _collider: CollisionShape2D = null
var _effective_size: Vector2 = Vector2(56.0, 44.0)


func _ready() -> void:
	_effective_size = Vector2(
		maxf(obstacle_size.x, MIN_THICKNESS_PX),
		maxf(obstacle_size.y, MIN_THICKNESS_PX)
	)
	add_to_group(SignalBus.GRUPO_VAULTABLES)
	_build_physics()
	_build_visual()


func _build_physics() -> void:
	_body = StaticBody2D.new()
	_body.name = "VaultBody"
	_body.collision_layer = SignalBus.LAYER_VAULT_ANDAMIOS
	_body.collision_mask = 0
	_body.add_to_group(SignalBus.GRUPO_VAULTABLES)
	add_child(_body)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = _effective_size
	_collider = CollisionShape2D.new()
	_collider.name = "VaultCollider"
	_collider.shape = shape
	_collider.position = Vector2(0.0, -_effective_size.y * 0.5)
	_body.add_child(_collider)


func _build_visual() -> void:
	var half_w: float = _effective_size.x * 0.5
	var h: float = _effective_size.y

	var body_color: Color = Color("#242C38")
	var accent_detail: Color = Color("#394657")
	if visual_variant == "chimney":
		body_color = Color("#46312C")
		accent_detail = Color("#6B463B")
	elif visual_variant == "water_tank":
		body_color = Color("#1D2A38")
		accent_detail = Color("#35506B")

	var base_poly: Polygon2D = Polygon2D.new()
	base_poly.name = "ObstacleBodyVisual"
	base_poly.color = body_color
	base_poly.polygon = PackedVector2Array([
		Vector2(-half_w, 0.0),
		Vector2(-half_w, -h),
		Vector2(half_w, -h),
		Vector2(half_w, 0.0),
	])
	add_child(base_poly)

	if visual_variant == "hvac":
		# Rejillas de ventilación industrial
		for idx: int in range(3):
			var slat_y: float = -h * (0.28 + float(idx) * 0.20)
			var slat: Line2D = Line2D.new()
			slat.width = 2.6
			slat.default_color = accent_detail
			slat.points = PackedVector2Array([
				Vector2(-half_w + 8.0, slat_y),
				Vector2(half_w - 8.0, slat_y),
			])
			add_child(slat)
	elif visual_variant == "chimney":
		# Remate superior de ladrillo
		var cap: Polygon2D = Polygon2D.new()
		cap.color = accent_detail
		cap.polygon = PackedVector2Array([
			Vector2(-half_w - 3.0, -h + 10.0),
			Vector2(-half_w - 3.0, -h),
			Vector2(half_w + 3.0, -h),
			Vector2(half_w + 3.0, -h + 10.0),
		])
		add_child(cap)
	elif visual_variant == "water_tank":
		# Bandas metálicas de refuerzo del tinaco
		for ratio: float in [0.30, 0.65]:
			var band: Line2D = Line2D.new()
			band.width = 3.0
			band.default_color = accent_detail
			band.points = PackedVector2Array([
				Vector2(-half_w, -h * ratio),
				Vector2(half_w, -h * ratio),
			])
			add_child(band)

	# Halo cian + borde superior-frontal blanco brillante (lectura < 150 ms)
	var cyan_glow: Line2D = Line2D.new()
	cyan_glow.name = "VaultEdgeGlow"
	cyan_glow.width = 7.0
	cyan_glow.default_color = Color(COLOR_EDGE_CYAN.r, COLOR_EDGE_CYAN.g, COLOR_EDGE_CYAN.b, 0.45)
	cyan_glow.points = PackedVector2Array([
		Vector2(-half_w, -h * 0.35),
		Vector2(-half_w, -h),
		Vector2(half_w, -h),
	])
	add_child(cyan_glow)

	var bright_edge: Line2D = Line2D.new()
	bright_edge.name = "VaultEdgeCore"
	bright_edge.width = 3.2
	bright_edge.default_color = COLOR_EDGE_WHITE
	bright_edge.points = PackedVector2Array([
		Vector2(-half_w, -h * 0.35),
		Vector2(-half_w, -h),
		Vector2(half_w, -h),
	])
	add_child(bright_edge)


func get_physics_body() -> StaticBody2D:
	return _body


func get_effective_size() -> Vector2:
	return _effective_size
