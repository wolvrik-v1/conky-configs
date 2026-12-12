#!/usr/bin/env python3
import csv
import datetime
import io
import json
import math
import os
import re
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

SOL_INDEX = "https://api.solindex.net/api/v2/rovers/perseverance/weather"
PDS_ROOT = "https://pds-atmospheres.nmsu.edu/PDS/data/PDS4/Mars2020/mars2020_meda"
PDS_DERIVED_ROOT = PDS_ROOT + "/data_derived_env"
PDS_CALIBRATED_ROOT = PDS_ROOT + "/data_calibrated_env"
PDS_INVENTORY = PDS_DERIVED_ROOT + "/collection_meda_data_derived_env_inventory.csv"
UA = "mars-weather-conky/2.0"
POLL = int(os.environ.get("MARS_WEATHER_POLL", "21600"))
BACKFILL = max(1, int(os.environ.get("MARS_WEATHER_BACKFILL", "40")))
WORKERS = max(1, int(os.environ.get("MARS_WEATHER_WORKERS", "6")))
SUMMARY_NAME = "pds_summary.json"

_GROUPS = None


class Stat:
    __slots__ = ("n", "total", "lo", "hi")

    def __init__(self):
        self.n = 0
        self.total = 0.0
        self.lo = None
        self.hi = None

    def add(self, value):
        if value is None:
            return
        self.n += 1
        self.total += value
        if self.lo is None or value < self.lo:
            self.lo = value
        if self.hi is None or value > self.hi:
            self.hi = value

    def mean(self):
        return self.total / self.n if self.n else None


def cache_dir():
    root = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
    path = os.path.join(root, "conky", "mars-weather")
    os.makedirs(path, exist_ok=True)
    return path


def fetch_text(url, timeout=60, tries=3, accept="text/csv,*/*"):
    last = None
    for attempt in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": accept})
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return resp.read().decode("utf-8", "replace")
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            last = exc
            if attempt + 1 < tries:
                time.sleep(1.5 * (attempt + 1))
    raise last


def fetch_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=35) as resp:
        return json.load(resp)


def num(value):
    if value is None:
        return None
    try:
        v = float(value)
    except (TypeError, ValueError):
        return None
    return v if math.isfinite(v) else None


def fnum(value, digits=1):
    v = num(value)
    if v is None:
        return ""
    return f"{v:.{digits}f}"


def season_name(ls):
    try:
        v = float(ls) % 360.0
    except (TypeError, ValueError):
        return ""
    if v < 90:
        return "NORTHERN SPRING"
    if v < 180:
        return "NORTHERN SUMMER"
    if v < 270:
        return "NORTHERN AUTUMN"
    return "NORTHERN WINTER"


