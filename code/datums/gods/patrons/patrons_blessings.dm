/// Admin proc to apply or remove blessings from a character
/// Supports timed expiration, auto-removal on sleep, and dynamic flavor text injection
/datum/admins/proc/admin_bless(mob/living/carbon/human/M in GLOB.mob_list)
	set name = "Bless"
	set popup_menu = FALSE // reached through the Admin.../GM.../Debug... right-click entries
	set desc = "Bless or lift a blessing from a character"
	set category = "GameMaster.Gods"

	if(!check_rights())
		return FALSE

	var/category = input("Select Blessing Category") as null|anything in list("Divine", "Food", "Special", "Mending")
	if(!category)
		return FALSE

	var/blessing_path
	switch(category)
		if("Divine")
			blessing_path = input("Choose Divine Blessing") as null|anything in list( \
				/datum/status_effect/buff/noc, \
				/datum/status_effect/buff/ravox, \
				/datum/status_effect/buff/beastsense, \
				/datum/status_effect/buff/trollshape, \
				/datum/status_effect/buff/divine_beauty, \
				/datum/status_effect/buff/call_to_arms, \
				/datum/status_effect/buff/craft_buff)
		if("Food")
			blessing_path = input("Choose Food Blessing") as null|anything in list( \
				/datum/status_effect/buff/foodbuff, \
				/datum/status_effect/buff/clean_plus)
		if("Special")
			blessing_path = input("Choose Special Blessing") as null|anything in list( \
				/datum/status_effect/buff/featherfall, \
				/datum/status_effect/buff/darkvision, \
				/datum/status_effect/buff/haste, \
				/datum/status_effect/buff/calm, \
				/datum/status_effect/buff/barbrage)
		if("Mending")
			var/mending_amount = input("Choose Lifeblood Amount") as null|anything in list(5, 10, 15, 20, 25, 30)
			if(!mending_amount)
				return FALSE

			if(!M || !M.reagents)
				to_chat(usr, span_warning("[M] has no reagent container."))
				return FALSE

			M.reagents.add_reagent(/datum/reagent/medicine/stronghealth, mending_amount)
			var/patron_name = (M.patron && istype(M.patron)) ? M.patron.name : "a divine presence"
			to_chat(M, span_nicegreen("You feel your body renewing. [patron_name] has renewed your body with temporary divinity."))
			to_chat(usr, span_notice("You mended [M] with [mending_amount] units of Lifeblood."))
			log_admin("[key_name(usr)] mended [key_name(M)] with [mending_amount] units of Lifeblood.")
			return TRUE

	if(!blessing_path)
		return FALSE

	var/duration_choice = input("Select Duration for the Blessing:") as null|anything in list( \
		"1 Minute", "5 Minutes", "10 Minutes", "20 Minutes", \
		"30 Minutes", "60 Minutes", "Until Sleep", "Infinite")
	if(!duration_choice)
		return FALSE

	var/until_sleep = FALSE
	var/duration = -1
	switch(duration_choice)
		if("1 Minute") duration = 1 MINUTES
		if("5 Minutes") duration = 5 MINUTES
		if("10 Minutes") duration = 10 MINUTES
		if("20 Minutes") duration = 20 MINUTES
		if("30 Minutes") duration = 30 MINUTES
		if("60 Minutes") duration = 60 MINUTES
		if("Until Sleep") until_sleep = TRUE
		if("Infinite") duration = -1

	/// Apply Blessing
	if(M.apply_status_effect(blessing_path))
		message_admins(span_notice("Admin [key_name_admin(usr)] blessed [key_name_admin(M)] with [blessing_path]! Duration: [duration_choice]."))
		log_admin("[key_name(usr)] blessed [key_name(M)] with [blessing_path] for [duration_choice].")

		M.playsound_local(get_turf(M), 'sound/magic/bless.ogg', 100, FALSE)

		var/flavor_text = get_patron_blessing_text(M, blessing_path)
		if(flavor_text)
			to_chat(M, span_nicegreen("[flavor_text]"))

		/// Set actual expiration if needed (manual override for duration_modification types)
		if(duration > 0)
			M.start_blessing_duration_timer(blessing_path, duration)

		if(until_sleep)
			M.start_blessing_sleep_monitor(blessing_path)

		var/alert_desc = flavor_text ? span_nicegreen("[flavor_text]") : span_nicegreen("A divine force blesses you!")
		M.modify_blessing_alert_desc(blessing_path, alert_desc)

		return TRUE

	/// Toggle Off: Remove if present
	else if(M.remove_status_effect(blessing_path))
		message_admins(span_notice("Admin [key_name_admin(usr)] lifted blessing [blessing_path] from [key_name_admin(M)]!"))
		log_admin("[key_name(usr)] lifted blessing [key_name(M)] from [blessing_path].")
		return TRUE

	return FALSE


