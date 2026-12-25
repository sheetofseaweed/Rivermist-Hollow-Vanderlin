/datum/attribute_holder/sheet/job/grove_druid
	raw_attribute_list = list(
		STAT_ENDURANCE = 2,
		STAT_ENDURANCE = 1,
		/datum/attribute/skill/magic/druidic = 40,
		/datum/attribute/skill/labor/farming = 30,
		/datum/attribute/skill/labor/taming = 20,
		/datum/attribute/skill/misc/swimming = 20,
		/datum/attribute/skill/misc/climbing = 20,
		/datum/attribute/skill/misc/athletics = 10,
		/datum/attribute/skill/combat/polearms = 20,
		/datum/attribute/skill/combat/knives = 10
	)

/datum/job/grove_druid
	title = "Grove Druid"
	tutorial = "You are a sworn guardian of the sacred grove near Rivermist Hollow. Through Silvanus and the Old Faith, you tend living things, keep the balance of nature, and ward the wilds from corruption. \
	ALLOWED PATRONS: Silvanus, Mielikki, Malar, Talos, Umberlee. \
	ALIGNED WITH NATURE, THEIR PATRONS ARE THOSE REPRESENTING LIFE, WILDERNESS, AND PRIMAL FORCES."
	department_flag = OUTSIDERS
	faction = FACTION_NEUTRAL
	total_positions = 3
	spawn_positions = 3
	job_flags = (JOB_ANNOUNCE_ARRIVAL | JOB_SHOW_IN_CREDITS | JOB_EQUIP_RANK | JOB_NEW_PLAYER_JOINABLE)
	display_order = JDO_GROVE_DRUID

	allowed_patrons = list(
		/datum/patron/faerun/neutral_gods/Silvanus,

		/datum/patron/faerun/good_gods/Mielikki,

		/datum/patron/faerun/evil_gods/Malar,
		/datum/patron/faerun/evil_gods/Talos,
		/datum/patron/faerun/evil_gods/Umberlee
	)

	allowed_ages = list(AGE_ADULT, AGE_MIDDLEAGED, AGE_OLD, AGE_IMMORTAL)
	allowed_races = ALL_RACES_LIST

	selection_color = JCOLOR_OUTSIDERS
	outfit = /datum/outfit/grove_druid

	exp_types_granted = list(EXP_TYPE_MAGICK)

	attribute_sheet = /datum/attribute_holder/sheet/job/grove_druid
	class_level = 7


	traits = list(
		TRAIT_SEEDKNOW,
		TRAIT_FORAGER,
		TRAIT_DEADNOSE,
		TRAIT_BESTIALSENSE,
	)

	magic_user = TRUE
	spell_points = 20
	caster_archetype = CASTER_FULL
	caster_rank_skill = /datum/attribute/skill/magic/druidic
	caster_stat = STAT_WISDOM
	form_points = 6
	technique_points = 4

	spells = list(
		/datum/action/cooldown/spell/projectile/water_bolt,
		/datum/action/cooldown/spell/projectile/thorn_whip,
		/datum/action/cooldown/spell/spare_the_dying,
		/datum/action/cooldown/spell/healing,
		/datum/action/cooldown/spell/healing/greater,
		/datum/action/cooldown/spell/essence/toxic_cleanse/class_granted,
		/datum/action/cooldown/spell/essence/purify_water/class_granted,
		/datum/action/cooldown/spell/essence/neutralize/class_granted,
		/datum/action/cooldown/spell/status/guidance,
		/datum/action/cooldown/spell/beast_tame,
		/datum/action/cooldown/spell/undirected/touch/entangler,
		/datum/action/cooldown/spell/aoe/on_turf/circle/flower_field,
		/datum/action/cooldown/spell/conjure/garden_fae,
		/datum/action/cooldown/spell/conjure/kneestingers,
		/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt,
		/datum/action/cooldown/spell/undirected/bless_crops,
		/datum/action/cooldown/spell/undirected/conjure_item/briar_claw,
		/datum/action/cooldown/spell/undirected/call_bird,
		/datum/action/cooldown/spell/undirected/beast_sense,
		/datum/action/cooldown/spell/transfrom_tree,
		/datum/action/cooldown/spell/aoe/lightning_lure,
		/datum/action/cooldown/spell/projectile/lightning,
	)

/datum/outfit/grove_druid
	name = "Grove Druid"
	head = null
	mask = null
	neck = null
	cloak = null
	armor = /obj/item/clothing/armor/leather/advanced/druid
	shirt = /obj/item/clothing/armor/leather/vest
	wrists = /obj/item/clothing/wrists/bracers/leather
	gloves = null
	pants = /obj/item/clothing/pants/trou/leather
	shoes = /obj/item/clothing/shoes/sandals
	backr = /obj/item/storage/backpack/satchel/cloth
	backl = /obj/item/weapon/polearm/woodstaff
	belt = /obj/item/storage/belt/leather/rope
	beltl = /obj/item/weapon/knife/stone
	beltr = null
	ring = null
	l_hand = null
	r_hand = null

/datum/outfit/grove_druid/pre_equip(mob/living/carbon/human/equipped_human, visuals_only)
	. = ..()
	equipped_human.mana_pool?.set_intrinsic_recharge(MANA_ALL_LEYLINES)

/datum/job/grove_druid/after_spawn(mob/living/carbon/human/spawned, client/player_client)
	. = ..()
	spawned.update_sight()
	var/shapes = list("Crow", "Cat", "Fox", "Mole", "Raccoon", "Horse", "Smallrat", "Spider", "Wolf", "Direvolf", "Direbear")
	var/shape_choice = browser_input_list(spawned, "CHOOSE YOUR WILD SHAPE.", "WHO ARE YOU", shapes)

	switch(shape_choice)
		if("Crow")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/crow/wild)
		if("Cat")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/cat/wild)
		if("Fox")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/fox/wild)
		if("Mole")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/mole/wild)
		if("Raccoon")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/raccoon/wild)
		if("Horse")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/horse/wild)
		if("Smallrat")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/smallrat/wild)
		if("Spider")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/spider/wild)
		if("Wolf")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/wolf/wild)
		if("Direvolf")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/wolf/dire/wild)
		if("Direbear")
			spawned.add_spell(/datum/action/cooldown/spell/undirected/shapeshift/direbear/wild)
