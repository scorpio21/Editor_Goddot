extends RefCounted
class_name AOParser

var grh_data: Dictionary = {}
var body_data: Dictionary = {}
var head_data: Dictionary = {}
var weapon_data: Dictionary = {}
var shield_data: Dictionary = {}

func clear_all():
	grh_data.clear()
	body_data.clear()
	head_data.clear()
	weapon_data.clear()
	shield_data.clear()

func clear_grh(): grh_data.clear()
func clear_bodies(): body_data.clear()
func clear_heads(): head_data.clear()
func clear_weapons(): weapon_data.clear()
func clear_shields(): shield_data.clear()

# ----------------- [ GRHS ] -----------------
func load_grh_ini(path: String) -> bool:
	clear_grh()
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return false
	
	while not file.eof_reached():
		var line = file.get_line().strip_edges()
		if line.begins_with("Grh") and "=" in line:
			var parts = line.split("=", false, 1)
			if parts.size() < 2: continue
			var id_str = parts[0].replace("Grh", "")
			if not id_str.is_valid_int(): continue
			
			var id = id_str.to_int()
			var data_str = parts[1].split("-")
			if data_str.size() == 0: continue
			
			var num_frames = data_str[0].to_int()
			if num_frames == 1 and data_str.size() >= 6:
				grh_data[id] = {
					"num_frames": 1,
					"file_num": data_str[1].to_int(),
					"x": data_str[2].to_int(),
					"y": data_str[3].to_int(),
					"w": data_str[4].to_int(),
					"h": data_str[5].to_int()
				}
			elif num_frames > 1 and data_str.size() > num_frames:
				var frames = []
				for i in range(num_frames):
					frames.append(data_str[1 + i].to_int())
				var speed = data_str[1 + num_frames].to_float()
				grh_data[id] = {
					"num_frames": num_frames,
					"frames": frames,
					"speed": speed
				}
	return true

# Bytes de cada campo: [número de Grh, imagen, fotograma, velocidad]
const _FORMATOS_IND := [
	[4, 4, 4, 4], # moderno (Argentum 20)
	[2, 2, 2, 2], # antiguo
	[4, 2, 4, 2], # AOSpain
]

func load_grh_ind(path: String) -> bool:
	clear_grh()
	var datos := FileAccess.get_file_as_bytes(path)
	if datos.size() < 8: return false

	# Con cabecera de texto los datos empiezan en 273; sin ella, tras versión y total
	var con_cabecera := datos.slice(0, 15).get_string_from_ascii() == "Argentum Online"
	var inicio := 273 if con_cabecera else 8
	var total := 0 if con_cabecera else datos.decode_u32(4)

	# Primero los formatos conocidos y después el resto de combinaciones
	var formatos := _FORMATOS_IND.duplicate()
	for n in 16:
		formatos.append([2 + (n & 1) * 2, 2 + (n & 2), 2 + (n >> 2 & 1) * 2, 2 + (n >> 2 & 2)])

	# El formato bueno es el que lee el archivo entero sin datos imposibles
	for formato in formatos:
		var leidos := _leer_grh_ind(datos, inicio, total, formato)
		if not leidos.is_empty():
			grh_data = leidos
			return true
	return false

# Devuelve {} si el archivo no encaja con ese formato
func _leer_grh_ind(datos: PackedByteArray, p: int, total: int, formato: Array) -> Dictionary:
	var ancho_grh: int = formato[0]
	var ancho_file: int = formato[1]
	var ancho_frame: int = formato[2]
	var ancho_speed: int = formato[3]
	var leidos := {}

	while p < datos.size():
		if p + ancho_grh + 2 > datos.size(): return {}
		var grh := _entero(datos, p, ancho_grh)
		var num_frames := datos.decode_u16(p + ancho_grh)
		p += ancho_grh + 2
		if grh <= 0 or grh > 2000000 or num_frames <= 0 or num_frames >= 1000: return {}

		var largo := num_frames * ancho_frame + ancho_speed if num_frames > 1 else ancho_file + 8
		if p + largo > datos.size(): return {}

		if num_frames > 1:
			var frames := []
			for i in num_frames:
				frames.append(_entero(datos, p + i * ancho_frame, ancho_frame))
			var s := p + num_frames * ancho_frame
			var speed: float = datos.decode_float(s) if ancho_speed == 4 else float(datos.decode_u16(s))
			leidos[grh] = {"num_frames": num_frames, "frames": frames, "speed": speed}
		else:
			var r := p + ancho_file
			leidos[grh] = {
				"num_frames": 1,
				"file_num": _entero(datos, p, ancho_file),
				"x": datos.decode_u16(r), "y": datos.decode_u16(r + 2),
				"w": datos.decode_u16(r + 4), "h": datos.decode_u16(r + 6)
			}
		p += largo
		if grh == total: break
	return leidos

