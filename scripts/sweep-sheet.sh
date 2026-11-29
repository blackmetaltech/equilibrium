#!/usr/bin/env zsh
# scripts/sweep-sheet.sh <shots_dir> <sheet.jpg> <LEVEL...> : tile the labelled JPEGs of scripts/sweep-shot.sh, one row per level (open | mid | result,
# or whatever phases exist for it), 3 across, 1932 px wide, JPEG.
S=${1:?shots}; out=${2:?sheet}; shift 2
files=()
for L in $@; do for P in open mid result fail; do [[ -f $S/$L-$P.jpg ]] && files+=$S/$L-$P.jpg; done; done
(( ${#files} )) || { echo "nothing to tile"; exit 1; }
magick montage $files -tile 3x -geometry +2+2 -background '#111' -quality 80 $out && identify -format "%f %wx%h\n" $out
