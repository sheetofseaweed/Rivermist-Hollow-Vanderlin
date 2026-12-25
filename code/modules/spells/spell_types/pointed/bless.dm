/// TRUE when both bodies belong to one party, whatever their party protection is set to.
/mob/proc/shares_party_with(mob/other)
	return FALSE

/mob/living/carbon/shares_party_with(mob/other)
	if(!current_party || !iscarbon(other))
		return FALSE
	var/mob/living/carbon/companion = other
	return companion.current_party == current_party

/// TRUE for a body no miracle takes hold of; aimed miracles are refused on it before the cast.
/mob/living/proc/shuns_miracles()
	return HAS_TRAIT(src, TRAIT_ATHEISM_CURSE) || HAS_TRAIT(src, TRAIT_SILVER_BLESSED)

/datum/action/cooldown/spell/bless
	name = "Bless"
	desc = "Call my patron's favour down on a creature within 7 paces, and on me and my party within 2 paces of it: three creatures in all, the nearest first, and one more for each slot level above the first. For 1 minute each has +1 on every roll of body and mind, on top of Guidance. Needs concentration."
	button_icon_state = "presence"
	sound = 'sound/magic/bless.ogg'
	charge_sound = 'sound/magic/holycharging.ogg'

	cast_range = 7
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Walk in favour, and do not falter!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1.5 SECONDS
	cooldown_time = 30 SECONDS
	attack_cooldown = 0
	spell_cost = 30

	required_form = FORM_HOLY
	required_technique = TECHNIQUE_ALTERATION
	slot_level = 1
	slot_only = TRUE
	concentration = TRUE
	slot_label = "Bless"

	/// Creatures blessed by a cast at the spell's own level.
	var/base_targets = 3
	/// Tiles around the chosen creature in which party members are blessed too.
	var/bless_radius = 2
	/// Weakrefs to the blessings this caster sustains.
	var/list/blessing_refs

/datum/action/cooldown/spell/bless/Destroy()
	blessing_refs = null
	return ..()

/datum/action/cooldown/spell/bless/get_examine_effects()
	. = ..()
	. += "<b>BLESSING:</b> +1 on every roll for [DisplayTimeText(/datum/status_effect/buff/bless::duration)]"
	. += "<b>TARGETS:</b> [base_targets + get_upcast_steps()], within [bless_radius] paces of the first"

/datum/action/cooldown/spell/bless/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	return isliving(cast_on)

/datum/action/cooldown/spell/bless/before_cast(atom/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	var/mob/living/chosen = cast_on
	if(chosen.stat == DEAD)
		owner.balloon_alert(owner, "already dead!")
		return . | SPELL_CANCEL_CAST

/// The chosen creature, then the caster and party members around it from the nearest outward.
/datum/action/cooldown/spell/bless/proc/get_creatures_to_bless(mob/living/chosen)
	var/limit = base_targets + get_upcast_steps()
	var/list/found = list(chosen)
	for(var/distance in 0 to bless_radius)
		for(var/mob/living/nearby in range(distance, chosen))
			if(length(found) >= limit)
				return found
			if((nearby in found) || nearby.stat == DEAD || nearby.shuns_miracles())
				continue
			if(nearby == owner || owner.shares_party_with(nearby))
				found += nearby
	return found

/datum/action/cooldown/spell/bless/cast(mob/living/cast_on)
	. = ..()
	on_concentration_broken(CONCENTRATION_REPLACED)
	for(var/mob/living/creature as anything in get_creatures_to_bless(cast_on))
		var/datum/status_effect/blessing = creature.apply_status_effect(/datum/status_effect/buff/bless)
		if(QDELETED(blessing))
			continue
		LAZYADD(blessing_refs, WEAKREF(blessing))
		RegisterSignal(blessing, COMSIG_PARENT_QDELETING, PROC_REF(on_blessing_ended))

/// Broken concentration ends every blessing of this cast at once.
/datum/action/cooldown/spell/bless/on_concentration_broken(reason)
	var/list/ending = blessing_refs
	blessing_refs = null
	for(var/datum/weakref/blessing_ref as anything in ending)
		var/datum/status_effect/blessing = blessing_ref.resolve()
		if(blessing)
			qdel(blessing)

/// A blessing ended on its own; the last one to go frees the caster's concentration.
/datum/action/cooldown/spell/bless/proc/on_blessing_ended(datum/status_effect/source)
	SIGNAL_HANDLER
	UnregisterSignal(source, COMSIG_PARENT_QDELETING)
	if(!(source.weak_reference in blessing_refs))
		return
	LAZYREMOVE(blessing_refs, source.weak_reference)
	if(!blessing_refs)
		get_spell_slots()?.clear_concentration(src)

/datum/status_effect/buff/bless
	id = "bless"
	alert_type = /atom/movable/screen/alert/status_effect/buff/bless
	duration = 1 MINUTES
	tick_interval = STATUS_EFFECT_NO_TICK
	// Each blessing belongs to one caster's concentration, so a second caster's takes its place.
	status_type = STATUS_EFFECT_REPLACE
	var/static/mutable_appearance/sparkle = mutable_appearance('icons/effects/effects.dmi', "shieldsparkles", -HALO_LAYER)

/datum/status_effect/buff/bless/on_apply()
	. = ..()
	owner.attributes?.add_diceroll_modifier(/datum/diceroll_modifier/bless)
	owner.add_overlay(sparkle)
	owner.visible_message(span_notice("Motes of light settle on [owner]."), span_notice("A god's favour settles on me. My hand and mind are surer."))

/datum/status_effect/buff/bless/on_remove()
	. = ..()
	owner.attributes?.remove_diceroll_modifier(/datum/diceroll_modifier/bless)
	owner.cut_overlay(sparkle)
	to_chat(owner, span_warning("The blessing leaves me."))

/atom/movable/screen/alert/status_effect/buff/bless
	name = "Bless"
	desc = span_nicegreen("A god's favour is on me: +1 on every roll.")
	icon_state = "buff"

/datum/diceroll_modifier/bless
	modification = 1
	applicable_contexts = list(
		DICE_CONTEXT_PHYSICAL = TRUE,
		DICE_CONTEXT_MENTAL = TRUE,
	)
