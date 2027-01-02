// Teaching: a wizard who takes apprentices guides an adjacent caster into one of their own spells.

/// How long teacher and student must hold still together.
#define TEACH_SPELL_CHANNEL (20 SECONDS)
/// Form ranks below a spell's requirement a guided student may still learn at.
#define TEACH_SPELL_LEVEL_GRACE 1
/// Arcane experience the student gains from a finished lesson.
#define TEACH_SPELL_EXPERIENCE 30

/datum/action/innate/teach_spell
	name = "Teach Spell"
	desc = "Guide a caster beside me through one of my spells. We must both hold still for the lesson."
	button_icon = 'icons/mob/actions/roguespells.dmi'
	button_icon_state = "knowledge"
	/// Length of the shared channel; tests shorten it.
	var/channel_time = TEACH_SPELL_CHANNEL
	/// Student of the lesson under way, so a teacher runs one lesson at a time.
	var/datum/weakref/student_ref

/datum/action/innate/teach_spell/Activate()
	var/mob/living/teacher = owner
	if(!istype(teacher) || !teacher.mind)
		return
	if(student_ref?.resolve())
		to_chat(teacher, span_warning("I am already in the middle of a lesson."))
		return
	var/list/teachable = get_teachable_spells(teacher)
	if(!length(teachable))
		to_chat(teacher, span_warning("I know no spell I could put into words for another."))
		return
	var/list/students = get_students(teacher)
	if(!length(students))
		to_chat(teacher, span_warning("No caster stands beside me to teach."))
		return
	var/mob/living/student
	if(length(students) == 1)
		student = students[students[1]]
	else
		var/picked = tgui_input_list(teacher, "Whom do I teach?", "Teach Spell", students)
		student = picked ? students[picked] : null
	if(!student)
		return
	var/picked_spell = tgui_input_list(teacher, "Which spell do I teach [student]?", "Teach Spell", teachable)
	if(!picked_spell)
		return
	teach(teacher, student, teachable[picked_spell])

/// Name to mob for every caster adjacent to the teacher.
/datum/action/innate/teach_spell/proc/get_students(mob/living/teacher)
	var/list/students = list()
	for(var/mob/living/candidate in range(1, teacher))
		if(candidate == teacher || !candidate.mind?.spell_mastery || !teacher.Adjacent(candidate))
			continue
		var/key = candidate.name
		if(students[key])
			key = "[key] ([length(students) + 1])"
		students[key] = candidate
	return students

/// Name to typepath for every grimoire-worthy spell the teacher knows.
/datum/action/innate/teach_spell/proc/get_teachable_spells(mob/living/teacher)
	var/list/teachable = list()
	var/datum/spell_mastery/mastery = teacher.mind?.spell_mastery
	if(!mastery)
		return teachable
	for(var/datum/action/cooldown/spell/spell_path as anything in mastery.unlocked_spells)
		if(!initial(spell_path.learnable) || !initial(spell_path.required_form))
			continue
		teachable[initial(spell_path.name)] = spell_path
	return teachable

