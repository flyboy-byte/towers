# Making the art

Everything in `fight/art/` can be made again from here. Nobody needs this to play; it is for changing how something looks. Where the scans come from is in [SOURCES.md](../SOURCES.md).

```sh
python3.13 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt      # Blender as a Python module, NumPy and a few more
./fetch.sh                           # the scans, about 540 MB, into in/ (checked, never run)
./build.sh                           # all of it, or one step: ./build.sh land
```

`build.sh` puts what it makes in the game, so `git diff --stat` shows what changed. The steps:

| step | makes | with |
|---|---|---|
| `land` | grounds, turf, herbs, water, sky | `land.py`, `swards.py`, `herbs.py`, `water.py`, `sky.py` |
| `wood` | leaves and bark, and the trees they hang on | `sprays.py`, `trees.py` |
| `far` | pictures of the trees for when they are far off, taken in the game itself (`GODOT=` names the program) | `bake_far.gd`, `faraway.py` |
| `rock` | three rocks | `rocks.py` |
| `built` | stone, timber, thatch, plaster and the like | `masonry.py` |
| `men` | bodies, faces, hair, clothes, armour, weapons | `dress.py` and what it calls, `skins.py`, `tiles.py`, `surfaces.py` |
| `horse` | the horse and its tack | `stable.py` and what it calls |
| `air` | smoke, flame, nets | `clouds.py`, `nets.py` |

**How a picture is kept.** `name.jpg` is the colour. `name_r.jpg` is its relief: red and green say which way the surface leans, blue how high it stands (on leaves and grass: what is leaf and what is air). `*.bin` holds shapes, packed by `pack.py` and read by `Men.read`. The `.gdignore` in `art/` keeps the editor from importing any of it.

**New clothes.** `dress.py` puts every garment, helmet, shield and weapon together (`clothes.py` cuts and hangs the coats; `plate.py`, `heads.py`, `arms.py` and `kit.py` make the rest) and gives it a name; `wardrobe.gd` says which kind of soldier wears it. What hides what is worked out for every set of clothes the game can put on a man, so after changing `wardrobe.gd` write that list again, with the names of any pieces that are new:

```sh
godot --headless --path ../.. -s "$PWD/outfits.gd" -- "$PWD/outfits.json" [new pieces]
```
