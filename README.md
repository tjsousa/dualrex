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

Hold **L2** to switch every button to its second action. Open **Layouts → Default CheatSheet** for the printable version:
[docs/cheatsheet.pdf](docs/cheatsheet.pdf) (generate the print-ready HTML with `python3 docs/cheatsheet.py /tmp/controls.html`,
then print it to PDF in a browser).

![Default controls](docs/controls-1.png)

![Controls with L2 held](docs/controls-2.png)

The diagrams show my layout. Its buttons send keyboard shortcuts or named Rex actions, and its left stick sends scroll events. A label like “Split right” describes what happens when the receiving app handles that input. The touchpad binding requires a controller that DualRex recognizes as a DualSense with a touchpad button.

### What the default layout needs

The default layout calls Rex’s built-in CLI actions directly. No DualRex Lua script, Hyper-key bindings, or edits to `init.lua` are required. Install Rex in `/Applications`, open its Mac client, and enable Rex Remote Control. DualRex uses Rex’s bundled CLI and its configured connections.

| Tool | Setup |
| --- | --- |
| Rex | Enable Remote Control. Tabs, sessions, splits, pane focus, activity, mode switching, and quick terminal use named actions. |
| Claude Code / tuicr / fzf | The default JSON contains foreground-process rules for their contextual controls. Context rules run only when Rex identifies one owned focused terminal. With ambiguous context, the standard Rex action runs without a tool-specific override. Dictation transfer always stops on ambiguity. |
| Ghostty | On This Mac the touchpad sends Option+Escape. Match this to your global quick-terminal shortcut. This stays local even with a remote target selected. |
| Wispr Flow | Match push-to-talk to Command+Shift+Escape (R2) and hands-free dictation to Command+Shift+Space (R3). |
| Shoji | Match right-stick flicks to Control+Option+[ / ], Control+Option+grave accent, and Control+Option+Shift+grave accent. |

L1/R1 immediately switch to the previous/next tab. Hold L2 and flick the left stick left/up to move a tab backward, or right/down to move it forward. L2 + right stick moves the pane in the indicated direction. Return the stick to centre between moves; ordinary scrolling/window switching is suppressed for these layered gestures. L2+L1 splits down; L2+R1 splits right. L2+R2 toggles the local cheatsheet panel, including when a remote target is selected.

Create cycles targets in builds with remote routing; the local-only app has no additional targets. L2+Create zooms the pane. L2+Touchpad toggles the selected target’s Rex quick terminal. While the Ghostty quake terminal has focus, keys, scroll, paste and dictation stay on the Mac; Rex operations pause until it closes or loses focus. L2+L3 opens Rex’s built-in Go to Anything picker. Insert Path is unassigned.

`rex-open` remains an optional third-party tool with its own setup. It is not required by the default layout; its output-scanning picker has different capabilities from Rex’s built-in picker. Existing user Lua configurations are left untouched.

### Actions and contextual rules

One gesture engine handles native controllers and Pro Steam input, including press/release, L2, long press, repeat, scrolling, and flicks. Layouts describe keys or named actions; adapters execute them locally or through Rex. Pro routing does not replace layouts with a separate hardcoded button table.

For example, `rexSplitRight` normally invokes `pane.split.right`. A rule for `fzf` sends Return instead, and a rule for `tuicr` sends `]`. These rules live in the layout JSON rather than in a Rex script. Process names match exactly; the old broad `/bin/sh` picker heuristic is not used.

For an app outside Rex, use its keyboard shortcuts in a layout. For another terminal tool, add a `rules` or `l2Rules` entry with its `process` name and either a `key` or `text` output. `submit: true` explicitly adds Return to a text rule. Shared layouts are data rather than executable Lua or Swift. However, a text rule with `submit: true` types and submits to the target program, so review those rules before importing a layout.

## Install

```sh
brew install --cask tjsousa/cask/dualrex
```

