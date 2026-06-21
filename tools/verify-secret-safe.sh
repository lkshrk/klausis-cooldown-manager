#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="$ROOT/addon"

python3 - "$TARGET_DIR" <<'PY'
import re
import sys
from pathlib import Path

target = Path(sys.argv[1])
if not target.exists():
    print(f"Target path not found: {target}")
    sys.exit(0)

consumer_pattern = re.compile(r"(?:Query|query)\.Get(?:Spell|Item)Cooldown|GetQueryResult\(")
raw_expr_pattern = re.compile(r"(?:result\.)?(?:startTimeRaw|durationRaw|modRateRaw)")
arith_pattern = re.compile(r"[+\-*/]")

consumers = []
for file_path in sorted(target.rglob("*.lua")):
    if file_path.name == "Query.lua" and file_path.parent.name == "Core":
        continue
    text = file_path.read_text(encoding="utf-8")
    if consumer_pattern.search(text):
        consumers.append(file_path)

issues = []
for file_path in consumers:
    lines = file_path.read_text(encoding="utf-8").splitlines()
    file_has_restricted_guard = any("result.isRestricted" in line for line in lines)
    file_uses_raw_values = any(raw_expr_pattern.search(line) for line in lines)

    for index, line in enumerate(lines, start=1):
        line_stripped = line.strip()
        if raw_expr_pattern.search(line_stripped):
            if arith_pattern.search(line_stripped):
                issues.append((str(file_path), index, "raw-arithmetic", line_stripped))

    if file_uses_raw_values and not file_has_restricted_guard:
        issues.append((str(file_path), 1, "missing-restriction-guard", "File uses raw cooldown values but has no result.isRestricted guard"))

print("=== Secret-safe verification report ===")
print(f"Consumers scanned: {len(consumers)}")
print(f"Unsafe patterns: {len(issues)}")

if issues:
    print("\nDetailed report:")
    for file_path, line_no, issue_type, detail in issues:
        rel = Path(file_path).as_posix().split("/KCDM/", 1)[-1]
        print(f"- {rel}:{line_no} [{issue_type}] {detail}")
else:
    print("\nNo unsafe patterns detected.")

sys.exit(0)
PY
