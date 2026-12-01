# CONTEXTO_HABILIDAD_RUSH.md

Documento técnico vivo de arquitectura y estado del proyecto **Rush** (Godot Engine 4.x · `gl_compatibility` · GDScript 2.0 con tipado estático estricto).

---

## 1. Estado de avance por fases

| Fase | Alcance | Estado |
|---|---|---|
| **Fase 1** | Núcleo arquitectónico (`project.godot`, buses de audio, 4 `Resource` tipados, 6 Autoloads), estilo visual 2D de alto contraste, `MainMenu` + Opciones integradas, `LevelSelect` y suite headless `AutomatedTestRunner` | **Completada** |
| **Fase 2** | Controlador del corredor 2D (`PlayerController`, `Player.tscn`), FSM cerrada (`StateMachine` + `states/*.gd`), modelo articulado `RunnerVisual2D`, bufanda física `ScarfPhysics2D`, cámara dinámica `RushCamera2D`, fantasma `GhostRunner` y suite de verificación | **Completada** |
| **Fase 3** | Corrección de colisión por instancia en `VaultState`, obstáculos reutilizables (`ResettableObstacle`, `VaultObstacle`, `CollapsibleScaffold`, `CheckpointAntenna`, `FinishBeacon`), UI de partida (`HUD`, `PauseMenu`, `LevelResultsScreen`), `LevelBase` y circuito jugable `Level01DawnRooftops` | **Completada** |
| **Fase 4** | Rig 2D bi-articulado con interpolación `lerp_angle`, *squash-and-stretch*, polvo y pool de 6 *afterimages* (`RunnerVisual2D`), 3 trucos aéreos direccionales (`TrickState`), slow-mo seguro de `50 ms` (`GameManager`), detalle 2D en obstáculos de Nivel 1, 4 obstáculos de Nivel 2 (`BreakableGlass`, `SwingBar`, `ElectrifiedNeon`, `BouncyAwning`) y circuito jugable `Level02NeonDistrict` (158 BPM, `44 000 px`) | **Completada** |
| **Fase 5** | Agarre de cornisas (`LedgeGrabState` + FSM de 12 estados + 3 rayos), corrección física de inercia en `SlideState`, 4 estilos diferenciados de `Vault` (`speed_vault`, `kong_vault`, `lazy_vault`, `dash_vault`) por tamaño (`small`/`medium`/`large`), guía interactiva `ControlsOverlay` (`F1`, Menú y Pausa), nuevos obstáculos (`Zipline`, `UpdraftFan`, `SteamVent`) y rediseño arquitectónico aterrizado con verticalidad y rutas múltiples en Niveles 1 y 2 | **Completada** |
| **Fase 6** | Wall-jump universal en todas las paredes (`WallCheck*` en máscara `3`), protección de momentum ante micro-colisiones (`0.12 s` ventana de gracia + `apply_corner_correction` 5 px), controles accesibles de trucos (`[W / ↑] + trick` para `back_flip`), corrección cinemática anti-moonwalk en `RunnerVisual2D`, animación colgado en `Zipline`, 4 rangos de altura en `VaultObstacle` (`tiny`/`small`/`medium`/`large` con `hurdle_vault`), obstáculos `WindZone` y `CraneBeam`, y circuito completo `Level03SkySpire` (172 BPM, `51 500 px`) cerrando la campaña de 3 niveles | **Completada** |
| **Fase 7** | Síntesis determinista de 43 assets `.wav` (`tools/generate_rush_audio.py`), música adaptativa de 3 capas sincronizadas (`LOOP_FORWARD`) por nivel (`128 / 158 / 172 BPM`) + `menu_loop` (`110 BPM`), camas ambientales + `WindLoopPlayer` modulado por velocidad, pool de 16 reproductores `SFX` en `AudioManager` integrado con `SignalBus`, jugador, obstáculos y `MainMenu`, y exportación portable Windows/Linux (`export_presets.cfg` con `embed_pck=true`, `scripts/build_portable.sh` y `scripts/build_portable.ps1`) | **Completada** |
| **Fase 8** | Reasignación ergonómica de controles (`Shift` en `air_dash`, `Ctrl` en `slide_roll`) con migración automática `controls_schema_version = 2` en `SaveManager`, truco aéreo contextual con `Espacio` protegido por `GroundProximityRay` (`96 px`), anclaje físico de manos en tirolesa (`ZIPLINE_HAND_OFFSET_Y = 74 px`) + sincronización exacta de polea y pose colgado en `RunnerVisual2D`, preservación garantizada de momentum y velocidad en bajadas/vértices (`GROUND_FLOOR_SNAP_LENGTH = 24 px`, retención `0.45 s`), rediseño artístico completo de `MainMenu` con `RunnerVisual2D` + `ScarfPhysics2D` reales, catálogo de 22 geometrías exclusivas en `VaultObstacle` (`LEVEL_01_VARIANTS`, `LEVEL_02_VARIANTS`, `LEVEL_03_VARIANTS`) con cero repetición entre niveles y acabados arquitectónicos enriquecidos | **Completada** |
| **Fase 9** | Preservación integral de velocidad horizontal y momentum en aterrizajes (`preserve_landing_horizontal_speed()`), ergonomía de `Roll` mantenido (`Ctrl/S`) en caídas `> 320 px` y alerta breve de impacto fuerte en `HUD`, calibración física de `UpdraftFan` (supresión temporal de gravedad, frenado rápido de caída `2.2x`, recarga de `air_dash` y auditoría de Nivel 3 `>= 150 px` / `>= 4400 px/s²`), repertorio ampliado de **6 trucos aéreos** sin sombreado por `D` (`front_flip`, `back_flip`, `cork_twist`, `superman_grab`, `side_webster`, `aerial_star`) con 6 animaciones bi-articuladas en `RunnerVisual2D`, protagonista en pose quieta `IdleMenu` en `MainMenu`, `ControlsOverlay` actualizado con los 6 trucos y **3 rutas finales elegibles** (`Ruta alta`, `Ruta media`, `Ruta baja`) con `FinishBeacon` multi-nivel y reporte en `LevelResultsScreen` | **Completada (Producción)** |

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

