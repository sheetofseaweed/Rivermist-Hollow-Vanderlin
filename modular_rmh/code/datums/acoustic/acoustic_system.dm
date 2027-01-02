/*
 * Shared acoustic-system state.
 *
 * This datum is the single cache owner for both direct and full-propagation
 * sound events. Playback and geometry invalidation must use this same datum.
 */

GLOBAL_DATUM_INIT(acoustic_system, /datum/acoustic_system, new)


/datum/acoustic_system
	var/list/room_profile_cache = list()
	/// Resolved turf -> room profile. Valid only for the topology/profile generations below.
	var/list/m2_room_profile_by_turf = list()
	var/m2_room_profile_cache_topology_generation = -1
	var/m2_room_profile_cache_profile_generation = -1
	var/m2_room_profile_turf_cache_hits = 0
	var/m2_room_profile_turf_cache_misses = 0
	var/m2_max_room_profile_turf_cache_entries = 65536
	var/list/event_profile_cache = list()
	/// Cached immutable bank datums, keyed by their declared type path.
	var/list/ammunition_soundbank_cache = list()

	/// Compartment and portal topology.
	var/list/m2_compartment_by_turf = list()
	var/list/m2_portal_by_turf = list()
	/// Positive and negative portal-structure lookups, valid for one topology generation.
	var/list/m2_portal_structure_cache = list()
	var/m2_portal_structure_cache_hits = 0
	var/m2_portal_structure_cache_misses = 0
	var/list/m2_dirty_turfs = list()
	/// Turfs in oversized regions that cannot be represented as complete compartments.
	/// Values are topology generations; entries are invalidated with topology.
	var/list/m2_unresolved_compartment_by_turf = list()

	var/m2_topology_generation = 1
	/// Changes whenever an area's or turf's acoustic room-profile assignment changes at runtime.
	var/m2_room_profile_generation = 1
	var/m2_room_profile_invalidations = 0
	var/m2_room_profile_cache_entries_cleared = 0
	var/m2_last_room_profile_invalidation = "No room-profile invalidation recorded."
	var/m2_compartment_scan_limit = 2048

	/// Route caches.
	var/list/m2_boundary_cache = list()
	var/list/m2_direct_cache = list()
	var/list/m2_propagation_cache = list()

	var/m2_direct_cache_tick = -1
	var/m2_route_cache_tick = -1

	/// Hard limits prevent one event from monopolizing a tick.
	var/m2_max_route_expansions = 2048
	/// Maximum nondominated distance/transmission labels retained per turf.
	var/m2_max_route_labels_per_turf = 6
	var/m2_route_labels_truncated = FALSE
	/// Route-map cache is bounded by both map count and approximate turf-entry count.
	var/m2_max_route_cache_entries = 64
	var/m2_max_route_cache_turf_entries = 24000
	var/m2_route_cache_turf_entries = 0
	var/m2_route_cache_peak_turf_entries = 0
	var/m2_route_cache_clock = 0
	/// Portal turf -> list of cached propagation keys whose search examined that portal.
	var/list/m2_route_cache_portal_dependencies = list()
	var/m2_route_cache_hits = 0
	var/m2_route_cache_misses = 0
	var/m2_route_cache_evictions = 0
	var/m2_route_cache_entries_invalidated = 0
	var/m2_portal_state_invalidations = 0
	var/m2_route_searches = 0
	var/m2_route_expansions_total = 0
	var/m2_route_searches_truncated = 0
	var/m2_route_search_time_ds_total = 0
	var/m2_route_search_time_ds_max = 0
	/// Spatial-grid listener discovery counters for full propagation dispatch.
	var/m2_listener_candidate_searches = 0
	var/m2_listener_grid_z_levels_scanned = 0
	var/m2_listener_grid_cells_scanned = 0
	var/m2_listener_candidates_scanned = 0
	var/m2_listener_candidates_reached = 0
	var/m2_listener_fallback_global_scans = 0
	var/m2_listener_discovery_time_ds_total = 0
	var/m2_listener_discovery_time_ds_max = 0
	/// Route-map-derived listener bounds are reusable; live listener discovery is not.
	var/m2_listener_bounds_cache_hits = 0
	var/m2_listener_bounds_cache_misses = 0
	var/m2_listener_bounds_turfs_scanned = 0
	var/m2_last_route_search_status = "NOT_RUN"
	var/m2_last_route_search_source = "none"
	var/m2_last_route_search_radius = 0
	var/m2_last_route_search_expanded = 0
	var/m2_last_route_search_pending = 0
	/// Geometry changes currently invalidate the global propagation cache.
	var/m2_geometry_invalidations = 0
	/// Geometry changes are coalesced until the next topology read. This avoids
	/// rebuilding the entire map once per atom during map setup or batch edits.
	var/m2_topology_dirty = FALSE
	var/m2_topology_rebuilds = 0
	var/m2_route_cache_entries_cleared = 0
	var/m2_last_geometry_invalidation = "No geometry invalidation recorded."
	/// Strict musket magazine rejects generic same-caliber rounds.
	var/m2_musket_mag_rejected_casings = 0
	var/m2_last_musket_mag_rejection = "No incompatible casing rejected."

	/// Shot-tail diagnostics. These counters are intentionally cheap and inspectable.
	var/m2_tail_events_attempted = 0
	var/m2_tail_missing_bank = 0
	var/m2_tail_missing_room_key = 0
	var/m2_tail_missing_sound = 0
	var/m2_tail_no_channel = 0
	var/m2_tail_no_candidates = 0
	var/m2_tail_no_delivery = 0
	var/m2_tail_submitted_to_clients = 0
	var/m2_last_tail_diagnostic = "No tail dispatch yet."
	var/turf/m2_last_tail_source_turf

	/// Admin stress-test state. The workload is deliberately zero-volume and bounded.
	var/m2_stress_test_active = FALSE
	var/m2_stress_test_stop_requested = FALSE
	var/m2_stress_test_events = 0
	var/m2_stress_test_candidates = 0
	var/m2_stress_test_submitted = 0
	var/m2_stress_test_cpu_ms_total = 0
	var/m2_stress_test_cpu_ms_peak = 0
	var/m2_stress_test_last_summary = "No acoustic stress test has run."

	var/debug_enabled = FALSE

	/// Integration contract state. READY is latched after the required RMH services and registries pass validation.
	var/m2_integration_status = "UNCHECKED"
	var/m2_integration_validation_attempts = 0
	var/m2_integration_validation_failures = 0
	var/m2_integration_last_diagnostic = "Integration contract has not been checked."


