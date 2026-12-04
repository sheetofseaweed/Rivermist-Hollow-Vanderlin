#define SHADOW_IMAGE_POOL_SIZE 140
#define SHADOW_OPACITY         255
GLOBAL_LIST_EMPTY(fov_cutout_objects)
GLOBAL_LIST_EMPTY(fov_cutout_by_id)
GLOBAL_VAR_INIT(fov_box_uid, 0)

/client
	var/list/image/shadow_images_pool = list()
	var/list/image/active_shadows = list()
	var/list/image/active_cutouts = list()
	var/list/image/shadow_backdrop_images = list()
	var/list/atom/movable/screen/plane_master/shadow_target_planes = list()
	var/obj/effect/shadow_anchor/shadow_anchor = null
	var/shadow_backdrop_toggle = FALSE
	var/shadow_prof_last_tri_count = 0

/client/proc/init_shadow_pool()
	if(!shadow_anchor || QDELETED(shadow_anchor))
		shadow_anchor = new /obj/effect/shadow_anchor(null)
	if(!shadow_backdrop_images.len)
		var/image/B1 = image('icons/effects/shadow_geom.dmi', icon_state = "triangle")
		B1.plane = DYNAMIC_WALL_SHADOW_PLANE
		B1.color = "#ffffff"
		B1.alpha = SHADOW_OPACITY
		B1.appearance_flags = NO_CLIENT_COLOR | RESET_COLOR | RESET_TRANSFORM | RESET_ALPHA
		B1.transform = matrix(50, 0, -2, 0, 50, -2)

		var/image/B2 = image('icons/effects/shadow_geom.dmi', icon_state = "triangle")
		B2.plane = DYNAMIC_WALL_SHADOW_PLANE
		B2.color = "#ffffff"
		B2.alpha = SHADOW_OPACITY
		B2.appearance_flags = NO_CLIENT_COLOR | RESET_COLOR | RESET_TRANSFORM | RESET_ALPHA
		B2.transform = matrix(-50, 0, 2, 0, -50, 2)

		shadow_backdrop_images += B1
		shadow_backdrop_images += B2
		images += B1
		images += B2

	if(shadow_images_pool.len || active_shadows.len)
		return

	for(var/i in 1 to SHADOW_IMAGE_POOL_SIZE)
		var/image/I = image('icons/effects/shadow_geom.dmi', icon_state = "triangle")
		I.plane = SHADOW_CUTOUT_PLANE
		I.blend_mode = BLEND_ADD
		I.color = "#ffffff"
		I.alpha = SHADOW_OPACITY
		I.appearance_flags = NO_CLIENT_COLOR | RESET_COLOR | RESET_TRANSFORM | RESET_ALPHA
		shadow_images_pool += I
		images += I

/client/proc/alloc_shadow_image()
	if(shadow_images_pool.len)
		var/image/I = shadow_images_pool[shadow_images_pool.len]
		shadow_images_pool.len--
		return I

	var/image/I = image('icons/effects/shadow_geom.dmi', icon_state = "triangle")
	I.plane = SHADOW_CUTOUT_PLANE
	I.blend_mode = BLEND_ADD
	I.color = "#ffffff"
	I.alpha = SHADOW_OPACITY
	I.appearance_flags = NO_CLIENT_COLOR | RESET_COLOR | RESET_TRANSFORM | RESET_ALPHA
	images += I
	return I

/client/proc/trim_unused_shadows(active_count)
	var/cur_len = active_shadows.len
	if(cur_len <= active_count)
		return
	for(var/i = cur_len; i > active_count; i--)
		var/image/I = active_shadows[i]
		if(I)
			I.loc = null
			shadow_images_pool += I
	active_shadows.len = active_count

/client/proc/clear_unused_cutouts(list/keep_ids)
	if(!active_cutouts.len)
		return
	var/list/to_remove = list()
	for(var/str_id in active_cutouts)
		if(!keep_ids || !keep_ids[str_id])
			var/image/C = active_cutouts[str_id]
			if(C)
				images -= C
			to_remove += str_id
	if(to_remove.len)
		active_cutouts -= to_remove

/client/proc/set_shadow_backdrop_loc(atom/target)
	shadow_backdrop_toggle = !shadow_backdrop_toggle
	var/off_x = shadow_backdrop_toggle ? -2 : -3
	var/is_first = TRUE
	for(var/image/B in shadow_backdrop_images)
		if(B.loc != target)
			B.loc = target
		if(is_first)
			is_first = FALSE
			if(target)
				B.transform = matrix(50, 0, off_x, 0, 50, -2)

