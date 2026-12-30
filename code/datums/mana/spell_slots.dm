/// Slots of levels 1 to 5 by caster level 0 to 12. Row index is level + 1.
GLOBAL_LIST_INIT(spell_slot_rows, list(
	list(0, 0, 0, 0, 0),
	list(2, 0, 0, 0, 0),
	list(3, 0, 0, 0, 0),
	list(4, 2, 0, 0, 0),
	list(4, 3, 0, 0, 0),
	list(4, 3, 2, 0, 0),
	list(4, 3, 3, 0, 0),
	list(4, 3, 3, 1, 0),
	list(4, 3, 3, 2, 0),
	list(4, 3, 3, 3, 1),
	list(4, 3, 3, 3, 2),
	list(4, 3, 3, 3, 2),
	list(4, 3, 3, 3, 2),
))

/// Pact slots by class level 0 to 12 as list(count, slot level). Row index is level + 1.
GLOBAL_LIST_INIT(pact_slot_rows, list(
	list(0, 0),
	list(2, 1),
	list(2, 1),
	list(2, 2),
	list(3, 2),
	list(3, 3),
	list(3, 3),
	list(3, 4),
	list(3, 4),
	list(3, 5),
	list(3, 5),
	list(4, 5),
	list(4, 5),
))

#define FEATURE_CURRENT 1
#define FEATURE_MAX 2
#define FEATURE_REST 3

/datum/mind
	/// Slot, rest, feature and concentration state of a caster. Null for everyone else.
	var/datum/spell_slots/spell_slots

/// Creates the caster state, or re-archetypes an existing one. A null class level keeps the level it has.
/datum/mind/proc/setup_spell_slots(archetype = CASTER_FULL, rank_skill, casting_stat, class_level)
	RETURN_TYPE(/datum/spell_slots)
	if(!spell_slots)
		spell_slots = new(src, archetype, rank_skill, casting_stat, class_level)
		return spell_slots
	spell_slots.archetype = archetype
	// A caster class replaces any slot borrowed before it.
	if(archetype != CASTER_NONE)
		spell_slots.bonus_slots = null
	if(rank_skill)
		spell_slots.rank_skill = rank_skill
	if(casting_stat)
		spell_slots.casting_stat = casting_stat
	if(!isnull(class_level))
		spell_slots.class_level = clamp(round(class_level), 0, CLASS_LEVEL_MAX)
	spell_slots.sync_slots()
	spell_slots.refresh_features()
	return spell_slots

/// Slot state for a mind outside the caster classes: an empty datum that can hold a borrowed slot or a pool.
/datum/mind/proc/ensure_spell_slots()
	RETURN_TYPE(/datum/spell_slots)
	return spell_slots || setup_spell_slots(CASTER_NONE)

/// Makes a mind a caster outside the job system: the ladder, starting mastery points once, the Spellcraft button.
/datum/mind/proc/make_caster(archetype, rank_skill, casting_stat, class_level, form_points = 0, technique_points = 0)
	RETURN_TYPE(/datum/spell_slots)
	. = setup_spell_slots(archetype, rank_skill, casting_stat, class_level)
	var/datum/spell_mastery/mastery = get_spell_mastery()
	mastery.traditions = get_caster_traditions(archetype, rank_skill)
	if(!mastery.job_points_granted && (form_points || technique_points))
		mastery.job_points_granted = TRUE
		mastery.adjust_form_points(form_points)
		mastery.adjust_technique_points(technique_points)
		mastery.recalculate_unspent_points()
	var/mob/living/body = current
	if(!body)
		return
	if(!(locate(/datum/action/innate/open_spellbook) in body.actions))
		var/datum/action/innate/open_spellbook/innate_book = new
		innate_book.Grant(body)
	if(ishuman(body))
		var/mob/living/carbon/human/caster = body
		caster.grant_spell_slot_hud()

/// One slot of this level for a body outside the caster classes. FALSE when it has a class or holds one already.
/mob/living/proc/grant_borrowed_slot(level = SPELL_SLOT_MIN)
	if(!mind || mind.is_slot_caster())
		return FALSE
	if(!mind.ensure_spell_slots().grant_bonus_slot(level))
		return FALSE
	if(ishuman(src))
		var/mob/living/carbon/human/holder = src
		holder.grant_spell_slot_hud()
	return TRUE

/// Creates slots from the assigned job's archetype when a slot spell arrives before the job did.
/mob/living/proc/ensure_spell_slots_for_job()
	if(!mind || mind.spell_slots)
		return mind?.spell_slots
	var/datum/job/role = mind.assigned_role
	if(!role?.caster_archetype)
		return null
	return mind.setup_spell_slots(role.caster_archetype, role.caster_rank_skill, role.caster_stat, role.class_level)

/datum/spell_slots
	var/datum/mind/mind
	var/archetype = CASTER_FULL
	/// Class level 0 to 12. It sizes the slot row and the feature pools; the body's skill does not.
	var/class_level = 0
	/// The class skill: its rank sets spell power, and a rank gained pays mastery points.
	var/rank_skill = /datum/attribute/skill/magic/arcane
	/// Stat behind the class's spells and pools. Null gives no bonus or penalty.
	var/casting_stat
	/// Level 1 to 5 maxima that replace the ladder; debug grants and tests use this.
	var/list/fixed_slots
	/// Slots held outside the ladder, level as text to count; a spell book gives a non-caster one.
	var/list/bonus_slots
	/// Highest slot level ever held, so a level lost and regained opens nothing new.
	var/highest_slot_opened = 0
	var/list/slots_max = list()
	var/list/slots_current = list()
	/// Slot level armed for the next cast only; null takes the lowest slot that fits.
	var/armed_level
	/// The MIN switch: while on, spells with a Minor form cast it and spend no slot.
	var/minor_mode = FALSE
	var/short_rest_max = SHORT_REST_BASE_CHARGES
	var/short_rest_current = SHORT_REST_BASE_CHARGES
	var/extra_short_rest_unlocked = FALSE
	/// A long rest is waiting: nightfall or weariness sets it, the next sleep spends it.
	var/long_rest_ready = FALSE
	/// World time before which weariness cannot set a waiting long rest.
	var/weary_gap_ends = 0
	/// World time before which a pact caster's next short rest is refused.
	var/next_pact_rest = 0
	/// Feature id to list(current, max, rest flags).
	var/list/features = list()
	/// Metamagic id armed for the next eligible cast; null when none.
	var/armed_metamagic
	var/datum/weakref/concentration_ref
	var/hud_collapsed = FALSE
	var/datum/weakref/body_ref
	var/tmp/rest_in_progress = FALSE
	var/tmp/rest_interrupted = FALSE
	var/tmp/rest_last_health
	/// Comforts of the rest going on now; null between rests.
	var/tmp/datum/rest_comforts/comforts
	/// World time of the body's last meal or drink that refreshes; null when it had none.
	var/tmp/last_refreshed
	/// That meal or drink, in words.
	var/tmp/last_refreshment
	/// World time of the last roll to hold charges, so one hit tests a charge at most once.
	var/tmp/last_charge_check

