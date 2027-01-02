/datum/action/cooldown/spell/projectile/guiding_bolt
	name = "Guiding Bolt"
	desc = "Hurl a bolt of light that burns the creature it hits and limns it in radiance for 6 seconds. While it glows, its dodges and parries are 2 worse. A higher slot burns deeper."
	button_icon_state = "divine_blast"
	sound = 'sound/magic/whiteflame.ogg'
	charge_sound = 'sound/magic/holycharging.ogg'

	cast_range = 8
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "Light, show me my foe!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1.5 SECONDS
	cooldown_time = 15 SECONDS
	attack_cooldown = SPELL_ATTACK_COOLDOWN
	spell_cost = 30
	projectile_type = /obj/projectile/magic/guiding_bolt

	required_form = FORM_HOLY
	required_technique = TECHNIQUE_DESTRUCTION
	slot_level = 1
	slot_only = TRUE
	slot_label = "Guiding Bolt"

	/// Burn damage by slot level, before the rank multiplier.
	var/static/list/slot_damage = list(25, 35, 45, 60, 75)

/datum/action/cooldown/spell/projectile/guiding_bolt/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/projectile/guiding_bolt/get_examine_effects()
	. = uses_spell_slots() ? list("<b>DAMAGE:</b> [slot_damage.Join("/")] burn by slot level") : ..()
	. += "<b>LIGHT:</b> [/datum/status_effect/debuff/guiding_bolt::defense_penalty] on dodges and parries for [DisplayTimeText(/datum/status_effect/debuff/guiding_bolt::duration)]"

/datum/action/cooldown/spell/projectile/guiding_bolt/ready_projectile(obj/projectile/to_fire, atom/target, mob/user, iteration)
	. = ..()
	var/level = get_effect_level()
	if(isnull(level))
		return
	to_fire.damage = slot_damage[level] * get_rank_multiplier()

/obj/projectile/magic/guiding_bolt
	name = "bolt of light"
	icon_state = "greyscale_bolt"
	color = "#ffe58a"
	damage = 25
	damage_type = BURN
	nodamage = FALSE
	woundclass = BCLASS_BURN
	hitsound = 'sound/combat/hits/burn (1).ogg'
	// Counted in steps of flight, and a diagonal takes more of them than it crosses tiles.
	range = 12
	speed = 0.6
	light_color = "#ffe58a"
	light_outer_range = 3

/obj/projectile/magic/guiding_bolt/on_hit(atom/target, blocked = FALSE, pierce_hit)
	. = ..()
	if(blocked >= 100 || !isliving(target))
		return
	var/mob/living/struck = target
	if(struck.stat != DEAD)
		struck.apply_status_effect(/datum/status_effect/debuff/guiding_bolt)

/datum/status_effect/debuff/guiding_bolt
	id = "guiding_bolt"
	alert_type = /atom/movable/screen/alert/status_effect/debuff/guiding_bolt
	duration = 6 SECONDS
	tick_interval = STATUS_EFFECT_NO_TICK
	examine_text = span_warning("SUBJECTPRONOUN is limned in light, and every move shows.")
	/// Added to the marked creature's dodge and parry rolls.
	var/defense_penalty = -2
	/// The light the marked creature sheds.
	var/obj/effect/dummy/lighting_obj/moblight/glow

/datum/status_effect/debuff/guiding_bolt/on_apply()
	. = ..()
	owner.add_filter(id, 2, list("type" = "outline", "color" = "#ffe58aa0", "size" = 1))
	glow = owner.mob_light("#ffe58a", 2, 1)
	owner.visible_message(span_warning("[owner] is limned in light!"), span_userdanger("Light clings to me and betrays my every move!"))

/datum/status_effect/debuff/guiding_bolt/on_remove()
	. = ..()
	QDEL_NULL(glow)
	owner.remove_filter(id)
	to_chat(owner, span_notice("The light on me goes out."))

/atom/movable/screen/alert/status_effect/debuff/guiding_bolt
	name = "Limned in Light"
	desc = "Light clings to me. I am easier to hit: -2 on dodges and parries."
	icon_state = "debuff"