/client/proc/refresh_shadow_target_planes()
	if(!shadow_target_planes.len)
		for(var/atom/movable/screen/plane_master/PM in screen)
			if(istype(PM, /atom/movable/screen/plane_master/floor) || istype(PM, /atom/movable/screen/plane_master/game_world))
				shadow_target_planes += PM

	var/target_alpha = shadow_backdrop_toggle ? 255 : 254
	for(var/atom/movable/screen/plane_master/PM in shadow_target_planes)
		PM.alpha = target_alpha

/client/proc/clear_unused_shadows(list/used_keys)
	var/list/keys_to_remove = list()

	for(var/key in active_shadows)
		if(!used_keys || !used_keys[key])
			var/image/I = active_shadows[key]
			if(I)
				I.loc = null
				shadow_images_pool += I
			keys_to_remove += key

	if(keys_to_remove.len)
		active_shadows -= keys_to_remove

/client/proc/clear_all_shadows()
	trim_unused_shadows(0)
	clear_unused_cutouts(null)
	set_shadow_backdrop_loc(null)
	if(shadow_anchor)
		shadow_anchor.loc = null

/client/proc/init_shadow_images()
	init_shadow_pool()

/client/proc/reset_shadow_pool()
	clear_unused_shadows(null)

/client/proc/destroy_shadow_pool()
	for(var/image/I in active_shadows)
		if(I)
			images -= I
	for(var/image/I in shadow_images_pool)
		if(I)
			images -= I
	for(var/str_id in active_cutouts)
		var/image/C = active_cutouts[str_id]
		if(C)
			images -= C
	for(var/image/B in shadow_backdrop_images)
		if(B)
			images -= B
	if(shadow_anchor)
		qdel(shadow_anchor)
		shadow_anchor = null
	active_shadows.Cut()
	shadow_images_pool.Cut()
	active_cutouts.Cut()
	shadow_backdrop_images.Cut()
	shadow_target_planes.Cut()

/mob/living/proc/schedule_shadow_settle(this_id)
	set waitfor = FALSE
	sleep(world.tick_lag * 2)
	if(QDELETED(src) || !client || !GLOB.shadows_enabled || this_id != shadow_glide_id)
		return
	var/turf/T = get_turf(src)
	var/obj/effect/shadow_anchor/anchor = client.shadow_anchor
	if(!T || !anchor)
		return
	if(anchor.loc != T)
		anchor.loc = T
	anchor.setDir(turn(anchor.dir, 90))
	client.set_shadow_backdrop_loc(anchor)
	client.refresh_shadow_target_planes()

/mob/living
	var/shadow_glide_id = 0
	var/shadow_curr_px = null
	var/shadow_curr_py = null
	var/shadow_last_calc_px = null
	var/shadow_last_calc_py = null
	var/shadow_last_calc_z = null
	var/shadow_last_calc_radius = null
	var/turf/last_shadow_turf
	var/is_looking_afar = FALSE
	var/shadow_glide_time = 0
	var/shadow_defer_client_move = FALSE
	var/shadow_gliding = FALSE

