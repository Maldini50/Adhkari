"""Build local tools data from downloaded classical texts and OSM snapshots.

Inputs are the JSON editions and fixed OSM bounding boxes listed in SOURCES.md.
Run with the directory containing the snapshots as the first argument.
"""
import json
import math
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

source = Path(sys.argv[1])
output = Path(__file__).resolve().parents[1] / "assets" / "tools"
output.mkdir(parents=True, exist_ok=True)

def write(name, value):
    (output / name).write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

hadith = []
for book, limit in [("nawawi", 42), ("bukhari", 25), ("muslim", 25)]:
    data = json.loads((source / (book + ".json")).read_text(encoding="utf-8-sig"))
    records = [h for h in data["hadiths"] if h.get("text", "").strip()]
    for h in records[:limit]:
        hadith.append({"book": book, "number": h["hadithnumber"], "text": h["text"],
                       "reference": h.get("reference", {})})
write("hadith.json", hadith)

# The enumeration published by Egypt's Ministry of Awqaf. Enumerations differ
# among scholars; the list is not presented as an authenticated prophetic text.
names = """الله|الرحمن|الرحيم|الملك|القدوس|السلام|المؤمن|المهيمن|العزيز|الجبار|المتكبر|الخالق|البارئ|المصور|الغفار|القهار|الوهاب|الرزاق|الفتاح|العليم|القابض|الباسط|الخافض|الرافع|المعز|المذل|السميع|البصير|الحكم|العدل|اللطيف|الخبير|الحليم|العظيم|الغفور|الشكور|العلي|الكبير|الحفيظ|المقيت|الحسيب|الجليل|الكريم|الرقيب|المجيب|الواسع|الحكيم|الودود|المجيد|الباعث|الشهيد|الحق|الوكيل|القوي|المتين|الولي|الحميد|المحصي|المبدئ|المعيد|المحيي|المميت|الحي|القيوم|الواجد|الماجد|الواحد|الصمد|القادر|المقتدر|المقدم|المؤخر|الأول|الآخر|الظاهر|الباطن|الوالي|المتعال|البر|التواب|المنتقم|العفو|الرؤوف|مالك الملك|ذو الجلال والإكرام|المقسط|الجامع|الغني|المغني|المانع|الضار|النافع|النور|الهادي|البديع|الباقي|الوارث|الرشيد|الصبور""".split("|")
assert len(names) == 99
write("names.json", names)

places = {
    "cairo": (31.235, 30.045), "alex": (29.9187, 31.2001),
    "giza": (31.2089, 30.0131), "luxor": (32.6396, 25.6872),
    "makkah": (39.8262, 21.4225), "riyadh": (46.6753, 24.7136),
    "dubai": (55.2708, 25.2048), "istanbul": (28.9784, 41.0082),
    "london": (-0.1278, 51.5074), "newyork": (-74.006, 40.7128),
}
maps = []
for name, (lon, lat) in places.items():
    filename = "osm_data" if name == "cairo" else "osm_" + name + ".xml"
    root = ET.parse(source / filename).getroot()
    nodes = {n.attrib["id"]: (float(n.attrib["lon"]), float(n.attrib["lat"]))
             for n in root.findall("node")}
    mosques, roads = [], []
    def tags(element):
        return {t.attrib["k"]: t.attrib["v"] for t in element.findall("tag")}
    def mosque(t):
        return (t.get("building") == "mosque" or t.get("place_of_worship") == "mosque"
                or (t.get("amenity") == "place_of_worship" and t.get("religion") == "muslim"))
    for n in root.findall("node"):
        t = tags(n)
        if mosque(t):
            mosques.append({"id": "node/" + n.attrib["id"], "name": t.get("name", ""),
                            "point": nodes[n.attrib["id"]]})
    for w in root.findall("way"):
        t = tags(w)
        points = [nodes[n.attrib["ref"]] for n in w.findall("nd") if n.attrib["ref"] in nodes]
        if not points:
            continue
        if mosque(t):
            center = [sum(p[i] for p in points) / len(points) for i in (0, 1)]
            mosques.append({"id": "way/" + w.attrib["id"], "name": t.get("name", ""), "point": center})
        if t.get("highway") in ("primary", "secondary", "tertiary", "residential", "unclassified", "trunk", "motorway") and len(points) >= 2:
            roads.append([[round(x, 6), round(y, 6)] for x, y in points])
    delta = 0.005
    maps.append({"id": name, "bounds": [lon-delta, lat-delta, lon+delta, lat+delta],
                 "mosques": mosques, "roads": roads})
write("maps.json", maps)
