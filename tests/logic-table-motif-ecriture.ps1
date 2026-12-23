param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3, etape 12, lot 0 : reference de non-regression de la table par motif (reglage patternTable, a venir).
# COMMIT DE REFERENCE : 4db9e1e. Les textes figes plus bas ont ete releves sur le code de ce commit, avant tout changement
# de l etape 12. Ils ne se modifient pas pour faire passer un lot : une difference est une regression, ou une decision a
# justifier ici, cas par cas.
#  F  file complete des commandes de chaque cas de la grille (effacements, ecritures avec leurs --precomp, relectures du
#     controle, reecritures de deux pistes faibles jusqu a la derniere passe, gw convert demande par le controle), comparee
#     ligne a ligne, a la chaine pres. Grille rejouee (lot 2) reglage absent, decoche (D-), coche sans table (C-) et coche
#     avec une table qui ne vaut plus (O-) : les MEMES textes ($tmModes).
#  J  lignes de journal, et M champs de la memoire de l ecriture pour le lecteur cible (forme de la configuration), de trois
#     cas : a comparer reglage decoche seulement.
#  T  la comparaison sait echouer : un ns change, une commande en trop, en moins, ou deux commandes echangees sont vus (T1) ;
#     un fichier motif-* laisse dans le dossier temporaire est vu (T2) ; liste fermee des fonctions qui lancent un processus (T3)
# Conversion de la table (lots suivants) : F ne releve que le gw convert du CONTROLE (bouchon Start-ContentRef). Celui de la
# table doit etre lance par une fonction nommee a lui, bouchonnee ici, qui ajoute ses arguments a $script:TmConv : toute
# conversion demandee a tort changera alors le texte du cas. Une fonction de plus qui lance un processus fait echouer T3 : ne
# l ajouter a la liste qu apres l avoir bouchonnee. Un fichier motif-* restant a la fin d un cas ajoute une ligne a son texte.
# Harnais : celui de logic-cible-facteur (fonctions reelles de tous les modules fn, etat, onglet construit par les
# instructions reelles, controles jamais affiches), dont les fonctions sont extraites de ce fichier ; images fabriquees par
# les fonctions de logic-controle-contenu (IPF avec descripteurs de blocs) et de logic-fichier-ecrit (SCP). Vraies
# Start-WriteTabWrite, Start-ImageWrite, New-WriteCheck, Start-WriteCheck et Invoke-WriteCheckAnalysis. Bouchons : gw, mesure
# sur l image (facteurs 1,10 et 0,95), gw convert (arguments releves, rien n est lance), metriques des pistes relues.
# Lecteur qui ecrit A, lecteur cible 0. Aucun gw, aucune fenetre, aucun materiel ; donnees fabriquees seulement.
# Releve du lancement : <dossier de travail>\releve.txt, de la meme forme que les textes figes.
# Non couvert : la configuration enregistree (Save-Config bouchonnee), la lecture reelle des SCP relus et la comparaison du
# contenu (logic-controle-contenu), l ecriture reelle.
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}

