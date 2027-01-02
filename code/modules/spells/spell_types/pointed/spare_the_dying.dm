/datum/action/cooldown/spell/spare_the_dying
	name = "Spare the Dying"
	desc = "Touch a dying creature and hold it at death's door for 30 seconds: it stops bleeding and grows no worse, and draughts do no work in it until the hold ends. Touch a creature laid low by defeat and each trauma of that defeat loses a third of the time it still needs to fade, once per trauma. Nothing is healed or cured, and no one wakes."
	button_icon_state = "deathdoor"
	sound = 'sound/magic/heal.ogg'
	charge_sound = 'sound/magic/holycharging.ogg'
	self_cast_possible = FALSE

	cast_range = 1
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Not yet. Stay with us."
	invocation_type = INVOCATION_WHISPER

	charge_time = 1 SECONDS
	cooldown_time = 10 SECONDS
	spell_cost = SPELL_CANTRIP_COST

	slot_level = 0
	required_form = FORM_HOLY
	required_technique = TECHNIQUE_RESTORATION

/datum/action/cooldown/spell/spare_the_dying/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	if(!isliving(cast_on))
		return FALSE
	var/mob/living/patient = cast_on
	if(patient.stat == DEAD)
		to_chat(owner, span_warning("I come too late. [patient] is dead."))
		return FALSE
	if(patient.mob_biotypes & MOB_UNDEAD)
		to_chat(owner, span_warning("I find no life in [patient] to hold on to."))
		return FALSE
	if(patient.is_dying() || patient.can_ease_defeat())
		return TRUE
	if(patient.has_status_effect(/datum/status_effect/defeat_knockout) || patient.has_any_defeat_trauma())
		to_chat(owner, span_warning("I can ease [patient]'s defeat no further. What remains needs time or a healer's care."))
	else
		to_chat(owner, span_warning("I see that [patient] is not dying, and no defeat weighs on [patient.p_them()]."))
	return FALSE

/datum/action/cooldown/spell/spare_the_dying/cast(mob/living/cast_on)
	. = ..()
	if(cast_on.is_dying())
		cast_on.apply_status_effect(/datum/status_effect/buff/spare_the_dying)
		owner.visible_message(
			span_notice("[owner] lays a hand on [cast_on], and [cast_on.p_their()] bleeding stills."),
			span_notice("I lay a hand on [cast_on] and hold [cast_on.p_them()] back from death."),
		)
	if(cast_on.ease_defeat())
		owner.visible_message(
			span_notice("[owner] lays a hand on [cast_on], and [cast_on.p_their()] breathing steadies."),
			span_notice("I ease the weight of defeat on [cast_on]. [cast_on.p_they(TRUE)] will recover sooner."),
			ignored_mobs = cast_on,
		)
		to_chat(cast_on, span_notice("A gentle hand eases the weight of my defeat. I will recover sooner."))

/datum/action/cooldown/spell/spare_the_dying/get_examine_effects()
	. = ..()
	. += "<b>EFFECT:</b> a dying creature neither bleeds nor worsens for [DisplayTimeText(/datum/status_effect/buff/spare_the_dying::duration)]; heals nothing"
	. += "<b>DEFEATED:</b> each defeat trauma loses a third of its remaining recovery time, once per trauma; one downed by defeat wakes with traumas already eased; does not wake or cure"

/// TRUE for a living body in critical condition.
/mob/living/proc/is_dying()
	if(stat == DEAD)
		return FALSE
	return InCritical() || undergoing_nervous_system_failure()

/// A stopped heart or too little blood to live on is also critical.
/mob/living/carbon/is_dying()
	. = ..()
	if(. || stat == DEAD)
		return
	if(undergoing_cardiac_arrest())
		return TRUE
	return blood_volume <= BLOOD_VOLUME_SURVIVE && !HAS_TRAIT(src, TRAIT_BLOODLOSS_IMMUNE) && !is_bloodless()

/// Holds a dying body as it is: stasis stops its bleeding, breath and organs until the effect ends.
/datum/status_effect/buff/spare_the_dying
	id = "spare_the_dying"
	alert_type = /atom/movable/screen/alert/status_effect/buff/spare_the_dying
	duration = 30 SECONDS
	status_type = STATUS_EFFECT_REFRESH

/datum/status_effect/buff/spare_the_dying/on_apply()
	. = ..()
	ADD_TRAIT(owner, TRAIT_STASIS, TRAIT_STATUS_EFFECT(id))
	// A blackout would wear off while the body is held, so a senseless body is kept senseless.
	if(owner.stat >= UNCONSCIOUS)
		ADD_TRAIT(owner, TRAIT_KNOCKEDOUT, TRAIT_STATUS_EFFECT(id))

/datum/status_effect/buff/spare_the_dying/on_remove()
	. = ..()
	REMOVE_TRAIT(owner, TRAIT_STASIS, TRAIT_STATUS_EFFECT(id))
	REMOVE_TRAIT(owner, TRAIT_KNOCKEDOUT, TRAIT_STATUS_EFFECT(id))

/// Stasis would hinder a body that others have healed, so the hold ends once it is no longer dying.
/datum/status_effect/buff/spare_the_dying/tick()
	if(!owner.is_dying())
		qdel(src)

/datum/status_effect/buff/spare_the_dying/get_examine_text()
	return span_notice("SUBJECTPRONOUN is held at death's door by a miracle.")

/atom/movable/screen/alert/status_effect/buff/spare_the_dying
	name = "Spared"
	desc = "Something holds me at death's door. I do not bleed, and I grow no worse."
	icon_state = "buff"
