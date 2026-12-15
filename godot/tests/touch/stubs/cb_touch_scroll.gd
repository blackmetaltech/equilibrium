class_name CbTouchScroll
extends Node
## Stub of core's first touch scroller: only what EqTouchScroll builds on (the fields, the node hook and the two helpers).
const THRESH := 14.0
var _cands: Array = []
var _start := Vector2.ZERO
var _dragging := false
var _acc := Vector2.ZERO
func _ready() -> void: get_tree().node_added.connect(_added)
func _added(_n: Node) -> void: pass
func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer: return true
		p = p.get_parent()
	return false
func _covered(_sc: Control, _p: Vector2) -> bool: return false
func _top_at(_p: Vector2) -> String: return ""
