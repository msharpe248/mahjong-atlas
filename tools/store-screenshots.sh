#!/bin/bash
# Takes the screenshots for the App Store product page and puts them in ./screenshots
# (which git ignores: they are large, and this script makes them again).
#
#   iphone/        1206 x 2622   iPhone, medium display (the size Apple requires), upright
#   iphone-large/  1320 x 2868   iPhone, large display, upright
#   ipad/          2752 x 2064   iPad 13-inch, on its side (turned upright afterwards)
#   duo/           1398 x 2034   iPhone Duo closed, upright: its outer screen
#   duo-open/      2853 x 2007   iPhone Duo open, on its side: the table view, rendered
#   mac/           2880 x 1800   Mac: the app's table view, rendered
#
# The iPhone and iPad pictures are the real app in a simulator. The simulators are created for
# the run and deleted afterwards, so no simulator you use is touched. A Duo simulator starts
# closed and nothing on the command line opens it, so the open Duo is drawn off screen, as
# the Mac is. Run from anywhere:
#
#   tools/store-screenshots.sh                 every set
#   tools/store-screenshots.sh iphone ipad     only the sets named; the others are left alone
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/screenshots"
WORK="${TMPDIR:-/tmp}/mahjong-atlas-screenshots"
# iOS runtimes, newest first. Not every runtime accepts every device, so each is tried in turn.
RUNTIMES=$(xcrun simctl list runtimes | awk '/^iOS/ {print $NF}' | sort -r)
SETS="${*:-iphone iphone-large ipad duo duo-open mac}"
rm -rf "$WORK"; mkdir -p "$WORK"
for d in $SETS; do
  case "$d" in iphone|iphone-large|ipad|duo|duo-open|mac) rm -rf "$OUT/$d"; mkdir -p "$OUT/$d" ;; *) echo "unknown set: $d"; exit 1 ;; esac
done
wanted() { case " $SETS " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

shoot() {  # <folder> <simulator device type>
  local tag=$1 type=$2 dev="" runtime
  for runtime in $RUNTIMES; do
    dev=$(xcrun simctl create "Atlas screenshots $tag" "$type" "$runtime" 2>/dev/null) && break || dev=""
  done
  [ -n "$dev" ] || { echo "$tag: no installed iOS runtime can run $type"; return 1; }
  trap 'xcrun simctl delete "$dev" >/dev/null 2>&1 || true' RETURN
  xcrun simctl boot "$dev"
  xcrun simctl status_bar "$dev" override --time "9:41" --batteryState charged --batteryLevel 100 \
      --wifiBars 3 --cellularBars 4 --dataNetwork wifi
  TEST_RUNNER_STORE_SCREENSHOTS=1 xcodebuild -project Mahjong.xcodeproj -scheme "Mahjong iOS" \
      -destination "id=$dev" -derivedDataPath "$WORK/dd" -resultBundlePath "$WORK/$tag.xcresult" \
      -collect-test-diagnostics never "-only-testing:Mahjong iOS UITests/StoreScreenshots" test \
      > "$WORK/$tag.log" 2>&1 || { grep -E "error:|XCTAssert|failed" "$WORK/$tag.log" | head -20; echo "$tag: the test run failed; see $WORK/$tag.log"; }
  xcrun xcresulttool export attachments --path "$WORK/$tag.xcresult" --output-path "$WORK/$tag" >/dev/null
  python3 - "$WORK/$tag" "$OUT/$tag" <<'PY'
import json, os, shutil, sys
src, dst = sys.argv[1], sys.argv[2]
for test in json.load(open(os.path.join(src, "manifest.json"))):
    for a in test.get("attachments", []):
        name = (a.get("suggestedHumanReadableName") or a["exportedFileName"]).split("_")[0]
        if a["exportedFileName"].endswith(".png"):
            shutil.copy(os.path.join(src, a["exportedFileName"]), os.path.join(dst, name + ".png"))
PY
  xcrun simctl shutdown "$dev" || true
}

if wanted iphone; then shoot iphone com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro; fi
if wanted iphone-large; then shoot iphone-large com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max; fi
if wanted ipad; then shoot ipad com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB; fi
if wanted duo; then shoot duo com.apple.CoreSimulator.SimDeviceType.iPhone-Duo; fi
if wanted duo-open; then (cd MahjongKit && swift run Snapshots "$OUT/duo-open" store-duo); fi
if wanted mac; then (cd MahjongKit && swift run Snapshots "$OUT/mac" store); fi

# A simulator saves its screen the way the device is built, so an iPad held on its side comes
# out sideways. Turn those the right way up.
if wanted ipad; then for f in "$OUT"/ipad/*.png; do
  [ "$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')" -lt "$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')" ] \
      && sips -r 270 "$f" >/dev/null
done; fi

# The App Store refuses pictures with transparency, so save each one without an alpha channel.
for d in $SETS; do for f in "$OUT/$d"/*.png; do
  sips -s format jpeg -s formatOptions 100 "$f" --out "$WORK/flat.jpg" >/dev/null
  sips -s format png "$WORK/flat.jpg" --out "$f" >/dev/null
done; done
# Drop the simulator's orientation tag and other metadata: the pictures are already the right
# way up, and a tag saying otherwise would turn them again in a browser or on the App Store.
for d in $SETS; do python3 -I tools/strip-png-metadata.py "$OUT/$d"/*.png; done

for d in $SETS; do
  echo "$d: $(ls "$OUT/$d" | wc -l | tr -d ' ') pictures, $(sips -g pixelWidth -g pixelHeight "$(ls "$OUT/$d"/*.png | head -1)" | awk '/pixel/ {printf "%s ", $2}')"
done
