#!/bin/bash
# Upgrade test: a database created by the released 1.0.2 build must open in
# the current build with every row intact, on the oldest and the newest iOS.
#
#   Tools/upgrade-test.sh [path/to/new/CalorieTracker.app]
#
# Needs build/upgrade-baseline/CalorieTracker-1.0.2.app (a simulator build of
# commit 6eebdc9, git-ignored) and the simulators "CT Upgrade Test" (newest
# iOS) and "CT Upgrade Test 17" (iOS 17). Run it after any @Model change.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OLD="$ROOT/build/upgrade-baseline/CalorieTracker-1.0.2.app"
NEW="${1:-$ROOT/build/DerivedData/Build/Products/Debug-iphonesimulator/CalorieTracker.app}"
BUNDLE=com.prxfitness.calorietracker
TABLES="ZPRODUCT ZDIARYENTRY ZUSERSETTINGS"
failed=0

[ -d "$OLD" ] || { echo "FAIL: baseline app missing at $OLD"; exit 2; }
[ -d "$NEW" ] || { echo "FAIL: new app missing at $NEW (build first)"; exit 2; }

store() {
    echo "$(xcrun simctl get_app_container "$1" "$BUNDLE" data)/Library/Application Support/default.store"
}

counts() {
    local db; db="$(store "$1")"
    for table in $TABLES; do
        printf '%s=%s ' "$table" "$(sqlite3 "$db" "select count(*) from $table" 2>/dev/null)"
    done
}

for SIM in "CT Upgrade Test" "CT Upgrade Test 17"; do
    UDID=$(xcrun simctl list devices | grep -F "$SIM (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
    if [ -z "$UDID" ]; then echo "FAIL [$SIM]: simulator not found"; failed=1; continue; fi

    xcrun simctl boot "$UDID" 2>/dev/null
    xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1
    xcrun simctl uninstall "$UDID" "$BUNDLE" 2>/dev/null

    xcrun simctl install "$UDID" "$OLD"
    xcrun simctl launch "$UDID" "$BUNDLE" -seedSample 1 -skipOnboarding 1 >/dev/null
    sleep 10
    xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null
    sleep 2
    before="$(counts "$UDID")"

    xcrun simctl install "$UDID" "$NEW"
    xcrun simctl launch "$UDID" "$BUNDLE" -skipOnboarding 1 >/dev/null
    sleep 10
    # Captured first: `grep -q` on a live pipe ends it early (SIGPIPE).
    services="$(xcrun simctl spawn "$UDID" launchctl list 2>/dev/null)"
    case "$services" in *"$BUNDLE"*) alive=yes ;; *) alive=no ;; esac
    xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null
    sleep 2
    after="$(counts "$UDID")"

    if [ "$alive" = yes ] && [ "$before" = "$after" ] && [ -n "${before// /}" ]; then
        echo "PASS [$SIM]: $after"
    else
        echo "FAIL [$SIM]: running=$alive before: $before after: $after"
        failed=1
    fi
done

exit $failed
