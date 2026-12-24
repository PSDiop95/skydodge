"""Read frame summaries from the isolated Android endurance harness."""
import csv
import sys
from collections import Counter
from pathlib import Path
from statistics import median

FIELDS = "lap phase frames duration_us p95_us p99_us peak_us over33 over50 draws static_kib time_ms".split()
FLIGHT = {"night","switch","infra","photo","strike","return"}


def read(path):
    rows = []
    results = []
    done = False
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        if line.startswith(("SCRIPT ERROR","ERROR:")):
            raise ValueError(line)
        if line.startswith("SOAK "):
            values = line.split()[1:]
            rows.append(dict(zip(FIELDS, (v if i == 1 else int(v) for i,v in enumerate(values)), strict=True)))
        elif line.startswith("SOAK_RESULT "):
            results.append(line.split()[1:])
        elif line.startswith("SOAK_DONE "):
            done = True
    return rows, results, done


def verify(rows, results, laps):
    expected = Counter({"boot":1, "hangar":1,"back":laps//5,"brief":laps//5,
                        "load":laps//5,"retry":laps-laps//5,"photo":laps//2,"strike":laps//2})
    expected.update({key:laps for key in ("night","switch","infra","return","results")})
    actual = Counter(row["phase"] for row in rows)
    if actual != expected:
        raise ValueError((expected-actual,actual-expected))
    if results != [[str(i),"completed","true" if i%10 < 5 else "false"] for i in range(laps)]:
        raise ValueError("Résultats ou photos incomplets")


def stats(rows):
    frames = sum(r["frames"] for r in rows)
    elapsed = sum(r["duration_us"] for r in rows)
    return [len(rows),frames,round(frames * 1e6 / elapsed,2),
            round(median(r["p95_us"] for r in rows)/1000,2),
            round(max(r["peak_us"] for r in rows)/1000,2),
            sum(r["over33"] for r in rows),sum(r["over50"] for r in rows)]


if __name__ == "__main__":
    tag = sys.argv[1]
    rows, results, done = read(Path("build")/(tag+"-device.txt"))
    print("done",done,"laps",len(results),"time",rows[-1]["time_ms"]/1000)
    if len(sys.argv)>2:
        count=int(sys.argv[2])
        if not done:
            raise ValueError("Journal incomplet")
        verify(rows,results,count)
        with Path("docs",tag+"-android.csv").open("w",newline="") as stream:
            out=csv.DictWriter(stream,fieldnames=FIELDS,lineterminator="\n")
            out.writeheader()
            out.writerows(rows)
    print("phase n frames fps med_p95 max >33 >50")
    for key in dict.fromkeys(r["phase"] for r in rows):
        print(key,*stats([r for r in rows if r["phase"]==key]))
    flight=[r for r in rows if r["phase"] in FLIGHT]
    if flight:
        print("flight",*stats(flight))
    for block in range(0,len(results),10):
        part=[r for r in flight if block<=r["lap"]<block+10]
        if part:
            print(block,*stats(part))
    print("Back KiB",[r["static_kib"] for r in rows if r["phase"]=="back"])
