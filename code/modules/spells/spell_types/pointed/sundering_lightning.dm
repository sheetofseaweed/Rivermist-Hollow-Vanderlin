/datum/action/cooldown/spell/sundering_lightning
	name = "Sundering Lightning"
	desc = "Summons forth dangerous rapid lightning strikes. Each one struck rolls constitution: on a failure they are paralysed for 3 seconds."
	button_icon_state = "sundering"
	sound = 'sound/weather/rain/thunder_1.ogg'

	point_cost = 8
	cast_range = 4

	invocation = "Lightning strikes more than twice!"
	invocation_type = INVOCATION_SHOUT

	spell_flags = SPELL_RITUOS
	charge_time = 3.5 SECONDS
	charge_drain = 1
	charge_slowdown = 1.3
	cooldown_time = 1.5 MINUTES
	spell_cost = 60

	slot_level = 4
	slot_only = TRUE
	slot_label = "Sundering Lightning"
	required_form = FORM_LIGHTNING
	required_technique = TECHNIQUE_DESTRUCTION
	required_level = MASTERY_RANK_MASTER
	prerequisite_spells = list(/datum/action/cooldown/spell/projectile/lightning)

	/// Shock damage of each strike at the spell's own level.
	var/strike_damage = 50

/datum/action/cooldown/spell/sundering_lightning/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/sundering_lightning/cast(atom/cast_on)
	. = ..()
	// The strikes fall after the cast ends, so the upcast damage and save penalty are read now.
	addtimer(CALLBACK(src, PROC_REF(create_lightning), get_turf(cast_on), get_strike_damage(), get_spell_save_penalty()), 3 SECONDS)

/// Strike damage for the cast in progress; each upcast level adds a quarter.
/datum/action/cooldown/spell/sundering_lightning/proc/get_strike_damage()
	return strike_damage * get_upcast_multiplier()

/datum/action/cooldown/spell/sundering_lightning/proc/create_lightning(turf/victim, shock_damage = 50, save_penalty = 0)
	var/last_dist = 0
	for(var/turf/T as anything in spiral_range_turfs(4, victim))
		if(T.density)
			continue
		var/dist = get_dist(victim, T)
		if(dist > last_dist)
			last_dist = dist
			sleep(2 + min(4 - last_dist, 12) * 0.5)
		new /obj/effect/temp_visual/target/lightning/party_guarded(T, null, owner, shock_damage, save_penalty)

/// A strike that spares the caster's party and carries its cast's shock damage.
/obj/effect/temp_visual/target/lightning/party_guarded
	var/datum/weakref/caster_ref
	/// Shock damage dealt to everyone on the turf when the strike lands.
	var/shock_damage = 50
	/// Subtracted from the constitution roll against the shock's paralysis; set at cast time.
	var/save_penalty = 0

/obj/effect/temp_visual/target/lightning/party_guarded/Initialize(mapload, list/hit_atoms, mob/caster, shock_damage = 50, save_penalty = 0)
	caster_ref = WEAKREF(caster)
	src.shock_damage = shock_damage
	src.save_penalty = save_penalty
	return ..()

/obj/effect/temp_visual/target/lightning/party_guarded/Destroy()
	caster_ref = null
	return ..()

/obj/effect/temp_visual/target/lightning/party_guarded/fall(list/hit_atoms)
	var/turf/strike_turf = get_turf(src)
	var/datum/weakref/strike_caster = caster_ref
	var/strike_shock = shock_damage
	var/strike_penalty = save_penalty
	sleep(duration)
	playsound(strike_turf, 'sound/magic/lightning.ogg', 80, TRUE)
	new /obj/effect/temp_visual/lightning(strike_turf)
	var/mob/caster = strike_caster?.resolve()
	for(var/mob/living/victim in strike_turf)
		if(caster?.spares_ally(victim))
			continue
		victim.take_spell_shock(strike_shock, null, strike_penalty)
