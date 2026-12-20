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
#  T   textes : D8-e (Get-ContentCheckText d une ecriture d image, inchange par ailleurs) en francais et en anglais.
#  Cloture de l etape 4 : C10 a C12, fenetre du point de fin d ecriture (vraies Get-ContentSpliceWin, Add-ContentSpliceCheck,
#      Set-ContentVerdicts, Get-ContentSpliceLines : (a) ecarte la fenetre, difference de (a) seule = constat, glissement
#      (b) toujours reecrit) ; F13 corrige (ligne « Fin d'ecriture » sans moitie vide, « Regles » selon la comparaison faite) ;
#      F14, etape 7 de la barre (vraie Start-RestoreCompare) ; F15, ecran d echec de pistes seulement glissees.
# Donnees fabriquees seulement (lecteur « ALPHA ») ; bloc C# ScpStats de 030 copie tel quel ; aucun gw, aucune fenetre.
# Non couvert ici : les captures reelles (rejeu hors depot), l ecriture du bloc WRSP (etape 5), Complete-WriteCheck
# (LastCheck.Cmp et WeakEnd : lus tels quels par les cas F).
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
        'Get-FluxSegments', 'Compare-TrackContent', 'Add-ContentCheck', 'Get-SpliceTailCount', 'Get-SpliceShiftNs', 'Get-SpliceJoinShiftNs', 'Compare-TrackSplice', 'Get-ContentSpliceExcl',
        'Test-ContentOrigUnstable', 'Add-ContentSpliceCheck', 'Get-ContentSpliceLines', 'Get-ContentCmpSummary', 'Get-ContentCheckText', 'Set-ContentVerdicts',
        'Get-ContentVerdict', 'Get-ContentDiffCounts', 'Get-ContentSpliceWin')
    '300-fn-restauration.ps1'   = @('Complete-RestoreRead', 'Set-RestoreRepRules', 'Get-RestoreEdgeGroup', 'Finish-Restore', 'Write-RestoreReport', 'Get-RestoreKeepCyls',
        'Get-RestoreFluxDetail', 'Get-RestoreWeakOrigin', 'Start-RestoreCompare')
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
    if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and $st.Left.Extent.Text -match '^\$script:(Scp|ContentCheck|ContentSplice|ContentSure|ContentOff|FluxSplice|RestoreStd|RestoreEdge|HealthErrOk|NoSignal|ScoreAsymK|StabFallbackOk)') { [void]$sb.AppendLine($st.Extent.Text) }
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
Chk 'A1' ([double]$script:ContentSpliceWinNs -eq 6000000 -and [int]$script:ContentSpliceMinAnchors -eq 1 -and [double]$script:ScpIdxJoinTolAlignNs -eq 20000 -and $script:FluxSpliceOn -eq $false -and $script:ContentCheckOn -eq $true) "ContentSpliceWinNs $($script:ContentSpliceWinNs) (6 000 000), ContentSpliceMinAnchors $($script:ContentSpliceMinAnchors) (1), ScpIdxJoinTolAlignNs $($script:ScpIdxJoinTolAlignNs) (20 000), FluxSpliceOn $($script:FluxSpliceOn) (faux jusqu a l etape 5), ContentCheckOn $($script:ContentCheckOn)"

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
Chk 'C7' ([string]$vC.Text -ceq " ; 1 piste(s) au contenu différent de l'original : 0.0" -and [int]$vC.Level -eq 3 -and [string]$vC.Short -ceq "1 piste(s) au contenu différent de l'original après 0 réécriture(s) : 0.0" -and $smC -and (@($smC.Diff) -join ',') -ceq '0.0' -and $smC.Done.Count -eq $cc.Done.Count -and -not $smC.Why) "vraie Get-ContentVerdict : « $($vC.Text) », niveau $($vC.Level), bilan « $($vC.Short) » ; Get-ContentCmpSummary : Diff $(@($smC.Diff) -join ',')"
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
Chk 'C11' ($cw.Win.Count -eq 3 -and [int]$cn.Done['0.0'] -gt 0 -and [int]$cw.Done['0.0'] -eq 0 -and [int]$cw.Done['0.1'] -gt 0 -and [int]$cw.Slip['0.1'] -eq 0 -and ($dN -join ',') -ceq '0.0,0.1,1.0' -and ($dW -join ',') -ceq '1.0' -and $cw.WinOnly.ContainsKey('0.1') -and [string]$repW.State['0.1'].Content -cne 'diff' -and [string]$repW.State['1.0'].Content -ceq 'diff') "copie abimee pres du point : (a) $($cn.Done['0.0']) bloc(s) sans fenetre, $($cw.Done['0.0']) avec ; abimee loin du point : (a) $($cw.Done['0.1']), (b) $($cw.Slip['0.1']) : constat seul (WinOnly), non differente ; glissee : (b) $($cw.Slip['1.0']), differente meme avec une fenetre ; differentes avec fenetres « $($dW -join ',') » (1.0), sans « $($dN -join ',') » (0.0,0.1,1.0)"
$lW = @(Get-ContentSpliceLines $repW $keysW $dW $true)
$eW = "Contrôle de la copie : sur 1 piste(s) écrite(s) avec la fin d'écriture placée dans un espace vide (0.1), quelques blocs diffèrent de l'original loin de l'index, sans décalage à travers l'index. Constat seul : ces pistes ne sont pas réécrites pour cela."
$script:Lang = 'en'; $lWe = @(Get-ContentSpliceLines $repW $keysW $dW $true); $script:Lang = 'fr'
Chk 'C12' ($lW.Count -ge 2 -and [string]$lW[0] -ceq $eW -and [string]$lW[1] -ceq "Contrôle de la copie : 1 piste(s) décalée(s) près de l'index par rapport à l'original : 1.0. La fin de l'écriture a laissé un décalage dans leurs données. Ces pistes seront réécrites." -and ([string]$lWe[0]).StartsWith('Copy check: on 1 track(s) written with the write end placed in an empty space (0.1)')) "lignes du journal : « $($lW -join ' / ') » ; anglais « $(if ($lWe.Count) { $lWe[0] }) »"
foreach ($p in @($fO2, $fC2)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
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
function Stop-WriteCheck([switch]$GwError, [switch]$Erasing) { $script:WcaEnd = -1 }
function Complete-WriteCheck([switch]$GwError) { $script:WcaEnd++ }
function Get-RepPassWhat($rep) { return '' }
function Format-EraseTracks($ers) { return 'pistes' }
function Add-RepReads($groups, [string]$extras) { $script:RLog.Add("relectures : $(@($groups) -join ' ')") }
function Start-RepPending { $script:RLog.Add('passe lancee') }
function Invoke-CcWca([string]$copy, $joinRef, [int]$max = 0, [bool]$restore = $true) {
    $script:WriteTracks = @{}; $script:WriteRetries = @{}; $script:RLog.Clear(); $script:WcaEnd = 0
    if ($restore) { $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA' } } else { $script:Restore = $null; $script:ContentCheckOn = $false }
    $sc = @{}; foreach ($k in '0.0', '0.1', '1.0', '1.1') { $sc[$k] = $true }
    $script:Rep = @{ Round = 0; Max = $max; Scope = $sc; Scps = @($copy); State = @{}; Retries = @{}; Rewrites = @{}; Written = @{}; Weak = @(); Ignore = @{}
                     ReadOpts = @(); Base = @(); Common = @(); EraseMode = 'hfreq'; UserTSpec = ''; Image = 'copie.scp'; Pending = (New-Object 'System.Collections.Generic.Queue[string[]]') }
    if ($restore) { $script:Rep.SpliceRef = $fWO; $script:Rep.JoinRef = $joinRef }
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
$eW2 = "Contrôle de la copie : raccord du duplicateur compté sur 1 piste(s) (1.1) : leur contenu diffère de l'original, ou leur position n'a pas pu être calée sur l'original."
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

'--- F : verdict de la copie de flux (vraie Finish-Restore)'
$script:VRes = $null
function Show-RestoreResult([bool]$ok, [string]$text, [string]$icon = '') { $script:VRes = @{ Ok = $ok; Text = $text; Icon = $icon } }
function Close-Restore { }
$script:VersionLabel = '0.0'; $script:RestoreRules = @{ ReadRevs = 3; RepairPasses = 5 }; $script:RsStepNames = @('Lecture')
$fRep = Join-Path $here 'cc-rapport.txt'
function New-CcCmp($done, $slip, $excl = @{}, $skip = @{}) { return @{ Why = ''; Done = $done; Slip = $slip; Excl = $excl; Skip = $skip; Diff = @() } }
function Invoke-CcFinish($chk, $read = @{}, $warn = @(), [string]$lang = 'fr', $splice = $null) {
    $script:RLog.Clear(); $script:Lang = $lang
    $rd = @{ WeakKeys = @{}; Edge = $null }; foreach ($k in @($read.Keys)) { $rd[$k] = $read[$k] }
    if ($splice) { $rd.Splice = $splice }
    $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA'; Read = $rd; Preserved = @(); Name = 'essai'; Start = (Get-Date); Steps = @{}; Plan = 'flux'; Report = $fRep; Choice = 'flux'; SpliceWarn = $warn }
    $script:LastCheck = $chk
    Finish-Restore
    $script:Lang = 'fr'
    $rp = [System.IO.File]::ReadAllLines($fRep, [System.Text.Encoding]::UTF8); Remove-Item -LiteralPath $fRep -Force
    return @{ Ok = $script:VRes.Ok; Icon = [string]$script:VRes.Icon; V = ([string]$script:VRes.Text).Split("`n")[0]; D = ([string]$script:VRes.Text).Split("`n")[2]; Log = @($script:RLog); Rep = $rp }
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
$e3 = "Le flux a été recopié. Toutes les pistes de la copie sont saines et leur contenu est celui de l'original sur les 3 piste(s) comparées à l'original ; 1 piste(s) protégées ou instables ne sont pas comparées. Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine."
Chk 'F3' ($v3.D -ceq $e3) "texte 4.f corrige (une piste exclue, la piste non formatee 79.0 hors du compte) : « $($v3.D) »"
$chkC = $okChk.Clone(); $chkC.Cmp = New-CcCmp @{ '0.0' = 0 } @{ '0.0' = 0 } @{} @{ '3.0' = $true }
$v4 = Invoke-CcFinish $chkC
Chk 'F4' ($v4.D -ceq "Le flux a été recopié. Toutes les pistes de la copie sont saines et leur contenu est celui de l'original sur les 1 piste(s) comparées à l'original ; 1 piste(s) protégées, instables ou non comparables ne sont pas comparées. Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.") "piste non comparable : « $($v4.D) »"
$v5 = Invoke-CcFinish $chkA @{} @('3.0')
$e5 = "Le flux a été recopié, mais 1 piste(s) (3.0) peuvent être décalées près de l'index : l'index y tombe au milieu de données et le contrôle n'a pas pu les comparer à l'original. Essayez la copie sur la machine d'origine."
$v5b = Invoke-CcFinish $chkA @{} @('0.1')
Chk 'F5' ($v5.Ok -and $v5.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and $v5.Icon -ceq 'h1' -and $v5.D -ceq $e5 -and $v5b.V -ceq 'RESTAURATION RÉUSSIE') "piste a risque non comparee a travers l index : « $($v5.V) », icone $($v5.Icon), « $($v5.D) » ; piste a risque comparee (0.1) : « $($v5b.V) »"
$script:FluxSpliceOn = $true; $v5c = Invoke-CcFinish $chkA @{} @('3.0'); $script:FluxSpliceOn = $false
Chk 'F6' ($v5c.D -ceq "Le flux a été recopié, mais 1 piste(s) (3.0) peuvent être décalées près de l'index : Studio n'a pas pu y placer la fin de l'écriture dans un espace vide. Essayez la copie sur la machine d'origine.") "texte 4.g quand Studio place la fin de l ecriture (etape 5) : « $($v5c.D) »"
$chkW = @{ Ok = $false; Short = '1 piste(s) faible(s) : 5.0'; Text = 'CONTROLE'; Zones = @{}; WeakEnd = $true; Weak = @('5.0'); Cmp = (New-CcCmp @{ '5.0' = 0 } @{ '5.0' = 0 }) }
$v6 = Invoke-CcFinish $chkW @{ JoinKeys = @{ '5.0' = $true } }
$e6l = "Restauration : piste 5.0 : contenu identique à l'original ; l'original y était déjà irrégulier (raccord d'écriture près de l'index)."
Chk 'F7' ($v6.Ok -and $v6.V -ceq 'RESTAURATION TERMINÉE, À VÉRIFIER' -and $v6.Icon -ceq 'h1' -and $v6.D -ceq "La copie a le même contenu que l'original sur 1 piste(s) restée(s) faible(s) (5.0) ; l'original y était déjà irrégulier à la lecture. Une autre disquette de destination n'y changerait probablement rien. Essayez la copie sur la machine d'origine." -and @($v6.Log) -ccontains $e6l) "cas A (B2) : piste faible au contenu de l original deja irregulier : « $($v6.V) », « $($v6.D) » ; journal « $e6l »"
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
$v11 = Invoke-CcFinish $chkB @{ UnfKeys = @{ '79.0' = $true } } @() 'en'
$v11b = Invoke-CcFinish $chkW @{ JoinKeys = @{ '5.0' = $true } } @() 'en'
Chk 'F12' ($v11.D -ceq "The flux was copied. All tracks of the copy are healthy and their content is that of the original on the 3 track(s) compared with the original; 1 protected or unstable track(s) are not compared. Studio does not decode the sectors of a flux copy: try it on the original machine." -and $v11b.V -ceq 'RESTORE FINISHED, TO BE CHECKED' -and @($v11b.Log) -ccontains "Restore: track 5.0: content identical to the original; the original was already irregular there (write splice near the index).") "anglais : « $($v11.D) » ; « $($v11b.V) »"
$spl = @{ Tracks = @{}; Points = @('3.0'); Data = @('3.0', '4.0'); Risk = @('4.0') }
$v12 = Invoke-CcFinish $chkA @{} @() 'fr' $spl
$script:FluxSpliceOn = $true; $v12b = Invoke-CcFinish $chkA @{} @() 'fr' $spl; $script:FluxSpliceOn = $false
$rl12 = @($v12.Rep | Where-Object { $_.StartsWith("Fin d'écriture") }); $rl12b = @($v12b.Rep | Where-Object { $_.StartsWith("Fin d'écriture") })
$ru12 = @($v12.Rep | Where-Object { $_.StartsWith('Règles      : ') })
Chk 'F13' ($rl12.Count -eq 1 -and $rl12[0] -ceq "Fin d'écriture : à l'index sur 2 piste(s) dont l'index tombe dans des données (3.0, 4.0)." -and $rl12b.Count -eq 1 -and $rl12b[0] -ceq "Fin d'écriture : placée dans un espace vide sur 1 piste(s) (3.0) ; à l'index sur 1 piste(s) dont l'index tombe dans des données (4.0)." -and $ru12.Count -eq 1 -and $ru12[0].Contains("contenu de chaque piste comparé à celui de l'original, autour de l'index compris ; pas de décodage des secteurs.")) "rapport (vraie Write-RestoreReport) : « $(if ($rl12.Count) { $rl12[0] }) » ; etape 5 : « $(if ($rl12b.Count) { $rl12b[0] }) » ; regles : contenu compare a l original"
# Cloture de l etape 4 : toutes les pistes dont l index tombe dans des donnees ont un point : pas de moitie vide ; sans
# comparaison faite (LastCheck sans Cmp) : « Regles » ne la promet pas
$spl2 = @{ Tracks = @{}; Points = @('3.0'); Data = @('3.0'); Risk = @() }
$script:FluxSpliceOn = $true; $v12c = Invoke-CcFinish $chkA @{} @() 'fr' $spl2; $script:FluxSpliceOn = $false
$v12d = Invoke-CcFinish $okChk @{} @() 'fr' $spl
$rl12c = @($v12c.Rep | Where-Object { $_.StartsWith("Fin d'écriture") }); $ru12d = @($v12d.Rep | Where-Object { $_.StartsWith('Règles      : ') })
Chk 'F13b' ($rl12c.Count -eq 1 -and $rl12c[0] -ceq "Fin d'écriture : placée dans un espace vide sur 1 piste(s) (3.0)." -and $ru12d.Count -eq 1 -and $ru12d[0].EndsWith('pas de comparaison secteur par secteur.') -and -not $ru12d[0].Contains("comparé à celui de l'original")) "point sur toutes les pistes a risque : « $(if ($rl12c.Count) { $rl12c[0] }) » ; sans comparaison faite, regles : « …$(if ($ru12d.Count) { $ru12d[0].Substring([math]::Max(0, $ru12d[0].Length - 60)) }) »"
# Cloture de l etape 4 : etape 7 de la barre de restauration (vraie Start-RestoreCompare) d une copie de flux
function Invoke-CcCompare($chk) {
    $script:RsCalls.Clear(); $script:RLog.Clear()
    $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA'; Read = @{ WeakKeys = @{}; Edge = $null }; Preserved = @(); Name = 'essai'; Start = (Get-Date); Steps = @{}; Plan = 'flux'; Report = $fRep; Choice = 'flux'; SpliceWarn = @() }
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
$script:FluxSpliceOn = $true; $v15c = Invoke-CcFinish $chkS @{} @() 'fr' @{ Tracks = @{}; Points = @('3.0'); Data = @('3.0'); Risk = @() }; $script:FluxSpliceOn = $false
Chk 'F15' (-not $v15.Ok -and $v15.D -ceq "Les données de 1 piste(s) (3.0) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien. Le détail est dans le rapport." -and $v15b.D.StartsWith('Essayez une autre disquette') -and $v15c.D.StartsWith('Essayez une autre disquette')) "piste seulement glissee : « $($v15.D) » ; contenu aussi different par (a) : « $($v15b.D) » ; piste ecrite avec un point : « $($v15c.D) »"
$script:Restore = $null; $script:LastCheck = $null

'--- T : textes'
$repT = @{ State = @{}; Content = @{ Why = ''; Done = @{ '0.0' = 0; '0.1' = 0 }; Skip = @{}; Sure = @{ '0.0' = $true }; By = $false } }
$tT = Get-ContentCheckText $repT
$script:Lang = 'en'; $tTe = Get-ContentCheckText $repT; $script:Lang = 'fr'
Chk 'T1' ($tT -ceq "Vérification du contenu : 2 piste(s) comparée(s) au flux que gw tire de l'image, aucune différence. Sur 1 piste(s), une différence déclenche une réécriture ; sur les 1 autre(s) (pistes particulières de l'image), elle est seulement signalée." -and $tTe.EndsWith(' On 1 track(s), a difference triggers a rewrite; on the 1 other(s) (special tracks of the image), it is only reported.')) "D8-e : « $tT » ; « $tTe »"
$newKeys = @("Contrôle de la copie : contenu comparé à l'original sur {0} piste(s), à travers l'index compris : aucune différence.", "Contrôle de la copie : comparaison du contenu à l'original non faite, {0}.",
    "Restauration : piste {0} : contenu identique à l'original ; l'original y était déjà irrégulier ({1}).", 'zones de vitesse décalée', "raccord d'écriture près de l'index", 'hors norme', 'critique', 'original illisible',
    "Contrôle de la copie : raccord du duplicateur compté sur {0} piste(s) ({1}) : leur contenu diffère de l'original, ou leur position n'a pas pu être calée sur l'original.",
    'Contrôle de la copie : relecture sans la tolérance du raccord impossible ({0}) ; mesure gardée pour {1}.', "aucune piste comparable à l'original", 'comparaison du contenu non faite pour cette copie',
    "Fin d'écriture : placée dans un espace vide sur {0} piste(s) ({1}).", "Les données de {0} piste(s) ({1}) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien.")
$script:Lang = 'en'; $untr = @($newKeys | Where-Object { (T $_) -ceq $_ }); $script:Lang = 'fr'
Chk 'T2' ($untr.Count -eq 0) "cles nouvelles traduites en anglais ($($newKeys.Count) echantillons) ; non traduites : $(if ($untr.Count) { $untr -join ' | ' } else { 'aucune' })"

foreach ($p in @($fO, $fC, $fWO, $fWC, $fP, $fP0, $fP1)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$nk = ''; if ($script:Fail) { $nk = ' ; non conformes : ' + (@($script:FailIds) -join ', ') }
"=== bilan logic-controle-copie : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
