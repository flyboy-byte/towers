# Where the art comes from

Every photograph in here is a free scan under **CC0 1.0** (public domain: use it for anything, no credit needed; it is given anyway, with thanks). Everything else was made for this game by the scripts in [`make/`](make/): the clothes, armour, weapons, horses, tack, trees, herbs, buildings, siege engines, smoke, flames and nets are nobody else's work and carry the game's own licence.

The scans were taken from packages that pass them on, because those have fixed versions; `make/fetch.sh` downloads the same ones and checks them. The links lead to the first publisher.

## Scans

| in the game | made from | by | licence |
|---|---|---|---|
| `land/turf`, `land/dry` | [Leafy Grass](https://polyhaven.com/a/leafy_grass) | Charlotte Baglioni, Poly Haven | [CC0](https://polyhaven.com/license) |
| `land/litter` | [Forest Ground 01](https://polyhaven.com/a/forrest_ground_01) | Rob Tuytel, Poly Haven | CC0 |
| `land/needles` | [Forest Ground 03](https://polyhaven.com/a/forrest_ground_03) | Rob Tuytel, Poly Haven | CC0 |
| `land/earth`, `land/mud`, `land/stubble` | [Ground 103](https://ambientcg.com/view?id=Ground103) | ambientCG | [CC0](https://docs.ambientcg.com/license/) |
| `land/gravel` | [Rocky Trail](https://polyhaven.com/a/rocky_trail) | Amal Kumar, Poly Haven | CC0 |
| `land/sand` | [Coast Sand 01](https://polyhaven.com/a/coast_sand_01) | Rob Tuytel, Poly Haven | CC0 |
| `land/rock` | [Mossy Rock](https://polyhaven.com/a/mossy_rock) | Rob Tuytel, Poly Haven | CC0 |
| `land/sky` | [Kloofendal 48d Partly Cloudy (Pure Sky)](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) | Greg Zaal, Jarod Guest, Poly Haven | CC0 |
| `land/tufts`, `land/herbs` (leaves only; flowers and stalks are drawn) | [Foliage 001](https://ambientcg.com/view?id=Foliage001), Leaf Sets [003](https://ambientcg.com/view?id=LeafSet003), [009](https://ambientcg.com/view?id=LeafSet009), [010](https://ambientcg.com/view?id=LeafSet010), [016](https://ambientcg.com/view?id=LeafSet016), [024](https://ambientcg.com/view?id=LeafSet024) | ambientCG | CC0 |
| `wood/oak`, `wood/thorn` | [Leaf Set 016](https://ambientcg.com/view?id=LeafSet016) | ambientCG | CC0 |
| `wood/maple` | [Leaf Set 010](https://ambientcg.com/view?id=LeafSet010) | ambientCG | CC0 |
| `wood/beech` | [Leaf Set 024](https://ambientcg.com/view?id=LeafSet024) | ambientCG | CC0 |
| `wood/hazel` | [Leaf Set 009](https://ambientcg.com/view?id=LeafSet009) | ambientCG | CC0 |
| `wood/pine` | twigs of [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) | Rob Tuytel, Rico Cilliers, Poly Haven | CC0 |
| `wood/fir` | twigs of [Fir Tree 01](https://polyhaven.com/a/fir_tree_01) | Rob Tuytel, Rico Cilliers, Poly Haven | CC0 |
| `wood/bark_oak`, `wood/bark_grey` | Bark [001](https://ambientcg.com/view?id=Bark001), [006](https://ambientcg.com/view?id=Bark006) | ambientCG | CC0 |
| `wood/bark_ridged` | [Bark Willow 02](https://polyhaven.com/a/bark_willow_02) | Charlotte Baglioni, Poly Haven | CC0 |
| `wood/bark_pine` | [Pine Bark](https://polyhaven.com/a/pine_bark) | Dimitrios Savva, Poly Haven | CC0 |
| `rock/` | three rocks of the [Mossy Rock Environment Pack](https://opengameart.org/content/mossy-rock-environment-pack) | rubberduck | CC0 |
| `built/ashlar`, `rubble`, `drystone`, `freestone`, `iron` | [Sandstone Cracks](https://polyhaven.com/a/sandstone_cracks), [Rock 05](https://polyhaven.com/a/rock_05), [Mossy Rock](https://polyhaven.com/a/mossy_rock) and [Rock Face 03](https://polyhaven.com/a/rock_face_03) | Rob Tuytel; the last Dario Barresi, Rico Cilliers; Poly Haven | CC0 |
| `built/plaster` | [Plaster Grey 04](https://polyhaven.com/a/plaster_grey_04) | Poly Haven | CC0 |
| `built/planks` | [Brown Planks 04](https://polyhaven.com/a/brown_planks_04) | Rob Tuytel, Poly Haven | CC0 |
| `built/timber`, `shingle`, `planks` | [Painted Wood 009 C](https://ambientcg.com/view?id=PaintedWood009C), [Wood 048](https://ambientcg.com/view?id=Wood048) | ambientCG | CC0 |
| `men/skin0` to `skin2` | MakeHuman's [system skins](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) | MakeHuman community | [CC0](https://static.makehumancommunity.org/about/license.html) |
| heads and hands in `men/men.bin`, and the body the clothes were cut over | MakeHuman's base mesh and targets | MakeHuman community | CC0 |

**What was done to them.** Grounds, barks and stones were brought to one light, one scale and the colours of one afternoon. Building stones were cut out of the rock scans one by one and laid in courses. Leaves were cut off their scans and set on twigs, and the twigs on trees that `trees.py` grew. The rocks were cut down to a few hundred triangles. The sun was taken out of the sky and the ground put under it. The MakeHuman body was shaped into grown men with beards, scars and hair, and dressed.

## Fonts

In `fonts/`, for the menus (`look.gd`). All under the SIL Open Font License 1.1, its text beside them. Taken from [google/fonts](https://github.com/google/fonts) (folder `ofl/`) on 2026-12-27 and cut down to Latin letters and a few signs with `pyftsubset`, hinting dropped.

| files | font | by |
|---|---|---|
| `grenze.ttf` | [Grenze Gotisch](https://github.com/Omnibus-Type/Grenze-Gotisch) | The Grenze Gotisch Project Authors (Omnibus-Type) |
| `fell.ttf`, `fell-italic.ttf` | [IM Fell English](https://github.com/google/fonts/tree/main/ofl/imfellenglish) | Igino Marini |
| `cinzel.ttf` | [Cinzel](https://github.com/NDISCOVER/Cinzel) | The Cinzel Project Authors |
| `garamond.ttf`, `garamond-italic.ttf` | [EB Garamond](https://github.com/octaviopardo/EBGaramond12) | The EB Garamond Project Authors |
| `barlow.ttf` | [Barlow Condensed SemiBold](https://github.com/jpt/barlow) | The Barlow Project Authors |

The pictures in `docs/art/ui-concepts/` were drawn for this game with these fonts and Cormorant Garamond, Jost and Courier Prime (also OFL, not shipped).

## No outside source

`men/`: every cloth, mail, leather, steel, fur and hair (`tiles.py`), every garment, helmet, shield and weapon (`dress.py`), and the horse with all it wears (`stable.py`). `wood/wood.bin` and the `far_` pictures of its trees. `built/thatch`, `hay`, `canvas`, `endgrain`, `wattle`. `land/drift`, `country`, `ripple`. All of `air/`.

## The packages the scans came in

| package | version | holds |
|---|---|---|
| npm `com.mavrodiev.asset-library` | 1.4.0 | Poly Haven grounds, rock and plaster at 1K, ambientCG wood, the sky, the rocks |
| npm `aframe-enviropacks` | 0.10.0 | Poly Haven rock, planks and forest ground at 2K |
| npm `webgpu-trees` | 0.5.4 | leaves and barks. It also holds AI-generated ones, marked in its `SOURCES.md`: **none of those are used** |
| npm `threejs-awesome-graphics-agent-skills` | 0.14.1 | ambientCG Ground 103 |
| npm `makehuman-data` | 0.0.2 | MakeHuman's skins |
| PyPI `anny` | 0.6.2 | MakeHuman's base mesh, targets and rig (its `LICENSE.md` keeps them under CC0) |
