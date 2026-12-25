# Conduit Sony Headphones for Omarchy

**Sony headphones in the [Omarchy](https://omarchy.org) bar.** See the battery, switch between noise canceling, ambient sound and off, and tune the equalizer, without the phone app.

It is a bar widget plus a popup. It talks to the headset through [`sonyeq`](https://github.com/andriar/sony-headphones-linux) (the command-line tool from `sony-headphones-linux`), so there is no daemon and no extra service. Settings are written to the headset itself, so they stay in effect on your phone and other devices.

Part of the [Conduit](https://github.com/andriar/omarchy-conduit) family: it uses the Conduit Dot look (soft fills instead of outlines, dots as the signature) and the shared UI kit, pinned by `ui.lock`. Unofficial project, not affiliated with or endorsed by Sony.

> The popup follows the language you pick under Omarchy's **Setup > Language**. English and Indonesian are included; adding another is one small JSON file (see [CONTRIBUTING.md](CONTRIBUTING.md#translations)).

> **Status: 0.4.0.** The plugin id is now `io.github.andriar.conduit-sony-headphones` (it was `sony.headphones`, then `conduit.sony-headphones`): remove the old entry from the bar and put the new one with `omarchy bar put io.github.andriar.conduit-sony-headphones`. Tested against a stand-in `sonyeq` and against the real `sonyeq` with no headset connected. It has not been run against a real headset yet; reports from real devices are welcome (see [Supported headsets](#supported-headsets)).

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/popup.png" alt="The popup in ambient sound mode: name and battery in the header, level 10, Excited equalizer preset with six bands" width="300"></td>
    <td align="center"><img src="docs/disconnected.png" alt="The popup when the headset is not connected" width="300"></td>
  </tr>
  <tr>
    <td align="center">Battery, ambient sound and the equalizer as dot columns</td>
    <td align="center">No headset connected</td>
  </tr>
</table>

The screenshots use made-up data from a stand-in `sonyeq`, not a real headset.

## Features

- **Battery** in the bar next to the icon (`84%`) and beside the headset's name in the popup, marked "Low" or "Charging", with a notification when it drops to a level you choose (15% by default).
- **Noise control**: Noise canceling, Ambient sound or Off. In ambient mode you also get the ambient level (1 to 20, a dot slider) and **Focus on voice**.
- **Right-click the icon** to switch noise control off, and right-click again to go back to the mode you used last.
- **Equalizer**: pick a preset, or drag the dot columns (or focus one and use the arrow keys) (the headset reports which ones it has; a WH-1000XM5 has six). Moving a band saves the curve to the Custom preset, as the phone app does.
- The icon is **accent-colored while noise cancelling or ambient sound is on**, and dim when there is no headset to talk to. The tooltip says what is going on: `Sony Headphones · WH-1000XM5 · Noise canceling · 84%`.
- When something is wrong the popup says what and what to do next: `sonyeq` not installed, headset not connected, headset busy, or sonyeq's own message.
- Features the headset does not report are hidden instead of shown broken.

## Requirements

- Omarchy 4.0 or newer, with shell plugins (the `omarchy plugin` command). Tested only on Omarchy 4.0.0-alpha; older releases are untested.
- [`sonyeq`](https://github.com/andriar/sony-headphones-linux), which needs Python 3.10+ and BlueZ (Omarchy ships BlueZ).
- A Sony headset that is **paired and connected** in Bluetooth.
- `wl-clipboard` (only for the "copy the install command" button; Omarchy ships it).

Close the Sony app on your phone while you use this: the headset only takes one control client at a time.

## Install

```bash
# The tool the widget talks to (pipx comes from: omarchy pkg add python-pipx)
pipx install git+https://github.com/andriar/sony-headphones-linux

# The widget
omarchy plugin add https://github.com/andriar/omarchy-conduit-sony-headphones.git --enable
```

The widget lands on the right side of the bar. Move it wherever you like:

```bash
omarchy bar move io.github.andriar.conduit-sony-headphones --after omarchy.bluetooth
```

Update or remove it with `omarchy plugin update io.github.andriar.conduit-sony-headphones` and `omarchy plugin remove io.github.andriar.conduit-sony-headphones`.

If you install `sonyeq` somewhere unusual, set **Path to sonyeq** (below). The widget already looks in `PATH`, `~/.local/bin` and the default `pipx` folders.

## Using it

| Do this | To get this |
|---|---|
| Left-click the icon | Open the popup |
| Right-click the icon | Noise control off, and back to the last mode |
| Noise control selector | Noise canceling, Ambient sound, Off |
| Ambient level, Focus on voice | Shown only in ambient mode |
| Equalizer preset and bands | Preset list, and one dot column per band (-10 to +10 dB); one write when you let go |
| Refresh button | Read the headset again (it also refreshes every time the popup opens) |

The whole popup works from the keyboard:

| Key | Action |
|---|---|
| Up, Down | Move between noise control, ambient level, focus on voice, preset and equalizer |
| Left, Right | Change the noise mode or the ambient level, or pick an equalizer band |
| Enter | Switch focus on voice, open the preset list, or hold a band so Up and Down move it |
| Esc | Let go of a held band, otherwise close the popup |
| `r` | Read the headset again |
| Tab | Move to the neighbouring bar panel |

### Settings

Set them with `omarchy bar set io.github.andriar.conduit-sony-headphones <setting> <value>`, for example `omarchy bar set io.github.andriar.conduit-sony-headphones lowBatteryPercent 20` (`omarchy bar get io.github.andriar.conduit-sony-headphones <setting>` reads one back):

| Setting | Default | What it does |
|---|---|---|
| `refreshIntervalSec` | `60` | How often the battery and state are read (10 to 600 seconds) |
| `showBattery` | `true` | Show the percentage next to the icon |
| `lowBatteryPercent` | `15` | Notify once when the battery drops to this level; `0` turns it off |
| `sonyeqPath` | empty | Path to `sonyeq`, only if it is not found on its own |

## How it works

Every read and every change runs `sonyeq` for a moment (`scripts/sony.sh`, which stops it after 25 seconds):

- state: `sonyeq --json status`
- noise control: `sonyeq --json anc nc|ambient|off [--level N] [--voice on|off]`
- equalizer: `sonyeq preset <name>` and `sonyeq set <band>=<dB>`

This is the same approach as the GNOME toggle in `sony-headphones-linux`, for the same reasons: nothing runs in the background, `sonyeq` takes a per-user lock so the widget, the app and your own `sonyeq` commands take turns, and all headset logic stays in one place. The cost is one short process per refresh.

Changes made while another one is still being written wait in line, in order, newest per control: dragging the same band twice sends the last value, but a preset change and a level change are both sent. The popup shows what you asked for right away and corrects itself from the headset's answer.

## Security and privacy

- No network access. Nothing leaves your machine, and there is no telemetry.
- The headset's name and sonyeq's messages are untrusted text: they are cut to a safe length, cleaned of control characters, and drawn as plain text, never as markup. Notification text is escaped before it goes to `notify-send`.
- The commands are built only from fixed lists (modes, presets) and validated band names and numbers, and are run without a shell, so nothing from the headset can become a command.
- The widget stores nothing: no addresses, no names, no logs.
- `sonyeqPath` runs whatever file you point it at. Set it only to a program you trust.

## Troubleshooting

| You see | Try |
|---|---|
| `sonyeq is not installed` | Run the install command in the popup (the copy button puts it on the clipboard), then press refresh. |
| `Headset not connected` | Turn the headset on and connect it in Bluetooth. If it was never paired, pair it first. |
| `Another program is using the headset` | Close the Sony app on your phone, or wait for another `sonyeq` command to finish. The widget keeps the last values and tries again. |
| `Could not reach the headset` | Run `sonyeq status` in a terminal to see the full message. |
| The widget shows but nothing changes | `omarchy plugin list` should show `io.github.andriar.conduit-sony-headphones` as enabled; `omarchy restart shell` reloads the shell. |

## Supported headsets

Whatever `sonyeq` supports, see its [supported devices](https://github.com/andriar/sony-headphones-linux#supported-devices): tested on the WH-1000XM5, other models that use Sony's v2 protocol should be detected but are untested, and older models (such as the WH-1000XM3 and XM4) are not supported yet. If a model is missing a feature, the widget hides that section.

## Roadmap

- Follow BlueZ connect and disconnect events instead of polling, so the state updates the moment the headset connects.
- Per-ear and case battery for earbuds, if `sonyeq` reports it.
- Screenshots and a test run on a real headset.

## Contributing

Pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