The cask installs the released app, which also contains the optional paid Pro
features (layout editor, automatic per-app layouts). Everything in this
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

Source builds only enable automatic updates when built with `SPARKLE_PUBLIC_KEY`; released builds include the updater configuration. macOS may ask for Accessibility access again
after each rebuild, because the unsigned app's identity changes.

`DualRexCore` exports the Codable layout model, JSON validation, the mapping engine and the
`LayoutProvider.currentLayout()` extension point.

## Layouts

DualRex ships one [Default JSON layout for Rex and Claude](Sources/DualRexCore/Layouts/rex-claude.json). To make your own, copy that file into the layouts folder below, give it a unique `id` and a descriptive `name`, then change the keys. For example, to make a tap on Cross save in an editor that uses Command+S, set its `key` to `{"code": 1, "modifiers": ["command"]}`.

Pick a layout in the menu (⌘1–⌘9 while it's open). **Layouts → Import…** accepts
an HTTPS JSON URL (including raw gists), or a single-file gist page. Imports are
validated, saved and selected; duplicate IDs get a new ID so existing files survive.
**Layouts → Show in Finder** opens `~/Library/Application Support/DualRex/Layouts`.
Files edited by hand are reloaded when the menu opens. Invalid files are skipped
with a notice. The bundled default is always available.

Use the bundled JSON as the format reference: `id`, `name`, `apps` (bundle IDs),
`bindings`, `scroll` (left stick), and optional `flick` (right stick direction keys).
Version 2 adds named actions and process rules. Versionless/1 key layouts remain supported.
Each binding has `button`, `key`, `repeats`, optional `l2`, and optional `longPress`
(`key`, optional `action` and `rules`, and `after` in seconds). Keys use macOS virtual key codes and a `modifiers`
array containing `control`, `option`, `shift`, and/or `command`. L2 is the layer
modifier. Long press and repeat cannot be enabled together. Repeat starts after
0.35 seconds, then runs every 0.05 seconds; L2 actions do not repeat.

`action` and `l2Action` select semantic operations such as `cycleTarget`, `rexNextTab`, `rexSplitRight`, `dictationHold`, `dictationToggle`, `quickInput`, or `paste`. `rules` and `l2Rules` override those operations for an exact terminal process. The `key` remains the configurable shortcut for dictation and supports legacy layouts; Rex operations do not fall back to custom Hyper shortcuts. A key with `local: true` always targets the Mac, even when a remote Rex device is selected.

Layouts are freely readable, editable and shareable JSON. The free app ignores
`apps`; Pro can use those bundle IDs for automatic switching. Both builds share
the free menu through `DualRexCore.DualRexApplication`, so licence fallback keeps
the same layout import and manual selection behavior.

## DualRex Pro

The open-source core includes local controller input, local keyboard/Rex adapters, the complete gesture engine, JSON layouts, contextual rules, import, and manual selection. Pro adds Steam Link input, remote target discovery/cycling, clipboard dictation transfer, visual editing, and automatic layout switching. A licence fallback restores local actions and stops remote routing.

The released app includes optional paid features, unlocked with a licence key from **Unlock
Pro…** in the menu:
- **Layouts → Edit…**: press a controller button, then the keys it should send.
- **Automatic**: switch layout with the app in front, using each layout's `apps` list.

App updates are available in both editions.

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

`paste` is available in layouts and the Pro editor but has no default gesture. Local paste uses the focused app’s clipboard handling; Pro remote paste transfers text to a uniquely resolved Rex terminal without pressing Enter.

Adapter hooks consume `BindingOutput` events and `InputPhase` values. Action identifiers are open strings (for example `custom.nextItem`), so another adapter can implement new operations without changing the JSON schema. The built-in adapters handle known identifiers and report unsupported operations; importing a name does not install or execute an adapter.

`l2LeftStick` and `l2RightStick` map `left`, `right`, `up`, and `down` to action identifiers. These optional fields leave older layouts unchanged.
