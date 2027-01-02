# AO GRH Editor

Visor y explorador de gráficos **Grh** para clientes de [Argentum Online](https://www.argentumonline.com.ar/), implementado en **Godot 4**.

Permite cargar los índices del cliente (`graficos.ini` / `graficos.ind`), previsualizar sprites recortados desde las hojas de gráficos, reproducir animaciones y consultar cuerpos, cabezas, armas y escudos.

> Este repositorio publica el **código de la herramienta**. Los gráficos, INI y DAT de Argentum Online pertenecen a sus respectivos autores. Si redistribuyes el proyecto, usa los archivos de **tu propio cliente**.

---

## Características

- Carga de **gráficos** en formato INI e IND.
- Carga de **cuerpos**, **cabezas**, **armas** y **escudos**.
- Previsualización recortada según `file`, coordenadas `(x, y)` y tamaño.
- Soporte de hojas **PNG** y **BMP** (prioridad PNG si existen ambos).
- Máscara de transparencia en BMP: magenta `RGB(255, 0, 255)`, convención clásica de AO.
- Reproducción de Grh animados con control de velocidad.
- Búsqueda por identificador numérico.

---

## Requisitos

| Requisito | Versión / detalle |
|-----------|-------------------|
| [Godot Engine](https://godotengine.org/) | **4.7** (Forward Plus) |
| Sistema | Windows, Linux o macOS |
| Datos del cliente | Carpeta `Init` + carpeta `Graficos` de AO |

---

## Estructura del proyecto

```
Editor_Godot/
├── AOParser.gd         # Lectura de INI, IND y DAT del cliente
├── TextureCache.gd     # Carga bajo demanda de PNG/BMP + caché
├── main.gd             # Interfaz, lista, búsqueda y previsualización
├── main.tscn           # Escena principal
├── project.godot       # Configuración del proyecto Godot
├── assets/
│   ├── Init/           # graficos.ini, cabezas, cuerpos, armas, escudos…
│   └── Graficos/       # Hojas 1.png / 1.bmp, 2.png / 2.bmp, …
├── LICENSE
└── README.md
```

---

## Instalación

1. Instala [Godot 4.7](https://godotengine.org/download).
2. Clona este repositorio:

   ```bash
   git clone https://github.com/scorpio21/Editor_Goddot.git
   ```

3. Copia los archivos de tu cliente AO:

   | Origen (cliente AO) | Destino en el proyecto |
   |---------------------|------------------------|
   | `Init/graficos.ini` o `graficos.ind` | `assets/Init/` |
   | `Init/cuerpos.dat`, `cabezas.ini` / `cabezas.ind` | `assets/Init/` |
   | `Init/armas.dat`, `escudos.dat` | `assets/Init/` |
   | `Graficos/*.png` o `Graficos/*.bmp` | `assets/Graficos/` |

   Los gráficos se nombran con el número de archivo del Grh, por ejemplo `3.bmp` o `3.png`.

4. Abre la carpeta del proyecto con Godot (**Import** / **Importar**) y pulsa **Ejecutar** (`F5`).

---

## Uso

1. En **Formato**, elige el tipo de archivo (`graficos.ini`, `cuerpos.dat`, etc.).
2. Pulsa **Cargar**, o **Elegir…** para abrirlo desde cualquier carpeta (por ejemplo, la `Init` de tu cliente). La carpeta `Graficos` se busca al lado. Si no está, o si quieres usar otra, indícala en **⚙ Configuración**. Ambas se recuerdan, así que no hace falta copiar nada al proyecto.
3. Selecciona un ID en la lista o introdúcelo en **Buscar ID**.
4. En la previsualización verás:
   - el sprite recortado;
   - el archivo de origen (`File`);
   - el tamaño (`Ancho x Alto`);
   - las **coordenadas** `(x, y)` dentro de la hoja.
5. Si el Grh es una animación, aparece un control de velocidad (aprox. `x0.1`–`x6`).

Al cargar cuerpos, cabezas o equipo, el editor intenta cargar `graficos.ini` (o `graficos.ind`) de forma automática para resolver los sprites.

---

### Cuadrar la cabeza

Con los gráficos cargados, haz clic derecho en un grh de la lista y elige **Editar**. Se abre el cuerpo con su cabeza, dibujados como en el cliente de AOSpain. Las flechas mueven la cabeza 1 px (5 px con Mayús) y **Guardar** escribe el desplazamiento en `Init/Personajes.ind`, dejando antes una copia en `Personajes.ind.bak`.

El desplazamiento es por cuerpo: cambia para todas las cabezas que lleve ese cuerpo.

Si lo descentrado es el cuerpo en una dirección, activa **Mover cuerpo**: las flechas desplazan su dibujo dentro del PNG. Al guardar, la imagen original queda en la carpeta `Graficos_originales`, junto a `Graficos`. Solo funciona con PNG.

## Formatos reconocidos

| Selector | Archivo | Contenido |
|----------|---------|-----------|
| Graficos INI | `graficos.ini` | Definiciones Grh en texto |
| Graficos IND | `graficos.ind` | Definiciones Grh binarias |
| Cuerpos DAT | `cuerpos.dat` | Cuerpos y direcciones de caminata |
| Cabezas INI / IND | `cabezas.ini` / `cabezas.ind` | Cabezas por dirección |
| Armas DAT | `armas.dat` | Armas |
| Escudos DAT | `escudos.dat` | Escudos |

### Gráficos PNG y BMP

`TextureCache` busca, en este orden: `.png`, `.PNG`, `.bmp`, `.BMP`.

En los BMP de Argentum Online el color **magenta** se convierte en transparencia al cargar.

---

## Licencia del código

El código fuente de esta herramienta se distribuye bajo la [licencia MIT](LICENSE).

Eso **no** cubre los gráficos, mapas ni archivos de datos de Argentum Online. Esos materiales siguen siendo propiedad de sus titulares. No los publiques en un fork público si no tienes derecho a hacerlo.

---

## Aviso

Argentum Online es un proyecto independiente. Este editor no está afiliado de forma oficial al cliente original. Se ofrece tal cual, sin garantía, para inspección y desarrollo de recursos de un cliente que ya poseas.

---

## Contribuir

Los informes de error y las peticiones de mejora son bienvenidos en la pestaña [Issues](https://github.com/scorpio21/Editor_Goddot/issues) del repositorio.

Wiki: https://deepwiki.com/scorpio21/Editor_Goddot
