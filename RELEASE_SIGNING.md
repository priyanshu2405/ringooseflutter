# Android release signing

## Why this matters ("New Phone" on login)

The app identifies the phone with Android's `ANDROID_ID`. Android gives each
**signing key** a different ID on the same phone. The server treats a new ID
as a new phone and asks for a device change ("New Phone").

So these all look like **different phones** to the server, even on one handset:

- a release APK built on your PC (signed with your PC's debug key)
- one built on another PC (a different debug key)
- the Play Store version (signed by Google's app signing key)

Fix: **sign every build with one key, and give testers builds from one place.**

## 1. Create the upload key (once)

Run this on your PC. It needs Java's `keytool`, which comes with Android Studio.
On Windows, run it in the `android` folder of the project:

```
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Choose a strong password and answer the questions (name and organisation can be "Ringaroos").

## 2. Tell the build about it

Create `android/key.properties` (next to `upload-keystore.jks`):

```
storePassword=YOUR_PASSWORD
keyPassword=YOUR_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

`key.properties`, `*.jks` and `*.keystore` are in `android/.gitignore`. **Never commit
or email them.** Keep a backup of both files and the password in a password
manager. If they're lost, Google has to reset the upload key, which takes days.

Build as usual: `flutter build appbundle --release` (for Play) or `flutter build apk --release`.
Without `key.properties`, the build warns and uses the debug key, as before.

## 3. If the app is already on Google Play

Check **Play Console → Ringaroos → Test and release → App integrity → App signing**:

- **"Releases signed by Google Play"** (Play App Signing): Google re-signs every
  release. Phones see Google's key, so builds from Play (internal testing,
  closed testing, production) all get the **same device ID**.
  - If you have the **old developer's upload key**, use it in `key.properties` instead of making a new one.
  - If not, make a new one (step 1) and ask for an **upload key reset** on the same page.
- **Not enrolled:** the app is signed with the old developer's key. Only that
  key can update the app, so you need it from them, or the client must contact Google.

## 4. Testers

Give testers builds through **Play Console → Testing → Internal testing**, not
APK files. Internal testing builds are signed like the Play Store version, so a
tester's phone is "the same phone" across test builds and the live app.

A phone that switches between a sideloaded APK and the Play version will still see
"New Phone" once. The admin approves it in **Admin → Device Change Requests**.
