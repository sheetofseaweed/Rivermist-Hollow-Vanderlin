/*
 * Firearm acoustic integration.
 *
 * Reports are emitted by the gun. Reflection tails are selected exclusively
 * from the exact casing that was fired. A multi-pellet casing reaches this
 * dispatch once because gun.process_fire() calls shoot_live_shot() once after
 * fire_casing() succeeds.
 */

/obj/item/gun
	/// Exact casing captured before fire_casing() consumes its loaded projectile.
	var/obj/item/ammo_casing/acoustic_firing_casing = null
	/// Type path snapshot for diagnostics after the casing is consumed.
	var/acoustic_firing_casing_type = null
	/// Soundbank type snapshotted before fire_casing() can delete the casing.
	var/acoustic_firing_soundbank_type = null
	/// One reusable playback channel per gun, avoiding channel churn during automatic fire.
	var/acoustic_tail_channel = null
	/// Timer that releases the reserved channel after the current tail has ended.
	var/acoustic_tail_timer = null


/// Plays the casing's exact room-tail entry. No bank or key means no tail.
/obj/item/gun/proc/play_fire_sound_tail(turf/firing_origin, was_suppressed = FALSE, obj/item/ammo_casing/fired_ammunition = null, fired_casing_type = null)
	if(!firing_origin)
		return FALSE

	var/datum/acoustic_system/acoustics = GLOB.acoustic_system
	if(!acoustics)
		return FALSE
	if(!acoustics.m2_validate_integration_contract())
		acoustics.m2_last_tail_diagnostic = "Tail suppressed: RMH acoustic integration contract is not ready. [acoustics.m2_integration_last_diagnostic]"
		return FALSE
	acoustics.m2_tail_events_attempted++
	acoustics.m2_last_tail_source_turf = firing_origin
	acoustics.m2_last_tail_diagnostic = "Tail dispatch started."

	var/bank_type = acoustic_firing_soundbank_type
	if(!bank_type && fired_ammunition && !QDELETED(fired_ammunition))
		bank_type = was_suppressed ? fired_ammunition.acoustic_soundbank_suppressed : fired_ammunition.acoustic_soundbank
	if(!ispath(bank_type, /datum/acoustic_soundbank))
		var/casing_type_text = fired_casing_type || "deleted/none"
		if(fired_ammunition && !QDELETED(fired_ammunition))
			casing_type_text = "[fired_ammunition.type]"
		acoustics.m2_tail_missing_bank++
		acoustics.m2_last_tail_diagnostic = "Missing bank. Casing=[casing_type_text] bank=[bank_type]"
		return FALSE

	var/datum/acoustic_room_profile/source_room = acoustics.get_room_profile(firing_origin)
	var/area/source_area = get_area(firing_origin)
	var/source_area_type = source_area ? source_area.type : "no area"
	if(!source_room)
		acoustics.m2_last_tail_diagnostic = "No source room profile."
		return FALSE

	var/datum/acoustic_soundbank/soundbank = acoustics.get_ammunition_soundbank_type(bank_type)
	if(!soundbank)
		acoustics.m2_last_tail_diagnostic = "Soundbank datum failed to resolve: [bank_type]."
		return FALSE

	var/tail_key = source_room.room_sound_tail
	if(!tail_key)
		acoustics.m2_tail_missing_room_key++
		acoustics.m2_last_tail_diagnostic = "Missing room key. bank=[bank_type] profile=[source_room.type] key=[tail_key]"
		return FALSE

	// Keep room-tail selection in the same ammunition-owned resolver used by
	// the Rimstation implementation. The explicit bank lookup above remains so
	// diagnostics can distinguish a missing bank from a missing room entry.
	var/tail_sound = acoustics.get_ammunition_room_tail(fired_ammunition, source_room, was_suppressed)
	if(!tail_sound && islist(soundbank.room_tails) && soundbank.room_tails[tail_key])
		tail_sound = soundbank.room_tails[tail_key]
	if(!tail_sound)
		acoustics.m2_tail_missing_sound++
		acoustics.m2_last_tail_diagnostic = "Missing sound. bank=[bank_type] key=[tail_key] resource=[tail_sound]"
		return FALSE

	// This fork has no /turf/open/space type. Medium/pressure filtering belongs
	// in the acoustic propagation layer, not in a guessed turf-path check.

	// Keep one reserved channel for this gun; retriggering replaces its previous tail.
	if(!acoustic_tail_channel)
		acoustic_tail_channel = SSsounds.reserve_sound_channel(src)
	if(!acoustic_tail_channel)
		acoustics.m2_tail_no_channel++
		acoustics.m2_last_tail_diagnostic = "Unable to reserve playback channel."
		return FALSE

	if(acoustic_tail_timer)
		deltimer(acoustic_tail_timer)
		acoustic_tail_timer = null

	// The soundbank volume is a floor; the weapon's configured report volume
	// is the reference. The bank multiplier targets the requested 1.5:1 tail-to-report
	// ratio, while respecting BYOND's 100 cap. This is a playback-volume ratio;
	// room gain, wall transmission and distance still affect what a listener hears.
	var/report_volume = max(0, fire_sound_volume)
	var/scaled_tail_volume = round(report_volume * soundbank.tail_report_volume_multiplier)
	var/effective_tail_volume = min(100, max(soundbank.tail_volume, scaled_tail_volume))
	var/achieved_tail_report_ratio = report_volume > 0 ? (effective_tail_volume / report_volume) : 0
	var/tail_volume_headroom_limited = scaled_tail_volume > 100

	var/list/delivery_stats = list()
	playsound(
		firing_origin,
		tail_sound,
		effective_tail_volume,
		FALSE,
		soundbank.tail_range,
		channel = acoustic_tail_channel,
		acoustic_profile = soundbank.tail_acoustic_profile,
		acoustic_delivery_stats = delivery_stats,
		ignore_walls = FALSE,
	)

	// Subsystem sound lengths are deciseconds. Use a safe fallback when rust_g is absent.
	var/tail_lifetime = 30
	if(RUST_G)
		var/tail_duration = SSsounds.get_sound_length(tail_sound)
		if(tail_duration > 0)
			tail_lifetime = max(1, round(tail_duration) + 1)

	acoustic_tail_timer = addtimer(CALLBACK(src, PROC_REF(release_acoustic_tail_channel)), tail_lifetime, TIMER_STOPPABLE)
	var/candidate_count = delivery_stats["candidate_listeners"] || 0
	var/submitted_count = delivery_stats["submitted_listeners"] || 0
	var/source_position = delivery_stats["source_turf"] || "unknown"
	var/audible_distance = delivery_stats["audible_distance"] || 0
	var/propagation_status = delivery_stats["propagation_status"] || "not reported"
	var/propagation_expanded = delivery_stats["propagation_expanded"] || 0
	var/propagation_pending = delivery_stats["propagation_pending"] || 0
	var/list/listener_results = delivery_stats["listener_results"]
	var/list/first_listener_result = null
	if(islist(listener_results) && length(listener_results))
		first_listener_result = listener_results[1]
	var/listener_detail = "no listener result"
	if(islist(first_listener_result))
		listener_detail = "listener=[first_listener_result["listener"]] turf=[first_listener_result["listener_turf"]] route=[first_listener_result["route_distance"]] gain=[round(first_listener_result["transmission_gain"], 0.01)] inputvol=[first_listener_result["requested_volume"]] volume=[first_listener_result["final_volume"]] mastervol=[first_listener_result["master_volume_percent"]] result=[first_listener_result["result"]] channel=[first_listener_result["channel"]] file=[first_listener_result["sound_file"]]"
	if(!candidate_count)
		acoustics.m2_tail_no_candidates++
		acoustics.m2_last_tail_diagnostic = "Tail resolved ([tail_key] -> [tail_sound]) source=[source_position] area=[source_area_type] profile=[source_room.type] audible_distance=[audible_distance] propagation=[propagation_status] expanded=[propagation_expanded] pending=[propagation_pending]; no listeners passed propagation. A partial search does not establish isolation."
		return FALSE
	if(!submitted_count)
		acoustics.m2_tail_no_delivery++
		acoustics.m2_last_tail_diagnostic = "Tail resolved but no local playback was submitted. source=[source_position] area=[source_area_type] profile=[source_room.type] key=[tail_key] candidates=[candidate_count] audible_distance=[audible_distance] [listener_detail]"
		return FALSE
	acoustics.m2_tail_submitted_to_clients++
	acoustics.m2_last_tail_diagnostic = "Submitted [tail_sound] key=[tail_key] source=[source_position] area=[source_area_type] profile=[source_room.type] propagation=[propagation_status] expanded=[propagation_expanded] pending=[propagation_pending] candidates=[candidate_count] submitted=[submitted_count] [listener_detail] casing=[fired_casing_type] bank=[bank_type] report_volume=[report_volume] tail_volume=[effective_tail_volume] tail_multiplier=[soundbank.tail_report_volume_multiplier] achieved_ratio=[round(achieved_tail_report_ratio, 0.01)] headroom_limited=[tail_volume_headroom_limited]"
	return TRUE


