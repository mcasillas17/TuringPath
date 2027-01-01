extends RefCounted

const Catalog := preload("res://core/catalog.gd")
const Designs := preload("res://core/designs.gd")

const STAT_KEYS := ["balls", "dig", "pen", "hoop"]
const MAX_DISPLAY_NAME := 18
const MAX_DAILY_MOVES := 200

static func generate_uuid_v4() -> String:
	var crypto := Crypto.new()
	var bytes := crypto.generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [
		hex.substr(0, 8),
		hex.substr(8, 4),
		hex.substr(12, 4),
		hex.substr(16, 4),
		hex.substr(20, 12),
	]

static func ensure_device_id(sync_state: Dictionary) -> String:
	var existing: Variant = sync_state.get("device_id", "")
	if existing is String and not existing.is_empty():
		return existing
	var fresh := generate_uuid_v4()
	sync_state["device_id"] = fresh
	return fresh

static func is_campaign_win_key(key: String, max_slots: int = 840) -> bool:
	if key.get_slice_count(":") != 2:
		return false
	var slot_text := key.get_slice(":", 0)
	var digest := key.get_slice(":", 1)
	if not slot_text.is_valid_int() or str(slot_text.to_int()) != slot_text:
		return false
	var slot := slot_text.to_int()
	return slot >= 1 and slot <= max_slots and digest.length() == 64 and digest.is_valid_hex_number(false)

static func is_valid_iso_date(day: String) -> bool:
	if day.length() != 10 or day[4] != "-" or day[7] != "-":
		return false
	var y := day.substr(0, 4)
	var m := day.substr(5, 2)
	var d := day.substr(8, 2)
	if not (y.is_valid_int() and m.is_valid_int() and d.is_valid_int()):
		return false
	var mi := m.to_int()
	var di := d.to_int()
	return mi >= 1 and mi <= 12 and di >= 1 and di <= 31

## Fold any new local [stats] increments into this device's monotonic G-Counter
## bucket before syncing so replays and Daily Walks never double-count across
## devices and historical offline totals migrate cleanly on first sign-in.
static func reconcile_local_device_stats(profile: ConfigFile, sync_state: Dictionary) -> Dictionary:
	var device_id := ensure_device_id(sync_state)
	var device_stats: Dictionary = sync_state.get("device_stats", {}).duplicate(true)
	var last_totals: Dictionary = sync_state.get("last_stat_totals", {})
	var mine: Dictionary = device_stats.get(device_id, {"balls": 0, "dig": 0, "pen": 0, "hoop": 0}).duplicate()
	var current_totals := {}
	for key: String in STAT_KEYS:
		var observed := maxi(0, int(profile.get_value("stats", key, 0)))
		var prev_total := maxi(0, int(last_totals.get(key, 0)))
		var delta := maxi(0, observed - prev_total)
		mine[key] = maxi(0, int(mine.get(key, 0))) + delta
		current_totals[key] = observed
	device_stats[device_id] = mine
	sync_state["device_stats"] = device_stats
	sync_state["last_stat_totals"] = total_stats(device_stats)
	return device_stats

static func total_stats(device_stats: Dictionary) -> Dictionary:
	var totals := {"balls": 0, "dig": 0, "pen": 0, "hoop": 0}
	for dev_id: Variant in device_stats:
		var bucket: Variant = device_stats[dev_id]
		if not (bucket is Dictionary):
			continue
		for key: String in STAT_KEYS:
			totals[key] = int(totals[key]) + maxi(0, int(bucket.get(key, 0)))
	return totals