/mob/living/proc/update_dynamic_shadows(custom_px = null, custom_py = null, custom_radius = null, custom_glide = 0, force = TRUE)
	if(!client)
		return

	if(!GLOB.shadows_enabled)
		client.clear_all_shadows()
		return

	var/bench = GLOB.shadow_profiling_enabled
	var/t_start = 0
	if(bench)
		t_start = TICK_USAGE_REAL

	client.init_shadow_pool()

	var/turf/my_turf = get_turf(src)
	if(!my_turf)
		return

	var/px
	var/py
	if(custom_px != null && custom_py != null)
		px = custom_px
		py = custom_py
	else if(shadow_gliding && shadow_curr_px != null && shadow_curr_py != null && abs(shadow_curr_px - my_turf.x) <= 1.5 && abs(shadow_curr_py - my_turf.y) <= 1.5)
		px = shadow_curr_px
		py = shadow_curr_py
	else
		var/total_px = (isnum(src.step_x) ? src.step_x : 0) + src.pixel_x
		var/total_py = (isnum(src.step_y) ? src.step_y : 0) + src.pixel_y
		px = my_turf.x + 0.5 + (total_px / 32.0)
		py = my_turf.y + 0.5 + (total_py / 32.0)

	shadow_curr_px = px
	shadow_curr_py = py

	var/my_z = my_turf.z
	var/radius = custom_radius ? custom_radius : (is_looking_afar ? 18 : 8)

	if(!force && GLOB.shadow_matrix_threshold > 0 && shadow_last_calc_z == my_z && shadow_last_calc_radius == radius && shadow_last_calc_px != null)
		var/dx_px = (px - shadow_last_calc_px) * 32.0
		var/dy_px = (py - shadow_last_calc_py) * 32.0
		if((dx_px * dx_px + dy_px * dy_px) < GLOB.shadow_matrix_threshold)
			return

	shadow_last_calc_px = px
	shadow_last_calc_py = py
	shadow_last_calc_z = my_z
	shadow_last_calc_radius = radius

	var/obj/effect/shadow_anchor/anchor = client.shadow_anchor
	if(anchor.loc != my_turf)
		anchor.loc = my_turf

	client.set_shadow_backdrop_loc(anchor)

	var/t_rust = 0
	if(bench) t_rust = TICK_USAGE_REAL

	var/list/quad_data = call_ext(SHADOWCAST_LIB, "byond:calculate_shadows_step")(my_turf.x, my_turf.y, px, py, my_z, radius, 1)

	if(bench)
		var/d = TICK_USAGE_REAL - t_rust
		if(d < 0) d += 100
		GLOB.shadow_prof_rust_quads += d

	var/t_matrices = 0
	if(bench) t_matrices = TICK_USAGE_REAL

	var/tri_idx = 0

	if(quad_data && islist(quad_data))
		var/total_len = quad_data.len
		var/active_len = client.active_shadows.len
		var/max_tiles = radius * 1.48 + 1.0

		for(var/i = 1; i + 8 <= total_len; i += 9)
			if(quad_data[i + 8] == 999999)
				if(bench)
					GLOB.shadow_prof_anomalies++
					if(GLOB.shadow_prof_anomaly_logs.len < 12)
						GLOB.shadow_prof_anomaly_logs += "\[[world.time]] GAP IN FAN at pos=([round(px, 0.01)],[round(py, 0.01)],[my_z])"
					if(world.time >= GLOB.shadow_prof_last_anomaly_alert + 5)
						GLOB.shadow_prof_last_anomaly_alert = world.time
						to_chat(src, "<span class='warning'>\[SHADOW GAP ANOMALY] pos=([round(px, 0.01)],[round(py, 0.01)])</span>")
				continue
			tri_idx++
			var/image/I
			if(tri_idx <= active_len)
				I = client.active_shadows[tri_idx]
			else
				I = client.alloc_shadow_image()
				if(!I)
					tri_idx--
					continue
				client.active_shadows += I
				active_len++

			if(I.loc != anchor)
				I.loc = anchor

			var/ma = quad_data[i + 2]
			var/mb = quad_data[i + 3]
			var/mc = quad_data[i + 4]
			var/md = quad_data[i + 5]
			var/me = quad_data[i + 6]
			var/mf = quad_data[i + 7]

			if(bench)
				var/det = ma * me - mb * md
				var/ax_t = (mc + 16.0) / 32.0 - 0.5 * (ma + mb)
				var/ay_t = (mf + 16.0) / 32.0 - 0.5 * (md + me)
				var/bx_t = ax_t + ma
				var/by_t = ay_t + md
				var/cx_t = ax_t + mb
				var/cy_t = ay_t + me
				var/max_coord = radius + 1.8
				if(det <= 0 || abs(ax_t) > max_coord || abs(ay_t) > max_coord || abs(bx_t) > max_coord || abs(by_t) > max_coord || abs(cx_t) > max_coord || abs(cy_t) > max_coord)
					GLOB.shadow_prof_anomalies++
					if(GLOB.shadow_prof_anomaly_logs.len < 12)
						GLOB.shadow_prof_anomaly_logs += "\[[world.time]] tri#[tri_idx] pos=([round(px, 0.01)],[round(py, 0.01)],[my_z]) turf=([my_turf.x],[my_turf.y]) det=[round(det, 0.0001)] A=([round(ax_t, 0.1)],[round(ay_t, 0.1)]) B=([round(bx_t, 0.1)],[round(by_t, 0.1)]) C=([round(cx_t, 0.1)],[round(cy_t, 0.1)])"
					if(world.time >= GLOB.shadow_prof_last_anomaly_alert + 5)
						GLOB.shadow_prof_last_anomaly_alert = world.time
						to_chat(src, "<span class='warning'>\[SHADOW ANOMALY] tri#[tri_idx] det=[round(det, 0.001)] pos=([round(px, 0.01)],[round(py, 0.01)])</span>")
			I.transform = matrix(ma, mb, mc, md, me, mf)

		if(bench)
			if(client.shadow_prof_last_tri_count > 0 && abs(tri_idx - client.shadow_prof_last_tri_count) > 65)
				GLOB.shadow_prof_anomalies++
				if(GLOB.shadow_prof_anomaly_logs.len < 12)
					GLOB.shadow_prof_anomaly_logs += "\[[world.time]] TRI JUMP: [client.shadow_prof_last_tri_count] -> [tri_idx] at ([round(px, 0.01)],[round(py, 0.01)],[my_z])"
			client.shadow_prof_last_tri_count = tri_idx

	if(bench)
		var/d = TICK_USAGE_REAL - t_matrices
		if(d < 0) d += 100
		GLOB.shadow_prof_dm_matrices += d

	var/t_clean = 0
	if(bench) t_clean = TICK_USAGE_REAL

	client.trim_unused_shadows(tri_idx)

	if(bench)
		var/d = TICK_USAGE_REAL - t_clean
		if(d < 0) d += 100
		GLOB.shadow_prof_dm_cleanup += d

	var/t_cutouts = 0
	if(bench) t_cutouts = TICK_USAGE_REAL

	if(GLOB.fov_cutout_objects.len)
		var/list/visible_ids = call_ext(SHADOWCAST_LIB, "byond:get_visible_boxes")(px, py, my_z, radius)
		var/list/keep_ids = list()

		if(islist(visible_ids))
			for(var/vid in visible_ids)
				var/str_id = num2text(round(vid), 12)
				var/obj/O = GLOB.fov_cutout_by_id[str_id]
				if(!O || QDELETED(O) || O.z != my_z)
					continue
				keep_ids[str_id] = TRUE

				var/image/C = client.active_cutouts[str_id]
				if(!C)
					C = image(O.icon, loc = O, icon_state = O.icon_state, dir = O.dir)
					C.plane = SHADOW_CUTOUT_PLANE
					C.layer = FLOAT_LAYER
					C.color = "#ffffff"
					C.alpha = 255
					C.transform = O.transform
					if(O.overlays.len)
						C.overlays = O.overlays.Copy()
					C.appearance_flags = NO_CLIENT_COLOR | RESET_COLOR
					client.active_cutouts[str_id] = C
					client.images += C
				else if(C.loc != O)
					C.loc = O

		client.clear_unused_cutouts(keep_ids)
	else if(client.active_cutouts.len)
		client.clear_unused_cutouts(null)

	if(bench)
		var/d = TICK_USAGE_REAL - t_cutouts
		if(d < 0) d += 100
		GLOB.shadow_prof_dm_cutouts += d

		var/total_cost = TICK_USAGE_REAL - t_start
		if(total_cost < 0) total_cost += 100
		GLOB.shadow_total_calls++
		GLOB.shadow_total_tick_usage += total_cost
		GLOB.shadow_prof_player_calls[client.ckey]++

		if(total_cost > GLOB.shadow_prof_max_spike)
			GLOB.shadow_prof_max_spike = total_cost
		if(total_cost >= 10)
			GLOB.shadow_prof_spike_count++

