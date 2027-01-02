/// Points divine magic on this body adds to its dodge and parry rolls, or takes from them.
/mob/living/proc/get_divine_defense_modifier()
	. = 0
	var/datum/status_effect/buff/shield_of_faith/ward = has_status_effect(/datum/status_effect/buff/shield_of_faith)
	if(ward)
		. += ward.defense_bonus
	var/datum/status_effect/debuff/guiding_bolt/mark = has_status_effect(/datum/status_effect/debuff/guiding_bolt)
	if(mark)
		. += mark.defense_penalty

/datum/action/cooldown/spell/status/shield_of_faith
	name = "Shield of Faith"
	desc = "Set a shimmering ward around a creature within 5 paces, or around me. For 5 minutes its dodges and parries are 2 better. Each slot level above the first lengthens the ward by half. Needs concentration."
	button_icon_state = "great_shelter"
	sound = 'sound/magic/holyshield.ogg'
	charge_sound = 'sound/magic/holycharging.ogg'

	cast_range = 5
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Faith, be a shield!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1 SECONDS
	cooldown_time = 30 SECONDS
	attack_cooldown = 0
	spell_cost = 30
	status_effect = /datum/status_effect/buff/shield_of_faith

	required_form = FORM_HOLY
	required_technique = TECHNIQUE_ALTERATION
	slot_level = 1
	slot_only = TRUE
	concentration = TRUE
	// One concentration target per caster, so a twinned cast would end the first ward.
	twinnable = FALSE
	slot_label = "Shield of Faith"

/datum/action/cooldown/spell/status/shield_of_faith/get_examine_effects()
	. = ..()
	. += "<b>WARD:</b> +[/datum/status_effect/buff/shield_of_faith::defense_bonus] on dodges and parries for [DisplayTimeText(initial(status_effect.duration) * get_upcast_duration_multiplier() * get_casting_stat_multiplier(), 1)]"

/datum/action/cooldown/spell/status/shield_of_faith/before_cast(atom/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	var/mob/living/chosen = cast_on
	if(chosen.stat == DEAD)
		owner.balloon_alert(owner, "already dead!")
		return . | SPELL_CANCEL_CAST

/datum/status_effect/buff/shield_of_faith
	id = "shield_of_faith"
	alert_type = /atom/movable/screen/alert/status_effect/buff/shield_of_faith
	duration = 5 MINUTES
	tick_interval = STATUS_EFFECT_NO_TICK
	// Each ward belongs to one caster's concentration, so a second caster's takes its place.
	status_type = STATUS_EFFECT_REPLACE
	/// Added to the warded creature's dodge and parry rolls.
	var/defense_bonus = 2
	var/static/mutable_appearance/ward = mutable_appearance('icons/effects/effects.dmi', "at_shield1", -HALO_LAYER, alpha = 60)

/datum/status_effect/buff/shield_of_faith/on_apply()
	. = ..()
	owner.add_overlay(ward)
	owner.visible_message(span_notice("A shimmering ward closes around [owner]."), span_notice("A shimmering ward closes around me."))

/datum/status_effect/buff/shield_of_faith/on_remove()
	. = ..()
	owner.cut_overlay(ward)
	to_chat(owner, span_warning("The ward around me fades."))

/atom/movable/screen/alert/status_effect/buff/shield_of_faith
	name = "Shield of Faith"
	desc = span_nicegreen("A ward of faith turns blows aside: +2 on dodges and parries.")
	icon_state = "buff"