static func build_local_snapshot(book: Designs, profile: ConfigFile, sync_state: Dictionary) -> Dictionary:
	var max_slots := book.originals.size()
	var completed: Array[String] = []
	for key: String in book.campaign_wins():
		if is_campaign_win_key(key, max_slots):
			completed.append(key)
	completed.sort()

	var daily := {}
	if profile.has_section("daily"):
		for day_key: String in profile.get_section_keys("daily"):
			var turns := int(profile.get_value("daily", day_key, 0))
			if is_valid_iso_date(day_key) and turns > 0 and turns <= MAX_DAILY_MOVES:
				daily[day_key] = turns

	var discoveries := {}
	if profile.has_section("discoveries"):
		for place_key: String in profile.get_section_keys("discoveries"):
			if Catalog.PLACES.has(place_key):
				discoveries[place_key] = clampi(int(profile.get_value("discoveries", place_key, 0)), 0, 2)

	var memories := {}
	if profile.has_section("memories"):
		for place_key: String in profile.get_section_keys("memories"):
			if not Catalog.PLACES.has(place_key):
				continue
			var entry: Variant = profile.get_value("memories", place_key, {})
			if not (entry is Dictionary):
				continue
			var walk_num := int(entry.get("walk", 0))
			var style := str(entry.get("style", "home"))
			if walk_num < 1 or walk_num > max_slots:
				continue
			if not Designs.BANDANAS.has(style):
				style = "home"
			memories[place_key] = {
				"walk": walk_num,
				"style": style,
				"recorded_at": maxi(0, int(profile.get_value("memory_times", place_key, entry.get("recorded_at", 0)))),
			}

	var device_stats := reconcile_local_device_stats(profile, sync_state)

	var portrait := str(profile.get_value("player", "portrait", ""))
	if portrait.is_empty():
		var idx := clampi(int(profile.get_value("player", "avatar", 0)), 0, book.unlocked.size() - 1)
		portrait = book.unlocked[idx]
	if not Designs.BANDANAS.has(portrait):
		portrait = "home"

	var player_name := str(profile.get_value("player", "name", "")).strip_edges().left(MAX_DISPLAY_NAME)
	var player_updated := maxi(0, int(profile.get_value("player", "updated_at", 0)))

	var route_last := clampi(int(profile.get_value("walk", "last", 0)), 0, maxi(0, max_slots - 1))
	var route_playing := bool(profile.get_value("walk", "playing", false))
	var route_updated := maxi(0, int(profile.get_value("walk", "updated_at", 0)))

	var favorite := book.favorite if (book.favorite == "auto" or Designs.BANDANAS.has(book.favorite)) else "auto"
	var favorite_updated := maxi(0, book.favorite_updated_at)

	return {
		"completed": completed,
		"daily": daily,
		"discoveries": discoveries,
		"memories": memories,
		"device_stats": device_stats,
		"achievements": {
			"shortest_paws": bool(profile.get_value("achievements", "shortest_paws", false)),
		},
		"favorite": {
			"value": favorite,
			"updated_at": favorite_updated,
		},
		"player": {
			"name": player_name,
			"portrait": portrait,
			"updated_at": player_updated,
		},
		"route": {
			"last": route_last,
			"playing": route_playing,
			"updated_at": route_updated,
		},
	}

static func _merge_memory(a: Dictionary, b: Dictionary) -> Dictionary:
	var ta := maxi(0, int(a.get("recorded_at", 0)))
	var tb := maxi(0, int(b.get("recorded_at", 0)))
	if ta > 0 and tb > 0 and ta != tb:
		return a.duplicate(true) if ta < tb else b.duplicate(true)
	if (ta > 0) != (tb > 0):
		var wa_only := int(a.get("walk", 0))
		var wb_only := int(b.get("walk", 0))
		if wa_only != wb_only:
			return a.duplicate(true) if wa_only < wb_only else b.duplicate(true)
		return a.duplicate(true) if ta > 0 else b.duplicate(true)
	var wa := int(a.get("walk", 0))
	var wb := int(b.get("walk", 0))
	if wa != wb:
		return a.duplicate(true) if wa < wb else b.duplicate(true)
	var sa := str(a.get("style", "home"))
	var sb := str(b.get("style", "home"))
	return a.duplicate(true) if sa <= sb else b.duplicate(true)

static func _merge_favorite(a: Dictionary, b: Dictionary) -> Dictionary:
	var ta := maxi(0, int(a.get("updated_at", 0)))
	var tb := maxi(0, int(b.get("updated_at", 0)))
	var va := str(a.get("value", "auto"))
	var vb := str(b.get("value", "auto"))
	if va != "auto" and not Designs.BANDANAS.has(va):
		va = "auto"
	if vb != "auto" and not Designs.BANDANAS.has(vb):
		vb = "auto"
	if ta != tb:
		return {"value": va, "updated_at": ta} if ta > tb else {"value": vb, "updated_at": tb}
	if (va != "auto") != (vb != "auto"):
		return {"value": va if va != "auto" else vb, "updated_at": ta}
	return {"value": va if va >= vb else vb, "updated_at": ta}

