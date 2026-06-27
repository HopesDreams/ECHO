import QtQuick
import QtQuick.Controls
import "qrc:/dialogWindowItem"
import "qrc:/pages"

Rectangle {
    id: sliderItem
    property int sliderItemRadius
    property string sliderItemBackgroundColor
    property int sliderItemFrom
    property int sliderItemTo
    property int sliderItemValue
    property int sliderItemStepSize
    property string sliderItemColor
    property string sliderItemHandleColor
    property string sliderItemLabelText
    property string sliderItemLabelColor
    property int sliderItemLabelSize
    property string sliderItemValueUnit
    radius: sliderItemRadius
    color: sliderItemBackgroundColor
    Slider {
        id: sliderBody
        anchors {
            top: sliderItem.top
            left: sliderItem.left
            right: sliderItem.right
        }
        height: sliderItem.height / 2
        from: sliderItem.sliderItemFrom
        to: sliderItem.sliderItemTo
        value: sliderItem.sliderItemValue
        stepSize: sliderItem.sliderItemStepSize
        background: null
        Rectangle {
            y: sliderBody.height / 3
            width: sliderBody.width
            height: sliderBody.height / 3
            radius: sliderItem.sliderItemRadius
            color: sliderItem.sliderItemColor
        }
        handle: null
        Rectangle {
            x: (sliderBody.width - width) / (sliderBody.to - sliderBody.from) * (sliderBody.value - sliderBody.from)
            width: sliderItem.sliderItemLabelSize
            height: sliderItem.sliderItemLabelSize
            radius: sliderItem.sliderItemRadius
            color: sliderItem.sliderItemHandleColor
        }
    }
    Text {
        id: sliderItemLabel
        anchors {
            top: sliderBody.bottom
            left: sliderItem.left
            bottom: sliderItem.bottom
        }
        height: sliderItem.height / 2
        text: sliderItem.sliderItemLabelText
        color: sliderItem.sliderItemLabelColor
        font.pixelSize: sliderItem.sliderItemLabelSize
    }
    Text {
        id: sliderItemValue
        anchors {
            top: sliderBody.bottom
            right: sliderItem.right
            bottom: sliderItem.bottom
        }
        height: sliderItem.height / 2
        text: sliderBody.value + sliderItemValueUnit
        color: sliderItem.sliderItemLabelColor
        font.pixelSize: sliderItem.sliderItemLabelSize
    }
    property Slider sliderBody: sliderBody
}