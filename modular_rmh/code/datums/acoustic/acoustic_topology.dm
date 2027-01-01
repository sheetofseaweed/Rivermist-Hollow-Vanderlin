/*
 * Rivermist Hollow acoustic topology — Milestone 2.
 *
 * Compartments:
 *   Connected regions of traversable floor.
 *
 * Portals:
 *   Doors and windows which connect adjacent compartments.
 *
 * Routes:
 *   Direct events use a same-Z direct route.
 *   Full events use bounded frequency-weighted propagation. Resolved doors
 *   and windows are crossed through compartment-graph edges; local movement
 *   within rooms and unresolved-topology fallback remain turf-based.
 *
 * Z-levels are not globally connected merely because the map considers them
 * linked. A vertical acoustic edge must be locally justified by transparent
 * or explicitly open physical geometry.
 */


/datum/acoustic_compartment
	var/list/m2_turfs = list()
	var/list/m2_portals = list()
	/// Compartment-graph edges for native portal-level routing.
	var/list/m2_graph_edges = list()
	var/m2_complete = FALSE
	var/m2_generation = 0
	/// Automatically resolved room character for this physical compartment.
	var/m2_profile_type = /datum/acoustic_room_profile/default
	var/m2_classification_reason = "not classified"
	var/m2_room_size = 0
	var/m2_wall_ratio = 0
	var/m2_aspect_ratio = 1


/datum/acoustic_compartment/Destroy(force)
	m2_turfs = null
	m2_portals = null
	m2_graph_edges = null
	m2_profile_type = null
	m2_classification_reason = null
	return ..()


/datum/acoustic_portal_edge
	/// The two room compartments joined by this physical portal.
	var/datum/acoustic_compartment/m2_a
	var/datum/acoustic_compartment/m2_b
	/// All room-side turf endpoints for each side of a multi-tile portal.
	var/list/m2_a_endpoints = list()
	var/list/m2_b_endpoints = list()
	var/datum/acoustic_portal/m2_portal
	var/list/m2_transmission = list(1, 1, 1)
	var/m2_generation = 0


/datum/acoustic_portal_edge/Destroy(force)
	m2_a = null
	m2_b = null
	m2_a_endpoints = null
	m2_b_endpoints = null
	m2_portal = null
	m2_transmission = null
	return ..()


/datum/acoustic_portal
	var/turf/m2_anchor
	var/list/m2_footprint = list()
	var/atom/movable/m2_structure

	/// A portal can connect more than two compartments.
	var/list/m2_connected_compartments = list()
	var/list/m2_graph_edges = list()

	var/m2_kind = "opening"
	var/m2_open = TRUE

	/// Low, mid, high transmission.
	var/list/m2_transmission = list(1, 1, 1)

	var/m2_generation = 0
	var/m2_endpoints_resolved = FALSE


/datum/acoustic_portal/Destroy(force)
	for(var/datum/acoustic_portal_edge/E as anything in m2_graph_edges)
		if(E && !QDELETED(E))
			qdel(E)
	m2_anchor = null
	m2_footprint = null
	m2_structure = null
	m2_connected_compartments = null
	m2_graph_edges = null
	m2_transmission = null
	return ..()


/datum/acoustic_system/proc/m2_get_door(turf/T)
	if(!T)
		return null

	for(var/obj/structure/door/D in T)
		return D

	return null


/datum/acoustic_system/proc/m2_get_window(turf/T)
	if(!T)
		return null

	for(var/obj/structure/window/W in T)
		return W

	return null


/datum/acoustic_system/proc/m2_get_portal_structure(turf/T)
	if(!T)
		return null
	m2_ensure_topology_current()

	// Most queried turfs are not doors or windows. Cache both positive and
	// negative results for the current topology generation so route expansion
	// does not repeatedly iterate turf contents.
	var/cached_structure = m2_portal_structure_cache[T]
	if(cached_structure)
		m2_portal_structure_cache_hits++
		return cached_structure == "NO_PORTAL" ? null : cached_structure

	m2_portal_structure_cache_misses++
	var/obj/structure/door/D = m2_get_door(T)
	if(D)
		if(length(m2_portal_structure_cache) >= 65536)
			m2_portal_structure_cache.Cut()
		m2_portal_structure_cache[T] = D
		return D

	var/obj/structure/window/W = m2_get_window(T)
	if(W)
		if(length(m2_portal_structure_cache) >= 65536)
			m2_portal_structure_cache.Cut()
		m2_portal_structure_cache[T] = W
		return W

	// Associative lookup needs a truthy sentinel for negative results.
	// Bound the derived cache so exploring a very large map cannot grow it
	// without limit. A clear only causes future contents scans, never stale data.
	if(length(m2_portal_structure_cache) >= 65536)
		m2_portal_structure_cache.Cut()
	m2_portal_structure_cache[T] = "NO_PORTAL"
	return null


/datum/acoustic_system/proc/m2_is_portal_turf(turf/T)
	return !!m2_get_portal_structure(T)


/datum/acoustic_system/proc/m2_is_compartment_floor(turf/T)
	if(!T)
		return FALSE

	if(T.density || T.opacity)
		return FALSE

	if(m2_is_portal_turf(T))
		return FALSE

	return TRUE


/datum/acoustic_system/proc/m2_get_door_transmission(obj/structure/door/D)
	if(!D)
		return list(1, 1, 1)

	if(!D.density || D.door_opened)
		return list(1, 1, 1)

	// A built-in viewport is a small aperture, not an open doorway.
	if(D.windowed)
		return list(0.78, 0.56, 0.34)

	// Closed solid doors pass low frequencies more readily.
	return list(0.72, 0.46, 0.22)


/datum/acoustic_system/proc/m2_get_window_transmission(obj/structure/window/W)
	if(!W)
		return list(1, 1, 1)

	if(W.obj_broken)
		return list(1, 1, 1)

	if(istype(W, /obj/structure/window/openclose))
		var/obj/structure/window/openclose/OW = W
		if(OW.climbable)
			return list(1, 1, 1)

	if(istype(W, /obj/structure/window/openclose/reinforced))
		return list(0.82, 0.64, 0.42)

	return list(0.68, 0.42, 0.18)


/datum/acoustic_system/proc/m2_get_portal_transmission(atom/movable/structure)
	if(istype(structure, /obj/structure/door))
		return m2_get_door_transmission(structure)

	if(istype(structure, /obj/structure/window))
		return m2_get_window_transmission(structure)

	return list(1, 1, 1)


/datum/acoustic_system/proc/m2_portal_is_open(atom/movable/structure)
	if(!structure)
		return TRUE

	if(istype(structure, /obj/structure/door))
		var/obj/structure/door/D = structure
		return !D.density || D.door_opened

	if(istype(structure, /obj/structure/window))
		var/obj/structure/window/W = structure

		if(W.obj_broken)
			return TRUE

		if(istype(W, /obj/structure/window/openclose))
			var/obj/structure/window/openclose/OW = W
			return OW.climbable

	return FALSE


/datum/acoustic_system/proc/m2_get_or_create_portal(turf/portal_turf)
	if(!portal_turf)
		return null
	m2_ensure_topology_current()

	var/datum/acoustic_portal/P = m2_portal_by_turf[portal_turf]
	if(P)
		return P

	var/atom/movable/structure = m2_get_portal_structure(portal_turf)
	if(!structure)
		return null

	P = new
	P.m2_anchor = portal_turf
	P.m2_footprint = list(portal_turf)
	P.m2_structure = structure
	P.m2_kind = istype(structure, /obj/structure/door) ? "door" : "window"
	P.m2_open = m2_portal_is_open(structure)
	P.m2_transmission = m2_get_portal_transmission(structure)
	P.m2_generation = m2_topology_generation
	P.m2_endpoints_resolved = FALSE

	m2_portal_by_turf[portal_turf] = P

	return P


/**
 * Flood-fill a complete compartment.
 *
 * The scan is staged in local lists. Turf-to-compartment mappings are not
 * changed until the complete region has been discovered. A region exceeding
 * the scan limit is not cached as a partial compartment.
 */
