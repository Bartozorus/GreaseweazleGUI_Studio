param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 (D2) : tendance et « meilleure moyenne » de l onglet Qualite comparees seulement a une mesure de la meme
# disquette, par le meme lecteur, sur les memes pistes. Fichiers SCP fabriques ici (flux MFM synthetiques de deux
# « disquettes » de memes pistes et de contenus differents), lus par les vraies Read-ScpFile et Read-ScpTrackFlux ;
# empreinte par le vrai bloc C# ScpStats (030, copie tel quel : Fingerprint, Match).
#  QS1 Get-AlignDiskId : lecteur, pistes, piste et cellule de l empreinte, 8 blocs ; piste de niveau non nul, zone
#      instable, sans signal ou ecartee ($skip) laissee de cote ; aucune piste qui convient : pas d empreinte ;
#  QS2 Test-AlignSameDisk : meme fichier ; autre disquette aux memes pistes (empreinte non retrouvee) ; autre lecteur ;
#      une piste de moins ; sans empreinte de la premiere lecture : lecteur et pistes seulement ; seuil des trois quarts
#      (6 blocs sur 8 retrouves : meme disquette ; 5 sur 8 : non) ;
#  QS3 Set-AlignSeries : premiere mesure, meme serie, nouvelle serie (journal une fois, mesure precedente et meilleure
#      moyenne oubliees), puis serie continuee depuis la nouvelle premiere mesure ;
#  QS4 (statique) « Reinitialiser » (530) vide la serie ; Invoke-AlignAnalysis appelle Set-AlignSeries avant la meilleure
#      moyenne ; etat initial (040).
# Le branchement dans la vraie Invoke-AlignAnalysis et la carte : logic-qualite-asymetrie, cas V5. Cloture de l etape 1 :
# QS2 juge aussi une relecture imparfaite de la meme disquette (gigue de 10 % de la cellule et debut du tour
# decale de 37 intervalles ; en plus, 1 intervalle sur 2 000 change de classe) : meme serie. Non couvert : une disquette
# reelle usee relue deux fois (bruit reel inconnu), une lecture haute densite (jugement sur le lecteur et les pistes).
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$mods = Join-Path $Wt 'src\modules'
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
function Get-QsAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$cs = @((Get-QsAst (Join-Path $mods '030-csharp.ps1')).FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "instruction Add-Type ScpStats : $($cs.Count)" }
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine($cs[0].Extent.Text)
$a190 = Get-QsAst (Join-Path $mods '190-fn-qualite-alignement.ps1')
$f190 = @{}
foreach ($fd in $a190.FindAll({ param($x) $x -is $tFn }, $false)) {
    $f190[$fd.Name] = $fd
    if ($fd.Name -match '^(Read-Scp|Set-Scp|Get-Scp|Test-Scp|Find-Scp|Undo-Scp|Get-TrackMetrics$|Get-TrackScore$|Get-HealthLevel$|Get-AlignDiskId$|Test-AlignSameDisk$|Set-AlignSeries$)') { [void]$sb.AppendLine($fd.Extent.Text) }
}
foreach ($need in 'Get-AlignDiskId', 'Test-AlignSameDisk', 'Set-AlignSeries', 'Read-ScpTrackFlux', 'Read-ScpFile', 'Get-TrackMetrics') { if (-not $f190.ContainsKey($need)) { throw "fonction $need introuvable dans 190" } }
$fd = @((Get-QsAst (Join-Path $mods '150-fn-pistes-densite.ps1')).FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Format-TrackList' }, $false))
if ($fd.Count -ne 1) { throw "fonction Format-TrackList introuvable dans 150" }
[void]$sb.AppendLine($fd[0].Extent.Text)
$a040 = Get-QsAst (Join-Path $mods '040-etat-formats.ps1')
foreach ($st in $a040.EndBlock.Statements) {
    if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and ($st.Left.Extent.Text -like '$script:Scp*' -or $st.Left.Extent.Text -eq '$script:ScoreAsymK')) { [void]$sb.AppendLine($st.Extent.Text) }
}
$gen = Join-Path $here 'gen-qualite-serie.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$script:RLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:RLog.Add($text) }
. $gen
$script:JitterOk = 120.0; $script:JitterWatch = 250.0; $script:HealthErrOk = 2; $script:ScpPostFail = $null

