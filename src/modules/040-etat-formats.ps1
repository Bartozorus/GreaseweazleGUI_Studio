$script:IndexDir       = Join-Path $env:LOCALAPPDATA 'GreaseweazleGUI'
$script:LibIndexing    = $false
$script:LibSearchAt    = $null
$script:LibPendingSearch = $false
# 12.8 (lot 4a) : liste groupee des resultats, panneau de details, travail differe (bloc INFO des IPF, jeux incomplets)
$script:LibListMode    = $false            # liste des jeux affichee (12.12 : selon l affichage choisi) ; sinon arborescence
# 12.12 (interface, lot B) : liste des jeux en quatre affichages, arborescence dans l affichage « Dossiers »
$script:LibView        = 'large'           # large, small, details (liste des jeux) ou tree (dossiers) ; rc8 : 'list' retire
$script:LibViewGames   = 'large'           # dernier affichage en liste de jeux (repris quand une recherche part de « Dossiers »)
$script:LibGames       = @()               # jeux affiches, dans l ordre des titres (un jeu : les fichiers d un meme titre)
$script:LibGameByKey   = @{}               # jeux par cle de titre
$script:LibGameKeys    = New-Object System.Collections.Generic.List[string]   # cles de tri, dans l ordre de creation
$script:LibGameList    = New-Object System.Collections.Generic.List[object]   # jeux, dans le meme ordre
$script:LibGameCur     = $null             # jeu choisi : ses fichiers sont dans la liste du panneau de droite
$script:LibGameDirty   = $false            # jeux ajoutes depuis le dernier affichage de la liste
$script:LibGameColW    = 0                 # largeur de la colonne « Jeu » de l affichage « Details »
$script:LibGameColUser = $false            # colonne « Jeu » reglee par l utilisateur : elle ne suit plus la largeur de la liste
$script:LibScan        = $null             # analyse des noms par tranches : candidats, position, fiches analysees
$script:LibScanShownAt = [datetime]::MinValue
$script:LibResolved    = New-Object System.Collections.Generic.List[object]   # fiches masquees dont l etat vient d etre lu (« Originaux seulement »)
$script:LibColsFor     = 0                 # largeur du panneau pour laquelle les colonnes de la liste des fichiers sont reglees
$script:LibPendingAt   = [datetime]::MinValue
$script:LibFilter      = $null             # filtres de la liste en cours (langue, copies modifiees, originaux)
$script:LibWorkMax     = 2000              # archives ZIP examinees d office avec « Originaux seulement » : premiers resultats
$script:LibWorkAsked   = @{}               # lectures de fichiers deja demandees pour la liste en cours
$script:LibZipSkipped  = 0                 # archives ZIP laissees sans examen (au-dela de LibWorkMax)
$script:LibCoverMax    = 240               # vignettes gardees ; au-dela, la moins recemment affichee est remplacee
$script:LibCoverKeepMs = 3000              # ... sauf si elle vient d etre affichee (moins de 3 s) : le nouveau jeu garde alors son initiale
$script:LibCoverInfo   = @{}               # vignette d un jeu, par cle de titre : chemin ('' : aucune) et place dans les listes d images
$script:LibCoverSlots  = New-Object System.Collections.Generic.List[object]   # places : cle du jeu, dernier affichage
$script:LibCoverAsk    = New-Object System.Collections.Generic.List[object]   # jeux affiches dont la vignette reste a chercher
$script:LibCoverTick   = 0
$script:LibTileCount   = 0                 # images fixes au debut des listes d images (initiales, document)
$script:LibRootShown   = $false            # bandeau « Dossier et options » deplie
# 12.12 rc8
$script:LibIconW       = 104               # largeur du pave dessine en grandes icones (image fixe ou vignette)
$script:LibIconCellW   = 140               # largeur de l image de la liste en grandes icones : Windows en tire celle des cases et des titres
$script:LibTitleW      = 0                 # largeur du plus long titre de la liste des jeux (colonne des petites icones)
$script:LibTitleLens   = New-Object 'int[]' 160   # nombre de jeux par longueur de titre (caracteres), pour la colonne des petites icones
$script:LibTitleN      = 0                 # jeux comptes dans LibTitleLens
$script:LibSmallColMax = 520               # largeur maximale de la colonne des petites icones
$script:LibPaneW       = 0                 # largeur du panneau du jeu reglee a la souris (0 : automatique)
$script:LibFilesH      = 0                 # hauteur de la liste des fichiers du jeu reglee a la souris (0 : automatique)
$script:LibDrag        = $null             # separateur en cours de glissement : position de depart de la souris et taille de depart
$script:LibPicMap      = $null; $script:LibPicStamp = ''   # images de la Bibliotheque par dossier, d apres l index (Get-LibPicMap)
$script:NavOpPage      = $null             # page de l operation en cours, pour y revenir depuis le rail (Update-NavOp, 100)
$script:NavOpIdle      = 0                 # tours de minuteur au repos depuis la fin de l operation
$script:IoPathExt      = $null             # forme etendue des chemins (\\?\) acceptee par .NET : essayee au premier chemin long (Get-IoPath)
$script:LibAll         = $null             # chemins relatifs retenus par la regle des mots, avant filtres et plafond
$script:LibCand        = $null             # candidats de l index ou de la recherche de repli (Rel, Size, Kind)
$script:LibRoot        = ''; $script:LibRootLeaf = ''
$script:LibCounts      = $null             # Total, Capped, Shown, Hidden de la derniere liste
$script:LibRecCache    = @{}               # fiches analysees, par chemin relatif
# 12.13 (memoire de la Bibliotheque) : textes repetes d une fiche a l autre (dossier, jeu de disquettes, titre, variantes,
# editeur, date, extension...) gardes en un seul exemplaire, par valeur (Get-LibRecord, Get-LibNameInfo) ; table sensible
# a la casse, videe avec le cache des fiches
$script:LibStrPool     = New-Object System.Collections.Hashtable ([System.StringComparer]::Ordinal)
# 12.13 (memoire de la Bibliotheque, etape 2) : fiches (Get-LibRecord, 130) et analyses de noms (Get-LibNameInfo, 135)
# rangees dans une fiche compacte (GwRec, 030) au lieu d une Hashtable : memes cles, memes valeurs, memes acces depuis
# PowerShell, environ 1,4 ko de moins par fichier de la collection. Schemas : les cles de chaque genre de fiche ; $null
# quand le bloc C# de la Bibliotheque n a pas pu etre compile : les fiches restent des Hashtable
# 12.13 : tri de la liste des jeux par colonne, affichage « Details » (Set-LibGameSort, 130). Col -1 : ordre des titres,
# aucun en-tete marque. Pos : -1, rien a preparer ; sinon rang, dans LibGameList, du prochain jeu dont les colonnes
# restent a calculer avant le tri (Step-LibGameSort, par tranches). Applied : la liste montree est triee par colonne.
# Wait (tri par « Etat ») : des etats demandes restent a lire dans les fichiers, le tri attend la fin de ces lectures ;
# LibSortAhead : lectures demandees d avance par ce tri, au plus.
# Titres et largeurs de depart des colonnes (510), largeurs elargies pour la fleche du tri
$script:LibGameSort      = @{ Col = -1; Desc = $false; Pos = -1; Applied = $false; Wait = $false }
$script:LibSortAhead     = 64
$script:LibGameColTitles = @(); $script:LibGameColW0 = @(); $script:LibGameColAuto = @{}
# 12.13 : liste des jeux, touche de deplacement tenue (510) et panneau de droite en attente (Invoke-LibGamePick, 130)
$script:LibNavKey      = $false
$script:LibPanePending = $false
$script:LibRecSchema   = $null
$script:LibInfoSchema  = $null
# cles de l analyse d un nom dont le texte est partage ($script:LibStrPool) : celles de Get-LibNameInfo (135)
$script:LibInfoPoolKeys = [string[]]@('Title', 'Key', 'SortKey', 'SetKey', 'Variant', 'SetVariant', 'Prefix', 'Publisher', 'Date', 'Ext', 'FlagText')
if ($script:FastIndexOk) {
    try {
        $script:LibRecSchema  = [GwSchema]::new([string[]]@('Rel', 'Path', 'Name', 'RelDir', 'Size', 'Kind', 'Ext', 'Fmt', 'Info', 'SetId', 'Item', 'StateText', 'Pend'))
        $script:LibInfoSchema = [GwSchema]::new([string[]]@('Title', 'Key', 'Version', 'Date', 'Publisher', 'Disk', 'DiskNo', 'DiskTot', 'DiskLetter', 'Label', 'Langs', 'LangList', 'LangDerived', 'Multi', 'Country',
                                                            'Flags', 'FlagText', 'State', 'Modified', 'Variant', 'SetVariant', 'Sps', 'Source', 'Prefix', 'SetKey', 'Base', 'Ext', 'Rest', 'SortKey'))
    } catch { $script:LibRecSchema = $null; $script:LibInfoSchema = $null }
}
$script:LibIpfCache    = @{}               # bloc INFO lu, par chemin et taille
$script:LibSetCache    = @{}               # disquettes manquantes, par jeu (SetId)
$script:LibSort        = @{ Col = -1; Desc = $false }
$script:LibColTitles   = @()
$script:LibColW        = @(); $script:LibColAuto = @{}   # FIX4B : largeurs de depart des colonnes, largeurs elargies par le tri
$script:LibWork        = New-Object System.Collections.Queue
$script:LibWorkDone    = 0; $script:LibWorkTotal = 0
$script:LibCur         = $null; $script:LibSub = $null; $script:LibSubRecs = @(); $script:LibInfoBase = ''
$script:LibRendering   = $false; $script:LibOrigPending = $false; $script:LibThumbPath = ''
$script:LibSearchFilter = ''; $script:LibSearchInDirs = $false
$script:LibIndexHits   = 0; $script:LibFilterMs = 0; $script:LibParseMs = 0; $script:LibRenderMs = 0; $script:LibTimes = $null
$script:LibRx          = $null; $script:LibCountryLang = @{}
# 12.8 (lot 4b, D19) : liste de reference (DAT) choisie par l utilisateur, identification des fichiers
$script:LibDat         = $null             # liste lue (Read-LibDat) : chemin, en-tete, index par taille et par nom ; Ok ou Error
$script:LibDatState    = @{}               # etat d identification (ok, mod, unk), par chemin et taille (Get-LibIpfKey), avec la date lue
$script:LibDatZip      = @{}               # archives ZIP identifiees (repertoire central), par chemin, taille et date
$script:LibDatLine     = ''                # lignes « Liste de reference » du panneau de details (remplacees a la fin du calcul)
$script:LibHashCache   = $null; $script:LibHashFileCur = ''   # empreintes calculees (hash-<md5>.tsv de la racine)
$script:LibZipEnc      = $null
$script:LibDatRecheck  = $false            # FIX4B : etats identifies par lecture a revalider apres une nouvelle recherche
$script:LibDatRx       = $null             # FIX4B : expressions du format clrmamepro (Get-LibDatRx)
$script:ProgTotal      = 0
$script:ProgSeen       = $null
$script:ProgOp         = ''
# 12.11 : progression par piste (110), affichage seulement. Commande gw en cours ou derniere commande : verbe de l annonce
# de gw (ProgHead : Reading, Writing, Erasing, Converting), derniere piste vue (ProgKey), numero d essai (ProgRetry),
# pistes terminees (ProgDone : une ligne d ecriture ou d effacement annonce une piste commencee, non finie ; jamais
# decroissant pendant une commande), affichage a refaire (ProgDirty), commande en echec ou gw non lance (ProgFailed :
# l etat de fin de sequence ne remplace pas cet affichage). Etape de plusieurs commandes (passe de calibration,
# conditionnement, passe de la mesure sur l image) : plan (ProgPlan, New-ProgPlan) et poids de la commande en cours dans ce
# plan (ProgCmd). Fin de sequence : etat en attente (SeqEnd, Set-SeqEnd) et commandes lancees depuis le dernier repos
# (SeqCmds), appliques par Update-SeqEnd (minuteur principal). Aucune decision d ecriture, de controle, de calibration ni
# de restauration ne lit ces variables ; seule exception, ProgHead, lu par Get-EndRuleTotal pour que la regle de fin
# d une commande reste celle de la 12.10 pendant un gw convert (total annonce non compte)
$script:ProgHead       = ''
$script:ProgKey        = ''
$script:ProgRetry      = ''
$script:ProgDone       = 0
$script:ProgDirty      = $false
$script:ProgFailed     = $false
$script:ProgCmd        = $null
$script:ProgPlan       = $null
$script:SeqEnd         = $null
$script:SeqCmds        = 0
$script:SeqWrites      = 0       # 12.16 : effacements et ecritures lances depuis le debut de l operation (Start-Progress, 110)
# 12.11 (L11) : barre de l onglet Ecriture pendant une ecriture et son controle (Start-WriteProgress, 160) : etapes de
# l operation (prechauffage, ecriture, passes du controle), leur poids estime et la plus grande valeur affichee ; $null hors
# d une ecriture, et pendant une restauration (onglet verrouille). Affichage seulement
$script:WriteProg      = $null
# 12.11 : poids estimes d une commande gw dans un plan (Get-GwCmdUnits), en secondes : part fixe, puis par piste selon la
# commande et ses options (effacement ; ecriture, pre-effacement, verification ; relecture : base, par tour, sans --revs).
# Releves dans les journaux d un seul utilisateur (deux lecteurs a 300 tr/min) : seules leurs proportions servent, pour
# repartir l avancement d une etape entre ses commandes ; aucune duree affichee n en est tiree
$script:ProgCost       = @{ Fixed = 5.0; Erase = 0.23; Write = 0.40; PreErase = 0.21; Verify = 0.58; ReadBase = 0.2; ReadRev = 0.2; ReadNoRevs = 0.3 }
$script:ConfirmDlg     = $null   # 12.8 (D3) : bouton principal de la fenetre frmConfirm ouverte (Set-ConfirmGo)
# 12.8 (S3) : reponse de la derniere fenetre frmConfirm ('go', 'alt' : second bouton, 'close'), texte de sa liste de marque
$script:ConfirmChoice  = ''
$script:ConfirmComboText = $null
$script:ConfirmRemember = $false   # 12.12 rc12 : case « Retenir ce choix » de la derniere fenetre frmConfirm cochee (bouton principal ou second)

