# Port Melbourne: Drive

An open-world driving game built in **Godot 4.7** (GDScript only) set in a 1:1
recreation of **Port Melbourne, Victoria**, generated from real map data:
every street, laneway, footpath, building footprint, fence, wall, hedge,
pier, rail line, park and the Hobsons Bay shoreline is the real thing,
streamed in as you drive. The real
OpenStreetMap tags drive the look too: building heights and storey counts,
wall colours, roof finishes, roof shapes, materials and the names of real
places (pubs, cafes, shops, schools, the town hall, churches, tram stops,
parks, piers and named buildings). Where a tag is missing, the game uses
stylised defaults.

You play as **Liam**. You can drive anywhere on the map: down Beach Street past
Station Pier, through the Fishermans Bend warehouses, over the West Gate and
Bolte bridge decks, and along the waterfront toward St Kilda. Get out and walk,
rob the `$` shops, dodge or fight the people on the footpaths, and try to lose
the police before they bust you. You start each session in your car outside
your house at 139 Cruikshank St, with a first job waiting at Guzman y Gomez
on Bay Street. Boats cruise on the bay.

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
world, streams chunks, settles the car on its suspension and drives it. It also
checks the spawn at home, entering and staying in the house, the stairs and
a family chat inside it, shops and both robbery routes (hold-up and
shoot-then-register), the phone closed with B, the touch-controls toggle,
the first mission flow and the second mission (meet Ishaan at Station Pier),
the cash pop-up notes on the HUD (a robbery, the two mission rewards, and a
test gain and spend through the one cash path), the GPS route (and that the
corner minimap is heading-up on foot and in the car, and that its roads are
clipped to the circle), the automatic gearbox (a one-step kickdown and no
shift hunting), the crash effects (floor-scrape sparks and off-centre spin),
the graphics pass (the runtime noise texture tiles without a seam and feeds
the road, grass and building shaders, the street lamps and their night glow
layer are built into the chunks, the car has its contact shadow, skid-marks
mesh and soft smoke quads, and the glow trim is on),
the controller bindings, the traffic (cars moving, on the road, incl. vans, motorcycles,
buses and taxis),
the radio subtitle (and that text-to-speech is switched on), and two real
crashes: a rear-end at about 80 km/h into a moving traffic car, and a door hit
at about 86 km/h into a parked test car. In both, Liam's car must stay
upright, stay on the road and never sink through the road surface; after the
rear-end the traffic car must be shoved ahead and Liam's car must keep
rolling:

```bash
godot --headless --path . -- --selftest     # quick checks, quits by itself
godot --headless --path . -- --soak         # 20 s drive with traffic and HUD
```

The self-test and the soak use a fixed random seed, so traffic and people start
in the same places on every run. A failed check then points at the game and
not at random traffic. After new `class_name` scripts are added, run
`godot --headless --path . --import` once so Godot registers them.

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
| Horn | G | - |
| Weather (rain, clear, overcast, drizzle) | Y | Pause menu (or RAIN on touch) |
| Map (move, set a waypoint) | N | View / Back |
| In the map: pan / pin / zoom | Drag, click, wheel | Sticks pan, LT / RT zoom, A pin at reticle (locks to POIs), X clear, Y centre |
| Close map | N or Backspace | B |
| Graphics quality Low / Balanced / High | Pause menu: QUALITY | Pause menu: QUALITY (or GFX on touch) |
| Photo mode (orbit camera, save a PNG) | Pause menu: PHOTO MODE | Pause menu: PHOTO MODE |
| FOV / look sensitivity / invert look / speedo units | Pause menu: FOV, LOOK SENS, INVERT LOOK, SPEEDO | Pause menu (same) |
| Focus mode (slow motion, hold) | - | Hold L3 + R3 together |
| Quick help card | H | Pause menu: HELP |
| Pause menu | Esc or P | Menu / Start |

**On foot**

| Action | Keyboard / mouse | Controller (Xbox-style) |
| --- | --- | --- |
| Move | WASD or arrows | Left stick |
| Look | Mouse | Right stick (eases back to centre when released) |
| Sprint (toggle) | Shift | L3 (press left stick) |
| Jump | Space | A |
| Cover (toggle, crouch) | C | R3 (press right stick) |
| Focus mode (slow motion, hold) | - | Hold L3 + R3 together |
| Aim | Right mouse | LT |
| Shoot | Left mouse | RT |
| Weapon wheel (hold) | Tab | LB |
| Reload | V | B |
| Combat (melee) | X | X |
| Get in vehicle / take item / enter shop or home / open register | F | Y |
| Talk to people (hold Aim, then Use) / talk to Finn & Oscar / next line | Hold RMB + F | Hold LT + Y |
| End chat | - | B |
| Drink a Zombik | G | touch: ZOMBIK |
| Phone (open / close) | M | D-pad up |
| Close the phone (puts it away) | B, M or Y | B, D-pad up or Y |
| Change weapon | Z / B | D-pad left / right |
| Hold up the cashier | Aim (RMB) at them for 1.1 s | Hold LT on them for 1.1 s |
| Map (move, set a waypoint) | N | View / Back |
| In the map: pan / pin / zoom | Drag, click, wheel | Sticks pan, LT / RT zoom, A pin at reticle (locks to POIs), X clear, Y centre |
| Close map | N or Backspace | B |
| Steal a car / police car (stand beside it) | F | Y |
| Tow a flooded car back to the road | R | Pause menu: RESET TO ROAD |
| Graphics quality Low / Balanced / High | Pause menu: QUALITY | Pause menu: QUALITY (or GFX on touch) |
| Quick help card | H | Pause menu: HELP |
| Pause menu | Esc or P | Menu / Start |

The pause menu has Resume, Map, Camera, Time of Day, Weather, Quality
(Low / Balanced / High), Touch Controls (On / Off), Reset to Road, Help and Quit. Camera
and Reset are only shown while driving; RESET TO ROAD also appears on foot
when the car is flooded or in the water, to tow it back. Every menu button
works with the controller: D-pad or left stick moves, **A** presses, **B** goes
back one level (help page to pause list, sub-menu to main list, pause to game).
**Help** opens a help page inside the pause menu (all controls, map, mission,
robberies, police and Liam); press Back or B / Esc to go back to the main pause
buttons. **Touch Controls** switches the on-screen buttons On or Off; the
choice is saved in `user://port_melbourne.cfg`. On a touch device with no
gamepad connected they are **On** by default on the first launch.