/datum/spell_slots/New(datum/mind/owner, caster_archetype, skill, stat, start_level)
	. = ..()
	mind = owner
	if(caster_archetype)
		archetype = caster_archetype
	if(skill)
		rank_skill = skill
	if(stat)
		casting_stat = stat
	if(!isnull(start_level))
		class_level = clamp(round(start_level), 0, CLASS_LEVEL_MAX)
	for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
		slots_max[num2text(level)] = 0
		slots_current[num2text(level)] = 0
	attach_body(mind?.current)
	sync_slots()

/datum/spell_slots/Destroy(force)
	detach_body()
	QDEL_NULL(comforts)
	QDEL_NULL(tuition)
	concentration_ref = null
	mind = null
	return ..()

/datum/spell_slots/proc/get_body()
	RETURN_TYPE(/mob/living)
	return mind?.current

/// Follows the mind into a new body: signals and HUD. Slots and pools stay as the mind left them.
/datum/spell_slots/proc/attach_body(mob/living/body)
	detach_body()
	update_tuition()
	if(!istype(body))
		return
	body_ref = WEAKREF(body)
	RegisterSignal(body, COMSIG_SKILL_RANK_CHANGE, PROC_REF(on_rank_change))
	RegisterSignal(body, COMSIG_LIVING_WOUND_GAINED, PROC_REF(on_wound))
	RegisterSignal(body, COMSIG_LIVING_HEAD_STRUCK, PROC_REF(on_head_struck))
	RegisterSignal(body, COMSIG_MOB_DEATH, PROC_REF(on_death))
	RegisterSignals(body, LAND_SERVICE_SIGNALS, PROC_REF(on_land_tended))
	RegisterSignal(body, COMSIG_MOB_FOOD_EAT, PROC_REF(on_body_ate))
	RegisterSignal(body, COMSIG_CARBON_SWALLOWED, PROC_REF(on_body_swallowed))
	update_hud()

/datum/spell_slots/proc/detach_body()
	var/mob/living/old_body = body_ref?.resolve()
	body_ref = null
	rest_interrupted = TRUE
	last_refreshed = null
	last_refreshment = null
	if(!old_body)
		return
	UnregisterSignal(old_body, list(COMSIG_SKILL_RANK_CHANGE, COMSIG_LIVING_WOUND_GAINED, COMSIG_LIVING_HEAD_STRUCK, COMSIG_MOB_DEATH, COMSIG_MOB_FOOD_EAT, COMSIG_CARBON_SWALLOWED))
	UnregisterSignal(old_body, LAND_SERVICE_SIGNALS)
	if(ishuman(old_body))
		var/mob/living/carbon/human/human_body = old_body
		human_body.remove_spell_slot_hud()

/// Names of the class skill's ranks, index rank + 1.
/proc/get_caster_rank_name(rank)
	var/static/list/names
	names ||= list("Untrained", "Novice", "Apprentice", "Journeyman", "Expert", "Master", "Legendary")
	return names[clamp(round(rank), SKILL_RANK_NONE, SKILL_RANK_LEGENDARY) + 1]

/proc/get_caster_archetype_label(archetype)
	switch(archetype)
		if(CASTER_FULL)
			return "Full caster"
		if(CASTER_HALF)
			return "Half caster"
		if(CASTER_THIRD)
			return "Third caster"
		if(CASTER_PACT)
			return "Pact caster"
		if(CASTER_NONE)
			return "No spell slots"
	return "Caster"

/// Pact casters rest as often as they like; their slots are few and all come back at once.
/datum/spell_slots/proc/has_unlimited_short_rests()
	return archetype == CASTER_PACT

/// TRUE for the caster classes. A CASTER_NONE datum holds pools and at most a borrowed slot.
/datum/spell_slots/proc/has_slot_ladder()
	return archetype != CASTER_NONE

/// Gives one slot outside the ladder at this level, once. FALSE when it is already held.
/datum/spell_slots/proc/grant_bonus_slot(level = SPELL_SLOT_MIN)
	var/key = num2text(clamp(round(level), SPELL_SLOT_MIN, SPELL_SLOT_MAX))
	if(LAZYACCESS(bonus_slots, key))
		return FALSE
	LAZYSET(bonus_slots, key, 1)
	sync_slots()
	return TRUE

/datum/mind/proc/is_slot_caster()
	return !isnull(spell_slots) && spell_slots.has_slot_ladder()

/// Rank of the class skill on the current body. It sets spell power, never slots or pools.
/datum/spell_slots/proc/get_skill_rank()
	var/mob/living/body = get_body()
	if(!body)
		return 0
	return clamp(round(body.get_skill_level(rank_skill)), SKILL_RANK_NONE, SKILL_RANK_LEGENDARY)

/// The class level behind slots and pools, 0 to 12. Every reader asks here.
/datum/spell_slots/proc/get_class_level()
	return clamp(round(class_level), 0, CLASS_LEVEL_MAX)

/// Slot table level: the class level; half casters halve it rounded up from level two, third casters take a third.
/datum/spell_slots/proc/get_caster_level(level = get_class_level())
	switch(archetype)
		if(CASTER_FULL, CASTER_PACT)
			return level
		if(CASTER_HALF)
			return level >= 2 ? CEILING(level / 2, 1) : 0
		if(CASTER_THIRD)
			return floor(level / 3)
	return 0

/// Level that sizes one feature pool; the class level for every pool while a character has one class.
/datum/spell_slots/proc/get_feature_level(feature_id)
	return get_class_level()

/// Half that level, rounded up: the step behind pool sizes, the prepared count and recovery budgets.
/datum/spell_slots/proc/get_pool_rank(feature_id)
	return CEILING(get_feature_level(feature_id) / 2, 1)

