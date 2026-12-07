# Szkolny.eu dla systemu iOS

Natywny port aplikacji [szkolny-eu/szkolny-android](https://github.com/szkolny-eu/szkolny-android) napisany od podstaw w **Swift 5.9+** i **SwiftUI** dla systemu **iOS 17+**.

## Zakres projektu

- **SzkolnyCore** — wieloplatformowy rdzeń (iOS 17+ / macOS 14+ dla testów jednostkowych):
  - Baza danych **GRDB.swift (SQLite)** odzwierciedlająca schemat encji `AppDb`
  - Przechowywanie haseł i tokenów OAuth w **Keychain** + izolowany `CookieStore`
  - Klient HTTP oparty o `URLSession` z ręczną obsługą przekierowań (OAuth / `DZIENNIKSID`)
  - Pełna obsługa dziennika **Librus Synergia**:
    - Logowanie przez **Portal Librus** (e-mail + hasło, w tym obsługa reCAPTCHA w `WKWebView`), **Synergię** (login + hasło), **JST** (kod + PIN)
    - Wszystkie endpointy **Librus API 2.0** (oceny wszystkich typów, plan lekcji i zastępstwa, terminarz, frekwencja, uwagi, ogłoszenia, szczęśliwy numerek, nauczyciele, przedmioty, klasy, sale)
    - Scraper HTML **Synergia** (`SwiftSoup`) dla zadań domowych, numeru w dzienniku, załączników oraz wiadomości zapasowych
    - API XML **Wiadomości Librus** (odebrane, wysłane, kosz, lista odbiorców, wysyłanie, załączniki) z automatycznym fallbackiem do Synergii
  - Menedżery logiki biznesowej (`GradesManager`, `TimetableManager`, `AttendanceManager`, `EventManager`, `BadgeManager`, `SettingsStore`)
- **SzkolnyApp** — kompletny interfejs użytkownika **SwiftUI** dla iPhone oraz iPad (`TabView` / `NavigationSplitView`):
  - Ekran startowy z konfigurowalnymi kartami, odliczaniem do końca lekcji/przerwy i synchronizacją dzwonka
  - Plan lekcji (zastępstwa, odwołania, przesunięcia, ręczne wpisy)
  - Oceny + kalkulator średniej ("co jeśli")
  - Terminarz (widok kalendarza i listy, dodawanie własnych wydarzeń)
  - Zadania domowe (filtry i odznaczanie jako wykonane)
  - Frekwencja (wykresy Swift Charts, progi 50% per przedmiot)
  - Wiadomości (skrzynka, wysłane, tworzenie wiadomości, załączniki)
  - Uwagi i osiągnięcia, Ogłoszenia, Notatki własne, Nauczyciele, Powiadomienia, Globalna wyszukiwarka, Menedżer profili i Ustawienia.

## Instalacja przez AltStore (bez komputera Mac)

Projekt nie wymaga lokalnego Xcode ani płatnego konta Apple Developer — gotowy plik `.ipa` buduje GitHub Actions:

1. Wypchnij repozytorium na GitHub (gałąź `main` lub `develop`), wejdź w zakładkę **Actions** i poczekaj na zakończenie workflow **iOS Build & Test (AltStore IPA)**.
2. Pobierz artefakt **Szkolny-iOS-AltStore** i rozpakuj z niego plik `Szkolny-iOS-AltStore.ipa`.
3. Prześlij plik `.ipa` na iPhone'a (np. przez AirDrop, iCloud Drive lub Pliki), otwórz aplikację **AltStore** na telefonie, przejdź do zakładki **My Apps**, kliknij **`+`** w lewym górnym rogu i wybierz `Szkolny-iOS-AltStore.ipa`. AltStore podpisze aplikację Twoim Apple ID (na darmowym koncie Apple ID wymagane jest odświeżenie podpisu w AltStore co 7 dni przez AltServer).

## Budowanie projektu (macOS / Xcode)

1. Uruchom testy jednostkowe rdzenia:
   ```bash
   swift test
   ```
2. Wygeneruj projekt Xcode za pomocą [XcodeGen](https://github.com/yonaskolb/XcodeGen):
   ```bash
   brew install xcodegen
   xcodegen generate
   open Szkolny.xcodeproj
   ```
3. Automatyczne budowanie i testy uruchamia workflow GitHub Actions w [.github/workflows/ios-build.yml](.github/workflows/ios-build.yml).

## Licencja

Projekt oparty na kodzie źródłowym `szkolny-eu/szkolny-android` na licencji **GNU General Public License v3.0 (GPL-3.0)**.
