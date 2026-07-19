import QtCore
import QtQuick
import ECHO

ComboBoxItem {
    id: languageSelect
    property var idMap: ({languageSelect})
    comboBoxItemFontSize: 24
    comboBoxItemIndex: userSetting.value("language", 0)
    comboBoxItemLength: 4
    comboBoxItemRadius: 8
    models: ["简体中文（中国大陆）", "正體漢字（中國臺灣）"]
    comboBoxItemBackgroundColor: "#888"
    comboBoxItemBackgroundSelectColor: "#aaa"
    comboBoxItemTextColor: "#222"
    comboBoxItemTextSelectColor: "#444"
    function comboBoxItemClick() {
        let items = ["languageSelect"]
        for (let item in items) {
            let xml = XML.getXmlByTagName(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item])
            for (let style in xml) {
                idMap[items[item]][xml[style][0]] = xml[style][1]
            }
        }

        userSetting.setValue("language", comboBoxItemIndex)
        userSetting.sync()
        SwitchLanguage.switchLanguage(comboBoxItemIndex)
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackages/Default.xml"
    }
}