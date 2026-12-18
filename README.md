# Port Melbourne: Drive

An open-world driving game built in **Godot 4.7** (GDScript only) set in a 1:1
recreation of **Port Melbourne, Victoria**, generated from real map data:
every street, laneway, building footprint, pier, rail line, park and the
Hobsons Bay shoreline is the real thing, streamed in as you drive.

You play as **Liam**. You can drive anywhere on the map: down Beach Street past
Station Pier, through the Fishermans Bend warehouses, over the West Gate and
Bolte bridge decks, and along the waterfront toward St Kilda. Get out and walk,
rob the `$` shops, dodge or fight the people on the footpaths, and try to lose
the police before they bust you. Boats cruise on the bay.

---

## Why OpenStreetMap and not Google Maps

The brief asked for Google Maps as the world source. Google's Photorealistic 3D
Tiles are only licensed through the Map Tiles API and consumed with a Cesium /
deck.gl web stack and a billed API key; there is no Godot plugin, and the tiles
cannot be shipped inside a Godot project. So the world is built from
**OpenStreetMap** instead: the same real-world geometry (roads, building
footprints, coastline, piers) as vector data, extruded and shaded at runtime.
The result is a real, navigable Port Melbourne with no API key, no network
connection at play time, and no licensing surprises for the game itself.

Map data (c) OpenStreetMap contributors, released under the ODbL 1.0. If you
publish a build, keep that attribution (it is stored in the world file and shown
in `WorldData.attribution`).

---

## Running it

Requirements: Godot **4.7** (the project uses the Mobile renderer, Vulkan/Metal,
which is what Xogot on iPadOS uses).

1. Open the project folder in Godot 4.7 and press **F5** (main scene:
   `scenes/main.tscn`).
2. Or from a terminal:

```bash
godot --path .
```

A headless self-test runs the whole game logic without a renderer - it loads the
world, streams chunks, settles the car on its suspension and drives it:

```bash
godot --headless --path . -- --selftest     # quick checks, quits by itself
godot --headless --path . -- --soak         # 20 s drive with traffic and HUD
```

### Controls

**Driving**

| Action | Keyboard | Controller (Xbox-style) |
| --- | --- | --- |
| Brake / reverse | S or Down | LT |
| Accelerator | W or Up | RT |
| Steer | A / D or Left / Right | Left stick |
| Handbrake | Space | A |
| Weapon wheel (hold) | Tab | LB |
| Shoot (drive-by) | Left mouse | RB |
| Reload | V | X |
| Exit vehicle | F | Y |
| Manual shift down / up | Q / E | D-pad left / right |
| Camera (chase / bonnet / cinema) | C | B |
| Reset to nearest road | R | Pause menu: RESET TO ROAD |
| Time of day (dawn, noon, golden hour, night) | T | D-pad up |
| Headlights | L | D-pad down |
| Weather (rain, clear, overcast, drizzle) | Y | Pause menu (or RAIN on touch) |
| Map (set a waypoint) | N | View / Back |
| Focus mode (slow motion, hold) | - | Hold L3 + R3 together |
| Quick help card | H | Pause menu: HELP |
| Pause menu | Esc or P | Menu / Start |

**On foot**

| Action | Keyboard / mouse | Controller (Xbox-style) |
| --- | --- | --- |
| Move | WASD or arrows | Left stick |
| Look | Mouse | Right stick |
| Sprint (toggle) | Shift | L3 (press left stick) |
| Jump | Space | A |
| Cover (toggle, crouch) | C | R3 (press right stick) |
| Focus mode (slow motion, hold) | - | Hold L3 + R3 together |
| Aim | Right mouse | LT |
| Shoot | Left mouse | RT |
| Weapon wheel (hold) | Tab | RB |
| Reload | V | B |
| Combat (melee) | X | X |
| Get in vehicle / take item / rob | F | Y |
| Phone | M | D-pad up |
| Change weapon | Z / B | D-pad left / right |
| Map (set a waypoint) | N | View / Back |
| Quick help card | H | Pause menu: HELP |
| Pause menu | Esc or P | Menu / Start |

The pause menu has Resume, Map, Camera, Time of Day, Weather, Reset to Road,
Help and Quit. Camera and Reset are only shown while driving. **Help** opens a
help page inside the pause menu (all controls, map, focus, police and Liam);
press Back or B / Esc to go back to the main pause buttons.

