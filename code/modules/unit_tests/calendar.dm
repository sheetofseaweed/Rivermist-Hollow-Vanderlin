/// Calendar dates follow from the session number and day, wrap at the year end, and honour the admin offset.
/datum/unit_test/calendar_dates
	var/old_round_id
	var/old_override_enabled
	var/old_override_offset

/datum/unit_test/calendar_dates/New()
	. = ..()
	old_round_id = GLOB.round_id
	old_override_enabled = GLOB.date_override_enabled
	old_override_offset = GLOB.date_override_offset

/datum/unit_test/calendar_dates/Destroy()
	GLOB.round_id = old_round_id
	GLOB.date_override_enabled = old_override_enabled
	GLOB.date_override_offset = old_override_offset
	return ..()

/datum/unit_test/calendar_dates/Run()
	GLOB.date_override_enabled = FALSE
	GLOB.date_override_offset = 0

	GLOB.round_id = "0"
	var/list/parts = resolve_ic_date_parts(1)
	TEST_ASSERT_EQUAL(parts[1], 1, "Session 0 day 1 is not the first day of a month")
	TEST_ASSERT_EQUAL(parts[2], 1, "Session 0 day 1 is not in month 1")

	GLOB.round_id = "4"
	parts = resolve_ic_date_parts(1)
	TEST_ASSERT_EQUAL(parts[1], 1, "Session 4 day 1 is not the first day of a month")
	TEST_ASSERT_EQUAL(parts[2], 2, "Session 4 day 1 is not in month 2")

	GLOB.round_id = "47"
	parts = resolve_ic_date_parts(7)
	TEST_ASSERT_EQUAL(parts[1], 28, "Session 47 day 7 is not the last day of a month")
	TEST_ASSERT_EQUAL(parts[2], 12, "Session 47 day 7 is not in month 12")

	GLOB.round_id = "48"
	parts = resolve_ic_date_parts(1)
	TEST_ASSERT_EQUAL(parts[1], 1, "Session 48 day 1 did not wrap to the first day")
	TEST_ASSERT_EQUAL(parts[2], 1, "Session 48 day 1 did not wrap to month 1")

	GLOB.round_id = "0"
	GLOB.date_override_enabled = TRUE
	GLOB.date_override_offset = 30
	parts = resolve_ic_date_parts(1)
	TEST_ASSERT_EQUAL(parts[1], 3, "An offset of 30 days did not land on day 3")
	TEST_ASSERT_EQUAL(parts[2], 2, "An offset of 30 days did not land in month 2")
	GLOB.date_override_enabled = FALSE
	GLOB.date_override_offset = 0

	TEST_ASSERT_EQUAL(get_season_from_month(1), SEASON_SPRING, "Month 1 is not spring")
	TEST_ASSERT_EQUAL(get_season_from_month(4), SEASON_SUMMER, "Month 4 is not summer")
	TEST_ASSERT_EQUAL(get_season_from_month(7), SEASON_AUTUMN, "Month 7 is not autumn")
	TEST_ASSERT_EQUAL(get_season_from_month(10), SEASON_WINTER, "Month 10 is not winter")

	TEST_ASSERT_EQUAL(get_ic_day_of_week(1), 1, "The first day of a week is not weekday 1")
	TEST_ASSERT_EQUAL(get_ic_day_of_week(7), 7, "The last day of a week is not weekday 7")