/obj/item/gun/proc/release_acoustic_tail_channel()
	acoustic_tail_timer = null
	if(acoustic_tail_channel)
		SSsounds.free_sound_channel(acoustic_tail_channel)
		acoustic_tail_channel = null


/// Cannon fire bypasses /obj/item/gun and therefore needs its own report-tail
/// dispatch. Keep this on the acoustic firearm module so it shares the same
/// room selection, propagation, diagnostics, and volume rules as gun tails.
/obj/structure/cannon
	/// One reusable playback channel for the cannon's reflection tail.
	var/acoustic_tail_channel = null
	/// Timer that releases the reserved channel after the current tail ends.
	var/acoustic_tail_timer = null


/obj/structure/cannon/proc/play_cannon_sound_tail(turf/firing_origin)
	if(!firing_origin)
		return FALSE

	var/datum/acoustic_system/acoustics = GLOB.acoustic_system
	if(!acoustics)
		return FALSE
	if(!acoustics.m2_validate_integration_contract())
		acoustics.m2_last_tail_diagnostic = "Tail suppressed: RMH acoustic integration contract is not ready. [acoustics.m2_integration_last_diagnostic]"
		return FALSE
	acoustics.m2_tail_events_attempted++
	acoustics.m2_last_tail_source_turf = firing_origin
	acoustics.m2_last_tail_diagnostic = "Cannon tail dispatch started."

	var/datum/acoustic_room_profile/source_room = acoustics.get_room_profile(firing_origin)
	var/area/source_area = get_area(firing_origin)
	var/source_area_type = source_area ? source_area.type : "no area"
	if(!source_room)
		acoustics.m2_last_tail_diagnostic = "Cannon tail has no source room profile."
		return FALSE

	var/datum/acoustic_soundbank/soundbank = acoustics.get_ammunition_soundbank_type(/datum/acoustic_soundbank/cannon_report)
	if(!soundbank)
		acoustics.m2_tail_missing_bank++
		acoustics.m2_last_tail_diagnostic = "Cannon tail soundbank failed to resolve."
		return FALSE

	var/tail_key = source_room.room_sound_tail
	if(!tail_key)
		acoustics.m2_tail_missing_room_key++
		acoustics.m2_last_tail_diagnostic = "Cannon tail has no room key. profile=[source_room.type]"
		return FALSE

	var/tail_sound = islist(soundbank.room_tails) ? soundbank.room_tails[tail_key] : null
	if(!tail_sound)
		acoustics.m2_tail_missing_sound++
		acoustics.m2_last_tail_diagnostic = "Missing cannon tail sound. key=[tail_key] resource=[tail_sound]"
		return FALSE

	// Cannon fire bypasses /obj/item/gun, so it needs the same managed channel
	// lifecycle explicitly. Repeated shots replace the previous tail cleanly.
	if(!acoustic_tail_channel)
		acoustic_tail_channel = SSsounds.reserve_sound_channel(src)
	if(!acoustic_tail_channel)
		acoustics.m2_tail_no_channel++
		acoustics.m2_last_tail_diagnostic = "Unable to reserve cannon tail playback channel."
		return FALSE
	if(acoustic_tail_timer)
		deltimer(acoustic_tail_timer)
		acoustic_tail_timer = null

	var/report_volume = 60
	var/scaled_tail_volume = round(report_volume * soundbank.tail_report_volume_multiplier)
	var/effective_tail_volume = min(100, max(soundbank.tail_volume, scaled_tail_volume))
	var/achieved_tail_report_ratio = report_volume > 0 ? (effective_tail_volume / report_volume) : 0
	var/tail_volume_headroom_limited = scaled_tail_volume > 100
	var/list/delivery_stats = list()
	playsound(
		firing_origin,
		tail_sound,
		effective_tail_volume,
		FALSE,
		soundbank.tail_range,
		channel = acoustic_tail_channel,
		acoustic_profile = soundbank.tail_acoustic_profile,
		acoustic_delivery_stats = delivery_stats,
		ignore_walls = FALSE,
	)

	var/tail_lifetime = 30
	if(RUST_G)
		var/tail_duration = SSsounds.get_sound_length(tail_sound)
		if(tail_duration > 0)
			tail_lifetime = max(1, round(tail_duration) + 1)
	acoustic_tail_timer = addtimer(CALLBACK(src, PROC_REF(release_acoustic_tail_channel)), tail_lifetime, TIMER_STOPPABLE)

	var/candidate_count = delivery_stats["candidate_listeners"] || 0
	var/submitted_count = delivery_stats["submitted_listeners"] || 0
	var/source_position = delivery_stats["source_turf"] || "unknown"
	var/audible_distance = delivery_stats["audible_distance"] || 0
	var/propagation_status = delivery_stats["propagation_status"] || "not reported"
	var/propagation_expanded = delivery_stats["propagation_expanded"] || 0
	var/propagation_pending = delivery_stats["propagation_pending"] || 0
	if(!candidate_count)
		acoustics.m2_tail_no_candidates++
		acoustics.m2_last_tail_diagnostic = "Cannon tail resolved ([tail_key] -> [tail_sound]) source=[source_position] area=[source_area_type] profile=[source_room.type] audible_distance=[audible_distance] propagation=[propagation_status] expanded=[propagation_expanded] pending=[propagation_pending]; no listeners passed propagation."
		return FALSE
	if(!submitted_count)
		acoustics.m2_tail_no_delivery++
		acoustics.m2_last_tail_diagnostic = "Cannon tail resolved but no local playback was submitted. source=[source_position] area=[source_area_type] profile=[source_room.type] key=[tail_key] candidates=[candidate_count] audible_distance=[audible_distance]"
		return FALSE
	acoustics.m2_tail_submitted_to_clients++
	acoustics.m2_last_tail_diagnostic = "Submitted cannon tail [tail_sound] key=[tail_key] source=[source_position] area=[source_area_type] profile=[source_room.type] propagation=[propagation_status] expanded=[propagation_expanded] pending=[propagation_pending] candidates=[candidate_count] submitted=[submitted_count] report_volume=[report_volume] tail_volume=[effective_tail_volume] tail_multiplier=[soundbank.tail_report_volume_multiplier] achieved_ratio=[round(achieved_tail_report_ratio, 0.01)] headroom_limited=[tail_volume_headroom_limited]"
	return TRUE


/obj/structure/cannon/proc/release_acoustic_tail_channel()
	acoustic_tail_timer = null
	if(acoustic_tail_channel)
		SSsounds.free_sound_channel(acoustic_tail_channel)
		acoustic_tail_channel = null


/obj/structure/cannon/Destroy()
	if(acoustic_tail_timer)
		deltimer(acoustic_tail_timer)
		acoustic_tail_timer = null
	if(acoustic_tail_channel)
		SSsounds.free_sound_channel(acoustic_tail_channel)
		acoustic_tail_channel = null
	return ..()


