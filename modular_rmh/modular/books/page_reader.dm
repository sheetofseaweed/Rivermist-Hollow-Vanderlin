// RMH: tgui reader for sheets, scrolls, manuscripts and books (RmhBook).
//
// Pages are shown in pages of the same fixed size they were written in, so a
// page that fitted in the writer fits here. Manuscripts and books read alike:
// a title page, then spreads of two pages turned with buttons, and contents
// to jump to a page. A book of one long text is split into pages by the
// client (book_pages.dm).
// With a feather or thorn in hand, a page can be opened in the writer straight
// from the reader, without pulling it out of the manuscript.

/obj/item/manuscript/Destroy()
	rmh_close_page_readers(src)
	return ..()

/obj/item/book/Destroy()
	rmh_close_page_readers(src)
	return ..()

/obj/item/manuscript/update_pages()
	. = ..()
	rmh_update_page_readers(src)

/obj/item/paper/proc/rmh_open_reader(mob/user)
	return rmh_open_page_reader(src, user)

/obj/item/manuscript/proc/rmh_open_reader(mob/user)
	return rmh_open_page_reader(src, user)

/// Open readers: source => list(mob => reader).
GLOBAL_LIST_EMPTY(rmh_page_readers)

/// Opens (or focuses) the reader of a paper or manuscript for the user.
/proc/rmh_open_page_reader(obj/item/source, mob/user)
	if(!user?.client || QDELETED(source))
		return FALSE
	var/list/readers = GLOB.rmh_page_readers[source]
	var/datum/rmh_page_reader/reader = readers?[user]
	if(!reader)
		reader = new(source, user)
	if(reader.ui_status(user, reader.ui_state(user)) < UI_UPDATE)
		qdel(reader)
		return FALSE
	reader.ui_interact(user)
	return TRUE

/proc/rmh_update_page_readers(obj/item/source)
	var/list/readers = GLOB.rmh_page_readers[source]
	for(var/mob/user as anything in readers)
		SStgui.update_uis(readers[user])

/proc/rmh_close_page_readers(obj/item/source)
	var/list/readers = GLOB.rmh_page_readers[source]
	for(var/mob/user as anything in readers?.Copy())
		qdel(readers[user])
	GLOB.rmh_page_readers -= source

/datum/rmh_page_reader
	/// The paper, manuscript or book being read.
	var/obj/item/source
	var/mob/user
	/// When a turned page may rustle again.
	COOLDOWN_DECLARE(turn_sound)

/datum/rmh_page_reader/New(obj/item/source, mob/user)
	. = ..()
	src.source = source
	src.user = user
	var/list/readers = GLOB.rmh_page_readers[source]
	if(!readers)
		readers = list()
		GLOB.rmh_page_readers[source] = readers
	readers[user] = src

/datum/rmh_page_reader/Destroy()
	SStgui.close_uis(src)
	var/list/readers = GLOB.rmh_page_readers[source]
	if(readers)
		readers -= user
		if(!length(readers))
			GLOB.rmh_page_readers -= source
	source = null
	user = null
	return ..()

/// Papers being read, in order; none for a book.
/datum/rmh_page_reader/proc/pages()
	if(istype(source, /obj/item/book))
		return list()
	if(istype(source, /obj/item/manuscript))
		var/obj/item/manuscript/manuscript = source
		return manuscript.pages.Copy()
	return list(source)

/datum/rmh_page_reader/proc/can_read(mob/user)
	if(QDELETED(source))
		return FALSE
	if(isobserver(user))
		return TRUE
	if(!user.can_read(source))
		return FALSE
	if(istype(source, /obj/item/book))
		var/obj/item/book/book = source
		return book.open
	if(istype(source, /obj/item/paper))
		var/obj/item/paper/paper = source
		if(paper.mailer)
			return FALSE
		if(istype(paper, /obj/item/paper/scroll))
			var/obj/item/paper/scroll/scroll = paper
			return scroll.open
	return TRUE

/datum/rmh_page_reader/ui_host(mob/user)
	return source

/datum/rmh_page_reader/ui_state(mob/user)
	return GLOB.default_state

/datum/rmh_page_reader/ui_status(mob/user, datum/ui_state/state)
	if(user != src.user || !can_read(user))
		return UI_CLOSE
	if(isobserver(user))
		return UI_UPDATE
	return ..()

/datum/rmh_page_reader/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "RmhBook", source.name)
		ui.set_autoupdate(FALSE)
		ui.open()

/datum/rmh_page_reader/ui_close(mob/user)
	. = ..()
	if(!QDELETED(src))
		qdel(src)

/datum/rmh_page_reader/ui_data(mob/user)
	if(istype(source, /obj/item/book))
		return book_data(user)
	var/held_tool = FALSE
	if(!isobserver(user))
		var/obj/item/held = user.get_active_held_item()
		held_tool = istype(held, /obj/item/natural/thorn) || istype(held, /obj/item/natural/feather)
	var/list/page_data = list()
	for(var/obj/item/paper/page as anything in pages())
		page_data += list(list(
			"html" = page.info || "",
			"kind" = page.page_kind,
			"writable" = held_tool && page.rmh_can_write(user),
		))
	var/obj/item/manuscript/manuscript = istype(source, /obj/item/manuscript) ? source : null
	return list(
		"language" = get_preferred_ui_language(user),
		"book" = !!manuscript,
		"title" = source.name,
		"author" = manuscript?.ckey ? manuscript.author : null,
		"category" = manuscript?.ckey ? manuscript.category : null,
		"pages" = page_data,
		"legacy_html" = null,
	)

/datum/rmh_page_reader/proc/book_data(mob/user)
	var/obj/item/book/book = source
	var/list/page_data = list()
	var/list/book_pages = book.rmh_reader_pages()
	for(var/html in book_pages)
		page_data += list(list("html" = html, "kind" = "sheet", "writable" = FALSE))
	return list(
		"language" = get_preferred_ui_language(user),
		"book" = TRUE,
		"title" = book.name,
		"author" = book.rmh_reader_author(),
		"category" = book.category,
		"pages" = page_data,
		"legacy_html" = book_pages ? null : (book.rmh_legacy_html() || ""),
	)

/datum/rmh_page_reader/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	switch(action)
		if("write")
			var/list/all_pages = pages()
			var/index = text2num("[params["page"]]")
			if(!isnum(index) || index < 1 || index > length(all_pages))
				return FALSE
			var/obj/item/paper/page = all_pages[index]
			if(!page.rmh_writer_tool(user) || !user.can_perform_action(source, NEED_DEXTERITY|NEED_LITERACY|FORBID_TELEKINESIS_REACH))
				return FALSE
			page.rmh_open_writer(user)
			return FALSE
		if("turn")
			if(COOLDOWN_FINISHED(src, turn_sound) && !isobserver(user))
				COOLDOWN_START(src, turn_sound, 0.5 SECONDS)
				playsound(source, 'sound/items/book_page.ogg', 100, TRUE, -1)
			return FALSE
		if("close")
			ui.close()
			return FALSE
	return FALSE
