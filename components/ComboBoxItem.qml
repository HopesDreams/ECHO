import QtCore
import QtQuick
import com.xml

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
        height: comboBoxItem.height * comboBoxItem.comboBoxItemLength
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
        onClicked: comboBoxItemListView.visible = true
    }

    XML {
        id: comboBoxItemXML
    }

    Component.onCompleted: {
        let items = ["comboBoxItemFontSize", "comboBoxItemRadius", "comboBoxItemBackgroundColor", "comboBoxItemBackgroundSelectColor", "comboBoxItemTextColor", "comboBoxItemTextSelectColor"]
        if (userSetting.value("themePackagePath", "") !== "") {
            for (let item in items)
                if (comboBoxItemXML.getXmlByAttribute(userSetting.value("themePackagePath"), items[item]) !== "")
                    comboBoxItem[items[item]] = comboBoxItemXML.getXmlByAttribute(userSetting.value("themePackagePath"), items[item])
        }
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackage/Default.xml"
    }
}
