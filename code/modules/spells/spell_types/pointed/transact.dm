/datum/action/cooldown/spell/transact
	name = "Transact"
	desc = "Burns up the item in your active hand to mend you or another. For 10 seconds a wounded body heals half the item's value each second and regains blood; a beast heals half its value once. The item must be worth at least 10 amnas. Followers of Helm feel nothing."
	button_icon_state = "transact"

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	cast_range = 4
	charge_required = FALSE
	cooldown_time = 20 SECONDS
	spell_cost = 20
	attack_cooldown = 20 SECONDS

	slot_level = 1
	slot_level_max = 1
	slot_only = TRUE
	slot_label = "Transact"

/datum/action/cooldown/spell/transact/is_valid_target(atom/cast_on)
	. = ..()
	if(!.)
		return
	return isliving(cast_on)

/// An empty hand or a worthless offering is refused before anything is paid.
/datum/action/cooldown/spell/transact/before_cast(mob/living/cast_on)
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	var/obj/item/held_item = owner.get_active_held_item()
	if(!held_item)
		to_chat(owner, span_info("I need something of value to make a transaction..."))
		return . | SPELL_CANCEL_CAST
	var/helditemvalue = held_item.get_real_price()
	if(!helditemvalue)
		to_chat(owner, span_info("This has no value, it will be of no use in such a transaction."))
		return . | SPELL_CANCEL_CAST
	if(helditemvalue < 10)
		to_chat(owner, span_info("This has little value, it will be of no use in such a transaction."))
		return . | SPELL_CANCEL_CAST

/datum/action/cooldown/spell/transact/cast(mob/living/cast_on)
	. = ..()
	var/obj/item/held_item = owner.get_active_held_item()
	if(!held_item)
		return
	var/helditemvalue = held_item.get_real_price()
	if(istype(cast_on.patron, /datum/patron/faerun/neutral_gods/Helm))
		owner.playsound_local(owner, 'sound/magic/PSY.ogg', 100, FALSE, -1)
		cast_on.visible_message(span_info("[cast_on] stirs for a moment, the miracle dissipates."), span_notice("A dull warmth swells in your heart, only to fade as quickly as it arrived."))
		playsound(cast_on, 'sound/magic/PSY.ogg', 100, FALSE, -1)
		return
	if(ismobholder(held_item))
		var/obj/item/mob_holder/holder = held_item
		var/mob/living/held_mob = holder.held_mob
		held_item.visible_message(span_danger("[held_mob] starts to fade from view!"), span_userdanger("What's happening to me?!"))
		if(!do_after(owner, 5 SECONDS, held_mob, IGNORE_USER_LOC_CHANGE, display_over_user = TRUE))
			return
		var/turf/T = get_dungeon_tile()
		if(!T)
			return
		held_mob.forceMove(T)
		held_mob.emote("scream", forced = TRUE)
	owner.visible_message(span_notice("The transaction is made, [cast_on] is bathed in empowerment!"))
	to_chat(owner, "<font color='yellow'>[held_item] burns into the air suddenly, my Transaction is accepted.</font>")
	if(iscarbon(cast_on))
		var/mob/living/carbon/C = cast_on
		C.apply_status_effect(/datum/status_effect/buff/matthioshealing, null, helditemvalue / 2)
	else
		cast_on.adjustBruteLoss(-helditemvalue / 2)
		cast_on.adjustFireLoss(-helditemvalue / 2)
	playsound(owner, 'sound/combat/hits/burn (2).ogg', 100, TRUE)
	if(!QDELETED(held_item))
		qdel(held_item) // we might already be qdeleting from mob holder
