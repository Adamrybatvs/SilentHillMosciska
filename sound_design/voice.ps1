$ErrorActionPreference = 'Stop'
$voice=New-Object -ComObject SAPI.SpVoice
$token=New-Object -ComObject SAPI.SpObjectToken
$token.SetId('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Speech_OneCore\Voices\Tokens\MSTTS_V110_plPL_AdamM')
$voice.Voice=$token
$voice.Rate=-3
$lines=@('Cicho szumi stara wierzba.', 'Cicho płynie woda.', 'Jeszcze jeden krok do domu.', 'Jeszcze jedna droga.')
$folder=Join-Path $PSScriptRoot '..\out\voice'
New-Item -ItemType Directory -Force $folder | Out-Null
for ($i=0;$i -lt $lines.Count;$i++) {
    $stream=New-Object -ComObject SAPI.SpFileStream
    $stream.Format.Type=22
    $stream.Open((Join-Path $folder "$i.wav"),3,$false)
    $voice.AudioOutputStream=$stream
    $null=$voice.Speak($lines[$i])
    $stream.Close()
}
