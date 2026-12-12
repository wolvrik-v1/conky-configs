#!/usr/bin/env python3
import datetime
import json
import os
import subprocess
import time
import urllib.request
from collections import Counter

FEED = "https://mars.nasa.gov/rss/api/?feed=raw_images&category=mars2020&feedtype=json&num=100&page=0&order=sol+desc"
UA = "mars-camera-conky/1.0"
POLL = int(os.environ.get("MARS_CAMERA_POLL", "1800"))
IMG_W, IMG_H = 392, 294
SCENIC_HINTS = ("NAVCAM", "MASTCAM", "SUPERCAM", "WATSON", "SHERLOC", "PIXL", "SKYCAM")


def cache_dir():
    root = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
    path = os.path.join(root, "conky", "mars-camera")
    os.makedirs(path, exist_ok=True)
    return path


def fetch_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=35) as resp:
        return json.load(resp)


def download(url, path):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as resp, open(path, "wb") as out:
        while True:
            chunk = resp.read(65536)
            if not chunk:
                break
            out.write(chunk)


def write_atomic(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def clean(value):
    return str(value if value is not None else "").replace("\n", " ").replace("\r", " ")


def instrument(im):
    return ((im.get("camera") or {}).get("instrument") or "").upper()


def is_scenic(im):
    name = instrument(im)
    return any(hint in name for hint in SCENIC_HINTS)


def pick_frames(images):
    scenic = [im for im in images if is_scenic(im)]
    pool = scenic or images
    chosen, per_cam, seen_ids, seen_minutes = [], Counter(), set(), set()
    for im in pool:
        image_id = im.get("imageid") or ""
        if image_id and image_id in seen_ids:
            continue
        cam = instrument(im) or "UNKNOWN"
        stamp = (im.get("date_taken_utc") or "")[:16] or image_id
        if stamp in seen_minutes:
            continue
        if per_cam[cam] >= 2:
            continue
        chosen.append(im)
        per_cam[cam] += 1
        seen_ids.add(image_id)
        seen_minutes.add(stamp)
        if len(chosen) >= 4:
            break
    return chosen or images[:1]


def image_url(im):
    files = im.get("image_files") or {}
    return files.get("large") or files.get("medium") or files.get("small")


def main():
    cdir = cache_dir()
    status_path = os.path.join(cdir, "status")

    while True:
        try:
            feed = fetch_json(FEED)
            images = feed.get("images") or []
            if not images:
                raise RuntimeError("no images in feed")
            chosen = pick_frames(images)
            if not chosen:
                raise RuntimeError("no usable frames")

            lines = [
                "updated=" + datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
                "count=" + str(len(chosen)),
            ]

            for idx, im in enumerate(chosen, 1):
                src = image_url(im)
                if not src:
                    raise RuntimeError(f"frame {idx} has no image URL")
                jpg_tmp = os.path.join(cdir, f"frame-{idx}.jpg")
                png_tmp = os.path.join(cdir, f"frame-{idx}.tmp.png")
                png_path = os.path.join(cdir, f"frame-{idx}.png")

                download(src, jpg_tmp)
                subprocess.run(
                    ["convert", jpg_tmp, "-auto-orient", "-resize", f"{IMG_W}x{IMG_H}^",
                     "-gravity", "center", "-extent", f"{IMG_W}x{IMG_H}", "-strip", png_tmp],
                    check=True, timeout=60, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                )
                os.replace(png_tmp, png_path)
                for tmp in (jpg_tmp, png_tmp):
                    try:
                        os.unlink(tmp)
                    except OSError:
                        pass

                lines.extend([
                    f"{idx}_sol=" + clean(im.get("sol")),
                    f"{idx}_date=" + clean(im.get("date_taken_utc")),
                    f"{idx}_camera=" + clean(instrument(im)),
                    f"{idx}_site=" + clean(im.get("site")),
                    f"{idx}_drive=" + clean(im.get("drive")),
                    f"{idx}_credit=" + clean(im.get("credit")),
                    f"{idx}_image=frame-{idx}.png",
                ])

            write_atomic(status_path, "\n".join(lines) + "\n")

            for idx in range(len(chosen) + 1, 9):
                for suffix in ("png", "jpg", "tmp.png"):
                    try:
                        os.unlink(os.path.join(cdir, f"frame-{idx}.{suffix}"))
                    except OSError:
                        pass

            cams = ", ".join(instrument(im) for im in chosen)
            print(f"{lines[0][8:]} cached {len(chosen)} frames: {cams}", flush=True)
        except Exception as exc:
            stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
            print(f"{stamp} fetch failed: {exc}", flush=True)
            if not os.path.exists(status_path):
                try:
                    write_atomic(status_path, f"error={exc}\n")
                except OSError:
                    pass
        time.sleep(POLL)


if __name__ == "__main__":
    main()
