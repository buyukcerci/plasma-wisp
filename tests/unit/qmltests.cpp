/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include <KLocalizedQmlContext>
#include <KLocalizedString>

#include <QQmlContext>
#include <QQmlEngine>
#include <QtQuickTest>

#include <clocale>
#include <cstdlib>

/*
 * Gives the tests i18n() as Plasma gives it to a plasmoid: on the QML
 * context. A script that is a ".pragma library" has no context, so it fails
 * here as it would there.
 */
class Setup : public QObject
{
    Q_OBJECT

public Q_SLOTS:
    void applicationAvailable()
    {
        // gettext translates nothing in the C locale, which is what is left
        // when the system lacks the one asked for (a container, a build
        // machine). Any other will do, as LANGUAGE names the language.
        const bool english = qgetenv("LANGUAGE").startsWith("en");
        if (!english && qstrcmp(setlocale(LC_MESSAGES, nullptr), "C") == 0 && !setlocale(LC_MESSAGES, "en_US.UTF-8")) {
            qWarning("Skipped: this system has neither this language's locale nor en_US.UTF-8.");
            std::exit(77); // CTest's word for "skipped" (SKIP_RETURN_CODE)
        }
    }

    void qmlEngineAvailable(QQmlEngine *engine)
    {
        // The catalogs as built, not the ones of an installed wisp.
        KLocalizedString::addDomainLocaleDir("plasma_applet_io.github.buyukcerci.plasmawisp", QStringLiteral(WISP_LOCALE_DIR));
        KLocalizedString::addDomainLocaleDir("akonadi_newmailnotifier_agent", QStringLiteral(NOTIFIER_LOCALE_DIR));
        auto *context = new KLocalizedQmlContext(engine);
        context->setTranslationDomain(QStringLiteral("plasma_applet_io.github.buyukcerci.plasmawisp"));
        engine->rootContext()->setContextObject(context);
    }
};

QUICK_TEST_MAIN_WITH_SETUP(plasmawisp, Setup)

#include "qmltests.moc"
