extends GutTest
## PUR-074: cuentas del benchmark. Los fps de verdad se miden en una GPU, no aquí.

var report: BenchReport


func before_each() -> void:
	report = BenchReport.new()


func test_average_counts_time_not_frames() -> void:
	_add(100, 0.01)
	_add(10, 0.1)
	assert_almost_eq(report.average_fps(), 55.0, 0.01)


func test_minimum_is_the_worst_whole_second() -> void:
	_add(300, 0.01)
	_add(25, 0.04)
	_add(300, 0.01)
	assert_between(report.minimum_fps(), 24.0, 45.0)
	assert_gt(report.average_fps(), 60.0)
	assert_eq(report.summary("AMD Radeon 680M").verdict, "no_cumple",
			"Un segundo malo no se esconde tras un buen promedio")


func test_verdict_needs_a_real_gpu() -> void:
	_add(300, 0.01)
	assert_eq(report.summary("Intel Iris Xe").verdict, "cumple")
	for name: String in ["llvmpipe (LLVM 17)", "SwiftShader Device", ""]:
		assert_eq(report.summary(name).verdict, "no_valido_sin_gpu", name)


func test_budget_uses_the_peaks() -> void:
	report.add_frame(0.01, BenchReport.MAX_TRIANGLES, 200)
	assert_true(report.summary("x").within_budget)
	report.add_frame(0.01, BenchReport.MAX_TRIANGLES + 1, 200)
	assert_false(report.summary("x").within_budget)
	assert_eq(BenchReport.new().minimum_fps(), 0.0)


func _add(count: int, seconds: float) -> void:
	for _index: int in range(count):
		report.add_frame(seconds)