/**
 * Validate the content contract that makes this acoustic implementation an
 * RMH subsystem rather than a generic drop-in library. These paths are real
 * RMH profile and soundbank definitions; keeping them explicit also makes
 * their compile-time relationship visible to maintainers.
 *
 * The caller supplies an output list so unit tests can inspect failures
 * without changing the live global subsystem's diagnostics.
 */
/datum/acoustic_system/proc/m2_validate_content_contract(list/failures, list/event_profile_types = null, list/room_profile_types = null, soundbank_type = null)
	if(!islist(failures))
		return FALSE

	// Optional injected type lists let regression tests exercise broken content
	// contracts without deleting or mutating live project definitions.
	if(!islist(event_profile_types))
		event_profile_types = list(
			/datum/acoustic_event_profile/world_sound,
			/datum/acoustic_event_profile/machinery,
			/datum/acoustic_event_profile/ambient_loop,
			/datum/acoustic_event_profile/weapon_report,
			/datum/acoustic_event_profile/weapon_tail,
		)
	if(!islist(room_profile_types))
		room_profile_types = list(
			/datum/acoustic_room_profile/default,
			/datum/acoustic_room_profile/indoor,
			/datum/acoustic_room_profile/outdoor,
			/datum/acoustic_room_profile/urban_town,
			/datum/acoustic_room_profile/urban_city,
			/datum/acoustic_room_profile/large,
			/datum/acoustic_room_profile/reflective,
			/datum/acoustic_room_profile/tunnel,
			/datum/acoustic_room_profile/dull,
		)
	if(isnull(soundbank_type))
		soundbank_type = list(
			/datum/acoustic_soundbank/musket_ball,
			/datum/acoustic_soundbank/cannon_report,
		)

	for(var/profile_type as anything in event_profile_types)
		if(!ispath(profile_type, /datum/acoustic_event_profile))
			failures += "Invalid or missing RMH event profile [profile_type]."

	for(var/profile_type as anything in room_profile_types)
		if(!ispath(profile_type, /datum/acoustic_room_profile))
			failures += "Invalid or missing RMH room profile [profile_type]."

	var/list/soundbank_types = islist(soundbank_type) ? soundbank_type : list(soundbank_type)
	for(var/bank_type as anything in soundbank_types)
		if(!ispath(bank_type, /datum/acoustic_soundbank))
			failures += "Invalid or missing RMH acoustic soundbank [bank_type]."

	return !length(failures)


