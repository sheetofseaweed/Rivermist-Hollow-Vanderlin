// Debug grants for the spell slot system. Registered under the debug admin verbs.

/client/proc/debug_grant_spell_slots()
	set name = "Grant Spell Slots"
	set category = "Debug"

	if(!check_rights_for(src, R_DEBUG))
		return

	var/mob/living/carbon/human/caster = mob
	if(!istype(caster) || !caster.mind)
		to_chat(src, span_warning("I must be controlling a human with a mind to grant spell slots."))
		return

	var/static/list/archetypes = list(CASTER_FULL, CASTER_HALF, CASTER_THIRD, CASTER_PACT)
	var/archetype = tgui_input_list(src, "Caster archetype", "Spell Slots", archetypes, CASTER_FULL)
	if(!archetype)
		return
	var/level = tgui_input_number(src, "Class level, 0 to [CLASS_LEVEL_MAX]", "Spell Slots", caster.mind.spell_slots?.get_class_level() || 5, CLASS_LEVEL_MAX, 0)
	if(isnull(level))
		return
	var/datum/spell_slots/slots = caster.mind.setup_spell_slots(archetype, null, null, level)
	slots.set_fixed_slots(null)
	slots.restore_all_slots()
	slots.short_rest_current = slots.get_short_rest_max()
	slots.long_rest_ready = TRUE
	caster.grant_spell_slot_hud()
	to_chat(src, span_notice("Spell slots granted: [archetype] caster at level [slots.get_class_level()]."))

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
		/datum/action/cooldown/spell/projectile/fireball/greater,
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
