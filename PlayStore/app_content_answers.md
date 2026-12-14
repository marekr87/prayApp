# Play Console – App content (odpowiedzi do przeklejenia)

Play Console → **Policy and programs → App content**. Odpowiedzi wynikają z kodu aplikacji (wersja 1.6):
brak uprawnienia INTERNET, brak bibliotek analitycznych i reklamowych, wszystkie dane w pamięci telefonu.
Z Google Play services używane są tylko: okno oceny (In-App Review) i Wearable Data Layer (telefon ↔ zegarek).

## Privacy policy
`https://marekr87.github.io/prayApp/privacy.html`
(Przed wysłaniem 1.6 opublikuj nową wersję z `PlayStore/privacy.html` – dochodzi w niej zegarek,
okno oceny Google Play i linki z zaproszeniami.)

## App access
**All functionality is available without special access** – bez logowania i bez konta.

## Ads
**No, my app does not contain ads.**

## Content rating (kwestionariusz IARC)
- E-mail: prayAppRosary@outlook.com
- Category: **Reference, News, or Educational**
  (alternatywnie „All Other App Types”; treść religijna sama w sobie nie jest oceniana jako drastyczna)
- Na wszystkie pytania o przemoc, seks, wulgaryzmy, narkotyki, hazard, strach: **No**
- Users can interact / exchange content: **No** (udostępnianie, zaproszenia do róży i prośby o modlitwę
  idą przez systemowy panel udostępniania – aplikacja nie ma czatu ani serwera)
- Shares user's location: **No**
- Allows purchases of digital goods: **No**
- Oczekiwany wynik: **PEGI 3 / Everyone / USK 0**

## Target audience and content
- Target age groups: **18 and over** (oraz ewentualnie 13–17)
  Wybór grup poniżej 13 lat uruchamia zasady Families Policy z dodatkowymi wymogami –
  aplikacja jest dla wszystkich, ale nie jest skierowana do dzieci, więc najprościej zaznaczyć 13+.
- Could the app appeal to children: **No**

## Data safety
- Does your app collect or share any of the required user data types? **No**
  (Dane, które zostają tylko na urządzeniu, nie są „zbierane” w rozumieniu Google.)
- Is all of the user data collected by your app encrypted in transit? – nie dotyczy (brak zbierania)
- Do you provide a way for users to request that their data is deleted? – nie dotyczy
  (opcjonalnie: dane usuwa się, odinstalowując aplikację; pojedyncze wpisy – w Historii)
- Wynik w sklepie: **„No data collected” / „No data shared with third parties”**
- Zegarek: dane idą tylko między telefonem a zegarkiem użytkownika (Wearable Data Layer) – to nie jest
  „zbieranie” w rozumieniu Google (dane nie trafiają do dewelopera ani osób trzecich).
- Okno oceny (In-App Review): Google nie przekazuje deweloperowi danych użytkownika – nie deklaruje się go.

## Government apps / Financial features / Health / News
**No** – nie dotyczy.

## Permissions used (gdyby Google pytał)
Telefon (sprawdzone w zbudowanej wersji release):
- `POST_NOTIFICATIONS` – przypomnienia o modlitwie i modlitwa na ekranie blokady (włączane przez użytkownika)
- `RECEIVE_BOOT_COMPLETED` – ponowne ustawienie przypomnień po restarcie telefonu
- `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK` – czytanie modlitw na głos przy zablokowanym ekranie
- `WAKE_LOCK`, `ACCESS_NETWORK_STATE` – dodawane automatycznie przez biblioteki Google (widżet, Play services);
  nie dają dostępu do internetu
Zegarek: tylko `VIBRATE` (wibracja przy kolejnych modlitwach).
Brak uprawnień do lokalizacji, kontaktów, aparatu, mikrofonu, plików i internetu.

## Foreground service permissions (nowy formularz – App content → Foreground service permissions)
- Typ: **Media playback**
- Opis do wklejenia (EN):
  „The app reads prayers aloud with the device's text-to-speech voice, one prayer after another, so the user
  can pray without looking at the screen. A foreground service of type mediaPlayback keeps the reading going
  when the screen is locked or the app is in the background, and shows an ongoing notification with a Stop
  button. It runs only while the user has started reading aloud and stops when the prayer is left or stopped.”
- Wpływ na użytkownika, gdyby usługę przerwać: czytanie urwałoby się w połowie modlitwy po zablokowaniu ekranu.
- Wideo (wymagane, link YouTube „niepubliczny” albo Dysk): gotowe nagranie z emulatora (bez prywatnych danych)
  `PlayStore/foreground_service_video.mp4` (~50 s, nie jest w gicie): czytanie Anioła Pańskiego, wyjście z aplikacji,
  powiadomienie „Zatrzymaj czytanie”, powrót – modlitwa przeszła dalej w tle, zatrzymanie z powiadomienia.

## Wear OS
- Play Console → **Test and release → Advanced settings → Form factors → Add form factor → Wear OS**
- Bundle zegarka (moduł `wear`) wysyłasz w osobnej ścieżce „Wear OS only” (testy i produkcja).
- Zrzuty zegarka: `screenshots_wear/` (454 × 454, okrągłe – Google wymaga co najmniej jednego).
- Aplikacja zegarka nie działa samodzielnie (`standalone = false`) – pobiera modlitwy z telefonu.

## Closed testing – pole „How testers can give feedback”
`prayAppRosary@outlook.com`
