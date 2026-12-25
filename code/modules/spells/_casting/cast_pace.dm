// Cast pace: the recovery a caster's spells share, and the short cooldowns of attack spells a slot pays for.

/mob/living
	/// World time before which this body's next cantrip or slot spell cannot go off.
	var/spell_recovery_until = 0

/datum/action/cooldown/spell
	/// Own cooldown of a mind's cantrip or slot cast; null keeps cooldown_time. Mindless casters always use cooldown_time.
	var/attack_cooldown
	/// The Minor form has no cooldown of its own; the shared recovery paces it.
	var/minor_at_will = FALSE
	/// The Minor form waits the written cooldown whatever the slot cast takes.
	var/minor_keeps_cooldown = FALSE
	/// This spell neither waits for the shared recovery nor starts it.
	var/ignores_recovery = FALSE
	/// Level of the last cast that was paid for; it picks the cooldown when that starts late.
	var/tmp/last_paid_level

/// A minded body's cantrips and slot spells share the recovery; reactions and powers without a slot level do not.
/datum/action/cooldown/spell/proc/uses_shared_recovery()
	if(isnull(slot_level) || reaction || ignores_recovery)
		return FALSE
	var/mob/living/caster = owner
	return istype(caster) && !isnull(caster.mind)

/// Time until this spell may go off, zero when free. Quickened casts and the free twin cast do not wait.
/datum/action/cooldown/spell/proc/get_recovery_left()
	if(!uses_shared_recovery() || twin_cast_ready() || metamagic_applies(METAMAGIC_QUICKENED))
		return 0
	var/mob/living/caster = owner
	return max(caster.spell_recovery_until - world.time, 0)

/// Charge time of the cast about to begin: the slot-scaled charge, or the recovery left when that is longer.
/datum/action/cooldown/spell/proc/get_paced_charge_time()
	return max(get_slot_charge_time(), get_recovery_left())

/// The spell's own charge time scaled by the slot level this cast takes; Quickened stays near instant.
/datum/action/cooldown/spell/proc/get_slot_charge_time()
	var/charge = get_adjusted_charge_time()
	if(charge > 0 && !metamagic_applies(METAMAGIC_QUICKENED))
		charge *= get_slot_charge_multiplier()
	return charge

/// Scrolls and the twin cast were paid elsewhere; an open twin window counts before its cast begins.
/datum/action/cooldown/spell/proc/is_charge_free()
	return is_free_cast() || twin_cast_ready()

/// A numbered slot charges a fifth longer per level above the first; a pact caster's stops at a half.
/datum/action/cooldown/spell/proc/get_slot_charge_multiplier()
	if(!uses_spell_slots() || is_charge_free())
		return 1
	var/level = get_cast_level()
	if(isnull(level) || level <= SPELL_SLOT_MIN)
		return 1
	var/multiplier = 1 + SPELL_CHARGE_LEVEL_STEP * (level - SPELL_SLOT_MIN)
	if(get_spell_slots()?.archetype == CASTER_PACT)
		return min(multiplier, SPELL_CHARGE_PACT_CAP)
	return multiplier

/// TRUE while a charge is set to spend a numbered slot, so a wound, head blow or shaken mind may break it.
/datum/action/cooldown/spell/proc/charge_risks_slot()
	if(!currently_charging || !uses_spell_slots() || is_charge_free())
		return FALSE
	var/level = get_cast_level()
	return !isnull(level) && level >= SPELL_SLOT_MIN

/// Constitution roll to hold a charge through a wound or head blow: one lower per slot level above the first.
/datum/action/cooldown/spell/proc/get_charge_hold_requirement()
	var/mob/living/caster = owner
	return caster.get_stat(STAT_CONSTITUTION) - max(get_cast_level() - SPELL_SLOT_MIN, 0)

