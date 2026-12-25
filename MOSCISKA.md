# Mościska street study

## Przejazd od boiska za sklep

Parametr `-- --route` uruchamia grę na początku trasy. Kamery `CamTrasa01`–`CamTrasa25` znajdują się za dotychczasowymi ujęciami. Aby oglądać teren w dzień bez cyklu fabularnego, uruchom projekt z parametrami `-- --route --no-story` i wybierz nową grę. Lokalny [przegląd ujęć](out/trasa.html) korzysta z obrazów `out/trasa01.png`–`out/trasa25.png`.

| Fragment nagrania | Kamery | Punkty orientacyjne |
| --- | --- | --- |
| 0:00–0:25 | 01–04 | Boisko, wejście między barierkami, budynek z czerwonym dachem, ogłowione wierzby i wiata |
| 0:25–1:00 | 05–08 | Spichlerz, szklarnie, kamienny dom i niebieski tunel po drugiej stronie ulicy |
| 1:00–1:30 | 09–13 | Domy 13 i 14, zabudowania przy hydrancie, zielony bliźniak, balkon, ceglany dom |
| 1:30–2:00 | 14–18 | Biało-szary bliźniak, szeregowce, brzoza i przystanek |
| 2:00–2:45 | 19–25 | Warsztaty, blok, rozwidlenie, sklep, przyczepa i ciągnik przy domu 21 |

`trasa.py` i `boisko.py` powstają w układzie ulicy przed wygięciem terenu. Wschodni łuk zaczyna się przy X = 209,5 m. Odcinek za sklepem i kamery powstają w `luk.py` po wygięciu. Granicę mgły i ruchu gracza opisuje wielokąt `EDGE` w `godot/atmosphere/perimeter.gd`. Przy zmianie zasięgu mapy sprawdź też `NAV_BOX` w `godot/characters/spider/spiders.gd`.

Wymiary, głębokość działek, zasłonięte elewacje oraz położenie wyposażenia boiska są szacunkowe. Nieczytelne tablice przy boisku i przyczepie mają uproszczony układ graficzny. Wersja sprzed tego przejazdu znajduje się w `out/mosciska_przed_filmem.blend`. Przebudowa z kodu odtwarza kamery trasy, ale pomija dodatkową ręczną kamerę `Camera` zachowaną w lokalnym pliku.

Open `out/mosciska.blend` in Blender 5.3. Keep the `textures` directory and `godot/textures/surface_masks.png` in the project root layout. The shared mask contains linear grain, weathering and fibre channels. Regenerate it with Blender’s bundled Python by running `bake_surface_masks.py`. The scene builder applies `surface_detail.py` after assembling the street. Godot uses the mask in its street shaders and varies dampness with the day, fog and night modes. Use F12 for the active view or switch to Rendered shading to see the procedural materials. The original `out/house.blend` and Godot export remain separate.

The scene uses local metres. The main brick house is at the origin and positive X follows the street toward the solar panels. The camera positions are visual estimates from the linked panorama and five May 2025 screenshots. The field, hidden walls, outbuildings and road bends are inferred. Street View imagery is not embedded in the model.

In Godot, the playable area ends in drifting mist beyond house 21, the playground and the side lanes. Walking and flight use the same boundary. Flight is limited to 18 m above the local origin. To extend the village, edit the X/Z points in `godot/atmosphere/perimeter.gd` and keep the array size in `perimeter.gdshader` in sync. The mist follows the weather and stays active in daylight. Blender contains the underlying terrain without the game effect.

| Camera | Reference | Preview |
| --- | --- | --- |
| CamMosciska | Linked panorama | [West along the road](out/mosciska.png) |
| CamFromSolar | 1 | [Solar roof and concrete pole](out/fromsolar.png) |
| CamWillowGate | 2 | [Gate and post boxes](out/willowgate.png) |
| CamFieldDrive | 3 | [Hydrant and field drive](out/fielddrive.png) |
| CamBrickAndWillow | 4 | [Brick house and willow](out/brickandwillow.png) |
| CamFromTerrace | 5 | [Approach from the terrace](out/fromterrace.png) |
| CamCottages | Additional inspection | [Cottage elevation](out/cottages.png) |

## Od kamiennego domu do boiska: układ z nagrania Street View

Odcinek X = 114–290 m odczytano 2026-12-23 z nagrania ekranu Street View (zdjęcia z maja 2025). Adresy siedmiu panoram podają współrzędne, kierunek, pochylenie i kąt widzenia. Położenie przedmiotów wyznaczają przecięcia promieni z dwóch panoram albo punkt styku z ziemią. Przy jezdni dokładność wynosi około 0,5 m, a w głębi pól jest wyraźnie mniejsza.

| Fragment | Moduł | Położenie |
| --- | --- | --- |
| Garaż z pustaków, wjazd, tunele | `kamienny.py` | X 127–164 |
| Spichlerz, słupy przy tunelach, wiata, hala | `wiata.py` | X 131–190 |
| Budynek z czerwonym dachem, brama, barierki, boisko, hydrofornia, sady, zboże | `boisko.py` | X 182–290 |
| Krzywizna drogi | `mosciska.py`, `bend()` | od X 203 |

- Poprzedni model miał między kamiennym domem a spichlerzem o 15,6 m ulicy za mało. Wszystko na wschód od kamiennego domu przesunięto, a wieś na zachód od niego została na miejscu.
- Budynek przy boisku powstaje prosto, równolegle do osi, i dopiero gotowy dostaje macierz `site` w `boisko.py`. Galeria (`godot/gallery/gallery.gd`) odczytuje to położenie z modelu. Jej stałe są zapisane w układzie budynku, a drzwi stoją w `DOOR`.
- Latarnie w `godot/atmosphere/street_lamps.gd` mają współrzędne po wygięciu. Po zmianie `POLES` albo `bend()` trzeba je przeliczyć.
- Napisów z banerów i tablic nie przepisano. Wizerunki osób z banerów pominięto.
- Wersja sprzed tej przebudowy znajduje się w `out/mosciska_przed_streetview.blend`.
- Współrzędne w tabeli i w modułach `kamienny.py`, `wiata.py` i `boisko.py` pochodzą sprzed późniejszego przesunięcia o 6,5 m na wschód (niżej). W gotowej scenie do każdego X trzeba dodać 6,5 m.

## Od domu nr 12 do szeregowca nr 17: układ z drugiego nagrania

Odcinek odczytano 2026-12-23 z drugiego nagrania Street View. Kierunki kamer z adresów rozjeżdżały się z obrazem, dlatego policzono je razem ze wspólnymi punktami widocznymi na kilku kadrach. Środek modelu był o około 6,5 m za krótki.

| Fragment | Moduł |
| --- | --- |
| Domy 13 i 14, ogródki, podjazdy | `wschod.py`, `nr12.py` (współrzędne końcowe) |
| Biały dom z panelami, jego ogródek, podjazd do brązowej bramy | `bialy_dom.py` |
| Chodnik, łaty na jezdni, płot ceglanego domu, tuja i bez | `build_house.py` |
| Droga polna, skrzynki, zjazd do bliźniaka | `mosciska.py`, `zjazd.py` |
| Rozsunięcie wsi i ustawienie gotowych obiektów | `srodek.py` |

- `srodek.py` działa po `boisko.py` i przed `bend()`. Wszystko, czego środek leży na wschód od X = 74,5 m, przesuwa o 6,5 m. Zielony dom z ogrodem i długą szopę obraca, słupy przestawia i przeciąga między nimi przewody.
- Ta przebudowa nie ruszyła zabudowy po prawej stronie ulicy od domu nr 15 na zachód. Szeregowce i sklep przesunęła dopiero następna (niżej).
- W rzeczywistości droga skręca o około 12° między nr 12 a szeregowcem. W modelu jest prosta, a domy zachowują położenie względem krawędzi jezdni.
- Przy zmianie `GAP` w `srodek.py` trzeba poprawić: `bend()`, `perimeter.gd`, `street_lamps.gd`, `spiders.gd`, `visits.gd`, `luk.py` (kamery) oraz `check_look.gd`, `check_perf.gd` i `check_opening.gd`.
- Wersja sprzed tej przebudowy znajduje się w `out/mosciska_przed_streetview2.blend`.
- Biały dom poprawiono 2026-12-23 według zdjęcia ze Street View z maja 2025 r. Kamerę zdjęcia dopasowano obliczeniowo (średni błąd około 3 pikseli), a wymiary odczytano z tego dopasowania. Dom ma 14,45 m długości (wcześniej 12,05 m), a wjazd 3,45 m (wcześniej 6,3 m). Kopia sprzed zmiany: `out/mosciska_przed_bialym_domem.blend`.
- `build_house.py` uruchamia `bialy_dom.py` w swojej przestrzeni nazw. Stałe `NX0`…`NRZ` i `GATE_Y` używane są potem w `brama.py`, `srodek.py` i przy siewie trawy.
- `brama.py` rysuje bramę na y = 0, a na końcu przesuwa ją na `GATE_Y`, prawie do linii frontu białego domu.
- Ceglany dom nr 16 stoi w jednej linii z białym nr 15 (front na y = −3,4 m). `build_house.py` rysuje go z frontem na y = 0, a na końcu przesuwa o `HOUSE_DY` razem z oknami, schodami i bluszczem. Płot ogródka wyznacza `FRONT_FENCE_Y` (−5,7 m).
- Przy zmianie `HOUSE_DY` trzeba przestawić w Godocie: węzły Ewonka i FrontDoor w `main.tscn`, punkty przy drzwiach w `ewonka.gd` i `marysia.gd` (także próg `z < 1.8`), `WIN_Z`, `MID_Z`, światła i kuchnię w `marian.gd`, `WINDOW_WAY` w `npc.gd` oraz kamery w `check_marian.gd` i `check_look.gd`.
- Brama ma w grze jedno pudełko kolizji, a odpryski farby nie mają żadnej (`create_street()` w `materials.gd`). Na siatce z 8736 trójkątów gracz oparty o bramę miał klatki do 169 ms.
- Świadome odstępstwo od zdjęcia: ściany szczytowe obu domów są prostopadłe do ulicy (na zdjęciu biegną skośnie, o około 14–20°).

## Od szeregowca nr 17 do sklepu: układ z trzeciego nagrania

Odcinek odczytano 2026-12-23 z trzeciego nagrania Street View, z 12 miejsc postoju kamery. Zachodnia część modelu była zbyt ciasna: sklep stał o około 23 m za blisko, a szeregowiec nr 17 miał 48 m zamiast około 37 m.

| Fragment | Moduł |
| --- | --- |
| Szeregowiec nr 17 z ogrodem, słupy przy drodze | `build_house.py` |
| Zielony szeregowiec: długość, okna, kominy | `zachod.py` |
| Fale eternitu na obu dachach, przewody od anten | `trasa.py` |
| Położenie wszystkich gotowych obiektów na zachód od X = −17 m, nowe podjazdy, plac, parterowy dom, płoty, łaty, krawężnik, trawa, silosy | `zachod_uklad.py` |

- `zachod_uklad.py` działa na samym końcu, po `luk.py`. Starsze moduły budują po staremu, a ten plik przenosi i obraca gotowe obiekty według początku nazwy. Reguła bez pasujących obiektów przerywa budowę.
- Szeregowce stoją skośnie do drogi: nr 17 o 7,4°, zielony o 4,2°.
- Między bliźniakiem a żywopłotem jest 3,2 m wolnego podjazdu. Pod tę szerokość ustawiono trasę Młodego (`ROUTE` w `mlody.gd`) i wybieg psa (`YARD_MIN`, `YARD_MAX` w `brutus.gd`). `check_mlody_yard.gd` mierzy w ruchu ich odstęp od żywopłotu i ściany.
- Zachodni łuk zaczyna się teraz przy X = −138,4 m (`CURVE` w `mosciska.py`). `sklep.py` i `luk.py` nadal liczą od −115 m i dopiero potem są przesuwane. Promień 42 m i skręt 62° zostały, choć nagranie sugeruje około 55 m.
- Sklep z otoczeniem przesunięto o (−23,4; −3) m. W Godocie to `MOVED` w `godot/shop/shop_interior.gd`. Wnętrze i jego stałe pozostają w starym układzie, a węzeł `Shop` stoi w punkcie przesunięcia. `halinka.gd`, `marysia.gd` i testy mają już współrzędne świata.
- Przystanek przesunięto o (−5,5; −1,4) m, razem z pomnikiem Grzegorza i sceną przyjazdu. Jezdnia przy nim rozszerza się na południe (`south_widening`).
- Przy zmianie układu trzeba poprawić: `street_lamps.gd`, `perimeter.gd`, `spiders.gd`, `krzychu.gd`, `marysia.gd`, `halinka.gd`, `arrival.gd`, `outbreak.gd`, `visits.gd`, `main.tscn`, `SHOP_X` i `SHOP_Y` w `realism.py` oraz testy `check_*.gd`.
- Płoty postawione skośnie nie mieszczą się w prostym obrysie, więc gęste przęsła dostają kolizję w kształcie obróconego pudełka (`panel_box` w `godot/materials.gd`). Bez tego kuta brama bliźniaka zatrzymywała grę na 163 ms, teraz najdłuższa klatka przy niej ma 12 ms (`check_mlody_perf.gd`).
- Podwórko Krzycha jest o około 6 m dłuższe w przejściu, dlatego stoi on w jednym miejscu 25–55 s zamiast 20–45 s. Stasiu idzie przez całe podwórko około 40 s i wcześniej zwykle nie zdążał.
- Spacer po całej wsi w 2560×1440 (`check_perf.gd --test=walk`, 2026-12-23, drugie okrążenie, 95. percentyl klatki): dzień 15,3 ms, mgła 11,6 ms, noc 12,9 ms.
- Wersja sprzed tej przebudowy znajduje się w `out/mosciska_przed_streetview3.blend`.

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

Siedem kamer CamWschod1–CamWschod7 odpowiada kolejności zdjęć. Dwa ostatnie zdjęcia mają wspólny widok. Parametr `-- --east` uruchamia grę w tym miejscu.

~~~powershell
& $blender -b out/mosciska.blend --python-exit-code 1 -P preview.py -- Wschod1 Wschod2 Wschod3 Wschod4 Wschod5 Wschod6 Wschod7
~~~

## Numery 13 i 12

Moduł `nr12.py` uzupełnia odcinek za nr 14 na podstawie czterech ujęć z maja 2025 r. Wymiary, układ podwórza, dalsza zabudowa i położenie zakrętu są przybliżone. Kopia poprzedniej wersji znajduje się w `out/mosciska_przed_nr12.blend`.

Parametr `-- --nr12` uruchamia grę przy słupie, na tym odcinku.

~~~powershell
& $blender -b out/mosciska.blend --python-exit-code 1 -P preview.py -- Nr12_1 Nr12_2 Nr12_3 Nr12_4
~~~

## Kamienny dom i tunele foliowe

`kamienny.py` odtwarza fragment ulicy za numerem 12, ogród, wjazdy i uprawy. Wygenerowane pola kamienia i pasy cegły przybliżają układ ze zdjęć. Wymiary zabudowy, głębokość działek, liczba i długość tuneli oraz położenie zakrętu są szacunkowe. Poprzedni model zachowano w `out/mosciska_przed_kamiennym.blend`.

H lub parametr `-- --stone` ustawia pierwszy widok. Kamery CamKamienny1–6 odpowiadają pierwszej serii, a CamKamienny7–12 drugiej, zaczynającej się od wjazdu przy numerze 14. Tab przechodzi do następnego kadru, Shift+Tab wraca.

~~~powershell
& $blender -b out/mosciska.blend --python-exit-code 1 -P preview.py -- Kamienny1 Kamienny2 Kamienny3 Kamienny4 Kamienny5 Kamienny6 Kamienny7 Kamienny8 Kamienny9 Kamienny10 Kamienny11 Kamienny12
~~~

