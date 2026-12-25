/datum/action/cooldown/spell/undirected/shapeshift/crow
	name = "Crow Form"
	desc = "Transform into a crow to fly."

	charge_required = FALSE
	cooldown_time = 50 SECONDS

	possible_shapes = list(/mob/living/simple_animal/hostile/retaliate/bat/crow)
	die_with_shapeshifted_form = FALSE

/datum/action/cooldown/spell/undirected/shapeshift/crow/do_shapeshift(mob/living/caster)
	. = ..()
	if(!.)
		return
	var/mob/living/new_shape = .
	// Druid forms never get hungry, so they also leave no droppings.
	qdel(new_shape.GetComponent(/datum/component/generic_mob_hunger))
