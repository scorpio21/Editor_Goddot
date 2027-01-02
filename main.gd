extends Control

# Rutas por defecto (assets incluidos en el proyecto)
const INIT_PATH   := "res://assets/Init"
const GFX_PATH    := "res://assets/Graficos"

var parser    := AOParser.new()
var tex_cache := TextureCache.new()

# Carpetas en uso; se recuerdan en ruta_config
var init_dir    := INIT_PATH
var gfx_dir     := GFX_PATH
var gfx_manual  := false  # true si se fijó en Configuración
var ruta_config := "user://rutas.cfg"
var dialogo     := FileDialog.new()
var dialogo_gfx := FileDialog.new()
var editor      := EditorCabeza.new()
var menu        := PopupMenu.new()
var grh_menu    := 0  # grh sobre el que se abrió el menú

# Referencias UI a la escena principal
@onready var opt_format:     OptionButton     = $Root/TopBar/TopHB/OptFormat
@onready var btn_load:       Button           = $Root/TopBar/TopHB/BtnLoad
@onready var spin_search:    SpinBox          = $Root/TopBar/TopHB/SpinSearch
@onready var btn_search:     Button           = $Root/TopBar/TopHB/BtnSearch
@onready var btn_help:       Button           = $Root/TopBar/TopHB/BtnHelp
@onready var lbl_status:     Label            = $Root/TopBar/TopHB/LblStatus
@onready var list_results:   ItemList         = $Root/Body/ListResults
@onready var preview_scroll: ScrollContainer  = $Root/Body/PreviewScroll
@onready var preview_grid:   GridContainer    = $Root/Body/PreviewScroll/PreviewGrid
@onready var help_dialog:    AcceptDialog     = $HelpDialog
@onready var config_dialog:  AcceptDialog     = $ConfigDialog
@onready var txt_graficos:   LineEdit         = $ConfigDialog/Caja/RutaGraficos

# Mapa de formato → ruta de archivo
const ARCHIVOS := {
	0: "Graficos.Ini",
	1: "Graficos.ind",
	2: "cuerpos.dat",
	3: "cabezas.ini",
	4: "Cabezas.ind",
	5: "Armas.dat",
	6: "Escudos.dat"
}

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ruta_config) == OK:
		var init: String = cfg.get_value("rutas", "init", INIT_PATH)
		var gfx: String = cfg.get_value("rutas", "graficos", GFX_PATH)
		if DirAccess.dir_exists_absolute(init): init_dir = init
		if DirAccess.dir_exists_absolute(gfx):
			gfx_dir = gfx
			gfx_manual = cfg.get_value("rutas", "manual", false)
	tex_cache.set_base_path(gfx_dir)
	txt_graficos.text = gfx_dir
	btn_help.pressed.connect(help_dialog.popup_centered)

	dialogo.access = FileDialog.ACCESS_FILESYSTEM
	dialogo.use_native_dialog = true
	dialogo.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialogo.file_selected.connect(_on_archivo_elegido)
	add_child(dialogo)

	dialogo_gfx.access = FileDialog.ACCESS_FILESYSTEM
	dialogo_gfx.use_native_dialog = true
	dialogo_gfx.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	dialogo_gfx.title = "Elegir la carpeta de gráficos"
	dialogo_gfx.dir_selected.connect(_on_graficos_elegidos)
	config_dialog.add_child(dialogo_gfx)

	add_child(editor)
	menu.add_item("Editar", 0)
	menu.id_pressed.connect(func(_id: int): editar_grh(grh_menu))
	add_child(menu)
	list_results.allow_rmb_select = true
	list_results.item_clicked.connect(_on_item_clicked)

# ─── Carpetas ────────────────────────────────────────────────────────────────

# Ruta de un archivo o subcarpeta sin distinguir mayúsculas; "" si no está
static func buscar(carpeta: String, nombre: String) -> String:
	for real in DirAccess.get_files_at(carpeta) + DirAccess.get_directories_at(carpeta):
		if real.to_lower() == nombre.to_lower():
			return carpeta.path_join(real)
	return ""

func _on_elegir_pressed() -> void:
	dialogo.title = "Elegir archivo"
	dialogo.filters = PackedStringArray(["*.ini, *.ind, *.dat ; Archivos de AO", "* ; Todos"])
	dialogo.popup_centered_ratio(0.7)

