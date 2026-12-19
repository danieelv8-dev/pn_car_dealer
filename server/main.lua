local ESX = exports['es_extended']:getSharedObject()
local zakupWToku = {}
local nastepnaJazda = {}

local pojazdyPoModelu = {}
local dozwoloneKategorie = {}
for _, kategoria in ipairs(Config.Kategorie) do
    dozwoloneKategorie[kategoria.id] = true
end
for _, pojazd in ipairs(Config.Pojazdy) do
    if type(pojazd.model) == 'string'
        and type(pojazd.cena) == 'number'
        and pojazd.cena > 0
        and pojazd.cena % 1 == 0
        and dozwoloneKategorie[pojazd.kategoria]
    then
        pojazdyPoModelu[pojazd.model] = pojazd
    else
        print(('[pn_car_dealer] Pominieto nieprawidlowy wpis w Config.Pojazdy: %s'):format(tostring(pojazd.model)))
    end
end

local function WynikBlad(komunikat)
    return { ok = false, komunikat = komunikat }
end

local function GraczPrzySalonie(id)
    local ped = GetPlayerPed(id)
    if not ped or ped == 0 then return false end
    local wsp = GetEntityCoords(ped)
    local salon = Config.Sprzedawca.coords
    return #(wsp - vec3(salon.x, salon.y, salon.z)) <= Config.Sprzedawca.zasiegOperacji
end

local function GenerujTablice()
    -- PN + 6 cyfr. Kontrola kolizji w bazie przy każdej próbie.
    for _ = 1, 20 do
        local tablica = ('PN%06d'):format(math.random(0, 999999))
        local znaleziono = MySQL.scalar.await('SELECT plate FROM owned_vehicles WHERE plate = ? LIMIT 1', { tablica })
        if not znaleziono then return tablica end
    end
    return nil
end

local function GenerujVIN()
    if not Config.ObslugaVIN then return nil end
    if GetResourceState('piotreq_phone') ~= 'started' then
        error('ObslugaVIN jest wlaczona, ale piotreq_phone nie jest uruchomiony')
    end
    local vin = exports['piotreq_phone']:GenerateVIN()
    if type(vin) ~= 'string' or #vin == 0 then
        error('piotreq_phone zwrocil nieprawidlowy numer VIN')
    end
    return vin
end

local function StanKonta(xPlayer, metoda)
    if metoda == 'gotowka' then return xPlayer.getMoney() end
    if metoda == 'bank' then
        local konto = xPlayer.getAccount('bank')
        return konto and konto.money or 0
    end
    return 0
end

local function ZabierzPieniadze(xPlayer, metoda, kwota)
    if metoda == 'gotowka' then
        xPlayer.removeMoney(kwota, 'Salon samochodowy Project Nashville')
    else
        xPlayer.removeAccountMoney('bank', kwota, 'Salon samochodowy Project Nashville')
    end
end

local function OddajPieniadze(xPlayer, metoda, kwota)
    if metoda == 'gotowka' then
        xPlayer.addMoney(kwota, 'Zwrot platnosci za pojazd')
    else
        xPlayer.addAccountMoney('bank', kwota, 'Zwrot platnosci za pojazd')
    end
end

lib.callback.register('pn_car_dealer:rozpocznijJazde', function(source, model)
    if type(model) ~= 'string' or not pojazdyPoModelu[model] then
        return WynikBlad('Ten pojazd nie jest dostępny w salonie.')
    end
    if not ESX.GetPlayerFromId(source) or not GraczPrzySalonie(source) then
        return WynikBlad('Musisz znajdować się przy salonie.')
    end

    local teraz = os.time()
    if nastepnaJazda[source] and teraz < nastepnaJazda[source] then
        return WynikBlad(('Następna jazda będzie dostępna za %d sek.'):format(nastepnaJazda[source] - teraz))
    end

    nastepnaJazda[source] = teraz + Config.PrzerwaMiedzyJazdami
    return { ok = true, czas = Config.CzasJazdyTestowej }
end)