**Map (View / Back or N):** opens a full-screen street map. A small **circle
in the middle of the map** (the reticle) is where a pin goes: click or tap
anywhere to put a pin there, or with a controller push the **left stick** (or
the right stick) to pan the map under the circle and press **A** to drop the
pin at the circle. Clicking or tapping also sets a pin. **LT / RT** zoom
smoothly out and in (on a touch screen, pinch with two fingers, or use the
`ZOOM -` and `ZOOM +` buttons), **LB / RB**
step zoom, **X** clears the pin, **Y** centres on Liam and **B** (or **N** /
**Backspace**) closes the map. The circle locks onto points of interest: when
the white ring turns gold and shows `LOCKED · name`, **A** or a click puts the
pin exactly on that place (with a gold ring) and the HUD names it. Points of
interest are the home (`H`), shops (`Z`, `G`), robbery shops (`$`), real named
places from OpenStreetMap (small coloured dots) and landmarks (diamonds):
Station Pier, Beach Street, Albert Park Lake, Lakeside Drive Grand Prix
Circuit and West Gate Bridge. The pin is a red marker on the map and on the
minimap. A **cyan line** shows the actual roads to follow from Liam to the pin
(or to the current mission objective, a gold star), found by an A* search over
the real street graph (inside its main connected road network, so snapping
to a small side lane never leaves the line blank), with the distance on the HUD.
The map also shows
police cars as red and blue dots. The map only redraws when the view changes,
and polygons outside the view are skipped, so panning and zooming stay quick
on iPad. On a touch screen, drag with one finger to pan, pinch
with two fingers to zoom, and tap to drop a pin. The view can pan across the
whole map, from Port Melbourne to Albert Park Lake. To make it easy to see
where Liam is, the road under him is drawn in bright blue, a header line
reads `YOU ARE ON · <street> · <area>`, and his marker has a `YOU` tag and a
bigger arrow. Up to 20 street names are labelled around him, his own street
first. Area names (Port Melbourne, Albert Park, Fishermans Bend, South
Melbourne, Garden City, Beacon Cove) show when zoomed out. A compass and a
scale bar sit on the map, the legend is a two-line footer, and fewer place
dots and labels are drawn when zoomed out. The minimap has a pill with the
current street name at the bottom (`HOME · 139 CRUIKSHANK ST` inside the
house). Inside the house or a shop, the minimap and the HUD street label use
the real building in the city instead of the hidden interior room.

**Focus mode:** hold L3 and R3 down together (or hold the FOCUS touch button).
Time and movement slow to 55 % while you hold them. Let go to go back to normal.

**Weapon wheel (hold LB / Tab):** GTA-style ring of 8 slots: Unarmed, Melee,
Pistol, SMG, Shotgun, Rifle, Heavy and Thrown. Pick with the right stick or a
click and release the button to equip. Time slows to 28 % while the wheel is
open, and Liam's health bar sits under it. **Unarmed** means no gun in hand.
Slots you do not own yet are dimmed. D-pad left / right cycles Unarmed and the
guns you own. The on-screen help card is hidden at startup; press H or open the
pause menu to read it.

On iPad/Xogot the on-screen button maps are **on by default on the first
launch** when no gamepad is connected (off if a controller is already
connected). Pause >
**TOUCH CONTROLS** switches them On or Off; the setting is saved in
`user://port_melbourne.cfg`. With touch controls Off, a small **MENU** button
in the bottom right corner stays on screen so a touch-only player can still
pause and turn them back on. With touch controls On, two button maps appear: the driving
map has steering, GAS (RT), BRAKE (LT), HANDBRAKE (A), FOCUS (hold), WHEEL
(LB), FIRE (RB), RELOAD (X), EXIT (Y) and a top row (MENU, MAP, CAM, RAIN,
RESET, LIGHTS). The walking map has a move pad, AIM (LT), FIRE (RT), JUMP (A),
SPRINT (L3), COVER (R3), FOCUS (hold), WHEEL (LB), RELOAD (B), COMBAT (X), USE
(Y), PHONE (D-pad up), ZOMBIK (G) and a top row (MENU, MAP, HELP, GFX); the
driving row also has GFX; drag on empty screen space to look around. Pair a
Bluetooth controller in iPad Settings, then press a button after the game opens
so the game can find it. All controller menus use **A** to press and **B** to
go back; **B** also closes the phone and the map. While the driving buttons
are on, the speedometer dial sits higher on the left, above the steering pad,
so the two do not cover each other. With the touch buttons on, the phone opens
at the top centre of the screen so it leaves the buttons free; tap PHONE again
(or USE) to put it away. The phone shows this hint.

---

## What is in the box

- **Streamed city** - 256 m chunks built from the baked map, loaded in a
  1.5 km radius and unloaded behind you. Roads are clipped per chunk so there are
  no seams and no duplicated geometry. Nearby chunks also get building
  colliders (oriented boxes generated from the footprints).
- **Roads and footpaths** - real OSM ways with class, width and surface:
  motorway through laneway, asphalt / concrete / gravel, lane markings
  generated in the shader from road width, tyre-wear tracks, wet patches and
  puddles. 17,716 walking paths (footways, paths, cycleways, steps and
  pedestrian streets) are drawn as separate ribbons, so park and waterfront
  paths are no longer bare grass. Asphalt is brighter, every road wider than
  2.5 m gets bold solid white edge lines, and dashed centre and lane lines
  appear on roads wider than 4.6 m, so it is easy to see the lane edges at
  night and in the rain. The shader reads the road width in metres. Main roads
  (class 1-3) get a solid double centre line and a darker worn edge band on
  the asphalt; local streets keep a dashed centre line. Local streets (class 3-5)
  also get a white zebra crossing and a stop line on the approach to each
  junction (a junction end in the road graph, or a road end that touches
  another drivable street), placed just outside the junction mouth and slid
  further in until no part of them touches another carriageway (skipped if
  there is no room). Crossings are flat
  vertex-coloured quads in the same merged surface as the footpaths, so they
  add no draw calls and no materials. Each road sits a few millimetres above
  or below its neighbours (main roads on top), so overlapping carriageways at
  a junction no longer flicker against each other. Footpaths are pale
  concrete and kerb faces are light. Footpaths and kerbs stop at junctions:
  a side street's gutter ends at the edge of the main road, and the main
  road's kerb breaks at the side street mouth, so no gutter runs out across
  another road. Collinear clear stretches merge into one long segment so the
  extra detail costs almost no triangles. Streets with footpaths (class 2-5)
  also get street lamps: a slim pole on the footpath edge every 34 m or so
  (about three slots in five, side picked from the world position), a short
  arm over the road and a lamp head. At night each lamp shows a warm glowing
  lens and a soft pool of light on the road. The poles are solid to cars, and
  the poles, heads and glow merge into the chunk mesh, so lamps add no
  per-lamp draw calls and no real lights; a chunk with lamps draws one extra
  additive surface. Kerbside props are scattered the same way: dark-green litter
  bins and red fire hydrants every ~40 m along local-street footpaths, slatted
  park benches on larger green areas, and reflective-topped bollards along pier
  edges, all merged into the chunk mesh with no extra draw calls or colliders.
