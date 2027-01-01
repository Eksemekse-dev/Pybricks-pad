# Alarm ruchowy dla SPIKE Prime / Pybricks.
# W aplikacji PybricksPad dodaj trzy zwykle przyciski o nazwach:
# UZBROJ, ROZBROJ i ALARM. Nazwy musza byc identyczne.
#
# UZBROJ: daje 2 sekundy na odlozenie huba, potem wlacza czuwanie.
# Ruch wykrywa IMU (akcelerometr i zyroskop) w hubie.
# ALARM: wlacza sygnal recznie.
# ROZBROJ: wylacza czuwanie i sygnal.
#
# Program dziala na hubie. Telefon sluzy tylko do wysylania polecen.

from pybricks.hubs import ThisHub
from pybricks.iodevices import PhonePad
from pybricks.tools import StopWatch, wait


hub = ThisHub()
pad = PhonePad(required=False, keep=False)
clock = StopWatch()

# Progi mozna dostroic do sposobu zamocowania huba.
ACCELERATION_LIMIT = 1600  # mm/s^2 zmiany wzgledem polozenia poczatkowego
ROTATION_LIMIT = 18        # deg/s
TRIGGER_SAMPLES = 3        # kilka kolejnych probek ogranicza falszywe alarmy

ARM_DELAY = 2000           # czas na odlozenie huba po uzbrojeniu
SAMPLE_INTERVAL = 30       # ms

armed = False
arming = False
arm_at = 0
alarm = False
reference_acceleration = (0, 0, 0)
motion_samples = 0


def disarm():
    global armed, arming, alarm, motion_samples
    armed = False
    arming = False
    alarm = False
    motion_samples = 0
    hub.speaker.beep(500, 100)


def arm():
    global arming, arm_at, alarm, motion_samples
    arming = True
    arm_at = clock.time() + ARM_DELAY
    alarm = False
    motion_samples = 0


def movement_detected():
    acceleration = hub.imu.acceleration()
    rotation = hub.imu.angular_velocity()

    acceleration_changed = any(
        abs(acceleration[i] - reference_acceleration[i]) > ACCELERATION_LIMIT
        for i in range(3)
    )
    rotation_detected = any(
        abs(rotation[i]) > ROTATION_LIMIT for i in range(3)
    )
    return acceleration_changed or rotation_detected


hub.speaker.volume(100)
print("Alarm gotowy. Polacz PybricksPad.")

while True:
    pad.update()

    # Rozbrojenie ma pierwszenstwo, takze podczas sygnalu alarmowego.
    if pad.was_pressed("ROZBROJ"):
        disarm()

    if pad.was_pressed("UZBROJ"):
        arm()

    if pad.was_pressed("ALARM"):
        alarm = True
        arming = False

    # Odliczanie pozwala odlozyc hub bez natychmiastowego alarmu.
    if arming and clock.time() >= arm_at:
        reference_acceleration = hub.imu.acceleration()
        armed = True
        arming = False
        motion_samples = 0
        print("Alarm uzbrojony")

    if armed and not alarm:
        if movement_detected():
            motion_samples += 1
        else:
            motion_samples = 0

        if motion_samples >= TRIGGER_SAMPLES:
            alarm = True
            print("Wykryto ruch - alarm!")

    if alarm:
        hub.speaker.beep(880, 180)
        wait(40)
    else:
        wait(SAMPLE_INTERVAL)
