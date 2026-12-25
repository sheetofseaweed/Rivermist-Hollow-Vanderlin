#define TROLL_SHAPE_STAGE_1 1
#define TROLL_SHAPE_STAGE_2 2
#define TROLL_SHAPE_STAGE_3 3
#define TROLL_SHAPE_STAGE_4 4

/datum/action/cooldown/spell/undirected/troll_shape
	name = "Troll Shape"
	desc = "Borrow power from the Troll, his favored beast."
	button_icon_state = "trollshape"

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation = "SILVANUS, LEND ME YOUR POWER!!"
	invocation_type = INVOCATION_SHOUT

	charge_required = FALSE
	cooldown_time = 3.5 MINUTES
	attack_cooldown = 30 SECONDS
	spell_cost = 40

	required_form = FORM_LIFE
	required_technique = TECHNIQUE_ALTERATION
	slot_level = 2
	slot_only = TRUE
	required_level = MASTERY_RANK_ADEPT

	sound = 'sound/vo/mobs/troll/aggro2.ogg'

	// Im sorry
	var/stage = TROLL_SHAPE_STAGE_1
	/// Timer of the next stage while a transformation runs.
	var/stage_timer

/datum/action/cooldown/spell/undirected/troll_shape/can_cast_spell(feedback)
	. = ..()
	if(!.)
		return FALSE
	if(!isliving(owner))
		return FALSE

/datum/action/cooldown/spell/undirected/troll_shape/cast(atom/cast_on)
	. = ..()
	stop_transformation()
	transformation()

/// A caster who loses the spell does not finish the change.
/datum/action/cooldown/spell/undirected/troll_shape/Remove(mob/living/remove_from)
	stop_transformation()
	return ..()

/// Drops the pending stage, so the next transformation starts from the first.
/datum/action/cooldown/spell/undirected/troll_shape/proc/stop_transformation()
	if(stage_timer)
		deltimer(stage_timer)
		stage_timer = null
	stage = TROLL_SHAPE_STAGE_1

/datum/action/cooldown/spell/undirected/troll_shape/proc/transformation()
	stage_timer = null
	var/mob/living/druid = owner
	// Later stages run on a timer, so the caster may be gone or dead by then.
	if(QDELETED(druid) || druid.stat == DEAD)
		return
	var/next_stage_time
	switch(stage)
		if(TROLL_SHAPE_STAGE_1)
			playsound(druid, 'sound/vo/smokedrag.ogg', 100, TRUE)
			druid.emote("rage", forced = TRUE)
			druid.Immobilize(3 SECONDS)
			next_stage_time = 3 SECONDS
		if(TROLL_SHAPE_STAGE_2)
			playsound(druid, 'sound/foley/sewflesh.ogg', 100, TRUE)
			to_chat(druid, span_warning("My body is transforming, growing! Unbearable pain, Silvanus has answered my prayers!"))
			druid.emote("pain", forced = TRUE)
			druid.do_jitter_animation(4 SECONDS)
			druid.Immobilize(4 SECONDS)
			next_stage_time = 4 SECONDS
		if(TROLL_SHAPE_STAGE_3)
			playsound(druid, 'sound/gore/flesh_eat_03.ogg', 100, TRUE)
			druid.emote("pain", forced = TRUE)
			druid.Immobilize(2 SECONDS)
			druid.do_jitter_animation(2 SECONDS)
			next_stage_time = 2 SECONDS
		if(TROLL_SHAPE_STAGE_4)
			playsound(druid, 'sound/vo/mobs/troll/idle1.ogg', 100, TRUE)
			to_chat(druid, span_warning("I manifest the power of a troll!"))
			druid.apply_status_effect(/datum/status_effect/buff/trollshape)
			return
		else
			return

	stage++
	stage_timer = addtimer(CALLBACK(src, PROC_REF(transformation)), next_stage_time, TIMER_STOPPABLE | TIMER_DELETE_ME)

#undef TROLL_SHAPE_STAGE_1
#undef TROLL_SHAPE_STAGE_2
#undef TROLL_SHAPE_STAGE_3
#undef TROLL_SHAPE_STAGE_4
