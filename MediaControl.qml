import QtQuick
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Round transport button. `primary` draws the filled accent disc used for
// play/pause; the others are quiet glyphs that pick up a soft disc on hover.
Item {
  id: root

  property string iconText: ""
  property string tooltipText: ""
  property bool primary: false
  // A toggle that is on (shuffle, repeat): drawn in the accent color with a dot.
  property bool active: false
  property real diameter: Style.space(primary ? 42 : 32)
  property real iconSize: primary ? Style.font.iconLarge : Style.font.icon * 1.15
  property color foreground: Commons.Color.popups.text
  property color accent: Commons.Color.accent

  signal clicked()

  implicitWidth: diameter
  implicitHeight: diameter
  activeFocusOnTab: true
  opacity: enabled ? 1.0 : 0.35

  Keys.onReturnPressed: if (enabled) root.clicked()
  Keys.onEnterPressed: if (enabled) root.clicked()
  Keys.onSpacePressed: if (enabled) root.clicked()

  readonly property bool hot: mouse.containsMouse || activeFocus

  Rectangle {
    id: disc
    anchors.fill: parent
    radius: width / 2
    color: root.primary
      ? (mouse.pressed ? Qt.darker(root.accent, 1.15) : root.hot ? Qt.lighter(root.accent, 1.12) : root.accent)
      : (mouse.pressed ? Style.pressedFillFor(root.foreground, root.accent)
         : root.hot ? Style.hoverFillFor(root.foreground, root.accent)
         : "transparent")
    border.width: root.activeFocus ? Math.max(1, Style.space(2)) : 0
    border.color: root.primary ? root.foreground : root.accent
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
  }

  Text {
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: root.iconText
    color: root.primary ? Commons.Color.popups.background : root.active ? root.accent : root.foreground
    font.family: Style.font.family
    font.pixelSize: root.iconSize
  }

  Rectangle {
    visible: root.active && !root.primary
    width: Style.space(4)
    height: width
    radius: width / 2
    color: root.accent
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Style.space(2)
  }

  scale: mouse.pressed ? 0.94 : 1
  Behavior on scale {
    NumberAnimation { duration: Style.duration(160); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: if (root.enabled) root.clicked()
  }

  PanelToolTip {
    visible: root.tooltipText !== "" && mouse.containsMouse
    text: root.tooltipText
  }
}
