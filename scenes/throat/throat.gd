extends Descent
## Descent 1, the Throat. For now (roadmap step 2) only the topside, the
## winch and the shaft: clip in, go down sixty metres to a rubble-choked
## landing, and come back up on the haul. The tunnel beyond is step 5.

func _intro() -> void:
	radio.say("You hear me okay? Good.")
	radio.say("Ana's team clipped in right where you're standing. Three days ago.")
	radio.say("Flares and a line knife on the table. Take them.")
	radio.say("Harness on. The winch is by the gate. Clip in when you're ready.")


func _on_clipped_in() -> void:
	radio.say("Okay. I've got you.", 0.0, true)
	radio.say("Out to the end of the catwalk and step off. S to go down, W to come up.")
	radio.say("I can't haul you while you're moving. If you need out, stop, hold R, and keep still.")


func _on_bottom() -> void:
	super()
	hud.set_objective("THE WAY ON IS BLOCKED · HOLD R AND KEEP STILL TO BE HAULED UP")
	radio.say("What can you see?")
	radio.say("Rubble? That's new. They went in that way. ...Okay. Come back up. We'll dig tomorrow.")


func _on_hauled_up() -> void:
	hud.set_objective("")
	radio.say("That's enough for tonight.")
	await get_tree().create_timer(4.0).timeout
	end_to_title(3.0)
