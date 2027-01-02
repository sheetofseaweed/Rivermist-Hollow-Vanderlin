// Spell mastery: form and technique tracks, learned spells and the prepared set. Owned by the mind.

/datum/mind
	/// Forms, techniques, learned and prepared spells. Null until a caster needs it.
	var/datum/spell_mastery/spell_mastery

/datum/mind/proc/get_spell_mastery()
	RETURN_TYPE(/datum/spell_mastery)
	if(!spell_mastery)
		spell_mastery = new(src)
	return spell_mastery

/datum/spell_mastery
	var/datum/mind/owner
	/// Technique define to points invested.
	var/list/technique_levels = list()
	/// Form define to points invested.
	var/list/form_levels = list()
	/// Free points, spendable only on form tracks.
	var/unspent_form_points = 0
	/// Free points, spendable only on technique tracks.
	var/unspent_technique_points = 0
	var/initial_form_points = 0
	var/initial_technique_points = 0
	/// Track define to points left for buying spells under it.
	var/list/spendable_form_points = list()
	var/list/spendable_technique_points = list()
	var/total_form_points_earned = 0
	var/total_technique_points_earned = 0
	/// Learned spell typepaths.
	var/list/unlocked_spells = list()
	/// Spell typepath to list(form points, technique points) paid for it; bonus spells hold their track bump.
	var/list/paid_spell_costs = list()
	/// Learned spells that came free with a role or a gift; they cannot be forgotten for their price.
	var/list/gifted_spells = list()
	/// Technique points given through grant_bonus_technique() so far.
	var/bonus_technique_given = 0
	/// Slot levels spent on casts so far.
	var/slot_levels_cast = 0
	/// Casting milestones already paid.
	var/casting_milestones = 0
	/// Whether a studied spell can be forgotten now; each long rest sets it again.
	var/forget_ready = TRUE
	/// TRADITION_* defines studied at the plain price; null treats every spell as its own.
	var/list/traditions
	/// Spell typepath to its persistent action, so cooldowns survive un-preparing.
	var/list/granted_actions = list()
	/// Wizards prepare slot spells from a grimoire; innate casters cast everything they know.
	var/uses_preparation = FALSE
	/// Forms this craft may study, set by the job; null leaves every form open, as for wizards.
	var/list/allowed_forms
	/// Job spawn points land once, whichever of the job and its advanced class runs first.
	var/job_points_granted = FALSE
	var/list/prepared_spells = list()
	/// The grimoire preparing needs at hand; a long rest recalls it.
	var/datum/weakref/bound_book_ref
	/// Set when a bound grimoire was destroyed, so the next long rest replaces it.
	var/bound_book_lost = FALSE
	var/datum/weakref/body_ref
	/// The one spellbook window for this mastery; reopening updates it instead of stacking windows.
	var/datum/spellbook/ui

/datum/spell_mastery/New(datum/mind/mind)
	. = ..()
	owner = mind
	RegisterSignal(owner, COMSIG_MIND_SPELL_REST, PROC_REF(on_rest))
	on_body_changed(owner?.current)

/datum/spell_mastery/Destroy(force)
	QDEL_NULL(ui)
	remove_granted_spells()
	for(var/spell_path in granted_actions)
		qdel(granted_actions[spell_path])
	granted_actions = null
	unlocked_spells = null
	paid_spell_costs = null
	gifted_spells = null
	traditions = null
	prepared_spells = null
	technique_levels = null
	form_levels = null
	spendable_form_points = null
	spendable_technique_points = null
	if(owner)
		UnregisterSignal(owner, COMSIG_MIND_SPELL_REST)
	owner = null
	bound_book_ref = null
	body_ref = null
	return ..()

/datum/spell_mastery/proc/get_body()
	RETURN_TYPE(/mob/living)
	return owner?.current

/datum/spell_mastery/proc/get_mastery_user()
	return get_body()

/// Opens or refreshes the single spellbook window for user; a wizard must pass the bound grimoire held in hand.
/datum/spell_mastery/proc/open_ui(mob/living/user, obj/item/spellbook/used_book)
	if(!user)
		return
	if(!can_open_ui(user, used_book))
		return
	if(!ui)
		ui = new(user, src)
	ui.owner = user
	ui.ui_interact(user)

