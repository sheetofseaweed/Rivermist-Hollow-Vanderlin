/datum/runeword/flamebrand
	name = "Flamebrand"
	runes = list("tir", "ral")
	sockets_required = 2
	allowed_items = list(/obj/item/weapon)
	stat_bonuses = list(
		/datum/rune_effect/stat/force = list(5),
		/datum/rune_effect/stat/throw_force = list(3),
		/datum/rune_effect/melee_orbital = list(3)
	)
	combat_effects = list(
		/datum/rune_effect/damage/fire = list(3, 8)
	)
	spell_actions = list(/datum/action/cooldown/spell/projectile/fireball)

/datum/runeword/flamebrand/register_signals()
	. = ..()
	if(!attached_item)
		return
	RegisterSignal(attached_item, COMSIG_ITEM_EQUIPPED, PROC_REF(on_equipped))
	var/mob/living/holder = attached_item.loc
	if(istype(holder))
		on_equipped(attached_item, holder, holder.get_slot_by_item(attached_item))

/datum/runeword/flamebrand/clear_signals()
	if(attached_item)
		UnregisterSignal(attached_item, COMSIG_ITEM_EQUIPPED)
	return ..()

/// Gives the holder a level 1 slot to pay for Fireball when the item grants its button.
/datum/runeword/flamebrand/proc/on_equipped(obj/item/source, mob/user, slot)
	SIGNAL_HANDLER
	if(!isliving(user) || !source.item_action_slot_check(slot, user))
		return
	var/mob/living/holder = user
	holder.grant_borrowed_slot(1)