def write_atomic(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def write_json(path, data):
    write_atomic(path, json.dumps(data, sort_keys=True, separators=(",", ":")) + "\n")


def load_json(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def pds_groups():
    global _GROUPS
    if _GROUPS is not None:
        return _GROUPS
    html = fetch_text(PDS_DERIVED_ROOT + "/", accept="text/html,*/*")
    groups = sorted({(int(a), int(b)) for a, b in re.findall(r"sol_(\d{4})_(\d{4})/", html)})
    if not groups:
        raise RuntimeError("no PDS environment groups found")
    _GROUPS = groups
    return groups


def pds_group(sol):
    for lo, hi in pds_groups():
        if lo <= sol <= hi:
            return f"sol_{lo:04d}_{hi:04d}"
    raise RuntimeError(f"no PDS group for sol {sol}")


def pds_dirs(sol):
    group = pds_group(sol)
    return f"{PDS_DERIVED_ROOT}/{group}/sol_{sol:04d}", f"{PDS_CALIBRATED_ROOT}/{group}/sol_{sol:04d}"


def pds_file(sol, kind):
    s = f"{sol:04d}"
    if kind == "ps":
        return f"WE__{s}___________DER_PS__________________P01.CSV"
    if kind == "rhs":
        return f"WE__{s}___________DER_RHS_________________P01.CSV"
    if kind == "tirs":
        return f"WE__{s}___________CAL_TIRS________________P01.CSV"
    if kind == "meta":
        return f"WE__{s}___________DER_PS__________________P01.xml"
    raise ValueError(kind)


def available_sols():
    text = fetch_text(PDS_INVENTORY, accept="text/csv,*/*")
    sols = sorted({int(m) for m in re.findall(r"we__(\d{4})___________der_ps", text, re.I)})
    if not sols:
        raise RuntimeError("no PDS derived pressure products found")
    return sols


def pds_meta(sol):
    derived, _ = pds_dirs(sol)
    xml = fetch_text(derived + "/" + pds_file(sol, "meta"), accept="application/xml,text/xml,*/*")
    date_m = re.search(r"<start_date_time>([^<]+)</start_date_time>", xml)
    ls_m = re.search(r"<(?:\w+:)?start_solar_longitude[^>]*>([^<]+)</(?:\w+:)?start_solar_longitude>", xml)
    earth_date = date_m.group(1)[:10] if date_m else ""
    ls = num(ls_m.group(1)) if ls_m else None
    return {"earth_date": earth_date, "ls": ls, "season": season_name(ls)}


def summarize_sol(sol):
    derived, cal = pds_dirs(sol)
    air = Stat()
    ground = Stat()
    pressure = Stat()
    humidity = Stat()
    hours = set()
    tirs_rows = 0

    tirs = fetch_text(cal + "/" + pds_file(sol, "tirs"))
    for row in csv.DictReader(io.StringIO(tirs)):
        tirs_rows += 1
        sun_ok = row.get("SUN_OUTSIDE_TIRS_FOV") == "1"
        still_ok = row.get("ROVER_STILL") == "1"
        if not (sun_ok and still_ok):
            continue
        a = num(row.get("AIR_TEMP"))
        if a is not None and 0 < a < 1000:
            air.add(a - 273.15)
            lmst = row.get("LMST") or ""
            hm = re.search(r"M(\d{2}):", lmst)
            if hm:
                hours.add(int(hm.group(1)))
        if row.get("TIRS_GROUND_FOOTPRINT_NOT_IN_SHADOW") == "1":
            g = num(row.get("GROUND_TEMP"))
            if g is not None and 0 < g < 1000:
                ground.add(g - 273.15)

    ps = fetch_text(derived + "/" + pds_file(sol, "ps"))
    for row in csv.DictReader(io.StringIO(ps)):
        p = num(row.get("PRESSURE"))
        if p is not None and 0 < p < 2000:
            pressure.add(p)

    rhs = fetch_text(derived + "/" + pds_file(sol, "rhs"))
    for row in csv.DictReader(io.StringIO(rhs)):
        h = num(row.get("LOCAL_RELATIVE_HUMIDITY"))
        if h is not None and 0 <= h <= 100:
            humidity.add(h)

    coverage = round(100.0 * air.n / tirs_rows) if tirs_rows else 0
    return {
        "sol": sol,
        "air_min": air.lo,
        "air_max": air.hi,
        "air_mean": air.mean(),
        "pressure_min": pressure.lo,
        "pressure_max": pressure.hi,
        "pressure_mean": pressure.mean(),
        "humidity_mean": humidity.mean(),
        "humidity_max": humidity.hi,
        "ground_min": ground.lo,
        "ground_max": ground.hi,
        "ground_mean": ground.mean(),
        "hours": len(hours),
        "coverage_pct": coverage,
    }


def series_row(item):
    return ",".join([
        str(item.get("sol", "")),
        fnum(item.get("air_min")),
        fnum(item.get("air_max")),
        fnum(item.get("air_mean")),
        fnum(item.get("pressure_mean")),
    ])


def pds_payload():
    cache_path = os.path.join(cache_dir(), SUMMARY_NAME)
    cache = load_json(cache_path)
    sols = available_sols()
    latest = max(sols)
    target = sols[-BACKFILL:]

    missing = [sol for sol in target if str(sol) not in cache]
    if missing:
        print(f"{utc_stamp()} pds: fetching {len(missing)} sols", flush=True)
        with ThreadPoolExecutor(max_workers=WORKERS) as pool:
            futures = {pool.submit(summarize_sol, sol): sol for sol in missing}
            for future in as_completed(futures):
                sol = futures[future]
                try:
                    cache[str(sol)] = future.result()
                    write_json(cache_path, cache)
                    print(f"{utc_stamp()} pds: sol {sol} cached", flush=True)
                except Exception as exc:
                    print(f"{utc_stamp()} pds: sol {sol} failed: {exc}", flush=True)

    latest_key = str(latest)
    if latest_key not in cache:
        raise RuntimeError(f"PDS sol {latest} could not be cached")
    if not cache[latest_key].get("earth_date") or cache[latest_key].get("ls") is None:
        try:
            cache[latest_key].update(pds_meta(latest))
            write_json(cache_path, cache)
        except Exception as exc:
            print(f"{utc_stamp()} pds: metadata failed for sol {latest}: {exc}", flush=True)

    items = []
    for sol in target:
        item = cache.get(str(sol))
        if item and item.get("air_mean") is not None:
            items.append(item)
    if not items:
        raise RuntimeError("no usable PDS weather summaries")

    items.sort(key=lambda item: int(item["sol"]))
    latest_item = cache.get(str(latest))
    if not latest_item or latest_item.get("air_mean") is None:
        latest_item = items[-1]

    release = max(1, math.ceil((int(latest_item["sol"]) + 1) / 120.0))
    ls = latest_item.get("ls")
    coverage = latest_item.get("coverage_pct", "")
    lines = [
        f"updated={utc_stamp()}",
        f"source_max_sol={latest_item['sol']}",
        f"data_source=pds",
        f"data_source_label=NASA PDS RELEASE {release}",
        f"sol={latest_item['sol']}",
        f"earth_date={latest_item.get('earth_date', '')}",
        f"ls={fnum(ls)}",
        f"season={season_name(ls)}",
        f"air_min={fnum(latest_item.get('air_min'))}",
        f"air_max={fnum(latest_item.get('air_max'))}",
        f"air_mean={fnum(latest_item.get('air_mean'))}",
        f"pressure_min={fnum(latest_item.get('pressure_min'))}",
        f"pressure_max={fnum(latest_item.get('pressure_max'))}",
        f"pressure_mean={fnum(latest_item.get('pressure_mean'))}",
        f"humidity_mean={fnum(latest_item.get('humidity_mean'))}",
        f"humidity_max={fnum(latest_item.get('humidity_max'))}",
        f"ground_min={fnum(latest_item.get('ground_min'))}",
        f"ground_max={fnum(latest_item.get('ground_max'))}",
        f"ground_mean={fnum(latest_item.get('ground_mean'))}",
        f"hours={latest_item.get('hours', '')}",
        f"coverage_pct={coverage}",
        "series=" + ";".join(series_row(item) for item in items),
    ]
    return "\n".join(lines) + "\n"


def sol_index_payload():
    meta = fetch_json(SOL_INDEX + "?sol_min=0&sol_max=0")
    source_max = int(meta.get("source_max_sol") or 0)
    if source_max <= 0:
        raise RuntimeError("no source_max_sol in metadata")

    lo = max(1, source_max - 39)
    data = fetch_json(f"{SOL_INDEX}?sol_min={lo}&sol_max={source_max}")
    items = [i for i in (data.get("items") or []) if i.get("sol") is not None]
    if not items:
        raise RuntimeError("no weather items returned")
    items.sort(key=lambda i: int(i["sol"]))
    latest = items[-1]

    air = latest.get("air_temp_c") or {}
    pre = latest.get("pressure_pa") or {}
    hum = latest.get("humidity_pct") or {}
    gnd = latest.get("ground_temp_c") or {}
    cov = latest.get("coverage")
    try:
        cov_pct = int(round(float(cov) * 100))
    except (TypeError, ValueError):
        cov_pct = ""

    lines = [
        f"updated={data.get('updated_at') or meta.get('updated_at') or utc_stamp()}",
        f"source_max_sol={source_max}",
        "data_source=sol_index",
        "data_source_label=SOL INDEX FALLBACK",
        f"sol={latest.get('sol', '')}",
        f"earth_date={latest.get('earth_date', '')}",
        f"ls={fnum(latest.get('ls'))}",
        f"season={season_name(latest.get('ls'))}",
        f"air_min={fnum(air.get('min'))}",
        f"air_max={fnum(air.get('max'))}",
        f"air_mean={fnum(air.get('mean'))}",
        f"pressure_min={fnum(pre.get('min'))}",
        f"pressure_max={fnum(pre.get('max'))}",
        f"pressure_mean={fnum(pre.get('mean'))}",
        f"humidity_mean={fnum(hum.get('mean'))}",
        f"humidity_max={fnum(hum.get('max'))}",
        f"ground_min={fnum(gnd.get('min'))}",
        f"ground_max={fnum(gnd.get('max'))}",
        f"ground_mean={fnum(gnd.get('mean'))}",
        f"hours={latest.get('hours_covered', '')}",
        f"coverage_pct={cov_pct}",
        "series=" + ";".join(
            ",".join([
                str(item.get("sol", "")),
                fnum((item.get("air_temp_c") or {}).get("min")),
                fnum((item.get("air_temp_c") or {}).get("max")),
                fnum((item.get("air_temp_c") or {}).get("mean")),
                fnum((item.get("pressure_pa") or {}).get("mean")),
            ])
            for item in items
        ),
    ]
    return "\n".join(lines) + "\n"


def build_payload():
    try:
        return pds_payload()
    except Exception as exc:
        print(f"{utc_stamp()} pds failed: {exc}; falling back to Sol Index", flush=True)
        return sol_index_payload()


def utc_stamp():
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def main():
    path = os.path.join(cache_dir(), "status")
    if len(sys.argv) > 1 and sys.argv[1] == "--once":
        sys.stdout.write(build_payload())
        return
    while True:
        try:
            text = build_payload()
            write_atomic(path, text)
            source = text.splitlines()[2] if len(text.splitlines()) > 2 else "status"
            print(f"{utc_stamp()} updated {path} {source}", flush=True)
        except Exception as exc:
            print(f"{utc_stamp()} fetch failed: {exc}", flush=True)
            if not os.path.exists(path):
                try:
                    write_atomic(path, f"error={exc}\n")
                except OSError:
                    pass
        time.sleep(POLL)


if __name__ == "__main__":
    main()
