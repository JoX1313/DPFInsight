# DPF Insight 0.10.0 · build 14

Wersja do testów. Instalacja na Windows w UPDATE.txt. Dokumentacja dystrybucji w Store/README.md. Pakiet nie zawiera danych z samochodów, kluczy ani gotowej IPA.

## Zakres

- Monitor DPF, historia, przypisanie do pojazdu, ulubione, próbki na żywo z eksportem CSV, wybór widoku jazdy. Szybkość odświeżania zależy od odpowiedzi adaptera. Otwarcie szczegółów nadaje priorytet pomiarowi.
- OBD silnika z podziałem na 03, 07 i 0A, licznikami, danymi z chwili wystąpienia usterki oraz PDF. Serwis 04 tylko dla zgodnego CAN 11-bit. Kopia w aplikacji nie pozwala przywrócić pamięci ECU.
- Skan odczytowy UDS 19 02 AF sprawdza listę 44 par adresów na CAN 11-bit. Źródło referencyjne adresów https://github.com/ConnorHowell/vag-uds-ids. To lista kandydatów. Nie odczytuje listy wyposażenia z Gateway. Adresy i interpretacja kodów producenta mogą się różnić. Moduł może nie odpowiedzieć. Obsługiwane są pełne odpowiedzi do 15 wpisów na adres. Dłuższy lub nierozpoznany wynik trafia do grupy bez wyniku. Nie ma kasowania UDS, kodowania, wymuszenia regeneracji ani odblokowywania bram.
- Widok CarPlay korzysta z aktywności na żywo. Brak osobnej aplikacji w siatce. Teksty nowych funkcji są głównie polskie i angielskie. Pozostałe języki wymagają przeglądu.
- Ustawienia zawierają pomoc, lokalną politykę i usuwanie danych. Wydawca musi skonfigurować i opublikować strony przed zgłoszeniem.

## Powtarzalne testy

Na Linux uruchom bash Scripts/check_c.sh (GCC), bash Scripts/check_linux.sh (Swift 6, Clang), python3 -B Scripts/check_structure.py (tree-sitter, tree-sitter-swift, openstep-parser, PyYAML). Testy obejmują parser, modele, sztuczne sesje, ochronę kasowania i strukturę projektu. Test pakowania używa atrap. python3 Scripts/replay.py plik.txt dekoduje szczegółowy raport DPF-REPLAY-1 lokalnie. Nie umieszczaj prywatnych raportów w repozytorium.

Na macOS kompilację i testy uruchamia bash Scripts/build.sh. W tej sesji nie wykonano kompilacji Apple, testu interfejsu ani jazdy. Zweryfikuj nowy skan na postoju niezależnym skanerem, zwłaszcza w przypadku usterki ACC i kamery. Porównuj te same sterowniki, statusy i czas pomiaru. Nie wywołuj usterek. Audi A4 B7 pozostaje bez potwierdzenia zgodności.

## Zmiany 0.10.0

Cztery zakładki. Monitor korzysta z proceduralnego przekroju rysowanego przez Canvas i reaguje na przeciąganie. To poglądowy rysunek techniczny z rzutem przestrzennym. Paski sadzy pojawiają się przy znanym lub oszacowanym progu, popiół pokazano oddzielnie. Animacja sygnalizuje przepływ przy dodatnich obrotach. Nie mierzy przepływu gazów.

Do odtwarzania wykorzystano istniejące punkty archiwum. Bez migracji plików. Zwykle próbka co 30 s i przy zdarzeniach. Brakujące dane nie są interpolowane. Dwa pomiary z tym samym identyfikatorem połączenia wystarczą do utworzenia zapisu. Brak lokalizacji i zapisu trasy GPS. Najstarsze próbki mogą zostać nadpisane.

Prognoza wykorzystuje historyczne zakresy po co najmniej pięciu pełnych aktywnych cyklach. Porównanie trzech ostatnich i trzech wcześniejszych cykli pokazuje zmiany średniej odległości, czasu i pozostałej sadzy. To opis obserwacji, bez automatycznej diagnozy technicznej. Ekran porównania wokół daty serwisu działa bez tworzenia wpisu w garażu.

Skan łączony sprawdza silnik, a następnie moduły na magistrali CAN 11-bit. Porównanie analizuje obecność kodu i jego status osobno, wyłącznie w modułach z dwoma miarodajnymi odpowiedziami. Nie wprowadzono płatności ani nowych uprawnień. Nie wszystkie kody mają objaśnienia. Tryb maksymalnej wydajności odpyta wolniejszy kanał rotacyjny co drugi przebieg przy aktywnych RPM i prędkości. Pierwszeństwo zachowują otwarty parametr i pilne odczyty DPF. Brak potwierdzonego pomiaru szybkości na aucie.
