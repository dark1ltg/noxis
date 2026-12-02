#!/usr/bin/env python3
"""Build a hybrid ISO using boot/EFI layout discovered from the source Kubuntu ISO.

Avoids hardcoded EFI partition byte intervals that break when the input ISO changes.
"""
from __future__ import annotations

import shlex
import subprocess
import sys


def main() -> int:
    if len(sys.argv) != 5:
        print(
            f"Usage: {sys.argv[0]} <source.iso> <out.iso> <volume-id> <extract-dir>",
            file=sys.stderr,
        )
        return 2

    iso_in, out_iso, volid, extract = sys.argv[1:5]
    raw = subprocess.check_output(
        ["xorriso", "-indev", iso_in, "-report_system_area", "as_mkisofs"],
        stderr=subprocess.DEVNULL,
        text=True,
    )

    cmd: list[str] = [
        "xorriso",
        "-as",
        "mkisofs",
        "-r",
        "-J",
        "-joliet-long",
        "-l",
        "-o",
        out_iso,
    ]

    seen_volid = False
    for line in raw.splitlines():
        line = line.strip()
        if not line or line.startswith("--modification-date"):
            continue
        parts = shlex.split(line)
        if not parts:
            continue
        if parts[0] == "-V":
            cmd.extend(["-V", volid])
            seen_volid = True
            continue
        cmd.extend(parts)

    if not seen_volid:
        cmd.extend(["-V", volid])

    cmd.append(extract)
    print("+", " ".join(shlex.quote(c) for c in cmd), flush=True)
    subprocess.check_call(cmd)
    return 0


if __name__ == "__main__":
    sys.exit(main())