# Formato que corresponde a ese nombre de archivo (p. ej. OldGraficos.ind); -1 si no se reconoce
static func detectar_formato(path: String) -> int:
	var nombre := path.get_file().to_lower()
	for i: int in ARCHIVOS:
		var conocido: String = ARCHIVOS[i].to_lower()
		if nombre.get_extension() == conocido.get_extension() and nombre.get_basename().contains(conocido.get_basename()):
			return i
	return -1

func _on_archivo_elegido(path: String) -> void:
	var formato := detectar_formato(path)
	if formato >= 0:
		opt_format.select(formato)

	var carpeta := path.get_base_dir()
	if carpeta != init_dir:
		init_dir = carpeta
		parser.clear_all()

	# En un cliente AO, Graficos está al lado de Init
	var encontrada := gfx_manual or _usar_graficos_de_init()
	_guardar_rutas()
	_cargar(path)
	if not encontrada:
		config_dialog.popup_centered.call_deferred()

# ─── Configuración ───────────────────────────────────────────────────────────

func _on_config_pressed() -> void:
	config_dialog.popup_centered()

func _on_examinar_pressed() -> void:
	dialogo_gfx.popup_centered_ratio(0.7)

func _on_graficos_elegidos(carpeta: String) -> void:
	gfx_manual = true
	_usar_graficos(carpeta)

func _on_graficos_auto() -> void:
	gfx_manual = false
	_usar_graficos_de_init()
	_guardar_rutas()

func _usar_graficos_de_init() -> bool:
	var gfx := buscar(init_dir.get_base_dir(), "Graficos")
	if gfx.is_empty():
		return false
	_usar_graficos(gfx)
	return true

func _usar_graficos(carpeta: String) -> void:
	gfx_dir = carpeta
	tex_cache.set_base_path(gfx_dir)
	txt_graficos.text = gfx_dir
	_guardar_rutas()
	# Redibujar lo que se esté viendo con los gráficos nuevos
	var elegidos := list_results.get_selected_items()
	if not elegidos.is_empty():
		_on_item_selected(elegidos[0])

func _guardar_rutas() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("rutas", "init", init_dir)
	cfg.set_value("rutas", "graficos", gfx_dir)
	cfg.set_value("rutas", "manual", gfx_manual)
	cfg.save(ruta_config)

# ─── Carga ───────────────────────────────────────────────────────────────────

func _on_load_pressed() -> void:
	var file: String = ARCHIVOS[opt_format.selected]
	var path := buscar(init_dir, file)
	_cargar(path if not path.is_empty() else init_dir.path_join(file))

func _cargar(path: String) -> void:
	list_results.clear()
	_clear_preview()

	var idx  := opt_format.selected
	var file := path.get_file()
	var ok   := false

	lbl_status.text = "Cargando %s…" % file

	# Si se eligen cabezas, cuerpos o equipo, necesitamos graficos cargados para mostrar sprites
	if idx >= 2 and parser.grh_data.is_empty():
		lbl_status.text = "Cargando %s automáticamente…" % ARCHIVOS[0]
		var grh_ok := parser.load_grh_ini(buscar(init_dir, ARCHIVOS[0]))
		if not grh_ok:
			# Intentar con .ind como fallback
			parser.load_grh_ind(buscar(init_dir, ARCHIVOS[1]))

	match idx:
		0: ok = parser.load_grh_ini(path)
		1: ok = parser.load_grh_ind(path)
		2: ok = parser.load_cuerpos_dat(path)
		3: ok = parser.load_cabezas_ini(path)
		4: ok = parser.load_cabezas_ind(path)
		5: ok = parser.load_equip_dat(path, true)
		6: ok = parser.load_equip_dat(path, false)


	if not ok:
		lbl_status.text = "❌ Error: no se pudo cargar '%s'" % file
		lbl_status.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
		return

	lbl_status.add_theme_color_override("font_color", Color(0.5, 0.9, 0.5))

	var dict   := _get_current_dict()
	var keys   := dict.keys()
	keys.sort()
	for i in keys.size():
		var id = keys[i]
		var txt = "ID %d" % id
		
		# Determinar si tiene animación insertada
		var is_anim = false
		match idx:
			0, 1:
				is_anim = dict[id].has("num_frames") and dict[id].num_frames > 1
			2, 5, 6:
				if dict[id].has("walk"):
					for gid in dict[id].walk:
						if parser.grh_data.has(gid) and parser.grh_data[gid].has("num_frames") and parser.grh_data[gid].num_frames > 1:
							is_anim = true
							break
			3, 4:
				for gid in dict[id]:
					if parser.grh_data.has(gid) and parser.grh_data[gid].has("num_frames") and parser.grh_data[gid].num_frames > 1:
						is_anim = true
						break
						
		if is_anim:
			txt += "  ---> Anim"
			
		list_results.add_item(txt)
		list_results.set_item_metadata(i, id)
	lbl_status.text = "✔ %d entradas | Grhs: %d" % [keys.size(), parser.grh_data.size()]