/**
 * Validate the actual host services used by the acoustic pipeline. Optional
 * service arguments make each missing/wrong-service path independently
 * testable without changing global subsystem references.
 */
/datum/acoustic_system/proc/m2_validate_host_contract(list/failures, sound_service = SSsounds, spatial_service = SSspatial_grid, mob_service = SSmobs)
	if(!islist(failures))
		return FALSE

	// DreamMaker does not accept a leading-slash type declaration in a proc
	// argument. Keep the injectable arguments untyped, then assign them to
	// explicitly typed locals before accessing subsystem-specific members.
	var/datum/controller/subsystem/sounds/typed_sound_service
	var/datum/controller/subsystem/spatial_grid/typed_spatial_service
	var/datum/controller/subsystem/mobs/typed_mob_service

	if(istype(sound_service, /datum/controller/subsystem/sounds))
		typed_sound_service = sound_service
	if(istype(spatial_service, /datum/controller/subsystem/spatial_grid))
		typed_spatial_service = spatial_service
	if(istype(mob_service, /datum/controller/subsystem/mobs))
		typed_mob_service = mob_service

	if(!typed_sound_service)
		failures += "RMH Sounds subsystem is unavailable or has the wrong type."
	else
		if(!typed_sound_service.initialized)
			failures += "RMH Sounds subsystem has not initialized."
		if(!islist(typed_sound_service.using_channels) || !islist(typed_sound_service.channel_list))
			failures += "RMH Sounds channel registry is not ready."

	if(!typed_spatial_service)
		failures += "RMH Spatial Grid subsystem is unavailable or has the wrong type."
	else
		if(!typed_spatial_service.initialized)
			failures += "RMH Spatial Grid subsystem has not initialized."
		if(!islist(typed_spatial_service.grids_by_z_level) || !length(typed_spatial_service.grids_by_z_level))
			failures += "RMH Spatial Grid level registry is unavailable or empty."

	if(!typed_mob_service)
		failures += "RMH Mobs subsystem is unavailable or has the wrong type."
	else if(!islist(typed_mob_service.dead_players_by_zlevel))
		failures += "RMH observer-by-z-level registry is unavailable."

	return !length(failures)


/**
 * Validate the live RMH integration once it is ready. Failed checks are
 * retried on later profiled sounds so startup ordering is tolerated. A
 * successful result is latched because these host services and static
 * content definitions are not expected to be hot-swapped during a round.
 */
/datum/acoustic_system/proc/m2_validate_integration_contract()
	if(m2_integration_status == "READY")
		return TRUE

	m2_integration_validation_attempts++
	var/list/failures = list()
	m2_validate_host_contract(failures)
	m2_validate_content_contract(failures)
	if(length(failures))
		m2_integration_status = "DEGRADED"
		m2_integration_validation_failures++
		m2_integration_last_diagnostic = jointext(failures, " | ")
		return FALSE

	m2_integration_status = "READY"
	m2_integration_last_diagnostic = "RMH core services and modular acoustic definitions validated."
	return TRUE


