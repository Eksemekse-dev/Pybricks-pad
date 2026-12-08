# Auto sterowane telefonem. Dziala tez bez telefonu.
# Port A: naped, port B: skret (silnik z czujnikiem obrotu, np. Technic L).
# Zwykly silnik bez czujnika (np. kolejowy) to DCMotor zamiast Motor.
from pybricks.iodevices import PhonePad
from pybricks.parameters import Port
from pybricks.pupdevices import Motor
from pybricks.tools import wait

naped = Motor(Port.A)
skret = Motor(Port.B)
skret.reset_angle()

pad = PhonePad(required=False, keep=False)


@pad.on_press("klakson")
def klakson():
    print("biiip")


while True:
    pad.update()
    # Suwaki daja liczby od -100 do 100.
    naped.dc(pad.value("gaz"))
    skret.track_target(pad.value("skret") * 60 // 100)
    wait(10)
