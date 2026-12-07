#!/usr/bin/env python3
"""Prints the UDID and name of a simulator on the newest iOS runtime.
For iphone-small, creates an iPhone SE (3rd generation) simulator if none is installed.
Usage: pick-simulator.py iphone|iphone-small|ipad"""
import json, subprocess, sys, re

kind = sys.argv[1]
def simctl(*args):
    return json.loads(subprocess.check_output(["xcrun", "simctl", "list", *args, "-j"]))

def version(identifier):
    return [int(x) for x in re.findall(r"\d+", identifier.split("iOS")[-1])]

data = simctl("devices", "available")
runtimes = sorted((r for r in data["devices"] if "iOS" in r), key=version, reverse=True)
prefs = {
    "iphone": ["iPhone 17 Pro Max", "iPhone 16 Pro Max", "iPhone 17 Pro", "iPhone"],
    # The smallest current screen: the 4.7-inch iPhone SE, else the 6.1-inch iPhone 16e.
    "iphone-small": ["iPhone SE (3rd generation)", "iPhone SE (2nd generation)", "iPhone 16e"],
    "ipad": ["iPad Pro 13-inch", "iPad Pro (12.9-inch)", "iPad Air 13-inch", "iPad"],
}[kind]

def exact(kind):  # small devices are matched by exact name, so "iPhone 17" never picks a Pro
    return (lambda name, pref: name == pref) if kind == "iphone-small" else (lambda name, pref: name.startswith(pref))

match = exact(kind)
for runtime in runtimes:
    for pref in prefs:
        for d in data["devices"][runtime]:
            if match(d["name"], pref):
                print(f'{d["udid"]}\t{d["name"]}\t{runtime.split(".")[-1]}')
                sys.exit(0)

if kind == "iphone-small" and runtimes:
    # Not installed: create one on the newest iOS runtime from the available device types.
    types = {t["name"]: t["identifier"] for t in simctl("devicetypes")["devicetypes"]}
    for pref in prefs:
        if pref not in types:
            continue
        try:
            udid = subprocess.check_output(["xcrun", "simctl", "create", pref, types[pref], runtimes[0]],
                                           stderr=subprocess.STDOUT).decode().strip()
        except subprocess.CalledProcessError as error:  # e.g. the runtime doesn't support that model
            print(f"Could not create {pref}: {error.output.decode().strip()}", file=sys.stderr)
            continue
        print(f'{udid}\t{pref}\t{runtimes[0].split(".")[-1]}')
        sys.exit(0)
    # Last resort: the smallest standard iPhone installed.
    for name in ["iPhone 17", "iPhone 16"]:
        for d in data["devices"][runtimes[0]]:
            if d["name"] == name:
                print(f'{d["udid"]}\t{d["name"]}\t{runtimes[0].split(".")[-1]}')
                sys.exit(0)
sys.exit(f"No {kind} simulator available")
