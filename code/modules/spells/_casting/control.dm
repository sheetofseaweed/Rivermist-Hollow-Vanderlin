// Control rules: the roll a body makes against a spell, and the shock that lightning spells deal.

/// TRUE when this body passes its roll against a spell: 3d6 at or under the stat less the save penalty.
/mob/living/proc/resists_spell(stat = STAT_CONSTITUTION, save_penalty = 0, context = DICE_CONTEXT_MENTAL)
	var/result = diceroll(get_stat(stat) - save_penalty, context = context)
	return result == DICE_SUCCESS || result == DICE_CRIT_SUCCESS

/// TRUE when the target passes its roll against this spell; half the casting modifier counts against it.
/datum/action/cooldown/spell/proc/target_resists(mob/living/target, stat = STAT_CONSTITUTION, context = DICE_CONTEXT_MENTAL)
	return target.resists_spell(stat, get_spell_save_penalty(), context)

/// A spell's shock: damage and jitter always, a short paralysis only on a failed constitution roll.
/mob/living/proc/take_spell_shock(shock_damage, atom/source, save_penalty = 0, stun_length = SPELL_SHOCK_STUN)
	. = electrocute_act(shock_damage, source, flags = SHOCK_NOSTUN)
	if(!. || HAS_TRAIT(src, TRAIT_NOPAIN) || HAS_TRAIT(src, TRAIT_NOPAINSTUN))
		return
	// A body just paralysed by a shock cannot be paralysed by the next one.
	if(has_status_effect(/datum/status_effect/shock_recovery))
		return
	if(resists_spell(STAT_CONSTITUTION, save_penalty, DICE_CONTEXT_PHYSICAL))
		return
	Paralyze(stun_length)
	var/mob/living/carbon/shocked = src
	if(istype(shocked))
		shocked.apply_shock_paralyze_immunity(SPELL_SHOCK_WARD)