# Chaine d etapes (convert -> read -> compare, ou read -> analyse d alignement) executee par le timer
$script:Chain = New-Object System.Collections.Generic.Queue[scriptblock]
$script:AlignLoop   = $false
$script:AlignNextAt = $null
$script:AlignFresh  = $false    # etape 12q : mesure lancee par le bouton, aucune passe encore comparee a la serie (190, 530)
$script:QualPauseBar = $false    # 12.8 (lot 5, D20) : barre de boutons dans l etat « pause d une mesure continue » (Set-Busy)
$script:PagesBusy = $false       # 12.12 rc12 : commande gw en cours pour la zone des pages (Set-Busy, Update-PagesEnabled)
$script:AlignBest   = @{}
$script:AlignPrev   = $null
$script:AlignDisk   = $null     # 12.15 rc2 (D2) : identite de la premiere mesure de la serie comparable (Set-AlignSeries, 190)
$script:AlignReread = $null     # 12.15 rc2 (D5) : relecture des pistes en erreur d une mesure, en cours (Start-AlignReread, 190)
$script:LibStartPending = $false      # 12.15 rc2 (D8-q) : liste de la Bibliotheque a faire au premier affichage de sa page (Invoke-StartDeferred, 130)
$script:StartProfilePending = $false  # 12.15 rc2 (D8-q) : profil de la derniere image a calculer apres l affichage de la fenetre (Invoke-StartDeferred)
$script:RsDirMigrated = $false  # 12.15 rc2 (D4) : dossier des restaurations par defaut vide au chargement (Get-RestoreFolderLoaded, 300)
$script:LastCfgSave = $null     # 12.15 rc2 (D8-g) : fichier, contenu (sans _saved), texte ecrit, taille et date du dernier enregistrement de la configuration (Save-Config, 120)
$script:CfgHold = $null         # 12.15 : configuration non lue au demarrage, a garder de cote avant tout enregistrement (Load-Config, Test-ConfigFree, 120)
$script:AlignTmp    = $null
$script:AlignLast   = $null     # derniere mesure : cle 'cyl.tete' -> @{Score;Jitter;Asym;Err;Stab;Cell}
$script:AlignLastInfo = $null   # 12.11 rc3 (R7) : lecteur, tetes et heure de la derniere mesure (New-AlignLastInfo, 190)
$script:GwIsWrite   = $false    # le gw en cours est un 'write' : on capture les retries de verification
$script:GwIsErase   = $false    # 12.8.2 : le gw en cours est un 'erase' (pistes effacees, « Command Failed » avec le code 0)
$script:GwCmdFailed = $false    # 12.8.2 : « Command Failed » d un gw erase en cours (Get-GwEndRule)
$script:GwWrProtFirst = $false  # 12.16 : disquette protegee en ecriture, refusee des la premiere commande d effacement ou d ecriture de l operation (Read-GwOutput, 110)
$script:EraseLog    = $null     # 12.8.2 : pistes effacees et ecrites de l operation en cours (Start-ImageWrite, 170)
$script:ErasePass   = $null     # 12.15 : passes de l effacement avant l ecriture, simples (Plain) puis haute frequence (Start-ImageWrite, 140 ; Invoke-WriteQueueNext, 160)
$script:GwSoft      = $false    # le gw en cours est une lecture de prechauffage : code retour et piste manquante sans effet
$script:GwLastCode  = 0         # code retour du dernier gw termine (prechauffage)
# 12.11 rc3 (R5) : gw sans port (« could not open port » : rien lu ni ecrit) : une nouvelle tentative de la meme commande
# (Test-GwPortRetry, Invoke-GwPortRetry, 110) : derniere commande lancee par Start-Gw, drapeaux de la commande en cours,
# tentative en attente (@{ Args ; Soft ; At }) et son delai en ms
$script:GwLastArgs  = @(); $script:GwLastSoft = $false; $script:GwPortLost = $false; $script:GwPortRetried = $false
$script:GwPortRetry = $null; $script:GwPortRetryMs = 3000
# 12.15 rc2 (D8-k) : gw silencieux : aucune ligne de gw depuis GwSilentWarnSec secondes pendant une commande : une ligne de
# journal (Test-GwSilence, 110), sans arret. GwLastOut : heure de la derniere ligne recue (ou du lancement), GwLastLine :
# cette ligne, GwSilentWarned : ligne deja ecrite pour ce silence. 90 s : une passe d effacement haute frequence d une
# disquette entiere dure environ 41 s et gw ecrit une ligne par piste. 12.16 : silence observe (GwQuietMs), texte d apres ce que
# gw fait, dit aussi dans la barre d etat entre deux pistes et a la fin d une lecture
$script:GwSilentWarnSec = 90; $script:GwLastOut = $null; $script:GwLastLine = ''; $script:GwSilentWarned = $false
# 12.15 rc4 : surveillant des effacements (Test-GwEraseHang, Test-GwHangEnd, 110) : gw peut ne plus repondre au debut d un
# effacement haute frequence, et attendre sans fin. Apres GwHangSec secondes de silence OBSERVE sur une ligne « Erasing Track »
# (environ 0,24 s par piste en temps normal), gw est arrete et la meme commande relancee, GwHangMax fois au plus ; relance
# abandonnee plus de GwHangLateSec secondes apres l arret (PC en veille : la disquette a pu changer) ; gw toujours la
# GwHangStuckSec secondes apres l arret demande : message, et pas de relance
$script:GwHangSec = 15; $script:GwHangMax = 2; $script:GwHangLateSec = 60; $script:GwHangStuckSec = 10
# Etape 12r : effacement sans aucune piste annoncee depuis son lancement : dit apres GwNoLineSec secondes de silence observe, sans arret
# (valeur de prudence, non mesuree) ; GwNoLine : la barre d etat dit encore ce silence, ou celui de Test-GwSilence (12.16) ;
# GwHangMany : plus d une piste a pu etre effacee
$script:GwNoLineSec = 30; $script:GwNoLine = $false; $script:GwHangMany = $false
# GwHang : arret demande (@{ Kind : premier argument de la commande ; Max : relances permises ; Track ; Sec ; Disk ; At ; Tick ; Chain ;
# Queue ; WaitMs ; Stuck }) ; GwHangN : relances faites de la commande ;
# GwHangOff : « Arreter » ou fermeture, gw pas encore fini : ni arret ni relance de cette commande ; GwHangMsg : avis a montrer
# au repos (600) ; GwQuiet* : silence compte, derniere ligne vue (GwLastOut) et dernier passage du minuteur
$script:GwHang = $null; $script:GwHangN = 0; $script:GwHangOff = $false; $script:GwHangMsg = ''
$script:GwQuietRef = $null; $script:GwQuietAt = $null; $script:GwQuietMs = 0.0
# 12.16 : table de Get-GwHangRule (110), une ligne par commande gw dont le silence peut demander un arret : premier argument (Verb),
# argument qui l exclut (Not), delai en secondes (Sec, plus PerRev par tour), relances (Max), derniere ligne exigee (Line), ou
# lecture entre deux pistes (Between : au moins une piste vue, pas toutes) ; Open, pour une ecriture : au moins une piste vue, bilan
# non recu : des pistes vides sont sautees sans une ligne, et la derniere piste est couverte
$script:GwHangRows = @(
    @{ Verb = 'erase'; Not = '--revs*'; Sec = [double]$script:GwHangSec; PerRev = 0.0; Max = [int]$script:GwHangMax; Line = '^T(\d+)\.(\d+)\b[^:]*: Erasing Track'; Between = $false },
    @{ Verb = 'read'; Not = ''; Sec = 120.0; PerRev = 1.5; Max = 0; Line = ''; Between = $true },
    @{ Verb = 'write'; Not = '--help'; Sec = 120.0; PerRev = 0.0; Max = 0; Line = '^T(\d+)\.(\d+)\b[^:]*: (?:Erasing|Writing) Track'; Between = $false; Open = $true })
# 12.16 : plus long silence de la commande en cours (GwQuietMax, en ms) et ligne d avant ce silence (GwQuietMaxLine), dits au
# journal a sa fin au-dela de GwQuietLogSec secondes (600) ; GwHangWhy : cause d un arret par le surveillant autre qu un effacement
# (lecture bloquee, Test-GwHangEnd, 110), lue avec GwHangMsg par tout ce qui dit une cause ('' : effacement)
$script:GwQuietLogSec = 20; $script:GwQuietMax = 0.0; $script:GwQuietMaxLine = ''; $script:GwHangWhy = ''
# GwHangWr : l arret pose avec GwHangMsg est celui d une ecriture ; GwHangShow : son avis est a l ecran, avant une fenetre de
# decision de la calibration, qui l attend (600) ; WriteSel : champ Pistes de l ecriture de l image lancee, quand il limite les
# cylindres ou les tetes (Start-ImageWrite, 140)
$script:GwHangWr = $false; $script:GwHangShow = $false; $script:WriteSel = ''
$script:GwLastIncomplete = $false   # dernier gw termine avec le code 0 mais incomplet (prechauffage)
$script:GwDriveKey  = $null     # lecteur du gw en cours s il peut faire tourner le moteur (DriveActivity, mise a jour par le
                                # minuteur a la fin de la commande, seulement si le moteur a tourne)
$script:WriteRetries = @{}      # pistes ayant necessite des retries a l ecriture : 'cyl.tete' -> nb max de retries
$script:WriteTracks  = @{}      # pistes annoncees « Writing Track » par la derniere ecriture gw : 'cyl.tete' -> $true
$script:WriteOpen    = ''       # etape 12u : piste annoncee par gw write et pas encore finie a coup sur (Read-GwOutput, 110 ; Get-RestoreLostText, 300)
$script:WriteQueue   = New-Object System.Collections.Queue   # ecriture lente : commandes gw write restantes (une par tete)
$script:AlPos       = $null     # guide : position courante du stepper en crans declares (0 = repere)
$script:AlLastMove  = 0         # guide : dernier deplacement declare (+1 / -1 / 0)
$script:AlPosScores = @{}       # guide : position -> meilleur score moyen mesure a cette position
$script:AlignRef    = $null     # reference memorisee (meme structure)
# 12.14 : assistant d alignement du lecteur (196, 532). Cylindre lu d une piste : au moins AlignIdMin en-tetes de secteurs
# d accord, et AlignIdShare des en-tetes de la piste. Controle du capteur de piste 0 : la tete part du cylindre
# AlignHomeDepart, gw reset, lecture des cylindres AlignHomeCyls (tete 0). Test de repetabilite : AlignRepeatN retours,
# departs successifs AlignRepeatDeparts. Controle final : cylindres AlignFinalCyls, deux tetes. Pause entre deux cycles
# en continu : AlignPauseDef s par defaut, AlignPauseMax au plus (rien n est enregistre dans la configuration)
$script:AlignIdMin = 3; $script:AlignIdShare = 0.6
$script:AlignHomeDepart = 6; $script:AlignHomeCyls = @(0, 1, 2, 3)
$script:AlignRepeatN = 10; $script:AlignRepeatDeparts = @(2, 5, 10, 20, 40, 79, 1, 3, 60, 30)
$script:AlignFinalCyls = @(0, 1, 2, 39, 40, 41, 78, 79)
$script:AlignPauseDef = 2; $script:AlignPauseMax = 30
# Relecture 12.14 : signal de piste 0 encore actif a AlignTrk0Far cylindres ou plus de la position prise pour la piste 0
# (Get-AlignFaultVerdict, 196) : capteur declenche bien trop tot ; en dessous, le sens de la correction n est pas connu
$script:AlignTrk0Far = 5
# Etat de l assistant : Run (controle en cours), Mode (home, repeat, final), Pass (retour du test de repetabilite), Loop
# (en continu), Plan, Cmds et Step (commandes gw du cycle, prochaine a lancer), Fault (echec de gw du cycle), Passes
# (retours faits), Cycles (compteur), Wait et NextAt (etape en attente et heure du cycle suivant, pause du mode continu),
# Scp (fichier lu), StepNo (etape affichee), Res (dernier resultat par etape), Shown (resultat affiche)
$script:AlAssist = @{ Run = $false; Mode = ''; Pass = 0; Loop = $false; Plan = $null; Cmds = @(); Step = 0; Fault = $null; Passes = @(); Cycles = 0
                      Wait = $null; NextAt = $null; Scp = ''; StepNo = 1; Res = @{}; Shown = $null }
# 12.8 (lot 3) : etat unique de l affichage de l onglet Qualite (Set-QualityPending, Set-QualityResult, Set-QualityStale,
# Reset-QualityView ; module 195) : empty | run | result | stale ; contenu de la carte calcule (QualCard) ; ressources GDI+
# en cache (pinceaux, stylos, polices, formats, pictogrammes), liberees a la fermeture ; icones d etat de l onglet Ecriture
# (verdict du controle apres ecriture) et du verdict de la restauration
$script:QualView = @{ State = 'empty'; Kind = ''; Reason = ''; At = $null; Has = $false; Pass = 0; Drive = ''; Heads = ''; Revs = 0; NCyl = 0; RunText = ''; Res = $null }
$script:QualCard = $null
# 12.11 rc6 (R14) : hauteur de la ligne de l asymetrie attendue sur la carte (Set-QualityCardRoom, 195) et hauteur ajoutee
# en ce moment (0 : carte de 58 px de toujours)
$script:QualCardLine3H = 20
$script:QualCardRoom = 0
$script:QualGdi = @{}
$script:WCalIcon = $null
$script:WTabNotice = $null      # 12.8 (FIX-PISTES) : avis de fin d une operation de la Bibliotheque (Set-WTabNotice)
$script:RsResultIcon = $null