# =====================================================================================================================
# Textes figes au commit 4db9e1e. Une ligne par commande ; « N x » : la meme commande N fois de suite ; « -- » : etape
$tmRef = [ordered]@{}
$tmRef['P01'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P01J'] = @'
Écriture pour le lecteur cible 0 : courbe de cette disquette (lecteur A, tête 0 : courbe du lecteur × 1,00 (k 1 (aucune mesure de ce lecteur pour la marque « (non précisée) »)), tête 1 : courbe du lecteur × 1,00 (k 1 (aucune mesure de ce lecteur pour la marque « (non précisée) »))) × facteur par cylindre de la calibration croisée A → 0 (courbes croisées A → 0 par tête (Standard 2 us, test fin, tête 0 du 02/11/2026 10:00, tête 1 du 02/11/2026 10:00, calcul v12.10)) ; tête 0 : facteur de 1,68 à 2,24, médiane 1,74 ; tête 1 : facteur de 2,08 à 2,83, médiane 2,17.
Effacement haute fréquence avant l'écriture (disquette double densité, lecteur A) : pistes c=0-79:h=0-1, en 8 passes, puis écriture sans pré-effacement.
Écriture lente : 2 commande(s) gw write, tête 0 puis tête 1 ; precomp tête 0 : 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 ; tête 1 : 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332
Vérification du contenu par l'application : chaque piste relue par le contrôle est comparée à l'image ; une piste différente est réécrite, puis relue et comparée de nouveau ; encore différente après la dernière passe, elle est déclarée illisible. gw ne vérifie pas l'écriture (--no-verify) : sa vérification, qui réessaie jusqu'à une lecture réussie, accepterait une piste qui ne se relit pas de façon fiable.
Contrôle après écriture pour le lecteur cible 0 : relecture par le lecteur A, pas par le lecteur cible ; les pistes faibles pour le lecteur A sont réécrites (elles le sont très probablement aussi pour le lecteur 0).
Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 1,70 par défaut, pente non mesurée ; tête 1 : g = 1,70 par défaut, pente non mesurée.
Contrôle après écriture : relecture en flux de 160 piste(s) de l'image (3 tours).
Contrôle complet : 160 piste(s) mesurée(s), 158 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 1/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 1/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 2/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 2/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 3/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 3/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
'@
$tmRef['P01M'] = @'
{at= ; calc=12.10 ; date= ; fam=std ; h={0={k=1 ; kLearn=False ; kMeasured=False ; kSrc=defaut ; o=0 ; oRecal=0 ; phys=0 ; w=0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]} ; 1={k=1 ; kLearn=False ; kMeasured=False ; kSrc=defaut ; o=0 ; oRecal=0 ; phys=1 ; w=0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]}} ; heads=[0,1] ; id=<id> ; image=jeu.ipf ; mix=[] ; prot=[] ; rule=2 ; slow=True ; tracks=0 ; verdict=}
'@
$tmRef['P02'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P02J'] = @'
bouchon : mesure sur l image terminee
Écriture pour le lecteur cible 0 : courbe de cette disquette (lecteur A, tête 0 : courbe du lecteur × 1,10 (k 1,10 mesuré sur cette disquette), tête 1 : courbe du lecteur × 0,95 (k 0,95 mesuré sur cette disquette)) × facteur par cylindre de la calibration croisée A → 0 (courbes croisées A → 0 par tête (Standard 2 us, test fin, tête 0 du 02/11/2026 10:00, tête 1 du 02/11/2026 10:00, calcul v12.10)) ; tête 0 : facteur de 1,68 à 2,24, médiane 1,74 (c0-72 : hausse demandée par la disquette reportée pour un tiers selon le cylindre, pour deux tiers au même niveau sur ces cylindres) ; tête 1 : facteur de 2,08 à 2,83, médiane 2,17 (c0-72 : écart de la disquette à la courbe du lecteur reporté pour moitié en proportion, pour moitié en ns).
Effacement haute fréquence avant l'écriture (disquette double densité, lecteur A) : pistes c=0-79:h=0-1, en 8 passes, puis écriture sans pré-effacement.
Écriture lente : 2 commande(s) gw write, tête 0 puis tête 1 ; precomp tête 0 : 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 ; tête 1 : 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320
Vérification du contenu par l'application : chaque piste relue par le contrôle est comparée à l'image ; une piste différente est réécrite, puis relue et comparée de nouveau ; encore différente après la dernière passe, elle est déclarée illisible. gw ne vérifie pas l'écriture (--no-verify) : sa vérification, qui réessaie jusqu'à une lecture réussie, accepterait une piste qui ne se relit pas de façon fiable.
Contrôle après écriture pour le lecteur cible 0 : relecture par le lecteur A, pas par le lecteur cible ; les pistes faibles pour le lecteur A sont réécrites (elles le sont très probablement aussi pour le lecteur 0).
Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 1,63, deux fois la pente mesurée sur l'image ; tête 1 : g = 1,53, deux fois la pente mesurée sur l'image.
Contrôle après écriture : relecture en flux de 160 piste(s) de l'image (3 tours).
Contrôle complet : 160 piste(s) mesurée(s), 158 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 1/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 1/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 2/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 2/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 3/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 3/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
'@
$tmRef['P02M'] = @'
{at= ; calc=12.10 ; date= ; fam=std ; h={0={k=1.1 ; kLearn=True ; kMeasured=True ; kSrc=mesure ; o=0 ; oRecal=0 ; phys=0 ; w=0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]} ; 1={k=0.95 ; kLearn=True ; kMeasured=True ; kSrc=mesure ; o=0 ; oRecal=0 ; phys=1 ; w=0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]}} ; heads=[0,1] ; id=<id> ; image=jeu.ipf ; mix=[] ; prot=[] ; rule=2 ; slow=True ; tracks=0 ; verdict=}
'@
$tmRef['P03'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P04'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu-melange.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu-melange.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu-melange.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P04J'] = @'
bouchon : mesure sur l image terminee
Écriture pour le lecteur cible 0 : courbe de cette disquette (lecteur A, tête 0 : courbe du lecteur × 1,10 (k 1,10 mesuré sur cette disquette), tête 1 : courbe du lecteur × 0,95 (k 0,95 mesuré sur cette disquette)) × facteur par cylindre de la calibration croisée A → 0 (courbes croisées A → 0 par tête (Standard 2 us, test fin, tête 0 du 02/11/2026 10:00, tête 1 du 02/11/2026 10:00, calcul v12.10)) ; tête 0 : facteur de 1,68 à 2,24, médiane 1,74 (c0-72 : hausse demandée par la disquette reportée pour un tiers selon le cylindre, pour deux tiers au même niveau sur ces cylindres) ; tête 1 : facteur de 2,08 à 2,83, médiane 2,17 (c0-72 : écart de la disquette à la courbe du lecteur reporté pour moitié en proportion, pour moitié en ns).
Précompensation adaptée à la longueur de 2 piste(s) : 0.0, 10.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 0 : cylindre 0, 36 → 50 ns ; tête 1 : cylindre 10, 66 → 75 ns.
Précompensation écrite par piste adaptée : piste 0.0 : 36 → 50 ns ; piste 10.1 : 66 → 75 ns.
Effacement haute fréquence avant l'écriture (disquette double densité, lecteur A) : pistes c=0-79:h=0-1, en 8 passes, puis écriture sans pré-effacement.
Écriture lente : 2 commande(s) gw write, tête 0 puis tête 1 ; precomp tête 0 : 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 ; tête 1 : 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320
Contrôle après écriture pour le lecteur cible 0 : relecture par le lecteur A, pas par le lecteur cible ; les pistes faibles pour le lecteur A sont réécrites (elles le sont très probablement aussi pour le lecteur 0).
Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 1,63, deux fois la pente mesurée sur l'image ; tête 1 : g = 1,53, deux fois la pente mesurée sur l'image.
Contrôle après écriture : relecture en flux de 160 piste(s) de l'image (3 tours).
Contrôle : 1 piste(s) protégée(s) contre la copie dans l'image IPF (densité non standard), non jugée(s) : ni réécrite(s) ni comptée(s) : 0.1. Seul le logiciel lancé sur sa machine dit si la protection fonctionne.
Contrôle complet : 160 piste(s) mesurée(s), 157 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 1/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 1/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 2/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 2/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 3/3 : 1.0, 40.1
Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 3/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
'@
$tmRef['P04M'] = @'
{at= ; calc=12.10 ; date= ; fam=std ; h={0={k=1.1 ; kLearn=True ; kMeasured=True ; kSrc=mesure ; o=0 ; oRecal=0 ; phys=0 ; w=0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]} ; 1={k=0.95 ; kLearn=True ; kMeasured=True ; kSrc=mesure ; o=0 ; oRecal=0 ; phys=1 ; w=0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]}} ; heads=[0,1] ; id=<id> ; image=jeu-melange.ipf ; mix=[0.0,10.1] ; prot=[0.1] ; rule=2 ; slow=True ; tracks=0 ; verdict=}
'@
$tmRef['P05'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu-melange.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu-melange.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu-melange.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P06'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=49:8=98:16=148:24=197:32=246:40=296:48=345:56=394:64=444:72=470 --tracks=h=0 "<img>\jeu-long.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=44:8=83:16=122:24=162:32=201:40=241:48=280:56=319:64=359:72=398 --tracks=h=1 "<img>\jeu-long.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=49:8=98:16=148:24=197:32=246:40=296:48=345:56=394:64=444:72=470 --tracks=c=1:h=0 "<img>\jeu-long.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=44:8=83:16=122:24=162:32=201:40=241:48=280:56=319:64=359:72=398 --tracks=c=40:h=1 "<img>\jeu-long.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=49:8=98:16=148:24=197:32=246:40=296:48=345:56=394:64=444:72=470 --tracks=c=1:h=0 "<img>\jeu-long.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=44:8=83:16=122:24=162:32=201:40=241:48=280:56=319:64=359:72=398 --tracks=c=40:h=1 "<img>\jeu-long.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=49:8=98:16=148:24=197:32=246:40=296:48=345:56=394:64=444:72=470 --tracks=c=1:h=0 "<img>\jeu-long.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=44:8=83:16=122:24=162:32=201:40=241:48=280:56=319:64=359:72=398 --tracks=c=40:h=1 "<img>\jeu-long.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu-long.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P07'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=0-79:h=0
write --drive=A --erase-empty --no-verify --precomp 0=51:8=92:16=133:24=174:32=216:40=257:48=298:56=339:64=380:72=400 --tracks=c=0-79:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=0-79:h=1
write --drive=A --erase-empty --no-verify --precomp 0=49:8=81:16=112:24=144:32=176:40=208:48=239:56=271:64=303:72=335:80=320 --tracks=c=0-79:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r1-0.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=0-79:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=0-79:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=0-79:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=0-79:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r2-0.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P08'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1:hswap
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=hswap:h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=hswap:h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1:hswap "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=1:h=0:hswap "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=40:h=1:hswap "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0:hswap "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1:hswap "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=1:h=0:hswap "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=40:h=1:hswap "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0:hswap "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1:hswap "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=1:h=0:hswap "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=40:h=1:hswap "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0:hswap "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1:hswap "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 0
'@
$tmRef['P09'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P10'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P11'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P12'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- references demandees : 0
'@
$tmRef['P13'] = @'
-- ecriture ; prechauffage c=0,10,19:h=1
8 x erase --drive=A --hfreq --tracks=c=0-19:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=0-19:h=1 "<img>\jeu.ipf"
-- controle de 20 pistes
read --drive=A --revs=3 --tracks=c=0-19:h=1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1,12:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=1,12:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1,12:h=1 "<tmp>\check-r1-0.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1,12:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=1,12:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1,12:h=1 "<tmp>\check-r2-0.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1,12:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=1,12:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1,12:h=1 "<tmp>\check-r3-0.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P14'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P15'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P16'] = @'
-- ecriture ; prechauffage aucun
erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=30:8=62:16=94:24=126:32=158:40=190:48=222:56=254:64=286:72=318 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=30:8=62:16=94:24=126:32=158:40=190:48=222:56=254:64=286:72=318 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=30:8=62:16=94:24=126:32=158:40=190:48=222:56=254:64=286:72=318 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=30:8=62:16=94:24=126:32=158:40=190:48=222:56=254:64=286:72=318 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=30:8=62:16=94:24=126:32=158:40=190:48=222:56=254:64=286:72=318 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=30:8=62:16=94:24=126:32=158:40=190:48=222:56=254:64=286:72=318 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=30:8=62:16=94:24=126:32=158:40=190:48=222:56=254:64=286:72=318 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P17'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=4:8=32:16=59:24=87:32=114:40=142:48=169:56=197:64=224:72=252 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=7:8=23:16=39:24=55:32=71:40=87:48=104:56=120:64=136:72=152 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=4:8=32:16=59:24=87:32=114:40=142:48=169:56=197:64=224:72=252 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=7:8=23:16=39:24=55:32=71:40=87:48=104:56=120:64=136:72=152 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=4:8=32:16=59:24=87:32=114:40=142:48=169:56=197:64=224:72=252 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=7:8=23:16=39:24=55:32=71:40=87:48=104:56=120:64=136:72=152 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=4:8=32:16=59:24=87:32=114:40=142:48=169:56=197:64=224:72=252 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=7:8=23:16=39:24=55:32=71:40=87:48=104:56=120:64=136:72=152 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P18'] = @'
-- ecriture ; prechauffage aucun
erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=6:8=30:16=54:24=78:32=102:40=126:48=150:56=174:64=198:72=222 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=6:8=30:16=54:24=78:32=102:40=126:48=150:56=174:64=198:72=222 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=6:8=30:16=54:24=78:32=102:40=126:48=150:56=174:64=198:72=222 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=6:8=30:16=54:24=78:32=102:40=126:48=150:56=174:64=198:72=222 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=6:8=30:16=54:24=78:32=102:40=126:48=150:56=174:64=198:72=222 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=6:8=30:16=54:24=78:32=102:40=126:48=150:56=174:64=198:72=222 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=6:8=30:16=54:24=78:32=102:40=126:48=150:56=174:64=198:72=222 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P19'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.adf"
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.adf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.adf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.adf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.adf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert --format=amiga.amigados "<img>\jeu.adf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P20'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=4:8=29:16=54:24=79:32=104:40=129:48=154:56=179:64=204:72=229 --tracks=h=0 "<img>\jeu.adf"
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=7:8=24:16=41:24=58:32=75:40=92:48=109:56=126:64=143:72=160 --tracks=h=1 "<img>\jeu.adf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=4:8=29:16=54:24=79:32=104:40=129:48=154:56=179:64=204:72=229 --tracks=c=1:h=0 "<img>\jeu.adf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=7:8=24:16=41:24=58:32=75:40=92:48=109:56=126:64=143:72=160 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=4:8=29:16=54:24=79:32=104:40=129:48=154:56=179:64=204:72=229 --tracks=c=1:h=0 "<img>\jeu.adf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=7:8=24:16=41:24=58:32=75:40=92:48=109:56=126:64=143:72=160 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=4:8=29:16=54:24=79:32=104:40=129:48=154:56=179:64=204:72=229 --tracks=c=1:h=0 "<img>\jeu.adf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=7:8=24:16=41:24=58:32=75:40=92:48=109:56=126:64=143:72=160 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert --format=amiga.amigados "<img>\jeu.adf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P21'] = @'
-- ecriture ; prechauffage c=0,10,20,30,39:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-1:h=0-1
write --drive=A --erase-empty --retries=10 --tracks=h=0 "<img>\jeu.scp"
write --drive=A --erase-empty --retries=10 --tracks=h=1 "<img>\jeu.scp"
-- controle de 4 pistes
read --drive=A --revs=3 --tracks=c=0-1:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0 "<img>\jeu.scp"
erase --drive=A --hfreq --tracks=c=1:h=1
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=1 "<img>\jeu.scp"
read --drive=A --revs=3 --tracks=c=1:h=0-1 "<tmp>\check-r1-0.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0 "<img>\jeu.scp"
erase --drive=A --hfreq --tracks=c=1:h=1
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=1 "<img>\jeu.scp"
read --drive=A --revs=3 --tracks=c=1:h=0-1 "<tmp>\check-r2-0.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0 "<img>\jeu.scp"
erase --drive=A --hfreq --tracks=c=1:h=1
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=1 "<img>\jeu.scp"
read --drive=A --revs=3 --tracks=c=1:h=0-1 "<tmp>\check-r3-0.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.scp" "<tmp>\contenu-ref.scp"
'@
$tmRef['P22'] = @'
-- ecriture ; prechauffage aucun
erase --drive=A --hfreq --tracks=c=0-1:h=0-1
write --drive=A --erase-empty --retries=10 "<img>\jeu.scp"
-- controle de 4 pistes
read --drive=A --revs=3 --tracks=c=0-1:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0-1
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0-1 "<img>\jeu.scp"
read --drive=A --revs=3 --tracks=c=1:h=0-1 "<tmp>\check-r1-0.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0-1
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0-1 "<img>\jeu.scp"
read --drive=A --revs=3 --tracks=c=1:h=0-1 "<tmp>\check-r2-0.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0-1
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0-1 "<img>\jeu.scp"
read --drive=A --revs=3 --tracks=c=1:h=0-1 "<tmp>\check-r3-0.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.scp" "<tmp>\contenu-ref.scp"
'@
$tmRef['P23'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 0
'@
$tmRef['P24'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P25'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
8 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu-melange.ipf"
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu-melange.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu-melange.ipf" "<tmp>\contenu-ref.scp"
'@
# =====================================================================================================================
# Harnais
$utf8b = New-Object System.Text.UTF8Encoding($true)
$tAsgA = [System.Management.Automation.Language.AssignmentStatementAst]
$tFnA = [System.Management.Automation.Language.FunctionDefinitionAst]
function Get-Ast([string]$file) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $file : $(@($er)[0].Message)" }
    return $a
}
function Export-TmFunctions([string]$file, [string[]]$names, [string]$tag) {
    # Fonctions nommees d un fichier, ecrites telles quelles dans un fichier de travail a charger ; absente : erreur
    $all = @((Get-Ast $file).FindAll({ param($x) $x -is $tFnA }, $false))
    $txt = @(foreach ($n in $names) {
        $f = @($all | Where-Object { $_.Name -ceq $n })
        if ($f.Count -ne 1) { throw "fonction $n introuvable dans $file" }
        $f[0].Extent.Text
    })
    $p = Join-Path $here "gen-$tag.ps1"
    [System.IO.File]::WriteAllText($p, (($txt -join "`r`n`r`n") + "`r`n"), $utf8b)
    return $p
}
$fFk = Join-Path $PSScriptRoot 'logic-cible-facteur.ps1'
. (Export-TmFunctions $fFk @('Get-FkMod', 'Write-FkGen', 'New-FkGen', 'Set-FkStubs', 'New-FkCurve', 'Reset-FkState', 'Set-FkBrand') 'harnais')
. (Export-TmFunctions (Join-Path $PSScriptRoot 'logic-controle-contenu.ps1') @('Set-CcBE32', 'New-CcIpf', 'New-CcTrk') 'ipf')
. (Export-TmFunctions (Join-Path $PSScriptRoot 'logic-fichier-ecrit.ps1') @('New-FeFlux', 'ConvertTo-FeBe', 'Get-FeSum', 'Set-FeU32', 'New-FeScp', 'Get-FeLoopSum') 'scp')
$fkCtl = @()   # liste des controles de 540 dont New-FkGen garde le texte : lue dans le meme fichier
foreach ($s in (Get-Ast $fFk).EndBlock.Statements) {
    if ($s -is $tAsgA -and $s.Left.Extent.Text -ceq '$fkCtl') { $fkCtl = @($s.Right.FindAll({ param($x) $x -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) | ForEach-Object { [string]$_.Value }) }
}
foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Wt 'src\modules') -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }

$script:FkTrace = New-Object System.Collections.Generic.List[string]
$script:FkLog = New-Object System.Collections.Generic.List[string]
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel; $status = New-Object System.Windows.Forms.StatusStrip
$g = New-FkGen $Wt 'tm'
$script:AppDir = $here
. $g.State
. $g.Fn
Set-FkStubs
# Vraie New-WriteCheck remise a la place de son bouchon, puis bouchons propres a ce test
. (Export-TmFunctions (Get-FkMod $Wt '170') @('New-WriteCheck') 'controle')
function Invoke-NextChainStep { }
function Start-WriteWarmup([string]$tspec, [bool]$noWarm) { $script:TmWarm = $tspec }
function Set-QualityPending([string]$w) { }
function Set-QualityRunText([string]$t) { }
function Enter-CheckTab { }
function Complete-WriteCheck([switch]$GwError) { $script:TmEnd = 'termine' }
function Stop-WriteCheck([switch]$GwError, [switch]$Erasing) { $script:TmEnd = 'arrete' }
function Start-ContentRef($rep) {
    # gw convert jamais lance : arguments demandes releves ; comparaison dite en defaut, sans effet sur les commandes
    if (-not $rep) { return }
    $a = Get-ContentRefArgs $rep
    if ($null -eq $a) { $rep.Content = $null; return }
    $script:TmConv.Add(($a -join ' '))
    $rep.Content = @{ Path = ''; Proc = $null; Why = 'essai'; Ref = $null; Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = [bool]$rep.ByContent; Gap = @{} }
}
function Get-TmPatternFiles {
    # Fichiers de la table par motif (motif-ref, motif-ecrit) presents dans le dossier temporaire : aucun attendu sans table
    return @(Get-ChildItem -LiteralPath $script:TempDir -Filter 'motif*' | Sort-Object Name | ForEach-Object { $_.Name })
}
function Read-ScpFile([string]$path, [switch]$NoIndexZone, $JoinRef = $null) {
    # Etat de chaque piste relue : « faible » pour les deux pistes choisies, « saine » sinon ; tout dans le premier fichier
    $o = @{}
    if ($path -cne [string]@($script:Rep.Scps)[0]) { return $o }
    $ks = if ([int]$script:Rep.Round -eq 0) { @($script:Rep.Scope.Keys) } else { @($script:Rep.Weak) }
    foreach ($k in $ks) { $o[[int](Get-TrackKeyOrder $k)] = $(if ($script:TmWeak -contains [string]$k) { 'faible' } else { 'saine' }) }
    return $o
}
function Get-TrackMetrics($st) {
    # Rapports non mesures : aucune zone a corriger, sauf cas « zones » (asymetrie relue nulle, loin de l attendu)
    $r3 = [double]::NaN; $r4 = [double]::NaN; if ($script:TmZones) { $r3 = 1.5; $r4 = 2.0 }
    $m = @{ Bad = $false; Missing = $false; J = 0.0; R3 = $r3; R4 = $r4; Ooc = 0.0; Dr = 0.0; Cell = 2000.0; Stab = 0.0; Asym = 0.0; Score = 10; Level = 0; Weak = $false; Unjudged = $false; CopyDefect = $false
            ZoneOoc = 0; StructOoc = 0; StructOver = 0; ZoneFarNs = 0; StabFallback = $false }
    if (@($st).Count -eq 0) { $m.Bad = $true; $m.Level = 2; return $m }
    if ([string]$st -eq 'faible') { $m.Level = 1; $m.Ooc = 1.0 }
    return $m
}
$script:Lang = 'fr'
$script:UiReady = $false; $script:ScpStatsOk = $true
. $g.U500
. $g.U510
. $g.U520
. $g.U540
. $g.Def
$tabW.Font = $form.Font
Set-WriteTabLayout
Invoke-FkDefaults
$script:UiReady = $true
$script:TempDir = Join-Path $here 'temp'
$script:GwExe = Join-Path $here 'aucun-gw'

# --- Images fabriquees
$img = Join-Path $here 'img'
foreach ($d in $img, $script:TempDir) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force }; [void](New-Item -ItemType Directory -Path $d -Force) }
$imAdf = Join-Path $img 'jeu.adf'; [System.IO.File]::WriteAllBytes($imAdf, (New-Object byte[] 901120))
function New-TmIpf([string]$name, [int]$bits, [hashtable]$over = @{}) {
    # 80 cylindres, deux tetes, 11 blocs, blanc de piste a cheval sur l index ; $over : piste -> piste de remplacement
    $t = @(for ($c = 0; $c -lt 80; $c++) { foreach ($h in 0, 1) { if ($over.ContainsKey("$c.$h")) { $over["$c.$h"] } else { New-CcTrk $c $h 2 $bits } } })
    $p = Join-Path $img $name; New-CcIpf $p $t; return $p
}
$imStd = New-TmIpf 'jeu.ipf' 101344
$imLong = New-TmIpf 'jeu-long.ipf' 106344
# Melange : 0.0 longue, 0.1 de densite 3 (protection), 10.1 un peu longue, 20.0 avec des donnees a l index
$imMix = New-TmIpf 'jeu-melange.ipf' 101344 @{ '0.0' = (New-CcTrk 0 0 2 106344); '0.1' = (New-CcTrk 0 1 3 101344); '10.1' = (New-CcTrk 10 1 2 103844); '20.0' = (New-CcTrk 20 0 2 101344 11 300) }
$script:Rnd = New-Object System.Random 1215
$ft = @{}; foreach ($tn in 0, 1, 2, 3) { $a = New-FeFlux 400; $b = New-FeFlux 400; $ft[$tn] = @($a, $b) }
$imScp = Join-Path $img 'jeu.scp'; [System.IO.File]::WriteAllBytes($imScp, (New-FeScp $ft 2))

