# VIctory Dev Launcher v9: RX 6600 visual-balance profile

This records the launcher settings selected for an 8 GB RX 6600 and 16 GB
system memory. It is a **settings reference**, not a complete
`launcher-config.json`: machine-specific executable, data, and cache paths are
intentionally omitted. Do not replace a local launcher config with this file.

## Profile

| Setting | Value | Launcher option |
| --- | ---: | --- |
| Internal render preset | `540p -> 1080p`, CAS 0.65 | `PresetIndex: 0` |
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

The 540p preset raises internal resolution from the previous 432p profile to
reduce visible pixelation. It renders about 56% more pixels than 432p, so it
can cost frame rate. The 512 px texture cap and Series S profile remain in
place to limit memory pressure. This is a visual-balance profile, not a promise
of matching another computer's image or reaching 30 FPS.

## Apply locally

Open the VIctory Dev Launcher v9 and select the matching values in its UI. Keep
the user's game, engine, data, and cache paths local to that computer. The
profile JSON is not an importable full launcher configuration.

Shader translations and pipeline caches are generated for the local GPU and
driver. They are not included here and should not be copied between computers.
No game executable, RPF archive, save, shader cache, or pipeline cache belongs
in this repository.

## Verification status

The launcher UI showed this preset selected on 2026-11-29. Gameplay was not
relaunched to measure the effect, so the actual frame rate and visual quality
remain unverified.