# Profils de precompensation (mesures le 06/10/2026, lecteur A600 en ecriture, relecture A600)
$script:PrecompStd  = '0=70:40=100:65=140'          # cellule 2 us : AmigaDOS, ADF, formats IBM/Atari
$script:PrecompLong = '0=85:20=110:40=120:65=140'   # cellule ~1,89 us : long tracks (formats proprietaires)
$script:PrecompStdDefault  = $script:PrecompStd     # profils d origine, retablis par « Effacer les calibrations »
$script:PrecompLongDefault = $script:PrecompLong
$script:PrecompHdDefault = '0=70:40=100:65=140'   # 12.7 : profil d origine haute densite (hd), celui de la 12.6 pour un ADF ou un IMG HD (H)
$script:PrecompThresholdNs = 1950                   # cellule < seuil -> profil long track
# 12.14 : precompensation selon la longueur de chaque piste d une image IPF (142). Une image est ecrite avec la courbe de
# sa famille (standard ou long track, selon sa cellule mediane) ; une piste a part des autres recoit la part t de l ecart
# entre les courbes des deux familles : t = (bits de la piste - reference des pistes de l image) / (bits de l autre
# famille - bits de la famille), borne a [0 ; 1] (Get-TrackLenShareRel ; 12.15 rc2 : borne haute TrackLenMaxExcess pour une
# image standard, voir plus bas). La part est mesuree depuis la longueur de
# reference des pistes de l image (Get-TrackLenRefBits : leur mediane, la valeur centrale haute pour un nombre pair de
# pistes, celle qui donne la famille de l image ; 12.14 version finale, Get-Median jusqu a la rc2), pour laquelle la
# valeur de la tete est reglee, et non depuis la longueur du motif de la courbe (une piste
# AmigaDOS d un IPF est plus longue que le motif standard de 1,3 %). Les longueurs des familles ne donnent que l echelle,
# avec son signe : champ Bits des courbes (motif de leur calibration), a defaut TrackLenStdBits et TrackLenLongBits. Sous
# TrackLenMinShare, la piste garde la valeur de la famille de l image.
# TrackLenPairTol : ecriture rapide (un seul profil pour les deux tetes), un cylindre n est adapte que si ses deux pistes
# ont la meme part a cet ecart pres (Get-TrackLenPlan)
$script:TrackLenStdBits = 100000
$script:TrackLenLongBits = 105500
$script:TrackLenMinShare = 0.25
$script:TrackLenPairTol = 0.1
# 12.15 rc2 (lot C, C2 puis C1) : loi au-dela de la famille long track d une image standard (part t > 1 : ecart a la
# reference plus grand que l ecart entre les longueurs des familles des courbes utilisees, Get-TrackLenFamilyBits ; 12.14 :
# part bornee a 1). Avec V1 = W x RG / RF, valeur de la part 1 : V = V1 + Kx x (t - 1) x (V1 - W) (Get-TrackLenValue, 142).
#  - TrackLenMaxExcess : part bornee a celle d une piste plus longue que la reference de 11,2 % (plus longue piste essayee
#    sur le materiel), t max = max(1 ; TrackLenMaxExcess x reference / ecart des familles) (Get-TrackLenShareRel) ; remplace
#    TrackLenMaxShare de la rc1 (part bornee a 2,1, qui bornait autrement les courbes propres et les courbes croisees).
#  - Ecriture pour un lecteur cible : Kx = TrackLenExtGain, puis V au plus TrackLenExtMaxRatio x V1. Essai du 20/12/2026 :
#    piste tres longue d une image standard ecrite par le lecteur qui ecrit, a plusieurs doses, relue par le lecteur
#    cible : gain et rapport de la dose au jitter le plus bas, arrondis par defaut. Cloture de l etape 5 : V au plus
#    max(V1, TrackLenExtTargetMaxNs) aussi, la dose au jitter le plus bas du meme essai (une dose plus forte y
#    surcompensait) : une piste dont V1 depasse celui de la piste essayee n est pas portee au-dela de cette dose.
#  - Lecteur qui ecrit pour lui-meme : Kx = TrackLenExtGainSelf (meme essai, relu par le lecteur qui a ecrit), puis V au
#    plus max(V1, TrackLenExtSelfMaxNs) : borne ABSOLUE, choisie par prudence au-dessus des doses essayees pour soi (aucune
#    ne l atteint : valeur non essayee, dite telle au journal, Get-TrackLenLogText, 142) ; jamais sous V1, la valeur de
#    la rc1 (un lecteur dont V1 depasse deja cette borne garde la valeur de la rc1). Cloture de l etape 5 : loi prolongee
#    pour soi seulement quand V1 ne depasse pas TrackLenExtSelfBaseMaxNs : l essai a ete fait sur une piste dont V1 vaut
#    le quart de la borne absolue ; un lecteur dont la courbe long track demande deja plus de la moitie de cette borne n a
#    pas ete essaye pour lui-meme et garde la valeur de la rc1 (decision a confirmer par l essai du bloc Q).
#  - Kx a 0 : part ramenee a 1, valeur de la rc1 du lecteur qui ecrit pour lui-meme ; Kx a 1 sans borne : loi de la rc1.
#  - 12.15 rc3 (P3) : W, V1 et les bornes ci-dessus sont pris avant tout arrondi au ns ; un seul arrondi, a la fin ; la
#    valeur n est jamais sous celle de la part 1 calculee sur W arrondie (12.14)
# Limites de l essai : une piste, une disquette, un couple de lecteurs ; pistes longues d autres cylindres : meme gain
# (hypothese). Reglage trackLenFix decoche : rien de cela (Get-TrackLenWrite)
$script:TrackLenMaxExcess = 0.112
$script:TrackLenExtGain = 3.5
$script:TrackLenExtMaxRatio = 3.3
$script:TrackLenExtGainSelf = 1.74
$script:TrackLenExtSelfMaxNs = 100
$script:TrackLenExtSelfBaseMaxNs = 50
$script:TrackLenExtTargetMaxNs = 195
# 12.8 (point 7) : seuils du prereglage Standard, constante unique : reglage par defaut, jugement d un original et
# garde-fou du controle apres ecriture (toujours Standard, quel que soit le reglage)
$script:JitterStdOk = 120
$script:JitterStdWatch = 250
$script:JitterOk = $script:JitterStdOk              # jitter (ns) sous lequel une piste peut etre SAINE (reglage de l Accueil)
$script:JitterWatch = $script:JitterStdWatch        # jitter (ns) sous lequel une piste est au plus A SURVEILLER, CRITIQUE au-dela
# 12.8.2 (decision du 27/10/2026) : erreurs par tour (hors classe) au plus pour l etat SAIN de Get-HealthLevel, partout ou
# il juge : onglet Qualite, controle apres ecriture et son garde-fou, source SCP de l ecriture, original en restauration,
# detection du format ; couleur de la colonne Erreurs (Get-AlLevel). 3 jusqu en 12.8.1 : le raccord d ecriture et le
# premier intervalle de la lecture, qui valaient environ 1 erreur par tour, ne comptent plus (S10, S11) ; 2 garde a peu
# pres la sensibilite de la 12.8.1 aux defauts des donnees. Une piste de la source au-dela n est pas reecrite par le
# controle de la copie (Test-SrcOverErr). Ni la calibration, ni le controle de surface, ni les courbes n utilisent
# Get-HealthLevel (CalSurfOocFloor, 560 : borne CRITIQUE de 20, inchangee).
$script:HealthErrOk = 2
# 12.15 rc2 (C4b) : piste dont les tours ne peuvent pas etre alignes (StabFallback, Get-TrackMetrics, 190 : Stab est alors
# l ecart du nombre de flux entre les tours) : jusqu a StabFallbackOk flux d ecart, la stabilite ne compte pas dans son
# etat (champ StabJ = 0, lu par tous les appels de Get-HealthLevel ; Stab garde sa valeur pour le tableau et le score).
# Au-dela, la piste est jugee comme avant. Releve des relectures de controle : repli seulement sur une piste tres longue,
# ecart de 0 a 5 flux sans erreur ni trou. Absent (fonction chargee sans 040) : stabilite toujours comptee
$script:StabFallbackOk = 6
# 12.15 rc2 (D5) : mesure unique de l onglet Qualite (ni mesure continue, ni guide de reglage) : de 1 a AlignRereadMax
# pistes en erreur (critiques ou illisibles, hors pistes sans signal et pistes protegees d un IPF) relues une fois avant le
# verdict (Start-AlignReread, 190) ; une piste sans erreur a la seconde lecture est « A SURVEILLER », jamais saine.
# Au-dela : pas de relecture, verdict de la premiere lecture. 0 ou absent : jamais de relecture
$script:AlignRereadMax = 8
# 12.11 : poids de l asymetrie dans le score de lecture d une piste (Get-TrackScore, 190 : valeur de toujours, lue aussi
# par Get-AsymSummary pour la part de l asymetrie dans le score moyen) et part des pistes lisibles, en pourcentage, qui
# doivent porter le meme signe pour que le resume de l asymetrie le dise (Get-AsymSummary ; lectures gardees du
# 02/11/2026, un lecteur en long track : toutes les pistes ou presque portaient le signe de l ecriture)
# 12.14 rc2 : une piste a asymetrie non mesuree (cle AsymNA de Get-TrackMetrics : presque aucun intervalle de 3 ou de 4
# cellules) ne recoit rien de ScoreAsymK, et AsymSignPct se compte sur les seules pistes dont l asymetrie est mesuree
$script:ScoreAsymK = 2000
$script:AsymSignPct = 80
# 12.14 rc2 : piste « sans signal » (Get-TrackMetrics, cle NoSignal, 190) : aucune structure MFM reconnue. A la mesure
# d une disquette, la piste n est pas jugee (Invoke-AlignAnalysis) ; le controle d une ecriture ne lit pas cette cle. A
# chaque tour : part des intervalles hors classe d au moins NoSignalOocShare, et jitter des intervalles de 2 cellules
# d au moins NoSignalJitterCell x cellule ; avec l analyse de stabilite (blocs du premier tour) : au moins
# NoSignalUnstableShare des blocs absents des autres tours. Releve qui fonde ces seuils : 2 105 pistes formatees
# (originaux du commerce, copies, calibrations) : part hors classe au plus 0,003, jitter au plus 0,068 cellule, blocs
# non reproductibles au plus 2,3 % ; deux pistes sans signal : 0,58 et 0,38 de hors classe, 0,187 et 0,197 cellule,
# 98 % des blocs. Bruit uniforme, en theorie : au moins 0,30 de hors classe (fenetre de classe de 0,35 cellule de part
# et d autre) et 0,7 / racine de 12 = 0,202 cellule. Une piste structuree d une autre densite compte beaucoup de hors
# classe mais son jitter reste faible et elle se relit pareil d un tour a l autre : elle reste jugee
$script:NoSignalOocShare = 0.20
$script:NoSignalJitterCell = 0.15
$script:NoSignalUnstableShare = 0.5
# 12.14 rc2 : garde de l etat du support (Invoke-AlignAnalysis, 190) : quelques pistes sans signal (fin de disquette que
# le fabricant n a pas formatee) ne changent pas l etat ; au-dela de NoSignalMaxTracks pistes, ou de la part
# NoSignalMaxShare des pistes lues (mesure de quelques pistes), l etat n est plus « SAIN » mais « A SURVEILLER » : une
# tete encrassee ou en panne lit aussi du bruit, sur toute une face ou a partir d un cylindre. Valeurs de prudence,
# sans releve : aucune capture d une lecture en defaut. Seuils absents (fonction chargee sans 040) : toute piste sans
# signal compte comme « trop »
$script:NoSignalMaxTracks = 4
$script:NoSignalMaxShare = 0.25
# 12.11 rc4 (R10) : asymetrie attendue d une disquette ecrite pour un lecteur cible avec le facteur par cylindre et relue
# par le lecteur qui l a ecrite (controle apres ecriture). La piste porte e ns de precompensation de plus (ou de moins)
# que ce lecteur n en aurait ecrit pour lui-meme sur cette disquette (courbe ecrite - D, Get-TargetTransferSpec, 140) :
# gw deplace d autant chaque transition entre un intervalle de 2 cellules et un intervalle plus long, les intervalles de
# 2 cellules sont relus plus courts, ceux de 3 et de 4 plus longs, et les rapports moyens 3T/2T et 4T/2T s ecartent de
# 1,5 et de 2 dans le meme sens. Gain g : asymetrie attendue = g x e / cellule (Get-AsymExpected, 190),
# moitie sur chacun des deux rapports. Modele ideal (lecteur qui restitue tout le deplacement ecrit, voisins
# independants) : 2,75 ; la constante retenue, plus basse, est celle qui tient sur le seul essai disponible (un couple de
# lecteurs, famille standard) : a revoir avec d autres essais, d ou les tolerances larges. AsymExpOkTol : ecart median
# mesuree - attendue au plus pour « conforme a l attendu », avec AsymExpInPct % des pistes au moins dont l ecart reste
# dans la classe verte de l asymetrie (Get-AlLevel) ; AsymExpNearTol : au plus pour « proche de l attendu » ; au-dela :
# « eloignee de l attendu » (Get-AsymSummary, 190)
# 12.11 rc7 (R16) : le gain n est plus une constante : par tete, g = 2 x pente de l asymetrie relue mesuree par la mesure
# sur l image de cette disquette (SRelAsym de l enregistrement dont le facteur est applique, bornee a ContentAsymSRelMin
# et ContentAsymSRelMax ; Get-WriteFactorPlan, 140 ; Rep.AsymGain, 170). AsymExpGainFallback : gain sans pente mesuree
# (facteur par defaut, par la marge, mesure d avant la rc6) : mediane des pentes du lecteur qui ecrit sur les essais
# (cinq mesures, hors depot), soit p = 0,85 ; 1,8 au plus (a 1,9, un des trois essais redevient « eloignee »)
$script:AsymExpGainFallback = 1.7
# 12.13 rc2 : gain propre a chaque piste (Get-TrackAsymGain, 190). Le gain d une tete vaut pour une piste de donnees ; il
# est multiplie par Gs / AsymGainRef, de AsymGainRelMin a 1, Gs etant le gain structurel de la piste relue (ScpRev.Gs,
# 030 : (a3 + a4 + 3,5 x b2) / 2, soit 2,75 dans le modele ideal ci-dessus). Essai du 04/12/2026 (hors depot, image dont
# 17 pistes sur 160 portent des donnees, trois relectures a trois precompensations) : Gs de 2,2 a 2,6 sur les pistes de
# donnees de trois images et de 0,55 a 0,93 sur les pistes vides ; gain mesure de 1,7 a 1,9 sur les premieres et de
# 0,58 sur les secondes, soit 0,78 x Gs dans les deux cas. Avec le gain de la tete pour toutes les pistes, la correction
# d une tete entiere, reglee sur la mediane de pistes presque toutes vides, depassait l attendu de 25 a 40 ns sur les
# pistes de donnees ; rejouee avec le gain par piste, elle finit a un ecart median de moins de 10 ns de l attendu sur les
# unes comme sur les autres. AsymGainRef au bas des pistes de donnees : une image pleine garde le gain de sa tete, comme
# avant. Mesure sur l image rejouee (276 : asymetrie divisee par la part de la piste) : facteur toujours non determine
# sur cette image presque vide ; sur une image a 24 pistes presque vides sur 160, facteur deplace de 1 % et t de la
# pente de 30 a 36 et de 35 a 45
$script:AsymGainRef = 2.2
$script:AsymGainRelMin = 0.2
# 12.13 : ecart a l attendu compte par le score : tendance de la tete (Set-AsymHeadTrend, 190), droite robuste de l ecart
# juge de ses pistes sur les medianes par blocs de AsymTrendBlock cylindres. Sur 15 ecritures pour un lecteur cible au
# facteur mesure, relues par lui, l erreur sur le score de la pire piste passe de 27 a 12 points en moyenne (65 a 38
# au pire) : l ecart propre a une piste ou a une zone, vu par le lecteur qui a ecrit, ne se retrouve pas a sa lecture
$script:AsymTrendBlock = 10
$script:AsymExpOkTol = 0.005
$script:AsymExpNearTol = 0.02
$script:AsymExpInPct = 80
# 12.15 rc3 : ecriture avec la table par motif : pistes a asymetrie attendue qu il faut au moins, hors celles du flux
# prepare, pour juger l asymetrie de la disquette (Get-AsymSummary, 190, que Get-TargetAsymWarn, 170, reprend) et pour que
# le score compte leur ecart a l attendu (Set-AsymHeadTrend, 190) ;
# AsymJudgeMinHead : et sur une tete, pour que cette tete compte dans le jugement (il est fait tete par tete) ; 10 par tete
# est une valeur de prudence, non mesuree
$script:AsymJudgeMin = 20
$script:AsymJudgeMinHead = 10
# 12.11 rc7 (R16) : correction par zones d une ecriture pour un lecteur cible (Get-WriteZoneScan, 170), au controle complet,
# tete par tete, sur l ecart mesuree - attendue des pistes saines converti en ns (e = ecart x cellule / g). Lissage :
# mediane de e sur les cylindres c - WriteZoneHalfWin a c + WriteZoneHalfWin ; cylindre marque du signe de cette mediane
# a WriteZoneMinNs ns au moins ; suites de meme signe fusionnees par-dessus WriteZoneGap cylindres non marques au plus ;
# zone : WriteZoneMinCyl cylindres au moins, WriteZoneMinTracks pistes retenues au moins, mediane brute de e de meme signe
# et de WriteZoneMinNs ns au moins. Correction : arrondi de -WriteZoneF x mediane, bornee a +/- WriteZoneCapNs ns, ajoutee
# a la courbe ecrite de la tete sur les cylindres de la zone (0 a la borne de la courbe ecrite, une valeur nulle reste
# nulle). Acceptee a la relecture par le lecteur qui ecrit si, sur WriteZoneMinTracks pistes saines au moins aux deux
# relectures (version finale : medianes d avant et d apres sur ces memes pistes), l ecart median s est rapproche de
# l attendue d au moins WriteZoneAccept x la correction, sans depasser WriteZoneMinNs ns de l autre cote ; sinon courbe
# d origine. Un cylindre sans piste retenue n est pas marque. Valeurs au centre de la
# region sans zone aggravee des trois essais (L de 8 a 12, S de 6 a 8, f de 0,5 a 0,6) ; f au plus 0,5 : rapport besoin
# du lecteur cible / ecart du lecteur qui ecrit de 0,45 a 1,7 sur les six zones observees
$script:WriteZoneHalfWin = 2
$script:WriteZoneMinNs = 8
$script:WriteZoneGap = 2
$script:WriteZoneMinCyl = 10
$script:WriteZoneMinTracks = 8
$script:WriteZoneF = 0.5
$script:WriteZoneCapNs = 15
$script:WriteZoneAccept = 0.5
# 12.13 rc2 : une zone ne se juge que sur des pistes dont le contenu restitue au moins WriteZoneGainRelMin du gain de
# leur tete (Get-TrackAsymGain, 190). Essai du 04/12/2026 (hors depot, image presque vide) : converti en ns avec le gain
# reduit d une piste presque vide, l ecart porte le decalage propre a son asymetrie multiplie par trois, soit 10 a 20 ns
# sur 10 a 27 cylindres de suite, le meme a trois precompensations ecrites : ce n est pas un besoin de precompensation.
# La correction d une tete entiere garde ces pistes (droite sur les medianes par blocs de toute la tete). Meme seuil
# pour la tendance du score (Set-AsymHeadTrend, 190) : sous lui, une piste est jugee sur la tendance des pistes presque
# vides de sa tete, sur leur ecart tel que lu, et les pistes de donnees sur la leur
$script:WriteZoneGainRelMin = 0.5
# 12.15 rc3 (P5) : ne plus baisser la precompensation d une zone relue « trop forte » (ecart positif) quand le facteur de la
# disquette de sa tete est mesure et au plus 1 : zone citee au journal, ni corrigee ni reecrite (Test-WriteZoneNoLower,
# Find-WriteZones, 170). Zones a ecart negatif (hausses), tete entiere, facteur au-dela de 1 ou non mesure : inchanges.
# INACTIVE ($false) : un essai avec le lecteur cible doit la confirmer avant de la mettre a $true
$script:WriteZoneNoLower = $false
# 12.11 (version finale) : conseil d une correction par zones. Zones d une tete, de meme sens, qui couvrent au moins
# WriteZoneHeadPct % de ses cylindres ecrits (perimetre du controle) : l ecart a l attendu porte sur presque toute la tete,
# ce que donne un facteur de la disquette errone (il multiplie toute la courbe de la tete), et non la forme de la courbe
# croisee ; une ligne de journal conseille de revoir ce facteur (Get-WriteZoneHeadAdvice, 170). Texte seulement : zones et
# reecritures inchangees
$script:WriteZoneHeadPct = 80
# 12.13 : correction d une tete entiere d une ecriture pour un lecteur cible (Get-WriteHeadZones, 170), au controle complet,
# quand le facteur de la disquette de cette tete n a pas ete mesure sur la disquette (marque, defaut, autre tete) : la
# mesure sur l image n ayant pas situe ce facteur, la courbe ecrite peut etre decalee sur toute la tete. Essais du 21/11 au
# 03/12/2026 (hors depot) : 5 disquettes a l ecart de toute une tete (36 a 83 ns), toutes lues decalees du meme cote par
# le lecteur cible ; 15 disquettes sans cet ecart (14 ns au plus), toutes lues centrees. Declenchement : ecart median de
# la tete de WriteHeadMinNs ns au moins, WriteZoneHeadPct % au moins de ses pistes saines du meme cote, medianes des deux
# moities de ses cylindres du meme cote. Correction par cylindre : -WriteHeadF x droite robuste de l ecart (medianes par
# blocs de WriteHeadBlock cylindres), WriteHeadCapNs ns au plus en valeur absolue. A la relecture, reponse = rapprochement
# / correction appliquee : moins de WriteHeadRespMin, la disquette ne reagit pas, courbe d origine ; sinon gardee, et si
# l ecart restant atteint encore WriteHeadMoreNs ns, seconde etape a la passe suivante : correction multipliee par
# ecart d avant / rapprochement (WriteHeadMaxMult au plus), gardee si l ecart diminue encore, sinon retour a la premiere.
# Jamais plus de WriteZoneMinNs ns de l autre cote de l attendu
# 12.13 rc6 : aussi pour une tete dont le facteur n a ete mesure que par la marge (l asymetrie ne l a pas determine),
# quand ses zones de meme sens (Get-WriteZoneScan) couvrent WriteZoneHeadPct % au moins de ses cylindres ecrits, avec un
# ecart median de WriteZoneMinNs ns au moins (et non WriteHeadMinNs) ; memes conditions et correction ensuite. Essai de la
# rc5 du 06/12/2026 (hors depot) : tete 0 mesuree par la marge a k 1,60 (+/- 0,24) au lieu d environ 1,9, ecart median
# -15,6 ns sur 92 % de ses cylindres, toutes ses pistes du meme cote ; zones corrigees de moitie (+6 a +13 ns), lecteur
# cible encore decale d environ 0,009 sur toute la tete. Configuration de l utilisateur : facteur de la marge a 0,09
# pres (ecart-type) du facteur par l asymetrie sur 23 tetes, jusqu a 0,22 a 0,38 d ecart, soit 20 a 50 ns de decalage
# que les zones (WriteZoneCapNs, WriteZoneF) ne rattrapent qu en partie
$script:WriteHeadMinNs = 25
$script:WriteHeadF = 0.8
$script:WriteHeadBlock = 10
$script:WriteHeadCapNs = 150
$script:WriteHeadRespMin = 0.25
$script:WriteHeadMoreNs = 12
$script:WriteHeadMaxMult = 4
# 12.11 rc8 (R17) : recalage de la courbe croisee par une relecture du lecteur cible (172). Decalage constant par tete, en
# ns, ajoute a la courbe ecrite pour le lecteur cible : somme des estimations des TargetRecalMaxItems dernieres ecritures
# relues / (n + p), p = (1 - TargetRecalFirstShare) / TargetRecalFirstShare, au plus +/- TargetRecalCapNs (Get-TargetRecalNs,
# 172), arrondi au ns a l application et limite a TargetRecalWShare de la valeur du cylindre (garde des disquettes a faible
# besoin, non eprouvee : elle ne joue jamais sur les essais). Part de l ecart moyen retenue apres n ecritures relues :
# f(n) = n / (n + p) ; TargetRecalFirstShare est f(1) ; meme part pour l ecart d une marque a toutes les disquettes
# (Get-TargetRecalApplied). 12.11 (decision de l utilisateur pour la version finale) : les trois
# quarts des la premiere ecriture relue, p = 1/3, puis 6/7 (0,857), 0,9, 12/13 (0,923) et 15/16 (0,9375) ; la rc8 prenait
# p = 1 (la moitie, puis 0,67, puis 0,75). Relecture admise : TargetRecalMinTracks pistes retenues au moins par tete, sur
# TargetRecalMinBlocks blocs de 10 cylindres a TargetRecalBlockTracks pistes au moins ; |ecart median| au plus
# TargetRecalMaxGapNs (au-dela, l ecart ne vient pas de la courbe croisee). Valeurs de la validation (hors depot, quatre
# ecritures, une paire de lecteurs, double densite standard), sauf TargetRecalFirstShare
# 12.12 (rc5) : plafond porte de 8 a 16 ns et seuil de la relecture de 12 a 20 ns. Avec la regle unique de la courbe
# ecrite (Get-TargetTransferSpec, 140), le recalage porte toute la part constante de l ecart entre la courbe croisee
# et le besoin du lecteur cible : 9 a 16 ns releves selon la famille (double densite standard, long track) sur les
# relectures du 22 au 28/11/2026, la ou la regle precedente en absorbait une partie sous k = 1
# 12.14 : plafond porte de 16 a 32 ns. Une tete dont les relectures successives demandent plus de 16 ns restait au
# plafond et gardait le reste de l ecart a chaque ecriture ; un recalage appris est recalcule sur ses estimations au
# chargement (Import-TargetRecal, 172), donc avec ce plafond. Une tete au plafond : la fenetre et le journal le disent et
# conseillent de refaire la calibration croisee (Get-TargetRecalHeadText, Invoke-TargetRecalOffer).
# TargetRecalMinStepNs : une relecture n est proposee que si le recalage arrondi au ns d une tete retenue au moins
# changerait d au moins cette valeur (Test-TargetRecalWorth, 172) ; sinon une ligne de journal, rien n est enregistre
$script:TargetRecalCapNs = 32
$script:TargetRecalMinStepNs = 2
$script:TargetRecalFirstShare = 0.75
$script:TargetRecalMaxItems = 5
# 12.15 rc2 (C5.4, D8-l) : ecritures gardees en memoire pour un couple lecteur qui ecrit > lecteur cible (la plus recente
# et les plus anciennes d autres disquettes, reconnues a la mesure par l empreinte de la relecture de controle, 172)
$script:TargetWriteMemMax = 4
$script:TargetRecalWShare = 0.25
$script:TargetRecalMinTracks = 60
$script:TargetRecalMinBlocks = 6
$script:TargetRecalBlockTracks = 5
$script:TargetRecalMaxGapNs = 20
# 12.12 (rc5) : TargetRule, identifiant de la regle de la courbe ecrite pour un lecteur cible (Get-TargetTransferSpec,
# 140 ; '2' : regle unique, moyenne de la part en rapport et de la part en ns). Un recalage ne vaut que pour la regle
# sous laquelle il a ete appris : blocs write.targetRecal2 et write.lastTargetWrite2 de la configuration (172, 120) ;
# les blocs write.targetRecal et write.lastTargetWrite d une version anterieure sont convertis au chargement.
# 12.13 rc4, rc5 : la hausse au-dessus de X est reportee en partie a sa mediane quand D est la courbe propre multipliee
# par un facteur k > 1 (140) ; hors garde-fous (XferHalfXShare, plancher min(regle unique, D)), cette mediane, donc le
# niveau sur lequel un recalage se regle, ne change pas : regle '2' gardee, recalages appris repris
# 12.15 rc3 (etape 12i), avant de changer TargetRule : comme CalibCalc (000), il perime toutes les tables par motif apprises
# (champ Rule, Test-PatternValid, 143), que l utilisateur ne peut parfois plus reapprendre : prevoir leur conversion
$script:TargetRule = '2'
# Le recalage n est plus tenu par regime d ecriture (rc1 a rc4 : entree « + » pour un facteur au-dessus de 1).
# TargetRecalItemKMin : minutes au plus entre la fin d une mesure sur l image et le lancement de l ecriture qui la suit,
# pour retrouver le facteur d une ecriture relue par une 12.11 (Get-TargetRecalItemK ; la mesure precede l ecriture de
# moins d une minute)
$script:TargetRecalItemKMin = 3
# 12.15 rc3 : table par motif (ecriture soignee d une image IPF pour un lecteur cible ; calcul : ScpPattern, 030). Part de la
# table appliquee PatternQ ; piste ecrite depuis l image si la table seule deplace une transition de plus de PatternMaxNs ou
# si un intervalle ecrit est plus court que PatternMinNs. PatternSpeed (durees du fichier de flux) et PatternSweeps
# (balayages du tour) : valeurs du calcul compile, tenues egales par tests\logic-table-motif.ps1. PatternZones : cylindres
# de chaque table (le cylindre 0 n en a pas)
$script:PatternQ = 0.8
$script:PatternMaxNs = 140
$script:PatternMinNs = 3200
$script:PatternSpeed = 4
$script:PatternSweeps = 6
$script:PatternZones = @(@(1, 19), @(20, 43), @(44, 64), @(65, 79))
# Apprentissage : pistes au moins par tete et zone, et par tete ; intervalles au moins par classe et changement maximal d une
# classe (ns) ; intervalles de 3 et de 4 cellules au moins par piste et par tour ; pistes non saines admises
$script:PatternMinTracks = 6
$script:PatternMinTracksHead = 24
$script:PatternMinCls = 500
$script:PatternStepNs = 30
$script:PatternMin34 = 300
$script:PatternMaxBad = 8
# Table lue dans la configuration : valeur maximale (ns, en absolu) ; bornes admises de la reponse R
$script:PatternTabMaxNs = 200
$script:PatternRMin = 0.4
$script:PatternRMax = 1.6
# Ecart maximal (ns) d un intervalle du flux converti par gw a un nombre entier de cellules ; attente de cette conversion
$script:PatternDevNs = 26
$script:PatternRefWaitMs = 60000
# Bilan court du controle (ecran de fin) : pistes nommees au plus quand des pistes du flux prepare restent non verifiees ;
# au-dela, leur nombre, le journal gardant leurs noms (Complete-WriteCheck, 170). 3 : le texte tient sur ses deux lignes avec
# des noms de lecteurs longs et une piste faible citee a cote
$script:CheckListMax = 3
# Reponse du lecteur cible, mesuree sur un seul lecteur cible (un autre peut repondre un peu autrement) : effet sur une
# transition de son propre deplacement (R), du precedent (A) et du suivant (B). Une ligne par tete (0, 1), 9 couples
# « intervalle avant | intervalle apres » dans l ordre 2|2, 2|3, 2|4, 3|2, 3|3, 3|4, 4|2, 4|3, 4|4
$script:PatternR = @([double[]](0.702, 0.740, 0.760, 0.986, 1.102, 1.139, 0.876, 0.963, 0.974), [double[]](0.692, 0.724, 0.736, 1.001, 1.093, 1.063, 0.874, 0.952, 0.951))
$script:PatternA = @([double[]](0.244, 0.269, 0.247, -0.095, -0.109, -0.097, 0.019, 0.014, 0.003), [double[]](0.259, 0.278, 0.289, -0.075, -0.095, -0.078, 0.029, 0.031, 0.008))
$script:PatternB = @([double[]](0.093, 0.023, 0.006, 0.146, 0.042, -0.006, 0.124, 0.046, -0.001), [double[]](0.096, 0.022, 0.024, 0.173, 0.029, 0.021, 0.127, 0.045, 0.051))
$script:AlignRefLabel = ''
# 12.8.2 (S11) : zone de l index (Read-ScpFile, Set-ScpTrackPost). gw ecrit les images ADF et a secteurs d index a index
# (« Terminate at index ») : la jonction d ecriture tombe sur l index, dans l espace entre le dernier et le premier
# secteur (sources gw 1.23 : AmigaDOS DD, 2 048 cellules de vide apres l index, 4,0 ms, et 3 552 avant, 7,0 ms ; ibm.360
# et ibm.720, IAM a 2,94 ms et premier IDAM a 5,1 ms, dernier secteur fini 8,5 ms avant l index, 3,0 ms pour ibm.800 ;
# atarist.720 a 880, sans IAM, premier sync a 2,8 ms au moins, dernier secteur fini 3,1 ms au moins avant l index ; IPF
# d un jeu du commerce : premier sync a 4,7 ms). Relue par un autre lecteur, elle se decale de la position de son capteur d index
# (TEAC : 0,2 a 0,64 ms apres l index ; Sony qui a ecrit : jusqu a 28 us apres, 6 us avant ; essais du 27/10/2026). 1,0 ms
# de part et d autre couvre ce decalage et reste a 1,8 ms au moins des secteurs (1,1 ms avec le decalage du TEAC). Hors
# de cette hypothese (verification du 27/10/2026) : les formats gw a petit gap apres l index (coco.* et dragon.*, synchro
# a 1,4 ms ; ensoniq.mirage, IAM a 1,0 ms ; tsc.flex, synchro a 0,9 ms), dont le premier en-tete peut entrer dans la
# zone relue par un autre lecteur : garde par synchro ci-dessous.
# Les trous de signal restent comptes partout, premier intervalle compris, sauf le trou du raccord d ecriture d un
# duplicateur ci-dessous (12.14 : l hypothese « jamais vus au raccord » d avant etait fausse pour les originaux).
# Garde-fous (revue du 27/10/2026), piste par piste : zone ecartee seulement si celle du tour 0 ne contient pas de donnees
# (Test-ScpZoneData : le raccord n est pas a l index pour une image IPF dont le raccord est ailleurs, un SCP avec bloc
# WRSP, un original non cale sur l index ou ecrit par un Amiga, un index simule) ; par tour et par bout, hors classe
# ecartes seulement s ils forment une seule grappe de ScpIdxClusterMax intervalles au plus, du debut du premier a la fin
# du dernier en ScpIdxClusterNs au plus (raccord mesure sur 30 lectures : 12 us et 4 intervalles au plus sur les copies
# gw, 38 us et 11 intervalles sur les originaux de duplicateur ; 60 us et 100 us y donnent les memes comptes) ; sinon tous
# sont comptes (defaut du support a l index). Verification du 27/10/2026 (Get-ScpZoneOoc) : une grappe prolongee au-dela
# de la zone (hors classe a ScpIdxClusterNs au plus de sa fin) fait compter le bout ; des grappes aux deux bouts d un
# meme tour (de part et d autre de l index) ne sont ecartees qu a ScpIdxClusterMax intervalles et ScpIdxClusterNs de
# distance cumulee a l index au plus (raccord du Sony a cheval : 4 intervalles et 34 us au plus) ; 0 changement sur les
# 30 lectures d essai.
$script:ScpIdxZoneNs = 1000000
$script:ScpIdxClusterNs = 60000
$script:ScpIdxClusterMax = 12
# 12.14 : trou au raccord d ecriture d un duplicateur (Get-ScpIdxJoinDrop, Set-ScpTrackPost, 190), pour la mesure d une
# disquette (Read-ScpFile -IdxJoin, Invoke-AlignAnalysis) et, depuis la 12.15, pour l original d une restauration
# (Complete-RestoreRead, 300) ; ni controle apres ecriture, ni calibration. Releve du 12/12/2026 sur les lectures SCP gardees (6 originaux du commerce en 3 tours, une
# lecture par un autre lecteur, controles d ecritures de l application, calibration ; 1 472 pistes) : aucun intervalle
# de 20 us ou plus hors de la zone de l index ; dans la zone, 68 trous sur 32 pistes (67 des originaux, 1 de l autre
# lecture), de 20,0 a 29,05 us, de -71 a +162 us de l index, jamais plus d un par tour, retrouves aux autres tours a
# 20,1 us pres sous la forme d un intervalle de 9,23 us au moins ; un seul suffisait a mettre la piste A SURVEILLER.
# Ecritures de l application : 9,3 a 10,6 us au raccord, jamais 20 us. Un tel trou n est pas compte s il est le seul
# trou de la zone dans son tour, d au plus ScpIdxJoinMaxNs (plus long mesure + 10 %), retrouve dans chaque autre tour a
# ScpIdxJoinTolNs pres sous la forme d un intervalle d au moins ScpIdxJoinMinNs (au-dessus d un 4T et de sa tolerance,
# 8,7 us), vu dans deux tours au moins, sur une piste dont la zone est sans donnees (S11). Il peut masquer un petit defaut
# fixe du support, seul, a cet endroit : dit au journal (pistes, plus long trou, distance a l index). Effets d une piste
# dont c etait le seul trou : sur la mesure, plus « A SURVEILLER » (ni sur la carte ni dans l etat du support) ; la meme
# mesure sert de relecture par le lecteur cible au recalage de la courbe croisee (Get-TargetRecalReadback, 172, qui exige
# « SUPPORT SAIN ») : sur une disquette ecrite par l application (9,3 a 10,6 us au raccord), un trou de 20 a 32 us pres
# de l index ainsi ecarte ne bloque plus le recalage (risque faible, accepte). 12.15 : aussi pour l original d une
# restauration (Complete-RestoreRead, 300), retire de la 12.14 faute de savoir si une copie porte ce trou : essai
# materiel du 18/12/2026 (un original, 22 pistes ecrites par gw depuis son flux, dont 11 avec un intervalle de 24 a
# 29 us au raccord, relues par le meme lecteur) : aucun intervalle de 20 us ou plus au raccord de la copie. 12.15 rc2
# (A4) : le controle de la copie (170) tolere ce raccord recopie, voir ScpIdxJoinTolAlignNs. Effets sur l original,
# sans jamais reduire sa garde : raccord ecarte seulement si la piste n a alors plus aucun trou (piste au seul raccord
# saine au lieu de « a surveiller » ; original aux seuls raccords plus refuse) ; piste au raccord et a un autre trou,
# meme dans un seul tour, jugee comme en 12.14 (Undo-ScpIdxJoinDrop, 190 : CritKeys, pistes ignorees au controle de la
# copie et cylindres gardes inchanges) ; ligne « Restauration : » au journal
$script:ScpIdxJoinMaxNs = 32000
$script:ScpIdxJoinTolNs = 50000
$script:ScpIdxJoinMinNs = 9000
# 12.12 : verification du contenu par l application (170 : Start-ContentRef, Add-ContentCheck) : flux de
# reference de l image ecrite, produit par gw convert, compare aux relectures du controle par blocs (ScpStats.Instability
# a deux tours, 030), dans les deux sens, hors de la zone de l index (ContentCheckZoneNs a chaque bout du tour) ; gw
# convert est attendu ContentCheckWaitMs au plus a la premiere analyse. ContentCheckOn faux : rien n est lance.
# rc9 (etape 2) : la comparaison decide pour les pistes « sures » (Get-ContentSureKeys, 170) : celles dont la zone de
# l index, que la comparaison ecarte, ne porte que le blanc de piste, ContentSureGapNs au moins de chaque cote (image
# ADF ; piste ordinaire d un IPF : 11 blocs, densite 2, ContentSureMaxBits au plus). Une piste sure dont le contenu
# differe de l image est critique et reecrite ; quand toutes les pistes ecrites sont sures, la verification de gw
# n est pas demandee (Get-WriteContentPlan, 140). Autres pistes : une ligne de journal seulement, comme a l etape 1.
# ContentOff : images ('*' : toutes) pour lesquelles la comparaison a fait defaut pendant la seance, alors que la
# verification de gw n etait pas demandee : elle est gardee pour elles ensuite (Set-ContentOff, Test-ContentOff, 170)
$script:ContentCheckOn = $true
$script:ContentCheckZoneNs = 1000000
$script:ContentCheckWaitMs = 15000
$script:ContentSureGapNs = 1500000
$script:ContentSureMaxBits = 101600
# 12.13 : blanc de piste d un IPF : sa moitie centrale est ecartee de la comparaison (gw y place son raccord d ecriture
# quand le blanc n est pas a l index, Get-ContentGapWindows, 170) ; blanc de moins de ContentCheckGapMinNs : rien n est
# ecarte
$script:ContentCheckGapMinNs = 2000000
$script:ContentOff = @{}
# 12.15 rc2 (A3) : restauration en copie de flux, contenu de la copie compare a l original (Add-ContentCheck, 170), deux
# comparaisons : (a) celle de l image (Compare-TrackContent, zone de l index ecartee), pistes a zones de l original exclues
# (leur verdict de zone decide) ; (b) a travers l index (Compare-TrackSplice, 170 : ScpStats.SpliceDiff, 030), fenetre de
# ContentSpliceWinNs de chaque cote de l index (3 ms de plus cote copie), calage sur ContentSpliceMinAnchors bloc(s)
# unique(s) au moins. Rejeu de l etape 3 (19 paires de relectures, 1 533 pistes) : avec 8 blocs, 4 des 12 pistes glissees
# d une copie n etaient plus comparables ; avec 1, 12 / 12 / 0 / 0 comme le prototype, aucun faux positif ; 3 et 6 ms
# donnent les memes pistes
$script:ContentSpliceWinNs = 6000000
$script:ContentSpliceMinAnchors = 1
# 12.15 rc2 (A4) : raccord du duplicateur recopie sur la copie d une restauration de flux (Get-ScpJoinRef, Get-ScpJoinTol,
# Set-ScpTrackPost, 190 ; Invoke-WriteCheckAnalysis, 170) : plages du raccord de l original (Rep.JoinRef, Set-RestoreRepRules,
# 300 ; jamais avec un index simule) deplacees du decalage du contenu de la copie AVANT l index (Get-SpliceJoinShiftNs,
# 170 : SpliceDiff sur la fin du tour seule, calage sur ContentSpliceMinAnchors bloc(s) unique(s) au moins, mediane des
# tours ; rejeu du 20/12/2026 sur F2-check-r0-0 : le decalage de (b), pris a travers l index, vaut celui du debut du tour
# suivant, +4 a +12 us, alors que le raccord recopie, 0,2 ms avant l index, est decale de -24 a -72 us : 33 pistes
# restaient faibles ; avec 8 blocs au moins, 9 pistes de plus n etaient pas calees, alors qu avec 1 bloc leur decalage
# est unique dans chaque tour et voisin de celui des autres pistes) ; un
# intervalle hors classe ou un trou de la copie n est pas compte si son debut ET sa fin sont dans la plage, a
# ScpIdxJoinTolAlignNs pres (verification du 19/12/2026 : dans le repere du contenu, 757 intervalles toleres, tous a
# 19,2 us au plus du raccord de l original). Gardes : ScpIdxClusterMax hors classe et un trou de ScpIdxJoinMaxNs au plus
# par tour, grappe restante de la zone de l index a ScpIdxClusterNs au plus de l index (G6), contenu identique a
# l original par (a) et (b) (sinon piste relue sans tolerance). Sans decalage mesure : aucune tolerance
$script:ScpIdxJoinTolAlignNs = 20000
# 12.15 rc3 (A4) : meme raccord, piste dont aucun bloc unique ne permet de mesurer le decalage du contenu avant l index :
# quand son contenu est celui de l original par (a) et (b), la grappe est cherchee a ScpIdxJoinFreeNs au plus de sa place sur
# l original (Get-ScpJoinFreeShift, 190 ; Set-ContentJoinTolGuard, 170), avec les memes gardes. Decalages mesures sur les
# pistes calees : 224 us au plus
$script:ScpIdxJoinFreeNs = 250000
# 12.15 rc2 (A2, A1) : fin d ecriture placee dans un espace vide (bloc WRSP du fichier ecrit, New-FluxWriteImage, 192) :
# variable du reglage fluxSplice (table ci-dessous, Get-Setting et Set-SettingStore, 120), vrai par defaut. Avant l ecriture,
# annonce des pistes dont l index tombe dans des donnees (Complete-RestoreRead, 300) ; apres, les textes suivent le fichier
# reellement ecrit (Get-RestoreSpliceView, 300)
$script:FluxSpliceOn = $true
# 12.15 rc2 (A1) : garde du point recalcule sur le fichier ecrit (flux regularise) : meme point que sur l original a
# FluxSpliceGuardCells cellules pres, sinon valeur 0 (fin a l index) sur la piste
$script:FluxSpliceGuardCells = 64
# 12.15 rc2 (B4) : bouts bruts de chaque tour regularise (raccord d ecriture de la capture gardee), en ns
# 12.15 rc3 : une piste au raccord d ecriture du duplicateur (Restore.Read.JoinKeys) est regularisee : ce raccord, a moins de
# ScpIdxZoneNs de l index, reste dans ces bouts bruts. Si FluxRegularKeepNs devenait inferieur a ScpIdxZoneNs, ces pistes
# seraient de nouveau recopiees telles quelles (Invoke-FluxWritePrep, 140)
$script:FluxRegularKeepNs = 1000000
# 12.15 rc3 : piste recopiee telle quelle si le tour 0 ou le tour 1 a, hors de ces bouts, plus de FluxAmbigMax intervalles
# dans une classe mais a plus de FluxAmbigCells cellule de sa valeur (ScpStats.Ambiguous, 030 ; New-FluxWriteImage, 192).
# Une piste ordinaire n en a presque pas ; une piste protegee, aux zones de vitesse decalee, en a beaucoup plus
$script:FluxAmbigCells = 0.30
$script:FluxAmbigMax = 4
# 12.15 rc3 : copie de flux : piste dont la source est deja au-dela du jitter « bon » (JitterStdOk) : relue sans autre
# defaut et a moins de SrcJitterNearNs (ns) de sa source, elle n est pas reecrite ; sinon elle l est une fois
# (Get-SrcLimitNoRewrite, 170). Choix de prudence, a confirmer par les essais
$script:SrcJitterNearNs = 15
# 12.15 rc2 (A1) : fichier ecrit de la derniere ecriture d une copie de flux (Invoke-FluxWritePrep, 140) et fin d ecriture
# de chaque piste dite par gw (Read-GwOutput, 110 : « Write all » ou « Terminate at index ») ; $null hors de ces ecritures
$script:FluxWrite = $null
$script:WriteSplice = $null
# 12.15 rc2 (D6) : part des pistes que les reecritures du controle visent, une passe, dans la duree annoncee d une ecriture
# soignee (Get-WrModeMinutes, 147) [estimation : 16 a 48 pistes sur 160 dans les essais du 17 au 19/12/2026]
$script:WrRewriteShare = 0.25
# 12.15 rc2 (D8-13) : effacements haute frequence avant chaque reecriture d une passe du controle (pistes faibles et
# zones, Invoke-WriteCheckAnalysis, 170), double densite : 1, comme en rc1 (essai du 20/12/2026 : 3 effacements au lieu
# d un, sans gain mesurable). Ne depend pas du reglage eraseHfreqPasses (ecriture de l image). 12.15 rc3 : remplace, pour
# peu de pistes en ecriture soignee, par l effacement renforce (HardErasePasses, plus bas)
$script:RewriteErasePasses = 1
# 12.15 rc3 : nombre de passes d effacement avant une ecriture soignee (reglage eraseHfreqPasses) a partir duquel la premiere
# moitie, arrondie a l inferieur, se fait en effacement simple (gw erase sans --hfreq) et le reste en haute frequence
# (Get-ErasePassSplit, 150). Faits mesures le 23/12/2026, sur un seul disque et un seul couple de lecteurs, disque
# auparavant reecrit en entier par le lecteur cible, lectures du lecteur cible : (1) a nombre de passes egal, une moitie
# simple puis une moitie haute frequence laisse moins de traces de l ancien contenu que des passes toutes haute frequence ;
# (2) des passes simples suivies d une seule passe haute frequence sont moins bonnes que des passes toutes haute frequence :
# au moins autant de passes haute frequence que de simples, et la derniere avant l ecriture est haute frequence ; (3) sous
# ce nombre de passes, rien n a ete essaye : toutes restent haute frequence ; (4) la relecture par le lecteur qui ecrit ne
# montre pas de degradation avec la moitie simple
$script:PlainEraseMinPasses = 8
# 12.15 rc3 : effacement renforce des pistes difficiles (reglage hardErase, plus bas) : HardErasePasses effacements simples
# puis HardErasePasses effacements haute frequence, la recette du reglage a 16 passes, sur les seules pistes concernees.
# Regle A, avant l ecriture (Get-HardErasePlan, 150) : pistes tres longues ou protegees d une image IPF. Regle B, avant une
# reecriture du controle (Invoke-WriteCheckAnalysis, 170) : pistes de la passe, quand elles sont HardRewriteMaxTracks au
# plus (au-dela, c est le disque entier qui est en cause : effacement d avant). La recette a 16 passes a ete mesuree meilleure
# que celle a 8 sur des pistes ORDINAIRES d une disquette, avec un couple de lecteurs ; essayee aussi sur les pistes
# difficiles de quelques disquettes relues par le lecteur cible (campagne du 24 et du 25/12/2026) : gain non demontre, aucun
# effet nuisible etabli, reglages inchanges. Le lecteur qui ecrit ne voit presque pas ce que ces passes enlevent :
# l application ne detecte donc pas un besoin d effacement, elle applique la recette la ou la marge de lecture est la plus mince
$script:HardErasePasses = 8
$script:HardRewriteMaxTracks = 16
# 12.15 rc2 (A3, cloture de l etape 4) : piste ecrite avec un point de fin d ecriture (bloc WRSP) : (a) ecarte l espace vide
# du point, de son debut a la synchro qui le suit, et ContentSpliceWrspMarginNs de plus de chaque cote (Get-ContentSpliceWin,
# 170) ; (b) decide seule de sa reecriture (Set-ContentVerdicts). Rejeu du 20/12/2026 (copie ecrite avec ces points, relue
# par le meme lecteur) : 0,5 ms retire la difference de l espace vide d une piste que 0 et 0,25 ms laissaient
$script:ContentSpliceWrspMarginNs = 500000
# Cloture de l etape 5 : meme piste : (a) compte avec des bords tolerants a un decalage du contenu de la copie de moins de
# ContentSpliceEdgeNs (Compare-TrackContent, Add-ContentSpliceCheck, 170) ; une difference restante rend la piste
# differente (reecrite), des blocs seulement aux bords ne sont qu un constat. Rejeu du 20/12/2026 : decalage du contenu
# de 224 us au plus sur les pistes ecrites avec un point, 72 us au plus sur celles qui finissent a l index
$script:ContentSpliceEdgeNs = 500000
# 12.15 rc3 (A2) : intervalle de la copie lu juste hors de sa classe, alors que la classe la plus proche est celle de
# l original au meme endroit : pas une difference de contenu, il ne compte que pour la qualite (Get-SnappedFlux, 170).
# Meme endroit : ContentSpliceSnapCtx intervalles voisins de chaque cote identiques dans l original, a ContentSpliceSnapWin
# intervalles au plus de la place attendue ; plus de ContentSpliceSnapMax hors classe dans le tour : rien n est ramene. Les
# bornes des classes ne changent pas (des bornes plus larges partout donnaient de fausses differences)
$script:ContentSpliceSnapCtx = 16
$script:ContentSpliceSnapWin = 700
$script:ContentSpliceSnapMax = 500
# Somme des ecarts (cellules) de l intervalle et de ses 2 voisins de chaque cote : au-dela, vrai glissement, jamais ramene.
# Meme borne pour la somme des ecarts des intervalles hors classe a ContentSpliceSnapCtx rangs au plus de lui
$script:ContentSpliceSnapSum = 0.5
# Garde par synchro (verification du 27/10/2026, Test-ScpZoneSync) : zone aussi jugee « avec donnees » si le tour 0
# contient la double synchro MFM 0x4489 (classes ScpIdxSync : AmigaDOS, IBM et Atari MFM) qui commence a moins de
# ScpIdxZoneNs apres l index, ou a moins de ScpIdxSyncBeforeNs avant la fin du tour 0 (secteur a cheval sur l index) : un
# defaut dans le seul bloc riche de la zone, ou un secteur a donnees uniformes (zeros) a cheval sur l index, ne la font
# plus prendre pour du vide. Un secteur AmigaDOS dure 17,4 ms ; la derniere synchro d une copie gw est a 20,6 ms au moins
# de l index (30 lectures d essai), celle d ibm.800 et d atarist.880 a 19,5 ms environ : une erreur de ce cote compte la
# zone (fausse alerte possible), elle ne masque rien.
$script:ScpIdxSync = '3434324343'
$script:ScpIdxSyncBeforeNs = 18500000
# Tour de moins de 100 ms (plus de 600 tr/min) : plusieurs index par rotation (disque a secteurs durs lu sans
# --hard-sectors) : ni zone de l index, ni tours alignes
$script:ScpIdxMinRevNs = 100000000
# 12.8.2 (S12) : stabilite sur tours alignes, a partir de 3 tours (avec 2 tours, un seul compte de B a A : une variation
# a travers l index serait invisible ; ecart du nombre de flux, comme avant). Classes calculees sur ScpPostWin
# intervalles a chaque bout du tour 0 (ancres, zone de l index ; tout le tour au besoin) et sur ScpRevWin a chaque bout
# des autres tours (zone de l index et recherche des ancres, environ 9 ms en double densite ; segment classe a part
# au-dela) ; tout le tour si les ScpZoneWin intervalles d un bout durent moins de ScpIdxZoneNs (512 intervalles : plus de
# 2 ms en double densite). Ancre : Len intervalles consecutifs (comme les blocs de ScpStats.Instability), cherchee a
# +/- Win puis +/- Win2 de sa position attendue (le deplacement de l index est de quelques flux ; Win2 : celui du C#),
# Tries positions essayees et Cand candidats au plus par bout du tour 0. Donnees dans la zone de l index (meme critere de
# bloc, moities uniques aussi) : pas de ZoneStep intervalles apres un bloc trop uniforme, de Len / 2 apres un motif
# periodique, ZoneTries blocs au plus par bout.
# 12.10 (S13, Get-ScpStructOoc) : intervalles hors classe reproductibles d un tour a l autre a la meme position (indice
# d intervalle a ScpStructTol pres, plus l ecart des comptes de flux), dans tous les tours : non comptes comme erreurs
# (raccord d ecriture d une longue piste, protection a intervalles fixes, petit defaut fixe du support)
# Plafond ScpStructMax (decision du 09/11/2026, mesure sur 1 920 pistes reelles, v1210\struct-cap) : une piste dont un tour
# compte plus de ScpStructMax intervalles reproductibles n en voit aucun retire (tout compte, comme en 12.9) et est
# signalee (Post.StructOver). Par tour : disquette long track ecrite au TEAC et passe p1 de la mesure sur l image, 1 a 4
# (raccord d ecriture, marqueurs de protection) ; originaux proteges : 1 a 4 sur l un, 17 sur une piste Copylock d un
# autre, 4,67 a 8,33 sur 4 pistes et 35 a 121 sur les pistes abimees d un troisieme ; disquette abimee :
# 7,33 a 237,67 sur 75.0 a 79.1 ; ecriture ratee d une passe extreme de la mesure (p4, 65.1 a 69.1) 129 a
# 259, soit 70 % de leurs erreurs : une erreur d ecriture systematique se reproduit a la meme position. Tout ou rien par
# piste : jamais de retrait partiel jusqu au plafond.
$script:ScpStructOn  = $true
$script:ScpStructTol = 3
$script:ScpStructMax = 6
# 12.15 rc2 (B1) : zones de cellule decalee d une piste protegee contre la copie (Get-ScpCellZones, Test-ScpZoneMatch,
# 190). Tour decoupe en fenetres de ScpCzWin intervalles ; cellule locale d une fenetre = somme des intervalles classes /
# somme de leurs classes (classes a la cellule du tour, ScpStats.Classes). Zone : au moins ScpCzMinWin fenetres
# consecutives decalees d au moins ScpCzCore, de meme signe, etendue tant que le decalage reste d au moins ScpCzEdge ;
# zones d un tour sur plus de ScpCzMaxShare du tour : autre cellule, pas des zones ; zone de la piste retrouvee dans tous
# les tours (recouvrement ScpCzOverlap, meme signe). Seuils regles hors materiel sur des lectures d originaux proteges et
# non proteges (aucune fausse detection) ; l amplitude d une meme zone varie d un lecteur a l autre d un point environ,
# d ou une tolerance plus large entre deux lecteurs. Copie jugee par comparaison a l original : ecart du decalage au
# plus ScpCzDiffSame (meme lecteur) ou ScpCzDiffCross (lecteurs differents), irregularite de la zone au plus ScpCzDispK
# fois celle de l original (rapportee a celle du reste de la piste), hors classe a la cellule locale au plus HealthErrOk
# de plus par tour. Sans ScpCzWin (fonction chargee sans 040) : aucune zone
$script:ScpCzWin = 512
$script:ScpCzCore = 0.03
$script:ScpCzEdge = 0.015
$script:ScpCzMinWin = 4
$script:ScpCzOverlap = 0.5
$script:ScpCzMaxShare = 0.5
$script:ScpCzDiffSame = 0.01
$script:ScpCzDiffCross = 0.015
$script:ScpCzDispK = 1.5
# Cloture de l etape 4 : copie relue par le lecteur qui a lu l original, zones reproduites : hors classe locaux de la copie
# au plus ceux de l original + ScpCzOocTol par tour : non comptes au-dela de HealthErrOk (Set-RepZoneVerdicts, 170 ; rejeu
# du 20/12/2026 : copie fidele d une piste a zones, 2,33 a 3 hors classe locaux par tour selon la relecture, reecrite a
# chaque passe et restauration « a verifier »)
$script:ScpCzOocTol = 1.0
# 12.15 rc2 (B3c / D8-b) : cylindres d un original de restauration au-dela de la geometrie double densite standard
# (80 cylindres, 0 a 79) : une piste sans signal a partir de RestoreStdCyls est « non formatee » au bilan (UnfKeys,
# Complete-RestoreRead, 300), toujours critique pour la garde et le controle de la copie. Absent : aucune
$script:RestoreStdCyls = 80
# 12.15 rc2 (B6) : groupe de pistes faibles en fin de tete a la lecture de l original (Get-RestoreEdgeGroup, 300) : au moins
# RestoreEdgeMin cylindres consecutifs parmi les RestoreEdgeSpan derniers cylindres formates. Absent : aucun conseil
$script:RestoreEdgeMin = 3
$script:RestoreEdgeSpan = 10
# 12.12 rc8 : critere renforce du controle d une ecriture pour un lecteur cible (Get-TargetStrictKeys, 170) : au-dela de
# ce nombre de pistes saines ou le premier controle compte des erreurs, il ne s applique pas (disquette ou lecteur bruite :
# les reecrire toutes n y changerait rien). Sur les ecritures relevees a l essai : aucune piste le plus souvent, quelques-unes au plus
$script:TargetStrictMax = 16
$script:ScpPostWin = 4096
$script:ScpRevWin = 2048
$script:ScpZoneWin = 512
$script:ScpAnchor = @{ Len = 32; Win = 64; Win2 = 600; Tries = 128; Cand = 4; ZoneStep = 4; ZoneTries = 96 }
$script:ScpPostFail = $null                         # echecs du post-traitement d un fichier (Read-ScpFile, Set-ScpTrackPost)

