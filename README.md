# Tally Finder for iPhone and iPad

Frees space and finds things, all on the device:

- **Similar photos**: groups look-alikes, picks the best (sharp, eyes open, nothing in the way), you confirm.
- **Exact duplicates, blurry and dark, old screenshots, big videos**: tick what you don't need.
- **Duplicate files** in folders you pick in Files: exactly the same, same words in another kind of file, or almost the same.
- **Search**: words inside photos, what a photo shows, file names and the words in documents.

Nothing is deleted until the Review screen. Photos go to Recently Deleted for 30 days.

## Layout

| File | What |
|---|---|
| `lib/analysis.dart` | Comparing photos, sharpness, covered-photo check, choosing the best |
| `lib/library.dart` | The photo library (and a sample library for the PC) |
| `lib/files.dart` | Duplicate files and reading documents |
| `lib/state.dart` | Scan, what is marked, delete, search |
| `lib/ui/` | Screens: home, picker, grid, docs, review, search, settings |
| `ios/Runner/AppDelegate.swift` | Folder picker, PDF words, storage, Apple Vision (faces, words, labels) |

## Build

- Check: `flutter analyze` and `flutter test` (the `shots_test` draws every screen to `test/shots/`).
- iPhone/iPad: `gh workflow run ios.yml` builds an unsigned `TallyFinder.ipa` on a GitHub Mac; Sideloadly signs and installs it.
- Version: bump `lib/version.dart` and `pubspec.yaml` together, one step per build (1.0, 1.1, ...).
