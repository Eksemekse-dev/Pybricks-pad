# SPDX-License-Identifier: MIT
# Copyright (c) 2026 pybricks-pad

"""pybricks.iodevices.PhonePad: control the hub from an iPhone."""

from pybricks.iodevices import _PhoneLink
from pybricks.tools import StopWatch


class _Control:
    def __init__(self):
        self.value = 0
        self.presses = 0
        self.releases = 0
        self.since = 0
        self.long_done = True
        self.press = None
        self.release = None
        self.hold = None
        self.change = None
        self.long = None
        self.long_ms = 0


class PhonePad:
    """On-screen buttons and sliders of the PybricksPad iPhone app.

    required: wait for the phone at start and pause in update() while it is
        gone. Otherwise the program keeps running without the phone.
    keep: sliders keep their last value after the phone disconnects. By
        default True when the phone is optional, False when it is required.
    on_connect, on_disconnect: functions without arguments.
    """

    def __init__(self, required=False, keep=None, on_connect=None, on_disconnect=None):
        if keep is None:
            keep = not required
        self._link = _PhoneLink(keep)
        self._required = required
        self._on_connect = on_connect
        self._on_disconnect = on_disconnect
        self._controls = {}
        self._seen = {}
        self._clock = StopWatch()
        self._was_connected = False
        if required:
            self.wait_connected()

    def connected(self):
        return self._link.connected()

    def wait_connected(self):
        while not self._link.connected():
            self._link.sleep(20)

    def value(self, name, default=0):
        """Slider position (-100 to 100), or 1/0 for a button."""
        value = self._link.get(name)[0]
        return default if value is None else value

    def pressed(self, name):
        return bool(self._link.get(name)[0])

    def was_pressed(self, name):
        """True once for every new press."""
        presses = self._link.get(name)[1]
        new = presses != self._seen.get(name, 0)
        self._seen[name] = presses
        return new

    def _bind(self, name, event, function):
        # Works both as pad.on_press("a", f) and as @pad.on_press("a").
        def bind(function):
            if name not in self._controls:
                self._controls[name] = _Control()
            setattr(self._controls[name], event, function)
            return function

        return bind if function is None else bind(function)

    def on_press(self, name, function=None):
        return self._bind(name, "press", function)

    def on_release(self, name, function=None):
        return self._bind(name, "release", function)

    def on_hold(self, name, function=None):
        """Called on every update() while the button is held."""
        return self._bind(name, "hold", function)

    def on_change(self, name, function=None):
        """Called with the new value when a slider moves."""
        return self._bind(name, "change", function)

    def on_long_press(self, name, function=None, time=600):
        """Called once after the button has been held for `time` ms."""
        bind = self._bind(name, "long", None)

        def bind_long(function):
            bind(function)
            self._controls[name].long_ms = time
            return function

        return bind_long if function is None else bind_long(function)

    def _dispatch(self, name, c):
        value, presses, releases = self._link.get(name)
        value = value or 0
        pressed = presses != c.presses
        released = releases != c.releases
        changed = value != c.value
        c.presses = presses
        c.releases = releases
        c.value = value

        # Released and pressed again since the last update: release goes first.
        if released and value and c.release:
            c.release()
        if pressed:
            c.since = self._clock.time()
            c.long_done = False
            if c.press:
                c.press()
        if changed and c.change:
            c.change(value)
        if value:
            if c.hold:
                c.hold()
            if c.long and not c.long_done and self._clock.time() - c.since >= c.long_ms:
                c.long_done = True
                c.long()
        if released and not value and c.release:
            c.release()

    def _check_connection(self):
        connected = self._link.connected()
        changed = connected != self._was_connected
        self._was_connected = connected
        return connected, changed

    def update(self):
        """Runs the handlers. Call this often, for example in a loop."""
        connected, changed = self._check_connection()
        if changed and connected and self._on_connect:
            self._on_connect()
        for name, control in self._controls.items():
            self._dispatch(name, control)
        if changed and not connected and self._on_disconnect:
            self._on_disconnect()
        if self._required and not connected:
            self.wait_connected()

    def run(self, interval=10):
        """Handles the pad until the program is stopped."""
        while True:
            self.update()
            self._link.sleep(interval)

    def close(self):
        self._link.close()
