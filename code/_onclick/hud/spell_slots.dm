// Spell slot HUD: selector row, rest button and collapse toggle. State lives on mind.spell_slots.

#define SPELL_SLOT_ICON_MAX 4

/mob/living/carbon/human
	var/list/spell_slot_hud_buttons
	var/atom/movable/screen/spell_rest_hud/short_rest_hud_button
	var/atom/movable/screen/spell_slots_toggle_hud/spell_slots_toggle_hud_button

/mob/living/carbon/human/proc/get_spell_slots()
	RETURN_TYPE(/datum/spell_slots)
	return mind?.spell_slots

/// Rest entry point for the HUD button.
/mob/living/carbon/human/proc/use_spell_rest(silent = FALSE)
	var/datum/spell_slots/slots = get_spell_slots()
	if(!slots)
		return FALSE
	return slots.use_rest(silent)

/mob/living/carbon/human/proc/grant_spell_slot_hud()
	if(!client || !get_spell_slots())
		return FALSE
	grant_spell_slots_toggle_hud()
	grant_spell_rest_hud()
	grant_spell_slot_buttons()
	apply_spell_slot_hud_visibility()
	return TRUE

/mob/living/carbon/human/proc/grant_spell_slot_buttons()
	if(!client)
		return FALSE
	if(!spell_slot_hud_buttons)
		spell_slot_hud_buttons = list()
	for(var/level in SPELL_SLOT_MINOR to SPELL_SLOT_MAX)
		var/already_has_button = FALSE
		for(var/atom/movable/screen/spell_slot_hud/existing_button in spell_slot_hud_buttons)
			if(existing_button.slot_level == level)
				already_has_button = TRUE
				break
		if(already_has_button)
			continue
		var/atom/movable/screen/spell_slot_hud/button = new
		button.owner_mob = src
		button.slot_level = level
		button.screen_loc = get_spell_slot_screen_loc(level)
		spell_slot_hud_buttons += button
		client.screen += button
	update_spell_slot_hud()
	return TRUE

/mob/living/carbon/human/proc/grant_spell_rest_hud()
	if(!client)
		return FALSE
	if(short_rest_hud_button)
		short_rest_hud_button.refresh_rest_hud()
		return short_rest_hud_button
	var/atom/movable/screen/spell_rest_hud/button = new
	button.owner_mob = src
	button.screen_loc = get_spell_rest_screen_loc()
	short_rest_hud_button = button
	client.screen += button
	update_spell_slot_hud()
	return button

/mob/living/carbon/human/proc/grant_spell_slots_toggle_hud()
	if(!client)
		return FALSE
	if(spell_slots_toggle_hud_button)
		spell_slots_toggle_hud_button.refresh_toggle_hud()
		return spell_slots_toggle_hud_button
	var/atom/movable/screen/spell_slots_toggle_hud/button = new
	button.owner_mob = src
	button.screen_loc = get_spell_slots_toggle_screen_loc()
	spell_slots_toggle_hud_button = button
	client.screen += button
	update_spell_slot_hud()
	return button

/mob/living/carbon/human/proc/toggle_spell_slot_hud()
	var/datum/spell_slots/slots = get_spell_slots()
	if(!slots)
		return FALSE
	slots.hud_collapsed = !slots.hud_collapsed
	if(!spell_slots_toggle_hud_button)
		grant_spell_slots_toggle_hud()
	apply_spell_slot_hud_visibility()
	update_spell_slot_hud()
	return TRUE

/mob/living/carbon/human/proc/apply_spell_slot_hud_visibility()
	if(!client)
		return FALSE
	var/datum/spell_slots/slots = get_spell_slots()
	var/hud_hidden = hud_used?.hud_version == HUD_STYLE_NOHUD
	var/collapsed = slots?.hud_collapsed
	if(spell_slot_hud_buttons)
		for(var/atom/movable/screen/spell_slot_hud/button as anything in spell_slot_hud_buttons)
			if(hud_hidden || collapsed || button.hidden_by_pact())
				client.screen -= button
			else if(!(button in client.screen))
				client.screen += button
	if(short_rest_hud_button)
		if(hud_hidden || collapsed)
			client.screen -= short_rest_hud_button
		else if(!(short_rest_hud_button in client.screen))
			client.screen += short_rest_hud_button
	if(spell_slots_toggle_hud_button)
		if(hud_hidden)
			client.screen -= spell_slots_toggle_hud_button
		else if(!(spell_slots_toggle_hud_button in client.screen))
			client.screen += spell_slots_toggle_hud_button
	return TRUE

