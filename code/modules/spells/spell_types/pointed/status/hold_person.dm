// Hold Person: a paralysis the victim may shake off each few seconds.
/datum/action/cooldown/spell/status/hold_person
	name = "Hold Person"
	desc = "Seize a living humanoid. They roll constitution as it lands: on a success they are only slowed for 3 seconds; on a failure they are locked in place for up to 5 seconds and may break free with another roll every 1.5 seconds. Once a hold ends they cannot be held again for 20 seconds. The undead are immune, and a higher slot adds nothing. Needs concentration."
	button_icon_state = "thebends"
	sound = 'sound/magic/timestop.ogg'
	self_cast_possible = FALSE
	// One concentration target per caster, so a twinned cast would end the first hold.
	twinnable = FALSE
	// The hold length is fixed, so Extended has nothing to lengthen.
	extendable = FALSE

	invocation = "Be still!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1.5 SECONDS
	cooldown_time = 40 SECONDS
	spell_cost = 50
	status_effect = /datum/status_effect/debuff/held_person

	slot_level = 2
	slot_level_max = 2
	slot_only = TRUE
	concentration = TRUE
	slot_label = "Hold Person"
	required_form = FORM_ARCANE
	required_technique = TECHNIQUE_ILLUSION
	required_level = MASTERY_RANK_ADEPT
	extra_tradition = TRADITION_DIVINE
	learnable = TRUE

