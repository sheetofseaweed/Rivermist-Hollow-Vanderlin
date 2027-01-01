GLOBAL_LIST_EMPTY(created_sound_groups)
/datum/sound_group
	var/list/reserved_channels = list()
	var/channel_count = 1
	var/last_iter = 1

/datum/sound_group/New()
	. = ..()
	for(var/channel = 1 to channel_count)
		reserved_channels |= SSsounds.reserve_sound_channel(src)

// /datum/sound_group/torches
// 	channel_count = 150

/datum/sound_group/fire_loop
	channel_count = 150

/datum/sound_group/instruments
	channel_count = 20 // definitely more than enough

/*
	parent	(the source of the sound)			The source the sound comes from

	mid_sounds		(list or soundfile)		Since this can be either a list or a single soundfile you can have random sounds. May contain further lists but must contain a soundfile at the end.
	mid_length		(num)					The length to wait between playing mid_sounds

	start_sound		(soundfile)				Played before starting the mid_sounds loop
	start_length	(num)					How long to wait before starting the main loop after playing start_sound

	end_sound		(soundfile)				The sound played after the main loop has concluded

	chance			(num)					Chance per loop to play a mid_sound
	volume			(num)					Sound output volume
	max_loops		(num)					The max amount of loops to run for.
	direct			(bool)					If true plays directly to provided atoms instead of from them
*/
/datum/looping_sound
	/// The source of the sound, or the recipient of the sound.
	var/atom/parent
	/// (list or soundfile) Since this can be either a list or a single soundfile you can have random sounds. May contain further lists but must contain a soundfile at the end.
	var/mid_sounds
	/// The length of time to wait between playing mid_sounds.
	var/mid_length = 1
	/// Override for volume of start sound.
	var/start_volume
	/// (soundfile) Played before starting the mid_sounds loop.
	var/start_sound
	/// How long to wait before starting the main sound loop after playing start_sound.
	var/start_length
	/// Override for volume of end sound.
	var/end_volume
	/// (soundfile) The sound played after the main loop has concluded.
	var/end_sound = 'sound/blank.ogg'
	/// Chance per loop to play a mid_sound.
	var/chance
	/// Sound output volume.
	var/volume = 100
	/// Whether or not the sounds will vary in pitch when played.
	var/vary = FALSE
	/// The max amount of loops to run for.
	var/max_loops = 0
	var/cur_num_loops = 0
	/// If true, plays directly to provided atoms instead of from them.
	var/direct
	/// The extra range of the sound in tiles, defaults to 0.
	var/extra_range = 0
	/// How much the sound will be affected by falloff per tile.
	var/falloff_exponent
	/// The falloff distance of the sound,
	var/falloff_distance
	var/frequency
	var/stopped = TRUE
	var/persistent_loop = FALSE //we stay in the client's played_loops so we keep updating volume even when out of range
	var/cursound
	var/list/thingshearing = list()
	/// Are we ignoring walls? Defaults to TRUE.
	var/ignore_walls = TRUE
	/// Optional acoustic event profile. Null preserves the legacy looping-sound path.
	var/acoustic_profile
	/// Apply each listener's dedicated music-device volume slider in addition
	/// to the normal master-volume preference during acoustic delivery.
	var/music_device_audio = FALSE
	/// Re-evaluation interval for opted-in acoustic loops, in deciseconds.
	/// The client-side repeat sound is updated in place; it is not restarted.
	var/acoustic_refresh_interval = 10
	/// The ID of the timer that's used to loop the sounds.
	var/timerid
	/// Has the looping started yet?
	var/loop_started = FALSE
	///our sound channel
	var/channel
	var/datum/sound_group/sound_group
	var/starttime // Scheduler anchor for the next processing pass.
	/// Last cadence boundary at which chance/max_loops were evaluated.
	var/last_loop_attempt_time
	/// Sound currently occupying this loop's client channel (start or mid sound).
	var/active_sound
	/// Last acoustic listener-state refresh, independent of loop chance cadence.
	var/last_acoustic_refresh_time
	/// Whether this loop is waiting in SSoundloopers' bounded acoustic queue.
	var/acoustic_dispatch_pending = FALSE
	/// Initial full-acoustic playback has not yet been dispatched.
	var/acoustic_initial_dispatch_pending = FALSE