# --- Courbes : paliers de 8 cylindres (profils courts, donc lisibles dans les textes figes)
function Get-TmStep([int]$a, [int]$b) { return , [int[]]@(for ($c = 0; $c -lt 80; $c++) { $a + $b * [int][math]::Floor($c / 8) }) }
function Set-TmCurves([bool]$own) {
    # Propres de A et croisees A -> 0, communes et par tete ; long : motif de 106 344 bits
    $script:DriveCurves = @{}
    $l = @{ 'A>0|std' = @('A>0', 30, 32, 101344); 'A>0|std_h0' = @('A>0', 25, 40, 101344); 'A>0|std_h1' = @('A>0', 35, 33, 101344)
            'A>0|long' = @('A>0', 40, 40, 106344); 'A>0|long_h0' = @('A>0', 35, 48, 106344); 'A>0|long_h1' = @('A>0', 45, 41, 106344) }
    if ($own) {
        $l += @{ 'A|std' = @('A', 6, 24, 101344); 'A|std_h0' = @('A', 4, 25, 101344); 'A|std_h1' = @('A', 7, 17, 101344)
                 'A|long' = @('A', 12, 30, 106344); 'A|long_h0' = @('A', 10, 31, 106344); 'A|long_h1' = @('A', 13, 23, 106344) }
    }
    foreach ($k in @($l.Keys)) {
        $dt = '01/11/2026 10:00'; if ([string]$l[$k][0] -ceq 'A>0') { $dt = '02/11/2026 10:00' }
        $cv = New-FkCurve ([string]$l[$k][0]) (Get-TmStep ([int]$l[$k][1]) ([int]$l[$k][2])) $dt
        $cv['Bits'] = [int]$l[$k][3]; $script:DriveCurves[$k] = $cv
    }
    Sync-PrecompCurves
}

