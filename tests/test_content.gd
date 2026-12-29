extends RefCounted
func run(check, _tree) -> void:
 check.case("external_json_content_exists")
 var path := "res://game/content/content_store.gd"
 check.is_true(FileAccess.file_exists(path))
 if not FileAccess.file_exists(path): return
 var store = load(path).new()
 check.is_true(store.load_directory("res://content").ok)
 var authored_time: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://content/time.json"))
 check.equal(store.section("time"),authored_time)
 check.case("typed_data_rejects_bad_tuning_before_activation")
 var invalid: Dictionary = store.bundle()
 invalid.needs.hunger_decay = -1
 check.is_true(not store.validate(invalid).ok)
 invalid = store.bundle()
 invalid.balance.starting_money = -2
 check.is_true(not store.validate(invalid).ok)
 invalid = store.bundle()
 invalid.social.initial_facts.append("UNDEFINED_FACT")
 check.is_true(not store.validate(invalid).ok)
 invalid = store.bundle()
 invalid.spatial.x_scale = 0
 check.is_true(not store.validate(invalid).ok)
 invalid = store.bundle()
 invalid.locations.kiosk.player_bounds = [2,2,1,1]
 check.is_true(not store.validate(invalid).ok)
 invalid = store.bundle()
 invalid.locations.kiosk.props[0].kind = "arbitrary_script"
 check.is_true(not store.validate(invalid).ok)
 invalid = store.bundle()
 invalid.locations.kiosk.interactions[0].radius = -1
 check.is_true(not store.validate(invalid).ok)
 var before = store.fingerprint
 check.case("invalid_override_is_atomic")
 check.is_true(not store.load_directory("/tmp/does-not-exist-kiosk-content").ok)
 check.equal(store.fingerprint, before)
 check.case("external_data_reload_without_engine_rebuild")
 var temporary := ProjectSettings.globalize_path("user://kiosk-content-" + str(Time.get_ticks_usec()))
 DirAccess.make_dir_recursive_absolute(temporary)
 var file := FileAccess.open(temporary.path_join("manifest.json"), FileAccess.WRITE)
 file.store_string('{"schema_version":1,"sections":{"time":"time.json"}}')
 file.close()
 file = FileAccess.open(temporary.path_join("time.json"), FileAccess.WRITE)
 file.store_string('{"minutes_per_second":3}')
 file.close()
 check.is_true(store.load_directory(temporary).ok)
 check.equal(store.section("time").minutes_per_second, 3)
 var valid_fingerprint: String = store.fingerprint
 file = FileAccess.open(temporary.path_join("time.json"), FileAccess.WRITE)
 file.store_string('{"minutes_per_second":-1}')
 file.close()
 check.is_true(not store.load_directory(temporary).ok)
 check.equal(store.fingerprint, valid_fingerprint)
 var copy: Dictionary = store.section("time")
 copy.minutes_per_second = 99
 check.equal(store.section("time").minutes_per_second, 3)
 DirAccess.remove_absolute(temporary.path_join("manifest.json"))
 DirAccess.remove_absolute(temporary.path_join("time.json"))
 DirAccess.remove_absolute(temporary)
 store.free()