/datum/acoustic_system/proc/m2_get_or_create_compartment(turf/start_turf)
	if(!start_turf)
		return null
	m2_ensure_topology_current()

	// Resolve cached positive and negative results before classifying the turf.
	// The previous order repeated portal/floor checks for every route edge even
	// when the turf already belonged to a known compartment.
	var/datum/acoustic_compartment/existing = m2_compartment_by_turf[start_turf]
	if(existing && existing.m2_complete && existing.m2_generation == m2_topology_generation)
		return existing

	if(m2_unresolved_compartment_by_turf[start_turf] == m2_topology_generation)
		return null

	if(!m2_is_compartment_floor(start_turf))
		return null

	var/list/frontier = list(start_turf)
	var/frontier_index = 1
	var/list/visited = list(start_turf)
	var/list/region_turfs = list()

	while(frontier_index <= length(frontier))
		var/turf/current = frontier[frontier_index++]

		if(!current || !m2_is_compartment_floor(current))
			continue

		region_turfs += current

		if(length(region_turfs) > m2_compartment_scan_limit)
			for(var/turf/failed_turf as anything in visited)
				m2_unresolved_compartment_by_turf[failed_turf] = m2_topology_generation
			return null

		for(var/direction in list(NORTH, EAST, SOUTH, WEST))
			var/turf/next_turf = get_step(current, direction)

			if(!next_turf || (next_turf in visited))
				continue

			if(!m2_is_compartment_floor(next_turf))
				continue

			visited += next_turf
			frontier += next_turf

	var/datum/acoustic_compartment/C = new
	C.m2_turfs = region_turfs
	C.m2_complete = TRUE
	C.m2_generation = m2_topology_generation
	m2_classify_compartment(C)

	// Commit only after the entire flood fill has completed.
	for(var/turf/region_turf as anything in region_turfs)
		m2_compartment_by_turf[region_turf] = C

	// Resolve portals on the complete region boundary.
	for(var/turf/room_turf as anything in region_turfs)
		for(var/direction in list(NORTH, EAST, SOUTH, WEST))
			var/turf/neighbor = get_step(room_turf, direction)
			if(!neighbor || !m2_is_portal_turf(neighbor))
				continue

			var/datum/acoustic_portal/P = m2_get_or_create_portal(neighbor)
			if(P && !(P in C.m2_portals))
				C.m2_portals += P

	return C


/**
 * Resolve a conservative acoustic character for a completed physical room.
 * Classification is cached on the compartment and never changes connectivity.
 * Explicit turf/area overrides are resolved separately by get_room_profile().
 */
/datum/acoustic_system/proc/m2_classify_compartment(datum/acoustic_compartment/C)
	if(!C || !C.m2_complete || !length(C.m2_turfs))
		return FALSE

	var/min_x = 1.0e31
	var/max_x = -1.0e31
	var/min_y = 1.0e31
	var/max_y = -1.0e31
	var/wall_faces = 0
	var/open_faces = 0
	var/outdoor_area_tiles = 0
	var/list/area_hints = list()
	var/list/region_lookup = list()
	for(var/turf/room_turf as anything in C.m2_turfs)
		region_lookup[room_turf] = TRUE
	for(var/turf/room_turf as anything in C.m2_turfs)
		min_x = min(min_x, room_turf.x)
		max_x = max(max_x, room_turf.x)
		min_y = min(min_y, room_turf.y)
		max_y = max(max_y, room_turf.y)
		var/area/room_area = get_area(room_turf)
		if(room_area && room_area.outdoors)
			outdoor_area_tiles++
		if(room_area && room_area.acoustic_profile_mode == ACOUSTIC_MODE_HINT && ispath(room_area.acoustic_room_profile, /datum/acoustic_room_profile))
			var/hint_count = area_hints[room_area.acoustic_room_profile]
			area_hints[room_area.acoustic_room_profile] = hint_count + 1
		for(var/direction in list(NORTH, EAST, SOUTH, WEST))
			var/turf/neighbor = get_step(room_turf, direction)
			if(!neighbor || neighbor.density || neighbor.opacity)
				wall_faces++
			else if(!m2_is_portal_turf(neighbor) && !region_lookup[neighbor])
				open_faces++

	var/room_size = length(C.m2_turfs)
	var/bounds_x = max(max_x - min_x + 1, 1)
	var/bounds_y = max(max_y - min_y + 1, 1)
	var/aspect_ratio = max(bounds_x, bounds_y) / min(bounds_x, bounds_y)
	var/wall_ratio = wall_faces / max(wall_faces + open_faces, 1)
	var/outdoor_area_ratio = outdoor_area_tiles / max(room_size, 1)
	var/profile_type = /datum/acoustic_room_profile/indoor
	var/reason = "enclosed floor region; wall-face ratio [round(wall_ratio, 0.01)]"

	if(outdoor_area_ratio >= 0.60)
		profile_type = /datum/acoustic_room_profile/outdoor
		reason = "outdoor area coverage [round(outdoor_area_ratio, 0.01)]"
	else if(room_size >= 48 && wall_ratio >= 0.24)
		profile_type = /datum/acoustic_room_profile/large
		reason = "large enclosed compartment ([room_size] floor turfs)"
	else if(room_size >= 8 && aspect_ratio >= 3.0 && wall_ratio >= 0.20)
		profile_type = /datum/acoustic_room_profile/tunnel
		reason = "elongated enclosed compartment; aspect ratio [round(aspect_ratio, 0.01)]"
	else if(wall_ratio < 0.18)
		profile_type = /datum/acoustic_room_profile/outdoor
		reason = "open compartment; wall-face ratio [round(wall_ratio, 0.01)]"

	// A HINT supplies semantic character only when it agrees with the broad
	// geometric class. A hint cannot turn an enclosed room into an exterior.
	var/best_hint_count = 0
	var/best_hint
	for(var/hint_type in area_hints)
		if(area_hints[hint_type] > best_hint_count)
			best_hint_count = area_hints[hint_type]
			best_hint = hint_type
	if(best_hint && ispath(best_hint, /datum/acoustic_room_profile))
		var/datum/acoustic_room_profile/hint_profile = new best_hint
		var/datum/acoustic_room_profile/geometry_profile = new profile_type
		if((profile_type == /datum/acoustic_room_profile/indoor || profile_type == /datum/acoustic_room_profile/outdoor) && hint_profile.is_outdoor == geometry_profile.is_outdoor)
			profile_type = best_hint
			reason = "area hint [best_hint] agrees with compartment geometry"
		qdel(hint_profile)
		qdel(geometry_profile)

	C.m2_profile_type = profile_type
	C.m2_classification_reason = reason
	C.m2_room_size = room_size
	C.m2_wall_ratio = wall_ratio
	C.m2_aspect_ratio = aspect_ratio
	return TRUE


