local npc = nil
local blip = nil
local pojazdPodgladu = nil
local pojazdTestowy = nil
local kameraSalonu = nil
local salonOtwarty = false
local interfejsGotowy = false
local podgladWTrakcie = false
local zakupWTrakcie = false
local tokenJazdy = 0
local testWTrakcie = false
local radarBylWidoczny = nil

local pojazdyPoModelu = {}
for _, pojazd in ipairs(Config.Pojazdy) do
    pojazdyPoModelu[pojazd.model] = pojazd
end

local function Powiadom(tekst, typ)
    lib.notify({
        title = 'Project Nashville | Car Dealer',
        description = tekst,
        type = typ or 'inform'
    })
end

local function BliskoSalonu()
    local pozycja = GetEntityCoords(PlayerPedId())
    local salon = Config.Sprzedawca.coords
    return #(pozycja - vec3(salon.x, salon.y, salon.z)) <= Config.Sprzedawca.zasiegOperacji
end

local function UsunPojazd(pojazd)
    if pojazd and DoesEntityExist(pojazd) then
        SetEntityAsMissionEntity(pojazd, true, true)
        DeleteVehicle(pojazd)
        if DoesEntityExist(pojazd) then DeleteEntity(pojazd) end
    end
end

local function UsunPodglad()
    UsunPojazd(pojazdPodgladu)
    pojazdPodgladu = nil
end

local function UtworzPojazd(model, pozycja)
    local hash = joaat(model)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        return nil, 'Model pojazdu jest niedostępny na tym serwerze.'
    end

    local ok = pcall(function() lib.requestModel(hash, 10000) end)
    if not ok or not HasModelLoaded(hash) then
        return nil, 'Nie udało się załadować modelu pojazdu.'
    end

    -- Egzemplarze pokazowe i testowe pozostają lokalne i nie są własnością gracza.
    local pojazd = CreateVehicle(hash, pozycja.x, pozycja.y, pozycja.z, pozycja.w, false, false)
    SetModelAsNoLongerNeeded(hash)
    if pojazd == 0 or not DoesEntityExist(pojazd) then
        return nil, 'Nie udało się utworzyć pojazdu.'
    end

    SetEntityAsMissionEntity(pojazd, true, true)
    SetVehicleOnGroundProperly(pojazd)
    SetVehicleDirtLevel(pojazd, 0.0)
    SetVehicleFuelLevel(pojazd, 100.0)
    SetVehicleNumberPlateText(pojazd, 'PN SALON')
    return pojazd
end

local function UstawKamere()
    if not salonOtwarty or not pojazdPodgladu or not DoesEntityExist(pojazdPodgladu) then return end

    local ustawienia = Config.UI or {}
    local punkt = ustawienia.PozycjaKamery
    if not punkt then
        print('[pn_car_dealer] Brak Config.UI.PozycjaKamery w config.lua')
        return
    end

    local pozycjaPojazdu = GetEntityCoords(pojazdPodgladu)
    local motocykl = GetVehicleClass(pojazdPodgladu) == 8
    local mnoznik = motocykl and (ustawienia.MnoznikKameryMotocykl or 0.73) or 1.0
    local x, y, z

    -- WAŻNE: koordynaty świata (np. -36, -1092, 27) NIE SĄ offsetem auta.
    -- Poprzednio każda wartość była przekazywana do GetOffsetFromEntityInWorldCoords,
    -- co odsyłało kamerę nawet ponad kilometr od salonu (np. pod Burger Shot).
    if ustawienia.TrybKamery == 'wzgledem_pojazdu' then
        -- Tryb opcjonalny dla graczy, którzy konfigurują lokalny offset.
        local swiat = GetOffsetFromEntityInWorldCoords(
            pojazdPodgladu,
            punkt.x * mnoznik,
            punkt.y * mnoznik,
            punkt.z * mnoznik
        )
        x, y, z = swiat.x, swiat.y, swiat.z
    else
        -- Domyślnie PozycjaKamery jest ABSOLUTNĄ pozycją w świecie FiveM.
        x, y, z = punkt.x, punkt.y, punkt.z
        if motocykl then
            -- Delikatne zbliżenie do mniejszego pojazdu, bez zmiany miejsca salonu.
            x = pozycjaPojazdu.x + (x - pozycjaPojazdu.x) * mnoznik
            y = pozycjaPojazdu.y + (y - pozycjaPojazdu.y) * mnoznik
            z = pozycjaPojazdu.z + (z - pozycjaPojazdu.z) * mnoznik + 0.25
        end
    end

    local nowaKamera = false
    if not kameraSalonu or not DoesCamExist(kameraSalonu) then
        kameraSalonu = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        nowaKamera = true
    end

    SetCamCoord(kameraSalonu, x, y, z)
    -- Patrzy dokładnie na prawdziwy pojazd; także po zmianie modelu na dłuższy SUV.
    PointCamAtCoord(kameraSalonu, pozycjaPojazdu.x, pozycjaPojazdu.y, pozycjaPojazdu.z + 0.55)
    SetCamFov(kameraSalonu, ustawienia.PoleWidzenia or 49.0)
    SetFocusEntity(pojazdPodgladu)
    if nowaKamera then
        SetCamActive(kameraSalonu, true)
        RenderScriptCams(true, true, 450, true, true)
    end
