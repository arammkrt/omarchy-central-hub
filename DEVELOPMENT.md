# Development

The plugin files sit at the top of the repository, where `omarchy plugin add` and the marketplace expect them. `Overview.qml` is the hub, `BarWidget.qml` the top bar button, `Preferences.qml` the saved settings and `i18n/en.json` the text.

## Check and install a change

From the development checkout, sync the runtime files into an existing installation. Restart the shell to load the updated QML.

```sh
plugin_dir="$HOME/.config/omarchy/plugins/arammkrt.omarchy-central-hub"
./check.sh && test -d "$plugin_dir" &&
  rsync -a --relative --delay-updates -- \
    BarWidget.qml Overview.qml Preferences.qml manifest.json qmldir super-key.lua \
    i18n/ layout/ "$plugin_dir/" &&
  omarchy plugin validate "$plugin_dir" &&
  omarchy restart shell
```

`check.sh` validates the plugin, parses its QML, Lua and JSON, and runs the layout tests offscreen. It needs Omarchy, Qt 6 with QtTest, `luac` and Python 3. Set `QMLFORMAT` and `QMLTESTRUNNER` if the Qt tools are outside `/usr/lib/qt6/bin`.

For changes that should preserve every preview position, run `./tests/compare-layout.sh` in a checkout with commit `3af8e0b` available. It compares both sizing modes against 1.0.4 on 508 deterministic inputs, including a 100-window case. Set `QML` to override the Qt 6 `qml` executable.

Open the hub without the Super key with `omarchy-shell shell toggle arammkrt.omarchy-central-hub`.

## Settings file

Settings are saved in `~/.local/state/omarchy/omarchy-central-hub.ini`, or under `$XDG_STATE_HOME` when that is set. This file lives outside the plugin checkout and keeps preferences across updates. To see the first-launch setup again, close the hub, set `setupDone=false` there and restart the shell.

Add new properties to `Preferences.qml` last. When a key is missing from the file, Qt saves every property while it is still loading, and any property declared after the missing one loses its value.

## Preview layout

`layout/PreviewLayout.qml` places windows by address in opening order. Fixed mode uses the ordered addresses and screen aspect ratio. Dynamic mode uses the ordered addresses and each window's clamped aspect ratio. Both modes also use the available area, gap and caption height. Changes to titles, positions or focus history reuse the existing slots when those layout inputs stay the same.

The dynamic solver builds a table of the best row breaks for each prefix of the window list. For a fixed prefix and row count, subtracting the target row shape before squaring adds the same offset to every candidate partition. This lets each row count reuse the previous count's table while retaining the same tie tolerance and row scoring. The solver stops when captions and gaps consume the available height. With `n` windows and `R` feasible row counts, the partition search now takes `O(n²R)`, down from `O(n⁴)` in 1.0.4.

In an offscreen Qt 6.12.1 run with mixed aspect ratios and a 1400 × 800 preview area, the median of five samples gave these solver times. The measurement covers row solving and slot placement. Desktop capture, rendering and compositor work are outside the measurement.

| Windows | 1.0.4 | Optimized |
| ---: | ---: | ---: |
| 32 | 19.6 ms | 0.64 ms |
| 64 | 294 ms | 1.28 ms |
| 100 | 1,767 ms | 2.44 ms |

## How it works

- **Opening:** a tap of Super sends the global shortcut `omarchy-central-hub:toggle` to the running shell, so no process starts.
- **Super key:** the hub loads `super-key.lua` into the running Hyprland with `hyprctl eval`, and again after each config reload. It edits no files. It first reads the current bindings, so it never adds a second one or replaces someone else's.
- **Top bar button:** saving the setup swaps `omarchy.menu` for the hub on the bar, and switching it off puts it back. The hub's widget stays in the bar's layout even while hidden, because Omarchy turns a plugin off when its widget leaves the bar.
- **First launch:** the setup opens by itself until it is saved. The two switches above do nothing before that.
- **Removal:** Omarchy has no removal hook, but it unloads a plugin before deleting it. `Component.onDestruction` in `Overview.qml` then starts a short script that waits a second, puts `omarchy.menu` back and unbinds Super. Restarts and updates also unload the plugin, so the script stops if the plugin's folder and its `shell.json` entry are both still there. When testing a change to this code, restart the shell first, or it may still run the old version.
- **Previews:** Quickshell captures each window and Hyprland supplies its position and size. **Auto** updates about 10 times a second when plugged in, updates only the window you point at about 5 times a second on battery, and keeps still pictures in Power Saver. A failed capture is retried up to three times, and a window without a picture shows its app icon after two seconds.
- **Preview limits:** a capture has the window's full size, so the hub copies each one into a small picture and holds at most 11 million pixels of captures, about 88 MB with two buffers per window. A larger window is captured alone. The pictures share 6 million pixels, about 48 MB. Each refresh copies at most eight windows within the same capture limit, and the others take turns. The limits are `maxHeldPixels`, `maxPicturePixels` and `maxRefreshWindows` in `Overview.qml`.
- **Zooming into another workspace:** the workspace the hub opened from zooms with a capture of the whole screen. Any other is drawn from its windows, so the one you point at or select gets full-size pictures ahead of the click, or as the zoom starts. They share up to 11 million pixels, another 88 MB, and shrink again when you move away.
- **Leaving for another workspace:** the finished zoom, or the hub itself when animations are off, stays on screen until Hyprland reports the switch, for at most 250 ms, so the previous workspace never shows. The chosen window gets its focus after the hub is gone, because Hyprland can restore the old focus at that point.
- **Omarchy menus:** the hub loads Omarchy's own menu component, including personal entries, and hands actions to `omarchy-menu summon`. This relies on that component's internal methods, so check it after Omarchy updates.
- **Dropping an app on a workspace:** the hub asks for a new window there and watches for it for up to eight seconds. If it opens elsewhere, the hub moves it.
- **No Hyprland fade:** Hyprland fades layers in and out by default, which would play on top of the hub's own animation. The hub turns that off for itself with `hyprctl eval` when it starts and after each Hyprland config reload.
- **Glassy background:** the hub asks Hyprland to blur what is behind it with `BackgroundEffect.blurRegion`, so nobody has to add a Hyprland rule. It asks only while the top bar is glassy.

## Check by hand after an Omarchy update

Last tested with Omarchy 4.6.3, Quickshell 0.3.2 and Hyprland 0.57.2.

1. Open the hub on each monitor, and scroll past the first five workspaces.
2. Open Preview in Dynamic and Fixed modes. Add or close a test window and check that the remaining previews stay visible.
3. Search for a window, an app and an Omarchy command, and run the command.
4. Move a window to another workspace, and drop an app on one.
5. Open it with Omarchy's reduced motion on.

## Release

1. Raise `version` in `manifest.json`, then commit and push.
2. If the demo video changed, drag `media/demo.mp4` into the README in GitHub's editor and use the link it makes in place of the old one. GitHub hosts and plays it from there. Git ignores the local file, so installs stay small.
3. Ask the marketplace to list the new commit with its [verification form](https://github.com/omacom/omarchy-plugin-marketplace/issues/new?template=verify-plugin.yml).

The plugin ID is permanent once the plugin is listed.
