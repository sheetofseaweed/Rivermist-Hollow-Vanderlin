/datum/action/cooldown/spell/undirected/call_to_arms
	name = "Call to Arms"
	desc = "You and everyone of your own side who can see you within 3 tiles gain 1 strength, 2 endurance and 2 constitution for 2 and a half minutes. The undead and those sworn to villainy hear nothing. Each slot level above the first adds half the time."
	button_icon_state = "call_to_arms"
	sound = 'sound/magic/timestop.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "MAY THE FIGHT BE BLOODY!"
	invocation_type = INVOCATION_SHOUT

	charge_required = FALSE
	cooldown_time = 5 MINUTES
	spell_cost = 40
	attack_cooldown = 0

	slot_level = 1
	slot_only = TRUE
	slot_label = "Call to Arms"

/datum/action/cooldown/spell/undirected/call_to_arms/cast(atom/cast_on)
	. = ..()
	var/length = /datum/status_effect/buff/call_to_arms::duration * get_upcast_duration_multiplier()
	for(var/mob/living/carbon/target in viewers(3, get_turf(owner)))
		if(!owner.faction_check_atom(target))
			continue
		if(!target.mind?.isactuallygood())
			continue
		if(target.mob_biotypes & MOB_UNDEAD)
			continue
		target.apply_lasting_effect(/datum/status_effect/buff/call_to_arms, length)
