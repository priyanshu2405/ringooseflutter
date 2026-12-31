# TestFlight on your own Apple Developer account

Use this to test the iPhone app on your own Apple account while the client's account isn't available. The live app's bundle ID `app.ringaroos` belongs to the client's account, so this build uses **`com.ringaroos.app`**. The Codemagic workflow **"iOS to TestFlight (own Apple account)"** swaps in the new bundle ID during the build, so nothing else in the project changes.

You need about 30 minutes, an active Apple Developer Program membership, and the **Admin** role in App Store Connect.

## 1. Register the bundle ID
developer.apple.com → **Account → Certificates, IDs & Profiles → Identifiers → +**
- Choose **App IDs → App** and click Continue.
- **Description:** `Ringaroos Test`
- **Bundle ID:** Explicit, `com.ringaroos.app`
- Under **Capabilities**, tick **Push Notifications**.
- Click Continue, then Register.

If Apple says the ID **is not available** (another account already has it), use another one, such as `com.yourname.ringaroos`. Then change it in `codemagic.yaml` in **both** places marked `OWN_BUNDLE_ID` / `bundle_identifier`.

## 2. Make the push key (for notifications on iPhone)
Same site → **Keys → +**
- **Name:** `Ringaroos Push`. Tick **Apple Push Notifications service (APNs)**, then Continue and Register.
- **Download** the `.p8` file. Apple lets you download it only once. Note the **Key ID**.
- Note your **Team ID**. It's shown at the top right of the page, or under **Membership details**.

## 3. Create the app in App Store Connect
appstoreconnect.apple.com → **Apps → + → New App**
- **Platform:** iOS
- **Name:** `Ringaroos Test`. App names are unique across the App Store, and "Ringaroos" is taken by the live app.
- **Primary language:** English
- **Bundle ID:** `com.ringaroos.app`, picked from the list
- **SKU:** `ringaroos-test`
- **User Access:** Full Access

## 4. API key for Codemagic
App Store Connect → **Users and Access → Integrations → App Store Connect API → Team Keys → +**
- **Name:** `Codemagic`. **Access:** **Admin**.
- **Download** the `.p8` file (once only). Note the **Key ID** and the **Issuer ID** shown above the list.

This is a different key from the push key in step 2.

## 5. Firebase (push notifications)
console.firebase.google.com → project **ringoose-210df** → ⚙ **Project settings**
1. Under **Your apps**, click **Add app → iOS**:
   - **Bundle ID:** `com.ringaroos.app`. Nickname: `Ringaroos Test`.
   - **Download `GoogleService-Info.plist`** and skip the remaining Firebase steps.
2. **Rename** the file to **`GoogleService-Info-own.plist`**. Put it in the project folder **`ios/Runner/`**, next to the existing `GoogleService-Info.plist`, which you must not replace. Commit and push to GitHub.
3. Open the **Cloud Messaging** tab → **Apple app configuration** and choose the `com.ringaroos.app` app. Under **APNs Authentication Key**, click **Upload** and add the `.p8` from **step 2**, with its Key ID and your Team ID.

## 6. Codemagic
1. Your name (top left) → **Settings → Integrations → Developer Portal → Connect** (or **Manage keys → Add key**):
   - **App Store Connect API key name:** the name used in `codemagic.yaml` (`app_store_connect:`, currently **`Codemagic CI`**, Key ID X5DUM2XVD9)
   - **Issuer ID**, **Key ID**, and the `.p8` from **step 4**
2. **Applications** → your app → **Switch to YAML configuration**, if it still uses the "Default Workflow".
3. **Start new build** → branch `master` → workflow **"iOS to TestFlight (own Apple account)"** → Start.

Codemagic creates the signing certificate and profile itself. The build takes about 10 minutes. When it finishes, the app is uploaded to TestFlight.

## 7. Testers
App Store Connect → **Ringaroos Test → TestFlight**. Apple needs 10–30 minutes to process the build.

Each tester installs the **TestFlight** app from the App Store and accepts the email invitation.

To make Gordon (or anyone) a tester, choose one:
- **Internal testers** (no review, available as soon as the build is processed):
  1. Add the person under **Users and Access → +**, with any role such as "Marketing".
  2. Once they accept, go to **TestFlight → Internal Testing → +** and create a group with them in it.
- **External testers** (anyone, by email): **TestFlight → External Testing → +**. Add their emails and fill in the test information. Apple reviews the first build, usually in about a day.

## Notes
- **Both setups:** "iOS to TestFlight" (the client's account, `app.ringaroos`) still works unchanged once the client's account is active.
- **Push:** the server sends to whichever app registered. Once the tester's iPhone signs in, its push token is saved as usual.
- **Never commit** the `.p8` files to GitHub. Keep them somewhere safe.

## Optional: time-sensitive event reminders (iPhone)

The fake event reminder is sent as "time-sensitive", so it can show through Focus / Do Not Disturb, the way a real calendar reminder does. Apple only allows that with the **Time Sensitive Notifications** capability. Until it's on, the reminder still shows, but as a normal notification. The build stays exactly as it is until you do these steps:

1. **developer.apple.com → Certificates, Identifiers & Profiles → Identifiers → com.ringaroos.app** → tick **Time Sensitive Notifications** → Save. (No review by Apple.)
2. **Profiles:** the App Store profile for com.ringaroos.app now shows *Invalid*. Open it → **Edit → Save** (or Generate) to make it again, then in **Codemagic → Teams → Code signing identities → iOS provisioning profiles**, fetch or upload the new one under the same reference name.
3. In **codemagic.yaml**, set `TIME_SENSITIVE_NOTIFICATIONS: "true"` in the `ios-testflight-own` vars (for Gordon's workflow, add the same variable to its environment), push, and build.

If the build stops with "Provisioning profile … doesn't include the com.apple.developer.usernotifications.time-sensitive entitlement", step 2 wasn't picked up: fetch the profile again, or set the variable back to "false".