/// Wizards open Spellcraft only by using their own bound grimoire while holding it.
/datum/spell_mastery/proc/can_open_ui(mob/living/user, obj/item/spellbook/used_book, feedback = TRUE)
	if(!uses_preparation)
		return TRUE
	if(used_book && used_book == bound_book_ref?.resolve() && is_book_in_hands(user))
		return TRUE
	if(feedback && user)
		to_chat(user, span_warning("I need my grimoire in hand to work on my spells."))
	return FALSE

/// Moves the granted actions from the old body to the new one.
/datum/spell_mastery/proc/on_body_changed(mob/living/body)
	remove_granted_spells()
	body_ref = istype(body) ? WEAKREF(body) : null
	sync_granted()

/datum/spell_mastery/proc/remove_granted_spells()
	for(var/spell_path in granted_actions)
		var/datum/action/cooldown/spell/spell = granted_actions[spell_path]
		if(spell?.owner)
			spell.Remove(spell.owner)

/// Rank of the arcane skill on the current body; study gates read it.
/datum/spell_mastery/proc/get_rank()
	var/mob/living/body = get_body()
	if(!body)
		return 0
	return clamp(round(body.get_skill_level(/datum/attribute/skill/magic/arcane)), SKILL_RANK_NONE, SKILL_RANK_LEGENDARY)

/// The step behind the prepared count: half the class level rounded up, or the arcane rank without slot state.
/datum/spell_mastery/proc/get_preparation_rank()
	var/datum/spell_slots/slots = owner?.spell_slots
	return slots ? slots.get_pool_rank() : get_rank()

// Points

/datum/spell_mastery/proc/adjust_technique_points(amount)
	initial_technique_points += amount
	unspent_technique_points += amount

/datum/spell_mastery/proc/adjust_form_points(amount)
	initial_form_points += amount
	unspent_form_points += amount

/datum/spell_mastery/proc/get_technique_level(technique)
	if(!technique)
		return 0
	return technique_levels[technique] || 0

/datum/spell_mastery/proc/get_form_level(form)
	if(!form)
		return 0
	return form_levels[form] || 0

/datum/spell_mastery/proc/get_technique_rank_name(technique)
	return get_rank_name_for_level(get_technique_level(technique))

/datum/spell_mastery/proc/get_form_rank_name(form)
	return get_rank_name_for_level(get_form_level(form))

/datum/spell_mastery/proc/get_rank_name_for_level(level)
	var/best_name = "Untrained"
	var/best_threshold = -1
	for(var/threshold_text in GLOB.mastery_rank_names)
		var/threshold = text2num(threshold_text)
		if(level >= threshold && threshold > best_threshold)
			best_threshold = threshold
			best_name = GLOB.mastery_rank_names[threshold_text]
	return best_name

/// Recomputes unspent pools from lifetime totals minus investments and known spells.
/datum/spell_mastery/proc/recalculate_unspent_points()
	total_form_points_earned = initial_form_points
	total_technique_points_earned = initial_technique_points

	var/spent_on_forms = 0
	var/spent_on_techniques = 0

	spendable_form_points.Cut()
	spendable_technique_points.Cut()

	for(var/form in form_levels)
		var/lvl = form_levels[form]
		spent_on_forms += lvl
		spendable_form_points[form] = lvl

	for(var/technique in technique_levels)
		var/lvl = technique_levels[technique]
		spent_on_techniques += lvl
		spendable_technique_points[technique] = lvl

	for(var/datum/action/cooldown/spell/spell_path as anything in unlocked_spells)
		var/list/paid = get_paid_cost(spell_path)
		var/req_form = initial(spell_path.required_form)
		if(req_form)
			spendable_form_points[req_form] -= paid[1]
		var/req_technique = initial(spell_path.required_technique)
		if(req_technique)
			spendable_technique_points[req_technique] -= paid[2]

	unspent_form_points = max(0, total_form_points_earned - spent_on_forms)
	unspent_technique_points = max(0, total_technique_points_earned - spent_on_techniques)

