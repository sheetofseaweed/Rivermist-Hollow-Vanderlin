/datum/action/cooldown/spell/projectile/arcyne_bolt
	name = "Arcane Bolt"
	desc = "Loose a bolt of arcane force that strikes the first creature in its path. It costs no spell slot and can be cast again as soon as the next one is charged."
	button_icon_state =  "arcane_bolt"
	sound = 'sound/magic/vlightning.ogg'

	cast_range = 12
	point_cost = 1

	invocation = "MAGIC MISSILE!!!"
	invocation_type = INVOCATION_SHOUT
	auto_aim = FALSE

	charge_time = 1 SECONDS
	charge_drain = 1
	charge_slowdown = 1.3
	cooldown_time = 5 SECONDS
	attack_cooldown = 0
	spell_cost = SPELL_CANTRIP_COST
	spell_flags = SPELL_RITUOS
	projectile_type = /obj/projectile/magic/energy/rogue3

	slot_level = 0
	required_form = FORM_ARCANE

	/// Damage before the cantrip multiplier.
	var/bolt_damage = 10

/datum/action/cooldown/spell/projectile/arcyne_bolt/get_examine_effects()
	return list("<b>DAMAGE:</b> [round(bolt_damage * get_cantrip_multiplier(), 0.1)] brute")

/datum/action/cooldown/spell/projectile/arcyne_bolt/ready_projectile(obj/projectile/to_fire, atom/target, mob/user, iteration)
	. = ..()
	// A mindless caster fires the projectile at its written strength.
	if(!owner?.mind)
		to_fire.damage *= get_rank_multiplier()
		return
	to_fire.damage = bolt_damage * get_cantrip_multiplier()
	to_fire.armor_penetration = 0

/obj/projectile/magic/energy/rogue3
	name = "arcane bolt"
	icon_state = "arcane_barrage"
	damage = 30
	damage_type = BRUTE
	armor_penetration = 10
	nodamage = FALSE
	flag = "piercing"
	woundclass = BCLASS_PIERCE
	speed = 2
	spread = 4
