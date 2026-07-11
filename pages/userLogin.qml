import QtCore
import QtQuick
import com.tcpsocket
import ECHO

Rectangle {
    id: userLogin
    property var idMap: ({userLogin, loginSrcInput, loginUserInput, loginPasswordInput, loginButton})
    property int alterItemAnimationTime: 100
    property int alterItemLabelSize: 24
    property int alterItemPauseTime: 150
    property int alterItemRadius: 8
    property string alterItemBackgroundColor: "#888"
    property string alterItemLabelColor: "#222"
    color: "transparent"
    TcpSocket {
        id: loginTcpSocket
        onConnected: {
            sendMessage('0', "Connect test message.");
        }
        onMessageReceived: (message)=> {
            switch (message[1]) {
            // 0：测试连接；
            // 5：登录请求（向服务端发送 argon2id 后的密码，salt 为明文密码）
                case '0':
                    Qt.createComponent("qrc:/AlterItem.qml").createObject(Window.window, {
                        alterItemAnimationTime: userLogin.alterItemAnimationTime,
                        alterItemLabelSize: userLogin.alterItemLabelSize,
                        alterItemPauseTime: userLogin.alterItemPauseTime,
                        alterItemRadius: userLogin.alterItemRadius,
                        alterItemBackgroundColor: userLogin.alterItemBackgroundColor,
                        alterItemLabelColor: userLogin.alterItemLabelColor,
                        alterItemLabelText: qsTr("连接成功")
                    });
                    sendMessage('5', HASH.getHash(HASH.hashPassword(loginPasswordInput.textInput.text, loginPasswordInput.textInput.text)))
                    break
                case '5':
                    Qt.createComponent("qrc:/AlterItem.qml").createObject(Window.window, {
                        alterItemAnimationTime: userLogin.alterItemAnimationTime,
                        alterItemLabelSize: userLogin.alterItemLabelSize,
                        alterItemPauseTime: userLogin.alterItemPauseTime,
                        alterItemRadius: userLogin.alterItemRadius,
                        alterItemBackgroundColor: userLogin.alterItemBackgroundColor,
                        alterItemLabelColor: userLogin.alterItemLabelColor,
                        alterItemLabelText: qsTr("登录成功")
                    })
                    disconnectFromHost()
                    break
                case '6':
                    Qt.createComponent("qrc:/AlterItem.qml").createObject(Window.window, {
                        alterItemAnimationTime: userLogin.alterItemAnimationTime,
                        alterItemLabelSize: userLogin.alterItemLabelSize,
                        alterItemPauseTime: userLogin.alterItemPauseTime,
                        alterItemRadius: userLogin.alterItemRadius,
                        alterItemBackgroundColor: userLogin.alterItemBackgroundColor,
                        alterItemLabelColor: userLogin.alterItemLabelColor,
                        alterItemLabelText: qsTr("登录失败")
                    })
                    disconnectFromHost();
                    loginSrcInput.textInput.text = ""
                    loginUserInput.textInput.text = ""
                    loginPasswordInput.textInput.text = ""
                    break
                default:
                    break
            }
        }
        onErrorOccurred: (error)=> {
            Qt.createComponent("qrc:/AlterItem.qml").createObject(Window.window, {
                alterItemLabelText: qsTr("连接异常"),
                alterItemLabelSize: userLogin.alterItemLabelSize,
                alterItemRadius: userLogin.alterItemRadius,
                alterItemBackgroundColor: userLogin.alterItemBackgroundColor,
                alterItemAnimationTime: userLogin.alterItemAnimationTime,
                alterItemPauseTime: userLogin.alterItemPauseTime,
                alterItemLabelColor: userLogin.alterItemLabelColor
            })
        }
    }
    TextInputItem {
        id: loginPasswordInput
        textInputItemLabelSize: 24
        textInputItemRadius: 8
        textInputItemBackgroundColor: "#888"
        textInputItemDefaultBorderColor: "#444"
        textInputItemFocusBorderColor: "#888"
        textInputItemLabelColor: "#222"
        textInputItemPlaceholderColor: "#222"
        textInputItemPlaceholderText: qsTr("于此键入密码")
        textInput.echoMode: TextInput.Password
        textInput.maximumLength: 16
        x: 24 * 2
        y: loginUserInput.y + loginUserInput.height + 24 / 2
        width: parent.width - x * 2
        height: 24 * 2
    }
    ButtonItem {
        id: loginButton
        buttonItemAnimationTime: 100
        buttonItemLabelSize: Math.floor(24 / 4 * 5)
        buttonItemRadius: 8
        buttonItemBackgroundColor: "#888"
        buttonItemBackgroundHoverColor: "#222"
        buttonItemLabelColor: "#222"
        buttonItemLabelHoverColor: "#888"
        buttonItemLabelText: qsTr("登录")
        function buttonItemClick() {
            let alterObject = Qt.createComponent("qrc:/AlterItem.qml").createObject(Window.window, {
                alterItemAnimationTime: userLogin.alterItemAnimationTime,
                alterItemLabelSize: userLogin.alterItemLabelSize,
                alterItemPauseTime: userLogin.alterItemPauseTime,
                alterItemRadius: userLogin.alterItemRadius,
                alterItemBackgroundColor: userLogin.alterItemBackgroundColor,
                alterItemLabelColor: userLogin.alterItemLabelColor
            })
            if (loginSrcInput.textInput.length === 0) {
                loginSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入服务地址")
            } else if (!new RegExp(/(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/).test(loginSrcInput.textInput.text)) {
                loginSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("服务地址格式异常")
            } else if (loginUserInput.textInput.length === 0) {
                loginUserInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入账户")
            } else if (loginPasswordInput.textInput.length === 0) {
                loginPasswordInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入密码")
            } else {
                alterObject.alterItemLabelText = qsTr("连接中")
                let loginSrcTextArray = loginSrcInput.textInput.text.split(":")
                let loginTcpSocketHost = ""
                for (let i = 0; i < loginSrcTextArray.length - 1; i++) loginTcpSocketHost += loginSrcTextArray[i]
                let loginTcpSocketPort = parseInt(loginSrcTextArray[loginSrcTextArray.length - 1])
                loginTcpSocket.connectToHost(loginTcpSocketHost, loginTcpSocketPort)
            }
        }
        x: 24 * 2
        y: loginPasswordInput.y + loginPasswordInput.height + 24
        width: parent.width - x * 2
        height: 24 / 2 * 5
    }

    ComboTextInputItem {
        id: loginUserInput
        comboTextInputItemLabelSize: 24
        comboTextInputItemRadius: 8
        comboTextInputItemIndex: 0
        comboTextInputItemLength: 3
        models: {
            let results = [""]
            let result = sqlite.select("users", "uid", "where src = '" + loginSrcInput.textInput.text + "'")
            if (result.length > 0) results.pop()
            for (let i = 0; i < result.length; i++) results.push(result[i][0])
            return results
        }
        comboTextInputItemBackgroundColor: "#888"
        comboTextInputItemBackgroundSelectColor: "#aaa"
        comboTextInputItemDefaultBorderColor: "#444"
        comboTextInputItemFocusBorderColor: "#888"
        comboTextInputItemLabelColor: "#222"
        comboTextInputItemLabelSelectColor: "#444"
        comboTextInputItemPlaceholderColor: "#222"
        comboTextInputItemPlaceholderText: qsTr("于此键入账户")
        textInput.validator: RegularExpressionValidator {
            regularExpression: /(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/
        }
        x: 24 * 2
        y: loginSrcInput.y + loginSrcInput.height + 24 * 2
        width: parent.width - x * 2
        height: 24 * 2
    }

    ComboTextInputItem {
        id: loginSrcInput
        comboTextInputItemLabelSize: 24
        comboTextInputItemRadius: 8
        comboTextInputItemIndex: 0
        comboTextInputItemLength: 3
        models: {
            let results = new Array
            let result = sqlite.select("users", "DISTINCT src", "")
            for (let i = 0; i < result.length; i++) results.push(result[i][0])
            return results
        }
        comboTextInputItemBackgroundColor: "#888"
        comboTextInputItemBackgroundSelectColor: "#aaa"
        comboTextInputItemDefaultBorderColor: "#444"
        comboTextInputItemFocusBorderColor: "#888"
        comboTextInputItemLabelColor: "#222"
        comboTextInputItemLabelSelectColor: "#444"
        comboTextInputItemPlaceholderColor: "#222"
        comboTextInputItemPlaceholderText: qsTr("于此键入服务地址")
        textInput.validator: RegularExpressionValidator {
            regularExpression: /(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/
        }
        function onEdit() {
            let results = []
            let result = sqlite.select("users", "uid", "where src = '" + loginSrcInput.textInput.text + "'")
            for (let i = 0; i < result.length; i++) results.push(result[i][0])
            loginUserInput.models = results
        }
        x: 24 * 2
        width: parent.width - x * 2
        height: 24 * 2
    }

    Component.onCompleted: {
        let items = ["userLogin", "loginSrcInput", "loginUserInput", "loginPasswordInput", "loginButton"]
        let alterItems = ["alterItemAnimationTime", "alterItemLabelSize", "alterItemPauseTime", "alterItemRadius", "alterItemBackgroundColor", "alterItemLabelColor", "alterItemLabelText"]
        for (let item in items) {
            let xml = XML.getXmlByTagName(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item])
            for (let style in xml) {
                idMap[items[item]][xml[style][0]] = xml[style][1]
            }
        }
        for (let alterItem in alterItems)
        if (XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), alterItems[alterItem]) !== "")
            userLogin[alterItems[alterItem]] = XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), alterItems[alterItem])
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackages/Default.xml"
    }
}