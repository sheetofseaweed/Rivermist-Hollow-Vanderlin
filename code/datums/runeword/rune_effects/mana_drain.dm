/datum/rune_effect/mana_drain
	ranged = TRUE
	var/stealing_amount = 0

/datum/rune_effect/mana_drain/get_description()
	return "A mana-drinking rune, long spent. It does nothing now."

/datum/rune_effect/mana_drain/get_group_key()
	return "mana"

/datum/rune_effect/mana_drain/get_combined_description(list/effects)
	return "A mana-drinking rune, long spent. It does nothing now."

/datum/rune_effect/mana_drain/apply_effects_from_list(list/effects)
	if(effects.len >= 1)
		stealing_amount = effects[1]

/datum/rune_effect/mana_drain/apply_combat_effect(mob/living/target, mob/living/carbon/user, damage_dealt)
	if(isliving(user) && isliving(target))
		if(target.stat != DEAD)
			user.safe_adjust_personal_mana(stealing_amount)
