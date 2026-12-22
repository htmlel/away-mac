<img src="docs/icon.png" width="128" alt="Closer icon">

# Closer for Mac

Closes up your Mac when you leave, and keeps it close. A small app that
lets the Claude app on your phone reach Claude Code on your Mac while
you're out, then locks the Mac and turns the screen off.

## Features

- One button for Claude Code's Remote Control. **Activate** keeps
  `claude remote-control` running in the background, restarts it if it
  stops and brings it back after the Mac restarts. **Deactivate** removes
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
- A status light that says whether your phone can reach the Mac, warns you
  when the Mac is on battery, and shows the error if Remote Control didn't
  start.

## What you need

- macOS Sonoma (14) or later, on Apple silicon or Intel.
  - Tested on a MacBook Air (13-inch, M4, 2025) with macOS Tahoe 26.6.2.
    It hasn't been run on older versions of macOS or on an Intel Mac.
- [Claude Code](https://claude.com/claude-code) installed and signed in on
  the Mac, on a plan that includes Remote Control.
- The Claude app on your phone, or claude.ai/code in a browser, signed in
  to the same account.

## Setup

1. Get `Closer.zip` from the Releases page, unzip it and drag Closer into
   Applications.
2. The app isn't notarized by Apple, so macOS may say it can't be opened or
   is damaged. To allow it, run this once in Terminal:

       xattr -dr com.apple.quarantine /Applications/Closer.app

3. Open Closer. Choose the folder to start in and the permission setting.
4. Click **Activate**. After a few seconds the light turns green: "On. Your
   phone can reach this Mac."
5. Open the Claude app on your phone and start a Claude Code session on
   your Mac.
6. When you head out, click **Leave now**.

## Good to know

- Leave the Mac awake and plugged in. A sleeping Mac can't be reached, so
  use **Leave now** instead of putting it to sleep.
- Remote Control keeps running after you quit Closer. It is a login job at
  `~/Library/LaunchAgents/local.closer.remote.plist`; **Deactivate**
  removes it. Its output goes to `~/Library/Logs/closer-remote.log`.
- The dark screen only lasts while Closer is open, and the Mac is unlocked
  underneath it: anyone who clicks or presses a key gets your desktop. Use
  it only where you trust the room.
- If Closer is force-quit while the screen is dark, a monitor that
  BetterDisplay switched off stays off. Turn it back on with:

      /Applications/BetterDisplay.app/Contents/MacOS/BetterDisplay set -hardwareBacklight=on

- Locking uses the same call as the Lock Screen item in the Apple menu,
  which Apple doesn't document. If a future macOS drops it, Closer says so
  in its window.
- Closer looks for the `claude` command in `~/.local/bin` and wherever your
  login shell finds it.
- For scripts: `Closer --check` prints the status, `Closer --on` and
  `Closer --off` do the same as the Activate and Deactivate buttons. Run
  them as `/Applications/Closer.app/Contents/MacOS/Closer`.

Closer is an independent project. It isn't made or endorsed by Anthropic.

## Building from source

Needs Apple's Command Line Tools:

    xcode-select --install
    ./install.sh

`install.sh` compiles `Closer.swift` for Apple silicon and Intel and puts
the app in `/Applications/Closer.app`. `icon.swift` draws the icon.

## License

MIT