/datum/looping_sound/New(_parent, start_immediately=FALSE, _direct=FALSE, _channel = 0)
	if(islist(_parent))
		WARNING("A looping sound datum was created using a list, this is no longer allowed please change to a parent")
		return

	var/datum/sound_group/group
	if(sound_group)
		for(var/datum/sound_group/listed in GLOB.created_sound_groups)
			if(listed.type != sound_group)
				continue
			group = listed
		if(!group)
			group = new sound_group
			GLOB.created_sound_groups |= group
		if(group.last_iter == group.channel_count)
			group.last_iter = 1

		var/picked_channel = group.reserved_channels[group.last_iter]
		group.last_iter++
		channel = picked_channel

	set_parent(_parent)
	direct = _direct

	if(_channel)
		channel = _channel
	if(!channel)
		channel = SSsounds.reserve_sound_channel(src)

	if(start_immediately)
		start()

/datum/looping_sound/Destroy()
	stop(TRUE)
	if(channel)
		SSsounds.free_datum_channels(src)
	thingshearing?.Cut()
	return ..()

/**
 * The proc to actually kickstart the whole sound sequence. This is what you should call to start the `looping_sound`.
 *
 * Arguments:
 * * on_behalf_of - The new object to set as a parent.
 */
/datum/looping_sound/proc/start(atom/on_behalf_of)
	if(QDELETED(src))
		return
	var/was_stopped = stopped
	stopped = FALSE
	if(was_stopped)
		last_loop_attempt_time = null
		last_acoustic_refresh_time = null
		active_sound = null
		acoustic_initial_dispatch_pending = FALSE
		if(acoustic_dispatch_pending)
			SSsoundloopers.remove_acoustic_dispatch(src)
	if(on_behalf_of)
		set_parent(on_behalf_of)
	loop_started = TRUE
//	if(timerid)
//		return
	on_start()

/**
 * The proc to call to stop the sound loop.
 *
 * Arguments:
 * * null_parent - Whether or not we should set the parent to null (useful when destroying the `looping_sound` itself). Defaults to FALSE.
 */
/datum/looping_sound/proc/stop(null_parent)
	if(stopped)
		if(timerid)
			deltimer(timerid)
			timerid = null
		if(null_parent)
			set_parent(null)
		return

	if(timerid)
		deltimer(timerid)
		timerid = null
	stopped = TRUE
	on_stop()
	if(null_parent)
		set_parent(null)
	loop_started = FALSE
//		if(!timerid)
//			return
//		deltimer(timerid)
//		timerid = null

/// How often the server should refresh this loop's listener-specific state.
/// Ordinary loops retain their configured mid_length cadence. Acoustic loops
/// refresh no more frequently than the 10-decisecond minimum.
/datum/looping_sound/proc/get_process_interval()
	if(!acoustic_profile)
		return mid_length
	var/refresh_interval = get_acoustic_refresh_interval()
	var/logical_interval = max(10, mid_length)
	return min(logical_interval, refresh_interval)

/// Resolve the profile-specific cadence once per scheduler decision. Persistent
/// ambience deliberately refreshes less often than weapon reports and tails.
/datum/looping_sound/proc/get_acoustic_refresh_interval()
	var/refresh_interval = max(10, acoustic_refresh_interval > 0 ? acoustic_refresh_interval : 10)
	if(acoustic_profile && GLOB.acoustic_system)
		var/datum/acoustic_event_profile/profile = GLOB.acoustic_system.resolve_event_profile(acoustic_profile)
		if(profile)
			refresh_interval = max(refresh_interval, profile.loop_refresh_interval)
	return refresh_interval

/// True only for full-propagation loops, which are the expensive refreshes budgeted by SSoundloopers.
/datum/looping_sound/proc/uses_full_acoustic_dispatch()
	if(!acoustic_profile || direct || !GLOB.acoustic_system)
		return FALSE
	var/datum/acoustic_event_profile/profile = GLOB.acoustic_system.resolve_event_profile(acoustic_profile)
	return profile && profile.pipeline == ACOUSTIC_PIPELINE_FULL

/// Whether the next logical mid_length attempt is due; does not consume the cadence.
/datum/looping_sound/proc/is_loop_attempt_due(current_time)
	var/attempt_interval = acoustic_profile ? max(10, mid_length) : max(0, mid_length)
	return isnull(last_loop_attempt_time) || current_time > last_loop_attempt_time + attempt_interval

/// Returns TRUE once per configured mid_length cadence, regardless of the chance result.
/datum/looping_sound/proc/should_attempt_loop(current_time)
	if(is_loop_attempt_due(current_time))
		last_loop_attempt_time = current_time
		return TRUE
	return FALSE

/// Checks whether an acoustic loop's current client sound needs listener-state refresh.
/datum/looping_sound/proc/should_refresh_acoustic(current_time)
	if(!acoustic_profile || isnull(active_sound))
		return FALSE
	var/refresh_interval = get_acoustic_refresh_interval()
	return isnull(last_acoustic_refresh_time) || current_time > last_acoustic_refresh_time + refresh_interval