/// Runs the lesson: refusal check, shared channel, then the guided learn with rank grace.
/datum/action/innate/teach_spell/proc/teach(mob/living/teacher, mob/living/student, datum/action/cooldown/spell/spell_path)
	var/refusal = get_teach_refusal(teacher, student, spell_path)
	if(refusal)
		to_chat(teacher, span_warning(refusal))
		return FALSE
	var/spell_name = initial(spell_path.name)
	teacher.visible_message(
		span_notice("[teacher] begins guiding [student] through the shapes of [spell_name]."),
		span_notice("I begin guiding [student] through [spell_name]. We must both hold still."),
	)
	to_chat(student, span_notice("[teacher] is teaching me [spell_name]. I must stay close and hold still."))
	if(student.mind.spell_mastery.is_outside_tradition(spell_path))
		to_chat(teacher, span_notice("[spell_name] lies outside [student]'s tradition; it costs [student.p_them()] twice the points."))
		to_chat(student, span_notice("[spell_name] lies outside my tradition; it costs me twice the points."))
	student_ref = WEAKREF(student)
	var/finished = do_after(teacher, channel_time, student, extra_checks = CALLBACK(src, PROC_REF(student_attends), teacher, student))
	student_ref = null
	if(!finished)
		if(!QDELETED(teacher))
			to_chat(teacher, span_warning("The lesson breaks off."))
		if(!QDELETED(student))
			to_chat(student, span_warning("The lesson breaks off."))
		return FALSE
	refusal = get_teach_refusal(teacher, student, spell_path)
	if(refusal)
		to_chat(teacher, span_warning(refusal))
		return FALSE
	var/datum/spell_mastery/student_mastery = student.mind.spell_mastery
	if(!student_mastery.try_learn_spell(spell_path, TEACH_SPELL_LEVEL_GRACE, TRUE))
		to_chat(teacher, span_warning("[student] cannot take hold of [spell_name]."))
		return FALSE
	var/prepared_note = student_mastery.is_prepared(spell_path) ? "It waits ready in my mind." : "I can prepare it from my grimoire."
	teacher.visible_message(
		span_notice("[student] traces [spell_name] back to [teacher] without a flaw."),
		span_notice("[student] holds [spell_name] now. My lesson is done."),
	)
	to_chat(student, span_notice("Under [teacher]'s guidance [spell_name] settles into my mind. [prepared_note]"))
	student.adjust_experience(/datum/attribute/skill/magic/arcane, TEACH_SPELL_EXPERIENCE)
	return TRUE

/// The channel holds while the student stays conscious and beside the teacher.
/datum/action/innate/teach_spell/proc/student_attends(mob/living/teacher, mob/living/student)
	return !QDELETED(student) && student.stat == CONSCIOUS && teacher.Adjacent(student)

/// Why the lesson cannot happen now, or null when the student may learn the spell.
/datum/action/innate/teach_spell/proc/get_teach_refusal(mob/living/teacher, mob/living/student, datum/action/cooldown/spell/spell_path)
	var/datum/spell_mastery/mastery = teacher.mind?.spell_mastery
	var/spell_name = initial(spell_path.name)
	if(!mastery || !(spell_path in mastery.unlocked_spells))
		return "I do not know [spell_name] well enough to teach it."
	var/form = initial(spell_path.required_form)
	if(!initial(spell_path.learnable) || !form)
		return "[spell_name] is not a spell that can be taught."
	if(!istype(student) || student == teacher)
		return "I need a student other than myself."
	var/datum/spell_mastery/student_mastery = student.mind?.spell_mastery
	if(!student_mastery)
		return "[student] has no grasp of the arcane to build on."
	if(student.stat != CONSCIOUS)
		return "[student] is in no state to learn."
	if(!teacher.Adjacent(student))
		return "[student] must stand beside me."
	if(student_mastery.knows_spell(spell_path))
		return "[student] already knows [spell_name]."
	if(student_mastery.god_forbids(spell_path))
		return "I cannot teach [student] [spell_name]; [student.p_their()] god will not have it."
	if(!student_mastery.form_allowed(form))
		return "[student]'s craft does not reach [form]; [spell_name] is beyond [student.p_them()]."
	// A lesson places none of the student's unspent points, so only free points count.
	var/list/plan = student_mastery.get_learn_plan(spell_path, TEACH_SPELL_LEVEL_GRACE, TRUE, FALSE)
	if(!length(plan?["blockers"]))
		return null
	var/list/slot_blocker = find_learn_blocker(plan, "slot")
	if(slot_blocker)
		return "[student] holds no spell slot of the [thtotext(slot_blocker["missing"])] level to cast [spell_name] from."
	var/needed_level = plan["rank"]
	if(find_learn_blocker(plan, "rank"))
		return "[student] needs [needed_level] point[needed_level == 1 ? "" : "s"] of [form] mastery before I can guide [student.p_them()] into [spell_name]."
	var/outside_note = student_mastery.is_outside_tradition(spell_path) ? ", as it lies outside [student.p_their()] tradition" : ""
	var/form_cost = plan["form_cost"]
	if(find_learn_blocker(plan, "form_points"))
		if(form_cost > 1)
			return "[student] needs [form_cost] free points of [form] mastery to spend on [spell_name][outside_note]."
		return "[student] has no free point of [form] mastery to spend on [spell_name]."
	var/technique = initial(spell_path.required_technique)
	var/technique_cost = plan["technique_cost"]
	if(find_learn_blocker(plan, "technique_points"))
		if(technique_cost > 1)
			return "[student] needs [technique_cost] free points of [technique] mastery to spend on [spell_name][outside_note]."
		return "[student] has no free point of [technique] mastery to spend on [spell_name]."
	return "[student] has not learned the spells [spell_name] builds on."

