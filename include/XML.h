#ifndef XML_H
#define XML_H

#include <QObject>
#include <QFile>
#include <QDomDocument>

class XML : public QObject
{
    Q_OBJECT

public:
    explicit XML(QObject *parent = nullptr);

public slots:
    QList<QStringList> getXmlByTagName(const QString &path, const QString &tagName);
    QString getXmlByAttribute(const QString &path, const QString &attribute);
};

#endif // XML_H
