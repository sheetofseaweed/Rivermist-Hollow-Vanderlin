/datum/action/cooldown/spell/persistence
	name = "Persistence"
	desc = "Halves the pain of the wounds on the body part you target and slows their bleeding, the more so the more blood lies spilled around, and dulls all pain by 15% for 19 seconds. On the undead it does the reverse: half again as much bleeding and pain for 19 seconds. A higher slot adds nothing."
	button_icon_state = "astrata"
	sound = 'sound/magic/timestop.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Tempus deems your persistence worthy!"
	invocation_type = INVOCATION_SHOUT

	charge_required = FALSE
	cooldown_time = 20 SECONDS
	spell_cost = 50
	attack_cooldown = 20 SECONDS

	slot_level = 1
	slot_level_max = 1
	slot_only = TRUE
	slot_label = "Persistence"

/datum/action/cooldown/spell/persistence/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	return isliving(cast_on)

/datum/action/cooldown/spell/persistence/cast(mob/living/cast_on)
	. = ..()
	if(cast_on.mob_biotypes & MOB_UNDEAD)
		if(cast_on.mind?.has_antag_datum(/datum/antagonist/vampire/lord))
			cast_on.visible_message(span_warning("[cast_on] overpowers being inflamed!"), span_greentext("I overpower being inflamed!"))
			return
		if(ishuman(cast_on)) //BLEED AND PAIN
			var/mob/living/carbon/human/human_target = cast_on
			human_target.apply_lasting_effect(/datum/status_effect/debuff/boiling_blood, 19 SECONDS)
			human_target.apply_lasting_effect(/datum/status_effect/debuff/raw_nerves, 19 SECONDS)
			human_target.visible_message(span_danger("[cast_on]'s wounds become inflamed as their vitality is sapped away!"), span_userdanger("Tempus inflames my wounds and weakens my body!"))
		return

	cast_on.visible_message(span_info("Warmth radiates from [cast_on] as their wounds seal over!"), span_notice("The pain from my wounds fade as warmth radiates from my soul!"))
	var/situational_bonus = 0.25
	for(var/obj/effect/decal/cleanable/blood/O in view(5, cast_on))
		situational_bonus = min(situational_bonus + 0.015, 1)
	if(situational_bonus > 0.25)
		to_chat(owner, "Channeling Tempus's power is easier in these conditions!")

	if(iscarbon(cast_on))
		var/mob/living/carbon/C = cast_on
		var/obj/item/bodypart/affecting = C.get_bodypart(check_zone(owner.zone_selected))
		if(affecting)
			for(var/datum/wound/bleeder in affecting.wounds)
				bleeder.woundpain = max(bleeder.sewn_woundpain, bleeder.woundpain * 0.5)
				if(!isnull(bleeder.clotting_threshold) && bleeder.bleed_rate > bleeder.clotting_threshold)
					var/difference = bleeder.bleed_rate - bleeder.clotting_threshold
					bleeder.bleed_rate = max(bleeder.clotting_threshold, bleeder.bleed_rate - difference * situational_bonus)
		if(ishuman(C))
			C.apply_status_effect(/datum/status_effect/buff/persistence)
	else if(HAS_TRAIT(cast_on, TRAIT_SIMPLE_WOUNDS))
		for(var/datum/wound/bleeder in cast_on.simple_wounds)
			bleeder.woundpain = max(bleeder.sewn_woundpain, bleeder.woundpain * 0.5)
			if(!isnull(bleeder.clotting_threshold) && bleeder.bleed_rate > bleeder.clotting_threshold)
				var/difference = bleeder.bleed_rate - bleeder.clotting_threshold
				bleeder.bleed_rate = max(bleeder.clotting_threshold, bleeder.bleed_rate - difference * situational_bonus)

/// Dulls a human's pain by fifteen hundredths while it lasts.
/datum/status_effect/buff/persistence
	id = "persistence"
	tick_interval = STATUS_EFFECT_NO_TICK
	duration = 19 SECONDS

/datum/status_effect/buff/persistence/on_apply()
	. = ..()
	var/mob/living/carbon/human/steadied = owner
	if(istype(steadied))
		steadied.physiology?.pain_mod *= 0.85

/datum/status_effect/buff/persistence/on_remove()
	. = ..()
	var/mob/living/carbon/human/steadied = owner
	if(istype(steadied))
		steadied.physiology?.pain_mod /= 0.85
