extends SceneTree
# godot --headless --path . -s tests/test_parser.gd

const Parser := preload("res://AOParser.gd")
var fallos := 0

func check(ok: bool, que: String) -> void:
	if not ok:
		fallos += 1
		printerr("FALLA: " + que)

func _init() -> void:
	# Sin esto, un error de compilación saltaría las pruebas y saldría "OK"
	if not load("res://AOParser.gd").can_instantiate():
		printerr("FALLA: AOParser.gd no compila")
		quit(1)
		return
	_test_rutas()
	_test_graficos_ind()
	_test_cabezas_ind()
	_test_formato_32_bits()
	_test_formato_mixto()
	print("OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos else 0)

# Windows ignora mayúsculas; Linux y el .exe exportado no.
func _test_rutas() -> void:
	var c: Dictionary = load("res://main.gd").get_script_constant_map()
	for ruta: String in [c.INIT_PATH, c.GFX_PATH]:
		check(DirAccess.get_directories_at(ruta.get_base_dir()).has(ruta.get_file()), "carpeta " + ruta)
	var reales := DirAccess.get_files_at("res://assets/Init")
	for nombre: String in c.ARCHIVOS.values():
		for real in reales:
			if real.to_lower() == nombre.to_lower():
				check(real == nombre, "%s se llama %s" % [nombre, real])

func _test_graficos_ind() -> void:
	var ini := Parser.new()
	var ind := Parser.new()
	check(ini.load_grh_ini("res://assets/Init/Graficos.Ini"), "cargar Graficos.Ini")
	check(ind.load_grh_ind("res://assets/Init/Graficos.ind"), "cargar Graficos.ind")
	check(ind.grh_data.size() == ini.grh_data.size(), "IND %d entradas, INI %d" % [ind.grh_data.size(), ini.grh_data.size()])
	var distintas := 0
	for id in ini.grh_data:
		var a: Dictionary = ini.grh_data[id]
		var b: Dictionary = ind.grh_data.get(id, {})
		for k in a:
			if k != "speed" and a[k] != b.get(k):
				distintas += 1
				break
	check(distintas == 0, "%d entradas distintas entre INI e IND" % distintas)

func _test_cabezas_ind() -> void:
	var p := Parser.new()
	p.load_cabezas_ind("res://assets/Init/Cabezas.ind")
	check(p.head_data.size() == 831, "831 cabezas")
	check(p.head_data.get(1) == [3003, 3001, 3000, 3002], "cabeza 1 = %s" % [p.head_data.get(1)])

# Los clientes con índices de 32 bits deben seguir funcionando.
func _test_formato_32_bits() -> void:
	var p := Parser.new()
	var f := FileAccess.open("user://g32.ind", FileAccess.WRITE)
	f.store_32(1)
	f.store_32(1)
	f.store_32(1)
	f.store_16(1)
	f.store_32(70000)
	for v in [2, 3, 4, 5]:
		f.store_16(v)
	f.close()
	p.load_grh_ind("user://g32.ind")
	check(p.grh_data.get(1, {}).get("file_num") == 70000, "graficos.ind de 32 bits")

	f = FileAccess.open("user://c32.ind", FileAccess.WRITE)
	var cabecera := PackedByteArray()
	cabecera.resize(263)
	f.store_buffer(cabecera)
	f.store_16(1)
	for v in [70001, 70002, 70003, 70004]:
		f.store_32(v)
	f.close()
	p.load_cabezas_ind("user://c32.ind")
	check(p.head_data.get(1) == [70001, 70002, 70003, 70004], "cabezas.ind de 32 bits")

	DirAccess.remove_absolute("user://g32.ind")
	DirAccess.remove_absolute("user://c32.ind")

# AOSpain: cabecera, ids y fotogramas de 32 bits; imagen y velocidad de 16.
func _test_formato_mixto() -> void:
	var f := FileAccess.open("user://mixto.ind", FileAccess.WRITE)
	var cabecera := "Argentum Online".to_ascii_buffer()
	cabecera.resize(273)
	f.store_buffer(cabecera)
	f.store_32(1)
	f.store_16(1)
	for v in [7, 2, 3, 4, 5]:
		f.store_16(v)
	f.store_32(70000)
	f.store_16(2)
	f.store_32(1)
	f.store_32(1)
	f.store_16(9)
	f.close()
	var p := Parser.new()
	check(p.load_grh_ind("user://mixto.ind"), "cargar formato mixto")
	check(p.grh_data.get(1, {}).get("file_num") == 7, "mixto: gráfico fijo")
	check(p.grh_data.get(70000, {}).get("frames") == [1, 1], "mixto: animación")

	# Un formato desconocido debe avisar, no cargar basura
	f = FileAccess.open("user://mixto.ind", FileAccess.WRITE)
	f.store_string("esto no es un indice de graficos")
	f.close()
	check(not p.load_grh_ind("user://mixto.ind"), "rechaza un archivo que no entiende")
	DirAccess.remove_absolute("user://mixto.ind")
