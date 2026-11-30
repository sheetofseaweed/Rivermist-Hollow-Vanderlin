// Spell slot casting. A spell joins the slot economy only when it has a slot level
// and its caster's mind carries a /datum/spell_slots; everything else pays its own spell_cost.

/datum/action/cooldown/spell
	/// Base slot level 1 to 5. Null keeps legacy costing; zero marks a cantrip.
	var/slot_level = null
	/// Highest level whose profile differs; higher slots still cast at this profile.
	var/slot_level_max = SPELL_SLOT_MAX
	/// Minor form cost: devotion for the faithful, stamina for everyone else. Zero means no Minor form.
	var/minor_cost = 0
	/// Projectile fired by the Minor form of projectile spells.
	var/obj/projectile/minor_projectile_type
	/// Slot-only spells refuse Minor casting even with a Minor profile.
	var/slot_only = FALSE
	/// One concentration effect per caster; wounds can break it.
	var/concentration = FALSE
	/// Label used in slot feedback. Defaults to the name.
	var/slot_label
	/// Reactions are short answers to someone else's action, such as Counterspell or Shield.
	var/reaction = FALSE
	/// Null means no cast in progress; zero is a real Minor cast.
	var/tmp/cast_slot_level = null
	var/tmp/cast_paid = FALSE
	/// A cast paid elsewhere, such as a scroll: no slot, cost, drain, metamagic or XP.
	var/tmp/free_cast = FALSE
	/// Slot level a free cast runs at; null keeps the selection.
	var/tmp/free_cast_level

/datum/action/cooldown/spell/proc/get_spell_slots()
	RETURN_TYPE(/datum/spell_slots)
	var/mob/living/caster = owner
	if(!istype(caster))
		return null
	return caster.mind?.spell_slots

/datum/action/cooldown/spell/proc/uses_spell_slots()
	var/datum/spell_slots/slots = get_spell_slots()
	return slot_level > 0 && slots && slots.has_slot_ladder()

/// Twin casts and scroll casts were paid elsewhere.
/datum/action/cooldown/spell/proc/is_free_cast()
	return twin_cast_active || free_cast

/// The level locked for the cast in progress, or the caster's selection.
/datum/action/cooldown/spell/proc/get_cast_level()
	if(!isnull(cast_slot_level))
		return cast_slot_level
	if(free_cast && !isnull(free_cast_level))
		return free_cast_level
	var/datum/spell_slots/slots = get_spell_slots()
	if(!slots)
		return null
	return slots.get_selected_level()

/// Level for scaling tables: the cast level clamped to the profile range. Null outside slot casting.
/datum/action/cooldown/spell/proc/get_effect_level()
	if(!uses_spell_slots())
		return null
	var/level = get_cast_level()
	if(isnull(level) || level == SPELL_SLOT_MINOR)
		return level
	return clamp(level, slot_level, slot_level_max)

/// TRUE only for a Minor cast in progress; a legacy cast (null level) is not Minor.
/datum/action/cooldown/spell/proc/is_minor_cast()
	var/level = get_effect_level()
	return !isnull(level) && level == SPELL_SLOT_MINOR

/datum/action/cooldown/spell/proc/get_slot_label()
	return slot_label || name

/// Slot levels above the spell's own level on the cast in progress, capped by slot_level_max.
/datum/action/cooldown/spell/proc/get_upcast_steps()
	var/level = get_effect_level()
	if(isnull(level) || level == SPELL_SLOT_MINOR)
		return 0
	return max(level - slot_level, 0)

/// Damage or healing multiplier for an upcast: a quarter more per step.
/datum/action/cooldown/spell/proc/get_upcast_multiplier()
	return 1 + UPCAST_MAGNITUDE_STEP * get_upcast_steps()

/// Duration multiplier for an upcast: half as long again per step.
/datum/action/cooldown/spell/proc/get_upcast_duration_multiplier()
	return 1 + UPCAST_DURATION_STEP * get_upcast_steps()

/datum/action/cooldown/spell/proc/get_minor_cost()
	return minor_cost

/// Cost line for a slot caster: the slot level, and the Minor form's price when it has one.
/datum/action/cooldown/spell/proc/get_slot_cost_text()
	. = "a level [slot_level] spell slot"
	if(slot_level < SPELL_SLOT_MAX)
		. += " or higher"
	var/minor_price = get_minor_cost()
	if(slot_only || minor_price <= 0)
		return
	if(uses_devotion_reserve())
		. += "; minor form [minor_price] devotion"
	else
		. += "; minor form [round(get_stamina_price(minor_price), 0.1)] stamina"

/// The caster's casting stat modifier; zero for casters without a class stat.
/datum/action/cooldown/spell/proc/get_casting_modifier()
	return get_spell_slots()?.get_casting_modifier() || 0

/// Points taken off a target's roll to resist this spell; a weak caster adds points instead.
/datum/action/cooldown/spell/proc/get_spell_save_penalty()
	return get_casting_modifier()

/// Damage, healing and duration multiplier from the casting stat.
/datum/action/cooldown/spell/proc/get_casting_stat_multiplier()
	return 1 + CASTING_STAT_POWER_STEP * get_casting_modifier()

