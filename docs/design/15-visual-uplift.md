# 15. Visual uplift

**[extends]** Make Banners & Boons look like a painted chronicle you can ride through. From a ridge you should know which road goes to market and who holds the crossing. Up close you should see how the bridge was built, what the wagons are carrying and which stones were replaced after the siege. The world should look as good on the way back, when the light, the traffic and the town may all have changed.

The existing game already has procedural terrain, instanced vegetation, repeating regional textures, lowland and highland building variations, and lighting and wet ground driven by the campaign clock and weather. Keep those as the starting point. The next leap comes from combining recognisable silhouettes, materials that respond to light, and scenes assembled around what people actually do there. The first comparison is the whole **Market to Highland** ride, from a shop interior to a view back down the valley. The same assets and placement rules apply in every campaign.

## Art direction at three distances

| Distance | What to compose | What the player should learn |
|---|---|---|
| Across the valley | Distinct ridge lines, a pale river ribbon, roof clusters, a tower breaking the skyline, large masses of woodland and cloud shadow | Where the road climbs, where a wheeled load can cross, which village the watch protects |
| From the saddle | Building profiles, field walls, canopies and gaps, clear road edges, smoke and heraldry | Where to shop or take shelter, which lane a wagon can use, whether a rider is a scout or a courier |
| On foot | Mortar, worn thresholds, beam joints, slate edges, ropes that attach to something, muddy ruts and tools appropriate to the trade | What this place makes, where traffic has been, which gate or device can be used |

Use broad painted shapes in colour and roughness, with brushwork visible on nearby surfaces. Let rock strata, roof edges and architecture supply most of the linework. Use warm local light for occupied rooms and cool sky bounce for shade. Facades should hold up at midday as well as at dusk. Keep terrain and cloth mostly subdued so banner shapes, signals and attack cues remain legible. A foggy valley can hide an army. The renderer and the rules for sight must agree on how close the player has to get.

## The first ride

| Stop | What to build | What to verify during play |
|---|---|---|
| **Stencrest market** | Lowland shop bay with a timber frame, lime plaster, clay tiles and a stone base. Extend it into a granary and street frontage with a loading yard, awnings and a sheltered scale. Light the interior from the door, windows and a practical lamp. | Spot the merchant from the street, walk in and back out at normal speed, and follow a wagon through the gate. Keep the shop entrance and market lane clear during loading. |
| **Road, river and bridge watch** | Blend a worn road crown into muddy verges. Add reed shelves, eroded banks, shallow stones, current seams and a waterfall where the terrain already warrants one. Give the crossing an arch or braced span appropriate to its width, a believable approach on both banks, a watch shelter and a signal mast. | Read the deck, ford and deep water in rain. Identify the garrison from the approach. Ride beside a supply wagon, then view the same crossing closed to traffic in a controlled save. |
| **Woodland and climb** | Group trees by canopy and slope. Frame the turn uphill with a break in the trees, exposed rock and a distant landmark. Dress gullies with windfall and ferns, and keep the uphill path distinct from game trails. | Read the main road without the gold overlay in clear weather. Find useful cover off the road. Watch a patrol disappear behind the same ground that blocks the player's view. |
| **Rohaven and the view back** | Build steep slate roofs with thick stone walls, recessed doors, a stepped lane, a yard behind a windbreak and a dry store. Break the village into terraces that follow the hill. Open a view back to the bridge and market from the last bend or the village edge. | Pick Rohaven out by roofline before reading its name. Reach its services on foot. Recognise the route back from above at noon and at dusk. |

The market gate at dusk with twenty people and an approaching storm is the first scene to finish to the intended standard. It tests sky, faces, wet materials, shadows, interiors and movement in one view. Put the same care into the bridge approach by daylight and the highland skyline. The route should feel continuous from either direction, including when the player leaves the road.

## Regional construction

Build a shared kit of walls, corners, openings, roof ends, retaining walls, eaves, yards and service props. Give each piece consistent dimensions, attachment points, texture scale, collision and lower-detail geometry. Compose from templates for what the building does. A granary needs a dry store and room to turn a cart. A watch needs a view of the road and a way to answer a signal. Vary the plot and additions before adding more recolours.

| Local building tradition | Shape and layout | Close-up materials and details |
|---|---|---|
| Lowland | Wider fronts, shaded shop bays, open courts, broad working yards and raised floors near wet ground | Lime plaster over timber, clay tile, stone at splash height, plank shutters, reed sheds |
| Highland | Compact stepped plots, steep roof pitches, short eaves, sheltered lanes and terraces cut into slopes | Dry stone and rough render, slate with exposed edges, thick thresholds, deep-set shutters, pegged timber |
| Shared river infrastructure | Deck and landing sized for the traffic, reinforced approaches, maintenance access and a view of both banks | Upstream cutwaters, rubbed parapets, flood marks, patched decking, painted or carved toll signs |

Extend the existing regional selection in stages. Let slope, exposure and floodplain shape plots and vernacular defaults. Let available stone, clay and lumber guide materials. Keep local craftsmanship separate from current political control. A disputed bridge can display new heraldry on the same masonry. A later repair may use imported wood, and a relocated household may build a lowland shop bay behind a highland stone front. Blend vegetation and ground continuously across the climb. Mix building elements plot by plot where the context supports them.

Reserve desert art for a later regional kit. The same layout and material rules should support a new climate and building tradition without making highland assets stand in for it.

## Surfaces, water and atmosphere

