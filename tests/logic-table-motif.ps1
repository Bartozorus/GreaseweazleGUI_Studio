param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3 (étape 12, table par motif) : calcul du flux préparé et de son apprentissage, classe ScpPattern du bloc C# de
# 030, sur des pistes fabriquées. Les nombres attendus de 1 à 3c et 5 viennent des outils Python de l'essai matériel, pas de
# ce code ; tolérance de 0,001 ns sur les déplacements.
#  C0  constantes de 040 (valeurs figées ; vitesse et balayages égaux à ceux du calcul compilé)
#  R   piste F (motif de 10 intervalles répété 3 450 fois, 100 050 cellules) relue d'un flux de référence à 25 ns
#  1   dose 0, sans table ; 2 dose 50 : règle de gw ; 3a table d'une classe, terme du précédent ; 3b avec le terme du
#      suivant ; 3c table de 27 valeurs, dosage 0,8, dose 50, bord du tour (3c2 avec le terme du suivant, 3c4 sans) ; 3d classe
#      exclue (NaN) ; 3e dose hors de la borne de la table
#  4   bornes et refus : max, min, sum, dev, p0, k, self ; juste sous et juste au-dessus de chaque borne
#  5   raccord hors index ; référence à un seul tour ; tours absents ou vides ; 5b fichier relu par les fonctions de 192,
#      somme de contrôle, en-tête ; pistes refusées, aucune piste, piste en double ; 5d BuildAll égal à Build
#  8   apprentissage : table injectée dans un flux pseudo-aléatoire (graine 1, 12 pistes, 35 000 intervalles) retrouvée,
#      sans bruit puis avec 40 ns ; 8b flux écrit avec cette table à 0,8 : même table une fois le déplacement obtenu retiré,
#      aussi avec une dose de plus ; 8d tours, classes lues, entrées sans données ; 8e niveaux de piste alignés (Merge) ;
#      8f réponse constatée (Response) ; 8g classe absente d'une piste, de valeur NaN (0/0) : sans effet sur 8e et 8f
# Aucun gw, aucune fenêtre. Non couvert : captures réelles et fichiers de l'essai matériel (contre-épreuve hors dépôt),
# choix des pistes, écriture, contrôle, mémoire et réglage.
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Get-PmAst([string]$name) {
    $tk = $null; $er = $null
    $x = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $mods $name), [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $name : $(@($er)[0].Message)" }
    return $x
}
$ast = Get-PmAst '030-csharp.ps1'
$cs = @($ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$code = New-Object System.Text.StringBuilder
[void]$code.AppendLine($cs[0].Extent.Text)
$a192 = Get-PmAst '192-fn-marge-flux.ps1'
foreach ($n in 'Get-ScpRevTable', 'Read-ScpTrackRevs', 'Get-ScpByteSum', 'Get-ScpExtBlock') {
    $f = @($a192.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $n }, $true))
    if ($f.Count -ne 1) { throw "fonction $n : $($f.Count)" }
    [void]$code.AppendLine($f[0].Extent.Text)
}
$nCst = 0
foreach ($st in @((Get-PmAst '040-etat-formats.ps1').FindAll({ param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] -and $x.Left.Extent.Text -like '$script:Pattern*' }, $true))) { [void]$code.AppendLine($st.Extent.Text); $nCst++ }
$gen = Join-Path $here 'gen-table-motif.ps1'
[System.IO.File]::WriteAllText($gen, $code.ToString(), (New-Object System.Text.UTF8Encoding($true)))
. $gen
"logic-table-motif : $Wt ; $($PSVersionTable.PSEdition) $($PSVersionTable.PSVersion)"

$inv = [System.Globalization.CultureInfo]::InvariantCulture
function Format-Pm($v, [string]$f = '0.###') { return (@($v | ForEach-Object { ([double]$_).ToString($f, $inv) }) -join ' ; ') }
function Test-PmNear($got, $want, [double]$tol) {
    $g = @($got); $w = @($want); if ($g.Count -ne $w.Count) { return $false }
    for ($i = 0; $i -lt $g.Count; $i++) { if (-not ([math]::Abs([double]$g[$i] - [double]$w[$i]) -le $tol)) { return $false } }
    return $true
}

# --- C0 : constantes -----------------------------------------------------------------------------------------------------
$c0 = [ordered]@{ PatternQ = 0.8; PatternMaxNs = 140; PatternMinNs = 3200; PatternSpeed = 4; PatternSweeps = 6; PatternMinTracks = 6; PatternMinTracksHead = 24; PatternMinCls = 500
    PatternStepNs = 30; PatternMin34 = 300; PatternMaxBad = 8; PatternDevNs = 26; PatternRefWaitMs = 60000
    PatternTabMaxNs = 200; PatternRMin = 0.4; PatternRMax = 1.6 }   # lot 2 : bornes de la table lue dans la configuration
