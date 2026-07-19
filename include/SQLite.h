#ifndef SQLITE_H
#define SQLITE_H

#include <QObject>
#include <QGuiApplication>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QSqlRecord>

class SQLite : public QObject
{
    Q_OBJECT

public:
    explicit SQLite(QObject *parent = nullptr);

    QSqlDatabase database = QSqlDatabase::addDatabase("QSQLITE");
    bool databaseOpened;

public slots:
    void initDatabase();
    QList<QStringList> select(const QString &table, QStringList fields = {}, const QString &condition = NULL, QStringList values = {});
    void insert(const QString &table, QStringList fields, QStringList values);
};

#endif // SQLITE_H