# --- Reglages a source unique (12.8, point 7) ----------------------------------
# Un reglage modifiable depuis plusieurs interfaces, ou enregistre dans la configuration, est defini ici une seule fois :
# section et cle JSON, type, defaut, bornes ; enum : codes independants de la langue, dans l ordre des elements des
# listes liees (Json 'index' : enregistre par son rang, l entier de la 12.7). LegacyKey et Legacy : cle et anciens textes
# traduits relus (configuration 12.7 enregistree en francais ou en anglais) ; Text : le texte de la langue de
# l interface est encore ecrit sous LegacyKey, pour qu une 12.7 relise la configuration. Var : valeur gardee dans la
# variable du script que lit le code (Get-Setting, Set-SettingStore). Lecture, enregistrement, defauts, liaisons et
# propagation : 120-fn-configuration (Import-Settings, Export-Settings, Reset-Settings, Register-SettingCtl, Set-Setting).
$script:SettingDefs = [ordered]@{
    drive              = @{ Sec = 'global';  Key = 'drive';              Type = 'enum';   Def = 'A';      Codes = @('A', 'B', '0', '1', '2', '3') }
    calMode            = @{ Sec = 'write';   Key = 'calMode';            Type = 'enum';   Def = 'std';    Codes = @('std', 'fine', 'level'); Json = 'index' }
    slowWrite          = @{ Sec = 'write';   Key = 'slowWrite';          Type = 'bool';   Def = $false }
    warmSlowWrite      = @{ Sec = 'write';   Key = 'slowWarmup';         Type = 'bool';   Def = $true }
    warmFullCalib      = @{ Sec = 'write';   Key = 'calibWarmup';        Type = 'bool';   Def = $true }
    warmMinutes        = @{ Sec = 'write';   Key = 'calWarmupMinutes';   Type = 'double'; Def = 5.0;      Min = 0.0; Max = 30.0; Var = 'CalWarmupMinutes' }
    levelBeforeWrite   = @{ Sec = 'write';   Key = 'levelBeforeWrite';   Type = 'bool';   Def = $true }
    # 12.8 (S3, decision du 21/10/2026) : mesure de la disquette avant une ecriture lente : calibration rapide ('quick') ou
    # mesure complete de cette disquette ('complete', reference du lecteur inchangee) ; liste cmbWLevelMode de l onglet
    # Ecriture, dans l ordre de ses elements. 12.8.1 (spec-1281 § A.1) : mesure sur l image a ecrire ('content', nouveau
    # defaut) en tete de liste ; une configuration 12.8 a 'quick' passe a 'content' une fois (Update-LegacyLevelMode)
    levelBeforeWriteMode = @{ Sec = 'write'; Key = 'levelBeforeWriteMode'; Type = 'enum'; Def = 'content'; Codes = @('content', 'quick', 'complete') }
    # 12.12 rc12 (demande de l utilisateur du 30/11/2026) : fenetre « Mesure de la disquette » avant une ecriture lente
    # (Start-ContentMeasure, 276) : la montrer ('ask'), ou appliquer sans elle le choix retenu, mesurer ('measure') ou ecrire
    # sans mesure ('nomeasure'), avec la marque de la page « Ecrire » ; liste de la page « Parametres » (540) et case
    # « Retenir ce choix » de la fenetre. Cle neuve write.measureAsk, ignoree par une version precedente
    measureAsk         = @{ Sec = 'write';   Key = 'measureAsk';         Type = 'enum';   Def = 'ask';    Codes = @('ask', 'measure', 'nomeasure') }
    # 12.8.1 (spec-1281 § A.4) : niveaux moyen et bas de la mesure sur l image (k x courbe du lecteur, le haut vaut 1),
    # dans la configuration seulement ; controles ensemble au chargement (Test-ContentLevelSettings : bas <= moyen - 0,2)
    contentKMid        = @{ Sec = 'write';   Key = 'contentKMid';        Type = 'double'; Def = 0.6;      Min = 0.3; Max = 0.8; Var = 'ContentKMid' }
    contentKLow        = @{ Sec = 'write';   Key = 'contentKLow';        Type = 'double'; Def = 0.25;     Min = 0.0; Max = 0.5; Var = 'ContentKLow' }
    # 12.9 (D6) : mesures sur l image dont les relectures (SCP par passe) et le fichier compagnon JSON sont gardes dans
    # TempDir\mesures-image, dans la configuration seulement ; 0 : relecture unique supprimee a chaque passe (12.8.2)
    contentKeepMeasures = @{ Sec = 'write';  Key = 'contentKeepMeasures'; Type = 'int';   Def = 5;        Min = 0; Max = 20; Var = 'ContentKeepMeasures' }
    precompProfile     = @{ Sec = 'write';   Key = 'precompProfileCode'; Type = 'enum';   Def = 'auto';   Codes = @('auto', 'std', 'long', 'manual'); LegacyKey = 'precompProfile'; Text = $true
                            Legacy = @{ 'Auto (selon image)' = 'auto'; 'Auto (from image)' = 'auto'; 'Standard 2 us' = 'std'; 'Long track 1,89 us' = 'long'; 'Long track 1.89 us' = 'long'; 'Manuel' = 'manual'; 'Manual' = 'manual' } }
    precompThresholdNs = @{ Sec = 'write';   Key = 'precompThresholdNs'; Type = 'int';    Def = $script:PrecompThresholdNs; Min = 0; Max = 100000; Var = 'PrecompThresholdNs' }
    homeCalHeads       = @{ Sec = 'ui';      Key = 'homeCalHeads';       Type = 'bool';   Def = $true }
    homeCalCyls        = @{ Sec = 'ui';      Key = 'homeCalCyls';        Type = 'int';    Def = 0;        Min = 0; Max = 84 }
    # 12.10 (lot 1, A1-tendance, D1) : tendance lissee de la fenetre Courbe (case chkCurveTrend, affichage seul), cochee par
    # defaut ; cle neuve ui.curveTrend, ignoree par une 12.8
    curveTrend         = @{ Sec = 'ui';      Key = 'curveTrend';         Type = 'bool';   Def = $true }
    alignPreset        = @{ Sec = 'align';   Key = 'presetCode';         Type = 'enum';   Def = 'std';    Codes = @('quick', 'std', 'full', 'custom'); LegacyKey = 'preset'; Text = $true
                            Legacy = @{ 'Rapide (5 cylindres)' = 'quick'; 'Quick (5 cylinders)' = 'quick'; 'Standard (0-70 pas 10)' = 'std'; 'Standard (0-70 by 10)' = 'std'; 'Complet (0-79)' = 'full'; 'Full (0-79)' = 'full'; 'Personnalisé' = 'custom'; 'Custom' = 'custom' } }
    # 12.12 rc12 (demande de l utilisateur du 30/11/2026) : mesure de l onglet Qualite jugee pour le lecteur cible du
    # lecteur qui mesure (case chkAlTarget, 530 ; Get-TargetMeasurePlan, 172), cochee par defaut. Cle neuve align.targetJudge
    alTargetJudge      = @{ Sec = 'align';   Key = 'targetJudge';        Type = 'bool';   Def = $true }
    # 12.13 : correction d une tete entiere d une ecriture pour un lecteur cible au controle (Get-WriteHeadFixPlan, 140 ;
    # Get-WriteHeadZones, 170), active par defaut ; ligne de la page « Parametres » (540), sans case dans l onglet Ecriture.
    # Cle neuve write.headFix
    targetHeadFix      = @{ Sec = 'write';   Key = 'headFix';            Type = 'bool';   Def = $true }
    # 12.14 : precompensation adaptee a la longueur de chaque piste d une image IPF (Get-TrackLenPlan, 142), active par
    # defaut ; ligne de la page « Parametres » (540), sans case dans l onglet Ecriture. Cle neuve write.trackLenFix
    trackLenFix        = @{ Sec = 'write';   Key = 'trackLenFix';        Type = 'bool';   Def = $true }
    # 12.15 : nombre TOTAL d effacements complets et successifs avant l ecriture de l image en ecriture lente (« Soignee »)
    # (Get-WriteErasePasses, 150) ; 1 : un seul, comme en 12.14. Ligne de la page « Parametres » (540). Cle neuve
    # write.eraseHfreqPasses, ignoree par une version precedente. 12.15 rc3 : il compte les passes simples et les passes
    # haute frequence (PlainEraseMinPasses, plus haut ; Get-ErasePassSplit, 150) ; la cle garde son nom, pour que les
    # configurations existantes restent lues
    eraseHfreqPasses   = @{ Sec = 'write';   Key = 'eraseHfreqPasses';   Type = 'int';    Def = 8;        Min = 1; Max = 16 }
    # 12.15 rc3 : effacement renforce des pistes difficiles d une ecriture soignee (HardErasePasses, plus haut ;
    # Test-HardErase, 150), coche par defaut. Cle neuve write.hardErase, ignoree par une version precedente
    hardErase          = @{ Sec = 'write';   Key = 'hardErase';          Type = 'bool';   Def = $true }
    # 12.15 rc2 (A1, A5) : copie de flux SCP ecrite avec un point de fin d ecriture dans un espace vide (bloc WRSP d un fichier
    # derive, New-FluxWriteImage, 192), coche par defaut ; variable FluxSpliceOn. Cle neuve write.fluxSplice
    fluxSplice         = @{ Sec = 'write';   Key = 'fluxSplice';         Type = 'bool';   Def = $true;    Var = 'FluxSpliceOn' }
    # 12.15 rc2 (B4) : restauration en copie de flux : flux regularise par l application (ScpStats.Regularize) dans le fichier
    # derive ; decoche par defaut (essaye sur un seul original avec un seul couple de lecteurs : pistes regularisees, pistes au
    # raccord comprises, relues par le lecteur cible aussi bien ou mieux que celles de l original ; pas encore essaye sur la
    # machine d origine). Cle neuve restore.regular
    restoreRegular     = @{ Sec = 'restore'; Key = 'regular';            Type = 'bool';   Def = $false }
    # 12.15 rc3 : table par motif des ecritures soignees d une image IPF pour un lecteur cible (143) ; coche par defaut : sans
    # table apprise, l ecriture reste celle du reglage decoche. Cle neuve write.patternTable, ignoree par une version precedente
    patternTable       = @{ Sec = 'write';   Key = 'patternTable';       Type = 'bool';   Def = $true }
    jitterOk           = @{ Sec = 'quality'; Key = 'jitterOk';           Type = 'int';    Def = $script:JitterStdOk;    Min = 30; Max = 300; Var = 'JitterOk' }
    jitterWatch        = @{ Sec = 'quality'; Key = 'jitterWatch';        Type = 'int';    Def = $script:JitterStdWatch; Min = 40; Max = 600; Var = 'JitterWatch' }
    cleanPasses        = @{ Sec = 'tools';   Key = 'passes';             Type = 'int';    Def = 3;        Min = 1; Max = 20 }
    cleanLinger        = @{ Sec = 'tools';   Key = 'linger';             Type = 'int';    Def = 500;      Min = 0; Max = 5000 }
    # 12.8 (lot 2, D13) : format de la restauration, dans l ordre de la liste cmbRsFmt : detection automatique, copie
    # exacte du flux, puis les formats. Cle neuve : restore.format (12.7) n est pas relu, son defaut amiga.amigados n etant
    # pas un choix de l utilisateur
    restoreFormat      = @{ Sec = 'restore'; Key = 'formatChoice';       Type = 'enum';   Def = 'auto'
                            Codes = @('auto', 'flux', 'amiga.amigados', 'amiga.amigados_hd', 'atarist.720', 'atarist.800', 'atarist.880', 'ibm.360', 'ibm.720', 'ibm.1440') }
}
$script:Settings    = @{}                                                   # cle -> valeur (reglages sans variable propre)
$script:SettingCtl  = @{}                                                   # cle -> controles d onglet lies (Register-SettingCtl)
$script:SettingOf   = New-Object 'System.Collections.Generic.Dictionary[object,string]'   # controle lie -> cle
$script:SettingSync = $false                                                # garde de reentrance des liaisons
$script:OpOverride  = $null                                                 # 12.8 (D4) : surcharge d une operation (Enter-OpOverride)
$script:ContentKMid = [double]$script:SettingDefs['contentKMid'].Def        # 12.8.1 : niveaux de la mesure sur l image (Get-Setting)
$script:ContentKLow = [double]$script:SettingDefs['contentKLow'].Def
$script:ContentKeepMeasures = [int]$script:SettingDefs['contentKeepMeasures'].Def   # 12.9 (D6) : relectures gardees
# 12.8.1 : plafond unique du facteur de precompensation d une ecriture, defini ici, avant l interface (520) : ContentFMax,
# facteur ecrit k ramene a 0..ContentFMax (Limit-WriteFactor : 274 ; Get-WriteFactorPlan : 140 ; 276). La courbe ecrite
# reste bornee a 0..CalHardNs (ConvertTo-ScaledSpec, 274). Porte le 26/10/2026 de 1,5 a 4,0 (mesures reelles du couple
# Sony -> TEAC, facteur total d environ 2,6 ; marge au-dessus). 12.10 : la correction « lecteur cible » Dk de la 12.8.1
# (champs par tete et sa borne) est retiree, remplacee par la liste « Lecteur cible » et les courbes croisees (140, 220)
$script:ContentFMax = 4.0
# 12.11 (rc2) : ecriture pour un lecteur cible (Get-TargetTransferSpec, 140) : besoin propre du lecteur qui ecrit (Sp) a
# partir duquel le facteur par cylindre de la calibration croisee (X/Sp) s applique a la courbe de cette disquette ; en
# dessous, l ecart de la disquette (D - Sp) est reporte en ns (un rapport y multiplierait le bruit de mesure)
$script:XferMinNs = 10
# 12.13 rc4 : hausse au-dessus de X reportee en partie a sa mediane (Get-TargetTransferSpec, 140) : mediane prise sur
# les cylindres 0 a XferHalfCyls - 1 (ceux d une disquette DD, comme Get-TargetRuleShift, 172) ; ajout de ce report au
# plus XferHalfXShare x X (sur les courbes reelles de cette disquette : 0,37 x X au plus avec la moitie, 0,49 avec un
# tiers ; s il tient, la courbe y reste entre celle de la rc4 et celle de la rc5)
$script:XferHalfCyls = 80
$script:XferHalfXShare = 0.5
# 12.13 rc5 : part de la hausse qui suit le cylindre (le reste a sa mediane). rc4 : la moitie. Essai de la rc4 (06/12/2026,
# hors depot : deux ecritures pour le lecteur cible de la meme image sur la meme disquette, relues par lui, comparees a
# l ecriture de la rc3 et a celle du lecteur cible lui-meme) : gain croise mesure 2,25 (tete 0) et 1,69 (tete 1) ;
# meilleure part 0,54 pour la tete 0, 0 a 0,2 pour la tete 1 ; pour les deux, le meilleur compromis est vers un tiers
$script:XferShapeShare = 1.0 / 3
# 12.11 rc6 (R15) : facteur de la disquette par l asymetrie relue (Get-ContentAsymFit, 274) : moindres carres sans
# constante A = s.w + g.V(c), k = -g/s, sur les relectures de la mesure sur l image. « Determine » si : au moins
# ContentAsymMinCyl cylindres a 2 niveaux lisibles ; s > 0 et s x cellule / 2 dans [ContentAsymSRelMin ; ContentAsymSRelMax]
# (pente relue rapportee aux 2 / cellule de l asymetrie attendue ; observe 0,65 a 0,95) ; t de s >= ContentAsymMinT ;
# erreur-type de k <= ContentAsymSeKMax ou ecart-type du jackknife par zone de 5 cylindres <= ContentAsymJackMax ; k dans
# [ContentAsymKMin ; ContentFMax] et au plus ContentAsymExtrap x le plus haut niveau ecrit. Seuils estimes sur 5 mesures
# reelles (une paire de lecteurs, famille standard), a revoir avec d autres essais. ContentAsymMargeGap : ecart avec le
# facteur par la marge au-dela duquel le journal le signale (l asymetrie reste retenue)
$script:ContentAsymMinCyl = 24
$script:ContentAsymSRelMin = 0.4
$script:ContentAsymSRelMax = 1.5
# 12.13 : disquette a faible reponse (pente relue sous ContentAsymSRelMin : 0,23 a 0,30 observes sur deux disquettes) : la
# pente ne determine pas le facteur, mais elle reste la reponse de CETTE disquette a la precompensation. A partir de
# ContentAsymGainSRelMin, elle sert au gain de l asymetrie attendue du controle de l ecriture qui suit
# (Test-ContentAsymGainSlope, 274 ; Get-WriteFactorPlan, 140) a la place de la pente d une autre disquette de la marque
# ou du gain de repli. Une valeur, a revoir avec d autres essais
$script:ContentAsymGainSRelMin = 0.15
$script:ContentAsymMinT = 10.0
$script:ContentAsymSeKMax = 0.10
$script:ContentAsymJackMax = 0.15
$script:ContentAsymKMin = 0.1
$script:ContentAsymExtrap = 1.5
$script:ContentAsymMargeGap = 0.3
# 12.13 : tete dont la mesure sur l image ne determine pas le facteur alors que l autre tete de la meme disquette est
# mesuree : facteur repris de l autre tete x rapport habituel entre les tetes de ce lecteur (Get-DriveHeadRatio,
# Get-ContentOtherHead, 274), a la place de la mediane de la marque. Rapport : mediane des ContentHeadRatioN dernieres
# mesures a deux tetes mesurees de ce lecteur et de cette famille, toutes marques confondues ; moins de
# ContentHeadRatioMin mesures : rapport 1 ; rapport borne a [1 / ContentHeadRatioMax ; ContentHeadRatioMax]
$script:ContentHeadRatioN = 5
$script:ContentHeadRatioMin = 3
$script:ContentHeadRatioMax = 1.5
# 12.13 : « Optimums par zone » du journal d une mesure sur l image (Get-ContentZoneText, 276) : zone dite « non
# determinee » quand l incertitude de son facteur (ecart-type de l optimum / precompensation attendue de la zone)
# atteint ce seuil : a deux ecarts-types, l intervalle couvre alors toute la plage admise du facteur (0 a 2). Affichage
# seulement : le calcul du facteur pese deja chaque zone par sa variance
$script:ContentZoneSeMax = 0.5
# 12.11 (version finale, R12) : facteur de la marque disperse. Une ecriture sans mesure sur l image applique la mediane
# des 3 dernieres mesures de la marque pour ce lecteur, cette famille et cette tete (Get-DriveK, 274). Des disquettes d une
# meme marque, ecrites avec la meme image par le meme lecteur, peuvent demander des facteurs nettement differents : la
# mediane est alors loin du facteur d une disquette donnee. Etendue (max - min) des mesures qui donnent le facteur,
# arrondies a 0,01 comme au journal, strictement au-dessus de WriteFactorSpreadMax : la ligne « Ce qui va se passer »,
# l infobulle de la case de la mesure et le journal de l ecriture conseillent de mesurer la disquette sur l image au lieu
# d appliquer la mediane (Get-WriteFactorHint, 140). Texte seulement : le facteur applique ne change pas. Avant cette
# version : 0,2 ou plus, journal seulement
$script:WriteFactorSpreadMax = 0.15
$script:WFactorNote = $null                                                 # 12.8.1 : complement « facteur » du libelle du profil (Update-WriteFactorNote)
$script:WTargetHead = ''                                                    # 12.10 (relecture de la RC) : refus du lecteur cible en tete du libelle du profil (Sync-WTargetHead)
$script:WProfilePath = ''                                                   # 12.10 (relecture de la RC) : image du libelle du profil (Update-PrecompForImage, Sync-WTargetHead)
$script:WProfileLabel = $null                                               # 12.10 (relecture de la RC) : dernier libelle du profil pose par Sync-WTargetHead
$script:WProfileBuilding = $false                                           # 12.10 (relecture de la RC) : Update-PrecompForImage en cours (gestionnaire de $chkWPrecomp, 520)
# 12.11 : lecteurs enregistres (112-fn-lecteurs). Un lecteur de disquette peut recevoir un nom : le nom devient son identite
# (texte de la liste du bandeau, cle de rangement de ses courbes), la connexion (A, B, 0 a 3) un attribut de sa fiche, lu
# par la seule fonction Get-DriveConn. Registre vide (personne n a enregistre de lecteur) : cles, blocs de la configuration
# et arguments de gw sont ceux de la 12.10. DriveReg et DriveLast ne sont ecrits que par les fonctions du module 112.
#   DriveReg         registre, dans l ordre d enregistrement : nom -> fiche @{ Name ; Conn ; Id ; Created ; From ; At }
#                    (Id : identifiant date, jamais deduit d un compteur ; From, At : connexion dont le lecteur non
#                    enregistre a recu ce nom, et date de cette attribution) ; table insensible a la casse, lue par
#                    enumeration (Get-DriveRecord)
#   DriveLast        connexion -> dernier lecteur enregistre choisi sur elle ; absent : le lecteur non enregistre
#                    (12.11 rc2.2 : au chargement, sans dernier lecteur, le premier lecteur enregistre sur elle,
#                    Import-DriveRegistry)
#   DriveHandled     lecteur du bandeau pour lequel le gestionnaire du changement de lecteur (520) s est execute en dernier
#                    (12.11 rc2.2 : choix fait dans la liste deroulee, qui ne leve pas TextChanged)
#   DriveChecked     lecteur choisi a la main ou confirme depuis le dernier changement (jamais enregistre) ; DriveCur :
#                    lecteur du bandeau avant le changement en cours (lot LN-b)
#   DriveRescued     registre relu dans la copie de secours (<configuration>.lecteurs) pendant cette session
#   DriveRescueText  contenu utile de la copie de secours, lu au chargement ou ecrit en dernier ; $null tant qu elle n a
#                    ete ni lue ni ecrite dans la session
#   DriveRescuePairs couples « source, cible » lus dans la copie de secours, en attente de retablissement apres la
#                    lecture des lecteurs cibles (Restore-DriveRescueTargets) ; $null hors de ce cas
#   DriveBlockKeep   bloc drives ecrit meme avec une liste vide, le temps de l enregistrement de Protect-DriveData
#   DriveNameMax     longueur d un nom, en caracteres ; DriveListWidth : largeur en pixels de la liste du bandeau elargie
#                    et de la liste « Lecteur cible » (un nom doit s y afficher en entier) ; DriveBackupKeep : copies
#                    <configuration>.lecteurs-*.bak gardees
#   DriveReserved    mots refuses comme noms (Test-DriveName) : proprietes d une table, qu une cle de ce nom masquerait
#                    (une fiche « Count » mettrait en defaut la garde « registre non vide », $script:DriveReg.Count -gt 0)
$script:DriveReg = [ordered]@{}
$script:DriveLast = @{}
$script:DriveChecked = ''
$script:DriveCur = ''
$script:DriveRescued = $false
$script:DriveRescueText = $null
$script:DriveRescueFail = $false    # etape 12r : derniere copie de secours des lecteurs ratee (Save-DriveRescue, 112)
$script:DriveRescuePairs = $null
$script:DriveHandled = ''
$script:DriveBlockKeep = $false
$script:DriveNameMax = 24
$script:DriveListWidth = 150
$script:DriveBackupKeep = 5
$script:DriveReserved = @('Count', 'Keys', 'Values', 'Item', 'IsFixedSize', 'IsReadOnly', 'IsSynchronized', 'SyncRoot', 'PSObject', 'PSBase', 'PSAdapted', 'PSExtended', 'PSTypeNames')