$cBad = @(foreach ($k in $c0.Keys) { $v = Get-Variable -Scope Script -Name $k -ValueOnly -ErrorAction SilentlyContinue; if ($null -eq $v -or [double]$v -ne [double]$c0[$k]) { "$k = $v" } })
$zt = @($script:PatternZones | ForEach-Object { "$($_[0])-$($_[1])" }) -join ','
if ($zt -cne '1-19,20-43,44-64,65-79') { $cBad += "zones $zt" }
if ([ScpPattern]::Speed -ne $script:PatternSpeed -or [ScpPattern]::Sweeps -ne $script:PatternSweeps) { $cBad += 'calcul compilé différent de 040' }
$rab = @{ R = @(0.702, 0.74, 0.76, 0.986, 1.102, 1.139, 0.876, 0.963, 0.974, 0.692, 0.724, 0.736, 1.001, 1.093, 1.063, 0.874, 0.952, 0.951)
    A = @(0.244, 0.269, 0.247, -0.095, -0.109, -0.097, 0.019, 0.014, 0.003, 0.259, 0.278, 0.289, -0.075, -0.095, -0.078, 0.029, 0.031, 0.008)
    B = @(0.093, 0.023, 0.006, 0.146, 0.042, -0.006, 0.124, 0.046, -0.001, 0.096, 0.022, 0.024, 0.173, 0.029, 0.021, 0.127, 0.045, 0.051) }
foreach ($k in 'R', 'A', 'B') {
    $v = Get-Variable -Scope Script -Name "Pattern$k" -ValueOnly
    if ($v.Count -ne 2 -or $v[0].Length -ne 9 -or -not (Test-PmNear @($v[0] + $v[1]) $rab[$k] 0)) { $cBad += "Pattern$k" }
}
Chk 'C0' ($cBad.Count -eq 0 -and $nCst -eq 20) "$nCst constantes de la table par motif dans 040 ; écarts : $(if ($cBad.Count) { $cBad -join ', ' } else { 'aucun' })"
$r0 = [double[]]$script:PatternR[0]; $a0 = [double[]]$script:PatternA[0]; $b0 = [double[]]$script:PatternB[0]; $z9 = New-Object double[] 9
$q8 = [double]$script:PatternQ; $mx = [double]$script:PatternMaxNs; $mn = [double]$script:PatternMinNs; $dv = [double]$script:PatternDevNs

# --- Piste F ---------------------------------------------------------------------------------------------------------------
$kF = [int[]](@(2, 2, 3, 2, 4, 3, 3, 2, 4, 4) * 3450); $nF = $kF.Length; $bF = 100050
function New-PmRef([int[]]$k, [int]$p0) {
    # Flux de référence à la façon de gw convert : deux tours, transitions arrondies à 25 ns ; intervalles en ns
    $n = $k.Length; $nb = 0; foreach ($v in $k) { $nb += $v }
    $cell = 2e8 / $nb; $l = New-Object 'System.Collections.Generic.List[int[]]'; $pos = [long]$p0; $prev = [long]0
    for ($t = 0; $t -lt 2; $t++) {
        $o = New-Object int[] $n
        for ($i = 0; $i -lt $n; $i++) {
            if ($i -gt 0) { $pos += $k[$i] } elseif ($t -gt 0) { $pos += $k[0] }
            $e = [long][math]::Floor($pos * $cell / 25 + 0.5) * 25; $o[$i] = [int]($e - $prev); $prev = $e
        }
        $l.Add($o)
    }
    return , $l
}
function New-PmList { $l = New-Object 'System.Collections.Generic.List[int[]]'; foreach ($x in $args) { $l.Add([int[]]$x) }; return , $l }
function Get-PmBuild($t, [double]$dose, $tab, [double]$q = $q8, [double]$max = $mx, [double]$min = $mn, $r = $r0) { return [ScpPattern]::Build($t, $dose, [double[]]$tab, $r, $a0, $b0, $q, $max, $min) }
$refF = New-PmRef $kF 1
$tF = [ScpPattern]::Reference($refF, 0, $bF, $dv)
Chk 'R' ($tF.Why -ceq '' -and $tF.P0 -eq 1 -and $tF.Splice -eq 0 -and ($tF.K -join ',') -ceq ($kF -join ',') -and $tF.DevNs -gt 1 -and $tF.DevNs -le 25.001) "référence à deux tours : $($tF.K.Length) intervalles, P0 $($tF.P0), écart maximal $(Format-Pm $tF.DevNs) ns, refus « $($tF.Why) »"

