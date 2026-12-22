param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 : ajouts au bloc C# de 030 (ScpStats et classe nouvelle ScpSplice) pour la restauration en copie de flux, sur des donnees fabriquees
# (pistes MFM synthetiques : gap d octets 0x4E, synchro 0x4489 0x4489, donnees pseudo-aleatoires a graine fixe, cellule
# de 2 000 ns).
#  P   ScpSplice.Plan : point de fin d ecriture (valeur du bloc WRSP de gw) place seulement dans un espace prouve vide.
#      P1 index dans le gap (vide prouve) : rien a faire ; P2 index dans les donnees, une synchro par tour : point dans le
#      gap avant la synchro (longueur de bloc), valeur WRSP = duree du tour 1 jusqu a la transition du point ; P3 piege du
#      secteur rempli de zeros (index dans les zeros, zeros colles au gap) : vide non prouve, point dans le gap, hors des
#      zeros ; P4 piste sans vide (piste longue) : aucun point ; P5 piste a 6 synchros, index dans les donnees : point par
#      l exces du pas ; P6 meme piste, index dans le gap : rien ; P7 piste non formatee (bruit riche en ruptures) :
#      SANS_SYNCHRO, aucune recherche de point ; P8 haute densite ; P9 fichier a
#      un tour ; P10 entrees vides, trop courtes, pas un SCP, sans piste ; P11 moins de 8 pistes a une synchro (pas de
#      longueur de bloc de reference) : aucun point ; P12 piste tronquee : illisible, les autres pistes analysees ; P13 deux
#      tours analyses : meme point, zone verifiee au tour precedent ; P14 zone differente d un tour a l autre : point
#      refuse (synchro du tour 1 et du tour 2) ; P15 gap de 592 cellules (moins de 664) : aucun point ; P16 signal MFM
#      riche sans 0x4489 : SANS_SYNCHRO_RICHE ; P17 synchro juste apres l index : DONNEES_SYNCHRO, point ramene dans le
#      gap du tour 1 ; P18 en-tete du tour 1 plus court que le point : HORS_TOUR, valeur 0 ; P19 fichier sans drapeau
#      INDEXED : NON_INDEXE partout, aucun point. Why = SANS_TRANSITION n est pas fabricable (garde) : un etat DONNEES
#      ou VIDE_NON_PROUVE suppose une synchro au tour 1, donc des intervalles de 2 a 4 cellules.
#  D   ScpStats.SpliceDiff : copie comparee a l original a travers l index.
#      D1 copie identique ; D2 glissements de +1, +3, +7, -1, -3, -7 cellules a l index, dans les donnees : vus ; D3 vitesse
#      de la copie x 1,002 sans glissement : rien ; D4 copie lue avec un autre calage de l index : rien ; D5 glissement
#      dans une zone de zeros : rien (faux negatif connu, limite documentee) ; D6 decalage loin de l index (100 ms
#      environ) : hors de la fenetre, rien (vu par la comparaison du tour entier, pas par celle-ci) ; D7 non comparable :
#      un tour, haute densite, tour absent, trop peu de blocs de calage ; D8 erreur de lecture sur le seul tour 2 de la
#      copie : rien (minimum sur les paires), sur les tours 1 et 2 : vue ; D9 erreur de lecture a la fin du tour 0 de
#      l original : tour de reference 1, rien (avec le seul tour 0 de reference : vue) ; D10 intervalle hors classe de
#      l original relu en 3T dans la copie : bloc tolere, rien ; l inverse (hors classe dans la copie) : vu ; D11
#      glissement dans le gap autour de l index : bloc tolere, rien.
#  R   ScpStats.Regularize : intervalles d un tour ramenes a leur classe, precompensation appliquee.
#      R1 memes classes avant et apres ; R2 duree du tour conservee ; R3 intervalles hors classe et bouts du tour bruts
#      intacts ; R4 jitter des 2T ramene sous 20 ns ; R5 precompensation nulle : intervalles a k x cellule (resolution
#      pres) ; R6 precompensation de 40 ns, resolution 1 ns : chaque intervalle egal a la regle de gw recalculee par le
#      test (2T : -40 par voisin de 3 ou 4 cellules ; 3T et 4T : +40 par voisin de 2 cellules) ; R7 precompensation
#      bornee a 0,15 x cellule, negative = nulle ; R8 entrees vides, cell nul, negatif ou NaN : copie inchangee ; R9 bouts
#      plus longs que le tour : tour inchange ; R10 garde de classe : cellule de l appelant 7,5 % sous celle du tour, les
#      intervalles de 5 cellules que la cellule locale ferait sortir de leur classe restent bruts, les paires que la
#      precompensation bornee ferait sortir de leur classe n en recoivent pas ; R11 aucune precompensation venant d un
#      intervalle brut des bouts du tour. Duree gardee (12.15 rc3) : R12 intervalle hors classe entre deux voisins trop
#      courts (ou trop longs), trou, deux hors classe de suite, hors classe au ras des bouts bruts : voisins bruts, duree
#      de l endroit inchangee, rien de plus de brut ; R13 propriete, precompensation 0 puis 40 ns : intervalle brut a sa
#      place d origine, transition jamais deplacee de plus de RegularMaxDrift cellule (plus la precompensation) ; R14 cas
#      construit pour deriver (longue suite de 2T longs, puis de 4T courts) : la borne coupe, sans elle plus de 1 cellule.
#      R15 duree locale : suite d intervalles courts (ou longs) tous dans leur classe : la duree de 2 a RegularSpan
#      intervalles de suite ne change pas de plus de RegularMaxLocal cellule ; deplacement d une seule transition : corrige.
#      R16 ScpStats.Ambiguous : intervalles dans une classe a plus de 0,30 cellule de sa valeur, bouts non comptes.
# Bloc C# ScpStats de 030 copie tel quel ; aucun gw, aucune fenetre, aucun fichier ecrit hors du dossier de travail.
# Non couvert ici : les enveloppes PowerShell (fichier derive, journal, controle de la copie, ecriture), les captures
# reelles (rejeu hors depot contre les prototypes), le comportement de gw devant le bloc WRSP.
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$tk = $null; $er = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $mods '030-csharp.ps1'), [ref]$tk, [ref]$er)
if (@($er).Count) { throw "erreurs de syntaxe dans 030-csharp.ps1 : $(@($er)[0].Message)" }
$cs = @($ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$gen = Join-Path $here 'gen-csharp-raccord.ps1'
[System.IO.File]::WriteAllText($gen, ($cs[0].Extent.Text + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen
"logic-csharp-raccord : $Wt ; $($PSVersionTable.PSEdition) $($PSVersionTable.PSVersion)"

# --- Fabrication -------------------------------------------------------------------------------------------------------
# Une piste est une suite de longueurs d intervalles en cellules (2, 3 ou 4) : chaque segment commence par une cellule
# vide et finit sur une transition, ce qui garde des intervalles MFM valides aux jonctions.
$script:Rnd = New-Object System.Random 1215
$script:GapBlk = [int[]]@(3, 3, 3, 2, 2, 3)                       # octet 0x4E repete : 16 cellules
$script:SyncK = [int[]]@(2, 4, 3, 4, 3, 2, 4, 3, 4, 3)            # 0x4489 0x4489 : 32 cellules
function New-RcGap([int]$blocks) { return , ([int[]]($script:GapBlk * $blocks)) }
function New-RcZeros([int]$blocks) { return , ([int[]](@(2) * (8 * $blocks))) }   # octet 0x00 repete
function New-RcData([int]$cells) {
    # Donnees pseudo-aleatoires d exactement $cells cellules
    $l = New-Object 'System.Collections.Generic.List[int]'; $s = 0
    # jamais 4, 3, 4 : la synchro 0x4489 0x4489 ne peut pas apparaitre par hasard dans les donnees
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
function Join-Rc([object[]]$parts) {
    $l = New-Object 'System.Collections.Generic.List[int]'
    foreach ($p in $parts) { $l.AddRange([int[]]$p) }
    return , $l.ToArray()
}
function Get-RcSum([int[]]$k) { [long]$s = 0; foreach ($v in $k) { $s += $v }; return $s }
function Split-Rc([int[]]$k, [int]$cells) {
    # Coupe la suite avant le premier intervalle qui commence a $cells cellules ou plus : @(tete, queue)
    $s = 0; $i = 0
    while ($i -lt $k.Length -and $s -lt $cells) { $s += $k[$i]; $i++ }
    $a = New-Object int[] $i; [array]::Copy($k, 0, $a, 0, $i)
    $b = New-Object int[] ($k.Length - $i); [array]::Copy($k, $i, $b, 0, $k.Length - $i)
    return @(, $a) + @(, $b)
}
function ConvertTo-RcNs([int[]]$k, [double]$cell) {
    $o = New-Object int[] $k.Length
    for ($i = 0; $i -lt $k.Length; $i++) { $o[$i] = [int]([math]::Round($k[$i] * $cell / 25.0) * 25) }
    return , $o
}
function New-RcScp($tracks, [int]$revs) {
    # SCP minimal (comme logic-alignement-assistant) : en-tete de 16 octets (drapeau d index), table de 168 decalages, par
    # piste « TRK », numero, puis par tour duree (tics de 25 ns, somme des intervalles), nombre d intervalles et decalage
    # des donnees ; intervalles en mots de 16 bits, poids fort d abord. $tracks : @{ numero = intervalles en ns (meme tour
    # ecrit $revs fois) ou tableau de $revs tours }
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 0x53; $hd[1] = 0x43; $hd[2] = 0x50; $hd[5] = [byte]$revs; $hd[8] = 1
    $bw.Write($hd)
    $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $v0 = $tracks[$tn]
        $rl = @()
        if ($v0 -is [int[]]) { for ($r = 0; $r -lt $revs; $r++) { $rl += , $v0 } } else { foreach ($x in $v0) { $rl += , ([int[]]$x) } }
        $offs[[int]$tn] = [int]$ms.Position
        $bw.Write([byte[]]@(0x54, 0x52, 0x4B, [byte]$tn))
        [int]$doff = 4 + 12 * $revs
        for ($r = 0; $r -lt $revs; $r++) {
            [long]$dur = 0; foreach ($v in $rl[$r]) { $dur += $v }
            $bw.Write([uint32]($dur / 25)); $bw.Write([uint32]$rl[$r].Length); $bw.Write([uint32]$doff); $doff += 2 * $rl[$r].Length
        }
        for ($r = 0; $r -lt $revs; $r++) {
            $f = $rl[$r]
            $b = New-Object 'byte[]' (2 * $f.Length)
            for ($i = 0; $i -lt $f.Length; $i++) { $v = [int]($f[$i] / 25); $b[2 * $i] = [byte]($v -shr 8); $b[2 * $i + 1] = [byte]($v -band 255) }
            $bw.Write($b)
        }
    }
    $bw.Flush(); $d = $ms.ToArray(); $bw.Dispose()
    foreach ($tn in @($offs.Keys)) { [array]::Copy([BitConverter]::GetBytes([uint32]$offs[$tn]), 0, $d, 16 + 4 * $tn, 4) }
    return , $d
}
function Get-RcPlan($plans, [int]$tn) { foreach ($p in $plans) { if ($p.Tn -eq $tn) { return $p } }; return $null }
function Test-RcInGap($p, [double]$gapStartCells, [int]$gapCells) {
    # Point pose, valeur WRSP coherente (tour 0 de duree egale au temps d index : valeur = duree du tour 1 jusqu au point),
    # transition du point dans le gap a 300 cellules au moins de ses bords
    if ($null -eq $p -or $p.Splice -le 0 -or $p.Trans -lt 0) { return $false }
    $lo = ($gapStartCells + 300) * 2000; $hi = ($gapStartCells + $gapCells - 300) * 2000
    return ($p.Splice * 25 -eq $p.PointNs -and $p.PointNs -ge $lo -and $p.PointNs -le $hi)
}
function Get-RcDesc($p) {
    if ($null -eq $p) { return 'absente' }
    return "etat $($p.State), choix '$($p.Choice)', synchros $($p.NSync), avant la synchro $($p.BeforeSync), marge $($p.Margin), stable $($p.Stable), WRSP $($p.Splice), point $($p.PointNs) ns"
}

'--- P. ScpSplice.Plan'
$G = 150                                      # gap de 150 octets : 2 400 cellules
$D = 24000 - 16 * $G - 32                     # donnees d une piste a une synchro : tour de 24 000 cellules
$trk = @{}
for ($tn = 0; $tn -le 5; $tn++) {             # index au milieu du gap
    $trk[$tn] = Join-Rc @((New-RcGap 75), $script:SyncK, (New-RcData $D), (New-RcGap 75))
}
$dat6 = Split-Rc (New-RcData $D) 9000         # index dans les donnees
$trk[6] = Join-Rc @($dat6[1], (New-RcGap $G), $script:SyncK, $dat6[0])
$cells6B = Get-RcSum $dat6[1]
$trk[7] = Join-Rc @((New-RcZeros 100), (New-RcGap $G), $script:SyncK, (New-RcData ($D - 3200)), (New-RcZeros 100))   # zeros autour de l index
$dat8 = Split-Rc (New-RcData (24000 - 32)) 11000
$trk[8] = Join-Rc @($dat8[1], $script:SyncK, $dat8[0])                # piste longue sans vide
$secs = @(); for ($s = 0; $s -lt 6; $s++) { $secs += , (Join-Rc @($script:SyncK, (New-RcData 3200), (New-RcZeros 2))) }
$s3 = Split-Rc $secs[2] 1600                                           # index dans les donnees du 3e secteur
$trk[9] = Join-Rc @($s3[1], $secs[3], $secs[4], $secs[5], (New-RcGap $G), $secs[0], $secs[1], $s3[0])
$cells9Gap = (Get-RcSum $s3[1]) + (Get-RcSum $secs[3]) + (Get-RcSum $secs[4]) + (Get-RcSum $secs[5])
$trk[10] = Join-Rc @((New-RcGap 75), $secs[0], $secs[1], $secs[2], $secs[3], $secs[4], $secs[5], (New-RcGap 75))
$tracksNs = @{}
foreach ($tn in @($trk.Keys)) { $tracksNs[$tn] = ConvertTo-RcNs $trk[$tn] 2000 }
# Bruit d une piste non formatee : intervalles de 1 000 a 10 000 ns (ruptures nombreuses : moins de 2 ou plus de 4
# cellules), graine propre ; la cellule reste mesurable (mediane des 3 000 a 5 000 ns)
$rnN = New-Object System.Random 4242
$noise = New-Object int[] 8000; for ($i = 0; $i -lt 8000; $i++) { $noise[$i] = 25 * $rnN.Next(40, 401) }
$tracksNs[11] = $noise
$tracksNs[12] = ConvertTo-RcNs (Join-Rc @((New-RcGap 400), $script:SyncK, (New-RcGap 400))) 1000   # haute densite
$scp = New-RcScp $tracksNs 3
$plan = @([ScpSplice]::Plan($scp))
$pp = @{}; foreach ($tn in 0..12) { $pp[$tn] = Get-RcPlan $plan $tn }
$p1 = @(0..5 | Where-Object { $pp[$_].State -ceq 'VIDE' -and $pp[$_].Splice -eq 0 -and $pp[$_].Choice -ceq '' })
Chk 'P1' ($plan.Count -eq 13 -and $p1.Count -eq 6) "index au milieu du gap (6 pistes a une synchro) : vide prouve, aucune valeur WRSP ($($p1.Count) sur 6) ; $(Get-RcDesc $pp[0])"
Chk 'P2' ($pp[6].State -ceq 'DONNEES' -and $pp[6].Choice -ceq 'LONGUEUR_BLOC' -and $pp[6].NSync -eq 1 -and (Test-RcInGap $pp[6] $cells6B (16 * $G)) -and $pp[6].Splice -lt ((Get-RcSum $tracksNs[6]) / 25) -and $pp[6].Margin -ge 300 -and $pp[6].Stable -eq 1) "index dans les donnees : point dans le gap avant la synchro, valeur WRSP entre 0 et le tour ; $(Get-RcDesc $pp[6])"
Chk 'P3' ($pp[7].State -ceq 'VIDE_NON_PROUVE' -and $pp[7].Choice -ceq 'LONGUEUR_BLOC' -and (Test-RcInGap $pp[7] 1600 (16 * $G)) -and $pp[7].ZoneLen -gt (16 * $G + 1000) -and $pp[7].AdmLen -le (16 * $G + 16)) "secteur rempli de zeros colle au gap, index dans les zeros : vide non prouve, point dans le gap et hors des zeros (zone de $($pp[7].ZoneLen) cellules, admise $($pp[7].AdmLen)) ; $(Get-RcDesc $pp[7])"
Chk 'P4' ($pp[8].State -ceq 'DONNEES' -and $pp[8].Choice -ceq 'AUCUNE_ZONE_PROUVEE' -and $pp[8].Splice -eq 0 -and $pp[8].Trans -eq -1) "piste longue sans vide : aucun point, ecriture jusqu a l index ; $(Get-RcDesc $pp[8])"
Chk 'P5' ($pp[9].State -ceq 'DONNEES' -and $pp[9].Choice -ceq 'EXCES_PAS' -and $pp[9].NSync -eq 6 -and [math]::Abs($pp[9].Excess - 16 * $G) -le 16 -and (Test-RcInGap $pp[9] $cells9Gap (16 * $G))) "6 synchros par tour, index dans les donnees : point dans le gap de la piste par l exces du pas ($($pp[9].Excess) cellules) ; $(Get-RcDesc $pp[9])"
Chk 'P6' ($pp[10].State -ceq 'VIDE' -and $pp[10].Splice -eq 0 -and $pp[10].NSync -eq 6) "6 synchros, index dans le gap : vide prouve par le pas, rien a faire ; $(Get-RcDesc $pp[10])"
Chk 'P7' ($pp[11].State -ceq 'SANS_SYNCHRO' -and $pp[11].Choice -ceq '' -and $pp[11].Splice -eq 0 -and $pp[11].NSync -eq 0 -and $pp[11].RuptIdx -ge 0.002) ("piste non formatee (bruit de 1 000 a 10 000 ns) : SANS_SYNCHRO, aucune recherche de point (ruptures a l index {0:N3}) ; {1}" -f $pp[11].RuptIdx, (Get-RcDesc $pp[11]))
Chk 'P8' ($pp[12].State -ceq 'HORS_DD_OU_VIDE' -and $pp[12].Splice -eq 0) "haute densite : hors du champ de la regle ; $(Get-RcDesc $pp[12])"
$plan1 = @([ScpSplice]::Plan((New-RcScp @{ 0 = $tracksNs[6]; 1 = $tracksNs[0] } 1)))
Chk 'P9' ($plan1.Count -eq 2 -and @($plan1 | Where-Object { $_.State -ceq 'UN_TOUR' -and $_.Splice -eq 0 }).Count -eq 2) "fichier a un tour (gw refuse un point sur un seul tour) : UN_TOUR, aucune valeur"
$notScp = New-Object 'byte[]' 800; $notScp[0] = 0x58
$empty = New-RcScp @{} 3
$n10 = @(@([ScpSplice]::Plan($null)).Count, @([ScpSplice]::Plan((New-Object 'byte[]' 0))).Count, @([ScpSplice]::Plan((New-Object 'byte[]' 100))).Count, @([ScpSplice]::Plan($notScp)).Count, @([ScpSplice]::Plan($empty)).Count)
Chk 'P10' ((@($n10 | Where-Object { $_ -ne 0 })).Count -eq 0) "entrees vides, trop courtes, pas un SCP, sans piste : aucune piste rendue, aucune erreur ($($n10 -join ', '))"
$plan2 = @([ScpSplice]::Plan((New-RcScp @{ 0 = $tracksNs[0]; 6 = $tracksNs[6]; 7 = $tracksNs[7] } 3)))
$q0 = Get-RcPlan $plan2 0; $q6 = Get-RcPlan $plan2 6; $q7 = Get-RcPlan $plan2 7
Chk 'P11' ($q6.Choice -ceq 'AUCUNE_ZONE_PROUVEE' -and $q6.Splice -eq 0 -and $q0.State -ceq 'VIDE_NON_PROUVE' -and $q0.Splice -eq 0 -and $q7.Splice -eq 0) "3 pistes a une synchro seulement (longueur de bloc de reference : 8 pistes au moins) : aucune preuve par la structure, aucun point ; $(Get-RcDesc $q6)"
$cut = New-Object 'byte[]' ($scp.Length - 30000); [array]::Copy($scp, $cut, $cut.Length)
$planC = @([ScpSplice]::Plan($cut)); $pc12 = Get-RcPlan $planC 12; $pc6 = Get-RcPlan $planC 6
Chk 'P12' ($planC.Count -eq 13 -and $pc12.State -ceq 'ILLISIBLE' -and $pc12.Splice -eq 0 -and $pc6.Splice -eq $pp[6].Splice) "fichier tronque : derniere piste illisible (valeur 0), les autres analysees comme avant"
$planT = @([ScpSplice]::Plan($scp, 2)); $pt6 = Get-RcPlan $planT 6
Chk 'P13' ($pt6.Splice -eq $pp[6].Splice -and $pt6.Stable -eq 1 -and $pp[6].Stable -eq 1) "deux tours analyses au lieu de trois : meme valeur WRSP ($($pt6.Splice)), zone verifiee au tour precedent (stable $($pt6.Stable))"
$r2 = Join-Rc @($dat6[1], (New-RcGap ($G - 13)), $script:SyncK, $dat6[0])
$plan14 = @([ScpSplice]::Plan((New-RcScp @{ 6 = @($tracksNs[6], $tracksNs[6], (ConvertTo-RcNs $r2 2000)); 0 = $tracksNs[0]; 1 = $tracksNs[1]; 2 = $tracksNs[2]; 3 = $tracksNs[3]; 4 = $tracksNs[4]; 5 = $tracksNs[5] } 3)))
$p14 = Get-RcPlan $plan14 6
Chk 'P14' ($p14.Choice -ceq 'AUCUNE_ZONE_PROUVEE' -and $p14.Splice -eq 0) "zone plus courte de 208 cellules au tour suivant (au-dela de 64 cellules et de 2 %) : point refuse ; $(Get-RcDesc $p14)"
# Cas P15 a P17 : graine propre (les donnees des autres cas ne changent pas), pistes 0 a 5 pour la longueur de bloc
$rndKeep = $script:Rnd; $script:Rnd = New-Object System.Random 4151
$G15 = 37                                                             # gap de 37 octets : 592 cellules
$dat15 = Split-Rc (New-RcData (24000 - 16 * $G15 - 32)) 9000
$dat17 = New-RcData $D
$tk2 = @{
    15 = (ConvertTo-RcNs (Join-Rc @($dat15[1], (New-RcGap $G15), $script:SyncK, $dat15[0])) 2000)
    16 = (ConvertTo-RcNs (New-RcData 24000) 2000)                     # MFM riche, jamais 4, 3, 4 : aucune synchro
    17 = (ConvertTo-RcNs (Join-Rc @($script:SyncK, $dat17, (New-RcGap $G))) 2000)   # synchro au debut du tour
}
$script:Rnd = $rndKeep
foreach ($tn in 0..5) { $tk2[$tn] = $tracksNs[$tn] }
$plan15 = @([ScpSplice]::Plan((New-RcScp $tk2 3)))
$p15 = Get-RcPlan $plan15 15; $p16 = Get-RcPlan $plan15 16; $p17 = Get-RcPlan $plan15 17
Chk 'P15' ($p15.State -ceq 'DONNEES' -and $p15.NSync -eq 1 -and $p15.Choice -ceq 'AUCUNE_ZONE_PROUVEE' -and $p15.Splice -eq 0 -and $p15.Trans -eq -1) "gap de $(16 * $G15) cellules avant la synchro (moins de 664), index dans les donnees : aucun point ; $(Get-RcDesc $p15)"
Chk 'P16' ($p16.State -ceq 'SANS_SYNCHRO_RICHE' -and $p16.NSync -eq 0 -and $p16.RuptIdx -lt 0.002 -and $p16.Choice -ceq '' -and $p16.Splice -eq 0) ("signal MFM riche sans 0x4489 : SANS_SYNCHRO_RICHE (ruptures a l index {0:N4}), aucun point ; {1}" -f $p16.RuptIdx, (Get-RcDesc $p16))
Chk 'P17' ($p17.State -ceq 'DONNEES_SYNCHRO' -and $p17.Choice -ceq 'LONGUEUR_BLOC' -and (Test-RcInGap $p17 (24000 - 16 * $G) (16 * $G))) "synchro juste apres l index : DONNEES_SYNCHRO ; point dans le gap de la fin du tour 1 (synchro choisie a la cellule $($p17.Sync), index a 24 000) ; $(Get-RcDesc $p17)"
$hx = [byte[]]$scp.Clone(); $o6 = [BitConverter]::ToUInt32($hx, 16 + 4 * 6)
[array]::Copy([BitConverter]::GetBytes([uint32]$pp[6].Splice), 0, $hx, [int]($o6 + 16), 4)   # duree d index du tour 1
$p18 = Get-RcPlan @([ScpSplice]::Plan($hx)) 6
Chk 'P18' ($pp[6].Splice -gt 0 -and $p18.Choice -ceq 'LONGUEUR_BLOC' -and $p18.Why -ceq 'HORS_TOUR' -and $p18.Splice -eq 0 -and $p18.Trans -eq -1) "en-tete du tour 1 qui finit au point ($($pp[6].Splice) tics) : point au-dela du tour, HORS_TOUR, valeur 0 ; $(Get-RcDesc $p18)"
$ni = [byte[]]$scp.Clone(); $ni[8] = 0
$plan19 = @([ScpSplice]::Plan($ni))
Chk 'P19' ($plan19.Count -eq 13 -and @($plan19 | Where-Object { $_.State -ceq 'NON_INDEXE' -and $_.Splice -eq 0 -and $_.Choice -ceq '' }).Count -eq 13) "fichier sans drapeau INDEXED (gw y retirerait le premier tour) : NON_INDEXE sur les $($plan19.Count) pistes, aucun point (avec le drapeau, piste 6 : $($pp[6].Splice) tics)"

'--- D. ScpStats.SpliceDiff'
function New-RcRevs([int[]]$k, [int]$n, [double]$cell) {
    $l = New-Object 'System.Collections.Generic.List[int[]]'
    for ($r = 0; $r -lt $n; $r++) { $l.Add((ConvertTo-RcNs $k $cell)) }
    return , $l
}
function New-RcSlip([int[]]$k, [int]$n, [int]$revs, [double]$cell) {
    # Copie dont les tours 1 et suivants commencent par une jonction decalee de $n cellules (ajoutees au premier intervalle,
    # ou retirees a partir de lui), comme les temoins fabriques des essais
    $l = New-Object 'System.Collections.Generic.List[int[]]'
    for ($r = 0; $r -lt $revs; $r++) {
        $c = [int[]]$k.Clone()
        if ($r -gt 0 -and $n -gt 0) { $c[0] += $n }
        elseif ($r -gt 0 -and $n -lt 0) {
            $rem = -$n; $i = 0
            while ($rem -ge $c[$i]) { $rem -= $c[$i]; $i++ }
            $t = New-Object int[] ($c.Length - $i); [array]::Copy($c, $i, $t, 0, $t.Length); $t[0] -= $rem; $c = $t
        }
        $l.Add((ConvertTo-RcNs $c $cell))
    }
    return , $l
}
$origK = $trk[6]
$orig = New-RcRevs $origK 3 2000
$w = 3e6
$d1 = [ScpStats]::SpliceDiff($orig, (New-RcRevs $origK 3 2000), 0, 0, $w, 8)
Chk 'D1' ($null -ne $d1 -and $d1.DataMiss -eq 0 -and $d1.Anchors -ge 8 -and $d1.Pairs -eq 2) "copie identique : aucun bloc different (calage $($d1.Shift), $($d1.Anchors) blocs uniques retrouves, $($d1.Pairs) paires)"
$d2 = @()
foreach ($n in @(1, 3, 7, -1, -3, -7)) { $r = [ScpStats]::SpliceDiff($orig, (New-RcSlip $origK $n 3 2000), 0, 0, $w, 8); $d2 += , @($n, $r) }
$d2ok = @($d2 | Where-Object { $null -ne $_[1] -and $_[1].DataMiss -gt 0 })
Chk 'D2' ($d2ok.Count -eq 6) "glissement a l index de +1, +3, +7, -1, -3, -7 cellules dans les donnees : vu a chaque fois ($(@($d2 | ForEach-Object { if ($null -eq $_[1]) { "$($_[0]) : non comparable" } else { "$($_[0]) : $($_[1].DataMiss) bloc(s)" } }) -join ' ; '))"
$fast = New-Object 'System.Collections.Generic.List[int[]]'
foreach ($rv in $orig) { $c = New-Object int[] $rv.Length; for ($i = 0; $i -lt $rv.Length; $i++) { $c[$i] = [int][math]::Round($rv[$i] * 1.002) }; $fast.Add($c) }
$d3 = [ScpStats]::SpliceDiff($orig, $fast, 0, 0, $w, 8)
Chk 'D3' ($null -ne $d3 -and $d3.DataMiss -eq 0) "vitesse de la copie x 1,002, sans glissement : aucun faux positif ($($d3.DataMiss) bloc)"
$rot = Join-Rc @((Split-Rc $origK 300)[1], (Split-Rc $origK 300)[0])     # index de la copie decale de 300 cellules
$d4 = [ScpStats]::SpliceDiff($orig, (New-RcRevs $rot 3 2000), 0, 0, $w, 8)
Chk 'D4' ($null -ne $d4 -and $d4.DataMiss -eq 0 -and $d4.Shift -ne $d1.Shift) "copie lue avec l index ailleurs (300 cellules) : calage sur le contenu ($($d4.Shift) intervalles contre $($d1.Shift)), aucun bloc different"
$zK = Join-Rc @((New-RcZeros 50), (New-RcGap $G), $script:SyncK, (New-RcData ($D - 1600)), (New-RcZeros 50))
$d5 = @(); foreach ($n in @(2, 3, -2)) { $d5 += , ([ScpStats]::SpliceDiff((New-RcRevs $zK 3 2000), (New-RcSlip $zK $n 3 2000), 0, 0, 6e6, 8)) }
Chk 'D5' (@($d5 | Where-Object { $null -ne $_ -and $_.DataMiss -eq 0 }).Count -eq 3) "LIMITE CONNUE (faux negatif) : glissement de +2, +3, -2 cellules dans une zone de zeros autour de l index : non vu (blocs dans une zone vide de l original, toleres : $(@($d5 | ForEach-Object { if ($_) { $_.TolX + $_.TolY } }) -join ', '))"
$mi = New-Object 'System.Collections.Generic.List[int[]]'
foreach ($rv in $orig) { $c = [int[]]$rv.Clone(); $c[4000] += 6000; $mi.Add($c) }
$d6 = [ScpStats]::SpliceDiff($orig, $mi, 0, 0, $w, 8)
Chk 'D6' ($null -ne $d6 -and $d6.DataMiss -eq 0) "decalage de 3 cellules loin de l index (environ 25 ms) : hors de la fenetre de +/- 3 ms, non vu ici"
$one = New-Object 'System.Collections.Generic.List[int[]]'; $one.Add($orig[0])
$hd = New-RcRevs $origK 3 1000
$holed = New-Object 'System.Collections.Generic.List[int[]]'; $holed.Add($orig[0]); $holed.Add($null)
$d7 = @(([ScpStats]::SpliceDiff($orig, $one, 0, 0, $w, 8)), ([ScpStats]::SpliceDiff($hd, $hd, 0, 0, $w, 8)), ([ScpStats]::SpliceDiff($orig, $holed, 0, 0, $w, 8)), ([ScpStats]::SpliceDiff($orig, $orig, 0, 0, $w, 100000)), ([ScpStats]::SpliceDiff($null, $orig, 0, 0, $w, 8)), ([ScpStats]::SpliceDiff($orig, $orig, 0, 0, 0, 8)))
Chk 'D7' (@($d7 | Where-Object { $null -ne $_ }).Count -eq 0) "non comparable (null) : copie a un tour, haute densite, tour absent, calage sous le minimum de blocs, original absent, fenetre nulle"
function Set-RcDefect([int[]]$f, [int[]]$at) {
    # Erreur de lecture fabriquee : a chaque position, deux intervalles voisins de longueurs differentes echanges
    # (contenu change, duree du tour gardee)
    $c = [int[]]$f.Clone()
    foreach ($i0 in $at) { $i = $i0; while ($c[$i] -eq $c[$i + 1]) { $i++ }; $v = $c[$i]; $c[$i] = $c[$i + 1]; $c[$i + 1] = $v }
    return , $c
}
function New-RcList([object[]]$revs) { $l = New-Object 'System.Collections.Generic.List[int[]]'; foreach ($x in $revs) { $l.Add([int[]]$x) }; return , $l }
$at = [int[]]@(100, 200, 300)
$c8a = New-RcList @($orig[0], $orig[1], (Set-RcDefect $orig[2] $at))
$c8b = New-RcList @($orig[0], (Set-RcDefect $orig[1] $at), (Set-RcDefect $orig[2] $at))
$d8a = [ScpStats]::SpliceDiff($orig, $c8a, 0, 0, $w, 8); $d8b = [ScpStats]::SpliceDiff($orig, $c8b, 0, 0, $w, 8)
Chk 'D8' ($null -ne $d8a -and $d8a.DataMiss -eq 0 -and $d8a.Pairs -eq 2 -and $d8a.Detail -match '(^| )([1-9]|0/[1-9])' -and $null -ne $d8b -and $d8b.DataMiss -gt 0) "erreur de lecture au debut du seul tour 2 de la copie : rien, la paire 0-1 est saine (paires $($d8a.Detail)) ; aux tours 1 et 2 : vue ($($d8b.DataMiss) bloc(s), paires $($d8b.Detail))"
$n0 = $orig[0].Length
$orig9 = Set-RcDefect $orig[0] ([int[]]@(($n0 - 300), ($n0 - 200), ($n0 - 100)))
$d9 = [ScpStats]::SpliceDiff((New-RcList @($orig9, $orig[1], $orig[2])), (New-RcRevs $origK 3 2000), 0, 0, $w, 8)
$d9r = [ScpStats]::SpliceDiff((New-RcList @($orig9, $orig[1])), (New-RcRevs $origK 3 2000), 0, 0, $w, 8)
Chk 'D9' ($null -ne $d9 -and $d9.RefRev -eq 1 -and $d9.DataMiss -eq 0 -and $null -ne $d9r -and $d9r.RefRev -eq 0 -and $d9r.DataMiss -gt 0) "erreur de lecture a la fin du tour 0 de l original : tour de reference 1, rien ($($d9.DataMiss) bloc) ; avec le seul tour 0 de reference (original a 2 tours) : $($d9r.DataMiss) bloc(s)"
function Set-RcX([System.Collections.Generic.List[int[]]]$revs) {
    # Premier 3T a partir du rang 150 de chaque tour lu 7 000 ns (3,5 cellules : hors classe)
    $l = New-Object 'System.Collections.Generic.List[int[]]'
    foreach ($rv in $revs) { $c = [int[]]$rv.Clone(); $i = 150; while ($c[$i] -ne 6000) { $i++ }; $c[$i] = 7000; $l.Add($c) }
    return , $l
}
$d10 = [ScpStats]::SpliceDiff((Set-RcX $orig), (New-RcRevs $origK 3 2000), 0, 0, $w, 8)
$d10r = [ScpStats]::SpliceDiff($orig, (Set-RcX (New-RcRevs $origK 3 2000)), 0, 0, $w, 8)
Chk 'D10' ($null -ne $d10 -and $d10.DataMiss -eq 0 -and ($d10.TolX + $d10.TolY) -gt 0 -and $null -ne $d10r -and $d10r.DataMiss -gt 0) "intervalle hors classe de l original pres de l index, relu en 3T dans la copie : bloc tolere ($($d10.TolX)/$($d10.TolY)), rien ; hors classe dans la copie seulement : vu ($($d10r.DataMiss) bloc(s))"
$gK = $trk[0]
$d11 = @(); foreach ($n in @(1, 3, 7, -3)) { $d11 += , ([ScpStats]::SpliceDiff((New-RcRevs $gK 3 2000), (New-RcSlip $gK $n 3 2000), 0, 0, 6e6, 8)) }
Chk 'D11' (@($d11 | Where-Object { $null -ne $_ -and $_.DataMiss -eq 0 }).Count -eq 4) "glissement de +1, +3, +7, -3 cellules dans le gap autour de l index : rien (blocs toleres : $(@($d11 | ForEach-Object { if ($_) { $_.TolX + $_.TolY } else { 'non comparable' } }) -join ', '))"

'--- R. ScpStats.Regularize'
$kR = New-RcData 60000
$fl = New-Object int[] $kR.Length
for ($i = 0; $i -lt $kR.Length; $i++) {
    $c = 2000 + 4 * [math]::Sin($i / 3000.0)                       # vitesse lente variable, gardee par la cellule locale
    $fl[$i] = [int]([math]::Round(($kR[$i] * $c + $script:Rnd.Next(-90, 91)) / 25.0) * 25)
}
foreach ($i in @(5000, 9000, 13000)) { $fl[$i] = 7000 }            # hors classe (3,5 cellules)
$fl[17000] = 30000                                                  # trou
$cellR = [ScpStats]::Analyze($fl, 0).Cell
$keep = 1000000
$o0 = [ScpStats]::Regularize($fl, $cellR, $keep, 0)
$o40 = [ScpStats]::Regularize($fl, $cellR, $keep, 40)
$cIn = [ScpStats]::Classes($fl, $cellR)
Chk 'R1' ($o0.Length -eq $fl.Length -and [ScpStats]::Classes($o0, $cellR) -ceq $cIn -and [ScpStats]::Classes($o40, $cellR) -ceq $cIn) "memes classes avant et apres, precompensation 0 et 40 ns ($($fl.Length) intervalles)"
$sIn = Get-RcSum $fl; $s0 = Get-RcSum $o0; $s40 = Get-RcSum $o40
Chk 'R2' ([math]::Abs($s0 - $sIn) -le 13 -and [math]::Abs($s40 - $sIn) -le 13) "duree du tour conservee a la resolution pres : ecart $($s0 - $sIn) ns et $($s40 - $sIn) ns"
[long]$t = 0; $head = 0; while ($t -lt $keep) { $t += $fl[$head]; $head++ }
[long]$t = 0; $tail = 0; while ($t -lt $keep) { $t += $fl[$fl.Length - 1 - $tail]; $tail++ }
$bad = 0
for ($i = 0; $i -lt $head; $i++) { if ($o40[$i] -ne $fl[$i]) { $bad++ } }
for ($i = $fl.Length - $tail; $i -lt $fl.Length; $i++) { if ($o40[$i] -ne $fl[$i]) { $bad++ } }
foreach ($i in @(5000, 9000, 13000, 17000)) { if ($o40[$i] -ne $fl[$i]) { $bad++ } }
$inner = 0; for ($i = $head + 1; $i -lt $fl.Length - $tail - 1; $i++) { if ($o0[$i] -ne $fl[$i]) { $inner++ } }
Chk 'R3' ($bad -eq 0 -and $inner -gt 1000) "intervalles bruts intacts : $head au debut et $tail a la fin (1 ms), 3 hors classe et 1 trou ($bad different(s)) ; $inner intervalles interieurs modifies"
$jIn = [ScpStats]::Analyze($fl, 0).Jitter; $jOut = [ScpStats]::Analyze($o0, 0).Jitter
Chk 'R4' ($jIn -gt 40 -and $jOut -lt 20) ("jitter des 2T : {0:N1} ns avant, {1:N1} ns apres" -f $jIn, $jOut)
$exk = New-Object int[] $kR.Length; for ($i = 0; $i -lt $kR.Length; $i++) { $exk[$i] = [int]($kR[$i] * 2010) }
$o5 = [ScpStats]::Regularize($exk, 2010.0, 0, 0)
$dev = 0; for ($i = 0; $i -lt $o5.Length; $i++) { $dd = [math]::Abs($o5[$i] - $kR[$i] * 2010); if ($dd -gt $dev) { $dev = $dd } }
Chk 'R5' ($dev -le 25 -and ($o5[0] % 25) -eq 0) "precompensation nulle, cellule exacte de 2 010 ns : chaque intervalle a k x 2 010 ns a la resolution de 25 ns pres (ecart maximal $dev ns)"
$motif = [int[]]@(2, 2, 2, 3, 2, 3, 2, 2, 2, 4, 2, 4, 2, 2, 2, 3, 2, 3, 2, 2, 2, 2, 2, 4, 2, 2, 2)
$kP = [int[]](@(2, 3, 4) * 40 + $motif + @(2, 3, 4) * 40)
$fP = New-Object int[] $kP.Length; for ($i = 0; $i -lt $kP.Length; $i++) { $fP[$i] = $kP[$i] * 2000 }
$b = 120
function Test-RcNear($v, $want) { return ([math]::Abs($v - $want) -le 25) }
function Get-RcPrecExpect([int[]]$k, [bool[]]$raw, [double]$cell, [int]$p) {
    # Regle de gw recalculee independamment : 2T -p par voisin de 3 ou 4 cellules, 3T et 4T +p par voisin de 2 cellules,
    # jamais entre un intervalle et un voisin brut ; intervalle brut : k x cellule
    $e = New-Object int[] $k.Length
    for ($i = 0; $i -lt $k.Length; $i++) {
        $v = $k[$i] * $cell
        if (-not $raw[$i]) {
            foreach ($j in @(($i - 1), ($i + 1))) {
                if ($j -lt 0 -or $j -ge $k.Length -or $raw[$j]) { continue }
                if ($k[$i] -eq 2 -and ($k[$j] -eq 3 -or $k[$j] -eq 4)) { $v -= $p }
                elseif (($k[$i] -eq 3 -or $k[$i] -eq 4) -and $k[$j] -eq 2) { $v += $p }
            }
        }
        $e[$i] = [int]$v
    }
    return , $e
}
$oP1 = [ScpStats]::Regularize($fP, 2000.0, 0, 40, 1)
$eP = Get-RcPrecExpect $kP (New-Object bool[] $kP.Length) 2000 40
$r6bad = 0; for ($i = 0; $i -lt $kP.Length; $i++) { if ($oP1[$i] -ne $eP[$i]) { $r6bad++ } }
Chk 'R6' ($r6bad -eq 0 -and [ScpStats]::Classes($oP1, 2000) -ceq [ScpStats]::Classes($fP, 2000)) "precompensation 40 ns, resolution 1 ns : $($kP.Length - $r6bad) intervalles sur $($kP.Length) egaux a la regle ; 2T entre 4T et 2T $($oP1[$b]) ns (3 960), 2T entre deux 2T $($oP1[$b + 1]), 3T entre deux 2T $($oP1[$b + 3]) (6 080), 2T entre deux 3T $($oP1[$b + 4]) (3 920), 4T entre deux 2T $($oP1[$b + 9]) (8 080), 2T entre deux 4T $($oP1[$b + 10]) (3 920)"
$oP = [ScpStats]::Regularize($fP, 2000.0, 0, 40)
$oC = [ScpStats]::Regularize($fP, 2000.0, 0, 1000); $oN = [ScpStats]::Regularize($fP, 2000.0, 0, -50); $oZ = [ScpStats]::Regularize($fP, 2000.0, 0, 0)
Chk 'R7' ((Test-RcNear $oC[$b + 4] 3400) -and (Test-RcNear $oC[$b + 5] 6600) -and ((@($oN) -join ',') -ceq (@($oZ) -join ','))) "precompensation de 1 000 ns bornee a 0,15 x 2 000 = 300 ns : 2T entre deux 3T $($oC[$b + 4]) ns (3 400) ; precompensation negative = nulle"
$e1 = [ScpStats]::Regularize($null, 2000.0, 0, 0); $e2 = [ScpStats]::Regularize((New-Object int[] 0), 2000.0, 0, 0)
$r8 = $true
foreach ($cv in @(0.0, -5.0, [double]::NaN)) { $o = [ScpStats]::Regularize($fP, $cv, 0, 40); if ([object]::ReferenceEquals($o, $fP) -or (@($o) -join ',') -cne (@($fP) -join ',')) { $r8 = $false } }
Chk 'R8' ($e1.Length -eq 0 -and $e2.Length -eq 0 -and $r8) "flux absent ou vide : tableau vide ; cellule nulle, negative ou NaN : copie inchangee (nouveau tableau)"
$o9 = [ScpStats]::Regularize($fl, $cellR, 1000000000, 40)
Chk 'R9' ((@($o9) -join ',') -ceq (@($fl) -join ',')) "bouts bruts plus longs que le tour : tour inchange"
# R10 : tour a 2 150 ns par cellule, cellule de l appelant 2 000 ns (7,5 % sous celle du tour), quelques intervalles de
# 10 600 ns (5,3 cellules de 2 000 ns : classe 5). Cellule locale proche de 2 150 : 5 x 2 150 = 10 750 ns sortirait de la
# classe 5 (5,375 cellules) ; precompensation bornee a 300 ns : un 3T de 6 450 ns allonge a 6 750 ns sortirait de la classe 3
$rnG = New-Object System.Random 1016
$kG = New-Object int[] 6000; for ($i = 0; $i -lt 6000; $i++) { $kG[$i] = $rnG.Next(2, 5) }
$fG = New-Object int[] 6000; for ($i = 0; $i -lt 6000; $i++) { $fG[$i] = $kG[$i] * 2150 + $rnG.Next(-60, 61) }   # bruit de +/- 60 ns
$at5 = @(); for ($i = 100; $i -lt 5900; $i += 97) { $fG[$i] = 10600; $at5 += $i }
$cG = [ScpStats]::Classes($fG, 2000)
$oG0 = [ScpStats]::Regularize($fG, 2000.0, 0, 0); $oGp = [ScpStats]::Regularize($fG, 2000.0, 0, 1000)
$raw5 = @($at5 | Where-Object { $oG0[$_] -ne 10600 -or $oGp[$_] -ne 10600 }).Count
$mod = 0; for ($i = 0; $i -lt 6000; $i++) { if ($fG[$i] -ne 10600 -and $oG0[$i] -ne $fG[$i]) { $mod++ } }
$long3 = 0; for ($i = 1; $i -lt 5999; $i++) { if ($kG[$i] -eq 3 -and $fG[$i] -ne 10600 -and ($kG[$i - 1] -eq 2 -or $kG[$i + 1] -eq 2) -and $oGp[$i] -gt 6600) { $long3++ } }
Chk 'R10' ($cG.Contains('5') -and [ScpStats]::Classes($oG0, 2000) -ceq $cG -and [ScpStats]::Classes($oGp, 2000) -ceq $cG -and $raw5 -eq 0 -and $mod -gt 1000 -and $long3 -eq 0) "garde de classe (cellule de l appelant 2 000 ns, tour a 2 150) : memes classes avant et apres, precompensation 0 et 1 000 ns (bornee a 300) ; $($at5.Count) intervalles de 5 cellules restes bruts ($raw5 modifie(s)) ; $mod autres intervalles regularises ; $long3 3T voisin d un 2T allonge au-dela de 6 600 ns"
$kK = [int[]](@(3, 2, 3, 2) + @(2, 3, 4) * 40 + @(2, 3, 2, 3))
$fK = New-Object int[] $kK.Length; for ($i = 0; $i -lt $kK.Length; $i++) { $fK[$i] = $kK[$i] * 2000 }
$oK = [ScpStats]::Regularize($fK, 2000.0, 6000, 40, 1)
$rawK = New-Object bool[] $kK.Length; $rawK[0] = $true; $rawK[$kK.Length - 1] = $true   # 3T qui commence dans les 6 000 ns du debut, qui finit dans ceux de la fin
$eK = Get-RcPrecExpect $kK $rawK 2000 40
$r11bad = 0; for ($i = 0; $i -lt $kK.Length; $i++) { if ($oK[$i] -ne $eK[$i]) { $r11bad++ } }
$nK = $kK.Length
Chk 'R11' ($r11bad -eq 0 -and $oK[0] -eq 6000 -and $oK[1] -eq 3960 -and $oK[$nK - 1] -eq 6000 -and $oK[$nK - 2] -eq 3960) "bouts bruts de 6 000 ns : 3T brut intact ($($oK[0]) et $($oK[$nK - 1]) ns), 2T voisin precompense du seul cote du 3T regularise ($($oK[1]) et $($oK[$nK - 2]) ns, et non 3 920) ; $($nK - $r11bad) sur $nK egaux a la regle"

function Get-RcShift([int[]]$a, [int[]]$b, [int[]]$at) {
    # Deplacement des transitions de $b par rapport a $a : Max (toutes), At (plus grand aux bords des intervalles $at)
    $mark = New-Object 'System.Collections.Generic.HashSet[int]'; foreach ($i in $at) { [void]$mark.Add($i - 1); [void]$mark.Add($i) }
    [long]$d = 0; [long]$mx = 0; [long]$ma = 0
    for ($i = 0; $i -lt $a.Length; $i++) {
        $d += $b[$i] - $a[$i]; $m = [math]::Abs($d)
        if ($m -gt $mx) { $mx = $m }
        if ($m -gt $ma -and $mark.Contains($i)) { $ma = $m }
    }
    return @{ Max = $mx; At = $ma }
}
# R12 : tour bruite de 2 000 ns par cellule ; endroits hors classe fabriques, dont le court de 2 700 ns entre deux 2T de
# 3 675 et 3 525 ns (9 900 ns, 5 cellules a 100 ns pres : voisins ramenes a 4 000 ns, l endroit s allongerait de 800 ns)
$rn12 = New-Object System.Random 1217
$k12 = New-Object int[] 8000; $f12 = New-Object int[] 8000
for ($i = 0; $i -lt 8000; $i++) { $k12[$i] = $rn12.Next(2, 5); $f12[$i] = $k12[$i] * 2000 + $rn12.Next(-90, 91) }
$spots = [ordered]@{ 'court' = @(1000, @(3675, 2700, 3525)); 'long' = @(2000, @(6400, 4750, 4300)); 'trou' = @(3000, @(3700, 30000, 4250)); 'double' = @(4000, @(3650, 2700, 7000, 6350)); 'pres de l autre' = @(4500, @(3650, 2700, 3600, 2700, 3650)) }
foreach ($s in $spots.Values) { for ($j = 0; $j -lt $s[1].Count; $j++) { $f12[$s[0] + $j] = $s[1][$j] } }
$bad12 = @(); $x12 = @(); $rawAt = @()
foreach ($p12 in @(0, 40)) {
    $o12 = [ScpStats]::Regularize($f12, 2000.0, 0, $p12, 1)
    foreach ($n in $spots.Keys) {
        $i0 = $spots[$n][0]; $m = $spots[$n][1].Count
        for ($j = 0; $j -lt $m; $j++) { if ($p12 -eq 0) { $rawAt += ($i0 + $j) }; if ($o12[$i0 + $j] -ne $f12[$i0 + $j]) { $bad12 += "$n rang $j : $($f12[$i0 + $j]) -> $($o12[$i0 + $j])" } }
        if ($o12[$i0 - 1] -eq $f12[$i0 - 1] -and $o12[$i0 - 2] -eq $f12[$i0 - 2] -and $o12[$i0 + $m] -eq $f12[$i0 + $m] -and $o12[$i0 + $m + 1] -eq $f12[$i0 + $m + 1]) { $bad12 += "$n : plus que les voisins immediats bruts" }
    }
    if ([ScpStats]::Classes($o12, 2000) -cne [ScpStats]::Classes($f12, 2000)) { $bad12 += "classes changees ($p12 ns)" }
    $x12 += , (Get-RcShift $f12 $o12 $rawAt)
}
# Hors classe au ras des bouts bruts (3 intervalles du debut et de la fin) : aucun effet de bord
$f12b = [int[]]$f12.Clone(); $f12b[0] = 2700; $f12b[7999] = 2700
$o12b = [ScpStats]::Regularize($f12b, 2000.0, 0, 0, 1)
if ($o12b[0] -ne 2700 -or $o12b[1] -ne $f12b[1] -or $o12b[7999] -ne 2700 -or $o12b[7998] -ne $f12b[7998]) { $bad12 += 'hors classe au premier et au dernier intervalle' }
Chk 'R12' ($bad12.Count -eq 0) "hors classe et ses voisins immediats bruts ($($spots.Count) endroits, premier et dernier intervalle du tour), precompensation 0 et 40 ns, memes classes ; ecarts : $(if ($bad12.Count) { @($bad12 | Select-Object -First 4) -join ' | ' } else { 'aucun' })"
$lim = [ScpStats]::RegularMaxDrift
Chk 'R13' ($lim -gt 0 -and $lim -le 0.5 -and $x12[0].At -le 1 -and $x12[1].At -le 1 -and $x12[0].Max -gt 0 -and $x12[0].Max -le ($lim * 2000 + 1) -and $x12[1].Max -le ($lim * 2000 + 41)) "duree entre deux reperes : intervalles bruts deplaces de $($x12[0].At) et $($x12[1].At) ns au plus (precompensation 0 et 40 ns) ; transition la plus deplacee : $($x12[0].Max) et $($x12[1].Max) ns (borne $lim cellule = $([int]($lim * 2000)) ns, plus la precompensation)"
# R14 : 400 fois 2T de 4 250 ns (2,125 cellules), puis 400 fois 4T de 7 500 ns (3,75), quatre fois : la moyenne sur +/- 32
# intervalles melange les deux a chaque frontiere ; sans la borne, les transitions voisines derivent de plus d une cellule
$f14 = New-Object int[] 3200
for ($i = 0; $i -lt 3200; $i++) { $f14[$i] = $(if (([math]::Floor($i / 400) % 2) -eq 0) { 4250 } else { 7500 }) }
$o14 = [ScpStats]::Regularize($f14, 2000.0, 0, 0, 1)
$x14 = Get-RcShift $f14 $o14 @()
$dv = 0.0; $free = 0.0   # derive sans la borne, recalculee ici : k x cellule locale
for ($i = 0; $i -lt 800; $i++) {
    [double]$sf = 0; $sk = 0
    for ($j = [math]::Max(0, $i - 32); $j -le $i + 32; $j++) { $sf += $f14[$j]; $sk += $(if ($f14[$j] -eq 4250) { 2 } else { 4 }) }
    $dv += $(if ($f14[$i] -eq 4250) { 2 } else { 4 }) * $sf / $sk - $f14[$i]; if ([math]::Abs($dv) -gt $free) { $free = [math]::Abs($dv) }
}
$chg = 0; for ($i = 0; $i -lt 3200; $i++) { if ($o14[$i] -ne $f14[$i]) { $chg++ } }
Chk 'R14' ($free -gt 2000 -and $x14.Max -le ($lim * 2000 + 1) -and $chg -gt 0 -and [ScpStats]::Classes($o14, 2000) -ceq [ScpStats]::Classes($f14, 2000) -and [math]::Abs((Get-RcSum $o14) - (Get-RcSum $f14)) -le 1) "suites longues de 2T longs et de 4T courts : transition la plus deplacee $($x14.Max) ns (sans la borne : $([int]$free) ns), $chg intervalles changes, memes classes, meme duree"

function Get-RcLocal([int[]]$a, [int[]]$b) {
    # Plus grand changement de duree, de $a a $b, sur 2 a 10 intervalles de suite
    $d = New-Object long[] ($a.Length + 1); for ($i = 0; $i -lt $a.Length; $i++) { $d[$i + 1] = $d[$i] + $b[$i] - $a[$i] }
    [long]$mx = 0
    for ($i = 0; $i -lt $a.Length; $i++) {
        if ($d[$i] -eq 0 -and $b[$i] -eq $a[$i]) { continue }
        for ($w = 2; $w -le 10 -and $i + $w -le $a.Length; $w++) { $x = [math]::Abs($d[$i + $w] - $d[$i]); if ($x -gt $mx) { $mx = $x } }
    }
    return $mx
}
# R15 : tour bruite de 2 000 ns par cellule ; trois 2T de 3 500, 3 350 et 3 750 ns de suite (10 600 ns, chacun dans sa
# classe, aucun hors classe : ramenes tous a 4 000 ns, l endroit s allongerait de 1 400 ns, 0,7 cellule), deux seulement,
# trois 2T trop longs, un groupe au premier intervalle du tour ; une transition seule deplacee de 400 ns (4 400 puis 3 600 :
# corrigee ; au-dela de RegularMaxLocal, 500 ns, elle resterait brute comme le reste)
$rn15 = New-Object System.Random 1512
$f15 = New-Object int[] 6000; for ($i = 0; $i -lt 6000; $i++) { $f15[$i] = $rn15.Next(2, 5) * 2000 + $rn15.Next(-60, 61) }
for ($i = 2990; $i -lt 3030; $i++) { $f15[$i] = 4000 }; for ($i = 4990; $i -lt 5010; $i++) { $f15[$i] = 4000 }
$sp15 = [ordered]@{ 'trois courts' = @(1000, @(3500, 3350, 3750)); 'au milieu de 2T' = @(3000, @(3500, 3350, 3750)); 'deux courts' = @(2000, @(3400, 3420)); 'trois longs' = @(4000, @(4500, 4620, 4300)); 'debut du tour' = @(0, @(3500, 3350, 3750)) }
foreach ($s in $sp15.Values) { for ($j = 0; $j -lt $s[1].Count; $j++) { $f15[$s[0] + $j] = $s[1][$j] } }
$f15[5000] = 4400; $f15[5001] = 3600
$all15 = [int[]]$f15.Clone(); foreach ($s in $sp15.Values) { for ($j = 0; $j -lt $s[1].Count; $j++) { $all15[$s[0] + $j] = 4000 } }
$bad15 = @(); $lo15 = @(); $ll = [ScpStats]::RegularMaxLocal * 2000
foreach ($p15 in 0, 40) {
    $o15 = [ScpStats]::Regularize($f15, 2000.0, 0, $p15, 1); $lo15 += (Get-RcLocal $f15 $o15)
    foreach ($n in $sp15.Keys) {
        $a0 = $sp15[$n][0]; $m = $sp15[$n][1].Count; [long]$d1 = 0; for ($j = 0; $j -lt $m; $j++) { $d1 += $o15[$a0 + $j] - $f15[$a0 + $j] }
        if ([math]::Abs($d1) -gt $ll + 2 * $p15 + 1) { $bad15 += "$n : $d1 ns" }
    }
    if ([math]::Abs($o15[5000] - 4000) -gt 60 -or [math]::Abs($o15[5001] - 4000) -gt 60) { $bad15 += "transition seule non corrigee : $($o15[5000]), $($o15[5001])" }
    if ([ScpStats]::Classes($o15, 2000) -cne [ScpStats]::Classes($f15, 2000)) { $bad15 += "classes changees ($p15 ns)" }
}
$r15 = 0; $o15 = [ScpStats]::Regularize($f15, 2000.0, 0, 0, 1); for ($i = 0; $i -lt 6000; $i++) { if ($o15[$i] -eq $f15[$i]) { $r15++ } }
$w15 = Get-RcLocal $f15 $all15
Chk 'R15' ([ScpStats]::RegularSpan -eq 10 -and $ll -gt 0 -and $ll -le 500 -and $w15 -ge 1400 -and $lo15[0] -le $ll + 1 -and $lo15[1] -le $ll + 81 -and $bad15.Count -eq 0 -and $r15 -lt 400) "duree de 2 a 10 intervalles de suite changee de $($lo15[0]) et $($lo15[1]) ns au plus (precompensation 0 et 40 ns ; borne $ll ns ; tous ramenes a leur longueur : $w15 ns) ; $r15 intervalles inchanges sur 6000 ; ecarts : $(if ($bad15.Count) { $bad15 -join ' | ' } else { 'aucun' })"

# R16 (12.15 rc3, etape 11) : cellule 2 000 ns ; comptes : 3 380 (2 cellules - 0,31), 4 620, 5 380, 10 620 (5 cellules + 0,31) ;
# pas comptes : 0,29 cellule d ecart, hors classe (plus de 0,35), 6 cellules, trou, intervalles justes
$in16 = @(3380, 4620, 5380, 10620); $no16 = @(3420, 4580, 4720, 5420, 10580, 10720, 12000, 12620, 25000, 4000, 6000)
$b16 = New-Object 'System.Collections.Generic.List[int]'
for ($i = 0; $i -lt 20; $i++) { $b16.Add(4000) }
foreach ($v in $in16) { $b16.Add($v); $b16.Add(4000) }; foreach ($v in $no16) { $b16.Add($v); $b16.Add(6000) }
for ($i = 0; $i -lt 20; $i++) { $b16.Add(4000) }
$f16 = $b16.ToArray(); $g16 = [int[]]$f16.Clone(); $g16[2] = 4620; $g16[$g16.Length - 3] = 4620
$x16 = @([ScpStats]::Ambiguous($f16, 2000, 40000, 0.30), [ScpStats]::Ambiguous($g16, 2000, 40000, 0.30), [ScpStats]::Ambiguous($g16, 2000, 0, 0.30), [ScpStats]::Ambiguous($f16, 2000, 10000000, 0.30),
    [ScpStats]::Ambiguous($null, 2000, 0, 0.30), [ScpStats]::Ambiguous((New-Object int[] 0), 2000, 0, 0.30), [ScpStats]::Ambiguous($f16, [double]::NaN, 0, 0.30), [ScpStats]::Ambiguous($f16, 0, 0, 0.30))
Chk 'R16' (($x16 -join ',') -ceq '4,4,6,0,0,0,0,0') "intervalles ambigus : $($x16 -join ',') (attendu 4 au milieu, 4 avec deux autres dans les bouts, 6 sans bouts, 0 si les bouts couvrent le tour, 0 pour un tour absent ou vide et une cellule NaN ou nulle)"

$nk = ''; if ($script:Fail) { $nk = ' ; non conformes : ' + (@($script:FailIds) -join ', ') }
"=== bilan logic-csharp-raccord : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
