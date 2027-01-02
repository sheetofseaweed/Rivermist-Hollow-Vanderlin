/datum/action/cooldown/spell/projectile/eora_curse
	name = "Sune's Curse"
	desc = "Sends a bubble of Sune's wine up to 7 tiles. Whoever it strikes is thrown off balance, sees a blur for 40 seconds, swallows a drop of poison, and is drunk for 20: 2 less strength and perception, 3 less speed, 5 less fortune. Where it stops a bubble hangs for 10 seconds and does the same to the first creature to cross it, friend or foe. Each slot level above the first keeps them drunk for half as long again."
	button_icon_state = "curse2"
	sound = 'sound/magic/whiteflame.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation =  "Nulla felicitas sine amore!"
	invocation_type = INVOCATION_WHISPER

	charge_time = 2 SECONDS
	cooldown_time = 30 SECONDS
	spell_cost = 55
	attack_cooldown = 20 SECONDS

	slot_level = 1
	slot_only = TRUE
	slot_label = "Sune's Curse"

	projectile_type = /obj/projectile/magic/eora

/datum/action/cooldown/spell/projectile/eora_curse/ready_projectile(obj/projectile/to_fire, atom/target, mob/user, iteration)
	. = ..()
	var/obj/projectile/magic/eora/wine = to_fire
	if(istype(wine))
		wine.drunk_length *= get_upcast_duration_multiplier()

/obj/projectile/magic/eora
	name = "wine bubble"
	icon_state = "leaper"
	range = 7
	nondirectional_sprite = TRUE
	impact_effect_type = /obj/effect/temp_visual/wine_projectile_impact
	/// How long the wine keeps its victim drunk.
	var/drunk_length = 20 SECONDS

/obj/projectile/magic/eora/on_hit(atom/target, blocked = FALSE)
	. = ..()
	make_bubble()
	if(isliving(target))
		var/mob/living/L = target
		L.OffBalance(50)
		L.visible_message(span_info("A purple haze shrouds [target]!"), span_notice("I feel incredibly drunk..."))
		L.reagents.add_reagent(/datum/reagent/berrypoison, 1)
		L.apply_lasting_effect(/datum/status_effect/debuff/eoradrunk, drunk_length)
		L.set_eye_blur_if_lower(40 SECONDS)

/obj/projectile/magic/eora/on_range()
	. = ..()
	make_bubble()

/obj/projectile/magic/eora/proc/make_bubble()
	var/obj/structure/wine_bubble/bubble = new(get_turf(src))
	bubble.drunk_length = drunk_length

/obj/effect/temp_visual/wine_projectile_impact
	name = "wine bubble"
	icon = 'icons/obj/projectiles.dmi'
	icon_state = "leaper_bubble_pop"
	layer = ABOVE_ALL_MOB_LAYER
	duration = 3

/obj/structure/wine_bubble
	name = "wine bubble"
	desc = ""
	icon = 'icons/obj/projectiles.dmi'
	icon_state = "leaper"
	max_integrity = 10
	density = FALSE
	/// How long the wine keeps its victim drunk.
	var/drunk_length = 20 SECONDS

/obj/structure/wine_bubble/Initialize()
	. = ..()
	AddElement(/datum/element/movetype_handler)
	ADD_TRAIT(src, TRAIT_MOVE_FLOATING, LEAPER_BUBBLE_TRAIT)
	QDEL_IN(src, 10 SECONDS)

/obj/structure/wine_bubble/Destroy()
	new /obj/effect/temp_visual/wine_projectile_impact(get_turf(src))
	return ..()

/obj/structure/wine_bubble/Crossed(atom/movable/AM)
	if(isliving(AM))
		var/mob/living/L = AM
		L.OffBalance(50)
		L.reagents.add_reagent(/datum/reagent/berrypoison, 1)
		L.apply_lasting_effect(/datum/status_effect/debuff/eoradrunk, drunk_length)
		L.visible_message(span_info("A purple haze shrouds [L]!"), span_notice("I feel incredibly drunk..."))
		L.set_eye_blur_if_lower(40 SECONDS)
	qdel(src)