# --- 1 à 3 -----------------------------------------------------------------------------------------------------------------
$b1 = Get-PmBuild $tF 0 $null
$h1 = "$($b1.T0[0..11] -join ',') | $($b1.T1[0..3] -join ',') | $($b1.Wrsp) | $(Format-Pm $b1.MinNs '0.0')"
Chk '1' ($h1 -ceq '320,640,959,640,1279,960,959,640,1279,1280,639,640 | 640,640,959,640 | 20470 | 3998.0' -and $b1.Why -ceq '' -and $b1.T0.Length -eq $nF -and $b1.T1.Length -eq $nF -and $b1.MaxTabNs -eq 0) "sans table ni dose : $h1"
$sum1 = [long]0; foreach ($v in $b1.T1) { $sum1 += $v }
Chk '1b' ([math]::Abs($sum1 - 32000000) -le 1) "durée du second tour : $sum1 tics (32 000 000 à 1 près)"
$at = 1000..1009
function Chk-PmW([string]$id, [double[]]$w, $want, [string]$d) { $g = @($w[$at]); Chk $id (Test-PmNear $g $want 0.001) "$d : $(Format-Pm $g)" }
Chk-PmW '2' ([ScpPattern]::Shift($kF, 50, $null, $r0, $a0, $b0, 0)) @(0, -50, 50, -50, 0, 0, 50, -50, 0, 50) 'dose 50'
$t20 = New-Object double[] 27; $t20[[ScpPattern]::Cls27(2, 2, 3)] = 20
Chk-PmW '3a' ([ScpPattern]::Shift($kF, 0, $t20, $r0, $a0, $z9, 1)) @(0, -27.027, -2.604, 0.846, -0.012, -0.001, 0, 0, 0, 0) '22|3 = +20, terme du précédent'
Chk-PmW '3b' ([ScpPattern]::Shift($kF, 0, $t20, $r0, $a0, $b0, 1)) @(3.954, -28.375, -2.872, 0.934, -0.014, -0.001, 0, 0, -0.001, -0.560) '22|3 = +20, précédent et suivant'
$t27 = New-Object double[] 27; for ($i = 0; $i -lt 27; $i++) { $t27[$i] = (5 * $i) % 27 - 13 }
$w3 = [ScpPattern]::Shift($kF, 50, $t27, $r0, $a0, $b0, $q8)
Chk-PmW '3c' $w3 @(3.416, -42.503, 47.094, -36.452, 3.567, 8.154, 54.827, -38.937, -0.034, 50.430) 'table de 27 valeurs, dosage 0,8, dose 50'
# Tour cyclique : le motif se répète, le bord du tour ne doit rien changer
$gw = [math]::Max((0..9 | ForEach-Object { [math]::Abs($w3[$_] - $w3[1000 + $_]) } | Measure-Object -Maximum).Maximum, (0..9 | ForEach-Object { [math]::Abs($w3[$nF - 10 + $_] - $w3[1000 + $_]) } | Measure-Object -Maximum).Maximum)
Chk '3c2' ($gw -le 0.001) "premier et dernier motif du tour : écart de $(Format-Pm $gw '0.000000') ns au motif du milieu"
$w3z = [ScpPattern]::Shift($kF, 50, $t27, $r0, $a0, $z9, $q8); $gz = 0.0
foreach ($i in 0..9) { $gz = [math]::Max($gz, [math]::Max([math]::Abs($w3z[$i] - $w3z[1000 + $i]), [math]::Abs($w3z[$nF - 10 + $i] - $w3z[1000 + $i]))) }
Chk '3c4' ($gz -le 0.001 -and [math]::Abs($w3z[1000] - $w3[1000]) -gt 0.1) "même bord du tour sans le terme du suivant (une seule passe, amorcée sur les 8 derniers intervalles) : écart de $(Format-Pm $gz '0.000000') ns"
$b3 = Get-PmBuild $tF 50 $t27
$h3 = "$($b3.T0[0..11] -join ',') | $($b3.Wrsp) | $(Format-Pm $b3.MinNs '0.00')"
Chk '3c3' ($h3 -ceq '320,633,974,626,1286,960,967,625,1285,1288,632,632 | 20477 | 3904.24' -and $b3.Why -ceq '') "fichier de 3c : $h3"
$tn3 = [double[]]$t20.Clone(); $tn3[[ScpPattern]::Cls27(2, 2, 3)] = [double]::NaN
Chk '3d' ([ScpPattern]::MaxTab($kF, $tn3, $r0, $a0, $b0, 1) -eq 0 -and [ScpPattern]::MaxTab($kF, $tn3, $r0, $a0, $z9, 1) -eq 0) 'classe exclue : aucun déplacement, avec et sans le terme du suivant'
$m3 = [ScpPattern]::MaxTab($kF, $t27, $r0, $a0, $b0, $q8); $w30 = [ScpPattern]::Shift($kF, 0, $t27, $r0, $a0, $b0, $q8)
$m30 = 0.0; foreach ($v in $w30) { $m30 = [math]::Max($m30, [math]::Abs($v)) }
Chk '3e' ($m3 -eq $m30 -and $m3 -lt 20 -and $b3.MaxTabNs -eq $m3 -and (Get-PmBuild $tF 50 $t27 $q8 $m3).Why -ceq '' -and (Get-PmBuild $tF 50 $t27 $q8 ($m3 - 0.001)).Why -ceq 'max') "borne de la table : $(Format-Pm $m3) ns, sans la dose de 50 ns ; acceptée à cette valeur, refusée juste au-dessous"

