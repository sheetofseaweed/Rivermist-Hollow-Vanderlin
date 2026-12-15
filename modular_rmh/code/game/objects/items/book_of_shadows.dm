/// Pages a Book of Shadows holds for copied spell scrolls.
#define BOOK_OF_SHADOWS_PAGES 2
/// Cantrips the owner chooses once from the book.
#define BOOK_OF_SHADOWS_CANTRIPS 3
/// Reading time for a page whose spell has no charge of its own.
#define BOOK_OF_SHADOWS_READ_TIME (2 SECONDS)

/// A warlock's pact tome: three chosen cantrips and two pages cast once per long rest.
/obj/item/spellbook/shadows
	name = "Book of Shadows"
	desc = "A tome left by a patron as a token of the pact. Its pages are never quite the same twice."
	icon_state = "spellbookskin_0"
	designlist = list("skin")
	sellprice = 20
	/// Cantrip typepaths chosen by the owner, kept on the book.
	var/list/cantrips = list()
	/// Cantrip typepath to a weakref of the action granted from it.
	var/list/cantrip_spells = list()
	/// Pages written from scrolls, each holding one spell.
	var/list/obj/item/spell_scroll/shadow_page/pages = list()

/obj/item/spellbook/shadows/Destroy()
	var/datum/mind/owner = get_bound_mind()
	if(owner)
		UnregisterSignal(owner, list(COMSIG_MIND_SPELL_REST, COMSIG_MIND_TRANSFERRED))
	remove_cantrips()
	var/list/old_pages = pages
	pages = null
	QDEL_LIST(old_pages)
	cantrips = null
	cantrip_spells = null
	return ..()

/// Binds the book to a mind without touching a wizard's grimoire or mastery points.
/obj/item/spellbook/shadows/bind_owner(datum/mind/new_owner)
	if(!new_owner)
		return FALSE
	var/datum/mind/old_owner = get_bound_mind()
	if(old_owner == new_owner)
		return TRUE
	if(old_owner)
		UnregisterSignal(old_owner, list(COMSIG_MIND_SPELL_REST, COMSIG_MIND_TRANSFERRED))
	remove_cantrips()
	bound_mind_ref = WEAKREF(new_owner)
	points_claimed = TRUE
	RegisterSignal(new_owner, COMSIG_MIND_SPELL_REST, PROC_REF(on_owner_rest))
	RegisterSignal(new_owner, COMSIG_MIND_TRANSFERRED, PROC_REF(on_owner_moved))
	grant_cantrips()
	return TRUE

/obj/item/spellbook/shadows/examine(mob/user)
	. = ..()
	if(!user.mind || user.mind != get_bound_mind())
		return
	if(length(cantrips))
		var/list/names = list()
		for(var/datum/action/cooldown/spell/spell_path as anything in cantrips)
			names += initial(spell_path.name)
		. += span_notice("My cantrips: [english_list(names)].")
	var/missing = BOOK_OF_SHADOWS_CANTRIPS - length(cantrips)
	if(missing > 0)
		. += span_notice("[missing] cantrip[missing == 1 ? "" : "s"] still wait for me to choose them.")
	if(!length(pages))
		. += span_notice("Its pages are blank. I could copy a spell scroll into it.")
		return
	for(var/index in 1 to length(pages))
		. += span_notice("Page [index]: [get_page_line(index)].")

/// Using it in hand: choose the cantrips first, then read a page.
/obj/item/spellbook/shadows/attack_self(mob/user, list/modifiers)
	if(!isliving(user) || !user.mind)
		return
	if(!get_bound_mind())
		bind_owner(user.mind)
		to_chat(user, span_notice("The book settles into my mind. It is mine now."))
	if(user.mind != get_bound_mind())
		refuse_stranger(user)
		return
	if(length(cantrips) < BOOK_OF_SHADOWS_CANTRIPS)
		prompt_cantrips(user)
		return
	open_menu(user)

