# Mościska street study

Open `out/mosciska.blend` in Blender 5.3. Keep the adjacent `textures` directory in the project root. Use F12 for the active view or switch to Rendered shading to see the procedural materials. The original `out/house.blend` and Godot export remain separate.

The scene uses local metres. The main brick house is at the origin and positive X follows the street toward the solar panels. The camera positions are visual estimates from the linked panorama and five May 2025 screenshots. The field, hidden walls, outbuildings and road bends are inferred. Street View imagery is not embedded in the model.

| Camera | Reference | Preview |
| --- | --- | --- |
| CamMosciska | Linked panorama | [West along the road](out/mosciska.png) |
| CamFromSolar | 1 | [Solar roof and concrete pole](out/fromsolar.png) |
| CamWillowGate | 2 | [Gate and post boxes](out/willowgate.png) |
| CamFieldDrive | 3 | [Hydrant and field drive](out/fielddrive.png) |
| CamBrickAndWillow | 4 | [Brick house and willow](out/brickandwillow.png) |
| CamFromTerrace | 5 | [Approach from the terrace](out/fromterrace.png) |
| CamCottages | Additional inspection | [Cottage elevation](out/cottages.png) |

## Rebuild

Save any manual work in a separate file before rebuilding. The following PowerShell commands regenerate the detailed blend and the seven previews from the project root. The generator loads `mosciska.py` after building the original street. Omitting `--no-render` also refreshes the older camera renders.

~~~powershell
$blender = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
& $blender -b --factory-startup --python-exit-code 1 -P build_house.py -- out --no-render
& $blender -b out/mosciska.blend --python-exit-code 1 -P preview.py -- Mosciska FromSolar WillowGate FieldDrive BrickAndWillow FromTerrace Cottages
~~~

## Zachodnia część ulicy

Kamery CamZachod1–CamZachod6 odpowiadają kolejno sześciu ujęciom Street View z maja 2025 r. Wymiary, odległości między budynkami, przebieg drogi za zabudowaniami oraz częściowo zasłonięte obiekty są przybliżone.

Plik `build_house.py` wczytuje `mosciska.py`, a ten uruchamia `zachod.py` przed nadaniem drodze zakrętu. Siatka baneru korzysta z kolorów w `textures/banner_vertices.npy`. Do odtworzenia sceny nie trzeba ponownie pobierać zrzutów. Skrypt `sample_banner.py` służy wyłącznie do ponownego próbkowania czwartego ujęcia.

~~~powershell
& $blender -b out/mosciska.blend --python-exit-code 1 -P preview.py -- Zachod1 Zachod2 Zachod3 Zachod4 Zachod5 Zachod6
~~~

Poprzednią wersję zachowano w `out/mosciska_przed_zachodem.blend`. Godot zawiera zaktualizowaną ulicę. Parametr gry `-- --west` ustawia gracza w punkcie CamZachod1. Tab przełącza kolejne widoki, a Shift+Tab wraca do poprzedniego.


## Wschodnia część ulicy

Moduł `wschod.py` uzupełnia scenę o dom nr 14 i sąsiedni segment z dwoma oknami dachowymi, wejście po stronie szczytowej zielonego domu, budynek gospodarczy, wjazdy i hydrant. Układ podwórza, wymiary, odległości i niewidoczne fragmenty zabudowy są szacunkowe. Kopia sprzed zmian znajduje się w `out/mosciska_przed_wschodem.blend`.

Siedem kamer CamWschod1–CamWschod7 odpowiada kolejności zdjęć. Dwa ostatnie zdjęcia mają wspólny widok. W Godocie E przenosi pod nr 14, Tab przełącza ujęcia, Shift+Tab wraca. Parametr `-- --east` uruchamia grę w tym miejscu.

~~~powershell
& $blender -b out/mosciska.blend --python-exit-code 1 -P preview.py -- Wschod1 Wschod2 Wschod3 Wschod4 Wschod5 Wschod6 Wschod7
~~~

## Numery 13 i 12

Moduł `nr12.py` uzupełnia odcinek za nr 14 na podstawie czterech ujęć z maja 2025 r. Wymiary, układ podwórza, dalsza zabudowa i położenie zakrętu są przybliżone. Kopia poprzedniej wersji znajduje się w `out/mosciska_przed_nr12.blend`.

W Godocie G ustawia pierwszy widok przy słupie, Tab przełącza kolejne ujęcia. Parametr `-- --nr12` uruchamia grę na tym odcinku. E nadal przenosi pod nr 14.

~~~powershell
& $blender -b out/mosciska.blend --python-exit-code 1 -P preview.py -- Nr12_1 Nr12_2 Nr12_3 Nr12_4
~~~
