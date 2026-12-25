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

# QS5 (12.15, etape 12p) : reglage du lecteur et mesure continue (-DriveOnly) : lecteur et pistes seulement ; condition : QS7
$script:AlignDisk = $idA; $script:AlignPrev = 80; $script:AlignBest = @{ '_global' = 75 }; $script:RLog.Clear()
$d1 = Set-AlignSeries $idB $pB -DriveOnly; $k1 = ($script:AlignPrev -eq 80 -and [object]::ReferenceEquals($script:AlignDisk, $idA) -and $script:RLog.Count -eq 0)
$d2 = Set-AlignSeries $idAb $pA2 -DriveOnly; $script:AlignDisk = $idA; $d3 = Set-AlignSeries $idA5 $pA5 -DriveOnly
$script:AlignDisk = $idA; $d4 = Set-AlignSeries $idB $pB
$call5 = [string]$f190['Invoke-AlignAnalysis'].Extent.Text
Chk 'QS5' (-not $d1 -and $k1 -and $d2 -and $d3 -and $d4 -and $call5.Contains('$script:AlignTmp -DriveOnly:([bool](($script:AlignLoop -and -not $script:AlignFresh) -or ($chkAlGuide -and $chkAlGuide.Checked))) -metrics $amk)')) "reglage du lecteur, mesure continue : contenu non retrouve, serie gardee ($d1), sans ligne de journal ; autre lecteur ($d2) ou autres pistes ($d3) : nouvelle serie ; hors de ces modes : nouvelle serie ($d4)"
# QS6 (12.15, etape 12p) : premiere mesure sans empreinte : la serie prend celle de la premiere mesure qui en a une
$script:AlignDisk = $null; $script:AlignPrev = $null; $script:AlignBest = @{}; $script:RLog.Clear()
$n1 = Set-AlignSeries $idN $pA; $script:AlignPrev = 80
$n2 = Set-AlignSeries $idN $pA; $k2 = [object]::ReferenceEquals($script:AlignDisk, $idN)
$n3 = Set-AlignSeries $idA $pA; $k3 = ($script:AlignPrev -eq 80 -and [object]::ReferenceEquals($script:AlignDisk, $idA))
$n4 = Set-AlignSeries $idN $pA2; $k4 = [object]::ReferenceEquals($script:AlignDisk, $idA)
$n5 = Set-AlignSeries $idB $pB
Chk 'QS6' (-not $n1 -and -not $n2 -and $k2 -and -not $n3 -and $k3 -and -not $n4 -and $k4 -and $n5 -and $script:RLog.Count -eq 1) "premiere mesure sans empreinte ($n1), relue sans ($n2), puis avec : serie gardee ($n3) et reconnue par elle ($k3) ; empreinte gardee ensuite ($k4) ; autre disquette : nouvelle serie ($n5)"

