/// Deterministic tests for event-profile cache and weighted transmission math.
/datum/unit_test/acoustic_event_profile_registry/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/datum/acoustic_event_profile/report = system.get_event_profile(/datum/acoustic_event_profile/weapon_report)
	var/datum/acoustic_event_profile/tail = system.get_event_profile(/datum/acoustic_event_profile/weapon_tail)
	TEST_ASSERT_NOTNULL(report, "Weapon report profile must resolve")
	TEST_ASSERT_NOTNULL(tail, "Weapon tail profile must resolve")
	TEST_ASSERT_EQUAL(report, system.get_event_profile(/datum/acoustic_event_profile/weapon_report), "Profile instances should be cached by type")
	TEST_ASSERT_EQUAL(report.pipeline, ACOUSTIC_PIPELINE_FULL, "Weapon report must use full propagation")
	TEST_ASSERT_EQUAL(tail.pipeline, ACOUSTIC_PIPELINE_FULL, "Weapon tail must use full propagation")
	TEST_ASSERT_EQUAL(report.propagation_reference_volume, 100, "Weapon report should use stable shared coverage volume")
	TEST_ASSERT_EQUAL(tail.propagation_reference_volume, 100, "Weapon tail should use stable shared coverage volume")
	TEST_ASSERT_EQUAL(report.range_multiplier, tail.range_multiplier, "Paired report and tail must share route radius")
	TEST_ASSERT_EQUAL(report.low_band_weight, tail.low_band_weight, "Paired report and tail must share low-band route weighting")
	TEST_ASSERT_EQUAL(report.mid_band_weight, tail.mid_band_weight, "Paired report and tail must share mid-band route weighting")
	TEST_ASSERT_EQUAL(report.high_band_weight, tail.high_band_weight, "Paired report and tail must share high-band route weighting")
	qdel(system)


/datum/unit_test/acoustic_weighted_transmission/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/datum/acoustic_event_profile/profile = allocate(/datum/acoustic_event_profile)
	profile.low_band_weight = 0.2
	profile.mid_band_weight = 0.3
	profile.high_band_weight = 0.5
	profile.transmission_gain_floor = 0
	var/list/transmission = list(0.5, 0.25, 1)
	var/weighted_quality = system.m2_get_weighted_quality(transmission, profile)
	TEST_ASSERT(abs(weighted_quality - 0.675) < 0.0001, "Weighted transmission should combine all three bands using event weights")
	TEST_ASSERT(abs(system.m2_get_event_gain(transmission, profile) - 0.675) < 0.0001, "Event gain should preserve weighted quality above its floor")
	profile.transmission_gain_floor = 0.8
	TEST_ASSERT(abs(system.m2_get_event_gain(transmission, profile) - 0.8) < 0.0001, "Transmission floor should apply after spectral weighting")
	qdel(profile)
	qdel(system)


/datum/unit_test/acoustic_stress_profile_config/Run()
	// Verify the profile-level conditions used by the silent stress workload.
	var/datum/acoustic_event_profile/report = new /datum/acoustic_event_profile/weapon_report
	TEST_ASSERT_EQUAL(report.pipeline, ACOUSTIC_PIPELINE_FULL, "Stress workload must exercise the full propagation pipeline")
	TEST_ASSERT(report.propagation_reference_volume > 0, "Stress workload needs deterministic propagation coverage")
	qdel(report)


/datum/unit_test/acoustic_soundbank_registry/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/datum/acoustic_soundbank/bank = system.get_ammunition_soundbank_type(/datum/acoustic_soundbank/musket_ball)
	TEST_ASSERT_NOTNULL(bank, "Explicit musket soundbank must resolve")
	TEST_ASSERT_EQUAL(bank, system.get_ammunition_soundbank_type(/datum/acoustic_soundbank/musket_ball), "Soundbank datums should be cached by exact type")
	TEST_ASSERT_NOTNULL(bank.room_tails["indoors_small_close"], "Musket bank should contain its configured small-room tail")
	for(var/room_key in list("middle", "dull", "tunnel", "reflection_sniper", "indoors_small_close", "indoors_large_close", "urban_city_close", "urban_town_mid", "noise_field_mid_end"))
		TEST_ASSERT_NOTNULL(bank.room_tails[room_key], "Musket bank should resolve the [room_key] room-tail class")
	TEST_ASSERT_NULL(system.get_ammunition_soundbank_type(null), "Missing soundbank type must not fall back to another bank")
	qdel(system)

