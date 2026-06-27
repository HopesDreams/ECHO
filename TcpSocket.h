#ifndef TCPSOCKET_H
#define TCPSOCKET_H

#include <QObject>
#include <QTcpSocket>

class TcpClient : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool connected READ isConnected NOTIFY connectedChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY errorOccurred)

public:
    explicit TcpClient(QObject *parent = nullptr);
    ~TcpClient();

    bool isConnected() const;
    QString lastError() const;

public slots:
    void connectToHost(const QString &host, quint16 port);
    void disconnectFromHost();
    void sendMessage(char type, const QString &message);
    void sendData(char type, const QByteArray &data);

signals:
    void connected();
    void disconnected();
    void messageReceived(const QString &message);
    void dataReceived(const QByteArray &data);
    void connectedChanged();
    void errorOccurred(const QString &error);

private slots:
    void onConnected();
    void onDisconnected();
    void onReadyRead();
    void onErrorOccurred(QAbstractSocket::SocketError socketError);

private:
    QTcpSocket *m_socket;
    bool m_connected;
    QString m_lastError;
};

#endif // TCPSOCKET_H
