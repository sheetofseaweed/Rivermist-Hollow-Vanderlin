/atom/movable/proc/process_mana_overload(effect_mult)
	mana_overloaded = TRUE

/// Overload on a mob only empties the hidden pool; it causes no harm and no message.
/mob/process_mana_overload(effect_mult)
	mana_pool.amount = 0

	return ..()

/atom/movable/proc/stop_mana_overload()
	mana_overloaded = FALSE