end

local function UsunKamere()
    if kameraSalonu then
        RenderScriptCams(false, true, 300, true, true)
        DestroyCam(kameraSalonu, false)
        kameraSalonu = nil
        ClearFocus()
    end
end

local function ZamknijSalon()
    local bylOtwarty = salonOtwarty
    salonOtwarty = false
    -- Zamyka NUI również po rozjechaniu się stanu CEF i klienta.
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ akcja = 'zamknij' })
    UsunKamere()
    UsunPodglad()
    if radarBylWidoczny ~= nil then
        DisplayRadar(radarBylWidoczny)
        radarBylWidoczny = nil
    end
    return bylOtwarty
end

local function ZakonczenieJazdy(czyPowiadomic)
    if not testWTrakcie then
        if czyPowiadomic then Powiadom('Nie masz aktywnej jazdy testowej.', 'error') end
        return false
    end

    tokenJazdy = tokenJazdy + 1
    testWTrakcie = false
    local ped = PlayerPedId()
    local bylWTestowym = pojazdTestowy and DoesEntityExist(pojazdTestowy)
        and GetVehiclePedIsIn(ped, false) == pojazdTestowy

    if bylWTestowym then
        TaskLeaveVehicle(ped, pojazdTestowy, 16)
        Wait(500)
    end

    UsunPojazd(pojazdTestowy)
    pojazdTestowy = nil

    if bylWTestowym then
        local p = Config.Sprzedawca.coords
        SetEntityCoords(ped, p.x + 2.0, p.y + 2.0, p.z, false, false, false, false)
    end

    if czyPowiadomic then Powiadom('Jazda testowa została zakończona.', 'success') end
    return true
end

