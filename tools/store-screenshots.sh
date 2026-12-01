#!/bin/bash
# Takes the screenshots for the App Store product page and puts them in ./screenshots
# (which git ignores: they are large, and this script makes them again).
#
#   iphone/  1320 x 2868   iPhone 6.9-inch, upright       the real app in a simulator
#   ipad/    2752 x 2064   iPad 13-inch, on its side      the real app in a simulator (turned upright afterwards)
#   mac/     2880 x 1800   Mac                            the app's table view, rendered
#
# The simulators are created for the run and deleted afterwards, so no simulator you use is
# touched. Run from anywhere:  tools/store-screenshots.sh
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/screenshots"
WORK="${TMPDIR:-/tmp}/mahjong-atlas-screenshots"
# iOS runtimes, newest first. Not every runtime accepts every device, so each is tried in turn.
RUNTIMES=$(xcrun simctl list runtimes | awk '/^iOS/ {print $NF}' | sort -r)
rm -rf "$WORK" "$OUT"; mkdir -p "$WORK" "$OUT/iphone" "$OUT/ipad" "$OUT/mac"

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

shoot iphone com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max
shoot ipad com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB
(cd MahjongKit && swift run Snapshots "$OUT/mac" store)

# A simulator saves its screen the way the device is built, so an iPad held on its side comes
# out sideways. Turn those the right way up.
for f in "$OUT"/ipad/*.png; do
  [ "$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')" -lt "$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')" ] \
      && sips -r 270 "$f" >/dev/null
done

# The App Store refuses pictures with transparency, so save each one without an alpha channel.
for f in "$OUT"/*/*.png; do
  sips -s format jpeg -s formatOptions 100 "$f" --out "$WORK/flat.jpg" >/dev/null
  sips -s format png "$WORK/flat.jpg" --out "$f" >/dev/null
done
# Drop the simulator's orientation tag and other metadata: the pictures are already the right
# way up, and a tag saying otherwise would turn them again in a browser or on the App Store.
python3 -I tools/strip-png-metadata.py "$OUT"/*/*.png

for d in iphone ipad mac; do
  echo "$d: $(ls "$OUT/$d" | wc -l | tr -d ' ') pictures, $(sips -g pixelWidth -g pixelHeight "$(ls "$OUT/$d"/*.png | head -1)" | awk '/pixel/ {printf "%s ", $2}')"
done
