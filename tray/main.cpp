// SPDX-License-Identifier: GPL-3.0-or-later
//
// caelestia-torrent-tray: minimal StatusNotifierItem + com.canonical.dbusmenu
// publisher. Commands are forwarded to the running Quickshell instance over
// IPC, so this helper never touches the engine itself.

#include <QCoreApplication>
#include <QDBusAbstractAdaptor>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusVariant>
#include <QDBusVirtualObject>
#include <QEventLoop>
#include <QStringList>
#include <QProcess>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>

#include <csignal>
#include <cstdio>
#include <unistd.h>

namespace {

constexpr int kMenuItemShow = 1;
constexpr int kMenuItemPause = 2;
constexpr int kMenuItemResume = 3;
constexpr int kMenuItemQuit = 4;

struct LayoutItem {
    int id = 0;
    QVariantMap properties;
    QList<QVariant> children;
};

struct GroupProperty {
    int id = 0;
    QVariantMap properties;
};

QDBusArgument &operator<<(QDBusArgument &arg, const LayoutItem &item) {
    arg.beginStructure();
    arg << item.id << item.properties;
    arg.beginArray(QMetaType::fromType<QDBusVariant>());
    for (const QVariant &child : item.children)
        arg << QDBusVariant(child);
    arg.endArray();
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, LayoutItem &item) {
    arg.beginStructure();
    arg >> item.id >> item.properties;
    arg.beginArray();
    while (!arg.atEnd()) {
        QVariant child;
        arg >> child;
        item.children.append(child);
    }
    arg.endArray();
    arg.endStructure();
    return arg;
}

QDBusArgument &operator<<(QDBusArgument &arg, const GroupProperty &item) {
    arg.beginStructure();
    arg << item.id << item.properties;
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, GroupProperty &item) {
    arg.beginStructure();
    arg >> item.id >> item.properties;
    arg.endStructure();
    return arg;
}

QString g_configPath;

void runCommand(const QString &command) {
    QStringList args;
    if (!g_configPath.isEmpty())
        args << "-p" << g_configPath;
    args << "ipc" << "call" << "--" << "caelestia-torrent" << command;
    const QString qs = QStandardPaths::findExecutable(QStringLiteral("qs"));
    if (qs.isEmpty() || !QProcess::startDetached(qs, args))
        qWarning("caelestia-torrent-tray: cannot run qs for %s", qPrintable(command));
}

QVariantMap menuProperties(int id) {
    if (id == 0)
        return {{"children-display", "submenu"}};
    const QString label = id == kMenuItemShow   ? "Show / Hide"
                          : id == kMenuItemPause ? "Pause all"
                          : id == kMenuItemResume ? "Resume all"
                                                  : "Quit Caelestia Torrent";
    return {
        {"label", label},
        {"enabled", true},
        {"visible", true},
        {"type", "standard"},
    };
}

QList<QVariant> menuChildren() {
    QList<QVariant> children;
    for (int id : {kMenuItemShow, kMenuItemPause, kMenuItemResume, kMenuItemQuit}) {
        LayoutItem item;
        item.id = id;
        item.properties = menuProperties(id);
        children.append(QVariant::fromValue(item));
    }
    return children;
}

// The portal hands the chooser's result to a Request object as a signal, so
// the helper is one blocking D-Bus call plus a wait for that reply.
class PortalPicker : public QObject {
    Q_OBJECT

public:
    bool done = false;
    uint result = 2;
    QStringList uris;

public slots:
    void Response(uint response, const QVariantMap &results) {
        done = true;
        result = response;
        uris = results.value(QStringLiteral("uris")).toStringList();
        emit answered();
    }

signals:
    void answered();
};

// Signature is the one FreshGram and other desktop apps show: the GTK portal
// dialog, not a toolkit-drawn substitute. Empty parent window = standalone.
int pickPaths(const QString &title, const QString &startDir, bool directory) {
    const QString service = QStringLiteral("org.freedesktop.portal.Desktop");
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        qWarning("caelestia-torrent-tray: picker: no session bus");
        return 1;
    }

    // Request path is fixed by the caller's unique name and the token, so the
    // reply signal is subscribed before the call that may emit it.
    const QString token = QStringLiteral("caelestia_torrent_%1").arg(QCoreApplication::applicationPid());
    QString sender = bus.baseService().mid(1);
    sender.replace(QLatin1Char('.'), QLatin1Char('_'));
    const QString path = QStringLiteral("/org/freedesktop/portal/desktop/request/%1/%2").arg(sender, token);

