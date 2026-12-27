param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.12 rc9 (interface, lot C) : page « Ecrire » (147, 522) et fin d une ecriture avec controle (lot B, 170).
#  T1  Get-WrTitle : titre de la page, avec et sans numero de disque.
#  M1  Get-CheckTrackMap (170) : etat de chaque piste pour la carte (non jugee, illisible, faible, a surveiller, reecrite,
#      saine ; rc10 : piste sans flux ou au contenu different = illisible, piste encore faible a la fin = faible ;
#      rc12 : piste d une ecriture pour un lecteur cible encore en erreur apres les passes = a surveiller).
#  R1  Get-WrResult : ecran de fin d apres l issue de l operation de la Bibliotheque ($script:LibOpLast), le bilan du
#      controle pose pendant l ecriture ($script:LastCheck) et la fin de la barre de l ecriture ($script:WriteProgLast) :
#      rien d ecrit, arret, reussie (disque suivant ou non), a verifier, a refaire, erreur de gw, ecriture rapide terminee ou
#      interrompue, bilan d une ecriture precedente ignore.
#  L1  Get-WrPlanLines : refus seul, segments (majuscule, point, encre), calibration automatique en tete, remplacement du
#      contenu en dernier.
#  D1  Get-WrModeMinutes : durees estimees d apres les couts de la barre (040), verification du contenu ou non.
#  D1b (12.15 rc2, etape 7, rendu hors ecran) : duree de la carte (instruction reelle de Update-WrFormView) entiere dans
#      la carte de 264 px (police reelle de 522), de 1 a 999 min, francais et anglais.
#  D2  12.15 : soignee avec 8 passes d effacement (7 effacements de plus) ; rapide inchangee.
#  D3  etape 12u : soignee sans controle possible (haute densite, GCR, secteurs durs) ou avec pre-effacement par gw write.
#  R3  12.15 rc4 (etape 12p) : fins sans bilan du controle : mode, verification de gw (faite, partielle, non faite), controle non
#      applicable, interrompu ou non fait ; gw en cause pendant une reecriture ; textes francais et anglais. R4 : Get-WrCtl.
#  K1  etape 12p : « Sur mesure » rend a l onglet Ecriture ses reglages d avant le prereglage pose par la page (vrais controles).
#  K2  etape 12r : reglages de l onglet Ecriture rendus aussi en quittant la page et a la fermeture ; retour : prereglage pose de nouveau.
#  K3  etape 12s : ces changements de page n ecrivent rien au journal et ne recalculent le profil de l image que s il change.
#  K4  etape 12u : un seul calcul du plan (Update-WritePlanUi, 145) par changement de page et par arrivee de la Bibliotheque.
#  U1  Update-WrRun : attente, retour aux choix quand rien n est ecrit, ecran de fin.
#  W1  Start-LibWrite (130) depuis la page : image donnee, prereglage ou reglages de l onglet, onglet Ecriture non affiche.
#  Q1  Set-WritePreset -Quiet (140) : memes reglages, aucune ligne de journal ; Exit-OpOverride : issue notee.
#  B1  Lot B : Enter-CheckTab ne quitte pas la page ; Exit-CheckTab -Stay garde l onglet Qualite ; Complete-WriteCheck
#      l emploie, Stop-WriteCheck non.
#  L2  rc10 : cles des lignes (K, Skip, Tie) et ordre des etapes (calibration, image, mesure, effacement, ecriture,
#      lecteur cible, controle, verification du contenu, options, remplacement).
#  L3  rc11 : controle avec passes de reecriture en deux lignes (controle, puis reecritures, la verification du contenu
#      entre les deux) ; une ligne sans passe ou sans controle.
#  L4  rc11 : selection commune des lignes montrees avant et pendant l ecriture (Select-WrLines).
#  X1  rc10 : suivi par etapes (New-WrSteps, Get-WrPhase, Update-WrSteps, Get-WrStepView) : etat de chaque ligne au fil
#      d une ecriture simulee (mesure, prechauffage, effacement, ecriture, controle, comparaison, reecriture), etapes qui
#      n avancent que vers l avant, verification de gw liee a l ecriture, lignes en trop retirees. rc11 (essai du
#      30/11/2026) : une seule etape en cours a la fois, lignes d information en puce, relecture puis comparaison puis
#      reecritures, resultat de la mesure (Get-WrMeasureDone), mesure non faite non cochee.
#  X3  12.15 (etape 9) : ligne du lecteur cible aux noms longs entiere, avant et pendant l ecriture, a deux tailles de page
#  X4  12.15 rc3 : ecran de fin (Show-WrResultView) : texte du bandeau et conseil entiers, la suite descend ; X5, bandeau et
#      conseil dans la partie visible de la page, a quatre largeurs.
#  X5  12.15 rc3 : conseil dans la partie visible de la page, quelle que soit sa largeur, sans plafond de hauteur.
#  X6  12.15 rc4 : cases, carte, boutons et note de l ecran de fin dans la meme largeur.
#  X7  etape 12q : carte « Rapide » d une image flux ecrite telle quelle : aucune piste verifiee par gw ; suivi de meme.
#  X7b 12.15 : la meme carte, non choisie, dit ce que son choix fera, meme si « Sur mesure » garde un format.
#  X8  etape 12u : cadres, cartes et suivi dans la partie visible d une page etroite ; places de 522 des 812 px.
#  X2  rc10 : rendu du suivi (Update-WrRunView) sur de vrais controles : textes, gras, detail sous l etape en cours,
#      hauteurs.
#  E1  rc10 : Export-WrReport : journal et tableau des pistes, meme date et heure, ligne de journal ; sans tableau.
#  S1  cablage (statique) : bouton unique de la Bibliotheque, rubrique, minuteur, ligne de l onglet, barre de l ecriture,
#      export du rapport sans PerformClick d un bouton d un autre onglet ; rc11 : resume de la mesure sur l image, dix
#      lignes avant et pendant l ecriture (huit etiquettes avant le lancement, selection commune).
#  A1  rc12 (essai de l utilisateur du 30/11/2026) : bouton « Arreter » de la page (Invoke-WrStop) : clic du bouton du
#      bas pendant une commande gw, et entre deux commandes tant que l operation continue ; rien sinon.
#  A2  rc12 : zone des pages active pendant une commande gw quand la page « Ecrire » montre l ecriture en cours (vraies
#      Set-Busy et Get-AppBusy, Test-WrRunShown, Update-PagesEnabled) ; inactive sur une autre page, apres l ecriture.
#  A3  12.14 : de meme quand la page « Assistant d alignement » montre un de ses controles en cours
#      (Test-AlignAssistShown, 196) ; inactive sur une autre page et quand le controle est fini.
# Fonctions reelles extraites par l arbre syntaxique ; controles WinForms reels jamais affiches. Non couvert : le rendu de la
# page (verifie hors ecran a la preparation de la preversion) et une ecriture reelle (essai sur materiel).
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
function Get-PeAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$all = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-4]\d\d-fn-' } | Sort-Object Name)) {
    foreach ($fd in (Get-PeAst $f.FullName).FindAll({ param($x) $x -is $tFn }, $false)) { $all[$fd.Name] = $fd }
}
$p147 = @((Get-PeAst (Join-Path $mods '147-fn-page-ecrire.ps1')).FindAll({ param($x) $x -is $tFn }, $false) | ForEach-Object { $_.Name })
$load = @($p147 + @('Set-Busy', 'Test-AlignAssistShown', 'Get-AppBusy', 'Get-CheckTrackMap', 'Test-RepIgnored', 'Get-RepUncompared', 'Exit-CheckTab', 'Enter-CheckTab', 'Start-LibWrite', 'Set-WritePreset', 'Get-ErasePassSplit', 'Get-FaceSafeWrite', 'Exit-OpOverride', 'Complete-WriteProgress', 'Get-TSpecExtras', 'Get-GwCmdUnits', 'Sort-TrackKeys', 'Format-TrackList', 'Get-TrackKeyOrder', 'Format-CylList', 'Get-RepPassWhat'))
if ($all.ContainsKey('Test-WriteErased')) { $load += 'Test-WriteErased' }      # etape 12p (170)
if ($all.ContainsKey('Get-WriteErasedOne')) { $load += 'Get-WriteErasedOne' }      # etape 12r (170)
$miss = @($load | Where-Object { -not $all.ContainsKey($_) })
if ($miss.Count) { throw "fonctions introuvables : $($miss -join ', ')" }
$sb = New-Object System.Text.StringBuilder
foreach ($n in $load) { [void]$sb.AppendLine($all[$n].Extent.Text); [void]$sb.AppendLine('') }
foreach ($st in (Get-PeAst (Join-Path $mods '040-etat-formats.ps1')).EndBlock.Statements) {
    if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and ($st.Left.Extent.Text -ceq '$script:ProgCost' -or $st.Left.Extent.Text -ceq '$script:WrRewriteShare')) { [void]$sb.AppendLine($st.Extent.Text) }
}
$gen = Join-Path $here 'gen-page-ecrire.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$script:PeLog = New-Object System.Collections.Generic.List[string]
$script:PeCalls = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:PeLog.Add($text) }
function Get-DriveLabel([string]$d) { return "L-$d" }
. $gen
$script:Theme = @{ Ok = [System.Drawing.Color]::Green; Danger = [System.Drawing.Color]::Red; WarnInk = [System.Drawing.Color]::Brown; Muted = [System.Drawing.Color]::Gray; Accent = [System.Drawing.Color]::Blue }

# =====================================================================================================================
'--- T, M : titre, carte des pistes'
$t1 = [ordered]@{
    'disque 1 sur 3' = ((Get-WrTitle @{ Title = 'Jeu'; DiskNo = 1; DiskTot = 3 }) -ceq 'Écrire « Jeu », disque 1 sur 3')
    'disque 2, total inconnu' = ((Get-WrTitle @{ Title = 'Jeu'; DiskNo = 2; DiskTot = 0 }) -ceq 'Écrire « Jeu », disque 2')
    'sans numero' = ((Get-WrTitle @{ Title = 'Jeu'; DiskNo = 0; DiskTot = 0 }) -ceq 'Écrire « Jeu »')
    'sans image' = ((Get-WrTitle $null) -ceq 'Écrire')
}
$t1Bad = @($t1.Keys | Where-Object { -not $t1[$_] })
Chk 'T1' ($t1Bad.Count -eq 0) "titre de la page : « Ecrire « titre », disque N sur T », numero seul, sans numero, sans image ; ecarts : $(if ($t1Bad.Count) { $t1Bad -join ', ' } else { 'aucun' })"
$repM = @{ State = @{ '0.0' = @{ Level = 0 }; '0.1' = @{ Level = 0 }; '1.0' = @{ Level = 1 }; '1.1' = @{ Level = 2 }; '2.0' = @{ Bad = $true; Level = 2 }; '2.1' = @{ Level = 0; Unjudged = $true }; '3.0' = @{ Level = 2; Weak = $true }; '3.1' = @{ Level = 0; Content = 'diff' } }
           Rewrites = @{ '0.1' = 2; '1.1' = 3; '1.0' = 1 }; Ignore = @{ '3.0' = $true } }
$repM.State['3.1'].Level = 2
$mm = Get-CheckTrackMap $repM
$mt = (@($mm.Keys | Sort-Object) | ForEach-Object { "$_=$($mm[$_])" }) -join ' '
$mm2 = Get-CheckTrackMap @{ State = @{ '5.0' = @{ Level = 1 }; '5.1' = @{ Level = 1 } }; Weak = @('5.0'); Rewrites = @{ '5.0' = 3 } }
$mt2 = (@($mm2.Keys | Sort-Object) | ForEach-Object { "$_=$($mm2[$_])" }) -join ' '
# rc12 : ecriture pour un lecteur cible : piste saine qui compte encore des erreurs apres les passes (Rep.StrictLeft) : a
# surveiller ; sans passe de reecriture (Round 0) : inchangee, comme le verdict
$mm3 = Get-CheckTrackMap @{ State = @{ '6.0' = @{ Level = 0 }; '6.1' = @{ Level = 0 } }; StrictLeft = @('6.1'); Round = 3; Rewrites = @{ '6.1' = 3 } }
$mt3 = (@($mm3.Keys | Sort-Object) | ForEach-Object { "$_=$($mm3[$_])" }) -join ' '
$mm4 = Get-CheckTrackMap @{ State = @{ '6.1' = @{ Level = 0 } }; StrictLeft = @('6.1'); Round = 0 }
$mt4 = (@($mm4.Keys | Sort-Object) | ForEach-Object { "$_=$($mm4[$_])" }) -join ' '
Chk 'M1' ($mt -ceq '0.0=ok 0.1=rew 1.0=watch 1.1=weak 2.0=bad 2.1=skip 3.0=skip 3.1=bad' -and $mt2 -ceq '5.0=weak 5.1=watch' -and $mt3 -ceq '6.0=ok 6.1=watch' -and $mt4 -ceq '6.1=ok' -and (Get-CheckTrackMap $null).Count -eq 0) "etat de chaque piste du controle pour la carte : $mt (reecrite puis saine, a surveiller, critique, piste sans flux et contenu different de l image : illisibles, non jugee, ignoree) ; piste encore faible a la fin (Rep.Weak) : faible, comme le verdict ($mt2) ; rc12 : encore en erreur apres les passes d une ecriture pour un lecteur cible : a surveiller ($mt3), sans passe : inchangee ($mt4)"

