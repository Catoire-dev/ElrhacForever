"""Génère Metiers/DepecageData.lua : créatures dépeçables (cuir) ou non.

Hors jeu. Le client ne connaît pas les créatures (tables DB2 Creature /
CreatureDifficulty quasi vides : données envoyées par le serveur) et ne dit
qu'un corps est dépeçable qu'après la mort. Source communautaire : base
cMaNGOS classic-db (reconstruction de la base des serveurs Classic 1.12),
dump SQL complet :
  https://github.com/cmangos/classic-db/tree/master/Full_DB
  (ClassicDB_1_12_1_z2815.sql.gz)
Table creature_template :
  Entry             = ID du PNJ (= ID du GUID en jeu)
  CreatureType      = 1 Bête, 2 Draconien, ...
  SkinningLootId    != 0 -> corps récupérable
  CreatureTypeFlags = 0x100 herboristerie, 0x200 minage, 0x8000 ingénierie
                      (sinon : dépeçage = cuir)

Sortie : EF.DepecageData[npcID] = 1 (dépeçable, tout type) | 0 (bête ou
draconien NON dépeçable). Absent = inconnu (estimation par le type en jeu).

Usage :
  python generer_depecage.py <ClassicDB.sql.gz> <fichier Lua de sortie>
"""
import gzip
import re
import sys

HERB, MINING, ENGINEERING = 0x100, 0x200, 0x8000
TYPES_SUIVIS = {1, 2}  # Bête, Draconien


def lire_colonnes(sql):
    m = re.search(r"CREATE TABLE `creature_template` \((.*?)\n\) ENGINE", sql, re.S)
    return re.findall(r"^\s*`(\w+)`", m.group(1), re.M)


def tuples(valeurs):
    """Découpe '(a,'b',..),(..)' en listes de champs (chaînes SQL gérées)."""
    i, n = 0, len(valeurs)
    while i < n:
        if valeurs[i] != "(":
            i += 1
            continue
        i += 1
        champs, courant, dans_chaine = [], [], False
        while i < n:
            c = valeurs[i]
            if dans_chaine:
                if c == "\\":
                    courant.append(valeurs[i + 1])
                    i += 2
                    continue
                if c == "'":
                    dans_chaine = False
                else:
                    courant.append(c)
            elif c == "'":
                dans_chaine = True
            elif c == ",":
                champs.append("".join(courant))
                courant = []
            elif c == ")":
                champs.append("".join(courant))
                break
            else:
                courant.append(c)
            i += 1
        yield champs
        i += 1


def main():
    src, out_path = sys.argv[1:3]
    with gzip.open(src, "rt", encoding="utf-8", errors="replace") as f:
        sql = f.read()
    cols = lire_colonnes(sql)
    idx = {c: k for k, c in enumerate(cols)}
    data, total = {}, 0
    for m in re.finditer(r"INSERT INTO `creature_template` VALUES (.*?);\n", sql, re.S):
        for r in tuples(m.group(1)):
            if len(r) != len(cols):
                continue
            total += 1
            entry = int(r[idx["Entry"]])
            ctype = int(r[idx["CreatureType"]])
            loot = int(r[idx["SkinningLootId"]])
            flags = int(r[idx["CreatureTypeFlags"]])
            cuir = loot != 0 and not flags & (HERB | MINING | ENGINEERING)
            if cuir:
                data[entry] = 1
            elif ctype in TYPES_SUIVIS:
                data[entry] = 0
    oui = sum(1 for v in data.values() if v == 1)
    lignes = [
        "-- Généré par Outils/generer_depecage.py : ne pas modifier à la main.",
        "-- Source : cMaNGOS classic-db (creature_template : SkinningLootId, CreatureTypeFlags).",
        "-- [npcID] = 1 dépeçable (cuir) | 0 bête ou draconien non dépeçable ; absent = inconnu.",
        f"-- {oui} dépeçables, {len(data) - oui} non dépeçables, sur {total} créatures.",
        "local ADDON_NAME, EF = ...",
        "",
        "EF.DepecageData = {",
    ]
    ids = sorted(data)
    for k in range(0, len(ids), 10):
        lignes.append("\t" + " ".join(f"[{e}]={data[e]}," for e in ids[k:k + 10]))
    lignes.append("}")
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lignes) + "\n")
    print(f"{total} créatures lues, {oui} dépeçables, {len(data) - oui} non dépeçables -> {out_path}")


if __name__ == "__main__":
    main()