    PortalPicker picker;
    QEventLoop loop;
    if (!bus.connect(service, path, QStringLiteral("org.freedesktop.portal.Request"), QStringLiteral("Response"),
                     &picker, SLOT(Response(uint, QVariantMap))))
        qWarning("caelestia-torrent-tray: picker: cannot subscribe to %s", qPrintable(path));
    QObject::connect(&picker, &PortalPicker::answered, &loop, &QEventLoop::quit);
    QTimer timeout;
    timeout.setSingleShot(true);
    QObject::connect(&timeout, &QTimer::timeout, &loop, &QEventLoop::quit);
    timeout.start(600000);

    QVariantMap options;
    options.insert(QStringLiteral("handle_token"), token);
    options.insert(QStringLiteral("multiple"), !directory);
    if (directory)
        options.insert(QStringLiteral("directory"), true);
    if (!startDir.isEmpty())
        options.insert(QStringLiteral("current_folder"), (startDir + QLatin1Char('\0')).toUtf8());

    QDBusMessage call = QDBusMessage::createMethodCall(
        service, QStringLiteral("/org/freedesktop/portal/desktop"),
        QStringLiteral("org.freedesktop.portal.FileChooser"), QStringLiteral("OpenFile"));
    call << QString() << title << options;
    QDBusMessage reply = bus.call(call);
    // Portal 1.22 moved Open to OpenFile; older ones only know Open.
    if (reply.type() != QDBusMessage::ReplyMessage
        && reply.errorName() == QLatin1String("org.freedesktop.DBus.Error.UnknownMethod")) {
        QDBusMessage legacy = QDBusMessage::createMethodCall(
            service, QStringLiteral("/org/freedesktop/portal/desktop"),
            QStringLiteral("org.freedesktop.portal.FileChooser"), QStringLiteral("Open"));
        legacy << QString() << title << options;
        reply = bus.call(legacy);
    }
    if (reply.type() != QDBusMessage::ReplyMessage) {
        qWarning("caelestia-torrent-tray: picker: %s", qPrintable(reply.errorMessage()));
        return 1;
    }

    loop.exec();
    if (!picker.done || picker.result != 0)
        return 1;

    QStringList paths;
    for (const QString &uri : picker.uris) {
        const QString local = QUrl(uri).toLocalFile();
        if (!local.isEmpty())
            paths.append(local);
    }
    const QByteArray out = paths.join(QLatin1Char('\n')).toUtf8() + '\n';
    std::fwrite(out.constData(), 1, size_t(out.size()), stdout);
    std::fflush(stdout);
    return 0;
}

class SniAdaptor : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.StatusNotifierItem")
    Q_PROPERTY(QString Category READ category CONSTANT)
    Q_PROPERTY(QString Id READ id CONSTANT)
    Q_PROPERTY(QString Title READ title CONSTANT)
    Q_PROPERTY(QString Status READ status CONSTANT)
    Q_PROPERTY(QString IconName READ iconName CONSTANT)
    Q_PROPERTY(bool ItemIsMenu READ itemIsMenu CONSTANT)
    Q_PROPERTY(QDBusObjectPath Menu READ menu CONSTANT)

public:
    explicit SniAdaptor(QObject *parent) : QDBusAbstractAdaptor(parent) {}

    QString category() const { return QStringLiteral("ApplicationStatus"); }
    QString id() const { return QStringLiteral("caelestia-torrent"); }
    QString title() const { return QStringLiteral("Caelestia Torrent"); }
    QString status() const { return QStringLiteral("Active"); }
    QString iconName() const { return QStringLiteral("caelestia-torrent"); }
    bool itemIsMenu() const { return false; }
    QDBusObjectPath menu() const { return QDBusObjectPath(QStringLiteral("/MenuBar")); }

public slots:
    void Activate(int, int) { runCommand(QStringLiteral("toggle")); }
    void SecondaryActivate(int, int) {}
    void ContextMenu(int, int) {}
    void Scroll(int, const QString &) {}

signals:
    void NewIcon();
    void NewStatus(const QString &status);
    void NewToolTip();
};

class MenuObject : public QDBusVirtualObject {
public:
    explicit MenuObject(QObject *parent = nullptr) : QDBusVirtualObject(parent) {}

