<img src="docs/icon.png" width="128" alt="Away icon">

# Away for Mac

A small app for when you're away from your Mac. It lets the Claude app on
your phone reach Claude Code on the Mac while you're out, then locks the
Mac and turns the screen off.

<img src="docs/screenshot.png" width="460" alt="The Away window">

## Features

- One switch for Claude Code's Remote Control. Turning it on keeps
  `claude remote-control` running in the background, restarts it if it
  stops and brings it back after the Mac restarts. Turning it off removes
  it again.
- Choose the folder that sessions from your phone start in, and how Claude
  asks for permission: ask on your phone, allow file edits, or let Claude
  decide.
- **Leave now** makes sure Remote Control is on, then locks the Mac and
  turns the screen off.
- A dark screen with the Mac unlocked. Turn locking off and the screen goes
  black while the Mac keeps drawing it underneath, so a Claude session that
  can control the computer still sees the screen. Click, press a key or
  shake the mouse to bring it back.
- If [BetterDisplay](https://github.com/waydabber/BetterDisplay) is running,
  the dark screen also switches the monitor's backlight off.
- A small picture of the Mac at the top shows how it will be left: screen
  dark or lit, locked or not. Its green light means your phone can still
  reach the Mac. The same spot warns you when the Mac is on battery and
  shows the error if Remote Control didn't start.

## What you need

- macOS Sonoma (14) or later, on Apple silicon or Intel.
  - Tested on a MacBook Air (13-inch, M4, 2025) with macOS Tahoe 26.6.2.
    It hasn't been run on older versions of macOS or on an Intel Mac.
- [Claude Code](https://claude.com/claude-code) installed and signed in on
  the Mac, on a plan that includes Remote Control.
- The Claude app on your phone, or claude.ai/code in a browser, signed in
  to the same account.

## Setup

1. Get `Away.zip` from the Releases page, unzip it and drag Away into
   Applications.
2. The app isn't notarized by Apple, so macOS may say it can't be opened or
   is damaged. To allow it, run this once in Terminal:

       xattr -dr com.apple.quarantine /Applications/Away.app

3. Open Away. Choose the folder to start in and the permission setting.
4. Turn on the switch at the top. After a few seconds the top turns blue:
   "Your phone can reach this Mac"
5. Open the Claude app on your phone and start a Claude Code session on
   your Mac.
6. When you head out, click **Leave now**.

## Good to know

- Leave the Mac awake and plugged in. A sleeping Mac can't be reached, so
  use **Leave now** instead of putting it to sleep.
- Remote Control keeps running after you quit Away. It is a login job at
  `~/Library/LaunchAgents/local.away.remote.plist`; the switch removes
  it when you turn it off. Its output goes to `~/Library/Logs/away-remote.log`.
- The dark screen only lasts while Away is open, and the Mac is unlocked
  underneath it: anyone who clicks or presses a key gets your desktop. Use
  it only where you trust the room.
- If Away is force-quit while the screen is dark, a monitor that
  BetterDisplay switched off stays off. Turn it back on with:

      /Applications/BetterDisplay.app/Contents/MacOS/BetterDisplay set -hardwareBacklight=on

- Locking uses the same call as the Lock Screen item in the Apple menu,
  which Apple doesn't document. If a future macOS drops it, Away says so
  in its window.
- Away looks for the `claude` command in `~/.local/bin` and wherever your
  login shell finds it.
- For scripts: `Away --check` prints the status, `Away --on` and
  `Away --off` do the same as the switch. Run
  them as `/Applications/Away.app/Contents/MacOS/Away`.

Away is an independent project. It isn't made or endorsed by Anthropic.

## Building from source

Needs Apple's Command Line Tools:

    xcode-select --install
    ./install.sh

`install.sh` compiles `Away.swift` for Apple silicon and Intel and puts
the app in `/Applications/Away.app`. `icon.swift` draws the icon.

## License

MIT
