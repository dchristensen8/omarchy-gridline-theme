import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: root

  required property QtObject bar
  property string label: ""
  property string valueText: ""
  property real value: 0
  property real minimum: 0
  property real maximum: 1
  property real step: 0.05
  property bool integer: false
  property int tickCount: 0
  property color accentColor: Commons.Color.accent

  signal valueEdited(real nextValue)
  signal valueCommitted(real nextValue)

  width: parent ? parent.width : Style.space(300)
  spacing: Style.space(2)

  function quantize(v) {
    var clamped = Util.clamp(v, root.minimum, root.maximum)
    if (root.integer) return Math.round(clamped)
    if (root.step > 0) {
      var steps = Math.round((clamped - root.minimum) / root.step)
      var snapped = root.minimum + steps * root.step
      return Util.clamp(Math.round(snapped * 10000) / 10000, root.minimum, root.maximum)
    }
    return clamped
  }

  Item {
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

    Text {
      id: readoutItem
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.valueText
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.bodySmall
      font.bold: slider.dragging
      color: slider.dragging ? root.accentColor : Commons.Color.popups.text
      opacity: slider.dragging ? 1.0 : 0.72
    }
  }

  PanelSlider {
    id: slider
    width: parent.width
    bar: root.bar
    minimum: root.minimum
    maximum: root.maximum
    step: root.step
    integer: root.integer
    tickCount: root.tickCount
    value: root.value
    fillColor: root.accentColor
    knobColor: Commons.Color.popups.text
    onMoved: function(v) {
      root.valueEdited(root.quantize(v))
    }
    onReleased: function(v) {
      root.valueCommitted(root.quantize(v))
    }
  }
}
