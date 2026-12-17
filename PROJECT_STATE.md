# DPF Insight 0.7.2 BETA

iPhone iOS 17+, Swift 5 w Xcode 16+, SwiftUI, SwiftData, schemat DPFInsight. Nazwa i pl.dpfinsight.preview są robocze. Zachowano 10 języków. Brak konta deweloperskiego i zespołu podpisującego. Nie publikować jako wersji zweryfikowanej.

## Test w samochodzie po kompilacji

Na postoju z włączonym zapłonem wybierz swój adapter (BLE lub lokalny IPv4/TCP), poczekaj na potwierdzenie ELM327. W Monitorze wybierz Auto i Sprawdź kompatybilność wyłącznie w dieslu VAG. Sprawdź listę parametrów i porównaj wskazania z niezależnym odczytem serwisowym. Przed zatrzymaniem testu można udostępnić tekst zawierający typ magistrali, profil, zapytania i kategorie wyników. Bez surowych danych, numerów ECU, VIN, czasu, adresu i pomiarów. OK potwierdza format odpowiedzi, nie poprawność przelicznika. N/A obejmuje błędy adaptera, NRC oznacza negatywną odpowiedź, FORMAT niepasujące dane.

## Architektura

- App, Views, Core — 5 zakładek, lokalny garaż, wybór kart, niezależne demo 33 parametrów. Aktywacja demo rozłącza sprzęt. Wartości rzeczywiste trafiają do LiveSession. Widok szczegółów podaje identyfikator zapytania. Po rozłączeniu trzeba ponownie zainicjować test.
- Transport/Channels.swift i Link.swift — CoreBluetooth, Network.framework. Profile GATT FFF0, FFE0, 18F0 i Nordic UART do sprawdzenia. Wi-Fi wymaga ręcznego połączenia z siecią adaptera. Kolejka z odstępem 180 ms, timeout 5 s, automatyczne ponowienie połączenia do 3 razy. Tylko ustawienia sesji adaptera oraz odczyty ECU usługami 01 i 22. Brak przełączania sesji ECU, kodowania, DTC, wymuszania regeneracji lub zapisu.
- Core/LiveSession.swift — test, dobór profilu i odpytywanie tylko rozpoznanych kanałów. Transport/ELM.c i Signals.c — przenośne dekodery dla iOS i przyszłego Android NDK. ELM CAF1, CFC1 i H0, sprzętowa obsługa ISO-TP, kontrola długości i numerów linii ELM. Nie obsługuje surowych ramek z włączonymi nagłówkami.
- 500 kbit/s, CAN 11 bit 7E0/7E8, alternatywnie 29 bit 18DA10F1/18DAF110 tylko OBD-II. To nie potwierdza obsługi bramek MQB evo. Brak starszego KWP. F187/F189 identyfikują numer części i wersję oprogramowania, nie kod silnika. Automatyczny wybór VAG na CAN 11-bit wymaga 2 z 3 pasujących kanałów. Sprzeczna odpowiedź paliwa blokuje test. Nazwa pojazdu w garażu nie potwierdza profilu ECU.
- Resources — pl, en, de, fr, es, it, pt, nl, cs, uk. Manifest prywatności i opisy uprawnień. Dziennik techniczny w pamięci, do 40 zdarzeń.

## Dane i pochodzenie

- Standard J1979, bank 1. 017A ciśnienie różnicowe hPa, 017C temperatury °C, 018B regeneracja i znormalizowany próg w %. Sprawdzane maski dostępności i osobno typ aktywny/pasywny. Próg nie jest procentem fizycznego zapełnienia. 010C RPM, 010D km/h, 0105 i 015C °C, 0142 V, 0151 rodzaj paliwa. https://www.dashlogic.com/docs/technical/obdii_pids
- Kandydat 114F: 22114F / 22114E sadza obliczona i zmierzona w g, 221156 km, 22178C popiół g. Kandydat 2609: 222609 / 221ABE g, 221ABA km, 221AC3 min. Wspólne 2211B2 / 2210F9 °C przy braku 017C oraz 221044 °C. Wszystkie przeliczenia w Signals.c. Identyfikatory wymagające sesji rozszerzonej mogą nie odpowiadać. Nie wyznaczamy progu z masy sadzy, nie dekodujemy stanu z nieznanych flag VAG. Brak mapowań EGR, dotrysków, czasu trwania cyklu i kodu silnika na żywo. Brak potwierdzonego przypisania rodzin EA189/EA288/evo.
- Odniesienia do parametrów: https://github.com/meatpiHQ/wican-fw/issues/503 oraz https://github.com/miskibin/obd2-dashboard/blob/main/docs/research-multibrand-extended-pids.md (sekcja 4.4). Źródło danych Audi Q3: współtwórcy OBDb, https://github.com/OBDb/Audi-Q3 — CC BY-SA 4.0 https://creativecommons.org/licenses/by-sa/4.0/ . Zestawienie identyfikatorów VAG w tym dokumencie na tej samej licencji, skrócone, polskie jednostki i zmieniona organizacja. Własny kod. Przed dystrybucją sprawdzić licencje oraz uwzględnić atrybucję w produkcie.

