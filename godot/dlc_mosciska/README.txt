DLC: Mościska
==============

Folder `dlc_mosciska` zawiera osobną scenę wejściową DLC. Scena uruchamia istniejące `res://main.tscn` jako wspólny świat, więc mapa i postacie oryginalnej gry pozostają w głównym projekcie.

Budowanie paczki PCK z katalogu projektu Godot:

    Godot_v4.8-stable_win64.exe --headless --path "D:\SilenthillMosciska\godot" --script "res://dlc_mosciska/build_pack.gd"

Wynik powstaje jako `dlc/dlc_mosciska.pck`. W gotowej instalacji umieść paczkę w folderze `dlc` obok pliku wykonywalnego gry. Menu pokaże aktywną pozycję DLC, gdy znajdzie paczkę. Można też umieścić ją w katalogu danych użytkownika gry.

Paczka ma osobną przestrzeń `res://dlc_mosciska/`. Loader używa `replace_files = false`, aby DLC nie zastępowało plików oryginalnej gry. Nowe sceny, skrypty i zasoby rozbudowy dodawaj do `FILES` w `build_pack.gd`.