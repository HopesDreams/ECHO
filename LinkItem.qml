import QtQuick

Text {
    id: linkItem
    property string linkItemText
    property string linkItemColor
    property string linkItemHoverColor
    property int linkItemSize
    property int linkItemAnimationTime
    function linkItemClick() {}
    text: linkItemText
    color: linkItemColor
    font.pixelSize: linkItemSize
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    ParallelAnimation {
        id: linkItemParallelAnimation
        ColorAnimation {
            target: linkItem
            property: "color"
            to: linkItem.linkItemHoverColor
            duration: linkItem.linkItemAnimationTime
        }
    }
    ParallelAnimation {
        id: linkItemParallelAnimationReverse
        ColorAnimation {
            target: linkItem
            property: "color"
            to: linkItem.linkItemColor
            duration: linkItem.linkItemAnimationTime
        }
    }
    MouseArea {
        id: linkItemMouseArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: {
            linkItemParallelAnimationReverse.stop()
            linkItemParallelAnimation.start()
        }
        onExited: {
            linkItemParallelAnimation.stop()
            linkItemParallelAnimationReverse.start()
        }
        onClicked: linkItemClick()
    }
}