# ---------------------------------------------------------------- SCP fabriques
# Tour : 500 intervalles de 2T au debut et a la fin (zone de l index), entre les deux 20 000 intervalles de 2T, 3T ou 4T
# (cellule 2 000 ns) d une suite de Park-Miller dont la graine fait la « disquette » et la piste ; memes trois tours
function New-QsRev([long]$seed, [int]$cell = 2000) {
    $nb = 500; $nd = 20000; $n = 2 * $nb + $nd
    $f = [int[]]::new($n)
    for ($i = 0; $i -lt $nb; $i++) { $f[$i] = 2 * $cell; $f[$n - 1 - $i] = 2 * $cell }
    [long]$x = $seed
    for ($i = 0; $i -lt $nd; $i++) { $x = ($x * 48271) % 2147483647; $f[$nb + $i] = $cell * (2 + [int]($x % 3)) }
    return , $f
}
function Write-QsScp([string]$path, $tracks, [int]$revs) {
    # SCP minimal (comme logic-qualite-raccord) : en-tete de 16 octets, table de 168 decalages, par piste « TRK », numero,
    # puis par tour duree (tics de 25 ns), nombre d intervalles et decalage des donnees ; mots de 16 bits, poids fort d abord
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 0x53; $hd[1] = 0x43; $hd[2] = 0x50; $hd[5] = [byte]$revs; $hd[8] = 0x01
    $bw.Write($hd)
    $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $offs[[int]$tn] = [int]$ms.Position
        $list = $tracks[$tn]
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
function New-QsDisk([string]$name, [long]$disk, [int]$nTracks) {
    $t = @{}
    for ($tn = 0; $tn -lt $nTracks; $tn++) { $r = New-QsRev ($disk * 1000 + 7 * $tn + 1); $t[$tn] = @($r, $r, $r) }
    $p = Join-Path $here $name; Write-QsScp $p $t 3; return $p
}
function New-QsReread([int[]]$rev, [int]$shift, [int]$flipEvery, [long]$seed, [int]$cell = 2000) {
    # Relecture fabriquee d un tour : debut decale de $shift intervalles, gigue uniforme de 10 % de la cellule au plus
    # (200 ns au plus, ecart type d environ 115 ns) sur chaque intervalle (suite de Park-Miller),
    # et, si $flipEvery > 0, un intervalle sur $flipEvery change de classe (une cellule de plus, ou de moins pour un 4T).
    # Une gigue de 10 % de chaque intervalle (800 ns sur un 4T) sortirait de la tolerance du classement (0,35 cellule,
    # ScpStats.Classes, 030) : intervalle hors classe, ce n est plus une relecture saine
    $n = $rev.Length; $g = [int[]]::new($n); [long]$x = $seed
    for ($i = 0; $i -lt $n; $i++) {
        $v = [int]$rev[($i + $shift) % $n]
        $x = ($x * 48271) % 2147483647
        $w = $v + [int]($cell * (($x % 201) - 100) / 1000.0)
        if ($flipEvery -gt 0 -and ($i % $flipEvery) -eq ($flipEvery - 1)) { if ($v -ge 4 * $cell) { $w = $v - $cell } else { $w = $v + $cell } }
        $g[$i] = $w
    }
    return , $g
}
function New-QsDiskReread([string]$name, [long]$disk, [int]$nTracks, [int]$shift, [int]$flipEvery) {
    $t = @{}
    for ($tn = 0; $tn -lt $nTracks; $tn++) { $r = New-QsReread (New-QsRev ($disk * 1000 + 7 * $tn + 1)) $shift $flipEvery (97 + $tn); $t[$tn] = @($r, $r, $r) }
    $p = Join-Path $here $name; Write-QsScp $p $t 3; return $p
}
function Get-QsMetrics($tracks) { $m = @{}; foreach ($tn in @($tracks.Keys)) { $m["$([math]::Floor($tn / 2)).$($tn % 2)"] = Get-TrackMetrics $tracks[$tn] }; return $m }
$pA = New-QsDisk 'disque-a.scp' 11 6; $pA2 = New-QsDisk 'disque-a-relu.scp' 11 6; $pB = New-QsDisk 'disque-b.scp' 23 6; $pA5 = New-QsDisk 'disque-a-5-pistes.scp' 11 5
$tA = Read-ScpFile $pA -IdxJoin; $mA = Get-QsMetrics $tA
$tB = Read-ScpFile $pB -IdxJoin; $mB = Get-QsMetrics $tB
$tA5 = Read-ScpFile $pA5 -IdxJoin; $mA5 = Get-QsMetrics $tA5

'--- QS1 : identite d une lecture (Get-AlignDiskId)'
$idA = Get-AlignDiskId $tA $pA 'ALPHA' $mA
$lv = (@($mA.Keys | Sort-Object | ForEach-Object { "$_=$($mA[$_].Level)" }) -join ' ')
Chk 'QS1a' ([string]$idA.Drive -ceq 'ALPHA' -and [string]$idA.Keys -ceq '0.0,0.1,1.0,1.1,2.0,2.1' -and [int]$idA.Tn -eq 0 -and [math]::Abs([double]$idA.Cell - 2000) -lt 50 -and @($idA.Fp).Count -eq 8) "lecteur $($idA.Drive), pistes $($idA.Keys), empreinte de la piste $($idA.Tn) (cellule $([math]::Round([double]$idA.Cell, 1)) ns, $(@($idA.Fp).Count) blocs) ; niveaux : $lv"
$mS = @{}; foreach ($k in $mA.Keys) { $mS[$k] = $mA[$k].Clone() }
$mS['0.0'].Level = 1; $mS['0.1'].Weak = $true; $mS['1.0'].NoSignal = $true
$idS = Get-AlignDiskId $tA $pA 'ALPHA' $mS @{ '1.1' = $true }
$mN = @{}; foreach ($k in $mA.Keys) { $mN[$k] = $mA[$k].Clone(); $mN[$k].Level = 2 }
$idN = Get-AlignDiskId $tA $pA 'ALPHA' $mN
$idX = Get-AlignDiskId $tA (Join-Path $here 'absent.scp') 'ALPHA' $mA
Chk 'QS1b' ([int]$idS.Tn -eq 4 -and @($idS.Fp).Count -eq 8 -and $null -eq $idN.Fp -and [int]$idN.Tn -eq -1 -and [string]$idN.Keys -ceq [string]$idA.Keys -and $null -eq $idX.Fp) "pistes 0.0 (niveau 1), 0.1 (zone instable), 1.0 (sans signal), 1.1 (ecartee) laissees de cote : empreinte de la piste $($idS.Tn) (4) ; toutes les pistes au niveau 2 : aucune empreinte, lecteur et pistes gardes ; flux illisible : aucune empreinte"

'--- QS2 : meme disquette (Test-AlignSameDisk)'
$idB = Get-AlignDiskId $tB $pB 'ALPHA' $mB
$idA5 = Get-AlignDiskId $tA5 $pA5 'ALPHA' $mA5
$idAb = Get-AlignDiskId $tA $pA2 'BETA' $mA
$hitB = [ScpStats]::Match((Read-ScpTrackFlux $pB 0), [double]$idA.Cell, [string[]]$idA.Fp)
$q2 = [ordered]@{}
$q2['meme fichier'] = (Test-AlignSameDisk $idA $idA $pA)
$q2['meme disquette relue'] = (Test-AlignSameDisk $idA (Get-AlignDiskId $tA $pA2 'ALPHA' $mA) $pA2)
$pAj = New-QsDiskReread 'disque-a-relu-gigue.scp' 11 6 37 0; $tAj = Read-ScpFile $pAj -IdxJoin
$pAf = New-QsDiskReread 'disque-a-relu-classes.scp' 11 6 37 2000; $tAf = Read-ScpFile $pAf -IdxJoin
$hitJ = [ScpStats]::Match((Read-ScpTrackFlux $pAj ([int]$idA.Tn)), [double]$idA.Cell, [string[]]$idA.Fp)
$hitF = [ScpStats]::Match((Read-ScpTrackFlux $pAf ([int]$idA.Tn)), [double]$idA.Cell, [string[]]$idA.Fp)
$q2['relue avec gigue de 10 % de la cellule et debut decale'] = (Test-AlignSameDisk $idA (Get-AlignDiskId $tAj $pAj 'ALPHA' (Get-QsMetrics $tAj)) $pAj)
$q2['relue avec 1 intervalle sur 2 000 change de classe'] = (Test-AlignSameDisk $idA (Get-AlignDiskId $tAf $pAf 'ALPHA' (Get-QsMetrics $tAf)) $pAf)
$q2['autre disquette, memes pistes'] = (-not (Test-AlignSameDisk $idA $idB $pB) -and $hitB -lt 6)
$q2['autre lecteur'] = (-not (Test-AlignSameDisk $idA $idAb $pA2))
$q2['une piste de moins'] = (-not (Test-AlignSameDisk $idA $idA5 $pA5))
$q2['sans empreinte de la premiere : lecteur et pistes'] = ((Test-AlignSameDisk $idN $idB $pB) -and -not (Test-AlignSameDisk $idN $idA5 $pA5))
$q2['sans precedente'] = (-not (Test-AlignSameDisk $null $idA $pA))
$fake = 'z' * 64
$id6 = @{ Drive = 'ALPHA'; Keys = $idA.Keys; Tn = $idA.Tn; Cell = $idA.Cell; Fp = [string[]](@($idA.Fp[0..5]) + @($fake, $fake)) }
$id5 = @{ Drive = 'ALPHA'; Keys = $idA.Keys; Tn = $idA.Tn; Cell = $idA.Cell; Fp = [string[]](@($idA.Fp[0..4]) + @($fake, $fake, $fake)) }
$q2['6 blocs sur 8 : meme disquette'] = (Test-AlignSameDisk $id6 $idA $pA)
$q2['5 blocs sur 8 : non'] = (-not (Test-AlignSameDisk $id5 $idA $pA))
$q2Bad = @($q2.Keys | Where-Object { -not $q2[$_] })
Chk 'QS2' ($q2Bad.Count -eq 0) "$(@($q2.Keys) -join ' ; ') (empreinte de A retrouvee $hitB fois sur 8 dans B, $hitJ dans la relecture avec gigue, $hitF dans celle aux classes changees) ; ecarts : $(if ($q2Bad.Count) { $q2Bad -join ', ' } else { 'aucun' })"

'--- QS3 : serie (Set-AlignSeries)'
$kNc = 'Mesure : disquette, pistes ou lecteur différents de la mesure précédente ; tendance et meilleure moyenne repartent de cette mesure.'
$script:AlignDisk = $null; $script:AlignPrev = $null; $script:AlignBest = @{}; $script:RLog.Clear()
$s1 = Set-AlignSeries $idA $pA; $script:AlignPrev = 80; $script:AlignBest = @{ '_global' = 75 }
$s2 = Set-AlignSeries (Get-AlignDiskId $tA $pA2 'ALPHA' $mA) $pA2; $keep2 = ($script:AlignPrev -eq 80 -and $script:AlignBest['_global'] -eq 75 -and [string]$script:AlignDisk.Keys -ceq [string]$idA.Keys)
$s3 = Set-AlignSeries $idB $pB; $reset3 = ($null -eq $script:AlignPrev -and $script:AlignBest.Count -eq 0 -and [object]::ReferenceEquals($script:AlignDisk, $idB))
$script:AlignPrev = 90
$s4 = Set-AlignSeries (Get-AlignDiskId $tB $pB 'ALPHA' $mB) $pB
$s5 = Set-AlignSeries $idA $pA
$nLog = @($script:RLog | Where-Object { $_ -ceq $kNc }).Count
$script:Lang = 'en'; $en = T $kNc; $script:Lang = 'fr'
Chk 'QS3' (-not $s1 -and -not $s2 -and $keep2 -and $s3 -and $reset3 -and -not $s4 -and $s5 -and $nLog -eq 2 -and $script:RLog.Count -eq 2 -and $en -ceq 'Measurement: disk, tracks or drive differ from the previous measurement; trend and best average restart from this measurement.') "premiere mesure : serie ouverte ($s1) ; meme disquette relue : serie gardee ($s2, mesure precedente et meilleure moyenne gardees $keep2) ; autre disquette : nouvelle serie ($s3, oubli $reset3) ; relue : gardee ($s4) ; retour a A : nouvelle serie ($s5) ; $nLog ligne(s) de journal ; anglais"

# QS5 (12.15, etape 12p) : reglage du lecteur et mesure continue (-DriveOnly) : lecteur et pistes seulement
$script:AlignDisk = $idA; $script:AlignPrev = 80; $script:AlignBest = @{ '_global' = 75 }; $script:RLog.Clear()
$d1 = Set-AlignSeries $idB $pB -DriveOnly; $k1 = ($script:AlignPrev -eq 80 -and [object]::ReferenceEquals($script:AlignDisk, $idA) -and $script:RLog.Count -eq 0)
$d2 = Set-AlignSeries $idAb $pA2 -DriveOnly; $script:AlignDisk = $idA; $d3 = Set-AlignSeries $idA5 $pA5 -DriveOnly
$script:AlignDisk = $idA; $d4 = Set-AlignSeries $idB $pB
$call5 = [string]$f190['Invoke-AlignAnalysis'].Extent.Text
Chk 'QS5' (-not $d1 -and $k1 -and $d2 -and $d3 -and $d4 -and $call5.Contains('$script:AlignTmp -DriveOnly:([bool]($script:AlignLoop -or ($chkAlGuide -and $chkAlGuide.Checked))))')) "reglage du lecteur, mesure continue : contenu non retrouve, serie gardee ($d1), sans ligne de journal ; autre lecteur ($d2) ou autres pistes ($d3) : nouvelle serie ; hors de ces modes : nouvelle serie ($d4)"
# QS6 (12.15, etape 12p) : premiere mesure sans empreinte : la serie prend celle de la premiere mesure qui en a une
$script:AlignDisk = $null; $script:AlignPrev = $null; $script:AlignBest = @{}; $script:RLog.Clear()
$n1 = Set-AlignSeries $idN $pA; $script:AlignPrev = 80
$n2 = Set-AlignSeries $idN $pA; $k2 = [object]::ReferenceEquals($script:AlignDisk, $idN)
$n3 = Set-AlignSeries $idA $pA; $k3 = ($script:AlignPrev -eq 80 -and [object]::ReferenceEquals($script:AlignDisk, $idA))
$n4 = Set-AlignSeries $idN $pA2; $k4 = [object]::ReferenceEquals($script:AlignDisk, $idA)
$n5 = Set-AlignSeries $idB $pB
Chk 'QS6' (-not $n1 -and -not $n2 -and $k2 -and -not $n3 -and $k3 -and -not $n4 -and $k4 -and $n5 -and $script:RLog.Count -eq 1) "premiere mesure sans empreinte ($n1), relue sans ($n2), puis avec : serie gardee ($n3) et reconnue par elle ($k3) ; empreinte gardee ensuite ($k4) ; autre disquette : nouvelle serie ($n5)"

'--- QS4 : branchement (statique)'
$iaa = [string]$f190['Invoke-AlignAnalysis'].Extent.Text
$i1 = $iaa.IndexOf('Set-AlignSeries (Get-AlignDiskId $tracks $script:AlignTmp $drvM $amk'); $i2 = $iaa.IndexOf("if (-not `$script:AlignBest.ContainsKey('_global')")
$s530 = [System.IO.File]::ReadAllText((Join-Path $mods '530-ui-onglets-techniques.ps1'), [System.Text.Encoding]::UTF8)
$s040 = [System.IO.File]::ReadAllText((Join-Path $mods '040-etat-formats.ps1'), [System.Text.Encoding]::UTF8)
Chk 'QS4' ($i1 -gt 0 -and $i2 -gt $i1 -and $iaa.Contains('if ($noCmp) { $trend = (T ''   sans comparaison (autre disquette, autres pistes ou autre lecteur)''); $res.NoCmp = $true }') -and $s530 -match '(?m)^\s*\$script:AlignDisk = \$null' -and $s040 -match '(?m)^\$script:AlignDisk\s+= \$null') "Invoke-AlignAnalysis : serie jugee avant la meilleure moyenne, « sans comparaison » ; « Reinitialiser » (530) et etat initial (040) : serie vide"

$nk = if ($script:Fail) { " ; non conformes : $($script:FailIds -join ', ')" } else { '' }
"=== bilan logic-qualite-serie : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
