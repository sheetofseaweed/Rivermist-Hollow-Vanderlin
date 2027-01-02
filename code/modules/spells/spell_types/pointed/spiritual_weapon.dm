/datum/action/cooldown/spell/spiritual_weapon
	name = "Spiritual Weapon"
	desc = "Call a spectral mace beside a creature within 7 paces. For 30 seconds it strikes every 3 seconds for 12 blunt damage, which armour can stop, but only while I am awake, in sight and within 10 paces. While it lasts I can send it to another creature at no cost. Each slot level above the second adds a quarter to its blows."
	button_icon_state = "enchant_weapon"
	sound = 'sound/magic/crystal.ogg'
	charge_sound = 'sound/magic/holycharging.ogg'
	self_cast_possible = FALSE

	cast_range = 7
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Strike in my stead!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1.5 SECONDS
	cooldown_time = 45 SECONDS
	attack_cooldown = 10 SECONDS
	spell_cost = 40

	required_form = FORM_HOLY
	required_technique = TECHNIQUE_DESTRUCTION
	slot_level = 2
	slot_only = TRUE
	required_level = MASTERY_RANK_ADEPT
	slot_label = "Spiritual Weapon"

	/// Brute of one blow, before the rank and slot multipliers.
	var/strike_damage = 12
	/// The weapon this caster has in the field.
	var/datum/weakref/weapon_ref
	/// TRUE during a cast that only sends the weapon to another creature.
	var/tmp/moving_weapon = FALSE

/datum/action/cooldown/spell/spiritual_weapon/Destroy()
	weapon_ref = null
	return ..()

/datum/action/cooldown/spell/spiritual_weapon/get_examine_effects()
	. = ..()
	var/datum/status_effect/spiritual_weapon/weapon_type = /datum/status_effect/spiritual_weapon
	. += "<b>DAMAGE:</b> [round(strike_damage * get_rank_multiplier() * get_upcast_multiplier(), 0.1)] blunt every [DisplayTimeText(initial(weapon_type.tick_interval))], stopped by armour"
	. += "<b>LENGTH:</b> [DisplayTimeText(initial(weapon_type.duration))]; the cooldown starts when the weapon is gone"

/datum/action/cooldown/spell/spiritual_weapon/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/spiritual_weapon/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	return isliving(cast_on)

/// The weapon still in the field, or null.
/datum/action/cooldown/spell/spiritual_weapon/proc/get_weapon()
	RETURN_TYPE(/datum/status_effect/spiritual_weapon)
	return weapon_ref?.resolve()

/// Sending the weapon elsewhere asks for no slot.
/datum/action/cooldown/spell/spiritual_weapon/slot_can_cast(feedback = TRUE)
	if(get_weapon())
		return TRUE
	return ..()

/datum/action/cooldown/spell/spiritual_weapon/is_charge_free()
	return get_weapon() || ..()

/// A countered move is lost at no cost; the weapon strikes on where it is.
/datum/action/cooldown/spell/spiritual_weapon/spend_when_countered()
	if(get_weapon())
		clear_slot_cast()
		return
	return ..()

/datum/action/cooldown/spell/spiritual_weapon/before_cast(atom/cast_on)
	var/datum/status_effect/spiritual_weapon/weapon = get_weapon()
	// Marked before the parent runs, so its checks treat the move as already paid.
	if(weapon && !free_cast)
		moving_weapon = TRUE
		free_cast = TRUE
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	var/mob/living/foe = cast_on
	if(foe.stat == DEAD)
		owner.balloon_alert(owner, "already dead!")
		return . | SPELL_CANCEL_CAST
	if(weapon?.owner == foe)
		owner.balloon_alert(owner, "it already strikes them!")
		return . | SPELL_CANCEL_CAST
	if(!can_see(owner, foe, get_cast_range()))
		owner.balloon_alert(owner, "out of sight!")
		return . | SPELL_CANCEL_CAST
	// The cooldown starts when the weapon is gone.
	return . | SPELL_NO_IMMEDIATE_COOLDOWN

/datum/action/cooldown/spell/spiritual_weapon/clear_slot_cast()
	if(moving_weapon)
		moving_weapon = FALSE
		free_cast = FALSE
	return ..()

/datum/action/cooldown/spell/spiritual_weapon/cast(mob/living/cast_on)
	. = ..()
	var/damage = strike_damage * get_rank_multiplier() * get_upcast_multiplier()
	var/length = null
	var/datum/status_effect/spiritual_weapon/old_weapon = get_weapon()
	// Forgotten first, so the old weapon's end does not start the cooldown.
	weapon_ref = null
	if(old_weapon)
		damage = old_weapon.damage
		length = max(old_weapon.time_left(), 1)
		qdel(old_weapon)
	var/datum/status_effect/spiritual_weapon/weapon = cast_on.apply_status_effect(/datum/status_effect/spiritual_weapon, length, owner, src, damage)
	if(QDELETED(weapon))
		StartCooldown()
		return
	weapon_ref = WEAKREF(weapon)

