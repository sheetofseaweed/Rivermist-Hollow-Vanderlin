/// TGUI front for a spell mastery: tracks, catalogue, learning and the prepared set.
/datum/spellbook
	var/mob/living/owner
	var/datum/spell_mastery/mastery
	/// Allows refunding known spells.
	var/unlearn_mode = FALSE

/datum/spellbook/New(mob/living/owner, datum/spell_mastery/_mastery)
	src.owner = owner
	mastery = _mastery || owner?.mind?.get_spell_mastery()

/datum/spellbook/Destroy(force)
	owner = null
	mastery = null
	return ..()

/datum/spellbook/ui_state(mob/user)
	return GLOB.always_state

/// A wizard's window closes once the bound grimoire leaves their hands.
/datum/spellbook/ui_status(mob/user, datum/ui_state/state)
	if(mastery?.uses_preparation && !mastery.is_book_in_hands(user))
		return UI_CLOSE
	return ..()

/datum/spellbook/proc/open_unlearn(mob/user)
	unlearn_mode = TRUE
	ui_interact(user)

/datum/spellbook/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "SpellBook")
		ui.open()

/datum/spellbook/ui_static_data(mob/user)
	var/list/data = list()
	data["forms"] = GLOB.all_forms
	data["techniques"] = GLOB.all_techniques
	data["ranks"] = get_spellcraft_ranks()
	data["spells"] = get_spellcraft_catalogue()
	return data

/// Text path to typepath for every spell the window offers: learnable, of a form, by slot level then name.
/proc/get_spellcraft_paths()
	var/static/list/paths
	if(paths)
		return paths
	var/list/found = list()
	for(var/datum/action/cooldown/spell/spell_path as anything in subtypesof(/datum/action/cooldown/spell))
		if(!initial(spell_path.learnable) || !initial(spell_path.required_form))
			continue
		found += spell_path
	sortTim(found, GLOBAL_PROC_REF(cmp_spellcraft_order))
	paths = list()
	for(var/spell_path in found)
		paths["[spell_path]"] = spell_path
	return paths

/// Slot level ascending with spells of no slot level last, then name.
/proc/cmp_spellcraft_order(datum/action/cooldown/spell/first, datum/action/cooldown/spell/second)
	var/first_level = initial(first.slot_level)
	var/second_level = initial(second.slot_level)
	if(first_level != second_level)
		if(isnull(first_level))
			return 1
		if(isnull(second_level))
			return -1
		return first_level - second_level
	return sorttext(initial(second.name), initial(first.name))

/// The window's spell catalogue, built once; the same for every caster.
/proc/get_spellcraft_catalogue()
	var/static/list/catalogue
	if(catalogue)
		return catalogue
	catalogue = list()
	var/list/paths = get_spellcraft_paths()
	for(var/path_text in paths)
		var/datum/action/cooldown/spell/spell_path = paths[path_text]
		var/slot_level = initial(spell_path.slot_level)
		var/list/prerequisites = list()
		for(var/prerequisite in get_spell_prerequisites(spell_path))
			prerequisites += "[prerequisite]"
		catalogue += list(list(
			"path" = path_text,
			"name" = initial(spell_path.name),
			"desc" = initial(spell_path.desc),
			"form" = initial(spell_path.required_form),
			"technique" = initial(spell_path.required_technique),
			"rank" = initial(spell_path.required_level),
			"slotLevel" = isnum(slot_level) ? slot_level : null,
			"traditions" = get_traditions_text(get_spell_traditions(spell_path)),
			"icon" = "[initial(spell_path.button_icon)]",
			"iconState" = initial(spell_path.button_icon_state),
			"heretical" = initial(spell_path.heretical_spell) ? 1 : 0,
			"concentration" = initial(spell_path.concentration) ? 1 : 0,
			"prerequisites" = prerequisites,
		))
	return catalogue

