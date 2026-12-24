"""Summarize the Spectre benchmark, rejecting partial or failed recordings."""
from pathlib import Path
from statistics import median
import re
import sys

PHASES = ("warm", "night", "switch", "infra", "capture", "return", "archive")


def load_run(tag):
    data = Path(f"build/{tag}-device.txt").read_text(encoding="utf-8-sig")
    if ("RECON_DONE" not in data or data.count("RECON_SAVE true") != 5
            or "SCRIPT ERROR" in data or "RECON_SAVE false" in data):
        raise ValueError(f"{tag} — session incomplète ou erreur dans le journal")
    phases = {key: [] for key in PHASES}
    for line in data.splitlines():
        if not line.startswith("RECON "):
            continue
        _, lap, key, *values = line.split()
        if int(lap) != len(phases[key]) or len(values) != 6:
            raise ValueError(f"{tag} — échantillon invalide {line}")
        phases[key].append(tuple(map(int, values)))
    if any(len(rows) != 5 for rows in phases.values()):
        raise ValueError(f"{tag} — cinq répétitions attendues")
    return phases


def summary(rows):
    fps = 1e6 * sum(row[0] for row in rows) / sum(row[1] for row in rows)
    return (fps, median(row[2] for row in rows) / 1000,
            median(row[3] for row in rows) / 1000, max(row[3] for row in rows) / 1000)


if __name__ == "__main__":
    for tag in sys.argv[1:]:
        print(tag, "FPS | médiane p95 | médiane pics | maximum (ms)")
        for key, rows in load_run(tag).items():
            print(key, *(round(x, 1) for x in summary(rows)))
        mem = Path(f"build/{tag}-mem.txt")
        if mem.exists():
            pss = re.findall(r"TOTAL PSS:\s*(\d+)", mem.read_text(encoding="utf-8-sig"))
            print("PSS MiB", [round(int(value) / 1024, 1) for value in pss])