# --- 4 : bornes ------------------------------------------------------------------------------------------------------------
$t200 = New-Object double[] 27; for ($i = 0; $i -lt 27; $i++) { $t200[$i] = 200 * (1 - 2 * ($i % 2)) }
$g4 = @((Get-PmBuild $tF 0 $t200), (Get-PmBuild $tF 399.5 $null), (Get-PmBuild $tF 398.5 $null), (Get-PmBuild $tF 0 $t27 $q8 $mx $mn $z9))
$s4 = @($g4 | ForEach-Object { "$($_.Why)" }) -join ','
Chk '4a' ($s4 -ceq 'max,min,,max' -and (Test-PmNear @($g4[1].MinNs, $g4[2].MinNs) @(3199, 3201) 0.01) -and $null -eq $g4[0].T0 -and $null -eq $g4[1].T1) "table à 200 ns, intervalle de $(Format-Pm $g4[1].MinNs) ns, de $(Format-Pm $g4[2].MinNs) ns, réponse nulle : $s4 ; aucun flux pour une piste refusée"
function New-PmAlt([int]$i, [int]$d) { $x = [int[]]$refF[1].Clone(); $x[$i] = [int](4000 + $d); return , (New-PmList $refF[0] $x) }   # intervalle 5001 : 2 cellules (3 998 ns)
$one = [int[]]$refF[0].Clone(); $one[0] = 100
$kk = [int[]]$kF.Clone(); $kk[501] = 1; $kk[502] = 4        # même somme, un intervalle d'une cellule
$kl = [int[]]$kF.Clone(); $kl[501] = 250                     # trop long pour un mot de 16 bits à la vitesse x 4
$v4 = [ordered]@{
    'une cellule de trop' = @([ScpPattern]::Reference($refF, 0, $bF + 1, $dv), 'sum')
    'intervalle à +30 ns' = @([ScpPattern]::Reference((New-PmAlt 5001 28), 0, $bF, $dv), 'dev')
    'intervalle à +22 ns' = @([ScpPattern]::Reference((New-PmAlt 5001 20), 0, $bF, $dv), '')
    'P0 nul' = @([ScpPattern]::Reference((New-PmList $one $refF[1]), 0, $bF, $dv), 'p0')
    'intervalle d''une cellule' = @([ScpPattern]::Reference((New-PmRef $kk 1), 0, $bF, $dv), 'k')
}
$b4 = @(foreach ($k in $v4.Keys) { if ([string]$v4[$k][0].Why -cne $v4[$k][1]) { "$k : « $($v4[$k][0].Why) »" } })
Chk '4b' ($b4.Count -eq 0) "référence refusée ou admise ($($v4.Count) cas) ; écarts : $(if ($b4.Count) { $b4 -join ' ; ' } else { 'aucun' })"
$tl = [ScpPattern]::Reference((New-PmRef $kl 1), 0, $bF + 248, $dv); $bl = Get-PmBuild $tl 0 $null
$bs = Get-PmBuild $v4['une cellule de trop'][0] 0 $null
Chk '4c' ($tl.Why -ceq '' -and $bl.Why -ceq 'self' -and $null -eq $bl.T0 -and $bs.Why -ceq 'sum' -and $null -eq $bs.T0 -and (Get-PmBuild $null 0 $null).Why -ceq 'empty') "intervalle de 250 cellules : $($bl.Why) ; piste refusée à la référence : $($bs.Why)"

