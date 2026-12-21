<p align="center"><img src="docs/icon.png" width="104" alt="DualRex icon"></p>

# DualRex

### Control your coding agents from the couch.

Dictate prompts, review changes, switch sessions and approve actions with a game controller.

**Claude Desktop · Codex · Claude Code · Rex · macOS**

<p align="center"><img src="docs/demo/overview.gif" alt="Dictating a prompt into Codex, opening the DualRex cheatsheet and splitting panes in Rex with a gamepad" width="720"></p>

RSI got me looking for ways to spend less time at the keyboard. I already had a PlayStation controller on the couch, so I wrote a Lua script for my terminal. That grew into DualRex. [Here’s my setup](#my-original-setup).

## Try it on your Mac

Use Codex or Claude Desktop directly, or control terminal sessions in Rex. [Download DualRex 0.3.1](https://github.com/tjsousa/dualrex/releases/tag/v0.3.1) or install it with Homebrew.

```sh
brew install --cask tjsousa/tap/dualrex
```

1. Connect your controller over Bluetooth or USB. Open DualRex and check the menu bar for its name.
2. Allow DualRex in **System Settings → Privacy & Security → Accessibility** for shortcuts and scrolling. If macOS blocks the unnotarized beta, click **Done**, then **Open Anyway** under Privacy & Security.
3. Choose a layout in the free app and bring the matching app to the front. Pro follows the active app automatically. Use **Pause** before playing a game.

| Layout | Try this first |
| --- | --- |
| [Codex](Sources/DualRexCore/Layouts/dualrex-codex.json) | Open two chats in the Codex Mac app. Use the shoulders to switch chats or press the top face button to find one that needs attention. |
| [Claude](Sources/DualRexCore/Layouts/dualrex-claude.json) | Open Claude Desktop. Hold the left trigger and press the top face button to search. |
| [Rex](Sources/DualRexCore/Layouts/rex-claude.json) | Run Claude Code or Codex in [Rex](https://www.superlogical.com/rex). Enable Rex Remote Control and use the shoulders to switch terminal tabs. [Rex setup](#rex-setup) |

In Free, **Dictation → Shortcut** uses your layout’s keys. Record your own under **Settings → Dictation Shortcuts…**. Pro also includes two ready-to-use presets. Keep your dictation app running.

| Preset | Hold right trigger | Press right stick |
| --- | --- | --- |
| [Wispr Flow](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free) | Fn | Fn + Space |
| [Superwhisper](https://superwhisper.com/docs/get-started/quickstart) | Right Command | Option + Space |

Remote Rex dictation requires Wispr Flow. If you use Shortcut remotely, match the keys to Wispr Flow.

Controller feedback is included in Free. Under **Settings → Controller → Controller Feedback**,
enable Needs Attention or Response Ready for agents running in local Rex sessions.
Pro can monitor the selected remote Rex server too. Use Test Controller Feedback to try your controller.

## Layouts

Pick a layout in the menu (⌘1–⌘9) or paste a shared link under **Layouts → Import…**. [Pro](#free-vs-pro) follows the app you’re using.

Want to change a button? [Build your own layout](docs/building-a-layout.md) with a text editor or record shortcuts in Pro under **Layout → Edit…**.

## Controller cheatsheets

Hold the left trigger, then press the right trigger to show or hide your controls. Use the D-pad to flip pages. Prefer a printout? Grab a PDF below.

| Controller | Rex | Codex | Claude |
| --- | --- | --- | --- |
| DualSense | [Rex](docs/controllers/rex-dualsense.pdf) | [Codex](docs/controllers/codex-dualsense.pdf) | [Claude](docs/controllers/claude-dualsense.pdf) |
| DualShock 4 | [Rex](docs/controllers/rex-dualshock-4.pdf) | [Codex](docs/controllers/codex-dualshock-4.pdf) | [Claude](docs/controllers/claude-dualshock-4.pdf) |
| Xbox | [Rex](docs/controllers/rex-xbox.pdf) | [Codex](docs/controllers/codex-xbox.pdf) | [Claude](docs/controllers/claude-xbox.pdf) |
| Switch Pro | [Rex](docs/controllers/rex-switch-pro.pdf) | [Codex](docs/controllers/codex-switch-pro.pdf) | [Claude](docs/controllers/claude-switch-pro.pdf) |
| Other gamepads | [Rex](docs/controllers/rex-gamepad.pdf) | [Codex](docs/controllers/codex-gamepad.pdf) | [Claude](docs/controllers/claude-gamepad.pdf) |

The generic guide uses an 8BitDo Pro 2. “South” means the bottom face button. Buttons vary by controller and connection.

No touchpad? In Rex, try holding View or − for the local terminal, or Menu or + for quick input.

## Free vs Pro

**Leave your Mac at your desk.** With DualRex Pro, you can control your coding agents from the couch or on the go. Pick up your controller, check what changed on your iPad or TV, and tell your agent what to tackle next.

| Switch apps | Control Rex on iPad | Mirror your Mac to TV |
| :---: | :---: | :---: |
| [![Automatic layouts](docs/demo/automatic.gif)](docs/demo/automatic.gif) | [![Steam Link and Rex](docs/demo/ipad.gif)](docs/demo/ipad.gif) | [![Steam Link and AirPlay](docs/demo/airplay.gif)](docs/demo/airplay.gif) |

Click a demo to enlarge it. I use Steam Link on Apple TV with Rex on a separate iPad, or pair my controller with my iPhone and mirror my Mac to the TV over AirPlay.

| Feature | Free | Pro |
| --- | :---: | :---: |
| Local control and cheatsheets | ✓ | ✓ |
| Custom dictation shortcuts | ✓ | ✓ |
| Layout import and automatic update checks | ✓ | ✓ |
| Layout switching | Manual | Automatic |
| Layout editing | Text editor | Visual editor |
| Dictation provider presets | — | ✓ |
| Steam Link controller input | — | ✓ |
| Remote Rex control | — | ✓ |
| Remote dictation | — | ✓ |

**[Buy DualRex Pro ↗](https://buy.polar.sh/polar_cl_80TeQc1uP98oofraCcwNkoWi6XcBrEePSvCov2nl1ze)**  ·  **[Send feedback ↗](https://ask.polyform.to/s/TnosJbJUXqoG)**

## Updates and Accessibility

Both editions check for updates. You choose when to install. If shortcuts or scrolling stop working after an update, remove DualRex from **Privacy & Security → Accessibility** and add it again. For Steam Link, allow Steam there too.

## My original setup

I built DualRex around these tools. I’d recommend them all, but you can use your own shortcuts.

- [Rex](https://www.superlogical.com/rex) keeps my terminal sessions, tabs and panes together.
  - [rex-open](https://github.com/HaydenMeloche/rex-open) helps me find files and directories from the terminal.
  - [tuicr](https://github.com/agavra/tuicr) lets me review an agent’s changes one diff at a time.
- [Claude Code](https://claude.com/claude-code) runs in Rex, often across several projects at once.
- [Wispr Flow](https://wisprflow.ai) turns my voice into prompts when I hold R2 or press R3 for hands-free dictation.
- [Ghostty](https://ghostty.org) gives me a quick terminal on my Mac, even when I’m controlling a remote session.
- [Shoji](https://shojimac.com) lets me switch windows with a flick of the right stick.
- [Steam Link](https://store.steampowered.com/remoteplay/) lets me stream my Mac to my iPhone and use a controller paired with the phone from the couch.

## Rex setup

Install Rex in `/Applications`, open it and enable **Remote Control**. DualRex uses the bundled Rex CLI. You can leave your Lua config alone.

- **L1 / R1** switch tabs. Hold **L2** and flick the left stick to reorder tabs or the right stick to move panes.
- **Touchpad** opens Ghostty on your Mac if you’ve set its global shortcut to Option + Esc. **L2 + Touchpad** opens Rex quick input.
- **Create** switches devices in Pro. With the iPad selected, hold **R2** to dictate with Wispr Flow on the Mac. Release to paste, then press Cross to send.
- **Dictation** in the Rex layout uses ⌘⇧Esc for push-to-talk and ⌘⇧Space for hands-free. For Wispr Flow’s default shortcuts, choose its preset in Pro.

See the [controller guides](#controller-cheatsheets) for the rest and [Building a Layout](docs/building-a-layout.md) for tool-specific controls.

## Run from source

You’ll need macOS 13+ and Xcode 15+. This builds the open-source edition. For in-app Pro activation, use the [release build](#try-it-on-your-mac).

```sh
git clone https://github.com/tjsousa/dualrex.git
cd dualrex
./build.sh                                # builds build/DualRex.app, unsigned
cp -R build/DualRex.app /Applications/
open /Applications/DualRex.app
swift test --disable-sandbox              # default mapping and key handling
```

Set `SPARKLE_PUBLIC_KEY` to enable updates in a source build. macOS may ask for Accessibility access again after a rebuild.

## Trademarks

DualSense, DualShock and PlayStation are trademarks or registered trademarks of Sony
Interactive Entertainment Inc. Rex, Claude Code, rex-open, tuicr, Ghostty, Wispr Flow and Shoji are the
property of their owners. DualRex is an independent project, not affiliated with, endorsed
or sponsored by Sony Interactive Entertainment or any of them.

## License

Code: MIT, see [LICENSE](LICENSE).

The [DualSense photo](Sources/DualRexCore/dualsense-front.jpg) by [Chris Woodrich](https://commons.wikimedia.org/wiki/File:Playstation_5_DualSense_controller_in_Midnight_Black,_2026-02-07_(front).jpg) and the annotated [DualSense guides](docs/controllers) are licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

The DualShock 4 illustration by Tokyoship (Wikimedia Commons) is licensed under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The DualShock guides add labels and leader lines.

The Xbox and Switch guides use [Xbox One](https://commons.wikimedia.org/wiki/File:Microsoft-Xbox-One-controller.jpg) and [Switch Pro](https://commons.wikimedia.org/wiki/File:Nintendo-Switch-Pro-Controller-FL.jpg) photos by Evan-Amos, released into the public domain. The generic guides use [8BitDo Pro 2](https://commons.wikimedia.org/wiki/File:8BitDo_Pro_2_Bluetooth_gamepad.jpg) by Kyu3a, resized, cropped and annotated. The original photo and the adapted 8BitDo guides are licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
