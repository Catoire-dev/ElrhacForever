"""Génère Metiers/SeuilsData.lua : seuils de difficulté des recettes de métier.

Hors jeu. L'API du client ne donne que le seuil gris d'une recette
(`maxTrivialLevel`) ; les seuils orange / jaune / vert viennent des données
du jeu, table DB2 SkillLineAbility, exportée en CSV par wago.tools :
  https://wago.tools/db2/SkillLineAbility/csv?build=<build Forever>
(build Forever utilisé : 1.60.1.71309 ; à refaire après un patch du client).

Colonnes utilisées :
  Spell                     = ID du sort de la recette (= recipeID en jeu)
  MinSkillLineRank          = orange (souvent 1, valeur de remplissage)
  TrivialSkillLineRankLow   = jaune
  TrivialSkillLineRankHigh  = gris
  vert = (jaune + gris) // 2 (règle du jeu, non stockée)

Usage :
  python generer_seuils.py <SkillLineAbility.csv> <fichier Lua de sortie>
"""
import csv
import sys

# Lignes de compétence des métiers (principaux, secondaires, poisons)
METIERS = {
    40: "Poisons", 129: "Secourisme", 164: "Forge", 165: "Travail du cuir",
    171: "Alchimie", 182: "Herboristerie", 185: "Cuisine", 186: "Minage",
    197: "Couture", 202: "Ingénierie", 333: "Enchantement", 356: "Pêche",
    393: "Dépeçage",
}


def main():
    src, out_path = sys.argv[1:3]
    seuils = {}
    compte = {}
    with open(src, encoding="utf-8", newline="") as f:
        for r in csv.DictReader(f):
            ligne = int(r["SkillLine"] or 0)
            if ligne not in METIERS:
                continue
            spell = int(r["Spell"] or 0)
            orange = int(r["MinSkillLineRank"] or 0)
            jaune = int(r["TrivialSkillLineRankLow"] or 0)
            gris = int(r["TrivialSkillLineRankHigh"] or 0)
            if spell <= 0 or jaune <= 0 or gris < jaune:
                continue
            orange = max(1, min(orange, jaune))
            if spell in seuils:
                continue  # 1re ligne gardée
            seuils[spell] = (orange, jaune, (jaune + gris) // 2, gris)
            compte[ligne] = compte.get(ligne, 0) + 1

    lignes = [
        "-- Généré par Outils/generer_seuils.py : ne pas modifier à la main.",
        "-- Source : wago.tools, table DB2 SkillLineAbility (build Forever).",
        "-- [recipeID] = { orange, jaune, vert, gris }",
        "-- " + ", ".join(f"{METIERS[k]} {v}" for k, v in sorted(compte.items())),
        "local ADDON_NAME, EF = ...",
        "",
        "EF.SeuilsData = {",
    ]
    for spell in sorted(seuils):
        lignes.append("\t[%d] = { %d, %d, %d, %d }," % ((spell,) + seuils[spell]))
    lignes.append("}")
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lignes) + "\n")
    print(f"{len(seuils)} recettes écrites dans {out_path}")


if __name__ == "__main__":
    main()
