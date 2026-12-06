#!/usr/bin/env bash
# Rebuild world/port_melbourne.json from live OpenStreetMap data.
#
#   ./tools/fetch_world.sh
#
# Overpass instances are often busy; the script retries across mirrors.
# Data (c) OpenStreetMap contributors, ODbL 1.0 - see world/port_melbourne.json
# meta.attribution. Keep this attribution in anything you publish.
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

BBOX="-37.8780,144.8900,-37.8050,144.9620"

cat > "$TMP/map.overpass" <<EOF
[out:json][timeout:180];
(
  way["highway"]($BBOX);
  way["building"]($BBOX);
  way["natural"="water"]($BBOX);
  way["man_made"="pier"]($BBOX);
  way["railway"]($BBOX);
  way["landuse"~"industrial|commercial|retail|residential|port|railway|cemetery|grass|recreation_ground"]($BBOX);
);
out geom;
EOF

# Port Phillip Bay, as a water relation (no bbox on out: we need the whole ring)
cat > "$TMP/bay.overpass" <<'EOF'
[out:json][timeout:180];
rel(1221199);
out geom;
EOF

fetch_overpass() {
	local query="$1" out="$2"
	for attempt in 1 2 3 4 5; do
		for host in overpass-api.de z.overpass-api.de overpass.private.coffee; do
			echo "  $host (attempt $attempt)"
			curl -s --max-time 170 -A "port-melbourne-drive/1.0" \
				-H "Content-Type: application/x-www-form-urlencoded" \
				--data-binary "@$query" "https://$host/api/interpreter" -o "$out" || true
			if head -c 20 "$out" | grep -q '^{'; then
				return 0
			fi
			sleep 4
		done
		sleep 12
	done
	echo "Overpass is unavailable right now; try again later." >&2
	return 1
}

echo "Fetching Port Melbourne streets, buildings and water..."
fetch_overpass "$TMP/map.overpass" "$TMP/map.json"
echo "Fetching Port Phillip Bay outline..."
fetch_overpass "$TMP/bay.overpass" "$TMP/bay.json"

echo "Converting to the game world format..."
python3 tools/convert_osm.py "$TMP/map.json" "$TMP/bay.json" world/port_melbourne.json
echo "Done. world/port_melbourne.json and world/water_distance.png are up to date."