/// Consume one logical loop iteration, preserving max_loops as a count of mid_length attempts.
/datum/looping_sound/proc/consume_loop_iteration()
	if(max_loops && cur_num_loops >= max_loops)
		cur_num_loops = 0
		return FALSE
	if(max_loops)
		cur_num_loops++
	return TRUE

/datum/looping_sound/proc/sound_loop()
//	START_PROCESSING(SSsoundloopers, src)
	// Map-loaded acoustic loops can be registered before any client exists.
	// Do not resolve listeners, room profiles, or routes until playback can
	// actually be delivered.
	if(acoustic_profile && !length(GLOB.clients))
		return 0
	if(!cursound)
		cursound = get_sound(starttime)

	if(stopped)
		stop()
		return 1

	var/loop_attempt_due = should_attempt_loop(world.time)
	var/chance_succeeded = FALSE
	if(loop_attempt_due)
		if(!consume_loop_iteration())
			stop()
			return 1
		chance_succeeded = !chance || prob(chance)
		if(chance_succeeded)
			play(cursound)

	// Acoustic loops keep the existing client-side repeat sound alive and
	// refresh only listener-specific output between logical loop attempts.
	// A failed chance roll must not replace the current sound with the next one.
	if(acoustic_profile && !chance_succeeded && should_refresh_acoustic(world.time))
		play(active_sound)

	// A failed roll with no refresh to perform still advances the scheduler
	// anchor; otherwise the subsystem would retry the same roll every tick.
	if(!chance_succeeded && !should_refresh_acoustic(world.time))
		starttime = world.time
//	if(!timerid)
//		timerid = addtimer(CALLBACK(src, PROC_REF(sound_loop), world.time), mid_length, TIMER_CLIENT_TIME | TIMER_STOPPABLE | TIMER_LOOP)

/**
 * The proc that handles actually playing the sound.
 *
 * Arguments:
 * * soundfile - The soundfile we want to play.
 * * volume_override - The volume we want to play the sound at, overriding the `volume` variable.
 */
/datum/looping_sound/proc/play(soundfile, volume_override)
	var/sound/S = soundfile
	if(!istype(S))
		S = sound(soundfile)
	if(direct)
		S.channel = channel
		S.volume = volume_override || volume //Use volume as fallback if theres no override
	var/atom/thing = parent
	active_sound = soundfile

	// Vary pitch once per continuous loop, not on every acoustic refresh.
	if(acoustic_profile && vary && !frequency)
		frequency = get_rand_frequency()

	starttime = world.time
	if(acoustic_profile)
		last_acoustic_refresh_time = world.time

	if(direct)
		if(ismob(thing))
			var/mob/mob = thing
			mob.playsound_local(mob, S, volume, vary, frequency, falloff_exponent = falloff_exponent, falloff_distance = falloff_distance, repeat = src, channel = channel)
	else
		// Keep the dispatch status so a truncated full-propagation search is not
		// mistaken for proof that every omitted listener is out of range.
		var/list/acoustic_dispatch_stats = acoustic_profile ? list() : null
		var/list/acoustic_submitted_listeners = acoustic_profile ? list() : null
		var/list/R = playsound(thing, S, volume, vary, extra_range, falloff_exponent, frequency, channel, ignore_walls = ignore_walls, falloff_distance = falloff_distance, repeat = src, acoustic_profile = acoustic_profile, acoustic_delivery_stats = acoustic_dispatch_stats, music_device_audio = music_device_audio, acoustic_submitted_listeners = acoustic_submitted_listeners)
		if(acoustic_submitted_listeners)
			R = acoustic_submitted_listeners
		if(!R || !R.len)
			R = list()
		var/propagation_status = acoustic_dispatch_stats ? acoustic_dispatch_stats["propagation_status"] : "NOT_FULL"
		var/propagation_complete = propagation_status != "PARTIAL" && propagation_status != "BUDGET_EXHAUSTED" && propagation_status != "NO_RESULT" && propagation_status != "UNKNOWN"
		for(var/mob/M as anything in thingshearing)
			if(!M || QDELETED(M) || !M.client)
				thingshearing -= M
				continue
			var/list/L = M.client.played_loops[src]
			var/listener_cannot_hear = !M.can_hear() || !get_turf(M.get_sense_anchor())
			var/listener_was_not_resolved = !(M in R) && !propagation_complete
			if(listener_cannot_hear || M.IsSleeping() || (!listener_was_not_resolved && !(M in R)))
				if(L)
					var/sound/SD = L["SOUND"]
					if(SD)
						if(persistent_loop)
							L["MUTESTATUS"] = TRUE
							L["VOL"] = 0
							M.mute_sound(SD)
						else
							M.client.played_loops -= src
							thingshearing -= M
							M.stop_sound_channel(SD.channel)
				continue
			// A route-map candidate is not necessarily audible after actual
			// playback volume, per-listener preferences, and falloff are applied.
			// Only notify subclasses when the client has an active audible loop.
			var/list/active_loop_state = M.client.played_loops[src]
			if(active_loop_state && !active_loop_state["MUTESTATUS"] && active_loop_state["VOL"] >= SOUND_AUDIBLE_VOLUME_MIN)
				on_hear_sound(M)