/datum/spell_mastery/proc/invest_technique(technique, amount = 1)
	if(!technique || amount <= 0)
		return FALSE
	if(amount > unspent_technique_points)
		return FALSE
	unspent_technique_points -= amount
	technique_levels[technique] = get_technique_level(technique) + amount
	spendable_technique_points[technique] = (spendable_technique_points[technique] || 0) + amount
	return TRUE

/// Whether this craft reaches a form; an unset list opens every form, and formless spells always pass.
/datum/spell_mastery/proc/form_allowed(form)
	return !form || !allowed_forms || (form in allowed_forms)

/datum/spell_mastery/proc/invest_form(form, amount = 1)
	if(!form || amount <= 0 || !form_allowed(form))
		return FALSE
	if(amount > unspent_form_points)
		return FALSE
	unspent_form_points -= amount
	form_levels[form] = get_form_level(form) + amount
	spendable_form_points[form] = (spendable_form_points[form] || 0) + amount
	return TRUE

/// Whether spell_path shares none of this mastery's traditions; a mastery without any has nothing outside.
/datum/spell_mastery/proc/is_outside_tradition(datum/action/cooldown/spell/spell_path)
	if(!length(traditions))
		return FALSE
	for(var/spell_tradition in get_spell_traditions(spell_path))
		if(spell_tradition in traditions)
			return FALSE
	return TRUE

/// Returns list(form points, technique points) needed to learn spell_path.
/datum/spell_mastery/proc/get_spell_cost(datum/action/cooldown/spell/spell_path)
	var/multiplier = is_outside_tradition(spell_path) ? TRADITION_OUTSIDE_COST : 1
	var/form_cost = initial(spell_path.required_form) ? multiplier : 0
	var/technique_cost = initial(spell_path.required_technique) ? multiplier : 0
	return list(form_cost, technique_cost)

/// What a known spell was paid with; an unrecorded spell counts one point per track it needs.
/datum/spell_mastery/proc/get_paid_cost(datum/action/cooldown/spell/spell_path)
	var/list/paid = paid_spell_costs[spell_path]
	if(paid)
		return paid
	return list(initial(spell_path.required_form) ? 1 : 0, initial(spell_path.required_technique) ? 1 : 0)

/// initial() is null for list vars, so prerequisites come from a throwaway instance, cached per type.
/proc/get_spell_prerequisites(datum/action/cooldown/spell/spell_path)
	var/static/list/cache
	cache ||= list()
	var/list/prereqs = cache[spell_path]
	if(isnull(prereqs))
		var/datum/action/cooldown/spell/probe = new spell_path()
		prereqs = probe.prerequisite_spells?.Copy() || list()
		qdel(probe)
		cache[spell_path] = prereqs
	return prereqs

/// Highest slot level the mind holds, 0 for none; null when the mind has no slot state.
/datum/spell_mastery/proc/get_highest_slot()
	var/datum/spell_slots/slots = owner?.spell_slots
	if(!slots)
		return null
	for(var/level in SPELL_SLOT_MAX to SPELL_SLOT_MIN step -1)
		if(slots.get_max(level) > 0)
			return level
	return 0

/// Adds a blocker of this code to a learn plan; missing is left out when null.
/proc/add_learn_blocker(list/plan, code, missing)
	var/list/blocker = list("code" = code)
	if(!isnull(missing))
		blocker["missing"] = missing
	var/list/blockers = plan["blockers"]
	blockers += list(blocker)

/// The blocker of this code in a learn plan, or null.
/proc/find_learn_blocker(list/plan, code)
	for(var/list/blocker as anything in plan["blockers"])
		if(blocker["code"] == code)
			return blocker
	return null

/// Whether spell_path is studied, or held from a god or a role; an item only lends its spells.
/datum/spell_mastery/proc/knows_spell(spell_path)
	if(spell_path in unlocked_spells)
		return TRUE
	var/mob/living/body = get_body()
	if(!istype(body))
		return FALSE
	var/datum/action/cooldown/spell/held = body.get_spell(spell_path, TRUE)
	return held && !isitem(held.target)

/// The devotion type behind this caster's faith; without devotion, only a divine caster's patron counts.
/datum/spell_mastery/proc/get_faith_type()
	var/mob/living/body = get_body()
	if(!istype(body))
		return null
	if(ishuman(body))
		var/mob/living/carbon/human/believer = body
		if(believer.cleric)
			return believer.cleric.type
	if(!(TRADITION_DIVINE in traditions))
		return null
	var/datum/patron/god = body.patron
	return istype(god) ? god.devotion_holder : null