# --- 5 : raccord, tours, fichier -----------------------------------------------------------------------------------------------
$tS = [ScpPattern]::Reference($refF, 3198401, $bF, $dv); $b5 = Get-PmBuild $tS 50 $t27
Chk '5a' ([math]::Abs($tS.Splice - 40000) -lt 0.01 -and $b5.Wrsp -eq 12793278 -and ($b5.T0 -join ',') -ceq ($b3.T0 -join ',')) "raccord à $(Format-Pm $tS.Splice) cellules : fin d'écriture $($b5.Wrsp), même flux"
$t1 = [ScpPattern]::Reference((New-PmList $refF[0]), 0, $bF, $dv); $t1b = [ScpPattern]::Reference((New-PmList $refF[0]), 0, $bF - 2, $dv)
Chk '5t' ($t1.Why -ceq '' -and $t1.P0 -eq 1 -and ($t1.K -join ',') -ceq ($tF.K -join ',') -and $t1b.Why -ceq 'sum') "un seul tour : mêmes longueurs que deux tours, premier intervalle reconstruit ($($t1.K[0]) cellules) ; reconstruit plus court que son début : « $($t1b.Why) »"
$vide = New-Object int[] 0
$e5 = @([ScpPattern]::Reference($null, 0, $bF, $dv), [ScpPattern]::Reference((New-PmList), 0, $bF, $dv), [ScpPattern]::Reference((New-PmList $vide), 0, $bF, $dv), [ScpPattern]::Reference((New-PmList $refF[0] $vide), 0, $bF, $dv), [ScpPattern]::Reference($refF, 0, 0, $dv))
Chk '5e' (@($e5 | Where-Object { $_.Why -cne 'empty' }).Count -eq 0) "aucun tour, tour vide, second tour vide, longueur nulle : $(@($e5 | ForEach-Object { $_.Why }) -join ',')"

$d5 = [ScpPattern]::File([int[]]@(7, 2, 4), [PatBuilt[]]@($b5, $b3, $bl)); $p5 = Join-Path $here 'motif-essai.scp'
[System.IO.File]::WriteAllBytes($p5, $d5)
$r5 = Read-ScpTrackRevs $p5; $x5 = Get-ScpExtBlock $d5; $bad5 = @()
if ((@($r5.Tracks.Keys | Sort-Object) -join ',') -cne '2,7' -or $r5.Res -ne 25 -or $r5.Revs -ne 2) { $bad5 += 'pistes, résolution ou tours' }
foreach ($c in @(2, $b3), @(7, $b5)) {
    $l = $r5.Tracks[[int]$c[0]]
    if ($l.Count -ne 2 -or $l[0].DurNs -ne 8e8 -or $l[1].DurNs -ne 8e8) { $bad5 += "piste $($c[0]) : tours"; continue }
    foreach ($z in 0, 1) { $w = @($c[1].T0, $c[1].T1)[$z]; $g = $l[$z].Flux; $df = [math]::Abs($g.Length - $w.Length); for ($i = 0; $i -lt $w.Length -and $df -eq 0; $i++) { if ($g[$i] -ne 25 * $w[$i]) { $df++ } }; if ($df) { $bad5 += "piste $($c[0]), tour $z" } }
    if ($x5.Wrsp[$c[0]] -ne $c[1].Wrsp) { $bad5 += "piste $($c[0]) : fin d'écriture $($x5.Wrsp[$c[0]])" }
}
if (-not $x5.Valid -or $x5.Len -ne 684 -or @($x5.Wrsp | Where-Object { $_ -ne 0 }).Count -ne 2) { $bad5 += 'bloc WRSP' }
if ((Get-ScpByteSum $d5 16 ($d5.Length - 16)) % 4294967296 -ne [BitConverter]::ToUInt32($d5, 12)) { $bad5 += 'somme de contrôle' }
$hw = @(83, 67, 80, 0, 128, 2, 2, 7, 3, 0, 0, 0)
for ($i = 0; $i -lt $hw.Count; $i++) { if ([int]$d5[$i] -ne $hw[$i]) { $bad5 += "en-tête, octet $i : $([int]$d5[$i])" } }
Chk '5b' ($bad5.Count -eq 0) "fichier de deux pistes données dans le désordre, avec une piste refusée (absente) : $($d5.Length) octets ; écarts : $(if ($bad5.Count) { $bad5 -join ' ; ' } else { 'aucun' })"
$dbl = ''; try { [void][ScpPattern]::File([int[]]@(2, 2), [PatBuilt[]]@($b3, $b5)) } catch { $dbl = 'refusée' }
$hors = ''; try { [void][ScpPattern]::File([int[]]@(168), [PatBuilt[]]@($b3)) } catch { $hors = 'refusée' }
Chk '5c' ($null -eq [ScpPattern]::File([int[]]@(4), [PatBuilt[]]@($bl)) -and $dbl -and $hors) "aucune piste acceptée : aucun fichier ; piste en double $dbl ; piste 168 $hors"
$ba = [ScpPattern]::BuildAll([PatTrack[]]@($tF, $tl, $tS, $tF), [double[]]@(50, 0, 50, 0), [double[][]]@($t27, $null, $t27, $null), [double[][]]@($r0, $r0, $r0, $r0), [double[][]]@($a0, $a0, $a0, $a0), [double[][]]@($b0, $b0, $b0, $b0), $q8, $mx, $mn)
Chk '5d' ((@($ba | ForEach-Object { "$($_.Why):$($_.Wrsp)" }) -join ',') -ceq ":$($b3.Wrsp),self:0,:$($b5.Wrsp),:$($b1.Wrsp)" -and ($ba[0].T1 -join ',') -ceq ($b3.T1 -join ',') -and ($ba[3].T0 -join ',') -ceq ($b1.T0 -join ',')) 'BuildAll : quatre pistes dans l''ordre reçu, égales à Build'

