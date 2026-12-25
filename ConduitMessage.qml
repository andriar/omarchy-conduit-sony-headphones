import QtQuick
import qs.Commons
import qs.Commons as Commons

// The one line below a list or a form: what failed (red mark, ink text) or what just happened (dim).
// `actionText` adds a text button at the right that emits `action()`. Hidden while `text` is empty.
Item {
  id: root

  property string text: ""
  property bool error: false
  property string actionText: ""
  property color foreground: Commons.Color.foreground
  property color signal: Commons.Color.urgent
  property string fontFamily: Style.font.family

  signal action()

  visible: text !== ""
  implicitHeight: Math.max(actionText !== "" ? button.implicitHeight : Style.space(24), words.implicitHeight)
  onTextChanged: if (text !== "") fade.restart()
  NumberAnimation { id: fade; target: root; property: "opacity"; from: 0; to: 1; duration: Style.duration(160); easing.type: Easing.OutCubic }

  ConduitIcon {
    id: mark
    visible: root.error
    x: Style.space(3)
    y: words.lineCount > 1 ? 0 : (root.height - height) / 2
    name: "alert"
    color: root.signal
  }
  Text {
    id: words
    anchors.left: root.error ? mark.right : parent.left
    anchors.leftMargin: root.error ? Style.space(9) : Style.space(3)
    anchors.right: button.visible ? button.left : parent.right
    anchors.rightMargin: Style.space(9)
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    maximumLineCount: 5
    elide: Text.ElideRight
    text: root.text
    color: root.error ? root.foreground : Qt.tint(Commons.Color.background, Qt.alpha(root.foreground, 0.65))
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
    Accessible.role: Accessible.AlertMessage
  }
  ConduitButton {
    id: button
    visible: root.actionText !== ""
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    implicitHeight: Style.space(30)
    text: root.actionText
    foreground: root.foreground
    fontFamily: root.fontFamily
    onClicked: root.action()
  }
}
