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
	spell_slots_toggle_hud_button = button
	RegisterSignal(src, COMSIG_MOB_CLIENT_CHANGE_VIEW, PROC_REF(on_spell_slot_hud_view_change))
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
	place_spell_slot_hud()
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
		UnregisterSignal(src, COMSIG_MOB_CLIENT_CHANGE_VIEW)
		client?.screen -= spell_slots_toggle_hud_button
		QDEL_NULL(spell_slots_toggle_hud_button)
	sync_party_hud_shift()

/mob/living/carbon/human/proc/update_spell_slot_hud()
	for(var/atom/movable/screen/spell_slot_hud/button as anything in spell_slot_hud_buttons)
		button.refresh_slot_hud()
	short_rest_hud_button?.refresh_rest_hud()
	spell_slots_toggle_hud_button?.refresh_toggle_hud()
	// A pact level change swaps which numbered button is shown.
	apply_spell_slot_hud_visibility()

/mob/living/carbon/human/proc/get_spell_slot_hud_prefs()
	RETURN_TYPE(/datum/preferences)
	return client?.prefs

/mob/living/carbon/human/proc/get_spell_slot_hud_view()
	return client?.view || world.view

/// TRUE for a column, FALSE for a row.
/mob/living/carbon/human/proc/is_spell_slot_hud_vertical()
	var/datum/preferences/prefs = get_spell_slot_hud_prefs()
	return prefs ? prefs.read_preference(/datum/preference/toggle/spell_slots_vertical) : TRUE

/// Place of the bar's first cell: the saved one, kept on screen, or the default.
/mob/living/carbon/human/proc/get_spell_slot_hud_first_cell(vertical)
	var/datum/preferences/prefs = get_spell_slot_hud_prefs()
	var/list/tiles = parse_screen_tiles(prefs?.get_spell_slot_hud_place(vertical))
	if(!tiles)
		return vertical ? ui_spell_slots_vertical : ui_spell_slots_horizontal
	return clamp_spell_slot_hud_place(tiles[1], tiles[2], vertical, get_spell_slot_hud_view())

/// Place of one cell of the bar. A column runs down in small steps, a row runs right in tiles.
/mob/living/carbon/human/proc/get_spell_slot_hud_cell_loc(first_cell, vertical, cell)
	if(!vertical)
		return shift_screen_loc(first_cell, cell, 0)
	var/list/axes = splittext(first_cell, ",")
	return "[axes[1]],[shift_screen_axis_pixels(axes[2], -cell * SPELL_SLOT_COLUMN_STEP)]"

/// Puts every button of the bar in its cell, at the size of the bar's orientation.
/mob/living/carbon/human/proc/place_spell_slot_hud()
	var/vertical = is_spell_slot_hud_vertical()
	var/first_cell = get_spell_slot_hud_first_cell(vertical)
	for(var/atom/movable/screen/spell_slot_hud/button as anything in spell_slot_hud_buttons)
		button.screen_loc = get_spell_slot_hud_cell_loc(first_cell, vertical, button.get_hud_cell())
		button.set_small(vertical)
	short_rest_hud_button?.screen_loc = get_spell_slot_hud_cell_loc(first_cell, vertical, SPELL_SLOT_CELL_REST)
	short_rest_hud_button?.set_small(vertical)
	spell_slots_toggle_hud_button?.screen_loc = get_spell_slot_hud_cell_loc(first_cell, vertical, SPELL_SLOT_CELL_TOGGLE)
	spell_slots_toggle_hud_button?.set_small(vertical)
	sync_party_hud_shift()

/// A slot column on the party list's tiles pushes the list just past the column's left side.
/mob/living/carbon/human/get_party_hud_shift()
	if(!spell_slots_toggle_hud_button || !is_spell_slot_hud_vertical())
		return 0
	// A default column holds no tile numbers and stands on the last one.
	var/list/tiles = parse_screen_tiles(get_spell_slot_hud_first_cell(TRUE))
	if(!tiles)
		return 1
	var/list/view_size = getviewsize(get_spell_slot_hud_view())
	var/columns_from_edge = view_size[1] - tiles[1] + 1
	return columns_from_edge <= PARTY_HUD_COLUMNS ? columns_from_edge : 0

/// Keeps a moved bar on screen when the view shrinks.
/mob/living/carbon/human/proc/on_spell_slot_hud_view_change(datum/source)
	SIGNAL_HANDLER

	place_spell_slot_hud()