#undef TEACH_SPELL_CHANNEL
#undef TEACH_SPELL_LEVEL_GRACE
#undef TEACH_SPELL_EXPERIENCE

// Paid lessons: a Master of any casting craft sells technique to an adjacent caster who shares a tradition.

/datum/spell_mastery
	/// Paid lessons taken so far.
	var/lessons_taken = 0

/// Amna the next paid lesson costs this caster.
/datum/spell_mastery/proc/get_lesson_price()
	return lessons_taken ? TUITION_PRICE_REPEAT : TUITION_PRICE_FIRST

/datum/spell_slots
	/// Lesson action of a Master; it follows the mind between bodies.
	var/datum/action/innate/give_lesson/tuition

/// Whether this caster's own skill is high enough to sell lessons.
/datum/spell_slots/proc/can_give_lessons()
	return has_slot_ladder() && get_skill_rank() >= TUITION_TUTOR_RANK

/// Holds the lesson action on the current body while the caster is a Master, and takes it away otherwise.
/datum/spell_slots/proc/update_tuition()
	var/mob/living/body = get_body()
	if(!istype(body) || QDELETED(body) || !can_give_lessons())
		if(tuition?.owner)
			tuition.Remove(tuition.owner)
		return
	if(QDELETED(tuition))
		tuition = new
	tuition.Grant(body)

/datum/action/innate/give_lesson
	name = "Give Lesson"
	desc = "Sell a lesson in technique to a caster of my tradition beside me."
	button_icon = 'icons/mob/actions/roguespells.dmi'
	button_icon_state = "encode_thought"
	/// Length of the lesson; tests shorten it.
	var/lesson_time = TUITION_LESSON_TIME
	/// Student of the offer or lesson under way, so a tutor runs one lesson at a time.
	var/datum/weakref/student_ref

/datum/action/innate/give_lesson/New(Target)
	desc += " A student's first lesson costs [TUITION_PRICE_FIRST] amna, the next [TUITION_PRICE_REPEAT]."
	return ..()

/datum/action/innate/give_lesson/Activate()
	var/mob/living/tutor = owner
	if(!istype(tutor) || !tutor.mind)
		return
	if(is_busy(tutor))
		return
	var/list/students = get_students(tutor)
	if(!length(students))
		to_chat(tutor, span_warning("No one stands beside me to teach."))
		return
	var/mob/living/student
	if(length(students) == 1)
		student = students[students[1]]
	else
		var/picked = tgui_input_list(tutor, "Whom do I offer a lesson?", "Give Lesson", students)
		student = picked ? students[picked] : null
	if(!student)
		return
	offer_lesson(tutor, student)

/// Tells the tutor and returns TRUE while an offer or a lesson is under way.
/datum/action/innate/give_lesson/proc/is_busy(mob/living/tutor)
	if(!student_ref?.resolve())
		return FALSE
	to_chat(tutor, span_warning("I am already in the middle of a lesson."))
	return TRUE

/// Name to mob for everyone with a mind beside the tutor; the refusals sort out who can learn.
/datum/action/innate/give_lesson/proc/get_students(mob/living/tutor)
	var/list/students = list()
	for(var/mob/living/candidate in range(1, tutor))
		if(candidate == tutor || !candidate.mind || !tutor.Adjacent(candidate))
			continue
		var/key = candidate.name
		if(students[key])
			key = "[key] ([length(students) + 1])"
		students[key] = candidate
	return students

