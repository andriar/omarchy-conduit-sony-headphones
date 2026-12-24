.pragma library

// Pure logic for the Sony headphones widget: reading what `sonyeq --json status` prints,
// deciding what the bar and popup show, and building the sonyeq command lines.
// There is no QML in here, so tests/model.test.js can run it with node.
//
// Everything that comes from the headset or from sonyeq (the name, error text, band names)
// is untrusted. It is cleaned and bounded here, and the popup draws it as plain text.

var MODES = ["nc", "ambient", "off"]
var PRESETS = ["off", "bright", "excited", "mellow", "relaxed", "vocal", "treble", "bass", "speech", "custom", "custom1", "custom2"]
var MIN_LEVEL = 1
var MAX_LEVEL = 20
var MIN_DB = -10
var MAX_DB = 10
var MAX_BANDS = 12
var NAME_MAX = 60
var ERROR_MAX = 200
var BAND_NAME = /^[A-Za-z0-9][A-Za-z0-9._-]{0,15}$/

function clampInt(value, lo, hi) {
  var n = Math.round(Number(value))
  if (!isFinite(n)) return lo
  return Math.max(lo, Math.min(hi, n))
}

// A widget setting as a whole number inside [lo, hi]; anything else gives the default.
function clampSetting(value, lo, hi, fallback) {
  var n = Number(value)
  if (value === "" || value === null || value === undefined || !isFinite(n)) return fallback
  return Math.max(lo, Math.min(hi, Math.round(n)))
}

// One line of printable text, at most `max` characters.
function cleanText(x, max) {
  if (x === undefined || x === null) return ""
  return String(x).replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim().substring(0, max)
}

function escapeMarkup(x) {
  return String(x).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

// The notify-send command line. "--" stops a text that starts with "-" being read as an option.
function notifyCommand(summary, body, critical) {
  var cmd = ["notify-send"]
  if (critical) cmd.push("-u", "critical")
  cmd.push("--", escapeMarkup(summary), escapeMarkup(body))
  return cmd
}

// ---- reading the status ----------------------------------------------------

// JavaScript puts integer-like keys such as "400" before the others when it reads an object,
// which would move the 400 Hz band in front of "clear-bass". The order the headset reports is
// the order in the text, so the equalizer bands are read from the text.
function orderedLevels(raw, levels) {
  var names = []
  var block = /"levels"\s*:\s*\{([^{}]*)\}/.exec(raw)
  if (block) {
    var re = /"((?:[^"\\]|\\.)*)"\s*:/g
    var m
    while ((m = re.exec(block[1])) !== null) {
      try { names.push(JSON.parse('"' + m[1] + '"')) } catch (e) { /* skip a name that is not valid JSON */ }
    }
  }
  var keys = Object.keys(levels)
  // Only trust the text order when it names exactly the keys that were parsed.
  if (names.length !== keys.length || names.some(function(n) { return !Object.prototype.hasOwnProperty.call(levels, n) })) {
    names = keys
  }
  return names
}

function parseEq(raw, eq) {
  if (!eq || typeof eq !== "object" || !eq.levels || typeof eq.levels !== "object") return null
  var bands = []
  var names = orderedLevels(raw, eq.levels)
  for (var i = 0; i < names.length && bands.length < MAX_BANDS; i++) {
    if (!BAND_NAME.test(names[i])) continue
    var db = Number(eq.levels[names[i]])
    if (!isFinite(db)) continue
    bands.push({ name: names[i], db: clampInt(db, MIN_DB, MAX_DB) })
  }
  if (bands.length === 0) return null
  var preset = String(eq.preset === undefined || eq.preset === null ? "" : eq.preset)
  return { preset: PRESETS.indexOf(preset) >= 0 ? preset : "", bands: bands }
}

// text: what `sonyeq --json status` printed. exitCode: how it ended (124 = timed out, 127 = not found).
//
// state:
//   "ready"         the headset answered; name, battery, ncasm and eq are filled in (any may be null)
//   "disconnected"  no paired headset, or it is off or out of range
//   "busy"          another program holds the headset right now; try again soon
//   "missing"       sonyeq is not installed
//   "error"         anything else; `reason` is "timeout", "silent" (no usable output) or "reported"
//                   (then `error` holds sonyeq's own message)
function parseStatus(text, exitCode) {
  var out = { state: "error", reason: "silent", error: "", name: "", battery: null, ncasm: null, eq: null }
  var raw = String(text === undefined || text === null ? "" : text).trim()
  var j = null
  if (raw !== "") {
    try { j = JSON.parse(raw) } catch (e) { j = null }
  }
  if (exitCode === 127 || (j && typeof j === "object" && j.missing === true)) {
    out.state = "missing"
    return out
  }
  if (j === null || typeof j !== "object" || Array.isArray(j)) {
    out.reason = exitCode === 124 ? "timeout" : "silent"
    return out
  }
  if (j.error !== undefined) {
    out.reason = "reported"
    out.error = cleanText(j.error, ERROR_MAX)
    if (/another program is still talking/i.test(out.error)) out.state = "busy"
    else out.state = j.disconnected === true ? "disconnected" : "error"
    return out
  }

  out.state = "ready"
  out.reason = ""
  out.name = cleanText(j.name, NAME_MAX)
  if (j.battery && typeof j.battery === "object" && isFinite(Number(j.battery.percent))) {
    out.battery = { percent: clampInt(j.battery.percent, 0, 100), charging: j.battery.charging === "charging" }
  }
  if (j.ncasm && typeof j.ncasm === "object" && MODES.indexOf(j.ncasm.mode) >= 0) {
    out.ncasm = {
      mode: j.ncasm.mode,
      level: clampInt(j.ncasm.level, MIN_LEVEL, MAX_LEVEL),
      voice: j.ncasm.voice === true
    }
  }
  out.eq = parseEq(raw, j.eq)
  return out
}

