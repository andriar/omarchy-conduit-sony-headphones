// Run with: node tests/model.test.js
const fs = require("fs");
const path = require("path");
const src = fs.readFileSync(path.join(__dirname, "..", "Model.js"), "utf8").replace(/^\.pragma library\s*$/m, "");
const M = new Function(src + "\nreturn { clampSetting, cleanText, escapeMarkup, notifyCommand, parseStatus, errorMessage, bandLabel, barLabel, noiseActive, quickToggleTarget, rememberMode, lowBattery, ancArgs, presetArgs, bandArgs, cursorRows, stepRow, stepMode, MODES, PRESETS };")();

let pass = 0, fail = 0;
const eq = (a, b, m) => { const ok = JSON.stringify(a) === JSON.stringify(b); ok ? pass++ : fail++; console.log((ok ? "PASS " : "FAIL ") + m + (ok ? "" : `  got ${JSON.stringify(a)} want ${JSON.stringify(b)}`)); };

// What `sonyeq --json status` prints for a WH-1000XM5. The "400" band sits second, as the headset reports it.
const FULL = '{"name": "WH-1000XM5", "battery": {"percent": 84, "charging": "not charging"}, ' +
  '"ncasm": {"mode": "ambient", "level": 15, "voice": true}, ' +
  '"eq": {"preset": "bright", "levels": {"clear-bass": 3, "400": 0, "1k": -1, "2.5k": 2, "6.3k": 1, "16k": -10}}}';

// ---- parseStatus: ready ----
let s = M.parseStatus(FULL, 0);
eq(s.state, "ready", "full status is ready");
eq(s.name, "WH-1000XM5", "name");
eq(s.battery, { percent: 84, charging: false }, "battery");
eq(s.ncasm, { mode: "ambient", level: 15, voice: true }, "noise control");
eq(s.eq.preset, "bright", "eq preset");
eq(s.eq.bands.map(b => b.name), ["clear-bass", "400", "1k", "2.5k", "6.3k", "16k"], "bands keep the headset order (400 is not moved to the front)");
eq(s.eq.bands.map(b => b.db), [3, 0, -1, 2, 1, -10], "band levels");

s = M.parseStatus('{"name": "WH", "battery": {"percent": 40, "charging": "charging"}, "ncasm": null, "eq": null}', 0);
eq([s.state, s.battery.charging, s.ncasm, s.eq], ["ready", true, null, null], "charging; headsets without noise control or eq");
s = M.parseStatus('{"name": "WH", "battery": {"percent": 100, "charging": "charged"}, "ncasm": null, "eq": null}', 0);
eq(s.battery.charging, false, "'charged' is full, not charging");
s = M.parseStatus('{"name": "WH", "battery": null, "ncasm": null, "eq": null}', 0);
eq([s.state, s.battery], ["ready", null], "no battery reading");

// ---- parseStatus: bounds and hostile input ----
s = M.parseStatus('{"name": "' + "x".repeat(200) + '", "battery": {"percent": 900, "charging": "x"}, "ncasm": {"mode": "ambient", "level": 99, "voice": "yes"}, "eq": null}', 0);
eq(s.name.length, 60, "name is cut to 60 characters");
eq(s.battery.percent, 100, "percent is clamped to 100");
eq(s.ncasm, { mode: "ambient", level: 20, voice: false }, "level clamped to 20; voice must be a real true");
s = M.parseStatus('{"name": "a\\u0000b\\nc<img src=x>", "battery": null, "ncasm": {"mode": "evil", "level": 1, "voice": false}, "eq": null}', 0);
eq(s.name, "a b c<img src=x>", "control characters become spaces (markup is left for the PlainText sink)");
eq(s.ncasm, null, "an unknown noise mode is dropped");
s = M.parseStatus('{"name": "WH", "battery": null, "ncasm": null, "eq": {"preset": "../x", "levels": {"clear-bass": 99, "bad name": 1, "-x": 1, "1k": "abc", "2k": -99}}}', 0);
eq(s.eq.preset, "", "an unknown preset is dropped");
eq(s.eq.bands, [{ name: "clear-bass", db: 10 }, { name: "2k", db: -10 }], "bad band names and values skipped; levels clamped to -10..10");
let many = {}; for (let i = 0; i < 40; i++) many["b" + i] = 0;
eq(M.parseStatus(JSON.stringify({ name: "WH", battery: null, ncasm: null, eq: { preset: "off", levels: many } }), 0).eq.bands.length, 12, "at most 12 bands");
eq(M.parseStatus('{"name": "WH", "battery": null, "ncasm": null, "eq": {"preset": "off", "levels": {}}}', 0).eq, null, "no bands means no equalizer");

