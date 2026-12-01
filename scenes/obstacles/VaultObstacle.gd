class_name VaultObstacle
extends Node2D

## Obstáculo bóveda (pipe_stack, construction_barrier, crate, hvac, chimney, steel_barrier,
## water_tank, industrial_chiller, tall_ac_unit) en capa 3 (SignalBus.LAYER_VAULT_ANDAMIOS).
## Soporta 4 rangos de altura (tiny / small / medium / large) con get_vault_style() para 5 animaciones diferenciadas.
## Grosor mínimo estricto >= 24 px anti-tunneling y borde superior-frontal blanco/cian para lectura < 150 ms.

const MIN_THICKNESS_PX: float = 24.0
const COLOR_EDGE_WHITE: Color = Color("#F5FCFF")
const COLOR_EDGE_CYAN: Color = Color("#00E5FF")
const COLOR_BOLT: Color = Color("#94A3B8")
const COLOR_CHEVRON_AMBER: Color = Color("#FFB300")
const COLOR_NEON_MAGENTA: Color = Color("#FF2A85")
const COLOR_RUST_RED: Color = Color("#B71C1C")

const LEVEL_01_VARIANTS: Array[String] = [
	"pipe_stack", "roof_hatch", "crate", "skylight", "solar_array", "hvac", "chimney", "water_tank",
]
const LEVEL_02_VARIANTS: Array[String] = [
	"cable_coil", "holo_projector", "neon_kiosk", "server_rack", "ac_billboard_unit", "satellite_dish",
]
const LEVEL_03_VARIANTS: Array[String] = [
	"rebar_bundle", "construction_barrier", "tool_chest", "concrete_mixer", "steel_barrier", "generator_unit", "tall_ac_unit", "industrial_chiller",
]

@export var obstacle_size: Vector2 = Vector2(56.0, 44.0)
@export var visual_variant: String = "hvac"
@export var vault_size_tier: String = "auto"

var _body: StaticBody2D = null
var _collider: CollisionShape2D = null
var _effective_size: Vector2 = Vector2(56.0, 44.0)
var _fan_rotors: Array[Node2D] = []
var _blink_leds: Array[Polygon2D] = []
var _anim_clock: float = 0.0


func _ready() -> void:
	_effective_size = _compute_effective_size()
	add_to_group(SignalBus.GRUPO_VAULTABLES)
	_build_physics()
	_build_visual()


func _process(delta: float) -> void:
	_anim_clock += delta
	for rotor: Node2D in _fan_rotors:
		if is_instance_valid(rotor):
			rotor.rotation += delta * 5.2
	for idx: int in range(_blink_leds.size()):
		var led: Polygon2D = _blink_leds[idx]
		if is_instance_valid(led):
			var p: float = 0.30 + 0.70 * maxf(sin(_anim_clock * 6.0 + float(idx) * 1.4), 0.0)
			led.modulate = Color(1.0, 1.0, 1.0, p)


func _compute_effective_size() -> Vector2:
	return Vector2(
		maxf(obstacle_size.x, MIN_THICKNESS_PX),
		maxf(obstacle_size.y, MIN_THICKNESS_PX)
	)


func get_size_tier() -> String:
	if (
		vault_size_tier == "tiny"
		or vault_size_tier == "small"
		or vault_size_tier == "medium"
		or vault_size_tier == "large"
	):
		return vault_size_tier
	var sz: Vector2 = _compute_effective_size()
	if sz.y <= 30.0:
		return "tiny"
	if sz.y <= 40.0 and sz.x <= 58.0:
		return "small"
	if sz.y > 54.0 or sz.x >= 76.0:
		return "large"
	return "medium"