# ─── Diccionario activo ───────────────────────────────────────────────────────

func _get_current_dict() -> Dictionary:
	match opt_format.selected:
		0, 1: return parser.grh_data
		2:    return parser.body_data
		3, 4: return parser.head_data
		5:    return parser.weapon_data
		_:    return parser.shield_data

# ─── Búsqueda ────────────────────────────────────────────────────────────────

func _on_search_pressed() -> void:
	var id  := int(spin_search.value)
	var dic := _get_current_dict()
	_clear_preview()
	if dic.has(id):
		_show_preview(id)
	else:
		lbl_status.text = "ID %d no encontrado" % id

func _on_item_selected(index: int) -> void:
	var id := int(list_results.get_item_metadata(index))
	_clear_preview()
	_show_preview(id)

# ─── Editar la cabeza ────────────────────────────────────────────────────────

func _on_item_clicked(index: int, _posicion: Vector2, boton: int) -> void:
	# Solo en las listas de gráficos
	if boton != MOUSE_BUTTON_RIGHT or opt_format.selected > 1:
		return
	grh_menu = int(list_results.get_item_metadata(index))
	menu.position = Vector2i(get_screen_position() + get_global_mouse_position())
	menu.reset_size()
	menu.popup()

# Cuerpo o cabeza que usa ese grh, por la animación o por uno de sus fotogramas
static func buscar_uso(p: AOParser, grh: int) -> Dictionary:
	var usa := func(ids: Array) -> bool:
		for id: int in ids:
			if id == grh or grh in p.grh_data.get(id, {}).get("frames", []):
				return true
		return false
	for id: int in p.body_data:
		if usa.call(p.body_data[id].get("walk", [])):
			return {"cuerpo": id}
	for id: int in p.head_data:
		if usa.call(p.head_data[id]):
			return {"cabeza": id}
	return {}

func editar_grh(grh: int) -> void:
	# Parser propio para no pisar lo que se está viendo en la lista
	var datos := AOParser.new()
	datos.grh_data = parser.grh_data
	var ruta := buscar(init_dir, "Personajes.ind")
	if ruta.is_empty() or not datos.load_personajes_ind(ruta):
		_error("No se pudo cargar Personajes.ind en %s" % init_dir)
		return
	if not datos.load_cabezas_ind(buscar(init_dir, "Cabezas.ind")) or datos.head_data.is_empty():
		_error("No se pudo cargar Cabezas.ind en %s" % init_dir)
		return
	var uso := buscar_uso(datos, grh)
	editor.abrir(datos, tex_cache, ruta, uso.get("cuerpo", 1), uso.get("cabeza", 1))

func _error(texto: String) -> void:
	lbl_status.text = "❌ " + texto
	lbl_status.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))

# ─── Preview ─────────────────────────────────────────────────────────────────

func _clear_preview() -> void:
	for c in preview_grid.get_children():
		c.queue_free()

func _show_preview(id: int) -> void:
	var idx := opt_format.selected
	
	match idx:
		0, 1:
			if parser.grh_data.has(id):
				_add_grh_card(parser.grh_data[id], "Grh %d" % id)
		2, 5, 6:
			var dic = _get_current_dict()
			if not dic.has(id):
				return
			var body: Dictionary = dic[id]
			var dirs := ["Norte", "Este", "Sur", "Oeste"]
			if body.has("walk"):
				for i in 4:
					var gid: int = body.walk[i]
					if parser.grh_data.has(gid):
						_add_grh_card(parser.grh_data[gid], dirs[i] + " (id %d)" % gid)
			elif body.has("file_num"):
				var fake_grh = {
					"num_frames": 1,
					"file_num": body.file_num,
					"x": 0, "y": 0,
					"w": 0, "h": 0 
				}
				_add_grh_card(fake_grh, "Común (File %d)" % body.file_num)
		3, 4:
			if not parser.head_data.has(id):
				return
			var head: Array = parser.head_data[id]
			var dirs := ["Norte", "Este", "Sur", "Oeste"]
			for i in 4:
				var gid: int = head[i]
				if parser.grh_data.has(gid):
					_add_grh_card(parser.grh_data[gid], dirs[i] + " (id %d)" % gid)