# =====================================================================================================================
'--- R : ecran de fin'
$gA = @{ Recs = @(@{ Kind = 'image'; SetId = 's1'; Info = @{ DiskNo = 1 } }, @{ Kind = 'zip'; SetId = 's1'; Info = @{ DiskNo = 2 } }, @{ Kind = 'zip'; SetId = 's2'; Info = @{ DiskNo = 3 } }) }
$sel1 = @{ Path = 'x.adf'; Source = 'x.adf'; Title = 'Jeu'; DiskNo = 1; DiskTot = 3; Rec = $gA.Recs[0]; Game = $gA }
$prev = @{ Level = 0; Marker = 'avant' }
function New-PeRun($sel = $sel1, [string]$tgt = '') { return @{ Start = (Get-Date).AddSeconds(-348); Mode = 'slow'; Sel = $sel; Last = $prev; Done = $false; Drive = 'A'; Target = $tgt } }
function New-PeCheck([int]$lvl, [int]$ok = 160, [bool]$gwErr = $false) { return @{ Ok = ($lvl -eq 0); Level = $lvl; Short = $(if ($lvl -eq 0) { "$ok/160 pistes saines" } else { '3 piste(s) faible(s) : 12.0' }); Measured = 160; Healthy = $ok; Rewrites = 2; GwError = $gwErr; Score = 91; ScoreLvl = 0; Map = @{ '0.0' = 'ok' } } }
$r1 = [ordered]@{}
$script:LastCheck = $prev
$script:LibOpLast = $null; $r1['sans issue : rien'] = ($null -eq (Get-WrResult (New-PeRun)))
$script:LibOpLast = @{ Written = $false; Stopped = $false; Refused = $true }; $r1['refusee : rien'] = ($null -eq (Get-WrResult (New-PeRun)))
$script:LibOpLast = @{ Written = $false; Stopped = $false; Refused = $false }; $r1['rien d ecrit : rien'] = ($null -eq (Get-WrResult (New-PeRun)))
$script:LibOpLast = @{ Written = $true; Stopped = $true; Refused = $false }
$rs = Get-WrResult (New-PeRun)
$r1['arret'] = ($rs.Kind -ceq 'stop' -and $rs.Title -ceq 'Écriture arrêtée' -and $rs.Primary.Act -ceq 'again' -and -not $rs.Map -and $rs.Text -clike '« Jeu », disque 1 sur 3, écrit par le lecteur L-A : *')
$script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }
$script:LastCheck = New-PeCheck 0
$ro = Get-WrResult (New-PeRun)
$r1['reussie, disque suivant'] = ($ro.Kind -ceq 'ok' -and $ro.Title -ceq 'Écriture réussie' -and $ro.Primary.Act -ceq 'next' -and $ro.Primary.Text -ceq 'ÉCRIRE LE DISQUE 2' -and [object]::ReferenceEquals($ro.Next, $gA.Recs[1]) -and $ro.Map.Count -eq 1)
$r1['cases'] = ((@($ro.Tiles | ForEach-Object { "$($_.Cap)=$($_.Val)" }) -join ' | ') -ceq 'Pistes saines=160 sur 160 | Qualité de lecture=91 · excellente | Pistes réécrites=2 | Durée=5 min 48 s' -and $ro.Tiles[0].Ink -ceq 'ok')
$r1['texte'] = ($ro.Text -ceq '« Jeu », disque 1 sur 3, écrit par le lecteur L-A. Contrôle : 160/160 pistes saines.')
$rt = Get-WrResult (New-PeRun $sel1 '0')
$r1['lecteur cible'] = ($rt.Text -clike '« Jeu », disque 1 sur 3, écrit par le lecteur L-A pour le lecteur L-0.*' -and $rt.Advice -clike 'La disquette est prête pour le lecteur L-0.*')
# 12.13 : ecriture pour un lecteur cible : la qualite affichee est celle relue par le lecteur qui a ecrit ; sans lecteur
# cible ou sans qualite mesuree : rien
$peNs = New-PeCheck 0; $peNs.Score = $null; $script:LastCheck = $peNs; $rtn = Get-WrResult (New-PeRun $sel1 '0'); $script:LastCheck = New-PeCheck 0
$r1['lecteur cible : qualite relue par le lecteur qui a ecrit'] = ($rt.Advice.EndsWith("`nQualité relue par le lecteur L-A et jugée pour le lecteur L-0, dont la lecture n'est pas mesurée.") -and $ro.Advice -notlike '*jugée pour le lecteur*' -and $rtn.Advice -notlike '*jugée pour le lecteur*')
$sel3 = @{ Path = 'x.adf'; Source = 'x.adf'; Title = 'Jeu'; DiskNo = 2; DiskTot = 3; Rec = $gA.Recs[1]; Game = $gA }
$r3 = Get-WrResult (New-PeRun $sel3)
$r1['dernier disque du jeu : une autre disquette'] = ($r3.Primary.Act -ceq 'again' -and $r3.Primary.Text -ceq 'ÉCRIRE UNE AUTRE DISQUETTE' -and $null -eq $r3.Next)
$script:LastCheck = New-PeCheck 2
$rw = Get-WrResult (New-PeRun)
$r1['a verifier'] = ($rw.Kind -ceq 'watch' -and $rw.Title -ceq 'Écriture à vérifier' -and $rw.Primary.Act -ceq 'again')
$script:LastCheck = New-PeCheck 3 157
$rr = Get-WrResult (New-PeRun)
$r1['a refaire'] = ($rr.Kind -ceq 'redo' -and $rr.Title -ceq 'Écriture à refaire' -and $rr.Primary.Text -ceq 'RÉESSAYER, AUTRE DISQUETTE' -and $rr.Advice -clike '*Les 157 autres pistes sont saines*' -and $rr.Tiles[0].Val -ceq '157 sur 160' -and $rr.Tiles[0].Ink -ceq 'err')
$r1['a refaire : qualite des pistes lisibles, sans qualificatif'] = ($rr.Tiles[1].Cap -ceq 'Qualité des pistes lisibles' -and $rr.Tiles[1].Val -ceq '91' -and $rr.Tiles[1].Ink -ceq 'muted' -and $rw.Tiles[1].Cap -ceq 'Qualité de lecture' -and $rw.Tiles[1].Val -ceq '91 · excellente')
# 12.15 rc3 : copie de flux dont les seules pistes en cause sont a la limite de la source : la disquette n est pas accusee
$script:LastCheck = New-PeCheck 2 158; $script:LastCheck.SrcLim = @('4.1', '7.1'); $script:LastCheck.LimOnly = $true
$rlm = Get-WrResult (New-PeRun); $script:LastCheck.LimOnly = $false; $rlo = Get-WrResult (New-PeRun)
$r1['limite de la source seule : disquette non accusee'] = ($rlm.Kind -ceq 'watch' -and $rlm.Advice -ceq "Piste(s) 4.1, 7.1 : le jitter était déjà élevé dans l'image. Une autre disquette n'y changerait probablement rien : essayez celle-ci sur sa machine, ou refaites la capture de l'original, têtes nettoyées. Le détail de chaque piste est dans « Qualité & alignement »." -and $rlm.Primary.Text -ceq 'ÉCRIRE UNE AUTRE DISQUETTE' -and $rlo.Advice -clike 'Que faire ? Prenez une autre disquette*')
# Meme cas, une de ces pistes critique a la relecture : ecriture a refaire : ni « essayez celle-ci », ni la seule autre disquette
$script:LastCheck = New-PeCheck 3 158; $script:LastCheck.SrcLim = @('4.1', '7.1'); $script:LastCheck.LimOnly = $true
$rlc = Get-WrResult (New-PeRun); $script:Lang = 'en'; $rle = Get-WrResult (New-PeRun); $script:Lang = 'fr'
$r1['limite de la source seule, piste critique : capture a refaire'] = ($rlc.Kind -ceq 'redo' -and $rlc.Title -ceq 'Écriture à refaire' -and $rlc.Advice -ceq ("Piste(s) 4.1, 7.1 : le jitter était déjà élevé dans l'image, et la relecture trouve au moins une de ces pistes critique. Une autre disquette n'y changerait probablement rien : refaites la capture de l'original, têtes nettoyées, puis écrivez cette nouvelle image. Le détail de chaque piste est dans « Qualité & alignement »." + "`n" + 'Les 158 autres pistes sont saines : la disquette peut servir à un essai, pas à une copie de conservation.') -and $rlc.Primary.Text -ceq 'ÉCRIRE UNE AUTRE DISQUETTE' -and $rle.Advice -clike 'Track(s) 4.1, 7.1: the jitter was already high in the image, and at least one of these tracks is critical*')
# 12.15 rc3 : seule raison, des pistes de la table par motif non comparees (PatOnly) : meme disquette ; avec une autre raison (sans
# PatOnly) ou une pire piste mauvaise : conseil habituel
$script:LastCheck = New-PeCheck 3 157; $script:LastCheck.PatOnly = $true
$rpo = Get-WrResult (New-PeRun); $script:Lang = 'en'; $rpe = Get-WrResult (New-PeRun); $script:Lang = 'fr'
$script:LastCheck.ScoreLvl = 3; $rpq = Get-WrResult (New-PeRun); $script:LastCheck.Score = $null; $rpn = Get-WrResult (New-PeRun); $script:LastCheck = New-PeCheck 3 157; $script:LastCheck.PatOnly = $false; $rpf = Get-WrResult (New-PeRun)
$poA = "Que faire ? Réécrivez l'image sur cette même disquette : rien ne la met en cause, mais le contenu d'une partie de ses pistes n'a pas pu être vérifié. Le détail de chaque piste est dans « Qualité & alignement »."
$r1['table par motif, pistes non verifiees seules : meme disquette'] = ($rpo.Kind -ceq 'redo' -and $rpo.Advice -ceq $poA -and $rpo.Primary.Text -ceq 'RÉÉCRIRE LA DISQUETTE' -and $rpo.Primary.Act -ceq 'again' -and $rpn.Advice -ceq $poA -and $rpe.Primary.Text -ceq 'WRITE THE DISK AGAIN' -and $rpe.Advice.StartsWith('What to do? Write the image again on this same disk: ') -and -not $rpe.Advice.Contains('piste'))
$r1['table par motif, autre raison ou pire piste mauvaise : conseil habituel'] = ($rpq.Advice -ceq $rr.Advice -and $rpq.Primary.Text -ceq 'RÉESSAYER, AUTRE DISQUETTE' -and $rpf.Advice -ceq $rr.Advice -and $rpf.Primary.Text -ceq $rr.Primary.Text)
$script:LastCheck = New-PeCheck 0 160 $true
$rg = Get-WrResult (New-PeRun)
$r1['erreur de gw : a refaire'] = ($rg.Kind -ceq 'redo' -and $rg.Advice -notlike '*autres pistes sont saines*')
$script:LastCheck = $prev
$script:WriteProgLast = @{ Text = 'Écriture terminée.'; Ok = $true; Check = $false }
$rd = Get-WrResult (New-PeRun)
$r1['rapide terminee'] = ($rd.Kind -ceq 'done' -and $rd.Title -ceq 'Écriture terminée' -and -not $rd.Map -and $rd.Primary.Act -ceq 'next' -and $rd.Tiles[1].Val -ceq 'réussie')
$script:WriteProgLast = @{ Text = 'Écriture interrompue : voir le journal.'; Ok = $false; Check = $false }
$rf = Get-WrResult (New-PeRun)
$r1['rapide interrompue'] = ($rf.Kind -ceq 'fail' -and $rf.Title -ceq 'Écriture interrompue' -and $rf.Primary.Act -ceq 'again' -and $rf.Tiles[1].Ink -ceq 'err')
$script:WriteProgLast = $null
$rn = Get-WrResult (New-PeRun)
$r1['bilan d une ecriture precedente ignore, fin de barre absente : interrompue'] = ($rn.Kind -ceq 'fail')
# 12.12 finale (demande de l utilisateur du 30/11/2026) : score de la pire piste, sa piste dans le titre de la case, encre
# de son niveau (moyen : orange, mauvais : rouge) ; ecriture a refaire : pire piste lisible, sans qualificatif
$script:LastCheck = New-PeCheck 0; $script:LastCheck.Worst = '79.1'; $script:LastCheck.Score = 255; $script:LastCheck.ScoreLvl = 2
$rq2 = Get-WrResult (New-PeRun)
$script:LastCheck.ScoreLvl = 3; $script:LastCheck.Score = 420; $rq3 = Get-WrResult (New-PeRun)
$script:LastCheck.ScoreLvl = 1; $script:LastCheck.Score = 150; $rq1 = Get-WrResult (New-PeRun)
$script:LastCheck = New-PeCheck 3 157; $script:LastCheck.Worst = '79.1'; $script:LastCheck.Score = 255; $script:LastCheck.ScoreLvl = 2
$rqr = Get-WrResult (New-PeRun)
$r1['saine mais pire piste mauvaise : a verifier'] = ($rq3.Kind -ceq 'watch' -and $rq3.Title -ceq 'Écriture à vérifier' -and $rq3.Advice.StartsWith('Toutes les pistes sont saines, mais la piste 79.1 a une mauvaise qualité de lecture (score 420).') -and $rq2.Kind -ceq 'ok' -and $rq1.Kind -ceq 'ok')
$r1['qualite : pire piste'] = ($rq2.Tiles[1].Cap -ceq 'Qualité, pire piste 79.1' -and $rq2.Tiles[1].Val -ceq '255 · moyenne' -and $rq2.Tiles[1].Ink -ceq 'warn' -and $rq3.Tiles[1].Val -ceq '420 · mauvaise' -and $rq3.Tiles[1].Ink -ceq 'err' -and $rq1.Tiles[1].Val -ceq '150 · bonne' -and $rq1.Tiles[1].Ink -ceq 'text')
$r1['a refaire : pire piste lisible'] = ($rqr.Kind -ceq 'redo' -and $rqr.Tiles[1].Cap -ceq 'Pire piste lisible, 79.1' -and $rqr.Tiles[1].Val -ceq '255' -and $rqr.Tiles[1].Ink -ceq 'muted')
$script:LastCheck = $prev
# 12.16 : disquette protegee en ecriture, refusee des la premiere commande : issue de la vraie Get-WriteProgEnd (commandes pas finies)
$lwP = $lblWCal; $lblWCal = New-Object System.Windows.Forms.Label; $lblWCal.Text = 'e'
$fgP = ${function:Get-ProgPlanFrac}; function Get-ProgPlanFrac { return 0.25 }; $script:ProgFailed = $true; $script:GwLastIncomplete = $true
$genW = Join-Path $here 'gen-fin-barre.ps1'; [System.IO.File]::WriteAllText($genW, ([string]$all['Get-WriteProgEnd'].Extent.Text).Replace('function Get-WriteProgEnd(', 'function Get-WpEndReal('), (New-Object System.Text.UTF8Encoding($true))); . $genW
foreach ($c in $false, $true) {
    $wpR = @{ Seg = 'write'; Text = 'e'; Check = $c }; $t = [string](Get-WpEndReal $wpR); $script:WriteProgLast = @{ Text = $t; Ok = [bool]$script:WriteProgEndOk; Check = $c; Wrote = [bool]$script:WriteProgWrote; Seg = 'write'; Ver = '' }
    $n = $(if ($c) { 'controle prevu' } else { 'sans controle' })
    $script:GwWrProtFirst = $true; $x = Get-WrResult (New-PeRun); $script:Lang = 'en'; $y = Get-WrResult (New-PeRun); $script:Lang = 'fr'
    $r1["protegee en ecriture, $n"] = ($x.Kind -ceq 'fail' -and $x.Title -ceq 'Écriture interrompue' -and $x.Text -ceq "« Jeu », disque 1 sur 3. Disquette protégée en écriture : rien n'a été effacé ni écrit." -and $x.Advice -ceq "Que faire ? Retirez la protection de la disquette, puis relancez l'écriture." -and $x.Primary.Text -ceq 'RÉÉCRIRE LA DISQUETTE' -and $x.Primary.Act -ceq 'again' -and $x.Tiles[1].Val -ceq 'non faite' -and $x.Tiles[1].Ink -ceq 'muted' -and @($x.Tiles).Count -eq 4)
    $r1["protegee en ecriture, $n, anglais"] = ($y.Text.EndsWith('. Write-protected disk: nothing was erased or written.') -and $y.Advice -ceq 'What to do? Remove the write protection of the disk, then start the write again.' -and $y.Primary.Text -ceq 'WRITE THE DISK AGAIN')
    $script:GwWrProtFirst = $false; $x = Get-WrResult (New-PeRun)
    $r1["autre echec, $n : textes d avant"] = ($x.Kind -ceq 'fail' -and $x.Text -clike "*L'écriture n'est pas allée à son terme : voir le journal." -and $x.Advice -ceq "Que faire ? Relancez l'écriture, ou prenez une autre disquette." -and $x.Primary.Text -ceq 'RÉESSAYER, AUTRE DISQUETTE' -and $x.Tiles[1].Ink -ceq 'err')
}
$script:WriteProgLast = @{ Text = 'Écriture terminée.'; Ok = $true; Check = $false }; $script:GwWrProtFirst = $true; $x = Get-WrResult (New-PeRun); $script:GwWrProtFirst = $false
$r1['ecriture reussie, etat reste vrai : rien'] = ($x.Kind -ceq 'done')
$lblWCal = $lwP; if ($fgP) { Set-Item function:Get-ProgPlanFrac $fgP } else { Remove-Item function:Get-ProgPlanFrac }; $script:ProgFailed = $false; $script:GwLastIncomplete = $false; $script:WriteProgLast = $null
# 12.16 : meme verdict que l avis de fin de la Bibliotheque (Get-CheckKind, Show-LibEndNotice)
$ckF = [bool](Get-Command Get-CheckKind -ErrorAction SilentlyContinue); $ckO = @()
foreach ($c in @(@(0, 0, $false, 'ok'), @(0, 3, $false, 'watch'), @(2, 0, $false, 'watch'), @(3, 0, $false, 'redo'), @(0, 0, $true, 'redo'))) {
    $script:LastCheck = New-PeCheck $c[0] 160 $c[2]; $script:LastCheck.ScoreLvl = $c[1]; $ck1 = [string](Get-WrResult (New-PeRun)).Kind
    if (-not $ckF -or $ck1 -cne $c[3] -or (Get-CheckKind $script:LastCheck) -cne $ck1) { $ckO += $c[3] }
}
$r1['meme verdict que l avis de la Bibliotheque'] = ($ckF -and $ckO.Count -eq 0 -and (Get-CheckKind $null) -ceq '')
$script:LastCheck = $prev
$r1Bad = @($r1.Keys | Where-Object { -not $r1[$_] })
Chk 'R1' ($r1Bad.Count -eq 0) "ecran de fin : $(@($r1.Keys) -join ' ; ') ; ecarts : $(if ($r1Bad.Count) { $r1Bad -join ', ' } else { 'aucun' })"
# Etape 12p : fins sans bilan du controle. $c : Mode, Ctl, WriteProgLast, verdict, texte, cases, conseil, bouton
function New-PeEnd([string]$mode, $ctl, $wp) { $x = New-PeRun $sel4; $x.Mode = $mode; $x.Ctl = $ctl; $script:WriteProgLast = $wp; return $x }
$sel4 = @{ Path = 'x.adf'; Source = 'x.adf'; Title = 'Jeu'; DiskNo = 0; DiskTot = 0 }
$script:LastCheck = $prev; $script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }
$by4 = '« Jeu », écrit par le lecteur L-A. '; $aSl = "La qualité de lecture n'a pas été mesurée : choisissez « Soignée » pour un contrôle de toutes les pistes."
$aNa = "La qualité de lecture n'a pas été mesurée : le contrôle de toutes les pistes ne s'applique pas à cette écriture (image GCR .g64)."
$no = @{ Ask = 'no'; Why = ''; NoVer = $false }; $nv = @{ Ask = 'no'; Why = ''; NoVer = $true }; $na = @{ Ask = 'na'; Why = 'image GCR .g64'; NoVer = $false }; $ng = @{ Ask = 'no'; Why = 'image GCR .g64'; NoVer = $false }; $ye = @{ Ask = 'yes'; Why = ''; NoVer = $true }
function New-PeWp([bool]$ok, [bool]$chk = $false, [string]$ver = '', [bool]$wrote = $ok, [string]$seg = 'write') { return @{ Text = ''; Ok = $ok; Check = $chk; Ver = $ver; Wrote = $wrote; Seg = $seg } }
$r3c = @(
    @{ N = 'rapide verifiee'; M = 'fast'; C = $no; W = (New-PeWp $true $false 'all'); K = 'done'; T = 'Écriture rapide : chaque piste vérifiée par gw.'; V = 'non demandé|réussie'; A = $aSl; P = 'ÉCRIRE UNE AUTRE DISQUETTE' }
    @{ N = 'rapide, flux ou piste sans verification possible'; M = 'fast'; C = $no; W = (New-PeWp $true $false 'none'); K = 'done'; T = 'Écriture rapide : aucune piste vérifiée par gw.'; V = 'non demandé|non faite'; A = $aSl; P = 'ÉCRIRE UNE AUTRE DISQUETTE' }
    @{ N = 'rapide, bilan absent : plan'; M = 'fast'; C = $nv; W = (New-PeWp $true); K = 'done'; T = 'Écriture rapide : aucune piste vérifiée par gw.'; V = 'non demandé|non faite'; A = $aSl; P = 'ÉCRIRE UNE AUTRE DISQUETTE' }
    @{ N = 'verification partielle'; M = 'fast'; C = $no; W = (New-PeWp $true $false 'some'); K = 'done'; T = 'Écriture rapide : seule une partie des pistes a été vérifiée par gw.'; V = 'non demandé|partielle'; A = $aSl; P = 'ÉCRIRE UNE AUTRE DISQUETTE' }
    @{ N = 'sur mesure sans verification'; M = 'custom'; C = $nv; W = (New-PeWp $true $false 'none'); K = 'done'; T = 'Écriture sur mesure : aucune piste vérifiée par gw.'; V = 'non demandé|non faite'; A = $aSl; P = 'ÉCRIRE UNE AUTRE DISQUETTE' }
    @{ N = 'soignee, controle non applicable'; M = 'slow'; C = $na; W = (New-PeWp $true $false 'all'); K = 'done'; T = 'Écriture soignée : chaque piste vérifiée par gw.'; V = 'non applicable|réussie'; A = $aNa; P = 'ÉCRIRE UNE AUTRE DISQUETTE' }
    @{ N = 'rapide, image que « Soignee » ne controlerait pas'; M = 'fast'; C = $ng; W = (New-PeWp $true $false 'all'); K = 'done'; T = 'Écriture rapide : chaque piste vérifiée par gw.'; V = 'non demandé|réussie'; A = $aNa; P = 'ÉCRIRE UNE AUTRE DISQUETTE' }
    @{ N = 'ecriture en echec, controle prevu'; M = 'slow'; C = $ye; W = (New-PeWp $false $true '' $false); K = 'fail'; T = "L'écriture n'est pas allée à son terme : voir le journal."; V = 'non fait|non faite'; A = "Que faire ? Relancez l'écriture, ou prenez une autre disquette."; P = 'RÉESSAYER, AUTRE DISQUETTE' }
    @{ N = 'ecriture en echec, rapide'; M = 'fast'; C = $no; W = (New-PeWp $false); K = 'fail'; T = "L'écriture n'est pas allée à son terme : voir le journal."; V = 'non demandé|en échec'; A = "Que faire ? Relancez l'écriture, ou prenez une autre disquette."; P = 'RÉESSAYER, AUTRE DISQUETTE' }
    @{ N = 'premiere relecture en echec'; M = 'slow'; C = $ye; W = (New-PeWp $false $true 'none' $true 'check'); K = 'watch'; T = 'Écriture terminée, mais contrôle interrompu : voir le journal.'; V = 'interrompu|non faite'; A = "Que faire ? Relancez l'écriture pour que toutes les pistes soient contrôlées : la disquette n'est pas mise en cause, mais sa lecture n'a pas été jugée."; P = 'RÉÉCRIRE LA DISQUETTE' }
    @{ N = 'aucune piste a relire'; M = 'custom'; C = $ye; W = (New-PeWp $false $true 'all' $true); K = 'watch'; T = 'Écriture terminée, mais contrôle non fait : voir le journal.'; V = 'non fait|réussie'; A = "La qualité de lecture n'a pas été mesurée : le journal dit pourquoi le contrôle n'a pas eu lieu."; P = 'ÉCRIRE UNE AUTRE DISQUETTE' }
)
$r3b = @()
foreach ($c in $r3c) {
    $x = Get-WrResult (New-PeEnd $c.M $c.C $c.W)
    $v = "$($x.Tiles[0].Val)|$($x.Tiles[1].Val)"
    if ($x.Kind -cne $c.K -or $x.Text -cne ($by4 + $c.T) -or $v -cne $c.V -or $x.Advice -cne $c.A -or $x.Primary.Text -cne $c.P -or $x.Primary.Act -cne 'again' -or $x.Map) { $r3b += "$($c.N) : $($x.Kind) « $($x.Text) » $v « $($x.Advice) » $($x.Primary.Text)" }
    $script:Lang = 'en'; $y = Get-WrResult (New-PeEnd $c.M $c.C $c.W); $script:Lang = 'fr'
    foreach ($t in @($y.Text, $y.Advice, $y.Primary.Text, $y.Title) + @($y.Tiles | ForEach-Object { $_.Val; $_.Cap })) { if ([string]$t -cmatch '[éèàêÉ]|\{\d\}|piste|disquette|contrôle' -and [string]$t -cnotmatch '\(image GCR') { $r3b += "$($c.N), anglais : « $t »" } }
}
# Arretee par l utilisateur pendant la premiere relecture : comme avant
$script:LibOpLast = @{ Written = $true; Stopped = $true; Refused = $false }; $x = Get-WrResult (New-PeEnd 'slow' $ye (New-PeWp $false $true 'none' $true 'check')); if ($x.Kind -cne 'stop') { $r3b += "arretee : $($x.Kind)" }
# Etape 12r : arretee pendant l effacement qui precede l ecriture : la phrase du journal (Get-WriteStopEraseText), rien d ecrit
$rsOff = $x
foreach ($t in "Écriture arrêtée pendant l'effacement : rien n'a été écrit ; les pistes déjà effacées sont vierges.", "Écriture arrêtée pendant l'effacement : rien n'a été écrit ; la piste 0.0 a peut-être été effacée.") { foreach ($m in 'slow', 'fast') {
    $script:LibOpLast = @{ Written = $true; Stopped = $true; Refused = $false; EraseStop = $t }; $x = Get-WrResult (New-PeEnd $m $ye (New-PeWp $false $true 'none' $true 'check'))
    if ($x.Kind -cne 'stop' -or $x.Text -cne "$(([string]$x.Text).Substring(0, ([string]$x.Text).Length - $t.Length))$t" -or $x.Tiles[1].Val -cne 'non faite' -or $x.Title -cne $rsOff.Title -or $x.Advice -cne $rsOff.Advice -or $x.Primary.Text -cne $rsOff.Primary.Text -or $x.Text -ceq $rsOff.Text) { $r3b += "arretee pendant l effacement, $m : « $($x.Text) » « $($x.Tiles[1].Val) »" }
} }
$script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }
# gw en cause pendant une reecriture du controle ; piste refusee a sa verification : conseil habituel
$script:LastCheck = New-PeCheck 3 157 $true; $x = Get-WrResult (New-PeRun); $script:LastCheck.GwVerFail = $true; $y = Get-WrResult (New-PeRun); $script:LastCheck = $prev
if ($x.Kind -cne 'redo' -or $x.Advice -cne "Que faire ? Relancez l'écriture : gw s'est arrêté pendant le contrôle, la disquette n'est pas forcément en cause. Le journal dit ce qui s'est passé. Le détail de chaque piste est dans « Qualité & alignement »." -or $x.Primary.Text -cne 'RÉÉCRIRE LA DISQUETTE') { $r3b += "gw en cause : « $($x.Advice) » $($x.Primary.Text)" }
if ($y.Advice -notlike "Que faire ? Prenez une autre disquette : c'est le plus sûr.*" -or $y.Primary.Text -cne 'RÉESSAYER, AUTRE DISQUETTE') { $r3b += "piste refusee : « $($y.Advice) »" }
Chk 'R3' ($r3b.Count -eq 0) "fins sans bilan du controle ($($r3c.Count) cas, francais et anglais), gw en cause pendant une reecriture : textes, cases, conseil et bouton vrais ; ecarts : $(if ($r3b.Count) { $r3b -join ' // ' } else { 'aucun' })"
# Y21 (12.16) : ecriture de la page arretee par le surveillant (LibOpLast.Hang) : ecran de fin ; ecriture d essai : retour aux choix (U3)
$y21 = @(); $y21A = "Que faire ? Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis réécrivez l'image en entier."; $y21S = "Que faire ? Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis relancez cette écriture avec le même champ Pistes (« c=0-3 ») ; n'écrivez pas les autres pistes."
$y21T = "« Jeu », écrit par le lecteur L-A : gw ne répondait plus pendant l'écriture de la piste 2.1. La disquette n'est pas utilisable telle quelle."
foreach ($c in @(@{ N = 'rapide'; M = 'fast'; C = $no; W = (New-PeWp $false); V = 'non demandé|incomplète|err' }, @{ N = 'fichier derive de l image, champ Pistes'; M = 'fast'; C = $nv; W = (New-PeWp $false); Not = $true; Sel = 'c=0-3'; V = 'non demandé|non faite|muted' },
                 @{ N = 'soignee'; M = 'slow'; C = $ye; W = (New-PeWp $false $true); V = 'non fait|non faite|muted' }, @{ N = 'soignee, bilan de gw recu a l arret'; M = 'slow'; C = $no; W = (New-PeWp $false $true 'all' $true); V = 'non fait|incomplète|err' }, @{ N = 'controle non applicable'; M = 'slow'; C = $na; W = (New-PeWp $false); V = 'non applicable|incomplète|err' })) {
    $script:LibOpLast = @{ Written = (-not $c.Not); Stopped = $false; Refused = $false; Hang = @{ Track = '2.1'; Cal = $false; Sel = [string]$c.Sel } }; $x = Get-WrResult (New-PeEnd $c.M $c.C $c.W)
    if (-not $x) { $y21 += "$($c.N) : pas d ecran de fin"; continue }; $v = "$($x.Tiles[0].Val)|$($x.Tiles[1].Val)|$($x.Tiles[1].Ink)"
    if ($x.Kind -cne 'fail' -or $x.Title -cne 'Écriture interrompue' -or $x.Text -cne $y21T -or $v -cne $c.V -or $x.Advice -cne $(if ($c.Sel) { $y21S } else { $y21A }) -or $x.Primary.Text -cne 'RÉÉCRIRE LA DISQUETTE' -or $x.Primary.Act -cne 'again') { $y21 += "$($c.N) : $($x.Kind) « $($x.Text) » $v « $($x.Advice) » $($x.Primary.Text)" }
    $script:Lang = 'en'; $y = Get-WrResult (New-PeEnd $c.M $c.C $c.W); $script:Lang = 'fr'; foreach ($t in @($y.Text, $y.Advice, $y.Primary.Text, $y.Title) + @($y.Tiles | ForEach-Object { $_.Val; $_.Cap })) { if ([string]$t -cmatch '[éèàêÉ]|\{\d\}|piste|disquette|contrôle') { $y21 += "$($c.N), anglais : « $t »" } }
}
# Arret demande par l utilisateur, bilan du controle : textes d avant ; ecriture d essai : pas d ecran de fin
$script:LibOpLast = @{ Written = $true; Stopped = $true; Refused = $false; Hang = @{ Track = '2.1'; Cal = $false; Sel = '' } }; $x = Get-WrResult (New-PeEnd 'fast' $no (New-PeWp $false)); if ($x.Kind -cne 'stop') { $y21 += "arretee par l utilisateur : $($x.Kind)" }
$script:LibOpLast.Stopped = $false; $script:LastCheck = New-PeCheck 3 157 $true; $x = Get-WrResult (New-PeRun); $script:LastCheck = $prev; if ($x.Kind -cne 'redo' -or -not $x.Advice.StartsWith("Que faire ? Relancez l'écriture : gw s'est arrêté pendant le contrôle")) { $y21 += "bilan du controle : $($x.Kind) « $($x.Advice) »" }
$script:LibOpLast = @{ Written = $false; Stopped = $false; Refused = $false; Hang = @{ Track = '2.1'; Cal = $true; Sel = '' } }; if (Get-WrResult (New-PeEnd 'fast' $no (New-PeWp $false))) { $y21 += 'ecriture d essai : ecran de fin' }
$script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }
Chk 'Y21' ($y21.Count -eq 0) "ecriture arretee par le surveillant : ecran de fin vrai, francais et anglais, champ Pistes redit ; arret demande et bilan du controle : textes d avant ; ecriture d essai : pas d ecran de fin ; ecarts : $(if ($y21.Count) { $y21 -join ' // ' } else { 'aucun' })"
$r4b = @()
if (-not $all.ContainsKey('Get-WrCtl')) { $r4b += 'Get-WrCtl absente' }
else {
    $txtWFile = New-Object System.Windows.Forms.TextBox; $txtWFile.Text = 'x.g64'; $cmbWFmt = New-Object System.Windows.Forms.ComboBox
    function Get-WriteCheckBlocker([string]$p, [string]$f) { if ($p -like '*.g64') { return 'image GCR .g64' }; return $null }
    foreach ($c in @(@{ S = @(@{ K = 'check'; Skip = $true; Crit = $true }, @{ K = 'verify'; Skip = $false; Tie = 'heads' }); W = 'na|image GCR .g64|False' }, @{ S = @(@{ K = 'check'; Skip = $true; Crit = $false }, @{ K = 'verify'; Skip = $true; Tie = 'heads' }); W = 'no|image GCR .g64|True' }, @{ S = @(@{ K = 'check'; Crit = $false }, @{ K = 'verify'; Skip = $false; Tie = 'check' }); W = 'yes|image GCR .g64|True' })) {
        $x = Get-WrCtl @{ Segs = $c.S }; if ("$($x.Ask)|$($x.Why)|$($x.NoVer)" -cne $c.W) { $r4b += "$($x.Ask)|$($x.Why)|$($x.NoVer) au lieu de $($c.W)" }
    }
    $txtWFile.Text = 'x.adf'; $x = Get-WrCtl $null; if ($x.Ask -or $x.Why -or $x.NoVer) { $r4b += 'sans plan' }
}
Chk 'R4' ($r4b.Count -eq 0) "ce que le plan dit du controle et de la verification de gw au lancement ; ecarts : $(if ($r4b.Count) { $r4b -join ' // ' } else { 'aucun' })"
$f1 = [ordered]@{ '48 s' = ((Format-WrDuration ([TimeSpan]::FromSeconds(48))) -ceq '48 s'); '5 min 08 s' = ((Format-WrDuration ([TimeSpan]::FromSeconds(308))) -ceq '5 min 08 s'); '1 h 02 min' = ((Format-WrDuration ([TimeSpan]::FromSeconds(3725))) -ceq '1 h 02 min') }
$wordOk = ((@(0, 1, 2, 3) | ForEach-Object { Get-WrScoreWord $_ }) -join ',') -ceq 'excellente,bonne,moyenne,mauvaise'
Chk 'R2' (@($f1.Keys | Where-Object { -not $f1[$_] }).Count -eq 0 -and $wordOk) "durees ($(@($f1.Keys) -join ', ')) et qualite de lecture accordee a « qualite » ($wordOk)"