/proc/notify_shadows_map_changed(atom/A, custom_range = 18, mob/living/skip_mob = null)
	if(!SSmapping || !SSmapping.initialized)
		return

	for(var/mob/living/L in range(custom_range, A))
		if(!L.client || L == skip_mob)
			continue
		L.update_dynamic_shadows(force = TRUE)

/obj
	var/fov_box_id = 0
	var/fov_glide_id = 0
	var/list/fov_shadow_box = null
	var/fov_shadow_cutout = TRUE
	var/obj/effect/shadow_cutout/cutout_atom = null

/obj/effect/shadow_cutout
	name = "shadow cutout"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	plane = SHADOW_CUTOUT_PLANE
	vis_flags = VIS_INHERIT_DIR | VIS_INHERIT_ID

/obj/proc/add_shadow_cutout()
	if(!fov_box_id)
		return
	GLOB.fov_cutout_objects |= src
	GLOB.fov_cutout_by_id[num2text(round(fov_box_id), 12)] = src

/obj/proc/remove_shadow_cutout()
	GLOB.fov_cutout_objects -= src
	if(fov_box_id)
		GLOB.fov_cutout_by_id -= num2text(round(fov_box_id), 12)


/obj/proc/on_fov_moved(datum/source, atom/OldLoc, Dir, Forced)
	SIGNAL_HANDLER
	if(!fov_shadow_box || !fov_box_id)
		return

	var/turf/old_turf = get_turf(OldLoc)
	var/turf/new_turf = get_turf(src)

	if(!old_turf || !new_turf || (old_turf == new_turf))
		return

	var/total_ticks = 1
	if(glide_size > 0)
		total_ticks = max(1, round(world.icon_size / glide_size))

	if(total_ticks <= 1 || Forced)
		register_fov_boxes(new_turf.x, new_turf.y)
		notify_shadows_map_changed(new_turf, custom_range = 7)
		return

	glide_shadow_by_pixels(old_turf, new_turf, total_ticks)

