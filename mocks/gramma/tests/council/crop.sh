#!/bin/sh
# Fixed close-ups of each screen, at twice the size, into $1/crops.
r="$1"; mkdir -p "$r/crops"
c() { sips -c $3 $4 --cropOffset $1 $2 "$r/$5.png" --out "$r/crops/$5.png" >/dev/null && sips -Z $(( $4 * 2 )) "$r/crops/$5.png" >/dev/null; }
c 70 1080 300 760 01-chooser
c 70 1080 300 760 02-chooser-typing
c 70 1080 300 760 03-chooser-passed