// The message from a failed action. `anc` reports a JSON error on stdout; `preset` and `set`
// print "sonyeq: <message>" on stderr.
function errorMessage(stdout, stderr) {
  var raw = String(stdout === undefined || stdout === null ? "" : stdout).trim()
  if (raw !== "") {
    try {
      var j = JSON.parse(raw)
      if (j && typeof j === "object" && j.error !== undefined) return cleanText(j.error, ERROR_MAX)
    } catch (e) { /* not JSON, fall through to stderr */ }
  }
  return cleanText(String(stderr === undefined || stderr === null ? "" : stderr).replace(/^\s*sonyeq:\s*/, ""), ERROR_MAX)
}

// "2.5k" -> "2.5 kHz", "400" -> "400 Hz". "clear-bass" and anything unknown are left to the caller.
function bandLabel(name) {
  var k = /^(\d+(?:\.\d+)?)k$/.exec(name)
  if (k) return k[1] + " kHz"
  if (/^\d+$/.test(name)) return name + " Hz"
  return name
}

// ---- what the bar shows ----------------------------------------------------

function barLabel(status, showBattery) {
  if (!showBattery || !status || status.state !== "ready" || !status.battery) return ""
  return status.battery.percent + "%"
}

// Accent colour on the bar icon when noise cancelling or ambient sound is on.
function noiseActive(status) {
  return !!status && status.state === "ready" && !!status.ncasm && status.ncasm.mode !== "off"
}

// Tap the icon to switch noise control off, and again to go back to the mode used last.
function quickToggleTarget(mode, last) {
  if (mode !== "off") return "off"
  return last === "nc" || last === "ambient" ? last : "nc"
}

function rememberMode(last, mode) {
  return mode === "nc" || mode === "ambient" ? mode : last
}

// One notification when the battery drops to the threshold, then none until it has charged
// past threshold + 5 (or is charging). threshold 0 turns it off. Returns { notify, alerted }.
function lowBattery(battery, threshold, alerted) {
  if (threshold <= 0) return { notify: false, alerted: false }
  if (!battery) return { notify: false, alerted: alerted }
  if (battery.charging) return { notify: false, alerted: false }
  if (battery.percent <= threshold) return { notify: !alerted, alerted: true }
  if (battery.percent > threshold + 5) return { notify: false, alerted: false }
  return { notify: false, alerted: alerted }
}

// ---- keyboard cursor --------------------------------------------------------

// The controls the arrow keys move through, top to bottom: only what is on screen.
function cursorRows(hasNoise, ambient, hasEq) {
  var rows = []
  if (hasNoise) rows.push("mode")
  if (hasNoise && ambient) rows.push("level", "voice")
  if (hasEq) rows.push("preset", "eq")
  return rows
}

// The row `dy` steps from `current`, stopping at both ends. Without a current row, the first.
function stepRow(rows, current, dy) {
  if (!rows.length) return ""
  var i = rows.indexOf(current)
  return rows[i < 0 ? 0 : Math.max(0, Math.min(rows.length - 1, i + dy))]
}

// The noise mode `dx` steps from `mode` in the order the selector shows, stopping at both ends.
function stepMode(mode, dx) {
  var i = MODES.indexOf(mode)
  return MODES[i < 0 ? 0 : Math.max(0, Math.min(MODES.length - 1, i + dx))]
}

// ---- sonyeq command lines (null when an argument is not valid) --------------

function ancArgs(mode, level, voice) {
  var a = ["--json", "anc"]
  if (mode !== null && mode !== undefined) {
    if (MODES.indexOf(mode) < 0) return null
    a.push(mode)
  }
  if (level !== null && level !== undefined) {
    if (!isFinite(Number(level))) return null
    a.push("--level", String(clampInt(level, MIN_LEVEL, MAX_LEVEL)))
  }
  if (voice !== null && voice !== undefined) a.push("--voice", voice ? "on" : "off")
  return a
}

function presetArgs(name) {
  return PRESETS.indexOf(name) >= 0 ? ["preset", name] : null
}

function bandArgs(name, db) {
  if (!BAND_NAME.test(String(name)) || !isFinite(Number(db))) return null
  return ["set", name + "=" + clampInt(db, MIN_DB, MAX_DB)]
}
