/datum/action/cooldown/spell/aoe/on_turf/meteor_storm
	name = "Meteor Storm"
	desc = "Summons forth meteors from the sky."
	spell_requirements = SPELL_REQUIRES_NO_ANTIMAGIC|SPELL_REQUIRES_NO_MOVE
	button_icon_state = "fireball_greater"
	sound = 'sound/magic/meteorstorm.ogg'

	point_cost = 8

	charge_time = 25 SECONDS
	charge_drain = 2
	charge_slowdown = 1.3
	cooldown_time = 3 MINUTES
	attack_cooldown = SPELL_AREA_ATTACK_COOLDOWN
	spell_cost = 120

	aoe_radius = 5
	max_targets = 16
	// Without this the sixteen tiles are always the area's southern edge.
	shuffle_targets_list = TRUE
	respect_LOS = FALSE

	invocation = "METEOR STORM!!!"
	invocation_type = INVOCATION_SHOUT

	slot_level = 5
	slot_only = TRUE
	slot_label = "Meteor Storm"
	required_form = FORM_FIRE
	required_technique = TECHNIQUE_DESTRUCTION
	required_level = MASTERY_RANK_MASTER
	prerequisite_spells = list(/datum/action/cooldown/spell/projectile/fireball)

/datum/action/cooldown/spell/aoe/on_turf/meteor_storm/cast(atom/cast_on)
	. = ..()
	cast_on.visible_message(span_boldwarning("Fire is raining from the sky!"))

/datum/action/cooldown/spell/aoe/on_turf/meteor_storm/cast_on_thing_in_aoe(turf/victim, atom/caster)
	// A level five slot storm lands a quarter of its tiles, a legacy cast a fifth.
	var/chance = isnull(get_effect_level()) ? 20 : 25
	if(prob(chance))
		new /obj/effect/temp_visual/target/meteor(get_turf(victim))
