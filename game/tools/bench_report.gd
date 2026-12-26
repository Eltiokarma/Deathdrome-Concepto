class_name BenchReport
extends RefCounted
## Cuentas de `bench_domain01.tscn` (PUR-074), separadas de la escena para poder probarlas.
## «Mínimo» es el peor segundo completo, no el peor fotograma: un tirón suelto se lee aparte,
## en `frame_ms_p99` y `frame_ms_max`.

const TARGET_AVERAGE_FPS := 60.0
const TARGET_MINIMUM_FPS := 45.0
## Presupuesto de docs/07 §8.
const MAX_TRIANGLES: int = 150000
const MAX_DRAW_CALLS: int = 300
const SOFTWARE_RENDERERS := ["llvmpipe", "softpipe", "swiftshader", "lavapipe"]

var frames_s: Array[float] = []
var peak_triangles: int = 0
var peak_draw_calls: int = 0


func add_frame(seconds: float, triangles: int = 0, draw_calls: int = 0) -> void:
	frames_s.append(seconds)
	peak_triangles = maxi(peak_triangles, triangles)
	peak_draw_calls = maxi(peak_draw_calls, draw_calls)


func average_fps() -> float:
	var total: float = 0.0
	for frame: float in frames_s:
		total += frame
	return frames_s.size() / total if total > 0.0 else 0.0


## Fotogramas del peor segundo. Con menos de un segundo medido, el promedio.
func minimum_fps() -> float:
	var worst: float = INF
	var elapsed: float = 0.0
	var count: int = 0
	for frame: float in frames_s:
		elapsed += frame
		count += 1
		if elapsed >= 1.0:
			worst = minf(worst, count / elapsed)
			elapsed = 0.0
			count = 0
	return worst if is_finite(worst) else average_fps()


func percentile_ms(fraction: float) -> float:
	if frames_s.is_empty():
		return 0.0
	var sorted: Array[float] = frames_s.duplicate()
	sorted.sort()
	return sorted[clampi(ceili(fraction * sorted.size()) - 1, 0, sorted.size() - 1)] * 1000.0


## Sin GPU (servidor, CI) los fps no dicen nada del juego y no se emite veredicto.
static func is_software(adapter: String) -> bool:
	for name: String in SOFTWARE_RENDERERS:
		if adapter.to_lower().contains(name):
			return true
	return adapter.is_empty()


func summary(adapter: String) -> Dictionary:
	var passes: bool = (average_fps() >= TARGET_AVERAGE_FPS
			and minimum_fps() >= TARGET_MINIMUM_FPS)
	return {
		"gpu": adapter,
		"frames": frames_s.size(),
		"fps_average": snappedf(average_fps(), 0.1),
		"fps_minimum": snappedf(minimum_fps(), 0.1),
		"frame_ms_p99": snappedf(percentile_ms(0.99), 0.01),
		"frame_ms_max": snappedf(percentile_ms(1.0), 0.01),
		"peak_triangles": peak_triangles,
		"peak_draw_calls": peak_draw_calls,
		"within_budget": peak_triangles <= MAX_TRIANGLES and peak_draw_calls <= MAX_DRAW_CALLS,
		"verdict": "no_valido_sin_gpu" if is_software(adapter) else (
				"cumple" if passes else "no_cumple"),
	}
