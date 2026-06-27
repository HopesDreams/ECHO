import QtQuick
import "qrc:/dialogWindowItem"
import "qrc:/pages"

Rectangle {
    id: alter
    property string alterLabelText
    property int alterLabelSize
    property int alterRadius
    property string alterBackgroundColor
    property int alterAnimationTime
    property int alterPauseTime
    property string alterLabelColor
    x: parent.width / 2 - width / 2
    y: parent.height - height
    width: alterLabelText.length * alterLabelSize + alterLabelSize * 2
    height: alterLabelSize * 2
    radius: alterRadius
    color: alterBackgroundColor
    opacity: 0
    SequentialAnimation {
        id: alterParallelAnimation
        ParallelAnimation {
            NumberAnimation {
                target: alter
                property: "opacity"
                to: 1
                duration: alter.alterAnimationTime
            }
            NumberAnimation {
                target: alter
                property: "y"
                to: alter.parent.height - alter.height * 3
                duration: alter.alterAnimationTime
            }
        }
        PauseAnimation {
            duration: alterLabelText.length * alter.alterPauseTime
        }
        NumberAnimation {
            target: alter
            property: "opacity"
            to: 0
            duration: alter.alterAnimationTime
        }
    }
    Text {
        id: alterLabel
        anchors.centerIn: alter
        text: alter.alterLabelText
        color: alter.alterLabelColor
        font.pixelSize: alter.alterLabelSize
    }
    Component.onCompleted: {
        alterParallelAnimation.start();
    }
    Timer {
        id: alterCloseTimer
        interval: alter.alterAnimationTime * 2 + alterLabelText.length * alter.alterPauseTime
        repeat: false
        running: true
        onTriggered: {
            alter.destroy();
        }
    }
}
