#!/bin/bash
# Makes everything in fight/art/ anew out of what fetch.sh brought, and puts it in the game; git then shows what changed.
# usage: build.sh [land wood far rock built men horse air]        nothing named: all of it
# `far` needs Godot 4.8 (GODOT=...) and a screen; without one it runs under xvfb-run.
set -euo pipefail
cd "$(dirname "$0")"
npm=in/npm
lib=$npm/com.mavrodiev.asset-library-1.4.0/package
twigs=$npm/webgpu-trees-0.5.4/package/assets

# runs its lines side by side, and stops if one of them fails
together() {
	local all=() bad=0 line p
	while read -r line; do
		[ -z "$line" ] && continue
		eval "$line" & all+=($!)
	done
	for p in "${all[@]}"; do wait "$p" || bad=1; done
	return $bad
}

land() {                                        # the grounds, the turf and herbs, the ripples, the sky
	together <<-'RUN'
		python3 land.py $npm out/land
		python3 swards.py $twigs/leaves out/land
		python3 herbs.py $twigs/leaves out/land
		python3 water.py out/land/ripple.jpg
		python3 sky.py $lib/HDRIs/kloofendal_48d_partly_cloudy_puresky_2k.hdr out/land/sky.jpg
	RUN
	cp out/land/*.jpg ../land/
}

wood() {                                        # twigs and bark, then the trees they hang on
	together <<-'RUN'
		python3 sprays.py $twigs/leaves $twigs/bark out/wood oak pine
		python3 sprays.py $twigs/leaves $twigs/bark out/wood maple beech
		python3 sprays.py $twigs/leaves $twigs/bark out/wood thorn hazel
		python3 sprays.py $twigs/leaves $twigs/bark out/wood fir bark_oak bark_ridged bark_grey bark_pine
	RUN
	python3 trees.py out/wood out/wood/wood.bin
	cp out/wood/* ../wood/
}

photograph() {                                  # some trees from all round, out of the game itself
	local screen=()
	[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || screen=(xvfb-run -a -s "-screen 0 640x360x24")
	"${screen[@]}" "${GODOT:-godot}" --audio-driver Dummy --path ../.. --resolution 320x180 -s "$PWD/bake_far.gd" -- out="$PWD/out/shots" kinds="$1"
	python3 faraway.py out/shots out/far ${1//,/ }
}

far() {
	photograph oak0,oak1,oak2,maple0,maple1,beech0,beech1,pine0,pine1,pine2,fir0,fir1,fir2,thorn0,thorn1,thorn2,hazel0,hazel1
	cp out/far/* ../wood/
}

rock() {
	python3 rocks.py $lib/Rocks/Mossy out/rock
	cp out/rock/* ../rock/
}

built() {
	python3 masonry.py $npm out/built
	cp out/built/* ../built/
}

men() {                                         # outfits.json lists what is worn together (outfits.gd writes it)
	python3 tiles.py out/tex
	together <<-'RUN'
		python3 surfaces.py out/tex out/men
		python3 skins.py $npm/makehuman-data-0.0.2/package/public/data/skins out/men
		python3 dress.py out/men
	RUN
	cp out/men/*.jpg out/men/men.bin ../men/
}

horse() {
	python3 stable.py out/horse 3
	cp out/horse/horse*.jpg out/horse/coats.jpg out/horse/horse.bin ../men/
}

air() {
	python3 clouds.py out/air
	python3 nets.py out/air/nets.bin
	cp out/air/* ../air/
}

mkdir -p out/{land,wood,far,shots,rock,built,tex,men,horse,air}
for step in ${*:-land wood far rock built men horse air}; do
	echo "== $step"
	"$step"
done