/datum/acoustic_system/proc/m2_refresh_portal_endpoints(datum/acoustic_portal/P)
	if(!P || !P.m2_anchor)
		return FALSE

	// Retire the previous edge objects before rebuilding this portal's graph links.
	for(var/datum/acoustic_portal_edge/old_edge as anything in P.m2_graph_edges)
		if(old_edge)
			if(old_edge.m2_a && (old_edge in old_edge.m2_a.m2_graph_edges))
				old_edge.m2_a.m2_graph_edges -= old_edge
			if(old_edge.m2_b && (old_edge in old_edge.m2_b.m2_graph_edges))
				old_edge.m2_b.m2_graph_edges -= old_edge
			qdel(old_edge)
	P.m2_graph_edges = list()
	P.m2_connected_compartments = list()

	// Group every room-side endpoint by its resolved compartment. This retains
	// all endpoints around multi-tile portals instead of reducing a portal to
	// one arbitrary anchor-side connection.
	var/list/endpoints_by_compartment = list()
	for(var/turf/footprint_turf as anything in P.m2_footprint)
		for(var/direction in list(NORTH, EAST, SOUTH, WEST))
			var/turf/neighbor = get_step(footprint_turf, direction)
			if(!neighbor || (neighbor in P.m2_footprint) || !m2_is_compartment_floor(neighbor))
				continue

			var/datum/acoustic_compartment/C = m2_get_or_create_compartment(neighbor)
			if(!C || !C.m2_complete)
				continue

			var/list/side_endpoints = endpoints_by_compartment[C]
			if(!side_endpoints)
				side_endpoints = list()
				endpoints_by_compartment[C] = side_endpoints
				P.m2_connected_compartments += C
				if(!(P in C.m2_portals))
					C.m2_portals += P
			if(!(neighbor in side_endpoints))
				side_endpoints += neighbor

	// A graph edge exists for each pair of compartments touched by the same
	// portal. This supports portals with more than two adjacent compartments.
	for(var/datum/acoustic_compartment/A as anything in P.m2_connected_compartments)
		var/list/a_endpoints = endpoints_by_compartment[A]
		for(var/datum/acoustic_compartment/B as anything in P.m2_connected_compartments)
			if(A == B || P.m2_connected_compartments.Find(B) <= P.m2_connected_compartments.Find(A))
				continue
			var/datum/acoustic_portal_edge/E = new
			E.m2_a = A
			E.m2_b = B
			E.m2_a_endpoints = a_endpoints.Copy()
			var/list/b_endpoints = endpoints_by_compartment[B]
			E.m2_b_endpoints = b_endpoints.Copy()
			E.m2_portal = P
			E.m2_transmission = P.m2_transmission.Copy()
			E.m2_generation = m2_topology_generation
			P.m2_graph_edges += E
			A.m2_graph_edges += E
			B.m2_graph_edges += E

	P.m2_open = m2_portal_is_open(P.m2_structure)
	P.m2_transmission = m2_get_portal_transmission(P.m2_structure)
	// Refresh the edge copy after the physical portal state is resolved.
	for(var/datum/acoustic_portal_edge/E as anything in P.m2_graph_edges)
		E.m2_transmission = P.m2_transmission.Copy()
		E.m2_generation = m2_topology_generation
	P.m2_generation = m2_topology_generation
	P.m2_endpoints_resolved = TRUE

	return length(P.m2_connected_compartments) > 0


/datum/acoustic_system/proc/m2_invalidate_compartment(datum/acoustic_compartment/C)
	if(!C)
		return

	for(var/turf/T as anything in C.m2_turfs)
		if(m2_compartment_by_turf[T] == C)
			m2_compartment_by_turf -= T

	qdel(C)


/**
 * Invalidate the topology and route data around a changed physical object.
 * This overload intentionally accepts an atom so callers can pass either
 * the changed structure or its turf.
 */
/datum/acoustic_system/proc/m2_invalidate_geometry(atom/changed_atom)
	if(!changed_atom)
		return FALSE

	var/turf/changed_turf = get_turf(changed_atom)
	if(!changed_turf)
		return FALSE

	/*
	 * A compartment can span thousands of turfs. Invalidating only the
	 * changed turf and its immediate neighbors leaves stale references to
	 * the old compartment on the rest of its footprint. Structural changes
	 * are infrequent compared with sound playback, so discard the topology
	 * snapshot atomically rather than retaining partially stale regions.
	 *
	 * The rebuild itself is deferred until the next topology read. Map loading
	 * and batch structure edits can touch thousands of atoms in one burst; doing
	 * a full qdel/rebuild for each callback was the round-start lag spike.
	 */
	var/old_generation = m2_topology_generation
	var/entries_before_clear = length(m2_propagation_cache)
	m2_geometry_invalidations++
	if(!m2_topology_dirty)
		m2_route_cache_entries_cleared += entries_before_clear
		clear_m2_route_caches()
		m2_topology_dirty = TRUE
	m2_last_geometry_invalidation = "[changed_atom.type] at ([changed_turf.x],[changed_turf.y],[changed_turf.z]); generation [old_generation]->deferred; propagation entries cleared=[entries_before_clear]."
	return TRUE


/datum/acoustic_system/proc/m2_ensure_topology_current()
	if(!m2_topology_dirty)
		return
	reset_m2_topology()


/**
 * Update a door/window's transmission without rebuilding the physical room
 * compartments. Door opening, closing, viewport changes and window opening
 * change portal transmission/connectivity, but do not change the portal's
 * footprint. Cached route maps that examined this portal are invalidated via
 * the reverse dependency index; unrelated maps remain reusable.
 */
/datum/acoustic_system/proc/m2_invalidate_portal_state(atom/changed_atom)
	if(!changed_atom)
		return FALSE
	var/turf/changed_turf = get_turf(changed_atom)
	if(!changed_turf)
		return FALSE
	m2_ensure_topology_current()

	var/datum/acoustic_portal/P = m2_portal_by_turf[changed_turf]
	if(!P)
		P = m2_get_or_create_portal(changed_turf)
	if(!P)
		// The structure may have been replaced or removed. Fall back to the
		// conservative geometry reset rather than retaining stale topology.
		return m2_invalidate_geometry(changed_atom)

	var/atom/movable/current_structure = m2_get_portal_structure(changed_turf)
	if(!current_structure)
		return m2_invalidate_geometry(changed_atom)
	P.m2_structure = current_structure

	var/list/affected_portal_turfs = P.m2_footprint ? P.m2_footprint.Copy() : list(changed_turf)
	affected_portal_turfs |= changed_turf
	var/list/cache_keys_to_remove = list()
	for(var/turf/portal_turf as anything in affected_portal_turfs)
		m2_boundary_cache -= portal_turf
		var/list/dependent_keys = m2_route_cache_portal_dependencies[portal_turf]
		if(islist(dependent_keys))
			cache_keys_to_remove |= dependent_keys

	// A partial route search has not examined the entire reachable graph, so
	// its portal dependency list cannot prove that an unvisited portal is
	// irrelevant. Invalidate every cached partial map on any portal change.
	// Complete maps retain the cheaper reverse-dependency invalidation above.
	for(var/cache_key in m2_propagation_cache)
		var/list/cache_entry = m2_propagation_cache[cache_key]
		if(cache_entry && cache_entry["search_complete"] != TRUE)
			cache_keys_to_remove |= cache_key

	var/invalidated_cache_count = 0
	for(var/cache_key_to_remove in cache_keys_to_remove)
		if(m2_remove_propagation_cache_entry(cache_key_to_remove))
			invalidated_cache_count++
	m2_route_cache_entries_invalidated += invalidated_cache_count

	// Direct-ray results are short-lived and comparatively cheap to rebuild.
	// Clear them as a group because their entries do not carry portal indexes.
	m2_direct_cache.Cut()
	m2_direct_cache_tick = world.time

	P.m2_open = m2_portal_is_open(current_structure)
	P.m2_transmission = m2_get_portal_transmission(current_structure)
	m2_refresh_portal_endpoints(P)
	m2_portal_state_invalidations++
	m2_last_geometry_invalidation = "Portal state [current_structure.type] at ([changed_turf.x],[changed_turf.y],[changed_turf.z]); dependent propagation entries invalidated=[invalidated_cache_count]; topology generation unchanged=[m2_topology_generation]."
	return TRUE


/datum/acoustic_system/proc/m2_refresh_portal(turf/portal_turf)
	if(!portal_turf)
		return null

	m2_invalidate_geometry(portal_turf)

	var/datum/acoustic_portal/P = m2_get_or_create_portal(portal_turf)
	if(P)
		m2_refresh_portal_endpoints(P)

	return P


/**
 * Validate a step through a known door/window portal using its adjacent
 * compartment set. Oversized or incomplete compartment scans deliberately
 * fall back to the established turf-grid transmission path.
 */
/datum/acoustic_system/proc/m2_can_traverse_portal_edge(turf/from_turf, turf/to_turf)
	if(!from_turf || !to_turf)
		return FALSE

	var/turf/portal_turf
	if(m2_is_portal_turf(from_turf))
		portal_turf = from_turf
	else if(m2_is_portal_turf(to_turf))
		portal_turf = to_turf
	else
		return TRUE

	var/datum/acoustic_portal/P = m2_get_or_create_portal(portal_turf)
	if(!P)
		return TRUE

	if(!P.m2_endpoints_resolved || P.m2_generation != m2_topology_generation)
		m2_refresh_portal_endpoints(P)

	// Missing or incomplete topology is not evidence that a portal is blocked.
	if(!P.m2_endpoints_resolved || length(P.m2_graph_edges) < 1)
		return TRUE

	var/turf/adjacent_turf = portal_turf == from_turf ? to_turf : from_turf
	if(m2_is_portal_turf(adjacent_turf))
		return TRUE

	var/datum/acoustic_compartment/C = m2_get_or_create_compartment(adjacent_turf)
	if(!C || !C.m2_complete)
		return TRUE

	// The edge list, not merely portal proximity, is now the authoritative
	// compartment-level connection. A portal touching only one resolved room
	// cannot accidentally join that room to an unrelated region.
	for(var/datum/acoustic_portal_edge/E as anything in P.m2_graph_edges)
		if(E.m2_generation != m2_topology_generation)
			continue
		if(E.m2_a == C || E.m2_b == C)
			return TRUE
	return FALSE