# --- 8 : apprentissage -----------------------------------------------------------------------------------------------------------
$nP = 12; $nI = 35000; $cell = 2000.0; $m31 = [double]2147483648
$tabI = New-Object double[] 27; for ($i = 0; $i -lt 27; $i++) { $tabI[$i] = 3 * ((5 * $i) % 27 - 13) }
$xD = 6.0                                     # dose de plus de la quatrième variante
$sum = @{}; foreach ($v in 'nul', 'bruit', 'ecrit', 'dose') { $sum[$v] = @() }
[long]$g = 1
for ($p = 0; $p -lt $nP; $p++) {
    $k = New-Object int[] $nI
    for ($i = 0; $i -lt $nI; $i++) { $g = ($g * 1103515245 + 12345) % 2147483648; $k[$i] = 2 + [int][math]::Floor(3 * $g / $m31) }
    $wa = [ScpPattern]::Shift($k, 0, $tabI, $r0, $a0, $b0, $q8); $wd = [ScpPattern]::Shift($k, $xD, $tabI, $r0, $a0, $b0, $q8)
    $f1 = New-Object int[] $nI; $f2 = New-Object int[] $nI; $f3 = New-Object int[] $nI; $f4 = New-Object int[] $nI
    $p1 = 0.0; $p2 = 0.0; $p3 = 0.0; $p4 = 0.0
    for ($i = 0; $i -lt $nI; $i++) {
        $u = $k[$i - 1]; $c = $k[$i]; $i2 = $i + 1; if ($i2 -eq $nI) { $i2 = 0 }; $s = $k[$i2]        # $k[-1] : dernier intervalle
        $j = ($c - 2) * 3 + $s - 2; $d = $tabI[($u - 2) * 9 + $j]
        $g = ($g * 1103515245 + 12345) % 2147483648; $u1 = ($g + 1) / $m31; $g = ($g * 1103515245 + 12345) % 2147483648
        $e2 = $d + 40 * [math]::Sqrt(-2 * [math]::Log($u1)) * [math]::Cos(6.283185307179586 * $g / $m31)
        $e3 = $d + $r0[$j] * $wa[$i] + $a0[$j] * $wa[$i - 1] + $b0[$j] * $wa[$i2]
        $e4 = $d + $r0[$j] * $wd[$i] + $a0[$j] * $wd[$i - 1] + $b0[$j] * $wd[$i2]
        $n0 = $c * $cell
        $f1[$i] = [int]($n0 + $d - $p1); $f2[$i] = [int]($n0 + $e2 - $p2); $f3[$i] = [int]($n0 + $e3 - $p3); $f4[$i] = [int]($n0 + $e4 - $p4)
        $p1 = $d; $p2 = $e2; $p3 = $e3; $p4 = $e4
    }
    $sum['nul'] += [ScpPattern]::Sums((New-PmList $f1), $null, $null, $null, $null, 0, 0)
    $sum['bruit'] += [ScpPattern]::Sums((New-PmList $f2), $null, $null, $null, $null, 0, 0)
    $sum['ecrit'] += [ScpPattern]::Sums((New-PmList $f3), $tabI, $r0, $a0, $b0, $q8, 0)
    $sum['dose'] += [ScpPattern]::Sums((New-PmList $f4), $tabI, $r0, $a0, $b0, $q8, $xD)
}
function Get-PmCentre([double[]]$d, $n) { $s = 0.0; $c = 0.0; for ($i = 0; $i -lt 27; $i++) { $s += $n[$i] * $d[$i]; $c += $n[$i] }; $o = New-Object double[] 27; for ($i = 0; $i -lt 27; $i++) { $o[$i] = $d[$i] - $s / $c }; return , $o }
function Get-PmLearn($sums, [bool]$retire) {
    # Chemin de l'apprentissage : Fit par piste, déplacement obtenu retiré, Merge ; rend l'écart maximal à la table injectée et l'effectif minimal
    $dd = New-Object double[][] $sums.Count; $nn = New-Object long[][] $sums.Count; $tot = New-Object double[] 27
    for ($p = 0; $p -lt $sums.Count; $p++) {
        $x = $sums[$p]; $d = [ScpPattern]::Fit($x.N, $x.S)
        if ($retire) { for ($i = 0; $i -lt 27; $i++) { if ($x.C[$i]) { $d[$i] -= $x.Ob[$i] / $x.C[$i] } } }
        $dd[$p] = Get-PmCentre $d $x.C; $nn[$p] = $x.C; for ($i = 0; $i -lt 27; $i++) { $tot[$i] += $x.C[$i] }
    }
    $m = [ScpPattern]::Merge($dd, $nn); $want = Get-PmCentre $tabI $tot; $e = 0.0; $c = [double]::MaxValue
    for ($i = 0; $i -lt 27; $i++) { $e = [math]::Max($e, [math]::Abs($m[$i] - $want[$i])); $c = [math]::Min($c, $tot[$i]) }
    return @{ E = $e; C = $c }
}
$l1 = Get-PmLearn $sum['nul'] $true; $l2 = Get-PmLearn $sum['bruit'] $true
Chk '8' ($l1.C -ge 500 -and $l1.E -le 1 -and $l2.E -le 2 -and $l2.E -gt 0) "table retrouvée à $(Format-Pm $l1.E) ns sans bruit, $(Format-Pm $l2.E) ns avec 40 ns de bruit ($(Format-Pm $l1.C '0') intervalles au moins par classe)"
$l3 = Get-PmLearn $sum['ecrit'] $true; $l3n = Get-PmLearn $sum['ecrit'] $false; $l4 = Get-PmLearn $sum['dose'] $true
Chk '8b' ($l3.E -le 1 -and $l4.E -le 1 -and $l3n.E -gt 10) "écrit avec la table à 0,8 : table retrouvée à $(Format-Pm $l3.E) ns (à $(Format-Pm $l3n.E) ns si le déplacement obtenu n'était pas retiré) ; avec $(Format-Pm $xD) ns de dose en plus : $(Format-Pm $l4.E) ns"

