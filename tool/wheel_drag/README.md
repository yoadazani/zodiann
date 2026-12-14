# Wheel drag on a phone

Drives slow and fast circular drags of the wheel and counts the frames the display showed late (ZOD-NFR-002). It counts skipped frames. It does not judge how smooth the motion looks, or the lag behind a real finger.

Use only the side-by-side test app, `com.zodiann.app.devicetest`. Never install over, open or clear `com.zodiann.app`. Pass `-s <device id>` to every `adb` command. The commands are for Git Bash. Set `MSYS_NO_PATHCONV=1`, and because it stops path translation, give local paths as `C:/...`:

```
export MSYS_NO_PATHCONV=1
SDK="$(cygpath -m "$LOCALAPPDATA")/Android/Sdk"
ADB="$SDK/platform-tools/adb.exe"
OUT="$(cygpath -m "$(mktemp -d)")"      # build output, outside the repository
```

## The app under test

In `apps/astro_mobile`:

```
flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/support/full_load_app.dart
"$SDK/build-tools/36.0.0/aapt2" dump packagename build/app/outputs/flutter-apk/app-profile.apk   # must print com.zodiann.app.devicetest
"$ADB" -s <device id> install -r -t build/app/outputs/flutter-apk/app-profile.apk
"$ADB" -s <device id> shell am start -S -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity
```

Delete the APK before a build, and check that the build succeeded before reading it: a failed build leaves the old one.

## The injector

Build it (`javac` from a JDK 17 on the path), then copy it to the phone. From the repository root:

```
javac --release 11 -cp "$SDK/platforms/android-36/android.jar" -d "$OUT/cls" tool/wheel_drag/Circle.java
(cd "$OUT" && "$SDK/build-tools/36.0.0/d8.bat" --output . cls/Circle.class)
"$ADB" -s <device id> push "$OUT/classes.dex" /data/local/tmp/zcircle.dex
"$ADB" -s <device id> shell "CLASSPATH=/data/local/tmp/zcircle.dex app_process / Circle <cx> <cy> <radius> <seconds> <seconds per turn>"
"$ADB" -s <device id> shell rm /data/local/tmp/zcircle.dex     # when finished
```

`<cx> <cy>` is the centre of the wheel in device pixels, read from a screenshot (`"$ADB" -s <device id> exec-out screencap -p > "$OUT/wheel.png"`). On a Galaxy A51, page at the top, it is 540 1077, and a radius of 300 starts on the wheel.

## One run

Before **every** run, check that the test app is in front, and send no touch if it is not:

```
"$ADB" -s <device id> shell "dumpsys window | grep -m1 mCurrentFocus"   # com.zodiann.app.devicetest/
```

| Drag | Centre | Seconds | Seconds per turn |
|---|---|---|---|
| Slow | the wheel | 9 | 6 (1.5 turns) |
| Fast | the wheel | 9.5 | 1 (9.5 turns) |
| Scroll baseline, slow | 540 1900 | 9 | 6 |
| Scroll baseline, fast | 540 1900 | 9 | 1 |

The baseline circles below the wheel, so the page scrolls and the wheel is not repainted. Scroll the page back to the top (restart the app) before a wheel drag.

A wheel drag counts only if screenshots taken before and after it show that the page did not scroll (rows 300 to 520 are identical) and that the wheel turned (at least 20 % of the pixels in rows 600 to 1550 differ; 28 to 29 % was measured). These rows are for the Galaxy A51. So that the two screenshots differ, a wheel drag lasts a non-whole number of turns.

## Counting

The counted window is 6 s, starting 2 s into the drag, in one `adb shell`:

```
CLASSPATH=/data/local/tmp/zcircle.dex app_process / Circle ... >/dev/null &
sleep 2
dumpsys SurfaceFlinger --timestats -disable -clear -enable
sleep 6
dumpsys SurfaceFlinger --timestats -dump
dumpsys SurfaceFlinger --timestats -disable
wait
```

In the dump, take the layer whose `layerName` starts with `SurfaceView[com.zodiann.app.devicetest`, and its `present2present histogram`. Each bucket is the time between two frames on the display. A frame is **late** when that time is in a bucket above `17ms` (at 60 Hz a skipped frame shows as `33ms`). Also record the highest bucket with a count.
