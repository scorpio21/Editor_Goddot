# Editar la posición de la cabeza: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Clic derecho en un grh, «Editar», y ajustar la cabeza sobre el cuerpo guardando en `Personajes.ind`.

**Architecture:** El parser aprende a leer y escribir `Personajes.ind`. Un control aparte dibuja cuerpo y cabeza con la fórmula del cliente, y una ventana lo maneja. `main.gd` solo añade el menú.

**Tech Stack:** Godot 4.7, GDScript. Sin dependencias nuevas.

**Spec:** `docs/superpowers/specs/2027-01-01-editar-cabeza-design.md`

## Global Constraints
- Textos de la interfaz en español.
- Direcciones en el orden del cliente: 0 Norte, 1 Este, 2 Sur, 3 Oeste.
- Solo se escriben los 4 bytes del desplazamiento del cuerpo elegido; el resto del archivo no cambia.
- Copia antes de escribir: `Personajes.ind.bak` (no se pisa si ya existe).
- Sin commit ni push salvo que el usuario lo pida.
- Pruebas: `K:\Godot_v4.6.1\Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/<prueba>.gd`, esperado `OK`.

## Formato de `Personajes.ind`
Cabecera de 263 bytes, `int16` con el número de cuerpos y un registro por cuerpo desde el 1:
4 grh de caminata (`int32`, o `int16` en clientes antiguos) y `HeadOffsetX`, `HeadOffsetY` (`int16` con signo).
El de AOSpain: 667 cuerpos, 20 bytes por registro, 13605 bytes.

## Dibujo (igual que `DDrawTransGrhtoSurface` con Center=1)
Para un fotograma de `w`×`h` en la posición `(x, y)` de la casilla:
`x -= w/2 - 16` si `w != 32`; `y -= h - 32` si `h != 32` (división entera hacia abajo).
El cuerpo va en `(0, 0)` y la cabeza en `(HeadOffsetX, HeadOffsetY)`; primero el cuerpo.

## Review Focus
- Cerrar la ventana o cambiar de cuerpo sin guardar: debe preguntar (tarea 3).
- `Personajes.ind` abierto por otro programa o de solo lectura: aviso, sin perder el ajuste (tarea 1).
- Cuerpo o cabeza con grh 0 o sin imagen en una dirección: se dibuja lo que haya, sin error (tarea 2).
- Carpeta `Init` sin `Personajes.ind` o sin `Cabezas.ind`: mensaje que nombra el archivo (tarea 4).
- Archivo que no cuadra con ningún tamaño de registro: no se carga ni se escribe (tarea 1).

---

### Task 1: Leer y guardar `Personajes.ind`

**Files:** Modify `AOParser.gd`; Create `tests/test_personajes.gd` (mismo estilo que `tests/test_parser.gd`).

**Interfaces (Produces):**
- `load_personajes_ind(path: String) -> bool`: rellena `body_data[id] = {"walk": [g, g, g, g], "headoffsetx": int, "headoffsety": int}`.
- `save_head_offset(path: String, body_id: int, x: int, y: int) -> Error`

- [ ] **Step 1: Pruebas que fallan**, con archivos de 2 cuerpos creados en `user://`:
  - 32 bits: `check(p.body_data[1] == {"walk": [70001, 2, 3, 4], "headoffsetx": 0, "headoffsety": -38}, "cuerpo 32 bits")`
  - 16 bits: los mismos campos con grh `[5, 6, 7, 8]`.
  - `save_head_offset(ruta, 2, -3, -40) == OK`; al recargar, cuerpo 2 = `(-3, -40)`, el archivo mide igual, difiere en 4 bytes como mucho y existe `ruta + ".bak"` con el contenido anterior.
  - Segunda escritura: el `.bak` sigue siendo el primero.
  - Tamaño que no cuadra → `load_personajes_ind` es `false`; `body_id` 0 o 3 → `ERR_INVALID_PARAMETER`; ruta inexistente → error distinto de `OK` y no crea el archivo.
- [ ] **Step 2:** Ejecutar `test_personajes.gd`; esperado: fallo porque las funciones no existen.
- [ ] **Step 3:** Implementar. El ancho se deduce de `(tamaño - 265) / cuerpos`: 20 o 12. Escribir con `FileAccess.READ_WRITE` y `seek`.
- [ ] **Step 4:** Ejecutar las tres pruebas; esperado `OK`.

### Task 2: Control que dibuja cuerpo y cabeza

**Files:** Create `VisorCuerpo.gd`, `tests/test_visor.gd`.

