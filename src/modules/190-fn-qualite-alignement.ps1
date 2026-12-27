# ============================== FONCTIONS : QUALITE ET ALIGNEMENT ==============

# ============================== ALIGNEMENT : LOGIQUE ===========================
function Read-ScpFile([string]$path, [int]$cellsPerRev = 0, [switch]$Finger, [switch]$NoIndexZone, [switch]$IdxJoin, [hashtable]$JoinRef = $null) {
    # cellsPerRev > 0 : motif de test connu (calibration) ; la cellule vaut alors duree du tour / nombre de cellules,
    # au lieu de la mediane des intervalles de deux cellules, qui derive quand le decalage residuel est grand.
    # 12.8.2 (S10 a S12) : hors calibration, post-traitement de chaque piste (Set-ScpTrackPost) : premier intervalle de
    # la lecture et zone de l index non comptes, stabilite sur tours alignes ; la calibration (cellsPerRev > 0) garde
    # le comptage d avant (courbes inchangees). -NoIndexZone : index synthetique connu de l appelant (--fake-index) :
    # zone de l index comptee comme le reste de la piste ; de meme pour un SCP non cale sur l index (en-tete, bit 0 des
    # drapeaux, comme gw : image/scp.py) et pour des tours plus courts qu une rotation (secteurs durs lus comme des
    # index : Set-ScpTrackPost, ScpIdxMinRevNs). Revue 12.8.2 : echec du post-traitement d une piste (comptage d avant
    # pour cette piste) : une ligne de journal par fichier, avec le premier message.
    # 12.14 : -IdxJoin : trou du raccord d ecriture d un duplicateur pres de l index non compte (Set-ScpTrackPost,
    # Get-ScpIdxJoinDrop) ; demande par la mesure d une disquette (Invoke-AlignAnalysis) et, 12.15, par la lecture de
    # l original d une restauration (Complete-RestoreRead, 300, 040 ; piste qui garde un autre trou remise par
    # Undo-ScpIdxJoinDrop, jugee comme en 12.14) : ni le controle apres ecriture (170, copie d une
    # restauration comprise), ni la detection du format (185), ni l image a ecrire (140), ni la calibration
    # (cellsPerRev > 0 : aucun post-traitement).
    # Sans -IdxJoin : comme avant.
    # 12.15 rc2 (A4) : -JoinRef (controle de la copie d une restauration de flux, Invoke-WriteCheckAnalysis, 170) : numero
    # de piste -> @{ Ranges (plages du raccord de l original, Get-ScpJoinRef) ; ShiftNs (decalage du contenu de la copie,
    # Compare-TrackSplice, 170) } : raccord recopie tolere (Get-ScpJoinTol) ; piste absente : comme sans le parametre
    $d = [System.IO.File]::ReadAllBytes($path)
    if ([System.Text.Encoding]::ASCII.GetString($d, 0, 3) -ne 'SCP') { throw (T 'Fichier SCP invalide') }
    $revs = $d[5]
    $zone = (-not $NoIndexZone) -and ((($d[8] -band 1) -eq 1) -or $revs -eq 1)
    $script:ScpPostFail = @{ N = 0; Msg = '' }
    $tracks = @{}
    # 12.12 (vitesse) : decodage et analyse de chaque tour, stabilite d un tour a l autre et, sur demande, empreinte :
    # toutes les pistes en parallele (ScpStats.AnalyzeFile, 030 : memes appels que la boucle d avant, memes resultats,
    # pistes rendues dans l ordre de la table). Stabilite et empreinte : hors calibration et en double densite seulement
    # (cellule de 1,7 a 2,3 us, long tracks compris : en haute densite, la cellule estimee sur les intervalles de 3 a
    # 5 us est fausse et les classes aussi). Le post-traitement de chaque piste reste ici, piste apres piste
    foreach ($tk in [ScpStats]::AnalyzeFile($d, $cellsPerRev, [bool]$Finger)) {
        $list = @(foreach ($rv in $tk.Revs) { $rv })   # tableau d objets, comme la liste construite tour par tour jusqu a la 12.11
        $jr = $null; if ($null -ne $JoinRef -and $JoinRef.ContainsKey([int]$tk.Tn)) { $jr = $JoinRef[[int]$tk.Tn] }
        if ($cellsPerRev -le 0 -and $list.Count -gt 0) { Set-ScpTrackPost $tk.Flux $list $zone ([bool]$IdxJoin) $jr }
        $tracks[[int]$tk.Tn] = $list
    }
    if ($script:ScpPostFail.N -gt 0) {
        Append-Log ((T "Analyse SCP : calcul 12.8.2 des erreurs et de la stabilité en échec sur {0} piste(s), jugée(s) comme dans les versions précédentes : {1}") -f "$($script:ScpPostFail.N)", "$($script:ScpPostFail.Msg)")
    }
    return $tracks
}

function Read-ScpTrackFlux([string]$path, [int]$tn, [byte[]]$data = $null) {
    # Flux brut de chaque tour d une piste d un SCP (sonde de la restauration en flux). 12.15 rc2 (B1) : $data, octets du
    # fichier deja lus par l appelant (zones des pistes d un original : une seule lecture du fichier) ; sans lui, comme avant
    if ($null -ne $data) { $d = $data } else { $d = [System.IO.File]::ReadAllBytes($path) }
    if ([System.Text.Encoding]::ASCII.GetString($d, 0, 3) -ne 'SCP') { throw (T 'Fichier SCP invalide') }
    $revs = $d[5]; $res = ($d[11] + 1) * 25
    $fl = New-Object 'System.Collections.Generic.List[int[]]'
    if ($tn -lt 0 -or $tn -ge 168) { return ,$fl }
    $o = [BitConverter]::ToUInt32($d, 16 + 4 * $tn)
    if ($o -eq 0) { return ,$fl }
    for ($r = 0; $r -lt $revs; $r++) {
        $ln   = [BitConverter]::ToUInt32($d, $o + 8 + 12 * $r)
        $doff = [BitConverter]::ToUInt32($d, $o + 12 + 12 * $r)
        $fl.Add([ScpStats]::Decode($d, [int]($o + $doff), [int]$ln, $res))
    }
    return ,$fl
}

function Get-FluxSplicePlan([string]$path, [byte[]]$data = $null) {
    # 12.15 rc2 (A2) : point de fin d ecriture de chaque piste d un flux SCP (ScpSplice.Plan, 030 : 3 premiers tours), pour
    # la restauration en copie de flux (Complete-RestoreRead, 300 ; ecriture du bloc WRSP : etape 5). $data : octets du
    # fichier deja lus par l appelant (sinon lus ici). Resultat garde pour le meme fichier (chemin, taille, date). Rend
    # $null si le fichier est illisible, sinon @{ Tracks ('c.h' -> SplicePlan) ; Points (pistes avec un point, valeur WRSP
    # > 0) ; Data (pistes dont l index tombe dans des donnees : etats DONNEES*, VIDE_NON_PROUVE, SANS_SYNCHRO_RICHE) ; Risk
    # (pistes de Data sans point) }. UN_TOUR et NON_INDEXE : ni Data ni Risk (pas d ecriture d un flux a un tour ; sans
    # index, gw n ecrit pas de bloc WRSP)
    $fi = $null
    try { $fi = Get-Item -LiteralPath $path -ErrorAction Stop } catch { return $null }
    $key = "$($fi.FullName)|$($fi.Length)|$($fi.LastWriteTimeUtc.Ticks)"
    if ($script:FluxSplicePlanCache -and [string]$script:FluxSplicePlanCache.Key -ceq $key) { return $script:FluxSplicePlanCache.Res }
    $all = $null
    try {
        if ($null -eq $data) { $data = [System.IO.File]::ReadAllBytes($fi.FullName) }
        $all = @([ScpSplice]::Plan($data))
    } catch { return $null }
    $res = @{ Tracks = @{}; Points = @(); Data = @(); Risk = @() }
    foreach ($p in $all) {
        if ($null -eq $p) { continue }
        $k = "$([math]::Floor([int]$p.Tn / 2)).$([int]$p.Tn % 2)"
        $res.Tracks[$k] = $p
        $st = [string]$p.State
        $inData = ($st.StartsWith('DONNEES') -or $st -ceq 'VIDE_NON_PROUVE' -or $st -ceq 'SANS_SYNCHRO_RICHE')
        if ([int64]$p.Splice -gt 0) { $res.Points += $k }
        if ($inData) { $res.Data += $k; if ([int64]$p.Splice -le 0) { $res.Risk += $k } }
    }
    $script:FluxSplicePlanCache = @{ Key = $key; Res = $res }
    return $res
}

# --- 12.15 rc2 (B1) : zones de cellule decalee d une piste protegee -----------------------------------------------------
# Constat des essais de la 12.15 : une protection contre la copie ecrit des zones de la piste a une cellule decalee de
# quelques pour cent (une plus courte, une plus longue). Classes a la cellule de la piste, leurs intervalles sortent de leur
# classe : la piste etait « hors norme » ou « critique » selon le lecteur qui lisait l original, et la copie, qui reproduit
# ces zones, etait jugee faible. Ces fonctions trouvent les zones sans decodeur et sans nouveau C# (ScpStats.Classes et
# ScpStats.Analyze de 030 sur des segments du flux), puis comparent les zones de la copie a celles de l original
# (constantes ScpCz*, 040). Utilisees par la restauration en copie de flux seulement : lecture de l original
# (Complete-RestoreRead, 300) et controle de la copie (Set-RepZoneVerdicts, 170).
function Get-ScpCzWindows([int[]]$f, [double]$cell) {
    # Decalage de la cellule locale de chaque fenetre de ScpCzWin intervalles d un tour (fenetres commencant avant
    # n - ScpCzWin / 2 ; la derniere peut etre plus courte) : cellule locale = somme des intervalles classes / somme de leurs
    # classes (ScpStats.Classes a la cellule du tour) ; Off = cellule locale / cellule du tour - 1, 0 pour une fenetre sans
    # intervalle classe. Rend @{ Off ; I0 (premier intervalle) ; Len ; T0 ; T1 (debut et fin en ns depuis l index) },
    # tableaux de meme longueur. Boucle PowerShell sur les fenetres et sur les seuls intervalles hors classe, sommes en code
    # natif (Linq)
    $w = [int]$script:ScpCzWin; $n = $f.Length
    $s = [ScpStats]::Classes($f, $cell)
    $off = [System.Collections.Generic.List[double]]::new(); $i0 = [System.Collections.Generic.List[int]]::new(); $ln = [System.Collections.Generic.List[int]]::new()
    $t0 = [System.Collections.Generic.List[double]]::new(); $t1 = [System.Collections.Generic.List[double]]::new()
    $t = [double]0; $half = [int][math]::Floor($w / 2)
    for ($a = 0; $a -lt $n - $half; $a += $w) {
        $len = [math]::Min($w, $n - $a)
        $sub = $s.Substring($a, $len)
        $tot = [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $a, $len))
        $sk = 2 * ($len - $sub.Replace('2', '').Length) + 3 * ($len - $sub.Replace('3', '').Length) + 4 * ($len - $sub.Replace('4', '').Length) + 5 * ($len - $sub.Replace('5', '').Length)
        $sx = [double]0
        $p = $sub.IndexOf('x', [System.StringComparison]::Ordinal)
        while ($p -ge 0) { $sx += $f[$a + $p]; $p = $sub.IndexOf('x', $p + 1, [System.StringComparison]::Ordinal) }
        $o = 0.0
        if ($sk -gt 0 -and $cell -gt 0) { $o = (($tot - $sx) / $sk) / $cell - 1 }
        $off.Add($o); $i0.Add($a); $ln.Add($len); $t0.Add($t); $t += $tot; $t1.Add($t)
    }
    return @{ Off = $off.ToArray(); I0 = $i0.ToArray(); Len = $ln.ToArray(); T0 = $t0.ToArray(); T1 = $t1.ToArray() }
}

function Get-ScpCzRevZones($win, [double]$revNs) {
    # Zones d un tour (fenetres de Get-ScpCzWindows) : au moins ScpCzMinWin fenetres consecutives decalees d au moins
    # ScpCzCore, de meme signe (coeur), etendues de part et d autre tant que le decalage reste d au moins ScpCzEdge, du meme
    # signe. Chaque zone : @{ A ; B (fenetres, B non comprise) ; Off (decalage moyen du coeur, pondere par le nombre
    # d intervalles) ; T0 ; T1 (en ms depuis l index) ; I0 ; I1 (intervalles, I1 non compris) }. $null si les zones couvrent
    # plus de ScpCzMaxShare du tour (toute la piste a une autre cellule : pas des zones)
    $core = [double]$script:ScpCzCore; $edge = [double]$script:ScpCzEdge; $mw = [int]$script:ScpCzMinWin
    $o = $win.Off; $n = $o.Length; $zs = @(); $i = 0; $cov = 0.0
    while ($i -lt $n) {
        if ([math]::Abs($o[$i]) -lt $core) { $i++; continue }
        $sg = [math]::Sign($o[$i]); $j = $i
        while ($j -lt $n -and [math]::Abs($o[$j]) -ge $core -and [math]::Sign($o[$j]) -eq $sg) { $j++ }
        if ($j - $i -lt $mw) { $i = $j; continue }
        $a = $i; $b = $j
        while ($a -gt 0 -and [math]::Abs($o[$a - 1]) -ge $edge -and [math]::Sign($o[$a - 1]) -eq $sg) { $a-- }
        while ($b -lt $n -and [math]::Abs($o[$b]) -ge $edge -and [math]::Sign($o[$b]) -eq $sg) { $b++ }
        $sw = 0.0; $sn = 0
        for ($q = $i; $q -lt $j; $q++) { $sw += $o[$q] * $win.Len[$q]; $sn += $win.Len[$q] }
        $zs += @{ A = $a; B = $b; Off = $sw / $sn; T0 = $win.T0[$a] / 1e6; T1 = $win.T1[$b - 1] / 1e6; I0 = $win.I0[$a]; I1 = $win.I0[$b - 1] + $win.Len[$b - 1] }
        $cov += $win.T1[$b - 1] - $win.T0[$a]
        $i = $b
    }
    if ($cov -gt [double]$script:ScpCzMaxShare * $revNs) { return $null }
    return ,@($zs)
}

function Get-ScpCzOverlap($a, $b) {
    # Recouvrement de deux zones (T0, T1 en ms) rapporte a la plus courte des deux ; 0 si elles ne se touchent pas
    $x = [math]::Min([double]$a.T1, [double]$b.T1) - [math]::Max([double]$a.T0, [double]$b.T0)
    if ($x -le 0) { return 0.0 }
    $d = [math]::Min([double]$a.T1 - [double]$a.T0, [double]$b.T1 - [double]$b.T0)
    if ($d -le 0) { return 0.0 }
    return $x / $d
}

function Get-ScpCellZones($revs, $cells = $null) {
    # Zones de cellule decalee d une piste. $revs : flux de chaque tour (int[]) ; $cells : cellule de chaque tour (ScpRev.Cell
    # de Read-ScpFile), sinon mesuree ici (ScpStats.Analyze). Rend @{ Ok ; Zones ; PerRev ; OutDisp ; OutOoc ; NRev } :
    #  Ok : faux si un tour a une cellule hors de 1 700 a 2 300 ns (haute densite, piste illisible) ou des zones sur plus de
    #       ScpCzMaxShare du tour, ou sans ScpCzWin (fonction chargee sans 040) ;
    #  PerRev : zones de chaque tour (Get-ScpCzRevZones) ; tour 0 sans zone : rien d autre n est calcule (cout : les autres
    #       tours ne sont balayes que pour une piste candidate), PerRev ne porte alors que le tour 0 ;
    #  Zones : zones du tour 0 retrouvees dans tous les tours (recouvrement ScpCzOverlap, meme signe), mesurees par
    #       ScpStats.Analyze sur le segment de chaque tour : T0, T1 (ms, moyennes), Off (decalage moyen), Disp (jitter des
    #       intervalles de 2 cellules / cellule, a la cellule locale de la zone), Ooc (hors classe a la cellule locale, par
    #       tour), OocMax (le plus grand d un tour), OocT (hors classe du segment a la cellule du tour, par tour : ce que la
    #       piste compte dans la zone) ;
    #  OutDisp, OutOoc : meme mesure hors des zones, des fenetres voisines d une zone et des fenetres des bouts du tour
    #       (dispersion, hors classe a la cellule du tour par tour), sur les pistes a zones seulement.
    $res = @{ Ok = $false; Zones = @(); PerRev = @(); OutDisp = [double]::NaN; OutOoc = 0.0; NRev = 0 }
    $fl = @($revs)
    if ([int]$script:ScpCzWin -le 0 -or $fl.Count -eq 0) { return $res }
    $cs = @(); if ($null -ne $cells) { $cs = @($cells) }
    $nr = $fl.Count; $res.NRev = $nr
    $per = New-Object object[] $nr; $cl = [double[]]::new($nr)
    for ($r = 0; $r -lt $nr; $r++) {
        $f = [int[]]$fl[$r]
        if ($r -lt $cs.Count) { $c = [double]$cs[$r] } else { $c = [double]([ScpStats]::Analyze($f, 0).Cell) }
        if ([double]::IsNaN($c) -or $c -lt 1700 -or $c -gt 2300) { return $res }
        $cl[$r] = $c
        $win = Get-ScpCzWindows $f $c
        $tot = 0.0; if ($win.T1.Length -gt 0) { $tot = [double]$win.T1[$win.T1.Length - 1] }
        $zs = Get-ScpCzRevZones $win $tot
        if ($null -eq $zs) { return $res }
        $per[$r] = @{ Win = $win; Zones = @($zs) }
        if ($r -eq 0 -and @($zs).Count -eq 0) { $res.Ok = $true; $res.PerRev = @(, @()); return $res }
    }
    $res.Ok = $true
    $res.PerRev = @(foreach ($p in $per) { , @($p.Zones) })
    $ov = [double]$script:ScpCzOverlap
    $groups = @()
    foreach ($z in @($per[0].Zones)) {
        $ms = @($z); $all = $true
        for ($r = 1; $r -lt $nr; $r++) {
            $hit = $null
            foreach ($y in @($per[$r].Zones)) { if ((Get-ScpCzOverlap $y $z) -ge $ov -and [math]::Sign([double]$y.Off) -eq [math]::Sign([double]$z.Off)) { $hit = $y; break } }
            if ($null -eq $hit) { $all = $false; break }
            $ms += $hit
        }
        if ($all) { $groups += , @($ms) }
    }
    if ($groups.Count -eq 0) { return $res }
    $zones = @()
    foreach ($g in $groups) {
        $sOff = 0.0; $sT0 = 0.0; $sT1 = 0.0; $sD = 0.0; $nD = 0; $sO = 0.0; $mO = 0; $sOT = 0.0
        for ($r = 0; $r -lt $nr; $r++) {
            $m = $g[$r]; $f = [int[]]$fl[$r]
            $seg = [int[]]::new([int]$m.I1 - [int]$m.I0); [Array]::Copy($f, [int]$m.I0, $seg, 0, $seg.Length)
            $a = [ScpStats]::Analyze($seg, 0)
            $at = [ScpStats]::Analyze($seg, [double]($cl[$r] * 1000), 1000)
            $sOff += [double]$m.Off; $sT0 += [double]$m.T0; $sT1 += [double]$m.T1
            if (-not [double]::IsNaN($a.Jitter) -and $a.Cell -gt 0) { $sD += $a.Jitter / $a.Cell; $nD++ }
            $sO += $a.OutOfClass; if ($a.OutOfClass -gt $mO) { $mO = [int]$a.OutOfClass }; $sOT += $at.OutOfClass
        }
        $zones += @{ T0 = $sT0 / $nr; T1 = $sT1 / $nr; Off = $sOff / $nr; Disp = $(if ($nD -gt 0) { $sD / $nD } else { [double]::NaN }); Ooc = $sO / $nr; OocMax = $mO; OocT = $sOT / $nr }
    }
    $res.Zones = $zones
    # Hors des zones : fenetres des bouts du tour et fenetres voisines d une zone ecartees
    $sOD = 0.0; $nOD = 0; $sOO = 0.0
    for ($r = 0; $r -lt $nr; $r++) {
        $win = $per[$r].Win; $nw = $win.Off.Length; $f = [int[]]$fl[$r]
        $skip = [bool[]]::new($nw)
        if ($nw -gt 0) { $skip[0] = $true; $skip[$nw - 1] = $true }
        foreach ($g in $groups) { $m = $g[$r]; for ($q = [math]::Max(0, [int]$m.A - 1); $q -le [math]::Min($nw - 1, [int]$m.B); $q++) { $skip[$q] = $true } }
        $len = 0; for ($q = 0; $q -lt $nw; $q++) { if (-not $skip[$q]) { $len += $win.Len[$q] } }
        if ($len -le 0) { continue }
        $seg = [int[]]::new($len); $at = 0
        for ($q = 0; $q -lt $nw; $q++) { if (-not $skip[$q]) { [Array]::Copy($f, $win.I0[$q], $seg, $at, $win.Len[$q]); $at += $win.Len[$q] } }
        $a = [ScpStats]::Analyze($seg, 0)
        if (-not [double]::IsNaN($a.Jitter) -and $a.Cell -gt 0) { $sOD += $a.Jitter / $a.Cell; $nOD++ }
        $sOO += [ScpStats]::Analyze($seg, [double]($cl[$r] * 1000), 1000).OutOfClass
    }
    if ($nOD -gt 0) { $res.OutDisp = $sOD / $nOD }
    $res.OutOoc = $sOO / $nr
    return $res
}

function Get-ScpZoneTrackOoc($m, $cz) {
    # Hors classe par tour d une piste a zones (Get-TrackMetrics $m, Get-ScpCellZones $cz) : ceux de la piste hors des zones
    # (Ooc de la piste moins les hors classe des zones a la cellule de la piste, jamais negatif) plus ceux des zones a leur
    # cellule locale. Piste sans zone : Ooc de la piste
    if (-not $cz -or @($cz.Zones).Count -eq 0) { return [double]$m.Ooc }
    $zt = 0.0; $zl = 0.0
    foreach ($z in @($cz.Zones)) { $zt += [double]$z.OocT; $zl += [double]$z.Ooc }
    return [math]::Max(0.0, [double]$m.Ooc - $zt) + $zl
}

function Get-ScpZoneTrackJ($m, $cz) {
    # Jitter juge d une piste a zones (Get-TrackMetrics $m, Get-ScpCellZones $cz), comme ses hors classe
    # (Get-ScpZoneTrackOoc) : la plus grande dispersion, hors des zones (OutDisp) ou dans une zone a sa cellule locale
    # (Disp), rapportee a la cellule de la piste ; jamais plus que le jitter mesure de la piste (J), que les intervalles des
    # zones, a quelques % de la cellule de la piste, gonflent sans defaut du support. Piste sans zone, sans mesure hors des
    # zones ou sans cellule : J
    if (-not $cz -or @($cz.Zones).Count -eq 0) { return [double]$m.J }
    $d = [double]$cz.OutDisp
    if ([double]::IsNaN($d)) { return [double]$m.J }
    foreach ($z in @($cz.Zones)) { $zd = [double]$z.Disp; if (-not [double]::IsNaN($zd) -and $zd -gt $d) { $d = $zd } }
    $c = [double]$m.Cell
    if (-not ($c -gt 0)) { return [double]$m.J }
    return [math]::Min([double]$m.J, $d * $c)
}

function Test-ScpZoneMatch($ref, $copy, [bool]$sameDrive) {
    # Copie d une piste a zones jugee par comparaison a l original ($ref, $copy : Get-ScpCellZones). Echec si : la copie
    # n est pas mesurable ; une zone de l original manque dans un tour de la copie, ou parmi ses zones reproductibles ; la
    # copie a une zone qui ne recouvre aucune zone de l original ; le decalage d une zone s ecarte de plus de ScpCzDiffSame
    # (meme lecteur pour l original et la copie) ou ScpCzDiffCross (deux lecteurs : l amplitude d une zone change d un
    # lecteur a l autre) ; la dispersion d une zone croit plus que ScpCzDispK fois celle du reste de la piste (au moins 1) ;
    # un tour de la copie compte dans une zone plus de HealthErrOk hors classe de plus que l original (cellule locale).
    # Rend @{ Ok ; Why (textes) ; MaxDiff (plus grand ecart de decalage, en points) ; Same }. La regle ne juge que les
    # zones : le reste de la piste reste juge par les regles ordinaires (Set-RepZoneVerdicts, 170)
    $why = New-Object System.Collections.Generic.List[string]
    $res = @{ Ok = $false; Why = @(); MaxDiff = 0.0; Same = $sameDrive }
    if (-not $copy -or -not $copy.Ok) { $why.Add((T 'zones non mesurables sur la copie')); $res.Why = @($why); return $res }
    $ov = [double]$script:ScpCzOverlap
    $tol = if ($sameDrive) { [double]$script:ScpCzDiffSame } else { [double]$script:ScpCzDiffCross }
    $pairs = @()
    foreach ($zo in @($ref.Zones)) {
        $inAll = $true
        foreach ($zs in @($copy.PerRev)) {
            $hit = $false
            foreach ($y in @($zs)) { if ((Get-ScpCzOverlap $y $zo) -ge $ov -and [math]::Sign([double]$y.Off) -eq [math]::Sign([double]$zo.Off)) { $hit = $true; break } }
            if (-not $hit) { $inAll = $false; break }
        }
        $zc = $null
        foreach ($y in @($copy.Zones)) { if ((Get-ScpCzOverlap $y $zo) -ge $ov -and [math]::Sign([double]$y.Off) -eq [math]::Sign([double]$zo.Off)) { $zc = $y; break } }
        if (-not $inAll -or $null -eq $zc) { $why.Add(((T 'zone absente de {0} à {1} ms') -f "$([math]::Round([double]$zo.T0))", "$([math]::Round([double]$zo.T1))")) }
        else { $pairs += , @($zo, $zc) }
    }
    $seen = @{}
    foreach ($zs in @($copy.PerRev)) {
        foreach ($y in @($zs)) {
            $any = $false
            foreach ($zo in @($ref.Zones)) { if ((Get-ScpCzOverlap $y $zo) -ge $ov) { $any = $true; break } }
            if ($any) { continue }
            $t = (T 'zone en plus de {0} à {1} ms') -f "$([math]::Round([double]$y.T0))", "$([math]::Round([double]$y.T1))"
            if (-not $seen.ContainsKey($t)) { $seen[$t] = $true; $why.Add($t) }
        }
    }
    if ($why.Count -eq 0) {
        $rh = 1.0
        if ([double]$ref.OutDisp -gt 0 -and -not [double]::IsNaN([double]$copy.OutDisp)) { $rh = [double]$copy.OutDisp / [double]$ref.OutDisp }
        $mx = 0.0
        foreach ($pr in $pairs) {
            $zo = $pr[0]; $zc = $pr[1]
            $lab0 = "$([math]::Round([double]$zo.T0))"; $lab1 = "$([math]::Round([double]$zo.T1))"
            $d = [math]::Abs([double]$zc.Off - [double]$zo.Off)
            if ($d -gt $mx) { $mx = $d }
            if ($d -gt $tol + 1e-9) { $why.Add(((T 'vitesse de la zone de {0} à {1} ms écartée de {2} point(s)') -f $lab0, $lab1, (Format-UiNum (100 * $d) '0.00'))) }
            $dz = [double]$zo.Disp; $dc = [double]$zc.Disp
            if (-not [double]::IsNaN($dz) -and $dz -gt 0 -and ([double]::IsNaN($dc) -or $dc / $dz -gt [double]$script:ScpCzDispK * [math]::Max(1.0, $rh))) { $why.Add(((T "zone de {0} à {1} ms plus irrégulière que sur l'original") -f $lab0, $lab1)) }
            if ([double]$zc.OocMax -gt [double]$zo.Ooc + [double]$script:HealthErrOk) { $why.Add(((T 'erreurs en plus dans la zone de {0} à {1} ms') -f $lab0, $lab1)) }
        }
        $res.MaxDiff = 100 * $mx
    }
    $res.Why = @($why)
    $res.Ok = ($why.Count -eq 0)
    return $res
}

# --- 12.8.2 (S10 a S12) : premier intervalle, zone de l index, stabilite sur tours alignes ----------------------------
# Post-traitement en PowerShell des tours lus par Read-ScpFile (le C# de 030 n est pas modifie) : classes des seuls
# segments utiles (ScpStats.Classes, meme regle que Analyze), sommes de flux en code natif (Linq), aucune boucle
# PowerShell sur tous les intervalles d une piste. Constantes : 040 (ScpIdxZoneNs, ScpIdxMinRevNs, ScpPostWin,
# ScpRevWin, ScpZoneWin, ScpAnchor).
function Get-ScpClassText($flux, [int]$start, [int]$len, [double]$cell, [int]$start2 = 0, [int]$len2 = 0) {
    # Classes de $flux[$start .. $start + $len - 1], suivies de celles de $flux[$start2 .. $start2 + $len2 - 1] : '2' a
    # '5', 'x' hors classe ou trou (ScpStats.Classes, une seule fois pour les deux segments)
    if ($len2 -le 0 -and $start -eq 0 -and $len -eq $flux.Length) { return [ScpStats]::Classes($flux, $cell) }
    $seg = [int[]]::new($len + [math]::Max(0, $len2))
    [Array]::Copy($flux, $start, $seg, 0, $len)
    if ($len2 -gt 0) { [Array]::Copy($flux, $start2, $seg, $len, $len2) }
    return [ScpStats]::Classes($seg, $cell)
}

function Get-ScpEdgeClasses($f, [double]$cell, [int]$k) {
    # Classes des $k premiers et des $k derniers intervalles d un tour : @(debut, fin, indice du premier intervalle de la
    # fin, tour entier). Tour entier si le tour est court, ou si les ScpZoneWin intervalles d un bout ($k >= ScpZoneWin)
    # durent moins de ScpIdxZoneNs (intervalles tres courts : la zone de l index doit etre couverte)
    $n = $f.Length; $zw = [int]$script:ScpZoneWin
    if ($n -le 2 * $k -or [System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, 0, $zw)) -lt $script:ScpIdxZoneNs -or
        [System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $n - $zw + 1, $zw - 1)) -lt $script:ScpIdxZoneNs) {
        $s = Get-ScpClassText $f 0 $n $cell
        return @($s, $s, 0, $true)
    }
    $s = Get-ScpClassText $f 0 $k $cell ($n - $k) $k
    return @($s.Substring(0, $k), $s.Substring($k), ($n - $k), $false)
}