/// Whether spell_path is a holy miracle this caster's evil god answers only in its corrupt form.
/datum/spell_mastery/proc/god_forbids(spell_path)
	return (spell_path in get_corrupted_miracles()) && ispath(get_faith_type(), /datum/devotion/faerun/evil)

/// Costs, investments and blockers to learn spell_path; null for a non-spell, a known or a forbidden spell.
/// use_unspent counts unspent points as placeable; only the window places them. level_grace lowers the rank needed.
/datum/spell_mastery/proc/get_learn_plan(datum/action/cooldown/spell/spell_path, level_grace = 0, guided = FALSE, use_unspent = TRUE)
	if(!ispath(spell_path, /datum/action/cooldown/spell) || knows_spell(spell_path) || god_forbids(spell_path))
		return null
	var/form = initial(spell_path.required_form)
	var/technique = initial(spell_path.required_technique)
	var/list/cost = get_spell_cost(spell_path)
	var/level_req = initial(spell_path.required_level)
	var/rank = (form && level_req > 0) ? max(0, level_req - level_grace) : 0
	var/form_level = get_form_level(form)
	var/free_form = form ? (spendable_form_points[form] || 0) : 0
	var/free_technique = technique ? (spendable_technique_points[technique] || 0) : 0
	var/list/plan = list(
		"form_cost" = cost[1],
		"technique_cost" = cost[2],
		"rank" = rank,
		"invest_form" = form ? max(rank - form_level, cost[1] - free_form, 0) : 0,
		"invest_technique" = technique ? max(cost[2] - free_technique, 0) : 0,
		"blockers" = list(),
	)

	if(!guided && is_outside_tradition(spell_path))
		add_learn_blocker(plan, "tradition")
	if(!form_allowed(form))
		add_learn_blocker(plan, "form")
	var/slot_level = initial(spell_path.slot_level)
	var/highest_slot = get_highest_slot()
	if(!isnull(highest_slot) && isnum(slot_level) && slot_level >= SPELL_SLOT_MIN && highest_slot < slot_level)
		add_learn_blocker(plan, "slot", slot_level)
	for(var/prereq_path in get_spell_prerequisites(spell_path))
		if(!knows_spell(prereq_path))
			add_learn_blocker(plan, "prerequisite")
			break

	// Investing in a form raises its level and its free points together.
	var/placeable_form = (use_unspent && form_allowed(form)) ? unspent_form_points : 0
	var/placeable_technique = use_unspent ? unspent_technique_points : 0
	if(form && form_level + placeable_form < rank)
		add_learn_blocker(plan, "rank", rank - form_level - placeable_form)
	if(form && free_form + placeable_form < cost[1])
		add_learn_blocker(plan, "form_points", cost[1] - free_form - placeable_form)
	if(technique && free_technique + placeable_technique < cost[2])
		add_learn_blocker(plan, "technique_points", cost[2] - free_technique - placeable_technique)
	return plan

/// Whether spell_path can be learned with no point placed first; known spells return FALSE.
/// Only a guided learn, by teacher or scroll, reaches a spell outside the tradition.
/datum/spell_mastery/proc/can_learn_spell(datum/action/cooldown/spell/spell_path, level_grace = 0, guided = FALSE)
	var/list/plan = get_learn_plan(spell_path, level_grace, guided)
	if(!plan || length(plan["blockers"]))
		return FALSE
	return !plan["invest_form"] && !plan["invest_technique"]

/// Places the unspent points the plan asks for into the spell's tracks, then learns it.
/datum/spell_mastery/proc/try_invest_and_learn(datum/action/cooldown/spell/spell_path)
	var/list/plan = get_learn_plan(spell_path)
	if(!plan || length(plan["blockers"]))
		return FALSE
	if(plan["invest_form"] && !invest_form(initial(spell_path.required_form), plan["invest_form"]))
		return FALSE
	if(plan["invest_technique"] && !invest_technique(initial(spell_path.required_technique), plan["invest_technique"]))
		return FALSE
	return try_learn_spell(spell_path)