/// Turf overrides take precedence over area overrides; AUTO resolves a compartment profile.
/datum/unit_test/acoustic_room_classification_modes/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/turf/origin = run_loc_floor_bottom_left
	var/area/test_area = get_area(origin)
	TEST_ASSERT_NOTNULL(test_area, "Acoustic classification fixture must have an area")
	var/old_area_mode = test_area.acoustic_profile_mode
	var/old_area_profile = test_area.acoustic_room_profile
	var/old_turf_profile = origin.acoustic_room_profile

	test_area.acoustic_profile_mode = "OVERRIDE"
	test_area.acoustic_room_profile = /datum/acoustic_room_profile/large
	var/datum/acoustic_room_profile/area_override = system.get_room_profile(origin)
	TEST_ASSERT_EQUAL(area_override.type, /datum/acoustic_room_profile/large, "Area OVERRIDE must force its selected profile")

	origin.acoustic_room_profile = /datum/acoustic_room_profile/reflective
	var/datum/acoustic_room_profile/turf_override = system.get_room_profile(origin)
	TEST_ASSERT_EQUAL(turf_override.type, /datum/acoustic_room_profile/reflective, "Turf override must take precedence over the area")

	origin.acoustic_room_profile = null
	test_area.acoustic_profile_mode = "AUTO"
	test_area.acoustic_room_profile = null
	var/datum/acoustic_room_profile/automatic = system.get_room_profile(origin)
	TEST_ASSERT_NOTNULL(automatic, "AUTO mode must resolve a safe room profile")
	var/datum/acoustic_compartment/compartment = system.m2_compartment_by_turf[origin]
	if(compartment)
		TEST_ASSERT(compartment.m2_complete, "Automatic room classification must only use complete compartments")
		TEST_ASSERT_NOTNULL(compartment.m2_classification_reason, "Automatic classification must retain its reason")

	origin.acoustic_room_profile = old_turf_profile
	test_area.acoustic_profile_mode = old_area_mode
	test_area.acoustic_room_profile = old_area_profile
	qdel(system)

/// The acoustic implementation requires the actual RMH profile and soundbank registry.
/datum/unit_test/acoustic_rmh_content_contract/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/list/failures = list()
	TEST_ASSERT(system.m2_validate_content_contract(failures), "RMH acoustic content contract must resolve all required profiles and soundbanks")
	TEST_ASSERT_EQUAL(length(failures), 0, "A valid RMH content registry must not produce integration failures")
	qdel(system)



/// Missing host services must be reported without dereferencing or mutating globals.
/datum/unit_test/acoustic_rmh_missing_host_services/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/list/failures = list()
	TEST_ASSERT(!system.m2_validate_host_contract(failures, null, null, null), "Missing RMH host services must fail the integration contract")
	TEST_ASSERT_EQUAL(length(failures), 3, "Each missing core service must produce its own diagnostic")
	TEST_ASSERT(findtext(jointext(failures, " | "), "Sounds subsystem"), "Missing sound subsystem diagnostic must identify the service")
	TEST_ASSERT(findtext(jointext(failures, " | "), "Spatial Grid subsystem"), "Missing spatial-grid diagnostic must identify the service")
	TEST_ASSERT(findtext(jointext(failures, " | "), "Mobs subsystem"), "Missing mob subsystem diagnostic must identify the service")
	qdel(system)


/// Wrong host-service types must be rejected before any service fields are read.
/datum/unit_test/acoustic_rmh_wrong_host_service_types/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/datum/not_a_subsystem = new
	var/list/failures = list()
	TEST_ASSERT(!system.m2_validate_host_contract(failures, not_a_subsystem, not_a_subsystem, not_a_subsystem), "Wrong host-service types must fail validation")
	TEST_ASSERT_EQUAL(length(failures), 3, "Each incorrectly typed service must produce one diagnostic")
	qdel(not_a_subsystem)
	qdel(system)