/mob/living/carbon/human/proc/remove_spell_slot_hud()
	if(spell_slot_hud_buttons)
		for(var/atom/movable/screen/spell_slot_hud/button as anything in spell_slot_hud_buttons)
			client?.screen -= button
			qdel(button)
		spell_slot_hud_buttons = null
	if(short_rest_hud_button)
		client?.screen -= short_rest_hud_button
		QDEL_NULL(short_rest_hud_button)
	if(spell_slots_toggle_hud_button)
		client?.screen -= spell_slots_toggle_hud_button
		QDEL_NULL(spell_slots_toggle_hud_button)

/mob/living/carbon/human/proc/update_spell_slot_hud()
	for(var/atom/movable/screen/spell_slot_hud/button as anything in spell_slot_hud_buttons)
		button.refresh_slot_hud()
	short_rest_hud_button?.refresh_rest_hud()
	spell_slots_toggle_hud_button?.refresh_toggle_hud()
	// A pact level change swaps which numbered button is shown.
	apply_spell_slot_hud_visibility()

/proc/get_spell_slot_icon_state(level, charges)
	level = clamp(round(level), SPELL_SLOT_MIN, SPELL_SLOT_MAX)
	charges = clamp(round(charges), 0, SPELL_SLOT_ICON_MAX)
	return "dnd_slot_[level]_[charges]"

/proc/get_spell_rest_icon_state(charges)
	// The sprites stop at two; maptext shows the real count.
	charges = clamp(round(charges), 0, SHORT_REST_BASE_CHARGES)
	return "dnd_short_rest_[charges]"

/proc/get_spell_slot_screen_loc(level)
	switch(level)
		if(SPELL_SLOT_MINOR)
			return "CENTER-4,SOUTH+2"
		if(1)
			return "CENTER-1,SOUTH+2"
		if(2)
			return "CENTER,SOUTH+2"
		if(3)
			return "CENTER+1,SOUTH+2"
		if(4)
			return "CENTER+2,SOUTH+2"
		if(5)
			return "CENTER+3,SOUTH+2"
	return "CENTER+1,SOUTH+2"

/proc/get_spell_rest_screen_loc()
	return "CENTER-2,SOUTH+2"

/proc/get_spell_slots_toggle_screen_loc()
	return "CENTER-3,SOUTH+2"

/atom/movable/screen/spell_slot_hud
	name = "Spell Slot"
	desc = "Arms a spell slot level for the next cast."
	icon = 'icons/mob/actions/dnd_spell_slots.dmi'
	icon_state = "dnd_slot_1_0"
	mouse_opacity = MOUSE_OPACITY_ICON
	var/slot_level = 1
	var/mob/living/carbon/human/owner_mob

/atom/movable/screen/spell_slot_hud/Destroy()
	owner_mob = null
	return ..()

