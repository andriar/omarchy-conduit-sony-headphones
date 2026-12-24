import QtQuick
import qs.Commons
import qs.Commons as Commons

// The short muted title above a group of rows or fields.
Text {
  id: root
  property color foreground: Commons.Color.foreground

  textFormat: Text.PlainText
  color: Qt.darker(foreground, 1.55)
  font.family: Style.font.family
  font.pixelSize: Style.font.bodySmall
  height: implicitHeight + Style.space(6)
  verticalAlignment: Text.AlignTop
}