/// A page being read goes quiet when the book leaves the hand.
/obj/item/spellbook/shadows/dropped(mob/user, silent)
	. = ..()
	for(var/obj/item/spell_scroll/shadow_page/page as anything in pages)
		if(page.reading_spell && !page.spent && !page.committed)
			addtimer(CALLBACK(page, TYPE_PROC_REF(/obj/item/spell_scroll, cancel_reading), page.reading_spell, span_notice("The page dims as my book leaves my hand.")), 0)

/// Strangers get one line and, if weaker in the arcyne than the owner, a shock.
/obj/item/spellbook/shadows/proc/refuse_stranger(mob/user)
	to_chat(user, span_warning("The pages are dark to me. This book answers to someone else."))
	compare_magic(user)

/// Whether the book is on holder: in a hand, worn, or inside something they carry.
/obj/item/spellbook/shadows/proc/is_carried_by(mob/holder)
	if(!holder)
		return FALSE
	var/atom/place = loc
	while(place && !isturf(place))
		if(place == holder)
			return TRUE
		place = place.loc
	return FALSE

// Cantrips

/// Every catalogue cantrip of any tradition.
/obj/item/spellbook/shadows/proc/get_cantrip_catalogue()
	var/static/list/catalogue
	if(isnull(catalogue))
		catalogue = list()
		for(var/datum/action/cooldown/spell/spell_path as anything in subtypesof(/datum/action/cooldown/spell))
			if(IS_ABSTRACT(spell_path) || !initial(spell_path.learnable) || !initial(spell_path.required_form))
				continue
			if(initial(spell_path.slot_level) != 0)
				continue
			catalogue += spell_path
	return catalogue

/// Display name to typepath for each catalogue cantrip user lacks and the book does not hold.
/obj/item/spellbook/shadows/proc/get_cantrip_choices(mob/living/user)
	var/list/choices = list()
	for(var/datum/action/cooldown/spell/spell_path as anything in get_cantrip_catalogue())
		if((spell_path in cantrips) || user?.get_spell(spell_path, TRUE))
			continue
		choices["[initial(spell_path.name)] ([initial(spell_path.required_form)])"] = spell_path
	return choices

/// Asks for the missing cantrips one at a time; a cancelled prompt leaves the rest for later.
/obj/item/spellbook/shadows/proc/prompt_cantrips(mob/living/user)
	while(length(cantrips) < BOOK_OF_SHADOWS_CANTRIPS)
		var/list/choices = get_cantrip_choices(user)
		if(!length(choices))
			to_chat(user, span_warning("No cantrip is left that my book could teach me."))
			return
		var/choice = browser_input_list(user, "Choose a cantrip for my book ([length(cantrips) + 1] of [BOOK_OF_SHADOWS_CANTRIPS]).", "THE BOOK OF SHADOWS", sortList(choices))
		if(QDELETED(src) || QDELETED(user))
			return
		if(!choice)
			to_chat(user, span_notice("I close the book. The blank pages will wait."))
			return
		if(user.mind != get_bound_mind() || !is_carried_by(user))
			return
		if(!choose_cantrip(user, choices[choice]))
			return

/// Writes one chosen cantrip into the book and grants it to the owner.
/obj/item/spellbook/shadows/proc/choose_cantrip(mob/living/user, datum/action/cooldown/spell/spell_path)
	if(!user?.mind || user.mind != get_bound_mind())
		return FALSE
	if(length(cantrips) >= BOOK_OF_SHADOWS_CANTRIPS)
		return FALSE
	var/list/choices = get_cantrip_choices(user)
	var/found = FALSE
	for(var/key in choices)
		if(choices[key] == spell_path)
			found = TRUE
			break
	if(!found)
		to_chat(user, span_warning("My book cannot hold that spell."))
		return FALSE
	cantrips += spell_path
	grant_cantrip(spell_path)
	to_chat(user, span_notice("The words of [initial(spell_path.name)] settle into my book."))
	if(length(cantrips) >= BOOK_OF_SHADOWS_CANTRIPS)
		to_chat(user, span_notice("My book holds its three cantrips. I can cast them while I carry it."))
	return TRUE

/obj/item/spellbook/shadows/proc/grant_cantrips()
	for(var/spell_path in cantrips)
		grant_cantrip(spell_path)