/datum/looping_sound/proc/on_hear_sound(mob/M)
	return

/// Returns the sound we should now be playing.
/datum/looping_sound/proc/get_sound(starttime, _mid_sounds)
	. = _mid_sounds || mid_sounds
	while(!isfile(.) && !isnull(.))
		. = pickweight(.)

/// A proc that's there to handle delaying the main sounds if there's a start_sound, and simply starting the sound loop in general.
/datum/looping_sound/proc/on_start()
	if(QDELETED(src))
		return
	var/start_wait = 0
	if(start_sound)
		play(start_sound, start_volume)
		start_wait = start_length
	if(timerid)
		deltimer(timerid)
	timerid = addtimer(CALLBACK(src, PROC_REF(begin_loop)), start_wait, TIMER_CLIENT_TIME | TIMER_STOPPABLE)
	// Acoustic loops rediscover listeners through playsound() on their refresh
	// cadence. The legacy client-side persistent-loop scanner would overwrite
	// route-aware volume and panning with geometric distance-only values.
	if(persistent_loop && !acoustic_profile && !(src in GLOB.persistent_sound_loops))
		GLOB.persistent_sound_loops |= src

/// The proc that handles starting the actual core sound loop.
/datum/looping_sound/proc/begin_loop()
	timerid = null
	if(stopped)
		return
	if(uses_full_acoustic_dispatch())
		// Initial full propagation must use the same bounded queue as later
		// refreshes; calling sound_loop() here would bypass its per-tick budget.
		acoustic_initial_dispatch_pending = TRUE
		starttime = world.time
		SSsoundloopers.queue_acoustic_dispatch(src)
		START_PROCESSING(SSsoundloopers, src)
		return
	if(sound_loop())
		return
	START_PROCESSING(SSsoundloopers, src)

/// Simple proc that's executed when the sound loop is stopped, so that the `end_sound` can be played, if there's one.
/datum/looping_sound/proc/on_stop()
//	play(end_sound)
	if(acoustic_dispatch_pending)
		SSsoundloopers.remove_acoustic_dispatch(src)
	acoustic_initial_dispatch_pending = FALSE
	active_sound = null
	last_loop_attempt_time = null
	last_acoustic_refresh_time = null
	STOP_PROCESSING(SSsoundloopers, src)
	if(persistent_loop)
		GLOB.persistent_sound_loops -= src
	if(direct)
		var/mob/P = parent
		if(P?.client)
			P.client.played_loops -= src
			P.stop_sound_channel(channel) //This is mostly used for weather
		return
	for(var/mob/M as anything in thingshearing)
		thingshearing -= M
		if(!M.client)
			continue
		var/list/L = M.client.played_loops[src]
		M.client.played_loops -= src
		if(!L)
			continue
		var/sound/SD = L["SOUND"]
		if(SD)
			M.stop_sound_channel(SD.channel)

/*
/mob/proc/stop_all_loops()
	if(client)
		for(var/datum/looping_sound/X in client.played_loops)
			var/list/L = client.played_loops[X]
			var/sound/SD = L["SOUND"]
			if(SD)
				stop_sound_channel(SD.channel)
			client.played_loops -= X
			X.thingshearing -= src
*/

/// A simple proc to change who our parent is set to, also handling registering and unregistering the QDELETING signals on the parent.
/datum/looping_sound/proc/set_parent(new_parent)
	if(parent)
		if(ismob(parent))
			var/mob/mob_parent = parent
			mob_parent.client?.played_loops -= src
		UnregisterSignal(parent, COMSIG_PARENT_QDELETING)
	parent = new_parent
	if(parent)
		RegisterSignal(parent, COMSIG_PARENT_QDELETING, PROC_REF(handle_parent_del))

/// A simple proc to handle the deletion of the parent, so that it does not force it to hard-delete.
/datum/looping_sound/proc/handle_parent_del(datum/source)
	SIGNAL_HANDLER
	stop(TRUE)
	qdel(src)
