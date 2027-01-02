/datum/action/cooldown/spell/undirected/bloodrage
	name = "Bloodrage"
	desc = "Gruumsh's fury lifts you to your feet, breaks every stun, paralysis and hold on you, and gives 2 strength, or 1 below apprentice in holy skill. It lasts 15 seconds for each rank of that skill, and leaves you off balance when it ends. Each slot level above the second adds half the time."
	button_icon_state = "bloodrage"
	sound = 'sound/magic/bloodrage.ogg'

	has_visual_effects = FALSE
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy
	invocation = "GRRRAAAAAAA!!!"
	invocation_type = INVOCATION_SHOUT
	charge_required = FALSE
	cooldown_time = 5 MINUTES
	spell_cost = 80
	attack_cooldown = 30 SECONDS

	slot_level = 2
	slot_only = TRUE
	slot_label = "Bloodrage"

	var/static/list/purged_effects = list(
		/datum/status_effect/incapacitating/immobilized,
		/datum/status_effect/incapacitating/paralyzed,
		/datum/status_effect/incapacitating/stun,
		/datum/status_effect/incapacitating/knockdown,
	)

/datum/action/cooldown/spell/undirected/bloodrage/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return
	return isliving(cast_on)

/datum/action/cooldown/spell/undirected/bloodrage/before_cast(mob/living/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return

	if(cast_on.buckled)
		cast_on.buckled.unbuckle_mob(cast_on)

/datum/action/cooldown/spell/undirected/bloodrage/cast(mob/living/cast_on)
	. = ..()
	if(cast_on.resting)
		cast_on.set_resting(FALSE, FALSE)
	cast_on.emote("rage", forced = TRUE)
	for(var/effect in purged_effects)
		cast_on.remove_status_effect(effect)
	// The effect lasts by the holy skill of the body it lands on; a higher slot stretches that.
	var/length = /datum/status_effect/buff/bloodrage::duration * GET_MOB_SKILL_VALUE_OLD(cast_on, /datum/attribute/skill/magic/holy)
	cast_on.apply_lasting_effect(/datum/status_effect/buff/bloodrage, length * get_upcast_duration_multiplier())
	cast_on.visible_message(span_danger("[cast_on] rises upward, boiling with immense rage!"))

