/datum/looping_sound/reverse_bear_trap
	mid_sounds = list('sound/blank.ogg')
	mid_length = 3.5
	volume = 25


/datum/looping_sound/reverse_bear_trap_beep
	mid_sounds = list('sound/blank.ogg')
	mid_length = 60
	volume = 10

/datum/looping_sound/torchloop
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	ignore_walls = FALSE
	mid_sounds = list('sound/items/torchloop.ogg')
	mid_length = 75
	volume = 25
	extra_range = -1
	vary = TRUE
	//sound_group = /datum/sound_group/torches

/datum/looping_sound/boneloop
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	ignore_walls = FALSE
	mid_sounds = list('sound/vo/mobs/ghost/skullpile_loop.ogg')
	mid_length = 65
	volume = 100
	extra_range = -1

/datum/looping_sound/fireloop
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	ignore_walls = FALSE
	mid_sounds = list('sound/misc/fire_place.ogg')
	mid_length = 35
	volume = 100
	extra_range = -2
	vary = TRUE
	sound_group = /datum/sound_group/fire_loop

/datum/looping_sound/boiling
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	ignore_walls = FALSE
	mid_sounds = list('sound/foley/bubb (1).ogg','sound/foley/bubb (2).ogg','sound/foley/bubb (3).ogg','sound/foley/bubb (4).ogg','sound/foley/bubb (5).ogg')
	mid_length = 3 SECONDS
	volume = 30
	falloff_exponent = SOUND_FALLOFF_EXPONENT / 2
	vary = TRUE
	extra_range = SHORT_RANGE_SOUND_EXTRARANGE

/datum/looping_sound/frying
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	ignore_walls = FALSE
	mid_sounds = 'sound/misc/frying.ogg'
	mid_length = 3 SECONDS
	volume = 50
	falloff_exponent = SOUND_FALLOFF_EXPONENT / 2
	vary = TRUE
	extra_range = MEDIUM_RANGE_SOUND_EXTRARANGE

/datum/looping_sound/streetlamp1
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	mid_sounds = list('sound/misc/loops/StLight1.ogg')
	mid_length = 60
	volume = 40
	extra_range = 0
	vary = TRUE
	ignore_walls = FALSE

/datum/looping_sound/streetlamp2
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	mid_sounds = list('sound/misc/loops/StLight2.ogg')
	mid_length = 40
	volume = 40
	extra_range = 0
	vary = TRUE
	ignore_walls = FALSE

/datum/looping_sound/streetlamp3
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	mid_sounds = list('sound/misc/loops/StLight3.ogg')
	mid_length = 50
	volume = 40
	extra_range = 0
	vary = TRUE
	ignore_walls = FALSE

/datum/looping_sound/clockloop
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	mid_sounds = list('modular_rmh/sound/items/clock_tick.ogg')
	mid_length = 20
	volume = 5
	extra_range = -3
	ignore_walls = FALSE

/datum/looping_sound/boatloop
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	ignore_walls = FALSE
	mid_sounds = list('sound/ambience/boat (1).ogg','sound/ambience/boat (2).ogg')
	mid_length = 60
	volume = 100
	extra_range = -1

/datum/looping_sound/blackmirror
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	ignore_walls = FALSE
	mid_sounds = list('sound/items/blackmirror_amb.ogg')
	mid_length = 30
	volume = 100
	extra_range = -3

/datum/looping_sound/psydonmusicboxsound
	acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	ignore_walls = FALSE
	mid_sounds = list('sound/magic/psydonmusicbox.ogg')
	mid_length = 320
	volume = 50
	extra_range = 10
