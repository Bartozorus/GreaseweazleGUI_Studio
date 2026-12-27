param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3 (etape 12, lot 3, seconde moitie) : controle apres une ecriture faite avec la table par motif. Regle : une piste
# ecrite par le flux prepare, que gw ne verifie pas, est comparee avec succes a l image, ou reecrite depuis l image avec la
# verification de gw, ou elle met le bilan en erreur, quelle que soit la cause.
#  7   relecture de chaque sorte : identique, une cellule deplacee au milieu, glissement a travers l index d une piste dont
#      l ecriture finit hors de l index, non comparable, ecriture finie a l index (gw), faible seulement, saine avec des erreurs
#      comptees ; commandes de la passe 1 (flux ou image) et de la passe 2 (image), passage de Flux a Direct, journal
#  7b  plus de la moitie des pistes non comparables : aucune reecriture, image notee ; reference du controle absente
#  7c  asymetrie loin de l attendu : ni zone ni avertissement, memoire de l ecriture (Rep.AsymMix nul, puis deja rempli)
#  7d  exceptions dans Start-ContentRef, Add-ContentCheck, Set-ContentVerdicts ; reference preparee bonne, puis absente ; piste
#      absente de la relecture
#  7e  arret pendant la relecture, l effacement ou une passe, erreur de gw pendant une passe, piste jamais ecrite par gw, passes
#      epuisees ; 7e2p (12.16) : disquette protegee, refusee des la premiere commande
#  7f  textes : carte des pistes, suivi et ecran de fin de la page « Ecrire », rapport, anglais ; memoire (pistes finalement
#      directes)
#  7g  bilan court (liste des pistes au seuil CheckListMax, leur nombre au-dela), seule raison du verdict (PatOnly) et conseil ;
#      asymetrie attendue retrouvee par une piste reecrite depuis l image
#  7h  (etape 12g) pistes du flux non verifiees : ligne du garde-fou, « reecrivez l image » une fois ; ligne de la verification du
#      contenu, seulement les pistes vraiment comparees ; carte, etat, couleur et legende propres ; une piste differente en plus : un
#      seul conseil, l autre disquette (7h4), et la piste differente jamais comptee parmi les non verifiees (7h5 a 7h7) ;
#      (etape 12u) ce conseil dit une seule fois dans la ligne finale (7h8) ; 7i : forme breve du bilan pour la carte « Qualite » ;
#      7j : nombre de pistes faibles du titre de la carte, sans celles qui sont seulement non comparees
#  11  constat : part du deplacement ecrit retrouvee a la relecture par le lecteur qui ecrit ; table de base
# Harnais : fonctions extraites de logic-table-motif-ecriture et de logic-cible-facteur ; vraies Start-WriteTabWrite,
# Start-ImageWrite, Start-WriteCheck, Start-ContentRef (gw absent : aucun processus ; la conversion est ensuite simulee par un
# faux processus et une copie du flux de reference), Invoke-WriteCheckAnalysis, Invoke-RepNextCmd, Complete-WriteCheck et
# Stop-WriteCheck. La relecture est un vrai fichier SCP a trois tours, compare par le bloc C# de 030 ; seul l etat de lecture de
# chaque piste (sain, faible) est donne par le test. Lecteur qui ecrit A, lecteur cible 0. Aucun gw, aucune fenetre, aucun
# materiel ; donnees fabriquees seulement.
# Non couvert : vraie relecture d une disquette, tableau de l onglet Qualite (Show-WriteCheckTable bouchonnee).
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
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
    # Fonctions nommees d un fichier, ecrites telles quelles dans un fichier de travail a charger ; absente : erreur ; definie
    # deux fois (bouchon plus loin dans le fichier) : la premiere
    $all = @((Get-Ast $file).FindAll({ param($x) $x -is $tFnA }, $false))
    $txt = @(foreach ($n in $names) {
        $f = @($all | Where-Object { $_.Name -ceq $n })
        if ($f.Count -lt 1) { throw "fonction $n introuvable dans $file" }
        $f[0].Extent.Text
    })
    $p = Join-Path $here "gen-$tag.ps1"
    [System.IO.File]::WriteAllText($p, (($txt -join "`r`n`r`n") + "`r`n"), $utf8b)
    return $p
}
$fFk = Join-Path $PSScriptRoot 'logic-cible-facteur.ps1'; $fTm = Join-Path $PSScriptRoot 'logic-table-motif-ecriture.ps1'
. (Export-TmFunctions $fFk @('Get-FkMod', 'Write-FkGen', 'New-FkGen', 'Set-FkStubs', 'New-FkCurve', 'Reset-FkState', 'Set-FkBrand') 'harnais')
. (Export-TmFunctions (Join-Path $PSScriptRoot 'logic-controle-contenu.ps1') @('Set-CcBE32', 'New-CcIpf', 'New-CcTrk') 'ipf')
$fkCtl = @()
foreach ($s in (Get-Ast $fFk).EndBlock.Statements) {
    if ($s -is $tAsgA -and $s.Left.Extent.Text -ceq '$fkCtl') { $fkCtl = @($s.Right.FindAll({ param($x) $x -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) | ForEach-Object { [string]$_.Value }) }
}
foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Wt 'src\modules') -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$cs = @((Get-Ast (Join-Path $Wt 'src\modules\030-csharp.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$gcs = Join-Path $here 'gen-scp.ps1'; [System.IO.File]::WriteAllText($gcs, $cs[0].Extent.Text, $utf8b); . $gcs

$script:FkTrace = New-Object System.Collections.Generic.List[string]
$script:FkLog = New-Object System.Collections.Generic.List[string]
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel; $status = New-Object System.Windows.Forms.StatusStrip
$g = New-FkGen $Wt 'tc'
$script:AppDir = $here
. $g.State
. $g.Fn
Set-FkStubs
. (Export-TmFunctions (Get-FkMod $Wt '170') @('New-WriteCheck') 'controle')
function Invoke-NextChainStep { }
function Start-WriteWarmup([string]$tspec, [bool]$noWarm) { $script:TmWarm = $tspec }
foreach ($n in 'Set-QualityPending', 'Set-QualityRunText', 'Enter-CheckTab', 'Show-WriteCheckTable', 'Set-QualityStale', 'Set-QualityCheckState', 'Exit-CheckTab', 'Stop-WriteWarmup', 'Set-SeqEnd') { Set-Item "function:$n" { } }
. (Export-TmFunctions $fTm @('New-TmProc', 'Start-PatternConvert', 'Get-TmPatternFiles', 'Get-TmStep', 'Set-TmCurves', 'Set-TmCaseSettings', 'New-TmStaleTable', 'New-TmTable', 'Set-TmModeSettings', 'ConvertTo-TmText', 'Format-TmList',
                              'Format-TmValue', 'Invoke-TmCase', 'New-TmFlux', 'New-TmRefFile', 'New-TmIpfOf', 'Clear-TmFiles', 'Get-TmLog') 'modele')
$script:Lang = 'fr'; $script:UiReady = $false; $script:ScpStatsOk = $true
. $g.U500
. $g.U510
. $g.U520
. $g.U540
. $g.Def
$tabW.Font = $form.Font
Set-WriteTabLayout
Invoke-FkDefaults
$script:UiReady = $true
$script:TempDir = Join-Path $here 'temp'; $script:GwExe = Join-Path $here 'aucun-gw'
$img = Join-Path $here 'img'; $imAdf = Join-Path $img 'aucune.adf'
foreach ($d in $img, $script:TempDir) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force }; [void](New-Item -ItemType Directory -Path $d -Force) }

# --- Pistes fabriquees : suite tiree par un generateur lineaire (jamais periodique : la comparaison a travers l index cherche
# des suites uniques), blanc de 2 cellules entre les cellules $b0 et $b1 (blanc a cheval sur l index : $b0 > $b1)
$bS = 101344; $cel = 2e8 / $bS; $tc = $cel / 25
function New-TcK([int]$bits, [long]$seed, [int]$b0, [int]$b1) {
    $l = New-Object System.Collections.Generic.List[int]; $p = 0; $g = $seed
    while ($bits - $p -gt 8) {
        $gap = if ($b0 -lt $b1) { $p -ge $b0 -and $p -lt $b1 } else { $p -ge $b0 -or $p -lt $b1 }
        if ($gap) { $v = 2 } else { $g = ($g * 1103515245 + 12345) % 2147483648; $v = 2 + [int][math]::Floor(3 * $g / 2147483648) }
        $l.Add($v); $p += $v
    }
    $r = $bits - $p; if ($r % 2) { $l.Add(3); $r -= 3 }; while ($r -gt 0) { $l.Add(2); $r -= 2 }
    return , $l.ToArray()
}
$kI = New-TcK $bS 1 ($bS - 1200) 1200          # blanc a l index
$kO = New-TcK $bS 7 15700 19900                # blanc ailleurs, donnees a l index : l ecriture finit hors de l index
$kM = [int[]]$kI.Clone(); $i = 15000; while (-not ($kM[$i] -eq 2 -and $kM[$i + 1] -eq 4)) { $i++ }; $kM[$i] = 3; $kM[$i + 1] = 3   # une transition deplacee d une cellule
$kX = [int[]]$kO.Clone(); $i = $kX.Length - 60; while ($kX[$i] -ne 2) { $i++ }; $kX[$i] = 3                       # une cellule de plus pres de l index : la suite glisse
$fI = New-TmFlux $kI $bS; $fO = New-TmFlux $kO $bS; $fM = New-TmFlux $kM $bS; $fX = New-TmFlux $kX $bS
$wO = [long](17800 * $tc)
function New-TcRead([string]$path, $trk) {
    # Relecture : 'c.h' -> flux (New-TmFlux), trois tours identiques ; piste absente : pas dans le fichier
    $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms); $at = New-Object uint32[] 168
    $bw.Write([byte[]]@(83, 67, 80, 0, 128, 3, 0, 167, 1, 0, 0, 0, 0, 0, 0, 0)); $bw.Write((New-Object byte[] 672))
    foreach ($k in @($trk.Keys)) {
        $p = @([string]$k -split '\.'); $tn = 2 * [int]$p[0] + [int]$p[1]; $f = $trk[$k]; $at[$tn] = [uint32]$ms.Position
        $bw.Write([byte[]]@(84, 82, 75, $tn)); for ($r = 0; $r -lt 3; $r++) { $bw.Write([uint32]$f.D1); $bw.Write([uint32]$f.N); $bw.Write([uint32](40 + 2 * $f.N * $r)) }
        for ($r = 0; $r -lt 3; $r++) { $bw.Write([byte[]]$f.B1) }
    }
    [void]$ms.Seek(16, 'Begin'); foreach ($v in $at) { $bw.Write($v) }
    $bw.Flush(); [System.IO.File]::WriteAllBytes($path, $ms.ToArray()); $bw.Dispose()
}

# --- Etat de lecture de chaque piste, donne par le test : $script:TcState ('saine' sans entree)
$script:TcState = @{}; $script:TmZones = $false
function Read-ScpFile([string]$path, [switch]$NoIndexZone, $JoinRef = $null) {
    $o = @{}; $t = Get-ScpRevTable ([System.IO.File]::ReadAllBytes($path)); if ($null -eq $t) { return $o }
    foreach ($tn in @($t.Tracks.Keys)) { $k = "$([math]::Floor($tn / 2)).$($tn % 2)"; $o[[int]$tn] = $(if ($script:TcState[$k]) { [string]$script:TcState[$k] } else { 'saine' }) }
    return $o
}
function Get-TrackMetrics($st) {
    $r3 = [double]::NaN; $r4 = [double]::NaN; if ($script:TmZones) { $r3 = 1.5; $r4 = 2.0 }
    $m = @{ Bad = $false; Missing = $false; J = 0.0; R3 = $r3; R4 = $r4; Ooc = 0.0; Dr = 0.0; Cell = $cel; Stab = 0.0; Asym = 0.0; Score = 10; Level = 0; Weak = $false; Unjudged = $false; CopyDefect = $false
            ZoneOoc = 0; StructOoc = 0; StructOver = 0; ZoneFarNs = 0; StabFallback = $false }
    if (@($st).Count -eq 0) { $m.Bad = $true; $m.Level = 2; return $m }
    switch ([string]$st) { 'faible' { $m.Level = 1; $m.Ooc = 3.0 } 'erreur' { $m.Ooc = 0.5 } 'nc' { $m.Cell = [double]::NaN } }
    return $m
}