/// The one entry point for a level change: resizes the slot row and pools, pays for slot levels opened.
/datum/spell_slots/proc/set_class_level(new_level)
	new_level = clamp(round(new_level), 0, CLASS_LEVEL_MAX)
	if(new_level == class_level)
		return FALSE
	class_level = new_level
	var/opened_before = highest_slot_opened
	sync_slots()
	refresh_features()
	if(has_slot_ladder() && highest_slot_opened > opened_before)
		mind?.spell_mastery?.pay_opened_slot_levels(highest_slot_opened - opened_before)
	return TRUE

/// Re-registers the pools of the body's feature spells, so their sizes follow the level at once.
/datum/spell_slots/proc/refresh_features()
	var/mob/living/body = get_body()
	if(!body)
		return
	for(var/datum/action/cooldown/spell/spell in body.actions)
		if(spell.feature_id)
			spell.register_feature()

/// Half the casting stat's points above or below ten. own skips temporary bonuses; pool sizes use it.
/datum/spell_slots/proc/get_casting_modifier(own = FALSE)
	var/mob/living/body = get_body()
	if(!casting_stat || !body)
		return 0
	var/value = own ? GET_MOB_ATTRIBUTE_VALUE_RAW(body, casting_stat) : body.get_stat(casting_stat)
	if(isnull(value))
		return 0
	return clamp(floor((value - ATTRIBUTE_DEFAULT) / 2), CASTING_MODIFIER_MIN, CASTING_MODIFIER_MAX)

/// A rank gained in the class skill pays mastery points and moves spell power; slots follow the level.
/datum/spell_slots/proc/on_rank_change(datum/source, skill_type, new_rank, old_rank)
	SIGNAL_HANDLER
	if(skill_type != rank_skill)
		return
	// A lost rank keeps the points it paid.
	if(has_slot_ladder() && new_rank > old_rank)
		mind?.spell_mastery?.pay_rank_points(new_rank, old_rank)
	update_tuition()
	update_hud()

/// Level 1 to 5 maxima for a class level. Pact rows put every slot on one level.
/datum/spell_slots/proc/get_slot_row(level = get_class_level())
	var/list/row = get_ladder_row(level)
	for(var/key in bonus_slots)
		row[text2num(key)] += bonus_slots[key]
	return row

/// The row the class gives, before slots held outside the ladder.
/datum/spell_slots/proc/get_ladder_row(level = get_class_level())
	var/list/row = list(0, 0, 0, 0, 0)
	if(fixed_slots)
		for(var/i in 1 to min(length(fixed_slots), SPELL_SLOT_MAX))
			row[i] = max(round(fixed_slots[i]), 0)
		return row
	level = clamp(round(level), 0, CLASS_LEVEL_MAX)
	if(archetype == CASTER_PACT)
		var/list/pact = GLOB.pact_slot_rows[level + 1]
		if(pact[1] > 0)
			row[pact[2]] = pact[1]
		return row
	if(archetype == CASTER_NONE)
		return row
	var/list/table_row = GLOB.spell_slot_rows[get_caster_level(level) + 1]
	return table_row.Copy()

/// Applies the row for the class level. New slots arrive filled; spent ones stay spent.
/datum/spell_slots/proc/sync_slots()
	var/list/row = get_slot_row()
	for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
		var/key = num2text(level)
		var/old_max = slots_max[key] || 0
		var/new_max = row[level]
		var/current = slots_current[key] || 0
		if(new_max > old_max)
			current += new_max - old_max
		if(new_max > 0)
			highest_slot_opened = max(highest_slot_opened, level)
		slots_max[key] = new_max
		slots_current[key] = clamp(current, 0, new_max)
	update_tuition()
	update_hud()

/// Level every pact slot shares; zero for other archetypes.
/datum/spell_slots/proc/get_pact_level()
	if(archetype != CASTER_PACT)
		return 0
	for(var/level in SPELL_SLOT_MAX to SPELL_SLOT_MIN step -1)
		if(get_max(level) > 0)
			return level
	return 0

/datum/spell_slots/proc/set_fixed_slots(list/maxima, refill = TRUE)
	fixed_slots = maxima?.Copy()
	sync_slots()
	if(refill)
		restore_all_slots()

/datum/spell_slots/proc/get_max(level)
	return slots_max[num2text(round(level))] || 0

/datum/spell_slots/proc/get_current(level)
	return slots_current[num2text(round(level))] || 0

/// The level armed for the next cast, or null. A level with no slot left counts as not armed.
/datum/spell_slots/proc/get_armed_level()
	if(!isnum(armed_level) || get_current(armed_level) <= 0)
		return null
	return clamp(round(armed_level), SPELL_SLOT_MIN, SPELL_SLOT_MAX)

/// Level a rest restores first: the armed one. Without one the lowest levels come back first.
/datum/spell_slots/proc/get_rest_priority()
	return isnum(armed_level) ? clamp(round(armed_level), SPELL_SLOT_MIN, SPELL_SLOT_MAX) : SPELL_SLOT_MINOR

/datum/spell_slots/proc/has_any_slots()
	for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
		if(get_max(level) > 0)
			return TRUE
	return FALSE

/datum/spell_slots/proc/can_spend(level, feedback = TRUE)
	level = round(level)
	if(level < SPELL_SLOT_MIN || level > SPELL_SLOT_MAX)
		return FALSE
	var/mob/living/body = get_body()
	if(get_max(level) <= 0)
		if(feedback && body)
			to_chat(body, span_warning("I have no level [level] spell slots."))
			body.balloon_alert(body, "no level [level] slots!")
		return FALSE
	if(get_current(level) <= 0)
		if(feedback && body)
			to_chat(body, span_warning("My level [level] spell slots are spent."))
			body.balloon_alert(body, "level [level] slots spent!")
		return FALSE
	return TRUE

/datum/spell_slots/proc/spend(level)
	if(!can_spend(level, FALSE))
		return FALSE
	var/key = num2text(round(level))
	slots_current[key] = max(get_current(level) - 1, 0)
	update_hud()
	check_weariness()
	return TRUE

/// Sets a waiting long rest once the spent slot levels reach the weary share of those held.
/datum/spell_slots/proc/check_weariness()
	if(long_rest_ready || world.time < weary_gap_ends)
		return FALSE
	var/held = 0
	var/spent = 0
	for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
		held += level * get_max(level)
		spent += level * (get_max(level) - get_current(level))
	if(!held || spent < held * LONG_REST_WEARY_SHARE)
		return FALSE
	long_rest_ready = TRUE
	update_hud()
	var/mob/living/body = get_body()
	if(body)
		to_chat(body, span_notice("My spent power weighs on me. My next [takes_long_rest_awake(body) ? "rest" : "sleep"] will be a long rest."))
	return TRUE