func get_vault_style(is_rush: bool, momentum: float) -> String:
	var tier: String = get_size_tier()
	if tier == "tiny":
		return VaultState.STYLE_HURDLE_VAULT
	if tier == "small":
		return VaultState.STYLE_SPEED_VAULT
	if tier == "large":
		return VaultState.STYLE_DASH_VAULT
	if is_rush or momentum >= 60.0:
		return VaultState.STYLE_KONG_VAULT
	return VaultState.STYLE_LAZY_VAULT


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
	_fan_rotors.clear()
	_blink_leds.clear()
	var half_w: float = _effective_size.x * 0.5
	var h: float = _effective_size.y

	var body_color: Color = Color("#242C38")
	var shade_color: Color = Color("#181F29")
	var accent_detail: Color = Color("#394657")
	match visual_variant:
		"chimney":
			body_color = Color("#46312C")
			shade_color = Color("#33211E")
			accent_detail = Color("#6B463B")
		"water_tank":
			body_color = Color("#1D2A38")
			shade_color = Color("#131D28")
			accent_detail = Color("#35506B")
		"crate":
			body_color = Color("#38342E")
			shade_color = Color("#26221E")
			accent_detail = COLOR_CHEVRON_AMBER
		"roof_hatch":
			body_color = Color("#333B47")
			shade_color = Color("#222833")
			accent_detail = COLOR_CHEVRON_AMBER
		"skylight":
			body_color = Color("#2A3544")
			shade_color = Color("#1B232E")
			accent_detail = Color("#F59E0B")
		"solar_array":
			body_color = Color("#172554")
			shade_color = Color("#0F172A")
			accent_detail = Color("#60A5FA")
		"cable_coil":
			body_color = Color("#161D2E")
			shade_color = Color("#0D1321")
			accent_detail = COLOR_NEON_MAGENTA
		"holo_projector":
			body_color = Color("#111827")
			shade_color = Color("#090E18")
			accent_detail = COLOR_EDGE_CYAN
		"neon_kiosk":
			body_color = Color("#141B2D")
			shade_color = Color("#0B101D")
			accent_detail = COLOR_NEON_MAGENTA
		"server_rack":
			body_color = Color("#0F172A")
			shade_color = Color("#070B14")
			accent_detail = COLOR_EDGE_CYAN
		"ac_billboard_unit":
			body_color = Color("#131C2E")
			shade_color = Color("#0A101D")
			accent_detail = COLOR_NEON_MAGENTA
		"satellite_dish":
			body_color = Color("#1B263B")
			shade_color = Color("#101726")
			accent_detail = COLOR_EDGE_CYAN
		"rebar_bundle":
			body_color = Color("#3A2622")
			shade_color = Color("#261816")
			accent_detail = COLOR_CHEVRON_AMBER
		"tool_chest":
			body_color = Color("#8E1B1B")
			shade_color = Color("#631212")
			accent_detail = Color("#E2E8F0")
		"concrete_mixer":
			body_color = Color("#374151")
			shade_color = Color("#1F2937")
			accent_detail = Color("#F59E0B")
		"generator_unit":
			body_color = Color("#7C2D12")
			shade_color = Color("#541D0B")
			accent_detail = COLOR_CHEVRON_AMBER
		"industrial_chiller":
			body_color = Color("#1E293B")
			shade_color = Color("#0F172A")
			accent_detail = Color("#475569")
		"pipe_stack":
			body_color = Color("#2A3441")
			shade_color = Color("#1B232D")
			accent_detail = Color("#64748B")
		"construction_barrier":
			body_color = Color("#3F2A1D")
			shade_color = Color("#2B1B12")
			accent_detail = Color("#FF6D00")
		"steel_barrier":
			body_color = Color("#2C3540")
			shade_color = Color("#1B222A")
			accent_detail = Color("#D84315")
		"tall_ac_unit":
			body_color = Color("#1B2636")
			shade_color = Color("#101824")
			accent_detail = Color("#475569")

	# Cuerpo principal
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

	# Panel sombreado lateral derecho para volumen 2D
	var side_shade: Polygon2D = Polygon2D.new()
	side_shade.name = "SideShade"
	side_shade.color = shade_color
	side_shade.polygon = PackedVector2Array([
		Vector2(half_w * 0.35, 0.0),
		Vector2(half_w * 0.35, -h),
		Vector2(half_w, -h),
		Vector2(half_w, 0.0),
	])
	add_child(side_shade)

	match visual_variant:
		"hvac":
			_build_hvac_details(half_w, h, accent_detail)
		"chimney":
			_build_chimney_details(half_w, h, accent_detail)
		"water_tank":
			_build_water_tank_details(half_w, h, accent_detail)
		"crate":
			_build_crate_details(half_w, h, accent_detail)
		"roof_hatch":
			_build_roof_hatch_details(half_w, h, accent_detail)
		"skylight":
			_build_skylight_details(half_w, h, accent_detail)
		"solar_array":
			_build_solar_array_details(half_w, h, accent_detail)
		"cable_coil":
			_build_cable_coil_details(half_w, h, accent_detail)
		"holo_projector":
			_build_holo_projector_details(half_w, h, accent_detail)
		"neon_kiosk":
			_build_neon_kiosk_details(half_w, h, accent_detail)
		"server_rack":
			_build_server_rack_details(half_w, h, accent_detail)
		"ac_billboard_unit":
			_build_ac_billboard_details(half_w, h, accent_detail)
		"satellite_dish":
			_build_satellite_dish_details(half_w, h, accent_detail)
		"rebar_bundle":
			_build_rebar_bundle_details(half_w, h, accent_detail)
		"tool_chest":
			_build_tool_chest_details(half_w, h, accent_detail)
		"concrete_mixer":
			_build_concrete_mixer_details(half_w, h, accent_detail)
		"generator_unit":
			_build_generator_unit_details(half_w, h, accent_detail)
		"industrial_chiller":
			_build_chiller_details(half_w, h, accent_detail)
		"pipe_stack":
			_build_pipe_stack_details(half_w, h, accent_detail)
		"construction_barrier":
			_build_construction_barrier_details(half_w, h, accent_detail)
		"steel_barrier":
			_build_steel_barrier_details(half_w, h, accent_detail)
		"tall_ac_unit":
			_build_tall_ac_unit_details(half_w, h, accent_detail)
		_:
			_build_hvac_details(half_w, h, accent_detail)

	# Halo cian + borde superior-frontal blanco brillante (lectura < 150 ms)
	var cyan_glow: Line2D = Line2D.new()
	cyan_glow.name = "VaultEdgeGlow"
	cyan_glow.width = 7.0
	cyan_glow.default_color = Color(COLOR_EDGE_CYAN.r, COLOR_EDGE_CYAN.g, COLOR_EDGE_CYAN.b, 0.48)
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