func _add_grh_card(grh: Dictionary, titulo: String) -> void:
	var card := PanelContainer.new()
	var vb   := VBoxContainer.new()
	card.add_child(vb)

	# Título
	var lbl := Label.new()
	lbl.text = titulo
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	vb.add_child(lbl)

	# Resolver frame base (puede ser animado)
	var base_grh := grh.duplicate()
	if grh.num_frames > 1 and grh.has("frames"):
		var fid: int = grh.frames[0]
		if parser.grh_data.has(fid):
			base_grh = parser.grh_data[fid].duplicate()
		var ani_lbl := Label.new()
		ani_lbl.text = "▶ %d frames" % grh.num_frames
		ani_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ani_lbl.add_theme_color_override("font_color", Color(0.4, 0.9, 0.9))
		vb.add_child(ani_lbl)

	# TextureRect
	var tex_rect := TextureRect.new()
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.custom_minimum_size = Vector2(128, 128)

	var atlas := AtlasTexture.new()
	tex_rect.texture = atlas

	if base_grh.has("file_num"):
		var fn: int = base_grh.file_num
		var tex := tex_cache.get_texture(fn)
		if tex:
			if base_grh.w == 0 or base_grh.h == 0:
				base_grh.w = tex.get_width()
				base_grh.h = tex.get_height()
				
			atlas.atlas  = tex
			atlas.region = Rect2(base_grh.x, base_grh.y, base_grh.w, base_grh.h)
			# Metadatos de coordenadas
			var info := Label.new()
			info.text = "File:%d  %dx%d\nCoordenadas: (%d, %d)" % [fn, base_grh.w, base_grh.h, base_grh.x, base_grh.y]
			info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			info.add_theme_font_size_override("font_size", 11)
			info.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
			vb.add_child(tex_rect)
			vb.add_child(info)
			
			# -- Animación Dinámica en Vivo --
			if grh.num_frames > 1 and grh.has("frames"):
				var frames_list: Array = grh.frames
				var state := {"idx": 0}
				var timer := Timer.new()
				
				# Velcidad Base
				var fps_speed = 0.1
				if grh.has("speed") and float(grh.speed) > 0:
					fps_speed = (float(grh.speed) / grh.num_frames) / 1000.0  
					if fps_speed < 0.01: fps_speed = 0.1
				
				timer.wait_time = fps_speed 
				timer.autostart = true
				card.add_child(timer)
				
				# Controles UI de Velocidad debajo
				var spd_lbl = Label.new()
				spd_lbl.text = "Velocidad: x1.0"
				spd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				spd_lbl.add_theme_font_size_override("font_size", 11)
				spd_lbl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
				
				var spd_sld = HSlider.new()
				spd_sld.min_value = 0.1
				spd_sld.max_value = 6.0
				spd_sld.step = 0.1
				spd_sld.value = 1.0
				spd_sld.custom_minimum_size = Vector2(80, 0)
				
				vb.add_child(spd_sld)
				vb.add_child(spd_lbl)
				
				spd_sld.value_changed.connect(func(v: float):
					timer.wait_time = float(fps_speed) * (1.0 / v)
					spd_lbl.text = "Velocidad: x" + str(v)
				)
				
				timer.timeout.connect(func():
					state.idx = (state.idx + 1) % frames_list.size()
					var cfid: int = frames_list[state.idx]
					if parser.grh_data.has(cfid):
						var cg = parser.grh_data[cfid]
						var ctex = tex_cache.get_texture(cg.file_num)
						if ctex:
							var cw = ctex.get_width() if cg.w == 0 else cg.w
							var ch = ctex.get_height() if cg.h == 0 else cg.h
							atlas.atlas = ctex
							atlas.region = Rect2(cg.x, cg.y, cw, ch)
							info.text = "File:%d  %dx%d\nCoordenadas: (%d, %d)" % [cg.file_num, cw, ch, cg.x, cg.y]
				)
		else:
			var err := Label.new()
			err.text = "Gráfico no encontrado\n(file %d)" % fn
			err.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			err.add_theme_color_override("font_color", Color(0.9, 0.4, 0.4))
			vb.add_child(err)
	else:
		vb.add_child(tex_rect)

	preview_grid.add_child(card)
