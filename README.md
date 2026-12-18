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
| Map (move, set a waypoint) | N | View / Back |
| In the map: pan / cursor / waypoint / zoom | Drag, click, wheel | Left stick pan, right stick cursor, A waypoint, LB / RB zoom |
| Close map | N or Backspace | B |
| Graphics quality Low / High | Pause menu: QUALITY | Pause menu: QUALITY (or GFX on touch) |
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
| Get in vehicle / take item / rob / enter home | F | Y |
| Talk (hold Aim, then press Use) / next line | Hold RMB + F | Hold LT + Y |
| End chat | - | B |
| Drink a Zombik | G | touch: ZOMBIK |
| Phone | M | D-pad up |
| Change weapon | Z / B | D-pad left / right |
| Map (move, set a waypoint) | N | View / Back |
| In the map: pan / cursor / waypoint / zoom | Drag, click, wheel | Left stick pan, right stick cursor, A waypoint, LB / RB zoom |
| Close map | N or Backspace | B |
| Steal a car / police car (stand beside it) | F | Y |
| Tow a flooded car back to the road | R | Pause menu: RESET TO ROAD |
| Graphics quality Low / High | Pause menu: QUALITY | Pause menu: QUALITY (or GFX on touch) |
| Quick help card | H | Pause menu: HELP |
| Pause menu | Esc or P | Menu / Start |

The pause menu has Resume, Map, Camera, Time of Day, Weather, Quality
(Low / High), Reset to Road, Help and Quit. Camera and Reset are only shown
while driving; RESET TO ROAD also appears on foot when the car is flooded or
in the water, to tow it back. **Help** opens a
help page inside the pause menu (all controls, map, focus, police and Liam);
press Back or B / Esc to go back to the main pause buttons.

**Map (View / Back or N):** opens a full-screen street map. Click or tap
anywhere to set a waypoint, drag to pan, mouse wheel to zoom. With a
controller, push the **left stick** to move around the map, move the **right
stick** to steer the cursor (it scrolls the map when it reaches the edge) and
press **A** to set the waypoint there. **LB / RB** zoom, **X** clears the
waypoint, **Y** centres on Liam and **B** closes the map. The view can pan
across the whole map, from Port Melbourne to Albert Park Lake. The waypoint is a red pin on the map and on the
minimap, with a dotted line and the distance on the HUD. The map also shows
robbery shops (`$`), supermarkets (`Z`), gun shops (`G`), Liam's house (`H`)
and flashing police cars. Press **B** (or **N** / **Backspace**) to close it.

**Focus mode:** hold L3 and R3 down together (or hold the FOCUS touch button).
Time and movement slow to 55 % while you hold them. Let go to go back to normal.

**Weapon wheel (hold RB / Tab):** GTA-style ring of 8 slots: Unarmed, Melee,
Pistol, SMG, Shotgun, Rifle, Heavy and Thrown. Pick with the right stick or a
click and release the button to equip. Time slows to 28 % while the wheel is
open, and Liam's health bar sits under it. **Unarmed** means no gun in hand.
Slots you do not own yet are dimmed. D-pad left / right cycles Unarmed and the
guns you own. The on-screen help card is hidden at startup; press H or open the
pause menu to read it.

On iPad/Xogot two on-screen button maps appear automatically. The driving map
has steering, GAS (RT), BRAKE (LT), HANDBRAKE (A), FOCUS (hold), WHEEL (LB),
FIRE (RB), RELOAD (X), EXIT (Y) and a top row (MENU, MAP, CAM, RAIN, RESET,
LIGHTS). The walking map has a move pad, AIM (LT), FIRE (RT), JUMP (A),
SPRINT (L3), COVER (R3), FOCUS (hold), WHEEL (RB), RELOAD (B), COMBAT (X),
USE (Y), PHONE (D-pad up), ZOMBIK (G) and a top row (MENU, MAP, HELP, GFX); the driving
row also has GFX; drag on empty screen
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
  braking, torque-converter creep and auto reverse; speed-sensitive Ackermann steering
  with smoothed turn-in and quick self-centring, downforce, drag, rolling
  resistance and handbrake drifts. The handling tune uses a low centre of
  gravity, stiffer front and rear anti-roll bars for flatter cornering, a
  little more tyre grip, stronger brakes, a fuller low-end torque curve and
  quicker manual/automatic gear shifts. Grass, gravel and wet roads have less grip, standing water can
  aquaplane the tyres, and the bay will swallow you.
