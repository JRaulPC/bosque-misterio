# Interfaz

Tres capas que se cambian por separado:

| Capa | Dónde | Qué es |
|---|---|---|
| Datos | El juego | Escucha `pulsado` y `cambiado`, y escribe con `poner`. Solo conoce los nombres de los elementos |
| Pantallas | `pantalla.gd`, `PANTALLAS` | Qué elementos tiene cada una y dónde van de fábrica |
| Skin | `skins/<nombre>/` | El aspecto: paleta, cajas, letras, iconos, texturas y, si se quiere, otra colocación |

```gdscript
var p := Pantalla.new()
capa.add_child(p)
p.montar("pausa", SkinUI.abrir("noche"))
p.pulsado.connect(func(id): if id == "continuar": seguir())
```

Llamar otra vez a `montar` con otra skin la cambia en marcha y conserva los textos y valores. En el código la clase es `SkinUI`, porque `Skin` ya es de Godot.

## UI Lab

Abre `interfaz/lab/lab.tscn` en Godot y pulsa **F6**.

- **Generar:** paleta y formas con unos pocos mandos, al azar o desde una imagen. No toca texturas, fuentes ni posiciones.
- **Texturas:** arrastra una imagen a la ventana. Sobre un panel, botón, barra o deslizador, lo viste; sobre el fondo, se añade como imagen. Se copia a la carpeta de la skin. En la caja, arrastra las líneas para elegir los bordes que no se estiran.
- **Fuentes:** se arrastran igual.
- **Mover:** arrastra elementos en la vista. Si no mueves nada, la skin usa la colocación de fábrica.
- **Probar:** la pantalla responde de verdad.
- **Copiar y Pegar:** la skin como texto, para pasársela a Claude.

Los elementos propios de una pantalla se ocultan, no se borran, porque el juego los busca por su nombre.

## Una skin

`skins/<nombre>/skin.json`, con `texturas/` y `fuentes/` al lado. Lo que falte o no valga toma el valor de partida. Un color es `#rrggbb` o `@nombre` de la paleta. Las medidas están a 720 de alto y crecen con la ventana. Los ajustes posibles son las listas de `skin.gd`.

`node herramientas/juego.mjs skin [nombre...]` hace fotos de las pantallas y falla si una letra baja de 7:1 de contraste con su caja.

Al exportar el juego hay que incluir `*.json` en los filtros de exportación: Godot no los lleva solo.
