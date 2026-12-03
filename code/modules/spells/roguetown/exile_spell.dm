
// The logic of exile starts there. 
// My modular port so im not separating it among 100 files

/datum/component/exile_brand
	dupe_mode = COMPONENT_DUPE_UNIQUE

/datum/component/exile_brand/Initialize()
	if(!ishuman(parent))
		return COMPONENT_INCOMPATIBLE

/datum/component/exile_brand/RegisterWithParent()
	RegisterSignal(parent, COMSIG_MOVABLE_MOVED, PROC_REF(on_moved))
	RegisterSignal(parent, COMSIG_ATOM_EXAMINE, PROC_REF(on_examine))

/datum/component/exile_brand/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_MOVABLE_MOVED, COMSIG_ATOM_EXAMINE))

/datum/component/exile_brand/proc/on_moved(atom/movable/source, atom/old_loc, direction)
	SIGNAL_HANDLER
	var/mob/living/carbon/human/H = parent
	H.update_exile_effects()

/datum/component/exile_brand/proc/on_examine(atom/source, mob/user, list/examine_text)
	SIGNAL_HANDLER
	var/mob/living/carbon/human/H = parent
	if(HAS_TRAIT(H, TRAIT_CITY_EXILE))
		examine_text += span_warning("A blackened brand marks them as permanently exiled from the city.")
	if(HAS_TRAIT(H, TRAIT_LOWTOWN_EXILE))
		examine_text += span_warning("They bear the Baron's permanent mark of exile from Low Town.")

/mob/living/carbon/human/proc/update_exile_effects()
	var/area/A = get_area(src)
	var/in_city = istype(A, /area/rogue/outdoors/town) || istype(A, /area/rogue/indoors/town)
	var/in_lowtown = istype(A, /area/rogue/outdoors/rtfield/rockhill) || istype(A, /area/rogue/outdoors/rtfield/rockhill/above)

	if(HAS_TRAIT(src, TRAIT_CITY_EXILE) && in_city)
		if(!has_status_effect(/datum/status_effect/debuff/exile))
			apply_status_effect(/datum/status_effect/debuff/exile)
	else
		remove_status_effect(/datum/status_effect/debuff/exile)

	if(HAS_TRAIT(src, TRAIT_LOWTOWN_EXILE) && in_lowtown)
		if(!has_status_effect(/datum/status_effect/debuff/exilelowtown))
			apply_status_effect(/datum/status_effect/debuff/exilelowtown)
	else
		remove_status_effect(/datum/status_effect/debuff/exilelowtown)

/obj/effect/proc_holder/spell/invoked/exile
	name = "Decree of Exile"
	desc = "Condemn a subdued person to perpetual exile from the city, sparing them from execution."
	overlay_state = "exile"
	range = 1
	chargetime = 5 SECONDS
	chargedrain = 0
	releasedrain = 0
	recharge_time = 1 MINUTES
	movement_interrupt = TRUE
	antimagic_allowed = TRUE
	invocation_type = "none"
	sound = 'sound/magic/bless.ogg'

/obj/effect/proc_holder/spell/invoked/exile/cast(list/targets, mob/living/user = usr)
	if(!ishuman(user) || !length(targets) || !ishuman(targets[1]))
		revert_cast()
		return FALSE
	var/mob/living/carbon/human/target = targets[1]
	var/role = user.mind?.assigned_role
	if(!(role in list("Grand Duke", "Bishop", "Inquisitor")) || HAS_TRAIT(user, TRAIT_EXILE_AUTHORITY_REVOKED))
		to_chat(user, span_warning("I have no authority to pronounce exile."))
		revert_cast()
		return FALSE
	if(target == user || target.stat == DEAD)
		to_chat(user, span_warning("I cannot condemn this person."))
		revert_cast()
		return FALSE
	if(get_dist(user, target) > 1 || user.z != target.z)
		to_chat(user, span_warning("I must stand beside the condemned."))
		revert_cast()
		return FALSE
	if(target.stat == CONSCIOUS && !target.restrained())
		to_chat(user, span_warning("The condemned must be restrained or incapacitated."))
		revert_cast()
		return FALSE
	if(HAS_TRAIT(target, TRAIT_CITY_EXILE))
		to_chat(user, span_warning("This person has already been exiled from the city."))
		revert_cast()
		return FALSE
	if(alert(user, "Condemn [target.real_name] to perpetual exile from the city?", "Decree of Exile", "Condemn", "Cancel") != "Condemn")
		revert_cast()
		return FALSE
	if(QDELETED(user) || QDELETED(target))
		revert_cast()
		return FALSE
	if(user.stat == DEAD || target.stat == DEAD || get_dist(user, target) > 1 || user.z != target.z)
		revert_cast()
		return FALSE
	if(user.mind?.assigned_role != role || HAS_TRAIT(user, TRAIT_EXILE_AUTHORITY_REVOKED))
		revert_cast()
		return FALSE
	if(target.stat == CONSCIOUS && !target.restrained())
		revert_cast()
		return FALSE
	if(HAS_TRAIT(target, TRAIT_CITY_EXILE))
		revert_cast()
		return FALSE
	ADD_TRAIT(target, TRAIT_CITY_EXILE, TRAIT_GENERIC)
	target.AddComponent(/datum/component/exile_brand)
	target.update_exile_effects()

	switch(role)
		if("Grand Duke")
			user.say(pick(
				"By the authority of the Crown, I spare your life, but deny you sanctuary within these walls.",
				"Let the gallows be denied their due. From this day forth, these streets shall know you no more.",
				"By my sovereign decree, your place within this city is forfeit. Leave, and never return."
			))
		if("Bishop")
			user.say(pick(
				"Before the Ten and under the authority of the Holy See, I cast you beyond these walls.",
				"May the Ten judge what mercy remains within your soul. You are no longer welcome among us.",
				"By the sacred authority entrusted to me, I condemn you to wander beyond the shelter of this city."
			))
		if("Inquisitor")
			user.say(pick(
				"In Psydon's name, I condemn you to exile. Let your brand bear witness to this judgement.",
				"By the authority of the Inquisition, your presence within these walls is henceforth forbidden.",
				"Psydon sees what mortal eyes cannot. You shall carry this sentence beyond the city's walls."
			))

	user.visible_message(span_warning("[user] brands [target] with the mark of perpetual exile!"), span_notice("I condemn [target] to exile in place of execution."))
	to_chat(target, span_userdanger("Vae Victis! You have been condemned to perpetual exile from the city. Your brand shall punish you should you return."))

	var/target_role = target.mind?.assigned_role

	if(target_role in list("Grand Duke", "Bishop", "Inquisitor", "Baron"))
		ADD_TRAIT(target, TRAIT_EXILE_AUTHORITY_REVOKED, TRAIT_GENERIC)
		if(target.mind)
			target.mind.RemoveSpell(/obj/effect/proc_holder/spell/invoked/exile)
			target.mind.RemoveSpell(/obj/effect/proc_holder/spell/invoked/exilelowtown)
		priority_announce("[user.real_name], the [role], has condemned [target.real_name], the [target_role], to perpetual exile from the city. Their authority to pronounce exile has been revoked.", title = "THE BROKEN WRIT", sound = 'sound/misc/bell.ogg')
	log_game("EXILE: [key_name(user)] condemned [key_name(target)] to perpetual exile from the city.")
	return TRUE


