import QtQuick
import qs.Commons
import qs.Commons as Commons

// One line of a form on its group's surface: a dim label at the left, a bare field that fills the rest.
// The keyboard ring is drawn by the surface, around the whole line. Children sit at the right end (a second,
// short field). Use `field` for forceActiveFocus() and `text`.
Item {
  id: root

  property string label: ""
  property bool first: true
  property bool last: true
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  // Set it when a child has the focus, so the ring covers that too.
  property bool childFocus: false
  property alias field: input
  property alias text: input.text
  property alias placeholderText: input.placeholderText
  property alias password: input.password
  property alias maximumLength: input.maximumLength
  property alias inputMethodHints: input.inputMethodHints
  default property alias trailing: tail.data

  signal accepted()
  signal escaped()

  implicitHeight: Style.space(37)

  ConduitSurface {
    anchors.fill: parent
    first: root.first
    last: root.last
    selected: input.activeFocus || root.childFocus
    foreground: root.foreground
  }
  Text {
    id: caption
    x: Style.space(12)
    width: Style.space(84)
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    elide: Text.ElideRight
    text: root.label
    color: Qt.tint(Commons.Color.background, Qt.alpha(root.foreground, 0.65))
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
  }
  ConduitField {
    id: input
    bare: true
    anchors.left: caption.right
    anchors.leftMargin: Style.space(9)
    anchors.right: tail.left
    anchors.rightMargin: Style.space(3)
    height: parent.height
    enabled: root.enabled
    horizontalPadding: 0
    foreground: root.foreground
    font.family: root.fontFamily
    font.pixelSize: Style.font.subtitle
    Accessible.name: root.label
    onAccepted: root.accepted()
    Keys.onEscapePressed: root.escaped()
  }
  Row {
    id: tail
    anchors.right: parent.right
    anchors.rightMargin: Style.space(9)
    height: parent.height
  }
}
