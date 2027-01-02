/datum/action/cooldown/spell/projectile/lightning
	name = "Bolt of Lightning"
	desc = "Emit a bolt of lightning that burns a target and leaves them twitching. They roll constitution: on a failure they are paralysed for 3 seconds."
	button_icon_state = "lightning"
	sound = 'sound/magic/lightning.ogg'
	charge_sound = 'sound/magic/charging_lightning.ogg'
	sparks_amt = 5

	invocation = "THUNDER STRIKE!!!"
	invocation_type = INVOCATION_SHOUT

	cast_range = 8
	point_cost = 3

	charge_time = 3 SECONDS
	charge_drain = 1
	charge_slowdown = 0.7
	cooldown_time = 30 SECONDS
	attack_cooldown = 20 SECONDS
	spell_cost = 40
	spell_flags = SPELL_RITUOS
	projectile_type = /obj/projectile/magic/lightning

	slot_level = 1
	slot_only = TRUE
	slot_label = "Lightning Bolt"
	required_form = FORM_LIGHTNING
	required_technique = TECHNIQUE_DESTRUCTION

	/// Burn damage by slot level, before the rank multiplier.
	var/static/list/slot_damage = list(25, 35, 45, 60, 75)

/datum/action/cooldown/spell/projectile/lightning/get_examine_effects()
	if(!uses_spell_slots())
		return ..()
	return list("<b>DAMAGE:</b> [slot_damage.Join("/")] burn by slot level")

/datum/action/cooldown/spell/projectile/lightning/ready_projectile(obj/projectile/to_fire, atom/target, mob/user, iteration)
	. = ..()
	var/level = get_effect_level()
	if(isnull(level))
		return
	to_fire.damage = slot_damage[level] * get_rank_multiplier()
	if(user)
		to_chat(user, span_notice("The [get_slot_label()] forms at spell level [level]."))

/obj/projectile/magic/lightning
	name = "bolt of lightning"
	tracer_type = /obj/effect/projectile/tracer/stun
	hitscan = TRUE
	movement_type = FLYING
	projectile_piercing = PROJECTILE_PIERCE_HIT
	damage = 15
	damage_type = BURN
	nodamage = FALSE
	woundclass = BCLASS_BURN
	speed = 0.3
	light_color = "#dbe72c"
	light_outer_range =  7

/obj/projectile/magic/lightning/on_hit(atom/target, blocked, pierce_hit)
	. = ..()
	if(isliving(target))
		var/mob/living/L = target
		L.take_spell_shock(1, src, save_penalty)
		L.apply_status_effect(/datum/status_effect/debuff/electrified)
