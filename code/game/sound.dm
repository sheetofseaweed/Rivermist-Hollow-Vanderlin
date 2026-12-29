
/client
	var/list/played_loops = list() //uses dlink to link to the sound

/**
 * playsound is a proc used to play a 3D sound in a specific range. This uses SOUND_RANGE + extra_range to determine that.
 *
 * Arguments:
 * * source - Origin of sound.
 * * soundin - Either a file, or a string that can be used to get an SFX.
 * * vol - The volume of the sound, excluding falloff_exponent and pressure affection.
 * * vary - bool that determines if the sound changes pitch every time it plays.
 * * extrarange - modifier for sound range. This gets added on top of SOUND_RANGE.
 * * falloff_exponent - Rate of falloff_exponent for the audio. Higher means quicker drop to low volume. Should generally be over 1 to indicate a quick dive to 0 rather than a slow dive.
 * * frequency - playback speed of audio.
 * * channel - The channel the sound is played at.
 * * pressure_affected - Whether or not difference in pressure affects the sound (E.g. if you can hear in space).
 * * ignore_walls - Whether or not the sound can pass through walls.
 * * falloff_distance - Distance at which falloff_exponent begins. Sound is at peak volume (in regards to falloff_exponent) aslong as it is in this range.
 * * excluded_listeners - Mobs that do not hear this sound.
 * * acoustic_submitted_listeners - Optional output list of mobs whose local playback request was accepted.
 */

