import QtQuick
import qs.Commons
import qs.Commons as Commons

// Pick one of two to four options. A pill-shaped track (ink 6 %) holds the options; the selected one
// sits on a pill of ink 20 % that slides over in 140 ms. No outlines. A long label widens its own cell.
// options: [{ value: "x", label: "Text" }, ...]. Left and Right move the selection while it has focus.
Item {
  id: root

  property var options: []
  property var value: ""
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family

  signal changed(var value)

  readonly property int selectedIndex: {
    for (var i = 0; i < options.length; i++) if (options[i].value === value) return i
    return -1
  }
  readonly property real inset: Style.space(3)

  implicitHeight: Style.space(36)
  implicitWidth: row.implicitWidth + 2 * inset
  activeFocusOnTab: enabled
  opacity: enabled ? 1 : 0.45
  Accessible.role: Accessible.RadioButton

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.06)
  }

  Rectangle {
    id: pill
    readonly property Item cell: root.selectedIndex >= 0 ? repeater.itemAt(root.selectedIndex) : null
    visible: cell !== null
    y: root.inset
    height: root.height - 2 * root.inset
    x: cell ? row.x + cell.x : 0
    width: cell ? cell.width : 0
    radius: height / 2
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.20)
    Behavior on x { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
    Behavior on width { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
  }

  Row {
    id: row
    x: root.inset
    height: parent.height

    Repeater {
      id: repeater
      model: root.options
      delegate: Item {
        id: cell
        required property int index
        required property var modelData
        readonly property bool selected: index === root.selectedIndex
        width: label.implicitWidth + Style.space(32)
        height: row.height

        Text {
          id: label
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: cell.modelData.label
          color: (cell.selected || area.containsMouse) ? root.foreground : Qt.darker(root.foreground, 1.55)
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: cell.selected
        }

        MouseArea {
          id: area
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: { root.forceActiveFocus(); if (!cell.selected) root.changed(cell.modelData.value) }
        }
      }
    }
  }

  // Keyboard focus: a 2 px ring around the whole control.
  Rectangle {
    visible: root.activeFocus
    anchors.fill: parent
    anchors.margins: -Style.space(2)
    radius: height / 2
    color: "transparent"
    border.width: 2
    border.color: root.foreground
  }

  Keys.onPressed: function(e) {
    var rtl = Commons.I18n.rightToLeft
    var d = 0
    if (e.key === Qt.Key_Right) d = rtl ? -1 : 1
    else if (e.key === Qt.Key_Left) d = rtl ? 1 : -1
    else return
    var j = selectedIndex + d
    if (j >= 0 && j < options.length) root.changed(options[j].value)
    e.accepted = true
  }
}
