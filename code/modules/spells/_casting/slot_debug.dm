// Debug grants for the spell slot system. Registered under the debug admin verbs.

/// Magic skills an admin can put behind a caster's slots, each with the stat it casts from.
/proc/admin_slot_skill_choices()
	var/static/list/skill_stats = list(
		/datum/attribute/skill/magic/holy = STAT_WISDOM,
		/datum/attribute/skill/magic/arcane = STAT_INTELLIGENCE,
		/datum/attribute/skill/magic/druidic = STAT_WISDOM,
		/datum/attribute/skill/magic/blood = STAT_CONSTITUTION,
	)
	return skill_stats

/client/proc/debug_grant_spell_slots(mob/living/carbon/human/caster in GLOB.human_list)
	set name = "Grant Spell Slots"
	set category = "Debug"

	if(!check_rights_for(src, R_DEBUG))
		return
	if(!istype(caster) || QDELETED(caster) || !caster.mind)
		to_chat(src, span_warning("Spell slots need a human with a mind."))
		return

	var/datum/spell_slots/slots = caster.mind.spell_slots
	var/static/list/archetypes = list(CASTER_FULL, CASTER_HALF, CASTER_THIRD, CASTER_PACT)
	var/default_archetype = caster.mind.is_slot_caster() ? slots.archetype : CASTER_FULL
	var/archetype = tgui_input_list(src, "Caster archetype for [caster.real_name]", "Spell Slots", archetypes, default_archetype)
	if(!archetype || QDELETED(caster))
		return

	var/list/skill_stats = admin_slot_skill_choices()
	var/list/skill_names = list()
	var/default_skill
	var/arcane_name
	for(var/datum/attribute/skill/skill_type as anything in skill_stats)
		var/skill_name = initial(skill_type.name)
		skill_names[skill_name] = skill_type
		if(slots?.rank_skill == skill_type)
			default_skill = skill_name
		if(skill_type == /datum/attribute/skill/magic/arcane)
			arcane_name = skill_name
	if(!default_skill)
		default_skill = arcane_name
	var/picked_skill = tgui_input_list(src, "Magic skill behind the slots. Its rank sets spell power; it also picks the casting stat (Miracles and Druidic: Wisdom, Arcane: Intelligence, Blood: Constitution).", "Spell Slots", skill_names, default_skill)
	if(!picked_skill || QDELETED(caster))
		return
	var/skill = skill_names[picked_skill]
	var/stat = skill_stats[skill]

	var/level = tgui_input_number(src, "Class level, 0 to [CLASS_LEVEL_MAX]", "Spell Slots", slots?.get_class_level() || 5, CLASS_LEVEL_MAX, 0)
	if(isnull(level) || QDELETED(caster) || !caster.mind)
		return

	slots = caster.mind.setup_spell_slots(archetype, skill, stat, level)
	slots.set_fixed_slots(null)
	slots.restore_all_slots()
	slots.short_rest_current = slots.get_short_rest_max()
	slots.long_rest_ready = TRUE
	caster.grant_spell_slot_hud()
	caster.update_spell_slot_hud()
	var/summary = "[archetype] caster on [picked_skill] at level [slots.get_class_level()]"
	to_chat(src, span_notice("Spell slots granted to [caster.real_name]: [summary]."))
	if(caster != mob)
		message_admins("[key_name_admin(src)] granted [key_name_admin(caster)] spell slots: [summary].")
	log_admin("[key_name(src)] granted [key_name(caster)] spell slots: [summary].")

/client/proc/debug_grant_slot_spell_pack()
	set name = "Grant Slot Spell Pack"
	set category = "Debug"

	if(!check_rights_for(src, R_DEBUG))
		return

	var/mob/living/carbon/human/caster = mob
	if(!istype(caster) || !caster.mind)
		to_chat(src, span_warning("I must be controlling a human with a mind to grant slot spells."))
		return

	if(!caster.mind.spell_slots)
		// The pack holds spells up to level five, so a fresh caster starts at the level that opens them.
		caster.mind.setup_spell_slots(CASTER_FULL, null, null, 9)
	var/datum/spell_slots/slots = caster.mind.spell_slots
	slots.restore_all_slots()
	slots.short_rest_current = slots.get_short_rest_max()
	slots.long_rest_ready = TRUE

	var/static/list/spells_to_grant = list(
		/datum/action/cooldown/spell/projectile/fireball,
		/datum/action/cooldown/spell/projectile/frost_bolt,
		/datum/action/cooldown/spell/projectile/acid_splash,
		/datum/action/cooldown/spell/projectile/lightning,
		/datum/action/cooldown/spell/conjure/familiar,
		/datum/action/cooldown/spell/healing,
		/datum/action/cooldown/spell/sacred_flame,
		/datum/action/cooldown/spell/mind_spike,
		/datum/action/cooldown/spell/undirected/arcane_recovery,
		/datum/action/cooldown/spell/undirected/touch/prestidigitation,
		/datum/action/cooldown/spell/undirected/conjure_item/light,
	)
	for(var/spell_type in spells_to_grant)
		caster.add_spell(spell_type)

	caster.grant_spell_slot_hud()
	to_chat(src, span_notice("Slot spell pack granted."))