/// Moves the bar so the hide button lands on a mouse screen-loc, to the nearest tile, and saves the place.
/mob/living/carbon/human/proc/move_spell_slot_hud(drop_loc)
	var/datum/preferences/prefs = get_spell_slot_hud_prefs()
	var/list/tiles = parse_screen_tiles(drop_loc)
	if(!prefs || !tiles)
		return FALSE
	var/view = get_spell_slot_hud_view()
	var/list/view_size = getviewsize(view)
	// Tiles outside the view belong to the panel beside the map.
	if(!ISINRANGE(tiles[1], 1, view_size[1]) || !ISINRANGE(tiles[2], 1, view_size[2]))
		return FALSE
	var/vertical = is_spell_slot_hud_vertical()
	var/first_x = tiles[1]
	var/first_y = tiles[2]
	if(vertical)
		// Pixels from the middle of the cursor's tile up to the middle of the first cell.
		var/rise = (isnum(tiles[4]) ? tiles[4] - 16 : 0) + SPELL_SLOT_CELL_TOGGLE * SPELL_SLOT_COLUMN_STEP
		first_y += round(rise / 32, 1)
	else
		first_x -= SPELL_SLOT_CELL_TOGGLE
	prefs.set_spell_slot_hud_place(vertical, clamp_spell_slot_hud_place(first_x, first_y, vertical, view))
	place_spell_slot_hud()
	prefs.save_preferences()
	return TRUE

/// Switches the bar between a column and a row, and saves the choice.
/mob/living/carbon/human/proc/turn_spell_slot_hud()
	var/datum/preferences/prefs = get_spell_slot_hud_prefs()
	if(!prefs?.toggle_preference(/datum/preference/toggle/spell_slots_vertical))
		return FALSE
	place_spell_slot_hud()
	prefs.save_preferences()
	return TRUE

/// Returns the bar to the default place of its current orientation.
/mob/living/carbon/human/proc/reset_spell_slot_hud_place()
	var/datum/preferences/prefs = get_spell_slot_hud_prefs()
	if(!prefs)
		return FALSE
	prefs.set_spell_slot_hud_place(is_spell_slot_hud_vertical(), null)
	place_spell_slot_hud()
	prefs.save_preferences()
	return TRUE

/// Place nearest to these tiles for the bar's first cell that keeps every cell in the view.
/proc/clamp_spell_slot_hud_place(x, y, vertical, view)
	var/list/view_size = getviewsize(view)
	if(vertical)
		// Whole tiles the last cell hangs below the first one's tile.
		var/drop = CEILING((SPELL_SLOT_HUD_CELLS - 1) * SPELL_SLOT_COLUMN_STEP / 32, 1)
		x = clamp(x, 1, view_size[1])
		y = clamp(y, min(drop + 1, view_size[2]), view_size[2])
	else
		x = clamp(x, 1, max(view_size[1] - SPELL_SLOT_HUD_CELLS + 1, 1))
		y = clamp(y, 1, view_size[2])
	return "[x],[y]"

/// Moves a screen_loc by whole tiles and keeps its anchors and pixel offsets.
/proc/shift_screen_loc(screen_loc, tiles_x, tiles_y)
	var/list/axes = splittext(screen_loc, ",")
	return "[shift_screen_axis(axes[1], tiles_x)],[shift_screen_axis(axes[2], tiles_y)]"

/proc/shift_screen_axis(axis, tiles)
	var/list/parts = splittext(axis, ":")
	var/offset_text = cut_relative_direction(parts[1])
	var/anchor = copytext(parts[1], 1, length(parts[1]) - length(offset_text) + 1)
	var/offset = (text2num(offset_text) || 0) + tiles
	if(!anchor)
		parts[1] = "[offset]"
	else if(!offset)
		parts[1] = anchor
	else
		parts[1] = "[anchor][offset > 0 ? "+" : ""][offset]"
	return jointext(parts, ":")

/proc/shift_screen_axis_pixels(axis, pixels)
	var/list/parts = splittext(axis, ":")
	if(length(parts) > 1)
		pixels += text2num(parts[2])
	return pixels ? "[parts[1]]:[pixels]" : parts[1]

/proc/get_spell_slot_icon_state(level, charges)
	level = clamp(round(level), SPELL_SLOT_MIN, SPELL_SLOT_MAX)
	charges = clamp(round(charges), 0, SPELL_SLOT_ICON_MAX)
	return "dnd_slot_[level]_[charges]"

/proc/get_spell_rest_icon_state(charges)
	// The sprites stop at two; the label shows the real count.
	charges = clamp(round(charges), 0, SHORT_REST_BASE_CHARGES)
	return "dnd_short_rest_[charges]"

/// What the bar's buttons share: their owner, their size and their label.
/atom/movable/screen/spell_slot_button
	icon = 'icons/mob/actions/dnd_spell_slots.dmi'
	mouse_opacity = MOUSE_OPACITY_ICON
	var/mob/living/carbon/human/owner_mob
	/// TRUE while drawn at the column's size.
	var/is_small = FALSE
	var/label_text

/atom/movable/screen/spell_slot_button/Destroy()
	owner_mob = null
	return ..()

/// Draws the button at the column's size or at full size.
/atom/movable/screen/spell_slot_button/proc/set_small(new_small)
	if(is_small == new_small)
		return
	is_small = new_small
	if(is_small)
		transform = matrix(SPELL_SLOT_COLUMN_SCALE, 0, 0, 0, SPELL_SLOT_COLUMN_SCALE, 0)
		// Nearest-pixel sampling would drop whole lines of the sprite at two thirds.
		appearance_flags &= ~PIXEL_SCALE
	else
		transform = null
		appearance_flags |= PIXEL_SCALE
	draw_label()