/atom/movable/screen/spell_slot_hud/proc/refresh_slot_hud()
	var/datum/spell_slots/slots = owner_mob?.get_spell_slots()
	if(!slots)
		icon_state = get_spell_slot_icon_state(slot_level, 0)
		return FALSE
	// MIN lights while the switch is on; a numbered level lights while it is armed for the next cast.
	var/selected = slot_level == SPELL_SLOT_MINOR ? slots.minor_mode : (slots.get_armed_level() == slot_level)
	color = selected ? "#ffe080" : "#ffffff"
	if(slot_level == SPELL_SLOT_MINOR)
		icon_state = "dnd_slot_1_0"
		maptext = "<span class='maptext'>MIN</span>"
		var/datum/devotion/faith = owner_mob.cleric
		if(faith)
			name = "[selected ? "On: " : ""]Hold Back (Minor Forms, Devotion)"
			desc = "A switch. While on, spells with a minor form cast it and spend no slot: minor miracles draw devotion ([faith.devotion]/[faith.max_devotion]), other minor forms cost a little stamina. Slot-only spells still take a slot."
		else
			name = "[selected ? "On: " : ""]Hold Back (Minor Forms)"
			desc = "A switch. While on, spells with a minor form cast it for a little stamina and spend no slot. Healing, summons and other slot-only spells still take a slot."
		return TRUE
	var/current = slots.get_current(slot_level)
	var/maximum = slots.get_max(slot_level)
	icon_state = get_spell_slot_icon_state(slot_level, current)
	// Pact casters see only the pact tier, moved to the first tier position.
	if(slots.get_pact_level())
		screen_loc = get_spell_slot_screen_loc(SPELL_SLOT_MIN)
		alpha = 255
		name = "Level [slot_level] Pact Slots ([current]/[maximum])"
		desc = "All my pact slots are level [slot_level]. A short rest refills them all. A higher slot takes longer to charge: a fifth more for each level above the first, up to a half more. Charges: [current]/[maximum]."
		return TRUE
	screen_loc = get_spell_slot_screen_loc(slot_level)
	alpha = maximum > 0 ? 255 : 110
	name = "[selected ? "Next cast: " : ""]Level [slot_level] Spell Slot ([current]/[maximum])"
	desc = "A spell takes the lowest slot that fits. Click to cast my next spell from a level [slot_level] slot instead; click again to put it away. A higher slot takes longer to charge: a fifth more for each level above the first. Charges: [current]/[maximum]."
	return TRUE

/// Pact casters show only the pact level and MIN. Non-casters show only a level they hold a slot of.
/atom/movable/screen/spell_slot_hud/proc/hidden_by_pact()
	var/datum/spell_slots/slots = owner_mob?.get_spell_slots()
	if(!slots)
		return FALSE
	if(slots.archetype == CASTER_NONE)
		return slot_level == SPELL_SLOT_MINOR || slots.get_max(slot_level) <= 0
	if(slot_level == SPELL_SLOT_MINOR)
		return FALSE
	var/pact_level = slots.get_pact_level()
	return pact_level && slot_level != pact_level

/atom/movable/screen/spell_slot_hud/Click(location, control, params)
	. = ..()
	// The parent answers FALSE when the click only read the button.
	if(. == FALSE || QDELETED(owner_mob) || usr != owner_mob)
		return
	var/datum/spell_slots/slots = owner_mob.get_spell_slots()
	if(!slots)
		return
	if(slot_level == SPELL_SLOT_MINOR)
		slots.set_minor_mode(!slots.minor_mode)
	else
		slots.arm_level(slot_level)

/atom/movable/screen/spell_rest_hud
	name = "Short Rest"
	desc = "Sit or lie down and click for a short rest. Sleep takes a waiting long rest."
	icon = 'icons/mob/actions/dnd_spell_slots.dmi'
	icon_state = "dnd_short_rest_2"
	mouse_opacity = MOUSE_OPACITY_ICON
	var/mob/living/carbon/human/owner_mob

/atom/movable/screen/spell_rest_hud/Destroy()
	owner_mob = null
	return ..()

