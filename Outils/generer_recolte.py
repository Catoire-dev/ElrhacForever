"""Génère Metiers/RecolteData.lua : herbes et minerais, compétence requise.

Hors jeu. Le client ne connaît pas les modèles d'objets du monde (envoyés par
le serveur). Sources :
  - base communautaire cMaNGOS classic-db (dump SQL complet, comme
    generer_depecage.py) : table gameobject_template
      entry = ID de l'objet (= ID du GUID « GameObject-... » en jeu)
      type  = 3 (coffre : herbes et filons en sont)
      data0 = ID du verrou (Lock)
  - table DB2 Lock du client Forever, exportée en CSV par wago.tools
    (https://wago.tools/db2/Lock/csv?build=1.60.1.71309) :
      Type_i = 2 (verrou de compétence), _Index_i = 2 Herboristerie | 3 Minage,
      Skill_i = compétence requise

Plus les nœuds propres à Forever (table FOREVER ci-dessous).

Sortie : EF.RecolteData[objectID] = { métier, requis } (métier 1 = herboristerie,
2 = minage).

Usage :
  python generer_recolte.py <ClassicDB.sql.gz> <Lock.csv> <fichier Lua de sortie>
"""
import csv
import gzip
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_depecage import tuples  # noqa: E402

LOCK_SKILL = 2
METIER = {2: 1, 3: 2}   # index du verrou -> 1 herboristerie, 2 minage
NOMS = {1: "herboristerie", 2: "minage"}

# Nœuds propres à Forever (absents de la base Classic) : valeurs relevées dans
# les données de NaowhForever (NaowhForever_QoL/Glimmer/Data/Nodes.lua, lu avec
# la permission de l'utilisateur). [objectID] = (métier, requis, nom)
FOREVER = {
    439557: (1, 125, "Nightmare Moss"), 439558: (2, 125, "Cold Iron Deposit"),
    439627: (1, 205, "Dreamroot"), 439628: (2, 175, "Fool's Gold Vein"),
    439762: (1, 250, "Star Lotus"), 439778: (2, 245, "Starsilver Vein"),
    439810: (1, 250, "Moonroot"), 439815: (2, 245, "Greater Moonstone Formation"),
    562111: (2, 1, "Poor Copper Vein"), 566779: (2, 300, "Heavy Thorium Vein"),
    566786: (1, 300, "Demonsage"), 618987: (1, 85, "Stranglekelp"),
    654624: (1, 1, "Hyjal Silphium"), 656160: (1, 1, "Wilted Peacebloom"),
    656161: (1, 1, "Stunted Silverleaf"), 656332: (2, 1, "Chunk of Amber"),
    656333: (2, 1, "Large Chunk of Amber"), 694732: (1, 1, "Tomb Weed"),
}


def lire_verrous(path):
    verrous = {}
    with open(path, encoding="utf-8", newline="") as f:
        for r in csv.DictReader(f):
            for i in range(8):
                if int(r[f"Type_{i}"] or 0) != LOCK_SKILL:
                    continue
                metier = METIER.get(int(r[f"_Index_{i}"] or 0))
                if metier:
                    verrous[int(r["ID"])] = (metier, int(r[f"Skill_{i}"] or 0))
                    break
    return verrous


def main():
    src, lock_path, out_path = sys.argv[1:4]
    verrous = lire_verrous(lock_path)
    with gzip.open(src, "rt", encoding="utf-8", errors="replace") as f:
        sql = f.read()
    m = re.search(r"CREATE TABLE `gameobject_template` \((.*?)\n\) ENGINE", sql, re.S)
    cols = re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
    idx = {c: k for k, c in enumerate(cols)}
    data, noms = {}, {}
    for m in re.finditer(r"INSERT INTO `gameobject_template` VALUES (.*?);\n", sql, re.S):
        for r in tuples(m.group(1)):
            if len(r) != len(cols) or int(r[idx["type"]]) != 3:
                continue
            v = verrous.get(int(r[idx["data0"]]))
            if v:
                entry = int(r[idx["entry"]])
                data[entry] = (v[0], max(1, v[1]))   # 0 = sans compétence minimale
                noms[entry] = r[idx["name"]]
    for entry, (metier, requis, nom) in FOREVER.items():
        data.setdefault(entry, (metier, requis))
        noms.setdefault(entry, nom + " (Forever)")
    compte = {k: sum(1 for v in data.values() if v[0] == k) for k in NOMS}
    lignes = [
        "-- Généré par Outils/generer_recolte.py : ne pas modifier à la main.",
        "-- Sources : cMaNGOS classic-db (gameobject_template) + DB2 Lock du client Forever (wago.tools).",
        "-- [objectID] = { métier (1 herboristerie, 2 minage), compétence requise }",
        "-- " + ", ".join(f"{NOMS[k]} {n}" for k, n in compte.items()),
        "local ADDON_NAME, EF = ...",
        "",
        "EF.RecolteData = {",
    ]
    for e in sorted(data):
        lignes.append("\t[%d] = { %d, %d }, -- %s" % (e, data[e][0], data[e][1], noms[e]))
    lignes.append("}")
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lignes) + "\n")
    print(f"{len(data)} objets ({compte}) -> {out_path}")


if __name__ == "__main__":
    main()
