$ErrorActionPreference = 'Stop'
$voice = New-Object -ComObject SAPI.SpVoice
$token = New-Object -ComObject SAPI.SpObjectToken
$token.SetId('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Speech_OneCore\Voices\Tokens\MSTTS_V110_plPL_AdamM')
$voice.Voice = $token

$rawDir = Join-Path $PSScriptRoot '..\out\voice_krzychu'
New-Item -ItemType Directory -Force $rawDir | Out-Null
Remove-Item (Join-Path $rawDir '*.wav') -ErrorAction SilentlyContinue

$clips = @(
    # Key night fearless lines (ambient + dialogue)
    @{ name = 'nie_boje_1';      rate = -1; text = 'Ja się, kurwa, niczego nie boję, bo jestem Dzieckiem Boga!' },
    @{ name = 'nie_boje_2';      rate = -1; text = 'Niech tu, kurwa, cokolwiek przyjdzie z tej ciemności! Ja się niczego nie boję, jestem Dzieckiem Boga!' },

    # Day dialogue clips
    @{ name = 'day_start';       rate = -1; text = 'No co jest, kurwa? Masz jakiś interes, czy tylko tak łazisz po wsi i mnie wkurwiasz?' },
    @{ name = 'day_gacie';       rate =  0; text = 'A kurwa pewnie, że zapierdalałem w samych gaciach przez całe Mościska! Darłem ryja na całą gminę, że wszystkich, kurwa, wyślę do Chin i że jestem Dzieckiem Boga! Ludzie z okien wyglądali, a ja leciałem boso przez asfalt jak mesjasz.' },
    @{ name = 'day_policja';     rate = -1; text = 'Przyjechali, kurwa, ale co oni mogą Dziecku Boga zrobić? Powiedziałem im prosto w ryj, że ich też do Chin wyślę, to się popatrzyli po sobie, machnęli ręką i pojechali w pizdu.' },
    @{ name = 'day_zimno';       rate = -1; text = 'Jak masz w sobie dwa jabole i ćwiartkę bimbru, to ci, kurwa, nawet w styczniu gorąco! Gacie w zupełności wystarczą, reszta to zbędny balast.' },
    @{ name = 'day_dziecko';     rate = -1; text = 'Bo ja, kurwa, jestem Dzieckiem Boga! Trzy razy z płotu spadłem na łeb, raz pod traktor wpadłem i nic, ani draśnięcia! Góra mnie pilnuje, rozumiesz, chuju złoty?' },
    @{ name = 'day_plot';        rate = -1; text = 'A jak mam, kurwa, do domu wejść, jak mi klucze w rowie utonęły po pijaku? Mądrala się znalazł, kurwa jego mać.' },
    @{ name = 'day_chiny';       rate =  0; text = 'Bo w Chinach jest porządek, kurwa! Wszystkich tu spakuję w pociąg i wyślę na wycieczkę do Chin, to wreszcie będzie spokój we wsi. Nikt się nie gapi, nikt nie pierdoli głupot!' },
    @{ name = 'day_byles';       rate = -1; text = 'Prawie, kurwa! Do Warszawy dojechałem, potem na dworcu wypiłem dwa jabole z jakimś bezdomnym i mi na bilet do Pekinu zabrakło. To wróciłem tutaj pilnować porządku.' },
    @{ name = 'day_czemu_nie';   rate = -1; text = 'A kto tu wtedy, chuj, na ulicy stać będzie? Jak mnie zabraknie, to ta wieś się w tydzień rozpierdoli.' },
    @{ name = 'day_picie';       rate = -1; text = 'Ja mam mieć?! To ty, kurwa, powinieneś przyjść z flaszką! Jabol, czysta wóda, swojski bimber, wszystko wchodzi jak w masło. Byle miało procenty i kopało po łbie.' },
    @{ name = 'day_jakie';       rate = -1; text = 'Zależy od godziny, kurwa! Z rana na rozruch tani jabol za piątaka, po południu wóda, a wieczorem bimber taki, że oczy łzawią i duszę oczyszcza. Najlepiej wszystko po kolei.' },
    @{ name = 'day_bimber';      rate = -1; text = 'Swoje źródła mam, nie będę ci, kurwa, kapował, bo jeszcze zamkną najlepszą aparaturę w powiecie. Przynieś najpierw dwa jabole ze sklepu, to może cię przedstawię.' },
    @{ name = 'day_sasiedzi';    rate = -1; text = 'Jacek Helikopter? Swój chłop, tylko po melinie mu łeb rozjebało i teraz jak baba o wierzbie zawodzi. A pani Ewonka... no stoi na ganku i dymi jak komin z elektrociepłowni, ale przynajmniej się nie przypierdala.' },
    @{ name = 'day_menu';        rate = -1; text = 'No to gadaj, kurwa, czego jeszcze chcesz.' },

    # Silent Hill (fog) dialogue clips
    @{ name = 'fog_start';       rate = -1; text = 'Ja pierdolę, widzisz tę mgłę?! Popiół z nieba leci jak na końcu świata! Co tu się, kurwa, odpierdala w tych Mościskach?!' },
    @{ name = 'fog_strach';      rate = -1; text = 'Kurwa, ja się mgły mam bać?! Jestem Dzieckiem Boga, mnie żaden syf z nieba nie ruszy! Choć przyznam, że nawet płotu po drugiej stronie drogi nie widać, chuj wie co tam w rowie siedzi.' },
    @{ name = 'fog_sh';          rate =  0; text = 'Jakie, kurwa, Silent Hill?! To są Mościska, tylko jakby ktoś piec w piekle otworzył! Pewnie znowu jakieś gówno z nieba spuścili, wszystkich za to do Chin wyślę!' },
    @{ name = 'fog_gacie';       rate = -1; text = 'A żebyś wiedział, kurwa! W samych gaciach przez tę mgłę bym przeleciał, to by nawet duchy spierdalały do lasu! Ale najpierw ćwiartka bimbru, bo wilgoć w kości włazi.' },
    @{ name = 'fog_picie';       rate = -1; text = 'W taką szarugę bez jabola albo bimbru to można pierdolca dostać. Jedna setka wódy na ten popiół w gardle i człowiek od razu widzi wyraźniej, kurwa.' },
    @{ name = 'fog_ludzie';      rate = -1; text = 'Wszyscy się pozamykali po domach jak szczury. Tylko ja stoję na warcie, bo Dziecko Boga nie pęka przed jakąś jebaną mgłą.' },
    @{ name = 'fog_menu';        rate = -1; text = 'No gadaj szybciej, kurwa, bo mi popiół do oczu leci.' },

    # Night dialogue clips
    @{ name = 'night_start';     rate = -1; text = 'Kurwa, ciemno jak w dupie, latarnie mrugają... ale wiesz co? Ja się, kurwa, niczego nie boję, bo jestem Dzieckiem Boga!' },
    @{ name = 'night_poswiata';  rate = -1; text = 'Bo na Dziecku Boga spoczywa łaska z góry, kurwa! Ciemność mnie nie zeżre, choćby tu całe piekło wyszło na asfalt. A poza tym może to trochę po tym swojskim bimbrze z wczoraj, świeci w ciemności jak święty ogień!' },
    @{ name = 'night_potwory';   rate =  0; text = 'Pająki z ludzkimi łbami?! Niech tu, kurwa, który podejdzie pod mój płot! Ja się, kurwa, niczego nie boję, bo jestem Dzieckiem Boga! Jednego kopnę w dupę, drugiego jabolową butelką zdzielę i po temacie!' },
    @{ name = 'night_mikus';     rate = -1; text = 'Ten mały pojebaniec w brudnej koszulce? Przelatywał tu przed chwilą i darł ryja jak opętany. Krzyknąłem mu, żeby wypierdalał do Chin, to spierdolił za krzaki, kurwa!' },
    @{ name = 'night_picie';     rate = -1; text = 'Na trzeźwo w taką noc?! Pojebało cię? Pół litra bimbru i dwa jabole w kieszeni, to jest, kurwa, najlepsza ochrona przed ciemnością. Chlapniesz i od razu ci się odwaga włącza.' },
    @{ name = 'night_chiny';     rate =  0; text = 'Wszystkich, kurwa! Te pająki, tę mgłę, tę jebaną ciemność, wszystko w jeden wagon i prosto do Chin! Dziecko Boga nie odpuszcza nawet o północy!' },
    @{ name = 'night_menu';      rate = -1; text = 'No gadaj, kurwa, póki mi się jeszcze chce w tej ciemności stać.' }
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
Write-Host "Generated $($clips.Count) raw Krzychu voice WAV files in $rawDir"
