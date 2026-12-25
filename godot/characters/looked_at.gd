## Where people stand together, E belongs to the one the player looks at. Each of them sets `offers` when he could talk to
## the player where he stands, and `can_talk` only if nobody else who offers is closer to the middle of the view.
## Those who always stand alone set `can_talk` only.
extends RefCounted


static func most(npc: Node3D, camera: Camera3D) -> bool:
	var mine := _aim(npc, camera)
	for n in npc.get_parent().get_children():
		if n != npc and (n.get("offers") == true or n.get("can_talk") == true) and n.can_process() and n.is_visible_in_tree() and _aim(n, camera) > mine:
			return false
	return true


static func _aim(npc: Node3D, camera: Camera3D) -> float:
	var body: Node3D = npc.get("actor") if npc.get("actor") else npc
	var to := body.global_position - camera.global_position
	var ahead := -camera.global_basis.z
	return Vector2(ahead.x, ahead.z).normalized().dot(Vector2(to.x, to.z).normalized())
