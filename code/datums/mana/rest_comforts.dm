// Comforts of a short rest: a safe roof, a fire, a meal, company, music and a seat decide what it returns.

/// Comforts gathered during one short rest. It listens to the rester and to those close by until deleted.
/datum/rest_comforts
	var/mob/living/rester
	/// What was eaten or drunk during the rest or shortly before it, in words; null while nothing was.
	var/refreshment
	/// The rester has said or emoted something during the rest.
	var/rester_spoke = FALSE
	/// Somebody awake and close by has said or emoted something during the rest.
	var/company_spoke = FALSE
	/// Comforts the rester was already told of; each is told once.
	var/list/told = list()
	/// Living bodies close by whose talk is listened to.
	var/list/neighbours = list()

/datum/rest_comforts/New(mob/living/body)
	. = ..()
	rester = body
	refreshment = rester.mind?.spell_slots?.get_recent_refreshment()
	RegisterSignal(rester, COMSIG_MOB_FOOD_EAT, PROC_REF(on_meal))
	RegisterSignal(rester, COMSIG_CARBON_SWALLOWED, PROC_REF(on_swallow))
	RegisterSignal(rester, list(COMSIG_MOB_SAY, COMSIG_MOB_EMOTE), PROC_REF(on_rester_talk))
	refresh()

/datum/rest_comforts/Destroy(force)
	UnregisterSignal(rester, list(COMSIG_MOB_FOOD_EAT, COMSIG_CARBON_SWALLOWED, COMSIG_MOB_SAY, COMSIG_MOB_EMOTE))
	for(var/mob/living/neighbour as anything in neighbours)
		UnregisterSignal(neighbour, list(COMSIG_MOB_SAY, COMSIG_MOB_EMOTE))
	neighbours = null
	rester = null
	return ..()

/// Looks around again: listens to whoever is close now and tells of comforts not yet told.
/datum/rest_comforts/proc/refresh()
	if(QDELETED(rester))
		return
	var/list/close = list()
	for(var/mob/living/neighbour in hearers(REST_COMPANY_RANGE, rester))
		if(neighbour != rester && !QDELETED(neighbour))
			close += neighbour
	for(var/mob/living/neighbour as anything in neighbours - close)
		UnregisterSignal(neighbour, list(COMSIG_MOB_SAY, COMSIG_MOB_EMOTE))
	for(var/mob/living/neighbour as anything in close - neighbours)
		RegisterSignal(neighbour, list(COMSIG_MOB_SAY, COMSIG_MOB_EMOTE), PROC_REF(on_neighbour_talk))
	neighbours = close
	tell_new_comforts()

/datum/rest_comforts/proc/on_meal(datum/source)
	SIGNAL_HANDLER
	refreshment = "a meal"
	tell_new_comforts()

/datum/rest_comforts/proc/on_swallow(datum/source, list/swallowed, atom/vessel)
	SIGNAL_HANDLER
	if(refreshment)
		return
	refreshment = get_swallowed_refreshment(swallowed, vessel)
	if(refreshment)
		tell_new_comforts()

/datum/rest_comforts/proc/on_rester_talk(datum/source)
	SIGNAL_HANDLER
	rester_spoke = TRUE
	tell_new_comforts()

/datum/rest_comforts/proc/on_neighbour_talk(mob/living/source)
	SIGNAL_HANDLER
	if(!source.mind || source.stat != CONSCIOUS || source.IsSleeping() || get_dist(source, rester) > REST_COMPANY_RANGE)
		return
	company_spoke = TRUE
	tell_new_comforts()

/// Every comfort the rester has now, in the order they are counted.
/datum/rest_comforts/proc/get_comforts()
	return rester.get_rest_comforts(refreshment, rester_spoke && company_spoke)

/datum/rest_comforts/proc/get_tier()
	return get_rest_tier(get_comforts())

/// The rest named with what made it, as "A good rest: the fire and a meal."
/datum/rest_comforts/proc/describe_rest()
	var/list/comforts = get_comforts()
	var/tier = get_rest_tier(comforts)
	if(!tier)
		return "A rough rest: nothing eased me."
	return "A [get_rest_tier_name(tier)] rest: [describe_rest_comforts(comforts, "the fire", refreshment)]."