    QString introspect(const QString &path) const override {
        if (path != QLatin1String("/MenuBar"))
            return {};
        return QStringLiteral(R"XML(<!DOCTYPE node PUBLIC "-//freedesktop//DTD D-BUS Object Introspection 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/introspect.dtd">
<node>
  <interface name="com.canonical.dbusmenu">
    <property name="Version" type="u" access="read"/>
    <property name="TextDirection" type="s" access="read"/>
    <property name="Status" type="s" access="read"/>
    <property name="IconThemePath" type="as" access="read"/>
    <method name="GetLayout">
      <arg type="u" direction="in"/><arg type="i" direction="in"/><arg type="as" direction="in"/>
      <arg type="u" direction="out"/><arg type="(ia{sv}av)" direction="out"/>
    </method>
    <method name="GetGroupProperties">
      <arg type="ai" direction="in"/><arg type="as" direction="in"/>
      <arg type="a(ia{sv})" direction="out"/>
    </method>
    <method name="GetProperty">
      <arg type="i" direction="in"/><arg type="s" direction="in"/>
      <arg type="v" direction="out"/>
    </method>
    <method name="Event">
      <arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="in"/><arg type="u" direction="in"/>
    </method>
    <method name="EventGroup">
      <arg type="a(isvu)" direction="in"/><arg type="ai" direction="out"/>
    </method>
    <method name="AboutToShow">
      <arg type="i" direction="in"/><arg type="b" direction="out"/>
    </method>
    <method name="AboutToShowGroup">
      <arg type="ai" direction="in"/><arg type="ai" direction="out"/><arg type="ai" direction="out"/>
    </method>
    <signal name="LayoutUpdated"><arg type="u"/><arg type="i"/></signal>
    <signal name="ItemsPropertiesUpdated"><arg type="a(ia{sv})"/><arg type="a(ias)"/></signal>
  </interface>
</node>)XML");
    }

    bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override {
        if (message.interface() == QLatin1String("org.freedesktop.DBus.Properties")) {
            return handleProperties(message, connection);
        }

        if (message.interface() != QLatin1String("com.canonical.dbusmenu"))
            return false;

        const QString member = message.member();
        if (member == QLatin1String("GetLayout")) {
            LayoutItem root;
            root.id = 0;
            root.properties = menuProperties(0);
            root.children = menuChildren();

            QDBusMessage reply = message.createReply();
            reply << QVariant::fromValue<uint>(3) << QVariant::fromValue(root);
            connection.send(reply);
            return true;
        }

        if (member == QLatin1String("GetGroupProperties") || member == QLatin1String("GetProperty")) {
            const QList<QVariant> args = message.arguments();
            const QList<int> ids = member == QLatin1String("GetProperty")
                                       ? QList<int>{args.value(0).toInt()}
                                       : qdbus_cast<QList<int>>(args.value(0));
            QList<GroupProperty> out;
            for (int id : ids) {
                GroupProperty item;
                item.id = id;
                item.properties = menuProperties(id);
                out.append(item);
            }

            QDBusMessage reply = message.createReply();
            if (member == QLatin1String("GetProperty")) {
                const QString name = args.value(1).toString();
                reply << QVariant::fromValue(QDBusVariant(menuProperties(ids.value(0)).value(name)));
            } else {
                reply << QVariant::fromValue(out);
            }
            connection.send(reply);
            return true;
        }

        if (member == QLatin1String("Event") || member == QLatin1String("EventGroup")) {
            if (member == QLatin1String("Event")) {
                const int id = message.arguments().value(0).toInt();
                const QString event = message.arguments().value(1).toString();
                if (event == QLatin1String("clicked"))
                    activate(id);
            } else {
                const QVariantList events = message.arguments().value(0).toList();
                for (const QVariant &entry : events) {
                    const QVariantList fields = entry.toList();
                    if (fields.value(1).toString() == QLatin1String("clicked"))
                        activate(fields.value(0).toInt());
                }
            }
            connection.send(message.createReply());
            return true;
        }

        if (member == QLatin1String("AboutToShow")) {
            QDBusMessage reply = message.createReply();
            reply << QVariant::fromValue(false);
            connection.send(reply);
            return true;
        }

        if (member == QLatin1String("AboutToShowGroup")) {
            QDBusMessage reply = message.createReply();
            reply << QVariant::fromValue(QList<int>{}) << QVariant::fromValue(QList<int>{});
            connection.send(reply);
            return true;
        }

        return false;
    }

private:
    static void activate(int id) {
        switch (id) {
        case kMenuItemShow:
            runCommand(QStringLiteral("toggle"));
            break;
        case kMenuItemPause:
            runCommand(QStringLiteral("pauseAll"));
            break;
        case kMenuItemResume:
            runCommand(QStringLiteral("resumeAll"));
            break;
        case kMenuItemQuit:
            runCommand(QStringLiteral("quit"));
            break;
        default:
            break;
        }
    }

