/datum/attribute_holder/sheet/job/advclass/combat/adventurer_druid/circle_moon
	raw_attribute_list = list(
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

/datum/job/advclass/combat/adventurer_druid/circle_moon
	title = "Circle of Moon Druid"
	tutorial = "Your form is mutable as the mercurial moon, letting you shift your form into massive beasts and even primal elementals."

	outfit = /datum/outfit/adventurer_druid/circle_moon
	category_tags = list(CAT_ADVENTURER_DRUID)
	give_bank_account = TRUE

	attribute_sheet = /datum/attribute_holder/sheet/job/advclass/combat/adventurer_druid/circle_moon
	class_level = 7


	traits = list(
		TRAIT_SEEDKNOW,
		TRAIT_FORAGER,
		TRAIT_DEADNOSE,
		TRAIT_BESTIALSENSE,
	)

	spells = list(
		/datum/action/cooldown/spell/projectile/water_bolt,
		/datum/action/cooldown/spell/projectile/thorn_whip,
		/datum/action/cooldown/spell/spare_the_dying,
		/datum/action/cooldown/spell/healing,
		/datum/action/cooldown/spell/essence/toxic_cleanse/class_granted,
		/datum/action/cooldown/spell/status/guidance,
		/datum/action/cooldown/spell/beast_tame,
		/datum/action/cooldown/spell/undirected/touch/entangler,
		/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt,
		/datum/action/cooldown/spell/undirected/conjure_item/briar_claw,
		/datum/action/cooldown/spell/undirected/call_bird,
		/datum/action/cooldown/spell/undirected/beast_sense,
		/datum/action/cooldown/spell/undirected/shapeshift/crow/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/cat/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/fox/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/mole/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/raccoon/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/horse/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/smallrat/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/spider/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/wolf/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/wolf/dire/wild,
		/datum/action/cooldown/spell/undirected/shapeshift/direbear/wild,
	)

/datum/outfit/adventurer_druid/circle_moon
	name = "Circle of Moon Druid"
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
	belt = /obj/item/storage/belt/leather/rope/adventurers_subclasses
	beltl = /obj/item/weapon/knife/stone
	beltr = null
	ring = null
	l_hand = null
	r_hand = null

/datum/outfit/adventurer_druid/circle_moon/pre_equip(mob/living/carbon/human/equipped_human, visuals_only)
	. = ..()
	equipped_human.mana_pool?.set_intrinsic_recharge(MANA_ALL_LEYLINES)

/datum/job/advclass/combat/adventurer_druid/circle_moon/after_spawn(mob/living/carbon/human/spawned, client/player_client)
	. = ..()
	spawned.update_sight()
