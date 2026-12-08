// Cast pace: the recovery a caster's spells share, and the short cooldowns of attack spells a slot pays for.

/mob/living
	/// World time before which this body's next cantrip or slot spell cannot go off.
	var/spell_recovery_until = 0

/datum/action/cooldown/spell
	/// Own cooldown when a slot paid for this attack spell; null keeps cooldown_time.
	var/attack_cooldown
	/// The Minor form has no cooldown of its own; the shared recovery paces it.
	var/minor_at_will = FALSE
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

/// Charge time of the cast about to begin: the spell's own, or the recovery left when that is longer.
/datum/action/cooldown/spell/proc/get_paced_charge_time()
	return max(get_adjusted_charge_time(), get_recovery_left())

/// Starts the shared recovery after a cast: shorter after a cantrip or a Minor form.
/datum/action/cooldown/spell/proc/start_shared_recovery()
	if(!uses_shared_recovery() || twin_cast_active)
		return
	var/mob/living/caster = owner
	var/length = SPELL_RECOVERY_SLOT
	if(slot_level == 0 || cast_slot_level == SPELL_SLOT_MINOR)
		length = SPELL_RECOVERY_MINOR
	caster.spell_recovery_until = max(caster.spell_recovery_until, world.time + length)
	caster.show_spell_recovery(length)

/// Redraws the spell buttons now and when the recovery ends, so uncharged spells grey out for its length.
/mob/living/proc/show_spell_recovery(length)
	update_spell_buttons()
	addtimer(CALLBACK(src, PROC_REF(update_spell_buttons)), length + 1, TIMER_UNIQUE | TIMER_OVERRIDE)

/mob/living/proc/update_spell_buttons()
	for(var/datum/action/cooldown/spell/spell in actions)
		spell.build_all_button_icons(UPDATE_BUTTON_STATUS)

/// Own cooldown of the cast just paid for; null keeps the written one. Slots and the recovery ration attack spells.
/datum/action/cooldown/spell/proc/get_paced_cooldown()
	var/mob/living/caster = owner
	if(!istype(caster) || !caster.mind || !uses_spell_slots())
		return null
	if(last_paid_level == SPELL_SLOT_MINOR && minor_at_will)
		return 0
	return attack_cooldown

/datum/action/cooldown/spell/StartCooldown(override_cooldown_time)
	if(isnull(override_cooldown_time))
		override_cooldown_time = get_paced_cooldown()
	return ..()