/// Displays acoustic firing, route-cache and tail-delivery diagnostics.
/client/verb/acoustic_debug_report()
	set name = "Acoustic Debug Report"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A)
		to_chat(src, span_warning("Acoustic system is unavailable."))
		return
	var/cache_requests = A.m2_route_cache_hits + A.m2_route_cache_misses
	var/cache_hit_percent = cache_requests ? round((A.m2_route_cache_hits / cache_requests) * 100, 0.1) : 0
	to_chat(src, span_admin("<b>Acoustic integration</b>: status=[A.m2_integration_status], validation_attempts=[A.m2_integration_validation_attempts], failures=[A.m2_integration_validation_failures], last=[A.m2_integration_last_diagnostic]"))
	to_chat(src, span_admin("<b>Acoustic route cache</b>: hits=[A.m2_route_cache_hits], misses=[A.m2_route_cache_misses], hit_rate=[cache_hit_percent]%, evictions=[A.m2_route_cache_evictions], entries=[length(A.m2_propagation_cache)]/[A.m2_max_route_cache_entries], turf_entries=[A.m2_route_cache_turf_entries]/[A.m2_max_route_cache_turf_entries], peak_turf_entries=[A.m2_route_cache_peak_turf_entries]"))
	to_chat(src, span_admin("<b>Portal cache invalidation</b>: state_changes=[A.m2_portal_state_invalidations], dependent_entries_invalidated=[A.m2_route_cache_entries_invalidated], indexed_portals=[length(A.m2_route_cache_portal_dependencies)]"))
	to_chat(src, span_admin("<b>Route searches</b>: total=[A.m2_route_searches], expansions=[A.m2_route_expansions_total], truncated=[A.m2_route_searches_truncated], time_ds_total=[A.m2_route_search_time_ds_total], time_ds_max=[A.m2_route_search_time_ds_max], topology_generation=[A.m2_topology_generation]"))
	to_chat(src, span_admin("<b>Listener discovery</b>: searches=[A.m2_listener_candidate_searches], z_levels=[A.m2_listener_grid_z_levels_scanned], grid_cells=[A.m2_listener_grid_cells_scanned], candidates=[A.m2_listener_candidates_scanned], reached=[A.m2_listener_candidates_reached], global_fallbacks=[A.m2_listener_fallback_global_scans], time_ds_total=[A.m2_listener_discovery_time_ds_total], time_ds_max=[A.m2_listener_discovery_time_ds_max]"))
	to_chat(src, span_admin("<b>Route-derived listener bounds</b>: hits=[A.m2_listener_bounds_cache_hits], misses=[A.m2_listener_bounds_cache_misses], route_turfs_scanned=[A.m2_listener_bounds_turfs_scanned]"))
	to_chat(src, span_admin("<b>Acoustic loop scheduler</b>: queued=[SSsoundloopers.acoustic_dispatches_queued], processed=[SSsoundloopers.acoustic_dispatches_processed], pending=[length(SSsoundloopers.acoustic_pending)], peak_pending=[SSsoundloopers.acoustic_dispatch_queue_peak], budget=[SSsoundloopers.max_acoustic_dispatches_per_tick]/tick, budget_exhaustions=[SSsoundloopers.acoustic_dispatch_budget_exhaustions]"))
	to_chat(src, span_admin("<b>Last route search</b>: status=[A.m2_last_route_search_status], source=[A.m2_last_route_search_source], radius=[A.m2_last_route_search_radius], expanded=[A.m2_last_route_search_expanded], pending=[A.m2_last_route_search_pending]"))
	to_chat(src, span_admin("<b>Geometry invalidation</b>: count=[A.m2_geometry_invalidations], rebuilds=[A.m2_topology_rebuilds], pending=[A.m2_topology_dirty], cache_entries_cleared=[A.m2_route_cache_entries_cleared], last=[A.m2_last_geometry_invalidation]"))
	to_chat(src, span_admin("<b>Room-profile invalidation</b>: count=[A.m2_room_profile_invalidations], generation=[A.m2_room_profile_generation], cache_entries_cleared=[A.m2_room_profile_cache_entries_cleared], last=[A.m2_last_room_profile_invalidation]"))
	to_chat(src, span_admin("<b>Musket magazine rejects</b>: count=[A.m2_musket_mag_rejected_casings], last_casing=[A.m2_last_musket_mag_rejection]"))
	to_chat(src, span_admin("<b>Tail dispatch</b>: attempted=[A.m2_tail_events_attempted], submitted_to_clients=[A.m2_tail_submitted_to_clients], missing_bank=[A.m2_tail_missing_bank], missing_key=[A.m2_tail_missing_room_key], missing_sound=[A.m2_tail_missing_sound], no_channel=[A.m2_tail_no_channel], no_candidates=[A.m2_tail_no_candidates], no_delivery=[A.m2_tail_no_delivery]"))
	to_chat(src, span_admin("<b>Stress test</b>: active=[A.m2_stress_test_active], events=[A.m2_stress_test_events], candidates=[A.m2_stress_test_candidates], submissions=[A.m2_stress_test_submitted], cpu_total=[round(A.m2_stress_test_cpu_ms_total, 2)]ms, cpu_peak=[round(A.m2_stress_test_cpu_ms_peak, 2)]ms; last=[A.m2_stress_test_last_summary]"))
	to_chat(src, span_admin("<b>Last tail</b>: [A.m2_last_tail_diagnostic]"))

/// Resets acoustic diagnostics without changing propagation caches or topology.
/client/verb/acoustic_debug_reset()
	set name = "Acoustic Debug Reset"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A)
		return
	if(A.m2_stress_test_active)
		to_chat(src, span_warning("Stop the active acoustic stress test before resetting diagnostics."))
		return
	A.m2_route_cache_hits = 0
	A.m2_route_cache_misses = 0
	A.m2_route_cache_evictions = 0
	A.m2_route_cache_entries_invalidated = 0
	A.m2_portal_state_invalidations = 0
	A.m2_route_cache_peak_turf_entries = A.m2_route_cache_turf_entries
	A.m2_route_searches = 0
	A.m2_route_expansions_total = 0
	A.m2_route_searches_truncated = 0
	A.m2_route_search_time_ds_total = 0
	A.m2_route_search_time_ds_max = 0
	A.m2_listener_candidate_searches = 0
	A.m2_listener_grid_z_levels_scanned = 0
	A.m2_listener_grid_cells_scanned = 0
	A.m2_listener_candidates_scanned = 0
	A.m2_listener_candidates_reached = 0
	A.m2_listener_fallback_global_scans = 0
	A.m2_listener_discovery_time_ds_total = 0
	A.m2_listener_discovery_time_ds_max = 0
	A.m2_listener_bounds_cache_hits = 0
	A.m2_listener_bounds_cache_misses = 0
	A.m2_listener_bounds_turfs_scanned = 0
	A.m2_last_route_search_status = "NOT_RUN"
	A.m2_last_route_search_source = "none"
	A.m2_last_route_search_radius = 0
	A.m2_last_route_search_expanded = 0
	A.m2_last_route_search_pending = 0
	A.m2_geometry_invalidations = 0
	A.m2_topology_rebuilds = 0
	A.m2_route_cache_entries_cleared = 0
	A.m2_last_geometry_invalidation = "Diagnostics reset."
	A.m2_room_profile_invalidations = 0
	A.m2_room_profile_cache_entries_cleared = 0
	A.m2_last_room_profile_invalidation = "Diagnostics reset."
	A.m2_musket_mag_rejected_casings = 0
	A.m2_last_musket_mag_rejection = "Diagnostics reset."
	A.m2_tail_events_attempted = 0
	A.m2_tail_submitted_to_clients = 0
	A.m2_tail_missing_bank = 0
	A.m2_tail_missing_room_key = 0
	A.m2_tail_missing_sound = 0
	A.m2_tail_no_channel = 0
	A.m2_tail_no_candidates = 0
	A.m2_tail_no_delivery = 0
	A.m2_last_tail_diagnostic = "Diagnostics reset."
	A.m2_last_tail_source_turf = null
	SSsoundloopers.acoustic_dispatches_queued = 0
	SSsoundloopers.acoustic_dispatches_processed = 0
	SSsoundloopers.acoustic_dispatch_budget_exhaustions = 0
	SSsoundloopers.acoustic_dispatch_queue_peak = length(SSsoundloopers.acoustic_pending)
	A.m2_stress_test_events = 0
	A.m2_stress_test_candidates = 0
	A.m2_stress_test_submitted = 0
	A.m2_stress_test_cpu_ms_total = 0
	A.m2_stress_test_cpu_ms_peak = 0
	A.m2_stress_test_last_summary = "Diagnostics reset."
	to_chat(src, span_notice("Acoustic diagnostics reset; route caches preserved."))

/// Inspects acoustic room classification and local boundaries at the admin's turf.
/client/verb/acoustic_debug_inspect_turf()
	set name = "Acoustic Inspect Turf"
	set category = "Debug.Acoustic"
	if(!holder || !mob)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	var/turf/T = A && A.m2_last_tail_source_turf && !QDELETED(A.m2_last_tail_source_turf) ? A.m2_last_tail_source_turf : get_turf(mob)
	if(!T || !A)
		return
	var/area/room_area = get_area(T)
	var/datum/acoustic_room_profile/room = A.get_room_profile(T)
	var/datum/acoustic_compartment/compartment = A.m2_compartment_by_turf[T]
	var/list/boundary = A.m2_get_boundary_transmission(T)
	var/obj/structure/door/D = A.m2_get_door(T)
	var/obj/structure/window/W = A.m2_get_window(T)
	var/portal_text = "none"
	if(D)
		portal_text = "door open=[D.door_opened] density=[D.density] windowed=[D.windowed]"
	else if(W)
		portal_text = "window type=[W.type] broken=[W.obj_broken]"
	to_chat(src, span_admin("<b>Acoustic turf</b>: [T.x],[T.y],[T.z] turf=[T.type] area=[room_area ? room_area.type : "none"]"))
	to_chat(src, span_admin("<b>Room profile</b>: [room ? room.type : "none"] key=[room ? room.room_sound_tail : "none"] outdoor=[room ? room.is_outdoor : FALSE] environment=[room ? room.sound_environment : "area default"] gain=[room ? room.room_level_gain : 1]"))
	if(compartment)
		to_chat(src, span_admin("<b>Automatic classification</b>: [compartment.m2_profile_type] reason=[compartment.m2_classification_reason] size=[compartment.m2_room_size] wall_ratio=[round(compartment.m2_wall_ratio, 0.01)] aspect=[round(compartment.m2_aspect_ratio, 0.01)]"))
	else
		to_chat(src, span_admin("<b>Automatic classification</b>: no complete compartment (oversized/unresolved geometry or portal turf). Area mode=[room_area ? room_area.acoustic_profile_mode : "none"]"))
	to_chat(src, span_admin("<b>Boundary transmission</b>: low=[boundary[1]] mid=[boundary[2]] high=[boundary[3]] portal=[portal_text] topology_generation=[A.m2_topology_generation]"))


