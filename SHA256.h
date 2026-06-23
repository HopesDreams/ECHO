#ifndef SHA256_H
#define SHA256_H

#include <QString>
#include <QByteArray>

class SHA256
{
public:
    SHA256();
    QString getSHA256(const QString &text);
};

#endif // SHA256_H