func _entero(datos: PackedByteArray, p: int, ancho: int) -> int:
	return datos.decode_u16(p) if ancho == 2 else datos.decode_u32(p)

# ----------------- [ CUERPOS ] -----------------
func load_cuerpos_dat(path: String) -> bool:
	clear_bodies()
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return false
	
	var current_id = -1
	var body_info = {}
	
	while not file.eof_reached():
		var line = file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("'") or line.begins_with(";"): continue
		
		if line.begins_with("[BODY") and line.ends_with("]"):
			if current_id != -1 and not body_info.is_empty():
				body_data[current_id] = body_info.duplicate()
			
			var id_str = line.trim_prefix("[BODY").trim_suffix("]").strip_edges()
			if id_str.is_valid_int():
				current_id = id_str.to_int()
				body_info = {}
			else:
				current_id = -1
				
		elif current_id != -1 and "=" in line:
			var parts = line.split("=", false, 1)
			if parts.size() < 2: continue
			var key = parts[0].strip_edges().to_lower()
			# Ignorar comentarios despues del valor e.g. 500 ' arriba
			var val_str = parts[1].split("'")[0].strip_edges() 
			var val = val_str.to_int()
			
			match key:
				"walk1": _ensure_walk_array(body_info); body_info["walk"][0] = val
				"walk2": _ensure_walk_array(body_info); body_info["walk"][1] = val
				"walk3": _ensure_walk_array(body_info); body_info["walk"][2] = val
				"walk4": _ensure_walk_array(body_info); body_info["walk"][3] = val
				"filenum": body_info["file_num"] = val
				"headoffsetx": body_info["head_offset_x"] = val
				"headoffsety": body_info["head_offset_y"] = val
				
	if current_id != -1 and not body_info.is_empty():
		body_data[current_id] = body_info
	return true

func _ensure_walk_array(dict: Dictionary) -> void:
	if not dict.has("walk"): dict["walk"] = [0, 0, 0, 0]

# ----------------- [ CABEZAS ] -----------------
func load_cabezas_ini(path: String) -> bool:
	clear_heads()
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return false
	
	var current_id = -1
	var head_info = [0, 0, 0, 0]
	
	while not file.eof_reached():
		var line = file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("'") or line.begins_with(";"): continue
		
		if line.begins_with("[HEAD") and line.ends_with("]"):
			if current_id != -1:
				head_data[current_id] = head_info.duplicate()
				
			var id_str = line.trim_prefix("[HEAD").trim_suffix("]").strip_edges()
			if id_str.is_valid_int():
				current_id = id_str.to_int()
				head_info = [0, 0, 0, 0]
			else:
				current_id = -1
				
		elif current_id != -1 and "=" in line:
			var parts = line.split("=", false, 1)
			if parts.size() < 2: continue
			var key = parts[0].strip_edges().to_lower()
			var val_str = parts[1].split("'")[0].strip_edges() 
			var val = val_str.to_int()
			
			match key:
				"head1": head_info[0] = val
				"head2": head_info[1] = val
				"head3": head_info[2] = val
				"head4": head_info[3] = val
				
	if current_id != -1:
		head_data[current_id] = head_info
	return true

