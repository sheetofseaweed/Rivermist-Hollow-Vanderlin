// Music Lists
#define MUSIC_TAVCAT_CHILL list(\
	"Lore" = 'sound/music/jukeboxes/chill/ac-ler.ogg',\
	"Landmarks of Lullabies" = 'sound/music/jukeboxes/chill/ac-lol.ogg',\
	"Waters of Sacrifice" = 'sound/music/jukeboxes/chill/acn-wos.ogg',\
	"Solar Wind" = 'sound/music/jukeboxes/chill/av_solar.ogg',\
	"Balthasar" = 'sound/music/jukeboxes/chill/ac-balthasar.ogg',\
	"Dead Windmills" = 'sound/music/jukeboxes/chill/dead_windmills.ogg',\
	"In Heaven Everythin" = 'sound/music/jukeboxes/chill/in_heaven_eif.ogg',\
	"Jazznocn" = 'sound/music/jukeboxes/chill/jazznocn.ogg',\
	"Vivalaluna-Damla" = 'sound/music/jukeboxes/chill/vivalaluna-damla.ogg',\
	"Taste of your Tears" = 'sound/music/jukeboxes/chill/taste_of_your_tears.ogg'\
)
#define MUSIC_TAVCAT_FUCK list(\
	"Cure4Sorrow" = 'sound/music/jukeboxes/fuck/cure4sorrow.ogg',\
	"Dangerous Radiation" = 'sound/music/jukeboxes/fuck/dangeradiation.ogg',\
	"Pandora's Box" = 'sound/music/jukeboxes/fuck/fb-pandora.ogg',\
	"Raspberry jam" = 'sound/music/jukeboxes/fuck/raspberryjam.ogg',\
	"Stardust Memories" = 'sound/music/jukeboxes/fuck/stardstm.ogg'\
)
#define MUSIC_TAVCAT_PARTY list(\
	"A Winter Kiss" = 'sound/music/jukeboxes/party/a_winter_kiss.ogg',\
	"Analogic Tale Bearer" = 'sound/music/jukeboxes/party/ac-atb.ogg',\
	"Allt Jag Vill" = 'sound/music/jukeboxes/party/allt_jag_vill.ogg',\
	"Invisible" = 'sound/music/jukeboxes/party/av_invis.ogg',\
	"Kick the Beat" = 'sound/music/jukeboxes/party/av_ktb.ogg',\
	"dAnCe nAtion" = 'sound/music/jukeboxes/party/dance_nation_remix.ogg',\
	"Imagine" = 'sound/music/jukeboxes/party/imagine.ogg',\
	"My Glamorous Life" = 'sound/music/jukeboxes/party/my_glamorous_life.ogg'\
)
#define MUSIC_TAVCAT_SCUM list(\
	"Shades of Futility" = 'sound/music/jukeboxes/scum/fb-sofutile.ogg',\
	"Headspin" = 'sound/music/jukeboxes/scum/headspin.ogg',\
	"Mr Doubt" = 'sound/music/jukeboxes/scum/mr_doubt.ogg',\
	"Stagebox" = 'sound/music/jukeboxes/scum/stagebox.remix.ogg',\
	"Camel Without Filter" = 'sound/music/jukeboxes/scum/pedro_-_camel_without_filter.ogg',\
	"Roll Up (Dupe Edit)" = 'sound/music/jukeboxes/scum/roll_up_dupe_edit.ogg',\
	"Cyberride" = 'sound/music/jukeboxes/scum/cyberrid.ogg'\
)
#define MUSIC_TAVCAT_DAMN list(\
	"Basshead" = 'sound/music/jukeboxes/damn/pedro_-_basshead.ogg',\
	"Bubbles Up" = 'sound/music/jukeboxes/damn/pedro_-_bubbles_up.ogg',\
	"Life Sucks" = 'sound/music/jukeboxes/damn/pedro_-_life_sucks.ogg',\
	"Silent Avantgarde" = 'sound/music/jukeboxes/damn/pedro_-_silent_avantgarde.ogg',\
	"What is Funk" = 'sound/music/jukeboxes/damn/what_is_funk.ogg',\
	"Enlightenment" = 'sound/music/jukeboxes/damn/enlightenment.ogg',\
	"Blue Curacao" = 'sound/music/jukeboxes/damn/blue_curacao.ogg',\
	"Breath of Life" = 'sound/music/jukeboxes/damn/breath_of_life.ogg'\
)
#define MUSIC_TAVCAT_MISC list(\
	"Generic" = 'sound/music/jukeboxes/_misc/_generic.ogg',\
	"AndreiKabak" = 'sound/music/jukeboxes/_misc/Andrei_Kabak-Pathologic.ogg',\
	"Twyrine" = 'sound/music/jukeboxes/_misc/Twyrine-Pathologic2.ogg',\
	"waitingroom" = 'sound/music/jukeboxes/_misc/waitingroom.ogg'\
)

