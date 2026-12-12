#!/usr/bin/env python3
import math
import os
import time
from datetime import datetime, timezone

LAT = 18.4447
LON_E = 77.4508  # Jezero, east-positive
POLL = 30

def cache_dir():
    root = os.environ.get('XDG_CACHE_HOME') or os.path.expanduser('~/.cache')
    path = os.path.join(root, 'conky', 'mars-sky')
    os.makedirs(path, exist_ok=True)
    return path

def julian_date_utc(dt):
    # dt is timezone-aware UTC
    y = dt.year
    m = dt.month
    d = dt.day + (dt.hour + (dt.minute + (dt.second + dt.microsecond / 1e6) / 60.0) / 60.0) / 24.0
    if m <= 2:
        y -= 1
        m += 12
    a = y // 100
    b = 2 - a + a // 4
    jd = int(365.25 * (y + 4716)) + int(30.6001 * (m + 1)) + d + b - 1524.5
    return jd

def tt_minus_utc_days(jd_ut):
    # days since J2000 UT for leap-second approximation (pre/post table simplified)
    # Good enough for current-era display; includes known leap seconds through 2017+
    t_cent = (jd_ut - 2451545.0) / 36525.0
    # Use leap-second table era value when modern.
    # 2017-01-01 onward TAI-UTC=37s => TT-UTC=69.184s (no new leap seconds announced as of 2026)
    if jd_ut >= 2457754.5:  # 2017-01-01
        tt_utc = 69.184
    else:
        tt_utc = 64.184 + 59 * t_cent - 51.2 * t_cent**2 - 67.1 * t_cent**3 - 16.4 * t_cent**4
    return tt_utc / 86400.0

def mars_time(dt):
    jd_ut = julian_date_utc(dt)
    jd_tt = jd_ut + tt_minus_utc_days(jd_ut)
    dt_j2000 = jd_tt - 2451545.0

    m = (19.3871 + 0.52402073 * dt_j2000) % 360.0
    alpha_fms = (270.3871 + 0.524038496 * dt_j2000) % 360.0

    # perturbers (AM2000)
    a = [0.0071, 0.0057, 0.0039, 0.0037, 0.0021, 0.0020, 0.0018]
    tau = [2.2353, 2.7543, 1.1177, 15.7866, 2.1354, 2.4694, 32.8493]
    phi = [49.409, 168.173, 191.837, 21.736, 15.704, 95.528, 49.095]
    pbs = 0.0
    for i in range(7):
        pbs += a[i] * math.cos(math.radians((0.985626 * dt_j2000 / tau[i]) + phi[i]))

    mr = math.radians(m)
    nu_m = ((10.691 + 3.0e-7 * dt_j2000) * math.sin(mr)
            + 0.623 * math.sin(2 * mr)
            + 0.050 * math.sin(3 * mr)
            + 0.005 * math.sin(4 * mr)
            + 0.0005 * math.sin(5 * mr)
            + pbs)

    ls = (alpha_fms + nu_m) % 360.0
    eot_deg = (2.861 * math.sin(math.radians(2 * ls))
               - 0.071 * math.sin(math.radians(4 * ls))
               + 0.002 * math.sin(math.radians(6 * ls))
               - nu_m)
    eot_h = eot_deg / 15.0

    mst = (24 * (((jd_tt - 2451549.5) / 1.0274912517) + 44796.0 - 0.0009626)) % 24.0
    lon_w = (360.0 - LON_E) % 360.0
    lmst = (mst - lon_w / 15.0) % 24.0
    ltst = (lmst + eot_h) % 24.0

    # solar declination (Mars obliquity 25.19 deg)
    dec = math.degrees(math.asin(math.sin(math.radians(25.19)) * math.sin(math.radians(ls))))

    # hour angle: 0 at local true noon
    h = ((ltst - 12.0) * 15.0)
    hr = math.radians(h)
    latr = math.radians(LAT)
    decr = math.radians(dec)

    sin_alt = math.sin(latr) * math.sin(decr) + math.cos(latr) * math.cos(decr) * math.cos(hr)
    sin_alt = max(-1.0, min(1.0, sin_alt))
    alt = math.degrees(math.asin(sin_alt))

    cos_az = (math.sin(decr) - math.sin(math.radians(alt)) * math.sin(latr)) / (
        math.cos(math.radians(alt)) * math.cos(latr) + 1e-9)
    cos_az = max(-1.0, min(1.0, cos_az))
    az = math.degrees(math.acos(cos_az))
    if math.sin(hr) > 0:
        az = 360.0 - az
    az = az % 360.0

    # sunrise/sunset for altitude 0 deg
    cos_h0 = -math.tan(latr) * math.tan(decr)
    if cos_h0 <= -1.0:
        sunrise = None
        sunset = None
        polar = 'midnight_sun'
    elif cos_h0 >= 1.0:
        sunrise = None
        sunset = None
        polar = 'polar_night'
    else:
        h0 = math.degrees(math.acos(cos_h0)) / 15.0
        # LTST noon corresponds to LMST = 12 - eot_h
        noon_lmst = (12.0 - eot_h) % 24.0
        sunrise = (noon_lmst - h0) % 24.0
        sunset = (noon_lmst + h0) % 24.0
        polar = ''

    return {
        'ltst': ltst,
        'lmst': lmst,
        'mst': mst,
        'ls': ls,
        'eot_min': eot_h * 60.0,
        'dec': dec,
        'alt': alt,
        'az': az,
        'sunrise': sunrise,
        'sunset': sunset,
        'polar': polar,
    }

def fmt_h(h):
    if h is None:
        return '--:--'
    h = h % 24.0
    hh = int(h)
    mm = int((h - hh) * 60)
    return f'{hh:02d}:{mm:02d}'

def phase_name(alt):
    if alt > 0:
        return 'DAYLIGHT'
    if alt > -6:
        return 'CIVIL TWILIGHT'
    if alt > -12:
        return 'NAUTICAL TWILIGHT'
    if alt > -18:
        return 'ASTRONOMICAL TWILIGHT'
    return 'NIGHT'

def write_status(path, payload):
    tmp = path + '.tmp'
    with open(tmp, 'w') as f:
        f.write(payload)
    os.replace(tmp, path)

def main():
    out = os.path.join(cache_dir(), 'status')
    while True:
        try:
            dt = datetime.now(timezone.utc)
            t = mars_time(dt)
            lines = [
                f"updated_utc={dt.strftime('%Y-%m-%dT%H:%M:%SZ')}",
                f"ltst={fmt_h(t['ltst'])}",
                f"lmst={fmt_h(t['lmst'])}",
                f"ltst_h={t['ltst']:.6f}",
                f"ls={t['ls']:.2f}",
                f"eot_min={t['eot_min']:.2f}",
                f"dec={t['dec']:.2f}",
                f"alt={t['alt']:.2f}",
                f"az={t['az']:.2f}",
                f"sunrise={fmt_h(t['sunrise'])}",
                f"sunset={fmt_h(t['sunset'])}",
                f"phase={phase_name(t['alt'])}",
                f"polar={t['polar']}",
                f"lat={LAT:.4f}",
                f"lon_e={LON_E:.4f}",
            ]
            write_status(out, '\n'.join(lines) + '\n')
        except Exception as e:
            try:
                write_status(out, f"error={e}\n")
            except Exception:
                pass
        time.sleep(POLL)

if __name__ == '__main__':
    main()