## Zakręt za tunelami

`wiata.py` dodaje ceglany budynek gospodarczy z okiennicą, słupy, wiatę, skrzyniopalety i plac zabaw. Wymiary, przebieg łuku i rozmieszczenie obiektów zasłoniętych na zdjęciach są szacunkowe. Kopia poprzedniej sceny znajduje się w `out/mosciska_przed_wiata.blend`.

Klawisz J lub parametr `-- --barn` przenosi do początku serii CamWiata1–9. L lub parametr -- --playground pokazuje szczyt wiaty od ulicy. CamWiata10–14 odpowiadają pięciu zdjęciom placu i hali. Wersję sprzed korekty z silosem zachowano w out/mosciska_przed_placem.blend. Tab i Shift+Tab przełączają kadry w obu kierunkach.

~~~powershell
& $blender -b out/mosciska.blend --python-exit-code 1 -P preview.py -- Wiata1 Wiata2 Wiata3 Wiata4 Wiata5 Wiata6 Wiata7 Wiata8 Wiata9 Wiata10 Wiata11 Wiata12 Wiata13 Wiata14
~~~

## Brama i podwórze

`brama.py` odtwarza wjazd między ceglanym domem a białym szczytem. B lub parametr `-- --gate` ustawia pierwszy kadr. Tab pokazuje kolejno okucia i podwórze ponad bramą. Ruch przywraca zwykłe pole widzenia. Wymiary oraz układ podwórza są szacunkowe. Kopia poprzedniej wersji znajduje się w `out/mosciska_przed_brama.blend`.

## Zjazd na pole i ogród bliźniaka

`zjazd.py` uzupełnia teren między hydrantem a biało-szarym domem naprzeciwko numeru 17. Parametr `-- --drive` ustawia pierwszy widok (CamZjazd1). Ruch przywraca zwykłe pole widzenia. Wymiary oraz położenie altany, schodów i składziku w głębi ogrodu są przybliżone. Kopia sprzed zmian znajduje się w `out/mosciska_przed_zjazdem.blend`.

## Podwórze między szeregowcami i przystanek

W Godocie **P** lub parametr `-- --stop` przenosi na wprost wjazdu. Tab i Shift+Tab przełączają widoki. Ruch przywraca zwykłe pole widzenia.

Kamery `CamPrzystanek1`–`CamPrzystanek7` odpowiadają siedmiu zdjęciom z maja 2025 r. Pierwsze trzy pokazują wjazd, ogródek z hydrantem i front zielonego szeregu. Czwarte prowadzi wzrok wzdłuż drogi. Dwa następne pokazują brzozę, polanę i drewno przy garażu. W ostatnim widać murowany przystanek z ławką i koszem.

`zachod.py` ustala układ szeregu, ogrodzeń i aut. `przystanek.py` uzupełnia podwórze, polanę, przystanek i widoki. Wymiary oraz położenie obiektów w głębi działek oszacowano ze zdjęć. Wersja sprzed zmian jest w `out/mosciska_przed_przystankiem.blend`.

## Od przystanku do sklepu

`-- --curve` przenosi na zakręt przy sklepie (CamSklep26; ujęcia CamSklep26–30 biegną od parkingu do prostej przy polach). W `mosciska.py` łuk o promieniu 42 m zmienia kierunek drogi o 62°. To przybliżenie na podstawie zdjęcia satelitarnego i widoków z ulicy. Szerokość jezdni wynosi 6,2 m. Plik `luk.py` dodaje wjazd między domami 20 i 21, przyczepę, ogrodzenia, zieleń i pole.

**Y** lub `-- --bend` pokazuje sklep z osi ulicy na wysokości wiaty. Tab prowadzi do szerszego planu, zbliżenia, widoku wejścia, pięciu ujęć bocznej elewacji sklepu, muru parkowego i zakrętu (CamSklep13–21) oraz czterech ujęć bliźniaka z fotowoltaiką, podwórza przy bloku i przeciwnej strony drogi przy rozwidleniu (CamSklep22–25). Środek frontu sklepu leży na przedłużeniu osi prostej. Skręt i odległość od sklepu oszacowano ze zdjęć.

**R** albo `-- --shop` otwiera pierwsze ujęcie przy wiacie. Tab i Shift+Tab przełączają kamery CamSklep01–12 w kolejności zdjęć. Widać z nich przystanek, domy, warsztaty, bliźniak z fotowoltaiką, sklep oraz rozwidlenie przy murze. N przełącza mgłę.

`sklep.py` korzysta ze współrzędnych po wygięciu drogi. Boczny baner usługowy sklepu korzysta z `textures/shop_banner_vertices.npy`, a baner na bramie bliźniaka z `textures/gate_banner_vertices.npy`. Przebieg zakrętu, odległości, napis na szyldzie i zasłonięte zabudowania są przybliżone. Kopia poprzedniej sceny znajduje się w `out/mosciska_przed_sklepem.blend`.

## Noc, latarka i dziecko

T przełącza noc: prawie czarne niebo, słabe niebieskie światło księżyca, ciemna mgła wolumetryczna, sodowe latarnie na słupach przy drodze (wszystkie 10 świecą; słup przy domu mruga i brzęczy, słup 118,5 czasem się zacina), niski szum w tle i mocniejsze ziarno. W mniej więcej co piątym oknie (zestawie szyb jednej siatki) pali się ciepłe światło, a w jednym migocze niebieski telewizor (`godot/atmosphere/window_lights.gd`). Okna dostają wtedy świecący materiał, a mniejsze z nich także słabe światło na ziemię przed domem. Które okna się palą, zależy od nazwy siatki, więc każdej nocy wieś wygląda tak samo. Latarka włącza się razem z nocą. Q włącza i wyłącza ją w każdym trybie (wcześniej L, który przenosi też na plac zabaw). N nadal przełącza mgłę. Parametr `-- --night` uruchamia grę nocą. F11 albo pole „Pełny ekran” w menu (Esc) przełącza pełny ekran. Wybór zapisuje się w `user://settings.cfg` i działa przy następnym uruchomieniu, poza uruchomieniami z `--shots`.

Nocą pojawia się Mikuś, chłopiec w za dużej brudnej koszulce i spodenkach (`godot/characters/mikus/mikus.gd`, model złożony w kodzie z prostych brył). Stoi i patrzy, przebiega z wrzaskiem obok gracza albo przed nim, chichocze za plecami. Ucieka z krzykiem, gdy gracz podejdzie na 4 m albo poświeci na niego latarką. Pojawia się co 18–40 s, a jego wrzask jest cichszy i urwany po 1,3–1,9 s, choć nagrania trwają 4–5 s. W dzień i we mgle go nie ma. Wrzaski i chichoty to efekty ElevenLabs (`characters/mikus/sounds.json`). Szum nocy, brzęczenie lampy i kroki generuje `py sound_design/night_sounds.py`. Krzychu co 20–40 s mówi nocą „Kurwa, co tu tak ciemno, do chuja?” (`ciemno_1.mp3`, `ciemno_2.mp3`).

Nocą po wsi ukrywa się dziesięć pająków z ludzką głową (`godot/characters/spider/spiders.gd` rozmieszcza je, `spider.gd` buduje model i steruje zachowaniem). Ich miejsca są losowane przy każdym uruchomieniu gry i po GAME OVER. Są cztery rodzaje kryjówek: trzy pająki siedzą wysoko na ścianach i dachach (2–7 m), dwa nisko na ścianach, płotach i szopach na wysokości nóg (0,4–2 m), trzy na ziemi przyciśnięte do podstawy ściany, płotu, samochodu lub szopy, przodem na zewnątrz, a dwa pod dachami wiat, ganków i okapów, do góry nogami. Miejsca znajdują promienie z losowych punktów mapy. Każde miejsce musi mieć płaski kawałek, na którym pająk się mieści, i wolną przestrzeń przed sobą. Pająki nigdy nie siadają na samochodach. Są co najmniej 16 m od siebie i co najmniej 20 m od miejsca startu gracza. Gdy jakiegoś rodzaju brakuje, uzupełniają go inne. Pięć dawnych ręcznie wybranych miejsc służy jako ostatni zapas. Szepczą i oddychają (słychać je z około 9 m), a głowa obraca się za graczem. Gdy gracz patrzy na pająka (prosto albo latarką) z odległości do 6 m, albo zauważył go wcześniej i podszedł bliżej niż 5 m, pająk atakuje. Najpierw staje dęba na 0,5 s. Krzyczy dopiero w chwili skoku na twarz gracza. Krzyk cichnie pod koniec ataku. Gracz przewraca się na bok i przez około 2 s nie może się ruszać. W tym czasie obraz pulsuje na czerwono i drży, pająk szarpie się na twarzy, a latarka mruga. Na końcu latarka gaśnie na 0,8 s, pająk znika, a gracz wstaje przy biciu serca. Atakować może tylko jeden pająk naraz. Drugi staje dęba i ucieka bez krzyku. Pająk atakuje też bez patrzenia, gdy gracz podejdzie bliżej niż 3,5 m i nic ich nie zasłania. Czekając, co 2,5–7 s chrobocze pazurami albo cyka (słychać go z około 20 m). Pająk wraca na swoje miejsce po minucie, gdy gracz jest dalej niż 30 m. Przewrócenie gracza obsługuje `player.knock_down(sekundy)`. Miejsca znaleziono promieniami rzucanymi z ulicy. Przy starcie każde jest ponownie dopasowywane do powierzchni. Wrzaski i szepty to efekty ElevenLabs (`characters/spider/sounds.json`), tupot nóg, ugryzienie (`spider_bite.wav`), bicie serca (`heartbeat.wav`) i chrobotanie (`spider_scratch_1..4.wav`) generuje `night_sounds.py`.

Nocą w lewym dolnym rogu widać pasek obłąkania (`godot/ui/sanity.gd`, węzeł "Sanity"). Pasek rośnie od 0 % (zielony) do 100 % (czerwony), z liczbą procent obok. Każdy atak pająka dodaje 25 %, a pasek sam nie maleje. Od 75 % pasek drży i pulsuje. Przy 100 % ekran gaśnie, pojawia się GAME OVER i gra stoi. Enter zaczyna od nowa: pasek wraca do 0 %, gracz na miejsce startu, pająki na swoje miejsca, a noc zaczyna się od nowa (w normalnej grze zegar wraca do 4:00).

## Wnętrze sklepu GS nr 22

Sklep da się otworzyć i wejść do środka. Wnętrze buduje `build_shop_interior.py`: `blender -b --factory-startup --python build_shop_interior.py [-- --render out/shop]` zapisuje `godot/shop/sklep_wnetrze.glb`, około 266 tys. wierzchołków (z tego 222 tys. to towary). Współrzędne w skrypcie to układ Godota sprzed przesunięcia sklepu: wierzchołek w Blenderze ma postać (x, −z, y), a węzeł `Shop` dodaje przesunięcie `MOVED` = (−23,4; 0; 3). Układ wzorowany jest na zdjęciach wiejskich sklepów GS z lat 90 znalezionych w sieci (bez nazw firm):
- lada w poprzek sali, x od −153,7 do −153,0, z trzech części: przeszklona witryna z cukierkami; lada z wagą z tarczą, kasą, tacką na drobne i stojakiem z cukierkami; chłodnicza lada z wędlinami, serem i szynką;
- za ladą zielone regały z butelkami, słoikami, puszkami i paczkami, a na wysokości oczu rząd słoików z napisem „MAJONEZ”;
- za chłodniczą ladą białe kafelki z drążkiem, na którym wiszą kiełbasy;
- worki cukru i drzwi „ZAPLECZE”;
- po stronie klientów szary regał z chemią, czerwona lodówka „ZIMNE NAPOJE” obok drzwi, zamrażarka „LODY”, drewniany regał „PIECZYWO”, skrzynki z ziemniakami, cebulą i jabłkami pod witryną, zgrzewki wody, pelargonie na parapecie i firanka;
- lamperia do 1,5 m z ciemnym cokołem, podłoga z płytek PCV w szachownicę, sześć świetlówek, zegar, kalendarz, plakat, cennik, kartka „Nie sprzedajemy alkoholu…”, godziny otwarcia, szyld „GS SKLEP NR 22”, kabel w listwie, włącznik i gniazdko, skrzynka po piwie i kartony na regałach.

Każda ściana ma UV (w metrach albo w atlasie etykiet) i własne normalne: butelki, słoiki i puszki są gładkie, a krawędzie mebli fazowane o kilka milimetrów, żeby łapały światło. Towary są w trzech plikach:
- `shop_goods.py`: około 50 produktów z wymyślonymi markami, z rozmiarem, kształtem (pudełko, torba, butelka, słoik, puszka) i kolorami; ceny i plakaty;
- `shop_labels.py`: `blender -b --factory-startup --python shop_labels.py` rysuje wszystkie etykiety, cenówki i plakaty w atlas `godot/shop/tex/labels.png` (4096²) i zapisuje ich położenie w `shop_labels.json`. Czcionki tylko z polskimi znakami;
- `build_shop_interior.py` ustawia towary w rzędy po 2–7 takich samych sztuk, z drobnym obrotem, lukami po wyprzedanych i ręcznie pisaną cenówką na listwie na początku każdej grupy. Słoiki majonezu stoją na wysokości oczu.

Tekstury powierzchni robi `shop_textures.py` (numpy w Blenderze, nic nie jest pobierane): `blender -b --factory-startup --python shop_textures.py [-- floor paint decals ...]`, około 12 s. Każdy zestaw to `_alb`, `_rough` i `_nor` w `godot/shop/tex/`: podłoga z płytek (1,2 m), lamperia (1,5 m), tynk (1,5 m), kafelki (0,6 m), okleina drewniana (1,0 m), laminat (0,8 m), stal (0,5 m), farba (0,6 m), sosna (1,0 m) i karton (0,6 m). Do tego trzy kalkomanie z przezroczystością: brud, wydeptana ścieżka i zaciek na suficie.

Węzeł `Shop` w `main.tscn` uruchamia `godot/shop/shop_interior.gd`. Po `_ready` w `main.gd` skrypt:
- wycina z siatek ulicy przednią płaszczyznę bryły „Sklep” (powierzchnie „Tynk sklepu” i „Front sklepu” przy x > −169,70), stare skrzydło drzwi z „Wejście sklepu” i nieprzezroczyste szyby „Odbicie nieba” z „Witryna i gablotka”, a potem odbudowuje ich kolizje;
- wstawia model, w którym zewnętrzna strona nowej ściany frontowej dostaje materiał „Front sklepu” z ulicy;
- obsługuje drzwi na zawiasie przy z = 10,27. Otwierają się do środka (−1,45 rad), gdy gracz albo Marysia są bliżej niż 2,4 m od środka drzwi, a zamykają 1,2 s po odejściu. Przy otwieraniu dzwoni mosiężny dzwonek, generowany w kodzie z kilku tonów;
- daje materiałom tekstury według nazwy (`TEXTURED`, powtórzenie `uv1_scale = 1 / rozmiar`), etykietom atlas, a szkłu butelek ostre odbicia;
- dodaje sześć reflektorów pod świetlówkami z miękkimi cieniami (`light_size` 0,45), przy każdym słabe światło na sufit, światło w lodówce, sondę odbić z własnym kolorem otoczenia (`ReflectionProbe`, żeby niebo nie rozjaśniało wnętrza), `VoxelGI` na całą salę wypiekany przy starcie (około 1,4 s na RTX 3070) i ujemny `FogVolume`, który nie wpuszcza mgły wolumetrycznej. Nocą jedna świetlówka z tyłu migocze;
- kładzie kalkomanie brudu: ścieżkę od drzwi do lady, brud pod ladą i w kątach, zacieki na suficie, otarcia przy drzwiach.

Jeśli w `sklep.py` przesunie się drzwi albo okna, trzeba zmienić stałe w obu skryptach.