func _build_hvac_details(half_w: float, h: float, accent_detail: Color) -> void:
	var fan_center: Vector2 = Vector2(-half_w * 0.25, -h * 0.52)
	var fan_radius: float = minf(half_w * 0.42, h * 0.30)
	_add_fan_unit(fan_center, fan_radius, "FanRotor")

	for idx: int in range(3):
		var slat_y: float = -h * (0.28 + float(idx) * 0.20)
		var slat: Line2D = Line2D.new()
		slat.width = 2.4
		slat.default_color = accent_detail
		slat.points = PackedVector2Array([
			Vector2(half_w * 0.18, slat_y),
			Vector2(half_w - 6.0, slat_y),
		])
		add_child(slat)

	_add_corner_bolts(half_w, h)
	var chevron_strip: Line2D = Line2D.new()
	chevron_strip.name = "WarningChevrons"
	chevron_strip.width = 3.0
	chevron_strip.default_color = Color(COLOR_CHEVRON_AMBER.r, COLOR_CHEVRON_AMBER.g, COLOR_CHEVRON_AMBER.b, 0.72)
	chevron_strip.points = PackedVector2Array([
		Vector2(-half_w + 5.0, -4.0),
		Vector2(-half_w + 13.0, -4.0),
	])
	add_child(chevron_strip)


func _build_crate_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Caja compacta de herramientas/equipo con cruceta diagonal y cierres ámbar
	var diag: Line2D = Line2D.new()
	diag.name = "CrateBrace"
	diag.width = 2.6
	diag.default_color = Color("#57534E")
	diag.points = PackedVector2Array([
		Vector2(-half_w + 5.0, -5.0),
		Vector2(half_w - 5.0, -h + 5.0),
	])
	add_child(diag)

	var clasp_l: Polygon2D = Polygon2D.new()
	clasp_l.color = accent_detail
	clasp_l.polygon = PackedVector2Array([
		Vector2(-half_w * 0.55, -h + 5.0),
		Vector2(-half_w * 0.25, -h + 5.0),
		Vector2(-half_w * 0.25, -h + 11.0),
		Vector2(-half_w * 0.55, -h + 11.0),
	])
	add_child(clasp_l)

	var clasp_r: Polygon2D = Polygon2D.new()
	clasp_r.color = accent_detail
	clasp_r.polygon = PackedVector2Array([
		Vector2(half_w * 0.25, -h + 5.0),
		Vector2(half_w * 0.55, -h + 5.0),
		Vector2(half_w * 0.55, -h + 11.0),
		Vector2(half_w * 0.25, -h + 11.0),
	])
	add_child(clasp_r)
	_add_corner_bolts(half_w, h)


func _build_chiller_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Unidad industrial grande con doble ventilador, rejillas de disipación y patines de acero
	var fan_radius: float = minf(half_w * 0.24, h * 0.28)
	_add_fan_unit(Vector2(-half_w * 0.42, -h * 0.52), fan_radius, "FanRotorLeft")
	_add_fan_unit(Vector2(half_w * 0.14, -h * 0.52), fan_radius, "FanRotorRight")

	for idx: int in range(4):
		var slat_y: float = -h * (0.20 + float(idx) * 0.18)
		var slat: Line2D = Line2D.new()
		slat.width = 2.2
		slat.default_color = accent_detail
		slat.points = PackedVector2Array([
			Vector2(half_w * 0.48, slat_y),
			Vector2(half_w - 5.0, slat_y),
		])
		add_child(slat)

	# Patines inferiores de soporte y banda industrial ámbar
	var skid: Line2D = Line2D.new()
	skid.name = "ChillerSkid"
	skid.width = 4.0
	skid.default_color = Color("#334155")
	skid.points = PackedVector2Array([
		Vector2(-half_w - 3.0, -2.0),
		Vector2(half_w + 3.0, -2.0),
	])
	add_child(skid)

	var stripe: Line2D = Line2D.new()
	stripe.name = "ChillerAmberStripe"
	stripe.width = 3.2
	stripe.default_color = COLOR_CHEVRON_AMBER
	stripe.points = PackedVector2Array([
		Vector2(-half_w + 6.0, -7.0),
		Vector2(half_w - 6.0, -7.0),
	])
	add_child(stripe)
	_add_corner_bolts(half_w, h)


