/datum/action/cooldown/spell/status/wheel
	name = "Wheel of Fortune"
	desc = "Tymora spins the target's fate for 2 minutes: one attribute rises by 1 to 5 and another falls by 1 to 5, and one time in four fortune rises by 2 as well. While the wheel turns it cannot be spun again. Each slot level above the first adds half the time."
	sound = 'sound/misc/letsgogambling.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	charge_required = FALSE
	spell_cost = 35
	cooldown_time = 2 MINUTES
	attack_cooldown = 0

	slot_level = 1
	slot_only = TRUE
	slot_label = "Wheel of Fortune"

	status_effect = /datum/status_effect/wheel

//Tymora's gamble
/datum/status_effect/wheel
	id = "wheel"
	status_type = STATUS_EFFECT_UNIQUE
	duration = 2 MINUTES
	alert_type = /atom/movable/screen/alert/status_effect/buff/wheel

/datum/status_effect/wheel/on_creation(mob/living/new_owner, duration_override, ...)
	var/list/mob_stats = list(
		STAT_STRENGTH,
		STAT_ENDURANCE,
		STAT_INTELLIGENCE,
		STAT_PERCEPTION,
		STAT_CONSTITUTION,
		STAT_FORTUNE,
		STAT_SPEED,
	)
	mob_stats = mob_stats.Copy() //why do i have to do this
	effectedstats[pick_n_take(mob_stats)] = rand(1, 5)
	effectedstats[pick_n_take(mob_stats)] = -rand(1, 5)
	if(prob(25)) // Nope!
		if(effectedstats[STAT_FORTUNE])
			effectedstats[STAT_FORTUNE] += 2
		else
			effectedstats[STAT_FORTUNE] = 2
	return ..()

/atom/movable/screen/alert/status_effect/buff/wheel
	name = "The Wheel"
	desc = "Tymora has spun my fate. I feel dizzy, as if I had been turned about.\n"
	icon_state = "acid"