/datum/spell_mastery/proc/try_learn_spell(datum/action/cooldown/spell/spell_path, level_grace = 0, guided = FALSE)
	if(!can_learn_spell(spell_path, level_grace, guided))
		return FALSE

	var/technique = initial(spell_path.required_technique)
	var/form = initial(spell_path.required_form)
	var/list/cost = get_spell_cost(spell_path)
	if(form)
		spendable_form_points[form] -= cost[1]
	if(technique)
		spendable_technique_points[technique] -= cost[2]

	paid_spell_costs[spell_path] = cost
	gifted_spells -= spell_path
	unlocked_spells += spell_path
	if(uses_preparation && needs_preparation(spell_path) && length(prepared_spells) < get_max_prepared())
		prepared_spells += spell_path
	sync_granted()
	return TRUE

/datum/spell_mastery/proc/try_unlearn_spell(datum/action/cooldown/spell/spell_path)
	if(!can_unlearn_spell(spell_path))
		return FALSE

	var/technique = initial(spell_path.required_technique)
	var/form = initial(spell_path.required_form)
	var/list/paid = get_paid_cost(spell_path)
	if(form)
		spendable_form_points[form] += paid[1]
	if(technique)
		spendable_technique_points[technique] += paid[2]

	paid_spell_costs -= spell_path
	gifted_spells -= spell_path
	unlocked_spells -= spell_path
	prepared_spells -= spell_path
	forget_action(spell_path)
	return TRUE

/datum/spell_mastery/proc/can_unlearn_spell(spell_path)
	return (spell_path in unlocked_spells)

/// Why spell_path cannot be forgotten for its price now, or null when it can.
/datum/spell_mastery/proc/get_forget_refusal(datum/action/cooldown/spell/spell_path)
	if(!(spell_path in unlocked_spells))
		return knows_spell(spell_path) ? "This spell was given to me, not studied. I cannot trade it back." : "I have not studied this spell."
	if(spell_path in gifted_spells)
		return "This spell was given to me, not studied. I cannot trade it back."
	for(var/datum/action/cooldown/spell/other_path as anything in unlocked_spells)
		if(other_path == spell_path || (other_path in gifted_spells))
			continue
		if(spell_path in get_spell_prerequisites(other_path))
			return "[initial(other_path.name)] builds on this spell. I must forget that one first."
	var/datum/action/cooldown/spell/spell = granted_actions[spell_path]
	if(spell && (spell.currently_charging || !isnull(spell.cast_slot_level)))
		return "I am casting this spell right now."
	if(!forget_ready)
		return "I have already forgotten a spell. I can forget another after my next long rest."
	return null

/// Forgets a studied spell once per long rest; its price returns as free points of the same tracks.
/datum/spell_mastery/proc/forget_spell(datum/action/cooldown/spell/spell_path)
	var/mob/living/body = get_body()
	var/refusal = get_forget_refusal(spell_path)
	if(refusal)
		if(body)
			to_chat(body, span_warning(refusal))
		return FALSE
	if(!try_unlearn_spell(spell_path))
		return FALSE
	forget_ready = FALSE
	if(body)
		to_chat(body, span_notice("I let [initial(spell_path.name)] slip from my mind. The points it held are free again."))
	return TRUE

/// Ends the spell's concentration effect, then takes its action away for good.
/datum/spell_mastery/proc/forget_action(spell_path)
	var/datum/action/cooldown/spell/spell = granted_actions[spell_path]
	if(!spell)
		return
	var/datum/spell_slots/slots = owner?.spell_slots
	if(slots?.get_concentration() == spell)
		slots.break_concentration(CONCENTRATION_DISMISSED)
	if(spell.owner)
		spell.Remove(spell.owner)
	granted_actions -= spell_path
	qdel(spell)

/**
 * Grants a spell directly, bypassing the spendable-point check.
 * Use this for innate or bonus spells rather than editing the lists.
 */
