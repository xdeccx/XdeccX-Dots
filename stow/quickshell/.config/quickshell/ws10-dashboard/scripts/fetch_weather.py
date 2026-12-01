#!/usr/bin/env python3
"""Fetch real weather & 3-day forecast from Open-Meteo using data/config.json."""

import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime
from pathlib import Path

from common import atomic_write_json, load_config, load_json

CACHE_PATH = Path("/tmp/ws10-weather-cache.json")
CACHE_TTL_SECONDS = 900  # 15 minutes


def wmo_info(code: int, is_day: int = 1) -> tuple[str, str]:
    """Map WMO weather code to (compact icon, concise label)."""
    if code == 0:
        return ("☀" if is_day else "☾"), ("Clear" if is_day else "Clear / Night")
    if code in (1, 2):
        return ("⛅" if is_day else "☁"), "Partly Cloudy"
    if code == 3:
        return "☁", "Overcast"
    if code in (45, 48):
        return "≡", "Fog"
    if code in (51, 53, 55, 56, 57):
        return "☂", "Drizzle"
    if code in (61, 63, 65, 66, 67, 80, 81, 82):
        return "☂", "Rain"
    if code in (71, 73, 75, 77, 85, 86):
        return "❄", "Snow"
    if code in (95, 96, 99):
        return "⚡", "Thunderstorm"
    return "☁", "Cloudy"


def wind_dir_label(deg: float) -> str:
    """Convert wind direction in degrees to 8-point compass string."""
    dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
    idx = int((deg + 22.5) // 45) % 8
    return dirs[idx]


def fetch_remote(lat: float, lon: float, city: str, timezone: str) -> dict | None:
    """Request live forecast from Open-Meteo API."""
    tz = urllib.parse.quote(timezone, safe="")
    url = (
        f"https://api.open-meteo.com/v1/forecast?"
        f"latitude={lat}&longitude={lon}"
        f"&current=temperature_2m,relative_humidity_2m,is_day,weather_code,wind_speed_10m,wind_direction_10m"
        f"&daily=weather_code,temperature_2m_max,sunset"
        f"&timezone={tz}&forecast_days=4"
    )
    try:
        with urllib.request.urlopen(url, timeout=3.5) as resp:
            raw = json.loads(resp.read().decode("utf-8"))
    except (OSError, urllib.error.URLError, ValueError):
        return None

    cur = raw.get("current") or {}
    daily = raw.get("daily") or {}

    code = int(cur.get("weather_code", 0))
    is_day = int(cur.get("is_day", 1))
    _, cond = wmo_info(code, is_day)

    sunsets = daily.get("sunset") or []
    sunset_str = "--:--"
    if sunsets:
        try:
            sunset_str = datetime.fromisoformat(sunsets[0]).strftime("%H:%M")
        except ValueError:
            sunset_str = sunsets[0][-5:]

    dates = daily.get("time") or []
    codes = daily.get("weather_code") or []
    max_temps = daily.get("temperature_2m_max") or []

    forecast = []
    for i in range(1, min(4, len(dates), len(codes), len(max_temps))):
        try:
            day_name = datetime.strptime(dates[i], "%Y-%m-%d").strftime("%a")
        except ValueError:
            day_name = dates[i]
        icon, _ = wmo_info(int(codes[i]), 1)
        forecast.append({
            "day": day_name,
            "icon": icon,
            "temp": f"{round(float(max_temps[i]))}°C",
        })

    return {
        "city": city,
        "temp": f"{round(float(cur.get('temperature_2m', 0)))}°C",
        "condition": cond,
        "humidity": f"{round(float(cur.get('relative_humidity_2m', 0)))}%",
        "wind": f"{round(float(cur.get('wind_speed_10m', 0)))} km/h {wind_dir_label(float(cur.get('wind_direction_10m', 0)))}",
        "sunset": sunset_str,
        "forecast": forecast,
        "ok": True,
        "fetched_at": time.time(),
    }


def main() -> None:
    force = "--force" in sys.argv
    cfg = load_config().get("weather", {})
    lat = float(cfg.get("lat", 51.5074))
    lon = float(cfg.get("lon", -0.1278))
    city = cfg.get("city", "London")
    timezone = cfg.get("timezone", "Europe/London")

    cached = load_json(CACHE_PATH, None)
    if (
        not force
        and cached
        and cached.get("ok")
        and (time.time() - cached.get("fetched_at", 0)) < CACHE_TTL_SECONDS
    ):
        print(json.dumps(cached, ensure_ascii=False))
        return

    fresh = fetch_remote(lat, lon, city, timezone)
    if fresh:
        atomic_write_json(CACHE_PATH, fresh)
        print(json.dumps(fresh, ensure_ascii=False))
        return

    if cached:
        print(json.dumps(cached, ensure_ascii=False))
        return

    print(json.dumps({
        "city": city,
        "temp": "--°C",
        "condition": "Offline",
        "humidity": "--%",
        "wind": "-- km/h",
        "sunset": "--:--",
        "forecast": [],
        "ok": False,
    }, ensure_ascii=False))


if __name__ == "__main__":
    main()