Marysia wchodzi teraz do sklepu: czeka przed drzwiami, aż się otworzą, idzie do punktu przy wadze (`COUNTER`), kupuje majonez u ekspedientki (scena niżej) i wychodzi drzwiami ze słoikiem. Bez ekspedientki stoi przy wadze 18–35 s. Gdy węzła `Shop` brak, znika przy drzwiach jak dawniej. Sprawdzenie: `Godot_console --path godot --script ../check_shop.gd -- --shots=`. Test sprawdza zamknięte drzwi, ścianę, podłogę, otwieranie z dzwonkiem, zamykanie i wejście Marysi, a zrzuty zapisuje w `out/godot/shop_*.png`. Ostatni przebieg: zaliczony, `check_marysia.gd` też.

### Ekspedientka, pani Halinka

`build_halinka.py` buduje model w `godot/characters/halinka/halinka.glb`:
- kobieta po pięćdziesiątce, rudo farbowana trwała, niebieski cień na powiekach, ciemna szminka z opuszczonymi kącikami ust;
- bordowy sweter, błękitny fartuch z białą lamówką, długopis w kieszonce, okulary na łańcuszku, złote kolczyki i zegarek, rajstopy i kapcie.

Ręce są założone, a poza siedzi w spoczynkowej rotacji pivotów, więc Godot dodaje do niej tylko drobne ruchy. Węzeł `Halinka` w `main.tscn` stoi za ladą w (−154,3; 0,12; 10,7), twarzą do drzwi.

`halinka.gd`:
- obraca głowę za klientem albo za Marysią, oddycha i lekko się kołysze;
- nikogo nie ma, to patrzy w ladę i czasem rozgląda się po sklepie.

Mówi głosem z ElevenLabs („Pola”, `voice.json`), z napisem na dole ekranu:
- „Drzwi zamykać! Nie w stodole!” — czasem, gdy gracz wchodzi;
- „Czego?” — przy ladzie;
- co 14–26 s, gdy gracz się kręci: „Na zeszyt nie daję!”, „Nie ma.”, „Drobne proszę…”, „Szybciej, bo zamykam.”, a przy regałach także „Nie macać towaru!”;

#### Majonez przy ladzie

Napisy Marysi i Halinki oraz opis płatności widać tylko wewnątrz sklepu, do 5 m od miejsca Marysi przy wadze (`SCENE_SUB_DISTANCE`). Gdy gracz odejdzie, napisy znikają, a zakupy trwają dalej. Po powrocie gracz widzi bieżącą kwestię.

Gdy Marysia stanie przy wadze, po 0,9 s obie odgrywają scenę `SCENE` z `halinka.gd`. Kwestie są w `godot/characters/halinka/lada/`, po dwa nagrania (`m_*` głosem Marysi z jej odtwarzacza, `h_*` głosem Halinki). Każdy podpis ma imię mówiącej:

1. Marysia: „Masz majonez?”
2. Halinka: „Znowu ty? Nie »masz«, tylko »ma pani«. Duży czy mały?”
3. Marysia: „Ma pani… majonez? Duży… mały… Średni!”
4. Halinka: „Średniego nie ma. Jest duży i jest mały.”
5. Marysia: „To ten… z jajko! Jajko! Kura robi… ko-ko-ko!” (macha łokciami jak kura)
6. Halinka: „Niech mi pani tu nie kokocze! Wszystkie są z jajka! Duży czy mały?!”
7. Marysia: „Jeden! Jeden majonez. Duży… jak mały.”
8. Halinka: „Matko Boska… Duży. Cztery dziewięćdziesiąt.”
9. Marysia: „Cztery… dziewięć… dziesiąt? Ja mam sto złotych!”
10. Halinka: „Sto?! Za majonez? A drobnych to nie ma?”
11. Marysia: „Drobne? Co to jest drobne? Ja nie rozumiem… Tá bom, tá bom.”
12. Halinka: „Dobra, bierz. Jutro oddasz. Ale nikomu ani słowa, że na zeszyt dałam.” (słoik pojawia się w ręce Marysi)
13. Marysia: „Obrigada! Dziękuję! Jutro… jeden majonez!”
14. Halinka: „Jezus Maria…”

Kolejna kwestia rusza 0,35 s po końcu poprzedniej, więc scena trwa około minuty. Na koniec Halinka ustawia `served` w `marysia.gd` i Marysia wychodzi. Bez sceny wyszłaby po 240 s. W czasie sceny obie patrzą na siebie, Halinka nie rzuca uwag do gracza, a E nie działa. Rozmowa gracza otwarta wcześniej wstrzymuje scenę. Gdy Marysia wyjdzie przed końcem (noc), scena przerywa się i zaczyna od nowa przy następnej wizycie. Stara pojedyncza kwestia „Znowu majonez?” jest usunięta.

E przy ladzie otwiera `dialogue.json`. Rozmowa zaczyna się od `start`, `start_fog` albo `start_night`, zależnie od pory.

Sprawdzenie: `Godot_console --path godot --script ../check_halinka.gd -- --shots=`. Zrzuty: `out/godot/halinka_*.png`. Ostatni przebieg: zaliczony, `check_shop.gd` też.

Błąd nawigacji pająków „Invalid navigation index or connection pointers” wypada w około połowie przebiegów `check_shop.gd`, z ekspedientką i bez niej (sprawdzone 2026-12-17).

## Światło w galerii

Salę oświetlają trzy lampy sufitowe (`LAMPS` i `_lamps()` w `godot/gallery/gallery.gd`): reflektor w dół z cieniem, słabsze światło na sufit i ściany oraz sonda z jednolitym światłem otoczenia. Wcześniej świeciły tylko reflektory przy obrazach, a resztę dawało niestabilne światło odbite SDFGI. W sali klatka trwa w 2560×1440 do 15,3 ms (95. percentyl, 2026-12-23).

## Kolekcja w galerii

Osiem numerowanych dzieł (`_hang_collection` w `gallery.gd`, obrazy w `godot/gallery/art/`) wisi na trzech ścianach. Na ścianie przy wyjściu, obok księgi gości, wisi okładka płyty KSU od użytkownika. Ma podpis „Bonus” zamiast numeru, bo Krzychu w piątek mówi w nagraniu o ośmiu sztukach. Jej pełny opis widać dopiero po wciśnięciu E, bo na tabliczkę wchodzą tylko trzy wiersze (parametr `more` w `_exhibit`). Goście galerii zatrzymują się i przy niej: teksty są w `comments.json` pod kluczem `Bonus`, a nagrania (po jednym na osobę, 2026-12-24) w `godot/gallery/voice/<postać>/Bonus_1.mp3`. Pobiera je `sound_design/fetch_friday.py`, spis jest w `godot/gallery/bonus_voices.json`.

## Goście w galerii przy boisku

W dzień galerię odwiedzają pojedynczo Krzychu, Stasiu, Jacek, Ewonka, Marysia, Halinka i Młody. Po pierwszych 18–42 sekundach gra wybiera dostępną osobę z losowo ułożonej kolejki. Po powrocie gościa do zwykłych zajęć następuje 75–155 sekund przerwy. W krótkie dni, gdy do syreny zostaje za mało czasu na zwiedzanie, nikt nie rusza w drogę. Zmiana na mgłę lub noc przerywa wizytę.

W prologu (piątek) wizyt nie ma. Poza nim gra nie przerywa rozmów ani sceny braci. Halinka wychodzi dopiero po obsłużeniu Marysi, a Marysia czeka z kolejnym wyjściem z domu do powrotu ekspedientki.

`godot/gallery/visits.gd` przejmuje na czas wizyty tę samą postać wraz z kolizją. Gra skraca daleką część drogi poza bezpośrednim otoczeniem gracza. Gość idzie poboczem, wchodzi po schodach przez automatycznie otwieraną kratę, przez około 3 minuty ogląda osiem prac i okładkę KSU w jednej z dwóch kolejności i wychodzi. `visitor_motion.gd` korzysta z animacji postaci. Model Halinki ma w tym celu osobne przeguby pod fartuchem.

W `godot/gallery/comments.json` każdemu mieszkańcowi przypisano po jednej kwestii do każdej pracy (01–08). Te 56 kwestii ma po dwa nagrania MP3 (razem 112 plików, 5,56–9,64 s) w `godot/gallery/voice/<postać>/<01..08>_<1|2>.mp3` (`voice.json`), odtwarzane z odtwarzacza 3D postaci (`resident.voice`) i generowane skryptem `sound_design/generate_gallery_and_missing_voices.py`. Napisy pojawiają się w sali do 9 m od gościa i trwają co najmniej do końca nagrania. Czytanie tabliczki wstrzymuje komentarz i zatrzymuje głos. Testy można uruchomić przez `Godot_console --headless --path godot --script ../check_gallery_visits.gd -- --no-story` oraz `Godot_console --headless --path godot --script ../check_gallery.gd -- --no-story`.

## Rewir Krzycha

Krzychu mieszka teraz na podwórku przy warsztatach (`godot/characters/krzychu/krzychu.gd`): na asfaltowym podjeździe między blokiem przy drodze (x od −128 do −113) a zielonym szeregowcem (x −99) i na placu za nim, przy starych garażach, hali i stodole. Ma tam siedem miejsc (`SPOTS`): róg bloku przy podjeździe (ulubione, tam stoi w `main.tscn`), wylot podjazdu przy drodze, środek podjazdu, chodnik pod oknami bloku, róg przy garażach, ścianę stodoły i miejsce za białym autem na placu. Na każdym stoi 25–55 s, potem przechodzi na inne. Idzie po grafie (`JUNCTIONS`, `EDGES`, najkrótsza droga liczona algorytmem Dijkstry), który omija auto zaparkowane na placu. Co 4–8 minut idzie główną drogą (pas z = 8,4–8,6) na swoje stare miejsce pod płotem Ewonki, stoi tam 1–2 minuty i wraca na róg bloku. Droga w jedną stronę zajmuje około 3,5 minuty. Po drodze krzyczy jak dawniej, gracz może go zatrzymać, a rozmowa, „Do chin”, gapienie się i nocna aura działają w każdym miejscu. Klawisz K stawia gracza przed Krzychem, a jeśli tam jest przeszkoda, to od strony +Z, za nim albo z boku.

Sprawdzenie: `Godot_console --path godot --script ../check_krzychu_yard.gd -- --shots=`. Test sprawdza raycastami każdy odcinek grafu w trzech pasach, bo Krzychu zatacza się do 0,28 m na boki. Sprawdza też, czy z każdego miejsca da się dojść do każdego. Potem Krzychu idzie do wrót, do Ewonki i z powrotem przy `time_scale` 6, a na koniec sprawdzamy, czy gracz go zatrzymuje. Zrzuty zapisują się w `out/godot/krzychu_yard/corner/gates/ewonka.png`. Ostatni przebieg: 0 problemów na trasie, test zaliczony. W `check_krzychu.gd` usunięty jest warunek, że Jacek śpiewa, bo Jacek śpiewa teraz tylko co jakiś czas.

## Marysia idzie po majonez

Marysia to Brazylijka mieszkająca u Ewonki (węzeł "Marysia" w `main.tscn`, zachowanie w `godot/characters/marysia/marysia.gd`). W dzień wychodzi drzwiami Ewonki, schodzi po schodkach, przechodzi przez furtkę i idzie poboczem na zachód do sklepu, około 175 m. Od x = −141 przechodzi na skos przez łuk do drzwi sklepu. Po drodze co 5–10 s mamrocze „Jeden majonez… kupować… kupić majonez”. Przy drzwiach sklepu czeka, aż się otworzą, kupuje majonez przy ladzie (scena „Majonez przy ladzie”), wychodzi ze słoikiem majonezu w prawej ręce („Mam majonez! … Tá bom”) i wraca do domu. W domu zostaje 35–70 s i idzie znowu. Na początku gry jest już w drodze, w losowym miejscu między x −60 a −14.

Gdy gracz stanie przed nią bliżej niż 2,4 m, zatrzymuje się, odwraca do niego i mówi „Oi! Przepraszam… ja idę kupić majonez”, „Oi! Ty mówisz po polsku? Super, ja… pół na pół!” albo „Przepraszam, nie masz trochę portugalski?” (w drodze powrotnej ze słoikiem „Mam majonez!”). Rusza dalej, gdy gracz odejdzie na 4,2 m. W pobliżu (do 14,5 m) kwestie uliczne dostają napisy „Marysia:”. Klawisz E (do 3,2 m, poza progiem domu Ewonki i ladą w sklepie, żeby nie przerywać sceny z Halinką) otwiera pełną rozmowę w `DialogueBox`: `dialogue.json` w dzień (inne otwarcie `start_jar`, gdy niesie słoik), `dialogue_fog.json` we mgle i `dialogue_night.json` nocą. Marysia miesza polski z brazylijskim portugalskim. Rozmawia o majonezie i nauce języka, a o zakupach u Halinki opowiada dopiero ze słoikiem w ręce. We mgle martwi się o loki, nocą żartuje ze stanu konta. Pytania gracza, odpowiedzi i kwestie uliczne nie zapowiadają wydarzeń fabularnych. We mgle i nocą szybkim krokiem wraca do domu i zostaje w środku do dnia (po drodze rzuca krótkie kwestie paniki, ale nadal można ją zagadać klawiszem E). Drzwi Ewonki (`FrontDoor`) otwiera tylko wtedy, gdy Ewonka stoi na schodach albo jest w środku. Przechodzi lewą połową drzwi, obok Ewonki. W uruchomieniach z `--shots` stoi w miejscu przy furtce.

Model buduje `build_marysia.py` (Blender, `blender -b --factory-startup -P build_marysia.py [-- --render out/marysia]`) na podstawie zdjęć użytkownika `010622_0028/0029.NEF` (włosy i ubranie): czarna bluza z kapturem, szare sznurki z metalowymi końcówkami, kieszeń kangurka, długie spiralne loki z przedziałkiem pośrodku (kilkaset skręconych pasm na ciemnej, matowej bryle), wzrost około 1,63 m z włosami. Dżinsy i białe trampki to domysł, bo na zdjęciach ich nie widać. Twarz jest modelowana, bez zdjęcia (tekstura ze zdjęcia została usunięta na prośbę użytkownika): relief z kośćmi policzkowymi, nosem i brodą, węższa żuchwa, gałki oczne z brązowymi tęczówkami, powieki, rzęsy, łuki brwi, nozdrza i pełne usta z lekko uniesionymi kącikami, jednolita ciepła brązowa skóra. Model ma około 190 tys. wierzchołków, z czego większość to loki.

Głos: ElevenLabs „Sofia – Natural & Expressiva” (pt-BR), model `eleven_v4`, polsko-portugalskie zdania z kierunkiem „strong Brazilian Portuguese accent, broken Polish”. Ustawienia i teksty są w `voice.json`. Pierwotne surowe nagrania leżą w `out/marysia_raw/` (`py sound_design/marysia_voice.py` kopiuje je do gry i ucina ramki MP3 przed pierwszym słowem), a 52 nagrania (19 kwestii dialogowych i 7 ulicznych po dwa ujęcia) w `godot/characters/marysia/voice/` można odtworzyć skryptem `py sound_design/generate_marysia_voices.py` (bez `language_code`, żeby `eleven_v4` płynnie mieszał polski i portugalski). Test trasy, drzwi, sklepu i zdjęcia kontrolne: `Godot_console --path godot --script ../check_marysia.gd -- --shots=` (zrzuty w `out/godot/marysia_*.png`).

### Marysia z Pingiem na boisku

Co drugie wyjście Marysi to spacer z psem zamiast zakupów (`walk_next`), a pierwsze wyjście każdego ranka jest zawsze z Pingiem. Zachowanie jest w `godot/characters/marysia/dog_walk.gd` (stan `dog_walk` w `marysia.gd`). Wychodzą drzwiami Ewonki, idą chodnikiem na wschód (z ≈ 7,55, Pingo od strony domów) i wchodzą na boisko przejściem między barierkami przy x ≈ 226. Pingo niesie w pysku żółtą piłkę.

