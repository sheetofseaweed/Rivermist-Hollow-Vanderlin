/// Returns SEASON_MODE_ROLLING, SEASON_MODE_REAL, or a SEASON_* value when a season is forced.
/proc/get_season_mode()
	switch(LOWER_TEXT(CONFIG_GET(string/season_mode)))
		if(SEASON_MODE_REAL)
			return SEASON_MODE_REAL
		if("spring")
			return SEASON_SPRING
		if("summer")
			return SEASON_SUMMER
		if("autumn")
			return SEASON_AUTUMN
		if("winter")
			return SEASON_WINTER
	return SEASON_MODE_ROLLING

/// The current real-world month, 1 to 12.
/proc/get_real_month()
	return text2num(time2text(world.timeofday, "MM"))

/// Maps a real-world month to the calendar month of the same season and phase: March is month 1.
/proc/real_month_to_calendar_month(real_month)
	return MODULUS(real_month - 3, CALENDAR_MONTHS_PER_YEAR) + 1

/proc/get_current_season()
	var/mode = get_season_mode()
	switch(mode)
		if(SEASON_MODE_ROLLING)
			return get_season_from_month(get_current_month())
		if(SEASON_MODE_REAL)
			return get_season_from_month(real_month_to_calendar_month(get_real_month()))
	return mode

/proc/get_current_season_phase()
	switch(get_season_mode())
		if(SEASON_MODE_ROLLING)
			return get_season_phase_from_month(get_current_month())
		if(SEASON_MODE_REAL)
			return get_season_phase_from_month(real_month_to_calendar_month(get_real_month()))
	return SEASON_PHASE_MID
