'use strict';

/* Project Nashville — NUI Car Dealer. Bez bibliotek i bez bindów gry. */
const demo = new URLSearchParams(location.search).get('demo') === '1';
const stan = {
  otwarty: false,
  kategorie: [],
  pojazdy: [],
  wybrany: null,
  kategoria: 'wszystkie',
  szukanie: '',
  sortowanie: 'domyslnie',
  metoda: 'bank',
  waluta: '$',
  czasJazdy: 120,
  zajety: false,
  numerZadania: 0
};

const el = (id) => document.getElementById(id);
const ikonaAuta = `<svg viewBox="0 0 96 52" fill="none" aria-hidden="true"><path d="M7 30 16 26 29 14c4-4 9-6 16-6h16c8 0 13 4 18 11l7 11 4 3v9H7z"/><path d="m27 26 11-12h11v13H27Zm28-12h6c5 0 8 2 12 9l-18 4z"/><circle cx="26" cy="39" r="8"/><circle cx="73" cy="39" r="8"/><path d="M8 33h80M42 31h7"/></svg>`;
const ikonaMotocykla = `<svg viewBox="0 0 96 52" fill="none" aria-hidden="true"><circle cx="20" cy="37" r="11"/><circle cx="76" cy="37" r="11"/><path d="m20 37 20-19 13 19H20Zm33 0 12-19h-9m9 0h12l4 10M41 18l-6-7h-8M44 18h11M40 18l-4 19M76 37l-9-19"/></svg>`;

// Oryginalne zdjęcia samochodów z galerii pojazdów Cfx.re / FiveM.
// Dla aut add-on można wskazać własny URL przez pole "zdjecie" w config.lua.
function adresZdjecia(pojazd) {
  if (typeof pojazd.zdjecie === 'string' && /^(https:\/\/|images\/)/i.test(pojazd.zdjecie)) {
    return pojazd.zdjecie;
  }
  const model = String(pojazd.model || '').toLowerCase();
  if (!/^[a-z0-9_]+$/.test(model)) return null;
  return `https://docs.fivem.net/vehicles/${encodeURIComponent(model)}.webp`;
}

let opoznienieWyszukiwania = null;
let timerKomunikatu = null;
let kolejkaPodgladow = Promise.resolve();