/**
 * Material-sensitive transmission for opaque turf boundaries. These values
 * are deliberately broad acoustic classes, not claims about exact laboratory
 * absorption coefficients. More massive stone/metal barriers reject more
 * energy; timber and fabric structures pass more, especially at low bands.
 */
/datum/acoustic_system/proc/m2_get_structural_transmission(turf/T)
	if(!T)
		return list(1, 1, 1)

	// Purpose-built murder holes and wall windows are apertures, not solid walls.
	if(istype(T, /turf/closed/wall/mineral/stone/window) || istype(T, /turf/closed/wall/mineral/decorstone/window))
		return list(0.76, 0.58, 0.34)
	if(istype(T, /turf/closed/wall/mineral/wood/window))
		return list(0.82, 0.66, 0.44)
	if(istype(T, /turf/closed/wall/mineral/desert_sandstone/window))
		return list(0.72, 0.52, 0.28)

	if(istype(T, /turf/closed/wall/mineral/tent))
		return list(0.72, 0.48, 0.26)
	if(istype(T, /turf/closed/wall/mineral/wood))
		return list(0.42, 0.24, 0.10)
	if(istype(T, /turf/closed/wall/mineral/pipe) || istype(T, /turf/closed/wall/mineral/abyssal))
		return list(0.24, 0.12, 0.04)
	if(istype(T, /turf/closed/wall/mineral/stone) || istype(T, /turf/closed/wall/mineral/decostone) || istype(T, /turf/closed/wall/mineral/stonebrick))
		return list(0.30, 0.14, 0.05)

	// Unknown opaque structures retain a conservative generic boundary.
	return list(0.46, 0.24, 0.08)


/datum/acoustic_system/proc/m2_get_boundary_transmission(turf/T)
	if(!T)
		return list(1, 1, 1)

	var/list/cached = m2_boundary_cache[T]
	if(cached)
		return cached

	var/list/result = list(1, 1, 1)

	var/datum/acoustic_portal/P
	if(m2_is_portal_turf(T))
		P = m2_get_or_create_portal(T)
		if(P)
			if(!P.m2_endpoints_resolved || P.m2_generation != m2_topology_generation)
				m2_refresh_portal_endpoints(P)
			result = P.m2_transmission.Copy()

	else if(T.density || T.opacity)
		result = m2_get_structural_transmission(T)

	else
		/*
		 * Room transmission is applied when a route enters a different room
		 * profile, not once for every turf crossed. Applying it per turf made
		 * large rooms progressively deafening solely because they covered
		 * more map tiles. Window objects remain local edge attenuators.
		 */
		for(var/atom/movable/blocker as anything in T)
			if(!blocker.density)
				continue

			if(istype(blocker, /obj/structure/window))
				var/list/window_gain = m2_get_window_transmission(blocker)
				for(var/band in 1 to 3)
					result[band] *= window_gain[band]

	m2_boundary_cache[T] = result
	return result


/datum/acoustic_system/proc/m2_get_edge_transmission(turf/from_turf, turf/to_turf, ignore_boundaries = FALSE)
	if(!from_turf || !to_turf)
		return list(1, 1, 1)

	var/list/boundary_transmission = ignore_boundaries ? list(1, 1, 1) : m2_get_boundary_transmission(to_turf)
	var/list/result = list(boundary_transmission[1], boundary_transmission[2], boundary_transmission[3])

	// A room profile describes the acoustic medium, not every individual tile.
	// Apply its transmission once when entering a different profile type. If a
	// route later re-enters that profile, that is a new room-entry transition
	// and applies the coefficient again; movement within one profile adds none.
	var/datum/acoustic_room_profile/from_room = get_room_profile(from_turf)
	var/datum/acoustic_room_profile/to_room = get_room_profile(to_turf)
	if(from_room && to_room && from_room.type != to_room.type)
		result[1] *= to_room.low_band_transmission
		result[2] *= to_room.mid_band_transmission
		result[3] *= to_room.high_band_transmission

	return result


/datum/acoustic_system/proc/m2_get_weighted_quality(list/transmission, datum/acoustic_event_profile/profile)
	if(!islist(transmission) || length(transmission) < 3)
		return 0

	var/low_weight = profile ? profile.low_band_weight : 1
	var/mid_weight = profile ? profile.mid_band_weight : 1
	var/high_weight = profile ? profile.high_band_weight : 1

	return (transmission[1] * low_weight) + (transmission[2] * mid_weight) + (transmission[3] * high_weight)


/**
 * Return TRUE only for a physically open vertical shaft between adjacent
 * levels. A transparent turf trait alone is insufficient: other transparent
 * turf types (for example water) do not necessarily represent an open shaft.
 * The upper turf must be openspace, and objects that block either direction
 * of vertical passage prevent the acoustic connection as well.
 */
/datum/acoustic_system/proc/m2_has_vertical_acoustic_connection(turf/upper_turf, turf/lower_turf)
	if(!istype(upper_turf, /turf/open/openspace) || !lower_turf)
		return FALSE
	if(GET_TURF_BELOW(upper_turf) != lower_turf)
		return FALSE

	var/upper_block_flags = BLOCK_Z_OUT_DOWN | BLOCK_Z_IN_UP
	for(var/obj/upper_object in upper_turf)
		if(istype(upper_object, /obj/structure/ladder))
			continue
		if(upper_object.obj_flags & upper_block_flags)
			return FALSE

	var/lower_block_flags = BLOCK_Z_IN_DOWN | BLOCK_Z_OUT_UP
	for(var/obj/lower_object in lower_turf)
		if(lower_object.obj_flags & lower_block_flags)
			return FALSE

	return TRUE


