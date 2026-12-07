<p align="center"><img src="docs/icon.png" width="128" alt="DualRex icon"></p>

# DualRex

A macOS menu-bar app that turns a DualSense™ wireless controller, or any game controller
macOS supports, into a keyboard for terminal and coding-agent work.

<p align="center"><img src="docs/demo.gif" alt="DualRex controlling a Raspberry Pi Rex session" width="640"></p>

I chose the tools below for my own setup and recommend every one of them. You can use DualRex with your own tools by mapping buttons to the shortcuts you already use. My bundled **Default** layout uses:

- [Rex](https://www.superlogical.com/rex), the terminal multiplexer by Superlogical: panes, tabs and sessions;
- [Claude Code](https://claude.com/claude-code) ([docs](https://code.claude.com/docs)), running in Rex;
- [rex-open](https://github.com/HaydenMeloche/rex-open), Rex's file and directory picker;
- [tuicr](https://github.com/agavra/tuicr), the terminal code reviewer, for reviewing Claude Code's changes;
- [Ghostty](https://ghostty.org)'s quick terminal;
- [Wispr Flow](https://wisprflow.ai) push-to-talk and hands-free dictation;
- [Shoji](https://shojimac.com) window switching.

## Controls

Hold **L2** to switch every button to its second action. Open **Manage → Default CheatSheet** for the printable version:
[docs/cheatsheet.pdf](docs/cheatsheet.pdf) (generate the print-ready HTML with `python3 docs/cheatsheet.py /tmp/controls.html`,
then print it to PDF in a browser).

![Default controls](docs/controls-1.png)

![Controls with L2 held](docs/controls-2.png)

The diagrams show my layout. Its buttons send macOS keystrokes, and its left stick sends scroll events. A label like “Split right” describes what happens when the receiving app handles that input. The touchpad binding requires a controller that DualRex recognizes as a DualSense with a touchpad button.

### Shortcuts my layout expects

| Tool | What to set up |
| --- | --- |
| Rex | Use **Controls → Set Up Rex…** to copy the setup, or merge the bindings you want from [the optional Rex config](Sources/DualRexCore/rex-init.lua) into `~/.config/rex/init.lua`. Most use Control+Option+Command plus a letter. For example, L2+R1 sends Control+Option+Command+R, which the script binds to a handler that normally queues Rex’s `pane.split.right` action. |
| rex-open | Install the picker for L3 (Option+Command+O) to open the `rex_open` action. Inside the picker the script sends Escape, Control+Y, Control+T, Return or Control+D, depending on the button. These rely on the picker’s fzf bindings. |
| Claude Code | In a pane detected as `claude`, Create types `/copy` and Return. Options sends Shift+Tab for mode switching. |
| tuicr | In a pane detected as `tuicr`, the script writes tuicr’s own keys, including `{` and `}` for files, `]` for the next hunk and `c` for a line comment. If you have rebound those commands, update the corresponding entries in the Lua file. |
| Ghostty | Bind the global quick terminal shortcut to Option+Escape for R3. |
| Wispr Flow | Set push-to-talk to Command+Shift+Escape (hold R2) and hands-free dictation to Command+Shift+Space (click the touchpad). |
| Shoji | Match the right-stick flicks to your window shortcuts. Left and right send Control+Option with the left and right bracket keys. Down sends Control+Option with the grave accent key, and up adds Shift. These names assume a US keyboard. |

You can also change the JSON to match your existing shortcuts. Return, Escape, Backspace, arrows and Control+Return go straight to the focused app and have whatever meaning it gives them.

### What the Lua file adds

Rex runs this file when you add it to your Rex config. Importing a DualRex layout loads only JSON. The script registers named Rex actions, binds shortcuts to them, and checks the foreground process of the focused terminal pane. A single shortcut can then open a split in Rex, accept a row in the picker or advance a hunk in tuicr. The picker check treats both `fzf` and a foreground `/bin/sh` as the picker, so another shell wrapper can match too.

For another tool running inside Rex, extend a `pad(...)` entry’s process-to-keys table. For example, adding `less = " "` alongside `tuicr = "]"` in `pad_split_right` makes L2+R1 advance a page in a pane detected as `less`. The JSON can stay the same because Rex still receives the same shortcut. For an app outside Rex, put that app’s keyboard shortcut directly in your layout. If you share a layout that depends on custom Rex actions, include the matching Lua snippet and installation instructions alongside the JSON.

## Install

```sh
brew install --cask tjsousa/cask/dualrex
```

The cask installs the released app, which also contains the optional paid Pro
features (layout editor, automatic per-app layouts, automatic updates). Everything in this
README works without a licence.

> **Beta:** releases aren't notarized by Apple yet. Open DualRex once; macOS blocks it, so click
> **Done**. Then go to System Settings → Privacy & Security, scroll to Security, and click **Open
> Anyway** (it shows for about an hour after the blocked launch). Each update may need
> Accessibility allowed again.

The first line of DualRex's menu shows what's missing (Accessibility, a controller) and opens the
right settings; the menu-bar icon turns bold once it's ready. On first launch, grant **Accessibility** access (System Settings → Privacy & Security →
Accessibility), since DualRex sends key presses to other apps. Use the menu to turn it off
while gaming, or to launch it at login.

## Run from source

Requires macOS 13 or later and Xcode 15 or later (Swift 5.9).

```sh
git clone https://github.com/tjsousa/dualrex.git
cd dualrex
./build.sh                                # builds build/DualRex.app, unsigned
cp -R build/DualRex.app /Applications/
open /Applications/DualRex.app
swift test --disable-sandbox              # default mapping and key handling
```

The source build has no automatic updates. macOS may ask for Accessibility access again
after each rebuild, because the unsigned app's identity changes.

`DualRexCore` exports the Codable layout model, JSON validation, the mapping engine and the
`LayoutProvider.currentLayout()` extension point.

## Layouts

DualRex ships one [Default JSON layout for Rex and Claude](Sources/DualRexCore/Layouts/rex-claude.json). To make your own, copy that file into the layouts folder below, give it a unique `id` and a descriptive `name`, then change the keys. For example, to make a tap on Cross save in an editor that uses Command+S, set its `key` to `{"code": 1, "modifiers": ["command"]}`.

Pick a layout in the menu (⌘1–⌘9 while it's open). **Manage → Import…** accepts
an HTTPS JSON URL (including raw gists), or a single-file gist page. Imports are
validated, saved and selected; duplicate IDs get a new ID so existing files survive.
**Manage → Show in Finder** opens `~/Library/Application Support/DualRex/Layouts`.
Files edited by hand are reloaded when the menu opens. Invalid files are skipped
with a notice. The bundled default is always available.

Use the bundled JSON as the format reference: `id`, `name`, `apps` (bundle IDs),
`bindings`, `scroll` (left stick), and optional `flick` (right stick direction keys).
Each binding has `button`, `key`, `repeats`, optional `l2`, and optional `longPress`
(`key` and `after` in seconds). Keys use macOS virtual key codes and a `modifiers`
array containing `control`, `option`, `shift`, and/or `command`. L2 is the layer
modifier. Long press and repeat cannot be enabled together. Repeat starts after
0.35 seconds, then runs every 0.05 seconds; L2 actions do not repeat.

Layouts are freely readable, editable and shareable JSON. The free app ignores
`apps`; Pro can use those bundle IDs for automatic switching. Both builds share
the free menu through `DualRexCore.DualRexApplication`, so licence fallback keeps
the same layout import and manual selection behavior.

## DualRex Pro

The released app includes optional paid features, unlocked with a licence key from **Unlock
Pro…** in the menu:
- **Manage → Edit…**: press a controller button, then the keys it should send.
- **Automatic**: switch layout with the app in front, using each layout's `apps` list.
- **Automatic updates.**

Everything else, including layout files, import and manual switching, is free and open source.

## Trademarks

DualSense, DualShock and PlayStation are trademarks or registered trademarks of Sony
Interactive Entertainment Inc. Rex, Claude Code, rex-open, tuicr, Ghostty, Wispr Flow and Shoji are the
property of their owners. DualRex is an independent project, not affiliated with, endorsed
or sponsored by Sony Interactive Entertainment or any of them.

## License

Code: MIT, see [LICENSE](LICENSE).

The controller photo (`docs/dualsense-front.jpg`) is by
[Chris Woodrich](https://commons.wikimedia.org/wiki/File:Playstation_5_DualSense_controller_in_Midnight_Black,_2026-02-07_(front).jpg),
licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
The photo is scaled and overlaid with control callouts in `docs/cheatsheet.pdf`
and `docs/controls-1.png` / `docs/controls-2.png`; those annotated sheets are also
CC BY-SA 4.0. This asset licence is separate from the code licence.