**Interfaces:**
- Consumes: `body_data` (tarea 1), `head_data[id] = [g, g, g, g]`, `grh_data`, `TextureCache.get_texture(file_num)`.
- Produces: `class_name VisorCuerpo extends Control`; `configurar(parser: AOParser, cache: TextureCache) -> void`; propiedades `cuerpo: int`, `cabeza: int`, `direccion: int`, `desplazamiento: Vector2i`, `zoom: int = 4` (cada una redibuja);
  `static func posicion(tam: Vector2i, casilla: Vector2i) -> Vector2i`.

- [ ] **Step 1: Pruebas que fallan**
  - `posicion(Vector2i(32, 32), Vector2i.ZERO) == Vector2i(0, 0)`
  - `posicion(Vector2i(64, 96), Vector2i.ZERO) == Vector2i(-16, -64)`
  - `posicion(Vector2i(25, 45), Vector2i(0, -38)) == Vector2i(4, -51)`
  - Con cuerpo, cabeza o grh inexistentes, asignar propiedades y esperar un fotograma no da error.
- [ ] **Step 2:** Ejecutar; esperado: fallo.
- [ ] **Step 3:** Implementar con `_draw` y `draw_texture_rect_region`, filtro `TEXTURE_FILTER_NEAREST`. La animación avanza por los `frames` del grh de caminata con su `speed`; la cabeza usa el primer fotograma. Una casilla de 32×32 marcada como referencia.
- [ ] **Step 4:** Ejecutar; esperado `OK`.

### Task 3: Ventana de edición

**Files:** Create `EditorCabeza.gd`, `tests/test_editor_cabeza.gd`.

**Interfaces:**
- Consumes: tareas 1 y 2.
- Produces: `class_name EditorCabeza extends Window`; `abrir(parser: AOParser, cache: TextureCache, ruta_personajes: String, cuerpo: int, cabeza: int) -> void`; `mover(d: Vector2i) -> void`; `guardar() -> Error`; `func hay_cambios() -> bool`.

Contenido: `VisorCuerpo`; `SpinBox` de cuerpo y cabeza; `OptionButton` de dirección; etiqueta «Desplazamiento: X, Y»; botones «Guardar» y «Deshacer»; aviso fijo «Cambia para todas las cabezas de este cuerpo». Flechas del teclado = 1 px; con Mayús, 5 px.

- [ ] **Step 1: Pruebas que fallan** sobre un `Personajes.ind` temporal: tras `abrir`, `hay_cambios()` es `false`; tras `mover(Vector2i(1, 0))` es `true`; `guardar() == OK` y vuelve a `false`; al recargar el archivo el valor es el nuevo; si `guardar` falla, `hay_cambios()` sigue en `true`.
- [ ] **Step 2:** Ejecutar; esperado: fallo.
- [ ] **Step 3:** Implementar. Al cerrar o cambiar de cuerpo con cambios, `ConfirmationDialog` «Hay cambios sin guardar» con «Descartar» y «Cancelar».
- [ ] **Step 4:** Ejecutar; esperado `OK`.

### Task 4: Clic derecho «Editar»

**Files:** Modify `main.gd`, `README.md`; Test `tests/test_editor_cabeza.gd`.

**Interfaces:**
- Consumes: `EditorCabeza.abrir`.
- Produces: `static func buscar_uso(parser: AOParser, grh: int) -> Dictionary`, que devuelve `{"cuerpo": id}`, `{"cabeza": id}` o `{}`. Cuenta tanto el grh de caminata como cualquiera de sus fotogramas.

- [ ] **Step 1: Pruebas que fallan:** grh de caminata → su cuerpo; fotograma de esa animación → el mismo cuerpo; grh de cabeza → `{"cabeza": id}`; grh suelto → `{}`.
- [ ] **Step 2:** Ejecutar; esperado: fallo.
- [ ] **Step 3:** Implementar. `ListResults.allow_rmb_select = true` e `item_clicked` con el botón derecho abren un `PopupMenu` con «Editar», solo con los formatos de gráficos. Se cargan `Personajes.ind` y `Cabezas.ind` de `init_dir` con `buscar()`. Lo que no se deduzca del grh empieza en 1.
- [ ] **Step 4:** Ejecutar todas las pruebas; esperado `OK`.
- [ ] **Step 5:** Anotar la función en `README.md` y probar a mano con `I:\AospainOri\cli\Init\Graficos.ind`: la cabeza debe quedar donde se ve en el juego.
