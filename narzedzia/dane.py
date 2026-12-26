"""Przykładowe dane do zrzutów: dane.py plik [sesja | trening ćwiczenie | nowe]"""
import datetime as D, json, sys, time
dzis = D.date(2026, 12, 28)
k = lambda i: str(dzis - D.timedelta(i))
kroki = [6240, 8120, 5480, 7350, 9010, 6890, 7720, 6100, 5200, 6800, 7100, 5900, 6400]
sen = [8.25, 7.5, 7.75, 8.5, 8, 7.25, 7.5, 7, 7.25, 7, 7.5, 6.75, 7]
nauka = [0, 50, 25, 75, 50, 25, 50]
d = {"v": 2, "profile": {"done": True, "wake": "06:45", "start": str(dzis - D.timedelta(28)), "nauka": "16:00"},
     "sessions": [{"date": k(9), "type": "A", "sets": {"pompki": [12, 11], "wioslo2": [12, 12]}},
                  {"date": k(5), "type": "B", "sets": {"pike": [8, 8]}}, {"date": k(3), "type": "C", "sets": {"pompki": [14, 12]}}],
     "steps": {k(i): v for i, v in enumerate(kroki)}, "sleep": {k(i): {"h": v, "band": 1} for i, v in enumerate(sen)},
     "stepsPhone": {k(0): 6240}, "stepsBand": {k(0): 5980}, "focusLog": {k(i): v for i, v in enumerate(nauka) if v}, "push": 1,
     "band": {"at": time.mktime((2026, 12, 28, 15, 42, 0, 0, 0, 0)) * 1000, "steps": True, "sleep": True}}
co = sys.argv[2:]
if co[:1] == ["sesja"]:
    n = time.time() * 1000
    d["focus"] = {"start": n - 8 * 60000, "end": n + 17 * 60000, "min": 25, "co": "Nauka"}
if co[:1] == ["trening"]:
    d["draft"] = {"type": "A", "ex": max(0, int(co[1])), "set": 0, "sets": {}, "date": str(dzis), "warm": co[1] != "-1", "chk": {}}
if co[:1] == ["nowe"]:
    d = {}
json.dump(d, open(sys.argv[1], "w"))
