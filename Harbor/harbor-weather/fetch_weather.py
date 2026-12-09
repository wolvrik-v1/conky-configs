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
CACHE_DIR = os.path.join(XDG_CACHE, "conky", "harbor-weather")
STATUS_PATH = os.path.join(CACHE_DIR, "status.json")

STATION_NAME = os.environ.get("HARBOR_WEATHER_NAME", "Presque Isle")
STATION_LAT = float(os.environ.get("HARBOR_WEATHER_LAT", "42.156"))
STATION_LON = float(os.environ.get("HARBOR_WEATHER_LON", "-80.101"))
ZONES = os.environ.get("HARBOR_WEATHER_ZONES", "LEZ149,LEZ169")
POLL_SECONDS = float(os.environ.get("HARBOR_WEATHER_POLL", "600"))
UA = "harbor-weather-conky/1.0 (personal conky widget)"

MARINE_URL = "https://marine-api.open-meteo.com/v1/marine"
ATM_URL = "https://api.open-meteo.com/v1/forecast"
ALERTS_URL = "https://api.weather.gov/alerts/active"

SEV_RANK = {"Extreme": 4, "Severe": 3, "Moderate": 2, "Minor": 1, "Unknown": 0}


def as_float(v):
    try:
        if v is None or v == "":
            return None
        n = float(v)
        if math.isnan(n) or math.isinf(n):
            return None
        return n
    except Exception:
        return None


def clean_text(v, limit=110):
    if v is None:
        return ""
    t = str(v).strip()
    if not t:
        return ""
    out = []
    for ch in t:
        o = ord(ch)
        if ch in "\n\r\t":
            out.append(" ")
        elif 32 <= o <= 126 or o >= 160:
            out.append(ch)
    t = " ".join("".join(out).split())
    if len(t) > limit:
        t = t[: limit - 3].rstrip() + "..."
    return t


def get_json(url, params=None):
    if params:
        url = url + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read().decode("utf-8", errors="replace"))


def iso_epoch(s):
    try:
        dt = datetime.fromisoformat(s.replace("Z", "+00:00"))
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.timestamp()
    except Exception:
        return None


def local_hm(epoch):
    try:
        return time.strftime("%-I:%M %p", time.localtime(epoch))
    except Exception:
        return time.strftime("%I:%M %p", time.localtime(epoch))


def fetch_marine():
    return get_json(MARINE_URL, {
        "latitude": "%.4f" % STATION_LAT,
        "longitude": "%.4f" % STATION_LON,
        "current": "wave_height,wave_direction,wave_period,wind_wave_height",
        "hourly": "wave_height,wave_direction,wave_period",
        "forecast_days": "2",
        "timezone": "UTC",
    })


def fetch_atmos():
    return get_json(ATM_URL, {
        "latitude": "%.4f" % STATION_LAT,
        "longitude": "%.4f" % STATION_LON,
        "current": "temperature_2m,wind_speed_10m,wind_direction_10m,wind_gusts_10m,surface_pressure",
        "hourly": "temperature_2m,wind_speed_10m,wind_direction_10m,wind_gusts_10m",
        "wind_speed_unit": "kn",
        "forecast_days": "2",
        "timezone": "UTC",
    })


def fetch_alerts():
    if not ZONES:
        return {"features": []}
    return get_json(ALERTS_URL, {"zone": ZONES})


def build_current(atm, mar, prev):
    cur = dict((prev or {}).get("current") or {})
    if isinstance(atm, dict):
        c = atm.get("current") or {}
        for key, src in (("air_temp_c", "temperature_2m"), ("wind_kt", "wind_speed_10m"),
                         ("wind_dir", "wind_direction_10m"), ("gust_kt", "wind_gusts_10m"),
                         ("pressure_hpa", "surface_pressure")):
            v = as_float(c.get(src))
            if v is not None:
                cur[key] = v
    if isinstance(mar, dict):
        c = mar.get("current") or {}
        for key, src in (("wave_m", "wave_height"), ("wave_dir", "wave_direction"),
                         ("wave_period_s", "wave_period")):
            v = as_float(c.get(src))
            if v is not None:
                cur[key] = v
    return cur


