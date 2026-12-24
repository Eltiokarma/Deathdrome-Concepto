extends Node
## PUR-074: benchmark reproducible del Dominio 1. Ocho Runners (siete bots que pelean y el
## jugador aparcado) y la cámara persiguiendo a los bots, sin sincronía vertical ni tope de
## fotogramas. Imprime el informe, lo guarda en `user://bench_domain01.json` y se cierra.
##   godot --path game res://tools/bench_domain01.tscn -- --bench-seconds=60 --bench-round=3
## Con `--bots-seed=N` (1 si no se pasa) los bots parten igual en cada corrida.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const BOTS: int = 7
const DEFAULT_SECONDS := 60.0
const DEFAULT_ROUND: int = 3
## Se descarta la entrada: carga de sombreadores y bots saliendo de la zona franca.
const WARMUP_S := 10.0
const REPORT_PATH := "user://bench_domain01.json"

var report := BenchReport.new()
var sandbox: Node3D
var _seconds: float = DEFAULT_SECONDS
var _warmup_left: float = WARMUP_S
var _measured_s: float = 0.0
var _last_usec: int = 0


func _ready() -> void:
	set_process(false)
	var round_index: int = DEFAULT_ROUND
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--bench-seconds="):
			_seconds = maxf(1.0, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--bench-round="):
			round_index = clampi(arg.get_slice("=", 1).to_int(), 1, 3)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	sandbox = DOMAIN.instantiate()
	add_child(sandbox)
	await get_tree().physics_frame
	await get_tree().physics_frame
	sandbox.add_bots(BOTS)
	sandbox.start_round(round_index)
	var camera: BotsPreviewCamera = sandbox.start_bots_preview()
	camera.chase_only = true
	var clock: RoundManager = sandbox.get_node("RoundManager")
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	_last_usec = Time.get_ticks_usec()
	set_process(true)


## Se mide con el reloj del sistema: `delta` lo recorta el motor cuando un fotograma tarda.
func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var frame_s: float = (now - _last_usec) / 1000000.0
	_last_usec = now
	if _warmup_left > 0.0:
		_warmup_left -= frame_s
		return
	report.add_frame(frame_s,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	_measured_s += frame_s
	if _measured_s >= _seconds:
		_finish()


func _finish() -> void:
	set_process(false)
	var data: Dictionary = report.summary(RenderingServer.get_video_adapter_name())
	data["seconds"] = snappedf(_measured_s, 0.1)
	data["runners"] = get_tree().get_nodes_in_group("runners").size()
	data["resolution"] = str(get_window().size)
	data["cpu"] = OS.get_processor_name()
	data["engine"] = Engine.get_version_info().string
	var text: String = JSON.stringify(data, "\t")
	print("BENCH_DOMAIN01 ", text)
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
	get_tree().quit()