- **Kiedy:** tylko w dzień. W fabule poza piątkowymi rozdziałami i tylko wtedy, gdy zostało co najmniej 100 s dnia (`DAY_NEEDED`). Między wyjściami Marysia siedzi w domu 35–70 s. Cały spacer z graczem u boku trwa około 7 minut. Odcinek ulicy, którego nikt nie widzi, jest pomijany. W dniu bez końca (`--no-story`) wychodzi z tego spacer mniej więcej co 10–15 minut, a pierwszy po około 6 minutach (wyliczone z prędkości i czasów postoju, nie zmierzone).
- **Na boisku:** Pingo wypuszcza piłkę, staje przed Marysią i czeka. Ona wyciąga rękę w stronę kretowiska i woła „Pingo! Szukaj kreta!” (`SEEK` w `marysia.gd`, `voice/pingo_szukaj_1.mp3`, jedno ujęcie z 2026-12-25). Pingo rusza z 4,4 m/s (`MAD_SPEED`), z 2,1 m rzuca się na kopiec (`pounce()` w `pingo.gd`), kopie jak szalony i poszczekuje, a ziemia leci spod łap. Potem wsadza nos do dziury i nasłuchuje. Tak samo jest przy każdym z trzech kretowisk z dziesięciu (`HILLS_PER_WALK`, `PLACES` w `molehills.gd`). Pierwsze leży co najmniej 5,5 m od Marysi (`RUN_UP`), żeby był rozbieg. Gdy gracz zagada ją w trakcie komendy, po rozmowie powtarza ją od nowa. W trakcie spaceru kret wypycha jeden nowy kopiec i pies biegnie do niego. Na koniec siada przy Marysi, przynosi piłkę i wracają.
- **Przerwania:** gracza Marysia wita raz i zatrzymuje się, rozmowa [E] działa, a Pingo wtedy siada. We mgle i nocą oboje biegną do domu. Zakupów, wizyty w galerii i spaceru nie da się zacząć naraz, bo spacer jest jednym ze stanów Marysi.
- **Mijanie Mariana i Grandy:** idą tym samym chodnikiem. Marysia i Pingo patrzą 2,4 s naprzód (`FORESIGHT`) i czekają, gdy dalszy marsz skończyłby się zderzeniem, a postój nie. Granda chowa się za Mariana już 6 m przed Marysią. Część `meet` sprawdza pięć takich spotkań, najmniejszy odstęp to 0,17 m.

**Kretowiska** (`godot/characters/pingo/molehills.gd`, `molehill.gdshader`): wcześniej na boisku ich nie było. Kopiec przechodzi w dziurę w shaderze, a grudki ziemi lecą spod łap i zostają na trawie. Dziury zostają. Gdy całych kopców jest mniej niż sześć, stare dziury zmieniają się z powrotem w kopce, ale tylko poza wzrokiem gracza.

**Pingo** (`godot/characters/pingo/pingo.gd`): trójkolorowy, gładkowłosy, wymodelowany według dwóch zdjęć użytkownika. Chodzi, kłusuje, galopuje, siada, węszy, kopie na zmianę przednimi łapami, merda i szczeka. Szczekanie i dyszenie to nagrania Grandy. Model buduje `build_pingo.py` (Blender, `blender -b --factory-startup -P build_pingo.py`): skóra z pola odległości, łaty na pysku przeniesione ze zdjęcia jako obrysy, 317 tys. trójkątów sierści. Porównanie ze zdjęciami jest w `out/pingo/`.

Podgląd: `Godot --path godot -- --no-story --pingo` zaczyna grę od tego spaceru. Test: `check_pingo.gd`, części `leave`, `street`, `pitch`, `home`, `rules`, `meet`, `story` (polecenia w nagłówku pliku), zrzuty w `out/godot/pingo_*.png`. Ostatni przebieg (2026-12-25): wszystkie części zaliczone. Łapy na płaskim nie przesuwają się o więcej niż 10 cm od miejsca postawienia, na schodkach o najwyżej 29 cm. Pomiar z 2026-12-24, sprzed komendy: w 2560×1440 na RTX 3070 Pingo kosztuje 0,8 ms z 2,6 m i 1,5 ms z 1,2 m, a mediana klatki przy nim to 14,3 ms.

## Marian w oknie

Marian, mąż Ewonki (węzeł "Marian" w `main.tscn`, zachowanie w `godot/characters/marian/marian.gd`), co jakiś czas podchodzi do okna kuchni w bocznej ścianie domu z czerwonej cegły, otwiera je do środka, wychyla się i woła Jacka Helikoptera na pogaduchy. Pierwszy raz po 25–45 s, potem co 75–140 s, ale tylko gdy gracz jest bliżej niż 45 m, a Jacek stoi pod płotem i nie śpiewa ani nie rozmawia.

Jacek (`npc.gd`: `can_visit`, `visit_window`, `leave_window`) odpowiada, omija tuję, staje pod oknem i patrzy w górę. Grają jedną z trzech rozmów (`SCENES` a, b, c, bez powtórek, dopóki nie przejdą wszystkie), żegnają się, Marian zamyka okno, a Jacek wraca na swoje miejsce. Gracz bliżej niż 5 m, czekając na Jacka, słyszy powitanie. Z Jackiem pod oknem można normalnie pogadać (E), Marian wtedy czeka. Jeśli Jacek jest akurat w galerii, Marian woła na próżno i zamyka okno. We mgle ma osobne wołanie. W nocy nie wychodzi, a gdy fabuła schowa Jacka, okno od razu się zamyka. Napisy pokazują się z odległości do 16 m.

Okno z `street.glb` ("SideWin") jest po starcie gry podmieniane w `marian.gd`: ze ściany wycina się tył wnęki, za nim stoi mała kuchnia (`kuchnia.glb`), a rama, ruchome skrzydło i firanka powstają w skrypcie. Kolizja ściany zostaje bez zmian. Lampa w kuchni świeci w nocy tylko wtedy, gdy to okno jest w planie `window_lights.gd`.

Model i kuchnię buduje `build_marian.py` (Blender, `blender -b --factory-startup -P build_marian.py [-- --render <bezwzględna ścieżka>]`). Tekstura twarzy (2048 × 1024) łączy dwa ujęcia z plików `textures/marian_portrait.png` i `textures/marian_quarter.png`. Model jest bez okularów. Węzeł `Mouth` zawiera siatkę głowy, a kształt `Speak` porusza ustami i brodą w czasie rozmowy. Opcja `-- --man-only` pomija przebudowę kuchni. Głos: ElevenLabs „Cezary”, `eleven_v4`, po jednym podejściu na kwestię, pobiera `sound_design/fetch_marian.py`, spis w `godot/characters/marian/voice.json`.

Test: `Godot_console --path godot --script ../check_marian.gd -- --shots= [--part=visit|rest|perf]`, zrzuty w `out/godot/marian_*.png`. Ostatni przebieg (2026-12-23): obie części zaliczone, Jacek na trasie niczego nie dotyka. `--part=perf` w 2560×1440 na RTX 3070, kamera przy oknie: mediana 11,8 ms, najdłuższa klatka 12,9 ms.

### Marian idzie z Grandą do Jacka

Na zmianę z wizytami w oknie (`walk_next` w `marian.gd`) Marian wychodzi z podwórka przez furtkę w brązowej bramie i sam idzie do płotu Jacka. Trochę kuleje na lewą nogę i zamiast laski podpiera się grabkami, które trzyma w prawej ręce. Obok idzie jego suczka Granda. Zachowanie jest w `godot/characters/marian/outing.gd` (stan `out` w `marian.gd`), cały spacer trwa około dwóch i pół minuty.

- Rusza zza domu (5,6; −7,3), tylko w dzień i we mgle, tylko gdy gracz nie widzi tego miejsca. Gdy gracz je widzi, wypada zwykła wizyta w oknie. Znika w tym samym miejscu, też poza wzrokiem gracza.
- Otwiera furtkę, zostawia ją otwartą, omija narożnik płotu podjazdem i idzie chodnikiem (z ≈ 6,4–6,6). Jacek czeka u siebie (`host`, `is_hosting`, `release_guest` w `npc.gd`) i odwraca się do niego.
- Przy płocie grają jedną z trzech rozmów (`SCENES` d, e, f), żegnają się i Marian wraca. Najpierw wpuszcza Grandę, potem zamyka furtkę.
- Po drodze mówi do psa, narzeka na nogę i raz wita gracza. Gracza, który stanie mu na drodze, przepuszcza. W czasie rozmowy gracza z Jackiem [E] scena czeka.
- Z nadejściem nocy zawraca. Gdy fabuła chowa Jacka, znikają też Marian i Granda, a furtka się zamyka.

Stopy, łapy i koniec grabi stoją w miejscu, w którym zostały postawione (`gait.gd`). Nogi zginają się w biodrze, kolanie i kostce.

**Furtka** (`yard_gate.gd`): po starcie gry trójkąty skrzydła są wycinane z siatki "Gate" z `street.glb` i przenoszone na zawias, a kolizja bramy jest dzielona na części. Pliki Blendera się nie zmieniają. Skrzydło jest twarde tylko po zamknięciu. Graczowi stojącemu na podwórku furtka otwiera się sama.

**Granda** (`godot/characters/granda/granda.gd`): trójkolorowa, długowłosa, wymodelowana według trzech zdjęć. Idzie stępem albo kłusuje, węszy, dogania Mariana, siada przy rozmowie, merda, dyszy, patrzy na mówiącego i na gracza. Co 11–26 s szczeka, a pysk otwiera się według głośności nagrania (`loudness` w `sounds.json`). Model buduje `build_granda.py` (Blender, `blender -b --factory-startup -P build_granda.py`): skóra z pola odległości, szkielet z 24 kośćmi i 210 tys. trójkątów sierści w kępkach. Sierść i skórę cieniują `fur.gdshader` i `skin.gdshader`.

Kwestie Mariana i Jacka oraz dźwięki psa pochodzą z ElevenLabs i pobiera je `sound_design/fetch_marian.py`. Po zmianie dźwięków psa trzeba uruchomić `Godot_console --headless --path godot --script ../sound_design/bark_envelope.gd`.

Test: `check_outing.gd`, części `out`, `talk`, `home`, `rules`, `perf` (polecenia w nagłówku pliku), zrzuty w `out/godot/outing_*.png`. Sprawdza między innymi, czy Marian i Granda w nic nie wchodzą i czy stopy się nie ślizgają. Ostatni przebieg (2026-12-23): wszystkie części zaliczone, także z ruszającymi się sąsiadami. W 2560×1440 na RTX 3070 mediana klatki to 13,8 ms na spacerze z nimi i 12,6 ms na tej samej ulicy bez nich.

## Stasiu, brat Krzycha

Stasiu (węzeł "Stasiu" w `main.tscn`, scena `godot/characters/stasiu/stasiu.tscn`, zachowanie w `stasiu.gd`) kręci się po tym samym podwórku przy warsztatach co Krzychu. Gdy Krzychu stanie na którymś ze swoich miejsc, Stasiu po 1,5–4 s idzie do niego po grafie Krzycha (`_route`, `EDGES`) i staje 1,3 m od niego, na odcinku, którym przyszedł, czyli tam, gdzie nie ma ścian ani aut. Gdy Krzychu idzie do Ewonki, Stasiu zostaje na podwórku. Chodzi wolno (0,85 m/s), lekko się kołysze i zbacza z kursu.

W dzień, gdy obaj stoją razem, co 40–80 s (pierwszy raz po 15–30 s) bracia rozmawiają. Są trzy sceny (`SCENES`), odtwarzane w losowej kolejności:

- „a”: co dziś pijemy (jabol czy wódeczka za rentę Krzycha);
- „b”: flaszka się skończyła, kto idzie do Grabówna;
- „c”: o której zamykają w Grabównie, „jutro pójdziemy”.

Kwestie Krzycha grają z jego własnego odtwarzacza (`Voice` w `krzychu.gd`). Podczas sceny Krzychu odwraca się do brata, nie odchodzi z miejsca i macha ręką przy swoich kwestiach. Stasiu gestykuluje prawą ręką, a przy „pierwszy łyk mój” pociąga z butelki. Napisy z imieniem mówiącego pokazują się, gdy gracz jest bliżej niż 15 m.

Po scenie „a” albo „b” Stasiu idzie do Grabówna: wylotem podjazdu na główną drogę i na wschód po trasie Krzycha do Ewonki (r1–r7), dalej do x 30, i mamrocze „Zawsze Stasiu musi do Grabówna zapierdalać”. Za x −79 znika, gdy tylko kamera go nie widzi (albo na końcu trasy). Po 2–3 minutach pojawia się w tym samym miejscu, też poza wzrokiem gracza, wraca tą samą drogą i przy Krzychu mówi „Jest towar! Krzychu, otwieraj, bo się zagrzeje!”. Odcinka od x −1,4 do x 30 nikt nie sprawdzał raycastami pod kątem przeszkód: Stasiu przechodzi przez obiekty, bo nie ma fizyki ruchu.

We mgle i nocą nie ma scen ani wypraw. Jeśli Stasiu jest w drodze, zawraca, a jeśli „jest w Grabównie”, wraca od razu. Co 15–30 s we mgle i co 25–45 s nocą mówi coś złowieszczego, na przykład:

- „To nie jest zwykła mgła…”;
- „Ktoś rzucił klątwę na Mościska”;
- „jak mgła przyjdzie w biały dzień, to umarli wracają po swoje”;
- „Tam w tej mgle coś chodzi…”;
- „To kara za grzechy całej wsi”.

Gracz, który podejdzie do niego z przodu na 3,5 m, słyszy w dzień „A ty czyj jesteś? Nie znam cię.”, a we mgle jedną z kwestii o mgle. Stasiu w drodze zatrzymuje się przed graczem (2,2 m) i rusza, gdy ten odejdzie na 4 m. Klawisz E otwiera `dialogue.json`, a we mgle i nocą `dialogue_fog.json` (klątwa, którą rzuciła „jedna baba”, popiół z nieba). Gdy bracia stoją razem, E trafia do tego, który jest bliżej kamery: Krzychu oddaje E Stasiowi, gdy Stasiu jest bliżej, i na odwrót. W uruchomieniach z `--shots` Stasiu stoi przy Krzychu na rogu bloku.

Model buduje `build_stasiu.py` (Blender, `blender -b --factory-startup -P build_stasiu.py [-- --render <bezwzględna ścieżka>]`), tak samo jak Marysię: bryły na osiach `hip_*`, `knee_*`, `shoulder_*`, `elbow_*`, `Head`. Wysokość to około 1,73 m, a model ma około 24 tys. wierzchołków. Stasiu ma łysinę z siwym wiankiem włosów, krzaczaste siwe brwi, gęste siwe wąsy i zmarszczki. Nosi brązowy rozpinany sweter z guzikami na jasnej koszuli, ciemnoszare spodnie z kantem, pasek i czarne buty, a z prawej kieszeni swetra wystaje szyjka zielonej butelki. Zdjęcie od użytkownika posłużyło tylko za ogólny typ (starszy, łysy, siwe wąsy). Twarz jest modelowana, bez tekstury ze zdjęcia, bez nazwiska i bez stroju sportowego.