/atom/movable/screen/spell_rest_hud/proc/refresh_rest_hud()
	var/datum/spell_slots/slots = owner_mob?.get_spell_slots()
	if(!slots)
		icon_state = "dnd_short_rest_0"
		return FALSE
	var/current = slots.get_short_rest_current()
	var/maximum = slots.get_short_rest_max()
	var/unlimited = slots.has_unlimited_short_rests()
	var/pact_wait = slots.pact_rest_ready_in()
	var/shown_charges = current
	var/charges_text = "[current]/[maximum]"
	if(unlimited)
		shown_charges = pact_wait > 0 ? 0 : SHORT_REST_BASE_CHARGES
		charges_text = pact_wait > 0 ? "wait" : "ready"
	icon_state = get_spell_rest_icon_state(shown_charges)
	maptext = "<span class='maptext'>[charges_text]</span>"
	name = "[slots.rest_in_progress ? "Resting" : "Short Rest"] ([charges_text])"
	var/long_rest_text = "No long rest is waiting; the next comes with nightfall or when half of my spell slots are spent."
	var/weary_wait = max(slots.weary_gap_ends - world.time, 0)
	if(weary_wait > 0)
		long_rest_text += " Weariness can bring one again in [DisplayTimeText(weary_wait)]."
	if(slots.long_rest_ready)
		long_rest_text = slots.takes_long_rest_awake(owner_mob) ? "A long rest is waiting. I cannot sleep, so this rest takes it." : "A long rest is waiting for my next sleep."
		long_rest_text += " [slots.describe_long_rest(owner_mob)]"
	var/feature_text = ""
	for(var/id in slots.features)
		feature_text += " [capitalize(replacetext(id, "_", " "))]: [slots.get_feature_charges(id)]/[slots.get_feature_max(id)]."
	var/datum/devotion/faith = owner_mob.cleric
	if(faith)
		feature_text += " Devotion: [faith.devotion]/[faith.max_devotion], half back on a short rest; the long rest returns it as it returns slots."
	var/recovery_text = "recovering [SHORT_REST_BUDGET_ROUGH] to [SHORT_REST_BUDGET_FINE] spell levels by how well I rest: an armed level first, then the lowest."
	if(slots.archetype == CASTER_PACT)
		recovery_text = "which refills all pact slots."
	else if(slots.archetype == CASTER_NONE)
		recovery_text = "which restores my rest-bound powers."
	var/charges_desc = "Charges: [current]/[maximum]."
	if(unlimited)
		charges_desc = pact_wait > 0 ? "I can rest for my pact slots again in [DisplayTimeText(pact_wait)]." : "A pact rest is ready; the next comes [DisplayTimeText(PACT_REST_COOLDOWN_FINE)] to [DisplayTimeText(PACT_REST_COOLDOWN_ROUGH)] after it, sooner the better I rest."
	desc = "Sit or lie down and click to rest for [DisplayTimeText(owner_mob.get_rest_duration())], [recovery_text] I may eat, drink and talk; moving away, getting up, damage, attacks and casting interrupt it. [slots.describe_rest_now(owner_mob)] [charges_desc] [long_rest_text][feature_text]"
	return TRUE

/// Food, the seat, the roof and nearby fires change without a slot update, so the text is rebuilt when read.
/atom/movable/screen/spell_rest_hud/examine_ui(mob/user)
	refresh_rest_hud()
	return ..()

/atom/movable/screen/spell_rest_hud/Click(location, control, params)
	. = ..()
	// The parent answers FALSE when the click only read the button.
	if(. == FALSE || QDELETED(owner_mob) || usr != owner_mob)
		return
	INVOKE_ASYNC(owner_mob, TYPE_PROC_REF(/mob/living/carbon/human, use_spell_rest))

/atom/movable/screen/spell_slots_toggle_hud
	name = "Toggle Spell Slots"
	desc = "Hide or show the spell slot HUD."
	icon = 'icons/mob/actions/dnd_spell_slots.dmi'
	icon_state = "dnd_slots_open"
	mouse_opacity = MOUSE_OPACITY_ICON
	var/mob/living/carbon/human/owner_mob

/atom/movable/screen/spell_slots_toggle_hud/Destroy()
	owner_mob = null
	return ..()

/atom/movable/screen/spell_slots_toggle_hud/proc/refresh_toggle_hud()
	var/datum/spell_slots/slots = owner_mob?.get_spell_slots()
	if(!slots)
		icon_state = "dnd_slots_closed"
		return FALSE
	if(slots.hud_collapsed)
		icon_state = "dnd_slots_closed"
		name = "Show Spell Slots"
		desc = "Show the spell slot HUD."
	else
		icon_state = "dnd_slots_open"
		name = "Hide Spell Slots"
		desc = "Hide the spell slot HUD."
	return TRUE

/atom/movable/screen/spell_slots_toggle_hud/Click(location, control, params)
	. = ..()
	// The parent answers FALSE when the click only read the button.
	if(. == FALSE || QDELETED(owner_mob) || usr != owner_mob)
		return
	owner_mob.toggle_spell_slot_hud()

#undef SPELL_SLOT_ICON_MAX
