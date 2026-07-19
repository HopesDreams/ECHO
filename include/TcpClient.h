#ifndef TCPCLIENT_H
#define TCPCLIENT_H

#include <QObject>
#include <QTcpSocket>

class TcpClient : public QObject
{
    Q_OBJECT
    Q_ENUMS(Command)

public:
    explicit TcpClient(QObject *parent = nullptr);
    ~TcpClient();

    enum Command {
        connectTest = '\x00',
        emailAsk = '\x01',
        emailVerifyCodeRequest = '\x02',
        emailVerifyRequest = '\x03',
        registerRequest = '\x04',
        loginRequest = '\x05',
        noCommand = '\xFF'
    };
    enum Algorithm {
        noAlgorithm = '\x00'
    };

    void sendData(uint32_t serial, Command command, const QByteArray &data, Algorithm algorithm);
    void sendData(uint32_t serial, Command command);
    uint16_t crc16Modbus(const uint8_t *data, uint32_t length);
    uint16_t crc16Modbus(const QByteArray &data);

public slots:
    QList<Command> commandList();
    void connectToHost(const QString &host, quint16 port);
    void disconnectFromHost();
    void sendMessage(uint32_t serial, Command command = Command::connectTest, const QString &string = "", Algorithm algorithm = Algorithm::noAlgorithm);
    QByteArray verifyFrame(const QByteArray &frame);
    Q_INVOKABLE TcpClient::Command getCommand(const QByteArray &frame) const;
    QList<QStringList> getJson(const QByteArray &data);
    void onConnected();
    void onDisconnected();
    void onReadyRead();
    void onSocketError(QAbstractSocket::SocketError error);

signals:
    void connected();
    void disconnected();
    void dataReceived(const QByteArray &data);
    void errorOccurred(QString errorMessage);

private:
    QTcpSocket *tcpSocket;
    QByteArray buffer;
};

#endif // TCPCLIENT_H