/// Mastery rank thresholds and names, ascending by level.
/proc/get_spellcraft_ranks()
	var/static/list/ranks
	if(ranks)
		return ranks
	var/list/levels = list()
	for(var/level_text in GLOB.mastery_rank_names)
		levels += text2num(level_text)
	sortTim(levels, GLOBAL_PROC_REF(cmp_numeric_asc))
	ranks = list()
	for(var/level in levels)
		ranks += list(list("level" = level, "name" = GLOB.mastery_rank_names["[level]"]))
	return ranks

/// The forms the craft may study, plus any form a known spell already uses.
/datum/spellbook/proc/get_shown_forms()
	if(!mastery || !mastery.allowed_forms)
		return GLOB.all_forms
	var/list/shown = list()
	for(var/form in GLOB.all_forms)
		if(mastery.form_allowed(form))
			shown += form
			continue
		for(var/datum/action/cooldown/spell/known as anything in mastery.unlocked_spells)
			if(initial(known.required_form) == form)
				shown += form
				break
	return shown

/datum/spellbook/ui_data(mob/user)
	var/list/data = list()
	if(!mastery)
		return data

	data["unspentFormPoints"] = mastery.unspent_form_points
	data["unspentTechniquePoints"] = mastery.unspent_technique_points
	data["unlearnMode"] = unlearn_mode
	data["usesPreparation"] = mastery.uses_preparation
	data["preparedCount"] = length(mastery.prepared_spells)
	data["maxPrepared"] = mastery.get_max_prepared()
	data["canPrepare"] = mastery.can_prepare(FALSE)
	data["bookAtHand"] = mastery.is_book_at_hand()
	data["inCombatMode"] = !!owner?.cmode
	data["slotInfo"] = get_slot_info()
	data["tradition"] = get_traditions_text(mastery.traditions)
	data["highestSlot"] = mastery.get_highest_slot()
	data["bonusTechnique"] = mastery.bonus_technique_given
	data["bonusTechniqueCap"] = BONUS_TECHNIQUE_CAP
	data["slotLevelsCast"] = mastery.slot_levels_cast
	data["nextMilestone"] = mastery.get_next_milestone()
	data["forgetReady"] = mastery.forget_ready

	var/list/form_modifiers = get_modifiers_by_form()
	var/list/technique_modifiers = get_modifiers_by_technique()

	var/list/technique_data = list()
	for(var/technique in GLOB.all_techniques)
		technique_data += list(list(
			"id" = technique,
			"name" = technique,
			"level" = mastery.get_technique_level(technique),
			"rank" = mastery.get_technique_rank_name(technique),
			"free" = mastery.spendable_technique_points[technique] || 0,
			"modifiers" = technique_modifiers[technique],
		))
	data["techniqueLevels"] = technique_data

	var/list/form_data = list()
	for(var/form in get_shown_forms())
		form_data += list(list(
			"id" = form,
			"name" = form,
			"level" = mastery.get_form_level(form),
			"rank" = mastery.get_form_rank_name(form),
			"free" = mastery.spendable_form_points[form] || 0,
			"modifiers" = form_modifiers[form],
		))
	data["formLevels"] = form_data

	var/list/spell_states = list()
	var/list/paths = get_spellcraft_paths()
	for(var/path_text in paths)
		var/datum/action/cooldown/spell/spell_path = paths[path_text]
		var/studied = (spell_path in mastery.unlocked_spells)
		// A craft shows only the forms it may study, besides what it already studied.
		if(!studied && !mastery.form_allowed(initial(spell_path.required_form)))
			continue
		// A miracle the caster's god forbids is not offered, but one already held still shows.
		if(mastery.god_forbids(spell_path) && !mastery.knows_spell(spell_path))
			continue
		var/list/plan = studied ? null : mastery.get_learn_plan(spell_path)
		// A gift from a god or a role is known too, but holds no points and needs no preparing.
		var/gifted = !studied && !plan
		var/list/state = list(
			"known" = (studied || gifted) ? 1 : 0,
			"prepared" = (gifted || (studied && mastery.is_prepared(spell_path))) ? 1 : 0,
			"needsPreparation" = (!gifted && mastery.needs_preparation(spell_path)) ? 1 : 0,
		)
		if(!plan)
			var/list/paid = gifted ? list(0, 0) : mastery.get_paid_cost(spell_path)
			state["formCost"] = paid[1]
			state["techniqueCost"] = paid[2]
			state["investForm"] = 0
			state["investTechnique"] = 0
			state["blockers"] = list()
		else
			state["formCost"] = plan["form_cost"]
			state["techniqueCost"] = plan["technique_cost"]
			state["investForm"] = plan["invest_form"]
			state["investTechnique"] = plan["invest_technique"]
			state["blockers"] = plan["blockers"]
		if(studied)
			var/refusal = mastery.get_forget_refusal(spell_path)
			state["canForget"] = refusal ? 0 : 1
			state["forgetReason"] = refusal
		spell_states[path_text] = state
	data["spellStates"] = spell_states
	return data