# QS7 (etape 12q) : vraie condition de -DriveOnly dans Invoke-AlignAnalysis : premiere passe exploitable d une mesure continue
# (AlignFresh, pose au clic, 530, oublie une fois la serie jugee : une passe sans aucune piste ne le consomme pas) jugee aussi
# sur l empreinte (disquette changee depuis la mesure precedente : nouvelle serie) ; passes suivantes et mode guide sans
# piste jugee (sans -metrics) : lecteur et pistes seulement ; mesure simple : empreinte
$b7 = @(); $ca7 = @($f190['Invoke-AlignAnalysis'].FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Set-AlignSeries' }, $true))
$pa7 = @($(if ($ca7.Count -eq 1) { $ca7[0].CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.CommandParameterAst] -and $_.ParameterName -eq 'DriveOnly' } }))
if ($pa7.Count -ne 1) { $b7 += 'condition introuvable' }
else {
    $gen7 = Join-Path $here 'gen-qualite-serie-guide.ps1'; [System.IO.File]::WriteAllText($gen7, 'function Get-QsDriveOnly { return ' + $pa7[0].Argument.Extent.Text + ' }', (New-Object System.Text.UTF8Encoding($true))); . $gen7
    foreach ($c in @(@{ N = 'mesure simple'; L = $false; P = 0; F = $true; G = $false; W = $true }, @{ N = 'continue, premiere passe'; L = $true; P = 1; F = $true; G = $false; W = $true }, @{ N = 'continue, deuxieme passe, premiere jugee'; L = $true; P = 2; F = $true; G = $false; W = $true },
                     @{ N = 'continue, deuxieme passe'; L = $true; P = 2; F = $false; G = $false; W = $false }, @{ N = 'guide'; L = $false; P = 0; F = $true; G = $true; W = $false }, @{ N = 'guide et continue, premiere passe'; L = $true; P = 1; F = $true; G = $true; W = $false })) {
        $script:AlignLoop = $c.L; $script:QualView = @{ Pass = $c.P }; $script:AlignFresh = $c.F; $chkAlGuide = New-Object PSObject -Property @{ Checked = $c.G }
        foreach ($d in 'autre', 'meme') {
            $script:AlignDisk = $idA; $script:AlignPrev = 80; $script:AlignBest = @{ '_global' = 75 }; $script:RLog.Clear(); $w7 = ($c.W -and $d -ceq 'autre')
            $r7 = if ($d -ceq 'autre') { Set-AlignSeries $idB $pB -DriveOnly:(Get-QsDriveOnly) } else { Set-AlignSeries (Get-AlignDiskId $tAj $pAj 'ALPHA' (Get-QsMetrics $tAj)) $pAj -DriveOnly:(Get-QsDriveOnly) }
            if ([bool]$r7 -ne $w7 -or ($null -eq $script:AlignPrev) -ne $w7 -or $script:RLog.Count -ne [int]$w7) { $b7 += "$($c.N), $d disquette : $r7" }
        }
        if ($c.N -ceq 'continue, premiere passe') {        # la serie rouverte tient aux passes suivantes
            $script:AlignDisk = $idA; $null = Set-AlignSeries $idB $pB -DriveOnly:(Get-QsDriveOnly); $script:QualView.Pass = 2; $script:AlignFresh = $false; if ((Set-AlignSeries $idB $pB -DriveOnly:(Get-QsDriveOnly)) -or -not [object]::ReferenceEquals($script:AlignDisk, $idB)) { $b7 += 'suite de la nouvelle serie' }
        }
    }
    # Etape 12r (N7b) : la MEME disquette devenue illisible (flux sans structure, aucune piste saine, donc aucune empreinte) :
    # serie gardee dans tous les modes. Cas voisins : disquette saine
    # mais sans empreinte (cellule de 2 400 ns) : autre disquette hors du guide (N7) ; haute densite (jamais saine pour cette
    # mesure : intervalles hors classe), piste de l empreinte seule mal lue, lecture illisible sans metriques : serie gardee
    $rN = [int[]]::new(20000); [long]$xN = 4321; for ($i = 0; $i -lt $rN.Length; $i++) { $xN = ($xN * 48271) % 2147483647; $rN[$i] = 2500 + [int]($xN % 7000) }
    $tU = @{}; $tH = @{}; $tD = @{}; for ($tn = 0; $tn -lt 6; $tn++) { $tU[$tn] = @($rN, $rN, $rN); $rH = New-QsRev (31000 + 7 * $tn + 1) 2400; $tH[$tn] = @($rH, $rH, $rH); $rD = New-QsRev (31000 + 7 * $tn + 1) 1000; $tD[$tn] = @($rD, $rD, $rD) }
    $pU = Join-Path $here 'disque-a-illisible.scp'; Write-QsScp $pU $tU 3; $tkU = Read-ScpFile $pU -IdxJoin; $mU = Get-QsMetrics $tkU; $idU = Get-AlignDiskId $tkU $pU 'ALPHA' $mU
    $pH = Join-Path $here 'disque-2400.scp'; Write-QsScp $pH $tH 3; $tkH = Read-ScpFile $pH -IdxJoin; $mH = Get-QsMetrics $tkH; $idH = Get-AlignDiskId $tkH $pH 'ALPHA' $mH
    $pD = Join-Path $here 'disque-hd.scp'; Write-QsScp $pD $tD 3; $tkD = Read-ScpFile $pD -IdxJoin; $mD = Get-QsMetrics $tkD; $idD = Get-AlignDiskId $tkD $pD 'ALPHA' $mD
    if (@($idU.Fp | Where-Object { $_ }).Count -or @($idD.Fp | Where-Object { $_ }).Count -or [string]$idD.Keys -cne [string]$idA.Keys -or [int]$mD['0.0'].Level -eq 0 -or @($idH.Fp | Where-Object { $_ }).Count -or [string]$idU.Keys -cne [string]$idA.Keys -or [string]$idH.Keys -cne [string]$idA.Keys -or [int]$mH['0.0'].Level -ne 0 -or $mH['0.0'].NoSignal -or
        @($mU.Keys | Where-Object { -not $mU[$_].Bad -and -not $mU[$_].NoSignal -and [int]$mU[$_].Level -eq 0 }).Count) { $b7 += "lectures sans empreinte mal fabriquees : sans empreinte, niveau $($mH['0.0'].Level), hors classe $($mH['0.0'].Ooc), trous $($mH['0.0'].Dr), cellule $($mH['0.0'].Cell), jitter $($mH['0.0'].J), sans signal $($mH['0.0'].NoSignal) ; illisible : niveau $($mU['0.0'].Level), $($idU.Keys), $($idH.Keys)" }
    $mP = @{}; foreach ($k in $mH.Keys) { $mP[$k] = $mH[$k].Clone() }; $mP['0.0'].Level = 2
    foreach ($c in @(@{ N = 'simple'; L = $false; F = $true; G = $false; W = $true }, @{ N = 'continue, premiere passe'; L = $true; F = $true; G = $false; W = $true }, @{ N = 'continue, deuxieme passe'; L = $true; F = $false; G = $false; W = $false }, @{ N = 'guide'; L = $false; F = $true; G = $true; W = $false })) {
        $script:AlignLoop = $c.L; $script:QualView = @{ Pass = 1 }; $script:AlignFresh = $c.F; $chkAlGuide = New-Object PSObject -Property @{ Checked = $c.G }
        foreach ($d in @(@{ N = 'illisible'; I = $idU; P = $pU; M = $mU; W = $false }, @{ N = 'saine sans empreinte'; I = $idH; P = $pH; M = $mH; W = $c.W }, @{ N = 'haute densite'; I = $idD; P = $pD; M = $mD; W = $false }, @{ N = 'piste de l empreinte mal lue'; I = $idH; P = $pH; M = $mP; W = $false }, @{ N = 'illisible, sans metriques'; I = $idU; P = $pU; M = $null; W = $false })) {
            $script:AlignDisk = $idA; $script:AlignPrev = 80; $script:AlignBest = @{ '_global' = 75 }; $script:RLog.Clear()
            $r7 = Set-AlignSeries $d.I $d.P -DriveOnly:(Get-QsDriveOnly) -metrics $d.M
            if ([bool]$r7 -ne $d.W -or ($null -eq $script:AlignPrev) -ne $d.W -or $script:RLog.Count -ne [int]$d.W -or [object]::ReferenceEquals($script:AlignDisk, $idA) -eq $d.W) { $b7 += "N7b $($c.N), $($d.N) : $r7" }
        }
    }
    # Meme disquette dont seule la piste de l empreinte est devenue mauvaise (niveau 2, sans signal, instable, illisible), les autres
    # saines : la lecture a une empreinte, prise sur une autre piste ; serie gardee dans tous les modes. Fichier de B : l empreinte
    # de la serie n y est pas, comme sur une piste devenue mauvaise
    foreach ($q in 'Level', 'NoSignal', 'Weak', 'Bad') {
        $mQ = @{}; foreach ($k in $mA.Keys) { $mQ[$k] = $mA[$k].Clone() }; $mQ['0.0'][$q] = $(if ($q -ceq 'Level') { 2 } else { $true })
        $idQ = Get-AlignDiskId $tB $pB 'ALPHA' $mQ; if ([int]$idQ.Tn -le 0 -or -not @($idQ.Fp | Where-Object { $_ }).Count) { $b7 += "N7c $q : empreinte de la piste $($idQ.Tn)" }
        foreach ($g in $false, $true) { $script:AlignDisk = $idA; $script:AlignPrev = 80; $script:RLog.Clear(); if ((Set-AlignSeries $idQ $pB -DriveOnly:$g -metrics $mQ) -or $script:AlignPrev -ne 80 -or $script:RLog.Count) { $b7 += "N7c $q, reglage $g : autre disquette" } }
    }
    # Autre disquette, sa piste de l empreinte saine : reconnue, metriques donnees
    $script:AlignDisk = $idA; if (-not (Set-AlignSeries $idB $pB -metrics $mB)) { $b7 += 'N7c, autre disquette saine' }
    # Apres la lecture illisible, une autre disquette lisible est toujours reconnue (l empreinte de la serie est restee)
    $script:AlignLoop = $false; $script:AlignFresh = $true; $chkAlGuide = $null; $script:AlignDisk = $idA
    if ((Set-AlignSeries $idU $pU -metrics $mU) -or -not (Set-AlignSeries $idB $pB -metrics $mB)) { $b7 += 'N7b, autre disquette ensuite' }
}
Chk 'QS7' ($b7.Count -eq 0) "disquette changee avant une mesure continue : reconnue a la premiere passe, comme par une mesure simple ; meme disquette mal relue, ou devenue illisible : serie gardee ; passes suivantes et mode guide : lecteur et pistes seulement ; ecarts : $(if ($b7.Count) { $b7 -join ' // ' } else { 'aucun' })"