/// The weapon is gone from the field; one that was only moved is no longer ours to track.
/datum/action/cooldown/spell/spiritual_weapon/proc/on_weapon_ended(datum/status_effect/spiritual_weapon/weapon)
	if(!weapon_ref || weapon.weak_reference != weapon_ref)
		return
	weapon_ref = null
	if(QDELETED(src) || QDELETED(owner))
		return
	to_chat(owner, span_warning("My spectral weapon fades away."))
	StartCooldown()

/datum/status_effect/spiritual_weapon
	id = "spiritual_weapon"
	// Several casters can each set a weapon on the same creature.
	status_type = STATUS_EFFECT_MULTIPLE
	alert_type = /atom/movable/screen/alert/status_effect/debuff/spiritual_weapon
	duration = 30 SECONDS
	tick_interval = 3 SECONDS
	/// Brute of one blow before armour.
	var/damage = 12
	/// Tiles from which the caster can still guide the weapon.
	var/guide_range = 10
	var/datum/weakref/caster_ref
	var/datum/weakref/spell_ref
	/// The spectral mace shown beside the creature.
	var/obj/effect/spiritual_weapon/mace

/datum/status_effect/spiritual_weapon/on_creation(mob/living/new_owner, duration_override, mob/living/caster, datum/action/cooldown/spell/spiritual_weapon/spell, new_damage)
	caster_ref = WEAKREF(caster)
	spell_ref = WEAKREF(spell)
	if(new_damage)
		damage = new_damage
	return ..()

/datum/status_effect/spiritual_weapon/on_apply()
	. = ..()
	var/mob/living/caster = caster_ref?.resolve()
	if(!caster)
		return FALSE
	RegisterSignal(owner, COMSIG_LIVING_DEATH, PROC_REF(on_death))
	RegisterSignal(caster, COMSIG_LIVING_DEATH, PROC_REF(on_death))
	mace = new
	owner.vis_contents += mace
	owner.visible_message(span_warning("A spectral mace takes shape beside [owner]!"), span_userdanger("A spectral mace takes shape beside me!"))

/datum/status_effect/spiritual_weapon/on_remove()
	. = ..()
	UnregisterSignal(owner, COMSIG_LIVING_DEATH)
	var/mob/living/caster = caster_ref?.resolve()
	if(caster)
		UnregisterSignal(caster, COMSIG_LIVING_DEATH)
	if(mace)
		owner.vis_contents -= mace
		QDEL_NULL(mace)
		to_chat(owner, span_notice("The spectral mace beside me is gone."))
	var/datum/action/cooldown/spell/spiritual_weapon/spell = spell_ref?.resolve()
	spell?.on_weapon_ended(src)

/datum/status_effect/spiritual_weapon/Destroy()
	. = ..()
	caster_ref = null
	spell_ref = null

/datum/status_effect/spiritual_weapon/proc/on_death(datum/source)
	SIGNAL_HANDLER
	qdel(src)

/datum/status_effect/spiritual_weapon/tick()
	var/mob/living/caster = caster_ref?.resolve()
	// A foe already beaten down is left alone.
	if(!caster || owner.has_status_effect(/datum/status_effect/defeat_knockout))
		qdel(src)
		return
	if(can_strike(caster))
		strike(caster)

/// The caster must be awake, near and in sight, and must not be holding back from a party member.
/datum/status_effect/spiritual_weapon/proc/can_strike(mob/living/caster)
	if(caster.stat != CONSCIOUS || caster.spares_ally(owner))
		return FALSE
	var/turf/caster_turf = get_turf(caster)
	var/turf/foe_turf = get_turf(owner)
	if(!caster_turf || !foe_turf || caster_turf.z != foe_turf.z)
		return FALSE
	return can_see(caster_turf, foe_turf, guide_range)

/datum/status_effect/spiritual_weapon/proc/strike(mob/living/caster)
	// The blow can kill the creature, and that ends this effect.
	var/mob/living/foe = owner
	animate(mace, pixel_x = 4, time = 1)
	animate(pixel_x = initial(mace.pixel_x), time = 3)
	playsound(foe, pick('sound/combat/hits/blunt/genblunt (1).ogg', 'sound/combat/hits/blunt/genblunt (2).ogg', 'sound/combat/hits/blunt/genblunt (3).ogg'), 60, TRUE)
	foe.visible_message(span_danger("The spectral mace strikes [foe]!"), span_userdanger("The spectral mace strikes me!"), vision_distance = COMBAT_MESSAGE_RANGE)
	var/blocked = foe.run_armor_check(BODY_ZONE_CHEST, "blunt", damage = damage, blade_dulling = BCLASS_BLUNT)
	foe.set_damage_attack_context(caster)
	foe.apply_damage(damage, BRUTE, BODY_ZONE_CHEST, blocked, damage_type = BCLASS_BLUNT, can_crit = FALSE)
	foe.clear_damage_attack_context()

/obj/effect/spiritual_weapon
	name = "spectral mace"
	icon = 'icons/roguetown/weapons/32/clubs.dmi'
	icon_state = "churchmace"
	color = "#ffe9a8"
	alpha = 170
	layer = ABOVE_ALL_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM | KEEP_APART
	pixel_x = 16
	pixel_y = 6

/atom/movable/screen/alert/status_effect/debuff/spiritual_weapon
	name = "Spiritual Weapon"
	desc = "A spectral mace hangs beside me and strikes while its caster can see me."
	icon_state = "debuff"