### Acciones oficiales de `InputMap` (8) y atajos
- `move_left` (`A`, `Left`), `move_right` (`D`, `Right`), `jump` (`Space`, Joy 0 — también dispara truco aéreo contextual en aire libre), `slide_roll` (`Ctrl`, `S`, Joy 1), `air_dash` (`Shift`, `K`, Mouse Right, Joy 2), `trick` (`J`, Joy 3), `quick_restart` (`R`, Joy 4), `pause` (`Escape` **protegida**, Joy 6).
- Guía de controles (`ControlsOverlay`): atajo global `KEY_F1` en partida y menú principal, además de botones dedicados en `MainMenu` y `PauseMenu`.
- Migración de controles en `SaveManager` (`controls_schema_version = 2`): migra guardados heredados v1 (`KEY_SHIFT` en `slide_roll`) a `KEY_CTRL` + `KEY_SHIFT` en `air_dash` conservando las 4 llaves raíz oficiales, mejores marcas y `KEY_ESCAPE`.

---

## 3. Autoloads registrados (orden estricto)

1. **`SignalBus`** (`res://autoloads/SignalBus.gd`): capas `LAYER_*`, grupos (`player`, `resettable_objects`, `checkpoints`, `vaultables`, `breakable_glass`, `hazards`, `wind_zones`) y 12 señales globales.
2. **`LevelDatabase`** (`res://autoloads/LevelDatabase.gd`): catálogo `level_01` (128 BPM, `95/75/58/48 s`), `level_02` (158 BPM, `115/90/72/59 s`), `level_03` (172 BPM, `135/105/85/70 s`).
3. **`SaveManager`** (`res://autoloads/SaveManager.gd`): persistencia JSON portátil con fallback `user://rush_data.json`, 4 llaves raíz y protección de `KEY_ESCAPE`.
4. **`AudioManager`** (`res://autoloads/AudioManager.gd`): `AudioStreamSynchronized` (3 capas en `LOOP_FORWARD` por nivel), `MenuMusicPlayer`, `AmbientBedPlayer`, `WindLoopPlayer` (`update_wind_speed()` de `-48 dB` / `0.85x` a `-10 dB` / `1.35x`), pool de `16` `AudioStreamPlayer` en bus `SFX` (`play_sfx()`), `play_level_music()`, `play_menu_music()`, `stop_ambient()`, `stop_level_audio()`, `stop_all_audio(release_caches)` + desconexión y limpieza completa en `_exit_tree()` (cero fugas `ObjectDB`/recursos al salir), `update_momentum_mix()`, `trigger_impact_muffle()` (`850 Hz / 0.40 s`) y respuestas reactivas a `SignalBus`.
5. **`GameManager`** (`res://autoloads/GameManager.gd`, `PROCESS_MODE_ALWAYS`): cronómetro continuo ininterrumpible al morir, `trigger_quick_restart()` sobre `resettable_objects` sin `reload_current_scene()`, y gestor seguro de slow-mo en tiempo real (`trigger_glass_slowmo(0.05, 0.35)`, `restore_time_scale()`).
6. **`GhostManager`** (`res://autoloads/GhostManager.gd`): grabación a `30 Hz`, persistencia `ghost_<level_id>.json` e interpolación lineal `sample_ghost_at()`.

