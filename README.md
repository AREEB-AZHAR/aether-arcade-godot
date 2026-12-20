# Aether Arcade — Godot 4.8 Edition (`v1.6.3`)

A **1:1 visual, mechanical, and UI recreation** of **Aether Arcade** built in **Godot 4.8 (`GL Compatibility`)**, expanded to **six** distinct playable pixel-art fantasy realms (including custom pixel-art realms **Sky-Forge: Aether Dreadnought**, **Abyssal Vault: Leviathan's Wake**, and **Cinder-Rail: Magma Foundry** with 3-layer seamless parallax backgrounds), the continuous **6-Realm Shattered Realms Gauntlet** mode with in-world Boss Rift Portals, editable `.tscn` Hub & HUD scene trees with `%UniqueName` bindings, custom Android launcher & adaptive app icons, and signed APK export support.

---

## Screenshots

| Home Screen | Realm Selection |
| :---: | :---: |
| ![Home Screen](docs/screenshots/home-screen.png) | ![Realm Selection](docs/screenshots/menu-screen.png) |

| Settings & Keybinds | Two-Phase Victory |
| :---: | :---: |
| ![Settings Modal](docs/screenshots/settings-modal.png) | ![Victory Overlay](docs/screenshots/victory-overlay.png) |

| Runeslinger: Shattered Isles | Aether-Clock Citadel | Chrono-Siege: The Last Bastion |
| :---: | :---: | :---: |
| ![Runeslinger](docs/screenshots/game-runeslinger.png) | ![Aether-Clock Citadel](docs/screenshots/game-aether-clock.png) | ![Chrono-Siege](docs/screenshots/game-chrono-siege.png) |

---

## What's Inside

### Hub & Shell (All Editable `.tscn` Scenes)
- **Animated Startup Loading Screen (`ui/splash_screen.gd`)**: Boots cleanly on a `#070914` frame (`application/boot_splash/show_image = false` — no static icon flash) directly into an animated cosmic observatory loading screen with rotating clockwork gears, concentric arcane rings, rising starlight embers, Cinzel title fade-in, shimmering loading bar with percentage readout, and tap/click/key skip.
- **Home Screen (`ui/home_screen.tscn`)**: Minimalist cosmic clockwork hub with animated rotating brass gears (`HubBackground` sleeps completely when hidden during gameplay), brand emblem, live Game ID pill, Play / Leaderboard / Settings actions, and first-launch **Choose Your Game ID** modal.
- **Realm Selection (`ui/menu_screen.tscn`)**: Compact horizontal cards with live animated `CardArtwork` previews, genre filter chips, and persistent play/win badges.
- **Realm Leaderboards (`ui/leaderboard_screen.tscn` + `autoloads/leaderboard_service.gd`)**: Live Cloud Firestore REST sync (`leaderboards/{gameId}/entries/{uid}`) with persistent anonymous Firebase Auth (`user://auth.json`) and automatic ID token refresh, plus offline fallback standings cached in `user://leaderboard_cache.json` (8 seeded Rival Guardians per realm). Reads credentials from gitignored `res://firebase_config.cfg` (bundled into local Android APK exports via `include_filter`). Responsive width/height on mobile.
- **Settings & Controls (`ui/settings_modal.tscn` + `ui/touch_layout_editor.gd`)**: Game ID editor, granular **Graphics & Motion** controls (**Graphics Quality** preset, **Background Parallax Motion** `Full`/`Reduced`/`Static`, **Particle & Combat Effects** `Full`/`Reduced`/`Minimal`, **Ambient & UI Animations** `Full`/`Reduced`/`Off`, **Target Frame Rate** `Auto`/`30 FPS`/`60 FPS`, and **Screen Shake & Hit Flash** toggle), **UI Scale** (`Auto` 1.30× on mobile / `100%` / `120%` / `135%`), **On-Screen Touch Controls** (`Auto` / `Always On` / `Off`), **Touch Controls Opacity** (`50%` / `75%` / `86%` / `100%`), mobile Joystick/D-Pad preference, gameplay toggles, interactive **Customize Touch Layout** drag-and-resize editor per realm (`70%`–`140%` scale + Reset), and desktop-only rebindable Keyboard Keybinds (automatically hidden on Android/iOS).
- **In-Game Shell (`ui/game_shell.tscn`)**: Minimalist single top-right `⏸ Pause` button shown **only** during active gameplay (hidden on Intro, Pause, Settings, Victory, and Game Over modals; Settings and Back to Menu live cleanly inside the Pause menu), live bottom-right FPS & frame-time badge, Pause modal (`Esc`), and Two-Phase Victory flow.
- **Touch Controls Overlay (`ui/touch_controls.gd`)**: Multi-touch gameplay-only virtual controls that read live custom positions & scales from `SettingsStore`, redraw only on input/state changes (zero idle CPU overhead), and ignore synthesized touch-to-mouse clicks inside realms so moving the joystick never triggers weapon fire. Switches live between floating **Joystick** and **4-Way D-Pad**, with Brawl-style 1-tap auto-aim + hold/drag manual aim override and per-realm action clusters (`CAST`/`DASH` for Runeslinger, `SHOOT`/`JUMP`/`DASH`/`SLASH`/`R` for Aether-Clock, `FIRE`/`YANK!`/`RECALL`/`ROLL`/`TRAP` for Chrono-Siege).
- **Mobile 60 FPS Performance Architecture**:
  - **Single-Call GPU Tile Batching (`SpriteAtlas.draw_tiled_rect`)**: Replaced per-tile GDScript loops (~2,800 draw calls/frame) with a single hardware-tiled GPU draw call.
  - **Wall-Clock Stage Timers**: Real-time `Time.get_ticks_msec()` elapsed/countdown clocks across all 3 realms so stage timers never slow down during frame hitches.
  - **Zero-Allocation HUD & World Draws**: Dirty-checked HUD `StyleBoxFlat` overrides, cached combo/world StyleBoxes, throttled minimap/radar redraws (`5 Hz` on mobile Performance tier), off-screen unalerted enemy sleep, and zero-cost hidden background/touch overlays.
- **Loading Screen (`ui/loading_screen.tscn`)**: 900ms Ken Burns zoom transition with stage text and progress bar.
- **In-Game Shell (`ui/game_shell.tscn`)**: Top-right Settings / Pause / Menu controls bar, live bottom-right FPS & frame-time badge, Pause modal (`Esc`), and Two-Phase Victory flow.
- **Victory Overlay (`ui/victory_overlay.tscn`)**: Phase 1 slow-motion `victory-conquered.png` banner → Phase 2 summary card with elapsed time, rank progression, standings slice, and Play Again / Full Leaderboard / Back to Menu actions.

### The Six Realms & 6-Realm Gauntlet Mode
1. **Runeslinger: Shattered Isles (`games/runeslinger/runeslinger.tscn`)** — *Action RPG*
   - 8 sky-islands, 13 light-bridges, ringed planet parallax, obelisks, 19 enemies including Boss phase shifts.
   - **36 spell combinations**: 4 Elemental Cores × 3 Forms × 3 Catalysts with mid-fight **25% Chrono-Forge slow-motion** (`1`, `2`, `3`).
   - Elemental affinity & 3 reactions: Thermal Shatter, Overload chain lightning, and Superconduct.
2. **Aether-Clock Citadel (`games/aether-clock/aether_clock.tscn`)** — *Metroidvania*
   - 5 gothic cathedral wings (Grand Nave, The Foundry, The Belfry, Sunken Crypt, Astral Observatory), 43 platforms, smelter pit hazard, rose windows, brass gears, stained glass, and 8 Aether Urns.
   - **120-second collapsing time loop** requiring **all 4 persistent Elemental Seals** (`DASH+` super speed & kill-reset, `WALL-CLING`, `PHASE` violet gates, and `APEX`) to stabilize the clock, with mobile joystick/D-Pad drop-through support and dynamic touch dash labels (`DASH` → `DASH+` → `PHASE`).
3. **Chrono-Siege: The Last Bastion (`games/chrono-siege/chrono_siege.tscn`)** — *Tactical Action*
   - Inverted-T highland fortress valley with 23 walls, 22 corner towers, 3 circular outposts, 12 braziers, 9 banners, 9 explosive barrels, 6 crates, 36 trees with overhead canopies, and 13 enemies including shielded Bulwark Knights & the Siege Golem.
   - **Single-Bolt Tether Crossbow** (`LOADED` / `FLYING` / `PINNED` / `RECALLING`), `1.5×` backstab yank crits with live `⚡ YANK CRIT!` badge, Outpost Blueprints (Lightning Tether / Detonator Yank), Spike Traps, and rim compass chevrons.
4. **Sky-Forge: Aether Dreadnought (`games/sky-forge/sky_forge.tscn`)** — *Sky Shooter (Custom Pixel Art + 3-Layer Parallax)*
   - Custom pixel-art sprites (`hero_skyship.png`, `enemy_skydrone.png`, `boss_dreadnought.png`), 3-layer seamless storm-sky parallax (`bg_skyforge_{far,mid,near}.png`), and loading key art.
   - **360° Cloud-Sea Free-Flight**: Twin Aether Autocannons, invulnerable Afterburner Boost, **Graze-to-Charge Aether Nova**, 3 Escort Sky-Frigates, and the multi-phase **Aether Dreadnought** boss.
5. **Abyssal Vault: Leviathan's Wake (`games/abyssal-vault/abyssal_vault.tscn`)** — *Abyssal Action (Custom Pixel Art + 3-Layer Parallax)*
   - Custom pixel-art sprites (`hero_bathysphere.png`, `enemy_kraken_drone.png`, `boss_leviathan.png`), 3-layer sunken-trench parallax (`bg_abyssal_{far,mid,near}.png`), and loading key art.
   - **Deep-Sea Submersible Combat**: Plasma Harpoons, invulnerable Hydro-Jet Dash, **Sonar Depth-Charge** (stuns enemies & detonates mines), 3 Sunken Pressure Relays, and the **Abyssal Clockwork Leviathan** boss.
6. **Cinder-Rail: Magma Foundry (`games/cinder-rail/cinder_rail.tscn`)** — *Mech Brawler (Custom Pixel Art + 3-Layer Parallax)*
   - Custom pixel-art sprites (`hero_mech.png`, `enemy_forge_spider.png`, `boss_colossus.png`), 3-layer volcanic foundry parallax (`bg_cinder_{far,mid,near}.png`), and loading key art.
   - **Heavy Clockwork Mech Combat**: 3-Pellet Molten Scatter-Cannon, ramming Piston Charge, **Anvil Quake** shockwave, 3 Magma Crucibles, and the **Molten Anvil Colossus** boss.
7. **✦ Shattered Realms Gauntlet (`gauntlet`)** — *6-Realm Continuous Speedrun*
   - Conquer **Runeslinger → Aether-Clock → Chrono-Siege → Sky-Forge → Abyssal Vault → Cinder-Rail** in one unbroken run via swirling **Boss Rift Portals**, live cumulative wall-clock timer (`GAUNTLET 1/6` → `6/6`), and dedicated **`★ Gauntlet (All 6)`** Firebase leaderboard.

### Android APK & Custom App Icon
- Custom full-bleed 1024×1024 cosmic clockwork astrolabe icon generated and packaged into:
  - `assets/art/app_icon_1024.png` (master high-res PNG)
  - `assets/art/icon_512.png` (Godot project icon & boot splash)
  - `assets/art/icon_android_192.png` (Android legacy launcher icon)
  - `assets/art/icon_adaptive_fg_432.png` & `assets/art/icon_adaptive_bg_432.png` (Android adaptive foreground/background)
- Configured in `export_presets.cfg` (`com.aetherarcade.godot`, `arm64-v8a`, Sensor Landscape, Immersive Mode, Internet & Vibrate permissions).

---

## Controls

| Realm | Movement | Primary | Secondary / Ability | Dash / Special |
| :--- | :--- | :--- | :--- | :--- |
| **Runeslinger** | `WASD` | Left-Click (Cast Spell) | `1` / `2` / `3` (Forge Runes + 25% Slow-Mo) | `Space` (Aether Dash) |
| **Aether-Clock Citadel** | `A` / `D`, `W`/`Space` (Jump), `S` (Drop) | Left-Click (Flintlock) | Right-Click / `E` (Rapier) | `Shift` (Dash), `R` (Rewind Loop) |
| **Chrono-Siege** | `WASD` | Left-Click (Fire / Yank Bolt) | Right-Click / `E` (Recall Bolt) | `Space` (Ranger Roll), `Q` (Spike Trap) |

Press **`Esc`** during any realm to open the Pause modal. All keybinds can be customized inside **Settings & Controls**.

---

## Getting Started (Desktop)

### Prerequisites
- **Godot 4.8** (`GL Compatibility` renderer) — standard or Steam edition.
- No external npm/pip dependencies required; all fonts (`Cinzel`, `Inter`) and pixel-art assets are bundled inside `assets/`.

### Clone & Run Locally
1. Clone this repository:
   ```bash
   git clone <your-repo-url>
   cd new-game-project
   ```
2. Open **Godot 4.8** → **Import** → select `project.godot`.
3. Press **F5** (or Run Project) to launch `res://main.tscn`.

> **Note:** If you previously opened `res://main.gd` in Godot's Script Editor, discard/close any unsaved tab for it; `res://main.tscn` uses `res://main_router.gd` to instantiate all editable `.tscn` screens cleanly.

### Optional: Cloud Firestore Leaderboard Sync
By default, leaderboards persist locally in `user://leaderboard_cache.json`. To enable optional cloud sync, create a **gitignored** `res://firebase_config.cfg` file in the project root:
```ini
[firebase]
project_id = "your-firebase-project-id"
api_key = "your-web-api-key"
```
Never commit `firebase_config.cfg` to Git.

---

## Building the Android APK

### Prerequisites
- **Godot 4.8 Export Templates** (`4.8.stable`) installed via **Editor → Manage Export Templates**.
- **Java JDK 21** (or 17) — configure in **Editor → Editor Settings → Export → Android → Java SDK Path**.
- **Android SDK** (`cmdline-tools/latest`, `build-tools`, `platforms`, `platform-tools`, `ndk`) — configure in **Android SDK Path**.
- **Debug Keystore** (e.g. `~/.android/debug.keystore`, password `android`).

### Build from Godot Editor
1. Open **Project → Export…**
2. Select the **Android** preset (already configured in `export_presets.cfg`).
3. Click **Export Project…** → save to `builds/aether-arcade-v1.6.3.apk`.

### Build from Command Line (Windows PowerShell)
```powershell
$env:JAVA_HOME = "C:\Program Files\Java\jdk-21.0.11"
$env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
$godot = "D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
& $godot --headless --path "." --export-debug "Android" "builds/aether-arcade-v1.6.3.apk"
```

---

## Project Architecture

```text
new-game-project/
├── main.tscn / main_router.gd       # Root scene router instantiating .tscn screens
├── project.godot                    # 1280×720, Nearest filter, GL Compatibility, custom icon
├── export_presets.cfg               # Android arm64-v8a export preset & adaptive icons
├── autoloads/
│   ├── game_registry.gd             # Realm metadata & HEROIC_PRESETS ID generator
│   ├── settings_store.gd            # user://settings.json, keybinds, quality tiers
│   ├── save_store.gd                # user://save.json plays/wins/best times
│   ├── sprite_atlas.gd              # Fonts, atlases, pre-baked hero/enemy tint variants
│   └── leaderboard_service.gd       # Local cache + optional Firestore REST sync
├── theme/
│   └── aether_theme.gd              # StyleBoxFlat / Control styling helper factory
├── engine/
│   ├── aether_camera.gd             # Follow camera, shake, screen/world projection
│   ├── aether_physics.gd            # Segment/rect LOS, circle-wall & platformer solver
│   ├── combat_utils.gd              # Target acquisition, aim assist, lock reticles
│   ├── combat_juice.gd              # Ghost trails, magnetic orbs, combo tracker, hit pulse
│   ├── particle_system.gd           # Burst sparks, shockwave rings, floating text
│   ├── world_art_renderer.gd        # Parallax skies, gears, citadel/valley backdrops
│   └── sprite_renderer.gd           # Characters, enemies, telegraphs, dashed shapes
├── ui/                              # Editable .tscn screens + %UniqueName scripts
│   ├── home_screen.{tscn,gd}
│   ├── menu_screen.{tscn,gd}
│   ├── leaderboard_screen.{tscn,gd}
│   ├── loading_screen.{tscn,gd}
│   ├── settings_modal.{tscn,gd}
│   ├── victory_overlay.{tscn,gd}
│   ├── game_shell.{tscn,gd}
│   ├── splash_screen.gd             # Animated widescreen startup splash
│   ├── touch_controls.gd            # Multi-touch Joystick/D-Pad + action buttons
│   ├── hub_background.gd
│   └── card_artwork.gd
├── games/                           # Editable .tscn HUDs & Intro Modals + realm logic
│   ├── runeslinger/runeslinger.{tscn,gd}
│   ├── aether-clock/aether_clock.{tscn,gd}
│   └── chrono-siege/chrono_siege.{tscn,gd}
├── assets/
│   ├── art/                         # Sprites, tile atlases, loading art, custom app icons
│   └── fonts/                       # Cinzel (700, 900) & Inter (400, 600, 700, 800, 900)
└── docs/screenshots/                # Verified in-game & hub captures
```

---

## Credits & Version
- **Version:** `v1.6.3`
- **Engine:** Godot 4.8 (`GL Compatibility`)
- **Typography:** Cinzel & Inter (Google Fonts)
- **Editor Integration:** Godot MCP Toolkit v1.1.2
