extends Window
class_name EditorCabeza

## Ventana para cuadrar la cabeza sobre el cuerpo y guardar en Personajes.ind.

var _parser: AOParser
var _ruta := ""
var _cuerpo := 1
var _desp := Vector2i.ZERO
var _guardado := Vector2i.ZERO
var _al_descartar: Callable
var _cache_lista: TextureCache          # la de la ventana principal
var _cache_vista := TextureCache.new()  # la del visor, con lo movido sin guardar
var _movido: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO]
var _originales := {}                   # file_num -> Image tal como está en disco
var _nuevas := {}                       # file_num -> Image pendiente de guardar

var visor := VisorCuerpo.new()
var confirmacion := ConfirmationDialog.new()
var spin_cuerpo := SpinBox.new()
var spin_cabeza := SpinBox.new()
var opt_direccion := OptionButton.new()
var lbl_desp := Label.new()
var lbl_aviso := Label.new()
var chk_mover := CheckButton.new()

func _init() -> void:
	title = "Editar posición de la cabeza"
	size = Vector2i(560, 620)
	transient = true
	exclusive = true
	visible = false
	close_requested.connect(func(): _con_permiso(hide))

	var fondo := PanelContainer.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var caja := VBoxContainer.new()
	fondo.add_child(caja)

	var fila := HBoxContainer.new()
	caja.add_child(fila)
	for par: Array in [["Cuerpo:", spin_cuerpo], ["Cabeza:", spin_cabeza], ["Dirección:", opt_direccion]]:
		var etiqueta := Label.new()
		etiqueta.text = par[0]
		fila.add_child(etiqueta)
		fila.add_child(par[1])
	for nombre: String in ["Norte", "Este", "Sur", "Oeste"]:
		opt_direccion.add_item(nombre)
	spin_cuerpo.value_changed.connect(func(v: float): elegir_cuerpo(int(v)))
	spin_cabeza.value_changed.connect(func(v: float): visor.cabeza = int(v))
	opt_direccion.item_selected.connect(func(i: int):
		visor.direccion = i
		_refrescar())

	chk_mover.text = "Mover cuerpo (las flechas desplazan su dibujo en esta dirección)"
	chk_mover.focus_mode = Control.FOCUS_NONE
	chk_mover.toggled.connect(func(_si: bool): _refrescar())
	caja.add_child(chk_mover)

	visor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	visor.clip_contents = true
	caja.add_child(visor)

	caja.add_child(lbl_desp)
	lbl_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(lbl_aviso)

	var botones := HBoxContainer.new()
	caja.add_child(botones)
	for par: Array in [["Guardar", guardar], ["Deshacer", deshacer]]:
		var b := Button.new()
		b.text = par[0]
		# Sin foco, para que las flechas no salten de un botón a otro
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(par[1])
		botones.add_child(b)

	confirmacion.title = "Hay cambios sin guardar"
	confirmacion.dialog_text = "Hay cambios sin guardar"
	confirmacion.ok_button_text = "Descartar"
	confirmacion.cancel_button_text = "Cancelar"
	confirmacion.confirmed.connect(func(): if _al_descartar.is_valid(): _al_descartar.call())
	add_child(confirmacion)

func abrir(parser: AOParser, cache: TextureCache, ruta_personajes: String, cuerpo: int, cabeza: int) -> void:
	_parser = parser
	_ruta = ruta_personajes
	_cache_lista = cache
	_cache_vista.set_base_path(cache.carpeta())
	visor.configurar(parser, _cache_vista)
	_descartar_movido()
	chk_mover.set_pressed_no_signal(false)
	spin_cuerpo.min_value = 1
	spin_cuerpo.max_value = maxi(1, parser.body_data.size())
	spin_cabeza.min_value = 1
	spin_cabeza.max_value = maxi(1, parser.head_data.size())
	spin_cabeza.set_value_no_signal(cabeza)
	opt_direccion.select(2)
	visor.cabeza = cabeza
	visor.direccion = 2
	_poner_cuerpo(cuerpo)
	popup_centered_clamped(Vector2i(560, 620), 0.95)

func hay_cambios() -> bool:
	return _desp != _guardado or not _nuevas.is_empty()

func desplazamiento() -> Vector2i:
	return _desp

func cuerpo_actual() -> int:
	return _cuerpo

func mover(d: Vector2i) -> void:
	_desp += d
	_refrescar()

func deshacer() -> void:
	_desp = _guardado
	_descartar_movido()
	_refrescar()

# Mueve el dibujo de la dirección que se ve; false si no se puede
func mover_cuerpo(d: Vector2i) -> bool:
	var movido := _movido.duplicate()
	movido[visor.direccion] += d
	var imagenes: Variant = _componer(movido)
	if imagenes == null:
		lbl_aviso.text = "No se puede mover más: el dibujo se saldría de su fotograma."
		return false
	_movido = movido
	for file: int in _nuevas:
		if not imagenes.has(file): _cache_vista.olvidar(file)
	_nuevas = imagenes
	for file: int in _nuevas:
		_cache_vista.reemplazar(file, _nuevas[file])
	_refrescar()
	var comparten := MoverCuerpo.otros_cuerpos(_parser, _cuerpo, MoverCuerpo.rects(_parser, _cuerpo, visor.direccion))
	lbl_aviso.text = "Este dibujo solo lo usa este cuerpo." if comparten.is_empty() else "⚠ También cambia en los cuerpos: %s" % ", ".join(comparten.slice(0, 12).map(str))
	return true