/datum/spell_mastery/proc/grant_bonus_spell(datum/action/cooldown/spell/spell, mob/living/user)
	if(!istype(spell) || !user)
		return FALSE
	var/spell_path = spell.type
	if(spell_path in unlocked_spells)
		return FALSE

	unlocked_spells += spell_path
	gifted_spells |= spell_path
	granted_actions[spell_path] = spell
	if(needs_preparation(spell_path))
		prepared_spells |= spell_path

	// Bump the track and lifetime totals so the recalculation never charges for a free spell.
	var/req_form = spell.required_form
	var/req_technique = spell.required_technique
	// A free spell is charged its one-point bump whatever its tradition.
	paid_spell_costs[spell_path] = list(req_form ? 1 : 0, req_technique ? 1 : 0)
	if(req_form)
		form_levels[req_form] = get_form_level(req_form) + 1
		initial_form_points += 1
	if(req_technique)
		technique_levels[req_technique] = get_technique_level(req_technique) + 1
		initial_technique_points += 1

	recalculate_unspent_points()
	return TRUE

// Preparation

/// Slot spells need preparing; cantrips and legacy mana spells are always ready.
/datum/spell_mastery/proc/needs_preparation(datum/action/cooldown/spell/spell_path)
	var/level = initial(spell_path.slot_level)
	return !isnull(level) && level >= 1

/// Spells held in mind at once: by rank, plus the caster's own casting stat modifier.
/datum/spell_mastery/proc/get_max_prepared()
	var/modifier = owner?.spell_slots?.get_casting_modifier(TRUE) || 0
	return max(MAX_PREPARED_SPELLS(get_preparation_rank()) + modifier, 1)

/datum/spell_mastery/proc/is_prepared(spell_path)
	return !uses_preparation || !needs_preparation(spell_path) || (spell_path in prepared_spells)

/datum/spell_mastery/proc/is_book_at_hand()
	var/obj/item/spellbook/book = bound_book_ref?.resolve()
	var/mob/living/body = get_body()
	return book && body && (book.loc == body)

/// Whether holder, or the current body, holds the bound grimoire in a hand.
/datum/spell_mastery/proc/is_book_in_hands(mob/living/holder)
	var/obj/item/spellbook/book = bound_book_ref?.resolve()
	holder ||= get_body()
	return !!(book && holder && holder.is_holding(book))

/// Preparing happens outside combat mode, with the grimoire at hand.
/datum/spell_mastery/proc/can_prepare(feedback = TRUE)
	var/mob/living/body = get_body()
	if(!uses_preparation || !body)
		return FALSE
	if(body.cmode)
		if(feedback)
			to_chat(body, span_warning("I cannot prepare spells while ready for combat."))
		return FALSE
	if(!is_book_at_hand())
		if(feedback)
			to_chat(body, span_warning("I need my grimoire at hand to prepare spells."))
		return FALSE
	return TRUE

/datum/spell_mastery/proc/set_prepared(datum/action/cooldown/spell/spell_path, state)
	if(!(spell_path in unlocked_spells) || !needs_preparation(spell_path))
		return FALSE
	if(!can_prepare())
		return FALSE
	if(state)
		if(spell_path in prepared_spells)
			return TRUE
		if(length(prepared_spells) >= get_max_prepared())
			to_chat(get_body(), span_warning("I cannot hold more spells in mind. [get_max_prepared()] is my limit."))
			return FALSE
		prepared_spells += spell_path
	else
		prepared_spells -= spell_path
	sync_granted()
	return TRUE

/// Grants prepared spells to the body and removes the rest; actions persist so cooldowns do.
/datum/spell_mastery/proc/sync_granted()
	var/mob/living/body = get_body()
	for(var/spell_path in unlocked_spells)
		var/datum/action/cooldown/spell/spell = granted_actions[spell_path]
		var/wanted = body && is_prepared(spell_path)
		if(wanted)
			if(!spell)
				spell = new spell_path()
				granted_actions[spell_path] = spell
			if(spell.owner != body)
				spell.Grant(body)
		else if(spell?.owner)
			spell.Remove(spell.owner)

// Grimoire binding

/datum/spell_mastery/proc/bind_book(obj/item/spellbook/book)
	var/obj/item/spellbook/old_book = bound_book_ref?.resolve()
	if(old_book && old_book != book)
		UnregisterSignal(old_book, COMSIG_PARENT_QDELETING)
	bound_book_ref = WEAKREF(book)
	bound_book_lost = FALSE
	RegisterSignal(book, COMSIG_PARENT_QDELETING, PROC_REF(on_book_deleted), override = TRUE)

