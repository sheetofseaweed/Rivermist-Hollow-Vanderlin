/datum/action/cooldown/spell/projectile/fire_flare
	name = "Fire Flare"
	// The flash already covers an area; twinning is for spells with one target.
	twinnable = FALSE
	desc = "Shoot out a small ball of fire that burns what it strikes and bursts in a flash of light 1 tile wide, which can blind those who see it. It costs no spell slot."
	button_icon_state = "fireball_multi"
	sound = 'sound/magic/whiteflame.ogg'
	charge_sound = 'sound/magic/charging_fire.ogg'

	point_cost = 1

	charge_time = 2 SECONDS
	charge_drain = 1
	charge_slowdown = 0.7
	cooldown_time = 15 SECONDS
	attack_cooldown = 6 SECONDS
	spell_cost = SPELL_CANTRIP_COST
	spell_flags = SPELL_RITUOS
	projectile_type = /obj/projectile/magic/aoe/fireball/flare

	slot_level = 0
	required_form = FORM_FIRE

	/// Damage before the cantrip multiplier.
	var/flare_damage = 5

/datum/action/cooldown/spell/projectile/fire_flare/get_examine_effects()
	return list(
		"<b>DAMAGE:</b> [round(flare_damage * get_cantrip_multiplier(), 0.1)] burn",
		"<b>FLASH:</b> 1 tile around the impact",
	)

/datum/action/cooldown/spell/projectile/fire_flare/ready_projectile(obj/projectile/magic/aoe/fireball/to_fire, atom/target, mob/user, iteration)
	. = ..()
	// A mindless caster fires the projectile at its written strength.
	if(!owner?.mind)
		to_fire.damage *= get_rank_multiplier()
		return
	to_fire.damage = flare_damage * get_cantrip_multiplier()

/obj/projectile/magic/aoe/fireball/flare
	name = "spitfire"
	exp_heavy = 0
	exp_light = 0
	exp_flash = 1
	exp_fire = 0
	speed = 2.5
