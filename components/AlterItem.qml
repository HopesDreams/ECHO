import QtQuick

Rectangle {
    id: alterItem
    property int alterItemAnimationTime
    property int alterItemLabelSize
    property int alterItemPauseTime
    property int alterItemRadius
    property string alterItemBackgroundColor
    property string alterItemLabelColor
    property string alterItemLabelText
    x: parent.width / 2 - width / 2
    y: parent.height - height
    width: alterItemLabelText.length * alterItemLabelSize + alterItemLabelSize * 2
    height: alterItemLabelSize * 2
    radius: alterItemRadius
    color: alterItemBackgroundColor
    opacity: 0
    SequentialAnimation {
        id: alterItemParallelAnimation
        ParallelAnimation {
            NumberAnimation {
                target: alterItem
                property: "opacity"
                to: 1
                duration: alterItem.alterItemAnimationTime
            }
            NumberAnimation {
                target: alterItem
                property: "y"
                to: alterItem.parent.height - alterItem.height * 3
                duration: alterItem.alterItemAnimationTime
            }
        }
        PauseAnimation {
            duration: alterItemLabelText.length * alterItem.alterItemPauseTime
        }
        NumberAnimation {
            target: alterItem
            property: "opacity"
            to: 0
            duration: alterItem.alterItemAnimationTime
        }
    }
    Text {
        id: alterItemLabel
        anchors.centerIn: alterItem
        text: alterItem.alterItemLabelText
        color: alterItem.alterItemLabelColor
        font.pixelSize: alterItem.alterItemLabelSize
    }
    Component.onCompleted: {
        alterItemParallelAnimation.start();
    }
    Timer {
        id: alterItemCloseTimer
        interval: alterItem.alterItemAnimationTime * 2 + alterItemLabelText.length * alterItem.alterItemPauseTime
        repeat: false
        running: true
        onTriggered: {
            alterItem.destroy();
        }
    }
}