# =====================================================================================================================
'--- L, D : ce qui va se passer, durees'
function Get-WrCalibNote([string]$mode) { return $script:PeCalib }
$script:PeCalib = ''
$l1 = [ordered]@{}
$lr = @(Get-WrPlanLines @{ Refuse = 'Écriture refusée : raison.'; Segs = @() } 'slow')
$l1['refus seul'] = ($lr.Count -eq 1 -and $lr[0].Ink -ceq 'err' -and $lr[0].T -ceq 'Écriture refusée : raison.')
$ls = @(Get-WrPlanLines @{ Refuse = ''; Segs = @(@{ T = 'lecteur qui écrit : A'; Crit = $false }, @{ T = 'sans mesure de la disquette (raison)'; Crit = $true }) } 'slow')
$l1['segments'] = ((@($ls | ForEach-Object { "$($_.Ink):$($_.T)" }) -join ' | ') -ceq 'text:Lecteur qui écrit : A. | warn:Sans mesure de la disquette (raison). | text:Tout ce que contient la disquette sera remplacé.')
$script:PeCalib = 'calibration automatique commune du lecteur (x) : y'
$lc = @(Get-WrPlanLines @{ Refuse = ''; Segs = @(@{ T = 'a'; Crit = $false }) } 'fast')
$l1['calibration en tete'] = ($lc.Count -eq 3 -and $lc[0].Ink -ceq 'warn' -and $lc[0].T -ceq 'Calibration automatique commune du lecteur (x) : y.')
$l1['sans plan'] = (@(Get-WrPlanLines $null 'slow').Count -eq 0)
$l1Bad = @($l1.Keys | Where-Object { -not $l1[$_] })
Chk 'L1' ($l1Bad.Count -eq 0) "lignes de « Ce qui va se passer » : $(@($l1.Keys) -join ', ') ; ecarts : $(if ($l1Bad.Count) { $l1Bad -join ', ' } else { 'aucun' })"
# L2 (rc10) : segments dans l ordre de Get-WritePlan (145), avec leurs cles : lignes dans l ordre des etapes
$script:PeCalib = 'calibration x'
$segsK = @(@{ T = 'image entière'; K = 'src' }, @{ T = 'effacement'; K = 'erase' }, @{ T = 'mesure'; K = 'measure' }, @{ T = 'facteur'; K = 'factor'; Crit = $true },
           @{ T = 'tête 0 puis tête 1'; K = 'heads' }, @{ T = 'contrôle'; K = 'check' }, @{ T = 'contenu vérifié'; K = 'verify'; Tie = 'check' }, @{ T = 'cible'; K = 'target' },
           @{ T = 'zones'; K = 'zones' }, @{ T = 'options'; K = 'adv' }, @{ T = 'autre' })
$l2 = @(Get-WrPlanLines @{ Refuse = ''; Segs = $segsK } 'slow')
$l2k = (@($l2 | ForEach-Object { $_.K }) -join ',')
$script:PeCalib = ''
$segsG = @(@{ T = 'tête 0 puis tête 1'; K = 'heads' }, @{ T = 'contrôle complet non demandé'; K = 'check'; Skip = $true }, @{ T = 'vérification gw'; K = 'verify'; Tie = 'heads' }, @{ T = 'sans effacement'; K = 'erase'; Skip = $true })
$l2g = @(Get-WrPlanLines @{ Refuse = ''; Segs = $segsG } 'fast')
$l2gk = (@($l2g | ForEach-Object { "$($_.K)$(if ($_.Skip) { '-' })" }) -join ',')
Chk 'L2' ($l2k -ceq 'calib,src,measure,factor,erase,heads,target,check,verify,zones,adv,info,replace' -and $l2[3].Ink -ceq 'warn' -and $l2[8].Tie -ceq 'check' -and $l2gk -ceq 'erase-,heads,verify,check-,replace' -and $l2g[2].Tie -ceq 'heads') "lignes dans l ordre des etapes : $l2k ; verification de gw juste apres l ecriture, etapes sans objet marquees : $l2gk"
# L3 (rc11) : controle avec passes de reecriture : deux lignes ; sans passe, sans controle : une ligne
$segsR = @(@{ T = 'tête 0 puis tête 1'; K = 'heads' }, @{ T = 'contrôle de toutes les pistes, 3 passe(s) de réécriture au plus'; TC = 'contrôle de toutes les pistes'; Rep = 3; K = 'check'; Crit = $true },
           @{ T = 'contenu vérifié'; K = 'verify'; Tie = 'check' }, @{ T = 'zones'; K = 'zones' })
$l3 = @(Get-WrPlanLines @{ Refuse = ''; Segs = $segsR } 'slow')
$l3k = (@($l3 | ForEach-Object { "$($_.K):$($_.Ink):$($_.T)" }) -join ' | ')
$l3z = @(Get-WrPlanLines @{ Refuse = ''; Segs = @(@{ T = 'contrôle de toutes les pistes, sans réécriture'; TC = 'contrôle de toutes les pistes'; Rep = 0; K = 'check' }) } 'slow')
$l3s = @(Get-WrPlanLines @{ Refuse = ''; Segs = @(@{ T = 'contrôle complet non demandé'; TC = 'contrôle de toutes les pistes'; Rep = 3; K = 'check'; Skip = $true }) } 'slow')
# 12.13 : sans correction de zones ni de tete prevue (aucun segment 'zones') : « pistes faibles » seules, comme avant
$l3n = @(Get-WrPlanLines @{ Refuse = ''; Segs = @($segsR | Where-Object { [string]$_.K -cne 'zones' }) } 'slow')
$l3nk = (@($l3n | ForEach-Object { "$($_.K):$($_.T)" }) -join ' | ')
Chk 'L3' ($l3k -ceq 'heads:text:Tête 0 puis tête 1. | check:warn:Contrôle de toutes les pistes. | verify:text:Contenu vérifié. | rewrite:text:Réécriture des pistes faibles ou écartées de l''attendu, 3 passe(s) au plus. | zones:text:Zones. | replace:text:Tout ce que contient la disquette sera remplacé.' -and
          $l3nk -ceq 'heads:Tête 0 puis tête 1. | check:Contrôle de toutes les pistes. | verify:Contenu vérifié. | rewrite:Réécriture des pistes faibles, 3 passe(s) au plus. | replace:Tout ce que contient la disquette sera remplacé.' -and
          $l3z.Count -eq 2 -and $l3z[0].T -ceq 'Contrôle de toutes les pistes, sans réécriture.' -and $l3s.Count -eq 2 -and $l3s[0].Skip -and $l3s[0].T -ceq 'Contrôle complet non demandé.') "controle et reecritures : $l3k ; sans passe : $($l3z[0].T) ; sans controle : $($l3s[0].T)"
# L4 (rc11) : selection commune des lignes (Select-WrLines) : options, zones, lecteur qui ecrit, autres, remplacement
# retires d abord, jamais une etape ni une ligne d avertissement ; cas de l essai du 30/11/2026 (dix lignes pour huit)
$segsE = @(@{ T = 'lecteur qui écrit : A'; K = 'src' }, @{ T = 'effacement'; K = 'erase' }, @{ T = 'mesure'; K = 'measure' }, @{ T = 'tête 0 puis tête 1'; K = 'heads' },
           @{ T = 'contrôle de toutes les pistes, 3 passe(s) de réécriture au plus'; TC = 'contrôle de toutes les pistes'; Rep = 3; K = 'check' }, @{ T = 'contenu vérifié'; K = 'verify'; Tie = 'check' },
           @{ T = 'pour le lecteur cible 0'; K = 'target'; Crit = $true }, @{ T = 'options avancées : x'; K = 'adv' })
$l4 = (@(Select-WrLines @(Get-WrPlanLines @{ Refuse = ''; Segs = $segsE } 'slow') 8) | ForEach-Object { $_.K }) -join ','
$segsW = @(@{ T = 'a'; K = 'heads' }, @{ T = 'avertissement'; Crit = $true }, @{ T = 'note' }, @{ T = 'zones'; K = 'zones' }, @{ T = 'options'; K = 'adv' }, @{ T = 'lecteur'; K = 'src' })
$l4w = (@(Select-WrLines @(Get-WrPlanLines @{ Refuse = ''; Segs = $segsW } 'slow') 2) | ForEach-Object { "$($_.K):$($_.Ink)" }) -join ','
$l4n = @(Select-WrLines @(Get-WrPlanLines @{ Refuse = ''; Segs = $segsE } 'slow') 20).Count
$segsS = @(@{ T = 'effacement'; K = 'erase' }, @{ T = 'tête 0 puis tête 1'; K = 'heads' }, @{ T = 'contrôle, 3 passes'; TC = 'contrôle'; Rep = 3; K = 'check' }, @{ T = 'contenu vérifié'; K = 'verify'; Tie = 'check' })
$l4e = (@(Select-WrLines @(Get-WrPlanLines @{ Refuse = ''; Segs = $segsS } 'slow') 2) | ForEach-Object { $_.K }) -join ','
$script:WrPlanLabels = @(1..8); $script:WrStepLabels = @(1..10)
$l4s = (@(New-WrSteps @{ Refuse = ''; Segs = $segsE } 'slow') | ForEach-Object { $_.K }) -join ','
$script:WrPlanLabels = $null; $script:WrStepLabels = $null
Chk 'L4' ($l4 -ceq 'measure,erase,heads,target,check,verify,rewrite,replace' -and $l4s -ceq $l4 -and $l4w -ceq 'heads:text,info:warn' -and $l4n -eq 10 -and $l4e -ceq 'erase,heads,check,verify,rewrite') "selection commune : $l4 (suivi : $l4s) ; jamais une etape ni un avertissement : $l4w ; etapes seules : $l4e ; sans depassement : $l4n lignes"
$txtWFile = New-Object System.Windows.Forms.TextBox; $txtWFile.Text = 'x.adf'
$cmbWFmt = New-Object System.Windows.Forms.ComboBox
$chkWWarm = New-Object System.Windows.Forms.CheckBox; $numWWarmMin = New-Object System.Windows.Forms.NumericUpDown; $numWWarmMin.Value = 2
function Get-ImageTrackSet([string]$p) { $s = @{}; for ($c = 0; $c -lt 80; $c++) { $s["$c.0"] = $true; $s["$c.1"] = $true }; return $s }
function Test-ImageHighDensity([string]$i, [string]$f) { return $false }
function Get-CommonArgs { return @('--drive=A') }
function Get-WriteFormatArgs { return @() }
function Get-WriteCheckBlocker([string]$i, [string]$f) { return $null }
function Get-EraseMode([bool]$hd) { return 'hfreq' }
function Get-WriteContentPlan { return @{ On = $script:PeBy } }
# 12.15 : passes de l effacement d une ecriture lente (Get-WriteErasePasses, 150) : une seule pour D1, comme en 12.14
function Get-WriteErasePasses([bool]$slow) { if ($slow) { return [int]$script:PePasses }; return 1 }
$script:PePasses = 1
$script:PeBy = $true; $d1s = Get-WrModeMinutes 'slow'
$script:PeBy = $false; $d1v = Get-WrModeMinutes 'slow'
$chkWWarm.Checked = $true; $d1w = Get-WrModeMinutes 'slow'; $chkWWarm.Checked = $false
$d1f = Get-WrModeMinutes 'fast'
$d1c = Get-WrModeMinutes 'custom'
# couts (040) : fixe 5 s ; par piste effacement 0,23, ecriture 0,40, verification 0,58, relecture 0,2 + 3 x 0,2
# 12.15 rc2 (D6) : la soignee compte une passe de reecriture sur un quart des pistes (40) : effacement 5 + 0,23 x 40,
# ecriture 5 + 0,40 x 40 (ou 0,98 avec la verification de gw), relecture 5 + 0,8 x 40 : 72,2 s (95,4 s avec celle de
# gw) ; 253,8 + 72,2 = 326 s : 6 min ; 346,6 + 95,4 = 442 s : 8 min ; prechauffage (avec la verification de gw, comme le
# cas precedent) : 442 + 120 = 562 s : 10 min ; rapide inchangee.
# La mesure sur l image n est pas comptee ici (Test-WriteLevelWanted absente : Test-WrModeMeasure rend faux)
# D1b : rendu hors ecran du 20/12/2026 : « Environ 24 min (mesure sur l'image comprise) » depassait la carte (319 px pour
# 264, anglais 363) ; texte raccourci. Largeur mesuree dans la police de la carte (WrFontHead, instruction reelle de 522),
# depuis la gauche du libelle (14 px, New-WrCard), 6 px de marge a droite
$a522 = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $mods '522-ui-page-ecrire.ps1'), [ref]$null, [ref]$null)
$fh = @($a522.EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$script:WrFontHead = ') })
$uv = [string]$all['Update-WrFormView'].Extent.Text
$d1b = @(); $d1bw = @()
if ($fh.Count -ne 1) { $d1b += 'police de la carte introuvable' } else {
    $fhs = $fh[0].Extent.Text; $fhf = New-Object System.Drawing.Font('Segoe UI Semibold', 10.5)
    if ($fhs -cne "`$script:WrFontHead = New-Object System.Drawing.Font('Segoe UI Semibold', 10.5)") { $d1b += "police changee : $fhs" }
    foreach ($lg in 'fr', 'en') {
        $script:Lang = $lg
        foreach ($k in @("Environ {0} min (mesure comprise)", 'Environ {0} min', 'Durée selon vos choix')) {
            $t = (T $k) -f '999'; $mw = [System.Windows.Forms.TextRenderer]::MeasureText($t, $fhf).Width
            $d1bw += "$lg « $t » $mw px"
            if (14 + $mw + 6 -gt 264) { $d1b += "$lg « $t » : $mw px" }
        }
        # Etape 12u : carte de 246 px (fenetre a sa taille minimale) : libelle a 6 px, bord de 2 px : l une des deux formes tient (X8 : libelle reel)
        $m2 = @('Environ {0} min (mesure comprise)', 'Env. {0} min (mesure comprise)' | ForEach-Object { [System.Windows.Forms.TextRenderer]::MeasureText(((T $_) -f '999'), $fhf).Width })
        $d1bw += "$lg, carte de 246 px : $($m2 -join ' ou ') px pour 238"; if (($m2 | Measure-Object -Minimum).Minimum -gt 238) { $d1b += "$lg, carte de 246 px : $($m2 -join ' et ') px" }
        if ($lg -eq 'en' -and (T 'Env. {0} min (mesure comprise)') -ceq 'Env. {0} min (mesure comprise)') { $d1b += 'entree anglaise courte absente' }
        if ((T 'Environ {0} min (mesure comprise)') -ceq 'Environ {0} min (mesure comprise)' -and $lg -eq 'en') { $d1b += 'entree anglaise absente' }
    }
    $script:Lang = 'fr'; $fhf.Dispose()
}
if (-not $uv.Contains("(T 'Environ {0} min (mesure comprise)') -f `"`$mn`"") -or $uv.Contains("mesure sur l'image comprise")) { $d1b += 'texte de Update-WrFormView' }
Chk 'D1b' ($d1b.Count -eq 0) "$($d1bw -join ' ; ') ; ecarts : $(if ($d1b.Count) { $d1b -join ' ; ' } else { 'aucun' })"
Chk 'D1' ($d1f -eq 4 -and $d1s -eq 6 -and $d1v -eq 8 -and $d1w -eq 10 -and $null -eq $d1c) "durees estimees, 160 pistes : rapide $d1f min ; soignee $d1s min avec la verification du contenu, $d1v min avec celle de gw, $d1w min avec 2 min de prechauffage ; sur mesure : aucune ($($null -eq $d1c))"
# 12.15 : soignee avec 8 passes d effacement : 7 effacements de plus (5 + 0,23 x 160 = 41,8 s chacun) : 253,8 + 292,6 s
# = 546,4 s, 10 min ; rapide inchangee (une passe)
$script:PePasses = 8; $script:PeBy = $true; $d2s = Get-WrModeMinutes 'slow'; $d2f = Get-WrModeMinutes 'fast'; $script:PePasses = 1
Chk 'D2' ($d2s -eq 11 -and $d2f -eq $d1f) "durees estimees avec 8 passes d effacement, 160 pistes : soignee $d2s min (11 attendues : 7 effacements de 41,8 s de plus et la passe de reecriture, 618,6 s) ; rapide $d2f min, inchangee ($d1f)"

# D3 (etape 12u) : « Soignee » d une image que l analyse de flux ne juge pas : ni relecture ni reecriture (New-WriteCheck, 170, ne
# part pas) ; pre-effacement par gw write (Get-EraseMode 'pre') : pas de passes de gw erase. Couts (040) : ecriture 0,40, avec
# pre-effacement + 0,21, avec verification + 0,58. Haute densite, 160 pistes : 2 x (5 + 80 x 1,19) = 200,4 s, 4 min (8 avant) ;
# GCR, 8 passes : 8 x 41,8 + 2 x (5 + 80 x 0,98) = 501,2 s, 9 min (13 avant) ; GCR, 35 pistes d une face : 149,7 s, 3 min (4 avant)
$d3 = [ordered]@{}; $d3i = @(); $sv3 = @{}; foreach ($n in 'Get-ImageTrackSet', 'Test-ImageHighDensity', 'Get-WriteCheckBlocker', 'Get-EraseMode', 'Get-WriteContentPlan') { $sv3[$n] = (Get-Item "function:$n").ScriptBlock }
function Get-ImageTrackSet([string]$p) { $s = @{}; for ($c = 0; $c -lt [int]$script:PeCyl; $c++) { for ($h = 0; $h -lt [int]$script:PeHds; $h++) { $s["$c.$h"] = $true } }; return $s }
function Test-ImageHighDensity([string]$i, [string]$f) { return [bool]$script:PeHd }
function Get-WriteCheckBlocker([string]$i, [string]$f) { if ($script:PeBlk -ceq 'erreur') { throw 'image illisible' }; if ($script:PeBlk) { return [string]$script:PeBlk }; return $null }
function Get-EraseMode([bool]$hd) { if ($hd -or $script:PeEr) { return 'pre' }; return 'hfreq' }
function Get-WriteContentPlan([string]$i, [bool]$s, $pc) { return @{ On = [bool]($script:PeBy -and -not $pc.Blocker) } }
$script:PePasses = 8; $script:PeBy = $false
foreach ($c in @(@{ N = 'haute densite, 160 pistes'; Hd = $true; Blk = 'hd'; W = 4 }, @{ N = 'GCR, 160 pistes'; Blk = 'gcr'; W = 9 }, @{ N = 'GCR, 35 pistes, une face'; Blk = 'gcr'; Cyl = 35; Hds = 1; W = 3 }, @{ N = 'secteurs durs, 160 pistes'; Blk = 'durs'; Er = $true; W = 4 },
                 @{ N = 'haute densite, prechauffage de 2 min'; Hd = $true; Blk = 'hd'; Warm = $true; W = 6 }, @{ N = '--densel, controle possible'; Er = $true; W = 8 }, @{ N = 'aucun obstacle'; W = 13 }, @{ N = 'obstacle inconnu (erreur) : controle compte'; Blk = 'erreur'; W = 13 })) {
    $script:PeHd = [bool]$c.Hd; $script:PeBlk = [string]$c.Blk; $script:PeEr = [bool]$c.Er; $script:PeCyl = $(if ($c.Cyl) { $c.Cyl } else { 80 }); $script:PeHds = $(if ($c.Hds) { $c.Hds } else { 2 }); $chkWWarm.Checked = [bool]$c.Warm
    $g = Get-WrModeMinutes 'slow'; $d3[$c.N] = ($g -eq $c.W); $d3i += "$($c.N) $g"
}
$chkWWarm.Checked = $false
# « Rapide » : la meme duree avec et sans obstacle (avant comme apres : effacement, ecriture et verification de gw)
$script:PeHd = $false; $script:PeCyl = 80; $script:PeHds = 2; $script:PeBlk = 'gcr'; $script:PeEr = $true; $d3['rapide : inchangee'] = ((Get-WrModeMinutes 'fast') -eq $d1f)
# Vraies Get-WriteCheckBlocker, Get-EraseMode et leurs appels, vraies tables (040)
$sbR = New-Object System.Text.StringBuilder
foreach ($n in 'Get-WriteCheckBlocker', 'Get-EraseMode', 'Get-EraseFallbackNote', 'Get-HighDensityReason', 'Get-ImageEncoding', 'Test-HdFormat') { [void]$sbR.AppendLine($all[$n].Extent.Text) }
$n40 = 0; foreach ($st in (Get-PeAst (Join-Path $mods '040-etat-formats.ps1')).EndBlock.Statements) { if ($st.Extent.Text.StartsWith('$script:GwFormats') -or $st.Extent.Text.StartsWith('$script:ExtDefaultFmt')) { [void]$sbR.AppendLine($st.Extent.Text); $n40++ } }   # --densel, controle possible : 200,4 + 2 x (5 + 80 x 0,8) + une passe de 40 pistes (52,6 + 37) = 428 s, 8 min
$genD = Join-Path $here 'gen-duree-reelle.ps1'; [System.IO.File]::WriteAllText($genD, $sbR.ToString(), (New-Object System.Text.UTF8Encoding($true)))
. $genD; function Test-ImageHighDensity([string]$i, [string]$f) { return [bool](Get-HighDensityReason $i $f) }
$chkWHard = New-Object System.Windows.Forms.CheckBox; $chkWTG43 = New-Object System.Windows.Forms.CheckBox; $cmbWDensel = New-Object System.Windows.Forms.ComboBox; $cmbWDensel.Text = '(non)'
$f3d = $txtWFile.Text; $m3d = $cmbWFmt.Text; $d3['tables de 040'] = ($n40 -ge 2)
foreach ($c in @(@('x.d64', '(auto)', 160, '', 9), @('x.d64', '(auto)', 35, '', 3), @('x.img', 'ibm.1440', 160, '', 4), @('x.adf', 'amiga.amigados', 160, 'durs', 4), @('x.adf', 'amiga.amigados', 160, 'tg43', 4), @('x.adf', 'amiga.amigados', 160, 'densel', 8), @('x.adf', 'amiga.amigados', 160, '', 13))) {
    $txtWFile.Text = $c[0]; $cmbWFmt.Text = $c[1]; if ($c[2] -eq 35) { $script:PeCyl = 35; $script:PeHds = 1 } else { $script:PeCyl = 80; $script:PeHds = 2 }
    $chkWHard.Checked = ($c[3] -ceq 'durs'); $chkWTG43.Checked = ($c[3] -ceq 'tg43'); $cmbWDensel.Text = $(if ($c[3] -ceq 'densel') { 'L' } else { '(non)' })
    $g = Get-WrModeMinutes 'slow'; $d3["fonctions reelles : $($c[0]) $($c[1]) $($c[2]) $($c[3])"] = ($g -eq $c[4]); $d3i += "reel $($c[0]) $($c[2]) $($c[3]) $g"
}
$txtWFile.Text = $f3d; $cmbWFmt.Text = $m3d; $chkWHard.Checked = $false; $chkWTG43.Checked = $false; $cmbWDensel.Text = '(non)'; $script:PePasses = 1
foreach ($n in @($sv3.Keys)) { Set-Item "function:$n" $sv3[$n] }
$d3Bad = @($d3.Keys | Where-Object { -not $d3[$_] })
Chk 'D3' ($d3Bad.Count -eq 0) "duree de « Soignee » sans controle possible ou avec pre-effacement : $($d3i -join ' ; ') ; ecarts : $(if ($d3Bad.Count) { $d3Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
'--- U : suivi de l ecriture'
$tabWr = New-Object System.Windows.Forms.TabPage; $tabs = New-Object System.Windows.Forms.TabControl
function Update-WrPage { $script:PeCalls.Add("page:$($script:WrView)") }
function Update-WrRunView { $script:PeCalls.Add('run') }
function Test-OpIdle { return [bool]$script:PeIdle }
$u1 = [ordered]@{}
$script:WrRun = New-PeRun; $script:WrView = 'run'; $script:OpOverride = @{ Kind = 'library' }; $script:PeIdle = $true; $script:WriteProg = $null
$script:PeCalls.Clear(); Update-WrRun
$u1['operation en cours : attente'] = (-not $script:WrRun.Done -and $script:WrView -ceq 'run')
$script:OpOverride = $null; $script:WriteProg = @{ Check = $false }; Update-WrRun
$u1['barre de l ecriture pas finie : attente'] = (-not $script:WrRun.Done)
$script:WriteProg = $null; $script:PeIdle = $false; Update-WrRun
$u1['commande en cours : attente'] = (-not $script:WrRun.Done)
$script:PeIdle = $true; $script:LibOpLast = @{ Written = $false; Stopped = $false; Refused = $true }; $script:PeCalls.Clear(); Update-WrRun
$u1['refus : retour aux choix, avis'] = ($script:WrRun.Done -and $script:WrView -ceq 'form' -and $script:WrNote -clike 'Écriture refusée*' -and $script:PeCalls -contains 'page:form')
$script:WrRun = New-PeRun; $script:WrView = 'run'; $script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }; $script:LastCheck = New-PeCheck 0
Update-WrRun
$u1['ecrite : ecran de fin'] = ($script:WrRun.Done -and $script:WrView -ceq 'result' -and $script:WrResult.Kind -ceq 'ok')
$doneOnce = $script:PeCalls.Count; Update-WrRun
$u1['une seule fois'] = ($script:PeCalls.Count -eq $doneOnce)
# Etape 12p : ecriture arretee pendant l effacement : la page le dit ; suivi d une ecriture precedente, ou rien d efface : non
foreach ($c in @(@{ N = 'effacee'; E = @{ Owner = 'write'; Erased = @{ '0.0' = 1; '0.1' = 1 }; Written = @{} }; O = $false; W = $true }, @{ N = 'premiere piste seule'; E = @{ Owner = 'write'; Erased = @{ '0.0' = 1 }; Written = @{} }; O = $false; W = $false; One = $true }, @{ N = 'suivi d une ecriture precedente'; E = @{ Owner = 'write'; Erased = @{ '0.0' = 1; '0.1' = 1 }; Written = @{} }; O = $true; W = $false })) {
    $script:ErasePass = $null; $script:EraseLog = $null; $script:WrRun = New-PeRun; $script:EraseLog = $c.E; if ($c.O) { $script:WrRun.Erase = $c.E }
    $script:WrView = 'run'; $script:LibOpLast = @{ Written = $false; Stopped = $false; Refused = $false }; Update-WrRun
    $u1["rien d ecrit, $($c.N)"] = ($script:WrView -ceq 'form' -and $script:WrNote -ceq ("Rien n'a été écrit : voir le journal." + $(if ($c.W) { ' Les pistes déjà effacées sont vierges.' } elseif ($c.One) { ' La piste 0.0 a peut-être été effacée.' } else { '' })))
}
$script:EraseLog = $null
# 12.16 : disquette protegee, refusee des la premiere commande : dite aussi sur la page, une piste annoncee ou non
$tP4 = "Disquette protégée en écriture : rien n'a été effacé ni écrit. Retirez la protection, puis relancez l'écriture."
foreach ($c in $true, $false) {
    $script:WrRun = New-PeRun; $script:EraseLog = @{ Owner = 'write'; Erased = @{ '0.0' = 1 }; Written = @{} }; $script:GwWrProtFirst = $c
    $script:WrView = 'run'; $script:LibOpLast = @{ Written = $false; Stopped = $false; Refused = $false }; Update-WrRun
    $u1["premiere piste seule, disquette protegee $c"] = ($script:WrView -ceq 'form' -and $script:WrNote -ceq $(if ($c) { $tP4 } else { "Rien n'a été écrit : voir le journal. La piste 0.0 a peut-être été effacée." }))
}
$script:EraseLog = $null; $script:GwWrProtFirst = $false
$u1Bad = @($u1.Keys | Where-Object { -not $u1[$_] })
Chk 'U1' ($u1Bad.Count -eq 0) "suivi au minuteur : $(@($u1.Keys) -join ' ; ') ; ecarts : $(if ($u1Bad.Count) { $u1Bad -join ', ' } else { 'aucun' })"
# U2 (12.16) : temoin : ecriture refusee par Studio, etat reste vrai : « Écriture refusée », pas la disquette protegee
$script:WrRun = New-PeRun; $script:WrView = 'run'; $script:GwWrProtFirst = $true; $script:LibOpLast = @{ Written = $false; Stopped = $false; Refused = $true }; Update-WrRun; $script:GwWrProtFirst = $false
Chk 'U2' ($script:WrView -ceq 'form' -and $script:WrNote -ceq 'Écriture refusée : voir « Ce qui va se passer » et le journal.') "refus de Studio : « $($script:WrNote) »"

