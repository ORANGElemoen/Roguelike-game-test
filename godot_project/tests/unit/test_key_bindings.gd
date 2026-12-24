extends "res://tests/test_case.gd"
## Key rebinding (KeyBindings): binding, swapping, freeing the old key,
## fixed keys, labels for hints, and saving.


func _clean() -> void:
	KeyBindings.reset_all()


func test_standard_keys_pass_through() -> void:
	_clean()
	assert_false(KeyBindings.has_custom())
	for a in KeyBindings.ACTIONS:
		assert_eq(KeyBindings.translate(a[2]), a[2], "%s plays as itself" % a[1])
	assert_eq(KeyBindings.label(KEY_D), "D")
	assert_eq(KeyBindings.label(KEY_SPACE), "Space")


func test_bind_moves_and_frees_the_old_key() -> void:
	_clean()
	assert_true(KeyBindings.bind(&"deck", KEY_G))
	assert_eq(KeyBindings.translate(KEY_G), KEY_D, "G plays back as D")
	assert_eq(KeyBindings.translate(KEY_D), KEY_NONE, "D does nothing now")
	assert_eq(KeyBindings.label(KEY_D), "G", "hints name G")
	_clean()


func test_taking_anothers_key_swaps() -> void:
	_clean()
	assert_true(KeyBindings.bind(&"deck", KEY_S))
	assert_eq(KeyBindings.key_for(&"deck"), KEY_S)
	assert_eq(KeyBindings.key_for(&"safer"), KEY_D, "the safer route takes D")
	assert_eq(KeyBindings.translate(KEY_S), KEY_D, "S opens the deck")
	assert_eq(KeyBindings.translate(KEY_D), KEY_S, "D takes the safer route")
	KeyBindings.reset(&"deck")
	assert_eq(KeyBindings.key_for(&"deck"), KEY_D)
	assert_eq(KeyBindings.key_for(&"safer"), KEY_S, "resetting one puts the swap back")
	assert_false(KeyBindings.has_custom())


func test_fixed_keys_are_refused() -> void:
	_clean()
	for k in [KEY_ENTER, KEY_ESCAPE, KEY_UP, KEY_1, KEY_F3, KEY_TAB]:
		assert_false(KeyBindings.bind(&"deck", k), "%s stays for menus" % OS.get_keycode_string(k))
	assert_eq(KeyBindings.key_for(&"deck"), KEY_D)


func test_bindings_save_and_load() -> void:
	_clean()
	KeyBindings.bind(&"card_1", KEY_A)
	var cfg := ConfigFile.new()
	KeyBindings.save_to(cfg)
	_clean()
	assert_eq(KeyBindings.key_for(&"card_1"), KEY_Q)
	KeyBindings.load_from(cfg)
	assert_eq(KeyBindings.key_for(&"card_1"), KEY_A, "loaded back")
	assert_eq(KeyBindings.label(KEY_Q), "A")
	var bad := ConfigFile.new()
	bad.set_value("keys", "deck", KEY_ESCAPE)
	KeyBindings.load_from(bad)
	assert_eq(KeyBindings.key_for(&"deck"), KEY_D, "a fixed key in the file is ignored")
	_clean()


func test_every_action_has_its_own_standard_key() -> void:
	var seen := {}
	for a in KeyBindings.ACTIONS:
		assert_false(seen.has(a[2]), "%s's key is its own" % a[1])
		assert_false(KeyBindings.is_fixed(a[2]), "%s isn't a fixed key" % a[1])
		seen[a[2]] = true
