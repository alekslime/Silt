class_name DezLines
extends RefCounted
## What Dez says, by event. Each event has a few takes; Radio.say_event()
## picks one he hasn't used lately, so nothing repeats until it has to.
## He's warm, scared and tired, and he never explains anything.

const LINES := {
	# The haul.
	&"haul_start": [
		"Hauling. Keep still.",
		"Okay. Bringing you up. Don't move.",
		"I've got you. Stay still for me.",
		"Coming up. Stand still, don't fight it.",
	],
	&"haul_moved": [
		"You moved. I've stopped. Hold still and I can pull you up.",
		"Stop moving! I can't lift you if you move.",
		"Line's dragging. You have to keep still.",
		"I lost you. Stand still and I'll start again.",
	],
	&"haul_released": [
		"Stopping. Tell me when.",
		"Okay. I'm holding.",
	],
	&"haul_near": [
		"Nearly there.",
		"I can see the line. Almost.",
		"Nearly. Keep still.",
	],
	&"haul_heavy": [
		"It's heavy. Why is it so heavy?",
		"Something's on the line. Something's holding it.",
		"The winch is straining. There's weight on the line that isn't you.",
		"I can't — it's like someone's hanging off it down there.",
	],

	# The line.
	&"tug": [
		"Did you feel that? That wasn't me.",
		"Something just pulled the line. Below you.",
		"Whoa. Whoa. Was that you?",
		"The line just jerked. Hard. You okay?",
		"That wasn't the winch.",
	],
	&"hold_let_go": [
		"It's gone light again. Whatever it was, it let go.",
		"Line's clear. I don't want to know.",
	],
	&"limit": [
		"That's all the rope there is. You're at the end of it.",
		"No more line. That's three hundred metres.",
	],
	&"cut": [
		"Your line's gone slack. What happened? ...Talk to me.",
		"I've got nothing on the line. Did you cut it? Why would you cut it?",
	],

	# Checking on you.
	&"check_in": [
		"You still there? Key the radio if you can hear me.",
		"Talk to me. Just click the radio.",
		"It's very quiet on the feed. Give me a click.",
		"Hey. You okay down there?",
	],
	&"check_in_answered": [
		"Okay. Okay. I hear you.",
		"Good. Good. I'm here.",
		"Got it. Keep going. I'm right here.",
	],
	&"check_in_silent": [
		"...I'll keep talking, then.",
		"Okay. I'll assume that's a yes.",
	],
	&"keyed": [
		"I hear you.",
		"Copy.",
		"I'm here.",
	],

	# What he hears and sees on the feed.
	&"flare": [
		"Is that a flare? What do you see?",
		"Flare. Okay. Okay. Keep it between you and them.",
		"I can see the red on the feed. What's there?",
	],
	&"battery_low": [
		"Your lamp's going dim on the feed. Don't waste it.",
		"The picture's getting dark. Watch your battery.",
	],
	&"held": [
		"What's happening? Talk to me!",
		"I can hear something. Get away from it! Get away!",
		"The feed's breaking up — what's got you?",
	],
	&"broke_free": [
		"Go! Go!",
		"Move. Don't look back. Move.",
	],
}


## A take of `event` not in `recent`; `recent` is updated.
static func pick(event: StringName, recent: Dictionary) -> String:
	var takes: Array = LINES.get(event, [])
	if takes.is_empty():
		return ""
	var used: Array = recent.get(event, [])
	var fresh := takes.filter(func(t: String) -> bool: return not used.has(t))
	if fresh.is_empty():
		used.clear()
		fresh = takes.duplicate()
	var line: String = fresh[randi() % fresh.size()]
	used.append(line)
	recent[event] = used
	return line