# --- Grille. Tgt : lecteur cible 0 ; NoOwn : sans courbes propres de A ; Mes : mesure sur l image avant l ecriture ; Reg :
# nom des reglages du cas (Set-TmCaseSettings), apres l ecriture « Soignee » par defaut (8 effacements)
$tmCases = @(
    @{ Id = 'P01'; T = 'IPF, soignee, lecteur cible, sans mesure'; Img = $imStd; Tgt = $true }
    @{ Id = 'P02'; T = 'IPF, soignee, lecteur cible, avec mesure de la disquette'; Img = $imStd; Tgt = $true; Mes = $true }
    @{ Id = 'P03'; T = 'IPF, soignee, lecteur cible, facteur de marque 1,25'; Img = $imStd; Tgt = $true; Reg = 'marque' }
    @{ Id = 'P04'; T = 'IPF aux pistes longues, protegee et a donnees a l index, lecteur cible, avec mesure'; Img = $imMix; Tgt = $true; Mes = $true }
    @{ Id = 'P05'; T = 'meme IPF, longueur des pistes non prise en compte'; Img = $imMix; Tgt = $true; Mes = $true; Reg = 'sans-longueur' }
    @{ Id = 'P06'; T = 'IPF de la famille longue, lecteur cible, avec mesure'; Img = $imLong; Tgt = $true; Mes = $true }
    @{ Id = 'P07'; T = 'IPF, lecteur cible, avec mesure, zones corrigees au controle'; Img = $imStd; Tgt = $true; Mes = $true; Zones = $true }
    @{ Id = 'P08'; T = 'IPF, lecteur cible, tetes echangees (hswap), facteur de marque 1,25'; Img = $imStd; Tgt = $true; Reg = 'hswap' }
    @{ Id = 'P09'; T = 'IPF, lecteur cible, avec mesure, « Sans verification »'; Img = $imStd; Tgt = $true; Mes = $true; Reg = 'sans-verif' }
    @{ Id = 'P10'; T = 'IPF, lecteur cible, avec mesure, 1 passe de reecriture'; Img = $imStd; Tgt = $true; Mes = $true; Reg = 'une-passe' }
    @{ Id = 'P11'; T = 'IPF, lecteur cible, avec mesure, 1 passe d effacement'; Img = $imStd; Tgt = $true; Mes = $true; Reg = 'un-effacement' }
    @{ Id = 'P12'; T = 'IPF, lecteur cible, sans controle apres ecriture'; Img = $imStd; Tgt = $true; Reg = 'sans-controle' }
    @{ Id = 'P13'; T = 'IPF, lecteur cible, champ Pistes c=0-19:h=1'; Img = $imStd; Tgt = $true; Reg = 'pistes' }
    @{ Id = 'P14'; T = 'IPF, lecteur cible, sans courbe propre du lecteur qui ecrit'; Img = $imStd; Tgt = $true; NoOwn = $true }
    @{ Id = 'P15'; T = 'IPF, lecteur cible, --precomp decoche'; Img = $imStd; Tgt = $true; Reg = 'sans-precomp' }
    @{ Id = 'P16'; T = 'IPF, lecteur cible, ecriture rapide'; Img = $imStd; Tgt = $true; Reg = 'rapide' }
    @{ Id = 'P17'; T = 'IPF, soignee, sans lecteur cible, avec mesure'; Img = $imStd; Tgt = $false; Mes = $true }
    @{ Id = 'P18'; T = 'IPF, ecriture rapide, sans lecteur cible'; Img = $imStd; Tgt = $false; Reg = 'rapide' }
    @{ Id = 'P19'; T = 'ADF, soignee, lecteur cible, avec mesure'; Img = $imAdf; Tgt = $true; Mes = $true }
    @{ Id = 'P20'; T = 'ADF, soignee, sans lecteur cible'; Img = $imAdf; Tgt = $false }
    @{ Id = 'P21'; T = 'copie de flux (SCP), soignee, lecteur cible'; Img = $imScp; Tgt = $true }
    @{ Id = 'P22'; T = 'copie de flux (SCP), ecriture rapide, sans lecteur cible'; Img = $imScp; Tgt = $false; Reg = 'rapide' }
    @{ Id = 'P23'; T = 'IPF, restauration en ecriture soignee, lecteur cible'; Img = $imStd; Tgt = $true; Reg = 'restauration' }
    @{ Id = 'P24'; T = 'IPF, Bibliotheque, ecriture soignee, lecteur cible, sans mesure'; Img = $imStd; Tgt = $true; Fn = 'slow' }
    # P09 : la comparaison du contenu remplace deja la verification de gw, la case n y change rien ; ici elle decide (0.1 protegee)
    @{ Id = 'P25'; T = 'IPF aux pistes longues, protegee et a donnees a l index, lecteur cible, avec mesure, « Sans verification »'; Img = $imMix; Tgt = $true; Mes = $true; Reg = 'sans-verif' }
)
function Set-TmCaseSettings([string]$name) {
    # Reglages propres a un cas de la grille ; nom inconnu : erreur
    switch ($name) {
        '' { }
        'marque' { Set-FkBrand 1.25 }
        'hswap' { Set-FkBrand 1.25; $txtWTracks.Text = 'hswap' }
        'sans-longueur' { Set-Setting 'trackLenFix' $false }
        'sans-verif' { $chkWNoVerify.Checked = $true }
        'une-passe' { $numWRepair.Value = 1 }
        'un-effacement' { Set-Setting 'eraseHfreqPasses' 1 }
        'sans-controle' { $chkWPostCheck.Checked = $false }
        'pistes' { $txtWTracks.Text = 'c=0-19:h=1' }
        'sans-precomp' { $chkWPrecomp.Checked = $false }
        'rapide' { $chkWSlow.Checked = $false }
        'restauration' { $script:Restore = @{ OnOriginal = $false; Saved = $null } }
        default { throw "reglages de cas inconnus : $name" }
    }
}
function New-TmStaleTable([string]$fam) {
    # Table complete des deux tetes, apprise avec des courbes croisees d une autre date
    $ns = ConvertTo-PatternNsText @(1..27 | ForEach-Object { 2.0 * ($_ - 14) }); $d = @{}; $n = @{}
    foreach ($h in 0, 1) { foreach ($z in 0..3) { $d["$h.$z"] = $ns; $n["$h.$z"] = ConvertTo-PatternCountText @(1..27 | ForEach-Object { 1000 }) } }
    return @{ V = 1; At = ''; Date = ''; Image = 'essai.ipf'; Calc = $script:CalibCalc; Rule = $script:TargetRule; XKey = @{ '0' = "$($fam)_h0"; '1' = "$($fam)_h1" }; XDate = @{ '0' = '01/01/2001 00:00'; '1' = '01/01/2001 00:00' }; OTab = @{ '0' = 0.0; '1' = 0.0 }
              R = (ConvertTo-PatternCoefText $script:PatternR); A = (ConvertTo-PatternCoefText $script:PatternA); B = (ConvertTo-PatternCoefText $script:PatternB); D = $d; N = $n; P = @{}; Base = @{}; Reads = 1 }
}
function Set-TmModeSettings([string]$name) {
    # Reglages d un mode de la grille ($tmModes), apres ceux du cas ; nom inconnu : erreur. Lots suivants : une ligne par mode
    switch ($name) {
        '' { }
        'decoche' { Set-Setting 'patternTable' $false }
        'coche' { Set-Setting 'patternTable' $true; $script:PatternTables = @{} }
        # table apprise, mais sur une courbe croisee refaite depuis : elle ne vaut plus
        'perimee' { Set-Setting 'patternTable' $true; $script:PatternTables = @{ 'A>0|std' = (New-TmStaleTable 'std'); 'A>0|long' = (New-TmStaleTable 'long') } }
        default { throw "mode inconnu : $name" }
    }
}
$tmFull = @('P01', 'P02', 'P04')   # cas dont le journal et la memoire sont figes aussi

