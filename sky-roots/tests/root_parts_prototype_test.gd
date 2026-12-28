extends SceneTree

var roots: Node
var failures := 0


func _initialize() -> void:
	var scene := load("res://scenes/root_system_prototype.tscn") as PackedScene
	roots = scene.instantiate()
	root.add_child(roots)
	call_deferred("_run_checks")


func _run_checks() -> void:
	await process_frame
	# Runs use random zone centres; these checks use the fixed layout.
	roots.call("_use_default_zone_layout")
	var nodes: Array[String] = ["seed", "trunk"]
	roots.set("unlocked_meta_nodes", nodes)
	roots.get("soil_features").clear()
	var zone := Vector2(850.0, 500.0)

	# Each pair is [part, parent index]. Every section sits on the damage zone.
	var alone := _damage([["feeder", 0]], zone)
	_expect(alone > 0.0, "A feeder in a zone should add damage.")
	_expect(_damage([["feeder", 0], ["feeder", 1]], zone) > alone * 2.0, "Feeder chains should add a bonus.")
	var forked := _damage([["fork", 0], ["creeper", 1]], zone) - _damage([["fork", 0]], zone)
	_expect(is_equal_approx(forked, _damage([["creeper", 0]], zone) * 1.5), "Fork children should get 50% more.")
	var via := _damage([["fork", 0], ["mycelium", 1], ["creeper", 2]], zone)
	var via_without := _damage([["fork", 0], ["mycelium", 1]], zone)
	_expect(is_equal_approx(via - via_without, forked), "Mycelium should pass the fork bonus through.")
	var creeper := _damage([["creeper", 0]], zone)
	_expect(is_equal_approx(_damage([["creeper", 0], ["nodule", 1]], zone), creeper * 2.0), "A nodule should double its parent.")
	_expect(_damage([["creeper", 0], ["lightning", 1]], zone) > creeper + _damage([["lightning", 0]], zone), "Lightning should copy its parent.")
	_expect(_damage([["thorn", 0]], zone) == 0.0, "A first thorn has no roots behind it.")
	var path := [["tuber", 0], ["thorn", 1]]
	_expect(is_equal_approx(_damage(path, Vector2(1200.0, 700.0)), 0.25), "Thorn should count roots behind it.")
	_expect(is_equal_approx(_damage(path, zone), 0.125), "Roots in a stat zone should count half for thorn.")
	var bulb_tip := _damage([["bulb", 0]], zone)
	_expect(_damage([["bulb", 0], ["tuber", 1]], zone) < bulb_tip, "A bulb should lose its bonus once extended.")

	_expect(_damage([["sleeper", 0]], zone) == 0.0, "A sleeping bud should add nothing.")
	roots.call("set_sleeper_buds_awake", true)
	_expect(_damage([["sleeper", 0]], zone) > 0.0, "A woken bud should add stats.")
	roots.call("_process", 9.0)
	_expect(_damage([["sleeper", 0]], zone) == 0.0, "A woken bud should sleep again after 8 seconds.")

	_damage([["tuber", 0]], zone)
	_expect(roots.call("get_fertilizer_bonus", 3) == 0 and roots.call("get_fertilizer_bonus", 4) == 1, "Tubers pay from floor 4.")
	var saved_soil_options: Dictionary = roots.get("soil_options_enabled").duplicate()
	roots.set("soil_options_enabled", {"rocks": true, "loam": true, "mulch": false})
	_expect(
		roots.call("get_soil_fertilizer_bonus", 2) == 0 and roots.call("get_soil_fertilizer_bonus", 3) == 2,
		"Rocks and loam should pay fertilizer from floor 3."
	)
	roots.set("soil_options_enabled", {"rocks": false, "loam": false, "mulch": true})
	_expect(roots.call("get_soil_fertilizer_bonus", 6) == 0, "Mulch should not pay fertilizer.")
	roots.set("soil_options_enabled", saved_soil_options)

	var graft_alone := _damage([["graft", 0]], zone)
	var joined := _damage([["creeper", 0], ["graft", 0]], zone)
	_expect(is_equal_approx(joined, creeper * 1.5 + graft_alone), "A graft touching another branch should boost it.")

	var features: Array = roots.get("soil_features")
	features.append({"id": "loam", "position": zone, "radius": 80.0})
	roots.get("soil_options_enabled")["loam"] = true
	_expect(_damage([["creeper", 0]], zone) == 0.0, "Loam should block stats.")
	_expect(_damage([["bend", 0], ["creeper", 1]], zone) > 0.0, "The root after a bend should ignore loam.")
	_damage([["sponge", 0]], zone)
	roots.call("_absorb_loam", roots.get("sections")[1])
	_expect(features.is_empty(), "A sponge should remove loam it touches.")

	_place([], zone)
	var base_totals: Dictionary = roots.call("_calculate_stat_totals")
	_place([["briar", 0]], Vector2(1200.0, 700.0))
	var briar_totals: Dictionary = roots.call("_calculate_stat_totals")
	_expect(
		is_equal_approx(briar_totals["DAMAGE"] - base_totals["DAMAGE"], 1.0)
		and is_equal_approx(briar_totals["HEALTH"] - base_totals["HEALTH"], -0.5),
		"A briar should add 1 Damage and lose 0.5 Health outside zones."
	)

	roots.call("set_floors_survived", 0)
	var crescent_young := _damage([["crescent", 0]], zone)
	roots.call("set_floors_survived", 5)
	var crescent_grown := _damage([["crescent", 0]], zone)
	roots.call("set_floors_survived", 0)
	_expect(is_equal_approx(crescent_grown, crescent_young * 1.3), "A crescent should wax 30% over five floors.")

	_expect(is_equal_approx(_damage([["icicle", 0]], zone), creeper * 1.3), "A lone icicle should get 30% more.")
	var icicle_crowded := _damage([["icicle", 0], ["creeper", 0]], zone) - _damage([["creeper", 0]], zone)
	_expect(is_equal_approx(icicle_crowded, creeper), "An icicle with a close branch should get no bonus.")

	_expect(is_equal_approx(_damage([["puffball", 0]], zone), creeper * 0.8), "A lone puffball should get 20% less.")
	_expect(
		is_equal_approx(_damage([["puffball", 0], ["puffball", 0]], zone), creeper * 2.4),
		"Two puffballs should each get 20% more."
	)

	_place([["thorn", 0], ["mycelium", 1], ["briar", 2], ["creeper", 3]], zone)
	_expect(roots.call("count_families")["bramble"] == 3, "Mycelium should link brambles into one family.")
	_place([["thorn", 0], ["briar", 0]], zone)
	_expect(roots.call("count_families")["bramble"] == 1, "Separate brambles should count as one each.")

	_check_wild_roots(zone, creeper)
	_check_wild_families(zone)
	_check_offers(zone)

	if failures == 0:
		print("Root part checks passed.")
	quit(mini(failures, 1))