/datum/spell_mastery/proc/on_book_deleted(datum/source)
	SIGNAL_HANDLER
	bound_book_ref = null
	bound_book_lost = TRUE

/datum/spell_mastery/proc/on_rest(datum/source, rest_type)
	SIGNAL_HANDLER
	if(rest_type & REST_LONG)
		forget_ready = TRUE
		recall_bound_book()

/// A long rest brings a lost grimoire back, or replaces a destroyed one with a plain copy.
/datum/spell_mastery/proc/recall_bound_book()
	var/mob/living/body = get_body()
	if(!body || !uses_preparation)
		return
	var/obj/item/spellbook/book = bound_book_ref?.resolve()
	if(book)
		// A grimoire in a bag I carry is not lost.
		if(book.is_carried_by(body))
			return
		book.return_to(body)
		to_chat(body, span_notice("My grimoire finds its way back to me."))
		return
	if(!bound_book_lost)
		return
	book = new /obj/item/spellbook(get_turf(body))
	book.bind_owner(owner)
	body.put_in_hands(book)
	to_chat(body, span_notice("A plain grimoire takes shape in my hands, bound to me as the old one was."))

// Points earned in play

/// Whether this mastery studies spells at all; one that never held points earns none.
/datum/spell_mastery/proc/is_studying()
	return uses_preparation || initial_form_points || initial_technique_points

/// Technique points grant_bonus_technique() would still give.
/datum/spell_mastery/proc/get_bonus_technique_room()
	return max(BONUS_TECHNIQUE_CAP - bonus_technique_given, 0)

/// Gives up to amount unspent technique points within the cap. Returns how many; the caller tells the caster.
/datum/spell_mastery/proc/grant_bonus_technique(amount = 1)
	if(QDELETED(src))
		return 0
	var/given = min(round(amount), get_bonus_technique_room())
	if(given <= 0)
		return 0
	bonus_technique_given += given
	adjust_technique_points(given)
	recalculate_unspent_points()
	return given

/// The caster's slot pool: each slot of the class ladder counts its level.
/datum/spell_mastery/proc/get_slot_pool()
	. = 0
	var/datum/spell_slots/slots = owner?.spell_slots
	if(!slots?.has_slot_ladder())
		return
	for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
		. += level * slots.get_max(level)

/// Slot levels cast that pay the next milestone; null when all are paid or the caster earns none.
/datum/spell_mastery/proc/get_next_milestone()
	var/list/milestones = CASTING_MILESTONE_POOLS
	if(casting_milestones >= length(milestones) || !is_studying())
		return null
	var/pool = get_slot_pool()
	return pool ? CEILING(milestones[casting_milestones + 1] * pool, 1) : null

/// Counts a slot spent on a cast and pays every milestone it reaches.
/datum/spell_mastery/proc/count_slot_cast(level)
	if(QDELETED(src) || !is_studying() || !get_slot_pool())
		return
	slot_levels_cast += level
	var/needed = get_next_milestone()
	while(needed && slot_levels_cast >= needed)
		pay_casting_milestone()
		needed = get_next_milestone()

/// One milestone: a form point always, a technique point while the cap has room.
/datum/spell_mastery/proc/pay_casting_milestone()
	casting_milestones++
	adjust_form_points(1)
	recalculate_unspent_points()
	var/technique_gain = grant_bonus_technique()
	var/mob/living/body = get_body()
	if(!body)
		return
	if(technique_gain)
		to_chat(body, span_notice("My practice at casting grants me 1 form point and 1 technique point. Spellcraft can spend them."))
	else
		to_chat(body, span_notice("My practice at casting grants me 1 form point. It gives no technique point: only a higher casting rank can teach me more technique."))

/// Pays a technique point for each slot level a gained class level opened, outside the cap.
/datum/spell_mastery/proc/pay_opened_slot_levels(opened)
	if(QDELETED(src) || opened <= 0 || !is_studying())
		return FALSE
	adjust_technique_points(opened)
	recalculate_unspent_points()
	var/mob/living/body = get_body()
	if(body)
		to_chat(body, span_notice("Stronger slots open to me, and with them [opened] technique point[opened == 1 ? "" : "s"]. Spellcraft can spend [opened == 1 ? "it" : "them"]."))
	return TRUE

