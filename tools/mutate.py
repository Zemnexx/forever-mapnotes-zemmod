"""ForeverMapNotes (ZemMod) mutation checks: each break of the ZemMod code must fail at least one test.

Each entry in MUTANTS is (label, file under ForeverMapNotes/, text, replacement). For each, the
project is copied to a throwaway folder, the text replaced once, and the whole test suite run
there. A break the tests catch prints FAILED (or TIMEOUT: tests that hang are caught too). One
printed OK survived: the tests missed it - add a test, or drop dead code.

    python tools/mutate.py                       all of them
    python tools/mutate.py stations: spawn:      labels starting with these
    python tools/mutate.py file=Minimap.lua      the breaks in that file
    python tools/mutate.py --list                how many, per file, and how long

When you change code a break's text no longer matches, it prints PATTERN NOT FOUND: update its
text. The exit code is 1 when any break survived or didn't match. A new feature adds its breaks
here, in the same style, and HANDOFF.md lists them. (The archived node alerts' checks aren't here.)
"""
import pathlib
import shutil
import subprocess
import sys
import tempfile
import time

SRC = pathlib.Path(__file__).resolve().parent.parent   # the project folder
TIMEOUT = 120         # seconds a test run may take before it counts as hung (caught)
SECONDS_EACH = 10     # rough, for --list
IGNORE = shutil.ignore_patterns("*.zip", "__pycache__", ".cache", ".questiedb", ".git", "archive")

MUTANTS = [
    ("stations: defaultOff ignored", "Core.lua", "return not (t and t.defaultOff)\n\tend\n\treturn v ~= false", "return true\n\tend\n\treturn v ~= false"),
    ("stations: SetTypeShown stores always", "Core.lua", "if on == default then\n\t\tself.db.types[key] = nil", "if false then\n\t\tself.db.types[key] = nil"),
    ("stations: craftMine ignored", "Core.lua", "if db.craftMine and t.cat == \"craft\"", "if false and t.cat == \"craft\""),
    ("stations: no station data in pins", "Core.lua", "if ns.CraftData and ns.CraftData[mapID] then", "if false then"),
    ("stations: any continent", "Stations.lua", "if pc and s.c == pc then", "if pc and s.c then"),
    ("stations: nearest toggles off", "Stations.lua", "if not (cur and cur.map == pin.map", "if true or not (cur and cur.map == pin.map"),
    ("stations: no exact match first", "Stations.lua", "return exact or start or part", "return part or start or exact"),
    ("stations: rank ignored in tooltip", "Stations.lua", "if rank then", "if false then"),
    ("stations: menu select-all old way", "Menu.lua", "core:SetTypeShown(key, true)", "ns.Core.db.types[key] = nil"),
    ("spawn: style never applied", "Minimap.lua", "\t\t\t\tstyleSpawnPin(b, pin, db.spawnStyle)\n", ""),
    ("spawn: reused icon stays hidden", "Minimap.lua", "\t\tb.Icon:SetAlpha(1)\n\t\tb.Icon:Show()\n\t\tif b.spawnRing then", "\t\tb.Icon:SetAlpha(1)\n\t\tif b.spawnRing then"),
    ("spawn: faded not faded", "Minimap.lua", "b.Icon:SetAlpha(FADED_ALPHA)", "b.Icon:SetAlpha(1)"),
    ("spawn: ring inside the pin", "Minimap.lua", "local r = pinSize / 2 + 1", "local r = pinSize / 2 - 1"),
    ("spawn: stations get rings", "Minimap.lua", "if not SPAWN_COLORS[pin.cat] or style == \"icons\" then", "if style == \"icons\" then"),
    ("spawn: default icons", "Core.lua", 'spawnStyle = "rings",', 'spawnStyle = "icons",'),
]


def pick(args):
    prefixes = tuple(a for a in args if not a.startswith("file=") and not a.startswith("--"))
    files = tuple(a[5:] for a in args if a.startswith("file="))
    if not (prefixes or files):
        return list(MUTANTS)
    return [m for m in MUTANTS if (prefixes and m[0].startswith(prefixes)) or m[1] in files]


def listing(chosen):
    per_file = {}
    for m in chosen:
        per_file[m[1]] = per_file.get(m[1], 0) + 1
    for rel, n in sorted(per_file.items()):
        print("%4d  %s" % (n, rel))
    print("%4d  breaks, about %d min" % (len(chosen), max(1, round(len(chosen) * SECONDS_EACH / 60))))


def run(chosen):
    caught = missed = unmatched = hung = 0
    began = time.time()
    with tempfile.TemporaryDirectory(prefix="fmn-mutants-") as tmp:
        work = pathlib.Path(tmp) / "project"
        for label, rel, old, new in chosen:
            if work.exists():
                shutil.rmtree(work)
            shutil.copytree(SRC, work, ignore=IGNORE)
            f = work / "ForeverMapNotes" / rel
            text = f.read_text(encoding="utf-8")
            if old not in text:
                unmatched += 1
                print("%-30s PATTERN NOT FOUND" % label, flush=True)
                continue
            f.write_text(text.replace(old, new, 1), encoding="utf-8", newline="\n")
            try:
                r = subprocess.run([sys.executable, "-m", "unittest", "discover", "-s", "tests"], cwd=work,
                                   capture_output=True, text=True, timeout=TIMEOUT)
            except subprocess.TimeoutExpired:
                caught, hung = caught + 1, hung + 1
                print("%-30s TIMEOUT (tests hang: caught)" % label, flush=True)
                continue
            tail = r.stderr.strip().splitlines()[-1] if r.stderr.strip() else "?"
            failed = sorted({line.split(" ")[1] for line in r.stderr.splitlines() if line.startswith(("FAIL:", "ERROR:"))})
            if r.returncode == 0:
                missed += 1
            else:
                caught += 1
            print("%-30s %-28s %s" % (label, tail, ", ".join(failed[:3]) + (" ..." if len(failed) > 3 else "")),
                  flush=True)
    print("%d of %d caught (%d hung), %d missed, %d not found - %d min"
          % (caught, len(chosen), hung, missed, unmatched, round((time.time() - began) / 60)))
    return 1 if (missed or unmatched) else 0


if __name__ == "__main__":
    args = sys.argv[1:]
    chosen = pick(args)
    if "--list" in args:
        listing(chosen)
    else:
        sys.exit(run(chosen))
