/datum/reagent/eldritch
	name = "Eldritch Essence"
	description = "A strange liquid that defies the laws of physics. \
		It re-energizes and heals those who can see beyond this fragile reality, \
		but is incredibly harmful to the closed-minded. It metabolizes very quickly."
	taste_description = "Ag'hsj'saje'sh"
	color = "#1f8016"
	metabolization_rate = 2.5 * REAGENTS_METABOLISM  //0.5u/second

/datum/reagent/eldritch/on_mob_life(mob/living/carbon/drinker)
	drinker.adjustOrganLoss(ORGAN_SLOT_BRAIN, 3 * REM, 150)
	drinker.adjustToxLoss(2 * REM, FALSE)
	drinker.adjustFireLoss(2 * REM, FALSE)
	drinker.adjustOxyLoss(2 * REM, FALSE)
	..()
	return TRUE

/datum/status_effect/amok
	id = "amok"
	status_type = STATUS_EFFECT_REPLACE
	alert_type = null
	duration = 10 SECONDS
	tick_interval = 1 SECONDS

/datum/status_effect/amok/on_apply(mob/living/afflicted)
	. = ..()
	to_chat(owner, span_boldwarning("You feel filled with a rage that is not your own!"))
	return TRUE

/datum/status_effect/amok/proc/do_amok_click(atom/target)
	if(QDELETED(owner) || !target)
		return
	var/datum/intent/prev_intent = owner.a_intent
	var/prev_combat_mode = owner.cmode
	owner.a_intent = INTENT_HARM
	owner.cmode = TRUE
	addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(restore_status_effect_click_state), owner, prev_intent, prev_combat_mode), 1)
	INVOKE_ASYNC(owner, TYPE_PROC_REF(/mob, ClickOn), target)

/datum/status_effect/amok/tick()
	var/search_radius = 1

	var/list/mob/living/targets = list()
	for(var/mob/living/potential_target in oview(owner, search_radius))
		targets += potential_target

	if(LAZYLEN(targets))
		owner.log_message(" attacked someone due to the amok debuff.", LOG_ATTACK)
		do_amok_click(pick(targets))

/datum/status_effect/cloudstruck
	id = "cloudstruck"
	status_type = STATUS_EFFECT_REPLACE
	alert_type = null
	duration = 3 SECONDS
	on_remove_on_mob_delete = TRUE
	///This overlay is applied to the owner for the duration of the effect.
	var/static/mutable_appearance/mob_overlay

/datum/status_effect/cloudstruck/on_creation(mob/living/new_owner, duration = 10 SECONDS)
	src.duration = duration
	if(!mob_overlay)
		mob_overlay = mutable_appearance('icons/effects/eldritch.dmi', "cloud_swirl", ABOVE_MOB_LAYER)
	return ..()

/datum/status_effect/cloudstruck/on_apply()
	. = ..()
	owner.add_overlay(mob_overlay)
	owner.become_blind(id)
	return TRUE

/datum/status_effect/cloudstruck/on_remove()
	. = ..()
	owner.cure_blind(id)
	owner.cut_overlay(mob_overlay)

/datum/action/cooldown/spell/projectile/eldritch_blast
	name = "Eldritch Blast"
	desc = "Loose a crackling bolt of otherworldly force that strikes the first creature in its path. It costs no spell slot and can be cast again as soon as the next one is charged."
	button_icon_state = "eldritch_blast"
	sound = 'sound/magic/whiteflame.ogg'

	cast_range = 12
	point_cost = 1

	invocation = "Eldritch blast!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1 SECONDS
	charge_drain = 1
	charge_slowdown = 0.7
	cooldown_time = 6 SECONDS
	attack_cooldown = 0
	spell_cost = SPELL_CANTRIP_COST
	spell_flags = SPELL_RITUOS
	projectile_type = /obj/projectile/magic/energy/rogue3/eldritch

	slot_level = 0
	required_form = FORM_DEATH
	required_technique = TECHNIQUE_DESTRUCTION