- **Ground.** Blend grass, soil, gravel and exposed rock from slope, drainage and land use. Use a large-scale colour layer to break up repetition across fields and finer maps for stone chips and clay near the player. Match cliff textures to the direction of the strata. Let road mesh, verges and ruts follow the same route the wagons use.
- **Buildings and props.** Start with plaster, timber, dry stone, fired tile, slate and packed earth. Author matching albedo, subtle normal and roughness maps at a shared physical scale. Use trim sheets for beams and roof edges, with decals for stains, cracks and soot. Give silhouettes real depth where the player sees edges and doorways.
- **Water.** Draw shallows, currents and foam along the same river shape the campaign uses. Place spray near falls and give the far view a simpler band of light and foam. When a new riverbed or flood state is available, update the shoreline and crossing cues with it. Keep the walkable deck, usable ford and slippery bank distinguishable even at low settings.
- **Sky and weather.** Shape light from sun angle, cloud and local fog. Place valley mist low and leave nearby paths readable when visibility allows. Wet slate, wool and mud respond differently to rain. Tie accumulation, puddles and melting to elapsed weather when the simulation tracks it. A clear day returning after a flood should leave watermarks behind.
- **Vegetation.** Build a small set of recognisable trees and undergrowth for each ecology. Vary age, clustering and lean. Instanced leaves and grass can sway while trunks and significant cover stay stable. Place greenery around paths, grazing and shade instead of scattering evenly across useful ground.

## People, armies and magic

After the route establishes the environment standard, build one authored humanoid rig and one horse rig. Prove foot placement on steps, weighted turns, mounting, cart hauling and a readable attack wind-up before expanding the wardrobe. Layer work clothes, regional textiles, equipment, rank badges and repairs over reusable bodies. A refugee can keep the clothes of home after taking work in another realm.

Make a convoy legible by its load, team and guards, and show waiting, unloading and turning back where those actions occur. For a distant host, use its formation, standards and spacing to communicate its identity and direction. Increase detail on nearer groups until individual soldiers, signals and equipment carry that information. Siege smoke and spell effects should leave gaps around gestures, exits and usable equipment. Establish a distinct preparation, active area and aftermath for each family of magic. A spell that freezes a playable crossing must give it the same visual language as a naturally usable ice route once the crossing is safe.

Carry the art direction onto the war map. Take coastlines, river courses, roof profiles and heraldry from the same world. Show observed and reported conditions with different marks and dates. A beautiful map should still let you tell a rumour of a closed bridge from the one you saw close this morning. See [Presentation](09-presentation.md) for the war table and the chronicle.

## Let events leave evidence

The simulation decides what the player can cross, buy, carry or hide behind. The view reads those facts. Fixed place identities and seeded construction keep the same buildings recognisable across visits and saves. Weather, repairs and ownership supply changes on top. When a change affects movement, update appearance, collision and route availability together.

| Event | Evidence on the ground | What to compare |
|---|---|---|
| Relief arrives or turns back | Loaded wagons queue at the gate. Inside, the same cargo is unloaded into a visible stockpile, or the yard stays short | The convoy's reported delivery and the actual stores |
| Control of the crossing changes | New heraldry and guard equipment over the original stonework. A lowered barrier or open lane reflects current access | Owner, watch staffing and passage for each side |
| A flood or siege damages a route | Debris, displaced decking or a broken parapet. A later repair records the material and workmanship available at the time | Visible breach, collision and the path taken by people and carts |
| A neighbourhood settles uphill | Old loom frames, cloth colours and shop fronts carried into buildings adapted to the slope | The families and trades that actually moved |

Start with the states already represented in the campaign, such as owners, active caravans, watch posts and weather. Use controlled saves for future cases from [The River War](13-the-river-war.md). In the long run, return to the same view a generation later. Trace a former road through old bridge abutments, re-used market stone and roofs built by apprentices whose teachers came across that bridge.

## Build order and review

1. **Establish the baseline.** Use the current route seed, 4242. Capture the shop, market gate, bridge approach, climb and village view. Record time, weather, camera, render settings and frame times. Use the existing [regional route and supply road playtests](../../README.md#tests) as starting points.
2. **Build the route end to end.** Finish one example of each major surface and one modular building for each regional style. Add the bridge and river materials, sky and lighting, then carry the same quality across the transitions. Use original or licensed source assets. Keep editable source files and licence records with the kit.
3. **Prove reuse and change.** Generate another lowland market and a highland village in an ordinary campaign, including a reverse journey and a mixed foothill settlement. Compare shots of the same crossing across weather and ownership changes and after loading a save. Walk and ride the route, test services and escort a wagon.
4. **Raise the ceiling.** Add authored movement, denser interiors, large formations, more expressive weather and historical damage and rebuilding as those systems come online. Use a blocked crossing and a busy siege to test the art when it carries the most information.

Keep a fixed capture set for clear midday, storm dusk and wet dawn, plus short riding and fighting clips. Review silhouettes in grayscale, heraldry under colour-vision simulation, and land-use cues with the map overlay off. Have fresh players try to find the shop, the open crossing and the uphill route. Check each functional cue on the lowest visual preset, including enemy silhouettes, attack warnings and cover.

Use the [foundations target](11-foundations.md#what-has-to-change-underneath) as a profiling goal. Record median and 95th-percentile frame time, streaming hitches and GPU memory on the route and in siege, with hardware and resolution attached. Scale foliage detail, shadow distance, reflections, fog and distant animation independently. Chunk culling, instancing and lower-detail silhouettes should preserve the composition and the campaign's rules at every quality level.