function ConvertTo-TmText([string]$x) {
    # Chemins de l essai, jamais ceux du poste ; date et identifiant de la memoire retires
    return $x.Replace($img, '<img>').Replace($script:TempDir, '<tmp>') -replace 'W\d{14}', '<id>'
}
function Format-TmList($a) {
    # Commandes a la suite : « N x commande » pour N fois la meme
    $o = New-Object System.Collections.Generic.List[string]; $n = 0; $p = $null
    foreach ($x in @($a)) {
        if ($n -gt 0 -and $x -ceq $p) { $n++; continue }
        if ($n -gt 1) { $o.Add("$n x $p") } elseif ($n -eq 1) { $o.Add($p) }
        $p = $x; $n = 1
    }
    if ($n -gt 1) { $o.Add("$n x $p") } elseif ($n -eq 1) { $o.Add($p) }
    return $o.ToArray()
}
function Format-TmValue($v) {
    # Valeur en texte, independante de la version de PowerShell : cles triees, nombres en culture invariante
    if ($null -eq $v) { return 'null' }
    if ($v -is [System.Collections.IDictionary]) { return '{' + ((@($v.Keys | ForEach-Object { [string]$_ } | Sort-Object) | ForEach-Object { $_ + '=' + (Format-TmValue $v[$_]) }) -join ' ; ') + '}' }
    if ($v -is [string]) { return $v }
    if ($v -is [array]) { return '[' + ((@($v) | ForEach-Object { Format-TmValue $_ }) -join ',') + ']' }
    if ($v -is [double]) { return ([double]$v).ToString('0.######', [System.Globalization.CultureInfo]::InvariantCulture) }
    return [string]$v
}
function Invoke-TmCase($sc, [string]$Mode = '') {
    # Un cas : ecriture demandee, sa file, relectures du controle, reecritures. $Mode : nom des reglages du lot (apres ceux du cas)
    Reset-FkState
    Set-Setting 'eraseHfreqPasses' 8
    $txtWFile.Text = [string]$sc.Img; $cmbWFmt.SelectedIndex = 0
    if ([string]$sc.Img -ceq $imAdf) { $cmbWFmt.SelectedItem = 'amiga.amigados' }
    Set-TmCurves (-not $sc.NoOwn)
    if ($sc.Tgt) { $script:TargetDrives['A'] = '0' }
    $chkWSlow.Checked = $true; $chkWLevel.Checked = [bool]$sc.Mes; $cmbWLevelMode.SelectedIndex = 0
    $script:TmZones = [bool]$sc.Zones
    Set-TmCaseSettings ([string]$sc.Reg)
    Set-TmModeSettings $Mode
    Update-WLevelUi
    $script:FkTrace.Clear(); $script:FkLog.Clear(); $script:TmWarm = ''; $script:TmEnd = ''
    $script:TmConv = New-Object System.Collections.Generic.List[string]
    $script:WriteQueue.Clear(); $script:Chain.Clear(); $script:WriteArgs = $null; $script:Rep = $null; $script:TargetWritePending = $null
    $script:WriteTracks = @{}; $script:WriteRetries = @{}
    $o = New-Object System.Collections.Generic.List[string]; $mem = 'aucune'
    try {
        if ($sc.Fn -ceq 'slow') { Start-PresetWrite 'slow' } elseif ($script:Restore) { Start-ImageWrite } else { Start-WriteTabWrite }
        $q = @($script:WriteQueue.ToArray() | ForEach-Object { @($_) -join ' ' })
        if ($script:WriteArgs) { $q += (@($script:WriteArgs) -join ' ') }
        $q += @($script:FkTrace | Where-Object { $_.StartsWith('gw ') } | ForEach-Object { $_.Substring(3) })
        $o.Add("-- ecriture ; prechauffage $(if ($script:TmWarm) { $script:TmWarm } else { 'aucun' })")
        foreach ($x in @(Format-TmList $q)) { $o.Add($x) }
        if ($script:TargetWritePending) { $mem = Format-TmValue (ConvertTo-TargetWriteMemCfg $script:TargetWritePending) }
        if ($script:Rep) {
            Start-WriteCheck
            $sk = @($script:Rep.Scope.Keys)
            $script:TmWeak = @(@('1.0', '40.1', '1.1', '12.1') | Where-Object { $sk -contains $_ } | Select-Object -First 2)
            $o.Add("-- controle de $($sk.Count) pistes")
            foreach ($i in 0..9) {
                if ($i -gt 0) {
                    foreach ($f in @($script:Rep.Scps)) { [System.IO.File]::WriteAllBytes([string]$f, [byte[]]@()) }
                    Invoke-WriteCheckAnalysis
                    if ($script:TmEnd) { $o.Add("-- controle $($script:TmEnd)"); break }
                    $o.Add("-- passe $($script:Rep.Round)")
                }
                foreach ($x in @(Format-TmList @($script:Rep.Pending.ToArray() | ForEach-Object { @($_) -join ' ' }))) { $o.Add($x) }
            }
        }
        $o.Add("-- references demandees : $($script:TmConv.Count)")
        foreach ($x in $script:TmConv) { $o.Add($x) }
        foreach ($x in @(Get-TmPatternFiles)) { $o.Add("-- fichier de table : $x"); Remove-Item -LiteralPath (Join-Path $script:TempDir $x) -Force }
    } catch { $o.Add("ERREUR $($_.Exception.Message) $($_.InvocationInfo.PositionMessage)") }
    $script:Restore = $null
    return @{ F = @($o | ForEach-Object { ConvertTo-TmText $_ }); J = @($script:FkLog | ForEach-Object { ConvertTo-TmText $_ }); M = @(ConvertTo-TmText $mem) }
}
function Compare-TmText([string[]]$want, [string[]]$got) {
    # '' si les deux suites sont identiques, a la chaine et a l ordre pres ; sinon la premiere ligne differente
    $n = [math]::Max($want.Count, $got.Count)
    for ($i = 0; $i -lt $n; $i++) {
        $a = if ($i -lt $want.Count) { $want[$i] } else { '(rien)' }; $b = if ($i -lt $got.Count) { $got[$i] } else { '(rien)' }
        if ($a -cne $b) { return "ligne $($i + 1) : attendu « $a » ; obtenu « $b »" }
    }
    return ''
}
function Get-TmRef([string]$id) { if (-not $tmRef.Contains($id)) { return , [string[]]@('(aucun texte fige)') }; return , [string[]]@(([string]$tmRef[$id]) -split "`r?`n") }
function Measure-TmCmd([string[]]$l) {
    # Nombre de commandes gw d un texte (« N x » compte N), gw convert non compris
    $n = 0
    foreach ($x in $l) { if ($x -match '^(?:(\d+) x )?(erase|write|read) ') { $n += $(if ($Matches[1]) { [int]$Matches[1] } else { 1 }) } }
    return $n
}

