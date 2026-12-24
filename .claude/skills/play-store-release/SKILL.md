---
name: play-store-release
description: Put a Flutter (or plain Gradle) Android app on Google Play and set up a GitHub Actions pipeline that uploads a signed App Bundle to the internal testing track whenever a tag containing "release-production" is pushed. Use when asked to publish an app to the Play Store, prepare its store listing, set up release signing, or add or fix the Play upload pipeline in any app repo.
---

# Play Store release for an Android app

Works for any Flutter app. For a plain Gradle app, swap the Flutter build steps in the
workflow for `./gradlew bundleRelease` and keep the rest.

The pieces:
1. A permanent package name (application id).
2. An upload key (keystore) that signs every bundle, with Play App Signing on.
3. The workflow `.github/workflows/play-store-release.yml` (copy it from this repo).
4. A Google Cloud service account that may release in Play Console.
5. The Play Console app: listing, policy forms, first upload by hand.

## 1. Package name

Read `applicationId` in `android/app/build.gradle(.kts)`. It can never change after the first
upload, so make sure the owner chose it (not `com.example.*`). Keep `namespace` the same.

## 2. Release signing

`android/app/build.gradle.kts` must read `android/key.properties` when it exists:

```kotlin
val keystoreProperties = java.util.Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) keystoreProperties.load(java.io.FileInputStream(keystorePropertiesFile))
android {
    signingConfigs {
        if (keystorePropertiesFile.exists()) create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
        }
    }
    buildTypes { release {
        signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release")
                        else signingConfigs.getByName("debug")
    } }
}
```

`.gitignore` must list `*.jks`, `*.keystore`, `key.properties`. Never commit the key.

The owner makes the upload key once, on their own computer (any machine with Java):

```
keytool -genkeypair -v -keystore upload-keystore.jks -storetype PKCS12 -alias upload \
  -keyalg RSA -keysize 4096 -validity 10000
base64 -w0 upload-keystore.jks > upload-keystore.base64.txt   # macOS: base64 -i upload-keystore.jks
```

They keep `upload-keystore.jks` and its password somewhere safe (password manager). With Play
App Signing (the default for new apps) Google holds the real app signing key, so a lost upload
key can be reset from Play Console > Test and release > App integrity.

## 3. The workflow

Copy `.github/workflows/play-store-release.yml` and change only its "App settings" block:
`PACKAGE_NAME`, `FLUTTER_VERSION`, `JAVA_VERSION`, `BUILD_ARGS` (dart-defines, flavor).

What it does on a tag that contains `release-production` (e.g. `v1.2.0-release-production`):
checks secrets, runs `flutter analyze` and `flutter test`, builds a signed AAB, refuses a
debug-signed bundle, writes release notes (tag message, or commit subjects since the last
release tag, 500 characters max), keeps the AAB as a build artifact and uploads it with
`r0adkll/upload-google-play` to the internal track.

- versionCode = minutes since 1 Jan 2020, so it always goes up with no file to bump.
- versionName = the x.y.z in the tag, else the `version:` in `pubspec.yaml`.
- Run it by hand from the Actions tab with "Upload" unticked to only build a signed AAB
  (that is how to get the first bundle for the manual upload).

Repository secrets (Settings > Secrets and variables > Actions > New repository secret):

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | contents of `upload-keystore.base64.txt` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | optional, default `upload` |
| `ANDROID_KEY_PASSWORD` | optional, default = keystore password |
| `PLAY_SERVICE_ACCOUNT_JSON` | whole JSON key file of the service account |

Optional repository variables: `PLAY_TRACK` (default `internal`), `PLAY_RELEASE_STATUS`
(default `completed`; set `draft` while the app has never had a release rolled out, because
the Play API refuses non-draft releases on a draft app).

Secrets and keys are the owner's to create and paste. An agent prepares the steps and the
files, and never types or repeats a password or key.

## 4. Service account for uploads

Once per Play developer account (one service account can serve every app):
1. Google Cloud console > pick or create a project > APIs & Services > enable
   "Google Play Android Developer API".
2. IAM & Admin > Service accounts > Create (name e.g. `play-uploader`). No Cloud roles needed.
3. Open it > Keys > Add key > JSON. The file downloads once; it goes into the
   `PLAY_SERVICE_ACCOUNT_JSON` secret, then delete the local copy.
4. Play Console > Users and permissions > Invite new users > the service account email >
   App permissions: add the app with "Release apps to testing tracks" (add "Release to
   production" only if production uploads are wanted) > Invite.

## 5. Play Console, first release

The Play API can't create an app or make its first upload, so the first bundle goes in by hand.

1. Developer account: the owner creates and pays for it (one-time fee) and verifies identity.
   Personal accounts created after Nov 2023 must run a closed test with at least 12 testers for
   14 days before production is unlocked; organisation accounts don't.
2. Create app: name, default language, App/Game, Free/Paid (Free can't later become Paid).
   The declarations on that page are the owner's to tick.
3. Store listing (Grow users > Store presence > Main store listing):
   - App name 30 characters, short description 80, full description 4000.
   - App icon 512 x 512 PNG (32-bit, max 1 MB).
   - Feature graphic 1024 x 500 PNG or JPEG, no transparency.
   - 2 to 8 phone screenshots, PNG or JPEG, 9:16 or 16:9, sides 320 to 3840 px.
   - Category (e.g. Business or Finance), contact email, website.
4. App content (Policy > App content), each one a declaration by the owner:
   privacy policy URL, app access (give reviewers a working demo login if the app needs one),
   ads, content rating questionnaire, target audience, data safety, government app,
   financial features, health, account deletion URL (needed when users can create accounts
   in the app; a web page that explains how to delete the account and data).
5. Test and release > Testing > Internal testing > Create new release > upload the AAB >
   release notes > Save > Review > Start rollout. Add testers (email list) and share the
   opt-in link.
6. After that, every `*-release-production` tag ships to internal testing by itself.
   Promote a tested release to closed testing or production from Play Console.

## Privacy policy

Host it on the product's own website, reachable without signing in. Cover: who runs the app
and contact email, what data is collected (account details, business data the user enters,
device and log data), why, where it is stored and shared (hosting, email provider), retention,
how to delete the account and data, children (not directed to under 13/18), changes, date.
Every statement must match what the app really does; check the code (permissions in
`AndroidManifest.xml`, analytics or crash SDKs in `pubspec.yaml`, API calls).

## Checklist for an agent

- [ ] applicationId confirmed by the owner, versionName sensible
- [ ] build.gradle reads key.properties; keys ignored by git
- [ ] workflow copied, App settings block edited, YAML valid
- [ ] privacy policy and account deletion pages live
- [ ] listing text, icon, feature graphic, screenshots ready
- [ ] owner: upload key made, secrets added, service account created and invited
- [ ] owner: developer account, create-app declarations, App content forms
- [ ] first AAB uploaded by hand to internal testing and rolled out
- [ ] test tag `vX.Y.Z-release-production` pushed and the upload checked in Play Console
