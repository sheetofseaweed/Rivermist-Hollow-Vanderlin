/datum/action/cooldown/spell/undirected/call_to_slaughter
	name = "Call to Slaughter"
	desc = "Gruumsh's call rattles folk who can see you within 3 tiles: they lose 2 endurance and 2 constitution for 2 and a half minutes. You are spared, and so is your party while you hold back from it. The undead, beasts and monsters pay it no heed. Each slot level above the second adds half the time."
	button_icon_state = "call_to_slaughter"
	sound = 'sound/magic/timestop.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy
	invocation = "LAMBS TO THE SLAUGHTER!"
	invocation_type = INVOCATION_SHOUT

	charge_required = FALSE
	cooldown_time = 5 MINUTES
	spell_cost = 40
	attack_cooldown = 20 SECONDS

	slot_level = 2
	slot_only = TRUE
	slot_label = "Call to Slaughter"

/datum/action/cooldown/spell/undirected/call_to_slaughter/cast(atom/cast_on)
	. = ..()
	var/length = /datum/status_effect/debuff/call_to_slaughter::duration * get_upcast_duration_multiplier()
	for(var/mob/living/carbon/target in viewers(3, get_turf(owner)))
		if(target == owner || owner.spares_ally(target))
			continue
		if(!owner.faction_check_atom(target))
			continue
		if(target.mob_biotypes & MOB_UNDEAD)
			continue
		target.apply_lasting_effect(/datum/status_effect/debuff/call_to_slaughter, length)
