# Project Nashville — Car Dealer v1.2.3 (usunięcie napisu src="app.js">)

Kompletny salon samochodowy dla **FiveM / ESX Legacy**, z własnym, ciemnym interfejsem **NUI**, NPC z `ox_target`, podglądem modeli **3D w grze**, jazdami testowymi oraz zakupem do garażu ESX. Wszystkie teksty dla graczy są po polsku. **Bez przypisywania klawiszy w grze (`RegisterKeyMapping`).**

## Poprawka v1.2.3 — napis `src="app.js">` w rogu ekranu

- Dodano zabezpieczenie CSS, które ukrywa przypadkowy tekst wyrenderowany bezpośrednio w `body`, np. fragment `src="app.js">`, pozostawiając cały interfejs wewnątrz `#aplikacja` bez zmian.
- Sprawdzono, że `html/index.html` zawiera prawidłowe `<script src="app.js"></script>` — tej linijki **nie usuwaj**, bo uruchamia interfejs.
- Nie zmienia to liczników FPS ani innych zasobów serwera; jeśli napis nadal jest widoczny po podmianie i ponownym połączeniu, pochodzi prawdopodobnie z innego NUI i trzeba znaleźć ten zasób.
- Kamera, konfiguracja pojazdów, zakupy, jazda testowa oraz polskie UI pozostają takie same.

## Poprawka v1.2.2 — kamera odlatywała pod Burger Shot

- **Przyczyna:** wcześniejszy `client/main.lua` wywoływał `GetOffsetFromEntityInWorldCoords()` z wartościami `(-36.5143, -1092.9099, 27.3023)`. To są absolutne współrzędne mapy GTA V, a nie offset auta, więc kamera przesuwała się ogromnie daleko od salonu.
- **Naprawa:** kamera w trybie `swiat` używa teraz `SetCamCoord` bezpośrednio ze wskazanymi współrzędnymi, a `PointCamAtCoord` kieruje ją na środek wygenerowanego samochodu.
- Konfiguracja została ustawiona **zgodnie z podanymi koordynatami**: sprzedawca `(-31.2396, -1097.9570, 27.2743)`, auto `(-38.9047, -1092.5787, 27.3023)`, kamera `(-36.5143, -1092.9099, 27.3023)`.
- Dla innych salonów można wybrać `TrybKamery = 'wzgledem_pojazdu'` i podać małe przesunięcie kamery (np. `vec3(3.7, 7.2, 2.3)`), ale w obecnej konfiguracji pozostaw `TrybKamery = 'swiat'`.
- Zachowano NUI z przezroczystym środkiem, zdjęcia aut FiveM, ceny, zakup, jazdy testowe i brak bindów klawiszy.

**Aktualizacja:** zatrzymaj zasób (`stop pn_car_dealer`), zrób kopię ewentualnych własnych zmian i zastąp cały folder `pn_car_dealer` zawartością archiwum. Uruchom `ensure pn_car_dealer` (lub `restart pn_car_dealer`, jeśli zasób już działa). Jeśli kamera nadal jest w dziwnym miejscu, upewnij się, że na serwerze podmieniony został `client/main.lua`, a klient FiveM nie korzysta ze starych plików z cache. Podgląd kamery trzeba potwierdzić w samej grze.

## Poprawka v1.2.1 — czarny ekran i błąd przy starcie

- Uporządkowano końcową rejestrację `playerDropped` w `server/main.lua` i zweryfikowano składnię Lua (`texluac -p`). W logu zgłoszono `server/main.lua:188 syntax error near ')'`; w paczce v1.2.1 plik serwerowy kończy się poprawnie. **Wgraj cały nowy folder, nie pozostawiaj starego `server/main.lua`.**
- Strona NUI ma teraz `hidden` już w HTML i pozostaje całkowicie niewidoczna, dopóki gra nie przekaże komunikatu `otworz`.
- Wymuszone zostało przezroczyste tło HTML/CSS i usunięto wskazówkę kolorystyki, która mogła powodować ciemne tło przeglądarki NUI.
- Przy uruchomieniu i zatrzymaniu zasobu klient zwalnia fokus i wysyła komunikat zamknięcia UI. Dodano komendę `/zamknijsalon` do awaryjnego zamknięcia interfejsu.
- Otworzenie salonu sprawdza, czy NUI rzeczywiście się załadowało; w razie awarii pokazuje powiadomienie zamiast przejmować ekran.
- Kupowanie aut, miniatury z FiveM i podgląd 3D działają na tych samych zasadach co w v1.2.0.

