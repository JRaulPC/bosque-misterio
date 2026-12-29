// Quita el fondo de una imagen y la recorta a lo que queda. Lo usan el Taller y `npm run -s personajes -- sin-fondo`.
import { execFile, execFileSync } from 'node:child_process'
import { existsSync, mkdtempSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { promisify } from 'node:util'

const FUENTE = fileURLToPath(new URL('sinfondo.m', import.meta.url)), PROGRAMA = join(tmpdir(), 'tory1-sinfondo')
const fallo = t => Object.assign(new Error(t), { claro: true })
function compilar() {
  if (existsSync(PROGRAMA) && statSync(PROGRAMA).mtimeMs >= statSync(FUENTE).mtimeMs) return
  const nuevo = `${PROGRAMA}.${process.pid}`
  try { execFileSync('clang', ['-fobjc-arc', ...['Foundation', 'CoreImage', 'CoreGraphics', 'CoreVideo', 'ImageIO', 'Vision'].flatMap(f => ['-framework', f]), '-o', nuevo, FUENTE], { stdio: 'pipe' }) }
  catch (e) { console.error(String(e.stderr ?? e.message)); throw fallo('No se puede preparar el quitador de fondos: faltan las herramientas de Apple. En una terminal: xcode-select --install') }
  renameSync(nuevo, PROGRAMA)
}
/** Recibe los datos de una imagen y devuelve los de un PNG con el fondo transparente. */
export async function quitarFondo(datos) {
  if (process.platform !== 'darwin') throw fallo('Quitar el fondo solo funciona en un Mac.')
  compilar()
  const d = mkdtempSync(join(tmpdir(), 'tory1-fondo-')), entra = join(d, 'entra'), sale = join(d, 'sale.png')
  try {
    writeFileSync(entra, datos)
    await promisify(execFile)(PROGRAMA, [entra, sale], { timeout: 60_000 })
    return readFileSync(sale)
  } catch (e) {
    if (e.code === 3) throw fallo('No distingo al personaje del fondo en esta imagen. Prueba con otra en la que se separe mejor.')
    throw fallo(`No se ha podido quitar el fondo. ${String(e.stderr ?? '').trim().split('\n').at(-1) || e.message}`)
  } finally { rmSync(d, { recursive: true, force: true }) }
}
