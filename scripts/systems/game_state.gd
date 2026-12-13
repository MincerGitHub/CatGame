extends Node

const OBJECTIVE_KEYS := ["mouse", "cable", "repair", "bell"]

var match_active := false
var return_reason := ""
var completed := {}
var carrying_mouse := false
var has_server_key := false
var server_unlocked := false

func reset_match() -> void:
	completed.clear()
	carrying_mouse = false
	has_server_key = false
	server_unlocked = false
	match_active = false
	return_reason = ""

func begin_match() -> void:
	reset_match()
	match_active = true

func complete_objective(key: String) -> void:
	if key in OBJECTIVE_KEYS:
		completed[key] = true

func all_objectives_completed() -> bool:
	for key in OBJECTIVE_KEYS:
		if not completed.has(key):
			return false
	return true

func finish_match(reason: String) -> void:
	match_active = false
	return_reason = reason

func leave_classroom() -> void:
	return_reason = "中途返回"
