#define MIMICRY_TRAIT "mimicry"
/// Organ flags that mark a failing, destroyed, dead or cut-loose organ.
#define MIMICRY_HEALTH_FLAGS (ORGAN_FAILING|ORGAN_DESTROYED|ORGAN_NECROTIC|ORGAN_CUT_AWAY)
/// Organ slots whose loss is a wound rather than a look; the brain is left out.
#define MIMICRY_WORKING_SLOTS list(ORGAN_SLOT_SPLEEN, ORGAN_SLOT_STOMACH, ORGAN_SLOT_GUTS, ORGAN_SLOT_EARS, ORGAN_SLOT_EYES, ORGAN_SLOT_LUNGS, ORGAN_SLOT_HEART, ORGAN_SLOT_LIVER, ORGAN_SLOT_TONGUE, ORGAN_SLOT_VOICE)

/datum/action/cooldown/spell/mimicry
	name = "Mimicry"
	desc = "Take on the appearance of your target. Cast it again, on anything, to return to your own face; that costs nothing."
	button_icon_state = "invisibility"
	sound = 'sound/misc/stings/generic.ogg'
	self_cast_possible = FALSE

	charge_time = 4 SECONDS
	charge_drain = 1
	cooldown_time = 5 MINUTES
	attack_cooldown = 30 SECONDS
	spell_cost = 20

	slot_level = 1
	slot_level_max = 1
	slot_only = TRUE
	slot_label = "Mimicry"
	required_form = FORM_ARCANE
	required_technique = TECHNIQUE_ILLUSION

	/// The caster's own look, taken just before a borrowed face is worn.
	var/datum/identity_snapshot/own_look
	/// The body wearing the borrowed face; only that body gets the own look back.
	var/datum/weakref/wearer_ref
	var/transformed = FALSE

/datum/action/cooldown/spell/mimicry/Destroy()
	if(owner)
		restore_own_face(owner)
	wearer_ref = null
	QDEL_NULL(own_look)
	return ..()

/datum/action/cooldown/spell/mimicry/Grant(mob/grant_to)
	. = ..()
	if(!ishuman(owner))
		qdel(src)

/datum/action/cooldown/spell/mimicry/Remove(mob/living/carbon/human/remove_from)
	. = ..()
	restore_own_face(remove_from)

/datum/action/cooldown/spell/mimicry/is_valid_target(atom/cast_on)
	// A worn face is put down with a cast on anything, the caster included.
	if(transformed)
		return TRUE
	. = ..()
	if(!.)
		return FALSE
	// A succubus keeps her own wardrobe of faces; a borrowed one would fight it.
	if(IS_SUCCUBUS(owner))
		to_chat(owner, span_warning("My demon flesh answers only to its own masks."))
		return FALSE
	return ishuman(cast_on)

/// A worn face can be put down after a moment; the full wait follows the return to the caster's own.
/datum/action/cooldown/spell/mimicry/StartCooldown(override_cooldown_time)
	if(transformed && isnull(override_cooldown_time))
		override_cooldown_time = 10 SECONDS
	return ..()

/datum/action/cooldown/spell/mimicry/cast(mob/living/carbon/human/cast_on)
	. = ..()
	var/mob/living/carbon/human/user = owner
	if(transformed)
		return_to_normal(user)
		return
	try_transform(cast_on, user)

/// Ten seconds of shifting, then the caster takes the target's look; an interrupted shift changes nothing.
/datum/action/cooldown/spell/mimicry/proc/try_transform(mob/living/carbon/human/cast_on, mob/living/carbon/human/user)
	user.visible_message(
		"[user]'s skin starts to shift.",
		"I begin to shift into [cast_on].",
	)
	if(!do_after(user, 10 SECONDS, user))
		return
	if(QDELETED(src) || QDELETED(user) || owner != user || transformed)
		return
	if(QDELETED(cast_on) || !ishuman(cast_on))
		to_chat(user, span_warning("The face I reached for is gone, so I keep my own."))
		return
	if(take_face(cast_on, user))
		to_chat(user, span_notice("The borrowed face settles over my own."))

