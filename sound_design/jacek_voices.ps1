$ErrorActionPreference = 'Stop'
$voice = New-Object -ComObject SAPI.SpVoice
$token = New-Object -ComObject SAPI.SpObjectToken
$token.SetId('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Speech_OneCore\Voices\Tokens\MSTTS_V110_plPL_AdamM')
$voice.Voice = $token

$rawDir = Join-Path $PSScriptRoot '..\out\voice_jacek'
New-Item -ItemType Directory -Force $rawDir | Out-Null
Remove-Item (Join-Path $rawDir '*.wav') -ErrorAction SilentlyContinue

$clips = @(
    @{ name = 'hej_1';           rate = -1; text = 'No siema, kurwa! Co tam słychać na rewirze?' },
    @{ name = 'hej_2';           rate = -1; text = 'O, kurwa, żyjesz jeszcze? Chodź, pogadamy chwilę.' },
    @{ name = 'stoj_1';          rate = -1; text = 'O, kurwa, czekaj... masz jakąś sprawę czy co?' },
    @{ name = 'start_1';         rate = -1; text = 'No siema, kurwa! Stoję sobie przy płocie, bo gdzie mam, chuj, iść. Czasem się kawałek przejdę i tyle. O co ci chodzi?' },
    @{ name = 'menu';            rate = -1; text = 'No gadaj, kurwa, o co jeszcze chcesz zapytać?' },
    @{ name = 'helikopter';      rate = -1; text = 'A bo kiedyś, kurwa, po tygodniowym chlaniu na melinie wyszedłem na światło dzienne, to miałem włosy rozjebane na wszystkie strony jak śmigło od helikoptera. Wszyscy jak mnie zobaczyli, to ryczeli ze śmiechu i tak już, kurwa, zostało, Jacek Helikopter.' },
    @{ name = 'melina';          rate = -1; text = 'Chłopie, tam przez trzy dni nikt nie wiedział, czy jest wtorek, czy piątek. Wóda się lała, a na koniec nawet grzebień się na moim łbie połamał, kurwa jego mać.' },
    @{ name = 'grzecznie';       rate = -1; text = 'No w miarę, kurwa... czasem człowiek coś chlapnie dla zdrowotności, ale już nie na tydzień, bo wątroba by mnie wyjebała z domu.' },
    @{ name = 'wierzba';         rate = -1; text = 'Bo mnie czasem taka, kurwa, melancholia najdzie, jak patrzę na tę wieś. Zanucić sobie o starej wierzbie to od razu lżej na wątrobie. Tylko nie cały czas, bo bym się zajebał tym śpiewaniem.' },
    @{ name = 'glos';            rate = -1; text = 'No a jak, kurwa! Przepity baryton, najlepszy w powiecie. Nawet psy pod płotem czasem wyją ze mną.' },
    @{ name = 'zaspiewaj';       rate = -1; text = 'Dobra, chuj, jak już prosisz, to zaraz ci coś cicho zanucę.' },
    @{ name = 'ewonka';          rate = -1; text = 'O, pani Ewonka to złota kobieta, kurwa, złego słowa nie powiem! Stoi sobie na progu i kurzy jednego za drugim, ale porządek trzyma. Razem z Luną pilnują całej ulicy lepiej niż policja.' },
    @{ name = 'ewonka_pali';     rate = -1; text = 'Pani Ewonka? Chłopie, ona ma płuca ze stali. Jak zaciągnie, to chmura idzie aż pod mój płot, ale z panią Ewonką to trzeba z szacunkiem, bo fajna babka jest.' },
    @{ name = 'krzychu';         rate = -1; text = 'A pierdol go, Krzycha. Znowu stoi przy płocie i wszystkich, kurwa, na wycieczkę do Chin wysyła. Niby Dziecko Boga, a drze ryja od rana, jakby mu kto wino wylał.' },
    @{ name = 'krzychu_relacja'; rate = -1; text = 'No czasem jak przechodzę obok domu pani Ewonki, to mu machnę, a on mi krzyknie: do Chin, kurwa! I tyle z naszej gadki. Ale swój chłop, przynajmniej się coś dzieje.' },
    @{ name = 'noc';             rate = -2; text = 'Stary, po zmroku to tu jest jakiś pojebany cyrk. Jak ta gęsta mgła wjedzie i latarnie zaczną bzyczeć, to jakieś skurwysyństwo po ścianach łazi i szepcze w krzakach. Ja wtedy nawet do alejki się nie zapuszczam, chuj z takim spacerem.' },
    @{ name = 'noc_co';          rate = -2; text = 'Raz mi coś z dachu spojrzało prosto w oczy i jakiś mały gówniarz przebiegł z wrzaskiem przez środek drogi. Ja pierdolę, myślałem, że znowu delirkę mam po melinie, ale nie, to coś tu naprawdę siedzi.' },
    @{ name = 'sklep';           rate = -1; text = 'Sklep masz kawałek dalej, za przystankiem i zakrętem, numer dwadzieścia dwa. Wszystko tam jest, od bułek po flaszkę, tylko kurwa jak się spóźnisz, to pocałujesz klamkę i chuj.' },
    @{ name = 'nara_1';          rate = -1; text = 'No to trzymaj się, kurwa, i nie daj się zeżreć w nocy!' },
    @{ name = 'nara_2';          rate = -1; text = 'Dobra, spierdalaj dalej, ja tu jeszcze chwilę postoję przy płocie.' },
    @{ name = 'ciemno_1';        rate = -2; text = 'Ja pierdolę, ale ciemno jak w dupie... wracam pod płot.' }
)

foreach ($c in $clips) {
    $voice.Rate = $c.rate
    $stream = New-Object -ComObject SAPI.SpFileStream
    $stream.Format.Type = 22
    $outPath = Join-Path $rawDir ($c.name + '.wav')
    $stream.Open($outPath, 3, $false)
    $voice.AudioOutputStream = $stream
    $null = $voice.Speak($c.text)
    $stream.Close()
}
Write-Host "Generated $($clips.Count) raw Jacek voice WAV files in $rawDir"
