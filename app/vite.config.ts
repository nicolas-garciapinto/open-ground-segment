import { defineConfig } from "vite";

export default defineConfig({
  server: {
    port: 5173,
    // En desarrollo, las llamadas a /api van a la API de Python (uvicorn en el puerto 8000).
    proxy: { "/api": "http://127.0.0.1:8000" },
  },
  // satellite.js 7 trae una versión WebAssembly con workers que usa "top-level await":
  // hace falta compilar para navegadores modernos y empaquetar los workers como módulos ES.
  build: { target: "es2022" },
  worker: { format: "es" },
  optimizeDeps: { esbuildOptions: { target: "es2022" } },
});