// Point adjustment helpers

/// Each slot-skill rank gained pays a form point; Apprentice, Expert and Legendary add a technique point.
/datum/spell_mastery/proc/pay_rank_points(new_rank, old_rank)
	if(QDELETED(src) || new_rank <= old_rank)
		return FALSE
	if(!is_studying())
		return FALSE
	var/form_gain = new_rank - old_rank
	var/technique_gain = 0
	for(var/rank in old_rank + 1 to new_rank)
		if(rank == SKILL_RANK_APPRENTICE || rank == SKILL_RANK_EXPERT || rank == SKILL_RANK_LEGENDARY)
			technique_gain++
	adjust_form_points(form_gain)
	if(technique_gain)
		adjust_technique_points(technique_gain)
	recalculate_unspent_points()
	var/mob/living/body = get_body()
	if(body)
		var/gained = "[form_gain] form point[form_gain == 1 ? "" : "s"]"
		if(technique_gain)
			gained += " and [technique_gain] technique point[technique_gain == 1 ? "" : "s"]"
		to_chat(body, span_notice("My deeper study grants me [gained]. Spellcraft can spend them."))
	return TRUE

/datum/spell_mastery/proc/adjust_form_mastery_points(points, used_points = FALSE, specific_form = null)
	if(QDELETED(src))
		return
	if(specific_form)
		if(used_points)
			spendable_form_points[specific_form] = max(0, (spendable_form_points[specific_form] || 0) - points)
		else
			form_levels[specific_form] = max(0, get_form_level(specific_form) + points)
			initial_form_points += points
	else
		if(used_points)
			unspent_form_points = max(0, unspent_form_points - points)
		else
			adjust_form_points(points)
	recalculate_unspent_points()

/datum/spell_mastery/proc/adjust_technique_mastery_points(points, used_points = FALSE, specific_technique = null)
	if(QDELETED(src))
		return
	if(specific_technique)
		if(used_points)
			spendable_technique_points[specific_technique] = max(0, (spendable_technique_points[specific_technique] || 0) - points)
		else
			technique_levels[specific_technique] = max(0, get_technique_level(specific_technique) + points)
			initial_technique_points += points
	else
		if(used_points)
			unspent_technique_points = max(0, unspent_technique_points - points)
		else
			adjust_technique_points(points)
	recalculate_unspent_points()

/datum/spell_mastery/proc/reset_form_mastery_points(silent = TRUE)
	if(QDELETED(src))
		return
	initial_form_points = 0
	unspent_form_points = 0
	if(!silent && get_body())
		to_chat(get_body(), span_boldwarning("I lost all my form mastery points!"))
	recalculate_unspent_points()

/datum/spell_mastery/proc/reset_technique_mastery_points(silent = TRUE)
	if(QDELETED(src))
		return
	initial_technique_points = 0
	unspent_technique_points = 0
	if(!silent && get_body())
		to_chat(get_body(), span_boldwarning("I lost all my technique mastery points!"))
	recalculate_unspent_points()

// Mob helpers

/mob/proc/adjust_form_mastery_points(points, used_points = FALSE, specific_form = null)
	return

/mob/proc/adjust_technique_mastery_points(points, used_points = FALSE, specific_technique = null)
	return

/mob/living/adjust_form_mastery_points(points, used_points = FALSE, specific_form = null)
	mind?.get_spell_mastery().adjust_form_mastery_points(points, used_points, specific_form)

/mob/living/adjust_technique_mastery_points(points, used_points = FALSE, specific_technique = null)
	mind?.get_spell_mastery().adjust_technique_mastery_points(points, used_points, specific_technique)

/// Innate casters open their spell list without a grimoire.
/datum/action/innate/open_spellbook
	name = "Innate Spells"
	desc = "Review the forms and techniques of your innate magic."
	button_icon = 'icons/mob/actions/roguespells.dmi'
	button_icon_state = "book1"

/datum/action/innate/open_spellbook/Activate()
	var/mob/living/user = owner
	if(!istype(user) || !user.mind)
		return
	user.mind.get_spell_mastery().open_ui(user)