# Y21, suite (12.16) : ecriture d essai de la calibration arretee par le surveillant : dite, sans complement sur l effacement ; refus d abord
$y21 = @()
foreach ($rf in $false, $true) { foreach ($lg in 'fr', 'en') {
    $script:EraseLog = $null; $script:WrRun = New-PeRun; $script:EraseLog = @{ Owner = 'write'; Erased = @{ '0.0' = 1; '0.1' = 1 }; Written = @{} }; $script:WrView = 'run'; $script:Lang = $lg
    $script:LibOpLast = @{ Written = $false; Stopped = $false; Refused = $rf; Hang = @{ Track = '2.1'; Cal = $true; Sel = '' } }; try { Update-WrRun } finally { $script:Lang = 'fr' }
    $ok = $(if ($rf) { $script:WrNote -match '^(Écriture refusée|Write refused)' } elseif ($lg -ceq 'fr') { $script:WrNote -ceq "Écriture annulée : gw ne répondait plus pendant une écriture d'essai. Voir le journal." } else { $script:WrNote -ceq 'Write cancelled: gw had stopped responding during a test write. See the log.' }); if (-not $ok -or $script:WrView -cne 'form') { $y21 += "refus $rf, $lg : « $($script:WrNote) »" }
} }
$script:EraseLog = $null
Chk 'Y21b' ($y21.Count -eq 0) "ecriture d essai arretee : retour aux choix, « Écriture annulée », rien sur des pistes effacees ; ecarts : $(if ($y21.Count) { $y21 -join ' // ' } else { 'aucun' })"

