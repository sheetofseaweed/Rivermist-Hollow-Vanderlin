/datum/action/cooldown/spell/aoe/snuff
	name = "Snuff"
	desc = "Puts out the lights, flames and burning creatures within 2 tiles of you, and a tile further for each rank of holy skill."
	button_icon_state = "light"
	sound = 'sound/magic/soulsteal.ogg'
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy
	invocation = "O'veta tela" // incantation in zizo chant
	invocation_type = INVOCATION_WHISPER
	charge_required = FALSE
	cooldown_time = 1 MINUTES
	spell_cost = SPELL_CANTRIP_COST
	attack_cooldown = 15 SECONDS

	slot_level = 0
	slot_only = TRUE
	slot_label = "Snuff"

	aoe_radius = 2

/datum/action/cooldown/spell/aoe/snuff/is_valid_target(atom/cast_on)
	return isobj(cast_on) || ismob(cast_on)

/datum/action/cooldown/spell/aoe/snuff/before_cast(atom/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	aoe_radius = initial(aoe_radius) + GET_MOB_SKILL_VALUE_OLD(owner, associated_skill)

/datum/action/cooldown/spell/aoe/snuff/cast_on_thing_in_aoe(atom/victim, atom/caster)
	if(isobj(victim))
		var/obj/O = victim
		O.extinguish()
	else if(isliving(victim))
		var/mob/living/M = victim
		M.ExtinguishMob()