# --- Deroulement d une ecriture et de son controle
$script:TcProc = 0; $script:TcRefDel = $false
function Start-TcWrite($sc, $flux, [string]$ref, [string]$mode = 'valable', $splice = @{}) {
    # Ecriture demandee, faite par gw (simule), puis relecture lancee. $flux : 'c.h' -> flux relu ; $splice : pistes dont gw dit
    # une autre fin que « Write all »
    Clear-TmFiles; $script:ContentOff = $null; $script:LastCheck = $null; $script:TcFlux = $flux
    $script:TmSrc = @{ Src = $ref; Code = 0 }
    [void](Invoke-TmCase $sc $mode -WriteOnly)
    Repair-TcContent
    foreach ($k in @($flux.Keys)) { $script:Rep.Written[$k] = $true; if ($null -ne $script:WriteSplice) { $script:WriteSplice[$k] = $(if ($splice[$k]) { [string]$splice[$k] } else { 'Write all' }) } }
    $script:Rep.Written['0.0'] = $true
    if ($script:TcRefDel -and $script:Rep.Pat) { Remove-Item -LiteralPath $script:Rep.Pat.Ref -Force }
    $script:FkLog.Clear()
    Start-WriteCheck
    Repair-TcContent
}
function Repair-TcContent {
    # gw convert du controle (vraie Start-ContentRef : lancement refuse, gw absent) remplace par un faux processus termine
    $c = $script:Rep.Content; if (-not $c -or -not $c.Path -or $c.Proc) { return }
    [System.IO.File]::WriteAllBytes($c.Path, [System.IO.File]::ReadAllBytes([string]$script:TmSrc.Src)); $c.Proc = New-TmProc $script:TcProc $false; $c.Why = ''
}
function Invoke-TcPass([int]$stopAfter = 999) {
    # Commandes en attente, l une apres l autre (vraie Invoke-RepNextCmd), gw simule : pistes ecrites, ligne « Write all » du
    # fichier de flux, fichier relu. Rend les commandes, sans les effacements repetes. $stopAfter : etapes, des effacements a la
    # suite n en faisant qu une (12.15 rc3 : effacement renforce, 16 commandes)
    $o = @(); $n = 0
    $er = $false
    while ($script:Rep -and $script:Rep.Pending.Count -gt 0 -and ($n -lt $stopAfter -or ($er -and [string]$script:Rep.Pending.Peek()[0] -ceq 'erase'))) {
        $was = $er; $er = ([string]$script:Rep.Pending.Peek()[0] -ceq 'erase'); $script:FkTrace.Clear(); Invoke-RepNextCmd; if (-not ($er -and $was)) { $n++ }
        $c = [string]$script:FkTrace[0]; $c = $c.Substring(3); $o += (ConvertTo-TmText $c)
        $ts = [regex]::Match($c, '--tracks=(\S+)').Groups[1].Value
        $f = [regex]::Match($c, '"([^"]*)"$').Groups[1].Value
        $sel = Get-TSpecSelection $ts; $hs = @($sel.Heads); if ($hs.Count -eq 0) { $hs = 0, 1 }
        $ks = @(@($script:TcFlux.Keys) + @('0.0') | Where-Object { $p = $_ -split '\.'; $hs -contains [int]$p[1] -and $sel.Cyls.ContainsKey([int]$p[0]) })
        if ($c.StartsWith('write ')) { $script:WriteTracks = @{}; foreach ($k in $ks) { $script:WriteTracks[$k] = $true; if ($f -like '*motif-ecrit*') { $script:WriteSplice[$k] = 'Write all' } } }
        elseif ($c.StartsWith('erase ')) { if ($script:EraseLog) { foreach ($k in $ks) { $script:EraseLog.Erased[$k] = $true } } }
        elseif ($c.StartsWith('read ')) { $r = @{}; foreach ($k in $ks) { if ($script:TcFlux[$k]) { $r[$k] = $script:TcFlux[$k] } }; New-TcRead $f $r }
    }
    return , [string[]]$o
}
function Get-TcCmds { return , [string[]]@($script:Rep.Pending.ToArray() | ForEach-Object { ConvertTo-TmText (@($_) -join ' ') } | Where-Object { -not $_.StartsWith('read ') }) }
function Get-TcKeys($h) { return (@(@($h.Keys) | Sort-Object { [int](Get-TrackKeyOrder $_) }) -join ',') }
function Get-TcContent([string]$k) { $s = $null; if ($script:Rep) { $s = $script:Rep.State[$k] }; if (-not $s) { return '?' }; return [string]$s.Content }
function Get-TcM14([string]$list, [int]$n) { return @($script:FkLog | Where-Object { "$_".Contains("$n piste(s) écrites par le flux préparé non vérifiées : $list. Réécrivez l'image.") }).Count }
function Err($e) { return "erreur : $($e.Exception.Message) ligne $($e.InvocationInfo.ScriptLineNumber) $($e.InvocationInfo.PositionMessage)" }

# Petite image : 0.0 directe ; 1.0 a 9.0 et 1.1 a table (3.0 et 8.0 : fin d ecriture hors de l index)
$offK = @('3.0', '8.0'); $smK = @('1.0', '2.0', '3.0', '4.0', '5.0', '6.0', '7.0', '8.0', '9.0', '1.1')
$tI = @((New-CcTrk 0 0 2 $bS)); $rf = @{ '0.0' = @{ F = $fI; W = 0 } }
foreach ($k in $smK) { $p = $k -split '\.'; if ($offK -contains $k) { $tI += (New-CcTrk ([int]$p[0]) ([int]$p[1]) 2 $bS 11 20000); $rf[$k] = @{ F = $fO; W = $wO } } else { $tI += (New-CcTrk ([int]$p[0]) ([int]$p[1]) 2 $bS); $rf[$k] = @{ F = $fI; W = 0 } } }
$imP = New-TmIpfOf 'petite.ipf' $tI; $rfP = New-TmRefFile 'petite-ref.scp' $rf; $scP = @{ Img = $imP; Tgt = $true; Mes = $true }
function New-TcGood { $o = @{ '0.0' = $fI }; foreach ($k in $smK) { $o[$k] = $(if ($offK -contains $k) { $fO } else { $fI }) }; return $o }
# Image de 26 pistes a table (1 a 13, deux tetes), pour le garde-fou
$t = @(); $rf = @{}; $grK = @(); foreach ($c in 1..13) { foreach ($h in 0, 1) { $t += (New-CcTrk $c $h 2 $bS); $rf["$c.$h"] = @{ F = $fI; W = 0 }; $grK += "$c.$h" } }
$imBig = New-TmIpfOf 'grande.ipf' $t; $rfG = New-TmRefFile 'grande-ref.scp' $rf; $scG = @{ Img = $imBig; Tgt = $true; Mes = $true }
$flG = @{}; foreach ($k in $grK) { $flG[$k] = $fI }
$grL = Format-TrackList $(Sort-TrackKeys $grK)

