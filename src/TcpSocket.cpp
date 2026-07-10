#include "../include/TcpSocket.h"

TcpClient::TcpClient(QObject *parent)
    : QObject{parent}
    , m_socket(new QTcpSocket(this))
    , m_connected(false)
{
    connect(m_socket, &QTcpSocket::connected, this, &TcpClient::onConnected);
    connect(m_socket, &QTcpSocket::disconnected, this, &TcpClient::onDisconnected);
    connect(m_socket, &QTcpSocket::readyRead, this, &TcpClient::onReadyRead);
    connect(m_socket, &QAbstractSocket::errorOccurred, this, &TcpClient::onErrorOccurred);
}

TcpClient::~TcpClient()
{
    if (m_socket->state() != QAbstractSocket::UnconnectedState)
        m_socket->disconnectFromHost();
}

bool TcpClient::isConnected() const { return m_connected; }
QString TcpClient::lastError() const { return m_lastError; }

void TcpClient::connectToHost(const QString &host, quint16 port)
{
    m_socket->connectToHost(host, port);
}

void TcpClient::disconnectFromHost()
{
    m_socket->disconnectFromHost();
}

void TcpClient::sendMessage(char type, const QString &message)
{
    sendData(type, message.toUtf8() + "\n");
}

void TcpClient::sendData(char type, const QByteArray &data)
{
    QByteArray result;
    result.append('0');
    result.append(type);
    result.append('0');
    result.append('0');
    result.append(data);
    if (m_socket->state() == QAbstractSocket::ConnectedState) {
        m_socket->write(result);
        m_socket->flush();
    }
}

void TcpClient::onConnected()
{
    m_connected = true;
    emit connected();
    emit connectedChanged();
}

void TcpClient::onDisconnected()
{
    m_connected = false;
    emit disconnected();
    emit connectedChanged();
}

void TcpClient::onReadyRead()
{
    QByteArray data = m_socket->readAll();
    emit dataReceived(data);
    emit messageReceived(QString::fromUtf8(data));
}

void TcpClient::onErrorOccurred(QAbstractSocket::SocketError socketError)
{
    Q_UNUSED(socketError);
    m_lastError = m_socket->errorString();
    emit errorOccurred(m_lastError);
}