# QS8 (etape 12q) : disquette changee pendant une mesure continue ou en mode guide (-DriveOnly avec les metriques) : pistes
# AmigaDOS fabriquees (generateur de logic-alignement-assistant, donnees tirees de la « disquette ») ; nouvelle serie quand la
# piste de l empreinte est saine et porte les en-tetes demandes ; gigue, tete decalee d un cylindre, piste mauvaise : gardee
try {
    $sb8 = New-Object System.Text.StringBuilder; $n8 = 0; $o8 = '$pay[$i] = ($i * 7 + $s * 13 + $track * 3) % 256'
    foreach ($fd in (Get-QsAst (Join-Path $Wt 'tests/logic-alignement-assistant.ps1')).FindAll({ param($x) $x -is $tFn -and @('Add-AaRaw', 'Add-AaBits', 'Add-AaBytes', 'Add-AaLongOE', 'New-AaAmigaCells', 'ConvertTo-AaFlux') -contains $x.Name }, $false)) {
        $n8++; $x8 = $fd.Extent.Text; if ($fd.Name -ceq 'New-AaAmigaCells') { if (-not $x8.Contains($o8)) { throw 'donnees du generateur introuvables' }; $x8 = $x8.Replace($o8, '$script:AaX = ($script:AaX * 48271) % 2147483647; $pay[$i] = [int]($script:AaX % 256)') }
        [void]$sb8.AppendLine($x8)
    }
    foreach ($fd in (Get-QsAst (Join-Path $mods '196-fn-alignement-assistant.ps1')).FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Get-AlignTrackId' }, $false)) { $n8++; [void]$sb8.AppendLine($fd.Extent.Text) }
    foreach ($st in $a040.EndBlock.Statements) { if ($st.Extent.Text -match '^\$script:Align(IdMin|IdShare)\s*= ') { $n8++; [void]$sb8.AppendLine($st.Extent.Text) } }
    if ($n8 -ne 9) { throw "$n8 definitions sur 9" }
    $gen8 = Join-Path $here 'gen-qualite-serie-entetes.ps1'; [System.IO.File]::WriteAllText($gen8, $sb8.ToString(), (New-Object System.Text.UTF8Encoding($true))); . $gen8
    function New-Qs8([string]$name, [long]$disk, [int]$off, [int]$jit) {
        $t = @{}; foreach ($tn in 0..3) { $trk = $tn + 2 * $off; [long]$script:AaX = $disk * 1000 + 7 * $trk + 1; $f = [int[]](ConvertTo-AaFlux (New-AaAmigaCells $trk 11 512) 2000 $jit 25); $t[$tn] = @($f, $f, $f) }
        $p = Join-Path $here $name; Write-QsScp $p $t 3; return $p
    }
    $b8 = @(); $p8 = New-Qs8 'qs8-a.scp' 11 0 0; $t8 = Read-ScpFile $p8 -IdxJoin; $id8 = Get-AlignDiskId $t8 $p8 'ALPHA' (Get-QsMetrics $t8); $k8 = "$([int][math]::Floor($id8.Tn / 2)).$($id8.Tn % 2)"
    foreach ($c in @(@{ N = 'meme disquette, gigue'; D = 11; O = 0; J = 150; W = $false }, @{ N = 'autre disquette'; D = 23; O = 0; J = 0; W = $true }, @{ N = 'autre disquette, gigue'; D = 23; O = 0; J = 150; W = $true }, @{ N = 'meme disquette, tete decalee d un cylindre'; D = 11; O = 1; J = 0; W = $false },
                     @{ N = 'autre disquette, piste mauvaise'; D = 23; O = 0; J = 0; W = $false; Bad = $true }, @{ N = 'autre disquette, sans metriques'; D = 23; O = 0; J = 0; W = $false; No = $true })) {
        $p = New-Qs8 'qs8-x.scp' $c.D $c.O $c.J; $t = Read-ScpFile $p -IdxJoin; $m = Get-QsMetrics $t; $idc = Get-AlignDiskId $t $p 'ALPHA' $m
        if ([int]$m[$k8].Level -ne 0) { $b8 += "$($c.N) : piste de niveau $($m[$k8].Level)" }
        if ($c.Bad) { $m[$k8].Level = 1 }
        $script:AlignDisk = $id8; $script:AlignPrev = 80; $script:AlignBest = @{ '_global' = 75 }; $script:AlPosScores = @{ 1 = 70 }; $script:RLog.Clear()
        $r8 = if ($c.No) { Set-AlignSeries $idc $p -DriveOnly } else { Set-AlignSeries $idc $p -DriveOnly -metrics $m }
        if ([bool]$r8 -ne $c.W -or ($null -eq $script:AlignPrev) -ne $c.W -or $script:AlPosScores.Count -ne [int](-not $c.W) -or $script:RLog.Count -ne [int]$c.W) { $b8 += "$($c.N) : $r8" }
    }
    Chk 'QS8' ($b8.Count -eq 0) "disquette changee pendant une mesure continue ou en mode guide : reconnue sur une piste saine aux en-tetes attendus, scores du guide oublies ; relue avec gigue, tete decalee, piste mauvaise ou sans jugement : serie gardee ; ecarts : $(if ($b8.Count) { $b8 -join ' // ' } else { 'aucun' })"
} catch { Chk 'QS8' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- QS4 : branchement (statique)'
$iaa = [string]$f190['Invoke-AlignAnalysis'].Extent.Text
$i1 = $iaa.IndexOf('Set-AlignSeries (Get-AlignDiskId $tracks $script:AlignTmp $drvM $amk'); $i2 = $iaa.IndexOf("if (-not `$script:AlignBest.ContainsKey('_global')")
$s530 = [System.IO.File]::ReadAllText((Join-Path $mods '530-ui-onglets-techniques.ps1'), [System.Text.Encoding]::UTF8)
$s040 = [System.IO.File]::ReadAllText((Join-Path $mods '040-etat-formats.ps1'), [System.Text.Encoding]::UTF8)
Chk 'QS4' ($i1 -gt 0 -and $i2 -gt $i1 -and $iaa.Contains('if ($noCmp) { $trend = (T ''   sans comparaison (autre disquette, autres pistes ou autre lecteur)''); $res.NoCmp = $true }') -and $s530 -match '(?m)^\s*\$script:AlignDisk = \$null' -and $s040 -match '(?m)^\$script:AlignDisk\s+= \$null' -and $iaa -match '-metrics \$amk\) \} catch \{ \$noCmp = \$false \}\r?\n\s*\$script:AlignFresh = \$false' -and $s530 -match '(?m)^\s*\$script:AlignFresh = \$true' -and $s040 -match '(?m)^\$script:AlignFresh\s+= \$false') "Invoke-AlignAnalysis : serie jugee avant la meilleure moyenne, « sans comparaison » ; « Reinitialiser » (530) et etat initial (040) : serie vide"

$nk = if ($script:Fail) { " ; non conformes : $($script:FailIds -join ', ')" } else { '' }
"=== bilan logic-qualite-serie : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
