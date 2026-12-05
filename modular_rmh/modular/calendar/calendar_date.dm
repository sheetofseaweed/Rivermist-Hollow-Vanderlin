/*
	The calendar has 12 months of 28 days, so every month holds exactly 4 weeks and starts on Moon's dae.
	There are no leap years. Each session advances the date by one week: the day count since the epoch
	is the session number times 7 plus the days passed in this session.
	The year starts in spring.
*/

/// Set by the Set IC Date admin verb; shifts the date by date_override_offset days.
GLOBAL_VAR_INIT(date_override_enabled, FALSE)
/// Days added to the calendar date while date_override_enabled is set.
GLOBAL_VAR_INIT(date_override_offset, 0)

/// The day of this session, starting at 1. Counts every dawn and never wraps.
/proc/get_round_day_number()
	return max(GLOB.payroll_day_number, 1)

/// Returns list(day_of_month, month_number, year) for the given day of this session.
/proc/resolve_ic_date_parts(day_number)
	if(!day_number)
		day_number = get_round_day_number()
	var/round_id = text2num(GLOB.round_id) || 0
	var/days_since_epoch = round_id * CALENDAR_DAYS_IN_WEEK + (day_number - 1)
	if(GLOB.date_override_enabled)
		days_since_epoch += GLOB.date_override_offset
	var/day_of_year = MODULUS(days_since_epoch, CALENDAR_DAYS_IN_YEAR) + 1
	var/month_number = FLOOR((day_of_year - 1) / CALENDAR_DAYS_IN_MONTH, 1) + 1
	var/day_of_month = MODULUS(day_of_year - 1, CALENDAR_DAYS_IN_MONTH) + 1
	return list(day_of_month, month_number, CALENDAR_EPOCH_YEAR)

/// Short date as spoken in the world, e.g. "3 Sune 1492 DR".
/proc/get_ic_date_short_as_string(day_number)
	var/list/parts = resolve_ic_date_parts(day_number)
	return "[parts[1]] [get_month_number_to_text(parts[2])] [parts[3]] [CALENDAR_ERA_SUFFIX]"

/// Long date with month number, season phase and season. For admins and the stat panel.
/proc/get_ic_date_as_string(day_number)
	if(!day_number)
		day_number = get_round_day_number()
	var/list/parts = resolve_ic_date_parts(day_number)
	var/month_number = parts[2]
	var/season
	var/season_phase
	if(day_number == get_round_day_number())
		season = get_current_season()
		season_phase = get_current_season_phase()
	else
		season = get_season_from_month(month_number)
		season_phase = get_season_phase_from_month(month_number)
	return "[parts[1]] [get_month_number_to_text(month_number)] [parts[3]] [CALENDAR_ERA_SUFFIX] (Month [month_number], [season_phase] [season])"

/// Month name for a month number from 1 to 12.
/proc/get_month_number_to_text(month_number)
	switch(month_number)
		if(1)
			return "Aorise"
		if(2)
			return "Sune"
		if(3)
			return "Silvanus"
		if(4)
			return "Lathander"
		if(5)
			return "Tymora"
		if(6)
			return "Moradin"
		if(7)
			return "Heavenfall"
		if(8)
			return "Ilmater"
		if(9)
			return "Jergal"
		if(10)
			return "Mystra"
		if(11)
			return "Umberlee"
		if(12)
			return "Tempus"
	return "Unknown Month ([month_number])"

/// Months 1-3 spring, 4-6 summer, 7-9 autumn, 10-12 winter.
/proc/get_season_from_month(month_number)
	switch(CEILING(month_number, CALENDAR_MONTHS_PER_SEASON) / CALENDAR_MONTHS_PER_SEASON)
		if(1)
			return SEASON_SPRING
		if(2)
			return SEASON_SUMMER
		if(3)
			return SEASON_AUTUMN
		if(4)
			return SEASON_WINTER
	return "Unknown"

/// First, second and third month of a season are its early, mid and late phase.
/proc/get_season_phase_from_month(month_number)
	switch(MODULUS(month_number - 1, CALENDAR_MONTHS_PER_SEASON) + 1)
		if(1)
			return SEASON_PHASE_EARLY
		if(2)
			return SEASON_PHASE_MID
		if(3)
			return SEASON_PHASE_LATE
	return ""

/// The current calendar month, 1 to 12.
/proc/get_current_month()
	var/list/parts = resolve_ic_date_parts(get_round_day_number())
	return parts[2]

/// Weekday of the date, 1 to 7. The first day of every month is weekday 1.
/proc/get_ic_day_of_week(day_number)
	var/list/parts = resolve_ic_date_parts(day_number)
	return MODULUS(parts[1] - 1, CALENDAR_DAYS_IN_WEEK) + 1

/// Weekday name of the date.
/proc/get_ic_day_of_week_name(day_number)
	switch(get_ic_day_of_week(day_number))
		if(1)
			return "Moon's dae"
		if(2)
			return "Tiw's dae"
		if(3)
			return "Wedding's dae"
		if(4)
			return "Thule's dae"
		if(5)
			return "Freyja's dae"
		if(6)
			return "Saturn's dae"
		if(7)
			return "Sun's dae"
	return "Unknown dae"
