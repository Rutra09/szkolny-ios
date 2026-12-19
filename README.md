# Szkolny.eu dla systemu iOS

Natywny port aplikacji [szkolny-eu/szkolny-android](https://github.com/szkolny-eu/szkolny-android) napisany od podstaw w **Swift 5.9+** i **SwiftUI** dla systemu **iOS 17+**, odwzorowujący oryginalny interfejs **Material 3** z Szkolny.eu.

## Instalacja przez SideStore (zalecane — automatyczne aktualizacje)

Repozytorium udostępnia gotowe źródło **SideStore / AltStore 2.0** (`apps.json`), aktualizowane automatycznie przez GitHub Actions przy każdym nowym buildzie.

### 1. Dodaj źródło w SideStore (1 kliknięcie na iPhonie)

- **Link bezpośredni (SideStore):**
  `sidestore://source?url=https://raw.githubusercontent.com/Rutra09/szkolny-ios/main/apps.json`
- **Link bezpośredni (AltStore):**
  `altstore://source?url=https://raw.githubusercontent.com/Rutra09/szkolny-ios/main/apps.json`

### 2. Lub dodaj ręcznie w aplikacji SideStore

1. Otwórz **SideStore** na iPhonie (z aktywnym VPN / WireGuard).
2. Wejdź w zakładkę **Sources** → **`+`** (prawy górny róg).
3. Wklej adres źródła:
   ```text
   https://raw.githubusercontent.com/Rutra09/szkolny-ios/main/apps.json
   ```
4. Otwórz źródło **Szkolny.eu iOS** i kliknij **GET / FREE** obok aplikacji **Szkolny.eu**.
5. Nowe wersje pojawią się automatycznie w zakładce **My Apps** w SideStore.

### 3. Instalacja ręczna z pliku `.ipa` (SideStore / AltStore)

1. Pobierz najnowszy plik `Szkolny-iOS-SideStore.ipa` (lub `Szkolny-iOS-AltStore.ipa`) z zakładki **[Releases](https://github.com/Rutra09/szkolny-ios/releases/latest)**.
2. Otwórz **SideStore** lub **AltStore** → **My Apps** → **`+`** → wybierz pobrany plik `.ipa`.
3. Aplikacja działa na darmowym Apple ID (nie wymaga płatnych uprawnień / entitlements).

## Zakres projektu

- **SzkolnyCore** — wieloplatformowy rdzeń (iOS 17+ / macOS 14+ dla testów jednostkowych):
  - Baza danych **GRDB.swift (SQLite)** odzwierciedlająca schemat encji `AppDb`
  - Przechowywanie haseł i tokenów OAuth w **Keychain** + izolowany `CookieStore`
  - Klient HTTP oparty o `URLSession` z ręczną obsługą przekierowań (OAuth / `DZIENNIKSID`)
  - Pełna obsługa dziennika **Librus Synergia** (Portal Librus z obsługą reCAPTCHA, Synergia, JST, API 2.0, scraper zadań i wiadomości XML)
  - Menedżery logiki biznesowej (`GradesManager`, `TimetableManager`, `AttendanceManager`, `EventManager`, `BadgeManager`, `SettingsStore`, `FriendTimetableHelper`, `NoteAttachmentStorage`)
- **SzkolnyApp** — interfejs **SwiftUI** wierny oryginalnemu **Szkolny.eu (Material 3)**:
  - Wysuwany **Navigation Drawer** z nagłówkiem konta i szybkim przełączaniem profili + dolny pasek nawigacji
  - Ekran główny z wypełnionymi kartami Material 3 (Szczęśliwy numerek, Plan lekcji z odliczaniem i synchronizacją dzwonka, Ostatnie oceny, Najbliższe wydarzenia, Notatki, Frekwencja)
  - Plan lekcji w formie proporcjonalnej siatki godzinowej z linią aktualnej godziny, zastępstwami, odwołaniami i ręcznymi wpisami
  - Rozwijane przedmioty ocen z kompaktowymi kafelkami `GradeView`, statystykami semestrów i kalkulatorem średniej
  - Terminarz (kalendarz i lista z obramowanymi kartami), Frekwencja (`AttendanceBar` + wykresy Swift Charts), Wiadomości, Zadania domowe, Uwagi, Ogłoszenia, Notatki z załącznikami, Znajomi, Nauczyciele, Powiadomienia, Wyszukiwarka i Ustawienia motywów Szkolny.eu.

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
3. Automatyczne budowanie, pakowanie `.ipa` oraz aktualizacja źródła `apps.json` działają w [.github/workflows/ios-build.yml](.github/workflows/ios-build.yml).

## Licencja

Projekt oparty na kodzie źródłowym `szkolny-eu/szkolny-android` na licencji **GNU General Public License v3.0 (GPL-3.0)**.
