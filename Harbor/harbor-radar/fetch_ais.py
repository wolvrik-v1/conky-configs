#!/usr/bin/env python3

import json
import math
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone

HOME = os.path.expanduser("~")
XDG_CACHE = os.environ.get("XDG_CACHE_HOME") or os.path.join(HOME, ".cache")
CACHE_DIR = os.path.join(XDG_CACHE, "conky", "harbor-radar")
STATUS_PATH = os.path.join(CACHE_DIR, "status.json")

STATION_NAME = os.environ.get("HARBOR_RADAR_NAME", "Presque Isle")
STATION_LAT = float(os.environ.get("HARBOR_RADAR_LAT", "42.156"))
STATION_LON = float(os.environ.get("HARBOR_RADAR_LON", "-80.101"))
FETCH_RANGE_NM = float(os.environ.get("HARBOR_RADAR_FETCH_NM", "85"))
MAX_AGE_MIN = int(os.environ.get("HARBOR_RADAR_MAX_AGE_MIN", "45"))
POLL_SECONDS = float(os.environ.get("HARBOR_RADAR_POLL", "60"))
UA = "harbor-radar-conky/1.0 (+https://openwaters.io/ais/; personal conky widget)"

API_BASE = "https://ais.openwaters.io/v1/vessels"


def nm_to_deg_lat(nm):
    return nm / 60.0


def nm_to_deg_lon(nm, lat):
    c = math.cos(math.radians(lat))
    if abs(c) < 1e-6:
        c = 1e-6
    return nm / (60.0 * c)


def bbox_for(lat, lon, nm):
    dlat = nm_to_deg_lat(nm)
    dlon = nm_to_deg_lon(nm, lat)
    return (lat - dlat, lon - dlon, lat + dlat, lon + dlon)


def haversine_nm(lat1, lon1, lat2, lon2):
    r_nm = 3440.065
    p1 = math.radians(lat1)
    p2 = math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r_nm * math.asin(min(1.0, math.sqrt(a)))


def bearing_deg(lat1, lon1, lat2, lon2):
    p1 = math.radians(lat1)
    p2 = math.radians(lat2)
    dl = math.radians(lon2 - lon1)
    x = math.sin(dl) * math.cos(p2)
    y = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl)
    b = math.degrees(math.atan2(x, y))
    return (b + 360.0) % 360.0


def parse_seen(value):
    if not value:
        return None
    try:
        if value.endswith("Z"):
            value = value[:-1] + "+00:00"
        dt = datetime.fromisoformat(value)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    except Exception:
        return None


def age_seconds(value, now):
    dt = parse_seen(value)
    if dt is None:
        return None
    return max(0.0, (now - dt).total_seconds())


def clean_text(value, limit=28):
    if value is None:
        return ""
    text = str(value).strip()
    if not text:
        return ""
    out = []
    for ch in text:
        o = ord(ch)
        if ch == "\n" or ch == "\r" or ch == "\t":
            out.append(" ")
        elif 32 <= o <= 126:
            out.append(ch)
        elif o >= 160:
            out.append(ch)
    text = "".join(out).strip()
    if len(text) > limit:
        text = text[: limit - 3].rstrip() + "..."
    return text


def as_float(value):
    try:
        if value is None or value == "":
            return None
        n = float(value)
        if math.isnan(n) or math.isinf(n):
            return None
        return n
    except Exception:
        return None


def as_int(value):
    try:
        if value is None or value == "":
            return None
        return int(value)
    except Exception:
        return None


def fetch_vessels():
    minlat, minlon, maxlat, maxlon = bbox_for(STATION_LAT, STATION_LON, FETCH_RANGE_NM)
    params = {
        "bbox": "%.6f,%.6f,%.6f,%.6f" % (minlat, minlon, maxlat, maxlon),
        "max_age": "%dm" % MAX_AGE_MIN,
    }
    url = API_BASE + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        data = json.loads(resp.read().decode("utf-8", errors="replace"))
    return data


def normalize(data):
    now = datetime.now(timezone.utc)
    features = data.get("features") or []
    vessels = []
    for feat in features:
        if not isinstance(feat, dict):
            continue
        props = feat.get("properties") or {}
        geom = feat.get("geometry") or {}
        coords = geom.get("coordinates") or []
        if len(coords) < 2:
            continue
        lon = as_float(coords[0])
        lat = as_float(coords[1])
        if lat is None or lon is None:
            continue
        if abs(lat) > 90 or abs(lon) > 180:
            continue
        dist = haversine_nm(STATION_LAT, STATION_LON, lat, lon)
        if dist > FETCH_RANGE_NM + 1:
            continue
        seen = props.get("seen")
        age_s = age_seconds(seen, now)
        name = clean_text(props.get("name") or props.get("mmsi") or "UNKNOWN", 24)
        vessels.append({
            "mmsi": str(props.get("mmsi") or feat.get("id") or ""),
            "name": name,
            "lat": round(lat, 6),
            "lon": round(lon, 6),
            "sog": as_float(props.get("sog")),
            "cog": as_float(props.get("cog")),
            "heading": as_float(props.get("heading")),
            "type": as_int(props.get("type")),
            "flag": clean_text(props.get("flag"), 4),
            "dest": clean_text(props.get("destination"), 24),
            "eta": clean_text(props.get("eta"), 16),
            "nav_status": as_int(props.get("nav_status")),
            "dist_nm": round(dist, 2),
            "bearing_deg": round(bearing_deg(STATION_LAT, STATION_LON, lat, lon), 1),
            "age_s": int(age_s) if age_s is not None else None,
            "seen": clean_text(seen, 32),
            "source": clean_text(props.get("source"), 16),
        })
    vessels.sort(key=lambda v: (v["dist_nm"], v["name"]))
    return {
        "updated": int(now.timestamp()),
        "updated_iso": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "station": {"name": STATION_NAME, "lat": STATION_LAT, "lon": STATION_LON},
        "range_nm": 60,
        "ranges_nm": [40, 60, 80],
        "fetch_range_nm": FETCH_RANGE_NM,
        "max_age_min": MAX_AGE_MIN,
        "source": "Open Waters AIS",
        "source_url": "https://openwaters.io/ais/",
        "attribution": "Open Waters AIS (https://openwaters.io/ais/)",
        "vessel_count": len(vessels),
        "vessels": vessels,
        "error": "",
    }


def write_atomic(path, payload):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")
    os.replace(tmp, path)


def main():
    os.makedirs(CACHE_DIR, exist_ok=True)
    last_good = None
    while True:
        try:
            data = normalize(fetch_vessels())
            last_good = data
            write_atomic(STATUS_PATH, data)
        except Exception as exc:
            now = datetime.now(timezone.utc)
            payload = {
                "updated": int(now.timestamp()),
                "updated_iso": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
                "station": {"name": STATION_NAME, "lat": STATION_LAT, "lon": STATION_LON},
                "range_nm": 60,
                "ranges_nm": [40, 60, 80],
                "fetch_range_nm": FETCH_RANGE_NM,
                "max_age_min": MAX_AGE_MIN,
                "source": "Open Waters AIS",
                "source_url": "https://openwaters.io/ais/",
                "attribution": "Open Waters AIS (https://openwaters.io/ais/)",
                "vessel_count": len((last_good or {}).get("vessels") or []),
                "vessels": (last_good or {}).get("vessels") or [],
                "error": clean_text(str(exc), 120),
            }
            write_atomic(STATUS_PATH, payload)
        time.sleep(POLL_SECONDS)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
