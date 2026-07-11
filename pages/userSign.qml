import QtCore
import QtQuick
import com.tcpsocket
import ECHO

Rectangle {
    id: userSign
    property var idMap: ({userSign, signSrcInput, signPasswordInput, signPasswordInputRepeat, signButton})
    property int alterItemAnimationTime: 100
    property int alterItemLabelSize: 24
    property int alterItemPauseTime: 150
    property int alterItemRadius: 8
    property string alterItemBackgroundColor: "#888"
    property string alterItemLabelColor: "#222"
    property Window rootWindow: Window.window
    color: "transparent"
    TcpSocket {
        id: signTcpSocket
        onConnected: {
            sendMessage('0', "Connect test message.")
        }
        onMessageReceived: (message)=> {
            switch (message[1]) {
            // 0：测试连接；
            // 1：判断是否需要邮箱验证
            // 2：注册请求（密码经 argon2id，salt 为明文密码）
            // 3：请求验证码
            // 4：确认验证码
                case '0':
                    Qt.createComponent("qrc:/AlterItem.qml").createObject(userSign.rootWindow, {
                        alterItemAnimationTime: userSign.alterItemAnimationTime,
                        alterItemLabelSize: userSign.alterItemLabelSize,
                        alterItemPauseTime: userSign.alterItemPauseTime,
                        alterItemRadius: userSign.alterItemRadius,
                        alterItemBackgroundColor: userSign.alterItemBackgroundColor,
                        alterItemLabelColor: userSign.alterItemLabelColor,
                        alterItemLabelText: qsTr("连接成功")
                    })
                    sendMessage('1', "Email verify.")
                    break
                case '1':
                    sendMessage('2', HASH.getHash(HASH.hashPassword(signPasswordInput.textInput.text, signPasswordInput.textInput.text)))
                    break
                case '2':
                    Qt.createComponent("qrc:/AlterItem.qml").createObject(userSign.rootWindow, {
                        alterItemAnimationTime: userSign.alterItemAnimationTime,
                        alterItemLabelSize: userSign.alterItemLabelSize,
                        alterItemPauseTime: userSign.alterItemPauseTime,
                        alterItemRadius: userSign.alterItemRadius,
                        alterItemBackgroundColor: userSign.alterItemBackgroundColor,
                        alterItemLabelColor: userSign.alterItemLabelColor,
                        alterItemLabelText: qsTr("注册成功")
                    })
                    sqlite.insert("users", "uid, src", "'" + message.substr(4) + "', '" + signSrcInput.textInput.text + "'")
                    disconnectFromHost();
                    userSign.rootWindow.pageSelectIndex++;
                    break
                case '4': {
                    Qt.createComponent("qrc:/AlterItem.qml").createObject(userSign.rootWindow, {
                        alterItemAnimationTime: userSign.alterItemAnimationTime,
                        alterItemLabelSize: userSign.alterItemLabelSize,
                        alterItemPauseTime: userSign.alterItemPauseTime,
                        alterItemRadius: userSign.alterItemRadius,
                        alterItemBackgroundColor: userSign.alterItemBackgroundColor,
                        alterItemLabelColor: userSign.alterItemLabelColor,
                        alterItemLabelText: qsTr("验证码错误")
                    })
                    let emailVerifyDialogWindowItem = Qt.createComponent("qrc:/EmailVerify.qml").createObject(null)
                    emailVerifyDialogWindowItem.sendEmail.connect(function() {
                        emailVerifyDialogWindowItem.verifyCodeButton.visible = false
                        sendMessage('3', emailVerifyDialogWindowItem.emailTextInput.textInput.text)
                    })
                    emailVerifyDialogWindowItem.verifyEmail.connect(function() {
                        sendMessage('4', emailVerifyDialogWindowItem.verifyCodeInput.textInput.text)
                        emailVerifyDialogWindowItem.destroy()
                    })
                    emailVerifyDialogWindowItem.closeVerify.connect(function() {
                        disconnectFromHost()
                        userSign.enabled = true
                    })
                    break
                } case '7': {
                    userSign.enabled = false
                    let emailVerifyDialogWindowItem = Qt.createComponent("qrc:/EmailVerify.qml").createObject(null)
                    emailVerifyDialogWindowItem.sendEmail.connect(function() {
                        emailVerifyDialogWindowItem.verifyCodeButton.visible = false
                        sendMessage('3', emailVerifyDialogWindowItem.emailTextInput.textInput.text)
                    })
                    emailVerifyDialogWindowItem.verifyEmail.connect(function() {
                        sendMessage('4', emailVerifyDialogWindowItem.verifyCodeInput.textInput.text)
                        emailVerifyDialogWindowItem.destroy()
                    })
                    emailVerifyDialogWindowItem.closeVerify.connect(function() {
                        disconnectFromHost()
                        userSign.enabled = true
                    })
                    break
                } default:
                    break
            }
        }
        onErrorOccurred: (error)=> {
            Qt.createComponent("qrc:/AlterItem.qml").createObject(userSign.rootWindow, {
                alterItemLabelText: qsTr("连接异常"),
                alterItemLabelSize: userSign.alterItemLabelSize,
                alterItemRadius: userSign.alterItemRadius,
                alterItemBackgroundColor: userSign.alterItemBackgroundColor,
                alterItemAnimationTime: userSign.alterItemAnimationTime,
                alterItemPauseTime: userSign.alterItemPauseTime,
                alterItemLabelColor: userSign.alterItemLabelColor
            })
        }
    }
    TextInputItem {
        id: signSrcInput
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
        id: signPasswordInput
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
        y: signSrcInput.y + signSrcInput.height + 24 * 2
        width: parent.width - x * 2
        height: 24 * 2
    }
    TextInputItem {
        id: signPasswordInputRepeat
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
        y: signPasswordInput.y + signPasswordInput.height + 24 / 2
        width: parent.width - x * 2
        height: 24 * 2
    }
    ButtonItem {
        id: signButton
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
                alterItemAnimationTime: userSign.alterItemAnimationTime,
                alterItemLabelSize: userSign.alterItemLabelSize,
                alterItemPauseTime: userSign.alterItemPauseTime,
                alterItemRadius: userSign.alterItemRadius,
                alterItemBackgroundColor: userSign.alterItemBackgroundColor,
                alterItemLabelColor: userSign.alterItemLabelColor,
            })
            if (signSrcInput.textInput.length === 0) {
                signSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入服务地址")
            } else if (!new RegExp(/(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/).test(signSrcInput.textInput.text)) {
                signSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("服务地址格式异常")
            } else if (signPasswordInput.textInput.length === 0) {
                signPasswordInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入密码")
            } else if (signPasswordInputRepeat.textInput.length === 0) {
                signPasswordInputRepeat.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请确认密码")
            } else if (signPasswordInput.textInput.text !== signPasswordInputRepeat.textInput.text) {
                signPasswordInput.textInput.text = ""
                signPasswordInputRepeat.textInput.text = ""
                signPasswordInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("密码须一致")
            } else {
                alterObject.alterItemLabelText = qsTr("连接中")
                let signSrcTextArray = signSrcInput.textInput.text.split(":")
                let signTcpSocketHost = ""
                for (let i = 0; i < signSrcTextArray.length - 1; i++) signTcpSocketHost += signSrcTextArray[i]
                let signTcpSocketPort = parseInt(signSrcTextArray[signSrcTextArray.length - 1])
                signTcpSocket.connectToHost(signTcpSocketHost, signTcpSocketPort)
            }
        }
        x: 24 * 2
        y: signPasswordInputRepeat.y + signPasswordInputRepeat.height + 24
        width: parent.width - x * 2
        height: 24 / 2 * 5
    }

    Component.onCompleted: {
        let items = ["userSign", "signSrcInput", "signPasswordInput", "signPasswordInputRepeat", "signButton"]
        let alterItems = ["alterItemAnimationTime", "alterItemLabelSize", "alterItemPauseTime", "alterItemRadius", "alterItemBackgroundColor", "alterItemLabelColor", "alterItemLabelText"]
        for (let item in items) {
            let xml = XML.getXmlByTagName(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item])
            for (let style in xml) {
                idMap[items[item]][xml[style][0]] = xml[style][1]
            }
        }
        for (let alterItem in alterItems)
        if (XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), alterItems[alterItem]) !== "")
            userSign[alterItems[alterItem]] = XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), alterItems[alterItem])
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackages/Default.xml"
    }
}