**Map (View / Back or N):** opens a full-screen street map. Click or tap
anywhere to set a waypoint, drag to pan, mouse wheel or LB / RB to zoom. With a
controller, move the right-stick cursor and press A to set the waypoint, X to
clear it, Y to centre on Liam. The waypoint is a red pin on the map and on the
minimap, with a dotted line and the distance on the HUD. The map also shows
robbery shops (`$`) and flashing police cars.

**Focus mode:** hold L3 and R3 down together (or hold the FOCUS touch button).
Time and movement slow to 55 % while you hold them. Let go to go back to normal.

On iPad/Xogot two on-screen button maps appear automatically. The driving map
has steering, GAS (RT), BRAKE (LT), HANDBRAKE (A), FOCUS (hold), WHEEL (LB),
FIRE (RB), RELOAD (X), EXIT (Y) and a top row (MENU, MAP, CAM, RAIN, RESET,
LIGHTS). The walking map has a move pad, AIM (LT), FIRE (RT), JUMP (A),
SPRINT (L3), COVER (R3), FOCUS (hold), WHEEL (RB), RELOAD (B), COMBAT (X),
USE (Y), PHONE (D-pad up) and a top row (MENU, MAP, HELP); drag on empty screen
space to look around. Pair a Bluetooth controller in iPad Settings, then press a
button after the game opens so the game can find it.

---

## What is in the box

- **Streamed city** - 256 m chunks built from the baked map, loaded in a
  1.5 km radius and unloaded behind you. Roads are clipped per chunk so there are
  no seams and no duplicated geometry. Nearby chunks also get building
  colliders (oriented boxes generated from the footprints).
- **Roads** - real OSM ways with class, width and surface: motorway through
  laneway, asphalt / concrete / gravel, lane markings generated in the shader
  from road width, tyre-wear tracks, wet patches and puddles.
- **Buildings** - 17,000 footprints extruded with parapets, a procedural facade
  shader (window grid by floor height, shopfront glazing, roof gravel/metal) and
  windows that light up after dark.
- **Bridges** - OSM `bridge=yes` ways get a raised deck with ramps so the West
  Gate and Bolte bridges are drivable rather than painted on.
- **Harbour** - the Port Phillip Bay and inland lakes are rasterised into a
  signed-distance shoreline baked from the real water relation. The water shader
  turns that distance field into a smooth coast with foam, animated ripples and
  depth-based colour.
- **Car** - a procedurally modelled coupe (lofted body, glazed cabin, lights,
  wing, spoked wheels with brake discs and calipers, working brake and reverse
  lamps) on a full custom vehicle simulation: four-strut suspension with
  progressive springs, bump stops, bump/rebound dampers and anti-roll bars;
  slip-angle / slip-ratio tyres with load sensitivity, weight transfer and a
  combined grip circle; ABS and traction control; a torque-curve engine,
  six-speed automatic with manual override (Q/E, D-pad left/right), engine
  braking, torque-converter creep and auto reverse; speed-sensitive Ackermann steering,
  downforce, drag, rolling resistance and handbrake drifts. Grass, gravel and
  wet roads have less grip, standing water can aquaplane the tyres, and the bay
  will swallow you.
- **Liam (on foot)** - press Y to get out of Liam's car and walk Port Melbourne
  in third person. Walk, toggle sprint (L3), jump (A) and take cover (R3). A
  pistol and an SMG can be aimed (LT), fired (RT), reloaded, picked from the
  weapon wheel (hold RB) and swung in melee (X). Y gets back in the car, robs a
  shop or takes ammo and cash pickups near the start, and RB also fires from the
  car window while driving. Liam's name, health bar and state (DRIVING / ON
  FOOT / FOCUS / HURT) are top left; his health slowly recovers after 5 s.
- **People** - 16 civilians walk the footpaths beside local streets (never in
  the middle of the road), follow the street graph, step aside for Liam on foot,
  dodge a car that is about to hit them, flee from gunfire and may fight back
  (chase and punch) if shot or punched. Run one over and you get a crime.
- **Cops and wanted stars (1-5)** - shooting, hitting people, gunfire in public
  and robberies raise the wanted level, shown as gold stars top right. Police
  cars spawn on the streets nearest to you, drive up with flashing red / blue
  light bars, close in and pull up beside you. On foot, officers get out and
  shoot; in a car, stay still next to them for about 2.6 s and you are busted
  (fine, back to the road, stars cleared). Stars fade one by one when you get
  more than 85 m away from every police car for long enough. Being knocked out
  costs a medical bill and clears the stars.