function Get-ScpZoneOoc($f, [string]$hs, [string]$ts, [int]$to, [int]$first, $skip = $null) {
    # S11 : intervalles hors classe (pas les trous) qui commencent a moins de ScpIdxZoneNs de l index (debut du tour, a
    # partir de l intervalle $first) ou qui finissent a moins de ScpIdxZoneNs de l index suivant (fin du tour : apres
    # T - ScpIdxZoneNs). $hs : classes du debut du tour, $ts : de la fin, dont le premier intervalle a l indice $to.
    # Revue 12.8.2 : par bout, ecartes seulement s ils forment une seule grappe (raccord d ecriture) : ScpIdxClusterMax
    # intervalles au plus, du debut du premier a la fin du dernier en ScpIdxClusterNs au plus ; sinon aucun (defaut du
    # support a l index : compte). Verification du 27/10/2026 : une grappe qui se prolonge au-dela de la zone (hors classe
    # hors zone a ScpIdxClusterNs au plus de la fin de la grappe) fait compter le bout ; grappes aux deux bouts du tour (de
    # part et d autre de l index) : ScpIdxClusterMax intervalles au plus au total et distances a l index (bout le plus
    # lointain de chaque grappe) de ScpIdxClusterNs au plus en somme, sinon les deux bouts sont comptes. Rend @(hors classe
    # ecartes, distance a l index du bout le plus lointain d une grappe ecartee, en ns). Seuls les intervalles hors classe
    # sont visites, et pas au-dela d une grappe impossible ni de ScpIdxZoneNs + ScpIdxClusterNs ; durees cumulees entre
    # deux d entre eux en code natif.
    # 12.15 rc2 (A4) : $skip (HashSet[int], Get-ScpJoinTol) : hors classe deja toleres au raccord recopie de l original,
    # ignores ici (ni grappe, ni prolongation, ni second bout) ; sans lui : comme avant
    $zn = $script:ScpIdxZoneNs; $cn = $script:ScpIdxClusterNs; $cm = [int]$script:ScpIdxClusterMax; $n = $f.Length
    $z = 0; $far = 0
    # Debut du tour : $cum = debut de l intervalle $p ; grappe de $t0 (debut du premier) a $t1 (fin du dernier)
    $p = $hs.IndexOf([char]'x', $first); $last = 0; $cum = 0; $c = 0; $t0 = -1; $t1 = 0; $ok = $true
    while ($p -ge 0) {
        if ($null -ne $skip -and $skip.Contains($p)) { $p = $hs.IndexOf([char]'x', $p + 1); continue }
        if ($p -gt $last) { $cum += [System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $last, $p - $last)) }
        $last = $p
        if ($cum -ge $zn) {
            if ($c -gt 0 -and $f[$p] -lt 20000 -and $cum - $t1 -le $cn) { $ok = $false }
            if (-not $ok -or $c -eq 0 -or $cum -ge $zn + $cn) { break }
        } elseif ($f[$p] -lt 20000) {
            $c++; if ($t0 -lt 0) { $t0 = $cum }; $t1 = $cum + $f[$p]
            if ($c -gt $cm -or $t1 - $t0 -gt $cn) { $ok = $false; break }
        }
        $p = $hs.IndexOf([char]'x', $p + 1)
    }
    $hc = $c; $hf = $t1; $hok = $ok
    # Fin du tour : $tail = duree de la fin de l intervalle $a a la fin du tour ; grappe de $u0 a $u1 avant l index
    $q = $ts.LastIndexOf([char]'x'); $hi = $n; $tail = 0; $c = 0; $u0 = -1; $u1 = 0; $ok = $true
    while ($q -ge 0) {
        $a = $to + $q
        if ($null -ne $skip -and $skip.Contains($a)) { if ($q -eq 0) { break }; $q = $ts.LastIndexOf([char]'x', $q - 1); continue }
        if ($hi - $a - 1 -gt 0) { $tail += [System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $a + 1, $hi - $a - 1)) }
        $hi = $a + 1
        if ($tail -ge $zn) {
            if ($c -gt 0 -and $f[$a] -lt 20000 -and $a -ge $first -and $tail - $u1 -le $cn) { $ok = $false }
            if (-not $ok -or $c -eq 0 -or $tail -ge $zn + $cn) { break }
        } elseif ($f[$a] -lt 20000 -and $a -ge $first) {
            $c++; if ($u0 -lt 0) { $u0 = $tail }; $u1 = $tail + $f[$a]
            if ($c -gt $cm -or $u1 - $u0 -gt $cn) { $ok = $false; break }
        }
        if ($q -eq 0) { break }
        $q = $ts.LastIndexOf([char]'x', $q - 1)
    }
    if ($hok -and $ok -and $hc -gt 0 -and $c -gt 0 -and ($hc + $c -gt $cm -or $hf + $u1 -gt $cn)) { $hok = $false; $ok = $false }
    if ($hok -and $hc -gt 0) { $z += $hc; $far = $hf }
    if ($ok -and $c -gt 0) { $z += $c; $far = [math]::Max($far, $u1) }
    return @($z, $far)
}

function Get-ScpIdxLongs($f, [string]$hs, [string]$ts, [int]$to, [int]$minNs) {
    # 12.14 : intervalles d au moins $minNs ns qui commencent a moins de ScpIdxZoneNs de l index (debut du tour) ou qui
    # finissent a moins de ScpIdxZoneNs de l index suivant (fin du tour). $hs, $ts, $to : classes des bouts du tour
    # (Get-ScpEdgeClasses). Seuls les intervalles de classe '4', '5' ou 'x' sont visites : en double densite (cellule de
    # 1,7 a 2,3 us), un intervalle de 9 us ou plus n a pas d autre classe ('4' des que la cellule depasse 2,07 us). Rend
    # une liste de @(distance signee a l index en ns : + debut de l intervalle apres l index, - fin de l intervalle avant
    # l index suivant ; longueur en ns ; indice dans le tour). Durees cumulees en code natif.
    $zn = [double]$script:ScpIdxZoneNs; $n = $f.Length
    $out = New-Object System.Collections.Generic.List[object]
    $ch = [char[]]'45x'
    # Debut du tour : $cum = debut de l intervalle $p
    $p = $hs.IndexOfAny($ch); $last = 0; $cum = 0.0; $hiHead = -1
    while ($p -ge 0) {
        if ($p -gt $last) { $cum += [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $last, $p - $last)) }
        $last = $p
        if ($cum -ge $zn) { break }
        if ($f[$p] -ge $minNs) { $out.Add(@($cum, [double]$f[$p], $p)) }
        $hiHead = $p
        $p = if ($p + 1 -lt $hs.Length) { $hs.IndexOfAny($ch, $p + 1) } else { -1 }
    }
    # Fin du tour : $tail = duree de la fin de l intervalle $a a la fin du tour
    $q = $ts.LastIndexOfAny($ch); $hi = $n; $tail = 0.0
    while ($q -ge 0) {
        $a = $to + $q
        if ($a -le $hiHead) { break }   # tour entier ou tres court : intervalle deja vu au debut du tour
        if ($hi - $a - 1 -gt 0) { $tail += [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $a + 1, $hi - $a - 1)) }
        $hi = $a + 1
        if ($tail -ge $zn) { break }
        if ($f[$a] -ge $minNs) { $out.Add(@((- $tail), [double]$f[$a], $a)) }
        $tail += $f[$a]; $hi = $a
        if ($q -eq 0) { break }
        $q = $ts.LastIndexOfAny($ch, $q - 1)
    }
    return ,$out
}

function Get-ScpZoneAnoms($f, [string]$hs, [string]$ts, [int]$to, [int]$first) {
    # 12.15 rc2 (A4) : intervalles hors classe ET trous (classe 'x') de la zone de l index d un tour. $hs, $ts, $to : classes
    # des bouts du tour (Get-ScpEdgeClasses). Hors classe d indice < $first ignores (S10 : premier intervalle du tour 0) ;
    # un trou y reste. Rend une liste de @(distance signee a l index en ns : + debut de l intervalle apres l index, - fin
    # de l intervalle avant l index suivant ; longueur en ns ; indice dans le tour ; bout : 1 debut du tour, -1 fin), comme
    # Get-ScpIdxLongs
    $zn = [double]$script:ScpIdxZoneNs; $n = $f.Length
    $out = New-Object System.Collections.Generic.List[object]
    $p = $hs.IndexOf([char]'x'); $last = 0; $cum = 0.0; $hiHead = -1
    while ($p -ge 0) {
        if ($p -gt $last) { $cum += [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $last, $p - $last)) }
        $last = $p
        if ($cum -ge $zn) { break }
        if ($p -ge $first -or $f[$p] -ge 20000) { $out.Add(@($cum, [double]$f[$p], $p, 1)) }
        $hiHead = $p
        $p = if ($p + 1 -lt $hs.Length) { $hs.IndexOf([char]'x', $p + 1) } else { -1 }
    }
    $q = $ts.LastIndexOf([char]'x'); $hi = $n; $tail = 0.0
    while ($q -ge 0) {
        $a = $to + $q
        if ($a -le $hiHead) { break }   # tour entier ou tres court : intervalle deja vu au debut du tour
        if ($hi - $a - 1 -gt 0) { $tail += [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $a + 1, $hi - $a - 1)) }
        $hi = $a + 1
        if ($tail -ge $zn) { break }
        $out.Add(@((- $tail), [double]$f[$a], $a, -1))
        $tail += $f[$a]; $hi = $a
        if ($q -eq 0) { break }
        $q = $ts.LastIndexOf([char]'x', $q - 1)
    }
    return ,$out
}

function Get-ScpAnomSpan($x) {
    # 12.15 rc2 (A4) : debut et fin, en ns signees par rapport a l index, d un intervalle de Get-ScpZoneAnoms : debut du
    # tour [position, position + longueur], fin du tour [position - longueur, position]
    $p = [double]$x[0]; $len = [double]$x[1]
    if ([int]$x[3] -lt 0) { return @(($p - $len), $p) }
    return @($p, ($p + $len))
}

function Get-ScpJoinRef($fl, $edges) {
    # 12.15 rc2 (A4) : plages du raccord de l ORIGINAL d une restauration (Read-ScpFile -IdxJoin), piste par piste.
    # Intervalles 'x' de la zone de l index de tous les tours (Get-ScpZoneAnoms), tries par position signee, groupes quand
    # deux voisins sont a ScpIdxClusterNs au plus. Groupe retenu : present dans deux tours au moins et dans la moitie des
    # tours au moins, positions etalees sur ScpIdxClusterNs + ScpIdxJoinMaxNs au plus. Rend un tableau de @(debut, fin) en
    # ns : du debut du premier intervalle du groupe a la fin du dernier (Get-ScpAnomSpan)
    $nr = $fl.Count; $pts = New-Object System.Collections.Generic.List[object]
    for ($r = 0; $r -lt $nr; $r++) {
        $e = $edges[$r]
        foreach ($x in (Get-ScpZoneAnoms $fl[$r] ([string]$e[0]) ([string]$e[1]) ([int]$e[2]) $(if ($r -eq 0) { 1 } else { 0 }))) {
            $sp = Get-ScpAnomSpan $x
            $pts.Add(@([double]$x[0], $r, [double]$sp[0], [double]$sp[1]))
        }
    }
    $out = @()
    if ($pts.Count -eq 0 -or $nr -lt 2) { return ,$out }
    $s = @($pts | Sort-Object { [double]$_[0] })
    $cn = [double]$script:ScpIdxClusterNs; $span = $cn + [double]$script:ScpIdxJoinMaxNs
    $g0 = 0
    for ($i = 1; $i -le $s.Count; $i++) {
        if ($i -lt $s.Count -and [double]$s[$i][0] - [double]$s[$i - 1][0] -le $cn) { continue }
        $lo = [double]$s[$g0][0]; $hi = [double]$s[$i - 1][0]
        $rv = @{}; $a = [double]::MaxValue; $b = [double]::MinValue
        for ($j = $g0; $j -lt $i; $j++) {
            $rv[[int]$s[$j][1]] = $true
            if ([double]$s[$j][2] -lt $a) { $a = [double]$s[$j][2] }
            if ([double]$s[$j][3] -gt $b) { $b = [double]$s[$j][3] }
        }
        if ($rv.Count -ge 2 -and 2 * $rv.Count -ge $nr -and $hi - $lo -le $span) { $out += ,@($a, $b) }
        $g0 = $i
    }
    return ,$out
}

function Get-ScpJoinFreeShift($an, $ranges) {
    # 12.15 rc3 (A4) : decalage du raccord recopie quand celui du contenu n a pas pu etre mesure ($jref.Free,
    # Get-ScpJoinTol). $an : intervalles 'x' de la zone de l index du tour (Get-ScpZoneAnoms) ; $ranges : plages du raccord
    # de l original. Essais : debut de chaque intervalle pose sur le debut de chaque plage, ScpIdxJoinFreeNs de decalage au
    # plus ; retenu : celui qui met le plus d intervalles dans une plage (a ScpIdxJoinTolAlignNs pres), le plus petit a
    # egalite. $null : aucun intervalle assez pres
    $mx = [double]$script:ScpIdxJoinFreeNs; $tol = [double]$script:ScpIdxJoinTolAlignNs
    $sp = @(foreach ($x in $an) { , (Get-ScpAnomSpan $x) })
    $best = $null; $bn = 0
    foreach ($s in $sp) {
        foreach ($g in @($ranges)) {
            $d = [double]$s[0] - [double]$g[0]
            if ([math]::Abs($d) -gt $mx) { continue }
            $n = 0
            foreach ($t in $sp) { foreach ($h in @($ranges)) { if ([double]$t[0] - $d -ge [double]$h[0] - $tol -and [double]$t[1] - $d -le [double]$h[1] + $tol) { $n++; break } } }
            if ($n -gt $bn -or ($n -eq $bn -and $n -gt 0 -and [math]::Abs($d) -lt [math]::Abs($best))) { $bn = $n; $best = $d }
        }
    }
    return $best
}

function Get-ScpJoinTol($f, $e, [int]$first, $jref) {
    # 12.15 rc2 (A4) : tour relu d une COPIE de restauration de flux. $jref : @{ Ranges (Get-ScpJoinRef) ; ShiftNs
    # (decalage du contenu de la copie sur l original, en ns : position sur la copie = position sur l original +
    # ShiftNs) }. Intervalles 'x' de la zone de l index dont le debut ET la fin, ramenes dans le repere de l original, sont
    # dans une plage a ScpIdxJoinTolAlignNs pres. Gardes : ScpIdxClusterMax hors classe au plus, un trou au plus, d au plus
    # ScpIdxJoinMaxNs ; sinon rien n est tolere dans ce tour (Ok faux). Sans ShiftNs : $null (aucune tolerance). Rend $null
    # sans intervalle a la position du raccord, sinon @{ Ok ; Idx (indices des hors classe toleres) ; Ooc ; Dr }
    # 12.15 rc3 (A4) : $jref.Free sans ShiftNs (contenu deja prouve identique, Set-ContentJoinTolGuard, 170) : decalage du tour
    # d apres la grappe elle-meme (Get-ScpJoinFreeShift) ; memes gardes ensuite
    if ($null -eq $jref -or $null -eq $jref.Ranges -or ($null -eq $jref.ShiftNs -and -not $jref.Free)) { return $null }
    $an = Get-ScpZoneAnoms $f ([string]$e[0]) ([string]$e[1]) ([int]$e[2]) $first
    $dz = $jref.ShiftNs
    if ($null -eq $dz) { $dz = Get-ScpJoinFreeShift $an $jref.Ranges; if ($null -eq $dz) { return $null } }
    $tol = [double]$script:ScpIdxJoinTolAlignNs; $dz = [double]$dz
    $idx = New-Object 'System.Collections.Generic.HashSet[int]'; $no = 0; $nd = 0; $dm = 0.0
    foreach ($x in $an) {
        $sp = Get-ScpAnomSpan $x
        $s0 = [double]$sp[0] - $dz; $s1 = [double]$sp[1] - $dz; $in = $false
        foreach ($g in @($jref.Ranges)) { if ($s0 -ge [double]$g[0] - $tol -and $s1 -le [double]$g[1] + $tol) { $in = $true; break } }
        if (-not $in) { continue }
        if ([double]$x[1] -ge 20000) { $nd++; if ([double]$x[1] -gt $dm) { $dm = [double]$x[1] } } else { $no++; [void]$idx.Add([int]$x[2]) }
    }
    if ($no + $nd -eq 0) { return $null }
    if ($no -gt [int]$script:ScpIdxClusterMax -or $nd -gt 1 -or $dm -gt [double]$script:ScpIdxJoinMaxNs) { return @{ Ok = $false; Idx = $null; Ooc = $no; Dr = $nd } }
    return @{ Ok = $true; Idx = $idx; Ooc = $no; Dr = $nd }
}

function Get-ScpIdxJoinDrop($fl, $edges) {
    # 12.14 : trous (intervalles de 20 us ou plus) du raccord d ecriture d un duplicateur dans la zone de l index (regle
    # et releve : 040, ScpIdxJoin*). Pour chaque tour, le trou de la zone n est pas compte s il est le seul trou de la
    # zone dans ce tour, d au plus ScpIdxJoinMaxNs, et si chacun des autres tours a un intervalle d au moins
    # ScpIdxJoinMinNs a ScpIdxJoinTolNs pres de la meme distance a l index (tour 0 dispense quand le trou est le premier
    # intervalle de son tour : gw tronque le premier intervalle du tour 0, S10) ; vu dans deux tours au moins (un seul
    # tour lu : aucune preuve, trou compte). $edges : classes des bouts de chaque tour (Get-ScpEdgeClasses). Rend
    # @(trous ecartes par tour (int[]) ; plus long trou ecarte, en ns ; distance a l index du plus lointain, en ns)
    $nr = $fl.Count; $res = [int[]]::new($nr); $mx = 0; $far = 0
    if ($nr -lt 2) { return @($res, 0, 0) }
    $lg = New-Object object[] $nr
    for ($r = 0; $r -lt $nr; $r++) { $e = $edges[$r]; $lg[$r] = Get-ScpIdxLongs $fl[$r] ([string]$e[0]) ([string]$e[1]) ([int]$e[2]) ([int]$script:ScpIdxJoinMinNs) }
    $tol = [double]$script:ScpIdxJoinTolNs; $max = [double]$script:ScpIdxJoinMaxNs
    for ($r = 0; $r -lt $nr; $r++) {
        $nd = 0; $c = $null
        foreach ($x in $lg[$r]) { if ([double]$x[1] -ge 20000) { $nd++; $c = $x } }
        if ($nd -ne 1 -or [double]$c[1] -gt $max) { continue }
        $seen = 1; $ok = $true
        for ($o = 0; $o -lt $nr; $o++) {
            if ($o -eq $r) { continue }
            $hit = $false
            foreach ($x in $lg[$o]) { if ([math]::Abs([double]$x[0] - [double]$c[0]) -le $tol) { $hit = $true; break } }
            if ($hit) { $seen++ }
            elseif (-not ($o -eq 0 -and [int]$c[2] -eq 0 -and [double]$c[0] -ge 0)) { $ok = $false; break }
        }
        if ($ok -and $seen -ge 2) {
            $res[$r] = 1
            if ([double]$c[1] -gt $mx) { $mx = [int]$c[1] }
            if ([math]::Abs([double]$c[0]) -gt $far) { $far = [int][math]::Abs([double]$c[0]) }
        }
    }
    return @($res, $mx, $far)
}

function Get-ScpIdxJoinText([int]$n, $keys, [int]$maxNs, [int]$farNs) {
    # 12.14 : texte de la ligne de journal des trous du raccord ecartes (Get-ScpIdxJoinDrop), sans son prefixe (« Mesure : »,
    # Invoke-AlignAnalysis ; 12.15 : « Restauration : », Complete-RestoreRead) : nombre, pistes, plus long trou (us) et distance a l index du plus lointain (us)
    return ((T "{0} trou(s) de signal au raccord d'écriture près de l'index, non compté(s), sur {1} piste(s) : {2}. Un seul par tour, jusqu'à {3} µs de long et à {4} µs de l'index au plus, retrouvé à la même position aux autres tours : raccord laissé par le duplicateur d'une disquette du commerce ; un petit défaut fixe du support à cet endroit y passerait aussi.") -f "$n", "$(@($keys).Count)", "$(Format-TrackList @($keys))", (Format-UiNum ($maxNs / 1000.0) '0.0'), (Format-UiNum ($farNs / 1000.0) '0'))
}

function Undo-ScpIdxJoinDrop($st) {
    # 12.15 : annule sur une piste lue par Read-ScpFile -IdxJoin l effet de la regle du raccord (Set-ScpTrackPost) : trous
    # bruts de chaque tour remis (Post.JoinDrRaw, releves avant le retrait) et JoinDrop, JoinMaxNs, JoinFarNs a 0. La piste
    # redevient exactement celle lue sans -IdxJoin (seul Dropouts change avec le switch) ; Get-TrackMetrics la juge alors
    # comme en 12.14. Appelant : Complete-RestoreRead (300), pour une piste de l original qui garde un autre trou que le
    # raccord. Rend vrai si la piste a ete remise ; faux sans trou ecarte (rien a remettre)
    $list = @($st)
    if ($list.Count -eq 0) { return $false }
    $pp = $list[0].PSObject.Properties['Post']
    if (-not $pp -or -not $pp.Value -or -not $pp.Value.ContainsKey('JoinDrRaw')) { return $false }
    $raw = [int[]]$pp.Value.JoinDrRaw
    if ($raw.Length -ne $list.Count) { return $false }
    for ($r = 0; $r -lt $list.Count; $r++) { $list[$r].Dropouts = $raw[$r] }
    $pp.Value.JoinDrop = 0; $pp.Value.JoinMaxNs = 0; $pp.Value.JoinFarNs = 0; $pp.Value.Remove('JoinDrRaw')
    return $true
}

function Get-ScpZoneEnd($f, [bool]$head, [int]$lim) {
    # Limite de la zone de l index d un tour, par dichotomie (sommes en code natif). Debut : nombre d intervalles qui
    # commencent avant ScpIdxZoneNs, au plus $lim (classes connues) ; fin : indice du premier intervalle qui finit apres
    # T - ScpIdxZoneNs, au moins $n - $lim.
    $n = $f.Length; $zn = $script:ScpIdxZoneNs
    if ($head) {
        $lo = 0; $hi = [math]::Min($n, $lim)
        while ($lo -lt $hi) {
            $mid = [int][math]::Floor(($lo + $hi) / 2)
            if ([System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, 0, $mid)) -ge $zn) { $hi = $mid } else { $lo = $mid + 1 }
        }
        return $lo
    }
    $lo = [math]::Max(0, $n - $lim); $hi = $n
    while ($lo -lt $hi) {
        $mid = [int][math]::Ceiling(($lo + $hi) / 2)
        if ([System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $mid, $n - $mid)) -ge $zn) { $lo = $mid } else { $hi = $mid - 1 }
    }
    return $lo
}

function Test-ScpZoneData($f0, [string]$hs, [string]$ts, [int]$to, [double]$cell) {
    # Revue 12.8.2 : zone de l index du tour 0 qui contient des donnees (le raccord n y est pas : image IPF, bloc WRSP,
    # original non cale sur l index ou ecrit par un Amiga, index simule) : un bloc de Len intervalles entierement dans la
    # zone, sans hors classe, au motif varie (aucune classe sur plus de 80 % du bloc) et present une seule fois a
    # +/- Win2 (critere des ancres, Find-ScpAnchor), dont les deux moities sont aussi uniques : un bloc a cheval sur la
    # rupture de phase d un remplissage periodique (gap 4E coupe par le raccord) a une moitie periodique. Vide (2T),
    # remplissage periodique et raccord : faux ; debut d un secteur (synchro et en-tete) ou secteur coupe : vrai. Suites
    # de 2T sautees d un coup ; pas de ZoneStep apres un bloc trop uniforme ou dont une moitie se repete, de Len / 2 apres
    # un motif periodique ; ZoneTries blocs au plus par bout. $hs, $ts, $to : classes des bouts du tour 0
    # (Get-ScpEdgeClasses) ; $cell : cellule du tour 0. Verification du 27/10/2026 : sans bloc retenu, synchro MFM pres de
    # l index (Test-ScpZoneSync) : un defaut dans le seul bloc riche de la zone, ou un secteur a donnees uniformes (zeros :
    # suites de 2T) a cheval sur l index, ne font plus prendre la zone pour du vide.
    $A = $script:ScpAnchor; $L = [int]$A.Len; $W2 = [int]$A.Win2; $mx = [math]::Floor(0.8 * $L); $h = [int]($L / 2)
    $ord = [System.StringComparison]::Ordinal; $chars = [char[]]'345x'; $cs = @('2', '3', '4', '5')
    foreach ($head in $true, $false) {
        # Zone [$za, $zb) dans $s (noms distincts de $A : PowerShell ne distingue pas la casse)
        if ($head) { $s = $hs; $za = 0; $zb = Get-ScpZoneEnd $f0 $true $hs.Length }
        else { $s = $ts; $za = (Get-ScpZoneEnd $f0 $false $ts.Length) - $to; $zb = $ts.Length }
        $p = $za; $tries = 0
        while ($tries -lt [int]$A.ZoneTries -and $p + $L -le $zb) {
            $p = $s.IndexOfAny($chars, $p)
            if ($p -lt 0 -or $p + $L -gt $zb) { break }
            $tries++
            $blk = $s.Substring($p, $L)
            $ix = $blk.LastIndexOf([char]'x')
            if ($ix -ge 0) { $p += $ix + 1; continue }
            $ok = $true
            foreach ($c in $cs) { if ($L - $blk.Replace($c, '').Length -gt $mx) { $ok = $false; break } }
            if (-not $ok) { $p += [int]$A.ZoneStep; continue }
            $lo = [math]::Max(0, $p - $W2); $hi = [math]::Min($s.Length, $p + $L + $W2)
            if ($s.IndexOf($blk, $lo, $hi - $lo, $ord) -eq $p -and $s.IndexOf($blk, $p + 1, $hi - $p - 1, $ord) -lt 0) {
                $u = $true
                foreach ($o in 0, $h) {
                    $hb = $blk.Substring($o, $h); $q = $p + $o
                    $lo = [math]::Max(0, $q - $W2); $hi = [math]::Min($s.Length, $q + $h + $W2)
                    if ($s.IndexOf($hb, $lo, $hi - $lo, $ord) -ne $q -or $s.IndexOf($hb, $q + 1, $hi - $q - 1, $ord) -ge 0) { $u = $false; break }
                }
                if ($u) { return $true }
                $p += [int]$A.ZoneStep
            } else { $p += $h }
        }
    }
    return (Test-ScpZoneSync $f0 $hs $ts $to $cell)
}

function Test-ScpZoneSync($f0, [string]$hs, [string]$ts, [int]$to, [double]$cell) {
    # Verification du 27/10/2026 : le tour 0 contient-il une double synchro MFM 0x4489 (classes ScpIdxSync) qui commence a
    # moins de ScpIdxZoneNs apres l index (debut du tour, a partir de l intervalle 1) ou a moins de ScpIdxSyncBeforeNs de
    # la fin du tour 0 (secteur a cheval sur l index) ? Seule la premiere synchro du debut et la derniere de la fin sont
    # jugees (les plus proches de l index). Fin du tour 0 classee sur moins de ScpIdxSyncBeforeNs (suites de 2T) et sans
    # synchro : ScpRevWin intervalles de plus avant elle (tout le debut du tour au besoin), raccordes a ses classes.
    # Recherches par les surcharges a quatre arguments (chaine, debut, longueur, Ordinal) : une seule candidate en 5.1.
    $sy = [string]$script:ScpIdxSync; $bn = $script:ScpIdxSyncBeforeNs; $n = $f0.Length; $ord = [System.StringComparison]::Ordinal
    $p = $hs.IndexOf($sy, 1, $hs.Length - 1, $ord)
    if ($p -ge 1 -and [System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f0, 0, $p)) -lt $script:ScpIdxZoneNs) { return $true }
    $q = $ts.LastIndexOf($sy, $ts.Length - 1, $ts.Length, $ord)
    if ($q -ge 0) { return ([System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f0, $to + $q, $n - $to - $q)) -lt $bn) }
    if ($to -le 0 -or [System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f0, $to, $n - $to)) -ge $bn) { return $false }
    $s0 = [math]::Max(0, $to - [int]$script:ScpRevWin)
    if ($s0 -gt 0 -and [System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f0, $s0, $n - $s0)) -lt $bn) { $s0 = 0 }
    $e0 = [math]::Min($n, $to + $sy.Length - 1)
    $seg = Get-ScpClassText $f0 $s0 ($e0 - $s0) $cell
    $q = $seg.LastIndexOf($sy, $seg.Length - 1, $seg.Length, $ord)
    return ($q -ge 0 -and [System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f0, $s0 + $q, $n - $s0 - $q)) -lt $bn)
}

