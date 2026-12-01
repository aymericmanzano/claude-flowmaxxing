# Claude Flowmaxxing

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A small native macOS app that lives in your MacBook's notch and keeps you in the flow while you run Claude Code sessions with music on.

<p align="center"><img src="docs/claude.png" width="580" alt="Claude page: 5-hour, 7-day and Fable limits, today's cost, credits, top model and the red line warning that the week runs out before the reset"></p>

| Board page | Settings |
|---|---|
| <img src="docs/board.png" width="400" alt="Board page: 5-hour and weekly charts with an even pace and a projection, and what used the week"> | <img src="docs/settings.png" width="400" alt="Settings: notifications, projection basis, launch at login, credit and version"> |

| Closed notch | Session finished | Music page |
|---|---|---|
| <img src="docs/compact.png" width="260" alt="Closed notch with the pixel Claude, album art and the 5-hour ring"> | <img src="docs/toast.png" width="260" alt="Banner saying a session has finished"> | <img src="docs/musique.png" width="260" alt="Music page with artwork, progress and controls"> |

Screenshots use the built-in demo mode (`--demo`), with fictional data.

- A pixel character appears in the notch as soon as a Claude Code session is open, and types on its keyboard while a reply is being generated. Click it to switch between six characters. When no session is open, the notch closes back to its normal size.
- The right side of the notch shows your 5-hour usage as a ring. Click it to switch to the 7-day or the per-model weekly limit. When the limits can't be refreshed, for example after your sign-in expired, the ring dims with an orange dot and the reason shows on hover.
- When a session finishes, a banner slides out of the notch for 6 seconds. Click it to jump straight to that session in the Claude desktop app.
- Click the notch to open the panel: 5-hour, 7-day and per-model limits with their reset times, extra usage credits, today's estimated cost, and your most used model over 7 days.
- A Board page charts the 5-hour and 7-day windows: the real curve, an even pace to compare against, and a projection that shows when the week would run out at your current rate, with a daily budget to last until the reset. Hover a chart to read any point. Below, what used your week: tokens, calls, estimated cost, top model and the folders that consumed the most.
- When the projection says the week runs out before the reset, a red line on the Claude page tells you when, and the budget per day to hold.
- The gear opens the settings: macOS notifications when 50, 25 and 10% of the week is left, when the projection runs out before the reset, and when the 5-hour window passes 90%; the projection basis (whole week or last 24 hours); launch at login; credit and version.
- A third page controls your music: artwork, track, progress, play/pause, previous and next, for Spotify, Apple Music and VLC (title only for VLC). With any other player, such as Deezer, Tidal or a browser tab, the buttons send the keyboard media keys. Swipe with two fingers to move between pages.

The interface follows your system language: English, French, Spanish or German, with English as the fallback.

## Requirements

- A MacBook with a notch, on Apple Silicon
- macOS 14 Sonoma or later
- Claude Code, signed in with a Claude subscription in the terminal (the usage limits come from your account). Run `claude`, type `/login` and choose the Claude account with subscription. If Claude Code shows "API Usage Billing" at startup, it is signed in to a Console account instead, and the limits will stop updating once the subscription sign-in expires.
- Spotify, Apple Music or VLC, optional

## Install

