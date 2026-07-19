#ifndef HASH_H
#define HASH_H

#include <QObject>
#include <QRandomGenerator>

#if defined(_WIN32) || defined(_WIN64)
#include <argon2_win.h>
#elif defined(__linux__) || defined(__unix__) || defined(__unix)
#include <argon2_linux.h>
#endif

class HASH : public QObject
{
    Q_OBJECT

public:
    explicit HASH(QObject *parent = nullptr);

    uint32_t mCost = 1 << 12;
    uint32_t tCost = 3;
    uint32_t parallelism = 2;

    // 实际字符数 y = 字节数 x * 8 / 6
    // 此处 24 字节，实际为 24 * 8 / 6 = 32 字符
    uint32_t hashLength = 24;
    uint32_t saltLength = 16;

public slots:
    QByteArray generateSalt(uint32_t length);
    QString getHash(const QString &hashPassword);
    QString hashPassword(const QString &password, const QString &salt = NULL, ::argon2_type mode = ::Argon2_id);
    bool verifyPassword(const QString &password, const QString &encodeHash, ::argon2_type mode = ::Argon2_id);
    QString stringXor(const QString &string1, const QString &string2);
};

#endif // HASH_H