def build_forecast(atm, mar, prev):
    if not isinstance(atm, dict):
        return list((prev or {}).get("forecast") or [])
    hourly = atm.get("hourly") or {}
    times = hourly.get("time") or []
    if not times:
        return list((prev or {}).get("forecast") or [])

    wave_map = {}
    if isinstance(mar, dict):
        mh = mar.get("hourly") or {}
        mt = mh.get("time") or []
        wh = mh.get("wave_height") or []
        wd = mh.get("wave_direction") or []
        wp = mh.get("wave_period") or []
        for i, t in enumerate(mt):
            wave_map[t] = (
                as_float(wh[i]) if i < len(wh) else None,
                as_float(wd[i]) if i < len(wd) else None,
                as_float(wp[i]) if i < len(wp) else None,
            )

    now = time.time()
    start = None
    for i, t in enumerate(times):
        ep = iso_epoch(t)
        if ep is not None and ep >= now - 1800:
            start = i
            break
    if start is None:
        start = 0

    ws = hourly.get("wind_speed_10m") or []
    wg = hourly.get("wind_gusts_10m") or []
    wdir = hourly.get("wind_direction_10m") or []
    temp = hourly.get("temperature_2m") or []

    out = []
    i = start
    while i < len(times) and len(out) < 8:
        t = times[i]
        ep = iso_epoch(t)
        wh, wd, wp = wave_map.get(t, (None, None, None))
        out.append({
            "label": time.strftime("%Hh", time.localtime(ep)) if ep else "--",
            "wind_kt": round(as_float(ws[i]) or 0) if i < len(ws) else None,
            "gust_kt": round(as_float(wg[i]) or 0) if i < len(wg) else None,
            "wind_dir": as_float(wdir[i]) if i < len(wdir) else None,
            "temp_c": as_float(temp[i]) if i < len(temp) else None,
            "wave_m": round(wh, 1) if wh is not None else None,
            "wave_dir": wd,
            "wave_period_s": wp,
        })
        i += 3
    return out or list((prev or {}).get("forecast") or [])


def build_alerts(data, prev):
    if not isinstance(data, dict):
        return list((prev or {}).get("alerts") or [])
    out = []
    for feat in data.get("features") or []:
        if not isinstance(feat, dict):
            continue
        p = feat.get("properties") or {}
        event = clean_text(p.get("event"), 40)
        if not event:
            continue
        sev = clean_text(p.get("severity"), 12) or "Unknown"
        ends = p.get("ends") or p.get("onset")
        until = ""
        ep = iso_epoch(ends) if ends else None
        if ep:
            until = local_hm(ep) + " " + time.strftime("%Z", time.localtime(ep))
        out.append({
            "event": event,
            "severity": sev,
            "headline": clean_text(p.get("headline"), 96),
            "until": until,
        })
    out.sort(key=lambda a: SEV_RANK.get(a.get("severity"), 0), reverse=True)
    return out


def write_atomic(path, payload):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")
    os.replace(tmp, path)


def load_prev():
    try:
        with open(STATUS_PATH, "r", encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}


def fetch_nsh_cle():
    data = get_json("https://api.weather.gov/products", {"type": "NSH", "location": "CLE", "limit": 1})
    items = data.get("@graph") or []
    if not items:
        return None
    prod_url = items[0].get("@id") or items[0].get("id")
    if not prod_url:
        return None
    return get_json(prod_url), items[0]


