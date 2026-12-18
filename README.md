<p align="center"><img src="docs/icon.png" width="104" alt="Marsul app icon"></p>
<h1 align="center">Marsul</h1>
<p align="center">Messenger in its own Mac window, with native notifications and unread badges.</p>
<p align="center"><strong>macOS 15+</strong> · Swift · AppKit · WebKit · <a href="LICENSE">MIT</a></p>

![Dark demo inbox with a conversation about a weekend photo walk](docs/screenshots/chat.png)

Marsul is an unofficial desktop client for Facebook Messenger. It loads the Messenger website in a WebKit view and uses macOS for window management, notifications, file dialogs and keyboard shortcuts. The Facebook navigation bar stays hidden while the inbox loads.

- See unread counts in the Dock and menu bar.
- Choose whether alerts include a sender name and message preview. Previews start off.
- Follow links to Facebook posts, profiles and Reels in your default browser without leaving the conversation.
- Close the window to keep listening for messages. Quit with **⌘Q** to stop.
- Enable **Marsul → Open at Login** to start with your Mac.

<details>
<summary>Light appearance with conversation details</summary>

![Light demo inbox with the conversation details panel open](docs/screenshots/details.png)

</details>

Both images show an offline demo rendered in Marsul’s WebKit view. All names, avatars, messages and timestamps are fictional. The live Messenger interface may look different.

## Build and run

You need a Mac running macOS 15 or later and a recent Xcode installation with the macOS 26 SDK. The app uses Apple frameworks and has no third-party package dependencies.

From the repository root, run

```sh
bash build.sh
open Marsul.app
```

The script builds for your Mac’s architecture, generates the icon, bundles the inbox script and verifies the local ad hoc signature. The build is not notarized. For regular use, quit the app, move `Marsul.app` to Applications and reopen it there before enabling login launch.

Sign in directly with Facebook and allow notifications when prompted. The default inbox is [Facebook Messages](https://www.facebook.com/messages/). **View → Use Messenger.com Instead** switches to [Messenger.com](https://www.messenger.com/) and may require signing in again.

## Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| Return to inbox | ⌘1 |
| Search chats | ⌘F |
| Start a conversation | ⌘N |
| Open in browser | ⌘B |
| Back or forward | ⌘[ or ⌘] |
| Reload | ⌘R |
| Zoom in, out or reset | ⌘=, ⌘− or ⌘0 |
| Close window | ⌘W |

## Notifications and privacy

Marsul reads the rendered chat list in an isolated WebKit script. It compares unread markers, previews and the page title in memory. The first snapshot is silent so existing unread chats don’t trigger a burst of alerts. The badge estimates unread conversations from the loaded rows and title.

Keep Marsul running to receive alerts. A message in an open conversation may never acquire an unread marker. Changes to Messenger’s layout, language, mute indicators or network connection can affect detection.

**Missing a banner?** Choose **Marsul → Test Notification** with the inbox open. The test simulates an incoming message locally. **Marsul → Inbox Status** shows chat detection, permission status and delivery information. If macOS accepted the alert but you saw no banner, check Focus, screen sharing settings and **System Settings → Notifications → Marsul**.

WebKit persists the Facebook session on your Mac. Marsul runs no separate backend and adds no analytics. Notification click-through uses a random token. Marsul keeps the conversation path in memory and opens the inbox if the token has expired. Notification Center may retain sender names and message text when previews are enabled. Facebook processes account and message data through its website.

## Development

| File | Purpose |
| --- | --- |
| [main.swift](main.swift) | App lifecycle, menus, navigation, WebKit bridge and native alerts |
| [Window.swift](Window.swift) | Window appearance and chat search |
| [Monitor.js](Monitor.js) | Inbox layout, conversation detection and unread tracking |
| [BadgeGate.swift](BadgeGate.swift) | Unread-count fallback and duplicate suppression |
| [Icon.swift](Icon.swift) | Generates the app icon during the build |
| [Info.plist](Info.plist) | Bundle metadata and camera and microphone usage descriptions |

### Pre-push checks

On an Apple silicon Mac with Node.js and Xcode, review the hook, build scripts and test inputs before installing. This command trusts the current files on disk.

```sh
bash scripts/install-hooks.sh
```

Each push checks the committed snapshot at each distinct outgoing branch or tag tip in a temporary directory. Uncommitted edits stay out of the build. Deleting a remote branch or tag skips the checks. A failed test, build, ARM64 check, signature verification or ZIP checksum blocks the push. GitHub Actions runs the same release checks before publishing.

The installed hook runs independently of the working tree. It rejects changes to executable inputs before running them. Review changed scripts, tests, Monitor.js, BadgeGate.swift and Icon.swift before reinstalling from a trusted checkout. The hook compiles the app locally and is not a sandbox for untrusted contributions.

Run the checks on your latest commit without pushing with `git hook run pre-push -- --check-head`. The hook needs Node.js on Git’s PATH. If you use nvm, push from a terminal with Node.js active. The WebKit fixture below remains a separate interactive test.

### Tests

Use a recent Node.js release for the JavaScript tests. No npm install is needed.

```sh
node test.cjs
xcrun swiftc BadgeGate.swift GateTests.swift -o MarsulGateTests
./MarsulGateTests
```

After building the app, run the WebKit integration test from the repository root. It creates a separate test app in the sibling `Test` directory. The test uses a simulated inbox and requires no Facebook account.

```sh
bash fixture.sh
open -W ../Test/InboxCheck.app
tail -n 1 "$TMPDIR/Marsul-Fixture-1A92.log"
```

The last line should be `PASS`. This checks initial header hiding, blocking simulated external clicks and detection of a new message. It does not verify live Facebook delivery or macOS banner visibility.

When reporting a bug, include your macOS version and reproduction steps. Remove names, profile photos, message text, account identifiers and conversation URLs from screenshots or logs.

## Credits and license

[Goofy](https://github.com/danielbuechele/goofy) by Daniel Büchele inspired the navigation and inbox detection work.

Marsul is independent of Meta. Facebook and Messenger are trademarks of their respective owners. The [MIT License](LICENSE) covers the Marsul source code and accompanying project materials. Meta’s website, services and branding remain subject to their own terms.
