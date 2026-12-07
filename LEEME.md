# Petri

Mascota digital para Android: adoptas un microorganismo real e inofensivo y lo cuidas en su caja de Petri.
Crece según su biología real (modelo cardinal + Monod) y, si lo descuidas, no muere: forma su estructura de latencia.
Basado en `Petri_GDD_Godot_v1.2.json` / `.pdf`.

## Cómo obtener el APK (sin instalar nada en tu PC)

Cada `push` a `main` ejecuta **GitHub Actions** (`.github/workflows/android.yml`). En los servidores de GitHub:

1. descarga Godot 4.7.2 y sus plantillas de Android,
2. corre la prueba de simulación (`tests/test_sim.gd`, debe reproducir la referencia del GDD con ±0,3 días),
3. exporta `Petri.apk` firmado y
4. lo publica en **Releases** (y como artefacto de la ejecución).

En el celular: abre la página *Releases* del repositorio, descarga `Petri.apk`, ábrelo y permite
«instalar apps de origen desconocido» cuando Android lo pida.

### Llave de firma (para actualizar sin desinstalar)

Si el repositorio no tiene llave, cada compilación usa una llave temporal distinta y Android no deja
instalar una versión nueva encima de la anterior: hay que desinstalar primero (se pierde la partida).
Para evitarlo, agrega en *Settings → Secrets and variables → Actions* dos secretos:

- `ANDROID_KEYSTORE_BASE64`: el archivo `.keystore` en base64 (alias `petri`).
- `ANDROID_KEYSTORE_PASSWORD`: su contraseña.

## Qué incluye esta versión (MVP)

- 4 especies del lanzamiento suave: *B. subtilis*, *S. cerevisiae*, *C. reinhardtii* (iniciales) y *A. fischeri* (proyecto «Luz en la oscuridad»).
- Simulación determinista cada 10 min de juego, también mientras la app está cerrada (máx. 14 días, con protección de reloj).
- 4 medidores (Nutrientes, Ambiente, Limpieza, Vínculo), 5 etapas, latencia real por especie, refrigerador.
- Placa animada, microscopio 4×–100× con quimiotaxis/fototaxis solo en especies móviles, ajuste del medio con curvas reales.
- Resiembra (minijuego de 20 s), eventos (moho, intrusas, fago, apagón, ola de calor, desecación, esporulación, quórum), mutaciones.
- Bitácora: curva de crecimiento, proyectos, banco de cepas (criopreservación) y Atlas con 16 láminas.
- Laboratorio: 9 equipos con costo 120 × 1,6^(n−1) y velocidades de prueba (×60, ×600).

Pendiente según el GDD: compras (godot-iap), notificaciones, widget, plásmidos/genes, especies 1.0, inglés y portugués, arte final.

## Estructura

| Ruta | Contenido |
| --- | --- |
| `data/*.json` | Tablas generadas desde el GDD con `python tools/gen_data.py` (no editarlas a mano) + `atlas.json` |
| `scripts/sim/` | `SimCore`, `PlateState`, `Cardinal` (sin nodos, se prueban en modo headless) |
| `scripts/autoload/` | `Events`, `DataDB`, `GameState`, `SaveManager` |
| `scripts/ui/` | Pantallas y vistas dibujadas por código |
| `tests/test_sim.gd` | `godot --headless --path . -s res://tests/test_sim.gd` |

Valores calibrados (marcados `ajuste_` en `balance.json`): factor de oxígeno sin agitar y umbral de resiembra del bot de prueba;
con ellos la simulación queda dentro de ±0,3 días de la referencia del GDD en 3, 2 y 1 visitas al día.

Capturas de prueba sin tocar el guardado real:
`godot --path . -- --demo --screen=microscopio --shot=C:/ruta/captura.png`
