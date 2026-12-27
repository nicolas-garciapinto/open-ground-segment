// Copies the globe textures from the three-globe package to public/textures, so the app works offline
// and without a CDN. It runs on its own after `npm install` (postinstall).
// The images (NASA Blue Marble) are not versioned: they live in node_modules and are copied again.
import { cpSync, mkdirSync } from "node:fs";

const source = "node_modules/three-globe/example/img";
const target = "public/textures";
mkdirSync(target, { recursive: true });
for (const f of ["earth-blue-marble.jpg", "earth-topology.png", "night-sky.png"]) {
  cpSync(`${source}/${f}`, `${target}/${f}`);
}
console.log(`Textures copied to ${target}`);
