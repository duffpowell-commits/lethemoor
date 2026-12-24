extends SkeletonModifier3D
## One arm held out, palm up, on top of whatever clip is playing. Look only, never a rule.
## `amount` 0..1 brings it up. The forearm and hand are pointed along the body's forward.

var actor: Node3D            # +Z is the body's forward
var amount := 0.0
var side := -0.5
var wrist := Vector3.ZERO     # in the world, where the clip and the reach together put them
var elbow := Vector3.ZERO
var bones := ["LeftArm", "LeftForeArm"]


func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or actor == null or amount <= 0.0:
		return
	var inv := skel.global_basis.inverse()
	# held out low and a little to the side: straight at you, an arm is only a dot
	var fwd := (inv * (actor.global_basis.z - actor.global_basis.x.normalized() * side + Vector3.DOWN * 0.12)).normalized()
	for k in bones.size():
		var i := skel.find_bone(bones[k])
		if i < 0:
			return
		var kids := skel.get_bone_children(i)
		if kids.is_empty():
			return
		var pose := skel.get_bone_global_pose(i)
		var tip := skel.get_bone_global_pose(kids[0]).origin
		var along := (tip - pose.origin).normalized()
		if along.length() < 0.5:
			return
		var want := fwd if k > 0 else (fwd + (inv * Vector3.DOWN).normalized() * 0.9).normalized()
		var turn := Quaternion.IDENTITY.slerp(Quaternion(along, want), amount)
		pose.basis = Basis(turn) * pose.basis
		skel.set_bone_global_pose(i, pose)
	var fore := skel.find_bone(bones[1])
	elbow = skel.global_transform * skel.get_bone_global_pose(fore).origin
	wrist = skel.global_transform * skel.get_bone_global_pose(skel.get_bone_children(fore)[0]).origin