/// A wound, head blow or shaken mind broke the charge: no slot or cooldown is spent, the short recovery follows.
/datum/action/cooldown/spell/proc/break_charge(cause = CHARGE_BREAK_WOUND)
	var/mob/living/caster = owner
	cancel_casting()
	if(caster.click_intercept == src)
		unset_click_ability(caster, refund_cooldown = FALSE)
	if(uses_shared_recovery())
		caster.extend_spell_recovery(SPELL_RECOVERY_MINOR)
	var/self_message = "The wound breaks my casting of [name]!"
	if(cause == CHARGE_BREAK_HEAD_BLOW)
		self_message = "The blow to my head breaks my casting of [name]!"
	else if(cause == CHARGE_BREAK_MIND_SHAKEN)
		self_message = "The scream in my skull breaks my casting of [name]!"
	else if(cause == CHARGE_BREAK_JOLT)
		self_message = "The jolt breaks my casting of [name]!"
	caster.visible_message(
		span_warning("[caster] flinches, and the spell in [caster.p_their()] hands falls apart!"),
		span_userdanger(self_message),
	)

/// A caster with the mind-shaking gift shakes the mind its psychic spell just struck.
/datum/action/cooldown/spell/proc/shake_struck_mind(mob/living/target)
	if(!owner || !HAS_TRAIT(owner, TRAIT_MIND_SHAKER) || QDELETED(target) || target == owner)
		return FALSE
	return target.shake_mind()

/// A psychic blow shook this mind: its slot charges and concentration are tested as a wound tests them.
/mob/living/proc/shake_mind()
	var/datum/spell_slots/slots = mind?.spell_slots
	if(!slots)
		return FALSE
	slots.on_mind_shaken()
	return TRUE

/// Lightning jolted this body: its slot charges and concentration are tested as a wound tests them.
/mob/living/proc/jolt_casting()
	var/datum/spell_slots/slots = mind?.spell_slots
	if(!slots)
		return FALSE
	slots.on_jolted()
	return TRUE

/// Starts the shared recovery after a cast: shorter after a cantrip or a Minor form.
/datum/action/cooldown/spell/proc/start_shared_recovery()
	if(!uses_shared_recovery() || twin_cast_active)
		return
	var/mob/living/caster = owner
	var/length = SPELL_RECOVERY_SLOT
	if(slot_level == 0 || cast_slot_level == SPELL_SLOT_MINOR)
		length = SPELL_RECOVERY_MINOR
	caster.extend_spell_recovery(length)

/// Holds the shared recovery for at least length; a longer one already running is kept.
/mob/living/proc/extend_spell_recovery(length)
	spell_recovery_until = max(spell_recovery_until, world.time + length)
	show_spell_recovery(spell_recovery_until - world.time)

/// Redraws the spell buttons now and when the recovery ends, so uncharged spells grey out for its length.
/mob/living/proc/show_spell_recovery(length)
	update_spell_buttons()
	addtimer(CALLBACK(src, PROC_REF(update_spell_buttons)), length + 1, TIMER_UNIQUE | TIMER_OVERRIDE)

/mob/living/proc/update_spell_buttons()
	for(var/datum/action/cooldown/spell/spell in actions)
		spell.build_all_button_icons(UPDATE_BUTTON_STATUS)

/// Own cooldown of the cast just paid for; null keeps the written one. Cantrips and slot casts take attack_cooldown.
/datum/action/cooldown/spell/proc/get_paced_cooldown()
	var/mob/living/caster = owner
	if(!istype(caster) || !caster.mind || isnull(slot_level))
		return null
	if(slot_level == 0)
		return attack_cooldown
	if(last_paid_level == SPELL_SLOT_MINOR)
		if(minor_at_will)
			return 0
		if(minor_keeps_cooldown)
			return null
	return attack_cooldown

/datum/action/cooldown/spell/StartCooldown(override_cooldown_time)
	if(isnull(override_cooldown_time))
		override_cooldown_time = get_paced_cooldown()
	return ..()
