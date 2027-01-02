extends SceneTree
# godot --headless --path . -s tests/test_visor.gd

var fallos := 0

func check(ok: bool, que: String) -> void:
	if not ok:
		fallos += 1
		printerr("FALLA: " + que)

func _initialize() -> void:
	if not FileAccess.file_exists("res://VisorCuerpo.gd") or not load("res://VisorCuerpo.gd").can_instantiate():
		printerr("FALLA: VisorCuerpo.gd no existe o no compila")
		quit(1)
		return
	var Visor = load("res://VisorCuerpo.gd")
	check(Visor.posicion(Vector2i(32, 32), Vector2i.ZERO) == Vector2i(0, 0), "32x32")
	check(Visor.posicion(Vector2i(64, 96), Vector2i.ZERO) == Vector2i(-16, -64), "64x96")
	check(Visor.posicion(Vector2i(25, 45), Vector2i(0, -38)) == Vector2i(4, -51), "25x45 con desplazamiento")

	var p := AOParser.new()
	p.grh_data = {
		10: {"num_frames": 2, "frames": [11, 12], "speed": 200.0},
		11: {"num_frames": 1, "file_num": 1, "x": 0, "y": 0, "w": 25, "h": 45},
		12: {"num_frames": 1, "file_num": 1, "x": 25, "y": 0, "w": 25, "h": 45},
		20: {"num_frames": 1, "file_num": 2, "x": 0, "y": 0, "w": 17, "h": 50},
	}
	p.body_data = {1: {"walk": [10, 10, 10, 10], "headoffsetx": 0, "headoffsety": -38}}
	p.head_data = {1: [20, 20, 20, 20]}
	var v = Visor.new()
	root.add_child(v)
	v.configurar(p, TextureCache.new())
	v.cuerpo = 1
	v.cabeza = 1
	v.direccion = 2
	v.desplazamiento = Vector2i(0, -38)
	var partes: Array = v.partes()
	check(partes.size() == 2, "cuerpo y cabeza: %s" % [partes])
	if partes.size() == 2:
		check(partes[0].grh == p.grh_data[11] and partes[0].pos == Vector2i(4, -13), "primero el cuerpo: %s" % [partes[0]])
		check(partes[1].grh == p.grh_data[20] and partes[1].pos == Vector2i(8, -56), "cabeza desplazada: %s" % [partes[1]])

	# Inexistentes o sin imagen: se dibuja lo que haya
	v.cabeza = 99
	check(v.partes().size() == 1, "sin cabeza queda el cuerpo")
	v.cuerpo = 99
	v.direccion = 3
	check(v.partes().is_empty(), "sin nada")
	await process_frame
	await process_frame
	# AOSpain guarda velocidad 1, que no son milisegundos: 0,1 s por fotograma
	p.grh_data[30] = {"num_frames": 6, "frames": [11, 12, 11, 12, 11, 12], "speed": 1.0}
	for caso: Array in [[0.0512, 11], [0.1234, 12], [0.2345, 11], [0.6512, 11]]:
		check(v._fotograma(30, caso[0]) == p.grh_data[caso[1]], "velocidad 1, a los %s s" % caso[0])
	v.queue_free()

	print("OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos else 0)
