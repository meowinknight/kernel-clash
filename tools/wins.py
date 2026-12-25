#!/usr/bin/env python3
"""Adds up the CPU wins printed by tools/test.sh.  usage: wins.py OUTPUT_FILE"""
import collections, re, sys
w = collections.Counter()
for line in open(sys.argv[1]):
    if 'wins:' in line:
        for k, v in re.findall(r'"(\w+)": (\d+)', line):
            w[k] += int(v)
print(dict(w.most_common()))
