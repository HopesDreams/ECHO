#ifndef SHA256_H
#define SHA256_H

#include <QObject>
#include <QString>
#include <QByteArray>

class SHA256 : public QObject
{
    Q_OBJECT
public:
    explicit SHA256(QObject *parent = nullptr);
public slots:
    QString getSHA256(const QString &text);
    QString stringXor(const QString &string1, const QString &string2);
};

#endif // SHA256_H