# =====================================================================================================================
'--- W, Q : ecriture de la Bibliotheque depuis la page, prereglage silencieux, issue notee'
$tabW = New-Object System.Windows.Forms.TabPage
$tabs.TabPages.AddRange([System.Windows.Forms.TabPage[]]@($tabW, $tabWr))
function Show-LibNotice([string]$t) { $script:PeCalls.Add("avis:$t") }
function Resolve-LibSelection { $script:PeCalls.Add('resolution'); return @{ Path = 'lib.adf'; Source = 'lib.adf'; IsImage = $true } }
function Enter-OpOverride([string]$k) { $script:PeCalls.Add("surcharge:$k"); $script:OpOverride = @{ Kind = $k; Started = $false } }
function Set-WritePreset([string]$mode, [string]$path, [string]$source = '', [switch]$Quiet) { $script:PeCalls.Add("prereglage:${mode}:$path") }
function Save-LibKeepImg { $script:PeCalls.Add('image gardee') }
function Update-PrecompForImage([string]$p) { $script:PeCalls.Add("profil:$p") }
function Show-Tab($p) { $script:PeCalls.Add("onglet:$($p.Text)"); $tabs.SelectedTab = $p }
function Start-WriteTabWrite { $script:PeCalls.Add('ecrire onglet') }
function Start-PresetWrite([string]$m) { $script:PeCalls.Add("ecrire bibliotheque:$m") }
function Test-NeedsFormat([string]$p) { return $false }
$tabW.Text = 'Écriture'; $tabWr.Text = 'Écrire'
$script:GwProc = $null; $script:PeIdle = $false
$w1 = [ordered]@{}
foreach ($cs in @(@{ M = 'slow'; Page = $true; Want = 'surcharge:library | prereglage:slow:p.adf | image gardee | profil:p.adf | ecrire bibliotheque:slow' },
                  @{ M = 'fast'; Page = $true; Want = 'surcharge:library | prereglage:fast:p.adf | image gardee | profil:p.adf | ecrire bibliotheque:fast' },
                  @{ M = 'custom'; Page = $true; Want = 'surcharge:library | image gardee | profil:p.adf | ecrire onglet' },
                  @{ M = 'slow'; Page = $false; Sel = $false; Want = 'resolution | surcharge:library | prereglage:slow:lib.adf | image gardee | profil:lib.adf | onglet:Écriture | ecrire bibliotheque:slow' })) {
    $script:OpOverride = $null; $script:PeCalls.Clear(); $script:PeLog.Clear()
    $tabs.SelectedTab = $(if ($cs.Page) { $tabWr } else { $tabW })
    $txtWFile.Text = 'autre.adf'
    $sel = if ($cs.ContainsKey('Sel')) { $null } else { @{ Path = 'p.adf'; Source = 'p.adf'; IsImage = $true } }
    Start-LibWrite $cs.M $sel
    $got = ($script:PeCalls -join ' | ')
    $w1["$($cs.M), page $($cs.Page)"] = ($got -ceq $cs.Want -and $script:OpOverride.Started -and $(if ($cs.M -eq 'custom') { $txtWFile.Text -ceq 'p.adf' } else { $true }))
    if (-not $w1["$($cs.M), page $($cs.Page)"]) { "    $($cs.M) : $got" }
}
$w1Bad = @($w1.Keys | Where-Object { -not $w1[$_] })
Chk 'W1' ($w1Bad.Count -eq 0) "Start-LibWrite : image de la page sans nouvelle resolution, prereglage rejoue (rapide, soignee) ou reglages de l onglet (sur mesure, image posee, bouton ECRIRE de l onglet) ; page affichee : l onglet Ecriture ne l est pas ; bouton de la Bibliotheque : comme avant ; ecarts : $(if ($w1Bad.Count) { $w1Bad -join ', ' } else { 'aucun' })"
# W2 (12.16) : bouton de la page (vraie Start-WrWrite) : etat « disquette protegee » d une ecriture precedente remis a faux avant l ecriture
$nmW = 'Get-WritePlanCached', 'Start-UnattendedWrite', 'Start-LibWrite', 'New-WrSteps', 'Get-WrCtl', 'Update-WrPage', 'Get-TargetDrive'
$savW = @{}; foreach ($n in $nmW) { $it = Get-Item "function:$n" -ErrorAction SilentlyContinue; $savW[$n] = $(if ($it) { $it.ScriptBlock } else { $null }) }
function Get-WritePlanCached { return @{ Refuse = ''; Segs = @() } }; function Start-UnattendedWrite { }; function New-WrSteps($p, [string]$mode) { }; function Get-WrCtl($p) { }; function Update-WrPage { }; function Get-TargetDrive { return '' }
function Start-LibWrite([string]$m, $s) { $script:PeWp = "$m $($script:GwWrProtFirst)" }
$svW = @($script:WrSel, $script:WrRun, $script:WrView, $script:WrMode, $script:OpOverride, $script:GwProc)
$script:OpOverride = $null; $script:GwProc = $null; $script:WrMode = 'fast'; $script:WrSel = @{ Path = $PSCommandPath; Source = 'x'; Title = 'Jeu' }; $script:PeWp = ''; $script:GwWrProtFirst = $true
Start-WrWrite; $w2 = $script:PeWp; $script:GwWrProtFirst = $false
$script:WrSel, $script:WrRun, $script:WrView, $script:WrMode, $script:OpOverride, $script:GwProc = $svW
foreach ($n in $nmW) { if ($savW[$n]) { Set-Item "function:$n" $savW[$n] } else { Remove-Item "function:$n" -ErrorAction SilentlyContinue } }
Chk 'W2' ($w2 -ceq 'fast False') "ecriture lancee de la page, etat « disquette protegee » reste vrai : remis a faux avant le lancement (« $w2 »)"
# Set-WritePreset reelle (definition remise apres le bouchon de W1, par un fichier de travail), controles reels de l onglet
$gen2 = Join-Path $here 'gen-page-ecrire-prereglage.ps1'
[System.IO.File]::WriteAllText($gen2, [string]$all['Set-WritePreset'].Extent.Text, (New-Object System.Text.UTF8Encoding($true)))
. $gen2
function Get-ImageFaces([string]$p) { return @{ Unknown = $false; OneHead = $null } }
function Test-AdfHd([string]$p) { return $false }
$cmbWFmt.Items.AddRange([object[]]@('(auto)', 'amiga.amigados', 'amiga.amigados_hd')); $cmbWFmt.SelectedIndex = 0
$cmbWProfile = New-Object System.Windows.Forms.ComboBox; $cmbWProfile.Items.AddRange([object[]]@('Auto', 'b', 'c', 'Manuel')); $cmbWProfile.SelectedIndex = 3
$chkWPreErase = New-Object System.Windows.Forms.CheckBox; $chkWEraseEmpty = New-Object System.Windows.Forms.CheckBox; $chkWNoVerify = New-Object System.Windows.Forms.CheckBox
$numWRetries = New-Object System.Windows.Forms.NumericUpDown; $chkWPrecomp = New-Object System.Windows.Forms.CheckBox; $txtWTracks = New-Object System.Windows.Forms.TextBox
$chkWSlow = New-Object System.Windows.Forms.CheckBox; $chkWPostCheck = New-Object System.Windows.Forms.CheckBox; $numWRepair = New-Object System.Windows.Forms.NumericUpDown
$script:SettingSync = $false; $script:PresetSource = ''
function Get-PeState { return "$($txtWFile.Text)|$($cmbWFmt.Text)|$($cmbWProfile.SelectedIndex)|$($chkWPreErase.Checked)|$($chkWEraseEmpty.Checked)|$($chkWNoVerify.Checked)|$($numWRetries.Value)|$($chkWPrecomp.Checked)|$($txtWTracks.Text)|$($chkWSlow.Checked)|$($chkWPostCheck.Checked)|$($numWRepair.Value)|$($script:PresetSource)" }
$q1 = [ordered]@{}
foreach ($m in 'slow', 'fast') {
    $script:PeLog.Clear(); Set-WritePreset $m 'jeu.adf' 'jeu.adf'; $a = Get-PeState; $na = $script:PeLog.Count
    $txtWFile.Text = 'autre'; $chkWSlow.Checked = -not $chkWSlow.Checked; $cmbWProfile.SelectedIndex = 3
    $script:PeLog.Clear(); Set-WritePreset $m 'jeu.adf' 'jeu.adf' -Quiet; $b = Get-PeState; $nb = $script:PeLog.Count
    $q1[$m] = ($a -ceq $b -and $na -ge 1 -and $nb -eq 0)
    if (-not $q1[$m]) { "    $m : $a / $b ; journal $na / $nb" }
}
# K1 (etape 12p) : vraies Set-WrMode, Start-LibWrite, Save-WriteTabState et Restore-WriteTabState
$gen3 = Join-Path $here 'gen-page-ecrire-onglet.ps1'
[System.IO.File]::WriteAllText($gen3, ((@('Save-WriteTabState', 'Restore-WriteTabState', 'Set-Combo', 'Set-Num') | ForEach-Object { [string]$all[$_].Extent.Text }) -join "`r`n`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen3
function Set-PrecompFieldsOwner([switch]$Unknown) { }
$txtWPrecomp = New-Object System.Windows.Forms.TextBox; $txtWPrecomp1 = New-Object System.Windows.Forms.TextBox; $numWRetries.Maximum = 100
$cmbWCalMode = New-Object System.Windows.Forms.ComboBox; $cmbWCalMode.Items.AddRange([object[]]@('x', 'y')); $cmbWCalMode.SelectedIndex = 0
$drv0 = $cmbDrive; $cmbDrive = New-Object System.Windows.Forms.ComboBox; $cmbDrive.Items.AddRange([object[]]@('ALPHA', 'BETA')); $cmbDrive.SelectedIndex = 0
function Set-PeOwn {
    # Onglet regle a la main : pistes limitees, sans verification, 3 essais, profil manuel, controle avec 1 passe
    $txtWFile.Text = 'jeu.img'; $script:PresetSource = 'jeu.img'; $cmbWFmt.SelectedIndex = 2; $cmbWProfile.SelectedIndex = 3; $txtWPrecomp.Text = '0:7'; $txtWPrecomp1.Text = '0:9'
    $chkWPreErase.Checked = $false; $chkWEraseEmpty.Checked = $false; $chkWNoVerify.Checked = $true; $numWRetries.Value = 3; $chkWPrecomp.Checked = $false
    $txtWTracks.Text = 'c=0-9'; $chkWSlow.Checked = $false; $chkWPostCheck.Checked = $true; $numWRepair.Value = 1; $cmbDrive.SelectedIndex = 0; $script:WrTabKeep = $null
}
$k1 = [ordered]@{}; $sJ = @{ Path = 'jeu.img'; Source = 'jeu.img'; IsImage = $true }
Set-PeOwn; $own0 = Get-PeState; $script:WrSel = $sJ
Set-WrMode 'slow' -NoRefresh; $k1['la carte applique son prereglage, comme avant'] = ($txtWTracks.Text -ceq '' -and $chkWSlow.Checked -and [int]$numWRetries.Value -eq 10)
Set-WrMode 'custom' -NoRefresh; $k1['ouvrir la page puis « Sur mesure » : reglages d avant'] = ((Get-PeState) -ceq $own0 -and $txtWPrecomp.Text -ceq '0:7')
Set-WrMode 'slow' -NoRefresh; Set-WrMode 'fast' -NoRefresh; Set-WrMode 'slow' -NoRefresh; Set-WrMode 'custom' -NoRefresh; $k1['plusieurs cartes : reglages d avant la premiere'] = ((Get-PeState) -ceq $own0)
Set-WrMode 'custom' -NoRefresh; $k1['« Sur mesure » deux fois : rien ne change'] = ((Get-PeState) -ceq $own0)
Set-WrMode 'slow' -NoRefresh; $txtWTracks.Text = 'c=5'; $numWRetries.Value = 7; Set-WrMode 'fast' -NoRefresh; Set-WrMode 'custom' -NoRefresh
$k1['reglage change dans l onglet apres le prereglage : garde'] = ($txtWTracks.Text -ceq 'c=5' -and [int]$numWRetries.Value -eq 7 -and $chkWNoVerify.Checked -and [int]$numWRepair.Value -eq 1)
Set-PeOwn; Set-WrMode 'slow' -NoRefresh; $cmbDrive.SelectedIndex = 1; $cmbWCalMode.SelectedIndex = 1; Set-WrMode 'custom' -NoRefresh
$k1['lecteur et calibration du moment gardes'] = ($cmbDrive.Text -ceq 'BETA' -and $cmbWCalMode.SelectedIndex -eq 1 -and $txtWTracks.Text -ceq 'c=0-9')
Set-PeOwn; $script:WrSel = @{ Path = 'autre.adf'; Source = 'autre.adf'; IsImage = $true }; Set-WrMode 'slow' -NoRefresh; Set-WrMode 'custom' -NoRefresh
$k1['autre image : image de la page, format qui lui va, autres reglages d avant'] = ($txtWFile.Text -ceq 'autre.adf' -and $cmbWFmt.Text -ceq 'amiga.amigados' -and $txtWTracks.Text -ceq 'c=0-9' -and $chkWNoVerify.Checked)
function Show-LibEndNotice($o) { $script:PeCalls.Add('avis de fin') }
function Save-Config { return $true }
# Ecriture lancee de la page : l onglet garde ses reglages (12.12), les anciens sont oublies une fois l image ecrite (Written,
# Exit-OpOverride) ; rien d ecrit (refus, annulation) : rendus par « Sur mesure »
$idle0 = $script:PeIdle; $script:PeIdle = $false
Set-PeOwn; $script:WrSel = $sJ; Set-WrMode 'slow' -NoRefresh; $script:OpOverride = $null; $tabs.SelectedTab = $tabWr; Start-LibWrite 'slow' $sJ; $aft = Get-PeState; $script:OpOverride.Written = $true; Exit-OpOverride; Set-WrMode 'custom' -NoRefresh
$k1['apres une ecriture : prereglage et image gardes'] = ((Get-PeState) -ceq $aft -and $txtWTracks.Text -ceq '' -and $chkWSlow.Checked)
$script:PeIdle = $true; Set-PeOwn; Set-WrMode 'slow' -NoRefresh; Start-LibWrite 'slow' $sJ; $nw = ($null -eq $script:OpOverride -and $txtWTracks.Text -ceq ''); Set-WrMode 'custom' -NoRefresh
$k1['ecriture annulee ou refusee, rien d ecrit : reglages d avant rendus'] = ($nw -and (Get-PeState) -ceq $own0)
Set-PeOwn; Set-WrMode 'slow' -NoRefresh; Start-LibWrite 'fast' @{ Path = 'autre.adf'; Source = 'autre.adf'; IsImage = $true }; Set-WrMode 'custom' -NoRefresh
$k1['autre image lancee de la Bibliotheque, rien d ecrit : reglages d avant rendus'] = ($txtWTracks.Text -ceq 'c=0-9' -and $chkWNoVerify.Checked -and [int]$numWRetries.Value -eq 3 -and $chkWPostCheck.Checked)
# Bouton de l onglet Ecriture (vrais gestionnaires, 520, dans l ordre du module) : operation lancee : ce que l onglet montre vaut ; rien de lance : garde
$bw = @((Get-PeAst (Join-Path $mods '520-ui-ecriture.ps1')).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$btnWrite.Add_Click(') }); if ($bw.Count -ne 2) { throw 'gestionnaires du bouton « ÉCRIRE LA DISQUETTE » introuvables' }
$gen4 = Join-Path $here 'gen-page-ecrire-bouton.ps1'
[System.IO.File]::WriteAllText($gen4, ('function Invoke-PeWriteBtn { ' + (@($bw | ForEach-Object { '& ' + @($_.FindAll({ param($x) $x -is [System.Management.Automation.Language.ScriptBlockExpressionAst] }, $true))[0].Extent.Text }) -join ' ; ') + ' }'), (New-Object System.Text.UTF8Encoding($true)))
. $gen4
Set-PeOwn; Set-WrMode 'slow' -NoRefresh; Invoke-PeWriteBtn; $kb = [bool]$script:WrTabKeep; $script:PeIdle = $false; Invoke-PeWriteBtn; $sb = Get-PeState; Set-WrMode 'custom' -NoRefresh
$k1['bouton de l onglet : operation lancee, reglages montres gardes ; rien de lance, anciens gardes'] = ($kb -and (Get-PeState) -ceq $sb -and $txtWTracks.Text -ceq '')
$script:PeIdle = $idle0
# K2 (etape 12r) : page quittee : reglages rendus ; page rouverte : prereglage pose de nouveau (vraie Sync-WrTabKeep, vrai gestionnaire, 540)
$gq = @((Get-PeAst (Join-Path $mods '540-ui-accueil-restauration-barre.ps1')).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$tabs.Add_SelectedIndexChanged(') -and $_.Extent.Text.Contains('Sync-WrTabKeep') })
$k2 = [ordered]@{ 'gestionnaire cable une fois' = ($gq.Count -eq 1) }; if (-not $all.ContainsKey('Sync-WrTabKeep')) { function Sync-WrTabKeep([switch]$Closing, [switch]$Refresh) { } }
$script:OpOverride = $null; $script:PeIdle = $true; $script:WrView = 'form'; $tabs.SelectedTab = $tabWr
$hq = { if ($tabs.SelectedTab) { Sync-WrTabKeep } }; $k2['gestionnaire du module : meme texte'] = ($gq.Count -eq 1 -and ([string]$gq[0].Extent.Text).Contains([string]$hq.Ast.Extent.Text)); function Set-PeTab($p) { $tabs.SelectedTab = $p; & $hq }   # sans fenetre creee, le controle ne signale rien
function Get-Pe2 { return "$(Get-PeState)|$($txtWPrecomp.Text)|$($txtWPrecomp1.Text)" }
foreach ($m in 'slow', 'fast') {
    Set-PeOwn; $own2 = Get-Pe2; $script:WrSel = $sJ; $script:WrTabBack = $false; Set-WrMode $m -NoRefresh; $pre = Get-Pe2
    Set-PeTab $tabW; $k2["$m : page quittee, reglages rendus"] = ($pre -cne $own2 -and (Get-Pe2) -ceq $own2 -and -not $script:WrTabKeep)
    $script:PeCalls.Clear(); Set-PeTab $tabWr; $k2["$m : page rouverte, prereglage pose, profil de l image"] = ((Get-Pe2) -ceq $pre -and [string]$script:WrMode -ceq $m -and $script:PeCalls -ccontains 'profil:jeu.img')
    Set-PeTab $tabW; Set-PeTab $tabWr; Set-PeTab $tabW; $k2["$m : trois allers et retours"] = ((Get-Pe2) -ceq $own2)
}
# Reglage change dans l onglet entre-temps : garde ; image choisie dans l onglet : rendue a la sortie suivante, celle de la page dans la page
$txtWTracks.Text = 'c=3'; $txtWFile.Text = 'autre.img'; $script:PresetSource = 'autre.img'; $own3 = Get-Pe2; Set-PeTab $tabWr; $pi = ($txtWFile.Text -ceq 'jeu.img' -and $txtWTracks.Text -ceq ''); Set-WrMode 'slow' -NoRefresh; Set-PeTab $tabW
$k2['image et pistes choisies dans l onglet : gardees'] = ($pi -and (Get-Pe2) -ceq $own3)
# « Sur mesure » : rien a la sortie ni au retour
Set-PeOwn; $script:WrTabBack = $false; Set-PeTab $tabWr; Set-WrMode 'slow' -NoRefresh; Set-WrMode 'custom' -NoRefresh; $cu = Get-Pe2; Set-PeTab $tabW; $c1 = Get-Pe2; Set-PeTab $tabWr; $k2['« Sur mesure » : rien ne change'] = ($c1 -ceq $cu -and (Get-Pe2) -ceq $cu)
# Operation en cours, en file ou de la Bibliotheque : rien n est rendu ; au repos, au changement de page suivant ; retour pendant une operation : pose a sa fin
Set-PeOwn; $own4 = Get-Pe2; Set-PeTab $tabWr; Set-WrMode 'slow' -NoRefresh; $pre = Get-Pe2; $script:PeIdle = $false; Set-PeTab $tabW; $a1 = Get-Pe2; Sync-WrTabKeep -Closing; $a2 = Get-Pe2
$script:PeIdle = $true; $script:OpOverride = @{ Kind = 'library' }; Sync-WrTabKeep; Sync-WrTabKeep -Closing; $a3 = Get-Pe2; $script:OpOverride = $null
$k2['operation en cours ou surcharge : rien n est rendu'] = ($a1 -ceq $pre -and $a2 -ceq $pre -and $a3 -ceq $pre)
Sync-WrTabKeep; $b1 = Get-Pe2; $script:PeIdle = $false; Set-PeTab $tabWr; $b2 = Get-Pe2; Sync-WrTabKeep -Refresh; $b3 = Get-Pe2; $script:PeIdle = $true; Sync-WrTabKeep -Refresh; $b4 = Get-Pe2
$k2['retour pendant une operation : prereglage pose a sa fin'] = ($b1 -ceq $own4 -and $b2 -ceq $own4 -and $b3 -ceq $own4 -and $b4 -ceq $pre -and -not $script:WrTabBack)
# Fermeture : reglages rendus ; « Non » : la page affichee retrouve son prereglage
Sync-WrTabKeep -Closing; $f1 = Get-Pe2; Sync-WrTabKeep -Refresh; $k2['fermeture : reglages rendus ; annulee : prereglage repose'] = ($f1 -ceq $own4 -and (Get-Pe2) -ceq $pre)
# Ecriture de la page : ce qu elle emploie ne change pas, meme page quittee pendant l operation ; rien d ecrit : reglages gardes, comme l avis le dit
Set-PeTab $tabWr; $script:PeIdle = $false; Start-LibWrite 'slow' $sJ; $w1s = Get-Pe2; Set-PeTab $tabW; $w2s = Get-Pe2; Exit-OpOverride; $script:PeIdle = $true; Set-PeTab $tabWr; Set-PeTab $tabW; $w3s = Get-Pe2; Sync-WrTabKeep -Closing; $w4s = Get-Pe2; Sync-WrTabKeep -Cancel; $w5s = Get-Pe2; $h5 = [bool]($script:WrTabKeep -and $script:WrTabKeep.Hold); Set-PeTab $tabWr; Set-PeTab $tabW; $w6s = Get-Pe2; Sync-WrTabKeep -Cancel; $w7s = Get-Pe2; Set-WrMode 'custom' -NoRefresh
$k2['ecriture lancee de la page : reglages de l operation gardes, « Sur mesure » les rend'] = ($w1s -ceq $pre -and $w2s -ceq $pre -and $w3s -ceq $pre -and (Get-Pe2) -ceq $own4)
$k2['operation finie sans ecrire, fermeture : reglages rendus ; annulee : ceux de l operation remis, comme l avis le dit'] = ($w4s -ceq $own4 -and $w5s -ceq $pre -and $h5 -and $w6s -ceq $pre -and $w7s -ceq $pre)
Set-PeOwn; Set-PeTab $tabWr; Set-WrMode 'slow' -NoRefresh; $script:PeIdle = $false; Start-LibWrite 'slow' $sJ; $script:OpOverride.Written = $true; Exit-OpOverride; $script:PeIdle = $true; Set-PeTab $tabW; $k2['image ecrite : l onglet garde les siens, comme avant'] = ((Get-Pe2) -ceq $pre -and -not $script:WrTabKeep)
# Ecran de fin affiche, ou aucune image choisie : le retour ne pose rien
Set-PeOwn; Set-PeTab $tabWr; Set-WrMode 'slow' -NoRefresh; Set-PeTab $tabW; $script:WrView = 'result'; Set-PeTab $tabWr; $r1s = Get-Pe2; $script:WrView = 'form'; $script:WrTabBack = $true; $script:WrSel = $null; Sync-WrTabKeep; $k2['autre vue, ou image oubliee : rien'] = ($r1s -ceq $own4 -and (Get-Pe2) -ceq $own4)
$script:PeIdle = $idle0; $script:WrTabBack = $false
$k2Bad = @($k2.Keys | Where-Object { -not $k2[$_] })
Chk 'K2' ($k2Bad.Count -eq 0) "$(@($k2.Keys) -join ' ; ') ; ecarts : $(if ($k2Bad.Count) { $k2Bad -join ', ' } else { 'aucun' })"
$k1Bad = @($k1.Keys | Where-Object { -not $k1[$_] })
Chk 'K1' ($k1Bad.Count -eq 0) "$(@($k1.Keys) -join ' ; ') ; ecarts : $(if ($k1Bad.Count) { $k1Bad -join ', ' } else { 'aucun' })"
# K3 (etape 12s) : vraie Update-PrecompForImage, declenchee par le profil et l ecriture lente comme dans l onglet (520) : un changement
# de page n ecrit rien au journal et calcule une fois au plus, jamais quand rien n a change ; une carte choisie garde ses lignes
$gen5 = Join-Path $here 'gen-page-ecrire-profil.ps1'
[System.IO.File]::WriteAllText($gen5, ((@('Update-PrecompForImage', 'Get-WProfileKey', 'Enter-WrTabSwap', 'Exit-WrTabSwap') | Where-Object { $all.ContainsKey($_) } | ForEach-Object { [string]$all[$_].Extent.Text }) -join "`r`n`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen5
$sav3 = @{}; foreach ($n in 'Set-PrecompFields', 'Get-ImageEncoding', 'Test-RawFluxWrite', 'Get-HighDensityReason', 'Get-HfeCellInfo', 'Get-WriteFactorNote', 'Get-TargetProfileText', 'Set-WProfileText', 'Get-WProfileSpec', 'Test-FluxImage', 'Sync-WTargetHead', 'Update-WLevelUi', 'Update-CurveButton', 'Get-TargetDrive') { $sav3[$n] = Get-Item "function:$n" -ErrorAction SilentlyContinue }
function Set-PrecompFields([string]$spec, [string]$fam) { $script:PeN++; $chkWPrecomp.Checked = $true; $v = $(if ($chkWSlow.Checked) { '0:20' } else { '0:10' }); $txtWPrecomp.Text = $v; $txtWPrecomp1.Text = $v; return '' }
function Get-ImageEncoding { return $null }; function Test-RawFluxWrite { return $false }; function Get-HighDensityReason { return '' }; function Get-WriteFactorNote { return '' }; function Get-TargetProfileText { return '' }; function Get-WProfileSpec { return 'p' }
function Get-HfeCellInfo { return @{ CellNs = 2000.0; Bits = 100000; DosTracks = -1; Tracks = 0; Source = 'HFE' } }; function Test-FluxImage { return $false }; function Set-WProfileText([string]$t, $n) { $lblWProfileInfo.Text = $t }
function Sync-WTargetHead { }; function Update-WLevelUi { }; function Update-CurveButton { }; function Get-TargetDrive { return '' }
$lbl3 = $(if ($lblWProfileInfo) { $lblWProfileInfo } else { $null }); $lblWProfileInfo = New-Object System.Windows.Forms.Label; $script:PrecompThresholdNs = 1950; $script:WrTabSwap = ''; $script:WProfileKey = ''
$h3 = { Update-PrecompForImage $txtWFile.Text }; $cmbWProfile.Add_SelectedIndexChanged($h3); $chkWSlow.Add_CheckedChanged($h3)
$f3 = Join-Path $here 'profil.hfe'; [System.IO.File]::WriteAllText($f3, 'x'); $s3 = @{ Path = $f3; Source = $f3; IsImage = $true }; $k3 = [ordered]@{}; $script:PeIdle = $true; $script:WrView = 'form'
foreach ($c in @(@{ N = 'ecriture rapide'; S = $false; P = 0; B = $true }, @{ N = 'ecriture lente, memes reglages'; S = $true; P = 0; B = $true }, @{ N = 'profil manuel'; S = $true; P = 3; B = $true }, @{ N = '--precomp decochee'; S = $true; P = 0; B = $false })) {
    $script:WrTabKeep = $null; $script:WrTabBack = $false; $script:OpOverride = $null; $script:WrSel = $s3; $tabs.SelectedTab = $tabW; $txtWFile.Text = $f3; $script:PresetSource = $f3; $cmbWFmt.SelectedIndex = 0
    $cmbWProfile.SelectedIndex = 0; $chkWSlow.Checked = $c.S; Update-PrecompForImage $f3; $cmbWProfile.SelectedIndex = $c.P; if ($c.P -eq 3) { $txtWPrecomp.Text = '0:7'; $txtWPrecomp1.Text = '0:9' }; $chkWPrecomp.Checked = $c.B; $own3 = "$(Get-Pe2)|$($lblWProfileInfo.Text)"
    $tabs.SelectedTab = $tabWr; $script:PeLog.Clear(); Set-WrMode 'slow' -NoRefresh; Update-PrecompForImage $f3; $pre3 = "$(Get-Pe2)|$($lblWProfileInfo.Text)"; $lc = $script:PeLog.Count; $script:PeLog.Clear(); $bad = @()
    foreach ($i in 1, 2) {
        $script:PeN = 0; Set-PeTab $tabW; if ("$(Get-Pe2)|$($lblWProfileInfo.Text)" -cne $own3) { $bad += "quittee : $(Get-Pe2)" }; if ($script:PeN -gt 1) { $bad += "$($script:PeN) calculs en quittant" }
        $script:PeN = 0; Set-PeTab $tabWr; if ("$(Get-Pe2)|$($lblWProfileInfo.Text)" -cne $pre3) { $bad += "retour : $(Get-Pe2)" }; if ($script:PeN -gt 1) { $bad += "$($script:PeN) calculs au retour" }
    }
    Sync-WrTabKeep -Closing; Sync-WrTabKeep -Refresh; if ("$(Get-Pe2)|$($lblWProfileInfo.Text)" -cne $pre3) { $bad += 'fermeture annulee' }; Set-PeTab $tabW
    if ($lc -lt 1) { $bad += 'carte choisie sans ligne' }; if ($script:PeLog.Count) { $bad += "$($script:PeLog.Count) ligne(s) au journal" }
    $k3[$c.N] = ($bad.Count -eq 0); if ($bad.Count) { "    $($c.N) : $($bad -join ' ; ')" }
}
# Rien de change depuis le dernier calcul : aucun calcul ; image modifiee sur le disque : calcul refait
$cmbWProfile.SelectedIndex = 0; $chkWSlow.Checked = $true; Update-PrecompForImage $f3; $script:PeN = 0
if ($all.ContainsKey('Exit-WrTabSwap')) { Enter-WrTabSwap; $chkWSlow.Checked = $false; $chkWSlow.Checked = $true; Exit-WrTabSwap; $n0 = $script:PeN; [System.IO.File]::WriteAllText($f3, 'autre'); Enter-WrTabSwap; Exit-WrTabSwap; $k3['rien de change : aucun calcul ; fichier image change : un calcul'] = ($n0 -eq 0 -and $script:PeN -eq 1 -and $script:WrTabSwap -ceq '') }
# K4 (etape 12u) : vraies Update-WritePlanUi, Enter- et Exit-WrTabSwap, Sync-WrTabKeep et Open-WritePage ; chaque reglage de l onglet
# demande un calcul du plan, comme dans 520 (Register-WAdvCtl, Register-WPlanCtl, Update-WLevelUi). Compte des calculs du plan et des mises
# a jour de la vue pour chaque chemin ; phrase et infobulles toujours celles d un calcul complet fait ensuite
$genK = Join-Path $here 'gen-page-ecrire-plan.ps1'; [System.IO.File]::WriteAllText($genK, [string]$all['Update-WritePlanUi'].Extent.Text, (New-Object System.Text.UTF8Encoding($true)))
$nmK = 'Get-WritePlanCached', 'Update-WVerifyUi', 'Update-WLevelSpreadTip', 'Show-WritePlan', 'Update-WPlanTip', 'Update-PatternNotes', 'Get-WriteAdvChanges', 'Update-WrFormView', 'Update-WrPage', 'Update-NavRail', 'Show-Tab', 'Get-WrSelection', 'Restore-WriteTabState', 'Update-PrecompForImage', 'Update-WritePlanUi'
$savK = @{}; foreach ($n in $nmK) { $it = Get-Item "function:$n" -ErrorAction SilentlyContinue; $savK[$n] = $(if ($it) { $it.ScriptBlock } else { $null }) }
. $genK
function Get-WritePlanCached { $script:K4N++; return @{ Full = "plan $(Get-Pe2)"; Verify = "verif $(Get-Pe2)"; Spread = "mesure $(Get-Pe2)" } }
function Update-WVerifyUi($v) { $script:K4V = [string]$v }; function Update-WLevelSpreadTip([string]$l) { $script:K4S = $l }; function Update-WPlanTip { }; function Get-WriteAdvChanges { }
function Show-WritePlan { if ($script:K4Err) { throw 'affichage' }; $script:WPlanFull = [string]$script:WPlanCur.Full; $lblWPlan.Text = $script:WPlanFull }
function Update-PatternNotes { $script:K4P = [string]$script:WPlanCur.Full }
function Update-WrFormView { $script:K4Vu++ }; function Update-WrPage { if ([string]$script:WrView -eq 'form') { Update-WrFormView } }; function Update-NavRail { }
function Get-WrSelection { return $s3 }
function Show-Tab($p) { $script:K4Av = $script:K4N; Set-PeNav $p }
function Set-PeNav($p) { $tabs.SelectedTab = $p; & $hq; if ($tabs.SelectedTab -eq $tabWr) { Update-WrPage } }   # les gestionnaires de 540, dans leur ordre
function Get-K4 { return "$($lblWPlan.Text)|$($script:K4V)|$($script:K4S)|$($script:K4P)|$(Get-Pe2)" }
$k4 = [ordered]@{}; $k4i = @(); $lb4 = $lblWPlan; $ur4 = $script:UiReady; $lblWPlan = New-Object System.Windows.Forms.Label; $script:UiReady = $true; $script:WPlanHold = $false; $script:K4Err = $false
function Test-K4([string]$n, [scriptblock]$do, [int]$plan, [int]$vue) {
    $script:K4N = 0; $script:K4Vu = 0; . $do; $a = $script:K4N; $b = $script:K4Vu; $s = Get-K4; Update-WritePlanUi
    $script:K4R = ($a -eq $plan -and $b -eq $vue -and $s -ceq (Get-K4) -and [string]$script:WrTabSwap -ceq '' -and -not $script:WPlanHold); $script:K4T = "$n : $a calcul(s), $b vue(s)$(if ($s -cne (Get-K4)) { ', phrase ou infobulles perimees' })"
}
$nh = @((Get-PeAst (Join-Path $mods '540-ui-accueil-restauration-barre.ps1')).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$tabs.Add_SelectedIndexChanged(') } | ForEach-Object { $_.Extent.Text })
$k4['gestionnaires de 540 : retablissement, puis page'] = ((@($nh | Where-Object { $_.Contains('Sync-WrTabKeep') -or $_.Contains('Update-WrPage') }) | ForEach-Object { $_.Contains('Sync-WrTabKeep') }) -join ',' -ceq 'True,False')
$h4 = { Update-WritePlanUi }; $ck4 = @($chkWPreErase, $chkWEraseEmpty, $chkWNoVerify, $chkWPrecomp, $chkWSlow, $chkWPostCheck); $nu4 = @($numWRetries, $numWRepair); $tx4 = @($txtWFile, $txtWTracks, $txtWPrecomp, $txtWPrecomp1); $cb4 = @($cmbWFmt, $cmbWProfile)
foreach ($c in $ck4) { $c.Add_CheckedChanged($h4) }; foreach ($c in $nu4) { $c.Add_ValueChanged($h4) }; foreach ($c in $tx4) { $c.Add_TextChanged($h4) }; foreach ($c in $cb4) { $c.Add_SelectedIndexChanged($h4) }
foreach ($m in 'slow', 'fast') {
    Set-PeOwn; $script:PeIdle = $true; $script:OpOverride = $null; $script:WrView = 'form'; $script:WrTabBack = $false; $script:WrTabUndo = $null; $tabs.SelectedTab = $tabW; $script:WrSel = $null; $script:WrMode = $m
    $script:PeLog.Clear(); Test-K4 "$m, arrivee de la Bibliotheque" { Open-WritePage } 1 2; $k4["$m arrivee"] = ($script:K4R -and $script:K4Av -eq 1); $k4i += $script:K4T; $j1 = $script:PeLog -join ' | '
    Set-PeOwn; $script:PeLog.Clear(); $script:WrTabKeep = $null; Set-WrMode $m -NoRefresh; Update-PrecompForImage $f3; $k4["$m arrivee : lignes du journal"] = ($script:PeLog.Count -gt 0 -and $j1 -ceq ($script:PeLog -join ' | '))
    foreach ($i in 1, 2) { Test-K4 "$m, page quittee" { Set-PeNav $tabW } 1 0; $k4["$m quittee $i"] = $script:K4R; $k4i += $script:K4T; Test-K4 "$m, page rouverte" { Set-PeNav $tabWr } 1 1; $k4["$m rouverte $i"] = $script:K4R; $k4i += $script:K4T }
}
# Retour pendant une operation, repris au repos par le minuteur (600) ; fermeture annulee, page affichee : vue refaite, puis minuteur
Set-PeNav $tabW; $script:PeIdle = $false; Set-PeNav $tabWr; $script:PeIdle = $true; Test-K4 'reprise au repos' { Sync-WrTabKeep -Refresh } 1 1; $k4['reprise au repos'] = $script:K4R; $k4i += $script:K4T
Sync-WrTabKeep -Closing; Test-K4 'fermeture annulee' { Sync-WrTabKeep -Cancel } 0 1; $k4['fermeture annulee'] = $script:K4R; $k4i += $script:K4T; Sync-WrTabKeep -Refresh
$script:WrTabKeep.Hold = $true; Sync-WrTabKeep -Closing; Test-K4 'fermeture annulee, reglages d une operation' { Sync-WrTabKeep -Cancel } 1 1; $k4['fermeture annulee, reglages d une operation'] = $script:K4R; $k4i += $script:K4T; $script:WrTabKeep.Hold = $false
$tabs.SelectedTab = $tabW; Test-K4 'fermeture annulee, autre page' { Sync-WrTabKeep -Cancel } 0 0; $k4['fermeture annulee, autre page : aucune vue'] = $script:K4R; $tabs.SelectedTab = $tabWr
# Erreur pendant le retablissement ou a l arrivee : indicateurs vides, un calcul, erreur transmise comme avant
$rs4 = (Get-Item 'function:Restore-WriteTabState').ScriptBlock; function Restore-WriteTabState($s) { $chkWPostCheck.Checked = -not $chkWPostCheck.Checked; throw 'essai' }
Test-K4 'erreur en quittant' { $script:K4E = $false; try { Set-PeNav $tabW } catch { $script:K4E = $true } } 1 0; $k4['erreur en quittant'] = ($script:K4R -and $script:K4E); $k4i += $script:K4T; Set-Item 'function:Restore-WriteTabState' $rs4
$up4 = (Get-Item 'function:Update-PrecompForImage').ScriptBlock; Set-PeOwn; $tabs.SelectedTab = $tabW; function Update-PrecompForImage([string]$p) { throw 'essai' }
$chkWSlow.Remove_CheckedChanged($h3); $cmbWProfile.Remove_SelectedIndexChanged($h3); Test-K4 'erreur a l arrivee' { $script:K4E = $false; try { Open-WritePage } catch { $script:K4E = $true } } 1 0; $k4['erreur a l arrivee'] = ($script:K4R -and $script:K4E); $k4i += $script:K4T
Set-Item 'function:Update-PrecompForImage' $up4; $chkWSlow.Add_CheckedChanged($h3); $cmbWProfile.Add_SelectedIndexChanged($h3)
# Erreur du dernier calcul : l etat de la page est pose quand meme
Set-PeOwn; $tabs.SelectedTab = $tabWr; $script:WrTabBack = $false; Set-WrMode 'slow' -NoRefresh; $script:K4Err = $true; $e4 = ''
try { Set-PeNav $tabW } catch { $e4 = 'sortie' }; $k4['erreur du dernier calcul, page quittee'] = ($e4 -ceq '' -and $script:WrTabBack -and -not $script:WrTabKeep -and [string]$script:WrTabSwap -ceq '')
$script:K4Err = $false; $txtWFile.Text = 'autre.img'; $script:PresetSource = 'autre.img'; $script:K4Err = $true; try { Set-PeNav $tabWr } catch { $e4 = 'retour' }; $k4['erreur du dernier calcul, page rouverte'] = ($e4 -ceq '' -and $script:WrTabKeep -and $script:WrTabKeep.OwnImg -and [string]$script:WrTabSwap -ceq ''); $script:K4Err = $false
foreach ($c in $ck4) { $c.Remove_CheckedChanged($h4) }; foreach ($c in $nu4) { $c.Remove_ValueChanged($h4) }; foreach ($c in $tx4) { $c.Remove_TextChanged($h4) }; foreach ($c in $cb4) { $c.Remove_SelectedIndexChanged($h4) }
foreach ($n in $nmK) { if ($savK[$n]) { Set-Item "function:$n" $savK[$n] } else { Remove-Item "function:$n" -ErrorAction SilentlyContinue } }
$lblWPlan = $lb4; $script:UiReady = $ur4; $script:WPlanCur = $null; $script:WPlanFull = ''; $script:WrTabKeep = $null; $script:WrTabUndo = $null; $script:WrSel = $null; $tabs.SelectedTab = $tabWr
$k4Bad = @($k4.Keys | Where-Object { -not $k4[$_] })
Chk 'K4' ($k4Bad.Count -eq 0) "un calcul du plan par changement de page : $(@($k4i | Select-Object -Unique) -join ' ; ') ; ecarts : $(if ($k4Bad.Count) { $k4Bad -join ', ' } else { 'aucun' })"
$cmbWProfile.Remove_SelectedIndexChanged($h3); $chkWSlow.Remove_CheckedChanged($h3); if ($lbl3) { $lblWProfileInfo = $lbl3 }
foreach ($n in @($sav3.Keys)) { if ($sav3[$n]) { Set-Item "function:$n" $sav3[$n].ScriptBlock } else { Remove-Item "function:$n" -ErrorAction SilentlyContinue } }
function Update-PrecompForImage([string]$p) { $script:PeCalls.Add("profil:$p") }
$script:PeIdle = $idle0; $script:WrTabBack = $false; $k3Bad = @($k3.Keys | Where-Object { -not $k3[$_] })
Chk 'K3' ($k3Bad.Count -eq 0) "page « Ecrire » quittee et rouverte deux fois, fermeture annulee : aucune ligne « Profil precomp », un calcul au plus, reglages, champs et libelle exacts ($(@($k3.Keys) -join ' ; ')) ; ecarts : $(if ($k3Bad.Count) { $k3Bad -join ', ' } else { 'aucun' })"
$cmbDrive = $drv0; $script:WrSel = $null; $script:WrTabKeep = $null; $script:OpOverride = $null
function Restore-WriteTabState($s) { $script:PeCalls.Add('onglet retabli') }
function Save-Config { return $true }
$script:LibOpLast = $null
$script:OpOverride = @{ Kind = 'library'; Written = $true; Stopped = $false; Refused = $false; Saved = $null }; Exit-OpOverride
$q1['issue de la Bibliotheque notee'] = ($script:LibOpLast.Written -and -not $script:LibOpLast.Stopped -and -not $script:LibOpLast.Refused)
$script:OpOverride = @{ Kind = 'library'; Written = $false; Stopped = $true; Refused = $false; Saved = $null }; Exit-OpOverride -Keep
$q1['issue notee, fin sans avis'] = ($script:LibOpLast.Stopped -and -not $script:LibOpLast.Written)
$script:LibOpLast = 'inchange'
$script:OpOverride = @{ Kind = 'restore'; Written = $true; Saved = $null }; Exit-OpOverride
$q1['restauration : rien'] = ($script:LibOpLast -ceq 'inchange')
$q1Bad = @($q1.Keys | Where-Object { -not $q1[$_] })
Chk 'Q1' ($q1Bad.Count -eq 0) "Set-WritePreset -Quiet : memes reglages que sans, aucune ligne de journal (ecriture lente et rapide) ; Exit-OpOverride : issue d une operation de la Bibliotheque notee, avec ou sans avis, rien pour la restauration ; ecarts : $(if ($q1Bad.Count) { $q1Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
'--- B : fin d une ecriture avec controle (lot B)'
$tabAl = New-Object System.Windows.Forms.TabPage; $tabAl.Text = 'Qualité'
$tabH = New-Object System.Windows.Forms.TabPage; $tabH.Text = 'Accueil'
$tabs.TabPages.AddRange([System.Windows.Forms.TabPage[]]@($tabAl, $tabH))
$script:Restore = $null
$b1 = [ordered]@{}
$script:CheckTabReturn = $null; $tabs.SelectedTab = $tabWr; $script:PeCalls.Clear(); Enter-CheckTab
$b1['page Ecrire : reste affichee'] = ($tabs.SelectedTab -eq $tabWr -and $null -eq $script:CheckTabReturn)
$tabs.SelectedTab = $tabW; Enter-CheckTab
$b1['onglet Ecriture : Qualite affichee'] = ($tabs.SelectedTab -eq $tabAl -and $script:CheckTabReturn -eq $tabW)
Exit-CheckTab -Stay
$b1['fin du controle : Qualite reste'] = ($tabs.SelectedTab -eq $tabAl -and $null -eq $script:CheckTabReturn)
$tabs.SelectedTab = $tabW; Enter-CheckTab; Exit-CheckTab
$b1['arret : retour a l onglet d avant'] = ($tabs.SelectedTab -eq $tabW)
$cwc = [string]$all['Complete-WriteCheck'].Extent.Text; $swc = [string]$all['Stop-WriteCheck'].Extent.Text
$b1['Complete-WriteCheck : -Stay ; Stop-WriteCheck : retour'] = ($cwc.Contains('Exit-CheckTab -Stay') -and -not $swc.Contains('Exit-CheckTab -Stay') -and $swc.Contains('Exit-CheckTab'))
$b1['bilan pour l ecran de fin'] = ($cwc.Contains('Healthy = $nSn;') -and $cwc.Contains('$nSn = [math]::Max(0, $nOk - $wkO.Count - $dfK.Count - $lim.Count - $ncP.Count)') -and   # 12.15 rc3 : sans copie comparee, $wkO = $weak et $dfK vide ; $lim, pistes a la limite de la source, vide sans copie de flux ; $ncP, pistes restees non comparees, vide sans table par motif
         $cwc.Contains('Map = (Get-CheckTrackMap $rep)') -and ([string]$all['Show-WriteCheckTable'].Extent.Text).Contains('$script:LastCheckScore = @{ Score = $res.Score; Lvl = $res.Lvl; Worst = $res.Worst; Avg = $res.Avg }') -and $cwc.Contains('Worst = $(if ($sc) { [string]$sc.Worst } else { '''' })'))   # 12.12 finale : piste du score
$b1Bad = @($b1.Keys | Where-Object { -not $b1[$_] })
Chk 'B1' ($b1Bad.Count -eq 0) "lot B : $(@($b1.Keys) -join ' ; ') ; ecarts : $(if ($b1Bad.Count) { $b1Bad -join ', ' } else { 'aucun' })"
# Complete-WriteProgress reelle : issue de la barre gardee
function Get-WriteProgEnd($wp) { $script:WriteProgEndOk = [bool]$script:PeOk; return [string]$script:PeEnd }
$lblWCal = New-Object System.Windows.Forms.Label; $pbWCal = New-Object System.Windows.Forms.ProgressBar
$script:Cal = $null
$script:PeOk = $true; $script:PeEnd = 'Écriture terminée.'; $script:WriteProg = @{ Check = $false }; Complete-WriteProgress; $e1 = $script:WriteProgLast
$script:PeOk = $false; $script:PeEnd = 'Écriture interrompue : voir le journal.'; $script:WriteProg = @{ Check = $true }; Complete-WriteProgress; $e2 = $script:WriteProgLast
Chk 'B2' ($e1.Ok -and -not $e1.Check -and -not $e2.Ok -and $e2.Check -and $null -eq $script:WriteProg) "fin de la barre de l ecriture : issue gardee pour l ecran de fin (terminee : $($e1.Ok) ; interrompue : $($e2.Ok))"

# =====================================================================================================================
'--- X : suivi de l ecriture par etapes (rc10, rc11)'
$script:WrStepLabels = $null
$script:WrPlanLabels = @(1..10)      # toutes les lignes du plan de X1 (la selection a huit lignes est vue en L4)
$pX = @{ Refuse = ''; Segs = @(@{ T = 'image entière'; K = 'src' }, @{ T = 'effacement haute fréquence des pistes'; K = 'erase' }, @{ T = "mesure de la disquette : sur l'image"; K = 'measure' },
                                @{ T = 'écriture tête 0 puis tête 1'; K = 'heads' }, @{ T = 'contrôle de toutes les pistes, 3 passe(s) de réécriture au plus'; TC = 'contrôle de toutes les pistes'; Rep = 3; K = 'check' },
                                @{ T = "contenu vérifié par l'application"; K = 'verify'; Tie = 'check' }, @{ T = 'pour le lecteur cible 0'; K = 'target'; Crit = $true }) }
$stx = @(New-WrSteps $pX 'slow')
$rX = @{ Start = (Get-Date).AddSeconds(-5); Steps = $stx; Reach = -1; VerT = '' }
$fakeGw = [pscustomobject]@{ HasExited = $false }
$script:PeRun = [System.Collections.Generic.List[int]]::new()
function Get-PeStates { $script:PeRun.Add(@($rX.Steps | Where-Object { [string]$_.State -ceq 'run' }).Count); return (@($rX.Steps | ForEach-Object { "$($_.K)=$($_.State)" }) -join ' ') }
function Get-PeStep([string]$k, $r = $rX) { return @($r.Steps | Where-Object { [string]$_.K -ceq $k })[0] }
$x1 = [ordered]@{}
$script:Cal = $null; $script:WriteProg = $null; $script:WriteWarm = $null; $script:GwProc = $null; $script:GwLastArgs = @(); $script:Rep = $null; $script:ContentMeasureSum = $null
Update-WrSteps $rX
$x1['avant tout : etapes a venir, informations en puce'] = ((Get-PeStates) -ceq 'src=info measure=todo erase=todo heads=todo target=info check=todo verify=todo rewrite=todo replace=info')
$script:Cal = @{ Mode = 'content' }; Update-WrSteps $rX
$x1['mesure sur l image'] = ((Get-PeStates) -ceq 'src=info measure=run erase=todo heads=todo target=info check=todo verify=todo rewrite=todo replace=info')
$script:ContentMeasureSum = @{ At = (Get-Date); Sum = @{ 0 = 'k 1 par défaut'; 1 = 'non mesuré, k 1,05 de la marque' }; Src = @{ 0 = 'defaut'; 1 = 'lecteur' } }
$script:Cal = $null; $script:WriteProg = @{ Seg = 'write' }; $script:GwProc = $null; $script:GwLastArgs = @('write', '--drive=A', '--tracks=h=0')
$phStale = Get-WrPhase
$x1['commande gw d avant, rien en cours : aucune etape'] = ($phStale.K -ceq '')
$script:WriteWarm = @{ WarmSec = 60 }; Update-WrSteps $rX
$mV = Get-WrStepView (Get-PeStep 'measure')
$x1['prechauffage : etape de l effacement ; mesure faite, facteur de chaque tete'] = ((Get-PeStates) -ceq 'src=info measure=done erase=run heads=todo target=info check=todo verify=todo rewrite=todo replace=info' -and
    $mV.Text -ceq ([string][char]0x2713 + '  Disquette mesurée : tête 0 k 1 par défaut ; tête 1 non mesuré, k 1,05 de la marque.') -and $mV.Ink -ceq 'warn')
$script:WriteWarm = $null; $script:GwProc = $fakeGw; $script:GwLastArgs = @('write', '--drive=A', '--tracks=c=0-79:h=1'); $ph = Get-WrPhase; Update-WrSteps $rX
$x1['ecriture, tete lue dans --tracks'] = ((Get-PeStates) -ceq 'src=info measure=done erase=done heads=run target=info check=todo verify=todo rewrite=todo replace=info' -and $ph.K -ceq 'heads' -and $ph.Head -eq 1)
$script:GwProc = $null; $script:GwLastArgs = @('erase', '--drive=A'); Update-WrSteps $rX
$x1['entre deux commandes : rien ne recule'] = ((Get-PeStates) -ceq 'src=info measure=done erase=done heads=run target=info check=todo verify=todo rewrite=todo replace=info')
$script:WriteProg = @{ Seg = 'check' }; $script:Rep = @{ Round = 0; Max = 3; Measured = 0; State = @{}; Content = $null }; Update-WrSteps $rX
$x1['controle : relecture seule en cours, comparaison a venir'] = ((Get-PeStates) -ceq 'src=info measure=done erase=done heads=done target=info check=run verify=todo rewrite=todo replace=info')
$script:Rep.Measured = 160; $script:Rep.Content = @{ Why = ''; Done = @{ '3.1' = 4 } }; $script:Rep.State = @{ '3.1' = @{ Content = 'diff'; Level = 2 }; '0.0' = @{ Level = 0 } }; $script:Rep.Round = 1
Update-WrSteps $rX
$vS = Get-PeStep 'verify'; $wS = Get-PeStep 'rewrite'
$x1['premiere analyse : relecture et comparaison faites, puis passe de reecriture en cours'] = ((Get-PeStates) -ceq 'src=info measure=done erase=done heads=done target=info check=done verify=done rewrite=run replace=info' -and
    $vS.DoneT -ceq "Contenu comparé à l'image : 1 piste(s) différente(s) : 3.1." -and $wS.RunT -ceq 'Réécriture des pistes faibles, passe 1/3…')
$script:Cal = @{ Mode = 'level' }; Update-WrSteps $rX; $script:Cal = $null
$x1['mesure apres coup : rien ne recule'] = ((Get-PeStates) -ceq 'src=info measure=done erase=done heads=done target=info check=done verify=done rewrite=run replace=info')
$x1['une seule etape en cours a la fois'] = (@($script:PeRun | Where-Object { $_ -gt 1 }).Count -eq 0 -and @($script:PeRun | Where-Object { $_ -eq 1 }).Count -ge 6)
$sv = Get-WrStepView $vS; $sw = Get-WrStepView $wS; $si = Get-WrStepView (Get-PeStep 'src'); $st = Get-WrStepView (Get-PeStep 'target')
$sm = Get-WrStepView @{ State = 'todo'; T = 'Sans mesure.'; Ink = 'warn' }; $sk = Get-WrStepView @{ State = 'skip'; T = 'Sans effacement.'; Ink = 'text' }
$x1['presentation'] = ($sv.Text -ceq ([string][char]0x2713 + "  Contenu comparé à l'image : 1 piste(s) différente(s) : 3.1.") -and $sv.Ink -ceq 'ok' -and -not $sv.Bold -and
    $sw.Text -ceq ([string][char]0x25B6 + '  Réécriture des pistes faibles, passe 1/3…') -and $sw.Bold -and $sw.Ink -ceq 'accent' -and
    $si.Text -ceq ([string][char]0x2022 + '  Image entière.') -and $si.Ink -ceq 'muted' -and -not $si.Bold -and $st.Text -ceq ([string][char]0x2022 + '  Pour le lecteur cible 0.') -and $st.Ink -ceq 'warn' -and
    $sm.Text -ceq ([string][char]0x25CB + '  Sans mesure.') -and $sm.Ink -ceq 'warn' -and $sk.Text -ceq ([string][char]0x2013 + '  Sans effacement.') -and $sk.Ink -ceq 'muted')
# mesure : facteur mesure sur les deux tetes ; resume d une mesure d avant le lancement ignore
$script:ContentMeasureSum = @{ At = (Get-Date); Sum = @{ 0 = 'k 1,10 mesuré par l''asymétrie'; 1 = 'k 1,20 mesuré par l''asymétrie' }; Src = @{ 0 = 'mesure'; 1 = 'mesure' } }
Update-WrSteps $rX; $m2 = Get-WrStepView (Get-PeStep 'measure')
$script:ContentMeasureSum.At = (Get-Date).AddMinutes(-10); Update-WrSteps $rX; $m3 = Get-WrStepView (Get-PeStep 'measure')
$x1['mesure : facteur mesure ; resume d une mesure d avant le lancement ignore'] = ($m2.Text -ceq ([string][char]0x2713 + '  Disquette mesurée : facteur mesuré sur cette disquette.') -and $m2.Ink -ceq 'ok' -and
    $m3.Text -ceq ([string][char]0x2713 + '  Disquette mesurée.') -and $m3.Ink -ceq 'ok')
# ecriture sans mesure (« Ecrire sans mesure » a la confirmation) : la mesure n est jamais vue, elle n est pas cochee
$rN = @{ Start = (Get-Date).AddSeconds(-5); Steps = @(New-WrSteps $pX 'slow'); Reach = -1; VerT = '' }
$script:Rep = $null; $script:WriteProg = @{ Seg = 'write' }; $script:GwProc = $fakeGw; $script:GwLastArgs = @('erase', '--drive=A', '--hfreq'); Update-WrSteps $rN
$nV = Get-WrStepView (Get-PeStep 'measure' $rN); $nE = Get-PeStep 'erase' $rN
$x1['ecriture sans mesure : mesure non faite, sans coche'] = ((Get-PeStep 'measure' $rN).State -ceq 'miss' -and $nV.Text -ceq ([string][char]0x2013 + '  Mesure de la disquette non faite.') -and $nV.Ink -ceq 'muted' -and $nE.State -ceq 'run')
$script:GwProc = $null
# verification de gw : liee a l ecriture ; etape sans objet
$pG = @{ Refuse = ''; Segs = @(@{ T = 'sans effacement'; K = 'erase'; Skip = $true }, @{ T = 'écriture des deux têtes ensemble'; K = 'heads' }, @{ T = 'contrôle complet non demandé'; K = 'check'; Skip = $true }, @{ T = 'vérification gw'; K = 'verify'; Tie = 'heads' }) }
$rG = @{ Steps = @(New-WrSteps $pG 'fast'); Reach = -1; VerT = '' }
$script:WriteProg = @{ Seg = 'write' }; $script:Rep = $null; $script:WriteWarm = @{ WarmSec = 60 }; Update-WrSteps $rG
$g1 = (@($rG.Steps | ForEach-Object { "$($_.K)=$($_.State)" }) -join ' ')
$script:WriteWarm = $null
$x1['ecriture rapide : prechauffage = ecriture (pas d effacement), verification de gw avec elle'] = ($g1 -ceq 'erase=skip heads=run verify=run check=skip replace=info')
# lignes en trop : informations retirees d abord
$script:WrStepLabels = @(1..6)
$pM = @{ Refuse = ''; Segs = @(@{ T = 'a'; K = 'src' }, @{ T = 'b'; K = 'erase' }, @{ T = 'c'; K = 'heads' }, @{ T = 'd'; K = 'check' }, @{ T = 'e'; K = 'zones' }, @{ T = 'f'; K = 'adv' }, @{ T = 'g'; K = 'factor' }) }
$sM = (@(New-WrSteps $pM 'slow') | ForEach-Object { $_.K }) -join ','
$script:WrStepLabels = $null
$x1['lignes en trop : options puis zones retirees d abord'] = ($sM -ceq 'src,factor,erase,heads,check,replace')
$script:WrPlanLabels = $null
$x1Bad = @($x1.Keys | Where-Object { -not $x1[$_] })
Chk 'X1' ($x1Bad.Count -eq 0) "suivi par etapes : $(@($x1.Keys) -join ' ; ') ; ecarts : $(if ($x1Bad.Count) { $x1Bad -join ', ' } else { 'aucun' })"

# X2 : rendu du suivi sur de vrais controles (jamais affiches) ; vraie Update-WrRunView remise (U1 l a remplacee par un
# bouchon)
$genV = Join-Path $here 'gen-suivi-vue.ps1'
[System.IO.File]::WriteAllText($genV, [string]$all['Update-WrRunView'].Extent.Text, (New-Object System.Text.UTF8Encoding($true)))
. $genV
Remove-Item -LiteralPath $genV -Force
$script:WrFontStep = New-Object System.Drawing.Font('Segoe UI Semibold', 9); $script:WrFontStepN = New-Object System.Drawing.Font('Segoe UI', 9)
$pnlWrRun = New-Object System.Windows.Forms.Panel; $pnlWrRun.Location = '12,108'; $pnlWrRun.Size = '812,150'
$script:WrStepLabels = @(); for ($i = 0; $i -lt 10; $i++) { $l = New-Object System.Windows.Forms.Label; $l.Size = '782,20'; $pnlWrRun.Controls.Add($l); $script:WrStepLabels += $l }
$lblWrRunText = New-Object System.Windows.Forms.Label; $pbWrRun = New-Object System.Windows.Forms.ProgressBar; $pbWrRun.Size = '784,20'
$lblWrRunTime = New-Object System.Windows.Forms.Label; $btnWrStop = New-Object System.Windows.Forms.Button; $btnStop = New-Object System.Windows.Forms.Button
$tip = New-Object System.Windows.Forms.ToolTip
$lblWCal.Text = 'Écriture : 45 %'
# Etape 12u : cadres et controles de la section 1, places aussi par Set-WrFormWidth (X8 : ceux de 522)
$pnlWr1 = New-Object System.Windows.Forms.Panel; $pnlWr1.Location = '12,6'; $pnlWr3 = New-Object System.Windows.Forms.Panel; $btnWrDrives = New-Object System.Windows.Forms.Button; $script:WrCards = @()
$cmbWrDrive = New-Object System.Windows.Forms.ComboBox; $cmbWrBrand = New-Object System.Windows.Forms.ComboBox; $cmbWrTarget = New-Object System.Windows.Forms.ComboBox; $lblWrTarget = New-Object System.Windows.Forms.Label; $lblWrLine = New-Object System.Windows.Forms.Label
$script:WrRun = @{ Start = (Get-Date).AddSeconds(-30); Text0 = 'avant'; Steps = $rX.Steps }
$script:WriteProg = @{ Seg = 'check' }; $script:Cal = $null
Update-WrRunView
$ls = $script:WrStepLabels
$iC = [array]::IndexOf(@($rX.Steps | ForEach-Object { $_.K }), 'rewrite')
$x2 = [ordered]@{
    'textes des lignes' = ($ls[0].Text -ceq ([string][char]0x2022 + '  Image entière.') -and $ls[$iC].Text -ceq ([string][char]0x25B6 + '  Réécriture des pistes faibles, passe 1/3…'))
    'etape en cours en gras, les autres non' = ([object]::ReferenceEquals($ls[$iC].Font, $script:WrFontStep) -and [object]::ReferenceEquals($ls[0].Font, $script:WrFontStepN))
    'detail sous l etape en cours, lignes suivantes decalees' = ($lblWrRunText.Top -eq $ls[$iC].Top + 20 -and $ls[$iC + 1].Top -eq $ls[$iC].Top + 40 -and $lblWrRunText.Text -ceq 'Écriture : 45 %')
    'barre, duree, cadre et bouton sous les lignes' = ($pbWrRun.Top -eq $ls[$rX.Steps.Count - 1].Top + 26 -and $lblWrRunTime.Top -eq $pbWrRun.Top + 28 -and $pnlWrRun.Height -eq $lblWrRunTime.Top + 30 -and $btnWrStop.Top -eq $pnlWrRun.Top + $pnlWrRun.Height + 12)
}
$x2Bad = @($x2.Keys | Where-Object { -not $x2[$_] })
Chk 'X2' ($x2Bad.Count -eq 0) "rendu du suivi : $(@($x2.Keys) -join ' ; ') ; ecarts : $(if ($x2Bad.Count) { $x2Bad -join ', ' } else { 'aucun' })"
$script:WrRun = $null; $script:WriteProg = $null; $script:Rep = $null

# X3 (12.15, etape 9) : vraies Update-WrFormView et Update-WrRunView : ligne du lecteur cible aux noms de 24 caracteres
# (DriveNameMax), en francais et en anglais, page de 852 px (taille par defaut) et de 783 px (taille minimale) : texte
# entier (hauteur demandee a la largeur posee), dans la partie visible de la page, lignes suivantes, cadre, boutons et
# consigne sous elle ; plan court ensuite : 18 px par ligne et cadre d avant ; vrai gestionnaire de 522 : page elargie,
# lignes replacees. rc2 : 786 x 18 px fixes, texte de 864 px coupe au bord droit
function Update-WrDrives { }
function Get-WrDriveLine { return @{ Text = 'ligne'; Ink = 'text' } }
function Get-WritePlanCached { return $script:PePlan }
function Set-PrimaryEnabled($btn, [bool]$on, [string]$glyph = '') { $btn.Enabled = $on }
$tabW3 = $tabWr; $tabWr = New-Object System.Windows.Forms.TabPage; $tabWr.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
$lblWrLine = New-Object System.Windows.Forms.Label; $script:WrCards = @(); $script:WrNote = ''; $script:GwProc = $null; $script:WrMode = 'slow'
$pnlWr3 = New-Object System.Windows.Forms.Panel; $pnlWr3.Location = '12,276'; $pnlWr3.Size = '812,154'
$btnWrGo = New-Object System.Windows.Forms.Button; $btnWrCancel = New-Object System.Windows.Forms.Button; $lblWrHint = New-Object System.Windows.Forms.Label
$lblWrHint.Location = '446,436'; $lblWrHint.Size = '378,42'; $lblWrHint.UseMnemonic = $false; $lblWrHint.AutoEllipsis = $true
$script:WrPlanLabels = @(); for ($i = 0; $i -lt 8; $i++) { $l = New-Object System.Windows.Forms.Label; $l.Size = '786,18'; $l.AutoEllipsis = $true; $l.UseMnemonic = $false; $pnlWr3.Controls.Add($l); $script:WrPlanLabels += $l }
$tabWr.Controls.AddRange([System.Windows.Forms.Control[]]@($pnlWr3, $btnWrGo, $btnWrCancel, $lblWrHint, $pnlWrRun))
$hs3 = @($a522.EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$tabWr.Add_SizeChanged(') })
if ($hs3.Count -eq 1) { $genH = Join-Path $here 'gen-taille-page.ps1'; [System.IO.File]::WriteAllText($genH, $hs3[0].Extent.Text, (New-Object System.Text.UTF8Encoding($true))); . $genH; Remove-Item -LiteralPath $genH -Force }
$x3Bad = @(); $x3Info = @(); $view0 = $script:WrView
$nA = 'ALPHA atelier du fond 01'; $nB = 'BETA atelier du fond 002'
if ($hs3.Count -ne 1) { $x3Bad += 'gestionnaire de la taille de la page introuvable dans 522' }
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg
    $long = (T 'pour le lecteur cible {0} : courbe de cette disquette × facteur par cylindre de la calibration croisée {1} → {0}') -f $nB, $nA
    if ($lg -eq 'en' -and $long -clike 'pour le*') { $x3Bad += 'ligne non traduite' }
    foreach ($pw in 852, 783) {
        $script:WrView = 'form'; $tabWr.Size = New-Object System.Drawing.Size($pw, 480)
        $script:PePlan = @{ Refuse = ''; Segs = @(@{ T = 'effacement'; K = 'erase' }, @{ T = $long; K = 'target'; Crit = $true }, @{ T = 'page de plus'; K = 'adv' }) }
        Update-WrFormView
        $vis = $pw - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
        $prev = 30; $two = 0
        for ($i = 0; $i -lt 4; $i++) {
            $l = $script:WrPlanLabels[$i]; $need = $(if ($l.PreferredWidth -le $l.Width) { 18 } else { $l.GetPreferredSize((New-Object System.Drawing.Size($l.Width, 0))).Height })
            if ($l.Top -ne $prev) { $x3Bad += "$lg $pw : ligne $i a $($l.Top) px pour $prev" }
            if ($l.Height -lt $need) { $x3Bad += "$lg $pw : ligne $i coupee ($($l.Height) px pour $need)" }
            if ($pnlWr3.Left + $l.Right -gt $vis) { $x3Bad += "$lg $pw : ligne $i hors de la page visible ($($pnlWr3.Left + $l.Right) px pour $vis)" }
            if ($l.Height -gt 18) { $two++; if (-not $l.Text.Contains($nA)) { $x3Bad += "$lg $pw : ligne courte agrandie" } }
            $prev = $l.Bottom
        }
        if ($two -ne 1) { $x3Bad += "$lg $pw : $two ligne(s) sur plusieurs lignes (1 attendue)" }
        if ($pnlWr3.Height -ne $prev + 6 -or $btnWrGo.Top -ne $pnlWr3.Bottom + 12 -or $lblWrHint.Top -ne $btnWrGo.Top -or $btnWrCancel.Top -ne $btnWrGo.Top) { $x3Bad += "$lg $pw : cadre ou boutons" }
        # Consigne a droite du bouton : entiere et dans la partie visible (cloture de l etape 9 ; avant : 378 px fixes, fin
        # cachee a la taille minimale en anglais), puis avec un avis plus long que ses deux lignes
        foreach ($note in '', ('Avis de la page, plus long que deux lignes de la consigne. ' * 3).Trim()) {
            $script:WrNote = $note; Update-WrFormView
            $need = $lblWrHint.GetPreferredSize((New-Object System.Drawing.Size($lblWrHint.Width, 0))).Height
            if (-not $lblWrHint.Text -or $lblWrHint.Right -gt $vis -or $lblWrHint.Height -lt $need) { $x3Bad += "$lg $pw : consigne (bord droit $($lblWrHint.Right) px pour $vis, hauteur $($lblWrHint.Height) pour $need)" }
            if (-not $note -and $lblWrHint.Height -ne 42) { $x3Bad += "$lg $pw : consigne de $($lblWrHint.Height) px de haut (42 attendus)" }
            if ($note -and $lblWrHint.Height -le 42) { $x3Bad += "$lg $pw : avis trop court pour l essai" }
        }
        $script:WrNote = ''; Update-WrFormView
        if ($lblWrHint.Width -ne $(if ($pw -eq 852) { 378 } else { 318 }) -and [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth -eq 17) { $x3Bad += "$lg $pw : consigne de $($lblWrHint.Width) px de large" }
        $x3Info += "$lg $pw px : $($script:WrPlanLabels[1].Width) x $($script:WrPlanLabels[1].Height), consigne $($lblWrHint.Width) x $($lblWrHint.Height)"
        # Meme ligne pendant l ecriture
        $script:WrRun = @{ Start = (Get-Date); Text0 = ''; Steps = @(@{ K = 'target'; T = $long; Ink = 'warn'; State = 'todo' }, @{ K = 'replace'; T = 'Fin.'; Ink = 'text'; State = 'todo' }) }
        Update-WrRunView
        $l = $script:WrStepLabels[0]; $need = $l.GetPreferredSize((New-Object System.Drawing.Size($l.Width, 0))).Height
        if (-not $l.Text.Contains($nA) -or $l.Height -lt $need -or $l.Height -lt 30 -or $script:WrStepLabels[1].Top -ne $l.Bottom -or $script:WrStepLabels[1].Height -ne 20) { $x3Bad += "$lg $pw : suivi de l ecriture ($($l.Height) px pour $need, suivante a $($script:WrStepLabels[1].Top))" }
    }
}
$script:Lang = 'fr'; $script:WrRun = $null
# Page elargie sans mise a jour du plan : le gestionnaire de 522 replace les lignes
$w0 = $script:WrPlanLabels[1].Width; $tabWr.Size = New-Object System.Drawing.Size(852, 480); $w1 = $script:WrPlanLabels[1].Width
if (-not ($w0 -lt 786 -and $w1 -eq 786)) { $x3Bad += "page elargie : largeur $w0 puis $w1 px" }
$script:PePlan = @{ Refuse = ''; Segs = @(@{ T = 'effacement'; K = 'erase' }) }; Update-WrFormView
if ($pnlWr3.Height -ne 72 -or $script:WrPlanLabels[1].Top -ne 48 -or $script:WrPlanLabels[1].Height -ne 18) { $x3Bad += "plan court : cadre de $($pnlWr3.Height) px (72 attendus)" }
Chk 'X3' ($x3Bad.Count -eq 0) "ligne du lecteur cible aux noms longs, avant et pendant l ecriture : $($x3Info -join ' ; ') ; ecarts : $(if ($x3Bad.Count) { $x3Bad -join ' ; ' } else { 'aucun' })"
# X7 (etape 12q) : carte « Rapide » (vraies instructions de 522, vraie Update-WrFormView) : image flux ecrite telle quelle : gw ne
# verifie aucune piste, la deuxieme ligne et l infobulle le disent ; toute autre image, ou flux avec un format : comme avant ;
# ligne entiere dans la carte. Suivi de l ecriture : la verification sans objet garde son texte jusqu a la fin
$x7Bad = @(); $x7Info = @(); $sb7 = New-Object System.Text.StringBuilder
foreach ($n in 'Test-RawFluxWrite', 'Test-FluxImage') { [void]$sb7.AppendLine($all[$n].Extent.Text) }
foreach ($fd in $a522.FindAll({ param($x) $x -is $tFn }, $false)) { if (@('New-WrLabel', 'New-WrCard') -contains $fd.Name) { [void]$sb7.AppendLine($fd.Extent.Text) } }
$n7 = 0; foreach ($p7 in '$script:WrFontHead = ', '$script:WrFontCard = ', '$script:WrFontSmall = ', '$script:WrBorder = ', '$cardWrFast = ', '$cardWrSlow = ', '$tip.SetToolTip($cardWrFast,') {
    foreach ($st in $a522.EndBlock.Statements) { if ($st.Extent.Text.StartsWith($p7)) { [void]$sb7.AppendLine($st.Extent.Text); $n7++ } } }
if ($n7 -ne 7) { $x7Bad += "instructions de 522 : $n7 sur 7" }
$gen7 = Join-Path $here 'gen-carte-rapide.ps1'; [System.IO.File]::WriteAllText($gen7, $sb7.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$script:Theme.Accent2 = [System.Drawing.Color]::Navy
$tR7 = @{ fr = @('Chaque piste vérifiée par gw', 'Aucune piste vérifiée par gw (image flux)', "Les deux têtes ensemble, vérification de gw. La plus courte ; la qualité de lecture n'est pas mesurée.", "Les deux têtes ensemble. La plus courte ; gw ne vérifie pas une image flux et la qualité de lecture n'est pas mesurée.", 'Écriture tête par tête')
          en = @('Each track verified by gw', 'No track verified by gw (flux image)', 'Both heads together, gw verification. The shortest; the read quality is not measured.', 'Both heads together. The shortest; gw does not verify a flux image and the read quality is not measured.', 'Head by head write') }
$f7 = $txtWFile.Text; $m7 = $cmbWFmt.Text
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg; . $gen7; $script:WrCards = @($cardWrFast, $cardWrSlow)
    $sl7 = @($cardWrSlow.Controls | Where-Object { $_.Top -eq 82 })[0].Text
    foreach ($c in @(@('x.adf', 'amiga.amigados', 0), @('x.scp', '(auto)', 1), @('x.ipf', '', 0), @('x.SCP', '', 1), @('x.scp', 'amiga.amigados', 0), @('x.raw', '(auto)', 1), @('x.a2r', '', 1), @('', '', 0))) {
        $txtWFile.Text = $c[0]; $cmbWFmt.Text = $c[1]; Update-WrFormView
        $l = @($cardWrFast.Controls | Where-Object { $_.Top -eq 82 })[0]; $k = [int]$c[2]
        if ($l.Text -cne ('•  ' + $tR7[$lg][$k]) -or $tip.GetToolTip($cardWrFast) -cne $tR7[$lg][2 + $k]) { $x7Bad += "$lg $($c[0]) $($c[1]) : « $($l.Text) », « $($tip.GetToolTip($cardWrFast)) »" }
        if ($l.PreferredWidth -gt $l.Width) { $x7Bad += "$lg : ligne coupee, $($l.PreferredWidth) px pour $($l.Width)" }
        if (@($cardWrSlow.Controls | Where-Object { $_.Top -eq 82 })[0].Text -cne $sl7) { $x7Bad += "$lg : carte « Soignee » changee" }
        if ($k) { $x7Info += "$lg $($l.PreferredWidth) px pour $($l.Width)" }
    }
}
# X7b (12.15) : carte « Rapide » non choisie, format garde par une autre facon : la carte dit ce qu elle dira une fois choisie (vraies
# Set-WrMode et Set-WritePreset, qui posent le format du prereglage). Temoins : facon choisie, format de l onglet ; ADF et IPF : verifiees
$x7b = @(); $s7 = @{ Sel = $script:WrSel; Mode = $script:WrMode; Keep = $script:WrTabKeep; Src = $script:PresetSource }
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg; . $gen7; $script:WrCards = @($cardWrFast, $cardWrSlow); $l = @($cardWrFast.Controls | Where-Object { $_.Top -eq 82 })[0]
    foreach ($md in 'custom', 'slow', 'fast') {
        foreach ($c in @(@('y.scp', 'amiga.amigados', 1), @('y.raw', 'amiga.amigados', 1), @('y.scp', '(auto)', 1), @('y.adf', 'amiga.amigados', 0), @('y.ipf', '(auto)', 0))) {
            $script:WrTabKeep = $null; $script:WrSel = @{ Path = $c[0]; Source = $c[0]; IsImage = $true }; $script:WrMode = $md
            $txtWFile.Text = $c[0]; $script:PresetSource = $c[0]; $cmbWFmt.Text = $c[1]; $id = "$lg $md $($c[0]) $($c[1])"
            if ($cmbWFmt.Text -cne $c[1]) { $x7b += "$id : format non pose"; continue }
            $k = $(if ($md -ceq 'fast' -and $c[1] -cne '(auto)') { 0 } else { [int]$c[2] })
            Update-WrFormView
            if ($l.Text -cne ('•  ' + $tR7[$lg][$k]) -or $tip.GetToolTip($cardWrFast) -cne $tR7[$lg][2 + $k]) { $x7b += "$id : « $($l.Text) », « $($tip.GetToolTip($cardWrFast)) »" }
            if ($cmbWFmt.Text -cne $c[1]) { $x7b += "$id : format de l onglet change en $($cmbWFmt.Text)" }
            Set-WrMode 'fast' -NoRefresh; Update-WrFormView
            if ($l.Text -cne ('•  ' + $tR7[$lg][[int]$c[2]])) { $x7b += "$id, carte choisie : « $($l.Text) »" }
        }
    }
}
$script:WrSel = $s7.Sel; $script:WrMode = $s7.Mode; $script:WrTabKeep = $s7.Keep; $script:PresetSource = $s7.Src
Chk 'X7b' ($x7b.Count -eq 0) "carte « Rapide » non choisie : verification dite d apres le format de son prereglage, comme une fois choisie, francais et anglais ; ecarts : $(if ($x7b.Count) { $x7b -join ' // ' } else { 'aucun' })"
$script:Lang = 'fr'; $txtWFile.Text = $f7; $cmbWFmt.Text = $m7; $script:WrCards = @()
$script:WrPlanLabels = $null; $r7 = @{ Steps = @(New-WrSteps @{ Refuse = ''; Segs = @(@{ T = 'écriture des deux têtes ensemble'; K = 'heads' }, @{ T = 'contrôle complet non demandé'; K = 'check'; Skip = $true }, @{ T = 'sans vérification gw (image flux écrite telle quelle)'; K = 'verify'; Skip = $true; Tie = 'heads' }) } 'fast'); Reach = -1; VerT = '' }
foreach ($e in 'avant', 'ecriture', 'fin') {
    if ($e -ceq 'ecriture') { $script:WriteProg = @{ Seg = 'write' }; $script:GwProc = $fakeGw; $script:GwLastArgs = @('write', '--drive=A') } elseif ($e -ceq 'fin') { $r7.Reach = 9 }
    Update-WrSteps $r7; $v7 = Get-WrStepView (@($r7.Steps | Where-Object { [string]$_.K -ceq 'verify' })[0])
    if ($v7.Text -cne '–  Sans vérification gw (image flux écrite telle quelle).' -or $v7.Bold) { $x7Bad += "suivi, $e : « $($v7.Text) »" }
}
$script:WriteProg = $null; $script:GwProc = $null; $script:GwLastArgs = @()
Chk 'X7' ($x7Bad.Count -eq 0) "carte « Rapide » d une image flux : aucune piste verifiee par gw, francais et anglais ($(@($x7Info | Select-Object -Unique) -join ' ; ')) ; autres images : comme avant ; suivi de l ecriture : verification sans objet ; ecarts : $(if ($x7Bad.Count) { $x7Bad -join ' // ' } else { 'aucun' })"
$tabWr = $tabW3; $script:WrView = $view0; $script:WrPlanLabels = $null; $script:WrPlanShown = 0; $script:WrRun = $null

# X4 (12.15 rc3) : ecran de fin, vraie Show-WrResultView sur les controles de 522 (jamais affiches) : texte du bandeau entier
# (titre long et raison du non-emploi de la table), cases, carte, conseil et boutons sous lui ; texte court : places d avant
$x4Bad = @(); $genR = Join-Path $here 'gen-ecran-fin.ps1'
$st4 = @($a522.EndBlock.Statements | ForEach-Object { $_.Extent.Text } | Where-Object { ($_ -match '^function New-Wr(Box|Label)' -or $_ -match '^\$script:WrFont' -or $_ -match '^\$(pnlWrBanner|lblWrRes\w+|pnlWrMap|lblWrMap|pnlWrAdvice|lblWrAdvice|btnWr(Primary|Detail|Export|Lib)|lblWrFoot)\b' -or $_ -match 'WrTiles (=|\+=)') -and $_ -notmatch '^\$\w+\.Add_|^\$tip' })
[System.IO.File]::WriteAllText($genR, ((@([string]$all['Show-WrResultView'].Extent.Text, [string]$all['Get-WrLineWidth'].Extent.Text) + $st4) -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
function Set-Btn($b, [string]$g = '', [string]$s = '') { }
$th4 = $script:Theme; $script:Theme = $th4.Clone(); $script:Theme.Accent2 = [System.Drawing.Color]::Blue
$tabF = New-Object System.Windows.Forms.TabPage; $tabF.Width = 900; $tabWr4 = $tabWr; $tabWr = $tabF; $tabF.Font = New-Object System.Drawing.Font('Segoe UI', 9.75); . $genR; Remove-Item -LiteralPath $genR -Force
$tabF.Controls.AddRange([System.Windows.Forms.Control[]](@($pnlWrBanner) + @($script:WrTiles) + @($pnlWrMap, $pnlWrAdvice, $btnWrPrimary, $btnWrDetail, $btnWrExport, $btnWrLib, $lblWrFoot)))
$x4H = @()
foreach ($lg in 'fr', 'en', 'court') {
    $script:Lang = $(if ($lg -eq 'en') { 'en' } else { 'fr' })
    $tx = "« Essai », écrit par le lecteur A pour le lecteur 0. Contrôle : 160/160."
    if ($lg -ne 'court') { $tx = "« $('Titre très long de disquette ' * 3)», écrit par le lecteur $nA pour le lecteur $nB. " + ((T 'Table par motif non employée : {0}.') -f ((T "cette écriture ne permettra pas de l'apprendre, son facteur n'ayant pas été mesuré sur la disquette : il faudra une écriture dont « Mesurer la disquette avant l'écriture lente » aura déterminé ce facteur sur l'image à écrire, puis une mesure de la disquette par le lecteur {0}") -f $nB)) }
    foreach ($map in $null, @{ '0.0' = 'ok' }) {
        Show-WrResultView @{ Kind = 'ok'; Title = 'Titre'; Text = $tx; Tiles = @(); Map = $map; Advice = $(if ($lg -eq 'court') { 'Conseil.' } else { ((T 'La disquette est prête. Le détail de chaque piste est dans « Qualité & alignement ».') + "`n") + ("Conseil de fin d'écriture, sur plus d'une ligne pour le lecteur cible. " * 6 + "`n") * 2 }); Primary = @{ Text = 'Suivant'; Act = 'next' } }
        $need = $lblWrResText.GetPreferredSize((New-Object System.Drawing.Size($lblWrResText.Width, 0))).Height; $id = "$lg $(if ($map) { 'carte' } else { 'sans carte' })"
        if ($lblWrResText.Height -lt $need -or $lblWrResText.Bottom -gt $pnlWrBanner.Height) { $x4Bad += "$id : texte coupe ($($lblWrResText.Height) px pour $need, bandeau $($pnlWrBanner.Height))" }
        $na = $lblWrAdvice.GetPreferredSize((New-Object System.Drawing.Size($lblWrAdvice.Width, 0))).Height; if ($lblWrAdvice.Height -lt $na -or $lblWrAdvice.Bottom -gt $pnlWrAdvice.Height -or ($lg -ne 'court' -and $na -le 64)) { $x4Bad += "$id : conseil coupe ($($lblWrAdvice.Height) px pour $na)" }
        $y = $pnlWrBanner.Bottom + 10; foreach ($p in $script:WrTiles) { if ($p.Top -ne $y) { $x4Bad += "$id : case a $($p.Top) px pour $y" } }
        $y = $script:WrTiles[0].Bottom + 10; if ($map) { if ($pnlWrMap.Top -ne $y) { $x4Bad += "$id : carte" }; $y = $pnlWrMap.Bottom + 10 }
        if ($pnlWrAdvice.Top -ne $y -or $btnWrPrimary.Top -ne $pnlWrAdvice.Bottom + 12 -or $lblWrFoot.Top -ne $btnWrPrimary.Bottom + 8) { $x4Bad += "$id : conseil ou boutons" }
    }
    $x4H += "$lg $($pnlWrBanner.Height) px"
    if (($lg -ne 'court') -ne ($pnlWrBanner.Height -gt 88) -or ($lg -eq 'court' -and $script:WrTiles[0].Top -ne 106)) { $x4Bad += "$lg : bandeau de $($pnlWrBanner.Height) px" }
}
# X9 (12.16) : titre « Carte des pistes » (vrai libelle de 522) au-dessus de la premiere rangee de la carte, dont le haut est
# lu dans Invoke-WrMapPaint (147) ; hauteur du libelle verifiee seulement avec la police voulue. Ici, avant X8, qui libere les controles
$x9 = @(); $x9i = @(); $m9 = [regex]::Match([string]$all['Invoke-WrMapPaint'].Extent.Text, '\$y = (\d+) \+ \d+ \* \$h'); $font9 = ([string]$lblWrMap.Font.Name -ceq 'Segoe UI Semibold')
if (-not $m9.Success) { $x9 += 'haut de la premiere rangee introuvable' } else {
    foreach ($lg in 'fr', 'en') {
        $script:Lang = $lg; $lblWrMap.Text = (T 'Carte des pistes'); $b9 = $lblWrMap.Top + $lblWrMap.PreferredHeight
        $x9i += "$lg « $($lblWrMap.Text) » de $($lblWrMap.Top) a $b9 px"
        if ($lblWrMap.PreferredHeight -lt 10) { $x9 += "$lg : hauteur du libelle non mesuree" }
        if ($lblWrMap.Top -ne 6) { $x9 += "$lg : libelle a $($lblWrMap.Top) px" }
        if ($font9 -and $b9 -gt [int]$m9.Groups[1].Value) { $x9 += "$lg : bas du libelle a $b9 px pour une rangee a $($m9.Groups[1].Value)" }
    }
    $script:Lang = 'fr'
}
Chk 'X9' ($x9.Count -eq 0) "titre de la carte des pistes au-dessus de la premiere rangee ($($x9i -join ' ; ')) ; hauteur $(if ($font9) { 'verifiee' } else { 'non verifiee (police voulue absente)' }) ; ecarts : $(if ($x9.Count) { $x9 -join ' ; ' } else { 'aucun' })"
# X5 (etape 12j) : conseil de six textes dans une page etroite puis large : dans la partie visible, entier en hauteur, sans plafond
$x5 = @(); $x5H = @(); $x6 = @(); $fB6 = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold)
$ad5 = @("Avant de rendre le lecteur {0}, mesurez cette disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle peut faire apprendre la table par motif, qu'emploieront les écritures « Soignée » suivantes pour ce lecteur.") + @(1..5 | ForEach-Object { "Table par motif {0} → {1} ({2}) : l'écriture du {3} (« {4} ») n'est plus gardée en mémoire ({5} au plus par couple de lecteurs), sa disquette ne peut plus la faire apprendre." })
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg; $a5 = @($ad5 | ForEach-Object { (T $_) -f $nA, $nB, 'Long track', '20/12/2026 10:00', 'essai.ipf', '4' }) -join "`n"
    foreach ($w in 780, 900, 700, 1200) {
        $tabF.Width = $w
        # Etape 12o (X6) : cases, carte, boutons et note de bas de page a la meme largeur que le bandeau, sans chevauchement ; places
        # et tailles de 522 des que la page a la place ; retour a la taille par defaut compris (900 apres 780, 1200 apres 700)
        foreach ($p6 in 'RÉESSAYER, AUTRE DISQUETTE', 'ÉCRIRE UNE AUTRE DISQUETTE', 'RÉÉCRIRE LA DISQUETTE') {
            Show-WrResultView @{ Kind = 'ok'; Title = 'Titre'; Text = 'Texte.'; Tiles = @(); Map = @{ '0.0' = 'ok' }; Advice = 'Conseil.'; Primary = @{ Text = (T $p6); Act = 'again' } }
            $rt = $pnlWrBanner.Right; $q6 = @($script:WrTiles | ForEach-Object { "$($_.Left)-$($_.Right)" }) -join ' '; $o6 = @($btnWrPrimary, $btnWrDetail, $btnWrExport, $btnWrLib | ForEach-Object { "$($_.Left)-$($_.Right)" }) -join ' '
            $btnWrPrimary.Font = $fB6; $nb6 = [System.Windows.Forms.TextRenderer]::MeasureText($btnWrPrimary.Text, $fB6).Width + 12
            $bad6 = ($pnlWrMap.Right -ne $rt -or $script:WrTiles[3].Right -ne $rt -or $lblWrFoot.Right -ne $rt) -or ($w -lt 900 -and $lblWrFoot.Height -lt $lblWrFoot.GetPreferredSize((New-Object System.Drawing.Size($lblWrFoot.Width, 0))).Height)
            for ($i = 1; $i -lt 4; $i++) { if ($script:WrTiles[$i].Left -ne $script:WrTiles[$i - 1].Right + 8) { $bad6 = $true } }
            if ($btnWrDetail.Left -ne $btnWrPrimary.Right + 10 -or $btnWrExport.Left -ne $btnWrDetail.Right + 10 -or $btnWrLib.Left -lt $btnWrExport.Right + 10) { $bad6 = $true }
            if ($w -ge 780 -and ($btnWrLib.Right -ne $rt -or $btnWrPrimary.Width -lt $nb6)) { $bad6 = $true }
            if ($w -ge 900 -and ($q6 -cne '12-209 217-414 422-619 627-824' -or $o6 -cne '12-272 282-442 452-632 664-824' -or $pnlWrMap.Bounds.ToString() -cne '{X=12,Y=188,Width=812,Height=124}' -or $lblWrFoot.Width -ne 812 -or $lblWrFoot.Height -ne 20)) { $bad6 = $true }
            if ($bad6) { $x6 += "$lg $w « $($btnWrPrimary.Text) » ($nb6 px) : cases $q6, boutons $o6, carte $($pnlWrMap.Bounds), note $($lblWrFoot.Bounds), droite $rt" }
        }
        # Etape 12n : bandeau et son texte (raison du non-emploi de la table) dans la partie visible, texte entier ; 812 et 712 px,
        # comme avant, des que la page a la place
        $vis = $w - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
        foreach ($t5 in 'Texte.', $a5) {
            Show-WrResultView @{ Kind = 'ok'; Title = 'Titre'; Text = $t5; Tiles = @(); Map = $null; Advice = $a5; Primary = @{ Text = 'Suivant'; Act = 'next' } }
            $nb = $lblWrResText.GetPreferredSize((New-Object System.Drawing.Size($lblWrResText.Width, 0))).Height
            if ($pnlWrBanner.Right -gt $vis -or $lblWrResText.Right -gt $pnlWrBanner.Width - 12 -or $lblWrResText.Height -lt $nb -or $lblWrResText.Bottom -gt $pnlWrBanner.Height -or $script:WrTiles[0].Top -ne $pnlWrBanner.Bottom + 10 -or ($w -ge 900 -and ($pnlWrBanner.Width -ne 812 -or $lblWrResText.Width -ne 712)) -or ($w -eq 900 -and $t5.Length -lt 10 -and $pnlWrBanner.Height -ne 88)) { $x5 += "$lg $w : bandeau $($pnlWrBanner.Bounds) pour $vis px, texte $($lblWrResText.Bounds), voulu $nb" }
        }
        Show-WrResultView @{ Kind = 'ok'; Title = 'Titre'; Text = 'Texte.'; Tiles = @(); Map = $null; Advice = $a5; Primary = @{ Text = 'Suivant'; Act = 'next' } }
        $vis = $w - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth; $na = $lblWrAdvice.GetPreferredSize((New-Object System.Drawing.Size($lblWrAdvice.Width, 0))).Height; $x5H += "$lg $w : $($lblWrAdvice.Width) x $($lblWrAdvice.Height)"
        if ($pnlWrAdvice.Right -gt $vis -or $lblWrAdvice.Right -gt $pnlWrAdvice.Width -or $lblWrAdvice.Height -lt $na -or $lblWrAdvice.Bottom -gt $pnlWrAdvice.Height -or $lblWrAdvice.Width -gt 788 -or $btnWrPrimary.Top -ne $pnlWrAdvice.Bottom + 12) { $x5 += "$lg $w : cadre $($pnlWrAdvice.Bounds) pour $vis px, libelle $($lblWrAdvice.Bounds), voulu $na" }
    }
}
if (@($x5H | Where-Object { [int]($_ -replace '^.* x ', '') -gt 200 }).Count -eq 0) { $x5 += 'aucun conseil au-dela de l ancien plafond' }
if (-not [System.IO.File]::ReadAllText((Join-Path $mods '522-ui-page-ecrire.ps1')).Contains("elseif ([string]`$script:WrView -eq 'result' -and `$script:WrResult -and `$lblWrAdvice.Width -ne (Get-WrLineWidth 788)) { Show-WrResultView `$script:WrResult }")) { $x5 += 'taille changee' }
$tabWr = $tabWr4
# X8 (etape 12u) : vrais controles de 522 (toutes ses instructions sauf la creation de la page), vraies fonctions de 147, vrai
# gestionnaire de la taille ; pages de 852 (taille par defaut), 836, 800 et 783 px (taille minimale), francais et anglais, choix et suivi
$x8 = New-Object System.Collections.Generic.List[string]; $x8i = New-Object System.Collections.Generic.List[string]
$gen8 = Join-Path $here 'gen-page-etroite.ps1'; $sb8 = New-Object System.Text.StringBuilder
foreach ($n in 'Get-WrLineWidth', 'Set-WrLineSize', 'Set-WrFormWidth', 'Set-WrCardDur', 'Set-WrPlanLayout', 'Update-WrFormView', 'Update-WrRunView') { if ($all.ContainsKey($n)) { [void]$sb8.AppendLine($all[$n].Extent.Text) } }
foreach ($st in $a522.EndBlock.Statements) { $t8 = $st.Extent.Text; if ($t8 -notmatch '^\$tabWr(\s*=|\.AutoScroll)' -and $t8 -notmatch '^\$script:(WrMode|WrSel|WrView|WrNote|WrTab\w+|WPlanHold|WProfileKey)\b') { [void]$sb8.AppendLine($t8) } }
[System.IO.File]::WriteAllText($gen8, $sb8.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$sv8 = @{}; foreach ($n in 'WrCards', 'WrPlanLabels', 'WrStepLabels', 'WrPlanShown', 'WrTiles', 'WrOptBtn', 'WrRun', 'WrView', 'WrNote', 'WrFormCtl', 'WrChoiceCtl', 'WrRunCtl', 'WrResCtl', 'PePlan', 'Theme') { $sv8[$n] = Get-Variable -Scope Script -Name $n -ValueOnly -ErrorAction SilentlyContinue }
foreach ($n in 'Get-WrModeMinutes', 'Test-WrModeMeasure', 'Update-WrFormView', 'Update-WrRunView') { $sv8["f:$n"] = (Get-Item "function:$n").ScriptBlock }
if (-not $script:Theme.Accent2) { $script:Theme.Accent2 = [System.Drawing.Color]::Navy }
function Get-WrModeMinutes([string]$m) { return $script:PeMin }; function Test-WrModeMeasure { return $true }
$pbWCal8 = $pbWCal; if (-not $pbWCal) { $pbWCal = New-Object System.Windows.Forms.ProgressBar }
function Get-Pe8([switch]$All) {
    # Places des controles que la largeur de la page peut changer : position, et taille de ceux qui ne suivent pas leur texte
    $r = New-Object System.Collections.Generic.List[string]
    foreach ($c in @($pnlWr1) + @($pnlWr1.Controls) + @($script:WrCards) + @($script:WrCards | ForEach-Object { $_.Controls })) { $r.Add("$($c.Left),$($c.Top)$(if (-not $c.AutoSize -or $c -isnot [System.Windows.Forms.Label]) { ",$($c.Width)$(if ($c -isnot [System.Windows.Forms.ComboBox]) { "x$($c.Height)" })" })") }   # hauteur d une liste : celle de sa police
    foreach ($c in $pnlWr3, $pnlWrRun, $pbWrRun, $lblWrRunText) { $r.Add("$($c.Left),$($c.Width)") }
    return ($r -join ' ')
}
function Test-Pe8([string]$id, [int]$vis, $box, [string[]]$skip) {
    # Rien au-dela du bord droit du cadre (ou de la page), aucun controle sur un autre
    $cs = @($box.Controls | Where-Object { $_.Text -or $_ -isnot [System.Windows.Forms.Label] })
    for ($i = 0; $i -lt $cs.Count; $i++) {
        if ($cs[$i].Right -gt $box.Width) { $x8.Add("$id : « $($cs[$i].Text) » $($cs[$i].GetType().Name) finit a $($cs[$i].Right) px pour $($box.Width)") }
        for ($j = $i + 1; $j -lt $cs.Count; $j++) { if ($cs[$i].Bounds.IntersectsWith($cs[$j].Bounds)) { $x8.Add("$id : « $($cs[$i].Text) » sur « $($cs[$j].Text) »") } }
    }
    if ($box.Right -gt $vis) { $x8.Add("$id : cadre $($box.Name) finit a $($box.Right) px pour $vis") }
}
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg; $script:PeMin = 999; $script:WrNote = ''; $script:WrRun = $null; $script:WrView = 'form'
    $tabWr = New-Object System.Windows.Forms.TabPage; $tabWr.Font = New-Object System.Drawing.Font('Segoe UI', 9.75); $tabWr.AutoScroll = $true; . $gen8
    $p522 = Get-Pe8; $script:PePlan = @{ Refuse = ''; Segs = @(@{ T = 'effacement'; K = 'erase' }, @{ T = 'tête 0 puis tête 1'; K = 'heads' }) }
    foreach ($c in @($script:WrResCtl) + @($script:WrRunCtl)) { $c.Visible = $false }
    foreach ($w in 852, 836, 800, 783, 852) {
        $vis = $w - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth; $id = "$lg $w"
        # Page a sa nouvelle taille, sans autre appel : le gestionnaire de 522 replace tout ; la vue est ensuite refaite
        $tabWr.Size = New-Object System.Drawing.Size($w, 480); $bf = Get-Pe8; $bd = @($script:WrCards | ForEach-Object { $_.Tag.Dur.Text }) -join '|'; Update-WrFormView; $tabWr.PerformLayout()
        if ($script:WrPlanShown -and $x8i.Count -and ($bf -cne (Get-Pe8) -or ($bd -cne '||' -and $bd -cne (@($script:WrCards | ForEach-Object { $_.Tag.Dur.Text }) -join '|')))) { $x8.Add("$id : page redimensionnee, places ou durees differentes de celles de la vue refaite") }
        Test-Pe8 $id $vis $pnlWr1; Test-Pe8 $id $vis $pnlWr3; if ($lblWrLine.Width -lt 436) { $x8.Add("$id : ligne de la calibration de $($lblWrLine.Width) px pour 436") }
        for ($i = 0; $i -lt 3; $i++) {
            $cd = $script:WrCards[$i]; Test-Pe8 $id $vis $cd
            if ($i -and $cd.Left -lt $script:WrCards[$i - 1].Right + 4) { $x8.Add("$id : cartes $i et $($i + 1) trop proches") }
            foreach ($l in @($cd.Controls | Where-Object { $_ -is [System.Windows.Forms.Label] -and -not $_.AutoSize -and $_.Top -ge 60 })) { if ($l.PreferredWidth -gt $l.Width) { $x8.Add("$id : « $($l.Text) » coupee, $($l.PreferredWidth) px pour $($l.Width)") } }
            if ($cd.Tag.Dur.Right -gt $cd.Width - 2) { $x8.Add("$id : duree « $($cd.Tag.Dur.Text) » finit a $($cd.Tag.Dur.Right) px pour $($cd.Width)") }
        }
        if ($w -ge 852 -and ($cardWrSlow.Tag.Dur.Text -cne ((T 'Environ {0} min (mesure comprise)') -f '999') -or (Get-Pe8) -cne $p522)) { $x8.Add("$id : places de 522 changees : $(Get-Pe8) pour $p522") }
        if ($tabWr.HorizontalScroll.Visible) { $x8.Add("$id : barre de defilement horizontale (choix)") }
        # Image flux : la deuxieme ligne la plus longue de « Rapide » ; marge de la duree la plus courte : forme entiere
        $lv = $cardWrFast.Tag.Ver; $tv = $lv.Text; $lv.Text = '•  ' + (T 'Aucune piste vérifiée par gw (image flux)'); if ($lv.PreferredWidth -gt $lv.Width) { $x8.Add("$id : « $($lv.Text) » coupee, $($lv.PreferredWidth) px pour $($lv.Width)") }; $lv.Text = $tv
        $x8i.Add("$id : cadre $($pnlWr1.Width), carte $($cardWrSlow.Width), « $($cardWrSlow.Tag.Dur.Text) »")
        # Suivi de l ecriture, page redimensionnee pendant l ecriture comprise
        $script:WrView = 'run'; foreach ($c in @($script:WrChoiceCtl)) { $c.Visible = $false }; foreach ($c in @($script:WrRunCtl)) { $c.Visible = $true }
        $script:WrRun = @{ Start = (Get-Date); Text0 = ''; Steps = @(@{ K = 'erase'; T = 'Effacement.'; Ink = 'text'; State = 'run' }, @{ K = 'heads'; T = 'Tête 0 puis tête 1.'; Ink = 'text'; State = 'todo' }) }
        $tabWr.Size = New-Object System.Drawing.Size(1000, 480); $tabWr.Size = New-Object System.Drawing.Size($w, 480); $tabWr.PerformLayout(); $rw = $pnlWrRun.Width; Update-WrRunView
        if ($rw -ne $pnlWrRun.Width) { $x8.Add("$id : suivi non replace a la nouvelle taille ($rw px pour $($pnlWrRun.Width))") }
        Test-Pe8 "$id suivi" $vis $pnlWrRun; if ($tabWr.HorizontalScroll.Visible) { $x8.Add("$id : barre de defilement horizontale (suivi)") }
        if ($w -ge 852 -and (Get-Pe8) -cne $p522) { $x8.Add("$id : suivi, places de 522 changees") }
        $script:WrView = 'form'; $script:WrRun = $null; foreach ($c in @($script:WrRunCtl)) { $c.Visible = $false }; foreach ($c in @($script:WrChoiceCtl)) { $c.Visible = $true }
    }
    # Duree courte : forme entiere aussi dans la carte etroite quand elle y tient
    $script:PeMin = 5; $tabWr.Size = New-Object System.Drawing.Size(783, 480); Update-WrFormView; if ($cardWrSlow.Tag.Dur.Text -cne ((T 'Environ {0} min (mesure comprise)') -f '5')) { $x8.Add("$lg : « $($cardWrSlow.Tag.Dur.Text) » pour 5 min") }
    # Page defilee vers la droite (plus etroite que la fenetre minimale) : cartes toujours alignees sur le cadre de la section 1
    $tabWr.Size = New-Object System.Drawing.Size(400, 480); $tabWr.PerformLayout(); $tabWr.AutoScrollPosition = New-Object System.Drawing.Point(30, 0); $tabWr.Size = New-Object System.Drawing.Size(470, 480)
    if ($cardWrFast.Left -ne $pnlWr1.Left -or $cardWrSlow.Left -le $cardWrFast.Right) { $x8.Add("$lg : page defilee, cartes a $($cardWrFast.Left) px pour $($pnlWr1.Left)") }
    $tabWr.Dispose()
}
Remove-Item -LiteralPath $gen8 -Force; $script:Lang = 'fr'; $tabWr = $tabWr4; $pbWCal = $pbWCal8
foreach ($n in @($sv8.Keys)) { if ($n.StartsWith('f:')) { Set-Item "function:$($n.Substring(2))" $sv8[$n] } else { Set-Variable -Scope Script -Name $n -Value $sv8[$n] } }
Chk 'X8' ($x8.Count -eq 0) "page « Ecrire » dans une fenetre etroite, choix et suivi : $($x8i -join ' ; ') ; ecarts : $(if ($x8.Count) { "$($x8.Count) : $(($x8 | Select-Object -First 12) -join ' // ')" } else { 'aucun' })"
Chk 'X6' ($x6.Count -eq 0) "cases, carte, boutons et note de l ecran de fin : dans la largeur du bandeau, a quatre largeurs de page, deux langues ; places de 522 des 812 px ; ecarts : $(if ($x6.Count) { ($x6 | Select-Object -First 4) -join ' ; ' } else { 'aucun' })"
Chk 'X5' ($x5.Count -eq 0) "bandeau et conseil de l ecran de fin, six textes : largeur bornee a la partie visible, hauteur du texte ($($x5H -join ' ; ')) ; ecarts : $(if ($x5.Count) { $x5 -join ' ; ' } else { 'aucun' })"
$script:Lang = 'fr'; $script:WrTiles = $null; $script:Theme = $th4
Chk 'X4' ($x4Bad.Count -eq 0) "ecran de fin : texte long entier, suite descendue ; texte court : bandeau de 88 px et cases a 106 px, comme avant ($($x4H -join ', ')) ; ecarts : $(if ($x4Bad.Count) { $x4Bad -join ' ; ' } else { 'aucun' })"

# =====================================================================================================================
'--- E : export du rapport (rc10)'
function Export-AlignTable([string]$p) { $script:PeCalls.Add("tableau:$([System.IO.Path]::GetFileName($p))"); [System.IO.File]::WriteAllText($p, 'x'); return 3 }
function Export-LogFile([string]$p) { $script:PeCalls.Add("journal:$([System.IO.Path]::GetFileName($p)):$($script:PeLog.Count)"); [System.IO.File]::WriteAllText($p, 'x') }
$lvAl = New-Object System.Windows.Forms.ListView; [void]$lvAl.Items.Add('0.0')
$e1 = [ordered]@{}
$script:WrResult = @{ Map = @{ '0.0' = 'ok' } }; $script:PeCalls.Clear(); $script:PeLog.Clear()
$pE = Join-Path $here 'gw-log-20261130-101500.txt'
$rE = Export-WrReport $pE
$e1['journal et tableau, meme date et heure'] = ($rE.Log -ceq $pE -and $rE.Table -ceq (Join-Path $here 'gw-qualite-20261130-101500.csv') -and ($script:PeCalls -join ' | ') -ceq 'tableau:gw-qualite-20261130-101500.csv | journal:gw-log-20261130-101500.txt:0')
$e1['ligne de journal apres le journal exporte, et une seule'] = ($script:PeLog.Count -eq 1 -and $script:PeLog[0] -ceq "Rapport : journal enregistré dans $pE ; tableau des pistes dans $(Join-Path $here 'gw-qualite-20261130-101500.csv').")
$script:WrResult = @{ Map = $null }; $script:PeCalls.Clear(); $script:PeLog.Clear()
$pF = Join-Path $here 'rapport.txt'
$rF = Export-WrReport $pF
$e1['ecriture sans controle : journal seul, dit'] = ($rF.Log -ceq $pF -and $rF.Table -ceq '' -and ($script:PeCalls -join ' | ') -ceq 'journal:rapport.txt:0' -and $script:PeLog[0] -clike 'Rapport : journal enregistré dans *(aucun tableau de pistes pour cette écriture).')
$script:WrResult = @{ Map = @{ '0.0' = 'ok' } }; $script:PeCalls.Clear()
$rG2 = Export-WrReport $pF
$e1['autre nom : tableau « -pistes »'] = ($rG2.Table -ceq (Join-Path $here 'rapport-pistes.csv'))
foreach ($q in @($pE, $pF, (Join-Path $here 'gw-qualite-20261130-101500.csv'), (Join-Path $here 'rapport-pistes.csv'))) { if (Test-Path -LiteralPath $q) { Remove-Item -LiteralPath $q -Force } }
$script:WrResult = $null
$e1Bad = @($e1.Keys | Where-Object { -not $e1[$_] })
Chk 'E1' ($e1Bad.Count -eq 0) "export du rapport : $(@($e1.Keys) -join ' ; ') ; ecarts : $(if ($e1Bad.Count) { $e1Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
'--- S : cablage'
'--- rc12 : bouton « Arreter » de la page, zone des pages pendant l ecriture'
# A1 : Invoke-WrStop, bouton du bas reel dont le gestionnaire compte les clics, vraie Get-AppBusy : actif (commande gw en
# cours) : un clic, il reste actif ; inactif entre deux commandes d une operation en cours (sequence d etapes) : un clic,
# remis inactif ; inactif, rien en cours : aucun clic
$script:Restore = $null; $script:Cal = $null; $script:Rep = $null; $script:WriteWarm = $null; $script:Detect = $null
$script:GwProc = $null; $script:GwPortRetry = $null; $script:AlignLoop = $false
$script:Chain = [System.Collections.Generic.List[object]]::new()
$btnStop = New-Object System.Windows.Forms.Button
$script:StopClicks = 0
$btnStop.Add_Click({ $script:StopClicks++ })
$a1 = [ordered]@{}
$btnStop.Enabled = $true; Invoke-WrStop
$a1['commande gw en cours : un clic, bouton du bas actif'] = ($script:StopClicks -eq 1 -and $btnStop.Enabled)
$btnStop.Enabled = $false; $script:Chain.Add(@('read')); Invoke-WrStop
$a1['entre deux commandes, sequence en cours : un clic, bouton du bas remis inactif'] = ($script:StopClicks -eq 2 -and -not $btnStop.Enabled)
$script:Chain.Clear(); Invoke-WrStop
$a1['rien en cours : aucun clic'] = ($script:StopClicks -eq 2 -and -not $btnStop.Enabled)
$a1Bad = @($a1.Keys | Where-Object { -not $a1[$_] })
Chk 'A1' ($a1Bad.Count -eq 0) "bouton « Arreter » de la page (Invoke-WrStop) : $(@($a1.Keys) -join ' ; ') ; ecarts : $(if ($a1Bad.Count) { $a1Bad -join ', ' } else { 'aucun' })"
# A2 : vraies Set-Busy (110) et Get-AppBusy, Test-WrRunShown, Update-PagesEnabled, onglets reels : page « Ecrire »
# affichee pendant une ecriture lancee d elle : zone active pendant une commande gw ; autre page : inactive ; retour :
# active ; ecriture finie ou ecran de fin : inactive pendant une commande ; au repos : active
$btnCfgSave = New-Object System.Windows.Forms.Button; $btnCfgReset = New-Object System.Windows.Forms.Button
$tabX = New-Object System.Windows.Forms.TabPage
$tabs.TabPages.Add($tabX)
$script:WrView = 'run'; $script:WrRun = @{ Done = $false; Steps = @() }
$tabs.SelectedTab = $tabWr
$a2 = [ordered]@{}
Set-Busy $true
$a2['ecriture en cours affichee : active pendant la commande, bouton du bas actif'] = ($tabs.Enabled -and $btnStop.Enabled)
$tabs.SelectedTab = $tabX; Update-PagesEnabled
$a2['autre page : inactive'] = (-not $tabs.Enabled)
$tabs.SelectedTab = $tabWr; Update-PagesEnabled
$a2['retour a la page : active'] = [bool]$tabs.Enabled
$script:WrRun.Done = $true; Set-Busy $true
$a2['ecriture finie : inactive pendant une commande'] = (-not $tabs.Enabled)
$script:WrRun.Done = $false; $script:WrView = 'result'; Set-Busy $true
$a2['ecran de fin : inactive pendant une commande'] = (-not $tabs.Enabled)
Set-Busy $false
$a2['au repos : active, bouton du bas inactif'] = ($tabs.Enabled -and -not $btnStop.Enabled)
$a2Bad = @($a2.Keys | Where-Object { -not $a2[$_] })
Chk 'A2' ($a2Bad.Count -eq 0) "zone des pages pendant une commande gw (Set-Busy, Update-PagesEnabled) : $(@($a2.Keys) -join ' ; ') ; ecarts : $(if ($a2Bad.Count) { $a2Bad -join ', ' } else { 'aucun' })"
$script:WrView = 'form'; $script:WrRun = $null
# A3 (12.14) : vraie Test-AlignAssistShown (196), lue par Set-Busy et Update-PagesEnabled : page « Assistant d alignement »
# affichee pendant un de ses controles : zone active pendant une commande gw ; autre page : inactive ; retour : active ;
# controle fini : inactive pendant une commande ; au repos : active
$tabAlign = New-Object System.Windows.Forms.TabPage
$tabs.TabPages.Add($tabAlign)
$script:AlAssist = @{ Run = $true }
$tabs.SelectedTab = $tabAlign
$a3 = [ordered]@{}
Set-Busy $true
$a3['controle en cours affiche : active pendant la commande, bouton du bas actif'] = ($tabs.Enabled -and $btnStop.Enabled)
$tabs.SelectedTab = $tabX; Update-PagesEnabled
$a3['autre page : inactive'] = (-not $tabs.Enabled)
$tabs.SelectedTab = $tabAlign; Update-PagesEnabled
$a3['retour a la page : active'] = [bool]$tabs.Enabled
$script:AlAssist.Run = $false; Set-Busy $true
$a3['controle fini : inactive pendant une commande'] = (-not $tabs.Enabled)
$script:AlAssist = $null; Set-Busy $true
$a3['assistant jamais lance : inactive pendant une commande'] = (-not $tabs.Enabled)
Set-Busy $false
$a3['au repos : active, bouton du bas inactif'] = ($tabs.Enabled -and -not $btnStop.Enabled)
$a3Bad = @($a3.Keys | Where-Object { -not $a3[$_] })
Chk 'A3' ($a3Bad.Count -eq 0) "zone des pages pendant une commande gw, page « Assistant d alignement » (Test-AlignAssistShown) : $(@($a3.Keys) -join ' ; ') ; ecarts : $(if ($a3Bad.Count) { $a3Bad -join ', ' } else { 'aucun' })"
$tabs.SelectedTab = $tabWr

function Get-PeText([string]$n) { return [System.IO.File]::ReadAllText((Get-ChildItem -LiteralPath $mods -Filter "$n-*.ps1" | Select-Object -First 1).FullName, [System.Text.Encoding]::UTF8) }
$t510 = Get-PeText '510'; $t540 = Get-PeText '540'; $t600 = Get-PeText '600'; $t522 = Get-PeText '522'
$ccm = [string]$all['Complete-ContentMeasure'].Extent.Text
$s1 = [ordered]@{
    'bouton unique « Ecrire sur disquette »' = ($t510.Contains("`$btnLibSlow.Text = (T 'Écrire sur disquette')") -and $t510.Contains('$btnLibSlow.Add_Click({ Open-WritePage })') -and $t510.Contains('$btnLibFast.Visible = $false'))
    'mise en page : un bouton' = ([string]$all['Update-LibLayout'].Extent.Text).Contains('$btnLibSlow.SetBounds($px, $by, $pw, 34)') -and -not ([string]$all['Update-LibLayout'].Extent.Text).Contains('$btnLibFast.SetBounds')
    'rubrique Bibliotheque : page Ecrire apres la Bibliotheque' = ($t540.Contains('Lib = @($tabL, $tabWr, $tabW)') -and $t540.Contains('$script:AllTabs = @($tabH, $tabRs, $tabL, $tabWr, $tabW,') -and $t540.Contains('$script:NoviceTabs = @($tabH, $tabRs, $tabL, $tabWr, $tabW,'))
    'minuteur : apres la barre de l ecriture' = ($t600.IndexOf('if ($script:WrRun) { Update-WrRun }') -gt $t600.IndexOf('if ($script:WriteProg) { Update-WriteProgress }') -and $t600.IndexOf('if ($script:WriteProg) { Update-WriteProgress }') -gt 0)
    'ligne de l onglet : page a jour' = ([string]$all['Update-WritePlanUi'].Extent.Text).Contains('Update-WrFormView')
    'barre de l ecriture : issue gardee' = ([string]$all['Complete-WriteProgress'].Extent.Text).Contains('$script:WriteProgLast = @{')
    'page : bouton d ecriture, annuler, arreter' = ($t522.Contains('$btnWrGo.Add_Click({ Start-WrWrite })') -and $t522.Contains("`$btnWrCancel.Add_Click({ Show-NavPage 'Lib' -Entry })") -and $t522.Contains('$btnWrStop.Add_Click({ Invoke-WrStop })') -and $t522.Contains('$btnWrStop.TabStop = $false'))
    'export du rapport : la fonction elle-meme, aucun PerformClick dans la page (rc12 : celui du bouton Arreter dans Invoke-WrStop)' = ($t522.Contains('$btnWrExport.Add_Click({ [void](Export-WrReport) })') -and [regex]::Matches($t522, '\.PerformClick\(\)').Count -eq 0 -and -not $t522.Contains('btnAlExport'))
    'suivi : etats mis a jour au minuteur, lignes du plan au lancement' = (([string]$all['Update-WrRun'].Extent.Text).Contains('Update-WrSteps $r') -and ([string]$all['Start-WrWrite'].Extent.Text).Contains('Steps = @(New-WrSteps $p ([string]$script:WrMode)); Reach = -1'))
    'ecriture de la page : Start-LibWrite, sans surveillance' = ([string]$all['Start-WrWrite'].Extent.Text).Contains('Start-UnattendedWrite') -and ([string]$all['Start-WrWrite'].Extent.Text).Contains('Start-LibWrite ([string]$script:WrMode) $s')
    # rc11 : resume de la mesure sur l image pose avant la fin de la mesure, apres le facteur de chaque tete ; memes lignes
    # avant et pendant l ecriture (selection commune, huit etiquettes avant le lancement)
    'mesure sur l image : resume pour le suivi' = ($ccm.Contains('$script:ContentMeasureSum = @{ At = (Get-Date); Sum = @{ 0 = [string]$sum[0]; 1 = [string]$sum[1] }; Src = @{ 0 = [string]$src[0]; 1 = [string]$src[1] } }') -and
        $ccm.IndexOf('$script:ContentMeasureSum = @{') -lt $ccm.LastIndexOf('$script:Cal = $null') -and $ccm.IndexOf('$script:ContentMeasureSum = @{') -gt $ccm.LastIndexOf('$sum[$h] = '))
    'memes lignes avant et pendant l ecriture' = ([regex]::IsMatch($t522, 'WrPlanLabels = @\(\)\r?\nfor \(\$i = 0; \$i -lt 8; \$i\+\+\)') -and [regex]::IsMatch($t522, 'WrStepLabels = @\(\)\r?\nfor \(\$i = 0; \$i -lt 10; \$i\+\+\)') -and
        ([string]$all['Update-WrFormView'].Extent.Text).Contains('$lines = @(Select-WrLines @(Get-WrPlanLines $p ([string]$script:WrMode)) $script:WrPlanLabels.Count)') -and
        ([string]$all['New-WrSteps'].Extent.Text).Contains('foreach ($l in @(Select-WrLines @(Get-WrPlanLines $p $mode) ([math]::Min($nf, $ns))))'))
}
$s1Bad = @($s1.Keys | Where-Object { -not $s1[$_] })
Chk 'S1' ($s1Bad.Count -eq 0) "cablage : $(@($s1.Keys) -join ' ; ') ; ecarts : $(if ($s1Bad.Count) { $s1Bad -join ', ' } else { 'aucun' })"

foreach ($g in @($gen, $gen2)) { if (Test-Path -LiteralPath $g) { Remove-Item -LiteralPath $g -Force } }
$nk = if ($script:Fail) { ' ; NON CONFORMES : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-page-ecrire : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
