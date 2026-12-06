# Validation report — QANAS PRO

Executed with the official **Godot 4.5.1** headless Linux binary
(`4.5.1.stable.official.f62fdbde1`), on the packaged project.

```bash
godot --headless --path . --import
godot --headless --path . res://tests/TestRunner.tscn --quit-after 900
```

## Result

```
RESULT: 41 checks, 0 failures
STATUS: PASSED
```

Full transcript: `../build-logs/ci-tests.log`, machine-written summary:
`../build-logs/test-report.log`.

## Coverage

| Area | Checks |
|---|---|
| GDScript parse | 35 script files loaded/compiled without errors |
| Data resources | 15 missions, 6 weapons, 8 environments, 4 weapon classes, continuous mission order, Arabic content present |
| 3D assets | 37 GLB models present, all resolve, all instantiate with real meshes |
| Textures | 16 PNG materials, every environment ground texture resolves |
| Audio | all 38 SFX/music/ambience entries resolve, gunshot has real sample data |
| Scenes | 21 scenes load + instantiate, main scene set, HUD node contract complete |
| Player/weapons | camera rig, viewmodel from GLB, firing decrements ammo, scope zooms FOV < 30°, reload starts, stances, damage |
| Enemy AI | spawns with full health, PATROL state, NavigationAgent3D present, lethal headshot kills |
| Save system | write → mutate → load restores XP/credits/unlocks/records/stars; settings persist |
| Achievements | 10 definitions valid, unlock evaluated from stats |
| Level integration | full city level built: >20 props, player spawned, navmesh assigned, 6 enemies, mission running, environment configured |

## Additional smoke runs

| Run | Exit | Script errors |
|---|---|---|
| Boot → MainMenu (`--quit-after 400`) | 0 | none (`build-logs/boot-smoke.log`) |
| Forest level runtime (`--quit-after 700`) | 0 | none (`build-logs/level-forest-smoke.log`) |
| LevelCity full build (inside suite) | 0 | none |

Shutdown messages such as `resources still in use at exit` are emitted because the
headless runs quit while the scene tree is still alive; they are not gameplay errors.

## Not covered here

The APK export is executed by GitHub Actions (JDK 17 + Android SDK + export
templates are installed there), not in this environment — see
`../android/README.md`. No APK is claimed to exist until that job succeeds.
