extends Node3D
## A horror on a real humanoid skeleton (Meshy rig, glTF), driven by real clips.
## Model: assets/models/<who>.glb (rigged mesh). Clips: assets/models/<who>_clips.res
## (an AnimationLibrary baked by tools/bake_clips.gd from Meshy's clip GLBs).
## The view only tells it what state the rules are in; it never decides a rule.
## States: idle, walk, crouch (the tell before a lunge), lunge, dead (lying), down (knocked down), rise.
## A state whose clip is missing falls back to the nearest one we have.

const BLEND := 0.18
const FALLBACK := {
	"walk": ["walk", "walking", "idle"],
	"idle": ["idle"],
	"crouch": ["crouch", "idle"],
	"lunge": ["lunge", "idle"],
	"dead": ["dead", "idle"],
	"rise": ["rise", "idle"],
	"down": ["dead", "crouch", "idle"],   # knocked down (hooked, or torn off you): slumps, then rises
}
const LOOPS := ["idle", "walk", "walking", "crouch"]

var body: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var state := ""
var clip := ""
var look: SkeletonModifier3D       # head_look.gd: the head turns to you (set look.target)


## Build one from res://assets/models/<who>.glb, scaled to `height` world units (crown).
static func make(who: String, height: float) -> Node3D:
	var actor: Node3D = (load("res://scripts/rig_horror.gd") as GDScript).new()
	actor.name = who.capitalize()
	actor.body = (load("res://assets/models/%s.glb" % who) as PackedScene).instantiate()
	actor.add_child(actor.body)
	actor.skeleton = actor.body.find_child("Skeleton3D", true, false)
	actor.player = actor.body.find_child("AnimationPlayer", true, false)
	if actor.player == null:
		actor.player = AnimationPlayer.new()
		actor.body.add_child(actor.player)
	var lib_path := "res://assets/models/%s_clips.res" % who
	if ResourceLoader.exists(lib_path):
		actor.player.add_animation_library("rig", load(lib_path))
	actor.player.playback_default_blend_time = BLEND
	# scale by the mesh's real height (the rest pose), feet on the floor
	var aabb := AABB()
	var first := true
	for m in actor.body.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var box: AABB = mi.get_aabb()
		aabb = box if first else aabb.merge(box)
		first = false
	if aabb.size.y > 0.001:
		actor.body.scale = Vector3.ONE * (height / aabb.size.y)
		actor.body.position.y = -aabb.position.y * actor.body.scale.y
		actor.set_meta("rest_aabb", aabb)
	if actor.skeleton:
		actor.look = (load("res://scripts/head_look.gd") as GDScript).new()
		actor.look.actor = actor
		actor.skeleton.add_child(actor.look)
	actor.set_state("idle")
	return actor


func has(c: String) -> bool:
	return player.has_animation("rig/" + c)


## Switch to a state; a one-shot (lunge, dead, rise) restarts only when the state changes
## (or when `again` is set: the kill replays the lunge even if it was already lunging).
func set_state(s: String, speed := 1.0, again := false) -> void:
	if s == state and not again:
		player.speed_scale = speed
		return
	state = s
	var want := ""
	for c in FALLBACK.get(s, ["idle"]):
		if has(c):
			want = c
			break
	if want == "":
		return
	clip = want
	player.speed_scale = speed
	var blend := 0.0 if s == "dead" else (0.06 if s == "lunge" else BLEND)   # the dead were lying already
	player.play("rig/" + want, blend)
	if again:
		player.seek(0.0, true)


## Jump to the last frame of the current clip (a body that was already lying there).
func hold_end() -> void:
	if clip != "":
		player.seek(player.get_animation("rig/" + clip).length, true)



## Dec 2 thrall pass (physical playtest of build 247: "thralls are insufficiently frightening"; they
## read as small, bald, orange-skinned figures). Same rigs, same clips, same lore, reversible:
##  - stretched: a head taller than they were, and narrower (wrong, not big: Duff, Nov 24, "why are the
##    monsters so big?" was about bulk; the crown height goes up only STRETCH.y)
##  - drowned grey and wet: the warm skin tone goes (it read orange under the lantern)
##  - where the head is there is only a hole in the night: an unlit black void over head and face
##    (a lit veil read as an egg or a helmet in the renders; faceless is the house rule)
const STRETCH := Vector3(0.84, 1.16, 0.84)
const DROWNED := Color(0.62, 0.66, 0.68)
const VEIL := Color(0.035, 0.035, 0.04)


static func dread(actor: Node3D) -> void:
	var aabb: AABB = actor.get_meta("rest_aabb", AABB())
	if aabb.size.y <= 0.001:
		return
	actor.body.scale *= STRETCH
	actor.body.position.y = -aabb.position.y * actor.body.scale.y
	for m in actor.body.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var src := mi.get_active_material(0) as StandardMaterial3D
		if src == null:
			continue
		var wet := src.duplicate() as StandardMaterial3D
		wet.albedo_color = DROWNED
		wet.roughness = 0.55                 # sodden: the lantern slides over it (not latex: 0.42 read as rubber)
		wet.metallic_specular = 0.45
		mi.material_override = wet
	var head: int = actor.skeleton.find_bone("Head") if actor.skeleton else -1
	if head < 0:
		return
	var h := aabb.size.y
	# Meshy armatures carry their own scale (0.01): size the void in the mesh's units
	var k := 1.0
	var n: Node = actor.skeleton
	while n != null and n != actor.body:
		if n is Node3D:
			k *= (n as Node3D).scale.y
		n = n.get_parent()
	k = k if k > 0.0 else 1.0
	var veil := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = h * 0.115 / k          # wider than the sack head it swallows (the body is narrowed by STRETCH)
	sm.height = h * 0.25 / k            # long: it hangs down past the chin
	sm.radial_segments = 10
	sm.rings = 6
	veil.mesh = sm
	var vm := StandardMaterial3D.new()
	vm.albedo_color = VEIL
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # takes no light at all: the lantern finds nothing there
	veil.material_override = vm
	veil.name = "Veil"
	actor.skeleton.add_child(veil)
	# centred on the skull: halfway from the head bone to its tip (head_end), along that line
	var local := Transform3D(Basis.IDENTITY, Vector3(0, h * 0.06 / k, 0))
	var tip: int = actor.skeleton.find_bone("head_end")
	if tip >= 0 and actor.skeleton.get_bone_parent(tip) == head:
		var up: Vector3 = actor.skeleton.get_bone_rest(tip).origin
		local = Transform3D(Basis(Quaternion(Vector3.UP, up.normalized())), up * 0.55)
	var follow: SkeletonModifier3D = (load("res://scripts/veil_follow.gd") as GDScript).new()
	follow.veil = veil
	follow.local = local
	follow.bone = head
	actor.skeleton.add_child(follow)   # after head_look: it reads the head where the look left it
