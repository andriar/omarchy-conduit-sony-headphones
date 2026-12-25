import QtQuick
import qs.Commons
import qs.Commons as Commons

// What a view shows instead of its list. kind: "loading" | "empty" | "error".
//   loading : the dashed ring of a connecting StatusLED, and `title`. Use it for the first read only.
//   empty   : a dim dot icon, `title`, and `hint` saying how to get the first item
//   error   : the same, with the tool's own message in the hint and a way to try again
// `actionText` adds a button that emits `action()`. Panels route Enter to `activate()` and set
// `actionFocused` once the keyboard is used, so the button is reachable without a mouse. `ambient` must only be true while the popup is open.
// `glyph` ("0", "!") draws a large dot numeral instead of the icon. `glyphColor` may be the signal red for a
// tool that cannot be reached; everything else stays ink.
Column {
  id: root

  property string kind: "empty"
  property string icon: "question"
  property string glyph: ""
  property color glyphColor: foreground
  property string title: ""
  property string hint: ""
  property string actionText: ""
  property bool ambient: false
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family

  property bool actionFocused: false

  signal action()

  readonly property bool actionable: visible && !loading && actionText !== ""
  function activate() { if (actionable) action() }

  readonly property bool loading: kind === "loading"
  readonly property color dim: Qt.tint(Commons.Color.background, Qt.alpha(foreground, 0.65))

  spacing: Style.space(10)
  topPadding: Style.space(20)
  bottomPadding: Style.space(20)

  Item {
    visible: root.loading || root.glyph === ""
    anchors.horizontalCenter: parent.horizontalCenter
    width: Style.space(32)
    height: width
    ConduitStatusLED {
      anchors.fill: parent
      visible: root.loading
      size: parent.width
      ink: root.foreground
      state_: "connecting"
      ambient: root.ambient && root.loading
    }
    ConduitDotIcon {
      anchors.centerIn: parent
      visible: !root.loading
      name: root.icon
      pitch: 3
      lit: root.dim
      unlit: "transparent"
    }
  }

  ConduitDotNumeral {
    visible: !root.loading && root.glyph !== ""
    anchors.horizontalCenter: parent.horizontalCenter
    slots: Math.max(1, root.glyph.length)
    pitch: Style.space(9)
    lit: root.glyphColor
    unlit: "transparent"
    text: root.glyph
    Accessible.ignored: true
  }

  Text {
    textFormat: Text.PlainText
    width: root.width
    leftPadding: Style.space(24)
    rightPadding: Style.space(24)
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.WordWrap
    text: root.title
    color: root.foreground
    font.family: root.fontFamily
    font.pixelSize: Style.font.subtitle
    font.weight: Font.Medium
  }

  Text {
    visible: !root.loading && root.hint !== ""
    textFormat: Text.PlainText
    width: root.width
    leftPadding: Style.space(24)
    rightPadding: Style.space(24)
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.WordWrap
    text: root.hint
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
  }

  ConduitButton {
    anchors.horizontalCenter: parent.horizontalCenter
    visible: !root.loading && root.actionText !== ""
    focused: root.actionFocused
    text: root.actionText
    foreground: root.foreground
    fontFamily: root.fontFamily
    onClicked: root.action()
  }
}