local function WyswietlPodglad(pojazd)
    if not salonOtwarty or not BliskoSalonu() then
        return { ok = false, komunikat = 'Musisz znajdować się przy salonie.' }
    end
    if testWTrakcie then
        return { ok = false, komunikat = 'Najpierw zakończ jazdę testową.' }
    end
    local poczatek = GetGameTimer()
    while podgladWTrakcie and GetGameTimer() - poczatek < 12000 do
        Wait(50)
    end
    if podgladWTrakcie then
        return { ok = false, komunikat = 'Poprzedni podgląd jeszcze się ładuje.' }
    end
    if pojazdPodgladu and DoesEntityExist(pojazdPodgladu)
        and GetEntityModel(pojazdPodgladu) == joaat(pojazd.model) then
        UstawKamere()
        return { ok = true }
    end

    podgladWTrakcie = true
    UsunPodglad()
    local pojazdNowy, blad = UtworzPojazd(pojazd.model, Config.MiejscePodgladu)
    if not salonOtwarty or not BliskoSalonu() then
        UsunPojazd(pojazdNowy)
        podgladWTrakcie = false
        return { ok = false, komunikat = 'Podgląd został zamknięty.' }
    end
    if pojazdNowy then
        pojazdPodgladu = pojazdNowy
        SetVehicleDoorsLocked(pojazdPodgladu, 2)
        SetVehicleEngineOn(pojazdPodgladu, false, true, true)
        FreezeEntityPosition(pojazdPodgladu, true)
        SetEntityInvincible(pojazdPodgladu, true)
        SetEntityCollision(pojazdPodgladu, false, false)
        UstawKamere()
    end
    podgladWTrakcie = false
    return pojazdNowy and { ok = true } or { ok = false, komunikat = blad }
end

local function RozpocznijJazde(pojazd)
    if testWTrakcie then
        return { ok = false, komunikat = 'Trwa już jazda testowa.' }
    end
    if not salonOtwarty or not BliskoSalonu() then
        return { ok = false, komunikat = 'Wróć do salonu, aby rozpocząć jazdę.' }
    end
    local p = Config.MiejsceJazdyTestowej
    if IsAnyVehicleNearPoint(p.x, p.y, p.z, 3.0) then
        return { ok = false, komunikat = 'Miejsce rozpoczęcia jazdy jest zajęte.' }
    end

    local wynik = lib.callback.await('pn_car_dealer:rozpocznijJazde', false, pojazd.model)
    if not wynik or not wynik.ok then
        return { ok = false, komunikat = (wynik and wynik.komunikat) or 'Nie udało się rozpocząć jazdy.' }
    end

    local pojazdNowy, blad = UtworzPojazd(pojazd.model, Config.MiejsceJazdyTestowej)
    if not pojazdNowy then return { ok = false, komunikat = blad } end

    pojazdTestowy = pojazdNowy
    testWTrakcie = true
    tokenJazdy = tokenJazdy + 1
    local aktualnyToken = tokenJazdy
    SetVehicleNumberPlateText(pojazdTestowy, 'PN TEST')
    SetVehicleEngineOn(pojazdTestowy, true, true, false)
    SetVehicleDoorsLocked(pojazdTestowy, 1)
    SetPedIntoVehicle(PlayerPedId(), pojazdTestowy, -1)

    local czas = wynik.czas or Config.CzasJazdyTestowej
    ZamknijSalon()
    Powiadom(('Jazda testowa: %d sek. Aby zakończyć, wpisz /%s.'):format(czas, Config.KomendaZakonczeniaJazdy), 'success')
    SetTimeout(czas * 1000, function()
        if aktualnyToken == tokenJazdy and testWTrakcie then
            ZakonczenieJazdy(false)
            Powiadom('Czas jazdy testowej upłynął.', 'inform')
        end
    end)
    return { ok = true, czas = czas }
end

local function KupPojazd(pojazd, metoda)
    if not salonOtwarty or not BliskoSalonu() then
        return { ok = false, komunikat = 'Musisz być przy salonie, aby kupić pojazd.' }
    end
    if testWTrakcie then
        return { ok = false, komunikat = 'Zakończ jazdę testową przed zakupem.' }
    end
    if zakupWTrakcie then
        return { ok = false, komunikat = 'Poprzedni zakup jest jeszcze przetwarzany.' }
    end
    if metoda ~= 'bank' and metoda ~= 'gotowka' then
        return { ok = false, komunikat = 'Nieprawidłowa metoda płatności.' }
    end

    zakupWTrakcie = true
    local ok, wynik = pcall(function()
        return lib.callback.await('pn_car_dealer:kupPojazd', false, pojazd.model, metoda)
    end)
    zakupWTrakcie = false

    if not ok then
        print(('[pn_car_dealer] Błąd żądania zakupu: %s'):format(tostring(wynik)))
        return { ok = false, komunikat = 'Wystąpił problem z połączeniem z serwerem.' }
    end
    if not wynik or not wynik.ok then
        return { ok = false, komunikat = (wynik and wynik.komunikat) or 'Nie udało się kupić pojazdu.' }
    end

    Powiadom(('Zakupiono %s. Tablica: %s.'):format(pojazd.nazwa, wynik.tablica), 'success')
    return { ok = true, tablica = wynik.tablica }
