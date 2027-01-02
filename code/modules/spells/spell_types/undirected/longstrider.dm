/datum/action/cooldown/spell/undirected/longstrider
	name = "Longstrider"
	desc = "Grant yourself and any creatures adjacent to you free movement through rough terrain."
	button_icon_state = "longstride"

	point_cost = 1
	school = SCHOOL_TRANSMUTATION

	invocation = "Walk unopposed."
	invocation_type = INVOCATION_WHISPER

	charge_time = 2 SECONDS
	charge_drain = 0
	charge_slowdown = 0.3
	cooldown_time = 60 SECONDS
	attack_cooldown = 0
	spell_cost = 50
	spell_flags = SPELL_RITUOS

	slot_level = 1
	slot_only = TRUE
	slot_label = "Longstrider"
	required_form = FORM_AIR
	required_technique = TECHNIQUE_ALTERATION

	/// Length of the effect before rank and slot scaling.
	var/base_duration = 15 MINUTES

/datum/action/cooldown/spell/undirected/longstrider/cast(atom/cast_on)
	. = ..()
	owner.visible_message(
		span_notice("[owner] mutters an incantation and a dim pulse of light radiates out from them."),
		span_notice("I mutter the incantation and a dim pulse of light radiates out from me."),
	)

	var/duration = max(0, get_rank_multiplier() * base_duration) * get_upcast_duration_multiplier()
	for(var/mob/living/L in viewers(1, owner))
		L.apply_lasting_effect(/datum/status_effect/buff/longstrider, duration)

/// Applies a timed effect for at least this length; one already running with more time left keeps it.
/mob/living/proc/apply_lasting_effect(datum/status_effect/effect_type, length)
	var/datum/status_effect/running = has_status_effect(effect_type)
	var/old_end = running?.duration
	apply_status_effect(effect_type, length)
	if(QDELETED(running) || old_end == -1)
		return
	// A plain refresh restarts the length the effect began with, not the one asked for.
	running.initial_duration = max(running.initial_duration, length)
	running.duration = max(old_end, world.time + length)

/datum/status_effect/buff/longstrider
	id = "longstrider"
	alert_type = /atom/movable/screen/alert/status_effect/buff/longstrider
	duration = 5 MINUTES

/datum/status_effect/buff/longstrider/on_apply()
	. = ..()
	ADD_TRAIT(owner, TRAIT_LONGSTRIDER, MAGIC_TRAIT)

/datum/status_effect/buff/longstrider/on_remove()
	. = ..()
	REMOVE_TRAIT(owner, TRAIT_LONGSTRIDER, MAGIC_TRAIT)

/atom/movable/screen/alert/status_effect/buff/longstrider
	name = "Longstrider"
	desc = span_nicegreen("I can easily walk through rough terrain.")
	icon_state = "buff"
