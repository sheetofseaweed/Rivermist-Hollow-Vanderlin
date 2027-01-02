/// Humanoid NPCs stand ready to defend for as long as they have someone to fight.
/datum/unit_test/npc_combat_readiness

/datum/unit_test/npc_combat_readiness/Run()
	var/mob/living/carbon/human/enemy = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/species/goblin/npc/goblin = allocate(/mob/living/carbon/human/species/goblin/npc)
	var/datum/ai_controller/controller = goblin.ai_controller
	TEST_ASSERT_NOTNULL(controller, "Test setup: the goblin has no AI.")
	controller.set_ai_status(AI_STATUS_OFF)
	controller.clear_blackboard_key(BB_BASIC_MOB_CURRENT_TARGET)
	TEST_ASSERT(!goblin.cmode, "A goblin with no one to fight should be at ease.")

	controller.set_blackboard_key(BB_BASIC_MOB_CURRENT_TARGET, enemy)
	TEST_ASSERT(goblin.cmode, "A goblin with someone to fight should be in combat mode.")
	TEST_ASSERT_EQUAL(goblin.d_intent, INTENT_DODGE, "A goblin with no weapon training should dodge, not parry.")

	controller.clear_blackboard_key(BB_BASIC_MOB_CURRENT_TARGET)
	TEST_ASSERT(!goblin.cmode, "A goblin that lost its target should leave combat mode.")

	// Training with the held weapon turns the dodger into a parrier.
	var/obj/item/weapon/sword/sword = allocate(/obj/item/weapon/sword)
	for(var/obj/item/held in goblin.held_items)
		goblin.dropItemToGround(held, force = TRUE)
	goblin.put_in_active_hand(sword)
	TEST_ASSERT_EQUAL(goblin.get_active_held_item(), sword, "Test setup: the goblin could not take the sword.")
	goblin.set_skillrank(sword.associated_skill, 3)
	controller.set_blackboard_key(BB_BASIC_MOB_CURRENT_TARGET, enemy)
	TEST_ASSERT_EQUAL(goblin.d_intent, INTENT_PARRY, "A fighter trained with the held weapon should parry.")

	// Something that is not alive is no reason to stand guard.
	controller.set_blackboard_key(BB_BASIC_MOB_CURRENT_TARGET, sword)
	TEST_ASSERT(!goblin.cmode, "A goblin set on an object should not be in combat mode.")
	controller.clear_blackboard_key(BB_BASIC_MOB_CURRENT_TARGET)