def parse_nsh_lez149(product, meta):
    if not isinstance(product, dict):
        return None
    text = product.get("productText") or ""
    if not text:
        return None
    lines = [l.rstrip() for l in text.splitlines()]
    issued = clean_text((meta or {}).get("issuanceTime") or product.get("issuanceTime") or "", 40)
    # find block containing LEZ149
    idx = None
    for i, l in enumerate(lines):
        u = l.upper()
        if "LEZ148" in u and "149" in u:
            idx = i
            break
        if "LEZ149" in u:
            idx = i
            break
    if idx is None:
        return {"issued": issued, "zone": "LEZ149", "name": "Nearshore Marine", "periods": [], "raw": ""}

    # zone name is usually next non-empty line(s) until date line
    name = "Conneaut OH to Ripley NY"
    j = idx + 1
    while j < len(lines) and not lines[j].strip():
        j += 1
    if j < len(lines):
        # collect name lines until we hit a time line (contains AM|PM EST|EDT|UTC)
        name_parts = []
        k = j
        while k < len(lines):
            s = lines[k].strip()
            if not s:
                k += 1
                continue
            if any(tok in s for tok in (" AM ", " PM ", " EST ", " EDT ", " UTC ", " CST ", " CDT ")):
                break
            if s.startswith(".") or s.startswith("..."):
                break
            name_parts.append(s)
            k += 1
        if name_parts:
            name = clean_text(" ".join(name_parts), 60)
        j = k

    # parse periods like .TODAY...
    periods = []
    cur = None
    body = "\n".join(lines[j:])
    # stop at $$ or end
    if "$$" in body:
        body = body.split("$$")[0]
    for raw in body.splitlines():
        s = raw.strip()
        if not s:
            if cur:
                cur["text"] += " "
            continue
        if s.upper().startswith("SEE LAKE ERIE OPEN LAKES FORECAST"):
            break
        if s.upper().startswith("THE WATER TEMPERATURE"):
            break
        m = None
        if s.startswith(".") and "..." in s:
            # headline like ...SMALL CRAFT ADVISORY...
            if s.startswith("...") and s.endswith("..."):
                label = clean_text(s.strip(". "), 56).upper()
                cur = {"label": "ADVISORY", "text": label}
                periods.append(cur)
                continue
            m = s.split("...", 1)
        if m:
            label = clean_text(m[0].lstrip(". "), 20).upper()
            txt = m[1].strip()
            cur = {"label": label, "text": txt}
            periods.append(cur)
        elif cur:
            cur["text"] = (cur["text"] + " " + s).strip()
    for p in periods:
        p["text"] = clean_text(p["text"], 220)
    # keep first 3 periods
    periods = [p for p in periods if p.get("text")][:4]
    return {"issued": issued, "zone": "LEZ149", "name": name, "periods": periods}


def collect(prev):
    errors = []
    atm = mar = alerts = nsh = None
    try:
        atm = fetch_atmos()
    except Exception as exc:
        errors.append("atmos:" + clean_text(str(exc), 40))
    try:
        mar = fetch_marine()
    except Exception as exc:
        errors.append("marine:" + clean_text(str(exc), 40))
    try:
        alerts = fetch_alerts()
    except Exception as exc:
        errors.append("alerts:" + clean_text(str(exc), 40))
    try:
        nsh = fetch_nsh_cle()
    except Exception as exc:
        errors.append("nsh:" + clean_text(str(exc), 40))

    current = build_current(atm, mar, prev)
    forecast = build_forecast(atm, mar, prev)
    alert_list = build_alerts(alerts, prev)
    marine_forecast = parse_nsh_lez149(nsh[0] if isinstance(nsh, tuple) else None,
                                       nsh[1] if isinstance(nsh, tuple) else None)
    if marine_forecast is None:
        marine_forecast = (prev or {}).get("marine_forecast") or {}

    now = datetime.now(timezone.utc)
    prev_updated = int(prev.get("updated") or 0)
    updated = int(now.timestamp()) if (atm is not None or mar is not None or alerts is not None or nsh is not None) else prev_updated

    return {
        "updated": updated,
        "updated_iso": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "station": {"name": STATION_NAME, "lat": STATION_LAT, "lon": STATION_LON},
        "source": "Open-Meteo + NWS",
        "attribution": "Open-Meteo · NOAA/NWS",
        "current": current,
        "forecast": forecast,
        "alerts": alert_list,
        "marine_forecast": marine_forecast,
        "error": "; ".join(errors),
    }


def main():
    once = "--once" in sys.argv
    os.makedirs(CACHE_DIR, exist_ok=True)
    while True:
        prev = load_prev()
        try:
            payload = collect(prev)
        except Exception as exc:
            payload = dict(prev)
            payload["error"] = clean_text(str(exc), 120)
        write_atomic(STATUS_PATH, payload)
        if once:
            break
        time.sleep(POLL_SECONDS)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
