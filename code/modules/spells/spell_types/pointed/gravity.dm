/datum/action/cooldown/spell/gravity
	name = "Gravity"
	desc = "Weighten space around someone, crushing them. They roll strength: on a success they are thrown off balance for 3 seconds; on a failure they are knocked down and pinned for 3 seconds and take double damage. A higher slot adds damage but no time."
	button_icon_state = "gravity"
	sound = 'sound/magic/gravity.ogg'
	self_cast_possible = FALSE
	spell_flags = SPELL_RITUOS
	point_cost = 2

	//https://www.youtube.com/watch?v=MfK3Ygb7Jzk
	invocation = "Fall."
	invocation_type = INVOCATION_SHOUT

	charge_time = 2 SECONDS
	cooldown_time = 25 SECONDS
	spell_cost = 35

	slot_level = 2
	slot_only = TRUE
	slot_label = "Gravity"
	required_form = FORM_AIR
	required_level = MASTERY_RANK_ADEPT

/datum/action/cooldown/spell/gravity/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/gravity/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	return isliving(cast_on)

/datum/action/cooldown/spell/gravity/cast(mob/living/cast_on)
	. = ..()
	new /obj/effect/temp_visual/gravity(get_turf(cast_on))
	// The hold is fixed; upcasting adds only damage.
	var/hold_time = 3 SECONDS
	var/damage_multiplier = get_upcast_multiplier()
	if(target_resists(cast_on, STAT_STRENGTH, DICE_CONTEXT_PHYSICAL))
		cast_on.OffBalance(hold_time)
		cast_on.adjustBruteLoss(15 * damage_multiplier, damage_type = BCLASS_BLUNT)
		to_chat(cast_on, span_userdanger("I am magically weighed down, but my strength resists!"))
	else
		cast_on.Knockdown(hold_time)
		cast_on.Immobilize(hold_time)
		cast_on.adjustBruteLoss(30 * damage_multiplier, damage_type = BCLASS_BLUNT)
		to_chat(cast_on, span_userdanger("I am magically weighed down and hit the ground!"))

/obj/effect/temp_visual/gravity
	name = "gravity magic"
	icon = 'icons/effects/effects.dmi'
	icon_state = "hierophant_squares"
	randomdir = FALSE
	duration = 3 SECONDS
	light_power = 1
	light_outer_range = 2
	light_color = COLOR_PALE_PURPLE_GRAY
