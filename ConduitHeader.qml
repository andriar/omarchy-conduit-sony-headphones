import QtQuick
import qs.Commons
import qs.Commons as Commons

// The top line of a view: a title, a short status beside it, and icon buttons at the right (children).
// `backText` turns it into the header of a drill-down: a back button with that tooltip, emitting `back()`.
// A long title is cut, the status never is.
Item {
  id: root

  property string title: ""
  property string status: ""
  property string backText: ""
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  default property alias buttons: tools.data

  signal back()

  implicitHeight: Style.space(33)

  ConduitIconButton {
    id: backButton
    visible: root.backText !== ""
    anchors.verticalCenter: parent.verticalCenter
    icon: "back"
    tooltipText: root.backText
    foreground: root.foreground
    fontFamily: root.fontFamily
    onClicked: root.back()
  }
  Text {
    id: name
    x: backButton.visible ? backButton.width + Style.space(3) : Style.space(3)
    anchors.verticalCenter: parent.verticalCenter
    width: Math.min(implicitWidth, tools.x - x - Style.space(6) - (root.status !== "" ? beside.implicitWidth + Style.space(9) : 0))
    textFormat: Text.PlainText
    elide: Text.ElideRight
    text: root.title
    color: root.foreground
    font.family: root.fontFamily
    font.pixelSize: Math.round(Style.font.title * 1.2)
    font.weight: Font.DemiBold
  }
  Text {
    id: beside
    anchors.left: name.right
    anchors.leftMargin: Style.space(9)
    anchors.baseline: name.baseline
    textFormat: Text.PlainText
    text: root.status
    color: Qt.tint(Commons.Color.background, Qt.alpha(root.foreground, 0.65))
    font.family: root.fontFamily
    font.pixelSize: Style.font.subtitle
  }
  Row {
    id: tools
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
  }
}
