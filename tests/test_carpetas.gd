extends SceneTree
# godot --headless --path . -s tests/test_carpetas.gd
# Cargar datos de un cliente que está fuera del proyecto.

const BASE := "user://cliente_prueba"
var fallos := 0

func check(ok: bool, que: String) -> void:
	if not ok:
		fallos += 1
		printerr("FALLA: " + que)

func _escribir(ruta: String, texto: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(texto)

func _initialize() -> void:
	var base := ProjectSettings.globalize_path(BASE)
	DirAccess.make_dir_recursive_absolute(base + "/INIT")
	DirAccess.make_dir_recursive_absolute(base + "/graficos")
	_escribir(base + "/INIT/graficos.INI", "Grh1=1-1-0-0-4-4\n")
	_escribir(base + "/INIT/armas.dat", "[ARMA1]\nDir1=1\n")
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	img.save_png(base + "/graficos/1.png")

	var script: GDScript = load("res://main.gd")
	var metodos := script.get_script_method_list().map(func(m): return m.name)
	if not metodos.has("_on_archivo_elegido"):
		printerr("FALLA: no se puede elegir archivo")
		quit(1)
		return

	var app = load("res://main.tscn").instantiate()
	app.ruta_config = BASE + "/rutas.cfg"
	root.add_child(app)
	await process_frame

	# Elegir armas: carga también los gráficos de al lado
	app.opt_format.select(5)
	app._on_archivo_elegido(base + "/INIT/armas.dat")
	check(app.init_dir == base + "/INIT", "carpeta Init = " + app.init_dir)
	check(app.gfx_dir == base + "/graficos", "carpeta Graficos = " + app.gfx_dir)
	check(app.list_results.item_count == 1, "un arma en la lista")
	check(app.parser.grh_data.has(1), "graficos.INI cargado solo")
	check(app.tex_cache.get_texture(1) != null, "imagen leída de la carpeta elegida")
	app.free()

	# Al volver a abrir recuerda las carpetas y "Cargar" funciona
	app = load("res://main.tscn").instantiate()
	app.ruta_config = BASE + "/rutas.cfg"
	root.add_child(app)
	await process_frame
	check(app.init_dir == base + "/INIT", "recuerda Init")
	app.opt_format.select(0)
	app._on_load_pressed()
	check(app.list_results.item_count == 1, "Cargar usa la carpeta recordada")
	app.free()

	for f in ["/INIT/graficos.INI", "/INIT/armas.dat", "/graficos/1.png", "/rutas.cfg", "/INIT", "/graficos", ""]:
		DirAccess.remove_absolute(base + f)
	print("OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos else 0)