/// Copies the target's look onto the caster and keeps the caster's own look for the return.
/datum/action/cooldown/spell/mimicry/proc/take_face(mob/living/carbon/human/cast_on, mob/living/carbon/human/user)
	var/datum/identity_snapshot/borrowed = new
	if(!borrowed.capture(cast_on))
		qdel(borrowed)
		return FALSE
	QDEL_NULL(own_look)
	own_look = new
	if(!own_look.capture(user))
		QDEL_NULL(own_look)
		qdel(borrowed)
		return FALSE
	. = wear_look(user, borrowed)
	qdel(borrowed)
	if(!.)
		QDEL_NULL(own_look)
		return
	wearer_ref = WEAKREF(user)
	transformed = TRUE
	// The cast that returns the caster's own face asks for no slot.
	free_cast = TRUE

/// Ten seconds of shifting, then the caster's own look returns; an interrupted return keeps the borrowed face.
/datum/action/cooldown/spell/mimicry/proc/return_to_normal(mob/living/carbon/human/user)
	user.visible_message(
		"[user]'s skin starts to shift.",
		"I begin to shift back into my own face.",
	)
	user.Immobilize(4 SECONDS)
	if(!do_after(user, 10 SECONDS, user))
		return
	if(QDELETED(src) || QDELETED(user) || owner != user)
		return
	if(restore_own_face(user))
		to_chat(user, span_notice("My own face settles back into place."))

/// Gives the wearing body its own look back, then forgets the face; a deleted or different body is left alone.
/datum/action/cooldown/spell/mimicry/proc/restore_own_face(mob/living/carbon/human/body)
	if(!transformed)
		return FALSE
	var/mob/living/carbon/human/wearer = wearer_ref?.resolve()
	if(own_look && body == wearer && !QDELETED(body))
		. = wear_look(body, own_look)
	transformed = FALSE
	free_cast = FALSE
	wearer_ref = null
	QDEL_NULL(own_look)

/// Puts a look on the body; it keeps its blood, languages, organ health, underwear and species stat bonuses.
/datum/action/cooldown/spell/mimicry/proc/wear_look(mob/living/carbon/human/body, datum/identity_snapshot/look)
	var/datum/language_holder/tongues = body.get_language_holder()
	var/list/known_languages = tongues.languages.Copy()
	var/sheet_gender = body.gender
	var/list/organ_health = record_organ_health(body)
	// The species swap deletes whatever underwear the body's var holds, so the var stays empty meanwhile.
	var/obj/item/clothing/undies/kept_underwear = body.underwear
	body.underwear = null
	// A species swap under this trait neither strips the body's species stat bonuses nor offers new ones.
	ADD_TRAIT(body, TRAIT_IDENTITY_SHIFTING, MIMICRY_TRAIT)
	addtimer(TRAIT_CALLBACK_REMOVE(body, TRAIT_IDENTITY_SHIFTING, MIMICRY_TRAIT), 15 SECONDS, TIMER_UNIQUE|TIMER_OVERRIDE)
	var/applied = look.apply(body, keep_blood = TRUE)
	if(!QDELETED(kept_underwear))
		body.underwear = kept_underwear
		body.update_inv_undie_bot()
	restore_organ_health(body, organ_health)
	if(!applied)
		return FALSE
	tongues.languages = known_languages
	// The new species gave the stat sheet of the old gender; move it to the worn gender.
	if(AGENDER in body.dna.species.species_traits)
		sheet_gender = PLURAL
	if(body.gender != sheet_gender)
		body.dna.species.on_gender_update(body, sheet_gender)
	return TRUE