# 8d : sommes d'une piste
$x1 = $sum['ecrit'][$nP - 1]; $x4 = [ScpPattern]::Sums((New-PmList $f3 $f3 $f3 $f3), $tabI, $r0, $a0, $b0, $q8, 0)
$n1 = 0; $c1 = 0; foreach ($v in $x1.N) { $n1 += $v }; foreach ($v in $x1.C) { $c1 += $v }
$bad8 = @(); for ($i = 0; $i -lt 243; $i++) { if ($x4.N[$i] -ne 3 * $x1.N[$i]) { $bad8 += $i } }
$n3 = 0; $n4 = 0; foreach ($v in $k) { if ($v -eq 3) { $n3++ } elseif ($v -eq 4) { $n4++ } }
Chk '8d1' ($x1.Turns -eq 1 -and $x4.Turns -eq 3 -and $bad8.Count -eq 0 -and $n1 -eq $nI - 4 -and $c1 -eq $n1 -and $x1.Min34 -eq [math]::Min($n3, $n4) -and $x4.Min34 -eq $x1.Min34) "quatre tours donnés, trois comptés ; $n1 suites de 5 intervalles sur $nI ; Min34 $($x1.Min34) par tour"
# Classes lues : intervalles hors classe (2,5 cellules) et de 5 cellules : jamais comptés ni déplacés
$k9 = New-Object 'System.Collections.Generic.List[int]'
for ($i = 0; $i -lt 400; $i++) { foreach ($v in 4000, 4000, 6000, 4000, 8000, 5000, 4000, 4000, 6000, 10000, 4000, 4000, 6000) { $k9.Add($v) } }
$x9 = [ScpPattern]::Sums((New-PmList $k9.ToArray()), $null, $r0, $a0, $b0, 0, 50)
$c23 = [ScpPattern]::Cls27(2, 2, 3); $c9 = 0; foreach ($v in $x9.C) { $c9 += $v }
Chk '8d2' ($c9 -gt 0 -and $x9.C[$c23] -gt 0 -and [math]::Abs($x9.W[$c23] / $x9.C[$c23] + 50) -lt 1e-9 -and $x9.C[[ScpPattern]::Cls27(2, 4, 2)] -eq 0 -and $x9.C[[ScpPattern]::Cls27(4, 2, 2)] -eq 0 -and $x9.Min34 -eq 400) "$c9 suites retenues ; 22|3 déplacée de $(Format-Pm ($x9.W[$c23] / $x9.C[$c23])) ns par une dose de 50 ; rien autour des intervalles hors classe ou de 5 cellules"
$court = [int[]](@(4000) * 49); $y9 = @([ScpPattern]::Sums($null, $null, $null, $null, $null, 0, 0), [ScpPattern]::Sums((New-PmList), $null, $null, $null, $null, 0, 0), [ScpPattern]::Sums((New-PmList $f3 $vide), $null, $null, $null, $null, 0, 0), [ScpPattern]::Sums((New-PmList $court), $null, $null, $null, $null, 0, 0))
$fv = [ScpPattern]::Fit((New-Object long[] 243), (New-Object double[] 243))
Chk '8d3' ((@($y9 | ForEach-Object { $_.Why }) -join ',') -ceq 'empty,empty,empty,cell' -and (Test-PmNear $fv (New-Object double[] 27) 0)) "sans tour, tour vide, moins de 50 intervalles de 2 cellules : $(@($y9 | ForEach-Object { $_.Why }) -join ',') ; table de sommes vides : zéro"

