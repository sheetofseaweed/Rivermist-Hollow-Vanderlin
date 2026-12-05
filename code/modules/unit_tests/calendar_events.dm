/// The festival file loads in full, and festivals report their days and reminders correctly.
/datum/unit_test/calendar_events

/datum/unit_test/calendar_events/Run()
	var/list/events = load_calendar_events()
	TEST_ASSERT_EQUAL(length(events), 28, "The festival file did not load 28 valid festivals with unique ids")

	var/list/by_id = list()
	for(var/datum/calendar_event/event as anything in events)
		TEST_ASSERT(event.is_valid(), "Festival [event.id] is not valid")
		TEST_ASSERT(!by_id[event.id], "Festival id [event.id] is used twice")
		by_id[event.id] = event

	// One-day festival on the 15th of month 1.
	var/datum/calendar_event/one_day = by_id["first_furrow"]
	TEST_ASSERT_NOTNULL(one_day, "Festival first_furrow is missing")
	TEST_ASSERT(one_day.covers_day(1, 15), "A one-day festival does not cover its day")
	TEST_ASSERT(!one_day.covers_day(1, 14), "A one-day festival covers the day before it")
	TEST_ASSERT(!one_day.covers_day(1, 16), "A one-day festival covers the day after it")
	TEST_ASSERT(!one_day.covers_day(2, 15), "A festival covers its day in another month")
	TEST_ASSERT_EQUAL(one_day.day_index(1, 15), 1, "A one-day festival is not on its first day")
	TEST_ASSERT_EQUAL(one_day.day_index(1, 16), 0, "A day outside the festival has a day index")
	TEST_ASSERT_EQUAL(one_day.get_reminder_for_day(1, 15), one_day.reminder, "A festival without per-day reminders does not use its reminder")
	TEST_ASSERT_NULL(one_day.get_reminder_for_day(1, 16), "A day outside the festival has a reminder")

	// Two-day festival on the 3rd and 4th of month 2, with one reminder per day.
	var/datum/calendar_event/multi_day = by_id["peace_daes"]
	TEST_ASSERT_NOTNULL(multi_day, "Festival peace_daes is missing")
	TEST_ASSERT_EQUAL(length(multi_day.reminders), 2, "Festival peace_daes does not have two reminders")
	TEST_ASSERT(multi_day.covers_day(2, 3), "A multi-day festival does not cover its first day")
	TEST_ASSERT(multi_day.covers_day(2, 4), "A multi-day festival does not cover its last day")
	TEST_ASSERT(!multi_day.covers_day(2, 2), "A multi-day festival covers the day before it")
	TEST_ASSERT(!multi_day.covers_day(2, 5), "A multi-day festival covers the day after it")
	TEST_ASSERT_EQUAL(multi_day.day_index(2, 3), 1, "The first festival day does not have index 1")
	TEST_ASSERT_EQUAL(multi_day.day_index(2, 4), 2, "The second festival day does not have index 2")
	TEST_ASSERT_EQUAL(multi_day.get_reminder_for_day(2, 3), multi_day.reminders[1], "The first festival day does not use the first reminder")
	TEST_ASSERT_EQUAL(multi_day.get_reminder_for_day(2, 4), multi_day.reminders[2], "The second festival day does not use the second reminder")
	TEST_ASSERT_NOTEQUAL(multi_day.get_reminder_for_day(2, 3), multi_day.get_reminder_for_day(2, 4), "Both festival days have the same reminder")

	// A festival that runs past the end of its month is rejected.
	var/list/overflowing_entry = list(
		"id" = "overflowing",
		"title" = "Overflowing",
		"recur_month" = 1,
		"recur_day" = CALENDAR_DAYS_IN_MONTH,
		"duration_days" = 2,
	)
	var/datum/calendar_event/overflowing = new
	var/overflowing_loaded = overflowing.load_from_list(overflowing_entry)
	TEST_ASSERT(!overflowing_loaded, "A festival that runs past the end of its month is accepted")