/// Starts a timer to auto-remove the blessing after duration expires
/mob/living/proc/start_blessing_duration_timer(blessing_path, duration)
	spawn(duration)
		if(has_status_effect(blessing_path))
			remove_status_effect(blessing_path)
			to_chat(src, span_warning("Your blessing fades with time..."))

/// Monitors if the mob falls asleep, removing the blessing if so
/mob/living/proc/start_blessing_sleep_monitor(blessing_path)
	spawn while(has_status_effect(blessing_path))
		if(IsSleeping())
			remove_status_effect(blessing_path)
			to_chat(src, span_warning("Your blessing fades as you fall asleep..."))
			return
		sleep(10)  /// Adjust check frequency as needed

/// Dynamically modifies the alert description for the active blessing
/// Can be used to customize Trollshape or any other active buff's description
/mob/living/proc/modify_blessing_alert_desc(blessing_path, new_desc)
	if(!blessing_path || !new_desc)
		return FALSE

	var/datum/status_effect/B = get_status_effect(blessing_path)
	if(!B || !B.alert_type)
		to_chat(src, span_warning("No active buff or invalid blessing path found to modify."))
		return FALSE

	for(var/atom/movable/screen/alert/A in client.screen)
		if(istype(A, B.alert_type))
			A.desc = new_desc
			//to_chat(src, span_notice("Blessing visual updated: [new_desc]"))
			return TRUE

	to_chat(src, span_warning("Could not find active alert instance for the blessing."))
	return FALSE

/// Returns the active status effect datum for the given type if it exists on the mob
/mob/living/proc/get_status_effect(path)
	if(!status_effects)
		return null
	for(var/datum/status_effect/B in status_effects)
		if(istype(B, path))
			return B
	return null

