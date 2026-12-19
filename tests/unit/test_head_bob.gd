extends GutTest


func test_head_is_lowest_at_each_footfall() -> void:
	for step in [0.0, 1.0, 2.0, 7.0]:
		var at_footfall := HeadBob.gait(step).y
		assert_lt(at_footfall, HeadBob.gait(step + 0.25).y)
		assert_lt(at_footfall, HeadBob.gait(step - 0.25).y)


func test_rise_is_continuous_across_footfalls() -> void:
	assert_almost_eq(HeadBob.gait(0.9999).y, HeadBob.gait(1.0).y, 0.001)


func test_rise_averages_to_zero() -> void:
	var total := 0.0
	for i in 1000:
		total += HeadBob.gait(i / 1000.0).y
	assert_almost_eq(total / 1000.0, 0.0, 0.001, "the camera stays at eye height on average")


func test_weight_shifts_to_alternate_sides() -> void:
	assert_gt(HeadBob.gait(0.5).x, 0.9)
	assert_lt(HeadBob.gait(1.5).x, -0.9)