- **Fences, walls and hedges** - 1,366 OSM `barrier` ways are baked into the
  world: 860 timber fences, 204 masonry walls, 87 hedges, 13 guard rails and
  metal fences / gates, each with its own height and colour variation. Timber
  fences get posts and two broad rails, walls get a pale cap course, hedges
  are stacked clipped boxes, guard rails get posts and a beam, and metal
  fences get rails and vertical bars. All of it merges into the existing flat
  chunk surface (no new draw calls or materials). Thin box colliders are
  added near the player, so cars and Liam stop or crash into fences and walls
  instead of driving through them. Barrier pieces that ran across a road
  (fences, walls and hedges drawn over a carriageway in OpenStreetMap) are
  dropped from both the visuals and the colliders, so roads are clear of
  random clutter in the middle of a lane.
- **Surface and wall detail** - the ground shader draws mixed green grass with
  dry patches, clover and dirt wear instead of flat colour sheets; the
  asphalt shader adds resurfacing patches and hairline cracks on High; the
  building shader adds vertical weather streaks on High. Low quality keeps the
  cheaper shader paths. The noise all of them use comes from one 128 x 128
  RGBA tile made in memory at startup (`scripts/world/world_textures.gd`, about
  64 KB and 90 ms once): four seamless noise channels at four scales (32, 16,
  8 and 5 lattice cells across the tile). One texture tap gives four scales at
  once, so the old per-pixel hash noise is gone: the grass plane needs one tap
  on Low (two fields from its channels) and four on High, the asphalt two
  taps on Low and four on High instead of up to nine hash-noise calls in the
  rain (eight when dry), and the building walls use four taps on High. The
  tile carries mipmaps, so distant grass and tarmac blend instead of
  shimmering. No image files are stored and the repo stays about 10 MB.
- **Buildings** - 41,372 real footprints. Where OpenStreetMap has tags, the
  game uses them: `height` and `building:levels` set the real height (15,550 of
  the 41,372 buildings have a real height or storey count: 14,306 levels tags,
  2,954 height tags);
  `building:colour` sets the wall colour, and `roof:colour` picks the closest
  roof finish from the roof palette; `roof:shape` picks a gabled (with closed
  gable-end walls), flat, hipped or pyramidal roof when the footprint suits a
  pitched roof (gambrel gives a gable roof; skillion and other shapes stay
  flat); and `building:material` picks a matching wall palette (brick,
  render/concrete, weatherboard, metal, glass, stone). Untagged buildings fall
  back to the palettes. Low houses get pitched hip roofs in terracotta, slate,
  brown, charcoal or pale metal (some with a brick chimney); other buildings
  keep flat roofs in membrane, charcoal, slate or pale metal. Every building
  picks a wall colour from a palette for its type, so each street has its own
  mix of paint jobs. The facade shader draws framed windows
  with sills and glazing bars, blinds, brick courses on houses, front doors,
  glazed shopfronts with a sign band and door, metal roller doors on
  warehouses and sheds, and balconies (concrete slab, shadow line, railing or
  glass panel) on apartment blocks 11 m or taller. Windows light up after dark
  and shop windows glow warm at night.
  Extra 3D detail is built in code, like GTA-style assets but without files:
  - Flat roofs get a small parapet wall, a plant room on large roofs, and up
    to four pieces of roof clutter: air-conditioning boxes, vent stacks,
    skylights, roof hatches, round water tanks and antenna masts on tall
    buildings.
  - Street-facing shops (retail, civic and corner shops) get striped awnings
    over 58 % of their bays and small hanging blade signs over another 26 %.
  - All of it is merged into the same two chunk surfaces (buildings and flat
    vertex colours), so there are no extra draw calls, no new materials and no
    asset files.
- **Parks, grass and trees** - park and garden ground is painted by the grass
  shader and dressed with low-poly 3D grass tufts and wildflowers, shrubs, and
  round or conifer trees (some with a second crown lobe) up to 28 per chunk.
  Street trees are planted along footpaths, up to 8 per chunk. Positions come
  from a fixed world grid, so the same park always has the same trees. Tufts
  (56), shrubs (5), park trees (28) and street trees (8) are capped per chunk
  to keep the triangle count and build time low. Parks and gardens have a low
  concrete kerb along their edge (open where a path enters the park and where
  the edge meets water), so a car has to climb the kerb to get in. Park kerbs
  are also dropped where they would run along a road, so no raised kerb line
  cuts across a lane. Tree trunks
  are solid: a car hits them, or drives between them when there is a gap. No
  tree stands in the middle of a path, and road footpaths are raised to their
  real pavement height for cars and people.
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
  aquaplane the tyres, and the bay will swallow you. Crashes use real physics
  contacts: hitting a wall, fence, pole or another car adds damage, crumples
  the nose, tail, sides and corners of the body mesh, and plays a crunch,
  sparks, dust or smoke and camera shake. Damage rebuilds the body mesh only
  every 12 damage points, deferred and coalesced to just after the hits
  so a crash does not hitch rebuilding the mesh mid-impact. Above 30 damage the car pulls to one side, above 35
  the lights dim, above 55 the engine smokes and loses power, and at 65 one
  headlight breaks. Tyre smoke, crash sparks and engine smoke use a capped
  pool of 44 simple meshes (no particle systems), pooled and reused
  instead of allocating a node per spark, with shaders warmed up at spawn
  so the first crash does not hitch on compilation. Smoke and dust are soft
  camera-facing quads with a round alpha mask (two triangles each, instead of
  small spheres), and the car paints draw a fresnel rim light so the body
  catches light on its curves. A dark contact shadow sits under the car on the
  road at every quality (Low has no sun shadows); it follows ramps and hills,
  and hides while the car is in the air or in the bay, and hard slides leave dark
  tyre strips on the asphalt from the rear wheels (a ring buffer of up to 240
  flat quads in one mesh, oldest drops off; grass and gravel leave none). The
  chassis scraping the road in a hard crash throws sparks, the automatic
  gearbox kicks down straight to the lowest safe gear when you floor the
  throttle at low revs (one shift, never past the redline, and never fighting
  an upshift, so it no longer hunts between gears at part throttle), and a
  crash into a traffic car now spins it from the real contact point, so a clip
  on the corner spins it more than a square hit in the middle. Crashes stay realistic: the
  wheel ground height follows kerbs and footpaths as a short ramp instead of
  a step, bump stops are softer, the body has heavy custom roll inertia, and
  a stability assist damps roll and eases a tilted car back onto its wheels.
  A crash now slides, scrapes and spins the car instead of flinging it into
  the air or flipping it; only a car that ends up almost upside down is
  respawned after 6 seconds, as before. The chassis has its own physics floor
  just under the road (a flat collider on a private layer that follows the
  surface height under the car), so in a hard crash the nose, side or roof
  hits the road and scrapes along it instead of sinking through the road, and
  the springs no longer push an upside-down car down into the ground. Ramming
  a traffic car at speed feels like shunting a car, not hitting a wall: the
  traffic car is freed on the same frame it is hit, the hit uses the real
  closing speed to shove it ahead, and Liam keeps about 62 % of his speed
  (where before his car stopped almost dead in one frame). The exhaust puffs
  soft grey clouds from the tailpipe under load, with a little pop on each gear
  change, and **G** sounds the horn.