/datum/rest_comforts/proc/tell_new_comforts()
	for(var/comfort in get_comforts() - told)
		told += comfort
		switch(comfort)
			if(REST_COMFORT_SHELTER)
				to_chat(rester, span_notice("I am at ease under a safe roof."))
			if(REST_COMFORT_WARMTH)
				to_chat(rester, span_notice("The fire's warmth eases me."))
			if(REST_COMFORT_REFRESHMENT)
				to_chat(rester, span_notice("With [refreshment] in me, I rest easier."))
			if(REST_COMFORT_COMPANY)
				to_chat(rester, span_notice("Good company lifts my rest."))
			if(REST_COMFORT_MUSIC)
				to_chat(rester, span_notice("The music soothes me."))
			if(REST_COMFORT_SEAT)
				to_chat(rester, span_notice("A proper seat takes the weight off me."))

/// What was swallowed, in words. Null for water, smoke, a pressed rag, and food, which reports its own bites.
/proc/get_swallowed_refreshment(list/swallowed, atom/vessel)
	if(istype(vessel, /obj/item/reagent_containers/food) || istype(vessel, /obj/item/clothing/face/cigarette) || istype(vessel, /obj/item/reagent_containers/glass/rag))
		return null
	for(var/reagent_path in swallowed)
		if(!ispath(reagent_path, /datum/reagent/water))
			return istype(vessel, /obj/item/reagent_containers/glass/bowl) ? "a meal" : "a drink"
	return null

/// How many comforts this one counts for.
/proc/get_rest_comfort_worth(comfort)
	return comfort == REST_COMFORT_SHELTER ? REST_SHELTER_WORTH : 1

/// Rest tier for a list of comforts; a worth above three counts as three.
/proc/get_rest_tier(list/comforts)
	var/worth = 0
	for(var/comfort in comforts)
		worth += get_rest_comfort_worth(comfort)
	return min(worth, REST_TIER_FINE)

/proc/get_rest_tier_name(tier)
	switch(tier)
		if(REST_TIER_ROUGH)
			return "rough"
		if(REST_TIER_PLAIN)
			return "plain"
		if(REST_TIER_GOOD)
			return "good"
	return "fine"

/// Slot levels a rest of this tier returns.
/proc/get_rest_tier_budget(tier)
	switch(tier)
		if(REST_TIER_ROUGH)
			return SHORT_REST_BUDGET_ROUGH
		if(REST_TIER_GOOD)
			return SHORT_REST_BUDGET_GOOD
		if(REST_TIER_FINE)
			return SHORT_REST_BUDGET_FINE
	return SHORT_REST_BUDGET_PLAIN

/// Time a pact caster waits after a rest of this tier.
/proc/get_rest_tier_pact_wait(tier)
	switch(tier)
		if(REST_TIER_ROUGH)
			return PACT_REST_COOLDOWN_ROUGH
		if(REST_TIER_GOOD)
			return PACT_REST_COOLDOWN_GOOD
		if(REST_TIER_FINE)
			return PACT_REST_COOLDOWN_FINE
	return PACT_REST_COOLDOWN

/// Names the comforts that count, in order, until they make a fine rest.
/proc/describe_rest_comforts(list/comforts, fire_name = "a fire", refreshment = "a meal")
	var/list/names = list()
	var/worth = 0
	for(var/comfort in comforts)
		if(worth >= REST_TIER_FINE)
			break
		worth += get_rest_comfort_worth(comfort)
		switch(comfort)
			if(REST_COMFORT_SHELTER)
				names += "the shelter of a safe roof"
			if(REST_COMFORT_WARMTH)
				names += fire_name
			if(REST_COMFORT_REFRESHMENT)
				names += refreshment
			if(REST_COMFORT_COMPANY)
				names += "good company"
			if(REST_COMFORT_MUSIC)
				names += "music"
			if(REST_COMFORT_SEAT)
				names += "a seat"
	return english_list(names)

/// Comforts around this body, in the order they are counted. A safe roof stands in for the seat under it.
/mob/living/proc/get_rest_comforts(refreshed = FALSE, has_company = FALSE)
	var/list/comforts = list()
	var/sheltered = has_rest_shelter()
	if(sheltered)
		comforts += REST_COMFORT_SHELTER
	if(has_rest_fire())
		comforts += REST_COMFORT_WARMTH
	if(refreshed)
		comforts += REST_COMFORT_REFRESHMENT
	if(has_company)
		comforts += REST_COMFORT_COMPANY
	if(hears_played_music())
		comforts += REST_COMFORT_MUSIC
	if(!sheltered && has_rest_seat())
		comforts += REST_COMFORT_SEAT
	return comforts

