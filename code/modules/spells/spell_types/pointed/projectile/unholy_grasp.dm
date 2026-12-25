/datum/action/cooldown/spell/projectile/blood_net
	name = "Unholy Grasp"
	desc = "Throws a snare of blood and guts up to 3 tiles, made from viscera held in your active hand, which it uses up. It wraps the legs of whoever it hits: they can barely walk and lose 5 speed and 2 endurance. They can struggle out of it as they would a net, or someone can pull it off them; otherwise it rots away after 2 minutes. A higher slot adds nothing."
	button_icon_state = "unholy_grasp"
	sound = 'sound/misc/stings/generic.ogg'
	charge_sound = 'sound/magic/charging_lightning.ogg'

	spell_type = SPELL_MIRACLE //it does count as one, funnily enough.
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy

	invocation_type = INVOCATION_EMOTE
	invocation = span_userdanger("<b>%CASTER</b> casts %PRONOUN_their hands outward!")
	invocation_self_message = span_danger("I throw out an unholy snare!")

	charge_time = 2 SECONDS
	charge_drain = 1
	cooldown_time = 10 SECONDS
	spell_cost = 30
	attack_cooldown = 20 SECONDS

	slot_level = 1
	slot_level_max = 1
	slot_only = TRUE
	slot_label = "Unholy Grasp"

	projectile_type = /obj/projectile/magic/unholy_grasp

/datum/action/cooldown/spell/projectile/blood_net/before_cast()
	. = ..()
	if(. & SPELL_CANCEL_CAST)
		return
	var/obj/item/held_item = owner.get_active_held_item()
	if(istype(held_item, /obj/item/alch/viscera))
		qdel(held_item)
	else
		to_chat(owner, "I need viscera in my hand to cast this.")
		reset_spell_cooldown()
		return . | SPELL_CANCEL_CAST

/obj/projectile/magic/unholy_grasp
	name = "viceral organ net"
	icon_state = "tentacle_end"
	nodamage = TRUE
	range = 3 //Net, So Low range.

/obj/projectile/magic/unholy_grasp/on_hit(atom/hit_atom, datum/thrownthing/throwingdatum)
	. = ..()
	if(. != BULLET_ACT_HIT)
		return
	if(!iscarbon(hit_atom))	//if it gets caught or the target can't be cuffed.
		return
	ensnare(hit_atom)

/// Leaves a net of viscera on the legs; one that finds no free pair of legs falls apart.
/obj/projectile/magic/unholy_grasp/proc/ensnare(mob/living/carbon/C)
	var/obj/item/rope/net/viscera/snare = new(get_turf(C))
	snare.ensnare(C)
	if(C.legcuffed != snare)
		qdel(snare)
		return
	playsound(C, 'sound/combat/caught.ogg', 50, TRUE)
	QDEL_IN(snare, /datum/status_effect/debuff/netted::duration)

/obj/item/rope/net/viscera
	name = "viscera snare"
	desc = "Ropes of wet gut knotted into a net. It pulses, and falls apart once it lets go."
	color = "#8c2a2a"
	item_flags = DROPDEL
	firefuel = null
	knockdown = 0

/// However it comes off the legs, the slowing goes with it.
/obj/item/rope/net/viscera/dropped(mob/user, silent = FALSE)
	if(isliving(user))
		var/mob/living/freed = user
		freed.remove_status_effect(/datum/status_effect/debuff/netted)
	return ..()