# ----------------- [ EQUIPAMIENTO ] -----------------
func load_equip_dat(path: String, is_weapon: bool) -> bool:
	if is_weapon: clear_weapons()
	else: clear_shields()
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return false
	
	var current_id = -1
	var info = {}
	
	while not file.eof_reached():
		var line = file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("'") or line.begins_with(";"): continue
		
		if line.begins_with("[") and line.ends_with("]"):
			if current_id != -1 and not info.is_empty():
				if is_weapon: weapon_data[current_id] = info.duplicate()
				else: shield_data[current_id] = info.duplicate()
			
			var upper = line.to_upper()
			var id_str = ""
			if upper.begins_with("[ARMA"): id_str = upper.trim_prefix("[ARMA").trim_suffix("]").strip_edges()
			elif upper.begins_with("[ESC"): id_str = upper.trim_prefix("[ESC").trim_suffix("]").strip_edges()
			elif upper.begins_with("[SHIELD"): id_str = upper.trim_prefix("[SHIELD").trim_suffix("]").strip_edges()
			
			if id_str.is_valid_int():
				current_id = id_str.to_int()
				info = {}
			else:
				current_id = -1
				
		elif current_id != -1 and "=" in line:
			var parts = line.split("=", false, 1)
			if parts.size() < 2: continue
			var key = parts[0].strip_edges().to_lower()
			var val_str = parts[1].split("'")[0].strip_edges() 
			var val = val_str.to_int()
			
			match key:
				"dir1", "walk1": _ensure_walk_array(info); info["walk"][0] = val
				"dir2", "walk2": _ensure_walk_array(info); info["walk"][1] = val
				"dir3", "walk3": _ensure_walk_array(info); info["walk"][2] = val
				"dir4", "walk4": _ensure_walk_array(info); info["walk"][3] = val
				"filenum": info["file_num"] = val
				
	if current_id != -1 and not info.is_empty():
		if is_weapon: weapon_data[current_id] = info
		else: shield_data[current_id] = info
	return true

func load_cabezas_ind(path: String) -> bool:
	clear_heads()
	var f = FileAccess.open(path, FileAccess.READ)
	if not f: return false
	
	# Skip headers (tCabecera = String * 255 + CRC Long + MagicWord Long)
	var _head_data_bin = f.get_buffer(255) # MisCabeceras (255 chars)
	var _crc = f.get_32()
	var _magic_word = f.get_32()
	
	var num_heads = f.get_16()
	
	# Cada cabeza son 4 índices, de 16 o 32 bits según la versión del cliente
	var es_32: bool = f.get_length() - f.get_position() >= num_heads * 16

	for i in range(1, num_heads + 1):
		var head := []
		for j in 4:
			head.append(f.get_32() if es_32 else f.get_16())
		head_data[i] = head
	return true

# ----------------- [ PERSONAJES.IND ] -----------------
# Cabecera de 263 bytes, número de cuerpos y un registro por cuerpo:
# 4 grh de caminata y el desplazamiento de la cabeza (X, Y)
const _INICIO_PERSONAJES := 265

# Bytes por registro (20 o 12); 0 si el archivo no cuadra
func _ancho_personajes(datos: PackedByteArray) -> int:
	if datos.size() < _INICIO_PERSONAJES: return 0
	var n := datos.decode_u16(_INICIO_PERSONAJES - 2)
	for ancho: int in [20, 12]:
		if n > 0 and datos.size() == _INICIO_PERSONAJES + n * ancho:
			return ancho
	return 0

func load_personajes_ind(path: String) -> bool:
	clear_bodies()
	var datos := FileAccess.get_file_as_bytes(path)
	var ancho := _ancho_personajes(datos)
	if ancho == 0: return false
	var ancho_grh := (ancho - 4) / 4
	for i in datos.decode_u16(_INICIO_PERSONAJES - 2):
		var p := _INICIO_PERSONAJES + i * ancho
		var walk := []
		for j in 4:
			walk.append(_entero(datos, p + j * ancho_grh, ancho_grh))
		body_data[i + 1] = {
			"walk": walk,
			"headoffsetx": datos.decode_s16(p + ancho - 4),
			"headoffsety": datos.decode_s16(p + ancho - 2)
		}
	return true

# Cambia solo los 4 bytes del desplazamiento; antes deja una copia en .bak
func save_head_offset(path: String, body_id: int, x: int, y: int) -> Error:
	var datos := FileAccess.get_file_as_bytes(path)
	var ancho := _ancho_personajes(datos)
	if ancho == 0: return ERR_FILE_CORRUPT if not datos.is_empty() else ERR_FILE_NOT_FOUND
	if body_id < 1 or body_id > datos.decode_u16(_INICIO_PERSONAJES - 2): return ERR_INVALID_PARAMETER
	if not FileAccess.file_exists(path + ".bak"):
		var copia := DirAccess.copy_absolute(path, path + ".bak")
		if copia != OK: return copia
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if not f: return FileAccess.get_open_error()
	f.seek(_INICIO_PERSONAJES + body_id * ancho - 4)
	f.store_16(x & 0xFFFF)
	f.store_16(y & 0xFFFF)
	f.close()
	return OK
