# Diálogos

Un diálogo es un archivo `personajes/<id>/dialogos/<nombre>.json` de un personaje (el NPC con quien se habla). Quien juega elige qué responder y el NPC contesta según eso, según lo que ya se sabe y según lo que pasó en conversaciones anteriores. Todo eso vive en la `Memoria` del mundo: las condiciones y los efectos son los suyos (`nucleo/memoria.gd`), no hay otro lenguaje.

Los textos de ejemplo de Tobías (`tobias/dialogos/prueba.json`) son provisionales, y así lo dicen el nombre del archivo y `"provisional": true`.

## Formato

```json
{
 "version": 1,
 "provisional": true,
 "entradas": [
  {"si": ["npc/tobias/conocido"], "nodo": "otra-vez"},
  {"nodo": "hola"}
 ],
 "nodos": {
  "hola": {
   "lineas": [
    {"texto": "Llegas tarde.", "animo": "triste", "gesto": "saludar"},
    {"texto": "¿Qué lluvia?", "quien": "marga", "si": ["!npc/tobias/enfadado"]}
   ],
   "efectos": ["npc/tobias/conocido"],
   "respuestas": [
    {"id": "casa", "texto": "¿De qué casa eres?", "una_vez": true, "efectos": ["npc/tobias/confianza += 1"], "a": "casa"},
    {"texto": "Toma el paraguas.", "si": ["lleva:paraguas"], "bloqueada": "No llevas nada con que taparle.", "efectos": ["soltar:paraguas"], "a": "gracias"},
    {"texto": "Tengo que irme."}
   ]
  },
  "otra-vez": {"lineas": [{"texto": "Otra vez tú."}], "a": "hola"},
  "casa": {"lineas": [{"texto": "De una que no se ve desde aquí."}], "a": "hola"},
  "gracias": {"lineas": [{"texto": "Gracias."}]}
 }
}
```

- **`entradas`**: se usa la primera cuyo `si` se cumpla (sin `si`, siempre). Ponle al final una sin condiciones; si ninguna se cumple, no hay conversación.
- **`nodos`**: un nodo es un momento de la conversación. Sus nombres no llevan espacios.
  - **`lineas`**: lo que se dice, una detrás de otra en la viñeta. Solo `texto` es obligatorio.
    - sin `quien` habla el NPC; con `quien` (id de un personaje, p. ej. `marga`), ese. Cada cambio de quien cambia el retrato.
    - `animo` elige la imagen de `hablar/<animo>.png` (si falta, `neutro`); `gesto`, la animación del modelo (`saludar`, `mirar`…). Si el personaje no los tiene, `errores_de` avisa.
    - `si`: una línea cuya condición no se cumple no sale.
  - **`efectos`**: se aplican una sola vez por visita al nodo, **al entrar**, aunque la conversación se corte a medias. Las líneas del nodo se deciden antes de aplicarlos (sus efectos no cambian su propio texto); las respuestas, después (un nodo puede dar algo y ofrecer una respuesta que lo use).
  - **`respuestas`** (se ven al acabar de escribirse la última línea; hasta 5, con las teclas 1 a 5):
    - `texto`; `si` (si no se cumple, no sale); `efectos` (al elegirla); `a` (nodo al que sigue; sin `a`, la conversación acaba).
    - `bloqueada`: si el `si` no se cumple, sale apagada con ESTE texto y no se puede elegir. Sirve para decir qué falta.
    - `una_vez`: lo elegido se recuerda en Memoria (`dialogo/<personaje>/<archivo>/<nodo>/<id>`) y no vuelve a salir, tampoco en otra conversación. La clave sale de `id` o, si falta, del texto de la respuesta, nunca de su posición: se pueden reordenar. Si cambias el texto de una de una vez, pon antes un `id` para no perder lo recordado.
  - **`a`**: nodo al que se pasa si el nodo no tiene respuestas disponibles; sin `a`, acaba. Si hay respuestas pero ninguna se puede elegir (todas apagadas u ocultas), sigue por `a` o acaba: nunca se queda colgada.
- Campos que no estén aquí (`nota`, por ejemplo) se ignoran; `nota` sirve para comentar en el editor y los demás dan aviso.

## Cómo se juega

F o Intro (A en el mando) avanzan y eligen la marcada; 1 a 5 eligen; arriba y abajo (cruceta o stick) marcan; el ratón marca y elige. La pulsación que completa el texto nunca elige, y las respuestas tardan un cuarto de segundo en poder elegirse. Esc o B cortan la conversación. El juego no se pausa: el personaje se queda quieto mirando al NPC.

## Poner un NPC en una escena

1. Una escena con Pintor, Interactor, Viñeta y Caminante (la plantilla de mapas los trae).
2. Un nodo `Node3D` con el script `nucleo/npc.gd`: `personaje` (id), `dialogo` (archivo sin `.json`; vacío, el primero) y `si` (condiciones para que esté; se revisan cuando cambia la Memoria, y si dejan de cumplirse en plena conversación se va al acabar). Se ve en el editor y se pega al suelo del terreno.
3. Si falta un nodo `Conversacion`, el NPC lo crea. Si el personaje no tiene diálogos pero sí `frases.json`, dice una frase por vez; sin nada, no sale el botón.

Ejemplo: `mundo/prueba-dialogo.tscn`.

## Comprobar

`node herramientas/juego.mjs dialogos` prueba el motor y revisa todos los archivos; `revisar` también los revisa. En código, `Dialogo.errores_de(ruta)` devuelve una frase por problema: nodos a los que se apunta y no existen, nodos a los que no se llega, condiciones y efectos mal escritos, textos vacíos, bucles de los que no se sale, personajes que no existen (todo eso son errores) y ánimos o gestos que el personaje no tiene, campos desconocidos o más de 5 respuestas (avisos, empiezan por «aviso:»).
