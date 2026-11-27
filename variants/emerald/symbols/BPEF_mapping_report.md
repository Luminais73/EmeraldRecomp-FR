# Remap des symboles USA (BPEE) vers France (BPEF) — rapport

ROM FR : `Pokemon_-_Version_Emeraude__France_.gba`, SHA-1 `ca666651374d89ca439007bed54d839eb7bd14d0`.

## Méthode (heuristique, sans ROM USA)
Je n'avais pas la ROM USA, donc pas de comparaison octet par octet. J'ai :
1. repris la liste USA (adresses + tailles de 15 856 fonctions) ;
2. cherché, fonction par fonction, le décalage USA→FR qui fait tomber chaque début de fonction Thumb sur un prologue `push {…, lr}` dans la ROM FR ;
3. gardé un décalage constant tant que les prologues concordent, et détecté ~35 changements de décalage (≈ ±4 à ±0x270 octets) dus aux différences de code entre versions (ex. Pokédex en système métrique) ;
4. traité à part la zone audio/libs (m4a, SIO, STWI…), déplacée en bloc de **+0x8FD4** car la zone de textes devant est plus grande en FR.

## Résultats (15 856 fonctions)
| Statut | Nombre | Sens |
|---|---|---|
| verified-prologue | 14 662 | début de fonction confirmé par un prologue push/lr dans la ROM FR |
| by-offset | 1 033 | fonctions sans push (feuilles, ARM) : décalage de la zone appliqué, non vérifiable |
| region-offset | 109 | zone m4a/libs, décalage de bloc +0x8FD4 |
| ambiguous | 27 | à cheval sur un changement de décalage : **omises** |
| unresolved | 25 | zone où aucun décalage cohérent n'a été trouvé (tilesets animés, etc.) : **omises** |

Les 52 fonctions ambiguës/non résolues sont listées dans `function_map_confidence.tsv` (colonne `status`), mais absentes de `function_boundaries.tsv` et `imported_symbols.tsv`.

## Fichiers
- `BPEF_symbols.toml` : sha1 FR ; `IntrMain` inchangé (0x08000248) ; source de `SoundMainRAM` = 0x082E80B4 (code Thumb valide constaté) ; 4 `data_range` : 0x081DB2D8–0x082E7D44, 0x082F2504–0x089C4F70, puis 0x08B00000–0x08B98B28 et 0x08C00000–0x08E3CF64 (identiques à la version USA, vérifiés sur le remplissage de la ROM).
- `BPEF_reviewed_seeds.toml` : les 122 seeds remappés (fonction + offset). 117/122 sont dans des fonctions vérifiées par prologue. À revalider avec le journal de « miss » de l'auto-correction.
- `function_boundaries.tsv`, `imported_symbols.tsv` : 15 804 fonctions remappées.
- `imported_data_symbols.tsv` : seulement RAM/IO (1 194). L'agencement RAM est identique (≈98 % des adresses retrouvées dans les pools de constantes FR). **Les 23 570 symboles de données en ROM sont omis** : leurs adresses ne se déduisent pas sans la ROM USA.
- `function_map_confidence.tsv` : adresse USA, adresse FR, décalage, statut, nom.

## Limites et prochaines étapes
- Une erreur de 4 octets sur un début de fonction suffit à produire un mauvais découpage : valide en lançant `gba_recompile` et en regardant les erreurs.
- Le projet EmeraldRecomp vérifie le SHA-1 USA et contient probablement d'autres adresses codées en dur (hooks, RTC, widescreen…), ainsi qu'un `game.toml` : ils sont à adapter aussi. Envoie-les et je m'en occupe.
- Avec une ROM USA légale, on pourrait faire un alignement octet par octet, exact au lieu d'heuristique.