/// Notes organ health, missing organs, brain traumas and stomach contents before the swap replaces every organ.
/datum/action/cooldown/spell/mimicry/proc/record_organ_health(mob/living/carbon/human/body)
	var/list/states = list()
	var/list/present = list()
	var/list/present_slots = list()
	for(var/obj/item/organ/organ as anything in body.internal_organs)
		if(!organ.slot)
			continue
		var/key = "[organ.slot]|[organ.side]"
		present[key] = TRUE
		present_slots[organ.slot] = TRUE
		if(!states[key])
			states[key] = list()
		states[key] += list(note_organ(organ))

	// A working organ slot of the body's own kind that holds nothing was emptied by a wound or a blade.
	var/list/removed_slots = list()
	var/datum/species/kind = body.dna.species
	for(var/slot in MIMICRY_WORKING_SLOTS)
		if(present_slots[slot] || !ispath(kind.organs[slot]) || (slot in kind.optional_organ_slots) || !kind.is_organ_slot_allowed(body, slot))
			continue
		var/organ_type = kind.organs[slot]
		var/obj/item/organ/probe = new organ_type()
		if(probe.get_availability(kind, body))
			removed_slots[slot] = TRUE
		qdel(probe)

	// Traumas leave the old brain before it is deleted, so they keep their state and say nothing.
	var/list/traumas = list()
	var/obj/item/organ/brain/brain = body.getorganslot(ORGAN_SLOT_BRAIN)
	if(istype(brain))
		for(var/datum/brain_trauma/trauma as anything in brain.traumas.Copy())
			brain.traumas -= trauma
			trauma.brain = null
			traumas += trauma

	// The stomach's contents leave with their holder, so nothing reacts or is swallowed twice.
	var/list/stomach_record
	var/obj/item/organ/stomach/stomach = body.getorganslot(ORGAN_SLOT_STOMACH)
	if(istype(stomach) && stomach.reagents)
		var/datum/reagents/contents = stomach.reagents
		stomach.reagents = null
		contents.my_atom = null
		stomach_record = list(contents, stomach.swallow_time, stomach.food_before_swallow, stomach.drink_before_swallow, stomach.swallow_effects, stomach.vomited_at)

	return list(
		"old_organs" = body.internal_organs.Copy(),
		"states" = states,
		"present" = present,
		"present_slots" = present_slots,
		"removed_slots" = removed_slots,
		"traumas" = traumas,
		"stomach" = stomach_record,
	)

/// One organ's health: damage, failure flags, infection, blood, scarring, wound effects, heartbeat and deafness.
/datum/action/cooldown/spell/mimicry/proc/note_organ(obj/item/organ/organ)
	var/modifier_total = 0
	for(var/source in organ.organ_efficiency_modification)
		modifier_total += organ.organ_efficiency_modification[source]
	// Scarring is how far the organ's own efficiency sits below optimal, wound effects aside.
	var/list/deficits = list()
	for(var/efficiency_slot in organ.organ_efficiency)
		var/base = organ.organ_efficiency[efficiency_slot] - (efficiency_slot == organ.slot ? modifier_total : 0)
		if(base < ORGAN_OPTIMAL_EFFICIENCY)
			deficits[efficiency_slot] = ORGAN_OPTIMAL_EFFICIENCY - base
	var/list/state = list(
		"damage" = organ.damage,
		"flags" = organ.organ_flags & MIMICRY_HEALTH_FLAGS,
		"germs" = organ.germ_level,
		"blood" = organ.current_blood,
		"failure" = organ.failure_time,
		"deficits" = deficits,
		"modifiers" = LAZYCOPY(organ.organ_efficiency_modification),
	)
	if(istype(organ, /obj/item/organ/heart))
		var/obj/item/organ/heart/heart = organ
		state["beating"] = heart.beating
	if(istype(organ, /obj/item/organ/ears))
		var/obj/item/organ/ears/ears = organ
		state["deafness"] = ears.temporary_deafness
	return state