- **Liam (on foot)** - press Y to get out of Liam's car and walk Port Melbourne
  in third person. Walk, toggle sprint (L3), jump (A) and take cover (R3). A
  pistol, SMG, shotgun and rifle can be aimed (LT), fired (RT), reloaded,
  picked from the 8-slot GTA-style weapon wheel (hold LB; the wheel shows his
  health bar) and swung in melee (X). Push the right stick (or drag on a touch
  screen) to look around: when you let go, the view eases back to the centre
  behind Liam after a short pause. Mouse look stays where you point it. An
  Unarmed slot leaves Liam with no gun
  in hand (RT throws a punch). A baseball bat pickup waits near the start:
  equip the Melee slot for a longer reach and a heavy thump. Walk into
  the bay and Liam swims instead of being scooped out - he floats at the
  surface (both hands busy, so no shooting) and climbs out where the
  shore rises. Y gets back in the car, robs a shop, enters his
  house or takes pickups near the start, and RB also fires from the car window
  while driving. Liam's name, health bar and state (DRIVING / ON FOOT / FOCUS /
  HURT) are top left; his health slowly recovers after 5 s.
- **Gun animations and shooting** - armed Liam holds his gun in a two-handed
  pose. Pistol and rifle slides, the SMG bolt, the shotgun pump and each
  magazine move as separate parts: they kick back on every shot, the shotgun
  pumps, and reloads tilt the gun, drop the magazine, insert a new one and
  pump. Shots add spring-damped arm and gun recoil, small camera kick, growing
  shot spread while firing fast, a multi-spike muzzle flash with a short
  point light, muzzle smoke, spinning brass casings that bounce on the ground,
  a tracer and impact sparks with dust. All shot effects share a pool capped
  at 56 nodes so rapid SMG fire cannot flood the scene.
- **Dying and waking up** - when Liam's health hits zero he plays a dying
  animation, the screen fades to a dark red WASTED overlay with a medical bill
  (up to $100), and after three seconds he wakes up back at his house on
  Cruikshank St with full health and no wanted stars.
- **Shops and Zombik** - two supermarkets (Garden City Market and Cruikshank
  Corner Store) sell Zombik energy drink ($6, 4-pack $20, restores 35 HP and
  gives a speed boost; drink with G or the ZOMBIK touch button) and hot meat
  pies ($5, +25 HP). Two gun shops (Cruikshank Firearms and Port Gun & Ammo)
  sell a pump shotgun ($1200), a rifle ($2500) and ammo. All four shops stand
  inside real houses: each one is a real OpenStreetMap house remade at runtime
  as a two-storey shopfront with windows, a striped awning, a sign and a lit
  doorstep. Stand on the doorstep and press Y to walk in; there is a shop
  interior with shelves and a counter. Press Y at the counter to open the shop
  menu; buy with A / click, close with B / Esc. Press Y at the inside of the
  door to go back onto the street. The city keeps running outside while you
  are inside. Supermarkets are marked `Z` and gun shops `G` on the map and
  minimap.
- **139 Cruikshank St (home)** - Liam's two-storey brick townhouse sits on its
  real OpenStreetMap footprint (the baked building is replaced at runtime),
  with a front yard, fence, porch and bins. Every session starts with Liam in
  his car parked at the kerb outside the house. The front door opens with Y
  into the house, which is laid out from the real rental listing for 139
  Cruikshank Street: entry straight into the front lounge with a gas wall log
  fire and wall TV, a separate study with built-in desk and cupboard, a
  laundry with washer, dryer, trough and drying cupboard, a guest powder
  room, the kitchen (induction cooktop, wall oven and steam oven, dishwasher,
  marble benches, island with stools, pendant lights) with a separate walk-in
  pantry and dining table, a lock-up garage with the family car, and a rear
  courtyard garden with paving, lawn, garden beds, a tree, an outdoor table,
  clothes line, fences and a back gate. A staircase in the lounge leads
  upstairs with Y: three double bedrooms, the main one with walk-in robe,
  dresser and ensuite with shower, the central bathroom with bath and shower
  over it, a linen store and the landing. Mum (Leah) is in the kitchen, Dad
  (Mark) is in the lounge and sister Zara is in her upstairs bedroom; press Y
  at any of them for a short chat (Y continues, B ends). Y at the inside
  door leaves. Walking in heals Liam and the city keeps streaming around the
  house. Both floors sit at far-off anchors on dry ground away from the bay,
  so the water rescue check can no longer mistake the inside of the house for
  the sea. The house is marked `H` on the map. No public photos or plans were
  available, so furniture colours and the facade are a typical renovated Port
  Melbourne townhouse. Every room has a clear walking gap: the entry spawn and
  both stair arrival points stand clear of the sofa and stairs, the pantry and
  powder room counters sit back from their doors, the garage bay is free in
  front of the car, and the bedroom doors open beside the beds. At the foot of
  the stairs the prompt says `Go upstairs` (the front door is close by, so the
  stairs prompt now comes first).
- **First mission: First Day** - a three-step story mission starts as soon as
  the game loads. **Finn** and **Oscar** stand outside **Guzman y Gomez
  (GYG)** at 49 Bay Street (corner of Rouse Street), a new black, yellow and
  red freestanding shopfront at the real address, about 900 m from the house,
  with outdoor tables on the footpath and the real GYG map pin inside it. A gold star
  on the map, the minimap and the HUD, a cyan route line and the phone's
  mission card all point the way. Drive there, press **Y** to talk (Y advances
  each line, B ends the chat), then hold up or shoot a `$` cashier, lose the
  police, and bring the cash back to Finn and Oscar for a **$600** reward.
  Walking away from them also ends a chat. The HUD shows the mission title
  and current goal at all times.