    bool handleProperties(const QDBusMessage &message, const QDBusConnection &connection) {
        QVariantMap all{
            {"Version", QVariant::fromValue<uint>(3)},
            {"TextDirection", QStringLiteral("ltr")},
            {"Status", QStringLiteral("normal")},
            {"IconThemePath", QStringList{}},
        };
        QDBusMessage reply = message.createReply();
        if (message.member() == QLatin1String("GetAll")) {
            reply << all;
        } else if (message.member() == QLatin1String("Get")) {
            const QString name = message.arguments().value(1).toString();
            if (!all.contains(name)) {
                connection.send(message.createErrorReply(QDBusError::UnknownProperty, name));
                return true;
            }
            reply << QVariant::fromValue(QDBusVariant(all.value(name)));
        } else {
            return false;
        }
        connection.send(reply);
        return true;
    }
};

} // namespace

int main(int argc, char *argv[]) {
    QCoreApplication app(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("caelestia-torrent-tray"));

    qDBusRegisterMetaType<LayoutItem>();
    qDBusRegisterMetaType<GroupProperty>();

    int parentPid = 0;
    const QStringList args = app.arguments();
    for (int i = 1; i < args.size(); ++i) {
        if (args.at(i) == QLatin1String("--parent") && i + 1 < args.size())
            parentPid = args.at(++i).toInt();
        else if (args.at(i) == QLatin1String("--config") && i + 1 < args.size())
            g_configPath = args.at(++i);
    }

    // Before the tray item exists: the picker is a separate short-lived
    // process and must not register a second menu icon.
    const int pickIndex = args.indexOf(QStringLiteral("--pick-files"));
    if (pickIndex >= 0)
        return pickPaths(args.value(pickIndex + 1), args.value(pickIndex + 2), false);
    const int folderIndex = args.indexOf(QStringLiteral("--pick-folder"));
    if (folderIndex >= 0)
        return pickPaths(args.value(folderIndex + 1), args.value(folderIndex + 2), true);

    const QString serviceName = QStringLiteral("org.kde.StatusNotifierItem-%1-1").arg(QCoreApplication::applicationPid());
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        qWarning("caelestia-torrent-tray: no session bus");
        return 1;
    }

    QObject sniObject;
    auto *sniAdaptor = new SniAdaptor(&sniObject);
    Q_UNUSED(sniAdaptor);

    MenuObject menu;

    if (!bus.registerService(serviceName)) {
        qWarning("caelestia-torrent-tray: cannot own %s", qPrintable(serviceName));
        return 1;
    }
    if (!bus.registerObject(QStringLiteral("/StatusNotifierItem"), &sniObject, QDBusConnection::ExportAdaptors)) {
        qWarning("caelestia-torrent-tray: cannot export StatusNotifierItem");
        return 1;
    }
    if (!bus.registerVirtualObject(QStringLiteral("/MenuBar"), &menu, QDBusConnection::SubPath)) {
        qWarning("caelestia-torrent-tray: cannot export MenuBar");
        return 1;
    }

    auto registerToWatcher = [&serviceName]() {
        QDBusMessage call = QDBusMessage::createMethodCall(
            QStringLiteral("org.kde.StatusNotifierWatcher"),
            QStringLiteral("/StatusNotifierWatcher"),
            QStringLiteral("org.kde.StatusNotifierWatcher"),
            QStringLiteral("RegisterStatusNotifierItem"));
        call << serviceName;
        QDBusConnection::sessionBus().call(call, QDBus::NoBlock);
    };
    registerToWatcher();

    QTimer watcherRetry;
    watcherRetry.setInterval(3000);
    QObject::connect(&watcherRetry, &QTimer::timeout, registerToWatcher);
    watcherRetry.start();

    if (parentPid > 0) {
        auto *parentWatch = new QTimer(&app);
        parentWatch->setInterval(2000);
        QObject::connect(parentWatch, &QTimer::timeout, [parentPid]() {
            if (::kill(parentPid, 0) != 0)
                QCoreApplication::quit();
        });
        parentWatch->start();
    }

    return app.exec();
}

#include "main.moc"