- **Liam (on foot)** - press Y to get out of Liam's car and walk Port Melbourne
  in third person. Walk, toggle sprint (L3), jump (A) and take cover (R3). A
  pistol, SMG, shotgun and rifle can be aimed (LT), fired (RT), reloaded,
  picked from the 8-slot GTA-style weapon wheel (hold RB; the wheel shows his
  health bar) and swung in melee (X). An Unarmed slot leaves Liam with no gun
  in hand (RT throws a punch). Y gets back in the car, robs a shop, enters his
  house or takes pickups near the start, and RB also fires from the car window
  while driving. Liam's name, health bar and state (DRIVING / ON FOOT / FOCUS /
  HURT) are top left; his health slowly recovers after 5 s.
- **Dying and waking up** - when Liam's health hits zero he plays a dying
  animation, the screen fades to a dark red WASTED overlay with a medical bill
  (up to $100), and after three seconds he wakes up outside his house on
  Cruikshank St with full health and no wanted stars.
- **Shops and Zombik** - two supermarkets (Garden City Market and Cruikshank
  Corner Store) sell Zombik energy drink ($6, 4-pack $20, restores 35 HP and
  gives a speed boost; drink with G or the ZOMBIK touch button) and hot meat
  pies ($5, +25 HP). Two gun shops (Cruikshank Firearms and Port Gun & Ammo)
  sell a pump shotgun ($1200), a rifle ($2500) and ammo. Walk up to the glowing
  pad and press Y to open the shop menu; buy with A / click, close with B /
  Esc. Supermarkets are marked `Z` and gun shops `G` on the map and minimap.
- **139 Cruikshank St** - Liam's two-storey brick townhouse sits on its real
  OpenStreetMap footprint (the baked building is replaced at runtime), with a
  front yard, fence, porch and bins. The front door opens with Y into a small
  furnished interior (living room, kitchen, bedroom, lights and colliders);
  walking into it heals Liam and the city keeps streaming around the house.
  Leave through the door to step back onto Cruikshank St. The house is marked
  `H` on the map. The facade is an assumed Port Melbourne townhouse style,
  because no public photos or plans of the real house were available.
- **Talking (LT + Y)** - hold LT (or right mouse) near a pedestrian to see
  `Y Talk to <name>`, then press Y to chat. Y advances the dialogue and B ends it.
- **Water and a flooded engine** - driving into the bay or Albert Park Lake
  drags the car to a stop, then floods the engine: it loses power, the lights
  go out and a toast says `ENGINE FLOODED! Press Y to get out`. Liam must get
  out; the car stays in the water until he presses R (or Pause > RESET TO ROAD
  on foot) to tow it back to the nearest road.
- **Doors and getting out** - Liam's car has a working right-hand driver door.
  It swings open when he gets out, he ducks out with a short step-out pose, and
  the door shuts again after a moment.
- **Stealing cars** - walk up to any traffic car on the road (or a police car
  that has stopped beside you) on foot, see `Y Steal car`, and press Y. The
  driveable car takes over its paint, heading and spot, and Liam drives away
  in it. Stealing adds a little heat so police only react if it adds up.
- **People** - 16 civilians walk the footpaths beside local streets (never in
  the middle of the road), follow the street graph, step aside for Liam on foot,
  dodge a car that is about to hit them, flee from gunfire and may fight back
  (chase and punch) if shot or punched. Run one over and you get a crime. Hold
  LT near a walker and press Y to talk. Each ped is now 5 merged mesh parts.
- **Cops and wanted stars (1-5)** - crimes add heat points (10 per old star:
  shooting, hitting people, gunfire in public; a robbery adds 22), and stars
  appear only when heat passes 12 / 32 / 56 / 80 / 104, shown top right.
  Police do not appear instantly: the first dispatch takes 4.5 s + 1 s per
  star, then more time to drive in from 140-280 m away. Cars have colliders,
  flashing red / blue light bars and a siren, and chase only while they can
  see Liam (`SIGHT_RANGE 88 m`, or 13 m close up); otherwise they drive to the
  last place they saw him and search. Hide out of sight for 4 s and you start
  losing a star every 3.5 s until the heat is gone. On foot, officers get out
  and shoot; in a car, stay still next to them for about 2.6 s and you are
  busted (fine, back to the road, stars cleared).
- **Robberies** - four shops near the start (Corner store $450, Bottle shop $650,
  Fish and chips $800, Servo $1000) sit on footpaths, marked by a glowing pad, a
  `ROB $...` sign and a `$` marker on the map. Stand on the pad on foot and press
  Y to rob it: you get the cash and two wanted stars, and nearby people flee.
