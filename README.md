<p align="center"><img src="docs/icon.png" width="128" alt="DualRex icon"></p>

# DualRex

A macOS menu-bar app that turns a DualSense™ wireless controller, or any game controller
macOS supports, into a keyboard for terminal and coding-agent work.

The default layout drives:
- [Rex](https://www.superlogical.com/rex), the terminal multiplexer by Superlogical: panes, tabs and sessions;
- [Claude Code](https://claude.com/claude-code) ([docs](https://code.claude.com/docs)), running in Rex;
- [rex-open](https://github.com/HaydenMeloche/rex-open), Rex's file and directory picker;
- [Ghostty](https://ghostty.org)'s quick terminal;
- [Wispr Flow](https://wisprflow.ai) push-to-talk and hands-free dictation;
- [Shoji](https://shojimac.com) window switching.

## Controls

Hold **L2** to switch every button to its second key. Printable version:
[docs/cheatsheet.pdf](docs/cheatsheet.pdf).

| Button | Key | With L2 |
|---|---|---|
| Cross | Enter (hold: Ctrl+Enter) | new tab |
| Circle | Esc | close pane |
| Square | Backspace (repeats) | close tab |
| Triangle | View Activity | Go to Anything |
| D-pad | arrows (repeat) | panes ←/→, sessions ↑/↓ |
| L1 / R1 | previous / next tab | move tab forward / split right |
| Options | Claude Code mode (Shift+Tab) | float pane |
| Create | copy | zoom pane |
| L3 / R3 | rex-open picker / Ghostty quick terminal | Insert Path… / Go to Directory… |
| R2 (hold) | Wispr Flow push-to-talk | split down |
| Touchpad | Wispr Flow hands-free | |
| Left stick | scroll | |
| Right stick | flick between Shoji windows | |

Rex shortcuts use Hyper (Ctrl+Option+Cmd); bind them in Rex to match. The touchpad button
only exists on the DualSense. The layout is
[`Sources/DualRexCore/Layouts/rex-claude.json`](Sources/DualRexCore/Layouts/rex-claude.json).

## Install

```sh
brew install --cask tjsousa/cask/dualrex
```

The cask installs the released app, which also contains the optional paid Pro
features (layout editor, automatic per-app layouts, automatic updates). Everything in this
README works without a licence.

> **Beta:** releases aren't notarized by Apple yet. The first time you open DualRex, macOS
> blocks it: go to System Settings → Privacy & Security and click **Open Anyway**. Each update
> may need Accessibility allowed again.

On first launch, grant **Accessibility** access (System Settings → Privacy & Security →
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

Choose **Layout** in the menu to switch by hand. **Import layout from URL…** accepts
an HTTPS JSON URL (including raw gists), or a single-file gist page. Imports are
validated, saved and selected; duplicate IDs get a new ID so existing files survive.
**Reveal layouts folder** opens `~/Library/Application Support/DualRex/Layouts`.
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

## Trademarks

DualSense, DualShock and PlayStation are trademarks or registered trademarks of Sony
Interactive Entertainment Inc. Rex, Claude Code, Ghostty, Wispr Flow and Shoji are the
property of their owners. DualRex is an independent project, not affiliated with, endorsed
or sponsored by Sony Interactive Entertainment or any of them.

## License

MIT, see [LICENSE](LICENSE).