/// Restores up to amount slots of one level. Returns how many came back.
/datum/spell_slots/proc/restore(level, amount = 1)
	var/key = num2text(round(level))
	var/missing = get_max(level) - get_current(level)
	var/restored = clamp(round(amount), 0, missing)
	if(!restored)
		return 0
	slots_current[key] = get_current(level) + restored
	update_hud()
	return restored

/datum/spell_slots/proc/restore_all_slots()
	for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
		slots_current[num2text(level)] = get_max(level)
	update_hud()

/// Arms a slot level for the next cast only; arming the same level again puts it away.
/datum/spell_slots/proc/arm_level(level)
	level = clamp(round(level), SPELL_SLOT_MIN, SPELL_SLOT_MAX)
	var/mob/living/body = get_body()
	if(armed_level == level)
		armed_level = null
		body?.balloon_alert(body, "level [level] put away")
		update_hud()
		return TRUE
	if(!can_spend(level, TRUE))
		return FALSE
	armed_level = level
	if(body)
		to_chat(body, span_notice("My next spell takes a level [level] slot. After it, each spell takes the lowest slot that fits again."))
		body.balloon_alert(body, "level [level] next")
	update_hud()
	return TRUE

/// The MIN switch. While on, every spell with a Minor form casts it and spends no slot.
/datum/spell_slots/proc/set_minor_mode(enabled)
	minor_mode = !!enabled
	var/mob/living/body = get_body()
	if(body)
		if(minor_mode)
			to_chat(body, span_notice("I hold back: spells with a Minor form cast it and spend no slot. Slot-only spells still take a slot."))
		else
			to_chat(body, span_notice("I stop holding back: each spell takes the lowest slot that fits."))
	update_hud()
	return TRUE

/// Priority level first, then levels 1 to 5. Each restored slot costs its level from the budget.
/datum/spell_slots/proc/get_recovery(priority_level, budget = SHORT_REST_BUDGET)
	var/list/recovery = list()
	if(archetype == CASTER_PACT)
		for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
			var/missing = get_max(level) - get_current(level)
			if(missing > 0)
				recovery[num2text(level)] = missing
		return recovery
	var/list/levels = list(1, 2, 3, 4, 5)
	if(priority_level in levels)
		levels.Remove(priority_level)
		levels.Insert(1, priority_level)
	for(var/level in levels)
		var/missing = get_max(level) - get_current(level)
		var/amount = min(missing, round(budget / level))
		if(amount <= 0)
			continue
		recovery[num2text(level)] = amount
		budget -= amount * level
	return recovery

/datum/spell_slots/proc/apply_recovery(list/recovery)
	var/total = 0
	for(var/key in recovery)
		total += restore(text2num(key), recovery[key])
	return total

/datum/spell_slots/proc/get_short_rest_max()
	if(!isnum(short_rest_max))
		short_rest_max = SHORT_REST_BASE_CHARGES
	return clamp(round(short_rest_max), 0, SHORT_REST_ADVANCED_CHARGES)

/datum/spell_slots/proc/get_short_rest_current()
	if(!isnum(short_rest_current))
		short_rest_current = get_short_rest_max()
	return clamp(round(short_rest_current), 0, get_short_rest_max())

/// Adds one charge and raises the cap; never refills spent charges and cannot be farmed.
/datum/spell_slots/proc/unlock_extra_short_rest()
	if(extra_short_rest_unlocked)
		return FALSE
	extra_short_rest_unlocked = TRUE
	short_rest_max = SHORT_REST_ADVANCED_CHARGES
	short_rest_current = min(get_short_rest_current() + 1, short_rest_max)
	update_hud()
	return TRUE

/// Time until a pact caster may rest for the pact slots again; zero for everyone else.
/datum/spell_slots/proc/pact_rest_ready_in()
	return has_unlimited_short_rests() ? max(next_pact_rest - world.time, 0) : 0

// Class feature charges

/datum/spell_slots/proc/add_feature(id, max_charges, rest_type = REST_LONG)
	var/list/feature = features[id]
	if(!feature)
		features[id] = list(max_charges, max_charges, rest_type)
		update_hud()
		return
	var/delta = max_charges - feature[FEATURE_MAX]
	feature[FEATURE_MAX] = max_charges
	feature[FEATURE_CURRENT] = clamp(feature[FEATURE_CURRENT] + max(delta, 0), 0, max_charges)
	feature[FEATURE_REST] = rest_type
	update_hud()

/datum/spell_slots/proc/has_feature(id)
	return !isnull(features[id])

/datum/spell_slots/proc/get_feature_charges(id)
	var/list/feature = features[id]
	return feature ? feature[FEATURE_CURRENT] : 0

/datum/spell_slots/proc/get_feature_max(id)
	var/list/feature = features[id]
	return feature ? feature[FEATURE_MAX] : 0

/datum/spell_slots/proc/get_feature_rest(id)
	var/list/feature = features[id]
	return feature ? feature[FEATURE_REST] : NONE

/datum/spell_slots/proc/use_feature(id, amount = 1)
	var/list/feature = features[id]
	if(!feature || amount <= 0 || feature[FEATURE_CURRENT] < amount)
		return FALSE
	feature[FEATURE_CURRENT] -= amount
	update_hud()
	return TRUE

/// Returns charges to a pool, capped at its size. Returns how many came back.
/datum/spell_slots/proc/restore_feature(id, amount = 1)
	var/list/feature = features[id]
	if(!feature || amount <= 0)
		return 0
	var/restored = min(round(amount), feature[FEATURE_MAX] - feature[FEATURE_CURRENT])
	if(restored <= 0)
		return 0
	feature[FEATURE_CURRENT] += restored
	update_hud()
	return restored

/datum/spell_slots/proc/refill_features(rest_type)
	for(var/id in features)
		var/list/feature = features[id]
		if(feature[FEATURE_REST] & rest_type)
			feature[FEATURE_CURRENT] = feature[FEATURE_MAX]

/datum/spell_slots/proc/features_need_refill(rest_type)
	for(var/id in features)
		var/list/feature = features[id]
		if((feature[FEATURE_REST] & rest_type) && feature[FEATURE_CURRENT] < feature[FEATURE_MAX])
			return TRUE
	return FALSE

// Metamagic

/// Arms one metamagic for the next cast it fits; null disarms.
/datum/spell_slots/proc/arm_metamagic(id)
	armed_metamagic = id
	update_hud()

