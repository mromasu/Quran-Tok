#!/bin/sh
# Runs the test on a simulator and takes the pictures: tool/shots.sh <simulator id> <recording.wav> <folder>
mkdir -p "$3"
flutter test integration_test -d "$1" --dart-define=CLIP="$2" 2>&1 | while IFS= read -r l; do
  echo "$l"
  case "$l" in *"SHOT "*) xcrun simctl io "$1" screenshot "$3/${l##*SHOT }.png" >/dev/null 2>&1;; esac
done
