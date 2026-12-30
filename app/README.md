# Quran playlist, the iPhone app

The website (https://mromasu.github.io/Quran-Tok/) rebuilt in Flutter. It lives on the branch `flutter`, because everything on `main` is published as the website.

- `lib/feed.dart` TikTok mode and memorization, the same rules as `feed.js`
- `lib/reader.dart` the state: place, recitation, repeat, Memorize
- `lib/sound.dart` the recitation, streamed from alquran.cloud, also with the screen locked
- `lib/ear.dart` the voice check (Tilawa), on the device, telemetry off
- `lib/ui/` the screens
- `assets/` made from the website's files with `python3 tool/assets.py <website folder> .` (`strings.json` and the Onest and Readex fonts are kept by hand)

Test: `flutter test`. On a simulator, with pictures: `tool/shots.sh <simulator id> <recording.wav> <folder>`. No recordings belong in this repository.
