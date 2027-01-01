/datum/preferences
	/// Moved place of the spell slot column's first cell, as "x,y" in tiles; null is the default place.
	var/spell_slot_hud_vertical_place
	/// The same for the spell slot row.
	var/spell_slot_hud_horizontal_place

/// Tile numbers, then pixels, from "x,y" or "x:pixel,y:pixel"; null for other text. Missing pixels are null.
/proc/parse_screen_tiles(screen_loc)
	var/static/regex/tiles = regex(@"^(-?\d+)(?::([^,]*))?,(-?\d+)(?::(.*))?$")
	if(!istext(screen_loc) || !tiles.Find(screen_loc))
		return null
	return list(text2num(tiles.group[1]), text2num(tiles.group[3]), text2num(tiles.group[2]), text2num(tiles.group[4]))

/// A saved place as it was, or null when it cannot be read.
/proc/sanitize_spell_slot_hud_place(place)
	return parse_screen_tiles(place) ? place : null

/datum/preferences/proc/get_spell_slot_hud_place(vertical)
	return vertical ? spell_slot_hud_vertical_place : spell_slot_hud_horizontal_place

/datum/preferences/proc/set_spell_slot_hud_place(vertical, place)
	if(vertical)
		spell_slot_hud_vertical_place = place
	else
		spell_slot_hud_horizontal_place = place

/datum/preference/toggle/spell_slots_vertical
	savefile_key = "spell_slots_vertical"
	savefile_identifier = PREF_PLAYER
	toggles_menu_category = "Interface"
	toggles_menu_name = "Vertical spell slots"
	toggles_menu_desc = "Stack the spell slot buttons in a column. Off: lay them out in a row."
	category = "ui"
	can_randomize = FALSE
	should_update_preview = FALSE
	default_value = TRUE

/datum/preference/toggle/spell_slots_vertical/apply_to_client_updated(client/player, value)
	. = ..()
	var/mob/living/carbon/human/caster = player?.mob
	if(istype(caster))
		caster.place_spell_slot_hud()
