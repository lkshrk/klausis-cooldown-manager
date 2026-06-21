#!/usr/bin/env python3
import pathlib
import re
import sys


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: python3 tools/check_toc.py <path-to-toc>")
        return 2

    toc_path = pathlib.Path(sys.argv[1])
    if not toc_path.is_file():
        print(f"ERROR: TOC not found: {toc_path}")
        return 1

    lines: list[str] = toc_path.read_text(encoding="utf-8").splitlines()
    errors: list[str] = []

    interface_values: list[int] = []
    has_saved_variables = False

    referenced: list[str] = []
    for raw in lines:
        line = raw.strip()
        if not line or line.startswith("#"):
            if line.startswith("## Interface:"):
                for token in re.finditer(r"\d+", line):
                    interface_values.append(int(token.group(0)))
            if line.startswith("## SavedVariables:"):
                payload = line.split(":", 1)[1]
                vars_list = [
                    item.strip() for item in payload.split(",") if item.strip()
                ]
                if "KCDMDB" in vars_list:
                    has_saved_variables = True
            continue

        referenced.append(line)

    if not interface_values:
        errors.append("missing metadata: ## Interface")
    elif max(interface_values) < 120000:
        errors.append(
            f"invalid interface: max {max(interface_values)} is less than 120000"
        )

    if not has_saved_variables:
        errors.append("missing metadata: ## SavedVariables contains KCDMDB")

    for rel in referenced:
        target: pathlib.Path = toc_path.parent / rel
        if not target.is_file():
            errors.append(f"missing file: {rel}")

    if errors:
        print("FAIL")
        for msg in errors:
            print(f" - {msg}")
        return 1

    print(f"OK: metadata valid; {len(referenced)} referenced files found")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
