# Program czeka na telefon, a po rozlaczeniu zatrzymuje sie i czeka dalej.
from pybricks.iodevices import PhonePad
from pybricks.parameters import Color, Port
from pybricks.pupdevices import Motor
from pybricks.hubs import ThisHub

hub = ThisHub()
motor = Motor(Port.A)

pad = PhonePad(
    required=True,
    on_connect=lambda: hub.light.on(Color.GREEN),
    on_disconnect=motor.stop,
)

# Przytrzymanie: funkcja wykonuje sie tak dlugo, jak trzymasz przycisk.
pad.on_hold("klakson", lambda: motor.dc(80))
pad.on_release("klakson", motor.stop)

# Dlugie wcisniecie: raz po 1 sekundzie.
pad.on_long_press("swiatla", lambda: hub.light.on(Color.RED), time=1000)

# Suwak: funkcja dostaje nowa wartosc przy kazdym ruchu.
pad.on_change("gaz", motor.dc)

pad.run()
