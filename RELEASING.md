# Releasing the Android app

Push to `main`. GitHub then runs the tests, builds the signed bundle and sends
it to Google Play. If a test fails, nothing is published. Google reviews
production updates before users get them.

Before a release users should notice:

1. Raise `version:` in `pubspec.yaml` (for example `1.0.3` to `1.0.4`). The
   build number is set automatically.
2. Update `distribution/whatsnew/whatsnew-en-US` (at most 500 characters).

| I want to | Do this |
| --- | --- |
| Test on my phone first | Actions > Release Android to Play Store > Run workflow > `internal` |
| Stop publishing for a while | Set the repository variable `ENABLE_PLAY_UPLOAD` to `false` |
| Send every push to testers only | Set the repository variable `PLAY_TRACK` to `internal` |
| Push without a release | Use another branch, or change only docs, `.github`, `ios` or store files |

Do not upload bundles by hand with a higher build number than the workflow's:
Play would then refuse the automatic ones.
