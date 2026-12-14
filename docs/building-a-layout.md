# Building a Layout

A good first layout needs only one shortcut. Try mapping the bottom face button to **⌘S** in TextEdit. Open an existing document, make a small edit and check that the button saves it. Allow DualRex Accessibility access for keyboard shortcuts.

## Record a shortcut with [DualRex Pro](../README.md#free-vs-pro)

1. Open **Layout → Edit…** and choose **New layout**. Give it a name and add the app’s bundle ID. For TextEdit, use `com.apple.TextEdit`.
2. Choose **Record controller + key**, press the bottom face button, then press **⌘S**.
3. Choose **Save layout** and bring TextEdit to the front. Check that the menu shows your layout.

To change a built-in layout, open it in the editor and use **Save as new layout** to keep the original.

## Make the same layout in Free

Choose **Layouts → Show in Finder**. In that folder, save the following as a plain text file named `textedit-save.json`. Reopen the DualRex menu and select **TextEdit**.

```json
{
  "version": 2,
  "id": "textedit-save",
  "name": "TextEdit",
  "apps": ["com.apple.TextEdit"],
  "localOnly": true,
  "scroll": false,
  "bindings": [
    {
      "button": "cross",
      "key": { "code": 1, "modifiers": ["command"] },
      "repeats": false
    }
  ]
}
```

`cross` is the bottom face button. The macOS virtual key code for S is `1`. Change it to `0` for A, reopen the menu and try the button again. It should now select all the text.

DualRex reloads files in `~/Library/Application Support/DualRex/Layouts` when the menu opens. If a layout is missing, check for a validation notice and make sure the filename ends in `.json`, not `.json.txt`.

## Adapt a built-in layout

Copy [Codex](../Sources/DualRexCore/Layouts/dualrex-codex.json), [Claude](../Sources/DualRexCore/Layouts/dualrex-claude.json) or [Rex](../Sources/DualRexCore/Layouts/rex-claude.json) into the layouts folder. Give your copy a unique `id` and a descriptive `name`. Pro uses the bundle IDs in `apps` for automatic switching. Free ignores them.

- **Tap** — Each button gets one binding. Set `key` and `repeats`. Modifiers can include `command`, `control`, `option`, `shift` and `fn`. To replace a named action with a shortcut, remove `action` and check any `rules` on that binding.
- **Hold the left trigger** — Add `l2` for a second shortcut or `l2Action` for a named action. These bindings never repeat.
- **Hold a button** — Add `longPress` with a `key` and an `after` delay in seconds. You can also supply `action` and `rules`. Keep `repeats` false for that button. With repeat enabled instead, the first repeat occurs after 0.35 seconds and subsequent repeats every 0.05 seconds.
- **Move a stick** — `scroll` enables left-stick scrolling. `flick` assigns right-stick shortcuts. With the left trigger held, `l2LeftStick` and `l2RightStick` assign named actions. Supply all four directions for each stick mapping.

See the [layout model](../Sources/DualRexCore/Layout.swift) for button names and validation rules. Use version 2 for new layouts. Older key-only layouts still work.

## Named actions and Rex rules

Use `action` or `l2Action` for operations such as `rexNextTab`, `rexSplitRight`, `cycleTarget`, `dictationHold`, `dictationToggle` and `paste`. The dictation preset determines the shortcut. Set `local` to `true` inside a key to send it to the Mac even when controlling a remote Rex client. Remote paste requires a single identifiable terminal and sends text without pressing Return.

In the Rex layout, `rexSplitRight` normally runs `pane.split.right`. When the focused terminal runs `fzf`, the same gesture sends Return. In `tuicr` it sends `]`. To add an override, use `rules` for a regular press or `l2Rules` for the left-trigger layer. Match the exact `process` name and specify `key` or `text`. When Rex cannot identify a single focused terminal, the standard binding applies.

For developers, adapters receive `BindingOutput` and `InputPhase`. A custom action name such as `custom.nextItem` needs an adapter that implements it. Importing JSON alone cannot add an adapter.

## Share a layout

Share the JSON over HTTPS or as a single-file GitHub gist. **Review a shared layout before importing it.** A text rule with `submit` set to `true` can type a command and press Return.

Choose **Import…** in the layout menu and paste the direct HTTPS link or gist page URL. DualRex validates the file and assigns a new ID if the existing one is already in use.
