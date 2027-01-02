/datum/attribute_holder/sheet/job/advclass/combat/adventurer_warlock/the_great_old_one
	raw_attribute_list = list(
		STAT_CHARISMA = 2,
		STAT_PERCEPTION = 1,
		STAT_ENDURANCE = -1,
		STAT_STRENGTH = -1,
		/datum/attribute/skill/magic/arcane = 30,
		/datum/attribute/skill/misc/reading = 40,
		/datum/attribute/skill/misc/medicine = 10,
		/datum/attribute/skill/misc/athletics = 10,
		/datum/attribute/skill/combat/knives = 10
	)

/datum/job/advclass/combat/adventurer_warlock/the_great_old_one
	title = "The Great Old One"
	tutorial = "You made a pact with a vast, uncaring thing from beyond the stars. \
	It never cared to learn your name, yet its whispers stayed in your skull, and it left a book of shadows in your hands."

	give_bank_account = TRUE
	outfit = /datum/outfit/adventurer_warlock/the_great_old_one
	category_tags = list(CAT_ADVENTURER_WARLOCK)

	attribute_sheet = /datum/attribute_holder/sheet/job/advclass/combat/adventurer_warlock/the_great_old_one
	class_level = 3

	traits = list(
		TRAIT_STEELHEARTED,
		TRAIT_MIND_SHAKER,
	)

	spells = list(
		/datum/action/cooldown/spell/projectile/eldritch_blast,
		/datum/action/cooldown/spell/cone/staggered/entropic_plume,
		/datum/action/cooldown/spell/awakened_mind,
		/datum/action/cooldown/spell/undirected/list_target/encode_thoughts,
		/datum/action/cooldown/spell/mage_hand,
		/datum/action/cooldown/spell/mind_spike,
		/datum/action/cooldown/spell/dissonant_whispers,
		/datum/action/cooldown/spell/status/hideous_laughter,
		/datum/action/cooldown/spell/aoe/slumber,
		/datum/action/cooldown/spell/status/hold_person,
		/datum/action/cooldown/spell/blindness,
	)

/datum/job/advclass/combat/adventurer_warlock/the_great_old_one/after_spawn(mob/living/carbon/human/spawned, client/player_client)
	. = ..()
	if(!spawned.mind)
		return
	// The pact's book binds to the warlock at once, so no one else can claim it.
	for(var/obj/item/spellbook/shadows/book in spawned.get_all_contents())
		if(!book.get_bound_mind())
			book.bind_owner(spawned.mind)
			break

/datum/outfit/adventurer_warlock/the_great_old_one
	name = "The Great Old One"
	head = /obj/item/clothing/head/roguehood/colored/black
	mask = null
	neck = null
	cloak = null
	armor = /obj/item/clothing/shirt/robe/colored/black
	shirt = /obj/item/clothing/shirt/tunic/colored/black
	wrists = null
	gloves = null
	pants = /obj/item/clothing/pants/tights/colored/black
	shoes = /obj/item/clothing/shoes/simpleshoes
	backr = null
	backl = /obj/item/storage/backpack/satchel/black
	belt = /obj/item/storage/belt/leather/adventurers_subclasses
	beltl = null
	beltr = null
	ring = null
	l_hand = null
	r_hand = null

	backpack_contents = list(
		/obj/item/storage/belt/pouch/cloth/coins/poor = 1,
		/obj/item/spellbook/shadows = 1,
	)

/datum/outfit/adventurer_warlock/the_great_old_one/pre_equip(mob/living/carbon/human/equipped_human, visuals_only)
	. = ..()
	equipped_human.mana_pool?.set_intrinsic_recharge(MANA_ALL_LEYLINES)