/// Grants one chosen cantrip to the owner's current body, or moves the existing action there.
/obj/item/spellbook/shadows/proc/grant_cantrip(datum/action/cooldown/spell/spell_path)
	var/mob/living/body = get_bound_mind()?.current
	var/datum/weakref/spell_ref = cantrip_spells[spell_path]
	var/datum/action/cooldown/spell/spell = spell_ref?.resolve()
	if(!isliving(body))
		if(spell?.owner)
			spell.Remove(spell.owner)
		return
	if(spell)
		spell.Grant(body)
		return
	body.add_spell(spell_path, source = src)
	for(var/datum/action/cooldown/spell/granted in body.actions)
		if(granted.type == spell_path && granted.target == src)
			spell = granted
			break
	if(!spell)
		return
	cantrip_spells[spell_path] = WEAKREF(spell)
	RegisterSignal(spell, COMSIG_SPELL_BEFORE_CAST, PROC_REF(on_cantrip_before_cast))

/// Deletes every cantrip action this book granted.
/obj/item/spellbook/shadows/proc/remove_cantrips()
	for(var/spell_path in cantrip_spells)
		var/datum/weakref/spell_ref = cantrip_spells[spell_path]
		var/datum/action/cooldown/spell/spell = spell_ref?.resolve()
		if(spell)
			UnregisterSignal(spell, COMSIG_SPELL_BEFORE_CAST)
			qdel(spell)
	cantrip_spells.Cut()

/// A cantrip goes off only while its caster carries the book.
/obj/item/spellbook/shadows/proc/on_cantrip_before_cast(datum/action/cooldown/spell/source, atom/cast_on)
	SIGNAL_HANDLER
	if(is_carried_by(source.owner))
		return NONE
	if(source.owner)
		to_chat(source.owner, span_warning("The words are in my book, and my book is not with me."))
	return SPELL_CANCEL_CAST

/// The cantrips follow the owner's mind into a new body.
/obj/item/spellbook/shadows/proc/on_owner_moved(datum/mind/source, mob/old_current)
	SIGNAL_HANDLER
	grant_cantrips()

// Pages

/// Name and state of one page, such as "Fireball, ready".
/obj/item/spellbook/shadows/proc/get_page_line(index)
	var/obj/item/spell_scroll/shadow_page/page = pages[index]
	return "[page.get_spell_name()], [page.faded ? "spent" : "ready"]"

/// Lists the pages and starts the cast of the one chosen.
/obj/item/spellbook/shadows/proc/open_menu(mob/living/user)
	if(!length(pages))
		to_chat(user, span_notice("My book holds no pages yet. A spell scroll could be copied into it."))
		return
	var/list/options = list()
	for(var/index in 1 to length(pages))
		options["Page [index]: [get_page_line(index)]"] = pages[index]
	var/choice = browser_input_list(user, "Which page do I read?", "THE BOOK OF SHADOWS", options)
	if(!choice || QDELETED(src) || QDELETED(user))
		return
	var/obj/item/spell_scroll/shadow_page/page = options[choice]
	if(QDELETED(page))
		return
	cast_page(user, pages.Find(page))

/// Why user cannot read the page at index right now, or null.
/obj/item/spellbook/shadows/proc/get_cast_refusal(mob/living/user, index)
	if(!user?.mind || user.mind != get_bound_mind())
		return "The pages are dark to me. This book answers to someone else."
	if(!user.is_holding(src))
		return "I must hold my book open to read from it."
	if(!isnum(index) || index < 1 || index > length(pages))
		return "That page is blank."
	for(var/obj/item/spell_scroll/shadow_page/other as anything in pages)
		if(other.reading_spell || other.spent)
			return "I am already reading from my book."
	var/obj/item/spell_scroll/shadow_page/page = pages[index]
	if(page.faded)
		return "The words of [page.get_spell_name()] have faded. They return after a long rest."
	return null