# =====================================================================================================================
# Modes de la grille. Aujourd hui : le code tel qu il est. Lots suivants : reglage decoche, puis coche sans table valable
# (Reg : nom pour Set-TmModeSettings ; Full : journal et memoire compares aussi, reglage absent ou decoche)
$tmModes = @( @{ Id = ''; T = 'reglage absent'; Reg = ''; Full = $true }
              @{ Id = 'D-'; T = 'table par motif decochee'; Reg = 'decoche'; Full = $true }
              @{ Id = 'C-'; T = 'table par motif cochee, aucune table'; Reg = 'coche'; Full = $false }
              @{ Id = 'O-'; T = 'table par motif cochee, table perimee'; Reg = 'perimee'; Full = $false } )
$rel = New-Object System.Collections.Generic.List[string]
foreach ($md in $tmModes) {
    "--- $($md.T)"
    foreach ($sc in $tmCases) {
        $r = Invoke-TmCase $sc $md.Reg
        $parts = @('F'); if ($md.Full -and $tmFull -contains $sc.Id) { $parts += 'J', 'M' }
        foreach ($p in $parts) {
            $id = "$($sc.Id)$(if ($p -cne 'F') { $p })"
            $rel.Add("== $($md.Id)$id"); foreach ($x in $r[$p]) { $rel.Add($x) }
            $dif = Compare-TmText (Get-TmRef $id) $r[$p]
            $what = switch ($p) { 'F' { "$(Measure-TmCmd $r.F) commandes" } 'J' { "journal, $(@($r.J).Count) lignes" } 'M' { 'memoire de l ecriture' } }
            Chk "$($md.Id)$id" ($dif -ceq '') "$($sc.T) ; $what ; ecart : $(if ($dif) { $dif } else { 'aucun' })"
        }
    }
}
[System.IO.File]::WriteAllText((Join-Path $here 'releve.txt'), (($rel.ToArray() -join "`r`n") + "`r`n"), $utf8b)

