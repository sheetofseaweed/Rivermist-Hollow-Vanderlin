/datum/action/cooldown/spell/undirected/shapeshift/horse
	name = "Horse Form"
	desc = "Transform into a horse. An ally can ride on your back, but you choose where to go. Resist to throw a rider off. Damage is not inherited between forms."

	charge_required = FALSE
	cooldown_time = 50 SECONDS

	possible_shapes = list(/mob/living/simple_animal/hostile/retaliate/saiga/horse/wild_shape)
	die_with_shapeshifted_form = FALSE
	convert_damage = FALSE

	/// Coat rolled on the first shift, so a druid always becomes the same horse.
	var/coat

/datum/action/cooldown/spell/undirected/shapeshift/horse/do_shapeshift(mob/living/caster)
	. = ..()
	if(!.)
		return
	var/mob/living/simple_animal/hostile/retaliate/saiga/horse/wild_shape/new_shape = .
	if(!coat)
		coat = pick("horsewhite", "horseblack", "horsebrown")
	new_shape.set_coat(coat)
	new_shape.adjust_stat_modifier("[REF(src)]", STATKEY_SPD, 15 - GET_MOB_ATTRIBUTE_VALUE(new_shape, STAT_SPEED))

/// A druid's horse body: rideable from the start, never bred, steered by the druid.
/mob/living/simple_animal/hostile/retaliate/saiga/horse/wild_shape
	can_breed = FALSE
	riding_component_type = /datum/component/riding/creature/saiga/wild_shape

/mob/living/simple_animal/hostile/retaliate/saiga/horse/wild_shape/Initialize()
	. = ..()
	// Set by hand rather than through tamed(): no taming emote, friendship or pet commands.
	tame = TRUE
	AddElement(/datum/element/ridable, riding_component_type)

/mob/living/simple_animal/hostile/retaliate/saiga/horse/wild_shape/proc/set_coat(new_coat)
	icon_state = new_coat
	icon_living = new_coat
	icon_dead = "[new_coat]_dead"
	update_appearance(UPDATE_ICON)

/// The rider is a passenger: the mount keeps its own movement and throws the rider off when it resists.
/datum/component/riding/creature/saiga/wild_shape
	can_be_driven = FALSE

/datum/component/riding/creature/saiga/wild_shape/RegisterWithParent()
	. = ..()
	RegisterSignal(parent, COMSIG_LIVING_RESIST, PROC_REF(on_mount_resist))

/datum/component/riding/creature/saiga/wild_shape/UnregisterFromParent()
	UnregisterSignal(parent, COMSIG_LIVING_RESIST)
	return ..()

/datum/component/riding/creature/saiga/wild_shape/proc/on_mount_resist(mob/living/source)
	SIGNAL_HANDLER
	var/mob/living/mount = parent
	for(var/mob/living/rider as anything in mount.buckled_mobs?.Copy())
		// Combat mode throws the rider clear; otherwise they slide off.
		if(mount.cmode)
			INVOKE_ASYNC(src, PROC_REF(force_dismount), rider, 4)
			continue
		mount.visible_message(span_notice("[mount] shrugs [rider] off [mount.p_their()] back."), span_notice("I shrug [rider] off my back."))
		mount.unbuckle_mob(rider, force = TRUE)
