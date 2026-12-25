"""Henas's 23 lines: what the subtitles show and what is recorded. The stutter is only in the recording, so the jokes
stay easy to read. It is written as broken-off syllables with dashes: the voice swallows repeated letters ("cz-cz-cz").
"Grabuwnie" is Grabówno as it is spoken. KIND is the direction before every line, with the mood of that line for %s;
it is kept short, a long one was once read aloud (fetch_henas.py refuses such a take).
    python sound_design/henas_kwestie.py          write the subtitles into henas/dialogue.json and henas/lines.json
    python sound_design/henas_kwestie.py --print  the prompts for ElevenLabs"""
import json, sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "godot/characters/henas"
KIND = "[proud old Polish village musician, strong rural country accent] [%s] [stuttering]"

# recording: (mood, subtitle, spoken)
LINES = {
    "d_start": ("warmly",
        "Henas jestem, panie. Dwa metry wzrostu, czterdzieści lat żem na scenie i jeden fałsz. W Grabównie, w osiemdziesiątym szóstym. Do dzisiaj mi to wypominają.",
        "He— He— Henas jestem, panie. Dwa me— metry wzrostu, czter— czter— czterdzieści lat żem na scenie i je— jeden fałsz. W… w Grabuwnie, w osiem— osiemdziesiątym szóstym. Do dzisiaj mi to wy— wy— wypominają."),
    "d_again": ("curious",
        "No i jak, podobało się? Bo Henas gra dalej.",
        "No i ja— jak, po— po— podobało się? Bo He— He— Henas gra dalej."),
    "d_instrumenty": ("boasting happily",
        "Na wszystkich, panie. Akordeon, gitara, skrzypce, trąbka, organy, grzebień, piła. Raz żem oberka na hydrancie zagrał i ludzie tańczyli.",
        "Na wszyst— wszystkich, panie. A— a— akordeon, gitara, skrzy— skrzypce, trąbka, o— o— organy, grzebień, pi— piła. Raz żem oberka na hy— hy— hydrancie zagrał i ludzie tań— tańczyli."),
    "d_najlepiej": ("joking",
        "Ewonka gada, że na nerwach. A ja mówię, że na akordeonie. To jest cała orkiestra, ino że się ją na brzuchu nosi.",
        "E— Ewonka gada, że na ner— ner— nerwach. A ja mó— mówię, że na a— a— akordeonie. To jest cała or— orkiestra, ino że się ją na brzu— brzuchu nosi."),
    "d_jacek": ("fondly",
        "Jacek zna jedną zwrotkę. Ale śpiewa ją z sercem. Chciałem go wziąć do zespołu, ino próby żeśmy mieli rano.",
        "Ja— Ja— Jacek zna jedną zwro— zwrotkę. Ale śpiewa ją z ser— ser— sercem. Chciałem go wziąć do ze— zespołu, ino pró— pró— próby żeśmy mieli rano."),
    "d_czar": ("very proud",
        "Zespół, panie. Zespół! Trzysta wesel, dożynki powiatowe i dwa razy remiza w Grabównie. Kto przy Czarze PRL tańczył, ten potem nowe buty kupował.",
        "Ze— ze— zespół, panie. Zespół! Trzy— trzysta wesel, do— do— dożynki powiatowe i dwa razy re— remiza w Grabuwnie. Kto przy Cza— Cza— Czarze PRL tańczył, ten po— potem nowe buty kupował."),
    "d_reszta": ("matter of fact",
        "Perkusista siedzi w Anglii, basista na rencie, a wokalistka za pana młodego wyszła. Z innego wesela, spokojnie. Ale zespół to repertuar, a repertuar, panie, tu stoi.",
        "Per— per— perkusista siedzi w Anglii, ba— basista na rencie, a wo— wo— wokalistka za pana młodego wyszła. Z in— innego wesela, spokojnie. Ale zespół to re— re— repertuar, a re— repertuar, panie, tu stoi."),
    "d_nazwa": ("nostalgic",
        "Bo PRL minął, a czar został. Kolejek nikt pamiętać nie chce, a melodię pamięta każdy. Ustrój się zmienił, a walc dalej ma trzy czwarte.",
        "Bo PRL mi— mi— minął, a cza— czar został. Ko— ko— kolejek nikt pamiętać nie chce, a me— melodię pamięta każdy. U— ustrój się zmienił, a wa— wa— walc dalej ma trzy czwarte."),
    "d_wzrost": ("amused",
        "Dwa metry równo. W remizie żarówkę wykręcali, zanim żem na scenę wszedł. Za to z ostatniego rzędu zawsze mnie widać.",
        "Dwa— dwa me— metry równo. W re— remizie ża— ża— żarówkę wykręcali, zanim żem na sce— scenę wszedł. Za to z o— o— ostatniego rzędu zawsze mnie wi— widać."),
    "d_pomnik": ("respectful",
        "Król Grzegorz? Najlepszy słuchacz we wsi. Stoi od pierwszej do ostatniej piosenki i nigdy mi przed bisem nie wyszedł.",
        "Kró— Kró— Król Grzegorz? Naj— najlepszy słuchacz we wsi. Stoi od pier— pier— pierwszej do ostatniej pio— piosenki i nigdy mi przed bi— bi— bisem nie wyszedł."),
    "d_zagraj": ("delighted",
        "Koncert życzeń! To ja lubię. Co ma być?",
        "Kon— kon— koncert życzeń! To ja lu— lubię. Co— co ma być?"),
    "d_akordeon": ("energetic",
        "No to oberek. Odsuń się pan, bo miech szeroki.",
        "No to o— o— oberek. Od— odsuń się pan, bo mie— mie— miech szeroki."),
    "d_gitara": ("announcing",
        "Ballada o Mościskach. Słowa moje, muzyka moja, a struny jeszcze z Pewexu.",
        "Ba— ba— ballada o Mościskach. Sło— słowa moje, mu— muzyka moja, a stru— stru— struny jeszcze z Pe— Pewexu."),
    "d_skrzypce": ("tenderly",
        "Skrzypce. Starsze ode mnie i tak samo skrzypią, jak się na deszcz zbiera.",
        "Skrzy— skrzy— skrzypce. Star— starsze ode mnie i tak samo skrzy— skrzypią, jak się na de— de— deszcz zbiera."),
    "d_trabka": ("excited",
        "Trąbka! Od niej się wszystkie psy we wsi budzą. I sołtys.",
        "Trą— trą— trąbka! Od niej się wszystkie psy we wsi bu— budzą. I so— so— sołtys."),
    "d_bye": ("friendly",
        "To do usłyszenia. A jakby jakie wesele było, to Henas ma wolne soboty. Wszystkie.",
        "To do u— u— usłyszenia. A jakby ja— jakie wesele było, to He— Henas ma wolne so— so— soboty. Wszyst— wszystkie."),
    "greet_1": ("calling out cheerfully",
        "O, publiczność! Bliżej, bliżej. Wstęp wolny, wyjście po bisie.",
        "O, pu— pu— publiczność! Bli— bliżej, bliżej. Wstę— wstęp wolny, wyjście po bi— bi— bisie."),
    "greet_2": ("cheerfully",
        "Dzień dobry, dzień dobry! Henas kłania się nisko. A ma skąd.",
        "Dzie— dzie— dzień dobry, dzień dobry! He— Henas kła— kła— kłania się nisko. A ma skąd."),
    "after_1": ("thanking a crowd loudly",
        "Dziękuję, dziękuję! Zespół Czar PRL pozdrawia Mościska!",
        "Dzię— dzię— dziękuję, dziękuję! Ze— zespół Czar PRL po— po— pozdrawia Mościska!"),
    "after_2": ("announcing cheerfully",
        "A tera coś dla zakochanych. I dla tych, co na autobus czekają.",
        "A tera co— coś dla za— za— zakochanych. I dla tych, co na au— au— autobus czekają."),
    "after_3": ("nostalgic",
        "Kiedyś to się grało do białego rana. A potem jeszcze poprawiny.",
        "Kie— kie— kiedyś to się grało do bia— białego rana. A potem jeszcze po— po— poprawiny."),
    "after_4": ("announcing",
        "Zmieniamy instrument. Nie zmieniamy repertuaru.",
        "Zmie— zmieniamy in— in— instrument. Nie zmieniamy re— re— repertuaru."),
    "siren": ("startled",
        "Oho. Takiej trąby to żem w orkiestrze nie miał. Koniec koncertu, do domu!",
        "O— oho. Ta— takiej trąby to żem w or— or— orkiestrze nie miał. Ko— ko— koniec koncertu, do do— domu!"),
}
PROMPTS = {"voice/%s.mp3" % k: KIND % mood + " " + spoken for k, (mood, _, spoken) in LINES.items()}
SUBTITLES = {"voice/%s.mp3" % k: shown for k, (_, shown, _) in LINES.items()}


def put(path, texts):
    """The new subtitles in place of the old ones; everything else in the file stays as it is."""
    raw = path.read_bytes().decode("utf8")
    for old, new in texts:
        old, new = (json.dumps(t, ensure_ascii=False) for t in (old, new))
        assert raw.count(old) == 1, old
        raw = raw.replace(old, new)
    path.write_bytes(raw.encode("utf8"))


if __name__ == "__main__":
    if "--print" in sys.argv:
        print("\n".join(PROMPTS.values()))
        sys.exit()
    talk = json.loads((OUT / "dialogue.json").read_text(encoding="utf8"))
    put(OUT / "dialogue.json", [(n["text"], SUBTITLES[n["voice"][0]]) for n in talk["nodes"].values()])
    calls = json.loads((OUT / "lines.json").read_text(encoding="utf8"))
    put(OUT / "lines.json", [(t, SUBTITLES["voice/%s.mp3" % k]) for k, t in calls.items()])