# Tide and the roots of the Flytrap and Dandelion families.
func _check_wild_roots(zone: Vector2, creeper: float) -> void:
	var tide: Array[float] = []
	for floors in range(3):
		roots.call("set_floors_survived", floors)
		tide.append(_damage([["tide", 0]], zone) / creeper)
	roots.call("set_floors_survived", 0)
	_expect(
		is_equal_approx(tide[0], 1.4) and is_equal_approx(tide[1], 0.9) and is_equal_approx(tide[2], 1.4),
		"A tide should be high on the floor it is planted, low on the next, then high again."
	)

	_expect(is_equal_approx(_damage([["sundew", 0]], zone), creeper), "A lone sundew should get no bonus.")
	var crowd := [["creeper", 0], ["creeper", 0], ["creeper", 0], ["creeper", 0]]
	for close in [1, 4]:
		var others := _damage(crowd.slice(0, close), zone)
		var sundew := _damage(crowd.slice(0, close) + [["sundew", 0]], zone) - others
		_expect(
			is_equal_approx(sundew, creeper * (1.0 + minf(0.15 * close, 0.45))),
			"A sundew should get 15%% per close branch, up to 45%% (%d close)." % close
		)

	var one_end := _damage([["snapjaw", 0], ["thorn", 1]], zone) - _damage([["tuber", 0], ["thorn", 1]], zone)
	_expect(is_equal_approx(one_end, creeper), "A snapjaw with one free end should get no bonus.")
	_place([["snapjaw", 0], ["tuber", 1]], zone)
	roots.get("sections")[1]["port_children"][1].append(2)
	_expect(
		is_equal_approx(roots.call("_calculate_stat_totals")["DAMAGE"], creeper * 1.4),
		"A snapjaw with both ends used should get 40% more."
	)

	for length in [1, 7]:
		var chain := []
		for index in range(length):
			chain.append(["tuber", index])
		var pitcher := _damage(chain + [["pitcher", length]], zone)
		_expect(
			is_equal_approx(pitcher, creeper * (1.0 + minf(0.1 * length, 0.5))),
			"A pitcher should get 10%% per root behind it, up to 50%% (%d behind)." % length
		)

	_expect(is_equal_approx(_damage([["bladder", 0]], zone), creeper), "An empty bladder should get no bonus.")
	for _bug in range(5):
		roots.call("count_beaten_bug")
	_expect(is_equal_approx(_damage([["bladder", 0]], zone), creeper * 1.1), "Five bugs should fill a bladder by 10%.")
	for _bug in range(40):
		roots.call("count_beaten_bug")
	_expect(is_equal_approx(_damage([["bladder", 0]], zone), creeper * 1.3), "A full bladder should give 30%.")
	roots.call("set_floors_survived", 1)
	_expect(is_equal_approx(_damage([["bladder", 0]], zone), creeper), "A bladder should empty on the next floor.")
	roots.call("set_floors_survived", 0)

	_expect(is_equal_approx(_damage([["runner", 0]], zone), creeper * 0.6), "A runner should give 40% less.")
	_expect(is_equal_approx(_damage([["clock", 0]], zone), creeper * 0.5), "A clock should give half.")
	var longest := 0.0
	var parts: Dictionary = roots.get_script().get_script_constant_map()["ROOT_PARTS"]
	for part_id: String in parts:
		if part_id != "runner":
			for port: Vector2 in parts[part_id]["ports"]:
				longest = maxf(longest, port.length())
	_expect(parts["runner"]["ports"][0].length() > longest, "The runner should be the longest root.")

	# Three tubers on separate branches are enough: they are planted, not joined.
	var tubers := [["tuber", 0], ["tuber", 0], ["tuber", 0]]
	var briars := [["thorn", 0], ["thorn", 0], ["thorn", 0]]
	_expect(is_equal_approx(_damage(tubers.slice(0, 2) + [["stray", 0]], zone), creeper), "Two roots of a family are too few for a stray.")
	_expect(is_equal_approx(_damage(tubers + [["stray", 0]], zone), creeper * 1.15), "A stray should get 15% for one family.")
	_expect(is_equal_approx(_damage(tubers + briars + [["stray", 0]], zone), creeper * 1.3), "A stray should get 30% for two families.")