- **Second mission: Meet Ishaan** - as soon as First Day is cleared, a notice
  and the phone's mission card show a new job: meet **Ishaan** at **Station
  Pier**, about 640 m west of GYG. He stands on the footpath beside the street
  nearest the real Station Pier gatehouse, about 80 m north of it, so you can
  drive right up to him and walk a few steps. The gold star, cyan route line,
  minimap star and phone mission card switch to him.
  Walk up and press **Y** to talk, and he pays you **$350** for your time and
  says he will call with the next job. After that he stays at the pier for a
  short chat, and both Finn & Oscar and Ishaan still talk to you.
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
  the middle of the road), follow the street graph, pause at corners, stay on the footpath round bends and corners
  (they pick the road side that is clear of traffic), step aside for Liam on foot, dodge a car that is about to hit them, flee from
  gunfire and may fight back (chase and punch) if shot or punched. They really
  walk now: a bug where walkers were put back on their spawn point every frame
  was fixed, so the whole crowd moves around all the time. Run one over and you
  get a crime. Hold LT near a walker and press Y to talk. Each ped is 5 merged
  mesh parts and has a **face**: eyes with coloured irises and pupils,
  eyebrows, nose, mouth with lips, ears, optional beard, glasses, lipstick and
  hair style, plus differences in height, build and outfit: plain clothes, a
  backpack, a hi-vis work shirt with reflective bands, a baseball cap, or
  (police) a peaked cap. Peds show idle, walking, talking, hands-up surrender
  and knocked-down poses. Finn and Oscar are named actors from the same
  system. About one walker in ten is a jogger in bright running kit, loping along
  the bay paths at more than twice walking pace. About one walker in six
  has a dog trotting alongside, bobbing as it runs with its tail wagging.
  At night the footpaths empty
  out, GTA-style, thinning to a few night owls.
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
  busted (fine, back to the road, stars cleared). At four stars a police
  helicopter joins the hunt, orbiting overhead with a searchlight after dark;
  from the air it only picks out a moving target, so parking up out of sight
  breaks the search. The wanted stars flash grey while the police are searching
  and burn steady gold while you are seen.
- **Police radio voices** - dispatchers and officers talk on a GTA-style police
  scanner as the scene plays out, in plain English with no radio codes: a
  wanted call with the street name, backup requests, "unit is on scene",
  "visual on suspect, on foot", "failing to stop, pursuit in progress",
  "suspect lost, search the area", "shots fired!", "suspect in custody" and
  "stand down". Robberies, car thefts, gunfire and wanted level changes feed
  the radio. Lines are spoken with the device's built-in text-to-speech
  voices (iPadOS AVSpeechSynthesizer, Windows SAPI, macOS, Linux
  speech-dispatcher, Android), choosing English voices with Australian first,
  with a slightly lower dispatcher voice and a slightly higher officer voice.
  Godot only offers text-to-speech when the project setting
  `audio/general/text_to_speech` is on; it is set in `project.godot`. If a
  device has no English voice, the radio plays the squelch clicks and the
  subtitle carries the call - there is no made-up babble any more. Radio
  squelch clicks open and close each call, lines queue (at most 3) with a gap
  so they never spam, and every call shows as a subtitle on the HUD
  (`POLICE RADIO · ...`), timed to stay up while the voice reads the line.
- **Robberies** - four shops near the house (Corner store $450, Bottle shop
  $650, Fish and chips $800, Servo $1000) stand in real houses as shopfronts,
  marked by a lit doorstep, a `ROB $...` sign, a door prompt and a `$` marker on
  the map. On foot, press Y at the door to go inside. A cashier waits behind
  the counter and the register sits closed beside them. **Hold-up:** draw a gun
  (not Unarmed), aim **LT** (or right mouse) at the cashier and hold it on them
  for about 1.1 seconds; a progress prompt fills, the cashier puts their hands
  up and hands over the cash. **Shoot-then-open:** or shoot the cashier down,
  then the hint changes to `Y Open the register`; press Y at the register and
  the register drawer opens and you take the cash. Y at the counter does
  nothing to a live cashier any more. Either way the till is left empty, you
  get the cash and wanted heat (two stars, or more if you shot someone), and
  nearby people flee. Press Y at the inside of the door to leave. A robbed
  till cannot be robbed twice.
- **Traffic** - ambient cars cruise the actual street graph, keep to the left
  lane, follow the car in front and turn at real junctions using one-way
  rules. Cars spawn on road links 34-270 m from Liam (weighted towards nearby
  streets) and are recycled once they are 330 m away, so there is always
  traffic around him. High quality keeps up to 16 ambient cars on the road at
  once (10 in Low). Dead-end turns were fixed so cars no longer get stuck
  pointing the wrong way or stopped forever, and a false crash alarm between
  cars was removed. Cars come in eight body styles (sedan, hatchback, SUV /
  wagon with roof rails, ute with a tray, panel van, motorcycle, bus, taxi and
  rigid truck) and 12 paint colours, with
  bumpers, grille, plates, mirrors, hub caps and lights. Every car has a visible
  driver (right-hand drive) and often a passenger. Traffic brakes and swerves
  to the side of the road to dodge Liam's car. Traffic cars are real rigid
  bodies that stay frozen while they drive. Hit one and it breaks free at
  once: it is shoved ahead of Liam's car, slides and spins (only in the
  ground plane, so it never tips over), and can be hit again while it slides.
  When it slows down it either rejoins the nearest road lane or stays where
  it stopped as a wreck, cleared after 40 seconds. Hard crashes play a crunch
  sound, shake the camera, add damage to
  Liam's car and cut its engine power until it is reset. Building, fence and
  wall hits use the same contact crash logic. Any of these cars can be stolen
  on foot. The fleet also includes checker-striped taxis with lit roof signs,
  rigid trucks (separate cab, box trailer, tandem axles and a vertical exhaust
  stack, wide roads only) and the odd convertible sedan running with its top
  down, and the odd coupe with a long bonnet and its cabin pushed back.
  About half the cars wear a contrast black roof. Tail lights glow
  brighter when a car brakes, indicators blink on the turning side at junctions,
  motorbikes lean into corners, the whole street slows a touch in the rain, and
  traffic thins slightly at night.
- **Boats** - nine boats (speedboats, yachts, sailboats, a ferry, a cargo ship
  and a tug) cruise and bob on the bay south of Port Melbourne, turn away from
  the shore and piers, stay on water and leave a wake.
- **Trams and gulls** - two trams run the real rail lines (the longest
  corridors, one in each direction): green-and-cream cars with a pantograph
  that glide end to end and dwell at the termini, dinging their bell (a
  synthesised double strike) when Liam strays onto the reservation ahead of
  them. A squadron of six seagulls wheels over the foreshore wherever Liam
  goes, flapping in bursts between glides.