/// Content contract must reject wrong profile and soundbank paths independently.
/datum/unit_test/acoustic_rmh_invalid_content_types/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/list/failures = list()
	var/list/invalid_event_profiles = list(/datum)
	var/list/invalid_room_profiles = list(/datum)
	TEST_ASSERT(!system.m2_validate_content_contract(failures, invalid_event_profiles, invalid_room_profiles, /datum), "Invalid modular content types must fail validation")
	TEST_ASSERT_EQUAL(length(failures), 3, "Invalid event, room and ammunition definitions must each be diagnosed")
	qdel(system)


/// Repeated route edges should reuse the turf's resolved room-profile datum.
/datum/unit_test/acoustic_room_profile_turf_cache/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/turf/test_turf = run_loc_floor_bottom_left
	var/old_profile = test_turf.acoustic_room_profile
	var/datum/acoustic_room_profile/first = system.get_room_profile(test_turf)
	var/hits_before = system.m2_room_profile_turf_cache_hits
	var/datum/acoustic_room_profile/second = system.get_room_profile(test_turf)
	TEST_ASSERT_EQUAL(first, second, "Repeated turf profile lookups should reuse the resolved profile datum")
	TEST_ASSERT_EQUAL(system.m2_room_profile_turf_cache_hits, hits_before + 1, "Second lookup should hit the per-turf cache")

	TEST_ASSERT(system.m2_set_room_profile(test_turf, /datum/acoustic_room_profile/reflective), "Runtime turf profile assignment should succeed")
	var/datum/acoustic_room_profile/updated = system.get_room_profile(test_turf)
	TEST_ASSERT_EQUAL(updated.type, /datum/acoustic_room_profile/reflective, "Profile generation change must invalidate the turf cache")
	TEST_ASSERT(system.m2_set_room_profile(test_turf, old_profile), "Original turf profile should be restorable")
	qdel(system)


/datum/unit_test/acoustic_portal_structure_cache/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/turf/test_turf = run_loc_floor_bottom_left
	system.m2_get_portal_structure(test_turf)
	var/hits_before = system.m2_portal_structure_cache_hits
	system.m2_get_portal_structure(test_turf)
	TEST_ASSERT_EQUAL(system.m2_portal_structure_cache_hits, hits_before + 1, "Repeated portal structure lookup should hit the topology cache")
	qdel(system)


/// Powder weapons should manufacture the bank-owning casing while preserving
/// compatibility with generic same-caliber lead balls loaded by hand.
/datum/unit_test/acoustic_powder_magazine_casing/Run()
	var/obj/item/ammo_box/magazine/internal/shot/musk/loaded/magazine = new
	TEST_ASSERT_EQUAL(magazine.ammo_type, /obj/item/ammo_casing/caseless/bullet/musket, "Standard powder magazines must use the dedicated musket casing")
	var/obj/item/ammo_casing/round = magazine.get_round()
	TEST_ASSERT_NOTNULL(round, "A test acoustic powder magazine should contain a round")
	TEST_ASSERT_EQUAL(round.type, /obj/item/ammo_casing/caseless/bullet/musket, "Powder magazine initialization must create the dedicated casing subtype")
	TEST_ASSERT_EQUAL(round.acoustic_soundbank, /datum/acoustic_soundbank/musket_ball, "The chambered musket casing must retain its soundbank")
	qdel(round)
	var/obj/item/ammo_casing/generic_round = new /obj/item/ammo_casing/caseless/bullet
	TEST_ASSERT(magazine.give_round(generic_round), "Powder magazines must preserve same-caliber lead-ball compatibility")
	TEST_ASSERT_EQUAL(generic_round.acoustic_soundbank, /datum/acoustic_soundbank/musket_ball, "Accepted generic lead balls must receive the powder soundbank")
	qdel(generic_round)
	qdel(magazine)