---

## 4. Controlador 2D, FSM cerrada de 12 estados y animaciones (`res://scenes/player/`)

- **`PlayerController`** (`Player.tscn` + `PlayerController.gd`):
  - `CharacterBody2D` (`collision_layer = 32`, `collision_mask = 7`), grupos `player` y `resettable_objects`, hitbox de pie `28x56` / agachada `28x28`.
  - Detectores anti-tunneling: `CeilingCheck` (máscara `7`), `VaultCheck` (máscara `4`), `WallCheckLeft`/`WallCheckRight` (máscara `3`, **wall-jump universal** en terreno sólido + paredes escalables) y 3 `RayCast2D` de cornisa en máscara `3` (`LedgeWallRay`, `LedgeClearanceRay`, `LedgeSurfaceRay`) con `detect_grabbable_ledge() -> Dictionary` y `ledge_grab_cooldown` (`0.25 s`).
  - Protección de momentum ante micro-colisiones: `pre_move_speed_x`, ventana de gracia `WALL_IMPACT_GRACE_SEC = 0.12` (`begin_wall_impact_grace`, `restore_pre_impact_speed_if_in_grace`, `clear_wall_impact_grace`) y corrección de micro-escalones `<= 5 px` en `apply_corner_correction()`.
  - Viento lateral (`WindZone`): `set_wind_zone_effect()`, `clear_wind_zone_effect()`, `get_air_speed_multiplier()` (`-20 %` en contra / `+28 %` a favor) y modificador aéreo accesible `is_up_modifier_pressed_safe()` (`KEY_W` / `KEY_UP`).
  - Estado visual expuesto: `active_trick_name` (`get_active_trick_name()`), `active_vault_style` (`get_active_vault_style()`), `is_mantling_ledge`, `ledge_mantle_progress`.
  - Contratos de interacción: `enter_bar_swing`, `enter_zipline`, `apply_external_bounce`, `apply_glass_rebound`, `apply_updraft`, `apply_steam_vent_push`, `set_wind_force`, `set_checkpoint`, `die()` (`0.25 s`), `reset()`.
- **`StateMachine`** (`StateMachine.gd`) — **12 estados cerrados**: `Run`, `Jump`, `Fall`, `Vault`, `Slide`, `Roll`, `WallRun`, `BarSwing`, `AirDash`, `Trick`, `Zipline`, **`LedgeGrab`**.
  - **`LedgeGrabState`** (`states/LedgeGrabState.gd`): accesible desde `Fall` y desde `Jump` solo en fase descendente (`velocity.y >= 0.0`); bloqueado si se mantiene `slide_roll`; conserva `max(momentum * 0.65, 25.0)`, recarga `air_dash_charges = 1`; *fast-mantle* (`0.16 s`) a `Run` o *ledge-vault* a `Jump` (`>= speed_base * 1.05`), *kick-off* en dirección opuesta, suelta automática tras `0.90 s` y cooldown estricto de `0.25 s`.
  - **`SlideState`** (`states/SlideState.gd`): burst inicial `+8 %` (hasta `speed_rush`) al entrar `>= 85 % speed_base`, retiene `>= 96 %` de velocidad en plano durante `0.65 s`, garantiza suelo mínimo `max(entry_speed * 0.92, speed_base)` sin drenaje de momentum bajo techos bajos y acelera agresivamente hacia `864 px/s` + `+10 %` en pendientes descendentes.
  - **`VaultState`** (`states/VaultState.gd`): lee 4 rangos de altura del `VaultObstacle` (`tiny`: `hurdle_vault` `0.18 s`, `small`: `speed_vault` `0.20 s`, `medium`: `kong_vault`/`lazy_vault` `0.24 s`, `large`: `dash_vault` `0.28 s`), adapta arco vertical manteniendo excepciones por instancia, boosts (`+15 %`/`+20 %`) y guardas anti-bloqueo (`AirDash >= 50 %`, sin `Slide`/`Trick`).
  - **`TrickState`** (`states/TrickState.gd`): **6 trucos aéreos** sin sombreado por `D` manteniendo las 8 acciones oficiales (`front_flip`, `back_flip`, `cork_twist`, `superman_grab`, `side_webster`, `aerial_star`), auto-variación opcional con `Espacio` contextual, bloqueo `0.35 s`, `+20 %` momentum, recarga `air_dash` y combo hasta `x5`.
