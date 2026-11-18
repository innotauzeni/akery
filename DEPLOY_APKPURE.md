# Publishing Akery Shop on APKPure

## 1. Create your signing key (ONCE – keep it forever)

Every future update must be signed with the same key, or users can't update.
**Back up the `.jks` file and passwords somewhere safe (not only on this PC).**

```powershell
keytool -genkey -v -keystore C:\keys\akery-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias akery
```

Create `android/key.properties` (already git-ignored):

```
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=akery
storeFile=C:/keys/akery-upload.jks
```

`android/app/build.gradle.kts` already reads this file. Without it, release
builds fall back to the debug key — fine for testing, **not** for publishing.

## 2. Set the version (every upload needs a higher build number)

In `pubspec.yaml`: `version: 1.0.0+1` → name `1.0.0`, code `1`.
Bump the `+N` for every new upload (`1.0.1+2`, ...).

## 3. Build

```powershell
flutter build apk --release --split-per-abi   # smaller per-CPU APKs
# or one fat APK that works everywhere (simplest for APKPure):
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

APKPure accepts APK (and XAPK/AAB). For a first upload use the single
`app-release.apk`.

## 4. Upload

1. Register at https://developer.apkpure.com (developer console).
2. Create app → package name **com.akery.shop_tracker** (cannot change later).
3. Upload `app-release.apk`.
4. Fill the listing: name "Akery Shop", category Business/Productivity,
   short + long description, privacy policy URL, contact email.
5. Assets: icon 512×512 (use `assets/icon.png` resized), at least 2–4 phone
   screenshots (take them from the running app), optional feature graphic.
6. Submit for review (usually a few days).

## 5. Before you submit — checklist

- [ ] Signed with your own release key (not debug)
- [ ] Privacy policy URL ready (the app stores business/customer data
      locally and sends it to *your* accounting API only)
- [ ] Permissions explained: INTERNET (sync), notifications (reminders)
- [ ] Tested on a real phone, offline and online
- [ ] Screenshots + 512×512 icon prepared

## Note on Google Play

If you later publish on Google Play, build an App Bundle instead:
`flutter build appbundle --release`.

## Store listing

All the text and images for the APKPure page are ready in `store-listing/apkpure/` - open `LISTING.md` and copy each field.

## Build the small, signed release (the exact command)

```
flutter build apk --release --target-platform android-arm,android-arm64 --obfuscate --split-debug-info=build/symbols
```

Upload `build/app/outputs/flutter-apk/app-release.apk` (about 18 MB, works on all ARM phones, Android 7.0+).
Add `--split-per-abi` for two smaller per-phone-type files (about 10 MB each). Keep `build/symbols`.

What keeps it small: Intel/emulator libraries removed, native libraries compressed inside the APK,
a 67 KB JPEG logo instead of a 1.4 MB PNG, a lighter splash image, an unused icon font removed, and Dart code obfuscation.

The release key is `C:\Users\Admin\akery-keys\akery-upload.jks` with its passwords in `android/key.properties`.
Back both up somewhere safe; without them updates cannot be published.
