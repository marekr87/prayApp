# pray – aplikacja iOS do modlitwy (SwiftUI + Liquid Glass)

## Uruchomienie
1. Otwórz `pray.xcodeproj` w Xcode 26 lub nowszym.
2. Target pray → Signing & Capabilities → wybierz swój Team
   (i zmień Bundle Identifier z `com.example.pray` na własny).
3. Wybierz symulator lub iPhone z iOS 26 i uruchom (⌘R).

## Struktura
- `Resources/prayers.json` – teksty modlitw i tajemnic w 12 językach (z Twojego pliku data.json)
- `L10n.swift` – wybór języka, tłumaczenia, dodatkowe teksty interfejsu i koronki
- `Models.swift` – części różańca, kroki modlitwy, budowanie różańca i koronki
- `HomeView` – ekran tytułowy, `RosaryMysteriesView` – wybór tajemnic,
  `PrayerSessionView` – ekran modlitwy, `PompeianView` – nowenna pompejańska
- `HistoryView` – kalendarz odmówionych modlitw (dziennik zapisuje się po „Zakończ”)
- `Reminders.swift` – powiadomienia: codzienne o wybranej godzinie oraz wieczorne,
  gdy modlitwa rozpoczęta dziś nie jest skończona (domyślnie 21:00, a jeśli ta godzina minęła – 23:30)
- Języki: osobno dla aplikacji, różańca, nowenny pompejańskiej i koronki (Ustawienia).
  Domyślnie angielski; wybór jest zapamiętywany, reset tylko przyciskiem „Ustawienia domyślne”.
- Karty modlitw można przesuwać palcem w lewo i prawo.
- Osiągnięcia (`Achievements.swift`, `AchievementsView.swift`) – liczone z historii; zdobyte można udostępnić jako obrazek,
  a z ekranu Historii – podsumowanie tekstowe.
- Wymaga iOS 26 (iPhone 11 i nowsze, iPhone SE 2. gen. i nowsze). Interfejs dopasowuje się do szerokości ekranu
  i rozmiaru tekstu (Dynamic Type); treść modlitw jest przewijana, więc mieści się przy każdej czcionce.
- Instrukcja (`GuideView.swift`) – znak zapytania na ekranie głównym lub Ustawienia → O aplikacji; zawsze w języku aplikacji.