/// Checks the lesson and puts the price to the student without waiting for the answer.
/datum/action/innate/give_lesson/proc/offer_lesson(mob/living/tutor, mob/living/student)
	if(is_busy(tutor))
		return FALSE
	var/refusal = get_lesson_refusal(tutor, student)
	if(refusal)
		to_chat(tutor, span_warning(refusal))
		return FALSE
	var/price = student.mind.get_spell_mastery().get_lesson_price()
	student_ref = WEAKREF(student)
	to_chat(tutor, span_notice("I offer [student] a lesson for [price] amna."))
	INVOKE_ASYNC(src, PROC_REF(ask_student), tutor, student, price)
	return TRUE

/// Waits for the student's answer, then starts the lesson or lets the offer go.
/datum/action/innate/give_lesson/proc/ask_student(mob/living/tutor, mob/living/student, price)
	var/answer = tgui_alert(student, "[tutor] offers me a lesson worth 1 technique point for [price] amna. We must stay beside each other until it ends.", "Lesson", list("Pay", "Decline"), TUITION_OFFER_TIME)
	if(QDELETED(src))
		return
	if(answer == "Pay")
		give_lesson(tutor, student, price)
		return
	student_ref = null
	if(!QDELETED(tutor))
		to_chat(tutor, span_warning("My offer of a lesson is not taken up."))

/// Runs the agreed lesson: checks, shared channel, the same checks again, then the point and the payment.
/datum/action/innate/give_lesson/proc/give_lesson(mob/living/tutor, mob/living/student, price)
	student_ref = null
	var/refusal = get_lesson_refusal(tutor, student, price)
	if(refusal)
		refuse_agreed_lesson(tutor, student, refusal)
		return FALSE
	student_ref = WEAKREF(student)
	tutor.visible_message(
		span_notice("[tutor] begins to teach [student] the finer points of spellcasting."),
		span_notice("I begin [student]'s lesson. We must stay beside each other."),
		ignored_mobs = list(student),
	)
	to_chat(student, span_notice("[tutor] begins my lesson. We must stay beside each other."))
	var/lesson_flags = IGNORE_USER_LOC_CHANGE | IGNORE_TARGET_LOC_CHANGE | IGNORE_USER_DIR_CHANGE | IGNORE_HELD_ITEM | IGNORE_SLOWDOWNS
	var/finished = do_after(tutor, lesson_time, student, lesson_flags, extra_checks = CALLBACK(src, PROC_REF(student_attends), tutor, student))
	student_ref = null
	if(!finished)
		if(!QDELETED(tutor))
			to_chat(tutor, span_warning("The lesson breaks off. No coin changes hands."))
		if(!QDELETED(student))
			to_chat(student, span_warning("The lesson breaks off. I keep my coin."))
		return FALSE
	refusal = get_lesson_refusal(tutor, student, price)
	if(refusal)
		refuse_agreed_lesson(tutor, student, refusal)
		return FALSE
	var/datum/spell_mastery/student_mastery = student.mind.get_spell_mastery()
	if(!take_exact_amna(student, price))
		refuse_agreed_lesson(tutor, student, "[student] cannot count out the [price] amna I ask.")
		return FALSE
	// The coin goes back if the tutor cannot be paid; the checks above already found room for the point.
	if(!add_mammons_to_atom(tutor, price))
		add_mammons_to_atom(student, price)
		refuse_agreed_lesson(tutor, student, "I have no way to take [student]'s coin.")
		return FALSE
	student_mastery.grant_bonus_technique()
	student_mastery.lessons_taken++
	tutor.visible_message(
		span_notice("[student] finishes a lesson with [tutor] and pays for it in coin."),
		span_notice("[student] has learned what I had to show and pays me [price] amna."),
		ignored_mobs = list(student),
	)
	to_chat(student, span_notice("I pay [tutor] [price] amna. The lesson grants me 1 technique point. Spellcraft can spend it."))
	return TRUE

