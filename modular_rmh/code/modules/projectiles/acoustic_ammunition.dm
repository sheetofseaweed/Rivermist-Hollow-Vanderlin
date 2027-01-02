/*
 * Ammunition-owned acoustic soundbanks.
 *
 * The puffer uses a dedicated casing subtype so its blackpowder report can
 * own a reflection bank without assigning that bank to the airgun. Both
 * weapons previously shared /obj/item/ammo_casing/caseless/bullet.
 * Projectile type and projectile behavior remain unchanged.
 */

/datum/acoustic_soundbank/musket_ball
	room_tails = list(
		// Semantic aliases used by the default and legacy room profiles.
		"middle" = 'modular_rmh/sound/soundtails/tail_indoors_small_close_06.ogg',
		"dull" = 'modular_rmh/sound/soundtails/tail_indoors_small_close_06.ogg',
		"tunnel" = 'modular_rmh/sound/soundtails/tail_indoors_large_close_01.ogg',
		"reflection_sniper" = 'modular_rmh/sound/soundtails/reflection_sniper_02.ogg',
		"indoors_small_close" = 'modular_rmh/sound/soundtails/tail_indoors_small_close_06.ogg',
		"indoors_large_close" = 'modular_rmh/sound/soundtails/tail_indoors_large_close_01.ogg',
		"urban_city_close" = 'modular_rmh/sound/soundtails/tail_urban_city_close_01.ogg',
		"urban_town_mid" = 'modular_rmh/sound/soundtails/tail_urban_town_mid_04.ogg',
		"noise_field_mid_end" = 'modular_rmh/sound/soundtails/noise_field_mid_end_02.ogg',
	)
	tail_volume = 60
	tail_report_volume_multiplier = 1.50
	tail_range = 0
	tail_acoustic_profile = /datum/acoustic_event_profile/weapon_tail


/// The cannon is not an /obj/item/gun, so its powder report is weapon-owned
/// instead of being attached to a casing. It still uses the same room-tail
/// assets and propagation profile as the ammunition-owned firearm banks.
/datum/acoustic_soundbank/cannon_report
	room_tails = list(
		"middle" = 'modular_rmh/sound/soundtails/tail_indoors_large_close_01.ogg',
		"dull" = 'modular_rmh/sound/soundtails/tail_indoors_large_close_01.ogg',
		"tunnel" = 'modular_rmh/sound/soundtails/tail_indoors_large_close_01.ogg',
		"reflection_sniper" = 'modular_rmh/sound/soundtails/reflection_sniper_02.ogg',
		"indoors_small_close" = 'modular_rmh/sound/soundtails/tail_indoors_large_close_01.ogg',
		"indoors_large_close" = 'modular_rmh/sound/soundtails/tail_indoors_large_close_01.ogg',
		"urban_city_close" = 'modular_rmh/sound/soundtails/tail_urban_city_close_01.ogg',
		"urban_town_mid" = 'modular_rmh/sound/soundtails/tail_urban_town_mid_04.ogg',
		"noise_field_mid_end" = 'modular_rmh/sound/soundtails/noise_field_mid_end_02.ogg',
	)
	tail_volume = 90
	tail_report_volume_multiplier = 1.50
	tail_range = 0
	tail_acoustic_profile = /datum/acoustic_event_profile/weapon_tail


/// Blackpowder lead ball used by the puffer. Owns the puffer's acoustic tail bank.
/obj/item/ammo_casing/caseless/bullet/musket
	projectile_type = /obj/projectile/bullet/reusable/bullet
	acoustic_soundbank = /datum/acoustic_soundbank/musket_ball
	acoustic_soundbank_suppressed = null


// Standard musket magazines manufacture the bank-owning casing. The puffer
// continues to use the upstream /shot/musk magazine type; no acoustic-specific
// magazine is required.
/obj/item/ammo_box/magazine/internal/shot/musk
	ammo_type = /obj/item/ammo_casing/caseless/bullet/musket

/// Preserve the original musket magazine's same-caliber loading behavior.
/// Generic lead balls are valid musket ammunition; normalize their acoustic
/// bank when they enter the powder magazine instead of rejecting them.
/obj/item/ammo_box/magazine/internal/shot/musk/give_round(obj/item/ammo_casing/R, replace_spent = 0)
	if(!R || (caliber && R.caliber != caliber) || (!caliber && R.type != ammo_type))
		var/datum/acoustic_system/acoustics = GLOB.acoustic_system
		if(acoustics)
			acoustics.m2_musket_mag_rejected_casings++
			acoustics.m2_last_musket_mag_rejection = R ? "[R.type]" : "null"
		return FALSE

	var/accepted = ..()
	if(accepted && !istype(R, /obj/item/ammo_casing/caseless/bullet/musket))
		R.acoustic_soundbank = /datum/acoustic_soundbank/musket_ball
		R.acoustic_soundbank_suppressed = null
	return accepted

/obj/item/ammo_box/magazine/internal/shot/musk/loaded
	ammo_type = /obj/item/ammo_casing/caseless/bullet/musket
	start_empty = FALSE


// These ammunition families are not blackpowder firearm ammunition and
// intentionally do not inherit a soundbank from another ammunition family.
/obj/item/ammo_casing/caseless/bolt
	acoustic_soundbank = null
	acoustic_soundbank_suppressed = null

/obj/item/ammo_casing/caseless/arrow
	acoustic_soundbank = null
	acoustic_soundbank_suppressed = null

/obj/item/ammo_casing/caseless/cball
	acoustic_soundbank = null
	acoustic_soundbank_suppressed = null

/obj/item/ammo_casing/caseless/dart
	acoustic_soundbank = null
	acoustic_soundbank_suppressed = null

/obj/item/ammo_casing/xenospit
	acoustic_soundbank = null
	acoustic_soundbank_suppressed = null

/obj/item/ammo_casing/caseless/grenadeshell
	acoustic_soundbank = null
	acoustic_soundbank_suppressed = null

/*
 * Powder weapons use the dedicated musket casing subtype. Keeping the bank
 * off the generic caseless bullet prevents crafted ammunition, quivers, and
 * unrelated weapons from receiving a powder reflection tail accidentally.
 */
/obj/item/ammo_casing/caseless/bullet
	acoustic_soundbank = null
	acoustic_soundbank_suppressed = null

/obj/item/ammo_casing/caseless/bullet/airgun
	acoustic_soundbank = null
	acoustic_soundbank_suppressed = null

/obj/item/ammo_box/magazine/internal/shot/airgun
	ammo_type = /obj/item/ammo_casing/caseless/bullet/airgun
