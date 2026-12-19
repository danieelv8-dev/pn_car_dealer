Config = {}

-- Wszystkie kwoty podawaj jako dodatnie liczby całkowite.
Config.NazwaSalonu = 'Project Nashville | Salon samochodowy'
Config.Waluta = '$'
Config.KomendaSalonu = 'salon'
Config.KomendaZakonczeniaJazdy = 'koniecjazdytestowej'
Config.KomendaZamknieciaSalonu = 'zamknijsalon' -- awaryjne zamknięcie NUI

-- Współrzędne salonu Premium Deluxe Motorsport (możesz je zmienić).
Config.Sprzedawca = {
    model = 'a_m_m_business_01',
    coords = vec4(-31.2396, -1097.9570, 27.2743, 74.4183),
    zasiegInterakcji = 2.5,
    zasiegOperacji = 12.0
}

-- Prawdziwy model pojazdu GTA V/FiveM jest tworzony tutaj w świecie gry.
-- Kamera podglądu pokazuje to miejsce przez PRZEZROCZYSTY środek UI.
Config.MiejscePodgladu = vec4(-37.0130, -1093.3776, 27.3244, 333.8571)

-- Tutaj zaczyna się jazda testowa (bez automatycznego przypisywania pojazdu na własność).
Config.MiejsceJazdyTestowej = vec4(-23.1604, -1093.3411, 27.3052, 338.1788)
Config.CzasJazdyTestowej = 120 -- sekundy
Config.PrzerwaMiedzyJazdami = 60 -- sekundy; serwer kontroluje czas

-- Pojazdy po zakupie trafiają do tabeli owned_vehicles jako zaparkowane.
-- Zmieniaj tylko, jeśli Twoja wersja garażu używa innej wartości.
Config.StatusWGarazu = 1

-- Włącz TYLKO, jeśli owned_vehicles ma kolumnę vin oraz piotreq_phone
-- udostępnia po stronie serwera export GenerateVIN().
Config.ObslugaVIN = false

Config.Blip = {
    wlaczony = true,
    sprite = 326,
    kolor = 27,
    skala = 0.8,
    nazwa = 'Salon samochodowy | Project Nashville'
}

Config.Kategorie = {
    { id = 'kompaktowe', nazwa = 'Samochody kompaktowe', ikona = 'car-side' },
    { id = 'sedany', nazwa = 'Sedany', ikona = 'car' },
    { id = 'sportowe', nazwa = 'Samochody sportowe', ikona = 'gauge-high' },
    { id = 'suv', nazwa = 'SUV i terenowe', ikona = 'truck' },
    { id = 'motocykle', nazwa = 'Motocykle', ikona = 'motorcycle' }
}

-- model: dokładna nazwa modelu GTA V (pojazd musi istnieć na serwerze)
-- zdjecie: opcjonalny własny URL https://... lub images/nazwa.webp dla pojazdów add-on.
-- Bez tego zdjęcia pobierane są z https://docs.fivem.net/vehicles/MODEL.webp.
-- typ: wartość zapisywana do owned_vehicles.type (zwykle car/bike).
Config.Pojazdy = {
    { model = 'blista', nazwa = 'Dinka Blista', kategoria = 'kompaktowe', cena = 12500, typ = 'car' },
    { model = 'asbo', nazwa = 'Maxwell Asbo', kategoria = 'kompaktowe', cena = 16500, typ = 'car' },
    { model = 'oracle2', nazwa = 'Übermacht Oracle', kategoria = 'sedany', cena = 24500, typ = 'car' },
    { model = 'tailgater', nazwa = 'Obey Tailgater', kategoria = 'sedany', cena = 29500, typ = 'car' },
    { model = 'sultan', nazwa = 'Karin Sultan', kategoria = 'sportowe', cena = 44500, typ = 'car' },
    { model = 'buffalo', nazwa = 'Bravado Buffalo', kategoria = 'sportowe', cena = 52500, typ = 'car' },
    { model = 'elegy2', nazwa = 'Annis Elegy RH8', kategoria = 'sportowe', cena = 79000, typ = 'car' },
    { model = 'baller', nazwa = 'Gallivanter Baller', kategoria = 'suv', cena = 38000, typ = 'car' },
    { model = 'granger', nazwa = 'Declasse Granger', kategoria = 'suv', cena = 42500, typ = 'car' },
    { model = 'faggio', nazwa = 'Pegassi Faggio', kategoria = 'motocykle', cena = 4500, typ = 'bike' },
    { model = 'bati', nazwa = 'Pegassi Bati 801', kategoria = 'motocykle', cena = 21000, typ = 'bike' }
}

-- Ustawienia nowego interfejsu NUI i kamery pokazowej.
Config.UI = {
    KolorAkcentu = '#D64B43',
    -- Pozycja KAMERY w świecie GTA V, a nie przesunięcie od samochodu!
    -- Dla tych koordynatów kamera stoi tuż przy Premium Deluxe Motorsport.
    TrybKamery = 'swiat', -- 'swiat' = koordynaty, 'wzgledem_pojazdu' = offset
    PozycjaKamery = vec3(-31.2994, -1092.7871, 30.3534),
    PoleWidzenia = 49.0,
    -- Dla krótkich motocykli kamera zbliża się automatycznie.
    MnoznikKameryMotocykl = 0.73
}