/datum/action/cooldown/spell/projectile/eldritch_blast/get_examine_effects()
	return list("<b>DAMAGE:</b> [round(initial(projectile_type.damage) * get_cantrip_multiplier(), 0.1)] brute")

/datum/action/cooldown/spell/projectile/eldritch_blast/ready_projectile(obj/projectile/to_fire, atom/target, mob/user, iteration)
	. = ..()
	to_fire.damage *= get_cantrip_multiplier()

/obj/projectile/magic/energy/rogue3/eldritch
	name = "eldritch blast"
	color = "#7ec850"
	damage = 12
	armor_penetration = 0

/datum/action/cooldown/spell/cone/staggered/entropic_plume
	name = "Entropic Plume"
	desc = "A plume of unravelling energy rolls out in a cone. Everyone inside is poisoned and briefly blinded, and rolls intelligence: on a failure they attack whoever is near for 5 seconds. Each slot level above the first strengthens the poison by a quarter."
	button_icon_state = "wither"
	sound = 'sound/magic/whiteflame.ogg'

	point_cost = 1

	invocation = "Come undone before the dark between stars!"
	invocation_type = INVOCATION_SHOUT

	cone_levels = 5
	respect_density = TRUE

	charge_time = 2 SECONDS
	charge_drain = 1
	charge_slowdown = 0.7
	cooldown_time = 30 SECONDS
	spell_cost = SPELL_CANTRIP_COST
	spell_flags = SPELL_RITUOS

	slot_level = 1
	slot_only = TRUE
	slot_label = "Entropic Plume"
	required_form = FORM_DEATH
	required_technique = TECHNIQUE_DESTRUCTION

	/// Rank and slot level of the last cast, captured then because the layers land after it; mindless casters keep 1.
	var/dose_multiplier = 1

/datum/action/cooldown/spell/cone/staggered/entropic_plume/get_examine_effects()
	. = ..()
	. += "<b>DAMAGE:</b> eldritch poison over time (toxin, burn, suffocation), stronger up close"
	. += "<b>BLIND:</b> 1 to [cone_levels] seconds, longer at the far end"
	. += "<b>AMOK:</b> [DisplayTimeText(SPELL_CONTROL_CAP)] of attacking whoever is near, on a failed intelligence roll"

/datum/action/cooldown/spell/cone/staggered/entropic_plume/cast(atom/cast_on)
	dose_multiplier = uses_spell_slots() ? get_rank_multiplier() * get_upcast_multiplier() : 1
	. = ..()
	new /obj/effect/temp_visual/dir_setting/entropic(get_step(cast_on, cast_on.dir), cast_on.dir)


/datum/action/cooldown/spell/cone/staggered/entropic_plume/do_mob_cone_effect(mob/living/victim, atom/caster, level)
	if(victim.can_block_magic(antimagic_flags) || victim == caster)
		return
	// A passed intelligence roll keeps the mind clear; the blindness lands either way.
	if(!target_resists(victim, STAT_INTELLIGENCE, DICE_CONTEXT_MENTAL))
		victim.apply_status_effect(/datum/status_effect/amok, SPELL_CONTROL_CAP)
	victim.apply_status_effect(/datum/status_effect/cloudstruck, level * 1 SECONDS)
	victim.reagents?.add_reagent(/datum/reagent/eldritch, get_essence_dose(level))

/// Essence per cone layer, scaled by the strength of the cast that made the plume.
/datum/action/cooldown/spell/cone/staggered/entropic_plume/proc/get_essence_dose(level)
	return max(1, 6 - level) * dose_multiplier


/obj/effect/temp_visual/dir_setting/entropic
	icon = 'icons/effects/160x160.dmi'
	icon_state = "entropic_plume"
	duration = 3 SECONDS

/obj/effect/temp_visual/dir_setting/entropic/setDir(dir)
	. = ..()
	switch(dir)
		if(NORTH)
			pixel_x = -64
		if(SOUTH)
			pixel_x = -64
			pixel_y = -128
		if(EAST)
			pixel_y = -64
		if(WEST)
			pixel_y = -64
			pixel_x = -128
