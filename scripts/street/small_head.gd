extends SkeletonModifier3D
## Draws the skull in small, after everything else has read where the head is. Look only.

const SIZE := 0.74


func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	var i := skel.find_bone("Head") if skel else -1
	if i >= 0:
		var pose := skel.get_bone_global_pose(i)
		pose.basis = pose.basis * SIZE
		skel.set_bone_global_pose(i, pose)
