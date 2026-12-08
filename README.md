# Wavemaker

A surf game where the wave adapts to the player. A director (the *wavemaker*) watches how you ride and shapes each wave so you stay in flow: never bored, never overwhelmed.

Built with **Godot 4.3** (GL Compatibility renderer, so it runs on desktop, iPad and the web).

## Play in the browser

https://vbcarvalho.github.io/wavemaker/ (built automatically on every push to `main`, see `.github/workflows/web.yml`).

## Open it

1. Install Godot 4.3 or later from godotengine.org.
2. In Godot, choose **Import**, pick this folder's `project.godot`, then press **Play** (F5).

## How it plays

A tour at Pipeline: **Ronda 1 → Ronda 2 → Meias-finais → Final**. Each heat has 3 waves against two rivals; your two best scores count, like pro surfing. Finish in the top two to advance, win the final to be champion. Each heat also has a **mission** picked by the director from what you do least (+1.0 on the heat total).

Each wave is judged by five judges (highest and lowest dropped) from the manoeuvres you did: variety, difficulty and chaining raise the score; repeating the same move pays less; falls and interference cost points.

## Controls

- **Paddle**: while the wave forms, tap quickly when the marker reaches the green zone (Space on a keyboard).
- **Ride**: drag down the face to gain speed, up to climb.
- **Bottom turn**: turn up hard at the bottom. **Cutback**: turn back down mid-face at speed. **Batida**: turn down right at the lip. **Floater**: ride over a closing section near the crest. **Tube**: stay by the wall when the foam is close.
- **Aerial**: let go near the crest (E). Flick sideways as you let go for a **360** (R).
- **Strike** (quick tap or the button): kick sharks and orcas, or shove other surfers out of your way. The judges and the locals notice.

## The director's camera

The director also directs the camera: side shot while riding, close for the take-off, inside the barrel in the tube, low for aerials, slow motion on kicks and pushes, now and then a drone shot. After each wave it replays your best manoeuvre.

## Where things are

- `scripts/main.gd`: game loop, phases (forming, paddle, take-off, ride), steering, camera, HUD
- `scripts/wave.gd`: the wave's shape for gameplay (mirrors the shader)
- `shaders/water.gdshader`: the wave, built on the GPU: face, lip, tube, foam, light through the lip
- `scripts/surfer.gd`: articulated surfer and board, posed every frame
- `scripts/foam.gd`: whitewater, curl explosion and rail spray
- `scripts/game.gd`: the rules: tour and heats, judging, manoeuvres, missions, phases, steering, the chasing foam, hazards, the director, reputation
- `scripts/hud.gd`: score, goal, combo, announcements, paddling panel, strike button, hazard arrows
- `scripts/creatures.gd`: sharks, orcas and dolphins
- `scripts/human.gd`: real human models posed every frame with inverse kinematics
- `assets/surfer`, `assets/surfer_f`: Quaternius Universal Base Characters (CC0), textures scaled to 1024 px

## The director

Every 4 seconds it reads your tension (falls, near misses, aerials, how close the foam is) and decides whether you are bored, in flow or struggling. It then changes *situations*, not just numbers: new hazard types, a set wave, a perfect barrel, a dolphin escort or a spare board. Each wave also gets a goal chosen from what you do least, and your board choices between waves change what it sends at you.

## Status

Playable tour: heats, judges, manoeuvres, missions, director with camera shots and replays, kicks, pushes and wipeouts. Next: tuning from real play.

## Rendering screenshots without a display

```
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 360x640 -- --shot=/tmp/shot.png --frames=300 --auto=mix
```

`--auto` plays by itself (`mix`, `down`, `crest`, `tube`, `air`, `golpe`, `push`, `judge`, `wipe`, `hazards`); `--when=` picks the moment (`golpe:0.5`, `replay:60`, `judges:0`…); `--cam=N` picks a camera preset.
