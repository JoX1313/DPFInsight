# DPF Insight · przygotowanie publikacji

Do testów na iPhonie wystarczy UPDATE.txt. Poniższe czynności dotyczą wydania publicznego. Kod nie został podpisany, a strony nie zostały opublikowane.

## 1. Prywatność i kontakt

Uzupełnij Store/settings.json. Wszystkie wartości będą publiczne. W PublisherName wpisz dane wydawcy będącego administratorem korespondencji. SupportEmail to czynny adres wsparcia. SupportURL i PrivacyURL to różne, publiczne adresy HTTPS stron index.html i privacy.html w tym samym katalogu. ProviderPL i ProviderEN powinny opisywać po polsku i angielsku rzeczywistych dostawców poczty i hostingu, dzienniki odwiedzin, cele, podstawy i okresy przechowywania, transfery poza EOG oraz ich zabezpieczenia, jeśli dotyczą. Nie wpisuj tu haseł.

Przejrzyj Store/policy.json. Przyjęto obsługę zgłoszeń w oparciu o prawnie uzasadniony interes oraz usuwanie korespondencji do 90 dni od zamknięcia sprawy. Potwierdź i wdroż te zasady albo popraw treść przed publikacją. Sprawdź datę i dane administratora. To projekt dokumentu do dostosowania do faktycznego działania usług.

W katalogu projektu uruchom python3 Scripts/store.py (Windows użyj py Scripts/store.py). Generator synchronizuje App/Info.plist i obie strony. Opublikuj zawartość Store/site bez logowania oraz bez narzędzi śledzących. Sprawdź oba języki, odnośniki i doręczenie poczty. Zapisz zmiany w projekcie. Kontrola python3 Scripts/store.py --check wykrywa nieuzupełnione pola i niespójne kopie. Na macOS bash Scripts/preflight.sh porównuje dokładną treść udostępnionego HTML z plikami, testuje projekt i kompiluje bez podpisu. Automatyczna modyfikacja HTML przez hosting wymaga ręcznego porównania.

## 2. Proponowana karta sklepu

**PL**  
DPF Insight – Diagnostyka OBD2  
Sadza, regeneracja i usterki  
Słowa kluczowe — diesel,filtr,spaliny,silnik,usterka,odczyt,temperatura,ciśnienie,wykres,adapter

Sprawdź, ile sadzy obliczył sterownik i jaki dystans dzieli Cię od ostatniego wypalania. Obserwuj temperatury, porównuj odczyty na wykresach i zapisuj raporty. W osobnej zakładce sprawdzisz kody emisji silnika oraz odpowiedzi dostępnych modułów VAG. Aplikacja wskazuje też, których danych nie udało się odczytać.

Pomiary wymagają zgodnego diesla z grupy Volkswagen oraz osobnego adaptera OBD2 Bluetooth LE lub Wi-Fi. Zakres zależy od auta, sterownika i adaptera. Skan dodatkowych modułów wymaga CAN 11-bit. Po naprawie można skasować pamięć emisji obsługiwanego silnika. Inne moduły są tylko do odczytu. Korzystaj z diagnostyki na postoju. Bez adaptera wypróbuj demo. Aplikacja niezależna od producentów pojazdów.

**EN**  
DPF Insight: OBD2 Diagnostics  
Soot, regeneration and faults  
Keywords — diesel,filter,exhaust,engine,scan,pressure,temperature,chart,adapter,codes

See calculated soot mass, distance since regeneration and exhaust temperatures. Compare charts and save reports. Diagnostics shows engine emission codes and responses from supported VAG modules. Missing readings are identified separately.

Live readings require a compatible Volkswagen Group diesel and a separate Bluetooth LE or Wi-Fi OBD2 adapter. Coverage depends on vehicle, ECU and adapter. Additional module scans require 11-bit CAN. After repairs you can clear emission memory on supported engines. Other modules are read-only. Use diagnostics while parked. Explore sample readings in Demo without hardware. Independent of vehicle manufacturers.

