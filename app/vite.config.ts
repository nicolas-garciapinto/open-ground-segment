import { defineConfig } from "vite";

export default defineConfig({
  server: {
    port: 5173,
    // In development, calls to /api go to the Python API (uvicorn on port 8000).
    proxy: { "/api": "http://127.0.0.1:8000" },
  },
  // satellite.js 7 ships a WebAssembly build with workers that uses top-level await:
  // it needs a modern browser target and workers bundled as ES modules.
  build: { target: "es2022" },
  worker: { format: "es" },
  optimizeDeps: { esbuildOptions: { target: "es2022" } },
});