/proc/playsound(atom/source, soundin, vol as num, vary, extrarange as num, falloff_exponent = SOUND_FALLOFF_EXPONENT, frequency = null, channel, pressure_affected = FALSE, ignore_walls = TRUE, falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE, soundping = FALSE, repeat, list/excluded_listeners, acoustic_profile, list/acoustic_delivery_stats, music_device_audio = FALSE, list/acoustic_submitted_listeners, acoustic_stress_silent = FALSE)
	if(isarea(source))
		CRASH("playsound(): source is an area")

	if(length(GLOB.sense_relay_mobs) && (source in GLOB.sense_relay_mobs))
		var/atom/movable/relay_source = source
		source = relay_source.get_voice_anchor(soundin)

	var/turf/turf_source = get_turf(source)
	if(!turf_source)
		return

	var/datum/acoustic_system/acoustics = GLOB.acoustic_system
	var/datum/acoustic_event_profile/resolved_profile = acoustics.resolve_event_profile(acoustic_profile)
	if(resolved_profile && !acoustics.m2_validate_integration_contract())
		// Preserve native RMH playback while the acoustic integration is not
		// ready. Do not run route search against missing or partial host services.
		resolved_profile = null

	if(acoustic_submitted_listeners)
		acoustic_submitted_listeners.Cut()

	if(vol < SOUND_AUDIBLE_VOLUME_MIN && !acoustic_stress_silent)
		return

	// Resolve the sound once. Each listener receives a clone because
	// playsound_local() mutates its sound datum.
	var/sound/S = soundin
	if(!istype(S))
		S = sound(get_sfx(soundin))

	if(!istype(S))
		CRASH("playsound(): sound is still a list after get_sfx")

	channel = channel || SSsounds.random_available_channel()

	if(vary && !frequency)
		frequency = get_rand_frequency()

	var/maxdistance = SOUND_RANGE + extrarange
	if(resolved_profile)
		maxdistance *= resolved_profile.range_multiplier

	var/propagation_volume = vol
	if(resolved_profile && resolved_profile.propagation_reference_volume > 0)
		propagation_volume = resolved_profile.propagation_reference_volume
	var/audible_distance = CALCULATE_MAX_SOUND_AUDIBLE_DISTANCE(propagation_volume, maxdistance, falloff_distance, max(falloff_exponent, 1))
	if(acoustic_delivery_stats)
		acoustic_delivery_stats.Cut()
		acoustic_delivery_stats["candidate_listeners"] = 0
		acoustic_delivery_stats["submitted_listeners"] = 0
		acoustic_delivery_stats["propagation_status"] = "NOT_FULL"
		acoustic_delivery_stats["audible_distance"] = audible_distance
		acoustic_delivery_stats["source_turf"] = "[turf_source.x],[turf_source.y],[turf_source.z]"
		acoustic_delivery_stats["sound_file"] = "[S.file]"
		acoustic_delivery_stats["requested_volume"] = vol
		acoustic_delivery_stats["max_distance"] = maxdistance
		acoustic_delivery_stats["channel"] = channel
		acoustic_delivery_stats["listener_results"] = list()

	if(soundping && !acoustic_stress_silent)
		ping_sound(source)

	var/datum/acoustic_room_profile/source_room_profile = null
	var/acoustic_room_gain = 1

	if(resolved_profile)
		source_room_profile = acoustics.get_room_profile(turf_source)
		acoustic_room_gain = acoustics.get_direct_room_gain(turf_source, resolved_profile)

	var/list/listeners = list()
	var/list/full_transmission_map
	var/list/full_distance_map
	var/list/full_pan_turf_map

	if(resolved_profile && resolved_profile.pipeline == ACOUSTIC_PIPELINE_FULL)
		/*
		 * Full propagation.
		 *
		 * The graph search decides which turfs are acoustically reachable.
		 * Candidate mobs are gathered from spatial-grid bounds for reached
		 * turfs, plus separately tracked observers and sense-relay mobs. The
		 * sense-anchor turf must still have a settled route.
		 */
		full_distance_map = list()
		full_transmission_map = acoustics.m2_get_full_transmission_map(turf_source, audible_distance, resolved_profile, full_distance_map, vol, maxdistance, falloff_distance, falloff_exponent, ignore_walls)
		if(full_transmission_map)
			full_pan_turf_map = full_transmission_map["_acoustic_pan_turfs"]
		if(acoustic_delivery_stats)
			if(full_transmission_map)
				acoustic_delivery_stats["propagation_status"] = full_transmission_map["_acoustic_status"] || "UNKNOWN"
				acoustic_delivery_stats["propagation_expanded"] = full_transmission_map["_acoustic_expanded"] || 0
				acoustic_delivery_stats["propagation_pending"] = full_transmission_map["_acoustic_pending"] || 0
			else
				acoustic_delivery_stats["propagation_status"] = "NO_RESULT"

		if(full_transmission_map)
			/*
			 * Discover candidates from the spatial grid, bounded by the actual
			 * reached route-map footprint on each Z level. The old implementation
			 * scanned every connected player for every full-propagation event.
			 * The final route-map lookup below remains authoritative, so the grid
			 * bounding boxes may safely include unreachable turfs.
			 *
			 * Sense-relay mobs (for example detached Dullahan heads) are added
			 * separately because their mob body and sensory anchor can occupy
			 * different grid cells.
			 */
			var/list/listener_bounds_by_z = list()
			var/list/listener_z_levels = list()
			var/listener_route_turfs = 0
			for(var/route_key in full_transmission_map)
				if(!isturf(route_key))
					continue
				var/turf/reached_turf = route_key
				listener_z_levels |= reached_turf.z
				listener_route_turfs++
				var/list/z_bounds = listener_bounds_by_z["[reached_turf.z]"]
				if(!z_bounds)
					z_bounds = list(
						"anchor" = reached_turf,
						"min_x" = reached_turf.x,
						"max_x" = reached_turf.x,
						"min_y" = reached_turf.y,
						"max_y" = reached_turf.y
					)
					listener_bounds_by_z["[reached_turf.z]"] = z_bounds
				else
					z_bounds["min_x"] = min(z_bounds["min_x"], reached_turf.x)
					z_bounds["max_x"] = max(z_bounds["max_x"], reached_turf.x)
					z_bounds["min_y"] = min(z_bounds["min_y"], reached_turf.y)
					z_bounds["max_y"] = max(z_bounds["max_y"], reached_turf.y)

			var/list/candidate_mobs = list()
			var/grid_cells_scanned = 0
			var/listener_discovery_started_at = world.timeofday
			if(SSspatial_grid && SSspatial_grid.initialized)
				for(var/z_level in listener_bounds_by_z)
					var/list/z_bounds = listener_bounds_by_z[z_level]
					var/turf/grid_anchor = z_bounds["anchor"]
					var/range_x = max(grid_anchor.x - z_bounds["min_x"], z_bounds["max_x"] - grid_anchor.x)
					var/range_y = max(grid_anchor.y - z_bounds["min_y"], z_bounds["max_y"] - grid_anchor.y)
					var/list/grid_cells = SSspatial_grid.get_cells_in_bounds(grid_anchor, range_x, range_y)
					for(var/datum/spatial_grid_cell/grid_cell as anything in grid_cells)
						grid_cells_scanned++
						candidate_mobs |= grid_cell.client_contents
			else
				// Initialization fallback only; normal runtime uses the spatial grid.
				candidate_mobs |= GLOB.player_list
				acoustics.m2_listener_fallback_global_scans++

			// Observer ghosts are tracked by z-level separately from ordinary
			// spatial-grid client contents. Include every reached level so full
			// propagation preserves the legacy music-device ghost listener path.
			for(var/z_level in listener_z_levels)
				if(SSmobs.dead_players_by_zlevel && SSmobs.dead_players_by_zlevel.len >= z_level)
					candidate_mobs |= SSmobs.dead_players_by_zlevel[z_level]

			if(length(GLOB.sense_relay_mobs))
				candidate_mobs |= GLOB.sense_relay_mobs

			var/listener_discovery_elapsed_ds = world.timeofday - listener_discovery_started_at
			if(listener_discovery_elapsed_ds < 0)
				listener_discovery_elapsed_ds += 864000
			acoustics.m2_listener_candidate_searches++
			acoustics.m2_listener_grid_z_levels_scanned += length(listener_bounds_by_z)
			acoustics.m2_listener_grid_cells_scanned += grid_cells_scanned
			acoustics.m2_listener_candidates_scanned += length(candidate_mobs)
			acoustics.m2_listener_discovery_time_ds_total += listener_discovery_elapsed_ds
			acoustics.m2_listener_discovery_time_ds_max = max(acoustics.m2_listener_discovery_time_ds_max, listener_discovery_elapsed_ds)
			if(acoustic_delivery_stats)
				acoustic_delivery_stats["listener_route_turfs"] = listener_route_turfs
				acoustic_delivery_stats["listener_grid_cells"] = grid_cells_scanned
				acoustic_delivery_stats["listener_grid_z_levels"] = length(listener_bounds_by_z)
				acoustic_delivery_stats["listener_candidates_scanned"] = length(candidate_mobs)

			for(var/mob/listening_mob as anything in candidate_mobs)
				if(!listening_mob || QDELETED(listening_mob) || !listening_mob.client)
					continue

				if(excluded_listeners && (listening_mob in excluded_listeners))
					continue

				var/turf/listener_turf = get_turf(listening_mob.get_sense_anchor())
				if(!listener_turf)
					continue

				if(isnull(full_transmission_map[listener_turf]))
					continue

				listeners |= listening_mob
			acoustics.m2_listener_candidates_reached += length(listeners)
			if(acoustic_delivery_stats)
				acoustic_delivery_stats["listener_candidates_reached"] = length(listeners)

	else
		/*
		 * Direct/limited propagation.
		 *
		 * Keep Vanderlin's native candidate discovery. The acoustic direct
		 * ray then attenuates each candidate according to the route geometry.
		 */
		var/turf/above_turf = GET_TURF_ABOVE(turf_source)
		var/turf/below_turf = GET_TURF_BELOW(turf_source)

		if(ignore_walls)
			listeners = get_hearers_in_range(audible_distance, turf_source, RECURSIVE_CONTENTS_CLIENT_MOBS)

			if(above_turf && acoustics.m2_has_vertical_acoustic_connection(above_turf, turf_source))
				listeners |= get_hearers_in_range(audible_distance, above_turf, RECURSIVE_CONTENTS_CLIENT_MOBS)

			if(below_turf && acoustics.m2_has_vertical_acoustic_connection(turf_source, below_turf))
				listeners |= get_hearers_in_range(audible_distance, below_turf, RECURSIVE_CONTENTS_CLIENT_MOBS)

		else
			listeners = get_hearers_in_view(audible_distance, turf_source, RECURSIVE_CONTENTS_CLIENT_MOBS)

			if(above_turf && acoustics.m2_has_vertical_acoustic_connection(above_turf, turf_source))
				listeners |= get_hearers_in_view(audible_distance, above_turf, RECURSIVE_CONTENTS_CLIENT_MOBS)

			if(below_turf && acoustics.m2_has_vertical_acoustic_connection(turf_source, below_turf))
				listeners |= get_hearers_in_view(audible_distance, below_turf, RECURSIVE_CONTENTS_CLIENT_MOBS)

		// Observer ghosts are stored separately from ordinary turf contents.
		if(resolved_profile)
			// Acoustic direct mode includes ghosts on physically connected adjacent
			// Z-levels. The direct route solver validates distance and passage.
			var/list/direct_listener_z_levels = list(turf_source.z)
			if(above_turf && acoustics.m2_has_vertical_acoustic_connection(above_turf, turf_source))
				direct_listener_z_levels |= above_turf.z
			if(below_turf && acoustics.m2_has_vertical_acoustic_connection(turf_source, below_turf))
				direct_listener_z_levels |= below_turf.z
			for(var/z_level in direct_listener_z_levels)
				if(!SSmobs.dead_players_by_zlevel || SSmobs.dead_players_by_zlevel.len < z_level)
					continue
				var/list/z_level_ghosts = SSmobs.dead_players_by_zlevel[z_level]
				if(islist(z_level_ghosts))
					listeners |= z_level_ghosts
		else if(!ignore_walls && SSmobs.dead_players_by_zlevel && SSmobs.dead_players_by_zlevel.len >= turf_source.z)
			// Preserve the legacy non-acoustic direct path's same-Z observer rule.
			for(var/mob/dead/observer/listening_ghost as anything in SSmobs.dead_players_by_zlevel[turf_source.z])
				if(get_dist(listening_ghost, turf_source) <= audible_distance)
					listeners |= listening_ghost

		// Direct events do not cross Z-levels through global Z-web membership.
		// Their vertical candidate discovery remains the native local transparent
		// turf check above.

	// Sense relays are separate from ordinary player-list discovery.
	if(length(GLOB.sense_relay_mobs))
		for(var/mob/relay_mob as anything in GLOB.sense_relay_mobs)
			if(QDELETED(relay_mob))
				GLOB.sense_relay_mobs -= relay_mob
				continue

			var/turf/relay_turf = get_turf(relay_mob.get_sense_anchor())
			if(!relay_turf)
				continue

			if(resolved_profile && resolved_profile.pipeline == ACOUSTIC_PIPELINE_FULL)
				if(full_transmission_map && !isnull(full_transmission_map[relay_turf]))
					listeners |= relay_mob
			else if(resolved_profile)
				// Do not reject a relay by same-Z geometric distance here. The
				// authoritative direct-ray check below handles connected vertical
				// anchors and acoustic occlusion consistently with ordinary mobs.
				listeners |= relay_mob
			else if(relay_turf.z == turf_source.z && get_dist(relay_turf, turf_source) <= audible_distance)
				listeners |= relay_mob

	// Pocket dimensions share allocator space but are not acoustically joined.
	var/area/source_area = get_area(turf_source)
	if(istype(source_area, /area/pocket_dimension))
		var/datum/pocket_dimension/source_pocket = get_pocket_dimension_at(turf_source)
		if(source_pocket)
			filter_pocket_sound_listeners(source_pocket, listeners)

	for(var/mob/listening_mob in listeners)
		if(!listening_mob || QDELETED(listening_mob))
			continue

		if(excluded_listeners && (listening_mob in excluded_listeners))
			continue

		// Resolve the same sense-anchor turf for route distance and client-side
		// spatial positioning. Some mobs perceive from an atom other than src.
		var/turf/listener_turf = get_turf(listening_mob.get_sense_anchor())
		if(!listener_turf)
			continue

		var/listener_gain = acoustic_room_gain
		var/listener_distance = null
		var/turf/listener_pan_turf = turf_source
		var/list/listener_transmission

		if(resolved_profile && resolved_profile.pipeline == ACOUSTIC_PIPELINE_FULL)

			listener_transmission = full_transmission_map ? full_transmission_map[listener_turf] : null
			var/route_distance = full_distance_map ? full_distance_map[listener_turf] : null

			if(!islist(listener_transmission) || isnull(route_distance))
				continue

			listener_gain *= acoustics.m2_get_event_gain(listener_transmission, resolved_profile)
			listener_distance = route_distance
			if(full_pan_turf_map)
				listener_pan_turf = full_pan_turf_map[listener_turf] ? full_pan_turf_map[listener_turf] : turf_source

		else if(resolved_profile)
			var/list/distance_out = list()
			listener_transmission = acoustics.m2_direct_transmission(turf_source, listener_turf, resolved_profile, distance_out, ignore_walls)

			if(!islist(listener_transmission))
				continue

			var/direct_gain = acoustics.m2_get_event_gain(listener_transmission, resolved_profile)
			listener_gain *= direct_gain

			if(length(distance_out))
				listener_distance = distance_out[1]

		// Conditional variants are evaluated per listener because listeners can
		// hear the same event through different routes. Spectral substitutions
		// use the high-band transmission coefficient and must be pre-rendered
		// assets. No client-side or runtime filtering is attempted.
		var/selected_sample = null
		var/tier_gain = 1
		var/spectral_band_gain = null
		if(resolved_profile && islist(listener_transmission) && length(listener_transmission) >= 3)
			spectral_band_gain = clamp(listener_transmission[3], 0, 1)
			if(resolved_profile.spectral_heavily_muffled_sound && spectral_band_gain <= resolved_profile.spectral_heavy_muffle_threshold)
				selected_sample = resolved_profile.spectral_heavily_muffled_sound
			else if(resolved_profile.spectral_muffled_sound && spectral_band_gain <= resolved_profile.spectral_muffle_threshold)
				selected_sample = resolved_profile.spectral_muffled_sound

		if(!selected_sample && resolved_profile && islist(listener_transmission))
			var/transmission_quality = acoustics.m2_get_weighted_quality(listener_transmission, resolved_profile)
			if(resolved_profile.occluded_sound && transmission_quality <= resolved_profile.occlusion_threshold)
				selected_sample = resolved_profile.occluded_sound

		if(!selected_sample && resolved_profile && source_room_profile)
			if(source_room_profile.is_outdoor && resolved_profile.outdoor_sound)
				selected_sample = resolved_profile.outdoor_sound
			else if(!source_room_profile.is_outdoor && resolved_profile.indoor_sound)
				selected_sample = resolved_profile.indoor_sound

		if(!selected_sample && resolved_profile && !isnull(listener_distance))
			if(listener_distance <= resolved_profile.near_distance)
				selected_sample = resolved_profile.near_sound
				tier_gain = resolved_profile.near_level_gain
			else if(listener_distance <= resolved_profile.mid_distance)
				selected_sample = resolved_profile.mid_sound
				tier_gain = resolved_profile.mid_level_gain
			else
				selected_sample = resolved_profile.far_sound
				tier_gain = resolved_profile.far_level_gain

		var/sound/source_sound = S
		if(selected_sample)
			var/sound/variant_sound
			if(istype(selected_sample, /sound))
				variant_sound = selected_sample
			else
				variant_sound = sound(get_sfx(selected_sample))
			if(istype(variant_sound))
				source_sound = variant_sound

		listener_gain *= tier_gain
		// Music devices have a separate per-listener preference slider. Apply
		// that here, while playsound_local continues to apply master volume once.
		if(music_device_audio)
			listener_gain *= listening_mob.music_device_slider_scale()
		var/sound/listener_sound = acoustics.clone_sound(source_sound)
		var/list/local_playback_stats = acoustic_delivery_stats ? list() : null

		var/local_playback_submitted = listening_mob.playsound_local(turf_source, soundin, vol * listener_gain, vary, frequency, falloff_exponent, channel, pressure_affected, listener_sound, max_distance = maxdistance, falloff_distance = falloff_distance, repeat = repeat, acoustic_room = source_room_profile, acoustic_room_gain = listener_gain, acoustic_distance = listener_distance, acoustic_delivery_stats = local_playback_stats, acoustic_pan_turf = listener_pan_turf, acoustic_stress_silent = acoustic_stress_silent)
		if(acoustic_delivery_stats)
			var/list/listener_result = list(
				"mob" = listening_mob.key || "[listening_mob.type]",
				"listener_turf" = "[listener_turf.x],[listener_turf.y],[listener_turf.z]",
				"route_distance" = listener_distance,
				"transmission_gain" = listener_gain,
				"low_band_transmission" = islist(listener_transmission) && length(listener_transmission) >= 3 ? listener_transmission[1] : null,
				"mid_band_transmission" = islist(listener_transmission) && length(listener_transmission) >= 3 ? listener_transmission[2] : null,
				"high_band_transmission" = islist(listener_transmission) && length(listener_transmission) >= 3 ? listener_transmission[3] : null,
				"spectral_variant" = selected_sample ? "[selected_sample]" : "original",
				"submitted" = local_playback_submitted,
			)
			if(islist(local_playback_stats))
				for(var/stat_key in local_playback_stats)
					listener_result[stat_key] = local_playback_stats[stat_key]
			acoustic_delivery_stats["listener_results"] += list(listener_result)
			if(local_playback_submitted)
				acoustic_delivery_stats["submitted_listeners"]++
			if(local_playback_submitted && acoustic_submitted_listeners)
				acoustic_submitted_listeners |= listening_mob

	if(acoustic_delivery_stats)
		acoustic_delivery_stats["candidate_listeners"] = length(listeners)
	return listeners

