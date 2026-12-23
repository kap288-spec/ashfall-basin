extends GutTest
## Join codes (JoinCode): they round-trip an address and port, forgive how
## they're typed, catch most typing mistakes and don't look alike for
## neighbouring addresses. Also the router helper (RouterPort, with a stand-in
## router), joining by code, the host's codes in the lobby and pause menu, and
## that neither menu offers to start on a later day.

const CoopLobby := preload("res://scenes/ui/coop_lobby.gd")
const MainMenuScene := preload("res://scenes/ui/main_menu.tscn")
const TEST_PORT := 24693

var _saved_port: int


func before_each() -> void:
	_saved_port = Coop.port


func after_each() -> void:
	Coop.leave()
	Coop.port = _saved_port
	Coop.last_reason = ""


func test_codes_round_trip_addresses_and_ports() -> void:
	for address in ["192.168.68.87", "10.0.0.5", "172.20.10.2", "100.101.102.103", "0.0.0.0",
			"255.255.255.255", "127.0.0.1", "203.0.113.9"]:
		for port in [JoinCode.BASE_PORT, JoinCode.BASE_PORT + 1, JoinCode.BASE_PORT + 15]:
			var code := JoinCode.encode(address, port)
			assert_eq(code.length(), 9, "%s:%d gives a code like K7F2-9QXA" % [address, port])
			assert_eq(code[4], "-")
			assert_eq(JoinCode.decode(code), [address, port], "%s:%d comes back from %s" % [address, port, code])
	assert_eq(Coop.PORT, JoinCode.BASE_PORT, "codes start from the co-op port")


func test_codes_only_hold_ipv4_and_nearby_ports() -> void:
	assert_eq(JoinCode.encode("192.168.1.20", JoinCode.BASE_PORT + 16), "")
	assert_eq(JoinCode.encode("192.168.1.20", JoinCode.BASE_PORT - 1), "")
	assert_eq(JoinCode.encode("fe80::1", JoinCode.BASE_PORT), "")
	assert_eq(JoinCode.encode("my-laptop.local", JoinCode.BASE_PORT), "")
	assert_eq(JoinCode.encode("192.168.1.300", JoinCode.BASE_PORT), "")
	assert_eq(Coop.code_for("fe80::1"), "fe80::1:%d" % Coop.port, "without a code, the address itself")


func test_codes_forgive_how_they_are_typed() -> void:
	var code := JoinCode.encode("192.168.1.20", JoinCode.BASE_PORT)
	var want := ["192.168.1.20", JoinCode.BASE_PORT]
	assert_eq(JoinCode.decode(code.to_lower()), want, "lower case")
	assert_eq(JoinCode.decode(code.replace("-", "")), want, "no dash")
	assert_eq(JoinCode.decode("  " + code.left(4) + " " + code.right(4) + " "), want, "spaces")
	# Find a code with a 0 or a 1 in it, and type it with O, I or L.
	for i in 200:
		var c := JoinCode.encode("10.0.%d.%d" % [i / 250, i % 250], JoinCode.BASE_PORT)
		if c.contains("0") or c.contains("1"):
			var typed := c.replace("0", "O").replace("1", "l")
			assert_eq(JoinCode.decode(typed), JoinCode.decode(c), "%s typed as %s" % [c, typed])
			return
	fail_test("no code with a 0 or 1 in 200 tries")


func test_most_typing_mistakes_are_caught() -> void:
	var code := JoinCode.encode("192.168.68.87", JoinCode.BASE_PORT).replace("-", "")
	var wrong := 0
	var caught := 0
	for i in code.length():
		for ch in JoinCode.ALPHABET:
			if ch == code[i]:
				continue
			wrong += 1
			var typo := code.left(i) + ch + code.substr(i + 1)
			if JoinCode.decode(typo).is_empty():
				caught += 1
	assert_gt(float(caught) / wrong, 0.85, "%d of %d one-letter mistakes caught" % [caught, wrong])
	var swapped := code[1] + code[0] + code.substr(2)
	if swapped != code:
		assert_ne(JoinCode.decode(swapped), JoinCode.decode(code), "swapping two letters doesn't give the same game")


func test_neighbouring_addresses_give_different_looking_codes() -> void:
	var a := JoinCode.encode("192.168.1.20", JoinCode.BASE_PORT)
	var b := JoinCode.encode("192.168.1.21", JoinCode.BASE_PORT)
	var same := 0
	for i in a.length():
		if a[i] == b[i]:
			same += 1
	assert_lt(same, 6, "%s and %s share only a few letters" % [a, b])


func test_what_looks_like_a_code() -> void:
	assert_true(JoinCode.looks_like_code("K7F2-9QXA"))
	assert_true(JoinCode.looks_like_code("k7f29qxa"))
	assert_false(JoinCode.looks_like_code("192.168.1.20"))
	assert_false(JoinCode.looks_like_code("host:24680"))
	assert_false(JoinCode.looks_like_code("localhost"))
	assert_false(JoinCode.looks_like_code("K7F2-9QX"))
	assert_false(JoinCode.looks_like_code("UUUU-UUUU"), "U isn't a code letter")


