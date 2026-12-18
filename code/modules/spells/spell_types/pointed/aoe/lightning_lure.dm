/datum/action/cooldown/spell/aoe/lightning_lure
	name = "Lightning Lure"
	desc = "Leash lightning energy onto targets in range. A target still close when the leash ends is shocked and rolls constitution: on a failure they are paralysed for 3 seconds."
	button_icon_state = "lightning"
	sound = 'sound/weather/rain/thunder_1.ogg'
	charge_sound = 'sound/magic/charging_lightning.ogg'
	click_to_activate = FALSE

	point_cost = 4

	invocation = "Lighnting Lure!!!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 2.5 SECONDS
	charge_drain = 1
	charge_slowdown = 1.3
	cooldown_time = 40 SECONDS
	spell_cost = 45
	spell_flags = SPELL_RITUOS
	aoe_radius = 4
	max_targets = 3

	slot_level = 2
	slot_only = TRUE
	slot_label = "Lightning Lure"
	required_form = FORM_LIGHTNING
	required_technique = TECHNIQUE_DESTRUCTION
	required_level = MASTERY_RANK_ADEPT

	/// Shock dealt when a leash ends close to the caster.
	var/lure_damage = 15
	/// How long each leash holds at the spell's own level.
	var/lure_duration = 15 SECONDS

/datum/action/cooldown/spell/aoe/lightning_lure/is_valid_target(atom/cast_on)
	return iscarbon(cast_on)

/datum/action/cooldown/spell/aoe/lightning_lure/cast_on_thing_in_aoe(mob/living/carbon/victim, atom/caster)
	if(IS_DEAD_OR_INCAP(victim))
		return
	caster.visible_message(
		span_warning("[victim] is connected to [caster] with a lightning lure!"),
		span_warning("You create a static link with [victim]."),
	)
	playsound(victim, 'sound/items/stunmace_gen (2).ogg', 100)
	// The shock lands when the leash ends, so the upcast numbers and save penalty are read now.
	victim.AddComponent(\
		/datum/component/leash,\
		owner,\
		aoe_radius + 1,\
		null,\
		null,\
		"lightning7",\
		'icons/effects/beam.dmi',\
		FALSE,\
		CALLBACK(src, PROC_REF(on_break), victim, lure_damage * get_upcast_multiplier(), get_spell_save_penalty()),\
		duration = lure_duration * get_upcast_duration_multiplier(),\
	)

/datum/action/cooldown/spell/aoe/lightning_lure/proc/on_break(mob/living/carbon/victim, shock_damage = 15, save_penalty = 0)
	if(QDELETED(owner))
		return
	if(get_dist(victim, owner) > aoe_radius - 1)
		playsound(victim, 'sound/items/stunmace_toggle (3).ogg', 100)
		owner.visible_message(span_warning("The lightning lure fizzles out!"), span_warning("[victim] was too far away!"))
		return
	victim.visible_message(span_warning("[victim] is hooked!"), span_userdanger("I'm hooked!"))
	victim.take_spell_shock(shock_damage, owner, save_penalty)
