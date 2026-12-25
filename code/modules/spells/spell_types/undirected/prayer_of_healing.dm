/datum/action/cooldown/spell/prayer_of_healing
	name = "Prayer of Healing"
	desc = "Pray over myself and every member of my party within 3 paces. The prayer mends the worst hurt limb of each for 60% of what a Lesser Miracle from the same slot heals, and my patron's favoured conditions add to it. It passes the undead by."
	button_icon_state = "healer"
	sound = 'sound/magic/heal.ogg'
	charge_sound = 'sound/magic/holycharging.ogg'
	click_to_activate = FALSE

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Hear me, and make us whole!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 3 SECONDS
	cooldown_time = 30 SECONDS
	attack_cooldown = 10 SECONDS
	spell_cost = 40

	required_form = FORM_HOLY
	required_technique = TECHNIQUE_RESTORATION
	slot_level = 2
	slot_only = TRUE
	required_level = MASTERY_RANK_ADEPT
	slot_label = "Prayer of Healing"

	/// Share of a Lesser Miracle's healing that reaches each creature.
	var/healing_share = 0.6
	/// Tiles around the caster in which party members are healed.
	var/prayer_radius = 3
	/// The miracle that mends each creature by Lesser Miracle's own rules.
	var/datum/action/cooldown/spell/healing/shared_mending/mending

/datum/action/cooldown/spell/prayer_of_healing/Destroy()
	QDEL_NULL(mending)
	return ..()

/// Slot levels above the first, which is where Lesser Miracle's healing starts.
/datum/action/cooldown/spell/prayer_of_healing/proc/get_miracle_steps()
	return (get_effect_level() || slot_level) - 1

/datum/action/cooldown/spell/prayer_of_healing/proc/get_healing_amount()
	var/datum/action/cooldown/spell/healing/miracle_type = /datum/action/cooldown/spell/healing
	return healing_share * initial(miracle_type.base_healing) * (1 + 0.5 * get_miracle_steps()) * get_casting_stat_multiplier()

/datum/action/cooldown/spell/prayer_of_healing/get_examine_effects()
	. = ..()
	. += "<b>HEALING:</b> [round(get_healing_amount(), 0.1)] each, more under my patron's favoured conditions"
	. += "<b>REACH:</b> me and my party within [prayer_radius] paces"

/// The caster and every party member the prayer reaches.
/datum/action/cooldown/spell/prayer_of_healing/proc/get_creatures_to_mend()
	var/list/found = list()
	for(var/mob/living/nearby in range(prayer_radius, owner))
		// The undead would burn, so the prayer passes them by.
		if(nearby.shuns_miracles() || (nearby.mob_biotypes & MOB_UNDEAD))
			continue
		if(nearby == owner || owner.shares_party_with(nearby))
			found += nearby
	return found

/datum/action/cooldown/spell/prayer_of_healing/cast(mob/living/cast_on)
	. = ..()
	if(!mending)
		mending = new
	var/steps = get_miracle_steps()
	mending.base_healing = get_healing_amount()
	mending.wound_modifier = min(initial(mending.wound_modifier) * (1 + 0.5 * steps), 1)
	mending.blood_restoration = healing_share * (BLOOD_VOLUME_SURVIVE / 2) * max(steps - 1, 0)
	mending.owner = owner
	// The miracle mends the limb its caster aims at, so each creature's worst one is aimed at in turn.
	var/aimed_zone = owner.zone_selected
	for(var/mob/living/creature as anything in get_creatures_to_mend())
		owner.zone_selected = get_worst_zone(creature) || aimed_zone
		mending.cast(creature)
	owner.zone_selected = aimed_zone
	mending.owner = null

/// Zone of the limb that is hurt the most, or null for a creature with no hurt limb.
/datum/action/cooldown/spell/prayer_of_healing/proc/get_worst_zone(mob/living/creature)
	if(!iscarbon(creature))
		return null
	var/mob/living/carbon/patient = creature
	var/worst_damage = 0
	for(var/obj/item/bodypart/limb as anything in patient.bodyparts)
		if(limb.get_damage() > worst_damage)
			worst_damage = limb.get_damage()
			. = limb.body_zone

/// Lesser Miracle's effect alone, cast by the prayer on each creature in turn.
/datum/action/cooldown/spell/healing/shared_mending
	name = "Shared Mending"
	sound = null
	has_visual_effects = FALSE
	slot_level = null
	learnable = FALSE
