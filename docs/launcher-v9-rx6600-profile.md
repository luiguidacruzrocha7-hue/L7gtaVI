# VIctory Dev Launcher v9: RX 6600 stability profile

This records the launcher settings applied for the user's 8 GB RX 6600 and
16 GB system memory. It is a **settings reference**, not a complete
`launcher-config.json`: machine-specific executable, data, and cache paths are
intentionally omitted. Do not replace a local launcher config with this file.

## Profile

| Setting | Value | Launcher option |
| --- | ---: | --- |
| Internal render preset | `432p -> 1080p`, CAS 0.75 | `PresetIndex: 2` |
| Console profile | Xbox Series S | `ConsoleProfile: series-s` |
| Maximum texture size | 512 px | `TextureMax: 512` |
| Frame-rate cap | 30 FPS | `FpsMax: 30` |
| Streaming cache | 4 GiB | `StreamCacheGb: 4` |
| Frame generation | Off | `FrameGen: false` |
| Anti-stutter extra mode | Off | `AntiStutterExtra: false` |
| GPU card buffers | 1024 MiB | `CardBuffersMb: 1024` |
| Free-memory pressure threshold | 2048 MiB | `PressureFreeMb: 2048` |
| Wide worker threads | 4 | `WideThreads: 4` |
| On-screen telemetry | On | `ShowPanel: true` |

The lower internal resolution and texture limit trade image sharpness for lower
GPU-memory and rendering pressure. This is a stability-oriented profile; it
does not guarantee a particular frame rate.

## Apply locally

Open the VIctory Dev Launcher v9 and select the matching values in its UI. Keep
the user's game, engine, data, and cache paths local to that computer. The
profile JSON is not an importable full launcher configuration.

Shader translations and pipeline caches are generated for the local GPU and
driver. They are not included here and should not be copied between computers.
No game executable, RPF archive, save, shader cache, or pipeline cache belongs
in this repository.

## Verification status

The settings were saved locally on 2026-11-28. Gameplay was not relaunched to
measure the effect, so the actual frame rate and visual quality remain
unverified.