- **`RunnerVisual2D`** (`RunnerVisual2D.gd`): rig bi-articulado fluido con `lerp_angle`, cinemática de carrera corregida anti-moonwalk (`get_front_foot_local_position()`, `get_run_cycle_phase()`), pose quieta `STATE_IDLE_MENU` para `MainMenu`, pose de aterrizaje pesado, *squash-and-stretch*, polvo `GroundDustParticles`, pool de 6 *afterimages*, animación colgado en `Zipline`, **6 trucos aéreos diferenciados**, 5 estilos de bóveda (`hurdle_vault`..`dash_vault`) y `LedgeGrab` + *mantle*.

---

## 5. Obstáculos, UI interactiva y Niveles aterrizados

### Obstáculos e interactivos (`res://scenes/obstacles/`)
- **`ResettableObstacle`** (`ResettableObstacle.gd`): grupo `resettable_objects` + `reset()`.
- **`VaultObstacle`** (`VaultObstacle.gd/.tscn`): capa `4`, grupo `vaultables`, 4 rangos de altura (`tiny` `<= 30 px`, `small` `30..40 px`, `medium` `40..54 px`, `large` `> 54 px`), `get_size_tier()`, `get_vault_style(is_rush, momentum)`, borde `#F5FCFF`/`#00E5FF` y **22 geometrías divididas en 3 catálogos exclusivos sin repetición entre niveles**:
  - `LEVEL_01_VARIANTS` (8): `pipe_stack`, `roof_hatch`, `crate`, `skylight`, `solar_array`, `hvac`, `chimney`, `water_tank`.
  - `LEVEL_02_VARIANTS` (6): `cable_coil`, `holo_projector`, `neon_kiosk`, `server_rack`, `ac_billboard_unit`, `satellite_dish`.
  - `LEVEL_03_VARIANTS` (8): `rebar_bundle`, `construction_barrier`, `tool_chest`, `concrete_mixer`, `steel_barrier`, `generator_unit`, `tall_ac_unit`, `industrial_chiller`.
- **`CollapsibleScaffold`** (`CollapsibleScaffold.gd/.tscn`): `0.80 s` (`0.55 s` en Nivel 3), aviso `<= 0.50 s`, respawn `3.0 s`, crucetas metálicas y `CollapseDebrisParticles`.
- **`CheckpointAntenna`** / **`FinishBeacon`**: grupo `checkpoints` y baliza de meta `finish_reached`.
- **`BreakableGlass`** (`BreakableGlass.gd/.tscn`): grupo `breakable_glass`, capa `1` + detector `>= 56 px` capa `16`; fractura en Rush con slow-mo `50 ms` o rebote `-260 px/s` sin Rush.
- **`SwingBar`** (`SwingBar.gd/.tscn`): `GrabArea` capa `16`, cuadrante óptimo `bar_spin` `+18 %`, cooldown `0.25 s`.
- **`ElectrifiedNeon`** (`ElectrifiedNeon.gd/.tscn`): grupo `hazards`, ciclo `1.6 s` seguro / `0.4 s` aviso / `1.5 s` letal (`HazardArea` capa `8`).
- **`BouncyAwning`** (`BouncyAwning.gd/.tscn`): `BounceArea` capa `16`, rebote elástico + cooldown `0.12 s`.
- **`Zipline`** (`Zipline.gd/.tscn`): temas `"industrial"` y `"neon"`, cable cian/blanco, polea animada con chispas, `GrabArea` cápsula (`>= 40 px`, capa `16` / máscara `32`), induce Rush (`>= 85 %`) y respeta cooldown `0.25 s`.
- **`UpdraftFan`** (`UpdraftFan.gd/.tscn`): grupo `wind_zones`, `WindArea` capa `16` / máscara `32`, rotor giratorio, columna de viento ascendente controlada (`apply_updraft`).
- **`SteamVent`** (`SteamVent.gd/.tscn`): ciclo determinista `3.0 s` (`1.4 s` seguro, `0.4 s` aviso, `1.2 s` chorro activo en capa `16`), empuje direccional + penalización de momentum no letal y cooldown `0.35 s`.
- **`WindZone`** (`WindZone.gd/.tscn`): grupo `wind_zones` + `resettable_objects`, `WindArea` capa `16` / máscara `32`, reduce velocidad aérea `-20 %` con viento en contra o la incrementa `+28 %` con viento a favor actualizando `player.wind_force`, con partículas direccionales, cheurones animados y lonas de obra ondeantes.
- **`CraneBeam`** (`CraneBeam.gd/.tscn`): `ResettableObstacle` con `AnimatableBody2D` (`sync_to_physics = true`, capa `1`), modos deterministas `"pendulum"` y `"vertical"` a 60 Hz, cables de acero dinámicos desde el gancho superior, viga I en rojo óxido y `reset()` exacto.

