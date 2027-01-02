/datum/action/cooldown/spell/revel_in_slaughter
	name = "Revel in Slaughter"
	desc = "Gruumsh drinks the blood spilled within 3 tiles of you, and there must be some, then boils that of a person you point at: they bleed half again as fast for 25 seconds and feel half again as much pain for 15. Each slot level above the second adds half the time."
	button_icon_state = "bloodsteal"
	sound = 'sound/magic/antimagic.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy
	invocation = "YOUR BLOOD WILL BOIL TILL IT'S SPILLED!"
	invocation_type = INVOCATION_SHOUT
	charge_required = FALSE
	cooldown_time = 5 MINUTES
	spell_cost = 70
	attack_cooldown = 20 SECONDS

	slot_level = 2
	slot_only = TRUE
	slot_label = "Revel in Slaughter"

/datum/action/cooldown/spell/revel_in_slaughter/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/revel_in_slaughter/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return
	return ishuman(cast_on)

/datum/action/cooldown/spell/revel_in_slaughter/before_cast()
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	var/success = 0
	for(var/obj/effect/decal/cleanable/blood/B in view(3, owner))
		success++
		qdel(B)
	if(!success)
		to_chat(owner, span_warning("I need blood around me to do this!"))
		reset_spell_cooldown()
		return . | SPELL_CANCEL_CAST

/datum/action/cooldown/spell/revel_in_slaughter/cast(atom/cast_on, mob/living/user = usr)
	. = ..()
	if(!ishuman(cast_on))
		return FALSE
	var/mob/living/carbon/human/human_target = cast_on
	var/length_multiplier = get_upcast_duration_multiplier()
	human_target.apply_lasting_effect(/datum/status_effect/debuff/boiling_blood, 25 SECONDS * length_multiplier)
	human_target.apply_lasting_effect(/datum/status_effect/debuff/raw_nerves, 15 SECONDS * length_multiplier)
	human_target.visible_message(span_danger("[human_target]'s wounds become inflamed as their vitality is sapped away!"))
	to_chat(human_target, span_warning("My skin feels like pins and needles, as if something were ripping and tearing at me!"))

/// A human bleeds half again as fast while it lasts.
/datum/status_effect/debuff/boiling_blood
	id = "boiling_blood"
	tick_interval = STATUS_EFFECT_NO_TICK
	duration = 25 SECONDS

/datum/status_effect/debuff/boiling_blood/on_apply()
	. = ..()
	var/mob/living/carbon/human/bleeder = owner
	if(istype(bleeder))
		bleeder.physiology?.bleed_mod *= 1.5

/datum/status_effect/debuff/boiling_blood/on_remove()
	. = ..()
	var/mob/living/carbon/human/bleeder = owner
	if(istype(bleeder))
		bleeder.physiology?.bleed_mod /= 1.5

/// A human feels half again as much pain while it lasts.
/datum/status_effect/debuff/raw_nerves
	id = "raw_nerves"
	tick_interval = STATUS_EFFECT_NO_TICK
	duration = 15 SECONDS

/datum/status_effect/debuff/raw_nerves/on_apply()
	. = ..()
	var/mob/living/carbon/human/sufferer = owner
	if(istype(sufferer))
		sufferer.physiology?.pain_mod *= 1.5

/datum/status_effect/debuff/raw_nerves/on_remove()
	. = ..()
	var/mob/living/carbon/human/sufferer = owner
	if(istype(sufferer))
		sufferer.physiology?.pain_mod /= 1.5
