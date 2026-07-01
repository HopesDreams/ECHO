import QtCore
import QtQuick
import com.tcpsocket
import com.sha256
import "qrc:/components"

Rectangle {
    id: userLogin
    color: "transparent"
    TcpSocket {
        id: loginTcpSocket
        onConnected: {
            sendMessage('0', "Connect test message.");
        }
        onMessageReceived: (message)=> {
            switch (message[1]) {
            // 0：测试连接；
            // 5：登录请求（密码经 [x = (SHA256 y) xor y] 加密）
                case '0':
                    Qt.createComponent("/components/AlterItem.qml").createObject(userLogin, {
                        alterItemAnimationTime: 100,
                        alterItemLabelSize: 24,
                        alterItemPauseTime: 100,
                        alterItemRadius: 8,
                        alterItemBackgroundColor: "#888",
                        alterItemLabelColor: "#222",
                        alterItemLabelText: qsTr("连接成功")
                    });
                    sendMessage('5', loginUserInput.textInput.text + "?" + sha256.stringXor(sha256.getSHA256(loginPasswordInput.textInput.text), loginPasswordInput.textInput.text))
                    break
                case '5':
                    Qt.createComponent("/components/AlterItem.qml").createObject(userLogin, {
                        alterItemAnimationTime: 100,
                        alterItemLabelSize: 24,
                        alterItemPauseTime: 100,
                        alterItemRadius: 8,
                        alterItemBackgroundColor: "#888",
                        alterItemLabelColor: "#222",
                        alterItemLabelText: qsTr("登录成功")
                    })
                    disconnectFromHost()
                    userInformation.setValue("src", loginSrcInput.textInput.text)
                    userInformation.setValue("uid", loginUserInput.textInput.text)
                    userInformation.sync()
                    break
                case '6':
                    Qt.createComponent("/components/AlterItem.qml").createObject(userLogin, {
                        alterItemAnimationTime: 100,
                        alterItemLabelSize: 24,
                        alterItemPauseTime: 100,
                        alterItemRadius: 8,
                        alterItemBackgroundColor: "#888",
                        alterItemLabelColor: "#222",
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
            Qt.createComponent("/components/AlterItem.qml").createObject(userLogin, {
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
        id: loginSrcInput
        textInputItemLabelSize: 24
        textInputItemRadius: 8
        textInputItemBackgroundColor: "#888"
        textInputItemDefaultBorderColor: "#444"
        textInputItemFocusBorderColor: "#888"
        textInputItemLabelColor: "#222"
        textInputItemPlaceholderColor: "#222"
        textInputItemPlaceholderText: qsTr("于此键入服务地址")
        textInput.text: userInformation.value("src", "")
        textInput.validator: RegularExpressionValidator {
            regularExpression: /(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/
        }
        x: 24 * 2
        width: parent.width - x * 2
        height: 24 * 2
    }
    TextInputItem {
        id: loginUserInput
        textInputItemLabelSize: 24
        textInputItemRadius: 8
        textInputItemBackgroundColor: "#888"
        textInputItemDefaultBorderColor: "#444"
        textInputItemFocusBorderColor: "#888"
        textInputItemLabelColor: "#222"
        textInputItemPlaceholderColor: "#222"
        textInputItemPlaceholderText: qsTr("于此键入账户")
        textInput.text: userInformation.value("uid", "")
        x: 24 * 2
        y: loginSrcInput.y + loginSrcInput.height + 24 * 2
        width: parent.width - x * 2
        height: 24 * 2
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
            let alterObject = Qt.createComponent("/components/AlterItem.qml").createObject(userLogin, {
                alterItemAnimationTime: 100,
                alterItemLabelSize: 24,
                alterItemPauseTime: 100,
                alterItemRadius: 8,
                alterItemBackgroundColor: "#888",
                alterItemLabelColor: "#222"
            })
            if (loginSrcInput.textInput.length === 0) {
                loginSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = "请输入服务地址"
            } else if (!new RegExp(/(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/).test(loginSrcInput.textInput.text)) {
                loginSrcInput.textInput.focus = true
                alterObject.alterItemLabelText = "服务地址格式异常"
            } else if (loginUserInput.textInput.length === 0) {
                loginUserInput.textInput.focus = true
                alterObject.alterItemLabelText = "请输入账户"
            } else if (loginPasswordInput.textInput.length === 0) {
                loginPasswordInput.textInput.focus = true
                alterObject.alterItemLabelText = "请输入密码"
            } else {
                alterObject.alterItemLabelText = "连接中"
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