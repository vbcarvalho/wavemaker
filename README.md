# Wavemaker

A surf game where the wave adapts to the player. A director (the *wavemaker*) watches how you ride and shapes each wave so you stay in flow: never bored, never overwhelmed.

Built with **Godot 4.3** (GL Compatibility renderer, so it runs on desktop, iPad and the web).

## Open it

1. Install Godot 4.3 or later from godotengine.org.
2. In Godot, choose **Import**, pick this folder's `project.godot`, then press **Play** (F5).

## Controls

- **Paddle**: while the wave forms, tap quickly (or press Space) when the marker reaches the green zone.
- **Ride**: drag your finger (or mouse) down the face to gain speed and up to climb to the crest.
- **Aerial**: reach the crest at speed and lift your finger (or press E).

## Where things are

- `scripts/main.gd`: game loop, phases (forming, paddle, take-off, ride), steering, camera, HUD
- `scripts/wave.gd`: the wave's shape for gameplay (mirrors the shader)
- `shaders/water.gdshader`: the wave, built on the GPU: face, lip, tube, foam, light through the lip
- `scripts/surfer.gd`: articulated surfer and board, posed every frame
- `scripts/foam.gd`: whitewater, curl explosion and rail spray
- `scripts/creatures.gd`: sharks, orcas, dolphins and rocks (not wired into gameplay yet)

## Status

First playable slice. Next: hazards, the director, goals and combos (ported from the web prototype), then a web build to play on iPad.

## Rendering screenshots without a display

```
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 360x640 -- --shot=/tmp/shot.png --frames=300 --auto=mix
```

`--auto` plays by itself (`mix`, `down`, `crest`, `tube`); `--cam=N` picks a camera preset.
