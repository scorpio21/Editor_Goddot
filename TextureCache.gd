extends RefCounted
class_name TextureCache

## Gestiona la carga bajo demanda de los gráficos AO (PNG o BMP).
## Las imágenes se guardan en caché para no releerlas del disco en cada consulta.

const _EXTENSIONES: PackedStringArray = [".png", ".PNG", ".bmp", ".BMP"]

var _cache: Dictionary = {}
var _base_path: String = ""

func set_base_path(path: String) -> void:
	_base_path = path
	_cache.clear()

func get_texture(file_num: int) -> ImageTexture:
	if _cache.has(file_num):
		return _cache[file_num]

	var ruta := _ruta_grafico(file_num)
	if ruta.is_empty():
		return null

	var img := Image.load_from_file(ruta)
	if img == null:
		return null

	# Los BMP de Argentum Online usan magenta (255,0,255) como color de máscara.
	var ext := ruta.get_extension().to_lower()
	if ext == "bmp":
		_aplicar_mascara_magenta(img)

	var itex := ImageTexture.create_from_image(img)
	_cache[file_num] = itex
	return itex

func _ruta_grafico(file_num: int) -> String:
	var stem := _base_path + "/" + str(file_num)
	for ext: String in _EXTENSIONES:
		var ruta: String = stem + ext
		if FileAccess.file_exists(ruta):
			return ruta
	return ""

func _aplicar_mascara_magenta(img: Image) -> void:
	img.convert(Image.FORMAT_RGBA8)
	var data := img.get_data()
	var n := data.size()
	for i in range(0, n, 4):
		if data[i] == 255 and data[i + 1] == 0 and data[i + 2] == 255:
			data[i + 3] = 0
	img.set_data(img.get_width(), img.get_height(), img.has_mipmaps(), Image.FORMAT_RGBA8, data)

func clear() -> void:
	_cache.clear()
