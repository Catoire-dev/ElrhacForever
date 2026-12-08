"""Génère Global/IconesData.lua : nom de fichier, couleurs dominantes et classes de chaque icône.

Hors du jeu (le Lua de WoW ne connaît des icônes que leur numéro, fileID).

Sources :
  - liste communautaire des fichiers du jeu (fileID -> chemin) :
    https://github.com/wowdev/wow-listfile/releases (community-listfile.csv)
  - images des icônes (Wowhead) pour la couleur :
    https://wow.zamimg.com/images/wow/icons/medium/<nom>.jpg
  - tables de données du jeu (wago.tools, export CSV) pour les classes :
    https://wago.tools/db2/<Table>/csv, tables DB2_TABLES ci-dessous,
    téléchargées dans <dossier de cache>/db2 si absentes (supprimer le dossier
    pour les mettre à jour)

Utilisation :
  python generer_icones.py <community-listfile.csv> <dossier de cache> <fichier Lua de sortie>

Le cache (couleurs.json) garde les couleurs déjà calculées : relancer le script
ne retélécharge que les nouvelles icônes. Les images ne sont pas conservées.
Dépendance : Pillow.
"""

import colorsys
import concurrent.futures as cf
import io
import json
import os
import re
import sys
import threading
import time
import urllib.error
import urllib.request

from PIL import Image
import csv

URL = "https://wow.zamimg.com/images/wow/icons/medium/{}.jpg"
DB2_URL = "https://wago.tools/db2/{}/csv"
DB2_TABLES = [
    "SkillLineAbility", "SpellMisc", "SpecializationSpells", "ChrSpecialization",
    "TraitDefinition", "TraitNodeEntry", "TraitNodeXTraitNodeEntry", "TraitNode",
    "TraitTreeLoadout", "PvpTalent",
]
# Lignes de compétence propres à une classe (SkillLine, catégorie 7)
CLASS_SKILL_LINES = {
    840: "WARRIOR", 800: "PALADIN", 795: "HUNTER", 921: "ROGUE", 804: "PRIEST",
    796: "DEATHKNIGHT", 960: "DEATHKNIGHT", 924: "SHAMAN", 904: "MAGE", 849: "WARLOCK",
    829: "MONK", 798: "DRUID", 1848: "DEMONHUNTER", 2810: "EVOKER",
}
CLASS_IDS = {
    1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST", 6: "DEATHKNIGHT",
    7: "SHAMAN", 8: "MAGE", 9: "WARLOCK", 10: "MONK", 11: "DRUID", 12: "DEMONHUNTER",
    13: "EVOKER",
}
THREADS = 6
AGENT = "Mozilla/5.0 (generateur d'index d'icones)"

# Teintes (degrés) -> nom de couleur ; le reste est traité à part (noir, blanc, gris, marron)
HUES = [
    (15, "rouge"), (40, "orange"), (70, "jaune"), (160, "vert"),
    (195, "cyan"), (255, "bleu"), (290, "violet"), (345, "rose"), (360, "rouge"),
]


def pixel_color(r, g, b):
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    if v < 0.18:
        return "noir"
    if s < 0.20:
        return "blanc" if v > 0.75 else "gris"
    deg = h * 360
    if 15 <= deg < 50 and v < 0.55:
        return "marron"
    for limit, name in HUES:
        if deg < limit:
            return name
    return "rouge"