func _add_fan_unit(center: Vector2, radius: float, rotor_name: String) -> void:
	var cavity: Polygon2D = _make_circle_poly(center, radius, 12, Color("#0B1017"))
	add_child(cavity)

	var rotor: Node2D = Node2D.new()
	rotor.name = rotor_name
	rotor.position = center
	add_child(rotor)
	_fan_rotors.append(rotor)

	for blade_i: int in range(4):
		var angle: float = (PI * 0.5) * float(blade_i)
		var blade: Line2D = Line2D.new()
		blade.width = 2.5
		blade.default_color = Color("#64748B")
		blade.points = PackedVector2Array([
			Vector2.ZERO,
			Vector2(cos(angle), sin(angle)) * (radius * 0.85),
		])
		rotor.add_child(blade)


func _build_chimney_details(half_w: float, h: float, accent_detail: Color) -> void:
	var rows: int = 4
	for r: int in range(1, rows):
		var y_line: float = -h * (float(r) / float(rows))
		var mortar_h: Line2D = Line2D.new()
		mortar_h.width = 1.4
		mortar_h.default_color = Color("#241715", 0.78)
		mortar_h.points = PackedVector2Array([Vector2(-half_w, y_line), Vector2(half_w, y_line)])
		add_child(mortar_h)

		var x_offset: float = 0.0 if (r % 2 == 0) else 8.0
		var brick_seam: Line2D = Line2D.new()
		brick_seam.width = 1.4
		brick_seam.default_color = Color("#241715", 0.70)
		brick_seam.points = PackedVector2Array([
			Vector2(-half_w * 0.35 + x_offset, y_line),
			Vector2(-half_w * 0.35 + x_offset, y_line + h / float(rows)),
		])
		add_child(brick_seam)

	var collar: Line2D = Line2D.new()
	collar.name = "MetalCollar"
	collar.width = 4.0
	collar.default_color = Color("#475569")
	collar.points = PackedVector2Array([
		Vector2(-half_w - 2.0, -h * 0.56),
		Vector2(half_w + 2.0, -h * 0.56),
	])
	add_child(collar)

	var cap: Polygon2D = Polygon2D.new()
	cap.name = "ChimneyCap"
	cap.color = accent_detail
	cap.polygon = PackedVector2Array([
		Vector2(-half_w - 3.0, -h + 10.0),
		Vector2(-half_w - 3.0, -h),
		Vector2(half_w + 3.0, -h),
		Vector2(half_w + 3.0, -h + 10.0),
	])
	add_child(cap)

	var smoke: CPUParticles2D = CPUParticles2D.new()
	smoke.name = "ChimneySmoke"
	smoke.position = Vector2(0.0, -h - 2.0)
	smoke.amount = 8
	smoke.lifetime = 1.6
	smoke.direction = Vector2(-0.35, -1.0)
	smoke.spread = 22.0
	smoke.gravity = Vector2(-8.0, -16.0)
	smoke.initial_velocity_min = 18.0
	smoke.initial_velocity_max = 36.0
	smoke.scale_amount_min = 3.5
	smoke.scale_amount_max = 7.5
	smoke.color = Color("#CBD5E1", 0.24)
	add_child(smoke)
	_add_corner_bolts(half_w, h)


func _build_water_tank_details(half_w: float, h: float, accent_detail: Color) -> void:
	for leg_x: float in [-half_w * 0.65, half_w * 0.65]:
		var leg: Line2D = Line2D.new()
		leg.name = "SupportLeg"
		leg.width = 4.0
		leg.default_color = Color("#475569")
		leg.points = PackedVector2Array([
			Vector2(leg_x, 0.0),
			Vector2(leg_x, -h * 0.22),
		])
		add_child(leg)

	for ratio: float in [0.28, 0.58, 0.82]:
		var band: Line2D = Line2D.new()
		band.width = 3.2
		band.default_color = accent_detail.lightened(0.18)
		band.points = PackedVector2Array([
			Vector2(-half_w - 1.5, -h * ratio),
			Vector2(half_w + 1.5, -h * ratio),
		])
		add_child(band)

	var hatch: Polygon2D = Polygon2D.new()
	hatch.name = "TopHatch"
	hatch.color = Color("#334155")
	hatch.polygon = PackedVector2Array([
		Vector2(-half_w * 0.38, -h),
		Vector2(-half_w * 0.30, -h - 4.0),
		Vector2(half_w * 0.30, -h - 4.0),
		Vector2(half_w * 0.38, -h),
	])
	add_child(hatch)
	# Escalerilla metálica lateral de servicio
	var ladder_x: float = half_w - 8.0
	var rail: Line2D = Line2D.new()
	rail.width = 2.0
	rail.default_color = COLOR_BOLT
	rail.points = PackedVector2Array([Vector2(ladder_x, -4.0), Vector2(ladder_x, -h + 6.0)])
	add_child(rail)
	for rung_i: int in range(4):
		var ry: float = -10.0 - float(rung_i) * ((h - 18.0) / 3.0)
		var rung: Line2D = Line2D.new()
		rung.width = 1.8
		rung.default_color = COLOR_BOLT
		rung.points = PackedVector2Array([Vector2(ladder_x - 6.0, ry), Vector2(ladder_x, ry)])
		add_child(rung)
	_add_corner_bolts(half_w, h)


