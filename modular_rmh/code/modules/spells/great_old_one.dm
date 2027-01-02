// The Great Old One's pact spells: a silent voice, wounding whispers and a fit of laughter.

/// Wards that stop a spell aimed at the mind.
#define MIND_WARD_FLAGS (MAGIC_RESISTANCE|MAGIC_RESISTANCE_MIND)

/// How a listener names a voice heard in thought: by name when they know the speaker, else by gender.
/proc/awakened_mind_voice(mob/living/speaker, mob/living/listener)
	if(listener.mind?.do_i_know(name = speaker.real_name))
		return "[speaker.real_name]'s voice"
	return "an unknown [speaker.gender == FEMALE ? "woman" : "man"]'s voice"

// Awakened Mind

/datum/action/cooldown/spell/awakened_mind
	name = "Awakened Mind"
	desc = "Lay a silent line of thought in the mind of a living creature I can see within 7 tiles. No one else hears it and language is no barrier. For 30 seconds the listener may answer me in thought, once. A mind warded against magic hears nothing. Costs a little stamina; 5 second cooldown."
	button_icon_state = "telepathy"
	sound = null
	has_visual_effects = FALSE
	self_cast_possible = FALSE
	cast_range = 7

	invocation_type = INVOCATION_NONE
	charge_required = FALSE
	cooldown_time = 5 SECONDS
	spell_cost = SPELL_UTILITY_CANTRIP_COST

	slot_level = 0
	ignores_recovery = TRUE
	tradition = TRADITION_OCCULT
	learnable = FALSE

	/// How long the listener may answer.
	var/reply_window = 30 SECONDS
	/// A line chosen before the cast; the next cast sends it without asking, once.
	var/next_thought
	/// The line of the cast in progress.
	var/tmp/pending_thought

/datum/action/cooldown/spell/awakened_mind/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	if(!isliving(cast_on))
		return FALSE
	var/mob/living/listener = cast_on
	return !isnull(listener.mind) && listener.stat != DEAD

