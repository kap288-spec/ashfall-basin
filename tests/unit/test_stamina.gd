extends GutTest

var stamina: Stamina


func before_each() -> void:
	stamina = autofree(Stamina.new())


func test_starts_full() -> void:
	assert_eq(stamina.value, stamina.max_value)


func test_sprinting_drains() -> void:
	assert_true(stamina.update(1.0, true))
	assert_almost_eq(stamina.value, 100.0 - stamina.sprint_drain, 0.001)


func test_refills_only_after_a_rest() -> void:
	stamina.update(1.0, true)
	var after_sprint := stamina.value
	stamina.update(stamina.regen_delay * 0.5, false)
	assert_eq(stamina.value, after_sprint, "no refill during the delay")
	stamina.update(stamina.regen_delay, false)
	assert_gt(stamina.value, after_sprint)


func test_never_exceeds_max() -> void:
	for i in 20:
		stamina.update(1.0, false)
	assert_eq(stamina.value, stamina.max_value)


func test_running_out_locks_sprint_until_recovered() -> void:
	watch_signals(stamina)
	# Sprint for longer than a full bar lasts, whatever the drain rate.
	for i in ceili(stamina.max_value / stamina.sprint_drain) + 1:
		stamina.update(1.0, true)
	assert_true(stamina.is_exhausted)
	assert_signal_emitted(stamina, "exhausted")
	assert_false(stamina.update(0.1, true), "can't sprint while exhausted")
	for i in 5:
		stamina.update(1.0, false)
	assert_false(stamina.is_exhausted)
	assert_signal_emitted(stamina, "recovered")
	assert_gte(stamina.value, stamina.recover_threshold)


func test_try_spend() -> void:
	assert_true(stamina.try_spend(30.0))
	assert_almost_eq(stamina.value, 70.0, 0.001)
	assert_false(stamina.try_spend(80.0), "not enough left")
	assert_almost_eq(stamina.value, 70.0, 0.001, "a failed spend costs nothing")


func test_changed_signal_reports_value() -> void:
	watch_signals(stamina)
	stamina.try_spend(10.0)
	assert_signal_emitted_with_parameters(stamina, "changed", [90.0, 100.0])