func _build_pipe_stack_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Haz de tuberías industriales apiladas con abrazaderas metálicas (obstáculo bajo tiny)
	var pipe_r: float = clampf(h * 0.24, 5.0, 9.0)
	var pipe_centers: Array[Vector2] = [
		Vector2(-half_w * 0.42, -pipe_r),
		Vector2(0.0, -pipe_r),
		Vector2(half_w * 0.42, -pipe_r),
		Vector2(-half_w * 0.22, -h + pipe_r),
		Vector2(half_w * 0.22, -h + pipe_r),
	]
	for center: Vector2 in pipe_centers:
		add_child(_make_circle_poly(center, pipe_r, 10, accent_detail))
		add_child(_make_circle_poly(center, pipe_r * 0.55, 8, Color("#0F172A")))

	var strap: Line2D = Line2D.new()
	strap.name = "PipeClampBand"
	strap.width = 3.2
	strap.default_color = COLOR_CHEVRON_AMBER
	strap.points = PackedVector2Array([
		Vector2(-half_w + 3.0, -h * 0.52),
		Vector2(half_w - 3.0, -h * 0.52),
	])
	add_child(strap)


func _build_construction_barrier_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Barrera baja de obra en naranja/blanco reflectante con caballetes laterales
	for leg_x: float in [-half_w + 6.0, half_w - 6.0]:
		var leg: Line2D = Line2D.new()
		leg.width = 3.5
		leg.default_color = Color("#64748B")
		leg.points = PackedVector2Array([Vector2(leg_x, 0.0), Vector2(leg_x, -h + 4.0)])
		add_child(leg)

	var board: Polygon2D = Polygon2D.new()
	board.name = "HazardBoard"
	board.color = accent_detail
	board.polygon = PackedVector2Array([
		Vector2(-half_w + 2.0, -h * 0.34),
		Vector2(-half_w + 2.0, -h + 2.0),
		Vector2(half_w - 2.0, -h + 2.0),
		Vector2(half_w - 2.0, -h * 0.34),
	])
	add_child(board)

	var stripe_x: float = -half_w + 8.0
	while stripe_x < half_w - 8.0:
		var stripe: Line2D = Line2D.new()
		stripe.width = 4.2
		stripe.default_color = COLOR_EDGE_WHITE
		stripe.points = PackedVector2Array([
			Vector2(stripe_x, -h + 3.0),
			Vector2(stripe_x - 5.0, -h * 0.36),
		])
		add_child(stripe)
		stripe_x += 14.0


func _build_steel_barrier_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Barrera de acero estructural con refuerzo en X y banda roja/óxido industrial
	var cross_a: Line2D = Line2D.new()
	cross_a.width = 3.0
	cross_a.default_color = Color("#475569")
	cross_a.points = PackedVector2Array([
		Vector2(-half_w + 6.0, -6.0),
		Vector2(half_w - 6.0, -h + 8.0),
	])
	add_child(cross_a)

	var cross_b: Line2D = Line2D.new()
	cross_b.width = 3.0
	cross_b.default_color = Color("#475569")
	cross_b.points = PackedVector2Array([
		Vector2(-half_w + 6.0, -h + 8.0),
		Vector2(half_w - 6.0, -6.0),
	])
	add_child(cross_b)

	var band: Line2D = Line2D.new()
	band.name = "SteelHazardBand"
	band.width = 5.0
	band.default_color = accent_detail
	band.points = PackedVector2Array([
		Vector2(-half_w + 4.0, -h * 0.72),
		Vector2(half_w - 4.0, -h * 0.72),
	])
	add_child(band)
	_add_corner_bolts(half_w, h)


func _build_tall_ac_unit_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Torre vertical de climatización industrial para dash_vault alto (> 54 px)
	var fan_r: float = minf(half_w * 0.40, h * 0.20)
	_add_fan_unit(Vector2(-half_w * 0.16, -h * 0.70), fan_r, "TallACFanRotor")

	for idx: int in range(5):
		var slat_y: float = -h * (0.14 + float(idx) * 0.085)
		var slat: Line2D = Line2D.new()
		slat.width = 2.4
		slat.default_color = accent_detail
		slat.points = PackedVector2Array([
			Vector2(-half_w + 7.0, slat_y),
			Vector2(half_w - 7.0, slat_y),
		])
		add_child(slat)

	var gauge: Polygon2D = _make_circle_poly(Vector2(half_w * 0.56, -h * 0.72), 4.0, 8, COLOR_CHEVRON_AMBER)
	gauge.name = "PressureGauge"
	add_child(gauge)
	_add_corner_bolts(half_w, h)


