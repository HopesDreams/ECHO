import QtCore
import com.xml
import "qrc:/"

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
        userSetting.setValue("language", comboBoxItemIndex)
        userSetting.sync()
        switchLanguage.switchLanguage(comboBoxItemIndex)
    }

    XML {
        id: languageSelectXML
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackage/Default.xml"
    }
}