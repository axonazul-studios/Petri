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

### La 0.2 de prueba es una app aparte

En la rama `v0.2`, `export_presets.cfg` usa otro identificador (`com.axonazul.petri.prueba02`) y otro nombre
(«Petri 0.2 prueba»), para instalarla junto a la 0.1.4 sin tocar su partida. **Antes de publicar la 0.2 final** hay que
regresar a `com.axonazul.petri` y «Petri»: así actualiza la app de siempre y conserva la partida (se migra sola).

## Qué agrega la 0.2

- Laboratorio en 3 zonas (Archivo · Mesa · Equipo) con pedestal, incubadora de 6 ranuras y cajón a −80 °C.
- Varias placas a la vez, con ficha propia; las partidas de la 0.1.4 se convierten solas.
- Medio con barra de comodidad y peluches; las curvas reales siguen en «Ver datos científicos».
- Microscopio por niveles: 3 objetivos, 4 luces, tinciones de Gram y esporas, conteo de células y modo foto con galería.
- Atlas de 28 láminas y Guía de cuidados de 4 especies (textos pendientes de revisión).
- Avisos discretos, tutorial de 5 pasos y Ajustes con «Modo interactivo».

Pendiente de la 0.2: sonidos y música, editor de decoración, pósteres y colección, los otros estilos, notificaciones y
confirmar los valores provisionales de `tools/ajustes_0_2.json`.

## Qué incluía la 0.1 (MVP)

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
| `data/*.json` | Tablas generadas desde el GDD con `python tools/gen_data.py` (no editarlas a mano; los cambios de la 0.2 están en `tools/ajustes_0_2.json`) + `atlas.json` y `guide.json` |
| `scripts/sim/` | `SimCore`, `PlateState`, `Cardinal` (sin nodos, se prueban en modo headless) |
| `scripts/autoload/` | `Events`, `DataDB`, `GameState`, `SaveManager` |
| `scripts/ui/` | Pantallas y vistas dibujadas por código |
| `arte/`, `arte_fuente/` | Dibujos que usa el juego y sus SVG originales |
| `tests/test_sim.gd` | `godot --headless --path . -s res://tests/test_sim.gd` |
| `tests/test_estado.tscn` | Placas, guardado, pantallas y toques: `godot --headless --path . res://tests/test_estado.tscn` |

Valores calibrados (marcados `ajuste_` en `balance.json`): factor de oxígeno sin agitar y umbral de resiembra del bot de prueba;
con ellos la simulación queda dentro de ±0,3 días de la referencia del GDD en 3, 2 y 1 visitas al día.

Capturas de prueba sin tocar el guardado real:
`godot --path . -- --demo --screen=microscopio --shot=C:/ruta/captura.png`
