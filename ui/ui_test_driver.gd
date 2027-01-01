class_name UiTestDriver
extends RefCounted

## Unified UI test seam resolving interactive controls across both native Godot
## Control trees (by Node.name, meta("ui_id"), or accessibility_name) and legacy
## immediate-mode JourneyPlayer hit lists during incremental screen migration.

static func find_control(root: Node, id: String) -> Control:
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is Control:
			var ctrl := current as Control
			if ctrl.is_visible_in_tree():
				if ctrl.has_meta(&"ui_id") and str(ctrl.get_meta(&"ui_id")) == id:
					return ctrl
				if String(ctrl.name) == id:
					return ctrl
		for i in range(current.get_child_count() - 1, -1, -1):
			stack.append(current.get_child(i))
	return null

static func find_rect(root: Node, id: String) -> Rect2:
	var ctrl := find_control(root, id)
	if ctrl != null:
		return ctrl.get_global_rect()
	var hits_var: Variant = root.get("hits")
	if hits_var is Array and root is Control:
		var xform: Transform2D = (root as Control).get_global_transform()
		for hit: Dictionary in hits_var:
			if hit.get("id", "") == id:
				return xform * (hit.rect as Rect2)
	return Rect2()

static func list_action_ids(root: Node) -> PackedStringArray:
	var ids := PackedStringArray()
	var seen := {}
	if root != null:
		var stack: Array[Node] = [root]
		while not stack.is_empty():
			var current: Node = stack.pop_back()
			if current is Control:
				var ctrl := current as Control
				if ctrl.is_visible_in_tree() and ctrl.has_meta(&"ui_id"):
					var uid := str(ctrl.get_meta(&"ui_id"))
					if not seen.has(uid):
						seen[uid] = true
						ids.append(uid)
			for i in range(current.get_child_count() - 1, -1, -1):
				stack.append(current.get_child(i))
		var hits_var: Variant = root.get("hits")
		if hits_var is Array:
			for hit: Dictionary in hits_var:
				var hid := str(hit.get("id", ""))
				if not hid.is_empty() and not seen.has(hid):
					seen[hid] = true
					ids.append(hid)
	return ids

static func press(tree: SceneTree, root: Node, id: String) -> bool:
	var ctrl := find_control(root, id)
	if ctrl is BaseButton:
		var btn := ctrl as BaseButton
		if btn.disabled:
			return false
		btn.pressed.emit()
		return true
	var rect := find_rect(root, id)
	if not rect.has_area():
		return false
	var point := rect.get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	tree.root.push_input(motion, true)
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = point
		ev.global_position = point
		ev.pressed = down
		tree.root.push_input(ev, true)
	return true

static func check_accessible_controls(root: Node) -> PackedStringArray:
	var issues := PackedStringArray()
	if root == null:
		return issues
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is BaseButton:
			var btn := current as BaseButton
			if btn.is_visible_in_tree():
				var text_val := ""
				if btn is Button:
					text_val = (btn as Button).text.strip_edges()
				if btn.accessibility_name.strip_edges().is_empty() and text_val.is_empty():
					issues.append("Unlabeled visible BaseButton: " + String(btn.name))
		for child: Node in current.get_children():
			stack.append(child)
	return issues