function Find-ScpAnchor($fl, $list, $edges, [string]$s, [int]$to, [bool]$head, [int]$minAbs) {
    # S12 : ancre du tour 0 et sa position dans chaque tour ; tableau des positions absolues, ou $null.
    #  Candidats du tour 0, dans l ordre ($s : classes du debut du tour 0 pour A, de la fin pour B, premier intervalle
    #  d indice $to) : A, premiers blocs de Len intervalles qui commencent apres ScpIdxZoneNs ; B, derniers blocs qui
    #  finissent avant T - ScpIdxZoneNs et commencent apres $minAbs (fin de A). Bloc retenu : aucun intervalle hors
    #  classe ni trou, motif varie (aucune classe sur plus de 80 % du bloc, comme le bloc « riche » de
    #  ScpStats.Instability), une seule fois a +/- Win2 dans le tour 0. Suites de 2T (vide, remplissage) sautees d un
    #  coup ; apres un refus, bloc suivant ; Tries positions et Cand candidats au plus.
    #  Chaque candidat est cherche par sa suite exacte de classes dans chaque tour, autour de la position attendue
    #  (position au tour precedent, plus la derive des deux tours precedents : index synthetique), a +/- Win puis a
    #  +/- Win2, sur les classes du seul segment cherche (prises dans les bouts du tour deja classes, $edges, ou classees
    #  a part) ; retenu s il y est une seule fois dans tous les tours. Revue 12.8.2 : trouve a plus de Win de sa position
    #  attendue dans un tour (derive d un index simule), le bloc doit aussi etre unique dans le tour 0 sur la fenetre
    #  elargie de cet ecart : sinon un double du bloc, pris pour lui dans un tour ou il est abime, fausserait AB ou BA.
    $A = $script:ScpAnchor; $L = [int]$A.Len; $W = [int]$A.Win; $W2 = [int]$A.Win2; $mx = [math]::Floor(0.8 * $L)
    $ord = [System.StringComparison]::Ordinal; $chars = [char[]]'345x'; $cs = @('2', '3', '4', '5')
    $f0 = $fl[0]; $n0 = $f0.Length; $nr = $fl.Count; $zn = $script:ScpIdxZoneNs
    $zl = [int][math]::Ceiling($zn / [math]::Floor(1.65 * [double]$list[0].Cell))
    if ($head) { $p = $zl } else { $e = $s.Length - 1 - $zl }
    $tries = 0; $cand = 0
    while ($tries -lt $A.Tries -and $cand -lt $A.Cand) {
        if ($head) {
            if ($p -ge $s.Length) { break }
            $p = $s.IndexOfAny($chars, $p)
            if ($p -lt 0 -or $p + $L + $W -gt $s.Length) { break }
        } else {
            if ($e -lt 0) { break }
            $e = $s.LastIndexOfAny($chars, $e)
            $p = $e - $L + 1
            if ($e -lt 0 -or $p - $W -lt 0 -or $to + $p -lt $minAbs) { break }
        }
        $tries++
        $b = $s.Substring($p, $L)
        if ($head) { $ix = $b.IndexOf([char]'x'); if ($ix -ge 0) { $p = $p + $ix + 1; continue } }
        else { $ix = $b.LastIndexOf([char]'x'); if ($ix -ge 0) { $e = $p + $ix - 1; continue } }
        $ok = $true
        foreach ($c in $cs) { if ($L - $b.Replace($c, '').Length -gt $mx) { $ok = $false; break } }
        if ($ok) {
            $lo = [math]::Max(0, $p - $W2); $hi = [math]::Min($s.Length, $p + $L + $W2)
            $ok = ($s.IndexOf($b, $lo, $hi - $lo, $ord) -eq $p -and $s.IndexOf($b, $p + 1, $hi - $p - 1, $ord) -lt 0)
        }
        $abs = $to + $p
        if ($ok) {
            if ($head) { $ok = ([System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f0, 0, $abs)) -ge $zn) }
            else { $ok = ([System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f0, $abs + $L, $n0 - $abs - $L)) -ge $zn) }
        }
        if (-not $ok) { if ($head) { $p += $L } else { $e -= $L }; continue }
        # Candidat retenu : position dans les autres tours
        $cand++
        $pos = [int[]]::new($nr); $pos[0] = $abs; $dev = 0
        for ($r = 1; $r -lt $nr -and $ok; $r++) {
            $f = $fl[$r]
            $ex = $pos[$r - 1]; if ($r -ge 2) { $ex += $pos[$r - 1] - $pos[$r - 2] }
            $lo = [math]::Max(0, $ex - $W2); $hi = [math]::Min($f.Length, $ex + $L + $W2)
            $q = -1
            if ($hi - $lo -ge $L) {
                $ed = $edges[$r]; $eh = [string]$ed[0]; $et = [string]$ed[1]; $eo = [int]$ed[2]
                if ($hi -le $eh.Length) { $seg = $eh.Substring($lo, $hi - $lo) }
                elseif ($lo -ge $eo) { $seg = $et.Substring($lo - $eo, $hi - $lo) }
                else { $seg = Get-ScpClassText $f $lo ($hi - $lo) ([double]$list[$r].Cell) }
                $a1 =[math]::Max(0, $ex - $W - $lo); $b1 = [math]::Min($seg.Length, $ex + $L + $W - $lo)
                if ($b1 - $a1 -ge $L) {
                    $q = $seg.IndexOf($b, $a1, $b1 - $a1, $ord)
                    if ($q -ge 0 -and $seg.IndexOf($b, $q + 1, $b1 - $q - 1, $ord) -ge 0) { $q = -2 }
                }
                if ($q -eq -1) {
                    $q = $seg.IndexOf($b, $ord)
                    if ($q -ge 0 -and $seg.IndexOf($b, $q + 1, $ord) -ge 0) { $q = -2 }
                }
            }
            if ($q -lt 0) { $ok = $false } else { $pos[$r] = $lo + $q; $dev = [math]::Max($dev, [math]::Abs($pos[$r] - $ex)) }
        }
        if ($ok -and $dev -gt $W) {
            $lo = [math]::Max(0, $p - $W2 - $dev); $hi = [math]::Min($s.Length, $p + $L + $W2 + $dev)
            $ok = ($s.IndexOf($b, $lo, $hi - $lo, $ord) -eq $p -and $s.IndexOf($b, $p + 1, $hi - $p - 1, $ord) -lt 0)
        }
        if ($ok) { return ,$pos }
        if ($head) { $p += $L } else { $e = $p - 1 }
    }
    return $null
}

function Get-ScpEdgeOoc($f, $e, [int]$skip) {
    # 12.10 (S13, cout) : hors classe (trous exclus) d un tour aux indices que Get-ScpStructOoc ignore, [0, skip) et
    # [max(skip, n - skip), n), comptes sur les classes des bouts deja calculees par Set-ScpTrackPost (Get-ScpEdgeClasses :
    # debut, fin, indice du premier intervalle de la fin, tour entier), sans reclasser le tour. -1 si ces classes ne couvrent
    # pas les deux bouts (aucune deduction possible)
    $n = $f.Length; $hs = [string]$e[0]; $ts = [string]$e[1]; $to = [int]$e[2]
    $a = [math]::Max($skip, $n - $skip); $h = [math]::Min($skip, $n)
    if (-not [bool]$e[3] -and ($hs.Length -lt $h -or $to -gt $a)) { return -1 }
    $k = 0
    $p = $hs.IndexOf([char]'x', 0, $h)
    while ($p -ge 0) { if ($f[$p] -lt 20000) { $k++ }; $p = if ($p + 1 -lt $h) { $hs.IndexOf([char]'x', $p + 1, $h - $p - 1) } else { -1 } }
    if ($a -lt $n) {
        $p = $ts.IndexOf([char]'x', $a - $to)
        while ($p -ge 0) { if ($f[$to + $p] -lt 20000) { $k++ }; $p = $ts.IndexOf([char]'x', $p + 1) }
    }
    return $k
}

function Get-ScpStructOoc($fl, $list, [int]$skip, [int]$cap = -1, $edges = $null) {
    # 12.10 (S13) : par tour, nombre d intervalles hors classe (classe 'x' de ScpStats.Classes, trous de 20 us ou plus
    # exclus : ils sont comptes a part) presents dans TOUS les autres tours a un indice voisin : ScpStructTol intervalles,
    # plus l ecart des comptes de flux entre les deux tours (les tours sont cales sur l index par gw). Indices sous $skip
    # ou au-dela de n - $skip ignores (bouts du tour deja traites par la zone de l index, S11). Constat du 02/11/2026
    # (AlienBreed, long track, TEAC) : le raccord d ecriture d une longue piste tombe la ou l image le place, loin de
    # l index, et laisse 1 a 2 intervalles hors classe par tour, identiques sur les 3 tours : comptes comme erreurs, ils
    # faisaient reecrire 20 a 30 pistes par disquette pour rien. Un petit defaut fixe du support y passe aussi : une
    # reecriture ne le corrigerait pas davantage (au-dela de ScpStructMax par tour : Set-ScpTrackPost). Rend un int[] par tour.
    # Cout (banc scp-real : +38,9 % de calcul) : sortie immediate quand un tour n a aucun hors classe hors des bouts
    # ignores : OutOfClass brut d Analyze (030), pas encore corrige par Set-ScpTrackPost, compte exactement les x de
    # Classes hors trous (meme cellule, memes bornes 0,35 et 2 a 5), moins ceux des bouts ($edges : classes des bouts de
    # Set-ScpTrackPost, Get-ScpEdgeOoc) ; un hors classe retenu devant etre present dans tous les tours, aucun ne l est.
    # Voisin cherche par recherche dichotomique dans les indices croissants de l autre tour (Array.BinarySearch). $cap >= 0 :
    # sortie des que le compte d un tour depasse $cap ; comptes rendus alors partiels (tour en cause a $cap + 1, tours
    # suivants a 0) : ils ne servent plus qu a signaler la piste (Post.StructOver, minorant du total).
    # Relecture de la finalisation 12.10 : premier intervalle du tour 0 jamais compte (S10, Set-ScpTrackPost : meme critere,
    # classe x hors trou, deja retire) ; il reste un voisin pour les autres tours. Avant : avec $skip 0, il pouvait etre
    # retire deux fois et masquer un autre hors classe du tour 0 (aucun cas sur les 1 920 pistes de v1210\struct-cap).
    $nr = $list.Count; $out = [int[]]::new($nr)
    if ($nr -lt 2) { return $out }
    for ($r = 0; $r -lt $nr; $r++) {
        $nx = [int]$list[$r].OutOfClass
        if ($nx -gt 0 -and $skip -gt 0 -and $null -ne $edges) { $eo = Get-ScpEdgeOoc $fl[$r] $edges[$r] $skip; if ($eo -ge 0) { $nx -= $eo } }
        if ($nx -le 0) { return $out }
    }
    $tol = [int]$script:ScpStructTol
    $xs = New-Object object[] $nr
    for ($r = 0; $r -lt $nr; $r++) {
        $f = $fl[$r]; $n = $f.Length
        $s = [ScpStats]::Classes($f, [double]$list[$r].Cell)
        $ix = [System.Collections.Generic.List[int]]::new()
        $p = if ($skip -lt $n) { $s.IndexOf([char]'x', [math]::Max(0, $skip)) } else { -1 }
        while ($p -ge 0 -and $p -lt $n - $skip) {
            if ($f[$p] -lt 20000) { $ix.Add($p) }
            $p = $s.IndexOf([char]'x', $p + 1)
        }
        $xs[$r] = $ix.ToArray()
    }
    for ($r = 0; $r -lt $nr; $r++) {
        foreach ($p in $xs[$r]) {
            if ($r -eq 0 -and $p -eq 0) { continue }
            $all = $true
            for ($q = 0; $q -lt $nr; $q++) {
                if ($q -eq $r) { continue }
                $t = $tol + [math]::Abs($fl[$r].Length - $fl[$q].Length)
                # Premier indice >= p - t de l autre tour (complement du point d insertion si absent) : voisin s il est <= p + t
                $a = $xs[$q]; $i = [System.Array]::BinarySearch($a, [int]($p - $t))
                if ($i -lt 0) { $i = -$i - 1 }
                if ($i -ge $a.Length -or $a[$i] -gt $p + $t) { $all = $false; break }
            }
            if ($all) { $out[$r]++; if ($cap -ge 0 -and $out[$r] -gt $cap) { return $out } }
        }
    }
    return $out
}

function Set-ScpTrackPost($fl, $list, [bool]$zone, [bool]$join = $false, $jref = $null) {
    # Post-traitement d une piste lue par Read-ScpFile hors calibration. $fl : flux de chaque tour ; $list : ScpRev de
    # chaque tour (Analyze) ; $zone : index reel, cale par gw (S11 permise). Pistes illisibles (jitter non mesure) : rien.
    #  S10 : le premier intervalle du tour 0, tronque par gw (flux.py, cue_at_index), n est pas compte hors classe ; un
    #        premier intervalle de 20 us ou plus reste un trou (verification du 27/10/2026 : gw le tronque, c est un vrai
    #        trou d au moins 20 us). NFlux ne change pas.
    #  S11 : hors classe a moins de ScpIdxZoneNs d un index (Get-ScpZoneOoc), non comptes : jonction d ecriture de gw,
    #        dans l espace entre le dernier et le premier secteur ; trous comptes partout. Double densite (cellule de 1,7
    #        a 2,3 us, classes justes ; verification : et hors classe du tour 0 au plus 5 % des flux, sinon haute densite a
    #        cellule mal estimee ou piste critique de toute facon), tours d au moins ScpIdxMinRevNs (un index par
    #        rotation). Revue 12.8.2 : pas si la zone du tour 0 contient des donnees (Test-ScpZoneData, synchro MFM
    #        comprise) ; par tour et par bout, une seule grappe ecartee. 12.14 : $join (Read-ScpFile -IdxJoin : mesure
    #        d une disquette ; 12.15 : original d une restauration) : de plus, trou du raccord d ecriture d un
    #        duplicateur dans la zone (Get-ScpIdxJoinDrop, ScpIdxJoin* en 040) retire de Dropouts du tour ; sans $join,
    #        les trous restent comptes partout, comme avant.
    #  S12 : stabilite sur tours alignes : ancres A (debut du corps de piste) et B (fin) du tour 0, retrouvees dans chaque
    #        tour (Find-ScpAnchor ; bouts du tour 0, puis tout le tour 0 si aucun couple n y est trouve). StabAl =
    #        max(ecart des comptes de flux de A a B des tours, ecart des comptes de B a A du tour suivant, a travers
    #        l index) : un deplacement de l index ne change aucun compte. Au moins 3 tours (2 : un seul compte de B a A)
    #        d au moins ScpIdxMinRevNs, double densite ; ancre introuvable ou ambigue dans un tour : StabAl -1, Stab
    #        d avant (NFlux) ; Tried : alignement tente (repli signale au journal par l appelant).
    # Ecrit OutOfClass des tours et ajoute au tour 0 la propriete Post = @{ ZoneOoc (hors classe ecartes, tous tours) ;
    # ZoneFarNs (distance a l index de la grappe ecartee la plus lointaine) ; First ('ooc' ou '') ;
    # StabAl ; Tried ; Zone (S11 appliquee) ; ZoneData (zone avec des donnees : S11 non appliquee) ; PA ; PB (positions
    # des ancres) ; 12.10 : StructOoc (S13, retires, tous tours) ; StructOver (S13 non appliquee, plafond depasse) }. Toute erreur : piste laissee au comptage d avant, comptee dans ScpPostFail (journal : Read-ScpFile).
    # 12.14 : avec $join seulement, Post porte aussi JoinDrop (trous du raccord ecartes, tous tours), JoinMaxNs (plus long,
    # en ns) et JoinFarNs (distance a l index du plus lointain, en ns) ; sans $join, Post est celui d avant. 12.15 : des
    # qu un trou est ecarte, aussi JoinDrRaw (trous bruts de chaque tour, avant le retrait : Undo-ScpIdxJoinDrop).
    # 12.15 rc2 (A4) : avec $join, Post.JoinRef (plages du raccord, Get-ScpJoinRef) des que S11 s applique. $jref (copie
    # d une restauration de flux, Read-ScpFile -JoinRef) : par tour, intervalles 'x' au raccord de l original, cale sur le
    # contenu (Get-ScpJoinTol), non comptes : hors classe retires de OutOfClass et ignores par S11, trou retire de
    # Dropouts ; garde G6 : la grappe que S11 ecarte en plus dans ce tour doit etre a ScpIdxClusterNs au plus de l index,
    # sinon elle est comptee ; Post.JoinTol (toleres, tous tours), JoinTolRevs (tours concernes), JoinTolNo (tours
    # refuses). Sans $jref : comme avant
    $nr = $list.Count
    if ($nr -eq 0 -or $fl.Count -ne $nr -or $fl[0].Length -eq 0) { return }
    foreach ($x in $list) { if ([double]::IsNaN([double]$x.Jitter)) { return } }
    $post = @{ ZoneOoc = 0; ZoneFarNs = 0; First = ''; StabAl = -1; Tried = $false; Zone = $false; ZoneData = $false; PA = $null; PB = $null; StructOoc = 0; StructOver = 0 }
    if ($join) { $post.JoinDrop = 0; $post.JoinMaxNs = 0; $post.JoinFarNs = 0 }
    $useRef = ($null -ne $jref)
    if ($useRef) { $post.JoinTol = 0; $post.JoinTolRevs = 0; $post.JoinTolNo = 0 }
    $dOoc = [int[]]::new($nr)
    $dDr = [int[]]::new($nr)   # 12.14 : trous du raccord ecartes, par tour
    try {
        $c0 = [double]$list[0].Cell; $v = $fl[0][0]
        if ($v -lt 20000) {
            $q = $v / $c0; $k = [math]::Round($q)
            if ([math]::Abs($q - $k) -gt 0.35 -or $k -lt 2 -or $k -gt 5) { $dOoc[0] = 1; $post.First = 'ooc' }
        }
        if ($c0 -ge 1700 -and $c0 -le 2300 -and 20 * [int]$list[0].OutOfClass -le [int]$list[0].NFlux) {
            # Classes des bouts de chaque tour : ScpPostWin intervalles au tour 0 (ancres), ScpRevWin aux autres (zone de
            # l index et recherche des ancres)
            $edges = New-Object object[] $nr
            for ($r = 0; $r -lt $nr; $r++) { $edges[$r] = Get-ScpEdgeClasses $fl[$r] ([double]$list[$r].Cell) $(if ($r -eq 0) { [int]$script:ScpPostWin } else { [int]$script:ScpRevWin }) }
            $e0 = $edges[0]
            $hs0 = [string]$e0[0]; $ts0 = [string]$e0[1]; $to0 = [int]$e0[2]; $full0 = [bool]$e0[3]
            # Un index par rotation (secteurs durs lus sans --hard-sectors : plusieurs) : zone de l index et tours alignes
            $oneIdx = $true
            foreach ($x in $list) { if ([double]$x.IndexMs * 1e6 -lt $script:ScpIdxMinRevNs) { $oneIdx = $false } }
            if ($zone -and $oneIdx) {
                if (Test-ScpZoneData $fl[0] $hs0 $ts0 $to0 $c0) { $post.ZoneData = $true }
                else {
                    $post.Zone = $true
                    if ($join) { $post.JoinRef = Get-ScpJoinRef $fl $edges }   # tableau de plages : jamais @( ) autour
                    for ($r = 0; $r -lt $nr; $r++) {
                        $e = $edges[$r]; $fst = $(if ($r -eq 0) { 1 } else { 0 }); $sk = $null
                        if ($useRef) {
                            $jt = Get-ScpJoinTol $fl[$r] $e $fst $jref
                            if ($jt) {
                                if ($jt.Ok) { $sk = $jt.Idx; $dOoc[$r] += [int]$jt.Ooc; $dDr[$r] += [int]$jt.Dr; $post.JoinTol += [int]$jt.Ooc + [int]$jt.Dr; $post.JoinTolRevs++ }
                                else { $post.JoinTolNo++ }
                            }
                        }
                        $z = Get-ScpZoneOoc $fl[$r] ([string]$e[0]) ([string]$e[1]) ([int]$e[2]) $fst $sk
                        if ($null -ne $sk -and [int]$z[1] -gt [int]$script:ScpIdxClusterNs) { $z = @(0, 0) }   # garde G6
                        $dOoc[$r] += [int]$z[0]; $post.ZoneOoc += [int]$z[0]
                        if ([int]$z[1] -gt $post.ZoneFarNs) { $post.ZoneFarNs = [int]$z[1] }
                    }
                    # 12.14 : trou du raccord d ecriture d un duplicateur (Get-ScpIdxJoinDrop), sur demande de l appelant,
                    # cherche seulement sur une piste lue en deux tours au moins qui compte un trou
                    if ($join -and $nr -ge 2) {
                        $anyDr = $false
                        foreach ($x in $list) { if ([int]$x.Dropouts -gt 0) { $anyDr = $true; break } }
                        if ($anyDr) {
                            $jd = Get-ScpIdxJoinDrop $fl $edges
                            for ($r = 0; $r -lt $nr; $r++) { $dDr[$r] += [int]$jd[0][$r]; $post.JoinDrop += [int]$jd[0][$r] }
                            $post.JoinMaxNs = [int]$jd[1]; $post.JoinFarNs = [int]$jd[2]
                        }
                    }
                }
            }
            # 12.10 (S13) : hors classe reproductibles d un tour a l autre a la meme position, dans tous les tours : non
            # comptes (StructOoc, Get-ScpStructOoc) ; bouts deja traites par la zone de l index non revisites. Plafond
            # (ScpStructMax, 040) : un tour qui en compte davantage -> aucun retire sur la piste, tout compte comme en
            # 12.9 ; StructOver = reproductibles trouves (tous tours, comptes partiels de Get-ScpStructOoc : au moins
            # ScpStructMax + 1), piste signalee au journal par l appelant
            if ([bool]$script:ScpStructOn -and $nr -ge 2) {
                $smax = [int]$script:ScpStructMax
                $st = if ($post.Zone) { Get-ScpStructOoc $fl $list ([int]$script:ScpRevWin) $smax $edges } else { Get-ScpStructOoc $fl $list 0 $smax }
                $sHi = 0; $sSum = 0
                for ($r = 0; $r -lt $nr; $r++) { $sSum += [int]$st[$r]; if ([int]$st[$r] -gt $sHi) { $sHi = [int]$st[$r] } }
                if ($sHi -gt $smax) { $post.StructOver = $sSum }
                else { for ($r = 0; $r -lt $nr; $r++) { $dOoc[$r] += [int]$st[$r]; $post.StructOoc += [int]$st[$r] } }
            }
            if ($nr -ge 3 -and $oneIdx) {
                $post.Tried = $true
                $L = [int]$script:ScpAnchor.Len; $pa = $null; $pb = $null
                foreach ($att in 0, 1) {
                    $pb = $null
                    $pa = Find-ScpAnchor $fl $list $edges $hs0 0 $true 0
                    if ($null -ne $pa) { $pb = Find-ScpAnchor $fl $list $edges $ts0 $to0 $false ($pa[0] + $L) }
                    if (($null -ne $pa -and $null -ne $pb) -or $full0) { break }
                    # Aucun couple d ancres dans les bouts du tour 0 (secteurs vides, long remplissage) : tout le tour 0
                    $hs0 = Get-ScpClassText $fl[0] 0 $fl[0].Length $c0; $ts0 = $hs0; $to0 = 0; $full0 = $true
                }
                if ($null -ne $pa -and $null -ne $pb) {
                    $aMin = [int]::MaxValue; $aMax = [int]::MinValue; $bMin = [int]::MaxValue; $bMax = [int]::MinValue
                    for ($r = 0; $r -lt $nr; $r++) {
                        $ab = $pb[$r] - $pa[$r]
                        if ($ab -lt $aMin) { $aMin = $ab }; if ($ab -gt $aMax) { $aMax = $ab }
                        if ($r -lt $nr - 1) {
                            $ba = $fl[$r].Length - $pb[$r] + $pa[$r + 1]
                            if ($ba -lt $bMin) { $bMin = $ba }; if ($ba -gt $bMax) { $bMax = $ba }
                        }
                    }
                    if ($aMin -gt 0 -and $bMin -gt 0) { $post.StabAl = [int][math]::Max($aMax - $aMin, $bMax - $bMin); $post.PA = $pa; $post.PB = $pb }
                }
            }
        }
        # Propriete ajoutee avant toute correction : en cas d echec, la piste reste entiere au comptage d avant
        $list[0].PSObject.Properties.Add([System.Management.Automation.PSNoteProperty]::new('Post', $post))
    } catch {
        if ($script:ScpPostFail) { $script:ScpPostFail.N++; if (-not $script:ScpPostFail.Msg) { $script:ScpPostFail.Msg = [string]$_.Exception.Message } }
        return
    }
    for ($r = 0; $r -lt $nr; $r++) { if ($dOoc[$r] -ne 0) { $list[$r].OutOfClass = [math]::Max(0, [int]$list[$r].OutOfClass - $dOoc[$r]) } }   # 12.10 : jamais negatif
    if ($join -and [int]$post.JoinDrop -gt 0) { $post.JoinDrRaw = [int[]]@(foreach ($x in $list) { [int]$x.Dropouts }) }   # 12.15 : Undo-ScpIdxJoinDrop
    for ($r = 0; $r -lt $nr; $r++) { if ($dDr[$r] -ne 0) { $list[$r].Dropouts = [math]::Max(0, [int]$list[$r].Dropouts - $dDr[$r]) } }   # 12.14 : trous du raccord
}

function Get-AlignCyls {
    $vals = @()
    foreach ($tok in ($txtAlCyls.Text -split '[,; ]+')) {
        if ($tok -match '^\d+$') { $v = [int]$tok; if ($v -ge 0 -and $v -le 83) { $vals += $v } }
    }
    return ($vals | Sort-Object -Unique)
}

