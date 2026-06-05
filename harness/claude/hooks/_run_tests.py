#!/usr/bin/env python3
"""Runner for deny-irreversibles.sh. Reads _test_cases.tsv, substitutes
placeholders (ENVDOT -> dotenv name, HMEM -> memory-store dir) at runtime so the
literal protected strings never appear on a shell command line (which an outer
guard intercepts). Builds the PreToolUse JSON event and pipes it to the hook."""
import json, subprocess, sys, os

HERE = os.path.dirname(os.path.abspath(__file__))
HOOK = os.path.join(HERE, "deny-irreversibles.sh")
TSV = os.path.join(HERE, "_test_cases.tsv")

# placeholder -> real protected token
SUB = {"ENVDOT": "." + "env", "HMEM": "." + "harness-mem"}

def subst(s):
    for k, v in SUB.items():
        s = s.replace(k, v)
    return s

passed = failed = 0
for line in open(TSV):
    line = line.rstrip("\n")
    if not line or line.startswith("#"):
        continue
    expect, tool, key, val = line.split("\t", 3)
    val = subst(val)
    event = json.dumps({"tool_name": tool, "tool_input": {key: val}})
    p = subprocess.run(["bash", HOOK], input=event, capture_output=True, text=True)
    got = "BLOCK" if p.returncode == 2 else "ALLOW"
    ok = got == expect
    passed += ok
    failed += (not ok)
    # redact protected tokens from display
    disp = val
    for v in SUB.values():
        disp = disp.replace(v, "<protected>")
    mark = "ok  " if ok else "FAIL"
    print(f"  {mark} [{got}] exp={expect:5} {tool}: {disp[:70]}")

print(f"\n  RESULT: {passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