local function WykonajZakup(source, model, metoda)
    if type(model) ~= 'string' or type(metoda) ~= 'string' then
        return WynikBlad('Nieprawidłowe dane zakupu.')
    end

    local pojazd = pojazdyPoModelu[model]
    if not pojazd then return WynikBlad('Tego pojazdu nie ma w ofercie.') end
    if metoda ~= 'gotowka' and metoda ~= 'bank' then
        return WynikBlad('Nieprawidłowa metoda płatności.')
    end
    if not GraczPrzySalonie(source) then
        return WynikBlad('Musisz znajdować się przy salonie.')
    end

    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return WynikBlad('Nie znaleziono gracza.') end
    local identifier = xPlayer.getIdentifier()
    if not identifier then return WynikBlad('Nie można ustalić właściciela pojazdu.') end

    -- Serwer pobiera cenę wyłącznie z Config.Pojazdy, nigdy od klienta.
    if StanKonta(xPlayer, metoda) < pojazd.cena then
        return WynikBlad('Nie masz wystarczających środków.')
    end

    local tablica = GenerujTablice()
    if not tablica then return WynikBlad('Nie udało się nadać tablicy. Spróbuj ponownie.') end
    local vin = GenerujVIN() -- ewentualny błąd przed pobraniem pieniędzy

    local wlasciwosci = {
        model = joaat(pojazd.model),
        plate = tablica,
        fuelLevel = 100.0,
        engineHealth = 1000.0,
        bodyHealth = 1000.0
    }

    local zapytanie = 'INSERT INTO owned_vehicles (owner, plate, vehicle, type, stored'
    local wartosci = 'VALUES (?, ?, ?, ?, ?'
    local parametry = {
        identifier,
        tablica,
        json.encode(wlasciwosci),
        pojazd.typ or 'car',
        Config.StatusWGarazu
    }
    if Config.ObslugaVIN then
        zapytanie = zapytanie .. ', vin'
        wartosci = wartosci .. ', ?'
        parametry[#parametry + 1] = vin
    end
    zapytanie = zapytanie .. ') ' .. wartosci .. ')'

    ZabierzPieniadze(xPlayer, metoda, pojazd.cena)
    local zapisOk, idWiersza = pcall(function()
        return MySQL.insert.await(zapytanie, parametry)
    end)

    if not zapisOk or not idWiersza then
        local zwrotOk, bladZwrotu = pcall(function()
            OddajPieniadze(xPlayer, metoda, pojazd.cena)
        end)
        if not zwrotOk then
            print(('[pn_car_dealer] PILNE: nieudany zwrot $%d graczowi %s, blad: %s'):format(pojazd.cena, tostring(identifier), tostring(bladZwrotu)))
        end
        print(('[pn_car_dealer] Nieudany zapis pojazdu: %s'):format(tostring(idWiersza)))
        return WynikBlad('Zakup nie powiódł się. Sprawdź stan konta lub skontaktuj się z administracją.')
    end

    print(('[pn_car_dealer] Zakup: %s | %s | %s | $%d'):format(tostring(identifier), pojazd.model, tablica, pojazd.cena))
    return { ok = true, tablica = tablica }
end

lib.callback.register('pn_car_dealer:kupPojazd', function(source, model, metoda)
    if zakupWToku[source] then return WynikBlad('Poprzedni zakup jest jeszcze przetwarzany.') end
    zakupWToku[source] = true
    local ok, wynik = pcall(WykonajZakup, source, model, metoda)
    zakupWToku[source] = nil
    if not ok then
        print(('[pn_car_dealer] Blad zakupu, gracz %s: %s'):format(source, tostring(wynik)))
        return WynikBlad('Błąd serwera podczas zakupu. Skontaktuj się z administracją.')
    end
    return wynik
end)

-- Oddzielna funkcja zapobiega pomyłkom przy zamykaniu nawiasów eventu.
local function WyczyscDaneRozlaczonegoGracza()
    local id = source
    zakupWToku[id] = nil
    nastepnaJazda[id] = nil
end

AddEventHandler('playerDropped', WyczyscDaneRozlaczonegoGracza)