# --- Nuevas variantes temáticas de Nivel 1 (azoteas del alba) ---

func _build_roof_hatch_details(half_w: float, h: float, accent_detail: Color) -> void:
	var lid: Polygon2D = Polygon2D.new()
	lid.name = "HatchLid"
	lid.color = Color("#475569")
	lid.polygon = PackedVector2Array([
		Vector2(-half_w - 2.0, -h + 7.0),
		Vector2(-half_w - 2.0, -h),
		Vector2(half_w + 2.0, -h),
		Vector2(half_w + 2.0, -h + 7.0),
	])
	add_child(lid)

	var handle: Line2D = Line2D.new()
	handle.width = 3.0
	handle.default_color = accent_detail
	handle.points = PackedVector2Array([
		Vector2(-half_w * 0.35, -h + 12.0),
		Vector2(half_w * 0.35, -h + 12.0),
	])
	add_child(handle)
	_add_corner_bolts(half_w, h)


func _build_skylight_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Tragaluz metálico inclinado con vidrio cálido y parteluces
	var glass: Polygon2D = Polygon2D.new()
	glass.name = "SkylightGlass"
	glass.color = Color(accent_detail.r, accent_detail.g, accent_detail.b, 0.38)
	glass.polygon = PackedVector2Array([
		Vector2(-half_w + 5.0, -6.0),
		Vector2(-half_w + 10.0, -h + 5.0),
		Vector2(half_w - 10.0, -h + 5.0),
		Vector2(half_w - 5.0, -6.0),
	])
	add_child(glass)

	for m_i: int in range(3):
		var mx: float = lerpf(-half_w * 0.48, half_w * 0.48, float(m_i) / 2.0)
		var mullion: Line2D = Line2D.new()
		mullion.width = 2.4
		mullion.default_color = Color("#64748B")
		mullion.points = PackedVector2Array([Vector2(mx, -4.0), Vector2(mx * 0.85, -h + 4.0)])
		add_child(mullion)
	_add_corner_bolts(half_w, h)


func _build_solar_array_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Bastidor de acero + panel fotovoltaico cuadriculado
	var panel: Polygon2D = Polygon2D.new()
	panel.name = "SolarCells"
	panel.color = Color("#1E3A8A")
	panel.polygon = PackedVector2Array([
		Vector2(-half_w + 4.0, -h * 0.32),
		Vector2(-half_w + 4.0, -h + 3.0),
		Vector2(half_w - 4.0, -h + 3.0),
		Vector2(half_w - 4.0, -h * 0.32),
	])
	add_child(panel)

	for col_i: int in range(1, 4):
		var gx: float = lerpf(-half_w + 6.0, half_w - 6.0, float(col_i) / 4.0)
		var grid_v: Line2D = Line2D.new()
		grid_v.width = 1.6
		grid_v.default_color = Color(accent_detail.r, accent_detail.g, accent_detail.b, 0.72)
		grid_v.points = PackedVector2Array([Vector2(gx, -h + 4.0), Vector2(gx, -h * 0.34)])
		add_child(grid_v)

	var strut: Line2D = Line2D.new()
	strut.width = 3.2
	strut.default_color = Color("#64748B")
	strut.points = PackedVector2Array([
		Vector2(-half_w * 0.60, 0.0),
		Vector2(-half_w * 0.45, -h * 0.32),
		Vector2(half_w * 0.45, -h * 0.32),
		Vector2(half_w * 0.60, 0.0),
	])
	add_child(strut)


# --- Nuevas variantes temáticas de Nivel 2 (distrito de neón) ---

func _build_cable_coil_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Carrete de fibra óptica con tiras LED cian/magenta
	var radius: float = minf(half_w * 0.48, h * 0.48)
	for cx: float in [-half_w * 0.34, half_w * 0.34]:
		add_child(_make_circle_poly(Vector2(cx, -h * 0.50), radius, 10, Color("#1E293B")))
		add_child(_make_circle_poly(Vector2(cx, -h * 0.50), radius * 0.45, 8, Color("#090E18")))

	var led_strip: Line2D = Line2D.new()
	led_strip.width = 3.0
	led_strip.default_color = accent_detail
	led_strip.points = PackedVector2Array([
		Vector2(-half_w + 5.0, -h * 0.50),
		Vector2(half_w - 5.0, -h * 0.50),
	])
	add_child(led_strip)


