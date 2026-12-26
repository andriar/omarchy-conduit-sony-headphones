import QtQuick
import qs.Commons
import qs.Commons as Commons

// A list row on its group's surface (`first` and `last` round the corners): a name, a short status at the
// right (`value` in ink, `meta` dim), and a switch. `detail` adds a second line, `wrapDetail` shows all of it.
// `mark` draws something before the name: "alert" (red line icon) or a ConduitStatusLED state. Children are
// the row's extra actions: they replace the status while the row is hovered or `selected`, but not while it
// is `busy`. `below` is content that belongs to the row and shares its surface.
Item {
  id: root

  property string title: ""
  property string detail: ""
  property bool wrapDetail: false
  property string value: ""
  property string meta: ""
  property string mark: ""
  property bool checked: false
  property bool busy: false
  property bool selected: false
  property bool first: true
  property bool last: true
  property bool ambient: false
  property color foreground: Commons.Color.foreground
  property color signal: Commons.Color.urgent
  property string fontFamily: Style.font.family
  property Component below: null
  default property alias actions: extra.data

  signal clicked()
  signal toggled()

  readonly property bool hot: hover.hovered || selected
  readonly property bool acting: hot && !busy
  readonly property color dim: Qt.tint(Commons.Color.background, Qt.alpha(foreground, 0.65))

  implicitHeight: line.height + (extraBelow.item ? extraBelow.item.implicitHeight : 0)
  Accessible.role: Accessible.ListItem
  Accessible.name: title + (detail !== "" ? ", " + detail : "")

  HoverHandler { id: hover }
  ConduitSurface {
    anchors.fill: parent
    first: root.first
    last: root.last
    hot: root.hot
    selected: root.selected
    foreground: root.foreground
  }
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }

  Item {
    id: line
    width: parent.width
    height: root.detail === "" ? Style.space(33) : Math.max(Style.space(45), words.implicitHeight + Style.space(12))

    Item {
      id: sign
      visible: root.mark !== ""
      x: Style.space(12)
      width: visible ? Style.space(17) : 0
      height: Style.space(17)
      // Beside a wrapped text the mark stays with the name.
      y: root.wrapDetail ? words.y + Style.space(1) : (line.height - height) / 2

      ConduitIcon {
        anchors.centerIn: parent
        visible: root.mark === "alert"
        name: "alert"
        color: root.signal
      }
      ConduitStatusLED {
        anchors.centerIn: parent
        visible: root.mark !== "alert" && root.mark !== ""
        size: Style.space(15)
        ink: root.foreground
        signal: root.signal
        state_: visible ? root.mark : "down"
        ambient: root.ambient && visible
      }
    }

    Column {
      id: words
      anchors.left: sign.right
      anchors.leftMargin: sign.visible ? Style.space(12) : 0
      anchors.right: status.visible ? status.left : controls.left
      anchors.rightMargin: Style.space(9)
      anchors.verticalCenter: parent.verticalCenter

      Text {
        textFormat: Text.PlainText
        width: parent.width
        elide: Text.ElideRight
        text: root.title
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.subtitle
      }
      Text {
        visible: root.detail !== ""
        textFormat: Text.PlainText
        width: parent.width
        wrapMode: root.wrapDetail ? Text.Wrap : Text.NoWrap
        maximumLineCount: root.wrapDetail ? 4 : 1
        elide: Text.ElideRight
        text: root.detail
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }
    }

    Row {
      id: status
      visible: !(root.acting && extra.children.length > 0) && (root.value !== "" || root.meta !== "")
      anchors.right: controls.left
      anchors.rightMargin: Style.space(9)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(3)

      Text {
        id: valueText
        visible: root.value !== ""
        textFormat: Text.PlainText
        text: root.value
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.subtitle
      }
      Text {
        y: valueText.visible ? valueText.baselineOffset - baselineOffset : 0
        textFormat: Text.PlainText
        width: Math.min(implicitWidth, line.width * 0.5)
        elide: Text.ElideRight
        text: root.meta
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }
    }

    Row {
      id: controls
      anchors.right: parent.right
      anchors.rightMargin: Style.space(12)
      anchors.verticalCenter: parent.verticalCenter

      Row {
        id: extra
        // A wrapped text keeps room for the actions, so the row does not grow under the pointer.
        visible: root.acting || (root.wrapDetail && !root.busy)
        opacity: root.acting ? 1 : 0
        enabled: root.acting
        anchors.verticalCenter: parent.verticalCenter
      }
      Item { visible: extra.visible; width: Style.space(6); height: 1 }
      ConduitSwitch {
        anchors.verticalCenter: parent.verticalCenter
        checked: root.checked
        busy: root.busy
        foreground: root.foreground
        Accessible.name: root.title
        onToggled: root.toggled()
      }
    }
  }

  Loader {
    id: extraBelow
    y: line.height
    width: parent.width
    sourceComponent: root.below
  }
}
