# Fase 0 · Montar el entorno en Windows

Objetivo de hoy: herramientas instaladas, repositorio en GitHub y un primer script que calcula cuándo pasa Sentinel-2 sobre La Línea.

Todo se hace en **PowerShell normal** (no como administrador). Ábrelo desde el menú Inicio: "Terminal" o "PowerShell".

> Regla de oro en Windows: **después de instalar algo, cierra la terminal y abre una nueva.** Si un comando "no se reconoce", el 90 % de las veces es eso.

---

## Paso 1 · Comprobar winget

winget es el instalador de programas de Windows por línea de comandos (como una tienda de apps en texto).

```powershell
winget --version
```

Si da error, instala **"Instalador de aplicaciones" (App Installer)** desde Microsoft Store y vuelve a probar. Si prefieres no usar winget, cada paso tiene su enlace de descarga normal.

---

## Paso 2 · VS Code (el editor)

```powershell
winget install --id Microsoft.VisualStudioCode -e
```
Alternativa: https://code.visualstudio.com/

Cuando esté instalado, abre VS Code → icono de extensiones (cuadraditos a la izquierda) → instala:
- **Python** (de Microsoft)
- **Jupyter** (de Microsoft)
- Más adelante, en la fase de dbt: **dbt Power User**

---

## Paso 3 · Git (control de versiones)

```powershell
winget install --id Git.Git -e
```
Alternativa: https://git-scm.com/download/win (opciones por defecto en el instalador).

**Cierra y abre la terminal.** Después dile a Git quién eres:

```powershell
git config --global user.name "Nicolás García Pinto"
git config --global user.email "TU_CORREO"
git config --global init.defaultBranch main
```

**Sobre el correo:** cada commit lleva tu email y en un repositorio público lo ve cualquiera. Para no exponer tu Proton:
1. En GitHub: Settings → Emails → marca **"Keep my email addresses private"**.
2. Ahí te aparece un correo tipo `12345678+usuario@users.noreply.github.com`. Usa ese en `user.email`.

Comprueba:
```powershell
git --version
git config --global --list
```

---

## Paso 4 · uv (Python y paquetes)

**Qué es y por qué no Anaconda:** uv es un único programa que (1) descarga e instala versiones de Python en su propia carpeta, sin tocar el sistema, (2) crea un entorno aislado por proyecto (la carpeta `.venv`) y (3) instala paquetes muy rápido. No hay entorno "base" global que se rompa, ni conflictos de PATH entre varios Python. Cada proyecto lleva su lista exacta de paquetes en `pyproject.toml` y `uv.lock`, así que cualquiera (o GitHub Actions) puede reproducirlo con un comando.

```powershell
winget install --id=astral-sh.uv -e
```
Alternativa (instalador oficial):
```powershell
powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
```
Documentación: https://docs.astral.sh/uv/

**Cierra y abre la terminal**, y comprueba:
```powershell
uv --version
```

Instala Python 3.12 gestionado por uv:
```powershell
uv python install 3.12
```

---

## Paso 5 · Postman (para la fase 1)

```powershell
winget install --id Postman.Postman -e
```
Alternativa: https://www.postman.com/downloads/

No hace falta crear cuenta para hacer peticiones sencillas.

---

## Paso 6 · Crear el proyecto

Crea una carpeta de trabajo **fuera de OneDrive** (OneDrive sincroniza la carpeta `.venv` y da problemas):

```powershell
mkdir C:\dev
cd C:\dev
uv init orbit-to-pixel --python 3.12
cd orbit-to-pixel
```

`uv init` crea:
- `pyproject.toml`: la ficha del proyecto (nombre, versión de Python, dependencias).
- `.python-version`: qué Python usa este proyecto.
- `README.md`, `.gitignore`, `main.py`: plantillas que vamos a sustituir.
- Una carpeta `.git`: el repositorio ya está inicializado.

**Ahora copia los ficheros que te paso** dentro de `C:\dev\orbit-to-pixel`, sustituyendo los que existan:
- `.gitignore`
- `README.md`
- `scripts\primer_vistazo.py`

Y borra `main.py`:
```powershell
Remove-Item main.py
```

---

## Paso 7 · Instalar los paquetes

```powershell
uv add requests skyfield duckdb pandas pystac-client
uv add --dev jupyter ipykernel
```

Qué hace cada uno:
- **requests**: hacer peticiones HTTP a las APIs.
- **skyfield**: astronomía y satélites; lleva SGP4 dentro y calcula pasadas.
- **duckdb**: la base de datos analítica, que es solo un fichero.
- **pandas**: tablas en memoria para explorar.
- **pystac-client**: cliente para catálogos STAC (Copernicus).
- **jupyter / ipykernel** (`--dev`): notebooks para explorar; no hacen falta en "producción".

Fíjate en lo que ha pasado: se ha creado `.venv` (el entorno aislado), `pyproject.toml` lista las dependencias y `uv.lock` fija las versiones exactas. **`uv.lock` sí se sube a Git**; `.venv` no.

(dbt y Streamlit los añadimos en sus fases.)

---

## Paso 8 · Primera ejecución

```powershell
uv run python scripts/primer_vistazo.py
```

`uv run` ejecuta el comando **dentro del entorno del proyecto** sin tener que "activarlo". Deberías ver los Sentinel-2 que devuelve CelesTrak y, para cada uno, sus pasadas sobre La Línea en los próximos 7 días con elevación mayor de 75° (es decir, pasadas en las que tu zona cae dentro de su franja de imagen de 290 km).

Abre el script y léelo: está comentado paso a paso.

---

## Paso 9 · Abrir en VS Code

```powershell
code .
```

Abajo a la derecha, o con `Ctrl+Shift+P` → "Python: Select Interpreter", elige el Python de `.venv`. Así VS Code entiende los paquetes del proyecto.

---

## Paso 10 · Subirlo a GitHub

1. En github.com → **New repository** → nombre `orbit-to-pixel` → **Public** → **sin** README, sin .gitignore, sin licencia (ya los tienes en local) → Create.
2. En la terminal:

```powershell
git add .
git commit -m "Phase 0: environment and first look at Sentinel-2 passes"
git remote add origin https://github.com/TU_USUARIO/orbit-to-pixel.git
git push -u origin main
```

La primera vez se abrirá el navegador para iniciar sesión en GitHub (lo gestiona Git Credential Manager, que viene con Git para Windows). Inicia sesión con tu cuenta nueva.

Refresca la página del repositorio: ya está tu proyecto público.

---

## Si te estampas

| Síntoma | Causa probable | Solución |
|---|---|---|
| "no se reconoce como nombre de un cmdlet" | La terminal no ve el programa recién instalado | Cierra y abre la terminal; si sigue, reinicia sesión de Windows |
| Error de "ejecución de scripts deshabilitada" | Política de PowerShell | Usa el comando de uv con `-ExecutionPolicy ByPass`; no actives `.venv` a mano, usa `uv run` |
| `git push` rechazado o pide contraseña | Autenticación | Elige "Sign in with your browser"; GitHub ya no acepta contraseñas en la terminal |
| El script da error 403 o 429 | CelesTrak limita peticiones repetidas | Espera unos minutos; no lo ejecutes en bucle |
| VS Code subraya los imports en rojo | Intérprete equivocado | Selecciona el Python de `.venv` (paso 9) |
| Va muy lento al instalar | Antivirus escaneando | Normal la primera vez |

Cuando lo tengas, cuéntame qué ha salido en el paso 8 y pasamos a la **Fase 1: descubrimiento** (Postman con CelesTrak y con la API OData de Copernicus, y un notebook para mirar los datos).