static func _merge_player(a: Dictionary, b: Dictionary) -> Dictionary:
	var ta := maxi(0, int(a.get("updated_at", 0)))
	var tb := maxi(0, int(b.get("updated_at", 0)))
	var na := str(a.get("name", "")).strip_edges().left(MAX_DISPLAY_NAME)
	var nb := str(b.get("name", "")).strip_edges().left(MAX_DISPLAY_NAME)
	var pa := str(a.get("portrait", "home"))
	var pb := str(b.get("portrait", "home"))
	if not Designs.BANDANAS.has(pa):
		pa = "home"
	if not Designs.BANDANAS.has(pb):
		pb = "home"
	if ta != tb:
		var chosen := {"name": na, "portrait": pa, "updated_at": ta} if ta > tb else {"name": nb, "portrait": pb, "updated_at": tb}
		var other_name := nb if ta > tb else na
		if str(chosen.name).is_empty() and not other_name.is_empty():
			chosen.name = other_name
		return chosen
	var a_has := not na.is_empty() or pa != "home"
	var b_has := not nb.is_empty() or pb != "home"
	if a_has != b_has:
		return {"name": na, "portrait": pa, "updated_at": ta} if a_has else {"name": nb, "portrait": pb, "updated_at": tb}
	if na != nb:
		return {"name": na, "portrait": pa, "updated_at": ta} if na >= nb else {"name": nb, "portrait": pb, "updated_at": tb}
	return {"name": na, "portrait": pa if pa >= pb else pb, "updated_at": ta}

static func _merge_route(a: Dictionary, b: Dictionary, max_slots: int) -> Dictionary:
	var ta := maxi(0, int(a.get("updated_at", 0)))
	var tb := maxi(0, int(b.get("updated_at", 0)))
	var la := clampi(int(a.get("last", 0)), 0, maxi(0, max_slots - 1))
	var lb := clampi(int(b.get("last", 0)), 0, maxi(0, max_slots - 1))
	var pla := bool(a.get("playing", false))
	var plb := bool(b.get("playing", false))
	if ta != tb:
		return {"last": la, "playing": pla, "updated_at": ta} if ta > tb else {"last": lb, "playing": plb, "updated_at": tb}
	if pla != plb:
		return {"last": la, "playing": pla, "updated_at": ta} if pla else {"last": lb, "playing": plb, "updated_at": tb}
	return {"last": maxi(la, lb), "playing": pla, "updated_at": ta}

## Pure, deterministic, commutative, associative, and idempotent merge.
static func merge(local_snap: Dictionary, remote_snap: Dictionary, max_slots: int = 840) -> Dictionary:
	var win_set := {}
	for src: Dictionary in [local_snap, remote_snap]:
		for item: Variant in src.get("completed", []):
			if item is String and is_campaign_win_key(item, max_slots):
				win_set[item] = true
	var completed: Array[String] = []
	for key: String in win_set.keys():
		completed.append(key)
	completed.sort()

	var daily := {}
	for src: Dictionary in [local_snap, remote_snap]:
		var entries: Variant = src.get("daily", {})
		if not (entries is Dictionary):
			continue
		for day_key: Variant in entries:
			if not (day_key is String) or not is_valid_iso_date(day_key):
				continue
			var moves := int(entries[day_key])
			if moves <= 0 or moves > MAX_DAILY_MOVES:
				continue
			if daily.has(day_key):
				daily[day_key] = mini(int(daily[day_key]), moves)
			else:
				daily[day_key] = moves

	var discoveries := {}
	for src: Dictionary in [local_snap, remote_snap]:
		var entries: Variant = src.get("discoveries", {})
		if not (entries is Dictionary):
			continue
		for place_key: Variant in entries:
			if not (place_key is String) or not Catalog.PLACES.has(place_key):
				continue
			var stage := clampi(int(entries[place_key]), 0, 2)
			discoveries[place_key] = maxi(int(discoveries.get(place_key, 0)), stage)

	var memories := {}
	for src: Dictionary in [local_snap, remote_snap]:
		var entries: Variant = src.get("memories", {})
		if not (entries is Dictionary):
			continue
		for place_key: Variant in entries:
			if not (place_key is String) or not Catalog.PLACES.has(place_key):
				continue
			var raw: Variant = entries[place_key]
			if not (raw is Dictionary):
				continue
			var walk_num := int(raw.get("walk", 0))
			if walk_num < 1 or walk_num > max_slots:
				continue
			var style := str(raw.get("style", "home"))
			if not Designs.BANDANAS.has(style):
				style = "home"
			var clean := {
				"walk": walk_num,
				"style": style,
				"recorded_at": maxi(0, int(raw.get("recorded_at", 0))),
			}
			if memories.has(place_key):
				memories[place_key] = _merge_memory(memories[place_key], clean)
			else:
				memories[place_key] = clean

	var device_stats := {}
	for src: Dictionary in [local_snap, remote_snap]:
		var entries: Variant = src.get("device_stats", {})
		if not (entries is Dictionary):
			continue
		for dev_id: Variant in entries:
			if not (dev_id is String) or dev_id.is_empty():
				continue
			var bucket: Variant = entries[dev_id]
			if not (bucket is Dictionary):
				continue
			var merged_bucket: Dictionary = device_stats.get(dev_id, {"balls": 0, "dig": 0, "pen": 0, "hoop": 0})
			for key: String in STAT_KEYS:
				merged_bucket[key] = maxi(int(merged_bucket[key]), maxi(0, int(bucket.get(key, 0))))
			device_stats[dev_id] = merged_bucket

	var shortest := bool(local_snap.get("achievements", {}).get("shortest_paws", false)) \
		or bool(remote_snap.get("achievements", {}).get("shortest_paws", false))

	return {
		"completed": completed,
		"daily": daily,
		"discoveries": discoveries,
		"memories": memories,
		"device_stats": device_stats,
		"achievements": {"shortest_paws": shortest},
		"favorite": _merge_favorite(local_snap.get("favorite", {}), remote_snap.get("favorite", {})),
		"player": _merge_player(local_snap.get("player", {}), remote_snap.get("player", {})),
		"route": _merge_route(local_snap.get("route", {}), remote_snap.get("route", {}), max_slots),
	}

