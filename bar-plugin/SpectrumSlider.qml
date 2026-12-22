import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  required property QtObject bar
  property string label: "Hue Spectrum"
  property real hue: 186.1 // 0.0 to 360.0
  property color activeColor: "#00e5ff"
  property bool dragging: mouseArea.pressed

  signal hueEdited(real nextHue)
  signal hueCommitted(real nextHue)

  width: parent ? parent.width : Style.space(300)
  implicitHeight: mainCol.implicitHeight

  readonly property real knobSize: Math.max(16, Math.round(Style.spacing.controlHeight * 0.44))
  readonly property real trackHeight: Math.max(8, Math.round(Style.spacing.controlHeight * 0.22))
  readonly property bool mirrored: LayoutMirroring.enabled

  // Convert hue (0..360) to track fraction (0..1)
  readonly property real fraction: Math.max(0, Math.min(1, root.hue / 360.0))

  function trackFraction(frac) {
    return track.x + track.width * (root.mirrored ? (1.0 - frac) : frac)
  }

  function updateHueFromMouse(mouseX) {
    var clampedX = Util.clamp(mouseX - track.x, 0, track.width)
    var frac = track.width > 0 ? (clampedX / track.width) : 0
    if (root.mirrored) frac = 1.0 - frac
    var newHue = Util.clamp(Math.round(frac * 360.0 * 10) / 10, 0.0, 360.0)
    root.hueEdited(newHue)
  }

  function commitHueFromMouse(mouseX) {
    var clampedX = Util.clamp(mouseX - track.x, 0, track.width)
    var frac = track.width > 0 ? (clampedX / track.width) : 0
    if (root.mirrored) frac = 1.0 - frac
    var newHue = Util.clamp(Math.round(frac * 360.0 * 10) / 10, 0.0, 360.0)
    root.hueCommitted(newHue)
  }

  Column {
    id: mainCol
    width: parent.width
    spacing: Style.space(12)

    // Header: Label on Left, Readout on Right
    Item {
      id: labelRow
      width: parent.width
      height: Math.max(labelItem.implicitHeight, readoutItem.implicitHeight)

      Text {
        id: labelItem
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: root.label
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.bodySmall
        color: Commons.Color.popups.text
        opacity: 0.88
      }

      Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(8)

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(12)
          height: Style.space(12)
          radius: Style.space(6)
          color: root.activeColor
          border.width: 1
          border.color: "#ffffff"
        }

        Text {
          id: readoutItem
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: Math.round(root.hue) + "°"
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: root.dragging
          color: root.dragging ? root.activeColor : Commons.Color.popups.text
          opacity: root.dragging ? 1.0 : 0.82
        }
      }
    }

    // Track Container with generous breathing room
    Item {
      id: trackContainer
      width: parent.width
      height: Math.max(root.trackHeight, root.knobSize) + Style.space(10)

      // Spectrum Gradient Track
      Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.knobSize / 2
        anchors.rightMargin: root.knobSize / 2
        height: root.trackHeight
        radius: height / 2
        border.width: 1
        border.color: Util.alpha("#ffffff", 0.25)

        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.000; color: "#ff0000" } // Red 0°
          GradientStop { position: 0.167; color: "#ffff00" } // Yellow 60°
          GradientStop { position: 0.333; color: "#00ff00" } // Green 120°
          GradientStop { position: 0.500; color: "#00ffff" } // Cyan 180°
          GradientStop { position: 0.667; color: "#0000ff" } // Blue 240°
          GradientStop { position: 0.833; color: "#ff00ff" } // Magenta 300°
          GradientStop { position: 1.000; color: "#ff0000" } // Red 360°
        }
      }

      // Draggable Knob / Indicator
      BorderSurface {
        id: knob
        width: root.knobSize
        height: root.knobSize
        radius: root.knobSize / 2
        color: root.activeColor
        borderSpec: Border.flat("#ffffff", Math.max(2, Style.space(2)))
        anchors.verticalCenter: track.verticalCenter
        x: root.trackFraction(root.fraction) - width / 2
        scale: (mouseArea.containsMouse || root.dragging) ? 1.2 : 1.0

        Behavior on scale {
          NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
        }
      }

      // Interactive Drag Area
      MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton

        onPressed: function(mouse) {
          root.updateHueFromMouse(mouse.x)
        }

        onPositionChanged: function(mouse) {
          if (pressed) {
            root.updateHueFromMouse(mouse.x)
          }
        }

        onReleased: function(mouse) {
          root.commitHueFromMouse(mouse.x)
        }
      }
    }
  }
}
