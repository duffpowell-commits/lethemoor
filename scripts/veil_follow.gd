extends SkeletonModifier3D
## Keeps a thrall's void "veil" (rig_horror.gd dread()) on its skull. Runs after head_look.gd
## (it is added later, so the skeleton processes it later) and reads the final head pose, so the
## void turns when the head snaps round to you. Look only, never a rule.

var veil: Node3D
var local := Transform3D.IDENTITY   # the veil in the head bone's space
var bone := -1


func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or veil == null or bone < 0:
		return
	veil.transform = skel.get_bone_global_pose(bone) * local
