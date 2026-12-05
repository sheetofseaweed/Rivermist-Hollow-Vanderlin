/// Opens the calendar window, or refreshes it if this mob already has one open.
/client/proc/open_calendar_ui()
	if(!mob)
		return
	for(var/datum/tgui/open_ui as anything in mob.tgui_open_uis)
		if(istype(open_ui.src_object, /datum/calendar_ui))
			open_ui.src_object.ui_interact(mob, open_ui)
			return
	var/datum/calendar_ui/calendar = new
	calendar.ui_interact(mob)

/// The calendar window of one viewer. Deleted when its window closes.
/datum/calendar_ui
	var/view_month
	var/view_year
	/// How many times the viewer paged past the end or start of the year.
	var/wrap_count = 0

/datum/calendar_ui/New()
	. = ..()
	show_today()

/datum/calendar_ui/proc/show_today()
	var/list/parts = resolve_ic_date_parts(get_round_day_number())
	view_month = parts[2]
	view_year = parts[3]
	wrap_count = 0

/datum/calendar_ui/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(ui || QDELETED(src))
		return
	ui = new(user, src, "Calendar", "Calendar")
	if(!ui.open() && !QDELETED(src))
		qdel(src)

/datum/calendar_ui/ui_state(mob/user)
	return GLOB.always_state

/datum/calendar_ui/ui_static_data(mob/user)
	// Names are placed by weekday so an admin date offset does not shift the header.
	var/list/weekday_names = new /list(CALENDAR_DAYS_IN_WEEK)
	for(var/day in 1 to CALENDAR_DAYS_IN_WEEK)
		weekday_names[get_ic_day_of_week(day)] = get_ic_day_of_week_name(day)

	var/list/months = list()
	for(var/month in 1 to CALENDAR_MONTHS_PER_YEAR)
		months += list(list(
			"number" = month,
			"name" = get_month_number_to_text(month),
			"season" = get_season_from_month(month),
			"phase" = get_season_phase_from_month(month),
		))

	return list(
		"weekday_names" = weekday_names,
		"days_in_month" = CALENDAR_DAYS_IN_MONTH,
		"days_in_week" = CALENDAR_DAYS_IN_WEEK,
		"months" = months,
		"era" = CALENDAR_ERA_SUFFIX,
	)

/datum/calendar_ui/ui_data(mob/user)
	var/list/parts = resolve_ic_date_parts(get_round_day_number())
	var/today_day = parts[1]

	// The window draws every event it gets on the month grid, so only the shown month is sent.
	var/list/events = list()
	for(var/datum/calendar_event/event as anything in get_calendar_events_for_month(view_month))
		events += list(event.to_ui_list())

	return list(
		"today_day" = today_day,
		"today_month" = parts[2],
		"today_year" = parts[3],
		"today_week" = CEILING(today_day / CALENDAR_DAYS_IN_WEEK, 1),
		"view_month" = view_month,
		"view_year" = view_year,
		"events" = events,
		"wrap_count" = wrap_count,
	)

/datum/calendar_ui/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	switch(action)
		if("prev_month")
			if(view_month <= 1)
				view_month = CALENDAR_MONTHS_PER_YEAR
				wrap_count++
			else
				view_month--
			return TRUE
		if("next_month")
			if(view_month >= CALENDAR_MONTHS_PER_YEAR)
				view_month = 1
				wrap_count++
			else
				view_month++
			return TRUE
		if("today")
			show_today()
			return TRUE

/datum/calendar_ui/ui_close(mob/user)
	. = ..()
	qdel(src)