func _build_holo_projector_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Base emisora cyberpunk + prisma holográfico translúcido
	var beam: Polygon2D = Polygon2D.new()
	beam.name = "HoloCone"
	beam.color = Color(accent_detail.r, accent_detail.g, accent_detail.b, 0.24)
	beam.polygon = PackedVector2Array([
		Vector2(-half_w * 0.42, -h),
		Vector2(-half_w * 0.85, -h - 24.0),
		Vector2(half_w * 0.85, -h - 24.0),
		Vector2(half_w * 0.42, -h),
	])
	add_child(beam)

	var emitter: Polygon2D = _make_circle_poly(Vector2(0.0, -h * 0.50), 5.0, 10, accent_detail)
	add_child(emitter)
	_blink_leds.append(emitter)

	var neon_bar: Line2D = Line2D.new()
	neon_bar.width = 2.6
	neon_bar.default_color = COLOR_NEON_MAGENTA
	neon_bar.points = PackedVector2Array([
		Vector2(-half_w + 6.0, -6.0),
		Vector2(half_w - 6.0, -6.0),
	])
	add_child(neon_bar)


func _build_neon_kiosk_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Terminal urbano luminoso con pantalla cian y cabecera magenta
	var screen: Polygon2D = Polygon2D.new()
	screen.name = "KioskScreen"
	screen.color = Color(COLOR_EDGE_CYAN.r, COLOR_EDGE_CYAN.g, COLOR_EDGE_CYAN.b, 0.36)
	screen.polygon = PackedVector2Array([
		Vector2(-half_w + 7.0, -h * 0.28),
		Vector2(-half_w + 7.0, -h * 0.78),
		Vector2(half_w * 0.38, -h * 0.78),
		Vector2(half_w * 0.38, -h * 0.28),
	])
	add_child(screen)

	var header: Line2D = Line2D.new()
	header.width = 4.0
	header.default_color = accent_detail
	header.points = PackedVector2Array([
		Vector2(-half_w + 5.0, -h + 7.0),
		Vector2(half_w - 5.0, -h + 7.0),
	])
	add_child(header)

	var led: Polygon2D = _make_circle_poly(Vector2(half_w * 0.62, -h * 0.52), 3.2, 8, COLOR_EDGE_CYAN)
	add_child(led)
	_blink_leds.append(led)


func _build_server_rack_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Gabinete de servidores con ranuras y LEDs parpadeantes
	for row_i: int in range(4):
		var ry: float = -h * (0.18 + float(row_i) * 0.20)
		var blade: Line2D = Line2D.new()
		blade.width = 2.4
		blade.default_color = Color("#334155")
		blade.points = PackedVector2Array([Vector2(-half_w + 6.0, ry), Vector2(half_w - 6.0, ry)])
		add_child(blade)

		var led_col: Color = accent_detail if row_i % 2 == 0 else COLOR_NEON_MAGENTA
		var led: Polygon2D = _make_circle_poly(Vector2(-half_w + 10.0, ry - 4.0), 2.2, 6, led_col)
		add_child(led)
		_blink_leds.append(led)
	_add_corner_bolts(half_w, h)


func _build_ac_billboard_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Enfriador industrial nocturno con doble ventilador y marco luminoso neón
	var fan_r: float = minf(half_w * 0.24, h * 0.28)
	_add_fan_unit(Vector2(-half_w * 0.36, -h * 0.50), fan_r, "NeonFanLeft")
	_add_fan_unit(Vector2(half_w * 0.24, -h * 0.50), fan_r, "NeonFanRight")

	var neon_trim: Line2D = Line2D.new()
	neon_trim.width = 3.2
	neon_trim.default_color = accent_detail
	neon_trim.points = PackedVector2Array([
		Vector2(-half_w + 4.0, -7.0),
		Vector2(half_w - 4.0, -7.0),
	])
	add_child(neon_trim)
	_add_corner_bolts(half_w, h)


func _build_satellite_dish_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Pedestal metálico + plato parabólico con transpondedor cian
	var dish: Polygon2D = Polygon2D.new()
	dish.name = "ParabolicDish"
	dish.color = Color("#334155")
	dish.polygon = PackedVector2Array([
		Vector2(-half_w * 0.72, -h * 0.65),
		Vector2(-half_w * 0.15, -h + 4.0),
		Vector2(half_w * 0.65, -h * 0.82),
		Vector2(half_w * 0.25, -h * 0.38),
	])
	add_child(dish)

	var arm: Line2D = Line2D.new()
	arm.width = 2.6
	arm.default_color = Color("#94A3B8")
	arm.points = PackedVector2Array([
		Vector2(0.0, -h * 0.68),
		Vector2(half_w * 0.38, -h - 10.0),
	])
	add_child(arm)

	var tip: Polygon2D = _make_circle_poly(Vector2(half_w * 0.38, -h - 11.0), 3.6, 8, accent_detail)
	add_child(tip)
	_blink_leds.append(tip)
	_add_corner_bolts(half_w, h)


# --- Nuevas variantes temáticas de Nivel 3 (aguja celeste en construcción) ---