# T : la comparaison voit chaque sorte de difference
$w = Get-TmRef 'P02'
$iw = -1; for ($i = 0; $i -lt $w.Count; $i++) { if ($w[$i] -match '^write .*--precomp ') { $iw = $i; break } }
$t1 = [string[]]$w.Clone(); $t2 = [string[]]$w.Clone(); $t5 = [string[]]$w.Clone()
if ($iw -ge 0) {
    $v = [int][regex]::Match($w[$iw], '--precomp \S*=(\d+) ').Groups[1].Value
    $t1[$iw] = $w[$iw] -replace '(--precomp \S*=)\d+ ', "`${1}$($v + 1) "
    $t2[$iw] = $w[$iw + 1]; $t2[$iw + 1] = $w[$iw]
    $t5[1] = $w[1] -replace '^8 x ', '7 x '
}
$tBad = @()
if ($iw -lt 0) { $tBad += 'aucune ecriture avec --precomp dans P02' }
if ((Compare-TmText $w $t1) -ceq '') { $tBad += 'un ns de plus' }
if ((Compare-TmText $w $t2) -ceq '') { $tBad += 'deux commandes echangees' }
if ((Compare-TmText $w ([string[]]@($w | Select-Object -Skip 1))) -ceq '') { $tBad += 'une ligne en moins' }
if ((Compare-TmText $w ([string[]](@($w) + 'convert')))-ceq '') { $tBad += 'une ligne en trop' }
if ((Compare-TmText $w $t5) -ceq '') { $tBad += 'un effacement en moins' }
if ((Compare-TmText $w $w) -cne '') { $tBad += 'texte identique' }
Chk 'T1' ($tBad.Count -eq 0) "la comparaison voit un ns de plus, deux commandes echangees, une ligne en moins ou en trop, un effacement en moins, et accepte le texte identique ; non vus : $(if ($tBad.Count) { $tBad -join ', ' } else { 'aucun' })"