function pieniadze(cena) {
  return new Intl.NumberFormat('pl-PL', { maximumFractionDigits: 0 }).format(Number(cena) || 0) + ' ' + stan.waluta;
}
function porownywalny(tekst) {
  return String(tekst || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLocaleLowerCase('pl-PL');
}
function kategoriaPojazdu(pojazd) {
  return stan.kategorie.find((k) => k.id === pojazd.kategoria)?.nazwa || 'Inne pojazdy';
}
function markaModel(nazwa) {
  const fragmenty = String(nazwa || '').trim().split(/\s+/);
  return { marka: fragmenty[0] || '—', model: fragmenty.slice(1).join(' ') || fragmenty[0] || '—' };
}
function powiadom(tekst, czyBlad = false) {
  const komunikat = el('komunikat');
  komunikat.textContent = tekst;
  komunikat.className = 'komunikat widoczny ' + (czyBlad ? 'blad' : 'sukces');
  clearTimeout(timerKomunikatu);
  timerKomunikatu = setTimeout(() => komunikat.classList.remove('widoczny'), 3900);
}
async function wykonaj(akcja, dane = {}) {
  if (demo) {
    if (akcja === 'kup') return { ok: true, tablica: 'PN123456' };
    if (akcja === 'jazda') return { ok: true, czas: stan.czasJazdy };
    return { ok: true };
  }
  try {
    const nazwaZasobu = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'pn_car_dealer';
    const odpowiedz = await fetch(`https://${nazwaZasobu}/${akcja}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(dane)
    });
    if (!odpowiedz.ok) throw new Error('Błąd połączenia z interfejsem');
    return await odpowiedz.json();
  } catch (blad) {
    return { ok: false, komunikat: 'Nie można połączyć się ze skryptem salonu.' };
  }
}
function otworz(dane) {
  stan.kategorie = Array.isArray(dane.kategorie) ? dane.kategorie : [];
  stan.pojazdy = Array.isArray(dane.pojazdy) ? dane.pojazdy : [];
  stan.waluta = typeof dane.waluta === 'string' ? dane.waluta : '$';
  stan.czasJazdy = Number(dane.czasJazdy) || 120;
  if (typeof dane.kolor === 'string' && /^#[\da-f]{6}$/i.test(dane.kolor)) {
    document.documentElement.style.setProperty('--accent', dane.kolor);
  }
  stan.otwarty = true;
  stan.kategoria = 'wszystkie';
  stan.szukanie = '';
  stan.sortowanie = 'domyslnie';
  stan.metoda = 'bank';
  stan.zajety = false;
  stan.numerZadania++;
  stan.wybrany = stan.pojazdy[0] || null;
  el('szukaj').value = '';
  el('sortowanie').value = 'domyslnie';
  el('czas-testu').textContent = stan.czasJazdy + ' SEK.';
  el('modal-potwierdz').hidden = true;
  el('modal-sukces').hidden = true;
  el('brak-podgladu').hidden = true;
  // Dopiero komunikat Lua 'otworz' odkrywa NUI. Przy starcie pozostaje niewidoczne.
  el('aplikacja').hidden = false;
  el('aplikacja').classList.add('otwarta');
  el('aplikacja').setAttribute('aria-hidden', 'false');
  aktualizujPlatnosci();
  odswiezKategorie();
  odswiezListe();
  odswiezSzczegoly();
}
function zamknijLokalnie() {
  stan.otwarty = false;
  stan.numerZadania++;
  stan.zajety = false;
  el('aplikacja').classList.remove('otwarta');
  el('aplikacja').hidden = true;
  el('aplikacja').setAttribute('aria-hidden', 'true');
  el('modal-potwierdz').hidden = true;
  el('modal-sukces').hidden = true;
}
async function zamknij() {
  if (!stan.otwarty) return;
  zamknijLokalnie();
  await wykonaj('zamknij');
}
function odswiezKategorie() {
  const kontener = el('kategorie');
  kontener.replaceChildren();
  const kategorie = [{ id: 'wszystkie', nazwa: 'Wszystkie' }, ...stan.kategorie];
  el('liczba-kategorii').textContent = String(stan.kategorie.length).padStart(2, '0');
  for (const kategoria of kategorie) {
    const przycisk = document.createElement('button');
    przycisk.type = 'button';
    przycisk.className = 'kategoria-przycisk' + (stan.kategoria === kategoria.id ? ' aktywna' : '');
    const ilosc = kategoria.id === 'wszystkie' ? stan.pojazdy.length : stan.pojazdy.filter((p) => p.kategoria === kategoria.id).length;
    const nazwa = document.createElement('span');
    nazwa.textContent = kategoria.id === 'wszystkie' ? 'Wszystkie' : kategoria.nazwa.replace('Samochody ', '');
    const liczba = document.createElement('span');
    liczba.className = 'ilosc';
    liczba.textContent = String(ilosc);
    przycisk.append(nazwa, liczba);
    przycisk.addEventListener('click', () => {
      stan.kategoria = kategoria.id;
      odswiezKategorie();
      odswiezListe();
      const widoczne = przefiltruj();
      if (widoczne.length && !widoczne.includes(stan.wybrany)) wybierz(widoczne[0]);
    });
    kontener.append(przycisk);
  }
}
function przefiltruj() {
  const szukane = porownywalny(stan.szukanie.trim());
  const pojazdy = stan.pojazdy.filter((p) =>
    (stan.kategoria === 'wszystkie' || p.kategoria === stan.kategoria) &&
    (!szukane || porownywalny(p.nazwa + ' ' + p.model + ' ' + kategoriaPojazdu(p)).includes(szukane))
  );
  if (stan.sortowanie === 'rosnaco') pojazdy.sort((a, b) => a.cena - b.cena);
  if (stan.sortowanie === 'malejaco') pojazdy.sort((a, b) => b.cena - a.cena);
  if (stan.sortowanie === 'alfabetycznie') pojazdy.sort((a, b) => a.nazwa.localeCompare(b.nazwa, 'pl'));
  return pojazdy;
}
function odswiezListe() {
  const lista = el('lista-pojazdow');
  const pojazdy = przefiltruj();
  lista.replaceChildren();
  el('liczba-pojazdow').textContent = String(pojazdy.length).padStart(2, '0');
  if (!pojazdy.length) {
    const puste = document.createElement('div');
    puste.className = 'pusto';
    puste.textContent = 'Nie znaleziono pojazdów. Zmień kategorię albo wyszukiwanie.';
    lista.append(puste);
    return;
  }
  for (const pojazd of pojazdy) {
    const karta = document.createElement('button');
    karta.type = 'button';
    karta.className = 'pojazd-karta' + (stan.wybrany?.model === pojazd.model ? ' aktywna' : '');
    karta.setAttribute('aria-label', `Wybierz ${pojazd.nazwa}, cena ${pieniadze(pojazd.cena)}`);
    const ikona = document.createElement('div');
    ikona.className = 'pojazd-miniatura' + (pojazd.typ === 'bike' ? ' motocykl' : '');
    // Miniatura z FiveM: jeśli obraz nie istnieje (np. samochód add-on),
    // pokazujemy lokalną ikonę zastępczą zamiast pustego/błędnego zdjęcia.
    const awaryjnaIkona = document.createElement('span');
    awaryjnaIkona.className = 'miniatura-awaryjna';
    awaryjnaIkona.innerHTML = pojazd.typ === 'bike' ? ikonaMotocykla : ikonaAuta;
    ikona.append(awaryjnaIkona);
    const zrodlo = adresZdjecia(pojazd);
    if (zrodlo) {
      const zdjecie = document.createElement('img');
      zdjecie.className = 'miniatura-zdjecie';
      zdjecie.alt = `Zdjęcie ${pojazd.nazwa} z galerii GTA V/FiveM`;
      zdjecie.loading = 'lazy';
      zdjecie.decoding = 'async';
      zdjecie.addEventListener('load', () => {
        zdjecie.classList.add('wczytane');
        awaryjnaIkona.classList.add('ukryta');
      });
      zdjecie.addEventListener('error', () => {
        zdjecie.remove();
        awaryjnaIkona.classList.remove('ukryta');
      });
      zdjecie.src = zrodlo;
      ikona.append(zdjecie);
    }
    const dane = document.createElement('div');
    dane.className = 'pojazd-tresc';
    const marka = document.createElement('small');
    marka.textContent = markaModel(pojazd.nazwa).marka.toLocaleUpperCase('pl-PL');
    const nazwa = document.createElement('b');
    nazwa.textContent = markaModel(pojazd.nazwa).model;
    const cena = document.createElement('strong');
    cena.textContent = pieniadze(pojazd.cena);
    dane.append(marka, nazwa, cena);
    const strzalka = document.createElement('span');
    strzalka.className = 'pojazd-prawa';
    strzalka.textContent = '›';
    karta.append(ikona, dane, strzalka);
    karta.addEventListener('click', () => wybierz(pojazd));
    lista.append(karta);
  }
}
function odswiezSzczegoly() {
  const pojazd = stan.wybrany;
  el('kup').disabled = !pojazd || stan.zajety;
  el('jazda').disabled = !pojazd || stan.zajety;
  if (!pojazd) return;
  const opis = markaModel(pojazd.nazwa);
  const nr = stan.pojazdy.indexOf(pojazd) + 1;
  el('numer-oferty').textContent = String(nr).padStart(3, '0');
  el('marka-pojazdu').textContent = opis.marka.toLocaleUpperCase('pl-PL');
  el('nazwa-pojazdu').textContent = opis.model;
  el('kategoria-pojazdu').textContent = kategoriaPojazdu(pojazd);
  el('model-pojazdu').textContent = pojazd.model;
  el('model-glowny').textContent = pojazd.model.toLocaleUpperCase('pl-PL');
  el('nazwa-na-scenie').textContent = pojazd.nazwa;
  el('cena-pojazdu').textContent = pieniadze(pojazd.cena);
  el('spec-marka').textContent = opis.marka;
  el('spec-kategoria').textContent = kategoriaPojazdu(pojazd);
}
async function wybierz(pojazd) {
  if (!stan.otwarty || !pojazd) return;
  stan.wybrany = pojazd;
  stan.numerZadania++;
  const zadanie = stan.numerZadania;
  odswiezListe();
  odswiezSzczegoly();
  el('brak-podgladu').hidden = true;
  // Kolejka chroni client/main.lua przed równoległym ładowaniem kilku modeli.
  const zadaniePodgladu = kolejkaPodgladow.catch(() => {}).then(async () => {
    if (!stan.otwarty || stan.numerZadania !== zadanie) return;
    const wynik = await wykonaj('wybierz', { model: pojazd.model });
    if (!stan.otwarty || stan.numerZadania !== zadanie) return;
    if (!wynik?.ok) {
      el('brak-podgladu').hidden = false;
      powiadom(wynik?.komunikat || 'Nie udało się wyświetlić podglądu pojazdu.', true);
    }
  });
  kolejkaPodgladow = zadaniePodgladu;
  await zadaniePodgladu;
}
function aktualizujPlatnosci() {
  for (const przycisk of document.querySelectorAll('.metoda')) {
    const wybrany = przycisk.dataset.metoda === stan.metoda;
    przycisk.classList.toggle('aktywna', wybrany);
    przycisk.setAttribute('aria-checked', String(wybrany));
  }
}
function otworzPotwierdzenie() {
  if (!stan.wybrany || stan.zajety) return;
  el('modal-auto').textContent = stan.wybrany.nazwa;
  el('modal-metoda').textContent = stan.metoda === 'bank' ? 'Konto bankowe' : 'Gotówka';
  el('modal-cena').textContent = pieniadze(stan.wybrany.cena);
  el('modal-potwierdz').hidden = false;
}
async function zatwierdzZakup() {
  if (!stan.wybrany || stan.zajety) return;
  const pojazd = stan.wybrany;
  const metoda = stan.metoda;
  stan.zajety = true;
  el('modal-kup').disabled = true;
  el('modal-kup').textContent = 'Trwa przetwarzanie…';
  odswiezSzczegoly();
  const wynik = await wykonaj('kup', { model: pojazd.model, metoda });
  stan.zajety = false;
  el('modal-kup').disabled = false;
  el('modal-kup').innerHTML = 'Potwierdź zakup <span>→</span>';
  odswiezSzczegoly();
  if (!stan.otwarty) return;
  if (!wynik?.ok) {
    powiadom(wynik?.komunikat || 'Zakup się nie powiódł.', true);
    return;
  }
  el('modal-potwierdz').hidden = true;
  el('sukces-tablica').textContent = wynik.tablica || '—';
  el('modal-sukces').hidden = false;
}
async function jazdaTestowa() {
  if (!stan.wybrany || stan.zajety) return;
  stan.zajety = true;
  odswiezSzczegoly();
  const wynik = await wykonaj('jazda', { model: stan.wybrany.model });
  stan.zajety = false;
  odswiezSzczegoly();
  if (!wynik?.ok) {
    if (stan.otwarty) powiadom(wynik?.komunikat || 'Nie udało się rozpocząć jazdy testowej.', true);
    return;
  }
  zamknijLokalnie(); // Lua zamyka salon i oddaje sterowanie graczowi.
}

el('zamknij').addEventListener('click', zamknij);
el('szukaj').addEventListener('input', (event) => {
  clearTimeout(opoznienieWyszukiwania);
  opoznienieWyszukiwania = setTimeout(() => {
    stan.szukanie = event.target.value;
    odswiezListe();
    const widoczne = przefiltruj();
    if (widoczne.length && !widoczne.includes(stan.wybrany)) wybierz(widoczne[0]);
  }, 110);
});
el('sortowanie').addEventListener('change', (event) => { stan.sortowanie = event.target.value; odswiezListe(); });
for (const metoda of document.querySelectorAll('.metoda')) {
  metoda.addEventListener('click', () => { stan.metoda = metoda.dataset.metoda; aktualizujPlatnosci(); });
}
el('obroc-lewo').addEventListener('click', async () => { const r = await wykonaj('obroc', { kierunek: 'lewo' }); if (!r.ok) powiadom(r.komunikat || 'Brak podglądu.', true); });
el('obroc-prawo').addEventListener('click', async () => { const r = await wykonaj('obroc', { kierunek: 'prawo' }); if (!r.ok) powiadom(r.komunikat || 'Brak podglądu.', true); });
el('kup').addEventListener('click', otworzPotwierdzenie);
el('jazda').addEventListener('click', jazdaTestowa);
el('modal-anuluj').addEventListener('click', () => { if (!stan.zajety) el('modal-potwierdz').hidden = true; });
el('modal-anuluj-x').addEventListener('click', () => { if (!stan.zajety) el('modal-potwierdz').hidden = true; });
el('modal-kup').addEventListener('click', zatwierdzZakup);
el('sukces-zamknij').addEventListener('click', () => { el('modal-sukces').hidden = true; });
document.addEventListener('keydown', (event) => {
  // Escape zamyka zwykłe okno UI; nie jest przypisaniem klawisza w grze.
  if (event.key !== 'Escape' || !stan.otwarty) return;
  if (stan.zajety) return;
  if (!el('modal-sukces').hidden) { el('modal-sukces').hidden = true; return; }
  if (!el('modal-potwierdz').hidden) { el('modal-potwierdz').hidden = true; return; }
  zamknij();
});
window.addEventListener('message', (event) => {
  const dane = event.data;
  if (!dane || typeof dane !== 'object') return;
  if (dane.akcja === 'otworz') otworz(dane);
  if (dane.akcja === 'zamknij') zamknijLokalnie();
});
// Zawsze zaczynamy z NUI schowanym, nawet po ponownym załadowaniu CEF.
zamknijLokalnie();
wykonaj('gotowe');

/* Wbudowany podgląd wyglądu w przeglądarce: index.html?demo=1.
   Dane demonstracyjne NIE są używane w grze. */
if (demo) {
  document.body.classList.add('demo-mode');
  otworz({
    nazwaSalonu: 'Project Nashville | Salon samochodowy', waluta: '$', czasJazdy: 120,
    kategorie: [
      { id: 'sportowe', nazwa: 'Samochody sportowe' },
      { id: 'sedany', nazwa: 'Sedany' },
      { id: 'suv', nazwa: 'SUV i terenowe' },
      { id: 'kompaktowe', nazwa: 'Samochody kompaktowe' },
      { id: 'motocykle', nazwa: 'Motocykle' }
    ],
    pojazdy: [
      { model: 'elegy2', nazwa: 'Annis Elegy RH8', kategoria: 'sportowe', cena: 79000, typ: 'car' },
      { model: 'sultan', nazwa: 'Karin Sultan', kategoria: 'sportowe', cena: 44500, typ: 'car' },
      { model: 'buffalo', nazwa: 'Bravado Buffalo', kategoria: 'sportowe', cena: 52500, typ: 'car' },
      { model: 'oracle2', nazwa: 'Übermacht Oracle', kategoria: 'sedany', cena: 24500, typ: 'car' },
      { model: 'tailgater', nazwa: 'Obey Tailgater', kategoria: 'sedany', cena: 29500, typ: 'car' },
      { model: 'baller', nazwa: 'Gallivanter Baller', kategoria: 'suv', cena: 38000, typ: 'car' },
      { model: 'granger', nazwa: 'Declasse Granger', kategoria: 'suv', cena: 42500, typ: 'car' },
      { model: 'blista', nazwa: 'Dinka Blista', kategoria: 'kompaktowe', cena: 12500, typ: 'car' },
      { model: 'bati', nazwa: 'Pegassi Bati 801', kategoria: 'motocykle', cena: 21000, typ: 'bike' }
    ]
  });
}