/// Cannon reports have a dedicated bank because cannon fire bypasses the gun
/// firing pipeline entirely.
/datum/unit_test/acoustic_cannon_soundbank/Run()
	var/datum/acoustic_soundbank/bank = new /datum/acoustic_soundbank/cannon_report
	TEST_ASSERT(islist(bank.room_tails), "Cannon soundbank must define room-tail samples")
	TEST_ASSERT(bank.room_tails["indoors_large_close"], "Cannon soundbank must cover large indoor rooms")
	TEST_ASSERT(bank.room_tails["urban_town_mid"], "Cannon soundbank must cover town rooms")
	TEST_ASSERT_EQUAL(bank.tail_report_volume_multiplier, 1.50, "Cannon tail must preserve the configured 1.5x report multiplier")
	qdel(bank)


/// Chance failures consume one logical loop cadence instead of retrying every subsystem tick.
/datum/unit_test/acoustic_loop_attempt_cadence/Run()
	var/datum/looping_sound/loop = allocate(/datum/looping_sound)
	loop.mid_length = 10
	TEST_ASSERT(loop.should_attempt_loop(100), "The first logical loop attempt should be immediate.")
	TEST_ASSERT(!loop.should_attempt_loop(101), "A failed chance roll must not cause a retry on the next tick.")
	TEST_ASSERT(!loop.should_attempt_loop(110), "The strict legacy interval boundary must be preserved.")
	TEST_ASSERT(loop.should_attempt_loop(111), "The next chance attempt should occur after the configured mid_length cadence.")
	TEST_ASSERT(!loop.is_loop_attempt_due(112), "A failed chance roll must leave the next logical attempt scheduled, not due immediately.")
	TEST_ASSERT_EQUAL(loop.get_process_interval(), 10, "A 10-decisecond acoustic cadence should remain unchanged.")

	loop.acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	loop.mid_length = 1
	loop.active_sound = 'sound/blank.ogg'
	loop.acoustic_refresh_interval = 10
	loop.last_acoustic_refresh_time = 200
	loop.last_loop_attempt_time = 300

	TEST_ASSERT_EQUAL(loop.get_process_interval(), 30, "Ambient loops should refresh listener state on the profile cadence.")
	TEST_ASSERT(!loop.is_loop_attempt_due(310), "Acoustic loop attempts must preserve the strict 10-decisecond boundary.")
	TEST_ASSERT(loop.is_loop_attempt_due(311), "Acoustic loop attempts should become due after the 10-decisecond floor.")
	TEST_ASSERT(!loop.should_refresh_acoustic(230), "Refresh should respect the ambient profile interval boundary.")
	TEST_ASSERT(loop.should_refresh_acoustic(231), "Listener refresh should become due independently of chance cadence.")
	qdel(loop)


/// max_loops counts logical mid_length attempts, not intermediate acoustic listener refreshes.
/datum/unit_test/acoustic_loop_max_iterations/Run()
	var/datum/looping_sound/loop = allocate(/datum/looping_sound)
	loop.max_loops = 2
	TEST_ASSERT(loop.consume_loop_iteration(), "First configured loop iteration should be allowed.")
	TEST_ASSERT(loop.consume_loop_iteration(), "Second configured loop iteration should be allowed.")
	TEST_ASSERT(!loop.consume_loop_iteration(), "The next logical iteration should stop at max_loops.")
	TEST_ASSERT_EQUAL(loop.cur_num_loops, 0, "Existing max_loops completion reset should be preserved.")
	qdel(loop)


/// Only non-direct full-propagation loops enter the bounded acoustic scheduler.
/datum/unit_test/acoustic_loop_dispatch_classification/Run()
	var/datum/looping_sound/loop = allocate(/datum/looping_sound)
	loop.acoustic_profile = /datum/acoustic_event_profile/ambient_loop
	TEST_ASSERT(!loop.uses_full_acoustic_dispatch(), "Ambient loops should stay on the direct propagation path.")
	loop.direct = TRUE
	TEST_ASSERT(!loop.uses_full_acoustic_dispatch(), "Direct client playback must retain its immediate path.")
	qdel(loop)