/// Casts the page at index for free; a spell without a charge takes a short reading first.
/obj/item/spellbook/shadows/proc/cast_page(mob/living/user, index)
	var/refusal = get_cast_refusal(user, index)
	if(refusal)
		to_chat(user, span_warning(refusal))
		return FALSE
	var/obj/item/spell_scroll/shadow_page/page = pages[index]
	if(!page.has_own_charge())
		to_chat(user, span_notice("I begin reading [page.get_spell_name()] from my book."))
		if(!do_after(user, BOOK_OF_SHADOWS_READ_TIME, src))
			if(!QDELETED(src))
				to_chat(user, span_notice("I stop reading. The page stays ready."))
			return FALSE
		if(QDELETED(src) || QDELETED(user) || QDELETED(page))
			return FALSE
		index = pages.Find(page)
		refusal = get_cast_refusal(user, index)
		if(refusal)
			to_chat(user, span_warning(refusal))
			return FALSE
	return page.start_reading(user)

/// Why user cannot write scroll into a page, or null.
/obj/item/spellbook/shadows/proc/get_page_refusal(obj/item/spell_scroll/scroll, mob/living/user)
	if(QDELETED(scroll) || !scroll.spell_type)
		return "The runes on [scroll] have faded to nothing."
	if(scroll.reading_spell || scroll.spent)
		return "I am already reading [scroll] aloud."
	if(!user?.mind || user.mind != get_bound_mind())
		return "The pages are dark to me. This book answers to someone else."
	var/pact_level = user.mind.spell_slots?.get_pact_level()
	if(!pact_level)
		return "Only a pact lets me write pages in this book, and I have none."
	var/datum/action/cooldown/spell/spell_path = scroll.spell_type
	var/spell_name = initial(spell_path.name)
	if(initial(spell_path.feature_id) || initial(spell_path.spell_type) == SPELL_ESSENCE)
		return "The power in [scroll] cannot be bound to a page."
	var/level = initial(spell_path.slot_level)
	if(!(level >= SPELL_SLOT_MIN))
		return "[spell_name] is too slight a spell to fill a page."
	if(level > pact_level)
		return "[spell_name] lies beyond the reach of my pact."
	return null

/// Copies a scroll into a page; with both pages full the owner picks one to write over.
/obj/item/spellbook/shadows/proc/copy_scroll(obj/item/spell_scroll/scroll, mob/living/user)
	var/refusal = get_page_refusal(scroll, user)
	if(refusal)
		to_chat(user, span_warning(refusal))
		return FALSE
	if(!user.can_read(scroll))
		return FALSE
	var/index = length(pages) + 1
	if(index > BOOK_OF_SHADOWS_PAGES)
		index = ask_page_to_replace(user)
		if(!index || QDELETED(src) || QDELETED(scroll) || QDELETED(user))
			return FALSE
		if(scroll.loc != user || get_dist(user, src) > 1)
			return FALSE
		refusal = get_page_refusal(scroll, user)
		if(refusal)
			to_chat(user, span_warning(refusal))
			return FALSE
	var/datum/action/cooldown/spell/spell_path = scroll.spell_type
	var/spell_name = initial(spell_path.name)
	user.visible_message(span_notice("[user] begins copying [scroll] into [src]."), span_notice("I begin copying [spell_name] into my book."))
	if(!do_after(user, scroll.scribe_time, src))
		if(!QDELETED(scroll))
			to_chat(user, span_warning("I stop copying. [scroll] stays whole."))
		return FALSE
	return write_page(scroll, user, index)

/// Asks which full page to write over; returns its index or null.
/obj/item/spellbook/shadows/proc/ask_page_to_replace(mob/living/user)
	var/list/options = list()
	for(var/index in 1 to length(pages))
		options["Page [index]: [get_page_line(index)]"] = index
	var/choice = browser_input_list(user, "Both pages are written. Which do I write over?", "THE BOOK OF SHADOWS", options)
	return choice ? options[choice] : null