/// TRUE inside a building whose area is marked as a safe, comfortable refuge.
/mob/living/proc/has_rest_shelter()
	var/area/place = get_area(src)
	return !!place?.rest_shelter

/// How long a short rest begun here lasts.
/mob/living/proc/get_rest_duration()
	return has_rest_shelter() ? SHORT_REST_DURATION_SHELTER : SHORT_REST_DURATION

/// TRUE on furniture made to sit or lie on, as opposed to a mount or a pillory.
/proc/is_rest_furniture(atom/movable/surface)
	return istype(surface, /obj/structure/chair) || istype(surface, /obj/structure/bed) || istype(surface, /obj/structure/throne)

/// TRUE when the body is seated on furniture or has settled down to lie.
/mob/living/proc/is_settled_for_rest()
	return resting || is_rest_furniture(buckled)

/// TRUE on a chair, bench, stool, bed or bedroll.
/mob/living/proc/has_rest_seat()
	return is_rest_furniture(buckled)

/// Lying down on a bed, bedroll or bench counts as well as being seated on it.
/mob/living/carbon/has_rest_seat()
	if(buckled || !resting)
		return ..()
	var/atom/movable/surface = get_rest_surface()
	return istype(surface, /obj/structure/bed) || istype(surface, /obj/structure/chair/bench)

/// TRUE while a fire, forge, furnace or cauldron burns close; torches, candles and lamps do not count.
/mob/living/proc/has_rest_fire()
	var/static/list/warm_fires = zebra_typecacheof(list(
		/obj/machinery/light/fueled/campfire = TRUE,
		/obj/machinery/light/fueled/hearth = TRUE,
		/obj/machinery/light/fueled/firebowl = TRUE,
		/obj/machinery/light/fueled/oven = TRUE,
		/obj/machinery/light/fueled/forge = TRUE,
		/obj/machinery/light/fueled/smelter = TRUE,
		/obj/machinery/light/fueled/cauldron = TRUE,
		/obj/machinery/light/fueled/wallfire = TRUE,
		/obj/machinery/light/fueled/wallfire/candle = FALSE,
		/obj/machinery/light/fueled/wallfire/floorcandle = FALSE,
	))
	var/turf/spot = get_turf(src)
	if(!spot)
		return FALSE
	for(var/obj/machinery/light/fueled/fire in range(REST_WARMTH_RANGE, spot))
		if(fire.on && is_type_in_typecache(fire, warm_fires))
			return TRUE
	return FALSE

/// TRUE while somebody plays an instrument where the music mood would reach this body.
/mob/living/proc/hears_played_music()
	if(!can_hear())
		return FALSE
	for(var/mob/living/musician in hearers(REST_MUSIC_RANGE, src))
		if(musician.has_status_effect(/datum/status_effect/buff/playing_music))
			return TRUE
	return FALSE

/// Names the comforts here now, the rest they would make and what could still add to it.
/datum/spell_slots/proc/describe_rest_now(mob/living/body)
	var/refreshment = comforts ? comforts.refreshment : get_recent_refreshment()
	var/list/present = comforts ? comforts.get_comforts() : body.get_rest_comforts(refreshment)
	var/tier = get_rest_tier(present)
	var/gain = ""
	// What a waiting long rest returns follows food and bed, so no number is promised for it here.
	if(takes_long_rest_awake(body))
		gain = ""
	else if(archetype == CASTER_PACT)
		gain = ", then [DisplayTimeText(get_rest_tier_pact_wait(tier))] before the next"
	else if(has_any_slots())
		gain = ", [get_rest_tier_budget(tier) + (body.find_song_of_rest_bard() ? SONG_OF_REST_BONUS : 0)] slot levels"
	var/what = length(present) ? capitalize(describe_rest_comforts(present, refreshment = refreshment)) : "Nothing here to ease me"
	. = "[what]: a [get_rest_tier_name(tier)] rest[gain]."
	if(tier >= REST_TIER_FINE)
		return
	var/list/missing = list()
	if(!(REST_COMFORT_REFRESHMENT in present))
		missing += "food or drink"
	if(!(REST_COMFORT_COMPANY in present))
		missing += "company"
	if(length(missing))
		. += " [capitalize(english_list(missing))] would add to it."
	if(!(REST_COMFORT_SHELTER in present))
		. += " Under a safe roof in town I rest better and faster."
