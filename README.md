# Wavemaker

A surf game where the wave adapts to the player. A director (the *wavemaker*) watches how you ride and shapes each wave so you stay in flow: never bored, never overwhelmed.

Built with **Godot 4.3** (GL Compatibility renderer, so it runs on desktop, iPad and the web).

## Play in the browser

https://vbcarvalho.github.io/wavemaker/ (built automatically on every push to `main`, see `.github/workflows/web.yml`).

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
- `scripts/game.gd`: the rules: phases, steering, the chasing foam, hazards, the director, goals, combos, upgrades
- `scripts/hud.gd`: score, goal, combo, announcements, paddling panel, strike button, hazard arrows
- `scripts/creatures.gd`: sharks, orcas, dolphins and rocks

## The director

Every 4 seconds it reads your tension (falls, near misses, aerials, how close the foam is) and decides whether you are bored, in flow or struggling. It then changes *situations*, not just numbers: new hazard types, a set wave, a perfect barrel, a dolphin escort or a spare board. Each wave also gets a goal chosen from what you do least, and your board choices between waves change what it sends at you.

## Status

Playable loop: forming wave, paddle, take-off, ride, hazards, director, goals, combos, upgrades, game over. Next: tuning from real play.

## Rendering screenshots without a display

```
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 360x640 -- --shot=/tmp/shot.png --frames=300 --auto=mix
```

`--auto` plays by itself (`mix`, `down`, `crest`, `tube`, `hazards`); `--cam=N` picks a camera preset.