- **Traffic** - ambient cars cruise the actual street graph, turn at real
  junctions and respect one-way tags. Every car has a visible driver (right-hand
  drive) and often a passenger. Traffic brakes and swerves to the side of the
  road to dodge Liam's car. Hit a car hard and it gets shoved and spun sideways,
  is stunned for a moment, then rejoins the nearest road. Hard crashes play a
  crunch sound, shake the camera, add damage to Liam's car and cut its engine
  power until it is reset. Any of these cars can be stolen on foot.
- **Boats** - nine boats (speedboats, yachts, sailboats, a ferry, a cargo ship
  and a tug) cruise and bob on the bay south of Port Melbourne, turn away from
  the shore and piers, stay on water and leave a wake.
- **Map** - full-screen map with water, parks, piers, the real street network
  with road names, shops, police, Liam's marker, a free cursor and waypoints.
  The world now reaches east past Albert Park: you can drive the streets
  around Albert Park Lake (Lakeside Drive, Aughtie Drive, Albert Road, Queens
  Road, Canterbury Road) and lap the Grand Prix circuit roads. The lake itself
  is in the water mask, so you cannot drive on it.
- **Beach and shoreline** - the ground shader paints a sandy beach band along
  the baked shoreline (dry sand fading to wet sand at the water) and the water
  shader blurs the shoreline distance so the waterline is soft instead of a
  hard line. The sea now continues to the horizon.
- **FPS counter and graphics quality** - top left under the street name and
  waypoint shows `FPS 60 · HIGH` (green, amber under 50, red under 28). Pause
  menu > QUALITY or the GFX touch button switches **Low** (shadows off, glow
  off, 82 % 3D render scale, shorter view distance and fewer colliders, 8
  traffic cars, lighter rain, speed post pass off) and **High** (full shadows,
  glow, view, 14 cars). The setting is saved in `user://port_melbourne.cfg`.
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
  name, clock, phone, weapon wheel with health bar, shop menu, dialogue panel,
  WASTED death overlay and pause menu with help page. The help card is hidden
  until you press H. The minimap, status card, stars and speedo redraw only
  when needed instead of every frame.
- **Audio** - engine, tyre squeal and wind are synthesised at runtime with
  `AudioStreamGenerator`, so there are no audio assets to ship.

## Project layout

```
scripts/core/game.gd          bootstrap: environment, world, car, HUD, self-test
scripts/core/mesh_kit.gd      merges coloured primitives into one vertex-coloured mesh
scripts/core/sfx.gd           procedural sound effects (crash, guns, door, siren...)
scripts/core/shop_manager.gd  supermarkets and gun shops
scripts/world/home_manager.gd 139 Cruikshank St exterior + interior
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
scripts/player/weapon_def.gd  unarmed, melee, pistol, SMG, shotgun, rifle data
scripts/people/pedestrian_manager.gd  civilians and cops on foot
scripts/people/ped_mesh.gd    procedural pedestrian / officer
scripts/people/police_manager.gd  wanted 1-5 response, police cars, busting
scripts/world/boat_manager.gd ambient boats on the bay
scripts/core/robbery_manager.gd  four robbery shops on footpaths
scripts/ui/map_screen.gd      full-screen map and waypoints
scripts/ui/player_status.gd   LIAM health / state card
scripts/ui/wanted_stars.gd    wanted stars 1-5
scripts/ui/                   HUD, speedometer, minimap, crosshair, touch maps,
                              weapon wheel, phone, pause menu, shop UI, death overlay
shaders/                      sky, asphalt, building, ground, water, post
world/port_melbourne.json     baked map (7 MB: Port Melbourne + Albert Park)
                              world/water_distance.png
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
`BUILD_RADIUS` (1280 m High / 880 m Low), `UNLOAD_RADIUS` (1700 m / 1260 m),
`COLLIDER_RADIUS` (540 m / 380 m) and `MAX_BUILDS_PER_FRAME` (1).
The in-game **QUALITY: HIGH / LOW** option (pause menu or GFX touch button)
switches all of this at runtime, together with shadows, glow, 3D render scale
(100 % / 82 %), rain particles and the traffic car count (14 / 8). Check the
on-screen FPS counter to pick the level that suits the iPad. The renderer is the Mobile one with MSAA off,
glow and depth fog on, and no volumetric effects. For speed: traffic cars,
police cars, boats, Liam's house and shops are each merged into one
vertex-coloured mesh per object (`MeshKit`); pedestrians use 5 merged parts
with limb shadows off; the minimap only redraws when Liam moves or turns; and
the status card, stars and speedo redraw at 10-40 Hz instead of every frame.
If an iPad still struggles, lower `BUILD_RADIUS` to ~900 m and the shadow
split distance in `scripts/core/game.gd`.