/// Puts the noted health on the organs now in the body and takes out organs it lacked before.
/datum/action/cooldown/spell/mimicry/proc/restore_organ_health(mob/living/carbon/human/body, list/record)
	var/list/old_organs = record["old_organs"]
	var/list/states = record["states"]
	var/list/present = record["present"]
	var/list/present_slots = record["present_slots"]
	var/list/removed_slots = record["removed_slots"]
	var/static/list/working_slots = MIMICRY_WORKING_SLOTS
	for(var/obj/item/organ/organ as anything in body.internal_organs.Copy())
		if(!organ.slot)
			continue
		var/key = "[organ.slot]|[organ.side]"
		var/list/slot_states = states[key]
		if(length(slot_states))
			var/list/state = slot_states[1]
			slot_states.Cut(1, 2)
			set_organ_health(organ, state, organ in old_organs)
			continue
		if(organ in old_organs)
			continue
		if(!(organ.slot in working_slots))
			continue
		// A whole slot emptied before, or one side of a pair, stays empty.
		if(removed_slots[organ.slot] || (present_slots[organ.slot] && !present[key]))
			organ.Remove(body, TRUE)
			qdel(organ)

	var/list/traumas = record["traumas"]
	var/obj/item/organ/brain/brain = body.getorganslot(ORGAN_SLOT_BRAIN)
	for(var/datum/brain_trauma/trauma as anything in traumas)
		if(istype(brain))
			brain.traumas += trauma
			trauma.brain = brain
			continue
		trauma.on_lose(TRUE)
		trauma.owner = null
		qdel(trauma)

	var/list/stomach_record = record["stomach"]
	if(stomach_record)
		var/datum/reagents/contents = stomach_record[1]
		var/obj/item/organ/stomach/stomach = body.getorganslot(ORGAN_SLOT_STOMACH)
		if(istype(stomach))
			QDEL_NULL(stomach.reagents)
			stomach.reagents = contents
			contents.my_atom = stomach
			stomach.pending_food = contents.get_food_value()
			stomach.pending_drink = contents.get_drink_value()
			stomach.swallow_time = stomach_record[2]
			stomach.food_before_swallow = stomach_record[3]
			stomach.drink_before_swallow = stomach_record[4]
			stomach.swallow_effects = stomach_record[5]
			stomach.vomited_at = stomach_record[6]
		else
			qdel(contents)

	body.update_limb_efficiencies()
	body.update_eyes()
	body.update_sight()
	body.update_tint()

/// Sets one organ's health from a note, flags exactly as noted, without rolling new traumas or threshold messages.
/datum/action/cooldown/spell/mimicry/proc/set_organ_health(obj/item/organ/organ, list/state, survived)
	// An organ that outlived the swap still carries its scars and wound effects.
	if(!survived)
		var/list/deficits = state["deficits"]
		for(var/efficiency_slot in deficits)
			if(isnum(organ.organ_efficiency[efficiency_slot]))
				organ.organ_efficiency[efficiency_slot] = max(0, organ.organ_efficiency[efficiency_slot] - deficits[efficiency_slot])
		var/list/modifiers = state["modifiers"]
		if(isnum(organ.organ_efficiency[organ.slot]))
			for(var/source in modifiers)
				organ.apply_efficiency_modification(modifiers[source], organ.slot, source)
	organ.damage = min(state["damage"], organ.maxHealth)
	organ.prev_damage = organ.damage
	organ.organ_flags = (organ.organ_flags & ~MIMICRY_HEALTH_FLAGS) | state["flags"]
	organ.set_germ_level(state["germs"])
	organ.current_blood = min(state["blood"], organ.max_blood_storage)
	organ.failure_time = state["failure"]
	if(istype(organ, /obj/item/organ/heart) && state["beating"] == FALSE)
		var/obj/item/organ/heart/heart = organ
		heart.Stop()
	if(istype(organ, /obj/item/organ/ears) && isnum(state["deafness"]))
		var/obj/item/organ/ears/ears = organ
		if(ears.damage_multiplier)
			ears.adjust_temporary_deafness((state["deafness"] - ears.temporary_deafness) / ears.damage_multiplier)
	organ.consider_processing()

#undef MIMICRY_HEALTH_FLAGS
#undef MIMICRY_WORKING_SLOTS
#undef MIMICRY_TRAIT

