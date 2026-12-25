import QtQuick
import qs.Commons
import qs.Commons as Commons

// The short muted title above a group of rows or fields.
Text {
  id: root
  property color foreground: Commons.Color.foreground

  textFormat: Text.PlainText
  color: Qt.tint(Commons.Color.background, Qt.alpha(foreground, 0.65))
  font.family: Style.font.family
  font.pixelSize: Style.font.body
  height: implicitHeight + Style.space(6)
  verticalAlignment: Text.AlignTop
}
