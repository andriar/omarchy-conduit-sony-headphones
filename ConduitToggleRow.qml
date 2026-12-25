import QtQuick
import qs.Commons
import qs.Commons as Commons

// A setting row: title and one dim line of explanation on the left, a switch
// on the right. Set `width` where it is used. `surface` puts it on its group's surface, with `first` and
// `last` for the round corners; `selected` is the keyboard ring.
Item {
  id: root

  property string title: ""
  property string subtitle: ""
  property bool checked: false
  property bool surface: false
  property bool first: true
  property bool last: true
  property bool selected: false
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family

  signal toggled()

  readonly property color dim: Qt.tint(Commons.Color.background, Qt.alpha(foreground, 0.65))

  readonly property real inset: surface ? Style.space(12) : 0

  implicitHeight: Math.max(textColumn.implicitHeight, toggle.implicitHeight) + inset

  ConduitSurface {
    visible: root.surface
    anchors.fill: parent
    first: root.first
    last: root.last
    selected: root.selected
    foreground: root.foreground
  }

  Column {
    id: textColumn
    anchors.left: parent.left
    anchors.leftMargin: root.inset
    anchors.right: toggle.left
    anchors.rightMargin: Style.space(12)
    anchors.verticalCenter: parent.verticalCenter

    Text {
      textFormat: Text.PlainText
      width: parent.width
      wrapMode: Text.WordWrap
      text: root.title
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.subtitle
    }

    Text {
      visible: root.subtitle !== ""
      textFormat: Text.PlainText
      width: parent.width
      wrapMode: Text.WordWrap
      text: root.subtitle
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }
  }

  ConduitSwitch {
    id: toggle
    anchors.right: parent.right
    anchors.rightMargin: root.inset
    anchors.verticalCenter: parent.verticalCenter
    checked: root.checked
    foreground: root.foreground
    onToggled: root.toggled()
  }
}
