extends Control
class_name VisorCuerpo

## Dibuja un cuerpo con su cabeza igual que el cliente (DDrawTransGrhtoSurface, Center=1).

const _CASILLA := 32

var _parser: AOParser
var _cache: TextureCache
var _tiempo := 0.0

var cuerpo := 1:
	set(v): cuerpo = v; queue_redraw()
var cabeza := 1:
	set(v): cabeza = v; queue_redraw()
var direccion := 2:
	set(v): direccion = v; queue_redraw()
var desplazamiento := Vector2i.ZERO:
	set(v): desplazamiento = v; queue_redraw()
var zoom := 4:
	set(v): zoom = v; queue_redraw()

func configurar(parser: AOParser, cache: TextureCache) -> void:
	_parser = parser
	_cache = cache
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()

# Esquina del fotograma respecto a su casilla: centrado en X y apoyado abajo
static func posicion(tam: Vector2i, casilla: Vector2i) -> Vector2i:
	var p := casilla
	if tam.x != _CASILLA: p.x -= tam.x / 2 - 16
	if tam.y != _CASILLA: p.y -= tam.y - _CASILLA
	return p

# El grh quieto que toca dibujar; {} si no existe
func _fotograma(id: int, t: float) -> Dictionary:
	var grh: Dictionary = _parser.grh_data.get(id, {})
	if grh.get("num_frames", 0) > 1:
		# La velocidad son los ms de la vuelta; AOSpain guarda 1, que no sirve
		var ms: float = grh.speed / grh.num_frames
		if ms < 10.0: ms = 100.0
		var i := int(t * 1000.0 / ms) % int(grh.num_frames)
		grh = _parser.grh_data.get(grh.frames[i], {})
	return grh

# Lo que se dibuja, en orden: {"grh", "pos"} en píxeles sin ampliar
func partes() -> Array:
	var lista := []
	if not _parser: return lista
	var body: Dictionary = _parser.body_data.get(cuerpo, {})
	if body.has("walk"):
		var g := _fotograma(body.walk[direccion], _tiempo)
		if not g.is_empty():
			lista.append({"grh": g, "pos": posicion(Vector2i(g.w, g.h), Vector2i.ZERO)})
	if _parser.head_data.has(cabeza):
		var g := _fotograma(_parser.head_data[cabeza][direccion], 0.0)
		if not g.is_empty():
			lista.append({"grh": g, "pos": posicion(Vector2i(g.w, g.h), desplazamiento)})
	return lista

func _process(delta: float) -> void:
	_tiempo += delta
	queue_redraw()

func _draw() -> void:
	var origen := Vector2(roundf(size.x / 2.0) - 16 * zoom, roundf(size.y * 0.75) - 16 * zoom)
	draw_rect(Rect2(origen, Vector2.ONE * _CASILLA * zoom), Color(0.9, 0.7, 0.2, 0.6), false, 1.0)
	for parte: Dictionary in partes():
		var g: Dictionary = parte.grh
		var tex := _cache.get_texture(g.file_num)
		if tex:
			var tam := Vector2(g.w, g.h)
			draw_texture_rect_region(tex, Rect2(origen + Vector2(parte.pos) * zoom, tam * zoom), Rect2(Vector2(g.x, g.y), tam))