$Formats = @('(auto)','amiga.amigados','amiga.amigados_hd','atarist.720','atarist.800','atarist.880',
             'ibm.360','ibm.720','ibm.1440','ibm.scan','commodore.1541','mac.800','raw.250','raw.500')

# Formats de gw 1.23 (src\greaseweazle\data\diskdefs*.cfg du tag v1.23, 141 definitions) pour la carte « Calibrer le
# lecteur » de l Accueil et les regles d ecriture (Get-FormatCalibInfo) : nom, cylindres, faces, codage, debit en kbit/s
# (0 : debit par defaut de gw, 250 kbit/s pour ces geometries ; raw.* : 500 / cellule en us), tr/min (300 si absent).
# Codages : mfm ; fm ; fm0 (piste 0 en FM, les autres en MFM) ; amiga ; c64, a2, mac (GCR) ; m2fm (dec.rx02, hp.mmfm) ;
# dg (datageneral) ; hard (secteurs durs : micropolis, northstar) ; scan (ibm.scan) ; bit (raw.*).
$script:GwFormatTable = @'
acorn.adfs.160 40 1 mfm 250 300; acorn.adfs.320 80 1 mfm 250 300; acorn.adfs.640 80 2 mfm 250 300; acorn.adfs.800 80 2 mfm 250 300; acorn.adfs.1600 80 2 mfm 500 300; acorn.dfs.ss 40 1 fm 125 300; acorn.dfs.ss80 80 1 fm 125 300; acorn.dfs.ds 40 2 fm 125 300; acorn.dfs.ds80 80 2 fm 125 300
akai.800 80 2 mfm 250 300; akai.1600 80 2 mfm 500 300
amiga.amigados 80 2 amiga 0 300; amiga.amigados_hd 80 2 amiga 0 300
apple2.nofs.140 35 1 a2 0 300; apple2.appledos.140 35 1 a2 0 300; apple2.prodos.140 35 1 a2 0 300
atari.90 40 1 fm 130 300; atari.130 40 1 mfm 260 300
atarist.360 80 1 mfm 250 300; atarist.400 80 1 mfm 250 300; atarist.440 80 1 mfm 261 300; atarist.720 80 2 mfm 250 300; atarist.800 80 2 mfm 250 300; atarist.880 80 2 mfm 261 300
coco.decb 35 1 mfm 250 300; coco.decb.40t 40 1 mfm 250 300; coco.os9.40ss 40 1 mfm 250 300; coco.os9.40ds 40 2 mfm 250 300; coco.os9.80ss 80 1 mfm 250 300; coco.os9.80ds 80 2 mfm 250 300
commodore.1541 40 1 c64 0 300; commodore.1571 35 2 c64 0 300; commodore.1581 80 2 mfm 250 300; commodore.cmd.fd2000.dd 81 2 mfm 250 300; commodore.cmd.fd2000.hd 81 2 mfm 500 300; commodore.cmd.fd4000.ed 81 2 mfm 1000 300
datageneral.2f 77 1 dg 0 300
dec.rx01 77 1 fm 250 360; dec.rx02 77 1 m2fm 250 360
dragon.40ss 40 1 mfm 0 300; dragon.40ds 40 2 mfm 0 300; dragon.80ss 80 1 mfm 0 300; dragon.80ds 80 2 mfm 0 300
eagle.ssqd.400 80 1 mfm 250 300; eagle.dsqd.800 80 2 mfm 250 300
ensoniq.800 80 2 mfm 250 300; ensoniq.1600 80 2 mfm 500 300; ensoniq.mirage 80 1 mfm 250 300
epson.qx10.logo 40 2 mfm 250 300; epson.qx10.booter 15 1 mfm 250 300; epson.qx10.400 40 2 mfm 250 300; epson.qx10.399 40 2 mfm 250 300; epson.qx10.396 40 2 mfm 250 300; epson.qx10.320 40 2 mfm 250 300
gem.1600 80 2 mfm 500 300
hp.mmfm.9885 67 1 m2fm 0 300; hp.mmfm.9895 77 2 m2fm 0 300
ibm.160 40 1 mfm 250 300; ibm.180 40 1 mfm 250 300; ibm.320 40 2 mfm 250 300; ibm.360 40 2 mfm 250 300; ibm.720 80 2 mfm 250 300; ibm.800 80 2 mfm 250 300; ibm.1200 80 2 mfm 500 360; ibm.1440 80 2 mfm 500 300; ibm.1680 80 2 mfm 500 300; ibm.dmf 80 2 mfm 500 300; ibm.2880 80 2 mfm 1000 300; ibm.scan 80 2 scan 0 300
kaypro.ssdd.40 40 1 mfm 250 300; kaypro.dsdd.40 40 2 mfm 250 300; kaypro.dsdd.80 80 2 mfm 250 300
luxor.80 40 1 fm 250 300; luxor.160 40 1 mfm 250 300; luxor.320 40 2 mfm 250 300; luxor.640 80 2 mfm 250 300; luxor.1000.data 77 2 mfm 500 360; luxor.1000.program 77 2 fm0 500 360; luxor.1000.abcnet 77 1 fm0 500 360
mac.400 80 1 mac 0 300; mac.800 80 2 mac 0 300
micropolis.48tpi.ss 35 1 hard 0 300; micropolis.48tpi.ds 35 2 hard 0 300; micropolis.48tpi.ss.275 35 1 hard 0 300; micropolis.48tpi.ds.275 35 2 hard 0 300; micropolis.100tpi.ss 77 1 hard 0 300; micropolis.100tpi.ds 77 2 hard 0 300; micropolis.100tpi.ss.275 77 1 hard 0 300; micropolis.100tpi.ds.275 77 2 hard 0 300
mm1.os9.80dshd_32 80 2 mfm 500 300; mm1.os9.80dshd_33 80 2 mfm 500 300; mm1.os9.80dshd_36 80 2 mfm 500 300; mm1.os9.80dshd_37 80 2 mfm 500 300
msx.1d 40 1 mfm 250 300; msx.1dd 80 1 mfm 250 300; msx.2d 40 2 mfm 250 300; msx.2dd 80 2 mfm 250 300
northstar.fm.ss 35 1 hard 0 300; northstar.fm.ds 35 2 hard 0 300; northstar.mfm.ss 35 1 hard 0 300; northstar.mfm.ds 35 2 hard 0 300
occ1.sd 40 1 fm 125 300; occ1.dd 40 1 mfm 250 300
olivetti.m20 35 2 fm0 250 300
pc98.2d 40 2 mfm 250 300; pc98.2dd 77 2 mfm 250 360; pc98.2hd 77 2 mfm 500 360; pc98.n88basic.hd 77 2 fm0 500 360; pc98.2hs 81 2 mfm 500 300
raw.125 81 2 bit 125 300; raw.250 81 2 bit 250 300; raw.500 81 2 bit 500 300
sci.prophet 80 2 mfm 250 300
sega.sf7000 40 1 mfm 250 300
thomson.1s80 40 1 fm 250 300; thomson.1s160 40 1 fm 250 300; thomson.2s160 40 2 fm 250 300; thomson.1s320 80 1 mfm 250 300; thomson.2s320 80 2 mfm 250 300
tsc.flex.dsdd 80 2 fm0 0 300; tsc.flex.ssdd 80 1 fm0 0 300
xerox.860.ss 77 1 fm 250 360; xerox.860.dssd 77 2 fm 250 360
zx.trdos.ds80 80 2 mfm 0 300; zx.quorum.ds80 80 2 mfm 0 300; zx.d80.ds80 80 2 mfm 0 300; zx.fdd3000.ss40 40 1 mfm 250 300; zx.fdd3000.ds80 80 2 mfm 250 300; zx.kempston.ss40 40 1 mfm 250 300; zx.kempston.ds80 80 2 mfm 250 300; zx.plusd.ds80 80 2 mfm 0 300; zx.opus.ss40 40 1 mfm 250 300; zx.opus.ds80 80 2 mfm 250 300; zx.3dos.ss40 40 1 mfm 250 300; zx.3dos.ds80 80 2 mfm 250 300; zx.rocky.ss40 40 1 mfm 250 300; zx.rocky.ds80 80 2 mfm 250 300; zx.turbodrive.ds40 40 2 mfm 250 300; zx.turbodrive.ds80 80 2 mfm 250 300; zx.watford.ss40 40 1 mfm 250 300; zx.watford.ds80 80 2 mfm 250 300
'@
$script:GwFormats = [ordered]@{}
foreach ($fe in ($script:GwFormatTable -split '[;\r\n]+')) {
    $fp = @($fe.Trim() -split '\s+')
    if ($fp.Count -eq 6) { $script:GwFormats[$fp[0]] = @{ Cyls = [int]$fp[1]; Heads = [int]$fp[2]; Enc = $fp[3]; Rate = [int]$fp[4]; Rpm = [int]$fp[5] } }
}
# 12.10 (lot 1, B1) : format implicite de gw pour l extension d une image ecrite sans format explicite (default_format des
# classes de src\greaseweazle\image\ au tag v1.23 : hdm, xdf, fdi, d81, d64, apple2, acorn, fd, sf7, mgt ; .dim et .dcp :
# pc98.2hd, comme en 12.7). Table unique de Get-HighDensityReason, Get-HdCalibFamily et Get-ImageEncoding. Ni .adf
# (haute densite lue par la taille, Test-AdfHd), ni .d81 (commodore.1581, hors de la table d avant la 12.9).
$script:ExtDefaultFmt = @{ '.hdm' = 'pc98.2hd'; '.xdf' = 'pc98.2hd'; '.fdi' = 'pc98.2hd'; '.dim' = 'pc98.2hd'; '.dcp' = 'pc98.2hd'
    '.d2m' = 'commodore.cmd.fd2000.hd'; '.d4m' = 'commodore.cmd.fd4000.ed'
    '.d64' = 'commodore.1541'; '.d71' = 'commodore.1571'; '.do' = 'apple2.appledos.140'; '.po' = 'apple2.prodos.140'
    '.ssd' = 'acorn.dfs.ss'; '.dsd' = 'acorn.dfs.ds'; '.ads' = 'acorn.adfs.160'; '.adm' = 'acorn.adfs.320'; '.adl' = 'acorn.adfs.640'
    '.fd' = 'thomson.1s320'; '.sf7' = 'sega.sf7000'; '.mgt' = 'ibm.800' }
