import QtCore
import QtQuick

Rectangle {
    id: comboBoxItem
    property int comboBoxItemFontSize
    property int comboBoxItemIndex
    property int comboBoxItemLength
    property int comboBoxItemRadius
    property var models
    property string comboBoxItemBackgroundColor
    property string comboBoxItemBackgroundSelectColor
    property string comboBoxItemTextColor
    property string comboBoxItemTextSelectColor
    function comboBoxItemClick() {}
    radius: comboBoxItemRadius
    color: comboBoxItemBackgroundColor

    ListView {
        id: comboBoxItemListView
        visible: false
        anchors {
            top: parent.bottom
            left: parent.left
            right: parent.right
        }
        height: comboBoxItem.height * (comboBoxItem.models.length < comboBoxItem.comboBoxItemLength ? comboBoxItem.models.length : comboBoxItem.comboBoxItemLength)
        clip: true
        model: comboBoxItem.models.length
        delegate: Rectangle {
            id: comboBoxItemListViewDelegate
            width: comboBoxItemListView.width
            height: comboBoxItem.height
            color: index === comboBoxItem.comboBoxItemIndex ? comboBoxItem.comboBoxItemBackgroundSelectColor : comboBoxItem.comboBoxItemBackgroundColor
            Text {
                id: comboBoxItemListViewText
                anchors.centerIn: parent
                text: comboBoxItem.models[index]
                color: index === comboBoxItem.comboBoxItemIndex ? comboBoxItem.comboBoxItemTextSelectColor : comboBoxItem.comboBoxItemTextColor
                font.pixelSize: comboBoxItem.comboBoxItemFontSize
            }

            MouseArea {
                id: comboBoxItemListViewMouseArea
                anchors.fill: parent
                hoverEnabled: true
                propagateComposedEvents: true
                onClicked: {
                    if (index !== comboBoxItem.comboBoxItemIndex) comboBoxItem.comboBoxItemIndex = index
                    comboBoxItemClick()
                }
            }
        }
    }

    Text {
        id: comboBoxItemValue
        anchors.centerIn: parent
        text: comboBoxItem.models[comboBoxItem.comboBoxItemIndex]
        color: comboBoxItemTextColor
        font.pixelSize: comboBoxItem.comboBoxItemFontSize
    }

    MouseArea {
        id: comboBoxItemonExitedMouseArea
        visible: comboBoxItemListView.visible
        width: parent.width
        height: parent.height + comboBoxItemListView.height
        hoverEnabled: true
        propagateComposedEvents: true
        onExited: comboBoxItemListView.visible = false
    }

    MouseArea {
        id: comboBoxItemClickedMouseArea
        anchors.fill: parent
        propagateComposedEvents: true
        onClicked: if (comboBoxItem.models.length !== 1 || comboBoxItem.models[0] !== "")
            comboBoxItemListView.visible = true
    }

    Component.onCompleted: {
        let items = ["comboBoxItemFontSize", "comboBoxItemRadius", "comboBoxItemBackgroundColor", "comboBoxItemBackgroundSelectColor", "comboBoxItemTextColor", "comboBoxItemTextSelectColor"]
        for (let item in items)
            if (XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item]) !== "")
                comboBoxItem[items[item]] = XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item])
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackages/Default.xml"
    }
}
