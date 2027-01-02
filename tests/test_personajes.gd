extends SceneTree
# godot --headless --path . -s tests/test_personajes.gd

const Parser := preload("res://AOParser.gd")
const RUTA := "user://personajes_prueba.ind"
var fallos := 0

func check(ok: bool, que: String) -> void:
	if not ok:
		fallos += 1
		printerr("FALLA: " + que)

# Cabecera de 263 bytes, número de cuerpos y un registro por cuerpo
func crear(ancho_grh: int, cuerpos: Array) -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	var cabecera := PackedByteArray()
	cabecera.resize(263)
	f.store_buffer(cabecera)
	f.store_16(cuerpos.size())
	for c: Array in cuerpos:
		for i in 4:
			if ancho_grh == 4: f.store_32(c[i])
			else: f.store_16(c[i])
		f.store_16(c[4] & 0xFFFF)
		f.store_16(c[5] & 0xFFFF)
	f.close()

func limpiar() -> void:
	if FileAccess.file_exists(RUTA):
		FileAccess.set_read_only_attribute(RUTA, false)
	for r: String in [RUTA, RUTA + ".bak"]:
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(r)

func _init() -> void:
	if not load("res://AOParser.gd").can_instantiate():
		printerr("FALLA: AOParser.gd no compila")
		quit(1)
		return
	var p := Parser.new()
	for m: String in ["load_personajes_ind", "save_head_offset"]:
		if not p.has_method(m):
			printerr("FALLA: no existe " + m)
			quit(1)
			return
	limpiar()

	crear(4, [[70001, 2, 3, 4, 0, -38], [9, 10, 11, 12, 1, -20]])
	check(p.load_personajes_ind(RUTA), "cargar 32 bits")
	check(p.body_data.get(1) == {"walk": [70001, 2, 3, 4], "headoffsetx": 0, "headoffsety": -38}, "cuerpo 32 bits = %s" % [p.body_data.get(1)])

	var antes := FileAccess.get_file_as_bytes(RUTA)
	check(p.save_head_offset(RUTA, 2, -3, -40) == OK, "guardar")
	var despues := FileAccess.get_file_as_bytes(RUTA)
	p.load_personajes_ind(RUTA)
	check(p.body_data.get(2, {}).get("headoffsetx") == -3 and p.body_data.get(2, {}).get("headoffsety") == -40, "cuerpo 2 = %s" % [p.body_data.get(2)])
	check(antes.size() == despues.size(), "mide igual")
	var distintos := 0
	for i in mini(antes.size(), despues.size()):
		if antes[i] != despues[i]: distintos += 1
	check(distintos > 0 and distintos <= 4, "%d bytes distintos" % distintos)
	check(FileAccess.get_file_as_bytes(RUTA + ".bak") == antes, "copia con el contenido anterior")

	check(p.save_head_offset(RUTA, 1, 5, 5) == OK, "segunda escritura")
	check(FileAccess.get_file_as_bytes(RUTA + ".bak") == antes, "la copia sigue siendo la primera")

	check(p.save_head_offset(RUTA, 0, 1, 1) == ERR_INVALID_PARAMETER, "cuerpo 0")
	check(p.save_head_offset(RUTA, 3, 1, 1) == ERR_INVALID_PARAMETER, "cuerpo 3")

	# De solo lectura: avisa y no cambia nada
	FileAccess.set_read_only_attribute(RUTA, true)
	var fijo := FileAccess.get_file_as_bytes(RUTA)
	check(p.save_head_offset(RUTA, 1, 7, 7) != OK, "solo lectura da error")
	check(FileAccess.get_file_as_bytes(RUTA) == fijo, "solo lectura no cambia")
	limpiar()

	crear(2, [[5, 6, 7, 8, 0, -38], [1, 1, 1, 1, 0, 0]])
	check(p.load_personajes_ind(RUTA), "cargar 16 bits")
	check(p.body_data.get(1) == {"walk": [5, 6, 7, 8], "headoffsetx": 0, "headoffsety": -38}, "cuerpo 16 bits = %s" % [p.body_data.get(1)])
	limpiar()

	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	var basura := PackedByteArray()
	basura.resize(300)
	basura.encode_u16(263, 2)
	f.store_buffer(basura)
	f.close()
	check(not p.load_personajes_ind(RUTA), "tamaño que no cuadra")
	check(p.save_head_offset(RUTA, 1, 1, 1) != OK, "no escribe un archivo que no cuadra")
	check(not FileAccess.file_exists(RUTA + ".bak"), "ni crea copia")
	limpiar()

	check(p.save_head_offset(RUTA, 1, 1, 1) != OK, "ruta inexistente")
	check(not FileAccess.file_exists(RUTA), "no crea el archivo")

	print("OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos else 0)
