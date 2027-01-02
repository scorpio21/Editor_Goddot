extends SceneTree
# godot --headless --path . -s tests/test_editor_cabeza.gd

const RUTA := "user://editor_prueba.ind"
var fallos := 0

func check(ok: bool, que: String) -> void:
	if not ok:
		fallos += 1
		printerr("FALLA: " + que)

func crear() -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	var cabecera := PackedByteArray()
	cabecera.resize(263)
	f.store_buffer(cabecera)
	f.store_16(2)
	for y: int in [-38, -20]:
		for i in 4:
			f.store_32(10)
		f.store_16(0)
		f.store_16(y & 0xFFFF)
	f.close()

func limpiar() -> void:
	if FileAccess.file_exists(RUTA):
		FileAccess.set_read_only_attribute(RUTA, false)
	for r: String in [RUTA, RUTA + ".bak"]:
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(r)

func _test_buscar_uso() -> void:
	var main: GDScript = load("res://main.gd")
	var tiene := false
	for m: Dictionary in main.get_script_method_list():
		if m.name == "buscar_uso": tiene = true
	check(tiene, "no existe buscar_uso")
	if not tiene: return
	var p := AOParser.new()
	p.grh_data = {10: {"num_frames": 2, "frames": [11, 12], "speed": 1.0}}
	p.body_data = {7: {"walk": [10, 10, 10, 10]}}
	p.head_data = {3: [20, 21, 22, 23]}
	check(main.call("buscar_uso", p, 10) == {"cuerpo": 7}, "grh de caminata")
	check(main.call("buscar_uso", p, 12) == {"cuerpo": 7}, "fotograma de la animación")
	check(main.call("buscar_uso", p, 22) == {"cabeza": 3}, "grh de cabeza")
	check(main.call("buscar_uso", p, 999) == {}, "grh suelto")

# La escena entera: cargar unos datos y abrir el editor desde un grh
func _test_desde_la_lista() -> void:
	var carpeta := ProjectSettings.globalize_path("user://init_prueba")
	DirAccess.make_dir_recursive_absolute(carpeta)
	var m = load("res://main.tscn").instantiate()
	m.ruta_config = "user://rutas_prueba.cfg"
	root.add_child(m)
	await process_frame
	m.init_dir = carpeta
	m.editar_grh(1)
	check("Personajes.ind" in m.lbl_status.text and not m.editor.visible, "avisa: %s" % m.lbl_status.text)
	DirAccess.copy_absolute(RUTA, carpeta.path_join("personajes.ind"))
	m.editar_grh(1)
	check("Cabezas.ind" in m.lbl_status.text and not m.editor.visible, "avisa: %s" % m.lbl_status.text)
	var f := FileAccess.open(carpeta.path_join("Cabezas.ind"), FileAccess.WRITE)
	var cabecera := PackedByteArray()
	cabecera.resize(263)
	f.store_buffer(cabecera)
	f.store_16(1)
	for i in 4:
		f.store_32(20)
	f.close()
	m.parser.grh_data = {10: {"num_frames": 1, "file_num": 1, "x": 0, "y": 0, "w": 25, "h": 45}}
	m.editar_grh(10)
	check(m.editor.visible and m.editor.cuerpo_actual() == 1, "abre con su cuerpo")
	check(m.parser.body_data.is_empty(), "no pisa lo que se ve en la lista")
	m.editor.hide()

	m.list_results.add_item("ID 10")
	m.list_results.set_item_metadata(0, 10)
	m.opt_format.select(1)
	m.list_results.item_clicked.emit(0, Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	check(m.menu.visible and m.menu.get_item_text(0) == "Editar", "menú con el botón derecho")
	m.menu.hide()
	m.menu.id_pressed.emit(0)
	check(m.editor.visible, "«Editar» abre la ventana")
	m.editor.hide()
	m.opt_format.select(2)
	m.list_results.item_clicked.emit(0, Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	check(not m.menu.visible, "sin menú fuera de los gráficos")

	m.queue_free()
	for nombre in DirAccess.get_files_at(carpeta):
		DirAccess.remove_absolute(carpeta.path_join(nombre))
	DirAccess.remove_absolute(carpeta)
	DirAccess.remove_absolute("user://rutas_prueba.cfg")

func _initialize() -> void:
	if not FileAccess.file_exists("res://EditorCabeza.gd") or not load("res://EditorCabeza.gd").can_instantiate():
		printerr("FALLA: EditorCabeza.gd no existe o no compila")
		quit(1)
		return
	root.size = Vector2i(1280, 800)
	_test_buscar_uso()
	limpiar()
	crear()
	var p := AOParser.new()
	check(p.load_personajes_ind(RUTA), "cargar")
	p.head_data = {1: [20, 20, 20, 20]}
	var e = load("res://EditorCabeza.gd").new()
	root.add_child(e)
	await process_frame

	e.abrir(p, TextureCache.new(), RUTA, 1, 1)
	check(not e.hay_cambios(), "recién abierto")
	e.mover(Vector2i(1, 0))
	check(e.hay_cambios(), "tras mover")
	check(e.guardar() == OK, "guardar")
	check(not e.hay_cambios(), "guardado")
	var q := AOParser.new()
	q.load_personajes_ind(RUTA)
	check(q.body_data[1].headoffsetx == 1 and q.body_data[1].headoffsety == -38, "en el archivo: %s" % [q.body_data[1]])

	# Flechas: 1 px; con Mayús, 5 px
	for mayus: bool in [false, true]:
		var tecla := InputEventKey.new()
		tecla.keycode = KEY_DOWN
		tecla.pressed = true
		tecla.shift_pressed = mayus
		e._input(tecla)
	check(e.desplazamiento() == Vector2i(1, -32), "flechas: %s" % [e.desplazamiento()])
	e.deshacer()
	check(e.desplazamiento() == Vector2i(1, -38) and not e.hay_cambios(), "deshacer")

	# Cambiar de cuerpo con cambios pregunta y no cambia hasta confirmar
	e.mover(Vector2i(0, 1))
	e.elegir_cuerpo(2)
	check(e.cuerpo_actual() == 1 and e.confirmacion.visible, "pregunta al cambiar de cuerpo")
	e.confirmacion.hide()
	e.confirmacion.confirmed.emit()
	check(e.cuerpo_actual() == 2 and e.desplazamiento() == Vector2i(0, -20) and not e.hay_cambios(), "descartar cambia de cuerpo")

	# Cerrar con cambios pregunta
	e.mover(Vector2i(1, 0))
	e.close_requested.emit()
	check(e.visible and e.confirmacion.visible, "pregunta al cerrar")
	e.confirmacion.hide()
	e.confirmacion.canceled.emit()
	check(e.visible and e.hay_cambios(), "cancelar deja todo igual")

	# Si no se puede guardar, el ajuste no se pierde
	FileAccess.set_read_only_attribute(RUTA, true)
	check(e.guardar() != OK, "solo lectura da error")
	check(e.hay_cambios() and e.desplazamiento() == Vector2i(1, -20), "sigue pendiente")
	FileAccess.set_read_only_attribute(RUTA, false)

	e.close_requested.emit()
	e.confirmacion.hide()
	e.confirmacion.confirmed.emit()
	check(not e.visible, "descartar cierra")

	e.queue_free()
	await process_frame
	await _test_desde_la_lista()
	limpiar()
	print("OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos else 0)