Głos: ElevenLabs „Dziadek Wiktor – spokojny i przyjazny” (pl), model `eleven_v4`, kierunek „[tipsy, hoarse old village man, <nastrój>]”. Kwestie Krzycha w scenach są nagrane jego zatwierdzonym głosem. Wszystkie 38 kwestii, po dwa ujęcia, leży w `godot/characters/stasiu/voice/`, a teksty i identyfikatory generacji są w `voice.json`. Siedem kwestii z nazwą Grabówno nagrano od nowa 2026-12-24 po jednym ujęciu, więc ich pliki `_1` i `_2` są takie same. Tak samo jest z komentarzami Stasia 02 i 08 w galerii i z kwestią Młodego `day_stasiu`. Lektor dostaje tę nazwę zapisaną „Grabuwno”, żeby na pewno powiedział „u”. Surowe nagrania są w `out/stasiu_raw/`. Użytkownik nie zatwierdził jeszcze głosu Stasia.

Sprawdzenie: `Godot_console --path godot --script ../check_stasiu.gd -- --shots=`. Test sprawdza osie modelu, wszystkie 76 ujęć (razem 394 s) i pliki dialogów. Przy `time_scale` 6–8 sprawdza też:

- pójście za Krzychem do wrót;
- scenę „a” od początku do końca;
- zniknięcie w drodze do Grabówna (przy x −79);
- powrót i „Jest towar!” przy Krzychu na rogu bloku;
- kwestię we mgle z napisem;
- dialog we mgle.

Zrzuty zapisują się w `out/godot/stasiu_*.png`. Ostatni przebieg: test zaliczony. W `check_krzychu_yard.gd` Stasiu jest teraz wyłączony z raycastów tak jak Krzychu, bo stoi na odcinku róg–j1. Po tej zmianie ten test przechodzi z 0 problemami na trasie, a `check_krzychu.gd` też przechodzi.

## Henas i zespół Czar PRL

Henas (węzeł "Henas" w `main.tscn`, zachowanie w `godot/characters/henas/henas.gd`) to dwumetrowy, chudy wiejski bard, który gra na wszystkich instrumentach i sam jest zespołem Czar PRL. Jego scena to stara przyczepa od traktora na trawie obok pomnika, przy (−73, 19,2), z burtą opuszczoną w stronę drogi.

- **Koncert:** w dzień gra po kolei na akordeonie (oberek), gitarze (ballada, śpiewa), skrzypcach (mazurek) i trąbce (tango). Sam podchodzi po instrument, zakłada go, gra, mówi coś do publiczności i odkłada go na miejsce. Dzienna muzyka gry cichnie w pobliżu (`DAY_MUSIC_DUCK`).
- **Rozmowa:** E do 2,9 m, z ziemi przed przyczepą albo na skrzyni, na którą prowadzą schodki. Muzyka wtedy czeka. Z ziemi kamera sama podnosi się do jego twarzy (`_raise_view`). Można poprosić o utwór, będzie następny. Druga rozmowa zaczyna się od `again`.
- **Syrena:** odkłada instrument, schodzi po schodkach i odchodzi za krzaki (`EXIT`, `HOME_WAY`). We mgle i w nocy zostaje pusta przyczepa z instrumentami, a w dzień Henas wraca.
- **Noc:** przyczepa nie jest kryjówką. Potwory na nią nie wchodzą (`NavigationObstacle3D` wycina ją z ich mapy), ale pająk podchodzi na najwyżej 1,91 m od każdego miejsca na skrzyni, a skacze z 2,3 m.
- **`--shots`:** stoi nieruchomo z akordeonem.

**Ruch:** `body.gd` to szkielet i kończyny liczone wstecz (IK), `playing.gd` chwyty i ruch rąk na każdym instrumencie, `figure.gd` składa całą postać. Palce, smyczek, miech i usta idą za nagraniem według `tempo.json` (30 wartości na sekundę). Po zmianie nagrań trzeba go policzyć od nowa: `sound_design/decode_henas.gd`, potem `sound_design/envelope_henas.py`.

**Modele:** `build_henas.py` buduje postać (twarz wymodelowana według zdjęcia użytkownika, bez wklejania zdjęcia, czubek głowy na 2,000 m), a `build_henas_scena.py` instrumenty i przyczepę. Druk na banerze, bębnie, plakacie i kasetach robi `make_henas.py`. Wymiary przyczepy (`DECK`, `BED`, `STAIRS`, `BALES`) są w `build_henas_scena.py` i w `henas.gd`, więc trzeba je zmieniać w obu plikach.

**Głos i muzyka:** ElevenLabs „Tomasz Z The Fairyland Storyteller” (`eleven_v4`), wiejski i jąkający się, 23 kwestie po jednym ujęciu, w `voice.json`. Cztery utwory z `eleven_music_v2_5` są w `muzyka.json`.

Słowa Henasa są w `sound_design/henas_kwestie.py`: napis i osobno to, co mówi głos. Skrypt wpisuje napisy do `dialogue.json` i `lines.json`, a nagrania pobiera `sound_design/fetch_henas.py`. Jąka się tylko głos, napisy są czyste. Działają urwane sylaby z pauzą („czter— czter— czterdzieści”) i krótka wskazówka `[stuttering]`. Powtórzone litery („cz-cz-cz”) głos połyka, a długą wskazówkę w jednym nawiasie raz przeczytał na głos. Poprzednie nagrania, bez jąkania, są w `out/henas_przed_jakaniem/`.

Test: `check_henas.gd`, części `concert`, `concert2`, `talk`, `siren`, `hunters` i `perf` (polecenie w nagłówku pliku, najwyżej dwie naraz, `perf` osobno), zrzuty w `out/godot/henas_*.png`. Ostatni przebieg (2026-12-24): wszystkie części zaliczone. W 2560×1440 na RTX 3070 widok z Henasem i przyczepą trwał na GPU 13,9 ms z bliska i 13,9 ms z drogi, a bez nich 15,7 i 14,0 ms, bo przyczepa zasłania gęste krzaki.

## Ekran tytułowy i menu główne

Gra startuje od `godot/ui/title/title.tscn`. Tłem jest malowany ekran tytułowy (`textures/title_source.webp`). Skrypt `title_screen.py` (Python Blendera) zamalowuje w nim wtopione menu i napis „PRESS ANY KEY”, zapisuje `godot/ui/title/title_bg.png` i maluje czerwoną smugę pędzla `title_stroke.png` pod wybraną pozycją. Najpierw pulsuje „Naciśnij dowolny klawisz”, a w tle wątek wczytuje `main.tscn`. Dowolny klawisz albo klik pokazuje menu po prawej: Nowa gra, Wczytaj grę (ostatni zapis, z dniem i godziną pod spodem; wyszarzone, gdy nie ma zapisu), Ustawienia (ten sam panel co Esc w grze, `controls_menu.gd` z `standalone = true`), Autorzy (tekst z `godot/ui/title/credits.txt`) i Wyjście. Nowa gra i Wczytaj grę pokazują „Wczytywanie…” na tym samym obrazie, zanim `main.gd` zbuduje ulicę (około 6 s). W grze menu Esc ma przycisk „Menu główne”, który wraca od razu do menu, bez „Naciśnij dowolny klawisz”. Uruchomienia z `--shots` pomijają ekran tytułowy.

## Piątek: drobne na bilet

Gra zaczyna się w autobusie (`godot/story/arrival.gd`). Bohater śpi z głową przy szybie i nie zna tej wsi. Budzi go kierowca („Mościska! Wysiada ktoś?”): „Mościska?! O kurwa, tak szybko? Muszę wysiadać!”. Dopiero na poboczu czyta w telefonie, że miał jechać do Mościsk pod Warszawą. Głos kierowcy jest wmiksowany w `autobus.wav` (od 1,6 do 3,75 s), dlatego chwile w `LINES` i w `eyes()` trzymają się tego pliku. Powieki to ten sam efekt co przy środowym kacu (`set_hangover()`). Kwestia bohatera została zmieniona i nagrana na nowo 2026-12-25, jedno ujęcie pod obiema nazwami `arrival_1_1` i `arrival_1_2`.

Przed imprezą u Jacka gracz ma kilka drobnych zadań (`godot/story/errands.gd`, dodane 2026-12-23). Etapy idą po kolei, a zegar w napisie zadania przeskakuje od 18:35 do 19:40:

1. Sklep. Halinka rozmieni stówę za dostarczenie twarogu i fajek. Autobus staje tylko Jackowi.
2. Młody dostaje twaróg i każe liczyć powtórzenia. E działa tylko wtedy, gdy szpadel jest u góry. Po „Cztery” ktoś zza żywopłotu mówi „Pięć”.
3. Krzychu zatrzymuje gracza przy podjeździe i zabiera fajki na cło. Oddaje je za klucze z rowu za pomnikiem Grzegorza. W trawie są trzy miejsca. Zawsze trafia się najpierw kapsel, potem łyżka, na końcu klucze.
4. Ewonka odbiera fajki, płaci drobnymi i wysyła do galerii. Po drodze Marian pyta przez okno kuchni o masło (nieobowiązkowe, czeka 45 s).
5. Galeria. Jacek śpiewa tam od początku piątku. Po rozmowie z Ewonką jego śpiew niesie się na 260 m. Zadaje trzy pytania z tabliczek 03, 04 i 05. Zła odpowiedź kończy rozmowę i to samo pytanie wraca.
6. Księga gości przy drzwiach (`_guest_book()` w `gallery.gd`). Jej zamknięcie uruchamia komiks (`melina.gd`).

Teksty i nazwy nagrań są w `godot/story/friday.json`. Kwestia bez nagrania pokazuje się jako sam napis. Nowe nagrania mają przedrostek `zad_`: 44 kwestie z ElevenLabs, każda w jednym podejściu (2026-12-23 i 24). Głosy, wskazówki i numery nagrań zapisuje `godot/story/friday_voices.json`, a pliki pobiera `sound_design/fetch_friday.py`. Model często mówi pierwsze słowa dwa razy (wcześniej wzięto to za odczytaną wskazówkę), dlatego w ośmiu plikach skrypt odcina początek. Nietknięte kopie są w `out/friday_raw/`.

Pierwszą wersję kwestii Stasia, o kiełbasie powieszonej na sznurku, zablokował filtr treści ElevenLabs. W grze jest wersja ze smyczą (`zad_smycz.mp3`). `check_opening.gd` sprawdza, czy każda kwestia piątku ma nagranie.

W piątek Krzychu i Stasiu stoją przy podjeździe (bez spacerów do Ewonki i do Grabówna), Ewonka nie wchodzi do domu, a do galerii nikt nie przychodzi. Rozmowę podmienia meta `dialogue_override` na węźle postaci. Jej klucz `done` to funkcja wołana z ostatnim węzłem rozmowy. Sygnał `lady_cue` („enter” przy wejściu do galerii, „book” po księdze) czeka na panią z dozoru i na razie nic go nie słucha.

Test: `Godot_console --headless --path godot --fixed-fps 30 --script ../check_opening.gd -- --skip-bus --skip-comic --fog-time=1 --night-time=10`. Z `--capture-friday` i bez `--headless` zapisuje zrzuty `out/zad_*.png`.

## Środa: klątwa Krzycha

Po komiksie gracz budzi się na przystanku we mgle i ma pięć zadań bez zegara, od telefonu do pierwszej nocy (`godot/story/first_fog.gd`, węzeł `FirstFog` pod `Outbreak`, dodane 2026-12-24). Zastąpiły śledztwo u Ewonki i napis na ręce.

1. **Telefon.** Po 17 s od przebudzenia brzęczy i świeci pod ławką. Na nagraniu z wtorku, 23:59, ktoś rozlewa ostatnią flaszkę, a Krzychu przeklina wieś. Nagranie urywa się na „Dopóki ten, co rozlał…” i bateria zdycha.
2. **Ucieczka.** W którąkolwiek stronę gracz pójdzie, na skraju wsi mgła oddaje go na przystanek.
3. **Krzychu** stoi ze Stasiem na wjeździe, wszystkiego się wypiera i chce to usłyszeć.
4. **Prąd.** Gniazdko w sklepie kosztuje 1 zł, a kartka Halinki oddaje telefon tylko przy zakupie znicza (4 zł). To razem pięć butelek. Ładowanie trwa 60 s (`CHARGE_TIME`). Kto wyda pieniądze na co innego, znajdzie nowe butelki (`_keep_bottles()`), więc nie da się utknąć.
5. **Dowód.** Krzychu słyszy siebie, powtarza klątwę na głos i zaczyna wyć syrena. Zaraz zapada noc pierwsza, a po niej zaczyna się czwartek (niżej).

- Teksty i nazwy nagrań są w `godot/story/fog.json`. Myśli bohatera to `characters/player/voice/sr_<nazwa>.mp3`.
- Taśma w telefonie: z `telefon.wav` gra pierwsze 5,3 s (`CUT` w `phone.gd`), potem cała klątwa z `klatwa.wav` (13,9 s). Krzychu słyszy ostatnie 9,2 s (`klatwa_koniec.wav`) z głośnika telefonu. Oba pliki robi `sound_design/tasma.py` z ujęcia `sr_tasma`.
- W środę we wsi są tylko Krzychu, Stasiu i Ewonka, która siedzi na schodach ze zwykłą rozmową i do fabuły nie jest potrzebna. Braci ustawia `keep_at()` w `krzychu.gd` i `keep_beside()` w `stasiu.gd`, tak samo jak w piątek.
- Gniazdko dokłada do kartki `more_on_note` w `gear.gd`.
- Linijka bohatera (`godot/ui/caption.gd`) staje nad słowami sąsiada, gdy oba napisy są naraz na ekranie. Dymki sąsiadów są w grupie `remark`.
- Nieużywane zostały: `characters/ewonka/dialogue_opening.json` z nagraniami i nagrania myśli o napisie na ręce.

Test: `Godot_console --headless --path godot --fixed-fps 30 --script ../check_opening.gd -- --no-intro --night-time=10` (sama środa, pierwsza noc i czwartkowy świt). Z `--capture` i bez `--headless` zapisuje `out/mgla_*.png`.

## Czwartek do niedzieli: trzy warunki

Klątwę zdejmuje ta sama flaszka, ta sama ekipa i winny, który się przyzna (`godot/story/days.gd`, węzeł tworzy `outbreak.gd` po klątwie w środę, dodane 2026-12-24). Dzień nie ma zegara i trwa, aż gracz zrobi swoje. Wtedy Krzychu chlapie nową zwrotkę, `curse()` włącza syrenę, mgła trwa 120 s (`CURSE_FOG`) i w nocy przychodzi to, co powiedział.

| Dzień | Co robi gracz | Co mówi Krzychu | Noc |
|---|---|---|---|
| Czwartek | Rozmawia ze Stasiem pod wiatą, kupuje u Halinki „Mgłę z Mościsk” za 5 zł, zanosi ją Krzychowi | „Żeby was robactwo oblazło!” | 2: stonogi |
| Piątek | Zwołuje Stasia, Jacka i Młodego do stołu przed płotem Jacka i pyta, kto rozlał | „To niech was bocian za łeb weźmie!” | 3: bociany. Trzeba zgasić latarkę i podejść do Mikusia, wtedy mówi „Ty.” |
| Sobota | Przyznaje się Krzychowi | „Niech wam w końcu wszystko wyjdzie!” | 4: wszystko naraz, przy stole do 23:59 |
| Niedziela | Wsiada do autobusu | „Do Chin, kurwa!” | brak, koniec gry |

