/datum/action/cooldown/spell/undirected/spirit_guardians
	name = "Spirit Guardians"
	desc = "Call spirits to circle me for 45 seconds. Every 2 seconds they sear each living creature within 2 paces for 8 burn and drag at its steps while it stays there. My party and I are spared. Each slot level above the third adds a quarter to the burn and half to the length. Needs concentration."
	button_icon_state = "astraflame"
	sound = 'sound/magic/revive.ogg'
	charge_sound = 'sound/magic/holycharging.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Spirits of the faithful, stand guard!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 2 SECONDS
	cooldown_time = 60 SECONDS
	attack_cooldown = SPELL_AREA_ATTACK_COOLDOWN
	spell_cost = 50

	required_form = FORM_HOLY
	required_technique = TECHNIQUE_DESTRUCTION
	slot_level = 3
	slot_only = TRUE
	concentration = TRUE
	required_level = MASTERY_RANK_EXPERT
	slot_label = "Spirit Guardians"

	/// Burn every two seconds, before the rank and slot multipliers.
	var/sear_damage = 8
	/// The spirits this caster sustains.
	var/datum/weakref/spirits_ref

/datum/action/cooldown/spell/undirected/spirit_guardians/Destroy()
	spirits_ref = null
	return ..()

/datum/action/cooldown/spell/undirected/spirit_guardians/get_examine_effects()
	. = ..()
	var/datum/status_effect/buff/spirit_guardians/spirits_type = /datum/status_effect/buff/spirit_guardians
	. += "<b>DAMAGE:</b> [round(sear_damage * get_rank_multiplier() * get_upcast_multiplier(), 0.1)] burn every [DisplayTimeText(initial(spirits_type.tick_interval))] within [initial(spirits_type.reach)] paces"
	. += "<b>LENGTH:</b> [DisplayTimeText(initial(spirits_type.duration) * get_upcast_duration_multiplier())]"

/datum/action/cooldown/spell/undirected/spirit_guardians/cast(mob/living/cast_on)
	. = ..()
	on_concentration_broken(CONCENTRATION_REPLACED)
	var/datum/status_effect/buff/spirit_guardians/spirits_type = /datum/status_effect/buff/spirit_guardians
	var/length = initial(spirits_type.duration) * get_upcast_duration_multiplier()
	var/damage = sear_damage * get_rank_multiplier() * get_upcast_multiplier()
	var/datum/status_effect/spirits = cast_on.apply_status_effect(/datum/status_effect/buff/spirit_guardians, length, damage, antimagic_flags)
	if(QDELETED(spirits))
		return
	spirits_ref = WEAKREF(spirits)
	RegisterSignal(spirits, COMSIG_PARENT_QDELETING, PROC_REF(on_spirits_gone))

/datum/action/cooldown/spell/undirected/spirit_guardians/on_concentration_broken(reason)
	var/datum/status_effect/spirits = spirits_ref?.resolve()
	spirits_ref = null
	if(spirits)
		qdel(spirits)

/// The spirits left on their own, so the caster's concentration is free.
/datum/action/cooldown/spell/undirected/spirit_guardians/proc/on_spirits_gone(datum/status_effect/source)
	SIGNAL_HANDLER
	UnregisterSignal(source, COMSIG_PARENT_QDELETING)
	if(!spirits_ref || source.weak_reference != spirits_ref)
		return
	spirits_ref = null
	get_spell_slots()?.clear_concentration(src)

/datum/status_effect/buff/spirit_guardians
	id = "spirit_guardians"
	alert_type = /atom/movable/screen/alert/status_effect/buff/spirit_guardians
	duration = 45 SECONDS
	tick_interval = 2 SECONDS
	status_type = STATUS_EFFECT_REPLACE
	examine_text = span_warning("SUBJECTPRONOUN is circled by pale spirits.")
	/// Tiles around the caster in which the spirits strike.
	var/reach = 2
	/// Burn dealt to each creature every tick.
	var/damage = 8
	/// Antimagic that turns the spirits aside.
	var/antimagic_flags = NONE
	/// Weakrefs to creatures whose wards have turned the spirits aside; they are left alone from then on.
	var/list/warded_refs
	/// The circling spirits shown around the caster.
	var/obj/effect/spirit_guardians/circle

/datum/status_effect/buff/spirit_guardians/on_creation(mob/living/new_owner, duration_override, new_damage, new_antimagic_flags = NONE)
	if(new_damage)
		damage = new_damage
	antimagic_flags = new_antimagic_flags
	return ..()