/datum/acoustic_system/proc/get_room_profile(turf/source_turf)
	if(!source_turf)
		return null
	// Debug selectors and host callbacks may provide an atom even though the
	// resolver is turf-based. Normalize it before touching turf-only fields.
	if(!isturf(source_turf))
		source_turf = get_turf(source_turf)
	if(!source_turf)
		return null
	m2_ensure_topology_current()

	// The result depends on the turf/area override, physical compartment
	// classification and the current profile generation. Cache that resolved
	// datum per turf so route expansion does not repeatedly call get_area(),
	// resolve area modes and look up the compartment for the same turf.
	if(m2_room_profile_cache_topology_generation != m2_topology_generation || m2_room_profile_cache_profile_generation != m2_room_profile_generation)
		m2_room_profile_by_turf.Cut()
		m2_room_profile_cache_topology_generation = m2_topology_generation
		m2_room_profile_cache_profile_generation = m2_room_profile_generation

	var/datum/acoustic_room_profile/cached_turf_profile = m2_room_profile_by_turf[source_turf]
	if(cached_turf_profile)
		m2_room_profile_turf_cache_hits++
		return cached_turf_profile

	m2_room_profile_turf_cache_misses++
	var/profile_type = source_turf.acoustic_room_profile
	var/area/source_area
	if(!profile_type)
		source_area = get_area(source_turf)
	if(!profile_type && source_area)
		if(source_area.acoustic_profile_mode == ACOUSTIC_MODE_OVERRIDE && ispath(source_area.acoustic_room_profile, /datum/acoustic_room_profile))
			profile_type = source_area.acoustic_room_profile
		else
			var/datum/acoustic_compartment/room = m2_get_or_create_compartment(source_turf)
			if(room && room.m2_complete && room.m2_profile_type)
				profile_type = room.m2_profile_type
			else if(source_area.acoustic_profile_mode == ACOUSTIC_MODE_HINT && ispath(source_area.acoustic_room_profile, /datum/acoustic_room_profile))
				// Oversized/unresolved geometry falls back to the mapper's semantic hint.
				profile_type = source_area.acoustic_room_profile

	if(!profile_type)
		profile_type = /datum/acoustic_room_profile/default
	if(!ispath(profile_type, /datum/acoustic_room_profile))
		profile_type = /datum/acoustic_room_profile/default

	var/datum/acoustic_room_profile/cached_profile = room_profile_cache[profile_type]
	if(!cached_profile)
		cached_profile = new profile_type
		room_profile_cache[profile_type] = cached_profile

	// Keep the per-turf memo bounded. A large round can visit many unique
	// sources; clearing this small derived cache is safer than unbounded growth.
	if(length(m2_room_profile_by_turf) >= m2_max_room_profile_turf_cache_entries)
		m2_room_profile_by_turf.Cut()
	m2_room_profile_by_turf[source_turf] = cached_profile
	return cached_profile


/**
 * Change a room-profile assignment at runtime without rebuilding physical
 * compartments or portal topology. Static map assignments should continue to
 * use type definitions; runtime changes must pass through this proc so both
 * direct and full propagation caches cannot retain stale room transmission.
 *
 * Pass a turf to set a local override, or an area to change its default.
 * A null profile type removes the local override / restores the default.
 */
/datum/acoustic_system/proc/m2_set_room_profile(atom/target, profile_type)
	if(!target)
		return FALSE
	if(!isnull(profile_type) && !ispath(profile_type, /datum/acoustic_room_profile))
		return FALSE

	if(istype(target, /turf))
		var/turf/profile_turf = target
		profile_turf.acoustic_room_profile = profile_type
	else if(istype(target, /area))
		var/area/profile_area = target
		profile_area.acoustic_room_profile = profile_type
		profile_area.acoustic_profile_mode = isnull(profile_type) ? ACOUSTIC_MODE_AUTO : ACOUSTIC_MODE_OVERRIDE
	else
		return FALSE

	m2_invalidate_room_profile_caches(target)
	return TRUE


/**
 * Room profiles describe the acoustic medium entered by a route. Their band
 * coefficients are applied once at the source and once on each transition
 * into a different profile type. Re-entering a profile is another room-entry
 * event and therefore applies that profile again. This is intentionally not
 * a per-turf loss model: crossing many tiles inside one room adds no further
 * room-profile attenuation.
 *
 * Room-profile changes do not alter physical geometry, so invalidate only
 * propagation results rather than rebuilding compartments and portal graphs.
 */
