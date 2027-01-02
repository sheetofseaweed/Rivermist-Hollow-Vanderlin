/datum/action/cooldown/spell/aoe/repulse
	name = "Repulse"
	desc = "Throw everything within 2 tiles of you away. Each creature rolls constitution: on a failure it is paralysed for 2 seconds, or 3 seconds if it shares your tile; a higher slot adds nothing to that."
	button_icon_state = "repulse"

	point_cost = 3

	school = SCHOOL_EVOCATION
	invocation = "GITTAH WEIGH"
	invocation_type = INVOCATION_SHOUT
	aoe_radius = 2

	cooldown_time = 25 SECONDS
	cooldown_reduction_per_rank = 6.25 SECONDS
	spell_flags = SPELL_RITUOS
	spell_cost = 50
	charge_time = 3 SECONDS
	charge_drain = 1
	charge_slowdown = 0.7

	slot_level = 2
	slot_only = TRUE
	slot_label = "Repulse"
	required_form = FORM_AIR
	required_technique = TECHNIQUE_CREATION
	required_level = MASTERY_RANK_ADEPT

	/// The minimum throw range of the replusion
	var/min_throw = 3
	/// The max throw range of the repulsion.
	var/max_throw = 3
	/// A visual effect to be spawned on people who are thrown away.
	var/obj/effect/sparkle_path = /obj/effect/temp_visual/kinetic_blast
	/// The moveforce of the throw done by the repulsion.
	var/repulse_force = MOVE_FORCE_EXTREMELY_STRONG
	/// Paralysis on a failed constitution roll for a victim thrown back.
	var/throw_paralyze = 2 SECONDS
	/// Paralysis on a failed constitution roll for a victim on the caster's own tile.
	var/center_paralyze = 3 SECONDS

/datum/action/cooldown/spell/aoe/repulse/is_valid_target(atom/cast_on)
	return ismovable(cast_on)

/datum/action/cooldown/spell/aoe/repulse/PreActivate(atom/target)
	return ..(owner)

/datum/action/cooldown/spell/aoe/repulse/cast_on_thing_in_aoe(atom/movable/victim, atom/caster)
	if(victim.anchored || victim.move_resist == INFINITY || (repulse_force < (victim.move_resist * MOVE_FORCE_THROW_RATIO)))
		return

	if(ismob(victim))
		var/mob/victim_mob = victim
		if(victim_mob.can_block_magic(antimagic_flags))
			return

	if(sparkle_path)
		// Created sparkles will disappear on their own
		new sparkle_path(get_turf(victim), get_dir(caster, victim))

	// Upcasting adds a quarter of the damage per level; the paralysis is fixed and needs a failed roll.
	if(get_dist(victim, caster) == 0)
		if(isliving(victim))
			var/mob/living/victim_living = victim
			victim_living.adjustBruteLoss(5 * get_upcast_multiplier(), damage_type = BCLASS_BLUNT)
			if(target_resists(victim_living, STAT_CONSTITUTION, DICE_CONTEXT_PHYSICAL))
				to_chat(victim, span_warning("I am slammed down by [caster], but I keep my feet!"))
			else
				victim_living.Paralyze(center_paralyze)
				to_chat(victim, span_userdanger("I am slammed into the floor by [caster]!"))
		return

	if(isliving(victim))
		var/mob/living/victim_living = victim
		if(target_resists(victim_living, STAT_CONSTITUTION, DICE_CONTEXT_PHYSICAL))
			to_chat(victim, span_warning("I am thrown back by [caster], but I stay on my feet!"))
		else
			victim_living.Paralyze(throw_paralyze)
			to_chat(victim, span_userdanger("I am thrown back by [caster]!"))

	throw_victim(victim, caster)

/datum/action/cooldown/spell/aoe/repulse/proc/throw_victim(atom/movable/victim, atom/caster)
	var/turf/throwtarget = get_edge_target_turf(caster, get_dir(caster, get_step_away(victim, caster)))
	var/dist_from_caster = get_dist(victim, caster)
	// So stuff gets tossed around at the same time.
	victim.safe_throw_at(
		target = throwtarget,
		range = clamp((max_throw - (clamp(dist_from_caster - 2, 0, dist_from_caster))), min_throw, max_throw),
		speed = 1,
		thrower = caster,
		force = repulse_force
	)

/datum/action/cooldown/spell/aoe/repulse/dragon
	name = "Tail Sweep"
	desc = "Throw back attackers with a sweep of your tail."
	spell_cost = 25
	button_icon_state = "tailsweep"

	point_cost = 0

	sound = 'sound/misc/tail_swing.ogg'
	spell_flags = NONE
	invocation = null
	invocation_type = INVOCATION_NONE

	cooldown_time = 30 SECONDS
	cooldown_reduction_per_rank = 0

	sparkle_path = /obj/effect/temp_visual/dir_setting/tailsweep
	learnable = FALSE
	slot_level = null

/datum/action/cooldown/spell/aoe/repulse/dragon/cast(atom/target)
	. = ..()
	playsound(owner, 'sound/combat/hits/punch/punch_hard (3).ogg', 80, TRUE, TRUE)
	owner.spin(6, 1)