end

local function WyslijDane()
    SendNUIMessage({
        akcja = 'otworz',
        nazwaSalonu = Config.NazwaSalonu,
        waluta = Config.Waluta,
        kategorie = Config.Kategorie,
        pojazdy = Config.Pojazdy,
        czasJazdy = Config.CzasJazdyTestowej,
        kolor = Config.UI.KolorAkcentu
    })
end

local function OtworzSalon()
    if salonOtwarty then return true end
    if testWTrakcie then
        Powiadom('Zakończ jazdę testową przed otwarciem salonu.', 'error')
        return false
    end
    if not BliskoSalonu() then
        Powiadom('Musisz znajdować się przy salonie samochodowym.', 'error')
        return false
    end

    -- Nigdy nie przechwytuj kursora i ekranu, dopóki CEF nie zgłosi gotowości.
    local startLadowania = GetGameTimer()
    while not interfejsGotowy and GetGameTimer() - startLadowania < 5000 do
        Wait(50)
    end
    if not interfejsGotowy then
        Powiadom('Interfejs salonu nie załadował się. Spróbuj ponownie lub zrestartuj zasób.', 'error')
        return false
    end

    salonOtwarty = true
    radarBylWidoczny = not IsRadarHidden()
    DisplayRadar(false)
    SetNuiFocus(true, true)
    WyslijDane()
    if Config.Pojazdy[1] then
        local wynik = WyswietlPodglad(Config.Pojazdy[1])
        if not wynik.ok then Powiadom(wynik.komunikat, 'error') end
    end
    return true
end

RegisterNUICallback('gotowe', function(_, cb)
    interfejsGotowy = true
    cb({ ok = true })
    if salonOtwarty then WyslijDane() end
end)

-- Zabezpieczenie: przy uruchomieniu resource nie otwieramy NUI ani kamery.
-- Wymusza też zwolnienie fokusu po przypadkowym restarcie klienta.
CreateThread(function()
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ akcja = 'zamknij' })
end)

RegisterNUICallback('zamknij', function(_, cb)
    ZamknijSalon()
    cb({ ok = true })
end)

RegisterNUICallback('wybierz', function(dane, cb)
    local model = dane and dane.model
    local pojazd = type(model) == 'string' and pojazdyPoModelu[model] or nil
    if not pojazd then
        cb({ ok = false, komunikat = 'Ten pojazd nie jest dostępny.' })
        return
    end
    cb(WyswietlPodglad(pojazd))
end)

RegisterNUICallback('obroc', function(dane, cb)
    if not salonOtwarty or not BliskoSalonu() or not pojazdPodgladu or not DoesEntityExist(pojazdPodgladu) then
        cb({ ok = false, komunikat = 'Podgląd nie jest dostępny.' })
        return
    end
    local kierunek = dane and dane.kierunek
    if kierunek ~= 'lewo' and kierunek ~= 'prawo' then
        cb({ ok = false })
        return
    end
    local kat = kierunek == 'lewo' and -22.5 or 22.5
    SetEntityHeading(pojazdPodgladu, (GetEntityHeading(pojazdPodgladu) + kat) % 360.0)
    -- Kamera nie obraca się razem z autem, aby gracz widział zmianę perspektywy.
    cb({ ok = true })
end)

