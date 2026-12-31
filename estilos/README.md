# Estilos

Un JSON por estilo, copiado del laboratorio con **Copiar estilo**. Nombre en minúsculas: `noche-en-el-claro.json`.

Es el contrato entre el laboratorio y el juego: Godot lee estos mismos valores, así que lo que afines en el navegador no hay que ajustarlo otra vez a ojo. `nombre` es opcional: es lo que se muestra en el probador del juego.

| Valores | Qué controlan |
|---|---|
| `pincel`, `trazo`, `largo`, `fundir`, `vibra`, `relieve` | Pinceladas: cantidad, tamaño en metros, forma, mezcla entre elementos, colores sueltos y relieve. Con `pincel` 0 no hay |
| `nitidez` | Cuánto respeta la pintura al personaje y a las pistas: trazo fino, contorno y menos niebla |
| `aero`, `difuso`, `estela`, `grano` | Aerógrafo: cantidad, difuminado y estela en metros, y grano de tela. Con `aero` 0 no hay. En el juego, el difuminado y la estela se ajustan al zoom |
| `aguaColor`, `reflejo`, `ondas` | Agua |
| `alto`, `estable`, `cuadros` | Resolución vertical, estabilización y ritmo de la animación (en el juego, solo del viento y el agua: los personajes van fluidos) |
| `zoom`, `inclinacion`, `giro` | Encuadre: metros visibles y grados |
| `contorno`, `arista` | Trazo oscuro en las siluetas y claro en los cantos |
| `pasos`, `luz*`, `ambiente*`, `lamparas` | Luz y sombras |
| `niebla*`, `cierre`, `capas`, `halo`, `viento` | Niebla |
| `paleta`, `colores`, `tramado`, `niveles` | Color y punteado |
| `textura` | Texturas sucias de pocos píxeles en todo el mundo (`nucleo/texturas`). Con 0 no hay. El Taller la dibuja igual (`ensuciar`, en `taller/pixel.js`) |
| `saturacion`, `contraste`, `tinte*` | Acabado del color |