### UI de menús y partida (`res://scenes/main/`)
- **`UIKit`**: añade `GRUPO_CONTROLES = &"ui_controls_overlay"` y `format_action_bindings_compact()`.
- **`ControlsOverlay`** (`ControlsOverlay.gd/.tscn`, `layer = 30`, `PROCESS_MODE_ALWAYS`, grupo `ui_controls_overlay`): 4 bloques en 2 columnas leyendo en vivo `InputMap.action_get_events()` vía `refresh_bindings()`, reflejando `[W / ↑] + [trick]` para `back_flip` y wall-jump universal, accesible desde `MainMenu`, `PauseMenu` y `F1` en `LevelBase` con indicador `[F1] Controles` en `RushHUD`.

### Circuitos aterrizados (`res://scenes/levels/`) — Campaña completa de 3 niveles
- **`LevelBase`** (`LevelBase.gd/.tscn`): provee `add_grounded_building()`, `add_sloped_roof_building()`, `add_supported_bridge()`, `add_anchored_structure()`, spawners de todos los obstáculos e instancia `ControlsOverlay` con atajo `KEY_F1`.
- **`Level01DawnRooftops`** (`Level01DawnRooftops.gd/.tscn`): `128 BPM`, `34 140 px`, cero plataformas flotantes, verticalidad en 3 rutas, `3 Zipline`, `2 UpdraftFan`, `3 SteamVent`, `1 SwingBar`, `6 CollapsibleScaffold (0.80 s)`, bóvedas `small`/`medium`/`large` y deslizamiento final acelerado sobre pendiente descendente bajo pasarela anclada.
- **`Level02NeonDistrict`** (`Level02NeonDistrict.gd/.tscn`): `158 BPM`, `44 000 px`, cero plataformas flotantes (rascacielos aterrizados con ventanas iluminadas, puentes con cerchas y viaducto con pilares), paredes acristaladas húmedas (`0.75 s`), `5 BreakableGlass`, `5 SwingBar`, `4 ElectrifiedNeon`, `4 BouncyAwning`, `3 Zipline` (`neon`), `2 UpdraftFan` y bóvedas `small`/`medium`/`large`.
- **`Level03SkySpire`** (`Level03SkySpire.gd/.tscn`): `172 BPM`, `135 / 105 / 85 / 70 s`, `51 500 px`, 4 capas `Parallax2D` sobre mar de nubes al atardecer dorado/carmín, cero plataformas flotantes (torres aterrizadas, hueco de ascensor vertical, pórticos de grúa aterrizados y helipuerto final), `4 WindZone` (viento en contra y a favor), `5 CraneBeam` (`pendulum` y `vertical`), `6 CollapsibleScaffold` rápidos (`0.55 s`), `3 Zipline`, `4 UpdraftFan`, `3 SwingBar`, `2 SteamVent`, `5 BreakableGlass`, `3 ElectrifiedNeon`, `1 BouncyAwning`, `3 CheckpointAntenna`, `1 FinishBeacon` y bóvedas de los 4 rangos de altura (`tiny`/`small`/`medium`/`large`).

---

## 6. Verificación headless y exportación portable

- **Regenerar assets de audio deterministas (`43` archivos `.wav` PCM 16-bit mono `44100 Hz`):**
  ```bash
  python3 tools/generate_rush_audio.py
  ```
- **Verificación headless (Windows):**
  ```powershell
  & "C:\Users\FULLC\Downloads\Godot_v4.7.2-stable_win64_console.exe" --headless --path . "res://tests/AutomatedTestRunner.tscn" -- --quit-after-tests
  ```
- **Verificación headless (Linux Flatpak):**
  ```bash
  flatpak run org.godotengine.Godot --headless --path . res://tests/AutomatedTestRunner.tscn -- --quit-after-tests
  ```
- **Compilación portable autocontenida (`export_presets.cfg`, `binary_format/embed_pck=true` -> `builds/windows/Rush.exe` y `builds/linux/Rush.x86_64`):**
  - Linux: `./scripts/build_portable.sh`
  - Windows: `.\scripts\build_portable.ps1`