/// Writes scroll into the page at index, replacing what was there, and uses up the scroll.
/obj/item/spellbook/shadows/proc/write_page(obj/item/spell_scroll/scroll, mob/living/user, index)
	if(QDELETED(src) || QDELETED(user))
		return FALSE
	var/refusal = get_page_refusal(scroll, user)
	if(!refusal && (!isnum(index) || index < 1 || index > min(length(pages) + 1, BOOK_OF_SHADOWS_PAGES)))
		refusal = "That page is not in my book."
	var/obj/item/spell_scroll/shadow_page/old_page = (!refusal && index <= length(pages)) ? pages[index] : null
	if(old_page && (old_page.reading_spell || old_page.spent))
		refusal = "The words on that page are still at work."
	if(refusal)
		to_chat(user, span_warning(refusal))
		return FALSE
	var/obj/item/spell_scroll/shadow_page/page = new(src, scroll.spell_type)
	if(old_page)
		pages[index] = page
		qdel(old_page)
	else
		pages += page
	user.visible_message(span_notice("[user] finishes copying [scroll], and it crumbles to ash."), span_notice("I copy [page.get_spell_name()] into my book and [scroll] crumbles to ash."))
	qdel(scroll)
	return TRUE

// Rest and return

/// A long rest refreshes the pages and brings a lost book back to its owner.
/obj/item/spellbook/shadows/proc/on_owner_rest(datum/mind/source, rest_type, share)
	SIGNAL_HANDLER
	if(!(rest_type & REST_LONG))
		return
	var/refreshed = FALSE
	for(var/obj/item/spell_scroll/shadow_page/page as anything in pages)
		if(page.faded)
			page.faded = FALSE
			refreshed = TRUE
	var/mob/living/body = source.current
	if(!isliving(body))
		return
	if(!is_carried_by(body))
		forceMove(get_turf(body))
		body.put_in_hands(src)
		to_chat(body, span_notice("My Book of Shadows finds its way back to me."))
	if(refreshed)
		to_chat(body, span_notice("The pages of my Book of Shadows are fresh again."))

/// A page of a Book of Shadows: a copied scroll that casts once per long rest instead of crumbling.
/obj/item/spell_scroll/shadow_page
	name = "page"
	/// Cast since the last long rest.
	var/faded = FALSE

/obj/item/spell_scroll/shadow_page/Destroy()
	var/obj/item/spellbook/shadows/book = loc
	if(istype(book) && book.pages)
		book.pages -= src
	return ..()

/obj/item/spell_scroll/shadow_page/set_spell(datum/action/cooldown/spell/new_spell_type)
	. = ..()
	if(spell_type)
		name = "page of [initial(spell_type.name)]"

/obj/item/spell_scroll/shadow_page/proc/get_spell_name()
	return spell_type ? initial(spell_type.name) : "a faded spell"

/// Whether the spell charges on its own; others take a short reading from the book.
/obj/item/spell_scroll/shadow_page/proc/has_own_charge()
	return spell_type && initial(spell_type.charge_required) && initial(spell_type.charge_time) > 0

/// The copy charges twice as long; the first arming comes before the copy is stored, so it doubles once.
/obj/item/spell_scroll/shadow_page/arm_free_cast(datum/action/cooldown/spell/spell)
	if(!QDELETED(spell) && spell != reading_spell && spell.charge_required && spell.charge_time > 0)
		spell.charge_time *= 2
	return ..()

/// The page answers its owner's pact, so no aim roll is needed.
/obj/item/spell_scroll/shadow_page/pass_aim_roll(mob/living/user)
	return TRUE

/// The page is read while its book is held.
/obj/item/spell_scroll/shadow_page/is_read_by(mob/living/reader)
	return istype(loc, /obj/item/spellbook/shadows) && reader.is_holding(loc)

/// The released page fades instead of crumbling and stays in the book.
/obj/item/spell_scroll/shadow_page/crumble_away(mob/living/caster)
	faded = TRUE
	if(caster)
		to_chat(caster, span_notice("The words of [get_spell_name()] fade from the page. They will return after a long rest."))

/// Once the released spell stops working, the page is whole again and waits for a long rest.
/obj/item/spell_scroll/shadow_page/finish_release()
	end_reading()
	spent = FALSE

#undef BOOK_OF_SHADOWS_PAGES
#undef BOOK_OF_SHADOWS_CANTRIPS
#undef BOOK_OF_SHADOWS_READ_TIME
