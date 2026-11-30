# CONTEXTO_HABILIDAD_RUSH.md

Documento técnico vivo de arquitectura y estado del proyecto **Rush** (Godot Engine 4.x · `gl_compatibility` · GDScript 2.0 con tipado estático estricto).

---

## 1. Estado de avance por fases

| Fase | Alcance | Estado |
|---|---|---|
| **Fase 1** | Núcleo arquitectónico (`project.godot`, buses de audio, 4 `Resource` tipados, 6 Autoloads), estilo visual 2D de alto contraste, `MainMenu` + Opciones integradas, `LevelSelect` y suite headless `AutomatedTestRunner` | **Completada** |
| **Fase 2** | Controlador del corredor 2D (`PlayerController`, `Player.tscn`), FSM cerrada de 11 estados (`StateMachine` + `states/*.gd`), modelo articulado `RunnerVisual2D`, bufanda física `ScarfPhysics2D`, cámara dinámica `RushCamera2D`, fantasma `GhostRunner` y suite de verificación | **Completada** |
| **Fase 3** | Corrección de colisión por instancia en `VaultState`, obstáculos reutilizables (`ResettableObstacle`, `VaultObstacle`, `CollapsibleScaffold`, `CheckpointAntenna`, `FinishBeacon`), UI de partida (`HUD`, `PauseMenu`, `LevelResultsScreen`), `LevelBase` y circuito completo jugable `Level01DawnRooftops` (4 capas `Parallax2D` y 4 tramos calibrados) | **Completada** |
| **Fase 4+** | Circuitos `Level02NeonDistrict.tscn` (158 BPM) y `Level03SkySpire.tscn` (172 BPM), obstáculos avanzados (barras, tirolinas, cristales rompibles, zonas de viento) y pistas `AudioStreamSynchronized` | **Pendiente** |

---

## 2. Configuración base del proyecto (`res://project.godot`)

- **Renderizador:** `gl_compatibility` en escritorio y `.mobile`.
- **Viewport determinista:** `1280x720`, `window/stretch/mode="canvas_items"`, `window/stretch/aspect="keep"`.
- **Física 2D:** `60 Hz` (`physics/common/physics_ticks_per_second=60`), `physics/common/physics_interpolation=true`.
- **Escena principal:** `res://scenes/main/MainMenu.tscn`.
- **Layout de audio:** `res://default_bus_layout.tres` (4 buses: `Master`, `Music`, `SFX`, `Ambient`; `Music` contiene `AudioEffectLowPassFilter` en índice `0` con `cutoff_hz = 20500.0` y bypass activo).

### Capas físicas 2D oficiales
| Capa | Nombre en `project.godot` | Bitmask (`SignalBus`) |
|---|---|---|
| 1 | `terreno_solido` | `LAYER_TERRENO = 1` |
| 2 | `paredes_escalables` | `LAYER_PAREDES = 2` |
| 3 | `vault_y_andamios` | `LAYER_VAULT_ANDAMIOS = 4` |
| 4 | `peligros_letales` | `LAYER_PELIGROS = 8` |
| 5 | `interactivos_area` | `LAYER_INTERACTIVOS = 16` |
| 6 | `jugador` | `LAYER_JUGADOR = 32` |

### Acciones oficiales de `InputMap` (8)
- `move_left` (`A`, `Left`), `move_right` (`D`, `Right`), `jump` (`Space`, Joy 0), `slide_roll` (`S`, `Shift`, Joy 1), `air_dash` (`K`, Mouse Right, Joy 2), `trick` (`J`, Joy 3), `quick_restart` (`R`, Joy 4), `pause` (`Escape` **protegida**, Joy 6).

---

## 3. Autoloads registrados (orden estricto)

1. **`SignalBus`** (`res://autoloads/SignalBus.gd`): capas `LAYER_*`, grupos (`player`, `resettable_objects`, `checkpoints`, `vaultables`, `breakable_glass`, `hazards`, `wind_zones`) y 12 señales globales.
2. **`LevelDatabase`** (`res://autoloads/LevelDatabase.gd`): catálogo `level_01` (128 BPM, `95/75/58/48 s`), `level_02` (158 BPM), `level_03` (172 BPM).
3. **`SaveManager`** (`res://autoloads/SaveManager.gd`): persistencia JSON portátil con fallback `user://rush_data.json`, 4 llaves raíz y protección de `KEY_ESCAPE`.
4. **`AudioManager`** (`res://autoloads/AudioManager.gd`): `AudioStreamSynchronized` (3 capas), `update_momentum_mix()`, `trigger_impact_muffle()` (`850 Hz / 0.40 s`).
5. **`GameManager`** (`res://autoloads/GameManager.gd`): cronómetro continuo ininterrumpible al morir y `trigger_quick_restart()` sobre `resettable_objects` sin `reload_current_scene()`.
6. **`GhostManager`** (`res://autoloads/GhostManager.gd`): grabación a `30 Hz`, persistencia `ghost_<level_id>.json` e interpolación lineal `sample_ghost_at()`.

---

## 4. Controlador 2D y FSM cerrada (`res://scenes/player/`)

