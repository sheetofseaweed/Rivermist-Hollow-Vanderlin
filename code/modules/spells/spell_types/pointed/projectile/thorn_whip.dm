/datum/action/cooldown/spell/projectile/thorn_whip
	name = "Thorn Whip"
	desc = "Lash out with a thorned vine up to 7 paces long. It cuts for 6 damage, more as my skill grows, and drags the creature it catches up to 2 paces toward me."
	button_icon_state = "entangle"
	sound = 'sound/combat/sp_whip_start.ogg'

	point_cost = 1
	cast_range = 7
	associated_skill = /datum/attribute/skill/magic/druidic

	invocation = "Thorns, take hold!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1 SECONDS
	cooldown_time = 6 SECONDS
	attack_cooldown = 6 SECONDS
	spell_cost = SPELL_CANTRIP_COST
	projectile_type = /obj/projectile/magic/thorn_whip

	slot_level = 0
	tradition = TRADITION_PRIMAL
	required_form = FORM_LIFE
	required_technique = TECHNIQUE_SUMMONING

/datum/action/cooldown/spell/projectile/thorn_whip/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/projectile/thorn_whip/ready_projectile(obj/projectile/to_fire, atom/target, mob/user, iteration)
	. = ..()
	to_fire.damage *= get_cantrip_multiplier()

/datum/action/cooldown/spell/projectile/thorn_whip/get_examine_effects()
	var/obj/projectile/magic/thorn_whip/lash = projectile_type
	return list(
		"<b>DAMAGE:</b> [round(initial(lash.damage) * get_cantrip_multiplier(), 0.1)] brute, as a cut",
		"<b>PULL:</b> up to [initial(lash.drag_distance)] paces toward me; nothing anchored or buckled is moved",
	)

/obj/projectile/magic/thorn_whip
	name = "thorned vine"
	icon_state = "tentacle_end"
	color = "#5f8f3a"
	nodamage = FALSE
	damage = 6
	damage_type = BRUTE
	woundclass = BCLASS_CUT
	hitsound = 'sound/combat/sp_whip_hit.ogg'
	// Counted in steps of flight, and a diagonal takes more of them than it crosses tiles.
	range = 10
	/// The vine reaches this many tiles from where it was cast.
	var/reach = 7
	/// Most tiles a caught creature is dragged.
	var/drag_distance = 2

/obj/projectile/magic/thorn_whip/Range()
	if(starting && loc && get_dist(starting, src) >= reach)
		on_range()
		return
	return ..()

/obj/projectile/magic/thorn_whip/on_hit(atom/target, blocked = FALSE, pierce_hit)
	. = ..()
	if(!firer || blocked >= 100 || !isliving(target))
		return
	firer.Beam(target, icon_state = "vine", time = 0.5 SECONDS, emissive = FALSE)
	drag_to_firer(target)

/// Throws the victim toward the tile beside the caster, so it can never land on the caster's own.
/obj/projectile/magic/thorn_whip/proc/drag_to_firer(mob/living/victim)
	if(victim.anchored || victim.buckled || victim.z != firer.z || get_dist(firer, victim) <= 1)
		return
	var/turf/destination = get_step(firer, get_dir(firer, victim))
	if(!destination || destination.density)
		return
	victim.safe_throw_at(destination, drag_distance, 3)
