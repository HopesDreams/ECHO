import QtCore
import QtQuick
import com.tcpclient
import ECHO

Rectangle {
    id: userRegister
    property var idMap: ({userRegister, registerSrcInput, registerPasswordInput, registerPasswordInputRepeat, registerButton})
    property int alterItemAnimationTime: 100
    property int alterItemLabelSize: 24
    property int alterItemPauseTime: 150
    property int alterItemRadius: 8
    property string alterItemBackgroundColor: "#888"
    property string alterItemLabelColor: "#222"
    property Window rootWindow: Window.window
    color: "transparent"

    TcpClient {
        id: registerTcpSocket
        property int connectTest: 0
        property int emailAsk: 1
        property int emailVerifyCodeRequest: 2
        property int emailVerifyRequest: 3
        property int registerRequest: 4
        function emailVerifyDialog() {
            let emailVerifyDialogWindowItem = Qt.createComponent("qrc:/EmailVerify.qml").createObject(null)
            emailVerifyDialogWindowItem.emailVerifyCodeRequest.connect(function() {
                let email = emailVerifyDialogWindowItem.emailTextInput.textInput.text
                let jsonString = JSON.createJson([["email", email]])
                emailVerifyDialogWindowItem.verifyCodeButton.visible = false
                sendMessage(1, emailVerifyCodeRequest, jsonString)
            })
            emailVerifyDialogWindowItem.emailVerifyRequest.connect(function() {
                let verifyCode = emailVerifyDialogWindowItem.verifyCodeInput.textInput.text
                let jsonString = JSON.createJson([["verifyCode", verifyCode]])
                sendMessage(1, emailVerifyRequest, jsonString)
                emailVerifyDialogWindowItem.destroy()
            })
            emailVerifyDialogWindowItem.closeVerify.connect(function() {
                disconnectFromHost()
            })
        }

        onConnected: {
            sendMessage(1, connectTest)
            registerButton.enabled = false
        }
        onDisconnected: {
            registerButton.enabled = true
        }
        onDataReceived: (frame)=> {
            switch (getCommand(frame)) {
            case connectTest:
                sendMessage(1, emailAsk)
                break
            case emailAsk:
                if (getJson(frame)[0][1] === "true") emailVerifyDialog()
                else {
                    let password = HASH.getHash(HASH.hashPassword(registerPasswordInput.textInput.text, registerPasswordInput.textInput.text))
                    let jsonString = JSON.createJson([["password", password]])
                    sendMessage(1, registerRequest, jsonString)
                }
                break
            case emailVerifyRequest:
                if (getJson(frame)[0][1] === "true") {
                    let password = HASH.getHash(HASH.hashPassword(registerPasswordInput.textInput.text, registerPasswordInput.textInput.text))
                    let jsonString = JSON.createJson([["password", password]])
                    sendMessage(1, registerRequest, jsonString)
                } else {
                    Qt.createComponent("qrc:/AlterItem.qml").createObject(userRegister.rootWindow, {
                        alterItemLabelText: qsTr("验证码错误"),
                        alterItemLabelSize: userRegister.alterItemLabelSize,
                        alterItemRadius: userRegister.alterItemRadius,
                        alterItemBackgroundColor: userRegister.alterItemBackgroundColor,
                        alterItemAnimationTime: userRegister.alterItemAnimationTime,
                        alterItemPauseTime: userRegister.alterItemPauseTime,
                        alterItemLabelColor: userRegister.alterItemLabelColor
                    })
                    emailVerifyDialog()
                }
                break
            case registerRequest:
                Qt.createComponent("qrc:/AlterItem.qml").createObject(userRegister.rootWindow, {
                    alterItemAnimationTime: userRegister.alterItemAnimationTime,
                    alterItemLabelSize: userRegister.alterItemLabelSize,
                    alterItemPauseTime: userRegister.alterItemPauseTime,
                    alterItemRadius: userRegister.alterItemRadius,
                    alterItemBackgroundColor: userRegister.alterItemBackgroundColor,
                    alterItemLabelColor: userRegister.alterItemLabelColor,
                    alterItemLabelText: qsTr("注册成功")
                })
                Sqlite.insert("users", ["uid", "src"], [getJson(frame)[0][1], registerSrcInput.textInput.text])
                disconnectFromHost()
                userRegister.rootWindow.pageSelectIndex++
                break
            }
        }
        onErrorOccurred: (error)=> {
            Qt.createComponent("qrc:/AlterItem.qml").createObject(userRegister.rootWindow, {
                alterItemLabelText: qsTr("连接异常"),
                alterItemLabelSize: userRegister.alterItemLabelSize,
                alterItemRadius: userRegister.alterItemRadius,
                alterItemBackgroundColor: userRegister.alterItemBackgroundColor,
                alterItemAnimationTime: userRegister.alterItemAnimationTime,
                alterItemPauseTime: userRegister.alterItemPauseTime,
                alterItemLabelColor: userRegister.alterItemLabelColor
            })
            disconnectFromHost()
            registerButton.enabled = true
        }
    }
    TextInputItem {
        id: registerSrcInput
        textInputItemLabelSize: 24
        textInputItemRadius: 8
        textInputItemBackgroundColor: "#888"
        textInputItemDefaultBorderColor: "#444"
        textInputItemFocusBorderColor: "#888"
        textInputItemLabelColor: "#222"
        textInputItemPlaceholderColor: "#222"
        textInputItemPlaceholderText: qsTr("于此键入服务地址")
        textInput.validator: RegularExpressionValidator {
            regularExpression: /(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/
        }
        x: 24 * 2
        width: parent.width - x * 2
        height: 24 * 2
    }
    TextInputItem {
        id: registerPasswordInput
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
        y: registerSrcInput.y + registerSrcInput.height + 24 * 2
        width: parent.width - x * 2
        height: 24 * 2
    }
    TextInputItem {
        id: registerPasswordInputRepeat
        textInputItemLabelSize: 24
        textInputItemRadius: 8
        textInputItemBackgroundColor: "#888"
        textInputItemDefaultBorderColor: "#444"
        textInputItemFocusBorderColor: "#888"
        textInputItemLabelColor: "#222"
        textInputItemPlaceholderColor: "#222"
        textInputItemPlaceholderText: qsTr("于此确认密码")
        textInput.echoMode: TextInput.Password
        textInput.maximumLength: 16
        x: 24 * 2
        y: registerPasswordInput.y + registerPasswordInput.height + 24 / 2
        width: parent.width - x * 2
        height: 24 * 2
    }
    ButtonItem {
        id: registerButton
        buttonItemAnimationTime: 100
        buttonItemLabelSize: Math.floor(24 / 4 * 5)
        buttonItemRadius: 8
        buttonItemBackgroundColor: "#888"
        buttonItemBackgroundHoverColor: "#222"
        buttonItemLabelColor: "#222"
        buttonItemLabelHoverColor: "#888"
        buttonItemLabelText: qsTr("注册")
        function buttonItemClick() {
            let alterObject = Qt.createComponent("qrc:/AlterItem.qml").createObject(Window.window, {
                alterItemAnimationTime: userRegister.alterItemAnimationTime,
                alterItemLabelSize: userRegister.alterItemLabelSize,
                alterItemPauseTime: userRegister.alterItemPauseTime,
                alterItemRadius: userRegister.alterItemRadius,
                alterItemBackgroundColor: userRegister.alterItemBackgroundColor,
                alterItemLabelColor: userRegister.alterItemLabelColor,
            })
            if (registerSrcInput.textInput.length === 0) {
                registerSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入服务地址")
            } else if (!new RegExp(/(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/).test(registerSrcInput.textInput.text)) {
                registerSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("服务地址格式异常")
            } else if (registerPasswordInput.textInput.length === 0) {
                registerPasswordInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入密码")
            } else if (registerPasswordInputRepeat.textInput.length === 0) {
                registerPasswordInputRepeat.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请确认密码")
            } else if (registerPasswordInput.textInput.text !== registerPasswordInputRepeat.textInput.text) {
                registerPasswordInput.textInput.text = ""
                registerPasswordInputRepeat.textInput.text = ""
                registerPasswordInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("密码须一致")
            } else {
                alterObject.alterItemLabelText = qsTr("连接中")
                let registerSrcTextArray = registerSrcInput.textInput.text.split(":")
                let registerTcpSocketHost = ""
                for (let i = 0; i < registerSrcTextArray.length - 1; i++) registerTcpSocketHost += registerSrcTextArray[i]
                let registerTcpSocketPort = parseInt(registerSrcTextArray[registerSrcTextArray.length - 1])
                registerTcpSocket.connectToHost(registerTcpSocketHost, registerTcpSocketPort)
            }
        }
        x: 24 * 2
        y: registerPasswordInputRepeat.y + registerPasswordInputRepeat.height + 24
        width: parent.width - x * 2
        height: 24 / 2 * 5
    }

    Component.onCompleted: {
        let items = ["userRegister", "registerSrcInput", "registerPasswordInput", "registerPasswordInputRepeat", "registerButton"]
        let alterItems = ["alterItemAnimationTime", "alterItemLabelSize", "alterItemPauseTime", "alterItemRadius", "alterItemBackgroundColor", "alterItemLabelColor", "alterItemLabelText"]
        for (let item in items) {
            let xml = XML.getXmlByTagName(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item])
            for (let style in xml) {
                idMap[items[item]][xml[style][0]] = xml[style][1]
            }
        }
        for (let alterItem in alterItems)
        if (XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), alterItems[alterItem]) !== "")
            userRegister[alterItems[alterItem]] = XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), alterItems[alterItem])
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackages/Default.xml"
    }
}