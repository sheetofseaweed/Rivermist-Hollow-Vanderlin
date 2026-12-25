/datum/action/cooldown/spell/undirected/feather_falling
	name = "Feather Falling"
	desc = "Grant yourself and any creatures adjacent to you some defense against falls."
	spell_requirements = SPELL_REQUIRES_NO_ANTIMAGIC|SPELL_REQUIRES_NO_MOVE
	button_icon_state = "jump"

	point_cost = 1

	charge_time = 1 SECONDS
	cooldown_time = 3 MINUTES
	attack_cooldown = 0
	spell_cost = 50
	spell_flags = SPELL_RITUOS

	slot_level = 1
	slot_only = TRUE
	slot_label = "Feather Falling"
	required_form = FORM_AIR
	required_technique = TECHNIQUE_ALTERATION

/datum/action/cooldown/spell/undirected/feather_falling/cast(atom/cast_on)
	. = ..()
	var/duration = get_feather_duration()
	for(var/mob/living/L in viewers(1, owner))
		L.apply_lasting_effect(/datum/status_effect/buff/featherfall, duration)

/// Length of the effect on this cast.
/datum/action/cooldown/spell/undirected/feather_falling/proc/get_feather_duration()
	return max(0, get_rank_multiplier() * 10 MINUTES) * get_upcast_duration_multiplier()
