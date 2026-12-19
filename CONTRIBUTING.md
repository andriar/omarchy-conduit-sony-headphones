# Contributing

Thanks for helping. A few ground rules keep this small project tidy.

## Workflow

- Work on a branch and open a **pull request**. Keep the title a good commit message; pull requests are squash-merged.
- The `check` workflow must pass. Run it locally first:

  ```bash
  scripts/check.sh
  ```

## Trying your changes

Clone the repo straight into the plugin folder (Omarchy watches that folder), then enable it:

```bash
git clone https://github.com/<you>/omarchy-conduit-sony-headphones.git ~/.config/omarchy/plugins/io.github.andriar.conduit-sony-headphones
omarchy plugin enable io.github.andriar.conduit-sony-headphones
omarchy plugin validate ~/.config/omarchy/plugins/io.github.andriar.conduit-sony-headphones
```

Omarchy does not always pick up changes to a plugin's QML on save. If a change does not show up, run `omarchy restart shell`.

You do not need a headset to work on the widget. Point the **Path to sonyeq** setting at a small wrapper around `tests/fake-sonyeq.sh` (it keeps its state in the folder named by `FAKE_SONYEQ_STATE`). The header of that file lists the scenarios: disconnected, busy, slow, a headset without noise control, and a per-change delay for testing the queue.

## Tests

- `node tests/model.test.js` covers `Model.js`: reading `sonyeq --json status` (including hostile input and the equalizer band order), the quick toggle, low-battery decisions, and the command lines.
- `tests/scripts.test.sh` runs `scripts/sony.sh` against `tests/fake-sonyeq.sh` and feeds the output through `Model.js`, so the contract between sonyeq's JSON and the widget is tested end to end.
- `scripts/check.sh` runs both, plus `shellcheck`, `qmllint`, the manifest and translation checks, and a scan for Bluetooth addresses and credentials. CI runs `scripts/check.sh`.

## Please never commit

Bluetooth addresses, the real name of your headset (people often put their own name in it), logs, or screenshots that show your desktop behind the popup. `scripts/check.sh` rejects the obvious cases, but you are the last line of defence. Use made-up data in tests and crop screenshots to the popup.

## Style

- Keep the popup plain and quiet: short labels, one line of help at most.
- Every piece of text that comes from the headset or from `sonyeq` is untrusted: bound it in `Model.js`, draw it with `textFormat: Text.PlainText`, and escape it before a notification.
- Build `sonyeq` command lines only in `Model.js`, from fixed lists and validated values, and add a test for any new one.
- Colors, fonts and radii come from Omarchy (`Commons.Color`, `Style`); never write a hex color.

## Translations

Every user-visible string lives in `i18n/<language>.json` and follows Omarchy's Setup > Language. `en.json` is the reference.

1. Copy `i18n/en.json` to `i18n/<code>.json`. The code is an Omarchy language code such as `de`, `pt-BR` or `id` (see `$OMARCHY_PATH/default/i18n/locales.json`).
2. Translate the values. Keep the keys, and keep `%1`, `%2` placeholders: they are filled in at runtime and may move in the sentence. Keep brand names (`Sony Headphones`, `sonyeq`) and units as they are.
3. Run `scripts/check.sh`. It fails on invalid JSON, on keys that do not exist in `en.json`, and on strings used in code but missing from `en.json`.

A string missing from your file falls back to English, so a partial translation is fine.
