import QtQuick
import qs.Commons
import qs.Commons as Commons

// A list row: name and one muted line on the left, a switch on the right. Children are the row's
// extra actions; they show only while the row is hovered or `selected` by the keyboard. The row's
// text lines up with the view's edges; only the hover fill reaches 12 px past them.
Item {
  id: root

  property string title: ""
  property string detail: ""
  property bool checked: false
  property bool busy: false
  property bool selected: false
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  default property alias actions: extra.data

  signal clicked()
  signal toggled()

  readonly property bool hot: hover.hovered || selected

  implicitHeight: Style.space(48)

  HoverHandler { id: hover }

  Rectangle {
    anchors.fill: parent
    anchors.leftMargin: -Style.space(12)
    anchors.rightMargin: -Style.space(12)
    radius: Style.space(12)
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, root.hot ? 0.07 : 0)
    Behavior on color { ColorAnimation { duration: Style.duration(90) } }
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.clicked()
  }

  Column {
    anchors.left: parent.left
    anchors.right: controls.left
    anchors.rightMargin: Style.space(12)
    anchors.verticalCenter: parent.verticalCenter

    Text {
      textFormat: Text.PlainText
      width: parent.width
      elide: Text.ElideRight
      text: root.title
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      font.weight: Font.Medium
    }

    Text {
      textFormat: Text.PlainText
      width: parent.width
      elide: Text.ElideRight
      text: root.detail
      color: Qt.darker(root.foreground, 1.55)
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  Row {
    id: controls
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(6)

    Row {
      id: extra
      visible: root.hot
      anchors.verticalCenter: parent.verticalCenter
    }

    ConduitSwitch {
      anchors.verticalCenter: parent.verticalCenter
      checked: root.checked
      busy: root.busy
      foreground: root.foreground
      onToggled: root.toggled()
    }
  }
}
