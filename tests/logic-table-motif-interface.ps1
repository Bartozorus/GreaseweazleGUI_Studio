param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3, etape 12, lot 4 : table par motif, ce que l interface dit avant l ecriture, et la ligne « Table apprise ».
#  T1  reglage absent : « Ce qui va se passer » (segments de Get-WritePlan, lignes de la page « Ecrire »), verification et
#      durees des cartes, mot pour mot ceux du commit 4db9e1e ($tiRef, releves sur son code : -Wt <copie de ce commit>).
#      Ces textes ne se modifient pas pour faire passer un lot. 12.15 rc3, etape 12g (decision justifiee ici) : a partir de 8
#      passes, la moitie des effacements est simple (Get-ErasePassSplit, 150) et le segment « erase » dit ce partage : il change
#      dans dix textes ; P04, qui a une piste difficile, a en plus le segment « harderase » (Get-HardErasePlan, 150). Rien d autre.
#  T2  les 25 cas de la grille de logic-table-motif-ecriture : reglage decoche, coche sans table et coche avec une table qui
#      ne vaut plus : textes, verification et durees identiques a ceux du reglage absent. Etape 12i (decision justifiee ici) :
#      le couple a une table que l ecriture soignee d un IPF n emploiera pas : la raison est dite, et elle seule est ajoutee
#      (Split-TiOff) ; aucun ajout sans table, pour une autre image, une restauration ou une ecriture rapide.
#  T3  table valable : annoncee exactement quand la vraie Start-ImageWrite irait jusqu a la conversion de l image
#      (Get-PatternPlan) ; sinon, textes du reglage absent et la raison. Aucun effet : ni journal, ni conversion, ni fichier.
#  T4  textes d une ecriture avec la table, francais et anglais : segment apres le lecteur cible, verification, corrections
#      suspendues, page « Ecrire » (huit lignes, remplacement du contenu garde).
#  T5  duree de la carte « Soignee » : sans la verification de gw, plus une minute ; « Rapide » inchangee.
#  T6  memoire de la ligne (Get-WritePlanSig) : reglage, date et validite de la table.
#  T7  etat de la ligne « Table apprise » : deux familles, table qui ne vaut plus, une tete seule, famille sans table, aucune, anglais.
#  T8  « Oublier… » : refus pendant une operation, confirmation refusee, confirmee (les deux familles, journal, configuration).
#  T9  onglet Ecriture, image deja choisie : phrase et case « Sans verification » refaites par le seul changement du reglage
#      (Set-Setting) et par l oubli de la table (Invoke-PatternForget), sans autre evenement ; de meme pour le nombre
#      d effacements (T9b), la longueur des pistes (T9c) et l effacement renforce des pistes difficiles (T9d).
#  T10 page « Ecrire » : table annoncee puis ecartee au lancement (conversion en echec, vraies Start-WrWrite et
#      Start-ImageWrite) : le suivi reprend les lignes de l ecriture sans table, et la raison ; table employee : lignes gardees.
#  T11 etape 12i : chaque raison de non-emploi, francais et anglais, aux trois endroits : « Ce qui va se passer », ecran de
#      fin (avec et sans controle), rapport exporte ; la meme que celle du journal.
#  T12 aucune ligne neuve sans table, reglage decoche, autre image, restauration, ecriture rapide.
#  T14 etape 12u : aucune piste de l ecriture ne peut employer la table, et cela se sait sans conversion (champ Pistes, densite,
#      zone sans table) : dit avant l ecriture ; une piste possible : annonce au conditionnel. Controle de surete : la vraie
#      decision du lancement, conversion reussie, ne finit jamais avec une table dans un cas dit « non employee ».
# Harnais : instructions reelles de logic-table-motif-ecriture, de son titre « Harnais » a ses modes. Aucun gw, aucune
# fenetre, aucun materiel ; donnees fabriquees. Non couvert : rendu a l ecran.
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$tiTests = $PSScriptRoot
$tk = $null; $er = $null
$tiSt = @([System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'logic-table-motif-ecriture.ps1'), [ref]$tk, [ref]$er).EndBlock.Statements | ForEach-Object { $_.Extent.Text })
$i0 = -1; $i1 = -1
for ($i = 0; $i -lt $tiSt.Count; $i++) { if ($i0 -lt 0 -and $tiSt[$i].StartsWith('$utf8b = ')) { $i0 = $i }; if ($tiSt[$i].StartsWith('$tmModes = ')) { $i1 = $i } }
if ($i0 -lt 0 -or $i1 -le $i0) { throw "harnais introuvable ($i0, $i1)" }
$tiGen = Join-Path $here 'gen-ti-harnais.ps1'
[System.IO.File]::WriteAllText($tiGen, (($tiSt[$i0..($i1 - 1)] -join "`r`n").Replace('$PSScriptRoot', '$tiTests') + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $tiGen

# =====================================================================================================================
# Textes figes au commit 4db9e1e, reglage patternTable inconnu de ce commit
$tiRef = [ordered]@{}
$tiRef['P01'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (check) contenu vérifié par l'application
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
gw --no-verify
page src,erase,heads,target,check,verify,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 16 4
'@
$tiRef['P02'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
measure mesure de la disquette : sur l'image à écrire (environ 12 min)
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (check) contenu vérifié par l'application
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
gw --no-verify
page measure,erase,heads,target,check,verify,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 24 4
'@
$tiRef['P04'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
harderase effacement renforcé des pistes difficiles (0.1) : 8 simples puis 8 haute fréquence en tout
measure mesure de la disquette : sur l'image à écrire (environ 12 min)
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (heads) vérification gw, 10 essai(s) au plus
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
gw --retries=10
page measure,erase,heads,verify,target,check,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 26 4
'@
$tiRef['P07'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
measure mesure de la disquette : sur l'image à écrire (environ 12 min)
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (check) contenu vérifié par l'application
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
gw --no-verify
page measure,erase,heads,target,check,verify,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 24 4
'@
$tiRef['P09'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
measure mesure de la disquette : sur l'image à écrire (environ 12 min)
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (check) contenu vérifié par l'application
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
adv options avancées : Sans vérification
gw --no-verify
page measure,erase,heads,target,check,verify,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 24 4
'@
$tiRef['P12'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
heads écriture tête 0 puis tête 1
check - contrôle complet non demandé
verify (heads) vérification gw, 10 essai(s) au plus
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
gw --retries=10
page src,erase,heads,verify,target,check,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
durees 16 4
'@
$tiRef['P13'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
heads écriture de la tête 1 seule
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (check) contenu vérifié par l'application
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
adv options avancées : Pistes : c=0-19:h=1
gw --no-verify
page src,erase,heads,target,check,verify,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 16 4
'@
$tiRef['P16'] = @'
src Lecteur qui écrit : A
erase effacement haute fréquence des pistes
heads écriture des deux têtes ensemble
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (heads) vérification gw, 10 essai(s) au plus
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
gw --retries=10
page src,erase,heads,verify,target,check,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 16 4
'@
$tiRef['P17'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
measure mesure de la disquette : sur l'image à écrire (environ 12 min)
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (check) contenu vérifié par l'application
gw --no-verify
page src,measure,erase,heads,check,verify,rewrite,replace
ligne Réécriture des pistes faibles, 3 passe(s) au plus.
durees 24 4
'@
$tiRef['P19'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
measure mesure de la disquette : sur l'image à écrire (environ 12 min)
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (check) contenu vérifié par l'application
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
gw --no-verify
page measure,erase,heads,target,check,verify,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 24 4
'@
$tiRef['P21'] = @'
src Lecteur qui écrit : A
erase 8 effacements des pistes : 4 simples puis 4 haute fréquence
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify - (heads) sans vérification gw (image flux écrite telle quelle)
target ! lecteur cible 0 sans effet sur cette écriture : image flux écrite telle quelle, sans précompensation
gw --retries=10
page src,erase,heads,verify,target,check,rewrite,replace
ligne Lecteur cible 0 sans effet sur cette écriture : image flux écrite telle quelle, sans précompensation.
ligne Réécriture des pistes faibles, 3 passe(s) au plus.
durees 7 1
'@
$tiRef['P23'] = @'
src Lecteur qui écrit : A
erase effacement haute fréquence des pistes
heads écriture tête 0 puis tête 1
check contrôle de toutes les pistes, 3 passe(s) de réécriture au plus
verify (heads) vérification gw, 10 essai(s) au plus
target ! pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0
zones correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit
gw --retries=10
page src,erase,heads,verify,target,check,rewrite,replace
ligne Pour le lecteur cible 0 : courbe de cette disquette × facteur par cylindre de la calibration croisée A → 0.
ligne Réécriture des pistes faibles ou écartées de l'attendu, 3 passe(s) au plus.
durees 13 4
'@

function Set-TiCase($sc, [string]$mode) {
    # Onglet dans l etat du cas, avant le clic (memes reglages qu Invoke-TmCase)
    if ($script:PatternPlan) { Remove-PatternFiles }
    Reset-FkState
    Set-Setting 'eraseHfreqPasses' 8
    $txtWFile.Text = [string]$sc.Img; $cmbWFmt.SelectedIndex = 0
    if ([string]$sc.Img -ceq $imAdf) { $cmbWFmt.SelectedItem = 'amiga.amigados' }
    Set-TmCurves (-not $sc.NoOwn)
    if ($sc.Tgt) { $script:TargetDrives['A'] = '0' }
    $chkWSlow.Checked = $true; $chkWLevel.Checked = [bool]$sc.Mes; $cmbWLevelMode.SelectedIndex = 0
    Set-TmCaseSettings ([string]$sc.Reg)
    Set-TmModeSettings $mode
    Update-WLevelUi
}
function Get-TiText($sc, [string]$mode) {
    # Ce que l interface dit du cas : segments (! : critique ; - : sans objet), verification de gw, lignes de la page
    # « Ecrire », durees des deux cartes
    Set-TiCase $sc $mode
    $script:TmConv = New-Object System.Collections.Generic.List[string]; $script:FkLog.Clear(); $op = [string]$stOp.Text
    $o = New-Object System.Collections.Generic.List[string]
    $p = Get-WritePlan; $script:TiPlan = $p
    if ($p.Refuse) { $o.Add("refus $($p.Refuse)") }
    foreach ($s in @($p.Segs)) { $o.Add("$($s.K)$(if ($s.Crit) { ' !' })$(if ($s.Skip) { ' -' })$(if ($s.Tie) { " ($($s.Tie))" }) $($s.T)") }
    if ($p.Verify) { $o.Add("gw $(@($p.Verify.Args) -join ' ')") }
    $md = if ($chkWSlow.Checked) { 'slow' } else { 'fast' }
    $o.Add("page $((@(Select-WrLines @(Get-WrPlanLines $p $md) 8) | ForEach-Object { "$($_.K)" }) -join ',')")
    foreach ($l in @(Get-WrPlanLines $p $md)) { if (@('target', 'rewrite') -contains [string]$l.K) { $o.Add("ligne $($l.T)") } }
    $o.Add("durees $(Get-WrModeMinutes 'slow') $(Get-WrModeMinutes 'fast')")
    $script:TiSide = "$($script:FkLog.Count) $($script:TmConv.Count) $(@(Get-TmPatternFiles).Count) $([string]$stOp.Text -ceq $op)"
    $script:Restore = $null
    return , [string[]]@($o | ForEach-Object { ConvertTo-TmText $_ })
}

'--- T1 : reglage absent'
$rel = New-Object System.Collections.Generic.List[string]; $abs = @{}
foreach ($sc in $tmCases) {
    $abs[$sc.Id] = Get-TiText $sc ''
    $rel.Add("== $($sc.Id)"); foreach ($x in $abs[$sc.Id]) { $rel.Add($x) }
    if ($tiRef.Contains($sc.Id)) { $dif = Compare-TmText ([string[]]@(([string]$tiRef[$sc.Id]) -split "`r?`n")) $abs[$sc.Id]; Chk "T1-$($sc.Id)" ($dif -ceq '') "$($sc.T) ; ecart avec 4db9e1e : $(if ($dif) { $dif } else { 'aucun' })" }
}
[System.IO.File]::WriteAllText((Join-Path $here 'releve.txt'), (($rel.ToArray() -join "`r`n") + "`r`n"), $utf8b)
if (-not (Get-Command Test-PatternLikely -ErrorAction SilentlyContinue)) { "source sans table par motif : releve seul"; exit 0 }

# Etape 12i : raison attendue par cas quand le couple a une table valable que l ecriture n emploie pas
$tiWhy = @{ P08 = 'option hswap'; P09 = 'case « Sans vérification » cochée'; P25 = 'case « Sans vérification » cochée'; P14 = 'aucune courbe propre du lecteur qui écrit pour cette image'
            P16 = "écriture rapide (choisissez « Soignée » pour l'employer)"
            P10 = 'contrôle après écriture et au moins 2 passes de réécriture nécessaires'; P12 = 'contrôle après écriture et au moins 2 passes de réécriture nécessaires' }
$tiStale = "la table ne vaut plus : courbe croisée ou calcul de calibration changé depuis l'apprentissage ; réapprenez-la avec le lecteur cible"   # aucune copie de la configuration ici
$tiMute = @('P15', 'P16', 'P17', 'P18', 'P19', 'P20', 'P21', 'P22', 'P23')   # ni ecriture soignee d un IPF pour un lecteur cible
function Split-TiOff([string[]]$x) {
    # Textes sans la raison de non-emploi (segment, et fin de la ligne du lecteur cible), et cette raison ('' ; 'ecart' : les
    # deux endroits different)
    $a = ''; $b = ''; $m = 'table par motif non employée : '; $o = New-Object System.Collections.Generic.List[string]
    foreach ($s in $x) {
        if ($s.StartsWith("patternoff ! $m")) { $a = $s.Substring(13 + $m.Length); continue }
        $i = $s.IndexOf(" ; $m"); if ($s.StartsWith('ligne ') -and $i -gt 0) { $b = $s.Substring($i + 3 + $m.Length).TrimEnd('.'); $s = $s.Substring(0, $i) + '.' }
        $o.Add($s)
    }
    return @{ X = $o.ToArray(); W = $(if ($a -ceq $b) { $a } else { "ecart : « $a », « $b »" }) }
}
'--- T2 : sans table valable'
$side = @()
foreach ($md in 'decoche', 'coche', 'perimee') {
    $b = @(); foreach ($sc in $tmCases) { $q = Split-TiOff (Get-TiText $sc $md); $ew = $(if ($md -cne 'perimee' -or $tiMute -contains $sc.Id) { '' } elseif ($tiWhy[$sc.Id]) { $tiWhy[$sc.Id] } else { $tiStale }); $dif = Compare-TmText $abs[$sc.Id] $q.X; if ($dif) { $b += "$($sc.Id) $dif" }; if ($q.W -cne $ew) { $b += "$($sc.Id) raison « $($q.W) »" }; if ($script:TiSide -cne '0 0 0 True') { $side += "$md $($sc.Id) $($script:TiSide)" } }
    Chk "T2-$md" ($b.Count -eq 0) "$($tmCases.Count) cas : textes, verification et durees du reglage absent$(if ($md -ceq 'perimee') { ', plus la raison du non-emploi' }) ; ecarts : $(if ($b.Count) { $b -join ' | ' } else { 'aucun' })"
}

'--- T2L : mesure par le lecteur cible annoncee avant l ecriture'
# Etape 12j : seulement quand elle ferait apprendre ou completerait la table (Get-PatternPlanLearn, 143, champ Learn du plan)
$tiLP = "Après cette écriture, avant de rendre le lecteur 0, mesurez la disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle pourra "
$tiLA = $tiLP + "faire apprendre la table par motif, qu'emploieront les écritures « Soignée » suivantes pour ce lecteur."; $tiLC = $tiLP + 'compléter la table par motif, à laquelle il manque : tête 1.'
$bL = @()
foreach ($c in @(@('coche', $tiLA), @('perimee', $tiLA), @('decoche', ''), @('valable', ''), @('une-tete', $tiLC))) {
    foreach ($sc in $tmCases) {
        Set-TiCase $sc $c[0]; if ($c[0] -ceq 'une-tete' -and @('P04', 'P05', 'P06', 'P25') -contains $sc.Id) { continue }   # table d une tete : famille standard seulement
        $pn = Get-WritePlan; $l = [string]$pn.Learn; $script:Restore = $null
        $x = [string]$pn.LearnNext; $wx = $l.Replace('Après cette écriture', 'Après la prochaine écriture').Replace('mesurez la disquette', 'mesurez sa disquette'); if ($x -cne $wx) { $bL += "$($c[0]) $($sc.Id) prochaine « $x »" }   # etape 12l
        $w = $(if (@('P02', 'P04', 'P05', 'P06', 'P07', 'P09', 'P10', 'P11', 'P25') -contains $sc.Id) { $c[1] } else { '' }); if ($l -cne $w) { $bL += "$($c[0]) $($sc.Id) « $l »" }
    }
}
Set-TiCase $tmCases[1] 'coche'; Set-Setting 'measureAsk' 'nomeasure'; if ((Get-WritePlan).Learn) { $bL += 'mesure refusee' }; Set-Setting 'measureAsk' 'ask'
Set-TiCase $tmCases[1] 'coche'; $txtWTracks.Text = 'c=0-19'; if ((Get-WritePlan).Learn) { $bL += 'ecriture partielle' }; $txtWTracks.Text = ''
$script:Lang = 'en'; $x = [string](Get-WritePlan).LearnNext; $script:Lang = 'fr'; if ($x -cne 'After the next write, before giving drive 0 back, measure its disk with it in "Quality & alignment" ("Full (0-79)", heads 0+1): it may let the pattern table be learned, which the next "Careful" writes for that drive will use.') { $bL += "anglais, prochaine « $x »" }
$script:Lang = 'en'; $l = [string](Get-WritePlan).Learn; $script:Lang = 'fr'; if (-not $l.StartsWith('After this write, before giving drive 0 back, measure the disk with it in "Quality & alignment" ("Full (0-79)", heads 0+1): it may let the pattern table be learned') -or $l -match 'disquette|écriture') { $bL += "anglais « $l »" }
Chk 'T2L' ($bL.Count -eq 0) "$($tmCases.Count) cas, cinq etats de la table : annonce de la mesure pour une ecriture soignee et entiere d un IPF pour un lecteur cible, disquette mesuree avant, controle fait, table absente ou incomplete ; rien sinon ; ecarts : $(if ($bL.Count) { $bL -join ' | ' } else { 'aucun' })"

'--- T3 : table valable'
$b3 = @(); $on = @(); $val = @{}; $sl = @()
foreach ($sc in $tmCases) {
    $x = Get-TiText $sc 'valable'; $val[$sc.Id] = $x
    if ($script:TiSide -cne '0 0 0 True') { $side += "valable $($sc.Id) $($script:TiSide)" }
    $likely = @($x | Where-Object { $_.StartsWith('pattern ') }).Count -eq 1
    if ($likely) { $on += $sc.Id } else {
        # Carte « Soignee » : les reglages que « Soignee » poserait (controle, 3 passes, sans « Sans verification »), pas ceux
        # du cas : elle compte la table quand l ecriture reglee a la main ne l emploierait pas (P09, P10, P12, P16, P25) : une
        # minute de plus, ou la duree de la meme image en P04 quand gw la verifie sans table (P25). Tetes echangees (P08) :
        # « Soignee » garde hswap, qui exclut la table : rien de plus
        $q = Split-TiOff $x; if ($q.W -cne [string]$tiWhy[$sc.Id]) { $b3 += "$($sc.Id) raison « $($q.W) »" }
        $y = [string[]]@($q.X); $n = $y.Count - 1; $da = [regex]::Match($abs[$sc.Id][$n], '^durees (\d+) (\d+)$'); $dy = [regex]::Match($y[$n], '^durees (\d+) (\d+)$')
        if ($da.Success -and $dy.Success -and [int]$dy.Groups[1].Value -eq $(if ($sc.Img -ceq $imMix) { [int][regex]::Match(($val['P04'] -join "`n"), '(?m)^durees (\d+) ').Groups[1].Value } else { [int]$da.Groups[1].Value + 1 }) -and $dy.Groups[2].Value -ceq $da.Groups[2].Value) { $sl += $sc.Id; $y[$n] = $abs[$sc.Id][$n] }
        $dif = Compare-TmText $abs[$sc.Id] $y; if ($dif) { $b3 += "$($sc.Id) $dif" }
    }
    $script:TmSrc = @{ Src = ''; Code = 1 }; [void](Invoke-TmCase $sc 'valable' -WriteOnly)
    $went = @($script:FkLog | Where-Object { ([string]$_).StartsWith("Table par motif non employée : conversion de l'image impossible") }).Count -eq 1
    if ($went -ne $likely) { $b3 += "$($sc.Id) : annoncee $likely, employee $went" }
}
Chk 'T3' ($b3.Count -eq 0 -and ($on -join ',') -ceq 'P01,P02,P03,P04,P05,P06,P07,P11,P13,P24' -and ($sl -join ',') -ceq 'P09,P10,P12,P16,P25') "table annoncee : $($on -join ', ') ; la vraie ecriture va jusqu a la conversion pour les memes cas ; autres cas : textes du reglage absent (duree de la carte « Soignee » avec la table : $($sl -join ', ')) ; ecarts : $(if ($b3.Count) { $b3 -join ' | ' } else { 'aucun' })"
Chk 'T3b' ($side.Count -eq 0) "calcul de la ligne, des cartes : aucune ligne de journal, aucune conversion, aucun fichier, barre d etat inchangee ; ecarts : $(if ($side.Count) { $side -join ' | ' } else { 'aucun' })"

'--- T4 : textes'
$x = $val['P01']; $a = $abs['P01']
$iT = [array]::FindIndex([string[]]$x, [Predicate[string]] { param($s) $s.StartsWith('target ') })
$M15 = "contenu vérifié par l'application pour les pistes écrites avec la table par motif, par gw pour les autres"
$tiSi = ", si des pistes de l'image s'y prêtent"; $tiSiE = ', if tracks of the image are suited to it'   # etape 12u : annonce au conditionnel
$t4 = [ordered]@{
    'segment apres le lecteur cible' = ($iT -gt 0 -and $x[$iT + 1] -ceq "pattern ! table par motif pour le lecteur 0$tiSi")
    'verification' = (@($x | Where-Object { $_ -ceq "verify (check) $M15" }).Count -eq 1 -and @($x | Where-Object { $_ -match '^verify' }).Count -eq 1)
    'verification de gw gardee' = (@($x | Where-Object { $_ -ceq 'gw --retries=10' }).Count -eq 1 -and @($a | Where-Object { $_ -ceq 'gw --no-verify' }).Count -eq 1)
    'corrections suspendues' = (@($a | Where-Object { $_.StartsWith('zones ') }).Count -eq 1 -and @($x | Where-Object { $_.StartsWith('zones ') }).Count -eq 0)
    'reecritures' = (@($x | Where-Object { $_ -ceq 'ligne Réécriture des pistes faibles, 3 passe(s) au plus.' }).Count -eq 1)
    'ligne du lecteur cible' = (@($x | Where-Object { $_.StartsWith('ligne Pour le lecteur cible 0 : ') -and $_.EndsWith(" ; table par motif pour le lecteur 0$tiSi.") }).Count -eq 1)
    'huit lignes au plus, remplacement garde' = (@($x | Where-Object { $_ -match '^page .*target,check,verify,rewrite,replace$' }).Count -eq 1 -and @($x | Where-Object { $_ -match '^page .*pattern' }).Count -eq 0)
}
$script:Lang = 'en'; $e = Get-TiText $tmCases[0] 'valable'; $script:Lang = 'fr'
$t4['anglais'] = (@($e | Where-Object { $_ -ceq "pattern ! pattern table for drive 0$tiSiE" }).Count -eq 1 -and @($e | Where-Object { $_ -ceq 'verify (check) content verified by the application for tracks written with the pattern table, by gw for the others' }).Count -eq 1 -and @($e | Where-Object { $_.StartsWith('ligne ') -and $_.EndsWith("; pattern table for drive 0$tiSiE.") }).Count -eq 1)
$b4 = @($t4.Keys | Where-Object { -not $t4[$_] })
Chk 'T4' ($b4.Count -eq 0) "$(@($t4.Keys) -join ', ') ; ecarts : $(if ($b4.Count) { ($b4 -join ', ') + ' : ' + ($x -join ' | ') } else { 'aucun' })"

'--- T5 : durees'
$du = @{}; foreach ($id in 'P01', 'P02', 'P04') { foreach ($q in @(@('a', $abs), @('v', $val))) { $du["$id$($q[0])"] = @([regex]::Match(($q[1][$id] -join "`n"), '(?m)^durees (\d+) (\d+)$').Groups | Select-Object -Skip 1 | ForEach-Object { [int]$_.Value }) } }
# 12.15 rc3 : P04 a une piste difficile, dont les effacements ajoutes comptent dans la duree : comparee ici sans eux
$hp5 = $script:HardErasePasses; $script:HardErasePasses = 0; $c5 = @($tmCases | Where-Object { $_.Id -ceq 'P04' })[0]
foreach ($q in @(@('a', ''), @('v', 'valable'))) { $du["P04$($q[0])"] = @([regex]::Match(((Get-TiText $c5 $q[1]) -join "`n"), '(?m)^durees (\d+) (\d+)$').Groups | Select-Object -Skip 1 | ForEach-Object { [int]$_.Value }) }
$script:HardErasePasses = $hp5
Chk 'T5' ($du['P01v'][0] -eq $du['P01a'][0] + 1 -and $du['P02v'][0] -eq $du['P02a'][0] + 1 -and $du['P04v'][0] -eq $du['P02v'][0] -and $du['P04a'][0] -gt $du['P02a'][0] -and $du['P01v'][1] -eq $du['P01a'][1]) "« Soignee » : $($du['P01a'][0]) min, avec la table $($du['P01v'][0]) ; image que gw verifie : $($du['P04a'][0]), avec la table $($du['P04v'][0]) comme une image du meme nombre de pistes ; « Rapide » inchangee ($($du['P01v'][1]))"

'--- T6 : memoire de la ligne'
Set-TiCase $tmCases[0] ''; $s0 = Get-WritePlanSig; Set-TiCase $tmCases[0] 'decoche'; $s1 = Get-WritePlanSig; Set-TiCase $tmCases[0] 'coche'; $s2 = Get-WritePlanSig
Set-TiCase $tmCases[0] 'valable'; $s3 = Get-WritePlanSig; $script:WPlanMemo = $null; $n0 = @((Get-WritePlanCached).Segs | Where-Object { $_.K -ceq 'pattern' }).Count
$script:PatternTables['A>0|std'].At = '2026-12-23 10:00:00'; $s4 = Get-WritePlanSig
$script:PatternTables['A>0|std'].XDate = @{ '0' = '01/01/2001 00:00'; '1' = '01/01/2001 00:00' }; $s5 = Get-WritePlanSig; $n1 = @((Get-WritePlanCached).Segs | Where-Object { $_.K -ceq 'pattern' }).Count
[void](Remove-PatternTable 'A' '0'); $s6 = Get-WritePlanSig
Chk 'T6' ($s0 -ceq $s2 -and @(@($s1, $s2, $s3, $s4, $s5) | Sort-Object -Unique).Count -eq 5 -and $s6 -ceq $s2 -and $n0 -eq 1 -and $n1 -eq 0) "signature : absent (son defaut, coche) et coche identiques ; decoche, table valable, autre date, table qui ne vaut plus : toutes differentes ; oubliee : celle sans table ; ligne en memoire suivie ($n0 puis $n1)"

'--- T14 : aucune piste ne peut employer la table'
# Bloc d analyse de l application (030), flux de reference et image courte : instructions reelles de logic-table-motif-ecriture,
# placees apres ses modes
$tiGen2 = Join-Path $here 'gen-ti-flux.ps1'
[System.IO.File]::WriteAllText($tiGen2, ((@($tiSt | Where-Object { $_ -match '^(function (Get-Ast|New-TmK|New-TmFlux|New-TmRefFile|New-TmIpfOf)\(|\$(cs|gcs|bS|fxS) = |\[System\.IO\.File\]::WriteAllText\(\$gcs,|\. \$gcs)' }) -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $tiGen2
$k14 = @('0.0', '0.1', '1.0', '1.1', '10.0', '10.1', '30.0', '80.0', '81.0')   # cylindre 0, zone 1-19, zone 20-39, au-dela de 79
$im14 = New-TmIpfOf 'courte.ipf' @(foreach ($k in $k14) { $p = $k -split '\.'; New-CcTrk ([int]$p[0]) ([int]$p[1]) 2 $bS })
$im14d = New-TmIpfOf 'courte-dense.ipf' @(foreach ($k in $k14) { $p = $k -split '\.'; New-CcTrk ([int]$p[0]) ([int]$p[1]) $(if ($k -like '1.*' -or $k -like '10.*') { 3 } else { 2 }) $bS })
$im14t = New-TmIpfOf 'courte-protegee.ipf' @(foreach ($k in $k14) { $p = $k -split '\.'; New-CcTrk ([int]$p[0]) ([int]$p[1]) 3 $bS })
$q14 = @{}; foreach ($k in $k14) { $q14[$k] = @{ F = $fxS; W = 0 } }; $rf14 = New-TmRefFile 'courte-ref.scp' $q14
$fm14 = ${function:Set-TmModeSettings}
function Set-TmModeSettings([string]$name) {
    # Table valable des deux familles, sans les zones $script:Off14 ; 'decoche' : reglage decoche
    Set-Setting 'patternTable' ($name -cne 'decoche'); $script:PatternTables = @{ 'A>0|std' = (New-TmTable 'std'); 'A>0|long' = (New-TmTable 'long') }
    foreach ($z in @($script:Off14)) { if ($z) { [void]$script:PatternTables['A>0|std'].D.Remove($z) } }
}
function Get-Ti14([string]$path, [string]$ts, [string[]]$off, [string]$reg = '') {
    # Annonce en francais et en anglais, image a convertir d avance, durees des cartes avec et sans la table, puis vraie decision
    $script:Off14 = $off; $sc = @{ Id = 'T14'; T = 'essai'; Img = $path; Tgt = $true; Reg = $reg; Ts = $ts }; $r = @{}; $md = $(if ($reg -ceq 'rapide') { 'fast' } else { 'slow' })
    Set-TiCase $sc 'decoche'; $txtWTracks.Text = $ts; $r.D0 = "$(Get-WrModeMinutes 'slow') $(Get-WrModeMinutes 'fast')"
    Set-TiCase $sc 'valable'; $txtWTracks.Text = $ts; $r.D = "$(Get-WrModeMinutes 'slow') $(Get-WrModeMinutes 'fast')"
    foreach ($lg in 'fr', 'en') {
        $script:Lang = $lg; try { $p = Get-WritePlan; $s = @(@($p.Segs) | Where-Object { @('pattern', 'patternoff') -ccontains [string]$_.K }); $r[$lg] = [string](@($s | ForEach-Object { "$($_.K) $($_.T)" }) -join '|'); $r["$($lg)L"] = [string](@(Get-WrPlanLines $p $md) | Where-Object { [string]$_.K -ceq 'target' } | ForEach-Object { $_.T }) } finally { $script:Lang = 'fr' }
        if ($p.Refuse) { $r[$lg] = "refus $($p.Refuse)" }
    }
    $r.PatImg = [string]$p.PatImg; $r.Zones = @(@($p.Segs) | Where-Object { [string]$_.K -ceq 'zones' }).Count
    $script:TmSrc = @{ Src = $rf14; Code = 0 }; $x = Invoke-TmCase $sc 'valable' -WriteOnly; $r.Err = [string](@($x.F | Where-Object { $_.StartsWith('ERREUR') }) -join '|')
    $r.Real = $(if ($script:PatternPlan) { [string](@($script:PatternPlan.Tracks.Keys | Sort-Object) -join ',') } else { '' }); $r.Conv = @($script:TmConv | Where-Object { $_.StartsWith('convert ') -and $_.Contains('motif-ref') }).Count
    $r.Log = [string](@($script:FkLog | Where-Object { ([string]$_) -match '^Table par motif' }) -join '|'); if ($script:PatternPlan) { Remove-PatternFiles }
    return $r
}
$no14 = "aucune piste de cette écriture ne peut l'employer"; $noE14 = 'no track of this write can use it'; $b14 = @(); $v14 = @()
foreach ($c in @(@('cylindre 0', $im14, 'c=0:h=0', @(), 'non', ''), @('cylindre 0, deux tetes', $im14, 'c=0', @(), 'non', ''), @('au-dela de 79', $im14, 'c=80-81', @(), 'non', ''), @('zone sans table', $im14, 'c=1-19', @('0.0', '1.0'), 'non', ''), @('pistes de densite 3', $im14d, 'c=1-19', @(), 'non', ''),
                 @('zone sans table et densite 3', $im14d, 'c=1-30', @('0.1', '1.1'), 'non', 'image'), @('image entiere, zones sans table', $im14, '', @('0.0', '1.0', '0.1'), 'non', 'image'),
                 @('image entiere de densite 3', $im14t, '', @(), 'non', 'image'), @('tete sans piste possible, l autre sans table', $im14, 'c=30', @('0.0', '0.1', '0.2', '0.3'), 'non', ''),
                 @('cylindres 0 et 1', $im14, 'c=0-1', @(), 'oui', '1.0,1.1'), @('image entiere', $im14, '', @(), 'oui', '1.0,1.1,10.0,10.1,30.0'), @('une seule tete a table', $im14, 'c=1-19', @('0.0'), 'oui', '1.1,10.1'), @('image en partie de densite 3', $im14d, '', @(), 'oui', '30.0'))) {
    $r = Get-Ti14 $c[1] $c[2] $c[3]; $v14 += "$($c[0]) : $($r.Real)"
    if ($r.Err -or $r.Conv -ne 1 -or $r.PatImg -cne $c[1]) { $b14 += "$($c[0]) : $($r.Err), $($r.Conv) conversion(s) au lancement, a convertir d avance « $($r.PatImg) »" }
    if ($c[4] -ceq 'non') {
        if ($r.fr -cne "patternoff table par motif non employée : $no14" -or $r.en -cne "patternoff pattern table not used: $noE14" -or -not $r.frL.EndsWith(" ; table par motif non employée : $no14.") -or -not $r.enL.EndsWith("; pattern table not used: $noE14.")) { $b14 += "$($c[0]) : « $($r.fr) », « $($r.en) », « $($r.frL) »" }
        if ($r.Real -or -not $r.Log.Contains($no14)) { $b14 += "$($c[0]), SURETE : dite non employee, employee pour « $($r.Real) », « $($r.Log) »" }
        # Carte « Soignee » : image entiere, sans le champ Pistes (Set-WritePreset, 140) : la minute de la table n en part que si
        # aucune piste de l image entiere ne peut l employer
        if (($r.D -ceq $r.D0) -ne [bool]$c[5] -or $r.Zones -ne 1) { $b14 += "$($c[0]) : durees « $($r.D) », sans la table « $($r.D0) », corrections $($r.Zones)" }
    } elseif (-not $r.fr.StartsWith("pattern table par motif pour le lecteur 0$tiSi") -or -not $r.en.StartsWith("pattern pattern table for drive 0$tiSiE") -or $r.Real -cne $c[5] -or $r.Zones -ne 0) { $b14 += "$($c[0]) : « $($r.fr) », « $($r.en) », employee pour « $($r.Real) »" }
}
Chk 'T14' ($b14.Count -eq 0) "aucune piste possible : dit avant l ecriture, corrections de l ecriture sans table, duree de la carte « Soignee » sans la minute de la table quand l image entiere est dans ce cas, image encore convertie d avance ; une piste possible : annonce au conditionnel ; vraie decision du lancement : $($v14 -join ' ; ') ; ecarts : $(if ($b14.Count) { $b14 -join ' | ' } else { 'aucun' })"
# « Rapide » : ni promesse avant l ecriture, ni ligne au journal, quand « Soignee » ne pourrait pas employer la table
$b14 = @(); $r = Get-Ti14 $im14 'c=0:h=0' @() 'rapide'; if ($r.fr -or $r.en -or $r.Log -or $r.PatImg -or $r.Err) { $b14 += "cylindre 0 : « $($r.fr) », « $($r.Log) »" }
$r = Get-Ti14 $im14 'c=0-1' @() 'rapide'; if ($r.fr -cne "patternoff table par motif non employée : $($tiWhy['P16'])" -or -not $r.Log.Contains($tiWhy['P16'])) { $b14 += "cylindres 0 et 1 : « $($r.fr) », « $($r.Log) »" }
Chk 'T14b' ($b14.Count -eq 0) "ecriture rapide : « choisissez Soignee » seulement si une piste au moins pourrait employer la table ; ecarts : $(if ($b14.Count) { $b14 -join ' | ' } else { 'aucun' })"
# Image illisible, en-tete IPF seul : le tri ne peut rien exclure, la decision reste celle du lancement
$il = Join-Path $img 'illisible.ipf'; [System.IO.File]::WriteAllText($il, 'illisible'); $script:Off14 = @(); Set-TiCase $tmCases[0] 'valable'; $t = @{ Src = 'A'; Tgt = '0'; Fam = 'std' }
$z14 = @($(if (Get-Command Test-PatternTracks -ErrorAction SilentlyContinue) { (Test-PatternTracks $il $t @(0, 1) ''), (Test-PatternTracks (Join-Path $img 'absente.ipf') $t @(0, 1) 'c=0'), (Test-PatternTracks $im14 $t @(0, 1) 'c=0'), (Test-PatternTracks $im14 $t @() '') } else { 'fonction absente' }))
Chk 'T14c' (($z14 -join ' ') -ceq 'True True False False') "image illisible ou absente : annonce gardee ; cylindre 0, puis aucune tete : rien de possible ($($z14 -join ' '))"
Set-Item function:Set-TmModeSettings $fm14

'--- T7 : etat de la ligne « Table apprise »'
Set-TiCase $tmCases[0] 'valable'; $script:PatternTables['A>0|std'].At = '2026-12-23 10:00:00'; $script:PatternTables['A>0|long'].At = '2026-12-22 09:00:00'
$q1 = Get-PatternStateText; $script:Lang = 'en'; $q1e = Get-PatternStateText; $script:Lang = 'fr'
$script:PatternTables['A>0|std'].XDate['1'] = '01/01/2001 00:00'; $script:PatternTables['A>0|std'].D.Remove('0.3'); $script:PatternTables['A>0|long'].Calc = '1.0'
$q2 = Get-PatternStateText; $kp = $script:PatternTables; $script:PatternTables = @{ 'A>0|std' = $kp['A>0|std'] }; $q3 = Get-PatternStateText; $script:PatternTables = @{}; $q4 = Get-PatternStateText; $script:PatternTables = $kp
$fS = Get-CalibFamilyName 'std'; $fL = Get-CalibFamilyName 'long'
$w1 = "A → 0 : $fS, 8 zone(s), apprise le 23/12/2026`nA → 0 : $fL, 8 zone(s), apprise le 22/12/2026"; $w2 = "A → 0 : $fS, 3 zone(s) sur 8, apprise le 23/12/2026`nA → 0 : $fL, ne vaut plus, à réapprendre"
Chk 'T7' ($q1 -ceq $w1 -and $q2 -ceq $w2 -and $q3 -ceq "A → 0 : $fS, 3 zone(s) sur 8, apprise le 23/12/2026`nA → 0 : $fL, aucune" -and $q4 -ceq 'aucune' -and $q1e.StartsWith('A → 0: ') -and $q1e.Contains(', 8 zone(s), learned on 23/12/2026')) "deux familles : « $($q1.Replace("`n", ' / ')) » ; une tete et une famille qui ne valent plus : « $($q2.Replace("`n", ' / ')) » ; famille sans table, magasin vide : « $($q3.Replace("`n", ' / ')) », « $q4 » ; anglais : « $($q1e.Replace("`n", ' / ')) »"

'--- T8 : oubli'
$script:TiAsk = @(); $script:TiMsg = @(); $script:TiSave = 0; $script:TiBusy = ''; $script:TiGo = $false
function Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null, [string]$Remember = '', [string]$HelpPage = '') { $script:TiAsk += "$Heading / $Text / $GoText"; return $script:TiGo }
function Show-AppMessage([string]$text, [string]$title, [string]$buttons, [string]$icon) { $script:TiMsg += $text; return 'OK' }
function Get-DriveEditRefusal { return $script:TiBusy }
function Save-Config { $script:TiSave++; return $true }
$script:FkLog.Clear(); $z = @()
$script:TiBusy = 'occupe'; $script:TiGo = $true; $n = Invoke-PatternForget 'A' '0'; $z += ($n -eq 0 -and $script:PatternTables.Count -eq 2 -and $script:TiAsk.Count -eq 0 -and ($script:TiMsg -join '') -ceq 'occupe')
$script:TiBusy = ''; $script:TiGo = $false; $n = Invoke-PatternForget 'A' '0'; $z += ($n -eq 0 -and $script:PatternTables.Count -eq 2 -and $script:TiSave -eq 0 -and $script:FkLog.Count -eq 0)
$z += ($script:TiAsk.Count -eq 1 -and $script:TiAsk[0] -ceq "Oublier la table par motif A → 0 ? / Les écritures suivantes pour le lecteur 0 se feront sans table, jusqu'à ce qu'une autre soit apprise.`n`nUne copie de secours est gardée : « Reprendre… » la rétablit. / Oublier")
$script:PatternTables['A>1|std'] = New-TmTable 'std'; $script:TiGo = $true; $n = Invoke-PatternForget 'A' '0'
$z += ($n -eq 2 -and (@($script:PatternTables.Keys) -join ',') -ceq 'A>1|std' -and $script:TiSave -eq 1 -and ($script:FkLog -join '|') -ceq 'Table par motif A → 0 oubliée (2 famille(s)).' -and -not (Test-PatternStored 'A' '0') -and (Test-PatternStored 'A' '1'))
$n = Invoke-PatternForget 'A' '0'; $n2 = Invoke-PatternForget 'A' ''; $z += ($n -eq 0 -and $n2 -eq 0 -and $script:TiAsk.Count -eq 2 -and $script:TiSave -eq 1)
Chk 'T8' ($z -notcontains $false) "operation en cours : refus dit, rien ; question refusee : rien ; texte de la question ; acceptee : deux familles retirees, autre couple garde, une ligne, une configuration ; sans table : aucune question ($($z -join ', '))"

'--- T9 : onglet Ecriture refait'
function Get-TiTab { return "$(@(@($script:WPlanCur.Segs) | Where-Object { [string]$_.K -ceq 'pattern' }).Count) $(@(@($script:WPlanCur.Segs) | Where-Object { [string]$_.K -ceq 'zones' }).Count) $([string]$lblWPlan.Text -like '*table par motif*') $($chkWNoVerify.Enabled)" }
Set-TiCase $tmCases[0] 'valable'; Set-Setting 'patternTable' $false; $u0 = Get-TiTab
Set-Setting 'patternTable' $true; $u1 = Get-TiTab
Set-Setting 'patternTable' $false; $u2 = Get-TiTab
Set-Setting 'patternTable' $true; $script:TiGo = $true; $n = Invoke-PatternForget 'A' '0'; $u3 = Get-TiTab
Chk 'T9' ($u0 -ceq '0 1 False False' -and $u1 -ceq '1 0 True True' -and $u2 -ceq $u0 -and $n -eq 2 -and $u3 -ceq $u0) "table annoncee, zones annoncees, texte affiche, case « Sans verification » active : decoche « $u0 », coche « $u1 », redecoche « $u2 », table oubliee « $u3 »"

# T9b : les deux autres reglages dont depend la phrase : nombre d effacements annonce ; pistes ecartees de la mesure sur l image
# (seul le nouveau calcul de la phrase est verifie pour lui : cette image n a pas de piste d une autre longueur)
$ph = @{}; $n0 = Get-Setting 'eraseHfreqPasses'
foreach ($v in 8, 1) { Set-Setting 'eraseHfreqPasses' $v; $ph[$v] = [string]$lblWPlan.Text; Update-WritePlanUi; if ([string]$lblWPlan.Text -cne $ph[$v]) { $ph[$v] = 'perimee' } }
Set-Setting 'eraseHfreqPasses' $n0
Chk 'T9b' ($ph[8] -cne $ph[1] -and $ph[8] -cne 'perimee' -and $ph[1] -cne 'perimee' -and $ph[8]) "nombre d effacements change dans les parametres : phrase refaite aussitot : « $($ph[8]) » ; « $($ph[1]) »"
$t0 = [bool](Get-Setting 'trackLenFix'); $w9 = [string]$lblWPlan.Text; $z9 = @(); foreach ($v in (-not $t0), $t0) { $lblWPlan.Text = 'ancienne phrase'; Set-Setting 'trackLenFix' $v; $z9 += [string]$lblWPlan.Text }
Chk 'T9c' ($w9 -and $z9[0] -and $z9[0] -cne 'ancienne phrase' -and $z9[1] -ceq $w9) "precompensation selon la longueur de la piste changee dans les parametres : phrase refaite, et la meme une fois le reglage remis"

# T9d : effacement renforce des pistes difficiles, sur une image qui en a une (P04) : segment du plan de l onglet
$h0 = [bool](Get-Setting 'hardErase'); Set-TiCase $c5 ''; $z9 = @(foreach ($v in $true, $false, $true) { Set-Setting 'hardErase' $v; @(@($script:WPlanCur.Segs) | Where-Object { [string]$_.K -ceq 'harderase' }).Count }); Set-Setting 'hardErase' $h0
Chk 'T9d' ($h0 -and ($z9 -join ' ') -ceq '1 0 1') "effacement renforce coche, decoche, recoche dans les parametres : segment du plan present, retire, revenu aussitot ($($z9 -join ' '))"

'--- T10 : suivi de la page « Ecrire »'
function Update-WrPage { }
function Start-UnattendedWrite { }
function Start-LibWrite([string]$mode, $s) { $script:TiLib = $mode }
function Get-TiSteps { return ((@($script:WrRun.Steps) | ForEach-Object { "$($_.K)=$($_.State) $($_.T)" }) -join ' | ') }
$script:WrMode = 'slow'; $script:WrSel = @{ Path = [string]$tmCases[0].Img }; $script:TiLib = ''; $script:GwProc = $null
Set-TiCase $tmCases[0] 'decoche'; $script:WPlanMemo = $null; Start-WrWrite; $sOff = Get-TiSteps; $aOff = $script:WrRun.StepsAlt
Set-TiCase $tmCases[0] 'valable'; $script:WPlanMemo = $null; Start-WrWrite; $sOn = Get-TiSteps
Update-WrSteps $script:WrRun; $sOn1 = Get-TiSteps                       # avant la decision : rien ne change
$script:TmSrc = @{ Src = ''; Code = 1 }; [void](Invoke-TmCase $tmCases[0] 'valable' -WriteOnly)
$np = $script:WrRun.NoPat; $script:WriteProg = $null; $script:WriteWarm = $null; Update-WrSteps $script:WrRun; $sKo = Get-TiSteps
Set-TiCase $tmCases[0] 'valable'; $script:WPlanMemo = $null; Start-WrWrite; $script:WrRun.NoPat = $false; Update-WrSteps $script:WrRun; $sOk = Get-TiSteps
$script:WrRun = $null; $tiKo = " ; table par motif non employée : conversion de l'image impossible (gw convert a rendu le code 1)"
Chk 'T10' ($script:TiLib -ceq 'slow' -and $null -eq $aOff -and $sOn -cne $sOff -and $sOn.Contains("table par motif pour le lecteur 0$tiSi") -and $sOn1 -ceq $sOn -and $np -eq $true -and $sKo.Contains($tiKo) -and $sKo.Replace($tiKo, '') -ceq $sOff -and $sOk -ceq $sOn) "annoncee au lancement ; conversion en echec : lignes de l ecriture sans table ; employee : lignes gardees ; apres l echec : $sKo"

'--- T11 : raisons, aux trois endroits'
if (-not (Get-Command Get-PatternLikely -ErrorAction SilentlyContinue)) { Chk 'T11' $false 'raison du non-emploi absente de cette source' } else {
function Export-AlignTable([string]$p) { return 0 }
function Export-LogFile([string]$p) { }
function Get-TiEnd($sc, [string]$mode, [string]$lang, [int]$pat = 0) {
    # Annonce, puis ecriture reelle arretee avant gw (Invoke-TmCase), puis ecran de fin (avec controle, sans controle) et rapport
    $script:WrRun = $null; Set-TiCase $sc $mode; $script:Lang = $lang; $r = @{}
    $p = Get-WritePlan; $r.Seg = [string](@(@($p.Segs) | Where-Object { [string]$_.K -ceq 'patternoff' } | ForEach-Object { $_.T }) -join '|')
    $r.Line = [string](@(@(Get-WrPlanLines $p 'slow') | Where-Object { [string]$_.K -ceq 'target' } | ForEach-Object { $_.T }) -join '|')
    $script:WrRun = @{ Sel = @{ Title = 'Essai'; DiskNo = 0; DiskTot = 0 }; Start = (Get-Date); Drive = 'A'; Target = '0'; Last = $null; NoPat = $false }
    $script:Restore = $null; [void](Invoke-TmCase $sc $mode -WriteOnly); $script:Restore = $null
    $r.Log = @($script:FkLog | Where-Object { ([string]$_) -match '^(Table par motif non employée|Pattern table not used)' }); $r.Why = [string]$script:WrRun.PatWhy
    $script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }; $script:WriteProgLast = @{ Ok = $true }
    $script:LastCheck = $null; $r.E0 = [string](Get-WrResult $script:WrRun).Text
    $script:LastCheck = @{ Level = 0; Measured = 160; Healthy = 160; Short = '160/160'; Score = $null; ScoreLvl = 0; Rewrites = 0; Map = @{}; Pat = $pat; PatN = $pat }
    $script:WrResult = Get-WrResult $script:WrRun; $r.E1 = [string]$script:WrResult.Text
    $script:FkLog.Clear(); [void](Export-WrReport (Join-Path $here 'rapport.txt')); $r.Rep = @($script:FkLog | Where-Object { ([string]$_) -match 'table par motif|pattern table' })
    $script:WrRun = $null; $script:LastCheck = $null; $script:WrResult = $null; $script:ContentOff = @{}; $script:Lang = 'fr'
    return $r
}
$script:TmSrc = @{ Src = ''; Code = 1 }
$fS = Get-CalibFamilyName 'std'
$t11 = @(
    @('P08', 'valable', 'option hswap', 'option hswap'), @('P09', 'valable', 'case « Sans vérification » cochée', '"No verification" box checked'),
    @('P10', 'valable', $tiWhy['P10'], ''), @('P14', 'valable', $tiWhy['P14'], ''), @('P01', 'perimee', $tiStale, 'the table is no longer valid: cross curve or calibration calculation changed since it was learned; learn it again with the target drive'),
    @('P16', 'valable', $tiWhy['P16'], 'fast write (choose "Careful" to use it)'),
    @('P01', 'suspendue', 'comparaison du contenu suspendue après un défaut pendant cette séance ; redémarrez Studio', 'content comparison suspended after a fault in this session; restart Studio'),
    @('P01', 'suspendue-image', 'comparaison du contenu en défaut sur cette image pendant cette séance', 'content comparison failed on this image during this session'),
    @('P13', 'une-tete', "aucune table apprise pour la tête 1, A → 0 ($fS)", "no table learned for head 1, A → 0 ($fS)"),
    @('P01', 'autre-famille', "aucune table apprise pour A → 0 ($fS)", "no table learned for A → 0 ($fS)"),
    @('P01', 'profil', 'profil de précompensation autre que « Auto »', ''))
foreach ($c in $t11) {
    $sc = @($tmCases | Where-Object { $_.Id -ceq $c[0] })[0]; $f = Get-TiEnd $sc $c[1] 'fr'; $e = Get-TiEnd $sc $c[1] 'en'; $b = @()
    foreach ($q in @(@($f, $c[2], 'table par motif non employée : ', ' ; ', 'Table par motif non employée : '), @($e, $(if ($c[3]) { $c[3] } else { $e.Why }), 'pattern table not used: ', '; ', 'Pattern table not used: '))) {
        $r = $q[0]; $t = "$($q[2])$($q[1])"; $u = "$($q[4])$($q[1])."
        if ($r.Seg -cne $t -or -not $r.Line.EndsWith("$($q[3])$t.")) { $b += "annonce « $($r.Line) »" }
        if ($r.Why -cne $q[1] -or $r.Log.Count -ne 1 -or -not ([string]$r.Log[0]).StartsWith("$($q[4])$($q[1])")) { $b += "journal « $($r.Log -join '|') », raison « $($r.Why) »" }
        if (-not $r.E0.EndsWith(" $u") -or -not $r.E1.EndsWith(" $u")) { $b += "ecran de fin « $($r.E0) », « $($r.E1) »" }
        if ($r.Rep.Count -ne 1 -or -not ([string]$r.Rep[0]).EndsWith($t)) { $b += "rapport « $($r.Rep -join '|') »" }
    }
    if ($e.Why -ceq $f.Why -and $c[0] -cne 'P08') { $b += 'raison non traduite' }
    Chk "T11-$($c[0])-$($c[1])" ($b.Count -eq 0) "« $($f.Why) » ; « $($e.Why) » ; ecarts : $(if ($b.Count) { $b -join ' | ' } else { 'aucun' })"
}
# Annoncee puis ecartee au lancement : rien avant, la raison ensuite ; conversion en echec, puis erreur du calcul
$r = Get-TiEnd $tmCases[0] 'valable' 'fr'; $w = "conversion de l'image impossible (gw convert a rendu le code 1)"
$ok = ($r.Seg -ceq '' -and $r.Line.EndsWith(" ; table par motif pour le lecteur 0$tiSi.") -and $r.Why -ceq $w -and $r.E1.EndsWith(" Table par motif non employée : $w.") -and $r.Rep.Count -eq 1 -and ([string]$r.Rep[0]).EndsWith($w))
function New-PatternRef { throw 'panne d essai' }
$r2 = Get-TiEnd $tmCases[0] 'valable' 'fr'
Chk 'T11-abandon' ($ok -and $r2.Why -ceq 'erreur : panne d essai' -and $r2.E1.EndsWith(' Table par motif non employée : erreur : panne d essai.') -and $r2.Rep.Count -eq 1) "annoncee, puis « $($r.Why) » et « $($r2.Why) » a l ecran de fin et au rapport"

'--- T12 : aucune ligne neuve'
$b = @()
# Ecriture rapide que « Soignee » ne ferait pas non plus avec la table : rien n est promis
$scN = @{ Id = 'P16-sans-courbe'; T = 'ecriture rapide, sans courbe propre'; Img = [string]$tmCases[0].Img; Tgt = $true; Reg = 'rapide'; NoOwn = $true }
foreach ($c in @(@('P16', 'suspendue', 0), @('P16', 'suspendue-image', 0), @('P16-sans-courbe', 'valable', 0), @('P01', 'coche', 1), @('P01', 'decoche', 0), @('P08', 'coche', 1), @('P15', 'valable', 0), @('P16', 'coche', 0), @('P16', 'perimee', 0), @('P17', 'valable', 0), @('P19', 'valable', 0), @('P21', 'valable', 0), @('P23', 'valable', 0))) {
    $r = Get-TiEnd (@(@($tmCases) + @($scN) | Where-Object { $_.Id -ceq $c[0] })[0]) $c[1] 'fr'
    if ($r.Seg -or $r.Why -or $r.Log.Count -ne $c[2] -or $r.Rep.Count -ne 0 -or ($r.Line + $r.E0 + $r.E1) -match 'able par motif') { $b += "$($c[0]) $($c[1]) : « $($r.Seg) », « $($r.Why) », $($r.Log.Count), $($r.Rep.Count), « $($r.E1) »" }
}
Chk 'T12' ($b.Count -eq 0) "couple sans table (journal seul, une fois), reglage decoche, sans --precomp, ecriture rapide sans table valable, ou que « Soignee » ne ferait pas non plus avec elle (comparaison suspendue, aucune courbe propre), sans lecteur cible, ADF, copie de flux, restauration : rien a l annonce, a l ecran de fin ni au rapport ; ecarts : $(if ($b.Count) { $b -join ' | ' } else { 'aucun' })"

# Dernieres raisons, fonctions remplacees : aucune piste ne peut l employer (au lancement seulement), image non comparable
function New-PatternRef { return @{ Path = ''; Why = '' } }
function Read-PatternRef { return @{} }
function Get-PatternFlux { return @{ Tracks = @{}; Off = @{}; Direct = @{ '0.0' = 'cyl0' }; W = @{ 0 = ''; 1 = '' }; MaxNs = 0.0; MinNs = 0.0 } }
$r = Get-TiEnd $tmCases[0] 'valable' 'fr'; $e = Get-TiEnd $tmCases[0] 'valable' 'en'
function Test-ContentRefApplies { return $false }
$r2 = Get-TiEnd $tmCases[0] 'valable' 'fr'; $e2 = Get-TiEnd $tmCases[0] 'valable' 'en'
$w = "aucune piste de cette écriture ne peut l'employer"; $w2 = "contenu de cette image non comparable par l'application"
Chk 'T11-fin' ($r.Seg -ceq '' -and $r.Why -ceq $w -and $r.E1.EndsWith(" Table par motif non employée : $w.") -and $r.Rep.Count -eq 1 -and $r2.Why -ceq $w2 -and $r2.Seg -ceq "table par motif non employée : $w2" -and $r2.E1.EndsWith(" : $w2.") -and
                $e.Why -cne $w -and $e.E1.EndsWith(" Pattern table not used: $($e.Why).") -and $e2.Why -cne $w2 -and $e2.Seg -ceq "pattern table not used: $($e2.Why)") "« $($r.Why) » ; « $($e.Why) » ; « $($r2.Why) » ; « $($e2.Why) »"

'--- T13 : table partielle'
# Annonce de la page « Ecrire » et de l onglet ; puis decision reelle (Get-PatternPlan, conditions et flux remplaces), ecran de
# fin et rapport
function Get-PatternCtxWhy { return '' }; function Get-PatternOptWhy { return '' }; function Get-PatternCheckWhy { return '' }
function Get-PatternFlux { return @{ Tracks = @{ '1.0' = $true }; Off = @{}; Direct = @{}; W = @{ 0 = ''; 1 = '' }; MaxNs = 1.0; MinNs = 0.0; Tn = @(2); Built = @{} } }
$b = @()
foreach ($c in @(@('complete', { }, ''), @('une tete', { Set-TmModeSettings 'une-tete' }, 'tête 1'), @('deux zones', { $script:PatternTables['A>0|std'].D.Remove('0.3'); $script:PatternTables['A>0|std'].D.Remove('0.0') }, 'tête 0, cylindres 1-19, 65-79'),
                 @('tete 1 et une zone', { Set-TmModeSettings 'une-tete'; $script:PatternTables['A>0|std'].D.Remove('0.3') }, 'tête 0, cylindres 65-79 ; tête 1'))) {
    $script:WrRun = $null; Set-TiCase $tmCases[0] 'valable'; . $c[1]; $w = ''; if ($c[2]) { $w = " (sans table : $($c[2]))" }
    $p = Get-WritePlan; $g = @(@($p.Segs) | Where-Object { [string]$_.K -ceq 'pattern' }); $ln = [string](@(Get-WrPlanLines $p 'slow') | Where-Object { [string]$_.K -ceq 'target' } | ForEach-Object { $_.T })
    if ($g.Count -ne 1 -or [string]$g[0].T -cne "table par motif pour le lecteur 0$tiSi$w" -or [string]$g[0].S -cne $(if ($w) { 'table par motif incomplète' } else { 'table par motif si possible' }) -or -not $ln.EndsWith(" ; table par motif pour le lecteur 0$tiSi$w.")) { $b += "$($c[0]), annonce : « $ln », « $($g[0].S) »" }
    # Decision rejouee : flux prepare remplace par un petit fichier
    $fT = Join-Path $here 'flux-essai.scp'; [System.IO.File]::WriteAllText($fT, 'x'); Set-Item function:Save-PatternFlux { return (Join-Path $here 'flux-essai.scp') }
    $script:WrRun = @{ Sel = @{ Title = 'Essai'; DiskNo = 0; DiskTot = 0 }; Start = (Get-Date); Drive = 'A'; Target = '0'; Last = $null }
    $q = Get-PatternPlan ([string]$tmCases[0].Img) $true @{ Src = 'A'; Tgt = '0'; Fam = 'std' } '0' @{} $null @{ Post = $true } @(0, 1) '' @() 'hfreq'
    $script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }; $script:LastCheck = @{ Level = 0; Measured = 160; Healthy = 160; Short = '160/160'; Score = $null; ScoreLvl = 0; Rewrites = 0; Map = @{}; Pat = 70; PatN = 70 }
    $script:WrResult = Get-WrResult $script:WrRun; $script:FkLog.Clear(); [void](Export-WrReport (Join-Path $here 'rapport.txt')); $rp = [string](@($script:FkLog | Where-Object { [string]$_ -match 'table par motif' }) -join '|')
    if (-not $q.On -or [string]$script:WrResult.PatT -cne "table par motif : 70 piste(s)$w" -or -not ([string]$script:WrResult.Text).Contains(" ; table par motif : 70 piste(s)$w. Contrôle : ") -or -not $rp.EndsWith("table par motif : 70 piste(s)$w")) { $b += "$($c[0]), fin : $($q.On) $($q.Text), « $($script:WrResult.Text) », « $rp »" }
    if ($q.Hold) { $q.Hold.Dispose() }; $script:PatternPlan = $null; $script:WrRun = $null; $script:WrResult = $null; $script:LastCheck = $null; if (Test-Path -LiteralPath $fT) { Remove-Item -LiteralPath $fT -Force }
}
Set-TiCase $tmCases[0] 'valable'; Set-TmModeSettings 'une-tete'; $script:Lang = 'en'; $g = [string](@((Get-WritePlan).Segs) | Where-Object { [string]$_.K -ceq 'pattern' } | ForEach-Object { $_.T }); $script:Lang = 'fr'; if ($g -cne "pattern table for drive 0$tiSiE (without a table: head 1)") { $b += "anglais : « $g »" }
Chk 'T13' ($b.Count -eq 0) "table partielle : tetes ou cylindres sans table nommes a l annonce, a l ecran de fin et au rapport ; table complete : textes d avant ; ecarts : $(if ($b.Count) { $b -join ' | ' } else { 'aucun' })"
}

"=== bilan logic-table-motif-interface : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
