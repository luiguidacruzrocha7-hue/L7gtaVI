# VIctory Dev Launcher v9 warm-up

The Windows v9 GUI runs these stages before it starts `game_scarlett_master.exe`:

```cmd
victory.exe shaders --jobs 2
victory.exe warm --jobs 2
victory.exe run "<game directory>\game_scarlett_master.exe" --execute --console series-s
```

The launcher stops if either warm-up command fails. Both stages use the same
game and cache directories as the later run. Two workers limit concurrent
shader translations and pipeline builds. The GUI keeps
`VICTORY_PIPELINE_BOOK=1` enabled so runs record the pipelines they create.

`shaders` fills the shader translation cache. `warm` creates host pipeline
states for the pipeline records collected by previous runs. On a first run,
only records already in the cache can be warmed; pipelines the game has not
created yet are recorded during gameplay and become available to a later
warm-up. This reduces compilation work at startup, but does not guarantee a
particular frame rate or resolve rendering paths that the emulator has not
implemented.
