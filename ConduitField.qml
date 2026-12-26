import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Single-line input of the Conduit Dot design: a soft filled field, no outline. A 1 px ink ring
// appears only while it has the keyboard focus. Same API as the shell's TextField.
TextField {
  id: root

  property real radius: Style.space(12)
  // No fill and no ring of its own, for a field on a ConduitSurface (see ConduitFieldRow).
  property bool bare: false

  accent: root.foreground
  horizontalPadding: Style.space(14)
  verticalPadding: Style.space(9)

  background: Rectangle {
    radius: root.radius
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b,
      root.bare ? 0 : root.activeFocus ? 0.12 : (root.hovered ? 0.10 : 0.07))
    border.width: root.activeFocus && !root.bare ? 1 : 0
    border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.7)
    Behavior on color { ColorAnimation { duration: Style.duration(90) } }
  }
}
