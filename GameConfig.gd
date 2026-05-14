extends Node

var player_setups: Array = []   # each: {device_id, player_name, color}

func get_setup_for_device(device_id: int) -> Dictionary:
	for setup in player_setups:
		if setup["device_id"] == device_id:
			return setup
	return {}