**Po aktualizacji:** wyłącz serwer lub zatrzymaj zasób, usuń cały poprzedni folder `pn_car_dealer`, rozpakuj nowy, uruchom `ensure pn_car_dealer` / `restart pn_car_dealer`. Gdy po podmianie wciąż widzisz stare UI, wyczyść pamięć podręczną klienta FiveM (cache NUI) i połącz się ponownie. Nie kasuj folderu `game` ani żadnych danych postaci.

## Co nowego w v1.2.0

- **Prawdziwy widok FiveM na środku ekranu:** usunięto centralny panel, sztuczną grafikę i przyciemniony ekran. Środek NUI jest całkowicie przezroczysty, więc kamera FiveM pokazuje **faktycznie wygenerowane auto** stojące na `Config.MiejscePodgladu`.
- Pozostawiono ciemny panel **katalogu z lewej** i **panel cen / zakupu z prawej**, bez osobnego okna przykrywającego całą grę.
- **Oficjalne zdjęcia pojazdów GTA V/FiveM** w katalogu z lewej: `https://docs.fivem.net/vehicles/NAZWA_MODELU.webp`. Każdy model ma inne zdjęcie. Jeżeli zewnętrzne zdjęcie nie istnieje albo jest niedostępne, wyświetlana jest ikona zastępcza.
- Dla samochodów add-on można podać osobne zdjęcie przez opcjonalne pole `zdjecie` w `Config.Pojazdy`.
- Poprawiono odległość i FOV kamery oraz zbliżenie dla motocykli; bez blokowania scenerii FiveM przez ciemny centralny kontener.
- Zachowano **polski język**, interakcję z `ox_target`, wyszukiwarkę, kategorie, sortowanie, obracanie pojazdu, gotówkę/bank, jazdy testowe, zakup i serwerowy zapis do `owned_vehicles`.
- Nie dodano żadnego binda (`RegisterKeyMapping`). Sterowanie odbywa się przez `ox_target`, komendy i exporty. Przycisk X lub Escape zamyka samo NUI.

## Wymagania

- `es_extended` — ESX Legacy
- `oxmysql`
- `ox_lib` — powiadomienia i serwerowe callbacki
- `ox_target` — interakcja z NPC
- Tabela `owned_vehicles` z kolumnami `owner`, `plate`, `vehicle`, `type`, `stored`
- Istniejący garaż, który obsługuje `stored = 1` (lub status ustawiony w konfiguracji)

## Instalacja lub aktualizacja z v1.0.0 / v1.1.0

1. **Zatrzymaj stary skrypt**, a następnie zastąp cały folder `pn_car_dealer` wersją z archiwum (ważne: wraz z folderem `html/`).
2. Umieść folder `pn_car_dealer` w `resources/[local]/` lub innej lokalizacji wewnątrz `resources`.
3. W `server.cfg` uruchom zależności **przed** salonem:

   ```cfg
   ensure oxmysql
   ensure ox_lib
   ensure es_extended
   ensure ox_target
   ensure pn_car_dealer
   ```

4. Zmień w `config.lua` ceny, listę pojazdów, lokalizacje i — jeśli potrzebujesz — ustawienia UI.
5. Uruchom serwer albo wpisz `restart pn_car_dealer` w konsoli.
6. Podejdź do sprzedawcy przy Premium Deluxe Motorsport, użyj `ox_target` i wybierz **Otwórz salon samochodowy**.

Nie jest wymagane nowe SQL w porównaniu do poprzedniej wersji. Nie trzeba niczego instalować przez npm. **Zdjęcia GTA V w lewym katalogu pobierają się z oficjalnej strony FiveM i wymagają dostępu do internetu u gracza**. W przypadku braku dostępu automatycznie pojawia się ikona zastępcza. Skrypt nie zawiera chronionych/nieoficjalnych pakietów obrazów.

## Komendy

| Komenda | Działanie |
|---|---|
| `/salon` | Otwiera NUI, jeśli gracz jest przy salonie |
| `/koniecjazdytestowej` | Kończy aktywną jazdę testową |
| `/zamknijsalon` | Awaryjnie zamyka UI i zwalnia kursor |

Komendy można zmienić w `Config.KomendaSalonu`, `Config.KomendaZakonczeniaJazdy` i `Config.KomendaZamknieciaSalonu`. W UI dostępny jest przycisk X; standardowy Escape zamyka okno, nie jest bindem klawisza po stronie FiveM.

## Exporty klienta

```lua
-- Otwieranie / zamykanie UI
exports['pn_car_dealer']:OtworzSalon()
exports['pn_car_dealer']:ZamknijSalon()

-- Zakończenie jazdy testowej
exports['pn_car_dealer']:ZakonczJazdeTestowa()
```

## Konfiguracja UI