# 8e : trois pistes de même forme, à des niveaux différents, avec des classes manquantes
$d8 = New-Object double[][] 3; $n8 = New-Object long[][] 3; $tot = New-Object double[] 27
foreach ($p in 0, 1, 2) {
    $d8[$p] = New-Object double[] 27; $n8[$p] = New-Object long[] 27
    for ($i = 0; $i -lt 27; $i++) { if (($i + $p) % 5) { $n8[$p][$i] = 600 + 10 * $i * ($p + 1) }; $d8[$p][$i] = $tabI[$i] + @(0, 4, -3)[$p]; $tot[$i] += $n8[$p][$i] }
}
$g8 = [ScpPattern]::Merge($d8, $n8); $w8 = Get-PmCentre $tabI $tot
$e8 = 0.0; for ($i = 0; $i -lt 27; $i++) { $e8 = [math]::Max($e8, [math]::Abs($g8[$i] - $w8[$i])) }
$s8 = 0.0; for ($i = 0; $i -lt 27; $i++) { $s8 += $tot[$i] * $g8[$i] }
Chk '8e' ($e8 -le 0.05 -and [math]::Abs($s8) -lt 1e-3) "niveaux 0, +4 et -3 ns, classes manquantes : forme retrouvée à $(Format-Pm $e8 '0.0000') ns, moyenne pondérée nulle"

# 8f : part relue du déplacement écrit
$w9 = New-Object double[][] 4; $r9 = New-Object double[][] 4; $n9 = New-Object long[][] 4
foreach ($z in 0..3) {
    $w9[$z] = New-Object double[] 27; $r9[$z] = New-Object double[] 27; $n9[$z] = New-Object long[] 27
    for ($i = 0; $i -lt 27; $i++) { $w9[$z][$i] = $tabI[$i] * (1 + $z / 10) + 2; $n9[$z][$i] = 1000 + 7 * $i }
    foreach ($i in 8, 17, 26) { $n9[$z][$i] = 40 }                     # 4|4 : 480 intervalles en tout
    foreach ($i in 0, 9, 18) { $w9[$z][$i] = 4 * (1 - $i / 9) }        # 2|2 : 4, 0 et -4 ns
    for ($i = 0; $i -lt 27; $i++) { $r9[$z][$i] = 0.9 * $w9[$z][$i] }
    $r9[$z] = Get-PmCentre $r9[$z] $n9[$z]
}
$rp = [ScpPattern]::Response($r9, $w9, $n9)
Chk '8f' ([double]::IsNaN($rp[0]) -and [double]::IsNaN($rp[8]) -and (Test-PmNear $rp[1..7] (@(0.9) * 7) 1e-9)) "réponse injectée de 0,9 : $(Format-Pm $rp '0.0000') (2|2 déplacée de moins de 5 ns et 4|4 à moins de 500 intervalles : sans valeur)"

# 8g : les moyennes d'une classe absente d'une piste valent 0/0 : ni la table ni la réponse des autres classes n'en dépendent
$n9[1][13] = 0; $rp0 = [ScpPattern]::Response($r9, $w9, $n9)
for ($p = 0; $p -lt 3; $p++) { for ($i = 0; $i -lt 27; $i++) { if ($n8[$p][$i] -eq 0) { $d8[$p][$i] = [double]::NaN } } }
$w9[1][13] = [double]::NaN; $r9[1][13] = [double]::NaN
$gn = [ScpPattern]::Merge($d8, $n8); $rn = [ScpPattern]::Response($r9, $w9, $n9)
Chk '8g' ((Test-PmNear $gn $g8 0) -and (Test-PmNear $rn[1..7] $rp0[1..7] 0) -and [double]::IsNaN($rn[0]) -and [double]::IsNaN($rn[8])) "classe absente d'une piste, de valeur NaN : même table (Merge) et même réponse (Response) qu'avec une valeur finie"

$nk = ''; if ($script:Fail) { $nk = ' ; non conformes : ' + (@($script:FailIds) -join ', ') }
"=== bilan logic-table-motif : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
