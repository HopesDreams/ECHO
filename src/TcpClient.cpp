#include "../include/TcpClient.h"
#include "../include/JSON.h"

TcpClient::TcpClient(QObject *parent)
    : QObject{parent}
    , tcpSocket(new QTcpSocket(this))
{
    connect(tcpSocket, &QTcpSocket::connected, this, &TcpClient::onConnected);
    connect(tcpSocket, &QTcpSocket::disconnected, this, &TcpClient::onDisconnected);
    connect(tcpSocket, &QTcpSocket::readyRead, this, &TcpClient::onReadyRead);
    connect(tcpSocket, &QTcpSocket::errorOccurred, this, &TcpClient::onSocketError);
}

QList<TcpClient::Command> TcpClient::commandList() {
    QList<TcpClient::Command> results;
    for (TcpClient::Command result = connectTest; result <= noCommand; result = static_cast<TcpClient::Command>(result + 1)) results.append(result);
    return results;
}

TcpClient::~TcpClient() {
    if (tcpSocket->state() != QAbstractSocket::UnconnectedState)
        tcpSocket->disconnectFromHost();
}

void TcpClient::connectToHost(const QString &host, quint16 port) {
    tcpSocket->connectToHost(host, port);
}

void TcpClient::disconnectFromHost() {
    tcpSocket->disconnectFromHost();
}

void TcpClient::sendMessage(uint32_t serial, Command command, const QString &string, Algorithm algorithm) {
    if (string == "") sendData(serial, command);
    else sendData(serial, command, string.toUtf8(), algorithm);
}

void TcpClient::sendData(uint32_t serial, Command command, const QByteArray &data, Algorithm algorithm) {
    QByteArray result;
    result.append('\xEC');
    result.append('\xCE');
    result.append(static_cast<uint8_t>(serial & 0xFF));
    result.append(command);
    result.append(algorithm);

    QByteArray resultData;
    for (uint32_t i = 0; i < data.length(); i++) {
        if (data.at(i) == '\xEC' || data.at(i) == '\xCE' || data.at(i) == '\xAA') {
            resultData.append('\xAA');
            resultData.append(data.at(i) ^ '\xAA');
        } else resultData.append(data.at(i));
    }

    uint32_t dataLength = static_cast<uint32_t>(resultData.length());
    result.append(static_cast<char>((dataLength >> 24) & 0xFF));
    result.append(static_cast<char>((dataLength >> 16) & 0xFF));
    result.append(static_cast<char>((dataLength >> 8)  & 0xFF));
    result.append(static_cast<char>(dataLength & 0xFF));

    result.append(resultData);

    result.append(static_cast<char>(crc16Modbus(resultData) & 0xFF));
    result.append(static_cast<char>((crc16Modbus(resultData) >> 8) & 0xFF));

    result.append('\xCE');
    result.append('\xEC');

    if (tcpSocket->state() == QAbstractSocket::ConnectedState) {
        tcpSocket->write(result);
        tcpSocket->flush();
    }
}


void TcpClient::sendData(uint32_t serial, Command command) {
    QByteArray result;
    result.append('\xEC');
    result.append('\xCE');
    result.append(static_cast<uint8_t>(serial & 0xFF));
    result.append(command);
    result.append('\xCE');
    result.append('\xEC');

    if (tcpSocket->state() == QAbstractSocket::ConnectedState) {
        tcpSocket->write(result);
        tcpSocket->flush();
    }
}

void TcpClient::onConnected() {
    emit connected();
}

void TcpClient::onDisconnected() {
    emit disconnected();
}

void TcpClient::onReadyRead() {
    buffer += tcpSocket->readAll();
    while (true)
    {
        int startIndex = buffer.indexOf("\xEC\xCE");
        if (startIndex < 0) break;

        int endIndex = buffer.indexOf("\xCE\xEC", startIndex + 2);
        if (endIndex < 0) break;

        QByteArray frame = buffer.mid(startIndex, endIndex - startIndex + 2);
        buffer = buffer.mid(endIndex + 2);
        emit dataReceived(frame);
    }
}

void TcpClient::onSocketError(QAbstractSocket::SocketError err) {
    emit errorOccurred(tcpSocket->errorString());
}

uint16_t TcpClient::crc16Modbus(const uint8_t *data, uint32_t length) {
    uint16_t crc = 0xFFFF;
    for (uint32_t i = 0; i < length; i++) {
        crc ^= data[i];
        for (uint8_t j = 0; j < 8; j++) {
            if (crc & 1)
                crc = (crc >> 1) ^ 0xA001;
            else
                crc >>= 1;
        }
    }
    return crc;
}

uint16_t TcpClient::crc16Modbus(const QByteArray &data) {
    return crc16Modbus(reinterpret_cast<const uint8_t*>(data.constData()), static_cast<uint32_t>(data.size()));
}

QByteArray TcpClient::verifyFrame(const QByteArray &frame) {
    if (frame.size() < 2 + 1 + 1 + 1 + 4 + 2 + 2) return frame;

    uint32_t dataLength;
    QDataStream dataStream(frame.mid(5, 4));
    dataStream.setByteOrder(QDataStream::BigEndian);
    dataStream >> dataLength;

    if (frame.size() != 2 + 1 + 1 + 1 + 4 + dataLength + 2 + 2) return QByteArray();

    QByteArray data = frame.mid(9, dataLength);
    QByteArray crc = frame.mid(9 + dataLength, 2);

    uint8_t crcLow  = static_cast<uint8_t>(crc[0]);
    uint8_t crcHigh = static_cast<uint8_t>(crc[1]);
    uint16_t recvCrc = (static_cast<uint16_t>(crcHigh) << 8) | crcLow;

    if (recvCrc == crc16Modbus(data)) return data;
    return QByteArray();
}

Q_INVOKABLE TcpClient::Command TcpClient::getCommand(const QByteArray &frame) const {
    switch (static_cast<uint8_t>(frame.at(3))) {
    case 0x00:
        return connectTest;
    case 0x01:
        return emailAsk;
    case 0x02:
        return emailVerifyCodeRequest;
    case 0x03:
        return emailVerifyRequest;
    case 0x04:
        return registerRequest;
    case 0x05:
        return loginRequest;
    default:
        return noCommand;
    }
}

QList<QStringList> TcpClient::getJson(const QByteArray &frame) {
    QByteArray data = verifyFrame(frame);
    quint8 byte;
    QDataStream dataStream(frame.mid(4, 1));
    dataStream >> byte;
    uint32_t algorithm = (uint32_t)byte;

    QByteArray resultData;
    for (uint32_t i = 0; i < data.length(); i++) {
        if (data.at(i) == '\xAA') resultData.append(data.at(++i) ^ '\xAA');
        else resultData.append(data.at(i));
    }

    switch (algorithm) {
    case 0:
        break;
    default:
        break;
    }

    JSON json;
    return json.getJson(resultData);
}