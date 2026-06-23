import QtQuick
import "qrc:/dialogWindowItem"
import "qrc:/pages"

Rectangle {
    id: buttonItem
    property int buttonItemRadius
    property string buttonItemBackgroundColor
    property int buttonItemAnimationTime
    property string buttonItemLabelText
    property string buttonItemLabelColor
    property int buttonItemLabelSize
    function buttonItemClick() {}
    radius: buttonItemRadius
    color: buttonItemBackgroundColor
    opacity: .7
    NumberAnimation {
        id: buttonItemParallelAnimation
        target: buttonItem
        property: "opacity"
        to: 1
        duration: buttonItem.buttonItemAnimationTime
    }
    NumberAnimation {
        id: buttonItemParallelAnimationReverse
        target: buttonItem
        property: "opacity"
        to: .7
        duration: buttonItem.buttonItemAnimationTime
    }
    Text {
        id: buttonItemLabel
        anchors.centerIn: buttonItem
        text: buttonItem.buttonItemLabelText
        color: buttonItem.buttonItemLabelColor
        font.bold: true
        font.pixelSize: buttonItem.buttonItemLabelSize
    }
    MouseArea {
        id: buttonItemMouseArea
        anchors.fill: buttonItem
        hoverEnabled: true
        onEntered: {
            buttonItemParallelAnimationReverse.stop();
            buttonItemParallelAnimation.start();
        }
        onExited: {
            buttonItemParallelAnimation.stop();
            buttonItemParallelAnimationReverse.start();
        }
        onClicked: buttonItemClick()
    }
}