/datum/spell_slots/proc/get_armed_metamagic()
	return armed_metamagic

/// Slot levels of a rest of this tier plus allies' bonuses, such as a bard's Song of Rest.
/datum/spell_slots/proc/get_short_rest_budget(mob/living/body, tier = REST_TIER_PLAIN)
	return get_rest_tier_budget(tier) + (body ? body.get_rest_budget_bonus() : 0)

/// TRUE when a rest would bring back something kept outside the slot datum; faith overrides this.
/mob/living/proc/wants_spell_rest()
	return FALSE

/// Extra short-rest budget levels from nearby effects; class files override this.
/mob/living/proc/get_rest_budget_bonus()
	return 0

// Concentration

/datum/spell_slots/proc/get_concentration()
	RETURN_TYPE(/datum/action/cooldown/spell)
	return concentration_ref?.resolve()

/// Starting a second concentration effect ends the first.
/datum/spell_slots/proc/start_concentration(datum/action/cooldown/spell/spell)
	var/datum/action/cooldown/spell/current = get_concentration()
	if(current && current != spell)
		current.break_concentration(CONCENTRATION_REPLACED)
	concentration_ref = WEAKREF(spell)

/// Drops tracking without ending the effect; spells call this when their effect ends on its own.
/datum/spell_slots/proc/clear_concentration(datum/action/cooldown/spell/spell)
	if(spell && get_concentration() != spell)
		return
	concentration_ref = null

/datum/spell_slots/proc/break_concentration(reason)
	var/datum/action/cooldown/spell/current = get_concentration()
	concentration_ref = null
	current?.break_concentration(reason)

/// A wound breaks concentration unless a constitution roll holds it.
/datum/spell_slots/proc/on_wound(datum/source, datum/wound/wound)
	SIGNAL_HANDLER
	var/mob/living/body = get_body()
	if(!body)
		return
	check_charges(body, CHARGE_BREAK_WOUND)
	check_concentration(body, CHARGE_BREAK_WOUND)

/// A psychic spell shook the mind: charges and concentration are tested as a wound tests them.
/datum/spell_slots/proc/on_mind_shaken()
	var/mob/living/body = get_body()
	if(!body)
		return
	check_charges(body, CHARGE_BREAK_MIND_SHAKEN)
	check_concentration(body, CHARGE_BREAK_MIND_SHAKEN)

/// Lightning jolted the body: charges and concentration are tested as a wound tests them.
/datum/spell_slots/proc/on_jolted()
	var/mob/living/body = get_body()
	if(!body)
		return
	check_charges(body, CHARGE_BREAK_JOLT)
	check_concentration(body, CHARGE_BREAK_JOLT)

/// Concentration holds through a wound or a shaken mind only on a constitution roll.
/datum/spell_slots/proc/check_concentration(mob/living/body, cause = CHARGE_BREAK_WOUND)
	var/datum/action/cooldown/spell/current = get_concentration()
	if(!current)
		return
	var/shaken = cause == CHARGE_BREAK_MIND_SHAKEN
	var/result = body.diceroll(body.get_stat(STAT_CONSTITUTION), context = DICE_CONTEXT_MENTAL)
	if(result == DICE_SUCCESS || result == DICE_CRIT_SUCCESS)
		to_chat(body, span_notice("I hold my concentration on [current.name] through the [shaken ? "scream" : "pain"]."))
		return
	if(shaken)
		to_chat(body, span_warning("The scream in my skull breaks my concentration on [current.name]!"))
		break_concentration(CONCENTRATION_SHAKEN)
		return
	to_chat(body, span_warning("The [cause == CHARGE_BREAK_JOLT ? "jolt" : "wound"] breaks my concentration on [current.name]!"))
	break_concentration(CONCENTRATION_WOUNDED)

/// A hard blow to the head tests slot charges as a wound does; concentration is left alone.
/datum/spell_slots/proc/on_head_struck(datum/source, damage, damagetype)
	SIGNAL_HANDLER
	if(damage < SPELL_CHARGE_HEAD_HIT || (damagetype != BRUTE && damagetype != BURN))
		return
	var/mob/living/body = get_body()
	if(body)
		check_charges(body, CHARGE_BREAK_HEAD_BLOW)

/// Each charge that would spend a numbered slot holds only on a constitution roll, at most once a tick.
/datum/spell_slots/proc/check_charges(mob/living/body, cause = CHARGE_BREAK_WOUND)
	if(last_charge_check == world.time)
		return
	for(var/datum/action/cooldown/spell/spell in body.actions)
		if(!spell.charge_risks_slot())
			continue
		last_charge_check = world.time
		var/result = body.diceroll(spell.get_charge_hold_requirement(), context = DICE_CONTEXT_MENTAL)
		if(result == DICE_SUCCESS || result == DICE_CRIT_SUCCESS)
			to_chat(body, span_notice("I hold my casting of [spell.name] through the [cause == CHARGE_BREAK_MIND_SHAKEN ? "scream" : "pain"]."))
			continue
		spell.break_charge(cause)

/datum/spell_slots/proc/on_death(datum/source)
	SIGNAL_HANDLER
	break_concentration(CONCENTRATION_DEATH)

// Rests

/datum/spell_slots/proc/on_body_ate(datum/source)
	SIGNAL_HANDLER
	remember_refreshment("a meal")

/datum/spell_slots/proc/on_body_swallowed(datum/source, list/swallowed, atom/vessel)
	SIGNAL_HANDLER
	var/refreshment = get_swallowed_refreshment(swallowed, vessel)
	if(refreshment)
		remember_refreshment(refreshment)

/datum/spell_slots/proc/remember_refreshment(refreshment)
	last_refreshed = world.time
	last_refreshment = refreshment

/// The last meal or drink in words while it still refreshes a rest begun now, else null.
/datum/spell_slots/proc/get_recent_refreshment()
	if(isnull(last_refreshed) || world.time - last_refreshed > REST_REFRESHMENT_MEMORY)
		return null
	return last_refreshment

/datum/spell_slots/proc/rest_is_valid(mob/living/body)
	if(rest_interrupted || QDELETED(body) || body.health <= 0 || body.stat == DEAD)
		return FALSE
	if(!body.is_settled_for_rest() || body.incapacitated())
		return FALSE
	for(var/datum/action/cooldown/spell/spell in body.actions)
		if(spell.currently_charging)
			return FALSE
	return TRUE

/datum/spell_slots/proc/interrupt_rest(datum/source)
	SIGNAL_HANDLER
	rest_interrupted = TRUE

