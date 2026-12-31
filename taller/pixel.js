// Píxel del juego: ajustes de estilo y dibujo 3D a baja resolución. Lo usan el laboratorio y el generador.
// Es un script normal, no un módulo, para que las páginas se abran con doble clic. Uso: const Px = crearPixel(THREE)
globalThis.crearPixel = T => {
  const PALETAS = {
    Abeto: '0b1210 14211d 1d332c 2b4a3b 3f6650 5f8a66 93ad7c c9c99a 2a2430 4a3440 7a3b3b b5482f e08a3c f4cf73 8aa3a8 d9e4dc',
    Telón: '12080c 260d14 45121b 6e1a20 a32a26 d14a32 ee8a55 f8cf9b 1a1824 2c2a3e 48455c 716a7d a39a9f d8cfc4 244044 4d7a74',
    Alba: '1b1f2e 2b3349 3f4d66 5a6d84 7d92a0 a7b6b5 d0d4c6 f0e8d2 3a3340 5e4a52 8b6560 b98a70 e0b58a 2f4a45 4e6f5c 7f9a74',
  }
  const GRUPOS = [
    ['Pincel', [
      ['pincel', 'Cantidad de pintura', 'n', [0, 1, .05], 0, '0 = low poly limpio. A medias, el low poly asoma entre las pinceladas.'],
      ['trazo', 'Tamaño de la pincelada, en metros', 'n', [.15, 1.5, .05], .45],
      ['largo', 'Alargada', 'n', [1, 7, .1], 3],
      ['fundir', 'Mezcla entre elementos', 'n', [0, 1, .05], .5, 'Cuánto cruzan los bordes las pinceladas y cuánto color se contagian.'],
      ['vibra', 'Colores sueltos', 'n', [0, 1, .05], .4],
      ['relieve', 'Relieve de la pintura', 'n', [0, 1, .05], .35],
      ['nitidez', 'Nitidez del personaje y las pistas', 'n', [0, 1, .05], .8, 'Trazo fino y contorno para lo importante. 0 = se funde con el cuadro.'],
    ]],
    ['Aerógrafo', [
      ['aero', 'Cantidad de aerógrafo', 'n', [0, 1, .05], 0, '0 = sin aerógrafo. Difumina los bordes como pintura pulverizada.'],
      ['difuso', 'Difuminado, en metros', 'n', [.02, 1, .02], .3],
      ['estela', 'Estela, en metros', 'n', [0, 4, .1], 1.2, 'El personaje y las pistas se deshacen hacia arriba.'],
      ['grano', 'Grano y tela', 'n', [0, 1, .05], .5],
    ]],
    ['Agua', [
      ['aguaColor', 'Color', 'color', 0, '#2f5a68'],
      ['reflejo', 'Reflejo', 'n', [0, 1, .05], .65],
      ['ondas', 'Ondas', 'n', [0, 1.5, .05], .5],
    ]],
    ['Píxel', [
      ['alto', 'Líneas de alto', 'lista', { 135: '135, enorme', 180: '180, grande', 216: '216', 270: '270, medio', 360: '360, fino', 400: '400, fino', 540: '540, muy fino', 1080: '1080, sin píxel' }, 270, 'A pantalla completa en 1080p, 270 da píxeles de 4×4.'],
      ['estable', 'Estabilizar píxeles', 'si', 0, true, 'Quítalo y pulsa Paneo para ver el temblor que evita.'],
      ['cuadros', 'Cuadros por segundo de la animación', 'n', [0, 24, 1], 10, '0 = fluida.'],
    ]],
    ['Cámara', [
      ['zoom', 'Metros de alto que se ven', 'n', [9, 40, .5], 19],
      ['inclinacion', 'Inclinación', 'n', [15, 70, 1], 32, '30 es el isométrico clásico de los videojuegos.'],
      ['giro', 'Giro', 'n', [0, 359, 1], 45],
    ]],
    ['Trazo', [
      ['contorno', 'Contorno oscuro', 'n', [0, 1, .05], .6],
      ['arista', 'Aristas iluminadas', 'n', [0, 1, .05], .35],
    ]],
    ['Luz', [
      ['pasos', 'Escalones de sombra', 'n', [0, 8, 1], 4, '0 = degradado continuo.'],
      ['luzColor', 'Color de la luz', 'color', 0, '#9db8e8'],
      ['luzFuerza', 'Fuerza de la luz', 'n', [0, 5, .1], 1.7],
      ['luzGiro', 'De dónde viene', 'n', [0, 359, 1], 100],
      ['ambienteColor', 'Color del ambiente', 'color', 0, '#4a6a86'],
      ['ambienteFuerza', 'Fuerza del ambiente', 'n', [0, 4, .1], 1.5],
      ['lamparas', 'Ventana, cabina y linterna', 'n', [0, 3, .1], 1.3],
    ]],
    ['Niebla', [
      ['nieblaColor', 'Color', 'color', 0, '#5f7f8c'],
      ['niebla', 'Densidad', 'n', [0, 1, .02], .5],
      ['nieblaAltura', 'Altura', 'n', [.2, 10, .1], 1.8],
      ['cierre', 'Distancia a la que se cierra', 'n', [8, 60, 1], 24],
      ['capas', 'Capas con trama', 'n', [0, 10, 1], 6, '0 = niebla suave.'],
      ['halo', 'Halo de las luces', 'n', [0, 2, .05], .7],
      ['viento', 'Viento', 'n', [0, 3, .1], .8],
    ]],
    ['Color', [
      ['paleta', 'Paleta', 'paleta', 0, 'Libre'],
      ['tramado', 'Tramado', 'n', [0, 1, .05], .35, 'Mezcla colores punteando, como en las consolas antiguas.'],
      ['niveles', 'Niveles por canal', 'n', [0, 32, 1], 14, 'Solo con paleta libre. 0 = todos los colores.'],
      ['saturacion', 'Saturación', 'n', [0, 2, .05], 1.1],
      ['contraste', 'Contraste', 'n', [.5, 2, .05], 1.1],
      ['tinteColor', 'Tinte de las sombras', 'color', 0, '#1a1f45'],
      ['tinte', 'Fuerza del tinte', 'n', [0, 1, .05], .3],
      ['textura', 'Texturas sucias', 'n', [0, 1, .05], 0, 'Losas, tierra, corteza y tela de pocos píxeles. 0 = colores lisos.'],
    ]],
  ]
  const LISTA = GRUPOS.flatMap(g => g[1])
  const BASE = { ...Object.fromEntries(LISTA.map(c => [c[0], c[4]])), colores: [] }
  const colores = n => PALETAS[n].split(' ').map(c => '#' + c)
  const PINTADO = { alto: 540, pincel: 1, contorno: 0, arista: 0, pasos: 0, capas: 0, tramado: 0, niveles: 0, cuadros: 8, zoom: 25, inclinacion: 34, cierre: 40 }
  const INICIOS = {
    'Fantasma: luna': { nitidez: .7, difuso: .2, estela: 0, grano: .6, aguaColor: '#2f8fa8', reflejo: .5, ondas: .4, alto: 400, cuadros: 15, zoom: 25, inclinacion: 34, contorno: 0, arista: 0, pasos: 0, luzColor: '#a8d8ff', luzFuerza: 1.5, luzGiro: 140, ambienteColor: '#5a58d8', ambienteFuerza: 1.9, lamparas: 1.3, nieblaColor: '#1e3a66', niebla: .62, nieblaAltura: 1.1, cierre: 21, capas: 0, halo: 1, tramado: .35, niveles: 20, saturacion: 1.25, contraste: 1.2, tinteColor: '#1c1650', tinte: .55, textura: .85 },
    Nenúfares: { ...PINTADO, trazo: .45, largo: 3.2, fundir: .6, vibra: .6, relieve: .4, luzColor: '#fff0c8', luzFuerza: 2.7, luzGiro: 150, ambienteColor: '#8f9ed6', ambienteFuerza: 2.3, lamparas: .6, nieblaColor: '#b4c6da', niebla: .28, nieblaAltura: 1.4, halo: .3, saturacion: 1.05, contraste: 1.05, tinteColor: '#3a2f78', tinte: .4, aguaColor: '#4c7d94', reflejo: .85, ondas: .4 },
    'Sol naciente': { ...PINTADO, trazo: .6, largo: 3.8, fundir: .8, vibra: .45, relieve: .35, luzColor: '#ff9c62', luzFuerza: 2.3, luzGiro: 250, ambienteColor: '#7d97b8', ambienteFuerza: 2, lamparas: 1.1, nieblaColor: '#93a9bb', niebla: .75, nieblaAltura: 3.4, cierre: 28, halo: .8, saturacion: 1.05, contraste: 1.05, tinteColor: '#2b3f66', tinte: .5, aguaColor: '#6f8ea3', reflejo: .65, ondas: .8 },
    'Última luz': { ...PINTADO, trazo: .5, largo: 2.6, fundir: .65, vibra: .8, relieve: .5, luzColor: '#ffb066', luzFuerza: 3.3, luzGiro: 60, ambienteColor: '#9181cc', ambienteFuerza: 2, lamparas: 1, nieblaColor: '#e3b5b0', niebla: .4, nieblaAltura: 2, halo: .5, saturacion: 1.1, contraste: 1.05, tinteColor: '#47296e', tinte: .5, aguaColor: '#8a7fa8', reflejo: .85, ondas: .4 },
    'Noche pintada': { ...PINTADO, trazo: .5, largo: 3.4, fundir: .6, vibra: .55, relieve: .4, luzColor: '#8fb2ea', luzFuerza: 1.8, ambienteColor: '#4b62a0', ambienteFuerza: 1.7, lamparas: 1.7, nieblaColor: '#56789a', niebla: .5, nieblaAltura: 2, cierre: 30, halo: .9, saturacion: 1.05, contraste: 1.15, tinteColor: '#1b1c58', tinte: .5, aguaColor: '#24466e', reflejo: .85, ondas: .45 },
    'Píxel y pincel': { ...PINTADO, alto: 270, pincel: .75, trazo: .5, largo: 2.6, fundir: .45, vibra: .5, relieve: .2, pasos: 5, contorno: .25, tramado: .3, niveles: 14, luzColor: '#ffe6b8', luzFuerza: 2.6, luzGiro: 140, ambienteColor: '#7f97cc', ambienteFuerza: 2.1, lamparas: .9, nieblaColor: '#9fb9c4', niebla: .4, halo: .4, saturacion: 1.25, tinteColor: '#2c2a6a', tinte: .4, aguaColor: '#3f7288', reflejo: .7, ondas: .5 },
    Aerógrafo: { ...PINTADO, alto: 1080, pincel: 0, aero: 1, difuso: .36, estela: 2.4, grano: .6, nitidez: .7, cuadros: 0, luzColor: '#efe9a0', luzFuerza: 2.9, luzGiro: 140, ambienteColor: '#9a96d8', ambienteFuerza: 1.3, lamparas: .6, nieblaColor: '#1c2229', niebla: .4, nieblaAltura: 1.5, cierre: 21, halo: .5, saturacion: .75, contraste: 1.4, tinteColor: '#141a26', tinte: .6, aguaColor: '#8f92d6', reflejo: .3, ondas: .25 },
    'Noche en el claro': {},
    Diorama: { alto: 360, contorno: .85, arista: .6, pasos: 3, luzColor: '#ffe2b8', luzFuerza: 3, luzGiro: 140, ambienteColor: '#8fb0c9', ambienteFuerza: 2, lamparas: .7, nieblaColor: '#a9c4bd', niebla: .28, nieblaAltura: 1.2, cierre: 30, capas: 0, halo: .3, tramado: 0, niveles: 0, saturacion: 1.25, inclinacion: 36, zoom: 23 },
    Cartucho: { alto: 180, paleta: 'Abeto', colores: colores('Abeto'), tramado: .6, pasos: 3, contorno: .75, arista: .2, luzFuerza: 2.4, ambienteFuerza: 1.9, cuadros: 6, capas: 4, zoom: 17, tinte: .1 },
    'Sueño rojo': { alto: 216, paleta: 'Telón', colores: colores('Telón'), tramado: .55, luzColor: '#ff6a55', luzFuerza: 2.6, luzGiro: 220, ambienteColor: '#7a3550', ambienteFuerza: 2, nieblaColor: '#8c2230', niebla: .75, nieblaAltura: 2.6, cierre: 19, capas: 5, halo: 1.1, viento: .3, cuadros: 5, inclinacion: 28, contraste: 1.2 },
    'Alba con niebla': { alto: 270, paleta: 'Alba', colores: colores('Alba'), tramado: .45, luzColor: '#ffd2a0', luzFuerza: 2.6, luzGiro: 70, ambienteColor: '#8aa0b8', ambienteFuerza: 2, lamparas: .8, nieblaColor: '#c3cbc0', niebla: .8, nieblaAltura: 3, cierre: 22, capas: 8, halo: .5, contorno: .4, tinte: .15 },
  }
  // Acepta cualquier JSON y devuelve un estilo válido: lo que falte o no valga toma el valor de partida.
  const HEX = /^#[0-9a-f]{6}$/i
  function sanear(x) {
    const e = structuredClone(BASE)
    if (!x || typeof x !== 'object') return e
    for (const [k, , tipo, r] of LISTA) {
      const v = x[k]
      if (tipo === 'n' && Number.isFinite(v)) e[k] = Math.min(r[1], Math.max(r[0], v))
      else if (tipo === 'si' && typeof v === 'boolean') e[k] = v
      else if (tipo === 'color' && HEX.test(v)) e[k] = v
      else if (tipo === 'lista' && r[v]) e[k] = +v
      else if (tipo === 'paleta' && ['Libre', 'Propia', ...Object.keys(PALETAS)].includes(v)) e[k] = v
    }
    if (Array.isArray(x.colores)) e.colores = x.colores.filter(c => HEX.test(c)).slice(0, 32)
    if (e.paleta === 'Libre') e.colores = []
    else if (e.colores.length < 2) PALETAS[e.paleta] ? e.colores = colores(e.paleta) : e.paleta = 'Libre'
    return e
  }

  const crearRampa = () => new T.DataTexture(new Uint8Array(256), 256, 1, T.RedFormat)

  const RUIDO = `
      float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
      float ruido(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.), f.x), f.y); }`
  const TRAMA = `
      float b2(vec2 a){ a = floor(a); return fract(a.x / 2. + a.y * a.y * .75); }
      float trama(vec2 a){ return (b2(a * .25) * .0625 + b2(a * .5) * .25 + b2(a)) * 1. / 1.3125; }`


  // Texturas por cara (el alfa del color guarda cuál: número / 16). Repite `con_textura` de nucleo/sombreadores/mundo.gdshader: un cambio va en los dos.
  // 1 a 8: las de las casas; 9 a 12: madera, tela, cuero y metal, para interiores.
  const TEXTURAS_GLSL = `${RUIDO}
        float texturaCara(int m, vec2 p) {
          float azar = h(p);
          if (m == 1 || m == 2 || m == 7) {
            vec2 pieza = m == 1 ? vec2(5., 3.) : (m == 2 ? vec2(4., 2.) : vec2(3., 3.));
            float fila = floor(p.y / pieza.y), x = p.x + floor(h(vec2(fila, 7.)) * pieza.x), tono = h(vec2(floor(x / pieza.x), fila));
            bool junta = mod(p.y, pieza.y) < 1. || mod(x, pieza.x) < 1.;
            if (junta) return m == 2 ? 1.55 : .55;
            return .75 + .5 * tono + (azar - .5) * .15;
          }
          if (m == 3) { float tabla = floor(p.x / 3.); if (mod(p.x, 3.) < 1.) return .55; return .8 + .4 * h(vec2(tabla, 3.)) - .3 * step(.93, h(vec2(p.x, floor(p.y / 2.)))); }
          if (m == 4) { float k = mod(p.y, 3.); return (k < 1. ? .5 : (k < 2. ? .95 : 1.3)) + .2 * (h(vec2(floor(p.x / 4.), floor(p.y / 3.))) - .5); }
          if (m == 5) return h(floor(p / 4.) + 11.) > .86 && azar > .3 ? .78 : .94 + .12 * azar;
          if (m == 6) { float fila = floor(p.y / 3.); if (mod(p.y, 3.) < 1.) return .55; return (mod(p.x + fila, 2.) < 1. ? 1.25 : .85) + .25 * (h(vec2(floor(p.x / 2.), fila)) - .5); }
          float mechon = floor((p.y + floor(h(vec2(p.x, 5.)) * 5.)) / 5.);
          return .65 + .7 * h(vec2(p.x, mechon));
        }
        float texturaMueble(int m, vec2 p) {
          if (m == 9) { float anillo = sin((p.y + 5. * ruido(vec2(p.x * .06, p.y * .35))) * .9); return .9 + .13 * anillo + .1 * (h(vec2(p.y, floor(p.x / 7.))) - .5) - .22 * step(.97, h(vec2(p.y, floor(p.x / 17.) + 3.))); }
          if (m == 10) { float hilo = mod(floor(p.x) + floor(p.y), 2.), gastado = smoothstep(.62, .8, ruido(p * .1)); return .86 + .1 * hilo + .1 * (h(floor(p / 3.)) - .5) + .14 * gastado; }
          if (m == 11) { float grieta = step(.96, h(floor(vec2(p.x * .6, p.y * .25)) + 7.)); return .88 + .2 * h(floor(p / 2.)) - .35 * grieta + .1 * smoothstep(.6, .85, ruido(p * .08)); }
          return .92 + .16 * (h(vec2(floor(p.y), 5.)) - .5) - .3 * step(.975, h(vec2(floor(p.y / 2.), floor(p.x / 11.)))) + .12 * (ruido(p * .07) - .5);
        }
        vec3 conTextura(vec3 c, float alfa) {
          int m = int(alfa * 16. + .5);
          vec3 n = normalize(vCara), an = abs(n);
          if (m >= 9) {
            int a = an.y >= max(an.x, an.z) ? 1 : (an.x >= an.z ? 0 : 2), g = int(vVeta + .5);
            vec2 p;
            if (g == a) p = a == 1 ? vLocal.xz : (a == 0 ? vLocal.zy : vLocal.xy);
            else { int o = 3 - a - g; p = vec2(g == 0 ? vLocal.x : (g == 1 ? vLocal.y : vLocal.z), o == 0 ? vLocal.x : (o == 1 ? vLocal.y : vLocal.z)); }
            return c * texturaMueble(m, floor(p / .04));
          }
          vec3 u = an.y > .99 ? vec3(1., 0., 0.) : normalize(cross(vec3(0., 1., 0.), n));
          vec2 p = vec2(dot(vLocal, u), dot(vLocal, cross(n, u)));
          return c * texturaCara(m, floor(p / .17));
        }`

  // Texturas sucias: repite `con_mugre` de nucleo/sombreadores/mundo.gdshader. Un cambio va en los dos.
  const uMugre = { textura: { value: 0 }, mugre: { value: null } }
  /** Añade las texturas a un material con color por vértice. `suelo`: es el terreno (losa y tierra). */
  function ensuciar(mat, suelo = false) {
    if (!uMugre.mugre.value && globalThis.MUGRE) { const t = uMugre.mugre.value = new T.TextureLoader().load(globalThis.MUGRE); t.minFilter = t.magFilter = T.NearestFilter; t.generateMipmaps = false; t.flipY = false }
    mat.customProgramCacheKey = () => 'mugre' + suelo
    mat.onBeforeCompile = s => {
      Object.assign(s.uniforms, uMugre)
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vLocal, vCara; varying float vHuesos, vMugre, vVeta;').replace('#include <begin_vertex>', `#include <begin_vertex>
        vMugre = uv.x; vVeta = floor(uv.y * 4. + .5);
        vLocal = ${suelo ? '(modelMatrix * vec4(position, 1.)).xyz' : 'position'}; vCara = normal;
        #ifdef USE_SKINNING
          vHuesos = 1.;
        #else
          vHuesos = 0.;
        #endif`)
      s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>
        varying vec3 vLocal, vCara; varying float vHuesos, vMugre, vVeta; uniform float textura; uniform sampler2D mugre;
        ${suelo ? '' : TEXTURAS_GLSL}
        vec3 conMugre(vec3 c){
          vec3 n = normalize(vCara), an = abs(n); vec2 p; float que, alto = max(c.r, max(c.g, c.b)), bajo = min(c.r, min(c.g, c.b));
          ${suelo ? `que = c.r > c.g ? 0. : 1.; p = vLocal.xz / .0625; c = mix(c, c.r > c.g ? vec3(.21, .145, .075) : vec3(.055, .125, .05), textura);` : `
          if (vHuesos > .5) { que = 6.; p = (an.y > max(an.x, an.z) ? vLocal.xz : (an.x > an.z ? vLocal.zy : vLocal.xy)) / .03; p.y = -p.y; }
          else {
            que = alto - bajo < alto * .45 ? 2. : c.g >= c.r ? 4. : c.r > c.g * 4. ? 5. : 3.;
            vec3 u = an.y > .99 ? vec3(1., 0., 0.) : normalize(cross(vec3(0., 1., 0.), n)); p = -vec2(-dot(vLocal, u), dot(vLocal, cross(n, u))) / .045;
          }`}
          vec2 q = mod(floor(p), 128.);
          return c * mix(1., texture2D(mugre, (q + vec2(que * 128., 0.) + .5) / vec2(896., 128.)).r * 2., textura * mix(1., .55, vHuesos) * (1. - vMugre));
        }`).replace('#include <color_fragment>', `#include <color_fragment>
        ${suelo ? '' : `#ifdef USE_COLOR_ALPHA
        if (vColor.a < .99) diffuseColor.rgb = conTextura(diffuseColor.rgb, vColor.a);
        #endif`}
        if (textura > 0.) diffuseColor.rgb = conMugre(diffuseColor.rgb);`)
    }
    return mat
  }

  /** Marca un objeto como importante: la pintura lo respeta. Uso: Px.destacar(malla) */
  const destacar = o => { o.traverse(x => { if (!x.userData.cristal) x.layers.enable(1) }); return o }

  /** Cristal de los objetos: repite `cristal.gdshader`. Va en la capa 2: solo se ve en la imagen, no en normales ni profundidad. */
  const vidrio = () => new T.ShaderMaterial({ transparent: true, depthWrite: false, vertexColors: true, side: T.DoubleSide, name: 'cristal',
    vertexShader: 'varying vec3 vN, vC; void main(){ vN = normalize(normalMatrix * normal); vC = color.rgb; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }',
    fragmentShader: `varying vec3 vN, vC; void main(){
      vec3 n = normalize(vN), ojo = vec3(0., 0., 1.);
      float f = pow(1. - abs(dot(n, ojo)), 2.5), destello = pow(max(dot(reflect(-normalize(vec3(.4, .6, .7)), n), ojo), 0.), 18.);
      gl_FragColor = vec4(mix(vC * .9, vec3(1.), f * .5 + destello * .8), clamp(.2 + .45 * f + destello * .6, 0., .9));
    }` })

  /** Prepara el dibujo de una escena. `focos` son las luces puntuales que dejan halo en la niebla.
      `lago`, si lo hay, es { geo, y }: una lámina plana y la altura a la que está. */
  function crear(lienzo, escena, focos, rampa, lago) {
    const n = Math.max(1, focos.length)
    const R = new T.WebGLRenderer({ canvas: lienzo, antialias: false, preserveDrawingBuffer: true })
    R.shadowMap.enabled = true; R.shadowMap.type = T.BasicShadowMap
    const sol = new T.DirectionalLight('#fff', 1), ambiente = new T.HemisphereLight('#fff', '#fff', 1)
    sol.castShadow = true; sol.shadow.mapSize.set(2048, 2048); sol.shadow.normalBias = .06
    Object.assign(sol.shadow.camera, { left: -34, right: 34, top: 34, bottom: -34, near: 1, far: 120 })
    escena.add(sol, ambiente)
    const camara = new T.OrthographicCamera(-1, 1, 1, -1, 1, 170), der = new T.Vector3(), arr = new T.Vector3(), adelante = new T.Vector3()
    let E = BASE, escala = 1, ancho = 1, alto = 1
    const matNormal = new T.MeshNormalMaterial()
    // Lo destacado se dibuja otra vez sobre las normales, solo en el canal alfa.
    const matMarca = new T.ShaderMaterial({ vertexShader: '#include <common>\n#include <skinning_pars_vertex>\nvoid main(){\n#include <skinbase_vertex>\n#include <begin_vertex>\n#include <skinning_vertex>\n#include <project_vertex>\n}', fragmentShader: 'void main(){ gl_FragColor = vec4(0., 0., 0., .5); }',
      blending: T.CustomBlending, blendSrc: T.ZeroFactor, blendDst: T.OneFactor, blendSrcAlpha: T.OneFactor, blendDstAlpha: T.ZeroFactor, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -2 })
    const MARCA = 'float marca(vec2 p){ return step(abs(texture2D(tNormal, (floor(p) + .5) / res).a - .5), .1); }'
    const VS = 'void main(){ gl_Position = vec4(position.xy, 0., 1.); }'
    const cuadro = new T.Mesh(new T.PlaneGeometry(2, 2)), pase = new T.Scene(), camPase = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1)
    cuadro.frustumCulled = false; pase.add(cuadro)
    const rtColor = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, minFilter: T.NearestFilter, magFilter: T.NearestFilter, depthTexture: new T.DepthTexture(4, 4, T.UnsignedIntType) })
    const rtNormal = new T.WebGLRenderTarget(4, 4, { minFilter: T.NearestFilter, magFilter: T.NearestFilter })
    const rtMedio = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, minFilter: T.NearestFilter, magFilter: T.NearestFilter, depthBuffer: false })
    const rtPintura = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, minFilter: T.NearestFilter, magFilter: T.NearestFilter })
    const rtAero = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, minFilter: T.NearestFilter, magFilter: T.NearestFilter, depthBuffer: false })
    const rtFinal = new T.WebGLRenderTarget(4, 4, { minFilter: T.NearestFilter, magFilter: T.NearestFilter, depthBuffer: false })
    const U = Object.fromEntries(['contorno', 'arista', 'niebla', 'nieblaAltura', 'cierre', 'capas', 'halo', 'tramado', 'niveles', 'saturacion', 'contraste', 'tinte', 'pincel', 'largo', 'fundir', 'vibra', 'relieve', 'nitidez', 'aero', 'difuso', 'estela', 'grano'].map(k => [k, { value: 0 }]))
    Object.assign(U, {
      tColor: { value: rtColor.texture }, tNormal: { value: rtNormal.texture }, tHondo: { value: rtColor.depthTexture },
      res: { value: new T.Vector2() }, ancla: { value: new T.Vector2() }, inv: { value: new T.Matrix4() }, vista: { value: new T.Vector3() }, foco: { value: new T.Vector3() }, t: { value: 0 }, umbral: { value: .5 },
      nieblaColor: { value: new T.Color() }, tinteColor: { value: new T.Color() },
      luzP: { value: focos.length ? focos.map(f => f.position) : [new T.Vector3()] }, luzC: { value: Array.from({ length: n }, () => new T.Color(0)) },
      pal: { value: Array.from({ length: 32 }, () => new T.Vector3()) }, nPal: { value: 0 },
    })
    const matFinal = new T.ShaderMaterial({ depthTest: false, depthWrite: false, uniforms: U, vertexShader: VS, fragmentShader: `
      uniform sampler2D tColor, tNormal, tHondo; uniform vec2 res, ancla; uniform mat4 inv; uniform vec3 vista, foco, nieblaColor;
      uniform float contorno, arista, niebla, nieblaAltura, cierre, capas, halo, t, umbral, nitidez;
      uniform vec3 luzP[${n}], luzC[${n}]; ${RUIDO} ${TRAMA} ${MARCA}
      float hondo(vec2 p){ return texture2D(tHondo, (p + .5) / res).r * 169.; }
      vec3 normal(vec2 p){ return texture2D(tNormal, (p + .5) / res).rgb * 2. - 1.; }
      vec3 srgb(vec3 c){ return mix(c * 12.92, 1.055 * pow(max(c, 0.), vec3(1. / 2.4)) - .055, step(.0031308, c)); }
      void main(){
        vec2 p = floor(gl_FragCoord.xy);
        vec3 c = texture2D(tColor, (p + .5) / res).rgb;
        float d = hondo(p), tr = trama(p + ancla) + .02;
        vec3 n = normal(p);
        float fuera = 0., canto = 0.;
        for (int i = 0; i < 4; i++) {
          vec2 o = i == 0 ? vec2(1, 0) : i == 1 ? vec2(-1, 0) : i == 2 ? vec2(0, 1) : vec2(0, -1);
          float dd = hondo(p + o) - d; vec3 dn = n - normal(p + o);
          fuera = max(fuera, smoothstep(umbral, umbral * 1.6, dd));
          canto = max(canto, step(abs(dd), umbral * .7) * smoothstep(.25, .6, length(dn)) * step(.01, dot(dn, vec3(.4, 1., .3))));
        }
        c *= 1. - contorno * fuera;
        c *= 1. + arista * canto * (1. - fuera) * 1.6;

        // Niebla sobre la posición real de cada punto: por altura, con jirones, y un cierre alrededor del foco.
        vec4 q = inv * vec4((p + .5) / res * 2. - 1., texture2D(tHondo, (p + .5) / res).r * 2. - 1., 1.);
        vec3 w = q.xyz / q.w;
        float jiron = ruido(w.xz * .16 + vec2(t * .35, t * .1)) * .65 + ruido(w.xz * .43 - vec2(t * .2, t * .3)) * .35;
        float f = niebla * exp(-max(w.y, 0.) / nieblaAltura) * smoothstep(.1, .8, jiron + niebla * .35) * 1.15;
        f = max(f, smoothstep(cierre * .45, cierre, length(w.xz - foco.xz) + (jiron - .5) * 7.));
        if (d > 168.) f = 1.;
        f = clamp(f, 0., 1.) * (1. - .55 * nitidez * marca(p));
        if (capas > 0.) f = floor(f * capas + tr) / capas;
        c = mix(c, nieblaColor, f);
        for (int i = 0; i < ${n}; i++) {
          vec3 a = w - luzP[i]; float delante = dot(a, vista);
          float r = length(a - delante * vista);
          c += luzC[i] * halo * (exp(-r * 1.1) * .55 + exp(-r * .4) * .16) * smoothstep(-1.2, .4, delante) * (.35 + niebla);
        }

        gl_FragColor = vec4(srgb(clamp(c, 0., 1.)), 1.);
      }` })
    const matColor = new T.ShaderMaterial({ depthTest: false, depthWrite: false, uniforms: { ...U, tex: { value: rtMedio.texture } }, vertexShader: VS, fragmentShader: `
      uniform sampler2D tex, tNormal, tHondo; uniform vec2 res, ancla; uniform vec3 tinteColor, pal[32]; uniform int nPal; uniform float tramado, niveles, saturacion, contraste, tinte, nitidez, aero; ${TRAMA} ${MARCA}
      void main(){
        vec2 p = floor(gl_FragCoord.xy); vec3 c = texture2D(tex, (p + .5) / res).rgb; float tr = trama(p + ancla) + .02;
        if (nitidez > 0. && marca(p) < .5) { // contorno por fuera, salvo donde algo lo tapa
          float z = texture2D(tHondo, (p + .5) / res).r, k = 0.;
          for (int i = 0; i < 4; i++) { vec2 o = p + (i == 0 ? vec2(1, 0) : i == 1 ? vec2(-1, 0) : i == 2 ? vec2(0, 1) : vec2(0, -1)); k = max(k, marca(o) * step(texture2D(tHondo, (o + .5) / res).r, z)); }
          c = mix(c, c * .2 + tinteColor * .12, k * nitidez * .9 * (1. - aero));
        }
        float l = dot(c, vec3(.3, .59, .11));
        c = mix(c, tinteColor + c * .5, tinte * pow(1. - l, 3.));
        c = mix(vec3(dot(c, vec3(.3, .59, .11))), c, saturacion);
        c = clamp((c - .42) * contraste + .42, 0., 1.);
        if (nPal > 0) {
          c += (tr - .5) * tramado * .3;
          float mejor = 1e9; vec3 e = c;
          for (int i = 0; i < 32; i++) { if (i >= nPal) break; vec3 v = (c - pal[i]) * vec3(.55, .77, .4); float k = dot(v, v); if (k < mejor) { mejor = k; e = pal[i]; } }
          c = e;
        } else if (niveles > 1.) c = floor(c * (niveles - 1.) + mix(.5, tr, tramado)) / (niveles - 1.);
        gl_FragColor = vec4(c, 1.);
      }` })
    // Aerógrafo: cada píxel mezcla puntos al azar de su alrededor, así el borde se deshace en grano y no en un desenfoque liso.
    // El azar va anclado al mundo, como las pinceladas. `pm` son los píxeles que ocupa un metro.
    const uAero = { ...U, tex: { value: null }, origen: { value: new T.Vector2() }, pm: { value: 1 } }
    const matAero = new T.ShaderMaterial({ depthTest: false, depthWrite: false, uniforms: uAero, vertexShader: VS, fragmentShader: `
      uniform sampler2D tex, tNormal; uniform vec2 res, origen; uniform float pm, aero, difuso, estela, grano, nitidez; ${RUIDO} ${MARCA}
      vec3 en(vec2 p){ return texture2D(tex, (clamp(floor(p), vec2(1), res - 2.) + .5) / res).rgb; }
      float lum(vec3 c){ return dot(c, vec3(.3, .59, .11)); }
      void main(){
        vec2 p = floor(gl_FragCoord.xy), k = mod(p + origen, 911.), w = (p + origen) / pm;
        float a0 = h(k), a1 = h(k + 31.7), a2 = h(k + 73.1), propio = 0.;
        // Lo destacado se nota poco a poco, para que su silueta no quede recortada.
        for (int i = 0; i < 12; i++) { float g = float(i) * 2.39996 + a0 * 6.283; propio += marca(p + vec2(cos(g), sin(g)) * sqrt((float(i) + a1) / 12.) * aero * difuso * pm * .4) / 12.; }
        // Bordes que se pierden y se encuentran: el radio cambia de una zona a otra.
        float r = aero * difuso * pm * (.5 + ruido(w * .45)) * (1. - .75 * nitidez * propio), s = 0.; vec3 c = vec3(0);
        for (int i = 0; i < 40; i++) {
          float f = (float(i) + a1) / 40., g = float(i) * 2.39996 + a0 * 6.283, v = exp(-f * 2.5);
          c += en(p + vec2(cos(g) * .85, sin(g) * 1.2) * sqrt(f) * r) * v; s += v;
        }
        c /= s;
        // Estela: lo destacado tira de su color hacia arriba, en franjas de distinta altura.
        if (estela > 0. && propio < 1.) {
          float L = estela * pm * (.35 + .9 * ruido(vec2(w.x * 2.4 / max(difuso, .02), 3.))), fuerza = 0., n = 0.; vec3 e = vec3(0);
          for (int i = 0; i < 28; i++) {
            float d = (float(i) + a2) / 28.; vec2 q = p + vec2((a0 - .5) * difuso * .5 * pm, -d * L);
            if (q.y > 0. && marca(q) > .5) { vec3 x = en(q); float v = (1. - d) * (.15 + lum(x)); e += x * v; n += v; fuerza = max(fuerza, 1. - d); }
          }
          if (n > 0.) { e /= n; c = mix(c, max(c, e * 1.15), fuerza * aero * (1. - propio)); }
        }
        float tela = ruido(vec2(k.x * .8, k.y * .22)) + ruido(vec2(k.x * .22, k.y * .8)) - 1.;
        c += grano * aero * ((a2 - .5) * .1 + tela * .07) * (.35 + lum(c));
        gl_FragColor = vec4(c, 1.);
      }` })
    const matAmplia = new T.ShaderMaterial({ depthTest: false, depthWrite: false, vertexShader: VS, uniforms: { tex: { value: rtFinal.texture }, res: { value: new T.Vector2() }, esc: { value: 1 }, resto: { value: new T.Vector2() } },
      fragmentShader: 'uniform sampler2D tex; uniform vec2 res, resto; uniform float esc; void main(){ gl_FragColor = vec4(texture2D(tex, (floor(gl_FragCoord.xy / esc + 1. + resto) + .5) / res).rgb, 1.); }' })

    // Pincel: tres capas de pinceladas, de gruesas a finas. Cada una es un rectángulo que toma el color de la escena en su centro.
    // Su sitio y su azar dependen de la celda del mundo, así que al mover la cámara viajan con el paisaje.
    const pintura = new T.Scene()
    const fondoPintura = new T.Mesh(new T.PlaneGeometry(2, 2), new T.ShaderMaterial({ depthTest: false, depthWrite: false, vertexShader: VS, uniforms: { tex: { value: rtMedio.texture }, res: U.res }, fragmentShader: 'uniform sampler2D tex; uniform vec2 res; void main(){ gl_FragColor = vec4(texture2D(tex, gl_FragCoord.xy / res).rgb, 1.); }' }))
    fondoPintura.frustumCulled = false; fondoPintura.renderOrder = -1; pintura.add(fondoPintura)
    const uPincel = { ...U, tex: { value: rtMedio.texture }, origen: { value: new T.Vector2() }, aguaY: { value: lago ? lago.y : -1e4 } }
    const capasPincel = [[1.5, 3, 0], [.85, 2.2, .07], [.42, 2.4, .16], [.2, 1.7, 0]].map(([grosor, cubre, detalle], i) => {
      const geo = new T.InstancedBufferGeometry(), base = new T.PlaneGeometry(2, 2)
      geo.index = base.index; geo.setAttribute('position', base.attributes.position); geo.instanceCount = 0
      const m = new T.Mesh(geo, new T.ShaderMaterial({ side: T.DoubleSide, uniforms: { ...uPincel, celda: { value: 1 }, ancho: { value: 1 }, base: { value: new T.Vector2() }, cols: { value: 1 } }, vertexShader: `
        uniform sampler2D tex, tHondo, tNormal; uniform vec2 res, origen, base; uniform mat4 inv;
        uniform float celda, ancho, cols, pincel, largo, fundir, vibra, aguaY, nitidez;
        varying vec2 q; varying vec3 col; varying float semilla, luzV, propia; ${RUIDO} ${MARCA}
        vec3 en(vec2 p){ return texture2D(tex, (clamp(floor(p), vec2(1), res - 2.) + .5) / res).rgb; }
        float lum(vec3 c){ return dot(c, vec3(.3, .59, .11)); }
        void main(){
          float id = float(gl_InstanceID); vec2 c = base + vec2(mod(id, cols), floor(id / cols));
          vec2 k = mod(c, 911.) + ${i * 37}.; vec4 r = vec4(h(k), h(k + 17.3), h(k + 41.7), h(k + 73.1)); float r5 = h(k + 5.9), r6 = h(k + 93.7);
          vec2 p = (c + .5 + (r.xy - .5) * 1.1) * celda - origen;
          q = position.xy; semilla = r.z; luzV = 0.; col = vec3(0); gl_Position = vec4(2., 2., 2., 1.);
          if (r5 > pincel * 1.02 || any(lessThan(p, vec2(-ancho * largo))) || any(greaterThan(p, res + ancho * largo))) return;
          // La última capa es solo para lo destacado; las gruesas lo dejan en paz.
          propia = marca(p); float respeta = step(h(k + 29.), nitidez);
          if (${i === 3 ? 'propia < .5 || respeta < .5' : 'propia * respeta > .5'}) return;
          vec3 c0 = en(p); float w = max(1.5, ancho);
          vec3 a = en(p + vec2(w, 0)), b = en(p - vec2(w, 0)), d = en(p + vec2(0, w)), e = en(p - vec2(0, w));
          vec2 g = vec2(lum(a) - lum(b), lum(d) - lum(e));
          float detalle = max(max(length(a - c0), length(b - c0)), max(length(d - c0), length(e - c0)));
          vec2 uv = (clamp(floor(p), vec2(0), res - 1.) + .5) / res; float z = texture2D(tHondo, uv).r;
          vec4 m = inv * vec4(uv * 2. - 1., z * 2. - 1., 1.); vec3 n = texture2D(tNormal, uv).rgb * 2. - 1.;
          float agua = step(abs(m.y / m.w - aguaY), .03);
          if (detalle * mix(1., .6, agua) < ${detalle.toFixed(2)} + (r6 - .5) * .1 * ${i ? '1.' : '0.'} ) return;
          // Sigue los bordes; donde no los hay, se deja llevar por una corriente suave. En el agua, horizontal.
          float ang = (ruido((c * celda) / (ancho * 9.) + 3.) - .5) * 3.4 + (r.w - .5) * .9, borde = atan(g.y, g.x) + 1.5708;
          vec2 dir = mix(vec2(cos(2. * ang), sin(2. * ang)), vec2(cos(2. * borde), sin(2. * borde)), smoothstep(.03, .2, length(g)) * .85);
          ang = mix(.5 * atan(dir.y, dir.x), (r.w - .5) * .16, agua);
          vec2 eje = vec2(cos(ang), sin(ang)); float l = ancho * .5 * largo * (.7 + r.x * .6) * mix(1., 1.35, agua);
          float corte = max(length(en(p + eje * l) - c0), length(en(p - eje * l) - c0));
          l *= mix(1. - .65 * smoothstep(.08, .3, corte), 1., fundir); l = max(l, ancho * .5);
          // Color: el del centro, contagiado por un vecino, y separado en tonos cálidos y fríos.
          float vuelta = r6 * 6.283; vec2 pv = p + vec2(cos(vuelta), sin(vuelta)) * ancho * (1. + 2.5 * r.y) * fundir; vec3 vecino = en(pv);
          col = mix(c0, vecino, fundir * r.z * .75 * (1. - nitidez * max(propia, marca(pv))));
          float calor = (r.w - .5) * 2.;
          col += vibra * (1. - .7 * nitidez * propia) * (vec3(1., .15, -1.) * calor * .085 + vec3(1., -.8, .9) * (r.y - .5) * .1 + (r.x - .5) * .12) * (.45 + lum(col));
          luzV = cos(ang);
          vec2 s = p + eje * position.x * l + vec2(-eje.y, eje.x) * position.y * ancho * .5 * (.8 + r.y * .4);
          gl_Position = vec4(s / res * 2. - 1., (${(.75 - i * .25).toFixed(2)} + h(k + 61.) * .24) * 2. - 1., 1.);
        }`, fragmentShader: `
        varying vec2 q; varying vec3 col; varying float semilla, luzV, propia; uniform sampler2D tNormal; uniform vec2 res; uniform float relieve, nitidez; ${RUIDO} ${MARCA}
        void main(){
          float cerda = ruido(vec2(q.y * 4. + semilla * 57., q.x * 1.3 + semilla * 23.));
          if (abs(q.y) > sqrt(max(0., 1. - pow(abs(q.x), 3.))) * (.78 + cerda * .3) || cerda < smoothstep(.3, 1.1, q.x) * .8) discard;
          if (abs(marca(gl_FragCoord.xy) - propia) > .5 && fract(semilla * 7.31) < nitidez) discard;
          gl_FragColor = vec4(col * (1. + relieve * ((cerda - .5) * .4 + q.y * luzV * .13)), 1.);
        }` }))
      m.frustumCulled = false; pintura.add(m)
      return { m, grosor, cubre }
    })
    function pintar(u, a, b) {
      uPincel.origen.value.set(a, b)
      for (const { m, grosor, cubre } of capasPincel) {
        const v = m.material.uniforms, w = E.trazo * grosor / u, borde = w * E.largo
        let g = w * Math.sqrt(E.largo * .8 / cubre); g = Math.max(g, Math.sqrt((ancho + borde * 2) * (alto + borde * 2) / 60000))
        const x0 = Math.floor((a - borde) / g), y0 = Math.floor((b - borde) / g), cols = Math.ceil((ancho + borde * 2) / g) + 1, filas = Math.ceil((alto + borde * 2) / g) + 1
        v.celda.value = g; v.ancho.value = w; v.base.value.set(x0, y0); v.cols.value = cols; m.geometry.instanceCount = cols * filas
      }
      R.setRenderTarget(rtPintura); R.render(pintura, camPase)
    }

    // Agua: una lámina que refleja la escena vista desde abajo, rota por ondas horizontales.
    let agua = null, camReflejo, rtReflejo
    const cielo = new T.Color(), uAgua = { tex: { value: null }, mat: { value: new T.Matrix4() }, der: { value: der }, aguaColor: { value: new T.Color() }, luzA: { value: new T.Color() }, reflejo: { value: 0 }, ondas: { value: 0 }, vista: { value: 1 }, t: U.t }
    if (lago) {
      camReflejo = new T.OrthographicCamera(-1, 1, 1, -1, 1, 260)
      rtReflejo = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, minFilter: T.LinearFilter, magFilter: T.LinearFilter }); uAgua.tex.value = rtReflejo.texture
      agua = new T.Mesh(lago.geo, new T.ShaderMaterial({ uniforms: uAgua, vertexShader: 'varying vec3 w; void main(){ vec4 p = modelMatrix * vec4(position, 1.); w = p.xyz; gl_Position = projectionMatrix * viewMatrix * p; }', fragmentShader: `
        varying vec3 w; uniform sampler2D tex; uniform mat4 mat; uniform vec3 der, aguaColor, luzA; uniform float reflejo, ondas, vista, t; ${RUIDO}
        void main(){
          vec2 q = vec2(dot(w, der), dot(w.xz, vec2(-der.z, der.x)));
          float a = ruido(vec2(q.x * .45 + t * .25, q.y * 2.6 - t * .5)), b = ruido(vec2(q.x * .9 - t * .3, q.y * 5.5 + t * .4));
          float o = (a - .5) * .7 + (b - .5) * .3;
          vec4 p = mat * vec4(w, 1.); vec2 uv = p.xy / p.w * .5 + .5;
          uv += vec2(o * .9, (b - .5) * 1.6) * ondas / vista;
          vec3 c = mix(aguaColor, texture2D(tex, clamp(uv, .002, .998)).rgb, reflejo * (.82 + o * .5));
          c += aguaColor * o * ondas * .5 + luzA * smoothstep(.74, .8, a * .55 + b * .45) * ondas * .35;
          gl_FragColor = vec4(c, 1.);
        }` }))
      agua.position.y = lago.y; escena.add(agua)
    }
    function reflejar(f) {
      const y = lago.y, p = camara.position
      Object.assign(camReflejo, { left: camara.left, right: camara.right, top: camara.top, bottom: camara.bottom })
      camReflejo.position.set(p.x, 2 * y - p.y, p.z); camReflejo.up.set(0, 1, 0); camReflejo.lookAt(f.x, 2 * y - f.y, f.z)
      camReflejo.updateProjectionMatrix(); camReflejo.updateMatrixWorld()
      uAgua.mat.value.multiplyMatrices(camReflejo.projectionMatrix, camReflejo.matrixWorldInverse); uAgua.vista.value = camara.top - camara.bottom
      const fondo = escena.background; escena.background = cielo; agua.visible = false
      R.setRenderTarget(rtReflejo); R.render(escena, camReflejo); agua.visible = true; escena.background = fondo
    }

    function medir() {
      const pr = Math.min(devicePixelRatio || 1, 3), w = Math.max(1, Math.round(lienzo.clientWidth * pr)), hh = Math.max(1, Math.round(lienzo.clientHeight * pr))
      if (lienzo.width !== w || lienzo.height !== hh) R.setSize(w, hh, false)
      // El tamaño del píxel es siempre entero; si el hueco es pequeño se ve menos bosque, no otro píxel.
      escala = Math.max(1, Math.round(hh / E.alto))
      ancho = Math.ceil(w / escala) + 3; alto = Math.ceil(hh / escala) + 3
      if (rtColor.width !== ancho || rtColor.height !== alto) for (const r of [rtColor, rtNormal, rtMedio, rtPintura, rtAero, rtFinal, ...(lago ? [rtReflejo] : [])]) r.setSize(ancho, alto)
      U.res.value.set(ancho, alto); matAmplia.uniforms.res.value.set(ancho, alto); matAmplia.uniforms.esc.value = escala
    }
    function aplicar(estilo) {
      E = estilo; uMugre.textura.value = E.textura && globalThis.MUGRE ? E.textura : 0
      for (const k in U) if (typeof E[k] === 'number') U[k].value = E[k]
      U.nitidez.value = E.pincel > 0 || E.aero > 0 ? E.nitidez : 0
      U.nieblaColor.value.set(E.nieblaColor)
      const crudo = x => [1, 3, 5].map(i => parseInt(x.slice(i, i + 2), 16) / 255)
      U.tinteColor.value.setRGB(...crudo(E.tinteColor), T.LinearSRGBColorSpace)
      U.nPal.value = E.colores.length
      E.colores.forEach((x, i) => U.pal.value[i].set(...crudo(x)))
      for (let i = 0; i < 256; i++) rampa.image.data[i] = E.pasos ? 70 + 185 * Math.floor(i / 256 * E.pasos) / Math.max(1, E.pasos - 1) : 70 + 185 * i / 255
      rampa.needsUpdate = true
      sol.color.set(E.luzColor); sol.intensity = E.luzFuerza
      const a = T.MathUtils.degToRad(E.luzGiro)
      sol.position.set(Math.sin(a) * 34, 40, Math.cos(a) * 34)
      ambiente.color.set(E.ambienteColor); ambiente.groundColor.set(E.ambienteColor).multiplyScalar(.45); ambiente.intensity = E.ambienteFuerza
      escena.background = U.nieblaColor.value
      cielo.set(E.nieblaColor).lerp(sol.color, .25).multiplyScalar(.78)
      uAgua.aguaColor.value.set(E.aguaColor).lerp(U.nieblaColor.value, .15); uAgua.luzA.value.copy(sol.color).multiplyScalar(Math.min(1, E.luzFuerza / 3)); uAgua.reflejo.value = E.reflejo; uAgua.ondas.value = E.ondas
    }

    function dibujar(foco) {
      medir()
      const inc = T.MathUtils.degToRad(E.inclinacion), g = T.MathUtils.degToRad(E.giro), u = E.zoom / E.alto
      adelante.set(-Math.sin(g) * Math.cos(inc), -Math.sin(inc), -Math.cos(g) * Math.cos(inc))
      der.set(Math.cos(g), 0, -Math.sin(g)); arr.crossVectors(der, adelante)
      const f = foco.clone(), resto = matAmplia.uniforms.resto.value.set(0, 0)
      U.ancla.value.set(0, 0); const pa = Math.round(f.dot(der) / u), pb = Math.round(f.dot(arr) / u)
      if (E.estable) {
        // La cámara avanza de píxel en píxel y la fracción que falta se desplaza al ampliar.
        const a = f.dot(der) / u, b = f.dot(arr) / u, ra = a - Math.round(a), rb = b - Math.round(b)
        f.addScaledVector(der, -ra * u).addScaledVector(arr, -rb * u); resto.set(ra, rb)
        // El tramado se ancla al mundo, no a la pantalla.
        U.ancla.value.set(T.MathUtils.euclideanModulo(Math.round(a), 64), T.MathUtils.euclideanModulo(Math.round(b), 64))
      }
      camara.left = -ancho * u / 2; camara.right = ancho * u / 2; camara.top = alto * u / 2; camara.bottom = -alto * u / 2
      camara.position.copy(f).addScaledVector(adelante, -80); camara.lookAt(f)
      camara.updateProjectionMatrix(); camara.updateMatrixWorld()
      U.inv.value.multiplyMatrices(camara.matrixWorld, camara.projectionMatrixInverse); U.vista.value.copy(adelante); U.foco.value.copy(foco)
      if (lago) reflejar(f)
      camara.layers.enable(2); R.setRenderTarget(rtColor); R.render(escena, camara); camara.layers.disable(2)
      escena.overrideMaterial = matNormal; const fondo = escena.background; escena.background = null; R.shadowMap.autoUpdate = false
      R.setRenderTarget(rtNormal); R.render(escena, camara)
      if (U.nitidez.value) { escena.overrideMaterial = matMarca; R.autoClear = false; camara.layers.set(1); R.render(escena, camara); camara.layers.set(0); R.autoClear = true }
      escena.overrideMaterial = null; escena.background = fondo; R.shadowMap.autoUpdate = true
      cuadro.material = matFinal; R.setRenderTarget(rtMedio); R.render(pase, camPase)
      if (E.pincel > 0) pintar(u, pa, pb)
      let dibujo = E.pincel > 0 ? rtPintura : rtMedio
      if (E.aero > 0) {
        uAero.tex.value = dibujo.texture; uAero.origen.value.set(pa, pb); uAero.pm.value = 1 / u
        cuadro.material = matAero; R.setRenderTarget(rtAero); R.render(pase, camPase); dibujo = rtAero
      }
      matColor.uniforms.tex.value = dibujo.texture
      cuadro.material = matColor; R.setRenderTarget(rtFinal); R.render(pase, camPase)
      cuadro.material = matAmplia; R.setRenderTarget(null); R.render(pase, camPase)
    }

    /** Del mundo a la pantalla, en píxeles CSS del lienzo (con el desplazamiento fino que estabiliza los píxeles). */
    function aPantalla(v) {
      const p = v.clone().project(camara), pr = lienzo.width / lienzo.clientWidth, r = matAmplia.uniforms.resto.value
      return [((p.x + 1) / 2 * ancho - 1 - r.x) * escala / pr, lienzo.clientHeight - ((p.y + 1) / 2 * alto - 1 - r.y) * escala / pr]
    }
    /** Del lienzo (píxeles CSS) a un rayo en el mundo. */
    function rayo(x, y) {
      const pr = lienzo.width / lienzo.clientWidth, r = matAmplia.uniforms.resto.value
      const nx = ((x * pr / escala + 1 + r.x) / ancho) * 2 - 1, ny = (((lienzo.clientHeight - y) * pr / escala + 1 + r.y) / alto) * 2 - 1
      const rc = new T.Raycaster(); rc.setFromCamera(new T.Vector2(nx, ny), camara); return rc.ray
    }
    return { R, U, sol, camara, aplicar, dibujar, aPantalla, rayo, get escala() { return escala } }
  }
  return { PALETAS, GRUPOS, LISTA, BASE, INICIOS, colores, sanear, crearRampa, destacar, vidrio, ensuciar, crear }
}