/datum/acoustic_system/proc/m2_invalidate_room_profile_caches(atom/changed_target)
	var/entries_before_clear = length(m2_propagation_cache)
	m2_room_profile_generation++
	m2_room_profile_by_turf.Cut()
	m2_room_profile_cache_profile_generation = m2_room_profile_generation
	m2_room_profile_turf_cache_hits = 0
	m2_room_profile_turf_cache_misses = 0
	m2_room_profile_invalidations++
	m2_room_profile_cache_entries_cleared += entries_before_clear
	// Room profiles affect cached boundary transmission as well as complete
	// route maps. Clear through the shared helper so the LRU weight and reverse
	// portal-dependency index remain consistent.
	clear_m2_route_caches()
	if(istype(changed_target, /area))
		var/area/changed_area = changed_target
		var/list/reclassified_compartments = list()
		for(var/turf/assigned_turf as anything in m2_compartment_by_turf)
			if(get_area(assigned_turf) != changed_area)
				continue
			var/datum/acoustic_compartment/affected_compartment = m2_compartment_by_turf[assigned_turf]
			if(!affected_compartment || reclassified_compartments[affected_compartment])
				continue
			reclassified_compartments[affected_compartment] = TRUE
			m2_classify_compartment(affected_compartment)
	var/changed_type = changed_target ? changed_target.type : "unknown"
	m2_last_room_profile_invalidation = "[changed_type]; room profile generation now [m2_room_profile_generation]; propagation entries cleared=[entries_before_clear]."
	return TRUE


/**
 * Build and retain only route-derived listener search bounds. The route map is
 * generation-keyed by m2_get_full_transmission_map(), so these bounds remain
 * valid for the map's lifetime. Listener positions and sense anchors are
 * deliberately NOT cached: playsound() rediscovers those from the live grid
 * on every refresh.
 */
/datum/acoustic_system/proc/m2_get_listener_discovery_bounds(list/transmission_map)
	if(!islist(transmission_map))
		return null

	var/list/cached_discovery = transmission_map["_acoustic_listener_discovery"]
	if(islist(cached_discovery))
		m2_listener_bounds_cache_hits++
		return cached_discovery

	m2_listener_bounds_cache_misses++
	var/list/bounds_by_z = list()
	var/list/z_levels = list()
	var/route_turfs = 0
	for(var/route_key in transmission_map)
		if(!isturf(route_key))
			continue
		var/turf/reached_turf = route_key
		z_levels |= reached_turf.z
		route_turfs++
		m2_listener_bounds_turfs_scanned++
		var/z_key = "[reached_turf.z]"
		var/list/z_bounds = bounds_by_z[z_key]
		if(!z_bounds)
			z_bounds = list(
				"anchor" = reached_turf,
				"min_x" = reached_turf.x,
				"max_x" = reached_turf.x,
				"min_y" = reached_turf.y,
				"max_y" = reached_turf.y
			)
			bounds_by_z[z_key] = z_bounds
		else
			z_bounds["min_x"] = min(z_bounds["min_x"], reached_turf.x)
			z_bounds["max_x"] = max(z_bounds["max_x"], reached_turf.x)
			z_bounds["min_y"] = min(z_bounds["min_y"], reached_turf.y)
			z_bounds["max_y"] = max(z_bounds["max_y"], reached_turf.y)

	var/list/discovery = list(
		"bounds_by_z" = bounds_by_z,
		"z_levels" = z_levels,
		"route_turfs" = route_turfs
	)
	transmission_map["_acoustic_listener_discovery"] = discovery
	return discovery


/datum/acoustic_system/proc/get_event_profile(profile_type)
	if(!profile_type || !ispath(profile_type, /datum/acoustic_event_profile))
		return null

	var/datum/acoustic_event_profile/cached_profile = event_profile_cache[profile_type]
	if(cached_profile)
		return cached_profile

	cached_profile = new profile_type
	event_profile_cache[profile_type] = cached_profile

	return cached_profile


/// Accept an event profile datum or an event profile path.
/datum/acoustic_system/proc/resolve_event_profile(profile_or_type)
	if(istype(profile_or_type, /datum/acoustic_event_profile))
		return profile_or_type

	return get_event_profile(profile_or_type)


/datum/acoustic_system/proc/get_direct_room_gain(turf/source_turf, datum/acoustic_event_profile/event_profile)
	var/datum/acoustic_room_profile/room_profile = get_room_profile(source_turf)
	if(!room_profile)
		return 1

	var/gain = room_profile.room_level_gain

	if(event_profile)
		gain *= event_profile.room_gain_multiplier

	return max(gain, 0)