function Start-AlignCycle {
    if ($script:GwProc -and -not $script:GwProc.HasExited) { return }
    $cyls = @(Get-AlignCyls)
    if ($cyls.Count -eq 0) {
        [void](Show-AppMessage (T 'Indiquez au moins un cylindre valide (0-83).') (T 'Alignement') 'OK' 'Warning')
        $script:AlignLoop = $false; return
    }
    if (-not (Test-Path -LiteralPath $script:TempDir)) { [void](New-Item -ItemType Directory -Path $script:TempDir -Force) }
    $script:AlignTmp = Join-Path $script:TempDir 'align.scp'
    if (Test-Path -LiteralPath $script:AlignTmp) { Remove-Item -LiteralPath $script:AlignTmp -Force }
    $cspec = ($cyls -join ',')
    $hspec = if ($cmbAlHead.Text -eq '0+1') { '0-1' } else { $cmbAlHead.Text }
    $script:AlignArgs = @('read') + (Get-CommonArgs) + @("--revs=$($numAlRevs.Value)", "--tracks=c=${cspec}:h=$hspec", "`"$($script:AlignTmp)`"")
    $script:AlignReread = $null           # 12.15 rc2 (D5) : relecture d une mesure precedente oubliee
    # 12.8 (lot 3a) : resultat precedent grise et marque « en cours » jusqu a la fin de l analyse (D16)
    Set-QualityPending 'measure' @{ Drive = [string]$cmbDrive.Text; Heads = [string]$cmbAlHead.Text; Revs = [int]$numAlRevs.Value; NCyl = $cyls.Count }
    $script:Chain.Clear()
    $script:Chain.Enqueue({ Start-Gw $script:AlignArgs })
    $script:Chain.Enqueue({ Invoke-AlignAnalysis })
    Invoke-NextChainStep
}

function Get-AlLevel([string]$kind, [double]$v) {
    switch ($kind) {
        'score'  { if ($v -lt 100) { 0 } elseif ($v -lt 200) { 1 } elseif ($v -lt 400) { 2 } else { 3 } }
        'jitter' { if ($v -lt $script:JitterOk * 0.5) { 0 } elseif ($v -lt $script:JitterOk) { 1 } elseif ($v -lt (Get-JitterRedBound)) { 2 } else { 3 } }
        'asym'   { if ($v -lt 0.02){ 0 } elseif ($v -lt 0.05){ 1 } elseif ($v -lt 0.10){ 2 } else { 3 } }
        'err'    { if ($v -le 0)   { 0 } elseif ($v -le $script:HealthErrOk) { 1 } elseif ($v -le 20)  { 2 } else { 3 } }   # 12.8.2 : borne SAIN de Get-HealthLevel
        'stab'   { if ($v -le 2)   { 0 } elseif ($v -le 5)   { 1 } elseif ($v -le 10)  { 2 } else { 3 } }
        'delta'  { if ($v -le 10)  { 0 } elseif ($v -le 30)  { 1 } elseif ($v -le 100) { 2 } else { 3 } }   # ecart % vs reference
        default  { 3 }
    }
}

function Get-ScoreVerdict($items) {
    # 12.12 (demande de l utilisateur du 30/11/2026 : « c'est le score le plus élevé qui définit si une disquette est
    # viable ») : verdict d une mesure ou d un controle sur la piste lisible de plus haut score ; le score moyen reste la
    # mesure des comparaisons (guide de reglage du lecteur, mesure precedente, meilleure moyenne, reference).
    # $items : @{ Key ; Score ; Weak } des pistes lisibles, dans l ordre des pistes (ex aequo : la premiere). Retour :
    # $null sans piste, sinon @{ Score (arrondi) ; Lvl (Get-AlLevel) ; Key ; Weak (zone instable) ; NAt (pistes de ce
    # niveau) ; N ; Avg (score moyen arrondi, calcul de toujours) }
    $w = $null; $n = 0; $tot = 0.0
    foreach ($it in @($items)) {
        if ($null -eq $it) { continue }
        $n++; $tot += [double]$it.Score
        if ($null -eq $w -or [double]$it.Score -gt [double]$w.Score) { $w = $it }
    }
    if ($n -eq 0) { return $null }
    $s = [math]::Round([double]$w.Score, 0); $lvl = Get-AlLevel 'score' $s
    $nat = 0
    foreach ($it in @($items)) { if ($null -ne $it -and (Get-AlLevel 'score' ([math]::Round([double]$it.Score, 0))) -eq $lvl) { $nat++ } }
    return @{ Score = $s; Lvl = $lvl; Key = [string]$w.Key; Weak = [bool]$w.Weak; NAt = $nat; N = $n; Avg = [math]::Round($tot / $n, 0) }
}

function Get-ScoreWorstLabel([string]$key, [bool]$weak, [switch]$Long) {
    # 12.12 : piste du score affiche (Get-ScoreVerdict) : « piste 79.1 » sur la carte, « pire piste 79.1 » au journal,
    # dans l infobulle et l export ; marquee quand sa zone est instable (protection ou defaut du support)
    if (-not $key) { return '' }
    $t = $(if ($Long) { (T 'pire piste {0}') -f $key } else { (T 'piste {0}') -f $key })
    if ($weak) { $t += (T ' (zone instable)') }
    return $t
}

function Get-ScoreCountText([int]$nat, [int]$n, [int]$lvl) {
    # 12.12 : nombre de pistes au niveau de la pire : une piste isolee ou toute une zone
    if ($n -gt 0 -and $nat -ge $n) { return ((T 'toutes les pistes au niveau {0}') -f (Get-AlName $lvl)) }
    return ((T '{0} piste(s) au niveau {1} sur {2}') -f "$nat", (Get-AlName $lvl), "$n")
}

function Update-AlignGuide([double]$avg) {
    if ($null -eq $script:AlPos) { $lblAlPos.Text = ''; return }
    $pos = [int]$script:AlPos
    if (-not $script:AlPosScores.ContainsKey($pos) -or $avg -lt $script:AlPosScores[$pos]) { $script:AlPosScores[$pos] = $avg }
    $bestPos = $pos; $bestScore = [double]::PositiveInfinity
    foreach ($k in $script:AlPosScores.Keys) { if ($script:AlPosScores[$k] -lt $bestScore) { $bestScore = $script:AlPosScores[$k]; $bestPos = [int]$k } }
    # 12.14 (version finale, rendu hors ecran) : « meilleure : » au lieu de « meilleure position : » : texte entier au bout de
    # la rangee du guide a la largeur minimale de la fenetre (530, cas Y10 de logic-qualite-asymetrie)
    $lblAlPos.Text = ((T "Position {0}  |  meilleure : {1} (score {2})") -f "$pos", "$bestPos", "$([math]::Round($bestScore,0))")

    $sens = @{ 1 = "'+'"; -1 = "'-'" }
    $color = 'DimGray'; $txt = ''
    if ($script:AlLastMove -eq 0) {
        if ($script:AlPosScores.Count -le 1) {
            $txt = ((T "Position 0 mesurée (score {0}). Tournez le stepper d'UN PETIT cran dans un sens, puis cliquez sur le bouton correspondant.") -f "$([math]::Round($avg,0))")
            $color = 'RoyalBlue'
        } else {
            $txt = ((T "Position {0} re-mesurée. Meilleure position connue : {1}.") -f "$pos", "$bestPos")
            if ($pos -ne $bestPos) { $txt += ((T " Revenez de {0} cran(s) vers le sens {1} pour la retrouver.") -f "$([math]::Abs($pos-$bestPos))", "$($sens[[math]::Sign($bestPos-$pos)])") }
        }
    } else {
        $prev = $pos - $script:AlLastMove
        $prevScore = if ($script:AlPosScores.ContainsKey($prev)) { $script:AlPosScores[$prev] } else { $null }
        if ($null -eq $prevScore) {
            $txt = ((T "Position {0} mesurée. Pas de mesure à la position précédente : impossible de conclure, continuez.") -f "$pos")
        } elseif ($avg -lt $prevScore * 0.97) {
            $txt = ((T "AMÉLIORATION ({0} -> {1}) : CONTINUEZ dans le sens {2}, encore un cran, puis mesurez.") -f "$([math]::Round($prevScore,0))", "$([math]::Round($avg,0))", "$($sens[$script:AlLastMove])")
            $color = 'Green'
        } elseif ($avg -gt $prevScore * 1.03) {
            # le pas precedent etait-il un optimum (moins bon des deux cotes) ?
            $other = $prev - $script:AlLastMove
            $otherWorse = $script:AlPosScores.ContainsKey($other) -and ($script:AlPosScores[$other] -gt $prevScore * 1.03)
            if ($otherWorse -and $prev -eq $bestPos) {
                $txt = ((T "OPTIMUM TROUVÉ à la position {0} (score {1}) : RECULEZ d'un cran (sens {2}), resserrez les vis, re-mesurez pour contrôle.") -f "$prev", "$([math]::Round($prevScore,0))", "$($sens[-$script:AlLastMove])")
                $color = 'DarkGreen'
            } else {
                $txt = ((T "DÉGRADATION ({0} -> {1}) : RECULEZ d'un cran (sens {2}) pour revenir à la position {3}, puis essayez l'autre sens.") -f "$([math]::Round($prevScore,0))", "$([math]::Round($avg,0))", "$($sens[-$script:AlLastMove])", "$prev")
                $color = 'DarkOrange'
            }
        } else {
            $txt = ((T "Pas de changement net ({0} -> {1}) : cran trop petit ou plateau. Encore un cran dans le sens {2}.") -f "$([math]::Round($prevScore,0))", "$([math]::Round($avg,0))", "$($sens[$script:AlLastMove])")
            $color = 'DimGray'
        }
        if ($pos -ne $bestPos -and $color -ne 'DarkGreen' -and $avg -gt $bestScore * 1.10) {
            $txt += ((T "  (Meilleur connu : position {0}.)") -f "$bestPos")
        }
    }
    $lblAlReco.Text = $txt; $lblAlReco.ForeColor = $color
    Append-Log ((T "Guide alignement : {0}") -f "$txt")
}

function Get-HealthLevel([double]$err, [double]$drop, [double]$stab, [double]$jit, [double]$okT = $script:JitterOk, [double]$watchT = $script:JitterWatch) {
    # Seuils de jitter reglables (Accueil, « Regler le jitter ») ; l asymetrie n entre pas dans l etat. Seuils explicites
    # (Standard 120 / 250 ns) pour juger un ORIGINAL et pour le garde-fou du controle : un reglage strict ne doit faire
    # que reecrire davantage de pistes de la copie, pas rejeter une source lisible ni bloquer les reecritures.
    # 12.8.2 : SAIN jusqu a HealthErrOk erreurs par tour (2 ; 3 jusqu en 12.8.1), meme seuil pour tous les appelants.
    if ($err -le $script:HealthErrOk -and $drop -le 0 -and $stab -le 2 -and $jit -lt $okT) { return 0 }
    if ($err -le 20 -and $drop -le 1 -and $stab -le 10 -and $jit -lt $watchT) { return 1 }
    return 2
}

function Get-JitterRedBound {
    # Borne orange / rouge de la colonne Jitter : toujours au-dessus du seuil SAIN (bande orange non vide)
    return [math]::Max($script:JitterWatch * 0.8, ($script:JitterOk + $script:JitterWatch) / 2)
}

function Update-QualityTip {
    # 12.8.2 : definition des erreurs (premier intervalle et zone de l index non comptes) et de la stabilite (tours alignes),
    # en avant-derniere ligne ; 12.11 : signe de la colonne « Asym. » (Format-AsymCell), cle a part ; 12.11 rc4 (R10) :
    # derniere ligne, controle d une ecriture pour un lecteur cible (couleur et score sur l ecart a l attendu), cle a part
    # 12.14 : ligne du « - » des cases « Score » et « Asym. », avant celle du controle pour un lecteur cible, cle a part
    # 12.15 rc3 : ligne des colonnes « Tous ns » et « 1/1000 ns » (Get-AllDevCells), la derniere, cle a part
    $tip.SetToolTip($lvAl, (((T "État par piste : SAIN / À SURVEILLER / CRITIQUE, d'après les erreurs, les trous, la stabilité et le jitter.`nJitter : SAIN sous {0} ns, À SURVEILLER sous {1} ns (onglet Accueil, « Régler le jitter »).`nCouleurs de la colonne Jitter : <{2} / <{0} / <{3} ns. Asymétrie : <0,02 / <0,05 / <0,10 (couleur et score seulement, sans effet sur l'état).`nErreurs : intervalles hors classe par tour, sans le premier intervalle de la lecture ; en double densité, sans le raccord d'écriture de gw quand il tient dans la zone de ± 1 ms autour de l'index (sauf index simulé ou données dans cette zone) ; les trous sont comptés partout. Stabilité : écart du nombre de flux entre les tours ; en double densité et à partir de 3 tours, comparés alignés sur les mêmes données.") -f "$($script:JitterOk)", "$($script:JitterWatch)", "$([math]::Round($script:JitterOk * 0.5))", "$([math]::Round((Get-JitterRedBound)))") + "`n" + (T "Signe de l'asymétrie : + intervalles longs relus trop longs (comme après une écriture au-dessus de la précompensation qui les centre pour ce lecteur) ; - trop courts (comme après une écriture au-dessous) ; sans signe : écarts de sens opposés.") + "`n" + (T "« - » dans la case « Score » : piste illisible ou sans signal, sans score ; dans la case « Asym. » : de même, ou asymétrie non mesurée (trop peu d'intervalles de 3 ou de 4 cellules), qui ne compte pas dans le score.") + "`n" + (T "Contrôle d'une écriture pour un lecteur cible avec le facteur par cylindre : la case « Asym. » garde la valeur mesurée ; sa couleur et le score jugent l'écart à l'asymétrie attendue pour le lecteur qui relit.") + "`n" + (T "« Tous ns » et « 1/1000 ns » : écart de tous les intervalles de 2, 3 et 4 cellules à leur longueur exacte (moyenne quadratique, puis valeur dépassée par 1 intervalle sur 1 000), alors que le jitter ne regarde que les intervalles de 2 cellules ; sans effet sur l'état ni sur le score ; vide pour une piste illisible, sans signal, non mesurée, marquée « protégée (IPF) » ou, au contrôle d'une restauration, à zones de vitesse décalée. Une piste protégée que l'application n'a pas reconnue, par exemple à la mesure d'un original, garde ses valeurs, souvent élevées sans que ce soit un défaut.")))
}

function Set-JitterThresholds([int]$ok, [int]$watch) {
    # Bornes : SAIN de 30 a 300 ns, A SURVEILLER au moins 10 ns au-dessus, 600 ns au plus
    $ok = [math]::Max(30, [math]::Min(300, $ok))
    $watch = [math]::Max($ok + 10, [math]::Min(600, $watch))
    $changed = ($ok -ne [int]$script:JitterOk -or $watch -ne [int]$script:JitterWatch)
    $script:JitterOk = $ok; $script:JitterWatch = $watch
    Update-QualityTip
    # 12.8 (lot 3a) : etats affiches calcules avec les anciens seuils, non recalculables (AlignLast ne garde ni les trous ni
    # les zones instables) : resultat declare perime ; sans effet sans resultat affiche (chargement, Set-Defaults).
    # 12.8 (FIX3) : ni pendant une mesure ou un controle en cours (Reinitialiser des parametres pendant la pause d une
    # mesure continue, passe suivante lancee par le minuteur sous la boite) : son analyse prendra les nouveaux seuils, et
    # l etat « en cours » garde les arrets sur erreur gw de la mesure continue
    if ($changed -and $script:QualView.State -ne 'run') { Set-QualityStale 'thresholds' }
}

function Get-JitterPresets {
    return @(
        @{ Name = (T 'Standard (120 / 250 ns)'); Ok = $script:JitterStdOk; Watch = $script:JitterStdWatch },   # 12.8 : constante unique
        @{ Name = (T 'Strict (90 / 180 ns)'); Ok = 90; Watch = 180 },
        @{ Name = (T 'Très strict (70 / 140 ns)'); Ok = 70; Watch = 140 }
    )
}

function Show-JitterSettings {
    # Reglage des seuils de jitter (etat SAIN / A SURVEILLER / CRITIQUE) : onglet Qualite, controle apres ecriture,
    # restauration. Refuse pendant une operation (un controle en cours changerait de criteres en route) ; 12.8 (D20) :
    # Get-AppBusy, donc aussi pendant un prechauffage, une detection ou la mesure continue de l onglet Qualite
    if (Get-AppBusy) {
        [void](Show-AppMessage (T "Opération en cours : modifiez le réglage du jitter une fois l'opération terminée.") (T 'Réglage du jitter') 'OK' 'Information'); return
    }
    # 12.8 (lot 5, A4 R1 a R8, D15, D17) : bandeau d information, legende des etats avec les icones du lot 3 (✓ SAIN,
    # ! A SURVEILLER, ✗ CRITIQUE) dans l encre de leur niveau (Get-QualInk), options en rangees de 34 px, erreur de saisie
    # dans le texte d etat lblJitState (R7) au lieu d une boite, aucun AcceptButton, images liberees (Clear-DlgGdi)
    $W = 600
    $presets = Get-JitterPresets
    $gdi = New-Object System.Collections.Generic.List[object]
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Name = 'frmJitter'; $dlg.Text = (T 'Réglage du jitter')
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.StartPosition = 'CenterParent'; $dlg.Icon = $form.Icon; $dlg.Font = $form.Font; $dlg.BackColor = [System.Drawing.Color]::White
    $text = (T "Le jitter mesure la dispersion des intervalles entre les transitions magnétiques d'une piste, en nanosecondes : plus il est faible, plus la piste est nette.`n`nCes seuils fixent l'état de chaque piste dans l'onglet « Qualité & alignement », dans le contrôle après écriture et dans la restauration. Une piste n'est SAINE que si son jitter est sous le premier seuil, et si ses erreurs, ses trous et sa stabilité sont bons. Au-delà du second seuil, elle est CRITIQUE. Les erreurs ne comptent pas le premier intervalle de la lecture ni, en double densité, le raccord d'écriture de gw dans la zone de ± 1 ms autour de l'index ; en double densité et à partir de 3 tours, la stabilité compare les tours alignés sur les mêmes données.`n`nAprès une écriture avec contrôle de toutes les pistes (écriture lente, restauration), une piste qui n'est pas SAINE est réécrite, dans la limite des passes de réécriture : un réglage plus strict fait réécrire davantage de pistes, donc davantage d'écritures sur la disquette. Le jugement de la disquette d'origine en restauration et le garde-fou (plus de la moitié des pistes faibles : aucune réécriture) gardent les seuils Standard.")
    $ban = New-DlgBanner $dlg 16 $W (T 'Seuils de jitter des pistes') $text 'info' (New-DlgPicto 'jitter') $gdi 'lblJitText'
    $tf = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    $y = $ban.Bottom + 14
    # Libelles en x = 16 (legende : icone en x = 16, texte en x = 38), controles alignes apres le plus long libelle
    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = (T 'Préréglage :'); $l1.AutoSize = $true; $l1.Font = $dlg.Font
    $l2 = New-Object System.Windows.Forms.Label; $l2.Text = (T 'SAIN si le jitter est inférieur à :'); $l2.AutoSize = $true; $l2.Font = $dlg.Font; $l2.ForeColor = Get-QualInk 0
    $l3 = New-Object System.Windows.Forms.Label; $l3.Text = (T "À SURVEILLER s'il est inférieur à :"); $l3.AutoSize = $true; $l3.Font = $dlg.Font; $l3.ForeColor = Get-QualInk 2
    $cx = [math]::Max(16 + $l1.PreferredWidth, 38 + [math]::Max($l2.PreferredWidth, $l3.PreferredWidth)) + 12
    $l1.Location = New-Object System.Drawing.Point(16, ($y + 3))
    $cmb = New-Object System.Windows.Forms.ComboBox
    $cmb.Name = 'cmbJitPreset'; $cmb.DropDownStyle = 'DropDownList'; $cmb.Location = New-Object System.Drawing.Point($cx, $y); $cmb.Width = 240
    foreach ($pr in $presets) { [void]$cmb.Items.Add($pr.Name) }
    [void]$cmb.Items.Add((T 'Personnalisé'))
    $y += 34
    $i2 = New-Object System.Windows.Forms.PictureBox; $i2.Image = Get-QualityIcon 'h0' 16; $i2.Location = New-Object System.Drawing.Point(16, ($y + 4)); $i2.Size = New-Object System.Drawing.Size(16, 16)
    $l2.Location = New-Object System.Drawing.Point(38, ($y + 3))
    $numOk = New-Object System.Windows.Forms.NumericUpDown
    $numOk.Name = 'numJitOk'; $numOk.Minimum = 30; $numOk.Maximum = 300; $numOk.Increment = 5; $numOk.Width = 80; $numOk.Location = New-Object System.Drawing.Point($cx, $y)
    $u1 = New-Object System.Windows.Forms.Label; $u1.Text = 'ns'; $u1.AutoSize = $true; $u1.Location = New-Object System.Drawing.Point(($cx + 86), ($y + 3))
    $y += 34
    $i3 = New-Object System.Windows.Forms.PictureBox; $i3.Image = Get-QualityIcon 'h1' 16; $i3.Location = New-Object System.Drawing.Point(16, ($y + 4)); $i3.Size = New-Object System.Drawing.Size(16, 16)
    $l3.Location = New-Object System.Drawing.Point(38, ($y + 3))
    $numWatch = New-Object System.Windows.Forms.NumericUpDown
    $numWatch.Name = 'numJitWatch'; $numWatch.Minimum = 40; $numWatch.Maximum = 600; $numWatch.Increment = 10; $numWatch.Width = 80; $numWatch.Location = New-Object System.Drawing.Point($cx, $y)
    $u2 = New-Object System.Windows.Forms.Label; $u2.Text = 'ns'; $u2.AutoSize = $true; $u2.Location = New-Object System.Drawing.Point(($cx + 86), ($y + 3))
    $y += 34
    $i4 = New-Object System.Windows.Forms.PictureBox; $i4.Image = Get-QualityIcon 'h2' 16; $i4.Location = New-Object System.Drawing.Point(16, ($y + 1)); $i4.Size = New-Object System.Drawing.Size(16, 16)
    $l4 = New-Object System.Windows.Forms.Label; $l4.Text = (T 'Au-delà : CRITIQUE.'); $l4.AutoSize = $true; $l4.ForeColor = Get-QualInk 3; $l4.Location = New-Object System.Drawing.Point(38, $y)
    $y += 26
    $l5 = New-Object System.Windows.Forms.Label; $l5.Text = (T 'Les nouvelles valeurs valent pour les prochaines mesures.'); $l5.AutoSize = $true; $l5.ForeColor = $script:Theme.Muted; $l5.Location = New-Object System.Drawing.Point(16, $y)
    $y += 26
    # Texte d etat (R7) : erreur de saisie, en Semibold et dans l encre du danger ; hauteur de son texte, mesuree
    $fS = New-Object System.Drawing.Font('Segoe UI Semibold', 9.75); $gdi.Add($fS)
    $errTxt = (T "Le seuil À SURVEILLER doit dépasser le seuil SAIN d'au moins 10 ns.")
    $lblSt = New-Object System.Windows.Forms.Label
    $lblSt.Name = 'lblJitState'; $lblSt.AutoSize = $false; $lblSt.UseMnemonic = $false; $lblSt.Font = $fS; $lblSt.ForeColor = Get-QualInk 3
    $lblSt.Location = New-Object System.Drawing.Point(16, $y)
    $lblSt.Size = New-Object System.Drawing.Size($W, ([System.Windows.Forms.TextRenderer]::MeasureText($errTxt, $fS, (New-Object System.Drawing.Size($W, 10000)), $tf).Height + 2))
    $y = $lblSt.Bottom + 8
    $btnDef = New-Object System.Windows.Forms.Button; $btnDef.Name = 'btnJitDefault'; $btnDef.Text = (T 'Valeurs par défaut'); $btnDef.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnDef.Text 'Refresh' 150), 34)
    $btnOk = New-Object System.Windows.Forms.Button; $btnOk.Name = 'btnJitOk'; $btnOk.Text = (T 'Enregistrer'); $btnOk.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnOk.Text 'Save' 140), 34)
    $btnNo = New-Object System.Windows.Forms.Button; $btnNo.Name = 'btnJitCancel'; $btnNo.Text = (T 'Annuler'); $btnNo.Size = New-Object System.Drawing.Size(110, 34)
    $btnNo.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    Set-Btn $btnDef 'Refresh' 'normal'; Set-Btn $btnOk 'Save' 'primary'; Set-Btn $btnNo '' 'normal'
    $btnDef.Location = New-Object System.Drawing.Point(16, $y)
    $btnNo.Location = New-Object System.Drawing.Point((16 + $W - $btnNo.Width), $y)
    $btnOk.Location = New-Object System.Drawing.Point(($btnNo.Left - 8 - $btnOk.Width), $y)
    $dlg.ClientSize = New-Object System.Drawing.Size(($W + 32), ($y + $btnOk.Height + 16))
    $dlg.CancelButton = $btnNo                        # pas d AcceptButton : Entree n enregistre pas
    $dlg.Controls.AddRange(@($l1, $cmb, $i2, $l2, $numOk, $u1, $i3, $l3, $numWatch, $u2, $i4, $l4, $l5, $lblSt, $btnDef, $btnOk, $btnNo))
    $dlg.ActiveControl = $cmb
    [void](Set-DlgFit $dlg ([System.Windows.Forms.Screen]::FromControl($form).WorkingArea))
    # Etat partage avec les gestionnaires (portee script) : prereglage <-> valeurs, sans boucle ; texte d etat efface a
    # chaque changement de valeur
    $script:JitDlg = @{ Presets = $presets; Cmb = $cmb; Ok = $numOk; Watch = $numWatch; Busy = $false; Dlg = $dlg; State = $lblSt; Err = $errTxt }
    $numOk.Value = $script:JitterOk; $numWatch.Value = $script:JitterWatch
    $sync = {
        $s = $script:JitDlg
        if (-not $s -or $s.Busy) { return }
        $s.State.Text = ''
        $s.Busy = $true
        $i = -1
        for ($k = 0; $k -lt $s.Presets.Count; $k++) { if ($s.Presets[$k].Ok -eq [int]$s.Ok.Value -and $s.Presets[$k].Watch -eq [int]$s.Watch.Value) { $i = $k } }
        $s.Cmb.SelectedIndex = $(if ($i -ge 0) { $i } else { $s.Presets.Count })
        $s.Busy = $false
    }
    & $sync
    $numOk.Add_ValueChanged($sync); $numWatch.Add_ValueChanged($sync)
    $cmb.Add_SelectedIndexChanged({
        $s = $script:JitDlg
        if (-not $s -or $s.Busy -or $s.Cmb.SelectedIndex -lt 0 -or $s.Cmb.SelectedIndex -ge $s.Presets.Count) { return }
        $s.Busy = $true; $s.State.Text = ''
        $pr = $s.Presets[$s.Cmb.SelectedIndex]
        $s.Ok.Value = $pr.Ok; $s.Watch.Value = $pr.Watch
        $s.Busy = $false
    })
    $btnDef.Add_Click({ $script:JitDlg.Cmb.SelectedIndex = 0 })
    $btnOk.Add_Click({
        $s = $script:JitDlg
        # Seuils incoherents : texte d etat (R7), la fenetre reste ouverte
        if ([int]$s.Watch.Value -lt [int]$s.Ok.Value + 10) { $s.State.Text = $s.Err; return }
        $s.Dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
    })
    try {
        $dr = $dlg.ShowDialog($form)
        if ($dr -eq [System.Windows.Forms.DialogResult]::OK) {
            Set-JitterThresholds ([int]$numOk.Value) ([int]$numWatch.Value)
            [void](Save-Config)
            Append-Log ((T "Réglage du jitter : SAIN sous {0} ns, À SURVEILLER sous {1} ns, CRITIQUE au-delà (prochaines mesures).") -f "$($script:JitterOk)", "$($script:JitterWatch)")
        }
    } finally {
        $script:JitDlg = $null
        Clear-DlgGdi $dlg $gdi
    }
}

# Metriques d une piste (liste de ScpRev, un par tour) : base commune de l onglet Qualite et du
# controle apres ecriture, pour que « piste faible » ait partout la meme definition.
# 12.14 rc2 : AsymNA (cle toujours presente), vrai pour une piste lisible dont l asymetrie n est pas mesuree : elle porte
# trop peu d intervalles de 3 ou de 4 cellules (piste de remplissage, piste presque vide). Asym vaut alors 0 (elle ne
# compte pas dans Score), R3 et R4 NaN (rapport non mesure) ; Score et Level restent des nombres. Avant : le rapport
# NaN d un tour sans aucun intervalle de 3 ou de 4 cellules donnait Asym et Score NaN, et le resume de l asymetrie
# (Get-AsymSummary) levait une exception a leur conversion en entier : mesure et controle apres ecriture sans resultat
function Get-TrackMetrics($st) {
    # 12.8.2 : Ooc sans le premier intervalle de la lecture ni les hors classe de la zone de l index, Stab sur tours
    # alignes (Read-ScpFile, Set-ScpTrackPost : propriete Post du tour 0) ; ZoneOoc : hors classe ecartes (tous tours) ;
    # ZoneFarNs : distance a l index de la grappe ecartee la plus lointaine ; StabAligned : faux = ecart du nombre de flux
    # (moins de 3 tours, haute densite, secteurs durs, piste sans post-traitement : calibration) ; StabFallback :
    # alignement tente mais sans ancres communes (repli sur l ecart du nombre de flux, signale au journal). 12.10 (S13) :
    # StructOoc : hors classe reproductibles retires (tous tours) ; StructOver : plafond ScpStructMax depasse, aucun retire
    # 12.14 : JoinDrop, JoinMaxNs, JoinFarNs : trous du raccord d ecriture ecartes (Read-ScpFile -IdxJoin ; 0 sans lui)
    $m = @{ Bad = $false; Missing = $false; J = 0.0; R3 = 0.0; R4 = 0.0; Ooc = 0.0; Dr = 0.0; Cell = 0.0; Stab = 0.0; Asym = 0.0; AsymNA = $false; NoSignal = $false; Score = 9999; Level = 2
            Weak = $false; ShortUnstable = $false; Blocks = 0; Unstable = 0; MaxRun = 0; RunPos = -1; ZoneOoc = 0; ZoneFarNs = 0; StabAligned = $false; StabFallback = $false; StructOoc = 0; StructOver = 0
            JoinDrop = 0; JoinMaxNs = 0; JoinFarNs = 0; StabJ = 0.0; AllRms = [double]::NaN; AllP999 = [double]::NaN }
    $list = @($st)
    if ($list.Count -eq 0) { $m.Bad = $true; return $m }
    foreach ($x in $list) { if ([double]::IsNaN($x.Jitter)) { $m.Bad = $true } }
    if ($m.Bad) { return $m }
    $m.J    = ($list | Measure-Object -Property Jitter -Average).Average
    $m.R3   = ($list | Measure-Object -Property R3 -Average).Average
    $m.R4   = ($list | Measure-Object -Property R4 -Average).Average
    # 12.13 rc2 : gain structurel de l asymetrie de la piste (ScpRev.Gs, 030), moyenne des tours qui le portent ; NaN sans
    # eux (piste presque sans intervalle de 3 ou de 4 cellules, tours factices des tests sans ce champ) : Get-TrackAsymGain
    $gl = @(foreach ($x in $list) { $gp = $x.PSObject.Properties['Gs']; if ($gp -and $null -ne $gp.Value -and -not [double]::IsNaN([double]$gp.Value)) { [double]$gp.Value } })
    $m.Gs   = $(if ($gl.Count -gt 0) { ($gl | Measure-Object -Average).Average } else { [double]::NaN })
    # 12.14 rc2 : asymetrie non mesuree (AsymNA) : a) rapport moyen 3T/2T ou 4T/2T non fini (un tour sans aucun intervalle
    # de 3 ou de 4 cellules : ScpStats.Analyze rend ce rapport NaN, avec un jitter fini) ; b) des tours portent le champ Gs
    # et aucun n a de gain structurel fini (moins de GsMinN intervalles de 3 ou de 4 cellules dans chaque tour, 030 : les
    # rapports sont finis mais ne reposent que sur une poignee d intervalles, et leur asymetrie faisait de la piste la
    # pire d un original sain). Tours sans le champ Gs (tours factices des tests) : mesuree des que les deux rapports sont
    # finis, comme avant. Rapports non mesures : NaN, convention que suivent deja les lecteurs de l asymetrie signee
    # (asymetrie attendue d une ecriture pour un lecteur cible, plus bas ; Get-WriteZoneGap, 170 ;
    # Get-TargetRecalReadback, 172 ; Get-ContentTrackAsym, 276)
    $gsN = 0; $gsF = 0
    foreach ($x in $list) { $gp = $x.PSObject.Properties['Gs']; if ($gp -and $null -ne $gp.Value) { $gsN++; if (-not [double]::IsNaN([double]$gp.Value) -and -not [double]::IsInfinity([double]$gp.Value)) { $gsF++ } } }
    # 12.15 rc3 : ecart de tous les intervalles (ScpRev.AllRms et AllP999, 030), moyenne des tours qui le portent ; NaN sans
    # eux (haute densite, tours factices des tests). Affichage et export seulement (Get-AllDevCells)
    foreach ($an in 'AllRms', 'AllP999') {
        $al = @(foreach ($x in $list) { $ap = $x.PSObject.Properties[$an]; if ($ap -and $null -ne $ap.Value -and -not [double]::IsNaN([double]$ap.Value)) { [double]$ap.Value } })
        if ($al.Count -gt 0) { $m[$an] = [double]($al | Measure-Object -Average).Average }
    }
    $m.AsymNA = [bool]([double]::IsNaN([double]$m.R3) -or [double]::IsInfinity([double]$m.R3) -or [double]::IsNaN([double]$m.R4) -or [double]::IsInfinity([double]$m.R4) -or ($gsN -gt 0 -and $gsF -eq 0))
    if ($m.AsymNA) { $m.R3 = [double]::NaN; $m.R4 = [double]::NaN }
    $m.Ooc  = ($list | Measure-Object -Property OutOfClass -Average).Average
    $m.Dr   = ($list | Measure-Object -Property Dropouts -Average).Average
    $m.Cell = ($list | Measure-Object -Property Cell -Average).Average
    $nf     = $list | ForEach-Object { $_.NFlux }
    $m.Stab = ($nf | Measure-Object -Maximum).Maximum - ($nf | Measure-Object -Minimum).Minimum
    $pp = $list[0].PSObject.Properties['Post']
    if ($pp -and $pp.Value) {
        $m.ZoneOoc = [int]$pp.Value.ZoneOoc; $m.ZoneFarNs = [int]$pp.Value.ZoneFarNs
        if ($pp.Value.ContainsKey('StructOoc')) { $m.StructOoc = [int]$pp.Value.StructOoc }   # 12.10 (S13)
        if ($pp.Value.ContainsKey('StructOver')) { $m.StructOver = [int]$pp.Value.StructOver }
        if ($pp.Value.ContainsKey('JoinDrop')) { $m.JoinDrop = [int]$pp.Value.JoinDrop; $m.JoinMaxNs = [int]$pp.Value.JoinMaxNs; $m.JoinFarNs = [int]$pp.Value.JoinFarNs }   # 12.14
        if ([int]$pp.Value.StabAl -ge 0) { $m.Stab = [int]$pp.Value.StabAl; $m.StabAligned = $true }
        elseif ($pp.Value.Tried) { $m.StabFallback = $true }
    }
    $m.Asym = $(if ($m.AsymNA) { 0.0 } else { [math]::Abs($m.R3 - 1.5) + [math]::Abs($m.R4 - 2.0) })   # 12.14 rc2 : non mesuree, 0
    $m.Score = Get-TrackScore $m
    # 12.15 rc2 (C4b) : stabilite jugee, StabJ (passee a tous les appels de Get-HealthLevel) : 0 quand les tours ne
    # s alignent pas (StabFallback) et que l ecart du nombre de flux reste d au plus StabFallbackOk (040), sinon Stab.
    # Erreurs, trous et jitter juges comme avant ; Stab garde sa valeur (tableau, score). Sans StabFallbackOk : Stab
    $m.StabJ = [double]$m.Stab
    if ($m.StabFallback -and $null -ne $script:StabFallbackOk -and [double]$m.Stab -le [double]$script:StabFallbackOk) { $m.StabJ = 0.0 }
    $m.Level = Get-HealthLevel $m.Ooc $m.Dr $m.StabJ $m.J
    # Stabilite d un tour a l autre (Read-ScpFile, premier tour) : blocs de 32 intervalles absents d au moins deux autres
    # tours. Weak : au moins 3 blocs consecutifs (une dizaine d octets), au plus le quart de la piste = bits faibles d une
    # protection probable, ou defaut localise ; non reproductible par une copie, qui n ecrit qu un tour. ShortUnstable :
    # 2 blocs, raccord d ecriture a cheval sur deux blocs ou courte zone de protection : pas d alerte, mais jamais reecrite
    # sur une disquette identique a l original.
    $r0 = $list[0]
    if ($r0.Blocks -gt 0) {
        $m.Blocks = $r0.Blocks; $m.Unstable = $r0.Unstable; $m.MaxRun = $r0.MaxRun; $m.RunPos = $r0.RunPos
        $m.Weak = ($r0.MaxRun -ge 3 -and $r0.Unstable * 4 -le $r0.Blocks)
        $m.ShortUnstable = ($r0.MaxRun -ge 2 -and -not $m.Weak)
    }
    # 12.14 rc2 : piste « sans signal » (jamais formatee, effacee ou abimee : aucune structure MFM reconnue), seuils
    # NoSignal* (040, avec le releve qui les fonde) : a CHAQUE tour, part des intervalles hors classe et jitter rapporte
    # a la cellule au moins aux seuils ; avec l analyse de stabilite (blocs du premier tour), part des blocs absents des
    # autres tours au moins au seuil (une piste structuree d une autre densite se relit pareil d un tour a l autre : elle
    # reste jugee). Seuils absents (fonction chargee sans 040) : jamais sans signal. Etat, score et asymetrie de la piste
    # inchanges : seule la mesure d une disquette lit cette cle (Invoke-AlignAnalysis : piste non jugee) ; au controle
    # d une ecriture, une piste ecrite qui se relit ainsi reste « CRITIQUE »
    $nsO = [double]$script:NoSignalOocShare; $nsJ = [double]$script:NoSignalJitterCell
    $ns = ($nsO -gt 0 -and $nsJ -gt 0 -and [double]$script:NoSignalUnstableShare -gt 0)
    if ($ns) {
        foreach ($x in $list) {
            $nfx = [double]$x.NFlux; $clx = [double]$x.Cell
            if (-not ($nfx -gt 0 -and $clx -gt 0 -and [double]$x.OutOfClass -ge $nsO * $nfx -and [double]$x.Jitter -ge $nsJ * $clx)) { $ns = $false; break }
        }
    }
    if ($ns -and $r0.Blocks -gt 0 -and [double]$r0.Unstable -lt [double]$script:NoSignalUnstableShare * [double]$r0.Blocks) { $ns = $false }
    $m.NoSignal = [bool]$ns
    return $m
}

function Get-TrackScore($m) {
    # Note de lecture d une piste (plus basse = mieux) : jitter, asymetrie (x 2000), erreurs, trous, stabilite
    # 12.11 : poids de l asymetrie lu dans $script:ScoreAsymK (040, valeur inchangee), que Get-AsymSummary lit aussi
    # 12.11 rc4 (R10) : piste qui porte une asymetrie attendue (Set-TrackAsymExpected) : son ecart a l attendu (AsymDev)
    # est compte a la place de l asymetrie mesuree ; sans elle, meme valeur qu avant
    # 12.13 : ecart juge sur la tendance de sa tete (AsymJudge, Set-AsymHeadTrend) quand elle est posee
    # 12.14 rc2 : asymetrie non mesuree (AsymNA, Get-TrackMetrics) : comptee pour 0 ; de meme, par precaution, une valeur
    # non finie dans des metriques construites ailleurs : le score reste un nombre
    # 12.15 rc3 : asymetrie mesuree mais non jugee (AsymSkip : piste ecrite par le flux de la table par motif, qui la change
    # expres ; Show-WriteCheckTable, 170) : comptee pour 0 aussi
    $a = if ($null -ne $m.AsymJudge) { [double]$m.AsymJudge } elseif ($null -ne $m.AsymDev) { [double]$m.AsymDev } else { [double]$m.Asym }
    if ($m.AsymNA -or $m.AsymSkip -or [double]::IsNaN($a) -or [double]::IsInfinity($a)) { $a = 0.0 }
    return [math]::Round([double]$m.J + [double]$script:ScoreAsymK * $a + 5 * [double]$m.Ooc + 50 * [double]$m.Dr + [double]$m.Stab, 0)
}

function Get-AsymExpGain([double]$gain = [double]::NaN) {
    # 12.11 rc7 (R16) : gain de l asymetrie attendue : $gain (2 x pente mesuree par la mesure sur l image, Rep.AsymGain,
    # 170) s il est fini et positif, sinon AsymExpGainFallback (040)
    if ([double]::IsNaN($gain) -or [double]::IsInfinity($gain) -or $gain -le 0) { return [double]$script:AsymExpGainFallback }
    return $gain
}

function Get-TrackAsymGain($m, [double]$gain = [double]::NaN) {
    # 12.13 rc2 : gain de l asymetrie attendue de la piste $m (metriques de Get-TrackMetrics) : gain de sa tete
    # (Get-AsymExpGain $gain) x part de ce gain que le contenu de la piste restitue : Gs / AsymGainRef, de AsymGainRelMin
    # a 1 (Gs : gain structurel de la piste ; constantes et essai du 04/12/2026 : 040). gw ne deplace que les transitions
    # entre un intervalle de 2 cellules et un plus long : une piste presque vide repond trois fois moins a la
    # precompensation qu une piste de donnees, et son asymetrie relue se convertit en ns avec ce gain reduit. Part de 1
    # sans Gs (piste sans ce champ, Gs non mesure) : gain de la tete, comme avant ; Gs nul, mesure (aucune transition
    # deplacee) : le plancher. $gain = 1 : rend la part seule
    $g = [double](Get-AsymExpGain $gain)
    if ($null -eq $m -or $null -eq $m.Gs) { return $g }
    $s = [double]$m.Gs
    if ([double]::IsNaN($s) -or [double]::IsInfinity($s) -or $s -lt 0) { return $g }
    return $g * [math]::Max([double]$script:AsymGainRelMin, [math]::Min(1.0, $s / [double]$script:AsymGainRef))
}

function Get-AsymExpected([double]$excessNs, [double]$cellNs, [double]$gain = [double]::NaN) {
    # 12.11 rc4 (R10) : asymetrie attendue, signee, d une piste ecrite $excessNs ns au-dessus (> 0) ou au-dessous (< 0) de
    # la precompensation que le lecteur qui la relit aurait ecrite pour lui-meme : g x exces / cellule ; $null sans cellule
    # mesuree. 12.11 rc7 (R16) : g = Get-AsymExpGain $gain (pente de la tete mesuree sur l image, sinon le repli de 040)
    if ([double]::IsNaN($cellNs) -or $cellNs -le 0) { return $null }
    return [double](Get-AsymExpGain $gain) * $excessNs / $cellNs
}

function Set-TrackAsymExpected($m, [double]$excessNs, [double]$gain = [double]::NaN) {
    # 12.11 rc4 (R10) : piste d une disquette ecrite pour un lecteur cible et relue par le lecteur qui l a ecrite (controle
    # apres ecriture, Show-WriteCheckTable, 170). Pose dans ses metriques AsymExp (asymetrie attendue, Get-AsymExpected),
    # AsymGap (mesuree - attendue ; mesuree signee : somme des ecarts des rapports 3T/2T et 4T/2T a 1,5 et a 2, soit
    # « Asym. » au signe pres quand ils vont dans le meme sens) et AsymDev (ce que le score et la couleur de la case jugent
    # a la place de « Asym. » : valeurs absolues des deux ecarts, la moitie de l attendue retiree de chacun ; jamais sous
    # |AsymGap| : une asymetrie d une autre forme que l attendue n est pas effacee ; attendue nulle : « Asym. »), puis
    # recalcule Score (Get-TrackScore). Asym, R3 et R4 gardent les valeurs mesurees ; l etat de la piste (Get-HealthLevel)
    # ne lit rien de tout cela. Piste illisible, cellule ou rapport non mesure : rien. 12.11 rc7 (R16) : gain $gain de la
    # tete (Get-AsymExpGain), garde dans AsymGain pour convertir l ecart en ns (GapNs, Get-AsymSummary). 12.13 rc2 : gain
    # de la piste, celui de sa tete reduit selon son contenu (Get-TrackAsymGain)
    # 12.14 rc2 : piste a asymetrie non mesuree (AsymNA, Get-TrackMetrics : R3 et R4 NaN) : rien non plus, par la garde
    # du rapport non mesure ; ni AsymExp ni AsymDev, et « - » dans les colonnes « Attendue » et « Ecart » (Add-AlExpCells)
    if ($null -eq $m -or $m.Bad) { return }
    $g = [double](Get-TrackAsymGain $m $gain)
    $x = Get-AsymExpected $excessNs ([double]$m.Cell) $g
    $d3 = [double]$m.R3 - 1.5; $d4 = [double]$m.R4 - 2.0
    if ($null -eq $x -or [double]::IsNaN($d3) -or [double]::IsNaN($d4)) { return }
    $m.AsymGain = $g
    $m.AsymExp = [double]$x
    $m.AsymGap = ($d3 + $d4) - [double]$x
    $m.AsymDev = [math]::Abs($d3 - [double]$x / 2) + [math]::Abs($d4 - [double]$x / 2)
    $m.AsymJudge = $null   # 12.13 : tendance de la tete posee ensuite, toutes les pistes connues (Set-AsymHeadTrend)
    $m.Score = Get-TrackScore $m
}

function Set-AsymHeadTrend($tracks) {
    # 12.13 : pistes a asymetrie attendue (Set-TrackAsymExpected) : ce que le SCORE compte pour l ecart a l attendu devient
    # la tendance de la tete (AsymJudge) : droite robuste de l ecart juge de ses pistes (AsymDev) sur les medianes par
    # blocs de AsymTrendBlock cylindres (Get-WriteHeadLine, 170), jamais negative ; score recalcule. Raison (20 ecritures
    # pour un lecteur cible relues par lui, hors depot) : l ecart propre a une piste ou a une zone, vu par le lecteur qui
    # a ecrit, ne se retrouve pas a la lecture du lecteur cible (correlation piste a piste nulle sur les disquettes au
    # facteur mesure) ; la tendance de la tete, si. AsymDev, AsymGap, la couleur de la case « Asym. » et le jugement par
    # tete (Get-AsymSummary) restent ceux de chaque piste. $tracks : cle 'cylindre.tete' -> metriques. Rend le nombre de
    # pistes jugees sur la tendance
    # 12.13 rc2 : une tendance par tete et par famille de pistes. Pistes de donnees (part du gain que leur contenu
    # restitue, Get-TrackAsymGain $m 1, d au moins WriteZoneGainRelMin) : droite sur leur ecart ramene a celui d une
    # piste de donnees (AsymDev / part), rendue a chacune selon sa part. Pistes presque vides : droite sur leur ecart
    # tel que lu. Une piste de donnees n est plus jugee sur l ecart des pistes vides qui l entourent, qui n en montrent
    # que le tiers ; et cet ecart n est pas divise par leur part : AsymDev, somme de valeurs absolues, porte un plancher
    # (bruit de la mesure, decalage propre de ces pistes, 040) qui ne vient pas de la precompensation, que la division
    # triplerait et que la droite reporterait sur les pistes de donnees. Tete aux pistes toutes de part 1 (donnees, ou
    # sans gain structurel) : valeurs d avant
    # 12.15 rc3 (etape 12g) : ecriture avec la table par motif (pistes AsymSkip) : l ecart que Get-AsymSummary ne juge pas ne pese
    # pas dans le score : memes seuils (040), AsymJudgeMinHead pistes a asymetrie attendue sur la tete, puis AsymJudgeMin sur
    # les tetes qui restent. En dessous, il est compte pour 0 : seule de sa tete, une piste ecrite depuis l image etait notee
    # sur son propre ecart, et non sur une tendance, et son score dependait du reglage de la table pour les memes commandes
    # et la meme relecture. Sans piste AsymSkip, rien ne change
    if (-not $tracks) { return 0 }
    $by = @{}
    foreach ($k in @($tracks.Keys)) {
        $m = $tracks[$k]; $p = @(([string]$k) -split '\.')
        if (-not $m -or $m.Bad -or $p.Count -ne 2 -or $null -eq $m.AsymDev -or $null -eq $m.AsymExp) { continue }
        $sh = [double](Get-TrackAsymGain $m 1.0)
        $dat = ($sh -ge [double]$script:WriteZoneGainRelMin)
        if (-not $dat) { $sh = 1.0 }   # piste presque vide : ecart tel que lu, tendance de ses semblables
        $h = [string]$p[1] + $(if ($dat) { '' } else { ' v' })
        if (-not $by.ContainsKey($h)) { $by[$h] = New-Object System.Collections.Generic.List[object] }
        $by[$h].Add(@{ C = [int]$p[0]; E = [double]$m.AsymDev / $sh; M = $m; Sh = $sh })
    }
    $nh = @{}; $nk = 0; $skip = $false
    foreach ($m in @($tracks.Values)) { if ($m -and $m.AsymSkip -and -not $m.Bad -and -not (Test-AsymNA $m)) { $skip = $true; break } }
    if ($skip) {
        foreach ($h in @($by.Keys)) { $hk = $h.Substring(0, 1); $nh[$hk] = $by[$h].Count + [int]$nh[$hk] }
        foreach ($hk in @($nh.Keys)) { if ([int]$nh[$hk] -ge [int]$script:AsymJudgeMinHead) { $nk += [int]$nh[$hk] } }
    }
    $n = 0
    foreach ($h in @($by.Keys)) {
        if ($skip -and ([int]$nh[$h.Substring(0, 1)] -lt [int]$script:AsymJudgeMinHead -or $nk -lt [int]$script:AsymJudgeMin)) {
            foreach ($q in $by[$h]) { $q.M.AsymJudge = 0.0; $q.M.Score = Get-TrackScore $q.M }
            continue
        }
        $ln = Get-WriteHeadLine $by[$h].ToArray() ([int]$script:AsymTrendBlock)
        if (-not $ln) { continue }
        foreach ($q in $by[$h]) { $q.M.AsymJudge = [math]::Max(0.0, [double]$ln.A + [double]$ln.B * [int]$q.C) * [double]$q.Sh; $q.M.Score = Get-TrackScore $q.M; $n++ }
    }
    return $n
}

function Set-TargetMeasureExpected($plan, $tracks) {
    # 12.12 rc12 : mesure de l onglet Qualite jugee pour le lecteur cible (Get-TargetMeasurePlan, 172) : chaque piste
    # lisible recoit l asymetrie attendue de sa tete et de son cylindre (Excess, Gain ; au-dela du tableau : sa derniere
    # valeur, les profils y sont constants) et sa tete (AsymHead), comme au controle d une ecriture pour un lecteur cible
    # (Show-WriteCheckTable, 170) : le score et la couleur de la case « Asym. » jugent l ecart a l attendu ; l etat de la
    # piste ne change pas. $tracks : cle 'cylindre.tete' -> metriques (Get-TrackMetrics). Rend le nombre de pistes qui la
    # portent
    if (-not $plan -or -not $plan.On -or -not $tracks) { return 0 }
    $n = 0
    foreach ($k in @($tracks.Keys)) {
        $m = $tracks[$k]
        $p = @(([string]$k) -split '\.')
        if (-not $m -or $m.Bad -or $p.Count -ne 2) { continue }
        $h = [int]$p[1]
        $ex = $plan.Excess[$h]
        if ($null -eq $ex) { continue }
        $ex = @($ex)
        if ($ex.Count -eq 0) { continue }
        Set-TrackAsymExpected $m ([double]$ex[[math]::Min([int]$p[0], $ex.Count - 1)]) ([double]$plan.Gain[$h])
        if ($null -ne $m.AsymExp) { $m.AsymHead = "$h"; $n++ }
    }
    if ($n -gt 0) { [void](Set-AsymHeadTrend $tracks) }   # 12.13 : score sur la tendance de chaque tete
    return $n
}

function Get-TargetMeasureWarn($plan, $s, $tracks) {
    # 12.12 rc12 : avis d une mesure jugee pour le lecteur cible (Get-TargetMeasurePlan, 172 ; $s : Get-AsymSummary des
    # pistes et de leur asymetrie attendue ; $tracks : cle -> metriques), memes raisons qu a la fin du controle d une
    # ecriture pour un lecteur cible (170 : Get-TargetAsymWarn, Get-TargetStrictText), sans reecriture possible :
    # asymetrie eloignee de l attendu (Judge 'off' ; le facteur de la disquette mesuree n est jamais connu ici) ; pistes
    # SAINES ou le lecteur qui mesure compte des erreurs (Ooc > 0 : ni la zone de l index ni les intervalles
    # reproductibles, comme l etat de la piste). @{ Warn ; Text (suite de l etat du support, '' sinon) ; Keys (pistes saines
    # en erreur) }
    # 12.14 : les pistes saines en erreur ne comptent plus les pistes que la mesure ne juge pas : pistes protegees contre
    # la copie de l image IPF de la derniere ecriture gardee en memoire pour le lecteur qui mesure (Get-TargetWriteProt,
    # 172 : les lignes « NON JUGÉE » du tableau, Invoke-AlignAnalysis) et pistes de cette ecriture dont la
    # precompensation a ete adaptee a leur longueur (Mix, Get-TargetWriteMix, 172)
    $r = @{ Warn = $false; Text = ''; Keys = @() }
    if (-not $plan -or -not $plan.On) { return $r }
    $tgt = [string]$plan.Tgt
    $parts = @()
    $skip = @{}
    try {
        $wp = Get-TargetWriteProt ([string]$plan.Src) $tracks ([string]$script:AlignTmp)   # 12.15 rc2 (D8-l) : disquette reconnue
        if ($wp -and $wp.Prot) { foreach ($k in @($wp.Prot.Keys)) { $skip[[string]$k] = $true } }
        $wx = Get-TargetWriteMix ([string]$plan.Src) $tracks ([string]$script:AlignTmp)
        if ($wx) { foreach ($k in @($wx.Keys)) { $skip[[string]$k] = $true } }
    } catch { $skip = @{} }
    if ($s -and [int]$s.NExp -gt 0 -and [string]$s.Judge -ceq 'off') { $parts += (T " ; pour le lecteur cible {0} : asymétrie éloignée de l'attendu sur une disquette dont le facteur n'a pas été mesuré, sa lecture par le lecteur {0} n'est pas assurée  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas") -f $tgt }
    $ek = @(foreach ($k in @($tracks.Keys)) { $m = $tracks[$k]; if ($m -and -not $skip.ContainsKey([string]$k) -and -not $m.Bad -and -not $m.Weak -and [int]$m.Level -eq 0 -and [double]$m.Ooc -gt 0) { [string]$k } })
    if ($ek.Count -gt 0) {
        # Sort-TrackKeys rend deja un tableau protege : pas de @() autour
        $sk = Sort-TrackKeys $ek
        $r.Keys = $sk
        $parts += (T " ; pour le lecteur cible {0} : {1} piste(s) saine(s) comptent des erreurs : {2}  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas") -f $tgt, "$($ek.Count)", (Format-TrackList $sk)
    }
    $r.Warn = ($parts.Count -gt 0)
    $r.Text = $parts -join ''
    return $r
}

function Test-AsymNA($m) {
    # 12.14 rc2 : vrai pour une piste lisible dont l asymetrie n est pas mesuree : AsymNA pose par Get-TrackMetrics (trop
    # peu d intervalles de 3 ou de 4 cellules) ou, par precaution, Asym non finie dans des metriques construites ailleurs.
    # Faux pour une piste absente ou illisible. Lue par la case « Asym. » (Format-AsymCell, New-AlignRow), le resume
    # (Get-AsymSummary), l export (Get-AlignTableExport) et le journal (Invoke-AlignAnalysis ; Show-WriteCheckTable, 170)
    if ($null -eq $m -or $m.Bad) { return $false }
    if ($m.AsymNA) { return $true }
    $a = [double]$m.Asym
    return ([double]::IsNaN($a) -or [double]::IsInfinity($a))
}

function Get-AsymSign($m) {
    # 12.11 : signe de l asymetrie d une piste, d apres les ecarts des rapports moyens 3T/2T et 4T/2T a leurs valeurs
    # nominales (1,5 et 2) : +1 si les deux sont positifs (intervalles longs relus trop longs), -1 si les deux sont
    # negatifs (trop courts), 0 s ils sont de sens opposes ou nuls, ou si la piste est illisible
    # 12.14 rc2 : 0 aussi pour une piste a asymetrie non mesuree (AsymNA, Get-TrackMetrics)
    if ($null -eq $m -or $m.Bad -or $m.AsymNA) { return 0 }
    $d3 = [double]$m.R3 - 1.5; $d4 = [double]$m.R4 - 2.0
    if ($d3 -gt 0 -and $d4 -gt 0) { return 1 }
    if ($d3 -lt 0 -and $d4 -lt 0) { return -1 }
    return 0
}

function Format-AsymCell($m) {
    # 12.11 : texte de la case « Asym. » du tableau : valeur au format de toujours, precedee du signe de Get-AsymSign
    # quand la case n est pas verte (Get-AlLevel 'asym' au moins 1) et que les deux ecarts vont dans le meme sens ;
    # l export garde la valeur sans signe, a cote de ses colonnes « Ecart 3T » et « Ecart 4T »
    # 12.14 rc2 : « - » pour une piste a asymetrie non mesuree (Test-AsymNA), a l ecran comme dans l export
    if (Test-AsymNA $m) { return '-' }
    $t = '{0:N3}' -f $m.Asym
    if ((Get-AlLevel 'asym' $m.Asym) -lt 1) { return $t }
    $s = Get-AsymSign $m
    if ($s -gt 0) { return '+' + $t }
    if ($s -lt 0) { return '-' + $t }
    return $t
}

function Get-AsymSummary($ms) {
    # 12.11 : resume de l asymetrie d un resultat, sur ses pistes lisibles : N pistes, Pos et Neg pistes de signe + et -
    # (Get-AsymSign), Med asymetrie mediane, Points part de l asymetrie dans le score moyen (ScoreAsymK x moyenne, le
    # poids de Get-TrackScore), Kind '+' ou '-' quand la mediane sort de la classe verte (Get-AlLevel) et qu au moins
    # AsymSignPct % des pistes portent ce signe (arithmetique entiere), '' sinon. Source unique de la phrase du journal,
    # de l infobulle de la carte et de l en-tete de l export (Get-AsymSummaryText). Lectures gardees du 02/11/2026 (un
    # lecteur, long track) : signe + a la courbe entiere, - au quart de la courbe, aucun resume au facteur mesure
    # $ms : tableau, liste ou table seule ; foreach et non @() : sous PowerShell 7, @() sur une List[object] echoue
    # 12.14 rc2 : pistes lisibles a asymetrie non mesuree (Test-AsymNA : AsymNA de Get-TrackMetrics, ou Asym non finie de
    # metriques construites ailleurs) comptees a part, dans NA : ni dans N, Pos, Neg et la mediane, ni dans les
    # statistiques de l asymetrie attendue. Points et DevPoints restent rapportes au nombre de toutes les pistes
    # lisibles, comme le score moyen, ou ces pistes comptent pour 0. Aucune piste mesuree : N = 0 et resume vide, comme
    # sans piste lisible (ni NExp ni Judge : lus comme 0 et '' par les appelants). Avant : une seule asymetrie NaN
    # rendait la somme NaN et sa conversion en entier levait une exception
    # 12.15 rc3 : pistes ecrites avec la table par motif, a l asymetrie mesuree mais non jugee (AsymSkip) : comptees a part,
    # dans NJ, comme les non mesurees dans NA. Avec elles, une tete a moins de AsymJudgeMinHead pistes a asymetrie attendue
    # sort du jugement (table d une seule tete : son cylindre 0, toujours ecrit depuis l image, decidait seul), et moins de
    # AsymJudgeMin pistes restantes : aucun jugement (NExp 0, Judge '', Kind '') ; sans elles, rien ne change
    $ok = New-Object System.Collections.Generic.List[object]
    foreach ($x in $ms) { if ($null -ne $x -and -not $x.Bad) { $ok.Add($x) } }
    $mes = New-Object System.Collections.Generic.List[object]
    $nj = 0
    foreach ($x in $ok) { if (-not (Test-AsymNA $x)) { if ($x.AsymSkip) { $nj++ } else { $mes.Add($x) } } }
    $s = @{ N = $mes.Count; NA = $ok.Count - $mes.Count - $nj; NJ = $nj; Pos = 0; Neg = 0; Med = 0.0; Points = 0; Kind = '' }
    if ($mes.Count -eq 0) { return $s }
    $sum = 0.0
    foreach ($m in $mes) {
        $g = Get-AsymSign $m
        if ($g -gt 0) { $s.Pos++ } elseif ($g -lt 0) { $s.Neg++ }
        $sum += [double]$m.Asym
    }
    $s.Med = [double](Get-Median @($mes | ForEach-Object { [double]$_.Asym }))
    $s.Points = [int][math]::Round([double]$script:ScoreAsymK * $sum / $ok.Count)
    if ((Get-AlLevel 'asym' $s.Med) -ge 1) {
        if (100 * $s.Pos -ge [int]$script:AsymSignPct * $s.N) { $s.Kind = '+' }
        elseif (100 * $s.Neg -ge [int]$script:AsymSignPct * $s.N) { $s.Kind = '-' }
    }
    # 12.11 rc4 (R10) : pistes qui portent une asymetrie attendue (Set-TrackAsymExpected : disquette ecrite pour un lecteur
    # cible, relue par le lecteur qui l a ecrite). NExp : leur nombre ; ExpMed, MeasMed : medianes de l attendue et de la
    # mesuree signee ; GapMed : mediane des ecarts mesuree - attendue ; In : pistes dont l ecart juge (AsymDev) reste dans
    # la classe verte de l asymetrie ; DevPoints : part de l asymetrie dans le score moyen telle que Get-TrackScore la
    # compte (AsymDev des pistes qui le portent, Asym des autres ; Points garde la part de l asymetrie mesuree). Judge,
    # tete par tete (AsymHead, pose par Show-WriteCheckTable, 170), le moins bon des jugements garde : pour une tete, 'ok'
    # si l ecart median de ses pistes ne depasse pas AsymExpOkTol et si AsymExpInPct % au moins d entre elles sont dans la
    # classe verte, 'off' si cet ecart median depasse AsymExpNearTol, 'near' sinon (dans le doute : « proche », jamais
    # « conforme ») ; un ecart propre a une tete n est ainsi pas dilue par l autre. '' sans piste a asymetrie attendue :
    # resume de toujours. GapMed, In, ExpMed, MeasMed et DevPoints restent ceux de l ensemble (la phrase ne change pas)
    $s.NExp = 0; $s.Judge = ''
    $ex = New-Object System.Collections.Generic.List[object]
    foreach ($m in $mes) { if ($null -ne $m.AsymExp) { $ex.Add($m) } }
    if ($nj -gt 0) {   # 12.15 rc3
        $nh = @{}; foreach ($m in $ex) { $hk = [string]$m.AsymHead; $nh[$hk] = 1 + [int]$nh[$hk] }
        $kp = New-Object System.Collections.Generic.List[object]
        foreach ($m in $ex) { if ([int]$nh[[string]$m.AsymHead] -ge [int]$script:AsymJudgeMinHead) { $kp.Add($m) } }
        if ($kp.Count -lt [int]$script:AsymJudgeMin) { $s.Kind = ''; $kp.Clear() }
        $ex = $kp
    }
    if ($ex.Count -gt 0) {
        $s.NExp = $ex.Count; $s.In = 0; $dev = 0.0
        foreach ($m in $mes) { $dev += $(if ($null -ne $m.AsymJudge) { [double]$m.AsymJudge } elseif ($null -ne $m.AsymDev) { [double]$m.AsymDev } else { [double]$m.Asym }) }   # 12.13 : comme Get-TrackScore
        foreach ($m in $ex) { if ((Get-AlLevel 'asym' ([double]$m.AsymDev)) -lt 1) { $s.In++ } }
        $s.ExpMed = [double](Get-Median @($ex | ForEach-Object { [double]$_.AsymExp }))
        $s.MeasMed = [double](Get-Median @($ex | ForEach-Object { [double]$_.AsymExp + [double]$_.AsymGap }))
        # 12.13 rc2 : GapMed, l ecart que la carte montre a cote du jugement (Get-AsymExpLine), est comme lui ramene a
        # celui d une piste de donnees (ecart / part du gain, Get-TrackAsymGain $m 1) ; ExpMed et MeasMed : valeurs lues
        $s.GapMed = [double](Get-Median @($ex | ForEach-Object { [double]$_.AsymGap / [double](Get-TrackAsymGain $_ 1.0) }))
        # 12.11 rc6 (R14) : GapNs, mediane de l ecart converti en ns (Get-AsymExpected a l envers : ecart x cellule / g) :
        # < 0, disquette sous-compensee pour le lecteur cible ; > 0, sur-compensee. 12.11 rc7 (R16) : g de chaque piste, celui
        # de son attendue (AsymGain, Set-TrackAsymExpected ; piste sans : Get-AsymExpGain, le repli de 040)
        $s.GapNs = [double](Get-Median @($ex | ForEach-Object { [double]$_.AsymGap * [double]$_.Cell / [double](Get-AsymExpGain $(if ($null -ne $_.AsymGain) { [double]$_.AsymGain } else { [double]::NaN })) }))
        $s.DevPoints = [int][math]::Round([double]$script:ScoreAsymK * $dev / $ok.Count)
        # Jugement tete par tete (AsymHead, pose par Show-WriteCheckTable : courbe ecrite et facteur de la disquette sont
        # par tete), le moins bon des deux garde ; pistes sans AsymHead : un seul groupe, jugement d ensemble
        # 12.13 rc2 : ecart de chaque piste ramene a celui d une piste de donnees (divise par la part du gain que son
        # contenu restitue, Get-TrackAsymGain $m 1) avant la mediane : pour la meme erreur de precompensation, l ecart
        # d une piste presque vide est trois fois plus petit, et une tete aux pistes presque toutes vides, sous-compensee
        # de 70 ns, serait jugee « proche » de l attendu. Part de 1 : valeur d avant
        $rk = @{ ok = 0; near = 1; off = 2 }; $s.Judge = 'ok'
        foreach ($hk in @($ex | ForEach-Object { [string]$_.AsymHead } | Sort-Object -Unique)) {
            $gr = @($ex | Where-Object { [string]$_.AsymHead -ceq $hk })
            $g = [math]::Abs([double](Get-Median @($gr | ForEach-Object { [double]$_.AsymGap / [double](Get-TrackAsymGain $_ 1.0) })))
            $in = @($gr | Where-Object { (Get-AlLevel 'asym' ([double]$_.AsymDev)) -lt 1 }).Count
            $j = if ($g -le [double]$script:AsymExpOkTol -and 100 * $in -ge [int]$script:AsymExpInPct * $gr.Count) { 'ok' } elseif ($g -le [double]$script:AsymExpNearTol) { 'near' } else { 'off' }
            if ($rk[$j] -gt $rk[$s.Judge]) { $s.Judge = $j }
        }
    }
    return $s
}

function Get-AsymSummaryText($s, [switch]$Always, $For = $null) {
    # 12.11 : phrase du resume de l asymetrie (Get-AsymSummary) : signe commun, pistes qui le portent, mediane, part du
    # score moyen. Sans signe commun : chaine vide, ou forme courte avec -Always (en-tete de l export) ; sans piste
    # lisible : chaine vide. La phrase reste conditionnelle (« comme apres une ecriture... » : regle etablie sur un seul
    # lecteur) et ne donne aucune consigne : le conseil de mesure reste celui de Get-WriteFactorHint (140)
    # 12.14 rc2 : les pistes comptees sont celles dont l asymetrie est mesuree (N de Get-AsymSummary) ; aucune : chaine vide
    # 12.11 rc4 (R10) : $For = @{ Target ; Src } (resultat d un controle apres une ecriture pour le lecteur cible Target,
    # relue par le lecteur Src, Show-WriteCheckTable) et pistes a asymetrie attendue : la phrase juge l ecart a l attendu
    # (Judge : conforme, proche, eloignee), donne les medianes attendue et mesuree, signees, et la part de l ecart dans le
    # score moyen a cote de celle de l asymetrie mesuree ; elle ne dit rien de ce que lira le lecteur cible, sinon que ce
    # n est pas predit. Sans $For : phrases de toujours
    # 12.15 rc3 : pistes ecrites avec la table par motif (NJ) : une phrase dit que leur asymetrie n est pas jugee ; seule quand
    # il reste trop peu de pistes a asymetrie attendue, a la suite du jugement des autres sinon
    if ($null -ne $s -and [int]$s.NJ -gt 0) {
        $tj = (T "L'asymétrie des {0} piste(s) écrite(s) avec la table par motif n'est pas jugée : la table la modifie exprès.") -f "$([int]$s.NJ)"
        if (-not $For -or [int]$s.NExp -le 0) { return $tj }
        $o = $s.Clone(); $o.NJ = 0
        return ((Get-AsymSummaryText $o -For $For) + ' ' + $tj)
    }
    if ($null -eq $s -or [int]$s.N -le 0) { return '' }
    if ($For -and [int]$s.NExp -gt 0) {
        $sg = '+0.000;-0.000;0.000'
        $head = switch ([string]$s.Judge) {
            'ok'    { (T "Asymétrie conforme à l'attendu pour une écriture destinée au lecteur cible {0} (médiane attendue {1}, mesurée {2} ; relu par le lecteur {3}).") }
            'near'  { (T "Asymétrie proche de l'attendu pour une écriture destinée au lecteur cible {0} (médiane attendue {1}, mesurée {2} ; relu par le lecteur {3}).") }
            default { (T "Asymétrie éloignée de l'attendu pour une écriture destinée au lecteur cible {0} (médiane attendue {1}, mesurée {2} ; relu par le lecteur {3}).") }
        }
        return (($head -f "$($For.Target)", (Format-UiNum ([double]$s.ExpMed) $sg), (Format-UiNum ([double]$s.MeasMed) $sg), "$($For.Src)") + ' ' + ((T "L'écart à l'attendu compte pour {0} point(s) du score moyen, au lieu de {1} pour l'asymétrie mesurée, et ne change pas l'état des pistes. Attendue et mesurée sont des valeurs du lecteur {3} : pour le lecteur {2}, c'est leur écart qui compte, et sa lecture n'est pas mesurée.") -f "$($s.DevPoints)", "$($s.Points)", "$($For.Target)", "$($For.Src)"))
    }
    $med = Format-UiNum ([double]$s.Med) '0.000'
    if ($s.Kind -eq '+') { return ((T "Asymétrie positive sur {0} piste(s) sur {1} (médiane {2}) : les intervalles longs sont relus trop longs, comme après une écriture au-dessus du niveau de précompensation qui centre les intervalles pour ce lecteur. Elle compte pour {3} point(s) du score moyen et ne change pas l'état des pistes.") -f "$($s.Pos)", "$($s.N)", $med, "$($s.Points)") }
    if ($s.Kind -eq '-') { return ((T "Asymétrie négative sur {0} piste(s) sur {1} (médiane {2}) : les intervalles longs sont relus trop courts, comme après une écriture au-dessous du niveau de précompensation qui centre les intervalles pour ce lecteur. Elle compte pour {3} point(s) du score moyen et ne change pas l'état des pistes.") -f "$($s.Neg)", "$($s.N)", $med, "$($s.Points)") }
    if ($Always) { return ((T 'médiane {0}, sans signe commun ; {1} point(s) du score moyen') -f $med, "$($s.Points)") }
    return ''
}

function Get-AsymExpLine($s, $For, [switch]$Short, [switch]$Compact) {
    # 12.11 rc6 (R14) : ligne de la carte de l onglet Qualite pour le controle d une ecriture destinee au lecteur cible
    # $For.Target (pistes a asymetrie attendue, Get-AsymSummary) : jugement (Judge), medianes attendue et mesuree signees,
    # et, quand l asymetrie n est pas conforme, le sens de l ecart en clair et sa taille en ns (GapNs : mesuree sous
    # l attendue = disquette sous-compensee pour le lecteur cible, au-dessus = sur-compensee). Rien sur le score ou la
    # lecture du lecteur cible. -Short : sans le nom du lecteur cible (nom long, carte etroite). '' sans asymetrie attendue.
    # rc8 (rendu) : -Compact, ni le nom du lecteur cible ni « pour le lecteur cible » (forme de la carte suivie des zones
    # corrigees, Show-WriteCheckTable, 170)
    if ($null -eq $s -or -not $For -or [int]$s.N -le 0 -or [int]$s.NExp -le 0) { return '' }
    $sg = '+0.000;-0.000;0.000'
    # 12.13 : la carte donne l ecart (mesuree - attendue), ce qui vaut pour le lecteur cible ; attendue et mesuree, valeurs
    # du lecteur qui a relu, restent dans la phrase du resume (Get-AsymSummaryText) et dans le tableau
    $gp = Format-UiNum ([double]$s.GapMed) $sg
    $head = if ($Short -or $Compact) {
        switch ([string]$s.Judge) {
            'ok'    { (T "Asymétrie conforme à l'attendu (écart {0})") -f $gp }
            'near'  { (T "Asymétrie proche de l'attendu (écart {0})") -f $gp }
            default { (T "Asymétrie éloignée de l'attendu (écart {0})") -f $gp }
        }
    } else {
        switch ([string]$s.Judge) {
            'ok'    { (T "Lecteur cible {0} : asymétrie conforme à l'attendu (écart {1})") -f "$($For.Target)", $gp }
            'near'  { (T "Lecteur cible {0} : asymétrie proche de l'attendu (écart {1})") -f "$($For.Target)", $gp }
            default { (T "Lecteur cible {0} : asymétrie éloignée de l'attendu (écart {1})") -f "$($For.Target)", $gp }
        }
    }
    if ([string]$s.Judge -eq 'ok') { return $head }
    $g = [double]$s.GapNs
    $n = "$([math]::Max(1, [int][math]::Round([math]::Abs($g))))"
    $dir = if ($Short -and -not $Compact) {
        if ($g -lt 0) { (T "disquette sous-compensée pour le lecteur cible d'environ {0} ns") -f $n } else { (T "disquette sur-compensée pour le lecteur cible d'environ {0} ns") -f $n }
    } else {
        if ($g -lt 0) { (T "disquette sous-compensée d'environ {0} ns") -f $n } else { (T "disquette sur-compensée d'environ {0} ns") -f $n }
    }
    return ((T '{0} ; {1}') -f $head, $dir)
}

function Set-AlExpColumns([bool]$on) {
    # 12.11 rc6 (R14) : colonnes « Attendue » et « Ecart » du tableau de l onglet Qualite (asymetrie attendue et ecart
    # mesuree - attendue, signes), aux index 10 et 11, apres les dix premieres colonnes ; seulement pour le controle d une
    # ecriture destinee a un lecteur cible (Show-WriteCheckTable, 170) ; retirees pour une mesure et a la reinitialisation.
    # 12.11 finale (affichage) : affichees juste apres « Etat », avec « Asym. » (ordre d affichage seulement : index, cases
    # et export inchanges) : toutes les colonnes ne tiennent pas dans la largeur visible du tableau a la taille par defaut
    # (757 px ; « Etat » de 222 px et plus), ces trois-la restent visibles sans defilement ; retirees : ordre de toujours
    # 12.15 rc3 : inserees aux index 10 et 11, avant « Tous ns » et « 1/1000 ns » (530), qui restent les dernieres
    if ($on -and $lvAl.Columns.Count -eq 12) {
        [void]$lvAl.Columns.Insert(10, (T 'Attendue'), 80); [void]$lvAl.Columns.Insert(11, (T 'Écart'), 70)
        $lvAl.Columns[8].DisplayIndex = 2; $lvAl.Columns[10].DisplayIndex = 3; $lvAl.Columns[11].DisplayIndex = 4
    } elseif (-not $on -and $lvAl.Columns.Count -eq 14) {
        $lvAl.Columns.RemoveAt(11); $lvAl.Columns.RemoveAt(10)
        $lvAl.Columns[8].DisplayIndex = 8
    }
}

function Add-AlExpCells($it, $m) {
    # 12.11 rc6 (R14) : cases des colonnes de Set-AlExpColumns pour une ligne de New-AlignRow (format de l export) ;
    # « - » pour une piste illisible ou sans asymetrie attendue (12.14 rc2 : dont toute piste a asymetrie non mesuree,
    # Set-TrackAsymExpected ne pose rien sur elle)
    # 12.15 rc3 : inserees aux index 10 et 11, avant les cases « Tous ns » et « 1/1000 ns » de New-AlignRow
    $v = @('-', '-')
    if ($m -and -not $m.Bad -and $null -ne $m.AsymExp) { $v = @(('{0:+0.000;-0.000;0.000}' -f [double]$m.AsymExp), ('{0:+0.000;-0.000;0.000}' -f [double]$m.AsymGap)) }
    foreach ($i in 0, 1) { $it.SubItems.Insert((10 + $i), (New-Object System.Windows.Forms.ListViewItem+ListViewSubItem($it, [string]$v[$i]))) }
    return $it
}

function Get-AllDevCells($m, [bool]$blank, [string]$fmt = '{0:0}') {
    # 12.15 rc3 : textes des colonnes « Tous ns » (AllRms, au format $fmt) et « 1/1000 ns » (AllP999) d une piste : vides si
    # $blank (piste protegee ou sans signal : ses intervalles ne disent rien de l ecriture), pour une piste relue sans signal
    # au controle d une ecriture (NoSignal des metriques : ligne « CRITIQUE », sans -NoSig), illisible, a
    # zones de vitesse decalee (AllSkip, Set-RepZoneVerdicts, 170) ou sans mesure. Aucune couleur, aucun jugement
    if ($blank -or -not $m -or $m.Bad -or $m.NoSignal -or $m.AllSkip -or $null -eq $m.AllRms -or $null -eq $m.AllP999 -or [double]::IsNaN([double]$m.AllRms) -or [double]::IsNaN([double]$m.AllP999)) { return @('', '') }
    return @(($fmt -f [double]$m.AllRms), ('{0:0}' -f [double]$m.AllP999))
}

# Ligne du tableau de l onglet Qualite pour une piste ; $mark complete l etat (ex. « (reecrite x2) »)
function New-AlignRow([string]$lab, $m, [string]$mark, [string]$delta, [int]$deltaLvl, [switch]$Prot, [switch]$NoSig, [switch]$NoWr) {
    # 12.15 (etape 12r) : -NoWr (avec -NoSig), piste que l ecriture de la disquette reconnue n a pas ecrite
    # (Get-TargetWriteUnwritten, 172) : « NON ÉCRITE », illisible comprise, presentee et exportee comme une piste sans signal
    # 12.14 rc2 : -NoSig, piste sans signal d une mesure (Get-TrackMetrics, cle NoSignal ; Invoke-AlignAnalysis) : etat
    # « SANS SIGNAL » sur le fond des pistes non jugees, icone « ? » ; cases « Score » et « Asym. » « - », sans couleur
    # ni icone de niveau ; erreurs, trous, stabilite, jitter et cellule gardent leurs valeurs ; Tag.NoSig pour l export
    # 12.13 (version finale) : -Prot, piste protegee contre la copie d une image IPF (controle d une ecriture, Rep.IpfProt,
    # 170 ; mesure par le lecteur cible, Get-TargetWriteProt, 172) : « NON JUGÉE » sur le fond des pistes non jugees (AlColors[1]), icone « ? » (hq), illisible comprise
    # 12.14 rc2 : piste lisible a asymetrie non mesuree (Test-AsymNA) : case « Asym. » « - » (Format-AsymCell), sans
    # couleur de niveau (fond et texte par defaut de la liste, comme la case d une piste protegee) ; score, etat et
    # autres cases comme d habitude
    $healthNames = @{ 0=(T 'SAIN'); 1=(T 'À SURVEILLER'); 2=(T 'CRITIQUE') }
    $healthColor = @{ 0=$script:AlColors[0]; 1=$script:AlColors[2]; 2=$script:AlColors[3] }
    $it = New-Object System.Windows.Forms.ListViewItem($lab)
    $it.UseItemStyleForSubItems = $false
    if ($m.Bad) {
        $state = if ($NoWr) { (T 'NON ÉCRITE') } elseif ($Prot) { (T 'NON JUGÉE') } elseif ($m.Missing) { (T 'ABSENTE') } else { (T 'ILLISIBLE') }
        foreach ($v in @(($state + $mark),'-','-','-','-','-','-','-','-','','')) { [void]$it.SubItems.Add([string]$v) }
        $it.SubItems[1].BackColor = $script:AlColors[3]; $it.SubItems[1].ForeColor = [System.Drawing.Color]::White; $it.SubItems[1].Font = $bold
        if ($Prot -or $NoWr) { $it.SubItems[1].BackColor = $script:AlColors[1]; $it.SubItems[1].ForeColor = $script:AlFg[1] }
        $it.Tag = @{ State = $(if ($Prot -or $NoWr) { 'hq' } elseif ($m.Missing) { 'h2a' } else { 'h2' }); Score = ''; M = $m }   # 12.8 (lot 3b) : icones 16 px (DrawSubItem) ; 12.10 : M, metriques (export)
        return $it
    }
    $hl = [int]$m.Level
    $wk = if ($m.Weak -and -not $NoWr) { (T ' (zone instable)') } else { '' }
    # Zone instable non jugee (controle d une copie dont la source peut porter des zones faibles) : ni SAINE ni faible
    $nj = [bool]($Prot -or $NoSig -or ($m.Unjudged -and $hl -eq 0))
    $stTxt = if ($NoWr) { (T 'NON ÉCRITE') } elseif ($NoSig) { (T 'SANS SIGNAL') } elseif ($nj) { (T 'NON JUGÉE') } else { $healthNames[$hl] }
    foreach ($v in @(($stTxt + $wk + $mark), ('{0:N1}' -f $m.Ooc), ('{0:N1}' -f $m.Dr), [string]$m.Stab, ('{0:N0}' -f $m.J), $(if ($NoSig) { '-' } else { '{0:N0}' -f $m.Score }), $delta, $(if ($NoSig) { '-' } else { Format-AsymCell $m }), ('{0:N0}' -f $m.Cell))) { [void]$it.SubItems.Add($v) }   # 12.11 : case « Asym. » signee
    foreach ($v in (Get-AllDevCells $m ([bool]($Prot -or $NoSig)))) { [void]$it.SubItems.Add([string]$v) }   # 12.15 rc3 : « Tous ns », « 1/1000 ns »
    $it.SubItems[1].BackColor = $healthColor[$hl]; $it.SubItems[1].ForeColor = $script:AlFg[$(@{0=0;1=2;2=3}[$hl])]
    if ($nj) { $it.SubItems[1].BackColor = $script:AlColors[1]; $it.SubItems[1].ForeColor = $script:AlFg[1] }
    $it.SubItems[1].Font = $bold
    $lvErr = Get-AlLevel 'err' $m.Ooc;    $it.SubItems[2].BackColor = $script:AlColors[$lvErr];  $it.SubItems[2].ForeColor = $script:AlFg[$lvErr]
    $lvDr  = $(if ($m.Dr -le 0) { 0 } elseif ($m.Dr -le 1) { 2 } else { 3 }); $it.SubItems[3].BackColor = $script:AlColors[$lvDr]; $it.SubItems[3].ForeColor = $script:AlFg[$lvDr]
    $lvStb = Get-AlLevel 'stab' $m.Stab;  $it.SubItems[4].BackColor = $script:AlColors[$lvStb];  $it.SubItems[4].ForeColor = $script:AlFg[$lvStb]
    $lvJit = Get-AlLevel 'jitter' $m.J;   $it.SubItems[5].BackColor = $script:AlColors[$lvJit];  $it.SubItems[5].ForeColor = $script:AlFg[$lvJit]
    $lvSc  = Get-AlLevel 'score' $m.Score; if (-not $NoSig) { $it.SubItems[6].BackColor = $script:AlColors[$lvSc]; $it.SubItems[6].ForeColor = $script:AlFg[$lvSc] }
    if ($deltaLvl -ge 0) { $it.SubItems[7].BackColor = $script:AlColors[$deltaLvl]; $it.SubItems[7].ForeColor = $script:AlFg[$deltaLvl] }
    # 12.11 rc4 (R10) : piste a asymetrie attendue (Set-TrackAsymExpected) : la couleur juge l ecart a l attendu (AsymDev),
    # la case garde la valeur mesuree
    # 12.14 : piste protegee d un IPF (-Prot), non jugee : la case « Asym. » garde le fond et la couleur de texte par
    # defaut de la liste (ses intervalles voulus ne disent rien de l ecriture) ; les autres cases gardent leur niveau
    # 12.15 rc3 : de meme pour une piste ecrite avec la table par motif (AsymSkip)
    if (-not $Prot -and -not $NoSig -and -not $m.AsymSkip -and -not (Test-AsymNA $m)) { $lvAs  = Get-AlLevel 'asym' $(if ($null -ne $m.AsymDev) { $m.AsymDev } else { $m.Asym });  $it.SubItems[8].BackColor = $script:AlColors[$lvAs];   $it.SubItems[8].ForeColor = $script:AlFg[$lvAs] }
    # 12.8 (lot 3b, D15) : icone d etat (colonne Etat) et icone de score (colonne Score), 16 px, dessinees par DrawSubItem
    $it.Tag = @{ State = $(if ($nj) { 'hq' } else { "h$hl" }); Score = $(if ($NoSig) { '' } else { "q$lvSc" }); M = $m }   # 12.10 : M, metriques de la piste (export du tableau)
    if ($NoSig) { $it.Tag.NoSig = $true }
    if ($Prot) { $it.Tag.Prot = $true }                   # 12.15 rc3 : cases « Tous ns » et « 1/1000 ns » vides a l export aussi
    return $it
}

# 12.10 : export du tableau de l onglet Qualite (demande du 01/11/2026 : relever les resultats par piste sans capture
# d ecran). En-tete (libelle, valeur) d apres $script:QualView, puis les colonnes de l ecran et deux de plus : les ecarts
# signes des rapports moyens 3T/2T et 4T/2T a leurs valeurs nominales (1,5 et 2), dont « Asym. » est la somme des valeurs
# absolues ; le signe dit si les intervalles longs sont relus trop longs (+) ou trop courts (-). Valeurs relues dans
# Item.Tag.M (metriques de la piste gardees par New-AlignRow) et ecrites sans separateur de milliers, avec le separateur
# decimal de la langue du poste ; sans Tag.M, texte affiche tel quel
# 12.14 rc2 : piste lisible a asymetrie non mesuree (Test-AsymNA) : « - » dans « Asym. », « Ecart 3T » et « Ecart 4T »
# (et dans les colonnes de l asymetrie attendue, qu elle ne porte pas) ; les autres colonnes gardent leurs valeurs
# 12.14 rc2 : piste sans signal d une mesure (Tag.NoSig, New-AlignRow -NoSig) : « - » aussi dans « Score » ; ses
# metriques ne comptent pas dans la ligne « Asymetrie » de l en-tete, comme a l ecran
# 12.15 rc3 : deux colonnes en fin de ligne, apres toutes les autres (Get-AllDevCells) : ecart quadratique de tous les
# intervalles, a une decimale, et ecart depasse par 1 intervalle sur 1 000 ; champs vides comme les cases de l ecran
function Get-AlignTableExport {
    $v = $script:QualView
    $r = $v.Res
    $head = New-Object System.Collections.Generic.List[object]
    $head.Add(@((T 'Application'), "Greaseweazle Studio $($script:VersionLabel)"))
    $head.Add(@((T 'Export'), (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')))
    $at = if ($v.At) { ([datetime]$v.At).ToString('dd/MM/yyyy HH:mm:ss') } else { '' }
    $kind = switch ([string]$v.Kind) { 'measure' { (T 'Mesure de la disquette') } 'check' { (T 'Contrôle après écriture') } default { '' } }
    if ($v.State -eq 'stale') {
        $kind = (($kind + ' ' + (T '(périmé)')).Trim())
        $why = Get-QualStaleText ([string]$v.Reason) $at
        if ($why) { $kind += (T ' : ') + $why }
    }
    $head.Add(@((T 'Résultat'), $kind))
    $head.Add(@((T 'Heure du résultat'), $at))
    $ctx = if ($r -and $r.Ctx) { $r.Ctx } else { $null }
    $drive = if ($ctx -and $ctx.Drive) { [string]$ctx.Drive } else { [string]$cmbDrive.Text }
    $head.Add(@((T 'Lecteur'), $drive))
    if ($ctx) { $head.Add(@((T 'Têtes'), [string]$ctx.Heads)); $head.Add(@((T 'Tours'), [string]$ctx.Revs)) }
    if ($r -and $r.HealthText) { $head.Add(@((T 'État du support'), [string]$r.HealthText)) }
    if ($r -and $r.ScoreText) { $head.Add(@((T 'Score'), [string]$r.ScoreText)) }
    if ($script:AlignRefLabel) { $head.Add(@((T 'Référence'), [string]$script:AlignRefLabel)) }
    # 12.15 rc2 (C5.8 n 59) : gain de lecture de chaque tete (Get-ReadGainText, 172), celui qui convertit l asymetrie
    # relue en ns du decalage corrigible ; ligne absente sans lui (controle, mesure d avant)
    if ($r -and $r.GainText) { $head.Add(@((T 'Gain de lecture'), [string]$r.GainText)) }
    $cols = @((T 'Piste'), (T 'État'), (T 'Erreurs/tour'), (T 'Trous/tour'), (T 'Stabilité'), (T 'Jitter ns'), 'Score', (T 'vs réf'), 'Asym.', (T 'Écart 3T'), (T 'Écart 4T'), (T 'Cellule ns'))
    # 12.11 rc4 (R10) : tableau d un controle apres une ecriture pour un lecteur cible (une piste au moins porte une
    # asymetrie attendue, Set-TrackAsymExpected) : deux colonnes de plus, en fin de ligne pour ne deplacer aucune des
    # autres, l asymetrie attendue et l ecart mesuree - attendue, signes (AsymExp, AsymGap) ; « - » pour une piste sans
    # elles. La colonne « Score » porte alors le score de l ecran, qui compte cet ecart ; « Asym. » et les ecarts 3T et
    # 4T restent les valeurs mesurees. Sans asymetrie attendue : colonnes de toujours
    $exp = (@(@($lvAl.Items) | Where-Object { $_.Tag -is [hashtable] -and $_.Tag.ContainsKey('M') -and $_.Tag.M -and $null -ne $_.Tag.M.AsymExp }).Count -gt 0)
    if ($exp) { $cols += @((T 'Asym. attendue'), (T "Écart à l'attendu")) }
    $cols += @((T 'Écart tous intervalles ns'), (T 'Écart 1/1000 ns'))
    $rows = New-Object System.Collections.Generic.List[object]
    foreach ($it in @($lvAl.Items)) {
        $m = if ($it.Tag -is [hashtable] -and $it.Tag.ContainsKey('M')) { $it.Tag.M } else { $null }
        $sub = @(0..9 | ForEach-Object { if ($_ -lt $it.SubItems.Count) { [string]$it.SubItems[$_].Text } else { '' } })
        if ($m -and -not $m.Bad -and $it.Tag.ContainsKey('NoSig')) {
            $row = @($sub[0], $sub[1], ('{0:0.0}' -f [double]$m.Ooc), ('{0:0.0}' -f [double]$m.Dr), ('{0:0}' -f [double]$m.Stab), ('{0:0}' -f [double]$m.J),
                     '-', $sub[7], '-', '-', '-', ('{0:0}' -f [double]$m.Cell))
        } elseif ($m -and -not $m.Bad -and (Test-AsymNA $m)) {
            $row = @($sub[0], $sub[1], ('{0:0.0}' -f [double]$m.Ooc), ('{0:0.0}' -f [double]$m.Dr), ('{0:0}' -f [double]$m.Stab), ('{0:0}' -f [double]$m.J),
                     ('{0:0}' -f [double]$m.Score), $sub[7], '-', '-', '-', ('{0:0}' -f [double]$m.Cell))
        } elseif ($m -and -not $m.Bad) {
            $row = @($sub[0], $sub[1], ('{0:0.0}' -f [double]$m.Ooc), ('{0:0.0}' -f [double]$m.Dr), ('{0:0}' -f [double]$m.Stab), ('{0:0}' -f [double]$m.J),
                     ('{0:0}' -f [double]$m.Score), $sub[7], ('{0:0.000}' -f [double]$m.Asym), ('{0:+0.000;-0.000;0.000}' -f ([double]$m.R3 - 1.5)),
                     ('{0:+0.000;-0.000;0.000}' -f ([double]$m.R4 - 2.0)), ('{0:0}' -f [double]$m.Cell))
        } else {
            $row = @($sub[0], $sub[1], $sub[2], $sub[3], $sub[4], $sub[5], $sub[6], $sub[7], $sub[8], '-', '-', $sub[9])
        }
        if ($exp) {
            if ($m -and -not $m.Bad -and $null -ne $m.AsymExp) { $row += @(('{0:+0.000;-0.000;0.000}' -f [double]$m.AsymExp), ('{0:+0.000;-0.000;0.000}' -f [double]$m.AsymGap)) }
            else { $row += @('-', '-') }
        }
        $row += @(Get-AllDevCells $m ([bool]($m -and ($it.Tag.ContainsKey('NoSig') -or $it.Tag.ContainsKey('Prot')))) '{0:0.0}')
        $rows.Add($row)
    }
    # 12.11 : ligne « Asymetrie » toujours presente : resume de Get-AsymSummary sur les metriques des lignes (Tag.M), forme
    # courte sans signe commun, « - » sans piste lisible (la correction retiree n ecrivait cette ligne que si elle agissait)
    # 12.11 rc4 (R10) : lecteur cible et lecteur qui a relu, memorises avec le resultat du controle (Res.AsymFor) : phrase
    # du jugement de l ecart a l attendu, celle du journal et de l infobulle de la carte
    $asym = Get-AsymSummaryText (Get-AsymSummary @(@($lvAl.Items) | ForEach-Object { if ($_.Tag -is [hashtable] -and $_.Tag.ContainsKey('M') -and -not $_.Tag.ContainsKey('NoSig')) { $_.Tag.M } })) -Always -For $(if ($r -and $r.AsymFor) { $r.AsymFor } else { $null })
    $head.Add(@((T 'Asymétrie'), $(if ($asym) { $asym } else { '-' })))
    $head.Add(@((T 'Pistes'), [string]$rows.Count))
    # .ToArray() et non @() : sous PowerShell 7, @() sur une List[object] d elements tableaux echoue (liaison dynamique)
    return @{ Head = $head.ToArray(); Cols = $cols; Rows = $rows.ToArray() }
}

function Format-CsvField([string]$s, [string]$sep) {
    # Champ entre guillemets (guillemets doubles) s il contient le separateur, un guillemet ou un saut de ligne (RFC 4180)
    if ($s.IndexOf($sep) -ge 0 -or $s.IndexOf('"') -ge 0 -or $s.IndexOf("`n") -ge 0 -or $s.IndexOf("`r") -ge 0) { return '"' + $s.Replace('"', '""') + '"' }
    return $s
}

function ConvertTo-AlignTableText($x, [string]$sep) {
    # Une ligne par entree de l en-tete (libelle, valeur), puis la ligne des colonnes, puis une ligne par piste ; CRLF
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($h in $x.Head) { $lines.Add((@($h | ForEach-Object { Format-CsvField ([string]$_) $sep }) -join $sep)) }
    $lines.Add((@($x.Cols | ForEach-Object { Format-CsvField ([string]$_) $sep }) -join $sep))
    foreach ($r in $x.Rows) { $lines.Add((@($r | ForEach-Object { Format-CsvField ([string]$_) $sep }) -join $sep)) }
    return (($lines -join "`r`n") + "`r`n")
}

function Get-AlignTableSep([string]$path) {
    # Tabulation pour un fichier .txt ; sinon le separateur de liste de la langue du poste (« ; » en francais, « , » en
    # anglais), celui que le tableur du poste attend dans un .csv
    if ($path -and $path -match '\.txt$') { return "`t" }
    $s = [System.Globalization.CultureInfo]::CurrentCulture.TextInfo.ListSeparator
    if (-not $s) { $s = ';' }
    return $s
}

function Export-AlignTable([string]$path) {
    # Fichier UTF-8 avec BOM (accents lus par le tableur) ; rend le nombre de pistes ecrites, 0 sans tableau
    $x = Get-AlignTableExport
    if ($x.Rows.Count -eq 0) { Append-Log (T 'Qualité : aucun tableau à exporter (lancez une mesure ou un contrôle).'); return 0 }
    [System.IO.File]::WriteAllText($path, (ConvertTo-AlignTableText $x (Get-AlignTableSep $path)), (New-Object System.Text.UTF8Encoding($true)))
    Append-Log ((T "Qualité : tableau de {0} piste(s) exporté dans {1}.") -f "$($x.Rows.Count)", "$path")
    return $x.Rows.Count
}

function Copy-AlignTable {
    # Presse-papiers, champs separes par des tabulations : se colle tel quel dans un tableur ou un message
    $x = Get-AlignTableExport
    if ($x.Rows.Count -eq 0) { Append-Log (T 'Qualité : aucun tableau à copier (lancez une mesure ou un contrôle).'); return 0 }
    [System.Windows.Forms.Clipboard]::SetText((ConvertTo-AlignTableText $x "`t"))
    Append-Log ((T "Qualité : tableau de {0} piste(s) copié dans le presse-papiers.") -f "$($x.Rows.Count)")
    return $x.Rows.Count
}

function Set-UnstableBanner([string[]]$parts) {
    # Bandeau orange des zones instables (onglet Qualite) ; vide : efface un bandeau orange reste d une mesure precedente,
    # sauf pendant le guide d alignement qui utilise la meme ligne
    $parts = @($parts | Where-Object { $_ })
    if ($parts.Count -gt 0) {
        $lblAlReco.Text = ($parts -join '   |   '); $lblAlReco.ForeColor = 'DarkOrange'; $lblAlReco.Visible = $true
        $script:UnstableBannerText = $lblAlReco.Text
    } elseif ($script:UnstableBannerText -and $lblAlReco.Text -eq $script:UnstableBannerText) { $lblAlReco.Text = ''; $script:UnstableBannerText = $null }
    elseif (-not $chkAlGuide.Checked -and $lblAlReco.ForeColor -eq [System.Drawing.Color]::DarkOrange) { $lblAlReco.Text = '' }
}

function Get-UnstableClusters([string[]]$keys, [int]$minRun = 3) {
    # Suites d au moins $minRun cylindres consecutifs instables sur une meme face (« c58-c61 tete 1 ») : une rayure ou une
    # usure touche des pistes voisines, une protection a bits faibles tient en general sur une piste isolee
    $out = @()
    foreach ($h in 0, 1) {
        $cs = @($keys | Where-Object { $_ -match "^\d+\.$h$" } | ForEach-Object { [int](($_ -split '\.')[0]) } | Sort-Object -Unique)
        $i = 0
        while ($i -lt $cs.Count) {
            $j = $i
            while ($j + 1 -lt $cs.Count -and $cs[$j + 1] -eq $cs[$j] + 1) { $j++ }
            if ($j - $i + 1 -ge $minRun) { $out += ((T "c{0}-c{1} tête {2}") -f "$($cs[$i])", "$($cs[$j])", "$h") }
            $i = $j + 1
        }
    }
    return $out
}

function New-AlignLastInfo($last, [string]$drive) {
    # 12.11 rc3 (R7) : lecteur, tetes et heure d une mesure memorisee dans AlignLast (mesure de l onglet Qualite, controle
    # apres ecriture), pour l etiquette de « Fixer comme reference » : tetes des cles 'cyl.tete' du resultat (« 0+1 » pour
    # les deux, comme la liste « Tetes »), heure de la fin de la mesure
    $hs = @(@($last.Keys) | ForEach-Object { @(([string]$_) -split '\.')[-1] } | Sort-Object -Unique)
    return @{ Drive = $drive; Heads = ($hs -join '+'); At = (Get-Date) }
}

function Get-AlignRefLabel($info) {
    # 12.11 rc3 (R7) : etiquette de la reference, tiree de la mesure memorisee (New-AlignLastInfo) et non plus du lecteur
    # du bandeau, de la liste « Tetes » et de l heure du clic ; sans elle (defensif) : ces trois-la, comme avant
    if (-not $info) { $info = @{ Drive = [string]$cmbDrive.Text; Heads = [string]$cmbAlHead.Text; At = (Get-Date) } }
    return ((T "lecteur {0}, tête {1}, {2}") -f "$($info.Drive)", "$($info.Heads)", "$(Get-Date -Date $info.At -Format 'dd/MM HH:mm')")
}

function ConvertTo-AlignRefLabel([string]$label) {
    # 12.15 (etape 9) : etiquette de la reference relue de la configuration (Load-Config, 120), dans la langue de
    # l interface. Elle y est enregistree en texte, dans la langue du jour ou la reference a ete fixee (Get-AlignRefLabel) ;
    # reconnue dans l une ou l autre langue, elle est refaite avec les memes lecteur, tetes et date. Autre texte : inchange
    $k = "lecteur {0}, tête {1}, {2}"
    foreach ($m in @($k, [string]$script:I18n[$k])) {
        if (-not $m) { continue }
        $rx = '^' + [regex]::Escape($m).Replace('\{0}', '(.*)').Replace('\{1}', '([^,]*)').Replace('\{2}', '([^,]+)') + '$'
        $h = [regex]::Match($label, $rx)
        if ($h.Success) { return ((T $k) -f $h.Groups[1].Value, $h.Groups[2].Value, $h.Groups[3].Value) }
    }
    return $label
}

function Get-AlignDiskId($tracks, [string]$path, [string]$drive, $metrics = $null, $skip = $null) {
    # 12.15 rc2 (D2) : identite d une lecture : lecteur qui lit, liste triee des pistes lues (« c.h », jointes par « , ») et
    # empreinte d une piste ([ScpStats]::Fingerprint, 030 : 8 blocs de 64 intervalles du premier tour). Piste d empreinte :
    # la premiere dans l ordre des pistes de niveau 0, ni zone instable, ni illisible, ni sans signal, hors $skip (cles
    # « c.h », pistes protegees d un IPF), cellule de 1 700 a 2 300 ns ; 4 essais au plus ; gardee avec 6 blocs au moins
    # (meme seuil que l empreinte de la restauration, 300). $tracks : Read-ScpFile (numero gw -> tours) ; $metrics : cle
    # « c.h » -> Get-TrackMetrics (calculees ici sans elles). Aucune piste ne convient, ou flux illisible : Fp $null.
    # Rend @{ Drive ; Keys ; Tn ; Cell ; Fp }
    # 12.15 rc2 (etape 5, reste de l etape 4) : pendant l analyse d une mesure (lecture gardee de ce fichier ouverte,
    # Start-TargetWriteScpCache, 172), octets pris de cette lecture (Get-TargetWriteScpBytes) au lieu d une lecture du
    # fichier par essai ; sinon comme avant
    $dat = $null
    $wc = $script:TargetWriteScpCache
    if ($path -and $wc -and $wc.On -and [string]$wc.Path -ceq $path) { try { $dat = Get-TargetWriteScpBytes $path } catch { $dat = $null } }
    $tns = @(@($tracks.Keys) | ForEach-Object { [int]$_ } | Sort-Object)
    $id = @{ Drive = [string]$drive; Keys = (@($tns | ForEach-Object { "$([math]::Floor($_ / 2)).$($_ % 2)" }) -join ','); Tn = -1; Cell = 0.0; Fp = $null }
    $tries = 0
    foreach ($tn in $tns) {
        if ($tries -ge 4) { break }
        $key = "$([math]::Floor($tn / 2)).$($tn % 2)"
        if ($skip -and $skip.ContainsKey($key)) { continue }
        $m = $null
        if ($metrics -and $metrics.ContainsKey($key)) { $m = $metrics[$key] } else { try { $m = Get-TrackMetrics $tracks[$tn] } catch { $m = $null } }
        if (-not $m -or $m.Bad -or $m.NoSignal -or $m.Weak -or [int]$m.Level -ne 0) { continue }
        $cell = 0.0; try { $cell = [double]@($tracks[$tn])[0].Cell } catch { $cell = 0.0 }
        if (-not ($cell -ge 1700 -and $cell -le 2300)) { continue }
        $tries++
        try {
            $fl = Read-ScpTrackFlux $path $tn $dat
            if (-not $fl -or $fl.Count -eq 0) { continue }
            $fp = [string[]]@([ScpStats]::Fingerprint([int[]]$fl[0], $cell, 8))
            if ($fp.Count -ge 6) { $id.Tn = [int]$tn; $id.Cell = $cell; $id.Fp = $fp; break }
        } catch { continue }
    }
    return $id
}

function Test-AlignSameDisk($prev, $cur, [string]$path, [switch]$DriveOnly, $metrics = $null) {
    # 12.15 rc2 (D2) : deux lectures de la meme disquette, par le meme lecteur, sur les memes pistes (Get-AlignDiskId) ?
    # Meme lecteur et memes pistes ; puis, quand la premiere lecture a une empreinte : au moins les trois quarts de ses blocs
    # retrouves dans les tours de la meme piste de la lecture $path ([ScpStats]::Match, 030 ; regle de la sonde de la
    # restauration, 300). Sans empreinte de la premiere lecture, ou flux illisible : lecteur et pistes seulement (on ne
    # peut pas distinguer deux disquettes : comparaison comme avant la 12.15). -DriveOnly (reglage du lecteur, mesure
    # continue) : une disquette mal relue pendant le reglage n est pas une autre disquette. Etape 12q : autre disquette
    # seulement si la piste de l empreinte est lue saine ($metrics, cle « c.h » -> Get-TrackMetrics), si ses en-tetes de
    # secteurs (AmigaDOS ou IBM, Get-AlignTrackId, 196) donnent le cylindre et la tete demandes, donc pas une piste voisine
    # sous une tete decalee, et si l empreinte n y est pas ; sinon (en-tetes absents, sans $metrics) : lecteur et pistes seulement
    # Etape 12r : avec $metrics (tous les modes), ou lecture sans empreinte ($cur.Fp vide : disquette devenue illisible, ou haute
    # densite, dont aucune piste n est saine pour cette mesure) : meme condition sur la piste de l empreinte ; mal lue, elle ne
    # prouve pas une autre disquette, meme si d autres pistes sont saines. Lue saine : comparee
    if (-not $prev -or -not $cur) { return $false }
    if ([string]$prev.Drive -cne [string]$cur.Drive -or [string]$prev.Keys -cne [string]$cur.Keys) { return $false }
    $fp = [string[]]@($prev.Fp | Where-Object { $_ })
    if ($fp.Count -eq 0) { return $true }
    $c = [int][math]::Floor([int]$prev.Tn / 2); $h = [int]$prev.Tn % 2
    if ($DriveOnly -or $metrics -or @($cur.Fp | Where-Object { $_ }).Count -eq 0) {
        $m = $null; if ($metrics) { $m = $metrics["$c.$h"] }
        if (-not $m -or $m.Bad -or $m.NoSignal -or $m.Weak -or [int]$m.Level -ne 0) { return $true }
    }
    $hit = 0
    try {
        $fl = Read-ScpTrackFlux $path ([int]$prev.Tn)
        if (-not $fl -or $fl.Count -eq 0) { return $true }
        $hit = [int][ScpStats]::Match($fl, [double]$prev.Cell, $fp)
        if ($DriveOnly -and $hit * 4 -lt $fp.Count * 3) {
            $id = Get-AlignTrackId ([ScpStats]::SectorIds([int[]]$fl[0], 0)) $c $h
            if ($null -eq $id.Offset -or [int]$id.Offset -ne 0 -or [int]$id.Head -ne $h) { return $true }
        }
    } catch { return $true }
    return ($hit * 4 -ge $fp.Count * 3)
}

function Set-AlignSeries($cur, [string]$path, [switch]$DriveOnly, $metrics = $null) {
    # 12.15 rc2 (D2) : serie de mesures comparables (tendance et meilleure moyenne de l onglet Qualite). Premiere mesure
    # depuis l ouverture ou « Reinitialiser » : la serie commence ($script:AlignDisk) ; meme disquette, memes pistes et
    # meme lecteur que la premiere mesure de la serie (Test-AlignSameDisk) : la serie continue ; sinon mesure precedente
    # et meilleure moyenne oubliees, ligne de journal, nouvelle serie. Rend $true quand la mesure n est comparee a rien
    # 12.15 (etape 12p) : serie ouverte par une mesure sans empreinte (disquette mal lue) : elle prend celle de la premiere
    # mesure qui en a une, sinon aucune autre disquette n y serait plus reconnue. Etape 12q : nouvelle serie : scores du guide
    # (AlPosScores) oublies aussi, ils venaient de l autre disquette
    if ($null -eq $script:AlignDisk) { $script:AlignDisk = $cur; return $false }
    if (Test-AlignSameDisk $script:AlignDisk $cur $path -DriveOnly:$DriveOnly -metrics $metrics) {
        if (@($script:AlignDisk.Fp | Where-Object { $_ }).Count -eq 0 -and @($cur.Fp | Where-Object { $_ }).Count -gt 0) { $script:AlignDisk = $cur }
        return $false
    }
    Append-Log (T 'Mesure : disquette, pistes ou lecteur différents de la mesure précédente ; tendance et meilleure moyenne repartent de cette mesure.')
    $script:AlignPrev = $null; $script:AlignBest = @{}; $script:AlPosScores = @{}; $script:AlignDisk = $cur
    return $true
}

function Get-AlignRereadKeys($amk, $prot = $null) {
    # 12.15 rc2 (D5) : pistes en erreur d une mesure (cles « c.h », dans l ordre des pistes) : illisibles ou de niveau 2
    # (Get-TrackMetrics), comme le verdict de Invoke-AlignAnalysis ; jamais une piste sans signal ni une piste protegee
    # d un IPF ($prot : cle -> vrai), que la mesure ne juge pas
    $out = @()
    foreach ($k in (Sort-TrackKeys @($amk.Keys))) {   # tableau protege par la virgule : pas de @() autour de l appel
        $m = $amk[$k]
        if (-not $m) { continue }
        if ($prot -and $prot.ContainsKey([string]$k)) { continue }
        if ($m.NoSignal -and -not $m.Bad) { continue }
        if ($m.Bad -or [int]$m.Level -ge 2) { $out += [string]$k }
    }
    return ,@($out)
}

function Get-AlignRereadCmds($keys, [string[]]$measureArgs, [string]$dir) {
    # 12.15 rc2 (D5) : commandes gw read de la relecture des pistes $keys (« c.h »), groupees par Get-EraseTSpecs (150 : une
    # commande par groupe de tetes, aucune piste en trop) ; lecteur, port et nombre de tours repris de la commande de la
    # mesure ($measureArgs : $script:AlignArgs, Start-AlignCycle) ; un fichier par commande dans $dir.
    # Rend @{ Cmds = tableau de string[] ; Files = string[] }
    $keep = @(@($measureArgs) | Where-Object { "$_" -match '^--(drive|device|revs)=' })
    $cmds = @(); $files = @(); $i = 0
    foreach ($ts in (Get-EraseTSpecs $keys)) {   # tableau protege par la virgule : pas de @() autour de l appel
        $i++
        $f = Join-Path $dir ('align-relecture-{0}.scp' -f $i)
        $files += $f
        $cmds += , ([string[]](@('read') + $keep + @("--tracks=$ts", "`"$f`"")))
    }
    return @{ Cmds = $cmds; Files = [string[]]$files }
}

function Start-AlignReread($amk, $prot = $null) {
    # 12.15 rc2 (D5) : premiere analyse d une mesure unique de l onglet Qualite (Invoke-AlignAnalysis) : pistes en erreur
    # (Get-AlignRereadKeys) relues une fois avant le verdict. Rend $true quand la relecture est lancee : la chaine relit
    # ces pistes (Invoke-AlignRereadStep, une commande gw read par groupe de tetes), puis rappelle Invoke-AlignAnalysis,
    # qui la complete (Complete-AlignReread). Rend $false, sans rien lancer : fonction coupee (AlignRereadMax 0 ou
    # absent), mesure continue, guide de reglage, aucune piste en erreur, ou plus de AlignRereadMax pistes (une ligne au
    # journal). Jamais appelee par une ecriture, un controle apres ecriture ou une restauration (170, 300 : autres analyses)
    if ([int]$script:AlignRereadMax -le 0 -or $script:AlignLoop -or ($chkAlGuide -and $chkAlGuide.Checked)) { return $false }
    $keys = Get-AlignRereadKeys $amk $prot; $keys = @($keys)   # tableau protege par la virgule : pas de @() autour de l appel
    if ($keys.Count -eq 0) { return $false }
    if ($keys.Count -gt [int]$script:AlignRereadMax) {
        Append-Log ((T 'Mesure : {0} pistes en erreur, plus que les {1} relues au plus : pas de nouvelle lecture.') -f "$($keys.Count)", "$([int]$script:AlignRereadMax)")
        return $false
    }
    $plan = Get-AlignRereadCmds $keys ([string[]]@($script:AlignArgs)) ([string]$script:TempDir)
    foreach ($f in @($plan.Files)) { try { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force } } catch { } }
    $script:AlignReread = @{ Keys = $keys; Cmds = @($plan.Cmds); Files = @($plan.Files); Step = 0; Fault = ''; Stopped = $false }
    Append-Log ((T 'Mesure : {0} piste(s) en erreur ({1}) ; nouvelle lecture de ces pistes seulement avant le verdict (quelques secondes).') -f "$($keys.Count)", "$(Format-TrackList $keys)")
    $script:Chain.Clear()
    foreach ($c in @($plan.Cmds)) { $script:Chain.Enqueue({ Invoke-AlignRereadStep }) }
    $script:Chain.Enqueue({ Invoke-AlignAnalysis })
    Invoke-NextChainStep
    return $true
}

function Invoke-AlignRereadStep {
    # 12.15 rc2 (D5) : etape de la chaine de la relecture : bilan de la commande gw precedente (code retour, $script:GwLastCode,
    # 600), puis commande suivante, lancee par Start-Gw -Soft (un code retour non nul n arrete pas la chaine : l analyse,
    # derniere etape, garde alors le verdict de la premiere lecture). Apres un echec, les commandes restantes sont sautees.
    # gw non lance : analyse aussitot, avec la cause
    $rr = $script:AlignReread
    if (-not $rr) { Invoke-NextChainStep; return }
    if ([int]$rr.Step -gt 0 -and -not $rr.Fault -and [int]$script:GwLastCode -ne 0) { $rr.Fault = (T 'gw a retourné le code {0}') -f "$([int]$script:GwLastCode)" }
    if ($rr.Fault) { Invoke-NextChainStep; return }
    $cmd = [string[]]@($rr.Cmds[[int]$rr.Step]); $rr.Step = 1 + [int]$rr.Step
    Start-Gw $cmd -Soft
    if (-not $script:GwProc) {
        $rr.Fault = (T 'gw n''a pas pu être lancé')
        $script:Chain.Clear()
        Invoke-AlignAnalysis
        return
    }
    # Barre d etat : Start-Gw -Soft annonce « Prechauffage » ; nom de l etape a sa place, repris par Stop-Progress
    $script:ProgOp = (T 'Nouvelle lecture des pistes en erreur')
    if ($stOp) { $stOp.Text = ((T '{0} en cours...') -f "$($script:ProgOp)") }
}

function Complete-AlignReread($rr, $amk) {
    # 12.15 rc2 (D5) : fin de la relecture des pistes en erreur ($rr : etat de Start-AlignReread), appelee par
    # Invoke-AlignAnalysis avec les metriques de la premiere lecture ($amk, cle « c.h » ; modifiees ici). Piste en erreur
    # aux deux lectures, ou absente de la relecture : inchangee. Piste sans erreur a la seconde lecture : niveau 1
    # (« A SURVEILLER », jamais saine) et cle Reread ; ses metriques restent celles de la premiere lecture, sauf une piste
    # illisible a la premiere, qui prend celles de la seconde (niveau 1 au moins). Seules les pistes relues pour cela
    # comptent : toute autre piste des fichiers est ignoree. Arret, echec de gw ou fichier illisible : rien ne change
    # (verdict de la premiere lecture), une ligne au journal. Rend @{ Still ; Cleared ; Fault }
    $out = @{ Still = @(); Cleared = @(); Fault = '' }
    if (-not $rr) { return $out }
    if ($rr.Stopped) {
        $out.Fault = 'stop'
        Append-Log (T 'Mesure : nouvelle lecture des pistes en erreur interrompue ; verdict de la première lecture.')
        return $out
    }
    $why = [string]$rr.Fault
    if (-not $why -and [int]$rr.Step -gt 0 -and [int]$script:GwLastCode -ne 0) { $why = (T 'gw a retourné le code {0}') -f "$([int]$script:GwLastCode)" }
    $want = @{}; foreach ($k in @($rr.Keys)) { $want[[string]$k] = $true }
    $m2 = @{}
    if (-not $why) {
        foreach ($f in @($rr.Files)) {
            $t = $null
            try { $t = Read-ScpFile $f -IdxJoin } catch { $why = "$($_.Exception.Message)"; break }
            foreach ($tn in @($t.Keys)) {
                $k = "$([math]::Floor([int]$tn / 2)).$([int]$tn % 2)"
                if ($want.ContainsKey($k)) { $m2[$k] = Get-TrackMetrics $t[$tn] }
            }
        }
    }
    if ($why) {
        $out.Fault = $why
        Append-Log ((T 'Mesure : nouvelle lecture des pistes en erreur impossible ({0}) ; verdict de la première lecture.') -f "$why")
        return $out
    }
    foreach ($k in @($rr.Keys)) {
        $k = [string]$k; $b = $m2[$k]
        if ($b -and -not $b.Bad -and -not $b.NoSignal -and [int]$b.Level -lt 2) {
            $a = $amk[$k]
            if (-not $a -or $a.Bad) { $a = $b; $amk[$k] = $b; if ([int]$a.Level -lt 1) { $a.Level = 1 } } else { $a.Level = 1 }
            $a.Reread = $true
            $out.Cleared += $k
        } else { $out.Still += $k }
    }
    $sl = if ($out.Still.Count -gt 0) { Format-TrackList $out.Still } else { (T 'aucune') }
    $cl = if ($out.Cleared.Count -gt 0) { Format-TrackList $out.Cleared } else { (T 'aucune') }
    Append-Log ((T 'Mesure : nouvelle lecture : {0} piste(s) toujours en erreur ({1}) ; {2} piste(s) sans erreur cette fois ({3}), classée(s) « à surveiller ».') -f "$($out.Still.Count)", $sl, "$($out.Cleared.Count)", $cl)
    return $out
}

function Stop-AlignReread {
    # 12.15 rc2 (D5) : « Arreter » pendant la relecture des pistes en erreur (bouton du bas, 540, apres l arret de gw et de
    # la chaine) : analyse de la premiere lecture, verdict de la premiere lecture et une ligne au journal
    if (-not $script:AlignReread) { return }
    $script:AlignReread.Stopped = $true
    Invoke-AlignAnalysis
}

function Invoke-AlignAnalysis {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'analyse de la mesure de qualité') }
    # 12.8 (lot 3a) : analyse impossible : resultat affiche declare perime (ou carte vide avec la raison). 12.16 : relecture des
    # pistes en erreur oubliee aussi (AlignReread) : laissee posee, une autre lecture passait pour elle
    if (-not $script:AlignTmp -or -not (Test-Path -LiteralPath $script:AlignTmp)) {
        Append-Log (T 'Mesure : fichier SCP absent, analyse impossible.'); $script:AlignReread = $null; $script:AlignLoop = $false; Set-QualityStale 'noscp'; return
    }
    $swAl = [System.Diagnostics.Stopwatch]::StartNew()   # 12.12 (vitesse) : duree au journal, case « Chrono » (Add-UiTiming, 110)
    # 12.14 : trou du raccord d ecriture d un duplicateur pres de l index non compte (-IdxJoin, Get-ScpIdxJoinDrop)
    try { $tracks = Read-ScpFile $script:AlignTmp -IdxJoin } catch { Append-Log ((T "Mesure : {0}") -f "$($_.Exception.Message)"); $script:AlignReread = $null; $script:AlignLoop = $false; Set-QualityStale 'noscp'; return }
    if ($chkTime -and $chkTime.Checked) { Add-UiTiming (T 'analyse du flux de la mesure') $swAl.Elapsed.TotalMilliseconds }

    $last = @{}; $watch = @(); $crit = @(); $weakL = @(); $critK = @(); $nBad = 0
    $naL = @()                                            # 12.14 rc2 : pistes lisibles a asymetrie non mesuree (journal)
    $nsL = @()                                            # 12.14 rc2 : pistes sans signal (cle NoSignal), non jugees
    $nwL = @()                                            # 12.15 (etape 12r) : pistes non ecrites (disquette reconnue), non jugees
    $res = @{ Kind = 'measure'; Score = $null; Lvl = 3; Count = 0; Bad = 0; Health = 0; NTracks = 0; WatchKeys = @(); CritKeys = @(); Avg = $null; Worst = ''; WorstWeak = $false; NAt = $null
              HealthText = ''; ScoreText = ''; Prev = $null; Best = $null; RefAvg = $null; AsymText = ''; OffsetText = ''; GainText = '' }
    # 12.12 rc12 (demande de l utilisateur du 30/11/2026) : metriques de toutes les pistes d abord ($amk, cle
    # 'cylindre.tete' : aussi pour le recalage, 172), d ou la famille de la disquette ; mesure jugee pour le lecteur cible
    # du lecteur qui mesure (case « Juger pour le lecteur cible », hors mode reglage du lecteur : Get-TargetMeasurePlan,
    # 172), asymetrie attendue posee sur les pistes (Set-TargetMeasureExpected) ; sans elle, mesure de toujours
    $drvM = if ($script:QualView.Drive) { [string]$script:QualView.Drive } else { [string]$cmbDrive.Text }
    $amk = @{}
    foreach ($tn in @($tracks.Keys)) { $amk["$([math]::Floor($tn / 2)).$($tn % 2)"] = Get-TrackMetrics $tracks[$tn] }
    # 12.13 (version finale) : pistes protegees contre la copie de l image IPF de la derniere ecriture pour ce lecteur
    # (Get-TargetWriteProt, 172) : ni etat du support, ni zone instable, ni pire piste ; etat « NON JUGÉE »
    # (New-AlignRow -Prot) ; le score moyen les garde, comme le controle d une ecriture (Show-WriteCheckTable, 170)
    # 12.15 rc2 (D8-l) : SCP de la mesure : memoire de la disquette reconnue par son empreinte (Get-TargetWriteMemoryFor)
    # Etape 4 (reste de l etape 2) : ce fichier lu une fois au plus pour toute l analyse (Start-TargetWriteScpCache, 172 :
    # pistes protegees, pistes a precompensation adaptee, avis du lecteur cible, decalage corrigible, recalage), oublie a
    # sa fin (Stop-TargetWriteScpCache). 12.15 rc2 (etape 5, reste de l etape 4) : oublie aussi sur une erreur ou un
    # retour anticipe (try/finally, corps non reindente)
    Start-TargetWriteScpCache ([string]$script:AlignTmp)
    try {
    $ipfM = $null; try { $ipfM = Get-TargetWriteProt $drvM $amk ([string]$script:AlignTmp) } catch { $ipfM = $null }
    # 12.15 (etape 12r) : disquette reconnue, ecriture a la liste de pistes connue : pistes que cette ecriture n a pas ecrites
    # (Get-TargetWriteUnwritten, 172 ; $nwK : cle -> vrai, vide sinon) : ni relues, ni etat du support, ni garde des pistes
    # sans signal, ni score ; etat « NON ÉCRITE » (New-AlignRow -NoWr), une ligne au journal
    $nwM = $null; try { $nwM = Get-TargetWriteUnwritten $drvM $amk ([string]$script:AlignTmp) } catch { $nwM = $null }
    $nwK = @{}; if ($nwM) { $nwK = $nwM.Keys }
    $rrSkip = $(if ($ipfM) { $ipfM.Prot } else { $null })
    if ($nwK.Count -gt 0) { $rrSkip = @{}; foreach ($q in @(@($nwK.Keys) + $(if ($ipfM) { @($ipfM.Prot.Keys) } else { @() }))) { $rrSkip[[string]$q] = $true } }
    # 12.15 rc2 (D5) : mesure unique : pistes en erreur relues une fois avant le verdict. Premiere analyse : relecture
    # lancee, analyse reportee (Start-AlignReread) ; seconde : relecture completee sur $amk (Complete-AlignReread), avant
    # tout jugement (etat, pire piste, lecteur cible, recalage)
    $rrOut = $null
    if ($script:AlignReread) { $rrRun = $script:AlignReread; $script:AlignReread = $null; $rrOut = Complete-AlignReread $rrRun $amk }
    elseif (Start-AlignReread $amk $rrSkip) { return }   # cache oublie par le finally
    $protL = @()
    $tj = $null
    if ($chkAlTarget -and $chkAlTarget.Checked -and -not ($chkAlGuide -and $chkAlGuide.Checked)) { $tj = Get-TargetMeasurePlan $drvM $amk }
    # 12.14 rc2 : piste sans signal (cle NoSignal de Get-TrackMetrics : jamais formatee, effacee ou abimee), hors piste
    # protegee d un IPF qui garde son traitement : non jugee (plus bas) ; elle ne recoit pas d asymetrie attendue et ne
    # pese pas sur la tendance de sa tete ($amkJ : les pistes sans elles). 12.14 : la famille de la disquette (cellule
    # mediane, Get-TargetReadFamily, 172, par Get-TargetMeasurePlan et Get-TargetWriteProt) se lit sur $amk sans les
    # pistes sans signal (Get-TargetReadFamily les ecarte : leur cellule est celle du bruit)
    $amkJ = @{}
    foreach ($k in @($amk.Keys)) { $mj = $amk[$k]; if (-not $nwK.ContainsKey([string]$k) -and -not ($mj -and -not $mj.Bad -and $mj.NoSignal -and -not ($ipfM -and $ipfM.Prot.ContainsKey([string]$k)))) { $amkJ[$k] = $mj } }
    $nExp = if ($tj -and $tj.On) { [int](Set-TargetMeasureExpected $tj $amkJ) } else { 0 }
    # 12.8 (lot 3b) : icone d etat de 16 px devant le texte ; 12.13 (version finale) : plus large avec une piste protegee
    # d un IPF (« NON JUGÉE (zone instable), protégée (IPF) »), comme Show-WriteCheckTable (170)
    $lvAl.Columns[1].Width = $(if ($ipfM) { 302 } else { 222 })
    # 12.15 rc2 (D5) : piste sans erreur a la seconde lecture : etat suivi de sa raison, colonne a la largeur du texte
    if ($rrOut -and @($rrOut.Cleared).Count -gt 0) {
        try { $wRr = [System.Windows.Forms.TextRenderer]::MeasureText(((T 'À SURVEILLER') + (T ', erreurs à la première lecture seulement')), $bold).Width + 44; if ($wRr -gt $lvAl.Columns[1].Width) { $lvAl.Columns[1].Width = $wRr } } catch { }
    }
    Set-AlExpColumns ($nExp -gt 0)                        # 12.11 rc6 (R14) : colonnes « Attendue » et « Ecart » d un jugement pour le lecteur cible seulement
    $lvAl.BeginUpdate()
    try {
        $lvAl.Items.Clear()
        $total = 0.0; $count = 0; $zo = 0; $zt = 0; $zf = 0; $fb = @(); $so = 0; $sot = 0; $sov = @(); $soL = @()   # 12.10 (S13) : so / sot / sov ; 12.15 rc2 : soL
        $fbN = @(); $fbM = 0.0   # 12.15 rc2 (C4b) : pistes en repli dont la stabilite n est pas comptee (StabJ < Stab), plus grand ecart
        $jn = 0; $jt = @(); $jm = 0; $jf = 0                 # 12.14 : trous du raccord ecartes, pistes, plus long, plus lointain
        $scItems = @()                                # 12.12 : scores des pistes lisibles, verdict sur la pire (Get-ScoreVerdict)
        $ams = New-Object System.Collections.Generic.List[object]     # 12.11 : metriques des pistes, pour le resume de l asymetrie
        foreach ($tn in ($tracks.Keys | Sort-Object)) {
            $st = $tracks[$tn]; $cyl = [math]::Floor($tn / 2); $hd = $tn % 2; $key = "$cyl.$hd"
            $lab = "$cyl.$hd"
            $m = $amk[$key]                               # 12.12 rc12 : metriques de la premiere passe sur les pistes
            $pr = [bool]($ipfM -and $ipfM.Prot.ContainsKey($key))
            # 12.15 (etape 12r) : piste non ecrite : meme traitement que la piste sans signal, illisible comprise
            if ($nwK.ContainsKey($key)) {
                $row = New-AlignRow $lab $m '' '-' -1 -NoSig -NoWr; if ($nExp -gt 0) { $row = Add-AlExpCells $row $m }; [void]$lvAl.Items.Add($row)
                $last[$key] = @{ Score = 9999; Jitter = 0; Asym = 0; Err = 0; Stab = 0; Cell = 0 }
                $nwL += $lab; continue
            }
            # 12.14 rc2 : piste sans signal : ligne « SANS SIGNAL » (New-AlignRow -NoSig), hors de tout verdict : ni
            # etat du support, ni zone instable, ni pire piste, ni score moyen, ni resume de l asymetrie, ni comptes du
            # raccord ; reference et « vs ref » : comme une piste illisible (score 9999, ecarte)
            if ($m.NoSignal -and -not $m.Bad -and -not $pr) {
                $row = New-AlignRow $lab $m '' '-' -1 -NoSig; if ($nExp -gt 0) { $row = Add-AlExpCells $row $m }; [void]$lvAl.Items.Add($row)
                $last[$key] = @{ Score = 9999; Jitter = 0; Asym = 0; Err = 0; Stab = 0; Cell = 0 }
                $nsL += $lab; continue
            }
            $ams.Add($m)
            if ($m.ZoneOoc -gt 0) { $zo += $m.ZoneOoc; $zt++; if ($m.ZoneFarNs -gt $zf) { $zf = $m.ZoneFarNs } }
            if ($m.JoinDrop -gt 0) { $jn += [int]$m.JoinDrop; $jt += $lab; if ($m.JoinMaxNs -gt $jm) { $jm = [int]$m.JoinMaxNs }; if ($m.JoinFarNs -gt $jf) { $jf = [int]$m.JoinFarNs } }
            if ($m.StructOoc -gt 0) { $so += $m.StructOoc; $sot++; $soL += $lab }   # 12.15 rc2 (D8-f) : pistes nommees au journal
            if ($m.StructOver -gt 0) { $sov += $lab }
            if ($m.StabFallback) {
                if ($null -ne $m.StabJ -and [double]$m.StabJ -lt [double]$m.Stab) { $fbN += $lab; if ([double]$m.Stab -gt $fbM) { $fbM = [double]$m.Stab } } else { $fb += $lab }
            }
            $mk = ''
            if ($pr) { $protL += $lab; $mk = (T ', protégée (IPF)') }
            if ($m.Reread) { $mk = (T ', erreurs à la première lecture seulement') }   # 12.15 rc2 (D5) : Complete-AlignReread
            if ($m.Bad) {
                $row = New-AlignRow $lab $m $mk '-' -1 -Prot:$pr; if ($nExp -gt 0) { $row = Add-AlExpCells $row $m }; [void]$lvAl.Items.Add($row)
                $last[$key] = @{ Score = 9999; Jitter = 0; Asym = 0; Err = 0; Stab = 0; Cell = 0 }
                if ($pr) { continue }
                $crit += ((T "{0} (illisible)") -f "$lab"); $critK += $lab; $nBad++; continue
            }
            # Zone instable : la piste ne se relit pas pareil d un tour a l autre, elle n est pas propre (protection ou
            # defaut du support, l application ne peut pas trancher sur une disquette inconnue) : au moins A SURVEILLER
            if ($m.Weak -and $m.Level -lt 1) { $m.Level = 1 }
            if (Test-AsymNA $m) { $naL += $lab }
            $sc = $m.Score
            # 12.10 (lot 1, D8) : meilleur score par piste retire avec le graphique, seul a le lire ; meilleur global garde
            $last[$key] = @{ Score = $sc; Jitter = $m.J; Asym = $m.Asym; Err = $m.Ooc; Stab = $m.Stab; Cell = $m.Cell }
            $hl = $m.Level
            if (-not $pr) {
                if ($m.Weak) { $weakL += $lab }
                if ($hl -eq 1) { $watch += $lab } elseif ($hl -eq 2) { $crit += ((T "{0} ({1} err/tour)") -f "$lab", "$([math]::Round($m.Ooc,0))"); $critK += $lab }
            }

            $delta = '-'; $deltaLvl = -1
            # 12.14 : reference a 9999 (piste illisible ou sans signal quand elle a ete fixee) : pas d ecart (« - »), comme
            # la reference moyenne, qui l ecarte deja
            if ($script:AlignRef -and $script:AlignRef.ContainsKey($key) -and $script:AlignRef[$key].Score -gt 0 -and $script:AlignRef[$key].Score -lt 9999) {
                $pct = ($sc - $script:AlignRef[$key].Score) / $script:AlignRef[$key].Score * 100
                $delta = ('{0:+0;-0;0} %' -f $pct); $deltaLvl = Get-AlLevel 'delta' $pct
            }
            $row = New-AlignRow $lab $m $mk $delta $deltaLvl -Prot:$pr; if ($nExp -gt 0) { $row = Add-AlExpCells $row $m }; [void]$lvAl.Items.Add($row)
            $total += $sc; $count++
            if (-not $pr) { $scItems += @{ Key = $lab; Score = $sc; Weak = [bool]$m.Weak } }
        }
        $script:AlignLast = $last
        $script:AlignLastInfo = New-AlignLastInfo $last $(if ($script:QualView.Drive) { [string]$script:QualView.Drive } else { [string]$cmbDrive.Text })   # 12.11 rc3 (R7) : lecteur au lancement de la mesure (Start-AlignCycle)
        # 12.11 : resume de l asymetrie (Get-AsymSummary : signe commun, part du score moyen) pour l infobulle de la carte et
        # le journal (apres le score moyen) ; l en-tete de l export le recalcule sur les lignes du tableau, meme fonction
        # 12.12 rc12 : mesure jugee pour le lecteur cible : phrase du jugement de l ecart a l attendu (-For), ligne de la
        # carte et son jugement, comme pour le controle d une ecriture pour un lecteur cible (Show-WriteCheckTable, 170),
        # et avis (Get-TargetMeasureWarn) a la suite de l etat du support
        $asum = Get-AsymSummary $ams
        $asymFor = if ($nExp -gt 0) { @{ Target = [string]$tj.Tgt; Src = $drvM } } else { $null }
        $res.AsymText = Get-AsymSummaryText $asum -For $asymFor
        # 12.15 rc2 (C5.3) : decalage de precompensation corrigible de chaque tete, en ns, a part de la forme (score inchange)
        try {
            $ofSkip = @{}
            if ($ipfM -and $ipfM.Prot) { foreach ($q in @($ipfM.Prot.Keys)) { $ofSkip[[string]$q] = $true } }
            foreach ($q in $nwL) { $ofSkip[[string]$q] = $true }
            try { $ofMx = Get-TargetWriteMix $drvM $amk ([string]$script:AlignTmp); foreach ($q in @($ofMx.Keys)) { $ofSkip[[string]$q] = $true } } catch { }
            # Etape 4 (reste de l etape 2) : mesure rapprochee de l ecriture de la disquette reconnue (Get-ReadOffsetMem,
            # 172) : pistes des zones de cette ecriture comptees comme pour le recalage ; sans elle, comme avant
            $ofR = Get-ReadOffset $amk $drvM $ofSkip (Get-ReadOffsetMem $drvM ([string]$script:AlignTmp) $amk)
            # 12.15 (etape 12p) : mesure jugee pour le lecteur cible : la precompensation decale expres l asymetrie relue par ce
            # lecteur : ce n est pas un decalage a corriger, aucune phrase ; GainText (export) reste
            $res.OffsetText = $(if ($nExp -gt 0) { '' } else { Get-ReadOffsetText $ofR })
            # cloture de l etape 2 (C5.8 n 59) : gain par tete, en-tete de l export ; une erreur ici laisse le decalage
            try { $res.GainText = Get-ReadGainText $ofR } catch { $res.GainText = '' }
        } catch { $res.OffsetText = ''; $res.GainText = '' }
        $tgW = $null
        if ($asymFor) {
            $res.AsymFor = $asymFor
            $res.AsymLine = Get-AsymExpLine $asum $asymFor; $res.AsymLineShort = Get-AsymExpLine $asum $asymFor -Short
            $res.AsymJudge = $(if ($res.AsymLine) { [string]$asum.Judge } else { '' })
        }
        $nTracks = $tracks.Count - $protL.Count - $nsL.Count - $nwL.Count   # 12.13 (version finale) : pistes jugees, les protegees d un IPF a part ; 12.14 rc2 : les pistes sans signal aussi

        # --- Verdict 1 : etat du support (12.8, lot 3b : carte de resultat ; texte complet dans l infobulle et le journal)
        # 12.14 rc2 : pistes sans signal trop nombreuses pour une fin de disquette non formatee (seuils NoSignalMax*, 040)
        $nsMany = [bool]($nsL.Count -gt 0 -and ($nsL.Count -gt [int]$script:NoSignalMaxTracks -or [double]$nsL.Count -gt [double]$script:NoSignalMaxShare * ($tracks.Count - $nwL.Count)))
        $res.NTracks = $nTracks; $res.WatchKeys = @($watch); $res.CritKeys = @($critK); $res.Bad = $nBad
        if ($rrOut) { $res.RereadKeys = @($rrOut.Cleared); $res.RereadStill = @($rrOut.Still) }   # 12.15 rc2 (D5)
        $res.NoSigTooMany = $nsMany   # 12.14 : trop de pistes sans signal, quel que soit l etat (suffixe de la carte, 195)
        if ($crit.Count -gt 0) {
            $res.Health = 2; $res.HealthText = ((T "SUPPORT CRITIQUE  -  {0} piste(s) en erreur : {1}   ->  dump flux immédiat conseillé") -f "$($crit.Count)", "$($crit -join ', ')")
        } elseif ($watch.Count -gt 0) {
            $res.Health = 1; $res.HealthText = ((T "SUPPORT À SURVEILLER  -  {0}/{1} piste(s) marginale(s) : {2}   ->  dump flux recommandé") -f "$($watch.Count)", "$nTracks", "$($watch -join ', ')")
        } elseif ($nsL.Count -gt 0 -and $nTracks -le 0 -and $protL.Count -eq 0) {
            # 12.14 rc2 : aucune piste jugee et des pistes sans signal (disquette vierge ou effacee) : ni « SAIN » ni
            # « CRITIQUE » ; Res.NoFormat pour la carte (195). Avec des pistes protegees d un IPF (formatees) : etat de
            # la branche suivante, comme quand toutes les pistes sont protegees, et les deux suffixes
            $res.Health = 1; $res.NoFormat = $true
            $res.HealthText = ((T "AUCUNE PISTE FORMATÉE RECONNUE  -  {0} piste(s) lue(s), toutes sans signal : disquette vierge ou effacée, ou lecture en défaut") -f "$($nsL.Count)")
        } elseif ($nsMany) {
            # 12.14 rc2 : trop de pistes sans signal pour dire le support sain : les pistes jugees sont propres, mais
            # une tete encrassee ou en panne se lit comme une face ou une zone jamais formatee ; Res.NoSigMany pour la
            # carte (195). Avec une piste en erreur ou marginale : etat des branches precedentes, inchange
            # 12.14 : aucune piste jugee (toutes protegees d un IPF ou sans signal) : texte sans « 0/0 pistes propres »,
            # etat inchange
            $res.Health = 1; $res.NoSigMany = $true
            if ($nTracks -le 0) { $res.HealthText = (T "SUPPORT À SURVEILLER  -  aucune piste jugée hors des pistes protégées, et trop de pistes sans signal pour dire le support sain : face ou zone jamais formatée, ou lecture en défaut (tête encrassée, lecteur en panne)   ->  nettoyer la tête et relire") }
            else { $res.HealthText = ((T "SUPPORT À SURVEILLER  -  {0}/{1} pistes propres, mais trop de pistes sans signal pour dire le support sain : face ou zone jamais formatée, ou lecture en défaut (tête encrassée, lecteur en panne)   ->  nettoyer la tête et relire") -f "$nTracks", "$nTracks") }
        } else {
            # 12.14 : aucune piste jugee (toutes protegees d un IPF, quelques pistes sans signal au plus) : texte sans
            # « 0/0 pistes propres », etat inchange (« SUPPORT SAIN », reste F3 de la 12.13)
            $res.Health = 0
            if ($nTracks -le 0) { $res.HealthText = (T "SUPPORT SAIN  -  aucune piste jugée hors des pistes protégées contre la copie") }
            else { $res.HealthText = ((T "SUPPORT SAIN  -  {0}/{1} pistes propres (erreurs, trous, stabilité, jitter dans les normes)") -f "$nTracks", "$nTracks") }
        }
        if ($protL.Count -gt 0) {
            $res.ProtKeys = @($protL)
            $res.HealthText += ((T " ; {0} piste(s) protégée(s) contre la copie de l'image IPF, non jugée(s) : {1}") -f "$($protL.Count)", "$($protL -join ', ')")
            if (-not $script:AlignLoop -or [int]$script:QualView.Pass -le 1) {
                Append-Log ((T "Mesure : {0} piste(s) protégée(s) contre la copie dans l'image IPF {1} écrite le {2} pour ce lecteur (densité non standard), non jugée(s) : ni état du support, ni zone instable, ni pire piste : {3}. Seul le logiciel lancé sur sa machine dit si la protection fonctionne.") -f "$($protL.Count)", "$($ipfM.Image)", "$($ipfM.Date)", "$($protL -join ', ')")
            }
        }
        # 12.14 rc2 : pistes sans signal, non jugees : dites a la suite de l etat du support (carte : Res.NoSigKeys, 195)
        if ($nsL.Count -gt 0) {
            $res.NoSigKeys = @($nsL)
            if (-not $res.NoFormat) { $res.HealthText += ((T " ; {0} piste(s) sans signal, non jugée(s) : {1}") -f "$($nsL.Count)", "$(Format-TrackList $nsL)") }
        }
        # 12.15 (etape 12r) : pistes non ecrites, non jugees : dites de meme (carte : Res.NoWrKeys, 195), et au journal
        if ($nwL.Count -gt 0) {
            $res.NoWrKeys = @($nwL)
            $res.HealthText += ((T " ; {0} piste(s) non écrite(s) par cette écriture, non jugée(s) : {1}") -f "$($nwL.Count)", "$(Format-TrackList $nwL)")
            if (-not $script:AlignLoop -or [int]$script:QualView.Pass -le 1) {
                Append-Log ((T "Mesure : disquette reconnue, écrite le {1} (image « {2} ») : {0} piste(s) que cette écriture n'a pas écrite(s) (vide(s) dans l'image, ou hors des pistes choisies), non jugée(s) : ni état du support, ni pire piste, ni score moyen : {3}. Leur contenu, s'il y en a un, date d'avant cette écriture.") -f "$($nwL.Count)", "$($nwM.Date)", "$($nwM.Image)", "$(Format-TrackList $nwL)")
            }
        }
        # 12.12 rc12 : jugement pour le lecteur cible : ce sur quoi il repose (premiere passe d une mesure continue), puis
        # son avis a la suite de l etat du support (journal, infobulle, export) ; l etat du support ne change pas
        if ($tj -and (-not $script:AlignLoop -or [int]$script:QualView.Pass -le 1)) {
            if ($tj.On) { Append-Log ((T 'Mesure : {0}') -f [string]$tj.Text) }
            elseif ($tj.Why) { Append-Log ((T 'Mesure : jugement pour le lecteur cible {0} impossible : {1} ; mesure jugée pour le lecteur {2}.') -f "$($tj.Tgt)", "$($tj.Why)", $drvM) }
        }
        if ($asymFor) {
            # Etats de toutes les pistes poses (zone instable comprise) : avis sur les pistes saines en erreur
            $amW = $amk; if ($nwL.Count -gt 0) { $amW = @{}; foreach ($q in @($amk.Keys)) { if (-not $nwK.ContainsKey([string]$q)) { $amW[$q] = $amk[$q] } } }   # etape 12r
            $tgW = Get-TargetMeasureWarn $tj $asum $amW
            $res.TargetWarn = [bool]$tgW.Warn
            if ($tgW.Text) { $res.HealthText += [string]$tgW.Text }
        }
        Append-Log ((T "Mesure : {0}") -f "$($res.HealthText)")
        # 12.8.2 (S11, S12) : hors classe du raccord ecartes (distance a l index la plus grande), pistes sans tours alignes ;
        # mesure continue : a la premiere passe seulement (revue : le compte change a chaque relecture)
        if (-not $script:AlignLoop -or [int]$script:QualView.Pass -le 1) {
            if ($zo -gt 0) { Append-Log ((T "Mesure : {0} intervalle(s) hors classe du raccord d'écriture, dans la zone de ± 1 ms autour de l'index (jusqu'à {2} ms), non compté(s), sur {1} piste(s).") -f "$zo", "$zt", (Format-UiNum ($zf / 1e6) '0.00')) }
            # 12.14 : trous du raccord d ecriture d un duplicateur, non comptes (texte courant au journal)
            if ($jn -gt 0) { Append-Log ((T "Mesure : {0}") -f (Get-ScpIdxJoinText $jn $jt $jm $jf)) }
            if ($fb.Count -gt 0) { Append-Log ((T "Mesure : stabilité de {0} piste(s) jugée sur l'écart du nombre de flux entre les tours, faute de repère commun pour les aligner : {1}.") -f "$($fb.Count)", "$($fb -join ', ')") }
            if ($fbN.Count -gt 0) { Append-Log ((T "Mesure : stabilité non comptée dans l'état de {0} piste(s) dont les tours ne peuvent pas être alignés (écart de {1} flux au plus entre les tours) : {2}.") -f "$($fbN.Count)", "$([int]$fbM)", "$(Format-TrackList $fbN)") }   # 12.15 rc2 (C4b)
            # 12.10 (S13) : raccord d ecriture d une longue piste, protection a intervalles fixes, petit defaut fixe du
            # support ; pistes au-dela du plafond ScpStructMax par tour : tout compte, liste a part
            if ($so -gt 0) { Append-Log ((T "Mesure : {0} intervalle(s) hors classe reproductibles d'un tour à l'autre à la même position, sur {1} piste(s) ({3}), non compté(s) : raccord d'écriture d'une longue piste ou protection ; un petit défaut fixe du support (jusqu'à {2} intervalles par tour) y passerait aussi.") -f "$so", "$sot", "$($script:ScpStructMax)", "$(Format-TrackList $soL 12)") }
            if ($sov.Count -gt 0) { Append-Log ((T "Mesure : {0} piste(s) avec plus de {1} intervalles hors classe reproductibles par tour, tous comptés comme erreurs (au-delà d'un raccord d'écriture ou d'une protection : défaut du support ou écriture à revoir) : {2}.") -f "$($sov.Count)", "$($script:ScpStructMax)", "$(Format-TrackList $sov)") }
            # 12.14 rc2 : pistes sans signal : ce que leur etat « SANS SIGNAL » ne dit pas
            # avec la garde ($nsMany), quel que soit l etat : variante qui dit la lecture a confirmer ; sauf aucune piste
            # formatee sur NoSignalMaxTracks pistes lues au plus (mesure de quelques pistes, toutes sans signal) : ligne
            # d origine, l etat « AUCUNE PISTE FORMATÉE RECONNUE » dit deja la lecture en defaut possible
            if ($nsL.Count -gt 0 -and $nsMany -and -not ($res.NoFormat -and $nsL.Count -le [int]$script:NoSignalMaxTracks)) { Append-Log ((T "Mesure : {0} piste(s) sans signal (aucune structure MFM reconnue), non jugée(s) une à une : ni pire piste, ni score moyen : {1}. Leur nombre, ou leur part des pistes lues, dépasse ce qu'explique une fin de disquette que le fabricant n'a pas formatée : face ou zone jamais formatée ou effacée, ou lecture en défaut (tête encrassée, lecteur en panne). Nettoyer la tête et relire, ou relire avec un autre lecteur, avant de conclure.") -f "$($nsL.Count)", "$(Format-TrackList $nsL)") }
            # 12.14 : formulation qui vaut aussi pour une disquette ecrite par l application (piste absente de l image ecrite)
            elseif ($nsL.Count -gt 0) { Append-Log ((T "Mesure : {0} piste(s) sans signal (aucune structure MFM reconnue), non jugée(s) : ni état du support, ni pire piste, ni score moyen : {1}. Le plus souvent, une piste jamais formatée (laissée vide par le fabricant, ou absente de l'image écrite) et que le logiciel n'utilise pas ; une piste effacée ou abîmée se lit de la même façon : seul le logiciel lancé sur sa machine dit si elle lui manque.") -f "$($nsL.Count)", "$(Format-TrackList $nsL)") }
            # 12.14 rc2 : pistes a asymetrie non mesuree (Test-AsymNA) : case « Asym. » « - », rien dans leur score
            if ($naL.Count -gt 0) { Append-Log ((T "Mesure : asymétrie non mesurée sur {0} piste(s), qui portent trop peu d'intervalles de 3 ou de 4 cellules (piste de remplissage ou presque vide) ; elle ne compte pas dans leur score : {1}.") -f "$($naL.Count)", "$(Format-TrackList $naL)") }
        }
        if ($weakL.Count -gt 0) { Append-Log ((T "Mesure : zone instable d'un tour à l'autre sur {0} piste(s) : {1}. Bits faibles d'une protection contre la copie probable, ou défaut localisé du support : une copie faite depuis un flux n'en écrit qu'un tour et ne les reproduit pas fidèlement.") -f "$($weakL.Count)", "$($weakL -join ', ')") }
        $clu = @(Get-UnstableClusters $weakL)
        if ($clu.Count -gt 0) { Append-Log ((T "Mesure : pistes instables sur des cylindres voisins d'une même face ({0}) : défaut du support probable (rayure, usure) plutôt qu'une protection.") -f "$($clu -join ', ')") }

        # --- Verdict 2 : score de lecture. 12.12 (demande de l utilisateur du 30/11/2026) : score et niveau de la pire
        # piste lisible (Get-ScoreVerdict) ; le score moyen garde son role de comparaison : guide de reglage du lecteur,
        # tendance, meilleure moyenne, reference
        if ($count -gt 0 -and @($scItems).Count -gt 0) {
            $sv = Get-ScoreVerdict $scItems
            $avg = [math]::Round($total / $count, 0)
            # 12.15 rc2 (D2) : tendance et meilleure moyenne comparees seulement a une mesure de la meme disquette, par le meme
            # lecteur, sur les memes pistes (Set-AlignSeries) ; sinon « sans comparaison » (Res.NoCmp, carte : 195). Etape 12q :
            # premiere passe exploitable apres le clic (AlignFresh, 530) jugee sur l empreinte aussi : le reglage n a pas
            # commence, une disquette changee depuis la mesure precedente est une autre disquette ; ensuite, et en mode guide,
            # il faut en plus une piste saine aux en-tetes attendus (Test-AlignSameDisk)
            $noCmp = $false
            try { $noCmp = [bool](Set-AlignSeries (Get-AlignDiskId $tracks $script:AlignTmp $drvM $amk $(if ($ipfM) { $ipfM.Prot } else { $null })) $script:AlignTmp -DriveOnly:([bool](($script:AlignLoop -and -not $script:AlignFresh) -or ($chkAlGuide -and $chkAlGuide.Checked))) -metrics $amk) } catch { $noCmp = $false }
            $script:AlignFresh = $false
            if (-not $script:AlignBest.ContainsKey('_global') -or $avg -lt $script:AlignBest['_global']) { $script:AlignBest['_global'] = $avg }
            $trend = ''
            if ($noCmp) { $trend = (T '   sans comparaison (autre disquette, autres pistes ou autre lecteur)'); $res.NoCmp = $true }
            if ($null -ne $script:AlignPrev) {
                if ($avg -lt $script:AlignPrev - 2) { $trend = (T '   MIEUX (v)') } elseif ($avg -gt $script:AlignPrev + 2) { $trend = (T '   MOINS BIEN (^)') } else { $trend = (T '   stable') }
            }
            $res.Prev = $script:AlignPrev
            $script:AlignPrev = $avg
            $refTxt = ''
            if ($script:AlignRef) {
                $refScores = @($script:AlignRef.Values | ForEach-Object { $_.Score } | Where-Object { $_ -lt 9999 })
                if ($refScores.Count -gt 0) { $refAvg = [math]::Round(($refScores | Measure-Object -Average).Average, 0); $refTxt = ((T "   |   référence {0}") -f "$refAvg"); $res.RefAvg = $refAvg }
            }
            $res.Score = $sv.Score; $res.Lvl = $sv.Lvl; $res.Avg = $avg; $res.Worst = $sv.Key; $res.WorstWeak = $sv.Weak; $res.NAt = $sv.NAt
            $res.Count = $count; $res.Best = $script:AlignBest['_global']
            $wl = Get-ScoreWorstLabel $sv.Key $sv.Weak -Long; $ct = Get-ScoreCountText $sv.NAt $sv.N $sv.Lvl
            $res.ScoreText = ((T "Qualité de lecture : score {0} - {1}, {2} ; {3}   |   score moyen {4}{5}{6}   |   meilleure moyenne {7}") -f "$($sv.Score)", "$($script:AlNames[$sv.Lvl])", $wl, $ct, "$avg", "$trend", "$refTxt", "$($script:AlignBest['_global'])")
            Append-Log ((T "Mesure : score {0} ({1}), {2} ; {3} ; score moyen {4}{5}") -f "$($sv.Score)", "$($script:AlNames[$sv.Lvl])", $wl, $ct, "$avg", "$trend")
            # 12.11 : phrase de l asymetrie ; mesure continue : a la premiere passe seulement, comme les lignes du raccord
            if ($res.AsymText -and (-not $script:AlignLoop -or [int]$script:QualView.Pass -le 1)) { Append-Log ((T "Mesure : {0}") -f $res.AsymText) }
            # 12.15 rc2 (C5.3) : decalage corrigible, ligne a part de celle de la forme (asymetrie), une fois par serie continue
            if ($res.OffsetText -and (-not $script:AlignLoop -or [int]$script:QualView.Pass -le 1)) { Append-Log ((T "Mesure : {0}") -f $res.OffsetText) }
            Update-AlignGuide $avg
            $bn = if ($weakL.Count -gt 0) { ((T "Zone instable d'un tour à l'autre (protection contre la copie ou défaut du support) : {0}") -f "$($weakL -join ', ')") + $(if ($clu.Count -gt 0) { (T " ; cylindres voisins {0} : défaut du support probable") -f "$($clu -join ', ')" } else { '' }) } else { '' }
            Set-UnstableBanner @($bn)
        } else {
            $res.ScoreText = (T 'Aucune piste analysable')
            Set-UnstableBanner @('')                      # 12.8 (FIX3) : bandeau d une mesure precedente retire
        }
    } finally { $lvAl.EndUpdate() }
    Set-AlNumColumnWidths                                 # 12.11 (version finale) : colonnes des nombres a leur plus longue case (195)
    Set-QualityResult $res                                # 12.8 (lot 3a) : carte et tableau en couleurs (12.9 : sans graphique)
    # 12.15 rc3 : meme relecture, reglage « table par motif » coche : table du lecteur cible apprise (143)
    [void](Invoke-PatternLearn $res $amk ([string]$script:AlignTmp))
    # 12.11 rc8 (R17) : relecture par le lecteur cible d une ecriture gardee en memoire pour lui : recalage de la courbe
    # croisee propose (confirmation) ou refus dit au journal (Invoke-TargetRecalOffer, 172) ; rien pour une autre mesure
    [void](Invoke-TargetRecalOffer $res $amk ([string]$script:AlignTmp))   # 12.15 rc2 (C5.4, D8-l) : disquette reconnue
    } finally { Stop-TargetWriteScpCache }               # etape 4 (reste de l etape 2) : octets de la mesure oublies

    if ($script:AlignLoop) { $script:AlignNextAt = (Get-Date).AddSeconds([int]$numAlPause.Value) }
}
