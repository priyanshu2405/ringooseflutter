# Ringaroos iPhone build → TestFlight (from a Windows PC)

iOS apps can only be built on a Mac, so **Codemagic** builds this project on a cloud Mac, signs it and uploads it to **TestFlight**. Its personal plan includes **500 free Mac minutes a month**; one build takes about 15–25 minutes.

Already set up in this project:
- **Firebase:** `android/app/google-services.json` (project **ringoose-210df**, Android `com.ringaroos.app`). For iPhone, add `ios/Runner/GoogleService-Info.plist` for **`app.ringaroos`** (see A0).
- **`codemagic.yaml`:** builds the app, signs it and submits it to TestFlight.
- **iPhone app name** "Ringaroos". No export-compliance question on each build.
- **iPhone setup:** push setting, iOS 15 minimum, ringtones and permissions.

---

## A. Apple: one-time setup (browser)

**0. Firebase iOS app for the live bundle ID.** The live App Store app is **`app.ringaroos`**, so the iPhone build uses that ID.
- Firebase → project **ringoose** → **Add app → iOS** → bundle ID **`app.ringaroos`** → Register → download **GoogleService-Info.plist**.
- Put it in **`ios/Runner/`**. The build stops with a message if it's missing or made for another bundle ID.
- The older iOS app in Firebase (com.ringaroos.app) can be deleted, or just ignored.

**1. App ID with push.** Go to developer.apple.com → Certificates, IDs & Profiles → **Identifiers**.
- Open **`app.ringaroos`** (it exists, since the app is live) and make sure **Push Notifications** is ticked, then Save.

**2. APNs key in Firebase** (needed for iPhone push).
- Apple: **Keys → +** → tick **Apple Push Notifications service (APNs)** → Register → download the `.p8`. Note the **Key ID** and your **Team ID**.
- Firebase → Project settings → **Cloud Messaging** → Apple app configuration → the **app.ringaroos** app → **APNs Authentication Key**. Upload the same `.p8` in **both** rows (Development and Production).

**3. App in App Store Connect.** The live **Ringaroos** app (version 2.3.0) already exists. Use it, and **don't** create a new one. Its bundle ID is **`app.ringaroos`** (App Information → Bundle ID), which this project uses for iPhone. Builds from this project are version **2.4.0**, which must be higher than the live version.

**4. API key for Codemagic.** App Store Connect → **Users and Access → Integrations → App Store Connect API → +**.
- Name it `Codemagic`, access **App Manager** → Generate.
- **Download the `.p8`** (you can only do this once). Note the **Issuer ID** and **Key ID**.

## B. Put the project on GitHub (once)

1. Create a **private** repository on github.com (e.g. `ringaroos-app`).
2. Upload this project folder, the one with `pubspec.yaml`, to it. Use GitHub Desktop, or from this folder:
   ```
   git init
   git add .
   git commit -m "Ringaroos app"
   git branch -M main
   git remote add origin https://github.com/<you>/ringaroos-app.git
   git push -u origin main
   ```
   The Firebase files are meant to be in the repository; they aren't secrets. `.claude/settings.local.json` is excluded on purpose.

## C. Codemagic: one-time setup

1. Sign up at **codemagic.io** with GitHub, as a **personal** account (team accounts don't get the free minutes).
2. **Add application** → GitHub → choose `ringaroos-app` → project type **Flutter App**. Codemagic finds `codemagic.yaml` by itself.
3. Your name (top left) → **Settings → Integrations → Developer Portal → Connect**:
   - **App Store Connect API key name:** `Ringaroos ASC`. Use exactly this; `codemagic.yaml` uses this name.
   - Enter the **Issuer ID** and **Key ID**, and upload the **`.p8`** from A4 → **Save**.

## D. Build and upload (every time)

1. Codemagic → your app → **Start new build** → branch `main` → workflow **iOS to TestFlight** → **Start new build**.
2. Wait about 15–25 minutes. **Green** means it's signed and uploaded to App Store Connect.
3. Apple then **processes** it for another 5–30 minutes; you get an email when it's ready.

If the build fails, open the red step in Codemagic and send the last lines of its log.

## E. Install on the iPhone

1. App Store Connect → your app → **TestFlight → Internal Testing → +** → create a group → add yourself and your teammates (their Apple ID emails).
2. On the iPhone, install the **TestFlight** app from the App Store and open the invitation email, or just open TestFlight.
3. **Ringaroos** appears there → **Install**.

For a new version, push the code to GitHub and repeat D. The build number goes up automatically.

## F. What to test on the iPhone

**Push (FCM):**
- Sign in and **allow notifications**.
- In phpMyAdmin, `SELECT * FROM device_tokens ORDER BY id DESC LIMIT 3;` should show a row with `platform = ios`.
- Admin → **Push notifications** → one user, your email → Send. The server sends it within a minute (or straight away with `php artisan push:send-broadcasts`). Try it with the app in the background and with the app open.

**WhatsApp:**
- Your account must be in `WHATSAPP_TEST_EMAILS` and on a paid plan.
- Add a contact whose number is on Meta's recipient list, tick WhatsApp, confirm it, and have that phone send "hi" to +1 555 643 0327.
- Then send an alert.

**iPhone checks:**
- **Call timer** (seconds on iPhone): rings on time with the phone locked; "Cancel Scheduled Call" works.
- **Decline / swipe** on the call notification, with the app closed.
- **Ringtone:** the chosen ringtone plays, not the default one.
- **Alarm and event:** on a locked phone, the event asks for Face ID before the camera opens.
- **Square payment:** works with the 3-D Secure test card.
- **Live location:** keeps going with the phone locked.
- **Import from phone** on Add Contact.

## Don't submit these test builds for App Store review
These builds use the **test Firebase project** (ringoose) and are meant for TestFlight only. Before an App Store release, switch to the client's Firebase (below) and build again.

## Switching to the client's Firebase later
Replace the two Firebase files with the client's, change `FCM_PROJECT_ID` and the service-account key on the server, and build again. No code changes are needed.
