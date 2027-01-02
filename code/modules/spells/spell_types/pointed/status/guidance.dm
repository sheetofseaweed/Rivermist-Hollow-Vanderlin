/datum/action/cooldown/spell/status/guidance
	name = "Arcane Guidance"
	desc = "Bless a creature with arcane luck for 1 minute: +1 on every roll it makes. I can guide only one creature at a time; a new blessing ends the last."
	button_icon_state = "guidance"
	sound = 'sound/magic/haste.ogg'

	point_cost = 2
	school = SCHOOL_TRANSMUTATION

	charge_time = 1.5 SECONDS
	charge_drain = 1
	charge_slowdown = 0.7
	cooldown_time = 10 SECONDS
	spell_cost = SPELL_CANTRIP_COST
	spell_flags = SPELL_RITUOS
	status_effect = /datum/status_effect/buff/guidance
	// The length is fixed, so Extended has nothing to lengthen.
	fixed_duration = TRUE
	extendable = FALSE
	// One creature at a time, so a second target would only end the first.
	twinnable = FALSE

	slot_level = 0
	slot_label = "Guidance"
	required_form = FORM_EARTH
	extra_tradition = TRADITION_DIVINE

	/// The blessing this caster holds on a creature now.
	var/datum/weakref/guidance_effect_ref

/datum/action/cooldown/spell/status/guidance/Destroy()
	guidance_effect_ref = null
	return ..()

/datum/action/cooldown/spell/status/guidance/get_examine_effects()
	. = ..()
	. += "<b>GUIDANCE:</b> +1 on every roll for [DisplayTimeText(initial(status_effect.duration))], one creature at a time"

/datum/action/cooldown/spell/status/guidance/cast(mob/living/cast_on)
	var/datum/status_effect/last_blessing = guidance_effect_ref?.resolve()
	if(!QDELETED(last_blessing))
		qdel(last_blessing)
	. = ..()
	var/datum/status_effect/blessing = cast_on.has_status_effect(/datum/status_effect/buff/guidance)
	guidance_effect_ref = blessing ? WEAKREF(blessing) : null
	if(cast_on != owner)
		owner.visible_message("[owner] mutters an incantation and [cast_on] briefly shines orange.")
	else
		owner.visible_message("[owner] mutters an incantation and they briefly shine orange.")

/datum/status_effect/buff/guidance
	id = "guidance"
	alert_type = /atom/movable/screen/alert/status_effect/buff/guidance
	duration = 1 MINUTES
	tick_interval = STATUS_EFFECT_NO_TICK
	// Each blessing belongs to the caster who gave it, so a second caster's takes the first one's place.
	status_type = STATUS_EFFECT_REPLACE
	var/static/mutable_appearance/guided = mutable_appearance('icons/effects/effects.dmi', "blessed")

/datum/status_effect/buff/guidance/on_apply()
	. = ..()
	var/mob/living/target = owner
	target.attributes?.add_diceroll_modifier(/datum/diceroll_modifier/guidance)
	target.add_overlay(guided)

/datum/status_effect/buff/guidance/on_remove()
	. = ..()
	var/mob/living/target = owner
	target.attributes?.remove_diceroll_modifier(/datum/diceroll_modifier/guidance)
	target.cut_overlay(guided)

/atom/movable/screen/alert/status_effect/buff/guidance
	name = "Guidance"
	desc = span_nicegreen("Arcane luck guides my hand and mind: +1 on every roll.")
	icon_state = "buff"