// LOW TOWN EXILE

/obj/effect/proc_holder/spell/invoked/exilelowtown
	name = "The Baron's Edict"
	desc = "Condemn a subdued person to perpetual exile from Low Town."
	overlay_state = "exilelowtown"
	range = 1
	chargetime = 5 SECONDS
	chargedrain = 0
	releasedrain = 0
	recharge_time = 1 MINUTES
	movement_interrupt = TRUE
	antimagic_allowed = TRUE
	invocation_type = "none"
	sound = 'sound/magic/bless.ogg'

/obj/effect/proc_holder/spell/invoked/exilelowtown/cast(list/targets, mob/living/user = usr)
	if(!ishuman(user) || !length(targets) || !ishuman(targets[1]))
		revert_cast()
		return FALSE
	var/mob/living/carbon/human/target = targets[1]
	if(user.mind?.assigned_role != "Baron" || HAS_TRAIT(user, TRAIT_EXILE_AUTHORITY_REVOKED))
		to_chat(user, span_warning("I have no authority to pronounce exile."))
		revert_cast()
		return FALSE
	if(target == user || target.stat == DEAD)
		to_chat(user, span_warning("I cannot condemn this person."))
		revert_cast()
		return FALSE
	if(get_dist(user, target) > 1 || user.z != target.z)
		to_chat(user, span_warning("I must stand beside the condemned."))
		revert_cast()
		return FALSE
	if(target.stat == CONSCIOUS && !target.restrained())
		to_chat(user, span_warning("The condemned must be restrained or incapacitated."))
		revert_cast()
		return FALSE
	if(HAS_TRAIT(target, TRAIT_LOWTOWN_EXILE))
		to_chat(user, span_warning("This person has already been exiled from Low Town."))
		revert_cast()
		return FALSE
	if(alert(user, "Condemn [target.real_name] to perpetual exile from Low Town?", "The Baron's Edict", "Condemn", "Cancel") != "Condemn")
		revert_cast()
		return FALSE
	if(QDELETED(user) || QDELETED(target))
		revert_cast()
		return FALSE
	if(user.stat == DEAD || target.stat == DEAD || get_dist(user, target) > 1 || user.z != target.z) //no bluetooth exile
		revert_cast()
		return FALSE
	if(user.mind?.assigned_role != "Baron" || HAS_TRAIT(user, TRAIT_EXILE_AUTHORITY_REVOKED))
		revert_cast()
		return FALSE
	if(target.stat == CONSCIOUS && !target.restrained())
		revert_cast()
		return FALSE

	if(HAS_TRAIT(target, TRAIT_LOWTOWN_EXILE))
		revert_cast()
		return FALSE

	ADD_TRAIT(target, TRAIT_LOWTOWN_EXILE, TRAIT_GENERIC)
	target.AddComponent(/datum/component/exile_brand)
	target.update_exile_effects()

	user.say(pick(
		"By my word, you are banished from Low Town. These lands shall offer you no sanctuary.",
		"I have spared your life, but Low Town shall never welcome you again. Begone.",
		"These streets answer to me. From this day forth, you shall never set foot in Low Town again."
	))

	user.visible_message(span_warning("[user] brands [target] with the Baron's mark of perpetual exile!"), span_notice("I condemn [target] to exile from my lands."))
	to_chat(target, span_userdanger("Vae Exsulibus! You have been condemned to perpetual exile from Low Town. The Baron's judgement shall punish you should you return."))

	log_game("EXILE: [key_name(user)] condemned [key_name(target)] to perpetual exile from Low Town.")
	return TRUE
