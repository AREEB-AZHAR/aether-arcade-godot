# Aether Arcade — Godot 4.8 Edition (`v1.7.0`)

A **1:1 visual, mechanical, and UI recreation** of **Aether Arcade** built in **Godot 4.8 (`GL Compatibility`)**, expanded to **eight** distinct playable pixel-art fantasy realms — the **6-Realm Shattered Realms Gauntlet** (`runeslinger`, `aether-clock`, `chrono-siege`, `sky-forge`, `abyssal-vault`, `cinder-rail`), **two standalone wave-survival arenas** (**Rift-Blade: Neon Ronin** and **Astral Survivor: Solar Vanguard**), and the **☄ Seeded UTC Daily Rift** — unified inside a **4-Tab AAA Game Hub** (`⚔ PLAY` Hero Spotlight, `⚡ LOADOUT`, `🔥 CHALLENGES`, `🏆 RANKS`) with **zero-overflow responsive scaling**, **3-Tab Settings**, **large mobile-first typography & touch targets**, **12 Synergy Boons & 6 Duo Evolutions**, **8 Cross-Realm Signature Relics**, **Dual Boss Portals (`EXTRACT` vs. `LOOP +1`)**, **Stackable Heat Dial (`3.1×` Sparks)**, **24 Mastery Stars**, **26 real studio `.wav` audio files**, **8/8 GPU-batched pixel-art tile atlases**, **23 animated sprite sheets**, **1-finger inertial mobile scrolling (`TouchScroller`)**, **fully editable `.tscn` UI scenes**, a **permanent multi-resolution zero-crash headless QA suite (`tests/run_qa_suite.gd`)** verifying all **19 scenes** with **0 errors**, custom launcher icons, and signed APK export support.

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
- **Realm Selection (`ui/menu_screen.tscn`)**: Mobile-responsive horizontal carousel (`ScrollContainer` constrained to viewport width with `MOUSE_FILTER_PASS` touch dragging) featuring both the **✦ Shattered Realms Gauntlet** and **☄ Daily Rift Challenge** (live preview of today's UTC realm + 2 wild mutators + `2× ✦ SPARKS`) as featured cards at the front of the deck alongside all 8 realms, per-realm **Mastery Stars (`★★★`) + Best Heat (`🔥H<N>`)** badges, top-bar **`⚡ Vault`** & **`★ Stars X/24`** buttons, live animated `CardArtwork` previews, and persistent play/win/wave badges.
- **Realm Leaderboards (`ui/leaderboard_screen.tscn` + `autoloads/leaderboard_service.gd`)**: Live Cloud Firestore REST sync (`leaderboards/{gameId}/entries/{uid}`, with daily UTC partitions `leaderboards/daily-rift-YYYY-MM-DD/entries/{uid}` for the Daily Rift) with persistent anonymous Firebase Auth (`user://auth.json`) and automatic ID token refresh across **10 scrollable tabs** (all 8 realms + `★ Gauntlet (All 6)` + `☄ Daily Rift`), supporting both **speedrun time rankings** (ascending `BEST TIME`) and **wave-survival rankings** (descending `BEST WAVE` with time tie-breaker), plus offline fallback standings cached in `user://leaderboard_cache.json` (8 seeded rivals per board). Reads credentials from gitignored `res://firebase_config.cfg` (bundled into local Android APK exports via `include_filter`).
- **Settings & Controls (`ui/settings_modal.tscn` + `ui/touch_layout_editor.gd`)**: Game ID editor, granular **Graphics & Motion** controls (**Graphics Quality** preset, **Background Parallax Motion** `Full`/`Reduced`/`Static`, **Particle & Combat Effects** `Full`/`Reduced`/`Minimal`, **Ambient & UI Animations** `Full`/`Reduced`/`Off`, **Target Frame Rate** `Auto`/`30 FPS`/`60 FPS`, and **Screen Shake & Hit Flash** toggle), **UI Scale** (`Auto` 1.30× on mobile / `100%` / `120%` / `135%`), **On-Screen Touch Controls** (`Auto` / `Always On` / `Off`), **Touch Controls Opacity** (`50%` / `75%` / `86%` / `100%`), mobile Joystick/D-Pad preference, gameplay toggles, interactive **Customize Touch Layout** drag-and-resize editor for **all 8 realms** (`70%`–`140%` scale + Reset), and desktop-only rebindable Keyboard Keybinds (automatically hidden on Android/iOS).
- **In-Game Shell (`ui/game_shell.tscn`)**: Minimalist single top-right `⏸ Pause` button shown **only** during active gameplay (hidden on Intro, Pause, Settings, Victory, and Game Over modals; Settings and Back to Menu live cleanly inside the Pause menu), live bottom-right FPS & frame-time badge, Pause modal (`Esc`), and Two-Phase Victory flow supporting both time clears and wave records.
- **Touch Controls Overlay (`ui/touch_controls.gd`)**: Multi-touch gameplay-only virtual controls that read live custom positions & scales from `SettingsStore`, redraw only on input/state changes (zero idle CPU overhead), and ignore synthesized touch-to-mouse clicks inside realms so moving the joystick never triggers weapon fire. Switches live between floating **Joystick** and **4-Way D-Pad**, with Brawl-style 1-tap auto-aim + hold/drag manual aim override and per-realm action clusters (`CAST`/`DASH`, `SHOOT`/`JUMP`/`DASH`/`SLASH`/`R`, `FIRE`/`YANK!`/`RECALL`/`ROLL`/`TRAP`, `FIRE`/`BOOST`/`NOVA`, `HARPOON`/`JET`/`SONAR`, `FIRE`/`RAM`/`QUAKE`, `SLASH`/`PARRY`/`STEP` for Rift-Blade, and `DASH` for Astral Survivor).
- **Studio Audio Asset Library (`assets/audio/`, 26 real `.wav` files + `default_bus_layout.tres`)**:
  - Offline Python DSP generator (`tools/build_studio_audio.py`, `numpy` + `scipy`) producing **21 multi-layered SFX** (`assets/audio/sfx/*.wav`: autocannon, harpoon, slag scatter, katana slash, dash, hit thud, crit shatter, parry clang, graze spark, barrel boom, player hurt, XP chime, level-up arpeggio, overdrive stab, shrine swell, boss foghorn, portal open, victory fanfare, UI click/hover, story radio chirp) and **5 seamless Forward-looping soundtracks** (`assets/audio/music/*.wav`: `bgm_hub`, `bgm_arcane`, `bgm_clockwork`, `bgm_abyss`, `bgm_neon_ronin`).
  - Imported with Godot 4.8 **QOA (`compress/mode=2`)** for tiny APK footprint and ultra-low Android CPU decode overhead.
  - Managed by **`autoloads/audio_fx.gd`** across a clean 4-bus hierarchy (`Master` → `Music`, `SFX`, `UI`) with 12-voice pooling, combo-escalating hit pitch, pentatonic XP chime chains, realm crossfades, automatic music ducking on boss warnings / story transmissions / victory fanfares, and independent **Music** & **SFX** toggles in Settings.
- **Endgame Mastery Loop: 3-Tab Vault, Heat Dial, Seeded Daily Rift, 24 Mastery Stars & Boon Expansions (`engine/endgame_director.gd`, `engine/boon_engine.gd`, `engine/relic_engine.gd`, `engine/run_events.gd`, `ui/boon_draft_modal.gd`, `ui/relic_modal.gd`)**:
  - **Unified 3-Tab Endgame Vault (`⚡ AETHER ENDGAME VAULT` — `ui/relic_modal.gd`)**: Accessible in 1 tap from Realm Selection, Victory, and Run Summary with live tabs for **⚡ Relics**, **✦ Boon Pool**, and **🔥 Heat Dial**.
  - **Stackable Heat Dial (`0..6` Heat → up to `3.10×` Aether Sparks)**: Toggle any combination of 4 global challenge modifiers across all 8 realms:
	- **🔥 Turbo Foes (`+1` Heat)**: Enemies move & attack `+22%` faster (`+35%` Sparks).
	- **⚡ Double Elites (`+1` Heat)**: `+35%` Elite spawn chance across every encounter (`+35%` Sparks).
	- **🩸 Blood Drought (`+2` Heat)**: Slain foes drop zero HP heal orbs (`+70%` Sparks).
	- **☠ Enraged Boss (`+2` Heat)**: Bosses & sub-bosses gain `+45%` HP & `+24%` faster volleys (`+70%` Sparks).
  - **☄ Seeded UTC Daily Rift (`daily-rift`)**: Every UTC day deterministically rolls 1 featured Realm + 2 wild Mutators (*Hyper-Crit*, *Glass Hyperdrive*, *Elite Swarm*, *Mach Pace*, *Blood Moon*, *Titan Overlord*) with **`2×–2.5×` Sparks**, shared RNG seed on retries, automatic direct finish on boss death, and a dedicated daily-partitioned **`☄ Daily Rift`** leaderboard tab.
  - **24 Mastery Stars (`0..3` per Realm — `SaveStore.record_mastery`)**: Earn `★` Clear (or Wave 4+), `★★` S-Rank, and `★★★` Skill (Heat `≥ 2`, Loop `≥ 1`, or Wave `8+`) per realm, tracked on Realm Selection cards, Mastery & Records (`CodexModal`), VictoryOverlay, and WaveEndOverlay alongside each realm's **Best Heat (`🔥H<N>`)**.
  - **12 Synergy Boons & 6 Duo Evolutions (*Dead Cells*–style Pool Expansions)**: Starts with 8 base Boons (`STORM` / `EMBER` / `PHANTOM` / `BLOOD` → **⚡ Storm Engine**, **🔥 Chain Reaction**, **💫 Phantom Blitz**, **🩸 Crimson Fury**) plus **4 permanently unlockable Tier-2 Expansion Boons** purchasable with Aether Sparks inside the Vault (**❄ Frostbite**, **🧊 Glacial Shards**, **⚙ Overclock Core**, **🌀 Singularity Pull**) that unlock **2 explosive Tier-2 Duo Evolutions**: **❄ ABSOLUTE ZERO** (*Cryo Shatter*) and **🌀 SINGULARITY ENGINE** (*Gravity Collapse*).
  - **8 Cross-Realm Signature Relics (*"Beat One Realm, Break Another!"*)**: Clearing any boss realm (or reaching **Wave 4** in `rift-blade` / `astral-survivor`, or early-unlocking with **Aether Sparks**) permanently unlocks its Signature Relic in the Vault — equip any **2** across **ALL 8 realms**:
    - **⚡ Arcane Conduit** (*Runeslinger*): Crits arc chain lightning to 2 nearby foes.
    - **⏳ Chrono Rewind** (*Aether-Clock*): Once per run, a lethal hit rewinds you `2s` with `45% HP` + `1.45s` invuln burst.
    - **🪝 Tether Snare** (*Chrono-Siege*): Abilities & finishers yank nearby enemies together before impact.
    - **🛡 Graze Capacitor** (*Sky-Forge*): Abilities recharge `+45%` faster & grazes/parries spark back at attackers.
    - **📡 Sonar Pulse** (*Abyssal Vault*): Every 5th hit emits a `150px` stun ring (`+40%` DMG vs stunned foes).
    - **🔥 Slag Detonator** (*Cinder-Rail*): Kills at `4×+` combo explode in chain-detonating molten shrapnel.
    - **⚔ Ronin Afterimage** (*Rift-Blade*): Every dash slices enemies along your dash path with a neon katana arc.
    - **☀ Solar Orbit** (*Astral Survivor*): 2 permanent spinning solar blades orbit your hero.
  - **Dual Boss Portals (`EXTRACT` vs. `LOOP +1` — `runeslinger`, `chrono-siege`, `sky-forge`, `abyssal-vault`, `cinder-rail`)**: Defeating a non-gauntlet, non-daily boss opens side-by-side **✦ GOLD EXTRACT** (lock official time, bank `100%` Sparks, claim the realm's Signature Relic) and **☠ CRIMSON LOOP +1** (**keep your entire Boon + Duo Evolution build** into an overcharged Loop for `2× → 3× → 5×` Sparks; dying mid-Loop keeps `100%` base Sparks + `50%` of the unbanked Loop jackpot).
  - **Mid-Run Cursed Altars (`engine/run_events.gd`)**: Optional glowing crimson altars appear mid-run across action & wave realms — touch to survive a **15-second Elite Ambush** for **`+85 ✦ SPARKS`** + a **Bonus Synergy Boon Draft**.
  - **True `10×` Overdrive, Last-Stand Adrenaline & 3 Elite Affixes**: Golden Overdrive aura (`+30%` fire rate, `+22%` DMG, piercing, full-map vacuum, `+6%` music energy lift), Last-Stand clutch pulse below `22% HP`, and *Volatile* / *Swift* / *Shielded* Elites.
  - **Unified Run Summary, Death Payouts & 0.25s Instant Retry**: Dying in any realm banks **Aether Sparks** into `SaveStore.sparks`, shows your **Forged Build Strip** (Boons + Evolutions + equipped Relics), a **Near-Miss / Next Relic Unlock** hook, a **1-tap `⚡ Vault`** swap button, and **`↻ RUN IT BACK (R)`**.
- **Minimalist Anthology Presentation (`autoloads/story_director.gd` + `ui/story_hud.gd` + `ui/codex_modal.gd`)**:
  - Clean *UFO 50* / *Sekiro* / *Dead Cells* style framing with **zero** mid-fight radio popups, **zero** shard/crystal lore dumps, and **zero** header clutter.
  - Each realm opens with a grounded 1-line premise on `LoadingScreen` and a brief **1.8s live-world Title Card** (hairline rule + title + 3-word goal like `HOLD THE BRIDGE` or `BREAK 3 CRUCIBLES`).
  - Dramatic **non-blocking Boss Intro Strip** slides cleanly across the upper third on boss arrival (e.g., **`SHOGUN KUROGANE`** — *Blade of the Rain*, **`ANVIL COLOSSUS`** — *Heart of the Kiln*).
  - Ultra-slim top-right counter chip (`SHRINES 1/3`, `CRUCIBLES 2/3`) appears **only** during active phase-1 milestones.
  - **`★ Records X/8` modal** on Realm Selection lists personal bests, clears, and 1-line premises across all 8 realms.
- **Android Haptics Fix & Combat Juice (`engine/combat_juice.gd` + `ui/touch_controls.gd`)**:
  - Tuned motor-effective Android durations (`22–92ms`) with explicit **`amplitude` (`0.52–1.0`)**, a `55ms` debounce guard so rapid hits don't cancel each other, tactile tap pulses on mobile ability buttons, an instant **test vibration pulse** when toggling Haptic Feedback ON in Settings, and verified `android.permission.VIBRATE` in exported APK manifests.
  - Added **Overdrive combo milestones** (`5×` Hot Streak / `10×` Blazing / `15×` Unstoppable / `25×` Godlike), combo fire-rate scaling, **`S`/`A`/`B`/`C` Style Ranks** on Victory & Wave End cards, and **`R` instant retry** (safely guarded so Settings modal never triggers retry).
- **Shared Enemy AI & Arena Overhaul (`engine/enemy_ai.gd`)**:
  - Boids separation steering, predictive lead-aiming, Combat Director active attacker slot caps (`2–3` active), bullet-blocking cover pillar collisions, and high-contrast telegraph primitives (`draw_danger_line`, `draw_impact_circle`, `draw_dash_corridor`).
  - **Cinder-Rail**: Central rail track, 3 anvil pads, magma river trenches (`MELTED!` burn + combo extend), 6 iron cover pillars, 6 chain-detonating slag barrels, Colossus Phase 2 overheat & slam/charge telegraphs.
  - **Sky-Forge**: 4 brass sky-docks, 2 cyan slipstream boost lanes (`+30%` speed), 6 floating explosive fuel canisters, Dreadnought Phase 2 laser corridor, and **Graze Fever** (`2×` Nova blast + slow-mo).
  - **Abyssal Vault**: God-rays, 5 basalt cover pillars, 6 tethered chain sea-mines, 4 periodic hydrothermal steam vents, headlight cone, **Sonar-Stun `1.75×` Weak-Point Crits**, and Leviathan Phase 2 Thermal Frenzy.
  - **Rift-Blade (*Rhythm-Duel* Samurai AI & Night-Rain Visuals)**: Active depth-lane prowling and flanking (zero passive waiting queues, no tinted clone enemies, no boxy flat props/lasers), ***iaijutsu* blade-glint tells** (`✦` cross-glint + breath-draw cue), **thin Posture / Guard-Break pips** (`2` for Ashigaru/Slicer, `4` for Shogun — finishers & parries crack posture into a `1.8×` execute stagger + Blink-Slash reset), slanted **neon rain streaks + elliptical wet-stone splash ripples**, soft radial lantern glow pools, fluttering diamond sakura petals, and brief parry/Shogun kill impact flashes.
  - **Astral Survivor**: Celestial Sanctuary Plaza, 8 destructible Astral Urns, Wave 3+ **Void Orb-Caster**, **Solar Shrine capture event** (global meteor wipe + full-map XP vacuum), and Eclipse Warden **Phase 2 Vortex Pull** (while keeping `+25%` enemy radii).
- **Multi-Zone Architectural Maps & Dedicated Pixel-Art Tile Atlases (7 Realms Tiled)**:
  - Added 4 dedicated `256 × 64` (`8 × 2` of `32 × 32` tiles) pixel-art tile atlases (`tools/build_realm_tilesets.py` → `assets/art/tiles-{abyssal,cinder,riftblade,astral}.png`) rendered via GPU-batched hardware repeat on crisp `TEXTURE_FILTER_NEAREST` `_TileDraw` layers underneath `LINEAR_WITH_MIPMAPS` HD entities (`SpriteAtlas.draw_tiled_rect` / `draw_tiled_wall`), matching the handcrafted architecture of `runeslinger` and `chrono-siege`.
  - **Abyssal Vault (Sunken Cathedral Trench)**: 3 interconnected basalt chamber wings (NW Cloister, SW Bell-Crypt, NE Turbine Vault → Central Nave → East Leviathan Trench) framed by 8 wall-colliding basalt partitions (`AetherPhysics.resolve_circle_rects` + LOS checks), brass-grate walkways, inlaid rune medallions, pixel-art sea-mines/vents/corals, compact **Trench Radar**, and the **Clockwork Angler-Lurker** ambush enemy (`enemy_angler_lurker_sheet.png`).
  - **Cinder-Rail (Ironworks Rail-Yard)**: Forged slag flagstones, riveted catwalk Crucible bays, central bolted steel rail track, 6 blast-brick walls, molten magma sluice channels bridged by **6 safe iron rail-crossings** (knock foes into unbridged lava for `🔥 MELTED!`), pixel-art explosive slag barrels & forge braziers, compact **Foundry Radar**, and the **Iron Furnace War-Hound** leaping flanker (`enemy_cinder_hound_sheet.png`).
  - **Rift-Blade (Multi-District Shrine Bridge)**: Scrolling tiled wet-cobblestone bridge across **3 distinct districts** (West Lantern Market with hanging paper lanterns → Central Grand Vermilion Torii Crossing with carved stone *toro* lanterns → East Pagoda Courtyard), recessed brass street drains, translucent foreground bridge railing posts for 2.5D depth, and dedicated **Cyber-Ronin Slicer** sprite sheet (`enemy_slicer_sheet.png`).
  - **Astral Survivor (Starlight Observatory Sanctum)**: Tiled zodiac marble central plaza, 4 radiating starlight bridges, **4 outer ruined celestial marble bastion courts** (`8` low marble walls with `320px+` kite avenues and real hard cover against Orb-Caster projectiles), golden star braziers & obelisks, and dedicated **Void Charger** (`enemy_void_charger_sheet.png`) + **Void Orb-Caster** (`enemy_void_caster_sheet.png`) sprite sheets (preserving `+25%` enemy radii).
- **Premium 4-Tab AAA Hub, 3-Tab Settings & Zero-Overflow Mobile-First UI Overhaul (`v1.7.0`)**:
  - **Zero-Overflow Responsive Scaling**: Fixed `"auto"` `content_scale_factor` right-edge clipping by keeping `1.0×` baseline `canvas_items` + `expand` layout while natively enlarging typography (`14px–34px` fonts) and touch targets (`46px–62px` buttons) across `AetherTheme`, `HomeScreen`, `MenuScreen`, `SettingsModal`, `BoonDraftModal`, `RelicModal`, and `CodexModal` — automatically verified at `1280×720`, `960×540`, `1600×720` (20:9 mobile), and `1024×768` in `tests/run_qa_suite.gd`.
  - **4-Tab AAA Hub (`ui/menu_screen.tscn`)**: Reworked all hub systems into dedicated, spacious, thumb-navigated full-screen tabs (all editable `.tscn` nodes):
    - **`⚔ PLAY` Hero Spotlight**: Full-bleed animated `CardArtwork` showcase of the selected realm with `34px` Cinzel title, Genre/Best/Mastery badges, active Relic chips, a massive bottom-right **`▶ PLAY REALM`** CTA (`224×62`), and a smooth 1-finger scrollable horizontal thumbnail strip for all 8 realms.
    - **`⚡ LOADOUT`**: Dedicated full-screen Relics & Boon Pool screen with 2 visual Equipped Relic slots and large 2-column cards.
    - **`🔥 CHALLENGES`**: Wide featured banners for **Shattered Realms Gauntlet** & **Daily Rift (`2× ✦`)** paired with the **Heat Dial (`0..6` → `3.10× ✦`)**.
    - **`🏆 RANKS`**: Integrated **Global Top-50 Leaderboards** & **24 Mastery Stars** right inside the hub.
  - **3-Tab Settings (`ui/settings_modal.tscn`)**: Split Settings cleanly into **`⚙ GENERAL`**, **`✦ GRAPHICS`**, and **`🎮 CONTROLS`** with wrapping `HFlowContainer` realm chips (zero horizontal overflow) and 1-finger `TouchScroller`.
- **Phase 4 Studio Polish, 8/8 Map Parity, 1-Finger Mobile Scrolling & Permanent QA Gate (`v1.6.5`)**:
  - **1-Finger Inertial Touch Scroller (`ui/touch_scroller.gd`)**: Eliminates mobile double-tap-hold-drag on Godot `ScrollContainer`s across Realm Select, Loadout & Forge, Settings, Leaderboards, and Mastery & Records — intercepts `InputEventScreenTouch`/`InputEventScreenDrag` before child buttons consume the swipe, suppresses accidental emulated clicks on release, glides smoothly with momentum decay, and supports desktop mouse-wheel horizontal panning.
  - **De-Clustered AAA UI & Real Editable `.tscn` Scenes**: Rebuilt Realm Select (`ui/menu_screen.tscn`) with tall full-bleed animated poster cards (zero paragraph clutter, compact TopBar with Sparks chip), upgraded **Boon Draft** (`ui/boon_draft_modal.tscn`) into animated 1-tap tarot emblem cards with golden Duo ribbons, rebuilt **Loadout & Forge** (`ui/relic_modal.tscn`) and **Mastery & Records** (`ui/codex_modal.tscn`) as clean editable `.tscn` scenes, and added an editable live icon-only **`%BuildDock`** inside `ui/game_shell.tscn`.
  - **Complete 8-of-8 Tiled Map Parity (`Sky-Forge: Aether Archipelago`)**: Added `assets/art/tiles-skyforge.png` (`256 × 64` brass sky-docks, copper grates, cyan slipstream conduits, bastion cover walls, and pixel fuel canisters), 4 armored bullet-blocking bastion walls, and a compact bottom-left **Sky-Radar** in `games/sky-forge/sky_forge.gd`.
  - **Universal `0.14s` Input Buffering & Elastic Impact VFX**: Wired `140ms` dash/parry/ability input buffering across all 8 realms and added elastic pop-bounce scale overshoot + crisp shockwave inner flash rings in `engine/particle_system.gd`.
  - **Permanent Headless Zero-Crash QA Suite (`tests/run_qa_suite.gd` & `tools/run_qa.ps1`)**: 1-command automated gate checking all 19 scenes, all 8 tile atlases, 1-finger `TouchScroller` swiping, Endgame/Synergy unit invariants, and an 8-realm live combat chaos matrix (4-way movement, simultaneous move+attack+abilities, `%BuildDock`, and 4-projectile `999 DMG` overkill death with zero errors and safe `save.json` restoration).
- **Zero-Warning Codebase, Crash-Proof Combat & Mobile 60 FPS Performance Architecture**:
  - **Combat Stability & Simultaneous Multi-Action Input Hardening**:
	- **Overkill / Zero-HP Crash Protection Across All 8 Realms**: Guarded all projectile, enemy, boulder, and orb iteration loops against mid-loop array clears (`_end_run` / `_trigger_collapse`), halted physics immediately at `0 HP` (preventing post-death zombie healing or double-kills), and converted `Astral Survivor`'s spatial hash grid from mutable array indices to direct object references so mid-frame kills never shift indices.
	- **Cinder-Rail Typed-Array Shot Fix**: Fixed Godot 4.8 strict `Array[float]` assignment error on Echo Volley scatter shots in `cinder_rail.gd`.
	- **Rift-Blade Simultaneous Move + Attack + Parry + Step**: Added held continuous slashing (`Left-Click`, `J`/`F`/`Z`, or mobile `SLASH`) while moving freely in any direction, smart facing resolved at strike time (no more slashing backwards while kiting), plus `K` / `Right-Click` / `E` parry and `Space` / `Shift` shadow-step.
	- **Smooth Forward Movement & Wall-Pushout Fixes**: Relocated `Abyssal Vault`'s centerline spawn pillars off `y = 0`, tuned `Aether-Clock`'s grounded Flintlock recoil (`0.26×` grounded vs. `0.85×` aerial) so running forward while firing never shoves Seraphina backwards, hardened `AetherPhysics.resolve_circle_rects()` to push characters cleanly out of walls if penetrated during fast dashes, fixed `SettingsStore.should_show_touch_controls()` on Windows touchscreen laptops (`is_emulated_mouse`), consumed mobile `InputEventScreenDrag` / touch-release events in `TouchControls`, released HUD button keyboard focus during active gameplay, and fixed `RelicEngine` Solar Orbit per-enemy cooldown tracking.
  - **0 Errors / 0 Warnings, Per-State High-Res Pipeline & 6 Animated VFX Sheets**: Zero GDScript errors or warnings across all 16 scenes. `SpriteAtlas` now supports manifest-driven per-state `cols × rows` grids (`assets/sprites/state_manifest.json`, `≤ 2048px`, `4px` RGB-extruded alpha-bleed padding, `0.5px` UV inset, **ETC2 + mipmaps** for HD sheets, lazy per-realm loading/unloading) with automatic fallback to all **23** unified `6 × 1` `*_sheet.png` strips.
  - **Per-Entity Texture Filtering & Split Draw Layers**: Classic pixel-art realms (`runeslinger`, `aether-clock`, `chrono-siege`) stay `TEXTURE_FILTER_NEAREST`; HD AI Studio realms (`sky-forge`, `abyssal-vault`, `cinder-rail`, `astral-survivor`) render on `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`; mixed `rift-blade` splits `_world_draw` (`NEAREST` for Felo Ronin/Samurai) and `_hd_draw` (`LINEAR_WITH_MIPMAPS` for HD Shogun & animated VFX).
  - **6 Animated HD VFX Sprite Sheets (`assets/sprites/vfx/`)**: `vfx_muzzle_fire`, `vfx_explosion`, `vfx_plasma_burst`, `vfx_slash_arc`, `vfx_solar_nova`, and `vfx_harpoon_splash` (all `2×3` padded grids, `256–320px` cells, soft-alpha un-matted for dark arenas) automatically replace polygon cones & burst circles across combat and enemy kills.
  - **Single-Call GPU Tile Batching & Crisp Mirror-Wrapped Parallax**: `SpriteAtlas.draw_tiled_rect()` batches arena tile grids into single GPU draws, and `draw_parallax_backdrop()` uses GLES3-safe `draw_set_transform` mirror-wrapped ping-pong tiling so AI pixel-art skies scroll seamlessly with zero blur or seams.
  - **Wall-Clock Stage Timers & Spatial Hash Grid**: Real-time `Time.get_ticks_msec()` clocks prevent slow-mo drift during frame hitches, and Astral Survivor uses an `O(1)` spatial hash grid with distance-squared checks for dense horde waves.
  - **Zero-Allocation HUD & World Draws**: Dirty-checked HUD `StyleBoxFlat` overrides, cached combo/world StyleBoxes, throttled minimap/radar redraws (`5 Hz` on mobile Performance tier), off-screen unalerted enemy sleep, and zero-cost hidden background/touch overlays.
- **Loading Screen (`ui/loading_screen.tscn`)**: 900ms Ken Burns zoom transition with stage text and progress bar.
- **Victory & Wave Run End Overlays (`ui/victory_overlay.tscn` & `ui/wave_end_overlay.gd`)**: Time-trial realms run the Phase 1 slow-motion `victory-conquered.png` banner → Phase 2 summary card; standalone wave realms (`rift-blade` and `astral-survivor`) freeze **all** movement immediately at `0 HP` and present a dedicated **`RUN ENDED` / `★ NEW RECORD!`** summary card with 4 stat cards (`WAVE`, `LEVEL`, `SLAIN`, `PARRIES`/`SURVIVED`), rank line, compact standings slice, `↻ PLAY AGAIN`, `🏆 Leaderboard`, and `← Menu`.

### The Eight Realms & 6-Realm Gauntlet Mode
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
4. **Sky-Forge: Aether Dreadnought (`games/sky-forge/sky_forge.tscn`)** — *Sky Shooter (AI 16-bit Pixel Art + Mirror-Wrapped Parallax)*
   - Unified 6-frame AI Studio 2K sheets (`hero_skyship_sheet.png`, `enemy_skydrone_sheet.png`, `subboss_frigate_sheet.png`, `boss_dreadnought_sheet.png` — chroma pockets stripped, `enemy_skydrone` & Escort Frigates flip upright via `flip_x`), live twin-cannon muzzle plumes, ejecting shell sparks, dual thruster flares, Aether Nova solar bursts, recoil kickback, and upgraded storm-cloud citadel backdrop (`bg_skyforge_far.png` with clean particle mid/near layers).
   - **360° Cloud-Sea Free-Flight**: Twin Aether Autocannons, invulnerable Afterburner Boost, **Graze-to-Charge Aether Nova**, 3 Escort Sky-Frigates (bespoke armored corvette sheet), and the multi-phase **Aether Dreadnought** boss.
5. **Abyssal Vault: Leviathan's Wake (`games/abyssal-vault/abyssal_vault.tscn`)** — *Abyssal Action (3-Chamber Tiled Cathedral + AI Sprite Sheets)*
   - Dedicated `tiles-abyssal.png` Sunken Cathedral Trench (`8` basalt walls, brass-grate walkways, rune medallions, pixel-art mines/vents/corals, compact Trench Radar) paired with 5 animated `6 × 1` sheets (`hero_bathysphere_sheet.png`, `enemy_kraken_drone_sheet.png`, **`enemy_angler_lurker_sheet.png`**, `subboss_relay_sheet.png`, `boss_leviathan_sheet.png`), live harpoon/sonar/bio-plasma muzzle VFX, rising cavitation bubbles, hydro-jet thruster flare, and sunken cathedral parallax (`bg_abyssal_far.png`).
   - **Deep-Sea Submersible Combat**: Plasma Harpoons, invulnerable Hydro-Jet Dash, **Sonar Depth-Charge** (`1.75×` stun crits & mine detonation), flanking **Clockwork Angler-Lurkers** with telegraphed ambush bites, 3 Sunken Pressure Relays, and the **Abyssal Clockwork Leviathan** boss.
6. **Cinder-Rail: Magma Foundry (`games/cinder-rail/cinder_rail.tscn`)** — *Mech Brawler (Ironworks Rail-Yard + AI Sprite Sheets)*
   - Dedicated `tiles-cinder.png` Ironworks Rail-Yard (`6` blast-brick walls, riveted Crucible bays, bolted central steel track, molten magma sluices spanned by 6 safe iron rail-crossings, pixel-art slag barrels & forge braziers, compact Foundry Radar) paired with 5 animated `6 × 1` sheets (`hero_mech_sheet.png`, `enemy_forge_spider_sheet.png`, **`enemy_cinder_hound_sheet.png`**, `subboss_crucible_sheet.png`, `boss_colossus_sheet.png`) plus Cinder-Rail per-state HD animations (`96` frames), Synergy Boon drafts, and volcanic cavern foundry parallax (`bg_cinder_far.png`).
   - **Heavy Clockwork Mech Combat**: 3-Pellet Molten Scatter-Cannon, ramming Piston Charge (knock spiders & leaping **Iron Furnace War-Hounds** into magma sluices for `🔥 MELTED!`), **Anvil Quake**, 3 Magma Crucibles, and the **Molten Anvil Colossus** boss.
7. **Rift-Blade: Neon Ronin (`games/rift-blade/rift_blade.tscn`)** — *2.5D Horizontal Street-Fighter Wave Brawler (Scored by Highest Wave)*
   - Dedicated `tiles-riftblade.png` **3-district moonlit Shrine Bridge** (West Lantern Market → Central Grand Vermilion Torii Crossing → East Pagoda Courtyard + translucent foreground railing posts) with crisp pixel-art `6 × 1` sheets (`hero_ronin_sheet.png`, `enemy_samurai_sheet.png`, **`enemy_slicer_sheet.png`** — kasa-hatted cyber-ronin wave duelist) + native-transparent 2K AI Studio `boss_shogun_sheet.png`, slanted rain & ripples, Y-sorted depth rendering, Rhythm-Duel Posture pips, and drifting sakura petals.
   - **Both-Sides Pincer Combat & XP Progression**: Enemies spawn off-screen from **both the Left and Right edges** with pulsing `←` / `→` alerts. Chain a **3-hit katana combo ending in Blink-Slash** (kills reset cooldown!), deflect energy waves with **Katana Parry**, **Shadow-Step** through crowds, and vacuum Spirit XP gems to draft Synergy Boons & Neon Technique Upgrades.
8. **Astral Survivor: Solar Vanguard (`games/astral-survivor/astral_survivor.tscn`)** — *Standalone Wave Auto-Battler (Scored by Highest Wave)*
   - Dedicated `tiles-astral.png` **Starlight Observatory Sanctum** (zodiac marble plaza, 4 starlight bridges, 4 outer ruined marble bastion courts providing hard cover vs Void Orb-Casters while keeping wide 320px+ kite loops, golden braziers & obelisks) paired with **5 distinct animated `6 × 1` sheets** (`hero_paladin_sheet.png`, `enemy_void_wraith_sheet.png`, **`enemy_void_charger_sheet.png`**, **`enemy_void_caster_sheet.png`**, `boss_eclipse_warden_sheet.png`). **Enemies preserve `+25%` radii** (`wraith: 22.5`, `charger: 27.5`, `caster: 24.0`, `boss: 62.5`).
   - **Horde Survival Loop**: Dodge escalating Void hordes with spatial-hash collision, capture Solar Shrines, vacuum XP gems to draft Synergy Boons & 1-tap Relic upgrades, auto-firing **Orbital Solar Blades**, **Arc Lightning**, and **Solar Nova**, **Astral Dash**, and the **Eclipse Warden** boss every 4th wave.
9. **✦ Shattered Realms Gauntlet (`gauntlet`)** — *6-Realm Continuous Speedrun*
   - Featured as a gold-bordered card at the front of the Realm Selection deck. Conquer **Runeslinger → Aether-Clock → Chrono-Siege → Sky-Forge → Abyssal Vault → Cinder-Rail** in one unbroken run via swirling **Boss Rift Portals** and dedicated **`★ Gauntlet (All 6)`** Firebase leaderboard. *(Standalone wave modes `rift-blade` and `astral-survivor` are kept separate from Gauntlet.)*

### Sprite Sheet Status (23 Unified `6 × 1` Sheets — QA Passed `23/23`)
All sheets pass `width % 6 == 0`, true RGBA transparency (`corners=[0,0,0,0]`, `dirtyRGB=0`), and zero baked fire/text/edge bleed.

| Source Tier | Sheets | Status |
| :--- | :--- | :--- |
| **Cinder-Rail Per-State HD (`assets/sprites/states/`)** | `hero_mech/` **6/6** (`34f`), `enemy_forge_spider/` **5/5** (`30f`, top-down UP), `subboss_crucible/` **4/4** (`22f`), `boss_colossus/` `idle`+`move` (`10f`, `384px` cells; remaining 4 states queued) | **Live — `96` HD frames (`ETC2` + Mipmaps, real death collapses!)** |
| **Animated HD VFX (`assets/sprites/vfx/`)** | `vfx_muzzle_fire.png` (`672×792`), `vfx_explosion.png` (`612×792`), `vfx_plasma_burst.png` (`652×792`), `vfx_slash_arc.png` (`528×792`), `vfx_solar_nova.png` (`696×984`), `vfx_harpoon_splash.png` (`632×792`) | **Live — `6/6` loaded (`ETC2` + Mipmaps, `2×3` padded grids)** |
| **Pixel-Art Realms (`NEAREST`)** | `hero_ronin_sheet.png` (`1044×128`), `enemy_samurai_sheet.png` (`960×128`), **`enemy_slicer_sheet.png`** (`1032×144`, AI 16-bit kasa cyber-ronin) | Production-clean (`3/3` pixel sheets) |
| **HD Painted AI Sheets (`LINEAR_WITH_MIPMAPS`)** | `boss_shogun_sheet.png`, `hero_paladin_sheet.png`, `enemy_void_wraith_sheet.png`, **`enemy_void_charger_sheet.png`** (`1020×160`), `boss_eclipse_warden_sheet.png`, `hero_skyship_sheet.png`, `enemy_skydrone_sheet.png`, `subboss_frigate_sheet.png`, `boss_dreadnought_sheet.png`, `hero_bathysphere_sheet.png`, `enemy_kraken_drone_sheet.png`, **`enemy_angler_lurker_sheet.png`** (`996×152`), `subboss_relay_sheet.png`, `boss_leviathan_sheet.png`, `hero_mech_sheet.png`, `enemy_forge_spider_sheet.png`, **`enemy_cinder_hound_sheet.png`** (`1008×156`), `subboss_crucible_sheet.png`, `boss_colossus_sheet.png` | Production-clean (`19/19` bespoke transparent HD sheets) |
| **Hand-Inked Supersampled HD (`LINEAR_WITH_MIPMAPS`)** | **`enemy_void_caster_sheet.png`** (`864×144`, `tools/build_void_caster_sheet.py`, twilight-indigo & gold acolyte with crescent orb staff; hot-swappable with AI Studio PNG anytime) | Production-clean (`1/1`, `dirtyRGB=0`) |
| **Pixel-Art Tile Atlases (`assets/art/tiles-*.png`)** | `tiles-runeslinger.png`, `tiles-citadel.png`, `tiles-siege.png`, **`tiles-abyssal.png`**, **`tiles-cinder.png`**, **`tiles-riftblade.png`**, **`tiles-astral.png`** (`tools/build_realm_tilesets.py`, `256×64` = `8×2` of `32×32`) | **Live — `7/7` GPU-batched hardware-repeat tilesets** |

> **AI Studio Prompt Pack:** Full copy-paste prompts (no baked muzzle fire/sparks, Nano Banana 3 `Background = Transparent`, `21:9`, `2K`, `Thinking = High`, `Images only`) and `slice_any_sheet.py` slicing commands live locally in the workspace session scratch directory:
> `C:\Users\areeb\.gemini\antigravity\brain\1d85592f-67c8-4d93-ad5a-624c0db96365\scratch\ai_studio_prompts.md`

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
| **Sky-Forge** | `WASD` | Left-Click / Auto (Twin Cannons) | `Space` / `Shift` (Afterburner) | `E` / `Q` (Aether Nova) |
| **Abyssal Vault** | `WASD` | Left-Click (Plasma Harpoon) | `Space` / `Shift` (Hydro-Jet) | `E` / `Q` (Sonar Depth-Charge) |
| **Cinder-Rail** | `WASD` | Left-Click (Scatter-Cannon) | `Space` / `Shift` (Piston Charge) | `E` / `Q` (Anvil Quake) |
| **Rift-Blade** | `WASD` | Left-Click / `J` (Blink-Slash) | Right-Click / `E` / `K` (Parry) | `Space` / `Shift` (Shadow-Step) |
| **Astral Survivor** | `WASD` | Auto-Fire (Blades / Lightning / Nova) | 1-Tap Relic Cards on Level-Up | `Space` / `Shift` (Astral Dash) |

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
3. Click **Export Project…** → save to `builds/aether-arcade-v1.6.4.apk`.

### Build from Command Line (Windows PowerShell)
```powershell
$env:JAVA_HOME = "C:\Program Files\Java\jdk-21.0.11"
$env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
$godot = "D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
& $godot --headless --path "." --export-debug "Android" "builds/aether-arcade-v1.6.4.apk"
```

---

## Project Architecture

```text
new-game-project/
├── main.tscn / main_router.gd       # Root scene router instantiating .tscn screens
├── project.godot                    # 1280×720, Nearest filter, GL Compatibility, custom icon
├── export_presets.cfg               # Android arm64-v8a export preset & adaptive icons
├── default_bus_layout.tres          # 4-bus mixer: Master -> Music / SFX / UI
├── tools/
│   └── build_studio_audio.py        # Offline numpy/scipy DSP generator for 26 WAV files
├── autoloads/
│   ├── game_registry.gd             # Realm metadata, Gauntlet, Daily Rift & HEROIC_PRESETS
│   ├── settings_store.gd            # user://settings.json, keybinds, audio & quality tiers
│   ├── save_store.gd                # user://save.json records, sparks, relics, heat, boons & 24 mastery stars
│   ├── sprite_atlas.gd              # Fonts, atlases, 6-frame sheet playback & zero-alloc live VFX helpers
│   ├── leaderboard_service.gd       # Local cache + optional Firestore REST sync (incl. daily-rift-YYYY-MM-DD)
│   ├── audio_fx.gd                  # Real WAV SFX pool, looping music crossfade & auto-ducking
│   └── story_director.gd            # Minimalist anthology premises, entry goals & boss epithets
├── theme/
│   └── aether_theme.gd              # StyleBoxFlat / Control styling helper factory
├── engine/
│   ├── aether_camera.gd             # Follow camera, shake, screen/world projection
│   ├── aether_physics.gd            # Segment/rect LOS, circle-wall & platformer solver
│   ├── enemy_ai.gd                  # Boids steering, lead-aim, 3 Elite affixes & telegraphs
│   ├── boon_engine.gd               # 12 Synergy Boons (4 unlockable), 6 Duo Evolutions & mutator hooks
│   ├── relic_engine.gd              # 8 Cross-Realm Signature Relics & 2-slot loadout triggers
│   ├── run_events.gd                # Dual Boss Portals (EXTRACT vs LOOP +1) & Cursed Altars
│   ├── endgame_director.gd          # Stackable Heat Dial (0..6 -> 3.1x Sparks) & UTC Seeded Daily Rift
│   ├── combat_utils.gd              # Target acquisition, aim assist, lock reticles
│   ├── combat_juice.gd              # Ghost trails, 10x Overdrive, Last-Stand, Style Ranks & haptics
│   ├── particle_system.gd           # Burst sparks, shockwave rings, floating text
│   ├── world_art_renderer.gd        # Parallax skies, gears, citadel/valley backdrops
│   └── sprite_renderer.gd           # Characters, enemies, telegraphs, dashed shapes
├── ui/                              # Editable .tscn screens + %UniqueName scripts
│   ├── home_screen.{tscn,gd}
│   ├── menu_screen.{tscn,gd}
│   ├── leaderboard_screen.{tscn,gd}
│   ├── loading_screen.{tscn,gd}
│   ├── settings_modal.{tscn,gd}
│   ├── victory_overlay.{tscn,gd}    # Fast 0.95s victory + Sparks + Mastery Stars + Build summary
│   ├── wave_end_overlay.gd          # Universal Run Summary (wave runs + defeat payouts + Stars + Build Strip)
│   ├── boon_draft_modal.gd          # Shared 1-tap / [1][2][3] Synergy Boon & Duo Evolution picker
│   ├── relic_modal.gd               # Unified 3-Tab Endgame Vault (Relics / Boon Pool / Heat Dial)
│   ├── story_hud.gd                 # 1.8s Entry Title Card, Boss Intro Strip & slim milestone chip
│   ├── codex_modal.gd               # Mastery & Records modal (24 Mastery Stars, Best Heat & personal bests)
│   ├── game_shell.{tscn,gd}
│   ├── splash_screen.gd             # Animated widescreen startup splash
│   ├── touch_controls.gd            # Multi-touch Joystick/D-Pad + action buttons
│   ├── hub_background.gd
│   └── card_artwork.gd
├── games/                           # 8 playable realms (6 Gauntlet + 2 standalone wave modes)
│   ├── runeslinger/runeslinger.{tscn,gd}
│   ├── aether-clock/aether_clock.{tscn,gd}
│   ├── chrono-siege/chrono_siege.{tscn,gd}
│   ├── sky-forge/sky_forge.{tscn,gd}
│   ├── abyssal-vault/abyssal_vault.{tscn,gd}
│   ├── cinder-rail/cinder_rail.{tscn,gd}
│   ├── rift-blade/rift_blade.{tscn,gd}
│   └── astral-survivor/astral_survivor.{tscn,gd}
├── assets/
│   ├── audio/                       # 26 real QOA-compressed WAV files (21 sfx/ + 5 music/ loops)
│   ├── art/                         # 7 pixel-art tile atlases, parallax skies, loading art, icons
│   ├── sprites/                     # 23 unified 6×1 sheets, state_manifest.json & vfx/ (6 HD animated sheets)
│   └── fonts/                       # Cinzel (700, 900) & Inter (400, 600, 700, 800, 900)
└── docs/screenshots/                # Verified in-game & hub captures
```

---

## Credits & Version
- **Version:** `v1.6.4`
- **Engine:** Godot 4.8 (`GL Compatibility`)
- **Typography:** Cinzel & Inter (Google Fonts)
- **Editor Integration:** Godot MCP Toolkit v1.1.2