- **Map, reticle and GPS route** - full-screen map with water, parks, piers,
  the real street network with road names, shops, police, Liam's marker and
  pins (police cars show as flashing red/blue blips on the corner minimap). A small white **circle in the middle** of the map is the pin reticle:
  pan the map under it and press A to drop a pin, or click / tap to put one
  there. The reticle locks onto points of interest (home, shops, robbery shops,
  landmarks and the real named places from OpenStreetMap: pubs, cafes,
  restaurants, schools, civic buildings, churches, theatres, hotels, tram
  stops, parks, sport places, piers and named buildings), shows a gold ring
  and `LOCKED · name`, and the pin lands exactly on the place when dropped. Up
  to 26 name labels nearest the map centre are shown and skip each other. LT /
  RT zoom smoothly (LB / RB step, or pinch with two fingers on a touch
  screen), X clears the pin, Y centres on Liam and B
  closes. A **cyan route line** follows the real roads from Liam to the pin or
  to the current mission objective, using an A* search over the road graph
  (`scripts/world/route_planner.gd`, cached), drawn on both the map and the
  minimap with the distance to go. The **corner minimap is heading-up**: it
  turns with Liam (on foot or in the car) so the way ahead is always the top
  of the circle and left / right turns match the screen. The car heading comes
  from the car's forward axis, not its body roll. The `N` marker moves around
  the rim to show where north is; the full-screen map stays north-up for
  panning and pins. The world reaches east past Albert Park:
  you can drive the streets around Albert Park Lake (Lakeside Drive, Aughtie
  Drive, Albert Road, Queens Road, Canterbury Road) and lap the Grand Prix
  circuit roads. The lake itself is in the water mask, so you cannot drive on
  it.
- **Beach and shoreline** - the ground shader paints a sandy beach band along
  the baked shoreline (dry sand fading to wet sand at the water) and the water
  shader blurs the shoreline distance so the waterline is soft instead of a
  hard line. The sea now continues to the horizon.
- **FPS counter and graphics quality** - top left under the street name and
  waypoint shows `FPS 30 · BALANCED` (green at 29 or more, amber 24-28, red under
  24). Pause menu > QUALITY or the GFX touch button cycles **Low** (shadows
  off, glow off, 55 % 3D render scale, 470 m view, lighter rain, 10 traffic
  cars, simpler shaders, speed post pass off), **Balanced** (locked 30 FPS
  on touch devices, shadows out to 180 m, glow, 620 m view, 66 % render
  scale, 520 rain drops, 13 cars, detailed world shaders with a cheap sky)
  and **High** (near shadows out to 230 m, glow, 800 m view, 78 % render
  scale on touch / 100 % on desktop, 16 cars). On touch devices the sun
  shadow atlas is 2048 (desktop 4096) and glow blurs two levels instead of
  three, to save fill on the tablet chip. Touch devices cap the engine at
  30 FPS so a powerful iPad does not hold 60 FPS at full render scale| 66 % render resolution| 16 cars| 620 m view| 180 m sun shadows and a cheaper sky. So a fresh start on the Air is already close to the old High look, but far steadier; and on the desktop monitor it starts on High, full resolution.
- **Weather** - rain, drizzle, overcast and clear skies. The game starts on a
  clear, sunny morning (dry roads); press Y or use RAIN to cycle to overcast,
  drizzle or rain. Rain adds camera-following
  streaks, thicker grey fog, darker light, wet-road puddles, expanding
  raindrop rings on the harbour, a procedural rain sound and less tyre grip
  on wet asphalt. Heavy rain brings lightning flashes with a distant
  thunder rumble, pedestrians put up umbrellas, rain picks out drip trails
  streaking down the walls and the verges sheen like the roads, and when
  the rain clears over still-wet roads a rainbow arcs opposite the sun.
- **Atmosphere** - procedural sky (sun, halo, drifting fBm clouds, stars), a
  full day/night cycle, a cool moon light at night (no shadows), fog, ACES
  tonemapping, glow, and a speed-reactive post pass with radial blur and
  chromatic aberration. Clear nights occasionally streak with a shooting
  star, and a few faulty street lamps sputter and buzz after dark (their
  pools flicker with the lens). The daytime picture is richer: a little more
  saturation (1.14, up from 1.10), slightly more contrast and a stronger
  glow on sunlit edges. After dark the street lamps come on with warm pools
  of light on the roads, and shop windows light the footpaths.
- **HUD** - analogue speedo with rev ring and gear badge while driving, Liam's
  name and health card, wanted stars, waypoint distance, weapon and ammo
  readout, cash, interaction prompts, aiming crosshair, live minimap drawn from
  the same road data (follows you on foot too) with the pin and the cyan GPS
  route line, street name, clock, phone (with a mission card showing the story
  mission and reward), mission title and goal line, police radio subtitles,
  weapon wheel with health bar, shop menu, dialogue panel, WASTED death overlay
  and pause menu with help page. The help card is hidden until you press H. The
  minimap, status card, stars and speedo redraw only when needed instead of
  every frame. **Cash notes:** when money comes in or goes out, a note slides
  up on the right side of the screen and fades out: green `+$450` when you rob
  a store, `+$600` or `+$350` for a mission reward and red `-$...` for a fine,
  a shop purchase or the death medical bill, in large outlined type that eases
  up and fades out. All cash changes go through `Player.change_cash()`, which
  emits `cash_changed`; the HUD listens to that one signal, so every gain and
  spend gets a note. The notes sit on their own top layer, so a shop purchase
  shows above the shop menu and keeps animating while the game is paused
  there. Up to five notes stay on screen; the newest sits at the top.
- **Audio** - engine, tyre squeal, wind and rain are synthesised at runtime
  with `AudioStreamGenerator`; the engine now uses half-order firing pulses
  with intake noise and a soft-clipped growl, and tyres mix airy wind, road
  rumble and a wobbling squeal that rises with slip. All sound effects are
  generated in code too (`scripts/core/sfx.gd`): crashes, gunshots per weapon,
  reloads, shell casings, holster, hits, footsteps on foot, tyre scrub,
  splashes, doors, cash, sirens, radio squelch bursts, thunder, foghorns,
  gull cries, busker plucks and church bells. No audio files are shipped.
- **Save game** - Liam's cash, health, Zombiks, weapons and ammo, car,
  position, time, weather and mission progress autosave every 30 seconds
  (and on mission rewards, robberies and when the app loses focus), and
  reload automatically next launch.
- **Pay'n'Spray respray and mod shop** - a pink-canopy bay off Bay Street:
  pull in, stop and press interact to repaint and repair for $250 and
  clear your wanted level. While stopped in the bay, **Pause > MOD SHOP**
  fits three-level engine, grip-and-brakes, armour and neon underglow
  upgrades to the car you're sitting in (kept per car and saved). Squeezing
  past moving traffic at speed without touching it pays a $20 near-miss
  bonus.
- **Stunt bonuses** - hold a fast sideways slide to bank drift cash
  ($12 + $14 per second held), launch off crests for big-air money ($25
  plus $15 per extra 0.4 s airborne), and chain repeated drifts and near
  misses within 5 s of each other for multipliers up to x5 (drift payouts
  cap at $360, near misses at $100).
