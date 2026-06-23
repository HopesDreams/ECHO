import QtQuick
import "qrc:/dialogWindowItem"
import "qrc:/pages"

Text {
    id: linkItem
    property string labelText
    property string labelColor
    property int labelSize
    property int animationTime
    function linkItemClick() {}
    text: labelText
    color: labelColor
    font.pixelSize: labelSize
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    opacity: .7
    NumberAnimation {
        id: linkItemParallelAnimation
        target: linkItem
        property: "opacity"
        to: 1
        duration: animationTime
    }
    NumberAnimation {
        id: linkItemParallelAnimationReverse
        target: linkItem
        property: "opacity"
        to: .7
        duration: animationTime
    }
    MouseArea {
        id: linkItemMouseArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: {
            linkItemParallelAnimationReverse.stop();
            linkItemParallelAnimation.start();
        }
        onExited: {
            linkItemParallelAnimation.stop();
            linkItemParallelAnimationReverse.start();
        }
        onClicked: linkItemClick()
    }
}