func _build_rebar_bundle_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Atado de varillas de acero corrugado con flejes ámbar
	for r_i: int in range(4):
		var ry: float = -h * (0.20 + float(r_i) * 0.20)
		var bar: Line2D = Line2D.new()
		bar.width = 3.0
		bar.default_color = COLOR_RUST_RED.lightened(0.18)
		bar.points = PackedVector2Array([Vector2(-half_w + 3.0, ry), Vector2(half_w - 3.0, ry)])
		add_child(bar)

	for sx: float in [-half_w * 0.45, half_w * 0.45]:
		var strap: Line2D = Line2D.new()
		strap.width = 3.2
		strap.default_color = accent_detail
		strap.points = PackedVector2Array([Vector2(sx, -2.0), Vector2(sx, -h + 2.0)])
		add_child(strap)


func _build_tool_chest_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Cofre metálico rojo de herramientas con cajones y tiradores plateados
	for d_i: int in range(3):
		var dy: float = -h * (0.24 + float(d_i) * 0.25)
		var drawer: Line2D = Line2D.new()
		drawer.width = 2.2
		drawer.default_color = Color("#3F0B0B")
		drawer.points = PackedVector2Array([Vector2(-half_w + 5.0, dy), Vector2(half_w - 5.0, dy)])
		add_child(drawer)

		var pull: Line2D = Line2D.new()
		pull.width = 2.4
		pull.default_color = accent_detail
		pull.points = PackedVector2Array([Vector2(-half_w * 0.25, dy - 4.0), Vector2(half_w * 0.25, dy - 4.0)])
		add_child(pull)
	_add_corner_bolts(half_w, h)


func _build_concrete_mixer_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Tambor mezclador industrial con banda amarilla de obra
	var drum: Polygon2D = Polygon2D.new()
	drum.name = "MixerDrum"
	drum.color = Color("#4B5563")
	drum.polygon = PackedVector2Array([
		Vector2(-half_w * 0.72, -h * 0.28),
		Vector2(-half_w * 0.50, -h + 4.0),
		Vector2(half_w * 0.50, -h + 4.0),
		Vector2(half_w * 0.72, -h * 0.28),
	])
	add_child(drum)

	var stripe: Line2D = Line2D.new()
	stripe.width = 4.2
	stripe.default_color = accent_detail
	stripe.points = PackedVector2Array([
		Vector2(-half_w * 0.62, -h * 0.56),
		Vector2(half_w * 0.62, -h * 0.56),
	])
	add_child(stripe)
	add_child(_make_circle_poly(Vector2(-half_w * 0.52, -6.0), 5.5, 10, Color("#111827")))
	add_child(_make_circle_poly(Vector2(half_w * 0.52, -6.0), 5.5, 10, Color("#111827")))


func _build_generator_unit_details(half_w: float, h: float, accent_detail: Color) -> void:
	# Generador eléctrico de obra con tubo de escape y panel de control
	var exhaust: Line2D = Line2D.new()
	exhaust.width = 5.0
	exhaust.default_color = Color("#475569")
	exhaust.points = PackedVector2Array([
		Vector2(half_w * 0.52, -h),
		Vector2(half_w * 0.52, -h - 14.0),
		Vector2(half_w * 0.66, -h - 18.0),
	])
	add_child(exhaust)

	for idx: int in range(4):
		var ly: float = -h * (0.22 + float(idx) * 0.14)
		var louver: Line2D = Line2D.new()
		louver.width = 2.4
		louver.default_color = Color("#1F2937")
		louver.points = PackedVector2Array([Vector2(-half_w + 7.0, ly), Vector2(0.0, ly)])
		add_child(louver)

	var stripe: Line2D = Line2D.new()
	stripe.width = 4.0
	stripe.default_color = accent_detail
	stripe.points = PackedVector2Array([Vector2(-half_w + 5.0, -7.0), Vector2(half_w - 5.0, -7.0)])
	add_child(stripe)

	var status_led: Polygon2D = _make_circle_poly(Vector2(half_w * 0.45, -h * 0.65), 3.6, 8, COLOR_EDGE_CYAN)
	add_child(status_led)
	_blink_leds.append(status_led)
	_add_corner_bolts(half_w, h)


func _add_corner_bolts(half_w: float, h: float) -> void:
	var bolt_positions: Array[Vector2] = [
		Vector2(-half_w + 5.0, -h + 6.0),
		Vector2(half_w - 5.0, -h + 6.0),
		Vector2(-half_w + 5.0, -6.0),
		Vector2(half_w - 5.0, -6.0),
	]
	for pos: Vector2 in bolt_positions:
		var bolt: Polygon2D = _make_circle_poly(pos, 1.8, 6, COLOR_BOLT)
		add_child(bolt)


func _make_circle_poly(center: Vector2, radius: float, segments: int, fill_color: Color) -> Polygon2D:
	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	var verts: PackedVector2Array = PackedVector2Array()
	verts.resize(segments)
	for i: int in range(segments):
		var a: float = TAU * float(i) / float(segments)
		verts[i] = center + Vector2(cos(a), sin(a)) * radius
	poly.polygon = verts
	return poly


func get_physics_body() -> StaticBody2D:
	return _body


func get_effective_size() -> Vector2:
	return _effective_size