# Las imágenes con todo lo movido; null si algo no se puede
func _componer(movido: Array[Vector2i]) -> Variant:
	var imagenes := {}
	for dir in 4:
		if movido[dir] == Vector2i.ZERO: continue
		var propios := MoverCuerpo.rects(_parser, _cuerpo, dir)
		for file: int in propios:
			if not _originales.has(file):
				var ruta := _cache_vista.ruta(file)
				# Godot no sabe escribir BMP
				if ruta.get_extension().to_lower() != "png": return null
				_originales[file] = Image.load_from_file(ruta)
			var ajenos := []
			for otra in 4:
				if otra != dir: ajenos.append_array(MoverCuerpo.rects(_parser, _cuerpo, otra).get(file, []))
			var img := MoverCuerpo.desplazar(imagenes.get(file, _originales[file]), propios[file], ajenos, movido[dir])
			if img == null: return null
			imagenes[file] = img
	return imagenes

func _descartar_movido() -> void:
	_movido = [Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO]
	for file: int in _nuevas:
		_cache_vista.olvidar(file)
	_nuevas = {}
	_originales = {}

# Las copias van junto a la carpeta de gráficos, no dentro: el empaquetador se las llevaría
func _guardar_imagenes() -> Error:
	var copias := _cache_vista.carpeta().trim_suffix("/") + "_originales"
	for file: int in _nuevas:
		var ruta := _cache_vista.ruta(file)
		var copia := copias.path_join(ruta.get_file())
		if not FileAccess.file_exists(copia):
			DirAccess.make_dir_recursive_absolute(copias)
			var error := DirAccess.copy_absolute(ruta, copia)
			if error != OK: return error
		var error: Error = _nuevas[file].save_png(ruta)
		if error != OK: return error
	return OK

func guardar() -> Error:
	var cuerpo_movido := not _nuevas.is_empty()
	var error := _guardar_imagenes()
	if error != OK:
		lbl_aviso.text = "❌ No se pudo guardar la imagen (%s). ¿Está abierta o es de solo lectura?" % error_string(error)
		return error
	_descartar_movido()
	if cuerpo_movido:
		_cache_lista.clear()
	if _desp != _guardado:
		error = _parser.save_head_offset(_ruta, _cuerpo, _desp.x, _desp.y)
		if error != OK:
			lbl_aviso.text = "❌ No se pudo guardar %s (%s). ¿Está abierto o es de solo lectura?" % [_ruta.get_file(), error_string(error)]
			return error
		_guardado = _desp
		_parser.body_data[_cuerpo].headoffsetx = _desp.x
		_parser.body_data[_cuerpo].headoffsety = _desp.y
	_refrescar()
	lbl_aviso.text = "✔ Guardado. Para verlo en el juego hay que volver a empaquetar."
	return OK

func elegir_cuerpo(id: int) -> void:
	if id == _cuerpo: return
	# Hasta que se confirme, el número sigue siendo el del cuerpo actual
	spin_cuerpo.set_value_no_signal(_cuerpo)
	_con_permiso(_poner_cuerpo.bind(id))

# Ejecuta la acción; con cambios pendientes, solo si se descartan
func _con_permiso(accion: Callable) -> void:
	if not hay_cambios():
		accion.call()
		return
	_al_descartar = func():
		deshacer()
		accion.call()
	confirmacion.popup_centered()

func _poner_cuerpo(id: int) -> void:
	_cuerpo = id
	_descartar_movido()
	var body: Dictionary = _parser.body_data.get(id, {})
	_desp = Vector2i(body.get("headoffsetx", 0), body.get("headoffsety", 0))
	_guardado = _desp
	spin_cuerpo.set_value_no_signal(id)
	visor.cuerpo = id
	lbl_aviso.text = "Cambia para todas las cabezas de este cuerpo."
	_refrescar()

func _refrescar() -> void:
	visor.desplazamiento = _desp
	var m := _movido[visor.direccion]
	var que := "Cuerpo movido (%s): %d, %d" % [opt_direccion.get_item_text(visor.direccion), m.x, m.y] if chk_mover.button_pressed else "Cabeza: %d, %d" % [_desp.x, _desp.y]
	lbl_desp.text = "%s%s   (flechas: 1 px, con Mayús: 5 px)" % [que, "  *" if hay_cambios() else ""]

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var d: Vector2i = {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}.get(event.keycode, Vector2i.ZERO)
	if d != Vector2i.ZERO:
		var paso := d * (5 if event.shift_pressed else 1)
		if chk_mover.button_pressed:
			mover_cuerpo(paso)
		else:
			mover(paso)
		set_input_as_handled()
