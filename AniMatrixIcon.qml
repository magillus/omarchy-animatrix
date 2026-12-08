import QtQuick
import qs.Commons
import qs.Commons as Commons

// Diagonal dot-matrix glyph inspired by the ASUS ROG G14 AniMe Matrix lid.
Item {
  id: root

  property real iconSize: 16
  property color color: Commons.Color.foreground
  property bool active: true
  property bool busy: false

  implicitWidth: iconSize
  implicitHeight: iconSize
  width: iconSize
  height: iconSize

  // 4x4 upper-right triangular matrix of LED dots (10 dots total).
  readonly property var dots: [
    { c: 0, r: 0, bright: 1.0 }, { c: 1, r: 0, bright: 0.9 }, { c: 2, r: 0, bright: 1.0 }, { c: 3, r: 0, bright: 0.95 },
    { c: 1, r: 1, bright: 0.85 }, { c: 2, r: 1, bright: 1.0 }, { c: 3, r: 1, bright: 0.85 },
    { c: 2, r: 2, bright: 0.95 }, { c: 3, r: 2, bright: 1.0 },
    { c: 3, r: 3, bright: 0.9 }
  ]

  readonly property real pad: Math.max(1, Math.round(iconSize * 0.1))
  readonly property real usable: Math.max(4, iconSize - pad * 2)
  readonly property real cell: usable / 4
  readonly property real dotSize: Math.max(2, Math.round(cell * 0.68))

  // Subtle diagonal baseline evoking the G14 lid crease.
  Rectangle {
    visible: !root.active
    width: Math.round(root.iconSize * 1.1)
    height: Math.max(1.5, Math.round(root.iconSize * 0.1))
    radius: height / 2
    color: root.color
    opacity: 0.7
    anchors.centerIn: parent
    rotation: 45
    antialiasing: true
  }

  Repeater {
    model: root.dots

    Rectangle {
      required property var modelData
      required property int index

      width: root.dotSize
      height: root.dotSize
      radius: root.dotSize / 2
      x: root.pad + modelData.c * root.cell + (root.cell - root.dotSize) / 2
      y: root.pad + modelData.r * root.cell + (root.cell - root.dotSize) / 2
      color: root.color
      opacity: root.active ? modelData.bright : 0.35

      Behavior on opacity {
        NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic }
      }
    }
  }

  SequentialAnimation on opacity {
    running: root.busy && !Style.reduceMotion
    loops: Animation.Infinite
    alwaysRunToEnd: true
    NumberAnimation { from: 1.0; to: 0.45; duration: Style.duration(500); easing.type: Easing.InOutSine }
    NumberAnimation { from: 0.45; to: 1.0; duration: Style.duration(500); easing.type: Easing.InOutSine }
  }
}