/datum/spellbook/proc/get_slot_info()
	return owner?.mind?.spell_slots?.get_ui_info()

/datum/spellbook/ui_act(action, list/params)
	. = ..()
	if(.)
		return
	if(!mastery)
		return

	switch(action)
		if("invest_technique")
			var/technique = params["technique"]
			if(!istext(technique) || !(technique in GLOB.all_techniques))
				return FALSE
			return mastery.invest_technique(technique, 1)

		if("invest_form")
			var/form = params["form"]
			if(!istext(form) || !(form in GLOB.all_forms))
				return FALSE
			return mastery.invest_form(form, 1)

		if("learn_spell")
			var/spell_path = get_spellcraft_spell(params["path"])
			if(!spell_path)
				return FALSE
			return mastery.try_invest_and_learn(spell_path)

		if("unlearn_spell")
			var/spell_path = get_spellcraft_spell(params["path"])
			if(!spell_path)
				return FALSE
			// Unlearning is only allowed in a window opened through open_unlearn.
			if(!unlearn_mode)
				return FALSE
			return mastery.try_unlearn_spell(spell_path)

		if("forget_spell")
			var/spell_path = get_spellcraft_spell(params["path"])
			if(!spell_path)
				return FALSE
			return mastery.forget_spell(spell_path)

		if("prepare_spell")
			var/spell_path = get_spellcraft_spell(params["path"])
			if(!spell_path)
				return FALSE
			var/state = params["state"]
			if(!isnum(state) && !isnull(state))
				return FALSE
			state = !!state
			// Asking for the state the spell is already in changes nothing.
			if(state == !!(spell_path in mastery.prepared_spells))
				return FALSE
			return mastery.set_prepared(spell_path, state)

/// The catalogue typepath named by path_text, or null for anything else.
/datum/spellbook/proc/get_spellcraft_spell(path_text)
	if(!istext(path_text))
		return null
	var/list/paths = get_spellcraft_paths()
	return paths[path_text]

/datum/spellbook/proc/get_modifiers_by_form()
	return get_modifiers_by_key("form")

/datum/spellbook/proc/get_modifiers_by_technique()
	return get_modifiers_by_key("technique")

/// Collects gear modifiers from the body, summed per form or technique.
/datum/spellbook/proc/get_modifiers_by_key(key)
	var/mob/living/body = mastery?.get_body()
	if(!body)
		return list()
	var/list/modifiers = list()
	SEND_SIGNAL(body, COMSIG_SPELL_REQUEST_MODIFIERS, modifiers)

	var/list/by_key = list()
	for(var/list/entry in modifiers)
		var/id = entry[key]
		if(!id)
			continue
		if(!by_key[id])
			by_key[id] = list(SPELLMOD_COST = 1, SPELLMOD_CASTSPEED = 1, SPELLMOD_MAGNITUDE = 0)
		by_key[id][SPELLMOD_COST] *= entry[SPELLMOD_COST]
		by_key[id][SPELLMOD_CASTSPEED] *= entry[SPELLMOD_CASTSPEED]
		by_key[id][SPELLMOD_MAGNITUDE] += entry[SPELLMOD_MAGNITUDE]
	return by_key