/proc/ping_sound(atom/A)
	var/image/I = image(icon = 'icons/effects/effects.dmi', loc = A, icon_state = "emote", layer = ABOVE_MOB_LAYER)
	if(!I)
		return
	I.pixel_y = 6
	I.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	flick_overlay(I, GLOB.clients, 6)


/mob/proc/playsound_local(atom/turf_source, soundin, vol as num, vary, frequency, falloff_exponent = SOUND_FALLOFF_EXPONENT, channel, pressure_affected = TRUE, sound/S, max_distance, falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE, distance_multiplier = 1, repeat, muffled, datum/acoustic_room_profile/acoustic_room, acoustic_room_gain = 1, acoustic_distance = null, list/acoustic_delivery_stats, turf/acoustic_pan_turf, acoustic_stress_silent = FALSE)

	if(acoustic_delivery_stats)
		acoustic_delivery_stats.Cut()
		acoustic_delivery_stats["listener"] = key || "[type]"
		acoustic_delivery_stats["requested_volume"] = vol
		acoustic_delivery_stats["requested_channel"] = channel

	if(!client)
		if(acoustic_delivery_stats)
			acoustic_delivery_stats["result"] = "no_client"
		return FALSE
	if(!can_hear())
		if(acoustic_delivery_stats)
			acoustic_delivery_stats["result"] = "cannot_hear"
		return FALSE

	if(!S)
		S = sound(get_sfx(soundin))

	if(!istype(S))
		CRASH("playsound_local(): sound is still a list after get_sfx")

	S.wait = 0 //No queue
	S.channel = channel || SSsounds.random_available_channel()

	if(muffled)
		S.environment = 11
		if(falloff_exponent)
			falloff_exponent *= 1.5
		else
			falloff_exponent = SOUND_FALLOFF_EXPONENT * 1.5
		vol *= acoustic_room_gain

	var/vol2use = vol
	if(client.prefs)
		vol2use = vol * (client.prefs.read_preference(/datum/preference/numeric/mastervol) * 0.01)
	vol2use = min(vol2use, 100)

	S.volume = vol2use

	var/area/A = get_area(src)
	if(A)
		if(A.soundenv != -1)
			S.environment = A.soundenv

	if(acoustic_room && !isnull(acoustic_room.sound_environment))
		S.environment = acoustic_room.sound_environment

	if(vary)
		S.frequency = get_rand_frequency()
	if(frequency)
		S.frequency = frequency

	var/distance = 0
	var/turf/pan_origin = null

	if(isturf(turf_source))
		var/turf/T = get_turf(get_sense_anchor())
		if(!T)
			if(acoustic_delivery_stats)
				acoustic_delivery_stats["result"] = "no_listener_turf"
			return FALSE
		if(acoustic_delivery_stats)
			acoustic_delivery_stats["listener_turf"] = "[T.x],[T.y],[T.z]"

		// Use the acoustic route distance when supplied by the dispatcher.
		// Otherwise preserve Vanderlin's native geometric distance.
		if(isnull(acoustic_distance))
			distance = max(get_dist(T, turf_source) * distance_multiplier, 0)
		else
			distance = max(acoustic_distance * distance_multiplier, 0)

		//sound volume falloff_exponent with distance
		if(max_distance && falloff_exponent) //If theres no max_distance we're not a 3D sound, so no falloff.
			S.volume -= CALCULATE_SOUND_VOLUME(vol2use, distance, max_distance, falloff_distance, falloff_exponent)

		if(S.volume < SOUND_AUDIBLE_VOLUME_MIN)
			if(acoustic_delivery_stats)
				acoustic_delivery_stats["result"] = "below_audible_volume_min"
				acoustic_delivery_stats["final_volume"] = round(S.volume, 0.01)
				acoustic_delivery_stats["route_distance_used"] = distance
				acoustic_delivery_stats["sound_file"] = "[S.file]"
			// The route can remain reachable while actual playback falls below
			// the audible threshold. Retire or mute an existing looping channel
			// here; otherwise it would keep playing at its previous volume.
			if(repeat && istype(repeat, /datum/looping_sound))
				var/datum/looping_sound/quiet_loop = repeat
				if(src in quiet_loop.thingshearing)
					var/list/quiet_loop_data = client.played_loops[quiet_loop]
					var/sound/quiet_loop_sound = quiet_loop_data ? quiet_loop_data["SOUND"] : null
					if(quiet_loop_sound)
						if(quiet_loop.persistent_loop)
							quiet_loop_data["VOL"] = 0
							if(!quiet_loop_data["MUTESTATUS"])
								mute_sound(quiet_loop_sound)
							quiet_loop_data["MUTESTATUS"] = TRUE
						else
							client.played_loops -= quiet_loop
							quiet_loop.thingshearing -= src
							stop_sound_channel(quiet_loop_sound.channel)
			return FALSE //No sound

		// Full acoustic routes can bend around walls or pass through a portal.
		// Pan from the final route segment's approach turf, while distance
		// attenuation continues to use the complete route length above.
		pan_origin = acoustic_pan_turf ? acoustic_pan_turf : get_turf(turf_source)
		if(!pan_origin)
			pan_origin = turf_source
		var/route_pan_is_distinct = acoustic_pan_turf && acoustic_pan_turf != get_turf(turf_source)
		var/dx = pan_origin.x - T.x
		if(dx <= 1 && dx >= -1)
			S.x = route_pan_is_distinct && dx ? SIGN(dx) * 2 : 0
		else
			S.x = dx
		var/dz = pan_origin.y - T.y
		if(dz <= 1 && dz >= -1)
			S.z = route_pan_is_distinct && dz ? SIGN(dz) * 2 : 0
		else
			S.z = dz

		var/dy = pan_origin.z - T.z
		S.y = dy

		S.falloff = max_distance || 0 //use max_distance, else just use 0 as we are a direct sound so falloff isnt relevant.

	if(repeat && istype(repeat, /datum/looping_sound))
		var/datum/looping_sound/D = repeat
		if(src in D.thingshearing) //we are already hearing this loop
			if(client.played_loops[D])
				var/sound/DS = client.played_loops[D]["SOUND"]
				if(DS)
					var/volly = client.played_loops[D]["VOL"]
					var/state_changed = volly != S.volume || DS.x != S.x || DS.y != S.y || DS.z != S.z || DS.falloff != S.falloff || DS.frequency != S.frequency || DS.environment != S.environment
					if(state_changed)
						// Route changes can alter pan or falloff without changing volume.
						// Update the existing channel in place rather than starting a new loop.
						DS.x = S.x
						DS.y = S.y
						DS.z = S.z
						DS.falloff = S.falloff
						DS.frequency = S.frequency
						DS.environment = S.environment
						DS.echo = S.echo
						client.played_loops[D]["VOL"] = S.volume
						if(S.volume <= 0)
							DS.volume = 0
							if(!client.played_loops[D]["MUTESTATUS"])
								mute_sound(DS)
							client.played_loops[D]["MUTESTATUS"] = TRUE
						else
							update_sound_volume(DS, S.volume)
							client.played_loops[D]["MUTESTATUS"] = null
		else
			D.thingshearing += src
			client.played_loops[D] = list()
			client.played_loops[D]["SOUND"] = S
			client.played_loops[D]["VOL"] = S.volume
			client.played_loops[D]["MUTESTATUS"] = null
			S.repeat = 1

	if(acoustic_delivery_stats)
		acoustic_delivery_stats["result"] = "submitted_to_client"
		acoustic_delivery_stats["final_volume"] = round(S.volume, 0.01)
		acoustic_delivery_stats["route_distance_used"] = distance
		acoustic_delivery_stats["pan_origin"] = pan_origin ? "[pan_origin.x],[pan_origin.y],[pan_origin.z]" : "unknown"
		acoustic_delivery_stats["sound_file"] = "[S.file]"
		acoustic_delivery_stats["channel"] = S.channel
		acoustic_delivery_stats["max_distance"] = max_distance
		acoustic_delivery_stats["falloff_distance"] = falloff_distance
		acoustic_delivery_stats["master_volume_percent"] = client.prefs ? client.prefs.read_preference(/datum/preference/numeric/mastervol) : "unknown"

	if(HAS_TRAIT(src, TRAIT_SOUND_DEBUGGED))
		var/acoustic_room_label = acoustic_room ? "[acoustic_room.type]" : "legacy/default"
		var/acoustic_environment = isnull(S.environment) ? "inherited" : "[S.environment]"
		to_chat(src, span_admin("<b>Acoustic playback</b>: range=[max_distance] route_distance=[round(distance, 0.01)] requested_volume=[round(vol, 0.01)] final_volume=[round(S.volume, 0.01)] combined_gain=[round(acoustic_room_gain, 0.001)] room=[acoustic_room_label] environment=[acoustic_environment] pan=[S.x]/[S.y]/[S.z] channel=[S.channel] sound=[S.file]"))

	if(acoustic_stress_silent)
		if(acoustic_delivery_stats)
			acoustic_delivery_stats["result"] = "stress_silent"
			acoustic_delivery_stats["final_volume"] = round(S.volume, 0.01)
		return FALSE

	SEND_SOUND(src, S)

	return TRUE

