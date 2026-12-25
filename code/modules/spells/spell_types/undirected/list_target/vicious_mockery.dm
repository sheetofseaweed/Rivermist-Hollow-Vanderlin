/datum/action/cooldown/spell/vicious_mockery
	name = "Vicious Mockery"
	desc = "Make a fool of a creature that can hear you. The insult stings its mind and leaves it with -1 Perception and -1 Fortune for 20 seconds."
	button_icon_state = "tragedy"
	sound = 'sound/magic/mockery.ogg'

	invocation_type = INVOCATION_SHOUT
	invocation = "Your mother was a hampster and your father smelt of elderberries!"

	point_cost = 1

	spell_type = SPELL_STAMINA
	associated_skill = /datum/attribute/skill/misc/music
	associated_stat = STAT_INTELLIGENCE
	// Insults teach no music.
	experience_modifier = 0

	charge_required = FALSE
	cooldown_time = 30 SECONDS
	attack_cooldown = 10 SECONDS
	spell_cost = SPELL_CANTRIP_COST

	has_visual_effects = FALSE

	slot_level = 0
	required_form = FORM_ARCANE
	required_technique = TECHNIQUE_ILLUSION

	/// Brain damage before the cantrip multiplier.
	var/sting_damage = 5

/datum/action/cooldown/spell/vicious_mockery/get_examine_effects()
	. = ..()
	. += "<b>DAMAGE:</b> [round(sting_damage * get_cantrip_multiplier(), 0.1)] to the brain"

/datum/action/cooldown/spell/vicious_mockery/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/vicious_mockery/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return
	return isliving(cast_on)

/datum/action/cooldown/spell/vicious_mockery/before_cast(mob/living/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return

	var/message

	if(owner.cmode && ishuman(owner))
		var/mob/living/carbon/human/H = owner
		if(H.dna?.species)
			if(check_strings("bard.json", "[H.dna.species.id]_mockery"))
				message = pick_list_replacements("bard.json", "[H.dna.species.id]_mockery")
			else
				message = pick_list_replacements("bard.json", "default_mockery")
	else
		message = browser_input_text(owner, "How will I mock this fool?", "XYLIX")
		if(QDELETED(src) || QDELETED(owner) || QDELETED(cast_on) || !can_cast_spell())
			return . | SPELL_CANCEL_CAST

	if(!message)
		reset_spell_cooldown()
		return . | SPELL_CANCEL_CAST

	invocation = message

/datum/action/cooldown/spell/vicious_mockery/cast(mob/living/cast_on)
	. = ..()
	if(owner?.spares_ally(cast_on))
		return
	if(cast_on.can_hear())
		SEND_SIGNAL(owner, COMSIG_VICIOUSLY_MOCKED, cast_on)
		cast_on.apply_status_effect(/datum/status_effect/debuff/viciousmockery)
		record_round_statistic(STATS_PEOPLE_MOCKED)
		var/obj/item/organ/brain/brain = cast_on.getorganslot(ORGAN_SLOT_BRAIN)
		if(!brain)
			return
		brain.applyOrganDamage(sting_damage * get_cantrip_multiplier())

/datum/status_effect/debuff/viciousmockery
	id = "viciousmockery"
	alert_type = /atom/movable/screen/alert/status_effect/debuff/viciousmockery
	duration = 20 SECONDS
	effectedstats = list(STAT_PERCEPTION = -1, STAT_FORTUNE = -1)

/atom/movable/screen/alert/status_effect/debuff/viciousmockery
	name = "Vicious Mockery"
	desc = "<span class='warning'>THAT SPOONY BARD! ARGH!</span>\n"
	icon_state = "muscles"
