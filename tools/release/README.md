# Packing the game for other people

The playtest build next door (`tools/playtest`) is for whoever works on the game: it takes pictures and writes a log all the time. This one is for friends. It opens with one double-click and writes no report unless somebody presses F9.

## Make one

1. Commit everything. Only what is committed is packed.
2. Give `config/version` in `project.godot` a new number. The script will not write over a version that already exists.
3. Run this in PowerShell:

```powershell
.\tools\release\Build.ps1 -GodotPath <path to the Godot console executable>
```

It writes `builds/Banners-and-Boons-<version>.zip` and prints its size and SHA-256.

## What is in it

| File | What it is |
|---|---|
| `Banners and Boons.exe` | the Godot engine as its makers signed it, under another name |
| `Banners and Boons.pck` | the game |
| `READ ME FIRST.txt` | how to start, the keys, F9, where saves are |
| `Licences` | Godot's licences and the credits for the recordings |

The engine looks for a pack with its own name beside it, so no script or console window is needed. Because the program is not changed, its signature still holds.

## What the script checks

- the signature of the engine
- that no file contains your user name, your folders, or your Git name and address
- that the packed game compiles, plays its loop test, and keeps its saves in a folder of its own (`%APPDATA%\Banners and Boons`)

If something is wrong it says "Do not send this one out" and makes no zip.

## Check by hand

Unpack the zip somewhere else and start it. Begin Market to Highland, save in a slot, quit, continue, press F9, and look in `Reports`. Then try it on a computer that has never had Godot on it.
