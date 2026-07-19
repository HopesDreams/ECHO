#include "../include/HASH.h"

HASH::HASH(QObject *parent)
    : QObject{parent}
{}


QByteArray HASH::generateSalt(uint32_t length) {
    QByteArray salt(length, 0);
    for (uint32_t i = 0; i < length; ++i)
        salt[i] = static_cast<char>(QRandomGenerator::global()->bounded(0, 256));
    return salt;
}

QString HASH::getHash(const QString &hashPassword) {
    QString result = NULL;
    QStringList parts = hashPassword.split('$', Qt::SkipEmptyParts);
    if (parts.size() >= 5) result = parts[4];
    return result;
}
#include <QDebug>
QString HASH::hashPassword(const QString &password, const QString &salt, argon2_type mode) {
    QByteArray passwordBytes = password.toUtf8();
    QByteArray saltByteArray;
    if (salt.isEmpty()) saltByteArray = generateSalt(saltLength);
    else saltByteArray = salt.toUtf8();

    if (saltByteArray.size() < 8) {
        int saltByteArraySize = saltByteArray.size();
        for (int i = 0; i < saltByteArray.size(); i++) {
            saltByteArray.append(saltByteArray.at(i));
            if (++saltByteArraySize >= 8) break;
        }
    }

    const size_t encodeBufferLength = argon2_encodedlen(
        tCost, mCost, parallelism,
        saltByteArray.size(), hashLength, static_cast<argon2_type>(mode)
    );
    char* encoded = new char[encodeBufferLength]{};

    int ret = argon2_hash(
        tCost,
        mCost,
        parallelism,
        passwordBytes.constData(), passwordBytes.size(),
        saltByteArray.constData(), saltByteArray.size(),
        nullptr, hashLength,
        encoded, encodeBufferLength,
        static_cast<argon2_type>(mode),
        ARGON2_VERSION_13
    );

    QString result;
    if (ret == ARGON2_OK) result = QString::fromUtf8(encoded);

    delete[] encoded;
    return result;
}

bool HASH::verifyPassword(const QString &password, const QString &encodeHash, argon2_type mode) {
    QByteArray passwordBytes = password.toUtf8();
    QByteArray hashBuf = encodeHash.toUtf8();

    int ret = argon2_verify(
        hashBuf.constData(),
        passwordBytes.constData(),
        passwordBytes.size(),
        mode
    );

    return ret == ARGON2_OK;
}

QString HASH::stringXor(const QString &string1, const QString &string2) {
    QByteArray byteArray1 = string1.toUtf8();
    int size1 = byteArray1.size();
    QByteArray byteArray2 = string2.toUtf8();
    int size2 = byteArray2.size();
    if (!size1 || !size2) return QString();
    int maxSize = size1 > size2 ? size1 : size2;
    QByteArray result;
    for (int i = 0; i < maxSize; i++)
        result.append(byteArray1[i % size1] ^ byteArray2[i % size2]);
    return QString(result);
}