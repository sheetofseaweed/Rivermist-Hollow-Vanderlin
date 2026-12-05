// Calendar: 12 months of 28 days, 4 weeks of 7 days each. One session advances the date by one week.
#define CALENDAR_EPOCH_YEAR 1492
#define CALENDAR_ERA_SUFFIX "DR"
#define CALENDAR_MONTHS_PER_YEAR 12
#define CALENDAR_DAYS_IN_MONTH 28
#define CALENDAR_DAYS_IN_WEEK 7
#define CALENDAR_DAYS_IN_YEAR (CALENDAR_MONTHS_PER_YEAR * CALENDAR_DAYS_IN_MONTH)
#define CALENDAR_WEEKS_IN_YEAR (CALENDAR_DAYS_IN_YEAR / CALENDAR_DAYS_IN_WEEK)
#define CALENDAR_MONTHS_PER_SEASON 3

// Calendar season names, as returned by get_season_from_month()/get_current_season().
#define SEASON_SPRING "Spring"
#define SEASON_SUMMER "Summer"
#define SEASON_AUTUMN "Autumn"
#define SEASON_WINTER "Winter"

// Season phase names, as returned by get_season_phase_from_month()/get_current_season_phase().
#define SEASON_PHASE_EARLY "Early"
#define SEASON_PHASE_MID "Mid"
#define SEASON_PHASE_LATE "Late"

// Season modes read from the season_mode config entry. A forced mode uses one of the SEASON_* values.
#define SEASON_MODE_ROLLING "rolling"
#define SEASON_MODE_REAL "real"