- **Teksty** i nazwy nagrań są w `days.json`. Syrena czeka, aż Krzychu wykrzyczy klątwę do końca (`finished()` w `dialogue_box.gd`).
- **Pieniądze:** kto wyda je na co innego, znajdzie nowe butelki przy sklepie i przy wiacie.
- **Zbieranie ekipy:** kto się zgodzi, pojawia się przy stole dopiero wtedy, gdy gracz nie patrzy (`_gather()`).
- **Ostatnia noc:** gracz stawia flaszkę na stole (`table.gd`) i przez 180 s (`HOLD`) trzyma się go na 9 m (`RING`). Dalej zegar stoi. Młody co 14 s wali szpadlem pająka, który podejdzie na 3 m. Po GAME OVER gracz zaczyna tę noc przy stole.
- **23:59:** `midnight()` czeka na koniec trwającego ataku, zatrzymuje potwory i gasi latarkę. Po przyznaniu się i odwołaniu klątwy potwory idą do nieba.
- **Finał** (`finale.gd`): tablica autobusu zmienia się z WARSZAWA na PEKIN, potem napis KONIEC z liczbą zabitych pająków. Spacja przewija przejazd, Enter zaczyna grę od nowa.
- **Aureola Krzycha** przy stole jest przygaszona (`glory` w `krzychu.gd`), bo z bliska prześwietlała cały stół. Rośnie przy odwoływaniu klątwy.
- **E przy kilku osobach naraz** trafia do tej, na którą gracz patrzy najbardziej (`godot/characters/looked_at.gd`).
- **Mieszkańcy:** `post()` stawia Stasia, Jacka i Młodego w wyznaczonym miejscu, a meta `no_talk` ucisza ich i chowa podpis nad głową.

### Nagrania od środy do niedzieli

85 kwestii z ElevenLabs (`eleven_v4`), każda w jednym podejściu, 2026-12-25. Kto, z jakim nastrojem i do jakiego pliku mówi, jest w `sound_design/kwestie_dni.py`, a spis ujęć w `godot/story/days_voices.json`. Głosy i wskazówki postaci są te same co wcześniej. Nowy jest tylko kierowca („Maks”), jeszcze nieoceniony przez użytkownika.

- **Pobieranie:** `python sound_design/fetch_dni.py <status.json> …`, potem import w Godocie. Nietknięte kopie są w `out/dni_raw/`. Bez plików ze statusem skrypt zostawia ujęcia, które już są w grze.
- **Początki:** w kilkunastu ujęciach model mówi pierwsze słowa dwa razy albo Stasiu najpierw mlaska. `CUTS` w `fetch_dni.py` mówi, gdzie zaczyna się właściwa kwestia. Miejsca wzięto ze spektrogramów, bo znaczniki czasu z ElevenLabs myliły się nawet o 0,6 s i ucięłyby „No stał za…”.
- **Taśma:** w ujęciu `sr_tasma` klątwa pada w całości, a potem jeszcze raz od „I nikt stąd”. `tasma.py` wycina pierwsze zakończenie i nadaje brzmienie dyktafonu.
- **Szepty:** siedem najcichszych plików podgłośniono o 3–7,5 dB (`LOUDER`), bez ponownego kodowania.
- **Kto mówi:** w rozmowie kilku osób każdy mówi ze swojego miejsca (`mouths` w `dialogue_box.gd`), tak samo w napisach na dole ekranu (trzeci argument `say()` w `caption.gd`).
- Bez nagrań zostały celowo: nazwy dni, cele, kartki Halinki i napis na początku czwartej nocy. „Do Chin, kurwa!” w finale to stare nagranie Krzycha.

`check_days.gd` pilnuje w każdej klatce, czy widoczna kwestia fabuły gra swoje nagranie, i wypisuje, od kogo dochodzi. Część `words` sprawdza komplet plików.

Test: `Godot_console --headless --fixed-fps 60 --path godot --script ../check_days.gd -- --no-intro --part=words` (oraz `thursday`, `friday`, `witness`, `saturday`, `last`, `sunday`, `ride`, `again`, wszystkie naraz; `cost` w oknie, osobno). Z `--capture` i bez `--headless` zapisuje `out/dni_*.png`. Flagi zaczynającej się od `--shots` nie wolno tu użyć, bo wyłącza historię.

Trudność ostatniej nocy mierzy `check_last_night.gd`, prosty bot przy stole, który widzi wszystko w promieniu 7 m. Człowiek będzie trafiany częściej. Wyniki z 2026-12-24:

| Bot | Wynik |
|---|---|
| Tylko stoi | GAME OVER po 68–91 s (4 przebiegi) |
| Broni się, reakcja 0,8 s | Wytrzymał 180 s, trafiony 0–1 raz (3 przebiegi) |
| Broni się, reakcja 0,4 s | Wytrzymał 180 s, trafiony 0–1 raz (2 przebiegi) |

Klatka w 2560×1440 na RTX 3070 w miejscu stołu (jeden pomiar, 2026-12-24): w dzień 13,0 ms bez stołu i 15,3 ms z całą ekipą (95 % klatek poniżej 16,3 ms), w nocy czwartej 11,8 i 11,3 ms.

## Zapis gry

Gra zapisuje się sama w środę po komiksie, gdy bohater budzi się na przystanku, a potem o każdym świcie: w czwartek, piątek, sobotę i niedzielę (`godot/story/save.gd`, dodane 2026-12-25). W rogu pojawia się wtedy „Gra zapisana”, w środę dopiero po 11 s (`UPRIGHT` w `outbreak.gd`), gdy bohater wstanie. Zapis jest jeden i następny go nadpisuje, także w nowej grze. Piątkowy prolog nie ma zapisu.