/datum/spell_slots/proc/rest_damage(datum/source, damage)
	SIGNAL_HANDLER
	if(damage > 0)
		rest_interrupted = TRUE

/datum/spell_slots/proc/rest_health_changed(datum/source)
	SIGNAL_HANDLER
	var/mob/living/body = source
	if(body.health < rest_last_health)
		rest_interrupted = TRUE
	rest_last_health = body.health

/// Getting up ends the rest; moving between a seat and lying down in place does not.
/datum/spell_slots/proc/rest_posture_changed(mob/living/source)
	SIGNAL_HANDLER
	if(!source.is_settled_for_rest())
		rest_interrupted = TRUE

/// A blow at another ends the rest; an item used on oneself, or one that cannot hurt, does not.
/datum/spell_slots/proc/rest_item_attack(mob/living/source, mob/living/target, obj/item/weapon)
	SIGNAL_HANDLER
	if(target == source || (istype(weapon) && (!weapon.force || (weapon.item_flags & NOBLUDGEON))))
		return
	rest_interrupted = TRUE

/// An empty hand laid on another ends the rest unless it means to help.
/datum/spell_slots/proc/rest_unarmed_attack(mob/living/source, atom/target)
	SIGNAL_HANDLER
	if(target == source || !isliving(target) || istype(source.used_intent, INTENT_HELP))
		return
	rest_interrupted = TRUE

/// Kicks and bites aimed at another end the rest, even when they miss.
/datum/spell_slots/proc/rest_special_attack(mob/living/source, atom/target)
	SIGNAL_HANDLER
	if(target == source || !isliving(target))
		return
	if(istype(source.mmb_intent, INTENT_KICK) || istype(source.mmb_intent, INTENT_BITE))
		rest_interrupted = TRUE

/// Throwing something at another ends the rest.
/datum/spell_slots/proc/rest_clicked(mob/living/source, atom/target)
	SIGNAL_HANDLER
	if(source.in_throw_mode && target != source && isliving(target))
		rest_interrupted = TRUE

/// Starts listening for what breaks the rest and for its comforts. end_rest() undoes all of it.
/datum/spell_slots/proc/begin_rest(mob/living/body)
	rest_in_progress = TRUE
	rest_interrupted = FALSE
	rest_last_health = body.health
	RegisterSignal(body, list(COMSIG_MOVABLE_MOVED, COMSIG_MOB_BEFORE_SPELL_CAST, COMSIG_MOB_FIRED_GUN, COMSIG_MOB_KICK, COMSIG_LIVING_RESIST), PROC_REF(interrupt_rest))
	RegisterSignal(body, list(COMSIG_LIVING_SET_RESTING, COMSIG_MOB_UNBUCKLED), PROC_REF(rest_posture_changed))
	RegisterSignal(body, COMSIG_MOB_ITEM_ATTACK, PROC_REF(rest_item_attack))
	RegisterSignal(body, COMSIG_HUMAN_EARLY_UNARMED_ATTACK, PROC_REF(rest_unarmed_attack))
	RegisterSignal(body, COMSIG_MOB_PRE_SPECIAL_MIDDLE, PROC_REF(rest_special_attack))
	RegisterSignal(body, COMSIG_MOB_CLICKON, PROC_REF(rest_clicked))
	RegisterSignal(body, COMSIG_MOB_APPLY_DAMAGE, PROC_REF(rest_damage))
	RegisterSignal(body, COMSIG_LIVING_HEALTH_UPDATE, PROC_REF(rest_health_changed))
	comforts = new(body)
	update_hud()

/datum/spell_slots/proc/end_rest(mob/living/body)
	UnregisterSignal(body, list(
		COMSIG_MOVABLE_MOVED,
		COMSIG_MOB_BEFORE_SPELL_CAST,
		COMSIG_MOB_FIRED_GUN,
		COMSIG_MOB_KICK,
		COMSIG_LIVING_RESIST,
		COMSIG_LIVING_SET_RESTING,
		COMSIG_MOB_UNBUCKLED,
		COMSIG_MOB_ITEM_ATTACK,
		COMSIG_HUMAN_EARLY_UNARMED_ATTACK,
		COMSIG_MOB_PRE_SPECIAL_MIDDLE,
		COMSIG_MOB_CLICKON,
		COMSIG_MOB_APPLY_DAMAGE,
		COMSIG_LIVING_HEALTH_UPDATE,
	))
	QDEL_NULL(comforts)
	rest_in_progress = FALSE
	update_hud()

/// Waits the rest out. A do_after here would refuse those of eating, drinking and bandaging meanwhile.
/datum/spell_slots/proc/wait_out_rest(mob/living/body, duration = SHORT_REST_DURATION)
	var/datum/progressbar/bar = body.client ? new /datum/progressbar(body, duration, body) : null
	var/datum/cogbar/cog = new(body)
	var/started_at = world.time
	var/next_look = started_at + REST_COMFORT_INTERVAL
	. = TRUE
	while(world.time < started_at + duration)
		stoplag(1)
		if(QDELETED(src) || !rest_is_valid(body))
			. = FALSE
			break
		if(!QDELETED(bar))
			bar.update(world.time - started_at)
		if(world.time >= next_look)
			next_look = world.time + REST_COMFORT_INTERVAL
			comforts?.refresh()
	if(!QDELETED(bar))
		bar.end_progress()
	if(!QDELETED(cog))
		cog.remove(.)

