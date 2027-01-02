/datum/action/cooldown/spell/projectile/blowingdust
	name = "Enrapturing Powder"
	desc = "Flings Blissara's dust up to 3 tiles. It carries berry poison, blurs the sight for 4 seconds, and for 20 seconds takes 2 perception, 1 speed and 5 fortune. Each slot level above the first adds half the time."
	button_icon_state = "curse2"
	sound = 'sound/magic/whiteflame.ogg'

	spell_type = SPELL_MIRACLE
	antimagic_flags = MAGIC_RESISTANCE_HOLY
	associated_skill = /datum/attribute/skill/magic/holy
	invocation =  "Have a taste of the maiden's pure-bliss..."
	invocation_type = INVOCATION_WHISPER

	charge_time = 2 SECONDS
	cooldown_time = 10 SECONDS
	spell_cost = 30
	attack_cooldown = 20 SECONDS

	slot_level = 1
	slot_only = TRUE
	slot_label = "Enrapturing Powder"

	projectile_type = /obj/projectile/magic/blowingdust

/datum/action/cooldown/spell/projectile/blowingdust/ready_projectile(obj/projectile/to_fire, atom/target, mob/user, iteration)
	. = ..()
	var/obj/projectile/magic/blowingdust/dust = to_fire
	if(istype(dust))
		dust.haze_length *= get_upcast_duration_multiplier()

/obj/projectile/magic/blowingdust //Slightly different from how the other one work..
	name = "unholy dust"
	icon_state = "spark"
	range = 3
	nondirectional_sprite = TRUE
	nodamage = FALSE
	damage = 1
	/// How long the dust clouds whoever it hits.
	var/haze_length = 20 SECONDS

/obj/projectile/magic/blowingdust/on_hit(atom/target, blocked = FALSE)
	. = ..()
	if(isliving(target))
		var/mob/living/L = target
		to_chat(L, span_warning("Gah! Something.. got in my - eyes.."))
		L.reagents.add_reagent(/datum/reagent/berrypoison, 5)
		L.apply_lasting_effect(/datum/status_effect/debuff/baothadruqks, haze_length)
		L.set_eye_blur_if_lower(4 SECONDS)