/datum/acoustic_system/proc/m2_direct_transmission(turf/source_turf, turf/listener_turf, datum/acoustic_event_profile/profile, list/distance_out, ignore_walls = FALSE)
	if(!source_turf || !listener_turf)
		return null

	var/is_vertical_route = source_turf.z != listener_turf.z
	if(is_vertical_route)
		// Direct mode supports only the immediately adjacent turf through a
		// verified open shaft. Longer or offset vertical routes require full mode.
		if(abs(source_turf.z - listener_turf.z) != 1 || source_turf.x != listener_turf.x || source_turf.y != listener_turf.y)
			return null
		var/turf/upper_turf = source_turf.z > listener_turf.z ? source_turf : listener_turf
		var/turf/lower_turf = source_turf.z > listener_turf.z ? listener_turf : source_turf
		if(!m2_has_vertical_acoustic_connection(upper_turf, lower_turf))
			return null

	if(m2_direct_cache_tick != world.time)
		m2_direct_cache.Cut()
		m2_direct_cache_tick = world.time

	var/list/source_cache = m2_direct_cache[source_turf]
	if(!source_cache)
		source_cache = list()
		m2_direct_cache[source_turf] = source_cache

	var/cache_key = "[listener_turf]|[ignore_walls]|room_profiles=[m2_room_profile_generation]"
	var/list/cached = source_cache[cache_key]
	if(cached)
		if(distance_out)
			distance_out += cached["distance"]
		return cached["transmission"]

	var/list/transmission = list(1, 1, 1)

	var/datum/acoustic_room_profile/source_profile = get_room_profile(source_turf)
	if(source_profile)
		transmission[1] *= source_profile.low_band_transmission
		transmission[2] *= source_profile.mid_band_transmission
		transmission[3] *= source_profile.high_band_transmission

	if(is_vertical_route)
		var/list/vertical_edge = m2_get_edge_transmission(source_turf, listener_turf, ignore_walls)
		transmission[1] *= vertical_edge[1] * 0.65
		transmission[2] *= vertical_edge[2] * 0.35
		transmission[3] *= vertical_edge[3] * 0.15
		var/vertical_distance = 2.5
		if(distance_out)
			distance_out += vertical_distance
		source_cache[cache_key] = list("transmission" = transmission, "distance" = vertical_distance)
		return transmission

	/*
	 * Integer supercover traversal. Unlike repeatedly choosing get_dir(),
	 * this follows the actual source-to-listener line and visits every grid
	 * cell touched by that line. Exact corner crossings inspect both side
	 * cells, so a ray cannot leak through a diagonal crack between blockers.
	 */
	var/delta_x = listener_turf.x - source_turf.x
	var/delta_y = listener_turf.y - source_turf.y
	var/steps_x = abs(delta_x)
	var/steps_y = abs(delta_y)
	var/step_x = delta_x > 0 ? EAST : WEST
	var/step_y = delta_y > 0 ? NORTH : SOUTH
	var/ix = 0
	var/iy = 0
	var/turf/current = source_turf

	while(ix < steps_x || iy < steps_y)
		// Compare the next vertical and horizontal grid-boundary crossings
		// without floating-point division. Equality means an exact corner hit.
		var/x_crossing = (1 + (2 * ix)) * steps_y
		var/y_crossing = (1 + (2 * iy)) * steps_x
		var/turf/next_turf

		if(x_crossing == y_crossing)
			var/turf/side_x = get_step(current, step_x)
			var/turf/side_y = get_step(current, step_y)
			if(!side_x || !side_y)
				return null

			if(!ignore_walls)
				// A line touching either side cell at a corner is obstructed by
				// a solid wall or portal in that cell. Transparent materials still
				// contribute their boundary transmission below.
				if(m2_is_blocking_diagonal_corner(side_x) || m2_is_blocking_diagonal_corner(side_y))
					return null

				var/list/side_x_transmission = m2_get_boundary_transmission(side_x)
				var/list/side_y_transmission = m2_get_boundary_transmission(side_y)
				for(var/band in 1 to 3)
					transmission[band] *= side_x_transmission[band] * side_y_transmission[band]

			next_turf = get_step(side_x, step_y)
			ix++
			iy++
		else if(x_crossing < y_crossing)
			next_turf = get_step(current, step_x)
			ix++
		else
			next_turf = get_step(current, step_y)
			iy++

		if(!next_turf || next_turf == current)
			return null

		if(!ignore_walls && !m2_can_traverse_portal_edge(current, next_turf))
			return null

		var/list/edge = m2_get_edge_transmission(current, next_turf, ignore_walls)
		for(var/band in 1 to 3)
			transmission[band] *= edge[band]

		current = next_turf

	if(current != listener_turf)
		return null

	// Direct propagation follows a straight Euclidean ray, unlike the
	// Chebyshev tile distance used for broad-phase mob discovery.
	var/route_distance = sqrt((delta_x * delta_x) + (delta_y * delta_y))

	if(distance_out)
		distance_out += route_distance

	source_cache[cache_key] = list(
		"transmission" = transmission,
		"distance" = route_distance
	)

	return transmission


/**
 * Binary min-heap helpers for bounded acoustic route search.
 * Entries are associative lists with distance, quality, and turf fields.
 * Lower distance wins; quality breaks equal-distance ties.
 */
/datum/acoustic_system/proc/m2_route_entry_precedes(list/a, list/b)
	// Under a bounded search, expand the route with the highest predicted
	// received level first. Distance and spectral quality provide stable ties.
	if(a["audibility"] > b["audibility"])
		return TRUE
	if(a["audibility"] < b["audibility"])
		return FALSE
	if(a["distance"] < b["distance"])
		return TRUE
	if(a["distance"] > b["distance"])
		return FALSE
	return a["quality"] > b["quality"]


/// Predict the post-falloff level using the same attenuation equation as playsound_local().
/datum/acoustic_system/proc/m2_get_route_audibility(list/transmission, route_distance, datum/acoustic_event_profile/profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)
	var/received_volume = source_volume * m2_get_event_gain(transmission, profile)
	if(falloff_max_distance && falloff_exponent)
		received_volume -= CALCULATE_SOUND_VOLUME(received_volume, route_distance, falloff_max_distance, falloff_distance, max(falloff_exponent, 1))
	return max(received_volume, 0)


/// TRUE when route A is no longer and transmits at least as much in every band.
/datum/acoustic_system/proc/m2_route_label_dominates(list/a, list/b)
	if(!a || !b || a["distance"] > b["distance"])
		return FALSE

	var/list/a_transmission = a["transmission"]
	var/list/b_transmission = b["transmission"]
	if(!islist(a_transmission) || !islist(b_transmission) || length(a_transmission) < 3 || length(b_transmission) < 3)
		return FALSE

	for(var/band in 1 to 3)
		if(a_transmission[band] < b_transmission[band])
			return FALSE

	return TRUE


/**
 * Insert a nondominated route label for a turf.
 *
 * A single shortest-distance label is insufficient for acoustics: a longer
 * route around a wall can retain substantially more energy than a short route
 * through it. Keep a bounded Pareto frontier over distance and all frequency
 * bands. Labels removed by dominance are marked inactive so stale heap entries
 * can be discarded without an expensive heap deletion.
 */
/datum/acoustic_system/proc/m2_insert_route_label(turf/target_turf, list/new_label, list/labels_by_turf, list/frontier, datum/acoustic_event_profile/profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)
	new_label["audibility"] = m2_get_route_audibility(new_label["transmission"], new_label["distance"], profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)
	var/list/target_labels = labels_by_turf[target_turf]
	if(!target_labels)
		target_labels = list()
		labels_by_turf[target_turf] = target_labels

	for(var/list/existing_label as anything in target_labels)
		if(existing_label["active"] && m2_route_label_dominates(existing_label, new_label))
			return FALSE

	for(var/list/existing_label as anything in target_labels.Copy())
		if(existing_label["active"] && m2_route_label_dominates(new_label, existing_label))
			existing_label["active"] = FALSE
			target_labels -= list(existing_label)

	new_label["active"] = TRUE
	target_labels += list(new_label)

	var/label_limit = max(m2_max_route_labels_per_turf, 1)
	if(length(target_labels) > label_limit)
		var/list/worst_label
		var/worst_audibility = 1000000000
		for(var/list/candidate_label as anything in target_labels)
			var/candidate_audibility = candidate_label["audibility"]
			if(candidate_audibility < worst_audibility)
				worst_audibility = candidate_audibility
				worst_label = candidate_label

		if(worst_label)
			worst_label["active"] = FALSE
			target_labels -= list(worst_label)
			m2_route_labels_truncated = TRUE
			if(!new_label["active"])
				return FALSE

	m2_route_heap_push(frontier, new_label)
	return TRUE


/datum/acoustic_system/proc/m2_route_heap_push(list/heap, list/entry)
	heap += list(entry)
	var/index = length(heap)
	while(index > 1)
		var/parent_index = (index - (index % 2)) / 2
		if(m2_route_entry_precedes(heap[parent_index], heap[index]))
			break
		var/list/swap_entry = heap[parent_index]
		heap[parent_index] = heap[index]
		heap[index] = swap_entry
		index = parent_index


/datum/acoustic_system/proc/m2_route_heap_pop(list/heap)
	if(!length(heap))
		return null

	var/list/result = heap[1]
	var/list/last_entry = heap[length(heap)]
	heap.len--
	if(!length(heap))
		return result

	heap[1] = last_entry
	var/index = 1
	while(TRUE)
		var/left_index = index * 2
		var/right_index = left_index + 1
		var/best_index = index

		if(left_index <= length(heap) && m2_route_entry_precedes(heap[left_index], heap[best_index]))
			best_index = left_index
		if(right_index <= length(heap) && m2_route_entry_precedes(heap[right_index], heap[best_index]))
			best_index = right_index
		if(best_index == index)
			break

		var/list/swap_entry = heap[index]
		heap[index] = heap[best_index]
		heap[best_index] = swap_entry
		index = best_index

	return result


