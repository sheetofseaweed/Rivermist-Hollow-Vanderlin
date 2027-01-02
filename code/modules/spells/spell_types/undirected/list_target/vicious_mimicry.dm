/datum/action/cooldown/spell/undirected/list_target/vicious_mimicry
	name = "Vicious Mimicry"
	desc = "Makes a creature within 6 tiles say words you choose, in its own voice. You laugh aloud as it speaks."
	button_icon_state = "mimicry"

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	cooldown_time = 1 MINUTES
	spell_cost = SPELL_CANTRIP_COST
	attack_cooldown = 30 SECONDS

	slot_level = 0
	slot_only = TRUE
	slot_label = "Vicious Mimicry"

	choose_target_message = "Choose who to speak as."
	target_radius = 6

	var/message

/datum/action/cooldown/spell/undirected/list_target/vicious_mimicry/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	if(ishuman(cast_on))
		var/mob/living/carbon/human/human_target = cast_on
		var/datum/species/automaton/automaton = human_target.dna?.species
		if(istype(automaton) && automaton.voice_locked)
			return FALSE
	return isliving(cast_on)

/datum/action/cooldown/spell/undirected/list_target/vicious_mimicry/before_cast(mob/living/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	message = browser_input_text(owner, "What should they say?", "BARD")
	if(QDELETED(src) || QDELETED(owner) || QDELETED(cast_on) || !can_cast_spell())
		return . | SPELL_CANCEL_CAST

	if(!message)
		reset_spell_cooldown()
		return . | SPELL_CANCEL_CAST

/datum/action/cooldown/spell/undirected/list_target/vicious_mimicry/cast(mob/living/cast_on)
	. = ..()
	log_directed_talk(owner, cast_on, message, LOG_SAY, name)
	var/mob/living/L = owner
	/*var/static/list/bannedwords = list("zizo", "graggar", "matthios", "baotha", "inhumen", "heresy")
	for(var/T in bannedwords)  //astrata smites naughty xylixans
		if(findtext(message, T))
			L.add_stress(/datum/stress_event/psycurselight)
			L.adjust_divine_fire_stacks(6)
			L.IgniteMob()
			return*/
	to_chat(cast_on, span_userdanger("Your mouth starts to move on its own!"))
	cast_on.say(message, forced = "Vicious Mimicry")
	L.emote("laugh", forced = TRUE)
