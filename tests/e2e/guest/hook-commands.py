#!/usr/bin/env python3
"""Print the commands in an agent's hook settings (JSON) that call
block-antigravity-hook, one per line. Used by criterion H5."""
import json, sys


def walk(x):
    if isinstance(x, dict):
        c = x.get("command")
        if isinstance(c, str) and "block-antigravity-hook" in c:
            print(c)
        for v in x.values():
            walk(v)
    elif isinstance(x, list):
        for v in x:
            walk(v)


walk(json.load(open(sys.argv[1])))
