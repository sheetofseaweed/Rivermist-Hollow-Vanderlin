/datum/action/cooldown/spell/toll_the_dead
	name = "Toll the Dead"
	desc = "A funeral bell tolls for a creature within 7 paces that I can see. It deals 8 toxin damage, or 12 to one already hurt, and more as my skill grows. What no poison can touch is bruised instead."
	button_icon_state = "necra"
	sound = null
	charge_sound = 'sound/magic/holycharging.ogg'
	self_cast_possible = FALSE

	cast_range = 7
	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "The bell tolls for you!"
	invocation_type = INVOCATION_SHOUT

	charge_time = 1 SECONDS
	cooldown_time = 6 SECONDS
	attack_cooldown = 0
	spell_cost = SPELL_CANTRIP_COST

	slot_level = 0
	required_form = FORM_HOLY
	required_technique = TECHNIQUE_DESTRUCTION

	/// Toxin damage before the cantrip multiplier.
	var/toll_damage = 8
	/// Damage multiplier against a creature that is already hurt.
	var/hurt_multiplier = 1.5

/datum/action/cooldown/spell/toll_the_dead/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/toll_the_dead/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	return isliving(cast_on)

/datum/action/cooldown/spell/toll_the_dead/before_cast(atom/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	if(!can_see(owner, cast_on, get_cast_range()))
		owner.balloon_alert(owner, "out of sight!")
		return . | SPELL_CANCEL_CAST

/datum/action/cooldown/spell/toll_the_dead/cast(mob/living/cast_on)
	. = ..()
	playsound(cast_on, 'sound/misc/deadbell.ogg', 70, TRUE)
	owner.visible_message(
		span_warning("[owner] points at [cast_on], and a funeral bell tolls!"),
		span_notice("I point at [cast_on], and a funeral bell tolls for [cast_on.p_them()]."),
		ignored_mobs = cast_on,
	)
	to_chat(cast_on, span_userdanger("A funeral bell tolls inside my chest, and my flesh withers!"))
	var/damage = toll_damage * get_cantrip_multiplier()
	if(is_hurt(cast_on))
		damage *= hurt_multiplier
	// A body no poison can touch is shaken apart instead.
	if(HAS_TRAIT(cast_on, TRAIT_TOXIMMUNE))
		cast_on.adjustBruteLoss(damage)
	else
		cast_on.adjustToxLoss(damage)

/// TRUE when the creature carries any harm. Bruises are asked for by name: a carbon's health leaves them out.
/datum/action/cooldown/spell/toll_the_dead/proc/is_hurt(mob/living/target)
	return target.health < target.maxHealth || target.getBruteLoss() > 0 || target.getFireLoss() > 0

/datum/action/cooldown/spell/toll_the_dead/get_examine_effects()
	. = ..()
	var/damage = toll_damage * get_cantrip_multiplier()
	. += "<b>DAMAGE:</b> [round(damage, 0.1)] toxin, or [round(damage * hurt_multiplier, 0.1)] to a creature already hurt; brute to what poison cannot touch"
