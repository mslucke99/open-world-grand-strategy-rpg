"""Makes every part and writes it under assets/parts. See README.md here.

    blender --background --factory-startup --python-exit-code 1 --python tools/blender/build.py -- [--view FILE.blend] [--only camp,yard]

--only makes those detailed sets and leaves every other file alone. Use it while you work on one: a whole build writes them all.
"""
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
sys.dont_write_bytecode = True

import kit      # noqa: E402
import props    # noqa: E402
import berta    # noqa: E402
import fine     # noqa: E402
import fine_berta  # noqa: E402
import furniture   # noqa: E402
import folk        # noqa: E402
import horse       # noqa: E402
import arms        # noqa: E402
import beasts      # noqa: E402
import outdoor     # noqa: E402
import siege       # noqa: E402
import stalls      # noqa: E402
import belfry      # noqa: E402
import tents       # noqa: E402
import ships       # noqa: E402
import quay        # noqa: E402
import critters    # noqa: E402
import importlib  # noqa: E402

# the newer detailed sets: each is a script here with pieces(), and goes to fine/<name>.glb
NEWER = ["camp", "delve", "holy", "home", "yard", "leafy", "needled",
         "sward", "glade", "blooms", "copse", "hedge", "mere", "heath", "wold", "abroad"]  # the last nine are plants

out = os.path.normpath(os.path.join(here, "..", "..", "assets", "parts"))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def newer(names):
    kit.Part.fine = True
    for name in names:
        if os.path.exists(os.path.join(here, name + ".py")):
            kit.write(importlib.import_module(name).pieces(), os.path.join(out, "fine", name + ".glb"))
        else:
            print("NOT MADE YET: " + name)
    kit.Part.fine = False


if "--only" in args:
    newer(args[args.index("--only") + 1].split(","))
    sys.exit(0)

made = {name: make() for name, make in props.ALL.items()}
for name, part in made.items():
    kit.write([part], os.path.join(out, name + ".glb"))
her = berta.pieces()
kit.write(her, os.path.join(out, "berta.glb"))

# the detailed set, beside the plain one
kit.Part.fine = True
for name, make in fine.ALL.items():
    kit.write([make()], os.path.join(out, "fine", name + ".glb"))
kit.write(fine_berta.pieces(), os.path.join(out, "fine", "berta.glb"))
# the furniture, in the detailed set only: Light graphics go on drawing it in code
room = furniture.pieces()
kit.STANDS |= {p.name for p in room[:len(furniture.STANDING)]}
kit.write(room, os.path.join(out, "fine", "room.glb"))
# and everybody else, the same way: Light graphics draw them in code
kit.write(folk.pieces(), os.path.join(out, "fine", "folk.glb"))
kit.write(horse.pieces(), os.path.join(out, "fine", "horse.glb"))
kit.write(arms.pieces(), os.path.join(out, "fine", "arms.glb"))
kit.write(beasts.pieces(), os.path.join(out, "fine", "beasts.glb"))
kit.write(outdoor.pieces(), os.path.join(out, "fine", "outdoor.glb"))
kit.write(siege.pieces(), os.path.join(out, "fine", "siege.glb"))
kit.write(stalls.pieces(), os.path.join(out, "fine", "stalls.glb"))
kit.write(belfry.pieces(), os.path.join(out, "fine", "belfry.glb"))
kit.write(tents.pieces(), os.path.join(out, "fine", "tents.glb"))
kit.write(ships.pieces(), os.path.join(out, "fine", "ships.glb"))
kit.write(quay.pieces(), os.path.join(out, "fine", "quay.glb"))
kit.write(critters.pieces(), os.path.join(out, "fine", "critters.glb"))
newer(NEWER)

if "--view" in args:
    shown = [(part, (i * 1.2 - 2.4, 0.0, 0.0)) for i, part in enumerate(made.values())]
    for part in her:
        shown.append((part, kit.add(berta.JOINTS[part.name], (0.0, 0.0, 1.6))))
    second = kit.Part("leg_r")
    second.tris = her[2].tris
    shown.append((second, (0.135, 0.80, 1.6)))
    kit.view(shown, os.path.abspath(args[args.index("--view") + 1]))