func test_kinds_of_address() -> void:
	assert_true(JoinCode.is_tailscale("100.101.102.103"))
	assert_false(JoinCode.is_tailscale("100.128.0.1"))
	for a in ["10.1.2.3", "172.16.0.1", "172.31.255.255", "192.168.0.1", "100.64.0.1"]:
		assert_true(JoinCode.is_private(a), a)
	for a in ["172.32.0.1", "8.8.8.8", "203.0.113.9"]:
		assert_false(JoinCode.is_private(a), a)
	for a in JoinCode.home_addresses():
		assert_false(a.begins_with("127.") or a.begins_with("169.254.") or JoinCode.is_tailscale(a), a)


func test_joining_with_a_bad_code_says_so() -> void:
	var code := JoinCode.encode("127.0.0.1", JoinCode.BASE_PORT).replace("-", "")
	var typo := ""
	for ch in JoinCode.ALPHABET:
		var t := ch + code.substr(1)
		if t != code and JoinCode.decode(t).is_empty():
			typo = t
			break
	assert_eq(Coop.join(typo, "Sam"), ERR_INVALID_DATA)
	assert_false(Coop.is_joining(), "nothing is tried with a bad code")


func test_joining_with_a_code_reaches_its_address() -> void:
	Coop.port = TEST_PORT
	assert_eq(Coop.host("Cal"), OK, "hosting on the test port")
	var code := Coop.code_for("127.0.0.1")
	var host_peer := multiplayer.multiplayer_peer
	assert_true(Coop.is_host())
	Coop.leave()
	assert_ne(multiplayer.multiplayer_peer, host_peer)
	assert_eq(Coop.join(code, "Sam"), OK)
	assert_true(Coop.is_joining(), "trying the address in the code")


func test_router_helper_reports_and_closes() -> void:
	var router := RouterPort.new(func(port: int) -> Dictionary:
		return {"address": "203.0.113.9"} if port == TEST_PORT else {"problem": "refused"})
	watch_signals(router)
	router.open(TEST_PORT)
	assert_true(router.busy())
	await wait_for_signal(router.finished, 3.0)
	assert_signal_emitted_with_parameters(router, "finished", ["203.0.113.9", ""])
	assert_false(router.busy())
	assert_eq(router.address, "203.0.113.9")
	router.close()
	assert_eq(router.address, "", "closed: no internet address")
	router.open(TEST_PORT + 1)
	await wait_for_signal(router.finished, 3.0)
	assert_eq(router.problem, "refused")
	assert_eq(router.address, "")


func test_closing_while_the_router_thinks_drops_the_answer() -> void:
	var router := RouterPort.new(func(_port: int) -> Dictionary:
		OS.delay_msec(200)
		return {"address": "203.0.113.9"})
	watch_signals(router)
	router.open(TEST_PORT)
	router.close()
	await wait_seconds(0.5)
	assert_signal_not_emitted(router, "finished")
	assert_false(router.busy())
	assert_eq(router.address, "")
	router.shut_down()


func test_every_router_problem_has_advice() -> void:
	assert_eq(CoopLobby.router_problem_text(""), "")
	for problem in ["no_router", "shared_address", "refused"]:
		assert_string_contains(CoopLobby.router_problem_text(problem), "Tailscale")


func test_pause_menu_shows_one_home_code_then_the_others() -> void:
	var codes: Array[Dictionary] = [
		{"kind": "home", "code": "AAAA-AAAA"}, {"kind": "home", "code": "BBBB-BBBB"},
		{"kind": "tailscale", "code": "CCCC-CCCC"}, {"kind": "internet", "code": "DDDD-DDDD"}]
	var text := PauseMenu.codes_text(codes)
	assert_string_contains(text, "AAAA-AAAA")
	assert_false(text.contains("BBBB-BBBB"), "only the best Wi-Fi code")
	assert_string_contains(text, "CCCC-CCCC")
	assert_string_contains(text, "DDDD-DDDD")
	assert_eq(PauseMenu.codes_text([] as Array[Dictionary]), "", "solo: nothing shown")


func test_host_lobby_shows_codes_and_no_later_days() -> void:
	Coop.port = TEST_PORT
	var lobby := CoopLobby.new()
	lobby.setup(func() -> bool: return true)
	add_child_autofree(lobby)
	assert_eq(Coop.host("Cal"), OK)
	lobby.refresh()
	assert_true(lobby.start_choice.visible, "new or continue")
	assert_eq(lobby.start_choice.item_count, 2)
	for i in lobby.start_choice.item_count:
		var meta: Array = lobby.start_choice.get_item_metadata(i)
		assert_true(str(meta[0]) in ["new", "continue"], "no later-day starts: %s" % [meta])
	var shown := lobby.find_children("Code", "Label", true, false)
	assert_gt(shown.size(), 0, "a join code is shown")
	assert_eq(JoinCode.decode((shown[0] as Label).text)[1], TEST_PORT, "for this game's port")
	lobby.setup(func() -> bool: return false)
	lobby.refresh()
	assert_false(lobby.start_choice.visible, "only a new game: no list")


func test_main_menu_has_no_chapters() -> void:
	var menu := MainMenuScene.instantiate()
	add_child_autofree(menu)
	for b: Button in menu.find_children("*", "Button", true, false):
		assert_false(b.text.to_lower().contains("chapter"), "no %s button" % b.text)