/// Skill multiplier with the casting stat: 0.9 at no rank, 1.2 at legendary. Slotless casters use the spell's own skill.
/datum/action/cooldown/spell/proc/get_rank_multiplier()
	var/datum/spell_slots/slots = get_spell_slots()
	if(slots && slots.has_slot_ladder())
		return (0.9 + 0.05 * slots.get_rank()) * get_casting_stat_multiplier()
	var/mob/living/caster = owner
	// Skill-less abilities, such as organ or racial spells, stay neutral.
	if(!istype(caster) || !associated_skill)
		return 1
	return (0.9 + 0.05 * clamp(round(caster.get_skill_level(associated_skill)), SKILL_RANK_NONE, SKILL_RANK_LEGENDARY)) * get_casting_stat_multiplier()

/// Gear magnitude for the cast in progress, already capped.
/datum/action/cooldown/spell/proc/get_gear_multiplier()
	return clamp(spell_magnitude_modifier, 0.5, SPELLMOD_MAGNITUDE_CAP)

/// Cantrip and Minor scaling with the casting stat: x1 until journeyman, x1.5 until master, x2 after.
/datum/action/cooldown/spell/proc/get_cantrip_multiplier()
	var/datum/spell_slots/slots = get_spell_slots()
	var/rank = (slots && slots.has_slot_ladder()) ? slots.get_rank() : 0
	var/rank_scaling = 1
	if(rank >= SKILL_RANK_MASTER)
		rank_scaling = 2
	else if(rank >= SKILL_RANK_JOURNEYMAN)
		rank_scaling = 1.5
	return rank_scaling * get_casting_stat_multiplier()

/datum/action/cooldown/spell/proc/slot_can_cast(feedback = TRUE)
	var/mob/living/caster = owner
	var/datum/spell_slots/slots = get_spell_slots()
	if(!istype(caster) || !slots)
		return FALSE
	if(cast_paid || is_free_cast())
		return TRUE
	// The forsaken keep their slots, but no god answers a miracle.
	if(spell_type == SPELL_MIRACLE && ishuman(caster))
		var/mob/living/carbon/human/believer = caster
		if(believer.cleric?.forsaken)
			if(feedback)
				caster.balloon_alert(caster, "the gods do not answer!")
			return FALSE
	var/level = get_cast_level()
	if(level == SPELL_SLOT_MINOR)
		var/cost = get_minor_cost()
		if(slot_only || cost <= 0)
			if(feedback)
				to_chat(caster, span_warning("[get_slot_label()] requires a spell slot; it has no minor form."))
			return FALSE
		// A Minor miracle draws devotion when the caster has a datum, else stamina like any Minor cast.
		if(uses_devotion_reserve())
			var/mob/living/carbon/human/faithful = caster
			if(!faithful.cleric.check_devotion(cost))
				if(feedback)
					caster.balloon_alert(caster, "not enough devotion for a minor miracle!")
				return FALSE
			return TRUE
		if(!has_stamina_for(get_stamina_price(cost)))
			if(feedback)
				caster.balloon_alert(caster, "too winded for a minor cast!")
			return FALSE
		return TRUE
	if(level < slot_level)
		if(feedback)
			to_chat(caster, span_warning("[get_slot_label()] requires a level [slot_level] or higher slot."))
		return FALSE
	return slots.can_spend(level, feedback)

/// Minor miracles pay devotion only for casters who carry a devotion datum.
/datum/action/cooldown/spell/proc/uses_devotion_reserve()
	if(spell_type != SPELL_MIRACLE || !ishuman(owner))
		return FALSE
	var/mob/living/carbon/human/faithful = owner
	return !isnull(faithful.cleric)

/// Pays once, after validation and before the effect. Cancelling earlier is free.
/datum/action/cooldown/spell/proc/pay_slot_cast()
	if(cast_paid)
		return FALSE
	var/mob/living/caster = owner
	// Twin casts reuse the first cast's level and scroll casts run at their own; neither pays again.
	if(twin_cast_active)
		cast_slot_level = isnull(twin_level) ? get_cast_level() : twin_level
		cast_paid = TRUE
		caster.balloon_alert(caster, "[get_slot_label()]: twinned")
		return TRUE
	if(free_cast)
		cast_slot_level = get_cast_level()
		cast_paid = TRUE
		return TRUE
	if(!slot_can_cast())
		return FALSE
	var/datum/spell_slots/slots = get_spell_slots()
	cast_slot_level = get_cast_level()
	// HUD and stamina signals may ask whether this action is available during payment.
	cast_paid = TRUE
	if(cast_slot_level == SPELL_SLOT_MINOR)
		if(uses_devotion_reserve())
			var/mob/living/carbon/human/faithful = caster
			faithful.cleric.update_devotion(-get_minor_cost())
			caster.balloon_alert(caster, "[get_slot_label()]: minor, devotion")
		else
			pay_stamina_price(get_minor_cost())
			caster.balloon_alert(caster, "[get_slot_label()]: minor")
		return TRUE
	if(!slots.spend(cast_slot_level))
		cast_paid = FALSE
		return FALSE
	record_magic_worked(cast_slot_level * SPELL_SLOT_LEVEL_WEIGHT)
	caster.balloon_alert(caster, "[get_slot_label()]: level [cast_slot_level]")
	return TRUE

/datum/action/cooldown/spell/proc/clear_slot_cast()
	cast_slot_level = null
	cast_paid = FALSE
	twin_cast_active = FALSE

/// Ends this spell's concentration effect. Subtypes end their effect in on_concentration_broken.
/datum/action/cooldown/spell/proc/break_concentration(reason)
	get_spell_slots()?.clear_concentration(src)
	on_concentration_broken(reason)

/datum/action/cooldown/spell/proc/on_concentration_broken(reason)
	return
