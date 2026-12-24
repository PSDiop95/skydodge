"""Build an isolated Godot test project. Run from the repository root."""
from pathlib import Path
import shutil
dst=Path("build/phone")
dst.mkdir(exist_ok=True)
for folder in ("assets","scripts","resources","scenes"):
    shutil.copytree(folder,dst/folder,dirs_exist_ok=True)
shutil.copy2("project.godot",dst)
import sys
if "--soak" in sys.argv:
    laps=int(sys.argv[sys.argv.index("--soak")+1])
    assert laps>0 and laps%10==0
    (dst/"scripts/endurance.gd").write_text(Path("tests/mobile/endurance.gd").read_text().replace("const LAPS := 10",f"const LAPS := {laps}"))
    project=dst/"project.godot"
    project.write_text(project.read_text().replace("[display]", 'Endurance="*res://scripts/endurance.gd"'+"\n\n[display]"))
elif "--v2" in sys.argv:
    shutil.copy2("tests/mobile/v2_bench.gd",dst/"scripts/v2_bench.gd")
    project=dst/"project.godot"
    project.write_text(project.read_text(encoding="utf8").replace("[display]", 'V2Bench="*res://scripts/v2_bench.gd"'+"\n\n[display]"),encoding="utf8")
else:
    shutil.copy2("tests/mobile/spectre_bench.gd",dst/"scripts/main/boot.gd")
preset=Path("export_presets.cfg").read_text().replace("com.skydodge.game","com.skydodge.bench").replace('package/name="SKY DODGE"','package/name="Sky Test"')
if "--v2" in sys.argv:
    preset=preset.replace("com.skydodge.bench","com.skydodge.benchv2").replace("Sky Test","Sky V2 Test")
(dst/"export_presets.cfg").write_text(preset)
