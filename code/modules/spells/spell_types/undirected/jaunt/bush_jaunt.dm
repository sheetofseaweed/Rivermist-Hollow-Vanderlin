/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt
	name = "Nature's Concealment"
	desc = "Disguise yourself as a nearby bush. The minor form copies a bush within two tiles and fades after half a minute. Using the miracle again drops the disguise at no cost."
	button_icon_state = "bush_jaunt"
	jaunt_type = /obj/effect/dummy/bush_disguise
	sound = 'sound/magic/fleshtostone.ogg'
	invocation = "Treefather, conceal my form."
	invocation_type = INVOCATION_WHISPER
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy
	cooldown_time = 2 MINUTES
	attack_cooldown = 30 SECONDS
	minor_keeps_cooldown = TRUE
	spell_cost = 20

	required_form = FORM_EARTH
	required_technique = TECHNIQUE_ALTERATION
	slot_level = 1
	minor_cost = SPELL_MINOR_COST_DEFAULT
	has_visual_effects = FALSE

	var/obj/effect/dummy/bush_disguise/active_dummy = null
	/// Set for a Minor disguise: short reach and a timed end.
	var/minor_jaunt = FALSE
	var/static/list/allowed_structures = list(
		/obj/structure/flora/grass/bush,
		/obj/structure/flora/grass/thorn_bush,
		/obj/structure/flora/grass/bush_meagre,
		/obj/structure/innocent_bush,
	)

/// Leaving the bush is free and waits for nothing.
/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt/Trigger(trigger_flags, atom/target)
	if(active_dummy && !QDELETED(active_dummy))
		end_jaunt(owner)
		return TRUE
	return ..()

/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt/cast(mob/living/cast_on)
	if(active_dummy && !QDELETED(active_dummy))
		end_jaunt(cast_on)
		return TRUE

	minor_jaunt = is_minor_cast()
	new /obj/effect/temp_visual/bush_transform(get_turf(cast_on))
	cast_on.Immobilize(1 SECONDS)
	. = ..()
	addtimer(CALLBACK(src, PROC_REF(do_jaunt), cast_on), 1 SECONDS)
	return TRUE

/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt/proc/do_jaunt(mob/living/cast_on)
	ADD_TRAIT(cast_on, TRAIT_NO_TRANSFORM, "[REF(src)]")
	var/obj/effect/dummy/bush_disguise/holder = enter_jaunt(cast_on)
	REMOVE_TRAIT(cast_on, TRAIT_NO_TRANSFORM, "[REF(src)]")
	if(!holder)
		CRASH("[type] failed to create a bush disguise holder via enter_jaunt.")
	start_jaunt(cast_on, holder)

/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt/enter_jaunt(mob/living/jaunter, turf/loc_override)
	var/obj/effect/dummy/bush_disguise/holder = ..()
	if(holder && jaunter)
		// so they can like.. talk...
		jaunter.remove_traits(list(TRAIT_RUNECHAT_HIDDEN, TRAIT_MAGICALLY_PHASED), REF(src))
	return holder

/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt/proc/start_jaunt(mob/living/cast_on, obj/effect/dummy/bush_disguise/holder)
	if(QDELETED(cast_on) || QDELETED(holder) || QDELETED(src))
		return
	var/obj/structure/nearest
	var/turf/origin = get_turf(cast_on)
	var/range = minor_jaunt ? 2 : 10
	for(var/turf/T in view(range, origin))
		for(var/obj/O in T)
			if(is_type_in_list(O, allowed_structures))
				nearest = O
				break
		if(nearest)
			break

	var/obj/temp = new /obj()
	if(nearest)
		temp.appearance = nearest.appearance
		temp.name = nearest.name
	else
		var/path = pick(allowed_structures)
		var/obj/O = new path(origin)
		temp.appearance = O.appearance
		temp.name = O.name
		qdel(O)

	holder.activate(cast_on, temp.appearance, src, temp.name)
	cast_on.forceMove(holder)
	cast_on.cancel_camera()
	to_chat(cast_on, span_notice("I blend into my surroundings..."))
	active_dummy = holder
	if(minor_jaunt)
		addtimer(CALLBACK(src, PROC_REF(end_jaunt), cast_on), 30 SECONDS)

/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt/proc/end_jaunt(mob/living/cast_on)
	if(!active_dummy || QDELETED(active_dummy))
		active_dummy = null
		return

	if(!active_dummy.destroying)
		active_dummy.destroying = TRUE
		active_dummy.deactivate(cast_on)

		var/turf/T = get_turf(active_dummy)
		if(T)
			cast_on.forceMove(T)
			cast_on.reset_perspective(null)

		qdel(active_dummy)
		active_dummy = null

		to_chat(cast_on, span_notice("My disguise fades away."))
		new /obj/effect/temp_visual/emp/bush(get_turf(cast_on))
		playsound(cast_on, 'sound/misc/woodhit.ogg', 80, TRUE)

/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt/on_jaunt_exited(obj/effect/dummy/phased_mob/jaunt, mob/living/unjaunter)
	..()
	end_jaunt(unjaunter)

/datum/action/cooldown/spell/undirected/jaunt/bush_jaunt/Remove(mob/living/remove_from)
	end_jaunt(remove_from)
	return ..()

/obj/effect/temp_visual/bush_transform
	name = "Transformation Bush"
	icon_state = "bush_transform"
	layer = ABOVE_ALL_MOB_LAYER
	plane = ABOVE_LIGHTING_PLANE
	anchored = TRUE
	duration = 1.6 SECONDS

/obj/effect/temp_visual/emp/bush
	name = "bush destroyed"
	icon_state = "bush_destroyed"
	duration = 8