- **More jobs** - after Meet Ishaan, talk to him again for Courier (a timed
  parcel run to GYG), then the Big Score: rob a store, lose the cops and
  hand Finn & Oscar their cut for $1,200. Robbed tills refill after ten
  minutes, police escalate harder at 4-5 stars, and every car body style
  drives differently (hatchbacks grip, utes pull, police intercepts bite).
  After the story, Ishaan's repeat work rotates through Courier, Wheelman,
  Street Race and **Taxi Fares**: pick a fare up kerbside, run the meter
  across the port and get paid by the trip (dawdle and the fare is halved).
- **Parked cars and music** - a dozen cars sit at the kerbs around Port
  (all stealable, and ramming one shoves it into traffic), and a laid-back
  procedural loop plays while you drive (toggle it in the pause menu; the
  choice is remembered). After the story jobs, Ishaan's courier runs
  repeat for the same fee. Aim assist snaps shots onto nearby
  pedestrians, and baked vertex-colour ambient occlusion grounds the hero
  car with no extra draw calls.
- **Look and sound polish** - the sky shader has a layered dome with horizon
  haze, a warm sun halo, shaded cumulus, high cirrus, a moon, stars and a faint
  city glow at night. Water gets analytic wave normals, fresnel sky tint,
  sandy shallows, soft shoreline foam and shallows colour. Asphalt gets crisp
  lane markings, tyre wear, resurfacing patches, hairline cracks, tar seams,
  aggregate sparkle and wet sheen. Ground gets mixed grass, clover, dry
  straw, dirt and gravel. Building glass gets sky reflection. The desktop look
  pass adds a gentle filmic grade, cool shadows, warm highlights, fine grain
  and a soft vignette. Every shader keeps a cheap Low path for iPad.
- **A living port** - a hot-air balloon circles the bay, a blimp drifts the
  ferry lane far overhead, wind turbines spin west of Bay Street (faster in
  the rain), a lighthouse sweeps its beam after dark and a ferry runs the
  shore route sounding its foghorn at each turn, past blinking channel
  buoys. On the water: a sailing yacht beats across the bay, a kite surfer
  carves the shore face, and a duck leads her ducklings in a slow circle
  off the beach. On the ground: pigeons scatter in the plaza (beside a
  busker, a hotdog cart, a fountain and a ginger cat on the wall),
  shoppers carry bags, steam breathes from street grates, roadworks cone
  tapers close off lanes, and the beach fills with umbrellas, towels and
  sunbathers - plus paddle boats moored in the shallows, a volleyball net
  with an endless rally, swaying palms, an ice-cream cart, a lifeguard
  tower, a turning carousel and a ferris wheel at the pier head. Gulls
  perch on the pier posts beside a fisherman with his bobber out. At
  night a foghorn rolls over the water and fireworks burst over the bay;
  at noon and six the church bell strikes.

## Project layout

```
scripts/core/game.gd          bootstrap: environment, world, car, HUD, self-test
scripts/core/mesh_kit.gd      merges coloured primitives into one vertex-coloured mesh
scripts/core/sfx.gd           procedural sound effects (crash, guns, door, siren...)
scripts/core/shop_manager.gd  supermarkets and gun shops
scripts/core/shop_interior.gd shop / robbery interior room, counter, cashier, register, cash
scripts/core/mission_manager.gd story missions: "First Day" (GYG, Finn & Oscar) and "Meet Ishaan" (Station Pier)
scripts/core/police_radio.gd  TTS police scanner voices, squelch, plain-English lines
scripts/world/shop_site.gd    picks real houses clear of the road as shop sites
scripts/world/route_planner.gd  A* road routing for the map / minimap GPS line
scripts/world/home_manager.gd 139 Cruikshank St: exterior, two-floor interior, family
scripts/world/world_data.gd   autoload: parses the map, spatial + traffic-graph queries
scripts/world/world_textures.gd  runtime tileable noise atlas for the world shaders
scripts/world/world_materials.gd shared cached materials for the world
scripts/world/chunk_builder.gd merged geometry per chunk (roads, buildings, lamps, piers...)
scripts/world/chunk_manager.gd streaming + collider lifecycle
scripts/world/weather_effects.gd  camera-following rain and wet-grip link
scripts/vehicle/car.gd        vehicle simulation
scripts/vehicle/car_mesh.gd   procedural hero car, soft smoke and contact-shadow textures
scripts/vehicle/skid_marks.gd ring buffer of tyre strips left on the road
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
scripts/core/robbery_manager.gd  four enterable robbery shops in real houses
scripts/ui/map_screen.gd      full-screen map and waypoints
scripts/ui/player_status.gd   LIAM health / state card
scripts/ui/wanted_stars.gd    wanted stars 1-5
scripts/ui/                   HUD, speedometer, minimap, cash pop-up, crosshair, touch maps,
                              weapon wheel, phone, pause menu, shop UI, mod shop UI, death overlay
shaders/                      sky, asphalt, building, ground, water, glow, skid, post
world/port_melbourne.json     baked map (8.7 MB: Port Melbourne + Albert Park,
                              real building tags, heights, 1,366 barriers,
                              17,716 footpaths and 7,597 named places)
                              world/water_distance.png
tools/convert_osm.py          OSM -> game world converter (keeps real tags + places)
tools/fetch_world.sh          refetch map, named places and bay from Overpass
```

## Rebuilding the map

```bash
./tools/fetch_world.sh
```

This refetches the Port Melbourne extract, the named-places extract, and the
Port Phillip Bay relation, then rewrites `world/port_melbourne.json` plus the
shoreline distance texture. To
retarget the game to another suburb, change `BBOX` in the script and the
projection origin (`LAT0` / `LON0`) in `tools/convert_osm.py`.

## Performance notes

The game was fill-rate bound on iPad (the full-screen sky, ground, water and
asphalt shaders did too much work per pixel), so the big wins are there:

- **Shorter view.** Tuning lives at the top of `scripts/world/chunk_manager.gd`:
  `BUILD_RADIUS` (800 m High / 620 m Balanced / 470 m Low), `UNLOAD_RADIUS`
  (1100 m / 900 m / 700 m), `COLLIDER_RADIUS` (320 m / 250 m / 190 m) and
  `SHADOW_RADIUS` (230 m / 180 m / 0 m). Chunk builds are time-budgeted
  (7 ms of main-thread time per frame, at most 2 chunks, Low builds 1 chunk
  every other frame), the build queue is ordered toward where the player is
  heading, collider/shadow bookkeeping runs about 7 times a second, and up
  to 20 unloaded chunk meshes are cached so re-entering an area is instant
  instead of a rebuild. Fog hides the far edge. This cut loaded chunks
  at the spawn from 54 to 26 and triangles from 134,451 to 41,913. The later
  realism pass (hip roofs, chimneys, trees) raised the 26-chunk count to 60,490,
  and the building detail pass (parapets, awnings, signs, roof clutter) raised
  it to 89,312. With the real-map tag pass the 26-chunk count was 93,882.
  The footpath/fence pass gave 27 chunks and 116,238 triangles at the old
  Beach Street start. At home at 139 Cruikshank St (inland, more buildings in
  view) High loads 31 chunks with 213,606 triangles (187,848 before the lamp
  and planting pass: the extra grass tufts, shrubs, street trees and street
  lamps add 13.7 %). The triangle count
  was 1,682,720 for a while: the junction-split footpaths cut every metre of
  a long straight OSM way into 0.2 m steps, and each step made footpath and
  kerb triangles on both sides. Merging collinear clear stretches back into
  two-point runs brought it down by 89 %. Low uses the shorter 470 m radius.
  The faces, shopfronts and GYG add only a little geometry, and the 3D detail
  still has per-chunk caps. The chunk triangle counter now counts only
  loaded chunks, so the self-test reports the real current number.
