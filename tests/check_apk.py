"""Check a Godot Android debug export for campaign content and test pollution."""
import sys
import zipfile
from pathlib import Path


def check(apk: Path) -> list[str]:
    with zipfile.ZipFile(apk) as package:
        names = set(package.namelist())
        issues = []
        damaged = package.testzip()
        if damaged:
            issues.append(f"CRC invalide {damaged}")
        forbidden = ("assets/build/", "assets/tests/", "assets/art_work/", "assets/docs/")
        extras = sorted(name for name in names if name.startswith(forbidden))
        if extras:
            issues.append(f"{len(extras)} fichiers de travail inclus, dont {extras[0]}")
        for item in ("project.binary", "scripts/ui/intel_desk.gd", "scripts/environment/night_optics.gd",
                     "resources/missions/spectre.tres", "resources/missions/minuit.tres"):
            key = "assets/" + item
            if key not in names and key + ".remap" not in names:
                issues.append(f"Absent {key}")
        return issues


if __name__ == "__main__":
    errors = check(Path(sys.argv[1]))
    print("\n".join(errors) if errors else "APK conforme au contrôle des ressources Méridien")
    sys.exit(bool(errors))
