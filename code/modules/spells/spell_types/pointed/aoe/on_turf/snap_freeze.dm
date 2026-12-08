/datum/action/cooldown/spell/aoe/on_turf/snap_freeze
	name = "Snap Freeze"
	desc = "Freeze the air in a small area in an instant."
	button_icon_state = "snapfreeze"

	point_cost = 2

	invocation = "Air be still!"
	invocation_type = INVOCATION_SHOUT
	spell_flags = SPELL_RITUOS
	charge_time = 3 SECONDS
	charge_drain = 2
	charge_slowdown = 1.3
	cooldown_time = 40 SECONDS
	spell_cost = 45

	aoe_radius = 2

	slot_level = 2
	slot_only = TRUE
	slot_label = "Snap Freeze"
	required_form = FORM_ICE
	required_technique = TECHNIQUE_DESTRUCTION
	required_level = MASTERY_RANK_ADEPT

/datum/action/cooldown/spell/aoe/on_turf/snap_freeze/cast_on_thing_in_aoe(turf/victim, atom/caster)
	new /obj/effect/temp_visual/trapice(victim)
	playsound(victim, 'sound/combat/wooshes/blunt/wooshhuge (2).ogg', 80, TRUE, soundping = TRUE)
	addtimer(CALLBACK(src, PROC_REF(do_freeze), victim, get_effect_level(), get_upcast_duration_multiplier()), 0.5 SECONDS)

/datum/action/cooldown/spell/aoe/on_turf/snap_freeze/proc/do_freeze(turf/victim, level, duration_multiplier = 1)
	var/damage = 35
	var/strength = get_rank_multiplier()
	if(!isnull(level))
		damage = round((15 + 10 * level) * get_rank_multiplier())
		strength = clamp(0.5 * level, 1, 2.5)
	// Upcasting lengthens the frostbite; the level table already sets its strength.
	var/datum/status_effect/debuff/frostbite/frost_type = /datum/status_effect/debuff/frostbite
	var/frost_duration = initial(frost_type.duration) * duration_multiplier
	new /obj/effect/temp_visual/snap_freeze(victim)
	playsound(victim, 'sound/combat/newstuck.ogg', 80, TRUE)
	victim.extinguish_turf()
	for(var/mob/living/L in victim)
		if(owner?.spares_ally(L))
			continue
		if(L.can_block_magic(MAGIC_RESISTANCE))
			L.visible_message(span_warning("The ice fades away around [L]."))
			playsound(L, 'sound/magic/magic_nulled.ogg', 100)
			continue
		L.adjustFireLoss(damage)
		L.apply_status_effect(frost_type, frost_duration, strength)
		to_chat(L, span_userdanger("The air chills your bones!"))

/obj/effect/temp_visual/trapice
	icon = 'icons/effects/effects.dmi'
	icon_state = "blueshatter"
	light_power = 1
	light_outer_range = 2
	light_color = "#4cadee"
	duration = 0.5 SECONDS

/obj/effect/temp_visual/snap_freeze
	icon = 'icons/effects/freeze.dmi'
	icon_state = "ice_shards"
	randomdir = FALSE
	duration = 1 SECONDS
