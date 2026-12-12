#!/usr/bin/env python3
import json
import os
import time
import urllib.request
from pathlib import Path

BASE = "https://api.solindex.net/api/v2/rovers/perseverance"
UA = "mars-perseverance-conky/1.0"
POLL = 1800


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=25) as response:
        return json.load(response)


def main():
    cache_home = Path(os.getenv("XDG_CACHE_HOME") or (Path.home() / ".cache"))
    cache_dir = cache_home / "conky" / "mars-perseverance"
    cache_dir.mkdir(parents=True, exist_ok=True)
    out = cache_dir / "status"

    while True:
        try:
            loc = fetch(BASE + "/location?latest=true")
            items = loc.get("items") or []
            if not items:
                raise RuntimeError("no latest location")

            item = items[0]
            tr = fetch(BASE + "/traverse")

            points = []
            for feature in tr.get("features") or []:
                geometry = feature.get("geometry") or {}
                for coord in geometry.get("coordinates") or []:
                    if isinstance(coord, (list, tuple)) and len(coord) >= 2:
                        points.append((float(coord[0]), float(coord[1])))

            if len(points) > 180:
                step = max(1, len(points) // 180)
                points = points[::step]

            latest = (float(item["lon"]), float(item["lat"]))
            if not points or points[-1] != latest:
                points.append(latest)
            if not points:
                points = [latest]

            fields = {
                "updated": loc.get("updated_at") or tr.get("updated_at") or "",
                "source_max_sol": str(tr.get("source_max_sol") or item.get("sol") or ""),
                "sol": str(item.get("sol", "")),
                "site": str(item.get("site", "")),
                "drive": str(item.get("drive", "")),
                "lat": f"{float(item.get('lat', 0)):.6f}",
                "lon": f"{float(item.get('lon', 0)):.6f}",
                "elev": f"{float(item.get('elev_geoid', 0)):.1f}",
                "tilt": f"{float(item.get('tilt', 0)):.1f}",
                "dist_total_m": f"{float(item.get('dist_total_m', 0)):.1f}",
                "path": " ".join(f"{lon:.6f},{lat:.6f}" for lon, lat in points),
            }

            tmp = out.with_suffix(".tmp")
            with open(tmp, "w") as handle:
                for key in ("updated", "source_max_sol", "sol", "site", "drive",
                            "lat", "lon", "elev", "tilt", "dist_total_m", "path"):
                    handle.write(f"{key}={fields[key]}\n")
            os.replace(tmp, out)
        except Exception as exc:
            print(f"{time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())} fetch failed: {exc}", flush=True)

        time.sleep(POLL)


if __name__ == "__main__":
    main()