def colors_of(data):
    """Couleurs dominantes (1 à 3) d'une image : part >= 22 % des pixels."""
    img = Image.open(io.BytesIO(data)).convert("RGB")
    w, h = img.size
    m = max(2, w // 16)  # retirer le bord
    img = img.crop((m, m, w - m, h - m)).resize((24, 24), Image.BILINEAR)
    counts = {}
    for p in img.getdata():
        c = pixel_color(*p)
        counts[c] = counts.get(c, 0) + 1
    total = sum(counts.values())
    ranked = sorted(counts.items(), key=lambda kv: -kv[1])
    out = [c for c, n in ranked if n / total >= 0.22][:3]
    if not out:
        out = [ranked[0][0]]
    return out


def read_listfile(path):
    icons = {}
    pat = re.compile(r"^(\d+);interface/icons/([^/]+)\.blp$", re.I)
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = pat.match(line.strip())
            if m:
                icons[int(m.group(1))] = m.group(2).lower()
    return icons


def db2(folder, table):
    path = os.path.join(folder, table + ".csv")
    if not os.path.exists(path):
        print(f"téléchargement de {table}...", flush=True)
        req = urllib.request.Request(DB2_URL.format(table), headers={"User-Agent": AGENT})
        with urllib.request.urlopen(req, timeout=120) as r, open(path, "wb") as f:
            f.write(r.read())
    with open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def class_icons(folder):
    """{fileID: {classes}} : icônes des sorts de chaque classe.

    Sorts d'une classe = lignes de compétence de la classe + sorts de
    spécialisation + talents (arbre de talents de la classe) + talents JcJ.
    """
    os.makedirs(folder, exist_ok=True)
    num = lambda v: int(v) if v not in ("", None) else 0
    spell_class = {}  # spellID -> {classes}

    def add(spell, cls):
        if spell and cls:
            spell_class.setdefault(spell, set()).add(cls)

    for r in db2(folder, "SkillLineAbility"):
        add(num(r["Spell"]), CLASS_SKILL_LINES.get(num(r["SkillLine"])))

    spec_class = {num(r["ID"]): CLASS_IDS.get(num(r["ClassID"])) for r in db2(folder, "ChrSpecialization")}
    for r in db2(folder, "SpecializationSpells"):
        cls = spec_class.get(num(r["SpecID"]))
        add(num(r["SpellID"]), cls)
        add(num(r["OverridesSpellID"]), cls)
    for r in db2(folder, "PvpTalent"):
        add(num(r["SpellID"]), spec_class.get(num(r["SpecID"])))

    # Talents : définition -> entrée -> nœud -> arbre -> spécialisation -> classe
    # Arbre lié à plusieurs classes (arbre de test, ex. 775 Armes + Feu) : ignoré
    tree_classes = {}
    for r in db2(folder, "TraitTreeLoadout"):
        tree_classes.setdefault(num(r["TraitTreeID"]), set()).add(spec_class.get(num(r["ChrSpecializationID"])))
    tree_class = {t: next(iter(c)) for t, c in tree_classes.items() if len(c) == 1 and None not in c}
    # Nœuds avec le drapeau 256 (41 nœuds de type 1 sur ~4000) : nœuds techniques
    # cachés, avec des sorts sans rapport (ex. icône de l'Éclair de givre chez le guerrier)
    node_tree = {num(r["ID"]): num(r["TraitTreeID"]) for r in db2(folder, "TraitNode")
                 if not num(r["Flags"]) & 256}
    entry_nodes = {}
    for r in db2(folder, "TraitNodeXTraitNodeEntry"):
        entry_nodes.setdefault(num(r["TraitNodeEntryID"]), []).append(num(r["TraitNodeID"]))
    def_class = {}
    for r in db2(folder, "TraitNodeEntry"):
        for node in entry_nodes.get(num(r["ID"]), []):
            cls = tree_class.get(node_tree.get(node))
            if cls:
                def_class.setdefault(num(r["TraitDefinitionID"]), set()).add(cls)
    icons = {}
    for r in db2(folder, "TraitDefinition"):
        for cls in def_class.get(num(r["ID"]), ()):
            add(num(r["SpellID"]), cls)
            add(num(r["VisibleSpellID"]), cls)
            if num(r["OverrideIcon"]):
                icons.setdefault(num(r["OverrideIcon"]), set()).add(cls)

    # Sort -> icône (SpellMisc : plusieurs lignes par sort, celle de difficulté 0 d'abord)
    for r in db2(folder, "SpellMisc"):
        classes = spell_class.get(num(r["SpellID"]))
        if not classes:
            continue
        for col in ("SpellIconFileDataID", "ActiveIconFileDataID"):
            fid = num(r[col])
            if fid:
                icons.setdefault(fid, set()).update(classes)
    print(f"sorts de classe : {len(spell_class)}, icônes de classe : {len(icons)}", flush=True)
    return icons


def fetch(name):
    # Wowhead remplace les espaces des noms par des tirets
    req = urllib.request.Request(URL.format(name.replace(" ", "-")), headers={"User-Agent": AGENT})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                return colors_of(r.read())
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            time.sleep(2 + attempt * 3)
        except Exception:
            time.sleep(2 + attempt * 3)
    return "erreur"


def main():
    listfile, cache_dir, out_path = sys.argv[1:4]
    os.makedirs(cache_dir, exist_ok=True)
    cache_path = os.path.join(cache_dir, "couleurs.json")
    cache = {}
    if os.path.exists(cache_path):
        with open(cache_path, encoding="utf-8") as f:
            cache = json.load(f)

    icons = read_listfile(listfile)
    names = sorted(set(icons.values()))
    todo = [n for n in names if n not in cache or cache[n] == "erreur"]
    print(f"{len(icons)} icônes, {len(names)} noms, {len(todo)} à télécharger", flush=True)

    lock = threading.Lock()
    done = 0

    def save():
        tmp = cache_path + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(cache, f)
        os.replace(tmp, cache_path)

    with cf.ThreadPoolExecutor(THREADS) as pool:
        for name, res in zip(todo, pool.map(fetch, todo)):
            with lock:
                cache[name] = res
                done += 1
                if done % 500 == 0:
                    save()
                    print(f"  {done}/{len(todo)}", flush=True)
    save()

    missing = sum(1 for n in names if not isinstance(cache.get(n), list))
    print(f"sans couleur : {missing}", flush=True)

    classes = class_icons(os.path.join(cache_dir, "db2"))
    per_class = {}
    for cl in classes.values():
        for c in cl:
            per_class[c] = per_class.get(c, 0) + 1
    print("icônes par classe :", ", ".join(f"{c}={n}" for c, n in sorted(per_class.items())), flush=True)

    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- ElrhacForever - Données des icônes (GÉNÉRÉ par Outils/generer_icones.py, ne pas modifier)\n")
        f.write("-- [fileID] = \"nom_du_fichier|couleurs|CLASSES\"\n")
        f.write("local ADDON_NAME, EF = ...\n")
        f.write("EF.IconesData = {\n")
        for fid in sorted(set(icons) | set(classes)):
            name = icons.get(fid, "")
            cols = cache.get(name)
            cols = " ".join(cols) if isinstance(cols, list) else ""
            cls = " ".join(sorted(classes.get(fid, ())))
            f.write(f'[{fid}]="{name}|{cols}|{cls}",\n')
        f.write("}\n")
    print(f"écrit : {out_path}", flush=True)


if __name__ == "__main__":
    main()