/datum/action/cooldown/spell/status/hold_person/before_cast(atom/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	// Refusing here spends neither the slot nor the cooldown.
	if(!ishuman(cast_on))
		owner.balloon_alert(owner, "only works on people!")
		return . | SPELL_CANCEL_CAST
	var/mob/living/carbon/human/victim = cast_on
	if(victim.stat == DEAD || (victim.mob_biotypes & MOB_UNDEAD))
		owner.balloon_alert(owner, "no living will to seize!")
		return . | SPELL_CANCEL_CAST
	if(!can_see(owner, victim, get_cast_range()))
		owner.balloon_alert(owner, "can't see them!")
		return . | SPELL_CANCEL_CAST
	if(victim.has_status_effect(/datum/status_effect/debuff/held_person))
		owner.balloon_alert(owner, "already held!")
		return . | SPELL_CANCEL_CAST
	if(victim.has_status_effect(/datum/status_effect/hold_person_ward))
		owner.balloon_alert(owner, "their will is still braced!")
		return . | SPELL_CANCEL_CAST

/datum/action/cooldown/spell/status/hold_person/cast(mob/living/cast_on)
	// Antimagic flags for the landing check, then the save penalty for every constitution roll.
	extra_args = list(antimagic_flags, get_spell_save_penalty())
	return ..()

/datum/status_effect/debuff/held_person
	id = "held_person"
	alert_type = /atom/movable/screen/alert/status_effect/debuff/held_person
	duration = 5 SECONDS
	tick_interval = 0.5 SECONDS
	remove_on_fullheal = TRUE
	heal_flag_necessary = HEAL_CC_STATUS
	examine_text = span_warning("SUBJECTPRONOUN is locked rigid by an unseen force.")
	/// Time between the victim's constitution rolls to break free.
	var/break_interval = 1.5 SECONDS
	/// Paralysis renewed each tick; long enough to bridge a late tick.
	var/hold_refresh = 1 SECONDS
	/// Subtracted from every constitution requirement; set by the caster's spell at cast time.
	var/save_penalty = 0
	COOLDOWN_DECLARE(break_roll_cooldown)

/datum/status_effect/debuff/held_person/on_creation(mob/living/new_owner, duration_override, antimagic_flags = NONE, save_penalty = 0)
	src.save_penalty = save_penalty
	// A warded target shrugs the hold off before it takes; the cast stays paid.
	if(antimagic_flags && new_owner?.can_block_magic(antimagic_flags))
		new_owner.visible_message(span_warning("The arcane hold slides off [new_owner]!"), span_warning("Something grasps at my limbs and slides away."))
		playsound(new_owner, 'sound/magic/magic_nulled.ogg', 100)
		qdel(src)
		return FALSE
	// The landing roll: a success leaves only a brief slow and no hold.
	if(new_owner && passes_save(new_owner))
		new_owner.visible_message(span_warning("[new_owner] strains against the arcane hold and keeps moving!"), span_notice("I resist the hold, though my limbs drag."))
		new_owner.apply_status_effect(/datum/status_effect/debuff/hold_person_drag)
		qdel(src)
		return FALSE
	// The length is fixed; any scaled length from the spell is ignored.
	return ..(new_owner, initial(duration))

/datum/status_effect/debuff/held_person/on_apply()
	. = ..()
	COOLDOWN_START(src, break_roll_cooldown, break_interval)
	hold()
	owner.visible_message(span_danger("[owner] locks rigid, seized by arcane force!"), span_userdanger("My limbs lock in place!"))

/datum/status_effect/debuff/held_person/tick()
	if(COOLDOWN_FINISHED(src, break_roll_cooldown))
		COOLDOWN_START(src, break_roll_cooldown, break_interval)
		if(try_break_free())
			return
	hold()

/datum/status_effect/debuff/held_person/on_remove()
	. = ..()
	if(QDELETED(owner))
		return
	// Lift only the hold's own paralysis; a longer stun from elsewhere stays.
	if(owner.IsParalyzed() && owner.AmountParalyzed() <= hold_refresh)
		owner.SetParalyzed(0)
	if(owner.IsImmobilized() && owner.AmountImmobilized() <= hold_refresh)
		owner.SetImmobilized(0)
	// However the hold ended, a new one cannot take for a while.
	owner.apply_status_effect(/datum/status_effect/hold_person_ward)

/datum/status_effect/debuff/held_person/proc/hold()
	owner.Immobilize(hold_refresh)
	owner.Paralyze(hold_refresh)

/// Constitution in the mental context, the same roll that holds concentration through a wound.
/datum/status_effect/debuff/held_person/proc/passes_save(mob/living/target)
	var/result = target.diceroll(target.get_stat(STAT_CONSTITUTION) - save_penalty, context = DICE_CONTEXT_MENTAL)
	return result == DICE_SUCCESS || result == DICE_CRIT_SUCCESS

/datum/status_effect/debuff/held_person/proc/try_break_free()
	if(!passes_save(owner))
		to_chat(owner, span_warning("I strain against the hold, but it does not give."))
		return FALSE
	owner.visible_message(span_warning("[owner] wrenches free of the arcane hold!"), span_notice("I wrench free of the hold!"))
	qdel(src)
	return TRUE

/atom/movable/screen/alert/status_effect/debuff/held_person
	name = "Held"
	desc = "Arcane force locks my limbs. I can strain against it every few seconds."
	icon_state = "paralyze"

/// After a hold ends, the same mind cannot be seized again for a while.
/datum/status_effect/hold_person_ward
	id = "hold_person_ward"
	alert_type = null
	duration = 20 SECONDS
	tick_interval = STATUS_EFFECT_NO_TICK

/// The drag left on a target who resisted the hold as it landed.
/datum/status_effect/debuff/hold_person_drag
	id = "hold_person_drag"
	alert_type = null
	duration = 3 SECONDS
	tick_interval = STATUS_EFFECT_NO_TICK
	/// Added to the move delay while the drag lasts.
	var/slowdown = 1.5

/datum/status_effect/debuff/hold_person_drag/on_apply()
	. = ..()
	owner.add_movespeed_modifier(MOVESPEED_ID_STATUS_EFFECT(id), multiplicative_slowdown = slowdown)

/datum/status_effect/debuff/hold_person_drag/on_remove()
	. = ..()
	if(QDELETED(owner))
		return
	owner.remove_movespeed_modifier(MOVESPEED_ID_STATUS_EFFECT(id))