/**
 * Expand a route through the native compartment graph from one room-side
 * endpoint. Local movement remains turf-based inside a compartment; crossing
 * a door/window portal is performed only through an explicit graph edge.
 *
 * A portal crossing costs two cardinal steps (room -> portal -> room). Its
 * transmission is applied once, and destination-room transition attenuation
 * is applied at the receiving endpoint.
 */
/datum/acoustic_system/proc/m2_relax_compartment_portals(list/current_label, datum/acoustic_compartment/current_compartment, max_distance, list/labels_by_turf, list/frontier, datum/acoustic_event_profile/profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)
	if(!current_label || !current_compartment || !current_compartment.m2_complete)
		return

	var/turf/current_turf = current_label["turf"]
	var/list/current_transmission = current_label["transmission"]
	if(!current_turf || !islist(current_transmission))
		return

	var/edges_expanded = 0
	for(var/datum/acoustic_portal_edge/E as anything in current_compartment.m2_graph_edges)
		if(!E || E.m2_generation != m2_topology_generation || !E.m2_portal)
			continue
		var/datum/acoustic_portal/P = E.m2_portal
		if(P.m2_generation != m2_topology_generation || !P.m2_endpoints_resolved)
			continue

		var/list/destination_endpoints
		if(current_compartment == E.m2_a && (current_turf in E.m2_a_endpoints))
			destination_endpoints = E.m2_b_endpoints
		else if(current_compartment == E.m2_b && (current_turf in E.m2_b_endpoints))
			destination_endpoints = E.m2_a_endpoints
		else
			continue

		// Endpoint separation accounts for wide/multi-tile portal footprints;
		// never collapse a long portal to a two-tile shortcut.
		var/next_distance
		for(var/turf/destination_turf as anything in destination_endpoints)
			if(!destination_turf)
				continue

			next_distance = current_label["distance"] + max(get_dist(current_turf, destination_turf), 2)
			if(next_distance > max_distance)
				continue

			var/list/room_edge = m2_get_edge_transmission(current_turf, destination_turf)
			var/list/new_transmission = list(
				current_transmission[1] * E.m2_transmission[1] * room_edge[1],
				current_transmission[2] * E.m2_transmission[2] * room_edge[2],
				current_transmission[3] * E.m2_transmission[3] * room_edge[3]
			)
			var/new_quality = m2_get_weighted_quality(new_transmission, profile)
			var/list/new_label = list(
				"turf" = destination_turf,
				"pan_turf" = destination_turf,
				"last_direction" = null,
				"distance" = next_distance,
				"transmission" = new_transmission,
				"quality" = new_quality
			)
			if(m2_insert_route_label(destination_turf, new_label, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent))
				edges_expanded++

	return edges_expanded


/**
 * Bounded full-propagation search.
 *
 * Returns a map:
 *   turf -> list(low transmission, mid transmission, high transmission)
 *
 * Distances are returned separately:
 *   turf -> route distance
 *
 * A vertical edge is permitted only through a verified open-space shaft or
 * an explicitly paired ladder. This does not use global multiz connectivity.
 */
/datum/acoustic_system/proc/m2_get_transmission_map(turf/source_turf, max_distance, datum/acoustic_event_profile/profile, list/distance_map_out, source_volume, falloff_max_distance, falloff_distance, falloff_exponent, ignore_walls = FALSE)
	if(!source_turf)
		return null

	if(distance_map_out)
		distance_map_out.Cut()

	var/list/transmission_by_turf = list()
	var/list/pan_turf_by_turf = list()
	var/list/labels_by_turf = list()
	var/list/frontier = list()
	var/list/portal_dependencies = list()
	var/datum/acoustic_room_profile/source_profile = get_room_profile(source_turf)

	var/list/initial_transmission = list(1, 1, 1)
	if(source_profile)
		initial_transmission[1] *= source_profile.low_band_transmission
		initial_transmission[2] *= source_profile.mid_band_transmission
		initial_transmission[3] *= source_profile.high_band_transmission

	var/list/initial_label = list(
		"turf" = source_turf,
		"pan_turf" = source_turf,
		"last_direction" = null,
		"distance" = 0,
		"transmission" = initial_transmission,
		"quality" = m2_get_weighted_quality(initial_transmission, profile)
	)
	m2_route_labels_truncated = FALSE
	m2_insert_route_label(source_turf, initial_label, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)

	var/expanded = 0
	var/graph_edges_expanded = 0
	var/ladder_edges_expanded = 0
	var/list/directions = list(NORTH, NORTHEAST, EAST, SOUTHEAST, SOUTH, SOUTHWEST, WEST, NORTHWEST)

	while(length(frontier) && expanded < m2_max_route_expansions)
		var/list/current_label = m2_route_heap_pop(frontier)
		if(!current_label || !current_label["active"])
			continue

		var/turf/current = current_label["turf"]
		var/current_distance = current_label["distance"]
		var/list/current_transmission = current_label["transmission"]
		if(!current || !islist(current_transmission))
			continue

		// Do not flood-fill a compartment for every expanded turf. Most route
		// nodes are ordinary floor with no adjacent portal, especially outdoors.
		// Resolve the room lazily only when a cardinal neighbor is a door/window.
		var/datum/acoustic_compartment/current_compartment
		expanded++
		if(current_distance >= max_distance)
			continue

		for(var/direction in directions)
			var/turf/next_turf = get_step(current, direction)
			if(!next_turf)
				continue

			// A portal can affect both a successful crossing and the absence of
			// a route. Record every portal examined by this search, not only the
			// portal selected by the final best route.
			var/is_diagonal = direction == NORTHEAST || direction == SOUTHEAST || direction == SOUTHWEST || direction == NORTHWEST
			var/is_portal_step = !ignore_walls && !is_diagonal && m2_is_portal_turf(next_turf)
			if(is_portal_step)
				portal_dependencies |= next_turf
			if(is_portal_step && !current_compartment)
				current_compartment = m2_get_or_create_compartment(current)

			// A resolved portal is crossed through its compartment graph edge,
			// never by entering the portal turf as an ordinary route node.
			if(is_portal_step && current_compartment && current_compartment.m2_complete)
				var/datum/acoustic_portal/adjacent_portal = m2_get_or_create_portal(next_turf)
				if(adjacent_portal && (!adjacent_portal.m2_endpoints_resolved || adjacent_portal.m2_generation != m2_topology_generation))
					m2_refresh_portal_endpoints(adjacent_portal)
				if(adjacent_portal && adjacent_portal.m2_endpoints_resolved && length(adjacent_portal.m2_graph_edges))
					// Portal turfs are valid listener anchors. Record a terminal label with
					// the portal loss once, but do not enqueue it: compartment edges
					// below perform room-to-room traversal without double attenuation.
					var/portal_distance = current_distance + 1
					if(portal_distance <= max_distance)
						var/list/portal_transmission = adjacent_portal.m2_transmission
						var/list/portal_label = list(
							"turf" = next_turf,
							"pan_turf" = current,
							"last_direction" = null,
							"distance" = portal_distance,
							"transmission" = list(
								current_transmission[1] * portal_transmission[1],
								current_transmission[2] * portal_transmission[2],
								current_transmission[3] * portal_transmission[3]
							),
							"quality" = 0,
							"active" = TRUE
						)
						portal_label["quality"] = m2_get_weighted_quality(portal_label["transmission"], profile)
						portal_label["audibility"] = m2_get_route_audibility(portal_label["transmission"], portal_label["distance"], profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)
						var/list/portal_labels = labels_by_turf[next_turf]
						if(!portal_labels)
							portal_labels = list()
							labels_by_turf[next_turf] = portal_labels
						portal_labels += list(portal_label)
					continue

			if(!ignore_walls && !m2_can_traverse_portal_edge(current, next_turf))
				continue

			if(is_diagonal && !ignore_walls)
				var/cardinal_a = (direction == NORTHEAST || direction == NORTHWEST) ? NORTH : SOUTH
				var/cardinal_b = (direction == NORTHEAST || direction == SOUTHEAST) ? EAST : WEST
				var/turf/corner_turf_a = get_step(current, cardinal_a)
				var/turf/corner_turf_b = get_step(current, cardinal_b)
				// Do not let a diagonal route cut across a solid corner or portal.
				if(m2_is_blocking_diagonal_corner(corner_turf_a) || m2_is_blocking_diagonal_corner(corner_turf_b))
					continue

			var/step_cost = is_diagonal ? 1.414 : 1
			var/next_distance = current_distance + step_cost
			if(next_distance > max_distance)
				continue

			var/list/edge = m2_get_edge_transmission(current, next_turf, ignore_walls)
			var/list/new_transmission = list(
				current_transmission[1] * edge[1],
				current_transmission[2] * edge[2],
				current_transmission[3] * edge[3]
			)

			var/new_quality = m2_get_weighted_quality(new_transmission, profile)
			var/route_direction = direction
			var/turf/route_pan_turf = current_label["pan_turf"] ? current_label["pan_turf"] : source_turf
			var/previous_direction = current_label["last_direction"]
			if(previous_direction && previous_direction != route_direction)
				route_pan_turf = current
			var/list/new_label = list(
				"turf" = next_turf,
				"pan_turf" = route_pan_turf,
				"last_direction" = route_direction,
				"distance" = next_distance,
				"transmission" = new_transmission,
				"quality" = new_quality
			)
			m2_insert_route_label(next_turf, new_label, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)

		// Cross resolved doors/windows through compartment graph edges. If a
		// compartment could not be resolved, the legacy turf route above remains
		// available as the conservative compatibility fallback.
		if(!ignore_walls && current_compartment && current_compartment.m2_complete)
			for(var/datum/acoustic_portal/dependency_portal as anything in current_compartment.m2_portals)
				if(dependency_portal && islist(dependency_portal.m2_footprint))
					portal_dependencies |= dependency_portal.m2_footprint
			graph_edges_expanded += m2_relax_compartment_portals(current_label, current_compartment, max_distance, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)

		// Explicit paired ladders connect their actual linked endpoints.
		var/turf/ladder_up = m2_get_linked_ladder_destination(current, TRUE)
		var/turf/ladder_down = m2_get_linked_ladder_destination(current, FALSE)
		if(ladder_up && m2_relax_ladder_edge(current_label, ladder_up, max_distance, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent))
			ladder_edges_expanded++
		if(ladder_down && m2_relax_ladder_edge(current_label, ladder_down, max_distance, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent))
			ladder_edges_expanded++

		// Explicit local vertical connection. Do not traverse merely because
		// the two Z-levels belong to the same global Z web.
		if(current_distance + 2.5 <= max_distance)
			var/turf/above_turf = GET_TURF_ABOVE(current)
			var/turf/below_turf = GET_TURF_BELOW(current)

			if(above_turf && m2_has_vertical_acoustic_connection(above_turf, current))
				m2_relax_vertical_edge(current_label, above_turf, max_distance, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)

			if(below_turf && m2_has_vertical_acoustic_connection(current, below_turf))
				m2_relax_vertical_edge(current_label, below_turf, max_distance, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)

	// Select the route with the highest predicted received volume after
	// distance falloff; spectral quality is the tie-breaker.
	for(var/turf/reached_turf as anything in labels_by_turf)
		var/list/reached_labels = labels_by_turf[reached_turf]
		var/list/best_label
		var/best_audibility = -1
		for(var/list/candidate_label as anything in reached_labels)
			if(!candidate_label["active"])
				continue
			var/candidate_audibility = candidate_label["audibility"]
			if(candidate_audibility > best_audibility || (candidate_audibility == best_audibility && (!best_label || candidate_label["quality"] > best_label["quality"])))
				best_label = candidate_label
				best_audibility = candidate_audibility

		if(!best_label)
			continue
		transmission_by_turf[reached_turf] = best_label["transmission"]
		pan_turf_by_turf[reached_turf] = best_label["pan_turf"] ? best_label["pan_turf"] : source_turf
		if(distance_map_out)
			distance_map_out[reached_turf] = best_label["distance"]

	var/active_pending = 0
	for(var/list/pending_label as anything in frontier)
		if(pending_label["active"])
			active_pending++

	// Kept as metadata outside the turf transmission entries. The dispatcher
	// uses the final route segment as the apparent direction of arrival.
	transmission_by_turf["_acoustic_pan_turfs"] = pan_turf_by_turf
	transmission_by_turf["_acoustic_complete"] = !active_pending && !m2_route_labels_truncated
	transmission_by_turf["_acoustic_status"] = (expanded >= m2_max_route_expansions && active_pending) ? "BUDGET_EXHAUSTED" : (m2_route_labels_truncated || active_pending) ? "PARTIAL" : "COMPLETE"
	transmission_by_turf["_acoustic_expanded"] = expanded
	transmission_by_turf["_acoustic_pending"] = active_pending
	transmission_by_turf["_acoustic_labels_truncated"] = m2_route_labels_truncated
	transmission_by_turf["_acoustic_graph_edges_expanded"] = graph_edges_expanded
	transmission_by_turf["_acoustic_graph_used"] = graph_edges_expanded > 0
	transmission_by_turf["_acoustic_ladder_edges_expanded"] = ladder_edges_expanded
	transmission_by_turf["_acoustic_portal_dependencies"] = portal_dependencies

	return transmission_by_turf


