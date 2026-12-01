/datum/action/cooldown/spell/aoe/on_turf/ensnare
	name = "Ensnare"
	desc = "Tendrils of arcyne force grasp at all in an area. Each creature rolls speed: on a success it only stumbles for 1 second; on a failure it is held in place for 4 seconds, and a beast is paralysed as long. A higher slot adds nothing to it."
	button_icon_state = "ensnare"
	point_cost = 3

	invocation = "H'ld D'wn!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 2 SECONDS
	charge_drain = 2
	cooldown_time = 25 SECONDS
	spell_cost = 40
	spell_flags = SPELL_RITUOS
	aoe_radius = 4

	slot_level = 2
	slot_level_max = 2
	slot_only = TRUE
	slot_label = "Ensnare"
	required_form = FORM_ARCANE
	required_technique = TECHNIQUE_CREATION
	required_level = MASTERY_RANK_ADEPT

	var/duration = 4 SECONDS
	/// Off balance left on a victim who passes the speed roll.
	var/slip_time = 1 SECONDS
	var/delay = 0.8 SECONDS
	var/ensnare_radius = 1

/datum/action/cooldown/spell/aoe/on_turf/ensnare/cast_on_thing_in_aoe(turf/victim)
	new /obj/effect/temp_visual/slowdown_spell_aoe(victim)
	// The tendrils grab after the cast ends, so the save penalty is read now.
	addtimer(CALLBACK(src, PROC_REF(apply_slowdown), victim, duration, get_spell_save_penalty()), delay)

/datum/action/cooldown/spell/aoe/on_turf/ensnare/proc/apply_slowdown(turf/victim, hold_time, save_penalty = 0)
	if(isnull(hold_time))
		hold_time = duration
	for(var/mob/living/L in range(ensnare_radius, victim))
		if(owner?.spares_ally(L))
			continue
		if(L.can_block_magic(MAGIC_RESISTANCE))
			victim.visible_message(span_warning("The tendrils of force can't seem to latch onto [L] "))
			playsound(L, 'sound/magic/magic_nulled.ogg', 100)
			continue
		// A passed speed roll leaves only a brief stumble.
		if(L.resists_spell(STAT_SPEED, save_penalty, DICE_CONTEXT_PHYSICAL))
			L.OffBalance(slip_time)
			L.visible_message(span_warning("[L] twists free of the grasping tendrils!"), span_notice("I twist free of the tendrils, though I stumble."))
			continue
		// Beasts are also paralyzed; the guard above spares a warded beast as it spares people.
		if(isanimal(L))
			L.Paralyze(hold_time, ignore_canstun = TRUE)
		L.Immobilize(hold_time)
		L.OffBalance(hold_time)
		L.visible_message(span_warning("[L] is held by tendrils of arcyne force!"))
		new /obj/effect/temp_visual/slowdown_spell_aoe/long(get_turf(L), hold_time)

/obj/effect/temp_visual/slowdown_spell_aoe
	icon = 'icons/effects/effects.dmi'
	icon_state = "curseblob"
	duration = 0.8 SECONDS

/obj/effect/temp_visual/slowdown_spell_aoe/long
	duration = 4 SECONDS

/// The tendrils stay visible for as long as the hold lasts.
/obj/effect/temp_visual/slowdown_spell_aoe/long/Initialize(mapload, hold_time)
	if(hold_time)
		duration = hold_time
	return ..()