RegisterNUICallback('jazda', function(dane, cb)
    local model = dane and dane.model
    local pojazd = type(model) == 'string' and pojazdyPoModelu[model] or nil
    if not pojazd then
        cb({ ok = false, komunikat = 'Ten pojazd nie jest dostępny.' })
        return
    end
    cb(RozpocznijJazde(pojazd))
end)

RegisterNUICallback('kup', function(dane, cb)
    local model = dane and dane.model
    local pojazd = type(model) == 'string' and pojazdyPoModelu[model] or nil
    if not pojazd then
        cb({ ok = false, komunikat = 'Ten pojazd nie jest dostępny.' })
        return
    end
    cb(KupPojazd(pojazd, dane.metoda))
end)

RegisterCommand(Config.KomendaSalonu, function()
    OtworzSalon()
end, false)

RegisterCommand(Config.KomendaZakonczeniaJazdy, function()
    ZakonczenieJazdy(true)
end, false)

-- Awaryjne zamknięcie UI bez żadnego binda klawisza.
RegisterCommand(Config.KomendaZamknieciaSalonu, function()
    ZamknijSalon()
end, false)

exports('OtworzSalon', OtworzSalon)
exports('ZamknijSalon', ZamknijSalon)
exports('ZakonczJazdeTestowa', function() return ZakonczenieJazdy(true) end)

CreateThread(function()
    local model = joaat(Config.Sprzedawca.model)
    if not IsModelInCdimage(model) then
        print('[pn_car_dealer] Nieprawidłowy model sprzedawcy w config.lua')
        return
    end
    lib.requestModel(model, 10000)
    local p = Config.Sprzedawca.coords
    npc = CreatePed(4, model, p.x, p.y, p.z - 1.0, p.w, false, true)
    SetModelAsNoLongerNeeded(model)
    if npc == 0 then return end

    SetEntityInvincible(npc, true)
    SetBlockingOfNonTemporaryEvents(npc, true)
    FreezeEntityPosition(npc, true)

    exports.ox_target:addLocalEntity(npc, {
        {
            name = 'pn_car_dealer_menu',
            icon = 'fa-solid fa-car',
            label = 'Otwórz salon samochodowy',
            distance = Config.Sprzedawca.zasiegInterakcji,
            onSelect = function() OtworzSalon() end
        }
    })

    if Config.Blip.wlaczony then
        blip = AddBlipForCoord(p.x, p.y, p.z)
        SetBlipSprite(blip, Config.Blip.sprite)
        SetBlipDisplay(blip, 4)
        SetBlipScale(blip, Config.Blip.skala)
        SetBlipColour(blip, Config.Blip.kolor)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(Config.Blip.nazwa)
        EndTextCommandSetBlipName(blip)
    end
end)

-- Zabezpieczenie przed pozostawieniem kursora i kamery po przerwaniu pracy zasobu.
AddEventHandler('onResourceStop', function(zatrzymanyZasob)
    if zatrzymanyZasob ~= GetCurrentResourceName() then return end
    ZamknijSalon()
    -- Reset także wtedy, gdy salonOtwarty było już false.
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ akcja = 'zamknij' })
    UsunPodglad()
    UsunPojazd(pojazdTestowy)
    if npc and DoesEntityExist(npc) then
        exports.ox_target:removeLocalEntity(npc, 'pn_car_dealer_menu')
        DeleteEntity(npc)
    end
    if blip and DoesBlipExist(blip) then RemoveBlip(blip) end
end)

-- Jeśli ktoś oddali się od salonu przy otwartym UI, zamknij je automatycznie.
CreateThread(function()
    while true do
        Wait(salonOtwarty and 1000 or 1500)
        if salonOtwarty and (not BliskoSalonu() or IsEntityDead(PlayerPedId())) then
            ZamknijSalon()
        end
    end
end)

-- Nie pokazujemy standardowego HUD nad ofertą i widokiem samochodu.
CreateThread(function()
    while true do
        if salonOtwarty then
            Wait(0)
            HideHudAndRadarThisFrame()
        else
            Wait(500)
        end
    end
end)
