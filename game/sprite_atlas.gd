@tool
extends RefCounted

## Shelf-packing dynamic texture atlas. Returns AtlasTexture handles so callers
## preserve per-sprite get_image() semantics while CanvasItem batches draws on
## the same underlying ImageTexture into a single OpenGL texture bind.
var _pages: Array[Image] = []
var _textures: Array[ImageTexture] = []
var _handles: Array[Array] = []
var _page_size: int
var _cursor := Vector2i(1, 1)
var _row_h := 0

func _init(page_size := 512) -> void:
	_page_size = page_size
	_new_page()

func _new_page() -> void:
	var img := Image.create_empty(_page_size, _page_size, false, Image.FORMAT_RGBA8)
	_pages.append(img)
	_textures.append(ImageTexture.create_from_image(img))
	_handles.append([])
	_cursor = Vector2i(1, 1)
	_row_h = 0

func pack(src: Image) -> AtlasTexture:
	var w := src.get_width()
	var h := src.get_height()
	if _cursor.x + w + 1 > _page_size:
		_cursor.x = 1
		_cursor.y += _row_h + 1
		_row_h = 0
	if _cursor.y + h + 1 > _page_size:
		_new_page()
	var pos := _cursor
	_cursor.x += w + 1
	_row_h = maxi(_row_h, h)
	var idx := _pages.size() - 1
	_pages[idx].blit_rect(src, Rect2i(Vector2i.ZERO, Vector2i(w, h)), pos)
	if DisplayServer.get_name() == "headless":
		var fresh := ImageTexture.create_from_image(_pages[idx])
		_textures[idx] = fresh
		for existing: AtlasTexture in _handles[idx]:
			existing.atlas = fresh
	else:
		_textures[idx].update(_pages[idx])
	var at := AtlasTexture.new()
	at.atlas = _textures[idx]
	at.region = Rect2(pos, Vector2(w, h))
	_handles[idx].append(at)
	return at
