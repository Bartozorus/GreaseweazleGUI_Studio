param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci, [string]$Before = '')
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.11 (lot L3) : asymetrie signee et expliquee de l onglet « Qualite & alignement » et du controle apres ecriture ;
# correction par la reference du motif retiree (190, 170, 195, 040, 560, 018, 019).
#  S1 a S5  signe d une piste (Get-AsymSign) et texte de la case « Asym. » (Format-AsymCell) ;
#  R1 a R8  resume d un resultat (Get-AsymSummary) et sa phrase (Get-AsymSummaryText) : seuil de 80 %, mediane en classe
#           verte, pistes illisibles, liste vide, phrase anglaise ;
#  N1       score d une piste (Get-TrackScore) et constantes de 040 ; N2 plus aucune trace de la correction ;
#  N3       scores, etats et asymetries de 32 pistes factices : valeurs rendues par la source de la 12.10 ;
#  N4 a N6  le signe ne change ni l etat d une piste ni les reecritures, sans -Before aussi : etat de chaque ligne du
#           tableau de la mesure (N4), pistes faibles et commandes de reecriture du controle, passe interrompue comprise
#           (N5) : valeurs rendues par la source de la 12.10 ; les fonctions de decision ne lisent ni l asymetrie ni son
#           signe (N6) ;
#  E1, E2   export : ligne « Asymetrie » de l en-tete, colonne « Asym. » sans signe, ecarts signes, piste illisible ;
#  C1       la case signee tient dans la colonne « Asym. » (largeur lue dans 530, police lue dans 500, format de 195) ;
#  J1 a J7  journal et resultat : mesure (Invoke-AlignAnalysis reelle), mesure continue, controle (Show-WriteCheckTable
#           reelle) ; couleur des lignes au journal (Get-LogColor reelle) ; J7 (12.12 finale) bilan sain du controle
#           suivi d un conseil et ligne « aucune erreur comptee » du critere renforce ;
#  T1, T2   infobulle du tableau (Update-QualityTip reelle, vrai ToolTip jamais affiche) ; infobulle de la carte
#           (Get-QualityCardModel reelle, theme reel de 500) ;
#  I1       table I18n : textes de la specification dans 019, memes jalons {n}, cles de la correction absentes ;
#  X1 a X9  12.11 rc4 (R10) : asymetrie attendue d une ecriture pour un lecteur cible, relue par le lecteur qui a ecrit.
#           X1 Get-AsymExpected et constantes de 040 ; X2 Set-TrackAsymExpected (attendue, ecart, part comptee au score,
#           valeurs mesurees et etat gardes, attendue nulle ou negative, ecarts de sens opposes, piste illisible) ; X3
#           jugement du resume de part et d autre de chaque seuil (conforme, proche, eloignee ; part des pistes dans la
#           classe verte) ; X4 phrases en francais et en anglais, sans lecteur cible : phrases de toujours ; X5 controle
#           (Show-WriteCheckTable reelle) avec l exces memorise a l ecriture : score, couleur de la case, derniere
#           mesure, resultat, journal, et le meme controle sans cette memoire, inchange ; X6 export : deux colonnes en
#           fin de ligne, en-tete, anglais, douze colonnes sans asymetrie attendue ; X7 la mesure simple de l onglet
#           reste inchangee sur les memes pistes, et seul l affichage du controle pose l asymetrie attendue (arbre
#           syntaxique de tous les modules) ; X8 infobulle de la carte et couleur des lignes au journal ; X9 table I18n ;
#  Y1 a Y8  12.11 rc6 (R14) : asymetrie attendue visible dans l onglet. Y1 ecart median en ns (constante du modele) ; Y2
#           ligne de la carte (Show-WriteCheckTable reelle, Get-AsymExpLine) : jugement, medianes, sous- ou
#           sur-compensee d environ N ns, forme courte, anglais, rien sans asymetrie attendue ; Y3 colonnes « Attendue » et
#           « Ecart » du tableau, retirees sans exces memorise, par une mesure et a la reinitialisation ; Y4 carte
#           (Get-QualityCardModel reelle) : ligne, encre du jugement, grisee, mesure sans ligne ; Y5 place de la ligne
#           (Set-QualityCardRoom reelle, positions lues dans 530, vrais controles jamais affiches) ; Y6 textes entiers a la
#           taille par defaut (ligne de la carte, en-tetes et cases des colonnes, polices lues dans 195 et 500) ; Y7 I18n ;
#           Y8 (12.11 finale, affichage) ordre d affichage des colonnes (« Asym. », « Attendue », « Ecart » apres « Etat »),
#           rangee du guide et ligne du guide ou des zones instables reservees seulement quand elles servent
#           (Set-QualityRowsRoom reelle composee avec Set-QualityCardRoom, positions lues dans 530) ; relecture : tableau
#           dans un onglet fictif, marge du bas retrouvee apres une hauteur ramenee a 0 (Set-QualityTableHeight) ;
#           Y9 (relecture) colonnes des nombres a leur plus longue case (Set-AlNumColumnWidths) ; Y10 (12.14, version
#           finale) rangee du guide et ligne de la reference : texte de la position entier, champ de la pause et son
#           libelle hors de la rangee du guide, places de la vraie Set-AlTargetLayout, sans le guide case du lecteur
#           cible entiere en francais et en anglais a 964 et 1000 px ; Y11 case du lecteur cible masquee avec le guide,
#           etat coche garde (vraie Update-AlTargetUi) ; Y12 case du guide qui montre le champ de la pause et son
#           libelle, controles ajoutes a la page (lecture de 530) ;
#  Z1 a Z8  12.11 rc7 (R16) : correction par zones, jeu fictif de 160 pistes passe par la vraie Invoke-WriteCheckAnalysis.
#           Z1 piste isolee, deux voisines, 9 cylindres : aucune zone ; 10 cylindres : une zone ; trou de pistes faibles
#           (plus de 2 cylindres : suite coupee) ; Z2 zones, plafond, commandes de la passe 1 ; Z3 acceptation, repli,
#           passe 2, une seule tentative ; Z4 seuils d acceptation, 8 pistes saines relues au moins ; Z5 commandes de la
#           rc6 sans correction, ecriture rapide ; Z6 profil decale, borne de la courbe ecrite (Rep.ZoneHard) ; Z7 verdict,
#           carte (forme sans les zones quand rien d autre ne tient), libelles, passe interrompue par gw ou par
#           « Arreter » (pistes effacees non reecrites dites vierges) ; Z8 I18n ;
#  Z9, Z10  12.11 (version finale) : conseil d une correction par zones qui couvre presque toute une tete
#           (Get-WriteZoneHeadAdvice) : Z9 79 et 80 % (seuil WriteZoneHeadPct), zone en deux morceaux de meme sens (couverture
#           totale de la tete) ou de sens contraires (non additionnes), une tete seule, consigne selon la mesure faite avant
#           l ecriture (How : mesure, facteur de la marque et geste de mesure, aucune consigne ; KSrc, precaution, ne change
#           pas le texte), perimetre de chaque tete et pourcentage tronque (relecture), anglais ; Z10 vraie Invoke-WriteCheckAnalysis :
#           ligne juste apres celle des zones, zones et commandes de la passe 1 inchangees ;
#  Z11      12.11 (version finale, relecture du banc) : zone jugee sur les pistes saines aux deux relectures, medianes d avant
#           et d apres sur ces memes pistes (vraies Invoke-WriteCheckAnalysis et Complete-WriteZonePass) : ecart par paliers,
#           piste faible a la detection guerie, relecture identique : reprise, « 0 sur 1 » (scenario du banc) ; correction
#           efficace : gardee ; pistes devenues faibles hors des deux medianes (reprise ou gardee, nombre de pistes au
#           journal) ; 7 pistes appariees sur 15 saines : reprise, 8 : gardee ; bords exacts (Get-WriteZoneGap remplacee) :
#           0,5 x |Dz|, 8 ns de l autre cote, deux sens ; textes ;
#  M1 a M4  12.12 rc12 (demande de l utilisateur du 30/11/2026) : mesure de l onglet jugee pour le lecteur cible du
#           lecteur qui mesure. M1 Set-TargetMeasureExpected (attendue par tete et par cylindre, tete posee, piste
#           illisible, plan inactif) ; M2 Get-TargetMeasureWarn (asymetrie eloignee, pistes saines en erreur, ni piste
#           a surveiller ni zone instable, plan inactif, anglais) ; M3 vraie Invoke-AlignAnalysis, plan fourni par un
#           bouchon de Get-TargetMeasurePlan : attendue, colonnes, phrase, ligne de la carte, avis a la suite de l etat du
#           support, journal ; case decochee, mode reglage du lecteur, plan impossible ou sans lecteur cible : mesure de
#           toujours ; M4 carte (vraie Get-QualityCardModel) et titre d etat d un controle a verifier ou a refaire sans
#           piste faible (« Aucune piste analysable » seulement sans piste lisible) ;
#  TG1 a TG7  12.13 rc2 : gain de l asymetrie attendue propre a chaque piste. TG1 gain structurel de la piste (moyenne des
#           tours qui le portent) et Get-TrackAsymGain (part de 0,2 a 1 du gain de la tete ; sans gain mesure : gain de la
#           tete) ; TG2 asymetrie attendue et ecart en ns d une piste presque vide (Set-TrackAsymExpected,
#           Get-WriteZoneGap), lecture d avant sans gain structurel ; TG3 correction d une tete entiere sur une image
#           presque vide (vraie Invoke-WriteCheckAnalysis) : gardee des la premiere etape, la ou la lecture d avant
#           depassait l attendu sur les pistes de donnees ; TG4 jugement par tete (Get-AsymSummary) et tendance du score
#           (Set-AsymHeadTrend) ramenes a une piste de donnees ; TG5 zones jugees sur des pistes au contenu suffisant
#           (Get-WriteZoneScan, WriteZoneGainRelMin) ; TG6 tendance du score par famille de pistes : le plancher ou le
#           decalage propre des pistes presque vides ne se reporte pas sur les pistes de donnees ; TG7 decalage propre des
#           pistes presque vides et correction d une tete entiere (aucune sous 25 ns ; au-dela, celle de la majorite) ;
#  TE12 a TE16  12.13 rc6 : correction d une tete entiere quand le facteur de la disquette de cette tete n a ete mesure
#           que par la marge (Rep.HeadSrc 'mesure', Rep.HeadBy 'marge'), vraie Invoke-WriteCheckAnalysis. TE12 detection
#           a -19,5 ns (sous 25 ns), correction par cylindre, commandes, ligne de journal, reponse 1 gardee ; TE13 facteur
#           mesure par l asymetrie : zones locales et conseil comme avant ; TE14 couverture des zones de meme sens (50 % a
#           -18 et a -33 ns, 80 %, 78 %, zones de sens contraires qui ne s ajoutent pas) ; TE15 ecart de 7 et 9 ns, ecart
#           median de 1 ns sous des zones de 80 % (seuil WriteZoneMinNs), ecart positif, origine 'lecteur', methode absente
#           ou inconnue, reglage inactif, case des zones decochee ; TE16
#           Get-WriteZoneHeadCover et zones fournies a Get-WriteHeadZones ;
#  TE17     12.13 rc7 : piste protegee d un IPF (Rep.IpfProt, aussi dans Rep.Ignore : Set-WriteIpfIgnore), vraies
#           Invoke-WriteCheckAnalysis, Complete-WriteCheck et Show-WriteCheckTable : piste a erreurs ni faible ni
#           reecrite, ligne propre, jamais comptee saine (meme sans erreur), verdict, bandeau d une zone instable, marque
#           du tableau, hors de la pire piste et des pistes jugees de l ecran de fin (LastCheck), hors du critere renforce
#           (temoin a 1 hors classe par tour retenu), seule l autre piste faible reecrite ; sans Rep.IpfProt, piste a
#           erreurs faible (temoin) ; Rep.Ignore seul (image flux) : lignes et verdict d avant ; version finale : ligne
#           « NON JUGÉE » du tableau (fond des pistes non jugees, icone « ? ») ;
#  TE18     12.13 (version finale) : vraie Invoke-AlignAnalysis, mesure par le lecteur cible d une ecriture IPF
#           protegee (memoire posee par le cas) : piste protegee hors de l etat du support et de la pire piste, ligne
#           « NON JUGÉE », journal, carte, colonne Etat ; temoins jugees comme avant (sans memoire, autre lecteur cible, sans
#           piste protegee, autre nombre de pistes, autre famille) ; mesure continue ; illisible ; toutes protegees ;
#  TE19     12.14 : case « Asym. » d une piste protegee lisible (New-AlignRow -Prot) : valeur gardee, fond et couleur de
#           texte par defaut de la liste, autres cases a leur niveau ; avec une asymetrie attendue ; piste jugee : couleur
#           de toujours ; piste protegee illisible : inchangee ; vraie Invoke-AlignAnalysis (scenario de TE18) ;
#  TE18c    etape 4 (reste 1 de l etape 2) : vraie Invoke-AlignAnalysis, memoire de TE18 avec une empreinte : SCP de la
#           mesure lu une seule fois pour toute l analyse, oublie a la fin, resultat egal a TE18 ;
#  TE18d-f  etape 5 (restes de l etape 4) : lectures directes du fichier comptees aussi (aucune : empreinte de la serie,
#           Get-AlignDiskId, prise sur les octets gardes) ; lecture gardee oubliee sur une erreur et sur un retour
#           anticipe (try/finally) ; memoire a zones reconnue (reconnaissance bouchonnee) : decalage compte comme le
#           recalage, phrase « Disquette reconnue » ; autre disquette : rien ;
#  TE20     12.14 : Get-TargetMeasureWarn : pistes protegees (Prot) et pistes a la precompensation adaptee a leur longueur
#           (Mix) de la derniere ecriture pour le lecteur qui mesure, hors des pistes saines en erreur ; temoins (sans
#           memoire, autre lecteur cible, autre nombre de pistes, autre famille) ; asymetrie eloignee inchangee ;
#  NA1 a NA8  12.14 rc2 : asymetrie non mesuree d une piste presque sans intervalle de 3 ou de 4 cellules (cle AsymNA de
#           Get-TrackMetrics : rapport moyen 3T/2T ou 4T/2T non fini, ou aucun tour au gain structurel fini parmi ceux
#           qui portent le champ Gs). NA1 regle sur des tours factices (rapport NaN ou infini, champ Gs, tours mixtes,
#           temoins mesures) ; NA2 score (jitter, erreurs et stabilite seuls, arrondi de .NET, valeur non finie comptee
#           pour 0) ; NA3 resume (pistes non mesurees hors de N, Pos, Neg et de la mediane, comptees dans NA, part du
#           score rapportee a toutes les pistes lisibles ; aucune piste mesuree ; asymetrie non finie de metriques
#           construites ailleurs) ; NA4 asymetrie attendue (rien de pose, resume d un controle pour un lecteur cible,
#           mesure jugee pour le lecteur cible) ; NA5 case « - » sans couleur de niveau, ligne du tableau, export ; NA6
#           vraie Invoke-AlignAnalysis (aucune exception, ligne du journal une fois, mesure continue, toutes les pistes
#           non mesurees, mesure jugee pour le lecteur cible) ; NA7 vraie Show-WriteCheckTable (ligne du journal,
#           controle d une ecriture pour un lecteur cible et son export, piste protegee, temoins sans ligne, avis de
#           Get-TargetAsymWarn sans piste mesuree) ; NA8 cles de la table I18n et couleur des deux lignes au journal ;
#  NA9, NA10  12.14 rc2 (relecture du lot) : NA9 une piste a asymetrie non mesuree n a pas d ecart a l attendu
#           (Get-WriteZoneGap, 170 : $null) et les zones d une ecriture pour un lecteur cible sont celles des memes
#           pistes sans elle (Get-WriteZoneScan) ; NA10 controle d une ecriture pour un lecteur cible sans aucune piste
#           a asymetrie mesuree, dans son enchainement reel (vraies Invoke-WriteCheckAnalysis, Complete-WriteCheck,
#           Show-WriteCheckTable, Get-TargetAsymWarn et Complete-TargetWriteMemory, memoire de l ecriture en attente) :
#           verdict, resultat, tableau, journal, memoire gardee au verdict vide ;
#  NA11     12.14 rc2 (restes du lot) : ligne « asymetrie non mesuree » de la mesure tronquee par Format-TrackList (26
#           pistes), piste protegee d un IPF a l asymetrie non mesuree citee, piste sans signal a l asymetrie non mesuree
#           non citee (elle a sa propre ligne) ;
#  NS5 a NS16  12.14 rc2 : piste « sans signal » (cle NoSignal de Get-TrackMetrics, seuils NoSignal* de 040 ; sur le vrai
#           ScpStats.Analyze : logic-contenu-asymetrie, NS1 a NS4). NS5 seuils sur des tours factices (au seuil, juste
#           dessous pour chaque critere, un seul tour dessous, sans analyse de stabilite, piste illisible, champs absents,
#           seuils absents ou nuls ; aucune autre cle changee) ; NS6 ligne « SANS SIGNAL » (New-AlignRow -NoSig) ; NS7
#           vraie Invoke-AlignAnalysis : etat du support, pistes jugees, score moyen et pire piste sans elle, resume de
#           l asymetrie sans elle, derniere mesure a 9999, « vs ref » et reference moyenne, ligne du journal a la
#           premiere passe, suffixe a chaque passe, carte ; NS8 avec une piste critique ; liste tronquee ; NS9 toutes sans
#           signal (« AUCUNE PISTE FORMATÉE RECONNUE », Health 1, titre et ligne de la carte) ; NS10 piste protegee d un
#           IPF sans signal : traitement d avant ; NS11 mesure jugee pour le lecteur cible (ni attendue ni effet sur la
#           tendance de sa tete) ; NS12 vraie Show-WriteCheckTable : la piste ecrite qui se relit sans signal reste
#           « CRITIQUE », comptee, sans mention ; NS13 cles de la table I18n et couleur des trois lignes au journal ;
#           NS14 piste protegee d un IPF sans signal, mesure jugee pour le lecteur cible : asymetrie attendue gardee ;
#           NS15 toutes sans signal sauf une piste protegee d un IPF : garde (« SUPPORT À SURVEILLER »), les deux
#           suffixes, pas « AUCUNE PISTE FORMATÉE » ; NS16 une piste illisible et les autres sans signal : « SUPPORT
#           CRITIQUE », le suffixe et la ligne « leur nombre » du journal ;
#  NS17 a NS24  12.14 rc2 : garde de l etat du support (pistes sans signal au-dela de NoSignalMaxTracks, 4, ou de la part
#           NoSignalMaxShare, 0,25, des pistes lues ; NS8 et NS9 adaptes). NS17 bornes du nombre (4 sur 16 : sain ; 5 sur
#           20 : garde) ; NS18 bornes de la part (1 sur 4 : sain ; 1 sur 3 : garde) ; NS19 une tete entiere sans signal :
#           resultat, carte, journal et ses couleurs en francais et en anglais, en-tete de l export ; NS20 garde avec une
#           piste en erreur, puis avec une piste marginale : etats d avant, ligne « leur nombre » ; NS21 une seule
#           piste jugee et deux sans signal : garde, pas « AUCUNE PISTE FORMATÉE » ; NS22 seuils absents : garde des la
#           premiere piste sans signal ; NS23 mesure continue ; NS24 cles de la table I18n ; NS25 garde et mesure
#           jugee pour le lecteur cible (Res.TargetWarn) : ligne de la carte, infobulle (Res.HealthText repris tel
#           quel) ; NS26 part entre 0,25 et 0,3 (2 sur 7 : garde ; tue le mutant 0,25 -> 0,3 sans l egalite de NS22) ;
#           NS27 aucune piste formatee : ligne d origine du journal jusqu a 4 pistes lues, variante au-dela ;
#  12.14 (version finale) : NS7g « vs ref » face a une reference a 9999 (piste sans signal quand elle a ete fixee,
#           formatee ensuite) : « - » ; NS15 adapte et NS28 aucune piste jugee hors des pistes protegees : « aucune
#           piste jugée » au lieu de « 0/0 pistes propres », etat inchange (garde ; « SUPPORT SAIN ») ; NS20 adapte :
#           suffixe « lecture à confirmer » de la carte sous un etat CRITIQUE ou marginal (Res.NoSigTooMany) ; ligne du
#           journal des pistes sans signal (« jamais formatée … ou absente de l'image écrite ») : $nsKLine adaptee ; T1
#           adapte : ligne du « - » des cases « Score » et « Asym. » dans l infobulle du tableau ;
#  RJ1 a RJ3  12.14 (version finale) : trous du raccord d ecriture d un duplicateur ecartes a la lecture (cles Post
#           JoinDrop, JoinMaxNs, JoinFarNs ; la regle elle-meme : logic-qualite-raccord) : vraie Invoke-AlignAnalysis, qui
#           demande -IdxJoin a la lecture ; une ligne au journal (pistes, plus long trou, distance a l index), texte
#           courant ; mesure continue : premiere passe seulement ; aucune ligne sans trou ecarte ;
#  RR1 a RR10 12.15 rc2 (D5) : relecture des pistes en erreur d une mesure unique avant le verdict, dans la vraie
#           Invoke-AlignAnalysis (chaine, Start-Gw et fin de commande simules ; vraies Start-AlignReread,
#           Invoke-AlignRereadStep, Complete-AlignReread, Stop-AlignReread, Get-EraseTSpecs) : piste critique saine a la
#           seconde lecture « A SURVEILLER » avec sa raison, metriques de la premiere lecture, jamais saine, hors des pistes
#           saines du recalage ; critique deux fois : « SUPPORT CRITIQUE » ; piste illisible puis saine ; piste en erreur du
#           fichier de relecture non demandee ignoree ; 8 pistes relues, 9 non ; mesure continue, guide, fonction coupee :
#           aucune relecture ; « Arreter », code de gw non nul (commande suivante sautee), gw non lance : verdict de la
#           premiere lecture et sa ligne ; (C4b) lignes de la stabilite non comptee de la mesure et du controle (vraie
#           Invoke-WriteCheckAnalysis), piste en repli d ecart 9 jugee comme avant ;
#  RR11     etape 4 (reste 3 de l etape 2) : gestionnaire reel du bouton « Arreter » (540, arbre syntaxique) pendant la
#           relecture : vue Qualite en etat « resultat », verdict de la premiere lecture, ligne « interrompue » apres celle
#           de l interruption, aucune autre commande gw ; temoin pendant la premiere lecture : resultat perime « stop » ;
#  Q0 a Q7  equivalence avec la 12.10, avec -Before <racine d une copie de la source de la 12.10> (aucune dans le depot ;
#           sans elle, une ligne « saute ») : les memes pistes factices passent par les fonctions des deux versions,
#           chacune chargee dans sa portee. Q1 mesure, deux passes (lignes du tableau au signe pres, derniere mesure,
#           resultat, journal a la phrase nouvelle pres) ; Q2 controle apres ecriture, deux passes (etat de chaque piste,
#           pistes faibles, file des commandes de reecriture et de relecture, journal) ; Q3 passe interrompue
#           (Update-RepPartial) ; Q4 tableau du controle ; Q5 fonctions de decision au caractere pres ; Q6 valeurs de N3 ;
#           Q7 valeurs de N4 et de N5.
# Fonctions reelles extraites par l arbre syntaxique, ecrites dans un fichier de travail, chargees par dot-source ; vrais
# controles WinForms jamais affiches (ListView, ToolTip) ; bouchons pour le journal, la carte, la lecture des fichiers SCP
# et la chaine d etapes. Aucun gw, aucune fenetre, aucune compilation.
# Non couvert : la ligne de journal du controle dans son enchainement reel (Complete-WriteCheck) ; le dessin de la case
# (Draw-AlSubItem) et celui de la carte (Render-QualityCard) ; R10 : la valeur du gain de repli AsymExpGainFallback, des
# tolerances et des parametres des zones (relevees sur trois essais reels, hors depot), l exces memorise par la vraie
# ecriture (logic-cible-facteur, cas X1 a X4) ; l enchainement reel des commandes gw d une correction par zones ; 12.13
# rc2 : la valeur de AsymGainRef, de AsymGainRelMin et de WriteZoneGainRelMin (relevees sur un essai reel, hors depot),
# le gain structurel lui-meme (ScpStats.Analyze : logic-contenu-asymetrie, cas G).
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-Ast([string]$file) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $file : $(@($er)[0].Message)" }
    return $a
}
function Get-Short([string]$s, [int]$max = 150) { if ($s.Length -gt $max) { return $s.Substring(0, $max) + '...' }; return $s }
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tAsg = [System.Management.Automation.Language.AssignmentStatementAst]
$inv = [System.Globalization.CultureInfo]::InvariantCulture
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$mods = Join-Path $Wt 'src\modules'

# Textes de la specification (asymetrie, § 2.2) ; le quatrieme est conditionnel comme les deux premiers (plan, § 1.4)
$kPos = "Asymétrie positive sur {0} piste(s) sur {1} (médiane {2}) : les intervalles longs sont relus trop longs, comme après une écriture au-dessus du niveau de précompensation qui centre les intervalles pour ce lecteur. Elle compte pour {3} point(s) du score moyen et ne change pas l'état des pistes."
$ePos = 'Positive asymmetry on {0} of {1} track(s) (median {2}): long intervals are read back too long, as after a write above the precompensation level that centres the intervals for this drive. It accounts for {3} point(s) of the mean score and does not change the track status.'
$kNeg = "Asymétrie négative sur {0} piste(s) sur {1} (médiane {2}) : les intervalles longs sont relus trop courts, comme après une écriture au-dessous du niveau de précompensation qui centre les intervalles pour ce lecteur. Elle compte pour {3} point(s) du score moyen et ne change pas l'état des pistes."
$eNeg = 'Negative asymmetry on {0} of {1} track(s) (median {2}): long intervals are read back too short, as after a write below the precompensation level that centres the intervals for this drive. It accounts for {3} point(s) of the mean score and does not change the track status.'
$kShort = 'médiane {0}, sans signe commun ; {1} point(s) du score moyen'
$eShort = 'median {0}, no common sign; {1} point(s) of the mean score'
$kSign = "Signe de l'asymétrie : + intervalles longs relus trop longs (comme après une écriture au-dessus de la précompensation qui les centre pour ce lecteur) ; - trop courts (comme après une écriture au-dessous) ; sans signe : écarts de sens opposés."
$eSign = 'Asymmetry sign: + long intervals read back too long (as after a write above the precompensation that centres them for this drive); - too short (as after a write below it); no sign: deviations in opposite directions.'
# 12.11 rc4 (R10) : ecriture pour un lecteur cible, asymetrie jugee sur son ecart a l attendu ; ligne de l infobulle
$kOk = "Asymétrie conforme à l'attendu pour une écriture destinée au lecteur cible {0} (médiane attendue {1}, mesurée {2} ; relu par le lecteur {3})."
$eOk = 'Asymmetry as expected for a write intended for target drive {0} (median expected {1}, measured {2}; read back by drive {3}).'
$kNear = "Asymétrie proche de l'attendu pour une écriture destinée au lecteur cible {0} (médiane attendue {1}, mesurée {2} ; relu par le lecteur {3})."
$eNear = 'Asymmetry close to the expected one for a write intended for target drive {0} (median expected {1}, measured {2}; read back by drive {3}).'
$kOff = "Asymétrie éloignée de l'attendu pour une écriture destinée au lecteur cible {0} (médiane attendue {1}, mesurée {2} ; relu par le lecteur {3})."
$eOff = 'Asymmetry far from the expected one for a write intended for target drive {0} (median expected {1}, measured {2}; read back by drive {3}).'
$kTail = "L'écart à l'attendu compte pour {0} point(s) du score moyen, au lieu de {1} pour l'asymétrie mesurée, et ne change pas l'état des pistes. Attendue et mesurée sont des valeurs du lecteur {3} : pour le lecteur {2}, c'est leur écart qui compte, et sa lecture n'est pas mesurée."
$eTail = 'The deviation from the expected value accounts for {0} point(s) of the mean score, instead of {1} for the measured asymmetry, and does not change the track status. Expected and measured are values of drive {3}: for drive {2}, what matters is their gap, and its reading is not measured.'
$kTgt = "Contrôle d'une écriture pour un lecteur cible avec le facteur par cylindre : la case « Asym. » garde la valeur mesurée ; sa couleur et le score jugent l'écart à l'asymétrie attendue pour le lecteur qui relit."
$eTgt = 'Check of a write for a target drive with the per-cylinder factor: the "Asym." cell keeps the measured value; its colour and the score judge the deviation from the asymmetry expected for the drive that reads back.'
# 12.14 (version finale) : ligne du « - » des cases « Score » et « Asym. » (Update-QualityTip), texte de la consigne
$kDash = "« - » dans la case « Score » : piste illisible ou sans signal, sans score ; dans la case « Asym. » : de même, ou asymétrie non mesurée (trop peu d'intervalles de 3 ou de 4 cellules), qui ne compte pas dans le score."
$kAll = "« Tous ns » et « 1/1000 ns » : écart de tous les intervalles de 2, 3 et 4 cellules à leur longueur exacte (moyenne quadratique, puis valeur dépassée par 1 intervalle sur 1 000), alors que le jitter ne regarde que les intervalles de 2 cellules ; sans effet sur l'état ni sur le score ; vide pour une piste illisible, sans signal, non mesurée, marquée « protégée (IPF) » ou, au contrôle d'une restauration, à zones de vitesse décalée. Une piste protégée que l'application n'a pas reconnue, par exemple à la mesure d'un original, garde ses valeurs, souvent élevées sans que ce soit un défaut."
$eAll = '"All ns" and "1/1000 ns": deviation of all 2-, 3- and 4-cell intervals from their exact length (root mean square, then the value exceeded by 1 interval in 1,000), whereas jitter only looks at the 2-cell intervals; no effect on the state or the score; empty for a track that is unreadable, without signal, not measured, marked "protected (IPF)" or, in the check of a restore, with shifted-speed zones. A protected track that the application has not recognised, for example when measuring an original, keeps its values, often high without this being a defect.'
$eDash = '"-" in the "Score" cell: unreadable track or track with no signal, without a score; in the "Asym." cell: the same, or asymmetry not measured (too few 3- or 4-cell intervals), which does not count in the score.'
# Cles de la correction retiree (018 jusqu a la 12.10)
$kOld1 ="Mesure : asymétrie et score corrigés du biais de lecture du lecteur {0} sur {1} piste(s), d'après le motif de sa calibration (famille d'après la cellule mesurée)."
$kOld2 = "corrigée du biais de lecture du lecteur sur {0} piste(s), d'après le motif de sa calibration"

# ---------------------------------------------------------------- fonctions reelles
# Par module : fonctions communes aux deux versions ; puis celles du lot (190) et celles de la correction retiree (190)
$fnCommon = @{
    '110-fn-coeur-gw.ps1'           = @('Get-LogColor')
    '150-fn-pistes-densite.ps1'     = @('Get-TrackKeyOrder', 'Sort-TrackKeys', 'Format-TrackList', 'Get-TSpecExtras', 'Get-TrackGroups', 'Format-EraseTracks')
    '170-fn-controle-ecriture.ps1'  = @('Test-RepFakeIndex', 'Set-CopyUnstable', 'Merge-RepRetries', 'Add-RepReads', 'Get-TargetStrictKeys', 'Invoke-WriteCheckAnalysis', 'Show-WriteCheckTable', 'Update-RepPartial', 'Test-RepIgnored', 'Get-RepUncompared', 'Set-RepZoneVerdicts')   # 12.15 rc2 (B1) : Set-RepZoneVerdicts, sans effet sans Rep.ZoneRef
    '190-fn-qualite-alignement.ps1' = @('Get-AlLevel', 'Get-HealthLevel', 'Get-JitterRedBound', 'Update-QualityTip', 'Get-TrackMetrics', 'Get-TrackScore', 'New-AlignRow', 'Get-AlignTableExport', 'Get-UnstableClusters', 'Invoke-AlignAnalysis')
    '195-fn-qualite-affichage.ps1'  = @('Get-QualSf', 'Get-QualityCardModel', 'Get-QualStateTitle', 'Get-QualStaleText', 'Get-QualLevelColor', 'Get-QualInk', 'Get-QualDimInk', 'Get-AlName')
    '230-fn-calib-courbe.ps1'       = @('Format-CylList', 'Get-Median')
}
# 12.11 rc4 (R10) : Get-AsymExpected et Set-TrackAsymExpected ; New-AlignLastInfo (12.11 rc3) vient ici : rangee avec les
# fonctions communes, elle empechait de charger la source de la 12.10, qui ne l a pas (cas Q, -Before)
$fnNew = @('Get-AsymSign', 'Format-AsymCell', 'Get-AsymSummary', 'Get-AsymSummaryText', 'Get-AsymExpected', 'Set-TrackAsymExpected', 'New-AlignLastInfo',
           'Get-AsymExpLine', 'Set-AsymHeadTrend', 'Set-AlExpColumns', 'Add-AlExpCells', 'Get-AllDevCells',   # 12.11 rc6 (R14) : les trois dernieres
           'Get-AsymExpGain',                                          # 12.11 rc7 (R16)
           'Get-TrackAsymGain',                                        # 12.13 rc2 : gain de la piste selon son contenu
           'Set-TargetMeasureExpected', 'Get-TargetMeasureWarn',       # 12.12 rc12 : mesure jugee pour le lecteur cible
           'Get-ScoreVerdict', 'Get-ScoreWorstLabel', 'Get-ScoreCountText',   # 12.12 finale : verdict sur la pire piste
           'Test-AsymNA',
           'Get-ScpIdxJoinText',                                       # 12.14 (version finale) : trous du raccord (serie RJ)
           'Get-AlignDiskId', 'Test-AlignSameDisk', 'Set-AlignSeries',  # 12.15 rc2 (D2) : serie comparable (cas V5)
           'Get-AlignRereadKeys', 'Get-AlignRereadCmds', 'Start-AlignReread', 'Invoke-AlignRereadStep', 'Complete-AlignReread', 'Stop-AlignReread')   # 12.15 rc2 (D5) : serie RR                                              # 12.14 rc2 : asymetrie non mesuree (serie NA)
$fnOld = @('Get-AsymRefTable', 'Get-AsymRefs', 'Set-TrackAsymRef')
$asgCommon = @('$script:HealthErrOk', '$script:JitterStdOk', '$script:JitterStdWatch', '$script:ScpStructMax')
# 12.11 rc7 (R16) : AsymExpGain (2) remplace par AsymExpGainFallback (1,7) ; constantes de la correction par zones
$asgNew = @('$script:ScoreAsymK', '$script:AsymSignPct', '$script:AsymExpGainFallback', '$script:AsymTrendBlock', '$script:AsymExpOkTol', '$script:AsymExpNearTol', '$script:AsymExpInPct', '$script:AsymJudgeMin', '$script:AsymJudgeMinHead', '$script:QualCardLine3H', '$script:QualCardRoom',   # 12.11 rc4 (R10) : les quatre dernieres
            '$script:WriteZoneHalfWin', '$script:WriteZoneMinNs', '$script:WriteZoneGap', '$script:WriteZoneMinCyl', '$script:WriteZoneMinTracks', '$script:WriteZoneF', '$script:WriteZoneCapNs', '$script:WriteZoneAccept',
            '$script:WriteZoneHeadPct',   # 12.11 (version finale) : conseil des zones qui couvrent presque toute une tete
            '$script:WriteHeadMinNs', '$script:WriteHeadF', '$script:WriteHeadBlock', '$script:WriteHeadCapNs', '$script:WriteHeadRespMin', '$script:WriteHeadMoreNs', '$script:WriteHeadMaxMult',   # 12.13 : correction d une tete entiere (serie TE)
            '$script:AsymGainRef', '$script:AsymGainRelMin', '$script:WriteZoneGainRelMin', '$script:WriteZoneNoLower',   # 12.15 rc3 : regle P5 (Z12) ; 12.13 rc2 : gain propre a chaque piste (serie TG)
            '$script:NoSignalOocShare', '$script:NoSignalJitterCell', '$script:NoSignalUnstableShare',   # 12.14 rc2 : piste sans signal (serie NS)
            '$script:NoSignalMaxTracks', '$script:NoSignalMaxShare')   # 12.14 rc2 : garde de l etat du support (NS8, NS9, NS15 a NS24)
$asgOld = @('$script:QualAsymRefOn')
function New-Gen([string]$root, [string]$outFile, [string[]]$fn190, [string[]]$asg040, [string[]]$asg560) {
    # Fichier de travail : texte des fonctions et des affectations demandees, tel quel ; rend le texte de chaque fonction
    $dir = Join-Path $root 'src\modules'
    $parts = New-Object System.Collections.Generic.List[string]; $defs = @{}
    foreach ($mod in @($fnCommon.Keys | Sort-Object)) {
        $want = @($fnCommon[$mod]); if ($mod -like '190-*') { $want += @($fn190) }
        $have = @{}
        foreach ($fd in @((Get-Ast (Join-Path $dir $mod)).FindAll({ param($x) $x -is $tFn }, $false))) { $have[$fd.Name] = $fd }
        foreach ($n in $want) {
            if (-not $have.ContainsKey($n)) { throw "fonction $n introuvable dans $mod sous $root (lot L3 absent de cette source ?)" }
            $parts.Add($have[$n].Extent.Text); $defs[$n] = $have[$n].Extent.Text
        }
    }
    $asg = @{ '040-etat-formats.ps1' = (@($asgCommon) + @($asg040)); '500-fenetre-theme.ps1' = @('$script:Theme'); '560-etat-calibration.ps1' = @($asg560) }
    foreach ($mod in @($asg.Keys | Sort-Object)) {
        if (@($asg[$mod]).Count -eq 0) { continue }
        $st = @((Get-Ast (Join-Path $dir $mod)).EndBlock.Statements | Where-Object { $_ -is $tAsg })
        foreach ($left in @($asg[$mod])) {
            $hit = @($st | Where-Object { $_.Left.Extent.Text -eq $left })
            if ($hit.Count -ne 1) { throw "affectation $left dans $mod sous $root : $($hit.Count) (1 attendue ; lot L3 absent de cette source ?)" }
            $parts.Add($hit[0].Extent.Text)
        }
    }
    [System.IO.File]::WriteAllText($outFile, ((@($parts) -join "`r`n`r`n") + "`r`n"), $utf8Bom)
    return $defs
}
# System.Drawing avant le fichier des fonctions : le theme de 500 emploie [System.Drawing.Color]
Import-TestWinForms
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' -File | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$genNew = Join-Path $here 'gen-apres.ps1'
$defsNew = New-Gen $Wt $genNew $fnNew $asgNew @('$script:CalHardMaxNs')
. $genNew
# 12.11 rc4 (R10) : fonction du controle (170) absente de la source de la 12.10 : chargee a part de $fnCommon, que les
# deux versions partagent ; la vraie Show-WriteCheckTable ne l appelle que pour un controle qui porte Rep.AsymExcess.
# 12.11 rc7 (R16) : de meme les fonctions de la correction par zones (170 ; Get-SpecValue et Build-CurveProfile de 230) ;
# Complete-WriteCheck et (relecture rc7) Stop-WriteCheck reelles, gardees a part (cas Z7, dans une portee avec leurs bouchons)
$fnX = @('Get-RepAsymExcess', 'Get-RepAsymGain', 'Get-AsymGainText', 'Get-WriteZoneGap', 'Get-WriteZoneScan', 'Get-WriteZoneSpec', 'Get-RepHeadSpec', 'Find-WriteZones', 'Format-WriteZone',
         'Start-WriteZonePass', 'Complete-WriteZonePass', 'Get-WriteZoneCount', 'Invoke-RepNextCmd', 'Complete-WriteCheck', 'Get-TargetStrictKeys', 'Get-TargetStrictText', 'Get-TargetAsymWarn', 'Set-ContentVerdicts', 'Get-ContentVerdict', 'Get-ContentDiffCounts', 'Set-ContentOff', 'Test-ContentOff', 'Get-CheckTrackMap', 'Test-RepIgnored', 'Get-RepUncompared', 'Stop-WriteCheck',
         'Get-RepBlankText',          # 12.15 rc3 : ligne des pistes effacees et non reecrites
         'Get-WriteZoneHeadAdvice',   # 12.11 (version finale) : conseil des zones qui couvrent presque toute une tete
         'Get-WriteZoneHeadCover',    # 12.13 rc6 : couverture d une tete par ses zones de meme sens (conseil, tete mesuree par la marge)
         'Get-WriteHeadLine', 'Get-WriteHeadZones', 'Set-WriteHeadApplied', 'Format-WriteHeadDz', 'Complete-WriteHeadZone', 'Get-WriteHeadFixText', 'Get-RepPassWhat',   # 12.13 : tete entiere, libelle de la passe
         'Add-WriteZoneNote',         # 12.12 : zones citees sans correction (case decochee, defaut)
         'Test-WriteZoneNoLower', 'Add-WriteZoneKeptNote',   # 12.15 rc3 (P5) : zones laissees telles quelles
         'Add-ContentCheck', 'Get-ContentCheckText')   # 12.12 : verification du contenu (sans effet sans Rep.Content)
$defsX = @{}
# 12.11 rc8 (R17) : recalage du lecteur cible (172), appele par Invoke-AlignAnalysis et Complete-WriteCheck ; aucune
# ecriture pour un lecteur cible en memoire ici : sans effet
$fnR = @('Invoke-TargetRecalOffer', 'Get-TargetWriteMemoryFor', 'Complete-TargetWriteMemory',
         'Get-TargetWriteHowPhrase',   # 12.11 (version finale) : geste de mesure du conseil des zones
         'Get-TargetWriteProt', 'Get-TargetReadFamily', 'ConvertTo-RecalDate',   # 12.13 (version finale) : pistes protegees d un IPF a la mesure (TE18)
         'Get-TargetWriteTracks', 'ConvertTo-TrackSpans',   # 12.15 (etape 12q) : liste des pistes ecrites
         'Get-TargetWriteUnwritten', 'ConvertFrom-TrackSpans',   # 12.15 (etape 12r) : pistes non ecrites de la disquette reconnue (NS29)
         'Get-TargetWriteMix',        # 12.14 : pistes a la precompensation adaptee a leur longueur (TE20)
         'Get-TargetWriteZoneCyls', 'Get-TargetWriteNoLearn', 'Get-TargetWriteFewWhy', 'Get-TargetRecalBrandCounts', 'Get-TargetRecalNotes', 'Get-TargetWriteKLearnWhy', 'Get-TargetWriteLearnHowText',   # 12.14 rc2 : fin de la memoire d une ecriture pour un lecteur cible (NA10)
         'Get-TargetWriteZoneDz', 'Get-TargetWriteOlder', 'Test-TargetWriteFpSame', 'Update-TargetWriteFp', 'Test-TargetWriteSameDisk', 'Set-TargetWriteSame',   # 12.15 rc2 (C5.1, C5.4) : memoire et empreinte
         'Get-ReadOffset', 'Get-ReadOffsetText', 'Get-TargetReadGain',   # 12.15 rc2 (C5.3) : decalage corrigible de la mesure (Invoke-AlignAnalysis)
         'Get-ReadGainText',   # 12.15 rc2 (C5.8 n 59) : gain de lecture par tete (Res.GainText, en-tete de l export)
         'Start-TargetWriteScpCache', 'Stop-TargetWriteScpCache', 'Get-TargetWriteScpBytes', 'Get-ReadOffsetMem')   # etape 4 (restes de l etape 2) : SCP lu une fois par analyse (TE18c), decalage avec la memoire
# 12.11 (relecture de la version finale) : colonnes des nombres a leur plus longue case (195), appelee par les vraies
# Invoke-AlignAnalysis et Show-WriteCheckTable ; sans $script:AlColMin (largeurs de 530), sans effet (cas Y9)
$fnW = @('Set-AlNumColumnWidths')
foreach ($pm in @(@('170-fn-controle-ecriture.ps1', $fnX), @('230-fn-calib-courbe.ps1', @('Get-SpecValue', 'Build-CurveProfile')), @('172-fn-recalage-cible.ps1', $fnR), @('195-fn-qualite-affichage.ps1', $fnW),
                      @('140-fn-ecriture.ps1', @('Get-WriteHeadFixPlan')),   # 12.13 : decision de la correction d une tete entiere (TE11)
                      @('143-fn-table-motif.ps1', @('Invoke-PatternLearn', 'Write-PatternOff', 'Test-PatternOn')),   # 12.15 rc3 : table par motif, reglage decoche ici : sans effet
                      @('276-fn-contenu-mesure.ps1', @('Format-CylRanges')),   # 12.15 (etape 12r) : ConvertTo-TrackSpans (NS29)
                      @('240-fn-calib-mesure.ps1', @('Split-CrossDrive')))) {   # 12.13 (version finale) : cle « source>cible » de la memoire (TE18)
    foreach ($fd in @((Get-Ast (Join-Path $mods $pm[0])).FindAll({ param($x) $x -is $tFn }, $false))) { if (@($pm[1]) -contains $fd.Name) { $defsX[$fd.Name] = $fd.Extent.Text } }
}
$missX = @(@($fnX + @('Get-SpecValue', 'Build-CurveProfile', 'Get-WriteHeadFixPlan', 'Split-CrossDrive', 'Invoke-PatternLearn', 'Write-PatternOff', 'Test-PatternOn') + $fnR + $fnW) | Where-Object { -not $defsX.ContainsKey($_) })
if ($missX.Count -gt 0) { throw "fonctions $($missX -join ', ') introuvables sous $Wt (lots R10 et R16 absents de cette source ?)" }
$genX = Join-Path $here 'gen-r10.ps1'
[System.IO.File]::WriteAllText($genX, ((@($defsX.Keys | Where-Object { @('Invoke-RepNextCmd', 'Complete-WriteCheck', 'Stop-WriteCheck') -notcontains $_ } | Sort-Object | ForEach-Object { $defsX[$_] }) -join "`r`n`r`n") + "`r`n"), $utf8Bom)
. $genX

# ---------------------------------------------------------------- remplacants et controles jamais affiches
function Get-Setting([string]$k) { return $false }   # table par motif decochee (Invoke-PatternLearn) ; reglages de TE11 : plus bas
try { $bold = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold) }
catch { [void][System.Reflection.Assembly]::Load('System.Drawing.Common'); $bold = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold) }
$script:AlColors = @{ 0 = [System.Drawing.Color]::FromArgb(86, 196, 108); 1 = [System.Drawing.Color]::FromArgb(188, 214, 94); 2 = [System.Drawing.Color]::FromArgb(245, 176, 66); 3 = [System.Drawing.Color]::FromArgb(200, 50, 50) }
$script:AlFg = @{ 0 = [System.Drawing.Color]::Black; 1 = [System.Drawing.Color]::Black; 2 = [System.Drawing.Color]::Black; 3 = [System.Drawing.Color]::White }
$script:AlNames = @{ 0 = 'EXCELLENT'; 1 = (T 'BON'); 2 = (T 'MOYEN'); 3 = (T 'MAUVAIS') }
$script:JitterOk = 120; $script:JitterWatch = 250          # reglage par defaut de l Accueil (040 : JitterStdOk / JitterStdWatch)
$script:Version = 'essai'; $script:AlignRefLabel = ''; $script:QualGdi = @{}
$lvAl = New-Object System.Windows.Forms.ListView
$lvAl.View = 'Details'
foreach ($c in @('Piste', 'État', 'Erreurs', 'Trous', 'Stab', 'Jitter ns', 'Score', 'vs réf', 'Asym.', 'Cell ns', 'Tous ns', '1/1000 ns')) { [void]$lvAl.Columns.Add($c, 60) }
$tip = New-Object System.Windows.Forms.ToolTip
$cmbDrive = [pscustomobject]@{ Text = '0' }
$numAlPause = [pscustomobject]@{ Value = 5 }
$script:RLog = New-Object System.Collections.Generic.List[string]
$script:Calls = New-Object System.Collections.Generic.List[string]
$script:FakeScp = @{}
$script:TempDir = Join-Path $here 'temp'
$script:AlignTmp = Join-Path $here 'mesure-factice.scp'
[System.IO.File]::WriteAllBytes($script:AlignTmp, [byte[]]@())
function Append-Log([string]$text) { $script:RLog.Add($text) }
function Set-QualityResult($res) { $script:LastRes = $res }
function Set-QualityStale([string]$reason) { $script:Calls.Add("Set-QualityStale $reason") }
function Update-AlignGuide([double]$avg) { $script:Calls.Add('Update-AlignGuide ' + $avg.ToString('R', $inv)) }
function Set-UnstableBanner([string[]]$parts) { $script:Calls.Add('Set-UnstableBanner ' + ((@($parts) | Where-Object { $_ }) -join ' / ')) }
function Start-RepPending { $script:Calls.Add('Start-RepPending') }
function Complete-WriteCheck([switch]$GwError) { $script:Calls.Add('Complete-WriteCheck') }
function Stop-WriteCheck([switch]$GwError) { $script:Calls.Add('Stop-WriteCheck') }
function Read-ScpFile([string]$path, [switch]$NoIndexZone, [switch]$IdxJoin) {
    # Lecture factice : pistes posees par le test pour ce chemin (numero gw -> tours) ; 12.14 : -IdxJoin note (serie RJ)
    $script:LastIdxJoin = [bool]$IdxJoin
    if (-not $script:FakeScp.ContainsKey($path)) { throw "lecture factice absente : $path" }
    return $script:FakeScp[$path]
}
function Reset-State {
    $script:RLog.Clear(); $script:Calls.Clear(); $script:LastRes = $null
    $script:AlignLoop = $false; $script:AlignNextAt = $null; $script:AlignBest = @{}; $script:AlignPrev = $null; $script:AlignRef = $null; $script:AlignLast = $null
    $script:AlignDisk = $null      # 12.15 rc2 (D2) : comme « Reinitialiser » (530)
    $script:QualView = @{ State = 'run'; Kind = 'measure'; Reason = ''; At = $null; Has = $false; Pass = 0; Drive = ''; Heads = ''; Revs = 0; NCyl = 0; RunText = ''; Res = $null }
    $script:Rep = $null; $script:EraseLog = $null; $script:WriteTracks = @{}; $script:WriteRetries = @{}; $script:Lang = 'fr'
    # Courbes du lecteur 0 avec le releve du motif sur tous les cylindres : la source de la 12.10 les lit (Get-AsymRefs),
    # sa correction, livree desactivee, ne s en sert pas
    $cy = [int[]]@(0..16); $a3 = [double[]]@($cy | ForEach-Object { 0.02 }); $a4 = [double[]]@($cy | ForEach-Object { 0.03 })
    $script:PrecompCurves = @{}
    foreach ($k in 'long', 'long_h0', 'long_h1', 'std', 'std_h0', 'std_h1') { $script:PrecompCurves[$k] = @{ Drive = '0'; AsymCyl = $cy; AsymD3 = $a3; AsymD4 = $a4 } }
    $lvAl.Items.Clear()
}

# ---------------------------------------------------------------- pistes factices
function New-Rev([double]$j, [double]$r3, [double]$r4, [double]$ooc = 0, [double]$dr = 0, [double]$cell = 1888.0, [int]$nflux = 40000, [int]$blocks = 0, [int]$unst = 0, [int]$run = 0) {
    # Tour analyse (proprietes de ScpStats.Analyze et de Read-ScpFile que lit Get-TrackMetrics)
    return [pscustomobject]@{ Jitter = $j; R3 = $r3; R4 = $r4; OutOfClass = $ooc; Dropouts = $dr; Cell = $cell; NFlux = $nflux; Blocks = $blocks; Unstable = $unst; MaxRun = $run; RunPos = -1 }
}
function New-Track([double]$r3, [double]$r4, [double]$j = 57.0) { return ,@((New-Rev $j $r3 $r4), (New-Rev $j $r3 $r4), (New-Rev $j $r3 $r4)) }
function New-Ms([int]$n, [double]$r3, [double]$r4) { return @(1..$n | ForEach-Object { Get-TrackMetrics (New-Track $r3 $r4) }) }
function New-FakeTracks([int]$n, [int]$seed) {
    # $n pistes (numero gw : 2 x cylindre + tete) de 3 tours, valeurs deterministes (suite congruente en entiers longs,
    # aucun tirage du systeme). Ecarts 3T et 4T de tous les signes et de toutes les classes de couleur ; jitter, erreurs,
    # trous et ecart du nombre de flux qui donnent les trois etats ; une piste illisible (tour sans valeur), une zone
    # instable de 3 blocs, une de 2 blocs ; cellules long track, standard et haute densite. Graine 1 : premiere lecture ;
    # autre graine : relecture ou la plupart des defauts ont disparu
    $d3 = @(0.012, -0.045, -0.020, 0.005, 0.0, 0.043, 0.017, -0.049, 0.060, 0.009, -0.004)
    $d4 = @(0.024, -0.040, 0.010, 0.010, 0.0, 0.068, 0.031, -0.048, -0.055, 0.010, -0.011)
    $jit = @(25.0, 45.0, 70.0, 95.0, 110.0, 60.0, 180.0, 30.0)
    $x = [long]$seed; $t = @{}
    for ($i = 0; $i -lt $n; $i++) {
        $a = ($i + $seed) % $d3.Count
        $ooc = 0.0; $dr = 0.0; $dn = 0; $cell = 1888.0; $bl = 0; $un = 0; $run = 0; $j = $jit[($i + 3 * $seed) % $jit.Count]
        if ($i % 4 -eq 1) { $cell = 2000.0 }
        if ($i -eq 13) { $cell = 1000.0 }
        if ($i -eq 21) { $j = 300.0 }
        if ($seed -eq 1) {
            switch ($i) { 5 { $bl = 100; $un = 4; $run = 3 } 6 { $bl = 100; $un = 2; $run = 2 } 11 { $ooc = 5.0 } 14 { $dr = 1.0 } 17 { $ooc = 25.0 } 19 { $dn = 6 } 23 { $dr = 2.0 } }
        }
        $revs = @()
        for ($r = 0; $r -lt 3; $r++) {
            $x = ($x * 7919 + 104729) % 1000003
            $e = ([double]($x % 21) - 10.0) / 10000.0
            $jv = $j + [double]($x % 7); if ($i -eq 9 -and $r -eq 2) { $jv = [double]::NaN }
            $nf = 40000 + [int]($x % 2); if ($r -eq 1) { $nf += $dn }
            $revs += New-Rev $jv (1.5 + $d3[$a] + $e) (2.0 + $d4[$a] - $e / 2.0) ($ooc + [double]($x % 3)) $dr $cell $nf $bl $un $run
        }
        $t[$i] = $revs
    }
    return $t
}
function Get-Gold($tracks) {
    # Score, etat et asymetrie (millioniemes) de chaque piste, par numero croissant : entiers seulement
    return (@(@($tracks.Keys) | Sort-Object | ForEach-Object { $m = Get-TrackMetrics $tracks[$_]; "$([int]$m.Score)/$([int]$m.Level)/$([int][math]::Round([double]$m.Asym * 1e6))" }) -join ' ')
}

"logic-qualite-asymetrie : $Wt ; ScoreAsymK $($script:ScoreAsymK), AsymSignPct $($script:AsymSignPct) ; PowerShell $($PSVersionTable.PSVersion)$(if ($Before) { ' ; source d avant fournie (-Before)' })"

# ---------------------------------------------------------------- S : signe d une piste, texte de la case
"--- S : signe d une piste et case « Asym. »"
$mS1 = Get-TrackMetrics (New-Track 1.511 2.025); $mS2 = Get-TrackMetrics (New-Track 1.455 1.960)
$mS3 = Get-TrackMetrics (New-Track 1.480 2.010); $mS4 = Get-TrackMetrics (New-Track 1.505 2.010)
$mNul = Get-TrackMetrics (New-Track 1.5 2.0); $mBad = Get-TrackMetrics @()
Chk 'S1' ((Get-AsymSign $mS1) -eq 1 -and (Format-AsymCell $mS1) -ceq '+0,036') "ecarts +0,011 et +0,025 : signe $(Get-AsymSign $mS1), case « $(Format-AsymCell $mS1) » (+0,036 attendu)"
Chk 'S2' ((Get-AsymSign $mS2) -eq -1 -and (Format-AsymCell $mS2) -ceq '-0,085') "ecarts -0,045 et -0,040 : signe $(Get-AsymSign $mS2), case « $(Format-AsymCell $mS2) » (-0,085 attendu)"
Chk 'S3' ((Get-AsymSign $mS3) -eq 0 -and (Format-AsymCell $mS3) -ceq '0,030') "ecarts de sens opposes (-0,020 et +0,010) : signe $(Get-AsymSign $mS3), case sans signe « $(Format-AsymCell $mS3) »"
Chk 'S4' ((Get-AsymSign $mS4) -eq 1 -and (Format-AsymCell $mS4) -ceq '0,015' -and (Get-AlLevel 'asym' $mS4.Asym) -eq 0) "case verte (0,015) : signe $(Get-AsymSign $mS4), case sans signe « $(Format-AsymCell $mS4) »"
Chk 'S5' ((Get-AsymSign $mNul) -eq 0 -and $mBad.Bad -and (Get-AsymSign $mBad) -eq 0 -and (Get-AsymSign $null) -eq 0 -and (Format-AsymCell $mNul) -ceq '0,000') "ecarts nuls, piste illisible, piste absente : signe $(Get-AsymSign $mNul), $(Get-AsymSign $mBad), $(Get-AsymSign $null)"

# ---------------------------------------------------------------- R : resume d un resultat
"--- R : resume d un resultat et sa phrase"
$s1 = Get-AsymSummary (New-Ms 160 1.511 2.025); $t1 = Get-AsymSummaryText $s1
Chk 'R1' ($s1.N -eq 160 -and $s1.Pos -eq 160 -and $s1.Neg -eq 0 -and [math]::Abs($s1.Med - 0.036) -lt 1e-9 -and $s1.Points -eq 72 -and $s1.Kind -ceq '+' -and $t1 -ceq ($kPos -f '160', '160', '0,036', '72')) "160 pistes positives : N $($s1.N), Pos $($s1.Pos), Points $($s1.Points), Kind « $($s1.Kind) » ; $(Get-Short $t1 70)"
$s2 = Get-AsymSummary (@(New-Ms 128 1.511 2.025) + @(New-Ms 32 1.480 2.010))
Chk 'R2' ($s2.N -eq 160 -and $s2.Pos -eq 128 -and $s2.Kind -ceq '+' -and (Get-AsymSummaryText $s2) -ceq ($kPos -f '128', '160', '0,036', "$($s2.Points)")) "128 positives et 32 de sens opposes (80 % exactement) : Kind « $($s2.Kind) », Pos $($s2.Pos) sur $($s2.N)"
$s3 = Get-AsymSummary (@(New-Ms 127 1.511 2.025) + @(New-Ms 33 1.480 2.010)); $t3 = Get-AsymSummaryText $s3; $t3a = Get-AsymSummaryText $s3 -Always
Chk 'R3' ($s3.Pos -eq 127 -and $s3.Kind -ceq '' -and $t3 -ceq '' -and $s3.Points -eq 70 -and $t3a -ceq ($kShort -f '0,036', '70')) "127 positives sur 160 (sous 80 %) : Kind vide, texte vide ; avec -Always : « $t3a »"
$s4 = Get-AsymSummary (New-Ms 160 1.509 2.010)
Chk 'R4' ($s4.Pos -eq 160 -and [math]::Abs($s4.Med - 0.019) -lt 1e-9 -and $s4.Kind -ceq '' -and (Get-AsymSummaryText $s4) -ceq '') "160 pistes positives a 0,019 : mediane en classe verte, Kind vide (Pos $($s4.Pos))"
$s5 = Get-AsymSummary (New-Ms 160 1.455 1.960); $t5 = Get-AsymSummaryText $s5
Chk 'R5' ($s5.Neg -eq 160 -and $s5.Pos -eq 0 -and $s5.Kind -ceq '-' -and $s5.Points -eq 170 -and $t5 -ceq ($kNeg -f '160', '160', '0,085', '170')) "160 pistes negatives : Kind « $($s5.Kind) », Points $($s5.Points) ; $(Get-Short $t5 70)"
$s6 = Get-AsymSummary (@(New-Ms 150 1.511 2.025) + @(1..10 | ForEach-Object { Get-TrackMetrics @() }))
Chk 'R6' ($s6.N -eq 150 -and $s6.Pos -eq 150 -and $s6.Kind -ceq '+' -and $s6.Points -eq 72) "150 positives et 10 illisibles : N $($s6.N), Kind « $($s6.Kind) »"
$s7 = Get-AsymSummary @(); $s7n = Get-AsymSummary $null; $s7b = Get-AsymSummary @((Get-TrackMetrics @()))
Chk 'R7' ($s7.N -eq 0 -and $s7.Kind -ceq '' -and $s7n.N -eq 0 -and $s7b.N -eq 0 -and (Get-AsymSummaryText $s7) -ceq '' -and (Get-AsymSummaryText $s7 -Always) -ceq '' -and (Get-AsymSummaryText $null -Always) -ceq '') "liste vide, absente, ou d une piste illisible : N 0, Kind vide, texte vide meme avec -Always"
$script:Lang = 'en'
$t1e = Get-AsymSummaryText $s1; $t5e = Get-AsymSummaryText $s5; $t3e = Get-AsymSummaryText $s3 -Always
$script:Lang = 'fr'
Chk 'R8' ($t1e -ceq ($ePos -f '160', '160', '0.036', '72') -and $t5e -ceq ($eNeg -f '160', '160', '0.085', '170') -and $t3e -ceq ($eShort -f '0.036', '70')) "interface anglaise : $(Get-Short $t1e 60) ; « $t3e »"

# ---------------------------------------------------------------- N : non-regression du score, correction retiree
"--- N : score inchange, correction retiree"
$n1 = Get-TrackScore @{ J = 57.0; Asym = 0.042; Ooc = 1.33; Dr = 0.0; Stab = 0.0 }
$k0 = $script:ScoreAsymK; $script:ScoreAsymK = 1000; $n1b = Get-TrackScore @{ J = 57.0; Asym = 0.042; Ooc = 1.33; Dr = 0.0; Stab = 0.0 }; $script:ScoreAsymK = $k0
Chk 'N1' ($n1 -eq 148 -and $script:ScoreAsymK -eq 2000 -and $script:AsymSignPct -eq 80 -and $n1b -eq 106) "jitter 57, asymetrie 0,042, 1,33 erreur : score $n1 (148 attendu) ; poids lu dans ScoreAsymK (a 1000 : $n1b)"
$names = @('Set-TrackAsymRef', 'Get-AsymRefs', 'Get-AsymRefTable', 'QualAsymRefOn', 'AsymRaw')
$hits = @()
foreach ($f in (@(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Sort-Object Name) + @(Get-Item -LiteralPath (Join-Path $Wt 'src\GreaseweazleGUI.ps1')))) {
    $txt = [System.IO.File]::ReadAllText($f.FullName)
    foreach ($n in $names) { if ($txt.Contains($n)) { $hits += "$($f.Name) : $n" } }
}
Chk 'N2' (-not $mS1.ContainsKey('AsymRaw') -and -not $mS1.ContainsKey('AsymRef') -and $hits.Count -eq 0) "metriques sans cle AsymRaw ni AsymRef ; fonctions et drapeau de la correction dans les modules et le fichier assemble : $(if ($hits.Count) { $hits -join ' ; ' } else { 'aucun' })"
# Valeurs rendues par Get-TrackMetrics de la source de la 12.10 (c8a3c72) pour New-FakeTracks 32 1 ; Q6 les recalcule
$gold = '274/0/85017 178/0/30450 93/0/14950 185/1/700 267/0/111433 129/0/48033 243/0/97150 313/0/116000 142/0/19250 9999/2/0 141/0/35900 385/1/84883 100/0/30950 67/0/15083 103/1/350 301/0/110800 197/0/47917 434/2/96883 297/0/114950 234/1/19317 68/0/15200 389/2/36250 219/0/85000 241/2/29750 136/0/14817 119/0/450 296/0/111183 284/1/48133 231/0/97033 268/0/114400 91/0/18933 108/0/15050'
$goldNow = Get-Gold (New-FakeTracks 32 1)
Chk 'N3' ($goldNow -ceq $gold) "score, etat et asymetrie de 32 pistes factices = valeurs de la 12.10 ($(@($goldNow -split ' ').Count) pistes ; $(Get-Short $goldNow 60))"

# ---------------------------------------------------------------- E : export
"--- E : export du tableau"
function Set-ResultView {
    $v = $script:QualView
    $v.State = 'result'; $v.Kind = 'measure'; $v.Reason = ''; $v.At = [datetime]::new(2026, 11, 11, 10, 0, 0); $v.Has = $true
    $v.Res = @{ Kind = 'measure'; HealthText = 'SUPPORT SAIN'; ScoreText = 'Qualité de lecture : score 129' }
}
function Get-HeadMap($x) { $h = @{}; foreach ($l in $x.Head) { $h[[string]$l[0]] = [string]$l[1] }; return $h }
Reset-State; Set-ResultView
[void]$lvAl.Items.Add((New-AlignRow '0.0' $mS1 '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '0.1' (Get-TrackMetrics (New-Track 1.511 2.025)) '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '1.0' $mBad '' '-' -1))
$x = Get-AlignTableExport; $hm = Get-HeadMap $x; $labels = @($x.Head | ForEach-Object { [string]$_[0] })
$iA = [array]::IndexOf($labels, 'Asymétrie')
Chk 'E1' ($iA -ge 0 -and $iA -eq $labels.Count - 2 -and $labels[$labels.Count - 1] -ceq 'Pistes' -and $hm['Asymétrie'] -ceq ($kPos -f '2', '2', '0,036', '72') -and [string]$lvAl.Items[0].SubItems[8].Text -ceq '+0,036' -and [string]$x.Rows[0][8] -ceq '0,036' -and [string]$x.Rows[0][9] -ceq '+0,011' -and [string]$x.Rows[0][10] -ceq '+0,025' -and (@($x.Rows[2]) -join ';') -ceq '1.0;ILLISIBLE;-;-;-;-;-;-;-;-;-;-;;') "ligne « Asymétrie » avant « Pistes » : $(Get-Short $hm['Asymétrie'] 50) ; ecran « $($lvAl.Items[0].SubItems[8].Text) », export « $($x.Rows[0][8]) », ecarts « $($x.Rows[0][9]) » et « $($x.Rows[0][10]) » ; illisible : $(@($x.Rows[2]) -join ';')"
$lvAl.Items.Clear()
[void]$lvAl.Items.Add((New-AlignRow '0.0' $mS1 '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '0.1' $mS3 '' '-' -1))
$hm2 = Get-HeadMap (Get-AlignTableExport)
$script:Lang = 'en'; $hm2e = Get-HeadMap (Get-AlignTableExport); $script:Lang = 'fr'
$lvAl.Items.Clear(); [void]$lvAl.Items.Add((New-AlignRow '1.0' $mBad '' '-' -1))
$hm3 = Get-HeadMap (Get-AlignTableExport)
$lvAl.Items.Clear()
Chk 'E2' ($hm2['Asymétrie'] -ceq ($kShort -f '0,033', '66') -and $hm2e['Asymmetry'] -ceq ($eShort -f '0.033', '66') -and $hm3['Asymétrie'] -ceq '-') "sans signe commun : « $($hm2['Asymétrie']) » ; en anglais : « $($hm2e['Asymmetry']) » ; aucune piste lisible : « $($hm3['Asymétrie']) »"

# ---------------------------------------------------------------- C : la case signee tient dans sa colonne
"--- C : largeur de la case"
$s530 = [System.IO.File]::ReadAllText((Join-Path $mods '530-ui-onglets-techniques.ps1'))
$s500 = [System.IO.File]::ReadAllText((Join-Path $mods '500-fenetre-theme.ps1'))
$mW = [regex]::Match($s530, "@\('Asym\.',\s*(\d+)\)")
$mF = [regex]::Match($s500, "\`$monoBig\s*=\s*New-Object System\.Drawing\.Font\('([^']+)',\s*([0-9.]+)\)")
$c1 = $false; $c1d = 'largeur de la colonne (530) ou police du tableau (500) introuvable'
if ($mW.Success -and $mF.Success) {
    # Draw-AlSubItem (195) : texte dans la largeur de la colonne moins 8 px, une ligne, points de suspension s il depasse
    $font = New-Object System.Drawing.Font($mF.Groups[1].Value, [single][double]::Parse($mF.Groups[2].Value, $inv))
    $bmp = New-Object System.Drawing.Bitmap(200, 40); $g = [System.Drawing.Graphics]::FromImage($bmp)
    $sf = Get-QualSf 'center'; $wCell = [int]$mW.Groups[1].Value - 8; $worst = 0.0; $cut = @()
    foreach ($txt in '+0,150', '-0,085', '+1,234') {
        $w = $g.MeasureString($txt, $font, 1000, $sf).Width; if ($w -gt $worst) { $worst = $w }
        $nc = 0; $nl = 0
        [void]$g.MeasureString($txt, $font, (New-Object System.Drawing.SizeF([single]$wCell, [single]40)), $sf, [ref]$nc, [ref]$nl)
        if ($nc -lt $txt.Length) { $cut += $txt }
    }
    $c1 = ($worst -le $wCell -and $cut.Count -eq 0)
    $c1d = "case signee de 6 caracteres en $($font.Name) $($mF.Groups[2].Value) : $([int][math]::Ceiling($worst)) px pour $wCell px utiles (colonne de $($mW.Groups[1].Value) px) ; textes coupes : $(if ($cut.Count) { $cut -join ' ' } else { 'aucun' })"
    $g.Dispose(); $bmp.Dispose(); $font.Dispose()
}
Chk 'C1' $c1 $c1d

# ---------------------------------------------------------------- J : journal et resultat
"--- J : journal et resultat (mesure, mesure continue, controle)"
function Get-TrackSet([int]$n, [double]$r3, [double]$r4, [int]$from = 0) { $t = @{}; for ($i = 0; $i -lt $n; $i++) { $t[$from + $i] = New-Track $r3 $r4 }; return $t }
function Get-AsymLines { return @($script:RLog | Where-Object { $_ -match 'Asymétrie (positive|négative) sur ' }) }
Reset-State
# 11 pistes et une douzieme a zone instable (3 blocs sur 100) : comptee dans le resume comme les autres
$trJ1 = Get-TrackSet 11 1.511 2.025
$trJ1[11] = @((New-Rev 57.0 1.511 2.025 0 0 1888.0 40000 100 4 3), (New-Rev 57.0 1.511 2.025), (New-Rev 57.0 1.511 2.025))
$script:FakeScp[$script:AlignTmp] = $trJ1
$null = Invoke-AlignAnalysis
$expJ1 = ($kPos -f '12', '12', '0,036', '72')
$log = @($script:RLog); $iScore = -1; $iAsym = -1
# 12.12 finale (adapte a dessein) : la ligne du score commence par « Mesure : score N (NIVEAU), pire piste » ; le score du
# resultat est celui de la pire piste, le score moyen (129) passe dans Res.Avg
for ($i = 0; $i -lt $log.Count; $i++) { if ($log[$i].StartsWith('Mesure : score ')) { $iScore = $i }; if ($log[$i] -ceq "Mesure : $expJ1") { $iAsym = $i } }
$wJ1 = [math]::Round([double](@($script:AlignLast.Values | ForEach-Object { [double]$_.Score }) | Measure-Object -Maximum).Maximum, 0)
$cells = @(@($lvAl.Items) | ForEach-Object { [string]$_.SubItems[8].Text } | Sort-Object -Unique)
# 12.15 rc2 (C5.3) : decalage corrigible de chaque tete, a part de la phrase de l asymetrie (resultat et journal : une ligne
# juste apres elle), signe + (ecarts 3T et 4T positifs), score inchange
$iOff = -1; for ($i = 0; $i -lt $log.Count; $i++) { if ($log[$i].StartsWith('Mesure : Décalage corrigible : tête 0 +')) { $iOff = $i } }
Chk 'J1o' ([string]$script:LastRes.OffsetText -and ([string]$script:LastRes.OffsetText).StartsWith('Décalage corrigible : tête 0 +') -and ([string]$script:LastRes.OffsetText).EndsWith(' ns (signe + : précompensation trop forte).') -and $iAsym -ge 0 -and $iOff -eq $iAsym + 1 -and @($log | Where-Object { $_ -like 'Mesure : Décalage corrigible*' }).Count -eq 1 -and -not ([string]$script:LastRes.AsymText).Contains('Décalage') -and $script:LastRes.Avg -eq 129 -and ([string]$script:LastRes.GainText).StartsWith('tête 0 : ') -and ([string]$script:LastRes.GainText).Contains(' ; tête 1 : ')) "decalage corrigible a part : « $($script:LastRes.OffsetText) », ligne $iOff juste apres celle de l asymetrie ($iAsym), score moyen inchange ; gain de lecture « $($script:LastRes.GainText) »"
Chk 'J1' ($script:LastRes.AsymText -ceq $expJ1 -and $iScore -ge 0 -and $iAsym -eq $iScore + 1 -and @(Get-AsymLines).Count -eq 1 -and $script:LastRes.Avg -eq 129 -and $script:LastRes.Score -eq $wJ1 -and ($cells -join ' ') -ceq '+0,036' -and @($script:RLog | Where-Object { $_ -like 'Mesure : zone instable*' }).Count -eq 1) "mesure de 12 pistes positives, dont une a zone instable : phrase dans le resultat, une ligne au journal juste apres le score moyen ($($script:LastRes.Score)) ; cases « $($cells -join ' ') »"
Reset-State; $script:AlignLoop = $true; $script:QualView.Pass = 1
$script:FakeScp[$script:AlignTmp] = Get-TrackSet 12 1.511 2.025
$null = Invoke-AlignAnalysis; $nP1 = @(Get-AsymLines).Count
$script:RLog.Clear(); $script:QualView.Pass = 2
$null = Invoke-AlignAnalysis; $nP2 = @(Get-AsymLines).Count; $resP2 = [string]$script:LastRes.AsymText
Chk 'J2' ($nP1 -eq 1 -and $nP2 -eq 0 -and $resP2 -ceq $expJ1) "mesure continue : $nP1 ligne a la passe 1, $nP2 a la passe 2 ; le resultat de la passe 2 garde la phrase (infobulle, export)"
Reset-State
$mix = Get-TrackSet 6 1.511 2.025; foreach ($i in 6..11) { $mix[$i] = New-Track 1.480 2.010 }
$script:FakeScp[$script:AlignTmp] = $mix
$null = Invoke-AlignAnalysis; $nMix = @(Get-AsymLines).Count; $resMix = [string]$script:LastRes.AsymText
Reset-State
$script:FakeScp[$script:AlignTmp] = @{ 0 = @((New-Rev ([double]::NaN) 1.5 2.0)) }
$null = Invoke-AlignAnalysis
Chk 'J3' ($nMix -eq 0 -and $resMix -ceq '' -and @(Get-AsymLines).Count -eq 0 -and [string]$script:LastRes.AsymText -ceq '' -and $script:LastRes.Bad -eq 1) "sans signe commun (6 positives, 6 de sens opposes), puis une seule piste illisible : aucune ligne, phrase vide"
function New-CheckRep($state) { return @{ State = $state; Rewrites = @{ '0.1' = 2 }; Retries = @{}; Ignore = $null; SrcWeak = $null } }
Reset-State
$st = @{}; foreach ($i in 0..9) { $st["$([math]::Floor($i / 2)).$($i % 2)"] = Get-TrackMetrics (New-Track 1.455 1.960) }
$mMiss = Get-TrackMetrics @(); $mMiss.Missing = $true; $st['5.0'] = $mMiss
$null = Show-WriteCheckTable (New-CheckRep $st)
$expJ4 = ($kNeg -f '10', '10', '0,085', '170')
$cells = @(@($lvAl.Items) | ForEach-Object { [string]$_.SubItems[8].Text } | Sort-Object -Unique)
Chk 'J4' ($script:LastRes.AsymText -ceq $expJ4 -and @(Get-AsymLines).Count -eq 1 -and @($script:RLog) -ccontains "Contrôle après écriture : $expJ4" -and $script:LastRes.Count -eq 10 -and $script:LastRes.Bad -eq 1 -and ($cells -join ' ') -ceq '- -0,085') "controle de 10 pistes negatives et une absente : phrase dans le resultat et une ligne « Contrôle après écriture : ... » ; cases « $($cells -join ' ') »"
Reset-State
$st = @{}; foreach ($i in 0..9) { $r = New-Track 1.511 2.025; if ($i -ge 6) { $r = New-Track 1.480 2.010 }; $st["$([math]::Floor($i / 2)).$($i % 2)"] = Get-TrackMetrics $r }
$null = Show-WriteCheckTable (New-CheckRep $st)
Chk 'J5' ([string]$script:LastRes.AsymText -ceq '' -and @(Get-AsymLines).Count -eq 0 -and $script:LastRes.Count -eq 10) "controle sans signe commun (6 positives sur 10) : aucune ligne, phrase vide"
# J4b (12.15, etape 12p) : copie d une restauration : la piste differente l est de l original, pas d une image
$j4b = @()
foreach ($c in @(@('fr', $true, ", contenu différent de l'original", ", décalée près de l'index"), @('en', $true, ', differs from the original', ', shifted near the index'), @('fr', $false, ", illisible : contenu différent de l'image", ", illisible : contenu différent de l'image"))) {
    Reset-State; $script:Lang = $c[0]; $st4b = @{}; foreach ($k in '2.0', '3.0', '4.0') { $st4b[$k] = Get-TrackMetrics (New-Track 1.511 2.025) }
    foreach ($k in '2.0', '3.0') { $st4b[$k].Content = 'diff'; $st4b[$k].Level = 2 }
    $rp4b = New-CheckRep $st4b; $rp4b.Content = @{ Orig = $(if ($c[1]) { 'original.scp' } else { '' }); SlipOnly = @{ '3.0' = 0 } }
    $null = Show-WriteCheckTable $rp4b; $script:Lang = 'fr'
    $tx4b = @(@($lvAl.Items) | ForEach-Object { [string]$_.SubItems[1].Text })
    if ($tx4b.Count -ne 3 -or -not $tx4b[0].EndsWith($c[2]) -or -not $tx4b[1].EndsWith($c[3]) -or $tx4b[2].Contains(',')) { $j4b += "$($c[0]) $($c[1]) : $($tx4b -join ' | ')" }
}
Chk 'J4b' ($j4b.Count -eq 0) "tableau du controle : copie d une restauration, contenu different de l original ou piste decalee pres de l index ; ecriture d une image : texte d avant ; ecarts : $(if ($j4b.Count) { $j4b -join ' // ' } else { 'aucun' })"
# Couleur des lignes dans le journal : texte courant, ni erreur ni reserve (aucun mot des motifs de Get-LogColor)
$script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
$cols = @()
foreach ($lang in 'fr', 'en') {
    $script:Lang = $lang
    $cols += [string](Get-LogColor ((T "Mesure : {0}") -f (Get-AsymSummaryText $s1)))
    $cols += [string](Get-LogColor ((T "Contrôle après écriture : {0}") -f (Get-AsymSummaryText $s5)))
}
$script:Lang = 'fr'
Chk 'J6' (($cols -join ' ') -ceq 'std std std std') "couleur des lignes au journal (vraie Get-LogColor), mesure puis controle, en francais puis en anglais : $($cols -join ' ') (texte courant attendu : ni erreur ni reserve)"
# 12.12 finale (essai de l utilisateur du 01/12/2026) : bilan sain du controle suivi d un conseil, lignes composees comme
# Complete-WriteCheck (170) avec les vraies cles : disquette deconseillee pour le lecteur cible en orange (elle etait verte),
# contenu non verifie ou illisible en rouge, ligne « aucune erreur comptee » du critere renforce en texte courant (elle
# etait rouge) ; bilan sain sans conseil (zones, relu par) en vert ; pistes encore faibles en rouge, conseil cible compris.
# Variables prefixees j7 : $kOk et les autres cles $k… servent plus loin (X4 a X9)
$j7KOk = "CONTRÔLE APRÈS ÉCRITURE : {0}/{1} pistes saines"
$j7KRelu = " (relu par le lecteur {0}, pas par le lecteur cible {1})"
$j7KAw = " ; pour le lecteur cible {0} : asymétrie éloignée de l'attendu sur une disquette dont le facteur n'a pas été mesuré, sa lecture par le lecteur {0} n'est pas assurée  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas"
$j7KSt = " ; pour le lecteur cible {0} : {1} pistes saines comptent des erreurs, trop pour les réécrire (plus de {2}) : disquette ou lecteur bruité  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas"
$j7KCv = " ; contenu non vérifié ({0}), alors que la vérification de gw n'était pas demandée  ->  réécrivez l'image : la vérification de gw sera gardée"
$j7KIl = " ; {0} piste(s) illisible(s), contenu différent de l'image : {1}  ->  n'utilisez pas cette disquette telle quelle, écrivez l'image sur une autre disquette"
$j7KZn = " ; zones écartées de l'attendu corrigées : {0} sur {1}"
$j7KFb = "CONTRÔLE APRÈS ÉCRITURE : {0} piste(s) encore faible(s) après {1} passe(s) de réécriture : {2}  ->  autre type de disquette ou usure, non distingués ; essayez une autre disquette"
$j7KFd = "CONTRÔLE APRÈS ÉCRITURE : {0} piste(s) encore faible(s) après {1} passe(s) de réécriture : {2} (autre type de disquette ou usure, non distingués)"   # etape 12u
$j7KNo1 = "Écriture pour le lecteur cible {0} : aucune erreur comptée sur les pistes relues."
$j7KNo2 = "Écriture pour le lecteur cible {0} : aucune erreur comptée sur les pistes jugées ({1} non jugée(s))."
$j7Miss = @($j7KOk, $j7KRelu, $j7KAw, $j7KSt, $j7KCv, $j7KIl, $j7KZn, $j7KFb, $j7KNo1, $j7KNo2 | Where-Object { -not $script:I18n.ContainsKey($_) })
$j7 = @()
foreach ($j7Lang in 'fr', 'en') {
    $script:Lang = $j7Lang
    $j7Ok = (T $j7KOk) -f '160', '160'; $j7Relu = (T $j7KRelu) -f 'Lecteur A', 'Lecteur B'
    $j7 += [string](Get-LogColor ($j7Ok + ((T $j7KAw) -f 'Lecteur B') + $j7Relu))
    $j7 += [string](Get-LogColor ($j7Ok + ((T $j7KSt) -f 'Lecteur B', '12', '8') + $j7Relu))
    $j7 += [string](Get-LogColor ($j7Ok + ((T $j7KCv) -f 'x')))
    $j7 += [string](Get-LogColor ($j7Ok + ((T $j7KIl) -f '1', '63.1') + ((T $j7KAw) -f 'Lecteur B')))
    $j7 += [string](Get-LogColor ($j7Ok + ((T $j7KZn) -f '2', '2') + $j7Relu))
    $j7 += [string](Get-LogColor (((T $j7KFb) -f '1', '3', '79.1') + ((T $j7KSt) -f 'Lecteur B', '12', '8') + $j7Relu))
    $j7 += [string](Get-LogColor ((T $j7KNo1) -f 'Lecteur B'))
    $j7 += [string](Get-LogColor ((T $j7KNo2) -f 'Lecteur B', '2'))
}
$script:Lang = 'fr'
Chk 'J7' ($j7Miss.Count -eq 0 -and ($j7 -join ' ') -ceq 'warn warn err err ok err std std warn warn err err ok err std std') "couleur au journal du bilan du controle suivi d un conseil et de la ligne du critere renforce satisfait, en francais puis en anglais : $($j7 -join ' ') (attendu warn warn err err ok err std std, deux fois) ; cles absentes : $($j7Miss.Count)"

# 12.15 rc3 : bilan aux pistes saines dont des pistes du flux prepare restent non verifiees (niveau 3) : en rouge, avec ou sans
# conseil a la suite ; les memes lignes sans ces pistes gardent leur couleur ; la phrase seule (arret), texte courant
$j8KNv = "{0} piste(s) écrites par le flux préparé non vérifiées : {1}. Réécrivez l'image."; $j8KNc = " ; contenu non comparable à l'image sur {0} piste(s)"
$j8 = @(); $j8Miss = @($j8KNv, $j8KNc | Where-Object { -not $script:I18n.ContainsKey($_) }).Count
foreach ($j8Lang in 'fr', 'en') {
    $script:Lang = $j8Lang; $j8Ok = (T $j7KOk) -f '157', '160'; $j8Nv = (T ' ; ') + ((T $j8KNv) -f '3', '12.0, 40.1, 77.0'); $j8Re = (T $j7KRelu) -f 'Lecteur A', 'Lecteur B'
    foreach ($j8L in ($j8Ok + ((T $j8KNc) -f '3') + $j8Nv + $j8Re), ($j8Ok + $j8Nv + ((T $j7KAw) -f 'Lecteur B')), ($j8Ok + $j8Re), ($j8Ok + ((T $j7KAw) -f 'Lecteur B')), ((T $j8KNv) -f '1', '6.0'), ((T 'Contrôle après écriture : {0}') -f (Get-AsymSummaryText @{ N = 0; NJ = 142; NExp = 0 }))) { $j8 += [string](Get-LogColor $j8L) }
}
$script:Lang = 'fr'
# Etape 12u : pistes encore faibles dont une au contenu different (conseil dit une fois) : rouge, meme sans la suite
$j9 = @(); foreach ($j9Lang in 'fr', 'en') { $script:Lang = $j9Lang; $j9L = (T $j7KFd) -f '1', '3', '13.1'; $j9 += [string](Get-LogColor $j9L); $j9 += [string](Get-LogColor ($j9L + ((T $j7KIl) -f '1', '13.1'))) }; $script:Lang = 'fr'
Chk 'J9' ($script:I18n.ContainsKey($j7KFd) -and ($j9 -join ' ') -ceq 'err err err err') "pistes encore faibles et contenu different : rouge au journal, francais puis anglais : $($j9 -join ' ')"
Chk 'J8' ($j8Miss -eq 0 -and ($j8 -join ' ') -ceq 'err err ok warn std std err err ok warn std std') "bilan aux pistes saines, pistes du flux prepare non verifiees : rouge, avec ou sans conseil ; sans elles : vert, orange avec conseil ; phrase seule, et asymetrie que la table empeche de juger : texte courant ; francais puis anglais : $($j8 -join ' ')"

# ---------------------------------------------------------------- T : infobulles
"--- T : infobulles"
Reset-State
Update-QualityTip
$tt = [string]$tip.GetToolTip($lvAl); $ttL = @($tt -split "`n")
$script:Lang = 'en'; Update-QualityTip; $ttE = @(([string]$tip.GetToolTip($lvAl)) -split "`n"); $script:Lang = 'fr'
# 12.11 rc4 (R10, adapte a dessein) : six lignes au lieu de cinq ; la derniere dit ce que jugent la couleur de la case et
# le score au controle d une ecriture pour un lecteur cible ; la ligne du signe reste la cinquieme
# 12.14 (version finale, adapte a dessein) : sept lignes ; la sixieme dit ce que veut dire « - » dans les cases « Score »
# et « Asym. » ; la derniere reste celle du controle pour un lecteur cible
# 12.15 rc3 (adapte a dessein) : huit lignes ; la derniere dit ce que mesurent « Tous ns » et « 1/1000 ns »
Chk 'T1' ($ttL.Count -eq 8 -and $ttL[4] -ceq $kSign -and $ttL[5] -ceq $kDash -and $ttL[6] -ceq $kTgt -and $ttL[7] -ceq $kAll -and $tt.Contains('Asymétrie : <0,02 / <0,05 / <0,10') -and $ttL[3].StartsWith('Erreurs : ') -and $ttE.Count -eq 8 -and $ttE[4] -ceq $eSign -and $ttE[5] -ceq $eDash -and $ttE[6] -ceq $eTgt -and $ttE[7] -ceq $eAll) "infobulle du tableau : $($ttL.Count) lignes, la cinquieme sur le signe, la sixieme sur le « - » des cases, la septieme sur le controle d une ecriture pour un lecteur cible, la derniere sur les colonnes « Tous ns » et « 1/1000 ns », en francais et en anglais"
# Infobulle de la carte : vraie Get-QualityCardModel sur le resultat d une mesure reelle de 12 pistes positives
Reset-State
$script:FakeScp[$script:AlignTmp] = Get-TrackSet 12 1.511 2.025
$null = Invoke-AlignAnalysis
$resT = $script:LastRes; $resT.At = [datetime]::new(2026, 11, 11, 10, 0, 0)
$vT = @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $resT.At; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 6; RunText = ''; Res = $resT }
$tipR = @(([string](Get-QualityCardModel $vT).Tip) -split "`n")
$iS = [array]::IndexOf($tipR, [string]$resT.ScoreText); $iA = [array]::IndexOf($tipR, [string]$resT.AsymText)
$vT.State = 'stale'; $vT.Reason = 'written'
$tipS = @(([string](Get-QualityCardModel $vT).Tip) -split "`n")
$resT.AsymText = ''; $vT.State = 'result'; $vT.Reason = ''
$tipN = @(([string](Get-QualityCardModel $vT).Tip) -split "`n")
Chk 'T2' ($iS -ge 0 -and $iA -eq $iS + 1 -and $tipR[$iA] -ceq $expJ1 -and ($tipS -ccontains $expJ1) -and @($tipN | Where-Object { $_ -like 'Asymétrie *' }).Count -eq 0 -and $tipN.Count -eq $tipR.Count - 1) "infobulle de la carte (vraie Get-QualityCardModel) : phrase de l asymetrie juste apres le texte du score (ligne $($iA + 1) sur $($tipR.Count)), gardee sur un resultat perime, absente sans signe commun"

# ---------------------------------------------------------------- I : table I18n
"--- I : table I18n"
$t019 = [System.IO.File]::ReadAllText((Join-Path $mods '019-i18n-1211.ps1'))
$t018 = [System.IO.File]::ReadAllText((Join-Path $mods '018-i18n-1210.ps1'))
$badKeys = @()
foreach ($p in @(@($kPos, $ePos, 'positive'), @($kNeg, $eNeg, 'negative'), @($kShort, $eShort, 'courte'), @($kSign, $eSign, 'signe'))) {
    $ph1 = (@([regex]::Matches($p[0], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '')
    $ph2 = (@([regex]::Matches($p[1], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '')
    if (-not ([string]$script:I18n[$p[0]] -ceq $p[1]) -or -not $t019.Contains($p[0]) -or $ph1 -ne $ph2) { $badKeys += $p[2] }
}
Chk 'I1' ($badKeys.Count -eq 0 -and -not $script:I18n.ContainsKey($kOld1) -and -not $script:I18n.ContainsKey($kOld2) -and -not $t018.Contains('biais de lecture') -and [string]$script:I18n['Asymétrie'] -ceq 'Asymmetry') "quatre textes de la specification dans 019, memes jalons : en defaut $(if ($badKeys.Count) { $badKeys -join ', ' } else { 'aucun' }) ; cles de la correction absentes de la table ; « Asymétrie » gardee"

# ---------------------------------------------------------------- X : asymetrie attendue pour un lecteur cible (R10)
"--- X : asymetrie attendue d une ecriture pour un lecteur cible (12.11 rc4, R10)"
# Jeu fictif : le lecteur « Banc 1 » ecrit pour le lecteur cible « Atelier 2 » et relit ; cellule de 2 000 ns ; exces de
# precompensation de 30 ns (tete 0) et de 40 ns (tete 1) : asymetrie attendue 2 x exces / cellule = 0,030 et 0,040
$forX = @{ Target = 'Atelier 2'; Src = 'Banc 1' }
function New-TrackX([double]$d3, [double]$d4, [double]$cell = 2000.0) { return ,@((New-Rev 57.0 (1.5 + $d3) (2.0 + $d4) 0 0 $cell), (New-Rev 57.0 (1.5 + $d3) (2.0 + $d4) 0 0 $cell), (New-Rev 57.0 (1.5 + $d3) (2.0 + $d4) 0 0 $cell)) }
# 12.11 rc7 (R16) : gain explicite de 2 (la constante des rc4 a rc6) pour garder les valeurs de ces cas ; gain par tete et
# repli de 1,7 : X1 et Y1
function New-MsX([int]$n, [double]$d3, [double]$d4, [double]$excess) { return @(1..$n | ForEach-Object { $m = Get-TrackMetrics (New-TrackX $d3 $d4); Set-TrackAsymExpected $m $excess 2.0; $m }) }
function Test-NearX($a, [double]$b) { return ($null -ne $a -and [math]::Abs([double]$a - $b) -lt 1e-9) }
$x1 = @((Get-AsymExpected 30 2000 2.0), (Get-AsymExpected (-20) 2000 2.0), (Get-AsymExpected 30 1888 2.0))
$x1g = @((Get-AsymExpected 30 2000), (Get-AsymExpected 30 2000 1.63), (Get-AsymExpected 30 2000 0), (Get-AsymExpected 30 2000 (-1)), (Get-AsymExpected 30 2000 ([double]::NaN)), (Get-AsymExpected 30 2000 ([double]::PositiveInfinity)))
$x1b = ((Test-NearX $x1g[0] 0.0255) -and (Test-NearX $x1g[1] 0.02445) -and (Test-NearX $x1g[2] 0.0255) -and (Test-NearX $x1g[3] 0.0255) -and (Test-NearX $x1g[4] 0.0255) -and (Test-NearX $x1g[5] 0.0255) -and [double]$script:AsymExpGainFallback -eq 1.7 -and -not (Get-Variable -Name AsymExpGain -Scope Script -ErrorAction SilentlyContinue))
Chk 'X1' ((Test-NearX $x1[0] 0.030) -and (Test-NearX $x1[1] (-0.020)) -and (Test-NearX $x1[2] (60.0 / 1888)) -and $null -eq (Get-AsymExpected 30 0) -and $null -eq (Get-AsymExpected 30 ([double]::NaN)) -and $x1b -and $script:AsymExpOkTol -eq 0.005 -and $script:AsymExpNearTol -eq 0.02 -and $script:AsymExpInPct -eq 80) "asymetrie attendue = g x exces / cellule, g = 2 : +30 ns sur 2 000 ns -> $($x1[0].ToString('0.000', $inv)), -20 ns -> $($x1[1].ToString('0.000', $inv)), +30 ns sur 1 888 ns -> $($x1[2].ToString('0.0000', $inv)) ; g = 1,63 (2 x pente fictive 0,815) -> $($x1g[1].ToString('0.00000', $inv)) ; sans gain, gain nul, negatif, NaN ou infini : repli 1,7 -> $($x1g[0].ToString('0.0000', $inv)) ($x1b) ; sans cellule mesuree : aucune ; tolerances de 040 : conforme a $($script:AsymExpOkTol), proche a $($script:AsymExpNearTol), $($script:AsymExpInPct) % des pistes"
$mX = Get-TrackMetrics (New-TrackX 0.016 0.018); $rawX = "$([int]$mX.Score)/$([int]$mX.Level)"
Set-TrackAsymExpected $mX 30 2.0
$mZ = Get-TrackMetrics (New-TrackX 0.016 0.018); Set-TrackAsymExpected $mZ 0 2.0
$mNg = Get-TrackMetrics (New-TrackX (-0.012) (-0.010)); $rawNg = [int]$mNg.Score; Set-TrackAsymExpected $mNg (-10) 2.0
$mMx = Get-TrackMetrics (New-TrackX 0.030 (-0.010)); $rawMx = [int]$mMx.Score; Set-TrackAsymExpected $mMx 20 2.0
$mBd = Get-TrackMetrics @(); Set-TrackAsymExpected $mBd 30 2.0; Set-TrackAsymExpected $null 30 2.0
$mC0 = Get-TrackMetrics (New-TrackX 0.016 0.018 0.0); $rawC0 = [int]$mC0.Score; Set-TrackAsymExpected $mC0 30 2.0
$x2a = ($rawX -ceq '125/0' -and (Test-NearX $mX.AsymExp 0.030) -and (Test-NearX $mX.AsymGap 0.004) -and (Test-NearX $mX.AsymDev 0.004) -and [int]$mX.Score -eq 65 -and (Test-NearX $mX.Asym 0.034) -and (Test-NearX $mX.R3 1.516) -and (Test-NearX $mX.R4 2.018) -and [int]$mX.Level -eq 0 -and (Test-NearX $mX.AsymGain 2.0))
$x2b = ((Test-NearX $mZ.AsymExp 0.0) -and (Test-NearX $mZ.AsymDev ([double]$mZ.Asym)) -and [int]$mZ.Score -eq 125)
$x2c = ($rawNg -eq 101 -and (Test-NearX $mNg.AsymExp (-0.010)) -and (Test-NearX $mNg.AsymGap (-0.012)) -and (Test-NearX $mNg.AsymDev 0.012) -and [int]$mNg.Score -eq 81)
$x2d = ($rawMx -eq 137 -and (Test-NearX $mMx.AsymGap 0.0) -and (Test-NearX $mMx.AsymDev 0.040) -and [int]$mMx.Score -eq 137)
$x2e = (-not $mBd.ContainsKey('AsymExp') -and -not $mBd.ContainsKey('AsymDev') -and -not $mC0.ContainsKey('AsymExp') -and [int]$mC0.Score -eq $rawC0)
Chk 'X2' ($x2a -and $x2b -and $x2c -and $x2d -and $x2e) "ecarts +0,016 et +0,018, exces 30 ns : attendue 0,030, ecart +0,004, score $rawX -> $([int]$mX.Score) (65 attendu), asymetrie mesuree, rapports et etat gardes ($x2a) ; attendue nulle : score de toujours ($x2b) ; exces negatif : $rawNg -> $([int]$mNg.Score) ($x2c) ; ecarts de sens opposes, somme egale a l attendue : rien d efface, $rawMx -> $([int]$mMx.Score) ($x2d) ; piste illisible ou sans cellule : rien de pose ($x2e)"
$sOk = Get-AsymSummary (New-MsX 160 0.016 0.018 30)
$sOkEdge = Get-AsymSummary (New-MsX 160 0.017 0.0179 30); $sNearLo = Get-AsymSummary (New-MsX 160 0.017 0.0181 30)
$sNearHi = Get-AsymSummary (New-MsX 160 0.0249 0.025 30); $sOffHi = Get-AsymSummary (New-MsX 160 0.0251 0.025 30)
$sOffLo = Get-AsymSummary (New-MsX 160 0.005 0.005 35)
$sIn127 = Get-AsymSummary (@(New-MsX 127 0.016 0.018 30) + @(New-MsX 33 0.040 (-0.006) 30))
$sIn128 = Get-AsymSummary (@(New-MsX 128 0.016 0.018 30) + @(New-MsX 32 0.040 (-0.006) 30))
$sPlain = Get-AsymSummary (New-Ms 160 1.511 2.025)
$sPart = Get-AsymSummary (@(New-MsX 100 0.016 0.018 30) + @(New-Ms 60 1.511 2.025))
$sNg = Get-AsymSummary (New-MsX 160 (-0.012) (-0.010) (-10))
$x3a = ($sOk.NExp -eq 160 -and $sOk.In -eq 160 -and $sOk.Judge -ceq 'ok' -and (Test-NearX $sOk.ExpMed 0.030) -and (Test-NearX $sOk.MeasMed 0.034) -and (Test-NearX $sOk.GapMed 0.004) -and $sOk.DevPoints -eq 8 -and $sOk.Points -eq 68 -and $sOk.Kind -ceq '+')
$x3b = ($sOkEdge.Judge -ceq 'ok' -and $sNearLo.Judge -ceq 'near' -and $sNearHi.Judge -ceq 'near' -and $sOffHi.Judge -ceq 'off' -and $sOffLo.Judge -ceq 'off' -and (Test-NearX $sOffLo.GapMed (-0.025)) -and $sNg.Judge -ceq 'near')
$x3c = ($sIn127.In -eq 127 -and $sIn127.Judge -ceq 'near' -and (Test-NearX $sIn127.GapMed 0.004) -and $sIn127.DevPoints -eq 25 -and $sIn128.In -eq 128 -and $sIn128.Judge -ceq 'ok')
$x3d = ($sPlain.NExp -eq 0 -and $sPlain.Judge -ceq '' -and $sPlain.Points -eq 72 -and $sPart.N -eq 160 -and $sPart.NExp -eq 100 -and $sPart.DevPoints -eq 32)
# Relecture : jugement tete par tete (AsymHead, pose par Show-WriteCheckTable), le moins bon des deux garde : un ecart
# propre a une tete n est pas dilue par l autre. Jeu fictif, 80 pistes par tete. Sans le jugement par tete, les quatre
# premiers resumes donnaient 'near', 'ok', 'ok' et 'ok' (ecart median et part de pistes vertes de l ensemble)
function New-MsH([string]$head, [int]$n, [double]$d3, [double]$d4, [double]$excess) { return @(New-MsX $n $d3 $d4 $excess | ForEach-Object { $_.AsymHead = $head; $_ }) }
$sHead = Get-AsymSummary (@(New-MsH '0' 80 0.016 0.018 30) + @(New-MsH '1' 80 0.029 0.031 30))
$sHeadNear = Get-AsymSummary (@(New-MsH '0' 80 0.015 0.015 30) + @(New-MsH '1' 80 0.018 0.020 30))
$sHeadIn63 = Get-AsymSummary (@(New-MsH '0' 80 0.016 0.018 30) + @(New-MsH '1' 63 0.016 0.018 30) + @(New-MsH '1' 17 0.040 (-0.006) 30))
$sHeadIn64 = Get-AsymSummary (@(New-MsH '0' 80 0.016 0.018 30) + @(New-MsH '1' 64 0.016 0.018 30) + @(New-MsH '1' 16 0.040 (-0.006) 30))
$sHeadOk = Get-AsymSummary (@(New-MsH '0' 80 0.016 0.018 30) + @(New-MsH '1' 80 0.017 0.0179 30))
$sHeadOne = Get-AsymSummary (New-MsH '1' 80 0.029 0.031 30)
$x3e = ((Test-NearX $sHead.GapMed 0.017) -and $sHead.Judge -ceq 'off' -and (Test-NearX $sHeadNear.GapMed 0.004) -and $sHeadNear.In -eq 160 -and $sHeadNear.Judge -ceq 'near' -and
        $sHeadIn63.In -eq 143 -and (Test-NearX $sHeadIn63.GapMed 0.004) -and $sHeadIn63.Judge -ceq 'near' -and $sHeadIn64.In -eq 144 -and $sHeadIn64.Judge -ceq 'ok' -and $sHeadOk.Judge -ceq 'ok' -and $sHeadOne.Judge -ceq 'off' -and $sHead.NExp -eq 160)
Chk 'X3' ($x3a -and $x3b -and $x3c -and $x3d -and $x3e) "jugement tete par tete, le moins bon garde : une tete a +0,004 et l autre a +0,030 (ecart median de l ensemble 0,017) : « $($sHead.Judge) » ; une tete a 0 et l autre a +0,008 (ensemble 0,004) : « $($sHeadNear.Judge) » ; une tete a 63 puis 64 pistes vertes sur 80 (ensemble 143 et 144 sur 160) : « $($sHeadIn63.Judge) » puis « $($sHeadIn64.Judge) » ; deux tetes conformes : « $($sHeadOk.Judge) » ; une seule tete ecrite : « $($sHeadOne.Judge) » ($x3e) ; 160 pistes a +0,004 de l attendue : « $($sOk.Judge) », $($sOk.DevPoints) point(s) sur l ecart au lieu de $($sOk.Points) ($x3a) ; ecart median 0,0049 / 0,0051 / 0,0199 / 0,0201 / -0,025 : $($sOkEdge.Judge) / $($sNearLo.Judge) / $($sNearHi.Judge) / $($sOffHi.Judge) / $($sOffLo.Judge) ($x3b) ; meme ecart median, 127 puis 128 pistes sur 160 dans la classe verte : $($sIn127.Judge) puis $($sIn128.Judge) ($x3c) ; sans asymetrie attendue : jugement vide, resume de toujours ; 100 pistes sur 160 avec : part du score $($sPart.DevPoints) ($x3d)"
$tOk = Get-AsymSummaryText $sOk -For $forX; $tNear = Get-AsymSummaryText $sNearLo -For $forX; $tOff = Get-AsymSummaryText $sOffLo -For $forX; $tNg = Get-AsymSummaryText $sNg -For $forX -Always
$expOk = ($kOk -f 'Atelier 2', '+0,030', '+0,034', 'Banc 1') + ' ' + ($kTail -f '8', '68', 'Atelier 2', 'Banc 1')
$expNear = ($kNear -f 'Atelier 2', '+0,030', '+0,035', 'Banc 1') + ' ' + ($kTail -f '10', '70', 'Atelier 2', 'Banc 1')
$expOff = ($kOff -f 'Atelier 2', '+0,035', '+0,010', 'Banc 1') + ' ' + ($kTail -f '50', '20', 'Atelier 2', 'Banc 1')
$expNg = ($kNear -f 'Atelier 2', '-0,010', '-0,022', 'Banc 1') + ' ' + ($kTail -f '24', '44', 'Atelier 2', 'Banc 1')
$script:Lang = 'en'
$tOkE = Get-AsymSummaryText $sOk -For $forX; $tNearE = Get-AsymSummaryText $sNearLo -For $forX; $tOffE = Get-AsymSummaryText $sOffLo -For $forX
$script:Lang = 'fr'
$x4a = ($tOk -ceq $expOk -and $tNear -ceq $expNear -and $tOff -ceq $expOff -and $tNg -ceq $expNg)
$x4b = ($tOkE -ceq (($eOk -f 'Atelier 2', '+0.030', '+0.034', 'Banc 1') + ' ' + ($eTail -f '8', '68', 'Atelier 2', 'Banc 1')) -and $tNearE -ceq (($eNear -f 'Atelier 2', '+0.030', '+0.035', 'Banc 1') + ' ' + ($eTail -f '10', '70', 'Atelier 2', 'Banc 1')) -and $tOffE -ceq (($eOff -f 'Atelier 2', '+0.035', '+0.010', 'Banc 1') + ' ' + ($eTail -f '50', '20', 'Atelier 2', 'Banc 1')))
$x4c = ((Get-AsymSummaryText $sOk) -ceq ($kPos -f '160', '160', '0,034', '68') -and (Get-AsymSummaryText $sPlain -For $forX) -ceq ($kPos -f '160', '160', '0,036', '72') -and (Get-AsymSummaryText (Get-AsymSummary @()) -For $forX) -ceq '')
$x4d = (@($tOk, $tNear, $tOff) | Where-Object { $_ -notlike "*pour le lecteur Atelier 2, c'est leur écart qui compte, et sa lecture n'est pas mesurée." -or $_ -notlike '*relu par le lecteur Banc 1*' }).Count -eq 0
Chk 'X4' ($x4a -and $x4b -and $x4c -and $x4d) "phrases du jugement, lecteur cible et lecteur qui relit nommes, medianes signees : $(Get-Short $tOk 150) ($x4a) ; en anglais ($x4b) ; sans lecteur cible ou sans asymetrie attendue : phrases de toujours ($x4c) ; chacune dit que la lecture par le lecteur cible n est pas mesuree ($x4d)"
function New-StateX {
    # Dix pistes lisibles (cinq cylindres, deux tetes) et une absente ; metriques neuves a chaque appel
    $st = @{}
    foreach ($c in 0..4) { $st["$c.0"] = Get-TrackMetrics (New-TrackX 0.016 0.018); $st["$c.1"] = Get-TrackMetrics (New-TrackX 0.021 0.023) }
    $mm = Get-TrackMetrics @(); $mm.Missing = $true; $st['5.0'] = $mm
    return $st
}
function New-CheckRepX($excess) {
    # Controle d une ecriture pour le lecteur cible ; $excess : memoire de l ecriture (par tete, exces par cylindre)
    # 12.11 rc7 (R16) : gain de 2 par tete (Rep.AsymGain) : valeurs des rc4 a rc6 gardees ; repli sans lui : Y1
    $r = @{ State = (New-StateX); Rewrites = @{}; Retries = @{}; Ignore = $null; SrcWeak = $null; Target = 'Atelier 2'; TargetSrc = 'Banc 1' }
    if ($excess) { $r.AsymExcess = $excess; $r.AsymGain = @{ 0 = 2.0; 1 = 2.0 } }
    return $r
}
function Get-CellsX { return @(@($lvAl.Items) | ForEach-Object { $it = $_; "$([string]$it.SubItems[0].Text)=$([string]$it.SubItems[8].Text)/$([string]$it.SubItems[6].Text)/" + $(if ($it.SubItems.Count -gt 8) { [string]([array]::IndexOf(@(0..3 | ForEach-Object { $script:AlColors[$_].ToArgb() }), $it.SubItems[8].BackColor.ToArgb())) } else { '' }) }) }
Reset-State
# Tete 1 : tableau de deux cylindres seulement ; au-dela, la derniere valeur (les profils y sont constants)
$repX = New-CheckRepX @{ 0 = [int[]]@(30, 30, 30, 30, 30, 30); 1 = [int[]]@(40, 40) }
$null = Show-WriteCheckTable $repX
$resX = $script:LastRes; $logX = @($script:RLog); $lastX = $script:AlignLast; $cellsX = @(Get-CellsX)
$expX5 = ($kOk -f 'Atelier 2', '+0,035', '+0,039', 'Banc 1') + ' ' + ($kTail -f '8', '78', 'Atelier 2', 'Banc 1')
$wantCells = @(foreach ($c in 0..4) { "$c.0=+0,034/65/0"; "$c.1=+0,044/65/0" }) + @('5.0=-/-/-1')
$x5a = (($cellsX -join ' ') -ceq ($wantCells -join ' '))
# 12.12 finale (adapte a dessein) : le score moyen est dans Res.Avg, Res.Score est celui de la pire piste (cas V)
$x5b = ($resX.Avg -eq 65 -and $resX.Count -eq 10 -and $resX.Bad -eq 1 -and [string]$resX.AsymText -ceq $expX5 -and $resX.AsymFor -and [string]$resX.AsymFor.Target -ceq 'Atelier 2' -and [string]$resX.AsymFor.Src -ceq 'Banc 1' -and ($logX -ccontains "Contrôle après écriture : $expX5") -and @(Get-AsymLines).Count -eq 0)
$x5c = ([int]$lastX['0.0'].Score -eq 65 -and [int]$lastX['4.1'].Score -eq 65 -and (Test-NearX $lastX['0.1'].Asym 0.044) -and (Test-NearX $repX.State['4.1'].AsymExp 0.040) -and (Test-NearX $repX.State['4.0'].AsymExp 0.030) -and (Test-NearX $repX.State['0.1'].Asym 0.044) -and [int]$repX.State['0.1'].Level -eq 0 -and -not $repX.State['5.0'].ContainsKey('AsymExp'))
Reset-State
$repL = New-CheckRepX $null
$null = Show-WriteCheckTable $repL
$resL = $script:LastRes; $cellsL = @(Get-CellsX)
$wantCellsL = @(foreach ($c in 0..4) { "$c.0=+0,034/125/1"; "$c.1=+0,044/145/1" }) + @('5.0=-/-/-1')
$expL = ($kPos -f '10', '10', '0,039', '78')
$x5d = (($cellsL -join ' ') -ceq ($wantCellsL -join ' ') -and $resL.Avg -eq 135 -and [string]$resL.AsymText -ceq $expL -and -not $resL.ContainsKey('AsymFor') -and @($repL.State.Values | Where-Object { $_.ContainsKey('AsymExp') }).Count -eq 0 -and (@($script:RLog) -ccontains "Contrôle après écriture : $expL"))
# Relecture : la vraie Show-WriteCheckTable pose la tete de chaque piste a asymetrie attendue (AsymHead) ; exces de 20 ns
# seulement pour la tete 1 (attendue 0,020, mesuree 0,044 : ecart +0,024, au-dela de « proche ») : la phrase dit
# « eloignee », alors que l ecart median des dix pistes (0,014) aurait donne « proche »
$x5e0 = ([string]$repX.State['4.1'].AsymHead -ceq '1' -and [string]$repX.State['4.0'].AsymHead -ceq '0' -and -not $repX.State['5.0'].ContainsKey('AsymHead') -and @($repL.State.Values | Where-Object { $_.ContainsKey('AsymHead') }).Count -eq 0)
Reset-State
$repH = New-CheckRepX @{ 0 = [int[]]@(30); 1 = [int[]]@(20) }
$null = Show-WriteCheckTable $repH
$resH = $script:LastRes
$sumH = Get-AsymSummary @($repH.State.Values)
$expH = ($kOff -f 'Atelier 2', '+0,025', '+0,039', 'Banc 1') + ' ' + ($kTail -f '28', '78', 'Atelier 2', 'Banc 1')
$x5e = ($x5e0 -and (Test-NearX $sumH.GapMed 0.014) -and $sumH.Judge -ceq 'off' -and [string]$resH.AsymText -ceq $expH -and (@($script:RLog) -ccontains "Contrôle après écriture : $expH"))
Chk 'X5' ($x5a -and $x5b -and $x5c -and $x5d -and $x5e) "tete de chaque piste posee avec l asymetrie attendue, et une tete eloignee de l attendu (exces 30 ns tete 0, 20 ns tete 1 : ecart median de l ensemble 0,014) : phrase « eloignee » au resultat et au journal ($x5e) ; controle d une ecriture pour « Atelier 2 » relue par « Banc 1 », exces memorise (30 ns tete 0, 40 ns tete 1) : cases a la valeur mesuree et vertes, score 65 par piste ($x5a) ; score moyen $($resX.Score), phrase « conforme » au resultat et au journal, lecteurs gardes avec le resultat ($x5b) ; derniere mesure au score affiche, asymetrie mesuree et etat gardes, cylindre au-dela du tableau : derniere valeur ($x5c) ; meme controle sans cette memoire : score moyen $($resL.Score), cases de la couleur de la valeur mesuree, phrase de toujours ($x5d)"
# Export du controle : tableau et resultat de X5 (avec exces memorise), puis sans
function Set-CheckViewX($res) { $v = $script:QualView; $v.State = 'result'; $v.Kind = 'check'; $v.Reason = ''; $v.At = [datetime]::new(2026, 11, 11, 10, 0, 0); $v.Has = $true; $v.Res = $res }
function Get-RowX($x, [string]$lab) { return @(@($x.Rows) | Where-Object { [string]$_[0] -ceq $lab })[0] }
Reset-State
$null = Show-WriteCheckTable (New-CheckRepX @{ 0 = [int[]]@(30, 30, 30, 30, 30, 30); 1 = [int[]]@(40, 40) })
Set-CheckViewX $script:LastRes
$xX = Get-AlignTableExport; $hmX = Get-HeadMap $xX
$script:Lang = 'en'; $xXe = Get-AlignTableExport; $hmXe = Get-HeadMap $xXe; $script:Lang = 'fr'
$r00 = Get-RowX $xX '0.0'; $r01 = Get-RowX $xX '0.1'; $r50 = Get-RowX $xX '5.0'
$x6a = (@($xX.Cols).Count -eq 16 -and [string]$xX.Cols[11] -ceq 'Cellule ns' -and [string]$xX.Cols[12] -ceq 'Asym. attendue' -and [string]$xX.Cols[13] -ceq "Écart à l'attendu" -and [string]$xX.Cols[14] -ceq 'Écart tous intervalles ns' -and [string]$xX.Cols[15] -ceq 'Écart 1/1000 ns' -and @($xX.Rows | Where-Object { @($_).Count -ne 16 }).Count -eq 0 -and @($xX.Rows).Count -eq 11)
$x6b = ((@($r00[6], $r00[8], $r00[9], $r00[10], $r00[11], $r00[12], $r00[13]) -join ' ') -ceq '65 0,034 +0,016 +0,018 2000 +0,030 +0,004' -and (@($r01[8], $r01[12], $r01[13]) -join ' ') -ceq '0,044 +0,040 +0,004' -and (@($r50[12], $r50[13]) -join ' ') -ceq '- -')
$x6c = ($hmX['Asymétrie'] -ceq $expX5 -and [string]$xXe.Cols[12] -ceq 'Expected asym.' -and [string]$xXe.Cols[13] -ceq 'Deviation from expected' -and $hmXe['Asymmetry'] -ceq (($eOk -f 'Atelier 2', '+0.035', '+0.039', 'Banc 1') + ' ' + ($eTail -f '8', '78', 'Atelier 2', 'Banc 1')))
Reset-State
$null = Show-WriteCheckTable (New-CheckRepX $null)
Set-CheckViewX $script:LastRes
$xL = Get-AlignTableExport; $hmL = Get-HeadMap $xL; $rL0 = Get-RowX $xL '0.0'
$x6d = (@($xL.Cols).Count -eq 14 -and @($xL.Rows | Where-Object { @($_).Count -ne 14 }).Count -eq 0 -and $hmL['Asymétrie'] -ceq $expL -and [string]$rL0[6] -ceq '125')
Chk 'X6' ($x6a -and $x6b -and $x6c -and $x6d) "export du controle : $(@($xX.Cols).Count) colonnes, « Asym. attendue » et « Écart à l'attendu » en fin de ligne ($x6a) ; piste 0.0 : $(@($r00[6], $r00[8], $r00[12], $r00[13]) -join ' ; '), piste absente « - » ($x6b) ; en-tete « Asymétrie » : la phrase du journal, colonnes et phrase en anglais ($x6c) ; sans exces memorise : $(@($xL.Cols).Count) colonnes, phrase et score de toujours ($x6d)"
# Mesure simple de l onglet sur les memes pistes (aucune memoire de l ecriture) : inchangee
Reset-State
$trX = @{}; foreach ($c in 0..4) { $trX[2 * $c] = New-TrackX 0.016 0.018; $trX[2 * $c + 1] = New-TrackX 0.021 0.023 }
$script:FakeScp[$script:AlignTmp] = $trX
$null = Invoke-AlignAnalysis
$resM = $script:LastRes; $cellsM = @(Get-CellsX)
$wantCellsM = @(foreach ($c in 0..4) { "$c.0=+0,034/125/1"; "$c.1=+0,044/145/1" })
# 12.12 finale (adapte a dessein) : le score moyen est dans Res.Avg, Res.Score est celui de la pire piste (cas V)
$x7a = (($cellsM -join ' ') -ceq ($wantCellsM -join ' ') -and $resM.Avg -eq 135 -and [string]$resM.AsymText -ceq $expL -and -not $resM.ContainsKey('AsymFor') -and @(@($lvAl.Items) | Where-Object { $_.Tag.M.ContainsKey('AsymExp') }).Count -eq 0)
# Arbre syntaxique de tous les modules : seul l affichage du controle pose l asymetrie attendue ; l exces n est ecrit que
# par l ecriture et lu que par le controle ; la mesure de l onglet et les fonctions de decision n y touchent pas
$tCmd = [System.Management.Automation.Language.CommandAst]; $tMem = [System.Management.Automation.Language.MemberExpressionAst]
$callX = @(); $useX = @()
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Sort-Object Name)) {
    foreach ($fd in @((Get-Ast $f.FullName).FindAll({ param($x) $x -is $tFn }, $true))) {
        if (@($fd.Body.FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Set-TrackAsymExpected' }, $true)).Count) { $callX += $fd.Name }
        if (@($fd.Body.FindAll({ param($x) $x -is $tMem -and $x.Member.Extent.Text -eq 'AsymExcess' }, $true)).Count) { $useX += $fd.Name }
    }
}
$callX = @($callX | Sort-Object -Unique); $useX = @($useX | Sort-Object -Unique)
# 12.12 rc12 : la mesure de l onglet jugee pour le lecteur cible pose aussi l asymetrie attendue (Set-TargetMeasureExpected),
# seulement par le plan de Get-TargetMeasurePlan (cas M3) ; les metriques d une piste n en lisent toujours rien
$measX = @(@('Get-TrackMetrics') | Where-Object { $defsNew[$_] -match 'AsymExp|AsymFor|AsymExcess|AsymDev|AsymGap' })
# 12.14 rc2 : sur $amkJ, les pistes de la mesure moins les pistes sans signal, non jugees (cle NoSignal) : toujours par
# le plan seulement
$measPlan = ([string]$defsNew['Invoke-AlignAnalysis']).Contains('$nExp = if ($tj -and $tj.On) { [int](Set-TargetMeasureExpected $tj $amkJ) } else { 0 }') -and -not ([string]$defsNew['Invoke-AlignAnalysis']).Contains('AsymExcess')
# 12.11 rc7 (R16) : Find-WriteZones lit aussi la presence de l exces (correction par zones d une ecriture pour un lecteur cible)
# 12.12 : Add-WriteZoneNote aussi (zones citees sans correction) ; rc10 : Get-TargetAsymWarn (presence de l exces :
# ecriture pour un lecteur cible avec le facteur par cylindre)
$x7b = (($callX -join ',') -ceq 'Set-TargetMeasureExpected,Show-WriteCheckTable' -and $measPlan -and ($useX -join ',') -ceq 'Add-WriteZoneNote,Find-WriteZones,Get-RepAsymExcess,Get-TargetAsymWarn,Show-WriteCheckTable,Start-ImageWrite' -and $measX.Count -eq 0)
Chk 'X7' ($x7a -and $x7b) "mesure simple de l onglet sur les memes pistes : score moyen $($resM.Avg), cases de la couleur de la valeur mesuree, phrase de toujours, aucune asymetrie attendue ($x7a) ; Set-TrackAsymExpected appelee par : $($callX -join ', ') (rc12 : mesure jugee pour le lecteur cible, par son plan seulement : $measPlan) ; exces memorise ecrit ou lu par : $($useX -join ', ') ; les metriques d une piste n en lisent rien ($x7b)"
# Infobulle de la carte et couleur des lignes au journal
$resX.At = [datetime]::new(2026, 11, 11, 10, 0, 0)
$vX = @{ State = 'result'; Kind = 'check'; Reason = ''; At = $resX.At; Has = $true; Pass = 0; Drive = ''; Heads = ''; Revs = 0; NCyl = 0; RunText = ''; Res = $resX }
$tipX = @(([string](Get-QualityCardModel $vX).Tip) -split "`n")
$iSX = [array]::IndexOf($tipX, [string]$resX.ScoreText); $iAX = [array]::IndexOf($tipX, $expX5)
$colsX = @()
foreach ($lang in 'fr', 'en') {
    $script:Lang = $lang
    foreach ($s in @($sOk, $sNearLo, $sOffLo)) { $colsX += [string](Get-LogColor ((T "Contrôle après écriture : {0}") -f (Get-AsymSummaryText $s -For $forX))) }
}
$script:Lang = 'fr'
Chk 'X8' ($iSX -ge 0 -and $iAX -eq $iSX + 1 -and ($colsX -join ' ') -ceq 'std std std std std std') "infobulle de la carte (vraie Get-QualityCardModel) : phrase du jugement juste apres le texte du score (ligne $($iAX + 1) sur $($tipX.Count)) ; couleur au journal des trois jugements, en francais puis en anglais : $($colsX -join ' ') (texte courant attendu)"
$iRc4 = $t019.IndexOf('# --- rc4 :'); $badX = @()
foreach ($p in @(@($kOk, $eOk, 'conforme'), @($kNear, $eNear, 'proche'), @($kOff, $eOff, 'eloignee'), @($kTail, $eTail, 'part du score'), @($kTgt, $eTgt, 'infobulle'), @('Asym. attendue', 'Expected asym.', 'colonne 13'), @("Écart à l'attendu", 'Deviation from expected', 'colonne 14'))) {
    $ph1 = (@([regex]::Matches($p[0], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '')
    $ph2 = (@([regex]::Matches($p[1], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '')
    if (-not ([string]$script:I18n[$p[0]] -ceq $p[1]) -or $iRc4 -lt 0 -or $t019.IndexOf($p[0], [System.StringComparison]::Ordinal) -lt $iRc4 -or $ph1 -ne $ph2) { $badX += $p[2] }
}
Chk 'X9' ($badX.Count -eq 0) "sept textes du lot dans la section « rc4 » de 019, memes jalons : en defaut $(if ($badX.Count) { $badX -join ', ' } else { 'aucun' })"

# ---------------------------------------------------------------- Y : asymetrie attendue dans l onglet (R14)
"--- Y : asymetrie attendue dans l onglet (12.11 rc6, R14)"
# Fonctions de la carte (195) absentes de la source de la 12.10 : chargees a part, comme Get-RepAsymExcess
$fdY = @((Get-Ast (Join-Path $mods '195-fn-qualite-affichage.ps1')).FindAll({ param($x) $x -is $tFn -and @('Set-QualityCardRoom', 'Get-QualFitText', 'Update-QualityView', 'Render-QualityCard', 'Set-QualityRowsRoom', 'Set-QualityTableHeight') -contains $x.Name }, $false))
$defsY = @{}; foreach ($fd in $fdY) { $defsY[$fd.Name] = $fd.Extent.Text }
$genY = Join-Path $here 'gen-r14.ps1'
# 12.11 finale : Set-QualityRowsRoom (Y8) ; relecture : Set-QualityTableHeight (Y8, tableau dans un parent)
[System.IO.File]::WriteAllText($genY, (($defsY['Set-QualityCardRoom'], $defsY['Get-QualFitText'], $defsY['Set-QualityRowsRoom'], $defsY['Set-QualityTableHeight']) -join "`r`n`r`n") + "`r`n", $utf8Bom)
. $genY
# Y1 : ecart median en ns (constante du modele) : X5 (ecart +0,004 partout, cellule 2000 ns) : 4 ns ; $repH (tete 0 +0,004,
# tete 1 +0,024) : mediane de 4 et 24 = 14 ns ; exces de 60 ns (attendue 0,060, mesurees 0,034 et 0,044) : -21 ns
Reset-State
$null = Show-WriteCheckTable (New-CheckRepX @{ 0 = [int[]]@(60); 1 = [int[]]@(60) })
$resU = $script:LastRes; $colsU = @(@($lvAl.Columns) | ForEach-Object { "$($_.Text)/$($_.Width)" })
$rowU0 = @(@($lvAl.Items) | Where-Object { $_.SubItems[0].Text -ceq '0.0' })[0]; $rowU5 = @(@($lvAl.Items) | Where-Object { $_.SubItems[0].Text -ceq '5.0' })[0]
$sumX = Get-AsymSummary @((New-CheckRepX $null).State.Values | ForEach-Object { $_ })
# 12.11 rc7 (R16) : gain de chaque piste (AsymGain) : sans Rep.AsymGain, repli 1,7 (attendue 1,7 x 60 / 2000 = 0,051 ;
# ecarts -0,017 et -0,007 : -20 et -8,2 ns, mediane -14,1 ns) ; gains differents par tete (1,6 et 1,8 : attendues 0,024
# et 0,027, ecarts +0,010 et +0,017 : +12,5 et +18,9 ns, mediane +15,7 ns)
$repF = New-CheckRepX @{ 0 = [int[]]@(60); 1 = [int[]]@(60) }; $repF.Remove('AsymGain'); $null = Show-WriteCheckTable $repF; $sumF = Get-AsymSummary @($repF.State.Values)
$repG = New-CheckRepX @{ 0 = [int[]]@(30); 1 = [int[]]@(30) }; $repG.AsymGain = @{ 0 = 1.6; 1 = 1.8 }; $null = Show-WriteCheckTable $repG; $sumG = Get-AsymSummary @($repG.State.Values)
$y1b = ((Test-NearX $repF.State['0.0'].AsymGain 1.7) -and (Test-NearX $repF.State['0.0'].AsymExp 0.051) -and [math]::Abs([double]$sumF.GapNs - (-14.117647)) -lt 1e-5 -and
        (Test-NearX $repG.State['2.0'].AsymExp 0.024) -and (Test-NearX $repG.State['2.1'].AsymExp 0.027) -and [math]::Abs([double]$sumG.GapNs - ((12.5 + 18.888889) / 2)) -lt 1e-5)
$y1 = ((Test-NearX $sumH.GapNs 14.0) -and (Test-NearX (Get-AsymSummary @($repX.State.Values)).GapNs 4.0) -and -not $sumX.ContainsKey('GapNs') -and $y1b)
Chk 'Y1' $y1 "ecart median a l attendu en ns, ecart x cellule / g de chaque piste : gain 2 : $($sumH.GapNs) ns (14 attendu) ; sans gain memorise, repli 1,7 : $(([double]$sumF.GapNs).ToString('0.0', $inv)) ns (-14,1 attendu) ; gains 1,6 et 1,8 par tete : $(([double]$sumG.GapNs).ToString('0.0', $inv)) ns (+15,7 attendu) ($y1b) ; sans asymetrie attendue : aucun"
# Y2 : ligne de la carte (vraie Show-WriteCheckTable puis Get-AsymExpLine) : jugement, medianes signees, sens et taille
$wOk = "Lecteur cible Atelier 2 : asymétrie conforme à l'attendu (écart +0,004)"
$wOff = "Lecteur cible Atelier 2 : asymétrie éloignée de l'attendu (écart +0,014) ; disquette sur-compensée d'environ 14 ns"
$wOffS = "Asymétrie éloignée de l'attendu (écart +0,014) ; disquette sur-compensée pour le lecteur cible d'environ 14 ns"
$wU = "Lecteur cible Atelier 2 : asymétrie éloignée de l'attendu (écart -0,021) ; disquette sous-compensée d'environ 21 ns"
$sNearY = @{ N = 10; NExp = 10; Judge = 'near'; ExpMed = 0.051; MeasMed = 0.040; GapMed = -0.011; GapNs = -0.3 }
$y2a = ([string]$resX.AsymLine -ceq $wOk -and [string]$resX.AsymJudge -ceq 'ok' -and [string]$resX.AsymLineShort -ceq "Asymétrie conforme à l'attendu (écart +0,004)" -and [string]$resH.AsymLine -ceq $wOff -and [string]$resH.AsymLineShort -ceq $wOffS -and [string]$resH.AsymJudge -ceq 'off' -and [string]$resU.AsymLine -ceq $wU)
$y2b = ((Get-AsymExpLine $sNearY $forX) -ceq "Lecteur cible Atelier 2 : asymétrie proche de l'attendu (écart -0,011) ; disquette sous-compensée d'environ 1 ns" -and (Get-AsymExpLine $sNearY $forX -Compact) -ceq "Asymétrie proche de l'attendu (écart -0,011) ; disquette sous-compensée d'environ 1 ns" -and (Get-AsymExpLine $sNearY $null) -ceq '' -and (Get-AsymExpLine $sumX $forX) -ceq '' -and (Get-AsymExpLine $null $forX) -ceq '')
$y2c = ([string]$resL.AsymLine -ceq '' -and [string]$resL.AsymJudge -ceq '' -and -not $resM.ContainsKey('AsymLine') -and -not (([string]$resX.AsymLine + [string]$resH.AsymLine + $wU) -match 'score|lira|prédit'))
$script:Lang = 'en'
$y2d = ((Get-AsymExpLine $sumH $forX) -ceq 'Target drive Atelier 2: asymmetry far from the expected one (gap +0.014); disk over-compensated by about 14 ns' -and (Get-AsymExpLine $sumH $forX -Short) -ceq 'Asymmetry far from the expected one (gap +0.014); disk over-compensated for the target drive by about 14 ns' -and (Get-AsymExpLine $sNearY $forX -Short) -ceq 'Asymmetry close to the expected one (gap -0.011); disk under-compensated for the target drive by about 1 ns' -and (Get-AsymExpLine $sNearY $forX -Compact) -ceq 'Asymmetry close to the expected one (gap -0.011); disk under-compensated by about 1 ns' -and (Get-AsymExpLine $sumH $forX -Compact -Short) -ceq (Get-AsymExpLine $sumH $forX -Compact))
$script:Lang = 'fr'
Chk 'Y2' ($y2a -and $y2b -and $y2c -and $y2d) "ligne de la carte : « $wOk » ($y2a) ; « proche », taille au moins 1 ns, sans lecteur cible ou sans asymetrie attendue : rien ($y2b) ; controle sans exces memorise et mesure : aucune ligne, aucune prediction du lecteur cible ($y2c) ; anglais, formes longue et courte ($y2d)"
# Y3 : colonnes du tableau : en fin de ligne avec un exces memorise, retirees sans lui, par une mesure et a la reinitialisation
$base10 = 'Piste/60 État/222 Erreurs/60 Trous/60 Stab/60 Jitter ns/60 Score/60 vs réf/60 Asym./60 Cell ns/60'; $base12 = $base10 + ' Tous ns/60 1/1000 ns/60'   # 12.15 rc3 : deux colonnes de plus, les dernieres
$y3a = (($colsU -join ' ') -ceq ($base10 + ' Attendue/80 Écart/70 Tous ns/60 1/1000 ns/60') -and (@(0..11 | ForEach-Object { $rowU0.SubItems[$_].Text })[10, 11] -join ' ') -ceq '+0,060 -0,026' -and ($rowU5.SubItems.Count -eq 14) -and ($rowU5.SubItems[10].Text + ' ' + $rowU5.SubItems[11].Text) -ceq '- -' -and @(@($lvAl.Items) | Where-Object { $_.SubItems.Count -ne 14 }).Count -eq 0)
$null = Show-WriteCheckTable (New-CheckRepX $null)
$y3b = ((@(@($lvAl.Columns) | ForEach-Object { "$($_.Text)/$($_.Width)" }) -join ' ') -ceq $base12 -and @(@($lvAl.Items) | Where-Object { $_.SubItems.Count -ne 12 }).Count -eq 0)
$null = Show-WriteCheckTable (New-CheckRepX @{ 0 = [int[]]@(30); 1 = [int[]]@(40) }); $nAfterX = $lvAl.Columns.Count
$null = Show-WriteCheckTable (New-CheckRepX @{ 0 = [int[]]@(30); 1 = [int[]]@(40) }); $nAgain = $lvAl.Columns.Count
$script:FakeScp[$script:AlignTmp] = $trX
$null = Invoke-AlignAnalysis
$y3c = ($nAfterX -eq 14 -and $nAgain -eq 14 -and $lvAl.Columns.Count -eq 12 -and ((@(@($lvAl.Columns) | ForEach-Object { "$($_.Text)/$($_.Width)" }) -join ' ') -ceq $base12))
Set-AlExpColumns $true; Set-AlExpColumns $false
$y3d = ($lvAl.Columns.Count -eq 12 -and [regex]::IsMatch($s530, '\$lvAl\.Items\.Clear\(\); Set-AlExpColumns \$false'))
Chk 'Y3' ($y3a -and $y3b -and $y3c -and $y3d) "colonnes « Attendue » et « Écart » juste avant les deux dernieres (attendue, ecart signes ; piste absente « - ») ($y3a) ; controle sans exces : colonnes de toujours ($y3b) ; deux controles de suite : $nAfterX puis $nAgain colonnes, puis mesure : $($lvAl.Columns.Count) ($y3c) ; retrait idempotent et au bouton Reinitialiser de 530 ($y3d)"
# Y4 : carte (vraie Get-QualityCardModel) : ligne et encre du jugement ; grise et perimee ; mesure : aucune
$cY = Get-QualityCardModel $vX
$vH = @{} + $vX; $resH.At = $resX.At; $vH.Res = $resH; $cH = Get-QualityCardModel $vH
$vS = @{} + $vH; $vS.State = 'stale'; $vS.Reason = 'written'; $cS = Get-QualityCardModel $vS
$resM.At = $resX.At; $vM = @{} + $vX; $vM.Kind = 'measure'; $vM.Res = $resM; $cM = Get-QualityCardModel $vM
$y4 = ([string]$cY.Line3 -ceq $wOk -and $cY.Line3Ink.ToArgb() -eq (Get-QualInk 0).ToArgb() -and [string]$cH.Line3 -ceq $wOff -and [string]$cH.Line3Short -ceq $wOffS -and $cH.Line3Ink.ToArgb() -eq (Get-QualInk 3).ToArgb() -and
       [string]$cS.Line3 -ceq $wOff -and $cS.Line3Ink.ToArgb() -eq (Get-QualDimInk).ToArgb() -and [string]$cM.Line3 -ceq '' -and ([string]$cH.Access).EndsWith($wOff) -and -not ([string]$cM.Access).Contains('attendu') -and [string]$cH.State -ceq [string]$cY.State)
Chk 'Y4' $y4 "carte du controle : ligne « conforme » en vert, « eloignee » en rouge, grisee si perimee, reprise par le nom accessible ; mesure : aucune ligne ; etat (COPIE SAINE...) inchange"
# Y5 : place de la ligne : la carte grandit, la ligne du guide et le tableau descendent (bas du tableau fixe) ; positions de
# toujours (530) sans elle
$pos = @{}
foreach ($n in 'pnlQualCard', 'lblAlReco', 'lvAl') { $mm = [regex]::Match($s530, "\`$$n\.Location = '(\d+),(\d+)'; \`$$n\.Size = '(\d+),(\d+)'"); if ($mm.Success) { $pos[$n] = @([int]$mm.Groups[2].Value, [int]$mm.Groups[4].Value) } }
$y5 = $false; $y5d = 'positions introuvables dans 530'
if ($pos.Count -eq 3) {
    $lvKeep = $lvAl
    $pnlQualCard = New-Object System.Windows.Forms.Panel; $pnlQualCard.Top = $pos.pnlQualCard[0]; $pnlQualCard.Height = $pos.pnlQualCard[1]
    $lblAlReco = New-Object System.Windows.Forms.Label; $lblAlReco.Top = $pos.lblAlReco[0]; $lblAlReco.Height = $pos.lblAlReco[1]
    $lvAl = New-Object System.Windows.Forms.ListView; $lvAl.Top = $pos.lvAl[0]; $lvAl.Height = $pos.lvAl[1]
    $script:QualCardRoom = 0
    $snap = { "$($pnlQualCard.Top)/$($pnlQualCard.Height) $($lblAlReco.Top) $($lvAl.Top)/$($lvAl.Height)/$($lvAl.Bottom)" }
    $p0 = & $snap; Set-QualityCardRoom $false; $p1 = & $snap; Set-QualityCardRoom $true; $p2 = & $snap; Set-QualityCardRoom $true; $p3 = & $snap; Set-QualityCardRoom $false; $p4 = & $snap
    $bot = $pos.lvAl[0] + $pos.lvAl[1]
    $want2 = "$($pos.pnlQualCard[0])/$($pos.pnlQualCard[1] + 20) $($pos.lblAlReco[0] + 20) $($pos.lvAl[0] + 20)/$($pos.lvAl[1] - 20)/$bot"
    $y5 = ($p1 -ceq $p0 -and $p2 -ceq $want2 -and $p3 -ceq $p2 -and $p4 -ceq $p0 -and [int]$script:QualCardLine3H -eq 20 -and
           [regex]::IsMatch($defsY['Update-QualityView'], 'Get-QualityCardModel \$script:QualView\s+Set-QualityCardRoom \(\[bool\]\$script:QualCard\.Line3\)') -and
           $pos.pnlQualCard[0] + $pos.pnlQualCard[1] + 20 -le $pos.lblAlReco[0] + 20)
    $y5d = "sans ligne : $p0 (inchange : $($p1 -ceq $p0)) ; avec : $p2 ($want2 attendu) ; deuxieme appel : inchange ; retour : $p4"
    $lvAl = $lvKeep; $pnlQualCard = $null; $lblAlReco = $null; $script:QualCardRoom = 0
}
Chk 'Y5' $y5 $y5d
# Y6 : textes entiers a la taille par defaut : ligne de la carte (police et largeur lues dans 195 et 530), en francais et en
# anglais ; nom de lecteur long : forme courte ; en-tetes et cases des colonnes (polices de 500, largeurs de Set-AlExpColumns)
$mCard = [regex]::Match($s530, "\`$pnlQualCard\.Size = '(\d+),")
$okSrc = ($mCard.Success -and $defsY['Render-QualityCard'] -match "\`$fSmall = Get-QualFont 'Segoe UI' 8\.25" -and $defsY['Render-QualityCard'] -match 'Get-QualFitText \$m\.Line3 \$m\.Line3Short \$fSmall \(\$w - 22\) \$m\.Line3More')
$y6 = $false; $y6d = 'police ou largeur de la carte introuvable'
if ($okSrc) {
    $avail = [int]$mCard.Groups[1].Value - 22
    $fS = New-Object System.Drawing.Font('Segoe UI', [single]8.25)
    $tfY = [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::SingleLine
    $wid = { param($s) [System.Windows.Forms.TextRenderer]::MeasureText($s, $fS, (New-Object System.Drawing.Size(32000, 100)), $tfY).Width }
    $sW = @{ N = 160; NExp = 160; Judge = 'off'; ExpMed = -0.123; MeasMed = -0.456; GapNs = 128.4 }
    $forW = @{ Target = 'Lecteur B-235'; Src = 'Banc 1' }; $forL = @{ Target = ('Lecteur au nom vraiment très long ' * 2); Src = 'Banc 1' }
    $worstL = 0; $worstS = 0; $longPick = @(); $zoneCut = @(); $zoneLost = @()
    foreach ($lang in 'fr', 'en') {
        $script:Lang = $lang
        foreach ($g in 128.4, -128.4) {
            $sW.GapNs = $g
            $lw = & $wid (Get-AsymExpLine $sW $forW); if ($lw -gt $worstL) { $worstL = $lw }
            $sl = Get-AsymExpLine $sW $forL -Short; $swd = & $wid $sl; if ($swd -gt $worstS) { $worstS = $swd }
            if ((Get-QualFitText (Get-AsymExpLine $sW $forL) $sl $fS $avail) -cne $sl) { $longPick += "$lang/$g" }
            # Relecture rc7 (R16) : zones corrigees a la suite (formes de Show-WriteCheckTable, 170) : la forme retenue tient.
            # Rendu de la rc8 : forme compacte avec les zones avant la forme courte sans elles : le nombre de zones reste sur
            # la carte, nom du lecteur cible court ou long
            $zt = (T ' ; zones corrigées : {0} sur {1}') -f '10', '10'
            foreach ($fz in $forW, $forL) {
                $sb = Get-AsymExpLine $sW $fz -Short
                $zPick = Get-QualFitText ((Get-AsymExpLine $sW $fz) + $zt) ($sb + $zt) $fS $avail @(((Get-AsymExpLine $sW $fz -Compact) + $zt), $sb)
                if ((& $wid $zPick) -gt $avail) { $zoneCut += "$lang/$g" }
                if (-not $zPick.EndsWith($zt)) { $zoneLost += "$lang/$g/$(([string]$fz.Target).Length)" }
            }
        }
    }
    $script:Lang = 'fr'
    $mB = [regex]::Match($s500, "\`$bold\s*=\s*New-Object System\.Drawing\.Font\('([^']+)',\s*([0-9.]+),\s*\[System\.Drawing\.FontStyle\]::Bold\)")
    $mWc = [regex]::Matches($defsNew['Set-AlExpColumns'], "Columns\.Insert\(\d+, \(T '([^']+)'\),\s*(\d+)\)")
    $cutC = @()
    if ($mB.Success -and $mF.Success -and $mWc.Count -eq 2) {
        $fB = New-Object System.Drawing.Font($mB.Groups[1].Value, [single][double]::Parse($mB.Groups[2].Value, $inv), [System.Drawing.FontStyle]::Bold)
        $fM = New-Object System.Drawing.Font($mF.Groups[1].Value, [single][double]::Parse($mF.Groups[2].Value, $inv))
        $bmp = New-Object System.Drawing.Bitmap(200, 40); $gr = [System.Drawing.Graphics]::FromImage($bmp)
        foreach ($mc in $mWc) {
            $cw = [int]$mc.Groups[2].Value - 8
            foreach ($lang in 'fr', 'en') { $script:Lang = $lang; $h = (T $mc.Groups[1].Value); if ($gr.MeasureString($h, $fB, 1000, (Get-QualSf 'hcenter')).Width -gt $cw) { $cutC += $h } }
            foreach ($v in '+0,123', '-0,456', '+0.123') { if ($gr.MeasureString($v, $fM, 1000, (Get-QualSf 'center')).Width -gt $cw) { $cutC += $v } }
        }
        $script:Lang = 'fr'; $gr.Dispose(); $bmp.Dispose(); $fB.Dispose(); $fM.Dispose()
    } else { $cutC += 'polices ou colonnes introuvables' }
    $y6 = ($worstL -le $avail -and $worstS -le $avail -and $longPick.Count -eq 0 -and $cutC.Count -eq 0 -and $zoneCut.Count -eq 0 -and $zoneLost.Count -eq 0)
    $y6d = "ligne de la carte, lecteur « Lecteur B-235 », valeurs a 3 decimales et 128 ns, francais et anglais : $worstL px ; forme courte : $worstS px ; pour $avail px utiles ; nom long : forme courte retenue (en defaut : $(if ($longPick.Count) { $longPick -join ' ' } else { 'aucun' })) ; avec « zones corrigees : 10 sur 10 » : forme retenue entiere (en defaut : $(if ($zoneCut.Count) { $zoneCut -join ' ' } else { 'aucun' })), nombre de zones sur la carte, nom court ou long (en defaut : $(if ($zoneLost.Count) { $zoneLost -join ' ' } else { 'aucun' })) ; en-tetes et cases des colonnes coupes : $(if ($cutC.Count) { $cutC -join ', ' } else { 'aucun' })"
    $fS.Dispose()
}
Chk 'Y6' $y6 $y6d
# Y7 : table I18n : textes du lot dans la section « rc6 » R14 de 019, memes jalons
$iRc6 = $t019.IndexOf('# --- rc6 : asymetrie attendue'); $badY = @()
foreach ($p in @(
    @("Lecteur cible {0} : asymétrie conforme à l'attendu (écart {1})", 'Target drive {0}: asymmetry as expected (gap {1})'),
    @("Lecteur cible {0} : asymétrie proche de l'attendu (écart {1})", 'Target drive {0}: asymmetry close to the expected one (gap {1})'),
    @("Lecteur cible {0} : asymétrie éloignée de l'attendu (écart {1})", 'Target drive {0}: asymmetry far from the expected one (gap {1})'),
    @("Asymétrie conforme à l'attendu (écart {0})", 'Asymmetry as expected (gap {0})'),
    @("Asymétrie proche de l'attendu (écart {0})", 'Asymmetry close to the expected one (gap {0})'),
    @("Asymétrie éloignée de l'attendu (écart {0})", 'Asymmetry far from the expected one (gap {0})'),
    @("disquette sous-compensée d'environ {0} ns", 'disk under-compensated by about {0} ns'), @("disquette sur-compensée d'environ {0} ns", 'disk over-compensated by about {0} ns'),
    @("disquette sous-compensée pour le lecteur cible d'environ {0} ns", 'disk under-compensated for the target drive by about {0} ns'),
    @("disquette sur-compensée pour le lecteur cible d'environ {0} ns", 'disk over-compensated for the target drive by about {0} ns'),
    @('{0} ; {1}', '{0}; {1}'), @('Attendue', 'Expected'), @('Écart', 'Gap'))) {
    $ph1 = (@([regex]::Matches($p[0], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '')
    $ph2 = (@([regex]::Matches($p[1], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '')
    $at = $t019.IndexOf("I18n[" + $(if ($p[0].Contains("'")) { '"' + $p[0] + '"' } else { "'" + $p[0] + "'" }) + "]", [System.StringComparison]::Ordinal)
    if (-not ([string]$script:I18n[$p[0]] -ceq $p[1]) -or $iRc6 -lt 0 -or $at -lt $iRc6 -or $ph1 -ne $ph2) { $badY += $p[0] }
}
Chk 'Y7' ($badY.Count -eq 0) "treize textes du lot dans la section « rc6 » (R14) de 019, memes jalons : en defaut $(if ($badY.Count) { $badY -join ' | ' } else { 'aucun' })"
# Y8 (12.11 finale, affichage) : colonnes « Asym. », « Attendue » et « Ecart » affichees juste apres « Etat » (ordre
# d affichage seulement : index, cases et largeurs inchanges), ordre de toujours sans elles et apres deux ajouts ; rangee
# du guide et ligne $lblAlReco reservees seulement quand elles servent (vraie Set-QualityRowsRoom, composee avec la vraie
# Set-QualityCardRoom ; positions et hauteurs lues dans 530, vrais controles jamais affiches) : bas du tableau fixe
$dispOrd = { (@(@($lvAl.Columns) | Sort-Object { $_.DisplayIndex } | ForEach-Object { $_.Text }) -join ' ') }
Reset-State
$null = Show-WriteCheckTable (New-CheckRepX @{ 0 = [int[]]@(60); 1 = [int[]]@(60) })
$o12 = & $dispOrd; Set-AlExpColumns $true; $o12b = & $dispOrd
$i12 = (@(@($lvAl.Columns) | ForEach-Object { $_.Text }) -join ' ')
$null = Show-WriteCheckTable (New-CheckRepX $null); $o10 = & $dispOrd
$idx10 = (@(@($lvAl.Columns) | ForEach-Object { "$($_.Index)=$($_.DisplayIndex)" }) -join ' ')
$y8a = ($o12 -ceq 'Piste État Asym. Attendue Écart Erreurs Trous Stab Jitter ns Score vs réf Cell ns Tous ns 1/1000 ns' -and $o12b -ceq $o12 -and
        $i12 -ceq 'Piste État Erreurs Trous Stab Jitter ns Score vs réf Asym. Cell ns Attendue Écart Tous ns 1/1000 ns' -and
        $o10 -ceq 'Piste État Erreurs Trous Stab Jitter ns Score vs réf Asym. Cell ns Tous ns 1/1000 ns' -and $idx10 -ceq '0=0 1=1 2=2 3=3 4=4 5=5 6=6 7=7 8=8 9=9 10=10 11=11')
$posR = @{}
foreach ($n in 'pnlQualCard', 'lblAlReco', 'lvAl') { $mm = [regex]::Match($s530, "\`$$n\.Location = '(\d+),(\d+)'; \`$$n\.Size = '(\d+),(\d+)'"); if ($mm.Success) { $posR[$n] = @([int]$mm.Groups[2].Value, [int]$mm.Groups[4].Value) } }
$mRow = [regex]::Match($s530, '\$script:AlGuideRowH = (\d+); \$script:AlBannerRowH = (\d+)')
$y8b = $false; $y8d = 'positions ou hauteurs de rangee introuvables dans 530'
if ($posR.Count -eq 3 -and $mRow.Success -and $defsY['Set-QualityRowsRoom']) {
    $gR = [int]$mRow.Groups[1].Value; $bR = [int]$mRow.Groups[2].Value
    $lvKeep = $lvAl
    $pnlQualCard = New-Object System.Windows.Forms.Panel; $pnlQualCard.Top = $posR.pnlQualCard[0]; $pnlQualCard.Height = $posR.pnlQualCard[1]
    $lblAlReco = New-Object System.Windows.Forms.Label; $lblAlReco.Top = $posR.lblAlReco[0]; $lblAlReco.Height = $posR.lblAlReco[1]; $lblAlReco.Visible = $false
    $lvAl = New-Object System.Windows.Forms.ListView; $lvAl.Top = $posR.lvAl[0]; $lvAl.Height = $posR.lvAl[1]
    $chkAlGuide = New-Object System.Windows.Forms.CheckBox
    $script:QualCardRoom = 0; $script:AlGuideRowH = $gR; $script:AlBannerRowH = $bR; $script:AlGuideRoom = 0; $script:AlBannerRoom = 0
    $snapR = { "$($pnlQualCard.Top)/$($pnlQualCard.Height) $($lblAlReco.Top)/$([int]$lblAlReco.Visible) $($lvAl.Top)/$($lvAl.Height)/$($lvAl.Bottom)" }
    $c0 = $posR.pnlQualCard[0]; $ch = $posR.pnlQualCard[1]; $r0 = $posR.lblAlReco[0]; $v0 = $posR.lvAl[0]; $bot = $posR.lvAl[0] + $posR.lvAl[1]
    $r = @()
    $r += & $snapR; Set-QualityRowsRoom; $r += & $snapR                                                          # 0, 1 : rien
    $lblAlReco.Visible = $true; $lblAlReco.Text = 'bandeau fictif'; Set-QualityRowsRoom; $r += & $snapR          # 2 : bandeau
    $chkAlGuide.Checked = $true; Set-QualityRowsRoom; $r += & $snapR                                             # 3 : guide
    Set-QualityCardRoom $true; $r += & $snapR                                                                    # 4 : ligne 3
    $chkAlGuide.Checked = $false; Set-QualityRowsRoom; $r += & $snapR                                            # 5 : bandeau seul
    $lblAlReco.Text = ''; Set-QualityRowsRoom; $r += & $snapR                                                    # 6 : texte efface
    Set-QualityRowsRoom; $r += & $snapR                                                                          # 7 : second appel
    Set-QualityCardRoom $false; $r += & $snapR                                                                   # 8 : retour
    $want = @("$c0/$ch $r0/0 $v0/$($bot - $v0)/$bot", "$c0/$ch $r0/0 $v0/$($bot - $v0)/$bot",
              "$c0/$ch $r0/1 $($v0 + $bR)/$($bot - $v0 - $bR)/$bot",
              "$($c0 + $gR)/$ch $($r0 + $gR)/1 $($v0 + $gR + $bR)/$($bot - $v0 - $gR - $bR)/$bot",
              "$($c0 + $gR)/$($ch + 20) $($r0 + $gR + 20)/1 $($v0 + $gR + $bR + 20)/$($bot - $v0 - $gR - $bR - 20)/$bot",
              "$c0/$($ch + 20) $($r0 + 20)/1 $($v0 + $bR + 20)/$($bot - $v0 - $bR - 20)/$bot",
              "$c0/$($ch + 20) $($r0 + 20)/0 $($v0 + 20)/$($bot - $v0 - 20)/$bot", "$c0/$($ch + 20) $($r0 + 20)/0 $($v0 + 20)/$($bot - $v0 - 20)/$bot",
              "$c0/$ch $r0/0 $v0/$($bot - $v0)/$bot")
    $bad = @(); for ($i = 0; $i -lt $want.Count; $i++) { if ($r[$i] -cne $want[$i]) { $bad += "$i : $($r[$i]) (attendu $($want[$i]))" } }
    # Places de 530 : tableau 4 px sous la carte ; ligne 3 px sous la carte, tableau 4 px sous elle quand elle sert
    $gaps = ($v0 -eq $c0 + $ch + 4 -and $r0 -ge $c0 + $ch + 3 -and $r0 + $posR.lblAlReco[1] + 4 -eq $v0 + $bR)
    $y8b = ($bad.Count -eq 0 -and $gaps -and $script:AlGuideRoom -eq 0 -and $script:AlBannerRoom -eq 0)
    $y8d = "sequence : $($r -join ' | ') ; ecarts a l attendu : $(if ($bad.Count) { $bad -join ' ; ' } else { 'aucun' }) ; ecarts de 530 ($gaps)"
    # Relecture de la version finale : tableau dans un onglet fictif (parent de bas + marge, marge lue dans 530) et ancre en
    # bas comme dans 530 : guide et ligne 3, onglet trop court (hauteur 0, jamais negative), guide decoche, onglet rendu
    # (Set-QualityTableHeight, comme au changement de taille de l onglet), ligne 3 retiree : marge du bas toujours retrouvee
    $mGap = [regex]::Match($s530, '\$script:AlTableBottomGap = (\d+)')
    $y8c = $false
    if ($mGap.Success -and $defsY['Set-QualityTableHeight'] -and $s530.Contains('$tabAl.Add_Resize({ Set-QualityTableHeight })')) {
        $gap = [int]$mGap.Groups[1].Value; $script:AlTableBottomGap = $gap
        $pnlQualCard.Top = $c0; $pnlQualCard.Height = $ch; $lblAlReco.Top = $r0; $lblAlReco.Visible = $false; $lvAl.Top = $v0; $lvAl.Height = $bot - $v0
        $script:QualCardRoom = 0; $script:AlGuideRoom = 0; $script:AlBannerRoom = 0
        $pR = New-Object System.Windows.Forms.Panel; $pR.Size = New-Object System.Drawing.Size(792, ($bot + $gap))
        $lvAl.Anchor = 'Top,Bottom,Left,Right'; $pR.Controls.AddRange(@($pnlQualCard, $lblAlReco, $lvAl))
        $snapP = { "$($lvAl.Top)/$($lvAl.Height)/$($pR.ClientSize.Height - $lvAl.Bottom)" }
        $t1 = $v0 + $gR + $bR + 20
        $q = @()
        $chkAlGuide.Checked = $true; Set-QualityRowsRoom; Set-QualityCardRoom $true; $q += & $snapP                  # guide et ligne 3
        $pR.Height = $t1 - 10; Set-QualityTableHeight; $q += & $snapP                                               # onglet trop court
        $chkAlGuide.Checked = $false; Set-QualityRowsRoom; $q += & $snapP                                           # guide decoche
        $pR.Height = $bot + $gap; Set-QualityTableHeight; $q += & $snapP                                            # onglet rendu
        Set-QualityCardRoom $false; $q += & $snapP                                                                  # ligne 3 retiree
        $wq = @("$t1/$($bot - $t1)/$gap", "$t1/0/-10", "$($v0 + 20)/$($t1 - 10 - $gap - $v0 - 20)/$gap", "$($v0 + 20)/$($bot - $v0 - 20)/$gap", "$v0/$($bot - $v0)/$gap")
        $y8c = (($q -join ' | ') -ceq ($wq -join ' | '))
        $y8d += " ; dans un onglet (marge $gap px) : $($q -join ' | ') (attendu $($wq -join ' | '))"
        $pR.Controls.Clear(); $pR.Dispose()
    } else { $y8d += ' ; marge du bas (AlTableBottomGap), Set-QualityTableHeight ou Resize de l onglet introuvables' }
    $y8b = ($y8b -and $y8c)
    $lvAl = $lvKeep; $pnlQualCard = $null; $lblAlReco = $null; $chkAlGuide = $null; $script:QualCardRoom = 0; $script:AlGuideRoom = 0; $script:AlBannerRoom = 0
}
Chk 'Y8' ($y8a -and $y8b) "ordre d affichage : controle pour un lecteur cible « $o12 » (index « $i12 ») ; sans exces « $o10 » ($idx10) ($y8a) ; rangees reservees : $y8d"
# Y9 (relecture de la version finale) : colonnes des nombres elargies a leur plus longue case (vraie Set-AlNumColumnWidths,
# 195), au moins les largeurs de 530 ($script:AlColMin, pose par 530) ; police des cases lue dans 500. Score de 1 650 et
# erreurs de 1 234,5 (separateur des milliers insecable), stabilite de 12345 : cases entieres (texte + 26 px pour « Score »,
# son icone ; + 8 px sinon) ; colonne « Etat » inchangee ; valeurs ordinaires : largeurs de 530 de nouveau ; sans AlColMin :
# rien. Largeurs fictives de 530 (celles du lot d affichage)
$y9 = $false; $y9d = 'police du tableau (500), fonction (195) ou minimum (530) introuvable'
if ($mF.Success -and $defsX['Set-AlNumColumnWidths'] -and $s530.Contains('$script:AlColMin = @(@($lvAl.Columns)')) {
    $lvK9 = $lvAl
    $lvAl = New-Object System.Windows.Forms.ListView; $lvAl.View = 'Details'
    $lvAl.Font = New-Object System.Drawing.Font($mF.Groups[1].Value, [single][double]::Parse($mF.Groups[2].Value, $inv))
    $min9 = @(50, 162, 56, 54, 46, 56, 56, 62, 64, 56)
    foreach ($i in 0..9) { [void]$lvAl.Columns.Add("c$i", $min9[$i]) }
    $nb9 = [string][char]0x00A0
    $big = @('0.0', 'CRITIQUE', ('1' + $nb9 + '234,5'), '0,0', '12345', '45', ('1' + $nb9 + '650'), '-', '+0,012', ('2' + $nb9 + '000'))
    $it9 = New-Object System.Windows.Forms.ListViewItem($big[0]); foreach ($v in $big[1..9]) { [void]$it9.SubItems.Add($v) }; [void]$lvAl.Items.Add($it9)
    $script:AlColMin = $null; Set-AlNumColumnWidths; $w0 = @(@($lvAl.Columns) | ForEach-Object { $_.Width }) -join ','
    $script:AlColMin = $min9; Set-AlNumColumnWidths; $w1 = @(@($lvAl.Columns) | ForEach-Object { $_.Width })
    $bmp9 = New-Object System.Drawing.Bitmap(1, 1); $g9 = [System.Drawing.Graphics]::FromImage($bmp9)
    $fit = @(foreach ($i in 2..9) { $pad = $(if ($i -eq 6) { 26 } else { 8 }); [bool]($g9.MeasureString($big[$i], $lvAl.Font, 10000, (Get-QualSf 'center')).Width -le $w1[$i] - $pad) })
    $g9.Dispose(); $bmp9.Dispose()
    $lvAl.Items.Clear()
    $small = @('0.0', 'SAIN', '12,5', '0,0', '3', '45', '99', '-', '+0,012', ('2' + $nb9 + '000'))
    $it9 = New-Object System.Windows.Forms.ListViewItem($small[0]); foreach ($v in $small[1..9]) { [void]$it9.SubItems.Add($v) }; [void]$lvAl.Items.Add($it9)
    Set-AlNumColumnWidths; $w2 = @(@($lvAl.Columns) | ForEach-Object { $_.Width }) -join ','
    $y9 = ($w0 -ceq ($min9 -join ',') -and @($fit | Where-Object { -not $_ }).Count -eq 0 -and $w1[6] -gt 56 -and $w1[2] -gt 56 -and $w1[4] -gt 46 -and $w1[1] -eq 162 -and $w2 -ceq ($min9 -join ','))
    $y9d = "sans AlColMin : $w0 ; score 1 650, erreurs 1 234,5, stabilite 12345 : $($w1 -join ',') (cases entieres : $(@($fit | Where-Object { $_ }).Count) sur 8) ; valeurs ordinaires : $w2"
    $lvAl.Dispose(); $lvAl = $lvK9; $script:AlColMin = $null
}
Chk 'Y9' $y9 "colonnes des nombres a leur plus longue case, au moins les largeurs de 530 : $y9d"
# Y10 : 12.14 (version finale, rendu hors ecran) : rangee du guide et ligne de la reference (positions lues dans 530,
# police de la fenetre lue dans 500, cle du texte de la position lue dans 190, vraie Set-AlTargetLayout de 195 sur de vrais
# controles jamais affiches). Texte de la position le plus long (position et meilleure position -10, score 9999), en
# francais et en anglais : entier entre le dernier bouton du guide et x = 778, bord droit d « Exporter le tableau » dans 530
# (page a la largeur minimale de la fenetre) ; champ de la pause hors de la rangee du guide, avec son libelle entier ;
# places posees par Set-AlTargetLayout (attendus a la main) : bouton a x = 653 et 143 px de large (elargi par
# Fit-ControlText) -> champ a 653 - 6 - 45 = 602, libelle a 602 - 2 - 76 = 524. Decision de l auteur du 12/12/2026 : la
# case du lecteur cible est masquee avec le guide (Y11) ; sans le guide, son texte est entier (largeur preferee, police
# de 500), en francais et en anglais, fenetre de 964 px (bouton a x = 653 : case de 440 a 645 au plus) et de 1000 px
# (bouton a 653 + 36 = 689 : case jusqu a 681 au plus), taille fixe, y = 78
# Y11 : vraie Update-AlTargetUi (195) avec la vraie Set-AlTargetLayout, Get-TargetDrive bouchon (lecteur cible « BETA »
# ou aucun) : etats Visible/Enabled/Checked (1 = vrai) attendus a la main : lecteur cible sans guide 111 ; guide 001
# (masquee, coche garde) ; guide quitte 111 (coche retrouve) ; sans lecteur cible, guide 001 puis sans guide 011 ;
# decochee : guide 000, sans guide 110. La mesure en mode guide n est jamais jugee pour le lecteur cible (190, lu dans
# la source). Y12 : lecture de 530 (AST) : la case du guide montre et masque le champ de la pause ET son libelle ; tous
# deux, la case du lecteur cible et la case du guide sont ajoutes a la page (AddRange de $tabAl)
$y10 = $false; $y10d = 'positions de 530, police de 500, cle de 190 ou Set-AlTargetLayout de 195 introuvables'
$y11 = $false; $y11d = 'non joue (Y10 sans ses entrees)'
$s190y = [System.IO.File]::ReadAllText((Join-Path $mods '190-fn-qualite-alignement.ps1'))
$mPosY = [regex]::Match($s530, "\`$lblAlPos\.Location = '(\d+),(\d+)'; \`$lblAlPos\.AutoSize = \`$true")
$mMinY = [regex]::Match($s530, "\`$btnAlMinus\.Location = '(\d+),(\d+)'; \`$btnAlMinus\.Size = '(\d+),(\d+)'")
$mExpY = [regex]::Match($s530, "\`$btnAlExport\.Location = '(\d+),(\d+)'; \`$btnAlExport\.Size = '(\d+),(\d+)'")
$mNumY = [regex]::Match($s530, "\`$numAlPause\.Location = '(\d+),(\d+)'; \`$numAlPause\.Width = (\d+)")
$mLblY = [regex]::Match($s530, "\`$lblAlPause\.Text = \(T '([^']+)'\); \`$lblAlPause\.Location = '(\d+),(\d+)'; \`$lblAlPause\.Size = '(\d+),(\d+)'")
$mFntY = [regex]::Match($s500, "\`$form\.Font = New-Object System\.Drawing\.Font\('([^']+)',\s*([0-9.]+)\)")
$mKeyY = [regex]::Match($s190y, '\$lblAlPos\.Text = \(\(T "([^"]+)"\)')
$fdT = @((Get-Ast (Join-Path $mods '195-fn-qualite-affichage.ps1')).FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Set-AlTargetLayout' }, $false))
if ($mPosY.Success -and $mMinY.Success -and $mExpY.Success -and $mNumY.Success -and $mLblY.Success -and $mFntY.Success -and $mKeyY.Success -and $fdT.Count -eq 1) {
    $fY = New-Object System.Drawing.Font($mFntY.Groups[1].Value, [single][double]::Parse($mFntY.Groups[2].Value, $inv))
    $posX = [int]$mPosY.Groups[1].Value; $posY = [int]$mPosY.Groups[2].Value
    $minR = [int]$mMinY.Groups[1].Value + [int]$mMinY.Groups[3].Value; $rowY = [int]$mMinY.Groups[2].Value
    $expR = [int]$mExpY.Groups[1].Value + [int]$mExpY.Groups[3].Value
    $wTxt = @(); $wLbl = @()
    foreach ($lang in 'fr', 'en') {
        $script:Lang = $lang
        $wTxt += [System.Windows.Forms.TextRenderer]::MeasureText(((T $mKeyY.Groups[1].Value) -f '-10', '-10', '9999'), $fY).Width
        $wLbl += [System.Windows.Forms.TextRenderer]::MeasureText((T $mLblY.Groups[1].Value), $fY).Width
    }
    $script:Lang = 'fr'
    $a10 = ($posX -ge $minR + 4 -and $posY -ge $rowY -and @($wTxt | Where-Object { $posX + $_ -gt $expR }).Count -eq 0)
    $b10 = ([int]$mNumY.Groups[2].Value + 25 -le $rowY -and [int]$mLblY.Groups[5].Value + [int]$mLblY.Groups[3].Value -le $rowY -and @($wLbl | Where-Object { $_ -gt [int]$mLblY.Groups[4].Value }).Count -eq 0)
    $genT = Join-Path $here 'gen-y10.ps1'
    $fdU = @((Get-Ast (Join-Path $mods '195-fn-qualite-affichage.ps1')).FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Update-AlTargetUi' }, $false))
    [System.IO.File]::WriteAllText($genT, $fdT[0].Extent.Text + "`r`n" + $fdU[0].Extent.Text + "`r`n", $utf8Bom)
    . $genT
    $keep10 = @($chkAlTarget, $lblAlRef, $btnAlExport, $numAlPause, $lblAlPause, $chkAlGuide)
    $btnAlExport = New-Object System.Windows.Forms.Button; $btnAlExport.SetBounds(653, 72, 143, 29)
    $lblAlRef = New-Object System.Windows.Forms.Label; $lblAlRef.AutoSize = $false; $lblAlRef.SetBounds(10, 80, 108, 17)
    $chkAlTarget = New-Object System.Windows.Forms.CheckBox; $chkAlTarget.Font = $fY; $chkAlTarget.AutoSize = $true
    $numAlPause = New-Object System.Windows.Forms.NumericUpDown; $numAlPause.Width = 45
    $lblAlPause = New-Object System.Windows.Forms.Label; $lblAlPause.AutoSize = $false; $lblAlPause.Size = New-Object System.Drawing.Size(76, 21)
    $chkAlGuide = New-Object System.Windows.Forms.CheckBox; $chkAlGuide.Checked = $true
    Set-AlTargetLayout
    $g10 = "$($numAlPause.Left) $($lblAlPause.Left)"
    # Sans le guide : texte entier de la case, francais et anglais, fenetre de 964 px puis de 1000 px
    $chkAlGuide.Checked = $false; $full10 = @(); $c10 = ($g10 -ceq '602 524')
    foreach ($lang in 'fr', 'en') {
        $script:Lang = $lang; $chkAlTarget.Text = (T 'Juger pour le lecteur cible')
        foreach ($ex in 653, 689) {
            $btnAlExport.Left = $ex; $chkAlTarget.AutoSize = $true
            $pref = [int]$chkAlTarget.GetPreferredSize([System.Drawing.Size]::Empty).Width
            Set-AlTargetLayout
            $full10 += "$lang/$(if ($ex -eq 653) { 964 } else { 1000 }) px : $($chkAlTarget.Left),$($chkAlTarget.Top),$($chkAlTarget.Width) (preferee $pref),$($chkAlTarget.Height) $($chkAlTarget.AutoSize), bord $($chkAlTarget.Right) (au plus $($ex - 8))"
            if (-not ($chkAlTarget.Left -eq 440 -and $chkAlTarget.Top -eq 78 -and $chkAlTarget.Height -eq 20 -and $chkAlTarget.Width -eq $pref -and $pref -gt 100 -and $chkAlTarget.Right -le $ex - 8 -and -not $chkAlTarget.AutoSize)) { $c10 = $false }
        }
    }
    $script:Lang = 'fr'; $btnAlExport.Left = 653
    # Y11 : visibilite par la vraie Update-AlTargetUi (Get-TargetDrive bouchon, retire ensuite)
    $hadTD = [bool](Get-Command Get-TargetDrive -CommandType Function -ErrorAction SilentlyContinue)
    function Get-TargetDrive([string]$drive) { return $script:Y11Tgt }
    function Get-Y11State { return "$([int]$chkAlTarget.Visible)$([int]$chkAlTarget.Enabled)$([int]$chkAlTarget.Checked)" }
    $st11 = @()
    $chkAlTarget.Checked = $true; $script:Y11Tgt = 'BETA'
    $chkAlGuide.Checked = $false; Update-AlTargetUi; $st11 += Get-Y11State
    $chkAlGuide.Checked = $true; Update-AlTargetUi; $st11 += Get-Y11State
    $chkAlGuide.Checked = $false; Update-AlTargetUi; $st11 += Get-Y11State
    $script:Y11Tgt = ''
    $chkAlGuide.Checked = $true; Update-AlTargetUi; $st11 += Get-Y11State
    $chkAlGuide.Checked = $false; Update-AlTargetUi; $st11 += Get-Y11State
    $chkAlTarget.Checked = $false; $script:Y11Tgt = 'BETA'
    $chkAlGuide.Checked = $true; Update-AlTargetUi; $st11 += Get-Y11State
    $chkAlGuide.Checked = $false; Update-AlTargetUi; $st11 += Get-Y11State
    if (-not $hadTD) { Remove-Item -LiteralPath function:Get-TargetDrive -Force }
    Remove-Item -LiteralPath function:Get-Y11State -Force
    $gj11 = $s190y.Contains('if ($chkAlTarget -and $chkAlTarget.Checked -and -not ($chkAlGuide -and $chkAlGuide.Checked)) { $tj = Get-TargetMeasurePlan $drvM $amk }')
    $y11 = (($st11 -join ' ') -ceq '111 001 111 001 011 000 110' -and $gj11)
    $y11d = "Visible/Enabled/Checked : $($st11 -join ' ') (111 001 111 001 011 000 110) ; mesure en mode guide non jugee pour le lecteur cible (190) : $gj11"
    foreach ($c in @($btnAlExport, $lblAlRef, $chkAlTarget, $numAlPause, $lblAlPause, $chkAlGuide)) { $c.Dispose() }
    $chkAlTarget, $lblAlRef, $btnAlExport, $numAlPause, $lblAlPause, $chkAlGuide = $keep10
    Remove-Item -LiteralPath $genT -Force
    $y10 = ($a10 -and $b10 -and $c10)
    $y10d = "texte de la position le plus long a x = $posX (apres le bouton finissant a $minR) : $($wTxt -join ' / ') px (fr / en), bord a $expR ($a10) ; champ de la pause a y = $($mNumY.Groups[2].Value), libelle a y = $($mLblY.Groups[3].Value) (rangee du guide a y = $rowY), libelle $($wLbl -join ' / ') px dans $($mLblY.Groups[4].Value) ($b10) ; Set-AlTargetLayout, guide : champ et libelle $g10 (602 524) ; sans guide, case du lecteur cible : $($full10 -join ' ; ') ($c10)"
}
Chk 'Y10' $y10 "rangee du guide et ligne de la reference : $y10d"
Chk 'Y11' $y11 "case « Juger pour le lecteur cible » masquee avec le guide : $y11d"
# Y12 : lecture de 530 (AST) : visibilite du champ de la pause et de son libelle suivant la case du guide, controles de la page
$a530 = Get-Ast (Join-Path $mods '530-ui-onglets-techniques.ps1')
$tInv = [System.Management.Automation.Language.InvokeMemberExpressionAst]
$hG12 = @($a530.FindAll({ param($x) $x -is $tInv -and $x.Expression.Extent.Text -eq '$chkAlGuide' -and $x.Member.Extent.Text -eq 'Add_CheckedChanged' }, $true))
$vis12 = @()
foreach ($h in $hG12) {
    $sbx = $h.Arguments[0]
    if (-not $sbx.Extent.Text.Contains('$v = $chkAlGuide.Checked')) { continue }
    foreach ($as in $sbx.FindAll({ param($x) $x -is $tAsg }, $true)) { if ($as.Right.Extent.Text -eq '$v') { $vis12 += $as.Left.Extent.Text } }
}
$upd12 = @($hG12 | Where-Object { $_.Arguments[0].Extent.Text -match '^\{\s*Update-AlTargetUi\s*\}$' }).Count
$add12 = @($a530.FindAll({ param($x) $x -is $tInv -and $x.Expression.Extent.Text -eq '$tabAl.Controls' -and $x.Member.Extent.Text -eq 'AddRange' }, $true))
$var12 = @(); foreach ($ad in $add12) { foreach ($va in $ad.FindAll({ param($x) $x -is [System.Management.Automation.Language.VariableExpressionAst] }, $true)) { $var12 += $va.VariablePath.UserPath } }
$miss12 = @('numAlPause', 'lblAlPause', 'chkAlTarget', 'chkAlGuide', 'btnAlExport', 'lblAlRef' | Where-Object { $var12 -notcontains $_ })
$y12 = ($vis12 -contains '$numAlPause.Visible' -and $vis12 -contains '$lblAlPause.Visible' -and $upd12 -eq 1 -and $add12.Count -eq 1 -and $miss12.Count -eq 0)
Chk 'Y12' $y12 "case du guide (530) : affichages suivant la case : $($vis12 -join ', ') (dont `$numAlPause.Visible et `$lblAlPause.Visible) ; gestionnaire Update-AlTargetUi : $upd12 (1) ; AddRange de la page : $($add12.Count) (1), controles absents : $(if ($miss12.Count) { $miss12 -join ', ' } else { 'aucun' })"

# ---------------------------------------------------------------- Z : correction par zones (R16)
"--- Z : correction par zones d une ecriture pour un lecteur cible (12.11 rc7, R16)"
# Jeu fictif : « Banc 1 » ecrit pour « Atelier 2 » et relit ; 80 cylindres, deux tetes, cellule de 2 000 ns, exces de 30 ns
# partout, gains 1,6 (tete 0) et 1,8 (tete 1). Chaque piste porte l ecart e voulu (ns) a son attendue : ecarts 3T et 4T
# egaux, chacun g x (30 + e) / 2 / 2000. Pistes faibles : 6 erreurs par tour. Commandes en file relevees apres la vraie
# Invoke-WriteCheckAnalysis (Start-RepPending : bouchon), relectures posees par le test
$zG = @{ 0 = 1.6; 1 = 1.8 }
function New-ZTrack([double]$g, [double]$e, [double]$ooc) { $s = $g * (30.0 + $e) / 2000.0 / 2; return ,@((New-Rev 57.0 (1.5 + $s) (2.0 + $s) $ooc 0 2000.0), (New-Rev 57.0 (1.5 + $s) (2.0 + $s) $ooc 0 2000.0), (New-Rev 57.0 (1.5 + $s) (2.0 + $s) $ooc 0 2000.0)) }
function New-ZTracks([scriptblock]$ef, $weak) {
    $t = @{}
    foreach ($c in 0..79) { foreach ($h in 0, 1) { $t[2 * $c + $h] = New-ZTrack $zG[$h] ([double](& $ef $c $h)) $(if (@($weak) -contains "$c.$h") { 6.0 } else { 0.0 }) } }
    return $t
}
function New-ZRep([scriptblock]$ef, $weak = @(), [hashtable]$set = @{}) {
    Reset-State
    $scope = @{}; foreach ($c in 0..79) { $scope["$c.0"] = $true; $scope["$c.1"] = $true }
    $scp0 = Join-Path $here 'zones-0.scp'; [System.IO.File]::WriteAllBytes($scp0, [byte[]]@())
    $script:FakeScp = @{}; $script:FakeScp[$scp0] = New-ZTracks $ef $weak
    $ex = [int[]]@(1..80 | ForEach-Object { 30 })
    $rep = @{ Round = 0; Max = 3; Scps = @($scp0); Scope = $scope; Weak = @(); Rewrites = @{}; Retries = @{}; Written = @{}; State = @{}
              Ignore = $null; SrcOver = $null; SrcWeak = @{}; NoJudge = @{}; UnstDefect = $true; ReadOpts = @(); Base = @('write', '--drive=0', '--retries=10')
              Common = @('--drive=0'); UserTSpec = ''; EraseMode = 'hfreq'; HeadPrecomp = @{ 0 = '0=40:40=80'; 1 = '0=0:10=60' }
              Pending = (New-Object System.Collections.Queue); Image = 'image-factice.adf'; Safety = $false; Measured = 0
              Target = 'Atelier 2'; TargetSrc = 'Banc 1'; AsymExcess = @{ 0 = $ex; 1 = $ex }; AsymGain = @{ 0 = 1.6; 1 = 1.8 }; ZoneFix = $true }
    foreach ($k in @($set.Keys)) { if ($null -eq $set[$k]) { $rep.Remove($k) } else { $rep[$k] = $set[$k] } }
    $script:Rep = $rep
    return $rep
}
function Set-ZReads($rep, [scriptblock]$ef, $weak = @()) {
    # Relecture de la passe : pistes de Rep.Weak dans le premier fichier de relecture, rien dans les autres
    $all = New-ZTracks $ef $weak; $sel = @{}
    foreach ($k in @($rep.Weak)) { $tn = [int](Get-TrackKeyOrder $k); $sel[$tn] = $all[$tn] }
    $i = 0
    foreach ($s in @($rep.Scps)) { [System.IO.File]::WriteAllBytes($s, [byte[]]@()); $script:FakeScp[$s] = $(if ($i -eq 0) { $sel } else { @{} }); $i++ }
}
function Get-ZCmds($rep) { return @(@($rep.Pending.ToArray()) | ForEach-Object { (@($_) | ForEach-Object { if ("$_" -like '"*.scp"') { Split-Path -Leaf "$_".Trim('"') } else { "$_" } }) -join ' ' }) }
function Get-ZZones($rep) { return ((@($rep.Zones) | Where-Object { $_ } | ForEach-Object { "h$($_.H) c$($_.C0)-$($_.C1) $(([double]$_.E0).ToString('0.0', $inv)) $($_.Dz) $($_.State)" }) -join ' ; ') }
function Get-ZCyl([int[]]$cs) { return Format-CylList $cs }
$zFlat = { param($c, $h) 0 }

# Z1 : piste isolee, deux pistes voisines, suite de 9 cylindres : jamais de zone ; meme a 40 ns
$zIso = { param($c, $h) if ($h -eq 0 -and $c -eq 30) { 40 } elseif ($h -eq 1 -and ($c -eq 50 -or $c -eq 51)) { -40 } elseif ($h -eq 1 -and $c -ge 10 -and $c -le 18) { 20 } else { 0 } }
$r1z = New-ZRep $zIso
$null = Invoke-WriteCheckAnalysis
$z1a = ((Get-ZZones $r1z) -ceq '' -and $r1z.Pending.Count -eq 0 -and $r1z.Round -eq 0 -and @($script:Calls) -ccontains 'Complete-WriteCheck' -and [string]$r1z.HeadPrecomp[0] -ceq '0=40:40=80')
$zTen = { param($c, $h) if ($h -eq 1 -and $c -ge 10 -and $c -le 19) { 20 } else { 0 } }
$r1t = New-ZRep $zTen
$null = Invoke-WriteCheckAnalysis
$z1t = @(Get-WriteZoneScan $r1t)
$z1b = ($z1t.Count -eq 1 -and [int]$z1t[0].H -eq 1 -and [int]$z1t[0].C0 -eq 10 -and [int]$z1t[0].C1 -eq 19 -and [int]$z1t[0].Dz -eq -10 -and (Get-ZZones $r1t) -ceq 'h1 c10-19 20.0 -10 pending')
# Relecture rc7 : cylindres sans piste retenue (pistes faibles) au milieu d une suite : 3 (plus de 2) la coupent en deux
# suites trop courtes (c10-14 et c18-24 : aucune zone) ; 2 la laissent entiere (c10-24, 13 pistes retenues)
$zHole = { param($c, $h) if ($h -eq 0 -and $c -ge 10 -and $c -le 24) { 20 } else { 0 } }
$r1h = New-ZRep $zHole @('15.0', '16.0', '17.0')
$null = Invoke-WriteCheckAnalysis
$z1h3 = @(Get-WriteZoneScan $r1h)
$r1h = New-ZRep $zHole @('15.0', '16.0')
$null = Invoke-WriteCheckAnalysis
$z1h2 = @(Get-WriteZoneScan $r1h)
$z1c = ($z1h3.Count -eq 0 -and $z1h2.Count -eq 1 -and [int]$z1h2[0].C0 -eq 10 -and [int]$z1h2[0].C1 -eq 24 -and [int]$z1h2[0].N -eq 13)
Chk 'Z1' ($z1a -and $z1b -and $z1c) "piste isolee a +40 ns (30.0), deux voisines a -40 ns (50.1 et 51.1), suite de 9 cylindres a +20 ns (c10-18 tete 1) : aucune zone, aucune commande, controle termine ($z1a) ; la meme suite sur 10 cylindres : zone c10-19 tete 1, correction -10 ns, reecrite ($z1b) ; c10-24 a +20 ns avec 3 pistes faibles au milieu : $($z1h3.Count) zone ; avec 2 : $(@($z1h2 | ForEach-Object { "c$($_.C0)-$($_.C1), $($_.N) pistes" }) -join ' ; ') ($z1c)"

# Z2 : zones detectees, correction bornee et plafonnee ; une piste isolee et deux voisines dans une zone ne la cassent pas ;
# commandes gw exactes de la passe 1 (pistes faibles dans et hors zone)
$zMain = { param($c, $h)
    if ($h -eq 0 -and ($c -eq 24 -or $c -eq 33 -or $c -eq 34)) { return -40 }
    if ($h -eq 0 -and $c -ge 20 -and $c -le 39) { return 14 }
    if ($h -eq 0 -and $c -ge 50 -and $c -le 69) { return 40 }
    if ($h -eq 1 -and $c -le 19) { return -20 }
    if ($h -eq 1 -and ($c -eq 50 -or $c -eq 51)) { return 40 }
    return 0 }
$zWeak = @('25.0', '45.0', '60.1')
$r2 = New-ZRep $zMain $zWeak
$null = Invoke-WriteCheckAnalysis
$c0 = Get-ZCyl ([int[]]@(@(20..39) + @(45) + @(50..69))); $c1 = Get-ZCyl ([int[]]@(@(0..19) + @(60))); $c0r = Get-ZCyl ([int[]]@(@(20..39) + @(45) + @(50..59) + @(61..69)))
# Relectures : groupes exacts de Get-TrackGroups (c60 a ses deux faces a relire : 60.0 dans une zone, 60.1 faible)
$want2 = @("erase --drive=0 --hfreq --tracks=c=$($c0):h=0", "write --drive=0 --retries=10 --precomp 0=40:20=33:40=80:50=65:70=80 --tracks=c=$($c0):h=0 `"image-factice.adf`"",
           "erase --drive=0 --hfreq --tracks=c=$($c1):h=1", "write --drive=0 --retries=10 --precomp 0=0:10=70:20=60 --tracks=c=$($c1):h=1 `"image-factice.adf`"",
           "read --drive=0 --revs=3 --tracks=c=60:h=0-1 check-r1-0.scp", "read --drive=0 --revs=3 --tracks=c=$($c0r):h=0 check-r1-1.scp", "read --drive=0 --revs=3 --tracks=c=0-19:h=1 check-r1-2.scp")
$cmd2 = @(Get-ZCmds $r2)
$z2a = ((Get-ZZones $r2) -ceq 'h0 c20-39 14.0 -7 pending ; h0 c50-69 40.0 -15 pending ; h1 c0-19 -20.0 10 pending' -and $r2.Round -eq 1 -and $r2.ZonePass -and @($r2.Weak).Count -eq 62)
$z2b = (($cmd2 -join "`n") -ceq ($want2 -join "`n") -and [string]$r2.HeadPrecompOrig[0] -ceq '0=40:40=80' -and [string]$r2.HeadPrecompOrig[1] -ceq '0=0:10=60')
$det2 = "Contrôle après écriture : 3 zone(s) écartée(s) de l'attendu à la relecture par le lecteur Banc 1 (tête 0 c20-39 : écart médian +14,0 ns, correction -7 ns ; tête 0 c50-69 : écart médian +40,0 ns, correction -15 ns ; tête 1 c0-19 : écart médian -20,0 ns, correction +10 ns). Leurs 60 piste(s) sont réécrites à la passe 1/3 avec la précompensation décalée sur ces cylindres, puis relues ; une zone qui ne se rapproche pas de l'attendu reprend sa courbe d'origine."
$z2c = (@($script:RLog) -ccontains $det2 -and @($script:RLog) -ccontains "Réécriture des pistes faibles, passe 1/3 : 25.0, 45.0, 60.1" -and @($script:RLog | Where-Object { $_ -like 'Effacement haute fréquence des pistes à réécrire (pistes faibles, correction de l''écart à l''attendu) avant*' }).Count -eq 1)   # 12.13 : libelle compose (Get-RepPassWhat)
Chk 'Z2' ($z2a -and $z2b -and $z2c) "zones : $(Get-ZZones $r2) (+40 ns : correction plafonnee a -15 ns ; piste isolee et paire a -40 ns dans c20-39 sans effet ; paire de la tete 1 ignoree ; courbe nulle de c0-9 gardee nulle) ($z2a) ; commandes de la passe 1 : effacement, reecriture par tete avec la courbe decalee sur les zones (piste faible 25.0 dans une zone : courbe corrigee ; 45.0 et 60.1 hors zone : courbe d origine), relectures ($z2b) ; journal : une ligne des zones, ligne des pistes faibles, effacement ($z2c)"

# Z3 : acceptation et repli a la relecture de la passe 1 : c20-39 rapprochee de 7 ns (gardee) ; c50-69 rapprochee de 1 ns
# seulement (moins de la moitie de 15 : reprise) ; tete 1 passee de -20 a +10 ns (plus de 8 ns de l autre cote : reprise).
# Passe 2 : piste encore faible et pistes des zones reprises, courbes retenues (corrigee sur c20-39 seulement, d origine
# ailleurs ; tete 1 : profil d origine, meme chaine)
$zAfter = { param($c, $h)
    if ($h -eq 0 -and ($c -eq 24 -or $c -eq 33 -or $c -eq 34)) { return -47 }
    if ($h -eq 0 -and $c -ge 20 -and $c -le 39) { return 7 }
    if ($h -eq 0 -and $c -ge 50 -and $c -le 69) { return 39 }
    if ($h -eq 1 -and $c -le 19) { return 10 }
    return 0 }
$script:RLog.Clear(); $script:Calls.Clear()
Set-ZReads $r2 $zAfter @('45.0')
$null = Invoke-WriteCheckAnalysis
$c0b = Get-ZCyl ([int[]]@(@(45) + @(50..69)))
$want3 = @("erase --drive=0 --hfreq --tracks=c=$($c0b):h=0", "write --drive=0 --retries=10 --precomp 0=40:20=33:40=80 --tracks=c=$($c0b):h=0 `"image-factice.adf`"",
           "erase --drive=0 --hfreq --tracks=c=0-19:h=1", "write --drive=0 --retries=10 --precomp 0=0:10=60 --tracks=c=0-19:h=1 `"image-factice.adf`"",
           "read --drive=0 --revs=3 --tracks=c=$($c0b):h=0 check-r2-0.scp", "read --drive=0 --revs=3 --tracks=c=0-19:h=1 check-r2-1.scp")
$cmd3 = @(Get-ZCmds $r2)
$z3a = ((Get-ZZones $r2) -ceq 'h0 c20-39 14.0 -7 ok ; h0 c50-69 40.0 -15 back ; h1 c0-19 -20.0 10 back' -and -not $r2.ZonePass -and $r2.Round -eq 2 -and [string]$r2.HeadPrecomp[0] -ceq '0=40:20=33:40=80' -and [string]$r2.HeadPrecomp[1] -ceq '0=0:10=60')
$z3b = (($cmd3 -join "`n") -ceq ($want3 -join "`n") -and [int]$r2.Rewrites['25.0'] -eq 1 -and [int]$r2.Rewrites['20.0'] -eq 1)
$zl = @("Zone écartée de l'attendu, tête 0 c20-39 : écart médian +14,0 ns avant, +7,0 ns après la correction de -7 ns (relecture par le lecteur Banc 1) : correction gardée.",
        "Zone écartée de l'attendu, tête 0 c50-69 : écart médian +40,0 ns avant, +39,0 ns après la correction de -15 ns (relecture par le lecteur Banc 1) : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante.",
        "Zone écartée de l'attendu, tête 1 c0-19 : écart médian -20,0 ns avant, +10,0 ns après la correction de +10 ns (relecture par le lecteur Banc 1) : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante.")
$z3c = (@($zl | Where-Object { @($script:RLog) -cnotcontains $_ }).Count -eq 0 -and @($script:RLog | Where-Object { $_ -like 'Zone écartée*' }).Count -eq 3)
# Passe 2 relue : les zones ne sont plus jugees (une seule tentative) ; aucune autre correction
$script:RLog.Clear()
Set-ZReads $r2 $zMain @()
$null = Invoke-WriteCheckAnalysis
$z3d = ((Get-ZZones $r2) -ceq 'h0 c20-39 14.0 -7 ok ; h0 c50-69 40.0 -15 back ; h1 c0-19 -20.0 10 back' -and @($script:RLog | Where-Object { $_ -like 'Zone écartée*' -or $_ -like '*zone(s) écartée(s)*' }).Count -eq 0 -and @($script:Calls) -ccontains 'Complete-WriteCheck')
Chk 'Z3' ($z3a -and $z3b -and $z3c -and $z3d) "relecture de la passe 1 : $(Get-ZZones $r2) ; profils retenus : tete 0 « $($r2.HeadPrecomp[0]) », tete 1 d origine ($z3a) ; passe 2 : piste encore faible 45.0 et pistes des zones reprises, courbe corrigee gardee sur c20-39 seulement ($z3b) ; une ligne de journal par zone, avant et apres en ns, correction, gardee ou reprise ($z3c) ; passe 2 relue : aucune nouvelle tentative ($z3d)"

# Z4 : critere d acceptation de part et d autre de ses seuils (Complete-WriteZonePass reelle, zone de la tete 0 c20-39,
# E0 = +14, correction -7) : rapprochee de 3,6 ns (gardee) ou de 3,4 (reprise) ; de l autre cote a -7,9 ns (gardee) ou
# -8,1 (reprise) ; aucune piste saine relue (reprise). Relecture rc7 : jugee sur 8 pistes saines relues au moins (12 des 20
# pistes devenues faibles : gardee ; 13 : reprise, ecart pourtant rapproche)
function Test-ZAccept([double]$e1, [switch]$Bad, [int]$NWeak = 0) {
    $ef = { param($c, $h) if ($h -eq 0 -and $c -ge 20 -and $c -le 39) { 14 } else { 0 } }
    $r = New-ZRep $ef
    $null = Invoke-WriteCheckAnalysis
    $weakNow = @(if ($Bad) { @($r.Zones[0].Tracks) } elseif ($NWeak -gt 0) { @($r.Zones[0].Tracks) | Select-Object -First $NWeak })
    $script:ZE1 = $e1
    Set-ZReads $r { param($c, $h) if ($h -eq 0 -and $c -ge 20 -and $c -le 39) { $script:ZE1 } else { 0 } } $weakNow
    $script:RLog.Clear()
    $null = Invoke-WriteCheckAnalysis
    return [string]$r.Zones[0].State
}
$z4 = @((Test-ZAccept 10.4), (Test-ZAccept 10.6), (Test-ZAccept (-7.9)), (Test-ZAccept (-8.1)), (Test-ZAccept 7 -Bad))
# 12.11 (version finale, relecture du banc) : nombre de pistes saines aux deux relectures (cas Z11)
$z4l = @($script:RLog | Where-Object { $_ -ceq "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +14,0 ns avant la correction de -7 ns, 0 piste(s) saine(s) aux deux relectures, il en faut 8 : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante." }).Count -eq 1
$z4 += @((Test-ZAccept 7 -NWeak 12), (Test-ZAccept 7 -NWeak 13))
$z4m = @($script:RLog | Where-Object { $_ -like "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +14,0 ns avant la correction de -7 ns, 7 piste(s) saine(s) aux deux relectures, il en faut 8 :*" }).Count -eq 1
Chk 'Z4' (($z4 -join ' ') -ceq 'ok back ok back back ok back' -and $z4l -and $z4m) "ecart median apres la correction de -7 ns : +10,4 / +10,6 / -7,9 / -8,1 / pistes toutes faibles / +7 avec 8 pistes saines sur 20 / +7 avec 7 -> $($z4 -join ' / ') (ok back ok back back ok back attendu) ; lignes de journal sans piste saine ($z4l) et avec 7 pistes saines ($z4m)"

# Z5 : sans correction par zones, commandes de la rc6 : case decochee (Rep.ZoneFix faux), ecriture meme lecteur (sans exces),
# une seule passe de reecriture, garde-fou declenche ; ecriture rapide : avec zones, profil commun retire de la base et une
# reecriture par tete ; sans zone ni case, commandes groupees de toujours
$want5 = @("erase --drive=0 --hfreq --tracks=c=25,45:h=0", "write --drive=0 --retries=10 --precomp 0=40:40=80 --tracks=c=25,45:h=0 `"image-factice.adf`"",
           "erase --drive=0 --hfreq --tracks=c=60:h=1", "write --drive=0 --retries=10 --precomp 0=0:10=60 --tracks=c=60:h=1 `"image-factice.adf`"",
           "read --drive=0 --revs=3 --tracks=c=25,45:h=0 check-r1-0.scp", "read --drive=0 --revs=3 --tracks=c=60:h=1 check-r1-1.scp")
$o5 = @()
$want5n = "Contrôle après écriture : 3 zone(s) écartée(s) de l'attendu à la relecture par le lecteur Banc 1 (tête 0 c20-39 : écart médian +14,0 ns ; tête 0 c50-69 : écart médian +40,0 ns ; tête 1 c0-19 : écart médian -20,0 ns), non corrigée(s) : seule une relecture par le lecteur Atelier 2 dit ce qu'il lira."
foreach ($st in @(@{ ZoneFix = $false }, @{ AsymExcess = $null; AsymGain = $null; ZoneFix = $null; Target = $null; TargetSrc = $null }, @{ Max = 1 })) {
    $r = New-ZRep $zMain $zWeak $st
    $null = Invoke-WriteCheckAnalysis
    # 12.12 : case decochee, ecriture pour un lecteur cible : les zones sont citees, une ligne, sans rien changer
    # (Add-WriteZoneNote) ; meme lecteur, ou correction demandee sans 2 passes : aucune ligne
    $zl = @($script:RLog | Where-Object { $_ -like '*zone(s) écartée(s)*' })
    $zOk = if ($st.ContainsKey('ZoneFix') -and $st.ZoneFix -eq $false) { $zl.Count -eq 1 -and $zl[0] -ceq $want5n } else { $zl.Count -eq 0 }
    $o5 += [bool]((@(Get-ZCmds $r) -join "`n") -ceq ($want5 -join "`n") -and (Get-ZZones $r) -ceq '' -and -not $r.ContainsKey('HeadPrecompOrig') -and $zOk -and -not $r.ZonePass)
}
$weakMany = @(@(foreach ($c in 0..79) { "$c.1" }) + @('25.0', '45.0'))
$r = New-ZRep $zMain $weakMany
$null = Invoke-WriteCheckAnalysis
$o5 += [bool]($r.Safety -and $r.Pending.Count -eq 0 -and (Get-ZZones $r) -ceq '')
$fastBase = @('write', '--drive=0', '--retries=10', '--precomp', '0=40:40=80')
$r = New-ZRep $zMain $zWeak @{ HeadPrecomp = $null; Base = $fastBase; ZoneFix = $false }
$null = Invoke-WriteCheckAnalysis
$wantF0 = @("erase --drive=0 --hfreq --tracks=c=25,45:h=0", "write --drive=0 --retries=10 --precomp 0=40:40=80 --tracks=c=25,45:h=0 `"image-factice.adf`"",
            "erase --drive=0 --hfreq --tracks=c=60:h=1", "write --drive=0 --retries=10 --precomp 0=40:40=80 --tracks=c=60:h=1 `"image-factice.adf`"")
$o5 += [bool](((@(Get-ZCmds $r) | Select-Object -First 4) -join "`n") -ceq ($wantF0 -join "`n") -and $null -eq $r.HeadPrecomp)
$zH0 = { param($c, $h) if ($h -eq 0 -and $c -ge 20 -and $c -le 39) { 14 } else { 0 } }
$r = New-ZRep $zH0 @('60.1') @{ HeadPrecomp = $null; Base = $fastBase }
$null = Invoke-WriteCheckAnalysis
$wantF = @("erase --drive=0 --hfreq --tracks=c=20-39:h=0", "write --drive=0 --retries=10 --precomp 0=40:20=33:40=80 --tracks=c=20-39:h=0 `"image-factice.adf`"",
           "erase --drive=0 --hfreq --tracks=c=60:h=1", "write --drive=0 --retries=10 --precomp 0=40:40=80 --tracks=c=60:h=1 `"image-factice.adf`"")
$o5 += [bool](((@(Get-ZCmds $r) | Select-Object -First 4) -join "`n") -ceq ($wantF -join "`n") -and (@($r.Base) -join ' ') -ceq 'write --drive=0 --retries=10' -and [string]$r.HeadPrecomp[1] -ceq '0=40:40=80')
Chk 'Z5' (($o5 | ForEach-Object { [int]$_ }) -join '' -ceq '111111') "case decochee, ecriture meme lecteur, une passe de reecriture : memes commandes que la rc6 (pistes faibles seules, courbes d origine), aucune zone ; garde-fou declenche : aucune reecriture ; ecriture rapide sans zone : profil commun de la base ; avec une zone : profil retire de la base, une reecriture par tete (tete 0 corrigee, tete 1 d origine) ($(($o5 | ForEach-Object { [int]$_ }) -join ''))"

# Z6 : profil decale (Get-WriteZoneSpec reelle) : valeur nulle gardee, borne de 470 ns, valeur deja au-dessus jamais
# augmentee, elements autres que c=ns gardes, zone au-dela de la derniere entree, sans zone : meme chaine
$z6 = @((Get-WriteZoneSpec '0=40:40=80' @(@{ C0 = 20; C1 = 39; Dz = 500 })), (Get-WriteZoneSpec '0=480' @(@{ C0 = 0; C1 = 9; Dz = 10 })), (Get-WriteZoneSpec '0=480' @(@{ C0 = 0; C1 = 9; Dz = -15 })),
        (Get-WriteZoneSpec 'type=mfm:0=0:10=60' @(@{ C0 = 5; C1 = 14; Dz = 5 })), (Get-WriteZoneSpec '0=40' @(@{ C0 = 70; C1 = 79; Dz = -10 })), (Get-WriteZoneSpec '0=40:40=80' @()), (Get-WriteZoneSpec '0=20' @(@{ C0 = 0; C1 = 9; Dz = -30 })))
# Relecture rc7 : borne de la courbe ecrite transmise (Rep.ZoneHard, 400 ns ici) : hausse arretee a la borne, valeur deja
# au-dessus jamais augmentee mais abaissee ; une zone dont la hausse ne change rien a cause de la borne n est pas retenue
# (Find-WriteZones) ; commande de la passe 1 bornee
$z6 += @((Get-WriteZoneSpec '0=390' @(@{ C0 = 0; C1 = 9; Dz = 15 }) 400), (Get-WriteZoneSpec '0=420' @(@{ C0 = 0; C1 = 9; Dz = 10 }) 400), (Get-WriteZoneSpec '0=420' @(@{ C0 = 0; C1 = 9; Dz = -15 }) 400), (Get-WriteZoneSpec '0=390' @(@{ C0 = 0; C1 = 9; Dz = 15 }) 0))
$zLow = { param($c, $h) if ($h -eq 1 -and $c -ge 40 -and $c -le 59) { -20 } else { 0 } }
$r6a = New-ZRep $zLow @() @{ HeadPrecomp = @{ 0 = '0=40:40=80'; 1 = '0=0:40=400' }; ZoneHard = 400 }
$null = Invoke-WriteCheckAnalysis
$z6a = @(Find-WriteZones $r6a).Count
$r6a.ZoneHard = 0; $z6a0 = @(Find-WriteZones $r6a).Count
$r6b = New-ZRep $zLow @() @{ HeadPrecomp = @{ 0 = '0=40:40=80'; 1 = '0=0:40=395' }; ZoneHard = 400 }
$null = Invoke-WriteCheckAnalysis
$z6b = @(Get-ZCmds $r6b | Where-Object { $_ -like 'write *' })
$z6ok = ($z6a -eq 0 -and $z6a0 -eq 1 -and $r6a.Pending.Count -eq 0 -and $z6b.Count -eq 1 -and $z6b[0] -ceq "write --drive=0 --retries=10 --precomp 0=0:40=400:60=395 --tracks=c=40-59:h=1 `"image-factice.adf`"")
Chk 'Z6' (($z6 -join ' | ') -ceq '0=40:20=470:40=80 | 0=480 | 0=465:10=480 | type=mfm:0=0:10=65:15=60 | 0=40:70=30:80=40 | 0=40:40=80 | 0=0:10=20 | 0=400:10=390 | 0=420 | 0=405:10=420 | 0=405:10=390' -and $z6ok) "profils decales : $($z6 -join ' | ') ; borne de 400 ns : zone sans effet ecartee ($z6a zone ; sans borne transmise, 470 ns : $z6a0), reecriture « $(if ($z6b.Count) { $z6b[0] } else { 'aucune' }) » ($z6ok)"

# Z7 : verdict de fin et carte (vraies Complete-WriteCheck et Show-WriteCheckTable, bouchons de l interface) : zones corrigees
# sur combien ; passe 1 interrompue par gw : zones reecrites non jugees ; libelle de la passe (vraie Invoke-RepNextCmd)
function Invoke-ZComplete($rep, [switch]$GwError) {
    $gc = Join-Path $here 'gen-r16-fin.ps1'
    [System.IO.File]::WriteAllText($gc, ($defsX['Complete-WriteCheck'] + "`r`n`r`n" + $defsX['Invoke-RepNextCmd'] + "`r`n"), $utf8Bom)
    function Set-SeqEnd([string]$t, [string]$k) { }
    function Set-QualityCheckState([int]$l, [string]$t, [string]$s, [int]$n) { $script:ZState = @{ Text = $t; Short = $s } }
    function Set-WCalVerdict([string]$t, [string]$k) { }
    function Exit-CheckTab { }
    . $gc
    $script:Restore = $null; $script:Rep = $rep
    if ($GwError) { Complete-WriteCheck -GwError } else { Complete-WriteCheck }
    return $script:ZState.Text
}
$r = New-ZRep $zMain $zWeak
$null = Invoke-WriteCheckAnalysis
Set-ZReads $r $zAfter @()
$null = Invoke-WriteCheckAnalysis
$r.Weak = @(); $script:RLog.Clear()
$t7 = Invoke-ZComplete $r
$res7 = $script:LastRes
$z7a = ($t7 -ceq "CONTRÔLE APRÈS ÉCRITURE : 160/160 pistes saines, après réécriture de 62 piste(s) en 2 passe(s) ; zones écartées de l'attendu corrigées : 1 sur 3 (relu par le lecteur Banc 1, pas par le lecteur cible Atelier 2)" -and @($script:RLog) -ccontains $t7 -and ([string]$res7.AsymLine).EndsWith(' ; zones corrigées : 1 sur 3') -and ([string]$res7.AsymLineShort).EndsWith(' ; zones corrigées : 1 sur 3'))
# Relecture rc7 : carte (vraie Get-QualityCardModel, vraie Get-QualFitText) : forme courte sans les zones en derniere forme,
# retenue quand aucune autre ne tient (pas de ligne coupee) ; large : forme longue avec les zones
$v7 = @{ State = 'result'; Kind = 'check'; Reason = ''; At = [datetime]::new(2026, 11, 11, 10, 0, 0); Has = $true; Pass = 0; Drive = ''; Heads = ''; Revs = 0; NCyl = 0; RunText = ''; Res = $res7 }
$c7 = Get-QualityCardModel $v7
$bare7 = [string]$res7.AsymLineBare
$f7 = New-Object System.Drawing.Font('Segoe UI', [single]8.25)
# Rendu de la rc8 : forme compacte avec les zones (ni le nom du lecteur cible ni « pour le lecteur cible ») avant la forme
# sans elles ; a la largeur utile de la carte de 530 (768 - 22 px), le nombre de zones reste
$cmp7 = [string]$res7.AsymLineCompact
$z7d = ($bare7 -and ([string]$res7.AsymLineShort) -ceq ($bare7 + ' ; zones corrigées : 1 sur 3') -and $cmp7.EndsWith(' ; zones corrigées : 1 sur 3') -and -not $cmp7.Contains('Atelier 2') -and -not $cmp7.Contains('pour le lecteur cible') -and
        @($c7.Line3More).Count -eq 2 -and [string]@($c7.Line3More)[0] -ceq $cmp7 -and [string]@($c7.Line3More)[1] -ceq $bare7 -and
        (Get-QualFitText $c7.Line3 $c7.Line3Short $f7 32000 $c7.Line3More) -ceq [string]$c7.Line3 -and (Get-QualFitText $c7.Line3 $c7.Line3Short $f7 40 $c7.Line3More) -ceq $bare7 -and
        (Get-QualFitText $c7.Line3 $c7.Line3Short $f7 746 $c7.Line3More).EndsWith(' ; zones corrigées : 1 sur 3'))
$f7.Dispose()
$r = New-ZRep $zMain $zWeak
$null = Invoke-WriteCheckAnalysis
$lblWCal = [pscustomobject]@{ Text = '' }
function Set-QualityRunText([string]$t) { }
function Start-Gw([string[]]$a) { }
$lab = @()
$gl = Join-Path $here 'gen-r16-lib.ps1'; [System.IO.File]::WriteAllText($gl, ($defsX['Invoke-RepNextCmd'] + "`r`n"), $utf8Bom); . $gl
$q = $r.Pending.ToArray(); $r.Pending.Clear(); foreach ($x in @($q[0], $q[1])) { $r.Pending.Enqueue($x) }
Invoke-RepNextCmd; $lab += $lblWCal.Text; Invoke-RepNextCmd; $lab += $lblWCal.Text
$z7b = (($lab -join ' | ') -ceq "Contrôle après écriture : effacement haute fréquence avant la réécriture 1/3 de 62 piste(s) (pistes faibles, correction de l'écart à l'attendu)... | Contrôle après écriture : réécriture 1/3 de 62 piste(s) (pistes faibles, correction de l'écart à l'attendu)...")   # 12.13 : libelle compose (Get-RepPassWhat)
$script:RLog.Clear()
$t7g = Invoke-ZComplete $r -GwError
$z7c = ($t7g -like "*; zones écartées de l'attendu : 0 corrigée(s) sur 3, 3 non jugée(s), leurs pistes ont pu être réécrites avec la correction (relu par le lecteur Banc 1, pas par le lecteur cible Atelier 2)")
# Relecture rc7 : « Arreter » pendant la passe 1 (vraie Stop-WriteCheck) : tete 0 effacee et reecrite, tete 1 effacee
# seulement : ses pistes (zone c0-19 et piste faible 60.1) sont dites vierges ; arret avant tout effacement : rien
function Invoke-ZStop($rep) {
    $gs = Join-Path $here 'gen-r16-arret.ps1'
    [System.IO.File]::WriteAllText($gs, ($defsX['Stop-WriteCheck'] + "`r`n"), $utf8Bom)
    function Set-WCalVerdict([string]$t, [string]$k) { }
    function Exit-CheckTab { }
    . $gs
    $script:Restore = $null; $script:Rep = $rep
    Stop-WriteCheck
}
$r = New-ZRep $zMain $zWeak
$null = Invoke-WriteCheckAnalysis
$el7 = $script:EraseLog
foreach ($k in @($r.Weak)) { $el7.Erased[[string]$k] = $true; if (([string]$k).EndsWith('.0')) { $el7.Written[[string]$k] = $true } }
$script:RLog.Clear()
Invoke-ZStop $r
$w7e = "Contrôle après écriture : piste(s) effacée(s) en haute fréquence et non réécrite(s) après l'arrêt de gw : $(Format-TrackList (Sort-TrackKeys @(@(0..19 | ForEach-Object { "$_.1" }) + @('60.1')))). Elles sont vierges sur la disquette : réécrivez l'image."
$log7e = @($script:RLog)
$r = New-ZRep $zMain $zWeak
$null = Invoke-WriteCheckAnalysis
$script:RLog.Clear()
Invoke-ZStop $r
$log7f = @($script:RLog)
$z7e = ($log7e.Count -eq 2 -and $log7e[0] -ceq 'Contrôle après écriture interrompu.' -and $log7e[1] -ceq $w7e -and $null -eq $script:Rep -and ($log7f -join '|') -ceq 'Contrôle après écriture interrompu.')
Chk 'Z7' ($z7a -and $z7b -and $z7c -and $z7d -and $z7e) "verdict : « $(Get-Short $t7 200) » ; ligne de la carte terminee par « zones corrigees : 1 sur 3 » ($z7a) ; libelles de la passe 1 avec des zones ($z7b) ; passe interrompue par gw (ici avant toute commande) : « $(Get-Short $t7g 90) », sans dire les pistes reecrites ($z7c) ; carte : forme compacte avec les zones a 746 px, forme courte sans les zones quand rien d autre ne tient ($z7d) ; Arreter pendant la passe 1 : pistes effacees non reecrites dites vierges, rien avant tout effacement ($z7e)"

# Z8 : textes du lot dans la section « rc7 » de 019, memes jalons
$iRc7 = $t019.IndexOf('# --- rc7 :'); $badZ = @()
# 12.11 rc8 : la section « rc7 » s arrete a la section suivante (« rc8 »), ou a la fin du module
$eRc7 = if ($iRc7 -ge 0) { $t019.IndexOf("`n# --- ", $iRc7 + 5) } else { -1 }; if ($eRc7 -lt 0) { $eRc7 = $t019.Length }
$zKeys = @([regex]::Matches($t019.Substring([math]::Max(0, $iRc7), $eRc7 - [math]::Max(0, $iRc7)), '(?m)^\$script:I18n\[(?:"([^"]+)"|''([^'']+)'')\]') | ForEach-Object { if ($_.Groups[1].Success) { $_.Groups[1].Value.Replace('`n', "`n") } else { $_.Groups[2].Value.Replace("''", "'") } })
foreach ($k in $zKeys) {
    $ph1 = (@([regex]::Matches($k, '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '')
    $ph2 = (@([regex]::Matches([string]$script:I18n[$k], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '')
    if (-not $script:I18n.ContainsKey($k) -or $ph1 -ne $ph2 -or -not [string]$script:I18n[$k]) { $badZ += $k }
}
# 12.13 : 15 textes, les trois libelles « (pistes faibles et zones ecartees de l attendu) » etant remplaces par les libelles
# composes de la section 12.13 de 011 (Get-RepPassWhat)
Chk 'Z8' ($iRc7 -gt 0 -and $zKeys.Count -eq 15 -and $badZ.Count -eq 0) "$($zKeys.Count) textes du lot dans la section « rc7 » de 019, memes jalons : en defaut $(if ($badZ.Count) { $badZ -join ' | ' } else { 'aucun' })"

# ---------------------------------------------------------------- TE : correction d une tete entiere (12.13)
"--- TE : correction d une tete entiere d une ecriture pour un lecteur cible (12.13)"
# Meme jeu fictif que la serie Z. Tete 0 ecartee sur toute sa surface : e(c) = -30 - 0,4 c ns (-30 ns au cylindre 0,
# -61,6 ns au cylindre 79, mediane -45,8 ns), facteur de la disquette de cette tete repris des mesures du lecteur
# ('lecteur') ; tete 1 a l attendu, facteur mesure. Droite attendue : A = -30, B = -0,4 ; correction par cylindre :
# arrondi de 0,8 x (30 + 0,4 c) = 24 + 0,32 c, soit +24 ns au cylindre 0, +36 au 39, +37 au 40, +49 au 79 ; mediane des
# corrections ecrites sur les 80 pistes : 36,5, arrondie au pair : 36. La relecture d une passe repond a la correction
# ecrite avec le coefficient donne : e(c) + r x correction(c). Variables prefixees hx (aucune collision avec les series
# voisines)
$hxSet = @{ ZoneFix = $false; HeadFix = $true; HeadSrc = @{ 0 = 'lecteur'; 1 = 'mesure' } }
$hxE0 = { param($c, $h) if ($h -eq 0) { -30 - 0.4 * $c } else { 0 } }
function Get-HxZone($rep) { return @(@($rep.Zones) | Where-Object { $_ -and $_.Head })[0] }
function Get-HxAfter([double]$r, $map) { $m = $map; return { param($c, $h) if ($h -eq 0) { -30 - 0.4 * $c + $r * [int]$m[[int]$c] } else { 0 } }.GetNewClosure() }
function Get-HxNone($rep) { return (@(@($rep.Zones) | Where-Object { $_ }).Count -eq 0) }

# TE1 : detection, correction par cylindre, commandes et journal de la passe 1
# Libelle de la passe releve d abord, sur une instance a part (New-ZRep pose $script:Rep : l instance suivie vient apres)
$hxRl = New-ZRep $hxE0 @() $hxSet
$null = Invoke-WriteCheckAnalysis
Invoke-RepNextCmd; $hxLab = [string]$lblWCal.Text
$hxR = New-ZRep $hxE0 @() $hxSet
$null = Invoke-WriteCheckAnalysis
$hxZ = Get-HxZone $hxR
$hxCmd = @(Get-ZCmds $hxR)
$hxSp1 = [string]$hxR.HeadPrecomp[0]
$hxM1 = @{}; if ($hxZ -and $hxZ.DzMap) { foreach ($c in 0..79) { $hxM1[$c] = [int]$hxZ.DzMap[$c] } }
$te1a = (@($hxR.Zones).Count -eq 1 -and $hxZ -and [int]$hxZ.H -eq 0 -and [int]$hxZ.C0 -eq 0 -and [int]$hxZ.C1 -eq 79 -and [int]$hxZ.N -eq 80 -and [int]$hxZ.Step -eq 1 -and [string]$hxZ.State -ceq 'pending' -and
         [int]$hxM1[0] -eq 24 -and [int]$hxM1[39] -eq 36 -and [int]$hxM1[40] -eq 37 -and [int]$hxM1[79] -eq 49 -and [int]$hxZ.Dz -eq 36 -and [int]$hxZ.DzLo -eq 24 -and [int]$hxZ.DzHi -eq 49 -and
         [math]::Abs([double]$hxZ.E0 + 45.8) -lt 0.05 -and [math]::Abs([double]$hxZ.A + 30) -lt 0.05 -and [math]::Abs([double]$hxZ.B + 0.4) -lt 0.001)
$te1b = ($hxR.Round -eq 1 -and $hxR.ZonePass -and @($hxR.Weak).Count -eq 80 -and @($hxR.PassFix).Count -eq 80 -and @($hxR.PassBack).Count -eq 0 -and [string]$hxR.HeadPrecompOrig[0] -ceq '0=40:40=80' -and [string]$hxR.HeadPrecomp[1] -ceq '0=0:10=60' -and
         (Get-SpecValue $hxSp1 0) -eq 64 -and (Get-SpecValue $hxSp1 39) -eq 76 -and (Get-SpecValue $hxSp1 40) -eq 117 -and (Get-SpecValue $hxSp1 79) -eq 129 -and
         $hxCmd.Count -eq 3 -and $hxCmd[0] -ceq 'erase --drive=0 --hfreq --tracks=c=0-79:h=0' -and $hxCmd[1] -ceq "write --drive=0 --retries=10 --precomp $hxSp1 --tracks=c=0-79:h=0 `"image-factice.adf`"" -and $hxCmd[2] -like 'read --drive=0 --revs=3 --tracks=c=0-79:h=0 *')
$hxL1 = "Contrôle après écriture : tête 0 écartée de l'attendu sur toute sa surface à la relecture par le lecteur Banc 1 (écart médian -45,8 ns sur 80 piste(s) saine(s)) ; le facteur de la disquette de cette tête n'a pas été mesuré sur la disquette. Ses 80 piste(s) sont réécrites à la passe 1/3 avec la précompensation corrigée de +24 à +49 ns, puis relues ; si la disquette ne répond pas à la correction, la tête reprend sa courbe d'origine."
$te1c = (@($script:RLog) -ccontains $hxL1 -and @($script:RLog | Where-Object { $_ -like 'Réécriture des pistes faibles*' -or $_ -like '*zone(s) écartée(s)*' }).Count -eq 0 -and
         @($script:RLog | Where-Object { $_ -like "Effacement haute fréquence des pistes à réécrire (correction de l'écart à l'attendu) avant*" }).Count -eq 1)
$te1d = ($hxLab -ceq "Contrôle après écriture : effacement haute fréquence avant la réécriture 1/3 de 80 piste(s) (correction de l'écart à l'attendu)...")
Chk 'TE1' ($te1a -and $te1b -and $te1c -and $te1d) "tete 0 a -30 ns (c0) a -61,6 ns (c79), facteur non mesure : une correction de toute la tete, +24 a +49 ns par cylindre, mediane ecrite $(if ($hxZ) { $hxZ.Dz }) ns ($te1a) ; passe 1 : effacement, reecriture de la tete 0 avec sa courbe corrigee, tete 1 intacte, relecture ($te1b) ; journal : une ligne de la tete, aucune ligne de pistes faibles ni de zones ($te1c) ; libelle de la passe : « $hxLab » ($te1d)"

# TE2 : la disquette repond a 0,4 : correction gardee, seconde etape (x 45,8 / 14,6 = 3,14 : +75 ns au cylindre 0, +113 au
# 39, +116 au 40, plafond de 150 ns au 79 ; mediane ecrite 114,5, arrondie au pair : 114)
$script:RLog.Clear(); $script:Calls.Clear()
Set-ZReads $hxR (Get-HxAfter 0.4 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$hxSp2 = [string]$hxR.HeadPrecomp[0]
$hxM2 = @{}; if ($hxZ -and $hxZ.DzMap) { foreach ($c in 0..79) { $hxM2[$c] = [int]$hxZ.DzMap[$c] } }
$hxCmd2 = @(Get-ZCmds $hxR)
$te2a = ($hxZ -and [string]$hxZ.State -ceq 'pending' -and [int]$hxZ.Step -eq 2 -and $hxR.ZonePass -and $hxR.Round -eq 2 -and @($hxR.PassFix).Count -eq 80 -and @($hxR.PassBack).Count -eq 0 -and
         [math]::Abs([double]$hxZ.E0P + 45.8) -lt 0.05 -and [math]::Abs([double]$hxZ.E1 + 31.2) -lt 0.05 -and [math]::Abs([double]$hxZ.Resp - 14.6 / 36) -lt 0.005 -and [math]::Abs([double]$hxZ.Mult - 45.8 / 14.6) -lt 0.02 -and
         [int]$hxM2[0] -eq 75 -and [int]$hxM2[39] -eq 113 -and [int]$hxM2[40] -eq 116 -and [int]$hxM2[79] -eq 150 -and [int]$hxZ.DzMap1[0] -eq 24 -and [int]$hxZ.Dz -eq 114 -and [int]$hxZ.DzLo -eq 75 -and [int]$hxZ.DzHi -eq 150)
$te2b = ((Get-SpecValue $hxSp2 0) -eq 115 -and (Get-SpecValue $hxSp2 79) -eq 230 -and $hxCmd2.Count -eq 3 -and $hxCmd2[1] -ceq "write --drive=0 --retries=10 --precomp $hxSp2 --tracks=c=0-79:h=0 `"image-factice.adf`"" -and [string]$hxR.HeadPrecomp[1] -ceq '0=0:10=60')
$hxL2 = "Tête 0 écartée de l'attendu : écart médian -45,8 ns avant, -31,2 ns après la correction de +24 à +49 ns (relecture par le lecteur Banc 1, réponse 0,41) : correction gardée et ajustée (+75 à +150 ns) pour l'écart restant, pistes réécrites à la passe 2/3 puis relues."
$te2c = (@($script:RLog) -ccontains $hxL2 -and @($script:RLog | Where-Object { $_ -like 'Réécriture avec la correction ajustée, passe 2/3 : *' }).Count -eq 1 -and @($script:RLog | Where-Object { $_ -like 'Réécriture des pistes faibles*' }).Count -eq 0 -and
         (Get-RepPassWhat $hxR) -ceq "correction de l'écart à l'attendu")
Chk 'TE2' ($te2a -and $te2b -and $te2c) "relecture a -31,2 ns (reponse 0,41) : gardee, seconde etape a +75 a +150 ns, zone encore en attente a la passe 2 ($te2a) ; passe 2 : tete 0 reecrite avec la correction ajustee ($te2b) ; journal : jugement et passe de la correction ajustee ($te2c)"

# TE3 : relecture de la seconde etape pres de l attendu : gardee, controle termine, suites du verdict et de la carte
$script:RLog.Clear(); $script:Calls.Clear()
Set-ZReads $hxR (Get-HxAfter 0.4 $hxM2) @()
$null = Invoke-WriteCheckAnalysis
$hxT3 = Get-WriteHeadFixText $hxR
$te3 = ($hxZ -and [string]$hxZ.State -ceq 'ok' -and [int]$hxZ.Step -eq 2 -and -not $hxR.ZonePass -and [math]::Abs([double]$hxZ.EEnd) -lt 0.5 -and [string]$hxR.HeadPrecomp[0] -ceq $hxSp2 -and @($script:Calls) -ccontains 'Complete-WriteCheck' -and $hxR.Round -eq 2 -and
        @($script:RLog | Where-Object { $_ -like 'Tête 0, correction ajustée (+75 à +150 ns) : écart médian -31,2 ns avant, * ns après (relecture par le lecteur Banc 1) : correction gardée.' }).Count -eq 1 -and
        [string]$hxT3.Verdict -like " ; tête 0 écartée de l'attendu, corrigée : écart médian de -45,8 à * ns" -and [string]$hxT3.Card -ceq ' ; tête 0 corrigée' -and (Get-WriteZoneCount $hxR).N -eq 0 -and
        $defsX['Complete-WriteCheck'].Contains('(Get-WriteHeadFixText $rep).Verdict') -and $defsNew['Show-WriteCheckTable'].Contains('(Get-WriteHeadFixText $rep).Card'))
Chk 'TE3' $te3 "relecture de la seconde etape : ecart median $(if ($hxZ -and $null -ne $hxZ.EEnd) { ([double]$hxZ.EEnd).ToString('0.0', $inv) }) ns, correction gardee, controle termine a la passe 2 ; verdict : «$($hxT3.Verdict) » ; carte : «$($hxT3.Card) » ; la tete entiere ne compte pas parmi les zones"

# TE4 : seconde etape sans nouveau rapprochement (relecture inchangee) : retour a la premiere correction, pistes reecrites
# a la passe 3 avec elle, puis controle termine sans nouveau jugement
$hxR4 = New-ZRep $hxE0 @() $hxSet
$null = Invoke-WriteCheckAnalysis
$hxZ4 = Get-HxZone $hxR4
Set-ZReads $hxR4 (Get-HxAfter 0.4 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$script:RLog.Clear(); $script:Calls.Clear()
Set-ZReads $hxR4 (Get-HxAfter 0.4 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$hxCmd4 = @(Get-ZCmds $hxR4); $hxT4 = Get-WriteHeadFixText $hxR4; $hxW4 = [string](Get-RepPassWhat $hxR4)
$te4a = ($hxZ4 -and [string]$hxZ4.State -ceq 'ok' -and [int]$hxZ4.Step -eq 1 -and [int]$hxZ4.DzMap[0] -eq 24 -and [int]$hxZ4.DzMap[79] -eq 49 -and [string]$hxR4.HeadPrecomp[0] -ceq $hxSp1 -and -not $hxR4.ZonePass -and $hxR4.Round -eq 3 -and
         @($hxR4.PassBack).Count -eq 80 -and @($hxR4.PassFix).Count -eq 0 -and $hxCmd4.Count -eq 3 -and $hxCmd4[1] -ceq "write --drive=0 --retries=10 --precomp $hxSp1 --tracks=c=0-79:h=0 `"image-factice.adf`"" -and [math]::Abs([double]$hxZ4.EEnd + 31.2) -lt 0.05)
$hxL4 = "Tête 0, correction ajustée (+75 à +150 ns) : écart médian -31,2 ns avant, -31,2 ns après (relecture par le lecteur Banc 1), sans nouveau rapprochement ; première correction (+24 à +49 ns) reprise, pistes réécrites à la passe suivante."
$te4b = (@($script:RLog) -ccontains $hxL4 -and @($script:RLog | Where-Object { $_ -like 'Réécriture des pistes dont la correction est reprise, passe 3/3 : *' }).Count -eq 1 -and $hxW4 -ceq 'correction reprise' -and
         [string]$hxT4.Verdict -ceq " ; tête 0 écartée de l'attendu, corrigée : écart médian de -45,8 à -31,2 ns")
$script:RLog.Clear(); $script:Calls.Clear()
Set-ZReads $hxR4 (Get-HxAfter 0.4 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$te4c = (@($script:Calls) -ccontains 'Complete-WriteCheck' -and [string]$hxZ4.State -ceq 'ok' -and [int]$hxZ4.Step -eq 1 -and $hxR4.Round -eq 3 -and @($script:RLog | Where-Object { $_ -like 'Tête 0*' }).Count -eq 0)
Chk 'TE4' ($te4a -and $te4b -and $te4c) "seconde etape relue a -31,2 ns comme avant elle : premiere correction reprise, tete 0 reecrite a la passe 3 avec elle ($te4a) ; journal et libelle « $hxW4 », verdict «$($hxT4.Verdict) » ($te4b) ; passe 3 relue : aucun nouveau jugement, controle termine ($te4c)"

# TE5 : la disquette ne repond pas (0,1) : correction reprise, courbe d origine a la passe 2
$hxR5 = New-ZRep $hxE0 @() $hxSet
$null = Invoke-WriteCheckAnalysis
$hxZ5 = Get-HxZone $hxR5
$script:RLog.Clear(); $script:Calls.Clear()
Set-ZReads $hxR5 (Get-HxAfter 0.1 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$hxCmd5 = @(Get-ZCmds $hxR5); $hxT5 = Get-WriteHeadFixText $hxR5
$te5 = ($hxZ5 -and [string]$hxZ5.State -ceq 'back' -and [string]$hxR5.HeadPrecomp[0] -ceq '0=40:40=80' -and $hxR5.Round -eq 2 -and -not $hxR5.ZonePass -and @($hxR5.PassBack).Count -eq 80 -and @($hxR5.PassFix).Count -eq 0 -and
        $hxCmd5.Count -eq 3 -and $hxCmd5[1] -ceq 'write --drive=0 --retries=10 --precomp 0=40:40=80 --tracks=c=0-79:h=0 "image-factice.adf"' -and
        @($script:RLog | Where-Object { $_ -like "Tête 0 écartée de l'attendu : écart médian -45,8 ns avant, * ns après la correction de +24 à +49 ns (relecture par le lecteur Banc 1) : la disquette ne répond pas assez à la correction (réponse 0,10, il faut 0,25 au moins) ; correction reprise, courbe d'origine, pistes réécrites à la passe suivante." }).Count -eq 1 -and
        [string]$hxT5.Verdict -ceq " ; tête 0 écartée de l'attendu (écart médian -45,8 ns) : correction non gardée, courbe d'origine" -and [string]$hxT5.Card -ceq ' ; tête 0 non corrigée')
Chk 'TE5' $te5 "reponse 0,10 (sous 0,25) : correction reprise, tete 0 reecrite a la passe 2 avec sa courbe d origine ; verdict : «$($hxT5.Verdict) » ; carte : «$($hxT5.Card) »"

# TE6 : la disquette repond a 1 : ecart restant sous 12 ns, gardee des la premiere etape, aucune autre passe
$hxR6 = New-ZRep $hxE0 @() $hxSet
$null = Invoke-WriteCheckAnalysis
$hxZ6 = Get-HxZone $hxR6
$script:RLog.Clear(); $script:Calls.Clear()
Set-ZReads $hxR6 (Get-HxAfter 1.0 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$te6 = ($hxZ6 -and [string]$hxZ6.State -ceq 'ok' -and [int]$hxZ6.Step -eq 1 -and -not $hxR6.ZonePass -and $hxR6.Round -eq 1 -and @($script:Calls) -ccontains 'Complete-WriteCheck' -and [string]$hxR6.HeadPrecomp[0] -ceq $hxSp1 -and
        [math]::Abs([double]$hxZ6.Resp - 1.0) -lt 0.05 -and [math]::Abs([double]$hxZ6.EEnd + 9.3) -lt 0.5 -and
        @($script:RLog | Where-Object { $_ -like "Tête 0 écartée de l'attendu : écart médian -45,8 ns avant, * ns après la correction de +24 à +49 ns (relecture par le lecteur Banc 1, réponse 1,0*) : correction gardée." }).Count -eq 1)
Chk 'TE6' $te6 "reponse 1 : ecart restant $(if ($hxZ6 -and $null -ne $hxZ6.EEnd) { ([double]$hxZ6.EEnd).ToString('0.0', $inv) }) ns, correction gardee a la premiere etape, controle termine a la passe 1"

# TE7 : seconde etape seulement quand deux passes restent ; attendu depasse de plus de 8 ns sans seconde etape : reprise
$hxSet2 = @{ ZoneFix = $false; HeadFix = $true; HeadSrc = @{ 0 = 'lecteur'; 1 = 'mesure' }; Max = 2 }
$hxR7 = New-ZRep $hxE0 @() $hxSet2
$null = Invoke-WriteCheckAnalysis
$hxZ7 = Get-HxZone $hxR7
$script:Calls.Clear()
Set-ZReads $hxR7 (Get-HxAfter 0.4 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$te7a = ($hxZ7 -and [string]$hxZ7.State -ceq 'ok' -and [int]$hxZ7.Step -eq 1 -and $hxR7.Round -eq 1 -and @($script:Calls) -ccontains 'Complete-WriteCheck' -and [string]$hxR7.HeadPrecomp[0] -ceq $hxSp1)
$hxR7 = New-ZRep $hxE0 @() $hxSet2
$null = Invoke-WriteCheckAnalysis
$hxZ7b = Get-HxZone $hxR7
$script:RLog.Clear()
Set-ZReads $hxR7 (Get-HxAfter 1.6 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$te7b = ($hxZ7b -and [string]$hxZ7b.State -ceq 'back' -and $hxR7.Round -eq 2 -and [string]$hxR7.HeadPrecomp[0] -ceq '0=40:40=80' -and @($script:RLog | Where-Object { $_ -like "Tête 0 écartée de l'attendu : * : l'attendu est dépassé ; correction reprise, courbe d'origine, pistes réécrites à la passe suivante." }).Count -eq 1)
$hxR7 = New-ZRep $hxE0 @() $hxSet
$null = Invoke-WriteCheckAnalysis
$hxZ7c = Get-HxZone $hxR7
Set-ZReads $hxR7 (Get-HxAfter 1.6 $hxM1) @()
$null = Invoke-WriteCheckAnalysis
$te7c = ($hxZ7c -and [string]$hxZ7c.State -ceq 'pending' -and [int]$hxZ7c.Step -eq 2 -and [double]$hxZ7c.Mult -gt 0.7 -and [double]$hxZ7c.Mult -lt 0.85 -and [int]$hxZ7c.DzMap[0] -eq 19 -and $hxR7.Round -eq 2)
Chk 'TE7' ($te7a -and $te7b -and $te7c) "2 passes au plus : reponse 0,4 gardee sans seconde etape ($te7a), reponse 1,6 (attendu depasse de plus de 8 ns) reprise ($te7b) ; 3 passes : reponse 1,6 : seconde etape reduite, x $(if ($hxZ7c -and $hxZ7c.Mult) { ([double]$hxZ7c.Mult).ToString('0.00', $inv) }) ($te7c)"

# TE8 : jamais sans les conditions : facteur mesure, origine inconnue, reglage inactif, ecart median sous 25 ns, moins de
# 80 % des pistes du meme cote, une seule passe, moins de la moitie des pistes retenues, courbe nulle, moities de sens
# contraires (seuil des pistes du meme cote abaisse a 60 % pour ce cas seulement)
$hx8 = [ordered]@{}
$hxR8 = New-ZRep $hxE0 @() @{ ZoneFix = $false; HeadFix = $true; HeadSrc = @{ 0 = 'mesure'; 1 = 'mesure' } }; $null = Invoke-WriteCheckAnalysis
$hx8['facteur mesure'] = ((Get-HxNone $hxR8) -and $hxR8.Pending.Count -eq 0 -and $hxR8.Round -eq 0)
$hxR8 = New-ZRep $hxE0 @() @{ ZoneFix = $false; HeadFix = $true }; $null = Invoke-WriteCheckAnalysis
$hx8['origine inconnue'] = ((Get-HxNone $hxR8) -and $hxR8.Pending.Count -eq 0)
$hxR8 = New-ZRep $hxE0 @() @{ ZoneFix = $false; HeadFix = $false; HeadSrc = @{ 0 = 'lecteur'; 1 = 'mesure' } }; $null = Invoke-WriteCheckAnalysis
$hx8['reglage inactif'] = ((Get-HxNone $hxR8) -and $hxR8.Pending.Count -eq 0)
$hxR8 = New-ZRep { param($c, $h) if ($h -eq 0) { -20 } else { 0 } } @() $hxSet; $null = Invoke-WriteCheckAnalysis
$hx8['ecart de 20 ns'] = ((Get-HxNone $hxR8) -and $hxR8.Pending.Count -eq 0)
$hxR8 = New-ZRep { param($c, $h) if ($h -eq 0) { if ($c % 10 -lt 7) { -40 } else { 5 } } else { 0 } } @() $hxSet; $null = Invoke-WriteCheckAnalysis
$hx8['70 % du meme cote'] = ((Get-HxNone $hxR8) -and $hxR8.Pending.Count -eq 0)
$hxR8 = New-ZRep $hxE0 @() @{ ZoneFix = $false; HeadFix = $true; HeadSrc = @{ 0 = 'lecteur'; 1 = 'mesure' }; Max = 1 }; $null = Invoke-WriteCheckAnalysis
$hx8['une seule passe'] = ((Get-HxNone $hxR8) -and $hxR8.Pending.Count -eq 0)
$hxR8 = New-ZRep $hxE0 @(0..49 | ForEach-Object { "$_.0" }) $hxSet; $null = Invoke-WriteCheckAnalysis
$hx8['30 pistes retenues sur 80'] = ((Get-HxNone $hxR8) -and @($hxR8.Weak).Count -eq 50)
$hxR8 = New-ZRep $hxE0 @() @{ ZoneFix = $false; HeadFix = $true; HeadSrc = @{ 0 = 'lecteur'; 1 = 'mesure' }; HeadPrecomp = @{ 0 = '0=0'; 1 = '0=0:10=60' } }; $null = Invoke-WriteCheckAnalysis
$hx8['courbe nulle'] = ((Get-HxNone $hxR8) -and $hxR8.Pending.Count -eq 0)
$hxPct = $script:WriteZoneHeadPct; $script:WriteZoneHeadPct = 60
$hxR8 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -lt 40) { -60 } elseif ($c % 5 -lt 3) { 10 } else { -60 } } @() $hxSet; $null = Invoke-WriteCheckAnalysis
$hx8['moities de sens contraires'] = ((Get-HxNone $hxR8) -and $hxR8.Pending.Count -eq 0)
$hxR8 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c % 5 -lt 3) { -60 } else { 10 } } @() $hxSet; $null = Invoke-WriteCheckAnalysis
$hx8['60 % du meme cote, seuil a 60 % : correction'] = (-not (Get-HxNone $hxR8))
$script:WriteZoneHeadPct = $hxPct
Chk 'TE8' ($script:WriteZoneHeadPct -eq 80 -and @($hx8.Keys | Where-Object { -not $hx8[$_] }).Count -eq 0) "aucune correction : $(@($hx8.Keys | Select-Object -First 9) -join ' ; ') ; temoin au seuil abaisse ; ecarts : $(@($hx8.Keys | Where-Object { -not $hx8[$_] }) -join ', ')"

# TE9 : avec la correction par zones : tete entiere sur la tete 0 (aucune zone locale sur elle), zone locale de la tete 1
# (c0-19 a -20 ns, facteur mesure) ; ecriture rapide aux deux tetes ecartees : profil commun retire, une courbe par tete
$hxE9 = { param($c, $h) if ($h -eq 0) { -30 - 0.4 * $c } elseif ($c -le 19) { -20 } else { 0 } }
$hxR9 = New-ZRep $hxE9 @() @{ ZoneFix = $true; HeadFix = $true; HeadSrc = @{ 0 = 'lecteur'; 1 = 'mesure' } }
$null = Invoke-WriteCheckAnalysis
$hxZ9 = @(@($hxR9.Zones) | Where-Object { $_ })
$te9a = ($hxZ9.Count -eq 2 -and @($hxZ9 | Where-Object { $_.Head -and [int]$_.H -eq 0 }).Count -eq 1 -and @($hxZ9 | Where-Object { -not $_.Head -and [int]$_.H -eq 1 -and [int]$_.C0 -eq 0 -and [int]$_.C1 -eq 19 -and [int]$_.Dz -eq 10 }).Count -eq 1 -and
         (Get-WriteZoneCount $hxR9).N -eq 1 -and @($hxR9.Weak).Count -eq 100 -and @($script:RLog | Where-Object { $_ -like 'Contrôle après écriture : tête 0 écartée*' }).Count -eq 1 -and
         @($script:RLog | Where-Object { $_ -like "Contrôle après écriture : 1 zone(s) écartée(s) de l'attendu à la relecture par le lecteur Banc 1 (tête 1 c0-19 : écart médian -20,0 ns, correction +10 ns). Leurs 20 piste(s) sont réécrites à la passe 1/3 *" }).Count -eq 1)
$hxR9f = New-ZRep { param($c, $h) -30 - 0.4 * $c } @() @{ ZoneFix = $false; HeadFix = $true; HeadSrc = @{ 0 = 'defaut'; 1 = 'defaut' }; HeadPrecomp = $null; Base = @('write', '--drive=0', '--retries=10', '--precomp', '0=40:40=80') }
$null = Invoke-WriteCheckAnalysis
$hxC9 = @(Get-ZCmds $hxR9f)
$te9b = (@(@($hxR9f.Zones) | Where-Object { $_ -and $_.Head }).Count -eq 2 -and @($hxR9f.Base) -notcontains '--precomp' -and [string]$hxR9f.HeadPrecompOrig[0] -ceq '0=40:40=80' -and [string]$hxR9f.HeadPrecompOrig[1] -ceq '0=40:40=80' -and
         [string]$hxR9f.HeadPrecomp[0] -ceq $hxSp1 -and [string]$hxR9f.HeadPrecomp[1] -ceq $hxSp1 -and @($hxC9 | Where-Object { $_ -like "write --drive=0 --retries=10 --precomp $hxSp1 --tracks=c=0-79:h=?*" }).Count -eq 2)
Chk 'TE9' ($te9a -and $te9b) "zones et tete entiere demandees : $(@($hxZ9 | ForEach-Object { "h$($_.H) c$($_.C0)-$($_.C1)$(if ($_.Head) { ' tete entiere' })" }) -join ' ; '), une seule zone comptee ($te9a) ; ecriture rapide, deux tetes ecartees : profil commun retire, une reecriture par tete avec la courbe corrigee ($te9b)"

# TE10 : fonctions de calcul : courbe decalee par cylindre et bornee, valeur nulle gardee nulle, cylindre sans correction ;
# correction reellement ecrite sous la borne ; droite robuste (deux pistes aberrantes sans effet), un seul bloc : pente nulle
$hxMp = @{}; foreach ($c in 0..78) { $hxMp[$c] = $(if ($c -lt 40) { 10 } else { 20 }) }
$hxS10 = [string](Get-WriteZoneSpec '0=100:40=160' @(@{ C0 = 0; C1 = 79; Dz = 0; DzMap = $hxMp }) 170)
$hxS10z = [string](Get-WriteZoneSpec '0=0:10=60' @(@{ C0 = 0; C1 = 79; Dz = 0; DzMap = $hxMp }) 470)
$hxRp = @{ HeadPrecompOrig = @{ 0 = '0=465' }; HeadPrecomp = @{ 0 = [string](Get-WriteZoneSpec '0=465' @(@{ C0 = 0; C1 = 79; Dz = 0; DzMap = $hxMp }) 470) } }
$hxZp = @{ H = 0; C0 = 0; C1 = 78; E0Map = @{ '0.0' = -40.0; '50.0' = -40.0; '78.0' = -40.0 } }
Set-WriteHeadApplied $hxRp $hxZp
$hxPts = @(foreach ($c in 0..79) { @{ C = $c; E = $(if ($c -eq 12 -or $c -eq 55) { 300.0 } else { 10.0 + 0.5 * $c }) } })
$hxLn = Get-WriteHeadLine $hxPts 10
$hxLn1 = Get-WriteHeadLine @(foreach ($c in 0..7) { @{ C = $c; E = -12.0 } }) 10
$te10 = ($hxS10 -ceq '0=110:40=170:79=160' -and $hxS10z -ceq '0=0:10=70:40=80:79=60' -and [int]$hxZp.Dz -eq 5 -and [int]$hxZp.DzLo -eq 5 -and [int]$hxZp.DzHi -eq 5 -and (Format-WriteHeadDz $hxZp) -ceq '+5 ns' -and
         (Format-WriteHeadDz @{ DzLo = -30; DzHi = -12 }) -ceq '-30 à -12 ns' -and [math]::Abs([double]$hxLn.A - 10) -lt 0.5 -and [math]::Abs([double]$hxLn.B - 0.5) -lt 0.01 -and [double]$hxLn1.B -eq 0 -and [double]$hxLn1.A -eq -12 -and $null -eq (Get-WriteHeadLine @() 10))
Chk 'TE10' $te10 "courbe 0=100:40=160 corrigee de +10 puis +20 ns sous la borne de 170 ns : « $hxS10 » ; valeur nulle gardee nulle : « $hxS10z » ; courbe a 465 ns sous la borne de 470 : correction ecrite « $(Format-WriteHeadDz $hxZp) » ; droite robuste : A $(([double]$hxLn.A).ToString('0.0', $inv)), B $(([double]$hxLn.B).ToString('0.00', $inv)) malgre deux pistes a 300 ns"

# TE11 : libelle de ce que reecrit la passe (francais, anglais), '' pour des pistes faibles seules ; constantes de 040,
# reglage actif par defaut et decision du plan (140)
$hxW = @((Get-RepPassWhat @{}), (Get-RepPassWhat @{ PassWeak = 2 }), (Get-RepPassWhat @{ PassWeak = 2; PassFix = @('1.0') }), (Get-RepPassWhat @{ PassBack = @('1.0') }), (Get-RepPassWhat @{ PassWeak = 1; PassFix = @('1.0'); PassBack = @('2.0') }))
$script:Lang = 'en'; $hxWe = [string](Get-RepPassWhat @{ PassWeak = 2; PassFix = @('1.0') }); $hxDe = [string](Format-WriteHeadDz @{ DzLo = 24; DzHi = 49 }); $script:Lang = 'fr'
$hx040 = [System.IO.File]::ReadAllText((Join-Path $mods '040-etat-formats.ps1'))
function Get-Setting([string]$k) { return $script:HxSettings[$k] }
$hxCp = @{ Post = $true; Blocker = '' }
$script:HxSettings = @{ targetHeadFix = $true }
$hxP = @((Get-WriteHeadFixPlan $true $hxCp 2).On, (Get-WriteHeadFixPlan $true $hxCp 1).On, (Get-WriteHeadFixPlan $false $hxCp 3).On, (Get-WriteHeadFixPlan $true @{ Post = $false; Blocker = '' } 3).On, (Get-WriteHeadFixPlan $true @{ Post = $true; Blocker = 'x' } 3).On, (Get-WriteHeadFixPlan $true $null 3).On)
$script:HxSettings = @{ targetHeadFix = $false }
$hxP += (Get-WriteHeadFixPlan $true $hxCp 3).On
$te11 = (($hxW -join '|') -ceq "||pistes faibles, correction de l'écart à l'attendu|correction reprise|pistes faibles, correction de l'écart à l'attendu, correction reprise" -and $hxWe -ceq 'weak tracks, correction of the gap to the expected value' -and $hxDe -ceq '+24 to +49 ns' -and
         $script:WriteHeadMinNs -eq 25 -and $script:WriteHeadF -eq 0.8 -and $script:WriteHeadBlock -eq 10 -and $script:WriteHeadCapNs -eq 150 -and $script:WriteHeadRespMin -eq 0.25 -and $script:WriteHeadMoreNs -eq 12 -and $script:WriteHeadMaxMult -eq 4 -and
         $hx040 -match "targetHeadFix\s+= @\{ Sec = 'write';\s+Key = 'headFix';\s+Type = 'bool';\s+Def = \`$true \}" -and ($hxP -join ',') -ceq 'True,False,False,False,False,False,False')
Chk 'TE11' $te11 "libelles de la passe : $($hxW -join ' | ') ; anglais : « $hxWe », « $hxDe » ; seuils 25 ns, 0,8, blocs de 10, 150 ns, reponse 0,25, 12 ns, x 4 ; reglage write.headFix actif par defaut ; decision du plan (ecriture pour un lecteur cible au facteur par cylindre, controle applique, 2 passes au moins, reglage actif) : $($hxP -join ',')"

# ---------------------------------------------------------------- TE12 a TE16 : tete mesuree par la marge (12.13 rc6)
"--- TE12 a TE16 : correction d une tete entiere quand le facteur de la disquette n a ete mesure que par la marge (12.13 rc6)"
# Meme jeu fictif. Tete 0 a -14 ns (c0-39) puis -25 ns (c40-79), facteur de la disquette de cette tete mesure par la marge
# seule (Rep.HeadSrc 'mesure', Rep.HeadBy 'marge') ; tete 1 a l attendu. Ecart median -19,5 ns : sous les 25 ns d une tete
# au facteur non mesure, au-dessus des 8 ns (WriteZoneMinNs) demandes ici ; toutes les pistes du meme cote ; zones de
# Get-WriteZoneScan : une, c0-79 (100 % des cylindres ecrits). Droite (blocs de 10, Theil-Sen) : B = -11/60 (mediane des
# 28 pentes entre blocs), A = mediane des residus = -12,258 ; correction par cylindre : arrondi de 0,8 x (12,258 + 11/60 x c) :
# +10 au cylindre 0, +16 aux cylindres 39 et 40, +21 au 79 ; mediane ecrite 16
$hxE12 = { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -lt 40) { -14 } else { -25 } }
$hxSetM = @{ ZoneFix = $true; HeadFix = $true; HeadSrc = @{ 0 = 'mesure'; 1 = 'mesure' }; HeadBy = @{ 0 = 'marge'; 1 = 'asym' } }
function Get-HxAfter12([double]$r, $map) { $m = $map; return { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -lt 40) { -14 + $r * [int]$m[[int]$c] } else { -25 + $r * [int]$m[[int]$c] } }.GetNewClosure() }
function New-HxSet([hashtable]$over) { $s = @{}; foreach ($k in @($hxSetM.Keys)) { $s[$k] = $hxSetM[$k] }; foreach ($k in @($over.Keys)) { $s[$k] = $over[$k] }; return $s }

# TE12 : detection, correction par cylindre, commandes et ligne de journal de la passe 1 ; la disquette repond (1) :
# correction gardee des la premiere etape (jugement de toujours, Complete-WriteHeadZone : ecart restant -4 ns)
$hxR12 = New-ZRep $hxE12 @() $hxSetM
$null = Invoke-WriteCheckAnalysis
$hxZ12 = Get-HxZone $hxR12
$hxSp12 = [string]$hxR12.HeadPrecomp[0]
$hxM12 = @{}; if ($hxZ12 -and $hxZ12.DzMap) { foreach ($c in 0..79) { $hxM12[$c] = [int]$hxZ12.DzMap[$c] } }
$hxCmd12 = @(Get-ZCmds $hxR12)
$te12a = (@(@($hxR12.Zones) | Where-Object { $_ }).Count -eq 1 -and $hxZ12 -and [string]$hxZ12.By -ceq 'marge' -and [int]$hxZ12.Cover -eq 100 -and [int]$hxZ12.H -eq 0 -and [int]$hxZ12.C0 -eq 0 -and [int]$hxZ12.C1 -eq 79 -and [int]$hxZ12.N -eq 80 -and
          [int]$hxM12[0] -eq 10 -and [int]$hxM12[39] -eq 16 -and [int]$hxM12[40] -eq 16 -and [int]$hxM12[79] -eq 21 -and [int]$hxZ12.Dz -eq 16 -and [int]$hxZ12.DzLo -eq 10 -and [int]$hxZ12.DzHi -eq 21 -and
          [math]::Abs([double]$hxZ12.E0 + 19.5) -lt 0.05 -and [math]::Abs([double]$hxZ12.A + 12.258) -lt 0.01 -and [math]::Abs([double]$hxZ12.B + 11.0 / 60) -lt 0.001)
$te12b = ($hxR12.Round -eq 1 -and $hxR12.ZonePass -and @($hxR12.Weak).Count -eq 80 -and [string]$hxR12.HeadPrecomp[1] -ceq '0=0:10=60' -and
          (Get-SpecValue $hxSp12 0) -eq 50 -and (Get-SpecValue $hxSp12 39) -eq 56 -and (Get-SpecValue $hxSp12 40) -eq 96 -and (Get-SpecValue $hxSp12 79) -eq 101 -and
          $hxCmd12.Count -eq 3 -and $hxCmd12[1] -ceq "write --drive=0 --retries=10 --precomp $hxSp12 --tracks=c=0-79:h=0 `"image-factice.adf`"")
$hxL12 = "Contrôle après écriture : tête 0 écartée de l'attendu sur toute sa surface à la relecture par le lecteur Banc 1 (écart médian -19,5 ns sur 80 piste(s) saine(s), zones écartées sur 100 % de ses cylindres écrits) ; le facteur de la disquette de cette tête n'a été mesuré que par la marge, moins précise que l'asymétrie. Ses 80 piste(s) sont réécrites à la passe 1/3 avec la précompensation corrigée de +10 à +21 ns, puis relues ; si la disquette ne répond pas à la correction, la tête reprend sa courbe d'origine."
$te12c = (@($script:RLog) -ccontains $hxL12 -and @($script:RLog | Where-Object { $_ -like '*zone(s) écartée(s)*' -or $_ -like "*n'a pas été mesuré sur la disquette*" -or $_ -like '*facteur de la disquette à revoir*' }).Count -eq 0)
$script:RLog.Clear(); $script:Calls.Clear()
Set-ZReads $hxR12 (Get-HxAfter12 1.0 $hxM12) @()
$null = Invoke-WriteCheckAnalysis
$te12d = ($hxZ12 -and [string]$hxZ12.State -ceq 'ok' -and [int]$hxZ12.Step -eq 1 -and -not $hxR12.ZonePass -and @($script:Calls) -ccontains 'Complete-WriteCheck' -and $null -ne $hxZ12.EEnd -and [math]::Abs([double]$hxZ12.EEnd + 4) -lt 0.05 -and
          @($script:RLog | Where-Object { $_ -like "Tête 0 écartée de l'attendu : écart médian -19,5 ns avant, -4,0 ns après la correction de +10 à +21 ns (relecture par le lecteur Banc 1, réponse 0,9*) : correction gardée." }).Count -eq 1)
Chk 'TE12' ($te12a -and $te12b -and $te12c -and $te12d) "tete 0 a -14 puis -25 ns, facteur mesure par la marge : une correction de toute la tete, +10 a +21 ns par cylindre, mediane ecrite $(if ($hxZ12) { $hxZ12.Dz }) ns, couverture $(if ($hxZ12) { $hxZ12.Cover }) % ($te12a) ; passe 1 : tete 0 reecrite avec sa courbe corrigee, tete 1 intacte ($te12b) ; journal : ligne de la tete mesuree par la marge, aucune ligne de zones ni de conseil ($te12c) ; reponse 1 : gardee a la premiere etape, ecart restant $(if ($hxZ12 -and $null -ne $hxZ12.EEnd) { ([double]$hxZ12.EEnd).ToString('0.0', $inv) }) ns ($te12d)"

# TE13 : meme ecart, facteur mesure par l asymetrie (Rep.HeadBy 'asym') : aucune correction de la tete entiere ; zone
# locale c0-79 (correction +10 ns) et conseil des zones qui couvrent presque toute la tete, comme en rc5
$hxR13 = New-ZRep $hxE12 @() (New-HxSet @{ HeadBy = @{ 0 = 'asym'; 1 = 'asym' } })
$null = Invoke-WriteCheckAnalysis
$hxZ13 = @(@($hxR13.Zones) | Where-Object { $_ })
$te13 = ($hxZ13.Count -eq 1 -and -not $hxZ13[0].Head -and [int]$hxZ13[0].H -eq 0 -and [int]$hxZ13[0].C0 -eq 0 -and [int]$hxZ13[0].C1 -eq 79 -and [int]$hxZ13[0].Dz -eq 10 -and
         @($script:RLog | Where-Object { $_ -like "Contrôle après écriture : 1 zone(s) écartée(s) de l'attendu à la relecture par le lecteur Banc 1 (tête 0 c0-79 : écart médian -19,5 ns, correction +10 ns). Leurs 80 piste(s) sont réécrites à la passe 1/3 *" }).Count -eq 1 -and
         @($script:RLog | Where-Object { $_ -like "Contrôle après écriture : zone(s) écartée(s) de l'attendu sur 100 % des cylindres écrits de la tête 0 (80 sur 80) : facteur de la disquette à revoir*" }).Count -eq 1 -and
         @($script:RLog | Where-Object { $_ -like '*sur toute sa surface*' }).Count -eq 0)
Chk 'TE13' $te13 "facteur mesure par l asymetrie : zones seules ($(@($hxZ13 | ForEach-Object { "h$($_.H) c$($_.C0)-$($_.C1) $('{0:+0;-0;0}' -f [int]$_.Dz) ns$(if ($_.Head) { ' tete entiere' })" }) -join ' ; ')), ligne des zones et conseil de la tete 0 comme en rc5"

# TE14 : couverture des zones de meme sens (Get-WriteZoneHeadCover, seuil WriteZoneHeadPct compare sans arrondi). Tete 0 a
# -6 ns (c0-39) puis -30 ns : ecart median -18 ns, toutes les pistes du meme cote, moities du meme sens, mais une seule
# zone (c40-79, 50 %) : pas de tete entiere, zone locale c40-79 (+15 ns, borne). Tete 0 a -3 ns sur c0-15 puis -20 ns :
# zone c16-79, 80 % : correction ; sur c0-16 : zone c17-79, 78 % : rien. Tete 0 a -3 ns (c0-15), -20 ns (c16-69), +20 ns
# (c70-79) : 87,5 % des pistes du meme cote, zones de 54 et 10 cylindres de sens contraires (80 % a elles deux) : rien,
# des zones de sens contraires ne s ajoutent pas. Relecture : tete 0 a -6 ns (c0-39) puis -60 ns : ecart median -33 ns,
# au-dela des 25 ns d une tete au facteur non mesure, zone c40-79 (50 %) : rien non plus, la couverture est toujours exigee
$hx14 = [ordered]@{}
$hxR14 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -lt 40) { -6 } else { -30 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hxZ14 = @(@($hxR14.Zones) | Where-Object { $_ })
$hx14['50 % : zone locale c40-79 seule'] = ($hxZ14.Count -eq 1 -and -not $hxZ14[0].Head -and [int]$hxZ14[0].C0 -eq 40 -and [int]$hxZ14[0].C1 -eq 79 -and [int]$hxZ14[0].Dz -eq 15)
$hxR14 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -le 15) { -3 } else { -20 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hxZ14 = Get-HxZone $hxR14
$hx14['80 % : tete entiere'] = ($hxZ14 -and [string]$hxZ14.By -ceq 'marge' -and [int]$hxZ14.Cover -eq 80 -and @(@($hxR14.Zones) | Where-Object { $_ }).Count -eq 1 -and @($script:RLog | Where-Object { $_ -like '*zones écartées sur 80 % de ses cylindres écrits*' }).Count -eq 1)
$hxR14 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -le 16) { -3 } else { -20 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hx14['78 % : zone locale c17-79 seule'] = (-not (Get-HxZone $hxR14) -and @(@($hxR14.Zones) | Where-Object { $_ }).Count -eq 1 -and @(@($hxR14.Zones) | Where-Object { $_ -and [int]$_.C0 -eq 17 -and [int]$_.C1 -eq 79 }).Count -eq 1)
$hxR14 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -le 15) { -3 } elseif ($c -le 69) { -20 } else { 20 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hx14['sens contraires : deux zones locales'] = (-not (Get-HxZone $hxR14) -and @(@($hxR14.Zones) | Where-Object { $_ -and -not $_.Head }).Count -eq 2)
$hxR14 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -lt 40) { -6 } else { -60 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hxZ14 = @(@($hxR14.Zones) | Where-Object { $_ })
$hx14['ecart de 33 ns, 50 % : zone locale c40-79 seule'] = ($hxZ14.Count -eq 1 -and -not $hxZ14[0].Head -and [int]$hxZ14[0].C0 -eq 40 -and [int]$hxZ14[0].C1 -eq 79 -and [int]$hxZ14[0].Dz -eq 15)
Chk 'TE14' (@($hx14.Keys | Where-Object { -not $hx14[$_] }).Count -eq 0) "$(@($hx14.Keys) -join ' ; ') ; ecarts : $(@($hx14.Keys | Where-Object { -not $hx14[$_] }) -join ', ')"

# TE15 : autres conditions. Facteur mesure par la marge : ecart de -7 ns (sous WriteZoneMinNs) : rien ; de -9 ns : tete
# entiere (+7 ns par cylindre). Ecart de -19,5 ns (jeu de TE12) : origine 'lecteur' (seuil de 25 ns, methode sans effet),
# methode absente (controle d avant la rc6), methode inconnue (casse comprise), reglage de la tete entiere inactif : zone
# locale seule ; case des zones decochee : tete entiere quand meme (zones calculees pour la couverture seulement).
# Relecture : ecart median de -1 ns sous une zone de 80 % (c0-63 : -9 ns aux cylindres 1, 2 et 3 de chaque groupe de 5,
# -1 ns ailleurs, mediane glissante -9 ns ; -1 ns sur c64-79 : 41 pistes a -1 ns sur 80) : seuil de l ecart median seul en
# cause, zone locale c0-63 seule ; tete 0 a +14 puis +25 ns (TE12 au signe pres) : tete entiere de -21 a -10 ns
$hx15 = [ordered]@{}
$hxR15 = New-ZRep { param($c, $h) if ($h -eq 0) { -7 } else { 0 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hx15['ecart de 7 ns : rien'] = ((Get-HxNone $hxR15) -and $hxR15.Pending.Count -eq 0)
$hxR15 = New-ZRep { param($c, $h) if ($h -eq 0) { -9 } else { 0 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hxZ15 = Get-HxZone $hxR15
$hx15['ecart de 9 ns : tete entiere +7 ns'] = ($hxZ15 -and [string]$hxZ15.By -ceq 'marge' -and [int]$hxZ15.Cover -eq 100 -and [int]$hxZ15.DzLo -eq 7 -and [int]$hxZ15.DzHi -eq 7 -and @(@($hxR15.Zones) | Where-Object { $_ }).Count -eq 1)
foreach ($cs in @(@('origine lecteur', @{ HeadSrc = @{ 0 = 'lecteur'; 1 = 'mesure' } }), @('methode absente', @{ HeadBy = $null }), @('methode inconnue', @{ HeadBy = @{ 0 = 'Marge'; 1 = 'asym' } }), @('reglage inactif', @{ HeadFix = $false }))) {
    $hxR15 = New-ZRep $hxE12 @() (New-HxSet $cs[1]); $null = Invoke-WriteCheckAnalysis
    $hx15["$($cs[0]) : zone locale seule"] = (-not (Get-HxZone $hxR15) -and @(@($hxR15.Zones) | Where-Object { $_ }).Count -eq 1 -and @(@($hxR15.Zones) | Where-Object { $_ -and -not $_.Head -and [int]$_.H -eq 0 -and [int]$_.C0 -eq 0 -and [int]$_.C1 -eq 79 }).Count -eq 1)
}
$hxR15 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -le 63 -and @(1, 2, 3) -contains ($c % 5)) { -9 } else { -1 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hx15['ecart median de 1 ns, zone de 80 % : zone locale seule'] = (-not (Get-HxZone $hxR15) -and @(@($hxR15.Zones) | Where-Object { $_ }).Count -eq 1 -and @(@($hxR15.Zones) | Where-Object { $_ -and [int]$_.H -eq 0 -and [int]$_.C0 -eq 0 -and [int]$_.C1 -eq 63 }).Count -eq 1)
$hxR15 = New-ZRep { param($c, $h) if ($h -ne 0) { 0 } elseif ($c -lt 40) { 14 } else { 25 } } @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hxZ15 = Get-HxZone $hxR15
$hx15['ecart de +19,5 ns : tete entiere -21 a -10 ns'] = ($hxZ15 -and [string]$hxZ15.By -ceq 'marge' -and [int]$hxZ15.Cover -eq 100 -and [int]$hxZ15.DzLo -eq -21 -and [int]$hxZ15.DzHi -eq -10 -and [math]::Abs([double]$hxZ15.E0 - 19.5) -lt 0.05 -and @(@($hxR15.Zones) | Where-Object { $_ }).Count -eq 1)
$hxR15 = New-ZRep $hxE12 @() (New-HxSet @{ ZoneFix = $false }); $null = Invoke-WriteCheckAnalysis
$hxZ15 = Get-HxZone $hxR15
$hx15['case des zones decochee : tete entiere'] = ($hxZ15 -and [string]$hxZ15.By -ceq 'marge' -and [int]$hxZ15.Cover -eq 100 -and @(@($hxR15.Zones) | Where-Object { $_ }).Count -eq 1 -and @($script:RLog) -ccontains $hxL12)
Chk 'TE15' (@($hx15.Keys | Where-Object { -not $hx15[$_] }).Count -eq 0) "$(@($hx15.Keys) -join ' ; ') ; ecarts : $(@($hx15.Keys | Where-Object { -not $hx15[$_] }) -join ', ')"

# TE16 : Get-WriteZoneHeadCover (perimetre de 100 cylindres par tete, zones donnees) : zones de meme sens reunies
# (chevauchement compte une fois), sens demande ou meilleur des deux, sens contraires non ajoutes, autre tete et cylindres
# hors du perimetre ignores, aucune zone, perimetre vide, sans controle ; Get-WriteHeadZones avec des zones fournies
# (aucune : rien) ou calculees par elle
$hxSc = @{}; foreach ($c in 0..99) { $hxSc["$c.0"] = $true; $hxSc["$c.1"] = $true }
$hxCr = @{ Scope = $hxSc }
function Get-HxCov($zs, [int]$h, [int]$sg) { $r = Get-WriteZoneHeadCover $hxCr $zs $h $sg; return "$($r.Best)/$($r.Tot)" }
$hxZa = @(@{ H = 0; C0 = 0; C1 = 49; E0 = -12.0 }, @{ H = 0; C0 = 40; C1 = 59; E0 = -10.0 }, @{ H = 0; C0 = 70; C1 = 89; E0 = -9.0 })
$hxZb = @(@{ H = 0; C0 = 0; C1 = 49; E0 = -12.0 }, @{ H = 0; C0 = 50; C1 = 99; E0 = 12.0 }, @{ H = 1; C0 = 0; C1 = 99; E0 = -20.0 })
$hxCv = @((Get-HxCov $hxZa 0 -1), (Get-HxCov $hxZa 0 0), (Get-HxCov $hxZa 0 1), (Get-HxCov $hxZa 0 -5), (Get-HxCov $hxZb 0 0), (Get-HxCov $hxZb 0 1), (Get-HxCov $hxZb 1 -1), (Get-HxCov @(@{ H = 0; C0 = 90; C1 = 140; E0 = 9.0 }) 0 0), (Get-HxCov @() 0 0))
$hxCn = Get-WriteZoneHeadCover @{ Scope = @{} } $hxZa 0 0; $hxCu = Get-WriteZoneHeadCover $null $hxZa 0 0
$hxR16 = New-ZRep $hxE12 @() $hxSetM; $null = Invoke-WriteCheckAnalysis
$hxH0 = @(Get-WriteHeadZones $hxR16 @()); $hxH1 = @(Get-WriteHeadZones $hxR16 $null)
$te16 = (($hxCv -join ' ') -ceq '80/100 80/100 0/100 80/100 50/100 50/100 100/100 10/100 0/100' -and [int]$hxCn.Tot -eq 0 -and [int]$hxCn.Best -eq 0 -and [int]$hxCu.Tot -eq 0 -and [int]$hxCu.Best -eq 0 -and
         $hxH0.Count -eq 0 -and $hxH1.Count -eq 1 -and [int]$hxH1[0].Cover -eq 100 -and [string]$hxH1[0].By -ceq 'marge')
Chk 'TE16' $te16 "couvertures : $($hxCv -join ' ') ; perimetre vide $($hxCn.Best)/$($hxCn.Tot), sans controle $($hxCu.Best)/$($hxCu.Tot) ; Get-WriteHeadZones : zones fournies vides $($hxH0.Count), calculees $($hxH1.Count)"

# TE17 (12.13 rc7) : piste 0.1 protegee d un IPF (densite non standard), avec des erreurs a chaque tour (6 hors classe)
$ipLine = "Contrôle : 1 piste(s) protégée(s) contre la copie dans l'image IPF (densité non standard), non jugée(s) : ni réécrite(s) ni comptée(s) : 0.1. Seul le logiciel lancé sur sa machine dit si la protection fonctionne."
$ipOld = 'Contrôle : 1 piste(s) non reproductible(s) ou déjà critique(s) dans la source, non comptée(s) : 0.1'
$ipSet = @{ Ignore = @{ '0.1' = $true }; IpfProt = @{ '0.1' = $true } }
$ipC = New-ZRep $zFlat @('0.1'); $null = Invoke-WriteCheckAnalysis
$te17 = [ordered]@{}
$te17['temoin sans Rep.IpfProt : 0.1 faible et reecrite'] = (@($ipC.Weak) -contains '0.1' -and $ipC.Pending.Count -gt 0)
$ipR = New-ZRep $zFlat @('0.1') $ipSet; $null = Invoke-WriteCheckAnalysis
$ipLog = @($script:RLog)
$te17['protegee : ni faible ni reecrite'] = (@(@($ipR.Weak) | Where-Object { $_ }).Count -eq 0 -and $ipR.Pending.Count -eq 0 -and $ipR.Round -eq 0)
$te17['protegee : ligne propre, une fois'] = (@($ipLog | Where-Object { $_ -ceq $ipLine }).Count -eq 1 -and @($ipLog | Where-Object { $_ -clike '*non reproductible(s) ou déjà critique(s)*' }).Count -eq 0)
$te17['protegee : 159 saines sur 160'] = (@($ipLog) -ccontains 'Contrôle complet : 160 piste(s) mesurée(s), 159 saine(s), 0 à surveiller, 0 critique(s) ou illisible(s).')
$ipR.State['0.1'].Weak = $true
$ipT = Invoke-ZComplete $ipR
$ipRow = @(@($lvAl.Items) | Where-Object { [string]$_.SubItems[1].Text -clike '*, protégée (IPF)' })
$te17['fin : 159 pistes jugees, 159 saines, pire piste autre que 0.1, marque du tableau'] = ([int]$script:LastCheck.Measured -eq 159 -and [int]$script:LastCheck.Healthy -eq 159 -and [string]$script:LastCheckScore.Worst -cne '0.1' -and
    [string]$script:LastCheck.Worst -cne '0.1' -and $ipRow.Count -eq 1 -and [string]$ipRow[0].Text -ceq '0.1')
# Version finale : etat « NON JUGÉE » (fond des pistes non jugees, icone « ? »), et non l etat brut de la piste
$te17['fin : etat NON JUGEE'] = ($ipRow.Count -eq 1 -and [string]$ipRow[0].SubItems[1].Text -ceq 'NON JUGÉE (zone instable), protégée (IPF)' -and [string]$ipRow[0].Tag.State -ceq 'hq' -and
    $ipRow[0].SubItems[1].BackColor -eq $script:AlColors[1] -and @(@($lvAl.Items) | Where-Object { [string]$_.Tag.State -ceq 'hq' }).Count -eq 1)
$te17['verdict : 159/160, piste protegee non jugee'] = ($ipT -clike "CONTRÔLE APRÈS ÉCRITURE : 159/160 pistes saines, 1 piste(s) protégée(s) contre la copie dans l'image IPF non jugée(s) : 0.1*" -and $ipT -cnotlike '*non reproductible*')
$te17['bandeau : zone instable sur une piste protegee'] = (@($script:Calls | Where-Object { $_ -ceq "Set-UnstableBanner Zone instable sur une piste protégée de l'image IPF, non jugée : 0.1" }).Count -eq 1)
$ipH = New-ZRep $zFlat @() $ipSet; $null = Invoke-WriteCheckAnalysis
$te17['protegee sans erreur : citee, jamais saine'] = (@($script:RLog) -ccontains $ipLine -and @($script:RLog) -ccontains 'Contrôle complet : 160 piste(s) mesurée(s), 159 saine(s), 0 à surveiller, 0 critique(s) ou illisible(s).')
# Critere renforce d un lecteur cible : 0.1 saine a 1 intervalle hors classe par tour : retenue (temoin), pas protegee.
# Plafond du critere (040 : TargetStrictMax, absent de ce banc ailleurs) pose pour ce cas seulement
$script:TargetStrictMax = 16
$ipK = New-ZRep $zFlat @(); $script:FakeScp[$ipK.Scps[0]][1] = New-ZTrack $zG[1] 0 1.0; $null = Invoke-WriteCheckAnalysis
$ipK2 = New-ZRep $zFlat @() $ipSet; $script:FakeScp[$ipK2.Scps[0]][1] = New-ZTrack $zG[1] 0 1.0; $null = Invoke-WriteCheckAnalysis
$te17['critere renforce : temoin 0.1 retenue, protegee non'] = (@($ipK.StrictLeft) -contains '0.1' -and @(@($ipK2.StrictLeft) | Where-Object { $_ }).Count -eq 0 -and $ipK2.Pending.Count -eq 0)
Remove-Variable -Scope script -Name TargetStrictMax
# Protegee a erreurs et 5.0 faible : seule 5.0 est reecrite
$ipW = New-ZRep $zFlat @('0.1', '5.0') $ipSet; $null = Invoke-WriteCheckAnalysis
$te17['protegee et 5.0 faible : seule 5.0 reecrite'] = ((@(@($ipW.Weak) | Where-Object { $_ }) -join ',') -ceq '5.0' -and $ipW.Pending.Count -gt 0)
$ipS = New-ZRep $zFlat @('0.1') @{ Ignore = @{ '0.1' = $true } }; $null = Invoke-WriteCheckAnalysis
$ipSLog = @($script:RLog)
$ipST = Invoke-ZComplete $ipS
$te17['Rep.Ignore seul : comme avant'] = (@($ipSLog) -ccontains $ipOld -and @($ipSLog | Where-Object { $_ -clike '*image IPF*' }).Count -eq 0 -and @(@($ipS.Weak) | Where-Object { $_ }).Count -eq 0 -and
                                         $ipST -clike 'CONTRÔLE APRÈS ÉCRITURE : 159/160 pistes saines, 1 piste(s) non reproductible(s) ou déjà critique(s) non comptée(s) : 0.1*')
$te17Bad = @($te17.Keys | Where-Object { -not $te17[$_] })
Chk 'TE17' ($te17Bad.Count -eq 0) "piste protegee d un IPF : verdict « $ipT » ; Rep.Ignore seul : « $ipST » ; ecarts : $(if ($te17Bad.Count) { $te17Bad -join ', ' } else { 'aucun' })"

# Z9 (12.11, version finale) : conseil quand les zones d une tete couvrent au moins WriteZoneHeadPct % (80) de ses cylindres
# ecrits. Perimetre fictif de 100 cylindres par tete ; zones donnees directement (tete, cylindres, sens de l ecart)
$z9Scope = @{}; foreach ($c in 0..99) { $z9Scope["$c.0"] = $true; $z9Scope["$c.1"] = $true }
function Get-Z9([object[]]$zs, $ad = $null) { return @(Get-WriteZoneHeadAdvice @{ Scope = $z9Scope; ZoneAdvice = $ad } $zs) }
function New-Z9([int]$h, [int]$c0, [int]$c1, [double]$e0) { return @{ H = $h; C0 = $c0; C1 = $c1; E0 = $e0; Dz = 0; N = 8; State = 'pending' } }
$adM = @{ KSrc = @{ 0 = 'mesure'; 1 = 'mesure' }; How = 'mesure' }
$z9Base = "Contrôle après écriture : zone(s) écartée(s) de l'attendu sur {0} % des cylindres écrits de la tête {1} ({2} sur {3}) : facteur de la disquette à revoir"
function Get-Z9Want([string]$p, [string]$h, [string]$n, [string]$tail) { return (($z9Base -f $p, $h, $n, '100') + $tail) }
$z9 = [ordered]@{
    '79 %' = ((Get-Z9 @((New-Z9 0 0 78 12.0)) $adM).Count -eq 0)
    '80 %' = (((Get-Z9 @((New-Z9 0 0 79 12.0)) $adM) -join '|') -ceq (Get-Z9Want '80' '0' '80' ", refaites la mesure sur l'image."))
    'deux morceaux de meme sens, 40 + 40' = (((Get-Z9 @((New-Z9 0 0 39 12.0), (New-Z9 0 50 89 9.0)) $adM) -join '|') -ceq (Get-Z9Want '80' '0' '80' ", refaites la mesure sur l'image."))
    'deux morceaux de meme sens, 40 + 39' = ((Get-Z9 @((New-Z9 0 0 39 -12.0), (New-Z9 0 50 88 -9.0)) $adM).Count -eq 0)
    'sens contraires, 40 + 45' = ((Get-Z9 @((New-Z9 0 0 39 12.0), (New-Z9 0 50 94 -9.0)) $adM).Count -eq 0)
    'une tete seule' = (((Get-Z9 @((New-Z9 0 0 9 12.0), (New-Z9 1 10 99 -12.0)) $adM) -join '|') -ceq (Get-Z9Want '90' '1' '90' ", refaites la mesure sur l'image."))
    'cylindres hors du perimetre' = ((Get-Z9 @((New-Z9 0 25 140 12.0)) $adM).Count -eq 0)
    'facteur de la marque, case decochee' = (((Get-Z9 @((New-Z9 0 0 84 12.0)) @{ KSrc = @{ 0 = 'lecteur'; 1 = 'lecteur' }; How = 'slow' }) -join '|') -ceq (Get-Z9Want '85' '0' '85' " ; pour le mesurer sur l'image avant l'écriture, cochez « Mesurer la disquette avant l'écriture lente », avec la mesure « sur l'image à écrire »."))
    'k = 1, ecriture rapide' = (((Get-Z9 @((New-Z9 1 0 84 12.0)) @{ KSrc = @{ 0 = 'defaut'; 1 = 'defaut' }; How = 'fast' }) -join '|') -ceq (Get-Z9Want '85' '1' '85' " ; pour le mesurer sur l'image avant l'écriture, écrivez l'image en écriture lente, avec « Mesurer la disquette avant l'écriture lente » cochée et la mesure « sur l'image à écrire »."))
    'mesure faite sans determiner ce facteur' = (((Get-Z9 @((New-Z9 0 0 84 12.0)) @{ KSrc = @{ 0 = 'lecteur'; 1 = 'mesure' }; How = 'mesure' }) -join '|') -ceq (Get-Z9Want '85' '0' '85' ", refaites la mesure sur l'image."))
    'aucune consigne possible' = (((Get-Z9 @((New-Z9 0 0 84 12.0)) @{ KSrc = @{ 0 = 'lecteur'; 1 = 'lecteur' }; How = '' }) -join '|') -ceq (Get-Z9Want '85' '0' '85' '.') -and ((Get-Z9 @((New-Z9 0 0 84 12.0)) $null) -join '|') -ceq (Get-Z9Want '85' '0' '85' '.'))
}
# Relecture de la version finale : perimetre pris tete par tete (champ Pistes : tete 0 sur 100 cylindres, tete 1 sur 60) :
# 48 cylindres de la tete 1 sur ses 60 font 80 % (sur 100, 48 %) ; pourcentage tronque : 85 sur 99 donne 85 % (85,9)
$z9Sc2 = @{}; foreach ($c in 0..99) { $z9Sc2["$c.0"] = $true }; foreach ($c in 0..59) { $z9Sc2["$c.1"] = $true }
$z9Sc3 = @{}; foreach ($c in 0..98) { $z9Sc3["$c.0"] = $true; $z9Sc3["$c.1"] = $true }
$z9['perimetre par tete'] = ((@(Get-WriteZoneHeadAdvice @{ Scope = $z9Sc2; ZoneAdvice = $adM } @((New-Z9 1 0 47 12.0))) -join '|') -ceq (($z9Base -f '80', '1', '48', '60') + ", refaites la mesure sur l'image."))
$z9['pourcentage tronque'] = ((@(Get-WriteZoneHeadAdvice @{ Scope = $z9Sc3; ZoneAdvice = $adM } @((New-Z9 0 0 84 12.0))) -join '|') -ceq (($z9Base -f '85', '0', '85', '99') + ", refaites la mesure sur l'image."))
$script:Lang = 'en'; $z9En = @(Get-Z9 @((New-Z9 0 0 84 12.0)) @{ KSrc = @{ 0 = 'lecteur'; 1 = 'lecteur' }; How = 'slow' }) -join '|'; $script:Lang = 'fr'
$z9['anglais'] = ($z9En -ceq 'Post-write check: zone(s) away from the expected value over 85% of the written cylinders of head 0 (85 of 100): disk factor to be reviewed; to measure it on the image before writing, check "Measure the disk before the slow write", with the "on the image to write" measure.')
Chk 'Z9' ($script:WriteZoneHeadPct -eq 80 -and @($z9.Keys | Where-Object { -not $z9[$_] }).Count -eq 0) "seuil $($script:WriteZoneHeadPct) % : 79 % rien, 80 % une ligne ; morceaux de meme sens additionnes, de sens contraires non ; tete par tete, perimetre de chaque tete ; pourcentage tronque ; consigne selon la mesure qui a precede l ecriture (How) ; anglais « $z9En » ; ecarts : $(@($z9.Keys | Where-Object { -not $z9[$_] }) -join ', ')"

# Z10 : vraie Invoke-WriteCheckAnalysis, ecart de +20 ns sur les cylindres 0 a 71 de la tete 0 (72 sur 80, 90 %) et
# facteur mesure sur la disquette : la ligne du conseil suit celle des zones ; zones et commandes de la passe 1 comme sans
# conseil (meme Rep sans ZoneAdvice : memes commandes)
$zBig = { param($c, $h) if ($h -eq 0 -and $c -le 71) { 20 } else { 0 } }
$script:RLog.Clear(); $script:Calls.Clear()
$r10 = New-ZRep $zBig @() @{ ZoneAdvice = $adM }
$null = Invoke-WriteCheckAnalysis
$log10 = @($script:RLog); $i10 = -1; for ($q = 0; $q -lt $log10.Count; $q++) { if ($log10[$q] -like "Contrôle après écriture : 1 zone(s) écartée(s) de l'attendu*") { $i10 = $q } }
$adv10 = "Contrôle après écriture : zone(s) écartée(s) de l'attendu sur 90 % des cylindres écrits de la tête 0 (72 sur 80) : facteur de la disquette à revoir, refaites la mesure sur l'image."
$cmd10 = @(Get-ZCmds $r10); $zz10 = Get-ZZones $r10
$script:RLog.Clear()
$r10b = New-ZRep $zBig @() @{ ZoneAdvice = $null }
$null = Invoke-WriteCheckAnalysis
$cmd10b = @(Get-ZCmds $r10b)
$z10 = ($i10 -ge 0 -and $i10 + 1 -lt $log10.Count -and $log10[$i10 + 1] -ceq $adv10 -and @($log10 | Where-Object { $_ -like '*facteur de la disquette à revoir*' }).Count -eq 1 -and $zz10 -ceq 'h0 c0-71 20.0 -10 pending' -and ($cmd10 -join "`n") -ceq ($cmd10b -join "`n") -and @($script:RLog | Where-Object { $_ -like '*facteur de la disquette à revoir.' }).Count -eq 1)
Chk 'Z10' $z10 "zone $zz10 : ligne suivante « $(if ($i10 -ge 0 -and $i10 + 1 -lt $log10.Count) { $log10[$i10 + 1] } else { 'absente' }) » ; commandes de la passe 1 identiques sans ZoneAdvice ($($cmd10.Count)) ; sans ZoneAdvice : le fait seul"

# Z11 (12.11, version finale, relecture du banc) : zone jugee sur des pistes appariees, retenues a la detection et saines a
# la relecture ; ecarts medians d avant et d apres sur ces memes pistes (vraies Invoke-WriteCheckAnalysis et
# Complete-WriteZonePass). Ecart par paliers dans la zone de la tete 0 c20-39 (c20-29 et c30-39). Valeurs « avant » :
# ce que donnait le jugement de la rc7 (apres sur toutes les pistes saines relues de la zone, avant de la detection)
$zR = "(relecture par le lecteur Banc 1)"; $zBack = "correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante."
function Invoke-ZPair([double[]]$before, $weak0, [double[]]$after, $weak1) {
    # Detection (controle complet) puis relecture de la passe 1 ; rend le controle, journal de la relecture dans RLog
    $script:ZB = $before; $script:ZA = $after
    $r = New-ZRep { param($c, $h) if ($h -eq 0 -and $c -ge 20 -and $c -le 29) { $script:ZB[0] } elseif ($h -eq 0 -and $c -ge 30 -and $c -le 39) { $script:ZB[1] } else { 0 } } $weak0
    $null = Invoke-WriteCheckAnalysis
    Set-ZReads $r { param($c, $h) if ($h -eq 0 -and $c -ge 20 -and $c -le 29) { $script:ZA[0] } elseif ($h -eq 0 -and $c -ge 30 -and $c -le 39) { $script:ZA[1] } else { 0 } } $weak1
    $script:RLog.Clear()
    $null = Invoke-WriteCheckAnalysis
    return $r
}
function Get-ZLine($rep) { return @($script:RLog | Where-Object { $_ -like 'Zone écartée*' }) -join ' | ' }
$z11 = [ordered]@{}; $z11d = [ordered]@{}
# a) scenario du banc : +10 / +30 ns, piste 25.0 faible a la detection (et 60.1 hors zone), guerie a la relecture,
#    relecture identique sur les 19 pistes de E0 : reprise, « 0 sur 1 » (rc7 : apres sur 20 pistes, +20, gardee)
$ra = Invoke-ZPair @(10, 30) @('25.0', '60.1') @(10, 30) @()
$la = Get-ZLine $ra
$z11['a) banc : reprise'] = ((Get-ZZones $ra) -ceq 'h0 c20-39 30.0 -15 back' -and [int]$ra.Zones[0].N -eq 19 -and [int]$ra.Zones[0].NP -eq 19 -and @($ra.Zones[0].Tracks) -contains '25.0' -and
    $la -ceq "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +30,0 ns avant, +30,0 ns après la correction de -15 ns $zR : $zBack" -and @($ra.Weak) -contains '25.0' -and [string]$ra.HeadPrecomp[0] -ceq '0=40:40=80')
$z11d['a'] = "$(Get-ZZones $ra), $($ra.Zones[0].NP) pistes appariees : $la"
$ra.Weak = @(); $script:RLog.Clear()
$ta = Invoke-ZComplete $ra
$z11['a) banc : verdict 0 sur 1'] = ($ta -like "*; zones écartées de l'attendu corrigées : 0 sur 1 (relu par le lecteur Banc 1, pas par le lecteur cible Atelier 2)" -and ([string]$script:LastRes.AsymLine).EndsWith(' ; zones corrigées : 0 sur 1'))
$z11d['a verdict'] = Get-Short $ta 220
# b) correction efficace sur les pistes appariees : +12 / +40 -> +6 / +34, 35.0 faible a la detection puis guerie a +34 :
#    gardee (rc7 : apres sur 20 pistes, +20, reprise)
$rb = Invoke-ZPair @(12, 40) @('35.0') @(6, 34) @()
$lb = Get-ZLine $rb
$z11['b) efficace : gardee'] = ((Get-ZZones $rb) -ceq 'h0 c20-39 12.0 -6 ok' -and [int]$rb.Zones[0].NP -eq 19 -and
    $lb -ceq "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +12,0 ns avant, +6,0 ns après la correction de -6 ns $zR : correction gardée." -and [string]$rb.HeadPrecomp[0] -ceq '0=40:20=34:40=80')
$z11d['b'] = "$(Get-ZZones $rb) : $lb"
# c) pistes saines a la detection devenues faibles (37.0 a 39.0) : hors des deux medianes. +10 / +30 relue identique : E0 de
#    la detection +20 (20 pistes), +10 sur les 17 appariees : reprise (avant de la detection : gardee) ; +10 / +30 -> +2 / +20 :
#    gardee ; la ligne dit sur combien de pistes
$rc = Invoke-ZPair @(10, 30) @() @(10, 30) @('37.0', '38.0', '39.0')
$lc = Get-ZLine $rc
$z11['c) devenues faibles, relue identique : reprise'] = ((Get-ZZones $rc) -ceq 'h0 c20-39 20.0 -10 back' -and [int]$rc.Zones[0].NP -eq 17 -and [math]::Abs([double]$rc.Zones[0].E0P - 10) -lt 0.01 -and
    $lc -ceq "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +10,0 ns avant, +10,0 ns après la correction de -10 ns (relecture par le lecteur Banc 1, sur les 17 pistes saines aux deux relectures) : $zBack")
$z11d['c'] = "$(Get-ZZones $rc) : $lc"
$rc2 = Invoke-ZPair @(10, 30) @() @(2, 20) @('37.0', '38.0', '39.0')
$lc2 = Get-ZLine $rc2
$z11['c) devenues faibles, efficace : gardee'] = ((Get-ZZones $rc2) -ceq 'h0 c20-39 20.0 -10 ok' -and
    $lc2 -ceq "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +10,0 ns avant, +2,0 ns après la correction de -10 ns (relecture par le lecteur Banc 1, sur les 17 pistes saines aux deux relectures) : correction gardée.")
$z11d['c2'] = "$(Get-ZZones $rc2) : $lc2"
# d) 12 pistes retenues a +14 sur c20-39 (8 faibles a la detection, deux par deux) ; a la relecture (+7) les 8 gueries et 5
#    retenues devenues faibles : 15 pistes saines relues, 7 appariees : reprise ; 4 devenues faibles : 8 appariees, gardee
$w0 = @('24.0', '25.0', '27.0', '28.0', '30.0', '31.0', '33.0', '34.0')
$rd = Invoke-ZPair @(14, 14) $w0 @(7, 7) @('35.0', '36.0', '37.0', '38.0', '39.0')
$ld = Get-ZLine $rd
$rd8 = Invoke-ZPair @(14, 14) $w0 @(7, 7) @('36.0', '37.0', '38.0', '39.0')
$ld8 = Get-ZLine $rd8
$z11['d) 7 appariees sur 15 saines : reprise, 8 : gardee'] = ((Get-ZZones $rd) -ceq 'h0 c20-39 14.0 -7 back' -and [int]$rd.Zones[0].N -eq 12 -and [int]$rd.Zones[0].NP -eq 7 -and
    $ld -ceq "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +14,0 ns avant la correction de -7 ns, 7 piste(s) saine(s) aux deux relectures, il en faut 8 : $zBack" -and
    (Get-ZZones $rd8) -ceq 'h0 c20-39 14.0 -7 ok' -and [int]$rd8.Zones[0].NP -eq 8 -and $ld8 -ceq "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +14,0 ns avant, +7,0 ns après la correction de -7 ns $zR : correction gardée.")
$z11d['d'] = "$(Get-ZZones $rd) : $ld ; $(Get-ZZones $rd8)"
# e) bords, Complete-WriteZonePass reelle avec Get-WriteZoneGap remplacee (valeurs exactes) : 8 pistes a +14 et 8 a +40 a la
#    detection (E0 +27, correction -14), les 8 a +40 devenues faibles (E0 apparie +14) : apres +7, rapprochement de 7 = 0,5 x 14
#    (gardee), +7,01 (reprise) ; 8 pistes a +14 (correction -7) : apres -8 (gardee), -8,01 (reprise) ; sens negatif, 8 pistes
#    a -14 (correction +7) : apres +8 (gardee), +8,01 (reprise), -10,5 (gardee), -10,51 (reprise)
function Test-ZEdge([double]$e0, [int]$dz, [hashtable]$map, [hashtable]$after) {
    $script:ZAfter = $after
    function Get-WriteZoneGap($rep, [string]$k) { if ($script:ZAfter.ContainsKey($k)) { return [double]$script:ZAfter[$k] }; return $null }
    $z = @{ H = 0; C0 = 20; C1 = 39; E0 = $e0; Dz = $dz; N = $map.Count; E0Map = $map; State = 'pending'; E1 = $null; Tracks = (Sort-TrackKeys @($map.Keys)) }
    $script:RLog.Clear()
    $null = Complete-WriteZonePass @{ Zones = @($z); ZonePass = $true; TargetSrc = 'Banc 1' } @()
    return [string]$z.State
}
function New-ZMap([int]$c0, [int]$n, [double]$v) { $m = @{}; for ($c = $c0; $c -lt $c0 + $n; $c++) { $m["$c.0"] = $v }; return $m }
$mHalf = New-ZMap 20 8 14; foreach ($k in @((New-ZMap 28 8 40).Keys)) { $mHalf[$k] = 40.0 }
$e11 = @((Test-ZEdge 27 -14 $mHalf (New-ZMap 20 8 7)))
$l11 = @($script:RLog)
$e11 += @((Test-ZEdge 27 -14 $mHalf (New-ZMap 20 8 7.01)),
          (Test-ZEdge 14 -7 (New-ZMap 20 8 14) (New-ZMap 20 8 (-8))), (Test-ZEdge 14 -7 (New-ZMap 20 8 14) (New-ZMap 20 8 (-8.01))),
          (Test-ZEdge (-14) 7 (New-ZMap 20 8 (-14)) (New-ZMap 20 8 8)), (Test-ZEdge (-14) 7 (New-ZMap 20 8 (-14)) (New-ZMap 20 8 8.01)),
          (Test-ZEdge (-14) 7 (New-ZMap 20 8 (-14)) (New-ZMap 20 8 (-10.5))), (Test-ZEdge (-14) 7 (New-ZMap 20 8 (-14)) (New-ZMap 20 8 (-10.51))))
$z11['e) bords'] = (($e11 -join ' ') -ceq 'ok back ok back ok back ok back' -and ($l11 -join '|') -ceq "Zone écartée de l'attendu, tête 0 c20-39 : écart médian +14,0 ns avant, +7,0 ns après la correction de -14 ns (relecture par le lecteur Banc 1, sur les 8 pistes saines aux deux relectures) : correction gardée.")
$z11d['e'] = "$($e11 -join ' ') (ok back ok back ok back ok back attendu) ; $($l11 -join '|')"
# f) textes : cle du nombre de pistes remplacee dans la section « rc7 », deux cles nouvelles, memes jalons, anglais
$k11 = @("Zone écartée de l'attendu, {0} : écart médian {1} ns avant la correction de {2} ns, {3} piste(s) saine(s) aux deux relectures, il en faut {4} : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante.",
         "Zone écartée de l'attendu, {0} : écart médian {1} ns avant, {2} ns après la correction de {3} ns (relecture par le lecteur {4}, sur les {5} pistes saines aux deux relectures) : correction gardée.",
         "Zone écartée de l'attendu, {0} : écart médian {1} ns avant, {2} ns après la correction de {3} ns (relecture par le lecteur {4}, sur les {5} pistes saines aux deux relectures) : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante.")
$bad11 = @($k11 | Where-Object { -not $script:I18n.ContainsKey($_) -or (@([regex]::Matches($_, '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '') -ne (@([regex]::Matches([string]$script:I18n[$_], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join '') })
$z11['f) textes'] = ($bad11.Count -eq 0 -and -not $script:I18n.ContainsKey("Zone écartée de l'attendu, {0} : écart médian {1} ns avant la correction de {2} ns, {3} piste(s) saine(s) relue(s) après, il en faut {4} : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante.") -and
    [string]$script:I18n[$k11[1]] -ceq 'Zone away from the expected value, {0}: median gap {1} ns before, {2} ns after the {3} ns correction (read back by drive {4}, over the {5} tracks healthy at both read-backs): correction kept.')
Chk 'Z11' (@($z11.Keys | Where-Object { -not $z11[$_] }).Count -eq 0) "$(@($z11d.Keys | ForEach-Object { "$_ : $($z11d[$_])" }) -join ' || ') ; ecarts : $(@($z11.Keys | Where-Object { -not $z11[$_] }) -join ', ')"

# Z12 (12.15 rc3, P5) : regle WriteZoneNoLower (040), livree inactive : zone a ecart positif d une tete au facteur mesure et au
# plus 1 : ni corrigee ni reecrite, une ligne de journal. Jeu de Z2 (tete 0 : +14 et +40 ns ; tete 1 : -20 ns ; pistes
# faibles 25.0, 45.0 et 60.1). Regle inactive : commandes de Z2 quels que soient le facteur et son origine. Regle active :
# facteur 0,8 et 1 : seule la zone de la tete 1 est corrigee, les pistes faibles de la tete 0 gardent la courbe d origine ;
# facteur 1,2, non mesure, origine ou facteur inconnu : comme Z2 ; facteur lu tete par tete
$z12Def = $script:WriteZoneNoLower
$z12Ms = @{ 0 = 'mesure'; 1 = 'mesure' }
function Invoke-Z12([bool]$on, [hashtable]$set, [scriptblock]$ef = $zMain, $weak = $zWeak, [string]$lang = 'fr') {
    $script:WriteZoneNoLower = $on
    $r = New-ZRep $ef $weak $set
    $script:Lang = $lang; $null = Invoke-WriteCheckAnalysis; $script:Lang = 'fr'
    $script:WriteZoneNoLower = $z12Def
    return @{ R = $r; Z = (Get-ZZones $r); C = (@(Get-ZCmds $r) -join "`n"); L = @($script:RLog | Where-Object { $_ -like '*constatée(s)*' -or $_ -like '*noted, not corrected*' }); D = @($script:RLog | Where-Object { $_ -ceq $det2 }).Count; End = (@($script:Calls) -ccontains 'Complete-WriteCheck') }
}
$z12All = 'h0 c20-39 14.0 -7 pending ; h0 c50-69 40.0 -15 pending ; h1 c0-19 -20.0 10 pending'
$z12Same = { param($x) $x.Z -ceq $z12All -and $x.C -ceq ($want2 -join "`n") -and $x.L.Count -eq 0 -and $x.D -eq 1 -and -not $x.R.ContainsKey('ZoneKept') }
$want12 = @("erase --drive=0 --hfreq --tracks=c=25,45:h=0", "write --drive=0 --retries=10 --precomp 0=40:40=80 --tracks=c=25,45:h=0 `"image-factice.adf`"",
            "erase --drive=0 --hfreq --tracks=c=$($c1):h=1", "write --drive=0 --retries=10 --precomp 0=0:10=70:20=60 --tracks=c=$($c1):h=1 `"image-factice.adf`"",
            "read --drive=0 --revs=3 --tracks=c=25,45:h=0 check-r1-0.scp", "read --drive=0 --revs=3 --tracks=c=$($c1):h=1 check-r1-1.scp")
$line12 = "Contrôle après écriture : 2 zone(s) constatée(s), non corrigée(s) (tête 0 c20-39 : écart médian +14,0 ns ; tête 0 c50-69 : écart médian +40,0 ns) : la relecture par le lecteur Banc 1 y demanderait moins de précompensation, mais le facteur mesuré de la disquette ne dépasse pas 1 pour la tête concernée ; la précompensation écrite pour le lecteur Atelier 2 y est gardée."
$z12 = [ordered]@{}
$z12['constante livree inactive'] = ($z12Def -is [bool] -and -not $z12Def)
foreach ($k in 0.8, 1.0, 1.2) { $z12["inactive, facteur $k : comme Z2"] = (& $z12Same (Invoke-Z12 $false @{ HeadSrc = $z12Ms; HeadK = @{ 0 = $k; 1 = $k } })) }
foreach ($k in 0.8, 1.0) {
    $x = Invoke-Z12 $true @{ HeadSrc = $z12Ms; HeadK = @{ 0 = $k; 1 = $k } }
    $z12["active, facteur $k : hausse seule, ligne"] = ($x.Z -ceq 'h1 c0-19 -20.0 10 pending' -and $x.C -ceq ($want12 -join "`n") -and $x.L.Count -eq 1 -and $x.L[0] -ceq $line12 -and @($x.R.ZoneKept).Count -eq 2 -and [string]$x.R.HeadPrecomp[0] -ceq '0=40:40=80')
}
$z12['active, facteur 1,2 : comme Z2'] = (& $z12Same (Invoke-Z12 $true @{ HeadSrc = $z12Ms; HeadK = @{ 0 = 1.2; 1 = 1.2 } }))
$z12['active, facteur de la marque : comme Z2'] = (& $z12Same (Invoke-Z12 $true @{ HeadSrc = @{ 0 = 'lecteur'; 1 = 'defaut' }; HeadK = @{ 0 = 0.8; 1 = 0.8 } }))
$z12['active, facteur de l autre tete : comme Z2'] = (& $z12Same (Invoke-Z12 $true @{ HeadSrc = @{ 0 = 'tete'; 1 = 'mesure' }; HeadK = @{ 0 = 0.8; 1 = 0.8 } }))
$z12['active, origine inconnue : comme Z2'] = (& $z12Same (Invoke-Z12 $true @{ HeadK = @{ 0 = 0.8; 1 = 0.8 } }))
$z12['active, facteur inconnu : comme Z2'] = (& $z12Same (Invoke-Z12 $true @{ HeadSrc = $z12Ms }))
$zTwo = { param($c, $h) if ($c -ge 20 -and $c -le 39) { 20 } else { 0 } }
$x = Invoke-Z12 $true @{ HeadSrc = $z12Ms; HeadK = @{ 0 = 1.2; 1 = 0.8 } } $zTwo @()
$z12['active, tete par tete (1,2 et 0,8)'] = ($x.Z -ceq 'h0 c20-39 20.0 -10 pending' -and $x.L.Count -eq 1 -and $x.L[0].Contains('1 zone(s)') -and $x.L[0].Contains('(tête 1 c20-39 : écart médian +20,0 ns)'))
# Aucune autre zone ni piste faible : aucune commande, controle termine ; fin de disque a ecart negatif : corrigee
$x = Invoke-Z12 $true @{ HeadSrc = $z12Ms; HeadK = @{ 0 = 0.8; 1 = 0.8 } } $zTwo @()
$z12['active, rien d autre a corriger : controle termine'] = ($x.Z -ceq '' -and $x.C -ceq '' -and $x.R.Round -eq 0 -and $x.End -and $x.L.Count -eq 1 -and -not $x.R.ZonePass)
$zEndN = { param($c, $h) if ($h -eq 0 -and $c -ge 68) { -20 } elseif ($h -eq 0 -and $c -ge 4 -and $c -le 18) { 20 } else { 0 } }
$x = Invoke-Z12 $true @{ HeadSrc = $z12Ms; HeadK = @{ 0 = 0.8; 1 = 0.8 } } $zEndN @()
$z12['active, fin de disque a -20 ns : hausse gardee'] = ($x.Z -ceq 'h0 c68-79 -20.0 10 pending' -and $x.C.Contains('--precomp 0=40:40=80:68=90:80=80 --tracks=c=68-79:h=0') -and $x.L.Count -eq 1 -and $x.L[0].Contains('tête 0 c4-18'))
# Tete entiere : ecart positif de toute la tete, facteur non mesure, ou mesure par la marge a 0,8 : corrigee comme avant
$zHd = { param($c, $h) if ($h -eq 0) { 40 } else { 0 } }
foreach ($st in @(@{ ZoneFix = $true; HeadFix = $true; HeadSrc = @{ 0 = 'lecteur'; 1 = 'mesure' }; HeadK = @{ 0 = 0.8; 1 = 0.8 } }, @{ ZoneFix = $true; HeadFix = $true; HeadSrc = $z12Ms; HeadBy = @{ 0 = 'marge'; 1 = 'asym' }; HeadK = @{ 0 = 0.8; 1 = 0.8 } })) {
    $x0 = Invoke-Z12 $false $st $zHd @(); $x1 = Invoke-Z12 $true $st $zHd @()
    $z12["active, tete entiere ($($st.HeadSrc[0])) inchangee"] = (@($x1.R.Zones).Count -eq 1 -and $x1.R.Zones[0].Head -and [int]$x1.R.Zones[0].Dz -lt 0 -and $x1.C -ceq $x0.C -and $x1.C -cne '' -and $x1.L.Count -eq 0)
}
# Ecriture rapide (profil commun) ; case des zones decochee : la ligne de toujours, une seule ; anglais
$x = Invoke-Z12 $true @{ HeadSrc = $z12Ms; HeadK = @{ 0 = 0.9; 1 = 0.9 }; HeadPrecomp = $null; Base = $fastBase } $zTwo @('60.1')
$z12['active, ecriture rapide : profil commun garde'] = ($x.Z -ceq '' -and $x.L.Count -eq 1 -and $null -eq $x.R.HeadPrecomp -and $x.C.Contains('write --drive=0 --retries=10 --precomp 0=40:40=80 --tracks=c=60:h=1') -and -not $x.C.Contains('c=20-39'))
$x = Invoke-Z12 $true @{ HeadSrc = $z12Ms; HeadK = @{ 0 = 0.8; 1 = 0.8 }; ZoneFix = $false }
$z12['active, case decochee : ligne de toujours'] = ($x.L.Count -eq 0 -and @($script:RLog) -ccontains $want5n -and $x.C -ceq ($want5 -join "`n"))
$x = Invoke-Z12 $true @{ HeadSrc = $z12Ms; HeadK = @{ 0 = 0.8; 1 = 0.8 } } $zMain $zWeak 'en'
$z12['active, anglais'] = ($x.L.Count -eq 1 -and $x.L[0].StartsWith('Post-write check: 2 zone(s) noted, not corrected (') -and $x.L[0].EndsWith('the precompensation written for drive Atelier 2 is kept there.') -and $x.L[0] -notmatch '[éèà]')
$z12Bad = @($z12.Keys | Where-Object { -not $z12[$_] })
Chk 'Z12' ($z12Bad.Count -eq 0) "$($z12.Count) cas : $(@($z12.Keys) -join ' ; ')  ; anglais : « $(Get-Short ([string]$x.L[0]) 90) » ; ecarts : $(if ($z12Bad.Count) { $z12Bad -join ' ; ' } else { 'aucun' })"

# ---------------------------------------------------------------- TR : score sur la tendance de l ecart par tete (12.13)
"--- TR : score d une ecriture pour un lecteur cible juge sur la tendance de l ecart de chaque tete (12.13)"
# Jeu fictif : cellule de 2 000 ns, exces de 30 ns, gain 2 : attendue 0,030 ; d3 = d4 = 0,015 + e / 2 : ecart juge e
function New-StateTr([scriptblock]$dev0, [scriptblock]$dev1, [int]$nCyl = 40) {
    $trSt = @{}
    foreach ($trC in 0..($nCyl - 1)) {
        foreach ($trH in 0, 1) {
            $trE = [double](& $(if ($trH -eq 0) { $dev0 } else { $dev1 }) $trC)
            $trM = Get-TrackMetrics (New-TrackX (0.015 + $trE / 2) (0.015 + $trE / 2)); Set-TrackAsymExpected $trM 30 2.0; $trSt["$trC.$trH"] = $trM
        }
    }
    return $trSt
}
# TR1 : tete 0, ecart 0,010 partout et 0,060 sur le cylindre 17 ; tete 1, ecart 0,004 + 0,0005 x cylindre. Le score de la
# piste ecartee rejoint celui de sa tete (57 + 2000 x 0,010 = 77 au lieu de 177) ; AsymDev et AsymGap gardes ; la tete 1
# suit sa droite ; piste sans asymetrie attendue et piste illisible : rien
$trSt1 = New-StateTr { param($c) if ($c -eq 17) { 0.060 } else { 0.010 } } { param($c) 0.004 + 0.0005 * $c }
$trPlain = Get-TrackMetrics (New-TrackX 0.016 0.018); $trSt1['40.0'] = $trPlain; $trBad = Get-TrackMetrics @(); $trSt1['41.0'] = $trBad
$trSc0 = [double]$trSt1['17.0'].Score; $trScPlain = [double]$trPlain.Score
$trN1 = Set-AsymHeadTrend $trSt1
$trM17 = $trSt1['17.0']; $trM5 = $trSt1['5.0']; $trH1a = $trSt1['0.1']; $trH1b = $trSt1['39.1']
$tr1a = ($trN1 -eq 80 -and $trSc0 -eq 177 -and [double]$trM17.Score -eq 77 -and [double]$trM5.Score -eq 77 -and (Test-NearX $trM17.AsymJudge 0.010) -and [math]::Abs([double]$trM17.AsymDev - 0.060) -lt 1e-9 -and [math]::Abs([double]$trM17.AsymGap - 0.060) -lt 1e-9)
$tr1b = ([math]::Abs([double]$trH1a.AsymJudge - 0.004) -lt 0.0006 -and [math]::Abs([double]$trH1b.AsymJudge - 0.0235) -lt 0.0006 -and [double]$trH1b.Score -gt [double]$trH1a.Score -and [double]$trH1b.Score -eq [math]::Round(57 + 2000 * [double]$trH1b.AsymJudge, 0))
$tr1c = ($null -eq $trPlain.AsymJudge -and [double]$trPlain.Score -eq $trScPlain -and $null -eq $trBad.AsymJudge -and (Set-AsymHeadTrend $null) -eq 0 -and (Set-AsymHeadTrend @{}) -eq 0)
Chk 'TR1' ($tr1a -and $tr1b -and $tr1c) "$trN1 pistes jugees sur la tendance (80) ; piste 17.0 a l ecart de 0,060 parmi des pistes a 0,010 : score $trSc0 -> $($trM17.Score) (177 -> 77), AsymDev et AsymGap gardes ($tr1a) ; tete 1 en pente : ecart juge $(([double]$trH1a.AsymJudge).ToString('0.0000', $inv)) au cylindre 0 et $(([double]$trH1b.AsymJudge).ToString('0.0000', $inv)) au cylindre 39 ($tr1b) ; piste sans attendue, piste illisible, table vide ou absente : rien ($tr1c)"
# TR2 : la droite ne juge jamais un ecart negatif (ecart 0,020 - 0,001 x cylindre, nul a partir du cylindre 20)
$trSt2 = New-StateTr { param($c) [math]::Max(0.0, 0.020 - 0.001 * $c) } { param($c) 0.006 }
[void](Set-AsymHeadTrend $trSt2)
$trNeg = @($trSt2.Keys | Where-Object { [double]$trSt2[$_].AsymJudge -lt 0 }).Count
$tr2 = ($trNeg -eq 0 -and [double]$trSt2['39.0'].AsymJudge -eq 0 -and [double]$trSt2['39.0'].Score -eq 57 -and [double]$trSt2['0.0'].AsymJudge -gt 0.010 -and (Test-NearX $trSt2['20.1'].AsymJudge 0.006))
Chk 'TR2' $tr2 "ecart decroissant jusqu a zero : aucun ecart juge negatif ($trNeg), cylindre 39 juge a $(([double]$trSt2['39.0'].AsymJudge).ToString('0.0000', $inv)) (score $($trSt2['39.0'].Score)), cylindre 0 a $(([double]$trSt2['0.0'].AsymJudge).ToString('0.0000', $inv)) ; tete 1 constante a 0,006"
# TR3 : reaffichage : Set-TrackAsymExpected remet le score de la piste seule, Set-AsymHeadTrend repose la tendance, deux
# appels de suite rendent les memes valeurs ; une tete d une seule piste garde son ecart
Set-TrackAsymExpected $trM17 30 2.0
$trReset = ($null -eq $trM17.AsymJudge -and [double]$trM17.Score -eq 177)
[void](Set-AsymHeadTrend $trSt1); $trAgain = @([double]$trM17.Score, [double]$trH1b.Score, [double]$trH1b.AsymJudge)
[void](Set-AsymHeadTrend $trSt1)
$trOne = @{ '7.0' = (Get-TrackMetrics (New-TrackX 0.040 0.040)) }; Set-TrackAsymExpected $trOne['7.0'] 30 2.0; $trOneN = Set-AsymHeadTrend $trOne
$tr3 = ($trReset -and $trAgain[0] -eq 77 -and [double]$trM17.Score -eq 77 -and [double]$trH1b.Score -eq $trAgain[1] -and [double]$trH1b.AsymJudge -eq $trAgain[2] -and $trOneN -eq 1 -and [math]::Abs([double]$trOne['7.0'].AsymJudge - 0.050) -lt 1e-9 -and [double]$trOne['7.0'].Score -eq 157)
Chk 'TR3' $tr3 "asymetrie attendue reposee : score de la piste seule ($trReset) ; tendance reposee : 77 ; deux appels de suite : memes valeurs ; tete d une seule piste : son ecart (score $($trOne['7.0'].Score))"
# TR4 : resume : DevPoints compte ce que compte le score (moyenne des ecarts juges), « In » et le jugement par tete
# restent ceux de chaque piste (la piste 17.0, a 0,060, est hors de la classe verte)
$trOk4 = @($trSt1.Keys | Where-Object { -not $trSt1[$_].Bad } | ForEach-Object { $trSt1[$_] })
$trS4 = Get-AsymSummary $trOk4
$trSum = 0.0; foreach ($trM in $trOk4) { $trSum += $(if ($null -ne $trM.AsymJudge) { [double]$trM.AsymJudge } else { [double]$trM.Asym }) }
$trWant = [int][math]::Round(2000 * $trSum / $trOk4.Count)
$trIn = @($trOk4 | Where-Object { $null -ne $_.AsymExp -and [double]$_.AsymDev -lt 0.02 }).Count
$tr4 = ([int]$trS4.NExp -eq 80 -and [int]$trS4.DevPoints -eq $trWant -and [int]$trS4.In -eq $trIn -and $trIn -lt 80 -and [double]$trM17.AsymDev -ge 0.05)
Chk 'TR4' $tr4 "resume : $($trS4.NExp) pistes a asymetrie attendue, part de l ecart dans le score moyen $($trS4.DevPoints) point(s) (attendu $trWant), $($trS4.In) piste(s) dans la classe verte, comptees piste par piste ($trIn)"
# TR5 : vrai Show-WriteCheckTable : la case « Asym. » de la piste ecartee garde sa couleur (classe orange), son score est
# celui de sa tete ; pire piste et score moyen du controle suivent ; vraie mesure jugee pour le lecteur cible
# (Set-TargetMeasureExpected) : meme tendance
Reset-State
$trSt5 = @{}
foreach ($trC in 0..39) { foreach ($trH in 0, 1) { $trE = $(if ($trC -eq 17 -and $trH -eq 0) { 0.060 } else { 0.010 }); $trSt5["$trC.$trH"] = Get-TrackMetrics (New-TrackX (0.015 + $trE / 2) (0.015 + $trE / 2)) } }
$trRep = @{ State = $trSt5; Rewrites = @{}; Retries = @{}; Ignore = $null; SrcWeak = $null; Target = 'Atelier 2'; TargetSrc = 'Banc 1'; AsymExcess = @{ 0 = [int[]]@(30); 1 = [int[]]@(30) }; AsymGain = @{ 0 = 2.0; 1 = 2.0 } }
$null = Show-WriteCheckTable $trRep
$trRes = $script:LastRes; $trCells = @(Get-CellsX)
$trC17 = [string](@($trCells | Where-Object { $_.StartsWith('17.0=') })[0]); $trC16 = [string](@($trCells | Where-Object { $_.StartsWith('16.0=') })[0])
$trTk = @{}; foreach ($trC in 0..39) { $trE = $(if ($trC -eq 17) { 0.060 } else { 0.010 }); $trTk["$trC.0"] = Get-TrackMetrics (New-TrackX (0.015 + $trE / 2) (0.015 + $trE / 2)) }
$trNm = Set-TargetMeasureExpected @{ On = $true; Tgt = 'Atelier 2'; Src = '0'; Excess = @{ 0 = @(30); 1 = @(30) }; Gain = @{ 0 = 2.0; 1 = 2.0 } } $trTk
$tr5 = ($trC17 -ceq '17.0=+0,090/77/2' -and $trC16 -ceq '16.0=+0,040/77/0' -and [double]$trRes.Score -eq 77 -and [double]$trRes.Avg -eq 77 -and $trNm -eq 40 -and [double]$trTk['17.0'].Score -eq 77 -and (Test-NearX $trTk['17.0'].AsymJudge 0.010))
Chk 'TR5' $tr5 "controle affiche : case de la piste ecartee « $trC17 » (valeur mesuree, score de sa tete, couleur de son propre ecart), voisine « $trC16 » ; pire piste $($trRes.Score), score moyen $($trRes.Avg) ; mesure jugee pour le lecteur cible : $trNm pistes, piste 17.0 a $($trTk['17.0'].Score)"

# ---------------------------------------------------------------- TG : gain de l asymetrie propre a chaque piste (12.13 rc2)
"--- TG : gain de l asymetrie attendue selon le contenu de la piste (12.13 rc2)"
# Jeu fictif : cellule de 2 000 ns, exces de 30 ns. Les tours d une piste portent son gain structurel (ScpRev.Gs, 030 ;
# cas G de logic-contenu-asymetrie) : 2,4 pour une piste de donnees (part 1 du gain de sa tete), 0,66 pour une piste
# presque vide (part 0,3). Ecrite e ns a cote de son attendue, une piste relue montre l asymetrie
# g x part x (30 + e) / 2000, moitie sur le 3T, moitie sur le 4T. Variables prefixees tg
function New-RevG([double]$r3, [double]$r4, $gs) { $tgRv = New-Rev 57.0 $r3 $r4 0 0 2000.0; if ($null -ne $gs) { $tgRv | Add-Member -NotePropertyName Gs -NotePropertyValue ([double]$gs) }; return $tgRv }
function New-TrackG([double]$g, [double]$share, $gs, [double]$e, [double]$ex = 30.0) { $tgS = $g * $share * ($ex + $e) / 2000.0 / 2; return ,@((New-RevG (1.5 + $tgS) (2.0 + $tgS) $gs), (New-RevG (1.5 + $tgS) (2.0 + $tgS) $gs), (New-RevG (1.5 + $tgS) (2.0 + $tgS) $gs)) }

# TG1 : gain structurel de la piste : moyenne des tours qui le portent (2,4 / 2,0 / 2,2 : 2,2 ; NaN et 0,8 : 0,8 ; tours
# sans ce champ : NaN). Gain de la piste, tete a 1,6 : part 1 a partir de 2,2, proportionnelle en dessous (1,1 : 0,8 ;
# 0,66 : 0,48), plancher de 0,2 (0,44, 0,22 et 0 mesure : 0,32) ; gain structurel non mesure, negatif, infini, absent, piste
# absente : gain de la tete ; gain de la tete non mesure : repli de 1,7 ; gain 1 : la part seule
$tgM1 = Get-TrackMetrics @((New-RevG 1.5 2.0 2.4), (New-RevG 1.5 2.0 2.0), (New-RevG 1.5 2.0 2.2))
$tgM1b = Get-TrackMetrics @((New-RevG 1.5 2.0 ([double]::NaN)), (New-RevG 1.5 2.0 0.8))
$tgM1c = Get-TrackMetrics (New-Track 1.5 2.0)
$tgGn = { param($gs, $gain) [double](Get-TrackAsymGain @{ Gs = $gs } $gain) }
$tg1a = ([math]::Abs([double]$tgM1.Gs - 2.2) -lt 1e-9 -and [math]::Abs([double]$tgM1b.Gs - 0.8) -lt 1e-9 -and [double]::IsNaN([double]$tgM1c.Gs))
$tg1b = ((Test-NearX (& $tgGn 2.2 1.6) 1.6) -and (Test-NearX (& $tgGn 2.75 1.6) 1.6) -and (Test-NearX (& $tgGn 1.1 1.6) 0.8) -and (Test-NearX (& $tgGn 0.66 1.6) 0.48) -and (Test-NearX (& $tgGn 0.44 1.6) 0.32) -and (Test-NearX (& $tgGn 0.22 1.6) 0.32))
$tg1c = (@(@(([double]::NaN), -1.0, ([double]::PositiveInfinity), $null) | ForEach-Object { Test-NearX (& $tgGn $_ 1.6) 1.6 }) -notcontains $false -and (Test-NearX (& $tgGn 0.0 1.6) 0.32))
$tg1d = ((Test-NearX (Get-TrackAsymGain $null 1.6) 1.6) -and (Test-NearX (Get-TrackAsymGain @{} 1.6) 1.6) -and (Test-NearX (& $tgGn 1.1 ([double]::NaN)) 0.85) -and (Test-NearX (& $tgGn 1.1 1.0) 0.5) -and (Test-NearX (Get-TrackAsymGain $tgM1c 1.0) 1.0) -and [double]$script:AsymGainRef -eq 2.2 -and [double]$script:AsymGainRelMin -eq 0.2)
Chk 'TG1' ($tg1a -and $tg1b -and $tg1c -and $tg1d) "gain structurel de la piste : $($tgM1.Gs), $($tgM1b.Gs), $($tgM1c.Gs) (2,2 ; 0,8 ; NaN) ($tg1a) ; gain de la piste, tete a 1,6 : 1,6 a 2,2 et au-dela, $(& $tgGn 1.1 1.6) a 1,1, $(& $tgGn 0.66 1.6) a 0,66, plancher $(& $tgGn 0.22 1.6) ($tg1b) ; gain structurel non mesure : gain de la tete, nul : plancher $(& $tgGn 0.0 1.6) ($tg1c) ; repli $(& $tgGn 1.1 ([double]::NaN)), part seule $(& $tgGn 1.1 1.0), reference $($script:AsymGainRef), plancher $($script:AsymGainRelMin) ($tg1d)"

# TG2 : piste presque vide (gain 1,6 x 0,3 = 0,48) et piste de donnees ecrites 20 ns sous leur attendue : asymetrie
# attendue 0,0072 et 0,024, ecart -0,0048 et -0,016, et le meme ecart de -20 ns (Get-WriteZoneGap) ; la meme piste presque
# vide sans gain structurel (lecture d avant) : attendue 0,024, ecart lu -27 ns
$tgE = Get-TrackMetrics (New-TrackG 1.6 0.3 0.66 -20); $tgD = Get-TrackMetrics (New-TrackG 1.6 1.0 2.4 -20); $tgO = Get-TrackMetrics (New-TrackG 1.6 0.3 $null -20)
foreach ($tgM in $tgE, $tgD, $tgO) { Set-TrackAsymExpected $tgM 30 1.6 }
$tgRep2 = @{ State = @{ '5.0' = $tgE; '6.0' = $tgD; '7.0' = $tgO }; AsymExcess = @{ 0 = [int[]]@(30) }; AsymGain = @{ 0 = 1.6 }; Ignore = $null }
$tgG2 = @('5.0', '6.0', '7.0' | ForEach-Object { [double](Get-WriteZoneGap $tgRep2 $_) })
$tg2a = ((Test-NearX $tgE.AsymGain 0.48) -and (Test-NearX $tgE.AsymExp 0.0072) -and (Test-NearX $tgE.AsymGap -0.0048) -and (Test-NearX $tgE.AsymDev 0.0048) -and (Test-NearX $tgD.AsymGain 1.6) -and (Test-NearX $tgD.AsymExp 0.024) -and (Test-NearX $tgD.AsymGap -0.016))
$tg2b = ([math]::Abs($tgG2[0] + 20) -lt 1e-6 -and [math]::Abs($tgG2[1] + 20) -lt 1e-6 -and (Test-NearX $tgO.AsymGain 1.6) -and (Test-NearX $tgO.AsymExp 0.024) -and [math]::Abs($tgG2[2] + 27) -lt 1e-6)
$tg2c = ([double]$tgE.Score -eq 67 -and [double]$tgD.Score -eq 89)
Chk 'TG2' ($tg2a -and $tg2b -and $tg2c) "piste presque vide : gain $($tgE.AsymGain), attendue $(([double]$tgE.AsymExp).ToString('0.0000', $inv)), ecart $(([double]$tgE.AsymGap).ToString('0.0000', $inv)) ; piste de donnees : attendue $(([double]$tgD.AsymExp).ToString('0.0000', $inv)), ecart $(([double]$tgD.AsymGap).ToString('0.0000', $inv)) ($tg2a) ; ecart en ns : $(($tgG2 | ForEach-Object { $_.ToString('0.0', $inv) }) -join ' / ') (-20 / -20 ; sans gain structurel -27) ($tg2b) ; scores $($tgE.Score) et $($tgD.Score) (67 et 89) ($tg2c)"

# TG3 : correction d une tete entiere sur une image presque vide. Tete 0 ecrite 50 ns sous son attendue sur toute sa
# surface, cylindres 0 a 7 de donnees, 8 a 79 presque vides ; facteur de cette tete non mesure sur la disquette. Avec le
# gain de chaque piste : ecart de -50 ns sur toutes, correction de +40 ns, relecture a -10 ns (la disquette repond a 1) :
# gardee des la premiere etape. Les memes pistes sans gain structurel (lecture d avant) : pistes presque vides lues a
# -36 ns, correction de +29 ns, relecture a -27,3 ns, reponse 0,30, seconde etape x 4 : +116 ns, soit les pistes de
# donnees ecrites 66 ns au-dessus de leur attendue
function New-TracksG([scriptblock]$ef, [bool]$withGs) {
    $tgT = @{}
    foreach ($tgC in 0..79) {
        foreach ($tgH in 0, 1) {
            $tgIsD = ($tgC -lt 8)
            $tgT[2 * $tgC + $tgH] = New-TrackG $zG[$tgH] $(if ($tgIsD) { 1.0 } else { 0.3 }) $(if (-not $withGs) { $null } elseif ($tgIsD) { 2.4 } else { 0.66 }) ([double](& $ef $tgC $tgH))
        }
    }
    return $tgT
}
function New-RepG([scriptblock]$ef, [bool]$withGs, [hashtable]$set) { $tgRp = New-ZRep $zFlat @() $set; $script:FakeScp[[string]@($tgRp.Scps)[0]] = New-TracksG $ef $withGs; return $tgRp }
function Set-ReadsG($rep, [scriptblock]$ef, [bool]$withGs) {
    $tgAll = New-TracksG $ef $withGs; $tgSel = @{}
    foreach ($tgK in @($rep.Weak)) { $tgTn = [int](Get-TrackKeyOrder $tgK); $tgSel[$tgTn] = $tgAll[$tgTn] }
    $tgI = 0
    foreach ($tgF in @($rep.Scps)) { [System.IO.File]::WriteAllBytes($tgF, [byte[]]@()); $script:FakeScp[$tgF] = $(if ($tgI -eq 0) { $tgSel } else { @{} }); $tgI++ }
}
function Get-AfterG($map) { $tgMp = $map; return { param($c, $h) if ($h -eq 0) { -50 + [int]$tgMp[[int]$c] } else { 0 } }.GetNewClosure() }
function Get-DzG($z) { $tgDm = @{}; if ($z -and $z.DzMap) { foreach ($tgC in 0..79) { $tgDm[$tgC] = [int]$z.DzMap[$tgC] } }; return $tgDm }
$tgE0 = { param($c, $h) if ($h -eq 0) { -50 } else { 0 } }
$tgR = New-RepG $tgE0 $true $hxSet
$null = Invoke-WriteCheckAnalysis
$tgZ = Get-HxZone $tgR; $tgM3 = Get-DzG $tgZ; $tgDz = @($tgM3.Values | Sort-Object -Unique)
$tgL3 = @($script:RLog | Where-Object { $_ -like "*tête 0 écartée de l'attendu sur toute sa surface*(écart médian -50,0 ns sur 80 piste(s) saine(s))*" }).Count
$tg3a = ($tgZ -and [int]$tgZ.H -eq 0 -and [int]$tgZ.N -eq 80 -and [math]::Abs([double]$tgZ.E0 + 50) -lt 0.05 -and [math]::Abs([double]$tgZ.A + 50) -lt 0.05 -and [math]::Abs([double]$tgZ.B) -lt 0.001 -and $tgDz.Count -eq 1 -and [int]$tgDz[0] -eq 40 -and [int]$tgZ.Dz -eq 40 -and $tgL3 -eq 1)
$script:RLog.Clear(); $script:Calls.Clear()
Set-ReadsG $tgR (Get-AfterG $tgM3) $true
$null = Invoke-WriteCheckAnalysis
$tgEnd = -50 + [int](Get-DzG $tgZ)[3]
$tg3b = ($tgZ -and [string]$tgZ.State -ceq 'ok' -and [int]$tgZ.Step -eq 1 -and -not $tgR.ZonePass -and $tgR.Round -eq 1 -and @($script:Calls) -ccontains 'Complete-WriteCheck' -and [math]::Abs([double]$tgZ.Resp - 1.0) -lt 0.01 -and [math]::Abs([double]$tgZ.EEnd + 10) -lt 0.05 -and $tgEnd -eq -10)
$tgRo = New-RepG $tgE0 $false $hxSet
$null = Invoke-WriteCheckAnalysis
$tgZo = Get-HxZone $tgRo; $tgMo = Get-DzG $tgZo; $tgDzo = @($tgMo.Values | Sort-Object -Unique)
$tgE0o = $(if ($tgZo) { [double]$tgZo.E0 } else { [double]::NaN })
Set-ReadsG $tgRo (Get-AfterG $tgMo) $false
$null = Invoke-WriteCheckAnalysis
$tgEndo = -50 + [int](Get-DzG $tgZo)[3]
$tg3c = ($tgZo -and [math]::Abs($tgE0o + 36) -lt 0.05 -and $tgDzo.Count -eq 1 -and [int]$tgDzo[0] -eq 29 -and [string]$tgZo.State -ceq 'pending' -and [int]$tgZo.Step -eq 2 -and [math]::Abs([double]$tgZo.E1 + 27.3) -lt 0.05 -and [math]::Abs([double]$tgZo.Resp - 0.3) -lt 0.005 -and [math]::Abs([double]$tgZo.Mult - 4) -lt 1e-9 -and $tgEndo -eq 66)
Chk 'TG3' ($tg3a -and $tg3b -and $tg3c) "tete 0 a 50 ns sous l attendu, 72 pistes sur 80 presque vides : ecart median $(if ($tgZ) { ([double]$tgZ.E0).ToString('0.0', $inv) }) ns, correction de +$($tgDz -join '/') ns ($tg3a) ; relue : reponse $(if ($tgZ -and $null -ne $tgZ.Resp) { ([double]$tgZ.Resp).ToString('0.00', $inv) }), gardee a l etape $(if ($tgZ) { $tgZ.Step }), pistes de donnees a $tgEnd ns de leur attendue ($tg3b) ; sans gain structurel : ecart lu $($tgE0o.ToString('0.0', $inv)) ns, correction de +$($tgDzo -join '/') ns, reponse $(if ($tgZo -and $null -ne $tgZo.Resp) { ([double]$tgZo.Resp).ToString('0.00', $inv) }), seconde etape : pistes de donnees a +$tgEndo ns de leur attendue ($tg3c)"

# TG4 : jugement par tete et tendance du score sur une tete aux pistes presque toutes vides (gain 2, cylindres 0 a 3 de
# donnees, 4 a 39 presque vides), ecrite 40 ns sous son attendue : ecart de -0,040 sur une piste de donnees, de -0,012 sur
# une piste presque vide. Jugement sur l ecart ramene a celui d une piste de donnees : « eloignee » (la mediane brute,
# -0,012, donnerait « proche ») ; ecart median -40 ns ; tendance : 0,040 pour une piste de donnees (score 137), 0,012 pour
# une piste presque vide (score 81 ; la droite des ecarts bruts jugerait toutes les pistes a 0,012). Ecrite 2 ns sous son
# attendue : « conforme »
function New-StateG([double]$e) {
    $tgSt = @{}
    foreach ($tgC in 0..39) { $tgIsD = ($tgC -lt 4); $tgMt = Get-TrackMetrics (New-TrackG 2.0 $(if ($tgIsD) { 1.0 } else { 0.3 }) $(if ($tgIsD) { 2.4 } else { 0.66 }) $e); Set-TrackAsymExpected $tgMt 30 2.0; $tgMt.AsymHead = '0'; $tgSt["$tgC.0"] = $tgMt }
    return $tgSt
}
$tgSt4 = New-StateG -40
$tgN4 = Set-AsymHeadTrend $tgSt4
$tgS4 = Get-AsymSummary @($tgSt4.Values)
$tgS4b = Get-AsymSummary @((New-StateG -2).Values)
$tg4a = ([string]$tgS4.Judge -ceq 'off' -and [math]::Abs([double]$tgS4.GapNs + 40) -lt 1e-6 -and [math]::Abs([double]$tgS4.GapMed + 0.04) -lt 1e-9 -and [string]$tgS4b.Judge -ceq 'ok')
$tg4b = ($tgN4 -eq 40 -and (Test-NearX $tgSt4['2.0'].AsymJudge 0.040) -and [double]$tgSt4['2.0'].Score -eq 137 -and (Test-NearX $tgSt4['20.0'].AsymJudge 0.012) -and [double]$tgSt4['20.0'].Score -eq 81 -and (Test-NearX $tgSt4['2.0'].AsymDev 0.040) -and (Test-NearX $tgSt4['20.0'].AsymDev 0.012))
Chk 'TG4' ($tg4a -and $tg4b) "tete a 40 ns sous l attendu, 36 pistes sur 40 presque vides : jugement « $($tgS4.Judge) » (off), ecart median $(([double]$tgS4.GapNs).ToString('0.0', $inv)) ns, soit $(([double]$tgS4.GapMed).ToString('0.000', $inv)) ramene a une piste de donnees (-0,040, l ecart de la carte) ; a 2 ns : « $($tgS4b.Judge) » (ok) ($tg4a) ; tendance : piste de donnees $(([double]$tgSt4['2.0'].AsymJudge).ToString('0.000', $inv)) (score $($tgSt4['2.0'].Score)), piste presque vide $(([double]$tgSt4['20.0'].AsymJudge).ToString('0.000', $inv)) (score $($tgSt4['20.0'].Score)) ($tg4b)"

# TG5 : une zone ne se juge que sur des pistes dont le contenu restitue au moins la moitie du gain de leur tete
# (WriteZoneGainRelMin). Tete 0, 60 cylindres, cylindres 10 a 39 ecrits 20 ns sous leur attendue. Pistes de donnees : une
# zone, c10-39, +10 ns ; les memes cylindres presque vides (part 0,3) : aucune zone, leur ecart restant lu a -20 ns
# (Get-WriteZoneGap, que lit la correction d une tete entiere) ; part de 0,5 (gain structurel 1,1) : zone ; part de 0,45
# (1,0) : aucune ; pistes sans gain structurel : zone, comme avant
function Get-ZonesG($gs, [double]$share) {
    $tgSt = @{}
    foreach ($tgC in 0..59) { $tgIn = ($tgC -ge 10 -and $tgC -le 39); $tgSt["$tgC.0"] = Get-TrackMetrics (New-TrackG 1.6 $(if ($tgIn) { $share } else { 1.0 }) $(if ($tgIn) { $gs } else { 2.4 }) $(if ($tgIn) { -20 } else { 0 })) }
    $tgRp = @{ State = $tgSt; AsymExcess = @{ 0 = [int[]]@(30) }; AsymGain = @{ 0 = 1.6 }; Ignore = $null }
    return @{ Zones = @(Get-WriteZoneScan $tgRp); Gap = (Get-WriteZoneGap $tgRp '20.0') }
}
$tgZa = Get-ZonesG 2.4 1.0; $tgZb = Get-ZonesG 0.66 0.3; $tgZc = Get-ZonesG 1.1 0.5; $tgZd = Get-ZonesG 1.0 (1.0 / 2.2); $tgZe = Get-ZonesG $null 1.0
$tgZ1 = { param($x) (@($x.Zones).Count -eq 1 -and [int]$x.Zones[0].H -eq 0 -and [int]$x.Zones[0].C0 -eq 10 -and [int]$x.Zones[0].C1 -eq 39 -and [int]$x.Zones[0].N -eq 30 -and [int]$x.Zones[0].Dz -eq 10 -and [math]::Abs([double]$x.Zones[0].E0 + 20) -lt 1e-6) }
$tg5 = ((& $tgZ1 $tgZa) -and @($tgZb.Zones).Count -eq 0 -and [math]::Abs([double]$tgZb.Gap + 20) -lt 1e-6 -and (& $tgZ1 $tgZc) -and @($tgZd.Zones).Count -eq 0 -and [math]::Abs([double]$tgZd.Gap + 20) -lt 1e-6 -and (& $tgZ1 $tgZe) -and [double]$script:WriteZoneGainRelMin -eq 0.5)
Chk 'TG5' $tg5 "cylindres 10 a 39 a 20 ns sous l attendu : pistes de donnees $(@($tgZa.Zones).Count) zone ; presque vides (part 0,3) $(@($tgZb.Zones).Count) zone, ecart lu $(([double]$tgZb.Gap).ToString('0.0', $inv)) ns ; part 0,5 : $(@($tgZc.Zones).Count) ; part 0,45 : $(@($tgZd.Zones).Count) ; sans gain structurel : $(@($tgZe.Zones).Count) ; seuil $($script:WriteZoneGainRelMin)"

# TG6 : tendance du score par famille de pistes (Set-AsymHeadTrend). Tete au gain 2, cylindres 0 a 3 de donnees, 4 a 39
# presque vides (part 0,3). Cas A : pistes de donnees a 2 ns de leur attendue (ecart 0,002), pistes presque vides a leur
# attendue mais avec un plancher de mesure (+0,003 sur le 3T, -0,003 sur le 4T : ecart signe nul, AsymDev 0,006) : les
# pistes de donnees sont jugees a 0,002 (score 61) et non a 0,006 / 0,3 = 0,020 (score 97), les pistes presque vides a
# 0,006 (score 69) ; jugement « conforme ». Cas B : pistes de donnees a leur attendue, pistes presque vides decalees de
# +15 ns (ecart lu +0,0045) : pistes de donnees jugees a 0 (score 57) et non a 0,015 (score 87), pistes presque vides a
# 0,0045 (score 66) ; le jugement de la tete, lui, suit la majorite de ses pistes : « proche », +15 ns, +0,015. Cas C :
# cas A aux pistes presque vides de parts 0,25 (cylindres pairs) et 0,45 (impairs) : toutes jugees a leur plancher lu,
# 0,006 (divise par la part puis rendu selon elle, il donnerait 0,0047 et 0,0084)
function New-StateF([double]$eD, [double]$eV, [double]$fl, [bool]$mix = $false) {
    $tgSt = @{}
    foreach ($tgC in 0..39) {
        $tgIsD = ($tgC -lt 4); $tgSh = $(if ($tgIsD) { 1.0 } elseif (-not $mix) { 0.3 } elseif ($tgC % 2) { 0.45 } else { 0.25 }); $tgGs = $(if ($tgIsD) { 2.4 } elseif (-not $mix) { 0.66 } elseif ($tgC % 2) { 0.99 } else { 0.55 })
        $tgHf = 2.0 * $tgSh * (30.0 + $(if ($tgIsD) { $eD } else { $eV })) / 2000.0 / 2; $tgFl = $(if ($tgIsD) { 0.0 } else { $fl })
        $tgMt = Get-TrackMetrics @((New-RevG (1.5 + $tgHf + $tgFl) (2.0 + $tgHf - $tgFl) $tgGs), (New-RevG (1.5 + $tgHf + $tgFl) (2.0 + $tgHf - $tgFl) $tgGs), (New-RevG (1.5 + $tgHf + $tgFl) (2.0 + $tgHf - $tgFl) $tgGs))
        Set-TrackAsymExpected $tgMt 30 2.0; $tgMt.AsymHead = '0'; $tgSt["$tgC.0"] = $tgMt
    }
    return $tgSt
}
$tgStA = New-StateF 2 0 0.003; $tgNA = Set-AsymHeadTrend $tgStA; $tgSA = Get-AsymSummary @($tgStA.Values)
$tgStB = New-StateF 0 15 0; $tgNB = Set-AsymHeadTrend $tgStB; $tgSB = Get-AsymSummary @($tgStB.Values)
$tgStC = New-StateF 2 0 0.003 $true; $null = Set-AsymHeadTrend $tgStC
$tg6d = ([math]::Abs([double]$tgStC['20.0'].AsymJudge - 0.006) -lt 1e-9 -and [math]::Abs([double]$tgStC['21.0'].AsymJudge - 0.006) -lt 1e-9 -and [math]::Abs([double]$tgStC['2.0'].AsymJudge - 0.002) -lt 1e-9 -and (Test-NearX $tgStC['20.0'].AsymGain 0.5) -and (Test-NearX $tgStC['21.0'].AsymGain 0.9))
$tg6a = ($tgNA -eq 40 -and (Test-NearX $tgStA['20.0'].AsymDev 0.006) -and [math]::Abs([double]$tgStA['20.0'].AsymGap) -lt 1e-9 -and (Test-NearX $tgStA['2.0'].AsymJudge 0.002) -and [double]$tgStA['2.0'].Score -eq 61 -and (Test-NearX $tgStA['20.0'].AsymJudge 0.006) -and [double]$tgStA['20.0'].Score -eq 69 -and [string]$tgSA.Judge -ceq 'ok')
$tg6b = ($tgNB -eq 40 -and [math]::Abs([double]$tgStB['2.0'].AsymJudge) -lt 1e-9 -and [double]$tgStB['2.0'].Score -eq 57 -and (Test-NearX $tgStB['20.0'].AsymJudge 0.0045) -and [double]$tgStB['20.0'].Score -eq 66)
$tg6c = ([string]$tgSB.Judge -ceq 'near' -and [math]::Abs([double]$tgSB.GapNs - 15) -lt 1e-6 -and [math]::Abs([double]$tgSB.GapMed - 0.015) -lt 1e-9)
Chk 'TG6' ($tg6a -and $tg6b -and $tg6c -and $tg6d) "pistes presque vides de parts 0,25 et 0,45 au meme plancher : jugees a $(([double]$tgStC['20.0'].AsymJudge).ToString('0.0000', $inv)) et $(([double]$tgStC['21.0'].AsymJudge).ToString('0.0000', $inv)) (0,006 l une et l autre) ($tg6d) ;plancher de 0,006 sur les pistes presque vides : piste de donnees jugee a $(([double]$tgStA['2.0'].AsymJudge).ToString('0.0000', $inv)) (score $($tgStA['2.0'].Score) ; 0,002 et 61), piste presque vide a $(([double]$tgStA['20.0'].AsymJudge).ToString('0.0000', $inv)) (score $($tgStA['20.0'].Score) ; 0,006 et 69), jugement « $($tgSA.Judge) » ($tg6a) ; pistes presque vides decalees de +15 ns : piste de donnees a $(([double]$tgStB['2.0'].AsymJudge).ToString('0.0000', $inv)) (score $($tgStB['2.0'].Score) ; 0 et 57), piste presque vide a $(([double]$tgStB['20.0'].AsymJudge).ToString('0.0000', $inv)) (score $($tgStB['20.0'].Score) ; 0,0045 et 66) ($tg6b) ; jugement de la tete « $($tgSB.Judge) », $(([double]$tgSB.GapNs).ToString('0.0', $inv)) ns, $(([double]$tgSB.GapMed).ToString('0.000', $inv)) (near, +15, +0,015) ($tg6c)"

# TG7 : decalage propre des pistes presque vides et correction d une tete entiere (vraie Invoke-WriteCheckAnalysis, jeu
# de TG3 : cylindres 0 a 7 de donnees, a leur attendue ; 8 a 79 presque vides). Decalees de +20 ns : aucune correction
# (ecart median sous le seuil de 25 ns). Decalees de +30 ns : la tete suit la majorite de ses pistes, ecart median
# +30 ns, correction de -24 ns (limite connue : les pistes de donnees, elles a leur attendue, la recoivent aussi)
$script:RLog.Clear(); $script:Calls.Clear()
$tgR7 = New-RepG { param($c, $h) if ($h -eq 0 -and $c -ge 8) { 20 } else { 0 } } $true $hxSet
$null = Invoke-WriteCheckAnalysis
$tgZ7 = Get-HxZone $tgR7
$script:RLog.Clear(); $script:Calls.Clear()
$tgR7b = New-RepG { param($c, $h) if ($h -eq 0 -and $c -ge 8) { 30 } else { 0 } } $true $hxSet
$null = Invoke-WriteCheckAnalysis
$tgZ7b = Get-HxZone $tgR7b; $tgDz7 = @((Get-DzG $tgZ7b).Values | Sort-Object -Unique)
$tg7 = (-not $tgZ7 -and $tgZ7b -and [int]$tgZ7b.H -eq 0 -and [math]::Abs([double]$tgZ7b.E0 - 30) -lt 0.05 -and $tgDz7.Count -eq 1 -and [int]$tgDz7[0] -eq -24)
Chk 'TG7' $tg7 "pistes presque vides decalees de +20 ns : $(if ($tgZ7) { 'correction' } else { 'aucune correction' }) (aucune) ; de +30 ns : ecart median $(if ($tgZ7b) { ([double]$tgZ7b.E0).ToString('0.0', $inv) }) ns, correction de $($tgDz7 -join '/') ns (+30,0 et -24)"

# ---------------------------------------------------------------- M : mesure jugee pour le lecteur cible (12.12 rc12)
"--- M : mesure de l onglet jugee pour le lecteur cible (12.12 rc12)"
# M1 : attendue = g x exces / cellule, par tete et par cylindre (au-dela du tableau : sa derniere valeur) ; tete posee ;
# piste illisible ignoree ; plan inactif ou absent : rien
$planM = @{ On = $true; Tgt = 'Atelier 2'; Src = '0'; Excess = @{ 0 = @(60, 80); 1 = @(30) }; Gain = @{ 0 = 2.0; 1 = 1.7 } }
$tkM = @{ '0.0' = (Get-TrackMetrics (New-TrackX 0.016 0.018)); '5.0' = (Get-TrackMetrics (New-TrackX 0.016 0.018)); '3.1' = (Get-TrackMetrics (New-TrackX 0.021 0.023)); '4.1' = (Get-TrackMetrics @()) }
$nM1 = Set-TargetMeasureExpected $planM $tkM
$tkOff = @{ '0.0' = (Get-TrackMetrics (New-TrackX 0.016 0.018)) }
$nOff = Set-TargetMeasureExpected @{ On = $false; Excess = $planM.Excess; Gain = $planM.Gain } $tkOff
$nNul = Set-TargetMeasureExpected $null $tkOff
$m1 = ($nM1 -eq 3 -and (Test-NearX $tkM['0.0'].AsymExp 0.06) -and (Test-NearX $tkM['5.0'].AsymExp 0.08) -and (Test-NearX $tkM['3.1'].AsymExp 0.0255) -and [string]$tkM['0.0'].AsymHead -ceq '0' -and [string]$tkM['3.1'].AsymHead -ceq '1' -and
       (Test-NearX $tkM['0.0'].AsymGain 2.0) -and (Test-NearX $tkM['3.1'].AsymGain 1.7) -and $null -eq $tkM['4.1'].AsymExp -and $nOff -eq 0 -and $nNul -eq 0 -and -not $tkOff['0.0'].ContainsKey('AsymExp') -and $tkM['0.0'].Level -eq 0)
Chk 'M1' $m1 "attendue posee sur $nM1 pistes (3) : tete 0 c0 0,060 et c5 0,080 (au-dela du tableau : sa derniere valeur), tete 1 avec son gain 0,0255 ; tete de chaque piste ; piste illisible, plan inactif ou absent : rien ; etat inchange"
# M2 : avis : asymetrie eloignee (Judge 'off'), pistes SAINES ou le lecteur compte des erreurs (ni a surveiller, ni zone
# instable, ni illisible), les deux ; proche : rien sur l asymetrie ; plan inactif : rien ; anglais
$kAsymW = " ; pour le lecteur cible {0} : asymétrie éloignée de l'attendu sur une disquette dont le facteur n'a pas été mesuré, sa lecture par le lecteur {0} n'est pas assurée  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas"
$kErrW = " ; pour le lecteur cible {0} : {1} piste(s) saine(s) comptent des erreurs : {2}  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas"
$tkW = @{ '0.0' = @{ Level = 0; Ooc = 0.3 }; '1.0' = @{ Level = 0; Ooc = 0.0 }; '2.1' = @{ Level = 1; Ooc = 2.5 }; '3.0' = @{ Level = 0; Ooc = 1.0; Weak = $true }; '10.1' = @{ Level = 0; Ooc = 0.7 }; '4.0' = @{ Bad = $true; Level = 2 } }
$lstW = Format-TrackList (Sort-TrackKeys @('10.1', '0.0'))
$w1 = Get-TargetMeasureWarn $planM @{ NExp = 10; Judge = 'off' } $tkW
$w2 = Get-TargetMeasureWarn $planM @{ NExp = 10; Judge = 'near' } @{ '0.0' = @{ Level = 0; Ooc = 0.0 } }
$w3 = Get-TargetMeasureWarn @{ On = $false; Tgt = 'Atelier 2' } @{ NExp = 10; Judge = 'off' } $tkW
$w4 = Get-TargetMeasureWarn $planM @{ NExp = 10; Judge = 'near' } $tkW
$script:Lang = 'en'; $w5 = Get-TargetMeasureWarn $planM @{ NExp = 10; Judge = 'off' } @{ '0.0' = @{ Level = 0; Ooc = 0.0 } }; $script:Lang = 'fr'
$m2 = ($w1.Warn -and $w1.Text -ceq (($kAsymW -f 'Atelier 2') + ($kErrW -f 'Atelier 2', '2', $lstW)) -and (@($w1.Keys) -join ',') -ceq '0.0,10.1' -and -not $w2.Warn -and $w2.Text -ceq '' -and
       -not $w3.Warn -and $w3.Text -ceq '' -and $w4.Warn -and $w4.Text -ceq ($kErrW -f 'Atelier 2', '2', $lstW) -and $w5.Warn -and $w5.Text.StartsWith('; for target drive Atelier 2') -and -not $w5.Text.Contains('é'))
Chk 'M2' $m2 "avis : asymetrie eloignee et pistes saines en erreur ($lstW ; ni a surveiller, ni zone instable, ni illisible) ; proche sans piste en erreur : rien ; plan inactif : rien ; anglais : « $(Get-Short $w5.Text 60) »"
# M3 : vraie Invoke-AlignAnalysis, plan fourni par un bouchon de Get-TargetMeasurePlan (exces de 60 ns, gain 2), dix
# pistes de X7 dont une saine en erreur (c4 tete 1, une erreur par tour)
function Get-TargetMeasurePlan([string]$drive, $tracks, $brand = $null) { $script:M3Calls++; return $script:M3Plan }
$trM = @{}; foreach ($c in 0..4) { $trM[2 * $c] = New-TrackX 0.016 0.018; $trM[2 * $c + 1] = New-TrackX 0.021 0.023 }
$trM[9] = @((New-Rev 57.0 1.521 2.023 1 0 2000.0), (New-Rev 57.0 1.521 2.023 1 0 2000.0), (New-Rev 57.0 1.521 2.023 1 0 2000.0))
$script:M3Plan = @{ On = $true; Why = ''; Tgt = 'Atelier 2'; Src = '0'; Excess = @{ 0 = @(60); 1 = @(60) }; Gain = @{ 0 = 2.0; 1 = 2.0 }; Text = 'Mesure jugée pour une lecture par le lecteur cible Atelier 2 : (texte du plan).' }
$chkAlTarget = [pscustomobject]@{ Checked = $true }; $chkAlGuide = [pscustomobject]@{ Checked = $false }
Reset-State; $script:M3Calls = 0
$script:FakeScp[$script:AlignTmp] = $trM
$null = Invoke-AlignAnalysis
$resM3 = $script:LastRes; $logM3 = @($script:RLog)
$iPlan = [array]::IndexOf($logM3, 'Mesure : Mesure jugée pour une lecture par le lecteur cible Atelier 2 : (texte du plan).')
$iHealth = -1; for ($i = 0; $i -lt $logM3.Count; $i++) { if ($logM3[$i].StartsWith('Mesure : SUPPORT SAIN')) { $iHealth = $i } }
$wantH = ($kAsymW -f 'Atelier 2') + ($kErrW -f 'Atelier 2', '1', (Format-TrackList (Sort-TrackKeys @('4.1'))))
$avgM3 = [math]::Round((@($script:AlignLast.Values | ForEach-Object { [double]$_.Score }) | Measure-Object -Sum).Sum / 10, 0)
$m3a = ($script:M3Calls -eq 1 -and $lvAl.Columns.Count -eq 14 -and @(@($lvAl.Items) | Where-Object { $_.SubItems.Count -ne 14 }).Count -eq 0 -and @(@($lvAl.Items) | Where-Object { $null -eq $_.Tag.M.AsymExp }).Count -eq 0 -and
        $script:AlignLast['0.0'].Score -eq 109 -and $script:AlignLast['0.1'].Score -eq 89 -and $resM3.Avg -eq $avgM3)   # 12.12 finale : score moyen dans Res.Avg
$m3o = ([string]$resM3.OffsetText -ceq '' -and [string]$resM3.GainText -cne '' -and @($logM3 | Where-Object { $_ -like 'Mesure : Décalage corrigible*' }).Count -eq 0)   # 12.15 (etape 12p)
$m3b = ([string]$resM3.AsymFor.Target -ceq 'Atelier 2' -and [string]$resM3.AsymFor.Src -ceq '0' -and [string]$resM3.AsymJudge -ceq 'off' -and [string]$resM3.AsymLine -ceq $wU -and [bool]$resM3.TargetWarn -and
        ([string]$resM3.HealthText).EndsWith($wantH) -and ([string]$resM3.HealthText).StartsWith('SUPPORT SAIN') -and $resM3.Health -eq 0 -and ([string]$resM3.AsymText).StartsWith(($kOff -f 'Atelier 2', '+0,060', '+0,039', '0')))
$m3c = ($iPlan -ge 0 -and $iHealth -eq $iPlan + 1 -and $logM3[$iHealth].EndsWith($wantH))
# Case decochee, mode reglage du lecteur, plan impossible (une ligne de journal), sans lecteur cible : mesure de toujours
$m3d = @(); $m3p = @()
foreach ($v in 'decochee', 'guide', 'impossible', 'sanscible') {
    Reset-State; $script:M3Calls = 0
    $chkAlTarget.Checked = ($v -cne 'decochee'); $chkAlGuide.Checked = ($v -ceq 'guide')
    $script:M3Plan = if ($v -ceq 'impossible') { @{ On = $false; Why = 'aucune courbe croisée'; Tgt = 'Atelier 2' } } elseif ($v -ceq 'sanscible') { @{ On = $false; Why = ''; Tgt = '' } } else { $script:M3Plan }
    $script:FakeScp[$script:AlignTmp] = $trX
    $null = Invoke-AlignAnalysis
    $r = $script:LastRes
    $imp = @($script:RLog | Where-Object { $_ -ceq "Mesure : jugement pour le lecteur cible Atelier 2 impossible : aucune courbe croisée ; mesure jugée pour le lecteur 0." }).Count
    $ok = ((@(Get-CellsX) -join ' ') -ceq ($wantCellsM -join ' ') -and $r.Avg -eq 135 -and [string]$r.AsymText -ceq $expL -and -not $r.ContainsKey('AsymFor') -and -not $r.TargetWarn -and $lvAl.Columns.Count -eq 12 -and
           $imp -eq $(if ($v -ceq 'impossible') { 1 } else { 0 }) -and $script:M3Calls -eq $(if (@('decochee', 'guide') -contains $v) { 0 } else { 1 }))
    if (-not $ok) { $m3d += $v }
    if (-not ([string]$r.OffsetText).StartsWith('Décalage corrigible : tête 0 +')) { $m3p += "$v : « $($r.OffsetText) »" }
    $script:M3Plan = @{ On = $true; Why = ''; Tgt = 'Atelier 2'; Src = '0'; Excess = @{ 0 = @(60); 1 = @(60) }; Gain = @{ 0 = 2.0; 1 = 2.0 }; Text = 'x' }
}
$chkAlTarget = $null; $chkAlGuide = $null
Chk 'M3' ($m3a -and $m3b -and $m3c -and $m3d.Count -eq 0) "vraie mesure jugee pour le lecteur cible : plan demande une fois, 12 colonnes, attendue sur chaque piste, scores 109 et 89 (125 et 145 sans), moyenne $($resM3.Avg) ($m3a) ; phrase, ligne de la carte, avis a la suite de l etat du support, qui reste SAIN ($m3b) ; ligne du plan juste avant l etat du support au journal ($m3c) ; case decochee, mode reglage, plan impossible (une ligne), sans lecteur cible : mesure de toujours (en defaut : $(if ($m3d.Count) { $m3d -join ', ' } else { 'aucun' }))"
Chk 'M3o' ($m3o -and $m3p.Count -eq 0) "mesure jugee pour le lecteur cible : pas de phrase « Decalage corrigible » (« $($resM3.OffsetText) »), ni au journal ; en-tete de l export garde (« $($resM3.GainText) ») ; autres mesures : phrase gardee ; ecarts : $(if ($m3p.Count) { $m3p -join ' | ' } else { 'aucun' })"
# M4 : carte d une mesure jugee pour le lecteur cible (vraie Get-QualityCardModel) : ligne de l asymetrie attendue, etat du
# support suivi de l avis, encre d avertissement, pastille ; mesure de toujours sans eux. Titre d etat d un controle : a
# verifier ou a refaire sans piste faible ; « Aucune piste analysable » seulement sans piste lisible
$resM3.At = [datetime]::new(2026, 11, 30, 14, 0, 0)
$vM4 = @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $resM3.At; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 5; RunText = ''; Res = $resM3 }
$cM4 = Get-QualityCardModel $vM4
$resM.At = $resM3.At; $vM5 = @{} + $vM4; $vM5.Res = $resM; $cM5 = Get-QualityCardModel $vM5
$m4a = ([string]$cM4.Line3 -ceq $wU -and $cM4.Line3Ink.ToArgb() -eq (Get-QualInk 3).ToArgb() -and ([string]$cM4.Sub).Contains('pistes propres, disquette déconseillée pour le lecteur cible') -and $cM4.SubInk.ToArgb() -eq (Get-QualInk 2).ToArgb() -and
        [string]$cM4.Badge -ceq 'h1' -and [string]$cM4.State -ceq 'SUPPORT SAIN' -and [string]$cM5.Line3 -ceq '' -and [string]$cM5.Badge -ceq '' -and -not ([string]$cM5.Sub).Contains('déconseillée') -and $cM5.SubInk.ToArgb() -ne (Get-QualInk 2).ToArgb())
$m4b = ((Get-QualStateTitle @{ Kind = 'check'; Health = 1; CheckLvl = 2; Weak = 0; Count = 160 }) -ceq 'COPIE À VÉRIFIER' -and (Get-QualStateTitle @{ Kind = 'check'; Health = 2; CheckLvl = 3; Weak = 0; Count = 158 }) -ceq 'COPIE À REFAIRE' -and
        (Get-QualStateTitle @{ Kind = 'check'; Health = 2; CheckLvl = 3; Weak = 0; Count = 0 }) -ceq 'Aucune piste analysable' -and (Get-QualStateTitle @{ Kind = 'check'; Health = 1; CheckLvl = 2; Weak = 3; Count = 160 }) -ceq '3 PISTE(S) FAIBLE(S)' -and
        (Get-QualStateTitle @{ Kind = 'check'; Health = 0; CheckLvl = 0; Weak = 0; Count = 160 }) -ceq 'COPIE SAINE')
Chk 'M4' ($m4a -and $m4b) "carte de la mesure jugee pour le lecteur cible : ligne « $(Get-Short $cM4.Line3 50) » en rouge, « … pistes propres, disquette déconseillée pour le lecteur cible » en orange, pastille ; mesure de toujours sans eux ($m4a) ; titre d etat d un controle : a verifier, a refaire, sans piste lisible, pistes faibles, copie saine ($m4b)"

# ---------------------------------------------------------------- Q : equivalence avec la source d avant
"--- Q : equivalence avec la 12.10 (-Before)"
function Format-V($v) {
    # Texte complet d une valeur (nombres decimaux au format aller-retour, tables par cle triee)
    if ($null -eq $v) { return '<nul>' }
    if ($v -is [double] -or $v -is [single]) { return ([double]$v).ToString('R', $inv) }
    if ($v -is [string]) { return $v }
    if ($v -is [System.Collections.IDictionary]) { return '{' + ((@($v.Keys | Sort-Object { "$_" }) | ForEach-Object { "$_=" + (Format-V $v[$_]) }) -join ';') + '}' }
    if ($v -is [System.Collections.IEnumerable]) { return '[' + ((@($v) | ForEach-Object { Format-V $_ }) -join ',') + ']' }
    return "$v"
}
function Get-RowsDigest { return @(@($lvAl.Items) | ForEach-Object { $it = $_; ((0..9 | ForEach-Object { [string]$it.SubItems[$_].Text }) -join '|') + '|' + [string]$it.Tag.State + '|' + [string]$it.Tag.Score }) }
function Get-ResDigest($res) { $h = @{}; foreach ($k in @($res.Keys)) { if (@('AsymText', 'AsymLine', 'AsymLineShort', 'AsymJudge') -notcontains $k) { $h[$k] = $res[$k] } }; return (Format-V $h) }   # 12.11 rc6 (R14) : ligne de la carte, absente de la 12.10
function Get-ViewDigest { return @{ Rows = @(Get-RowsDigest); Rest = @('derniere ' + (Format-V $script:AlignLast)) + @('resultat ' + (Get-ResDigest $script:LastRes)) + @($script:RLog) + @($script:Calls) } }
function Get-RepDigest($rep) {
    $l = @()
    foreach ($k in (Sort-TrackKeys @($rep.State.Keys))) { $l += "piste $k " + (Format-V $rep.State[$k]) }
    $l += 'faibles ' + (@($rep.Weak) -join ',')
    $l += "passe $($rep.Round)/$($rep.Max) ; garde-fou $($rep.Safety) ; mesurees $($rep.Measured)"
    $l += 'reecrites ' + (Format-V $rep.Rewrites)
    foreach ($c in @($rep.Pending.ToArray())) { $l += 'commande ' + ((@($c) | ForEach-Object { if ("$_" -like '"*.scp"') { Split-Path -Leaf "$_".Trim('"') } else { "$_" } }) -join ' ') }
    $l += 'relectures ' + ((@($rep.Scps) | ForEach-Object { Split-Path -Leaf $_ }) -join ',')
    return @($l) + @($script:RLog) + @($script:Calls)
}
function New-RepRound0 {
    # Controle factice apres l analyse de sa premiere relecture : 33 pistes attendues dont une absente de la relecture,
    # une piste deja critique dans la source et une deja hors norme (ignorees), zone instable jugee defaut de la copie ;
    # effacement haute frequence avant les reecritures. Puis la relecture de la passe 1 est posee (graine 2)
    $scope = @{}; foreach ($i in 0..32) { $scope["$([math]::Floor($i / 2)).$($i % 2)"] = $true }
    $scp0 = Join-Path $here 'controle-0.scp'
    [System.IO.File]::WriteAllBytes($scp0, [byte[]]@())
    $script:FakeScp = @{}; $script:FakeScp[$script:AlignTmp] = @{}; $script:FakeScp[$scp0] = New-FakeTracks 32 1
    $rep = @{ Round = 0; Max = 2; Scps = @($scp0); Scope = $scope; Weak = @(); Rewrites = @{}; Retries = @{}; Written = @{}; State = @{}
              Ignore = @{ '13.1' = $true; '8.1' = $true }; SrcOver = @{ '8.1' = $true }; SrcWeak = @{}; NoJudge = @{}; UnstDefect = $true
              ReadOpts = @(); Base = @('write', '--drive=0', '--precomp=0-9:c=10'); Common = @('--drive=0'); UserTSpec = ''; EraseMode = 'hfreq'; HeadPrecomp = $null
              Pending = (New-Object System.Collections.Queue); Image = 'image-factice.adf'; Safety = $false; Measured = 0 }
    $script:Rep = $rep
    $null = Invoke-WriteCheckAnalysis
    $t2 = New-FakeTracks 33 2; $sel = @{}
    foreach ($k in @($rep.Weak)) { $tn = [int](Get-TrackKeyOrder $k); $sel[$tn] = $t2[$tn] }
    $i = 0
    foreach ($s in @($rep.Scps)) { [System.IO.File]::WriteAllBytes($s, [byte[]]@()); if ($i -eq 0) { $script:FakeScp[$s] = $sel } else { $script:FakeScp[$s] = @{} }; $i++ }
    return $rep
}
$scenario = {
    $o = @{ Corr = [bool](Get-Command 'Set-TrackAsymRef' -ErrorAction SilentlyContinue); Flag = $script:QualAsymRefOn; Gold = (Get-Gold (New-FakeTracks 32 1)) }
    # Mesure : premiere passe, puis seconde avec la premiere pour reference (colonne « vs ref », tendance)
    Reset-State
    $script:FakeScp[$script:AlignTmp] = New-FakeTracks 32 1
    $null = Invoke-AlignAnalysis
    $o.M1 = Get-ViewDigest
    $script:AlignRef = $script:AlignLast; $script:RLog.Clear(); $script:Calls.Clear()
    $script:FakeScp[$script:AlignTmp] = New-FakeTracks 32 2
    $null = Invoke-AlignAnalysis
    $o.M2 = Get-ViewDigest
    # Controle apres ecriture : premiere relecture, remesure des pistes reecrites, tableau final
    Reset-State
    $rep = New-RepRound0
    $o.C0 = Get-RepDigest $rep
    $script:RLog.Clear(); $script:Calls.Clear()
    $null = Invoke-WriteCheckAnalysis
    $o.C1 = Get-RepDigest $rep
    $script:RLog.Clear(); $script:Calls.Clear()
    $null = Show-WriteCheckTable $rep
    $o.T = Get-ViewDigest
    # Passe de reecriture interrompue par gw : une piste faible effacee, non reecrite et non remesuree
    Reset-State
    $rep = New-RepRound0
    $w = @($rep.Weak); $last = [string]$w[$w.Count - 1]
    $script:FakeScp[@($rep.Scps)[0]].Remove([int](Get-TrackKeyOrder $last))
    $script:EraseLog = @{ Owner = 'check'; Round = [int]$rep.Round; Erased = @{ $last = $true }; Written = @{} }
    $script:RLog.Clear(); $script:Calls.Clear()
    $null = Update-RepPartial
    $o.P = Get-RepDigest $rep
    $o.Blank = $last
    return $o
}
function Invoke-InVersion([string]$gen, [scriptblock]$body) {
    # Fonctions d une version chargees dans la portee de cette fonction : elles y masquent celles du script, pour le
    # bloc execute et pour tout ce qu il appelle
    . $gen
    & $body
}
function Compare-Seq($a, $b) {
    # Chaine vide si les deux suites de textes sont identiques, sinon la premiere difference
    $a = @($a); $b = @($b)
    for ($i = 0; $i -lt [math]::Min($a.Count, $b.Count); $i++) { if (-not ([string]$a[$i] -ceq [string]$b[$i])) { return "element $i : « $(Get-Short ([string]$a[$i]) 110) » / « $(Get-Short ([string]$b[$i]) 110) »" } }
    if ($a.Count -ne $b.Count) { return "longueurs $($a.Count) et $($b.Count)" }
    return ''
}
function Remove-CellSign($rows) {
    # Lignes du tableau : signe de la colonne « Asym. » (neuvieme valeur) retire
    return @(@($rows) | ForEach-Object { $p = @($_ -split '\|'); if ($p.Count -ge 12 -and $p[8] -match '^[+-]\d') { $p[8] = $p[8].Substring(1) }; $p -join '|' })
}
function Remove-AsymLines($lines) { return @(@($lines) | Where-Object { $_ -notmatch '^(Mesure|Contrôle après écriture) : Asymétrie (positive|négative) sur ' }) }
function Get-SignCount($rows) { return @(@($rows) | Where-Object { $p = @($_ -split '\|'); $p.Count -ge 12 -and $p[8] -match '^[+-]\d' }).Count }
# N4 a N6 : sans -Before aussi : etats de la mesure, pistes faibles et commandes de reecriture du controle (scenario des
# cas Q), valeurs rendues par la source de la 12.10 (c8a3c72) ; Q7 les recalcule avec -Before
function Get-StateDigest($o) {
    # Etat de chaque ligne du tableau de la mesure (icone d etat posee par New-AlignRow), premiere puis seconde passe
    return ((@(@($o.M1.Rows) + @($o.M2.Rows)) | ForEach-Object { $p = @($_ -split '\|'); $p[0] + ':' + $p[10] }) -join ' ')
}
function Get-DecisionDigest($o) {
    # Pistes faibles et commandes en file (verbe et pistes) : premiere relecture, remesure, passe interrompue
    $l = @()
    foreach ($st in @($o.C0, $o.C1, $o.P)) {
        foreach ($x in @($st)) {
            if ($x -like 'faibles *') { $l += $x }
            elseif ($x -like 'commande *') { $w = @($x -split ' '); $l += ($w[1] + ' ' + ([string](@($w | Where-Object { $_ -like '--tracks=*' })[0])).Substring(9)) }
        }
        $l += '--'
    }
    return ($l -join ' / ')
}
$goldStates = '0.0:h0 0.1:h0 1.0:h0 1.1:h1 2.0:h0 2.1:h1 3.0:h0 3.1:h0 4.0:h0 4.1:h2 5.0:h0 5.1:h1 6.0:h0 6.1:h0 7.0:h1 7.1:h0 8.0:h0 8.1:h2 9.0:h0 9.1:h1 10.0:h0 10.1:h2 11.0:h0 11.1:h2 12.0:h0 12.1:h0 13.0:h0 13.1:h1 14.0:h0 14.1:h0 15.0:h0 15.1:h0 0.0:h1 0.1:h0 1.0:h0 1.1:h0 2.0:h0 2.1:h0 3.0:h0 3.1:h0 4.0:h1 4.1:h2 5.0:h0 5.1:h0 6.0:h0 6.1:h0 7.0:h0 7.1:h0 8.0:h1 8.1:h0 9.0:h0 9.1:h0 10.0:h0 10.1:h2 11.0:h0 11.1:h0 12.0:h1 12.1:h0 13.0:h0 13.1:h0 14.0:h0 14.1:h0 15.0:h0 15.1:h0'
$goldDecisions = 'faibles 1.1,2.1,4.1,5.1,7.0,9.1,10.1,11.1,16.0 / erase c=7,16:h=0 / write c=7,16:h=0 / erase c=1,2,4,5,9,10,11:h=1 / write c=1,2,4,5,9,10,11:h=1 / read c=7,16:h=0 / read c=1,2,4,5,9,10,11:h=1 / -- / faibles 4.1,10.1,16.0 / erase c=16:h=0 / write c=16:h=0 / erase c=4,10:h=1 / write c=4,10:h=1 / read c=16:h=0 / read c=4,10:h=1 / -- / faibles 4.1,10.1,16.0 / erase c=7,16:h=0 / write c=7,16:h=0 / erase c=1,2,4,5,9,10,11:h=1 / write c=1,2,4,5,9,10,11:h=1 / read c=7,16:h=0 / read c=1,2,4,5,9,10,11:h=1 / --'
# ---------------------------------------------------------------- V : verdict sur la pire piste (12.12 finale)
"--- V : verdict sur la pire piste lisible (12.12 finale, demande de l utilisateur du 30/11/2026)"
#  V1  Get-ScoreVerdict : aucune piste, pire piste (premiere des ex aequo), pistes de son niveau, score moyen arrondi comme
#      toujours, piste absente ignoree, zone instable, arrondi avant le niveau (199,6 -> 200, MOYEN) ; textes de la piste et
#      du nombre de pistes, en francais et en anglais ;
#  V2  vraie Invoke-AlignAnalysis, 11 pistes et une douzieme au jitter de 150 ns : score, niveau, piste, score moyen,
#      ligne du journal et sa couleur (vraie Get-LogColor : ligne de la 12.12 et ligne d une version precedente),
#      infobulle et export (ScoreText), guide de reglage appele avec le score moyen ;
#  V3  vraie Get-QualityCardModel : chiffre, niveau, legende, ligne 2 et formes courtes, couleur de la barre, infobulle ;
#      deuxieme mesure : tendance jugee sur le score moyen, meilleure moyenne, toutes les pistes au meme niveau ;
#  V4  controle (vraie Show-WriteCheckTable) : score, piste, score moyen, texte, score garde pour l ecran de fin ; carte
#      du controle avec et sans piste illisible
$script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
$v1 = [ordered]@{}
$v1['aucune piste : rien'] = ($null -eq (Get-ScoreVerdict @()))
$va = Get-ScoreVerdict @(@{ Key = '0.0'; Score = 120.4; Weak = $false }, @{ Key = '0.1'; Score = 255.0; Weak = $false }, @{ Key = '1.0'; Score = 255.0; Weak = $true }, @{ Key = '1.1'; Score = 90.0; Weak = $false })
$v1['pire piste, premiere des ex aequo'] = ($va.Key -ceq '0.1' -and $va.Score -eq 255 -and $va.Lvl -eq 2 -and -not $va.Weak)
$v1['pistes de son niveau'] = ($va.NAt -eq 2 -and $va.N -eq 4)
$v1['score moyen arrondi comme toujours'] = ($va.Avg -eq [math]::Round((120.4 + 255.0 + 255.0 + 90.0) / 4, 0))
$vb = Get-ScoreVerdict @(@{ Key = '5.1'; Score = 80; Weak = $true }, $null, @{ Key = '6.0'; Score = 60; Weak = $false })
$v1['zone instable, piste absente ignoree'] = ($vb.Key -ceq '5.1' -and $vb.Weak -and $vb.N -eq 2 -and $vb.Lvl -eq 0 -and $vb.NAt -eq 2 -and $vb.Avg -eq 70)
$vc = Get-ScoreVerdict @(@{ Key = '0.0'; Score = 199.6; Weak = $false }, @{ Key = '0.1'; Score = 150; Weak = $false })
$v1['arrondi avant le niveau'] = ($vc.Score -eq 200 -and $vc.Lvl -eq 2 -and $vc.NAt -eq 1)
$v1['textes'] = ((Get-ScoreWorstLabel '79.1' $false -Long) -ceq 'pire piste 79.1' -and (Get-ScoreWorstLabel '5.1' $true) -ceq 'piste 5.1 (zone instable)' -and (Get-ScoreWorstLabel '' $false) -ceq '' -and (Get-ScoreCountText 54 160 2) -ceq '54 piste(s) au niveau MOYEN sur 160' -and (Get-ScoreCountText 12 12 1) -ceq 'toutes les pistes au niveau BON')
$script:Lang = 'en'
$v1['textes en anglais'] = ((Get-ScoreWorstLabel '79.1' $false -Long) -ceq 'worst track 79.1' -and (Get-ScoreCountText 54 160 2) -ceq '54 track(s) at level AVERAGE out of 160' -and (Get-ScoreCountText 3 3 0) -ceq 'all tracks at level EXCELLENT')
$script:Lang = 'fr'
$v1Bad = @($v1.Keys | Where-Object { -not $v1[$_] })
Chk 'V1' ($v1Bad.Count -eq 0) "Get-ScoreVerdict et ses textes : $(@($v1.Keys) -join ' ; ') ; ecarts : $(if ($v1Bad.Count) { $v1Bad -join ', ' } else { 'aucun' })"
Reset-State
$trV = Get-TrackSet 12 1.511 2.025; $trV[5] = New-Track 1.511 2.025 150.0
$script:FakeScp[$script:AlignTmp] = $trV
$null = Invoke-AlignAnalysis
$rV = $script:LastRes
$scV = @{}; foreach ($k in $script:AlignLast.Keys) { $scV[[string]$k] = [double]$script:AlignLast[$k].Score }
$wV = [math]::Round(($scV.Values | Measure-Object -Maximum).Maximum, 0); $aV = [math]::Round(($scV.Values | Measure-Object -Average).Average, 0); $oV = [math]::Round($scV['0.0'], 0)
$lvV = Get-AlLevel 'score' $wV; $nmV = Get-AlName $lvV
$lineV = "Mesure : score $wV ($nmV), pire piste 2.1 ; 1 piste(s) au niveau $nmV sur 12 ; score moyen $aV"
$v2 = [ordered]@{}
$v2['jeu factice : une piste plus mauvaise, d un autre niveau'] = ($lvV -ne (Get-AlLevel 'score' $oV) -and $wV -gt $oV)
$v2['resultat : score, niveau et piste de la pire, score moyen'] = ($rV.Score -eq $wV -and $rV.Lvl -eq $lvV -and $rV.Worst -ceq '2.1' -and -not $rV.WorstWeak -and $rV.NAt -eq 1 -and $rV.Avg -eq $aV -and $rV.Count -eq 12)
$v2['ligne du journal'] = (@($script:RLog) -ccontains $lineV)
$v2['couleur de la ligne : niveau de la pire piste'] = ([string](Get-LogColor $lineV) -ceq @('ok', 'ok', 'warn', 'err')[$lvV] -and [string](Get-LogColor 'Mesure : score moyen 186 (BON)') -ceq 'ok' -and [string](Get-LogColor 'Mesure : score 255 (MOYEN), pire piste 79.1 ; 54 piste(s) au niveau MOYEN sur 160 ; score moyen 186') -ceq 'warn' -and [string](Get-LogColor 'Measurement: score 420 (POOR), worst track 3.0; 1 track(s) at level POOR out of 160; average score 120') -ceq 'err')
$v2['infobulle et export'] = ([string]$rV.ScoreText -ceq "Qualité de lecture : score $wV - $nmV, pire piste 2.1 ; 1 piste(s) au niveau $nmV sur 12   |   score moyen $aV   |   meilleure moyenne $aV")
$v2['guide de reglage : score moyen'] = (@($script:Calls) -ccontains ('Update-AlignGuide ' + ([double]$aV).ToString('R', $inv)) -and $script:AlignPrev -eq $aV -and $script:AlignBest['_global'] -eq $aV)
$v2Bad = @($v2.Keys | Where-Object { -not $v2[$_] })
Chk 'V2' ($v2Bad.Count -eq 0) "mesure de 12 pistes dont 2.1 au jitter de 150 ns (pire $wV, autres $oV, moyenne $aV) : $(@($v2.Keys) -join ' ; ') ; ecarts : $(if ($v2Bad.Count) { $v2Bad -join ', ' } else { 'aucun' })"
$rV.At = [datetime]::new(2026, 11, 30, 18, 45, 0)
$vV = @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $rV.At; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 6; RunText = ''; Res = $rV }
$mV = Get-QualityCardModel $vV
$v3 = [ordered]@{}
$v3['chiffre, niveau, legende'] = ($mV.Score -ceq "$wV" -and $mV.Level -ceq $nmV -and $mV.Caption -ceq 'pire piste · plus bas = mieux' -and $mV.Icon -ceq "q$lvV")
$v3['ligne 2'] = ($mV.Line2 -ceq "piste 2.1 · 1 piste(s) au niveau $nmV sur 12 · score moyen $aV · meilleure moyenne $aV" -and $mV.Line2Short -ceq "piste 2.1 · score moyen $aV" -and @($mV.Line2More) -ccontains 'piste 2.1')
$v3['couleur de la barre et du chiffre : niveau de la pire piste'] = ($mV.Bar.ToArgb() -eq (Get-QualLevelColor $lvV).ToArgb() -and $mV.ScoreInk.ToArgb() -eq (Get-QualInk $lvV).ToArgb())
$v3['infobulle : definition du score affiche'] = (([string]$mV.Tip).Contains('Le score affiché est celui de la pire piste lisible') -and ([string]$mV.Tip).Contains([string]$rV.ScoreText))
# Deuxieme mesure sans remise a zero : 12 pistes identiques, score moyen plus bas que celui de la premiere
$script:FakeScp[$script:AlignTmp] = Get-TrackSet 12 1.511 2.025
$null = Invoke-AlignAnalysis
$rV2 = $script:LastRes; $rV2.At = $rV.At; $vV.Res = $rV2
$mV2 = Get-QualityCardModel $vV
$nm2 = Get-AlName ([int]$rV2.Lvl)
$v3['deuxieme mesure : tendance sur le score moyen, meilleure moyenne'] = ($rV2.Prev -eq $aV -and $rV2.Score -eq $oV -and $rV2.Worst -ceq '0.0' -and $mV2.Line2 -ceq "piste 0.0 · toutes les pistes au niveau $nm2 · score moyen $oV · Mieux que la mesure précédente ($aV) · meilleure moyenne $oV")
# Troisieme mesure : mesure precedente posee a 150, entre le score moyen ($aV) et celui de la pire piste ($wV) : la
# tendance suit le score moyen (« Mieux »), pas la pire piste
$script:AlignPrev = 150; $script:FakeScp[$script:AlignTmp] = $trV
$null = Invoke-AlignAnalysis
$rV3 = $script:LastRes; $rV3.At = $rV.At; $vV.Res = $rV3
$mV3 = Get-QualityCardModel $vV
$v3['tendance : score moyen, pas la pire piste'] = ($aV -lt 148 -and $wV -gt 152 -and $rV3.Prev -eq 150 -and ([string]$mV3.Line2).Contains('Mieux que la mesure précédente (150)'))
$v3Bad = @($v3.Keys | Where-Object { -not $v3[$_] })
Chk 'V3' ($v3Bad.Count -eq 0) "carte de la mesure (vraie Get-QualityCardModel) : $(@($v3.Keys) -join ' ; ') ; ecarts : $(if ($v3Bad.Count) { $v3Bad -join ', ' } else { 'aucun' })"
Reset-State
$st = @{}; foreach ($i in 0..9) { $r = New-Track 1.511 2.025; if ($i -eq 7) { $r = New-Track 1.511 2.025 150.0 }; $st["$([math]::Floor($i / 2)).$($i % 2)"] = Get-TrackMetrics $r }
$null = Show-WriteCheckTable (New-CheckRep $st)
$rC = $script:LastRes
$cw = [math]::Round([double]$st['3.1'].Score, 0); $ca = [math]::Round((@($st.Values | ForEach-Object { [double]$_.Score }) | Measure-Object -Average).Average, 0); $cl = Get-AlLevel 'score' $cw; $cn = Get-AlName $cl
$v4 = [ordered]@{}
$v4['resultat du controle'] = ($rC.Score -eq $cw -and $rC.Lvl -eq $cl -and $rC.Worst -ceq '3.1' -and $rC.Avg -eq $ca -and $rC.NAt -eq 1)
$v4['texte'] = ([string]$rC.ScoreText -ceq "Contrôle après écriture : score $cw ($cn), pire piste 3.1 ; 1 piste(s) au niveau $cn sur 10 ; score moyen $ca sur 10 piste(s) lisible(s)")
$v4['score garde pour l ecran de fin'] = ($script:LastCheckScore.Score -eq $cw -and $script:LastCheckScore.Lvl -eq $cl -and $script:LastCheckScore.Worst -ceq '3.1' -and $script:LastCheckScore.Avg -eq $ca)
$rC.At = [datetime]::new(2026, 11, 30, 18, 45, 0)
$vC = @{ State = 'result'; Kind = 'check'; Reason = ''; At = $rC.At; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 5; RunText = ''; Res = $rC }
$mC = Get-QualityCardModel $vC
$v4['carte du controle'] = ($mC.Score -ceq "$cw" -and $mC.Level -ceq $cn -and $mC.Line2 -ceq "piste 3.1 · 1 piste(s) au niveau $cn sur 10 · score moyen $ca · sur 10 piste(s) lisible(s)" -and $mC.Line2Short -ceq "piste 3.1 · score moyen $ca")
$mMissV = Get-TrackMetrics @(); $mMissV.Missing = $true; $st['5.0'] = $mMissV
$null = Show-WriteCheckTable (New-CheckRep $st)
$rC2 = $script:LastRes; $rC2.At = $rC.At; $vC.Res = $rC2
$mC2 = Get-QualityCardModel $vC
$ill = 'sur 10 piste(s) lisible(s), 1 illisible(s) non comptée(s)'
$v4['carte du controle avec une piste illisible'] = ($rC2.Bad -eq 1 -and $mC2.Line2 -ceq "piste 3.1 · 1 piste(s) au niveau $cn sur 10 · score moyen $ca · $ill" -and $mC2.Line2Short -ceq "$ill · piste 3.1" -and (@($mC2.Line2More) -join ' | ') -ceq "$ill | 1 piste(s) illisible(s) non comptée(s) | piste 3.1")
# Relecture finale : piste illisible parce que son contenu differe de l image : jamais la pire piste lisible
$st.Remove('5.0'); $st['3.1'].Content = 'diff'
$null = Show-WriteCheckTable (New-CheckRep $st)
$v4['piste au contenu different hors du verdict'] = ([string]$script:LastRes.Worst -cne '3.1' -and $script:LastRes.Score -lt $cw -and $script:LastRes.Count -eq 10)
$st['3.1'].Remove('Content')
$v4Bad = @($v4.Keys | Where-Object { -not $v4[$_] })
Chk 'V4' ($v4Bad.Count -eq 0) "controle (vraie Show-WriteCheckTable, pire 3.1 = $cw, moyenne $ca) : $(@($v4.Keys) -join ' ; ') ; ecarts : $(if ($v4Bad.Count) { $v4Bad -join ', ' } else { 'aucun' })"
# V5 : 12.15 rc2 (D2) : vraie Invoke-AlignAnalysis, vraies Get-AlignDiskId, Test-AlignSameDisk et Set-AlignSeries (lecture
# factice sans flux : aucune empreinte, la serie se juge sur le lecteur et les pistes). Meme lecteur et memes 12 pistes :
# tendance ; 11 pistes : « sans comparaison », journal, meilleure moyenne repartie ; puis meme serie de nouveau ; autre
# lecteur : « sans comparaison » ; carte (vraie Get-QualityCardModel)
Reset-State
$kNc = 'Mesure : disquette, pistes ou lecteur différents de la mesure précédente ; tendance et meilleure moyenne repartent de cette mesure.'
$script:FakeScp[$script:AlignTmp] = $trV; $null = Invoke-AlignAnalysis; $r51 = $script:LastRes
$script:FakeScp[$script:AlignTmp] = Get-TrackSet 12 1.511 2.025; $null = Invoke-AlignAnalysis; $r52 = $script:LastRes
$n52 = @($script:RLog | Where-Object { $_ -ceq $kNc }).Count
$script:FakeScp[$script:AlignTmp] = Get-TrackSet 11 1.511 2.025; $null = Invoke-AlignAnalysis; $r53 = $script:LastRes
$n53 = @($script:RLog | Where-Object { $_ -ceq $kNc }).Count
$script:FakeScp[$script:AlignTmp] = Get-TrackSet 11 1.511 2.025; $null = Invoke-AlignAnalysis; $r54 = $script:LastRes
$script:QualView.Drive = '1'; $null = Invoke-AlignAnalysis; $r55 = $script:LastRes; $script:QualView.Drive = ''
$r53.At = $rV.At; $vV.Res = $r53; $m53 = Get-QualityCardModel $vV
$v5 = [ordered]@{}
$v5['meme serie : tendance'] = (-not $r51.NoCmp -and -not $r52.NoCmp -and $r52.Prev -eq $r51.Avg -and $n52 -eq 0)
$v5['11 pistes : sans comparaison'] = ($r53.NoCmp -and $null -eq $r53.Prev -and $n53 -eq 1 -and $r53.Best -eq $r53.Avg -and ([string]$r53.ScoreText).Contains('   sans comparaison (autre disquette, autres pistes ou autre lecteur)'))
$v5['carte'] = (([string]$m53.Line2).Contains('Sans comparaison (disquette, pistes ou lecteur différents de la mesure précédente)') -and -not ([string]$m53.Line2).Contains('que la mesure précédente'))
$v5['meme serie de nouveau'] = (-not $r54.NoCmp -and $r54.Prev -eq $r53.Avg)
$v5['autre lecteur'] = ($r55.NoCmp -and $null -eq $r55.Prev)
$v5Bad = @($v5.Keys | Where-Object { -not $v5[$_] })
Chk 'V5' ($v5Bad.Count -eq 0) "serie comparable de la mesure (D2) : $(@($v5.Keys) -join ' ; ') ; ecarts : $(if ($v5Bad.Count) { $v5Bad -join ', ' } else { 'aucun' })"

'--- N (suite) : etats et reecritures inchanges (valeurs de la 12.10, sans -Before)'
$now = & $scenario
$stNow = Get-StateDigest $now; $decNow = Get-DecisionDigest $now
Chk 'N4' ($stNow -ceq $goldStates) "mesure, deux passes : etat de chacune des $(@($stNow -split ' ').Count) lignes du tableau = valeurs de la 12.10 ($(Get-Short $stNow 60))"
Chk 'N5' ($decNow -ceq $goldDecisions) "controle : pistes faibles et commandes en file (relecture, remesure, passe interrompue) = valeurs de la 12.10 ($(Get-Short $decNow 80))"
$decFns = @('Invoke-WriteCheckAnalysis', 'Update-RepPartial', 'Set-CopyUnstable', 'Merge-RepRetries', 'Add-RepReads')
$noText = @(@($decFns + @('Get-HealthLevel')) | Where-Object { -not $defsNew[$_] })
$readAsym = @($decFns | Where-Object { $defsNew[$_] -match 'Asym|\.R3\b|\.R4\b' })
# 12.11 rc7 (R16) : seule exception voulue, la correction par zones d une ecriture pour un lecteur cible : Invoke-WriteCheckAnalysis
# ne lit l asymetrie que par Find-WriteZones et Complete-WriteZonePass, et la premiere ne rend rien sans Rep.ZoneFix ni
# Rep.AsymExcess (cas Z) ; l etat d une piste (Get-HealthLevel) n en depend jamais
$zoneCalls = @('Find-WriteZones', 'Complete-WriteZonePass', 'Start-WriteZonePass' | Where-Object { $defsNew['Invoke-WriteCheckAnalysis'] -match [regex]::Escape($_) })
# 12.13 : garde commune, puis tetes entieres sous Rep.HeadFix et zones locales sous Rep.ZoneFix
$zoneGate = ($defsX['Find-WriteZones'] -match 'if \(-not \$rep -or -not \$rep\.AsymExcess -or \[int\]\$rep\.Max -lt 2 -or \$rep\.Safety\) \{ return \}' -and
             $defsX['Find-WriteZones'] -match 'if \(\$rep\.HeadFix\) \{' -and $defsX['Find-WriteZones'] -match 'if \(-not \$rep\.ZoneFix\) \{ return \}')
Chk 'N6' ($noText.Count -eq 0 -and $readAsym.Count -eq 0 -and $defsNew['Get-HealthLevel'] -notmatch '\$asym|\.Asym|Get-AsymSign' -and $zoneCalls.Count -eq 3 -and $zoneGate) "les fonctions qui decident de l etat d une piste et des reecritures du controle ($($decFns.Count + 1) textes lus, $($noText.Count) absent) ne lisent ni l asymetrie ni son signe ; en defaut : $(if ($readAsym.Count) { $readAsym -join ', ' } else { 'aucune' }) ; exception de la rc7 : appels de la correction par zones $($zoneCalls -join ', '), Find-WriteZones sans effet sans Rep.ZoneFix ni Rep.HeadFix, Rep.AsymExcess, 2 passes et sans garde-fou ($zoneGate)"
if (-not $Before) {
    'Q0-Q7    saute : sans -Before <copie de la source de la 12.10>, l equivalence avec la 12.10 n est pas rejouee (N1, N3, N4 et N5 en gardent les valeurs)'
} else {
    if (-not (Test-Path -LiteralPath (Join-Path $Before 'src\modules\190-fn-qualite-alignement.ps1'))) { throw "source d avant introuvable sous $Before" }
    $genOld = Join-Path $here 'gen-avant.ps1'
    $defsOld = New-Gen $Before $genOld $fnOld @() $asgOld
    $a = Invoke-InVersion $genOld $scenario
    $b = Invoke-InVersion $genNew $scenario
    Chk 'Q0' ($a.Corr -and $a.Flag -eq $false -and -not $b.Corr) "source d avant : fonctions de la correction presentes ($($a.Corr)), drapeau QualAsymRefOn $($a.Flag) (livree desactivee), releve du motif pose dans les courbes du lecteur ; source testee : correction absente ($(-not $b.Corr))"
    $d1 = Compare-Seq $a.M1.Rows (Remove-CellSign $b.M1.Rows); $d2 = Compare-Seq $a.M1.Rest (Remove-AsymLines $b.M1.Rest)
    $d3 = Compare-Seq $a.M2.Rows (Remove-CellSign $b.M2.Rows); $d4 = Compare-Seq $a.M2.Rest (Remove-AsymLines $b.M2.Rest)
    $nSig = (Get-SignCount $b.M1.Rows) + (Get-SignCount $b.M2.Rows)
    Chk 'Q1' (-not $d1 -and -not $d2 -and -not $d3 -and -not $d4 -and @($a.M1.Rows).Count -eq 32 -and @($a.M2.Rows).Count -eq 32 -and (Get-SignCount $a.M1.Rows) -eq 0 -and $nSig -gt 0) "mesure, deux passes de 32 pistes : memes lignes du tableau (au signe pres : $nSig cases signees), memes scores, etats, derniere mesure, resultat et journal$(if ($d1 + $d2 + $d3 + $d4) { ' ; ecart : ' + (@($d1, $d2, $d3, $d4) | Where-Object { $_ } | Select-Object -First 1) })"
    $d1 = Compare-Seq $a.C0 $b.C0; $d2 = Compare-Seq $a.C1 $b.C1
    $nCmd = @($a.C0 | Where-Object { $_ -like 'commande *' }).Count; $nCmd1 = @($a.C1 | Where-Object { $_ -like 'commande *' }).Count
    $wk0 = [string](@($a.C0 | Where-Object { $_ -like 'faibles *' })[0]); $wk1 = [string](@($a.C1 | Where-Object { $_ -like 'faibles *' })[0])
    Chk 'Q2' (-not $d1 -and -not $d2 -and $nCmd -ge 3 -and $nCmd1 -ge 3 -and $wk0.Length -gt 12 -and $wk1.Length -gt 8) "controle, relecture puis remesure : meme etat de chaque piste, memes pistes faibles ($(Get-Short $wk0 60) ; puis $wk1), memes commandes en file ($nCmd puis $nCmd1), meme journal$(if ($d1 + $d2) { ' ; ecart : ' + (@($d1, $d2) | Where-Object { $_ } | Select-Object -First 1) })"
    $d1 = Compare-Seq $a.P $b.P
    Chk 'Q3' (-not $d1 -and $a.Blank -ceq $b.Blank -and @($a.P | Where-Object { $_ -like "piste $($a.Blank) *Missing=True*" }).Count -eq 1) "passe interrompue (Update-RepPartial) : meme etat, memes pistes faibles, piste $($a.Blank) effacee et non reecrite comptee absente$(if ($d1) { ' ; ecart : ' + $d1 })"
    $d1 = Compare-Seq $a.T.Rows (Remove-CellSign $b.T.Rows); $d2 = Compare-Seq $a.T.Rest (Remove-AsymLines $b.T.Rest)
    Chk 'Q4' (-not $d1 -and -not $d2 -and @($a.T.Rows).Count -eq 33) "tableau du controle : $(@($a.T.Rows).Count) lignes identiques au signe pres ($(Get-SignCount $b.T.Rows) cases signees), meme derniere mesure, meme resultat$(if ($d1 + $d2) { ' ; ecart : ' + (@($d1, $d2) | Where-Object { $_ } | Select-Object -First 1) })"
    # Texte des fonctions de decision : identique ; Get-TrackMetrics au commentaire de la correction pres ;
    # Invoke-WriteCheckAnalysis et Update-RepPartial aux appels retires pres
    function Get-Lf([string]$s) { return $s.Replace("`r", '') }
    $same = @('Get-HealthLevel', 'Get-AlLevel', 'Get-JitterRedBound', 'Set-CopyUnstable', 'Get-TrackKeyOrder', 'Sort-TrackKeys', 'Get-TrackGroups', 'Get-TSpecExtras', 'Merge-RepRetries', 'Add-RepReads', 'Test-RepFakeIndex', 'Format-CylList')
    $diff = @($same | Where-Object { -not ((Get-Lf $defsOld[$_]) -ceq (Get-Lf $defsNew[$_])) })
    $tmOld = (Get-Lf $defsOld['Get-TrackMetrics']) -replace ' +# 12\.10 : meme formule apres correction de l asymetrie \(Set-TrackAsymRef\)', ''
    $waOld = (Get-Lf $defsOld['Invoke-WriteCheckAnalysis']).Replace('; [void](Set-TrackAsymRef $m ([int][math]::Floor([int]$tn / 2)) ([int]$tn % 2) $arefs) }', ' }')
    $waOld = $waOld -replace '(?m)^ +\$arefs = Get-AsymRefs \(\[string\]\$cmbDrive\.Text\) +# 12\.10 : [^\n]*\n', ''
    $rpOld = (Get-Lf $defsOld['Update-RepPartial']).Replace('; [void](Set-TrackAsymRef $mm ([int][math]::Floor([int]$tn / 2)) ([int]$tn % 2) (Get-AsymRefs ([string]$cmbDrive.Text)))', '')
    if (-not ($tmOld -ceq (Get-Lf $defsNew['Get-TrackMetrics']))) { $diff += 'Get-TrackMetrics' }
    if (-not ($waOld -ceq (Get-Lf $defsNew['Invoke-WriteCheckAnalysis']))) { $diff += 'Invoke-WriteCheckAnalysis' }
    if (-not ($rpOld -ceq (Get-Lf $defsNew['Update-RepPartial']))) { $diff += 'Update-RepPartial' }
    Chk 'Q5' ($diff.Count -eq 0) "$($same.Count) fonctions de decision au caractere pres ; Get-TrackMetrics au commentaire pres ; Invoke-WriteCheckAnalysis et Update-RepPartial aux appels retires pres ; differentes : $(if ($diff.Count) { $diff -join ', ' } else { 'aucune' })"
    Chk 'Q6' ($a.Gold -ceq $gold -and $b.Gold -ceq $gold) "valeurs de N3 = celles que rend la source d avant$(if (-not ($a.Gold -ceq $gold)) { ' ; source d avant : ' + $a.Gold })"
    Chk 'Q7' ((Get-StateDigest $a) -ceq $goldStates -and (Get-DecisionDigest $a) -ceq $goldDecisions) "valeurs de N4 et de N5 = celles que rend la source d avant"
}

# TE18 (12.13, version finale) : mesure par le lecteur cible d une disquette ecrite pour lui depuis une image IPF protegee
# contre la copie : vraie Invoke-AlignAnalysis, memoire de l ecriture posee ici (cle « A>0 », 10 pistes, famille std,
# piste protegee 0.1). 0.1 a 40 erreurs par tour : non jugee (ni etat du support, ni pire piste), etat « NON JUGÉE » ; jugee
# comme sans memoire : memoire d un autre lecteur cible, sans piste protegee, autre nombre de pistes, autre famille ;
# mesure continue : ligne du journal a la premiere passe seulement ; piste protegee illisible : hors des critiques ;
# toutes les pistes protegees : aucune piste analysable, sans erreur. Recalage hors de ce cas (logic-cible-recalage)
function Invoke-TargetRecalOffer($res, $tracks) { return 'none' }
$chkAlTarget = [pscustomobject]@{ Checked = $false }
$trP = @{}; foreach ($c in 0..4) { $trP[2 * $c] = New-TrackX 0.016 0.018; $trP[2 * $c + 1] = New-TrackX 0.021 0.023 }
$trP[1] = @((New-Rev 57.0 1.521 2.023 40 0 2000.0), (New-Rev 57.0 1.521 2.023 40 0 2000.0), (New-Rev 57.0 1.521 2.023 40 0 2000.0))
function New-PtMem([int]$tracks = 10, $prot = @('0.1'), [string]$fam = 'std') {
    return @{ Id = 'W20261207100000'; Date = '07/12/2026 10:00'; At = '2026-12-07 10:00:00'; Image = 'protegee.ipf'; Fam = $fam; Tracks = $tracks; Prot = [string[]]@($prot); Heads = [int[]]@(0, 1); H = @{} }
}
function Invoke-PtMeasure($mem, [string]$key, [int]$pass, $tracks) {
    Reset-State
    $script:LastTargetWrites = if ($mem) { @{ $key = $mem } } else { $null }
    if ($pass -gt 0) { $script:AlignLoop = $true; $script:QualView.Pass = $pass }
    $script:FakeScp[$script:AlignTmp] = $tracks
    $null = Invoke-AlignAnalysis
    return $script:LastRes
}
$ptLine = "Mesure : 1 piste(s) protégée(s) contre la copie dans l'image IPF protegee.ipf écrite le 07/12/2026 10:00 pour ce lecteur (densité non standard), non jugée(s) : ni état du support, ni zone instable, ni pire piste : 0.1. Seul le logiciel lancé sur sa machine dit si la protection fonctionne."
$ptSain = "SUPPORT SAIN  -  9/9 pistes propres (erreurs, trous, stabilité, jitter dans les normes) ; 1 piste(s) protégée(s) contre la copie de l'image IPF, non jugée(s) : 0.1"
$te18 = [ordered]@{}
$rT = Invoke-PtMeasure $null '' 0 $trP; $wT = $lvAl.Columns[1].Width
$te18['temoin sans memoire : 0.1 jugee, pire piste, support pas sain'] = ($rT.Health -ge 1 -and (@($rT.WatchKeys) + @($rT.CritKeys)) -contains '0.1' -and [int]$rT.NTracks -eq 10 -and [string]$rT.Worst -ceq '0.1' -and
    @($script:RLog | Where-Object { $_ -clike '*image IPF*' }).Count -eq 0)
$rP = Invoke-PtMeasure (New-PtMem) 'A>0' 0 $trP
$logP = @($script:RLog)
$rowP = @(@($lvAl.Items) | Where-Object { [string]$_.Text -ceq '0.1' }); $wP = $lvAl.Columns[1].Width
$te18['protegee : support sain, 9 pistes jugees, phrase'] = ($rP.Health -eq 0 -and @($rP.WatchKeys).Count -eq 0 -and @($rP.CritKeys).Count -eq 0 -and [int]$rP.NTracks -eq 9 -and [string]$rP.HealthText -ceq $ptSain -and
    (@($rP.ProtKeys) -join ',') -ceq '0.1')
$te18['protegee : ligne du journal, une fois, avant l etat du support'] = (@($logP | Where-Object { $_ -ceq $ptLine }).Count -eq 1 -and [array]::IndexOf($logP, $ptLine) -ge 0 -and
    [array]::IndexOf($logP, $ptLine) -lt [array]::IndexOf($logP, "Mesure : $ptSain"))
$te18['protegee : pire piste autre, score moyen inchange'] = ([string]$rP.Worst -cne '0.1' -and $rP.Avg -eq $rT.Avg -and $rP.Score -lt $rT.Score)
$te18['protegee : etat NON JUGEE'] = ($rowP.Count -eq 1 -and [string]$rowP[0].SubItems[1].Text -ceq 'NON JUGÉE, protégée (IPF)' -and [string]$rowP[0].Tag.State -ceq 'hq' -and
    $rowP[0].SubItems[1].BackColor -eq $script:AlColors[1] -and [string]$rowP[0].SubItems[6].Text -cne '-' -and @(@($lvAl.Items) | Where-Object { [string]$_.Tag.State -ceq 'hq' }).Count -eq 1)
# Carte (vraie Get-QualityCardModel) : la piste non jugee y est dite ; colonne Etat elargie comme au controle
$atP = [datetime]::new(2026, 12, 7, 11, 0, 0); $rP.At = $atP; $rT.At = $atP
$cP = Get-QualityCardModel @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $atP; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 5; RunText = ''; Res = $rP }
$cT = Get-QualityCardModel @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $atP; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 5; RunText = ''; Res = $rT }
$te18['carte : piste protegee dite, temoin sans mention ; colonne Etat'] = ([string]$cP.SubShort -ceq '9/9 pistes propres, 1 piste(s) protégée(s) (IPF) non jugée(s) · 11:00' -and -not ([string]$cT.SubShort).Contains('IPF') -and
    $wP -eq 302 -and $wT -eq 222)
$tm = [ordered]@{ 'autre lecteur cible' = @((New-PtMem), 'A>5'); 'sans piste protegee' = @((New-PtMem -prot @()), 'A>0')
                  'autre nombre de pistes' = @((New-PtMem -tracks 160), 'A>0'); 'autre famille' = @((New-PtMem -fam 'hd'), 'A>0') }
foreach ($v in @($tm.Keys)) {
    $r = Invoke-PtMeasure $tm[$v][0] $tm[$v][1] 0 $trP
    $te18["$v : jugee comme sans memoire"] = ($r.Health -eq $rT.Health -and [string]$r.HealthText -ceq [string]$rT.HealthText -and [string]$r.Worst -ceq '0.1' -and @($script:RLog | Where-Object { $_ -clike '*image IPF*' }).Count -eq 0)
}
$rL1 = Invoke-PtMeasure (New-PtMem) 'A>0' 1 $trP; $nL1 = @($script:RLog | Where-Object { $_ -ceq $ptLine }).Count
$rL2 = Invoke-PtMeasure (New-PtMem) 'A>0' 2 $trP; $nL2 = @($script:RLog | Where-Object { $_ -ceq $ptLine }).Count
$te18['mesure continue : ligne a la premiere passe, piste jamais jugee'] = ($nL1 -eq 1 -and $nL2 -eq 0 -and $rL1.Health -eq 0 -and $rL2.Health -eq 0 -and [string]$rL2.HealthText -ceq $ptSain)
$trB = @{}; foreach ($k in @($trP.Keys)) { $trB[$k] = $trP[$k] }
$trB[1] = @((New-Rev ([double]::NaN) 1.5 2.0 0 0 2000.0), (New-Rev ([double]::NaN) 1.5 2.0 0 0 2000.0), (New-Rev ([double]::NaN) 1.5 2.0 0 0 2000.0))
$rB0 = Invoke-PtMeasure $null '' 0 $trB
$rowB0 = @(@($lvAl.Items) | Where-Object { [string]$_.Text -ceq '0.1' })
$rB = Invoke-PtMeasure (New-PtMem) 'A>0' 0 $trB
$rowB = @(@($lvAl.Items) | Where-Object { [string]$_.Text -ceq '0.1' })
$te18['illisible : temoin critique, protegee non jugee'] = ($rB0.Health -eq 2 -and [int]$rB0.Bad -eq 1 -and $rowB0.Count -eq 1 -and [string]$rowB0[0].SubItems[1].Text -ceq 'ILLISIBLE' -and [string]$rowB0[0].Tag.State -ceq 'h2' -and
    $rB.Health -eq 0 -and [int]$rB.Bad -eq 0 -and @($rB.CritKeys).Count -eq 0 -and $rowB.Count -eq 1 -and [string]$rowB[0].SubItems[1].Text -ceq 'NON JUGÉE, protégée (IPF)' -and [string]$rowB[0].Tag.State -ceq 'hq' -and
    $rowB[0].SubItems[1].BackColor -eq $script:AlColors[1])
$allK = @(0..4 | ForEach-Object { "$_.0"; "$_.1" })
$errA = ''; $rA = $null
try { $rA = Invoke-PtMeasure (New-PtMem -prot $allK) 'A>0' 0 $trP } catch { $errA = "$($_.Exception.Message)" }
$te18['toutes protegees : aucune piste analysable, sans erreur'] = (-not $errA -and $rA -and [string]$rA.ScoreText -ceq 'Aucune piste analysable' -and $rA.Health -eq 0 -and @($rA.ProtKeys).Count -eq 10)
$script:LastTargetWrites = $null; $script:AlignLoop = $false
$te18Bad = @($te18.Keys | Where-Object { -not $te18[$_] })
Chk 'TE18' ($te18Bad.Count -eq 0) "mesure par le lecteur cible d une ecriture IPF protegee : « $([string]$rP.HealthText) » ; ecarts : $(if ($te18Bad.Count) { $te18Bad -join ', ' } else { 'aucun' })$(if ($errA) { " ; erreur : $errA" })"
# TE18c (etape 4, reste 1 de l etape 2) : vraie Invoke-AlignAnalysis, memoire de TE18 avec une empreinte : le SCP de la
# mesure n est lu qu une fois pour toute l analyse (pistes protegees, pistes adaptees, memoire du decalage corrigible : trois
# appels de Get-TargetWriteMemoryFor ; recalage bouchonne ici), puis oublie ; resultat egal a celui de TE18 (empreinte non
# lisible dans ce fichier factice : regle d avant la 12.15, comme sans empreinte)
$memF = New-PtMem; $memF.Fp = [string[]]@('f1', 'f2', 'f3', 'f4', 'f5', 'f6', 'f7', 'f8'); $memF.FpTn = 0; $memF.FpCell = 2000.0
$script:TargetWriteScpCache = $null
$rF = Invoke-PtMeasure $memF 'A>0' 0 $trP
$cF = $script:TargetWriteScpCache
$script:LastTargetWrites = $null
Chk 'TE18c' ($cF -and [int]$cF.Reads -eq 1 -and -not $cF.On -and $null -eq $cF.Data -and [string]$cF.Path -ceq [string]$script:AlignTmp -and [string]$rF.HealthText -ceq [string]$rP.HealthText -and (@($rF.ProtKeys) -join ',') -ceq '0.1' -and [string]$rF.OffsetText -ceq [string]$rP.OffsetText) "lectures du fichier de la mesure pendant l analyse : $(if ($cF) { $cF.Reads }) (1), octets oublies a la fin ($(if ($cF) { -not $cF.On })) ; resultat egal a TE18 : « $([string]$rF.HealthText) »"
# TE18d (etape 5, reste de l etape 4) : lectures DIRECTES du fichier de la mesure pendant la meme analyse comptees aussi :
# Get-TargetWriteScpBytes hors lecture gardee (enveloppe qui appelle la vraie) et Read-ScpTrackFlux sans octets fournis
# (empreinte de la serie, Get-AlignDiskId : avant l etape 5, une lecture du fichier par essai, jusqu a 4). Read-ScpTrackFlux
# factice ici (comptage seul, flux illisible comme sans elle) ; attendu : aucune lecture directe, octets de la lecture gardee
$script:TeB = @{ Direct = 0; Calls = 0 }; $script:TeF = @{ Direct = 0; Data = 0 }
$teRealB = ${function:Get-TargetWriteScpBytes}
function Get-TargetWriteScpBytes([string]$path) {
    $c = $script:TargetWriteScpCache; $script:TeB.Calls++
    if (-not $c -or -not $c.On -or [string]$c.Path -cne $path) { $script:TeB.Direct++ }
    $b = & $teRealB $path
    return , $b
}
function Read-ScpTrackFlux([string]$path, [int]$tn, [byte[]]$data = $null) {
    if ($null -eq $data) { $script:TeF.Direct++ } else { $script:TeF.Data++ }
    throw 'flux factice'
}
$script:TargetWriteScpCache = $null
$rD = Invoke-PtMeasure $memF 'A>0' 0 $trP
$cD = $script:TargetWriteScpCache
$script:LastTargetWrites = $null
Remove-Item -LiteralPath 'function:Read-ScpTrackFlux'
${function:Get-TargetWriteScpBytes} = $teRealB
Chk 'TE18d' ($cD -and [int]$cD.Reads -eq 1 -and $script:TeB.Direct -eq 0 -and $script:TeB.Calls -ge 2 -and $script:TeF.Direct -eq 0 -and $script:TeF.Data -ge 1 -and [string]$rD.OffsetText -ceq [string]$rP.OffsetText) "lectures directes : Get-TargetWriteScpBytes $($script:TeB.Direct) sur $($script:TeB.Calls) appels, Read-ScpTrackFlux $($script:TeF.Direct) (essais d empreinte sur les octets gardes : $($script:TeF.Data)) ; lecture gardee : $(if ($cD) { $cD.Reads })"
# TE18e (etape 5, reste de l etape 4) : lecture gardee oubliee aussi sur une erreur de l analyse (try/finally) et sur le
# retour anticipe d une relecture des pistes en erreur (Start-AlignReread) ; fonctions remplacees ici le temps du cas
$teRealO = ${function:Invoke-TargetRecalOffer}
function Invoke-TargetRecalOffer($res, $tracks) { throw 'erreur factice du recalage' }
$script:TargetWriteScpCache = $null; $errE = ''
try { $null = Invoke-PtMeasure $memF 'A>0' 0 $trP } catch { $errE = "$($_.Exception.Message)" }
$cE = $script:TargetWriteScpCache
${function:Invoke-TargetRecalOffer} = $teRealO
$teRealR = ${function:Start-AlignReread}
function Start-AlignReread($tracks, $prot) { return $true }
$script:TargetWriteScpCache = $null
$rE2 = Invoke-PtMeasure $memF 'A>0' 0 $trP
$cE2 = $script:TargetWriteScpCache
${function:Start-AlignReread} = $teRealR
$script:LastTargetWrites = $null
Chk 'TE18e' ($errE -ceq 'erreur factice du recalage' -and $cE -and -not $cE.On -and $null -eq $cE.Data -and [int]$cE.Reads -eq 1 -and $null -eq $rE2 -and $cE2 -and -not $cE2.On -and $null -eq $cE2.Data) "erreur de l analyse : « $errE », lecture gardee oubliee ($(if ($cE) { -not $cE.On })) ; retour anticipe (relecture lancee) : resultat $(if ($null -eq $rE2) { 'aucun' } else { 'pose' }), lecture gardee oubliee ($(if ($cE2) { -not $cE2.On }))"
# TE18f (etape 5, reste de l etape 4) : vraie Invoke-AlignAnalysis, memoire d une ecriture a zones reconnue comme la
# disquette mesuree : decalage corrigible compte comme le recalage (vraies Get-TargetWriteMemoryFor, Get-ReadOffsetMem,
# Get-ReadOffset, Get-ReadOffsetText). Reconnaissance par l empreinte remplacee ici par 'same' (le vrai rapprochement des
# empreintes : logic-recalage-rc2, C54c). Memoire : tete 0, zone corrigee au cylindre 1 (ZoneDz -2 ns) et zone sans
# correction connue au cylindre 2. Pistes factices identiques : mediane de la tete 0 inchangee (TE18), 1 piste de zone
# comptee correction retiree, 1 ecartee ; sans reconnaissance (memoire d une autre disquette) : rien de dit
$teRealS = ${function:Test-TargetWriteSameDisk}
function Test-TargetWriteSameDisk($mem, [byte[]]$data, $tracks) { return 'same' }
$memZ = New-PtMem; $memZ.Fp = [string[]]@('z1', 'z2', 'z3', 'z4', 'z5', 'z6', 'z7', 'z8'); $memZ.FpTn = 0; $memZ.FpCell = 1888.0
$memZ.H = @{ '0' = @{ Zones = [int[]]@(1, 2); ZoneDz = @{ 1 = -2.0 } } }
$script:TargetWriteScpCache = $null
$rZ = Invoke-PtMeasure $memZ 'A>0' 0 $trP
$cZ = $script:TargetWriteScpCache
function Test-TargetWriteSameDisk($mem, [byte[]]$data, $tracks) { return 'other' }
$rZo = Invoke-PtMeasure $memZ 'A>0' 0 $trP
${function:Test-TargetWriteSameDisk} = $teRealS
$script:LastTargetWrites = $null
$expZf = [string]$rP.OffsetText + " Disquette reconnue (écriture du 07/12/2026 10:00), pistes comptées comme pour le recalage : 1 piste(s) des zones corrigées, leur correction retirée ; 1 piste(s) d'une correction de tête entière ou d'une zone non gardée écartée(s)."
Chk 'TE18f' ([string]$rP.OffsetText -and [string]$rZ.OffsetText -ceq $expZf -and $cZ -and [int]$cZ.Reads -eq 1 -and -not $cZ.On -and -not ([string]$rZo.OffsetText).Contains('Disquette reconnue')) "memoire a zones reconnue : « $([string]$rZ.OffsetText) » ; autre disquette : « $([string]$rZo.OffsetText) » ; lecture gardee : $(if ($cZ) { $cZ.Reads })"

# TE19 (12.14) : case « Asym. » d une piste protegee contre la copie. Ses intervalles sont voulus par la protection : la
# case garde la valeur mesuree, sans la couleur d un niveau (fond et texte par defaut de la liste, ceux de la case
# « Cellule », jamais coloree) ; les cases erreurs, trous, stabilite, jitter et score gardent leur niveau
function Test-SameCell($a, $b) { return ($a.BackColor.ToArgb() -eq $b.BackColor.ToArgb() -and $a.ForeColor.ToArgb() -eq $b.ForeColor.ToArgb()) }
function Test-CellLevel($c, [int]$lv) { return ($c.BackColor.ToArgb() -eq $script:AlColors[$lv].ToArgb() -and $c.ForeColor.ToArgb() -eq $script:AlFg[$lv].ToArgb()) }
$te19 = [ordered]@{}
# Ecarts +0,060 et +0,070 : asymetrie 0,130, niveau 3 (rouge, texte blanc) ; 30 erreurs par tour : case erreurs rouge
$mPa = Get-TrackMetrics @((New-Rev 57.0 1.56 2.07 30 0 2000.0), (New-Rev 57.0 1.56 2.07 30 0 2000.0), (New-Rev 57.0 1.56 2.07 30 0 2000.0))
$rowJ = New-AlignRow '0.1' $mPa '' '-' -1
$rowQ = New-AlignRow '0.1' $mPa ', protégée (IPF)' '-' -1 -Prot
$te19['jeu : asymetrie de niveau 3, erreurs de niveau 3'] = ((Get-AlLevel 'asym' $mPa.Asym) -eq 3 -and (Get-AlLevel 'err' $mPa.Ooc) -eq 3)
$te19['piste jugee : case Asym. a la couleur de son niveau'] = (Test-CellLevel $rowJ.SubItems[8] 3)
$te19['protegee : valeur gardee'] = ([string]$rowQ.SubItems[8].Text -ceq '+0,130' -and [string]$rowQ.SubItems[8].Text -ceq [string]$rowJ.SubItems[8].Text)
$te19['protegee : fond et texte par defaut (ceux de la case Cellule)'] = ((Test-SameCell $rowQ.SubItems[8] $rowQ.SubItems[9]) -and -not (Test-CellLevel $rowQ.SubItems[8] 3) -and (Test-SameCell $rowQ.SubItems[9] $rowJ.SubItems[9]))
$te19['protegee : autres cases a leur niveau'] = (@(2..6 | Where-Object { -not (Test-SameCell $rowQ.SubItems[$_] $rowJ.SubItems[$_]) }).Count -eq 0 -and (Test-CellLevel $rowQ.SubItems[2] 3) -and
    [string]$rowQ.SubItems[1].Text -ceq 'NON JUGÉE, protégée (IPF)' -and [string]$rowQ.Tag.State -ceq 'hq' -and $rowQ.SubItems[1].BackColor.ToArgb() -eq $script:AlColors[1].ToArgb())
# Asymetrie attendue (ecriture pour un lecteur cible) : la couleur de la piste jugee suit l ecart a l attendu, la piste
# protegee reste sans couleur
$mPe = Get-TrackMetrics (New-TrackX 0.060 0.070); Set-TrackAsymExpected $mPe 30 2.0
$rowJe = New-AlignRow '0.1' $mPe '' '-' -1
$rowQe = New-AlignRow '0.1' $mPe ', protégée (IPF)' '-' -1 -Prot
$te19['asymetrie attendue : jugee coloree, protegee sans couleur'] = ($null -ne $mPe.AsymDev -and (Test-CellLevel $rowJe.SubItems[8] (Get-AlLevel 'asym' $mPe.AsymDev)) -and (Test-SameCell $rowQe.SubItems[8] $rowQe.SubItems[9]))
$rowQb = New-AlignRow '0.1' $mBad ', protégée (IPF)' '-' -1 -Prot
$te19['protegee illisible : ligne inchangee'] = ([string]$rowQb.SubItems[8].Text -ceq '-' -and [string]$rowQb.SubItems[1].Text -ceq 'NON JUGÉE, protégée (IPF)' -and [string]$rowQb.Tag.State -ceq 'hq')
# Vraie Invoke-AlignAnalysis, scenario de TE18 (piste 0.1 : ecarts +0,021 et +0,023, asymetrie 0,044, niveau 1)
$null = Invoke-PtMeasure $null '' 0 $trP
$rowT9 = @(@($lvAl.Items) | Where-Object { [string]$_.Text -ceq '0.1' })
$t9w = ($rowT9.Count -eq 1 -and (Test-CellLevel $rowT9[0].SubItems[8] 1) -and -not (Test-SameCell $rowT9[0].SubItems[8] $rowT9[0].SubItems[9]))
$null = Invoke-PtMeasure (New-PtMem) 'A>0' 0 $trP
$rowP9 = @(@($lvAl.Items) | Where-Object { [string]$_.Text -ceq '0.1' }); $rowO9 = @(@($lvAl.Items) | Where-Object { [string]$_.Text -ceq '1.1' })
$te19['mesure par le lecteur cible : case Asym. de la piste protegee sans couleur, temoin et autres pistes colores'] = ($t9w -and $rowP9.Count -eq 1 -and [string]$rowP9[0].SubItems[8].Text -ceq '+0,044' -and
    (Test-SameCell $rowP9[0].SubItems[8] $rowP9[0].SubItems[9]) -and (Test-CellLevel $rowP9[0].SubItems[2] 3) -and $rowO9.Count -eq 1 -and (Test-CellLevel $rowO9[0].SubItems[8] 1))
$script:LastTargetWrites = $null; $script:AlignLoop = $false
$te19Bad = @($te19.Keys | Where-Object { -not $te19[$_] })
Chk 'TE19' ($te19Bad.Count -eq 0) "case « Asym. » d une piste protegee : $(@($te19.Keys) -join ' ; ') ; ecarts : $(if ($te19Bad.Count) { $te19Bad -join ', ' } else { 'aucun' })"

# TE20 (12.14) : avis d une mesure jugee pour le lecteur cible (Get-TargetMeasureWarn) : les pistes saines en erreur ne
# comptent ni les pistes protegees (Prot) ni les pistes a la precompensation adaptee a leur longueur (Mix) de la derniere
# ecriture gardee en memoire pour le lecteur qui mesure (plan.Src), aux conditions de Get-TargetWriteProt (autant de
# pistes, meme famille). Dix pistes saines, cellule 2000 ns, erreurs sur 0.1, 2.0 et 3.1
function New-WarnTracks { $t = @{}; foreach ($c in 0..4) { foreach ($h in 0, 1) { $t["$c.$h"] = @{ Level = 0; Ooc = 0.0; Cell = 2000.0 } } }; $t['0.1'].Ooc = 0.4; $t['2.0'].Ooc = 0.6; $t['3.1'].Ooc = 0.2; return $t }
function New-WarnMem($prot, $mix, [int]$tracks = 10, [string]$fam = 'std') { $m = New-PtMem -tracks $tracks -prot $prot -fam $fam; $m.Mix = [string[]]@($mix); return $m }
function Get-WarnKeys($mem, [string]$key, [string]$judge = 'near') {
    $script:LastTargetWrites = if ($mem) { @{ $key = $mem } } else { $null }
    $w = Get-TargetMeasureWarn @{ On = $true; Tgt = 'BETA'; Src = '0' } @{ NExp = 10; Judge = $judge } (New-WarnTracks)
    return @{ K = (@($w.Keys) -join ','); Warn = [bool]$w.Warn; Text = [string]$w.Text }
}
$te20 = [ordered]@{}
$w0 = Get-WarnKeys $null ''
$te20['temoin sans memoire : trois pistes saines en erreur'] = ($w0.K -ceq '0.1,2.0,3.1' -and $w0.Warn -and $w0.Text -ceq ($kErrW -f 'BETA', '3', '0.1, 2.0, 3.1'))
$wa = Get-WarnKeys (New-WarnMem @('0.1') @('2.0')) 'A>0'
$te20['piste protegee et piste adaptee a sa longueur : hors de l avis'] = ($wa.K -ceq '3.1' -and $wa.Warn -and $wa.Text -ceq ($kErrW -f 'BETA', '1', '3.1'))
$wb = Get-WarnKeys (New-WarnMem @() @('2.0', '3.1')) 'A>0'
$wc = Get-WarnKeys (New-WarnMem @('0.1', '3.1') @()) 'A>0'
$te20['Mix seul, Prot seul'] = ($wb.K -ceq '0.1' -and $wc.K -ceq '2.0')
$wd = Get-WarnKeys (New-WarnMem @('0.1') @('2.0', '3.1', '70.0')) 'A>0'
$te20['toutes exclues : aucun avis, texte vide'] = ($wd.K -ceq '' -and -not $wd.Warn -and $wd.Text -ceq '')
$we = Get-WarnKeys (New-WarnMem @('0.1') @('2.0', '3.1')) 'A>0' 'off'
$te20['asymetrie eloignee : avis garde, sans les pistes exclues'] = ($we.K -ceq '' -and $we.Warn -and $we.Text -ceq ($kAsymW -f 'BETA'))
$tw = [ordered]@{ 'autre lecteur cible' = @((New-WarnMem @('0.1') @('2.0')), 'A>5'); 'autre nombre de pistes' = @((New-WarnMem @('0.1') @('2.0') 160), 'A>0'); 'autre famille' = @((New-WarnMem @('0.1') @('2.0') 10 'long'), 'A>0')
                  'memoire sans Mix ni Prot' = @((New-PtMem -prot @()), 'A>0') }
foreach ($v in @($tw.Keys)) { $wv = Get-WarnKeys $tw[$v][0] $tw[$v][1]; $te20["$v : comme sans memoire"] = ($wv.K -ceq '0.1,2.0,3.1') }
$script:LastTargetWrites = $null
$te20Bad = @($te20.Keys | Where-Object { -not $te20[$_] })
Chk 'TE20' ($te20Bad.Count -eq 0) "avis d une mesure jugee pour le lecteur cible : $(@($te20.Keys) -join ' ; ') ; sans memoire « $($w0.K) », avec « $($wa.K) » ; ecarts : $(if ($te20Bad.Count) { $te20Bad -join ', ' } else { 'aucun' })"

# ---------------------------------------------------------------- NA : asymetrie non mesuree (12.14 rc2)
"--- NA : asymetrie non mesuree d une piste presque sans intervalle de 3 ou de 4 cellules (12.14 rc2)"
# Une piste lisible dont un tour ne porte aucun intervalle de 3 ou de 4 cellules a un rapport 3T/2T ou 4T/2T NaN avec un
# jitter fini (ScpStats.Analyze, 030) : son asymetrie et son score valaient NaN, et le resume de l asymetrie levait une
# exception a leur conversion en entier : ni la mesure ni le controle apres ecriture n affichaient de resultat. Regle :
# asymetrie non mesuree (AsymNA) quand a) un rapport moyen n est pas fini, ou b) des tours portent le champ Gs et aucun
# n a de gain structurel fini (moins de 30 intervalles de 3 ou de 4 cellules par tour : rapports finis, sur une poignee
# d intervalles). Tours factices, valeurs inventees, attendus calcules a la main ; le vrai ScpStats.Analyze sur des
# flux : logic-contenu-asymetrie (NM1 a NM4). Lecteurs fictifs ALPHA (ecrit et relit) et BETA (cible). Variables
# prefixees na
$naKM = "Mesure : asymétrie non mesurée sur {0} piste(s), qui portent trop peu d'intervalles de 3 ou de 4 cellules (piste de remplissage ou presque vide) ; elle ne compte pas dans leur score : {1}."
$naKC = "Contrôle après écriture : asymétrie non mesurée sur {0} piste(s), qui portent trop peu d'intervalles de 3 ou de 4 cellules (piste de remplissage ou presque vide) ; elle ne compte pas dans leur score : {1}."
$naFor = @{ Target = 'BETA'; Src = 'ALPHA' }
# Tour de la regle a : rapport 4T/2T NaN (aucun intervalle de 4 cellules), sans champ Gs ; cellule de 2 000 ns
function New-NaRevA([double]$j = 57.0, [double]$ooc = 0, [int]$nflux = 40000) { return (New-Rev $j 1.6375 ([double]::NaN) $ooc 0 2000.0 $nflux) }
function New-NaTrackA { return ,@((New-NaRevA), (New-NaRevA), (New-NaRevA)) }
# Piste de la regle b : rapports finis (ecarts +0,060 et +0,070, soit 0,130 et 260 points s ils etaient comptes), champ
# Gs porte par chaque tour et NaN
function New-NaTrackB { return ,@((New-RevG 1.56 2.07 ([double]::NaN)), (New-RevG 1.56 2.07 ([double]::NaN)), (New-RevG 1.56 2.07 ([double]::NaN))) }
function New-NaMs([int]$n, [string]$rule) { return @(1..$n | ForEach-Object { if ($rule -ceq 'a') { Get-TrackMetrics (New-NaTrackA) } else { Get-TrackMetrics (New-NaTrackB) } }) }
function Test-NaMetrics($m, [int]$score) {
    # Piste lisible a asymetrie non mesuree : Asym 0, rapports NaN, score attendu, etat SAIN
    return (-not $m.Bad -and $m.AsymNA -eq $true -and [double]$m.Asym -eq 0 -and [double]::IsNaN([double]$m.R3) -and [double]::IsNaN([double]$m.R4) -and [int]$m.Score -eq $score -and [int]$m.Level -eq 0)
}
function Get-NaRows([string[]]$labs) { return @(@($lvAl.Items) | Where-Object { $labs -ccontains [string]$_.Text }) }
function Get-NaLogCount([string]$like) { return @($script:RLog | Where-Object { $_ -like $like }).Count }

# NA1 : regle, sur des tours factices. Jitter 57 ns, aucune erreur, meme nombre de flux : score 57 quand l asymetrie
# n est pas mesuree ; mesuree (0,130) : 57 + 2 000 x 0,130 = 317
$naMa = Get-TrackMetrics (New-NaTrackA)
$naMa1 = Get-TrackMetrics @((New-Rev 57.0 ([double]::NaN) 2.01 0 0 2000.0), (New-Rev 57.0 1.51 2.01 0 0 2000.0), (New-Rev 57.0 1.51 2.01 0 0 2000.0))
$naMaI = Get-TrackMetrics @((New-Rev 57.0 1.51 ([double]::PositiveInfinity) 0 0 2000.0), (New-Rev 57.0 1.51 2.01 0 0 2000.0))
$naMb = Get-TrackMetrics (New-NaTrackB)
$naMbW = Get-TrackMetrics @((New-RevG 1.56 2.07 $null), (New-RevG 1.56 2.07 ([double]::NaN)))
$naMx = Get-TrackMetrics @((New-RevG 1.56 2.07 2.1), (New-RevG 1.56 2.07 ([double]::NaN)), (New-RevG 1.56 2.07 ([double]::NaN)))
$naMg = Get-TrackMetrics @((New-RevG 1.56 2.07 2.1), (New-RevG 1.56 2.07 2.1), (New-RevG 1.56 2.07 2.1))
$naM0 = Get-TrackMetrics (New-TrackX 0.06 0.07)
$naMp = Get-TrackMetrics (New-Track 1.511 2.025)
$naBad = Get-TrackMetrics @()
$na1a = ((Test-NaMetrics $naMa 57) -and [double]$naMa.J -eq 57 -and [double]$naMa.Cell -eq 2000 -and [double]::IsNaN([double]$naMa.Gs) -and (Test-NaMetrics $naMa1 57) -and (Test-NaMetrics $naMaI 57))
$na1b = ((Test-NaMetrics $naMb 57) -and [double]::IsNaN([double]$naMb.Gs) -and (Test-NaMetrics $naMbW 57))
$na1c = ($naMx.AsymNA -eq $false -and (Test-NearX $naMx.Asym 0.13) -and (Test-NearX $naMx.R3 1.56) -and (Test-NearX $naMx.R4 2.07) -and [int]$naMx.Score -eq 317 -and (Test-NearX $naMx.Gs 2.1) -and $naMg.AsymNA -eq $false -and [int]$naMg.Score -eq 317)
$na1d = ($naM0.ContainsKey('AsymNA') -and $naM0.AsymNA -eq $false -and (Test-NearX $naM0.Asym 0.13) -and [int]$naM0.Score -eq 317 -and $naMp.AsymNA -eq $false -and [int]$naMp.Score -eq 129 -and $naBad.Bad -and $naBad.ContainsKey('AsymNA') -and $naBad.AsymNA -eq $false)
Chk 'NA1' ($na1a -and $na1b -and $na1c -and $na1d) "tours sans champ Gs, rapport 4T/2T NaN dans chaque tour, 3T/2T NaN dans un seul, 4T/2T infini : non mesuree, Asym $($naMa.Asym), R3 $($naMa.R3), R4 $($naMa.R4), score $($naMa.Score), $($naMa1.Score) et $($naMaI.Score) (57), etat $($naMa.Level) ($na1a) ; rapports finis et gain structurel NaN dans chaque tour qui porte le champ : non mesuree, score $($naMb.Score) et $($naMbW.Score) (57 ; 317 si elle comptait) ($na1b) ; un tour au gain structurel fini sur trois, ou les trois : mesuree, asymetrie $([math]::Round([double]$naMx.Asym, 3)), score $($naMx.Score) et $($naMg.Score) (317) ($na1c) ; tours sans champ Gs aux rapports finis : mesuree comme avant, scores $($naM0.Score) et $($naMp.Score) (317 et 129) ; piste illisible : cle AsymNA presente et fausse ($na1d)"

# NA2 : score d une piste a asymetrie non mesuree. Get-TrackScore seule : jitter 50 ns, 1,3 erreur par tour, stabilite
# 2 : 50 + 5 x 1,3 + 2 = 58,5, que [math]::Round de .NET arrondit au pair : 58 ; 1,5 erreur par tour : 50 + 7,5 + 2 =
# 59,5, au pair aussi : 60 (les deux demi-points ecartent l arrondi vers le haut comme la troncature). Par
# Get-TrackMetrics : 1,5 erreur par tour, nombres de flux 40 000, 40 002 et 40 001 (stabilite 2) : 59,5 -> 60 ; 1,5,
# exact en binaire comme la somme de trois tours et son tiers, pour que le demi-point ne tienne pas a l arithmetique
# flottante de la moyenne des tours (Measure-Object). Temoin mesure : asymetrie 0,021, 1 erreur : 50 + 42 + 5 + 2 = 99 ;
# la meme declaree non mesuree : 57
$naSc = Get-TrackMetrics @((New-NaRevA 50.0 1.5 40000), (New-NaRevA 50.0 1.5 40002), (New-NaRevA 50.0 1.5 40001))
$naScD = Get-TrackScore @{ J = 50.0; Asym = 0.0; AsymNA = $true; Ooc = 1.3; Dr = 0.0; Stab = 2 }
$naScU = Get-TrackScore @{ J = 50.0; Asym = 0.0; AsymNA = $true; Ooc = 1.5; Dr = 0.0; Stab = 2 }
$naScN = Get-TrackScore @{ J = 50.0; Asym = [double]::NaN; Ooc = 1.3; Dr = 0.0; Stab = 2 }
$naScI = Get-TrackScore @{ J = 50.0; Asym = [double]::PositiveInfinity; Ooc = 1.3; Dr = 0.0; Stab = 2 }
$naScW = Get-TrackScore @{ J = 50.0; Asym = 0.021; Ooc = 1.0; Dr = 0.0; Stab = 2 }
$naScWn = Get-TrackScore @{ J = 50.0; Asym = 0.021; AsymNA = $true; Ooc = 1.0; Dr = 0.0; Stab = 2 }
$na2 = ((Test-NaMetrics $naSc 60) -and [double]$naSc.Stab -eq 2 -and [double]$naSc.Ooc -eq 1.5 -and [double]$naSc.J -eq 50 -and $naScD -eq 58 -and $naScU -eq 60 -and $naScN -eq 58 -and $naScI -eq 58 -and $naScW -eq 99 -and $naScWn -eq 57)
Chk 'NA2' $na2 "Get-TrackScore seule, jitter 50, stabilite 2, asymetrie non mesuree : 1,3 erreur par tour $naScD (58,5 arrondi au pair : 58), 1,5 erreur par tour $naScU (59,5 arrondi au pair : 60) ; par Get-TrackMetrics, 1,5 erreur par tour, stabilite $($naSc.Stab) : score $($naSc.Score) (60) ; asymetrie NaN ou infinie de metriques sans la cle : $naScN et $naScI (58, un nombre) ; temoin mesure a 0,021 : $naScW (99), declare non mesure : $naScWn (57)"

# NA3 : resume. 8 pistes positives (0,036), 2 de sens opposes (0,030), 4 non mesurees (2 par regle), 1 illisible :
# N 10, NA 4, Pos 8 (80 % des 10 mesurees, pas des 14 lisibles : signe commun), mediane 0,036, part du score moyen
# 2 000 x (8 x 0,036 + 2 x 0,030) / 14 pistes lisibles = 696 / 14 = 49,7 -> 50 (70 si elle etait rapportee aux 10)
$naL1 = @(New-Ms 8 1.511 2.025) + @(New-Ms 2 1.480 2.010) + @(New-NaMs 2 'a') + @(New-NaMs 2 'b') + @((Get-TrackMetrics @()))
$naE3 = ''; $naS1 = $null
try { $naS1 = Get-AsymSummary $naL1 } catch { $naE3 = "$($_.Exception.Message)" }
$naT1 = Get-AsymSummaryText $naS1
$na3a = (-not $naE3 -and $naS1 -and $naS1.N -eq 10 -and $naS1.NA -eq 4 -and $naS1.Pos -eq 8 -and $naS1.Neg -eq 0 -and (Test-NearX $naS1.Med 0.036) -and $naS1.Points -eq 50 -and $naS1.Kind -ceq '+' -and $naT1 -ceq ($kPos -f '8', '10', '0,036', '50'))
# Aucune piste mesuree (3 non mesurees, 1 illisible) : N 0, NA 3, resume vide, phrases vides
$naS2 = Get-AsymSummary (@(New-NaMs 2 'a') + @(New-NaMs 1 'b') + @((Get-TrackMetrics @())))
$na3b = ($naS2.N -eq 0 -and $naS2.NA -eq 3 -and $naS2.Pos -eq 0 -and $naS2.Neg -eq 0 -and $naS2.Points -eq 0 -and $naS2.Kind -ceq '' -and [double]$naS2.Med -eq 0 -and [int]$naS2.NExp -eq 0 -and [string]$naS2.Judge -ceq '' -and
         (Get-AsymSummaryText $naS2) -ceq '' -and (Get-AsymSummaryText $naS2 -Always) -ceq '' -and (Get-AsymSummaryText $naS2 -For $naFor) -ceq '' -and (Get-AsymExpLine $naS2 $naFor) -ceq '')
# Metriques construites ailleurs, sans la cle AsymNA, a l asymetrie NaN ou infinie : non mesurees, aucune exception.
# 3 pistes positives et ces deux-la : part du score 2 000 x 3 x 0,036 / 5 = 43,2 -> 43
$naD1 = @{ Bad = $false; Asym = [double]::NaN; R3 = 1.5; R4 = [double]::NaN }; $naD2 = @{ Bad = $false; Asym = [double]::PositiveInfinity; R3 = 1.5; R4 = 2.0 }
$naE3c = ''; $naS3 = $null
try { $naS3 = Get-AsymSummary (@(New-Ms 3 1.511 2.025) + @($naD1, $naD2)) } catch { $naE3c = "$($_.Exception.Message)" }
$na3c = (-not $naE3c -and $naS3 -and $naS3.N -eq 3 -and $naS3.NA -eq 2 -and $naS3.Pos -eq 3 -and $naS3.Points -eq 43 -and $naS3.Kind -ceq '+' -and (Test-AsymNA $naD1) -and (Test-AsymNA $naD2) -and (Test-AsymNA $naMa) -and (Test-AsymNA $naMb) -and
         -not (Test-AsymNA $null) -and -not (Test-AsymNA $naBad) -and -not (Test-AsymNA $naMp) -and -not (Test-AsymNA $naMx))
$na3d = ((Get-AsymSummary @()).NA -eq 0 -and (Get-AsymSummary (New-Ms 4 1.511 2.025)).NA -eq 0 -and (Get-AsymSummary (New-Ms 4 1.511 2.025)).N -eq 4)
Chk 'NA3' ($na3a -and $na3b -and $na3c -and $na3d) "8 positives, 2 de sens opposes, 4 non mesurees, 1 illisible : N $($naS1.N), NA $($naS1.NA), Pos $($naS1.Pos), mediane $([math]::Round([double]$naS1.Med, 3)), part du score $($naS1.Points) (50), signe « $($naS1.Kind) »$(if ($naE3) { ' ; erreur : ' + $naE3 }) ($na3a) ; aucune piste mesuree : N $($naS2.N), NA $($naS2.NA), phrases vides avec et sans -Always ($na3b) ; asymetrie NaN ou infinie sans la cle AsymNA : N $($naS3.N), NA $($naS3.NA), part $($naS3.Points) (43)$(if ($naE3c) { ' ; erreur : ' + $naE3c }) ($na3c) ; sans piste non mesuree : NA 0 ($na3d)"

# NA4 : asymetrie attendue (ecriture pour un lecteur cible). Rien n est pose sur une piste non mesuree, son score reste
# 57. Resume de 6 pistes a asymetrie attendue (ecarts +0,016 et +0,018, exces 30 ns, gain 2 : attendue 0,030, mesuree
# 0,034, ecart +0,004 soit 4 ns) et de 2 pistes non mesurees : NExp 6 ; part de l ecart 2 000 x 6 x 0,004 / 8 = 6 ;
# part de l asymetrie mesuree 2 000 x 6 x 0,034 / 8 = 51 (8 et 68 si elles etaient rapportees aux 6)
$naE1 = Get-TrackMetrics (New-NaTrackA); Set-TrackAsymExpected $naE1 30 2.0
$naE2 = Get-TrackMetrics (New-NaTrackB); Set-TrackAsymExpected $naE2 30 2.0
$na4a = (@($naE1, $naE2 | Where-Object { $_.ContainsKey('AsymExp') -or $_.ContainsKey('AsymDev') -or $_.ContainsKey('AsymGap') -or $_.ContainsKey('AsymGain') -or [int]$_.Score -ne 57 }).Count -eq 0)
$naSx = Get-AsymSummary (@(New-MsX 6 0.016 0.018 30) + @($naE1, $naE2))
$naTx = Get-AsymSummaryText $naSx -For $naFor
$na4b = ($naSx.N -eq 6 -and $naSx.NA -eq 2 -and $naSx.NExp -eq 6 -and $naSx.In -eq 6 -and (Test-NearX $naSx.ExpMed 0.030) -and (Test-NearX $naSx.MeasMed 0.034) -and (Test-NearX $naSx.GapMed 0.004) -and [math]::Abs([double]$naSx.GapNs - 4.0) -lt 1e-6 -and
         $naSx.DevPoints -eq 6 -and $naSx.Points -eq 51 -and $naSx.Judge -ceq 'ok' -and $naTx -ceq (($kOk -f 'BETA', '+0,030', '+0,034', 'ALPHA') + ' ' + ($kTail -f '6', '51', 'BETA', 'ALPHA')))
# Colonnes « Attendue » et « Ecart » : « - » ; mesure jugee pour le lecteur cible (exces 60 ns, gain 2 : attendue 0,060
# sur la piste mesuree) : une piste sur trois la porte
$naRowE = Add-AlExpCells (New-AlignRow '0.0' $naE1 '' '-' -1) $naE1
$naPlan = @{ On = $true; Tgt = 'BETA'; Src = 'ALPHA'; Excess = @{ 0 = @(60); 1 = @(60) }; Gain = @{ 0 = 2.0; 1 = 2.0 } }
$naTk = @{ '0.0' = (Get-TrackMetrics (New-TrackX 0.016 0.018)); '1.0' = (Get-TrackMetrics (New-NaTrackA)); '2.1' = (Get-TrackMetrics (New-NaTrackB)) }
$naNx = Set-TargetMeasureExpected $naPlan $naTk
$na4c = ($naRowE.SubItems.Count -eq 14 -and (@(8, 10, 11 | ForEach-Object { [string]$naRowE.SubItems[$_].Text }) -join ' ') -ceq '- - -' -and $naNx -eq 1 -and (Test-NearX $naTk['0.0'].AsymExp 0.06) -and
         -not $naTk['1.0'].ContainsKey('AsymExp') -and -not $naTk['1.0'].ContainsKey('AsymHead') -and -not $naTk['2.1'].ContainsKey('AsymExp') -and [int]$naTk['1.0'].Score -eq 57 -and [int]$naTk['2.1'].Score -eq 57)
# Metriques construites ailleurs, a l asymetrie NaN ou infinie et sans la cle AsymNA (cas NA3), melees a des pistes a
# asymetrie attendue : hors de la part de l ecart comme de celle de l asymetrie mesuree, aucune exception. Six pistes a
# +0,004 de l attendue et ces deux-la : part de l ecart 2 000 x 6 x 0,004 / 8 = 6, part de la mesuree 2 000 x 6 x 0,034
# / 8 = 51 ; comptees dans la somme de l ecart, leur asymetrie NaN la rendrait NaN (exception a sa conversion en entier)
$naE4d = ''; $naSd = $null
try { $naSd = Get-AsymSummary (@(New-MsX 6 0.016 0.018 30) + @($naD1, $naD2)) } catch { $naE4d = "$($_.Exception.Message)" }
$na4d = (-not $naE4d -and $naSd -and $naSd.N -eq 6 -and $naSd.NA -eq 2 -and $naSd.NExp -eq 6 -and $naSd.In -eq 6 -and $naSd.DevPoints -eq 6 -and $naSd.Points -eq 51 -and $naSd.Judge -ceq 'ok' -and (Test-NearX $naSd.GapMed 0.004))
Chk 'NA4' ($na4a -and $na4b -and $na4c -and $na4d) "Set-TrackAsymExpected sur une piste non mesuree : ni attendue ni ecart, score 57 ($na4a) ; 6 pistes a asymetrie attendue et 2 non mesurees : NExp $($naSx.NExp), ecart median $([math]::Round([double]$naSx.GapMed, 4)), part de l ecart $($naSx.DevPoints) (6), de la mesuree $($naSx.Points) (51), jugement « $($naSx.Judge) » ($na4b) ; cases « Attendue » et « Écart » « - », mesure jugee pour le lecteur cible : $naNx piste sur 3 porte l attendue ($na4c) ; 6 pistes a asymetrie attendue et 2 metriques a l asymetrie non finie sans la cle AsymNA : NExp $(if ($naSd) { $naSd.NExp }), NA $(if ($naSd) { $naSd.NA }), part de l ecart $(if ($naSd) { $naSd.DevPoints }) (6), de la mesuree $(if ($naSd) { $naSd.Points }) (51)$(if ($naE4d) { ' ; erreur : ' + $naE4d }) ($na4d)"

# NA5 : case « Asym. », ligne du tableau, export. Case « - », fond et couleur de texte par defaut de la liste (ceux de la
# case « Cellule », jamais coloree) ; score 57 en classe verte, etat SAIN ; temoin mesure a 0,130 : case rouge, score 317
$naRowA = New-AlignRow '0.1' $naMa '' '-' -1; $naRowB = New-AlignRow '1.0' $naMb '' '-' -1; $naRowM = New-AlignRow '1.1' $naM0 '' '-' -1
$naRowP = New-AlignRow '1.0' $naMb ', protégée (IPF)' '-' -1 -Prot
$na5a = ((Format-AsymCell $naMa) -ceq '-' -and (Format-AsymCell $naMb) -ceq '-' -and (Format-AsymCell $naD1) -ceq '-' -and (Get-AsymSign $naMa) -eq 0 -and (Get-AsymSign $naMb) -eq 0 -and (Format-AsymCell $naMx) -ceq '+0,130' -and (Format-AsymCell $naM0) -ceq '+0,130' -and
         (Get-AsymSign @{ Bad = $false; AsymNA = $true; R3 = 1.56; R4 = 2.07 }) -eq 0 -and (Get-AsymSign @{ Bad = $false; AsymNA = $false; R3 = 1.56; R4 = 2.07 }) -eq 1)   # signe : la cle AsymNA seule suffit (metriques aux rapports finis)
$na5b = ([string]$naRowA.SubItems[8].Text -ceq '-' -and [string]$naRowB.SubItems[8].Text -ceq '-' -and (Test-SameCell $naRowA.SubItems[8] $naRowA.SubItems[9]) -and (Test-SameCell $naRowB.SubItems[8] $naRowB.SubItems[9]) -and -not (Test-CellLevel $naRowB.SubItems[8] 3) -and
         [string]$naRowM.SubItems[8].Text -ceq '+0,130' -and (Test-CellLevel $naRowM.SubItems[8] 3) -and (Test-SameCell $naRowM.SubItems[9] $naRowA.SubItems[9]) -and
         [string]$naRowA.SubItems[1].Text -ceq 'SAIN' -and [string]$naRowA.Tag.State -ceq 'h0' -and [string]$naRowA.SubItems[6].Text -ceq '57' -and (Test-CellLevel $naRowA.SubItems[6] 0) -and [string]$naRowA.Tag.Score -ceq 'q0' -and
         [string]$naRowM.SubItems[6].Text -ceq '317' -and (Test-CellLevel $naRowM.SubItems[6] 2) -and [string]$naRowP.SubItems[8].Text -ceq '-' -and (Test-SameCell $naRowP.SubItems[8] $naRowP.SubItems[9]) -and [string]$naRowP.Tag.State -ceq 'hq')
# Export : « - » dans « Asym. », « Ecart 3T » et « Ecart 4T », autres colonnes a leur valeur ; en-tete « Asymetrie » sur
# la seule piste mesuree, part du score 2 000 x 0,036 / 3 pistes lisibles = 24 ; tableau sans piste mesuree : « - »
Reset-State; Set-ResultView
[void]$lvAl.Items.Add((New-AlignRow '0.0' $naMp '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '0.1' $naMa '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '1.0' $naMb '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '1.1' $naBad '' '-' -1))
$naX = Get-AlignTableExport; $naHm = Get-HeadMap $naX
$lvAl.Items.Clear(); [void]$lvAl.Items.Add((New-AlignRow '0.1' $naMa '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '1.0' $naMb '' '-' -1))
$naHm2 = Get-HeadMap (Get-AlignTableExport)
$lvAl.Items.Clear()
$na5c = ((@($naX.Rows[1]) -join ';') -ceq '0.1;SAIN;0,0;0,0;0;57;57;-;-;-;-;2000;;' -and (@($naX.Rows[2]) -join ';') -ceq '1.0;SAIN;0,0;0,0;0;57;57;-;-;-;-;2000;;' -and (@($naX.Rows[0][8], $naX.Rows[0][9], $naX.Rows[0][10]) -join ';') -ceq '0,036;+0,011;+0,025' -and
         (@($naX.Rows[3]) -join ';') -ceq '1.1;ILLISIBLE;-;-;-;-;-;-;-;-;-;-;;' -and @($naX.Cols).Count -eq 14 -and $naHm['Asymétrie'] -ceq ($kPos -f '1', '1', '0,036', '24') -and $naHm['Pistes'] -ceq '4' -and $naHm2['Asymétrie'] -ceq '-')
# AD1 (12.15 rc3) : asymetrie attendue et ecart de tous les intervalles ensemble : cases « Attendue » et « Écart » avant
# « Tous ns » et « 1/1000 ns », sur une piste jugee, une protegee (deux dernieres vides) et une illisible ; export de meme.
# Metriques sans la mesure (tours factices) : cases vides, etat et score inchanges
Reset-State; Set-ResultView
$adM = Get-TrackMetrics (New-Track 1.511 2.025); $adM0 = Get-TrackMetrics (New-Track 1.511 2.025)
$ad0 = ([double]::IsNaN([double]$adM0.AllRms) -and [double]::IsNaN([double]$adM0.AllP999) -and ((Get-AllDevCells $adM0 $false) -join '/') -ceq '/')
foreach ($m in $adM, $adM0) { $m.AsymExp = 0.06; $m.AsymGap = -0.024 }
$adM.AllRms = 71.24; $adM.AllP999 = 243.6
$adR = @((Add-AlExpCells (New-AlignRow '0.0' $adM '' '-' -1) $adM), (Add-AlExpCells (New-AlignRow '0.1' $adM '' '-' -1 -Prot) $adM), (Add-AlExpCells (New-AlignRow '1.0' $naBad '' '-' -1) $naBad), (Add-AlExpCells (New-AlignRow '1.1' $adM0 '' '-' -1) $adM0))
foreach ($it in $adR) { [void]$lvAl.Items.Add($it) }
$adT = (@($adR | ForEach-Object { $i = $_; "$($i.SubItems.Count):" + ((10..13 | ForEach-Object { [string]$i.SubItems[$_].Text }) -join '/') }) -join ' ')
$adX = (@((Get-AlignTableExport).Rows | ForEach-Object { @($_)[12..15] -join '/' }) -join ' '); $lvAl.Items.Clear()
$ad1 = ($ad0 -and $adT -ceq '14:+0,060/-0,024/71/244 14:+0,060/-0,024// 14:-/-// 14:+0,060/-0,024//' -and $adX -ceq '+0,060/-0,024/71,2/244 +0,060/-0,024// -/-// +0,060/-0,024//' -and
        ((0..9 | ForEach-Object { [string]$adR[0].SubItems[$_].Text }) -join '|').Substring(3) -ceq ((0..9 | ForEach-Object { [string]$adR[3].SubItems[$_].Text }) -join '|').Substring(3) -and $adR[0].Tag.State -ceq $adR[3].Tag.State -and $adR[0].Tag.Score -ceq $adR[3].Tag.Score)
Chk 'AD1' $ad1 "cases 10 a 13 : $adT ; export : $adX ; tours sans la mesure : cases vides ($ad0)"
Chk 'NA5' ($na5a -and $na5b -and $na5c) "case « $(Format-AsymCell $naMa) », signe $(Get-AsymSign $naMa) ; temoin mesure « $(Format-AsymCell $naM0) » ($na5a) ; ligne du tableau : case sans couleur de niveau, score « $($naRowA.SubItems[6].Text) » vert, etat « $($naRowA.SubItems[1].Text) » ; temoin : case rouge, score « $($naRowM.SubItems[6].Text) » ; piste protegee : case « - » ($na5b) ; export : $(@($naX.Rows[1]) -join ';') ; en-tete : $(Get-Short $naHm['Asymétrie'] 60) ; sans piste mesuree : « $($naHm2['Asymétrie']) » ($na5c)"

# NA6 : vraie Invoke-AlignAnalysis. Dix pistes : huit mesurees (0,036 : score 57 + 72 = 129) et deux non mesurees, 1.1
# (regle a) et 3.0 (regle b), score 57. Score moyen (8 x 129 + 2 x 57) / 10 = 114,6 -> 115 ; pire piste 129 ; part de
# l asymetrie 2 000 x 8 x 0,036 / 10 = 57,6 -> 58. Avant la rc2, la piste 1.1 levait une exception (aucun resultat) et
# la piste 3.0, a 317, etait la pire
function New-NaTracks { $t = Get-TrackSet 10 1.511 2.025; $t[3] = New-NaTrackA; $t[6] = New-NaTrackB; return $t }
$chkAlTarget = [pscustomobject]@{ Checked = $false }; $chkAlGuide = [pscustomobject]@{ Checked = $false }
Reset-State; $script:LastTargetWrites = $null
$script:FakeScp[$script:AlignTmp] = New-NaTracks
$naE6 = ''
try { $null = Invoke-AlignAnalysis } catch { $naE6 = "$($_.Exception.Message)" }
$naR6 = $script:LastRes; $naLog6 = @($script:RLog); $naLine6 = ($naKM -f '2', '1.1, 3.0'); $naExp6 = ($kPos -f '8', '8', '0,036', '58')
$naI6 = [array]::IndexOf($naLog6, $naLine6); $naISc = -1; $naIH = -1
for ($i = 0; $i -lt $naLog6.Count; $i++) { if ($naLog6[$i].StartsWith('Mesure : score ')) { $naISc = $i }; if ($naLog6[$i].StartsWith('Mesure : SUPPORT SAIN')) { $naIH = $i } }
$naRw6 = @(Get-NaRows @('1.1', '3.0'))
$naOt6 = @(@($lvAl.Items) | Where-Object { @('1.1', '3.0') -cnotcontains [string]$_.Text } | ForEach-Object { [string]$_.SubItems[8].Text } | Sort-Object -Unique)
$na6a = (-not $naE6 -and $naR6 -and $naR6.Count -eq 10 -and $naR6.Bad -eq 0 -and $naR6.Health -eq 0 -and $naR6.Avg -eq 115 -and $naR6.Score -eq 129 -and @('1.1', '3.0') -cnotcontains [string]$naR6.Worst -and [string]$naR6.AsymText -ceq $naExp6 -and
         [int]$script:AlignLast['1.1'].Score -eq 57 -and [int]$script:AlignLast['3.0'].Score -eq 57 -and [double]$script:AlignLast['1.1'].Asym -eq 0 -and [double]$script:AlignLast['3.0'].Asym -eq 0 -and [int]$script:AlignLast['0.0'].Score -eq 129)
$na6b = (@($naLog6 | Where-Object { $_ -ceq $naLine6 }).Count -eq 1 -and (Get-NaLogCount '*asymétrie non mesurée*') -eq 1 -and $naIH -ge 0 -and $naI6 -gt $naIH -and $naISc -gt $naI6 -and $naLog6[$naISc + 1] -ceq "Mesure : $naExp6")
$na6c = ($naRw6.Count -eq 2 -and @($naRw6 | Where-Object { [string]$_.SubItems[8].Text -cne '-' -or -not (Test-SameCell $_.SubItems[8] $_.SubItems[9]) -or [string]$_.SubItems[6].Text -cne '57' -or [string]$_.SubItems[1].Text -cne 'SAIN' }).Count -eq 0 -and ($naOt6 -join ' ') -ceq '+0,036')
# Mesure continue : ligne a la premiere passe seulement, resultat et cases gardes a la deuxieme
Reset-State; $script:AlignLoop = $true; $script:QualView.Pass = 1
$script:FakeScp[$script:AlignTmp] = New-NaTracks
$null = Invoke-AlignAnalysis; $naP1 = @($script:RLog | Where-Object { $_ -ceq $naLine6 }).Count
$script:RLog.Clear(); $script:QualView.Pass = 2
$null = Invoke-AlignAnalysis; $naP2 = Get-NaLogCount '*asymétrie non mesurée*'; $naR6p = $script:LastRes
$naRw6p = @(Get-NaRows @('1.1', '3.0') | Where-Object { [string]$_.SubItems[8].Text -ceq '-' })
$script:AlignLoop = $false
$na6d = ($naP1 -eq 1 -and $naP2 -eq 0 -and $naR6p.Avg -eq 115 -and [string]$naR6p.AsymText -ceq $naExp6 -and $naRw6p.Count -eq 2)
# Toutes les pistes non mesurees (disquette de pistes de remplissage) : resultat affiche, score 57, aucune phrase
# d asymetrie, les quatre pistes citees
Reset-State
$script:FakeScp[$script:AlignTmp] = @{ 0 = (New-NaTrackA); 1 = (New-NaTrackA); 2 = (New-NaTrackB); 3 = (New-NaTrackA) }
$naE6z = ''
try { $null = Invoke-AlignAnalysis } catch { $naE6z = "$($_.Exception.Message)" }
$naR6z = $script:LastRes
$na6e = (-not $naE6z -and $naR6z -and $naR6z.Count -eq 4 -and $naR6z.Avg -eq 57 -and $naR6z.Score -eq 57 -and $naR6z.Health -eq 0 -and [string]$naR6z.AsymText -ceq '' -and @(Get-AsymLines).Count -eq 0 -and
         @($script:RLog) -ccontains ($naKM -f '4', '0.0, 0.1, 1.0, 1.1') -and @(@($lvAl.Items) | Where-Object { [string]$_.SubItems[8].Text -cne '-' }).Count -eq 0)
# Mesure jugee pour le lecteur cible (plan du bouchon de M3 : exces 60 ns, gain 2 ; pistes de X7, cellule 2 000 ns) :
# attendue sur les huit pistes mesurees (scores 109 et 89, cas M3), rien sur les deux autres (57, cases « - ») ; score
# moyen (4 x 109 + 4 x 89 + 2 x 57) / 10 = 90,6 -> 91
Reset-State; $script:M3Calls = 0
$chkAlTarget.Checked = $true
$script:M3Plan = @{ On = $true; Why = ''; Tgt = 'BETA'; Src = '0'; Excess = @{ 0 = @(60); 1 = @(60) }; Gain = @{ 0 = 2.0; 1 = 2.0 }; Text = 'Mesure jugée pour une lecture par le lecteur cible BETA : (texte du plan).' }
$naTrT = @{}; foreach ($c in 0..4) { $naTrT[2 * $c] = New-TrackX 0.016 0.018; $naTrT[2 * $c + 1] = New-TrackX 0.021 0.023 }
$naTrT[3] = New-NaTrackA; $naTrT[6] = New-NaTrackB
$script:FakeScp[$script:AlignTmp] = $naTrT
$naE6t = ''
try { $null = Invoke-AlignAnalysis } catch { $naE6t = "$($_.Exception.Message)" }
$naR6t = $script:LastRes; $naRw6t = @(Get-NaRows @('1.1', '3.0'))
$chkAlTarget.Checked = $false
$na6f = (-not $naE6t -and $naR6t -and $lvAl.Columns.Count -eq 14 -and $naRw6t.Count -eq 2 -and @($naRw6t | Where-Object { $_.SubItems.Count -ne 14 -or [string]$_.SubItems[8].Text -cne '-' -or [string]$_.SubItems[10].Text -cne '-' -or [string]$_.SubItems[11].Text -cne '-' }).Count -eq 0 -and
         @(@($lvAl.Items) | Where-Object { $null -ne $_.Tag.M.AsymExp }).Count -eq 8 -and [int]$script:AlignLast['0.0'].Score -eq 109 -and [int]$script:AlignLast['0.1'].Score -eq 89 -and [int]$script:AlignLast['1.1'].Score -eq 57 -and [int]$script:AlignLast['3.0'].Score -eq 57 -and
         $naR6t.Avg -eq 91 -and $naR6t.AsymFor -and [string]$naR6t.AsymFor.Target -ceq 'BETA' -and @($script:RLog) -ccontains $naLine6)
Chk 'NA6' ($na6a -and $na6b -and $na6c -and $na6d -and $na6e -and $na6f) "vraie mesure de 8 pistes mesurees et de 2 non mesurees : resultat affiche, score moyen $($naR6.Avg) (115), pire piste $($naR6.Worst) a $($naR6.Score) (129), pistes 1.1 et 3.0 a 57$(if ($naE6) { ' ; erreur : ' + $naE6 }) ($na6a) ; une ligne au journal, apres l etat du support et avant le score : « $(Get-Short $naLine6 60) » ($na6b) ; cases « - » sans couleur, les autres « $($naOt6 -join ' ') » ($na6c) ; mesure continue : $naP1 ligne a la passe 1, $naP2 a la passe 2 ($na6d) ; toutes les pistes non mesurees : score $($naR6z.Score), aucune phrase d asymetrie$(if ($naE6z) { ' ; erreur : ' + $naE6z }) ($na6e) ; mesure jugee pour le lecteur cible : attendue sur 8 pistes, score moyen $($naR6t.Avg) (91)$(if ($naE6t) { ' ; erreur : ' + $naE6t }) ($na6f)"

# NA7 : vraie Show-WriteCheckTable. Pistes de X5 (tete 0 : 0,034, score 125 ; tete 1 : 0,044, score 145), 1.1 (regle a)
# et 3.0 (regle b) non mesurees (57), 5.0 absente. Score moyen (4 x 125 + 4 x 145 + 2 x 57) / 10 = 119,4 -> 119 ; mediane
# (0,034 + 0,044) / 2 = 0,039 ; part de l asymetrie 2 000 x (4 x 0,034 + 4 x 0,044) / 10 = 62,4 -> 62
function New-NaState {
    $st = @{}
    foreach ($c in 0..4) { $st["$c.0"] = Get-TrackMetrics (New-TrackX 0.016 0.018); $st["$c.1"] = Get-TrackMetrics (New-TrackX 0.021 0.023) }
    $st['1.1'] = Get-TrackMetrics (New-NaTrackA); $st['3.0'] = Get-TrackMetrics (New-NaTrackB)
    $mm = Get-TrackMetrics @(); $mm.Missing = $true; $st['5.0'] = $mm
    return $st
}
function New-NaRep($excess, $prot = $null) {
    $r = @{ State = (New-NaState); Rewrites = @{}; Retries = @{}; Ignore = $null; SrcWeak = $null; Target = 'BETA'; TargetSrc = 'ALPHA' }
    if ($excess) { $r.AsymExcess = $excess; $r.AsymGain = @{ 0 = 2.0; 1 = 2.0 } }
    if ($prot) { $r.IpfProt = $prot }
    return $r
}
Reset-State
$naE7 = ''
try { $null = Show-WriteCheckTable (New-NaRep $null) } catch { $naE7 = "$($_.Exception.Message)" }
$naR7 = $script:LastRes; $naLog7 = @($script:RLog); $naLine7 = ($naKC -f '2', '1.1, 3.0'); $naExp7 = ($kPos -f '8', '8', '0,039', '62')
$naCells7 = @(Get-CellsX)
$naWant7 = @(foreach ($c in 0..4) { if ($c -eq 3) { '3.0=-/57/-1' } else { "$c.0=+0,034/125/1" }; if ($c -eq 1) { '1.1=-/57/-1' } else { "$c.1=+0,044/145/1" } }) + @('5.0=-/-/-1')
$naI7 = [array]::IndexOf($naLog7, $naLine7)
$na7a = (-not $naE7 -and $naR7 -and $naR7.Count -eq 10 -and $naR7.Bad -eq 1 -and $naR7.Avg -eq 119 -and $naR7.Score -eq 145 -and [string]$naR7.AsymText -ceq $naExp7 -and ($naCells7 -join ' ') -ceq ($naWant7 -join ' ') -and
         @($naLog7 | Where-Object { $_ -ceq $naLine7 }).Count -eq 1 -and $naI7 -ge 0 -and $naLog7[$naI7 + 1] -ceq "Contrôle après écriture : $naExp7" -and [int]$script:AlignLast['1.1'].Score -eq 57 -and [double]$script:AlignLast['3.0'].Asym -eq 0)
# Controle d une ecriture pour le lecteur cible BETA relue par ALPHA (exces 30 ns tete 0, 40 ns tete 1, gain 2 : cas
# X5) : huit pistes a +0,004 de l attendue (score 65), rien sur les deux non mesurees (57, « - » dans les cinq colonnes
# de l asymetrie). Score moyen (8 x 65 + 2 x 57) / 10 = 63,4 -> 63 ; part de l ecart 2 000 x 8 x 0,004 / 10 = 6,4 -> 6
Reset-State
$naE7t = ''
try { $null = Show-WriteCheckTable (New-NaRep @{ 0 = [int[]]@(30); 1 = [int[]]@(40) }) } catch { $naE7t = "$($_.Exception.Message)" }
$naR7t = $script:LastRes; $naExp7t = ($kOk -f 'BETA', '+0,035', '+0,039', 'ALPHA') + ' ' + ($kTail -f '6', '62', 'BETA', 'ALPHA')
$naRw7t = @(Get-NaRows @('1.1', '3.0')); $naN7t = @($script:RLog | Where-Object { $_ -ceq $naLine7 }).Count
$na7b = (-not $naE7t -and $naR7t -and $naR7t.Avg -eq 63 -and $naR7t.Count -eq 10 -and [string]$naR7t.AsymText -ceq $naExp7t -and [string]$naR7t.AsymJudge -ceq 'ok' -and $naN7t -eq 1 -and $naRw7t.Count -eq 2 -and
         @($naRw7t | Where-Object { $_.SubItems.Count -ne 14 -or [string]$_.SubItems[8].Text -cne '-' -or [string]$_.SubItems[10].Text -cne '-' -or [string]$_.SubItems[11].Text -cne '-' -or [string]$_.SubItems[6].Text -cne '57' }).Count -eq 0)
Set-CheckViewX $naR7t
$naX7 = Get-AlignTableExport; $naX11 = Get-RowX $naX7 '1.1'; $naX30 = Get-RowX $naX7 '3.0'; $naX00 = Get-RowX $naX7 '0.0'
$na7c = (@($naX7.Cols).Count -eq 16 -and (@($naX11) -join ';') -ceq '1.1;SAIN;0,0;0,0;0;57;57;-;-;-;-;2000;-;-;;' -and (@($naX30) -join ';') -ceq '3.0;SAIN;0,0;0,0;0;57;57;-;-;-;-;2000;-;-;;' -and
         (@($naX00[6], $naX00[8], $naX00[9], $naX00[10], $naX00[11], $naX00[12], $naX00[13]) -join ' ') -ceq '65 0,034 +0,016 +0,018 2000 +0,030 +0,004' -and (Get-HeadMap $naX7)['Asymétrie'] -ceq $naExp7t)
# Piste non mesuree et protegee contre la copie (image IPF) : « NON JUGÉE », case « - », toujours citee
Reset-State
$null = Show-WriteCheckTable (New-NaRep $null @{ '1.1' = $true })
$naRwP = @(Get-NaRows @('1.1'))
$na7d = (@($script:RLog | Where-Object { $_ -ceq $naLine7 }).Count -eq 1 -and $naRwP.Count -eq 1 -and [string]$naRwP[0].SubItems[1].Text -ceq 'NON JUGÉE, protégée (IPF)' -and [string]$naRwP[0].SubItems[8].Text -ceq '-' -and [string]$naRwP[0].Tag.State -ceq 'hq')
# Temoins : controle et mesure sans piste non mesuree : aucune ligne
Reset-State
$null = Show-WriteCheckTable (New-CheckRepX $null); $naW1 = Get-NaLogCount '*asymétrie non mesurée*'
Reset-State
$script:FakeScp[$script:AlignTmp] = Get-TrackSet 10 1.511 2.025
$null = Invoke-AlignAnalysis; $naW2 = Get-NaLogCount '*asymétrie non mesurée*'
$na7e = ($naW1 -eq 0 -and $naW2 -eq 0)
# Avis du bilan pour le lecteur cible (vraie Get-TargetAsymWarn, 170 ; facteur d une tete non mesure sur la disquette) :
# aucune piste mesuree, donc resume sans NExp ni Judge : aucun avis, aucune exception ; temoin : quatre pistes a -0,025
# de l attendue (ecarts +0,005 et +0,005, exces 35 ns : attendue 0,035), eloignees : avis
$naKeepP = $script:TargetWritePending
$script:TargetWritePending = @{ H = @{ '0' = @{ KSrc = 'courbe' } } }
$naStZ = @{ '0.0' = (Get-TrackMetrics (New-NaTrackA)); '1.0' = (Get-TrackMetrics (New-NaTrackB)) }
$naStW = @{}; $naIx = 0; foreach ($naMw in @(New-MsX 4 0.005 0.005 35)) { $naStW["$naIx.0"] = $naMw; $naIx++ }
$naE7w = ''; $naWz = $null; $naWw = $null
try {
    $naWz = Get-TargetAsymWarn @{ State = $naStZ; Target = 'BETA'; TargetSrc = 'ALPHA'; AsymExcess = @{ 0 = [int[]]@(30) } }
    $naWw = Get-TargetAsymWarn @{ State = $naStW; Target = 'BETA'; TargetSrc = 'ALPHA'; AsymExcess = @{ 0 = [int[]]@(35) } }
} catch { $naE7w = "$($_.Exception.Message)" }
$script:TargetWritePending = $naKeepP
$na7f = (-not $naE7w -and $naWz -and -not $naWz.Warn -and [string]$naWz.Text -ceq '' -and $naWw -and [bool]$naWw.Warn -and ([string]$naWw.Text).Contains('BETA'))
Chk 'NA7' ($na7a -and $na7b -and $na7c -and $na7d -and $na7e -and $na7f) "vrai controle de 8 pistes mesurees, 2 non mesurees et 1 absente : score moyen $($naR7.Avg) (119), pire piste $($naR7.Score) (145), une ligne au journal juste avant la phrase du resume$(if ($naE7) { ' ; erreur : ' + $naE7 }) ($na7a) ; ecriture pour un lecteur cible : score moyen $($naR7t.Avg) (63), jugement « $($naR7t.AsymJudge) », « - » dans « Asym. », « Attendue » et « Écart »$(if ($naE7t) { ' ; erreur : ' + $naE7t }) ($na7b) ; export : $(@($naX11) -join ';') ($na7c) ; piste protegee non mesuree : citee, « $(if ($naRwP.Count) { $naRwP[0].SubItems[1].Text }) » ($na7d) ; temoins sans piste non mesuree : $naW1 et $naW2 ligne ($na7e) ; avis pour le lecteur cible sans piste mesuree : $(if ($naWz) { [bool]$naWz.Warn }), temoin eloigne de l attendu : $(if ($naWw) { [bool]$naWw.Warn })$(if ($naE7w) { ' ; erreur : ' + $naE7w }) ($na7f)"

# ---------------------------------------------------------------- PM : table par motif
"--- PM : asymetrie des pistes ecrites avec la table par motif (12.15 rc3)"
# 30 pistes (cylindres 0 a 14), exces 30 ns et gain 2 par tete : attendue 0,030. Pistes directes : 0,034, a 0,004 de l attendue
# (score 65). Pistes du flux prepare : 0,120 (score 297 si elle comptait), jamais jugees : score 57, case sans couleur
$pmKN = "L'asymétrie des {0} piste(s) écrite(s) avec la table par motif n'est pas jugée : la table la modifie exprès."; $pmEN = 'The asymmetry of the {0} track(s) written with the pattern table is not assessed: the table changes it on purpose.'
function New-PmRep($flux, [double]$d3 = 0.016, [double]$d4 = 0.018, [bool]$excess = $true) {
    # $flux : cles du flux prepare ; $null : ecriture sans table (pas de champ Pat)
    $st = @{}; foreach ($c in 0..14) { foreach ($h in 0, 1) { $k = "$c.$h"; $st[$k] = $(if ($c -lt 5) { Get-TrackMetrics (New-TrackX 0.060 0.060) } else { Get-TrackMetrics (New-TrackX $d3 $d4) }) } }
    $r = @{ State = $st; Rewrites = @{}; Retries = @{}; Ignore = $null; SrcWeak = $null; Target = 'BETA'; TargetSrc = 'ALPHA' }
    if ($excess) { $r.AsymExcess = @{ 0 = [int[]]@(30); 1 = [int[]]@(30) }; $r.AsymGain = @{ 0 = 2.0; 1 = 2.0 } }
    if ($null -ne $flux) { $r.Pat = @{ Flux = @{}; Direct = @{} }; $r.AsymMix = @{}; foreach ($k in @($flux)) { $r.Pat.Flux[$k] = $true; $r.AsymMix[$k] = $null } }   # comme Get-PatternAsymMix (143)
    return $r
}
function Invoke-PmShow($rep) { Reset-State; $lv = @($rep.State.Keys | Sort-Object | ForEach-Object { [int]$rep.State[$_].Level }) -join ''; $null = Show-WriteCheckTable $rep; return @{ Res = $script:LastRes; Cells = @{}; Lv = $lv; Lv2 = (@($rep.State.Keys | Sort-Object | ForEach-Object { [int]$rep.State[$_].Level }) -join ''); Log = @($script:RLog); All = ((@(Get-CellsX) -join ' ') + '|' + (@($script:RLog) -join '|')) } }
function Get-PmCell([string]$k) { return @(@(Get-CellsX) | Where-Object { $_.StartsWith("$k=") })[0] }
function Get-PmExp([string]$k) { $i = @(@($lvAl.Items) | Where-Object { [string]$_.SubItems[0].Text -ceq $k })[0]; return "$($i.SubItems[10].Text)/$($i.SubItems[11].Text)" }
$pmF10 = @(foreach ($c in 0..4) { "$c.0"; "$c.1" }); $pmF11 = $pmF10 + @('5.0')
try {
    # Puis 4.1 reecrite depuis l image (hors du flux), toujours lue a 0,120 : jugee comme les autres (ecart 0,090)
    $p1d = Invoke-PmShow (New-PmRep @($pmF10[0..8])); $c1d = Get-PmExp '4.1'; $cc1 = Get-PmCell '4.1'
    $p1 = Invoke-PmShow (New-PmRep $pmF10); $c1 = "$(Get-PmCell '2.0') $(Get-PmExp '2.0') $(Get-PmCell '9.1') $(Get-PmExp '9.1')"
    $w1 = ($kOk -f 'BETA', '+0,030', '+0,034', 'ALPHA') + ' '
    Chk 'PM1' ($c1 -ceq '2.0=+0,120/57/-1 -/- 9.1=+0,034/65/0 +0,030/+0,004' -and $c1d -ceq '+0,030/+0,090' -and $cc1.StartsWith('4.1=+0,120/') -and -not $cc1.EndsWith('/-1') -and -not $cc1.Contains('/57/') -and $p1d.Res.AsymText.EndsWith(' ' + ($pmKN -f '9')) -and $p1.Lv -ceq $p1.Lv2 -and [string]$p1.Res.AsymText.StartsWith($w1) -and $p1.Res.AsymText.EndsWith(' ' + ($pmKN -f '10')) -and [string]$p1.Res.AsymJudge -ceq 'ok' -and @($p1.Log | Where-Object { $_.Contains("n'est pas jugée") }).Count -eq 1) "10 pistes du flux, 20 directes a asymetrie attendue : $c1 ; piste reecrite depuis l image loin de l attendu, jugee : $cc1 $c1d ; etats inchanges ; « $($p1.Res.AsymText) »"
    $p2 = Invoke-PmShow (New-PmRep $pmF11); Set-CheckViewX $p2.Res; $h2 = (Get-HeadMap (Get-AlignTableExport))['Asymétrie']
    $script:Lang = 'en'; $h2e = (Get-HeadMap (Get-AlignTableExport))['Asymmetry']; $script:Lang = 'fr'
    Chk 'PM2' ([string]$p2.Res.AsymText -ceq ($pmKN -f '11') -and [string]$p2.Res.AsymJudge -ceq '' -and [string]$p2.Res.AsymLine -ceq '' -and @($p2.Log | Where-Object { $_ -ceq ('Contrôle après écriture : ' + ($pmKN -f '11')) }).Count -eq 1 -and @($p2.Log | Where-Object { $_ -match 'attendu' }).Count -eq 0 -and $h2 -ceq ($pmKN -f '11') -and $h2e -ceq ($pmEN -f '11')) "19 pistes directes (une de moins que le seuil) : aucun jugement, une ligne ; export : « $h2 » ; « $h2e »"
    # Pistes directes loin de l attendu : dit au seuil, tu juste en dessous
    $p3 = Invoke-PmShow (New-PmRep $pmF10 0.045 0.045); $p4 = Invoke-PmShow (New-PmRep $pmF11 0.045 0.045)
    Chk 'PM3' ([string]$p3.Res.AsymJudge -ceq 'off' -and $p3.Res.AsymText.Contains("éloignée de l'attendu") -and [string]$p4.Res.AsymJudge -ceq '' -and -not $p4.Res.AsymText.Contains('attendu')) "pistes directes eloignees de l attendu : 20, jugement « $($p3.Res.AsymJudge) » ; 19, aucun"
    # Toutes les pistes du flux, et sans asymetrie attendue memorisee : aucune phrase « positive »
    $all30 = @(foreach ($c in 0..14) { "$c.0"; "$c.1" }); $p5 = Invoke-PmShow (New-PmRep $all30); $p6 = Invoke-PmShow (New-PmRep $pmF11 0.016 0.018 $false)
    Chk 'PM4' ([string]$p5.Res.AsymText -ceq ($pmKN -f '30') -and [int]$p5.Res.Score -eq 57 -and [string]$p6.Res.AsymText -ceq ($pmKN -f '11')) "toutes les pistes du flux : score de la pire piste $($p5.Res.Score), « $($p5.Res.AsymText) »"
    # Ecriture sans table, et table dont toutes les pistes ont ete reecrites depuis l image : comme avant, au caractere pres
    $p7 = Invoke-PmShow (New-PmRep $null); $c7 = Get-PmCell '2.0'; $p8 = Invoke-PmShow (New-PmRep @())
    Chk 'PM5' ($p7.All -ceq $p8.All -and $c7 -cne '2.0=+0,120/57/-1' -and -not $c7.EndsWith('/-1') -and -not $p7.All.Contains("n'est pas jugée") -and [string]$p7.Res.AsymJudge -cne '' -and @($p7.Log | Where-Object { $_.Contains("de l'attendu") -or $_.Contains("à l'attendu") }).Count -ge 1) "sans table : 2.0 jugee ($c7), jugement « $($p7.Res.AsymJudge) » ; toutes reecrites depuis l image : identique"
    # Piste du flux illisible, et piste du flux a l asymetrie non mesuree : ni l une ni l autre dans le compte
    $r9 = New-PmRep $pmF11; $mm = Get-TrackMetrics @(); $mm.Missing = $true; $r9.State['0.0'] = $mm; $r9.State['1.1'] = Get-TrackMetrics (New-NaTrackA); $p9 = Invoke-PmShow $r9; $s9 = Get-AsymSummary @($r9.State.Values)
    Chk 'PM6' ([string]$p9.Res.AsymText -ceq ($pmKN -f '9') -and [int]$s9.NA -eq 1 -and [int]$s9.NJ -eq 9 -and [int]$s9.N -eq 19 -and (Get-PmCell '1.1') -ceq '1.1=-/57/-1' -and $p9.Res.Bad -eq 1) "piste du flux illisible, piste du flux non mesuree : NA $($s9.NA), NJ $($s9.NJ), N $($s9.N)"
    # Table d une seule tete (40 cylindres, 1.0 a 39.0 du flux) : les pistes directes de l autre tete ne jugent pas la disquette
    # tant qu elles sont moins de 10, meme loin de l attendu ; a 10, si. Avis pour le lecteur cible (vraie
    # Get-TargetAsymWarn, facteur non mesure) : toujours d accord avec le resume
    $pmKeepP = $script:TargetWritePending; $script:TargetWritePending = @{ H = @{ '0' = @{ KSrc = 'courbe' } } }
    function New-PmRep40($flux, $far, $none) {
        $r = New-PmRep $flux; $r.State = @{}
        foreach ($c in 0..39) { foreach ($h in 0, 1) { $k = "$c.$h"; $r.State[$k] = $(if (@($flux) -contains $k -or @($far) -contains $k) { Get-TrackMetrics (New-TrackX 0.060 0.060) } else { Get-TrackMetrics (New-TrackX 0.016 0.018) }) } }
        foreach ($k in @($none)) { if ($k) { $r.AsymMix[$k] = $null } }
        return $r
    }
    $pm7 = @(foreach ($n in 1, 9, 10) {
        $fx = @(foreach ($c in $n..39) { "$c.0" }); $fr = @(foreach ($c in 0..($n - 1)) { "$c.0" })
        $rp = New-PmRep40 $fx $fr @(); $p = Invoke-PmShow $rp; $a = Get-TargetAsymWarn $rp
        "$n=$($p.Res.AsymJudge)/$($a.Warn)/$($p.Res.AsymText.Contains("éloignée de l'attendu"))/$((Get-AsymSummary @($rp.State.Values)).NExp)" })
    Chk 'PM7' (($pm7 -join ' ') -ceq '1=ok/False/False/40 9=ok/False/False/40 10=off/True/True/50') "table sur la tete 0 seule, ses 1, 9 et 10 pistes directes loin de l attendu, tete 1 conforme (jugement/avis/phrase/pistes jugees) : $($pm7 -join ' ')"
    # 24 pistes directes : 20 sans asymetrie attendue et 4 loin d elle, rien n est juge ; toutes avec, avis donne
    $fx8 = @(foreach ($c in 12..39) { "$c.0"; "$c.1" }); $dr8 = @(foreach ($c in 0..11) { "$c.0"; "$c.1" })
    $r8a = New-PmRep40 $fx8 $dr8 @($dr8[4..23]); $p8a = Invoke-PmShow $r8a; $a8a = Get-TargetAsymWarn $r8a
    $r8b = New-PmRep40 $fx8 $dr8 @(); $p8b = Invoke-PmShow $r8b; $a8b = Get-TargetAsymWarn $r8b
    Chk 'PM8' ([string]$p8a.Res.AsymJudge -ceq '' -and [string]$p8a.Res.AsymText -ceq ($pmKN -f '56') -and -not $a8a.Warn -and [string]$a8a.Text -ceq '' -and [string]$p8b.Res.AsymJudge -ceq 'off' -and $a8b.Warn -and ([string]$a8b.Text).Contains("éloignée de l'attendu")) "24 pistes directes dont 4 a asymetrie attendue : « $($p8a.Res.AsymText) », avis $($a8a.Warn) ; les 24 : jugement « $($p8b.Res.AsymJudge) », avis $($a8b.Warn)"
    # PM9 (etape 12g) : seuils du jugement, de part et d autre : pistes directes tete 0 / tete 1 (les autres du flux), tete 0 loin de
    # l attendu ou non -> jugement / pistes jugees
    foreach ($c in @(@('a', 19, 0, $false, '/0', '19 en tout'), @('b', 20, 0, $false, 'ok/20', '20 en tout'), @('c', 10, 10, $false, 'ok/20', '10 et 10, 20 en tout'), @('d', 10, 9, $false, '/0', '10 et 9, 19 en tout'),
                     @('e', 9, 25, $true, 'ok/25', '9 loin de l attendu sur une tete, 25 sur l autre'), @('f', 10, 25, $true, 'off/35', '10 loin de l attendu sur une tete, 25 sur l autre'), @('g', 9, 9, $true, '/0', 'les deux tetes sous le seuil'))) {
        $d0 = @(for ($i = 0; $i -lt $c[1]; $i++) { "$i.0" }); $d1 = @(for ($i = 0; $i -lt $c[2]; $i++) { "$i.1" }); $fx = @(foreach ($i in 0..39) { foreach ($h in 0, 1) { if (($d0 + $d1) -notcontains "$i.$h") { "$i.$h" } } })
        $rp = New-PmRep40 $fx $(if ($c[3]) { $d0 } else { @() }) @(); $p = Invoke-PmShow $rp; $s = Get-AsymSummary @($rp.State.Values); $g = "$($p.Res.AsymJudge)/$([int]$s.NExp)"
        Chk "PM9$($c[0])" ($g -ceq $c[4] -and [int]$s.NJ -eq 80 - $c[1] - $c[2] -and (Get-TargetAsymWarn $rp).Warn -eq ($c[4] -clike 'off*')) "$($c[5]) : $g (attendu $($c[4]))"
    }
    # PM10 (etape 12g) : ecriture avec la table : le score ne compte pas l ecart que le resume ne juge pas (Set-AsymHeadTrend) :
    # pistes directes tete 0 / tete 1 (les autres du flux), la tete 0 loin de l attendu, meme relecture dans tous les cas -> score de
    # la piste 0.0 et pire piste sur l autre tete ou non. 57 : le jitter seul, comme une piste du flux ; 237 : ecart compte
    $s10 = @(foreach ($c in @(@(1, 40), @(9, 40), @(10, 40), @(12, 7), @(10, 9), @(10, 10), @(20, 0))) {
        $d0 = @(for ($i = 0; $i -lt $c[0]; $i++) { "$i.0" }); $d1 = @(for ($i = 0; $i -lt $c[1]; $i++) { "$i.1" }); $fx = @(foreach ($i in 0..39) { foreach ($h in 0, 1) { if (($d0 + $d1) -notcontains "$i.$h") { "$i.$h" } } })
        $rp = New-PmRep40 $fx $d0 @(); $p = Invoke-PmShow $rp; $m = $rp.State['0.0']
        "$($c[0])+$($c[1])=$([int]$m.Score)/$($m.AsymDev.ToString('0.000', $inv))/$([string]$p.Res.Worst -clike '*.0')/$([string]$p.Res.AsymJudge)" })
    Chk 'PM10' (($s10 -join ' ') -ceq '1+40=57/0.090/False/ok 9+40=57/0.090/False/ok 10+40=237/0.090/True/off 12+7=57/0.090/True/ 10+9=57/0.090/True/ 10+10=237/0.090/True/off 20+0=237/0.090/True/off') "pistes directes par tete = score de 0.0 / son ecart, inchange / pire piste sur la tete 0 / jugement : $($s10 -join ' ')"
    # PM11 (etape 12g) : sans piste du flux, scores identiques a ceux du commit 5215fb1, au point pres (releves sur son code) : ecarts qui
    # varient d un cylindre a l autre ; tete 0 entiere, puis reduite a 5 pistes, comptee quand meme ; table dont toutes les pistes ont ete
    # reecrites depuis l image : de meme
    $s11 = @(foreach ($w in 'sans', 'directes') {
        $rp = New-PmRep40 $null @() @(); if ($w -ceq 'directes') { $rp.Pat = @{ Flux = @{}; Direct = @{} } }
        foreach ($i in 0..39) { $rp.State["$i.0"] = Get-TrackMetrics (New-TrackX (0.010 + 0.0015 * $i) (0.012 + 0.0005 * $i)); $rp.State["$i.1"] = Get-TrackMetrics (New-TrackX (0.040 - 0.0005 * $i) 0.030) }
        $z = @(foreach ($n in 40, 5) { for ($i = $n; $i -lt 40; $i++) { $rp.State.Remove("$i.0") }; $p = Invoke-PmShow $rp; (@(foreach ($k in '0.0', '2.0', '4.0', '15.0', '39.0', '0.1', '20.1', '39.1') { if ($rp.State.ContainsKey($k)) { [int]$rp.State[$k].Score } }) -join ',') + "/$($p.Res.Avg)/$($p.Res.Score)" })
        $z -join ' ' })
    Chk 'PM11' ($s11[0] -ceq '57,57,60,103,196,137,117,98/119/196 65,65,65,137,117,98/112/137' -and $s11[1] -ceq $s11[0]) "sans table, scores de 0.0 a 39.1, moyenne et pire score, tete 0 entiere puis a 5 pistes : $($s11 -join ' | ')"
    $script:TargetWritePending = $pmKeepP
} catch { Chk 'PM1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.PositionMessage)"; $script:Lang = 'fr' }

# NA8 : cles des deux lignes dans la table I18n (011), textes anglais ; couleur au journal : texte courant
$naMiss = @($naKM, $naKC | Where-Object { -not $script:I18n.ContainsKey($_) })
$naEn = @($naKM, $naKC | ForEach-Object { [string]$script:I18n[$_] })
$script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
$naCols = @()
foreach ($naLang in 'fr', 'en') {
    $script:Lang = $naLang
    $naCols += [string](Get-LogColor ((T $naKM) -f '2', '1.1, 3.0'))
    $naCols += [string](Get-LogColor ((T $naKC) -f '2', '1.1, 3.0'))
}
$script:Lang = 'en'; $naEnLine = (T $naKM) -f '2', '1.1, 3.0'; $script:Lang = 'fr'
$na8 = ($naMiss.Count -eq 0 -and $naEn[0].StartsWith('Measurement: asymmetry not measured on {0} track(s)') -and $naEn[1].StartsWith('Post-write check: asymmetry not measured on {0} track(s)') -and
        @($naEn | Where-Object { -not $_.Contains('{1}') -or $_ -match '[éèêàçù]' }).Count -eq 0 -and ($naCols -join ' ') -ceq 'std std std std' -and $naEnLine.EndsWith('it does not count in their score: 1.1, 3.0.'))
Chk 'NA8' $na8 "cles absentes de la table I18n : $($naMiss.Count) ; anglais : « $(Get-Short $naEnLine 70) » ; couleur au journal (vraie Get-LogColor), mesure puis controle, en francais puis en anglais : $($naCols -join ' ') (texte courant attendu)"
$script:LastTargetWrites = $null; $script:AlignLoop = $false

# NA9 : ecart a l attendu et zones d une ecriture pour un lecteur cible (170 : Get-WriteZoneGap, Get-WriteZoneScan), que
# lisent la correction par zones et celle d une tete entiere. Une piste a asymetrie non mesuree n a pas d ecart a
# l attendu : Get-WriteZoneGap rend $null par sa garde du rapport non mesure, dont la regle b depend (ses rapports,
# finis a la lecture, sont forces a NaN par Get-TrackMetrics). Tete 0, 60 cylindres, gain 1,6, exces 30 ns, cylindres
# 10 a 39 ecrits 20 ns sous leur attendue (jeu de TG5 : une zone c10-39, 30 pistes, ecart median -20 ns, correction
# arrondi(0,5 x 20) = +10 ns). Pistes non mesurees : 20.0 (regle a) et 25.0 (regle b) dans la zone, 5.0 (regle b) et
# 50.0 (regle a) dehors. Attendu, avec elles comme sans leurs cles : la meme zone sur les 28 pistes mesurees (un
# cylindre manquant ne coupe pas la suite : WriteZoneGap vaut 2), ecart median -20 ns, correction +10 ns, 28 pistes
# dans E0Map. Sans la garde, leur ecart vaudrait NaN et elles seraient retenues (30 pistes, deux NaN dans E0Map)
function New-NaZoneRep([string]$mode) {
    # $mode : 'avec' (pistes non mesurees posees), 'sans' (leurs cles retirees), 'temoin' (toutes les pistes mesurees)
    $naSt = @{}
    foreach ($naC in 0..59) { $naIn = ($naC -ge 10 -and $naC -le 39); $naSt["$naC.0"] = Get-TrackMetrics (New-TrackG 1.6 1.0 2.4 $(if ($naIn) { -20 } else { 0 })) }
    if ($mode -ceq 'avec') { $naSt['20.0'] = Get-TrackMetrics (New-NaTrackA); $naSt['25.0'] = Get-TrackMetrics (New-NaTrackB); $naSt['5.0'] = Get-TrackMetrics (New-NaTrackB); $naSt['50.0'] = Get-TrackMetrics (New-NaTrackA) }
    elseif ($mode -ceq 'sans') { foreach ($naK in '20.0', '25.0', '5.0', '50.0') { $naSt.Remove($naK) } }
    return @{ State = $naSt; AsymExcess = @{ 0 = [int[]]@(30) }; AsymGain = @{ 0 = 1.6 }; Ignore = $null }
}
function Get-NaZoneText($rep) {
    $naOut = @()
    foreach ($naZ in @(Get-WriteZoneScan $rep)) { $naOut += "h$($naZ.H) c$($naZ.C0)-$($naZ.C1) n$($naZ.N) dz$($naZ.Dz) e$(([double]$naZ.E0).ToString('0.0', $inv)) map$(@($naZ.E0Map.Keys).Count)" }
    return ($naOut -join ' ; ')
}
$naZa = New-NaZoneRep 'avec'; $naZs = New-NaZoneRep 'sans'; $naZt = New-NaZoneRep 'temoin'
$naGapN = (@(foreach ($naK in '20.0', '25.0', '5.0', '50.0') { if ($null -eq (Get-WriteZoneGap $naZa $naK)) { 'aucun' } else { 'ecart' } }) -join ' ')
$naGapW = @((Get-WriteZoneGap $naZa '21.0'), (Get-WriteZoneGap $naZt '20.0'), (Get-WriteZoneGap $naZt '25.0'), (Get-WriteZoneGap $naZa '6.0'))
$na9a = (@('20.0', '25.0', '5.0', '50.0' | Where-Object { -not (Test-AsymNA $naZa.State[$_]) -or [int]$naZa.State[$_].Level -ne 0 -or [double]$naZa.State[$_].Cell -ne 2000 }).Count -eq 0 -and $naGapN -ceq 'aucun aucun aucun aucun' -and
         @($naGapW | Where-Object { $null -eq $_ }).Count -eq 0 -and [math]::Abs([double]$naGapW[0] + 20) -lt 1e-6 -and [math]::Abs([double]$naGapW[1] + 20) -lt 1e-6 -and [math]::Abs([double]$naGapW[2] + 20) -lt 1e-6 -and [math]::Abs([double]$naGapW[3]) -lt 1e-6)
$naTa = Get-NaZoneText $naZa; $naTs = Get-NaZoneText $naZs; $naTt = Get-NaZoneText $naZt
$naZz = @(Get-WriteZoneScan $naZa)
$naMapNa = @(foreach ($naK in '20.0', '25.0') { if ($naZz.Count -ne 1 -or $naZz[0].E0Map.ContainsKey($naK)) { $naK } })
$na9b = ($naTa -ceq 'h0 c10-39 n28 dz10 e-20.0 map28' -and $naTs -ceq 'h0 c10-39 n28 dz10 e-20.0 map28' -and $naTt -ceq 'h0 c10-39 n30 dz10 e-20.0 map30' -and $naMapNa.Count -eq 0)
Chk 'NA9' ($na9a -and $na9b) "ecart a l attendu des pistes non mesurees 20.0, 25.0, 5.0 et 50.0 (SAINES, exces memorise) : $naGapN ; temoins mesures : $(($naGapW | ForEach-Object { if ($null -eq $_) { 'aucun' } else { ([double]$_).ToString('0.0', $inv) } }) -join ' / ') ns (-20 / -20 / -20 / 0) ($na9a) ; zones avec ces pistes « $naTa », sans leurs cles « $naTs » (c10-39, 28 pistes, +10 ns), toutes mesurees « $naTt » (30 pistes) ; pistes non mesurees dans E0Map : $($naMapNa.Count) ($na9b)"

# NA10 : controle d une ecriture pour un lecteur cible dont aucune piste n a d asymetrie mesuree (image faite de pistes
# de remplissage), dans son enchainement reel : vraies Invoke-WriteCheckAnalysis, Complete-WriteCheck,
# Show-WriteCheckTable et Get-TargetAsymWarn (170), vraie Complete-TargetWriteMemory (172) avec la memoire de
# l ecriture en attente (tete 0 au facteur mesure sur la disquette, tete 1 au facteur de la marque : l avis pour le
# lecteur cible lit alors le resume). 160 pistes, tete 0 regle a, tete 1 regle b, jitter 57 ns, aucune erreur : score
# 57 chacune. Resume sans piste mesuree : N 0, ni NExp ni Judge. Attendus : aucune exception ; ni zone ni reecriture ;
# « 160/160 pistes saines », sans avis ; score 57 (pire piste et moyenne) ; ni phrase ni ligne de carte de
# l asymetrie, lecteurs gardes avec le resultat ; tableau sans les colonnes « Attendue » et « Ecart », 160 cases
# « - » ; une ligne au journal pour les 160 pistes (les 24 premieres citees, puis « ... (+136) »), aucune phrase du
# resume ; memoire gardee pour la paire ALPHA>BETA : verdict vide, 160 pistes, courbe de la tete 0, configuration
# enregistree une fois
function Save-Config { $script:NaSaves = 1 + [int]$script:NaSaves; return $true }
$naKeepP = $script:TargetWritePending; $naKeepL = $script:LastTargetWrites
$naRz = New-ZRep $zFlat @() @{ Target = 'BETA'; TargetSrc = 'ALPHA' }
$naAll = @{}; foreach ($naC in 0..79) { $naAll[2 * $naC] = New-NaTrackA; $naAll[2 * $naC + 1] = New-NaTrackB }
$script:FakeScp[[string]@($naRz.Scps)[0]] = $naAll
$script:NaSaves = 0; $script:LastTargetWrites = @{}; $script:LastCheck = $null
$script:TargetWritePending = @{ Id = 'W20261211100000'; Src = 'ALPHA'; Tgt = 'BETA'; Image = 'image-factice.adf'; ImgPath = 'image-factice.adf'; Fam = 'std'; Slow = $true; Check = $true; How = ''; PlanTracks = 160; Written = @{}; Heads = [int[]]@(0, 1)
                                H = @{ '0' = @{ Phys = 0; W = ''; O = 0; KSrc = 'mesure'; KMeasured = $true; KLearn = $true; Zones = [int[]]@() }
                                       '1' = @{ Phys = 1; W = ''; O = 0; KSrc = 'lecteur'; KMeasured = $true; KLearn = $false; Zones = [int[]]@() } } }
$naE10 = ''; $naT10 = ''; $naCallA = @(); $naPendA = -1
try {
    $null = Invoke-WriteCheckAnalysis
    $naCallA = @($script:Calls); $naPendA = [int]$naRz.Pending.Count
    $naT10 = Invoke-ZComplete $naRz
} catch { $naE10 = "$($_.Exception.Message)" }
$naR10 = $script:LastRes; $naLog10 = @($script:RLog); $naMem10 = $script:LastTargetWrites['ALPHA>BETA']; $naPendP = $script:TargetWritePending
$script:TargetWritePending = $naKeepP; $script:LastTargetWrites = $naKeepL
$naV10 = 'CONTRÔLE APRÈS ÉCRITURE : 160/160 pistes saines (relu par le lecteur ALPHA, pas par le lecteur cible BETA)'
$naLine10 = ($naKC -f '160', ((@(0..11 | ForEach-Object { "$_.0"; "$_.1" }) -join ', ') + ' ... (+136)'))
$na10a = (-not $naE10 -and $naCallA -ccontains 'Complete-WriteCheck' -and $naPendA -eq 0 -and [int]$naRz.Round -eq 0 -and (Get-ZZones $naRz) -ceq '' -and @(@($naRz.Weak) | Where-Object { $_ }).Count -eq 0 -and
          $naLog10 -ccontains 'Contrôle complet : 160 piste(s) mesurée(s), 160 saine(s), 0 à surveiller, 0 critique(s) ou illisible(s).' -and $naT10 -ceq $naV10 -and $naLog10 -ccontains $naV10 -and
          $script:LastCheck -and [int]$script:LastCheck.Level -eq 0 -and [int]$script:LastCheck.Healthy -eq 160 -and [int]$script:LastCheck.Score -eq 57)
$na10b = ($naR10 -and [string]$naR10.Kind -ceq 'check' -and $naR10.Count -eq 160 -and $naR10.Bad -eq 0 -and $naR10.Avg -eq 57 -and $naR10.Score -eq 57 -and $naR10.AsymFor -and [string]$naR10.AsymFor.Target -ceq 'BETA' -and [string]$naR10.AsymFor.Src -ceq 'ALPHA' -and
          [string]$naR10.AsymText -ceq '' -and [string]$naR10.AsymLine -ceq '' -and [string]$naR10.AsymLineShort -ceq '' -and [string]$naR10.AsymJudge -ceq '' -and $lvAl.Columns.Count -eq 12 -and $lvAl.Items.Count -eq 160 -and
          @(@($lvAl.Items) | Where-Object { $_.SubItems.Count -ne 12 -or [string]$_.SubItems[8].Text -cne '-' -or [string]$_.SubItems[6].Text -cne '57' -or [string]$_.SubItems[1].Text -cne 'SAIN' }).Count -eq 0)
$na10c = (@($naLog10 | Where-Object { $_ -ceq $naLine10 }).Count -eq 1 -and @($naLog10 | Where-Object { $_ -like '*asymétrie non mesurée*' }).Count -eq 1 -and @($naLog10 | Where-Object { $_ -match 'Asymétrie (positive|négative|conforme|proche|éloignée)' -or $_ -like "*éloignée de l'attendu*" }).Count -eq 0)
$na10d = ($null -eq $naPendP -and $naMem10 -and $naMem10.ContainsKey('Verdict') -and [string]$naMem10.Verdict -ceq '' -and [int]$naMem10.Tracks -eq 160 -and [string]$naMem10.H['0'].W -ceq '0=40:40=80' -and [string]$naMem10.H['1'].W -ceq '0=0:10=60' -and
          -not $naMem10.ContainsKey('Written') -and [int]$script:NaSaves -eq 1 -and @($naLog10 | Where-Object { $_ -clike 'Écriture pour le lecteur cible BETA gardée en mémoire (*, 160 piste(s)) : *La tête 1 ne servira pas à ce recalage*' }).Count -eq 1)
Chk 'NA10' ($na10a -and $na10b -and $na10c -and $na10d) "controle reel de 160 pistes sans asymetrie mesuree, ecrites pour le lecteur cible BETA : ni zone ni reecriture, verdict « $(Get-Short $naT10 110) »$(if ($naE10) { ' ; erreur : ' + $naE10 }) ($na10a) ; resultat : score $(if ($naR10) { $naR10.Score }) et moyenne $(if ($naR10) { $naR10.Avg }) (57), ni phrase ni ligne de carte, $($lvAl.Columns.Count) colonnes, 160 cases « - » ($na10b) ; journal : une ligne pour les 160 pistes, aucune phrase du resume ($na10c) ; memoire gardee : verdict « $(if ($naMem10) { $naMem10.Verdict }) » (vide), $(if ($naMem10) { $naMem10.Tracks }) pistes, $($script:NaSaves) enregistrement ($na10d)"
$script:LastTargetWrites = $null; $script:AlignLoop = $false

# NA11 : restes du lot C1, ligne « Mesure : asymetrie non mesuree sur {0} piste(s)… » de la vraie Invoke-AlignAnalysis.
# a) 26 pistes non mesurees (regle a, numeros gw 0 a 25) : Format-TrackList cite les 24 premieres (0.0 a 11.1) puis
# « ... (+2) », comme au controle (NA10) ; b) piste protegee d un IPF (scenario de TE18, 0.1 protegee) a l asymetrie non
# mesuree : citee (decision du lot, comme au controle, NA7) ; c) piste sans signal dont l asymetrie n est pas mesuree non
# plus (rapport 4T/2T NaN) : elle a sa propre ligne et n est pas citee dans celle-ci (seule 1.1, non mesuree, l est)
Reset-State; $script:LastTargetWrites = $null; $chkAlTarget.Checked = $false
$na11T = @{}; foreach ($i in 0..25) { $na11T[$i] = New-NaTrackA }
$script:FakeScp[$script:AlignTmp] = $na11T
$null = Invoke-AlignAnalysis
$na11a = (@($script:RLog) -ccontains ($naKM -f '26', ((@(0..11 | ForEach-Object { "$_.0"; "$_.1" }) -join ', ') + ' ... (+2)')) -and (Get-NaLogCount '*asymétrie non mesurée*') -eq 1)
$na11P = @{}; foreach ($k in @($trP.Keys)) { $na11P[$k] = $trP[$k] }; $na11P[1] = New-NaTrackA
$null = Invoke-PtMeasure (New-PtMem) 'A>0' 0 $na11P
$na11Rp = @(Get-NaRows @('0.1'))
$na11b = (@($script:RLog) -ccontains ($naKM -f '1', '0.1') -and @($script:RLog) -ccontains $ptLine -and $na11Rp.Count -eq 1 -and [string]$na11Rp[0].SubItems[1].Text -ceq 'NON JUGÉE, protégée (IPF)' -and [string]$na11Rp[0].SubItems[8].Text -ceq '-')
$script:LastTargetWrites = $null
Reset-State
$na11C = Get-TrackSet 10 1.511 2.025; $na11C[3] = New-NaTrackA
$na11C[159] = @((New-Rev 401.0 1.56 ([double]::NaN) 12000 0 2000.0), (New-Rev 401.0 1.56 ([double]::NaN) 12000 0 2000.0), (New-Rev 401.0 1.56 ([double]::NaN) 12000 0 2000.0))
$na11Mc = Get-TrackMetrics $na11C[159]
$script:FakeScp[$script:AlignTmp] = $na11C
$null = Invoke-AlignAnalysis
$na11c = ($na11Mc.NoSignal -eq $true -and (Test-AsymNA $na11Mc) -and @($script:RLog) -ccontains ($naKM -f '1', '1.1') -and (Get-NaLogCount '*asymétrie non mesurée*') -eq 1 -and @($script:RLog | Where-Object { $_ -like '*sans signal (aucune structure MFM reconnue)*: 79.1. *' }).Count -eq 1)
Chk 'NA11' ($na11a -and $na11b -and $na11c) "ligne « asymetrie non mesuree » de la mesure : 26 pistes, les 24 premieres puis « ... (+2) » ($na11a) ; piste protegee d un IPF non mesuree citee, ligne « NON JUGÉE, protégée (IPF) », case « - » ($na11b) ; piste sans signal non mesuree (79.1) absente de cette ligne, citee dans la sienne ($na11c)"

# ---------------------------------------------------------------- NS : piste sans signal (12.14 rc2)
"--- NS : piste sans signal (non formatee ou effacee) a la mesure d une disquette (12.14 rc2)"
# Piste lisible sans structure MFM (jamais formatee par le duplicateur, effacee ou abimee) : la mesure la jugeait
# « CRITIQUE » (milliers d erreurs par tour) et en faisait la pire piste d un original sain. Seuils de 040 : part hors
# classe 0,20, jitter 0,15 cellule, blocs non reproductibles 0,5. Tour factice sans signal : jitter 401 ns, cellule
# 2 000 ns (0,2005), 12 000 hors classe sur 40 000 (0,30), rapports 1,56 et 2,07 (asymetrie 0,13) : score 401 + 2 000 x
# 0,13 + 5 x 12 000 = 60 661, etat CRITIQUE. Lecteurs fictifs ; variables prefixees ns
$nsKSain = "SUPPORT SAIN  -  {0}/{1} pistes propres (erreurs, trous, stabilité, jitter dans les normes)"
$nsKSuf = " ; {0} piste(s) sans signal, non jugée(s) : {1}"
$nsKNone = "AUCUNE PISTE FORMATÉE RECONNUE  -  {0} piste(s) lue(s), toutes sans signal : disquette vierge ou effacée, ou lecture en défaut"
# 12.14 (version finale) : formulation qui vaut aussi pour une disquette ecrite par l application (texte de la consigne)
$nsKLine = "Mesure : {0} piste(s) sans signal (aucune structure MFM reconnue), non jugée(s) : ni état du support, ni pire piste, ni score moyen : {1}. Le plus souvent, une piste jamais formatée (laissée vide par le fabricant, ou absente de l'image écrite) et que le logiciel n'utilise pas ; une piste effacée ou abîmée se lit de la même façon : seul le logiciel lancé sur sa machine dit si elle lui manque."
$nsKCard = ', {0} piste(s) sans signal non jugée(s)'
$nsKCardNone = 'aucune piste formatée reconnue'
$nsKTitle = 'AUCUNE PISTE FORMATÉE'
# Garde de l etat du support (NoSignalMaxTracks 4, NoSignalMaxShare 0,25, 040) : textes de la consigne
$nsKMany = "SUPPORT À SURVEILLER  -  {0}/{1} pistes propres, mais trop de pistes sans signal pour dire le support sain : face ou zone jamais formatée, ou lecture en défaut (tête encrassée, lecteur en panne)   ->  nettoyer la tête et relire"
$nsKLineMany = "Mesure : {0} piste(s) sans signal (aucune structure MFM reconnue), non jugée(s) une à une : ni pire piste, ni score moyen : {1}. Leur nombre, ou leur part des pistes lues, dépasse ce qu'explique une fin de disquette que le fabricant n'a pas formatée : face ou zone jamais formatée ou effacée, ou lecture en défaut (tête encrassée, lecteur en panne). Nettoyer la tête et relire, ou relire avec un autre lecteur, avant de conclure."
$nsKCardMany = ', {0} piste(s) sans signal : lecture à confirmer'
function New-NsRev([double]$j = 401.0, [double]$ooc = 12000, [int]$blocks = 0, [int]$unst = 0, [double]$r4 = 2.07) { return (New-Rev $j 1.56 $r4 $ooc 0 2000.0 40000 $blocks $unst 0) }
function New-NsTrack([double]$r4 = 2.07) { return ,@((New-NsRev -r4 $r4), (New-NsRev -r4 $r4), (New-NsRev -r4 $r4)) }
function Get-NsRow([string]$lab) { return @(@($lvAl.Items) | Where-Object { [string]$_.Text -ceq $lab }) }
function Get-NsLineCount { return @($script:RLog | Where-Object { $_ -like 'Mesure : * piste(s) sans signal (aucune structure MFM reconnue)*' }).Count }

# NS5 : seuils sur des tours factices. Au seuil : 8 000 hors classe sur 40 000 (0,20 x 40 000), jitter 300 ns (0,15 x
# 2 000), 50 blocs instables sur 100 (0,5 x 100) : sans signal. Juste dessous pour chaque critere (7 999 ; 299,9 ns ; 49)
# et un seul tour sous un seuil : non. Sans analyse de stabilite (Blocks 0) : deux criteres. Illisible (jitter NaN) :
# non. Champs absents (tour sans NFlux, cellule 0) : non. Seuils absents ou nuls : jamais. La cle ne change ni l etat,
# ni le score, ni l asymetrie
function New-NsAt([double]$j = 300.0, [double]$ooc = 8000, [int]$unst = 50) { return (New-Rev $j 1.511 2.025 $ooc 0 2000.0 40000 100 $unst 0) }
function Get-NsSig($revs) { return [bool](Get-TrackMetrics $revs).NoSignal }
$ns5 = [ordered]@{}
$ns5['au seuil : sans signal'] = (Get-NsSig @((New-NsAt), (New-NsAt), (New-NsAt)))
$ns5['hors classe 7 999 : non'] = -not (Get-NsSig @((New-NsAt -ooc 7999), (New-NsAt -ooc 7999), (New-NsAt -ooc 7999)))
$ns5['jitter 299,9 ns : non'] = -not (Get-NsSig @((New-NsAt 299.9), (New-NsAt 299.9), (New-NsAt 299.9)))
$ns5['49 blocs instables sur 100 : non'] = -not (Get-NsSig @((New-NsAt -unst 49), (New-NsAt -unst 49), (New-NsAt -unst 49)))
$ns5['un tour sous le seuil hors classe : non'] = -not (Get-NsSig @((New-NsAt), (New-NsAt), (New-NsAt -ooc 7999)))
$ns5['un tour sous le seuil de jitter : non'] = -not (Get-NsSig @((New-NsAt), (New-NsAt 299.0), (New-NsAt)))
$ns5['sans analyse de stabilite : deux criteres'] = ((Get-NsSig (New-NsTrack)) -and (Get-NsSig @((New-NsRev -unst 0), (New-NsRev))))
$ns5['illisible : non'] = (-not (Get-NsSig @((New-NsAt), (New-NsAt ([double]::NaN)), (New-NsAt))) -and (Get-TrackMetrics @((New-NsAt), (New-NsAt ([double]::NaN)))).Bad)
$nsNoF = [pscustomobject]@{ Jitter = 401.0; R3 = 1.56; R4 = 2.07; OutOfClass = 12000; Dropouts = 0; Cell = 2000.0; Blocks = 0; Unstable = 0; MaxRun = 0; RunPos = -1 }
$ns5['tours sans nombre de flux, cellule nulle : non'] = (-not (Get-NsSig @($nsNoF, $nsNoF, $nsNoF)) -and -not (Get-NsSig @((New-Rev 401.0 1.56 2.07 12000 0 0.0), (New-Rev 401.0 1.56 2.07 12000 0 0.0))))
$nsMs = Get-TrackMetrics (New-NsTrack)
$nsKeepO = $script:NoSignalOocShare; $nsKeepJ = $script:NoSignalJitterCell
$script:NoSignalOocShare = $null; $nsMo = Get-TrackMetrics (New-NsTrack); $script:NoSignalOocShare = 0; $nsMo0 = Get-TrackMetrics (New-NsTrack); $script:NoSignalOocShare = $nsKeepO
$script:NoSignalJitterCell = $null; $nsMj = Get-TrackMetrics (New-NsTrack); $script:NoSignalJitterCell = 0; $nsMj0 = Get-TrackMetrics (New-NsTrack); $script:NoSignalJitterCell = $nsKeepJ
# Seuil des blocs absent ou nul, seul : jamais non plus (avec et sans analyse de stabilite ; au seuil avec lui : oui)
$nsKeepU = $script:NoSignalUnstableShare
$script:NoSignalUnstableShare = $null; $nsMu = @((Get-NsSig (New-NsTrack)), (Get-NsSig @((New-NsAt), (New-NsAt), (New-NsAt))))
$script:NoSignalUnstableShare = 0; $nsMu0 = @((Get-NsSig (New-NsTrack)), (Get-NsSig @((New-NsAt), (New-NsAt), (New-NsAt))))
$script:NoSignalUnstableShare = $nsKeepU
$ns5['seuils absents ou nuls : jamais'] = ($nsMs.NoSignal -and -not $nsMo.NoSignal -and -not $nsMo0.NoSignal -and -not $nsMj.NoSignal -and -not $nsMj0.NoSignal -and
    @($nsMu + $nsMu0 | Where-Object { $_ }).Count -eq 0 -and (Get-NsSig @((New-NsAt), (New-NsAt), (New-NsAt))))
$ns5['autres cles inchangees (CRITIQUE, score 60 661, asymetrie 0,13)'] = (@('Bad', 'Level', 'Score', 'AsymNA', 'Ooc', 'J', 'Stab', 'Cell', 'Weak') | Where-Object { "$($nsMs[$_])" -cne "$($nsMo[$_])" }).Count -eq 0 -and [int]$nsMs.Level -eq 2 -and [int]$nsMs.Score -eq 60661 -and
    (Test-NearX $nsMs.Asym 0.13) -and (Test-NearX $nsMs.R3 1.56) -and (Test-NearX $nsMs.R4 2.07) -and -not $nsMs.AsymNA -and $nsMo.ContainsKey('NoSignal') -and $nsMo.NoSignal -is [bool] -and (Get-TrackMetrics @()).ContainsKey('NoSignal')
$ns5Bad = @($ns5.Keys | Where-Object { -not $ns5[$_] })
Chk 'NS5' ($ns5Bad.Count -eq 0) "seuils de la cle NoSignal : $(@($ns5.Keys) -join ' ; ') ; ecarts : $(if ($ns5Bad.Count) { $ns5Bad -join ', ' } else { 'aucun' })"

# NS6 : ligne « SANS SIGNAL » (New-AlignRow -NoSig) : fond et texte des pistes non jugees (AlColors[1], AlFg[1]), icone
# « ? » (hq), cases « Score » et « Asym. » « - » sans couleur (celles de la case « Cellule »), « vs ref » « - », Tag.Score
# vide, Tag.NoSig ; erreurs, trous, stabilite, jitter et cellule : texte et couleur de la ligne de la meme piste jugee
$nsRowJ = New-AlignRow '79.1' $nsMs '' '-' -1
$nsRowS = New-AlignRow '79.1' $nsMs '' '-' -1 -NoSig
$script:Lang = 'en'; $nsRowE = New-AlignRow '79.1' $nsMs '' '-' -1 -NoSig; $script:Lang = 'fr'
$nsRowX = Add-AlExpCells (New-AlignRow '79.1' $nsMs '' '-' -1 -NoSig) $nsMs
$ns6 = ([string]$nsRowS.SubItems[1].Text -ceq 'SANS SIGNAL' -and $nsRowS.SubItems[1].BackColor.ToArgb() -eq $script:AlColors[1].ToArgb() -and $nsRowS.SubItems[1].ForeColor.ToArgb() -eq $script:AlFg[1].ToArgb() -and
        [string]$nsRowS.SubItems[6].Text -ceq '-' -and [string]$nsRowS.SubItems[7].Text -ceq '-' -and [string]$nsRowS.SubItems[8].Text -ceq '-' -and (Test-SameCell $nsRowS.SubItems[6] $nsRowS.SubItems[9]) -and (Test-SameCell $nsRowS.SubItems[8] $nsRowS.SubItems[9]) -and
        @(2, 3, 4, 5, 9 | Where-Object { [string]$nsRowS.SubItems[$_].Text -cne [string]$nsRowJ.SubItems[$_].Text -or -not (Test-SameCell $nsRowS.SubItems[$_] $nsRowJ.SubItems[$_]) }).Count -eq 0 -and (Test-CellLevel $nsRowS.SubItems[2] 3) -and
        [string]$nsRowS.Tag.State -ceq 'hq' -and [string]$nsRowS.Tag.Score -ceq '' -and $nsRowS.Tag.NoSig -eq $true -and [object]::ReferenceEquals($nsRowS.Tag.M, $nsMs) -and
        [string]$nsRowJ.SubItems[1].Text -ceq 'CRITIQUE' -and [string]$nsRowJ.Tag.State -ceq 'h2' -and [string]$nsRowJ.SubItems[6].Text -ceq ('{0:N0}' -f 60661) -and [string]$nsRowJ.SubItems[8].Text -ceq '+0,130' -and (Test-CellLevel $nsRowJ.SubItems[8] 3) -and -not $nsRowJ.Tag.ContainsKey('NoSig') -and
        [string]$nsRowE.SubItems[1].Text -ceq 'NO SIGNAL' -and $nsRowX.SubItems.Count -eq 14 -and [string]$nsRowX.SubItems[10].Text -ceq '-' -and [string]$nsRowX.SubItems[11].Text -ceq '-')
Chk 'NS6' $ns6 "ligne -NoSig : « $($nsRowS.SubItems[1].Text) » (anglais « $($nsRowE.SubItems[1].Text) »), score « $($nsRowS.SubItems[6].Text) », vs ref « $($nsRowS.SubItems[7].Text) », asym « $($nsRowS.SubItems[8].Text) », etat $($nsRowS.Tag.State) ; meme piste jugee : « $($nsRowJ.SubItems[1].Text) », score « $($nsRowJ.SubItems[6].Text) », asym « $($nsRowJ.SubItems[8].Text) »"

# NS7 : vraie Invoke-AlignAnalysis, dix pistes saines (0,036 : score 129) et la piste sans signal 79.1 (numero gw 159).
# Attendus : « SUPPORT SAIN  -  10/10 … ; 1 piste(s) sans signal, non jugée(s) : 79.1 », 10 pistes jugees, aucune critique
# ni a surveiller, pire piste 129 et score moyen 129 (avec elle : (10 x 129 + 60 661) / 11 = 5 632, pire 79.1) ; resume
# de l asymetrie sur les dix (part 72 ; avec elle : 2 000 x (10 x 0,036 + 0,13) / 11 = 89) ; derniere mesure : 9999 ;
# ligne « SANS SIGNAL » ; une ligne au journal apres l etat du support et avant le score ; carte
function New-NsTracks { $t = Get-TrackSet 10 1.511 2.025; $t[159] = New-NsTrack; return $t }
Reset-State; $script:LastTargetWrites = $null; $chkAlTarget.Checked = $false
$script:FakeScp[$script:AlignTmp] = New-NsTracks
$nsE7 = ''
try { $null = Invoke-AlignAnalysis } catch { $nsE7 = "$($_.Exception.Message)" }
$nsR7 = $script:LastRes; $nsLog7 = @($script:RLog); $nsRw7 = @(Get-NsRow '79.1')
$nsH7 = ($nsKSain -f '10', '10') + ($nsKSuf -f '1', '79.1'); $nsL7 = $nsKLine -f '1', '79.1'
$nsIH = [array]::IndexOf($nsLog7, "Mesure : $nsH7"); $nsIL = [array]::IndexOf($nsLog7, $nsL7); $nsIS = -1
for ($i = 0; $i -lt $nsLog7.Count; $i++) { if ($nsLog7[$i].StartsWith('Mesure : score ')) { $nsIS = $i } }
$ns7a = (-not $nsE7 -and $nsR7 -and [string]$nsR7.HealthText -ceq $nsH7 -and $nsR7.Health -eq 0 -and [int]$nsR7.NTracks -eq 10 -and @($nsR7.CritKeys).Count -eq 0 -and @($nsR7.WatchKeys).Count -eq 0 -and $nsR7.Bad -eq 0 -and
         (@($nsR7.NoSigKeys) -join ',') -ceq '79.1' -and -not $nsR7.NoFormat -and $nsR7.Count -eq 10 -and $nsR7.Avg -eq 129 -and $nsR7.Score -eq 129 -and [string]$nsR7.Worst -cne '79.1' -and [string]$nsR7.AsymText -ceq ($kPos -f '10', '10', '0,036', '72'))
$ns7b = ([int]$script:AlignLast['79.1'].Score -eq 9999 -and [int]$script:AlignLast['0.0'].Score -eq 129 -and $nsRw7.Count -eq 1 -and [string]$nsRw7[0].SubItems[1].Text -ceq 'SANS SIGNAL' -and
         (@(6, 7, 8 | ForEach-Object { [string]$nsRw7[0].SubItems[$_].Text }) -join ' ') -ceq '- - -' -and $nsRw7[0].Tag.NoSig -eq $true -and @(@($lvAl.Items) | Where-Object { [string]$_.Tag.State -ceq 'hq' }).Count -eq 1 -and $lvAl.Items.Count -eq 11)
$ns7c = ($nsIH -ge 0 -and $nsIL -gt $nsIH -and $nsIS -gt $nsIL -and (Get-NsLineCount) -eq 1 -and (Get-NaLogCount '*asymétrie non mesurée*') -eq 0)
# Carte (vraie Get-QualityCardModel) : la piste sans signal y est dite, titre d etat SAIN
$nsR7.At = [datetime]::new(2026, 12, 11, 11, 0, 0)
$nsC7 = Get-QualityCardModel @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $nsR7.At; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 80; RunText = ''; Res = $nsR7 }
$ns7d = ([string]$nsC7.SubShort -ceq ('10/10 pistes propres' + ($nsKCard -f '1') + ' · 11:00') -and [string]$nsC7.State -ceq 'SUPPORT SAIN' -and (Get-QualStateTitle $nsR7) -ceq 'SUPPORT SAIN')
# « vs ref » : la mesure prise pour reference (AlignLast, 79.1 a 9999) ; deuxieme mesure : 79.1 sans ecart, les autres
# « 0 % », reference moyenne 129 (9999 ecarte). Reference ou 79.1 avait un score (100, mesure ancienne) : toujours « - »,
# reference moyenne (10 x 129 + 100) / 11 = 126,4 -> 126
$nsRef = $script:AlignLast
Reset-State; $script:AlignRef = $nsRef; $script:FakeScp[$script:AlignTmp] = New-NsTracks
$null = Invoke-AlignAnalysis
$nsR7r = $script:LastRes; $nsRw7r = @(Get-NsRow '79.1'); $nsOt7r = @(@($lvAl.Items) | Where-Object { [string]$_.Text -cne '79.1' } | ForEach-Object { [string]$_.SubItems[7].Text } | Sort-Object -Unique)
$nsRef2 = @{}; foreach ($k in @($nsRef.Keys)) { $nsRef2[$k] = $nsRef[$k] }; $nsRef2['79.1'] = @{ Score = 100; Jitter = 50; Asym = 0; Err = 0; Stab = 0; Cell = 2000 }
Reset-State; $script:AlignRef = $nsRef2; $script:FakeScp[$script:AlignTmp] = New-NsTracks
$null = Invoke-AlignAnalysis
$nsR7s = $script:LastRes; $nsRw7s = @(Get-NsRow '79.1')
$ns7e = ([int]$nsRef['79.1'].Score -eq 9999 -and $nsR7r.RefAvg -eq 129 -and [string]$nsRw7r[0].SubItems[7].Text -ceq '-' -and ($nsOt7r -join ' ') -ceq '0 %' -and $nsR7s.RefAvg -eq 126 -and [string]$nsRw7s[0].SubItems[7].Text -ceq '-' -and $nsR7s.Avg -eq 129)
# Mesure continue : ligne d explication a la premiere passe seulement ; suffixe de l etat du support a chaque passe
Reset-State; $script:AlignLoop = $true; $script:QualView.Pass = 1; $script:FakeScp[$script:AlignTmp] = New-NsTracks
$null = Invoke-AlignAnalysis; $nsP1 = Get-NsLineCount; $nsH1 = @($script:RLog | Where-Object { $_ -ceq "Mesure : $nsH7" }).Count
$script:RLog.Clear(); $script:QualView.Pass = 2
$null = Invoke-AlignAnalysis; $nsP2 = Get-NsLineCount; $nsH2 = @($script:RLog | Where-Object { $_ -ceq "Mesure : $nsH7" }).Count; $nsR7p = $script:LastRes
$script:AlignLoop = $false
$ns7f = ($nsP1 -eq 1 -and $nsH1 -eq 1 -and $nsP2 -eq 0 -and $nsH2 -eq 1 -and [string]$nsR7p.HealthText -ceq $nsH7 -and $nsR7p.Avg -eq 129)
# NS7g (12.14, version finale) : reference ou 79.1 est a 9999 (fixee quand elle etait sans signal, $nsRef de NS7e) ;
# nouvelle mesure ou 79.1 est formatee et saine (0,036, score 129) : pas d ecart face a 9999 (« - », et non
# (129 - 9999) / 9999 x 100 = -98,7 -> « -99 % » en vert) ; autres pistes « 0 % » ; reference moyenne 129 (9999 ecarte)
$ns7gT = Get-TrackSet 10 1.511 2.025; $ns7gT[159] = New-Track 1.511 2.025
Reset-State; $script:AlignRef = $nsRef; $script:FakeScp[$script:AlignTmp] = $ns7gT
$null = Invoke-AlignAnalysis
$nsR7g = $script:LastRes; $nsRw7g = @(Get-NsRow '79.1'); $nsOt7g = @(@($lvAl.Items) | Where-Object { [string]$_.Text -cne '79.1' } | ForEach-Object { [string]$_.SubItems[7].Text } | Sort-Object -Unique)
$ns7g = ([int]$nsRef['79.1'].Score -eq 9999 -and $nsRw7g.Count -eq 1 -and [string]$nsRw7g[0].SubItems[1].Text -ceq 'SAIN' -and [string]$nsRw7g[0].SubItems[6].Text -ceq '129' -and
         [string]$nsRw7g[0].SubItems[7].Text -ceq '-' -and ($nsOt7g -join ' ') -ceq '0 %' -and $nsR7g.RefAvg -eq 129 -and $nsR7g.Count -eq 11)
$script:AlignRef = $null
Chk 'NS7g' $ns7g "« vs ref » de 79.1, formatee, face a une reference a 9999 : « $(if ($nsRw7g.Count) { $nsRw7g[0].SubItems[7].Text }) » (« - ») ; autres « $($nsOt7g -join ' ') » ; reference moyenne $($nsR7g.RefAvg) (129)"
Chk 'NS7' ($ns7a -and $ns7b -and $ns7c -and $ns7d -and $ns7e -and $ns7f) "vraie mesure, 10 pistes saines et 79.1 sans signal : « $(Get-Short ([string]$nsR7.HealthText) 150) », jugees $($nsR7.NTracks), score moyen $($nsR7.Avg) et pire $($nsR7.Score) (129)$(if ($nsE7) { ' ; erreur : ' + $nsE7 }) ($ns7a) ; derniere mesure 9999, ligne « SANS SIGNAL », cases « - » ($ns7b) ; journal : ligne apres l etat du support, avant le score, une fois ($ns7c) ; carte « $($nsC7.SubShort) » ($ns7d) ; vs ref : reference moyenne $($nsR7r.RefAvg) (129) et $($nsR7s.RefAvg) (126), autres « $($nsOt7r -join ' ') » ($ns7e) ; mesure continue : ligne $nsP1 puis $nsP2 fois, suffixe $nsH1 puis $nsH2 fois ($ns7f)"

# NS8 : avec une piste critique (1.0 : 40 erreurs par tour, score 57 + 72 + 200 = 329) : « SUPPORT CRITIQUE » et le
# suffixe (11 pistes lues, 1 sans signal : ni 1 > 4 ni 1 > 0,25 x 11 = 2,75, pas de garde) ; 26 pistes sans signal
# (numeros gw 134 a 159 : 67.0 a 79.1) parmi dix saines : suffixe et ligne du journal tronques par Format-TrackList (24
# citees puis « ... (+2) »). 12.14 rc2 (garde) : 26 > 4 sur 36 pistes lues : « SUPPORT À SURVEILLER  -  10/10 pistes
# propres, mais trop… » au lieu de « SUPPORT SAIN », ligne « leur nombre » du journal au lieu de l autre
Reset-State; $nsT8 = New-NsTracks; $nsT8[2] = @((New-Rev 57.0 1.511 2.025 40), (New-Rev 57.0 1.511 2.025 40), (New-Rev 57.0 1.511 2.025 40))
$script:FakeScp[$script:AlignTmp] = $nsT8
$null = Invoke-AlignAnalysis; $nsR8 = $script:LastRes
$nsH8 = "SUPPORT CRITIQUE  -  1 piste(s) en erreur : 1.0 (40 err/tour)   ->  dump flux immédiat conseillé" + ($nsKSuf -f '1', '79.1')
$ns8a = ([string]$nsR8.HealthText -ceq $nsH8 -and $nsR8.Health -eq 2 -and (@($nsR8.CritKeys) -join ',') -ceq '1.0' -and [int]$nsR8.NTracks -eq 10 -and [string]$nsR8.Worst -ceq '1.0' -and $nsR8.Score -eq 329 -and (@($nsR8.NoSigKeys) -join ',') -ceq '79.1')
Reset-State; $nsT8b = Get-TrackSet 10 1.511 2.025; foreach ($i in 134..159) { $nsT8b[$i] = New-NsTrack }
$script:FakeScp[$script:AlignTmp] = $nsT8b
$null = Invoke-AlignAnalysis; $nsR8b = $script:LastRes
$nsList8 = (@(67..78 | ForEach-Object { "$_.0"; "$_.1" }) -join ', ') + ' ... (+2)'
$ns8b = ([string]$nsR8b.HealthText -ceq (($nsKMany -f '10', '10') + ($nsKSuf -f '26', $nsList8)) -and $nsR8b.Health -eq 1 -and $nsR8b.NoSigMany -eq $true -and @($script:RLog) -ccontains ($nsKLineMany -f '26', $nsList8) -and (Get-NsLineCount) -eq 1 -and
         @($nsR8b.NoSigKeys).Count -eq 26 -and $nsR8b.Avg -eq 129 -and -not $nsR8.NoSigMany -and @($nsR8.CritKeys).Count -eq 1)
Chk 'NS8' ($ns8a -and $ns8b) "avec une piste critique : « $(Get-Short ([string]$nsR8.HealthText) 150) », pire piste $($nsR8.Worst) a $($nsR8.Score) (329) ($ns8a) ; 26 pistes sans signal : suffixe et ligne du journal tronques, $(@($nsR8b.NoSigKeys).Count) cles ($ns8b)"

# NS9 : toutes les pistes sans signal (0.0, 0.1, 1.0) : ni « SAIN » ni « CRITIQUE » : Health 1, Res.NoFormat, texte
# « AUCUNE PISTE FORMATÉE RECONNUE  -  3 piste(s) lue(s)… » sans suffixe, aucune piste jugee, branche « Aucune piste
# analysable » du score ; carte : titre « AUCUNE PISTE FORMATÉE », ligne « aucune piste formatée reconnue ». 12.14 rc2
# (garde) : 3 > 0,25 x 3 : l etat reste celui de NoFormat (pas de NoSigMany) ; 3 pistes lues, pas plus de
# NoSignalMaxTracks : la ligne du journal reste celle d origine, seule (NS27 : au-dela, la variante)
Reset-State; $script:FakeScp[$script:AlignTmp] = @{ 0 = (New-NsTrack); 1 = (New-NsTrack); 2 = (New-NsTrack) }
$nsE9 = ''
try { $null = Invoke-AlignAnalysis } catch { $nsE9 = "$($_.Exception.Message)" }
$nsR9 = $script:LastRes; $nsH9 = $nsKNone -f '3'
$nsR9.At = [datetime]::new(2026, 12, 11, 11, 0, 0)
$nsC9 = Get-QualityCardModel @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $nsR9.At; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 2; RunText = ''; Res = $nsR9 }
$ns9 = (-not $nsE9 -and $nsR9 -and $nsR9.Health -eq 1 -and $nsR9.NoFormat -eq $true -and [string]$nsR9.HealthText -ceq $nsH9 -and [int]$nsR9.NTracks -eq 0 -and $nsR9.Count -eq 0 -and [string]$nsR9.ScoreText -ceq 'Aucune piste analysable' -and
        (@($nsR9.NoSigKeys) -join ',') -ceq '0.0,0.1,1.0' -and @($nsR9.CritKeys).Count -eq 0 -and @($script:RLog) -ccontains "Mesure : $nsH9" -and @($script:RLog) -ccontains ($nsKLine -f '3', '0.0, 0.1, 1.0') -and (Get-NsLineCount) -eq 1 -and -not $nsR9.NoSigMany -and
        (Get-QualStateTitle $nsR9) -ceq $nsKTitle -and [string]$nsC9.State -ceq $nsKTitle -and [string]$nsC9.SubShort -ceq ($nsKCardNone + ' · 11:00') -and [string]$nsC9.Level -ceq 'Aucune piste analysable' -and [string]$nsC9.StateIcon -ceq 'h1')
Chk 'NS9' $ns9 "toutes sans signal : Health $($nsR9.Health), « $(Get-Short ([string]$nsR9.HealthText) 90) », score « $($nsR9.ScoreText) »$(if ($nsE9) { ' ; erreur : ' + $nsE9 }) ; carte : « $($nsC9.State) », « $($nsC9.SubShort) »"

# NS10 : piste protegee d un IPF qui se lit sans signal (scenario de TE18, 0.1 remplacee) : traitement d avant. « NON
# JUGÉE, protégée (IPF) », score affiche, etat du support de TE18 sans suffixe, pas de ligne « sans signal », score moyen
# avec elle (5 x 125 + 4 x 145 + 60 661) / 10 = 6 186,6 -> 6 187, pire piste jugee 145
$nsT10 = @{}; foreach ($k in @($trP.Keys)) { $nsT10[$k] = $trP[$k] }; $nsT10[1] = New-NsTrack
$nsR10 = Invoke-PtMeasure (New-PtMem) 'A>0' 0 $nsT10; $nsRw10 = @(Get-NsRow '0.1')
$ns10 = ([string]$nsR10.HealthText -ceq $ptSain -and $nsR10.Health -eq 0 -and (@($nsR10.ProtKeys) -join ',') -ceq '0.1' -and -not $nsR10.ContainsKey('NoSigKeys') -and -not $nsR10.NoFormat -and [int]$nsR10.NTracks -eq 9 -and
         $nsR10.Avg -eq 6187 -and $nsR10.Score -eq 145 -and @($script:RLog) -ccontains $ptLine -and (Get-NsLineCount) -eq 0 -and $nsRw10.Count -eq 1 -and [string]$nsRw10[0].SubItems[1].Text -ceq 'NON JUGÉE, protégée (IPF)' -and
         [string]$nsRw10[0].SubItems[6].Text -ceq ('{0:N0}' -f 60661) -and -not $nsRw10[0].Tag.ContainsKey('NoSig') -and [int]$script:AlignLast['0.1'].Score -eq 60661)
$script:LastTargetWrites = $null
Chk 'NS10' $ns10 "piste protegee d un IPF sans signal : « $(Get-Short ([string]$nsR10.HealthText) 100) », score moyen $($nsR10.Avg) (6187), pire $($nsR10.Score) (145), ligne « $(if ($nsRw10.Count) { $nsRw10[0].SubItems[1].Text }) »"

# NS14 : scenario de NS10, mesure jugee pour le lecteur cible (plan du bouchon de M3 : exces 60 ns, gain 2) : la piste
# protegee sans signal garde son asymetrie attendue, comme avant le lot. 0.1 : R3 1,56, R4 2,07, cellule 2 000 ns, sans
# Gs : attendue 2 x 60 / 2 000 = 0,060 ; ecart mesure - attendue (0,06 + 0,07) - 0,060 = 0,070 ; tete 1 ; cases
# « Attendue » et « Ecart » +0,060 et +0,070 ; les dix pistes portent l attendue ; ni cle ni ligne « sans signal »
Reset-State; $chkAlTarget.Checked = $true
$script:M3Plan = @{ On = $true; Why = ''; Tgt = 'BETA'; Src = '0'; Excess = @{ 0 = @(60); 1 = @(60) }; Gain = @{ 0 = 2.0; 1 = 2.0 }; Text = 'Mesure jugée pour une lecture par le lecteur cible BETA : (texte du plan).' }
$nsE14 = ''; $nsR14 = $null
try { $nsR14 = Invoke-PtMeasure (New-PtMem) 'A>0' 0 $nsT10 } catch { $nsE14 = "$($_.Exception.Message)" }
$chkAlTarget.Checked = $false; $script:LastTargetWrites = $null
$nsRw14 = @(Get-NsRow '0.1'); $nsM14 = if ($nsRw14.Count) { $nsRw14[0].Tag.M } else { $null }
$nsX14 = @(('{0:+0.000;-0.000;0.000}' -f 0.06), ('{0:+0.000;-0.000;0.000}' -f 0.07))
$ns14 = (-not $nsE14 -and $nsR14 -and $nsM14 -and $nsM14.NoSignal -and (Test-NearX $nsM14.AsymExp 0.06) -and (Test-NearX $nsM14.AsymGap 0.07) -and [string]$nsM14.AsymHead -ceq '1' -and
         $nsRw14[0].SubItems.Count -eq 14 -and [string]$nsRw14[0].SubItems[10].Text -ceq $nsX14[0] -and [string]$nsRw14[0].SubItems[11].Text -ceq $nsX14[1] -and
         [string]$nsRw14[0].SubItems[1].Text -ceq 'NON JUGÉE, protégée (IPF)' -and @(@($lvAl.Items) | Where-Object { $null -ne $_.Tag.M.AsymExp }).Count -eq 10 -and
         (@($nsR14.ProtKeys) -join ',') -ceq '0.1' -and -not $nsR14.ContainsKey('NoSigKeys') -and (Get-NsLineCount) -eq 0)
Chk 'NS14' $ns14 "piste protegee sans signal, mesure jugee pour le lecteur cible : attendue $(if ($nsM14) { $nsM14.AsymExp }) (0,060), ecart $(if ($nsM14) { $nsM14.AsymGap }) (0,070), tete $(if ($nsM14) { $nsM14.AsymHead }) (1), cases « $(if ($nsRw14.Count -and $nsRw14[0].SubItems.Count -ge 12) { $nsRw14[0].SubItems[10].Text + ' ' + $nsRw14[0].SubItems[11].Text }) »$(if ($nsE14) { ' ; erreur : ' + $nsE14 })"
# NS15 : toutes les pistes sans signal sauf la piste protegee 0.1 (40 erreurs par tour, formatee) : pas « AUCUNE PISTE
# FORMATÉE » ; 0/0 piste jugee, suffixe des pistes protegees puis celui des 9 pistes sans signal ; carte : compte des
# pistes protegees garde. 12.14 rc2 (garde) : 9 > 4 sur 10 pistes lues : etat « SUPPORT À SURVEILLER  -  0/0 pistes
# propres, mais trop… » (Health 1, NoSigMany) au lieu de la branche « SAIN » ; carte : titre « SUPPORT À SURVEILLER »,
# suffixe « 9 piste(s) sans signal : lecture à confirmer ». 12.14 (version finale, adapte a dessein) : aucune piste
# jugee : texte « aucune piste jugée hors des pistes protégées, et trop… » au lieu de « 0/0 pistes propres, mais trop… »,
# carte « aucune piste jugée, … » ; etat inchange
Reset-State
$nsT15 = @{}; foreach ($i in 0..9) { $nsT15[$i] = New-NsTrack }; $nsT15[1] = $trP[1]
$nsE15 = ''; $nsR15 = $null
try { $nsR15 = Invoke-PtMeasure (New-PtMem) 'A>0' 0 $nsT15 } catch { $nsE15 = "$($_.Exception.Message)" }
$script:LastTargetWrites = $null
$nsL15 = '0.0, 1.0, 1.1, 2.0, 2.1, 3.0, 3.1, 4.0, 4.1'
$nsKMany0 = "SUPPORT À SURVEILLER  -  aucune piste jugée hors des pistes protégées, et trop de pistes sans signal pour dire le support sain : face ou zone jamais formatée, ou lecture en défaut (tête encrassée, lecteur en panne)   ->  nettoyer la tête et relire"
$nsKSain0 = "SUPPORT SAIN  -  aucune piste jugée hors des pistes protégées contre la copie"
$nsH15 = $nsKMany0 + " ; 1 piste(s) protégée(s) contre la copie de l'image IPF, non jugée(s) : 0.1" + ($nsKSuf -f '9', $nsL15)
$ns15 = $false; $nsC15 = $null
if ($nsR15) {
    $nsR15.At = [datetime]::new(2026, 12, 11, 11, 0, 0)
    $nsC15 = Get-QualityCardModel @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $nsR15.At; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 5; RunText = ''; Res = $nsR15 }
    $ns15 = (-not $nsE15 -and $nsR15.Health -eq 1 -and $nsR15.NoSigMany -eq $true -and -not $nsR15.NoFormat -and [string]$nsR15.HealthText -ceq $nsH15 -and [int]$nsR15.NTracks -eq 0 -and (@($nsR15.ProtKeys) -join ',') -ceq '0.1' -and
             @($nsR15.NoSigKeys).Count -eq 9 -and (Get-QualStateTitle $nsR15) -ceq 'SUPPORT À SURVEILLER' -and [string]$nsC15.State -ceq 'SUPPORT À SURVEILLER' -and
             [string]$nsC15.SubShort -ceq ('aucune piste jugée, 1 piste(s) protégée(s) (IPF) non jugée(s)' + ($nsKCardMany -f '9') + ' · 11:00'))
}
Chk 'NS15' $ns15 "toutes sans signal sauf une piste protegee : Health $(if ($nsR15) { $nsR15.Health }), « $(if ($nsR15) { Get-Short ([string]$nsR15.HealthText) 160 }) » ; carte « $(if ($nsC15) { $nsC15.SubShort }) »$(if ($nsE15) { ' ; erreur : ' + $nsE15 })"
# NS16 : une piste illisible (0.0, jitter NaN) et deux pistes sans signal (0.1, 1.0) : la piste illisible reste en
# erreur : « SUPPORT CRITIQUE  -  1 piste(s) en erreur : 0.0 (illisible) … » et le suffixe des deux pistes sans signal,
# pas « AUCUNE PISTE FORMATÉE », 1 piste jugee ; ligne du journal des pistes sans signal ; titre de la carte CRITIQUE.
# 12.14 rc2 (garde) : 2 > 0,25 x 3 = 0,75 : etat inchange (pas de NoSigMany), ligne « leur nombre » du journal
Reset-State
$script:FakeScp[$script:AlignTmp] = @{ 0 = @((New-Rev ([double]::NaN) 1.5 2.0 0 0 2000.0), (New-Rev ([double]::NaN) 1.5 2.0 0 0 2000.0), (New-Rev ([double]::NaN) 1.5 2.0 0 0 2000.0)); 1 = (New-NsTrack); 2 = (New-NsTrack) }
$nsE16 = ''
try { $null = Invoke-AlignAnalysis } catch { $nsE16 = "$($_.Exception.Message)" }
$nsR16 = $script:LastRes
$nsH16 = "SUPPORT CRITIQUE  -  1 piste(s) en erreur : 0.0 (illisible)   ->  dump flux immédiat conseillé" + ($nsKSuf -f '2', '0.1, 1.0')
$ns16 = (-not $nsE16 -and $nsR16 -and $nsR16.Health -eq 2 -and -not $nsR16.NoFormat -and [string]$nsR16.HealthText -ceq $nsH16 -and [int]$nsR16.NTracks -eq 1 -and [int]$nsR16.Bad -eq 1 -and
         (@($nsR16.CritKeys) -join ',') -ceq '0.0' -and (@($nsR16.NoSigKeys) -join ',') -ceq '0.1,1.0' -and @($script:RLog) -ccontains ($nsKLineMany -f '2', '0.1, 1.0') -and (Get-NsLineCount) -eq 1 -and -not $nsR16.NoSigMany -and
         (Get-QualStateTitle $nsR16) -ceq 'SUPPORT CRITIQUE')
Chk 'NS16' $ns16 "une piste illisible et deux sans signal : Health $(if ($nsR16) { $nsR16.Health }), « $(if ($nsR16) { Get-Short ([string]$nsR16.HealthText) 150 }) »$(if ($nsE16) { ' ; erreur : ' + $nsE16 })"

# NS11 : mesure jugee pour le lecteur cible (plan du bouchon de M3 : exces 60 ns, gain 2, attendue 0,060) : 0.0 et 1.0
# (ecarts +0,016 et +0,018), 0.1 (+0,021 et +0,023), 1.1 sans signal. Ecart juge (AsymDev) : tete 0 0,014 + 0,012 = 0,026
# (score 57 + 52 = 109), tete 1 0,009 + 0,007 = 0,016 (57 + 32 = 89) ; 1.1 : ni attendue ni tete, cases « - ». Tendance de
# la tete 1 sans elle : 0,016 ; avec elle (0,03 + 0,04 = 0,07) : mediane (0,016 + 0,07) / 2 = 0,043, 0.1 a 57 + 86 = 143.
# Score moyen (109 + 89 + 109) / 3 = 102,3 -> 102
Reset-State; $chkAlTarget.Checked = $true
$script:M3Plan = @{ On = $true; Why = ''; Tgt = 'BETA'; Src = '0'; Excess = @{ 0 = @(60); 1 = @(60) }; Gain = @{ 0 = 2.0; 1 = 2.0 }; Text = 'Mesure jugée pour une lecture par le lecteur cible BETA : (texte du plan).' }
$nsT11 = @{ 0 = (New-TrackX 0.016 0.018); 1 = (New-TrackX 0.021 0.023); 2 = (New-TrackX 0.016 0.018); 3 = (New-NsTrack) }
$script:FakeScp[$script:AlignTmp] = $nsT11
$nsE11 = ''
try { $null = Invoke-AlignAnalysis } catch { $nsE11 = "$($_.Exception.Message)" }
$chkAlTarget.Checked = $false
$nsR11 = $script:LastRes; $nsRw11 = @(Get-NsRow '1.1'); $nsM11 = if ($nsRw11.Count) { $nsRw11[0].Tag.M } else { $null }
$ns11 = (-not $nsE11 -and $nsR11 -and $lvAl.Columns.Count -eq 14 -and $nsRw11.Count -eq 1 -and $nsRw11[0].SubItems.Count -eq 14 -and (@(6, 8, 10, 11 | ForEach-Object { [string]$nsRw11[0].SubItems[$_].Text }) -join ' ') -ceq '- - - -' -and
         $nsM11 -and -not $nsM11.ContainsKey('AsymExp') -and -not $nsM11.ContainsKey('AsymHead') -and -not $nsM11.ContainsKey('AsymJudge') -and @(@($lvAl.Items) | Where-Object { $null -ne $_.Tag.M.AsymExp }).Count -eq 3 -and
         [int]$script:AlignLast['0.0'].Score -eq 109 -and [int]$script:AlignLast['1.0'].Score -eq 109 -and [int]$script:AlignLast['0.1'].Score -eq 89 -and [int]$script:AlignLast['1.1'].Score -eq 9999 -and $nsR11.Avg -eq 102 -and $nsR11.Score -eq 109 -and
         [string]$nsR11.AsymFor.Target -ceq 'BETA' -and (@($nsR11.NoSigKeys) -join ',') -ceq '1.1' -and $nsR11.Health -eq 0)
Chk 'NS11' $ns11 "mesure jugee pour le lecteur cible avec 1.1 sans signal : attendue sur $(@(@($lvAl.Items) | Where-Object { $null -ne $_.Tag.M.AsymExp }).Count) pistes (3), scores $($script:AlignLast['0.0'].Score), $($script:AlignLast['0.1'].Score) et $($script:AlignLast['1.0'].Score) (109, 89, 109), moyenne $($nsR11.Avg) (102)$(if ($nsE11) { ' ; erreur : ' + $nsE11 })"

# NS12 : vraie Show-WriteCheckTable (controle apres ecriture, 170, inchange) : une piste ECRITE qui se relit comme du
# bruit est une ecriture ratee. Dix pistes a 0,036 (129) dont 1.1 remplacee par la piste sans signal : « CRITIQUE »,
# score 60 661, pire piste ; score moyen (9 x 129 + 60 661) / 10 = 6 182,2 -> 6 182 ; resume de l asymetrie avec elle :
# 10 pistes positives, mediane 0,036, part 2 000 x (9 x 0,036 + 0,13) / 10 = 90,8 -> 91 ; aucune mention « sans signal »
Reset-State
$nsSt = @{}; foreach ($i in 0..9) { $nsSt["$([math]::Floor($i / 2)).$($i % 2)"] = Get-TrackMetrics (New-Track 1.511 2.025) }
$nsSt['1.1'] = Get-TrackMetrics (New-NsTrack)
$nsE12 = ''
try { $null = Show-WriteCheckTable @{ State = $nsSt; Rewrites = @{}; Retries = @{}; Ignore = $null; SrcWeak = $null } } catch { $nsE12 = "$($_.Exception.Message)" }
$nsR12 = $script:LastRes; $nsRw12 = @(Get-NsRow '1.1')
# Fonctions de 170, sauf les trois qui decident d une piste perdue sur la copie d un original (12.15 rc3 : essais M3 et M7 de logic-controle-copie)
$ns170 = @((Get-Ast (Join-Path $mods '170-fn-controle-ecriture.ps1')).FindAll({ param($x) $x -is $tFn }, $false) | Where-Object { @('Test-RepIgnored', 'Get-RepUncompared', 'Get-ContentCmpSummary') -cnotcontains $_.Name } | ForEach-Object { $_.Extent.Text }) -join "`n"
$ns12 = (-not $nsE12 -and $nsSt['1.1'].NoSignal -eq $true -and $nsRw12.Count -eq 1 -and [string]$nsRw12[0].SubItems[1].Text -ceq 'CRITIQUE' -and [string]$nsRw12[0].Tag.State -ceq 'h2' -and [string]$nsRw12[0].SubItems[6].Text -ceq ('{0:N0}' -f 60661) -and
         $nsR12.Count -eq 10 -and $nsR12.Avg -eq 6182 -and $nsR12.Score -eq 60661 -and [string]$nsR12.Worst -ceq '1.1' -and [string]$nsR12.AsymText -ceq ($kPos -f '10', '10', '0,036', '91') -and
         @(@($lvAl.Items) | Where-Object { [string]$_.SubItems[1].Text -like '*SIGNAL*' -or $_.Tag.ContainsKey('NoSig') }).Count -eq 0 -and @($script:RLog | Where-Object { $_ -like '*sans signal*' }).Count -eq 0 -and
         $ns170.Contains('function Show-WriteCheckTable') -and -not $ns170.Contains('NoSignal') -and -not $ns170.Contains('NoSig'))
Chk 'NS12' $ns12 "controle apres ecriture : 1.1 relue sans signal « $(if ($nsRw12.Count) { $nsRw12[0].SubItems[1].Text }) », pire piste $($nsR12.Worst) a $($nsR12.Score), score moyen $($nsR12.Avg) (6182), resume « $(Get-Short ([string]$nsR12.AsymText) 60) » (91 points)$(if ($nsE12) { ' ; erreur : ' + $nsE12 }) ; 170 ne lit pas la cle, hors pistes perdues d une copie"

# NS13 : cles de la table I18n (011), textes anglais sans accent, place des valeurs gardee ; couleur au journal (vraie
# Get-LogColor) : « AUCUNE PISTE FORMATÉE RECONNUE » en avertissement, « SUPPORT SAIN … ; 1 piste(s) sans signal … » en
# vert, ligne d explication en avertissement (motif « non jugée »), en francais puis en anglais
$nsKeys = @('SANS SIGNAL', $nsKSuf, $nsKNone, $nsKLine, $nsKCard, $nsKCardNone, $nsKTitle)
$nsMiss = @($nsKeys | Where-Object { -not $script:I18n.ContainsKey($_) })
$nsEn = @($nsKeys | ForEach-Object { [string]$script:I18n[$_] })
$script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
$nsCols = @()
foreach ($nsLang in 'fr', 'en') {
    $script:Lang = $nsLang
    $nsCols += [string](Get-LogColor ((T "Mesure : {0}") -f ((T $nsKNone) -f '3')))
    $nsCols += [string](Get-LogColor ((T "Mesure : {0}") -f (((T $nsKSain) -f '10', '10') + ((T $nsKSuf) -f '1', '79.1'))))
    $nsCols += [string](Get-LogColor ((T $nsKLine) -f '1', '79.1'))
}
$script:Lang = 'fr'
$ns13 = ($nsMiss.Count -eq 0 -and $nsKLine.StartsWith('Mesure : ') -and @($nsEn | Where-Object { $_ -match '[éèêàçùÉÈÊÀÇ]' -or -not $_ }).Count -eq 0 -and $nsEn[0] -ceq 'NO SIGNAL' -and $nsEn[2].StartsWith('NO FORMATTED TRACK RECOGNISED  -  {0} track(s)') -and
         $nsEn[1].Contains('{0}') -and $nsEn[1].Contains('{1}') -and $nsEn[3].StartsWith('Measurement: {0} track(s) with no signal') -and $nsEn[3].Contains('{1}') -and ($nsCols -join ' ') -ceq 'warn ok warn warn ok warn')
Chk 'NS13' $ns13 "cles absentes de la table I18n : $($nsMiss.Count) ; anglais : « $(Get-Short $nsEn[2] 60) » ; couleur au journal, francais puis anglais : $($nsCols -join ' ') (warn ok warn, deux fois)"
$script:LastTargetWrites = $null; $script:AlignLoop = $false; $chkAlTarget.Checked = $false

# ---------------------------------------------------------------- NS17 a NS24 : garde de l etat du support (12.14 rc2)
"--- NS17 a NS24 : garde de l etat du support, pistes sans signal trop nombreuses (12.14 rc2)"
# Regle (040, 190) : garde si pistes sans signal > 0 et (leur nombre > NoSignalMaxTracks = 4 ou leur nombre > 0,25 x
# pistes lues) ; ordre : erreur, marginale, toutes sans signal (NoFormat), garde, sain. Pistes saines : 1,511 et 2,025,
# jitter 57 (score 129) ; pistes sans signal : New-NsTrack (score 60 661, jamais compte). Attendus calcules a la main
function Invoke-NsMeasure($t) {
    Reset-State; $script:LastTargetWrites = $null; $chkAlTarget.Checked = $false
    $script:FakeScp[$script:AlignTmp] = $t
    $e = ''
    try { $null = Invoke-AlignAnalysis } catch { $e = "$($_.Exception.Message)" }
    return @{ R = $script:LastRes; E = $e }
}
function Get-NsCard($r) {
    $r.At = [datetime]::new(2026, 12, 11, 11, 0, 0)
    return Get-QualityCardModel @{ State = 'result'; Kind = 'measure'; Reason = ''; At = $r.At; Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 80; RunText = ''; Res = $r }
}
function Get-NsExact([string]$line) { return @($script:RLog | Where-Object { $_ -ceq $line }).Count }
$script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }

# NS17 : bornes du nombre. 16 pistes lues (12 saines, numeros gw 12 a 15 sans signal : 6.0 a 7.1) : 4 > 4 faux, 4 >
# 0,25 x 16 = 4,0 faux : « SUPPORT SAIN  -  12/12 … » et le suffixe, ligne d origine du journal. 20 pistes lues (15
# saines, gw 15 a 19 : 7.1 a 9.1) : 5 > 4 vrai (5 > 0,25 x 20 = 5,0 faux) : garde, « 15/15 pistes propres, mais … »
$t17a = Get-TrackSet 12 1.511 2.025; foreach ($i in 12..15) { $t17a[$i] = New-NsTrack }
$x17a = Invoke-NsMeasure $t17a; $r17a = $x17a.R
$l17a = '6.0, 6.1, 7.0, 7.1'
$ok17a = (-not $x17a.E -and $r17a -and [string]$r17a.HealthText -ceq (($nsKSain -f '12', '12') + ($nsKSuf -f '4', $l17a)) -and $r17a.Health -eq 0 -and -not $r17a.NoSigMany -and
          (Get-NsExact ($nsKLine -f '4', $l17a)) -eq 1 -and (Get-NsLineCount) -eq 1 -and [int]$r17a.NTracks -eq 12)
$t17b = Get-TrackSet 15 1.511 2.025; foreach ($i in 15..19) { $t17b[$i] = New-NsTrack }
$x17b = Invoke-NsMeasure $t17b; $r17b = $x17b.R
$l17b = '7.1, 8.0, 8.1, 9.0, 9.1'
$ok17b = (-not $x17b.E -and $r17b -and [string]$r17b.HealthText -ceq (($nsKMany -f '15', '15') + ($nsKSuf -f '5', $l17b)) -and $r17b.Health -eq 1 -and $r17b.NoSigMany -eq $true -and -not $r17b.NoFormat -and
          (Get-NsExact ($nsKLineMany -f '5', $l17b)) -eq 1 -and (Get-NsLineCount) -eq 1 -and [int]$r17b.NTracks -eq 15 -and $r17b.Avg -eq 129)
Chk 'NS17' ($ok17a -and $ok17b) "4 sans signal sur 16 : « $(if ($r17a) { Get-Short ([string]$r17a.HealthText) 60 }) » ($ok17a)$(if ($x17a.E) { ' ; erreur : ' + $x17a.E }) ; 5 sur 20 : « $(if ($r17b) { Get-Short ([string]$r17b.HealthText) 90 }) » ($ok17b)$(if ($x17b.E) { ' ; erreur : ' + $x17b.E })"

# NS18 : bornes de la part. 4 pistes lues (0.0, 0.1, 1.0 saines, 1.1 sans signal) : 1 > 4 faux, 1 > 0,25 x 4 = 1,0
# faux : sain. 3 pistes lues (0.0, 0.1 saines, 1.0 sans signal) : 1 > 0,25 x 3 = 0,75 vrai : garde, « 2/2 … »
$t18a = Get-TrackSet 3 1.511 2.025; $t18a[3] = New-NsTrack
$x18a = Invoke-NsMeasure $t18a; $r18a = $x18a.R
$ok18a = (-not $x18a.E -and $r18a -and [string]$r18a.HealthText -ceq (($nsKSain -f '3', '3') + ($nsKSuf -f '1', '1.1')) -and $r18a.Health -eq 0 -and -not $r18a.NoSigMany -and (Get-NsExact ($nsKLine -f '1', '1.1')) -eq 1)
$t18b = Get-TrackSet 2 1.511 2.025; $t18b[2] = New-NsTrack
$x18b = Invoke-NsMeasure $t18b; $r18b = $x18b.R
$ok18b = (-not $x18b.E -and $r18b -and [string]$r18b.HealthText -ceq (($nsKMany -f '2', '2') + ($nsKSuf -f '1', '1.0')) -and $r18b.Health -eq 1 -and $r18b.NoSigMany -eq $true -and (Get-NsExact ($nsKLineMany -f '1', '1.0')) -eq 1 -and (Get-NsLineCount) -eq 1)
Chk 'NS18' ($ok18a -and $ok18b) "1 sans signal sur 4 : « $(if ($r18a) { Get-Short ([string]$r18a.HealthText) 60 }) » ($ok18a) ; 1 sur 3 : « $(if ($r18b) { Get-Short ([string]$r18b.HealthText) 90 }) » ($ok18b)"

# NS19 : une tete entiere sans signal (cylindres 0 a 9 ; tete 0 saine, tete 1 sans signal) : 20 pistes lues, 10 sans
# signal (10 > 4) : Health 1, NoSigMany, pas NoFormat (10 pistes jugees), « 10/10 pistes propres, mais … » et le suffixe
# des 10 pistes ; score moyen et pire piste sur la tete 0 : 129 ; resume de l asymetrie sur les 10 pistes jugees (part
# 2 000 x 0,036 = 72) ; carte : titre « SUPPORT À SURVEILLER », icone h1, « 10/10 pistes propres, 10 piste(s) sans
# signal : lecture à confirmer » ; journal : etat en « warn » (francais, anglais), variante « leur nombre » une fois
# et en « warn », l autre absente ; en-tete de l export (vraie Get-AlignTableExport) : « État du support » = l etat
$t19 = @{}; foreach ($c in 0..9) { $t19[2 * $c] = New-Track 1.511 2.025; $t19[2 * $c + 1] = New-NsTrack }
$l19 = (@(0..9 | ForEach-Object { "$_.1" }) -join ', ')
$H19 = ($nsKMany -f '10', '10') + ($nsKSuf -f '10', $l19)
$x19 = Invoke-NsMeasure $t19; $r19 = $x19.R
$ok19a = (-not $x19.E -and $r19 -and [string]$r19.HealthText -ceq $H19 -and $r19.Health -eq 1 -and $r19.NoSigMany -eq $true -and -not $r19.NoFormat -and [int]$r19.NTracks -eq 10 -and $r19.Count -eq 10 -and
          $r19.Avg -eq 129 -and $r19.Score -eq 129 -and [string]$r19.Worst -match '^\d\.0$' -and @($r19.CritKeys).Count -eq 0 -and @($r19.WatchKeys).Count -eq 0 -and @($r19.NoSigKeys).Count -eq 10 -and
          [string]$r19.AsymText -ceq ($kPos -f '10', '10', '0,036', '72'))
$c19 = if ($r19) { Get-NsCard $r19 } else { $null }
$ok19b = ($c19 -and (Get-QualStateTitle $r19) -ceq 'SUPPORT À SURVEILLER' -and [string]$c19.State -ceq 'SUPPORT À SURVEILLER' -and [string]$c19.StateIcon -ceq 'h1' -and
          [string]$c19.SubShort -ceq ('10/10 pistes propres' + ($nsKCardMany -f '10') + ' · 11:00'))
$ok19c = ((Get-NsExact "Mesure : $H19") -eq 1 -and (Get-NsExact ($nsKLineMany -f '10', $l19)) -eq 1 -and (Get-NsLineCount) -eq 1 -and (Get-NsExact ($nsKLine -f '10', $l19)) -eq 0)
$cols19 = @(); $en19 = ''
foreach ($nsLang in 'fr', 'en') {
    $script:Lang = $nsLang
    $hl19 = (T "Mesure : {0}") -f (((T $nsKMany) -f '10', '10') + ((T $nsKSuf) -f '10', $l19))
    if ($nsLang -eq 'en') { $en19 = $hl19 }
    $cols19 += [string](Get-LogColor $hl19)
    $cols19 += [string](Get-LogColor ((T $nsKLineMany) -f '10', $l19))
}
$script:Lang = 'fr'
$ok19d = (($cols19 -join ' ') -ceq 'warn warn warn warn' -and $en19.StartsWith('Measurement: MEDIA TO WATCH  -  10/10 clean tracks, but too many tracks with no signal'))
$ok19e = $false
if ($r19) {
    $v19 = $script:QualView; $v19.State = 'result'; $v19.Kind = 'measure'; $v19.Reason = ''; $v19.At = $r19.At; $v19.Has = $true; $v19.Res = $r19
    $hm19 = Get-HeadMap (Get-AlignTableExport)
    $ok19e = ([string]$hm19['État du support'] -ceq $H19)
}
Chk 'NS19' ($ok19a -and $ok19b -and $ok19c -and $ok19d -and $ok19e) "tete 1 sans signal : « $(if ($r19) { Get-Short ([string]$r19.HealthText) 100 }) », jugees $(if ($r19) { $r19.NTracks }), moyenne $(if ($r19) { $r19.Avg }), pire $(if ($r19) { $r19.Worst })$(if ($x19.E) { ' ; erreur : ' + $x19.E }) ($ok19a) ; carte « $(if ($c19) { $c19.State }) », « $(if ($c19) { $c19.SubShort }) » ($ok19b) ; journal ($ok19c) ; couleurs $($cols19 -join ' ') (warn x4) ($ok19d) ; export ($ok19e)"

# NS20 : garde et piste en erreur : dix pistes dont 1.0 a 40 erreurs par tour, gw 10 a 14 sans signal (5.0 a 7.0) : 5 > 4
# sur 15 lues, mais l etat reste « SUPPORT CRITIQUE  -  1 piste(s) en erreur : 1.0 (40 err/tour) … » et le suffixe, pas
# de NoSigMany ; journal : variante « leur nombre » seule. Garde et piste marginale (1.0 a 10 erreurs par tour,
# niveau 1) : texte marginal d origine « 1/10 piste(s) marginale(s) : 1.0 ». 12.14 (version finale, adapte a dessein) :
# carte avec le suffixe « , 5 piste(s) sans signal : lecture à confirmer » (Res.NoSigTooMany), comme le journal, sous
# l etat CRITIQUE comme sous l etat marginal (avant : suffixe neutre « non jugée(s) »)
$l20 = '5.0, 5.1, 6.0, 6.1, 7.0'
$t20 = Get-TrackSet 10 1.511 2.025; $t20[2] = @((New-Rev 57.0 1.511 2.025 40), (New-Rev 57.0 1.511 2.025 40), (New-Rev 57.0 1.511 2.025 40)); foreach ($i in 10..14) { $t20[$i] = New-NsTrack }
$x20 = Invoke-NsMeasure $t20; $r20 = $x20.R
$ok20a = (-not $x20.E -and $r20 -and [string]$r20.HealthText -ceq ("SUPPORT CRITIQUE  -  1 piste(s) en erreur : 1.0 (40 err/tour)   ->  dump flux immédiat conseillé" + ($nsKSuf -f '5', $l20)) -and $r20.Health -eq 2 -and -not $r20.NoSigMany -and
          (Get-NsExact ($nsKLineMany -f '5', $l20)) -eq 1 -and (Get-NsLineCount) -eq 1 -and (Get-QualStateTitle $r20) -ceq 'SUPPORT CRITIQUE' -and $r20.NoSigTooMany -eq $true)
$c20 = if ($r20) { Get-NsCard $r20 } else { $null }
$ok20a = ($ok20a -and $c20 -and [string]$c20.State -ceq 'SUPPORT CRITIQUE' -and [string]$c20.SubShort -ceq ('1 piste(s) en erreur : 1.0' + ($nsKCardMany -f '5') + ' · 11:00'))
$t20b = Get-TrackSet 10 1.511 2.025; $t20b[2] = @((New-Rev 57.0 1.511 2.025 10), (New-Rev 57.0 1.511 2.025 10), (New-Rev 57.0 1.511 2.025 10)); foreach ($i in 10..14) { $t20b[$i] = New-NsTrack }
$x20b = Invoke-NsMeasure $t20b; $r20b = $x20b.R
$c20b = if ($r20b) { Get-NsCard $r20b } else { $null }
$ok20b = (-not $x20b.E -and $r20b -and [string]$r20b.HealthText -ceq ("SUPPORT À SURVEILLER  -  1/10 piste(s) marginale(s) : 1.0   ->  dump flux recommandé" + ($nsKSuf -f '5', $l20)) -and $r20b.Health -eq 1 -and -not $r20b.NoSigMany -and
          (@($r20b.WatchKeys) -join ',') -ceq '1.0' -and (Get-NsExact ($nsKLineMany -f '5', $l20)) -eq 1 -and (Get-NsLineCount) -eq 1 -and
          $c20b -and [string]$c20b.State -ceq 'SUPPORT À SURVEILLER' -and [string]$c20b.SubShort -ceq ('1/10 piste(s) marginale(s) : 1.0' + ($nsKCardMany -f '5') + ' · 11:00') -and $r20b.NoSigTooMany -eq $true)
Chk 'NS20' ($ok20a -and $ok20b) "garde et piste en erreur : « $(if ($r20) { Get-Short ([string]$r20.HealthText) 90 }) », carte « $(if ($c20) { $c20.SubShort }) » ($ok20a)$(if ($x20.E) { ' ; erreur : ' + $x20.E }) ; garde et piste marginale : « $(if ($r20b) { Get-Short ([string]$r20b.HealthText) 90 }) », carte « $(if ($c20b) { $c20b.SubShort }) » ($ok20b)"

# NS21 : une seule piste jugee (0.0, saine) et deux sans signal (0.1, 1.0) : 3 pistes lues, 2 > 0,75 : NoFormat faux
# (une piste jugee), garde : « 1/1 pistes propres, mais … » ; carte « 1/1 pistes propres, 2 piste(s) sans signal :
# lecture à confirmer », titre « SUPPORT À SURVEILLER ». Tue le mutant « $nTracks -le 1 » de la branche NoFormat
$x21 = Invoke-NsMeasure @{ 0 = (New-Track 1.511 2.025); 1 = (New-NsTrack); 2 = (New-NsTrack) }; $r21 = $x21.R
$c21 = if ($r21) { Get-NsCard $r21 } else { $null }
$ok21 = (-not $x21.E -and $r21 -and -not $r21.NoFormat -and $r21.NoSigMany -eq $true -and $r21.Health -eq 1 -and [string]$r21.HealthText -ceq (($nsKMany -f '1', '1') + ($nsKSuf -f '2', '0.1, 1.0')) -and
         [int]$r21.NTracks -eq 1 -and $r21.Avg -eq 129 -and $c21 -and [string]$c21.State -ceq 'SUPPORT À SURVEILLER' -and [string]$c21.SubShort -ceq ('1/1 pistes propres' + ($nsKCardMany -f '2') + ' · 11:00'))
Chk 'NS21' $ok21 "une piste jugee et deux sans signal : « $(if ($r21) { Get-Short ([string]$r21.HealthText) 90 }) », NoFormat $(if ($r21) { [bool]$r21.NoFormat }) ; carte « $(if ($c21) { $c21.SubShort }) »$(if ($x21.E) { ' ; erreur : ' + $x21.E })"

# NS22 : seuils absents ($null) : 11 pistes lues dont 79.1 sans signal (scenario de NS7) : 1 > 0 : garde (« 10/10 pistes
# propres, mais … »), les deux seuils absents, puis chacun seul ; seuils remis : « SUPPORT SAIN » de NS7
$nsKeepMT = $script:NoSignalMaxTracks; $nsKeepMS = $script:NoSignalMaxShare
$g22 = ($nsKMany -f '10', '10') + ($nsKSuf -f '1', '79.1')
$h22 = @()
try {
    $script:NoSignalMaxTracks = $null; $script:NoSignalMaxShare = $null; $h22 += [string](Invoke-NsMeasure (New-NsTracks)).R.HealthText
    $script:NoSignalMaxShare = $nsKeepMS; $h22 += [string](Invoke-NsMeasure (New-NsTracks)).R.HealthText
    $script:NoSignalMaxTracks = $nsKeepMT; $script:NoSignalMaxShare = $null; $h22 += [string](Invoke-NsMeasure (New-NsTracks)).R.HealthText
} finally { $script:NoSignalMaxTracks = $nsKeepMT; $script:NoSignalMaxShare = $nsKeepMS }
$h22 += [string](Invoke-NsMeasure (New-NsTracks)).R.HealthText
$ok22 = ($h22.Count -eq 4 -and $h22[0] -ceq $g22 -and $h22[1] -ceq $g22 -and $h22[2] -ceq $g22 -and $h22[3] -ceq (($nsKSain -f '10', '10') + ($nsKSuf -f '1', '79.1')) -and $nsKeepMT -eq 4 -and $nsKeepMS -eq 0.25)
Chk 'NS22' $ok22 "seuils absents (les deux, NoSignalMaxTracks seul, NoSignalMaxShare seul) puis remis : $(@($h22 | ForEach-Object { Get-Short $_ 24 }) -join ' | ')"

# NS23 : mesure continue (scenario de NS19) : variante « leur nombre » du journal a la premiere passe seulement ;
# etat de la garde et son suffixe a chaque passe
Reset-State; $script:AlignLoop = $true; $script:QualView.Pass = 1; $script:FakeScp[$script:AlignTmp] = $t19
$null = Invoke-AlignAnalysis; $p23a = Get-NsExact ($nsKLineMany -f '10', $l19); $q23a = Get-NsExact "Mesure : $H19"
$script:RLog.Clear(); $script:QualView.Pass = 2
$null = Invoke-AlignAnalysis; $p23b = Get-NsLineCount; $q23b = Get-NsExact "Mesure : $H19"; $r23 = $script:LastRes
$script:AlignLoop = $false
$ok23 = ($p23a -eq 1 -and $q23a -eq 1 -and $p23b -eq 0 -and $q23b -eq 1 -and [string]$r23.HealthText -ceq $H19 -and $r23.NoSigMany -eq $true)
Chk 'NS23' $ok23 "mesure continue : variante du journal $p23a puis $p23b fois (1 puis 0) ; etat $q23a puis $q23b fois (1 et 1)"

# NS24 : cles de la garde dans la table I18n (011) : presentes, anglais non vide sans accent, emplacements gardes
$k24 = @($nsKMany, $nsKLineMany, $nsKCardMany)
$e24 = @($k24 | ForEach-Object { if ($script:I18n.ContainsKey($_)) { [string]$script:I18n[$_] } else { '' } })
$ok24 = (@($k24 | Where-Object { -not $script:I18n.ContainsKey($_) }).Count -eq 0 -and @($e24 | Where-Object { -not $_ -or $_ -match '[éèêëàâçùûôîïÉÈÊÀÇ]' }).Count -eq 0 -and
         $e24[0].Contains('{0}') -and $e24[0].Contains('{1}') -and -not $e24[0].Contains('{2}') -and $e24[0].StartsWith('MEDIA TO WATCH  -  ') -and
         $e24[1].Contains('{0}') -and $e24[1].Contains('{1}') -and -not $e24[1].Contains('{2}') -and $e24[1].StartsWith('Measurement: {0} track(s) with no signal') -and
         $e24[2].Contains('{0}') -and -not $e24[2].Contains('{1}') -and $e24[2].StartsWith(', '))
Chk 'NS24' $ok24 "cles de la garde : $(@($k24 | Where-Object { $script:I18n.ContainsKey($_) }).Count) sur 3 ; anglais : « $(Get-Short $e24[0] 50) », « $(Get-Short $e24[2] 50) »"

# NS25 : garde (resultat de NS19) et disquette deconseillee pour le lecteur cible (Res.TargetWarn, pose par le jugement
# pour le lecteur cible de 190) : carte « 10/10 pistes propres, disquette déconseillée pour le lecteur cible, 10 piste(s)
# sans signal : lecture à confirmer », dans cet ordre ; infobulle de la carte : etat du support de la garde repris tel
# quel (ligne entiere), titre et icone h1. Modele seul : le dessin de la carte (Render-QualityCard) n est pas teste
$ok25 = $false; $c25 = $null
if ($r19) {
    $r19.TargetWarn = $true
    try { $c25 = Get-NsCard $r19 } finally { $r19.Remove('TargetWarn') }
    $ok25 = ($c25 -and [string]$c25.SubShort -ceq ('10/10 pistes propres, disquette déconseillée pour le lecteur cible' + ($nsKCardMany -f '10') + ' · 11:00') -and
             [string]$c25.State -ceq 'SUPPORT À SURVEILLER' -and [string]$c25.StateIcon -ceq 'h1' -and @(([string]$c25.Tip) -split "`n" | Where-Object { $_ -ceq $H19 }).Count -eq 1 -and
             $c19 -and @(([string]$c19.Tip) -split "`n" | Where-Object { $_ -ceq $H19 }).Count -eq 1)
}
Chk 'NS25' $ok25 "garde et disquette deconseillee pour le lecteur cible : carte « $(if ($c25) { $c25.SubShort }) » ; infobulle avec l etat de la garde : $(if ($c25) { [string]$c25.Tip -split "`n" -ccontains $H19 })"

# NS26 : part entre 0,25 et 0,3 : 7 pistes lues (0.0 a 2.0 saines, 2.1 et 3.0 sans signal) : 2 > 4 faux, 2 > 0,25 x 7 =
# 1,75 vrai : garde (« 5/5 pistes propres, mais … ») ; avec 0,3 : 2 > 2,1 faux, « SUPPORT SAIN »
$t26 = Get-TrackSet 5 1.511 2.025; $t26[5] = New-NsTrack; $t26[6] = New-NsTrack
$x26 = Invoke-NsMeasure $t26; $r26 = $x26.R
$ok26 = (-not $x26.E -and $r26 -and [string]$r26.HealthText -ceq (($nsKMany -f '5', '5') + ($nsKSuf -f '2', '2.1, 3.0')) -and $r26.Health -eq 1 -and $r26.NoSigMany -eq $true -and
         (Get-NsExact ($nsKLineMany -f '2', '2.1, 3.0')) -eq 1 -and (Get-NsLineCount) -eq 1)
Chk 'NS26' $ok26 "2 sans signal sur 7 : « $(if ($r26) { Get-Short ([string]$r26.HealthText) 90 }) »$(if ($x26.E) { ' ; erreur : ' + $x26.E })"

# NS27 : aucune piste formatee et ligne du journal. 4 pistes lues, toutes sans signal (4 n est pas > NoSignalMaxTracks) :
# « AUCUNE PISTE FORMATÉE RECONNUE  -  4 piste(s) lue(s)… », ligne d origine du journal, seule ; 5 pistes lues, toutes
# sans signal (5 > 4) : meme etat (« 5 piste(s) lue(s)… »), pas de NoSigMany, variante du journal, seule ; seuil du
# nombre absent ($null) et 1 piste lue, sans signal : variante (prudence)
$t27a = @{}; foreach ($i in 0..3) { $t27a[$i] = New-NsTrack }
$x27a = Invoke-NsMeasure $t27a; $r27a = $x27a.R; $l27a = '0.0, 0.1, 1.0, 1.1'
$ok27a = (-not $x27a.E -and $r27a -and $r27a.NoFormat -eq $true -and $r27a.Health -eq 1 -and -not $r27a.NoSigMany -and [string]$r27a.HealthText -ceq ($nsKNone -f '4') -and
          (Get-NsExact ($nsKLine -f '4', $l27a)) -eq 1 -and (Get-NsLineCount) -eq 1)
$t27b = @{}; foreach ($i in 0..4) { $t27b[$i] = New-NsTrack }
$x27b = Invoke-NsMeasure $t27b; $r27b = $x27b.R; $l27b = '0.0, 0.1, 1.0, 1.1, 2.0'
$ok27b = (-not $x27b.E -and $r27b -and $r27b.NoFormat -eq $true -and $r27b.Health -eq 1 -and -not $r27b.NoSigMany -and [string]$r27b.HealthText -ceq ($nsKNone -f '5') -and
          (Get-NsExact ($nsKLineMany -f '5', $l27b)) -eq 1 -and (Get-NsLineCount) -eq 1)
$sv27 = $script:NoSignalMaxTracks; $ok27c = $false; $x27c = $null
try {
    $script:NoSignalMaxTracks = $null
    $x27c = Invoke-NsMeasure @{ 0 = (New-NsTrack) }; $r27c = $x27c.R
    $ok27c = (-not $x27c.E -and $r27c -and $r27c.NoFormat -eq $true -and (Get-NsExact ($nsKLineMany -f '1', '0.0')) -eq 1 -and (Get-NsLineCount) -eq 1)
} finally { $script:NoSignalMaxTracks = $sv27 }
# NS28 (12.14, version finale) : aucune piste jugee hors des pistes protegees, sous les seuils de la garde. Dix pistes
# (numeros gw 0 a 9 : 0.0 a 4.1), neuf protegees par l ecriture en memoire (0.0 a 4.0, pistes de $trP), 4.1 sans
# signal : 1 > 4 faux, 1 > 0,25 x 10 = 2,5 faux : pas de garde ; 10 - 9 - 1 = 0 piste jugee : etat « SUPPORT SAIN »
# inchange (Health 0), texte « SUPPORT SAIN  -  aucune piste jugée hors des pistes protégées contre la copie » et les
# deux suffixes ; carte « aucune piste jugée, 9 piste(s) protégée(s) (IPF) non jugée(s), 1 piste(s) sans signal non
# jugée(s) » ; couleur au journal : verte (« SUPPORT SAIN »), en francais puis en anglais ; cles de la table I18n
$nsP28 = @('0.0', '0.1', '1.0', '1.1', '2.0', '2.1', '3.0', '3.1', '4.0')
$nsT28 = @{}; foreach ($i in 0..8) { $nsT28[$i] = $trP[$i] }; $nsT28[9] = New-NsTrack
$nsE28 = ''; $nsR28 = $null
try { $nsR28 = Invoke-PtMeasure (New-PtMem 10 $nsP28) 'A>0' 0 $nsT28 } catch { $nsE28 = "$($_.Exception.Message)" }
$script:LastTargetWrites = $null
$nsH28 = $nsKSain0 + " ; 9 piste(s) protégée(s) contre la copie de l'image IPF, non jugée(s) : 0.0, 0.1, 1.0, 1.1, 2.0, 2.1, 3.0, 3.1, 4.0" + ($nsKSuf -f '1', '4.1')
$nsC28 = if ($nsR28) { Get-NsCard $nsR28 } else { $null }
$script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
$nsCol28 = @()
foreach ($nsLang in 'fr', 'en') { $script:Lang = $nsLang; $nsCol28 += [string](Get-LogColor ((T "Mesure : {0}") -f (T $nsKSain0))); $nsCol28 += [string](Get-LogColor ((T "Mesure : {0}") -f (T $nsKMany0))) }
$script:Lang = 'fr'
$nsE28k = @($nsKSain0, $nsKMany0, 'aucune piste jugée' | ForEach-Object { if ($script:I18n.ContainsKey($_)) { [string]$script:I18n[$_] } else { '' } })
$ok28 = (-not $nsE28 -and $nsR28 -and $nsR28.Health -eq 0 -and -not $nsR28.NoSigMany -and -not $nsR28.NoSigTooMany -and -not $nsR28.NoFormat -and [int]$nsR28.NTracks -eq 0 -and [string]$nsR28.HealthText -ceq $nsH28 -and
         @($nsR28.ProtKeys).Count -eq 9 -and (@($nsR28.NoSigKeys) -join ',') -ceq '4.1' -and $nsC28 -and [string]$nsC28.State -ceq 'SUPPORT SAIN' -and
         [string]$nsC28.SubShort -ceq ('aucune piste jugée, 9 piste(s) protégée(s) (IPF) non jugée(s)' + ($nsKCard -f '1') + ' · 11:00') -and ($nsCol28 -join ' ') -ceq 'ok warn ok warn' -and
         @($nsE28k | Where-Object { -not $_ -or $_ -match '[éèêëàâçùûôîïÉÈÊÀÇ]' }).Count -eq 0 -and $nsE28k[0].StartsWith('MEDIA HEALTHY  -  ') -and $nsE28k[1].StartsWith('MEDIA TO WATCH  -  ') -and -not ($nsE28k -join '').Contains('{'))
Chk 'NS28' $ok28 "aucune piste jugee, neuf protegees et une sans signal : Health $(if ($nsR28) { $nsR28.Health }) (0), « $(if ($nsR28) { Get-Short ([string]$nsR28.HealthText) 120 }) » ; carte « $(if ($nsC28) { $nsC28.SubShort }) » ; couleurs $($nsCol28 -join ' ') (ok warn ok warn)$(if ($nsE28) { ' ; erreur : ' + $nsE28 })"
Chk 'NS27' ($ok27a -and $ok27b -and $ok27c) "aucune piste formatee : 4 pistes lues, ligne d origine ($ok27a)$(if ($x27a.E) { ' ; erreur : ' + $x27a.E }) ; 5 pistes lues, variante ($ok27b)$(if ($x27b.E) { ' ; erreur : ' + $x27b.E }) ; seuil absent et 1 piste lue, variante ($ok27c)$(if ($x27c -and $x27c.E) { ' ; erreur : ' + $x27c.E })"
$script:LastTargetWrites = $null; $script:AlignLoop = $false; $chkAlTarget.Checked = $false; $script:Lang = 'fr'

# NS29 (12.15, etape 12r) : disquette reconnue par son empreinte (remplacee ici par 'same' ; vrai rapprochement :
# logic-recalage-rc2, C54c) et memoire avec la liste des pistes ecrites : une piste non ecrite est « NON ÉCRITE », hors de
# l etat du support, de la garde, de la pire piste, du score et de la relecture ; memoire sans liste, autre disquette ou
# disquette non reconnue, piste ecrite : resultat, tableau et journal d avant. Meme $trk juge avec et sans la memoire
"--- NS29 : pistes non ecrites par l ecriture de la disquette reconnue (12.15, etape 12r)"
$nwSame = ${function:Test-TargetWriteSameDisk}; $script:NwDisk = 'same'
function Test-TargetWriteSameDisk($mem, [byte[]]$data, $tracks) { return $script:NwDisk }
$nwReal = ${function:Start-AlignReread}; $script:NwSkip = $null
function Start-AlignReread($tracks, $prot) { $script:NwSkip = $prot; return $false }
function New-NwMem([string]$wrote, [int]$n, $prot = @()) { $m = New-PtMem $n $prot; $m.Image = 'essai.ipf'; $m.Fp = [string[]]@(1..8 | ForEach-Object { "w$_" }); $m.FpTn = 0; $m.FpCell = 1888.0; if ($wrote) { $m.Wrote = $wrote }; return $m }
function Get-NwAll($r) { return (@([string]$r.HealthText, [string]$r.Health, [string]$r.Score, [string]$r.Avg, [string]$r.Worst, [string]$r.NTracks, [string]$r.AsymText, [string]$r.NoSigMany, (@($r.CritKeys) -join ','), (@($r.WatchKeys) -join ','), (@($r.NoSigKeys) -join ','),
    (@(@($lvAl.Items) | ForEach-Object { $q = $_; @($q.SubItems | ForEach-Object { $_.Text }) -join '|' }) -join '/'), (@($script:RLog) -join '/'), (Get-NsCard $r).SubShort) -join ' # ') }
function New-NwTracks([int]$ok, [int]$ns) { $t = Get-TrackSet $ok 1.511 2.025; for ($i = $ok; $i -lt $ok + $ns; $i++) { $t[$i] = New-NsTrack }; return $t }
$nwKSuf = ' ; {0} piste(s) non écrite(s) par cette écriture, non jugée(s) : {1}'
$nwKLine = "Mesure : disquette reconnue, écrite le {1} (image « {2} ») : {0} piste(s) que cette écriture n'a pas écrite(s) (vide(s) dans l'image, ou hors des pistes choisies), non jugée(s) : ni état du support, ni pire piste, ni score moyen : {3}. Leur contenu, s'il y en a un, date d'avant cette écriture."
$nwB = @()
# a) Bornes de la garde (NoSignalMaxTracks 4, part 0,25). Pistes gw 0 a $ok-1 saines, puis $ns sans signal, les $nw dernieres non ecrites
foreach ($c in @(@{ Ok = 15; Ns = 5; Nw = 1; Many = $false }, @{ Ok = 15; Ns = 5; Nw = 5; Many = $false }, @{ Ok = 16; Ns = 6; Nw = 1; Many = $true }, @{ Ok = 12; Ns = 4; Nw = 4; Many = $false }, @{ Ok = 12; Ns = 5; Nw = 1; Many = $false }, @{ Ok = 11; Ns = 5; Nw = 1; Many = $true })) {
    $n = $c.Ok + $c.Ns; $w = $n - $c.Nw; $q = "$($c.Ok) saines, $($c.Ns) sans signal dont $($c.Nw) non ecrites"
    $lb = @(0..($n - 1) | ForEach-Object { "$([math]::Floor($_ / 2)).$($_ % 2)" }); $lNs = @($lb[$c.Ok..($n - 1)] | Select-Object -First ($c.Ns - $c.Nw)); $lNw = @($lb[$w..($n - 1)])
    $wk = @{}; foreach ($k in @($lb | Select-Object -First $w)) { $wk[$k] = $true }
    $r = Invoke-PtMeasure (New-NwMem (ConvertTo-TrackSpans @($wk.Keys)) $w) 'A>0' 0 (New-NwTracks $c.Ok $c.Ns)
    $exp = ($(if ($c.Many) { $nsKMany } else { $nsKSain }) -f "$($c.Ok)", "$($c.Ok)"); if ($lNs.Count) { $exp += ($nsKSuf -f "$($lNs.Count)", ($lNs -join ', ')) }; $exp += ($nwKSuf -f "$($c.Nw)", ($lNw -join ', '))
    $st = @(@($lvAl.Items) | Where-Object { [string]$_.SubItems[1].Text -ceq 'NON ÉCRITE' } | ForEach-Object { [string]$_.Text })
    if ([string]$r.HealthText -cne $exp -or [int]$r.Health -ne [int]$c.Many -or [int]$r.NTracks -ne $c.Ok -or $r.Avg -ne 129 -or ($st -join ',') -cne ($lNw -join ',') -or (@($r.NoWrKeys) -join ',') -cne ($lNw -join ',') -or
        (Get-NsExact ($nwKLine -f "$($c.Nw)", '07/12/2026 10:00', 'essai.ipf', ($lNw -join ', '))) -ne 1 -or -not ([string](Get-NsCard $r).SubShort).Contains(", $($c.Nw) piste(s) non écrite(s)") -or
        (@($script:NwSkip.Keys | Sort-Object) -join ',') -cne (@($lNw | Sort-Object) -join ',')) { $nwB += "$q : $([string]$r.HealthText)" }
    # b) sans la liste, autre disquette, disquette non reconnue, toutes les pistes ecrites : exactement comme sans memoire
    $all = @{}; foreach ($k in $lb) { $all[$k] = $true }
    $r0 = Invoke-PtMeasure $null '' 0 (New-NwTracks $c.Ok $c.Ns); $a0 = Get-NwAll $r0; $k0 = $null -eq $script:NwSkip
    if ($n -eq 20 -and $r0.Health -ne 1) { $nwB += "$q : temoin sans garde" }
    foreach ($v in @(@{ N = 'memoire sans liste'; D = 'same'; W = '' }, @{ N = 'autre disquette'; D = 'other'; W = 'x' }, @{ N = 'non reconnue'; D = ''; W = 'x' }, @{ N = 'toutes ecrites'; D = 'same'; W = 'all' })) {
        $script:NwDisk = $v.D; $wt = switch ($v.W) { 'x' { ConvertTo-TrackSpans @($wk.Keys) } 'all' { ConvertTo-TrackSpans @($all.Keys) } default { '' } }
        $rv = Invoke-PtMeasure (New-NwMem $wt $(if ($v.W -ceq 'x') { $w } else { $n })) 'A>0' 0 (New-NwTracks $c.Ok $c.Ns); $script:NwDisk = 'same'
        if (-not $k0 -or $null -ne $script:NwSkip -or $rv.ContainsKey('NoWrKeys') -or (Get-NwAll $rv) -cne $a0) { $nwB += "$q, $($v.N) : $([string]$rv.HealthText)" }
    }
}
# c) piste non ecrite illisible (3.1), a zone et asymetrie mauvaises (2.0) : ni critique ni a surveiller ni pire ; les memes ECRITES : jugees
$tM = Get-TrackSet 10 1.511 2.025; $tM[7] = $trB[1]; $tM[4] = @((New-Rev 150.0 1.60 2.10 40 1 1888.0), (New-Rev 150.0 1.60 2.10 40 1 1888.0), (New-Rev 150.0 1.60 2.10 40 1 1888.0))
$rM = Invoke-PtMeasure (New-NwMem '0:0-1,3-4;1:0-2,4' 8) 'A>0' 0 $tM; $rwM = @(@(Get-NsRow '3.1') + @(Get-NsRow '2.0'))
if ($rM.Health -ne 0 -or $rM.Bad -ne 0 -or $rM.Avg -ne 129 -or @('3.1', '2.0') -contains [string]$rM.Worst -or [string]$rM.HealthText -cne (($nsKSain -f '8', '8') + ($nwKSuf -f '2', '2.0, 3.1')) -or
    @($rwM | Where-Object { [string]$_.SubItems[1].Text -ceq 'NON ÉCRITE' -and [string]$_.Tag.State -ceq 'hq' -and [string]$_.SubItems[6].Text -ceq '-' -and $_.SubItems[1].BackColor -eq $script:AlColors[1] }).Count -ne 2 -or [int]$script:AlignLast['2.0'].Score -ne 9999) { $nwB += "defauts hors de l ecriture : $([string]$rM.HealthText)" }
$rW = Invoke-PtMeasure (New-NwMem '0:0-4;1:0-3' 9) 'A>0' 0 $tM
if ($rW.Health -ne 2 -or @($rW.CritKeys) -notcontains '3.1' -or @($rW.CritKeys) -notcontains '2.0' -or (@($rW.NoWrKeys) -join ',') -cne '4.1') { $nwB += "defauts ecrits : $([string]$rW.HealthText)" }
# c2) reecriture d une partie d une disquette deja ecrite : les pistes d avant restent jugees. Cylindres 1 seul (rien d ecarte), et
# presque toute la disquette avec la memoire de l ecriture entiere (Older) : seule une piste qu aucune des deux n a ecrite est ecartee
$tR = New-NwTracks 19 1; $tR[7] = $trB[1]; $r0 = Invoke-PtMeasure $null '' 0 $tR; $a0 = Get-NwAll $r0
$rR = Invoke-PtMeasure (New-NwMem '0:1;1:1' 2) 'A>0' 0 $tR; if ($r0.Health -ne 2 -or (Get-NwAll $rR) -cne $a0 -or $rR.ContainsKey('NoWrKeys')) { $nwB += "reecriture partielle : $([string]$rR.HealthText)" }
foreach ($c in @(@{ N = 'ecriture entiere en memoire'; O = '0:0-9;1:0-9'; W = '' }, @{ N = 'derniere piste jamais ecrite'; O = '0:0-9;1:0-8'; W = '9.1' }, @{ N = 'memoire d avant sans liste'; O = ''; W = '' })) {
    $mR = New-NwMem '0:0-2,4-9;1:0-2,4-8' 17; $mO = New-NwMem $c.O 20; $mO.At = '2026-12-06 10:00:00'; $mR.Older = @($mO); $rR = Invoke-PtMeasure $mR 'A>0' 0 $tR
    if ($rR.Health -ne 2 -or @($rR.CritKeys) -notcontains '3.1' -or (@($rR.NoWrKeys) -join ',') -cne $c.W) { $nwB += "reecriture partielle, $($c.N) : $([string]$rR.HealthText)" }
}
# Memoire de la meme disquette pour un autre lecteur cible : pas prise en compte ; borne du quart : 5 pistes sur 20, puis 6
$mR = New-NwMem '0:0-2,4-9;1:0-2,4-8' 17; $rR = Invoke-PtMeasure $mR 'A>0' 0 $tR; if ($rR.Health -ne 0 -or (@($rR.NoWrKeys) -join ',') -cne '3.0,3.1,9.1') { $nwB += "pistes vides de l image : $([string]$rR.HealthText)" }
foreach ($c in @(@{ W = '0:0-7;1:0-6'; N = 5 }, @{ W = '0:0-6;1:0-6'; N = 0 })) { $rR = Invoke-PtMeasure (New-NwMem $c.W 15) 'A>0' 0 (New-NwTracks 20 0); if (@($rR.NoWrKeys | Where-Object { $_ }).Count -ne $c.N) { $nwB += "borne du quart, $($c.N) : $([string]$rR.HealthText)" } }
# d) piste protegee et piste non ecrite ensemble ; mesure continue : ligne a la premiere passe seule, suffixe a chaque passe
$rQ = Invoke-PtMeasure (New-NwMem '0:0-4;1:0-3' 9 @('0.1')) 'A>0' 0 (New-NwTracks 9 1)
if ($rQ.Health -ne 0 -or [int]$rQ.NTracks -ne 8 -or (@($rQ.ProtKeys) -join ',') -cne '0.1' -or (@($rQ.NoWrKeys) -join ',') -cne '4.1' -or (@($script:NwSkip.Keys | Sort-Object) -join ',') -cne '0.1,4.1') { $nwB += "protegee et non ecrite : $([string]$rQ.HealthText)" }
foreach ($p in 1, 2) { $rP2 = Invoke-PtMeasure (New-NwMem '0:0-4;1:0-3' 9) 'A>0' $p (New-NwTracks 9 1); $nL = @($script:RLog | Where-Object { $_ -like '*disquette reconnue, écrite le*' }).Count; if ($nL -ne [int]($p -eq 1) -or -not ([string]$rP2.HealthText).EndsWith(($nwKSuf -f '1', '4.1'))) { $nwB += "passe $p : $nL ligne(s)" } }
# d2) etape 12s : pistes non ecrites et sans signal : formes plus courtes de la ligne de la carte, dont la derniere tient dans la
# place de la fenetre minimale (964 x 620 : 258 px en francais, 260 en anglais) avec 150 pistes jugees ; une seule des deux
# mentions : aucune forme de plus. Etape 12u : trop de pistes sans signal : une seule forme de plus, avec « à confirmer », puis le
# renvoi a l infobulle (SubEnd) : jamais un simple compte
$rQ = Invoke-PtMeasure (New-NwMem '0:0-4;1:0-3' 9) 'A>0' 0 (New-NwTracks 9 1); $fQ = New-Object System.Drawing.Font('Segoe UI', [single]8.25); $oneQ = [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::SingleLine
foreach ($lg in 'fr', 'en') { foreach ($c in @(@(9, 1, $false, ', 9 non écrite(s), 1 sans signal · ', ', 9 not written, 1 without signal · '), @(12, 14, $false, ', 12 non écrite(s), 14 sans signal · ', ', 12 not written, 14 without signal · '), @(12, 41, $true, ', 12 non écrite(s), 41 sans signal (à confirmer) · ', ', 12 not written, 41 without signal (to confirm) · '), @(9, 0, $false, '', ''), @(0, 3, $false, '', ''))) {
    $script:Lang = $lg; $rQ.NoWrKeys = @(1..10 | Select-Object -First 0); if ($c[0]) { $rQ.NoWrKeys = @(1..$c[0] | ForEach-Object { "$_.1" }) }; $rQ.NoSigKeys = @(); if ($c[1]) { $rQ.NoSigKeys = @(1..$c[1] | ForEach-Object { "$_.0" }) }; $rQ.NoSigTooMany = $c[2]; $rQ.NTracks = 150
    $mQ = Get-NsCard $rQ; $wx = [string]$c[$(if ($lg -ceq 'fr') { 3 } else { 4 })]; $more = @($mQ.SubMore); $script:Lang = 'fr'
    if (-not $wx) { if ($more.Count) { $nwB += "carte $lg $($c[0])/$($c[1]) : forme de plus « $($more -join '|') »" }; continue }
    $gQ = [string](Get-QualFitText $mQ.Sub $mQ.SubShort $fQ 258 (@($more) + @($mQ.SubEnd)))
    $wq = [System.Windows.Forms.TextRenderer]::MeasureText($gQ, $fQ, (New-Object System.Drawing.Size(32000, 100)), $oneQ).Width
    $wl = $(if ($lg -ceq 'fr') { "150/150 propres, $($c[0]) non écrite(s), $($c[1]) sans signal" } else { "150/150 clean, $($c[0]) not written, $($c[1]) without signal" })
    if ($c[2]) { $wl = $(if ($lg -ceq 'fr') { "150/150 propres · voir l'infobulle" } else { '150/150 clean · see the tooltip' }) }
    if ($more.Count -ne $(if ($c[2]) { 1 } else { 2 }) -or -not ([string]$more[0]).Contains($wx) -or $gQ -cne $wl -or (Get-QualFitText $mQ.Sub $mQ.SubShort $fQ 32000 $more) -cne [string]$mQ.Sub -or $wq -gt 258) { $nwB += "carte $lg $($c[0])/$($c[1]) : « $gQ », $wq px" }
} }
$fQ.Dispose()
# e) anglais, couleur de la ligne du journal (orange, comme celles des pistes sans signal et des pistes protegees)
$script:Lang = 'en'; $nwE = @((T 'NON ÉCRITE'), (T $nwKSuf), (T $nwKLine), (T ', {0} piste(s) non écrite(s)')); $script:Lang = 'fr'
if ($nwE[0] -cne 'NOT WRITTEN' -or $nwE[1] -cne '; {0} track(s) not written by this write, not judged: {1}' -or -not $nwE[2].StartsWith('Measurement: disk recognised, written on {1} (image "{2}"): {0} track(s)') -or $nwE[3] -cne ', {0} track(s) not written') { $nwB += 'anglais' }
$nwC = @(foreach ($s in $nwKLine, $nwE[2]) { [string](Get-LogColor ($s -f '1', '07/12/2026 10:00', 'essai.ipf', '4.1')) }); if (($nwC -join ' ') -cne 'warn warn') { $nwB += "couleur $($nwC -join ' ')" }
$script:LastTargetWrites = $null; $script:AlignLoop = $false; ${function:Test-TargetWriteSameDisk} = $nwSame; ${function:Start-AlignReread} = $nwReal
Chk 'NS29' ($nwB.Count -eq 0) "pistes non ecrites de la disquette reconnue : bornes de la garde a 4 et 5 pistes sans signal, defauts hors de l ecriture, reecriture partielle, protegee, mesure continue ; sans liste, autre disquette, non reconnue, toutes ecrites : identique ; ecarts : $(if ($nwB.Count) { $nwB -join ' // ' } else { 'aucun' })"

# NS30 (12.15, etape 12u) : ligne d etat de la carte dans la place de la fenetre minimale (258 px). Table croisee : etat x lecteur
# cible x pistes protegees x non ecrites x sans signal (168 pistes au plus), francais et anglais. (a) la derniere forme tient ;
# (b) la forme choisie dit chaque avertissement ou renvoie a l infobulle ; trop de pistes sans signal : « à confirmer » ou le
# renvoi, a 258 et a 284 px (taille par defaut), meme quand une forme d avant tient ; (c) l infobulle a la ligne entiere, avec chaque
# compte ; (d) quand une forme d avant l etape 12u (Sub, SubShort, SubMore) tient, elle est montree. Puis le controle (vraie
# Set-QualityCheckState) ; ses formes breves elles-memes : logic-table-motif-controle, 7i
"--- NS30 : ligne d etat de la carte a la taille minimale de la fenetre (12.15, etape 12u)"
$q30 = @(); $n30 = 0; $s30 = 0; $f30 = New-Object System.Drawing.Font('Segoe UI', [single]8.25); $z30 = New-Object System.Drawing.Size(32000, 100)
$o30 = [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::SingleLine
function Get-Ns30W([string]$t) { return [System.Windows.Forms.TextRenderer]::MeasureText($t, $f30, $z30, $o30).Width }
function New-Ns30Keys([int]$n, [int]$from) { if ($n -le 0) { return , @() }; return , @($from..($from + $n - 1) | ForEach-Object { "$([math]::Floor($_ / 2)).$($_ % 2)" }) }
$x30 = @{ fr = @('déconseillée', "voir l'infobulle", 'à confirmer', 'non jugée(s)', 'Ligne entière : '); en = @('not advised', 'see the tooltip', 'to be confirmed', 'not judged', 'Full line: ') }
foreach ($lg in 'fr', 'en') { $script:Lang = $lg; $w = $x30[$lg]
    foreach ($st in 'sain', 'marginal', 'erreur', 'rien', 'vierge', 'garde', 'garde marginal', 'garde erreur') { foreach ($tg in $false, $true) { foreach ($np in 0, 1, 160) { foreach ($nw in 0, 12) { foreach ($ns in 0, 1, 14) { foreach ($cx in $false, $true) {
        $j = 168 - $np - $nw - $ns; if ($st -ceq 'rien' -or $st -ceq 'vierge') { $j = 0 }
        if ($j -lt 0 -or ($j -eq 0 -and @('rien', 'vierge') -cnotcontains $st) -or ($st -like 'garde*' -and $ns -ne 14) -or ($st -ceq 'vierge' -and ($np -or -not $ns)) -or ($st -ceq 'rien' -and -not $np)) { continue }
        $hl = $(if ($st -like '*erreur') { 2 } elseif ($st -like '*marginal' -or $st -ceq 'garde' -or $st -ceq 'vierge') { 1 } else { 0 })
        $r = @{ Kind = 'measure'; Score = 129; Lvl = 1; Count = 160; Bad = 0; Health = $hl; NTracks = $j; Avg = 129; Worst = '0.0'; HealthText = 'etat'; ScoreText = 'score'; TargetWarn = $tg; WatchKeys = @(); CritKeys = @(); NoSigMany = ($st -ceq 'garde'); NoSigTooMany = ($st -like 'garde*') }
        if ($hl -eq 2) { $r.CritKeys = (New-Ns30Keys $j 0) } elseif ($st -like '*marginal') { $r.WatchKeys = (New-Ns30Keys $j 0) }
        if ($np) { $r.ProtKeys = (New-Ns30Keys $np 0) }; if ($nw) { $r.NoWrKeys = (New-Ns30Keys $nw 0) }; if ($ns) { $r.NoSigKeys = (New-Ns30Keys $ns 0) }; if ($st -ceq 'vierge') { $r.NoFormat = $true }
        if ($cx) { $r.Ctx = @{ Drive = 'BETA'; Heads = '0+1'; Revs = 3 } }
        $m = Get-NsCard $r; $n30++; $id = "$lg $st, cible $tg, $np/$nw/$ns"
        $old = [string](Get-QualFitText $m.Sub $m.SubShort $f30 258 $m.SubMore); $new = [string](Get-QualFitText $m.Sub $m.SubShort $f30 258 (@($m.SubMore) + @($m.SubEnd))); $all = @(@($m.Sub, $m.SubShort) + @($m.SubMore) + @($m.SubEnd) | Where-Object { $_ })
        if ((Get-Ns30W $all[-1]) -gt 258 -or (Get-Ns30W $new) -gt 258) { $q30 += "$id : (a) $(Get-Ns30W $new) px, « $new »" }
        if ($st -like 'garde*') { foreach ($pl in 258, 284) { $gx = [string](Get-QualFitText $m.Sub $m.SubShort $f30 $pl (@($m.SubMore) + @($m.SubEnd))); if (-not $gx.Contains($w[1]) -and $gx -cnotmatch 'à confirmer|to (be )?confirm') { $q30 += "$id : (b) garde, $pl px : « $gx »" } } }
        if ((Get-Ns30W $old) -le 258) { if ($new -cne $old) { $q30 += "$id : (d) « $new » au lieu de « $old »" } }
        else {
            $s30++
            if (-not $new.Contains($w[1])) {
                $cn = @(@($np, $nw, $ns) | Where-Object { $_ -gt 0 }); $sum = ($cn | Measure-Object -Sum).Sum
                if (($tg -and -not $new.Contains($w[0])) -or ($st -like 'garde*' -and -not $new.Contains($w[2])) -or ($hl -and $st -notlike 'garde' -and -not $new.StartsWith("$j")) -or
                    ($cn.Count -and -not $new.Contains(", $sum $($w[3])") -and @($cn | Where-Object { -not $new.Contains(", $_ ") }).Count)) { $q30 += "$id : (b) « $new »" }
            }
            if ($new -match '\d+\.\d+, ' -and -not $new.Contains(' : ') -and -not $new.Contains(': ')) { $q30 += "$id : liste sans son titre « $new »" }
        }
        $tp = @(([string]$m.Tip) -split "`n"); $ln = $w[4] + [string]$m.Sub
        if (@($tp | Where-Object { $_ -ceq $ln }).Count -ne 1 -or ([array]::IndexOf($tp, $ln)) -gt ([array]::IndexOf($tp, 'etat')) -or ($st -cne 'vierge' -and @(@($np, $nw, $ns) | Where-Object { $_ -gt 0 -and -not $ln.Contains(", $_ ") }).Count)) { $q30 += "$id : (c) infobulle" }
    } } } } } }
}
$script:Lang = 'fr'
# Cas courants du defaut, mot pour mot : lecteur cible seul, image IPF ordinaire, liste de pistes en erreur, garde
$r30 = @{ Kind = 'measure'; Score = 129; Lvl = 1; Count = 160; Bad = 0; Health = 0; NTracks = 160; Avg = 129; HealthText = 'etat'; ScoreText = 'score'; TargetWarn = $true; WatchKeys = @(); CritKeys = @() }
foreach ($c in @(@('cible', '160/160 propres, déconseillée (lecteur cible)', '160/160 clean, not advised (target drive)'), @('protegee', '159/159 propres, 1 non jugée(s)', '159/159 clean, 1 not judged'), @('erreurs', "40 piste(s) en erreur · voir l'infobulle", '40 track(s) in error · see the tooltip'), @('garde', "146/146 propres · voir l'infobulle", '146/146 clean · see the tooltip'), @('garde, non ecrites', "134/134 propres · voir l'infobulle", '134/134 clean · see the tooltip'))) {
    $r = $r30.Clone()
    switch ($c[0]) { 'protegee' { $r.TargetWarn = $false; $r.NTracks = 159; $r.ProtKeys = @('0.1') } 'erreurs' { $r.TargetWarn = $false; $r.Health = 2; $r.CritKeys = (New-Ns30Keys 40 0) } 'garde' { $r.Health = 1; $r.NTracks = 146; $r.NoSigMany = $true; $r.NoSigTooMany = $true; $r.NoSigKeys = (New-Ns30Keys 14 0) }
        'garde, non ecrites' { $r.TargetWarn = $false; $r.Health = 1; $r.NTracks = 134; $r.NoSigMany = $true; $r.NoSigTooMany = $true; $r.NoSigKeys = (New-Ns30Keys 14 0); $r.NoWrKeys = (New-Ns30Keys 12 20) } }
    foreach ($lg in 'fr', 'en') {
        $script:Lang = $lg; $m = Get-NsCard $r; $new = [string](Get-QualFitText $m.Sub $m.SubShort $f30 258 (@($m.SubMore) + @($m.SubEnd))); $script:Lang = 'fr'; $e = [string]$c[$(if ($lg -ceq 'fr') { 1 } else { 2 })]
        if ($new -cne $e -or (Get-QualFitText $m.Sub $m.SubShort $f30 32000 (@($m.SubMore) + @($m.SubEnd))) -cne [string]$m.Sub) { $q30 += "$lg $($c[0]) : « $new »" }
    }
}
# Resultat perime et mesure suivante en cours : memes formes et meme infobulle que le resultat
$r = $r30.Clone(); $r.At = [datetime]::new(2026, 12, 11, 11, 0, 0); $m0 = Get-NsCard $r
foreach ($s in 'stale', 'run') {
    $m = Get-QualityCardModel @{ State = $s; Kind = 'measure'; Reason = 'written'; At = $r.At; Has = $true; Pass = 1; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 80; RunText = ''; Res = $r }
    if ((@($m.SubEnd) -join '|') -cne (@($m0.SubEnd) -join '|') -or @($m.SubEnd).Count -lt 3 -or -not ([string]$m.Tip).Contains("Ligne entière : $($m0.Sub)")) { $q30 += "$s : « $(@($m.SubEnd) -join '|') »" }
}
# Controle : bilan qui tient, inchange ; bilan trop long : forme breve de 170, sinon forme generale ; l infobulle a le verdict
$g30 = Join-Path $here 'gen-ns30.ps1'; $d30 = @((Get-Ast (Join-Path $mods '195-fn-qualite-affichage.ps1')).FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Set-QualityCheckState' }, $false))
[System.IO.File]::WriteAllText($g30, ($d30[0].Extent.Text + "`r`n"), $utf8Bom); . $g30
$v30 = $script:QualView; $u30 = ${function:Update-QualityView}; function Update-QualityView { }
$k30 = (New-Ns30Keys 24 0) -join ', '
foreach ($lg in 'fr', 'en') { $script:Lang = $lg
    foreach ($c in @(@(0, 0, (T '{0}/{1} pistes saines'), '', $false), @(3, 24, ((T '{0} piste(s) faible(s) : {1}') -f '24', $k30), (((T '{0} piste(s) faible(s)') -f '24') + (T " · voir l'infobulle")), $true),
                     @(2, 0, ((T '{0}/{1} pistes saines, disquette déconseillée pour le lecteur cible') -f '160', '160'), ((T '{0}/{1} saines, déconseillée (lecteur cible)') -f '160', '160'), $true), @(3, 24, ((T '{0} piste(s) du flux préparé non vérifiée(s) : {1}') -f '24', $k30), '', $true))) {
        $r = @{ Kind = 'check'; Score = 60; Lvl = 0; Count = 160; Bad = 0; Health = -1; CheckLvl = -1; Weak = 0; HealthText = ''; HealthSub = ''; Avg = 60; Worst = ''; WorstWeak = $false; NAt = $null }
        $script:QualView = @{ State = 'result'; Kind = 'check'; Reason = ''; At = [datetime]::new(2026, 12, 11, 11, 0, 0); Has = $true; Pass = 0; Drive = '0'; Heads = '0+1'; Revs = 3; NCyl = 80; RunText = ''; Res = $r }
        $m = Get-QualityCardModel $script:QualView; if ([string](Get-QualFitText $m.Sub $m.SubShort $f30 258 (@($m.SubMore) + @($m.SubEnd))) -cne '') { $q30 += "$lg controle sans bilan : texte montre" }
        $tx = [string]$c[2]; if ($c[0] -eq 0) { $tx = $tx -f '160', '160' }
        Set-QualityCheckState $c[0] 'verdict entier' $tx $c[1] ([string]$c[3])
        $m = Get-QualityCardModel $script:QualView; $new = [string](Get-QualFitText $m.Sub $m.SubShort $f30 258 (@($m.SubMore) + @($m.SubEnd)))
        $e = $(if (-not $c[4]) { $tx } elseif ($c[3]) { [string]$c[3] } else { $(if ($lg -ceq 'fr') { "bilan du contrôle : voir l'infobulle" } else { 'check result: see the tooltip' }) })
        if ($new -cne $e -or (Get-Ns30W $new) -gt 258 -or (Get-Ns30W ([string]@($m.SubEnd)[-1])) -gt 258 -or [string]$m.Sub -cne $tx -or @(([string]$m.Tip) -split "`n" | Where-Object { $_ -ceq 'verdict entier' }).Count -ne 1 -or ([string]$m.Tip).Contains($x30[$lg][4])) { $q30 += "$lg controle, niveau $($c[0]) : « $new », $(Get-Ns30W $new) px" }
    }
}
$script:Lang = 'fr'; $script:QualView = $v30; ${function:Update-QualityView} = $u30; $f30.Dispose()
Chk 'NS30' ($q30.Count -eq 0 -and $n30 -gt 300 -and $s30 -gt 100) "ligne d etat de la carte, 258 px : $n30 cas de mesure, dont $s30 qui demandent une forme de l etape 12u, et le controle : derniere forme entiere, avertissement dit ou renvoi a l infobulle, ligne entiere dans l infobulle, texte d avant garde quand il tient ; ecarts : $(if ($q30.Count) { "$($q30.Count) : $(@($q30 | Select-Object -First 6) -join ' // ')" } else { 'aucun' })"

# RJ1 a RJ3 (12.14, version finale) : trous du raccord d ecriture d un duplicateur ecartes a la lecture. Quatre pistes
# factices ; Post pose a la main sur le premier tour de 0.0 (3 trous ecartes, 25,0 us, 162,4 us de l index) et de 1.1
# (1 trou, 29,1 us, 71,2 us) : 4 trous sur 2 pistes, plus long 29,1 us, plus lointain 162 us (arrondi a l us)
"--- RJ : trous du raccord d ecriture ecartes (12.14, version finale)"
function New-RjTracks {
    $t = Get-TrackSet 4 1.511 2.025
    $t[0][0] | Add-Member -NotePropertyName Post -NotePropertyValue @{ ZoneOoc = 0; ZoneFarNs = 0; StabAl = -1; Tried = $false; JoinDrop = 3; JoinMaxNs = 25000; JoinFarNs = 162400 }
    $t[3][0] | Add-Member -NotePropertyName Post -NotePropertyValue @{ ZoneOoc = 0; ZoneFarNs = 0; StabAl = -1; Tried = $false; JoinDrop = 1; JoinMaxNs = 29100; JoinFarNs = 71200 }
    return $t
}
function Get-RjLines { return @($script:RLog | Where-Object { $_ -like '*trou(s) de signal au raccord*' -or $_ -like '*signal gap(s) at the write splice*' }) }
$rjExp = "Mesure : 4 trou(s) de signal au raccord d'écriture près de l'index, non compté(s), sur 2 piste(s) : 0.0, 1.1. Un seul par tour, jusqu'à 29,1 µs de long et à 162 µs de l'index au plus, retrouvé à la même position aux autres tours : raccord laissé par le duplicateur d'une disquette du commerce ; un petit défaut fixe du support à cet endroit y passerait aussi."
Reset-State; $script:LastIdxJoin = $false
$script:FakeScp[$script:AlignTmp] = New-RjTracks
$rjE = ''; try { $null = Invoke-AlignAnalysis } catch { $rjE = "$($_.Exception.Message)" }
$rjIdx = [bool]$script:LastIdxJoin; $rjL = @(Get-RjLines)
$script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
$rjCol = if ($rjL.Count) { [string](Get-LogColor $rjL[0]) } else { '' }
Chk 'RJ1' (-not $rjE -and $rjIdx -and $rjL.Count -eq 1 -and $rjL[0] -ceq $rjExp -and $rjCol -ceq 'std') "mesure : Read-ScpFile appele avec -IdxJoin ($rjIdx) ; $($rjL.Count) ligne (1) : « $(if ($rjL.Count) { $rjL[0] }) » ; couleur $rjCol (std)$(if ($rjE) { ' ; erreur : ' + $rjE })"
Reset-State; $script:AlignLoop = $true; $script:QualView.Pass = 1
$script:FakeScp[$script:AlignTmp] = New-RjTracks
$null = Invoke-AlignAnalysis; $rjP1 = @(Get-RjLines).Count
$script:RLog.Clear(); $script:QualView.Pass = 2
$null = Invoke-AlignAnalysis; $rjP2 = @(Get-RjLines).Count
$script:AlignLoop = $false
Chk 'RJ2' ($rjP1 -eq 1 -and $rjP2 -eq 0) "mesure continue : $rjP1 ligne a la passe 1 (1), $rjP2 a la passe 2 (0)"
Reset-State
$script:FakeScp[$script:AlignTmp] = Get-TrackSet 4 1.511 2.025
$null = Invoke-AlignAnalysis; $rjN = @(Get-RjLines).Count
Chk 'RJ3' ($rjN -eq 0) "pistes sans trou ecarte (Post absent) : $rjN ligne (0)"

# ---------------------------------------------------------------- RR : 12.15 rc2 (D5, C4b)
'--- RR : relecture des pistes en erreur avant le verdict (12.15 rc2, D5) ; stabilite non comptee au journal (C4b)'
$pRr = @()
foreach ($pm in @(@('150-fn-pistes-densite.ps1', @('Get-EraseTSpecs')), @('276-fn-contenu-mesure.ps1', @('Format-CylRanges')))) {
    foreach ($fd in @((Get-Ast (Join-Path $mods $pm[0])).FindAll({ param($x) $x -is $tFn }, $false))) { if (@($pm[1]) -contains $fd.Name) { $pRr += $fd.Extent.Text } }
}
if ($pRr.Count -ne 2) { throw 'Get-EraseTSpecs ou Format-CylRanges introuvable' }
$gRr = Join-Path $here 'gen-relecture.ps1'
[System.IO.File]::WriteAllText($gRr, (($pRr -join "`r`n`r`n") + "`r`n"), $utf8Bom); . $gRr
$script:Chain = New-Object 'System.Collections.Generic.Queue[scriptblock]'
function Invoke-NextChainStep { if ($script:Chain.Count -gt 0) { $stp = $script:Chain.Dequeue(); & $stp } }
$script:RrGw = New-Object System.Collections.Generic.List[string]; $script:RrLaunch = $true; $script:RrAmk = $null
function Start-Gw([string[]]$gwArgs, [switch]$Soft) {
    $script:RrGw.Add(((@($gwArgs) | ForEach-Object { if ("$_" -like '"*.scp"') { Split-Path -Leaf "$_".Trim('"') } else { "$_" } }) -join ' ') + $(if ($Soft) { ' (soft)' } else { '' }))
    $script:GwProc = $(if ($script:RrLaunch) { 'gw factice' } else { $null })
}
function Complete-RrGw([int]$code) { $script:GwProc = $null; $script:GwLastCode = $code; Invoke-NextChainStep }
function Invoke-TargetRecalOffer($res, $amk) { $script:RrAmk = $amk; return $null }
function New-RrCrit { return ,@((New-Rev 57.0 1.511 2.025 25.0), (New-Rev 57.0 1.511 2.025 25.0), (New-Rev 57.0 1.511 2.025 25.0)) }
function Start-RrMeasure($tracks, [string]$lang = 'fr') {
    Reset-State; $script:Lang = $lang; $script:RrGw.Clear(); $script:Chain.Clear(); $script:AlignReread = $null; $script:RrAmk = $null; $script:GwProc = $null; $script:GwLastCode = 0
    $script:FakeScp = @{}; $script:FakeScp[$script:AlignTmp] = $tracks
    $null = Invoke-AlignAnalysis
}
function Get-RrRow([string]$k) { return @(@($lvAl.Items) | Where-Object { [string]$_.Text -ceq $k })[0] }
$script:AlignArgs = @('read', '--drive=0', '--revs=3', '--tracks=c=0-9:h=0-1', '"mesure.scp"')
$script:AlignRereadMax = 8
$fR1 = Join-Path $script:TempDir 'align-relecture-1.scp'
$kRrW = 'À SURVEILLER, erreurs à la première lecture seulement'
# RR1 : une piste critique (3.1, 25 erreurs par tour), saine a la seconde lecture ; le fichier de relecture porte aussi
# 4.1 en erreur, que la relecture ne demandait pas : ignoree
$tR = Get-TrackSet 20 1.511 2.025; $tR[7] = New-RrCrit
Start-RrMeasure $tR
$a1 = ($null -eq $script:LastRes -and (@($script:RrGw) -join ' | ') -ceq 'read --drive=0 --revs=3 --tracks=c=3:h=1 align-relecture-1.scp (soft)' -and $script:Chain.Count -eq 1 -and (@($script:RLog) -ccontains 'Mesure : 1 piste(s) en erreur (3.1) ; nouvelle lecture de ces pistes seulement avant le verdict (quelques secondes).'))
$script:FakeScp[$fR1] = @{ 7 = (New-Track 1.511 2.025); 9 = (New-RrCrit) }
Complete-RrGw 0
$r1 = $script:LastRes; $row1 = Get-RrRow '3.1'
$a1b = ($r1 -and [int]$r1.Health -eq 1 -and (@($r1.WatchKeys) -join ' ') -ceq '3.1' -and @($r1.CritKeys).Count -eq 0 -and (@($r1.RereadKeys) -join ' ') -ceq '3.1' -and $row1 -and [string]$row1.SubItems[1].Text -ceq $kRrW -and $lvAl.Columns[1].Width -gt 222)
$a1c = ([int]$script:AlignLast['3.1'].Err -eq 25 -and [int]$script:RrAmk['3.1'].Level -eq 1 -and [bool]$script:RrAmk['3.1'].Reread -and [int]$script:RrAmk['4.1'].Level -eq 0 -and $null -eq $script:AlignReread -and (@($script:RLog) -ccontains 'Mesure : nouvelle lecture : 0 piste(s) toujours en erreur (aucune) ; 1 piste(s) sans erreur cette fois (3.1), classée(s) « à surveiller ».'))
Chk 'RR1' ($a1 -and $a1b -and $a1c) "une piste critique saine a la seconde lecture : relecture de c=3:h=1 seule, verdict reporte ($a1) ; « A SURVEILLER » avec sa raison, jamais saine, largeur de la colonne $($lvAl.Columns[1].Width) ($a1b) ; erreurs de la premiere lecture affichees, niveau 1 dans les pistes passees au recalage, 4.1 du fichier ignoree, journal ($a1c)"
# RR2 : critique aux deux lectures
Start-RrMeasure $tR
$script:FakeScp[$fR1] = @{ 7 = (New-RrCrit) }
Complete-RrGw 0
$r2 = $script:LastRes
Chk 'RR2' ($r2 -and [int]$r2.Health -eq 2 -and ([string]$r2.HealthText).StartsWith('SUPPORT CRITIQUE') -and (@($r2.CritKeys) -join ' ') -ceq '3.1' -and (@($script:RLog) -ccontains 'Mesure : nouvelle lecture : 1 piste(s) toujours en erreur (3.1) ; 0 piste(s) sans erreur cette fois (aucune), classée(s) « à surveiller ».')) "critique aux deux lectures : $(if ($r2) { $r2.HealthText })"
# RR3 : piste illisible a la premiere lecture (jitter NaN), saine a la seconde : metriques de la seconde, « A SURVEILLER »
$tI = Get-TrackSet 20 1.511 2.025; $tI[7] = @((New-Rev ([double]::NaN) 1.511 2.025), (New-Rev 57.0 1.511 2.025), (New-Rev 57.0 1.511 2.025))
Start-RrMeasure $tI
$script:FakeScp[$fR1] = @{ 7 = (New-Track 1.511 2.025) }
Complete-RrGw 0
$r3 = $script:LastRes; $row3 = Get-RrRow '3.1'
Chk 'RR3' ($r3 -and [int]$r3.Health -eq 1 -and [int]$r3.Bad -eq 0 -and $row3 -and [string]$row3.SubItems[1].Text -ceq $kRrW -and [int]$script:RrAmk['3.1'].Level -eq 1 -and -not $script:RrAmk['3.1'].Bad) "illisible puis saine : etat $(if ($r3) { $r3.Health }) (1), case « $(if ($row3) { $row3.SubItems[1].Text }) »"
# RR4 : 8 pistes en erreur (cylindres 0 a 3, deux tetes) : relues en une commande ; 9 : pas de relecture
$t8 = Get-TrackSet 20 1.511 2.025; foreach ($i in 0..7) { $t8[$i] = New-RrCrit }
Start-RrMeasure $t8
$c4 = (@($script:RrGw) -join ' | ')
$a4 = ($null -eq $script:LastRes -and $c4 -ceq 'read --drive=0 --revs=3 --tracks=c=0-3:h=0-1 align-relecture-1.scp (soft)')
$t9 = Get-TrackSet 20 1.511 2.025; foreach ($i in 0..8) { $t9[$i] = New-RrCrit }
Start-RrMeasure $t9
$a4b = ($script:LastRes -and [int]$script:LastRes.Health -eq 2 -and $script:RrGw.Count -eq 0 -and $script:Chain.Count -eq 0 -and (@($script:RLog) -ccontains 'Mesure : 9 pistes en erreur, plus que les 8 relues au plus : pas de nouvelle lecture.'))
Chk 'RR4' ($a4 -and $a4b) "8 pistes en erreur : $c4 ($a4) ; 9 : verdict de la premiere lecture, aucune commande, ligne au journal ($a4b)"
# RR5 : mesure continue, guide de reglage, fonction coupee : aucune relecture
$script:AlignLoop = $true; $script:QualView.Pass = 1
$script:RrGw.Clear(); $script:Chain.Clear(); $script:AlignReread = $null; $script:FakeScp[$script:AlignTmp] = $tR; $script:LastRes = $null
$null = Invoke-AlignAnalysis; $b5a = ($script:LastRes -and $script:RrGw.Count -eq 0)
Reset-State; $chkAlGuide = [pscustomobject]@{ Checked = $true }
$script:RrGw.Clear(); $script:FakeScp[$script:AlignTmp] = $tR
$null = Invoke-AlignAnalysis; $b5b = ($script:LastRes -and $script:RrGw.Count -eq 0); $chkAlGuide = $null
$script:AlignRereadMax = 0
Start-RrMeasure $tR; $b5c = ($script:LastRes -and $script:RrGw.Count -eq 0 -and [int]$script:LastRes.Health -eq 2)
$script:AlignRereadMax = 8
Chk 'RR5' ($b5a -and $b5b -and $b5c) "aucune relecture : mesure continue ($b5a), guide de reglage ($b5b), AlignRereadMax 0 ($b5c)"
# RR6 : « Arreter » pendant la relecture (le bouton du bas a deja vide la chaine)
Start-RrMeasure $tR
$script:Chain.Clear(); Stop-AlignReread
$r6 = $script:LastRes
Chk 'RR6' ($r6 -and [int]$r6.Health -eq 2 -and $null -eq $script:AlignReread -and (@($script:RLog) -ccontains 'Mesure : nouvelle lecture des pistes en erreur interrompue ; verdict de la première lecture.')) "arret : verdict de la premiere lecture ($(if ($r6) { $r6.HealthText }))"
# RR7 : code de gw non nul sur la premiere de deux commandes (seconde sautee) ; gw non lance
$t7 = Get-TrackSet 20 1.511 2.025; $t7[7] = New-RrCrit; $t7[10] = New-RrCrit; $t7[11] = New-RrCrit
Start-RrMeasure $t7
$c7 = (@($script:RrGw) -join ' | ')
$script:FakeScp[$fR1] = @{ 10 = (New-Track 1.511 2.025); 11 = (New-Track 1.511 2.025) }
Complete-RrGw 1
$r7 = $script:LastRes
$a7 = ($c7 -ceq 'read --drive=0 --revs=3 --tracks=c=5:h=0-1 align-relecture-1.scp (soft)' -and $script:RrGw.Count -eq 1 -and $r7 -and [int]$r7.Health -eq 2 -and (@($r7.CritKeys) -join ' ') -ceq '3.1 5.0 5.1' -and (@($script:RLog) -ccontains 'Mesure : nouvelle lecture des pistes en erreur impossible (gw a retourné le code 1) ; verdict de la première lecture.'))
$script:RrLaunch = $false
Start-RrMeasure $tR
$r7b = $script:LastRes; $script:RrLaunch = $true
$a7b = ($r7b -and [int]$r7b.Health -eq 2 -and $null -eq $script:AlignReread -and (@($script:RLog) -ccontains "Mesure : nouvelle lecture des pistes en erreur impossible (gw n'a pas pu être lancé) ; verdict de la première lecture."))
Chk 'RR7' ($a7 -and $a7b) "gw en echec (code 1) : commande suivante non lancee, verdict de la premiere lecture ($a7 ; $c7) ; gw non lance : de meme ($a7b)"
# RR8 : textes anglais des lignes
Start-RrMeasure $tR 'en'
$script:FakeScp[$fR1] = @{ 7 = (New-Track 1.511 2.025) }
Complete-RrGw 0
$row8 = Get-RrRow '3.1'; $script:Lang = 'fr'
Chk 'RR8' ((@($script:RLog) -ccontains 'Measurement: 1 track(s) in error (3.1); these tracks only are read again before the verdict (a few seconds).') -and (@($script:RLog) -ccontains 'Measurement: second read: 0 track(s) still in error (none); 1 track(s) without error this time (3.1), marked "to watch".') -and $row8 -and [string]$row8.SubItems[1].Text -ceq 'TO WATCH, errors on the first read only') "anglais : journal et case « $(if ($row8) { $row8.SubItems[1].Text }) »"
# RR9 : (C4b) mesure : piste aux tours non alignes, ecart de 5 flux : SAINE, ligne de la stabilite non comptee ; ecart de 9 :
# ligne d avant, « a surveiller »
$script:StabFallbackOk = 6
function New-RrFb([int]$d) { $rv = @((New-Rev 57.0 1.511 2.025 0 0 1888.0 40000), (New-Rev 57.0 1.511 2.025 0 0 1888.0 (40000 + $d)), (New-Rev 57.0 1.511 2.025 0 0 1888.0 40001)); $rv[0] | Add-Member -NotePropertyName Post -NotePropertyValue @{ ZoneOoc = 0; ZoneFarNs = 0; StabAl = -1; Tried = $true }; return ,$rv }
$t9a = Get-TrackSet 20 1.511 2.025; $t9a[1] = New-RrFb 5; $t9a[3] = New-RrFb 9
Start-RrMeasure $t9a
$r9 = $script:LastRes
$a9 = ($r9 -and (@($r9.WatchKeys) -join ' ') -ceq '1.1' -and (@($script:RLog) -ccontains "Mesure : stabilité non comptée dans l'état de 1 piste(s) dont les tours ne peuvent pas être alignés (écart de 5 flux au plus entre les tours) : 0.1.") -and (@($script:RLog) -ccontains "Mesure : stabilité de 1 piste(s) jugée sur l'écart du nombre de flux entre les tours, faute de repère commun pour les aligner : 1.1."))
Chk 'RR9' $a9 "mesure : 0.1 (ecart 5) saine et citee comme stabilite non comptee ; 1.1 (ecart 9) a surveiller, ligne d avant ; pistes a surveiller : $(if ($r9) { @($r9.WatchKeys) -join ' ' })"
# RR10 : (C4b) controle apres ecriture (vraie Invoke-WriteCheckAnalysis) : meme piste relue, saine, une ligne
$r10 = New-ZRep $zFlat @() @{ Target = $null; TargetSrc = $null; AsymExcess = $null; AsymGain = $null; ZoneFix = $null }
$script:FakeScp[@($r10.Scps)[0]][1] = New-RrFb 5
$null = Invoke-WriteCheckAnalysis
$a10 = ([int]$r10.State['0.1'].Level -eq 0 -and -not (@($r10.Weak) -contains '0.1') -and (@($script:RLog) -ccontains "Contrôle après écriture : stabilité non comptée dans l'état de 1 piste(s) dont les tours ne peuvent pas être alignés (écart de 5 flux au plus entre les tours) : 0.1.") -and -not (@($script:RLog) | Where-Object { $_ -like "Contrôle après écriture : stabilité de * jugée sur l'écart*" }))
Chk 'RR10' $a10 "controle : 0.1 en repli (ecart 5) saine, non reecrite, une ligne ; niveau $([int]$r10.State['0.1'].Level)"
# RR11 (etape 4, reste 3 de l etape 2) : bouton « Arreter » pendant la relecture des pistes en erreur : gestionnaire reel
# (540, corps recopie par l arbre syntaxique comme logic-journal-precisions, JP6), vraies Get-AppBusy (110),
# Get-WriteStopEraseText (170), Stop-AlignReread, Invoke-AlignAnalysis (190), Set-QualityResult et Set-QualityStale (195) ;
# gw simule par une table (Kill et WaitForExit y echouent, comme le prevoient les try du gestionnaire). Relecture en cours :
# vue Qualite en etat « resultat » (non perimee), verdict de la premiere lecture (3.1 critique), ligne « interrompue » apres
# celle de l interruption, aucune autre commande gw. Temoin : « Arreter » pendant la premiere lecture (aucune relecture) :
# resultat declare perime (« stop »), comme avant. En 12.15 rc1, le gestionnaire ne connait pas la relecture
$a540 = Get-Ast (Join-Path $mods '540-ui-accueil-restauration-barre.ps1')
$stp11 = @($a540.EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$btnStop.Add_Click({') })
if ($stp11.Count -ne 1) { throw "gestionnaire du bouton Arreter : $($stp11.Count)" }
$sb11 = @($stp11[0].FindAll({ param($x) $x -is [System.Management.Automation.Language.ScriptBlockExpressionAst] }, $true))[0]
$p11 = @("function Invoke-RrStopClick " + $sb11.Extent.Text)
foreach ($pm in @(@('110-fn-coeur-gw.ps1', @('Get-AppBusy')), @('170-fn-controle-ecriture.ps1', @('Get-WriteStopEraseText')), @('195-fn-qualite-affichage.ps1', @('Set-QualityResult', 'Set-QualityStale')))) {
    foreach ($fd in @((Get-Ast (Join-Path $mods $pm[0])).FindAll({ param($x) $x -is $tFn }, $false))) { if (@($pm[1]) -contains $fd.Name) { $p11 += $fd.Extent.Text } }
}
if ($p11.Count -ne 5) { throw "fonctions de RR11 : $($p11.Count - 1) sur 4" }
$g11 = Join-Path $here 'gen-arret-relecture.ps1'
[System.IO.File]::WriteAllText($g11, (($p11 -join "`r`n`r`n") + "`r`n"), $utf8Bom); . $g11
function Update-QualityView { }
function Read-GwOutput([bool]$final) { $script:Calls.Add('Read-GwOutput') }
function Stop-WriteWarmup { }
function Stop-Restore([string]$why) { $script:Calls.Add('Stop-Restore') }
function Stop-PrecompCalib { }
function Stop-Progress([int]$c) { }
function Set-Busy([bool]$b) { }
function Invoke-RrStop11([bool]$reread) {
    Start-RrMeasure $tR
    if (-not $reread) { $script:AlignReread = $null; $script:Chain.Clear() }
    $script:GwProc = @{ HasExited = $false }; $script:Detect = $null; $script:GwPortRetry = $null; $script:OpOverride = $null; $script:Restore = $null
    $script:EraseLog = $null; $script:TargetWritePending = $null; $script:Cal = $null; $script:WriteWarm = $null
    $script:WriteQueue = New-Object 'System.Collections.Generic.Queue[string[]]'
    $script:RLog.Clear(); $script:RrGw.Clear()
    Invoke-RrStopClick
    return @{ View = $script:QualView; Log = [string[]]@($script:RLog) }
}
$kStop11 = "*** Interrompu par l'utilisateur ***"
$kInt11 = 'Mesure : nouvelle lecture des pistes en erreur interrompue ; verdict de la première lecture.'
$s11 = Invoke-RrStop11 $true
$v11 = $s11.View; $i11s = [array]::IndexOf($s11.Log, $kStop11); $i11i = [array]::IndexOf($s11.Log, $kInt11)
$a11 = ([string]$v11.State -ceq 'result' -and $v11.Res -and [int]$v11.Res.Health -eq 2 -and (@($v11.Res.CritKeys) -join ' ') -ceq '3.1' -and @($v11.Res.RereadKeys).Count -eq 0 -and
        $i11s -ge 0 -and $i11i -gt $i11s -and $null -eq $script:AlignReread -and $script:Chain.Count -eq 0 -and $script:RrGw.Count -eq 0)
$t11 = Invoke-RrStop11 $false
$b11 = ([string]$t11.View.State -cne 'result' -and [string]$t11.View.Reason -ceq 'stop' -and $null -eq $t11.View.Res -and [array]::IndexOf($t11.Log, $kInt11) -lt 0 -and [array]::IndexOf($t11.Log, $kStop11) -ge 0)
Chk 'RR11' ($a11 -and $b11) "relecture en cours : vue « $($v11.State) », etat $(if ($v11.Res) { $v11.Res.Health }) ($(if ($v11.Res) { @($v11.Res.CritKeys) -join ' ' })), ligne « interrompue » en $i11i apres l interruption ($i11s) ($a11) ; premiere lecture : vue « $($t11.View.State) », raison « $($t11.View.Reason) » ($b11)"
$script:StabFallbackOk = $null; $script:AlignRereadMax = $null; $script:GwProc = $null; $script:Rep = $null

# ---------------------------------------------------------------- QC : cadre de la carte « Qualite » (12.16)
# Le score est ecrit avec un fond opaque, dans un rectangle qui part de y = 0 : le trait du haut du cadre etait coupe. Sans
# couleur de fond, les bords des chiffres se melangeaient a du noir (lisere) : fond garde, trait redessine ensuite.
#  QC1  appel qui ecrit le score : un seul, avec la couleur de fond, suivi du trait du haut (couleur du cadre) ;
#  QC2  vraie Render-QualityCard : trait du haut continu au-dessus du score, score ecrit ; comparee avec la police voulue ;
#  QC3  temoin : score vide ;
#  QC4  encre claire, fond clair : aucun point du score nettement plus sombre que l encre et que le fond (pas de lisere noir).
'--- QC : cadre de la carte'
$a195 = Get-Ast (Join-Path $mods '195-fn-qualite-affichage.ps1')
$fnQc = @($a195.FindAll({ param($x) $x -is $tFn -and @('Render-QualityCard', 'Get-QualityCardLayout', 'Get-QualFitText', 'Get-QualBrush', 'Get-QualPen', 'Get-QualFont') -ccontains $x.Name }, $false))
$genQc = Join-Path $here 'gen-carte.ps1'
[System.IO.File]::WriteAllText($genQc, (@($fnQc | ForEach-Object { $_.Extent.Text }) -join "`r`n`r`n") + "`r`n", $utf8Bom)
$rQc = @($fnQc | Where-Object { $_.Name -ceq 'Render-QualityCard' })[0]
$dQc = @($rQc.FindAll({ param($x) $x -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $x.Member.Extent.Text -ceq 'DrawText' -and @($x.Arguments | Where-Object { $_.Extent.Text -ceq '$m.Score' }).Count }, $true))
$nQc = $(if ($dQc.Count) { @($dQc[0].Arguments).Count } else { 0 })
$bQc = $(if ($nQc -eq 7) { [string]$dQc[0].Arguments[5].Extent.Text } else { '' })
$lQc = @($rQc.FindAll({ param($x) $x -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $x.Member.Extent.Text -ceq 'DrawLine' -and (@($x.Arguments | ForEach-Object { $_.Extent.Text }) -join ' ; ') -ceq '(Get-QualPen $edge 1) ; 64 ; 0 ; ($lay.Lx - 4) ; 0' }, $true))
$aQc = ($dQc.Count -eq 1 -and $lQc.Count -eq 1 -and $lQc[0].Extent.StartOffset -gt $dQc[0].Extent.EndOffset)
Chk 'QC1' ($fnQc.Count -eq 6 -and $dQc.Count -eq 1 -and $nQc -eq 7 -and $bQc -ceq '$m.Back' -and $aQc) "ecriture du score : $($dQc.Count) appel, $nQc arguments (7 attendus), couleur de fond « $bQc » ; trait du haut redessine ensuite : $aQc"
. $genQc
$script:QualGdi = @{}; $cardKeep = $script:QualCard
$ink = [System.Drawing.Color]::FromArgb(32, 36, 44); $backQc = [System.Drawing.Color]::FromArgb(234, 246, 237)
$pnlQualCard = New-Object System.Windows.Forms.Panel; $pnlQualCard.Size = New-Object System.Drawing.Size(838, 58)
$fontQc = ([string](Get-QualFont 'Segoe UI Semibold' 22).Name -ceq 'Segoe UI Semibold')
$inkQ4 = [System.Drawing.Color]::FromArgb(120, 140, 160)   # QC4 : encre claire, un lisere noir s y distingue de l encre
foreach ($c in @(@('QC2', '188', $ink), @('QC3', '', $ink), @('QC4', '188', $inkQ4))) {
    $script:QualCard = @{ Back = $backQc; Bar = $ink; Icon = ''; Badge = ''; GreyIcon = $false; Score = $c[1]; ScoreInk = $c[2]; Caption = 'score · plus bas = mieux'; CaptionInk = $ink
        Chip = ''; ChipBack = $ink; Level = 'SAIN'; LevelInk = $ink; Line2 = 'Seconde ligne'; Line2Short = ''; Line2More = @(); Line2Ink = $ink; Line3 = ''
        State = 'État'; StateIcon = ''; StateInk = $ink; Sub = 'Détail'; SubShort = ''; SubMore = @(); SubEnd = @(); SubInk = $ink }
    Render-QualityCard
    $img = $pnlQualCard.BackgroundImage
    $capW = [System.Windows.Forms.TextRenderer]::MeasureText($script:QualCard.Caption, (Get-QualFont 'Segoe UI' 8.25), (New-Object System.Drawing.Size(32000, 100)), ([System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::SingleLine)).Width
    $lx = [math]::Max(180, 66 + $capW + 8)   # meme formule que dans Render-QualityCard (195) : fin de la zone du score
    $ref = $img.GetPixel(40, 0).ToArgb(); $cut = 0; $inkN = 0; $dark = 0
    for ($x = 64; $x -le $lx - 5; $x++) {
        if ($img.GetPixel($x, 0).ToArgb() -ne $ref) { $cut++ }
        for ($y = 4; $y -lt 36; $y++) {
            $pt = $img.GetPixel($x, $y)
            if ($pt.ToArgb() -ne $backQc.ToArgb()) { $inkN++ }
            if ($pt.R -lt $c[2].R - 24 -or $pt.G -lt $c[2].G - 24 -or $pt.B -lt $c[2].B - 24) { $dark++ }   # encre plus sombre que le fond
        }
    }
    $okQc = ($ref -ne $backQc.ToArgb() -and (($inkN -gt 50) -eq [bool]$c[1]))
    Chk $c[0] ($okQc -and (-not $fontQc -or $cut -eq 0) -and ($c[0] -cne 'QC4' -or $dark -eq 0)) "carte de 838 x 58, score « $($c[1]) » ($inkN points ecrits, $dark nettement plus sombres que l encre) : trait du haut, de x = 64 a $($lx - 5) : $cut point(s) coupe(s) ; comparaison $(if ($fontQc) { 'faite' } else { 'non faite (police voulue absente)' })"
}
$pnlQualCard.BackgroundImage = $null; $img.Dispose(); $pnlQualCard.Dispose(); $pnlQualCard = $null; $script:QualCard = $cardKeep

$lvAl.Dispose(); $tip.Dispose(); $bold.Dispose()
$nk = ''; if ($script:Fail) { $nk = ' ; non conformes : ' + (@($script:FailIds) -join ', ') }
"=== bilan logic-qualite-asymetrie : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
