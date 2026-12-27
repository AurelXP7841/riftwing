#!/usr/bin/env bash
# Télécharge textures et ciels CC0 de https://polyhaven.com dans assets/ (utilisé par la CI).
set -euo pipefail
mkdir -p assets
BASE=https://dl.polyhaven.org/file/ph-assets
get() { curl -fsSL --retry 3 -A "RiftWing-build/1.0 (github.com/AurelXP7841/riftwing)" -o "assets/$1" "$2"; echo "$1 ok"; }
tex() { get "$1.jpg" "$BASE/Textures/jpg/2k/$2/$2_$3_2k.jpg"; }

tex rock_diff rock_face diff
tex rock_nor rock_face nor_gl
tex grass_diff forrest_ground_01 diff
tex grass_nor forrest_ground_01 nor_gl
tex snow_diff snow_02 diff
tex sand_diff coast_sand_01 diff

sky() {
	get "sky_$1.hdr" "$BASE/HDRIs/hdr/2k/$2_2k.hdr"
	# Sans perte : la compression HDR n'est pas fiable sur tous les GPU mobiles.
	printf '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\n' > "assets/sky_$1.hdr.import"
}
sky day kloofendal_48d_partly_cloudy_puresky
sky sunset qwantani_sunset_puresky
sky dusk kloppenheim_02_puresky
