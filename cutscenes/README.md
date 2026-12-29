# Cutscenes

Una cutscene es una lista de **planos** que se ejecutan en orden. Cada plano mueve la cámara y puede llevar diálogo, un gesto, y **medios**: imágenes o vídeos sobre la pantalla. Se monta en el inspector de Godot, sin programar.

**Ejemplo:** abre `mundo/prueba-cutscene.tscn`, pulsa **F6**, acércate al arco y pulsa **F**. Selecciona el nodo `Cutscene` para ver cómo está hecha. Para los movimientos de cámara, mira `mundo/prueba-camara.tscn`.

## Montar una

1. **Abre la escena** donde ocurre. Necesita los nodos `Pintor`, `Caminante`, `Interactor` y `Vineta`. Los mapas nuevos ya los traen; a `claro.tscn` le faltan los dos últimos.
2. **Añade un nodo** de tipo `Node`, llámalo `Cutscene` y arrástrale `nucleo/cinematica.gd`.
3. **Elige cuándo arranca**, en el inspector:
   - **Al Usar:** al pulsar F en una cosa. Elige su nodo `Investigable`, y déjalo sin `Lineas`.
   - **Al Acercarse:** a cuántos metros salta, medidos desde el nodo padre o desde **Acercarse A**.
   - **Una Vez:** no se repite.
4. **Añade planos:** en **Planos**, **Añadir elemento > Nuevo Plano**, y pulsa en él para abrirlo.
5. **Pruébala** con F6. Se salta manteniendo Esc, o B en el mando.

## Poner una imagen

1. Copia el `.png`, `.jpg` o `.webp` en `cutscenes/<nombre de la cutscene>/`.
2. En el plano, abre **Imágenes y vídeos > Medios** y **Añadir elemento > Nuevo Medio**.
3. Arrastra el archivo a **Imagen**.
4. Elige el **Sitio**: pantalla completa, centro, un borde, una esquina o libre.
5. Dale tiempo al plano: en **Tiempo > Espera**, los segundos que se tiene que ver. Si el plano lleva diálogo, dura hasta que se cierra.

Si la cámara no se tiene que mover, pon **Segundos** a 0.

## Poner un vídeo

Godot solo lee vídeos `.ogv`. Un MP4 o un MOV se convierte así, desde `repos/bosque-misterio`:

```
node herramientas/juego.mjs video ~/Desktop/clip.mp4 --a cutscenes/llegada
```

Sale a 30 cuadros por segundo y como mucho a 1280x720, con su sonido. Después es igual que una imagen, pero arrastrándolo a **Vídeo**. El plano espera solo a que acabe: no hace falta **Espera**.

## Ajustes de un medio

| Ajuste | Qué hace |
|---|---|
| **Sitio** | Pantalla completa, centro, borde, esquina o libre. En **abajo derecha** sale también el diálogo, que lo tapa |
| **Ajuste** | A pantalla completa: *cubrir* la llena y recorta lo que sobra; *caber* la enseña entera, con **Fondo** alrededor |
| **Tamaño** | Alto respecto a la pantalla: 0,4 es el 40 %. No vale a pantalla completa |
| **Posición** | Solo en *libre*: dónde va el centro. (0, 0) es arriba a la izquierda y (1, 1), abajo a la derecha |
| **Retraso** | Segundos hasta que aparece |
| **Fundido** | Lo que tarda en aparecer y en irse. 0 es de golpe |
| **Planos** | Cuántos planos se queda, contando este. 0: hasta el final |
| **Zoom Desde / Hasta / Segundos** | Se acerca o se aleja despacio. De 1 a 1,25 en 5 s da vida a una imagen fija |
| **Bucle** | El vídeo se repite, y el plano ya no lo espera |
| **Esperar Al Video** | El plano no acaba hasta que acaba el vídeo |
| **Volumen Db** | 0 es el original; −10, más bajo |

Un plano puede llevar varios medios: el último de la lista queda encima. El texto del diálogo siempre va por delante.

## Ajustes de un plano

| Quieres | Ajustes |
|---|---|
| Elegir cámara | **Tipo**: *Iso* (la del juego), *Libre* (en perspectiva) u *Ojos* (los de un personaje) |
| Mirar a algo | **Objetivo**: el nombre del nodo, como `Barca`. **Seguir**, si se mueve |
| Acercar o girar, en *Iso* | **Metros** (menos es más cerca), **Giro**, **Inclinación** |
| Colocar la cámara *Libre* | **Desde**: el nombre de un `Marker3D`. **Campo**, y **Órbita** para dar la vuelta |
| Marcar el ritmo | **Segundos** que tarda en llegar, **Espera** al acabar, **Corte** para saltar sin transición |
| Diálogo | **Líneas** y **Nombre**. Una línea puede empezar por su ánimo: `[triste] No vuelvas.` |
| Que la protagonista actúe | **Gesto**, **Caminar Hasta** (nombre de un nodo) y **Correr** |

Gestos: `saludar`, `senalar`, `asentir`, `negar`, `sorpresa`, `pensar`, `reir`, `miedo`, `tristeza`, `mirar`, `agacharse` y `hablar`.

## Recetas

- **Recuerdo:** imagen a pantalla completa, zoom de 1 a 1,2 y una línea de diálogo.
- **Pase de fotos:** un plano por foto, con **Segundos** 0 y **Espera** 3. Se funden una con otra sin que asome el juego.
- **Foto que se comenta:** imagen a la izquierda con **Tamaño** 0,6 y **Planos** 2: el primero mueve la cámara y el segundo habla.
- **Animación hecha fuera:** expórtala como vídeo y ponla a pantalla completa.

## Todavía no

- El gesto y el retrato del diálogo son siempre los de la protagonista. Otros personajes no actúan desde el plano.
- Los vídeos no tienen transparencia. Una imagen `.png`, sí.

## Desde código

`$Cutscene.empezar()` la lanza. Para enseñar una imagen o un vídeo fuera de una cutscene, pon un nodo con `nucleo/medios.gd` y llama a `mostrar(medio)` y `quitar()`.