// ---- parseStatus: not ready ----
s = M.parseStatus('{"error": "no paired Sony headset found; pair it in Bluetooth settings first", "disconnected": true}', 1);
eq([s.state, s.reason], ["disconnected", "reported"], "no headset is disconnected");
eq(M.parseStatus('{"error": "x", "disconnected": false}', 1).state, "error", "other errors are errors");
eq(M.parseStatus('{"error": "another program is still talking to the headset; try again", "disconnected": false}', 1).state, "busy", "locked by another program is busy");
eq(M.parseStatus("", 127).state, "missing", "exit 127 means sonyeq is not installed");
eq(M.parseStatus('{"error": "sonyeq is not installed", "missing": true}', 127).state, "missing", "the wrapper's missing marker");
s = M.parseStatus("", 124);
eq([s.state, s.reason], ["error", "timeout"], "exit 124 is a timeout");
s = M.parseStatus("not json at all", 0);
eq([s.state, s.reason], ["error", "silent"], "garbage output is an error, not a crash");
eq(M.parseStatus("[1,2]", 0).state, "error", "a JSON array is not a status");
eq(M.parseStatus(undefined, 0).state, "error", "undefined output is an error");
s = M.parseStatus('{"error": "' + "e".repeat(500) + '", "disconnected": false}', 1);
eq(s.error.length, 200, "error text is cut to 200 characters");

// ---- errorMessage ----
eq(M.errorMessage('{"error": "ambient level 99 out of range", "disconnected": false}', ""), "ambient level 99 out of range", "error from the JSON on stdout");
eq(M.errorMessage("", "sonyeq: preset 0x14 is not offered by this headset\n"), "preset 0x14 is not offered by this headset", "error from stderr, prefix removed");
eq(M.errorMessage("not json", "boom"), "boom", "stdout that is not JSON falls back to stderr");
eq(M.errorMessage("", ""), "", "no message at all");

// ---- band labels ----
eq(["16k", "2.5k", "6.3k", "1k"].map(M.bandLabel), ["16 kHz", "2.5 kHz", "6.3 kHz", "1 kHz"], "kHz bands");
eq(M.bandLabel("400"), "400 Hz", "Hz band");
eq(M.bandLabel("clear-bass"), "clear-bass", "other names are left as they are");

// ---- bar ----
eq(M.barLabel(M.parseStatus(FULL, 0), true), "84%", "bar label is the battery percent");
eq(M.barLabel(M.parseStatus(FULL, 0), false), "", "no label when the setting is off");
eq(M.barLabel(M.parseStatus("", 127), true), "", "no label when not ready");
eq(M.noiseActive(M.parseStatus(FULL, 0)), true, "ambient counts as active");
eq(M.noiseActive(M.parseStatus(FULL.replace('"ambient"', '"off"'), 0)), false, "off is not active");
eq(M.noiseActive(M.parseStatus("", 127)), false, "not ready is not active");

// ---- quick toggle ----
eq(M.quickToggleTarget("nc", "nc"), "off", "on -> off");
eq(M.quickToggleTarget("ambient", "nc"), "off", "ambient -> off");
eq(M.quickToggleTarget("off", "ambient"), "ambient", "off -> the mode used last");
eq(M.quickToggleTarget("off", "off"), "nc", "off with nothing remembered -> nc");
eq(M.quickToggleTarget("off", "weird"), "nc", "off with a bad memory -> nc");
eq(M.rememberMode("nc", "ambient"), "ambient", "remembers ambient");
eq(M.rememberMode("ambient", "off"), "ambient", "off is not remembered");