- **Plik:** `zapis.json` w folderze `user://`, czyli `%APPDATA%\Godot\app_userdata\Ulica - dom z Blendera\`. Nazwa folderu to nazwa projektu; po jej zmianie gra nie znajdzie starego zapisu.
- **Co pamięta:** dzień, miejsce i kierunek patrzenia, reklamówkę, czy Mikuś powiedział „Ty.”, licznik zabitych pająków, liczbę powrotów na przystanek i to, co bohater już wymamrotał o wsi. Reszta wsi i tak zaczyna każdy dzień od nowa.
- **Wczytanie:** `_give_back()` w `outbreak.gd` oddaje rzeczy i telefon z nagraniem. Świt odtwarza `_resume()`, które stawia gracza na miejscu i woła ten sam `dawn()` co zwykle. Środa (`day` równe −1) idzie zwykłą drogą od przebudzenia, z pięcioma zadaniami od początku. Kto o świcie latał (F), budzi się przy ławce na przystanku.
- **Bezpieczeństwo:** nowy plik najpierw powstaje obok i jest czytany kontrolnie, dopiero potem zastępuje stary. Uszkodzony plik albo inna wersja (`VERSION`) liczą się jak brak zapisu. Po zmianie zawartości zapisu trzeba podnieść `VERSION`.
- **Testy nie ruszają zapisu gracza:** gra uruchomiona przez `--script` zapisuje tylko wtedy, gdy test poda własną nazwę w `Save.file`.

Test: `Godot_console --headless --fixed-fps 60 --path godot --script ../check_save.gd -- --no-intro --part=file` (oraz `dawn`, `wednesday`, `thursday`, `friday`, `saturday`, `sunday`, wszystkie naraz). Części z dniami porównują wieś po zwykłym początku dnia z tą samą wsią wczytaną z menu. Z `--loaded` `check_days.gd` rozgrywa każdy dzień z wczytanej gry, a `check_opening.gd -- --no-intro --loaded --night-time=10` środę. Zapis po prawdziwym komiksie sprawdza `check_opening.gd` bez `--no-intro`. Z `--capture` i bez `--headless` `check_save.gd` zapisuje `out/zapis_*.png`.

## Reklamówka

Tab wysypuje reklamówkę na ceratę i zatrzymuje grę (`godot/ui/bag/bag.gd`, węzeł `Bag` pod graczem, dodane 2026-12-24). Strzałki, WASD albo kółko myszy wybierają rzecz, E albo klik jej używa, Tab albo Esc chowa wszystko. Reklamówka nie otwiera się w autobusie, w czasie rozmowy i gdy gracz leży. Zanim Halinka spakuje do niej twaróg i fajki, Tab pokazuje puste kieszenie.

- Zawartość to nadal lista nazw `player.inventory`. Skrypty dodają i usuwają nazwy jak dotąd, a każdą zmianę widać przez 5 s po prawej stronie ekranu („+ Łyżka z rowu”).
- Ta sama nazwa dodana kilka razy leży raz, z liczbą („×2”). Na ceracie mieści się 8 rzeczy, reszta jest na następnej. Limitu nie ma.
- Nowa rzecz potrzebuje wpisu w `godot/story/items.json` (`text` to opis, `use` to odpowiedź bohatera na E) i modelu w `godot/story/items.gd`. Bez nich jest paczką obwiązaną sznurkiem.
- Rzecz, która naprawdę coś robi, dostaje funkcję: `player.bag.actions["Nazwa"] = funkcja`. Reklamówka najpierw się zamyka. Jeśli rzecz nie działa zawsze, `player.bag.conditions["Nazwa"]` mówi, czy działa teraz; gdy nie, bohater odpowiada tekstem z `use`. Funkcje mają naładowany telefon (odtwarza nagranie; „Zdechły telefon” tylko odpowiada tekstem) i ekwipunek na noc (niżej).
- Kapsle i łyżka z rowu zostają teraz w reklamówce. Zastosowania jeszcze nie mają.

Nadruk, zagniecenia, ceratę i szelest robi `py make_bag.py` (Pillow i numpy). Stół ma własny świat 3D, więc mgła i noc go nie dotyczą. Rzeczy rysują się raz przy starcie gry, bo inaczej pierwsze otwarcie trwało 111 ms. Obraz zamkniętej reklamówki ma 64×64 piksele, bo pełny trzymał w 1440p 380 MB pamięci karty.

Test: `Godot_console --path godot --script ../check_bag.gd -- --shots= --no-story`. W oknie mierzy też czas otwarcia i zapisuje `out/godot/bag_*.png`, z `--headless` sprawdza samą logikę.

### Ekwipunek na noc

W dzień zbiera się butelki, w sklepie zamienia je na zakupy, a w nocy zakupy pomagają przeżyć (`godot/story/gear.gd`, węzeł `Gear`, dodane 2026-12-24).

| Rzecz | Skąd | Co robi |
|---|---|---|
| Butelka zwrotna | 10 naraz, losowo w 17 miejscach od garaży i sklepu po galerię | 1 zł kaucji w sklepie |
| Woda po ogórkach | schody pod nr 21 (Ewonka) albo sklep, 3 zł | zdejmuje 25 % obłąkania; przy zerowym pasku szkoda jej marnować |
| Znicz | sklep, 4 zł | 60 s światła o promieniu 4,5 m, w ostatnich 10 s przygasa |
| Słoik majonezu | schody pod nr 21 (Marysia) albo sklep, 5 zł | rzut przed siebie, około 9 m; do 3 łowców z promienia 22 m je przez 12 s |

- Butelki i oba słoiki ze schodów wracają o świcie, po przebudzeniu w środę i po GAME OVER. Nowa butelka nie pojawia się bliżej niż 12 m od gracza.
- Handel: odpowiedzi „Butelki przyniosłem.” i „Kupię coś na noc.” w `halinka/dialogue.json`. Kiedy Halinki nie ma za ladą (środa), leży tam jej kartka z tym samym handlem (`godot/story/kartka.json`), więc zakupy da się zrobić przed pierwszą nocą. W piątek Halinka ma rozmowę fabularną i butelek nie bierze.
- Odpowiedź w rozmowie może mieć `do` zamiast `next`: funkcja o tej nazwie z `data["deeds"]` coś robi i zwraca następny węzeł (`dialogue_box.gd`).
- Znicz (`candle.gd`): żaden pająk nie wchodzi w światło ani nie atakuje gracza, który w nim stoi. Kto był w środku przy zapalaniu, ucieka, a łowcy stają na skraju i patrzą. Zaczętego skoku znicz nie przerywa. Stonoga (`centipede.gd`) też nie zaatakuje nikogo, kto stoi w świetle, ale samo światło jej nie odgania.
- Majonez (`bait.gd`): łowcy zostawiają pościg i jedzą (stan `feast` w `spider.gd`), a przez 12 s od rzutu nikt nowy nie zaczyna pościgu. Jedzącego można zdzielić sztachetą. Pająki w kryjówkach nie reagują.
- GAME OVER oddaje to, co gracz miał o zmroku.
- Halinka mówi nowe kwestie (`kaucja`, `bez_butelek`, `kup_*`) głosem „Pola” z ElevenLabs, po jednym ujęciu (2026-12-24, spis w `godot/story/gear_voices.json`, pobiera je `sound_design/fetch_friday.py`). Kiedy bohater używa ogórków, znicza albo majonezu, mówi `said` z `items.json` swoim głosem (`voice` to nazwa pliku w `characters/player/voice`). Brzęk szkła (`brzek.wav`) robi `make_bag.py`.

Test: `Godot_console --path godot --script ../check_gear.gd -- --shots= --no-story`, połówki `--half=day` i `--half=night` mogą iść równolegle. W oknie zapisuje `out/godot/gear_*.png`.

## Lemiesz Mościska na boisku

Drużyna, która wygrała jeden mecz w karierze, pozuje do zdjęcia przy bramce na wschodnim końcu boiska (`godot/characters/lemiesz/lemiesz.gd`, węzeł `Lemiesz`, dodane 2026-12-24). Z naszymi sąsiadami klub nie ma nic wspólnego i żaden z nich o nim nie mówi.

- **Ekipa:** sześciu stoi w objęciach, dwóch leży z przodu przy piłce. Mrugają i oddychają, a głowy odwracają do gracza bliżej niż 7,5 m (`NOTICE`), z daleka patrzą w telefon przyklejony taśmą do kija.
- **Dwie wersje:** pierwsza (2026-12-24, 11:54) miała ośmiu wymyślonych, dorosłych facetów w zielono-żółtych strojach z numerami i ksywkami. Leży w `out/lemiesz/` (`build_before.py`, `before.glb`, `before.png`), a ten folder jest poza gitem. W grze jest druga (12:37): stroje według klubowego zdjęcia i twarze rzutowane na modele z `textures/lemiesz_team.png` (`PORTRAITS`, `portrait()` w `build_lemiesz.py`), czyli prawdziwi ludzie.
- **Pan Awokado** (trzeci od lewej, `godot/characters/awokado/awokado.gd`) ma twarz z `portret.png`, podpis i rozmowę pod [E], bez nagrań. Po nocy zaczyna od „Nic nie pamiętam, ale mam zakwasy…”. Reszta nic nie mówi. We mgle i w nocy chodzi po wsi, patrz niżej.
- **Kiedy:** tylko w dzień. We mgle i nocą nikogo tam nie ma, razem z kolizją. Baner, tablica i siatka zostają.
- **Baner** wisi na siatce od strony drogi (x 236,9–243,1), **tablica wyników** na dotąd pustej tablicy przy wejściu, niebieska siatka na bramce przy x = 254. Liczby na tablicy i hasła są wymyślone, poza jednym wygranym meczem.
- **Grafiki** robi `make_lemiesz.py` (PIL, numpy): `baner.png`, `tablica.png`, `stroje.png` (przody i tyły ośmiu koszulek), `siatka.png`, `pilka.png`, `ziarno.png`. Herb od użytkownika leży w `textures/lemiesz_herb.webp`.
- **Model** robi `build_lemiesz.py` (Blender, `blender -b --factory-startup -P build_lemiesz.py`, około minuty; `-- 0,3` buduje tylko tych graczy do `out/lemiesz/`). Lista `TEAM` opisuje wzrost, brzuch, włosy i minę każdego. Kolor, błoto, szorstkość i lamówki są w wierzchołkach, a `ekipa.gdshader` je czyta (opis na górze obu plików). `ekipa.glb` ma w imporcie włączone LOD-y i wyłączone styczne.
- Kolor z wierzchołka trzeba w shaderze obciąć do zera przed `pow()`: przy MSAA na krawędzi trójkąta wychodzi ujemny, daje NaN, a poświata robi z niego białą kulę.

Testy: `check_lemiesz.gd` (bez okna) i `check_lemiesz_perf.gd` (czas klatki z ekipą i bez niej). Mediana klatki w 2560×1440 na RTX 3070 (2026-12-24): z 3 m 10,1 ms z ekipą i 9,7 ms bez niej, z 9 m 9,2 ms z ekipą i 8,9 ms bez niej, od wejścia na boisko 9,7 ms z ekipą i 9,6 ms bez niej.

### Pan Awokado we mgle i w nocy

Dodane 2026-12-24. Osobna postać (`godot/characters/awokado/patrol.gd`, węzeł `AwokadoPatrol`, model `patrol.glb` z `build_awokado.py`): bluza z kapturem po wuju Młodym, dres i kij od telefonu drużyny. Twarz jest wymyślona, nie pochodzi ze zdjęcia. Głos: ElevenLabs „Thomas Martin”, `eleven_v4`, 23 kwestie po jednym ujęciu w `godot/characters/awokado/voice/` (teksty w `awokado.gd`, `fog.json` i `lines.json`, lista w `voice.json`, pobieranie: `sound_design/fetch_awokado.py`). Młody mówi o nim nowe `awokado` w rozmowie o sąsiadach (`mlody/voice/day_awokado_1.mp3`).

- W dzień go nie ma. W rozdziałach przed `FREE` (autobus, piątek, środa) też nie.
- Pojawia się poza wzrokiem gracza, 18–40 m od niego. Chodzi po siatce nawigacji pająków.
- Mgła: spaceruje 6–22 m od gracza i rozmawia pod [E] (`fog.json`). Zapadnięcie nocy zamyka rozmowę.
- Noc: 8 s po zmroku zaczyna bić łowców (`spiders.club`), po jednym, z 14 s przerwy po każdym trafieniu. Najpierw bierze tego, który goni gracza (do 30 m od siebie), potem innych do 14 m. Jego trafienia nie wchodzą na licznik gracza, a pająki go nie zaczepiają.
- Krzyki (`lines.json`): „Plecy!”, gdy łowca zachodzi gracza od tyłu, ostrzeżenie po 4,5 s stania, po ugryzieniu, po trafieniu i w ostatniej minucie nocy.
- Zmierzone bez okna, 4 minuty nocy z graczem idącym przed siebie i wyzerowanym obłąkaniem: 11 zabitych pająków i 10 ugryzień gracza. Cztery ugryzienia to GAME OVER, więc noc dalej jest groźna.
- Klatka w 2560×1440 (mediana z nim / bez niego): mgła 11,2 / 10,8 ms, noc 12,6 / 12,5 ms.

Testy: `check_patrol.gd` (`-- --shots= --no-story`, cała noc z `--part=night4`), `check_patrol_story.gd` (prawdziwy cykl, `-- --siren=1 --fog-time=8 --night-time=75`), `check_patrol_perf.gd` (w oknie), rozmowy w `check_lemiesz.gd`.

## Co bohater mruczy o wsi

Dwadzieścia uwag gracza do samego siebie (`godot/story/thoughts.gd`, węzeł `Thoughts`, teksty w `thoughts.json`, dodane 2026-12-24). Każda pada raz na grę, gdy gracz podejdzie i patrzy na rzecz przez chwilę.

- **Miejsca** (`PLACES`): pomnik, papuzi bliźniak, rura, skrzynki, tablica Lemiesza, murawa, galeria, a w sklepie kartka, wina i kalendarz. Do tego trzeci miniony hydrant i trzy dzieła z tą samą gębą w galerii.
- **Ludzie:** po tym, jak Krzychu wyśle go do Chin albo Stasiu zapyta, czyj jest, przy śpiewającym Jacku, Marianie z grabiami, Młodym ze szpadlem i za trzecim razem, gdy Marysia mija go ze słoikiem.
- **Noc:** pierwszy pająk i ptak na dachu. Reszta tylko w dzień.
- Milczy, gdy ktoś mówi bliżej niż 14 m, gdy otwarte jest okno albo rozmowa, gdy fabuła coś z nim robi i przez 18 s po poprzedniej uwadze (`GAP`). Rozmowa rozpoczęta w trakcie uwagi ją ucina.
- Nagrania to `godot/characters/player/voice/wies_<nazwa>.mp3`, po jednym ujęciu, ściągane przez `sound_design/fetch_friday.py`.

Test: `check_thoughts.gd`, części `--part=places`, `people` i `night` mogą iść równolegle.

## Cykl gry: dzień, mgła, noc przetrwania

Normalna gra (`godot/story/outbreak.gd`) zaczyna się w autobusie, potem są piątek, komiks i środa (wyżej). Klątwa w środę uruchamia syrenę i pierwszą noc. Od czwartku syrenę włącza kolejna klątwa, a nie zegar (rozdział „Czwartek do niedzieli”), i po czwartej nocy gra się kończy. Same przejścia wyglądają tak:

1. Dzień trwa, aż padnie klątwa. Wtedy z oddali wyje syrena przeciwlotnicza (`godot/audio/siren.wav`, syntetyzowana skryptem `sound_design/siren.py`: trzy elektromechaniczne syreny w różnej odległości, każda z dwoma wirnikami na jednym wale (akord 6:5) i obracającą się głowicą; 5 s rozkręcenia od niskiego trzepotu, 15 s wycia po sinusoidzie 205–420 Hz z okresem 7,5 s, 8 s opadającego jęku po wyłączeniu silnika, echo od pagórków; 36 s; opis w `siren.json`). 3 s po jej początku dzień w ciągu 20 s przechodzi w tryb Silent Hill (`blend_to_fog` w `fog_town.gd`): mgła gęstnieje i zakrywa niebo, światło i kolory gasną, ulica mokre, zaczyna padać popiół, wchodzi ziarno i winieta.
2. Mgła trwa w środę losowo 1–3 minuty, od czwartku 2 minuty. Potem znów syrena, a 3 s później światło umiera: latarka się zacina, ekran przez 3,5 s zapada w czerń i robi się noc. Na środku ekranu pojawia się napis tej nocy (`NIGHT_NOTES`), pierwszej „Przetrwaj do świtu. Nie stój w miejscu.”
3. Noc to tryb przetrwania na 4 minuty. W prawym górnym rogu zegar „DO ŚWITU 3:59” odlicza czas. Cztery ataki pająków zapełniają pasek obłąkania i kończą się GAME OVER; Enter zaczyna tę samą noc od nowa od 4:00.
4. Świt: ekran gaśnie, wraca dzień, pasek obłąkania się czyści, pojawia się napis nowego dnia i zaczyna się następny dzień historii.

### Cztery noce

Każda noc jest trudniejsza (`NIGHTS` w `spiders.gd`, dodane 2026-12-24). Po czwartej wszystkie następne są takie jak czwarta.

| Noc | Pająki w kryjówkach | Łowcy | Stonogi | Bociany | Spokój po ataku | Spokój przed nowym pościgiem |
|---|---|---|---|---|---|---|
| 1 | 4 | 8 | 0 | 0 | 5 s | 12 s |
| 2 | 6 | 12 | 3 | 0 | 4,5 s | 10 s |
| 3 | 10 | 16 | 3 | 3 | 4 s | 8 s |
| 4 | 10 | 16 | 3 | 3 | 3,5 s | 6 s |

- Numer nocy to `spiders.night`. Historia zaczyna od 1 i dodaje 1 o świcie. Bez historii (`--no-story`) jest od razu noc 4.
- Do prób: lista „noc 1–4” obok „Noc (debug)” w menu Esc albo `-- --night-level=N`.
- Mediana klatki w 2560×1440: noc pierwsza 10,8–12,7 ms, czwarta 12,4–12,6 ms (95 % klatek poniżej 13,8 i 15,7 ms). Przejście w noc zatrzymuje grę na 1,0–1,4 s, w historii pod czarnym ekranem.

Test: `Godot_console --headless --fixed-fps 60 --path godot --script ../check_nights.gd -- --no-story --where=who` (oraz `rounds`, `storks`, `again`, wszystkie naraz; `cost` w oknie, osobno).

Czas liczy się tylko wtedy, gdy gra nie stoi. N i T dalej przełączają wygląd ręcznie, a cykl idzie dalej od tego wyglądu z nowym czasem. Uruchomienia z `--shots`, `--dark`, `--night` albo `--no-story` pomijają cykl (`--night` daje noc z pająkami bez zegara). Do testów: `-- --siren=5` (pierwsza syrena po 5 s), `--fog-time=10` (długość mgły), `--night-time=30` (długość nocy).

## Model pająków

Pająki buduje `build_spider.py` (od 2026-12-24, wcześniej były to części z `nocturne.glb`). Każdą część buduje się osobno, mogą iść równolegle, każda trwa kilka sekund:

`blender -b --factory-startup -P build_spider.py -- --part=body` (oraz `head0`, `head1`, `head2`, `textures`), potem `Godot --headless --path godot --import`.

- Są trzy głowy, losowane dla każdego pająka przy starcie (`variant` w `spider.gd`): 0 wdowa z mokrymi włosami i rozdartymi policzkami, 1 bez nosa, z gronami pajęczych oczu i żuchwą otwieraną na boki, 2 uśmiechnięta, bez powiek, z kilkoma źrenicami w oku.
- Głowy wyrzeźbione są z otwartymi ustami, a zamyka je `skin.gdshader`. Liczby `JAW` w `build_spider.py` i `spider_model.gd` muszą być takie same.
- Przy otwieraniu ust wysuwają się kły (`_jaw`). Zamiast nogogłaszczek są ludzkie ręce (`palps`). Na odwłoku odciska się od środka twarz i dłonie.
- Oczy (`eye.gdshader`) śledzą kamerę i odbijają światło latarki, więc z daleka widać najpierw świecące punkty.
- Włosy to paski z `hairs.png` (`hair.gdshader`). Bliżej niż 6 m rysowana jest pełna sierść, dalej rzadka (`HAIR_NEAR` w `spider_model.gd`).
- Projekt domyślnie wyłącza poziomy szczegółów przy imporcie. Pliki `body.glb` i `head_*.glb` mają w `.import` włączone `meshes/generate_lods`; bez tego jeden pająk to około 2,3 mln trójkątów na klatkę zamiast 0,4 mln.
- Koszt w 2560×1440 (`check_spider.gd --where=cost`, 2026-12-24): jeden pająk z 2,2 m 0,7 ms GPU, cztery 2 ms (95. percentyl klatki 16,0 ms).

Test: `Godot_console --path godot --script ../check_spider.gd -- --no-story --where=studio` (także `game` i `cost`; `cost` puszczać osobno). Zdjęcia trafiają do `out/spider`.

## Stonoga

Od 2026-12-24 nowa: zawsze gdzieś jest, chodzi powoli, atakuje szybko i da się ją zabić. Model buduje `build_centipede.py` narzędziami z `build_spider.py`, części mogą iść równolegle:

`blender -b --factory-startup -P build_centipede.py -- --part=body` (oraz `limbs`, `head`), potem `Godot --headless --path godot --import`.

- Około 3,2 m długości z rękami z tyłu (`SIZE` 1,4 względem modelu): 17 segmentów i 34 nogi, które są palcami z paznokciami. Z oczodołów wyrastają czułki, z ust wyłażą cudze palce. Segmenty są trzech rodzajów (`KINDS` w `godot/characters/centipede.gd`): zwykły z kręgami, gniazdo oczu i larw, grzbiet rozcięty w usta z zębami.
- Od drugiej nocy są trzy (`Centipede`, `Centipede2`, `Centipede3`), każda chodzi w kółko po swoim rewirze (`ROUNDS`): uliczka przy płocie Jacka z drogą i wjazdem naprzeciwko; podwórze Krzycha, droga i przystanek; sklep i zakręt przy pompie. Kółka mają 97, 96 i 103 m i dzieli je co najmniej 36 m. Przy 0,55 m/s jedno trwa około 3 minut. O zmroku i po GAME OVER zaczyna w najdalszym od gracza punkcie kółka.
- **Ostrzeżenie:** gdy ktoś podejdzie na 4,2 m do głowy albo 1,2 m do ciała, staje dęba (twarz około 1,2 m nad ziemią) i grzechocze przez 1,3 s (`WARN`). Kto w tym czasie odejdzie na 6,5 m, ma spokój.
- **Atak:** szarża 4,9 m/s (gracz biega 4,5), najwyżej 6 s i 12 m od rewiru. Wbiega po graczu spiralą, zatrzymuje twarz przed jego oczami, cofa się i gryzie: 25 % obłąkania, gracz leży, latarka gaśnie. Potem spada na ziemię wokół niego, wraca na rewir i przez 14 s nikogo nie zaczepia.
- Atak idzie przez `spiders.gd` tak jak ataki pająków: naraz atakuje jeden potwór, nie w świetle znicza i nie zaraz po innym ataku. Gdy nie może zaatakować, tylko stoi i grzechocze.
- **Śmierć:** pięć ciosów sztachetą (`HITS`). Każdy odrywa dwie lub trzy nogi, a co najmniej co 2 s cios zatrzymuje ją na 0,85 s. Owiniętej wokół gracza nie da się uderzyć. Zabita miota się, zwija na boku i leży do końca nocy; nad licznikiem pająków pojawia się „STONOGA ZABITA”. Następnej nocy i po GAME OVER jest znowu cała. Pan Awokado jej nie bije.
- Na rewirze ciało leży na linii `loop`, a poza nim na linii `route`, którą układa sobie sama i której punkty wiedzą, gdzie jest góra (dzięki temu się wspina). Stopa stojąca na ziemi się nie ślizga. Za stonogą zostaje mokry ślad, który schnie 42 s.
- Liczby `MAW` i `JAW3` w `build_centipede.py` muszą być takie same jak `OPENS` w `godot/characters/centipede/centipede_model.gd`. Pliki `.glb` mają w `.import` włączone `meshes/generate_lods`.
- Chód i grzechotanie robi `sound_design/centipede_sounds.py`; krzyki to obniżone krzyki pająków.
- Koszt w 2560×1440 (2026-12-24): z 2 m 0,7–1,3 ms GPU, skrypt 0,3 ms; w czasie ataku mediana klatki 8–9 ms.

Test: `Godot_console --path godot --script ../check_centipede.gd -- --no-story --shots= --where=studio` (także `game`, `cost`, `death`, `attack` z `--from=eyes` lub `--from=side`; `round`, `meet`, `flee` i `fight` mogą iść z `--headless --fixed-fps 60`, wszystkie naraz). Zdjęcia trafiają do `out/centipede`.

## Bocian

Od 2026-12-24 nowy: mniejszy od poprzedniego, około 2,2 m do szczytu szyi (`SIZE` 1,2 względem modelu). Model buduje `build_stork.py` narzędziami z `build_spider.py` i `build_centipede.py`, części mogą iść równolegle, wszystkie razem trwają kilkanaście sekund:

`blender -b --factory-startup -P build_stork.py -- --part=body` (oraz `legs`, `wings`, `neck`, `head`, `textures`), potem `Godot --headless --path godot --import`.

- Oskubany, brudny korpus z twarzą i dłońmi wypychającymi brzuch od środka. Skrzydła to ludzkie ręce z lotkami. Stoi na jednej nodze zakończonej dłonią, druga dłoń zwisa. Dziób wyrasta z ludzkiej twarzy i ma w środku zęby.
- Od trzeciej nocy są trzy (`Stork`, `Stork2`, `Stork3`) i nie siadają bliżej siebie niż 18 m (`APART`). W dziewięciu sprawdzonych miejscach blisko gracza czekał zwykle jeden, w trzech dwa, a w jednym żaden.
- **Czatowanie:** siada nocą na dachu blisko gracza z odwróconą głową i klekocze. Pojawia się tylko poza polem widzenia gracza. Gdy gracz podejdzie na około 9 m i nic go nie zasłania, głowa się odwraca, szyja unosi się nad okap i czeka.
- **Ostrzeżenie:** potem jednym szarpnięciem, z krzykiem, głowa zawisa 0,84 m od oczu gracza (`FACE`), oczami nad dziobem. Wisi 1,7 s (`WARN`), a pod koniec cofa się i rozwiera dziób. Kto w tym czasie ucieknie poza zasięg, schowa się pod dach lub za ścianę, stanie w świetle znicza albo uderzy sztachetą, ma spokój.
- **Atak:** dziób zamyka się na głowie gracza, szyja podnosi go do 2,3 m (`HIGH`, mniej pod okapem), potrząsa nim i po 2,5 s puszcza. 25 % obłąkania, gracz leży, latarka gaśnie. Przez następne 16 s bocian nikogo nie zaczepia.
- Atak idzie przez `spiders.gd` tak jak ataki pająków i stonogi: naraz atakuje jeden potwór, nie w świetle znicza, nie w czasie rozmowy i nie zaraz po innym ataku.
- **Śmierć:** trzy ciosy sztachetą w głowę (`HITS`). Po ciosie lecą pióra, a bocian chowa się na 5 s. Po trzecim spada z dachu i leży do końca nocy; nad licznikiem pająków pojawia się „BOCIAN ZABITY”. Następnej nocy i po GAME OVER znowu żyje. Miejsca na upadek szuka po pierwszym ciosie, po jednym punkcie na klatkę (`_look_for_place`).
- Szyja jest wymodelowana prosto wzdłuż -Z i wygina ją shader (`neck.gdshaderinc`) po krzywej, którą co klatkę ustawia `stork.gd`. Co jakiś czas zjeżdża nią coś połkniętego. `LENGTH` w tym pliku i `NECK` w `stork.gd` muszą być takie same jak `NECK` w `build_stork.py`, a `BILL` w `stork_model.gd` takie jak w `build_stork.py`.
- Skóra, włosy i oczy korzystają z shaderów pająków. Treść `skin.gdshader` i `hair.gdshader` jest teraz w plikach `.gdshaderinc`, żeby szyja mogła ją włączyć z wyginaniem.
- Dziób kłapie w rytm `stork_clatter.mp3`: chwile uderzeń są w `STRIKES` w `stork.gd`. Po podmianie nagrania trzeba je zmierzyć od nowa.
- Pliki `.glb` mają w `.import` włączone `meshes/generate_lods`.
- Koszt w 2560×1440 (2026-12-24): na dachu 0,4 ms GPU, przed twarzą 1,1 ms; mediana klatki około 9 ms. W czasie ataku najdłuższa klatka 12,8 ms, przy uderzeniu o ziemię jedna 22 ms (rozbryzg śluzu, ten sam co u pająków).

Test: `Godot_console --path godot --script ../check_stork.gd -- --no-story --shots= --where=studio` (także `game`, `cost` i `first`, te dwa ostatnie puszczać osobno; `shots` robi zdjęcia ataku i śmierci; `reach`, `attack`, `fight` i `flee` mogą iść z `--headless --fixed-fps 60`, wszystkie naraz, a `--spot=0..5` wybiera inną część ulicy). Zdjęcia trafiają do `out/stork`.

Stare `nocturne.gd`, `nocturne.glb` i `tissue.gdshader` nie są już używane przez grę.

## Dźwięk nocy

Noc ma własną muzykę i odgłosy z oddali (2026-12-24). Nagrania pochodzą z ElevenLabs, po jednym podejściu; pobiera je `sound_design/fetch_night.py`, spis jest w `godot/audio/music/night.json`.

- `soundtrack.gd` gra w nocy trzy warstwy w pętli: `night_music.mp3` (146 s), `night_whispers.mp3` i `night_moan.mp3` (po 30 s). Głośności są w tabeli warstw na początku pliku. Gdy zapada noc, dźwięki dnia i mgły milkną w 0,4 s (`NIGHT_CUT`), a nocne wchodzą w 1,5 s. Jacek w nocy nie śpiewa (`_update_singing` w `npc.gd`), zaczętą piosenkę urywa. Dawny szum nocy w `fog_town.gd` jest o 7 dB cichszy, żeby ich nie zakrywał.
- `night_calls.gd` puszcza z 45 m po jednym odgłosie z `godot/audio/night_far/`: krzyk, bestia, dziecko, śmiech, brama, dzwon, świnia, pies, piwnica, wleczenie, kołysanka. Pierwszy po 7–14 s, następne co 13–34 s, około dwóch trzecich zza pleców gracza. Ostatnie pięć się nie powtarza, a czasem coś odpowiada (na przykład pies bestii).
- Odgłosy milkną w czasie rozmów oraz gdy atakuje pająk lub stonoga. Idą przez szynę `NightFar` (przytłumienie i pogłos) do `SFX`.

Test: `Godot_console --headless --path godot --script ../check_soundtrack.gd -- --no-story --shots=`.

## Pająki-łowcy

Oprócz pająków w kryjówkach (do dziesięciu) nocą po wsi chodzi do szesnastu łowców, zależnie od nocy (tabela w „Cztery noce”; `spiders.gd` tworzy je jako `Hunter0..15`, zachowanie w `spider.gd`, rola `hunter`). Chodzą po siatce nawigacji, którą `spiders.gd` buduje przy starcie z kolizji ulicy (około 0,5 s, 5743 wielokąty). Losowane punkty muszą łączyć się z drogą przy sklepie, więc pająki nie lądują na dachach. Stado trzyma się gracza: łowcy pojawiają się (z zapadnięciem nocy i 20 s po każdym ataku) poza jego wzrokiem, 35–70 m od niego i 10 m od siebie; 40 % ich wędrówek prowadzi w miejsce 12–35 m od gracza; łowca, który odejdzie od gracza dalej niż 90 m, znika i wraca w ten pierścień.

- Wędrują w tempie 1,1 m/s i przystają na 1–4,5 s. W ruchu słychać cichy stukot odnóży w promieniu do 12 m. Przy biegu stukot przyspiesza i jest trochę głośniejszy. Podczas postoju milknie.
- Zauważają gracza wzrokiem (przed sobą, ±70°, bez przeszkód; do 24 m z włączoną latarką, do 11 m bez niej), słuchem (bieg w promieniu 13 m) albo gdy jest bliżej niż 4 m. Wtedy bezgłośnie stają dęba na 0,7 s i biegną na gracza z prędkością 3,9 m/s (gracz biegnie 4,5 m/s, idzie 1,6 m/s).
- Z 2,3 m skaczą z krzykiem na twarz: ten sam atak co pająki z kryjówek, 25 % obłąkania.
- Naraz gracza namierza tylko jeden łowca (`claim_chase` w `spiders.gd`): od wykrycia gracza przez pościg i szukanie aż po atak. Inne, które go widzą, wędrują dalej. Po ataku przez 3,5–5 s żaden pająk nie może zaatakować, a przez 6–12 s żaden łowca nie zacznie nowego pościgu: czas, żeby wstać, uciec i się schować.
- Gracz poza ich wzrokiem przez 4 s: pająk biegnie (3 m/s) tam, gdzie widział go ostatnio, rozgląda się 3 s i wraca do wędrówki. Chowanie się za domami i gaszenie latarki (Q) pomagają.
- Gracz, który stoi w miejscu dłużej niż 8 s, zostaje usłyszany: łowca, który już go namierza, albo najbliższy wędrujący, z dowolnej odległości, przychodzi prosto w to miejsce, i znowu co 8 s, dopóki gracz stoi.
- Po ataku łowca znika na 20 s i wraca w innym miejscu poza wzrokiem.

Nowe miejsce dla łowców gra szuka najwyżej dla dwóch na klatkę, żeby nigdy nie liczyć setek tras naraz. Nocą co 15 s do logu (`%APPDATA%\Godot\app_userdata\Ulica - dom z Blendera\logs\godot.log`) trafia linia `Night: ...` z pozycją gracza i stanami łowców; log zapisuje się na dysk po każdej linii (`run/flush_stdout_on_print` w `project.godot`), więc po zawieszeniu widać ostatnią chwilę przed nim. Części pająków nie są rysowane dalej niż 45 m (i tak ginęłyby w nocnej mgle). Test w oknie 1280×720: noc ze wszystkimi 26 pająkami chodziła w 141 klatkach na sekundę na tym komputerze. Testy bez okna, przyspieszone, 4 minuty nocy: gracz stojący na przystanku — GAME OVER po 73 s; bot, który idzie albo biegnie w kółko po drodze, nie omijając pająków — GAME OVER po 96–98 s; w żadnym teście więcej niż jeden łowca naraz nie gonił gracza. Gracza, który ucieka i się chowa, nie testowano. Do strojenia: `NEAR_CHANCE`, `NEAR_WANDER`, `LEASH`, `STILL_LIMIT`, `NIGHTS` w `spiders.gd`, prędkości i zasięgi wzroku na początku `spider.gd`.

## Sterowanie: klawisz E i brak skrótów kamer

Skróty klawiszowe do kamer usunięto (Home, Tab, 1–0, K oraz litery M, E, G, H, J, L, B, Z, P, R, Y, U). Ujęcia z Blendera są dostępne tylko przez parametry uruchomienia (`-- --route`, `--east`, `--shop` itd., lista w `godot/main.gd`) i skrypty fabuły.

E to akcja `interact` w `project.godot` (klawisz fizyczny E). Rozmowę obsługuje postać (`can_talk`), która ma pierwszeństwo. Inne rzeczy to węzły `Interactable` (`godot/interactable.gd`): `kind` = `pickup` (dodaje `item_name` do `player.inventory`, czyli do reklamówki, i ukrywa węzeł), `read` (okno z `title` i `text`) albo `use` (tylko sygnał `used`). Gracz pokazuje „[E] …”, gdy rzecz jest w zasięgu `reach`, blisko środka widoku i nie za ścianą. Test: `check_interact.gd`.

## Przebieg realizmu (2026-12-21)

`realism.py` działa na końcu `build_house.py`, po `surface_detail.py`. Można go też uruchomić na gotowym pliku (około 70 s). Drugie uruchomienie nic nie zmienia, bo scena ma znacznik `realism`.

~~~powershell
& $blender -b out/mosciska.blend --python-exit-code 1 -P realism.py -- --save
& $blender -b out/mosciska.blend --python-exit-code 1 -P export_godot.py -- godot
~~~

- Liście: 2,96 mln jednobarwnych wielokątów zastąpiono 2,2 mln kart z gałązkami z atlasu `godot/textures/foliage_atlas_*.png` (4 × 4 komórki, rysuje go `make_foliage_atlas.py`). Karty większe niż 45 cm (`BIG`) dostają całe konary z drobnymi liśćmi. Normalne idą za kształtem korony i rozchylają się na karcie, a zacienienie zależy od głębokości i garbów korony (`LUMPS`). Karty tui stoją bokiem.
- Dalekie rośliny: każda roślina powyżej 1200 kart ma kopię `<nazwa>~far` (24 % kart, 1,85 raza większych; razem 0,45 mln). `materials.gd` (`_switch_plants`) przełącza je w odległości 22–45 m, zależnie od wielkości. W Blenderze kopie mają wyłączony render, ale `export_godot.py` je eksportuje.
- Okna: `godot/window_panes.gd` wyszukuje szyby po wczytaniu `street.glb` i zapisuje w siatce ich wymiary oraz liczby losowe, a `godot/shaders/window_room.gdshader` rysuje za nimi pokój, firanki, zasłony lub roletę i doniczki. Paski „Firanka” z Blendera są w grze pomijane. Bez pokoi zostają okna dachowe, szyby węższe niż 28 cm, auta, drzwi domu i front sklepu.
- Lampy w pokojach zapala nocą `window_lights.gd` (siła: `ROOM_GAIN`). Wybór okien wynika z nazwy siatki; szeregowiec `W17…` ma osobne ziarno (`ROW_SEED`), a pojazdy są pomijane po materiale `Tyre`.
- Trawa: cieńsze źdźbła w kępach, ciemniejsze u nasady. Duże trawniki są pocięte na kafle `<nazwa> | <n>`.
- Jezdnia: 21 łat z poszarpanym brzegiem i spoiną bitumiczną, 258 spoin krawężnika.
- Samochody: 17 pojazdów z `vehicles.py` zamiast brył z prostopadłościanów. Cztery nadwozia (`BODIES`: hatchback, kombi, sedan, van) dają sześć odmian (`STYLES`), a `STYLE_OF` przypisuje je do nazw obiektów. Dół nadwozia i kabina to osobne powłoki. Okna, lampy, szczeliny i nadkola są wycinane w rozwinięciu powłoki na płasko, a w środku są fotele, deska i kierownica.
- Ustawienie aut: `settle()` mierzy podłoże pod czterema kołami i przechyla auto. Tablice mają napis „MŚC nnnn”, bo „Ś” nie występuje na prawdziwych polskich tablicach.
- Siatki aut nazywają się `Vehicle01`–`Vehicle17`. LOD-y włącza im `export_godot.py`, tak jak innym ciężkim siatkom.
- Auta w Godocie: `materials.gd` (`_finish_car`) daje każdemu dwie wypukłe bryły kolizji zamiast całej siatki oraz ciemną plamę (`Decal`) pod podwoziem. Szyby i klosze rysuje `car_glass.gdshader`, a kurz na lakierze to parametr `road_dirt` w `paint.gdshader`.
- Sklep: `VoxelGI` wnętrza działa na każdą siatkę, której prostopadłościan go dotyka, i zaczerniał cień koron. `keep_out_of_shop()` tnie rośliny wokół `ROOM` z `shop_interior.gd`. Po przesunięciu sklepu trzeba zmienić `SHOP_X`, `SHOP_Y` i `SHOP_TOP`.

W Godocie:

- `leaf_cards.gdshader` celowo nie używa `alpha_to_coverage`. Przenosi ono liście do przebiegu przezroczystego, gdzie siatki ogrodzeń je wycinają.
- Wydajność mierzy `check_perf.gd` w 2560×1440: `--test=walk` przechodzi całą ulicę i zapisuje każdą klatkę, `--test=cost` pokazuje koszt GPU każdego efektu. `check_look.gd` mierzy w 1600×900, więc jego czasy są dużo niższe.
- Mgła i noc mają `light_angular_distance = 0`. Każda większa wartość włącza cienie PCSS, które we mgle kosztowały około 20 ms na klatkę.
- W trakcie gry nie wolno wołać `surface_get_arrays()` ani `get_faces()`: pobierają siatkę z karty graficznej i zatrzymują grę na 12–29 ms. Nagrania głosów wczytuje z wyprzedzeniem `main.gd` (`_load_voices`).
- Blisko gracza cień korony rzuca rzadka kopia `~far` (`_switch_plants`). Trawniki też mają kopie `~far` (1/3 źdźbeł, 2,2 raza szersze) od 27 m.
- LOD-y ma lista ciężkich siatek, którą `export_godot.py` wpisuje do `street.glb.import`, oraz modele postaci.
- Menu Esc, „Noc (debug)”: przełącznik nocy do testów. Działa też w rozdziałach fabuły, gdzie T jest zablokowane (poza autobusem i chwilą, gdy fabuła sama zmienia porę). W rozdziałach noc trwa bez zegara, aż się ją wyłączy. Widać go tylko w wersji debug (edytor, exe Godota), nie w eksporcie release. Test: `check_night_switch.gd`.
- Menu Esc, „Jakość obrazu”: Najwyższa (MSAA 4x), Zrównoważona (MSAA 2x, domyślna), Wydajna (MSAA 2x i FSR 77 %).
- `daylight.gd` włącza SDFGI. `sdfgi_probe_bias = 3.0` usuwa czarny pas na krawężniku.
- We mgle i w nocy cienie sięgają 60 m, a kamera 170 m (`FOG_FAR` w `fog_town.gd`).

Pomiar i zdjęcia: `Godot_console --path godot --script ../check_look.gd -- --shots= --out=<folder>`. Wyniki z 2026-12-21 są w `out/realizm/`. Plik `.blend` sprzed przebiegu to `out/mosciska_przed_realizmem.blend`.