/proc/sound_to_playing_players(soundin, volume = 100, vary = FALSE, frequency = 0, channel = 0, pressure_affected = FALSE, sound/S)
	if(!S)
		S = sound(get_sfx(soundin))
	for(var/m in GLOB.player_list)
		if(ismob(m) && !isnewplayer(m))
			var/mob/M = m
			M.playsound_local(M, null, volume, vary, frequency, null, channel, pressure_affected, S)

/mob/proc/stop_sound_channel(chan)
	SEND_SOUND(src, sound(null, repeat = 0, wait = 0, channel = chan))

/mob/proc/set_sound_channel_volume(channel, volume)
	var/sound/S = sound(null, FALSE, FALSE, channel, volume)
	S.status = SOUND_UPDATE
	SEND_SOUND(src, S)

/mob/proc/mute_sound_channel(chan)
	for(var/sound/S in client.SoundQuery())
		if(S.channel == chan)
			S.status |= SOUND_MUTE | SOUND_UPDATE
			SEND_SOUND(src, S)
			S.status &= ~SOUND_UPDATE

/mob/proc/unmute_sound_channel(chan)
	if(!client)
		return
	for(var/sound/S in client.SoundQuery())
		if(S.channel == chan)
			S.status |= SOUND_UPDATE
			S.status &= ~SOUND_MUTE
			SEND_SOUND(src, S)
			S.status &= ~SOUND_UPDATE

