#!/bin/sh
# Prints the identifier of a simulator: the one named by IOS_SIMULATOR, or otherwise a device of
# DEVICE_KIND (iPad or iPhone; default iPad) on the newest installed iOS version. Among iPads that
# is an iPad (A16) where there is one, and an iPad mini only where there is no other: simctl lists
# the devices in another order on each Mac, and the board tests expect the card beside the ladder,
# which a mini has no room for. The same order as tabletop-kit's run-ipad-uitests.sh. Prints the
# device's name to standard error, and nothing at all when there is none.
set -eu

xcrun simctl list devices available --json | /usr/bin/python3 -c '
import json
import os
import sys

wanted = os.environ.get("IOS_SIMULATOR", "")
kind = os.environ.get("DEVICE_KIND") or "iPad"
runtimes = json.load(sys.stdin)["devices"]


def version(runtime):
    digits = runtime.rsplit("iOS-", 1)[-1].split("-")
    return [int(part) for part in digits if part.isdigit()]


def rank(candidate):
    installed, device = candidate
    if kind != "iPad":
        return (installed,)
    return ("mini" not in device["name"], installed, device["name"] == "iPad (A16)")


candidates = [
    (version(runtime), device)
    for runtime, devices in runtimes.items() if "iOS" in runtime
    for device in devices
    if (device["name"] == wanted if wanted else device["name"].startswith(kind))
]
candidates.sort(key=rank)
if candidates:
    installed, device = candidates[-1]
    print("The simulator chosen is", device["name"], "on iOS", ".".join(map(str, installed)) + ".", file=sys.stderr)
    print(device["udid"])
'