/// Music devices play at full volume within this many tiles.
#define MUSIC_DEVICE_FULL_VOLUME_RANGE 2
/// Hearing range of a music device before its extra_range.
#define MUSIC_DEVICE_BASE_RANGE 7
/// How often a playing music device recomputes what each listener hears.
#define MUSIC_DEVICE_REFRESH (1 SECONDS)
/// How often listeners get the music mood again while they keep listening.
#define MUSIC_DEVICE_MOOD_INTERVAL (4 MINUTES)

/// Track of a music device. Each listener hears it by distance, walls and their own volume settings.
/datum/looping_sound/musloop
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	music_device_audio = TRUE
	ignore_walls = FALSE
	mid_sounds = list()
	mid_length = MUSIC_DEVICE_REFRESH
	acoustic_refresh_interval = MUSIC_DEVICE_REFRESH
	falloff_exponent = 2
	falloff_distance = MUSIC_DEVICE_FULL_VOLUME_RANGE
	volume = 70
	// Preserve the old 7 + extra_range hearing radius with SOUND_RANGE=17.
	extra_range = MUSIC_DEVICE_BASE_RANGE + 8 - SOUND_RANGE
	persistent_loop = TRUE
	var/stress2give = /datum/stress_event/music
	/// Clients that have received this track, including currently muted listeners.
	var/list/hearing_clients = list()
	/// world.time when listeners next get the music mood.
	var/next_mood_time = 0
	var/give_mood_this_refresh = FALSE
	/// Clients muted before the current propagation refresh, used to detect re-entry.
	var/list/muted_before_refresh = list()

/datum/looping_sound/musloop/on_hear_sound(mob/M)
	if(!M?.client)
		return
	var/client/listener_client = M.client
	var/is_new_listener = isnull(hearing_clients[listener_client])
	var/was_muted = muted_before_refresh[listener_client]
	if(stress2give && (is_new_listener || was_muted || give_mood_this_refresh) && isliving(M))
		var/mob/living/L = M
		L.add_stress(stress2give)
	hearing_clients[listener_client] = TRUE

/// Uses the shared full-propagation dispatcher. Existing repeat channels are
/// updated in place, with route distance, transmission, and final-approach pan.
/datum/looping_sound/musloop/sound_loop()
	if(stopped)
		stop()
		return TRUE
	muted_before_refresh.Cut()
	for(var/client/listener_client as anything in hearing_clients)
		if(!listener_client)
			continue
		var/list/loop_state = listener_client.played_loops[src]
		if(loop_state && loop_state["MUTESTATUS"])
			muted_before_refresh[listener_client] = TRUE
	give_mood_this_refresh = world.time >= next_mood_time
	if(give_mood_this_refresh)
		next_mood_time = world.time + MUSIC_DEVICE_MOOD_INTERVAL
	. = ..()
	// Base looping_sound owns actual channel cleanup. Keep only connected
	// clients represented in its listener bookkeeping for mood re-entry logic.
	for(var/client/listener_client as anything in hearing_clients.Copy())
		if(!listener_client || !listener_client.mob || !(listener_client.mob in thingshearing))
			hearing_clients -= listener_client
	muted_before_refresh.Cut()
	give_mood_this_refresh = FALSE

/datum/looping_sound/musloop/on_stop()
	. = ..()
	hearing_clients.Cut()
	muted_before_refresh.Cut()