Na końcu `config.lua` znajduje się:

```lua
Config.UI = {
    KolorAkcentu = '#A884FF',
    TrybKamery = 'swiat', -- współrzędne świata GTA V, nie offset!
    PozycjaKamery = vec3(-36.5143, -1092.9099, 27.3023),
    PoleWidzenia = 49.0,
    MnoznikKameryMotocykl = 0.73
}
```

- `KolorAkcentu` — kolor głównych elementów interfejsu (format `#RRGGBB`).
- `TrybKamery` — domyślnie `swiat`, czyli współrzędne mapy. Opcjonalnie `wzgledem_pojazdu`, czyli niewielki offset od auta.
- `PozycjaKamery` — w trybie `swiat` podaj pełne współrzędne GTA V, np. `vec3(-36.5143, -1092.9099, 27.3023)`; w trybie `wzgledem_pojazdu` podaj lokalny offset (np. `vec3(3.7, 7.2, 2.3)`).
- `PoleWidzenia` — FOV kamery.
- `MnoznikKameryMotocykl` — zbliżenie kamery do motocykli (mniejsza wartość = bliżej).
- `Config.MiejscePodgladu` — miejsce wystawienia lokalnego auta pokazowego.
- `Config.MiejsceJazdyTestowej` — miejsce spawnu lokalnego auta testowego.
- `Config.CzasJazdyTestowej` i `Config.PrzerwaMiedzyJazdami` — czas i ograniczenie jazd testowych.
- `Config.Pojazdy`, `Config.Kategorie` — pojazdy, ceny i kategorie.

### Zdjęcia pojazdów z GTA V / FiveM

Lista pojazdów sama pobiera oryginalne obrazki z `docs.fivem.net/vehicles/{model}.webp` — przykładowo `blista.webp`, `elegy2.webp`. Nie ma potrzeby konfigurowania zdjęć dla zwykłych aut GTA V.

Dla pojazdów add-on możesz wskazać własny obrazek:

```lua
{ model = 'mojeauto', nazwa = 'Przykładowe Auto', kategoria = 'sportowe', cena = 85000, typ = 'car', zdjecie = 'https://twoja-strona.pl/mojeauto.webp' },
```

Możesz też umieścić plik w `html/images/mojeauto.webp`, ustawić `zdjecie = 'images/mojeauto.webp'` i dopisać `html/images/*.webp` do `files` w `fxmanifest.lua`. Adresy zewnętrzne powinny używać HTTPS. Jeśli zdjęcie się nie wczyta, interfejs pokaże ikonę samochodu lub motocykla.


## Jak działa zakup

1. Gracz wybiera auto i płatność w UI.
2. Po potwierdzeniu klient wysyła **tylko model i metodę płatności** do callbacka serwera.
3. Serwer sprawdza model z `Config.Pojazdy`, cenę, środki, odległość od salonu, blokuje równoległe zakupy i generuje unikalną tablicę.
4. Zakupiony pojazd zostaje zapisany w `owned_vehicles`. W przypadku błędu SQL skrypt próbuje zwrócić pobrane pieniądze.
5. UI wyświetla tablicę i potwierdzenie zakupu.

**Uwaga:** Skrypt nie dostarcza osobnego systemu garaży. Jeśli Twój garaż potrzebuje innego stanu/kolumn, dopasuj `Config.StatusWGarazu` i `server/main.lua`.

## Numer VIN / piotreq_phone

Domyślnie `Config.ObslugaVIN = false`. Aby uruchomić obsługę VIN, musisz mieć kolumnę `vin` w `owned_vehicles` i uruchomiony przed salonem `piotreq_phone` z serwerowym exportem `GenerateVIN()`.

## Podgląd samego UI w przeglądarce

Otwórz lokalnie plik `html/index.html?demo=1` w przeglądarce lub postaw go na lokalnym serwerze HTTP. Tryb demo pokazuje przykładowe pozycje i neutralne tło z napisem **WIDOK GRY FIVEM**, zamiast udawać prawdziwy obraz z FiveM. Gra i prawdziwe pojazdy 3D są widoczne w tym miejscu wyłącznie po uruchomieniu skryptu na serwerze.

## Kontrola przed publicznym wdrożeniem

Przetestuj zakup za gotówkę, za bank, zwrot po błędzie SQL, pojazd w garażu, licencję modelu, jazdę testową, położenie kamery oraz ewentualną integrację VIN na swoim serwerze testowym. Frontend NUI można przetestować w przeglądarce przy rozdzielczościach 1600×900 i 1366×768; podgląd kamery i auto można potwierdzić dopiero w prawdziwej grze. **Nie został uruchomiony w samym FiveM w tym środowisku.**
