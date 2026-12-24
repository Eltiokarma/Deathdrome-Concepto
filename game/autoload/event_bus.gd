extends Node
## Hechos globales; sin lógica de gameplay.

signal round_intro_started(domain_id: int, round_index: int, quota: int)
signal round_state_changed(state: int)
signal round_started()
signal round_clock_tick(seconds_left: float)
signal purge_started()
signal purge_closed()
signal quota_progress_changed(runner: Runner, kills: int, quota: int)
signal quota_reached(runner: Runner)
## Vidas contadas por ronda (`round.lives_per_round`); con 0 el Runner queda fuera.
signal lives_changed(runner: Runner, lives_left: int)
signal runner_eliminated(runner: Runner)
signal runner_escaped(runner: Runner, time_left: float)
## Portal de enlace entre salas (LinkPortal): el Runner ya está en la sala de destino.
signal runner_teleported(runner: Runner, from_room: int, to_room: int)
signal round_ended(result: Dictionary)

signal runner_damaged(victim: Runner, info: DamageInfo, remaining: float)
signal runner_destroyed(victim: Runner, killer: Runner, weapon_id: StringName)
signal pilot_ejected(pilot: Node3D, owner: Runner)
signal mercy_kill(killer: Runner, victim_owner: Runner)
signal runner_respawned(runner: Runner)

signal lock_started(attacker: Runner, target: Runner, weapon_id: StringName)
signal lock_lost(attacker: Runner, target: Runner)
signal pickup_collected(runner: Runner, pickup_id: StringName)
signal inventory_changed(runner: Runner)
signal secondary_fired(runner: Runner, weapon_id: StringName)
## Defensas y triángulo misil > onda > escudo > misil.
signal defense_used(runner: Runner, defense_id: StringName)
signal shield_broken(runner: Runner)
signal shockwave_canceled(runner: Runner)
## Látigo iónico: `runner` queda aturdido `seconds` (sin dirección ni disparo).
signal runner_stunned(runner: Runner, seconds: float)
## Drenador: `victim` queda drenado (daño por segundo y barrera vacía y bloqueada).
signal runner_drained(victim: Runner, source: Runner)
signal area_changed(runner: Runner, area_id: int)
signal fusion_tower_detonated(tower: Node3D, trigger: Runner)
## Secciones antigravedad: `trigger` pulsó el botón; la sección dura `seconds`.
signal antigrav_started(zone: Node3D, trigger: Runner, seconds: float)
signal antigrav_ended(zone: Node3D)
signal score_changed(runner: Runner, delta: int, reason: StringName)

