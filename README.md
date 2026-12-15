# Wavemaker

A surf game where the wave adapts to the player. A director (the *wavemaker*) watches how you ride and shapes each wave so you stay in flow: never bored, never overwhelmed.

Built with **Godot 4.3** (GL Compatibility renderer, so it runs on desktop, Android, iPad and the web — native `1280×720` Sensor Landscape with automatic portrait fallback on mobile web).

## Play in the browser or on Android

- **Web**: https://vbcarvalho.github.io/wavemaker/ (built automatically on every push to `main`, see `.github/workflows/web.yml`).
- **Android APK**: https://github.com/vbcarvalho/wavemaker/releases/download/android-latest/wavemaker.apk (signed `arm64-v8a` + `armeabi-v7a` Sensor Landscape APK built automatically on every push to `main`, see `.github/workflows/android.yml`).

## Open it

1. Install Godot 4.3 or later from godotengine.org.
2. In Godot, choose **Import**, pick this folder's `project.godot`, then press **Play** (F5).

## How it plays

Three iconic tour stops — **Pipeline (Hawaii)**, a fast hollow tropical reef break; **Supertubos (Peniche, Portugal)**, *"European Pipeline"*, throwing ultra-hollow dredging sandbar cylinders (`exp = 5.15`, `+15%` barrel scoring bonus) toward the Molhe Leste breakwater with Ilha das Berlengas on the horizon; and **Nazaré (Praia do Norte, Portugal)**, a towering `22 m` big-wave ramp escaping away from the Promontório do Sítio, rocks & Red Lighthouse with a peak take-off and a long, high-speed diagonal descent (**Drop gigante**) — each playable in **Modo Circuito Puro** (100% pure realistic surfing, set waves, hollow sections & lineup priority) or **Modo Arcade** (wild ocean with sharks, orcas & strikes), running **Ronda 1 → Ronda 2 → Meias-finais → Final**. Customise your surfer (name, male/female model, sculpted 3D hair, boardshorts or bikini colour, and surfboard) live in 3D before paddling out. Each heat has 3 waves against two rivals; your two best scores count, like pro surfing. Finish in the top two to advance, win the final to be champion. Each heat also has a **mission** picked by the director from what you do least (+1.0 on the heat total).

Each wave is judged by five judges (highest and lowest dropped) from the manoeuvres you did: variety, difficulty and chaining raise the score; repeating the same move pays less; falls and interference cost points.

## Controls

- **Paddle**: while the wave forms, tap quickly when the marker reaches the green zone (Space on a keyboard).
- **Ride**: drag down the face to gain speed, up to climb (`↑`/`↓` or `W`/`S`; `→`/`D` projects down the line).
- **Bottom turn**: turn up at the bottom. **Cutback**: turn back down mid-face at speed. **Batida**: snap down right at the lip. **Floater**: plane along the crest for a beat, then drop back down. **Tube**: hold high on the wall (or press `←`/`A` / pull back) to drag your hand, stall into the barrel, and drop down before it closes.
- **Aerial**: climb with speed and tap **Aéreo** (or drag across **Aéreo** for a **360**!), or let go near the crest / flick sideways (`E` or `Shift` for Aerial, `R` or `Ctrl` for 360 on a keyboard).
- **Strike** (**Golpe** button, quick tap, or `Space`): kick sharks and orcas, or shove other surfers out of your way. Multi-touch lets your left thumb keep steering while your right thumb triggers **Aéreo** or **Golpe**, with tactile haptic pulses on mobile.
- **Pause, Camera & Audio**: `P` or `Esc` (or top HUD button) pauses the wave; `C` or `V` (or top `CÂM` HUD button) toggles between **Auto Director** (which cuts to GoPro POV inside deep barrels and tube replays) and full-wave **1st-person GoPro POV**; `M` (or top HUD button) toggles mute.

## The director's camera

The director also directs the camera: side shot while riding, close for the take-off, external barrel entry followed by a **1st-person GoPro POV** deep inside the green room (showing your surfboard nose skimming underneath the curling lip), low for aerials, slow motion on kicks and pushes, now and then a drone shot — plus an anytime **POV** toggle to surf entire waves in first person, complete with visible **3D first-person paddling arms, water splashes & pop-up hands on the rails**, a live **Wave-Proximity Radar**, peripheral 3D whitewater mist overtaking your shoulders, and hydro-turbulence shake as the chasing foam closes in. After each wave it replays your best manoeuvre.

## Where things are

- `scripts/main.gd`: game loop, phases (forming, paddle, take-off, ride), steering, camera, HUD
- `scripts/wave.gd`: the wave's shape for gameplay (mirrors the shader)
- `shaders/water.gdshader`: the wave, built on the GPU: dual-scale face ripples, sun-glitter diamonds, cellular sea-foam lace, shallow trough caustics, subsurface lip glow & luminous emerald barrel interior
- `scripts/surfer.gd`: articulated surfer and glossy epoxy board with 3D thruster tri-fins, posed every frame
- `scripts/foam.gd`: textured volumetric sea-foam tufts, droplet rail spray, offshore crest plumes and barrel spit
- `scripts/game.gd`: the rules: tour and heats, judging, manoeuvres, missions, phases, steering, the chasing foam, hazards, the director, reputation
- `scripts/hud.gd`: score, goal, combo, announcements, paddling panel, strike button, hazard arrows
- `scripts/creatures.gd`: sharks, orcas and dolphins
- `scripts/human.gd`: real human models posed every frame with inverse kinematics, sculpted 3D hair, customizable boardshorts (male) and surf bikini (female)
- `scripts/sound.gd`: procedural ocean, chasing-foam spatial audio, barrel low-pass filter and arcade SFX
- `scripts/scenery.gd`: Pipeline (Ehukai bay, Koolau ridges, coconut palms), Supertubos (Medão Grande dunes & wooden boardwalks, Molhe Leste & green beacon, Ilha das Berlengas), and Nazaré (Promontório do Sítio, sea rocks, Forte & Red Lighthouse + Praia do Norte dunes)
- `assets/surfer`, `assets/surfer_f`: Quaternius Universal Base Characters (CC0), WebP + mipmaps optimized for WebGL

## The director

Every 4 seconds it reads your tension (falls, near misses, aerials, how close the foam is) and decides whether you are bored, in flow or struggling. It then changes *situations*, not just numbers: new hazard types, a set wave, a perfect barrel, a dolphin escort or a spare board. Each wave also gets a goal chosen from what you do least, and your board choices between waves change what it sends at you.

## Status

Playable tour: heats, judges, manoeuvres, missions, director with camera shots and replays, kicks, pushes and wipeouts. Next: tuning from real play.

## Rendering screenshots without a display

```
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 360x640 -- --shot=/tmp/shot.png --frames=300 --auto=mix
```

`--auto` plays by itself (`mix`, `down`, `crest`, `floater`, `tube`, `air`, `golpe`, `push`, `judge`, `wipe`, `hazards`); `--when=` picks the moment (`golpe:0.5`, `replay:60`, `judges:0`…); `--cam=N` picks a camera preset.
