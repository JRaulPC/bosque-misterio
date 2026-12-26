// Píxel del juego: ajustes de estilo y dibujo 3D a baja resolución. Lo usan el laboratorio y el generador.
// Es un script normal, no un módulo, para que las páginas se abran con doble clic. Uso: const Px = crearPixel(THREE)
globalThis.crearPixel = T => {
  const PALETAS = {
    Abeto: '0b1210 14211d 1d332c 2b4a3b 3f6650 5f8a66 93ad7c c9c99a 2a2430 4a3440 7a3b3b b5482f e08a3c f4cf73 8aa3a8 d9e4dc',
    Telón: '12080c 260d14 45121b 6e1a20 a32a26 d14a32 ee8a55 f8cf9b 1a1824 2c2a3e 48455c 716a7d a39a9f d8cfc4 244044 4d7a74',
    Alba: '1b1f2e 2b3349 3f4d66 5a6d84 7d92a0 a7b6b5 d0d4c6 f0e8d2 3a3340 5e4a52 8b6560 b98a70 e0b58a 2f4a45 4e6f5c 7f9a74',
  }
  const GRUPOS = [
    ['Píxel', [
      ['alto', 'Líneas de alto', 'lista', { 135: '135, enorme', 180: '180, grande', 216: '216', 270: '270, medio', 360: '360, fino', 540: '540, muy fino' }, 270, 'A pantalla completa en 1080p, 270 da píxeles de 4×4.'],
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
    ]],
  ]
  const LISTA = GRUPOS.flatMap(g => g[1])
  const BASE = { ...Object.fromEntries(LISTA.map(c => [c[0], c[4]])), colores: [] }
  const colores = n => PALETAS[n].split(' ').map(c => '#' + c)
  const INICIOS = {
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

  /** Prepara el dibujo de una escena. `focos` son las luces puntuales que dejan halo en la niebla. */
  function crear(lienzo, escena, focos, rampa) {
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
    const VS = 'void main(){ gl_Position = vec4(position.xy, 0., 1.); }'
    const cuadro = new T.Mesh(new T.PlaneGeometry(2, 2)), pase = new T.Scene(), camPase = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1)
    cuadro.frustumCulled = false; pase.add(cuadro)
    const rtColor = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, minFilter: T.NearestFilter, magFilter: T.NearestFilter, depthTexture: new T.DepthTexture(4, 4, T.UnsignedIntType) })
    const rtNormal = new T.WebGLRenderTarget(4, 4, { minFilter: T.NearestFilter, magFilter: T.NearestFilter })
    const rtFinal = new T.WebGLRenderTarget(4, 4, { minFilter: T.NearestFilter, magFilter: T.NearestFilter, depthBuffer: false })
    const U = Object.fromEntries(['contorno', 'arista', 'niebla', 'nieblaAltura', 'cierre', 'capas', 'halo', 'tramado', 'niveles', 'saturacion', 'contraste', 'tinte'].map(k => [k, { value: 0 }]))
    Object.assign(U, {
      tColor: { value: rtColor.texture }, tNormal: { value: rtNormal.texture }, tHondo: { value: rtColor.depthTexture },
      res: { value: new T.Vector2() }, ancla: { value: new T.Vector2() }, inv: { value: new T.Matrix4() }, vista: { value: new T.Vector3() }, foco: { value: new T.Vector3() }, t: { value: 0 }, umbral: { value: .5 },
      nieblaColor: { value: new T.Color() }, tinteColor: { value: new T.Color() },
      luzP: { value: focos.length ? focos.map(f => f.position) : [new T.Vector3()] }, luzC: { value: Array.from({ length: n }, () => new T.Color(0)) },
      pal: { value: Array.from({ length: 32 }, () => new T.Vector3()) }, nPal: { value: 0 },
    })
    const matFinal = new T.ShaderMaterial({ depthTest: false, depthWrite: false, uniforms: U, vertexShader: VS, fragmentShader: `
      uniform sampler2D tColor, tNormal, tHondo; uniform vec2 res, ancla; uniform mat4 inv; uniform vec3 vista, foco, nieblaColor, tinteColor;
      uniform float contorno, arista, niebla, nieblaAltura, cierre, capas, halo, tramado, niveles, saturacion, contraste, tinte, t, umbral;
      uniform vec3 luzP[${n}], luzC[${n}], pal[32]; uniform int nPal;
      float hondo(vec2 p){ return texture2D(tHondo, (p + .5) / res).r * 169.; }
      vec3 normal(vec2 p){ return texture2D(tNormal, (p + .5) / res).rgb * 2. - 1.; }
      float b2(vec2 a){ a = floor(a); return fract(a.x / 2. + a.y * a.y * .75); }
      float trama(vec2 a){ return (b2(a * .25) * .0625 + b2(a * .5) * .25 + b2(a)) * 1. / 1.3125; }
      float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
      float ruido(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.), f.x), f.y); }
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
        f = clamp(f, 0., 1.);
        if (capas > 0.) f = floor(f * capas + tr) / capas;
        c = mix(c, nieblaColor, f);
        for (int i = 0; i < ${n}; i++) {
          vec3 a = w - luzP[i]; float delante = dot(a, vista);
          float r = length(a - delante * vista);
          c += luzC[i] * halo * (exp(-r * 1.1) * .55 + exp(-r * .4) * .16) * smoothstep(-1.2, .4, delante) * (.35 + niebla);
        }

        c = srgb(clamp(c, 0., 1.));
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
    const matAmplia = new T.ShaderMaterial({ depthTest: false, depthWrite: false, vertexShader: VS, uniforms: { tex: { value: rtFinal.texture }, res: { value: new T.Vector2() }, esc: { value: 1 }, resto: { value: new T.Vector2() } },
      fragmentShader: 'uniform sampler2D tex; uniform vec2 res, resto; uniform float esc; void main(){ gl_FragColor = vec4(texture2D(tex, (floor(gl_FragCoord.xy / esc + 1. + resto) + .5) / res).rgb, 1.); }' })

    function medir() {
      const pr = Math.min(devicePixelRatio || 1, 3), w = Math.max(1, Math.round(lienzo.clientWidth * pr)), hh = Math.max(1, Math.round(lienzo.clientHeight * pr))
      if (lienzo.width !== w || lienzo.height !== hh) R.setSize(w, hh, false)
      // El tamaño del píxel es siempre entero; si el hueco es pequeño se ve menos bosque, no otro píxel.
      escala = Math.max(1, Math.round(hh / E.alto))
      ancho = Math.ceil(w / escala) + 3; alto = Math.ceil(hh / escala) + 3
      if (rtColor.width !== ancho || rtColor.height !== alto) for (const r of [rtColor, rtNormal, rtFinal]) r.setSize(ancho, alto)
      U.res.value.set(ancho, alto); matAmplia.uniforms.res.value.set(ancho, alto); matAmplia.uniforms.esc.value = escala
    }
    function aplicar(estilo) {
      E = estilo
      for (const k in U) if (typeof E[k] === 'number') U[k].value = E[k]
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
    }

    function dibujar(foco) {
      medir()
      const inc = T.MathUtils.degToRad(E.inclinacion), g = T.MathUtils.degToRad(E.giro), u = E.zoom / E.alto
      adelante.set(-Math.sin(g) * Math.cos(inc), -Math.sin(inc), -Math.cos(g) * Math.cos(inc))
      der.set(Math.cos(g), 0, -Math.sin(g)); arr.crossVectors(der, adelante)
      const f = foco.clone(), resto = matAmplia.uniforms.resto.value.set(0, 0)
      U.ancla.value.set(0, 0)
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
      R.setRenderTarget(rtColor); R.render(escena, camara)
      escena.overrideMaterial = matNormal; const fondo = escena.background; escena.background = null; R.shadowMap.autoUpdate = false
      R.setRenderTarget(rtNormal); R.render(escena, camara)
      escena.overrideMaterial = null; escena.background = fondo; R.shadowMap.autoUpdate = true
      cuadro.material = matFinal; R.setRenderTarget(rtFinal); R.render(pase, camPase)
      cuadro.material = matAmplia; R.setRenderTarget(null); R.render(pase, camPase)
    }

    return { R, U, sol, aplicar, dibujar, get escala() { return escala } }
  }
  return { PALETAS, GRUPOS, LISTA, BASE, INICIOS, colores, sanear, crearRampa, crear }
}
