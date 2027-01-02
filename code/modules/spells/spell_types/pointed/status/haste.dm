/datum/action/cooldown/spell/status/haste
	name = "Haste"
	desc = "Cause a target to be magically hastened."
	button_icon_state = "haste"
	point_cost = 2
	sound = 'sound/magic/haste.ogg'

	school = SCHOOL_TRANSMUTATION

	charge_time = 2 SECONDS
	charge_slowdown = 0.3
	cooldown_time = 3 MINUTES
	attack_cooldown = 30 SECONDS
	spell_cost = 40
	spell_flags = SPELL_RITUOS
	status_effect = /datum/status_effect/buff/haste
	duration_scaling = TRUE
	duration_modification = 30 SECONDS

	slot_level = 3
	slot_only = TRUE
	concentration = TRUE
	// One concentration target per caster, so a twinned cast would end the first haste.
	twinnable = FALSE
	slot_label = "Haste"
	required_form = FORM_EARTH
	required_level = MASTERY_RANK_EXPERT