## 3. App Review notes (EN)

No sign-in. On first launch select Start demo. On subsequent launches use Monitor → gear icon → Demo mode. Monitor and Diagnostics → Parameters show simulated measurements. In Diagnostics open OBD-II · DEMO for stored and pending codes and freeze frame, then VAG · DEMO to compare three simulated module outcomes. No adapter or permissions are required for sample readings. Demo cannot clear a vehicle. Privacy is in Settings (gear in Monitor). Help is in Garage.

For live readings connect a compatible ELM327 BLE adapter such as vLinker MC+ to a parked supported VAG diesel, turn on ignition and disable demo. Choose the OBD2 adapter in Settings. Local network access is for Wi-Fi adapters. Bluetooth background mode supports optional continuous BLE readings during a user-started session. Optional Live Activities display readings on compatible devices. There is no separate CarPlay app. Select Diagnostics after the speed reading shows zero. Module scans pause monitoring. Service 04 is limited to engine emissions after repair, ignition on, engine stopped, stationary, eligible codes and explicit confirmation. Do not clear codes for review.

## 4. Kontrola przed zgłoszeniem

- Zarezerwuj dostępną nazwę i identyfikatory dla Release. Projekt zakłada pl.dpfinsight.mobile oraz pl.dpfinsight.mobile.island. Wybierz własny zespół i podpis dla obu targetów. TestIPA ma inne identyfikatory i oddzielny magazyn danych. Nie wysyłaj pliku z Sideloadly.
- W App Store Connect ustaw kategorię Narzędzia, cenę zgodną z decyzją wydawcy, prawa autorskie, rynki, klasyfikację wiekową, status przedsiębiorcy dla UE, dane do kontaktu dla recenzenta oraz odpowiedzi dotyczące szyfrowania zgodne z końcowym buildem. Brak modułu sprzedaży w tej wersji.
- App Privacy. Pomiary przetwarzane lokalnie, brak śledzenia i reklam. Sprawdź raport prywatności archiwum. Deklarację Data Not Collected wybierz jedynie po weryfikacji całego przepływu danych, w tym wyjątków dotyczących dobrowolnego kontaktu. Jeśli wymagane, zadeklaruj e-mail, treść wsparcia, diagnostykę i inne dane faktycznie pozyskiwane, ich cel i powiązanie z użytkownikiem. Manifest nie zastępuje odpowiedzi w Connect.
- Przetestuj aktualizację i czystą instalację, odmowę dostępu, odzyskanie połączenia, Bluetooth i Wi-Fi, historię dwóch aut, zmianę profilu, brak odpowiedzi, przerwanie skanu, eksport, wyczyszczenie danych, wygasanie aktywności na żywo, VoiceOver, duży tekst, jasny i ciemny motyw oraz języki. Porównaj skan z niezależnym narzędziem. Kasowanie sprawdź na symulatorze ECU lub stanowisku serwisowym. Nie kasuj pamięci sprawnego auta na próbę.
- Przygotuj rzeczywiste zrzuty końcowej wersji w rozmiarach wymaganych przez Connect. Pokaż Monitor, wykres, Diagnostykę oraz szczegóły kodu. Pozostaw oznaczenie demo przy symulacji. Dołącz recenzentowi nagranie działania z adapterem i zaoferuj dostęp do sprzętu w razie potrzeby.
- W Xcode lub macOS CI wybierz schemat DPFInsight i podpisany Archive z konfiguracją Release. Sprawdź bieżący wymagany SDK, nowy numer kompilacji obu targetów i zgodność wersji z Connect. Wykonaj Validate App, TestFlight i dopiero po poprawkach zgłoszenie do oceny. Nie używaj określenia beta w publicznej ofercie.

[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) · [App Privacy](https://developer.apple.com/app-store/app-privacy-details/) · [Aktualne wymagania](https://developer.apple.com/news/upcoming-requirements/) · [RODO](https://eur-lex.europa.eu/eli/reg/2016/679/oj)