/mob/proc/mute_sound(sound/S)
	if(!client)
		return
	if(!S)
		return
	S.status |= SOUND_MUTE | SOUND_UPDATE
	SEND_SOUND(src, S)
	S.status &= ~SOUND_UPDATE

/mob/proc/unmute_sound(sound/S)
	if(!client)
		return
	if(!S)
		return
	S.status |= SOUND_UPDATE
	S.status &= ~SOUND_MUTE
	SEND_SOUND(src, S)
	S.status &= ~SOUND_UPDATE

/mob/proc/update_sound_volume(sound/S, vol)
	if(!client)
		return
	if(!S)
		return
	if(vol)
		S.volume = vol
		S.status |= SOUND_UPDATE
		S.status &= ~SOUND_MUTE
		SEND_SOUND(src, S)
		S.status &= ~SOUND_UPDATE

/mob/proc/update_music_volume(chan, vol)
	if(client)
		if(client.musicfading)
			if(vol > client.musicfading)
				return
	if(vol)
		for(var/sound/S in client.SoundQuery())
			if(S.channel == chan)
				unmute_sound_channel(chan)
				S.volume = vol
				S.status |= SOUND_UPDATE
				SEND_SOUND(src, S)
				S.status &= ~SOUND_UPDATE
	else
		mute_sound_channel(chan)