/obj/structure/fake_machine/musicbox
	name = "wax music device"
	desc = "A marvelous device created by dwarven artificers, it plays a variety of songs from across Faience, as if their performers were within the same room."
	icon = 'icons/roguetown/misc/machines.dmi'
	icon_state = "music0"
	density = TRUE
	anchored = TRUE
	resistance_flags = INDESTRUCTIBLE
	rattle_sound = 'sound/misc/machineno.ogg'
	unlock_sound = 'sound/misc/beep.ogg'
	lock_sound = 'sound/misc/beep.ogg'
	var/datum/looping_sound/musloop/soundloop
	var/list/init_curfile = list('sound/music/jukeboxes/_misc/_generic.ogg') // A list of songs that curfile is set to on init. MUST BE IN ONE OF THE MUSIC_TAVCAT_'s. MAPPERS MAY TOUCH THIS.
	var/curfile // The current track that is playing right now
	var/playing = FALSE // If music is playing or not. playmusic() deals with this don't mess with it.
	var/curvol = 50 // The current volume at which audio is played. MAPPERS MAY TOUCH THIS.
	var/playuponspawn = FALSE // Does the music box start playing music when it first spawns in? MAPPERS MAY TOUCH THIS.

/obj/structure/fake_machine/musicbox/Initialize()
	. = ..()
	curfile = pick(init_curfile)
	soundloop = new(src, FALSE)
	if(playuponspawn)
		start_playing()

/obj/structure/fake_machine/musicbox/Destroy()
	. = ..()
	qdel(soundloop)

/obj/structure/fake_machine/musicbox/update_icon_state()
	. = ..()
	icon_state = "music[playing]"

/obj/structure/fake_machine/musicbox/examine(mob/user)
	. = ..()
	. += "Volume: [curvol]/100"
	if(lock_check(TRUE))
		. += span_info("It's [locked() ? "locked" : "unlocked"].")
		. += span_info("Its keyhole has [access2string()] etched next to it.")

/obj/structure/fake_machine/musicbox/proc/toggle_music()
	if(!playing)
		start_playing()
	else
		stop_playing()

/obj/structure/fake_machine/musicbox/proc/start_playing()
	playing = TRUE
	soundloop.mid_sounds = list(curfile)
	soundloop.cursound = null
	soundloop.volume = curvol
	soundloop.start()
	update_appearance(UPDATE_ICON_STATE)

/obj/structure/fake_machine/musicbox/proc/stop_playing()
	playing = FALSE
	soundloop.stop()
	update_appearance(UPDATE_ICON_STATE)

