#!/usr/bin/env bash

CONTAINER_NAME="${1:-homeassistant}"

docker logs -f "$CONTAINER_NAME" 2>&1 | python3 -u -c '
import sys, re
from datetime import datetime
from zoneinfo import ZoneInfo

target_tz = ZoneInfo("America/Chicago")

ansi_re = re.compile(r"\x1b\[[0-9;]*m")
thread_re = re.compile(r" \(MainThread\) \[homeassistant\.components\.automation\.commons_hvac\]")
iso_ts_re = re.compile(r"\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})")

def convert_to_chicago(match):
    raw_ts = match.group(0)
    dt = datetime.fromisoformat(raw_ts).astimezone(target_tz)
    sep = "T" if "T" in raw_ts else " "
    ms = f".{dt.microsecond // 1000:03d}" if "." in raw_ts else ""
    return dt.strftime(f"%Y-%m-%d{sep}%H:%M:%S") + ms

for line in sys.stdin:
    if "[TEST MODE" in line or "[TRIGGERED" in line or "[DIAGNOSTIC" in line or "[SETPOINT SUCCESS" in line or "[SETPOINT FAILED" in line :
        line = ansi_re.sub("", line.rstrip("\r\n"))
        line = thread_re.sub("", line)
        line = iso_ts_re.sub(convert_to_chicago, line)
        print(f"\033[38;5;16m{line}\033[0m", flush=True)
'