/**
 * playsound_local modifies sound datums during delivery.
 * Every listener must receive an independent sound datum.
 */
/datum/acoustic_system/proc/clone_sound(sound/original)
	if(!original)
		return null

	var/sound/copy = sound(original.file)

	copy.repeat = original.repeat
	copy.wait = original.wait
	copy.channel = original.channel
	copy.volume = original.volume
	copy.frequency = original.frequency
	copy.len = original.len
	copy.offset = original.offset
	copy.pan = original.pan
	copy.priority = original.priority
	copy.status = original.status
	copy.x = original.x
	copy.y = original.y
	copy.z = original.z
	copy.falloff = original.falloff
	copy.environment = original.environment
	copy.echo = original.echo
	copy.atom = original.atom
	copy.transform = original.transform
	copy.params = original.params

	return copy


/**
 * Resolves only the bank explicitly assigned to the fired casing.
 * There is deliberately no caliber, projectile, or weapon fallback.
 */
/datum/acoustic_system/proc/get_ammunition_soundbank(obj/item/ammo_casing/ammunition, was_suppressed = FALSE)
	if(!ammunition)
		return null

	var/bank_type = was_suppressed ? ammunition.acoustic_soundbank_suppressed : ammunition.acoustic_soundbank
	return get_ammunition_soundbank_type(bank_type)


/datum/acoustic_system/proc/get_ammunition_soundbank_type(bank_type)
	if(!ispath(bank_type, /datum/acoustic_soundbank))
		return null

	var/datum/acoustic_soundbank/cached_bank = ammunition_soundbank_cache[bank_type]
	if(cached_bank)
		return cached_bank

	cached_bank = new bank_type
	ammunition_soundbank_cache[bank_type] = cached_bank
	return cached_bank


/**
 * Exact room-tail lookup. Missing room keys intentionally produce no tail.
 */
/datum/acoustic_system/proc/get_ammunition_room_tail(obj/item/ammo_casing/ammunition, datum/acoustic_room_profile/room_profile, was_suppressed = FALSE)
	if(!room_profile || !room_profile.room_sound_tail)
		return null

	var/datum/acoustic_soundbank/bank = get_ammunition_soundbank(ammunition, was_suppressed)
	if(!bank || !islist(bank.room_tails))
		return null

	return bank.room_tails[room_profile.room_sound_tail]


/datum/acoustic_system/proc/clear_m2_route_caches()
	m2_boundary_cache.Cut()
	m2_direct_cache.Cut()
	m2_propagation_cache.Cut()
	m2_route_cache_portal_dependencies.Cut()
	m2_route_cache_turf_entries = 0
	m2_direct_cache_tick = world.time
	m2_route_cache_tick = world.time


/// Geometry is stable while atoms are being created by the map loader. Avoid
/// clearing acoustic caches once per map atom; the first runtime mutation will
/// invalidate them after SSatoms has entered its normal state.
/datum/acoustic_system/proc/m2_geometry_invalidation_enabled()
	return SSatoms && SSatoms.initialized == INITIALIZATION_INNEW_REGULAR


/datum/acoustic_system/proc/reset_m2_topology()
	m2_topology_generation++
	m2_topology_dirty = FALSE
	m2_topology_rebuilds++

	for(var/turf/T as anything in m2_compartment_by_turf)
		var/datum/acoustic_compartment/C = m2_compartment_by_turf[T]
		if(C && !QDELETED(C))
			qdel(C)

	for(var/turf/P_turf as anything in m2_portal_by_turf)
		var/datum/acoustic_portal/P = m2_portal_by_turf[P_turf]
		if(P && !QDELETED(P))
			qdel(P)

	m2_compartment_by_turf.Cut()
	m2_portal_by_turf.Cut()
	m2_portal_structure_cache.Cut()
	m2_room_profile_by_turf.Cut()
	m2_room_profile_cache_topology_generation = m2_topology_generation
	m2_dirty_turfs.Cut()
	m2_unresolved_compartment_by_turf.Cut()

	clear_m2_route_caches()

