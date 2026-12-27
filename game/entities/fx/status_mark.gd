class_name StatusMark
extends Node3D
## Marca que un estado deja sobre el Runner mientras dura, para que se lea desde fuera y no
## solo en el HUD de la víctima. Aturdido: tres chispas que giran sobre el casco. Drenado:
## un aro a ras de suelo que se cierra sobre el Runner una y otra vez.

enum Kind { STUN, DRAIN }

const SPARKS := 3
const SPARK_RADIUS_M := 0.16
const ORBIT_RADIUS_M := 0.9
const ORBIT_HEIGHT_M := 1.3
const ORBIT_TURNS_PER_S := 1.5
const RING_RADIUS_M := 1.7
const RING_THICKNESS_M := 0.08
const RING_HEIGHT_M := 0.45
const RING_PERIOD_S := 0.5
const RING_MIN_SCALE := 0.4

var kind: Kind = Kind.STUN
var _clock: float = 0.0


## Agregar al modelo del Runner antes de llamar setup.
func setup(mark_kind: Kind, tint: Color) -> void:
	kind = mark_kind
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	if kind == Kind.STUN:
		position.y = ORBIT_HEIGHT_M
		for index: int in range(SPARKS):
			var ball := SphereMesh.new()
			ball.radius = SPARK_RADIUS_M
			ball.height = SPARK_RADIUS_M * 2.0
			ball.radial_segments = 8
			ball.rings = 4
			ball.material = material
			var spark := MeshInstance3D.new()
			spark.mesh = ball
			spark.position = Vector3(ORBIT_RADIUS_M, 0.0, 0.0).rotated(Vector3.UP,
					TAU * index / SPARKS)
			add_child(spark)
	else:
		position.y = RING_HEIGHT_M
		var torus := TorusMesh.new()
		torus.inner_radius = RING_RADIUS_M - RING_THICKNESS_M
		torus.outer_radius = RING_RADIUS_M
		torus.rings = 32
		torus.ring_segments = 6
		torus.material = material
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		add_child(ring)
	advance(0.0)


## Avanza la animación: las chispas dan vueltas; el aro se cierra y vuelve a abrirse.
func advance(delta: float) -> void:
	if is_finite(delta) and delta > 0.0:
		_clock += delta
	if kind == Kind.STUN:
		rotation.y = TAU * ORBIT_TURNS_PER_S * _clock
		return
	var closing: float = lerpf(1.0, RING_MIN_SCALE, fposmod(_clock / RING_PERIOD_S, 1.0))
	scale = Vector3(closing, 1.0, closing)
