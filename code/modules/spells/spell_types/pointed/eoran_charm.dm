/datum/action/cooldown/spell/charm
	desc = "Captivate a target and prevent them from moving."
	button_icon_state = "love"
	sound = 'sound/magic/whiteflame.ogg'
	self_cast_possible = FALSE

	cast_range = 4

	charge_time = 6 SECONDS
	charge_drain = 1
	charge_slowdown = 1.3
	cooldown_time = 2 MINUTES
	spell_cost = 40

/datum/action/cooldown/spell/charm/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/charm/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	return isliving(cast_on)

/datum/action/cooldown/spell/charm/cast(mob/living/cast_on)
	. = ..()
	do_charm(cast_on)

/datum/action/cooldown/spell/charm/proc/do_charm(mob/living/cast_on)
	if(charm_slides_off(cast_on))
		return
	cast_on.apply_status_effect(/datum/status_effect/eorapacify, SPELL_CONTROL_CAP)
	cast_on.Immobilize(SPELL_CONTROL_CAP)

/// TRUE when the target passes an intelligence roll; both are told the charm slid off.
/datum/action/cooldown/spell/charm/proc/charm_slides_off(mob/living/cast_on)
	if(!target_resists(cast_on, STAT_INTELLIGENCE, DICE_CONTEXT_MENTAL))
		return FALSE
	to_chat(owner, span_warning("My charm slides off [cast_on]."))
	to_chat(cast_on, span_notice("Something tugs at my gaze, and I shake it off."))
	return TRUE

/datum/action/cooldown/spell/charm/eoran
	name = "Sunean Charm"
	desc = "Captivate a target. They roll intelligence: on a failure they cannot fight for 5 seconds and are rooted in place for 4, with 2 less strength, speed, perception and fortune; on a success the charm slides off. A higher slot adds nothing."
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Experiamur vim amoris!"
	invocation_type = INVOCATION_SHOUT
	attack_cooldown = 20 SECONDS

	slot_level = 1
	slot_level_max = 1
	slot_only = TRUE
	slot_label = "Sunean Charm"

/datum/action/cooldown/spell/charm/eoran/do_charm(mob/living/cast_on)
	if(charm_slides_off(cast_on))
		return
	var/list/charms_public = list("<b style='color:pink'>[owner] is influenced by the beauty of Sune's follower.</b>", "<b style='color:pink'>[cast_on] stares mesmerized at [owner] and does not move.</b>")
	var/list/charms_target = list("<b style='color:pink'>Your eyes cannot move away from [owner].</b>", "<b style='color:pink'>You are enchanted by the beauty of the follower of Sune.</b>")
	cast_on.visible_message(span_warning("[pick(charms_public)]"), span_warning("[pick(charms_target)]"))
	cast_on.apply_status_effect(/datum/status_effect/eorapacify, SPELL_CONTROL_CAP)
	cast_on.apply_status_effect(/datum/status_effect/debuff/mesmerised, SPELL_CONTROL_CAP)
	cast_on.Immobilize(4 SECONDS)

/datum/action/cooldown/spell/charm/vampire
	name = "Vampiric Charm"
	sound = 'sound/magic/PSY.ogg'
	charge_sound = 'sound/magic/chargingold.ogg'

	charge_time = 3 SECONDS
	charge_drain = 1
	charge_slowdown = 1.3
	cooldown_time = 80 SECONDS
	spell_cost = 80

	spell_type = SPELL_BLOOD
	antimagic_flags = MAGIC_RESISTANCE_UNHOLY
	associated_skill = /datum/attribute/skill/magic/blood

/datum/action/cooldown/spell/charm/vampire/do_charm(mob/living/cast_on)
	var/list/charms_public = list("<b style='color:pink'>[owner]'s eyes glow as they look towards the person.</b>", "<b style='color:pink'>[cast_on] stares mesmerized at [owner] and does not move.</b>")
	var/list/charms_target = list("<b style='color:pink'>Your eyes cannot move away from [owner].</b>", "<b style='color:pink'>You are enchanted by the beauty of the person standing infront of you.</b>")
	cast_on.visible_message(span_warning("[pick(charms_public)]"), span_warning("[pick(charms_target)]"))
	cast_on.apply_status_effect(/datum/status_effect/eorapacify)
	cast_on.apply_status_effect(/datum/status_effect/debuff/mesmerised)
	cast_on.Immobilize(40)
	cast_on.Slowdown(15)
	cast_on.set_eye_blur_if_lower(40 SECONDS)
	cast_on.emote("drool")
