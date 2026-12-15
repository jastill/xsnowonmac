# Releasing XSnowOnMac

Releases are built by GitHub Actions (`.github/workflows/release.yml`).
When you push a version tag, it:

1. builds XSnowOnMac.app as one binary for Apple silicon and Intel,
2. signs it with your **Developer ID Application** certificate,
3. sends it to Apple for notarization and staples the ticket to it,
4. packs it into `XSnowOnMac-<version>.dmg` (drag to Applications), then signs,
   notarizes and staples the .dmg as well,
5. attaches the .dmg to a GitHub Release.

People who download it can open it straight away, with no "unidentified
developer" warning.

You set things up once (about 15 minutes), then every release is one command.

> Keep everything below to yourself. The certificate, its password and the
> app-specific password go **only** into GitHub's encrypted secrets, never
> into the repo, an issue or a chat.

---

## One-time setup

All of this is done on your Mac.

### 1. Create a Developer ID Application certificate

Only the **Account Holder** of the Apple Developer account can create this
kind of certificate. The easiest way is through Xcode:

1. Open **Xcode > Settings… > Accounts**. Add your Apple ID with **+** if it
   isn't there.
2. Select your team and click **Manage Certificates…**
3. Click **+** at the bottom left and choose **Developer ID Application**.
4. Close the window. The certificate and its private key are now in your
   login keychain.

Without Xcode, you can do it on the web instead:

1. Open **Keychain Access**, then from the menu bar choose **Keychain Access >
   Certificate Assistant > Request a Certificate From a Certificate
   Authority…** Enter your email and name, choose **Saved to disk**, and save
   the `.certSigningRequest` file.
2. Go to <https://developer.apple.com/account/resources/certificates/list>,
   click **+**, choose **Developer ID Application**, pick the **G2 Sub-CA**
   option, and upload the request file.
3. Download the `.cer` file and double-click it to add it to your keychain.

### 2. Export the certificate as a .p12 file

1. Open **Keychain Access** and select the **login** keychain, then the
   **My Certificates** tab.
2. Find **Developer ID Application: Your Name (TEAMID)**. Click the
   triangle next to it to check that a private key is underneath. (If there
   is no key, the certificate was made on another Mac: export it from there.)
3. Right-click the certificate and choose **Export…** Save it as
   `developer-id.p12` in format **Personal Information Exchange (.p12)**.
4. Choose a strong password when asked. You'll need it in step 5.

### 3. Find your Team ID

Go to <https://developer.apple.com/account> and scroll to **Membership
details**. The **Team ID** is a 10-character code like `AB12CD34EF`. It's
also in brackets at the end of the certificate's name.

### 4. Create an app-specific password for notarization

Apple needs to know who is sending the app for notarization. An
app-specific password is the simplest way:

1. Sign in at <https://account.apple.com> with the Apple ID of your developer
   account.
2. Go to **Sign-In and Security > App-Specific Passwords**, click **+**, and
   name it something like `xsnowonmac GitHub notarization`.
3. Copy the password it shows (format `abcd-efgh-ijkl-mnop`). Apple only
   shows it once, so keep this page open until step 5 is done.

<details>
<summary>Alternative: an App Store Connect API key instead</summary>

An API key isn't tied to your Apple ID password, and can be revoked on its
own. If you prefer it:

1. Go to <https://appstoreconnect.apple.com/access/integrations/api>
   (**Users and Access > Integrations > App Store Connect API**). If asked,
   request access first.
2. Under **Team Keys**, click **+**, name it `xsnowonmac notarization`, give it
   the **Developer** role, and click **Generate**.
3. Note the **Key ID** of the new key and the **Issuer ID** shown above the
   list.
4. Click **Download** to get `AuthKey_XXXXXXXXXX.p8`. You can only download
   it once.

Then set the three `APPSTORE_API_*` secrets below instead of `APPLE_ID` and
`APPLE_APP_SPECIFIC_PASSWORD`. If both are set, the API key is used.
</details>

### 5. Add the secrets to GitHub

Go to <https://github.com/jastill/xsnowonmac/settings/secrets/actions> and
click **New repository secret** for each of these:

| Secret name | Value |
|---|---|
| `MACOS_CERTIFICATE_P12` | The .p12 file, base64-encoded (see below) |
| `MACOS_CERTIFICATE_PASSWORD` | The password you chose in step 2 |
| `APPLE_TEAM_ID` | Your Team ID from step 3 |
| `APPLE_ID` | The email of your developer Apple ID |
| `APPLE_APP_SPECIFIC_PASSWORD` | The password from step 4 |

Or, for the API key alternative, instead of the last two:

| Secret name | Value |
|---|---|
| `APPSTORE_API_KEY_P8` | The whole contents of the `.p8` file |
| `APPSTORE_API_KEY_ID` | The Key ID |
| `APPSTORE_API_ISSUER_ID` | The Issuer ID |

To get the base64 text of the .p12 onto your clipboard, run this in
Terminal, then paste it into the secret's value box:

```bash
base64 -i ~/Desktop/developer-id.p12 | pbcopy
```

(Change the path to where you saved the file.) If you use the GitHub CLI,
you can set secrets without the clipboard instead, for example:

```bash
base64 -i ~/Desktop/developer-id.p12 | gh secret set MACOS_CERTIFICATE_P12 -R jastill/xsnowonmac
gh secret set MACOS_CERTIFICATE_PASSWORD -R jastill/xsnowonmac   # prompts for the value
```

Once the secrets are saved, delete `developer-id.p12` from your Desktop (the
certificate stays in your keychain), and empty the clipboard by copying
something else.

---

## Making a release

From an up-to-date `main`:

```bash
git tag v1.0.0
git push origin v1.0.0
```

Watch it under the repo's **Actions** tab. Notarization usually takes a few
minutes. When it's done, the .dmg is on the
[Releases page](https://github.com/jastill/xsnowonmac/releases).

The tag sets the version shown in Finder: `v1.2.3` becomes version `1.2.3`.

### Test runs without releasing

On the **Actions** tab, choose **Release > Run workflow**. It goes through
every step, including signing and notarization, but only keeps the .dmg as
a downloadable build artifact on the run's page instead of publishing it.
Pull requests that change the release workflow or `build-app.sh` do the same.

If the secrets aren't set yet, the workflow still runs and produces an
unsigned .dmg, with a warning on the run.

## When something goes wrong

- **"No 'Developer ID Application' certificate found"**: the .p12 holds a
  different kind of certificate (for example *Apple Development*), or no
  private key. Export it again as in step 2.
- **"MAC verification failed" or a password error on import**:
  `MACOS_CERTIFICATE_PASSWORD` doesn't match the .p12.
- **Notarization rejected**: the run prints Apple's log, which names the
  problem.
- **HTTP 401 from notarytool**: the Apple ID, Team ID or app-specific password
  is wrong, or you need to accept a new agreement at
  <https://developer.apple.com/account>.
- The certificate is valid for 5 years. When it expires, repeat steps 1, 2
  and 5.
