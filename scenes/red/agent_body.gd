extends StaticBody3D
## The agent's body in the pillar, for the Tears revolver. The world decides
## whether he will take a round yet (the agent last).

var world: Node


func accepts_tears() -> bool:
	return world != null and world.agent_accepts()


func take_tears() -> void:
	world.agent_given_rest()
