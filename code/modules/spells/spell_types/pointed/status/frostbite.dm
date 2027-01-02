/datum/action/cooldown/spell/status/frostbite
	name = "Frostbite"
	desc = "Freeze your enemy with an icy blast that burns a little and slows them for 6 seconds. It costs no spell slot."
	button_icon_state = "frostbite"
	self_cast_possible = FALSE

	sound = 'sound/magic/whiteflame.ogg'
	point_cost = 1

	invocation = "Bite of Frost!!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1.5 SECONDS
	charge_drain = 1
	cooldown_time = 25 SECONDS
	attack_cooldown = 6 SECONDS
	spell_cost = SPELL_CANTRIP_COST
	spell_flags = SPELL_RITUOS
	status_effect = /datum/status_effect/debuff/frostbite
	// The length is fixed, so Extended has nothing to lengthen.
	fixed_duration = TRUE
	extendable = FALSE

	slot_level = 0
	required_form = FORM_ICE
	required_technique = TECHNIQUE_ALTERATION

	/// Burn before the cantrip multiplier.
	var/bite_damage = 8
	/// How long a mind's cast slows; a mindless caster keeps the status's own length.
	var/slow_duration = 6 SECONDS

/datum/action/cooldown/spell/status/frostbite/get_examine_effects()
	. = ..()
	. += "<b>DAMAGE:</b> [round(bite_damage * get_cantrip_multiplier(), 0.1)] burn"
	. += "<b>FROSTBITE:</b> [DisplayTimeText(slow_duration)] of slowness"

/datum/action/cooldown/spell/status/frostbite/cast(mob/living/cast_on)
	var/minded = !!owner?.mind
	// The parent applies the status, so its strength and length must be set first.
	extra_args = list(get_rank_multiplier())
	duration = minded ? slow_duration : null
	. = ..()
	if(isliving(cast_on))
		cast_on.adjustFireLoss(minded ? bite_damage * get_cantrip_multiplier() : 15 * get_rank_multiplier())
