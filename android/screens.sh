#!/bin/sh
# Takes a picture of each screen on the running emulator, using the sample trip in the debug app.
set -e
mkdir -p shots
adb install -r app/build/outputs/apk/debug/app-debug.apk
for screen in welcome trips create join people trip dates place costs cost settle account; do
  adb shell am force-stop com.roopesh.bunchaway
  if [ "$screen" = welcome ]; then
    adb shell am start -W -n com.roopesh.bunchaway/.MainActivity
  else
    adb shell am start -W -n com.roopesh.bunchaway/.MainActivity --es demo "$screen"
  fi
  sleep 4
  adb exec-out screencap -p > "shots/$screen.png"
done