- **Robberies** - four shops near the start (Corner store $450, Bottle shop $650,
  Fish and chips $800, Servo $1000) sit on footpaths, marked by a glowing pad, a
  `ROB $...` sign and a `$` marker on the map. Stand on the pad on foot and press
  Y to rob it: you get the cash and two wanted stars, and nearby people flee.
- **Traffic** - ambient cars cruise the actual street graph, turn at real
  junctions and respect one-way tags. Every car has a visible driver (right-hand
  drive) and often a passenger. Traffic brakes and swerves to the side of the
  road to dodge Liam's car when he drives at it.
- **Boats** - nine boats (speedboats, yachts, sailboats, a ferry, a cargo ship
  and a tug) cruise and bob on the bay south of Port Melbourne, turn away from
  the shore and piers, stay on water and leave a wake.
- **Map** - full-screen map with water, parks, piers, the real street network
  with road names, shops, police, Liam's marker, a free cursor and waypoints.
- **Weather** - rain, drizzle, overcast and clear skies. Rain adds camera-following
  streaks, thicker grey fog, darker light, wet-road puddles, a procedural rain
  sound and less tyre grip on wet asphalt.
- **Atmosphere** - procedural sky (sun, halo, drifting fBm clouds, stars), a
  full day/night cycle, fog, ACES tonemapping, glow, and a speed-reactive
  post pass with radial blur and chromatic aberration.
- **HUD** - analogue speedo with rev ring and gear badge while driving, Liam's
  name and health card, wanted stars, waypoint distance, weapon and ammo
  readout, cash, interaction prompts, aiming crosshair, live minimap drawn from
  the same road data (follows you on foot too) with the waypoint pin, street
  name, clock, help card, phone, weapon wheel and pause menu with help page.
- **Audio** - engine, tyre squeal and wind are synthesised at runtime with
  `AudioStreamGenerator`, so there are no audio assets to ship.

## Project layout

```
scripts/core/game.gd          bootstrap: environment, world, car, HUD, self-test
scripts/world/world_data.gd   autoload: parses the map, spatial + traffic-graph queries
scripts/world/chunk_builder.gd merged geometry per chunk (roads, buildings, piers...)
scripts/world/chunk_manager.gd streaming + collider lifecycle
scripts/world/weather_effects.gd  camera-following rain and wet-grip link
scripts/vehicle/car.gd        vehicle simulation
scripts/vehicle/car_mesh.gd   procedural hero car
scripts/vehicle/car_camera.gd chase / bonnet / cinematic cameras
scripts/vehicle/car_audio.gd  procedural engine and tyre audio
scripts/vehicle/traffic_manager.gd ambient traffic on the OSM street graph
scripts/player/player.gd      on-foot movement, camera, weapons, pickups
scripts/player/player_mesh.gd procedural on-foot character
scripts/player/weapon_def.gd  pistol and SMG data
scripts/people/pedestrian_manager.gd  civilians and cops on foot
scripts/people/ped_mesh.gd    procedural pedestrian / officer
scripts/people/police_manager.gd  wanted 1-5 response, police cars, busting
scripts/world/boat_manager.gd ambient boats on the bay
scripts/core/robbery_manager.gd  four robbery shops on footpaths
scripts/ui/map_screen.gd      full-screen map and waypoints
scripts/ui/player_status.gd   LIAM health / state card
scripts/ui/wanted_stars.gd    wanted stars 1-5
scripts/ui/                   HUD, speedometer, minimap, crosshair, touch maps,
                              weapon wheel, phone, pause menu with help page
shaders/                      sky, asphalt, building, ground, water, post
world/port_melbourne.json     baked map (3 MB)   world/water_distance.png
tools/convert_osm.py          OSM -> game world converter
tools/fetch_world.sh          refetch the map from Overpass and rebuild
```

## Rebuilding the map

```bash
./tools/fetch_world.sh
```

This refetches the Port Melbourne extract and the Port Phillip Bay relation and
rewrites `world/port_melbourne.json` plus the shoreline distance texture. To
retarget the game to another suburb, change `BBOX` in the script and the
projection origin (`LAT0` / `LON0`) in `tools/convert_osm.py`.

## Performance notes

Tuning lives at the top of `scripts/world/chunk_manager.gd`:
`BUILD_RADIUS`, `UNLOAD_RADIUS`, `COLLIDER_RADIUS` and
`MAX_BUILDS_PER_FRAME`. On an iPad, lowering `BUILD_RADIUS` to ~900 m and the
shadow split distance in `scripts/core/game.gd` keeps the frame rate up. The
renderer is the Mobile one; MSAA 2x is on, glow and depth fog are enabled and
volumetric effects are not used.
