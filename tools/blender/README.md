# Parts made in Blender

Python scripts that Blender runs without opening its window. Each writes a `.glb` under `assets/parts/`, and the game loads it
through [`src/gfx/parts.gd`](../../src/gfx/parts.gd). The scripts are the source: change a number and build again.

## Building

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 --python tools\blender\build.py
```

Then let Godot take in what changed, once (opening the editor does it too):

```powershell
godot --headless --path . --import
```

Add `-- --view builds\blender\parts.blend` to the first command for a file to open and turn about. `builds/` is not committed.

## Rules

| Rule | Why |
|---|---|
| Write in the game's coordinates: y up, front towards -z | The numbers match `src/gfx`, and `kit.py` turns them for Blender |
| A face names a slot (`wood`, `coat`), never a colour. `wood~2` is two steps lighter | The game paints it, so one part is many barrels or many people |
| Sizes match the drawing that a part replaces | Nothing that places furniture has to change |
| A person is six moving pieces (`head`, `body`, `leg`, `arm_l`, `fore_l`, and their mirrors), each about its joint | The game's walking and hand poses move them as they are |
| Eyes sit at `EYE` in `berta.py` | `Carved` adds the lids and brows there |
| Keep the old drawing in the game code | It is used when a file is missing, and `Parts.on = false` compares the two |

## Giving somebody a body of their own

Write their pieces (copy `berta.py`), add the call to `build.py`, and put `"parts": "their_name"` into the `look` in their file
under `content/people/`.

## If somebody edits a part by hand

Blender can open the `.glb`, and export over it. From then on that file is the source: take the part out of `build.py`, or the
next build writes over the work.

## Two sets

`assets/parts/` is the plain set, used by Light graphics. `assets/parts/fine/` is the detailed one, used by Balanced and Rich.
They have the same names, slots, sizes and pivots; `--test=parts` checks that. `fine.py` makes the detailed props, mostly by
running the plain drawings with `Part.fine` on, which rounds them. `fine_berta.py` cuts her again where rounding was not enough. Props stand about by the hundred, so keep each under about
2,500 triangles. A person who is one of a kind can have more.

To see the two side by side in the game's own painter (plain on the left), with a window:

```powershell
godot --path . -s tools/blender/look.gd -- props
```

`berta`, `face`, `turn`, `heads`, `swing`, `inn`, `rooms`, `wares`, `folk`, `faces` and `close` work in place of `props`. The picture goes to `builds/blender/`.

## The household set

`furniture.py` makes the furniture of a house and what stands on it, into `assets/parts/fine/room.glb`. It has no plain set:
Light graphics go on drawing these in code. A piece faces +z, as `Furnish` draws it (the other parts face -z), and takes the
floor that its entry in `HousePlan.FURNISH` gives it. Place one with `Parts.piece(b, "chest", p, yaw, paint)`.

- A lathed shape faces away from its axis. For the inside of a bowl or a pan use `dish`, or it is see-through from above.
- `-- inn`, `rooms` and `wares` show the set; add `old` to see the drawings it stands in for.

## Everybody else

`folk.py` makes townspeople, soldiers and the player as garments, limbs, heads, hair and hats, into
`assets/parts/fine/folk.glb`. [`src/gfx/figures.gd`](../../src/gfx/figures.gd) puts them together by the same rules as the code
drawings in `Models._human` and `Carved`, which Light graphics still use. A new outfit or haircut wants both.

- Heads are Berta's face, so her lids, brows and kettle hat serve everybody.
- The face has 15 rings: 11 is the brow, 12 the forehead, 14 the crown. `scalp` and `fringe` count in those.
- A townsperson is about 4,500 triangles. There can be sixty on screen, so think before adding.
- `-- folk` and `faces` line people up; add `back`, `old` or `troops`.

## The horse

`horse.py` makes it on the joints the code horse has (body, tail, four legs), into `assets/parts/fine/horse.glb`, so
`Models.pose_horse` gallops either. A rider sits at the same height on both. Cloth laid on the back goes through
`bulge`, or the haunches show through it. `-- horses` draws three; `-- horses old` draws the code ones.

## What people hold

`arms.py` makes weapons, shields, the tome, the arrow and the two tools into `assets/parts/fine/arms.glb`.
`Models.weapon` and its neighbours ask `Figures.held` first. The hand is the origin and a thing held low points along -z.
A name ending in 0, 1 or 2 is that grade of gear; a thing without a number looks the same at every grade. `-- arms`
lays them all out.

## What they fight

`beasts.py` makes the wolf, cave spider, skeleton, wraith and troll into `assets/parts/fine/beasts.glb`, on the joints the
code drawings have. `Figures.monster` puts them together and draws their glowing eyes and hands, so a head that moves
needs its lights moved too. `-- beasts` lines them up; add `back` or `old`.

## Out of doors

`outdoor.py` makes the wheel, carts, a wagon and its canvas, woodpiles, hay, beehives, a trough, a scarecrow, a fence panel, a
flower box and a rowboat, into `assets/parts/fine/outdoor.glb`. Each keeps the shape and orientation of its drawing in
`dressing.gd`, so a part placed with the same yaw stands where the drawing did. The game stretches the fence and the woodpile
to fit, and the rowboat's hull takes the `hull` paint. `-- outdoor` lines them up beside the code drawings (`old` for those alone).

## Market stall

`stalls.py` makes the frame of a market stall (counter, cloth fringe, posts) into `assets/parts/fine/stalls.glb`. The fringe takes
the stall colour as the `cloth` paint. The goods on the counter are still drawn in code. `-- stall` lines up two stalls.

## Tents and the pavilion

`tents.py` makes the cloth of a ridge tent and of the captain's pavilion into `assets/parts/fine/tents.glb`. The tent is made at its
nominal size (2.9 × 2.2 × 3.7) and `sites.gd` `tent()` stretches it to the size it is given, but only where the ground under its
four corners is level to 0.2 m; on a slope the code drawing stays, since one part cannot follow the ground. The poles, pegs and
guy ropes are always drawn in code. The pavilion is made at its real size. `-- tents` lines up two tents and a pavilion
beside the code (`old` for the code alone).

## The trader

`ships.py` makes the round-bellied trader at her moorings into `assets/parts/fine/ships.glb`: the hull, deck (planked in two
shades), rails, poop, hatch, mast, yard, stays, bowsprit, rudder and tiller. About 1,600 triangles. The hull is painted with the
`hull` slot, so each ship has its own colour. The sail and the flag stay in code, since they take the colours of the house that owns her.
The part closes the stern with a transom, which the code never had, and `sites.gd` `_ship_frame()` keeps the old drawing for
Light graphics. The mast, which the stays run to but the code never drew, is now drawn by both. `-- ships` lines one up beside
the code (`old` for the code alone).

## The small beasts

`critters.py` makes the hen, cat, dog, sheep, goat, cow, deer and rabbit of `src/world3d/critters.gd` into
`assets/parts/fine/critters.glb`: a body, a head and two pairs of legs for each, and a spots object for the black and white cow
and an antler object for the stag. The game does not skeleton these. Its vertex shader bends the legs and heads by the alpha of
each vertex colour, so the alpha is carried in the slot: `pelt`, `ink` and `tint` at 1 (never moved), `head*` at 0.8 (turns
about the neck), and `leg_a` at 0.6 and `leg_b` at 0.3 (the two diagonal pairs). `critters.gd` paints each slot with the colour
and alpha its code gives, and keeps the code drawing for Light graphics. The child is a person, not a beast, and stays in code.
`-- critters` lines up one of each kind beside the code (`old` for the code alone).

## The quay crane

`quay.py` makes the crane at the end of a pier (post, jib and hoist line) into `assets/parts/fine/quay.glb`. Its size does not
depend on the length of the pier, so it is the one quay fitting that is a part. The planks, piles, barrels, crates, sacks,
lanterns and nets stay in code: they vary with the pier, and the random draws that place them must keep their order. `-- quay`
lines the pier up beside the code (`old` for the code alone).

## Siege tower

`belfry.py` makes the frame of a siege tower (posts, floors, wet hides, side hides, roof, rungs) into `assets/parts/fine/belfry.glb`.
The pieces are made at unit size and `sites.gd` `belfry()` stretches the posts, hides and side hides to the tower's height. The
hides take a `hide` paint, which `belfry()` darkens per hide. `-- belfry` lines one up beside the code (`old` for the code alone).

## Siege engines

`siege.py` makes the ram, the counterweight thrower, the mantlet and the awning into `assets/parts/fine/siege.glb`, on the
shapes of [`sites.gd`](../../src/gfx/sites.gd). The awning takes its cloth colour as the `cloth` paint. `-- siege` lines them up
beside the code (`old` for the code alone).

## Camp, dungeon, shrine, home and yard

| Script | Makes | Matches |
|---|---|---|
| `camp.py` | spears, shields, fire and pot, target, gabion | `sites.gd` |
| `delve.py` | skull, bone, urn, bandit's bed, warden, fire basket, sconce | `deeps.gd` |
| `holy.py` | praying statue, offering, giant vertebra and skull | `marvels.gd` |
| `home.py` | armchair, side table, lectern, poor box, anvil, vault door, bale | `furnish.gd` |
| `yard.py` | brazier, windmill sails, lantern | `dressing.gd`, `regional_building.gd` |

`build.py -- --only home` builds one of these. `godot --path . -s tools/blender/sheet.gd -- home` puts each beside its code
drawing, front and back, in `builds/blender/`. `--test=alike` checks that they take the same room.

## Trees

`leafy.py` (oak, birch, apple) and `needled.py` (spruce, pine) make the first five trees that are drawn within 27 m of the player. They read
`data/trees.json`, which holds where `flora.gd` puts each trunk, bough and crown, so that a tree keeps its shape when
`src/world3d/thicket.gd` changes it for the detailed one. Change a tree in `flora.gd` and the file must be measured again.
The leaves are solid triangles; the foliage shader turns and drops them in autumn.

## Plants

The plants come in sets, each with one script here and one in `src/gfx/plants/`:

| Set | What is in it |
| --- | --- |
| `sward` | meadow grass (two forms), sedge |
| `glade` | foxgloves (purple, white), the hazel bush and the one in flower |
| `blooms` | poppy, ox-eye daisy, cornflower, buttercup, cow parsley, thistle |
| `copse` | fern, bracken, bluebells, wood anemones, bramble, holly, fly agarics and boletes |
| `hedge` | hawthorn in flower and in berry, rowan, gorse, broom, juniper |
| `mere` | reeds, bulrush, yellow iris, kingcup, bog cotton, alder, willow |
| `heath` | heather (in flower, and brown), bilberry, thrift, marram grass, sea holly, edelweiss, moss campion |
| `wold` | beech and copper beech, larch, poplar, dead tree, log, stump |
| `abroad` | date palms, olives, cypresses, agave, lavender, oleander, prickly pear |

**The script here** has `pieces()`, which returns one part per form, named kind and number: `fern0`, `poppy1`. `green.py` holds what
they share: leaf, blade, stem, blossom, bell, bud, bush. Draw fewer and bigger leaves: a plant is seen from standing height, and a
leaf under 2 cm across is a speck. Sizes are about one and a half times life. Ornaments grow out of a surface, never beside it.

**The script in `src/gfx/plants/`** says how many forms a kind has, the colour of every slot, and the most triangles a form may have. Its `draw()` is
the plain drawing, for Light graphics and for whatever stands further off. Both must fill the same room and have the same colours from
afar, or the change shows when you walk up to it. `--test=alike` checks the room, `sheet.gd` shows the colours.

The alpha of a colour says what it is made of, and the foliage shader goes by it: 1 is wood, `NEEDLE` keeps its colour in winter, `LEAF`
turns and falls, `REED`, `BLADE` and `PETAL` bend in the wind and shrink away in the distance. Soft plants use only the last three.
Every face is one sheet of triangles and is seen from both sides.

**Where they grow:** `GROWS` and `BETWEEN` in `flora.gd` for what stands in the land for good, and `SPREAD` in `plants.gd` for what comes up in
patches and has a season. `src/world3d/thicket.gd` swaps near ones for detailed ones: trees within 27 m, small plants within 16 m.
`--play=plants --look=1` takes three pictures in every kind of country (`--far-shore` for the other side of the sea, `--year=0.7` for
autumn, `--time` for what it costs).

`measure.gd` writes `data/trees.json` afresh after a tree in `flora.gd` has changed.

## Soft shading

`kit.py` darkens each corner of a part by how much of its own piece stands close over it, and writes that as vertex colour.
`Parts` multiplies the paint by it. It is worked out a piece at a time, so an arm that swings leaves no shadow behind on the
coat. Only corners carry it: a long plank whose four corners are all hidden comes out dark all over, so give it a row of
corners across the middle.
