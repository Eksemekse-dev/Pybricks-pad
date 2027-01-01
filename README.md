# pybricks-pad

Sterowanie hubami LEGO z iPhone'a: własne przyciski i suwaki w aplikacji,
a w kodzie Pybricks decydujesz, co robią.

- **Firmware**: Pybricks z modułem `pybricks.iodevices.PhonePad`.
- **PybricksPad**: aplikacja na iOS (16+), jeden pad dla wielu hubów.

Obsługiwane huby: City Hub, Technic Hub, SPIKE Essential, SPIKE Prime /
MINDSTORMS Inventor. Move Hub i BuWizz nie są obsługiwane.

## Instalacja

Pliki są w [Releases → Najnowszy build](../../releases/tag/latest-build).

1. **Firmware** (komputer, Chrome lub Edge): wejdź na
   [code.pybricks.com](https://code.pybricks.com), otwórz instalację firmware,
   w opcjach zaawansowanych wybierz własny plik `phonepad-<hub>.zip`.
   Przy kilku hubach nadaj im różne nazwy.
2. **Aplikacja**: zainstaluj `PybricksPad.ipa` swoim narzędziem do sideloadingu.

## Pierwsze uruchomienie

1. W code.pybricks.com wgraj na hub program, np. [examples/auto.py](examples/auto.py).
2. **Rozłącz hub od komputera** (hub przyjmuje tylko jedno połączenie naraz).
3. W aplikacji: **Huby → Połącz**, potem ▶ (albo przycisk na hubie).

Przycisk **Edytuj** pozwala przeciągać elementy, dodawać nowe i nadawać im
nazwy. Przycisk **Kod** generuje szkielet programu dla Twojego pada.

## Kontroler

Sparuj pad (PlayStation, Xbox, MFi) w Ustawieniach → Bluetooth. Gałki sterują
suwakami, a przyciski przyciskami. Przypisanie zmienisz w **Edytuj** → element
→ **Kontroler**.

## BuWizz 3.0 Pro

Działa równocześnie z hubami Pybricks, bez programu i bez zmiany firmware.

1. **Huby → BuWizz 3.0 Pro → Połącz** (przy pierwszym razie włącz tylko swój).
2. **Edytuj** → element → **BuWizz 3.0 Pro**: wybierz port 1–6, a dla skrętu
   włącz **Serwo** (porty 1–4, silnik PU z enkoderem).

Zakres serwa ustawisz osobno w lewo i w prawo (0–180°), jest też korekta
środka.

Środkiem serwa jest położenie silnika w chwili konfiguracji, więc ustaw koła
prosto przed połączeniem albo użyj „Ustaw obecne położenie serwa jako środek”.

## Budowanie na Macu

```sh
sh scripts/build-ipa.sh
```

Skrypt sprawdza Xcode, pobiera XcodeGen do `.tools/` (bez Homebrew) i tworzy
oba pliki `.ipa`.

## Kamera z drugiego iPhone'a

1. Na drugim telefonie zainstaluj `PybricksCam.ipa` i otwórz ją.
2. W PybricksPad: **Kamera**, wpisz kod z drugiego telefonu i wybierz kamerę.

Gdy jest obraz, przycisk ⤢ pokazuje samą kamerę na całym ekranie (dotknij, aby
wrócić). Pad Bluetooth dalej steruje.

**Przez hotspot:** włącz hotspot na telefonie z kamerą, połącz z nim drugi
telefon, w PybricksPad wpisz kod i naciśnij **Połącz po IP** (`172.20.10.1`).

Oba telefony muszą mieć włączone Wi-Fi (najlepiej ta sama sieć). Na obu pozwól
na dostęp do sieci lokalnej. PybricksCam musi być na ekranie. Obraz nie jest
szyfrowany, więc nie używaj go w obcych sieciach.

## PhonePad

```python
from pybricks.iodevices import PhonePad

pad = PhonePad(required=False, keep=True)
```

| Parametr | Znaczenie |
|---|---|
| `required=True` | program czeka na telefon, a po rozłączeniu `update()` czeka na powrót |
| `required=False` | program działa także bez telefonu |
| `keep=True` | suwaki po rozłączeniu zostają na ostatniej wartości |
| `keep=False` | suwaki po rozłączeniu wracają do 0 |
| `on_connect`, `on_disconnect` | funkcje wywoływane przy połączeniu i rozłączeniu |

Domyślnie `keep` jest `True` dla `required=False` i `False` dla `required=True`.
**W pojazdach daj `keep=False`**, inaczej po zerwaniu połączenia auto pojedzie
dalej. Przyciski zawsze są puszczane po rozłączeniu.

| Metoda | Działanie |
|---|---|
| `update()` | wywołuje Twoje funkcje; wołaj ją w pętli |
| `run()` | sama pętla z `update()` |
| `value("gaz", 0)` | suwak -100…100, przycisk 1/0; drugi argument, gdy brak danych |
| `pressed("a")` | czy przycisk jest trzymany |
| `was_pressed("a")` | `True` raz po każdym wciśnięciu |
| `on_press("a", f)` | po wciśnięciu |
| `on_hold("a", f)` | w każdym `update()`, dopóki trzymasz |
| `on_long_press("a", f, time=600)` | raz, po przytrzymaniu |
| `on_release("a", f)` | po puszczeniu |
| `on_change("gaz", f)` | `f(wartość)` przy ruchu suwaka |
| `connected()` / `wait_connected()` | stan połączenia |

## Ograniczenia

- Maks. 24 elementy, nazwa do 16 bajtów.
- Nie używaj `PhonePad` razem z `AppData` ani z nadawaniem `BLERadio`.
- Jeden hub łączy się z jednym telefonem lub komputerem naraz.

## Jak to jest zrobione

Repo nie zawiera kopii całego Pybricks. `firmware/` to nakładka na wersję
z pliku `firmware/PYBRICKS_VERSION`: nowe pliki (`overlay/`) i mała łatka
(`phonepad.patch`). GitHub Actions składa z tego firmware i IPA.
Testy: `sh tests/run.sh`.

Pybricks jest na licencji MIT, © The Pybricks Authors.