/datum/status_effect/buff/spirit_guardians/on_apply()
	. = ..()
	circle = new
	owner.vis_contents += circle
	owner.visible_message(span_warning("Pale spirits rise and circle [owner]!"), span_notice("Pale spirits rise and circle me."))

/datum/status_effect/buff/spirit_guardians/on_remove()
	. = ..()
	if(circle)
		owner.vis_contents -= circle
		QDEL_NULL(circle)
	owner.visible_message(span_notice("The spirits around [owner] fade."), span_warning("The spirits around me fade."))

/datum/status_effect/buff/spirit_guardians/Destroy()
	warded_refs = null
	return ..()

/datum/status_effect/buff/spirit_guardians/tick()
	if(owner.stat == DEAD)
		qdel(src)
		return
	for(var/mob/living/victim in range(reach, owner))
		if(!is_foe_in_reach(victim))
			continue
		if(victim.can_block_magic(antimagic_flags))
			LAZYADD(warded_refs, WEAKREF(victim))
			continue
		victim.apply_status_effect(/datum/status_effect/debuff/spirit_drag, null, src)
		victim.adjustFireLoss(damage)
		// The harm can come back on the caster and end the spell.
		if(QDELETED(src))
			return

/// TRUE for a living creature near enough that is neither the caster, a party member nor warded.
/datum/status_effect/buff/spirit_guardians/proc/is_foe_in_reach(mob/living/creature)
	if(QDELETED(owner) || creature == owner || creature.stat == DEAD)
		return FALSE
	if(creature.z != owner.z || get_dist(owner, creature) > reach)
		return FALSE
	if(owner.shares_party_with(creature))
		return FALSE
	// The caster's mount and the creatures that serve them are spared.
	if(owner.buckled == creature || creature.has_ally(owner))
		return FALSE
	return !(creature.weak_reference && (creature.weak_reference in warded_refs))

/obj/effect/spirit_guardians
	name = "circling spirits"
	icon = 'icons/effects/effects.dmi'
	icon_state = "nothing"
	layer = ABOVE_ALL_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM | KEEP_APART

/obj/effect/spirit_guardians/Initialize(mapload)
	. = ..()
	for(var/list/offset as anything in list(list(0, 44), list(38, -22), list(-38, -22)))
		var/mutable_appearance/spirit = mutable_appearance('icons/mob/mob.dmi', "ghost_yellow", alpha = 170)
		spirit.pixel_x = offset[1]
		spirit.pixel_y = offset[2]
		add_overlay(spirit)
	SpinAnimation(4 SECONDS, -1, TRUE, 36, FALSE)

/// Slows a creature for as long as it stays within reach of the spirits.
/datum/status_effect/debuff/spirit_drag
	id = "spirit_drag"
	alert_type = /atom/movable/screen/alert/status_effect/debuff/spirit_drag
	duration = STATUS_EFFECT_PERMANENT
	tick_interval = 0.5 SECONDS
	status_type = STATUS_EFFECT_UNIQUE
	/// Added to the move delay, the same as Slow adds.
	var/slowdown = 1.5
	/// The spirits that hold the creature.
	var/datum/weakref/spirits_ref

/datum/status_effect/debuff/spirit_drag/on_creation(mob/living/new_owner, duration_override, datum/status_effect/buff/spirit_guardians/spirits)
	spirits_ref = WEAKREF(spirits)
	return ..()

/datum/status_effect/debuff/spirit_drag/on_apply()
	. = ..()
	owner.add_movespeed_modifier(MOVESPEED_ID_STATUS_EFFECT(id), multiplicative_slowdown = slowdown)
	owner.visible_message(span_danger("Pale spirits claw at [owner]!"), span_userdanger("Pale spirits sear me and drag at my limbs!"))

/datum/status_effect/debuff/spirit_drag/on_remove()
	. = ..()
	owner.remove_movespeed_modifier(MOVESPEED_ID_STATUS_EFFECT(id))
	to_chat(owner, span_notice("The spirits let go of me."))

/datum/status_effect/debuff/spirit_drag/Destroy()
	spirits_ref = null
	return ..()

/datum/status_effect/debuff/spirit_drag/tick()
	var/datum/status_effect/buff/spirit_guardians/spirits = spirits_ref?.resolve()
	if(!spirits?.is_foe_in_reach(owner))
		qdel(src)

/atom/movable/screen/alert/status_effect/buff/spirit_guardians
	name = "Spirit Guardians"
	desc = span_nicegreen("Spirits circle me and sear my foes who come within two paces.")
	icon_state = "buff"

/atom/movable/screen/alert/status_effect/debuff/spirit_drag
	name = "Clawing Spirits"
	desc = "Spirits sear me and slow my steps. I must get away from the one they guard."
	icon_state = "debuff"
