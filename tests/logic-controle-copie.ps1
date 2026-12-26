param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2, etape 4 (groupe « controle de la copie ») : restauration en copie de flux, copie comparee a l original.
#  A   constantes (040) : ContentSpliceWinNs, ContentSpliceMinAnchors, ScpIdxJoinTolAlignNs, FluxSpliceOn.
#  S   (b) a travers l index : vraie Compare-TrackSplice (170, ScpStats.SpliceDiff de 030) sur des pistes MFM fabriquees
#      (gap d octets 0x4E, synchro 0x4489 0x4489, donnees a graine fixe, cellule de 2 000 ns, sans bruit) : copie
#      identique (decalage nul), glissements de +1, +3, +7, -1, -3, -7 cellules a l index vus, index de la copie lu
#      ailleurs (decalage du contenu de -0,6 et +0,6 ms, signe et valeur), piste a zones de vitesse decalee (+5 % sur
#      l original, +4,5 % sur la copie, autour de l index) non differente, non comparable (un tour).
#  C   vraie Add-ContentSpliceCheck (170) sur des fichiers SCP ecrits par le test : (a) et (b) ; piste a zones de
#      l original (Rep.ZoneRef) sans (a) ; piste ignoree, absente de l original, original instable ; vraies
#      Set-ContentVerdicts, Get-ContentSpliceLines, Get-ContentVerdict, Get-ContentCmpSummary.
#  J   A4, tolerance du raccord recopie (vraies Set-ScpTrackPost, Get-ScpJoinRef, Get-ScpJoinTol, Get-ScpZoneOoc, 190) sur
#      des tours fabriques (500 intervalles de 4 000 ns a chaque bout, donnees au milieu) : plages de l original, copie
#      au raccord a la meme place, copie decalee de 60 us (calee : toleree ; sans le decalage : comptee), sans decalage
#      mesure (comme sans la regle), trou commence 10 us avant la plage (tolere) et 22 us avant (compte), plus de 12 hors
#      classe (rien de tolere), garde G6 (grappe lointaine comptee).
#  W   vraie Invoke-WriteCheckAnalysis (170) en restauration (vraies Start-ContentRef, Read-ScpFile -JoinRef, garde de la
#      tolerance) : raccord recopie tolere, piste glissee et piste au contenu different critiques, lignes du journal, ordre
#      (comparaison et tolerance avant les zones), lignes differees jusqu a la passe suivante ; sans Rep.JoinRef : raccord
#      compte ; ecriture ordinaire (sans original) : chemin d avant.
#  P   A2 : vraie Get-FluxSplicePlan (190, ScpSplice.Plan de 030) : points, pistes dont l index tombe dans des donnees,
#      pistes a risque, fichier sans index, a un tour, absent ; resultat garde pour le meme fichier.
#  R   A2 : vraie Complete-RestoreRead (300) : pistes a verifier (SpliceWarn) et ligne du journal (FluxSpliceOn faux et
#      vrai), vraie Write-RestoreReport (lignes « Fin d'ecriture » et « Regles »).
#  F   vraie Finish-Restore (300, Get-RestoreFluxDetail, Get-RestoreWeakOrigin) : ordre des verdicts (echec > « a
#      verifier » > « reussie avec reserve » > reussie), textes 4.f (corrige), 4.g, cas A et B (B2), en francais et en
#      anglais.
#  L   12.15 rc3 : piste deja au-dela du jitter « bon » dans la source d une copie de flux (vraies Get-SrcLimitNoRewrite,
#      Invoke-WriteCheckAnalysis, Complete-WriteCheck, Complete-RestoreRead, Set-RestoreRepRules, Finish-Restore) : source a
#      119 ns, inchangee ; a 121 ns, copie saine et proche, aucune reecriture ; avec erreurs ou a plus de 15 ns de la source,
#      une ; contenu different, passes habituelles (hors restauration aussi, et sans declencher le garde-fou de plus de la
#      moitie des pistes : L13, L14) ; image IPF ou ADF (aucun jitter de source), inchangee ; piste
#      regularisee exclue ; journal, bilan, ecran de fin, anglais.
#  T   textes : D8-e (Get-ContentCheckText d une ecriture d image, inchange par ailleurs) en francais et en anglais.
#  Cloture de l etape 4 : C10 a C12, fenetre du point de fin d ecriture (vraies Get-ContentSpliceWin, Add-ContentSpliceCheck,
#      Set-ContentVerdicts, Get-ContentSpliceLines : (a) ecarte la fenetre, difference de (a) seule = constat, glissement
#      (b) toujours reecrit) ; F13 corrige (ligne « Fin d'ecriture » sans moitie vide, « Regles » selon la comparaison faite) ;
#      F14, etape 7 de la barre (vraie Start-RestoreCompare) ; F15, ecran d echec de pistes seulement glissees.
#  Etape 5 (restes de l etape 4) : C13/C14 paire de zones -5 % / +5 % loin de l index (vraies Compare-TrackSplice et
#      Add-ContentSpliceCheck) et contre-epreuve (meme copie abimee pres de l index : differente) ; W7 pistes critiques
#      et hors norme de l original (vraie Set-RestoreRepRules) jamais faibles au controle ; R4/R5 ligne 4.b selon la
#      comparaison prevue (vraie Test-RestoreCmpPlanned) ; F3/F12 texte 4.f (pistes comparees seulement autour de
#      l index dites a part) ; F13/F16 pistes non controlees citees dans « Fin d'ecriture » ; F7b/F11b conseil « machine
#      d'origine » dit une fois ; F17 Get-RestoreWeakOrigin sans les branches « critique » et « hors norme » ; V1 a V3
#      vraie Complete-WriteCheck (LastCheck.Cmp, WeakEnd) apres la vraie Invoke-WriteCheckAnalysis, puis vraie
#      Finish-Restore : copie glissee sur une piste, copie identique, pistes restees faibles au raccord de l original.
#  Etape 7 (restes de l etape 5) : C13b zones -5 % / +5 % a 2 ms de part et d autre de l index (dans la fenetre de (b)) :
#      copie a +-4,5 % et copie sans zones non differentes, copie abimee pres de l index differente ; F3b texte 4.f sans
#      piste comparee sur le tour entier (francais, anglais).
#  Etape 10 (12.15 rc3) : N, piste hors norme de l original (vraies Complete-RestoreRead, Set-RestoreRepRules) comparee quand
#      meme (glissee : reecrite ; identique ; hors classe perdus sur la copie ; abimee), non comparable : jamais saine, citee
#      partout, « a verifier » ; pistes non formatees a part ; intervalle juste hors de sa classe (vraies Get-SnappedFlux,
#      Compare-ContentRefs, Compare-TrackSplice) ; raccord recopie sans repere (vraie Set-ContentJoinTolGuard) ; piste
#      faible et differente nommee une fois (vraie Complete-WriteCheck) ; « Regles » : pistes comparables. W2, W7, F3, F4 et
#      F12 : attendus changes. F18, cas A : texte selon ce que la comparaison a vu, etape du controle en avertissement ;
#      F19, reglage du point de fin d ecriture decoche : conseil de le cocher, pistes sans espace vide sur, faibles et
#      melangees ; F20, duree du rapport et attente du changement de disquette. F7, F7b et V3 : attendus changes.
#      Cloture : N2, texte de l ecran (piste non comptee) ; N2b, N2c, difference pres des endroits irreguliers de l original :
#      citee partout ; N7e, glissement reparti sur deux intervalles eloignes ; N10c, pistes non comptees et differentes ;
#      F21, comparaison non faite et piste hors norme ; F19 : pas de conseil de cocher sans ecart a travers l index.
# Donnees fabriquees seulement (lecteur « ALPHA ») ; bloc C# ScpStats de 030 copie tel quel ; aucun gw, aucune fenetre.
# Non couvert ici : les captures reelles (rejeu hors depot), l ecriture du bloc WRSP (etape 5), une vraie passe de
# reecriture avant Complete-WriteCheck (V3 pose Round et Max apres l analyse).
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
function Get-CcAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$cs = @((Get-CcAst (Join-Path $mods '030-csharp.ps1')).FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine($cs[0].Extent.Text)
$srcFn = @{}
foreach ($fd in (Get-CcAst (Join-Path $mods '190-fn-qualite-alignement.ps1')).FindAll({ param($x) $x -is $tFn }, $false)) {
    if ($fd.Name -match '^(Read-Scp|Set-Scp|Get-Scp|Test-Scp|Find-Scp|Undo-Scp|Get-FluxSplicePlan$|Get-TrackMetrics$|Get-TrackScore$|Get-HealthLevel$)') { [void]$sb.AppendLine($fd.Extent.Text); $srcFn[$fd.Name] = $fd.Extent.Text }
}
$want = @{
    '150-fn-pistes-densite.ps1' = @('Get-TrackKeyOrder', 'Sort-TrackKeys', 'Format-TrackList', 'Get-TSpecExtras', 'Get-TrackGroups')
    '230-fn-calib-courbe.ps1'   = @('Format-CylList')
    '192-fn-marge-flux.ps1'     = @('Get-ScpRevTable', 'Read-ScpTrackRevs')
    '170-fn-controle-ecriture.ps1' = @('Test-RepFakeIndex', 'Test-SrcOverErr', 'Set-CopyUnstable', 'Merge-RepRetries', 'Get-TargetStrictKeys', 'Set-RepZoneVerdicts',
        'Invoke-WriteCheckAnalysis', 'Set-ContentJoinTolGuard', 'Test-ContentSpliceApplies', 'Test-ContentRefApplies', 'Get-ContentRefArgs', 'Start-ContentRef', 'Get-ContentRef', 'Get-FluxTrimmed', 'Get-FluxIndexAt',
        'Get-FluxSegments', 'Get-ContentEdgeWin', 'Compare-TrackContent', 'Add-ContentCheck', 'Get-SpliceTailCount', 'Get-SpliceShiftNs', 'Get-SpliceJoinShiftNs', 'Compare-TrackSplice', 'Get-ContentSpliceExcl',
        'Test-ContentOrigUnstable', 'Add-ContentSpliceCheck', 'Get-ContentSpliceLines', 'Get-ContentCmpSummary', 'Get-ContentCheckText', 'Set-ContentVerdicts',
        'Test-RepIgnored', 'Get-RepUncompared', 'Get-SnappedFlux', 'Test-SnapPlace', 'Get-ContentOverWins', 'Compare-ContentRefs', 'Get-SpliceCell', 'Get-SpliceSnapPair', 'Test-ContentOrigIndexSame',   # 12.15 rc3
        'Get-ContentVerdict', 'Get-ContentDiffCounts', 'Get-ContentSpliceWin', 'Get-SlipNoRewrite',   # 12.15 rc2 (etape 5) : une reecriture au plus pour un decalage seul
        'Get-SrcLimitNoRewrite',                             # 12.15 rc3 : cas L
        'Complete-WriteCheck', 'Get-TargetStrictText', 'Get-TargetAsymWarn', 'Get-WriteZoneCount', 'Get-WriteHeadFixText', 'Get-CheckTrackMap', 'Set-ContentOff')   # etape 5 (restes de l etape 4) : cas V
    '300-fn-restauration.ps1'   = @('Complete-RestoreRead', 'Set-RestoreRepRules', 'Get-RestoreEdgeGroup', 'Finish-Restore', 'Write-RestoreReport', 'Get-RestoreKeepCyls',
        'Get-RestoreFluxDetail', 'Get-RestoreWeakOrigin', 'Start-RestoreCompare', 'Get-RestoreSpliceView', 'Update-RestoreSpliceWarn',   # 12.15 rc2 (etape 5) : points ecrits
        'Get-RestoreNotComparedText', 'Get-RestoreNotCountedText', 'Get-RestoreRegularInfo', 'Get-RegularPrecText',   # 12.15 rc3
        'Test-RestoreCmpPlanned', 'Get-RestoreUncheckedText')   # etape 5 (restes de l etape 4) : ligne 4.b, pistes non controlees
    '270-fn-calib-complete.ps1' = @('Format-CalDuration')   # 12.15 rc2 (D6) : duree du rapport
}
foreach ($mf in @($want.Keys)) {
    $ast = Get-CcAst (Join-Path $mods $mf)
    foreach ($nm in $want[$mf]) {
        $fd = @($ast.FindAll({ param($x) $x -is $tFn -and $x.Name -eq $nm }, $false))
        if ($fd.Count -ne 1) { throw "fonction $nm introuvable dans $mf" }
        [void]$sb.AppendLine($fd[0].Extent.Text); $srcFn[$nm] = $fd[0].Extent.Text
    }
}
foreach ($st in (Get-CcAst (Join-Path $mods '040-etat-formats.ps1')).EndBlock.Statements) {
    if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and $st.Left.Extent.Text -match '^\$script:(Scp|ContentCheck|ContentSplice|ContentSure|ContentOff|FluxSplice|RestoreStd|RestoreEdge|HealthErrOk|SrcJitter|NoSignal|ScoreAsymK|StabFallbackOk)') { [void]$sb.AppendLine($st.Extent.Text) }
}
$gen = Join-Path $here 'gen-controle-copie.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$script:RLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:RLog.Add($text) }
function Add-UiTiming([string]$what, [double]$ms) { }
function Format-UiNum([double]$v, [string]$fmt) { return $v.ToString($fmt) }
. $gen
Remove-Item -LiteralPath $gen -Force
$script:JitterOk = 120.0; $script:JitterWatch = 250.0; $script:JitterStdOk = 120.0; $script:JitterStdWatch = 250.0; $script:ScpPostFail = $null
$script:DriveReg = $null; $script:UiMarks = $null; $chkTime = $null
"logic-controle-copie : $Wt ; $($PSVersionTable.PSEdition) $($PSVersionTable.PSVersion)"

'--- A : constantes'
Chk 'A1b' ([double]$script:ContentSpliceWrspMarginNs -eq 500000) "ContentSpliceWrspMarginNs $($script:ContentSpliceWrspMarginNs) (500 000 : marge de la fenetre du point de fin d ecriture)"
Chk 'A1' ([double]$script:ContentSpliceWinNs -eq 6000000 -and [int]$script:ContentSpliceMinAnchors -eq 1 -and [double]$script:ScpIdxJoinTolAlignNs -eq 20000 -and $script:FluxSpliceOn -eq $true -and $script:ContentCheckOn -eq $true) "ContentSpliceWinNs $($script:ContentSpliceWinNs) (6 000 000), ContentSpliceMinAnchors $($script:ContentSpliceMinAnchors) (1), ScpIdxJoinTolAlignNs $($script:ScpIdxJoinTolAlignNs) (20 000), FluxSpliceOn $($script:FluxSpliceOn) (vrai depuis l etape 5 de la 12.15 rc2 : reglage fluxSplice coche par defaut), ContentCheckOn $($script:ContentCheckOn)"

# ---------------------------------------------------------------- pistes MFM fabriquees (comme logic-csharp-raccord)
# Une piste est une suite de longueurs d intervalles en cellules (2, 3 ou 4) ; segments qui commencent par une cellule vide
# et finissent sur une transition. Aucune synchro par hasard dans les donnees (jamais 4, 3, 4).
$script:Rnd = New-Object System.Random 1215
$script:GapBlk = [int[]]@(3, 3, 3, 2, 2, 3)
$script:SyncK = [int[]]@(2, 4, 3, 4, 3, 2, 4, 3, 4, 3)
function New-CcGap([int]$blocks) { return , ([int[]]($script:GapBlk * $blocks)) }
function New-CcZeros([int]$blocks) { return , ([int[]](@(2) * (8 * $blocks))) }
function New-CcData([int]$cells) {
    $l = New-Object 'System.Collections.Generic.List[int]'; $s = 0
    while ($cells - $s -ge 6) {
        $k = $script:Rnd.Next(2, 5)
        if ($k -eq 4 -and $l.Count -ge 2 -and $l[$l.Count - 1] -eq 3 -and $l[$l.Count - 2] -eq 4) { $k = $script:Rnd.Next(2, 4) }
        $l.Add($k); $s += $k
    }
    $r = $cells - $s
    if ($r -eq 1) { $last = $l[$l.Count - 1]; if ($last -lt 4) { $l[$l.Count - 1] = $last + 1 } else { $l[$l.Count - 1] = 3; $l.Add(2) } }
    elseif ($r -eq 5) { $l.Add(2); $l.Add(3) }
    elseif ($r -ge 2) { $l.Add($r) }
    return , $l.ToArray()
}
function Join-Cc([object[]]$parts) { $l = New-Object 'System.Collections.Generic.List[int]'; foreach ($p in $parts) { $l.AddRange([int[]]$p) }; return , $l.ToArray() }
function Get-CcSum([int[]]$k) { [long]$s = 0; foreach ($v in $k) { $s += $v }; return $s }
function Split-Cc([int[]]$k, [int]$cells) {
    $s = 0; $i = 0
    while ($i -lt $k.Length -and $s -lt $cells) { $s += $k[$i]; $i++ }
    $a = New-Object int[] $i; [array]::Copy($k, 0, $a, 0, $i)
    $b = New-Object int[] ($k.Length - $i); [array]::Copy($k, $i, $b, 0, $k.Length - $i)
    return @(, $a) + @(, $b)
}
function ConvertTo-CcNs([int[]]$k, [double]$cell, [double]$fac = 1.0, [double]$z0 = -1, [double]$z1 = -1) {
    # Intervalles en ns (pas de 25 ns) ; $fac applique aux intervalles qui commencent avant $z1 cellules ou apres $z0
    # cellules (zone autour de l index), sinon facteur 1
    $o = New-Object int[] $k.Length; $c = 0
    for ($i = 0; $i -lt $k.Length; $i++) {
        $f = 1.0; if ($z0 -ge 0 -and ($c -lt $z1 -or $c -ge $z0)) { $f = $fac }
        $o[$i] = [int]([math]::Round($k[$i] * $cell * $f / 25.0) * 25); $c += $k[$i]
    }
    return , $o
}
function New-CcRevs([int[]]$k, [int]$n, [double]$cell = 2000, [double]$fac = 1.0, [double]$z0 = -1, [double]$z1 = -1) {
    # Tours @{ Flux ; DurNs } (Read-ScpTrackRevs, 192), memes intervalles a chaque tour
    $l = New-Object 'System.Collections.Generic.List[object]'
    for ($r = 0; $r -lt $n; $r++) { $f = ConvertTo-CcNs $k $cell $fac $z0 $z1; $l.Add(@{ Flux = $f; DurNs = [double](Get-CcSum $f) }) }
    return , $l
}
function New-CcSlip([int[]]$k, [int]$n, [int]$revs) {
    # Copie dont les tours 1 et suivants commencent par une jonction decalee de $n cellules (logic-csharp-raccord, D2)
    $l = New-Object 'System.Collections.Generic.List[object]'
    for ($r = 0; $r -lt $revs; $r++) {
        $c = [int[]]$k.Clone()
        if ($r -gt 0 -and $n -gt 0) { $c[0] += $n }
        elseif ($r -gt 0 -and $n -lt 0) {
            $rem = -$n; $i = 0
            while ($rem -ge $c[$i]) { $rem -= $c[$i]; $i++ }
            $t = New-Object int[] ($c.Length - $i); [array]::Copy($c, $i, $t, 0, $t.Length); $t[0] -= $rem; $c = $t
        }
        $f = ConvertTo-CcNs $c 2000
        $l.Add(@{ Flux = $f; DurNs = [double](Get-CcSum $f) })
    }
    return , $l
}
function Get-CcFlux($revs) { return @(foreach ($x in $revs) { , ([int[]]$x.Flux) }) }
function Write-CcScp([string]$path, $tracks, [int]$revs, [int]$flags = 1) {
    # SCP minimal : $tracks : numero de piste -> liste de $revs tableaux d intervalles en ns ; drapeau d index $flags
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 0x53; $hd[1] = 0x43; $hd[2] = 0x50; $hd[5] = [byte]$revs; $hd[8] = [byte]$flags
    $bw.Write($hd)
    $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $offs[[int]$tn] = [int]$ms.Position
        $list = @($tracks[$tn])
        $bw.Write([byte[]]@(0x54, 0x52, 0x4B, [byte]$tn))
        [int]$doff = 4 + 12 * $revs
        for ($r = 0; $r -lt $revs; $r++) {
            $f = [int[]]$list[$r]; $t = [long]0; foreach ($v in $f) { $t += $v }
            $bw.Write([uint32]($t / 25)); $bw.Write([uint32]$f.Length); $bw.Write([uint32]$doff)
            $doff += 2 * $f.Length
        }
        for ($r = 0; $r -lt $revs; $r++) {
            $f = [int[]]$list[$r]; $b = New-Object 'byte[]' (2 * $f.Length)
            for ($i = 0; $i -lt $f.Length; $i++) { $v = [int]($f[$i] / 25); $b[2 * $i] = [byte]($v -shr 8); $b[2 * $i + 1] = [byte]($v -band 255) }
            $bw.Write($b)
        }
    }
    $bw.Flush(); $d = $ms.ToArray(); $bw.Dispose()
    foreach ($slot in @($offs.Keys)) { [array]::Copy([BitConverter]::GetBytes([uint32]$offs[$slot]), 0, $d, 16 + 4 * $slot, 4) }
    [System.IO.File]::WriteAllBytes($path, $d)
}

# Pistes du plan (comme logic-csharp-raccord, P) : tour de 24 000 cellules
$G = 150
$D = 24000 - 16 * $G - 32
$trk = @{}
for ($tn = 0; $tn -le 5; $tn++) { $trk[$tn] = Join-Cc @((New-CcGap 75), $script:SyncK, (New-CcData $D), (New-CcGap 75)) }
$dat6 = Split-Cc (New-CcData $D) 9000
$trk[6] = Join-Cc @($dat6[1], (New-CcGap $G), $script:SyncK, $dat6[0])
$trk[7] = Join-Cc @((New-CcZeros 100), (New-CcGap $G), $script:SyncK, (New-CcData ($D - 3200)), (New-CcZeros 100))
$dat8 = Split-Cc (New-CcData (24000 - 32)) 11000
$trk[8] = Join-Cc @($dat8[1], $script:SyncK, $dat8[0])
$secs = @(); for ($s = 0; $s -lt 6; $s++) { $secs += , (Join-Cc @($script:SyncK, (New-CcData 3200), (New-CcZeros 2))) }
$s3 = Split-Cc $secs[2] 1600
$trk[9] = Join-Cc @($s3[1], $secs[3], $secs[4], $secs[5], (New-CcGap $G), $secs[0], $secs[1], $s3[0])
$trk[10] = Join-Cc @((New-CcGap 75), $secs[0], $secs[1], $secs[2], $secs[3], $secs[4], $secs[5], (New-CcGap 75))
$planNs = @{}
foreach ($tn in @($trk.Keys)) { $f = ConvertTo-CcNs $trk[$tn] 2000; $planNs[$tn] = @($f, $f, $f) }

'--- S : (b) a travers l index (vraie Compare-TrackSplice)'
$k6 = $trk[6]
$o6 = New-CcRevs $k6 3
$s1 = Compare-TrackSplice $o6 (New-CcRevs $k6 3)
Chk 'S1' ($null -ne $s1 -and $s1.DataMiss -eq 0 -and $null -ne $s1.ShiftNs -and [double]$s1.ShiftNs -eq 0 -and $s1.Pairs -eq 2) "copie identique (index dans les donnees) : $($s1.DataMiss) bloc different, decalage du contenu $($s1.ShiftNs) ns (0), $($s1.Pairs) paires de tours (2)"
$s2 = @(); foreach ($n in @(1, 3, 7, -1, -3, -7)) { $x = Compare-TrackSplice $o6 (New-CcSlip $k6 $n 3); $s2 += , @($n, $x) }
Chk 'S2' (@($s2 | Where-Object { $null -ne $_[1] -and $_[1].DataMiss -gt 0 }).Count -eq 6) "glissements a l index de +1, +3, +7, -1, -3, -7 cellules : vus ($(@($s2 | ForEach-Object { if ($null -eq $_[1]) { "$($_[0]) : non comparable" } else { "$($_[0]) : $($_[1].DataMiss) bloc(s)" } }) -join ' ; '))"
$sp = Split-Cc $k6 300; $cR = Get-CcSum $sp[0]
$s3a = Compare-TrackSplice $o6 (New-CcRevs (Join-Cc @($sp[1], $sp[0])) 3)
$tot6 = Get-CcSum $k6; $sq = Split-Cc $k6 ($tot6 - 300); $cL = $tot6 - (Get-CcSum $sq[0])
$s3b = Compare-TrackSplice $o6 (New-CcRevs (Join-Cc @($sq[1], $sq[0])) 3)
$e3a = -2000.0 * $cR; $e3b = 2000.0 * $cL
Chk 'S3' ($null -ne $s3a -and $null -ne $s3b -and $s3a.DataMiss -eq 0 -and $s3b.DataMiss -eq 0 -and [math]::Abs([double]$s3a.ShiftNs - $e3a) -le 50 -and [math]::Abs([double]$s3b.ShiftNs - $e3b) -le 50) "index de la copie lu $cR cellules plus loin dans le contenu : decalage $($s3a.ShiftNs) ns ($e3a : contenu plus tot sur la copie) ; $cL cellules plus tot : $($s3b.ShiftNs) ns ($e3b) ; aucun bloc different ($($s3a.DataMiss), $($s3b.DataMiss))"
$zEnd = $tot6 - 1500
$oZ = New-CcRevs $k6 3 2000 1.05 $zEnd 1500
$s4 = Compare-TrackSplice $oZ (New-CcRevs $k6 3 2000 1.045 $zEnd 1500)
$s4s = Compare-TrackSplice $oZ (New-CcSlip $k6 3 3)
Chk 'S4' ($null -ne $s4 -and $s4.DataMiss -eq 0 -and $null -ne $s4s) "zones de vitesse decalee autour de l index (+5 % sur 3 ms de l original, +4,5 % sur la copie) : $($s4.DataMiss) bloc different (0) ; meme original, copie sans zone et glissee de 3 cellules : $(if ($s4s) { "$($s4s.DataMiss) bloc(s)" } else { 'non comparable' }) (constat)"
$one = New-Object 'System.Collections.Generic.List[object]'; $one.Add($o6[0])
$s5 = @((Compare-TrackSplice $o6 $one), (Compare-TrackSplice $one $o6), (Compare-TrackSplice $o6 (New-CcRevs $k6 3 1000)))
Chk 'S5' (@($s5 | Where-Object { $null -ne $_ }).Count -eq 0) 'non comparable ($null) : copie a un tour, original a un tour, haute densite'
# S6 : decalage AVANT l index (Get-SpliceJoinShiftNs, A4) : copie ecrite de l index, 10 intervalles de 2 cellules de plus
# avant l index (ecart de vitesse) : contenu de la fin du tour 40 us plus tot sur la copie, debut du tour aligne
$k6f = Join-Cc @($k6, ([int[]](@(2) * 10)))
$d6a = Get-SpliceJoinShiftNs $o6 (New-CcRevs $k6f 3)
$s6a = Compare-TrackSplice $o6 (New-CcRevs $k6f 3)
$d6b = Get-SpliceJoinShiftNs $o6 (New-CcRevs (Join-Cc @($sq[1], $sq[0])) 3)
$d6c = Get-SpliceJoinShiftNs $o6 $one
Chk 'S6' ($null -ne $d6a -and [double]$d6a -eq -40000 -and $null -ne $d6b -and [math]::Abs([double]$d6b - $e3b) -le 50 -and $null -eq $d6c) "decalage avant l index : $d6a ns (-40 000 ; (b), pris a travers l index : $(if ($s6a) { $s6a.ShiftNs } else { 'non comparable' })) ; index de la copie $cL cellules plus tot : $d6b ns ($e3b, tour suivant de la copie lu) ; copie a un tour : $(if ($null -eq $d6c) { 'nul' } else { $d6c })"

