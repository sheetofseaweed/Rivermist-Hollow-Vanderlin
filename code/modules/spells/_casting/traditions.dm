// Spell traditions: arcane, divine, primal and occult. A caster buys spells of its own traditions at the plain price.

/datum/action/cooldown/spell
	/// TRADITION_* define that replaces the traditions read from the form and spell type. Null derives them.
	var/tradition
	/// TRADITION_* define this spell belongs to on top of its own traditions.
	var/extra_tradition

/// Every tradition a spell belongs to: its own, then the extra one.
/proc/get_spell_traditions(datum/action/cooldown/spell/spell_path)
	var/list/found = get_own_traditions(spell_path)
	var/extra = initial(spell_path.extra_tradition)
	if(extra)
		found |= extra
	return found

/// A spell's own traditions: its written tag alone, else a list read from its form and spell type.
/proc/get_own_traditions(datum/action/cooldown/spell/spell_path)
	var/written = initial(spell_path.tradition)
	if(written)
		return list(written)
	var/form = initial(spell_path.required_form)
	if(form == FORM_HOLY)
		return list(TRADITION_DIVINE)
	// Miracles outside the holy form are the druid's.
	if(initial(spell_path.spell_type) == SPELL_MIRACLE)
		return list(TRADITION_PRIMAL)
	if(form == FORM_DEATH)
		return list(TRADITION_OCCULT, TRADITION_ARCANE)
	if(form == FORM_LIFE || form == FORM_EARTH || form == FORM_AIR || form == FORM_WATER)
		return list(TRADITION_ARCANE, TRADITION_PRIMAL)
	return list(TRADITION_ARCANE)

/// The traditions a caster class studies, read from its archetype and the skill behind its slot ladder.
/proc/get_caster_traditions(archetype, rank_skill)
	if(archetype == CASTER_PACT)
		return list(TRADITION_OCCULT, TRADITION_ARCANE)
	if(ispath(rank_skill, /datum/attribute/skill/magic/holy))
		return list(TRADITION_DIVINE)
	if(ispath(rank_skill, /datum/attribute/skill/magic/druidic) || ispath(rank_skill, /datum/attribute/skill/misc/tracking))
		return list(TRADITION_PRIMAL)
	return list(TRADITION_ARCANE)

/// Readable names of a list of traditions, such as "Arcane and Primal"; null for an empty or missing list.
/proc/get_traditions_text(list/traditions)
	if(!length(traditions))
		return null
	var/list/names = list()
	for(var/tradition in traditions)
		names += get_tradition_name(tradition)
	return english_list(names)

/// Display name of a tradition define, or null for none.
/proc/get_tradition_name(tradition)
	switch(tradition)
		if(TRADITION_ARCANE)
			return "Arcane"
		if(TRADITION_DIVINE)
			return "Divine"
		if(TRADITION_PRIMAL)
			return "Primal"
		if(TRADITION_OCCULT)
			return "Occult"
	return null