## Apply the merged state before announcing a successful sync. Unlocked
## bandanas come from completed layouts. Gold Paws stay local to the device.
static func apply_merged_snapshot(book: Designs, profile: ConfigFile, sync_state: Dictionary, merged: Dictionary) -> Dictionary:
	var progress_result := book.merge_completed(merged.get("completed", []))

	var fav: Dictionary = merged.get("favorite", {})
	book.apply_merged_favorite(str(fav.get("value", "auto")), int(fav.get("updated_at", 0)))

	var daily: Dictionary = merged.get("daily", {})
	for day_key: String in daily:
		var incoming := int(daily[day_key])
		if profile.has_section_key("daily", day_key):
			profile.set_value("daily", day_key, mini(int(profile.get_value("daily", day_key, incoming)), incoming))
		else:
			profile.set_value("daily", day_key, incoming)

	var discoveries: Dictionary = merged.get("discoveries", {})
	for place_key: String in discoveries:
		var cur := int(profile.get_value("discoveries", place_key, 0))
		profile.set_value("discoveries", place_key, maxi(cur, clampi(int(discoveries[place_key]), 0, 2)))

	var memories: Dictionary = merged.get("memories", {})
	for place_key: String in memories:
		var mem: Dictionary = memories[place_key]
		profile.set_value("memories", place_key, {
			"walk": int(mem.get("walk", 1)),
			"style": str(mem.get("style", "home")),
		})
		var recorded := maxi(0, int(mem.get("recorded_at", 0)))
		if recorded > 0:
			profile.set_value("memory_times", place_key, recorded)

	var merged_device_stats: Dictionary = merged.get("device_stats", {}).duplicate(true)
	sync_state["device_stats"] = merged_device_stats
	var totals := total_stats(merged_device_stats)
	for key: String in STAT_KEYS:
		profile.set_value("stats", key, int(totals[key]))
	sync_state["last_stat_totals"] = totals

	if bool(merged.get("achievements", {}).get("shortest_paws", false)):
		profile.set_value("achievements", "shortest_paws", true)

	var p: Dictionary = merged.get("player", {})
	var portrait := str(p.get("portrait", "home"))
	if not Designs.BANDANAS.has(portrait):
		portrait = "home"
	profile.set_value("player", "name", str(p.get("name", "")).strip_edges().left(MAX_DISPLAY_NAME))
	profile.set_value("player", "portrait", portrait)
	profile.set_value("player", "avatar", maxi(0, book.unlocked.find(portrait)))
	profile.set_value("player", "updated_at", maxi(0, int(p.get("updated_at", 0))))

	var r: Dictionary = merged.get("route", {})
	profile.set_value("walk", "last", clampi(int(r.get("last", 0)), 0, maxi(0, book.originals.size() - 1)))
	profile.set_value("walk", "playing", bool(r.get("playing", false)))
	profile.set_value("walk", "updated_at", maxi(0, int(r.get("updated_at", 0))))

	var issue := book.save_repo.save_trail(profile)
	if not issue.is_empty():
		book.progress_error = issue
	return progress_result
