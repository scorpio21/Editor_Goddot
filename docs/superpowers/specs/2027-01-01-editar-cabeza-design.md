# Editar la posición de la cabeza

## Para qué
Ver si la cabeza queda cuadrada con el cuerpo, como la dibuja el cliente de AOSpain, y corregirlo
sin salir del editor.

## Qué hace
- Clic derecho en un grh de la lista, «Editar»: abre una ventana con el cuerpo y la cabeza animados.
- Se elige cuerpo, cabeza y dirección; las flechas mueven la cabeza un píxel.
- «Guardar» escribe el desplazamiento en `Personajes.ind`, haciendo antes una copia.
- Si el grh no es de un cuerpo ni de una cabeza, la ventana se abre igual y se eligen a mano.

## Enfoques
- **A. Ventana propia en el editor (elegido).** Dibuja igual que el cliente; usa el parser y la caché de imágenes que ya hay.
- B. Traer la previsualización de AOSPRITES: está ligada a trocear una hoja de sprites nueva.
- C. Abrir AOSPRITES aparte: dos programas que mantener.

## Fuera de alcance
Cascos, armas, escudos, crear cuerpos nuevos y escribir `Cabezas.ind` o `Graficos.ind`.

## Aviso
El desplazamiento es **por cuerpo**: cambia para todas las cabezas que lleve ese cuerpo.
