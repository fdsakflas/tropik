# Progress

Domowy trening, nawyki, kroki, przypomnienia i alarm w jednej aplikacji na iPhone'a.

- `www/`: cała aplikacja jako strona. Ta sama strona działa w przeglądarce i w iPhonie.
- `App/`: część iPhone'a: zapis danych, kroki, powiadomienia, alarm, dolny pasek Liquid Glass, pauza ze Skrótów, kroki i sen z opaski (skrót czyta je ze Zdrowia, bo przy darmowym podpisie AltStore gubi uprawnienie HealthKit).
- `project.yml`: opis projektu dla XcodeGen. Plik `.xcodeproj` powstaje z niego i nie trafia do repozytorium.

Każda zmiana na `main` buduje w zakładce Actions plik `Tropik.ipa` bez podpisu. Podpisuje go AltStore przy instalacji.

Dane zostają w telefonie. Aplikacja niczego nie wysyła.

Postać 3D: Human Base Meshes, Blender Studio (CC0). Silnik 3D: three.js (MIT). Czcionka: Archivo (OFL).
