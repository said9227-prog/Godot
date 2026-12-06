# Audio

All sound content lives in `assets/audio/` (imported as `AudioStreamWAV`) and is played
through the pooled `AudioManager` autoload.

```
assets/audio/
├── sfx/        weapon fire (per class), bolt cycle, reload out/in, dry fire,
│               impact (flesh/metal/concrete/wood), bullet whizz, footsteps,
│               player hit, heartbeat, enemy alert/pain/death
├── ui/         click, hover, back, error, xp gain, achievement,
│               mission success / failure stings
├── ambience/   looping wind / forest / desert / city / sea beds
└── music/      looping menu and combat themes
```

41 files, 5.2 MB total, 22 050 Hz 16-bit mono — deliberately small so the APK stays
lightweight on 6 GB phones.

Looping beds are marked `LOOP_FORWARD` at load time by `AudioManager._stream(path, true)`,
so the WAV import settings do not need to be edited by hand.

Every stream is listed in `scripts/autoload/AudioManager.gd` (`SFX`, `MUSIC`,
`AMBIENCE` dictionaries); the validation suite fails if any referenced path is missing.
