# Mobal Data Usage

An unofficial iPhone app and widgets for viewing the high-speed data left on a Mobal Japan plan. The app reads the balance reported in MyAccount and shows when Mobal last measured it. A demo is available without signing in. English and German are included.

- View remaining, used and total data, the renewal date and a suggested daily budget.
- Add a small or medium Home Screen widget, or a circular or rectangular Lock Screen widget.
- Pull down to refresh in the app, or use the refresh button on a Home Screen widget.

## Widget designs

![Gauge and Fuji at 100%, 50%, 13% and 0% of a sample 20 GB plan](Docs/Widgets.svg)

Open **Data Usage** in the iOS widget gallery and swipe to the style and size you want. Each style is a separate widget, so you can place more than one at the same time.

| Style | Sizes | Display |
| --- | --- | --- |
| Data balance | Small, medium, Lock Screen | The original ring. Existing widgets keep their layout. |
| Gauge | Small, medium | A 270° dial with the remaining volume in the center. The arc turns amber at 25% remaining. |
| Fuji | Small, medium | The sun descends as the remaining allowance falls. An empty balance shows a night sky. The time next to the refresh arrow is the reading time. |

In the app, choose **Widget previews** from the account menu or use the widget icon in the sample dashboard. The slider changes both previews locally using fictional data. It has no effect on your SIM or placed widgets.

[WidgetArt.xcassets](Shared/WidgetArt.xcassets) contains the SVG artwork shared by the app and extension. SwiftUI positions the sun, reflection and landscape layers using the remaining fraction. The small widget crops the same panorama as the medium widget.

## Run in Xcode

Open `MobalDataUsage.xcodeproj` in Xcode 16 or newer with a Swift 6 toolchain, resolve the packages and run the **MobalDataUsage** scheme on iOS 17 or later. For a quick look, select **Preview with sample data** in the app. Preview mode uses invented values and leaves your saved connection alone.

For a device build, use a development team that supports App Groups. Create the optional, Git-ignored file `Config/Local.xcconfig` and replace both example values below.

```xcconfig
DEVELOPMENT_TEAM = YOUR_TEAM_ID
USAGE_APP_ID = com.example.uniqueidentifier
```

The app uses that bundle ID. The widget adds `.widget`. Under Signing & Capabilities, both targets must use the same team and the App Group `group.<your app bundle ID>`. Register the group in your developer account if needed. Both targets use `Config/Usage.entitlements`. The same group grants access to the shared Keychain item.

## Connect a SIM

1. Tap **Connect to Mobal**. Sign in on Mobal’s page.
2. If Mobal requests email verification, leave the sign-in sheet open. In the latest **Mobal MyAccount: Verify Your Login** email, press and hold the verification link and choose **Copy Link**. Return to the app and tap **Paste** below the web page. The link opens in the same private browser session that started the login.
3. Under **Services**, open **Check Data Usage** for the desired SIM.
4. Wait until the portal shows **Remaining this period**, then tap **Use this SIM**.
5. Add **Data Usage** from the system widget gallery.

[Mobal requires the same browser for all verification steps](https://helpdesk.mobal.com/support/solutions/articles/205000040964-login-issues). If you already opened the link elsewhere, cancel the sign-in sheet, start a new sign-in and copy the newest link. Only direct links starting with `https://myaccount.mobal.com/customers/verify-browser/` are accepted. Never share verification links or post them in issues.

The app supports one connection at a time. Use the account menu to switch SIMs or disconnect locally. Disconnecting removes the saved session and usage from the device and requests a widget reload. Your mobile plan stays active.

## Freshness and compatibility

The widget requests a new timeline roughly every 30 minutes. iOS decides when to run it. Mobal may delay updates, and the time shown is the portal’s reading time. The daily budget divides that balance by the number of Japan calendar days left, including today.

The English MyAccount usage card is the source of truth. During sign-in the portal runs its normal lookup. Later refreshes use authenticated, read-only requests to the selected contract page. A pending result is checked again after a short wait. If the page stays pending, the session expires or the markup changes, the previous reading remains visible. Reconnect through the app if a fresh reading requires the interactive site.

This relies on the portal layout and session lifetime. There is no official integration or guaranteed real-time feed. Plans without a compatible usage card are unsupported.

## Privacy

The app uses a nonpersistent WebKit sign-in window. It stores the selected contract identifier, applicable session cookies and latest reading together in a device-only Keychain item shared with its own widget. Passwords are entered on Mobal’s site. There is no developer-operated backend, analytics SDK or export of account pages. Mobal’s own website may load third-party services during sign-in.

Keep network captures, cookies, account pages and personal signing settings out of issues and commits. Use fabricated examples when reporting parsing issues.

## Verification

```sh
swift test --package-path UsageKit
xcodebuild -project MobalDataUsage.xcodeproj -scheme MobalDataUsage \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The tests use synthetic HTML and never contact Mobal. Check a signed build with your own SIM to verify session renewal and widget updates on your device.
