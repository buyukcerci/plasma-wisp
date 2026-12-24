# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Stand-in for ki18n's QML functions (KLocalizedQmlContext), for tests that
load the wisp's QML without Plasma: the texts as they are in the source, with
their arguments put in.

It goes on the QML context, as Plasma's does, and not into JavaScript's
global object: a ".pragma library" script has no context and must fail here
as it does in Plasma.
"""

from PySide6.QtCore import QObject, Slot


def _filled(text, args):
    for number, value in enumerate(args, 1):
        if isinstance(value, float) and value.is_integer():
            value = int(value)
        text = text.replace(f"%{number}", str(value))
    return text


def _slots(texts):
    """Slots for a function with this many text arguments and up to four more."""
    def decorate(function):
        for more in range(5):
            function = Slot(*[str] * texts, *["QVariant"] * more, result=str)(function)
        return function
    return decorate


class I18n(QObject):
    @_slots(1)
    def i18n(self, text, *args):
        return _filled(text, args)

    @_slots(2)
    def i18nc(self, context, text, *args):
        return _filled(text, args)

    @_slots(2)
    def i18np(self, singular, plural, *args):
        return _filled(singular if args[0] == 1 else plural, args)

    @_slots(3)
    def i18ncp(self, context, singular, plural, *args):
        return _filled(singular if args[0] == 1 else plural, args)

    @_slots(2)
    def i18nd(self, domain, text, *args):
        return _filled(text, args)

    @_slots(3)
    def i18ndc(self, domain, context, text, *args):
        return _filled(text, args)

    @_slots(4)
    def i18ndcp(self, domain, context, singular, plural, *args):
        return _filled(singular if args[0] == 1 else plural, args)


def install(engine):
    """Gives the engine's root context the functions."""
    functions = I18n(engine)
    engine.rootContext().setContextObject(functions)
    return functions
