param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3, etape 12, lot 0 : reference de non-regression de la table par motif (reglage patternTable, a venir).
# COMMIT DE REFERENCE : 4db9e1e. Les textes figes plus bas ont ete releves sur le code de ce commit, avant tout changement
# de l etape 12. Ils ne se modifient pas pour faire passer un lot : une difference est une regression, ou une decision a
# justifier ici, cas par cas.
# 12.15 rc3, etape 12g (decision justifiee ici) : a partir de 8 passes d effacement, la premiere moitie se fait sans --hfreq
# (Get-ErasePassSplit, 150). Files figees d une ecriture a 8 passes : les quatre premieres commandes erase perdent --hfreq, et
# la ligne de journal de l effacement (P01J, P02J, P04J) dit ce partage. Effacement renforce des pistes difficiles (reglage
# hardErase, coche par defaut ; Get-HardErasePlan, 150 ; Invoke-WriteCheckAnalysis, 170) : quatre effacements simples et quatre
# haute frequence de la seule piste difficile en plus (P04, P05, P25), chaque reecriture du controle precedee de huit effacements
# simples puis huit haute frequence au lieu d un, et leurs lignes de journal. Rien d autre ne change : ecritures, --precomp,
# relectures et memoire (mise a jour et preuve par script).
#  F  file complete des commandes de chaque cas de la grille (effacements, ecritures avec leurs --precomp, relectures du
#     controle, reecritures de deux pistes faibles jusqu a la derniere passe, gw convert demande par le controle), comparee
#     ligne a ligne, a la chaine pres. Grille rejouee (lot 2) reglage absent, decoche (D-), coche sans table (C-) et coche
#     avec une table qui ne vaut plus (O-) : les MEMES textes ($tmModes).
#  J  lignes de journal, et M champs de la memoire de l ecriture pour le lecteur cible (forme de la configuration), de trois
#     cas : a comparer reglage decoche seulement.
#  T  la comparaison sait echouer : un ns change, une commande en trop, en moins, ou deux commandes echangees sont vus (T1) ;
#     un fichier motif-* laisse dans le dossier temporaire est vu (T2) ; liste fermee des fonctions qui lancent un processus (T3)
#  Lot 3, premiere moitie (chemin d une ecriture avec table, avant le controle) :
#  6V  table valable, mais ecriture hors de ses conditions : MEMES textes figes, et la raison au journal (ou rien)
#  6b  partage des pistes et ordre des commandes, champ Pistes, journal, memoire, controle prepare, ligne « Write all » lue
#      par la vraie Read-GwOutput, pistes directes et leurs raisons
#  9   dose des pistes a table (Args de Get-TargetTransferPlan, recalage de l apprentissage)
#  5c  fichiers temporaires : fichier perime, nom occupe, conversion en echec ou trop longue, arret, fin du controle, exception
# Le flux de reference est fabrique par ce test (faux processus de conversion) ; le bloc C# SCP de 030 est compile.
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
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P01J'] = @'
Écriture pour le lecteur cible 0 : courbe de cette disquette (lecteur A, tête 0 : courbe du lecteur × 1,00 (k 1 (aucune mesure de ce lecteur pour la marque « (non précisée) »)), tête 1 : courbe du lecteur × 1,00 (k 1 (aucune mesure de ce lecteur pour la marque « (non précisée) »))) × facteur par cylindre de la calibration croisée A → 0 (courbes croisées A → 0 par tête (Standard 2 us, test fin, tête 0 du 02/11/2026 10:00, tête 1 du 02/11/2026 10:00, calcul v12.10)) ; tête 0 : facteur de 1,68 à 2,24, médiane 1,74 ; tête 1 : facteur de 2,08 à 2,83, médiane 2,17.
Effacement avant l'écriture (disquette double densité, lecteur A) : pistes c=0-79:h=0-1, en 8 passes, 4 en effacement simple puis 4 en effacement haute fréquence, puis écriture sans pré-effacement.
Écriture lente : 2 commande(s) gw write, tête 0 puis tête 1 ; precomp tête 0 : 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 ; tête 1 : 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332
Vérification du contenu par l'application : chaque piste relue par le contrôle est comparée à l'image ; une piste différente est réécrite, puis relue et comparée de nouveau ; encore différente après la dernière passe, elle est déclarée illisible. gw ne vérifie pas l'écriture (--no-verify) : sa vérification, qui réessaie jusqu'à une lecture réussie, accepterait une piste qui ne se relit pas de façon fiable.
Contrôle après écriture pour le lecteur cible 0 : relecture par le lecteur A, pas par le lecteur cible ; les pistes faibles pour le lecteur A sont réécrites (elles le sont très probablement aussi pour le lecteur 0).
Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 1,70 par défaut, pente non mesurée ; tête 1 : g = 1,70 par défaut, pente non mesurée.
Contrôle après écriture : relecture en flux de 160 piste(s) de l'image (3 tours).
Contrôle complet : 160 piste(s) mesurée(s), 158 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 1/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 1/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 2/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 2/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 3/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 3/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
'@
$tmRef['P01M'] = @'
{at= ; calc=12.10 ; date= ; fam=std ; h={0={k=1 ; kLearn=False ; kMeasured=False ; kSrc=defaut ; o=0 ; oRecal=0 ; phys=0 ; w=0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]} ; 1={k=1 ; kLearn=False ; kMeasured=False ; kSrc=defaut ; o=0 ; oRecal=0 ; phys=1 ; w=0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]}} ; heads=[0,1] ; id=<id> ; image=jeu.ipf ; mix=[] ; prot=[] ; rule=2 ; slow=True ; tracks=0 ; verdict=}
'@
$tmRef['P02'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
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
Effacement avant l'écriture (disquette double densité, lecteur A) : pistes c=0-79:h=0-1, en 8 passes, 4 en effacement simple puis 4 en effacement haute fréquence, puis écriture sans pré-effacement.
Écriture lente : 2 commande(s) gw write, tête 0 puis tête 1 ; precomp tête 0 : 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 ; tête 1 : 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320
Vérification du contenu par l'application : chaque piste relue par le contrôle est comparée à l'image ; une piste différente est réécrite, puis relue et comparée de nouveau ; encore différente après la dernière passe, elle est déclarée illisible. gw ne vérifie pas l'écriture (--no-verify) : sa vérification, qui réessaie jusqu'à une lecture réussie, accepterait une piste qui ne se relit pas de façon fiable.
Contrôle après écriture pour le lecteur cible 0 : relecture par le lecteur A, pas par le lecteur cible ; les pistes faibles pour le lecteur A sont réécrites (elles le sont très probablement aussi pour le lecteur 0).
Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 1,63, deux fois la pente mesurée sur l'image ; tête 1 : g = 1,53, deux fois la pente mesurée sur l'image.
Contrôle après écriture : relecture en flux de 160 piste(s) de l'image (3 tours).
Contrôle complet : 160 piste(s) mesurée(s), 158 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 1/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 1/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 2/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 2/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 3/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 3/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
'@
$tmRef['P02M'] = @'
{at= ; calc=12.10 ; date= ; fam=std ; h={0={k=1.1 ; kLearn=True ; kMeasured=True ; kSrc=mesure ; o=0 ; oRecal=0 ; phys=0 ; w=0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]} ; 1={k=0.95 ; kLearn=True ; kMeasured=True ; kSrc=mesure ; o=0 ; oRecal=0 ; phys=1 ; w=0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]}} ; heads=[0,1] ; id=<id> ; image=jeu.ipf ; mix=[] ; prot=[] ; rule=2 ; slow=True ; tracks=0 ; verdict=}
'@
$tmRef['P03'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P04'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0:h=1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu-melange.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu-melange.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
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
Effacement avant l'écriture (disquette double densité, lecteur A) : pistes c=0-79:h=0-1, en 8 passes, 4 en effacement simple puis 4 en effacement haute fréquence, puis écriture sans pré-effacement.
Écriture lente : 2 commande(s) gw write, tête 0 puis tête 1 ; precomp tête 0 : 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 ; tête 1 : 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320
Contrôle après écriture pour le lecteur cible 0 : relecture par le lecteur A, pas par le lecteur cible ; les pistes faibles pour le lecteur A sont réécrites (elles le sont très probablement aussi pour le lecteur 0).
Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 1,63, deux fois la pente mesurée sur l'image ; tête 1 : g = 1,53, deux fois la pente mesurée sur l'image.
Contrôle après écriture : relecture en flux de 160 piste(s) de l'image (3 tours).
Contrôle : 1 piste(s) protégée(s) contre la copie dans l'image IPF (densité non standard), non jugée(s) : ni réécrite(s) ni comptée(s) : 0.1. Seul le logiciel lancé sur sa machine dit si la protection fonctionne.
Contrôle complet : 160 piste(s) mesurée(s), 157 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 1/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 1/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 2/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 2/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
Réécriture des pistes faibles, passe 3/3 : 1.0, 40.1
Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0 ; c=40:h=1.
Remesure après réécriture 3/3 : 2 piste(s), 0 saine(s), 2 à surveiller : 1.0, 40.1, 0 critique(s) ou illisible(s).
'@
$tmRef['P04M'] = @'
{at= ; calc=12.10 ; date= ; fam=std ; h={0={k=1.1 ; kLearn=True ; kMeasured=True ; kSrc=mesure ; o=0 ; oRecal=0 ; phys=0 ; w=0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]} ; 1={k=0.95 ; kLearn=True ; kMeasured=True ; kSrc=mesure ; o=0 ; oRecal=0 ; phys=1 ; w=0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 ; xDate=02/11/2026 10:00 ; xKey=std ; zones=[]}} ; heads=[0,1] ; id=<id> ; image=jeu-melange.ipf ; mix=[0.0,10.1] ; prot=[0.1] ; rule=2 ; slow=True ; tracks=0 ; verdict=}
'@
$tmRef['P05'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0:h=1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu-melange.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu-melange.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu-melange.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P06'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=49:8=98:16=148:24=197:32=246:40=296:48=345:56=394:64=444:72=470 --tracks=h=0 "<img>\jeu-long.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=44:8=83:16=122:24=162:32=201:40=241:48=280:56=319:64=359:72=398 --tracks=h=1 "<img>\jeu-long.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=49:8=98:16=148:24=197:32=246:40=296:48=345:56=394:64=444:72=470 --tracks=c=1:h=0 "<img>\jeu-long.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=44:8=83:16=122:24=162:32=201:40=241:48=280:56=319:64=359:72=398 --tracks=c=40:h=1 "<img>\jeu-long.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=49:8=98:16=148:24=197:32=246:40=296:48=345:56=394:64=444:72=470 --tracks=c=1:h=0 "<img>\jeu-long.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=44:8=83:16=122:24=162:32=201:40=241:48=280:56=319:64=359:72=398 --tracks=c=40:h=1 "<img>\jeu-long.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --precomp 0=49:8=98:16=148:24=197:32=246:40=296:48=345:56=394:64=444:72=470 --tracks=c=1:h=0 "<img>\jeu-long.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --retries=10 --precomp 0=44:8=83:16=122:24=162:32=201:40=241:48=280:56=319:64=359:72=398 --tracks=c=40:h=1 "<img>\jeu-long.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu-long.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P07'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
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
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P08'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1:hswap
4 x erase --drive=A --tracks=c=0-79:h=0-1:hswap
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=hswap:h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=hswap:h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1:hswap "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0:hswap
8 x erase --drive=A --hfreq --tracks=c=1:h=0:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=1:h=0:hswap "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1:hswap
8 x erase --drive=A --hfreq --tracks=c=40:h=1:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=40:h=1:hswap "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0:hswap "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1:hswap "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0:hswap
8 x erase --drive=A --hfreq --tracks=c=1:h=0:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=1:h=0:hswap "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1:hswap
8 x erase --drive=A --hfreq --tracks=c=40:h=1:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=40:h=1:hswap "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0:hswap "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1:hswap "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0:hswap
8 x erase --drive=A --hfreq --tracks=c=1:h=0:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=58:8=94:16=129:24=164:32=199:40=234:48=270:56=305:64=340:72=375 --tracks=c=1:h=0:hswap "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1:hswap
8 x erase --drive=A --hfreq --tracks=c=40:h=1:hswap
write --drive=A --erase-empty --retries=10 --precomp 0=41:8=96:16=138:24=181:32=224:40=267:48=309:56=352:64=395:72=400 --tracks=c=40:h=1:hswap "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0:hswap "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1:hswap "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 0
'@
$tmRef['P09'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P10'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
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
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P12'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --retries=10 --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --retries=10 --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- references demandees : 0
'@
$tmRef['P13'] = @'
-- ecriture ; prechauffage c=0,10,19:h=1
4 x erase --drive=A --tracks=c=0-19:h=1
4 x erase --drive=A --hfreq --tracks=c=0-19:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=0-19:h=1 "<img>\jeu.ipf"
-- controle de 20 pistes
read --drive=A --revs=3 --tracks=c=0-19:h=1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1,12:h=1
8 x erase --drive=A --hfreq --tracks=c=1,12:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=1,12:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1,12:h=1 "<tmp>\check-r1-0.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1,12:h=1
8 x erase --drive=A --hfreq --tracks=c=1,12:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=1,12:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1,12:h=1 "<tmp>\check-r2-0.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1,12:h=1
8 x erase --drive=A --hfreq --tracks=c=1,12:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=1,12:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1,12:h=1 "<tmp>\check-r3-0.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P14'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P15'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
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
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=4:8=32:16=59:24=87:32=114:40=142:48=169:56=197:64=224:72=252 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=7:8=23:16=39:24=55:32=71:40=87:48=104:56=120:64=136:72=152 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=4:8=32:16=59:24=87:32=114:40=142:48=169:56=197:64=224:72=252 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=7:8=23:16=39:24=55:32=71:40=87:48=104:56=120:64=136:72=152 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=4:8=32:16=59:24=87:32=114:40=142:48=169:56=197:64=224:72=252 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=7:8=23:16=39:24=55:32=71:40=87:48=104:56=120:64=136:72=152 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=4:8=32:16=59:24=87:32=114:40=142:48=169:56=197:64=224:72=252 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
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
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu.adf"
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu.adf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.adf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.adf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu.adf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=34:8=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert --format=amiga.amigados "<img>\jeu.adf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P20'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=4:8=29:16=54:24=79:32=104:40=129:48=154:56=179:64=204:72=229 --tracks=h=0 "<img>\jeu.adf"
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=7:8=24:16=41:24=58:32=75:40=92:48=109:56=126:64=143:72=160 --tracks=h=1 "<img>\jeu.adf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=4:8=29:16=54:24=79:32=104:40=129:48=154:56=179:64=204:72=229 --tracks=c=1:h=0 "<img>\jeu.adf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=7:8=24:16=41:24=58:32=75:40=92:48=109:56=126:64=143:72=160 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=4:8=29:16=54:24=79:32=104:40=129:48=154:56=179:64=204:72=229 --tracks=c=1:h=0 "<img>\jeu.adf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=7:8=24:16=41:24=58:32=75:40=92:48=109:56=126:64=143:72=160 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=4:8=29:16=54:24=79:32=104:40=129:48=154:56=179:64=204:72=229 --tracks=c=1:h=0 "<img>\jeu.adf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --format=amiga.amigados --precomp 0=7:8=24:16=41:24=58:32=75:40=92:48=109:56=126:64=143:72=160 --tracks=c=40:h=1 "<img>\jeu.adf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert --format=amiga.amigados "<img>\jeu.adf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P21'] = @'
-- ecriture ; prechauffage c=0,10,20,30,39:h=0-1
4 x erase --drive=A --tracks=c=0-1:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-1:h=0-1
write --drive=A --erase-empty --retries=10 --tracks=h=0 "<img>\jeu.scp"
write --drive=A --erase-empty --retries=10 --tracks=h=1 "<img>\jeu.scp"
-- controle de 4 pistes
read --drive=A --revs=3 --tracks=c=0-1:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0 "<img>\jeu.scp"
8 x erase --drive=A --tracks=c=1:h=1
8 x erase --drive=A --hfreq --tracks=c=1:h=1
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=1 "<img>\jeu.scp"
read --drive=A --revs=3 --tracks=c=1:h=0-1 "<tmp>\check-r1-0.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0 "<img>\jeu.scp"
8 x erase --drive=A --tracks=c=1:h=1
8 x erase --drive=A --hfreq --tracks=c=1:h=1
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=1 "<img>\jeu.scp"
read --drive=A --revs=3 --tracks=c=1:h=0-1 "<tmp>\check-r2-0.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --retries=10 --tracks=c=1:h=0 "<img>\jeu.scp"
8 x erase --drive=A --tracks=c=1:h=1
8 x erase --drive=A --hfreq --tracks=c=1:h=1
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
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=h=0 "<img>\jeu.ipf"
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=h=1 "<img>\jeu.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --precomp 0=25:8=65:16=105:24=145:32=185:40=225:48=265:56=305:64=345:72=385 --tracks=c=1:h=0 "<img>\jeu.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --precomp 0=35:8=68:16=101:24=134:32=167:40=200:48=233:56=266:64=299:72=332 --tracks=c=40:h=1 "<img>\jeu.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r3-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r3-1.scp"
-- controle termine
-- references demandees : 1
convert "<img>\jeu.ipf" "<tmp>\contenu-ref.scp"
'@
$tmRef['P25'] = @'
-- ecriture ; prechauffage c=0,10,20,30,40,50,60,70,79:h=0-1
4 x erase --drive=A --tracks=c=0:h=1
4 x erase --drive=A --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0-79:h=0-1
4 x erase --drive=A --hfreq --tracks=c=0:h=1
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=h=0 "<img>\jeu-melange.ipf"
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=h=1 "<img>\jeu-melange.ipf"
-- controle de 160 pistes
read --drive=A --revs=3 --tracks=c=0-79:h=0-1 "<tmp>\check-r0-0.scp"
-- passe 1
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r1-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r1-1.scp"
-- passe 2
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=34:8=66:10=75:11=66:16=97:24=129:32=161:40=193:48=224:56=256:64=288:72=320 --tracks=c=40:h=1 "<img>\jeu-melange.ipf"
read --drive=A --revs=3 --tracks=c=1:h=0 "<tmp>\check-r2-0.scp"
read --drive=A --revs=3 --tracks=c=40:h=1 "<tmp>\check-r2-1.scp"
-- passe 3
8 x erase --drive=A --tracks=c=1:h=0
8 x erase --drive=A --hfreq --tracks=c=1:h=0
write --drive=A --erase-empty --no-verify --retries=10 --precomp 0=50:1=36:8=77:16=118:24=159:32=201:40=242:48=283:56=324:64=365:72=400 --tracks=c=1:h=0 "<img>\jeu-melange.ipf"
8 x erase --drive=A --tracks=c=40:h=1
8 x erase --drive=A --hfreq --tracks=c=40:h=1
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
function New-TmProc([int]$code, [bool]$slow) {
    # Faux processus de conversion : rien n est lance ; attentes et arrets releves
    $p = New-Object PSObject -Property @{ Code = $code; Slow = $slow; Kills = 0; Waits = (New-Object System.Collections.Generic.List[int]); Freed = 0 }
    $p | Add-Member ScriptProperty ExitCode { $this.Code }
    $p | Add-Member ScriptProperty HasExited { (-not $this.Slow) -or $this.Kills -gt 0 }
    $p | Add-Member ScriptMethod WaitForExit { param($ms) $this.Waits.Add([int]$ms); return ((-not $this.Slow) -or $this.Kills -gt 0) }
    $p | Add-Member ScriptMethod Kill { $this.Kills++ }
    $p | Add-Member ScriptMethod Dispose { $this.Freed++ }
    return $p
}
$script:TmSrc = $null   # conversion simulee : @{ Src (fichier rendu, '' : aucun) ; Code ; Slow ; Date (date du fichier rendu) ; Throw (lancement refuse) }
function Start-PatternConvert([string]$image, [string]$ref) {
    # gw convert de la table par motif, jamais lance : arguments releves avec ceux du controle, fichier de reference copie
    $script:TmConv.Add("convert `"$image`" `"$ref`"")
    $r = $script:TmSrc; if (-not $r) { $r = @{ Src = ''; Code = 1 } }
    if ($r.Throw) { throw [string]$r.Throw }
    if ($r.Src) { [System.IO.File]::WriteAllBytes($ref, [System.IO.File]::ReadAllBytes([string]$r.Src)); if ($r.Date) { [System.IO.File]::SetLastWriteTimeUtc($ref, [datetime]$r.Date) } }
    $script:TmProc = New-TmProc ([int]$r.Code) ([bool]$r.Slow)
    return $script:TmProc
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
function New-TmTable([string]$fam) {
    # La meme, sur les courbes croisees en place : valable
    $e = New-TmStaleTable $fam; $e.XDate = @{ '0' = '02/11/2026 10:00'; '1' = '02/11/2026 10:00' }
    return $e
}
function Set-TmModeSettings([string]$name) {
    # Reglages d un mode de la grille ($tmModes), apres ceux du cas ; nom inconnu : erreur. Lots suivants : une ligne par mode
    switch ($name) {
        '' { $script:PatternTables = @{} }                 # absent de la configuration : son defaut
        'decoche' { Set-Setting 'patternTable' $false }
        'coche' { Set-Setting 'patternTable' $true; $script:PatternTables = @{} }
        # table apprise, mais sur une courbe croisee refaite depuis : elle ne vaut plus
        'perimee' { Set-Setting 'patternTable' $true; $script:PatternTables = @{ 'A>0|std' = (New-TmStaleTable 'std'); 'A>0|long' = (New-TmStaleTable 'long') } }
        # table valable des deux familles (lot 3) : courbes croisees de Set-TmCurves
        'valable' { Set-Setting 'patternTable' $true; $script:PatternTables = @{ 'A>0|std' = (New-TmTable 'std'); 'A>0|long' = (New-TmTable 'long') } }
        # etape 12i : table valable, mais comparaison du contenu suspendue (seance, image), profil force, ou table de l autre famille
        'suspendue' { Set-TmModeSettings 'valable'; $script:ContentOff = @{ '*' = $true } }
        'suspendue-image' { Set-TmModeSettings 'valable'; $script:ContentOff = @{}; $script:ContentOff[([string]$txtWFile.Text).ToLower()] = $true }
        'profil' { Set-TmModeSettings 'valable'; $cmbWProfile.SelectedIndex = 1 }
        'autre-famille' { Set-TmModeSettings 'valable'; [void]$script:PatternTables.Remove('A>0|std') }
        # table de la seule tete 0
        'une-tete' { Set-TmModeSettings 'valable'; foreach ($n in 'D', 'N', 'P') { foreach ($z in 0..3) { [void]$script:PatternTables['A>0|std'][$n].Remove("1.$z") } } }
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
function Invoke-TmCase($sc, [string]$Mode = '', [switch]$WriteOnly) {
    # Un cas : ecriture demandee, sa file, relectures du controle, reecritures. $Mode : nom des reglages du lot (apres ceux du
    # cas). -WriteOnly : arret une fois la file prete, fichiers de la table laisses en place ; $sc.Ts : champ Pistes du cas
    if ($script:PatternPlan) { Remove-PatternFiles }   # ecriture precedente laissee en place par -WriteOnly : son fichier est tenu ouvert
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
    if ($sc.Ts) { $txtWTracks.Text = [string]$sc.Ts }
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
        if ($script:Rep -and -not $WriteOnly) {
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
        if (-not $WriteOnly) { foreach ($x in @(Get-TmPatternFiles)) { $o.Add("-- fichier de table : $x"); Remove-Item -LiteralPath (Join-Path $script:TempDir $x) -Force } }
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
# (Reg : nom pour Set-TmModeSettings ; Full : journal et memoire compares aussi, reglage decoche). Etape 12i : le reglage est
# coche par defaut : absent de la configuration, il vaut coche sans table. Coche, le journal et la memoire figes se comparent
# aussi, moins ce que le reglage ajoute a dessein (Remove-TmPatAdd) ; decoche, ils se comparent tels quels
function Remove-TmPatAdd([string]$part, [string[]]$l) {
    # Journal : lignes « Table par motif ... » ; memoire : champ Pat, dose nulle (son absence est un ecart, commit d avant mis a part)
    if ($part -ceq 'J') { return , [string[]]@($l | Where-Object { -not $_.StartsWith('Table par motif ') }) }
    $rx = ' ; pat=\{kl=\{0=(True|False) ; 1=(True|False)\} ; q=0\}'
    if ($script:SettingDefs['patternTable'].Def -and "$l" -notmatch $rx) { return , [string[]]@('(champ Pat absent)') }
    return , [string[]]@($l | ForEach-Object { $_ -replace $rx, '' })
}
$tmModes = @( @{ Id = ''; T = 'reglage absent'; Reg = ''; Full = $true }
              @{ Id = 'D-'; T = 'table par motif decochee'; Reg = 'decoche'; Full = $true }
              @{ Id = 'C-'; T = 'table par motif cochee, aucune table'; Reg = 'coche'; Full = $true }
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
            $got = [string[]]@($r[$p]); if ($p -cne 'F' -and $md.Reg -cne 'decoche') { $got = Remove-TmPatAdd $p $got }
            $dif = Compare-TmText (Get-TmRef $id) $got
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
    $t5[1] = $w[1] -replace '^4 x ', '3 x '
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
Chk 'T3' ($t3 -ceq 'Open-Help, Open-LibDoc, Start-ContentRef, Start-Gw, Start-PatternConvert') "fonctions qui lancent un processus : $t3 (aide, document, conversion du controle, gw, conversion de la table)"

# =====================================================================================================================
# Lot 3, premiere moitie : ecriture avec la table
'--- table valable'
$cs = @((Get-Ast (Join-Path $Wt 'src\modules\030-csharp.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$gcs = Join-Path $here 'gen-scp.ps1'; [System.IO.File]::WriteAllText($gcs, $cs[0].Extent.Text, $utf8b); . $gcs
$tmPre = 'Table par motif'
function Get-TmLog([string]$start) { return @($script:FkLog | Where-Object { ([string]$_).StartsWith($start) }) }

# 6V : hors des conditions, table valable : texte fige du cas, et la raison ('' : aucune ligne)
$vCases = [ordered]@{ P08 = 'option hswap'; P09 = 'case « Sans vérification » cochée'; P10 = 'contrôle après écriture et au moins 2 passes'; P12 = 'contrôle après écriture et au moins 2 passes'; P14 = 'aucune courbe propre'; P15 = ''; P16 = 'écriture rapide (choisissez « Soignée » pour l''employer)'; P17 = ''; P18 = ''
                      P19 = ''; P20 = ''; P21 = ''; P22 = ''; P23 = ''; P25 = 'case « Sans vérification » cochée' }
foreach ($id in $vCases.Keys) {
    $sc = @($tmCases | Where-Object { $_.Id -ceq $id })[0]
    $r = Invoke-TmCase $sc 'valable'; $dif = Compare-TmText (Get-TmRef $id) $r.F
    $l = @(Get-TmLog $tmPre); $w = [string]$vCases[$id]
    $lok = if ($w) { $l.Count -eq 1 -and $l[0].StartsWith('Table par motif non employée : ') -and $l[0].Contains($w) } else { $l.Count -eq 0 }
    Chk "6V-$id" ($dif -ceq '' -and $lok) "$($sc.T) ; ecart : $(if ($dif) { $dif } else { 'aucun' }) ; journal : $(if ($l.Count) { $l -join ' | ' } else { 'rien' })"
}

# --- Flux de reference fabriques, a la facon de gw convert : deux tours au pas de 25 ns, premiere transition a une cellule
function New-TmK([int]$bits, [int]$lead) {
    # Longueurs en cellules : $lead intervalles de blanc (2 cellules) de part et d autre de l index, motif au milieu
    $l = New-Object System.Collections.Generic.List[int]; $m = 2, 2, 3, 2, 4, 3, 3, 2, 4, 4
    for ($i = 0; $i -lt $lead; $i++) { $l.Add(2) }
    $rest = $bits - 4 * $lead; $n = [int][math]::Floor($rest / 29) - 1; $left = $rest - 29 * $n
    for ($i = 0; $i -lt $n; $i++) { foreach ($v in $m) { $l.Add($v) } }
    if ($left % 2) { $l.Add(3); $left -= 3 }
    for ($i = 0; $i -lt $left / 2; $i++) { $l.Add(2) }
    for ($i = 0; $i -lt $lead; $i++) { $l.Add(2) }
    return , $l.ToArray()
}
function New-TmFlux([int[]]$k, [int]$bits) {
    # Deux tours en octets SCP : @{ B0 ; B1 ; N ; D0 ; D1 }
    $cell = 2e8 / $bits; $n = $k.Length; [long]$pos = 1; [long]$prev = 0; $o = @{ N = $n }
    foreach ($t in 0, 1) {
        $b = New-Object byte[] (2 * $n); [long]$sum = 0
        for ($i = 0; $i -lt $n; $i++) {
            if ($i -gt 0) { $pos += $k[$i] } elseif ($t -gt 0) { $pos += $k[0] }
            $e = [long][math]::Floor($pos * $cell / 25 + 0.5); $v = [int]($e - $prev); $prev = $e; $sum += $v
            $b[2 * $i] = [byte][math]::Floor($v / 256); $b[2 * $i + 1] = [byte]($v % 256)
        }
        $o["B$t"] = $b; $o["D$t"] = $sum
    }
    return $o
}
function New-TmRefFile([string]$name, $trk) {
    # $trk : 'c.h' -> @{ F (New-TmFlux) ; W (raccord, tics, 0 : index) ; One (un seul tour) }. En-tete, table, bloc WRSP, pistes
    $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms); $at = New-Object uint32[] 168; $sp = New-Object uint32[] 168
    $bw.Write([byte[]]@(83, 67, 80, 0, 128, 2, 0, 167, 3, 0, 0, 0, 0, 0, 0, 0)); $bw.Write((New-Object byte[] (672 + 692)))
    foreach ($k in @($trk.Keys)) {
        $x = $trk[$k]; $p = @([string]$k -split '\.'); $tn = 2 * [int]$p[0] + [int]$p[1]; $f = $x.F
        $at[$tn] = [uint32]$ms.Position; $sp[$tn] = [uint32]$x.W; $n1 = $(if ($x.One) { 0 } else { $f.N })
        $bw.Write([byte[]]@(84, 82, 75, $tn))
        $bw.Write([uint32]8000000); $bw.Write([uint32]$f.N); $bw.Write([uint32]28)
        $bw.Write([uint32]$(if ($x.One) { 0 } else { 8000000 })); $bw.Write([uint32]$n1); $bw.Write([uint32](28 + 2 * $f.N))
        $bw.Write([byte[]]$f.B0); if (-not $x.One) { $bw.Write([byte[]]$f.B1) }
    }
    [void]$ms.Seek(16, 'Begin'); foreach ($v in $at) { $bw.Write($v) }
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes('EXTS')); $bw.Write([uint32]684); $bw.Write([System.Text.Encoding]::ASCII.GetBytes('WRSP')); $bw.Write([uint32]676); $bw.Write([uint32]0)
    foreach ($v in $sp) { $bw.Write($v) }
    $bw.Flush(); $f2 = Join-Path $img $name; [System.IO.File]::WriteAllBytes($f2, $ms.ToArray()); $bw.Dispose(); return $f2
}
$bS = 101344; $bL = 106344
$fxS = New-TmFlux (New-TmK $bS 500) $bS          # 1 000 cellules de blanc, 2 ms environ, de chaque cote de l index
$fxN = New-TmFlux (New-TmK $bS 0) $bS            # donnees a l index
$fxL = New-TmFlux (New-TmK $bL 500) $bL
$fxX = New-TmFlux (New-TmK ($bS + 1) 500) $bS    # une cellule de trop
$fxO = New-TmFlux (New-TmK $bS 700) $bS          # autre contenu, memes longueurs de piste
function New-TmIpfOf([string]$name, $t) { $p = Join-Path $img $name; New-CcIpf $p $t; return $p }
$im6 = New-TmIpfOf 'six.ipf' @((New-CcTrk 0 0 2 $bS), (New-CcTrk 1 0 2 $bS), (New-CcTrk 1 1 3 $bS), (New-CcTrk 2 0 2 $bL), (New-CcTrk 2 1 2 $bS), (New-CcTrk 3 0 2 $bS))
$rf6 = New-TmRefFile 'six-ref.scp' @{ '0.0' = @{ F = $fxS; W = 0 }; '1.0' = @{ F = $fxS; W = 0 }; '1.1' = @{ F = $fxS; W = 0 }; '2.0' = @{ F = $fxL; W = 0 }; '2.1' = @{ F = $fxN; W = 0 }; '3.0' = @{ F = $fxS; W = 0 } }
$rfO = New-TmRefFile 'autre-ref.scp' @{ '0.0' = @{ F = $fxO; W = 0 }; '1.0' = @{ F = $fxO; W = 0 }; '3.0' = @{ F = $fxO; W = 0 } }
$sc6 = @{ Id = '6b'; T = '6 pistes'; Img = $im6; Tgt = $true; Mes = $true }
$tmF = '"<tmp>\motif-ecrit.scp"'; $tmDir = @{ '0.0' = 'cyl0'; '1.1' = 'den'; '2.0' = 'len'; '2.1' = 'gap' }
function Clear-TmFiles { if ($script:PatternPlan) { Remove-PatternFiles }; foreach ($x in @(Get-TmPatternFiles)) { Remove-Item -LiteralPath (Join-Path $script:TempDir $x) -Force } ; $script:PatternPlan = $null }
function Get-TmCmds($r) { return , [string[]]@($r.F | Where-Object { $_ -match '^(\d+ x )?(erase|write) ' }) }
function Get-TmWant([string[]]$off, $dir, $flux) {
    # Commandes attendues, tirees de celles du reglage decoche : $dir, $flux : tete -> liste c= ('' : aucune commande)
    $o = @(); $nr = "--retries=$([int]$numWRetries.Value)"
    foreach ($c in $off) {
        if ($c -notmatch '^write .* --tracks=(?:c=[^:]*:)?h=(\d) ') { $o += $c; continue }
        $h = [int]$Matches[1]; $c = $c -replace '--no-verify', $nr
        if ($dir[$h]) { $o += ($c -replace '--tracks=\S+', "--tracks=c=$($dir[$h]):h=$h") }
        if ($flux[$h]) { $o += ((($c -replace ' --precomp \S+', '') -replace '--tracks=\S+', "--tracks=c=$($flux[$h]):h=$h") -replace '"[^"]*"$', $tmF) }
    }
    return , [string[]]$o
}
function Get-TmDirect { $o = @{}; if ($script:PatternPlan) { foreach ($k in $script:PatternPlan.Direct.Keys) { $o[$k] = $script:PatternPlan.Direct[$k] } }; return (Format-TmValue $o) }

# 6b : partage et ordre
$script:TmSrc = @{ Src = $rf6; Code = 0 }
$rOff = Invoke-TmCase $sc6 'decoche' -WriteOnly; $cOff = Get-TmCmds $rOff; $jOff = $script:FkLog.ToArray(); $spOff = $script:WriteSplice
$zfOff = [bool]$script:Rep.ZoneFix; $mxOff = Format-TmValue $script:Rep.AsymMix; $klOff = [bool]$script:TargetWritePending.H['0'].KLearn; $cvOff = @($script:TmConv).Count
# Etape 12u : table de la seule tete 0 : la correction d une tete entiere est suspendue aussi pour l autre, sans rien decocher
$hf6 = [bool]$script:Rep.HeadFix; [void](Invoke-TmCase $sc6 'une-tete' -WriteOnly); $ht6 = "$(if ($script:PatternPlan) { @($script:PatternPlan.Tracks.Keys | Sort-Object) -join ',' }) $([bool](Get-Setting 'targetHeadFix')) $([bool]$script:Rep.HeadFix) $([bool]$script:Rep.ZoneFix)"; Clear-TmFiles
$r6 = Invoke-TmCase $sc6 'valable' -WriteOnly; $c6 = Get-TmCmds $r6; $rep6 = $script:Rep; $mem6 = $script:TargetWritePending; $pp6 = $script:PatternPlan
$w6 = Get-TmWant $cOff @{ 0 = '0,2,4-81'; 1 = '0-81' } @{ 0 = '1,3'; 1 = '' }
$dif = Compare-TmText $w6 $c6
# 12.15 rc3 : 1.1, protegee, recoit en plus quatre effacements simples avant et quatre haute frequence apres (regle A)
$x6 = { foreach ($c in $args[0]) { if ($c -match '^(\d+) x (.*)$') { @($Matches[2]) * [int]$Matches[1] } else { $c } } }
$c6 = @(& $x6 $c6); $cOffX = @(& $x6 $cOff)
$e6 = @($c6 | Where-Object { $_ -match '^erase ' }).Count; $eH6 = @($c6 | Select-Object -Skip ([int]($e6 / 2)) | Where-Object { $_ -match '^erase .*--hfreq' }).Count; $eP6 = @($c6 | Select-Object -First ([int]($e6 / 2)) | Where-Object { $_ -match '^erase ' -and $_ -notmatch '--hfreq' }).Count; $eOff = @($cOffX | Where-Object { $_ -match '^erase ' }).Count; $eA6 = @($c6 | Select-Object -First 4 | Where-Object { $_ -match '^erase ' -and $_.EndsWith(' --tracks=c=1:h=1') }).Count + @($c6 | Select-Object -First $e6 | Select-Object -Last 4 | Where-Object { $_.EndsWith(' --hfreq --tracks=c=1:h=1') }).Count; $c6 = @('') + @($c6 | Select-Object -Skip $e6)
$ok6 = ($dif -ceq '' -and $eA6 -eq 8 -and $e6 -eq $eOff -and $e6 % 8 -eq 0 -and $e6 -gt 0 -and $eP6 -eq $e6 / 2 -and $eH6 -eq $e6 / 2 -and $c6.Count -eq 4 -and $c6[1] -match ' --precomp \S+ --tracks=c=0,2,4-81:h=0 "<img>\\six.ipf"$' -and $c6[2] -match ' --tracks=c=1,3:h=0 "<tmp>\\motif-ecrit\.scp"$' -and $c6[2] -notmatch '--precomp' -and $c6[3] -match ' --precomp \S+ --tracks=c=0-81:h=1 ')
Chk '6b1' ($ok6 -and @($c6 | Where-Object { $_ -match '^write ' -and ($_ -notmatch '--retries=\d+' -or $_ -match '--no-verify') }).Count -eq 0) "effacements, tete 0 directe puis flux, tete 1 directe seule ; ecart : $(if ($dif) { $dif } else { 'aucun' }) ; $(@($c6 | Select-Object -Skip 1) -join ' | ')"
Chk '6b2' ((Get-TmDirect) -ceq (Format-TmValue $tmDir) -and $pp6 -and (@($pp6.Tracks.Keys | Sort-Object) -join ',') -ceq '1.0,3.0') "pistes directes et raisons : $(Get-TmDirect)"
$lj = @(Get-TmLog $tmPre); $l7 = @(Get-TmLog 'Corrections des zones'); $jMax = if ($pp6) { Format-UiNum ([double]$pp6.MaxNs) '0' } else { '?' }
$lm = @(Get-TmLog "Pistes écrites directement depuis l'image, par raison : ")
Chk '6b3b' ($lm.Count -eq 1 -and $lm[0].Contains('cylindre 0 : 0.0 ; ') -and @([regex]::Matches($lm[0], '\d+\.[01]') | ForEach-Object { $_.Value } | Sort-Object) -join ',' -ceq '0.0,1.1,2.0,2.1') "raisons des quatre pistes directes, une ligne de plus au journal : « $($lm -join ' | ') »"
Chk '6b3' ($lj.Count -eq 1 -and $lj[0] -ceq "Table par motif A → 0 : 2 piste(s) écrites par un flux préparé (dosage 0,8, déplacement maximal $jMax ns), 4 piste(s) écrites directement depuis l'image : 0.0, 1.1, 2.0, 2.1." -and $l7.Count -eq 1 -and $l7[0].EndsWith('que lit le lecteur 0.') -and @($jOff | Where-Object { "$_".StartsWith($tmPre) -or "$_".StartsWith('Corrections des zones') }).Count -eq 0 -and @(Get-TmLog 'Écriture lente : 3 commande(s) gw write').Count -eq 1) "journal : $($lj -join ' | ') ; $($l7 -join ' | ')"
try {
$pt = $rep6.Pat
Chk '6b4' ($pt -and $pt.Ok.Count -eq 0 -and $pt.NoCmp.Count -eq 0 -and $pt.Direct.Count -eq 0 -and (@($pt.Flux.Keys | Sort-Object) -join ',') -ceq '1.0,3.0' -and $pt.File -ceq (Join-Path $script:TempDir 'motif-ecrit.scp') -and $pt.Ref -ceq (Join-Path $script:TempDir 'motif-ref.scp') -and [double]$pt.Q -eq 0.8 -and $pt.Tab[0] -and $rep6.WriteImage -ceq $im6 -and -not $rep6.ByContent) "controle prepare : Rep.Pat, image des reecritures = l IPF"
Chk '6b5' ($zfOff -and -not $rep6.ZoneFix -and -not $rep6.HeadFix -and $rep6.AsymMix -and $rep6.AsymMix.ContainsKey('1.0') -and $null -eq $rep6.AsymMix['1.0'] -and $rep6.AsymMix.ContainsKey('3.0') -and $null -eq $rep6.AsymMix['3.0'] -and $null -eq (Get-RepAsymExcess $rep6 '1.0') -and $null -ne (Get-RepAsymExcess $rep6 '0.0') -and $mxOff -notmatch '1\.0=' -and (Format-TmValue $rep6.AsymMix['2.0']) -ceq ([regex]::Match($mxOff, '2\.0=([^ }]*)').Groups[1].Value)) "zones et tete entiere suspendues, asymetrie attendue retiree des pistes a table seulement ; decoche : $mxOff ; avec table : $(Format-TmValue $rep6.AsymMix)"
Chk '6b5t' ($hf6 -and $ht6 -ceq '1.0,3.0 True False False') "temoin, table de la tete 0 seule, « Corriger une tete ecartee de l attendu » coche : correction demandee sans table ($hf6), suspendue pour les deux tetes avec elle (pistes a table, reglage, tete, zones : $ht6)"
$pm = $mem6.Pat
Chk '6b6' ($pm -and [double]$pm.Q -eq 0.8 -and -not $mem6.H['0'].KLearn -and -not $mem6.H['1'].KLearn -and $pm.KL['0'] -eq $klOff -and (@($pm.Dir) -join ',') -ceq '0.0,1.1,2.0,2.1' -and $pm.D['0.0'] -ceq $script:PatternTables['A>0|std'].D['0.0'] -and $pm.W['0'] -and $pm.W['1']) "memoire de l ecriture : Q, table, pistes directes ($(@($pm.Dir) -join ','))"
$fl = $null; if ($pt -and (Test-Path -LiteralPath $pt.File)) { $fb = [System.IO.File]::ReadAllBytes($pt.File); $fl = Get-ScpRevTable $fb; $fx = Get-ScpExtBlock $fb }
Chk '6b7' ($fl -and (@($fl.Tracks.Keys | Sort-Object) -join ',') -ceq '2,6' -and @($fl.Tracks[2]).Count -eq 2 -and $fl.Tracks[2][0].Len -eq $fxS.N -and $fx.Wrsp[2] -gt 0 -and $fx.Wrsp[6] -gt 0 -and $fx.Wrsp[0] -eq 0 -and (@(Get-TmPatternFiles) -join ',') -ceq 'motif-ecrit.scp,motif-ref.scp' -and @($script:TmConv).Count -eq $cvOff + 1) "fichier de flux : pistes $(if ($fl) { @($fl.Tracks.Keys | Sort-Object) -join ',' }) ; dossier temporaire : $(@(Get-TmPatternFiles) -join ', ') ; une conversion de plus"
} catch { Chk '6b4 a 6b7' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Ligne « Write all » de gw lue par la vraie Read-GwOutput (E4) : reglage decoche, rien n est garde ; plan actif, si
function Show-GwProgress { }   # barre d etat, absente de ce harnais
$rg = @{}
foreach ($m in 'decoche', 'valable') {
    if ($m -ceq 'decoche') { $script:WriteSplice = $spOff } else { [void](Invoke-TmCase $sc6 'valable' -WriteOnly) }
    $script:OutQueue = New-Object System.Collections.Queue; $script:OutStdoutReader = $null; $script:OutStderrReader = $null; $script:OutStdoutTask = $null; $script:OutStderrTask = $null
    $script:GwIsWrite = $true; $script:GwIsErase = $false; $script:Detect = $null; $script:ProgSeen = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($x in 'T1.0: Writing Track (Raw Flux, 200.0ms, Write all)', 'T3.0: Writing Track (Raw Flux, 200.0ms, Terminate at index)') { $script:OutQueue.Enqueue($x) }
    Read-GwOutput $false
    $rg[$m] = Format-TmValue $script:WriteSplice
}
$script:GwIsWrite = $false
Chk '6b8' ($rg['decoche'] -ceq 'null' -and $rg['valable'] -ceq '{1.0=Write all ; 3.0=Terminate at index}') "fin d ecriture dite par gw : decoche $($rg['decoche']) ; avec table $($rg['valable'])"
} catch { Chk '6b8' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Image dont le controle comparerait toutes les pistes : la verification de gw est gardee pour les pistes directes
Clear-TmFiles
$imA = New-TmIpfOf 'sure.ipf' @((New-CcTrk 0 0 2 $bS), (New-CcTrk 1 0 2 $bS), (New-CcTrk 1 1 2 $bS))
$script:TmSrc = @{ Src = (New-TmRefFile 'sure-ref.scp' @{ '0.0' = @{ F = $fxS; W = 0 }; '1.0' = @{ F = $fxS; W = 0 }; '1.1' = @{ F = $fxS; W = 0 } }); Code = 0 }
$scA = @{ Img = $imA; Tgt = $true }
$cA0 = Get-TmCmds (Invoke-TmCase $scA 'decoche' -WriteOnly)
$script:WrRun = @{}; $cA = Get-TmCmds (Invoke-TmCase $scA 'valable' -WriteOnly); $nA = $script:WrRun.NoPat; $script:WrRun = $null   # NoPat : table employee, suivi de la page « Ecrire »
$dif = Compare-TmText (Get-TmWant $cA0 @{ 0 = '0,2-81'; 1 = '0,2-81' } @{ 0 = '1'; 1 = '1' }) $cA
Chk '6b9' ($dif -ceq '' -and $nA -is [bool] -and -not $nA -and @($cA0 | Where-Object { $_ -match '^write .*--no-verify' }).Count -eq 2 -and @($cA | Where-Object { $_ -match '--no-verify' }).Count -eq 0 -and $script:Rep -and -not $script:Rep.ByContent -and @(Get-TmLog 'Écriture lente : 4 commande(s) gw write').Count -eq 1) "verification du contenu par l application non employee a la place de gw ; tete 0 directe, flux, tete 1 directe, flux ; ecart : $(if ($dif) { $dif } else { 'aucun' })"
} catch { Chk '6b9' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Champ Pistes : seuls les cylindres demandes ; aucune piste directe : pas de commande directe ; tete 1 seule sans piste a table
$script:TmSrc = @{ Src = $rf6; Code = 0 }
$tb = @(); $tn = @()
foreach ($x in @(@('c=1-2:h=0', '2', '1'), @('c=1,3:h=0', '', '1,3'), @('c=0-3/1:h=0', '0,2', '1,3'))) {
    Clear-TmFiles; $s = $sc6.Clone(); $s.Ts = $x[0]
    $a = Get-TmCmds (Invoke-TmCase $s 'decoche' -WriteOnly); $b = Get-TmCmds (Invoke-TmCase $s 'valable' -WriteOnly)
    $d = Compare-TmText (Get-TmWant $a @{ 0 = $x[1] } @{ 0 = $x[2] }) $b; if ($d) { $tb += "$($x[0]) : $d" }
    if ($x[1] -ceq '' -and @(Get-TmLog $tmPre)[0] -notlike "*0 piste(s) écrites directement depuis l'image : aucune.") { $tb += "$($x[0]) : journal" }
}
Clear-TmFiles; $s = $sc6.Clone(); $s.Ts = 'h=1'
$a = Get-TmCmds (Invoke-TmCase $s 'decoche' -WriteOnly); $b = Get-TmCmds (Invoke-TmCase $s 'valable' -WriteOnly); $d = Compare-TmText $a $b; if ($d) { $tb += "h=1 : $d" }
if (-not "$(Get-TmLog $tmPre)".Contains('aucune piste')) { $tb += "h=1 : $(Get-TmLog $tmPre)" }
if ($null -ne $script:WriteSplice -or @(Get-TmPatternFiles).Count) { $tb += 'h=1 : etat ou fichiers laisses' }
Chk '6b10' ($tb.Count -eq 0) "champ Pistes ; aucune piste a table : ecriture habituelle, aucun fichier ; ecarts : $(if ($tb.Count) { $tb -join ' | ' } else { 'aucun' })"
} catch { Chk '6b10' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

try {
# Facteur mesure sur la disquette : dose de cette disquette (profil des pistes a table = celui des pistes directes, meme
# recalage), et vraie valeur de l apprentissage gardee dans Pat.KL. Image entiere, reference de deux pistes seulement
Clear-TmFiles; $script:TmSrc = @{ Src = (New-TmRefFile 'deux-ref.scp' @{ '1.0' = @{ F = $fxS; W = 0 }; '1.1' = @{ F = $fxS; W = 0 } }); Code = 0 }
$scM = @{ Img = $imStd; Tgt = $true; Mes = $true }
[void](Invoke-TmCase $scM 'decoche' -WriteOnly); $kM = Format-TmValue @{ a = $script:TargetWritePending.H['0'].KLearn; b = $script:TargetWritePending.H['1'].KLearn }
[void](Invoke-TmCase $scM 'valable' -WriteOnly); $mM = $script:TargetWritePending
Chk '6b14' ($kM -ceq '{a=True ; b=True}' -and -not $mM.H['0'].KLearn -and -not $mM.H['1'].KLearn -and $mM.Pat.KL['0'] -eq $true -and $mM.Pat.KL['1'] -eq $true -and $mM.Pat.W['0'] -ceq $mM.H['0'].W -and $mM.Pat.W['1'] -ceq $mM.H['1'].W -and @($mM.Pat.Dir).Count -eq 158) "facteur mesure : Pat.KL vrai, KLearn faux, dose $($mM.Pat.W['0'])"

# Raisons des pistes directes : raccord hors index dans le blanc de l IPF ou non, un seul tour, somme fausse, absente de la
# reference, zone non apprise, cylindre 80, blanc trop court, borne de la table ; 8.0, vide dans l image : ni a table ni directe
Clear-TmFiles
$tc = 2e8 / $bS / 25; $wIn = [long](17800 * $tc); $wOut = [long](30000 * $tc)
$imR = New-TmIpfOf 'raisons.ipf' @((New-CcTrk 1 0 2 $bS 11 20000), (New-CcTrk 2 0 2 $bS 11 20000), (New-CcTrk 3 0 2 $bS 11 20000), (New-CcTrk 4 0 2 $bS), (New-CcTrk 5 0 2 $bS), (New-CcTrk 6 0 2 $bS), (New-CcTrk 7 0 2 $bS 11 20000 500), (New-CcTrk 20 0 2 $bS), (New-CcTrk 44 0 2 $bS), (New-CcTrk 80 0 2 $bS), (New-CcTrk 8 0 2 $bS 0 0 0))
$rfR = New-TmRefFile 'raisons-ref.scp' @{ '1.0' = @{ F = $fxN; W = $wIn }; '2.0' = @{ F = $fxN; W = $wOut }; '3.0' = @{ F = $fxN; W = $wIn; One = $true }; '4.0' = @{ F = $fxX; W = 0 }; '6.0' = @{ F = $fxS; W = 0; One = $true }; '7.0' = @{ F = $fxN; W = $wIn }; '20.0' = @{ F = $fxS; W = 0 }; '44.0' = @{ F = $fxS; W = 0 }; '80.0' = @{ F = $fxS; W = 0 }; '8.0' = @{ F = $fxS; W = 0 } }
$script:TmSrc = @{ Src = $rfR; Code = 0 }
$tmTabFix = { $e = $script:PatternTables['A>0|std']; $e.D.Remove('0.1'); $e.D['0.2'] = ConvertTo-PatternNsText @(1..27 | ForEach-Object { if ($_ % 2) { 190.0 } else { -190.0 } }) }
$fMode = ${function:Set-TmModeSettings}
function Set-TmModeSettings([string]$name) { . $fMode $name; if ($name -ceq 'valable') { . $tmTabFix } }
$rR = Invoke-TmCase @{ Img = $imR; Tgt = $true } 'valable' -WriteOnly
Set-Item function:Set-TmModeSettings $fMode
$wR = '{2.0=gap ; 20.0=tab ; 3.0=gap ; 4.0=ref ; 44.0=max ; 5.0=den ; 7.0=gap ; 80.0=cyl}'
$tk = if ($script:PatternPlan) { @($script:PatternPlan.Tracks.Keys | Sort-Object) -join ',' } else { '' }
Chk '6b11' ((Get-TmDirect) -ceq $wR -and $tk -ceq '1.0,6.0') "a table : $tk ; directes : $(Get-TmDirect)"
} catch { Chk '6b11' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Pistes que gw n ecrit pas : vides dans l image (8.1, 80.0, 82.0), ou au-dela du cylindre 81 sans champ Pistes (82.1) : ni
# comptees ni nommees au journal, absentes de la memoire ; les memes cylindres nommes par le champ Pistes : 82.1 directe
Clear-TmFiles; $l15 = @(); $d15 = @()
$im15 = New-TmIpfOf 'vides.ipf' @((New-CcTrk 0 0 2 $bS), (New-CcTrk 1 0 2 $bS), (New-CcTrk 8 1 2 0 0 0 0 $true), (New-CcTrk 80 0 2 0 0 0 0 $true), (New-CcTrk 82 0 2 0 0 0 0 $true), (New-CcTrk 82 1 2 $bS))
$script:TmSrc = @{ Src = (New-TmRefFile 'vides-ref.scp' @{ '0.0' = @{ F = $fxS; W = 0 }; '1.0' = @{ F = $fxS; W = 0 }; '82.1' = @{ F = $fxS; W = 0 } }); Code = 0 }
foreach ($ts in '', 'c=0-83:h=0-1') {
    $c15 = Get-TmCmds (Invoke-TmCase @{ Img = $im15; Tgt = $true; Ts = $ts } 'valable' -WriteOnly)
    $l15 += [regex]::Match("$(Get-TmLog $tmPre)", ', (\d+ piste\(s\) écrites directement.*)$').Groups[1].Value; $d15 += (@($script:TargetWritePending.Pat.Dir) -join ',')
    if (-not $ts) { $w15 = @($c15 | Where-Object { $_ -match '^write ' }) }
}
Chk '6b15' ($l15[0] -ceq "1 piste(s) écrites directement depuis l'image : 0.0." -and $l15[1] -ceq "2 piste(s) écrites directement depuis l'image : 0.0, 82.1." -and $d15[0] -ceq '0.0' -and $d15[1] -ceq '0.0,82.1' -and $w15.Count -eq 3 -and $w15[0].Contains('--tracks=c=0,2-81:h=0 ') -and $w15[2].Contains('--tracks=c=0-81:h=1 ')) "pistes que gw n ecrit pas : « $($l15 -join ' » puis « ') » ; memoire $($d15 -join ' puis ')"
} catch { Chk '6b15' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

try {
# 9 : dose
$XDt = '02/11/2026 10:00'; Reset-FkState; Set-TmCurves $true; $cu = $script:DriveCurves
$tw9 = @{ Src = 'A'; Tgt = '0'; Fam = 'std'; Own = @($cu['A|std_h0'], $cu['A|std_h1']); Curves = @($cu['A>0|std_h0'], $cu['A>0|std_h1']); Xfer = $true }
$wf9 = @{ Apply = $true; F0 = 0.74; F1 = 1.10; FMean = 0.92; Hard = 400; K = @{ 0 = 0.74; 1 = 1.10 }; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; SrcText = @{ 0 = 'k 0,74'; 1 = 'k 1,10' } }
$td9 = @{ P0 = $tw9.Own[0].Spec; P1 = $tw9.Own[1].Spec; Kind = @{ 0 = 'own'; 1 = 'own' } }
$pl = @{}
foreach ($ns in 0, -23, -15) {
    $script:TargetRecal = @{}
    if ($ns) { foreach ($h in 0, 1) { $script:TargetRecal["A>0|std_h$h"] = @{ Ns = $ns; N = 1; Items = @(@{ WriteId = 'W1'; Date = '03/11/2026 10:00'; Est = 2.0 * $ns; Tracks = 80; NR = 1; Read = '2026-11-03 11:00:00' }); XDate = $XDt; XKey = "std_h$h"; Calc = $script:CalibCalc; At = '2026-11-03 11:00:00' } } }
    $pl[$ns] = Get-TargetTransferPlan $tw9 $wf9 $td9 $true
}
$script:TargetRecal = @{}
$b9 = @(); $n8 = 0; $nL = 0
$pk = (@($pl[0].Keys | Where-Object { $_ -cne 'Args' } | Sort-Object) -join ','); if ($pk -cne 'Line,P0,P1,Recal,T') { $b9 += "champs $pk" }
foreach ($h in 0, 1) {
    $v0 = @($pl[0].T[$h].Values); $v23 = @($pl[-23].T[$h].Values); $v15 = @($pl[-15].T[$h].Values)
    foreach ($ns in 0, -23, -15) {
        $g9 = @((Get-PatternDose $pl[$ns] $h $ns).Values); if (($g9 -join ',') -cne (@($pl[$ns].T[$h].Values) -join ',') -or $g9.Count -lt 73) { $b9 += "tete $h, recalage courant $ns" }
    }
    if ((@((Get-PatternDose $pl[-15] $h -23).Values) -join ',') -cne ($v23 -join ',')) { $b9 += "tete $h : dose du flux changee" }
    for ($c = 0; $c -lt $v0.Count; $c++) {
        $q = [int][math]::Floor(0.25 * $v0[$c]); $x23 = [math]::Max(0, $v0[$c] + [math]::Max(-$q, -23)); $x15 = [math]::Max(0, $v0[$c] + [math]::Max(-$q, -15))
        if ($v23[$c] -ne $x23 -or $v15[$c] -ne $x15) { $b9 += "tete $h c$c" }
        if ($v15[$c] - $v23[$c] -eq 8) { $n8++ } else { $nL++ }
    }
}
Chk '9' ($b9.Count -eq 0 -and $n8 -gt 40 -and $nL -gt 0) "dose = courbe ecrite au recalage de l apprentissage, deux tetes ; recalage -23 puis -15 : dose du flux inchangee, --precomp direct +8 sur $n8 cylindres, moins a la limite de 25 % sur $nL ; ecarts : $(if ($b9.Count) { @($b9 | Select-Object -First 4) -join ' | ' } else { 'aucun' })"
} catch { Chk '9' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

try {
# 5c : fichiers temporaires
Clear-TmFiles; $script:TmSrc = @{ Src = $rf6; Code = 0 }
$pR = Join-Path $script:TempDir 'motif-ref.scp'; $pE = Join-Path $script:TempDir 'motif-ecrit.scp'
[void](Invoke-TmCase $sc6 'valable' -WriteOnly); $good = $null; if (Test-Path -LiteralPath $pE) { $good = [System.IO.File]::ReadAllBytes($pE) }
function Test-TmUsual([string]$why) {
    # Ecriture habituelle, commandes du reglage decoche, une ligne avec la raison, aucun etat ni fichier laisse : '' ou l ecart
    $r = Invoke-TmCase $sc6 'valable' -WriteOnly
    $d = Compare-TmText $cOff (Get-TmCmds $r); if ($d) { return "commandes : $d" }
    $l = @(Get-TmLog $tmPre); if ($l.Count -ne 1 -or -not $l[0].StartsWith('Table par motif non employée : ') -or -not $l[0].Contains($why)) { return "journal : $($l -join ' | ')" }
    if ($null -ne $script:WriteSplice -or $script:PatternPlan -or -not $script:Rep -or $script:Rep.Pat -or [double]$script:TargetWritePending.Pat.Q -ne 0) { return 'etat laisse' }
    return ''
}
$f1 = @()
Clear-TmFiles; [System.IO.File]::WriteAllBytes($pR, [System.IO.File]::ReadAllBytes($rfO)); [void](Invoke-TmCase $sc6 'valable' -WriteOnly)
if (-not $good -or -not (Test-Path -LiteralPath $pE) -or -not [System.Linq.Enumerable]::SequenceEqual([byte[]]$good, [System.IO.File]::ReadAllBytes($pE))) { $f1 += 'fichier perime remplace : flux different' }
Clear-TmFiles; [System.IO.File]::WriteAllBytes($pR, [System.IO.File]::ReadAllBytes($rfO)); $script:TmSrc = @{ Src = ''; Code = 0 }
$x = Test-TmUsual "conversion de l'image impossible (fichier de référence absent)"; if ($x) { $f1 += "sans fichier rendu : $x" }; if (@(Get-TmPatternFiles).Count) { $f1 += 'fichier perime laisse' }
$script:TmSrc = @{ Src = $rf6; Code = 0; Date = (Get-Date).ToUniversalTime().AddHours(-2) }
$x = Test-TmUsual "conversion de l'image impossible ("; if ($x) { $f1 += "fichier date d avant : $x" }; if (@(Get-TmPatternFiles).Count) { $f1 += 'fichier date d avant laisse' }
Chk '5c1' ($f1.Count -eq 0) "reference perimee d une autre image aux memes longueurs jamais lue ; ecarts : $(if ($f1.Count) { $f1 -join ' | ' } else { 'aucun' })"
} catch { Chk '5c1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
$f2 = @(); Clear-TmFiles; $script:TmSrc = @{ Src = $rf6; Code = 0 }
foreach ($p in $pR, $pE) { [System.IO.File]::WriteAllText($p, 'tenu') }
$lk = @(foreach ($p in $pR, $pE) { New-Object System.IO.FileStream($p, 'Open', 'Read', 'None') })
$r = Invoke-TmCase $sc6 'valable' -WriteOnly; $c = Get-TmCmds $r
if (-not "$($c -join ' ')".Contains('--tracks=c=1,3:h=0 "<tmp>\motif-ecrit-2.scp"')) { $f2 += "commande de flux : $($c -join ' | ')" }
if (-not "$($r.F -join ' ')".Contains('"<tmp>\motif-ref-2.scp"')) { $f2 += 'conversion' }
if (-not $script:Rep.Pat -or -not $script:Rep.Pat.File.EndsWith('motif-ecrit-2.scp') -or -not $script:Rep.Pat.Ref.EndsWith('motif-ref-2.scp')) { $f2 += 'Rep.Pat' }
if ($script:PatternPlan) { Remove-PatternFiles }
foreach ($x in $lk) { $x.Dispose() }
if ((@(Get-TmPatternFiles) -join ',') -cne 'motif-ecrit.scp,motif-ref.scp') { $f2 += "restent : $(@(Get-TmPatternFiles) -join ',')" }
Clear-TmFiles
foreach ($nm in 'motif-ref', 'motif-ecrit') {
    $ps = @(foreach ($s in '', '-2', '-3') { Join-Path $script:TempDir "$nm$s.scp" }); foreach ($p in $ps) { [System.IO.File]::WriteAllText($p, 'tenu') }
    $lk = @(foreach ($p in $ps) { New-Object System.IO.FileStream($p, 'Open', 'Read', 'None') })
    $x = Test-TmUsual "conversion de l'image impossible ("; if ($x) { $f2 += "$nm, trois noms tenus : $x" }
    foreach ($y in $lk) { $y.Dispose() }; if (@(Get-TmPatternFiles).Count -ne 3) { $f2 += "$nm : restent $(@(Get-TmPatternFiles) -join ',')" }; Clear-TmFiles
}
Chk '5c2' ($f2.Count -eq 0) "fichier tenu ouvert : nom -2 ; trois noms tenus : ecriture habituelle ; ecarts : $(if ($f2.Count) { $f2 -join ' | ' } else { 'aucun' })"
} catch { Chk '5c2' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
$f3 = @(); $script:TmSrc = @{ Src = $rf6; Code = 1 }
$x = Test-TmUsual "conversion de l'image impossible (gw convert a rendu le code 1)"; if ($x) { $f3 += $x }; if (@(Get-TmPatternFiles).Count) { $f3 += 'fichier laisse' }
Chk '5c3' ($f3.Count -eq 0) "code de sortie 1 ; ecarts : $(if ($f3.Count) { $f3 -join ' | ' } else { 'aucun' })"
} catch { Chk '5c3' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
$fa = @(); Clear-TmFiles; $script:TmSrc = @{ Src = $rf6; Code = 0; Throw = 'panne d essai' }
$x = Test-TmUsual "conversion de l'image impossible (gw convert non lancé (panne d essai))"; if ($x) { $fa += $x }; if (@(Get-TmPatternFiles).Count) { $fa += 'fichier laisse' }
Chk '5c10' ($fa.Count -eq 0) "lancement de gw convert refuse : dit au journal, ecriture habituelle ; ecarts : $(if ($fa.Count) { $fa -join ' | ' } else { 'aucun' })"
} catch { Chk '5c10' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Fichier de reference tenu par un autre programme a la fin : une ligne qui le nomme, l autre fichier est supprime
$fb = @(); Clear-TmFiles; $script:TmSrc = @{ Src = $rf6; Code = 0 }; [void](Invoke-TmCase $sc6 'valable' -WriteOnly)
$lk = New-Object System.IO.FileStream($pR, 'Open', 'Read', 'None'); $script:FkLog.Clear(); try { Remove-PatternFiles } finally { $lk.Dispose() }
$l = @(Get-TmLog $tmPre); if ($l.Count -ne 1 -or -not $l[0].StartsWith('Table par motif : fichier temporaire motif-ref.scp non supprimé (') -or -not $l[0].EndsWith(').')) { $fb += "journal : $($l -join ' | ')" }
if ((@(Get-TmPatternFiles) -join ',') -cne 'motif-ref.scp' -or $script:PatternPlan) { $fb += "restent : $(@(Get-TmPatternFiles) -join ',')" }
Clear-TmFiles
Chk '5c11' ($fb.Count -eq 0) "fichier temporaire occupe a la suppression : une ligne, l autre supprime ; ecarts : $(if ($fb.Count) { $fb -join ' | ' } else { 'aucun' })"
} catch { Chk '5c11' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
$f4 = @(); $other = New-TmProc 0 $true; $script:GwProc = $null; $script:TmSrc = @{ Src = $rf6; Code = 0; Slow = $true }
$x = Test-TmUsual "conversion de l'image impossible (gw convert non terminé après 60 s)"; if ($x) { $f4 += $x }; if (@(Get-TmPatternFiles).Count) { $f4 += 'fichier laisse' }
if ($script:TmProc.Kills -ne 1 -or $other.Kills -ne 0 -or ($script:TmProc.Waits -join ',') -cne '60000,5000') { $f4 += "arrets $($script:TmProc.Kills), attentes $($script:TmProc.Waits -join ',')" }
$s143 = [System.IO.File]::ReadAllText((Get-FkMod $Wt '143')); if ($s143 -match 'Stop-Process|Get-Process|taskkill') { $f4 += '143 : arret d un autre processus possible' }
Chk '5c4' ($f4.Count -eq 0) "conversion trop longue : seul le processus lance est arrete ; ecarts : $(if ($f4.Count) { $f4 -join ' | ' } else { 'aucun' })"
} catch { Chk '5c4' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Exceptions : reference illisible, calcul en echec
$f5 = @(); $bad = Join-Path $img 'illisible.scp'; [System.IO.File]::WriteAllText($bad, 'pas un scp'); $script:TmSrc = @{ Src = $bad; Code = 0 }
$x = Test-TmUsual "conversion de l'image impossible (fichier de référence illisible)"; if ($x) { $f5 += "illisible : $x" }; if (@(Get-TmPatternFiles).Count) { $f5 += 'illisible : fichier laisse' }
$script:TmSrc = @{ Src = $rf6; Code = 0 }; $fGap = ${function:Get-ContentGapWindows}
function Get-ContentGapWindows([string]$image, $base) { throw 'panne d essai' }
$x = Test-TmUsual 'panne d essai'; if ($x) { $f5 += "exception : $x" }; if (@(Get-TmPatternFiles).Count) { $f5 += 'exception : fichier laisse' }
Set-Item function:Get-ContentGapWindows $fGap
# Fichier ecrit relu different : point de fin d ecriture faux au second appel (le premier lit la reference)
$fExt = ${function:Get-ScpExtBlock}; $script:TmExtN = 0
function Get-ScpExtBlock([byte[]]$d) { $x = . $fExt $d; $script:TmExtN++; if ($script:TmExtN -eq 2) { $x.Wrsp[2] = $x.Wrsp[2] + 1 }; return $x }
$x = Test-TmUsual 'flux préparé différent à la relecture du fichier'; if ($x) { $f5 += "relecture differente : $x" }; if (@(Get-TmPatternFiles).Count) { $f5 += "relecture differente : fichier laisse $(@(Get-TmPatternFiles) -join ',')" }
if ($script:TmExtN -ne 2) { $f5 += "relecture differente : $($script:TmExtN) lectures" }
Set-Item function:Get-ScpExtBlock $fExt
Chk '5c5' ($f5.Count -eq 0) "reference illisible, exception, fichier ecrit relu different : une ligne, ecriture habituelle, aucun fichier ; ecarts : $(if ($f5.Count) { $f5 -join ' | ' } else { 'aucun' })"
} catch { Chk '5c5' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Deux fenetres de l application, meme dossier temporaire : la seconde prepare une autre image pendant l ecriture de la
# premiere : elle ne supprime ni ne remplace le fichier de la premiere, que gw peut toujours ouvrir
$f8c = @(); Clear-TmFiles; $script:TmSrc = @{ Src = $rf6; Code = 0 }; [void](Invoke-TmCase $sc6 'valable' -WriteOnly)
$p1 = $script:PatternPlan; $b1 = [System.IO.File]::ReadAllBytes($p1.File); $script:PatternPlan = $null
$script:TmSrc = @{ Src = $rfO; Code = 0 }; [void](Invoke-TmCase $sc6 'valable' -WriteOnly); $p2 = $script:PatternPlan
if (-not $p2 -or -not $p2.File.EndsWith('motif-ecrit-2.scp') -or -not $p1.File.EndsWith('motif-ecrit.scp')) { $f8c += "fichiers $($p1.File), $($p2.File)" }
if ([System.Linq.Enumerable]::SequenceEqual([byte[]]$b1, [System.IO.File]::ReadAllBytes($p2.File))) { $f8c += 'memes flux : l essai ne prouve rien' }
Remove-PatternFiles
$hs = [System.IO.File]::Open($p1.File, 'Open', 'Read', 'ReadWrite'); $hs.Dispose()   # ouverture en lecture d un autre programme
if (-not [System.Linq.Enumerable]::SequenceEqual([byte[]]$b1, [System.IO.File]::ReadAllBytes($p1.File))) { $f8c += 'fichier de la premiere change' }
Remove-PatternFiles $p1; if (@(Get-TmPatternFiles).Count) { $f8c += "restent $(@(Get-TmPatternFiles) -join ',')" }
Chk '5c8' ($f8c.Count -eq 0) "deux ecritures preparees dans le meme dossier : chacune son fichier, supprime a sa fin ; ecarts : $(if ($f8c.Count) { $f8c -join ' | ' } else { 'aucun' })"
} catch { Chk '5c8' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Fermeture de la fenetre pendant une ecriture : apres l arret de gw (600), sa fin est attendue, puis les fichiers supprimes
$f9c = @(); Clear-TmFiles; $script:TmSrc = @{ Src = $rf6; Code = 0 }; [void](Invoke-TmCase $sc6 'valable' -WriteOnly)
$script:GwProc = New-TmProc 0 $false; $n1 = @(Get-TmPatternFiles).Count; Close-PatternFiles
if ($n1 -ne 2 -or @(Get-TmPatternFiles).Count -or $script:PatternPlan) { $f9c += "fichiers $n1 puis $(@(Get-TmPatternFiles).Count)" }
if (($script:GwProc.Waits -join ',') -cne '3000' -or $script:GwProc.Kills) { $f9c += "attentes $($script:GwProc.Waits -join ',')" }
Close-PatternFiles; if ($script:GwProc.Waits.Count -ne 1) { $f9c += 'attente sans ecriture avec table' }
$script:GwProc = $null
$s600 = [System.IO.File]::ReadAllText((Get-FkMod $Wt '600')); $s600 = $s600.Substring($s600.IndexOf('$form.Add_FormClosing(')); $iK = $s600.IndexOf('$script:GwProc.Kill($true)'); $iC = $s600.IndexOf('Close-PatternFiles'); $iS = $s600.IndexOf('Save-Config)')
# Etape 12r (adapte a dessein) : enregistrement, et question s il echoue, avant l arret de gw ; fichiers supprimes apres lui, comme avant
if (-not ($iS -gt 0 -and $iK -gt $iS -and $iC -gt $iK)) { $f9c += "600 : place de l appel $iK, $iC, $iS" }
Chk '5c9' ($f9c.Count -eq 0) "fermeture de la fenetre : fichiers supprimes une fois gw arrete ; ecarts : $(if ($f9c.Count) { $f9c -join ' | ' } else { 'aucun' })"
} catch { $script:GwProc = $null; Chk '5c9' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

try {
# Fins d une ecriture avec table : vraies Stop-WriteCheck, Complete-WriteCheck, Invoke-NextChainStep et Reset-GwSequence
. (Export-TmFunctions (Get-FkMod $Wt '170') @('Stop-WriteCheck', 'Complete-WriteCheck') 'fin')
. (Export-TmFunctions (Get-FkMod $Wt '110') @('Invoke-NextChainStep', 'Reset-GwSequence') 'chaine')
$fNext = ${function:Invoke-NextChainStep}
foreach ($n in 'Show-WriteCheckTable', 'Set-QualityStale', 'Set-QualityCheckState', 'Exit-CheckTab', 'Stop-WriteWarmup', 'Set-SeqEnd') { Set-Item "function:$n" { } }
$m14 = '2 piste(s) écrites par le flux préparé non vérifiées : 1.0, 3.0. Réécrivez l''image.'
function Start-TmEnd { Clear-TmFiles; $script:LastCheck = $null; $script:TmSrc = @{ Src = $rf6; Code = 0 }; [void](Invoke-TmCase $sc6 'valable' -WriteOnly); $script:FkLog.Clear(); return (@(Get-TmPatternFiles).Count -eq 2 -and $null -ne $script:Rep.Pat) }
function Get-TmM14 { return (@($script:FkLog | Where-Object { "$_".Contains('écrites par le flux préparé non vérifiées') }) -join ' | ') }
$f6 = @(); $m14a = '1 piste(s) écrites par le flux préparé non vérifiées : 1.0. Réécrivez l''image.'; $a3 = @('0.0', '1.0', '3.0')
# Troisieme element : ligne attendue ; quatrieme : pistes deja ecrites par gw (commandes finies) ; cinquieme : par la commande
# en cours. Une piste du flux que gw n a pas encore ecrite n est pas dite « ecrite »
foreach ($x in @(@('arret pendant la commande directe', { Stop-WriteCheck }, '', @(), @('0.0')), @('arret pendant la commande de flux', { Stop-WriteCheck }, $m14a, @('0.0'), @('1.0')), @('arret apres l ecriture', { Stop-WriteCheck }, $m14, $a3, @()),
                 @('erreur de gw a la passe 0', { Stop-WriteCheck -GwError }, $m14, $a3, @()), @('arret pendant l effacement', { Stop-WriteCheck -Erasing }, '', @(), @()), @('arret pendant le prechauffage', { Stop-WriteCheck }, '', @(), @()),
                 @('gw non lance', { Reset-GwSequence }, $m14, $a3, @()), @('etape en echec', { $script:Chain.Clear(); $script:Chain.Enqueue({ throw 'panne' }); . $fNext }, $m14, $a3, @()))) {
    if (-not (Start-TmEnd)) { $f6 += "$($x[0]) : ecriture sans table"; continue }
    foreach ($k in $x[3]) { $script:Rep.Written[$k] = $true }; foreach ($k in $x[4]) { $script:WriteTracks[$k] = $true }
    . $x[1]
    if ((Get-TmM14) -cne $x[2]) { $f6 += "$($x[0]) : « $(Get-TmM14) »" }
    if (@(Get-TmPatternFiles).Count -or $script:Rep -or $script:PatternPlan) { $f6 += "$($x[0]) : fichiers $(@(Get-TmPatternFiles) -join ',')" }
}
Chk '5c6' ($f6.Count -eq 0) "ecriture arretee ou en echec : fichiers supprimes, pistes du flux deja ecrites dites non verifiees, et elles seules ; ecarts : $(if ($f6.Count) { $f6 -join ' | ' } else { 'aucun' })"
} catch { Chk '5c6' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
$f7 = @()
foreach ($x in @(@('tout sain', $false, 3), @('comparees', $true, 0))) {
    if (-not (Start-TmEnd)) { $f7 += "$($x[0]) : ecriture sans table"; continue }
    $script:TargetWritePending = $null
    foreach ($k in '0.0', '1.0', '1.1', '2.0', '2.1', '3.0') { $script:Rep.State[$k] = Get-TrackMetrics 'saine' }
    if ($x[1]) { $script:Rep.Pat.Ok['1.0'] = $true; $script:Rep.Pat.Ok['3.0'] = $true }
    Complete-WriteCheck
    $lc = $script:LastCheck
    if (-not $lc -or [int]$lc.Level -ne $x[2] -or [bool]$lc.Ok -ne ($x[2] -eq 0) -or $lc.Text.Contains($m14) -eq $x[1] -or $lc.Short.Contains('non vérifiée(s)') -eq $x[1]) { $f7 += "$($x[0]) : niveau $($lc.Level), « $($lc.Text) », « $($lc.Short) »" }
    if (@(Get-TmPatternFiles).Count -or $script:PatternPlan) { $f7 += "$($x[0]) : fichiers laisses" }
}
if (Start-TmEnd) {
    foreach ($k in '1.0', '3.0') { $script:Rep.State[$k] = Get-TrackMetrics 'saine' }; $script:Rep.Round = 1; $script:Rep.Pat.Ok['1.0'] = $true; $script:TargetWritePending = $null
    Complete-WriteCheck -GwError
    if (-not $script:LastCheck.Text.Contains("1 piste(s) écrites par le flux préparé non vérifiées : 3.0.") -or @(Get-TmPatternFiles).Count) { $f7 += 'erreur de gw : M14 sans la seule piste non verifiee' }
} else { $f7 += 'erreur de gw : ecriture sans table' }
Chk '5c7' ($f7.Count -eq 0) "fin du controle : une piste du flux sans comparaison met le bilan en erreur, jamais « reussie » ; ecarts : $(if ($f7.Count) { $f7 -join ' | ' } else { 'aucun' })"
} catch { Chk '5c7' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

try {
# Avertissement de l asymetrie : pistes directes seules, 20 au moins
$script:TargetWritePending = @{ H = @{ '0' = @{ KSrc = 'lecteur' } } }; $f8 = @()
# Vraie Get-AsymSummary (elle ecarte les pistes marquees AsymSkip, comme les pose Show-WriteCheckTable). Tete 1 : pistes
# directes loin de l attendu ; tete 0 : pistes du flux, ou jugees comme les autres sans table
function New-TmAsym([string]$h, [bool]$skip) { $m = @{ Bad = $false; R3 = 1.56; R4 = 2.06; Asym = 0.12; Cell = 2000.0 }; if ($skip) { $m.AsymSkip = $true } else { $m.AsymExp = 0.03; $m.AsymGap = 0.09; $m.AsymDev = 0.09; $m.AsymHead = $h }; return $m }
foreach ($x in @(@($false, 5, 45, $true, 50), @($true, 20, 45, $true, 20), @($true, 19, 45, $false, 0))) {
    $rp = @{ Target = '0'; TargetSrc = 'A'; AsymExcess = @{ 0 = @(0) }; State = @{} }; $fx2 = @{}
    for ($i = 0; $i -lt $x[1]; $i++) { $rp.State["$i.1"] = New-TmAsym '1' $false }; for ($i = 0; $i -lt $x[2]; $i++) { $rp.State["$i.0"] = New-TmAsym '0' $x[0]; $fx2["$i.0"] = $true }
    if ($x[0]) { $rp.Pat = @{ Flux = $fx2; Ok = @{} } }
    $wa = Get-TargetAsymWarn $rp; $nx = [int](Get-AsymSummary @($rp.State.Values)).NExp
    if ([bool]$wa.Warn -ne $x[3] -or $nx -ne $x[4]) { $f8 += "$($x[1]) directes : $($wa.Warn), $nx pistes jugees" }
}
$script:TargetWritePending = $null
Chk '6b12' ($f8.Count -eq 0) "asymetrie jugee sur les pistes directes seules, 20 au moins ; ecarts : $(if ($f8.Count) { $f8 -join ' | ' } else { 'aucun' })"
} catch { Chk '6b12' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

try {
# Anglais : chaque texte de l ecriture avec table a son entree, avec les memes arguments
$f9 = @(); $script:Lang = 'en'; Clear-TmFiles; $script:TmSrc = @{ Src = $rf6; Code = 0 }; [void](Invoke-TmCase $sc6 'valable' -WriteOnly); $le = @($script:FkLog)
if (@($le | Where-Object { "$_".StartsWith('Pattern table A → 0: 2 track(s) written from a prepared flux (strength 0') }).Count -ne 1) { $f9 += 'M1' }
if (@($le | Where-Object { "$_" -ceq 'Zone and whole-head corrections suspended for this write: the pattern table changes the asymmetry read by drive 0.' }).Count -ne 1) { $f9 += 'M7' }
Clear-TmFiles; $script:TmSrc = @{ Src = ''; Code = 1 }; [void](Invoke-TmCase $sc6 'valable' -WriteOnly)
if (@($script:FkLog | Where-Object { "$_" -ceq 'Pattern table not used: image conversion failed (gw convert returned code 1). Usual write.' }).Count -ne 1) { $f9 += 'M2, M5' }
[void](Invoke-TmCase $scM 'coche' -WriteOnly)   # image entiere : facteur mesure sur la disquette
if (@($script:FkLog | Where-Object { "$_" -ceq 'Pattern table not used: no table learned for A → 0 (Standard 2 us); to learn one, measure all 80 cylinders of this disk with drive 0 after the write. Usual write.' }).Count -ne 1) { $f9 += "M3 : $(@($script:FkLog | Where-Object { "$_".StartsWith('Pattern') }))" }
$script:Lang = 'fr'
Chk '6b13' ($f9.Count -eq 0) "textes en anglais ; ecarts : $(if ($f9.Count) { $f9 -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Chk '6b13' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
# Aucune table apprise : la ligne promet l apprentissage seulement si le facteur de cette ecriture vient de sa disquette
$fc = @(); $m3 = 'Table par motif non employée : aucune table apprise pour A → 0 (Standard 2 us) ; '
$yes = "$($m3)pour l'apprendre, mesurez les 80 cylindres de cette disquette avec le lecteur 0 après l'écriture. Écriture habituelle."
$not = "$($m3)cette écriture ne permettra pas de l'apprendre, son facteur n'ayant pas été mesuré sur la disquette : il faudra une écriture dont « Mesurer la disquette avant l'écriture lente » aura déterminé ce facteur sur l'image à écrire, puis une mesure de la disquette par le lecteur 0. Écriture habituelle."
foreach ($c in @(@('avec mesure', $scM, $yes, $true), @('mesure sans facteur', $sc6, $not, $false), @('sans mesure', @{ Img = $imStd; Tgt = $true }, $not, $false), @('facteur de marque', @{ Img = $imStd; Tgt = $true; Reg = 'marque' }, $not, $false))) {
    [void](Invoke-TmCase $c[1] 'coche' -WriteOnly); $l = @(Get-TmLog $tmPre); $kl = $script:TargetWritePending.Pat.KL
    if ($l.Count -ne 1 -or $l[0] -cne $c[2] -or ($kl['0'] -or $kl['1']) -ne $c[3]) { $fc += "$($c[0]) : « $($l -join ' | ') », $(Format-TmValue $kl)" }
}
$script:Lang = 'en'; [void](Invoke-TmCase @{ Img = $im6; Tgt = $true } 'coche' -WriteOnly); $l = @($script:FkLog | Where-Object { "$_".StartsWith('Pattern table') }); $script:Lang = 'fr'
if ($l.Count -ne 1 -or $l[0] -cne 'Pattern table not used: no table learned for A → 0 (Standard 2 us); this write will not allow learning one, as its factor was not measured on the disk: it will take a write for which "Measure the disk before the slow write" determined that factor on the image to write, then a measurement of the disk by drive 0. Usual write.') { $fc += "anglais : « $($l -join ' | ') »" }
Chk '6b16' ($fc.Count -eq 0) "sans table apprise : promesse seulement quand la memoire de l ecriture pourra apprendre ; ecarts : $(if ($fc.Count) { $fc -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Chk '6b16' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
Clear-TmFiles

"=== bilan logic-table-motif-ecriture : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