- **`PlayerController`** (`Player.tscn` + `PlayerController.gd`): `CharacterBody2D` (`collision_layer = 32`, `collision_mask = 7`), grupos `player` y `resettable_objects`, hitbox de pie `28x56` / agachada `28x28`, detectores anti-tunneling (`CeilingCheck`, `VaultCheck`, `WallCheckLeft`, `WallCheckRight`), excepciones de colisión por instancia para bóvedas (`add_vault_collision_exception()`, `clear_vault_collision_exceptions()`, `get_vault_colliders()`), contratos de interacción (`enter_bar_swing`, `enter_zipline`, `apply_external_bounce`, `set_wind_force`, `set_checkpoint`), `die()` (`0.25 s`) y `reset()`.
- **`StateMachine`** (`StateMachine.gd`) + 11 estados (`Run`, `Jump`, `Fall`, `Vault`, `Slide`, `Roll`, `WallRun`, `BarSwing`, `AirDash`, `Trick`, `Zipline`). En `VaultState`, solo se exceptúa el colisionador específico de `VaultObstacle` manteniendo íntegra la colisión de capa 3 sobre `CollapsibleScaffold`.
- **`RunnerVisual2D`**, **`ScarfPhysics2D`** (12 segmentos), **`RushCamera2D`** (`zoom 1.00 -> 0.90`, lookahead `35 % -> 22 %` compensado por zoom, shake filtrado por accesibilidad) y **`GhostRunner`**.

---

## 5. Obstáculos, UI de partida y Nivel 1 — Fase 3

### Obstáculos e interactivos (`res://scenes/obstacles/`)
- **`ResettableObstacle`** (`ResettableObstacle.gd`): registra en `SignalBus.GRUPO_RESETTABLE` y expone `reset()`.
- **`VaultObstacle`** (`VaultObstacle.gd/.tscn`): `StaticBody2D` capa `4`, grupo `vaultables`, grosor mínimo `>= 24 px`, variantes `"hvac"`, `"chimney"` y `"water_tank"`, borde blanco/cian `#F5FCFF`/`#00E5FF`.
- **`CollapsibleScaffold`** (`CollapsibleScaffold.gd/.tscn`): hereda `ResettableObstacle`, `StaticBody2D` capa `4` + `StepDetector` (`Area2D` capa `16` / máscara `32`), `collapse_delay_sec = 0.80` (reusable a `0.55 s`), aviso rojo/naranja pulsante cuando faltan `<= 0.50 s`, colapso físico a `0.80 s` y respawn automático tras `3.0 s` o inmediato en `reset()`.
- **`CheckpointAntenna`** (`CheckpointAntenna.gd/.tscn`): hereda `ResettableObstacle`, grupo `checkpoints`, área `48x220`, baliza `#FF3D3D -> #00E5FF`, activa `player.set_checkpoint()` una vez por intento hasta `reset()`.
- **`FinishBeacon`** (`FinishBeacon.gd/.tscn`): hereda `ResettableObstacle`, área `64x300`, haz vertical cian/blanco, señal `finish_reached(player)`.

### UI de partida (`res://scenes/main/`)
- **`RushHUD`** (`HUD.gd/.tscn`, grupo `ui_hud_speedrun`): cronómetro `MM:SS.mmm` + delta en tiempo real (`+/-MM:SS.mmm` vs PB u Oro), barra de momentum con marcas `60 %`/`85 %`, indicador `AIR DASH`, combo `x1..x5`, último truco y barra de progreso (`25/50/75 %`).
- **`PauseMenu`** (`PauseMenu.gd/.tscn`, `PROCESS_MODE_ALWAYS`, grupo `ui_pause_menu`): toggle con `pause` (`KEY_ESCAPE`) si resultados no está visible; Reanudar, Reinicio rápido (`R`), Opciones compactas (screen shake + 4 sliders), Selector de nivel y Menú principal.
- **`LevelResultsScreen`** (`LevelResultsScreen.gd/.tscn`, `PROCESS_MODE_ALWAYS`, grupo `ui_level_results`): escucha `SignalBus.level_completed`, pausa la simulación, muestra tiempo, medalla, rango de estilo (`S/A/B/C`), muertes, combo máximo y aviso de marca/fantasma; Repetir nivel (`R`) sin `reload_current_scene()`.

### Circuitos (`res://scenes/levels/`)
- **`LevelBase`** (`LevelBase.gd/.tscn`): instancia `Player`, `GhostRunner`, `HUD`, `PauseMenu`, `LevelResultsScreen` y `VoidHazardArea` (capa `8`, máscara `32`, grupo `hazards`), emite `SignalBus.level_progress_changed`, gestiona `quick_restart` (`R`), evalúa rango de estilo (`compute_style_grade`) y completa la carrera vía `GameManager.complete_level()` + persistencia de fantasma.
- **`Level01DawnRooftops`** (`Level01DawnRooftops.gd/.tscn`): 4 capas `Parallax2D` (`0.06/0.03`, `0.18/0.08`, `0.42/0.18`, `1.0/1.0`), `34 140 px` calibrados (`x = 180` a `34 320`), 4 tramos completos (Tramo 1 con 3 HVAC, conducto `38 px` ámbar y balcón de recuperación; Tramo 2 con 2 pendientes `~19°` y ruta dual cartel `Trick` / cornisa `Roll` de `380 px`; Tramo 3 con columnas de vapor `CPUParticles2D` no letales y 6 `CollapsibleScaffold` de `0.80 s`; Tramo 4 con 4 tinacos consecutivos, pasarela larga `38 px` y salto final de `576 px` / 9 m al tren elevado con `FinishBeacon`), más bandadas de palomas reseteables.

---

## 6. Verificación headless

- **Windows:**
  ```powershell
  & "C:\Users\FULLC\Downloads\Godot_v4.7.2-stable_win64_console.exe" --headless --path . "res://tests/AutomatedTestRunner.tscn" -- --quit-after-tests
  ```
- **Linux (Flatpak):**
  ```bash
  flatpak run org.godotengine.Godot --headless --path . res://tests/AutomatedTestRunner.tscn -- --quit-after-tests
  ```
