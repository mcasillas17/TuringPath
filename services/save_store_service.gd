extends Node

## Thin Autoload facade wrapping SaveRepository with test-isolation hooks.
## Lazy-initialized so headless unit tests never touch user:// unless requested.
signal profile_changed
signal progress_recorded(slot: int, win_key: String)
signal wardrobe_changed(favorite: String)
signal daily_recorded(day: String, moves: int)

var _repo: SaveRepository = null

func repository() -> SaveRepository:
	if _repo == null:
		_attach(SaveRepository.new("user://"))
		_repo.load_or_migrate("user://edits", "user://trail.cfg")
	return _repo

func use_isolated(folder: String, legacy_edits: String = "", legacy_cfg: String = "") -> SaveRepository:
	var repo := SaveRepository.new(folder)
	repo.load_or_migrate(legacy_edits, legacy_cfg)
	_attach(repo)
	return repo

func _attach(repo: SaveRepository) -> void:
	reset()
	_repo = repo
	_repo.profile_changed.connect(_on_profile_changed)
	_repo.progress_recorded.connect(_on_progress_recorded)
	_repo.wardrobe_changed.connect(_on_wardrobe_changed)
	_repo.daily_recorded.connect(_on_daily_recorded)

func reset() -> void:
	if _repo != null:
		if _repo.profile_changed.is_connected(_on_profile_changed):
			_repo.profile_changed.disconnect(_on_profile_changed)
		if _repo.progress_recorded.is_connected(_on_progress_recorded):
			_repo.progress_recorded.disconnect(_on_progress_recorded)
		if _repo.wardrobe_changed.is_connected(_on_wardrobe_changed):
			_repo.wardrobe_changed.disconnect(_on_wardrobe_changed)
		if _repo.daily_recorded.is_connected(_on_daily_recorded):
			_repo.daily_recorded.disconnect(_on_daily_recorded)
	_repo = null

func _on_profile_changed() -> void:
	profile_changed.emit()

func _on_progress_recorded(slot: int, win_key: String) -> void:
	progress_recorded.emit(slot, win_key)

func _on_wardrobe_changed(favorite: String) -> void:
	wardrobe_changed.emit(favorite)

func _on_daily_recorded(day: String, moves: int) -> void:
	daily_recorded.emit(day, moves)
