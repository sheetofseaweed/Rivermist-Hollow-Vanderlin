/datum/action/cooldown/spell/sacred_flame
	name = "Sacred Flame"
	desc = "Burn the target with divine light. The minor form only sears, and lights no fire."
	button_icon_state = "sacredflame"
	sound = 'sound/magic/heal.ogg'
	charge_sound = 'sound/magic/holycharging.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Cleansing flames, kindle!"
	invocation_type = INVOCATION_SHOUT

	charge_required = FALSE
	cooldown_time = 10 SECONDS
	attack_cooldown = SPELL_ATTACK_COOLDOWN
	minor_at_will = TRUE
	spell_cost = 40

	required_form = FORM_HOLY
	required_technique = TECHNIQUE_DESTRUCTION
	slot_level = 1
	minor_cost = SPELL_MINOR_COST_DEFAULT
	slot_label = "Sacred Flame"

	var/stacks_to_add = 3
	/// Burn of the minor form before the cantrip multiplier.
	var/minor_burn = 10

/// The minor flame is paid in stamina like any cantrip, never in devotion.
/datum/action/cooldown/spell/sacred_flame/uses_devotion_reserve()
	return FALSE

/datum/action/cooldown/spell/sacred_flame/before_cast(atom/cast_on)
	. = ..()
	stacks_to_add = initial(stacks_to_add)
	switch(get_effect_level())
		if(2)
			stacks_to_add = 4
		if(3)
			stacks_to_add = 5
		if(4)
			stacks_to_add = 7
		if(5)
			stacks_to_add = 9

/datum/action/cooldown/spell/sacred_flame/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/sacred_flame/cast(atom/cast_on)
	. = ..()
	if(is_minor_cast())
		sear(cast_on)
		return
	if(!ismob(cast_on))
		if(cast_on.fire_act())
			owner.visible_message(
				"<font color='yellow'>[owner] points at [cast_on], igniting it with sacred flames!</font>",
				"<font color='yellow'>I point at [cast_on], igniting it with sacred flames!</font>",
			)
		else
			owner.visible_message(
				"<font color='yellow'>[owner] points at [cast_on], but it fails to catch fire.</font>",
				"<font color='yellow'>I point at [cast_on], but it fails to catch fire.</font>",
			)
		return
	if(!isliving(cast_on))
		return
	var/mob/living/heretic = cast_on
	owner.visible_message(
		"<font color='yellow'>[owner] points at [heretic], igniting [heretic.p_them()] with sacred flames!!</font>",
		"<font color='yellow'>I point at [heretic], igniting  [heretic.p_them()] with sacred flames!!</font>",
	)
	playsound(heretic, 'sound/items/flint.ogg', 150, FALSE)
	heretic.adjust_divine_fire_stacks(stacks_to_add)
	heretic.IgniteMob()

/// The minor form: a brief sear on a living target, too faint to kindle anything.
/datum/action/cooldown/spell/sacred_flame/proc/sear(atom/cast_on)
	if(!isliving(cast_on))
		to_chat(owner, span_warning("The faint flame gutters out on [cast_on]."))
		return
	var/mob/living/heretic = cast_on
	owner.visible_message(
		"<font color='yellow'>[owner] points at [heretic], and a flicker of sacred flame sears [heretic.p_them()]!</font>",
		"<font color='yellow'>I point at [heretic], and a flicker of sacred flame sears [heretic.p_them()]!</font>",
	)
	heretic.adjustFireLoss(round(minor_burn * get_cantrip_multiplier(), 1))
