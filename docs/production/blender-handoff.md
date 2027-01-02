# Blender parts: handoff

For whoever picks up the Blender work next, human or agent. Read this with [the production plan](README.md), [art tasks](art.md) and the workboard row "Models made in Blender" in [the workboard](../WORKBOARD.md). Written on `third-draft` at the end of the first pass.

## Where it lives

- Branch: `third-draft`, worktree `.claude\worktrees\towns`. The main folder is on `second-draft-bonus` and does not show these models until the branch is joined.
- Scripts: `tools/blender/` (read its [README](../../tools/blender/README.md) first; it has the rules).
- Output: `assets/parts/fine/*.glb` (detailed, used at Balanced and Rich) and `assets/parts/*.glb` (plain, used at Light).
- Game side: `src/gfx/parts.gd` loads and paints the parts; `src/gfx/figures.gd`, `carved.gd`, `furnish.gd`, `wares.gd`, `dressing.gd`, `models.gd` ask for them and fall back to the code drawing when a part is missing.

## Commands

Build every part (Blender 5.3, runs without a window):

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 --python tools\blender\build.py
```

Then let Godot take in the changes once:

```powershell
godot --headless --path . --import
```

Look at a set in the game's own painter (plain on the left, detailed on the right), for example `props`, `folk`, `horses`, `beasts`, `arms`, `inn`, `rooms`, `wares`:

```powershell
godot --path . -s tools/blender/look.gd -- props
```

Pictures go to `builds/blender/`, which is not committed.

Tests: `--test=parts` checks that the two sets have the same names, slots, sizes and pivots. The full suite was last run on a snapshot of `74882c6`: 195 tests, exit 0.

## What is done

Modelled in Blender, detailed set only unless noted:

| Set | Script | Covers |
|---|---|---|
| Household (`room.glb`) | `furniture.py` | Furniture of a house and what stands on it |
| Props (plain and detailed) | `fine.py` over `build.py` | Barrel, crate, sack, stool, pot |
| Berta (plain and detailed) | `berta.py`, `fine_berta.py` | Her head, lids, brows, plait, body |
| Townspeople, soldiers, player (`folk.glb`) | `folk.py` | Garments, limbs, heads, hair, hats |
| Horse (`horse.glb`) | `horse.py` | Body, tail, four legs, on the code horse's joints |
| Weapons, shields, tome, arrow, two tools (`arms.glb`) | `arms.py` | Grades 0–2 where the name says so |
| Wolf, cave spider, skeleton, wraith, troll (`beasts.glb`) | `beasts.py` | On the code drawings' joints; `Figures.monster` draws the glowing eyes and hands |
| Ram, counterweight thrower, mantlet, awning (`siege.glb`) | `siege.py` | Matches `sites.gd`. The thrower is about 2,700 triangles, the one prop above the usual limit |
| Stall frame: counter, cloth fringe, posts (`stalls.glb`) | `stalls.py` | Matches `sites.gd` `stall()`. The goods on the counter stay in code |
| Ridge tent cloth and the captain's pavilion (`tents.glb`) | `tents.py` | The tent is at its nominal size and `sites.gd` `tent()` stretches it; it is used only where the ground under it is level to 0.2 m, and the poles and guy ropes stay in code on sloped ground. The pavilion is at its real size. Poles, pegs and the flag stay in code |
| Trader at her moorings: hull, deck, rails, poop, hatch, mast, yard, stays, bowsprit, rudder (`ships.glb`) | `ships.py` | Matches `sites.gd` `ship()`, closed at the stern with a transom the code never had. About 1,600 triangles. The sail and flag stay in code, since they take the house's colours |
| Small beasts: hen, cat, dog, sheep, goat, cow, deer, rabbit (`critters.glb`) | `critters.py` | Bodies, heads and legs on the joints of `critters.gd`. The shader bends legs and heads by vertex alpha, so the alpha is carried by the slot (`leg_a` 0.6, `leg_b` 0.3, `head*` 0.8, body 1). 950 to 2,350 triangles a beast, the largest object being the sheep's body at about 1,300. The child stays in code, since it is a person |
| Quay crane: post, jib, hoist line (`quay.glb`) | `quay.py` | Matches `sites.gd` `quay()`; the size is the same whatever the length of the pier, so it is the one fitting that is a part. About 120 triangles |
| Siege tower frame: posts, floors, wet hides, side hides, roof, rungs (`belfry.glb`) | `belfry.py` | Made at unit size; `sites.gd` `belfry()` stretches posts, hides and side hides to the tower's height. Wheels, the pole and the flag stay in code |
| Wheel, cart, wagon and its canvas, woodpile, hay, beehives, trough, scarecrow, fence panel, flower box, rowboat (`outdoor.glb`) | `outdoor.py` | Matches `dressing.gd` in local shape and orientation; the game stretches fence and woodpile to fit. Cargo, flowers and the scarecrow's cloth arms stay in code |
| Spear stack, shields on a rail, cooking fire and pot, straw target, gabion (`camp.glb`) | `camp.py` | Matches `sites.gd`. 800 to 2,100 triangles each, a rail of shields 3,300 |
| Skull, long bone, urn, bandit's bed, stone warden, fire basket, sconce (`delve.glb`) | `delve.py` | Matches `deeps.gd` |
| Praying statue, offering bowl, and the vertebra and skull of the giant skeleton (`holy.glb`) | `holy.py` | Matches `marvels.gd`. The great skull is about 5,600 triangles; there is one |
| Armchair, side table, lectern, poor box, anvil, vault door, bale (`home.glb`) | `home.py` | The six things `furnish.gd` still drew with boxes |
| Brazier, windmill sails, hanging lantern (`yard.glb`) | `yard.py` | Matches `dressing.gd` and `regional_building.gd` |
| Oak, birch and apple (`leafy.glb`); spruce and pine (`needled.glb`) | `leafy.py`, `needled.py` | 2,500 to 4,000 triangles a tree, so only those within 34 m of the player: `src/world3d/thicket.gd` takes them out of the drawn-many-times trees and puts these in the same place. Layouts are in `data/trees.json`, measured from `flora.gd` |
| Nine sets of plants, 48 kinds in all: meadow grass and flowers, woodland floor, shrubs, waterside, heath and high ground, great trees and fallen wood, the far shore (`sward`, `glade`, `blooms`, `copse`, `hedge`, `mere`, `heath`, `wold`, `abroad`) | the same names, with `green.py` for leaves, stems and flowers | Each set has a plain drawing and its colours in `src/gfx/plants/`. Small plants are swapped within 20 m, trees within 34 m. 300 to 2,500 triangles a small plant, up to 5,200 a tree. See "Plants" in `tools/blender/README.md` |

Shelf and frame figures for these are in [chapter 27](../third-draft/27-made-of-parts.md). At Balanced the new sets cost about nothing in most places; sieges and one large town may be a few frames slower, inside run-to-run variation. Rich was not measured.

## Against the production plan

These are partial matches, not sign-offs.

- **A1** (repeatable export): the pipeline and the rules are in place. The review of the six existing files that A1 asks for is not recorded as run.
- **A2** (a working inn): the props and household set cover part of it. Check `furniture.py` for what already exists before modelling a trestle table, bench, cup, bread board, hearth tools, lantern or shutter.
- **P1** (Berta's face): fine_berta and the lids and brows are done. The photo comparison, hands and boot soles are not recorded.
- **P4** (gear and equipment): garments, weapons, the bow and the quiver are done. Grips and sockets for the armour and the bow are not, and nothing is rigged.
- **P5** (horse): the body, mane, saddle, bridle, barding, bags and blaze are done on the code joints (`horse.py`); wagons are in `outdoor.glb`. The articulated neck is not, and nothing is rigged.
- **P6** (more people and beasts): the monsters are done. The four named bosses, factions, older faces and more trades are not.

## Still drawn in code

The goods on a stall counter stay in code, since they differ by trade. The mill's walls (regional surfaces, which parts cannot carry). Quays: their planks, piles, barrels, crates, sacks, lanterns and nets vary with the length of the pier, so they stay in code; only the crane is a part. Barrows, caves and ruins, which are large and mostly built from terrain-like shapes; they were judged not worth it yet. Every tree more than 34 m away and every small plant more than 20 m away. The four named bosses, which are ordinary actors with existing figures, so their looks are a design choice.

## Rules to keep

- Write in the game's coordinates: y up, front towards -z. A face names a paint slot (`wood`, `coat`), never a colour. `wood~2` is two steps lighter.
- Sizes must match the drawing a part replaces. Nothing that places things should need to change.
- A part that is stretched needs `Basis(Vector3.UP, yaw) * Basis.from_scale(size)`. `.scaled(size)` stretches it along the world instead, and is wrong as soon as it is turned. `--test=alike` draws each part turned to catch this.
- `--test=alike` compares every drawing in `src/tests/drawn.gd` with its part: same room, no missing paint, triangles under its limit. Add new parts there.
- To look: `godot --path . -s tools/blender/sheet.gd -- <set or name>` puts the code drawing beside the part, front and back.
- Keep each prop under about 2,500 triangles. Props stand in hundreds. A unique person may have more.
- Every new part needs its code drawing kept as the fallback, which is what Light uses. The call pattern is `if Parts.put(...): return` before the old drawing.
- Tiled surfaces (`MB.surface` with a tile size) cannot take parts.
- A part edited by hand in Blender must come out of `build.py`, or the next build overwrites it.

## Git and joining

- Work on `third-draft`. Push it to `origin/third-draft` between stages without asking.
- `second-draft-bonus` is pushed only when finished work is joined into it (AGENTS.md). Ask before any push or merge into `main` or `second-draft`.
- Never use bare `git stash`. The stash list is shared with other worktrees.
- Commits end with the `Co-Authored-By` line the session gives you; PR descriptions end with the Claude Code line.

## Open questions for whoever reviews this

1. Should the outdoor set (carts, woodpiles and the rest) be detailed-only, as the household set is, or also plain? The current convention is detailed-only, so Light keeps the code drawings.
2. Rich has not been measured. Measure it before calling the cost settled.
3. Wagon wheels are left off the body on purpose, so they can turn. They are the `wheel` part, drawn by the caller at the wagon's wheel positions. Decide whether a turning wheel needs its own rotation pivot in the scene.
4. Berta's helmet hides the plait in the in-game shot. Check her in a view without the helmet before judging the hair.
