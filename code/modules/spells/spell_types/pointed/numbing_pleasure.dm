/datum/action/cooldown/spell/painkiller
	name = "Numbing Pleasure"
	desc = "Blissara dulls the pain. For 1 minute a living person feels half of it, their mood lifts, and they gain 2 fortune. The undead feel nothing. Each slot level above the second adds half the time."
	button_icon_state = "astrata"
	sound = 'sound/magic/timestop.ogg'


	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy
	invocation = "May you find bliss through your pain."
	invocation_type = INVOCATION_WHISPER

	charge_required = FALSE
	cooldown_time = 2 MINUTES
	spell_cost = 75
	attack_cooldown = 0

	slot_level = 2
	slot_only = TRUE
	slot_label = "Numbing Pleasure"

/datum/action/cooldown/spell/painkiller/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return
	return ishuman(cast_on)

/datum/action/cooldown/spell/painkiller/cast(mob/living/carbon/human/cast_on)
	. = ..()
	if(cast_on.mob_biotypes & MOB_UNDEAD)
		return	//No, you don't get to feel good. You're an undead mob. Feel bad.
	cast_on.visible_message(span_info("[cast_on] begins to twitch as warmth radiates from them!"), span_notice("The pain from my wounds fade, every new one being a mere pleasant warmth!"))
	var/length = 1 MINUTES * get_upcast_duration_multiplier()
	cast_on.apply_lasting_effect(/datum/status_effect/buff/numbing_pleasure, length)
	cast_on.apply_lasting_effect(/datum/status_effect/buff/lux_drank/baothavitae, length)

/// Halves the pain a human feels while it lasts.
/datum/status_effect/buff/numbing_pleasure
	id = "numbing_pleasure"
	tick_interval = STATUS_EFFECT_NO_TICK
	duration = 1 MINUTES

/datum/status_effect/buff/numbing_pleasure/on_apply()
	. = ..()
	var/mob/living/carbon/human/numbed = owner
	if(istype(numbed))
		numbed.physiology?.pain_mod *= 0.5

/datum/status_effect/buff/numbing_pleasure/on_remove()
	. = ..()
	var/mob/living/carbon/human/numbed = owner
	if(istype(numbed))
		numbed.physiology?.pain_mod /= 0.5