# T2 : un fichier de table laisse dans le dossier temporaire est vu
$t2a = @(Get-TmPatternFiles); $t2f = Join-Path $script:TempDir 'motif-ref.scp'
[System.IO.File]::WriteAllText($t2f, 'essai'); $t2b = @(Get-TmPatternFiles); Remove-Item -LiteralPath $t2f -Force
Chk 'T2' ($t2a.Count -eq 0 -and ($t2b -join ',') -ceq 'motif-ref.scp') "fichiers de table dans le dossier temporaire apres la grille : $($t2a.Count) ; fichier pose par l essai, vu : $($t2b -join ', ')"

# T3 : fonctions de l application qui lancent un processus. Une de plus : la bouchonner ici d abord (voir l en-tete)
$t3 = @(foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Wt 'src\modules') -Filter '*.ps1')) {
    if ([System.IO.File]::ReadAllText($f.FullName) -notmatch 'ProcessStartInfo|Process\]::Start|Start-Process') { continue }
    foreach ($d in @((Get-Ast $f.FullName).FindAll({ param($x) $x -is $tFnA }, $true))) { if ($d.Extent.Text -match 'ProcessStartInfo|Process\]::Start|Start-Process') { $d.Name } }
})
$t3 = (@($t3 | Sort-Object -Unique) -join ', ')
Chk 'T3' ($t3 -ceq 'Open-Help, Open-LibDoc, Start-ContentRef, Start-Gw') "fonctions qui lancent un processus : $t3 (aide, document, conversion du controle, gw)"

"=== bilan logic-table-motif-ecriture : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