/// The acoustic queue is FIFO, de-duplicates sources and enforces a per-world-time dispatch budget.
/datum/unit_test/acoustic_loop_scheduler_budget/Run()
	var/datum/controller/subsystem/soundloopers/scheduler = allocate(/datum/controller/subsystem/soundloopers)
	var/datum/looping_sound/first = allocate(/datum/looping_sound)
	var/datum/looping_sound/second = allocate(/datum/looping_sound)
	var/datum/looping_sound/third = allocate(/datum/looping_sound)
	scheduler.processing = list(first, second, third)
	first.stopped = FALSE
	second.stopped = FALSE
	third.stopped = FALSE
	TEST_ASSERT(scheduler.queue_acoustic_dispatch(first), "First source should enter the pending queue.")
	TEST_ASSERT(!scheduler.queue_acoustic_dispatch(first), "A source must not be queued twice.")
	TEST_ASSERT(scheduler.queue_acoustic_dispatch(second), "Second source should enter the pending queue.")
	TEST_ASSERT(scheduler.queue_acoustic_dispatch(third), "Third source should enter the pending queue.")
	TEST_ASSERT_EQUAL(scheduler.pop_acoustic_dispatch(), first, "FIFO scheduling should service the oldest source first.")
	TEST_ASSERT_EQUAL(scheduler.pop_acoustic_dispatch(), second, "FIFO scheduling should not starve the second source.")
	scheduler.max_acoustic_dispatches_per_tick = 2
	TEST_ASSERT(scheduler.consume_acoustic_dispatch_budget(500), "First dispatch should consume the first budget unit.")
	TEST_ASSERT(scheduler.consume_acoustic_dispatch_budget(500), "Second dispatch should consume the second budget unit.")
	TEST_ASSERT(!scheduler.consume_acoustic_dispatch_budget(500), "The scheduler must stop at the per-tick budget.")
	TEST_ASSERT(scheduler.consume_acoustic_dispatch_budget(501), "A new world-time tick should replenish the budget.")
	scheduler.remove_acoustic_dispatch(third)
	TEST_ASSERT(!third.acoustic_dispatch_pending, "Stopping a queued source should clear its pending flag.")
	first.stopped = TRUE
	second.stopped = TRUE
	third.stopped = TRUE
	qdel(first)
	qdel(second)
	qdel(third)
	qdel(scheduler)


/// Route-derived bounds are cached on the route map; live listener discovery remains outside this cache.
/datum/unit_test/acoustic_listener_discovery_bounds_cache/Run()
	var/datum/acoustic_system/system = allocate(/datum/acoustic_system)
	var/turf/origin = run_loc_floor_bottom_left
	var/turf/adjacent = get_step(origin, EAST)
	TEST_ASSERT_NOTNULL(adjacent, "Listener-bounds test needs an adjacent turf.")
	var/list/route_map = list()
	route_map[origin] = list(1, 1, 1)
	route_map[adjacent] = list(1, 1, 1)
	var/list/first = system.m2_get_listener_discovery_bounds(route_map)
	TEST_ASSERT_NOTNULL(first, "Route map should produce listener-discovery bounds.")
	TEST_ASSERT_EQUAL(first["route_turfs"], 2, "Bounds should account for both route turfs.")
	TEST_ASSERT_EQUAL(length(first["z_levels"]), 1, "Same-level route turfs should produce one Z-level bound.")
	var/hits_before = system.m2_listener_bounds_cache_hits
	var/list/second = system.m2_get_listener_discovery_bounds(route_map)
	TEST_ASSERT_EQUAL(second, first, "Repeated refresh should reuse the route-derived bounds object.")
	TEST_ASSERT_EQUAL(system.m2_listener_bounds_cache_hits, hits_before + 1, "Second lookup should hit the cached route bounds.")
	TEST_ASSERT_EQUAL(system.m2_listener_bounds_cache_misses, 1, "Only the first lookup should build route-derived bounds.")
	TEST_ASSERT_EQUAL(system.m2_listener_bounds_turfs_scanned, 2, "The route footprint should be scanned only during the initial bounds build.")
	qdel(system)