'--- C : vraie Add-ContentSpliceCheck sur des fichiers SCP'
# Original : 0 (index dans les donnees), 1 (zones autour de l index), 2 (identique), 3 (ignoree), 5 (original instable :
# chaque tour different) ; copie : 0 glissee de 3 cellules, 1 a zones de +4,5 %, 2 et 3 identiques, 4 (absente de l original),
# 5 identique au tour 0
$fO = Join-Path $here 'cc-original.scp'; $fC = Join-Path $here 'cc-copie.scp'
$k2 = $trk[9]; $k3 = $trk[8]
$u5 = @(foreach ($r in 0..2) { $c = [int[]]$k2.Clone(); for ($i = 3000 + 900 * $r; $i -lt 3060 + 900 * $r; $i++) { $c[$i] = 2 + (($c[$i] - 1) % 3) }; , (ConvertTo-CcNs $c 2000) })
Write-CcScp $fO @{ 0 = (Get-CcFlux $o6); 1 = (Get-CcFlux $oZ); 2 = (Get-CcFlux (New-CcRevs $k2 3)); 3 = (Get-CcFlux (New-CcRevs $k3 3)); 5 = $u5 } 3
Write-CcScp $fC @{ 0 = (Get-CcFlux (New-CcSlip $k6 3 3)); 1 = (Get-CcFlux (New-CcRevs $k6 3 2000 1.045 $zEnd 1500)); 2 = (Get-CcFlux (New-CcRevs $k2 3)); 3 = (Get-CcFlux (New-CcRevs $k3 3)); 4 = (Get-CcFlux (New-CcRevs $k3 3)); 5 = @($u5[0], $u5[0], $u5[0]) } 3
$script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' }
function New-CcRep([string]$copy, $keys, [int]$max = 0) {
    $st = @{}; $tr = Read-ScpFile $copy
    foreach ($k in $keys) { $tn = Get-TrackKeyOrder $k; if ($tr.ContainsKey($tn)) { $st[$k] = Get-TrackMetrics $tr[$tn] } }
    $rep = @{ Round = 0; Max = $max; Scps = @($copy); State = $st; Ignore = @{}; EraseMode = 'hfreq'; Base = @(); ReadOpts = @(); UserTSpec = ''; SpliceRef = $fO }
    Start-ContentRef $rep
    return $rep
}
$keysC = @('0.0', '0.1', '1.0', '1.1', '2.0', '2.1')
$repC = New-CcRep $fC $keysC
$repC.ZoneRef = @{ '0.1' = @{ Zones = @() } }; $repC.Ignore = @{ '1.1' = $true }
Chk 'C1' ($repC.Content -and [string]$repC.Content.Orig -ceq $fO -and (Test-ContentSpliceApplies $repC)) "vraie Start-ContentRef en restauration : comparaison a l original posee (Rep.SpliceRef), sans gw convert"
Add-ContentSpliceCheck $repC $keysC
$cc = $repC.Content
$cDesc = "Done $(@($cc.Done.Keys | Sort-Object | ForEach-Object { "$_=$($cc.Done[$_])" }) -join ',') ; Slip $(@($cc.Slip.Keys | Sort-Object | ForEach-Object { "$_=$($cc.Slip[$_])" }) -join ',') ; Excl $(@($cc.Excl.Keys | Sort-Object | ForEach-Object { "$_=$($cc.Excl[$_])" }) -join ',') ; Skip $(@($cc.Skip.Keys | Sort-Object) -join ',') ; Why '$($cc.Why)'"
Chk 'C2' (-not $cc.Why -and [int]$cc.Done['0.0'] -eq 0 -and [int]$cc.Slip['0.0'] -gt 0 -and [int]$cc.Done['1.0'] -eq 0 -and [int]$cc.Slip['1.0'] -eq 0) "piste glissee 0.0 : (a) sans difference (zone de l index ecartee), (b) differente ; piste identique 1.0 : ni (a) ni (b) ; $cDesc"
Chk 'C3' (-not $cc.Done.ContainsKey('0.1') -and $cc.Slip.ContainsKey('0.1') -and [int]$cc.Slip['0.1'] -eq 0) "piste a zones de l original (Rep.ZoneRef) : (a) non faite, (b) sans difference ($($cc.Slip['0.1']))"
Chk 'C4' ([string]$cc.Excl['1.1'] -ceq 'ign' -and $cc.Skip.ContainsKey('2.0') -and [string]$cc.Excl['2.1'] -ceq 'unst' -and -not $cc.Done.ContainsKey('2.1')) "piste ignoree 1.1 : exclue ('$($cc.Excl['1.1'])') ; 2.0 absente de l original : non comparable ; 2.1 dont l original change d un tour a l autre : exclue ('$($cc.Excl['2.1'])')"
$dC = @(Set-ContentVerdicts $repC $keysC)
$script:RLog.Clear()
$lC = @(Get-ContentSpliceLines $repC $keysC $dC $false)
$lCr = @(Get-ContentSpliceLines $repC $keysC $dC $true)
$vC = Get-ContentVerdict $repC
$smC = Get-ContentCmpSummary $repC
Chk 'C5' (($dC -join ',') -ceq '0.0' -and [string]$repC.State['0.0'].Content -ceq 'diff' -and [int]$repC.State['0.0'].Level -eq 2 -and [string]$repC.State['0.1'].Content -cne 'diff') "vraie Set-ContentVerdicts : pistes differentes « $($dC -join ',') » (0.0), etat critique ; piste a zones non differente"
$eC1 = "Contrôle de la copie : 1 piste(s) décalée(s) près de l'index par rapport à l'original : 0.0. La fin de l'écriture a laissé un décalage dans leurs données."
$eC2 = "Contrôle de la copie : 3 piste(s) non comparée(s) à l'original (contenu qui change d'une lecture à l'autre sur l'original, piste ignorée, ou sans repère commun avec l'original) : 1.1, 2.0, 2.1."
Chk 'C6' ($lC.Count -eq 2 -and [string]$lC[0] -ceq $eC1 -and [string]$lC[1] -ceq $eC2 -and [string]$lCr[0] -ceq ($eC1 + ' Ces pistes seront réécrites.')) "lignes du journal : « $($lC -join ' / ') » ; avec une passe suivante : « $($lCr[0]) »"
# Cloture de l etape 5 (attendu change) : 0.0, seulement decalee ((b) seule, sans point : SlipOnly), est citee a part
# dans le bilan court
Chk 'C7' ([string]$vC.Text -ceq " ; 1 piste(s) au contenu différent de l'original : 0.0" -and [int]$vC.Level -eq 3 -and [string]$vC.Short -ceq "1 piste(s) seulement décalée(s) près de l'index : 0.0" -and $smC -and (@($smC.Diff) -join ',') -ceq '0.0' -and $smC.Done.Count -eq $cc.Done.Count -and -not $smC.Why) "vraie Get-ContentVerdict : « $($vC.Text) », niveau $($vC.Level), bilan « $($vC.Short) » ; Get-ContentCmpSummary : Diff $(@($smC.Diff) -join ',')"
$repC2 = New-CcRep $fC @('0.0'); $repC2.SpliceRef = (Join-Path $here 'absent.scp'); Start-ContentRef $repC2
Add-ContentSpliceCheck $repC2 @('0.0')
$dC2 = @(Set-ContentVerdicts $repC2 @('0.0'))
Chk 'C8' ([string]$repC2.Content.Why -ne '' -and $dC2.Count -eq 0 -and (Get-ContentCheckText $repC2).StartsWith("Contrôle de la copie : comparaison du contenu à l'original non faite, ") -and @(Get-ContentSpliceLines $repC2 @('0.0') @() $false).Count -eq 0 -and [int](Get-ContentVerdict $repC2).Level -eq 0) "original illisible : comparaison non faite (« $(Get-ContentCheckText $repC2) »), aucune piste differente, aucune ligne de passe, verdict inchange"
$script:Restore = $null
$repC3 = @{ Round = 0; Max = 0; Scps = @($fC); State = @{}; Image = 'x.adf'; EraseMode = 'hfreq'; Base = @(); SpliceRef = $fO }
$script:ContentCheckOn = $false; Start-ContentRef $repC3; $script:ContentCheckOn = $true
$script:Restore = @{ Mode = 'flux' }; $repC4 = @{ Round = 0; Max = 0; Scps = @($fC); State = @{}; EraseMode = ''; Base = @(); ReadOpts = @(); SpliceRef = $fO }; Start-ContentRef $repC4
$repC5 = @{ Round = 0; Max = 0; Scps = @($fC); State = @{}; EraseMode = 'hfreq'; Base = @('--fake-index=300'); ReadOpts = @(); SpliceRef = $fO }; Start-ContentRef $repC5
$repC6 = @{ Round = 0; Max = 0; Scps = @($fC); State = @{}; EraseMode = 'hfreq'; Base = @(); ReadOpts = @(); SpliceRef = $null }; Start-ContentRef $repC6
Chk 'C9' ($null -eq $repC3.Content -and $null -eq $repC4.Content -and $null -eq $repC5.Content -and $null -eq $repC6.Content) 'comparaison a l original non posee : ContentCheckOn faux, effacement autre que haute frequence, index simule, sans original (Rep.SpliceRef)'
# Cloture de l etape 4 : fenetre du point de fin d ecriture (bloc WRSP). Plan fabrique (SplicePlan de 030) : point a
# PointNs, espace vide de ZoneLen cellules dont BeforeSync apres le point ; piste sans point, valeur WRSP nulle, piste hors
# des donnees : pas de fenetre
$spA = New-Object SplicePlan; $spA.Splice = 1000; $spA.Cell = 2000; $spA.PointNs = 30000000; $spA.ZoneLen = 1000; $spA.BeforeSync = 400
$spB = New-Object SplicePlan; $spB.Splice = 0; $spB.Cell = 2000; $spB.PointNs = 30000000; $spB.ZoneLen = 1000; $spB.BeforeSync = 400
$wP = Get-ContentSpliceWin @{ Tracks = @{ '0.0' = $spA; '0.1' = $spB; '1.0' = $spA }; Points = @('0.0', '0.1', '1.0'); Data = @('0.0', '0.1') }
Chk 'C10' ($wP.Count -eq 1 -and [double]$wP['0.0'].Ns0 -eq (30000000 - 600 * 2000 - 500000) -and [double]$wP['0.0'].Ns1 -eq (30000000 + 400 * 2000 + 500000) -and (Get-ContentSpliceWin $null).Count -eq 0) "vraie Get-ContentSpliceWin : fenetre de 0.0 de $($wP['0.0'].Ns0) a $($wP['0.0'].Ns1) ns (debut de l espace vide 1,2 ms avant le point, synchro 0,8 ms apres, 0,5 ms de marge) ; aucune pour une valeur WRSP nulle (0.1) ni pour une piste dont l index ne tombe pas dans des donnees (1.0)"
# Original : 0 et 1 = $k2 (index dans les donnees), 2 = $k6 ; copie : 0 = $k2 abimee pres du point (intervalles 3000 a 3059),
# 1 = $k2 abimee loin du point (5000 a 5059), 2 = $k6 glissee de 3 cellules a l index. Fenetres posees sur les trois pistes
# autour des intervalles 2900 a 3200 de $k2 (temps cumule de ses intervalles en ns)
$fO2 = Join-Path $here 'cc-original-wrsp.scp'; $fC2 = Join-Path $here 'cc-copie-wrsp.scp'
function Set-CcDamage([int[]]$k, [int]$i0) { $c = [int[]]$k.Clone(); for ($i = $i0; $i -lt $i0 + 60; $i++) { $c[$i] = 2 + (($c[$i] - 1) % 3) }; return , $c }
$o2 = New-CcRevs $k2 3
Write-CcScp $fO2 @{ 0 = (Get-CcFlux $o2); 1 = (Get-CcFlux $o2); 2 = (Get-CcFlux $o6) } 3
Write-CcScp $fC2 @{ 0 = (Get-CcFlux (New-CcRevs (Set-CcDamage $k2 3000) 3)); 1 = (Get-CcFlux (New-CcRevs (Set-CcDamage $k2 5000) 3)); 2 = (Get-CcFlux (New-CcSlip $k6 3 3)) } 3
$ns2 = ConvertTo-CcNs $k2 2000; $t29 = [double](Get-CcSum $ns2[0..2899]); $t32 = [double](Get-CcSum $ns2[0..3199])
$wC = @{ Ns0 = $t29; Ns1 = $t32 }
$script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' }
$keysW = @('0.0', '0.1', '1.0')
$repW = New-CcRep $fC2 $keysW; $repW.SpliceRef = $fO2; $repW.SpliceWin = @{ '0.0' = $wC; '0.1' = $wC; '1.0' = $wC }; Start-ContentRef $repW
$repN = New-CcRep $fC2 $keysW; $repN.SpliceRef = $fO2; Start-ContentRef $repN
Add-ContentSpliceCheck $repW $keysW; Add-ContentSpliceCheck $repN $keysW
$cw = $repW.Content; $cn = $repN.Content
$dW = @(Set-ContentVerdicts $repW $keysW); $dN = @(Set-ContentVerdicts $repN $keysW)
# Cloture de l etape 5 (constat bloquant de la relecture) : 0.1, abimee au milieu des donnees, loin du point et de l index,
# est DIFFERENTE (attendu change : l etape 4 la tenait pour un constat seul, WinOnly, et ne la reecrivait pas)
Chk 'C11' ($cw.Win.Count -eq 3 -and [int]$cn.Done['0.0'] -gt 0 -and [int]$cw.Done['0.0'] -eq 0 -and [int]$cw.Done['0.1'] -gt 0 -and [int]$cw.Slip['0.1'] -eq 0 -and ($dN -join ',') -ceq '0.0,0.1,1.0' -and ($dW -join ',') -ceq '0.1,1.0' -and -not $cw.WinOnly.ContainsKey('0.1') -and [int]$cw.WinRaw['0.1'] -gt 0 -and [string]$repW.State['0.1'].Content -ceq 'diff' -and [string]$repW.State['1.0'].Content -ceq 'diff') "copie abimee pres du point : (a) $($cn.Done['0.0']) bloc(s) sans fenetre, $($cw.Done['0.0']) avec ; abimee loin du point : (a) $($cw.Done['0.1']) (brut $($cw.WinRaw['0.1'])), (b) $($cw.Slip['0.1']) : differente ; glissee : (b) $($cw.Slip['1.0']), differente meme avec une fenetre ; differentes avec fenetres « $($dW -join ',') » (0.1,1.0), sans « $($dN -join ',') » (0.0,0.1,1.0)"
$lW = @(Get-ContentSpliceLines $repW $keysW $dW $true)
$eW = "Contrôle de la copie : contenu comparé à l'original sur 3 piste(s), à travers l'index compris. Différent sur 2 piste(s) : 0.1, 1.0. Ces pistes seront réécrites."
$script:Lang = 'en'; $lWe = @(Get-ContentSpliceLines $repW $keysW $dW $true); $script:Lang = 'fr'
# Cloture de l etape 5 : attendu change : plus de ligne de constat pour 0.1, differente ; une ligne pour les deux pistes
Chk 'C12' ($lW.Count -eq 1 -and [string]$lW[0] -ceq $eW -and ([string]$lWe[0]).StartsWith('Copy check: content compared with the original on 3 track(s)')) "lignes du journal : « $($lW -join ' / ') » ; anglais « $(if ($lWe.Count) { $lWe[0] }) »"
foreach ($p in @($fO2, $fC2)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
# C11b (cloture de l etape 5) : copie dont tout le contenu est decale de 40 intervalles (environ 240 us, comme le rejeu du
# 20/12/2026) par rapport a l index, a chaque tour, fenetre du point posee : 0.0 identique par ailleurs : (a) brut aux
# bords des parties comparees (WinRaw), (a) tolerant nul, (b) sans glissement : constat seul (WinOnly), non differente,
# ligne de constat ; 0.1 : meme decalage et abimee au milieu des donnees (intervalles 5000 a 5059) : differente
function Get-CcRot([int[]]$k, [int]$n) { $c = New-Object int[] $k.Length; [array]::Copy($k, $n, $c, 0, $k.Length - $n); [array]::Copy($k, 0, $c, $k.Length - $n, $n); return , $c }
$fO4 = Join-Path $here 'cc-original-decale.scp'; $fC4 = Join-Path $here 'cc-copie-decale.scp'
Write-CcScp $fO4 @{ 0 = (Get-CcFlux $o2); 1 = (Get-CcFlux $o2) } 3
Write-CcScp $fC4 @{ 0 = (Get-CcFlux (New-CcRevs (Get-CcRot $k2 40) 3)); 1 = (Get-CcFlux (New-CcRevs (Set-CcDamage (Get-CcRot $k2 40) 5000) 3)) } 3
$keysR = @('0.0', '0.1')
$repR = New-CcRep $fC4 $keysR; $repR.SpliceRef = $fO4; $repR.SpliceWin = @{ '0.0' = $wC; '0.1' = $wC }; Start-ContentRef $repR
Add-ContentSpliceCheck $repR $keysR
$cr = $repR.Content; $dR11 = @(Set-ContentVerdicts $repR $keysR)
$lR = @(Get-ContentSpliceLines $repR $keysR $dR11 $true)
$script:Lang = 'en'; $lRe = @(Get-ContentSpliceLines $repR $keysR $dR11 $true); $script:Lang = 'fr'
$eR = "Contrôle de la copie : sur 1 piste(s) écrite(s) avec la fin d'écriture placée dans un espace vide (0.0), quelques blocs diffèrent de l'original aux bords des parties comparées sur le tour entier, là où le contenu de la copie est décalé ; comparées en tenant compte de ce décalage, elles ont le contenu de l'original. Constat seul : ces pistes ne sont pas réécrites pour cela."
Chk 'C11b' (-not $cr.Why -and [int]$cr.WinRaw['0.0'] -gt 0 -and [int]$cr.Done['0.0'] -eq 0 -and [int]$cr.Slip['0.0'] -eq 0 -and [int]$cr.WinOnly['0.0'] -eq [int]$cr.WinRaw['0.0'] -and [string]$repR.State['0.0'].Content -cne 'diff' -and
    [int]$cr.Done['0.1'] -gt 0 -and -not $cr.WinOnly.ContainsKey('0.1') -and ($dR11 -join ',') -ceq '0.1' -and $lR.Count -ge 1 -and [string]$lR[0] -ceq $eR -and ([string]$lRe[0]).StartsWith('Copy check: on 1 track(s) written with the write end placed in an empty space (0.0)')) "contenu decale de 40 intervalles : (a) brut $($cr.WinRaw['0.0']), tolerant $($cr.Done['0.0']), (b) $($cr.Slip['0.0']), decalage $($cr.Shift['0.0']) ; abimee en plus : (a) $($cr.Done['0.1']) (brut $($cr.WinRaw['0.1'])) ; differentes « $($dR11 -join ',') » (0.1) ; lignes « $($lR -join ' / ') »"
# C11c (cloture de l etape 5) : vraie Compare-TrackContent : $edgeNs nul = resultat de toujours ; avec $edgeNs, copie
# identique : 0 ; contenu decale : moins de blocs que sans
$rt0 = Compare-TrackContent $o2[0] (New-CcRevs (Get-CcRot $k2 40) 3) 2000 ([double]$script:ContentCheckZoneNs) $wC
$rt1 = Compare-TrackContent $o2[0] (New-CcRevs (Get-CcRot $k2 40) 3) 2000 ([double]$script:ContentCheckZoneNs) $wC 0
$rt2 = Compare-TrackContent $o2[0] (New-CcRevs (Get-CcRot $k2 40) 3) 2000 ([double]$script:ContentCheckZoneNs) $wC 500000
$rt3 = Compare-TrackContent $o2[0] (New-CcRevs $k2 3) 2000 ([double]$script:ContentCheckZoneNs) $wC 500000
$ew = Get-ContentEdgeWin @{ F0 = 0.1; F1 = 0.95 } 10000000 100000000
Chk 'C11c' ($rt0 -and $rt1 -and [int]$rt1.Miss -eq [int]$rt0.Miss -and [int]$rt0.Miss -gt 0 -and $rt2 -and [int]$rt2.Miss -eq 0 -and $rt3 -and [int]$rt3.Miss -eq 0 -and [math]::Abs([double]$ew.F0 - 0.0) -lt 1e-9 -and [math]::Abs([double]$ew.F1 - 1.0) -lt 1e-9 -and
    $null -eq (Get-ContentEdgeWin $null 500000 1e8)) "Compare-TrackContent : decale, sans bords tolerants $(if ($rt0) { $rt0.Miss }) (meme compte avec 0 : $(if ($rt1) { $rt1.Miss })), avec $(if ($rt2) { $rt2.Miss }) ; identique avec $(if ($rt3) { $rt3.Miss }) ; fenetre elargie bornee au tour"
foreach ($p in @($fO4, $fC4)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
# C13/C14 (etape 5, reste de l etape 4 : S4/C3 completes) : piste $k6 (index dans les donnees) a deux zones de vitesse
# decalee LOIN de l index : -5 % des cellules 4 000 a 5 500, +5 % des cellules 16 000 a 17 500 (contenu decale entre les
# deux, realigne apres) ; copie a -4,5 % / +4,5 % aux memes places. Contre-epreuve : meme copie abimee pres de l index
# (60 intervalles a partir du 500e avant la fin, environ 3 ms avant l index : dans la fenetre de (b))
function ConvertTo-CcNsZ([int[]]$k, [double]$cell, $zones) {
    $o = New-Object int[] $k.Length; $c = 0
    for ($i = 0; $i -lt $k.Length; $i++) {
        $f = 1.0; foreach ($z in $zones) { if ($c -ge [double]$z[0] -and $c -lt [double]$z[1]) { $f = [double]$z[2] } }
        $o[$i] = [int]([math]::Round($k[$i] * $cell * $f / 25.0) * 25); $c += $k[$i]
    }
    return , $o
}
function New-CcRevsZ([int[]]$k, $zones, [int]$n = 3) {
    $l = New-Object 'System.Collections.Generic.List[object]'
    for ($r = 0; $r -lt $n; $r++) { $f = ConvertTo-CcNsZ $k 2000 $zones; $l.Add(@{ Flux = $f; DurNs = [double](Get-CcSum $f) }) }
    return , $l
}
$zFar = @(@(4000, 5500, 0.95), @(16000, 17500, 1.05)); $zFarC = @(@(4000, 5500, 0.955), @(16000, 17500, 1.045))
$kZd = Set-CcDamage $k6 ($k6.Length - 500)
$oZf = New-CcRevsZ $k6 $zFar
$s13 = Compare-TrackSplice $oZf (New-CcRevsZ $k6 $zFarC)
$s13d = Compare-TrackSplice $oZf (New-CcRevsZ $kZd $zFarC)
Chk 'C13' ($null -ne $s13 -and [int]$s13.DataMiss -eq 0 -and $null -ne $s13d -and [int]$s13d.DataMiss -gt 0) "zones -5 % / +5 % loin de l index, copie a -4,5 % / +4,5 % : (b) $(if ($s13) { "$($s13.DataMiss) bloc different (0), decalage $($s13.ShiftNs) ns" } else { 'non comparable' }) ; contre-epreuve, meme copie abimee pres de l index : $(if ($s13d) { "$($s13d.DataMiss) bloc(s) different(s)" } else { 'non comparable' }) (plus de 0)"
# C13b (12.15 rc2, etape 7, reste de l etape 5) : zones DANS la fenetre de (b) : -5 % sur les 1 000 dernieres cellules
# (2 ms avant l index) et +5 % sur les 1 000 premieres (2 ms apres) ; copie a -4,5 % / +4,5 % aux memes places : non
# differente. Copie sans zones : non differente non plus (comportement attendu : 5 % ne changent la classe d aucun
# intervalle ; le temps des zones est juge par leur verdict de zone, pas par (b)). Contre-epreuve : copie abimee pres de
# l index : differente
$tot6 = [int](($k6 | Measure-Object -Sum).Sum)
$zNear = @(@(($tot6 - 1000), $tot6, 0.95), @(0, 1000, 1.05)); $zNearC = @(@(($tot6 - 1000), $tot6, 0.955), @(0, 1000, 1.045))
$oZn = New-CcRevsZ $k6 $zNear
$s13b = Compare-TrackSplice $oZn (New-CcRevsZ $k6 $zNearC)
$s13n = Compare-TrackSplice $oZn (New-CcRevsZ $k6 @())
$s13x = Compare-TrackSplice $oZn (New-CcRevsZ $kZd $zNearC)
Chk 'C13b' ($null -ne $s13b -and [int]$s13b.DataMiss -eq 0 -and $null -ne $s13n -and [int]$s13n.DataMiss -eq 0 -and $null -ne $s13x -and [int]$s13x.DataMiss -gt 0) "zones -5 % / +5 % a 2 ms de part et d autre de l index ($tot6 cellules) : copie a -4,5 % / +4,5 % $(if ($s13b) { $s13b.DataMiss } else { 'non comparable' }) bloc different (0) ; copie sans zones $(if ($s13n) { $s13n.DataMiss } else { 'non comparable' }) (0 attendu) ; copie abimee pres de l index $(if ($s13x) { $s13x.DataMiss } else { 'non comparable' }) (plus de 0)"
$fO3 = Join-Path $here 'cc-original-zones.scp'; $fC3 = Join-Path $here 'cc-copie-zones.scp'
Write-CcScp $fO3 @{ 0 = (Get-CcFlux $oZf); 1 = (Get-CcFlux $oZf) } 3
Write-CcScp $fC3 @{ 0 = (Get-CcFlux (New-CcRevsZ $k6 $zFarC)); 1 = (Get-CcFlux (New-CcRevsZ $kZd $zFarC)) } 3
$script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' }
$keysZ = @('0.0', '0.1')
$repZ = New-CcRep $fC3 $keysZ; $repZ.SpliceRef = $fO3; Start-ContentRef $repZ
$repZ.ZoneRef = @{ '0.0' = @{ Zones = @() }; '0.1' = @{ Zones = @() } }
Add-ContentSpliceCheck $repZ $keysZ
$cz = $repZ.Content; $dZ = @(Set-ContentVerdicts $repZ $keysZ)
Chk 'C14' (-not $cz.Why -and -not $cz.Done.ContainsKey('0.0') -and [int]$cz.Slip['0.0'] -eq 0 -and [string]$repZ.State['0.0'].Content -cne 'diff' -and -not $cz.Done.ContainsKey('0.1') -and [int]$cz.Slip['0.1'] -gt 0 -and ($dZ -join ',') -ceq '0.1' -and [string]$repZ.State['0.1'].Content -ceq 'diff') "vraie Add-ContentSpliceCheck, pistes a zones de l original (Rep.ZoneRef) : 0.0 copie fidele, (a) non faite, (b) $($cz.Slip['0.0']) : non differente ; 0.1 abimee pres de l index : (b) $($cz.Slip['0.1']), differente (« $($dZ -join ',') »)"
# C14b (12.15, etape 12p) : piste a zones sans repere commun avec l original autour de l index (0.0, zones reproduites) : non
# comparee, donc citee et pas comptee saine ; 0.1, comparee autour de l index, reste comptee
Write-CcScp $fC3 @{ 0 = (Get-CcFlux (New-CcRevs (New-CcData 24000) 3)); 1 = (Get-CcFlux (New-CcRevsZ $k6 $zFarC)) } 3
$repY = New-CcRep $fC3 $keysZ; $repY.SpliceRef = $fO3; Start-ContentRef $repY
$repY.ZoneRef = $repZ.ZoneRef; $repY.ZoneRes = @{ '0.0' = @{ Ok = $true }; '0.1' = @{ Ok = $true } }
Add-ContentSpliceCheck $repY $keysZ; $null = Set-ContentVerdicts $repY $keysZ; $cy = $repY.Content
foreach ($k in $keysZ) { $repY.State[$k].Level = 0; $repY.State[$k].Weak = $false }
$ncY = [string](Get-RestoreNotComparedText @{ Read = @{} } @{ Cmp = @{ Why = ''; Done = $cy.Done; Slip = $cy.Slip; Excl = $cy.Excl; Skip = $cy.Skip; Near = @() } })
Chk 'C14b' (-not $cy.Why -and (@($cy.Skip.Keys) -join ',') -ceq '0.0' -and -not $cy.Slip.ContainsKey('0.0') -and [int]$cy.Slip['0.1'] -eq 0 -and (@(Get-RepUncompared $repY $keysZ) -join ',') -ceq '0.0' -and
    $ncY.Contains("1 piste(s) protégée(s), instable(s) ou sans repère commun n'ont pas pu être comparée(s) à l'original (0.0) : un décalage n'y serait pas vu.")) "piste a zones non comparable autour de l index : Skip « $(@($cy.Skip.Keys) -join ',') », non comptee saine « $(@(Get-RepUncompared $repY $keysZ) -join ',') », ecran de fin « $($ncY.Trim()) »"
foreach ($p in @($fO3, $fC3)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$script:Restore = $null

'--- J : tolerance du raccord recopie (A4)'
function New-JoinRev([hashtable]$tail = @{}) {
    $nb = 500; $nd = 20000; $n = 2 * $nb + $nd
    $f = [int[]]::new($n)
    for ($i = 0; $i -lt $nb; $i++) { $f[$i] = 4000; $f[$n - 1 - $i] = 4000 }
    [long]$x = 12345
    for ($i = 0; $i -lt $nd; $i++) { $x = ($x * 48271) % 2147483647; $f[$nb + $i] = 2000 * (2 + [int]($x % 3)) }
    foreach ($k in @($tail.Keys)) { $f[$n - 1 - [int]$k] = [int]$tail[$k] }
    return , $f
}
function Invoke-CcJoin([hashtable]$tail, [bool]$join, $jref = $null) {
    $fl = New-Object 'System.Collections.Generic.List[int[]]'; $list = @()
    for ($r = 0; $r -lt 3; $r++) { $c = New-JoinRev $tail; $fl.Add($c); $list += [ScpStats]::Analyze($c, [double][System.Linq.Enumerable]::Sum($c)) }
    Set-ScpTrackPost $fl $list $true $join $jref
    $pp = $list[0].PSObject.Properties['Post']
    return @{ Dr = ((@($list | ForEach-Object { [int]$_.Dropouts })) -join '/'); Ooc = ((@($list | ForEach-Object { [int]$_.OutOfClass })) -join '/'); Post = $(if ($pp) { $pp.Value } else { $null }); Fl = $fl; List = $list }
}
$tailO = @{ 20 = 5000; 22 = 25000; 23 = 5000 }
$jo = Invoke-CcJoin $tailO $true
$rg = @($jo.Post.JoinRef)
Chk 'J1' ($rg.Count -eq 1 -and [double]$rg[0][0] -eq -119000 -and [double]$rg[0][1] -eq -80000 -and [int]$jo.Post.JoinDrop -eq 3) "original (hors classe a 80 et 114 us avant l index, trou de 25 us a 89 us), vraie Get-ScpJoinRef par Set-ScpTrackPost -join : plage(s) $(@($rg | ForEach-Object { "[$($_[0]) ; $($_[1])]" }) -join ' ') ([-119000 ; -80000]) ; trous du raccord ecartes sur l original $($jo.Post.JoinDrop) (3)"
$j0 = Invoke-CcJoin $tailO $false
$j1 = Invoke-CcJoin $tailO $false @{ Ranges = $rg; ShiftNs = 0.0 }
Chk 'J2' ($j0.Dr -ceq '1/1/1' -and $j1.Dr -ceq '0/0/0' -and $j1.Ooc -ceq $j0.Ooc -and [int]$j1.Post.JoinTol -eq 9 -and [int]$j1.Post.JoinTolRevs -eq 3 -and [int]$j1.Post.JoinTolNo -eq 0) "copie au raccord a la meme place, decalage nul : trous $($j1.Dr) (sans la regle $($j0.Dr)), hors classe $($j1.Ooc) (sans la regle $($j0.Ooc) : grappe deja ecartee par S11), toleres $($j1.Post.JoinTol) (9) sur $($j1.Post.JoinTolRevs) tours"
$tailS = @{ 5 = 5000; 7 = 25000; 8 = 5000 }
$j3 = Invoke-CcJoin $tailS $false @{ Ranges = $rg; ShiftNs = 60000.0 }
$j3b = Invoke-CcJoin $tailS $false @{ Ranges = $rg; ShiftNs = 0.0 }
Chk 'J3' ($j3.Dr -ceq '0/0/0' -and [int]$j3.Post.JoinTol -eq 9 -and $j3b.Dr -ceq '1/1/1' -and [int]$j3b.Post.JoinTol -eq 0 -and [int]$j3b.Post.JoinTolRevs -eq 0) "copie dont le contenu est 60 us plus loin de l index : calee (decalage +60 000 ns) trous $($j3.Dr), toleres $($j3.Post.JoinTol) ; sans le decalage (0 ns) trous $($j3b.Dr), toleres $($j3b.Post.JoinTol)"
$j4 = Invoke-CcJoin $tailO $false @{ Ranges = $rg; ShiftNs = $null }
$j4d = Get-ScpJoinTol $j1.Fl[1] (Get-ScpEdgeClasses $j1.Fl[1] 2000 ([int]$script:ScpRevWin)) 0 @{ Ranges = $rg; ShiftNs = $null }
$p0 = $j0.Post; $p4 = $j4.Post
$same4 = ($j4.Dr -ceq $j0.Dr -and $j4.Ooc -ceq $j0.Ooc -and [int]$p4.ZoneOoc -eq [int]$p0.ZoneOoc -and [int]$p4.ZoneFarNs -eq [int]$p0.ZoneFarNs -and [int]$p4.JoinTol -eq 0 -and [int]$p4.JoinTolRevs -eq 0 -and [int]$p4.JoinTolNo -eq 0)
Chk 'J4' ($same4 -and $null -eq $j4d) "decalage non mesure : aucune tolerance (Get-ScpJoinTol rend `$null), trous $($j4.Dr) et hors classe $($j4.Ooc) comme sans la regle ($($j0.Dr), $($j0.Ooc))"
$j5 = Invoke-CcJoin @{ 20 = 5000; 24 = 32000 } $false @{ Ranges = $rg; ShiftNs = 0.0 }
$j5b = Invoke-CcJoin @{ 20 = 5000; 27 = 32000 } $false @{ Ranges = $rg; ShiftNs = 0.0 }
Chk 'J5' ($j5.Dr -ceq '0/0/0' -and $j5b.Dr -ceq '1/1/1' -and [int]$j5b.Post.JoinTol -eq 3) "trou de 32 us commence 10 us avant la plage de l original : tolere (trous $($j5.Dr)) ; 22 us avant : compte (trous $($j5b.Dr)), le hors classe du raccord reste tolere ($($j5b.Post.JoinTol) sur 3 tours)"
$t13 = @{}; for ($i = 16; $i -le 28; $i++) { $t13[$i] = 5000 }
$j6 = Invoke-CcJoin $t13 $false @{ Ranges = $rg; ShiftNs = 0.0 }
$j6n = Invoke-CcJoin $t13 $false
Chk 'J6' ([int]$j6.Post.JoinTolNo -eq 3 -and [int]$j6.Post.JoinTol -eq 0 -and $j6.Ooc -ceq $j6n.Ooc) "13 hors classe dans la plage (plus de ScpIdxClusterMax = 12) : rien de tolere ($($j6.Post.JoinTolNo) tours refuses), hors classe $($j6.Ooc) comme sans la regle ($($j6n.Ooc))"
$tG6 = @{ 20 = 5000; 22 = 25000; 23 = 5000; 100 = 5000; 101 = 5000 }
$j7 = Invoke-CcJoin $tG6 $false @{ Ranges = $rg; ShiftNs = 0.0 }
$j7n = Invoke-CcJoin $tG6 $false
$ooc7 = @($j7.List | ForEach-Object { [int]$_.OutOfClass }); $ooc7n = @($j7n.List | ForEach-Object { [int]$_.OutOfClass })
$d7 = @(for ($r = 0; $r -lt 3; $r++) { $ooc7[$r] - $ooc7n[$r] + 4 })
Chk 'J7' ($j7.Dr -ceq '0/0/0' -and ($d7 -join '/') -ceq '2/2/2' -and [int]$j7.Post.ZoneOoc -eq 0) "garde G6 : raccord tolere, grappe de 2 hors classe a 400 us de l index (au-dela de ScpIdxClusterNs) comptee : hors classe comptes par tour $($d7 -join '/') (2/2/2), trous $($j7.Dr), ZoneOoc $($j7.Post.ZoneOoc) (0)"

'--- W : vraie Invoke-WriteCheckAnalysis en restauration'
# Pistes de 120 ms (au moins ScpIdxMinRevNs : zone de l index jugee) : 0 et 3 index dans le gap avec le raccord du
# duplicateur (hors classe et trou), 1 index dans les donnees, 2 index dans le gap sans raccord. Copie : 0 et 2 identiques,
# 1 glissee de 3 cellules a l index, 3 au raccord recopie mais au contenu change au milieu du tour
$DW = 60000 - 2400 - 32
function New-CcGapTrack { return , (Join-Cc @((New-CcGap 75), $script:SyncK, (New-CcData $DW), (New-CcGap 75))) }
function Set-CcJoin([int[]]$f) { $n = $f.Length; $g = [int[]]$f.Clone(); $g[$n - 21] = 5000; $g[$n - 23] = 25000; $g[$n - 24] = 5000; return , $g }
$w0 = New-CcGapTrack; $w2 = New-CcGapTrack; $w3 = New-CcGapTrack
$dw1 = Split-Cc (New-CcData ($DW + 2400)) 30000; $w1 = Join-Cc @($dw1[1], $script:SyncK, $dw1[0])
$f0 = Set-CcJoin (ConvertTo-CcNs $w0 2000); $f3 = Set-CcJoin (ConvertTo-CcNs $w3 2000)
$f1 = ConvertTo-CcNs $w1 2000; $f2 = ConvertTo-CcNs $w2 2000
$f3c = [int[]]$f3.Clone(); for ($i = 15000; $i -lt 15060; $i++) { $f3c[$i] = $(if ($i % 2) { 4000 } else { 6000 }) }
$fWO = Join-Path $here 'cc-w-original.scp'; $fWC = Join-Path $here 'cc-w-copie.scp'
Write-CcScp $fWO @{ 0 = @($f0, $f0, $f0); 1 = @($f1, $f1, $f1); 2 = @($f2, $f2, $f2); 3 = @($f3, $f3, $f3) } 3
Write-CcScp $fWC @{ 0 = @($f0, $f0, $f0); 1 = (Get-CcFlux (New-CcSlip $w1 3 3)); 2 = @($f2, $f2, $f2); 3 = @($f3c, $f3c, $f3c) } 3
$tO = Read-ScpFile $fWO -IdxJoin
$jrW = @{}; foreach ($tn in @($tO.Keys)) { $pp = @($tO[$tn])[0].PSObject.Properties['Post']; if ($pp -and $pp.Value.JoinRef -and @($pp.Value.JoinRef).Count -gt 0) { $jrW[[int]$tn] = $pp.Value.JoinRef } }
function Find-WriteZones($rep) { return @() }
function Add-WriteZoneNote($rep, [int[]]$skipHeads = @()) { return 0 }
function Update-TargetWriteFp($rep, $reads) { }
function Set-TargetWriteSame($rep, $reads) { }
# L13b (12.15, etape 12p) : image ecrite telle quelle avec un point de fin d ecriture (Rep.SpliceWin) : fenetre du point
# ecartee du constat, comme pour une copie. 0.0 abimee dans la fenetre, 0.1 loin d elle, 1.0 hors du point (sans fenetre),
# 1.1 decalee de 40 intervalles (bords tolerants)
$fKO = Join-Path $here 'cc-image-point.scp'; $fKC = Join-Path $here 'cc-disque-point.scp'; $kB = @('0.0', '0.1', '1.0', '1.1')
Write-CcScp $fKO @{ 0 = (Get-CcFlux $o2); 1 = (Get-CcFlux $o2); 2 = (Get-CcFlux $o2); 3 = (Get-CcFlux $o2) } 3
Write-CcScp $fKC @{ 0 = (Get-CcFlux (New-CcRevs (Set-CcDamage $k2 3000) 3)); 1 = (Get-CcFlux (New-CcRevs (Set-CcDamage $k2 5000) 3)); 2 = (Get-CcFlux (New-CcRevs (Set-CcDamage $k2 3000) 3)); 3 = (Get-CcFlux (New-CcRevs (Get-CcRot $k2 40) 3)) } 3
function Invoke-CcPoint($win, $gap = @{}) {
    $rp = New-CcRep $fKC $kB; $rp.SpliceWin = $win
    $rp.Content = @{ Path = $fKO; Proc = $null; Why = ''; Ref = (Read-ScpTrackRevs $fKO); Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = $false; Gap = $gap }
    Add-ContentCheck $rp $kB; return @(@($kB | ForEach-Object { [string]$rp.Content.Done[$_] }) + [string]$rp.Content.Why)
}
$pt0 = Invoke-CcPoint $null; $pt1 = Invoke-CcPoint @{ '0.0' = $wC; '0.1' = $wC; '1.1' = $wC }
Chk 'L13b' ($pt0[4] -ceq '' -and $pt1[4] -ceq '' -and [int]$pt0[0] -gt 0 -and [int]$pt0[1] -gt 0 -and [int]$pt0[2] -gt 0 -and [int]$pt0[3] -gt 0 -and $pt1[0] -ceq '0' -and [int]$pt1[1] -gt 0 -and $pt1[2] -ceq $pt0[2] -and $pt1[3] -ceq '0') "constat du contenu, blocs differents sans fenetre $($pt0[0..3] -join '/'), avec $($pt1[0..3] -join '/') : pres du point, plus de difference ; loin de lui ou sur une piste sans point : difference gardee"
foreach ($p in @($fKO, $fKC)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
function Stop-WriteCheck([switch]$GwError, [switch]$Erasing) { $script:WcaEnd = -1 }
function Complete-WriteCheck([switch]$GwError) { $script:WcaEnd++ }
function Get-RepPassWhat($rep) { return '' }
function Format-EraseTracks($ers) { return 'pistes' }
function Add-RepReads($groups, [string]$extras) { $script:RLog.Add("relectures : $(@($groups) -join ' ')") }
function Start-RepPending { $script:RLog.Add('passe lancee') }
function Invoke-CcWca([string]$copy, $joinRef, [int]$max = 0, [bool]$restore = $true, $ignore = $null, $over = $null) {
    $script:WriteTracks = @{}; $script:WriteRetries = @{}; $script:RLog.Clear(); $script:WcaEnd = 0
    if ($restore) { $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' } } else { $script:Restore = $null; $script:ContentCheckOn = $false }
    $sc = @{}; foreach ($k in '0.0', '0.1', '1.0', '1.1') { $sc[$k] = $true }
    $script:Rep = @{ Round = 0; Max = $max; Scope = $sc; Scps = @($copy); State = @{}; Retries = @{}; Rewrites = @{}; Written = @{}; Weak = @(); Ignore = $(if ($ignore) { $ignore } else { @{} })
                     ReadOpts = @(); Base = @(); Common = @(); EraseMode = 'hfreq'; UserTSpec = ''; Image = 'copie.scp'; Pending = (New-Object 'System.Collections.Generic.Queue[string[]]') }
    if ($restore) { $script:Rep.SpliceRef = $fWO; $script:Rep.JoinRef = $joinRef; $script:Rep.SrcOver = $over }
    Start-ContentRef $script:Rep
    Invoke-WriteCheckAnalysis
    $st = $script:Rep.State
    $pj = @{}; foreach ($k in '0.0', '0.1', '1.0', '1.1') { $pj[$k] = [int]$st[$k].Level }
    $script:Restore = $null; $script:ContentCheckOn = $true
    return @{ Weak = (@($script:Rep.Weak) -join ','); Lv = $pj; Log = @($script:RLog); End = $script:WcaEnd; Rep = $script:Rep }
}
$wa = Invoke-CcWca $fWC $jrW
$waL = $wa.Log
$eW1 = "Contrôle de la copie : 9 intervalle(s) au raccord du duplicateur, recopié depuis l'original à la même place dans les données, non compté(s), sur 1 piste(s) : 0.0."
$eW2 = "Contrôle de la copie : raccord du duplicateur compté sur 1 piste(s) (1.1) : leur contenu diffère de l'original."
$eW3 = "Contrôle de la copie : contenu comparé à l'original sur 4 piste(s), à travers l'index compris. Différent sur 2 piste(s) : 0.1, 1.1."
$eW4 = 'Contrôle complet : 4 piste(s) mesurée(s), 2 saine(s), 0 à surveiller, 2 critique(s) ou illisible(s) : 0.1, 1.1.'
Chk 'W0' (($jrW.Keys | Sort-Object) -join ',' -ceq '0,3') "original lu avec -IdxJoin (vraie Read-ScpFile) : plages du raccord sur les pistes $(($jrW.Keys | Sort-Object) -join ',') (0,3)"
Chk 'W1' ($wa.Weak -ceq '0.1,1.1' -and $wa.Lv['0.0'] -eq 0 -and $wa.Lv['1.0'] -eq 0 -and $wa.End -eq 1) "pistes faibles « $($wa.Weak) » (0.1 glissee, 1.1 contenu different) ; 0.0 au raccord recopie saine (niveau $($wa.Lv['0.0'])), 1.0 saine ; fin du controle $($wa.End)"
Chk 'W2' (@($waL) -ccontains $eW1 -and @($waL) -ccontains $eW2 -and @($waL) -ccontains $eW3 -and @($waL) -ccontains $eW4) "lignes : $(@($waL | Where-Object { $_.StartsWith('Contrôle') }) -join ' / ')"
$iW1 = [array]::IndexOf([string[]]$waL, $eW1); $iW3 = [array]::IndexOf([string[]]$waL, $eW3); $iW4 = [array]::IndexOf([string[]]$waL, $eW4)
$iwa = $srcFn['Invoke-WriteCheckAnalysis']
$oA = $iwa.IndexOf('Read-ScpFile $scp -NoIndexZone:$fake -JoinRef $jrMap'); $oB = $iwa.IndexOf('Set-ContentJoinTolGuard $rep $expected $tracks $src $fake $jNoD'); $oC = $iwa.IndexOf('Set-RepZoneVerdicts $rep $expected $tracks'); $oD = $iwa.IndexOf('Add-ContentCheck $rep $expected')
Chk 'W3' ($iW1 -ge 0 -and $iW1 -lt $iW3 -and $iW3 -lt $iW4 -and $oA -gt 0 -and $oA -lt $oD -and $oD -lt $oB -and $oB -lt $oC) "ordre : tolerance (lecture, $oA) -> comparaison ($oD) -> garde ($oB) -> zones ($oC) dans la source ; au journal : tolerance ($iW1), comparaison ($iW3), bilan ($iW4)"
$wb = Invoke-CcWca $fWC $jrW 1
$wbL = $wb.Log
$iB3 = [array]::IndexOf([string[]]$wbL, ($eW3 + ' Ces pistes seront réécrites.')); $iB4 = [array]::IndexOf([string[]]$wbL, $eW4); $iB5 = [array]::IndexOf([string[]]$wbL, 'Réécriture des pistes faibles, passe 1/1 : 0.1, 1.1')
Chk 'W4' ($iB3 -gt $iB4 -and $iB5 -eq $iB3 + 1 -and $wb.Rep.Round -eq 1 -and -not (@($wbL) -ccontains $eW3)) "une passe suit : ligne de la comparaison dite apres le bilan ($iB4) et juste avant la passe ($iB3, $iB5), avec « Ces pistes seront réécrites. »"
$wc = Invoke-CcWca $fWC $null
Chk 'W5' ($wc.Weak -ceq '0.0,0.1,1.1' -and $wc.Lv['0.0'] -ge 1 -and -not (@($wc.Log) -ccontains $eW1)) "sans Rep.JoinRef (index simule, original sans raccord) : raccord de 0.0 compte (pistes faibles « $($wc.Weak) »)"
$wd = Invoke-CcWca $fWC $null 0 $false
Chk 'W6' ($null -eq $wd.Rep.Content -and $wd.Weak -ceq '0.0,1.1' -and @($wd.Log | Where-Object { $_.StartsWith('Contrôle de la copie') }).Count -eq 0) "ecriture ordinaire (sans restauration, image sans gw convert ici) : aucune comparaison a l original, aucune tolerance, pistes faibles « $($wd.Weak) » (0.0 et 1.1 : trou du raccord compte, comme avant ; 0.1 glissee non vue)"
# W7 (etape 5, reste de l etape 4 : preuve de Get-RestoreWeakOrigin) : original lu avec 0.1 critique (CritKeys) et 1.1 hors
# norme (OverKeys) : vraie Set-RestoreRepRules les met dans Rep.Ignore ; la vraie Invoke-WriteCheckAnalysis ne rend jamais
# faible la piste critique. 12.15 rc3 (attendu change) : 1.1, hors norme mais au contenu different, est comparee et faible
$script:Restore = @{ Mode = 'flux'; Orig = $fWO; FakeIndex = $false; Read = @{ CritKeys = @{ '0.1' = $true }; WeakKeys = @{}; OverKeys = @{ '1.1' = $true }; UnstKeys = @{}; NoMeas = @{} } }
$script:Rep = @{}; Set-RestoreRepRules; $ign7 = $script:Rep.Ignore; $ov7 = $script:Rep.SrcOver; $script:Rep = $null; $script:Restore = $null
$we = Invoke-CcWca $fWC $jrW 0 $true $ign7 $ov7
Chk 'W7' ((@($ign7.Keys | Sort-Object) -join ',') -ceq '0.1,1.1' -and $we.Weak -ceq '1.1' -and $we.End -eq 1) "vraie Set-RestoreRepRules : Rep.Ignore « $(@($ign7.Keys | Sort-Object) -join ',') » ; pistes faibles du controle « $($we.Weak) » (1.1, hors norme au contenu different ; W1 : 0.1,1.1)"

'--- P : vraie Get-FluxSplicePlan'
$fP = Join-Path $here 'cc-plan.scp'
Write-CcScp $fP $planNs 3
$script:FluxSplicePlanCache = $null
$pl = Get-FluxSplicePlan $fP
$pl2 = Get-FluxSplicePlan $fP
Chk 'P1' ($pl -and (@($pl.Points) -join ',') -ceq '3.0,3.1,4.1' -and ((@($pl.Data) | Sort-Object) -join ',') -ceq '3.0,3.1,4.0,4.1' -and (@($pl.Risk) -join ',') -ceq '4.0' -and $pl.Tracks.Count -eq 11 -and [object]::ReferenceEquals($pl, $pl2)) "$($pl.Tracks.Count) pistes au plan (11) : points $(@($pl.Points) -join ',') (3.0,3.1,4.1), index dans des donnees $(@($pl.Data) -join ',') (3.0,3.1,4.0,4.1), a risque $(@($pl.Risk) -join ',') (4.0) ; second appel : meme resultat garde ($([object]::ReferenceEquals($pl, $pl2)))"
$fP0 = Join-Path $here 'cc-plan-sans-index.scp'; Write-CcScp $fP0 $planNs 3 0
$fP1 = Join-Path $here 'cc-plan-un-tour.scp'; $p1Ns = @{}; foreach ($tn in @($planNs.Keys)) { $p1Ns[$tn] = @(, $planNs[$tn][0]) }; Write-CcScp $fP1 $p1Ns 1
$q0 = Get-FluxSplicePlan $fP0; $q1 = Get-FluxSplicePlan $fP1; $q2 = Get-FluxSplicePlan (Join-Path $here 'absent.scp')
Chk 'P2' ($q0 -and @($q0.Data).Count -eq 0 -and @($q0.Points).Count -eq 0 -and @($q0.Risk).Count -eq 0 -and $q1 -and @($q1.Data).Count -eq 0 -and @($q1.Risk).Count -eq 0 -and $null -eq $q2) "fichier sans drapeau d index (NON_INDEXE) : ni point, ni donnees, ni risque ; fichier a un tour (UN_TOUR) : idem ; fichier absent : `$null"

'--- R : lecture de l original (vraie Complete-RestoreRead)'
$script:RsCalls = New-Object System.Collections.Generic.List[string]
function Set-RsStep([int]$i, [string]$st, [string]$d = '') { $script:RsCalls.Add("step $i $st|$d") }
function Fail-Restore([int]$i, [string]$msg) { $script:RsCalls.Add("fail $i $msg") }
function Enter-RestoreWait([string]$extra) { $script:RsCalls.Add('wait') }
function Test-ScpHighDensity([string]$path) { return $false }
function Invoke-CcRead([bool]$on) {
    $script:RLog.Clear(); $script:RsCalls.Clear(); $script:GwCapture = $null; $script:FluxSplicePlanCache = $null
    $script:FluxSpliceOn = $on
    $script:Restore = @{ Orig = $fP; Mode = 'flux'; FakeIndex = $false; Choice = 'flux'; Drive = 'ALPHA'; FluxWhy = '' }
    Complete-RestoreRead
    $script:FluxSpliceOn = $false
    return @{ R = $script:Restore; Log = @($script:RLog) }
}
$rOff = Invoke-CcRead $false
$eR1 = "Restauration : sur 4 piste(s) (3.0, 3.1, 4.0, 4.1), l'index tombe au milieu de données. Leur écriture finira à l'index : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Le contrôle les compare à l'original."
Chk 'R1' ((@($rOff.R.SpliceWarn) -join ',') -ceq '3.0,3.1,4.0,4.1' -and (@($rOff.Log) -ccontains $eR1) -and $rOff.R.Read.Splice) "FluxSpliceOn faux : pistes a verifier $(@($rOff.R.SpliceWarn) -join ',') ; « $(@($rOff.Log | Where-Object { $_.Contains('index tombe') }) -join ' / ') »"
$rOn = Invoke-CcRead $true
$eR2 = "Restauration : sur 1 piste(s) (4.0), l'index tombe au milieu de données et Studio n'y trouve pas d'espace vide sûr. Leur écriture finira à l'index, comme avant : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Le contrôle les compare à l'original."
Chk 'R2' ((@($rOn.R.SpliceWarn) -join ',') -ceq '4.0' -and (@($rOn.Log) -ccontains $eR2)) "FluxSpliceOn vrai (etape 5) : pistes a verifier $(@($rOn.R.SpliceWarn) -join ',') (4.0, sans point) ; « $(@($rOn.Log | Where-Object { $_.Contains('index tombe') }) -join ' / ') »"
$script:Rep = @{}; $script:Restore = $rOff.R; Set-RestoreRepRules
Chk 'R3' ([string]$script:Rep.SpliceRef -ceq $fP -and $null -eq $script:Rep.JoinRef) "vraie Set-RestoreRepRules : Rep.SpliceRef = original lu ; Rep.JoinRef nul (original sans raccord de duplicateur)"
$script:Restore = $null
# R4 (etape 5, reste de l etape 4) : vraie Test-RestoreCmpPlanned : comparaison prevue des la lecture de l original, memes
# refus que Test-ContentSpliceApplies (170)
$rq = @{ Orig = $fP; Mode = 'flux'; FakeIndex = $false; Extras = '' }
$rqF = $rq.Clone(); $rqF.FakeIndex = $true; $rqS = $rq.Clone(); $rqS.Mode = 'sector'
$q4 = @((Test-RestoreCmpPlanned $rq @()), (Test-RestoreCmpPlanned $rq @('--reverse')), (Test-RestoreCmpPlanned $rq @('--densel=1')), (Test-RestoreCmpPlanned $rq @('--hard-sectors')), (Test-RestoreCmpPlanned $rq @() ':step=2'),
    (Test-RestoreCmpPlanned $rqF @()), (Test-RestoreCmpPlanned $rqS @()), (Test-RestoreCmpPlanned $null @()), (Test-RestoreCmpPlanned $rq))
$script:ContentCheckOn = $false; $q4 += (Test-RestoreCmpPlanned $rq @()); $script:ContentCheckOn = $true
Chk 'R4' (($q4 -join ',') -ceq 'True,False,False,False,False,False,False,False,True,False' -and $null -eq $script:Restore) "prevue sans option ; refusee : --reverse, --densel, --hard-sectors, step dans le champ Pistes, index simule, copie secteur, sans restauration ; options par defaut (fonctions de l interface absentes ici) : prevue ; ContentCheckOn faux : refusee ($($q4 -join ',')) ; restauration en cours remise"
# R5 : vraie Complete-RestoreRead avec une option de lecteur qui refuse la comparaison (Get-DriveReadArgs factice, retiree
# ensuite) : ligne 4.b qui ne promet plus la comparaison, FluxSpliceOn vrai et faux
function Get-DriveReadArgs { return @('--reverse') }
$rOn5 = Invoke-CcRead $true; $rOff5 = Invoke-CcRead $false
$script:Lang = 'en'; $eR5e = T "Restauration : sur {0} piste(s) ({1}), l'index tombe au milieu de données et Studio n'y trouve pas d'espace vide sûr. Leur écriture finira à l'index, comme avant : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Avec les options choisies, le contrôle ne pourra pas les comparer à l'original."; $script:Lang = 'fr'
Remove-Item -LiteralPath 'function:Get-DriveReadArgs'
$script:Restore = $null
$eR5a = "Restauration : sur 1 piste(s) (4.0), l'index tombe au milieu de données et Studio n'y trouve pas d'espace vide sûr. Leur écriture finira à l'index, comme avant : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Avec les options choisies, le contrôle ne pourra pas les comparer à l'original."
$eR5b = "Restauration : sur 4 piste(s) (3.0, 3.1, 4.0, 4.1), l'index tombe au milieu de données. Leur écriture finira à l'index : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Avec les options choisies, le contrôle ne pourra pas les comparer à l'original."
Chk 'R5' ((@($rOn5.Log) -ccontains $eR5a) -and (@($rOff5.Log) -ccontains $eR5b) -and @(@($rOn5.Log) + @($rOff5.Log) | Where-Object { $_.Contains('Le contrôle les compare') }).Count -eq 0 -and $eR5e.EndsWith('With the chosen options, the check will not be able to compare them with the original.')) "option --reverse : « $(@($rOn5.Log | Where-Object { $_.Contains('index tombe') }) -join ' / ') » ; reglage decoche : « $(@($rOff5.Log | Where-Object { $_.Contains('index tombe') }) -join ' / ') »"

'--- F : verdict de la copie de flux (vraie Finish-Restore)'
$script:VRes = $null
function Show-RestoreResult([bool]$ok, [string]$text, [string]$icon = '') { $script:VRes = @{ Ok = $ok; Text = $text; Icon = $icon } }
function Close-Restore { }
$script:VersionLabel = '0.0'; $script:RestoreRules = @{ ReadRevs = 3; RepairPasses = 5 }; $script:RsStepNames = @('Lecture')
$fRep = Join-Path $here 'cc-rapport.txt'
function New-CcCmp($done, $slip, $excl = @{}, $skip = @{}) { return @{ Why = ''; Done = $done; Slip = $slip; Excl = $excl; Skip = $skip; Diff = @() } }
function Invoke-CcFinish($chk, $read = @{}, $warn = @(), [string]$lang = 'fr', $splice = $null, $more = @{}) {
    $script:RLog.Clear(); $script:RsCalls.Clear(); $script:Lang = $lang
    $rd = @{ WeakKeys = @{}; Edge = $null }; foreach ($k in @($read.Keys)) { $rd[$k] = $read[$k] }
    if ($splice) { $rd.Splice = $splice }
    $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA'; Read = $rd; Preserved = @(); Name = 'essai'; Start = (Get-Date); Steps = @{}; Plan = 'flux'; Report = $fRep; Choice = 'flux'; SpliceWarn = $warn }
    foreach ($k in @($more.Keys)) { $script:Restore[$k] = $more[$k] }
    $script:LastCheck = $chk
    Finish-Restore
    $script:Lang = 'fr'; $tc = [bool]$script:Restore.ToCheck
    $rp = [System.IO.File]::ReadAllLines($fRep, [System.Text.Encoding]::UTF8); Remove-Item -LiteralPath $fRep -Force
    return @{ Ok = $script:VRes.Ok; Icon = [string]$script:VRes.Icon; V = ([string]$script:VRes.Text).Split("`n")[0]; D = ([string]$script:VRes.Text).Split("`n")[2]; Log = @($script:RLog); Rep = $rp; Steps = @($script:RsCalls); ToCheck = $tc }
}
$okChk = @{ Ok = $true; Short = ''; Text = 'CONTROLE'; Zones = @{} }
$tOld = "Le flux a été recopié et toutes les pistes de la copie sont saines. Sans format, la copie n'est pas comparée secteur par secteur : essayez-la sur la machine d'origine."
$v1 = Invoke-CcFinish $okChk
Chk 'F1' ($v1.Ok -and $v1.V -ceq 'RESTAURATION RÉUSSIE' -and $v1.Icon -ceq '' -and $v1.D -ceq $tOld) "sans comparaison a l original : verdict et texte d avant (« $($v1.D) »)"
$chkA = $okChk.Clone(); $chkA.Cmp = New-CcCmp @{ '0.0' = 0; '0.1' = 0 } @{ '0.0' = 0; '0.1' = 0 }
$v2 = Invoke-CcFinish $chkA
Chk 'F2' ($v2.Ok -and $v2.V -ceq 'RESTAURATION RÉUSSIE' -and $v2.D -ceq "Le flux a été recopié. Toutes les pistes de la copie sont saines et leur contenu est celui de l'original. Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.") "toutes les pistes comparees : « $($v2.D) »"
$chkB = $okChk.Clone(); $chkB.Cmp = New-CcCmp @{ '0.0' = 0; '0.1' = 0 } @{ '0.0' = 0; '0.1' = 0; '1.0' = 0 } @{ '2.0' = 'ign'; '79.0' = 'ign' }
$v3 = Invoke-CcFinish $chkB @{ UnfKeys = @{ '79.0' = $true } }
# Etape 5 (reste de l etape 4) : 1.0, comparee seulement a travers l index ((b) sans (a) : piste a zones), dite a part
# 12.15 rc3 (attendu change) : pistes non comparees citees, « pistes jugees »
$nc3 = " 1 piste(s) protégée(s), instable(s) ou sans repère commun n'ont pas pu être comparée(s) à l'original ({0}) : un décalage n'y serait pas vu."
$e3 = "Le flux a été recopié. Toutes les pistes jugées de la copie sont saines et leur contenu est celui de l'original sur les 2 piste(s) comparées à l'original sur le tour entier ; 1 autre(s) piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.$($nc3 -f '2.0') Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine."
$chkB2 = $okChk.Clone(); $chkB2.Cmp = New-CcCmp @{ '0.0' = 0 } @{ '0.0' = 0; '7.0' = 0 } @{} @{ '3.0' = $true }
$v3b = Invoke-CcFinish $chkB2
$chkB3 = $okChk.Clone(); $chkB3.Cmp = New-CcCmp @{ '0.0' = 0 } @{ '0.0' = 0; '7.0' = 0 }
$v3c = Invoke-CcFinish $chkB3
$e3b = "Le flux a été recopié. Toutes les pistes de la copie sont saines et leur contenu est celui de l'original sur les 1 piste(s) comparées à l'original sur le tour entier ; 1 autre(s) piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original."
Chk 'F3' ($v3.D -ceq $e3 -and $v3b.D -ceq ($e3b.Replace('Toutes les pistes de la copie', 'Toutes les pistes jugées de la copie') + ($nc3 -f '3.0') + " Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.") -and $v3c.D -ceq ($e3b + " Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.")) "texte 4.f corrige (une piste exclue, la piste non formatee 79.0 hors du compte, la piste comparee autour de l index seulement dite a part) : « $($v3.D) » ; avec une piste non comparable : « $($v3b.D) » ; sans piste exclue : « $($v3c.D) »"
# F3b (12.15 rc2, etape 7, reste de l etape 5) : aucune piste comparee sur le tour entier ((a) vide), deux pistes
# comparees seulement autour de l index : phrase sans sa premiere moitie (« sur les 0 piste(s) » avant), francais et anglais
$chkB4 = $okChk.Clone(); $chkB4.Cmp = New-CcCmp @{} @{ '1.0' = 0; '2.0' = 0 }
$v3d = Invoke-CcFinish $chkB4; $v3e = Invoke-CcFinish $chkB4 @{} @() 'en'
Chk 'F3b' ($v3d.Ok -and $v3d.D -ceq "Le flux a été recopié. Toutes les pistes de la copie sont saines ; 2 piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original. Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine." -and
           $v3e.D -ceq 'The flux was copied. All tracks of the copy are healthy; 2 track(s), compared only around the index, have the content of the original there. Studio does not decode the sectors of a flux copy: try it on the original machine.') "aucune piste comparee sur le tour entier : « $($v3d.D) » ; anglais « $($v3e.D) »"
$chkC = $okChk.Clone(); $chkC.Cmp = New-CcCmp @{ '0.0' = 0 } @{ '0.0' = 0 } @{} @{ '3.0' = $true }
$v4 = Invoke-CcFinish $chkC
Chk 'F4' ($v4.D -ceq "Le flux a été recopié. Toutes les pistes jugées de la copie sont saines et leur contenu est celui de l'original sur les 1 piste(s) comparées à l'original.$($nc3 -f '3.0') Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.") "piste non comparable : « $($v4.D) »"
$v5 = Invoke-CcFinish $chkA @{} @('3.0')
$e5 = "Le flux a été recopié, mais 1 piste(s) (3.0) peuvent être décalées près de l'index : l'index y tombe au milieu de données et le contrôle n'a pas pu les comparer à l'original. Essayez la copie sur la machine d'origine."
$v5b = Invoke-CcFinish $chkA @{} @('0.1')
Chk 'F5' ($v5.Ok -and $v5.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and $v5.Icon -ceq 'h1' -and $v5.D -ceq $e5 -and $v5b.V -ceq 'RESTAURATION RÉUSSIE') "piste a risque non comparee a travers l index : « $($v5.V) », icone $($v5.Icon), « $($v5.D) » ; piste a risque comparee (0.1) : « $($v5b.V) »"
# 12.15 rc2 (etape 5) : textes d apres le fichier ecrit (FluxWrite : points ecrits), plus d apres le reglage
$script:FluxWrite = @{ Src = ''; Splice = $true; Points = @('5.0'); NoFollow = @() }
$v5c = Invoke-CcFinish $chkA @{} @('3.0') 'fr' @{ Tracks = @{}; Points = @('5.0'); Data = @('3.0', '5.0'); Risk = @('3.0') }; $script:FluxWrite = $null
Chk 'F6' ($v5c.D -ceq "Le flux a été recopié, mais 1 piste(s) (3.0) peuvent être décalées près de l'index : Studio n'a pas pu y placer la fin de l'écriture dans un espace vide. Essayez la copie sur la machine d'origine.") "texte 4.g quand Studio place la fin de l ecriture (etape 5) : « $($v5c.D) »"
$chkW = @{ Ok = $false; Short = '1 piste(s) faible(s) : 5.0'; Text = 'CONTROLE'; Zones = @{}; WeakEnd = $true; Weak = @('5.0'); Cmp = (New-CcCmp @{ '5.0' = 0 } @{ '5.0' = 0 }) }
$v6 = Invoke-CcFinish $chkW @{ JoinKeys = @{ '5.0' = $true } }
$e6l = "Restauration : piste 5.0 : contenu identique à l'original ; l'original y était déjà irrégulier (raccord d'écriture près de l'index)."
Chk 'F7' ($v6.Ok -and $v6.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and $v6.Icon -ceq 'h1' -and $v6.D -ceq "Le contenu de la copie est celui de l'original sur les 1 piste(s) comparées. 1 piste(s) reste(nt) faible(s) (5.0) ; l'original y était déjà irrégulier à la lecture. Une autre disquette de destination n'y changerait probablement rien. Essayez la copie sur la machine d'origine." -and @($v6.Log) -ccontains $e6l) "cas A (B2) : piste faible au contenu de l original deja irregulier : « $($v6.V) », « $($v6.D) » ; journal « $e6l »"
# F7b (etape 5, reste de l etape 4) : cas A et piste a risque non confirmee : conseil « machine d'origine » dit une fois
$v6b = Invoke-CcFinish $chkW @{ JoinKeys = @{ '5.0' = $true } } @('3.0')
$n6b = ([regex]::Matches([string]$v6b.D, "machine d'origine")).Count
Chk 'F7b' ($v6b.Ok -and $v6b.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and $n6b -eq 1 -and $v6b.D -ceq "Le contenu de la copie est celui de l'original sur les 1 piste(s) comparées. 1 piste(s) reste(nt) faible(s) (5.0) ; l'original y était déjà irrégulier à la lecture. Une autre disquette de destination n'y changerait probablement rien. Le flux a été recopié, mais 1 piste(s) (3.0) peuvent être décalées près de l'index : l'index y tombe au milieu de données et le contrôle n'a pas pu les comparer à l'original. Essayez la copie sur la machine d'origine.") "conseil $n6b fois (1) : « $($v6b.D) »"
$chkW2 = $chkW.Clone(); $chkW2.Weak = @('5.0', '6.0'); $chkW2.Short = '2 piste(s) faible(s) : 5.0, 6.0'
$v7 = Invoke-CcFinish $chkW2 @{ JoinKeys = @{ '5.0' = $true } }
Chk 'F8' (-not $v7.Ok -and $v7.V -ceq 'RESTAURATION ÉCHOUÉE : 2 piste(s) faible(s) : 5.0, 6.0' -and $v7.D -ceq "Pistes au même contenu que l'original, déjà irrégulières sur l'original : 5.0. Pistes à revoir : 6.0 : essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur. Le détail est dans le rapport.") "cas B : « $($v7.V) », « $($v7.D) »"
$chkW3 = $chkW.Clone(); $chkW3.WeakEnd = $false
$v8 = Invoke-CcFinish $chkW3 @{ JoinKeys = @{ '5.0' = $true } }
$chkW4 = $chkW.Clone(); $chkW4.Cmp = New-CcCmp @{ '5.0' = 0 } @{ '5.0' = 2 }
$v8b = Invoke-CcFinish $chkW4 @{ JoinKeys = @{ '5.0' = $true } }
$chkW5 = $chkW.Clone()
$v8c = Invoke-CcFinish $chkW5 @{}
Chk 'F9' (-not $v8.Ok -and -not $v8b.Ok -and -not $v8c.Ok -and $v8.D.StartsWith('Essayez une autre disquette') -and $v8b.D.StartsWith('Pistes au même') -eq $false) "echec garde : contenu different ou controle sous garde-fou (WeakEnd faux) « $($v8.V) » ; (b) differente « $($v8b.V) » ; original regulier « $($v8c.V) »"
$chkZ = @{ Ok = $false; Short = '1 piste(s) faible(s) : 7.0'; Text = 'CONTROLE'; WeakEnd = $true; Weak = @('7.0'); Cmp = (New-CcCmp @{} @{ '7.0' = 3 }); Zones = @{ '7.0' = @{ Ok = $true } } }
$v9 = Invoke-CcFinish $chkZ @{ ZoneKeys = @{ '7.0' = @{} } }
$chkZ2 = $chkZ.Clone(); $chkZ2.Zones = @{ '7.0' = @{ Ok = $false } }
$v9b = Invoke-CcFinish $chkZ2 @{ ZoneKeys = @{ '7.0' = @{} } }
Chk 'F10' ($v9.Ok -and $v9.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and -not $v9b.Ok) "piste a zones restee faible : son verdict de zone decide (zones reproduites : « $($v9.V) » ; non reproduites : « $($v9b.V) »)"
$chkO = @{ Ok = $false; Short = "1 piste(s) au contenu différent de l'original après 5 réécriture(s) : 3.0"; Text = 'CONTROLE'; WeakEnd = $false; Weak = @('3.0'); Cmp = (New-CcCmp @{} @{ '3.0' = 4 }); Zones = @{ '0.0' = @{ Ok = $true } } }
$v10 = Invoke-CcFinish $chkO @{} @('4.0')
$chkO2 = $okChk.Clone(); $chkO2.Zones = @{ '0.0' = @{ Ok = $true } }; $chkO2.Cmp = New-CcCmp @{ '0.0' = 0 } @{ '0.0' = 0 }
$v10b = Invoke-CcFinish $chkO2 @{ ZoneKeys = @{ '0.0' = @{} } } @('4.0')
$v10c = Invoke-CcFinish $chkO2 @{ ZoneKeys = @{ '0.0' = @{} } }
Chk 'F11' (-not $v10.Ok -and $v10.V -ceq "RESTAURATION ÉCHOUÉE : 1 piste(s) au contenu différent de l'original après 5 réécriture(s) : 3.0" -and $v10b.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and $v10c.V -ceq 'RESTAURATION RÉUSSIE (avec réserve : protection reproduite, non vérifiée)' -and $v10b.Icon -ceq 'h1' -and $v10c.Icon -ceq 'h1') "ordre : contenu different + piste a risque + zones -> « $($v10.V) » ; piste a risque + zones -> « $($v10b.V) » ; zones seules -> « $($v10c.V) »"
# F11b (etape 5, reste de l etape 4) : zones reproduites : conseil « machine d'origine » dit une fois (texte de la copie de
# flux), phrase des zones sans lui ; anglais de meme
$n10c = ([regex]::Matches([string]$v10c.D, "machine d'origine")).Count; $n10b = ([regex]::Matches([string]$v10b.D, "machine d'origine")).Count
$v10e = Invoke-CcFinish $chkO2 @{ ZoneKeys = @{ '0.0' = @{} } } @() 'en'
$n10e = ([regex]::Matches([string]$v10e.D, 'original machine')).Count
Chk 'F11b' ($n10c -eq 1 -and $n10b -eq 1 -and $n10e -eq 1 -and ([string]$v10c.D).EndsWith(" 1 piste(s) à zones de vitesse décalée (protection contre la copie probable) : la copie reproduit ces zones, mesurées par le lecteur ALPHA. L'application ne peut pas vérifier que la protection fonctionnera.") -and ([string]$v10e.D).EndsWith(' The application cannot verify that the protection will work.')) "conseil : $n10c fois (zones seules), $n10b fois (zones et piste a risque), $n10e fois en anglais (1) : « $($v10c.D) »"
$v11 = Invoke-CcFinish $chkB @{ UnfKeys = @{ '79.0' = $true } } @() 'en'
$v11b = Invoke-CcFinish $chkW @{ JoinKeys = @{ '5.0' = $true } } @() 'en'
Chk 'F12' ($v11.D -ceq "The flux was copied. All judged tracks of the copy are healthy and their content is that of the original on the 2 track(s) compared with the original over the whole revolution; 1 other track(s), compared only around the index, have the content of the original there. 1 protected or unstable track(s), or track(s) with no common landmark, could not be compared with the original (2.0): a shift would not be seen there. Studio does not decode the sectors of a flux copy: try it on the original machine." -and $v11b.V -ceq 'RESTORE FINISHED, TO BE CHECKED' -and @($v11b.Log) -ccontains "Restore: track 5.0: content identical to the original; the original was already irregular there (write splice near the index).") "anglais : « $($v11.D) » ; « $($v11b.V) »"
$spl = @{ Tracks = @{}; Points = @('3.0'); Data = @('3.0', '4.0'); Risk = @('4.0') }
# Etape 5 (reste de l etape 4) : pistes de « Fin d'ecriture » comparees (Done/Slip) : ligne sans pistes non controlees
$chkA2 = $okChk.Clone(); $chkA2.Cmp = New-CcCmp @{ '0.0' = 0; '0.1' = 0; '3.0' = 0; '4.0' = 0 } @{ '0.0' = 0; '0.1' = 0; '3.0' = 0; '4.0' = 0 }
$v12 = Invoke-CcFinish $chkA2 @{} @() 'fr' $spl
$script:FluxWrite = @{ Src = ''; Splice = $true; Points = @('3.0'); NoFollow = @() }; $v12b = Invoke-CcFinish $chkA2 @{} @() 'fr' $spl; $script:FluxWrite = $null
$rl12 = @($v12.Rep | Where-Object { $_.StartsWith("Fin d'écriture") }); $rl12b = @($v12b.Rep | Where-Object { $_.StartsWith("Fin d'écriture") })
$ru12 = @($v12.Rep | Where-Object { $_.StartsWith('Règles      : ') })
Chk 'F13' ($rl12.Count -eq 1 -and $rl12[0] -ceq "Fin d'écriture : à l'index sur 2 piste(s) dont l'index tombe dans des données (3.0, 4.0)." -and $rl12b.Count -eq 1 -and $rl12b[0] -ceq "Fin d'écriture : placée dans un espace vide sur 1 piste(s) (3.0) ; à l'index sur 1 piste(s) dont l'index tombe dans des données (4.0)." -and $ru12.Count -eq 1 -and $ru12[0].Contains("contenu de chaque piste comparé à celui de l'original, autour de l'index compris ; pas de décodage des secteurs.")) "rapport (vraie Write-RestoreReport) : « $(if ($rl12.Count) { $rl12[0] }) » ; etape 5 : « $(if ($rl12b.Count) { $rl12b[0] }) » ; regles : contenu compare a l original"
# Cloture de l etape 4 : toutes les pistes dont l index tombe dans des donnees ont un point : pas de moitie vide ; sans
# comparaison faite (LastCheck sans Cmp) : « Regles » ne la promet pas
$spl2 = @{ Tracks = @{}; Points = @('3.0'); Data = @('3.0'); Risk = @() }
$script:FluxWrite = @{ Src = ''; Splice = $true; Points = @('3.0'); NoFollow = @() }; $v12c = Invoke-CcFinish $chkA2 @{} @() 'fr' $spl2; $script:FluxWrite = $null
$v12d = Invoke-CcFinish $okChk @{} @() 'fr' $spl
$rl12c = @($v12c.Rep | Where-Object { $_.StartsWith("Fin d'écriture") }); $ru12d = @($v12d.Rep | Where-Object { $_.StartsWith('Règles      : ') })
Chk 'F13b' ($rl12c.Count -eq 1 -and $rl12c[0] -ceq "Fin d'écriture : placée dans un espace vide sur 1 piste(s) (3.0)." -and $ru12d.Count -eq 1 -and $ru12d[0].EndsWith('pas de comparaison secteur par secteur.') -and -not $ru12d[0].Contains("comparé à celui de l'original")) "point sur toutes les pistes a risque : « $(if ($rl12c.Count) { $rl12c[0] }) » ; sans comparaison faite, regles : « …$(if ($ru12d.Count) { $ru12d[0].Substring([math]::Max(0, $ru12d[0].Length - 60)) }) »"
# F16 (etape 5, reste de l etape 4) : piste dont l index tombe dans des donnees, ignoree au controle (Excl 'ign' : ni (a) ni
# (b)) : citee « non controlee » a la fin de la ligne « Fin d'ecriture » ; sans fichier derive et avec ; piste non formatee
# de l original hors compte ; sans comparaison faite : rien ; anglais
$chkI = $okChk.Clone(); $chkI.Cmp = New-CcCmp @{ '4.0' = 0 } @{ '4.0' = 0 } @{ '3.0' = 'ign' }
$v16 = Invoke-CcFinish $chkI @{} @() 'fr' $spl
$script:FluxWrite = @{ Src = ''; Splice = $true; Points = @('3.0'); NoFollow = @() }; $v16b = Invoke-CcFinish $chkI @{} @() 'fr' $spl; $script:FluxWrite = $null
$v16c = Invoke-CcFinish $chkI @{ UnfKeys = @{ '3.0' = $true } } @() 'fr' $spl
$v16e = Invoke-CcFinish $chkI @{} @() 'en' $spl
$fe16 = @($v16.Rep | Where-Object { $_.StartsWith("Fin d'écriture") }); $fe16b = @($v16b.Rep | Where-Object { $_.StartsWith("Fin d'écriture") }); $fe16c = @($v16c.Rep | Where-Object { $_.StartsWith("Fin d'écriture") })
$fe16e = @($v16e.Rep | Where-Object { $_.StartsWith('Write end') }); $fe16d = @($v12d.Rep | Where-Object { $_.StartsWith("Fin d'écriture") })
# Cloture de l etape 5 : texte change (piste comparee sur le tour entier mais pas a travers l index : citee aussi, F16b)
$nc16 = " Non contrôlées à travers l'index : 1 de ces piste(s) (3.0), ignorées ou non comparables autour de l'index : le contrôle ne les a pas comparées à l'original à cet endroit."
Chk 'F16' ($fe16.Count -eq 1 -and $fe16[0] -ceq ("Fin d'écriture : à l'index sur 2 piste(s) dont l'index tombe dans des données (3.0, 4.0)." + $nc16) -and $fe16b.Count -eq 1 -and $fe16b[0] -ceq ("Fin d'écriture : placée dans un espace vide sur 1 piste(s) (3.0) ; à l'index sur 1 piste(s) dont l'index tombe dans des données (4.0)." + $nc16) -and
    $fe16c.Count -eq 1 -and -not $fe16c[0].Contains('Non contrôlées') -and $fe16d.Count -eq 1 -and -not $fe16d[0].Contains('Non contrôlées') -and $fe16e.Count -eq 1 -and $fe16e[0].EndsWith(' Not checked across the index: 1 of these track(s) (3.0), ignored or not comparable around the index: the check did not compare them with the original there.')) "rapport : « $(if ($fe16.Count) { $fe16[0] }) » ; avec le fichier derive : « $(if ($fe16b.Count) { $fe16b[0] }) » ; non formatee : rien ; sans comparaison : rien ; anglais « $(if ($fe16e.Count) { $fe16e[0] }) »"
# F16b (cloture de l etape 5) : piste comparee sur le tour entier (Done) mais pas a travers l index (absente de Slip) :
# citee « non controlee a travers l index » ; piste comparee des deux facons : non citee
$chkI2 = $okChk.Clone(); $chkI2.Cmp = New-CcCmp @{ '3.0' = 0; '4.0' = 0 } @{ '4.0' = 0 }
$v16f = Invoke-CcFinish $chkI2 @{} @() 'fr' $spl
$fe16f = @($v16f.Rep | Where-Object { $_.StartsWith("Fin d'écriture") })
Chk 'F16b' ($fe16f.Count -eq 1 -and $fe16f[0] -ceq ("Fin d'écriture : à l'index sur 2 piste(s) dont l'index tombe dans des données (3.0, 4.0)." + $nc16)) "rapport : « $(if ($fe16f.Count) { $fe16f[0] }) »"
# F17 (etape 5, reste de l etape 4) : Get-RestoreWeakOrigin sans les branches « critique » et « hors norme » (jamais
# atteintes : W7) : une telle piste tombe dans Other ; piste « a surveiller » (Lv 1) et raccord : inchanges
$rd17 = @{ Read = @{ OverKeys = @{ '8.0' = $true }; Lv = @{ '8.0' = 1; '9.0' = 2; '10.0' = 1; '11.0' = 0 }; JoinKeys = @{ '11.0' = $true } } }
$c17 = @{ Cmp = (New-CcCmp @{ '8.0' = 0; '9.0' = 0; '10.0' = 0; '11.0' = 0 } @{ '8.0' = 0; '9.0' = 0; '10.0' = 0; '11.0' = 0 }) }
$wo17 = Get-RestoreWeakOrigin $rd17 @('8.0', '9.0', '10.0', '11.0') $c17
Chk 'F17' ((@($wo17.Same) -join ',') -ceq '10.0,11.0' -and (@($wo17.Other) -join ',') -ceq '8.0,9.0' -and [string]$wo17.Why['10.0'] -ceq 'à surveiller' -and [string]$wo17.Why['11.0'] -ceq "raccord d'écriture près de l'index" -and -not $srcFn['Get-RestoreWeakOrigin'].Contains("(T 'critique')") -and -not $srcFn['Get-RestoreWeakOrigin'].Contains("(T 'hors norme')")) "Same « $(@($wo17.Same) -join ',') » (10.0 a surveiller, 11.0 raccord), Other « $(@($wo17.Other) -join ',') » (8.0 hors norme, 9.0 critique) ; branches retirees de la source"
# Cloture de l etape 4 : etape 7 de la barre de restauration (vraie Start-RestoreCompare) d une copie de flux
function Invoke-CcCompare($chk, $unf = $null) {   # $unf : pistes non formatees de l original
    $script:RsCalls.Clear(); $script:RLog.Clear()
    $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA'; Read = @{ WeakKeys = @{}; Edge = $null; UnfKeys = $unf }; Preserved = @(); Name = 'essai'; Start = (Get-Date); Steps = @{}; Plan = 'flux'; Report = $fRep; Choice = 'flux'; SpliceWarn = @() }
    $script:LastCheck = $chk
    Start-RestoreCompare
    if (Test-Path -LiteralPath $fRep) { Remove-Item -LiteralPath $fRep -Force }
    return @(@($script:RsCalls) | Where-Object { $_.StartsWith('step 7 ') })
}
$s7a = Invoke-CcCompare $chkA
$chkD = $chkO.Clone(); $chkD.Cmp = New-CcCmp @{ '2.0' = 0 } @{ '2.0' = 0; '3.0' = 4 }; $chkD.Cmp.Diff = @('3.0')
$s7b = Invoke-CcCompare $chkD
$chkY = $okChk.Clone(); $chkY.Cmp = New-CcCmp @{} @{}; $chkY.Cmp.Why = 'original illisible'
$s7c = Invoke-CcCompare $chkY
$s7d = Invoke-CcCompare $okChk
Chk 'F14' (($s7a -join '/') -ceq "step 7 ok|contenu de 2 piste(s) comparé à l'original, aucune différence" -and ($s7b -join '/') -ceq "step 7 fail|contenu différent de l'original sur 1 piste(s), 2 comparée(s)" -and ($s7c -join '/') -ceq 'step 7 skip|comparaison du contenu non faite, original illisible' -and ($s7d -join '/') -ceq 'step 7 skip|comparaison du contenu non faite pour cette copie') "etape 7 : « $($s7a -join '/') » ; « $($s7b -join '/') » ; « $($s7c -join '/') » ; « $($s7d -join '/') »"
# Cloture de l etape 4 : echec du seul fait de pistes glissees ((b) seule) : la cause est dite, pas « autre disquette »
$chkS = $chkO.Clone(); $chkS.Cmp = New-CcCmp @{ '3.0' = 0 } @{ '3.0' = 4 }; $chkS.Cmp.Diff = @('3.0')
$v15 = Invoke-CcFinish $chkS
$chkS2 = $chkO.Clone(); $chkS2.Cmp = New-CcCmp @{ '3.0' = 2 } @{ '3.0' = 4 }; $chkS2.Cmp.Diff = @('3.0')
$v15b = Invoke-CcFinish $chkS2
$script:FluxWrite = @{ Src = ''; Splice = $true; Points = @('3.0'); NoFollow = @() }; $v15c = Invoke-CcFinish $chkS @{} @() 'fr' @{ Tracks = @{}; Points = @('3.0'); Data = @('3.0'); Risk = @() }; $script:FluxWrite = $null
# F15b (cloture de l etape 5) : piste seulement glissee (3.0) ET piste au contenu different par (a) (4.0) : chaque raison a
# sa phrase ; le conseil d une autre disquette ne vaut que pour 4.0. Piste faible hors Diff (5.0) : a revoir aussi
$chkM = $chkO.Clone(); $chkM.Weak = @('3.0', '4.0'); $chkM.Cmp = New-CcCmp @{ '3.0' = 0; '4.0' = 2 } @{ '3.0' = 4; '4.0' = 4 }; $chkM.Cmp.Diff = @('3.0', '4.0')
$v15m = Invoke-CcFinish $chkM
$chkM2 = $chkM.Clone(); $chkM2.Weak = @('3.0', '5.0'); $chkM2.Cmp = New-CcCmp @{ '3.0' = 0 } @{ '3.0' = 4 }; $chkM2.Cmp.Diff = @('3.0')
$v15n = Invoke-CcFinish $chkM2
$tSl = "Les données de 1 piste(s) (3.0) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien."
Chk 'F15b' (-not $v15m.Ok -and $v15m.D -ceq ($tSl + ' Pistes à revoir : 4.0 : essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur. Le détail est dans le rapport.') -and
    $v15n.D -ceq ($tSl + ' Pistes à revoir : 5.0 : essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur. Le détail est dans le rapport.')) "glissee + differente : « $($v15m.D) » ; glissee + faible : « $($v15n.D) »"
Chk 'F15' (-not $v15.Ok -and $v15.D -ceq "Les données de 1 piste(s) (3.0) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien. Le détail est dans le rapport." -and $v15b.D.StartsWith('Essayez une autre disquette') -and $v15c.D.StartsWith('Essayez une autre disquette')) "piste seulement glissee : « $($v15.D) » ; contenu aussi different par (a) : « $($v15b.D) » ; piste ecrite avec un point : « $($v15c.D) »"
# F18 (12.15 rc3) : cas A, ce que la comparaison a vu : 5.0 et 0.0 comparees, 1.0 seulement autour de l index, 79.0 non
# formatee hors du compte, 2.0 exclue (citee) ; piste a zones seule (7.0, decalee pour (b)) : aucune promesse sur le contenu.
# Etape du controle en avertissement, une fois ; jamais touchee quand la restauration reussit ou echoue
$chkA18 = $chkW.Clone(); $chkA18.Cmp = New-CcCmp @{ '0.0' = 0; '5.0' = 0; '79.0' = 0 } @{ '0.0' = 0; '5.0' = 0; '1.0' = 0; '79.0' = 0 } @{ '2.0' = 'ign' }
$v18 = Invoke-CcFinish $chkA18 @{ JoinKeys = @{ '5.0' = $true }; UnfKeys = @{ '79.0' = $true } }
$v18e = Invoke-CcFinish $chkA18 @{ JoinKeys = @{ '5.0' = $true }; UnfKeys = @{ '79.0' = $true } } @() 'en'
$t18 = "1 piste(s) reste(nt) faible(s) ({0}) ; l'original y était déjà irrégulier à la lecture. Une autre disquette de destination n'y changerait probablement rien. Essayez la copie sur la machine d'origine."
$v18z = Invoke-CcFinish $chkZ @{ ZoneKeys = @{ '7.0' = @{} } }
$chkZ18 = $chkZ.Clone(); $chkZ18.Cmp = New-CcCmp @{} @{ '7.0' = 0; '8.0' = 0 }; $v18y = Invoke-CcFinish $chkZ18 @{ ZoneKeys = @{ '7.0' = @{} } }
$s18 = @(@($v18.Steps) | Where-Object { $_.StartsWith('step ') })
$v18f = Invoke-CcFinish $chkW2 @{ JoinKeys = @{ '5.0' = $true } }; $v18k = Invoke-CcFinish $chkA
Chk 'F18' ($v18.D -ceq ("Le contenu de la copie est celui de l'original sur les 2 piste(s) comparées sur le tour entier ; 1 autre(s) piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original. " + ($t18 -f '5.0') + ($nc3 -f '2.0')) -and
    $v18e.D.StartsWith('The content of the copy is that of the original on the 2 track(s) compared over the whole revolution; 1 other track(s), compared only around the index, have the content of the original there. 1 track(s) remain weak (5.0); the original was already irregular there when read.') -and $v18e.D.Contains(' Try the copy on the original machine.') -and
    $v18z.D.StartsWith($t18 -f '7.0') -and -not $v18z.D.Contains('contenu de la copie') -and $v18y.D.StartsWith("2 piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original. " + ($t18 -f '7.0'))) "cas A : « $($v18.D) » ; anglais « $($v18e.D) » ; piste a zones seule : « $($v18z.D) » ; seulement autour de l index : « $($v18y.D) »"
Chk 'F18b' (($s18 -join '/') -ceq 'step 6 warn|1 piste(s) faible(s) : 5.0' -and $v18.ToCheck -and $v5.ToCheck -and -not $v18f.ToCheck -and -not $v18k.ToCheck -and @(@($v18f.Steps) + @($v18k.Steps) + @($v5.Steps) | Where-Object { $_.StartsWith('step ') }).Count -eq 0) "« a verifier » : etape du controle « $($s18 -join '/') » ; etat transmis a la barre d etat (cas A $($v18.ToCheck), piste a risque $($v5.ToCheck)) ; echec et reussite : etape inchangee, etat non pose ($($v18f.ToCheck), $($v18k.ToCheck))"
# F19 (12.15 rc3) : reglage du point de fin d ecriture decoche : pistes de l original dont l index tombe dans des donnees
# (3.0, 4.0, 6.0), espace vide sur pour 3.0 et 4.0 seulement
$sp19 = @{ Tracks = @{}; Points = @('3.0', '4.0', '9.0'); Data = @('3.0', '4.0', '6.0'); Risk = @('6.0') }
$tFx = "{0} piste(s) ({1}) ont un contenu décalé ou différent de l'original, et leur écriture finit à l'index, au milieu des données. Une autre disquette de destination n'y changerait probablement rien : cochez « Placer la fin de l'écriture d'une copie de flux dans un espace vide » dans la page « Paramètres », puis relancez la restauration."
$tRv = ' Pistes à revoir : {0} : essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur.'; $tEnd = ' Le détail est dans le rapport.'
$tS6 = " Les données de 1 piste(s) (6.0) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien."
$c19 = $chkM.Clone(); $c19.Weak = @('3.0', '4.0', '5.0', '6.0', '8.0', '9.0'); $c19.Cmp = New-CcCmp @{ '3.0' = 0; '4.0' = 2; '6.0' = 0; '8.0' = 5; '9.0' = 3 } @{ '3.0' = 4; '4.0' = 4; '6.0' = 2; '8.0' = 0; '9.0' = 1 }; $c19.Cmp.Diff = @('3.0', '4.0', '6.0', '8.0', '9.0')
$c19b = $chkS2.Clone(); $c19b.Cmp = New-CcCmp @{ '4.0' = 3 } @{ '4.0' = 0 }; $c19b.Cmp.Diff = @('4.0'); $c19b.Weak = @('4.0')
$c19e = $chkS2.Clone(); $c19e.Cmp = New-CcCmp @{ '4.0' = 3 } @{ '4.0' = 2 }; $c19e.Cmp.Diff = @('4.0'); $c19e.Weak = @('4.0')
$c19f = $chkS2.Clone(); $c19f.Cmp = New-CcCmp @{ '4.0' = 3 } @{}; $c19f.Cmp.Diff = @('4.0'); $c19f.Weak = @('4.0')
$c19g = $chkM.Clone(); $c19g.Weak = @('3.0', '4.0'); $c19g.Cmp = New-CcCmp @{ '3.0' = 0; '4.0' = 3 } @{ '3.0' = 4; '4.0' = 0 }; $c19g.Cmp.Diff = @('3.0', '4.0')
$c19c = $chkS.Clone(); $c19c.WeakEnd = $true; $c19c.Weak = @('3.0', '5.0'); $c19c.Cmp = New-CcCmp @{ '3.0' = 0; '5.0' = 0 } @{ '3.0' = 4; '5.0' = 0 }; $c19c.Cmp.Diff = @('3.0')
$c19d = $chkS.Clone(); $c19d.Weak = @('6.0'); $c19d.Cmp = New-CcCmp @{ '6.0' = 0 } @{ '6.0' = 4 }; $c19d.Cmp.Diff = @('6.0')
$sv19 = $script:FluxSpliceOn; $script:FluxSpliceOn = $false
$q191 = Invoke-CcFinish $chkS @{} @() 'fr' $sp19; $q192 = Invoke-CcFinish $c19b @{} @() 'fr' $sp19; $q193 = Invoke-CcFinish $c19 @{} @() 'fr' $sp19
$q194 = Invoke-CcFinish $c19c @{ JoinKeys = @{ '5.0' = $true } } @() 'fr' $sp19; $q195 = Invoke-CcFinish $c19d @{} @() 'fr' $sp19
$q196 = Invoke-CcFinish $chkS @{} @() 'en' $sp19; $q197 = Invoke-CcFinish $chkS @{} @() 'fr' $sp19 @{ FakeIndex = $true }
$q19e = Invoke-CcFinish $c19e @{} @() 'fr' $sp19; $q19f = Invoke-CcFinish $c19f @{} @() 'fr' $sp19; $q19g = Invoke-CcFinish $c19g @{} @() 'fr' $sp19
$script:FluxSpliceOn = $true; $q198 = Invoke-CcFinish $chkS @{} @() 'fr' $sp19; $script:FluxSpliceOn = $sv19
# Cloture (attendu change) : 4.0 differente sur le tour, sans ecart a travers l index : la fin d ecriture n est pas en cause
Chk 'F19d' ($q192.D -ceq 'Essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur. Le détail est dans le rapport.' -and $q19g.D -ceq (($tFx -f '1', '3.0') + ($tRv -f '4.0') + $tEnd)) "piste differente sans ecart a travers l index : « $($q192.D) » ; avec une piste decalee : « $($q19g.D) »"
Chk 'F19' (-not $q191.Ok -and $q191.D -ceq (($tFx -f '1', '3.0') + $tEnd) -and $q19e.D -ceq (($tFx -f '1', '4.0') + $tEnd) -and $q19f.D -ceq $q19e.D -and $q196.D.Contains('tick "Place the write end of a flux copy in an empty space" in the "Settings" page, then run the restore again.')) "reglage decoche : piste decalee « $($q191.D) » ; piste differente sur le tour et a travers l index, ou non comparee a travers l index « $($q19e.D) » ; anglais « $($q196.D) »"
Chk 'F19b' ($q193.D -ceq (($tFx -f '2', '3.0, 4.0') + $tS6 + ($tRv -f '5.0, 8.0, 9.0') + $tEnd) -and $q194.D -ceq (($tFx -f '1', '3.0') + " Pistes au même contenu que l'original, déjà irrégulières sur l'original : 5.0." + $tEnd)) "melange : « $($q193.D) » ; avec une piste faible au contenu de l original : « $($q194.D) »"
Chk 'F19c' ($q195.D -ceq ($tS6.Trim() + $tEnd) -and $q197.D -ceq $v15.D -and $q198.D -ceq $v15.D) "conseil de cocher absent : piste sans espace vide sur « $($q195.D) », index simule, reglage coche"
# F21 (cloture) : comparaison non faite pour toute la copie (options : Cmp absent ; original illisible : Cmp.Why) et piste hors
# norme non comptee : la copie entiere est dite non comparee, jamais cette seule piste ; sans piste hors norme : texte d avant
$c21 = $chkA.Clone(); $c21.Cmp = $null; $c21.Uncmp = @('70.0'); $c21y = $chkA.Clone(); $c21y.Cmp = New-CcCmp @{} @{}; $c21y.Cmp.Why = 'original illisible'; $c21y.Uncmp = @('70.0')
$c21z = $chkA.Clone(); $c21z.Cmp = $null
$v21 = Invoke-CcFinish $c21; $v21y = Invoke-CcFinish $c21y; $v21e = Invoke-CcFinish $c21 @{} @() 'en'; $v21z = Invoke-CcFinish $c21z
$t21 = "Le flux a été recopié et toutes les pistes jugées de la copie sont saines. Le contenu de la copie n'a pas été comparé à celui de l'original : un décalage n'y serait pas vu. 1 piste(s) déjà irrégulière(s) sur l'original (70.0) : non comptée(s) comme saine(s). Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine."
Chk 'F21' ($v21.D -ceq $t21 -and $v21y.D -ceq $t21 -and $v21e.D -ceq 'The flux was copied and all judged tracks of the copy are healthy. The content of the copy was not compared with that of the original: a shift would not be seen. 1 track(s) already irregular on the original (70.0): not counted as healthy. Studio does not decode the sectors of a flux copy: try it on the original machine.' -and
    $v21z.D.StartsWith("Le flux a été recopié et toutes les pistes de la copie sont saines. Sans format, la copie n'est pas comparée")) "copie non comparee, piste hors norme : « $($v21.D) » ; avec une raison d echec : meme texte $($v21y.D -ceq $t21) ; anglais « $($v21e.D) » ; sans piste hors norme : « $($v21z.D) »"
# F20 (12.15 rc3) : duree du rapport : part d attente du changement de disquette (Restore.WaitSec, attente encore ouverte)
$n20 = Get-Date
$d20 = @(@{}, @{ WaitSec = 0.4 }, @{ Start = $n20.AddSeconds(-954); WaitSec = 125.0 }, @{ Start = $n20.AddSeconds(-954); WaitSec = 60.0; WaitStart = $n20.AddSeconds(-65) })
$l20 = @(foreach ($m20 in $d20) { $q20 = Invoke-CcFinish $chkA @{} @() 'fr' $null $m20; @($q20.Rep | Where-Object { $_.StartsWith('Date  ') })[0] })
$q20e = Invoke-CcFinish $chkA @{} @() 'en' $null $d20[2]; $l20e = @($q20e.Rep | Where-Object { $_.StartsWith('Date  ') })[0]
Chk 'F20' ($l20[0] -match ', durée \d+ s$' -and $l20[1] -match ', durée \d+ s$' -and $l20[2] -match ", durée 15 min 5\d s \(dont 2 min 05 s d'attente du changement de disquette\)$" -and $l20[3] -match ", durée 15 min 5\d s \(dont 2 min 0\d s d'attente du changement de disquette\)$" -and $l20e -match ', duration 15 min 5\d s \(including 2 min 05 s waiting for the disk change\)$') "« $($l20 -join ' » ; « ') » ; anglais « $l20e »"
$script:Restore = $null; $script:LastCheck = $null

'--- V : vraie Complete-WriteCheck (LastCheck.Cmp, WeakEnd) puis vraie Finish-Restore'
# Etape 5 (reste de l etape 4). Original $fWO (W) ; copies : $fV1 identique sauf 0.1 glissee de 3 cellules a l index (vue
# par (b) seule), $fV0 identique. Vraie Invoke-WriteCheckAnalysis (Max 0, raccord tolere : Rep.JoinRef de W) qui appelle la
# vraie Complete-WriteCheck (bouchons : interface, memoire du lecteur cible, suite de la restauration). V3 : copie
# identique sans Rep.JoinRef (raccord de 0.0 et 1.1 compte : pistes faibles au contenu de l original), analyse finie par le
# bouchon de W, Round et Max poses a 1 (passe de reecriture supposee faite), puis vraie Complete-WriteCheck
$fV1 = Join-Path $here 'cc-v-copie-glissee.scp'; $fV0 = Join-Path $here 'cc-v-copie-identique.scp'
Write-CcScp $fV1 @{ 0 = @($f0, $f0, $f0); 1 = (Get-CcFlux (New-CcSlip $w1 3 3)); 2 = @($f2, $f2, $f2); 3 = @($f3, $f3, $f3) } 3
Write-CcScp $fV0 @{ 0 = @($f0, $f0, $f0); 1 = @($f1, $f1, $f1); 2 = @($f2, $f2, $f2); 3 = @($f3, $f3, $f3) } 3
function New-CcVRep([string]$copy, $joinRef, [int]$max = 0) {
    $script:WriteTracks = @{}; $script:WriteRetries = @{}; $script:RLog.Clear(); $script:WcaEnd = 0
    $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' }
    $sc = @{}; foreach ($k in '0.0', '0.1', '1.0', '1.1') { $sc[$k] = $true }
    $script:Rep = @{ Round = 0; Max = $max; Scope = $sc; Scps = @($copy); State = @{}; Retries = @{}; Rewrites = @{}; Written = @{}; Weak = @(); Ignore = @{}
                     ReadOpts = @(); Base = @(); Common = @(); EraseMode = 'hfreq'; UserTSpec = ''; Image = 'copie.scp'; Pending = (New-Object 'System.Collections.Generic.Queue[string[]]'); SpliceRef = $fWO; JoinRef = $joinRef }
    Start-ContentRef $script:Rep
    return $script:Rep
}
# V3, premiere moitie : bouchon de W encore en place
$rV3 = New-CcVRep $fV0 $null
Invoke-WriteCheckAnalysis
$rV3w = (@($rV3.Weak) -join ','); $rV3.Round = 1; $rV3.Max = 1; $rV3.Rewrites = @{ '0.0' = 1; '1.1' = 1 }
# Vraie Complete-WriteCheck (texte de 170, gardee dans $srcFn) a la place du bouchon de W
$gV = Join-Path $here 'gen-controle-copie-v.ps1'
[System.IO.File]::WriteAllText($gV, ($srcFn['Complete-WriteCheck'] + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gV
Remove-Item -LiteralPath $gV -Force
$script:VCalls = New-Object System.Collections.Generic.List[string]
function Show-WriteCheckTable($rep) { $script:VCalls.Add('table') }
function Complete-TargetWriteMemory([bool]$ok, $rep) { $script:VCalls.Add('memoire') }
function Set-SeqEnd([string]$t, [string]$k) { $script:VCalls.Add("barre $k|$t") }
function Set-QualityCheckState([int]$l, [string]$t, [string]$s, [int]$n) { $script:VCalls.Add("carte $l") }
function Set-WCalVerdict([string]$t, [string]$k) { $script:VCalls.Add("verdict $k") }
function Invoke-RestoreNext { $script:VCalls.Add('suite') }
function Stop-Restore([string]$why) { $script:VCalls.Add("arret $why") }
function Exit-CheckTab([switch]$Stay) { $script:VCalls.Add('onglet') }
$script:LastCheckScore = $null; $script:ContentOff = @{}
function Invoke-CcV([string]$copy) {
    $script:VCalls.Clear(); $script:LastCheck = $null
    $null = New-CcVRep $copy $jrW
    Invoke-WriteCheckAnalysis
    $script:Restore = $null
    return $script:LastCheck
}
# Cloture de l etape 5 (attendu change) : bilan court d une piste seulement decalee : « seulement décalée(s) près de
# l'index » au lieu de « au contenu différent de l'original après 0 réécriture(s) »
$lc1 = Invoke-CcV $fV1; $calls1 = @($script:VCalls)
$v1f = Invoke-CcFinish $lc1
$eV1 = "Les données de 1 piste(s) (0.1) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien. Le détail est dans le rapport."
Chk 'V1' ($lc1 -and -not $lc1.Ok -and $lc1.Cmp -and -not $lc1.Cmp.Why -and (@($lc1.Cmp.Diff) -join ',') -ceq '0.1' -and [int]$lc1.Cmp.Slip['0.1'] -gt 0 -and [int]$lc1.Cmp.Done['0.1'] -eq 0 -and -not $lc1.WeakEnd -and (@($lc1.Weak) -join ',') -ceq '0.1' -and
    $calls1 -ccontains 'suite' -and $null -eq $script:Rep -and -not $v1f.Ok -and $v1f.V -ceq "RESTAURATION ÉCHOUÉE : 1 piste(s) seulement décalée(s) près de l'index : 0.1" -and $v1f.D -ceq $eV1) "copie glissee sur 0.1 : LastCheck Ok $(if ($lc1) { $lc1.Ok }), Cmp.Diff « $(if ($lc1 -and $lc1.Cmp) { @($lc1.Cmp.Diff) -join ',' }) », (b) $(if ($lc1 -and $lc1.Cmp) { $lc1.Cmp.Slip['0.1'] }), (a) $(if ($lc1 -and $lc1.Cmp) { $lc1.Cmp.Done['0.1'] }), WeakEnd $(if ($lc1) { $lc1.WeakEnd }) ; restauration : « $($v1f.V) » / « $($v1f.D) »"
$lc0 = Invoke-CcV $fV0
$v0f = Invoke-CcFinish $lc0
Chk 'V2' ($lc0 -and $lc0.Ok -and $lc0.Cmp -and -not $lc0.Cmp.Why -and @($lc0.Cmp.Diff).Count -eq 0 -and $lc0.Cmp.Done.Count -eq 4 -and -not $lc0.WeakEnd -and @($lc0.Weak).Count -eq 0 -and $v0f.Ok -and $v0f.V -ceq 'RESTAURATION RÉUSSIE' -and
    $v0f.D -ceq "Le flux a été recopié. Toutes les pistes de la copie sont saines et leur contenu est celui de l'original. Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.") "copie identique : LastCheck Ok $(if ($lc0) { $lc0.Ok }), $(if ($lc0 -and $lc0.Cmp) { $lc0.Cmp.Done.Count }) pistes comparees par (a), Diff vide, WeakEnd $(if ($lc0) { $lc0.WeakEnd }) ; restauration : « $($v0f.V) » / « $($v0f.D) »"
$script:VCalls.Clear(); $script:LastCheck = $null; $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' }; $script:Rep = $rV3
Complete-WriteCheck
$lc3 = $script:LastCheck; $script:Restore = $null
$v3f = Invoke-CcFinish $lc3 @{ JoinKeys = @{ '0.0' = $true; '1.1' = $true } }
$v3g = Invoke-CcFinish $lc3 @{}
Chk 'V3' ($rV3w -ceq '0.0,1.1' -and $lc3 -and -not $lc3.Ok -and $lc3.WeakEnd -and @($lc3.Cmp.Diff).Count -eq 0 -and ([string]$lc3.Text).StartsWith('CONTRÔLE APRÈS ÉCRITURE : 2 piste(s) encore faible(s) après 1 passe(s) de réécriture : 0.0, 1.1') -and
    $v3f.Ok -and $v3f.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and ([string]$v3f.D).StartsWith("Le contenu de la copie est celui de l'original sur les 4 piste(s) comparées. 2 piste(s) reste(nt) faible(s) (0.0, 1.1) ;") -and -not $v3g.Ok) "pistes au raccord restees faibles ($rV3w) : WeakEnd $(if ($lc3) { $lc3.WeakEnd }), « $(if ($lc3) { $lc3.Text }) » ; original au raccord : « $($v3f.V) » ; original regulier : « $($v3g.V) »"
foreach ($p in @($fV1, $fV0)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$script:Restore = $null; $script:LastCheck = $null; $script:Rep = $null

'--- N : etape 10 (12.15 rc3), pistes hors norme, non comparees, non formatees, juste hors de leur classe, sans repere'
# Original : 0.0, 1.0 et 1.1 saines, 0.1 hors norme (8 hors classe par tour au milieu des donnees, plus de
# ScpStructMax reproductibles : tous comptes) dont l index tombe dans des donnees
$nX = [int[]]$f1.Clone(); for ($i = 0; $i -lt 8; $i++) { $nX[12000 + 40 * $i] = 5000 }
function Set-CcNsDamage([int[]]$f, [int]$i0) { $g = [int[]]$f.Clone(); for ($i = $i0; $i -lt $i0 + 60; $i++) { $g[$i] = $(if ($i % 2) { 4000 } else { 6000 }) }; return , $g }
function Add-CcSlipNs([int[]]$f) { $g = [int[]]$f.Clone(); $g[0] += 6000; return , $g }
$fNO = Join-Path $here 'cc-n-original.scp'; $fNC = Join-Path $here 'cc-n-copie.scp'
function Invoke-CcN([object[]]$orig, [object[]]$copy, $setup = $null, [int]$tnO = 1) {
    # vraies Complete-RestoreRead, Set-RestoreRepRules, Invoke-WriteCheckAnalysis (Max 0), Complete-WriteCheck, puis
    # Finish-Restore avec les pistes a verifier de la lecture ; $orig, $copy : tours de la piste $tnO, les autres identiques
    $o = @{ 0 = @($f2, $f2, $f2); 1 = @($f2, $f2, $f2); 2 = @($f2, $f2, $f2); 3 = @($f2, $f2, $f2) }; $c = $o.Clone(); $o[$tnO] = $orig; if ($copy) { $c[$tnO] = $copy } else { $c.Remove($tnO) }   # sans tours : piste absente de la copie
    Write-CcScp $fNO $o 3; Write-CcScp $fNC $c 3
    $script:RLog.Clear(); $script:RsCalls.Clear(); $script:GwCapture = $null; $script:FluxSplicePlanCache = $null; $script:FluxSpliceOn = $false; $script:FluxWrite = $null
    $script:Restore = @{ Orig = $fNO; Mode = 'flux'; FakeIndex = $false; Choice = 'flux'; Drive = 'ALPHA'; FluxWhy = '' }
    Complete-RestoreRead
    $rs = $script:Restore; if ($setup) { & $setup $rs }
    $null = New-CcVRep $fNC $null; $script:Restore = $rs; $script:Rep.SpliceRef = ''; Set-RestoreRepRules; Start-ContentRef $script:Rep
    $script:LastCheck = $null; $rep = $script:Rep; $script:RLog.Clear()
    Invoke-WriteCheckAnalysis
    $lg = @($script:RLog); $lc = $script:LastCheck; $script:Restore = $null
    $fin = Invoke-CcFinish $lc $rs.Read @($rs.SpliceWarn)
    $script:FluxSpliceOn = $true
    return @{ Read = $rs.Read; Warn = @($rs.SpliceWarn); Rep = $rep; Lc = $lc; Log = $lg; Fin = $fin }
}
$same3 = @($nX, $nX, $nX); $nS = Add-CcSlipNs $nX
$n1 = Invoke-CcN $same3 @($nX, $nS, $nS)
Chk 'N1' ((@($n1.Read.OverKeys.Keys) -join ',') -ceq '0.1' -and @($n1.Warn) -contains '0.1' -and [int]$n1.Lc.Cmp.Slip['0.1'] -gt 0 -and (@($n1.Lc.Weak) -join ',') -ceq '0.1' -and -not $n1.Lc.Ok -and [int]$n1.Lc.Healthy -eq 3 -and [string]$n1.Lc.Map['0.1'] -ceq 'bad' -and
    [int]$n1.Rep.Content.SlipOnly['0.1'] -eq 0 -and $n1.Fin.V -ceq "RESTAURATION ÉCHOUÉE : 1 piste(s) seulement décalée(s) près de l'index : 0.1") "piste hors norme de l original ($(@($n1.Read.OverKeys.Keys) -join ',')) glissee de 3 cellules a l index : (b) $($n1.Lc.Cmp.Slip['0.1']), faible « $(@($n1.Lc.Weak) -join ',') », $($n1.Lc.Healthy) saines (3), point d attention « $($n1.Warn -join ',') », carte $($n1.Lc.Map['0.1']), seulement decalee : $($n1.Rep.Content.SlipOnly['0.1']), « $($n1.Fin.V) »"
$n2 = Invoke-CcN $same3 $same3
Chk 'N2' ([int]$n2.Lc.Cmp.Done['0.1'] -eq 0 -and $n2.Lc.Cmp.Done.ContainsKey('0.1') -and $n2.Lc.Cmp.Slip.ContainsKey('0.1') -and [int]$n2.Lc.Cmp.Slip['0.1'] -eq 0 -and $n2.Lc.Ok -and @($n2.Lc.Uncmp).Count -eq 0 -and $n2.Fin.V -ceq 'RESTAURATION RÉUSSIE') "meme piste, copie identique : comparee des deux facons, sans difference ; « $($n2.Fin.V) » ; « $($n2.Lc.Text) »"
# Cloture : meme compte a l ecran et au bilan : la piste non comptee est citee
Chk 'N2t' ([int]$n2.Lc.Healthy -eq 3 -and [string]$n2.Lc.Text -ceq "CONTRÔLE APRÈS ÉCRITURE : 3/4 pistes saines, 1 piste(s) déjà hors norme dans l'original non comptée(s) : 0.1" -and @($n2.Lc.Cmp.Near).Count -eq 0 -and
    [string]$n2.Fin.D -ceq "Le flux a été recopié. Toutes les pistes jugées de la copie sont saines et leur contenu est celui de l'original sur les 4 piste(s) comparées à l'original. 1 piste(s) déjà irrégulière(s) sur l'original (0.1) : non comptée(s) comme saine(s). Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.") "piste hors norme comparee sans difference, non comptee : « $($n2.Fin.D) »"
# N2b : 60 intervalles abimes a moins de 1 ms des endroits irreguliers (12000 a 12280) : non vus par la comparaison retenue :
# reserve au journal, au bilan et a l ecran ; plus loin (12600) : differente
$b2 = @(); $rs2 = @()
$jr2 = "Contrôle de la copie : sur 1 piste(s) déjà irrégulière(s) sur l'original (0.1), la copie diffère de l'original près des endroits irréguliers de celui-ci : une vraie différence n'y serait pas distinguée. Le reste de ces pistes est comparé. Constat seul : elles ne sont pas réécrites pour cela."
$ja2 = "Contrôle de la copie : contenu comparé à l'original sur 4 piste(s), à travers l'index compris : aucune autre différence."
$de2 = "Le flux a été recopié. Toutes les pistes jugées de la copie sont saines et leur contenu est celui de l'original sur les 3 piste(s) comparées à l'original. Sur 1 piste(s) déjà irrégulière(s) sur l'original (0.1), la copie diffère de l'original près des endroits irréguliers de celui-ci : une vraie différence n'y serait pas distinguée. Le reste de ces pistes a le contenu de l'original. 1 piste(s) déjà irrégulière(s) sur l'original (0.1) : non comptée(s) comme saine(s). Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine."
foreach ($at in 11900, 12290, 12400) {
    $g2 = Set-CcNsDamage $nX $at; $x2 = Invoke-CcN $same3 @($g2, $g2, $g2); $rs2 += "$at : $($x2.Fin.V)"
    if ([int]$x2.Lc.Cmp.Done['0.1'] -ne 0 -or (@($x2.Lc.Cmp.Near) -join ',') -cne '0.1' -or [int]$x2.Lc.Healthy -ne 3) { $b2 += "$at : retenu $($x2.Lc.Cmp.Done['0.1']), reserve « $(@($x2.Lc.Cmp.Near) -join ',') »" }
    if (@($x2.Log | Where-Object { $_ -ceq $jr2 }).Count -ne 1 -or @($x2.Log | Where-Object { $_ -ceq $ja2 }).Count -ne 1 -or @($x2.Log | Where-Object { $_.EndsWith(': aucune différence.') }).Count) { $b2 += "$at : journal « $(@($x2.Log) -join ' / ') »" }
    if (-not ([string]$x2.Lc.Text).EndsWith(" ; 1 piste(s) comparée(s) sauf près des endroits irréguliers de l'original (une différence n'y serait pas distinguée) : 0.1")) { $b2 += "$at : bilan « $($x2.Lc.Text) »" }
    if ([string]$x2.Fin.D -cne $de2) { $b2 += "$at : ecran « $($x2.Fin.D) »" }
}
$g2 = Set-CcNsDamage $nX 12600; $x2 = Invoke-CcN $same3 @($g2, $g2, $g2)
Chk 'N2b' ($b2.Count -eq 0 -and [int]$x2.Lc.Cmp.Done['0.1'] -gt 0 -and @($x2.Lc.Cmp.Near).Count -eq 0 -and (@($x2.Lc.Weak) -join ',') -ceq '0.1') "abimee pres des endroits irreguliers ($($rs2 -join ' ; ')) : reserve au journal, au bilan et a l ecran ; a 12600 : $($x2.Lc.Cmp.Done['0.1']) bloc(s), faible « $(@($x2.Lc.Weak) -join ',') » ; ecarts : $(if ($b2.Count) { $b2 -join ' | ' } else { 'aucun' })"
# N2c : etape 7 de la page (vraie Start-RestoreCompare) avec cette reserve, et sans
$s2c = @(foreach ($nr in '0.1', '') { $lk = $n2.Lc.Clone(); $lk.Cmp = $n2.Lc.Cmp.Clone(); $lk.Cmp.Near = @($nr | Where-Object { $_ }); (Invoke-CcCompare $lk) -join '/' })
$script:Restore = $null; $script:LastCheck = $null
Chk 'N2c' ($s2c[0] -ceq "step 7 ok|contenu de 4 piste(s) comparé à l'original, aucune différence (sauf près des endroits irréguliers de l'original sur 1 piste(s), où une différence ne serait pas distinguée)" -and $s2c[1] -ceq "step 7 ok|contenu de 4 piste(s) comparé à l'original, aucune différence") "etape 7 : « $($s2c -join ' » ; « ') »"
# Hors classe de l original relus a 2 ou 3 cellules sur la copie : pas une difference ; meme copie abimee ailleurs : differente
$nY = [int[]]$nX.Clone(); for ($i = 0; $i -lt 8; $i++) { $nY[12000 + 40 * $i] = $(if ($i % 2) { 4000 } else { 6000 }) }
$n3 = Invoke-CcN $same3 @($nY, $nY, $nY); $nYd = Set-CcNsDamage $nY 20000; $n3d = Invoke-CcN $same3 @($nYd, $nYd, $nYd)
$raw3 = Compare-TrackContent @{ Flux = $nX; DurNs = [double](Get-CcSum $nX) } @(@{ Flux = $nY; DurNs = [double](Get-CcSum $nY) }) 2000 1000000
Chk 'N3' ([int]$raw3.Miss -gt 0 -and $n3.Lc.Cmp.Done.ContainsKey('0.1') -and [int]$n3.Lc.Cmp.Done['0.1'] -eq 0 -and @($n3.Lc.Weak).Count -eq 0 -and [int]$n3d.Lc.Cmp.Done['0.1'] -gt 0 -and (@($n3d.Lc.Weak) -join ',') -ceq '0.1') "hors classe de l original dans une classe sur la copie : $($raw3.Miss) bloc(s) sans les fenetres, $($n3.Lc.Cmp.Done['0.1']) avec ; abimee a 8 000 intervalles de la : $($n3d.Lc.Cmp.Done['0.1']) bloc(s), faible « $(@($n3d.Lc.Weak) -join ',') »"
# Piste hors norme qui change a chaque tour, au milieu et pres de l index : non comparable
$nU = @(foreach ($r in 0..2) { , (Set-CcNsDamage (Set-CcNsDamage $nX (9000 + 900 * $r)) ($nX.Length - 700 + 150 * $r)) })
$n4 = Invoke-CcN $nU @($nU[0], $nU[0], $nU[0])
$t4 = " ; 1 piste(s) non comparée(s) à l'original (un décalage n'y serait pas vu), non comptée(s) comme saine(s) : 0.1"
$fN5 = "Contrôle : 1 piste(s) non comparée(s) à l'original, non comptée(s) comme saine(s) : 0.1. Un décalage n'y serait pas vu."
$ru4 = [string](@($n4.Fin.Rep | Where-Object { $_.StartsWith('Règles      : ') })[0])
$cd4 = "over « $(@($n4.Read.OverKeys.Keys) -join ',') », weak « $(@($n4.Read.WeakKeys.Keys) -join ',') », crit « $(@($n4.Read.CritKeys.Keys) -join ',') »"
Chk 'N4' ((@($n4.Read.WeakKeys.Keys) -join ',') -ceq '0.1' -and @($n4.Lc.Uncmp).Count -eq 0 -and [int]$n4.Lc.Healthy -eq 3 -and ([string]$n4.Lc.Text).EndsWith(', 1 piste(s) non reproductible(s) ou déjà critique(s) non comptée(s) : 0.1') -and [string]$n4.Lc.Map['0.1'] -ceq 'skip') "piste a zone instable ($cd4) : dite non reproductible comme avant, $($n4.Lc.Healthy) saines ; « $($n4.Lc.Text) »"
Chk 'N4b' ($ru4.Contains("contenu des pistes comparables comparé à celui de l'original") -and -not $ru4.Contains('contenu de chaque piste') -and $n4.Fin.V -cne 'RESTAURATION RÉUSSIE' -and ([string]$n4.Fin.D).Contains('0.1')) "regles « $($ru4.Substring([math]::Max(0, $ru4.Length - 130))) » ; « $($n4.Fin.V) » / « $($n4.Fin.D) »"
# N5 : piste hors norme non comparee posee telle quelle (OverKeys, sans zone instable), index dans des donnees, sans point
$n5 = Invoke-CcN $nU @($nU[0], $nU[0], $nU[0]) { param($r) $r.Read.OverKeys = @{ '0.1' = $true }; $r.Read.WeakKeys = @{}; $r.Read.CritKeys = @{}; $r.Read.UnstKeys = @{}; Update-RestoreSpliceWarn $r }
Chk 'N5' ([string]$n5.Lc.Cmp.Excl['0.1'] -ceq 'unst' -and (@($n5.Lc.Uncmp) -join ',') -ceq '0.1' -and @($n5.Warn) -contains '0.1' -and $n5.Fin.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and ([string]$n5.Fin.D).Contains('(0.1)') -and ([string]$n5.Lc.Text) -ceq ('CONTRÔLE APRÈS ÉCRITURE : 3/4 pistes saines' + $t4) -and [string]$n5.Lc.Map['0.1'] -ceq 'skip' -and [int]$n5.Lc.Healthy -eq 3 -and @($n5.Log | Where-Object { $_ -ceq $fN5 }).Count -eq 1 -and
    @($n5.Log | Where-Object { $_.StartsWith('Contrôle complet : 4 piste(s) mesurée(s), 3 saine(s)') }).Count -eq 1) "hors norme et non comparable ($($n5.Lc.Cmp.Excl['0.1']) / $($n5.Lc.Cmp.Skip['0.1']) ; attention « $($n5.Warn -join ',') » ; « $(@($n5.Lc.Uncmp) -join ',') ») : « $($n5.Fin.V) » / « $($n5.Fin.D) » ; « $($n5.Lc.Text) »"
# N6 : piste non formatee de l original (Read.UnfKeys) : a part, ni « non comparee » ni « non reproductible »
$n6 = Invoke-CcN @($f2, $f2, $f2) @($f2, $f2, $f2) { param($r) $r.Read.UnfKeys = @{ '1.1' = $true }; $r.Read.CritKeys = @{ '1.1' = $true } } 3
$l6 = @($n6.Log | Where-Object { $_.Contains('1.1') })
Chk 'N6' ($l6.Count -eq 2 -and $l6[1] -ceq [string]$n6.Lc.Text -and $l6[0] -ceq "Contrôle : 1 piste(s) non formatée(s) sur l'original, non comptée(s) : 1.1" -and [string]$n6.Lc.Text -ceq "CONTRÔLE APRÈS ÉCRITURE : 3/4 pistes saines ; 1 piste(s) non formatée(s) sur l'original, non comptée(s) : 1.1" -and @($n6.Lc.Uncmp).Count -eq 0 -and -not ([string]$n6.Fin.D).Contains('1.1') -and $n6.Fin.V -ceq 'RESTAURATION RÉUSSIE') "non formatee : « $($l6 -join ' / ') » ; « $($n6.Lc.Text) »"
# N7 : intervalle de 2 cellules relu a 2,3625 (4 725 ns, juste hors de sa classe), au milieu et pres de l index
$ix7 = -1; for ($i = 14000; $i -lt 14100; $i++) { if ($f1[$i] -eq 4000 -and $f1[$i + 1] -eq 6000) { $ix7 = $i; break } }
$iy7 = -1; for ($i = $f1.Length - 420; $i -lt $f1.Length - 300; $i++) { if ($f1[$i] -eq 4000) { $iy7 = $i; break } }
$g7 = [int[]]$f1.Clone(); $g7[$ix7] = 4725; $g7[$iy7] = 4725
$sn7 = Get-SnappedFlux $f1 $g7 2000
$h7 = [int[]]$f1.Clone(); $h7[$ix7 + 1] = 4725; $sn7h = Get-SnappedFlux $f1 $h7 2000       # la classe la plus proche (2) n est pas celle de l original (3)
$t7 = [int[]]$f1.Clone(); $t7[$ix7] = 25000; $sn7t = Get-SnappedFlux $f1 $t7 2000          # trou
$lr7 = { param($f) $l = New-Object 'System.Collections.Generic.List[object]'; foreach ($r in 0..2) { $l.Add(@{ Flux = $f; DurNs = [double](Get-CcSum $f) }) }; return , $l }
$ro7 = & $lr7 $f1
$a7 = Compare-TrackContent $ro7[0] (& $lr7 $g7) 2000 1000000; $b7 = Compare-ContentRefs $ro7 (& $lr7 $g7) 2000; $c7 = Compare-ContentRefs $ro7 (& $lr7 $h7) 2000; $d7n = Compare-ContentRefs $ro7 (& $lr7 (Set-CcNsDamage $g7 20000)) 2000
$s7n = Compare-TrackSplice $ro7 (& $lr7 $g7)
$h7b = [int[]]$f1.Clone(); $h7b[$iy7] = 6000; $s7h = Compare-TrackSplice $ro7 (& $lr7 $h7b)
$oi7 = New-Object 'System.Collections.Generic.List[int[]]'; $ci7 = New-Object 'System.Collections.Generic.List[int[]]'; foreach ($r in 0..2) { $oi7.Add($f1); $ci7.Add($g7) }
$q7 = [ScpStats]::SpliceDiff($oi7, $ci7, 0, 0, [double]$script:ContentSpliceWinNs, 1)
Chk 'N7' ($null -ne $sn7 -and $sn7[$ix7] -eq 4000 -and $sn7[$iy7] -eq 4000 -and $null -eq $sn7h -and $null -eq $sn7t -and [int]$a7.Miss -gt 0 -and [int]$b7.Miss -eq 0 -and [int]$c7.Miss -gt 0 -and [int]$d7n.Miss -gt 0) "juste hors de sa classe, classe la plus proche = celle de l original : ramene, $($a7.Miss) bloc(s) avant, $($b7.Miss) apres ; classe la plus proche differente : $($c7.Miss) bloc(s) ; trou laisse ; abimee en plus : $($d7n.Miss) bloc(s)"
Chk 'N7b' ([int]$q7.DataMiss -gt 0 -and [int]$s7n.DataMiss -eq 0 -and [int]$s7h.DataMiss -gt 0 -and [double](Get-SpliceCell $f1) -eq 2000.0) "pres de l index : (b) $($q7.DataMiss) bloc(s) sans la regle, $($s7n.DataMiss) avec ; vraie autre classe : $($s7h.DataMiss) bloc(s) ; cellule $(Get-SpliceCell $f1)"
# N7c : une cellule perdue sur deux intervalles de 2 cellules voisins (4 000 et 4 000 relus 3 100 et 3 020) : chacun a pour
# classe la plus proche celle de l original, mais c est un vrai glissement : jamais ramene, toujours vu
$iz7 = -1; for ($i = $f1.Length - 420; $i -lt $f1.Length - 100; $i++) { if ($f1[$i] -eq 4000 -and $f1[$i + 1] -eq 4000) { $iz7 = $i; break } }
$k7 = [int[]]$f1.Clone(); $k7[$iz7] = 3100; $k7[$iz7 + 1] = 3020
$s7k = Compare-TrackSplice $ro7 (& $lr7 $k7)
Chk 'N7c' ($iz7 -gt 0 -and $null -eq (Get-SnappedFlux $f1 $k7 2000) -and [int]$s7k.DataMiss -gt 0) "une cellule perdue, repartie sur deux intervalles voisins : (b) $($s7k.DataMiss) bloc(s), rien n est ramene"
# N7e (cloture) : meme cellule perdue sur deux intervalles eloignes de 3, 6 et 12 rangs : jamais ramenes, toujours vue ; un
# seul des deux : ramene
$e7 = @()
foreach ($gp in 3, 6, 12) {
    $iq = -1; for ($i = $f1.Length - 420; $i -lt $f1.Length - 100; $i++) { if ($f1[$i] -eq 4000 -and $f1[$i + $gp] -eq 4000) { $iq = $i; break } }
    $kq = [int[]]$f1.Clone(); $kq[$iq] = 3100; $k1 = [int[]]$kq.Clone(); $kq[$iq + $gp] = 3020
    $sq = Compare-TrackSplice $ro7 (& $lr7 $kq); $s1 = Get-SnappedFlux $f1 $k1 2000
    if ($iq -lt 0 -or $null -ne (Get-SnappedFlux $f1 $kq 2000) -or [int]$sq.DataMiss -lt 1) { $e7 += "$gp rangs : (b) $($sq.DataMiss)" }
    if ($null -eq $s1 -or $s1[$iq] -ne 4000) { $e7 += "$gp rangs, un seul intervalle : non ramene" }
}
Chk 'N7e' ($e7.Count -eq 0) "une cellule perdue sur deux intervalles eloignes de 3, 6 ou 12 rangs : jamais ramenes, difference vue ; ecarts : $(if ($e7.Count) { $e7 -join ' | ' } else { 'aucun' })"
# N7f (cloture) : contexte (Test-SnapPlace) : un voisin lui-meme hors classe est admis a sa classe la plus proche ou hors
# classe, pas a une autre ; motif present deux fois avec des classes differentes : 0 ; introuvable : -1
$ca7 = '23423x2342342232222334'; $t7f = @(
    (Test-SnapPlace '4323422' '432x422' ([int[]]@(8000, 6000, 4000, 6800, 8000, 4000, 4000)) 2000 3 3 0 7 3),
    (Test-SnapPlace '43x3422' '4x2x422' ([int[]]@(8000, 6800, 4000, 6800, 8000, 4000, 4000)) 2000 3 3 0 7 3),
    (Test-SnapPlace '4323422' '4x2x422' ([int[]]@(8000, 6800, 4000, 6800, 8000, 4000, 4000)) 2000 3 3 0 7 3),
    (Test-SnapPlace '4x23422' '4x2x422' ([int[]]@(8000, 6800, 4000, 6800, 8000, 4000, 4000)) 2000 3 3 0 7 3),
    (Test-SnapPlace '4423422' '4x2x422' ([int[]]@(8000, 6800, 4000, 6800, 8000, 4000, 4000)) 2000 3 3 0 7 3),
    (Test-SnapPlace '232232242' '22x22' ([int[]]@(4000, 4000, 6800, 4000, 4000)) 2000 2 1 0 9 3),
    (Test-SnapPlace '22322422' '22x22' ([int[]]@(4000, 4000, 6800, 4000, 4000)) 2000 2 2 0 8 3),
    (Test-SnapPlace '22322322' '22x22' ([int[]]@(4000, 4000, 6800, 4000, 4000)) 2000 2 2 0 8 3),
    (Test-SnapPlace '22322422' '22x22' ([int[]]@(4000, 4000, 6800, 4000, 4000)) 2000 2 2 0 7 3))
Chk 'N7f' (($t7f -join ',') -ceq '1,-1,1,1,-1,0,0,1,1') "contexte exact, autre voisin, voisin hors classe a sa classe la plus proche ou hors classe, a une autre ; deux endroits de classes differentes, de meme classe, second endroit hors de la fenetre : $($t7f -join ',')"
# N7d : dans un remplissage de 2 cellules, un 3 de l original relu a 2,64 : 16 voisins de chaque cote ne suffisent pas a le
# situer (le meme motif existe avec un 2 au milieu), 32 oui
$m7d = [int[]]$f1.Clone(); for ($i = 8000; $i -lt 8120; $i++) { $m7d[$i] = 4000 }; $m7d[8060] = 6000
$j7d = [int[]]$m7d.Clone(); $j7d[8036] = 6000; $m7d[8036] = 6000
$j7d[8060] = 5290; $sn7d = Get-SnappedFlux $m7d $j7d 2000
Chk 'N7d' ($null -ne $sn7d -and $sn7d[8060] -eq 6000) "3 cellules relues a 2,64 au milieu d un remplissage : ramenees ($(if ($sn7d) { $sn7d[8060] } else { 'rien' }) ns)"
# N8 : raccord recopie 60 us plus loin de l index, fin de piste uniforme (aucun bloc unique : decalage non mesurable) et
# raccord d ecriture de gw juste apres l index (loin de plus de ScpIdxClusterNs du premier)
$w8 = Join-Cc @((New-CcGap 75), $script:SyncK, (New-CcData ($DW - 4000)), (New-CcGap 325)); $f8 = ConvertTo-CcNs $w8 2000
function Set-CcJoin8([int[]]$f, [int]$at) { $g = [int[]]$f.Clone(); $n = $g.Length; foreach ($j in 0, 2, 4) { $g[$n - $at - $j] = 5000 }; return , $g }
$o8 = Set-CcJoin8 $f8 40; $c8 = Set-CcJoin8 $f8 52; $c8[1] = 5000; $c8[3] = 7000
$c8d = Set-CcNsDamage $c8 15000
Write-CcScp $fNO @{ 0 = @($o8, $o8, $o8); 1 = @($o8, $o8, $o8); 2 = @($f2, $f2, $f2); 3 = @($f2, $f2, $f2) } 3
Write-CcScp $fNC @{ 0 = @($c8, $c8, $c8); 1 = @($c8d, $c8d, $c8d); 2 = @($f2, $f2, $f2); 3 = @($f2, $f2, $f2) } 3
$t8 = Read-ScpFile $fNO -IdxJoin; $jr8 = @{}; foreach ($tn in 0, 1) { $jr8[$tn] = @($t8[$tn])[0].Post.JoinRef }
$sh8 = Get-SpliceJoinShiftNs (& $lr7 $o8) (& $lr7 $c8)
$m8 = Get-TrackMetrics (Read-ScpFile $fNC)[0]
$fSv = $fWO; $fWO = $fNO; $null = New-CcVRep $fNC $jr8; $fWO = $fSv; $rep8 = $script:Rep; Invoke-WriteCheckAnalysis; $lg8 = @($script:RLog); $lc8 = $script:LastCheck; $script:Restore = $null
Chk 'N8' ($null -eq $sh8 -and [int]$m8.Level -ge 1 -and [int]$rep8.State['0.0'].Level -eq 0 -and (@($lc8.Weak) -join ',') -ceq '0.1' -and @($lg8 | Where-Object { $_ -ceq "Contrôle de la copie : 9 intervalle(s) au raccord du duplicateur, recopié depuis l'original, non compté(s), sur 1 piste(s) : 0.0. Leur contenu est celui de l'original, sans repère pour mesurer la position exacte du raccord." }).Count -eq 1 -and
    @($lg8 | Where-Object { $_ -ceq "Contrôle de la copie : raccord du duplicateur compté sur 1 piste(s) (0.1) : leur contenu diffère de l'original." }).Count -eq 1) "sans repere ($(if ($null -eq $sh8) { 'decalage non mesure' } else { $sh8 })), niveau sans la regle $($m8.Level), avec $($rep8.State['0.0'].Level) ; contenu different : comptee ; faibles « $(@($lc8.Weak) -join ',') » ; « $(@($lg8 | Where-Object { $_.Contains('raccord du dup') }) -join ' / ') »"
$c8f = Set-CcJoin8 $f8 130; $e8 = Get-ScpEdgeClasses $c8f 2000 ([int]$script:ScpRevWin)
Chk 'N8b' ($null -eq (Get-ScpJoinTol $c8f $e8 0 @{ Ranges = $jr8[0]; ShiftNs = $null; Free = $true }) -and $null -eq (Get-ScpJoinTol $c8 $e8 0 @{ Ranges = $jr8[0]; ShiftNs = $null })) "grappe a plus de ScpIdxJoinFreeNs ($($script:ScpIdxJoinFreeNs) ns) de sa place : rien de tolere ; sans Free ni decalage : rien (comme avant)"
# N9 : vraie Set-ContentJoinTolGuard : une ligne par raison (contenu identique sans plage, contenu different, non compare)
$r9 = @{ State = @{ '0.0' = @{ Level = 1 }; '0.1' = @{ Level = 1 }; '1.0' = @{ Level = 1 } }; JoinRef = $null; Content = @{ Why = ''; Done = @{ '0.0' = 0; '0.1' = 2 }; Slip = @{ '0.0' = 0; '0.1' = 0 } } }
$script:RLog.Clear(); Set-ContentJoinTolGuard $r9 @('0.0', '0.1', '1.0') @{} @{} $false @{ 0 = $true; 1 = $true; 2 = $true }
$p9 = 'Contrôle de la copie : raccord du duplicateur compté sur 1 piste(s) '
Chk 'N9' ((@($script:RLog) -join '|') -ceq (@(($p9 + "(0.1) : leur contenu diffère de l'original."), ($p9 + "(1.0) : leur contenu n'a pas pu être comparé à l'original."), ($p9 + "(0.0) : leur position n'a pas pu être calée sur l'original.")) -join '|')) "« $(@($script:RLog) -join ' / ') »"
# N10 : vraie Complete-WriteCheck : piste faible et differente nommee une fois
function Invoke-CcEnd($weak, $diff, [int]$max = 5, [int]$round = 5, $slipOnly = @{}) {
    $st = @{}; foreach ($k in '0.0', '0.1', '1.0', '1.1') { $st[$k] = @{ Level = $(if (@($diff) -contains $k) { 2 } elseif (@($weak) -contains $k) { 1 } else { 0 }); Content = $(if (@($diff) -contains $k) { 'diff' } else { '' }) } }
    $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' }; $script:LastCheck = $null
    $script:Rep = @{ Round = $round; Max = $max; State = $st; Weak = @($weak); Rewrites = @{ '0.1' = 1 }; Ignore = @{}; SpliceRef = 'x.scp'
                     Content = @{ Orig = 'x.scp'; Why = ''; Done = @{ '0.0' = 0; '0.1' = 0; '1.0' = 0; '1.1' = 0 }; Slip = @{}; Excl = @{}; Skip = @{}; SlipOnly = $slipOnly } }
    Complete-WriteCheck; $script:Restore = $null
    return $script:LastCheck
}
$x1 = Invoke-CcEnd @('0.1', '1.0') @('0.1'); $x2 = Invoke-CcEnd @('0.1', '1.0') @('0.1', '1.0'); $x3 = Invoke-CcEnd @() @('0.1') 5 1 @{ '0.1' = 0 }; $x4 = Invoke-CcEnd @('1.0') @() 5 5; $x5 = Invoke-CcEnd @('0.1') @('0.1') 0 0
$h10 = 'CONTRÔLE APRÈS ÉCRITURE : '; $d10 = " ; 1 piste(s) au contenu différent de l'original : 0.1"
Chk 'N10' ([string]$x1.Text -ceq ($h10 + '1 piste(s) encore faible(s) après 5 passe(s) de réécriture : 1.0' + $d10) -and [int]$x1.Healthy -eq 2 -and [string]$x1.Short -ceq "1 piste(s) au contenu différent de l'original après 5 réécriture(s) : 0.1 ; 1 piste(s) faible(s) : 1.0" -and
    [string]$x2.Text -ceq ($h10 + "2/4 pistes saines, après réécriture de 1 piste(s) en 5 passe(s) ; 2 piste(s) au contenu différent de l'original : 0.1, 1.0") -and [int]$x2.Healthy -eq 2 -and -not $x2.Ok -and -not ([string]$x2.Text).Contains('encore faible')) "faible et differente : « $($x1.Text) », $($x1.Healthy) saines, bilan « $($x1.Short) » ; toutes differentes : « $($x2.Text) »"
Chk 'N10b' ([string]$x3.Text -ceq ($h10 + '3/4 pistes saines, après réécriture de 1 piste(s) en 1 passe(s)' + $d10) -and [int]$x3.Healthy -eq 3 -and -not $x3.Ok -and [string]$x4.Text -ceq ($h10 + '1 piste(s) encore faible(s) après 5 passe(s) de réécriture : 1.0') -and [int]$x4.Healthy -eq 3 -and $x4.WeakEnd -and
    [string]$x5.Text -ceq ($h10 + '3/4 pistes saines (réécriture automatique désactivée)' + $d10)) "differente qui n est plus reecrite : « $($x3.Text) », $($x3.Healthy) saines ; faible seule : inchange « $($x4.Text) » ; sans reecriture : « $($x5.Text) »"
# N10d (etape 12j) : ecriture pour un lecteur cible : disquette a refaire (niveau 3) marquee dans sa memoire, qui n attend alors
# aucune mesure pour la table par motif ; pistes saines : pas de marque
$n10d = @(foreach ($w in @(@('1.0'), @())) { $script:TargetWritePending = @{ Pat = @{ Q = 0.0 } }; $x = Invoke-CcEnd $w @() 5 5; "$($x.Level) $([bool]$script:TargetWritePending.Pat.Redo)" }) -join ', '
$script:TargetWritePending = @{}; $null = Invoke-CcEnd @('1.0') @() 5 5; $n10e = $script:TargetWritePending.Count; $script:TargetWritePending = $null
Chk 'N10d' ($n10d -ceq '3 True, 0 False' -and $n10e -eq 0) "niveau et marque « a refaire » : $n10d ; memoire sans table par motif : inchangee"
# N10c (cloture) : piste differente (0.1) et pistes non comptees : 1.0 critique sur l original, 1.1 hors norme : le total tombe
# juste, avec ou sans difference
function Invoke-CcEndN($diff) {
    $st = @{ '0.0' = @{ Level = 0; Content = '' }; '0.1' = @{ Level = $(if ($diff) { 2 } else { 0 }); Content = $(if ($diff) { 'diff' } else { '' }) }; '1.0' = @{ Level = 2; Content = '' }; '1.1' = @{ Level = 1; Content = '' } }
    $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' }; $script:LastCheck = $null
    $script:Rep = @{ Round = 5; Max = 5; State = $st; Weak = @($(if ($diff) { '0.1' })); Rewrites = @{ '0.1' = 5 }; Ignore = @{ '1.0' = $true; '1.1' = $true }; SrcOver = @{ '1.1' = $true }; SpliceRef = 'x.scp'
                     Content = @{ Orig = 'x.scp'; Why = ''; Done = @{ '0.0' = 0; '0.1' = $(if ($diff) { 2 } else { 0 }); '1.1' = 0 }; Slip = @{}; Excl = @{ '1.0' = 'ign' }; Skip = @{}; SlipOnly = @{} } }
    Complete-WriteCheck; $script:Restore = $null
    return $script:LastCheck
}
$w1 = Invoke-CcEndN $true; $w0 = Invoke-CcEndN $false
$c10 = ", 1 piste(s) non reproductible(s) ou déjà critique(s) non comptée(s) : 1.0, 1 piste(s) déjà hors norme dans l'original non comptée(s) : 1.1, après réécriture de 1 piste(s) en 5 passe(s)"
Chk 'N10c' ([string]$w1.Text -ceq ($h10 + '1/4 pistes saines' + $c10 + $d10) -and [int]$w1.Healthy -eq 1 -and [string]$w0.Text -ceq ($h10 + '2/4 pistes saines' + $c10) -and (@($w1.NotCnt | Sort-Object) -join ',') -ceq '1.0,1.1') "pistes non comptees dites aussi avec une difference : « $($w1.Text) » ; sans : « $($w0.Text) »"
foreach ($p in @($fNO, $fNC)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$script:Restore = $null; $script:LastCheck = $null; $script:Rep = $null

'--- L : limite de la source (12.15 rc3)'
function Set-CcJit([int[]]$f, [double]$j) {
    # Ecart type $j (ns) sur les intervalles de 2 cellules : paires +a / -a, a au pas de 25 ns de part et d autre de $j
    $g = [int[]]$f.Clone(); $lo = [math]::Floor($j / 25) * 25; $hi = $lo + 25; $p = ($j * $j - $lo * $lo) / ($hi * $hi - $lo * $lo)
    $acc = 0.0; $prev = -1
    for ($i = 0; $i -lt $g.Length; $i++) {
        if ($g[$i] -ne 4000) { continue }
        if ($prev -lt 0) { $prev = $i; continue }
        $acc += $p; $a = [int]$lo; if ($acc -ge 1) { $a = [int]$hi; $acc -= 1 }
        $g[$prev] += $a; $g[$i] -= $a; $prev = -1
    }
    return , $g
}
$j119 = Set-CcJit $f2 119; $j121 = Set-CcJit $f2 121; $j130 = Set-CcJit $f2 130; $j140 = Set-CcJit $f2 140
$jErr = [int[]]$j130.Clone(); for ($i = 0; $i -lt 8; $i++) { $jErr[12000 + 40 * $i] = 5000 }   # 8 erreurs par tour, plus de ScpStructMax : comptees
$fLO = Join-Path $here 'cc-l-source.scp'; $fLC = Join-Path $here 'cc-l-copie.scp'
Write-CcScp $fLO @{ 0 = @($j119, $j119, $j119); 1 = @($j121, $j121, $j121); 2 = @($j121, $j121, $j121); 3 = @($j121, $j121, $j121) } 3
Write-CcScp $fLC @{ 0 = @($j130, $j130, $j130); 1 = @($j130, $j130, $j130); 2 = @($jErr, $jErr, $jErr); 3 = @($j140, $j140, $j140) } 3
$tLo = Read-ScpFile $fLO; $tLc = Read-ScpFile $fLC
$mO = @(foreach ($tn in 0..3) { [double](Get-TrackMetrics $tLo[$tn]).J }); $mC = @(foreach ($tn in 0..3) { Get-TrackMetrics $tLc[$tn] })
Chk 'L0' ([math]::Abs($mO[0] - 119) -lt 0.5 -and [math]::Abs($mO[1] - 121) -lt 0.5 -and [math]::Abs($mC[1].J - 130) -lt 0.5 -and [math]::Abs($mC[3].J - 140) -lt 0.5 -and [double]$mC[2].Ooc -eq 8 -and [double]$mC[1].Ooc -eq 0 -and [int]$script:SrcJitterNearNs -eq 15) "flux d essai : source $(@($mO | ForEach-Object { '{0:0.0}' -f $_ }) -join ' / ') ns, copie $(@($mC | ForEach-Object { '{0:0.0}' -f $_.J }) -join ' / ') ns, $($mC[2].Ooc) erreurs par tour sur 1.0 ; proche : $($script:SrcJitterNearNs) ns"
$jitL = @{}; foreach ($tn in 1..3) { $jitL["$([math]::Floor($tn / 2)).$($tn % 2)"] = $mO[$tn] }
function Start-CcL([string]$copy, $jit, [int]$max = 3) {
    # Ecriture de l onglet (sans restauration ni comparaison du contenu)
    $rep = New-CcVRep $fV0x $null $max; $script:Restore = $null; $rep.Content = $null; $rep.SpliceRef = $null
    $rep.Scps = @($copy); $rep.SrcJit = $jit; $rep.SrcLim = $null; $script:LastCheck = $null
    return $rep
}
function Step-CcL($rep) { $script:RLog.Clear(); Invoke-WriteCheckAnalysis; $l = @(); if ($rep.SrcLim) { $l = @($rep.SrcLim.Keys | Sort-Object | ForEach-Object { "$_=$($rep.SrcLim[$_])" }) }; return @{ W = (@($rep.Weak) -join ','); L = ($l -join ','); Log = @($script:RLog) } }
$fV0x = $fLC
$rL = Start-CcL $fLC $jitL
$p0 = Step-CcL $rL; $p1 = Step-CcL $rL; $p2 = Step-CcL $rL; $p3 = Step-CcL $rL; $lcL = $script:LastCheck
$eL1 = "Contrôle : 1 piste(s) avec un jitter déjà au-delà de 120 ns dans la source, relue(s) avec moins de 15 ns de jitter en plus et sans autre défaut : 0.1. C'est la limite de la source, pas un défaut de la disquette : non réécrite(s)."
$eL2 = "Contrôle : 2 piste(s) avec un jitter déjà au-delà de 120 ns dans la source, encore faible(s) après réécriture : 1.0, 1.1. C'est probablement la limite de la source : elles ne sont plus réécrites."
Chk 'L1' ($p0.W -ceq '0.0,1.0,1.1' -and $p0.L -ceq '0.1=near' -and @($p0.Log) -ccontains $eL1 -and @($p0.Log) -ccontains 'Réécriture des pistes faibles, passe 1/3 : 0.0, 1.0, 1.1' -and @($p0.Log | Where-Object { $_.StartsWith('Contrôle complet : 4 piste(s) mesurée(s), 0 saine(s), 4 à surveiller') }).Count -eq 1) "premier controle : a reecrire « $($p0.W) » (119 ns ; 121 ns avec erreurs ; 121 ns a plus de 15 ns), limite de la source « $($p0.L) »"
Chk 'L2' ($p1.W -ceq '0.0' -and $p1.L -ceq '0.1=near,1.0=left,1.1=left' -and @($p1.Log) -ccontains $eL2 -and $p2.W -ceq '0.0' -and $p3.W -ceq '0.0' -and [int]$rL.Rewrites['0.0'] -eq 3 -and [int]$rL.Rewrites['1.0'] -eq 1 -and [int]$rL.Rewrites['1.1'] -eq 1 -and -not $rL.Rewrites.ContainsKey('0.1')) "reecritures : 0.0 $($rL.Rewrites['0.0']) fois (comme avant), 1.0 et 1.1 une fois, 0.1 aucune ; « $($p1.L) »"
$eL3 = "CONTRÔLE APRÈS ÉCRITURE : 1 piste(s) encore faible(s) après 3 passe(s) de réécriture : 0.0  ->  autre type de disquette ou usure, non distingués ; essayez une autre disquette ; 3 piste(s) à la limite de la source, non comptée(s) comme saine(s) : 0.1, 1.0, 1.1 (jitter déjà au-delà de 120 ns dans la source : une autre disquette n'y changerait probablement rien)"
Chk 'L3' ($lcL -and [string]$lcL.Text -ceq $eL3 -and [int]$lcL.Level -eq 3 -and [int]$lcL.Healthy -eq 0 -and -not $lcL.LimOnly -and (@($lcL.Weak) -join ',') -ceq '0.0,0.1,1.0,1.1' -and [string]$lcL.Short -ceq '1 piste(s) faible(s) : 0.0 ; 3 piste(s) à la limite de la source : 0.1, 1.0, 1.1') "bilan : « $($lcL.Text) » ; court « $($lcL.Short) », niveau $($lcL.Level), $($lcL.Healthy) saine(s), pistes « $(@($lcL.Weak) -join ',') », limite seule $($lcL.LimOnly)"
$jAll = $jitL.Clone(); $jAll['0.0'] = 121.0; $fLn = Join-Path $here 'cc-l-proche.scp'
Write-CcScp $fLn @{ 0 = @($f2, $f2, $f2); 1 = @($j130, $j130, $j130); 2 = @($f2, $f2, $f2); 3 = @($j130, $j130, $j130) } 3
$rN = Start-CcL $fLn $jitL; $pN = Step-CcL $rN; $lcN = $script:LastCheck
Chk 'L4' ($pN.W -ceq '' -and $pN.L -ceq '0.1=near,1.1=near' -and -not (@($pN.Log) -ccontains 'passe lancee') -and [int]$lcN.Level -eq 2 -and -not $lcN.Ok -and $lcN.LimOnly -and [int]$lcN.Healthy -eq 2 -and [int]$lcN.Rewrites -eq 0 -and [string]$lcN.Map['0.1'] -ceq 'watch' -and
    [string]$lcN.Text -ceq "CONTRÔLE APRÈS ÉCRITURE : 2/4 pistes saines ; 2 piste(s) à la limite de la source, non comptée(s) comme saine(s) : 0.1, 1.1 (jitter déjà au-delà de 120 ns dans la source : une autre disquette n'y changerait probablement rien)" -and [string]$lcN.Short -ceq '2/4 pistes saines ; 2 piste(s) à la limite de la source : 0.1, 1.1' -and @($lcN.Weak).Count -eq 2) "seules des pistes a la limite : aucune passe, niveau $($lcN.Level) (a verifier), « $($lcN.Text) »"
# Image IPF ou ADF : aucun jitter de source : memes pistes a chaque passe, memes textes et memes commandes qu avec une table vide
$rI = Start-CcL $fLC $null; $i0 = Step-CcL $rI; $cmdI = @($rI.Pending | ForEach-Object { @($_) -join ' ' }) -join ' | '; $i1 = Step-CcL $rI; $i2 = Step-CcL $rI; $i3 = Step-CcL $rI; $lcI = $script:LastCheck
$rE = Start-CcL $fLC @{}; $g0 = Step-CcL $rE; $cmdE = @($rE.Pending | ForEach-Object { @($_) -join ' ' }) -join ' | '
# Les quatre passes en une seule chaine : -ceq sur un tableau filtrerait et resterait vrai avec une seule passe conforme
function Test-CcL5($w) { return ((@($w) -join '|') -ceq (@('0.0,0.1,1.0,1.1') * 4 -join '|')) }
Chk 'L5t' ((Test-CcL5 (@('0.0,0.1,1.0,1.1') * 4)) -and -not (Test-CcL5 @('0.0,0.1,1.0,1.1', '0.0', '0.0,0.1,1.0,1.1', '0.0,0.1,1.0,1.1')) -and -not (Test-CcL5 (@('0.0,0.1,1.0,1.1') * 3))) "comparaison de L5 : vraie sur quatre passes conformes, fausse si une passe differe ou manque"
Chk 'L5' ((Test-CcL5 @($i0.W, $i1.W, $i2.W, $i3.W)) -and $i0.L -ceq '' -and $cmdI -ceq $cmdE -and $cmdI.Contains('c=0-1:h=0-1') -and [string]$lcI.Text -ceq 'CONTRÔLE APRÈS ÉCRITURE : 4 piste(s) encore faible(s) après 3 passe(s) de réécriture : 0.0, 0.1, 1.0, 1.1  ->  autre type de disquette ou usure, non distingués ; essayez une autre disquette' -and @($lcI.SrcLim).Count -eq 0 -and [string]$lcI.Short -ceq '4 piste(s) faible(s) : 0.0, 0.1, 1.0, 1.1') "image IPF ou ADF : « $($i0.W) » aux trois passes ; « $($lcI.Text) » ; commandes « $cmdI »"
# Bornes et cas exclus (vraie Get-SrcLimitNoRewrite)
function Get-CcL1([double]$j, [double]$sj, $more = @{}, [int]$rew = 0) {
    $m = @{ Bad = $false; Missing = $false; Ooc = 0.0; Dr = 0.0; Stab = 0.0; StabJ = 0.0; J = $j; Level = 1; Content = '' }; foreach ($k in @($more.Keys)) { $m[$k] = $more[$k] }
    $rp = @{ SrcJit = @{ '7.0' = $sj }; SrcLim = $null; State = @{ '7.0' = $m }; Rewrites = @{} }; if ($rew) { $rp.Rewrites['7.0'] = $rew }
    $o = @(Get-SrcLimitNoRewrite $rp @('7.0') @('7.0')); return "$($o.Count)$($rp.SrcLim['7.0'])"
}
$b6 = @((Get-CcL1 135.9 121), (Get-CcL1 136 121), (Get-CcL1 130 121 @{ Ooc = 2.0 }), (Get-CcL1 130 121 @{ Ooc = 2.4 }), (Get-CcL1 130 121 @{ Dr = 0.4 }), (Get-CcL1 130 121 @{ StabJ = 3.0 }), (Get-CcL1 150 121 @{} 1), (Get-CcL1 130 121 @{ Content = 'diff' } 2), (Get-CcL1 130 121 @{ Bad = $true } 2), (Get-CcL1 130 121 @{ CopyDefect = $true } 2), (Get-CcL1 90 121))
Chk 'L6' (($b6 -join ' ') -ceq '1near 0 1near 0 0 0 1left 0 0 0 1near') "bornes : $($b6 -join ' ') (14,9 ns ; 15 ns ; 2 erreurs par tour, seuil d une piste saine ; 2,4 ; trou ; tours differents ; deja reecrite ; contenu different, illisible et zone instable : passes habituelles ; copie meilleure que la source)"
# Restauration : vraies Complete-RestoreRead et Set-RestoreRepRules, contenu compare a l original
function Invoke-CcLRest([object[]]$copy, [int]$steps, $setup = $null, $orig = $j121, [object[]]$then = $null) {
    # $then : lecture de la piste 0.1 apres sa premiere reecriture (le fichier de la copie est refait) ; sans elle, la meme a toutes les passes
    Write-CcScp $fNO @{ 0 = @($f2, $f2, $f2); 1 = @($orig, $orig, $orig); 2 = @($f2, $f2, $f2); 3 = @($f2, $f2, $f2) } 3
    $tcp = @{ 0 = @($f2, $f2, $f2); 2 = @($f2, $f2, $f2); 3 = @($f2, $f2, $f2) }; if ($copy) { $tcp[1] = $copy }   # sans tours : piste absente
    Write-CcScp $fNC $tcp 3
    $script:RLog.Clear(); $script:RsCalls.Clear(); $script:GwCapture = $null; $script:FluxSplicePlanCache = $null; $script:FluxSpliceOn = $false; $script:FluxWrite = $null
    $script:Restore = @{ Orig = $fNO; Mode = 'flux'; FakeIndex = $false; Choice = 'flux'; Drive = 'ALPHA'; FluxWhy = '' }
    Complete-RestoreRead
    $rs = $script:Restore; if ($setup) { & $setup $rs }
    $rep = New-CcVRep $fNC $null 5; $script:Restore = $rs; Set-RestoreRepRules; Start-ContentRef $rep; $script:LastCheck = $null
    $w = @(); for ($i = 0; $i -lt $steps; $i++) { $script:RLog.Clear(); Invoke-WriteCheckAnalysis; $w += "[$(@($rep.Weak) -join ',')]"; if ($i -eq 0 -and $then) { $tcp[1] = $then; Write-CcScp $fNC $tcp 3 } }
    $lg = @($script:RLog); $lc = $script:LastCheck; $jit = $rep.SrcJit; $script:Restore = $null; $script:Rep = $null; $script:FluxWrite = $null
    $fin = $null; if ($lc) { $fin = Invoke-CcFinish $lc $rs.Read @() }
    $script:FluxSpliceOn = $true
    return @{ W = ($w -join ''); Lc = $lc; Fin = $fin; Read = $rs.Read; Jit = $jit; Log = $lg }
}
$q1 = Invoke-CcLRest @($j130, $j130, $j130) 1
Chk 'L7' ((@($q1.Read.JitKeys.Keys) -join ',') -ceq '0.1' -and $q1.W -ceq '[]' -and $q1.Lc -and $q1.Lc.WeakEnd -and (@($q1.Lc.Weak) -join ',') -ceq '0.1' -and $q1.Fin.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and
    $q1.Fin.D -ceq "Le contenu de la copie est celui de l'original sur les 4 piste(s) comparées. 1 piste(s) reste(nt) faible(s) (0.1) ; l'original y était déjà irrégulier à la lecture. Une autre disquette de destination n'y changerait probablement rien. Essayez la copie sur la machine d'origine." -and
    @($q1.Fin.Log) -ccontains "Restauration : piste 0.1 : contenu identique à l'original ; l'original y était déjà irrégulier (jitter déjà élevé, limite de la source).") "restauration, copie proche au meme contenu : aucune reecriture, « $($q1.Fin.V) » / « $($q1.Fin.D) »"
$jD = Set-CcNsDamage $j130 12000; $q2 = Invoke-CcLRest @($jD, $jD, $jD) 6
Chk 'L8' ($q2.W -ceq '[0.1][0.1][0.1][0.1][0.1][0.1]' -and @($q2.Lc.SrcLim).Count -eq 0 -and (@($q2.Lc.Cmp.Diff) -join ',') -ceq '0.1' -and -not $q2.Fin.Ok -and -not ([string]$q2.Fin.D).Contains('limite de la source')) "contenu different : les 5 passes habituelles ($($q2.W)), « $($q2.Fin.V) »"
$q3 = Invoke-CcLRest @($j140, $j140, $j140) 2; $q4 = Invoke-CcLRest @($j130, $j130, $j130) 2 { param($r) $script:FluxWrite = @{ Regular = $true; Reg = @('0.1'); Points = @() } }
$q5 = Invoke-CcLRest @($j130, $j130, $j130) 2 $null $j119
Chk 'L9' ($q3.W -ceq '[0.1][]' -and $q3.Fin.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and $q4.W -ceq '[0.1][0.1]' -and $q4.Jit.Count -eq 0 -and $q5.W -ceq '[0.1][0.1]' -and $q5.Read.JitKeys.Count -eq 0) "restauration : copie a plus de 15 ns, une reecriture ($($q3.W)) ; piste regularisee ($($q4.W)) et original a 119 ns ($($q5.W)) : comme avant"
# Contenu non compare : echec comme avant, sans accuser la disquette ; autre piste faible : les deux phrases
$lkN = $q1.Lc.Clone(); $lkN.Cmp = $null; $z1 = Invoke-CcFinish $lkN $q1.Read; $z1e = Invoke-CcFinish $lkN $q1.Read @() 'en'
$lkM = $q3.Lc.Clone(); $lkM.Cmp = $null; $lkM.Weak = @('0.0', '0.1'); $z2 = Invoke-CcFinish $lkM $q3.Read
$sL = "1 piste(s) (0.1) sont à la limite de la source : leur jitter était déjà élevé à la lecture de l'original. Une autre disquette de destination n'y changerait probablement rien ; relire l'original, têtes nettoyées, peut donner une meilleure copie."
Chk 'L10' (-not $z1.Ok -and ([string]$z1.D).StartsWith($sL) -and -not ([string]$z1.D).Contains('Essayez une autre disquette') -and ([string]$z2.D).StartsWith('Essayez une autre disquette de destination') -and ([string]$z2.D).Contains($sL) -and ([string]$z1e.D).StartsWith('1 track(s) (0.1) are at the limit of the source')) "contenu non compare : « $($z1.V) » / « $($z1.D) » ; avec une autre piste faible : « $($z2.D) »"
$crL = Start-CcL $fLC $jitL; $crL.State = @{ '0.0' = @{ Level = 0 }; '0.1' = @{ Level = 2; J = 140 } }; $crL.SrcLim = @{ '0.1' = 'left' }; $crL.Round = 1; $crL.Rewrites = @{ '0.1' = 1 }; Complete-WriteCheck; $lcC = $script:LastCheck
$gwL = Start-CcL $fLC $jitL; $gwL.State = @{ '0.0' = @{ Level = 1 }; '0.1' = @{ Level = 1; J = 130 } }; $gwL.SrcLim = @{ '0.1' = 'near' }; $gwL.Weak = @('0.0'); $gwL.Round = 1; Complete-WriteCheck -GwError; $lcG = $script:LastCheck
Chk 'L11' ([int]$lcC.Level -eq 3 -and $lcC.LimOnly -and ([string]$lcC.Text).EndsWith(' ; critique(s) à la relecture parmi elles : 0.1') -and [int]$lcG.Level -eq 3 -and -not $lcG.LimOnly -and [string]$lcG.Short -ceq 'contrôle interrompu par une erreur gw') "piste critique a la limite de la source : niveau $($lcC.Level) ; erreur de gw : « $($lcG.Short) »"
$script:Lang = 'en'
$unL = @(@("Contrôle : {0} piste(s) avec un jitter déjà au-delà de {1} ns dans la source, relue(s) avec moins de {2} ns de jitter en plus et sans autre défaut : {3}. C'est la limite de la source, pas un défaut de la disquette : non réécrite(s).", "Contrôle : {0} piste(s) avec un jitter déjà au-delà de {1} ns dans la source, encore faible(s) après réécriture : {2}. C'est probablement la limite de la source : elles ne sont plus réécrites.",
    " ; {0} piste(s) à la limite de la source, non comptée(s) comme saine(s) : {1} (jitter déjà au-delà de {2} ns dans la source : une autre disquette n'y changerait probablement rien)", " ; critique(s) à la relecture parmi elles : {0}", '{0} piste(s) à la limite de la source : {1}', 'jitter déjà élevé, limite de la source') | Where-Object { (T $_) -ceq $_ })
$script:Lang = 'fr'
Chk 'L12' ($unL.Count -eq 0) "textes traduits en anglais ; manquants : $(if ($unL.Count) { $unL -join ' | ' } else { 'aucun' })"
# Copie de flux hors restauration, vraie comparaison du contenu, constatee seulement (aucune piste sure) : contenu different,
# passes habituelles ; contenu identique, regle de la limite de la source inchangee ; comparaison en defaut : comme avant
function Invoke-CcLDiff([string]$why) {
    $rep = Start-CcL $fLn $jitL; $rep.Content = @{ Path = $fLO; Proc = $null; Why = $why; Ref = (Read-ScpTrackRevs $fLO); Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = $false; Gap = @{} }
    $w = @(); for ($i = 0; $i -lt 4; $i++) { $x = Step-CcL $rep; $w += "[$($x.W)]"; if ($i -eq 0) { $l0 = $x.L; $d0 = @(1, 3 | ForEach-Object { "$($rep.Content.Done["$([math]::Floor($_ / 2)).$($_ % 2)"])" }) -join '/'; $c0 = [string]$rep.State['0.1'].Content }; if (-not $x.W) { break } }
    return @{ W = ($w -join ''); L = $l0; D = $d0; C = $c0; Lc = $script:LastCheck }
}
Write-CcScp $fLn @{ 0 = @($f2, $f2, $f2); 1 = @($jD, $jD, $jD); 2 = @($f2, $f2, $f2); 3 = @($j130, $j130, $j130) } 3
$u1 = Invoke-CcLDiff ''; $u2 = Invoke-CcLDiff 'panne'
Chk 'L13' ($u1.W -ceq '[0.1][0.1][0.1][0.1]' -and $u1.L -ceq '1.1=near' -and $u1.D -match '^[1-9]\d*/0$' -and $u1.C -ceq '' -and (@($u1.Lc.SrcLim) -join ',') -ceq '1.1' -and $u2.W -ceq '[]' -and $u2.L -ceq '0.1=near,1.1=near') "hors restauration : 0.1, difference constatee (blocs $($u1.D)) : passes habituelles $($u1.W) ; 1.1, identique : $($u1.L) ; comparaison en defaut : $($u2.L)"
# Meme cas sur 14 pistes de 24 : le jitter de la source ne declenche pas le garde-fou (disquette ou format en cause), les
# pistes gardent leurs passes ; verdict et ligne du contenu disent la source. Temoin : memes fichiers sans jitter de source
$fGO = Join-Path $here 'cc-l-source24.scp'; $fGC = Join-Path $here 'cc-l-copie24.scp'; $tO = @{}; $tC = @{}; $jG = @{}; $scG = @{}; $kG = @()
for ($tn = 0; $tn -lt 24; $tn++) { $k = "$([math]::Floor($tn / 2)).$($tn % 2)"; $scG[$k] = $true; if ($tn -lt 14) { $kG += $k; $jG[$k] = $mO[1]; $tO[$tn] = @($j121, $j121, $j121); $tC[$tn] = @($jD, $jD, $jD) } else { $tO[$tn] = @($f2, $f2, $f2); $tC[$tn] = @($f2, $f2, $f2) } }
Write-CcScp $fGO $tO 3; Write-CcScp $fGC $tC 3
function Invoke-CcLGuard($jit) {
    $rep = Start-CcL $fGC $jit 2; $rep.Scope = $scG; $rep.Content = @{ Path = $fGO; Proc = $null; Why = ''; Ref = (Read-ScpTrackRevs $fGO); Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = $false; Gap = @{} }
    $w = @(); $lg = @(); for ($i = 0; $i -lt 3 -and $script:Rep; $i++) { $x = Step-CcL $rep; $w += $x.W; $lg += $x.Log }
    return @{ W = $w; Log = $lg; Rep = $rep; Lc = $script:LastCheck }
}
$v1 = Invoke-CcLGuard $jG; $v0 = Invoke-CcLGuard $null; $kGt = $kG -join ', '
$eS = " ; 14 piste(s) faible(s) au contenu différent de l'image et au jitter déjà au-delà de 120 ns dans la source : $kGt (la source peut être en cause autant que la disquette)"
$eC = "Ce constat ne change pas l'état des pistes ; une piste faible dont le jitter dépasse déjà 120 ns dans la source reste réécrite quand son contenu est différent."
Chk 'L14' (-not $v1.Rep.Safety -and $v1.W.Count -eq 3 -and @($v1.W | Where-Object { $_ -cne ($kG -join ',') }).Count -eq 0 -and [int]$v1.Rep.Round -eq 2 -and ([string]$v1.Lc.Text).Contains($eS) -and [int]$v1.Lc.Level -eq 3 -and @($v1.Log | Where-Object { "$_".EndsWith($eC) }).Count -eq 1 -and @($v1.Log | Where-Object { "$_".StartsWith('Plus de la moitié') }).Count -eq 0 -and
    $v0.Rep.Safety -and [int]$v0.Rep.Round -eq 0 -and -not ([string]$v0.Lc.Text).Contains('dans la source') -and @($v0.Log | Where-Object { "$_".EndsWith("Ce constat ne change ni l'état des pistes ni les réécritures.") }).Count -eq 1) "14 pistes de 24 au jitter de la source et au contenu different : garde-fou $($v1.Rep.Safety), $($v1.Rep.Round) passes, « $($v1.Lc.Text) » ; sans jitter de source : garde-fou $($v0.Rep.Safety), $($v0.Rep.Round) passe"
'--- M : relecture de la rc3, pistes perdues ou regularisees'
# Piste hors norme de l original (0.1) absente ou illisible sur la copie : jamais ignoree. Une seule passe permise (Max 0),
# puis les passes habituelles (Max 5) ; temoins : lisible et identique (N2), lisible et differente (N1, L8)
$sh = New-Object 'int[]' 20; for ($i = 0; $i -lt 20; $i++) { $sh[$i] = 4000 }; $bad3 = @($sh, $sh, $sh)
$ma = Invoke-CcN $same3 $null; $mb = Invoke-CcN $same3 $bad3
$okM = @(foreach ($x in $ma, $mb) {
    (@($x.Read.OverKeys.Keys) -join ',') -ceq '0.1' -and (@($x.Lc.Weak) -join ',') -ceq '0.1' -and -not $x.Lc.Ok -and [int]$x.Lc.Healthy -eq 3 -and [string]$x.Lc.Map['0.1'] -ceq 'bad' -and -not ([string]$x.Lc.Text).Contains('déjà hors norme') -and ([string]$x.Lc.Text).Contains('0.1') -and
    -not $x.Fin.Ok -and ([string]$x.Fin.V).StartsWith('RESTAURATION ÉCHOUÉE') -and ([string]$x.Fin.V).Contains('0.1') -and -not ([string]$x.Fin.D).Contains('déjà irrégulière') })
Chk 'M1' (($okM -join ',') -ceq 'True,True' -and [bool]$ma.Rep.State['0.1'].Bad -and [bool]$mb.Rep.State['0.1'].Bad) "piste hors norme de l original absente : « $($ma.Lc.Text) » / « $($ma.Fin.V) » / « $($ma.Fin.D) » ; illisible : « $($mb.Lc.Text) » / « $($mb.Fin.V) »"
$mc = Invoke-CcLRest $null 6 $null $nX; $md = Invoke-CcLRest $bad3 6 $null $nX; $me = Invoke-CcLRest $same3 1 $null $nX
$w6 = '[0.1]' * 6
Chk 'M2' ($mc.W -ceq $w6 -and $md.W -ceq $w6 -and -not $mc.Fin.Ok -and -not $md.Fin.Ok -and ([string]$mc.Fin.V).Contains('0.1') -and ([string]$md.Fin.V).Contains('0.1') -and $me.W -ceq '[]' -and $me.Lc.Ok) "passes de reecriture : absente $($mc.W), illisible $($md.W), « $($mc.Lc.Text) » / « $($mc.Fin.V) » ; lisible et identique : aucune ($($me.W))"
# Retablie par la premiere reecriture : plus faible, plus reecrite, restauration non echouee
$mf = Invoke-CcLRest $null 2 $null $nX $same3; $mg = Invoke-CcLRest $bad3 2 $null $nX $same3
Chk 'M2b' ($mf.W -ceq '[0.1][]' -and $mg.W -ceq '[0.1][]' -and $mf.Lc.Ok -and $mg.Lc.Ok -and $mf.Fin.Ok -and $mg.Fin.Ok -and -not ([string]$mf.Fin.V).StartsWith('RESTAURATION ÉCHOUÉE')) "piste hors norme absente ou illisible, relue identique apres une reecriture : $($mf.W), $($mg.W), « $($mf.Lc.Text) » / « $($mf.Fin.V) »"
$rpM = @{ Ignore = @{ '0.1' = $true; '1.0' = $true }; SrcOver = @{ '0.1' = $true }; State = @{} }
$tiM = @(foreach ($s in @{ Content = '' }, @{ Content = 'diff' }, @{ Bad = $true }, @{ Missing = $true }, @{ NoSignal = $true }) { $rpM.State['0.1'] = $s; $rpM.State['1.0'] = $s; "$([int](Test-RepIgnored $rpM '0.1'))$([int](Test-RepIgnored $rpM '1.0'))" })
$rpM.Ignore = $null; $tiM += "$([int](Test-RepIgnored $rpM '0.1'))"
# Meme piste non comparee : citee a part quand elle est lisible, pas quand elle est sans signal (deja comptee perdue)
$rpU = @{ SpliceRef = 1; Content = @{ Orig = 'o'; Why = ''; Done = @{}; Slip = @{} }; Ignore = @{ '0.1' = $true }; SrcOver = @{ '0.1' = $true }; State = @{ '0.1' = @{ Level = 2 } } }
$uM = @(Get-RepUncompared $rpU @('0.1')) -join ','; $rpU.State['0.1'].NoSignal = $true; $uM += '/' + (@(Get-RepUncompared $rpU @('0.1')) -join ',')
Chk 'M3' (($tiM -join ' ') -ceq '11 01 01 01 01 0' -and $uM -ceq '0.1/') "Test-RepIgnored, piste hors norme puis piste critique de l original : meme contenu, different, illisible, absente, sans signal, sans liste : $($tiM -join ' ') ; Get-RepUncompared, lisible puis sans signal : $uM"
# M7 (etape 12g) : etape 7 de la barre (vraie Start-RestoreCompare) : piste perdue sur la copie nommee, etape en echec,
# « aucune difference » seulement quand aucune ne manque ; retablie par une reecriture, ou jamais perdue : ligne d avant
$tcL = 'piste(s) 0.1 absente(s) ou illisible(s) sur la copie, non comparée(s) ; 3 piste(s) comparée(s), sans différence'
$ok4 = "step 7 ok|contenu de 4 piste(s) comparé à l'original, aucune différence"; $r7 = @()
$n7 = Invoke-CcN @($f2, $f2, $f2) $null; $n7b = Invoke-CcN @($f2, $f2, $f2) @($f2, $f2, $f2)
foreach ($x in @('hors norme absente', $ma), @('hors norme illisible', $mb), @('hors norme absente, 5 passes', $mc), @('hors norme illisible, 5 passes', $md), @('ordinaire absente', $n7)) {
    $s7 = (Invoke-CcCompare $x[1].Lc) -join '/'; if ($s7 -cne "step 7 fail|$tcL" -or $x[1].Fin.Ok) { $r7 += "$($x[0]) : « $s7 »" }
    if (@($x[1].Fin.Rep | Where-Object { "$_".StartsWith('Règles') -and "$_".Contains('contenu des pistes comparables comparé') }).Count -ne 1) { $r7 += "$($x[0]) : rapport" }
}
$q7 = Invoke-CcLRest $null 2 $null $f2 @($f2, $f2, $f2)
foreach ($x in @('retablie', $q7), @('jamais perdue', $n7b), @('hors norme retablie', $mf), @('hors norme illisible puis retablie', $mg)) { $s7 = (Invoke-CcCompare $x[1].Lc) -join '/'; if ($s7 -cne $ok4 -or @($x[1].Lc.Cmp.Lost).Count -ne 0) { $r7 += "$($x[0]) : « $s7 »" } }
if ($q7.W -cne '[0.1][]') { $r7 += "retablie : passes $($q7.W)" }
$script:Lang = 'en'; $s7 = (Invoke-CcCompare $ma.Lc) -join '/'; $script:Lang = 'fr'
if ($s7 -cne 'step 7 fail|track(s) 0.1 missing or unreadable on the copy, not compared; 3 track(s) compared, no difference') { $r7 += "anglais : « $s7 »" }
# Avec une piste differente ; aucune comparee ; comparee a une passe, puis absente : le resultat d avant ne compte plus
$k7 = $okChk.Clone(); $k7.Ok = $false; $k7.Cmp = New-CcCmp @{ '3.0' = 2; '4.0' = 0; '5.0' = 0 } @{}; $k7.Cmp.Diff = @('3.0'); $k7.Cmp.Lost = @('5.0'); $s7 = (Invoke-CcCompare $k7) -join '/'
if ($s7 -cne "step 7 fail|contenu différent de l'original sur 1 piste(s), 2 comparée(s) ; piste(s) 5.0 absente(s) ou illisible(s) sur la copie, non comparée(s)") { $r7 += "differente : « $s7 »" }
$k7.Cmp = New-CcCmp @{} @{}; $k7.Cmp.Lost = @('5.0'); $s7 = (Invoke-CcCompare $k7) -join '/'
if ($s7 -cne 'step 7 fail|piste(s) 5.0 absente(s) ou illisible(s) sur la copie, non comparée(s)') { $r7 += "aucune comparee : « $s7 »" }
$k7.Cmp = New-CcCmp @{ '3.0' = 0; '4.0' = 0 } @{}; $k7.Cmp.Lost = @('5.0'); $k7.Cmp.Near = @('3.0'); $s7 = (Invoke-CcCompare $k7) -join '/'
if ($s7 -cne "step 7 fail|piste(s) 5.0 absente(s) ou illisible(s) sur la copie, non comparée(s) ; 2 piste(s) comparée(s), sans différence (sauf près des endroits irréguliers de l'original sur 1 piste(s), où une différence ne serait pas distinguée)") { $r7 += "endroits irreguliers : « $s7 »" }
$rp7 = @{ State = @{ '0.0' = @{}; '0.1' = @{ Bad = $true; Missing = $true }; '1.0' = @{ Bad = $true }; '1.1' = @{ NoSignal = $true }; '2.0' = @{ Bad = $true }; '2.1' = @{ Bad = $true; Missing = $true }; '3.0' = @{ Bad = $true } }
          Unf = @{ '2.1' = $true }; Ignore = @{ '3.0' = $true }; SrcOver = $null; Content = @{ Orig = 'o'; Why = ''; Done = @{ '0.0' = 0; '0.1' = 0; '2.0' = 0 }; Slip = @{ '0.1' = 0 }; Excl = @{}; Skip = @{ '1.0' = $true; '1.1' = $true } } }
$l7 = @((Get-ContentCmpSummary $rp7).Lost) -join ','
if ($l7 -cne '0.1,1.0,1.1') { $r7 += "Lost « $l7 »" }
# Pistes non comparees sans etre perdues (exclue, sans repere commun ; 3.0, comparee a travers l index, n en est pas) : leur nombre
$m7 = { $x = New-CcCmp @{ '3.0' = 0; '4.0' = 0 } @{} @{ '6.0' = 'nojudge' } @{ '3.0' = $true; '7.0' = $true; '8.0' = $true }; $x.Lost = @(); return $x }
$t7 = "contenu de 2 piste(s) comparé à l'original, aucune différence"; $u7 = @{ '8.0' = $true }
$k7.Cmp = & $m7; $s7 = (Invoke-CcCompare $k7) -join '/'; if ($s7 -cne "step 7 ok|$t7 ; 3 autre(s) piste(s) non comparée(s)") { $r7 += "non comparees : « $s7 »" }
$s7 = (Invoke-CcCompare $k7 $u7) -join '/'; if ($s7 -cne "step 7 ok|$t7 ; 2 autre(s) piste(s) non comparée(s)") { $r7 += "dont une non formatee : « $s7 »" }
$script:Lang = 'en'; $s7 = (Invoke-CcCompare $k7 $u7) -join '/'; $script:Lang = 'fr'; if (-not $s7.EndsWith('; 2 other track(s) not compared') -or $s7 -match 'piste') { $r7 += "non comparees, anglais : « $s7 »" }
$k7.Cmp.Lost = @('7.0'); $s7 = (Invoke-CcCompare $k7 $u7) -join '/'
if ($s7 -cne 'step 7 fail|piste(s) 7.0 absente(s) ou illisible(s) sur la copie, non comparée(s) ; 2 piste(s) comparée(s), sans différence ; 1 autre(s) piste(s) non comparée(s)') { $r7 += "perdue et non comparee : « $s7 »" }
$k7.Cmp = & $m7; $k7.Cmp.Diff = @('4.0'); $s7 = (Invoke-CcCompare $k7 $u7) -join '/'
if ($s7 -cne "step 7 fail|contenu différent de l'original sur 1 piste(s), 2 comparée(s) ; 2 autre(s) piste(s) non comparée(s)") { $r7 += "differente et non comparees : « $s7 »" }
$k7.Cmp = New-CcCmp @{ '3.0' = 0; '4.0' = 0 } @{} @{} @{ '3.0' = $true; '8.0' = $true }; $s7 = (Invoke-CcCompare $k7 $u7) -join '/'; if ($s7 -cne "step 7 ok|$t7") { $r7 += "tout compare, une non formatee : « $s7 »" }
Chk 'M7' ($r7.Count -eq 0) "etape 7 et rapport : piste perdue nommee, etape en echec ; retablie ou jamais perdue : « contenu de 4 piste(s)… aucune difference » ; pistes perdues : « $l7 » (ni non formatee, ni ignoree, ni comparee) ; ecarts : $(if ($r7.Count) { $r7 -join ' | ' } else { 'aucun' })"
# Piste « a surveiller » par son jitter (JitKeys), regularisee, encore faible au meme contenu : plus excusee
$mR = Invoke-CcLRest @($j130, $j130, $j130) 6 { param($r) $script:FluxWrite = @{ Regular = $true; Reg = @('0.1'); Points = @() } }
$fwM = @{ Src = $fNO; Splice = $false; Regular = $true; Reg = @('0.1'); Points = @(); Kept = @(); NoFollow = @() }
$rdM = @{ Orig = $fNO; Read = $mR.Read }; $woM = @{}
foreach ($cM in 'reg', 'decoche', 'autre', 'sans', 'erreurs', 'raccord', 'raccord decoche', 'raccord seul') {
    $script:FluxWrite = $fwM.Clone(); $rdM.Read = $mR.Read
    if ($cM -ceq 'decoche') { $script:FluxWrite.Regular = $false; $script:FluxWrite.Reg = @() } elseif ($cM -ceq 'autre') { $script:FluxWrite.Reg = @('1.0') } elseif ($cM -ceq 'sans') { $script:FluxWrite = $null }
    elseif ($cM -ceq 'erreurs') { $rdM.Read = $mR.Read.Clone(); $rdM.Read.JitKeys = @{} }
    elseif ($cM -clike 'raccord*') {   # piste aussi au raccord du duplicateur
        $rdM.Read = $mR.Read.Clone(); $rdM.Read.JoinKeys = @{ '0.1' = $true }
        if ($cM -ceq 'raccord decoche') { $script:FluxWrite.Regular = $false; $script:FluxWrite.Reg = @() } elseif ($cM -ceq 'raccord seul') { $rdM.Read.JitKeys = @{} }
    }
    $o = Get-RestoreWeakOrigin $rdM @('0.1') $mR.Lc; $woM[$cM] = "$(@($o.Same) -join ',')/$(@($o.Other) -join ',')/$($o.Why['0.1'])"
}
Chk 'M4' ($mR.W -ceq $w6 -and $mR.Lc.WeakEnd -and [int]$mR.Lc.Cmp.Done['0.1'] -eq 0 -and $woM['reg'] -ceq '/0.1/' -and $woM['autre'] -ceq '0.1//à surveiller' -and $woM['decoche'] -ceq $woM['autre'] -and $woM['sans'] -ceq $woM['autre'] -and $woM['erreurs'] -ceq $woM['autre'] -and $woM['raccord'] -ceq '/0.1/' -and $woM['raccord decoche'] -ceq "0.1//raccord d'écriture près de l'index" -and $woM['raccord seul'] -ceq $woM['raccord decoche']) "piste au jitter eleve sur l original : regularisee « $($woM['reg']) » ; autre piste regularisee « $($woM['autre']) » ; reglage decoche « $($woM['decoche']) » ; sans fichier derive « $($woM['sans']) » ; a surveiller par ses erreurs seules « $($woM['erreurs']) » ; au raccord aussi : regularisee « $($woM['raccord']) », reglage decoche « $($woM['raccord decoche']) », sans jitter eleve « $($woM['raccord seul']) »"
$script:FluxWrite = $fwM.Clone(); $m5 = Invoke-CcFinish $mR.Lc $mR.Read @() 'fr' $null @{ Orig = $fNO }; $script:FluxWrite = $null; $m5n = Invoke-CcFinish $mR.Lc $mR.Read @() 'fr' $null @{ Orig = $fNO }
Chk 'M5' (-not $m5.Ok -and ([string]$m5.V).StartsWith('RESTAURATION ÉCHOUÉE') -and ([string]$m5.V).Contains('0.1') -and $m5n.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER') "ecran de fin : regularisee « $($m5.V) » / « $($m5.D) » ; non regularisee « $($m5n.V) »"
# Rapport : disquette identique a l original, cylindre 3 preserve : sa piste n est pas citee dans « Fin d ecriture »
$m6 = Invoke-CcFinish $okChk @{} @() 'fr' $spl @{ OnOriginal = $true; Preserved = @(3) }; $m6b = Invoke-CcFinish $okChk @{} @() 'fr' $spl @{ OnOriginal = $true; Preserved = @(3, 4) }
$l6 = @($m6.Rep | Where-Object { $_.StartsWith("Fin d'écriture") }); $l6b = @($m6b.Rep | Where-Object { $_.StartsWith("Fin d'écriture") })
Chk 'M6' ($l6.Count -eq 1 -and $l6[0].Contains('(4.0)') -and -not $l6[0].Contains('3.0') -and $l6b.Count -eq 0) "rapport, cylindre 3 preserve : « $($l6 -join ' | ') » ; cylindres 3 et 4 : $($l6b.Count) ligne"
foreach ($p in @($fLO, $fLC, $fLn, $fNO, $fNC, $fGO, $fGC)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$script:Restore = $null; $script:LastCheck = $null; $script:Rep = $null

'--- T : textes'
$repT = @{ State = @{}; Content = @{ Why = ''; Done = @{ '0.0' = 0; '0.1' = 0 }; Skip = @{}; Sure = @{ '0.0' = $true }; By = $false } }
$tT = Get-ContentCheckText $repT
$script:Lang = 'en'; $tTe = Get-ContentCheckText $repT; $script:Lang = 'fr'
Chk 'T1' ($tT -ceq "Vérification du contenu : 2 piste(s) comparée(s) au flux que gw tire de l'image, aucune différence. Sur 1 piste(s), une différence déclenche une réécriture ; sur les 1 autre(s) (pistes particulières de l'image), elle est seulement signalée." -and $tTe.EndsWith(' On 1 track(s), a difference triggers a rewrite; on the 1 other(s) (special tracks of the image), it is only reported.')) "D8-e : « $tT » ; « $tTe »"
$newKeys = @("Contrôle de la copie : contenu comparé à l'original sur {0} piste(s), à travers l'index compris : aucune différence.", "Contrôle de la copie : comparaison du contenu à l'original non faite, {0}.",
    "Restauration : piste {0} : contenu identique à l'original ; l'original y était déjà irrégulier ({1}).", 'zones de vitesse décalée', "raccord d'écriture près de l'index", 'original illisible',
    "Non contrôlées à travers l'index : {0} de ces piste(s) ({1}), ignorées ou non comparables autour de l'index : le contrôle ne les a pas comparées à l'original à cet endroit.",
    "{0} piste(s) seulement décalée(s) près de l'index : {1}", "Contrôle de la copie : {0} autre(s) piste(s) au contenu différent de l'original seront réécrites : {1}.",
    'Pistes à revoir : {0} : essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur.',
    "Contrôle de la copie : sur {0} piste(s) écrite(s) avec la fin d'écriture placée dans un espace vide ({1}), quelques blocs diffèrent de l'original aux bords des parties comparées sur le tour entier, là où le contenu de la copie est décalé ; comparées en tenant compte de ce décalage, elles ont le contenu de l'original. Constat seul : ces pistes ne sont pas réécrites pour cela.", "{0} piste(s) protégée(s), instable(s) ou sans repère commun n'ont pas pu être comparée(s) à l'original ({1}) : un décalage n'y serait pas vu.",
    "{0} piste(s) reste(nt) faible(s) ({1}) ; l'original y était déjà irrégulier à la lecture. Une autre disquette de destination n'y changerait probablement rien.", "Essayez la copie sur la machine d'origine.",
    "Le contenu de la copie est celui de l'original sur les {0} piste(s) comparées.", "{0} piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.",
    "Le contenu de la copie est celui de l'original sur les {0} piste(s) comparées sur le tour entier ; {1} autre(s) piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.",
    "{0} piste(s) ({1}) ont un contenu décalé ou différent de l'original, et leur écriture finit à l'index, au milieu des données. Une autre disquette de destination n'y changerait probablement rien : cochez « Placer la fin de l'écriture d'une copie de flux dans un espace vide » dans la page « Paramètres », puis relancez la restauration.",
    "Pistes au même contenu que l'original, déjà irrégulières sur l'original : {0}.", 'Restauration terminée, à vérifier', "Date        : {0}, durée {1} (dont {2} d'attente du changement de disquette)",
    "Restauration : sur {0} piste(s) ({1}), l'index tombe au milieu de données. Leur écriture finira à l'index : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Avec les options choisies, le contrôle ne pourra pas les comparer à l'original.",
    "Contrôle de la copie : raccord du duplicateur compté sur {0} piste(s) ({1}) : leur contenu diffère de l'original.", "Contrôle de la copie : raccord du duplicateur compté sur {0} piste(s) ({1}) : leur contenu n'a pas pu être comparé à l'original.",
    "Contrôle de la copie : raccord du duplicateur compté sur {0} piste(s) ({1}) : leur position n'a pas pu être calée sur l'original.", "Contrôle : {0} piste(s) non formatée(s) sur l'original, non comptée(s) : {1}", ' (réécriture automatique désactivée)',
    "Contrôle : {0} piste(s) non comparée(s) à l'original, non comptée(s) comme saine(s) : {1}. Un décalage n'y serait pas vu.", 'Le flux a été recopié et toutes les pistes jugées de la copie sont saines.',
    " ; {0} piste(s) non comparée(s) à l'original (un décalage n'y serait pas vu), non comptée(s) comme saine(s) : {1}", " ; {0} piste(s) non formatée(s) sur l'original, non comptée(s) : {1}",
    " ; copie non comparée à l'original (un décalage n'y serait pas vu) ; {0} piste(s) déjà hors norme dans l'original, non comptée(s) comme saine(s) : {1}", "Contrôle : copie non comparée à l'original (un décalage n'y serait pas vu) ; {0} piste(s) déjà hors norme dans l'original, non comptée(s) comme saine(s) : {1}.",
    "Contrôle de la copie : contenu comparé à l'original sur {0} piste(s), à travers l'index compris : aucune autre différence.", "{0} piste(s) déjà irrégulière(s) sur l'original ({1}) : non comptée(s) comme saine(s).",
    'Contrôle de la copie : relecture sans la tolérance du raccord impossible ({0}) ; mesure gardée pour {1}.', "aucune piste comparable à l'original", 'comparaison du contenu non faite pour cette copie',
    "Fin d'écriture : placée dans un espace vide sur {0} piste(s) ({1}).", "Les données de {0} piste(s) ({1}) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien.")
$script:Lang = 'en'; $untr = @($newKeys | Where-Object { (T $_) -ceq $_ }); $script:Lang = 'fr'
Chk 'T2' ($untr.Count -eq 0) "cles nouvelles traduites en anglais ($($newKeys.Count) echantillons) ; non traduites : $(if ($untr.Count) { $untr -join ' | ' } else { 'aucune' })"

foreach ($p in @($fO, $fC, $fWO, $fWC, $fP, $fP0, $fP1)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$nk = ''; if ($script:Fail) { $nk = ' ; non conformes : ' + (@($script:FailIds) -join ', ') }
"=== bilan logic-controle-copie : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
