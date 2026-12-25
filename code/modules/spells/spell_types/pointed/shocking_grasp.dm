/datum/action/cooldown/spell/shocking_grasp
	name = "Shocking Grasp"
	desc = "Lightning leaps from my hand into a creature beside me for 8 burn damage, more as my skill grows. The jolt can break a spell it is charging or concentrating on; it holds on with a constitution roll."
	button_icon_state = "lightning_sunder"
	sound = 'sound/magic/lightningshock.ogg'
	charge_sound = 'sound/magic/charging_lightning.ogg'
	sparks_amt = 2
	self_cast_possible = FALSE

	point_cost = 1
	cast_range = 1

	invocation = "Lightning, leap!"
	invocation_type = INVOCATION_SHOUT

	spell_flags = SPELL_RITUOS
	charge_time = 1 SECONDS
	cooldown_time = 8 SECONDS
	attack_cooldown = 8 SECONDS
	spell_cost = SPELL_CANTRIP_COST

	slot_level = 0
	required_form = FORM_LIGHTNING
	required_technique = TECHNIQUE_DESTRUCTION

	/// Shock damage before the cantrip multiplier.
	var/shock_damage = 8

/datum/action/cooldown/spell/shocking_grasp/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/shocking_grasp/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	return isliving(cast_on)

/datum/action/cooldown/spell/shocking_grasp/cast(mob/living/cast_on)
	. = ..()
	if(cast_on.can_block_magic(antimagic_flags))
		cast_on.visible_message(span_warning("The lightning fizzles on contact with [cast_on]!"))
		return
	// The caster is the source, so a shock passed along a grip never comes back to them.
	if(!cast_on.electrocute_act(shock_damage * get_cantrip_multiplier(), owner, flags = SHOCK_NOSTUN))
		to_chat(owner, span_warning("The lightning finds no way into [cast_on]."))
		return
	if(!QDELETED(cast_on))
		cast_on.jolt_casting()

/datum/action/cooldown/spell/shocking_grasp/get_examine_effects()
	. = ..()
	. += "<b>DAMAGE:</b> [round(shock_damage * get_cantrip_multiplier(), 0.1)] burn, as a shock"
	. += "<b>EFFECT:</b> tests the target's charging spell and concentration as a wound does"