/atom/movable/screen/spell_slot_button/proc/set_label(new_label)
	if(label_text == new_label)
		return
	label_text = new_label
	draw_label()

/// A small button carries its label on an overlay, which does not shrink with the button.
/atom/movable/screen/spell_slot_button/proc/draw_label()
	cut_overlays()
	maptext = null
	if(!label_text)
		return
	if(!is_small)
		maptext = "<span class='maptext'>[label_text]</span>"
		return
	var/mutable_appearance/label = mutable_appearance(appearance_flags = RESET_TRANSFORM)
	label.maptext = "<span class='maptext' style='font-size: 6pt'>[label_text]</span>"
	label.maptext_x = SPELL_SLOT_COLUMN_INSET
	label.maptext_y = SPELL_SLOT_COLUMN_INSET
	// The box ends at the tile's edge, so the label never leaves the map.
	label.maptext_width = 32 - SPELL_SLOT_COLUMN_INSET
	label.maptext_height = 32 - SPELL_SLOT_COLUMN_INSET
	add_overlay(label)

/atom/movable/screen/spell_slot_hud
	parent_type = /atom/movable/screen/spell_slot_button
	name = "Spell Slot"
	desc = "Arms a spell slot level for the next cast."
	icon_state = "dnd_slot_1_0"
	var/slot_level = 1

/// Cell of the bar this button sits in. The one level a pact caster sees takes the first level's cell.
/atom/movable/screen/spell_slot_hud/proc/get_hud_cell()
	if(slot_level == SPELL_SLOT_MINOR)
		return SPELL_SLOT_CELL_MINOR
	var/datum/spell_slots/slots = owner_mob?.get_spell_slots()
	if(slots?.get_pact_level())
		return SPELL_SLOT_CELL_FIRST_LEVEL
	return SPELL_SLOT_CELL_FIRST_LEVEL + slot_level - SPELL_SLOT_MIN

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
		set_label("MIN")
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
	if(slots.get_pact_level())
		alpha = 255
		name = "Level [slot_level] Pact Slots ([current]/[maximum])"
		desc = "All my pact slots are level [slot_level]. A short rest refills them all. A higher slot takes longer to charge: a fifth more for each level above the first, up to a half more. Charges: [current]/[maximum]."
		return TRUE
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
	parent_type = /atom/movable/screen/spell_slot_button
	name = "Short Rest"
	desc = "Sit or lie down and click for a short rest. Sleep takes a waiting long rest."
	icon_state = "dnd_short_rest_2"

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
	set_label(charges_text)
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
	parent_type = /atom/movable/screen/spell_slot_button
	name = "Toggle Spell Slots"
	desc = "Hide or show the spell slots. Drag to move them, alt-click to turn them, ctrl-click to put them back."
	icon_state = "dnd_slots_open"
	// The drawn arrow is small, so the whole square takes clicks and drags.
	mouse_opacity = MOUSE_OPACITY_OPAQUE
	mouse_drag_pointer = 'icons/effects/mousemice/screen_drag.dmi'

/atom/movable/screen/spell_slots_toggle_hud/proc/refresh_toggle_hud()
	var/datum/spell_slots/slots = owner_mob?.get_spell_slots()
	if(!slots)
		icon_state = "dnd_slots_closed"
		return FALSE
	if(slots.hud_collapsed)
		icon_state = "dnd_slots_closed"
		name = "Show Spell Slots"
		desc = "Show the spell slots. Drag to move them, alt-click to turn them, ctrl-click to put them back."
	else
		icon_state = "dnd_slots_open"
		name = "Hide Spell Slots"
		desc = "Hide the spell slots. Drag to move them, alt-click to turn them, ctrl-click to put them back."
	return TRUE

/atom/movable/screen/spell_slots_toggle_hud/Click(location, control, params)
	. = ..()
	// The parent answers FALSE when the click only read the button.
	if(. == FALSE || QDELETED(owner_mob) || usr != owner_mob)
		return
	var/list/modifiers = params2list(params)
	if(LAZYACCESS(modifiers, ALT_CLICKED))
		owner_mob.turn_spell_slot_hud()
	else if(LAZYACCESS(modifiers, CTRL_CLICKED))
		owner_mob.reset_spell_slot_hud_place()
	else
		owner_mob.toggle_spell_slot_hud()

/// Dropping this button on the map moves the whole bar.
/atom/movable/screen/spell_slots_toggle_hud/MouseDrop(atom/over_object, src_location, over_location, src_control, over_control, params)
	if(!over_object || over_object == src || QDELETED(owner_mob) || usr != owner_mob)
		return
	var/list/modifiers = params2list(params)
	owner_mob.move_spell_slot_hud(LAZYACCESS(modifiers, SCREEN_LOC))

#undef SPELL_SLOT_ICON_MAX