## Walidacja

Linux, GCC z UBSan. W katalogu projektu wykonać osobno dla każdego testu:
`for t in Tests/*.c; do cc -std=c11 Transport/*.c "$t" -lm -o /tmp/check-dpf && /tmp/check-dpf || exit 1; done`

Testy na sztucznych ramkach, składnia Swift, struktura Xcode, zasoby i 10 lokalizacji. Brak SDK Apple, kompilacji Swift, fizycznego iPhone’a, testu adapterów i pojazdów. Zachować oznaczenie beta.

## Dalej

4. Przygotowano ręczny workflow .github/workflows/iphone.yml (macos-26, 12 min, artefakty 3 dni), Scripts/build.sh i package_ipa.py, instrukcję START.txt. TestIPA jest przeznaczona na fizyczny iPhone arm64, bez profilu. Release ma oddzielny roboczy identyfikator pl.dpfinsight.mobile i wymaga konfiguracji przed dystrybucją. Weryfikacja lokalna obejmuje składnię Bash, YAML, projekt i pakowanie na danych syntetycznych. Nie uruchomiono GitHub Actions, kompilacji Apple, podpisania ani instalacji. Najpierw zweryfikować build, instalację z Windows i działanie na sprzęcie.
5. Historia, powiadomienia i optymalizacja. Przed publikacją testy urządzeń i tłumaczeń, nazwa, ikona, podpis, polityka prywatności, deklaracje danych, pełna funkcjonalność i instrukcje dla recenzenta.

## 0.4.1 · poprawka BLE

Po zgłoszeniu „Nieobsługiwany profil BLE” dla vLinker MC-IOS dodano E7810A71/BEF8D6C9, 18F0/2AF0/2AF1 i rozdzielony FFE0/FFE1/FFE2. Źródło profili https://buildforpeople.dev/docs/opencarmind/hardware/adapters.html . Na wybranym urządzeniu odczytywana jest lista usług. Zapis tylko do znanych kanałów po potwierdzeniu powiadomień. Raport BLE · GATT obejmuje identyfikatory usług i charakterystyk, flagi oraz kody błędów, bez wartości, nazw i identyfikatora urządzenia. Sprawdzenie na iPhonie pozostaje konieczne.

## 0.4.2 · Auto VAG
Użytkownik potwierdził połączenie BLE i 4 odczyty ogólne w 0.4.1. Przy poprawnym 0100 brak 0151 i F187 nie blokuje już prób 114F i następnie 2609, jeśli pierwszy profil nie pasuje. Licznik DPF obejmuje pomiary, bez statusu i progu. NO FIELD oznacza brak obsługi szukanego pola w masce, FORMAT z liczbą podaje długość danych. Do sprawdzenia na aucie po kompilacji w Codemagic.

## 0.4.3 · ponowne wykrywanie
Po nieudanej próbie na CAN 11-bit aplikacja ponawia wybór profilu w cyklach 2 i 6. Każda próba wymaga dwóch różnych poprawnych odpowiedzi w tym samym przebiegu. Odczyty UDS wybranego profilu mają jedno ponowienie po wybranych błędach. Dekoder przyjmuje prefiks 7F 22 78 przed zgodną odpowiedzią końcową. To przypadek testowy, brak potwierdzenia w raportach z auta. Raport podaje profil żądany, liczbę powodzeń i prób oraz ostatnią kategorię błędu. Testy C i statyczne sprawdzenie projektu wykonano na Linuxie. Do weryfikacji pozostają kompilacja iOS i dwie sesje w aucie.

## 0.4.4 · automatyczne połączenie
Po otwarciu aplikacji, przy włączonym ponawianiu, wybierany jest wcześniej zapisany adapter. Automatyczny start po weryfikacji ELM. Ostatni profil zmienia tylko kolejność prób. Dwa różne kanały nadal wymagane. Rotacja wolniejszych odczytów, ponowna próba brakujących danych i ponowne wykrycie magistrali przy braku ECU. Ręczne opcje po zatrzymaniu. Lista parametrów pokazuje dostępne odczyty najpierw.
Dodatkowe mapowania testowe na podstawie wspomnianego wyżej zestawienia Audi Q3 (§4, OBDb CC BY-SA 4.0, przeliczenie jednostek): 221ABD g, 221ABF g, 221AC1 L, 221AC9 licznik, 22179C °C. 22115E dla profilu 114F w sekundach na minuty wg https://www.t6forum.com/threads/vw-t6-custom-pid-codes-for-dpf.33964/ (przyjęto licznik 32-bit). Nie zakładać zgodności ze wszystkimi ECU. Tests/ExtraTests.c testuje sztuczne odpowiedzi podzielone na fragmenty. Brak testu iOS i rzeczywistego auta dla 0.4.4.