# =====================================================================================================================
'--- 7b2 : effacement avant les reecritures par le flux prepare (12.15 rc3, reglage hardErase)'
try {
    # 40 pistes a table : 17 faibles restent sous la moitie (garde-fou)
    $r = @(); $t = @(); $rf = @{}; $k7 = @(); $f7 = @{}; foreach ($c in 1..20) { foreach ($h in 0, 1) { $t += (New-CcTrk $c $h 2 $bS); $rf["$c.$h"] = @{ F = $fI; W = 0 }; $k7 += "$c.$h"; $f7["$c.$h"] = $fI } }
    $im7 = New-TmIpfOf 'quarante.ipf' $t; $rf7 = New-TmRefFile 'quarante-ref.scp' $rf
    foreach ($n in 1, 16, 17) {
        $script:TcState = @{}; foreach ($k in $k7[0..($n - 1)]) { $script:TcState[$k] = 'faible' }
        Start-TcWrite @{ Img = $im7; Tgt = $true; Mes = $true } $f7 $rf7; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
        $o = @(); $s = 0; $h = 0; $nw = 0; foreach ($c in (Get-TcCmds)) { if ($c.StartsWith('erase ')) { if ($c.Contains('--hfreq')) { $h++ } else { if ($h) { $o += 'ordre' }; $s++ } } elseif ($c.StartsWith('write ')) { $o += "$s/$h"; $s = 0; $h = 0; if ($c.Contains('motif-ecrit.scp')) { $nw++ } } }
        $u = @($o | Select-Object -Unique) -join ','; $w = $(if ($n -le 16) { '8/8' } else { '0/1' })
        if (@($rp.Weak).Count -ne $n -or $nw -ne $o.Count -or $nw -lt 1 -or $u -cne $w) { $r += "$n piste(s) : $u, $nw ecriture(s) du flux sur $($o.Count)" }
    }
    Chk '7b2' ($r.Count -eq 0) "pistes faibles reecrites par le flux prepare : 1 et 16, 8 effacements simples puis 8 haute frequence ; 17, un haute frequence ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { Chk '7b2' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- 7 : relecture de chaque sorte, passes 1 et 2'
try {
    $script:TcState = @{ '4.0' = 'nc'; '6.0' = 'faible'; '7.0' = 'erreur' }
    $fl = New-TcGood; $fl['2.0'] = $fM; $fl['3.0'] = $fX
    Start-TcWrite $scP $fl $rfP 'valable' @{ '5.0' = 'Terminate at index' }
    $rp = $script:Rep; $hp0 = [string]$rp.HeadPrecomp[0]; $fxAll = Get-TcKeys $rp.Pat.Flux
    $cr = Invoke-TcPass
    Invoke-WriteCheckAnalysis
    $st = ($smK | ForEach-Object { "$_=$(Get-TcContent $_)" }) -join ' '
    Chk '7a' ($fxAll -ceq '1.0,1.1,2.0,3.0,4.0,5.0,6.0,7.0,8.0,9.0' -and $st -ceq '1.0= 2.0=diff 3.0=diff 4.0=nocmp 5.0=nocmp 6.0= 7.0= 8.0= 9.0= 1.1=' -and (@($rp.Pat.NoCmp.Keys | Sort-Object) -join ',') -ceq '4.0,5.0' -and [int]$rp.State['4.0'].Level -ge 2) "contenu : $st"
    $c1 = Get-TcCmds; $nr = "--retries=$([int]$numWRetries.Value)"
    $w1 = @($c1 | Where-Object { $_.StartsWith('write ') }); $e1 = @($c1 | Where-Object { $_.StartsWith('erase ') })
    $okD = ($w1.Count -eq 2 -and $w1[0].Contains(" --precomp $hp0 --tracks=c=2-5:h=0 `"<img>\petite.ipf`"") -and $w1[0].Contains($nr) -and -not $w1[0].Contains('--no-verify'))
    $okF = ($w1.Count -eq 2 -and $w1[1].Contains(' --tracks=c=6-7:h=0 "<tmp>\motif-ecrit.scp"') -and -not $w1[1].Contains('--precomp') -and $w1[1].Contains($nr))
    $eq1 = (@($e1 | Select-Object -Unique).Count -eq 2 -and @($e1[0..7] | Where-Object { $_.EndsWith(' --tracks=c=2-7:h=0') -and -not $_.Contains('--hfreq') }).Count -eq 8 -and @($e1[8..15] | Where-Object { $_.EndsWith(' --hfreq --tracks=c=2-7:h=0') }).Count -eq 8)
    Chk '7b0' ($okD -and $okF -and $e1.Count -eq 16 -and $eq1 -and (@($c1[0..15]) -join '|') -ceq ($e1 -join '|')) "passe 1 : effacement renforce de toutes (8 simples puis 8 haute frequence, 12.15 rc3), puis l image avec --precomp pour les pistes differentes ou non comparables, le flux pour la faible et celle aux erreurs : $($c1 -join ' | ')"
    Chk '7b1' ((Get-TcKeys $rp.Pat.Ok) -ceq '1.0,1.1,8.0,9.0' -and @($script:FkLog | Where-Object { "$_" -ceq "Table par motif : 4 piste(s) au contenu différent ou non comparable, réécrites directement depuis l'image avec la vérification de gw : 2.0, 3.0, 4.0, 5.0" }).Count -eq 1) "pistes verifiees apres le lancement : $(Get-TcKeys $rp.Pat.Ok) (celles de la passe retirees) ; ligne au journal"
    # Passe 1 : gw reussit partout, sauf la piste 2.0 que gw dit n avoir pas ecrite ; 6.0 reste faible, 7.0 devient non comparable
    $script:TcFlux = New-TcGood; $script:TcState = @{ '6.0' = 'faible'; '7.0' = 'nc' }
    [void](Invoke-TcPass 2); $mid = Get-TcKeys $rp.Pat.Direct; $script:WriteTracks.Remove('2.0'); $x = Invoke-TcPass
    $dr = Get-TcKeys $rp.Pat.Direct
    Chk '7c0' ($mid -ceq '' -and $dr -ceq '3.0,4.0,5.0' -and $rp.Pat.Flux.ContainsKey('2.0') -and -not $rp.Pat.Flux.ContainsKey('3.0') -and -not $rp.Content.Guard.ContainsKey('3.0')) "de Flux a Direct seulement une fois la commande directe finie, et pour les pistes que gw a ecrites : avant $mid, apres $dr"
    Invoke-WriteCheckAnalysis
    $c2 = Get-TcCmds; $w2 = @($c2 | Where-Object { $_.StartsWith('write ') })
    Chk '7c1' ((Get-TcContent '2.0') -ceq 'nocmp' -and (Get-TcContent '7.0') -ceq 'nocmp' -and (Get-TcContent '6.0') -ceq '' -and [int]$rp.Round -eq 2 -and $w2.Count -eq 1 -and $w2[0].Contains(" --precomp $hp0 --tracks=c=2,6,7:h=0 `"<img>\petite.ipf`"")) "passe 2 : tout depuis l image : $($c2 -join ' | ')"
    Chk '7c2' ($rp.Pat.Flux.ContainsKey('2.0') -and (Get-TcKeys $rp.Pat.Ok) -ceq '1.0,1.1,8.0,9.0') "2.0, relue identique mais que gw n a pas dit avoir reecrite : non verifiee, de nouveau reecrite ; 6.0 de nouveau en attente"
    $script:TcState = @{}; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
    Chk '7d0' ($null -eq $script:Rep -and $lc -and [int]$lc.Level -eq 0 -and $lc.Ok -and (Get-TcKeys $rp.Pat.Direct) -ceq '2.0,3.0,4.0,5.0,6.0,7.0' -and (Get-TcKeys $rp.Pat.Flux) -ceq '1.0,1.1,8.0,9.0' -and @(Get-TmPatternFiles).Count -eq 0) "fin : niveau $($lc.Level), « $($lc.Text) »"
} catch { Chk '7' $false (Err $_) }
try {
    # Toutes les pistes identiques ; puis seulement faible : reecrite par le flux, relue saine
    $script:TcState = @{}; Start-TcWrite $scP (New-TcGood) $rfP; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $a = $script:LastCheck
    $script:TcState = @{ '6.0' = 'faible' }; Start-TcWrite $scP (New-TcGood) $rfP; $rp2 = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $b0 = $script:Rep
    $script:TcState = @{}; $c = Invoke-TcPass; Invoke-WriteCheckAnalysis; $b = $script:LastCheck
    Chk '7e0' ($a -and [int]$a.Level -eq 0 -and $rp.Pat.Ok.Count -eq 10 -and $b0 -and $b -and [int]$b.Level -eq 0 -and $rp2.Pat.Direct.Count -eq 0 -and $rp2.Pat.Ok.Count -eq 10 -and @($c | Where-Object { $_.StartsWith('write ') -and $_.Contains('motif-ecrit') }).Count -eq 1) "tout identique : niveau $($a.Level) ; piste faible reecrite par le flux et relue saine : niveau $($b.Level), « $($b.Text) »"
    # La meme, dont la reecriture n a pas la ligne « Write all » : plus verifiee
    $script:TcState = @{ '6.0' = 'faible' }; Start-TcWrite $scP (New-TcGood) $rfP; $rp3 = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $script:TcState = @{}
    [void](Invoke-TcPass 2); $script:WriteSplice.Remove('6.0'); [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
    Chk '7e1' ((Get-TcContent '6.0') -ceq 'nocmp' -and [int]$rp3.Round -eq 2 -and @(Get-TcCmds | Where-Object { $_ -match '--precomp \S+ --tracks=c=6:h=0 "<img>' }).Count -eq 1) "reecriture par le flux sans la ligne de gw : la ligne de la premiere ecriture ne compte plus ; contenu « $(Get-TcContent '6.0') », puis image"
} catch { Chk '7e0' $false (Err $_) }

'--- 7b : garde-fou et reference du controle'
try {
    $script:TcState = @{}; $i = 0; foreach ($k in $grK) { if ($i -lt 16) { $script:TcState[$k] = 'nc' }; $i++ }
    Start-TcWrite $scG $flG $rfG; $rp = $script:Rep; $nFx = $rp.Pat.Flux.Count; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
    $off = [bool]($script:ContentOff -and $script:ContentOff.ContainsKey($imBig.ToLower()))
    Chk '7b2' ($nFx -eq 26 -and $null -eq $script:Rep -and $rp.Safety -and $rp.Pending.Count -eq 0 -and $lc -and [int]$lc.Level -eq 3 -and $off -and $lc.Text.Contains('non comparable') -and $lc.Text.Contains('16 piste(s) écrites par le flux préparé non vérifiées') -and @(Get-TmLog 'Plus de la moitié').Count -eq 1) "16 pistes non comparables sur 26 : aucune commande, niveau $($lc.Level), image notee : $off ; « $($lc.Text) »"
    # L image est ensuite ecrite sans la table, jusqu a la fin de la seance
    $script:TmSrc = @{ Src = $rfG; Code = 0 }; [void](Invoke-TmCase $scG 'valable' -WriteOnly); $l = @(Get-TmLog 'Table par motif non employée')
    Chk '7b3' ($off -and -not $script:Rep.Pat -and $l.Count -eq 1 -and $l[0].Contains('comparaison du contenu en défaut sur cette image pendant cette séance.')) "ecriture suivante de la meme image : sans la table, « $($l -join ' ') »"
    # Reference du controle : code de sortie 1
    $script:TcState = @{}; $script:TcProc = 1; Start-TcWrite $scG $flG $rfG; $script:TcProc = 0; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
    Chk '7b4' ($rp.Pat.Ok.Count -eq 26 -and $lc -and [int]$lc.Level -eq 0 -and @(Get-TmLog 'Table par motif : flux de référence du contrôle').Count -eq 1) "reference du controle en defaut : pistes du flux comparees a la reference preparee avant l ecriture ($($rp.Pat.Ok.Count) verifiees), niveau $($lc.Level) ; $(@(Get-TmLog 'Table par motif') -join ' | ')"
} catch { Chk '7b2' $false (Err $_) }
$script:TcProc = 0

'--- 7c : asymetrie, memoire'
try {
    # Image entiere : zones trouvees reglage decoche, aucune avec la table ; Rep.AsymMix nul avant elle, puis deja rempli (piste longue).
    # Cylindres 72 a 79 directs : dose d essai de 385 ns, intervalle le plus court sous la borne
    $r = @(); $t = @(); $rf = @{}; $flW = @{}
    foreach ($c in 0..79) { foreach ($h in 0, 1) { $t += (New-CcTrk $c $h 2 $bS); $rf["$c.$h"] = @{ F = $fI; W = 0 }; $flW["$c.$h"] = $fI } }
    $imW = New-TmIpfOf 'entiere.ipf' $t; $rfW = New-TmRefFile 'entiere-ref.scp' $rf
    $t2 = @($t); $t2[40] = New-CcTrk 20 0 2 106344; $imL = New-TmIpfOf 'entiere-longue.ipf' $t2
    $script:TmZones = $true; $script:TcState = @{}
    Start-TcWrite @{ Img = $imW; Tgt = $true; Mes = $true; Zones = $true } $flW $rfW 'decoche'; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $nz0 = @(@($rp.Zones) | Where-Object { $_ }).Count
    foreach ($im in $imW, $imL) {
        Start-TcWrite @{ Img = $im; Tgt = $true; Mes = $true; Zones = $true } $flW $rfW; $rp = $script:Rep; $mm = $script:TargetWritePending
        $fxN = $rp.Pat.Flux.Count; $mx = [bool]$rp.AsymMix; $kl = "$($mm.H['0'].KLearn)/$($mm.Pat.KL['0'])"
        [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
        $why = [string](Get-TargetWriteKLearnWhy $mm '0'); $lg = $script:FkLog -join "`n"
        $r += "$fxN/$mx/$(@(@($rp.Zones) | Where-Object { $_ }).Count)/$($null -eq $script:Rep)/$([int]$lc.Level)/$kl/$($why.Contains('table par motif'))/$(@($script:FkLog | Where-Object { "$_".Contains('faite avec la table par motif et gardée en mémoire') }).Count)/$($lg.Contains('n''a pas été mesuré'))/$($lc.Text.Contains('asymétrie éloignée'))"
    }
    Chk '7c3' ($nz0 -gt 0 -and $r[0] -ceq '142/True/0/True/0/False/True/True/1/False/False' -and $r[1] -ceq '141/True/0/True/0/False/True/True/1/False/False') "asymetrie loin de l attendu : $nz0 zone(s) reglage decoche ; avec la table (pistes, AsymMix rempli, zones, fin, niveau, KLearn/KL, raison M10, ligne M16, facteur non mesure, avertissement) : $($r -join ' ; ')"
} catch { Chk '7c3' $false (Err $_) }
$script:TmZones = $false

'--- 7d : exceptions'
$fSc = ${function:Start-ContentRef}; $fGr = ${function:Get-ContentRef}; $fSv = ${function:Set-ContentVerdicts}; $r = @(); $script:TcState = @{}
$m14G = { param($lc) $lc -and $lc.Text.Contains(" ; 26 piste(s) écrites par le flux préparé non vérifiées : $grL") -and [regex]::Matches($lc.Text, "(?i)réécrivez l'image").Count -eq 1 }
foreach ($w in 'Start-ContentRef', 'Add-ContentCheck', 'Set-ContentVerdicts') {
    foreach ($bad in $false, $true) {
        $id = "$w, reference $(if ($bad) { 'absente' } else { 'bonne' })"
        try {
            $script:TcRefDel = $bad; $script:TcOnce = $true
            switch ($w) {
                'Start-ContentRef' { function Start-ContentRef($rep) { throw 'panne d essai' } }
                'Add-ContentCheck' { function Get-ContentRef($rep) { if ($script:TcOnce) { $script:TcOnce = $false; throw 'panne d essai' }; return (. $fGr $rep) } }
                'Set-ContentVerdicts' { function Set-ContentVerdicts($rep, $expected) { throw 'panne d essai' } }
            }
            Start-TcWrite $scG $flG $rfG; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
            $nc = @($grK | Where-Object { [string]$rp.State[$_].Content -ceq 'nocmp' }).Count
            if (-not $bad -and $w -cne 'Set-ContentVerdicts') { $ok = ($rp.Pat.Ok.Count -eq 26 -and $lc -and [int]$lc.Level -eq 0 -and $nc -eq 0) }
            else { $ok = ($rp.Pat.Ok.Count -eq 0 -and $rp.Safety -and $lc -and [int]$lc.Level -eq 3 -and $nc -eq 26 -and [bool](& $m14G $lc) -and $script:ContentOff -and $script:ContentOff.ContainsKey($imBig.ToLower())) }
            if (-not $ok) { $r += "$id : $($rp.Pat.Ok.Count) verifiees, $nc non comparees, garde-fou $($rp.Safety), niveau $($lc.Level)" }
            # Ligne de fin de la verification du contenu : defaut au premier controle, toutes les pistes du flux nommees
            $lv = @(Get-TmLog 'Vérification du contenu'); $okL = $(if ($nc -eq 0) { @($lv | Where-Object { $_.Contains('non vérifiées') -or $_.Contains('interrompue') }).Count -eq 0 } else { $lv.Count -eq 1 -and $lv[0].StartsWith("Vérification du contenu : comparaison à l'image non aboutie au premier contrôle, ") -and $lv[0].EndsWith(". Pistes du flux préparé encore non vérifiées : $grL.") })
            if (-not $okL -and $rp.Content) { $r += "$id : « $($lv -join ' | ') »" }
        } catch { $r += "$id : $(Err $_)" }
        Set-Item function:Start-ContentRef $fSc; Set-Item function:Get-ContentRef $fGr; Set-Item function:Set-ContentVerdicts $fSv
    }
}
$script:TcRefDel = $false
Chk '7d1' ($r.Count -eq 0) "panne de Start-ContentRef ou de Add-ContentCheck, reference preparee bonne : comparaison refaite, saine ; sinon 26 pistes non comparees, garde-fou, niveau 3, pistes nommees ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
try {
    # Piste absente de la relecture (et une exception a la passe 1 : aucune piste de la passe tenue pour verifiee)
    $fl = New-TcGood; $fl['1.1'] = $null; $script:TcState = @{ '6.0' = 'faible' }
    Start-TcWrite $scP $fl $rfP; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $c = Get-TcCmds
    $okA = ($rp.State['1.1'].Missing -and $rp.Pat.NoCmp.ContainsKey('1.1') -and @($c | Where-Object { $_ -match '^write .*--precomp \S+ --tracks=c=1:h=1 "<img>' }).Count -eq 1 -and @($c | Where-Object { $_ -match '^write .*--tracks=c=6:h=0 "<tmp>\\motif-ecrit' }).Count -eq 1)
    $script:TcFlux = New-TcGood; [void](Invoke-TcPass); $script:TcState = @{}
    function Compare-ContentRefs { throw 'panne d essai' }
    Invoke-WriteCheckAnalysis
    $okB = ([int]$rp.Round -eq 2 -and (Get-TcContent '6.0') -ceq 'nocmp' -and $rp.Pat.Direct.ContainsKey('1.1') -and @(Get-TcCmds | Where-Object { $_ -match '--precomp \S+ --tracks=c=6:h=0 "<img>' }).Count -eq 1)
    # Ligne de fin : passe nommee, puis seules les pistes encore en attente (6.0 avant sa reecriture depuis l image, aucune apres)
    $w2 = "Vérification du contenu : comparaison à l'image interrompue à la passe de réécriture 1, panne d essai. Pistes du flux préparé encore non vérifiées : "
    $t1 = Get-ContentCheckText $rp; $script:Lang = 'en'; $t1e = Get-ContentCheckText $rp; $script:Lang = 'fr'; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lv = @(Get-TmLog 'Vérification du contenu')
    $rp.Content.WhyPass = 0; $script:Lang = 'en'; $t0e = Get-ContentCheckText $rp; $script:Lang = 'fr'
    Chk '7d3' ($t1 -ceq "$($w2)6.0." -and $null -eq $script:Rep -and $lv.Count -eq 1 -and $lv[0] -ceq "$($w2)aucune." -and [int]$script:LastCheck.Level -eq 0 -and $t1e -ceq 'Content verification: comparison with the image stopped at rewrite pass 1, panne d essai. Prepared flux tracks still not verified: 6.0.' -and
        $t0e -ceq 'Content verification: comparison with the image not completed at the first check, panne d essai. Prepared flux tracks still not verified: none.') "comparaison en defaut a la passe 1 : « $t1 », puis au journal « $($lv -join ' | ') » ; anglais"
    Chk '7d2' ($okA -and $okB) "piste absente de la relecture : reecrite depuis l image ; exception a la passe 1 : 6.0 non comparee ($(Get-TcContent '6.0')), reecrite depuis l image a la passe 2"
} catch { Chk '7d2' $false (Err $_) }
. (Export-TmFunctions (Get-FkMod $Wt '170') @('Compare-ContentRefs') 'compare')
try {
    # Fichier du flux prepare disparu avant la passe 1 : la piste faible, verifiee, est reecrite depuis l image
    $script:TcState = @{ '6.0' = 'faible' }; Start-TcWrite $scP (New-TcGood) $rfP; $rp = $script:Rep; [void](Invoke-TcPass)
    $rp.Pat.Hold.Dispose(); Remove-Item -LiteralPath $rp.Pat.File -Force; Invoke-WriteCheckAnalysis; $c = Get-TcCmds; $c = @($c | Where-Object { $_.StartsWith('write ') })
    $script:TcState = @{}; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
    Chk '7d4' ($c.Count -eq 1 -and $c[0] -match '--precomp \S+ --tracks=c=6:h=0 "<img>\\petite\.ipf"$' -and (Get-TcKeys $rp.Pat.Direct) -ceq '6.0' -and $lc -and [int]$lc.Level -eq 0) "fichier du flux prepare absent a la passe 1 : reecriture depuis l image, « $($c -join ' | ') », niveau $($lc.Level)"
} catch { Chk '7d4' $false (Err $_) }
try {
    # Etape 12i : pistes faibles reecrites depuis le flux a la passe 1 (rien a dire), encore faibles : reecrites depuis l image a
    # la passe 2, nommees une fois au journal ; bilan « N sur M ». Meme ligne quand le fichier a disparu avant la passe 1
    $m0 = "Table par motif : {0} piste(s) réécrites directement depuis l'image, sans la table : {1}"; $script:FkLog.Clear()
    $script:TcState = @{ '6.0' = 'faible'; '3.0' = 'faible' }; Start-TcWrite $scP (New-TcGood) $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
    $n1 = @(Get-TmLog 'Table par motif').Count; $n1 -= @(Get-TmLog 'Table par motif A → 0').Count
    [void](Invoke-TcPass); $script:Lang = 'en'; Invoke-WriteCheckAnalysis; $script:Lang = 'fr'
    $le = @($script:FkLog | Where-Object { "$_" -ceq 'Pattern table: 2 track(s) rewritten directly from the image, without the table: 3.0, 6.0' }).Count; $c = Get-TcCmds; $c = @($c | Where-Object { $_.StartsWith('write ') })
    $script:TcState = @{}; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
    Chk '7d5' ($n1 -eq 0 -and $le -eq 1 -and @($c | Where-Object { $_ -match '<img>' }).Count -ge 1 -and @($c | Where-Object { $_ -match 'motif-ecrit' }).Count -eq 0 -and [int]$lc.Pat -eq 8 -and [int]$lc.PatN -eq 10) "passe 1 : rien au journal ($n1) ; passe 2 : pistes nommees une fois ($le), en anglais ; bilan $($lc.Pat) sur $($lc.PatN) ; $($c -join ' | ')"
    $script:TcState = @{ '6.0' = 'faible' }; Start-TcWrite $scP (New-TcGood) $rfP; $rp = $script:Rep; [void](Invoke-TcPass); $script:FkLog.Clear()
    $rp.Pat.Hold.Dispose(); Remove-Item -LiteralPath $rp.Pat.File -Force; Invoke-WriteCheckAnalysis; $l = @(Get-TmLog 'Table par motif : ')
    Chk '7d6' ($l.Count -eq 1 -and $l[0] -ceq ($m0 -f '1', '6.0')) "fichier du flux disparu : « $($l -join ' | ') »"
    $script:TcState = @{}; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
} catch { $script:Lang = 'fr'; Chk '7d5' $false (Err $_) }

'--- 7e : arrets'
try {
    $script:TcState = @{}; $all10 = '1.0, 1.1, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0'; $r = @()
    Start-TcWrite $scP (New-TcGood) $rfP; $n0 = $script:Rep.State.Count; Stop-WriteCheck; if ($n0 -ne 0 -or (Get-TcM14 $all10 10) -ne 1) { $r += "arret pendant la relecture : $n0, $(Get-TcM14 $all10 10)" }
    $script:TcState = @{ '6.0' = 'faible'; '4.0' = 'nc' }; Start-TcWrite $scP (New-TcGood) $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
    [void](Invoke-TcPass 1); Stop-WriteCheck -GwError; $lc = $script:LastCheck
    if (-not $lc -or [int]$lc.Level -ne 3 -or -not $lc.Text.Contains("2 piste(s) écrites par le flux préparé non vérifiées : 4.0, 6.0. Réécrivez l'image.")) { $r += "erreur de gw apres l effacement de la passe 1 : « $($lc.Text) »" }
    # Erreur de gw apres la relecture de la passe : 6.0, relue saine mais comparee a rien ; 4.0, reecrite depuis l image, ne compte plus
    Start-TcWrite $scP (New-TcGood) $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $script:TcState = @{}; [void](Invoke-TcPass); Stop-WriteCheck -GwError; $lc = $script:LastCheck; $script:TcState = @{ '6.0' = 'faible'; '4.0' = 'nc' }
    if (-not $lc -or [int]$lc.Level -ne 3 -or -not $lc.Text.Contains("1 piste(s) écrites par le flux préparé non vérifiées : 6.0. Réécrivez l'image.") -or [string]$lc.Map['6.0'] -cne 'nocmp' -or [string]$lc.Map['4.0'] -cne 'rew') { $r += "erreur de gw apres la relecture de la passe 1 : carte $($lc.Map['6.0'])/$($lc.Map['4.0']), « $($lc.Text) »" }
    Start-TcWrite $scP (New-TcGood) $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; [void](Invoke-TcPass 1); $script:FkLog.Clear(); Stop-WriteCheck; if ((Get-TcM14 '4.0, 6.0' 2) -ne 1) { $r += 'arret pendant la passe 1' }
    Start-TcWrite $scP (New-TcGood) $rfP; $script:FkLog.Clear(); Stop-WriteCheck -Erasing; if ((Get-TcM14 $all10 10) -ne 0) { $r += 'arret pendant l effacement initial : ligne en trop' }
    Chk '7e2' ($r.Count -eq 0 -and @(Get-TmPatternFiles).Count -eq 0) "arret pendant la relecture : toutes les pistes du flux nommees ; erreur de gw ou arret pendant la passe 1 : celles de la passe ; effacement initial : rien ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { Chk '7e2' $false (Err $_) }
try {
    # 12.16 : premiere commande refusee : gw a annonce une piste sans l ecrire. Protection sure : aucune piste dite ecrite, sans
    # « Reecrivez l image » (la ligne d erreur, 600, dit tout). Autre erreur : textes d avant
    $r = @()
    foreach ($pw in $true, $false) {
        Clear-TmFiles; $script:TmSrc = @{ Src = $rfP; Code = 0 }; [void](Invoke-TmCase $scP 'valable' -WriteOnly); $okP = [bool]($script:Rep -and $script:Rep.Pat)
        $script:WriteTracks = @{ '1.0' = $true }; $script:GwWrProtFirst = $pw; $script:FkLog.Clear(); Stop-WriteCheck -GwError; $script:GwWrProtFirst = $false
        $n1 = Get-TcM14 '1.0' 1; $n2 = @($script:FkLog | Where-Object { "$_".Contains("Réécrivez l'image") }).Count
        if (-not $okP -or $n1 -ne $(if ($pw) { 0 } else { 1 }) -or ($pw -and $n2)) { $r += "protegee $pw : table $okP, $n1 / $n2, « $($script:FkLog -join ' | ') »" }
    }
    Chk '7e2p' ($r.Count -eq 0 -and @(Get-TmPatternFiles).Count -eq 0) "disquette protegee, refusee des la premiere commande : aucune piste du flux prepare dite ecrite ; autre erreur : dite ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { $script:GwWrProtFirst = $false; Chk '7e2p' $false (Err $_) }

try {
    # Fins de securite : une piste du flux jamais comparee met le bilan en erreur et est nommee, quelle que soit la cause
    $r = @()
    function Invoke-TcToEnd([string]$never) { for ($i = 0; $i -lt 12 -and $script:Rep; $i++) { [void](Invoke-TcPass 2); $script:WriteTracks.Remove($never); [void](Invoke-TcPass); Invoke-WriteCheckAnalysis }; return $script:LastCheck }
    foreach ($wk in $false, $true) {
        # Passes epuisees : 2.0, que gw ne reecrit jamais, reste non comparee ; seule, elle n accuse pas la disquette ; avec 6.0, vraiment faible
        $script:TcState = @{ '2.0' = 'nc' }; if ($wk) { $script:TcState['6.0'] = 'faible' }
        Start-TcWrite $scP (New-TcGood) $rfP; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = Invoke-TcToEnd '2.0'
        $sh = '1 piste(s) du flux préparé non vérifiée(s) : 2.0'; $okT = $lc.Text.StartsWith('CONTRÔLE APRÈS ÉCRITURE : 10/11 pistes saines, après réécriture de 1 piste(s) en ') -and -not $lc.Text.Contains('faible') -and $lc.Short -ceq $sh
        if ($wk) { $okT = $lc.Text.StartsWith('CONTRÔLE APRÈS ÉCRITURE : 1 piste(s) encore faible(s) après ') -and $lc.Text.Contains(' passe(s) de réécriture : 6.0  ->  ') -and $lc.Short -ceq "1 piste(s) faible(s) : 6.0 ; $sh" }
        if ([int]$rp.Round -ne [int]$rp.Max -or [int]$lc.Level -ne 3 -or [string]$lc.Map['2.0'] -cne 'nocmp' -or -not $okT -or -not $lc.Text.Contains("1 piste(s) écrites par le flux préparé non vérifiées : 2.0. Réécrivez l'image.")) { $r += "passes epuisees : passe $($rp.Round)/$($rp.Max), niveau $($lc.Level), carte $($lc.Map['2.0']), « $($lc.Text) », « $($lc.Short) »" }
    }
    # Erreur de gw pendant la commande directe, une fois la piste effacee
    $script:TcState = @{ '2.0' = 'nc' }; Start-TcWrite $scP (New-TcGood) $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; [void](Invoke-TcPass 2); $script:WriteTracks = @{}; Stop-WriteCheck -GwError; $lc = $script:LastCheck
    if ([int]$lc.Level -ne 3 -or [string]$lc.Map['2.0'] -cne 'bad' -or -not $lc.Text.Contains("1 piste(s) écrites par le flux préparé non vérifiées : 2.0. Réécrivez l'image.")) { $r += "erreur pendant la commande directe : « $($lc.Text) »" }
    # Arret pendant la passe 2 (6.0, reecrite par le flux a la passe 1), apres son effacement
    $script:TcState = @{ '6.0' = 'faible' }; Start-TcWrite $scP (New-TcGood) $rfP; $rp = $script:Rep; foreach ($i in 0, 1) { [void](Invoke-TcPass); Invoke-WriteCheckAnalysis }
    [void](Invoke-TcPass 1); $script:FkLog.Clear(); Stop-WriteCheck
    if ([int]$rp.Round -ne 2 -or (Get-TcM14 '6.0' 1) -ne 1 -or @($script:FkLog | Where-Object { "$_".Contains("non réécrite(s) après l'arrêt de gw : 6.0.") }).Count -ne 1) { $r += "arret pendant la passe $($rp.Round) : $($script:FkLog -join ' | ')" }
    # Piste du flux que gw n a jamais dit ecrire : hors du controle, mais nommee
    $script:TcState = @{}; $fl = New-TcGood; $fl.Remove('4.0'); Start-TcWrite $scP $fl $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = Invoke-TcToEnd '4.0'
    if (-not $lc -or [int]$lc.Level -ne 3 -or -not $lc.Text.Contains("1 piste(s) écrites par le flux préparé non vérifiées : 4.0. Réécrivez l'image.")) { $r += "piste jamais ecrite : « $($lc.Text) »" }
    Chk '7e3' ($r.Count -eq 0 -and @(Get-TmPatternFiles).Count -eq 0) "passes epuisees, erreur de gw pendant la commande directe, arret pendant la passe 2, piste jamais ecrite par gw : erreur, piste nommee ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { Chk '7e3' $false (Err $_) }

'--- 7g : bilan court, conseil, asymetrie attendue'
function Invoke-TcOpen([string[]]$nc, [string[]]$wk = @(), $fl = $flG) {
    # Grande image : $nc non comparables et $wk faibles jusqu a la fin, que gw ne reecrit jamais ($wk, si) ; rend le bilan et l ecran de fin
    $script:TcState = @{}; foreach ($k in $nc) { $script:TcState[$k] = 'nc' }; foreach ($k in $wk) { $script:TcState[$k] = 'faible' }; $script:ContentOff = $null
    Start-TcWrite $scG $fl $rfG; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
    for ($i = 0; $i -lt 12 -and $script:Rep; $i++) { while ($script:Rep -and $script:Rep.Pending.Count -gt 0) { [void](Invoke-TcPass 1); foreach ($k in $grK) { if ($script:WriteTracks -and $wk -notcontains $k) { $script:WriteTracks.Remove($k) } } }; Invoke-WriteCheckAnalysis }
    $script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }
    return @{ L = $script:LastCheck; E = (Get-WrResult @{ Sel = @{ Title = 'Essai'; DiskNo = 0; DiskTot = 0 }; Start = (Get-Date); Drive = 'A'; Target = '0'; Last = $null }) }
}
try {
    $r = @(); $mx = [int]$script:CheckListMax; $same = 'RÉÉCRIRE LA DISQUETTE'; $oth = 'RÉESSAYER, AUTRE DISQUETTE'
    foreach ($n in ($mx - 1), $mx, ($mx + 1)) {
        $ks = @($grK[0..($n - 1)]); $li = Format-TrackList $(Sort-TrackKeys $ks); $x = Invoke-TcOpen $ks
        $w = $(if ($n -le $mx) { "$n piste(s) du flux préparé non vérifiée(s) : $li" } else { "$n piste(s) du flux préparé non vérifiée(s) sur 26 (voir le journal)" })
        if ($x.L.Short -cne $w -or -not $x.L.PatOnly -or $x.E.Primary.Text -cne $same -or -not $x.L.Text.Contains("$n piste(s) écrites par le flux préparé non vérifiées : $li. Réécrivez l'image.") -or -not $x.E.Text.Contains($w)) { $r += "$n pistes : « $($x.L.Short) », $($x.L.PatOnly), $($x.E.Primary.Text)" }
    }
    Chk '7g1' ($r.Count -eq 0) "sous le seuil, au seuil ($mx), au-dela : liste, liste, nombre ; liste entiere au journal, meme disquette conseillee ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
    # Une piste vraiment faible en plus : autre raison, conseil habituel ; les deux comptent pour le seuil
    $r = @(); $ks = @($grK[0..($mx - 2)]); $x = Invoke-TcOpen $ks @('13.1'); $li = Format-TrackList $(Sort-TrackKeys $ks)
    if ($x.L.Short -cne "1 piste(s) faible(s) : 13.1 ; $($mx - 1) piste(s) du flux préparé non vérifiée(s) : $li" -or $x.L.PatOnly -or $x.E.Primary.Text -cne $oth) { $r += "au seuil : « $($x.L.Short) », $($x.L.PatOnly), $($x.E.Primary.Text)" }
    $x = Invoke-TcOpen @($grK[0..($mx - 1)]) @('13.1')
    if ($x.L.Short -cne "1 piste(s) faible(s) ; $mx piste(s) du flux préparé non vérifiée(s) sur 26 (voir le journal)" -or $x.L.PatOnly -or $x.E.Primary.Text -cne $oth -or -not $x.L.Text.Contains(' de réécriture : 13.1  ->  ')) { $r += "au-dela : « $($x.L.Short) », $($x.L.PatOnly), $($x.E.Primary.Text)" }
    # Une piste au contenu different en plus
    $fl = $flG.Clone(); $fl['13.1'] = $fM; $x = Invoke-TcOpen @($grK[0..($mx - 1)]) @() $fl
    if ($x.L.Short -cne "1 piste(s) illisible(s) ; $mx piste(s) du flux préparé non vérifiée(s) sur 26 (voir le journal)" -or $x.L.PatOnly -or $x.E.Primary.Text -cne $oth) { $r += "piste differente : « $($x.L.Short) », $($x.L.PatOnly), $($x.E.Primary.Text)" }
    Chk '7g2' ($r.Count -eq 0) "avec une piste faible ou differente en plus : conseil habituel, autre disquette ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
    # Garde-fou : toutes non comparables, puis toutes differentes ; anglais
    $r = @(); $x = Invoke-TcOpen $grK
    if ($x.L.Short -cne '26 piste(s) du flux préparé non vérifiée(s) sur 26 (voir le journal)' -or -not $x.L.PatOnly -or $x.E.Primary.Text -cne $same -or -not $x.L.Text.Contains($grL)) { $r += "non comparables : « $($x.L.Short) », $($x.L.PatOnly), $($x.E.Primary.Text)" }
    $script:Lang = 'en'; $x = Invoke-TcOpen $grK; $script:Lang = 'fr'
    if ($x.L.Short -cne '26 prepared flux track(s) not verified out of 26 (see the log)' -or $x.E.Primary.Text -cne 'WRITE THE DISK AGAIN' -or "$($x.E.Text) $($x.E.Advice)" -match 'piste|contenu|journal') { $r += "anglais : « $($x.E.Text) » « $($x.E.Advice) »" }
    $fl = @{}; foreach ($k in $grK) { $fl[$k] = $fM }; $x = Invoke-TcOpen @() @() $fl
    if ($x.L.Short -cne "contenu différent de l'image sur 26 piste(s) sur 26 (voir le journal)" -or $x.L.PatOnly -or $x.E.Primary.Text -cne $oth) { $r += "differentes : « $($x.L.Short) », $($x.L.PatOnly), $($x.E.Primary.Text)" }
    # Erreur de gw pendant une passe : bilan interrompu, nombre sur le total, jamais « meme disquette »
    $script:TcState = @{}; foreach ($k in $grK[0..4]) { $script:TcState[$k] = 'nc' }; $script:ContentOff = $null; Start-TcWrite $scG $flG $rfG; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; [void](Invoke-TcPass 1); Stop-WriteCheck -GwError; $lc = $script:LastCheck
    if ($lc.Short -cne 'erreur de gw ; 5 piste(s) sur 26 non vérifiée(s) (voir le journal)' -or $lc.PatOnly -or [int]$lc.Level -ne 3) { $r += "erreur de gw : « $($lc.Short) », $($lc.PatOnly)" }
    Chk '7g3' ($r.Count -eq 0) "garde-fou : nombre sur le total ; non comparables : meme disquette ; differentes : autre disquette ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
    # Asymetrie attendue : aucune pour une piste du flux ; retrouvee une fois reecrite depuis l image (exces de sa tete, ou celui de sa longueur)
    $script:TcState = @{}; $script:ContentOff = $null; Start-TcWrite $scP (New-TcGood) $rfP; $rp = $script:Rep; $e0 = Get-RepAsymExcess $rp '3.0'; $ed = Get-RepAsymExcess $rp '0.0'
    $rp.Pat.Mix = @{ '4.0' = 36.5; '5.0' = $null }; $script:WriteTracks = @{ '3.0' = $true; '4.0' = $true; '5.0' = $true }; Move-PatternDirect $rp
    $e = @('3.0', '4.0', '5.0', '6.0' | ForEach-Object { $q = Get-RepAsymExcess $rp $_; if ($null -eq $q) { '-' } else { [double]$q } })
    Chk '7g4' ($null -eq $e0 -and $null -ne $ed -and $e[0] -cne '-' -and [double]$e[1] -eq 36.5 -and $e[2] -ceq '-' -and $e[3] -ceq '-' -and $rp.Pat.Mix.Count -eq 2) "piste du flux : aucune asymetrie attendue ; reecrite depuis l image : exces $($e[0]) (tete), $($e[1]) (longueur), $($e[2]) (aucune connue) ; encore du flux : $($e[3])"
    Stop-WriteCheck
} catch { $script:Lang = 'fr'; Chk '7g' $false (Err $_) }
$script:TcState = @{}; $script:ContentOff = $null

'--- 7f : textes et memoire'
try {
    $script:TcState = @{ '4.0' = 'nc'; '6.0' = 'faible' }; Start-TcWrite $scP (New-TcGood) $rfP; $rp = $script:Rep; $mm = $script:TargetWritePending; $d0 = @($mm.Pat.Dir) -join ','
    [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $map = Get-CheckTrackMap $rp; $vt = Get-WrVerifyDoneText $rp; $script:TcState = @{}; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
    Chk '7f0b' (@($mm.Pat.No).Count -eq 148 -and @($mm.Pat.No) -contains '10.0' -and @($mm.Pat.No) -contains '2.1' -and @($smK | Where-Object { @($mm.Pat.No) -contains $_ }).Count -eq 0) "pistes de 1 a 79 que gw n a pas ecrites, reecritures du controle comprises : $(@($mm.Pat.No).Count) gardees avec la memoire"
    Chk '7f0' ($d0 -ceq '0.0' -and (@($mm.Pat.Dir) -join ',') -ceq '0.0,4.0' -and $mm.Pat.Dir -is [string[]]) "memoire de l ecriture : pistes directes « $d0 », puis « $(@($mm.Pat.Dir) -join ',') »"
    Chk '7f1' ([string]$map['4.0'] -ceq 'nocmp' -and [string]$map['1.0'] -ceq 'ok' -and $vt.Contains('1 piste(s) non vérifiée(s) : 4.0')) "carte : $($map['4.0']) ; suivi : « $vt »"
    $script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }; $run = @{ Sel = @{ Title = 'Essai'; DiskNo = 0; DiskTot = 0 }; Start = (Get-Date); Drive = 'A'; Target = '0'; Last = $null }
    $e = Get-WrResult $run; $script:Lang = 'en'; $ee = Get-WrResult $run; $script:Lang = 'fr'
    # Etape 12i : 9 pistes sur les 10 ecrites avec la table ; toutes : le nombre seul ; aucune ne reste : 0 sur 10
    $lc.PatN = 9; $e9 = Get-WrResult $run; $lc.PatN = 10; $lc.Pat = 0; $ez = Get-WrResult $run; $lc.PatN = 0; $e0 = Get-WrResult $run
    Chk '7f2' ($e.Text.Contains(' ; table par motif : 9 piste(s) sur 10. ') -and $ee.Text.Contains('; pattern table: 9 track(s) of 10. ') -and $e9.Text.Contains(' ; table par motif : 9 piste(s). ') -and $ez.Text.Contains(' ; table par motif : 0 piste(s) sur 10. ') -and -not $e0.Text.Contains('table par motif')) "ecran de fin : « $($e.Text) » ; « $($ee.Text) » ; « $($e9.Text) » ; « $($ez.Text) » ; ecriture sans table : rien"
    $script:FkLog.Clear(); $lc.Pat = 9; $lc.PatN = 10; $script:WrResult = $e; function Export-AlignTable([string]$p) { return 1 }; function Export-LogFile([string]$p) { }; [void](Export-WrReport (Join-Path $here 'rapport.txt'))
    Chk '7f3' (@($script:FkLog | Where-Object { "$_" -ceq 'Rapport : table par motif : 9 piste(s) sur 10' }).Count -eq 1) "rapport exporte : « $($script:FkLog -join ' | ') »"
    # Anglais : M8, garde-fou, reference refaite
    $script:Lang = 'en'; $f = @()
    $script:TcState = @{ '4.0' = 'nc' }; Start-TcWrite $scP (New-TcGood) $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
    if (@($script:FkLog | Where-Object { "$_" -ceq 'Pattern table: 1 track(s) with different or non-comparable content, rewritten directly from the image with gw verification: 4.0' }).Count -ne 1) { $f += 'M8' }
    $script:TcState = @{}; foreach ($k in $grK) { $script:TcState[$k] = 'nc' }; Start-TcWrite $scG $flG $rfG; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $lc = $script:LastCheck
    if (-not $lc -or -not $lc.Text.Contains('26 track(s) written from the prepared flux not verified: ') -or $lc.Text -match 'piste|contenu|comparable à') { $f += "verdict « $($lc.Text) »" }
    $script:Lang = 'fr'
    Chk '7f4' ($f.Count -eq 0) "textes en anglais ; ecarts : $(if ($f.Count) { $f -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Chk '7f0' $false (Err $_) }

'--- 7h : pistes non verifiees, garde-fou, compte des pistes comparees, carte'
try {
    # Garde-fou : toutes non comparables, puis toutes differentes : le conseil une seule fois, ligne exacte au journal
    $r = @(); $hd = 'CONTRÔLE APRÈS ÉCRITURE : 26/26 pistes faibles'; $he = 'POST-WRITE CHECK: 26/26 '
    $wGf = @{ fr = @("$hd ou au contenu non vérifié, réécriture automatique non lancée (plus de la moitié des pistes) ; contenu différent de l'image, ou non comparable à elle, sur 26 piste(s) sur 26  ->  réécrivez l'image : elle sera écrite sans la table par motif, avec la vérification de gw ; 26 piste(s) écrites par le flux préparé non vérifiées : $grL",
                    " ; contenu différent de l'image sur 26 piste(s) sur 26 : la comparaison de l'application ne convient sans doute pas à cette image  ->  réécrivez l'image : la vérification de gw sera gardée et la comparaison ne décidera plus pour elle (relu par "); en = @("; 26 track(s) written from the prepared flux not verified: $grL", '; content different from the image on 26 track(s) out of 26: the comparison by the application probably does not suit this image  ->  write the image again: the gw verification will be kept and the comparison will no longer decide for it (') }
    $flD = @{}; foreach ($k in $grK) { $flD[$k] = $fM }
    foreach ($lg in 'fr', 'en') { foreach ($i in 0, 1) {
        $script:ContentOff = $null; $script:TcState = @{}; if ($i -eq 0) { foreach ($k in $grK) { $script:TcState[$k] = 'nc' } }
        $script:Lang = $lg; Start-TcWrite $scG $(if ($i) { $flD } else { $flG }) $rfG; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $script:Lang = 'fr'
        $l = @($script:FkLog | Where-Object { "$_".Contains($hd) -or "$_".Contains($he) }); $w = $wGf[$lg][$i]
        $nR = 0; if ($l.Count) { $nR = [regex]::Matches($l[0], "(?i)réécrivez l'image|write the image again|rewrite the image").Count }
        if ($l.Count -ne 1 -or -not $rp.Safety -or -not $l[0].Contains($w) -or $l[0].Contains("$w.") -or $nR -ne 1 -or (Get-LogColor $l[0]) -ne $script:LogColors.err) { $r += "$lg $i : $($l.Count) ligne(s), $nR conseil(s), « $($l -join ' / ') »" }
    } }
    Chk '7h1' ($r.Count -eq 0) "garde-fou, pistes non comparables puis differentes, francais et anglais : une ligne, un seul « reecrivez l image », pistes nommees, en rouge ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Chk '7h1' $false (Err $_) }
try {
    # 16 pistes sur 26 relues identiques mais dont gw n a pas dit « Write all » : non verifiees, comparaison menee au bout ; puis
    # une piste differente en plus ; puis les 26 verifiees (ligne d avant) ; puis aucune verifiee (pas de ligne)
    $r = @(); $sp = @{}; foreach ($k in $grK[0..15]) { $sp[$k] = 'Terminate at index' }; $spA = @{}; foreach ($k in $grK) { $spA[$k] = 'Terminate at index' }
    $flE = $flG.Clone(); $flE['13.1'] = $fM; $v = "Vérification du contenu : "; $sn = " piste(s) comparée(s) au flux que gw tire de l'image, "
    foreach ($c in @(@('16 non verifiees', $flG, $sp, "$($v)10$($sn)aucune différence ; 16 piste(s) du flux préparé non vérifiée(s).", 'Content verification: 10 track(s) compared', '; 16 prepared flux track(s) not verified.'),
                     @('16 non verifiees, une differente', $flE, $sp, "$($v)10$($sn)1 différente(s) : 13.1 ; 16 piste(s) du flux préparé non vérifiée(s).", 'Content verification: 10 track(s) compared', '; 16 prepared flux track(s) not verified.'),
                     @('toutes verifiees', $flG, @{}, "$($v)26$($sn)aucune différence.", 'Content verification: 26 track(s) compared', 'no difference.'), @('aucune verifiee', $flG, $spA, '', '', ''))) {
        $script:ContentOff = $null; $script:TcState = @{}; Start-TcWrite $scG $c[1] $rfG 'valable' $c[2]; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
        $l = @(Get-TmLog 'Vérification du contenu' | Where-Object { -not "$_".Contains('le contenu de 1 piste(s) diffère') }); $script:Lang = 'en'; $e = Get-ContentCheckText $rp; $script:Lang = 'fr'
        if (($l -join '|') -cne $c[3] -or -not $e.StartsWith($c[4]) -or -not $e.EndsWith($c[5])) { $r += "$($c[0]) : « $($l -join '|') » « $e »" }
        if ($c[0] -cne 'toutes verifiees' -and [int]$script:LastCheck.Level -ne 3) { $r += "$($c[0]) : niveau $($script:LastCheck.Level)" }
    }
    Chk '7h2' ($r.Count -eq 0) "ligne de la verification du contenu : pistes non verifiees hors du compte des comparees et dites a part ; toutes verifiees : ligne d avant ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Chk '7h2' $false (Err $_) }
$script:ContentOff = $null; $script:TcState = @{}
try {
    # Carte : illisible, differente et faible comme avant ; non verifiee, meme relue saine ; sans table, rien ne change
    $st = @{ '0.0' = @{ Level = 0 }; '1.0' = @{ Level = 2; Content = 'nocmp' }; '2.0' = @{ Bad = $true; Level = 2; Content = 'nocmp' }; '3.0' = @{ Level = 2; Content = 'diff' }; '4.0' = @{ Level = 1 }; '5.0' = @{ Level = 0 }; '6.0' = @{ Level = 2 }; '7.0' = @{ Level = 0 } }
    $rm = @{ State = $st; Weak = @('4.0'); Rewrites = @{ '7.0' = 1 }; Pat = @{ Flux = @{}; Ok = @{ '7.0' = $true } } }; foreach ($k in '1.0', '2.0', '3.0', '4.0', '5.0', '6.0', '7.0') { $rm.Pat.Flux[$k] = $true }
    $f = { param($m) (@($m.Keys | Sort-Object) | ForEach-Object { "$_=$($m[$_])" }) -join ' ' }
    $m1 = Get-CheckTrackMap $rm; $t1 = & $f $m1; $rm.Remove('Pat'); $st['1.0'].Content = ''; $t2 = & $f (Get-CheckTrackMap $rm)
    # Dessin : couleur de la case, et legende presente seulement avec une telle piste (pixels de la couleur sous la carte)
    $vi = [System.Drawing.Color]::FromArgb(112, 88, 168).ToArgb(); $px = @()
    foreach ($m in $m1, (Get-CheckTrackMap $rm)) {
        $bm = New-Object System.Drawing.Bitmap(900, 125); $gr = [System.Drawing.Graphics]::FromImage($bm); $gr.Clear([System.Drawing.Color]::White); Invoke-WrMapPaint $gr $m 900; $gr.Dispose()
        $nl = 0; for ($x = 60; $x -lt 900; $x++) { if ($bm.GetPixel($x, 108).ToArgb() -eq $vi) { $nl++ } }
        $x0 = 66.0; $cw = (900 - 16 - $x0) / 80; $px += "$([int]($bm.GetPixel([int]($x0 + 1.4 * $cw), 40).ToArgb() -eq $vi))/$([int]($nl -gt 0))"; $bm.Dispose()
    }
    Chk '7h3' ($t1 -ceq '0.0=ok 1.0=nocmp 2.0=bad 3.0=bad 4.0=weak 5.0=nocmp 6.0=weak 7.0=rew' -and $t2 -ceq '0.0=ok 1.0=weak 2.0=bad 3.0=bad 4.0=weak 5.0=ok 6.0=weak 7.0=rew' -and ($px -join ' ') -ceq '1/1 0/0' -and $script:I18n['contenu non vérifié'] -ceq 'content not verified') "carte avec table : $t1 ; sans : $t2 ; case et legende violettes : $($px -join ' ')"
} catch { Chk '7h3' $false (Err $_) }

try {
    # Une piste au contenu different (dite differente, pas non verifiee) et cinq non comparables : chaque
    # conseil (apres « -> ») dit l autre disquette, jamais de reecrire l image, au journal comme a l ecran de fin. Sans elle : 7g1
    $r = @(); $fl = $flG.Clone(); $fl['13.1'] = $fM; $k5 = @($grK[0..4]); $l5 = Format-TrackList $(Sort-TrackKeys $k5)
    $w5 = @{ fr = @("écrivez l'image sur une autre disquette ; 5 piste(s) écrites par le flux préparé non vérifiées : $l5", 'autre disquette', "(?i)réécrivez l'image", 'RÉESSAYER, AUTRE DISQUETTE')
             en = @("write the image to another disk; 5 track(s) written from the prepared flux not verified: $l5", 'another disk', '(?i)write the image again|rewrite the image', 'TRY AGAIN, ANOTHER DISK') }
    foreach ($lg in 'fr', 'en') {
        $script:Lang = $lg; $x = Invoke-TcOpen $k5 @() $fl; $script:Lang = 'fr'; $t = [string]$x.L.Text; $w = $w5[$lg]
        if (-not $t.Contains($w[0]) -or $t.Contains("$($w[0]).") -or @($t -split '  ->  ' | Select-Object -Skip 1 | Where-Object { -not $_.Contains($w[1]) }).Count -gt 0 -or $t -match $w[2] -or [int]$x.L.Level -ne 3 -or $x.L.PatOnly) { $r += "$lg : « $t »" }
        if ([string]$x.E.Primary.Text -cne $w[3] -or "$($x.E.Text) $($x.E.Advice)" -match $w[2]) { $r += "$lg, ecran de fin : « $($x.E.Primary.Text) » « $($x.E.Text) » « $($x.E.Advice) »" }
    }
    Chk '7h4' ($r.Count -eq 0) "une piste differente et des pistes du flux non verifiees : un seul conseil, l autre disquette, francais et anglais ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Chk '7h4' $false (Err $_) }

try {
    # 7h8 (etape 12u) : piste au contenu encore different apres les passes : « autre disquette » conseillee une fois dans la ligne
    # finale (hors de la phrase du lecteur cible, qui parle d autres pistes), le constat des pistes faibles garde ; avec des pistes
    # non verifiees, seule, avec une piste faible. Temoins : piste faible seule, premiere phrase d avant, mot pour mot
    # 7i (etape 12u) : forme breve du bilan pour la carte « Qualite » (Set-QualityCheckState, 195) dans ces memes cas, et avec
    # des pistes seulement non comparees, qui ne sont jamais dites faibles, une erreur de gw et des pistes toutes saines
    # 7j (etape 12u) : pistes faibles dites par le titre de la carte (vraie Get-QualStateTitle, 195)
    $r = @(); $r2 = @(); $r3 = @(); $fl = $flG.Clone(); $fl['13.1'] = $fM; $k5 = @($grK[0..4])
    . (Export-TmFunctions (Get-FkMod $Wt '195') @('Get-QualStateTitle') 'titre')
    function Set-QualityCheckState($l, $t, $s, $n, $mi) { $script:TcCard = @{ Lvl = $l; Text = $t; Short = $s; Mini = $mi; N = $n } }
    $w8 = @{ fr = @('CONTRÔLE APRÈS ÉCRITURE : {0} piste(s) encore faible(s) après 3 passe(s) de réécriture : {1} (autre type de disquette ou usure, non distingués) ; ', 'autre disquette', ' ; pour le lecteur cible [^;]*', "; 1 piste(s) illisible(s), contenu différent de l'image : 13.1  ->  n'utilisez pas cette disquette telle quelle, écrivez l'image sur une autre disquette",
                    'CONTRÔLE APRÈS ÉCRITURE : 1 piste(s) encore faible(s) après 3 passe(s) de réécriture : 12.1  ->  autre type de disquette ou usure, non distingués ; essayez une autre disquette', "1 piste(s) illisible(s) · voir l'infobulle", "1 piste(s) faible(s) · voir l'infobulle", '1 piste(s) illisible(s) : 13.1', '1 piste(s) faible(s) : 12.1')
             en = @('POST-WRITE CHECK: {0} track(s) still weak after 3 rewrite pass(es): {1} (another type of disk or wear, not distinguished); ', 'another disk', '; for target drive [^;]*', '; 1 unreadable track(s), content different from the image: 13.1  ->  do not use this disk as it is, write the image to another disk',
                    'POST-WRITE CHECK: 1 track(s) still weak after 3 rewrite pass(es): 12.1  ->  another type of disk or wear, not distinguished; try another disk', '1 unreadable track(s) · see the tooltip', '1 weak track(s) · see the tooltip', '1 unreadable track(s): 13.1', '1 weak track(s): 12.1') }
    foreach ($lg in 'fr', 'en') { $w = $w8[$lg]
        foreach ($c in @(@{ N = 'non verifiees'; Nc = $k5; Wk = @(); P = @('1', '13.1') }, @{ N = 'seule'; Nc = @(); Wk = @(); P = @('1', '13.1') }, @{ N = 'et une faible'; Nc = @(); Wk = @('12.1'); P = @('2', '12.1, 13.1') })) {
            $script:TcCard = $null; $script:Lang = $lg; $x = Invoke-TcOpen $c.Nc $c.Wk $fl; $script:Lang = 'fr'; $t = [string]$x.L.Text; $h = $t -replace $w[2], ''
            if (-not $t.StartsWith(($w[0] -f $c.P)) -or [regex]::Matches($h, $w[1]).Count -ne 1 -or -not $t.Contains($w[3]) -or @($h -split '  ->  ').Count -ne 2 -or @($script:FkLog | Where-Object { "$_" -ceq $t }).Count -ne 1 -or [int]$x.L.Level -ne 3 -or
                -not ([string]$x.L.Short).StartsWith($(if ($c.Nc.Count) { ($w[7] -split ' ?:')[0] } else { $w[7] })) -or (Get-LogColor $t) -ne $script:LogColors.err -or [string]$x.E.Primary.Text -cne $w5[$lg][3]) { $r += "$lg, $($c.N) : « $t » « $($x.L.Short) »" }
            if (-not $script:TcCard -or [string]$script:TcCard.Mini -cne $w[5] -or [string]$script:TcCard.Text -cne $t) { $r2 += "$lg, $($c.N) : « $($script:TcCard.Mini) »" }
        }
        $script:TcCard = $null; $script:Lang = $lg; $x = Invoke-TcOpen @() @('12.1'); $script:Lang = 'fr'
        if (-not ([string]$x.L.Text).StartsWith($w[4]) -or [string]$x.L.Short -cne $w[8]) { $r += "$lg, temoin, faible seule : « $($x.L.Text) »" }
        if ([string]$script:TcCard.Mini -cne $w[6]) { $r2 += "$lg, faible seule : « $($script:TcCard.Mini) »" }
        # Seulement non comparees ; toutes saines : pas de forme breve (la carte montre le bilan ou renvoie a l infobulle)
        foreach ($nc in @(, $k5), @(, @())) {
            $script:TcCard = $null; $script:Lang = $lg; $x = Invoke-TcOpen $nc[0]; $script:Lang = 'fr'
            if (-not $script:TcCard -or [string]$script:TcCard.Mini -cne '' -or "$($script:TcCard.Short)" -match 'faible|weak') { $r2 += "$lg, $(@($nc[0]).Count) non comparee(s) : « $($script:TcCard.Mini) » « $($script:TcCard.Short) »" }
        }
    }
    # Erreur de gw pendant une passe, piste faible : ni forme breve ni conseil change
    $script:TcCard = $null; $script:TcState = @{ '6.0' = 'faible' }; Start-TcWrite $scP (New-TcGood) $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; [void](Invoke-TcPass 1); Stop-WriteCheck -GwError
    if (-not $script:TcCard -or [string]$script:TcCard.Mini -cne '' -or -not ([string]$script:TcCard.Text).StartsWith('CONTRÔLE APRÈS ÉCRITURE interrompu par une erreur gw')) { $r2 += "erreur de gw : « $($script:TcCard.Mini) » « $($script:TcCard.Text) »" }
    # Lecteur cible deconseille, pistes toutes saines : la forme breve garde l avertissement ; avec une piste faible, non
    $sv8 = ${function:Get-TargetStrictText}
    try {
        function Get-TargetStrictText($rep, $gwe) { return @{ Text = ' ; essai cible'; Warn = $true; Note = '' } }
        foreach ($lg in 'fr', 'en') {
            $script:TcCard = $null; $script:Lang = $lg; [void](Invoke-TcOpen @()); $a = [string]$script:TcCard.Mini; $l = [int]$script:TcCard.Lvl; [void](Invoke-TcOpen @() @('12.1')); $b = [string]$script:TcCard.Mini; $script:Lang = 'fr'
            if ($l -ne 2 -or $a -cne $(if ($lg -ceq 'fr') { '26/26 saines, déconseillée (lecteur cible)' } else { '26/26 healthy, not advised (target drive)' }) -or $b -cne $w8[$lg][6]) { $r2 += "$lg, deconseillee : niveau $l, « $a », « $b »" }
        }
        # Une piste a la limite de la source en plus (Rep.SrcLim, pose au debut de Complete-WriteCheck) : pas de forme breve sans
        # piste faible : elle tairait cette mention ; avec une autre piste faible, la forme breve renvoie a l infobulle
        $sw8 = ${function:Show-WriteCheckTable}
        try {
            function Show-WriteCheckTable($rep) { $rep.SrcLim = @{ '13.1' = 'near' } }
            foreach ($lg in 'fr', 'en') {
                $script:TcCard = $null; $script:Lang = $lg; [void](Invoke-TcOpen @()); $a = $script:TcCard; [void](Invoke-TcOpen @() @('12.1')); $b = [string]$script:TcCard.Mini; $script:Lang = 'fr'
                if ([int]$a.Lvl -ne 2 -or [string]$a.Mini -cne '' -or [string]$a.Short -cne $(if ($lg -ceq 'fr') { '25/26 pistes saines ; 1 piste(s) à la limite de la source : 13.1' } else { '25/26 healthy tracks; 1 track(s) at the limit of the source: 13.1' }) -or $b -cne $w8[$lg][6]) { $r2 += "$lg, limite de la source : niveau $($a.Lvl), « $($a.Mini) », « $($a.Short) », « $b »" }
            }
        } finally { ${function:Show-WriteCheckTable} = $sw8 }
    } finally { ${function:Get-TargetStrictText} = $sv8 }
    # Titre : seulement non comparees (peu, puis toutes : garde-fou) ; avec une faible ; differente ; faible seule. Puis une erreur de gw
    # pendant la passe : avant l effacement de la piste non comparee, puis apres (piste vide : comptee), et une piste faible
    $tt7 = { param($q) $h = $(if ([int]$q.Lvl -le 0) { 0 } elseif ([int]$q.Lvl -le 2) { 1 } else { 2 }); Get-QualStateTitle @{ Kind = 'check'; Health = $h; CheckLvl = [int]$q.Lvl; Weak = [int]$q.N; Count = 26 } }
    foreach ($c in @(@{ N = 'non comparees'; Nc = $k5; Wk = @(); Fl = $flG; T = 'COPIE À REFAIRE' }, @{ N = 'toutes non comparees'; Nc = $grK; Wk = @(); Fl = $flG; T = 'COPIE À REFAIRE' }, @{ N = 'non comparees et une faible'; Nc = $k5; Wk = @('12.1'); Fl = $flG; T = '1 PISTE(S) FAIBLE(S)' },
                     @{ N = 'temoin, differente'; Nc = @(); Wk = @(); Fl = $fl; T = '1 PISTE(S) FAIBLE(S)' }, @{ N = 'temoin, faible'; Nc = @(); Wk = @('12.1'); Fl = $flG; T = '1 PISTE(S) FAIBLE(S)' }, @{ N = 'temoin, saines'; Nc = @(); Wk = @(); Fl = $flG; T = 'COPIE SAINE' })) {
        $script:TcCard = $null; [void](Invoke-TcOpen $c.Nc $c.Wk $c.Fl); $q = $script:TcCard
        $a = [string](& $tt7 $q)
        if ($a -cne $c.T) { $r3 += "$($c.N) : « $a », niveau $($q.Lvl)" }
    }
    foreach ($c in @(@{ S = 'nc'; P = 0; T = 'COPIE À REFAIRE' }, @{ S = 'nc'; P = 1; T = '1 PISTE(S) FAIBLE(S)' }, @{ S = 'faible'; P = 1; T = '1 PISTE(S) FAIBLE(S)' })) {
        $script:TcCard = $null; $script:TcState = @{ '6.0' = $c.S }; Start-TcWrite $scP (New-TcGood) $rfP; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; [void](Invoke-TcPass $c.P); Stop-WriteCheck -GwError
        $a = [string](& $tt7 $script:TcCard); if ($a -cne $c.T -or -not ([string]$script:TcCard.Text).Contains('erreur gw')) { $r3 += "erreur de gw, $($c.S) $($c.P) : « $a »" }
    }
    Set-Item 'function:Set-QualityCheckState' { }
    Chk '7h8' ($r.Count -eq 0) "piste au contenu encore different, avec des non verifiees, seule, avec une faible : constat garde, autre disquette conseillee une fois, journal comme bilan, en rouge, francais et anglais ; faible seule : textes d avant ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
    Chk '7i' ($r2.Count -eq 0) "forme breve du bilan pour la carte : illisible, faible, deconseillee ; vide pour des pistes seulement non comparees, saines, a la limite de la source, et une erreur de gw ; ecarts : $(if ($r2.Count) { $r2 -join ' | ' } else { 'aucun' })"
    Chk '7j' ($r3.Count -eq 0) "titre de la carte : pistes seulement non comparees jamais dites faibles, les autres comptees comme avant ; ecarts : $(if ($r3.Count) { $r3 -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Set-Item 'function:Set-QualityCheckState' { }; Chk '7h8' $false (Err $_) }

try {
    # Une piste comparee et trouvee differente n est pas « non verifiee » (etape 12h) : meme compte et memes pistes au journal
    # (ligne de la verification, ligne finale), au bilan court, a l ecran de fin et sur la carte ; elle n y est que differente.
    # Quatre non verifiees, aucune differente : textes d avant, mot pour mot ; une differente seule : rien sur des non verifiees
    $r = @(); $fl = $flG.Clone(); $fl['13.1'] = $fM; $k3 = @('2.0', '5.1', '9.0'); $k4 = @('2.0', '5.1', '9.0', '12.1'); $l3 = '2.0, 5.1, 9.0'; $l4 = '2.0, 5.1, 9.0, 12.1'
    $rxN = 'non vérifiée|not verified|unverified'; $rxP = 'flux préparé non vérifiée|prepared flux(?: track\(s\))? not verified'
    $w = @{ 'fr3' = @("Vérification du contenu : 23 piste(s) comparée(s) au flux que gw tire de l'image, 1 différente(s) : 13.1 ; 3 piste(s) du flux préparé non vérifiée(s).", "écrivez l'image sur une autre disquette ; 3 piste(s) écrites par le flux préparé non vérifiées : $l3 (relu par ", '1 piste(s) illisible(s) ; 3 piste(s) du flux préparé non vérifiée(s) sur 26 (voir le journal)')
            'en3' = @('Content verification: 23 track(s) compared with the flux gw derives from the image, 1 different: 13.1; 3 prepared flux track(s) not verified.', "write the image to another disk; 3 track(s) written from the prepared flux not verified: $l3 (", '1 unreadable track(s); 3 prepared flux track(s) not verified out of 26 (see the log)')
            'fr4' = @("Vérification du contenu : 22 piste(s) comparée(s) au flux que gw tire de l'image, aucune différence ; 4 piste(s) du flux préparé non vérifiée(s).", "CONTRÔLE APRÈS ÉCRITURE : 22/26 pistes saines, après réécriture de 4 piste(s) en 3 passe(s) ; contenu non comparable à l'image sur 4 piste(s) ; 4 piste(s) écrites par le flux préparé non vérifiées : $l4. Réécrivez l'image. (relu par le lecteur A, pas par le lecteur cible 0)", '4 piste(s) du flux préparé non vérifiée(s) sur 26 (voir le journal)')
            'en4' = @('Content verification: 22 track(s) compared with the flux gw derives from the image, no difference; 4 prepared flux track(s) not verified.', "POST-WRITE CHECK: 22/26 healthy tracks, after rewriting 4 track(s) in 3 pass(es); content not comparable with the image on 4 track(s); 4 track(s) written from the prepared flux not verified: $l4. Rewrite the image. (read back by drive A, not by target drive 0)", '4 prepared flux track(s) not verified out of 26 (see the log)') }
    foreach ($lg in 'fr', 'en') { foreach ($n in 3, 4) {
        $script:Lang = $lg; $x = Invoke-TcOpen $(if ($n -eq 3) { $k3 } else { $k4 }) @() $(if ($n -eq 3) { $fl } else { $flG }); $script:Lang = 'fr'; $e = $w["$lg$n"]
        $lv = @($script:FkLog | Where-Object { "$_".StartsWith('Vérification du contenu') -or "$_".StartsWith('Content verification') } | Select-Object -Last 1); $nk = @(@($x.L.Map.Values) | Where-Object { [string]$_ -ceq 'nocmp' }).Count
        if (($lv -join '|') -cne $e[0] -or -not ([string]$x.L.Text).Contains($e[1]) -or ($n -eq 4 -and [string]$x.L.Text -cne $e[1]) -or [string]$x.L.Short -cne $e[2] -or -not ([string]$x.E.Text).Contains($e[2])) { $r += "$lg, $n : « $($lv -join ' | ') » « $($x.L.Text) » « $($x.L.Short) » « $($x.E.Text) »" }
        if ($nk -ne $n -or [int]$x.L.Level -ne 3 -or [string]$x.L.Map['13.1'] -cne $(if ($n -eq 3) { 'bad' } else { 'ok' }) -or [bool]$x.L.PatOnly -ne ($n -eq 4)) { $r += "$lg, $n : $nk sur la carte, 13.1 $($x.L.Map['13.1']), niveau $($x.L.Level), $($x.L.PatOnly)" }
    }
        # Deux non verifiees et la differente : au seuil du bilan court, chaque piste nommee une fois
        $script:Lang = $lg; $x = Invoke-TcOpen @('2.0', '5.1') @() $fl; $script:Lang = 'fr'
        if ([string]$x.L.Short -cne $(if ($lg -ceq 'fr') { '1 piste(s) illisible(s) : 13.1 ; 2 piste(s) du flux préparé non vérifiée(s) : 2.0, 5.1' } else { '1 unreadable track(s): 13.1; 2 prepared flux track(s) not verified: 2.0, 5.1' })) { $r += "$lg, deux : « $($x.L.Short) »" }
        $script:Lang = $lg; $x = Invoke-TcOpen @() @() $fl; $script:Lang = 'fr'; $a = "$($script:FkLog -join "`n")`n$($x.L.Text)`n$($x.L.Short)`n$($x.E.Text)`n$($x.E.Advice)"
        if ($a -match $rxN -or -not ([string]$x.L.Text).Contains($(if ($lg -ceq 'fr') { " ; 1 piste(s) illisible(s), contenu différent de l'image : 13.1  ->  " } else { '; 1 unreadable track(s), content different from the image: 13.1  ->  ' })) -or [int]$x.L.Level -ne 3 -or $x.L.PatOnly) { $r += "$lg, une differente seule : « $a »" }
    }
    Chk '7h5' ($r.Count -eq 0) "une differente et trois non verifiees : trois partout, francais et anglais ; quatre non verifiees : textes d avant ; une differente seule : aucune non verifiee ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
    # Passe 1 interrompue avant la reecriture de 1.1, differente (tete 1), une fois 4.0, non comparable, effacee (tete 0) : 4.0 seule
    # est non verifiee, 1.1 est dite faible ou non remesuree (erreur de gw) ou au contenu different (arret). Relecture pas encore
    # finie : toutes les pistes ecrites par le flux, comme avant (7e2)
    $r = @(); $fl = New-TcGood; $fl['1.1'] = $fM
    foreach ($er in $true, $false) {
        $script:TcState = @{ '4.0' = 'nc' }; Start-TcWrite $scP $fl $rfP; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $okF = $rp.Pat.Flux.ContainsKey('1.1'); [void](Invoke-TcPass 1); $script:FkLog.Clear()
        Stop-WriteCheck -GwError:$er; $lg = $script:FkLog -join "`n"; $l1 = @($script:FkLog | Where-Object { "$_" -match $rxP })
        $w1 = $(if ($er) { ' : 1.1, 4.0  ->  ' } else { "Contrôle interrompu : le contenu de 1 piste(s) diffère encore de l'image : 1.1." })
        $w2 = $(if ($er) { "Vérification du contenu : 10 piste(s) comparée(s) au flux que gw tire de l'image, 1 différente(s) : 1.1 ; 1 piste(s) du flux préparé non vérifiée(s)." } else { $w1 })
        if (-not $okF -or $l1.Count -ne $(if ($er) { 2 } else { 1 }) -or (Get-TcM14 '4.0' 1) -ne 1 -or -not $lg.Contains($w1) -or -not $lg.Contains($w2)) { $r += "erreur de gw $er : « $lg »" }
        if ($er -and ([int]$script:LastCheck.Level -ne 3 -or [string]$script:LastCheck.Short -cne 'contrôle interrompu par une erreur gw ; 1 piste(s) du flux préparé non vérifiée(s) : 4.0' -or [string]$script:LastCheck.Map['1.1'] -cne 'bad')) { $r += "bilan court : « $($script:LastCheck.Short) », carte $($script:LastCheck.Map['1.1'])" }
    }
    Chk '7h6' ($r.Count -eq 0 -and @(Get-TmPatternFiles).Count -eq 0) "erreur de gw ou arret pendant la passe 1, avant la reecriture d une piste differente : elle n est pas dite non verifiee ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Chk '7h5' $false (Err $_) }
try {
    # 1.1 seule, differente, passe 1 interrompue. Avant sa reecriture (0 etape) : dite differente, avec le conseil de reecrire l image.
    # Une fois effacee puis reecrite depuis l image (2 etapes), sans relecture : sa mesure ne vaut plus, elle est non verifiee
    $r = @(); $fl = New-TcGood; $fl['1.1'] = $fM
    $w = @{ 'fr0' = @("Vérification du contenu : 11 piste(s) comparée(s) au flux que gw tire de l'image, 1 différente(s) : 1.1.", " ; contenu de 1 piste(s) encore différent de l'image : 1.1. Réécrivez l'image. (relu par ", 'contrôle interrompu par une erreur gw')
            'en0' = @('Content verification: 11 track(s) compared with the flux gw derives from the image, 1 different: 1.1.', '; content of 1 track(s) still different from the image: 1.1. Rewrite the image. (', $null)
            'fr2' = @("Vérification du contenu : 10 piste(s) comparée(s) au flux que gw tire de l'image, aucune différence ; 1 piste(s) du flux préparé non vérifiée(s).", " ; 1 piste(s) écrites par le flux préparé non vérifiées : 1.1. Réécrivez l'image. (relu par ", 'contrôle interrompu par une erreur gw ; 1 piste(s) du flux préparé non vérifiée(s) : 1.1')
            'en2' = @('Content verification: 10 track(s) compared with the flux gw derives from the image, no difference; 1 prepared flux track(s) not verified.', '; 1 track(s) written from the prepared flux not verified: 1.1. Rewrite the image. (', $null) }
    foreach ($lg in 'fr', 'en') { foreach ($n in 0, 2) { foreach ($er in $true, $false) {
        $script:TcState = @{}; Start-TcWrite $scP $fl $rfP; $rp = $script:Rep; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; [void](Invoke-TcPass $n)
        # gw simule ne note pas les ecritures dans EraseLog : fait ici, comme Read-GwOutput
        if ($n -eq 2) { $script:EraseLog.Written['1.1'] = $true }
        $okS = ([string]$rp.State['1.1'].Content -ceq 'diff' -and $rp.Pat.Flux.ContainsKey('1.1') -and [bool]$rp.Pat.Run -eq ($n -eq 2))
        $script:FkLog.Clear(); $script:Lang = $lg; Stop-WriteCheck -GwError:$er; $script:Lang = 'fr'; $j = $script:FkLog -join "`n"; $e = $w["$lg$n"]
        if (-not $okS) { $r += "$lg, $n, $er : etat de depart" }
        if ($er) {
            if (-not $j.Contains($e[0]) -or -not ([string]$script:LastCheck.Text).Contains($e[1]) -or ($e[2] -and [string]$script:LastCheck.Short -cne $e[2]) -or [int]$script:LastCheck.Level -ne 3 -or [string]$script:LastCheck.Map['1.1'] -cne 'bad') { $r += "$lg, $n, erreur : « $j » « $($script:LastCheck.Short) »" }
        } elseif (($j -match $rxP) -ne ($n -eq 2) -or ($j -match "diffère encore de l'image : 1\.1|still differs from the image: 1\.1") -ne ($n -eq 0)) { $r += "$lg, $n, arret : « $j »" }
    } } }
    Chk '7h7' ($r.Count -eq 0 -and @(Get-TmPatternFiles).Count -eq 0) "passe 1 interrompue, seule une piste differente : avant sa reecriture, differente et conseil de reecrire l image ; apres, non verifiee, et plus dite differente ; ecarts : $(if ($r.Count) { $r -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; Chk '7h7' $false (Err $_) }
$script:ContentOff = $null; $script:TcState = @{}

'--- 11 : constat a la relecture'
try {
    # Relecture par le lecteur qui ecrit : sa propre table ($dv) et la part $part du deplacement ecrit
    $dv = [double[]]@(1..27 | ForEach-Object { 1.5 * (((7 * $_) % 27) - 13) }); $kk = [int[]]$kI
    $cl = New-Object int[] $kk.Length; for ($i = 0; $i -lt $kk.Length; $i++) { $cl[$i] = [ScpPattern]::Cls27($kk[$(if ($i) { $i - 1 } else { $kk.Length - 1 })], $kk[$i], $kk[($i + 1) % $kk.Length]) }
    # $ph : decalage constant (ns), pour que l arrondi au pas de 25 ns du fichier change d une piste a l autre
    function New-TcShifted([double]$part, $w, [double]$ph = 0) {
        $n = $kk.Length; $b = New-Object byte[] (2 * $n); $p = 0.0; $prev = 0; $sum = 0
        for ($i = 0; $i -lt $n; $i++) { $p += $kk[$i] * $cel; $d = $dv[$cl[$i]]; if ($w) { $d += $part * $w[$i] }; if ($i -eq $n - 1) { $d = -$ph }
            $e = [int][math]::Floor(($p + $d + $ph) / 25 + 0.5); $v = $e - $prev; $prev = $e; $sum += $v; $b[2 * $i] = [byte][math]::Floor($v / 256); $b[2 * $i + 1] = [byte]($v % 256) }
        return @{ N = $n; B0 = $b; B1 = $b; D0 = $sum; D1 = $sum }
    }
    $script:TcState = @{}; $fl0 = @{}; $f0 = @(foreach ($j in 0..5) { New-TcShifted 0 $null (4 * $j) }); foreach ($k in $grK) { $fl0[$k] = $f0[[int]($k -split '\.')[0] % 6] }
    # Ecriture sans table, reglage coche : table de base
    Start-TcWrite $scG $fl0 $rfG 'coche'; $mm = $script:TargetWritePending; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
    $bs = $mm.Pat.Base; $gap = 999.0
    if ($bs -and $bs['0.0']) { $v = ConvertFrom-PatternNsText $bs['0.0']; $gap = 0.0; $o = 0.0; $cn = New-Object double[] 27; foreach ($x in $cl) { $cn[$x]++ }; for ($i = 0; $i -lt 27; $i++) { $o += $cn[$i] * $dv[$i] / $kk.Length }; for ($i = 0; $i -lt 27; $i++) { $gap = [math]::Max($gap, [math]::Abs($v[$i] - $dv[$i] + $o)) } }
    Chk '11a' ($bs -and (@($bs.Keys | Sort-Object) -join ',') -ceq '0.0,1.0' -and $gap -lt 2 -and @($script:FkLog | Where-Object { "$_".Contains('en part du déplacement') }).Count -eq 0) "ecriture sans table : table de base des zones « $(@($bs.Keys | Sort-Object) -join ',') », a $($gap.ToString('0.00')) ns de celle du lecteur ; aucune ligne"
    $b0 = @{}; foreach ($k in @($bs.Keys)) { $b0[$k] = $bs[$k] }
    # Ecriture avec la table, part 0,9
    $fMode = ${function:Set-TmModeSettings}
    function Set-TmModeSettings([string]$name) { . $fMode $name; if ($name -ceq 'valable' -and $script:TcBase) { $script:PatternTables['A>0|std'].Base = $script:TcBase } }
    $tb = [double[]]@(1..27 | ForEach-Object { 2.0 * ($_ - 14) }); $fl9 = @{}
    $fh = @{}; foreach ($h in 0, 1) { $ws = ([ScpPattern]::Shift($kk, 0, $tb, $script:PatternR[$h], $script:PatternA[$h], $script:PatternB[$h], 0.8)); $fh[$h] = @(foreach ($j in 0..5) { New-TcShifted 0.9 $ws (4 * $j) }) }
    foreach ($k in $grK) { $fl9[$k] = $fh[[int]($k -split '\.')[1]][[int]($k -split '\.')[0] % 6] }
    $ln = @{}
    foreach ($with in $true, $false) {
        $script:TcBase = $(if ($with) { $b0 } else { $null })
        Start-TcWrite $scG $fl9 $rfG; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis; $ln[$with] = @($script:FkLog | Where-Object { "$_".Contains('en part du déplacement') }); if ($with) { $lcB = $script:LastCheck; $lgB = @(Get-TmLog 'constat à la relecture') -join ' ' }
    }
    $bad = @(); $vals = @()
    foreach ($l in $ln[$true]) { $m = [regex]::Matches($l, '(\d)\|(\d) (-|\d+,\d+)'); if ($m.Count -ne 9) { $bad += "$($m.Count) couples" }; foreach ($x in $m) { $s = $x.Groups[3].Value; if ($s -cne '-') { $q = [double]::Parse($s); $vals += $q; if ([math]::Abs($q - 0.9) -gt 0.02) { $bad += $x.Value } } } }
    Chk '11b' ($ln[$true].Count -eq 2 -and $bad.Count -eq 0 -and $vals.Count -ge 12 -and $ln[$true][0].StartsWith('Table par motif, tête 0 : déplacement relu par le lecteur A, en part du déplacement écrit : 2|2 ') -and $ln[$true][0].EndsWith(' (constat, sans effet)') -and [int]$lcB.Level -eq 0 -and $lgB -ceq '') "part 0,9 retrouvee sur $($vals.Count) valeurs, sans effet sur le verdict ; ecarts : $(if ($bad.Count) { $bad -join ', ' } else { 'aucun' }) ; « $($ln[$true][0]) » $lgB"
    Chk '11c' ($ln[$false].Count -eq 0) "sans table de base : aucune ligne"
    # Fichier du flux prepare illisible au moment du constat : une ligne, ni constat ni effet sur le verdict
    $script:TcBase = $b0; Start-TcWrite $scG $fl9 $rfG; [void](Invoke-TcPass); $script:Rep.Pat.Hold.Dispose(); Remove-Item -LiteralPath $script:Rep.Pat.File -Force; Invoke-WriteCheckAnalysis
    $le = @(Get-TmLog 'Table par motif : constat à la relecture non fait ('); $script:TcBase = $null
    Chk '11e' ($le.Count -eq 1 -and $le[0].EndsWith(').') -and $le[0].Contains('motif-ecrit') -and @($script:FkLog | Where-Object { "$_".Contains('en part du déplacement') }).Count -eq 0 -and $null -eq $script:Rep -and [int]$script:LastCheck.Level -eq 0) "fichier du flux prepare absent au constat : $($le.Count) ligne, niveau $($script:LastCheck.Level)"
    Start-TcWrite $scG $fl0 $rfG 'decoche'; $mm = $script:TargetWritePending; [void](Invoke-TcPass); Invoke-WriteCheckAnalysis
    Chk '11d' (-not $mm.ContainsKey('Pat') -and @(Get-TmLog 'Table par motif').Count -eq 0) "reglage decoche : rien de calcule, rien au journal"
} catch { Chk '11' $false (Err $_) }
Clear-TmFiles

"=== bilan logic-table-motif-controle : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
