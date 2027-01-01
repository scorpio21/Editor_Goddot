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

func load_grh_ind(path: String) -> bool:
	clear_grh()
	var f = FileAccess.open(path, FileAccess.READ)
	if not f: return false
	
	# Formato antiguo: cabecera de texto y todos los campos de 16 bits
	if f.get_buffer(15).get_string_from_ascii() == "Argentum Online":
		_leer_grh_ind_16(f)
		return true
	f.seek(0)

	var _version = f.get_32()
	var count = f.get_32()

	while not f.eof_reached():
		var grh = f.get_32()
		if grh <= 0: break
		
		var num_frames = f.get_16()
		if num_frames <= 0: continue
		
		if num_frames > 1:
			var frames = []
			for i in range(num_frames):
				frames.append(f.get_32())
			var speed = f.get_real()
			grh_data[grh] = {"num_frames": num_frames, "frames": frames, "speed": speed}
		else:
			var file_num = f.get_32()
			var x = f.get_16()
			var y = f.get_16()
			var w = f.get_16()
			var h = f.get_16()
			grh_data[grh] = {
				"num_frames": 1,
				"file_num": file_num,
				"x": x, "y": y, "w": w, "h": h
			}
			if grh == count: break
	return true

func _leer_grh_ind_16(f: FileAccess) -> void:
	# Cabecera (255 + CRC + MagicWord) y 5 enteros sin uso
	f.seek(263 + 10)

	while f.get_position() < f.get_length():
		var grh = f.get_16()
		var num_frames = f.get_16()
		if grh <= 0 or num_frames <= 0: break

		if num_frames > 1:
			var frames = []
			for i in range(num_frames):
				frames.append(f.get_16())
			grh_data[grh] = {"num_frames": num_frames, "frames": frames, "speed": f.get_16()}
		else:
			grh_data[grh] = {
				"num_frames": 1,
				"file_num": f.get_16(),
				"x": f.get_16(), "y": f.get_16(),
				"w": f.get_16(), "h": f.get_16()
			}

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