/// Runs the short rest. A body that cannot sleep takes a waiting long rest this way.
/datum/spell_slots/proc/use_rest(silent = FALSE)
	var/mob/living/body = get_body()
	if(!body)
		return FALSE
	if(rest_in_progress)
		if(!silent)
			to_chat(body, span_warning("I am already resting."))
		return FALSE
	if(!has_any_slots() && !length(features) && !body.wants_spell_rest())
		return FALSE
	var/priority_level = get_rest_priority()
	// Even a rough rest returns something for any spent slot, so its budget answers for every tier.
	var/list/recovery = get_recovery(priority_level, SHORT_REST_BUDGET_ROUGH)
	var/night_rest = takes_long_rest_awake(body)
	if(night_rest)
		if(!length(recovery) && get_short_rest_current() >= get_short_rest_max() && !features_need_refill(REST_SHORT | REST_LONG) && !body.wants_spell_rest())
			if(!silent)
				to_chat(body, span_notice("I have nothing to recover. My long rest keeps."))
			return FALSE
	else
		var/pact_wait = pact_rest_ready_in()
		if(pact_wait > 0)
			if(!silent)
				to_chat(body, span_warning("I rested for my pact slots too recently. I can do it again in [DisplayTimeText(pact_wait)]."))
			return FALSE
		if(!has_unlimited_short_rests() && get_short_rest_current() <= 0)
			if(!silent)
				to_chat(body, span_warning("I have no short rests left. A long rest brings them back."))
			return FALSE
		if(!length(recovery) && !features_need_refill(REST_SHORT) && !body.wants_spell_rest())
			if(!silent)
				to_chat(body, span_notice("I have nothing a rest would bring back."))
			return FALSE

	if(!body.is_settled_for_rest())
		if(!silent)
			to_chat(body, span_warning("I must sit on something or lie down before I can rest."))
		return FALSE
	rest_interrupted = FALSE
	if(!rest_is_valid(body))
		if(!silent)
			to_chat(body, span_warning("I cannot rest while I am casting, bound, held or this badly hurt."))
		return FALSE

	// Leaving the roof means moving, which breaks the rest, so the length is settled once.
	var/duration = body.get_rest_duration()
	var/rest_time = DisplayTimeText(duration)
	var/rules_text = "I may eat, drink and talk. Moving away, getting up, being hurt, attacking or casting will interrupt it."
	if(night_rest)
		to_chat(body, span_notice("I cannot sleep, so I settle down for [rest_time] to take my long rest. [rules_text]"))
	else if(archetype == CASTER_PACT)
		to_chat(body, span_notice("I settle down for [rest_time], a short rest that refills all my pact slots. [rules_text]"))
	else if(archetype == CASTER_NONE)
		to_chat(body, span_notice("I settle down for [rest_time], a short rest to recover my powers. [rules_text]"))
	else
		to_chat(body, span_notice("I settle down for [rest_time], a short rest. An armed level comes back first, then the lowest. [rules_text]"))
	begin_rest(body)
	var/completed = wait_out_rest(body, duration)
	if(QDELETED(src))
		return FALSE
	completed = completed && rest_is_valid(body)
	var/tier = completed ? comforts.get_tier() : REST_TIER_ROUGH
	var/comfort_text = completed ? comforts.describe_rest() : null
	end_rest(body)
	if(QDELETED(body))
		return FALSE
	if(!completed)
		if(!silent)
			to_chat(body, span_warning("My rest was interrupted. No recovery was spent."))
		return FALSE
	if(night_rest)
		if(!take_long_rest(body))
			return FALSE
		to_chat(body, span_notice("[comfort_text][give_rest_comfort(body, tier)]"))
		return TRUE
	. = finish_short_rest(body, priority_level, tier, comfort_text)
	// A draught drunk during the rest can leave nothing for it to return.
	if(!. && !silent)
		to_chat(body, span_notice("I have nothing left for the rest to bring back. It costs me nothing."))

/// Energy for a good rest, a better mood for a fine one. Returns words for what the body gained.
/datum/spell_slots/proc/give_rest_comfort(mob/living/body, tier)
	. = ""
	if(tier < REST_TIER_GOOD)
		return
	var/energy_before = body.energy
	body.adjust_energy(body.max_energy * REST_ENERGY_SHARE)
	if(body.energy > energy_before)
		. += " Some of my strength returns."
	if(tier >= REST_TIER_FINE && body.add_stress(/datum/stress_event/fine_rest))
		. += " My spirits lift."

/// Spends a charge only when something actually came back. A caller that names no tier gets a plain rest.
/datum/spell_slots/proc/finish_short_rest(mob/living/body, priority_level, tier = REST_TIER_PLAIN, comfort_text)
	if(!has_unlimited_short_rests() && get_short_rest_current() <= 0)
		return FALSE
	if(!length(get_recovery(priority_level, SHORT_REST_BUDGET_ROUGH)) && !features_need_refill(REST_SHORT) && !body.wants_spell_rest())
		return FALSE
	apply_recovery(get_recovery(priority_level, get_short_rest_budget(body, tier)))
	refill_features(REST_SHORT)
	var/pact_wait = get_rest_tier_pact_wait(tier)
	if(has_unlimited_short_rests())
		next_pact_rest = world.time + pact_wait
		// The rest button shows the wait; redraw it when the wait ends.
		addtimer(CALLBACK(src, PROC_REF(update_hud)), pact_wait + 1, TIMER_UNIQUE | TIMER_OVERRIDE)
	else
		short_rest_current--
	update_hud()
	var/rest_text = "My short rest restores spell slots."
	if(archetype == CASTER_PACT)
		rest_text = "My short rest refills my pact slots."
	else if(archetype == CASTER_NONE)
		rest_text = "My short rest restores my powers."
	if(comfort_text)
		rest_text = "[comfort_text] [rest_text]"
	rest_text += give_rest_comfort(body, tier)
	if(has_unlimited_short_rests())
		to_chat(body, span_notice("[rest_text] I can rest for them again in [DisplayTimeText(pact_wait)]."))
	else
		var/rests_left = get_short_rest_current()
		to_chat(body, span_notice("[rest_text] [rests_left] short rest[rests_left == 1 ? " remains" : "s remain"]."))
	SEND_SIGNAL(mind, COMSIG_MIND_SPELL_REST, REST_SHORT)
	SEND_SIGNAL(body, COMSIG_LIVING_SPELL_REST, REST_SHORT)
	return TRUE

/// Nightfall: tonight's long rest waits for the next sleep.
/datum/spell_slots/proc/offer_long_rest()
	if(long_rest_ready)
		return
	long_rest_ready = TRUE
	update_hud()
	var/mob/living/body = get_body()
	if(body)
		to_chat(body, span_notice("Night has fallen. My next [takes_long_rest_awake(body) ? "rest" : "sleep"] will be tonight's long rest."))

/// TRUE when the long rest waits for a body that cannot sleep and has no Reverie.
/datum/spell_slots/proc/takes_long_rest_awake(mob/living/body)
	return long_rest_ready && HAS_TRAIT(body, TRAIT_NOSLEEP) && !HAS_TRAIT(body, TRAIT_REVERIE)

/// A body is fed for the long rest unless it is hungry; one that needs no food always is.
/datum/spell_slots/proc/is_fed_for_rest(mob/living/body)
	return HAS_TRAIT(body, TRAIT_NOHUNGER) || body.nutrition >= NUTRITION_LEVEL_HUNGRY

