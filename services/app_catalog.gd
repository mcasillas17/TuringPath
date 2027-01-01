extends Node

## Read-only Autoload service exposing the unified ContentRegistry resource
## and shared CampaignCatalog without redundant startup copies.
const REGISTRY_PATH := "res://data/content_registry.tres"

var _registry: ContentRegistry = null
var _catalog: CampaignCatalog = null

func registry() -> ContentRegistry:
	if _registry == null:
		if ResourceLoader.exists(REGISTRY_PATH):
			_registry = load(REGISTRY_PATH) as ContentRegistry
		if _registry == null:
			_registry = ContentRegistry.build_default()
	return _registry

func catalog() -> CampaignCatalog:
	if _catalog == null:
		_catalog = CampaignCatalog.shared()
	return _catalog

func place(id: String) -> PlaceData:
	return registry().place(id)

func place_name(id: String) -> String:
	var entry := place(id)
	return entry.display_name if entry else PlaceBackdrop.name_of(id)

func bandana(id: String) -> BandanaData:
	return registry().bandana(id)

func lesson(key: String) -> LessonData:
	return registry().lesson(key)

func area(index: int) -> AreaMapData:
	return registry().area(index)

func override_for_test(custom_registry: ContentRegistry, custom_catalog: CampaignCatalog = null) -> void:
	_registry = custom_registry
	if custom_catalog != null:
		_catalog = custom_catalog

func reset() -> void:
	_registry = null
	_catalog = null
	CampaignCatalog.reset_shared()