Download `ClaudeFlowmaxxing.dmg` from the [latest release](https://github.com/aymericmanzano/claude-flowmaxxing/releases/latest), open it and drag the app to Applications.

## Build from source

```bash
git clone https://github.com/aymericmanzano/claude-flowmaxxing.git
cd claude-flowmaxxing
./build.sh
```

`build.sh` compiles a release build with Swift Package Manager, assembles `build/ClaudeFlowmaxxing.app`, signs it ad hoc and creates `build/ClaudeFlowmaxxing.dmg`. Open the DMG and drag the app to Applications.

When launched from Applications for the first time, the app adds itself to your login items so it starts with your Mac. You can remove it in System Settings, General, Login Items; it will not add itself back.

The app has no Apple Developer ID signature, so macOS blocks the first launch. On macOS 15 Sequoia or later, open the app once, then go to System Settings, Privacy & Security, and click Open Anyway next to the Claude Flowmaxxing message. On macOS 14 Sonoma, right-click the app, choose Open, then confirm. macOS asks once per music app for permission to control it.

Each new version is signed again, so macOS may ask once more for access to the Claude Code keychain item after an update.

## How it works

Everything runs locally. The app talks to two Anthropic endpoints and to nothing else.

| Feature | Source |
|---|---|
| Open and busy sessions | `~/.claude/sessions/<pid>.json`, written by Claude Code for each session, checked every 1.5 seconds |
| Jump to a finished session | `claude://code/continue?session=<id>` deep link, handled by the Claude desktop app |
| Usage limits and credits | `GET https://api.anthropic.com/api/oauth/usage`, every 60 seconds, with the OAuth token Claude Code stores in the login keychain |
| Usage history for the charts | Each change in the limits is saved to `~/Library/Application Support/ClaudeFlowmaxxing/historique.json`, 8 days at most; before the first saved value, the curve is shaped from local cost |
| Notifications | macOS notification center, or an AppleScript notification when macOS refuses it for an ad hoc signed app |
| Estimated cost | Local parsing of the transcripts in `~/.claude/projects`, priced at public API rates |
| Music | AppleScript for Spotify, Apple Music and VLC, only when the app is already running, every 4 seconds or every second while the Music page is open; keyboard media keys for other players, which needs the Accessibility permission |

### About the keychain token

Claude Code keeps its OAuth credentials in the login keychain under `Claude Code-credentials`. When the access token has expired, Claude Flowmaxxing refreshes it with the stored refresh token and writes the new credentials back to the same keychain item, the same way Claude Code does. Without this, the usage limits stop updating whenever no terminal session has refreshed the token recently.

The token never leaves your Mac except in requests to Anthropic, and it is never written to disk or to the log. One limitation: the credentials are large, and above about 3.5 KB the macOS `security` tool only accepts them as a command-line argument, as Claude Code does itself. During that write, which lasts a fraction of a second, they can be seen in the process list by other accounts on the same Mac. On a single-user Mac this is not a concern. The app makes at most one refresh attempt every 5 minutes. If Anthropic refuses the refresh, it stops trying until the keychain holds new credentials, which happens when you sign in again with `/login`. If you prefer to avoid this, do not run the app: there is no read-only mode yet.

### About the cost

The cost is an estimate at public API prices, computed from your local transcripts. With a subscription you do not pay these amounts; the figure helps you see how hard you are pushing your sessions.

## Logs and debug flags

The app writes a short diagnostic log to `~/Library/Logs/ClaudeFlowmaxxing.log`, without any token.

| Flag | Effect |
|---|---|
| `--ouvert` | Opens the panel at launch |
| `--musique` | Opens the panel on the music page |
| `--tableau` | Opens the panel on the Board page |
| `--reglages` | Opens the panel on the settings |
| `--essai-alerte` | Sends a test notification |
| `--essai-fin` | Shows the "finished" banner at launch |
| `--essai-trousseau` | Tests a keychain write on a scratch item, then deletes it |
| `--demo` | Shows fictional sessions, limits, cost and music, for screenshots; reads no real data |

## Disclaimer

Claude Flowmaxxing is a personal side project. It is not affiliated with, endorsed by or supported by Anthropic. Claude is a trademark of Anthropic. The usage endpoint used here is undocumented and may change without notice.

## Support

If Claude Flowmaxxing keeps you in the flow, you can tip me in sats ⚡ `aymeric@walletofsatoshi.com` (Lightning address).

## Credits

Made by [Aymeric Manzano](https://www.aymericmanzano.fr/), built with [Claude Code](https://www.anthropic.com/claude-code).

## License

MIT, see [LICENSE](LICENSE).
