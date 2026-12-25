# CI/CD

Two GitHub Actions workflows run on GitHub-hosted Ubuntu runners
(`runs-on: ubuntu-latest`). No self-hosted runner is used.

| Workflow | When | What |
|---|---|---|
| `CI` (`.github/workflows/ci.yml`) | every push to `main`, every pull request, or by hand | `flutter analyze` and `flutter test`; on a push to `main` it also builds a signed APK |
| `Release` (`.github/workflows/release.yml`) | pushing a tag like `v1.2.0` | analyzes, tests, builds a signed APK and publishes it as a GitHub release |

## APKs

- **Every push to `main`:** the APK is attached to the CI run as an
  artifact named `record-to-fit-<date>-<sha>.apk`. Open the run under
  **Actions** and download it from **Artifacts**. Artifacts are kept for
  30 days.
- **Releases:** push a tag and the APK is attached to a release:

  ```sh
  git tag v1.1.0
  git push origin v1.1.0
  ```

  The tag sets the version name (1.1.0).

The version code is the number of commits on the branch, so each newer build
installs over the one before it. A build made on your own computer still has
version code 1 from `pubspec.yaml`. Android won't install it over a CI build
unless you uninstall the app first, which deletes the app's data, so take a
backup first.

## Signing secrets

The APK build needs four repository secrets. Without them the tests still
run, but the CI build is skipped with a warning and the release fails.

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | the upload keystore (`upload-keystore.jks`), base64-encoded |
| `ANDROID_KEYSTORE_PASSWORD` | `storePassword` from `android/key.properties` |
| `ANDROID_KEY_PASSWORD` | `keyPassword` from `android/key.properties` |
| `ANDROID_KEY_ALIAS` | `keyAlias` from `android/key.properties` |

Set them from the project folder with the GitHub CLI in PowerShell. Each of
the last three commands asks you to type or paste the value:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("android\app\upload-keystore.jks")) | gh secret set ANDROID_KEYSTORE_BASE64
gh secret set ANDROID_KEYSTORE_PASSWORD
gh secret set ANDROID_KEY_PASSWORD
gh secret set ANDROID_KEY_ALIAS
```

GitHub hides secret values in logs. The workflows write the keystore and
`key.properties` only for the build and delete them afterwards. Neither file
is ever committed.

Anyone with admin or write access to the repository can run workflows that
use these secrets. Pull requests from forks never receive them.