/// Tells both sides that a lesson the student agreed to will not happen.
/datum/action/innate/give_lesson/proc/refuse_agreed_lesson(mob/living/tutor, mob/living/student, refusal)
	if(!QDELETED(tutor))
		to_chat(tutor, span_warning(refusal))
	if(!QDELETED(student))
		to_chat(student, span_warning("The lesson comes to nothing. I keep my coin."))

/// The lesson holds while the student can act and stays beside the tutor.
/datum/action/innate/give_lesson/proc/student_attends(mob/living/tutor, mob/living/student)
	return !QDELETED(student) && can_attend(student) && tutor.Adjacent(student)

/// Whether a body is awake and able to act.
/datum/action/innate/give_lesson/proc/can_attend(mob/living/body)
	return body.stat == CONSCIOUS && !HAS_TRAIT(body, TRAIT_INCAPACITATED)

/// Why the lesson cannot happen now, or null. agreed_price is what the student said yes to, if asked already.
/datum/action/innate/give_lesson/proc/get_lesson_refusal(mob/living/tutor, mob/living/student, agreed_price)
	if(QDELETED(tutor) || !tutor.mind?.spell_slots?.can_give_lessons())
		return "I have not mastered my craft well enough to sell lessons in it."
	if(!can_attend(tutor))
		return "I am in no state to teach."
	if(!istype(student) || QDELETED(student) || student == tutor)
		return "I need a student other than myself."
	if(!student.mind?.is_slot_caster())
		return "[student] is no caster. I have nothing to build on."
	if(!can_attend(student))
		return "[student] is in no state to learn."
	if(!tutor.Adjacent(student))
		return "[student] must stand beside me."
	var/datum/spell_mastery/tutor_mastery = tutor.mind.get_spell_mastery()
	var/datum/spell_mastery/student_mastery = student.mind.get_spell_mastery()
	if(!length(tutor_mastery.traditions) || !length(student_mastery.traditions) || !length(tutor_mastery.traditions & student_mastery.traditions))
		return "[student]'s tradition is not mine. My lessons would mean nothing to [student.p_them()]."
	if(student_mastery.lessons_taken >= TUITION_LESSON_LIMIT)
		return "[student] has already taken [TUITION_LESSON_LIMIT] lessons. Another would teach [student.p_them()] nothing."
	if(!student_mastery.get_bonus_technique_room())
		return "[student] has learned all the technique that lessons and practice can give."
	var/price = student_mastery.get_lesson_price()
	if(!isnull(agreed_price) && agreed_price != price)
		return "[student] agreed to another price. I must make my offer again."
	if(get_mammons_in_atom(student) < price)
		return "[student] does not carry the [price] amna I ask."
	return null

/// Takes amount in whole coins from all payer carries, breaking one larger coin into change if it must.
/proc/take_exact_amna(mob/living/payer, amount)
	if(get_mammons_in_atom(payer) < amount)
		return FALSE
	var/list/coins = list()
	for(var/obj/item/coin/coin in payer.get_all_contents())
		if(coin.sellprice > 0)
			coins += coin
	sortTim(coins, GLOBAL_PROC_REF(cmp_coin_value_desc))
	var/owed = amount
	var/obj/item/coin/smallest
	for(var/obj/item/coin/coin as anything in coins)
		var/count = min(floor(owed / coin.sellprice), coin.quantity)
		owed -= count * coin.sellprice
		if(count >= coin.quantity)
			qdel(coin)
			continue
		if(count)
			coin.set_quantity(coin.quantity - count)
		smallest = coin
	if(owed <= 0 || !smallest)
		return owed <= 0
	// Every coin left is worth more than what is still owed.
	var/change = smallest.sellprice - owed
	if(smallest.quantity > 1)
		smallest.set_quantity(smallest.quantity - 1)
	else
		qdel(smallest)
	add_mammons_to_atom(payer, change)
	return TRUE