/mob/proc/update_channel_volume(chan, vol)
	if(vol)
		for(var/sound/S in client.SoundQuery())
			if(S.channel == chan)
				unmute_sound_channel(chan)
				S.volume = vol
				S.status |= SOUND_UPDATE
				SEND_SOUND(src, S)
				S.status &= ~SOUND_UPDATE

/// Settings of this mob's player, found by ckey while no client is attached; null if none.
/mob/proc/get_player_prefs()
	if(client?.prefs)
		return client.prefs
	return ckey ? GLOB.preferences_datums[ckey] : null

/// Multiplier this mob's player applies to music devices: master volume times the music devices slider.
/mob/proc/music_device_volume_scale()
	var/datum/preferences/prefs = get_player_prefs()
	if(!prefs)
		return 0
	return prefs.read_preference(/datum/preference/numeric/mastervol) * prefs.read_preference(/datum/preference/numeric/music_device_volume) / 10000

/// Music-device slider only; playsound_local applies master volume separately.
/mob/proc/music_device_slider_scale()
	var/datum/preferences/prefs = get_player_prefs()
	if(!prefs)
		return 0
	return prefs.read_preference(/datum/preference/numeric/music_device_volume) * 0.01

/client/proc/playtitlemusic()
	set waitfor = FALSE
	UNTIL(SSticker.login_music) //wait for SSticker init to set the login music

	if(prefs && (prefs.read_preference(/datum/preference/bitwise/toggles) & SOUND_LOBBY))
		SEND_SOUND(src, sound(SSticker.login_music, repeat = 1, wait = 0, volume = prefs.read_preference(/datum/preference/numeric/musicvol), channel = CHANNEL_LOBBYMUSIC)) // MAD JAMS

/proc/get_rand_frequency()
	return rand(43100, 45100) //Frequency stuff only works with 45kbps oggs.

/proc/get_rand_frequency_higher_range()
	return rand(40000, 48100)