/datum/acoustic_system/proc/m2_is_blocking_diagonal_corner(turf/T)
	if(!T)
		return TRUE
	return T.density || T.opacity || m2_is_portal_turf(T)


/**
 * Explicit ladder links are valid vertical acoustic connections. Unlike a
 * generic Z-level relation, both endpoints must be paired ladder objects.
 */
/datum/acoustic_system/proc/m2_get_linked_ladder_destination(turf/current, going_up)
	if(!current)
		return null

	for(var/obj/structure/ladder/L in current)
		var/obj/structure/ladder/linked_ladder = going_up ? L.up : L.down
		if(!linked_ladder || QDELETED(linked_ladder))
			continue
		var/turf/destination = get_turf(linked_ladder)
		if(destination && destination.z != current.z)
			return destination

	return null


/datum/acoustic_system/proc/m2_relax_ladder_edge(list/current_label, turf/neighbor, max_distance, list/labels_by_turf, list/frontier, datum/acoustic_event_profile/profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)
	if(!neighbor || !current_label || !current_label["active"])
		return FALSE

	var/next_distance = current_label["distance"] + 2.5
	if(next_distance > max_distance)
		return FALSE

	var/list/current_transmission = current_label["transmission"]
	var/list/new_transmission = list(
		current_transmission[1] * 0.78,
		current_transmission[2] * 0.58,
		current_transmission[3] * 0.34
	)
	var/list/new_label = list(
		"turf" = neighbor,
		"pan_turf" = current_label["turf"],
		"last_direction" = null,
		"distance" = next_distance,
		"transmission" = new_transmission,
		"quality" = m2_get_weighted_quality(new_transmission, profile)
	)
	return m2_insert_route_label(neighbor, new_label, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)


/datum/acoustic_system/proc/m2_relax_vertical_edge(list/current_label, turf/neighbor, max_distance, list/labels_by_turf, list/frontier, datum/acoustic_event_profile/profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)
	if(!neighbor || !current_label || !current_label["active"])
		return

	var/next_distance = current_label["distance"] + 2.5
	if(next_distance > max_distance)
		return

	var/list/current_transmission = current_label["transmission"]
	var/list/new_transmission = current_transmission.Copy()

	// Crossing floors/ceilings loses more high-frequency energy.
	new_transmission[1] *= 0.65
	new_transmission[2] *= 0.35
	new_transmission[3] *= 0.15

	var/new_quality = m2_get_weighted_quality(new_transmission, profile)
	var/list/new_label = list(
		"turf" = neighbor,
		"pan_turf" = current_label["turf"],
		"last_direction" = null,
		"distance" = next_distance,
		"transmission" = new_transmission,
		"quality" = new_quality
	)
	m2_insert_route_label(neighbor, new_label, labels_by_turf, frontier, profile, source_volume, falloff_max_distance, falloff_distance, falloff_exponent)


/datum/acoustic_system/proc/m2_get_event_gain(list/transmission, datum/acoustic_event_profile/profile)
	var/gain = m2_get_weighted_quality(transmission, profile)

	if(profile)
		gain = max(gain, profile.transmission_gain_floor)

	return clamp(gain, 0, 1.5)