/obj/structure/fake_machine/musicbox/attack_hand(mob/user)
	. = ..()

	if(.)
		return

	user.changeNext_move(CLICK_CD_MELEE)

	if(locked())
		to_chat(user, span_info("\The [src] is locked..."))
		return

	var/button_selection = input(user, "What button do I press?", "\The [src]") as null | anything in list("Stop/Start","Change Song","Change Volume")
	if(!Adjacent(user))
		return
	if(!button_selection)
		to_chat(user, span_info("I change my mind..."))
		return
	user.visible_message(span_info("[user] presses a button on \the [src]."),span_info("I press a button on \the [src]."))
	playsound(src, pick('sound/misc/keyboard_select (1).ogg','sound/misc/keyboard_select (2).ogg','sound/misc/keyboard_select (3).ogg','sound/misc/keyboard_select (4).ogg'), 100, FALSE, -1)

	if(button_selection=="Stop/Start")
		toggle_music()

	if(button_selection=="Change Song")
		var/songlists_selection = input(user, "Which song list?", "\The [src]") as null | anything in list("CHILL"=MUSIC_TAVCAT_CHILL, "FUCK"=MUSIC_TAVCAT_FUCK, "PARTY"=MUSIC_TAVCAT_PARTY, "SCUM"=MUSIC_TAVCAT_SCUM, "DAMN"=MUSIC_TAVCAT_DAMN, "MISC"=MUSIC_TAVCAT_MISC)
		playsound(src, pick('sound/misc/keyboard_select (1).ogg','sound/misc/keyboard_select (2).ogg','sound/misc/keyboard_select (3).ogg','sound/misc/keyboard_select (4).ogg'), 100, FALSE, -1)
		user.visible_message(span_info("[user] presses a button on \the [src]."),span_info("I press a button on \the [src]."))
		var/chosen_songlists_selection = null
		if(songlists_selection=="CHILL")
			chosen_songlists_selection = MUSIC_TAVCAT_CHILL
		if(songlists_selection=="FUCK")
			chosen_songlists_selection = MUSIC_TAVCAT_FUCK
		if(songlists_selection=="PARTY")
			chosen_songlists_selection = MUSIC_TAVCAT_PARTY
		if(songlists_selection=="SCUM")
			chosen_songlists_selection = MUSIC_TAVCAT_SCUM
		if(songlists_selection=="DAMN")
			chosen_songlists_selection = MUSIC_TAVCAT_DAMN
		if(songlists_selection=="MISC")
			chosen_songlists_selection = MUSIC_TAVCAT_MISC
		var/song_selection = input(user, "Which song do I play?", "\The [src]") as null | anything in chosen_songlists_selection
		if(!Adjacent(user))
			return
		if(!song_selection)
			to_chat(user, span_info("I change my mind..."))
			return
		playsound(src, pick('sound/misc/keyboard_select (1).ogg','sound/misc/keyboard_select (2).ogg','sound/misc/keyboard_select (3).ogg','sound/misc/keyboard_select (4).ogg'), 100, FALSE, -1)
		user.visible_message(span_info("[user] presses a button on \the [src]."),span_info("I press a button on \the [src]."))
		curfile = chosen_songlists_selection[song_selection]
		stop_playing()
		start_playing()

	if(button_selection=="Change Volume")
		var/volume_selection = input(user, "How loud do you wish me to be?", "\The [src] (Volume Currently : [curvol]/[100])") as num|null
		if(!Adjacent(user))
			return
		if(!volume_selection)
			to_chat(user, span_info("I change my mind..."))
			return
		playsound(src, pick('sound/misc/keyboard_select (1).ogg','sound/misc/keyboard_select (2).ogg','sound/misc/keyboard_select (3).ogg','sound/misc/keyboard_select (4).ogg'), 100, FALSE, -1)
		user.visible_message(span_info("[user] presses a button on \the [src]."),span_info("I press a button on \the [src]."))
		volume_selection = clamp(volume_selection, 1, 100)
		if(curvol<volume_selection)
			to_chat(user, span_info("I make \the [src] louder."))
		else
			to_chat(user, span_info("I make \the [src] quieter."))
		curvol = volume_selection
		playsound(src, 'sound/misc/beep.ogg', 100, FALSE, -1)
		stop_playing()
		start_playing()

/obj/structure/fake_machine/musicbox/mannor
	lock = /datum/lock/key/manor

/obj/structure/fake_machine/musicbox/tavern
	lock = /datum/lock/key/inn
	curvol = 30
	playuponspawn = TRUE
	init_curfile = list(\
		'sound/music/jukeboxes/_misc/Andrei_Kabak-Pathologic.ogg',\
		'sound/music/jukeboxes/_misc/Twyrine-Pathologic2.ogg',\
		'sound/music/jukeboxes/chill/ac-lol.ogg',
		'sound/music/jukeboxes/chill/ac-balthasar.ogg',\
		'sound/music/jukeboxes/chill/vivalaluna-damla.ogg',\
	)

/obj/structure/fake_machine/musicbox/tavern/Initialize()
	. = ..()
	// Preserve the old 7 + 12 tile hearing radius.
	soundloop.extra_range = MUSIC_DEVICE_BASE_RANGE + 12 - SOUND_RANGE

#undef MUSIC_DEVICE_FULL_VOLUME_RANGE
#undef MUSIC_DEVICE_BASE_RANGE
#undef MUSIC_DEVICE_REFRESH
#undef MUSIC_DEVICE_MOOD_INTERVAL
#undef MUSIC_TAVCAT_CHILL
#undef MUSIC_TAVCAT_FUCK
#undef MUSIC_TAVCAT_PARTY
#undef MUSIC_TAVCAT_SCUM
#undef MUSIC_TAVCAT_DAMN
#undef MUSIC_TAVCAT_MISC