/obj/proc/glide_shadow_by_pixels(turf/old_turf, turf/new_turf, total_ticks)
	set waitfor = FALSE
	var/this_id = ++fov_glide_id
	var/sleep_delay = world.tick_lag

	for(var/i in 1 to total_ticks)
		if(this_id != fov_glide_id || QDELETED(src))
			return

		var/progress = i / total_ticks
		var/curr_x = old_turf.x + (new_turf.x - old_turf.x) * progress
		var/curr_y = old_turf.y + (new_turf.y - old_turf.y) * progress

		register_fov_boxes(curr_x, curr_y)
		notify_shadows_map_changed(new_turf, custom_range = 7)

		if(i < total_ticks)
			sleep(sleep_delay)

/obj/proc/glide_shadow_box(turf/old_turf, turf/new_turf, total_points)
	set waitfor = FALSE
	var/this_id = ++fov_glide_id
	var/sleep_delay = world.tick_lag

	for(var/i in 1 to total_points)
		if(this_id != fov_glide_id || QDELETED(src))
			return
		var/progress = i / total_points
		var/curr_x = old_turf.x + (new_turf.x - old_turf.x) * progress
		var/curr_y = old_turf.y + (new_turf.y - old_turf.y) * progress

		register_fov_boxes(curr_x, curr_y)
		notify_shadows_map_changed(new_turf)

		if(i < total_points)
			sleep(sleep_delay)

/obj/proc/register_fov_boxes(custom_wx = null, custom_wy = null)
	var/turf/T = get_turf(src)
	if(!T || !fov_shadow_box || !fov_box_id)
		return

	var/wx
	var/wy
	if(custom_wx != null && custom_wy != null)
		wx = custom_wx
		wy = custom_wy
	else
		var/total_px = (isnum(src.step_x) ? src.step_x : 0) + src.pixel_x
		var/total_py = (isnum(src.step_y) ? src.step_y : 0) + src.pixel_y
		wx = T.x + (total_px / 32.0)
		wy = T.y + (total_py / 32.0)

	var/wz = T.z

	if(isnum(fov_shadow_box[1]))
		call_ext(SHADOWCAST_LIB, "byond:set_box_world")(fov_box_id, wz, wx, wy, fov_shadow_box[1], fov_shadow_box[2], fov_shadow_box[3], fov_shadow_box[4])
	else
		var/sub_id = 0
		for(var/list/B in fov_shadow_box)
			call_ext(SHADOWCAST_LIB, "byond:set_box_world")(fov_box_id + (sub_id++ * 100000), wz, wx, wy, B[1], B[2], B[3], B[4])

/obj/proc/update_fov_shadow_pixel_shift()
	if(!fov_shadow_box || !fov_box_id)
		return
	register_fov_boxes()
	notify_shadows_map_changed(src, custom_range = 7)

/obj/proc/unregister_fov_boxes()
	if(!fov_box_id)
		return
	if(isnum(fov_shadow_box[1]))
		call_ext(SHADOWCAST_LIB, "byond:remove_box_by_id")(fov_box_id)
	else
		var/sub_id = 0
		for(var/list/B in fov_shadow_box)
			call_ext(SHADOWCAST_LIB, "byond:remove_box_by_id")(fov_box_id + (sub_id++ * 100000))

	notify_shadows_map_changed(src, custom_range = 7)
