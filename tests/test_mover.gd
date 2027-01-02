extends SceneTree
# godot --headless --path . -s tests/test_mover.gd

const ROJO := Color(1, 0, 0, 1)
var fallos := 0
var gfx := ""
var ind := ""

func check(ok: bool, que: String) -> void:
	if not ok:
		fallos += 1
		printerr("FALLA: " + que)

# Dos fotogramas solapados una columna, como en AOSpain; arriba dirección Sur, abajo Este
func imagen() -> Image:
	var img := Image.create(52, 80, false, Image.FORMAT_RGBA8)
	for p: Vector2i in [Vector2i(5, 10), Vector2i(30, 10), Vector2i(8, 50), Vector2i(33, 50)]:
		img.set_pixelv(p, ROJO)
	return img

func rojos(img: Image) -> Array:
	var lista := []
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0: lista.append(Vector2i(x, y))
	return lista

func datos() -> AOParser:
	var p := AOParser.new()
	var y := {11: [0, 0], 12: [25, 0], 13: [0, 40], 14: [25, 40]}
	for id: int in y:
		p.grh_data[id] = {"num_frames": 1, "file_num": 900, "x": y[id][0], "y": y[id][1], "w": 26, "h": 40}
	p.grh_data[1] = {"num_frames": 2, "frames": [11, 12], "speed": 1.0}
	p.grh_data[2] = {"num_frames": 2, "frames": [13, 14], "speed": 1.0}
	for c: int in [1, 2]:
		p.body_data[c] = {"walk": [1, 2, 1, 1], "headoffsetx": 0, "headoffsety": -38}
	p.head_data = {1: [11, 11, 11, 11]}
	return p

func borrar(carpeta: String) -> void:
	if not DirAccess.dir_exists_absolute(carpeta): return
	for f in DirAccess.get_files_at(carpeta):
		DirAccess.remove_absolute(carpeta.path_join(f))
	for d in DirAccess.get_directories_at(carpeta):
		borrar(carpeta.path_join(d))
	DirAccess.remove_absolute(carpeta)

func _initialize() -> void:
	if not FileAccess.file_exists("res://MoverCuerpo.gd") or not load("res://MoverCuerpo.gd").can_instantiate():
		printerr("FALLA: MoverCuerpo.gd no existe o no compila")
		quit(1)
		return
	var M = load("res://MoverCuerpo.gd")
	var p := datos()

	var sur: Dictionary = M.rects(p, 1, 2)
	check(sur == {900: [Rect2i(0, 0, 26, 40), Rect2i(25, 0, 26, 40)]}, "rectángulos: %s" % [sur])
	var este: Array = M.rects(p, 1, 1)[900]

	var movida: Image = M.desplazar(imagen(), sur[900], este, Vector2i(2, 0))
	check(movida != null and rojos(movida) == [Vector2i(7, 10), Vector2i(32, 10), Vector2i(8, 50), Vector2i(33, 50)], "solo se mueve esa dirección")
	check(M.desplazar(imagen(), sur[900], este, Vector2i(-6, 0)) == null, "no cabe: se saldría del fotograma")
	var pisada := imagen()
	pisada.set_pixel(25, 10, ROJO)  # columna común a los dos fotogramas
	var una: Image = M.desplazar(pisada, sur[900], este, Vector2i(0, 1))
	check(una == null or rojos(una).count(Vector2i(25, 11)) == 1, "la columna compartida no se mueve dos veces")
	check(M.otros_cuerpos(p, 1, sur) == [2], "cuerpos que comparten dibujo")
	var borde := imagen()
	borde.set_pixel(24, 10, ROJO)  # solo del primer fotograma, junto al segundo
	check(M.desplazar(borde, sur[900], este, Vector2i(1, 0)) == null, "no se cuela en el fotograma de al lado")

	gfx = ProjectSettings.globalize_path("user://mover_prueba/Graficos")
	ind = ProjectSettings.globalize_path("user://mover_prueba/Personajes.ind")
	borrar(gfx.get_base_dir())
	DirAccess.make_dir_recursive_absolute(gfx)
	imagen().save_png(gfx.path_join("900.png"))
	var f := FileAccess.open(ind, FileAccess.WRITE)
	var cabecera := PackedByteArray()
	cabecera.resize(263)
	f.store_buffer(cabecera)
	f.store_16(2)
	for c in 2:
		for g: int in [1, 2, 1, 1]: f.store_32(g)
		f.store_16(0)
		f.store_16(-38 & 0xFFFF)
	f.close()
	var original := FileAccess.get_file_as_bytes(gfx.path_join("900.png"))
	var indice := FileAccess.get_file_as_bytes(ind)

	root.size = Vector2i(1280, 800)
	var cache := TextureCache.new()
	cache.set_base_path(gfx)
	cache.get_texture(900)
	var e = load("res://EditorCabeza.gd").new()
	root.add_child(e)
	await process_frame
	e.abrir(p, cache, ind, 1, 1)
	e.chk_mover.button_pressed = true

	var tecla := InputEventKey.new()
	tecla.keycode = KEY_RIGHT
	tecla.pressed = true
	e._input(tecla)
	check(e.hay_cambios() and e.desplazamiento() == Vector2i(0, -38), "las flechas mueven el cuerpo, no la cabeza")
	var vista: Image = e.visor._cache.get_texture(900).get_image()
	check(vista.get_pixel(6, 10).a > 0 and vista.get_pixel(5, 10).a == 0, "se ve movido al momento")
	check(FileAccess.get_file_as_bytes(gfx.path_join("900.png")) == original, "aún no toca el disco")
	check("2" in e.lbl_aviso.text, "avisa de los otros cuerpos: %s" % e.lbl_aviso.text)

	e.deshacer()
	vista = e.visor._cache.get_texture(900).get_image()
	check(not e.hay_cambios() and vista.get_pixel(5, 10).a > 0, "deshacer")
	check(not e.mover_cuerpo(Vector2i(-6, 0)) and not e.hay_cambios(), "lo que no cabe no se aplica")

	e.mover_cuerpo(Vector2i(1, 0))
	e.elegir_cuerpo(2)
	check(e.cuerpo_actual() == 1 and e.confirmacion.visible, "pregunta antes de perder el movimiento")
	e.confirmacion.hide()

	check(e.guardar() == OK and not e.hay_cambios(), "guardar")
	check(rojos(Image.load_from_file(gfx.path_join("900.png"))) == [Vector2i(6, 10), Vector2i(31, 10), Vector2i(8, 50), Vector2i(33, 50)], "PNG movido")
	var copia := gfx + "_originales/900.png"
	check(FileAccess.get_file_as_bytes(copia) == original, "copia fuera de la carpeta de gráficos")
	check(DirAccess.get_files_at(gfx) == PackedStringArray(["900.png"]), "nada extra dentro de Graficos")
	check(FileAccess.get_file_as_bytes(ind) == indice and not FileAccess.file_exists(ind + ".bak"), "Personajes.ind ni se toca")
	check(cache.get_texture(900).get_image().get_pixel(6, 10).a > 0, "la lista principal ve la imagen nueva")

	e.mover_cuerpo(Vector2i(1, 0))
	check(e.guardar() == OK and FileAccess.get_file_as_bytes(copia) == original, "la copia sigue siendo la primera")

	e.queue_free()
	await process_frame
	borrar(gfx.get_base_dir())
	print("OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos else 0)
