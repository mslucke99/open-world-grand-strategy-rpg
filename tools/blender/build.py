"""Makes every part and writes it under assets/parts. See README.md here.

    blender --background --factory-startup --python-exit-code 1 --python tools/blender/build.py -- [--view FILE.blend]
"""
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
sys.dont_write_bytecode = True

import kit      # noqa: E402
import props    # noqa: E402
import berta    # noqa: E402

out = os.path.normpath(os.path.join(here, "..", "..", "assets", "parts"))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

made = {name: make() for name, make in props.ALL.items()}
for name, part in made.items():
    kit.write([part], os.path.join(out, name + ".glb"))
her = berta.pieces()
kit.write(her, os.path.join(out, "berta.glb"))

if "--view" in args:
    shown = [(part, (i * 1.2 - 2.4, 0.0, 0.0)) for i, part in enumerate(made.values())]
    for part in her:
        shown.append((part, kit.add(berta.JOINTS[part.name], (0.0, 0.0, 1.6))))
    second = kit.Part("leg_r")
    second.tris = her[2].tris
    shown.append((second, (0.135, 0.80, 1.6)))
    kit.view(shown, os.path.abspath(args[args.index("--view") + 1]))
