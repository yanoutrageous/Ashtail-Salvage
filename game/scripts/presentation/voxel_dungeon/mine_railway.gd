extends RefCounted
## Baked by tools/railway/build_railway.gd. Keep the meshes off the menu's preload path.
const SETS := "res://assets/voxel/railway/"
const WHEEL_RADIUS := 0.26
const PORTAL_Z := -16.12
const BAY := 3.1
const DECK_Y := 0.51
const CART_LAMP := Vector3(0.59, 0.889, -1.193)


static func wall_lamp(side: int) -> Vector3:
	return Vector3(side * 2.14, 2.42, 0.19)


static func gallery_lamp(index: int) -> Vector3:
	return Vector3(-5.48, 2.68, index * 4.9 - 0.25)


func build_railway(parent: Node3D) -> void:
	parent.add_child((load(SETS + "railway.scn") as PackedScene).instantiate())


func hoist(parent: Node3D) -> Node3D:
	return parent.get_node("Railway/Hoist")


func build_cart(parent: Node3D) -> void:
	parent.add_child((load(SETS + "cart.scn") as PackedScene).instantiate())
