class_name Stealth
## What sneaking has in common, whoever is doing it: marking people so they
## can be followed through walls, drawing guards away with a noise, the
## sound of footsteps, and what a guard gives up at gunpoint.

## How far round someone who talks their friends and cameras are marked.
const TELL_REACH := 70.0
## How near a safe has to be for them to know its code.
const CODE_REACH := 45.0
const GROUPS: Array[StringName] = [&"officers", &"gangsters", &"heist_guards"]


## Puts a mark over someone, or over a camera, that shows through walls.
## It lasts `seconds`, or for good at 0. Returns true if it is a new one.
static func mark(who: Node3D, seconds := 0.0) -> bool:
	if not is_instance_valid(who) or who.is_queued_for_deletion():
		return false
	var pin := who.get_node_or_null(^"StealthMark") as StealthMark
	if pin != null:
		pin.keep(seconds)
		return false
	pin = StealthMark.new()
	pin.name = "StealthMark"
	pin.lasts = seconds
	who.add_child(pin)
	return true


## Everyone and everything on the lookout: police, guards, gangs, cameras.
static func threats(tree: SceneTree) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for group: StringName in GROUPS:
		for node: Node in tree.get_nodes_in_group(group):
			if node not in found and not node.is_queued_for_deletion() and not node is PoliceDog:
				found.append(node as Node3D)
	for camera: SecurityCamera in tree.get_nodes_in_group(&"cameras"):
		if not camera.is_destroyed:
			found.append(camera)
	return found


## A sound worth a look. Those who hear it and have nothing better to do
## walk over. Returns how many took the bait.
static func lure(tree: SceneTree, point: Vector3, reach: float, only_nearest := false) -> int:
	var heard: Array[Node3D] = []
	for who in threats(tree):
		if who.has_method(&"lure") and who.global_position.distance_to(point) <= reach:
			heard.append(who)
	heard.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(point) < b.global_position.distance_squared_to(point))
	var fooled := 0
	for who in heard:
		if who.lure(point):
			fooled += 1
			if only_nearest:
				break
	return fooled


## Footsteps. Anyone near enough who is not already looking turns round.
static func steps(tree: SceneTree, point: Vector3, reach: float) -> void:
	for who in threats(tree):
		if who.has_method(&"hear_steps"):
			who.hear_steps(point, reach)


## Everyone who is starting to notice the player, or already after them
## and looking straight at them. Each is {who, awareness, alert}.
static func watchers(tree: SceneTree, player: Player) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var seen: Dictionary[int, bool] = {}
	for group: StringName in [&"witnesses", &"cameras", &"heist_guards"]:
		for node: Node in tree.get_nodes_in_group(group):
			var eyes := node.get(&"perception") as Perception
			if eyes == null or seen.has(node.get_instance_id()) or node.is_queued_for_deletion():
				continue
			seen[node.get_instance_id()] = true
			var alert: bool = node.has_method(&"is_alert") and node.is_alert()
			if eyes.awareness > 0.03 or alert and eyes.can_see(player):
				found.append({"who": node, "awareness": 1.0 if alert else eyes.awareness, "alert": alert})
	return found


## What somebody with a gun in their back gives up: where the others and
## the cameras are, and the code to the safe if there is one. Returns it
## as a line to show.
static func interrogate(who: Node3D) -> String:
	var tree := who.get_tree()
	var people := 0
	var cameras := 0
	for threat in threats(tree):
		if threat == who or threat.global_position.distance_to(who.global_position) > TELL_REACH:
			continue
		mark(threat)
		if threat is SecurityCamera:
			cameras += 1
		else:
			people += 1
	var line := "\"Nobody else. Just me.\""
	if people > 0 and cameras > 0:
		line = "\"%d more of us, and %d %s.\" They are marked." % [people, cameras, "camera" if cameras == 1 else "cameras"]
	elif people > 0:
		line = "\"There are %d more of us.\" They are marked." % people
	elif cameras > 0:
		line = "\"Only me, and %d %s.\" They are marked." % [cameras, "camera" if cameras == 1 else "cameras"]
	for note: SafeCode in tree.root.find_children("*", "SafeCode", true, false):
		if note.is_inside_tree() and note.global_position.distance_to(who.global_position) < CODE_REACH:
			note.learned.emit()
			line += " \"And the safe code is yours.\""
			break
	return line
