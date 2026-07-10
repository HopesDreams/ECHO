#include "../include/XML.h"

XML::XML(QObject *parent)
    : QObject{parent}
{}

QList<QStringList> XML::getXmlByTagName(const QString &path, const QString &tagName) {
    QFile file(path);
    QList<QStringList> result;
    if (file.open(QIODevice::ReadOnly)) {
        QDomDocument document;
        if (document.setContent(&file)) {
            file.close();
            QDomElement element = document.documentElement().elementsByTagName(tagName).at(0).toElement();
            QDomNodeList nodeList = element.childNodes();
            for (int i = 0; i < nodeList.count(); i++) {
                QStringList stringList;
                stringList.append(nodeList.at(i).toElement().tagName());
                stringList.append(nodeList.at(i).toElement().text());
                result.append(stringList);
            }
        }
    }
    return result;
}

QString XML::getXmlByAttribute(const QString &path, const QString &attribute) {
    QFile file(path);
    QString result;
    if (file.open(QIODevice::ReadOnly)) {
        QDomDocument document;
        if (document.setContent(&file)) {
            file.close();
            result = document.documentElement().elementsByTagName(attribute).at(0).toElement().text();
        }
    }
    return result;
}