/// Returns the immersive flavor text based on both the target's patron and the specific blessing applied
/// Falls back to generic patron text or a default generic divine message
/// Returns the immersive flavor text based on both the target's patron and the specific blessing applied
/// Fully extended for Umberlee, Lathander, Blissara, Silvanus, Sune, Gruumsh, Moradin, Mask, Jergal, Mystra, Ilmater, Tempus, Tymora, Lolth
/proc/get_patron_blessing_text(mob/living/carbon/human/M, blessing_path)
	var/patron_type = M.patron?.type
	if(!patron_type)
		return "A divine force surges through you, wrapping your soul in unseen power."

	/// Specific god -> specific blessing mapping
	var/static/list/blessing_flavor = list(
		/// Umberlee
		/datum/patron/faerun/evil_gods/Umberlee = list(
			/datum/status_effect/buff/beastsense = "Umberlee whispers: \"The sea calls yer senses forth. Smell tha salt, taste tha fear.\"",
			/datum/status_effect/buff/trollshape = "Umberlee groans: \"The abyss grants form... and hungers fer more.\"",
			/datum/status_effect/buff/divine_beauty = "Umberlee rumbles: \"Even beauty drowns. But fer now, ye rise.\"",
			/datum/status_effect/buff/call_to_arms = "Umberlee intones: \"The currents surge. Ya follow, or ya sink like a fockin' hog.\"",
			/datum/status_effect/buff/craft_buff = "Umberlee echoes: \"Stone crumbles, but tha deep remembers yer craft.\"",
			/datum/status_effect/buff/foodbuff = "Umberlee bubbles: \"Eat... but know tha sea waits to feast in turn.\"",
			/datum/status_effect/buff/clean_plus = "Umberlee sighs: \"Saltwater cleanses shite from tha deck. Have a good wash.\"",
			/datum/status_effect/buff/featherfall = "Umberlee murmurs: \"Float like a driftin' log.\"",
			/datum/status_effect/buff/darkvision = "Umberlee growls: \"See through thickest of storms, lil'un.\"",
			/datum/status_effect/buff/haste = "Umberlee growls: \"Flee if ya must... the sea is patient.\"",
			/datum/status_effect/buff/calm = "Umberlee whispers: \"Still yerself. Think of shiftin' waves.\"",
			/datum/status_effect/buff/barbrage = "Umberlee bellows: \"Like the fockin' storm tide, break 'em'! Break tha bastards! Makin' mah blood boil!\""
		),

		/// (Repeat this block, tailored for each god)
		/// Lathander
		/datum/patron/faerun/good_gods/Lathander = list(
			/datum/status_effect/buff/beastsense = "Lathander commandeth: \"LET THY SIGHT BE CLEARED. THE LIGHT REVEALETH ALL.\"",
			/datum/status_effect/buff/trollshape = "Lathander proclaimeth: \"BECOME THE HAMMER OF MINE WILL. STRIKE WITH PURPOSE.\"",
			/datum/status_effect/buff/divine_beauty = "Lathander speaketh: \"RADIATE THY DUTY. LET NONE AVERT THEIR GAZE.\"",
			/datum/status_effect/buff/call_to_arms = "Lathander belloweth: \"RISE, O RIGHTEOUS ONE. MARCH TO GLORY IN MINE NAME.\"",
			/datum/status_effect/buff/craft_buff = "Lathander declareth: \"LET THINE HANDS BUILD THAT WHICH SHALL ENDURE.\"",
			/datum/status_effect/buff/foodbuff = "Lathander blesseth: \"FEAST AND GROW STRONG BENEATH MINE EVER-WATCHFUL GAZE.\"",
			/datum/status_effect/buff/clean_plus = "Lathander proclaims: \"THE LIGHT CLEANSETH ALL. DIRT SHALL NOT ENDURE.\"",
			/datum/status_effect/buff/featherfall = "Lathander commandeth: \"ASCEND, FOR THOU ART WORTHY OF HEIGHT.\"",
			/datum/status_effect/buff/darkvision = "Lathander scoffeth: \"SHADOWS ARE FOR THE FAINT. THOU NEEDST THEM NOT.\"",
			/datum/status_effect/buff/haste = "Lathander ordereth: \"SWIFT BE THY FEET. DUTY BROOKETH NO DELAY.\"",
			/datum/status_effect/buff/calm = "Lathander whispereth: \"BE STILL. THE SUN KEEPETH THEE SAFE.\"",
			/datum/status_effect/buff/barbrage = "Lathander declareth: \"LET THY RIGHTEOUS FURY BURN AS MINE SUN DOES.\""
		),

		/// Blissara
		/datum/patron/faerun/evil_gods/Blissara = list(
			/datum/status_effect/buff/beastsense = "Blissara shrieks: \"See it! Smell it! Rip it apart! Or hug it! Both are valid!\"",
			/datum/status_effect/buff/trollshape = "Blissara howls: \"Perfect. You’re gonna cause SUCH a scene!\"",
			/datum/status_effect/buff/divine_beauty = "Blissara swoons: \"Beauty fit for a queen. I'd know.\"",
			/datum/status_effect/buff/call_to_arms = "Blissara cackles: \"Ready to finally have some FUN?\"",
			/datum/status_effect/buff/craft_buff = "Blissara snorts: \"Glue it wrong? Regardless of if it works, it’s ART!\"",
			/datum/status_effect/buff/foodbuff = "Blissara hoots: \"Eat it, snort it! What could go wrong?\"",
			/datum/status_effect/buff/clean_plus = "Blissara coughs: \"CLEAN? Hah! Let’s see how long it lasts, little neat freak. Have some fuuun!\"",
			/datum/status_effect/buff/featherfall = "Blissara sings: \"Don't wanna live in fear and loathing; I wanna feel like I am floating.\"",
			/datum/status_effect/buff/darkvision = "Blissara giggles: \"Oooo, secrets! Don’t blink or you’ll miss the eyes!\"",
			/datum/status_effect/buff/haste = "Blissara screams: \"Dance like nobody cares! They don't! But I do. You're beautiful, darling. Beautiful.\"",
			/datum/status_effect/buff/calm = "Blissara reassures: \"Sink into the serenity of mindlessness. I'm here for you, when no-one else is.\"",
			/datum/status_effect/buff/barbrage = "Blissara squeals: \"BREAK SOMETHING BEAUTIFUL! Be someone beautiful. It’s therapeutic!\""
		),

		/// Silvanus
		/datum/patron/faerun/neutral_gods/Silvanus = list(
			/datum/status_effect/buff/beastsense = "Silvanus growls: \"Beasts... hunting? Yes, of course.\"",
			/datum/status_effect/buff/trollshape = "Silvanus mutters: \"Ah. I do recall making one of these, right?\"",
			/datum/status_effect/buff/divine_beauty = "Silvanus sighs: \"Bloom... Blooming and pollen.\"",
			/datum/status_effect/buff/call_to_arms = "Silvanus grumbles: \"Huh? Fighting..? Defend your forest.\"",
			/datum/status_effect/buff/craft_buff = "Silvanus states: \"Making something..? Don't hurt the trees, hm?\"",
			/datum/status_effect/buff/foodbuff = "Silvanus grunts: \"Eat. Eating good.\"",
			/datum/status_effect/buff/clean_plus = "Silvanus rasps: \"You wipe the rot... but it returns.\"",
			/datum/status_effect/buff/featherfall = "Silvanus chuckles: \"Fallin' leaves. Yah! You're like that. Heh.\"",
			/datum/status_effect/buff/darkvision = "Silvanus growls: \"See the dark roots..\"",
			/datum/status_effect/buff/haste = "Silvanus grumbles: \"Run fast. The wolves do.\"",
			/datum/status_effect/buff/calm = "Silvanus breathes: \"Wind flows. Calming?\"",
			/datum/status_effect/buff/barbrage = "Silvanus growls: \"GRRR! It's dancing time!\""
		),

		/// Sune
		/datum/patron/faerun/good_gods/Sune = list(
			/datum/status_effect/buff/beastsense = "Sune whispers: \"Even the beasts know love's call.\"",
			/datum/status_effect/buff/trollshape = "Sune coos: \"Strong arms, tender heart.\"",
			/datum/status_effect/buff/divine_beauty = "Sune smiles: \"You shine, beloved. All gaze upon you with wonder.\"",
			/datum/status_effect/buff/call_to_arms = "Sune urges: \"Fight for love. For them.\"",
			/datum/status_effect/buff/craft_buff = "Sune hums: \"Hands that build with love make wonders eternal.\"",
			/datum/status_effect/buff/foodbuff = "Sune sings: \"Eat well, my sweet. Love fuels you.\"",
			/datum/status_effect/buff/clean_plus = "Sune beams: \"I wash away your hurts, my dear.\"",
			/datum/status_effect/buff/featherfall = "Sune hums: \"Softly now. I hold you.\"",
			/datum/status_effect/buff/darkvision = "Sune comforts: \"See even where light fears to go.\"",
			/datum/status_effect/buff/haste = "Sune nudges: \"Hurry, beloved. They wait for you.\"",
			/datum/status_effect/buff/calm = "Sune soothes: \"Hush... Breathe... You are safe.\"",
			/datum/status_effect/buff/barbrage = "Sune whispers: \"Love rages too. Protect what’s yours.\""
		),

		/// Gruumsh
		/datum/patron/faerun/evil_gods/Gruumsh = list(
			/datum/status_effect/buff/beastsense = "Gruumsh growls: \"Sniff it. Smell the fear, thu fool.\"",
			/datum/status_effect/buff/trollshape = "Gruumsh roars: \"Meat swells. Thu strong. Thu crush now.\"",
			/datum/status_effect/buff/divine_beauty = "Gruumsh spits: \"Pah! Pretty? WASTE! Git bloody, thu fole!\"",
			/datum/status_effect/buff/call_to_arms = "Gruumsh bellows: \"Raise swerd. Kill 'em fast. Or die, weakling!\"",
			/datum/status_effect/buff/craft_buff = "Gruumsh smirks: \"Build? HA! Smash it till 'tis strong!\"",
			/datum/status_effect/buff/foodbuff = "Gruumsh snorts: \"Meat good. Git strong.\"",
			/datum/status_effect/buff/clean_plus = "Gruumsh spits: \"Clean? Bah. Mud good fer ya.\"",
			/datum/status_effect/buff/featherfall = "Gruumsh snorts: \"Pah! Drop faster next time.\"",
			/datum/status_effect/buff/darkvision = "Gruumsh huffs: \"See 'em hidin'. Then kill 'em.\"",
			/datum/status_effect/buff/haste = "Gruumsh yells: \"Fast now! Get killin'!\"",
			/datum/status_effect/buff/calm = "Gruumsh grumbles: \"Pff. Calm’s fer weaklings.\"",
			/datum/status_effect/buff/barbrage = "Gruumsh roars: \"RAAAGH! Smash 'em flat!\""
		),

		/// Moradin
		/datum/patron/faerun/good_gods/Moradin = list(
			/datum/status_effect/buff/beastsense = "Moradin grunts: \"Even beasts know CRAFT. So should you.\"",
			/datum/status_effect/buff/trollshape = "Moradin states: \"Strong arms make stronger tools.\"",
			/datum/status_effect/buff/divine_beauty = "Moradin hammers: \"Beauty fades. STEEL remains.\"",
			/datum/status_effect/buff/call_to_arms = "Moradin intones: \"Hammer strikes. Blood flows. This is labor's price.\"",
			/datum/status_effect/buff/craft_buff = "Moradin orders: \"Work HARDER. Or break.\"",
			/datum/status_effect/buff/foodbuff = "Moradin grunts: \"Eat. FUEL the forge within.\"",
			/datum/status_effect/buff/clean_plus = "Moradin nods: \"Clean steel, good steel.\"",
			/datum/status_effect/buff/featherfall = "Moradin mutters: \"Floatin’s for feathers... not IRON.\"",
			/datum/status_effect/buff/darkvision = "Moradin growls: \"See what lurks. Strike it down.\"",
			/datum/status_effect/buff/haste = "Moradin commands: \"Faster. The FORGE waits not.\"",
			/datum/status_effect/buff/calm = "Moradin states: \"Temper your rage. FORGE it right.\"",
			/datum/status_effect/buff/barbrage = "Moradin snarls: \"Unleash it. Strike like the hammer.\""
		),

		/// Mask
		/datum/patron/faerun/evil_gods/Mask = list(
			/datum/status_effect/buff/beastsense = "Mask laughs: \"Sniff it out, lad. Something worth stealing.\"",
			/datum/status_effect/buff/trollshape = "Mask grins: \"Ugly sells well in some towns, friend.\"",
			/datum/status_effect/buff/divine_beauty = "Mask smirks: \"Pretty coin, pretty face... both stolen easy.\"",
			/datum/status_effect/buff/call_to_arms = "Mask shouts: \"Fight dirty. Win rich.\"",
			/datum/status_effect/buff/craft_buff = "Mask shrugs: \"Build fast. Sell faster.\"",
			/datum/status_effect/buff/foodbuff = "Mask grins: \"Eat now... pay later.\"",
			/datum/status_effect/buff/clean_plus = "Mask cackles: \"Cleaned up nice... for a mark.\"",
			/datum/status_effect/buff/featherfall = "Mask chuckles: \"Fall soft... means you live to steal again.\"",
			/datum/status_effect/buff/darkvision = "Mask winks: \"See the dark? Hide better.\"",
			/datum/status_effect/buff/haste = "Mask shouts: \"Quick hands win riches.\"",
			/datum/status_effect/buff/calm = "Mask smirks: \"Calm? Nah, means they don’t see you comin'.\"",
			/datum/status_effect/buff/barbrage = "Mask yells: \"Break stuff. Blame someone else!\""
		),

		/// Jergal
		/datum/patron/faerun/neutral_gods/Jergal = list(
			/datum/status_effect/buff/beastsense = "Jergal murmurs: \"The grave knows your scent... and waits.\"",
			/datum/status_effect/buff/trollshape = "Jergal hums: \"Mass returns to earth. Let the soil remember you.\"",
			/datum/status_effect/buff/divine_beauty = "Jergal whispers: \"Even beauty rots. But for now... wear it.\"",
			/datum/status_effect/buff/call_to_arms = "Jergal states: \"Raise thy blade. All paths end the same.\"",
			/datum/status_effect/buff/craft_buff = "Jergal sighs: \"All things break. Make them, even so.\"",
			/datum/status_effect/buff/foodbuff = "Jergal croons: \"Feast whilst thou breathe. The hunger ends soon.\"",
			/datum/status_effect/buff/clean_plus = "Jergal sighs: \"Thou mayest wash flesh... but not its fate.\"",
			/datum/status_effect/buff/featherfall = "Jergal hums: \"Fall gently. The earth shall catch thee.\"",
			/datum/status_effect/buff/darkvision = "Jergal whispers: \"The dark is not empty. It welcomes.\"",
			/datum/status_effect/buff/haste = "Jergal murmurs: \"Quickly now. Time thins beneath thy feet.\"",
			/datum/status_effect/buff/calm = "Jergal soothes: \"Rest... the silence shall come for all.\"",
			/datum/status_effect/buff/barbrage = "Jergal intones: \"Rage, if thy must. The dead are silent, but not still.\""
		),

		/// Mystra
		/datum/patron/faerun/neutral_gods/Mystra = list(
			/datum/status_effect/buff/beastsense = "Mystra pondereth: \"The nite sees what the day fears.\"", //RMH EDITED
			/datum/status_effect/buff/trollshape = "Mystra museth: \"Moonlight swells thy shape...\"", //RMH EDITED
			/datum/status_effect/buff/divine_beauty = "Mystra murmureth: \"A fabulous dress fixes anyone. For now, have this.\"", //RMH EDITED
			/datum/status_effect/buff/call_to_arms = "Mystra fadeth: \"There lies enemies of discovery. Remove them.\"", //RMH EDITED
			/datum/status_effect/buff/craft_buff = "Mystra breatheth: \"Build in secret. None must know.\"", //RMH EDITED
			/datum/status_effect/buff/foodbuff = "Mystra museth: \"A shrewd mind requires healthy appetite.\"", //RMH EDITED
			/datum/status_effect/buff/clean_plus = "Mystra museth: \"Moonlight cleans better than the sun ever may.\"", //RMH EDITED
			/datum/status_effect/buff/featherfall = "Mystra whispereth: \"Float, like silver strands through the wind.\"", //RMH EDITED
			/datum/status_effect/buff/darkvision = "Mystra offereth: \"See through the nite.\"", //RMH EDITED
			/datum/status_effect/buff/haste = "Mystra murmureth: \"Move as quickly as the pages turn.\"", //RMH EDITED
			/datum/status_effect/buff/calm = "Mystra sootheth: \"Calm thyself... think of gotes leaping over the moon.\"", //RMH EDITED
			/datum/status_effect/buff/barbrage = "Mystra commandeth: \"Feel the power of strengthened magick flow through thyself.\"" //RMH EDITED
		),

		/// Ilmater
		/datum/patron/faerun/good_gods/Ilmater = list(
			/datum/status_effect/buff/beastsense = "Ilmater bemuses: \"Sniff it. Identify its substance— not that cycles of rot would harm you.\"",
			/datum/status_effect/buff/trollshape = "Ilmater wheezes: \"Thick skin, bad breath. You’re a fascinating specimen.\"",
			/datum/status_effect/buff/divine_beauty = "Ilmater muses: \"Unblemished... Curious. Beauty often masks the most virulent flaws.\"",
			/datum/status_effect/buff/call_to_arms = "Ilmater howls: \"Some bones must be broken before one may mend them.\"",
			/datum/status_effect/buff/craft_buff = "Ilmater giggles: \"Change is divine. One compound into another— chaos with purpose.\"",
			/datum/status_effect/buff/foodbuff = "Ilmater comments: \"Be nourished. Spoilage is just misunderstood fermentation.\"",
			/datum/status_effect/buff/clean_plus = "Ilmater scoffs: \"Cleanliness? Temporary at best. Let’s see how long it lasts.\"",
			/datum/status_effect/buff/featherfall = "Ilmater hiccups: \"You sink through water but fall through air. What if we reversed this?\"",
			/datum/status_effect/buff/darkvision = "Ilmater lectures: \"Germs are not limited by darkness.\"",
			/datum/status_effect/buff/haste = "Ilmater snaps: \"Faster now! Spores don’t wait to bloom.\"",
			/datum/status_effect/buff/calm = "Ilmater whispers: \"Stillness... Let the fever sleep awhile.\"",
			/datum/status_effect/buff/barbrage = "Ilmater shrieks: \"Destruction is yet another form of change.\""
		),

		/// Tempus
		/datum/patron/faerun/neutral_gods/Tempus = list(
			/datum/status_effect/buff/beastsense = "Tempus growls: \"Smell your enemy. Hunt them down with purpose.\"",
			/datum/status_effect/buff/trollshape = "Tempus commands: \"Let might serve justice. Let strength carry duty.\"",
			/datum/status_effect/buff/divine_beauty = "Tempus declares: \"Wear your glory well, warrior. Let honor shine brighter.\"",
			/datum/status_effect/buff/call_to_arms = "Tempus bellows: \"To war! You've got this, kid.\"",
			/datum/status_effect/buff/craft_buff = "Tempus nods: \"Forge victory with your hands. Let each blow ring true.\"",
			/datum/status_effect/buff/foodbuff = "Tempus grunts: \"Eat. Even the strong must endure the march.\"",
			/datum/status_effect/buff/clean_plus = "Tempus commands: \"Clean your blade. We should not revel in blood we spill.\"",
			/datum/status_effect/buff/featherfall = "Tempus comments: \"Even the bold must fall with grace.\"",
			/datum/status_effect/buff/darkvision = "Tempus growls: \"See the coward. Bring them to justice.\"",
			/datum/status_effect/buff/haste = "Tempus barks: \"Swift feet carry righteous blades.\"",
			/datum/status_effect/buff/calm = "Tempus grunts: \"Still your heart. The battle shall come.\"",
			/datum/status_effect/buff/barbrage = "Tempus roars: \"BE FILLED WITH RIGHTEOUS ANGER!\""
		),

		/// Tymora
		/datum/patron/faerun/neutral_gods/Tymora = list(
			/datum/status_effect/buff/beastsense = "Tymora laughs: \"Sniff sniff! What's behind that tree? Chaos, I hope!\"",
			/datum/status_effect/buff/trollshape = "Tymora grins: \"Big, dumb, and hilarious. Perfect.\"",
			/datum/status_effect/buff/divine_beauty = "Tymora cackles: \"Shiny! Pretty! Now trip over it!\"",
			/datum/status_effect/buff/call_to_arms = "Tymora shouts: \"Time for a fun fight. Maybe you'll win. Maybe not!\"",
			/datum/status_effect/buff/craft_buff = "Tymora winks: \"Stack it wrong. Bet it still works!\"",
			/datum/status_effect/buff/foodbuff = "Tymora giggles: \"Eat that. Could be poison!\"",
			/datum/status_effect/buff/clean_plus = "Tymora chuckles: \"Clean now. Mess later.\"",
			/datum/status_effect/buff/featherfall = "Tymora howls: \"Whee! Hope ya bounce!\"",
			/datum/status_effect/buff/darkvision = "Tymora snickers: \"Ooo... spooky. Boo!\"",
			/datum/status_effect/buff/haste = "Tymora screams: \"FAST! Trip 'em!\"",
			/datum/status_effect/buff/calm = "Tymora hums: \"Calm... until it ain’t.\"",
			/datum/status_effect/buff/barbrage = "Tymora roars: \"Break it! Then break it twice!\""
		),

		/// Lolth
		/datum/patron/faerun/evil_gods/Lolth = list(
			/datum/status_effect/buff/beastsense = "Lolth hisses: \"They crawl. They beg. They are prey, inferior. Hunt them.\"",
			/datum/status_effect/buff/trollshape = "Lolth croons: \"This form? Power. Strength. Craft your flesh. This is my gift.\"",
			/datum/status_effect/buff/divine_beauty = "Lolth sneers: \"They shall kneel before this visage. And they shall weep.\"",
			/datum/status_effect/buff/call_to_arms = "Lolth commands: \"Fight. Break them. Show the strength and cunning of your queen.\"",
			/datum/status_effect/buff/craft_buff = "Lolth states: \"Strong. Flexible Show the craft is worthy. Weave flesh like linen.\"",
			/datum/status_effect/buff/foodbuff = "Lolth smirks: \"Eat. Power grows.\"",
			/datum/status_effect/buff/clean_plus = "Lolth sneers: \"Clean. Now you are worthy of gaze.\"",
			/datum/status_effect/buff/featherfall = "Lolth hisses: \"Float above them. They are beneath us.\"",
			/datum/status_effect/buff/darkvision = "Lolth purrs: \"See what they hide. See all.\"",
			/datum/status_effect/buff/haste = "Lolth commands: \"Move. Do not stumble. Do not fail me.\"",
			/datum/status_effect/buff/calm = "Lolth whispers: \"Calm now. Wait for your opportunity to strike.\"",
			/datum/status_effect/buff/barbrage = "Lolth roars: \"Rend them. Show this strength!\""
		)
	)

	/// Return specific blessing line if available
	if(blessing_flavor[patron_type] && blessing_flavor[patron_type][blessing_path])
		return blessing_flavor[patron_type][blessing_path]

	/// Generic fallback
	return "A divine force surges through you, wrapping your soul in unseen power."
