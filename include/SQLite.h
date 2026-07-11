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
    QList<QStringList> select(const QString &table, const QString &field, const QString &condition);
    void insert(const QString &table, const QString &field, const QString &value);
};

#endif // SQLITE_H