# 12.8 (lot 2, D13) : format de la comparaison, liste cmbCmpFmt : detection automatique, puis les formats de la liste
# ($Formats), dans son ordre ; codes suivants : les autres formats de gw, saisis dans la liste modifiable (Update-CmpFmtFound
# les affiche). Cle neuve : compare.format (12.7) n est pas relu, son defaut amiga.amigados n etant pas un choix
$script:SettingDefs['compareFormat'] = @{ Sec = 'compare'; Key = 'formatChoice'; Type = 'enum'; Def = 'auto'
    Codes = @(@('auto') + @($Formats | Where-Object { $_ -ne '(auto)' }) + @($script:GwFormats.Keys | Where-Object { $Formats -notcontains $_ })) }
# 12.8 (lot 4b, D19) : liste de reference (DAT) de la Bibliotheque, fichier choisi par l utilisateur ; vide : aucune
$script:SettingDefs['libDat'] = @{ Sec = 'library'; Key = 'dat'; Type = 'string'; Def = '' }
$script:FmtDetect     = $null    # 12.8 (lot 2) : detection du format en cours (Invoke-DiskFormatDetect) : proprietaire, flux, lignes de gw
$script:FmtDetectArgs = @()      # arguments de la commande gw de l etape de detection en cours
$script:CmpAuto       = $null    # 12.8 (lot 2) : comparaison en detection automatique : reference, candidats, sonde de la disquette
$script:CmpRefCyls    = 0        # cylindres de la reference au-dela du format (ADF de 81 a 83 cylindres), non compares (FIX2), 0 sinon
$script:HomeCalApp  = @('app.long', 'app.flux', 'app.free')   # types d image de la carte sans format gw (Get-HomeCalibInfo)
$script:HomeCalFmt  = 'amiga.amigados'   # dernier type choisi dans la carte (configuration ui.homeCalFormat)
$script:HomeCalBusy = $false             # calibration lancee depuis l Accueil : progression affichee sur la carte
$script:HomeCalDesc = ''                 # texte d origine de la carte
$script:HcDlg       = $null              # etat de la fenetre de la carte (gestionnaires d evenements)
# 12.7 : zone de progression de l Accueil (Update-HomeProgress). HomeProgDone : bilan d une calibration lancee depuis
# l Accueil (Set-HomeProgDone) ; HomeProgHold : fenetre de decision ouverte (derniere progression gardee) ; HomeProgUi :
# etat affiche, compare avant toute modification d un controle
$script:HomeProgDone = $null
$script:HomeProgHold = $false
$script:HomeProgUi   = @{ Mode = 'none'; Shown = $false; Links = ''; RawTitle = $null; Src = $null; Bar = $null; TitleW = 756 }

