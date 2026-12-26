# Progress

Skupienie, plan dnia, sen, nawyki i domowy trening w jednej aplikacji na iPhone'a. SwiftUI, iOS 26.1 lub nowszy.

- `App/`: aplikacja. Dane są w `Dane*.swift`, ekrany w plikach `*View.swift`, postać 3D (Metal) w `Postac*.swift`.
- `Testy/`: testy danych, w tym zgodności z zapisem z poprzedniej wersji.
- `narzedzia/postac.js`: eksport postaci, animacji i miniatur z dawnej wersji w `www/` do `App/`.
- `project.yml`: opis projektu dla XcodeGen. Plik `.xcodeproj` powstaje z niego i nie trafia do repozytorium.

Zmiana na `natywna` uruchamia testy i zrzuty z symulatora (gałęzie `projekt-ekrany-wynik`) i razem z `main` buduje niepodpisany plik `Tropik.ipa` (gałąź `gotowe-ipa`).

Kroki i sen z opaski przychodzą ze Zdrowia przez aplikację Skróty, bo podpis darmowym kontem Apple usuwa uprawnienie HealthKit. Dane zostają w telefonie, aplikacja niczego nie wysyła.

Postać 3D: Human Base Meshes, Blender Studio (CC0).
