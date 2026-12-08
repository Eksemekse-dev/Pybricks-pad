"""Tests the PhonePad class with a fake phone. Run: python3 tests/test_phonepad.py"""

import pathlib
import sys
import types
import unittest

MODULES = pathlib.Path(__file__).parent.parent / "firmware/overlay/bricks/_common/modules"


class FakeLink:
    def __init__(self, keep):
        self.keep = keep
        self.is_connected = False
        self.state = {}
        self.sleeps = 0
        self.on_sleep = None

    def set(self, name, value):
        old, presses, releases = self.state.get(name, (0, 0, 0))
        presses += bool(value) and not old
        releases += bool(old) and not value
        self.state[name] = (value, presses, releases)

    def connected(self):
        return self.is_connected

    def get(self, name):
        return self.state.get(name, (None, 0, 0))

    def sleep(self, ms):
        self.sleeps += 1
        if self.on_sleep:
            self.on_sleep()


class FakeStopWatch:
    now = 0

    def time(self):
        return FakeStopWatch.now


sys.modules["pybricks"] = types.ModuleType("pybricks")
sys.modules["pybricks.iodevices"] = types.SimpleNamespace(_PhoneLink=FakeLink)
sys.modules["pybricks.tools"] = types.SimpleNamespace(StopWatch=FakeStopWatch)
sys.path.insert(0, str(MODULES))

from _phonepad import PhonePad  # noqa: E402


class PhonePadTest(unittest.TestCase):
    def setUp(self):
        FakeStopWatch.now = 0
        self.log = []

    def note(self, text):
        return lambda *args: self.log.append((text, *args))

    def test_press_hold_release(self):
        pad = PhonePad()
        pad.on_press("a", self.note("press"))
        pad.on_hold("a", self.note("hold"))
        pad.on_release("a", self.note("release"))
        pad._link.is_connected = True
        pad._link.set("a", 1)
        pad.update()
        pad.update()
        pad._link.set("a", 0)
        pad.update()
        self.assertEqual(self.log, [("press",), ("hold",), ("hold",), ("release",)])

    def test_short_tap_between_updates(self):
        pad = PhonePad()
        pad.on_press("a", self.note("press"))
        pad.on_release("a", self.note("release"))
        pad._link.set("a", 1)
        pad._link.set("a", 0)
        pad.update()
        self.assertEqual(self.log, [("press",), ("release",)])

    def test_long_press_once(self):
        pad = PhonePad()

        @pad.on_long_press("a", time=500)
        def long():
            self.log.append("long")

        pad._link.set("a", 1)
        for now in (0, 400, 500, 900):
            FakeStopWatch.now = now
            pad.update()
        self.assertEqual(self.log, ["long"])

    def test_slider(self):
        pad = PhonePad()
        pad.on_change("s", self.note("change"))
        self.assertEqual(pad.value("s", 30), 30)
        pad._link.set("s", -70)
        pad.update()
        pad.update()
        self.assertEqual(pad.value("s", 30), -70)
        self.assertEqual(self.log, [("change", -70)])

    def test_was_pressed(self):
        pad = PhonePad()
        pad._link.set("a", 1)
        self.assertTrue(pad.was_pressed("a"))
        self.assertFalse(pad.was_pressed("a"))

    def test_optional_phone_does_not_block(self):
        pad = PhonePad(on_disconnect=self.note("bye"))
        pad._link.is_connected = True
        pad.update()
        pad._link.is_connected = False
        pad.update()
        pad.update()
        self.assertEqual(self.log, [("bye",)])
        self.assertEqual(pad._link.sleeps, 0)
        self.assertTrue(pad._link.keep)

    def test_required_phone_blocks_until_back(self):
        links = []

        class Link(FakeLink):
            def __init__(self, keep):
                super().__init__(keep)
                self.on_sleep = lambda: setattr(self, "is_connected", True)
                links.append(self)

        module = sys.modules["_phonepad"]
        module._PhoneLink, original = Link, module._PhoneLink
        try:
            pad = PhonePad(required=True, on_disconnect=self.note("bye"))
            pad.update()
            links[0].is_connected = False
            pad.update()
        finally:
            module._PhoneLink = original
        self.assertTrue(links[0].is_connected)
        self.assertFalse(links[0].keep)
        self.assertEqual(self.log, [("bye",)])


if __name__ == "__main__":
    unittest.main()