/datum/action/cooldown/spell/awakened_mind/before_cast(atom/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	pending_thought = null
	if(!can_see(owner, cast_on, get_cast_range()))
		owner.balloon_alert(owner, "can't see them!")
		return . | SPELL_CANCEL_CAST
	var/line = next_thought
	next_thought = null
	if(!line)
		line = browser_input_text(owner, "What thought do I lay in [cast_on]'s mind?", "AWAKENED MIND")
		if(QDELETED(src) || QDELETED(owner) || QDELETED(cast_on) || !can_cast_spell(FALSE))
			return . | SPELL_CANCEL_CAST
	if(!line)
		return . | SPELL_CANCEL_CAST
	pending_thought = line

/datum/action/cooldown/spell/awakened_mind/cast(mob/living/cast_on)
	. = ..()
	var/line = pending_thought
	pending_thought = null
	if(line && !QDELETED(cast_on))
		send_thought(cast_on, line)

/// Speaks the line into the listener's mind and offers an answer; returns the mobs that read it.
/datum/action/cooldown/spell/awakened_mind/proc/send_thought(mob/living/listener, line)
	. = list()
	var/mob/living/speaker = owner
	if(!istype(speaker) || QDELETED(listener) || !line)
		return
	speaker.log_message("[key_name(speaker)] sent an awakened mind message to [key_name(listener)]; message: [line]", LOG_GAME)
	if(listener.can_block_magic(MIND_WARD_FLAGS))
		to_chat(speaker, span_warning("My thought finds no purchase in [listener]'s mind."))
		return
	to_chat(listener, "A thought that is not my own blooms in my skull, in [awakened_mind_voice(speaker, listener)]: <font color=#7246ff>[line]</font>")
	to_chat(speaker, "I lay my thought in [listener]'s mind: <font color=#7246ff>[line]</font>")
	. += listener
	offer_reply(listener)

/// Gives the listener one answer for a while; a newer voice replaces an older one.
/datum/action/cooldown/spell/awakened_mind/proc/offer_reply(mob/living/listener)
	var/datum/action/innate/awakened_mind_reply/old_reply = locate() in listener.actions
	if(old_reply)
		qdel(old_reply)
	var/datum/action/innate/awakened_mind_reply/reply = new(listener)
	reply.sender_ref = WEAKREF(owner)
	reply.Grant(listener)
	reply.start_window(reply_window)
	to_chat(listener, span_notice("I could answer the voice in thought, for a little while."))

/// The listener's one answer to an Awakened Mind; it goes after the answer or when the window closes.
/datum/action/innate/awakened_mind_reply
	name = "Answer in Thought"
	desc = "Send one silent line back to the voice in my head."
	button_icon = 'icons/mob/actions/roguespells.dmi'
	button_icon_state = "telepathy"
	/// The speaker; the answer goes back to them.
	var/datum/weakref/sender_ref
	/// Timer that closes the window.
	var/window_timer

/datum/action/innate/awakened_mind_reply/Destroy()
	if(window_timer)
		deltimer(window_timer)
		window_timer = null
	sender_ref = null
	return ..()

/datum/action/innate/awakened_mind_reply/proc/start_window(length)
	window_timer = addtimer(CALLBACK(src, PROC_REF(close_window)), length, TIMER_STOPPABLE)

/datum/action/innate/awakened_mind_reply/proc/close_window()
	window_timer = null
	if(owner)
		to_chat(owner, span_notice("The voice in my head falls silent."))
	qdel(src)

/datum/action/innate/awakened_mind_reply/Activate()
	var/mob/living/answerer = owner
	if(!istype(answerer))
		return
	var/line = browser_input_text(answerer, "What do I answer in thought?", "AWAKENED MIND")
	if(QDELETED(src) || QDELETED(answerer) || owner != answerer || !line)
		return
	send_answer(line)

/// Sends the answer to the speaker alone and ends the window; returns the mobs that read it.
/datum/action/innate/awakened_mind_reply/proc/send_answer(line)
	. = list()
	var/mob/living/answerer = owner
	if(!istype(answerer) || !line)
		return
	var/mob/living/sender = sender_ref?.resolve()
	if(QDELETED(sender))
		to_chat(answerer, span_warning("My answer finds no one to hear it."))
		qdel(src)
		return
	answerer.log_message("[key_name(answerer)] answered an awakened mind message from [key_name(sender)]; message: [line]", LOG_GAME)
	to_chat(sender, "An answer drifts back into my skull, in [awakened_mind_voice(answerer, sender)]: <font color=#7246ff>[line]</font>")
	to_chat(answerer, "I answer in thought: <font color=#7246ff>[line]</font>")
	. += sender
	qdel(src)

// Dissonant Whispers

/datum/action/cooldown/spell/dissonant_whispers
	name = "Dissonant Whispers"
	desc = "Whisper a truth no mind should hear into a creature within 6 tiles. Its brain takes 25 damage, a quarter more for each slot level above the first, and it rolls intelligence: on a failure it is frightened of me and off balance for 3 seconds. Only it hears the whispers. A mind warded against magic hears nothing."
	button_icon_state = "transfix"
	sound = 'sound/magic/PSY.ogg'
	self_cast_possible = FALSE
	cast_range = 6

	point_cost = 1

	invocation = "Listen."
	invocation_type = INVOCATION_WHISPER

	charge_time = 1.5 SECONDS
	charge_slowdown = 0.3
	cooldown_time = 20 SECONDS
	attack_cooldown = SPELL_ATTACK_COOLDOWN
	spell_cost = 30

	slot_level = 1
	slot_only = TRUE
	slot_label = "Dissonant Whispers"
	required_form = FORM_ARCANE
	required_technique = TECHNIQUE_ILLUSION
	required_level = MASTERY_RANK_NOVICE
	tradition = TRADITION_OCCULT
	learnable = TRUE

	/// Brain damage at the spell's own level.
	var/base_damage = 25
	/// How long a failed roll leaves the target frightened and off balance.
	var/fright_duration = 3 SECONDS

/datum/action/cooldown/spell/dissonant_whispers/is_hostile_to(atom/cast_on)
	return TRUE

/datum/action/cooldown/spell/dissonant_whispers/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return FALSE
	return isliving(cast_on)

/datum/action/cooldown/spell/dissonant_whispers/before_cast(atom/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	// Refusing here spends neither the slot nor the cooldown.
	if(!can_see(owner, cast_on, get_cast_range()))
		owner.balloon_alert(owner, "can't see them!")
		return . | SPELL_CANCEL_CAST

/// Brain damage of the cast in progress: a quarter more for each slot level above the first.
/datum/action/cooldown/spell/dissonant_whispers/proc/get_whisper_damage()
	return base_damage * get_upcast_multiplier()

/datum/action/cooldown/spell/dissonant_whispers/cast(mob/living/cast_on)
	. = ..()
	if(QDELETED(cast_on))
		return
	if(cast_on.can_block_magic(MIND_WARD_FLAGS))
		to_chat(owner, span_warning("My whispers find no purchase in [cast_on]'s mind."))
		to_chat(cast_on, span_notice("Something murmurs at the edge of my hearing and is gone."))
		return
	var/obj/item/organ/brain/brain = cast_on.getorganslot(ORGAN_SLOT_BRAIN)
	brain?.applyOrganDamage(get_whisper_damage())
	cast_on.visible_message(
		span_warning("[cast_on] flinches at a sound no one else hears."),
		span_userdanger("Whispers crawl through my skull, saying things no mind should hear!"),
	)
	shake_struck_mind(cast_on)
	if(QDELETED(cast_on) || target_resists(cast_on, STAT_INTELLIGENCE, DICE_CONTEXT_MENTAL))
		return
	// The fright status only warns; the lost footing is what the dread costs.
	cast_on.apply_status_effect(/datum/status_effect/incapacitating/off_balanced, fright_duration)
	cast_on.apply_status_effect(/datum/status_effect/debuff/frightened, fright_duration, owner)
	to_chat(cast_on, span_userdanger("Dread of [owner] grips me!"))

// Hideous Laughter

/datum/action/cooldown/spell/status/hideous_laughter
	name = "Hideous Laughter"
	desc = "Fill a creature within 6 tiles with unbearable mirth. It rolls intelligence: on a failure it falls down laughing, helpless, for 5 seconds, and any harm snaps it out at once; on a success it only staggers for a second with a laugh. A mindless creature that cannot laugh is immune, and a higher slot adds nothing."
	button_icon_state = "comedy"
	sound = 'sound/magic/PSY.ogg'
	self_cast_possible = FALSE
	// The length is fixed, so Extended has nothing to lengthen.
	extendable = FALSE
	cast_range = 6

	point_cost = 1

	invocation = "Is it not funny?"
	invocation_type = INVOCATION_WHISPER

	charge_time = 1 SECONDS
	cooldown_time = 30 SECONDS
	spell_cost = 30
	status_effect = /datum/status_effect/debuff/hideous_laughter
	fixed_duration = TRUE
	save_stat = STAT_INTELLIGENCE
	save_context = DICE_CONTEXT_MENTAL
	resisted_effect = /datum/status_effect/debuff/laughter_stagger
	resisted_duration = 1 SECONDS

	slot_level = 1
	slot_level_max = 1
	slot_only = TRUE
	slot_label = "Hideous Laughter"
	required_form = FORM_ARCANE
	required_technique = TECHNIQUE_ILLUSION
	required_level = MASTERY_RANK_NOVICE
	tradition = TRADITION_OCCULT
	learnable = TRUE

/datum/action/cooldown/spell/status/hideous_laughter/before_cast(atom/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	// Refusing here spends neither the slot nor the cooldown.
	if(!isliving(cast_on))
		return . | SPELL_CANCEL_CAST
	var/mob/living/victim = cast_on
	if(victim.stat == DEAD)
		owner.balloon_alert(owner, "nothing left to amuse!")
		return . | SPELL_CANCEL_CAST
	if(!victim.mind && !victim.can_speak())
		owner.balloon_alert(owner, "no mind there to amuse!")
		return . | SPELL_CANCEL_CAST
	if(!can_see(owner, victim, get_cast_range()))
		owner.balloon_alert(owner, "can't see them!")
		return . | SPELL_CANCEL_CAST
	if(victim.has_status_effect(/datum/status_effect/debuff/hideous_laughter))
		owner.balloon_alert(owner, "already laughing!")
		return . | SPELL_CANCEL_CAST

/datum/action/cooldown/spell/status/hideous_laughter/cast(mob/living/cast_on)
	// The ward check and the caster to tell, for the fit as it lands; cleared so no reference lingers.
	extra_args = list(MIND_WARD_FLAGS, owner)
	. = ..()
	extra_args = null

/// A warded target that passed its roll feels nothing; otherwise the stagger lands.
/datum/action/cooldown/spell/status/hideous_laughter/on_target_resisted(mob/living/target)
	if(target.can_block_magic(MIND_WARD_FLAGS))
		to_chat(owner, span_warning("My mirth finds no purchase in [target]'s mind."))
		return
	return ..()

/// The fit: down and helpless with laughter until it ends or harm snaps the victim out.
/datum/status_effect/debuff/hideous_laughter
	id = "hideous_laughter"
	alert_type = /atom/movable/screen/alert/status_effect/debuff/hideous_laughter
	duration = SPELL_CONTROL_CAP
	tick_interval = 0.5 SECONDS
	remove_on_fullheal = TRUE
	heal_flag_necessary = HEAL_CC_STATUS
	examine_text = span_warning("SUBJECTPRONOUN is rolling on the ground, helpless with laughter.")
	/// Knockdown and paralysis renewed each tick; long enough to bridge a late tick.
	var/hold_refresh = 1 SECONDS
	/// Time between laughs.
	var/laugh_interval = 1.5 SECONDS
	COOLDOWN_DECLARE(laugh_cooldown)

/datum/status_effect/debuff/hideous_laughter/on_creation(mob/living/new_owner, duration_override, ward_flags = NONE, mob/living/source)
	// A warded mind shrugs the fit off before it takes; the cast stays paid.
	if(ward_flags && new_owner?.can_block_magic(ward_flags))
		to_chat(new_owner, span_notice("Something tickles at the edge of my mind and is gone."))
		if(source)
			to_chat(source, span_warning("My mirth finds no purchase in [new_owner]'s mind."))
		qdel(src)
		return FALSE
	// The length is fixed; any scaled length from the spell is ignored.
	return ..(new_owner, initial(duration))

/datum/status_effect/debuff/hideous_laughter/on_apply()
	. = ..()
	RegisterSignal(owner, COMSIG_MOB_APPLY_DAMAGE, PROC_REF(on_hurt))
	keep_down()
	laugh()
	owner.visible_message(span_danger("[owner] collapses, helpless with laughter!"), span_userdanger("Everything is suddenly, unbearably funny!"))

/datum/status_effect/debuff/hideous_laughter/tick()
	keep_down()
	if(COOLDOWN_FINISHED(src, laugh_cooldown))
		laugh()

/datum/status_effect/debuff/hideous_laughter/on_remove()
	. = ..()
	UnregisterSignal(owner, COMSIG_MOB_APPLY_DAMAGE)
	if(QDELETED(owner))
		return
	// Lift only the fit's own knockdown and paralysis; a longer one from elsewhere stays.
	if(owner.IsParalyzed() && owner.AmountParalyzed() <= hold_refresh)
		owner.SetParalyzed(0)
	if(owner.IsKnockdown() && owner.AmountKnockdown() <= hold_refresh)
		owner.SetKnockdown(0)

/datum/status_effect/debuff/hideous_laughter/proc/keep_down()
	owner.Knockdown(hold_refresh)
	owner.Paralyze(hold_refresh)

/datum/status_effect/debuff/hideous_laughter/proc/laugh()
	COOLDOWN_START(src, laugh_cooldown, laugh_interval)
	INVOKE_ASYNC(owner, TYPE_PROC_REF(/mob, emote), "laugh", null, null, FALSE, TRUE)

/// Any harm ends the fit at once.
/datum/status_effect/debuff/hideous_laughter/proc/on_hurt(datum/source, damage, damagetype, def_zone)
	SIGNAL_HANDLER
	if(damage <= 0)
		return
	owner.visible_message(span_warning("The pain snaps [owner] out of [owner.p_their()] laughter!"), span_notice("The pain snaps me out of it!"))
	qdel(src)

/atom/movable/screen/alert/status_effect/debuff/hideous_laughter
	name = "Laughing"
	desc = "Everything is too funny to bear. Pain would snap me out of it."
	icon_state = "paralyze"

/// The stagger left on a target who resisted the fit: a brief stumble and a laugh.
/datum/status_effect/debuff/laughter_stagger
	id = "laughter_stagger"
	alert_type = null
	duration = 1 SECONDS
	tick_interval = STATUS_EFFECT_NO_TICK
	/// How long the stumble holds the target in place.
	var/stagger_length = 1 SECONDS

/datum/status_effect/debuff/laughter_stagger/on_apply()
	. = ..()
	owner.Immobilize(stagger_length)
	INVOKE_ASYNC(owner, TYPE_PROC_REF(/mob, emote), "laugh", null, null, FALSE, TRUE)

#undef MIND_WARD_FLAGS
