class_name DefenseKit
extends RefCounted
## Defensas de inventario (`defenses.*`): ocupan un slot de secundaria y se usan con el mismo
## botón. Escudo (absorbe láser y misil; la onda lo rompe), kit de reparación (cura por
## tramos), señuelo (desvía los misiles que te persiguen) y coraza (inmune un rato).

const IDS: Array[StringName] = [&"shield", &"repair_kit", &"decoy", &"armor_shell"]


static func is_defense(id: StringName) -> bool:
	return id in IDS


## Aplica la defensa al Runner. Devuelve false si el id no es una defensa.
static func use(runner: Runner, id: StringName) -> bool:
	if not is_instance_valid(runner) or runner.health.destroyed:
		return false
	match id:
		&"shield":
			runner.health.shield_s = Balance.get_f("defenses.shield.duration_s")
		&"repair_kit":
			runner.health.heal_over_time(Balance.get_f("defenses.repair_kit.heal"),
					Balance.get_f("defenses.repair_kit.duration_s"))
		&"decoy":
			deploy_decoy(runner)
		&"armor_shell":
			runner.health.armor_s = Balance.get_f("defenses.armor_shell.duration_s")
		_:
			return false
	EventBus.defense_used.emit(runner, id)
	return true


## Suelta una bengala detrás: los misiles que te persiguen la siguen a ella y quien te
## estaba fijando empieza de nuevo.
static func deploy_decoy(runner: Runner) -> DecoyFlare:
	var flare := DecoyFlare.new()
	runner.get_parent().add_child(flare)
	flare.global_position = (runner.global_position + Vector3.UP
			+ runner.global_basis.z * Balance.get_f("defenses.decoy.drop_back_m"))
	for node: Node in runner.get_tree().get_nodes_in_group("weapon_projectiles"):
		var missile: MissileProjectile = node as MissileProjectile
		if missile != null and missile.homing_target() == runner:
			missile.divert(flare)
	for other: Runner in runner.get_tree().get_nodes_in_group("runners"):
		if other != runner and other.missile_lock.target == runner:
			other.missile_lock.reset()
	return flare