## 0.7.0 BETA · aktualny zakres
SwiftData dla garażu. Journal.swift przechowuje lokalnie do 300 zdarzeń, 6000 próbek i 30 raportów na UUID pojazdu w Application Support. Bez wyboru auta jeden wspólny zbiór. Usunięcie pojazdu usuwa jego archiwum. Raporty zapisują wyłącznie wyniki zapytań i czas lokalny sesji, bez wartości, nazw i numerów ECU w udostępnianym tekście. Dane demo są niezależne. Pomiar tylko na pierwszym planie. Swift Charts, opcjonalny głos AVFoundation, tryb jazdy, 10 języków.
Status i typ z 018B. Brak rozpoznawania procedury serwisowej i jakichkolwiek poleceń wykonawczych. Hipoteza przy nieznanym statusie wymaga ≥45 s powyżej lub równo 500°C przed DPF i spadku obliczonej sadzy >0,6 g. Progi heurystyczne, niezweryfikowane dla konkretnego ECU. Koniec wymaga spadku dystansu z >10 do <3 km oraz spadku masy >1 g. Wzrost licznika 1AC9 sugeruje przerwanie. Brak ciągłości oznacza niepełne dane. Dystans cyklu z próbek prędkości. Prognoza to zakres z ostatnich 5–10 odstępów pomniejszony o obecny dystans. Osobno zmiana średniej 3 vs 3. Procent względem mediany początku aktywnych cykli po min. 5 zgodnych obserwacjach lub własnego progu. Brak wniosku o żywotności.
Odczyt tylko usługami 01 i 22. PID 0169 A/B według https://www.dashlogic.com/docs/technical/obdii_pids bez zgadywania obiegu EGR. Dodatkowe dane wg https://pelican.clutch.engineering/cars/volkswagen/arteon/parameters (22202F z ECU i impulsy 22205D, 22205F, 2220C0 ms), https://pelican.clutch.engineering/cars/audi/q3/parameters (2214F5 RAW), zestawienia w sekcji danych (2220A1 olej obliczony) oraz https://products.digiteqautomotive.com/susan/Files/Docs/SUSAN_User_Manual_EN.pdf (F197). F191 to numer sprzętu ECU. Typ ECU nie jest kodem silnika. Nowe kanały eksperymentalne. 2019 Arteon wymaga weryfikacji. Brak potwierdzonego odczytu dawek w mg/skok i przypisania EGR HP/LP. Opcjonalny wpis w garażu jest oznaczony. Zachowano tylko dotychczasowe rodziny 114F/2609 i standard OBD. Nie dodano KWP.
Testy Linux obejmują składnię Swift, strukturę Xcode, zasoby, makietę pakowania i testy C. Scripts/build.sh uruchamia też Scripts/test_history.sh w macOS przed kompilacją. Nie wykonano testu Swift ani kompilacji na macOS, instalacji, testu wizualnego lub pomiarów sprzętowych dla tej wersji.

## 0.7.1 BETA
Raport 0.7.0 zawierał wyłącznie długości. Przykłady 33, 49 i 55 znaków są syntetyczne. Pełny ostatni segment CAF1 może zawierać powtarzalny bajt wypełnienia poza zadeklarowaną długością. Sprawdzamy numerację i nagłówki. W diagnostyce średni dystans i czas między regeneracjami z pól F/G i D/E PID 8B tylko z flagami obsługi. Źródło https://www.dashlogic.com/docs/technical/obdii_pids . Do weryfikacji na aucie. 14F5 pozostaje RAW. 179C poza zakresem pozostaje bez przeliczenia.

## 0.7.2 BETA
Dodano w Auto po nieudanych próbach dodatkowy adres funkcjonalny CAN 7DF z odpowiedzią 7E8 i podstawowe odczyty OBD po K-line (ATTP5, 4, 3). Bez bloków pomiarowych producenta dla KWP. Testy na A4 B7 są nadal potrzebne. Raport zachowuje wszystkie zakończone próby i kategorie błędów. Bez zmian profili VAG 2609 i 114F. Po NRC 31 i 11 pomijamy powtórkę kanałów opcjonalnych w tej sesji. Historia zapisuje początek, pomiary co około 30 s i ostatnią próbkę przy zamknięciu sesji. 6000 ostatnich punktów na auto.
