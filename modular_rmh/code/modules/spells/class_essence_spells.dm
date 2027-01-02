/// Job-granted versions of alchemical utility spells are innate class abilities.
/// They deliberately do not draw from an essence gauntlet; the base types still do.
/datum/action/cooldown/spell/essence/healing_spring/class_granted
	name = "Innate Healing Spring"
	desc = "Raises a spring that slowly mends everyone in sight of it for three minutes. Takes a spell slot of the second level. Raising a new spring dries up my last one."
	spell_type = NONE
	slot_level = 2
	slot_only = TRUE
	slot_label = "Healing Spring"
	spring_lifetime = 3 MINUTES
	/// The spring this caster keeps; a new one dries it up.
	var/datum/weakref/spring_ref

/datum/action/cooldown/spell/essence/healing_spring/class_granted/make_spring(turf/target_turf)
	var/obj/structure/healing_spring/old_spring = spring_ref?.resolve()
	if(old_spring)
		qdel(old_spring)
	. = ..()
	spring_ref = WEAKREF(.)

/datum/action/cooldown/spell/essence/neutralize/class_granted
	name = "Innate Neutralize"
	spell_type = NONE

/datum/action/cooldown/spell/essence/probability_warp/class_granted
	name = "Innate Probability Warp"
	spell_type = NONE

/datum/action/cooldown/spell/essence/purify_water/class_granted
	name = "Innate Purify Water"
	spell_type = NONE

/datum/action/cooldown/spell/essence/spark/class_granted
	name = "Innate Spark"
	spell_type = NONE

/datum/action/cooldown/spell/essence/toxic_cleanse/class_granted
	name = "Innate Toxic Cleanse"
	spell_type = NONE

/datum/action/cooldown/spell/essence/fire_cascade/class_granted
	name = "Innate Fire Cascade"
	spell_type = NONE

/// A functional replacement for the old cosmetic-only essence silence spell used by RMH classes.
/datum/action/cooldown/spell/pointed/silence
	name = "Silence"
	desc = "Smothers the voices of everyone within 2 tiles of a point for 10 seconds, friend and foe alike. Takes a spell slot of the first level."
	button_icon_state = "silence"
	click_to_activate = TRUE
	cast_range = 2
	cooldown_time = 30 SECONDS
	spell_type = NONE
	charge_required = FALSE
	slot_level = 1
	slot_only = TRUE
	slot_label = "Silence"
	required_form = FORM_HOLY
	required_technique = TECHNIQUE_ILLUSION

/datum/action/cooldown/spell/pointed/silence/is_valid_target(atom/cast_on)
	. = ..()
	return . && get_turf(cast_on)

/datum/action/cooldown/spell/pointed/silence/cast(atom/cast_on)
	. = ..()
	var/turf/target_turf = get_turf(cast_on)
	if(!target_turf)
		return FALSE

	owner.visible_message(span_notice("[owner] smothers the area in magical silence."))
	new /obj/effect/temp_visual/rmh_silence_zone(target_turf)
	for(var/mob/living/target in range(2, target_turf))
		target.set_silence_if_lower(10 SECONDS)
	return TRUE

/obj/effect/temp_visual/rmh_silence_zone
	name = "silence zone"
	desc = "Sound falters within the fading magical haze."
	icon = 'icons/effects/effects.dmi'
	icon_state = "shield-grey"
	alpha = 150
	duration = 10 SECONDS
