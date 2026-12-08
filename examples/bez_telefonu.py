# Program jezdzi sam, a telefon tylko zmienia predkosc, kiedy jest podlaczony.
# keep=True (domyslne): po rozlaczeniu suwak zostaje na ostatniej wartosci.
from pybricks.iodevices import PhonePad
from pybricks.parameters import Port
from pybricks.pupdevices import DCMotor
from pybricks.tools import wait

motor = DCMotor(Port.A)
pad = PhonePad()

while True:
    pad.update()
    # 40 to predkosc, zanim telefon cokolwiek wysle.
    motor.dc(pad.value("gaz", 40))
    wait(10)
