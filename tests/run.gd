extends SceneTree
# Test runner: godot --no-window --path <repo> -s res://tests/run.gd
# Each tests/test_*.gd extends Reference and has test_* methods taking `t`.

const TEST_FILES = [
	"res://tests/test_cells.gd",
	"res://tests/test_numbering.gd",
	"res://tests/test_overlay.gd",
	"res://tests/test_store.gd",
	"res://tests/test_main.gd",
	"res://tests/test_player.gd",
]


class T:
	var failures = []
	var count = 0

	func eq(got, want, label):
		count += 1
		if typeof(got) != typeof(want) or got != want:
			failures.append("%s (got %s, want %s)" % [label, str(got), str(want)])

	func ok(cond, label):
		count += 1
		if not cond:
			failures.append("%s (got false, want true)" % label)


# Not _init: main.gd needs the autoload and the tree's root.
func _initialize():
	var passed = 0
	var failed = 0
	for path in TEST_FILES:
		var script = load(path)
		if script == null:
			print("FAIL %s: could not load" % path)
			failed += 1
			continue
		var inst = script.new()
		if inst == null:
			print("FAIL %s: could not instance" % path)
			failed += 1
			continue
		var ran = 0
		for m in inst.get_method_list():
			var name = m["name"]
			if not name.begins_with("test_"):
				continue
			ran += 1
			var t = T.new()
			inst.call(name, t)
			if t.count == 0:
				t.failures.append("no assertions")
			if t.failures.empty():
				print("PASS " + name)
				passed += 1
			else:
				for f in t.failures:
					print("FAIL %s: %s" % [name, f])
				failed += 1
		if ran == 0:
			print("FAIL %s: no test_ methods found" % path)
			failed += 1
	print("RESULT pass=%d fail=%d" % [passed, failed])
	OS.set_exit_code(1 if failed > 0 else 0)
	quit()
