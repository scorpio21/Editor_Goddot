extends RefCounted
class_name MoverCuerpo

## Mueve el dibujo de un cuerpo dentro de sus fotogramas, sin tocar los índices.

# Rectángulos de los fotogramas de una dirección: {file_num: [Rect2i]}
static func rects(p: AOParser, cuerpo: int, dir: int) -> Dictionary:
	var lista := {}
	var walk: Array = p.body_data.get(cuerpo, {}).get("walk", [])
	if walk.is_empty(): return lista
	var grh: Dictionary = p.grh_data.get(walk[dir], {})
	var ids: Array = grh.frames if grh.get("num_frames", 0) > 1 else [walk[dir]]
	for id: int in ids:
		var f: Dictionary = p.grh_data.get(id, {})
		if not f.has("file_num"): continue
		var r := Rect2i(f.x, f.y, f.w, f.h)
		if not lista.has(f.file_num): lista[f.file_num] = []
		if not r in lista[f.file_num]: lista[f.file_num].append(r)
	return lista

# Transparente, negro o magenta: lo que el cliente no pinta
static func _es_fondo(c: Color) -> bool:
	return c.a8 == 0 or (c.g8 == 0 and ((c.r8 == 0 and c.b8 == 0) or (c.r8 == 255 and c.b8 == 255)))

# La imagen con el dibujo de esos rectángulos movido d; null si no cabe.
# «ajenos» son fotogramas de otras direcciones, que no se deben tocar.
static func desplazar(img: Image, propios: Array, ajenos: Array, d: Vector2i) -> Image:
	var todo := Rect2i(Vector2i.ZERO, img.get_size())
	var otros := ajenos.filter(func(a: Rect2i): return not a in propios)
	var puntos := {}
	var fondo = null
	for r: Rect2i in propios:
		var dentro := r.intersection(todo)
		for y in range(dentro.position.y, dentro.end.y):
			for x in range(dentro.position.x, dentro.end.x):
				var c := img.get_pixel(x, y)
				if _es_fondo(c):
					if fondo == null: fondo = c
					continue
				var desde := Vector2i(x, y)
				# Tiene que seguir dentro de todos sus fotogramas
				if not r.has_point(desde + d) or not todo.has_point(desde + d): return null
				# Ni colarse en el de al lado, que a veces los solapa
				for b: Rect2i in propios:
					if b.has_point(desde + d) and not b.has_point(desde): return null
				for a: Rect2i in otros:
					if a.has_point(desde) or a.has_point(desde + d): return null
				puntos[desde] = c
	if fondo == null: return null
	var nueva: Image = img.duplicate()
	for desde: Vector2i in puntos:
		nueva.set_pixelv(desde, fondo)
	for desde: Vector2i in puntos:
		nueva.set_pixelv(desde + d, puntos[desde])
	return nueva

# Otros cuerpos que usan algún trozo de esos mismos rectángulos
static func otros_cuerpos(p: AOParser, cuerpo: int, propios: Dictionary) -> Array:
	var lista := []
	for id: int in p.body_data:
		if id == cuerpo: continue
		for dir in 4:
			var suyos := rects(p, id, dir)
			var comparte := suyos.keys().any(func(file: int): return propios.has(file) and suyos[file].any(
				func(a: Rect2i): return propios[file].any(func(b: Rect2i): return a.intersects(b))))
			if comparte:
				lista.append(id)
				break
	return lista
