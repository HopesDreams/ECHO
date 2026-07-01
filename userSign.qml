import QtCore
import QtQuick
import com.tcpsocket
import com.sha256
import "qrc:/components"
import "qrc:/dialogWindows"

Rectangle {
    id: userSign
    color: "transparent"
    TcpSocket {
        id: signTcpSocket
        onConnected: {
            sendMessage('0', "Connect test message.")
        }
        onDisconnected: {
            Qt.createComponent("/components/AlterItem.qml").createObject(userSign, {
                alterItemAnimationTime: 100,
                alterItemLabelSize: 24,
                alterItemPauseTime: 100,
                alterItemRadius: 8,
                alterItemBackgroundColor: "#888",
                alterItemLabelColor: "#222",
                alterItemLabelText: qsTr("连接断开")
            })
        }
        onMessageReceived: (message)=> {
            switch (message[1]) {
            // 0：测试连接；
            // 1：判断是否需要邮箱验证
            // 2：注册请求（密码经 [x = (SHA256 y) xor y] 加密）
            // 3：请求验证码
            // 4：确认验证码
                case '0':
                    Qt.createComponent("/components/AlterItem.qml").createObject(userSign, {
                        alterItemAnimationTime: 100,
                        alterItemLabelSize: 24,
                        alterItemPauseTime: 100,
                        alterItemRadius: 8,
                        alterItemBackgroundColor: "#888",
                        alterItemLabelColor: "#222",
                        alterItemLabelText: qsTr("连接成功")
                    })
                    sendMessage('1', "Email verify.")
                    break
                case '1':
                    sendMessage('2', sha256.stringXor(sha256.getSHA256(signPasswordInput.textInput.text), signPasswordInput.textInput.text))
                    break
                case '2':
                    Qt.createComponent("/components/AlterItem.qml").createObject(userSign, {
                        alterItemAnimationTime: 100,
                        alterItemLabelSize: 24,
                        alterItemPauseTime: 100,
                        alterItemRadius: 8,
                        alterItemBackgroundColor: "#888",
                        alterItemLabelColor: "#222",
                        alterItemLabelText: qsTr("注册成功，请妥善保存 UID")
                    })
                    userInformation.setValue("src", signSrcInput.textInput.text)
                    userInformation.setValue("uid", message.substr(4))
                    userInformation.sync()
                    break
                case '4': {
                    Qt.createComponent("/components/AlterItem.qml").createObject(userSign, {
                        alterItemAnimationTime: 100,
                        alterItemLabelSize: 24,
                        alterItemPauseTime: 100,
                        alterItemRadius: 8,
                        alterItemBackgroundColor: "#888",
                        alterItemLabelColor: "#222",
                        alterItemLabelText: qsTr("验证码错误")
                    })
                    let emailVerifyDialogWindowItem = Qt.createComponent("/dialogWindows/EmailVerify.qml").createObject(null)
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
                    let emailVerifyDialogWindowItem = Qt.createComponent("/dialogWindows/EmailVerify.qml").createObject(null)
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
            Qt.createComponent("/components/AlterItem.qml").createObject(userSign, {
                alterItemLabelText: qsTr("连接异常"),
                alterItemLabelSize: 24,
                alterItemRadius: 8,
                alterItemBackgroundColor: "#888",
                alterItemAnimationTime: 100,
                alterItemPauseTime: 100,
                alterItemLabelColor: "#222"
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
            let alterObject = Qt.createComponent("/components/AlterItem.qml").createObject(userSign, {
                alterItemAnimationTime: 100,
                alterItemLabelSize: 24,
                alterItemPauseTime: 100,
                alterItemRadius: 8,
                alterItemBackgroundColor: "#888",
                alterItemLabelColor: "#222",
            })
            if (signSrcInput.textInput.length === 0) {
                signSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = "请输入服务地址"
            } else if (!new RegExp(/(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/).test(signSrcInput.textInput.text)) {
                signSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = "服务地址格式异常"
            } else if (signPasswordInput.textInput.length === 0) {
                signPasswordInput.textInput.focus = true
                alterObject.alterItemLabelText = "请输入密码"
            } else if (signPasswordInputRepeat.textInput.length === 0) {
                signPasswordInputRepeat.textInput.focus = true
                alterObject.alterItemLabelText = "请确认密码"
            } else if (signPasswordInput.textInput.text !== signPasswordInputRepeat.textInput.text) {
                signPasswordInput.textInput.text = ""
                signPasswordInputRepeat.textInput.text = ""
                signPasswordInput.textInput.focus = true
                alterObject.alterItemLabelText = "密码须一致"
            } else {
                alterObject.alterItemLabelText = "连接中"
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

    Settings {
        id: userInformation
        category: "userInformation"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userInformation.conf"
        property string src
        property string uid
        property string userName
        property string headImagePath
    }

    SHA256 {
        id: sha256
    }
}