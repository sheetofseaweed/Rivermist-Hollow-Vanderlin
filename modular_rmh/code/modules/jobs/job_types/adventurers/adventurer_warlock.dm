/datum/job/adventurer_warlock
	title = "Adventurer Warlock"
	tutorial = "Bound by a pact to an all-powerful patron, warlocks trade their loyalty for supernatural abilities and unique magic."

	department_flag = ADVENTURERS
	faction = FACTION_NEUTRAL
	total_positions = 20
	spawn_positions = 20
	job_flags = (JOB_ANNOUNCE_ARRIVAL | JOB_SHOW_IN_CREDITS | JOB_EQUIP_RANK | JOB_NEW_PLAYER_JOINABLE)
	display_order = JDO_ADVENTURER_WARLOCK

	allowed_ages = list(AGE_ADULT, AGE_MIDDLEAGED, AGE_OLD, AGE_IMMORTAL)
	allowed_races = ALL_RACES_LIST
	advclass_cat_rolls = list(CAT_ADVENTURER_WARLOCK = 50)

	selection_color = JCOLOR_ADVENTURERS

	give_bank_account = TRUE
	exp_types_granted = list(EXP_TYPE_ADVENTURER, EXP_TYPE_COMBAT)

	magic_user = TRUE
	spell_points = 25
	caster_archetype = CASTER_PACT
	caster_stat = STAT_CHARISMA
	prepares_spells = FALSE
	form_points = 4
	technique_points = 2

	job_subclasses = list(
		/datum/job/advclass/combat/adventurer_warlock/the_fiend,
		/datum/job/advclass/combat/adventurer_warlock/the_great_old_one,
		/datum/job/advclass/combat/adventurer_warlock/the_hexblade,
	)

/datum/job/adventurer_warlock/after_spawn(mob/living/carbon/human/spawned, client/player_client)
	. = ..()
	to_chat(spawned, "<br><font color='#855b14'><span class='bold'>If I wanted to make amnas by selling my services, or completing quests, the Adventurers Guild would be a good place to start.</span></font><br>")

// Shared by every subclass. Points match the top-level job; the mastery grants them only once.
/datum/job/advclass/combat/adventurer_warlock
	caster_archetype = CASTER_PACT
	caster_stat = STAT_CHARISMA
	prepares_spells = FALSE
	form_points = 4
	technique_points = 2

