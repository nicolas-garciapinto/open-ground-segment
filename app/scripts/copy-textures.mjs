// Copia las texturas del globo desde el paquete three-globe a public/textures, para que la app
// funcione sin conexión y sin depender de un CDN. Se ejecuta solo tras `npm install` (postinstall).
// Las imágenes (NASA Blue Marble) no se versionan: viven en node_modules y se regeneran.
import { cpSync, mkdirSync } from "node:fs";

const origen = "node_modules/three-globe/example/img";
const destino = "public/textures";
mkdirSync(destino, { recursive: true });
for (const f of ["earth-blue-marble.jpg", "earth-topology.png", "night-sky.png"]) {
  cpSync(`${origen}/${f}`, `${destino}/${f}`);
}
console.log(`Texturas copiadas a ${destino}`);