/** Remove a propagation map and all reverse portal-dependency references. */
/datum/acoustic_system/proc/m2_remove_propagation_cache_entry(cache_key)
	var/list/cached = m2_propagation_cache[cache_key]
	if(!cached)
		return FALSE
	var/cached_turf_entries = cached["turf_entries"]
	if(!cached_turf_entries)
		cached_turf_entries = 0
	m2_route_cache_turf_entries = max(0, m2_route_cache_turf_entries - cached_turf_entries)
	var/list/dependencies = cached["portal_dependencies"]
	if(islist(dependencies))
		for(var/turf/dependency_turf as anything in dependencies)
			var/list/dependent_keys = m2_route_cache_portal_dependencies[dependency_turf]
			if(!islist(dependent_keys))
				continue
			dependent_keys -= cache_key
			if(!length(dependent_keys))
				m2_route_cache_portal_dependencies -= dependency_turf
	m2_propagation_cache -= cache_key
	return TRUE


/datum/acoustic_system/proc/m2_register_propagation_cache_entry(cache_key, list/cached)
	if(!cached)
		return
	var/list/dependencies = cached["portal_dependencies"]
	if(!islist(dependencies))
		return
	for(var/turf/dependency_turf as anything in dependencies)
		var/list/dependent_keys = m2_route_cache_portal_dependencies[dependency_turf]
		if(!dependent_keys)
			dependent_keys = list()
			m2_route_cache_portal_dependencies[dependency_turf] = dependent_keys
		if(!(cache_key in dependent_keys))
			dependent_keys += cache_key


/** Evict least-recently-used reusable maps until both cache budgets fit. */
/datum/acoustic_system/proc/m2_trim_propagation_cache()
	while(length(m2_propagation_cache) > m2_max_route_cache_entries || m2_route_cache_turf_entries > m2_max_route_cache_turf_entries)
		var/oldest_key
		var/oldest_use = 2147483647
		for(var/candidate_key in m2_propagation_cache)
			var/list/candidate = m2_propagation_cache[candidate_key]
			var/candidate_use = candidate ? candidate["last_used"] : 0
			if(isnull(oldest_key) || candidate_use < oldest_use)
				oldest_key = candidate_key
				oldest_use = candidate_use
		if(isnull(oldest_key))
			break
		m2_remove_propagation_cache_entry(oldest_key)
		m2_route_cache_evictions++


/datum/acoustic_system/proc/m2_get_full_transmission_map(turf/source_turf, max_distance, datum/acoustic_event_profile/profile, list/distance_map_out, source_volume = 50, falloff_max_distance = SOUND_RANGE, falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE, falloff_exponent = SOUND_FALLOFF_EXPONENT, ignore_walls = FALSE)
	if(!source_turf)
		return null
	m2_ensure_topology_current()

	var/low_weight = profile ? profile.low_band_weight : 0.30
	var/mid_weight = profile ? profile.mid_band_weight : 0.45
	var/high_weight = profile ? profile.high_band_weight : 0.25
	var/gain_floor = profile ? profile.transmission_gain_floor : 0
	var/range_multiplier = profile ? profile.range_multiplier : 1
	// Cache by route-affecting acoustic parameters, not datum type or source
	// playback volume. Weapon report and tail profiles intentionally share the
	// same route signature; source volume is a common multiplier in route
	// audibility and does not change the winning route for a fixed radius.
	var/datum/acoustic_room_profile/source_room = get_room_profile(source_turf)
	var/source_room_type = source_room ? source_room.type : /datum/acoustic_room_profile/default
	var/source_low_transmission = source_room ? source_room.low_band_transmission : 1
	var/source_mid_transmission = source_room ? source_room.mid_band_transmission : 1
	var/source_high_transmission = source_room ? source_room.high_band_transmission : 1
	var/cache_key = "[m2_topology_generation]|room_profiles=[m2_room_profile_generation]|ignore_walls=[ignore_walls]|[source_turf.x],[source_turf.y],[source_turf.z]|[source_room_type]|[source_low_transmission]|[source_mid_transmission]|[source_high_transmission]|[low_weight]|[mid_weight]|[high_weight]|[gain_floor]|[range_multiplier]|[max_distance]|[falloff_max_distance]|[falloff_distance]|[falloff_exponent]|[m2_max_route_expansions]|[m2_max_route_labels_per_turf]|[m2_compartment_scan_limit]"

	// Exact associative lookup avoids scanning every retained map. Route maps
	// survive ticks and are invalidated by topology/profile generations or by
	// the portal dependency index when a door/window changes state.
	var/list/cached = m2_propagation_cache[cache_key]
	if(cached && cached["complete"])
		m2_route_cache_hits++
		m2_route_cache_clock++
		cached["last_used"] = m2_route_cache_clock
		var/list/cached_transmission = cached["transmission"]
		// Keep the immutable distance map alongside the transmission map.
		// Internal callers can borrow it instead of copying every route turf
		// on each listener refresh; legacy callers still receive their output copy.
		cached_transmission["_acoustic_distances"] = cached["distances"]
		if(distance_map_out)
			distance_map_out.Cut()
			for(var/turf/T as anything in cached["distances"])
				distance_map_out[T] = cached["distances"][T]
		return cached_transmission

	m2_route_cache_misses++
	var/list/distances = list()
	m2_route_searches++
	var/search_started_at = world.timeofday
	var/list/transmission = m2_get_transmission_map(source_turf, max_distance, profile, distances, source_volume, falloff_max_distance, falloff_distance, falloff_exponent, ignore_walls)
	if(transmission)
		transmission["_acoustic_distances"] = distances
	var/search_elapsed_ds = world.timeofday - search_started_at
	if(search_elapsed_ds < 0)
		search_elapsed_ds += 864000
	m2_route_search_time_ds_total += search_elapsed_ds
	m2_route_search_time_ds_max = max(m2_route_search_time_ds_max, search_elapsed_ds)
	if(!transmission)
		m2_last_route_search_status = "NO_RESULT"
		return null
	m2_last_route_search_status = transmission["_acoustic_status"] || "UNKNOWN"
	m2_last_route_search_source = "[source_turf.x],[source_turf.y],[source_turf.z]"
	m2_last_route_search_radius = max_distance
	m2_last_route_search_expanded = transmission["_acoustic_expanded"] || 0
	m2_last_route_search_pending = transmission["_acoustic_pending"] || 0
	m2_route_expansions_total += (transmission["_acoustic_expanded"] || 0)
	if(transmission["_acoustic_complete"] != TRUE)
		m2_route_searches_truncated++

	// Do not cache a budget-truncated map as a normal reusable map. The
	// dispatcher treats an absent turf as inaudible, so reusing a partial map
	// would turn an expansion-budget decision into a persistent false negative.
	// Full maps remain reusable; a partial result is returned for this dispatch
	// only and will be rebuilt if another event needs it.
	var/is_complete = transmission["_acoustic_complete"] == TRUE
	if(!is_complete)
		if(distance_map_out)
			distance_map_out.Cut()
			for(var/turf/T as anything in distances)
				distance_map_out[T] = distances[T]
		return transmission

	var/list/portal_dependencies = transmission["_acoustic_portal_dependencies"]
	var/turf_entry_count = length(distances)
	m2_route_cache_clock++
	var/list/new_cache_entry = list(
		"transmission" = transmission,
		"distances" = distances,
		"max_distance" = max_distance,
		// Only complete searches reach this cache.
		"complete" = TRUE,
		"search_complete" = TRUE,
		"turf_entries" = turf_entry_count,
		"last_used" = m2_route_cache_clock,
		"portal_dependencies" = islist(portal_dependencies) ? portal_dependencies.Copy() : list()
	)
	m2_propagation_cache[cache_key] = new_cache_entry
	m2_route_cache_turf_entries += turf_entry_count
	m2_route_cache_peak_turf_entries = max(m2_route_cache_peak_turf_entries, m2_route_cache_turf_entries)
	m2_register_propagation_cache_entry(cache_key, new_cache_entry)
	m2_trim_propagation_cache()

	if(distance_map_out)
		distance_map_out.Cut()
		for(var/turf/T as anything in distances)
			distance_map_out[T] = distances[T]

	return transmission
