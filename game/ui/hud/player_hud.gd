class_name PlayerHud
extends Control
## PUR-060: HUD del jugador (docs/05 §2 y §3). Tres grupos, cada uno en su panel con marco
## del color del Runner: la ronda arriba al centro (reloj, cuota, vidas, puntaje), y abajo a
## la izquierda las secundarias sobre lo vital (integridad y barrera). Solo lee el estado del
## juego. Lo vital y las armas se ocultan cuando la cámara activa no es la del jugador, igual
## que el radar; el panel de la ronda sigue a la vista mientras la ronda corre.

const MARGIN_PX := 16.0
## Separación entre grupos; dentro de cada panel los elementos distan bastante menos.
const GROUP_GAP_PX := 12.0

var player: Runner
var manager: RoundManager
var round_panel := HudRoundPanel.new()
var vitals := HudVitalsPanel.new()
var slots := HudWeaponSlots.new()
var compass := HitCompass.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	round_panel.name = "RoundPanel"
	vitals.name = "Vitals"
	slots.name = "WeaponSlots"
	compass.name = "HitCompass"
	compass.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(compass)
	add_child(round_panel)
	add_child(slots)
	add_child(vitals)
	vitals.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_place(vitals, MARGIN_PX, -MARGIN_PX - HudVitalsPanel.HEIGHT_PX,
			Vector2(HudVitalsPanel.WIDTH_PX, HudVitalsPanel.HEIGHT_PX))
	slots.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_place(slots, MARGIN_PX, vitals.offset_top - GROUP_GAP_PX - HudWeaponSlots.HEIGHT_PX,
			Vector2(HudWeaponSlots.WIDTH_PX, HudWeaponSlots.HEIGHT_PX))
	UserSettings.changed.connect(_on_setting_changed)
	resized.connect(_layout)
	_layout()
	refresh()


func _process(_delta: float) -> void:
	refresh()


## `round_score` y `round_respawner` son opcionales (ver `HudRoundPanel`).
func setup(
	runner: Runner, clock: RoundManager, round_progress: RoundProgress,
	round_score: RoundScore = null, round_respawner: RoundRespawner = null,
) -> void:
	player = runner
	manager = clock
	round_panel.player = runner
	round_panel.manager = clock
	round_panel.progress = round_progress
	round_panel.score = round_score
	round_panel.respawner = round_respawner
	vitals.player = runner
	slots.player = runner
	compass.player = runner


## Hay ronda en curso y la cámara activa es la del jugador (no la vista general, la de
## espectador ni el ascenso por el portal).
func should_show() -> bool:
	if not _in_round():
		return false
	var camera: Camera3D = player.get_viewport().get_camera_3d()
	return camera != null and player.is_ancestor_of(camera)


## El panel de la ronda no depende de la cámara mientras la ronda corre: quien ya escapó o
## se quedó sin vidas mira la vista general y necesita el reloj para saber cuánto falta.
func should_show_round() -> bool:
	return should_show() or (_in_round() and manager.state in [
			RoundManager.State.PLAYING, RoundManager.State.PURGE])


## Lo vital y las armas solo tienen sentido con el Runner entero; destruido queda el panel
## de la ronda, que dice cuándo reaparece.
func refresh() -> void:
	round_panel.visible = should_show_round()
	vitals.visible = should_show() and not player.health.destroyed
	slots.visible = vitals.visible
	# También después de caer: ahí es cuando sirve saber de dónde vino.
	compass.visible = should_show()


func _on_setting_changed(key: StringName) -> void:
	if key == UserSettingsStore.HUD_SCALE:
		_layout()


## El panel de la ronda va arriba al centro; con el HUD tan grande que chocaría con el
## marcador (arriba a la derecha), pasa a la esquina izquierda.
func _layout() -> void:
	var reach: float = (HudRoundPanel.WIDTH_PX * 0.5 + GROUP_GAP_PX + MatchBoard.WIDTH_PX
			+ MARGIN_PX) * UserSettings.hud_scale()
	var corner: bool = reach > size.x * 0.5
	round_panel.set_anchors_preset(
			Control.PRESET_TOP_LEFT if corner else Control.PRESET_CENTER_TOP)
	_place(round_panel, MARGIN_PX if corner else -HudRoundPanel.WIDTH_PX * 0.5, MARGIN_PX,
			Vector2(HudRoundPanel.WIDTH_PX, HudRoundPanel.HEIGHT_PX))
	for group: Control in [round_panel, vitals, slots]:
		HudDraw.scale_from_anchor(group)


func _in_round() -> bool:
	if not is_instance_valid(player) or not player.is_inside_tree() or player.stats == null:
		return false
	return manager != null and manager.state not in [
			RoundManager.State.LOADING, RoundManager.State.RESULTS]


func _place(control: Control, left: float, top: float, extent: Vector2) -> void:
	control.offset_left = left
	control.offset_top = top
	control.offset_right = left + extent.x
	control.offset_bottom = top + extent.y