/// A body is bedded for the long rest on a bed, a bedroll or anything as comfortable.
/datum/spell_slots/proc/is_bedded_for_rest(mob/living/body)
	if(!iscarbon(body))
		return FALSE
	var/mob/living/carbon/sleeper = body
	var/atom/movable/surface = sleeper.get_rest_surface()
	return surface ? surface.sleepy >= LONG_REST_BED_QUALITY : FALSE

/// Share of what a short rest leaves spent that the long rest adds: all, half or nothing.
/datum/spell_slots/proc/get_long_rest_share(mob/living/body)
	var/fed = is_fed_for_rest(body)
	var/bedded = is_bedded_for_rest(body)
	if(fed && bedded)
		return 1
	return (fed || bedded) ? LONG_REST_POOR_SHARE : 0

/// What the long rest would give this body as it is now, in its own words.
/datum/spell_slots/proc/describe_long_rest(mob/living/body)
	var/fed = is_fed_for_rest(body)
	var/bedded = is_bedded_for_rest(body)
	if(fed && bedded)
		return "Fed and in a bed, it brings back everything I have spent."
	if(fed)
		return "Fed but with no bed under me, it gives a short rest's worth and half of what is still spent."
	if(bedded)
		return "In a bed but hungry, it gives a short rest's worth and half of what is still spent."
	return "Hungry and with no bed under me, it gives no more than a short rest."

/// Brings back a share of what is spent, rounded up: slots of every level and the long-rest pools.
/datum/spell_slots/proc/restore_share(share)
	for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
		restore(level, CEILING((get_max(level) - get_current(level)) * share, 1))
	for(var/id in features)
		var/list/feature = features[id]
		if(feature[FEATURE_REST] & REST_LONG)
			restore_feature(id, CEILING((feature[FEATURE_MAX] - feature[FEATURE_CURRENT]) * share, 1))

/// Spends the waiting long rest: a short rest's worth always, and a share of the rest by food and bed.
/datum/spell_slots/proc/take_long_rest(mob/living/body)
	if(!long_rest_ready || !body)
		return FALSE
	long_rest_ready = FALSE
	weary_gap_ends = world.time + LONG_REST_WEARY_GAP
	// A caster still half spent when the gap ends grows weary without another cast.
	addtimer(CALLBACK(src, PROC_REF(check_weariness)), LONG_REST_WEARY_GAP, TIMER_UNIQUE | TIMER_OVERRIDE)
	var/share = get_long_rest_share(body)
	var/rest_text = describe_long_rest(body)
	short_rest_current = get_short_rest_max()
	next_pact_rest = 0
	apply_recovery(get_recovery(get_rest_priority(), SHORT_REST_BUDGET))
	refill_features(REST_SHORT)
	if(share > 0)
		restore_share(share)
	update_hud()
	to_chat(body, span_notice("I take my long rest. [rest_text]"))
	SEND_SIGNAL(mind, COMSIG_MIND_SPELL_REST, REST_LONG, share)
	SEND_SIGNAL(body, COMSIG_LIVING_SPELL_REST, REST_LONG, share)
	return TRUE

/// Instant recovery for potions: one short rest's worth without time or a charge.
/datum/spell_slots/proc/grant_free_short_rest(budget = SHORT_REST_BUDGET)
	var/list/recovery = get_recovery(get_rest_priority(), budget)
	var/restored = apply_recovery(recovery)
	refill_features(REST_SHORT)
	update_hud()
	return restored

/// Caster type, level and class skill, the slot row now and at the next level, rests and pools.
/datum/spell_slots/proc/get_ui_info()
	var/mob/living/body = get_body()
	var/class_level_now = get_class_level()
	var/rank = get_skill_rank()
	var/datum/attribute/skill/skill_path = rank_skill
	var/datum/attribute/stat/stat_path = casting_stat
	var/list/current = list()
	var/list/maximum = list()
	for(var/level in SPELL_SLOT_MIN to SPELL_SLOT_MAX)
		current += get_current(level)
		maximum += get_max(level)
	var/has_next = class_level_now < CLASS_LEVEL_MAX
	var/list/pools = list()
	for(var/id in features)
		pools += list(list(
			"name" = capitalize(replacetext(id, "_", " ")),
			"current" = get_feature_charges(id),
			"max" = get_feature_max(id),
			"rest" = (get_feature_rest(id) & REST_SHORT) ? "short rest" : "long rest",
		))
	var/pact_wait = pact_rest_ready_in()
	return list(
		"archetype" = get_caster_archetype_label(archetype),
		"hasLadder" = has_slot_ladder(),
		"level" = class_level_now,
		"nextLevel" = has_next ? class_level_now + 1 : null,
		"skillName" = initial(skill_path.name),
		"rank" = rank,
		"rankName" = get_caster_rank_name(rank),
		"skillValue" = body ? round(body.get_skill_level(rank_skill) * 10) : rank * 10,
		"castingStat" = stat_path ? initial(stat_path.name) : null,
		"castingStatValue" = (stat_path && body) ? body.get_stat(stat_path) : null,
		"castingModifier" = get_casting_modifier(),
		"castingPoolModifier" = get_casting_modifier(TRUE),
		"current" = current,
		"maximum" = maximum,
		"nextMaximum" = has_next ? get_slot_row(class_level_now + 1) : null,
		"pactLevel" = get_pact_level(),
		"shortRests" = get_short_rest_current(),
		"shortRestsMax" = get_short_rest_max(),
		"unlimitedShortRests" = has_unlimited_short_rests(),
		"longRestReady" = long_rest_ready,
		"pactRestIn" = pact_wait > 0 ? DisplayTimeText(pact_wait) : null,
		"pools" = pools,
	)

/datum/spell_slots/proc/update_hud()
	var/mob/living/body = get_body()
	if(!body)
		return
	if(ishuman(body))
		var/mob/living/carbon/human/human_body = body
		human_body.update_spell_slot_hud()
	for(var/datum/action/cooldown/spell/spell in body.actions)
		var/update_flags = NONE
		if(spell.uses_spell_slots())
			update_flags |= UPDATE_BUTTON_STATUS|UPDATE_BUTTON_BACKGROUND
		if(spell.feature_id)
			update_flags |= UPDATE_BUTTON_NAME|UPDATE_BUTTON_STATUS
		if(update_flags)
			spell.build_all_button_icons(update_flags)
	SEND_SIGNAL(body, COMSIG_LIVING_SPELL_SLOTS_UPDATED)

#undef FEATURE_CURRENT
#undef FEATURE_MAX
#undef FEATURE_REST