/proc/get_sfx(soundin)
	if(islist(soundin))
		soundin = pick(soundin)
	if(istext(soundin))
		switch(soundin)
			if (SFX_SPARKS)
				soundin = pick('sound/effects/sparks1.ogg','sound/effects/sparks2.ogg','sound/effects/sparks3.ogg','sound/effects/sparks4.ogg')
			if ("rustle")
				soundin = pick('sound/foley/equip/rummaging-01.ogg','sound/foley/equip/rummaging-02.ogg','sound/foley/equip/rummaging-03.ogg')
			if ("bodyfall")
				soundin = pick('sound/foley/bodyfall (1).ogg','sound/foley/bodyfall (2).ogg','sound/foley/bodyfall (3).ogg','sound/foley/bodyfall (4).ogg')
			if ("clothwipe")
				soundin = pick('sound/foley/cloth_wipe (1).ogg','sound/foley/cloth_wipe (2).ogg','sound/foley/cloth_wipe (3).ogg')
			if ("glassbreak")
				soundin = pick('sound/combat/hits/onglass/glassbreak (1).ogg','sound/combat/hits/onglass/glassbreak (2).ogg','sound/combat/hits/onglass/glassbreak (3).ogg')
			if ("parrywood")
				soundin = pick('sound/combat/parry/wood/parrywood (1).ogg', 'sound/combat/parry/wood/parrywood (2).ogg', 'sound/combat/parry/wood/parrywood (3).ogg')
			if ("unarmparry")
				soundin = pick('sound/combat/parry/pugilism/unarmparry (1).ogg','sound/combat/parry/pugilism/unarmparry (2).ogg','sound/combat/parry/pugilism/unarmparry (3).ogg')
			if ("dagger")
				soundin = pick('sound/combat/parry/bladed/bladedsmall (1).ogg', 'sound/combat/parry/bladed/bladedsmall (2).ogg', 'sound/combat/parry/bladed/bladedsmall (3).ogg')
			if ("rapier")
				soundin = pick('sound/combat/parry/bladed/bladedthin (1).ogg', 'sound/combat/parry/bladed/bladedthin (2).ogg', 'sound/combat/parry/bladed/bladedthin (3).ogg')
			if ("sword")
				soundin = pick('sound/combat/parry/bladed/bladedmedium (1).ogg', 'sound/combat/parry/bladed/bladedmedium (2).ogg', 'sound/combat/parry/bladed/bladedmedium (3).ogg')
			if ("largeblade")
				soundin = pick('sound/combat/parry/bladed/bladedlarge (1).ogg', 'sound/combat/parry/bladed/bladedlarge (2).ogg', 'sound/combat/parry/bladed/bladedlarge (3).ogg')
			if ("unsheathe_sword")
				soundin = pick('sound/foley/equip/swordsmall1.ogg', 'sound/foley/equip/swordsmall2.ogg')
			if ("brandish_blade")
				soundin = pick('sound/foley/equip/swordlarge1.ogg', 'sound/foley/equip/swordlarge2.ogg')
			if ("burn")
				soundin = pick('sound/combat/hits/burn (1).ogg','sound/combat/hits/burn (2).ogg')
			if ("nodmg")
				soundin = pick('sound/combat/hits/nodmg (1).ogg','sound/combat/hits/nodmg (2).ogg')
			if ("plantcross")
				soundin = pick('sound/foley/plantcross1.ogg','sound/foley/plantcross2.ogg','sound/foley/plantcross3.ogg','sound/foley/plantcross4.ogg')
			if ("smashlimb")
				soundin = pick('sound/combat/hits/smashlimb (1).ogg','sound/combat/hits/smashlimb (2).ogg','sound/combat/hits/smashlimb (3).ogg')
			if("genblunt")
				soundin = pick('sound/combat/hits/blunt/genblunt (1).ogg','sound/combat/hits/blunt/genblunt (2).ogg','sound/combat/hits/blunt/genblunt (3).ogg')
			if("wetbreak")
				soundin = pick('sound/combat/fracture/fracturewet (1).ogg',
'sound/combat/fracture/fracturewet (2).ogg',
'sound/combat/fracture/fracturewet (3).ogg')
			if("fracturedry")
				soundin = pick('sound/combat/fracture/fracturedry (1).ogg',
'sound/combat/fracture/fracturedry (2).ogg',
'sound/combat/fracture/fracturedry (3).ogg')
			if("headcrush")
				soundin = pick('sound/combat/fracture/headcrush (1).ogg',
'sound/combat/fracture/headcrush (2).ogg',
'sound/combat/fracture/headcrush (3).ogg',
'sound/combat/fracture/headcrush (4).ogg')
			if("punch")
				soundin = pick('sound/combat/hits/punch/punch (1).ogg','sound/combat/hits/punch/punch (2).ogg','sound/combat/hits/punch/punch (3).ogg')
			if("punch_hard")
				soundin = pick('sound/combat/hits/punch/punch_hard (1).ogg','sound/combat/hits/punch/punch_hard (2).ogg','sound/combat/hits/punch/punch_hard (3).ogg')
			if("smallslash")
				soundin = pick('sound/combat/hits/bladed/smallslash (1).ogg', 'sound/combat/hits/bladed/smallslash (2).ogg', 'sound/combat/hits/bladed/smallslash (3).ogg')
			//if("fart")
			//	soundin = pick('sound/vo/fart1.ogg','sound/vo/fart2.ogg','sound/vo/fart3.ogg')
			if("woodimpact")
				soundin = pick('sound/combat/hits/onwood/woodimpact (1).ogg','sound/combat/hits/onwood/woodimpact (2).ogg')
			if("bubbles")
				soundin = pick('sound/foley/bubb (1).ogg','sound/foley/bubb (2).ogg','sound/foley/bubb (3).ogg','sound/foley/bubb (4).ogg','sound/foley/bubb (5).ogg')
			if("parrywood")
				soundin = pick('sound/combat/parry/wood/parrywood (1).ogg','sound/combat/parry/wood/parrywood (2).ogg','sound/combat/parry/wood/parrywood (3).ogg')
			if("whiz")
				soundin = pick('sound/foley/whiz (1).ogg','sound/foley/whiz (2).ogg','sound/foley/whiz (3).ogg','sound/foley/whiz (4).ogg')
			if("genslash")
				soundin = pick('sound/combat/hits/bladed/genslash (1).ogg','sound/combat/hits/bladed/genslash (2).ogg','sound/combat/hits/bladed/genslash (3).ogg')
			if("bladewooshsmall")
				soundin = pick('sound/combat/wooshes/bladed/wooshsmall (1).ogg','sound/combat/wooshes/bladed/wooshsmall (2).ogg','sound/combat/wooshes/bladed/wooshsmall (3).ogg')
			if("bluntwooshmed")
				soundin = pick('sound/combat/wooshes/blunt/wooshmed (1).ogg','sound/combat/wooshes/blunt/wooshmed (2).ogg','sound/combat/wooshes/blunt/wooshmed (3).ogg')
			if("bluntwooshlarge")
				soundin = pick('sound/combat/wooshes/blunt/wooshlarge (1).ogg','sound/combat/wooshes/blunt/wooshlarge (2).ogg','sound/combat/wooshes/blunt/wooshlarge (3).ogg')
			if("punchwoosh")
				soundin = pick('sound/combat/wooshes/punch/punchwoosh (1).ogg','sound/combat/wooshes/punch/punchwoosh (2).ogg','sound/combat/wooshes/punch/punchwoosh (3).ogg')
			if("changeling_absorb") // turn these into defines
				soundin = pick(
					'sound/surgery/changeling_absorb/changeling_absorb1.ogg',
					'sound/surgery/changeling_absorb/changeling_absorb2.ogg',
					'sound/surgery/changeling_absorb/changeling_absorb3.ogg',
					'sound/surgery/changeling_absorb/changeling_absorb4.ogg',
					'sound/surgery/changeling_absorb/changeling_absorb5.ogg',
				)
			if(SFX_CHAIN_STEP)
				soundin = pick('sound/foley/footsteps/armor/chain (1).ogg',\
							'sound/foley/footsteps/armor/chain (2).ogg',\
							'sound/foley/footsteps/armor/chain (3).ogg',\
							)
			if(SFX_PLATE_STEP)
				soundin = pick('sound/foley/footsteps/armor/plate (1).ogg',\
							'sound/foley/footsteps/armor/plate (2).ogg',\
							'sound/foley/footsteps/armor/plate (3).ogg',\
							)
			if(SFX_PLATE_COAT_STEP)
				soundin = pick('sound/foley/footsteps/armor/coatplates (1).ogg',\
							'sound/foley/footsteps/armor/coatplates (2).ogg',\
							'sound/foley/footsteps/armor/coatplates (3).ogg',\
							)
			if(SFX_JINGLE_BELLS)
				soundin = pick('sound/items/jinglebell (1).ogg',\
							'sound/items/jinglebell (2).ogg',\
							'sound/items/jinglebell (3).ogg',\
							'sound/items/jinglebell (4).ogg',\
							)
			if(SFX_COLLARJINGLE)
				soundin = pick('sound/items/jinglebell (1).ogg',\
							'sound/items/jinglebell (2).ogg',\
							'sound/items/jinglebell (3).ogg',\
							'sound/items/jinglebell (4).ogg',\
							)
			if(SFX_INQUIS_BOOT_STEP)
				soundin = pick('sound/foley/footsteps/armor/inquisitorboot (1).ogg',\
							'sound/foley/footsteps/armor/inquisitorboot (2).ogg',\
							'sound/foley/footsteps/armor/inquisitorboot (3).ogg',\
							'sound/foley/footsteps/armor/inquisitorboot (4).ogg'\
							)
			if(SFX_POWER_ARMOR_STEP)
				soundin = pick('sound/foley/footsteps/armor/powerarmor (1).ogg',\
							'sound/foley/footsteps/armor/powerarmor (2).ogg',\
							'sound/foley/footsteps/armor/powerarmor (3).ogg',\
							)
			if(SFX_WATCH_BOOT_STEP)
				soundin = pick('sound/foley/footsteps/armor/heavy-footstep (1).ogg',\
							'sound/foley/footsteps/armor/heavy-footstep (2).ogg',\
							'sound/foley/footsteps/armor/heavy-footstep (3).ogg',\
							'sound/foley/footsteps/armor/heavy-footstep (4).ogg',\
							'sound/foley/footsteps/armor/heavy-footstep (5).ogg'\
							)
			if(SFX_CAT_MEOW)
				soundin = pickweight(list(
					'sound/vo/cat/cat_meow1.ogg' = 33,
					'sound/vo/cat/cat_meow2.ogg' = 33,
					'sound/vo/cat/cat_meow3.ogg' = 33,
					'sound/vo/cat/oranges_meow1.ogg' = 1,
				))
			if(SFX_CAT_PURR)
				soundin = pick(
					'sound/vo/cat/cat_purr1.ogg',
					'sound/vo/cat/cat_purr2.ogg',
					'sound/vo/cat/cat_purr3.ogg',
					'sound/vo/cat/cat_purr4.ogg',
				)
			if(SFX_EGG_HATCHING)
				soundin = pick(
					'sound/foley/egg_hatching/egghatching1.ogg',
					'sound/foley/egg_hatching/egghatching2.ogg',
					'sound/foley/egg_hatching/egghatching3.ogg',
				)
			if(SFX_DEFAULT_FISH_SLAP)
				soundin = pick(
					'sound/mobs/non-humanoids/fish/fish_slap1.ogg',
				)

			if(SFX_ALT_FISH_SLAP)
				soundin = pick(
					'sound/mobs/non-humanoids/fish/fish_slap2.ogg',
				)
			if(SFX_REEL)
				soundin = pick(
					'sound/items/reel/reel1.ogg',
					'sound/items/reel/reel2.ogg',
					'sound/items/reel/reel3.ogg',
					'sound/items/reel/reel4.ogg',
					'sound/items/reel/reel5.ogg',
				)
	return soundin