// ---- low battery ----
eq(M.lowBattery({ percent: 15, charging: false }, 15, false), { notify: true, alerted: true }, "notifies at the threshold");
eq(M.lowBattery({ percent: 10, charging: false }, 15, true), { notify: false, alerted: true }, "only once");
eq(M.lowBattery({ percent: 17, charging: false }, 15, true), { notify: false, alerted: true }, "hysteresis: still alerted just above the threshold");
eq(M.lowBattery({ percent: 21, charging: false }, 15, true), { notify: false, alerted: false }, "re-arms after threshold + 5");
eq(M.lowBattery({ percent: 5, charging: true }, 15, false), { notify: false, alerted: false }, "never while charging");
eq(M.lowBattery({ percent: 5, charging: true }, 15, true), { notify: false, alerted: false }, "charging re-arms");
eq(M.lowBattery({ percent: 5, charging: false }, 0, false), { notify: false, alerted: false }, "threshold 0 is off");
eq(M.lowBattery(null, 15, true), { notify: false, alerted: true }, "no reading keeps the state (no repeat after a reconnect)");

// ---- commands ----
eq(M.ancArgs("nc", null, null), ["--json", "anc", "nc"], "anc nc");
eq(M.ancArgs("ambient", 15, true), ["--json", "anc", "ambient", "--level", "15", "--voice", "on"], "anc ambient with level and voice");
eq(M.ancArgs(null, 99, null), ["--json", "anc", "--level", "20"], "level only, clamped");
eq(M.ancArgs(null, 0, null), ["--json", "anc", "--level", "1"], "level clamped to 1");
eq(M.ancArgs(null, null, false), ["--json", "anc", "--voice", "off"], "voice off");
eq(M.ancArgs("--evil", null, null), null, "a mode that is not in the list is refused");
eq(M.ancArgs(null, "abc", null), null, "a level that is not a number is refused");
eq(M.presetArgs("bass"), ["preset", "bass"], "preset");
eq(M.presetArgs("custom2"), ["preset", "custom2"], "custom preset");
eq(M.presetArgs("--help"), null, "a preset that is not in the list is refused");
eq(M.bandArgs("clear-bass", 5), ["set", "clear-bass=5"], "band");
eq(M.bandArgs("16k", -2), ["set", "16k=-2"], "negative band level");
eq(M.bandArgs("2.5k", 99), ["set", "2.5k=10"], "band level clamped");
eq(M.bandArgs("-x", 1), null, "a band name that looks like an option is refused");
eq(M.bandArgs("a b", 1), null, "a band name with a space is refused");
eq(M.bandArgs("1k", "abc"), null, "a level that is not a number is refused");
eq(M.PRESETS.every(p => M.presetArgs(p) !== null) && M.MODES.every(m => M.ancArgs(m, null, null) !== null), true, "every known preset and mode builds a command");

// ---- keyboard cursor ----
eq(M.cursorRows(true, true, true), ["mode", "level", "voice", "preset", "eq"], "every control, top to bottom");
eq(M.cursorRows(true, false, true), ["mode", "preset", "eq"], "level and voice only in ambient sound");
eq(M.cursorRows(false, true, false), [], "a headset without noise control or eq has no rows");
eq(M.stepRow(["mode", "preset"], "", 1), "mode", "the first press selects the first row");
eq([M.stepRow(["mode", "preset"], "mode", -1), M.stepRow(["mode", "preset"], "preset", 1)], ["mode", "preset"], "the cursor stops at both ends");
eq(M.stepRow([], "mode", 1), "", "no rows, no cursor");
eq([M.stepMode("nc", 1), M.stepMode("ambient", 1), M.stepMode("off", 1), M.stepMode("nc", -1)], ["ambient", "off", "off", "nc"], "Left and Right step the noise mode");

// ---- settings and notifications ----
eq(M.clampSetting("45", 10, 600, 60), 45, "setting from a string");
eq(M.clampSetting(5, 10, 600, 60), 10, "setting below the minimum");
eq(M.clampSetting("", 10, 600, 60), 60, "empty setting uses the default");
eq(M.clampSetting("abc", 10, 600, 60), 60, "garbage setting uses the default");
eq(M.clampSetting(0, 0, 50, 15), 0, "zero is allowed where the range includes it");
eq(M.escapeMarkup("<b>x</b> & y"), "&lt;b&gt;x&lt;/b&gt; &amp; y", "markup is escaped for notifications");
eq(M.notifyCommand("Sony", "-rf <x>", true), ["notify-send", "-u", "critical", "--", "Sony", "-rf &lt;x&gt;"], "notify command, text after --");

console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