func _check_wild_families(zone: Vector2) -> void:
	# Two brambles, a chimera and two hoarfrosts: both families get to three.
	_place([["thorn", 0], ["briar", 1], ["chimera", 2], ["taproot", 3], ["bend", 4]], zone)
	var counts: Dictionary = roots.call("count_families")
	_expect(
		counts["bramble"] == 3 and counts["hoarfrost"] == 3 and counts["dandelion"] == 1,
		"A chimera should count for its parent's family, its child's and its own."
	)
	_place([["thorn", 0], ["briar", 1], ["chimera", 2]], zone)
	counts = roots.call("count_families")
	_expect(counts["bramble"] == 3 and counts["hoarfrost"] == 0, "A chimera without a child should count for its parent.")
	_place([["thorn", 0], ["chimera", 1], ["briar", 2]], zone)
	_expect(roots.call("count_families")["bramble"] == 3, "A chimera should join two groups of the same family.")
	_place([["thorn", 0], ["chimera", 1], ["taproot", 2], ["puffball", 2]], zone)
	counts = roots.call("count_families")
	_expect(counts["hoarfrost"] == 2 and counts["fairy_ring"] == 1, "Only the first child should count for a chimera.")
	_place([["chimera", 0]], zone)
	_expect(roots.call("count_families")["dandelion"] == 1, "A chimera on the origin should still count for itself.")
	_place([["pitcher", 0], ["bladder", 0], ["sundew", 2], ["snapjaw", 3]], zone)
	_expect(roots.call("count_families")["flytrap"] == 3, "Joined flytraps should count together.")


# Once a family gives a gift its roots are offered more often, the largest family's most.
func _check_offers(zone: Vector2) -> void:
	seed(4)
	var nodes: Array[String] = ["seed", "trunk", "crossbreeding", "quiet_instinct", "restless_growth"]
	roots.set("unlocked_meta_nodes", nodes)
	_place([["thorn", 0], ["briar", 1]], zone)
	var before := _offer_shares()
	_expect(absf(before["bramble"] - before["fairy_ring"]) < 0.06, "Without a gift every family should be offered alike.")
	_place([
		["thorn", 0], ["briar", 1], ["fork", 2], ["creeper", 3],
		["taproot", 0], ["bend", 5], ["icicle", 6]
	], zone)
	var after := _offer_shares()
	_expect(
		after["bramble"] > after["hoarfrost"] + 0.03 and after["hoarfrost"] > after["fairy_ring"] + 0.05,
		"The largest family should be offered most, then other families with a gift: %s" % after
	)
	print("Offers with a root of the family: ", before["bramble"], " before, ", after["bramble"], " as the largest family")


# The share of level-ups that offer at least one root of each family.
func _offer_shares() -> Dictionary:
	roots.set("family_state", 0)
	roots.set("known_stat_state", 1)
	roots.call("_update_family_counts")
	var shares := {}
	var rolls := 4000
	for _roll in range(rolls):
		var seen := {}
		for option: Dictionary in roots.call("roll_part_options", 3):
			seen[option["family"]] = true
		for family: String in seen:
			shares[family] = float(shares.get(family, 0.0)) + 1.0 / rolls
	return shares


func _damage(layout: Array, center: Vector2) -> float:
	_place(layout, center)
	return roots.call("_calculate_stat_totals")["DAMAGE"]


func _place(layout: Array, center: Vector2) -> void:
	var sections: Array = roots.get("sections")
	sections.resize(1)
	sections[0]["port_children"] = [[]]
	for entry in layout:
		var definition: Dictionary = roots.get_script().get_script_constant_map()["ROOT_PARTS"][entry[0]]
		var section := {
			"part_id": entry[0], "position": Vector2.ZERO, "rotation": 0.0, "flip": false,
			"parent_index": entry[1], "port_children": []
		}
		for _port in definition["ports"]:
			section["port_children"].append([])
		section["position"] = center - (roots.call("_section_center", section) as Vector2)
		sections[entry[1]]["port_children"][0].append(sections.size())
		sections.append(section)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
