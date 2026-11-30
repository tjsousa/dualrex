# DualRex

A menu-bar app that turns a DualSense (or any extended gamepad) into a keyboard for
terminal and coding-agent work on macOS: [Rex](https://rex.superlogical.com) panes and
tabs, Claude Code, Wispr Flow push-to-talk, and Shoji window switching.

Hold **L2** to switch every button to its second key.

| Button | Key | With L2 |
|---|---|---|
| Cross | Enter (hold: Ctrl+Enter) | new tab |
| Circle | Esc | close pane |
| Square | Backspace (repeats) | close tab |
| Triangle | View Activity | Go to Anything |
| D-pad | arrows (repeat) | panes ←/→, sessions ↑/↓ |
| L1 / R1 | previous / next tab | move tab forward / split right |
| Options | Claude mode (Shift+Tab) | float pane |
| Create | copy | zoom pane |
| L3 / R3 | rex-open picker / Ghostty quick terminal | Insert Path… / Go to Directory… |
| R2 (hold) | Wispr push-to-talk | split down |
| Touchpad | Wispr hands-free | |
| Left stick | scroll | |
| Right stick | flick between Shoji windows | |

Rex shortcuts use Hyper (Ctrl+Option+Cmd); bind them in Rex to match. The mapping lives in
`Sources/DualRex/Mapping.swift`.

## Install

```sh
./build.sh && cp -R build/DualRex.app /Applications/
```

Then grant **Accessibility** access when asked (System Settings → Privacy & Security), since
DualRex sends key presses to other apps. Use the menu to turn it off while gaming, or to
launch it at login.

Builds signed only ad hoc lose that access on every rebuild; `build.sh` uses your Apple
Development certificate when you have one.

## License

MIT
