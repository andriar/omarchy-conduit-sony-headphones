import QtQuick
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "Glyphs.js" as Glyphs

// The bar icon of a Conduit widget, drawn in dots instead of an icon-font glyph. `icon` is a key of
// Glyphs.BAR_ICONS (6 x 6, painted at a 2 px pitch so it is 12 px, the bar's icon size). Each state of a
// widget is its own icon (shield-off, shield-on), so a change is shown by the dots morphing, not by a colour:
// the mark always uses the bar's foreground. Hover, press, tooltip and the click handling are BarIconButton's.
BarIconButton {
  id: root

  property string icon: "dot"
  readonly property var iconPattern: Glyphs.BAR_ICONS[icon] || Glyphs.BAR_ICONS["dot"]

  useActiveColor: false
  iconComponent: Component {
    ConduitDotMatrix {
      pattern: root.iconPattern
      pitch: 2
      dotSize: 2
      unlit: "transparent"
      lit: root.foreground
    }
  }
}