/// Traces the best predicted weapon-tail route from the admin to a selected player.
/client/verb/acoustic_debug_trace_route()
	set name = "Acoustic Trace Route"
	set category = "Debug.Acoustic"
	if(!holder || !mob)
		return
	var/list/targets = list()
	for(var/mob/candidate as anything in GLOB.player_list)
		if(candidate && candidate.client && !QDELETED(candidate) && candidate != mob)
			targets += candidate
	if(!length(targets))
		to_chat(src, span_warning("No connected player targets are available."))
		return
	var/mob/target = input(src, "Select a listener to trace toward.", "Acoustic Route Trace") as null|anything in targets
	if(!target || QDELETED(target))
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	var/turf/source_turf = A && A.m2_last_tail_source_turf && !QDELETED(A.m2_last_tail_source_turf) ? A.m2_last_tail_source_turf : get_turf(mob.get_sense_anchor())
	var/turf/target_turf = get_turf(target.get_sense_anchor())
	if(!source_turf || !target_turf || !A)
		return
	var/datum/acoustic_event_profile/profile = A.get_event_profile(/datum/acoustic_event_profile/weapon_tail)
	var/maxdistance = SOUND_RANGE + 0
	if(profile)
		maxdistance *= profile.range_multiplier
	var/audible_distance = CALCULATE_MAX_SOUND_AUDIBLE_DISTANCE(60, maxdistance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	var/list/distances = list()
	var/list/route_map = A.m2_get_full_transmission_map(source_turf, audible_distance, profile, distances, 60, maxdistance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	if(!route_map)
		to_chat(src, span_warning("Route search returned no result."))
		return
	var/search_status = route_map["_acoustic_status"] || "UNKNOWN"
	var/list/transmission = route_map[target_turf]
	var/route_distance = distances[target_turf]
	if(!islist(transmission) || isnull(route_distance))
		if(search_status == "COMPLETE")
			to_chat(src, span_warning("NO_PATH: no route to [target] at [target_turf.x],[target_turf.y],[target_turf.z]."))
		else
			to_chat(src, span_warning("UNKNOWN: target not reached; search status=[search_status], expanded=[route_map["_acoustic_expanded"]], pending=[route_map["_acoustic_pending"]]. This is not proof of acoustic isolation."))
		return
	var/gain = A.m2_get_event_gain(transmission, profile)
	var/predicted_volume = A.m2_get_route_audibility(transmission, route_distance, profile, 60, maxdistance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	to_chat(src, span_admin("<b>Acoustic route</b>: [source_turf.x],[source_turf.y],[source_turf.z] -> [target_turf.x],[target_turf.y],[target_turf.z] target=[target]"))
	to_chat(src, span_admin("<b>Result</b>: status=[search_status] distance=[round(route_distance, 0.01)] gain=[round(gain, 0.001)] predicted_post_falloff_volume=[round(predicted_volume, 0.01)]"))
	to_chat(src, span_admin("<b>Spectrum</b>: low=[round(transmission[1], 0.001)] mid=[round(transmission[2], 0.001)] high=[round(transmission[3], 0.001)] expanded=[route_map["_acoustic_expanded"]] pending=[route_map["_acoustic_pending"]]"))


/// Clears only acoustic route caches; topology and diagnostic counters are preserved.
/client/verb/acoustic_debug_clear_cache()
	set name = "Acoustic Clear Route Cache"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A)
		return
	var/old_entries = length(A.m2_propagation_cache)
	A.clear_m2_route_caches()
	to_chat(src, span_notice("Cleared acoustic route caches ([old_entries] propagation entries). Topology and diagnostic counters preserved."))


/// Shared handler for the legacy listener-debug name and Rimstation playback-trace name.
/client/proc/m2_toggle_acoustic_listener_debug()
	if(!holder)
		return
	var/list/targets = list()
	for(var/mob/candidate as anything in GLOB.player_list)
		if(candidate && candidate.client && !QDELETED(candidate))
			targets += candidate
	if(!length(targets))
		to_chat(src, span_warning("No connected player targets are available."))
		return
	var/mob/target = input(src, "Select a player whose client should display actual per-sound playback diagnostics.", "Acoustic Playback Trace") as null|anything in targets
	if(!target || QDELETED(target))
		return
	var/debug_source = REF(src)
	if(HAS_TRAIT_FROM(target, TRAIT_SOUND_DEBUGGED, debug_source))
		REMOVE_TRAIT(target, TRAIT_SOUND_DEBUGGED, debug_source)
		to_chat(src, span_notice("Disabled acoustic playback trace for [target]."))
		to_chat(target, span_notice("An administrator disabled acoustic playback trace for your character."))
	else
		ADD_TRAIT(target, TRAIT_SOUND_DEBUGGED, debug_source)
		to_chat(src, span_notice("Enabled acoustic playback trace for [target]."))
		to_chat(target, span_notice("Acoustic playback trace is enabled. Chat will report route distance, combined gain, room profile, environment, pan, channel and final volume."))


/// Backwards-compatible name retained from the M41 debugging toolkit.
/client/verb/acoustic_debug_toggle_listener()
	set name = "Acoustic Toggle Listener Debug"
	set category = "Debug.Acoustic"
	m2_toggle_acoustic_listener_debug()


/// Corrected Rimstation name for actual per-listener playback tracing.
/client/verb/acoustic_debug_toggle_playback_trace()
	set name = "Toggle Acoustic Playback Trace"
	set category = "Debug.Acoustic"
	m2_toggle_acoustic_listener_debug()


/// Inspects a listener's effective sensory anchor and hearing eligibility.
/client/verb/acoustic_debug_inspect_listener()
	set name = "Acoustic Inspect Listener"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/list/targets = list()
	for(var/mob/candidate as anything in GLOB.player_list)
		if(candidate && candidate.client && !QDELETED(candidate))
			targets += candidate
	if(!length(targets))
		to_chat(src, span_warning("No connected player targets are available."))
		return
	var/mob/target = input(src, "Select a listener to inspect.", "Acoustic Listener Inspection") as null|anything in targets
	if(!target || QDELETED(target))
		return
	var/atom/movable/anchor = target.get_sense_anchor()
	var/turf/listener_turf = get_turf(anchor)
	var/area/listener_area = listener_turf ? get_area(listener_turf) : null
	var/datum/acoustic_system/A = GLOB.acoustic_system
	var/datum/acoustic_room_profile/room = A && listener_turf ? A.get_room_profile(listener_turf) : null
	var/can_hear_text = target.can_hear() ? "TRUE" : "FALSE"
	var/anchor_text = anchor ? "[anchor.type] ([REF(anchor)])" : "none"
	var/location_text = listener_turf ? "[listener_turf.x],[listener_turf.y],[listener_turf.z]" : "no turf"
	to_chat(src, span_admin("<b>Acoustic listener</b>: [target] type=[target.type] client=[!!target.client] can_hear=[can_hear_text]"))
	to_chat(src, span_admin("<b>Sensory anchor</b>: [anchor_text] turf=[location_text] relayed=[anchor != target] area=[listener_area ? listener_area.type : "none"]"))
	to_chat(src, span_admin("<b>Room profile</b>: [room ? room.type : "none"] outdoor=[room ? room.is_outdoor : FALSE] gain=[room ? room.room_level_gain : 1] bands=[room ? "[room.low_band_transmission]/[room.mid_band_transmission]/[room.high_band_transmission]" : "1/1/1"]"))


/// Inspects a nearby door/window's physical and cached acoustic portal state.
/client/verb/acoustic_debug_inspect_portal()
	set name = "Acoustic Inspect Portal"
	set category = "Debug.Acoustic"
	if(!holder || !mob)
		return
	var/list/portals = list()
	for(var/obj/structure/door/D in view(7, mob))
		portals += D
	for(var/obj/structure/window/W in view(7, mob))
		portals += W
	if(!length(portals))
		to_chat(src, span_warning("No doors or windows are visible within seven tiles."))
		return
	var/atom/movable/selected = input(src, "Select a portal to inspect.", "Acoustic Portal Inspection") as null|anything in portals
	if(!selected || QDELETED(selected))
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	var/turf/portal_turf = get_turf(selected)
	if(!A || !portal_turf)
		return
	var/is_open = A.m2_portal_is_open(selected)
	var/list/physical_transmission = A.m2_get_portal_transmission(selected)
	var/datum/acoustic_portal/cached_portal = A.m2_portal_by_turf[portal_turf]
	var/list/dependent_entries = A.m2_route_cache_portal_dependencies[portal_turf]
	var/cache_state = cached_portal ? "present generation=[cached_portal.m2_generation] endpoints_resolved=[cached_portal.m2_endpoints_resolved]" : "not materialized"
	var/cached_transmission = cached_portal ? "[cached_portal.m2_transmission[1]]/[cached_portal.m2_transmission[2]]/[cached_portal.m2_transmission[3]]" : "n/a"
	to_chat(src, span_admin("<b>Acoustic portal</b>: [selected.type] at [portal_turf.x],[portal_turf.y],[portal_turf.z] open=[is_open] density=[selected.density]"))
	to_chat(src, span_admin("<b>Physical transmission</b>: low=[physical_transmission[1]] mid=[physical_transmission[2]] high=[physical_transmission[3]]"))
	to_chat(src, span_admin("<b>Cached portal</b>: [cache_state] transmission=[cached_transmission] topology_generation=[A.m2_topology_generation]"))
	to_chat(src, span_admin("<b>Cache dependencies</b>: [islist(dependent_entries) ? length(dependent_entries) : 0] propagation maps reference this portal turf."))


/// Traces a selected acoustic event profile between the current source and a player.
/client/verb/acoustic_debug_trace_profile()
	set name = "Acoustic Trace Profile"
	set category = "Debug.Acoustic"
	if(!holder || !mob)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A)
		return
	var/list/profile_types = list()
	for(var/profile_path in typesof(/datum/acoustic_event_profile))
		var/datum/acoustic_event_profile/test_profile = new profile_path
		if(test_profile.pipeline == ACOUSTIC_PIPELINE_FULL)
			profile_types += profile_path
		qdel(test_profile)
	var/profile_type = input(src, "Select a full-propagation event profile to trace.", "Acoustic Profile Trace") as null|anything in profile_types
	if(!profile_type || !ispath(profile_type, /datum/acoustic_event_profile))
		return
	var/list/targets = list()
	for(var/mob/candidate as anything in GLOB.player_list)
		if(candidate && candidate.client && !QDELETED(candidate) && candidate != mob)
			targets += candidate
	if(!length(targets))
		to_chat(src, span_warning("No connected player targets are available."))
		return
	var/mob/target = input(src, "Select a listener to trace toward.", "Acoustic Profile Trace") as null|anything in targets
	if(!target || QDELETED(target))
		return
	var/turf/source_turf = A.m2_last_tail_source_turf && !QDELETED(A.m2_last_tail_source_turf) ? A.m2_last_tail_source_turf : get_turf(mob.get_sense_anchor())
	var/turf/target_turf = get_turf(target.get_sense_anchor())
	if(!source_turf || !target_turf)
		to_chat(src, span_warning("Source or listener has no turf."))
		return
	var/datum/acoustic_event_profile/profile = A.get_event_profile(profile_type)
	var/reference_volume = profile.propagation_reference_volume > 0 ? profile.propagation_reference_volume : 60
	var/max_distance = SOUND_RANGE * profile.range_multiplier
	var/audible_distance = CALCULATE_MAX_SOUND_AUDIBLE_DISTANCE(reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	var/list/distances = list()
	var/list/route_map = A.m2_get_full_transmission_map(source_turf, audible_distance, profile, distances, reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	if(!route_map)
		to_chat(src, span_warning("Route search returned no result."))
		return
	var/search_status = route_map["_acoustic_status"] || "UNKNOWN"
	var/list/transmission = route_map[target_turf]
	var/route_distance = distances[target_turf]
	if(!islist(transmission) || isnull(route_distance))
		to_chat(src, span_warning("[search_status == "COMPLETE" ? "NO_PATH" : "UNKNOWN"]: [target] not reached; status=[search_status], expanded=[route_map["_acoustic_expanded"]], pending=[route_map["_acoustic_pending"]]. An incomplete search does not prove isolation."))
		return
	var/received_gain = A.m2_get_event_gain(transmission, profile)
	var/predicted_volume = A.m2_get_route_audibility(transmission, route_distance, profile, reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	to_chat(src, span_admin("<b>Acoustic profile trace</b>: profile=[profile_type] pipeline=[profile.pipeline] source=[source_turf.x],[source_turf.y],[source_turf.z] listener=[target] at [target_turf.x],[target_turf.y],[target_turf.z]"))
	to_chat(src, span_admin("<b>Route result</b>: status=[search_status] distance=[round(route_distance, 0.01)] gain=[round(received_gain, 0.001)] predicted_volume=[round(predicted_volume, 0.01)] reference_volume=[reference_volume]"))
	to_chat(src, span_admin("<b>Spectrum</b>: low=[round(transmission[1], 0.001)] mid=[round(transmission[2], 0.001)] high=[round(transmission[3], 0.001)] expanded=[route_map["_acoustic_expanded"]] pending=[route_map["_acoustic_pending"]]"))


/// Lists the configured acoustic properties of a selected room profile.
/client/verb/acoustic_debug_inspect_profile()
	set name = "Acoustic Inspect Room Profile"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/list/profile_types = typesof(/datum/acoustic_room_profile)
	var/profile_type = input(src, "Select a room profile.", "Acoustic Room Profile Inspection") as null|anything in profile_types
	if(!profile_type || !ispath(profile_type, /datum/acoustic_room_profile))
		return
	var/datum/acoustic_room_profile/profile = new profile_type
	to_chat(src, span_admin("<b>Room profile</b>: [profile_type]"))
	to_chat(src, span_admin("<b>Classification</b>: outdoor=[profile.is_outdoor] sound_environment=[profile.sound_environment] source_gain=[profile.room_level_gain]"))
	to_chat(src, span_admin("<b>Band transmission</b>: low=[profile.low_band_transmission] mid=[profile.mid_band_transmission] high=[profile.high_band_transmission]"))
	to_chat(src, span_admin("<b>Sound tail key</b>: [profile.room_sound_tail || "none"]"))
	qdel(profile)


/// Builds a bounded route map and reports its coverage and truncation state.
/client/verb/acoustic_debug_propagation_summary()
	set name = "Acoustic Propagation Summary"
	set category = "Debug.Acoustic"
	if(!holder || !mob)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A)
		return
	var/turf/source_turf = A.m2_last_tail_source_turf && !QDELETED(A.m2_last_tail_source_turf) ? A.m2_last_tail_source_turf : get_turf(mob.get_sense_anchor())
	if(!source_turf)
		return
	var/list/profile_types = list()
	for(var/profile_path in typesof(/datum/acoustic_event_profile))
		var/datum/acoustic_event_profile/test_profile = new profile_path
		if(test_profile.pipeline == ACOUSTIC_PIPELINE_FULL)
			profile_types += profile_path
		qdel(test_profile)
	var/profile_type = input(src, "Select a full-propagation event profile for the coverage query.", "Acoustic Propagation Summary") as null|anything in profile_types
	if(!profile_type || !ispath(profile_type, /datum/acoustic_event_profile))
		return
	var/datum/acoustic_event_profile/profile = A.get_event_profile(profile_type)
	var/reference_volume = profile.propagation_reference_volume > 0 ? profile.propagation_reference_volume : 60
	var/max_distance = SOUND_RANGE * profile.range_multiplier
	var/audible_distance = CALCULATE_MAX_SOUND_AUDIBLE_DISTANCE(reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	var/list/distances = list()
	var/list/route_map = A.m2_get_full_transmission_map(source_turf, audible_distance, profile, distances, reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	if(!route_map)
		to_chat(src, span_warning("Propagation search returned no result."))
		return
	var/shortest_route = null
	var/longest_route = 0
	for(var/turf/reached_turf as anything in distances)
		var/current_distance = distances[reached_turf]
		shortest_route = isnull(shortest_route) ? current_distance : min(shortest_route, current_distance)
		longest_route = max(longest_route, current_distance)
	var/search_status = route_map["_acoustic_status"] || "UNKNOWN"
	to_chat(src, span_admin("<b>Acoustic propagation summary</b>: profile=[profile_type] source=[source_turf.x],[source_turf.y],[source_turf.z]"))
	to_chat(src, span_admin("<b>Coverage</b>: status=[search_status] reached_turfs=[length(distances)] shortest=[isnull(shortest_route) ? "n/a" : round(shortest_route, 0.01)] longest=[round(longest_route, 0.01)] audible_radius=[round(audible_distance, 0.01)]"))
	to_chat(src, span_admin("<b>Search budget</b>: expanded=[route_map["_acoustic_expanded"]] pending=[route_map["_acoustic_pending"]] complete=[route_map["_acoustic_complete"]] topology_generation=[A.m2_topology_generation] room_profile_generation=[A.m2_room_profile_generation]"))


/* -------------------------------------------------------------------------- */
/* Corrected Rimstation parity diagnostics                                    */
/* -------------------------------------------------------------------------- */

/client
	/// Per-client room-profile overlay images. Never shared between admins.
	var/list/m2_acoustic_zone_debug_images

/client/proc/m2_acoustic_debug_profile_color(datum/acoustic_room_profile/profile)
	if(!profile)
		return "#777777"
	if(profile.is_outdoor)
		if(profile.type == /datum/acoustic_room_profile/urban_city)
			return "#C77B55"
		if(profile.type == /datum/acoustic_room_profile/urban_town)
			return "#D4A65A"
		return "#70A66A"
	if(profile.type == /datum/acoustic_room_profile/large)
		return "#A77BC7"
	if(profile.type == /datum/acoustic_room_profile/reflective)
		return "#6DAAC7"
	if(profile.type == /datum/acoustic_room_profile/tunnel)
		return "#8A8A9C"
	if(profile.type == /datum/acoustic_room_profile/dull)
		return "#777777"
	if(profile.type == /datum/acoustic_room_profile/indoor)
		return "#D0B36B"
	return "#B7B7B7"


/// Toggle a per-admin overlay of explicitly assigned non-default room profiles.
/client/verb/acoustic_debug_toggle_zone_overlay()
	set name = "Acoustic Toggle Zone Overlay"
	set category = "Debug.Acoustic"
	if(!holder || !mob)
		return
	if(m2_acoustic_zone_debug_images)
		images -= m2_acoustic_zone_debug_images
		m2_acoustic_zone_debug_images = null
		to_chat(src, span_notice("Acoustic room-profile overlay disabled."))
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A)
		return
	var/list/overlay_images = list()
	var/list/visible_turfs = view(12, mob)
	for(var/turf/T in visible_turfs)
		var/datum/acoustic_room_profile/profile = A.get_room_profile(T)
		if(!profile || profile.type == /datum/acoustic_room_profile/default)
			continue
		var/image/marker = image('icons/turf/debug.dmi', T, "end", 6)
		marker.plane = ABOVE_LIGHTING_PLANE
		marker.color = m2_acoustic_debug_profile_color(profile)
		marker.alpha = 150
		overlay_images += marker
	m2_acoustic_zone_debug_images = overlay_images
	images += overlay_images
	to_chat(src, span_notice("Acoustic room-profile overlay enabled. Colored markers show non-default resolved profiles within 12 tiles; default-profile turfs are intentionally omitted. Automatic profiles are resolved from bounded physical compartments, with explicit turf overrides and area override/hint modes."))


/// Inspect all event-profile configuration without modifying cached profiles.
/client/verb/acoustic_debug_inspect_event()
	set name = "Acoustic Inspect Event"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/list/profile_types = typesof(/datum/acoustic_event_profile)
	var/profile_type = input(src, "Select an acoustic event profile.", "Acoustic Event Inspector") as null|anything in profile_types
	if(!profile_type || !ispath(profile_type, /datum/acoustic_event_profile))
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	var/datum/acoustic_event_profile/profile
	if(A)
		profile = A.get_event_profile(profile_type)
	else
		profile = new profile_type
	if(!profile)
		return
	to_chat(src, span_admin("<b>Acoustic event</b>: [profile.type] pipeline=[profile.pipeline]"))
	to_chat(src, span_admin("<b>Spectrum</b>: low=[profile.low_band_weight] mid=[profile.mid_band_weight] high=[profile.high_band_weight] floor=[profile.transmission_gain_floor]"))
	to_chat(src, span_admin("<b>Range</b>: multiplier=[profile.range_multiplier] reference_volume=[profile.propagation_reference_volume] near=[profile.near_distance] mid=[profile.mid_distance]"))
	to_chat(src, span_admin("<b>Samples</b>: near=[profile.near_sound || "base"] mid=[profile.mid_sound || "base"] far=[profile.far_sound || "base"]"))
	to_chat(src, span_admin("<b>Context samples</b>: occluded=[profile.occluded_sound || "unset"] indoor=[profile.indoor_sound || "unset"] outdoor=[profile.outdoor_sound || "unset"] threshold=[profile.occlusion_threshold]"))
	to_chat(src, span_admin("<b>Spectral variants</b>: muffled=[profile.spectral_muffled_sound || "unset"] at high-band <= [profile.spectral_muffle_threshold]; heavy=[profile.spectral_heavily_muffled_sound || "unset"] at <= [profile.spectral_heavy_muffle_threshold]"))
	to_chat(src, span_admin("<b>Distance gains</b>: near=[profile.near_level_gain] mid=[profile.mid_level_gain] far=[profile.far_level_gain]"))
	to_chat(src, span_admin("<b>Size tails</b>: small=[profile.small_size_tail || "unset"]/[profile.small_size_tail_volume] range=[profile.small_size_tail_range]; medium=[profile.medium_size_tail || "unset"]/[profile.medium_size_tail_volume] range=[profile.medium_size_tail_range]; large=[profile.large_size_tail || "unset"]/[profile.large_size_tail_volume] range=[profile.large_size_tail_range]"))


/// Registry view for native BYOND sound environments and their RMH profile usage.
/client/verb/acoustic_debug_environment_registry()
	set name = "Acoustic Environment Registry"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/list/environment_ids = list(
		SOUND_ENVIRONMENT_NONE, SOUND_ENVIRONMENT_GENERIC, SOUND_ENVIRONMENT_PADDED_CELL,
		SOUND_ENVIRONMENT_ROOM, SOUND_ENVIRONMENT_BATHROOM, SOUND_ENVIRONMENT_LIVINGROOM,
		SOUND_ENVIRONMENT_STONEROOM, SOUND_ENVIRONMENT_AUDITORIUM, SOUND_ENVIRONMENT_CONCERT_HALL,
		SOUND_ENVIRONMENT_CAVE, SOUND_ENVIRONMENT_ARENA, SOUND_ENVIRONMENT_HANGAR,
		SOUND_ENVIRONMENT_CARPETED_HALLWAY, SOUND_ENVIRONMENT_HALLWAY, SOUND_ENVIRONMENT_STONE_CORRIDOR,
		SOUND_ENVIRONMENT_ALLEY, SOUND_ENVIRONMENT_FOREST, SOUND_ENVIRONMENT_CITY,
		SOUND_ENVIRONMENT_MOUNTAINS, SOUND_ENVIRONMENT_QUARRY, SOUND_ENVIRONMENT_PLAIN,
		SOUND_ENVIRONMENT_PARKING_LOT, SOUND_ENVIRONMENT_SEWER_PIPE, SOUND_ENVIRONMENT_UNDERWATER,
		SOUND_ENVIRONMENT_DRUGGED, SOUND_ENVIRONMENT_DIZZY, SOUND_ENVIRONMENT_PSYCHOTIC
	)
	var/list/environment_labels = list(
		"NONE / inherited", "GENERIC", "PADDED CELL", "ROOM", "BATHROOM", "LIVING ROOM",
		"STONE ROOM", "AUDITORIUM", "CONCERT HALL", "CAVE", "ARENA", "HANGAR",
		"CARPETED HALLWAY", "HALLWAY", "STONE CORRIDOR", "ALLEY", "FOREST", "CITY",
		"MOUNTAINS", "QUARRY", "PLAIN", "PARKING LOT", "SEWER PIPE", "UNDERWATER",
		"DRUGGED (listener effect)", "DIZZY (listener effect)", "PSYCHOTIC (listener effect)"
	)
	var/list/profile_types = typesof(/datum/acoustic_room_profile)
	to_chat(src, span_admin("<b>ACOUSTIC ENVIRONMENT REGISTRY</b> — [length(environment_ids)] registered IDs"))
	for(var/index in 1 to length(environment_ids))
		var/environment_id = environment_ids[index]
		var/environment_label = environment_labels[index]
		var/list/using_profiles = list()
		for(var/profile_path in profile_types)
			var/datum/acoustic_room_profile/profile = new profile_path
			if(profile.sound_environment == environment_id)
				using_profiles += "[profile_path]"
			qdel(profile)
		var/role = environment_id >= SOUND_ENVIRONMENT_DRUGGED ? "listener-side effect; not a physical room class" : (environment_id == SOUND_ENVIRONMENT_NONE ? "inherit/default sentinel" : "physical room environment")
		to_chat(src, "ID [environment_id]: <b>[environment_label]</b> — [role]; profiles=[length(using_profiles) ? using_profiles.Join(", ") : "none explicitly configured"].")
	to_chat(src, span_warning("This registry reports configured room-profile use only. Area soundenv values remain a separate legacy source and are not enumerated here."))


/// Compare alternative frequency weights on one existing full-propagation route.
/client/verb/acoustic_debug_mix_analyzer()
	set name = "Acoustic EQ / Mix Analyzer"
	set category = "Debug.Acoustic"
	if(!holder || !mob)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A)
		return
	var/list/candidate_turfs = list()
	for(var/turf/T in view(12, mob))
		candidate_turfs += T
	if(length(candidate_turfs) < 2)
		to_chat(src, span_warning("At least two visible turfs are required."))
		return
	var/turf/source_turf = input(src, "Choose the source turf.", "Acoustic Mix Analyzer: Source") as null|anything in candidate_turfs
	if(!source_turf || !mob)
		return
	var/turf/listener_turf = input(src, "Choose the listener turf.", "Acoustic Mix Analyzer: Listener") as null|anything in candidate_turfs
	if(!listener_turf || !mob)
		return
	var/list/profile_types = list()
	for(var/profile_path in typesof(/datum/acoustic_event_profile))
		var/datum/acoustic_event_profile/test_profile = new profile_path
		if(test_profile.pipeline == ACOUSTIC_PIPELINE_FULL)
			profile_types += profile_path
		qdel(test_profile)
	var/profile_type = input(src, "Choose a full-propagation event profile.", "Acoustic Mix Analyzer: Event") as null|anything in profile_types
	if(!profile_type || !mob)
		return
	var/datum/acoustic_event_profile/profile = A.get_event_profile(profile_type)
	var/reference_volume = profile.propagation_reference_volume > 0 ? profile.propagation_reference_volume : 60
	var/max_distance = SOUND_RANGE * profile.range_multiplier
	var/audible_distance = CALCULATE_MAX_SOUND_AUDIBLE_DISTANCE(reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	var/list/distances = list()
	var/list/route_map = A.m2_get_full_transmission_map(source_turf, audible_distance, profile, distances, reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
	if(!route_map)
		to_chat(src, span_warning("The route solver returned no map."))
		return
	var/search_status = route_map["_acoustic_status"] || "UNKNOWN"
	var/list/transmission = route_map[listener_turf]
	var/route_distance = distances[listener_turf]
	if(!islist(transmission) || isnull(route_distance))
		to_chat(src, span_warning("[search_status == "COMPLETE" ? "NO_PATH" : "UNKNOWN"]: selected listener turf was not reached; incomplete search is not proof of isolation."))
		return
	var/low_weight = input(src, "Test low-band weight (0–100).", "Acoustic Mix Analyzer", profile.low_band_weight * 100) as null|num
	if(isnull(low_weight) || !mob)
		return
	var/mid_weight = input(src, "Test mid-band weight (0–100).", "Acoustic Mix Analyzer", profile.mid_band_weight * 100) as null|num
	if(isnull(mid_weight) || !mob)
		return
	var/high_weight = input(src, "Test high-band weight (0–100).", "Acoustic Mix Analyzer", profile.high_band_weight * 100) as null|num
	if(isnull(high_weight) || !mob)
		return
	low_weight = clamp(low_weight, 0, 100)
	mid_weight = clamp(mid_weight, 0, 100)
	high_weight = clamp(high_weight, 0, 100)
	var/weight_total = low_weight + mid_weight + high_weight
	if(weight_total <= 0)
		to_chat(src, span_warning("At least one test band weight must be greater than zero."))
		return
	var/test_gain = ((transmission[1] * low_weight) + (transmission[2] * mid_weight) + (transmission[3] * high_weight)) / weight_total
	test_gain = clamp(max(test_gain, profile.transmission_gain_floor), 0, 1.5)
	var/current_gain = A.m2_get_event_gain(transmission, profile)
	var/room_gain = A.get_direct_room_gain(source_turf, profile)
	var/delta_x = source_turf.x - listener_turf.x
	var/delta_y = source_turf.y - listener_turf.y
	var/geometric_distance = sqrt((delta_x * delta_x) + (delta_y * delta_y))
	to_chat(src, span_admin("<b>ACOUSTIC MIX ANALYSIS</b> — [profile_type] | [source_turf.x],[source_turf.y],[source_turf.z] → [listener_turf.x],[listener_turf.y],[listener_turf.z]"))
	to_chat(src, "Route status=[search_status] distance=[round(route_distance, 0.01)] tiles; geometric distance=[round(geometric_distance, 0.01)]; route turfs=[length(distances)].")
	to_chat(src, "Transmission: low=[round(transmission[1] * 100, 0.1)]% mid=[round(transmission[2] * 100, 0.1)]% high=[round(transmission[3] * 100, 0.1)]%.")
	to_chat(src, "Current weighted gain=[round(current_gain * 100, 0.1)]%; test weights=[low_weight]/[mid_weight]/[high_weight]; test weighted gain=[round(test_gain * 100, 0.1)]%; source room gain=[round(room_gain * 100, 0.1)]%.")
	to_chat(src, span_warning("Non-destructive numerical preview only. The selected event profile and live playback are unchanged; client rendering is not simulated."))


/// Runs a bounded zero-volume workload through production playsound propagation.
/proc/m2_run_acoustic_stress_test(client/admin_client, duration_seconds, interval_seconds, source_mode)
	set waitfor = FALSE
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A || A.m2_stress_test_active)
		if(admin_client)
			to_chat(admin_client, span_warning("An acoustic stress test is already running or the acoustic system is unavailable."))
		return
	var/list/sources = list()
	if(source_mode == "NPC sources")
		for(var/mob/living/candidate as anything in GLOB.alive_mob_list)
			if(candidate && !candidate.client && get_turf(candidate))
				sources += candidate
			if(length(sources) >= 30)
				break
	else
		for(var/client/C as anything in GLOB.clients)
			if(C.mob && get_turf(C.mob))
				sources += C.mob
			if(length(sources) >= 30)
				break
	if(!length(sources))
		if(admin_client)
			to_chat(admin_client, span_warning("No valid source mobs were found."))
		return
	A.m2_stress_test_active = TRUE
	A.m2_stress_test_stop_requested = FALSE
	A.m2_stress_test_events = 0
	A.m2_stress_test_candidates = 0
	A.m2_stress_test_submitted = 0
	A.m2_stress_test_cpu_ms_total = 0
	A.m2_stress_test_cpu_ms_peak = 0
	var/start_time = world.time
	var/end_time = start_time + round(duration_seconds * 10)
	var/start_route_searches = A.m2_route_searches
	var/start_route_expansions = A.m2_route_expansions_total
	var/start_listener_searches = A.m2_listener_candidate_searches
	var/start_listener_time_ds = A.m2_listener_discovery_time_ds_total
	var/start_listener_grid_cells = A.m2_listener_grid_cells_scanned
	var/cycles = 0
	var/event_cap_reached = FALSE
	var/max_stress_events = 300
	var/sound_sample = 'modular_rmh/sound/combat/ranged/puffershot.ogg'
	if(admin_client)
		to_chat(admin_client, span_notice("Starting zero-volume acoustic stress test: [source_mode], [length(sources)] sources, [duration_seconds] seconds. No sound should be audible."))
	log_admin("[admin_client ? admin_client.ckey : "unknown"] started RMH acoustic stress test ([source_mode], [duration_seconds]s).")
	while(world.time < end_time && !A.m2_stress_test_stop_requested && !event_cap_reached)
		if(!admin_client || !admin_client.mob)
			break
		var/processed = 0
		for(var/mob/source_mob as anything in sources)
			if(world.time >= end_time || A.m2_stress_test_stop_requested || A.m2_stress_test_events >= max_stress_events)
				event_cap_reached = A.m2_stress_test_events >= max_stress_events
				break
			if(!source_mob || QDELETED(source_mob) || !get_turf(source_mob))
				continue
			var/list/delivery_stats = list()
			var/start_usage = TICK_USAGE
			playsound(source_mob, sound_sample, 0, FALSE, 0, acoustic_profile = /datum/acoustic_event_profile/weapon_report, acoustic_delivery_stats = delivery_stats, acoustic_stress_silent = TRUE)
			var/event_cpu_ms = max(0, TICK_USAGE_TO_MS(start_usage))
			A.m2_stress_test_events++
			A.m2_stress_test_candidates += delivery_stats["candidate_listeners"] || 0
			A.m2_stress_test_submitted += delivery_stats["submitted_listeners"] || 0
			A.m2_stress_test_cpu_ms_total += event_cpu_ms
			A.m2_stress_test_cpu_ms_peak = max(A.m2_stress_test_cpu_ms_peak, event_cpu_ms)
			processed++
			if(processed >= 5)
				processed = 0
				sleep(1)
		cycles++
		sleep(max(1, round(interval_seconds * 10)))
	var/elapsed = max(0.1, (world.time - start_time) / 10)
	var/average_cpu = A.m2_stress_test_events ? A.m2_stress_test_cpu_ms_total / A.m2_stress_test_events : 0
	var/average_candidates = A.m2_stress_test_events ? A.m2_stress_test_candidates / A.m2_stress_test_events : 0
	var/stop_reason = A.m2_stress_test_stop_requested ? "stopped by admin" : (event_cap_reached ? "event cap reached" : (world.time >= end_time ? "duration completed" : "admin disconnected"))
	var/route_search_delta = A.m2_route_searches - start_route_searches
	var/route_expansion_delta = A.m2_route_expansions_total - start_route_expansions
	var/listener_search_delta = A.m2_listener_candidate_searches - start_listener_searches
	var/listener_time_ds_delta = A.m2_listener_discovery_time_ds_total - start_listener_time_ds
	var/listener_grid_cell_delta = A.m2_listener_grid_cells_scanned - start_listener_grid_cells
	A.m2_stress_test_last_summary = "[source_mode]; events=[A.m2_stress_test_events]; candidates=[A.m2_stress_test_candidates]; elapsed=[round(elapsed, 1)]s; avg_cpu=[round(average_cpu, 3)]ms; peak_cpu=[round(A.m2_stress_test_cpu_ms_peak, 3)]ms; route_searches=[route_search_delta]; route_expansions=[route_expansion_delta]; listener_searches=[listener_search_delta]; listener_time_ds=[listener_time_ds_delta]; [stop_reason]."
	A.m2_stress_test_active = FALSE
	A.m2_stress_test_stop_requested = FALSE
	if(admin_client)
		to_chat(admin_client, span_notice("<b>ACOUSTIC STRESS TEST COMPLETE</b> — [stop_reason]"))
		to_chat(admin_client, "Mode=[source_mode] sources=[length(sources)] cycles=[cycles] elapsed=[round(elapsed, 1)]s events=[A.m2_stress_test_events] ([round(A.m2_stress_test_events / elapsed, 1)]/s).")
		to_chat(admin_client, "Listener candidates=[A.m2_stress_test_candidates] ([round(average_candidates, 1)]/event); local submissions=[A.m2_stress_test_submitted] (expected zero for silent volume).")
		to_chat(admin_client, "Event CPU=[round(A.m2_stress_test_cpu_ms_total, 2)]ms total; [round(average_cpu, 3)]ms/event average; [round(A.m2_stress_test_cpu_ms_peak, 3)]ms peak.")
		to_chat(admin_client, "Propagation delta: route searches=[route_search_delta], expanded nodes=[route_expansion_delta]; listener discovery searches=[listener_search_delta], grid cells=[listener_grid_cell_delta], accumulated discovery time=[listener_time_ds_delta] deciseconds.")
		to_chat(admin_client, span_warning("This measures server-side propagation and local playback setup only. It does not measure client decoding/rendering, projectile simulation, or collision cost."))
	log_admin("RMH acoustic stress test ended: [A.m2_stress_test_last_summary]")


/client/verb/acoustic_debug_start_stress_test()
	set name = "Start Acoustic Stress Test"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A || A.m2_stress_test_active)
		to_chat(src, span_warning("An acoustic stress test is already running or the acoustic system is unavailable."))
		return
	var/source_mode = input(src, "Choose the source population.", "Acoustic Stress Test") as null|anything in list("Connected player sources", "NPC sources")
	if(!source_mode || !mob)
		return
	var/duration_seconds = input(src, "Duration in seconds (5–30).", "Acoustic Stress Test", 10) as null|num
	if(isnull(duration_seconds) || !mob)
		return
	duration_seconds = clamp(duration_seconds, 5, 30)
	var/interval_seconds = input(src, "Delay between source batches in seconds (0.5–3).", "Acoustic Stress Test", 1) as null|num
	if(isnull(interval_seconds) || !mob)
		return
	interval_seconds = clamp(interval_seconds, 0.5, 3)
	var/confirmation = alert(src, "This runs bounded zero-volume acoustic events for [duration_seconds] seconds. It can create server load, but should not produce audible output. Continue?", "Confirm Acoustic Stress Test", "Start", "Cancel")
	if(confirmation != "Start" || !mob)
		return
	m2_run_acoustic_stress_test(src, duration_seconds, interval_seconds, source_mode)


/client/verb/acoustic_debug_stop_stress_test()
	set name = "Stop Acoustic Stress Test"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A || !A.m2_stress_test_active)
		to_chat(src, span_warning("No acoustic stress test is currently running."))
		return
	A.m2_stress_test_stop_requested = TRUE
	to_chat(src, span_notice("Acoustic stress-test stop requested. It will stop after the current bounded batch."))


/// Exact corrected-Rimstation name for the existing engine counter report.
/client/verb/acoustic_debug_search_stats()
	set name = "Acoustic Search Stats"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	acoustic_debug_report()


/// Exact corrected-Rimstation name for the existing room-profile inspection.
/client/verb/acoustic_debug_inspect_room()
	set name = "Inspect Acoustic Room"
	set category = "Debug.Acoustic"
	if(!holder)
		return
	acoustic_debug_inspect_profile()


/// Trace a full or direct acoustic event between arbitrary turfs.
/client/verb/acoustic_debug_trace_path()
	set name = "Trace Acoustic Path"
	set category = "Debug.Acoustic"
	if(!holder || !mob)
		return
	var/datum/acoustic_system/A = GLOB.acoustic_system
	if(!A)
		return
	var/list/candidate_turfs = list()
	for(var/turf/T in range(12, mob))
		candidate_turfs += T
	if(length(candidate_turfs) < 2)
		to_chat(src, span_warning("At least two nearby turfs are required."))
		return
	var/turf/source_turf = input(src, "Choose the sound source turf.", "Acoustic Trace: Source") as null|anything in candidate_turfs
	if(!source_turf || !mob)
		return
	var/turf/listener_turf = input(src, "Choose the listener turf.", "Acoustic Trace: Listener") as null|anything in candidate_turfs
	if(!listener_turf || !mob)
		return
	var/list/profile_types = typesof(/datum/acoustic_event_profile)
	var/profile_type = input(src, "Choose the event profile.", "Acoustic Trace: Event") as null|anything in profile_types
	if(!profile_type || !mob)
		return
	var/datum/acoustic_event_profile/profile = A.get_event_profile(profile_type)
	if(!profile)
		return
	var/list/transmission
	var/route_distance = null
	var/search_status = "DIRECT"
	var/expanded = 0
	var/pending = 0
	if(profile.pipeline == ACOUSTIC_PIPELINE_FULL)
		var/reference_volume = profile.propagation_reference_volume > 0 ? profile.propagation_reference_volume : 60
		var/max_distance = SOUND_RANGE * profile.range_multiplier
		var/audible_distance = CALCULATE_MAX_SOUND_AUDIBLE_DISTANCE(reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
		var/list/distances = list()
		var/list/route_map = A.m2_get_full_transmission_map(source_turf, audible_distance, profile, distances, reference_volume, max_distance, SOUND_DEFAULT_FALLOFF_DISTANCE, SOUND_FALLOFF_EXPONENT)
		if(!route_map)
			to_chat(src, span_warning("Full propagation returned no route map."))
			return
		search_status = route_map["_acoustic_status"] || "UNKNOWN"
		transmission = route_map[listener_turf]
		route_distance = distances[listener_turf]
		expanded = route_map["_acoustic_expanded"] || 0
		pending = route_map["_acoustic_pending"] || 0
	else
		var/list/direct_distance = list()
		transmission = A.m2_direct_transmission(source_turf, listener_turf, profile, direct_distance, FALSE)
		if(islist(direct_distance) && length(direct_distance))
			route_distance = direct_distance[1]
	if(!islist(transmission) || isnull(route_distance))
		var/no_path_label = (search_status == "COMPLETE" || search_status == "DIRECT") ? "NO_PATH" : "UNKNOWN"
		to_chat(src, span_warning("[no_path_label]: no settled route to selected listener turf. An incomplete full search does not prove acoustic isolation."))
		return
	var/weighted_gain = A.m2_get_event_gain(transmission, profile)
	var/datum/acoustic_room_profile/source_room = A.get_room_profile(source_turf)
	var/datum/acoustic_room_profile/listener_room = A.get_room_profile(listener_turf)
	var/delta_x = source_turf.x - listener_turf.x
	var/delta_y = source_turf.y - listener_turf.y
	var/geometric_distance = sqrt((delta_x * delta_x) + (delta_y * delta_y))
	to_chat(src, span_admin("<b>Acoustic path trace</b>: [profile_type] pipeline=[profile.pipeline] source=[source_turf.x],[source_turf.y],[source_turf.z] listener=[listener_turf.x],[listener_turf.y],[listener_turf.z]"))
	to_chat(src, "Route status=[search_status] distance=[round(route_distance, 0.01)] tiles; geometric distance=[round(geometric_distance, 0.01)]; Z delta=[listener_turf.z - source_turf.z].")
	to_chat(src, "Transmission: low=[round(transmission[1] * 100, 0.1)]% mid=[round(transmission[2] * 100, 0.1)]% high=[round(transmission[3] * 100, 0.1)]%; weighted gain=[round(weighted_gain * 100, 0.1)]%.")
	to_chat(src, "Room profiles: source=[source_room ? source_room.type : "none"] gain=[source_room ? source_room.room_level_gain : 1]; listener=[listener_room ? listener_room.type : "none"].")
	to_chat(src, "Search budget: expanded=[expanded] pending=[pending]. The current RMH route API returns settled transmission and pan data, not a reconstructable ordered path image.")