- **Playable immediately, then fill in.** On launch the streamed radius ramps
  from 35% to the tier's full radius over about 26 seconds, and Low/Balanced
  build at most one chunk every other frame, so the streets around Liam are
  ready in seconds instead of the opening minutes being spent at a crawl
  while every nearby chunk builds back to back. Physics catch-up is capped
  at 3 steps per frame on device, so a slow patch dilates time slightly
  instead of spiralling (render starved by physics catch-up). Touch devices
  run without bloom glow, and the common one-shot sounds (crash, horn, door)
  are synthesised once at load so the first crash does not hitch.
- **Simpler pixels.** Sky, ground, water, asphalt and building shaders have a
  `low_detail` mode (set by the quality level) with far fewer noise lookups.
  The road, grass and building noise now comes from one tiny texture made at
  startup (`scripts/world/world_textures.gd`), sampled instead of computed:
  on Low the full-screen ground plane uses one tap and skips dirt, fine
  grain and tarmac patches; asphalt uses two taps (its channels blend two
  scales per field, and puddles reuse the broad tap); High asphalt uses four
  taps instead of up to nine hash-noise calls in the wet (eight when dry); the
  atlas has mipmaps, so distant grain blends instead of shimmering; water
  stops as soon as a pixel is on land; rain is 320 (Low) / 520 (Balanced) / 900 (High) drops; anisotropic filtering is 4x. The sky
  controller only pushes wetness and night changes to the world shaders when
  they actually change, instead of every frame. Glow renders two blur levels
  instead of three (weight moved to the two tighter levels), and the sun
  shadow atlas follows the tier (1024 Low / 2048 Balanced / 4096 High).
- **Living light and weather.** Drifting cloud shadows slide across roads
  and grass with the cloud cover; expanding raindrop rings dent the harbour
  water while it rains; lamp pools brighten on wet asphalt and rooftops
  darken and turn glossy when wet; cat's-eye reflector studs (warm white
  down the centre line, amber at the edges) shine in the lamp glow layer
  after dark.
- **Merged chunk meshes.** Each chunk draws at most 4 surfaces (roads, flat
  ground, buildings, and the additive lamp glow where the chunk has lamps);
  the old chunk-edge parapet strips are gone (flat roofs now carry their own
  small parapet walls where they fit). Lamps are plain merged geometry plus a
  few soft additive quads, so a street full of lamps adds no draw calls, no
  real lights and only about 60 triangles per lamp.
- **Fewer draws and lights.** Traffic is 10 cars on Low, 13 on Balanced and 16 on High; chunk
  shadow casting is only on near chunks; shadows are one 230 m split. The
  car's contact shadow, soft smoke quads and skid marks are one mesh or one
  quad each; skid marks stop at 240 strips and rebuild only while sliding.
- **30 FPS governor.** `_update_performance` in `scripts/core/game.gd` counts
  real frames over 0.5 s windows (wall clock, so slow-motion moments do not
  fool it) and stays hands-off for 8 s after a quality change or first
  load (up to 25 s while stationary chunk streaming drains, and 6 s after
  teleports/respawns), so transient build hitches do not slash the render
  scale and then take a minute of slow steps to recover. Below the low threshold (29 FPS unlocked, 26.5 FPS on
  locked-30 touch devices, where window counts jitter around the cap) it
  lowers the 3D render scale at once (drop is `(30 - fps) * 0.012`, clamped
  to 0.05-0.16, floor 35 %). At the floor, Low and Balanced step through 3
  trim levels (Low: view 470 -> 400 -> 330 -> 260 m, colliders 190 -> 150 ->
  115 -> 95 m, cars 10 -> 7 -> 5 -> 3, people 12 -> 10 -> 7 -> 5, rain
  320 -> 220 -> 150 -> 90 drops; Balanced starts at 620 m / 250 m / 13 cars
  / 14 people / 520 drops and trims likewise), and a tier that still cannot
  hold 30 FPS at full trim steps down a whole tier (High to Balanced to
  Low) and says so. Between the low and relax thresholds it holds the
  current settings, so the frame rate stays steady. It climbs back only
  after 4 s above 42 FPS unlocked (8 s above 50 FPS to give back view
  distance), or after 4-5 s of steadily holding the 30 FPS cap on locked
  touch devices (scale returns in +0.04 steps every 4 s there). Traffic evade/follow decisions and police sight raycasts
  run at about 20 Hz / 5 Hz per vehicle instead of every physics tick, and
  pedestrians re-check their footpath side at about 5 Hz, which frees CPU
  for the frame budget. Base 3D render scale is 55 % on Low, 66 % on touch
  Balanced and 78 % on touch High (100 % on desktop High); FXAA runs at every tier and MSAA is
  tier-gated (off on Low, 2x on desktop Balanced and touch High, 4x on
  desktop High).
- **Slower UI.** Speedometer, status card, crosshair and popups redraw at
  6-25 Hz instead of every frame, and the HUD text labels refresh 10 times a
  second instead of building new strings every frame. The corner minimap no
  longer clips roads or water inside `_draw`: every 0.18 s it clips the nearby
  roads (at most 140) and the water polygons to the circle once and caches
  them in pixel space around the centre. Each draw then only rotates and
  paints those cached lines; markers (home, shops, pin, objective) are placed
  from the same centre and heading on each draw (redrawn between refreshes
  only when the heading changes by more than 0.7 degrees).
  Water is clipped with a convex half-plane clip instead of a general polygon
  clip, and thin road lines are drawn without anti-aliasing. That removes the
  per-frame heap of polygon clipping that made the map lag on iPad.

The in-game **QUALITY: LOW / BALANCED / HIGH** option (pause menu or GFX
touch button) cycles all of this at runtime. An iPad or phone starts on
Balanced, locked at 30 FPS, the first time; desktop starts on High.
The renderer is the Mobile one with no volumetric effects; FXAA is
always on and MSAA follows the quality tier. For
speed: traffic cars, police cars, boats, Liam's house and shops are each
merged into one vertex-coloured mesh per object (`MeshKit`); pedestrians use
5 merged parts with limb shadows off.
