# ============================== FONCTIONS : MARGE COMPTEE DES FLUX ==============

# 12.8.1 (lot A, spec-1281.md § B.1) : marge fixe Mfix d une piste relue, pour la mesure de la disquette sur l image (276).
# Les intervalles d un tour (ns, multiples de la resolution du SCP, ScpStats.Decode) sont tries une fois (tri natif, sur
# une copie) ; chaque comptage est une recherche dichotomique native (Array.BinarySearch) sur une cle entiere decalee,
# jamais egale a un element. Horloge fixe du tour : T0 = duree / cellules de l image (ncell0, Get-PatternBits), sauf a plus
# de 5 % de la cellule des 2T (comme ScpStats.Analyze sans motif) ; cellules du tour = somme des arrondis f / T0, une
# recherche par classe ; T = duree / cellules. Marge d un intervalle de classe 2 a 4 : (1/2 - |f/T - k|) T, nulle hors de
# [1,5 T ; 4,5 T[ ; Mfix = quantile 1e-3 des marges des tours regroupes (rang exact, comme rpm_analyse.q1e3), par
# dichotomie sur m. Reference executable : v1281\verif_spec1281.py (ecart de 9,3e-7 ns a rpm_analyse sur 240 pistes
# reelles). Aucun Add-Type ni boucle sur les octets : Decode (C#) reste la seule conversion d octets en intervalles.

function Get-ScpRevTable([byte[]]$d) {
    # Table des tours d un SCP deja lu (memes champs que Read-ScpFile, 190) : resolution (ns par tic), tours par piste et,
    # par numero de piste, la liste des tours @{ Off (octet des donnees) ; Len (mots de 16 bits) ; DurNs (index x res) }.
    # Piste absente (decalage nul), en-tete de piste ou tour hors du fichier : ignores. $null : fichier trop court ou
    # sans signature SCP. Sans type C# : testable au niveau 2 du banc (logic-1281.ps1)
    if ($null -eq $d -or $d.Length -lt 16 + 4 * 168 -or [System.Text.Encoding]::ASCII.GetString($d, 0, 3) -ne 'SCP') { return $null }
    $revs = [int]$d[5]; $res = ([int]$d[11] + 1) * 25
    $tracks = @{}
    for ($t = 0; $t -lt 168; $t++) {
        [int64]$o = [BitConverter]::ToUInt32($d, 16 + 4 * $t)
        if ($o -eq 0 -or $o + 4 + 12 * $revs -gt $d.Length -or [System.Text.Encoding]::ASCII.GetString($d, [int]$o, 3) -ne 'TRK') { continue }
        $list = @()
        for ($r = 0; $r -lt $revs; $r++) {
            [int64]$idx  = [BitConverter]::ToUInt32($d, [int]($o + 4 + 12 * $r))
            [int64]$ln   = [BitConverter]::ToUInt32($d, [int]($o + 8 + 12 * $r))
            [int64]$doff = [BitConverter]::ToUInt32($d, [int]($o + 12 + 12 * $r))
            if ($o + $doff + 2 * $ln -gt $d.Length) { continue }
            $list += @{ Off = [int]($o + $doff); Len = [int]$ln; DurNs = [double]$idx * $res }
        }
        $tracks[[int]$d[$o + 3]] = $list
    }
    return @{ Res = $res; Revs = $revs; Tracks = $tracks }
}

function Read-ScpTrackRevs([string]$path) {
    # Tours bruts de chaque piste d un SCP (relecture de la mesure sur l image) : memes lectures que Read-ScpFile (190),
    # sans Analyze ni Instability. Sortie : @{ Res ; Revs ; Tracks = @{ numero de piste -> List[object] des tours
    # @{ Flux = [int[]] (ns) ; DurNs } } } ; $null : fichier trop court ou sans signature SCP
    $d = [System.IO.File]::ReadAllBytes($path)
    $tt = Get-ScpRevTable $d
    if ($null -eq $tt) { return $null }
    $tracks = @{}
    foreach ($tn in @($tt.Tracks.Keys)) {
        $l = New-Object 'System.Collections.Generic.List[object]'
        foreach ($rv in @($tt.Tracks[$tn])) { $l.Add(@{ Flux = [ScpStats]::Decode($d, [int]$rv.Off, [int]$rv.Len, [int]$tt.Res); DurNs = [double]$rv.DurNs }) }
        $tracks[$tn] = $l
    }
    return @{ Res = $tt.Res; Revs = $tt.Revs; Tracks = $tracks }
}

function Get-SortedCountLe([int[]]$s, [double]$y, [int]$res) {
    # #{f <= y} dans le tableau trie : cle floor(y/res)*res + 1, jamais egale a un element (multiples de res)
    $key = [math]::Floor($y / $res) * $res + 1
    if ($key -ge [int]::MaxValue) { return $s.Length }
    if ($key -le 0) { return 0 }
    $r = [Array]::BinarySearch($s, [int]$key)    # [int] obligatoire : une cle Int64 ferait echouer le comparateur
    return (-$r - 1)
}

function Get-SortedCountLt([int[]]$s, [double]$y, [int]$res) {
    # #{f < y} dans le tableau trie : cle ceil(y/res)*res - 1
    $key = [math]::Ceiling($y / $res) * $res - 1
    if ($key -ge [int]::MaxValue) { return $s.Length }
    if ($key -lt 0) { return 0 }
    $r = [Array]::BinarySearch($s, [int]$key)
    return (-$r - 1)
}

function Get-FluxRevPrep([int[]]$flux, [double]$durNs, [int]$res, [int]$ncell0, [double]$t0Tol = 0.05) {
    # Tour prepare : intervalles tries (S), horloge fixe T0 (duree / ncell0, ou cellule des 2T a plus de t0Tol d ecart :
    # piste d une autre longueur, faux gw du banc), cellules, T, intervalles hors classe Z (hors de [1,5 T ; 4,5 T[) et
    # rangs des bornes 1,5 T et 4,5 T. $null : moins de 3 intervalles, duree ou cellules nulles, plus de 4 096 classes
    if ($null -eq $flux -or $flux.Length -lt 3 -or $durNs -le 0 -or $ncell0 -le 0) { return $null }
    $s = [int[]]$flux.Clone(); [Array]::Sort($s)                       # tri natif, copie : le flux de Decode reste intact
    $n = $s.Length
    $t0 = $durNs / $ncell0; $src = 'duree'
    # Cellule des 2T, comme ScpStats.Analyze a cellsPerRev = 0 : element de rang floor(n2/2) des intervalles de 3 000 a
    # 5 000 ns exclus, divise par 2, si n2 >= 50
    $a = Get-SortedCountLe $s 3000.0 $res; $b = Get-SortedCountLt $s 5000.0 $res
    if ($b - $a -ge 50) {
        $med = [double]$s[$a + [int][math]::Floor(($b - $a) / 2)] / 2.0
        if ([math]::Abs($t0 / $med - 1.0) -gt $t0Tol) { $t0 = $med; $src = 'mediane' }
    }
    # Cellules = somme des arrondis f/T0 (classe k : (k - 1/2) T0 <= f < (k + 1/2) T0), une recherche par classe non vide :
    # k = classe du plus petit intervalle restant, tous les intervalles de cette classe comptes d un coup
    [int64]$cells = 0
    $lo = Get-SortedCountLt $s (0.5 * $t0) $res
    $g = 0
    while ($lo -lt $n -and $g -lt 4096) {
        $k = [math]::Floor($s[$lo] / $t0 + 0.5)
        $hi = Get-SortedCountLt $s (($k + 0.5) * $t0) $res
        $cells += [int64]$k * ($hi - $lo); $lo = $hi; $g++
    }
    if ($lo -lt $n -or $cells -le 0) { return $null }                 # plus de 4 096 classes : bruit, piste vide
    $T = $durNs / $cells
    $lt15 = Get-SortedCountLt $s (1.5 * $T) $res; $lt45 = Get-SortedCountLt $s (4.5 * $T) $res
    return @{ S = $s; N = $n; T = $T; T0 = $t0; T0Src = $src; Cells = $cells; Z = [int64]($lt15 + ($n - $lt45)); Lt15 = $lt15; Lt45 = $lt45 }
}

function Get-FluxMarginCount($r, [double]$m, [int]$res) {
    # Nombre d intervalles de marge <= m dans le tour prepare $r : marge nulle (Z), puis les quatre fenetres de demi-largeur
    # m autour des limites de decodage 1,5 T, 2,5 T, 3,5 T et 4,5 T (disjointes tant que m < T/2)
    $s = $r.S; $T = [double]$r.T
    [int64]$c = $r.Z                                                              # marge nulle
    $c += (Get-SortedCountLe $s (1.5 * $T + $m) $res) - $r.Lt15                   # au-dessus de 1,5 T
    $c += $r.Lt45 - (Get-SortedCountLt $s (4.5 * $T - $m) $res)                   # au-dessous de 4,5 T
    $c += (Get-SortedCountLe $s (2.5 * $T + $m) $res) - (Get-SortedCountLt $s (2.5 * $T - $m) $res)
    $c += (Get-SortedCountLe $s (3.5 * $T + $m) $res) - (Get-SortedCountLt $s (3.5 * $T - $m) $res)
    return $c
}

function Get-FluxMarginQ($preps, [int]$res, [double]$q = 1e-3, [double]$tol = 1e-6, [int]$maxIt = 50) {
    # Quantile q de la marge sur les tours regroupes, rang exact : (k + 1)-ieme plus petite marge, k = floor(q n), comme
    # rpm_analyse.q1e3 ; dichotomie sur m dans [0 ; T/2[ (les quatre fenetres ne se recouvrent pas tant que m < T/2).
    # Sortie : Mfix (0 si les marges nulles suffisent au rang, NaN sans tour), N, Z, K (rang), It (iterations)
    $rs = @($preps | Where-Object { $null -ne $_ })
    if ($rs.Count -eq 0) { return @{ Mfix = [double]::NaN; N = 0; Z = 0; K = 0; It = 0 } }
    [int64]$n = 0; [int64]$z = 0; $tMax = 0.0
    foreach ($r in $rs) { $n += $r.N; $z += $r.Z; if ([double]$r.T -gt $tMax) { $tMax = [double]$r.T } }
    [int64]$k = [math]::Floor($q * $n)
    [int64]$c0 = 0; foreach ($r in $rs) { $c0 += Get-FluxMarginCount $r 0.0 $res }
    if ($c0 -ge $k + 1) { return @{ Mfix = 0.0; N = $n; Z = $z; K = $k; It = 0 } }
    $lo = 0.0; $hi = 0.5 * $tMax; $it = 0
    while (($hi - $lo) -gt $tol -and $it -lt $maxIt) {
        $mid = ($lo + $hi) / 2; [int64]$c = 0
        foreach ($r in $rs) { $c += Get-FluxMarginCount $r $mid $res }
        if ($c -ge $k + 1) { $hi = $mid } else { $lo = $mid }
        $it++
    }
    return @{ Mfix = $hi; N = $n; Z = $z; K = $k; It = $it }
}

function Get-ContentTrackStats($revs, [int]$res, [int]$ncell0) {
    # Bilan d une piste relue (ses tours, Read-ScpTrackRevs) : tours exploitables (Get-FluxRevPrep), marge fixe Mfix de
    # leurs intervalles regroupes, intervalles N et hors classe Z (marge nulle), cellules et intervalles par tour, T moyen,
    # iterations de la dichotomie ; T0Src : origine de l horloge de chaque tour ('duree' ou 'mediane'). Sans tour
    # exploitable : NRev = 0, Mfix = NaN
    $preps = New-Object 'System.Collections.Generic.List[object]'
    foreach ($rv in $revs) {
        if ($null -eq $rv -or $null -eq $rv.Flux) { continue }
        $p = Get-FluxRevPrep ([int[]]$rv.Flux) ([double]$rv.DurNs) $res $ncell0
        if ($null -ne $p) { $preps.Add($p) }
    }
    if ($preps.Count -eq 0) { return @{ NRev = 0; Mfix = [double]::NaN; N = [int64]0; Z = [int64]0; ZFrac = [double]::NaN; Cells = [int64[]]@(); Flux = [int[]]@(); T = [double]::NaN; It = 0; T0Src = [string[]]@() } }
    $mq = Get-FluxMarginQ $preps $res
    $sumT = 0.0; foreach ($p in $preps) { $sumT += [double]$p.T }
    return @{ NRev = $preps.Count; Mfix = [double]$mq.Mfix; N = [int64]$mq.N; Z = [int64]$mq.Z; ZFrac = [double]$mq.Z / [double]$mq.N
              Cells = [int64[]]@($preps | ForEach-Object { [int64]$_.Cells }); Flux = [int[]]@($preps | ForEach-Object { [int]$_.N })
              T = $sumT / $preps.Count; It = [int]$mq.It; T0Src = [string[]]@($preps | ForEach-Object { [string]$_.T0Src }) }
}

# --- 12.15 rc2 (A1, A5, B4) : fichier ecrit d une copie de flux SCP -----------------------------------------------------
# Un seul fichier derive « <original> - ecriture.scp » (Invoke-FluxWritePrep, 140) : flux regularise (B4, restauration
# seulement, reglage restoreRegular), puis bloc d extension EXTS / WRSP (A1, reglage fluxSplice) qui donne a gw 1.23 le
# point de fin d ecriture de chaque piste (src/greaseweazle/image/scp.py : from_bytes lit le bloc s il finit avant la
# premiere piste ; flux_for_writeout ecrit le tour 0 puis le tour 1 jusqu a index_list[0] + valeur, et le journal de gw dit
# « Write all »). L original n est jamais modifie. Aucun type C# nouveau : ScpStats.Decode, Regularize, Ambiguous et Classes,
# ScpSplice.Plan (030) ; aucune boucle sur les octets du fichier.

function Get-ScpByteSum([byte[]]$d, [int]$off, [int]$len) {
    # Somme des octets d une plage (somme de controle d un SCP : octets de 0x10 a la fin), par tranches de 32 768 octets,
    # sans boucle sur les octets : la tranche, suivie d un octet nul si sa longueur est impaire, est lue par
    # ScpStats.Decode en mots de 16 bits gros-boutistes (resolution 1) deux fois : alignee (A = somme des 256 h + l) et
    # decalee d un octet (B = somme des 256 l + h du mot suivant), chaque lecture finie par un mot temoin non nul (un mot nul
    # ajoute 65 536 au mot non nul suivant : retire d apres le nombre de mots nuls). A + B = 257 (H + L) - h0. Sommes d une
    # tranche sous 2^31 (16 385 mots de 65 536 au plus)
    $tot = [long]0
    if ($null -eq $d -or $len -le 0) { return $tot }
    $ch = 32768
    for ($p = 0; $p -lt $len; $p += $ch) {
        $n = [math]::Min($ch, $len - $p)
        $m = $n + ($n % 2)
        $a = New-Object byte[] ($m + 3)
        [Array]::Copy($d, $off + $p, $a, 0, $n)
        $a[$m + 1] = 1
        $w = [int]($m / 2) + 1
        $o1 = [ScpStats]::Decode($a, 0, $w, 1); $o2 = [ScpStats]::Decode($a, 1, $w, 1)
        $sa = [long][System.Linq.Enumerable]::Sum($o1) - 1 - 65536 * [long]($w - $o1.Length)
        $sb = [long][System.Linq.Enumerable]::Sum($o2) - 256 - 65536 * [long]($w - $o2.Length)
        $tot += [long][math]::Round(([double]($sa + $sb + [long]$a[0])) / 257.0)
    }
    return $tot
}

function ConvertTo-ScpBe16([int[]]$v) {
    # Intervalles (tics, 1 a 65 535) -> octets d un tour SCP (mots de 16 bits gros-boutistes), sans boucle : tableau converti,
    # inverse, copie de blocs, octets inverses (machine petit-boutiste, comme Windows)
    $u = [uint16[]]$v
    [Array]::Reverse($u)
    $b = New-Object byte[] (2 * $u.Length)
    [Buffer]::BlockCopy($u, 0, $b, 0, $b.Length)
    [Array]::Reverse($b)
    return ,$b
}

function Get-ScpExtBlock([byte[]]$d) {
    # Bloc d extension d un SCP lu comme gw 1.23 (from_bytes) : « EXTS » a 0x2b0. $null sans bloc ; sinon @{ Len ; Valid (fini
    # avant la premiere piste : lu par gw) ; Wrsp (168 valeurs du bloc WRSP quand c est son premier morceau, sinon $null) }
    if ($null -eq $d -or $d.Length -lt 0x2b8) { return $null }
    if ([System.Text.Encoding]::ASCII.GetString($d, 0x2b0, 4) -cne 'EXTS') { return $null }
    $el = [long][BitConverter]::ToUInt32($d, 0x2b4)
    $min = [long]::MaxValue
    for ($t = 0; $t -lt 168; $t++) { $o = [long][BitConverter]::ToUInt32($d, 16 + 4 * $t); if ($o -gt 0 -and $o -lt $min) { $min = $o } }
    $res = @{ Len = $el; Valid = (0x2b8 + $el -le $min); Wrsp = $null }
    if ($res.Valid -and $el -ge 8 + 169 * 4 -and $d.Length -ge 0x2c4 + 672 -and [System.Text.Encoding]::ASCII.GetString($d, 0x2b8, 4) -ceq 'WRSP' -and [long][BitConverter]::ToUInt32($d, 0x2bc) -ge 169 * 4) {
        $vals = New-Object long[] 168
        for ($t = 0; $t -lt 168; $t++) { $vals[$t] = [long][BitConverter]::ToUInt32($d, 0x2c4 + 4 * $t) }
        $res.Wrsp = $vals
    }
    return $res
}

function Write-FluxFileBytes([string]$dst, [byte[]]$data) {
    # Ecriture du fichier derive de New-FluxWriteImage ; a part pour que les essais simulent un disque plein
    [System.IO.File]::WriteAllBytes($dst, $data)
}

function New-FluxWriteImage([string]$src, [string]$dst, $plan, [bool]$splice, [bool]$regular, $keep = $null, $prec = $null, [byte[]]$data = $null) {
    # Fichier derive ecrit a la place de l original $src : $dst. $plan : Get-FluxSplicePlan (190) de l ORIGINAL ($null :
    # aucun point, aucune cellule) ; $splice : bloc WRSP ; $regular : flux regularise ; $keep : cles 'c.h' recopiees brutes ;
    # $prec : cle 'c.h' -> precompensation en ns (absente : 0) ; $data : octets de $src deja lus. Ordre : B4, puis A1.
    # B4 (fichier d au moins 2 tours) : tours 0 et 1 de chaque piste ramenes a leur classe (ScpStats.Regularize en tics :
    # cellule du plan / resolution, FluxRegularKeepNs bruts a chaque bout de chaque tour, precompensation arrondie au tic,
    # resolution 1), meme nombre de mots ecrits a la meme place ; tours suivants bruts. Piste recopiee brute (les deux
    # tours) si elle est dans $keep (Kept), sans cellule double densite au plan (Guard 'cell'), si un tour a un mot nul
    # (intervalle de 65 536 tics ou plus : 'carry'), si un tour a, hors de ses bouts bruts, plus de FluxAmbigMax intervalles
    # a plus de FluxAmbigCells cellule de leur classe (ScpStats.Ambiguous : 'amb', 12.15 rc3 : une piste protegee reste
    # brute meme sans le calcul de ses zones), ou si un tour change de suite de classes (ScpStats.Classes : 'class')
    # ou de duree de plus d un tic ('dur') : garde verifiee ici.
    # A1 (fichier indexe d au moins 2 tours) : valeur WRSP de chaque piste du plan avec un point (Splice > 0) ; piste
    # regularisee : valeur RECALCULEE sur le flux ecrit (somme du tour 0 et du tour 1 jusqu a la transition Trans du point,
    # moins le temps d index du tour 0), gardee si elle reste a FluxSpliceGuardCells cellules de celle de l original et
    # strictement dans le tour 1, sinon 0 (Zeroed : fin a l index). Bloc de 692 octets insere a 0x2b0 ; decalages de la
    # table des pistes et du pied de page (drapeau 0x20, « FPCS ») augmentes d autant ; decalages des tours, relatifs a leur
    # piste, inchanges ; somme de controle recalculee (Get-ScpByteSum).
    # Rend @{ Ok ; Why ('' ; 'scp' fichier non SCP ; 'exts' bloc d extension deja present, garde tel quel ; 'none' aucun
    # point et aucune piste regularisee ; sinon le message d une erreur) ; Path ; Points (cles ecrites avec une valeur non
    # nulle) ; Zeroed ; Values (numero de piste -> valeur) ; Reg (cles regularisees) ; Kept ; Guard (cle -> raison) }.
    # Ok faux : aucun fichier ecrit, l original est ecrit comme avant
    $res = @{ Ok = $false; Why = ''; Path = ''; Points = @(); Zeroed = @(); Values = @{}; Reg = @(); Kept = @(); Guard = @{} }
    $wr = $false
    try {
        # Jamais « $d = if (...) { $data } » : la sortie de l instruction deroulerait le tableau d octets en object[]
        # (conversion de tout le fichier a chaque appel .NET : minutes sur une image de 68 Mo)
        $d = $data
        if ($null -eq $d) { $d = [System.IO.File]::ReadAllBytes($src) }
        if ($d.Length -lt 0x2b0 -or [System.Text.Encoding]::ASCII.GetString($d, 0, 3) -cne 'SCP') { $res.Why = 'scp'; return $res }
        if ($null -ne (Get-ScpExtBlock $d)) { $res.Why = 'exts'; return $res }
        $revs = [int]$d[5]; $tres = ([int]$d[11] + 1) * 25
        if ($revs -lt 2) { $regular = $false; $splice = $false }
        if (([int]$d[8] -band 1) -eq 0) { $splice = $false }
        $w = $d
        $rev01 = @{}
        if ($regular) {
            $w = [byte[]]$d.Clone()
            $keepT = [int][math]::Round([double]$script:FluxRegularKeepNs / $tres)
            for ($tn = 0; $tn -lt 168; $tn++) {
                [long]$o = [BitConverter]::ToUInt32($d, 16 + 4 * $tn)
                if ($o -eq 0) { continue }
                $k = "$([math]::Floor($tn / 2)).$($tn % 2)"
                if ($keep -and $keep.ContainsKey($k)) { $res.Kept += $k; continue }
                $p = $null; if ($plan -and $plan.Tracks) { $p = $plan.Tracks[$k] }
                # Cellule double densite seulement (1 700 a 2 300 ns, bornes de ScpStats.AnalyzeFile) : une piste hors de
                # cette plage (haute densite, piste sans cellule mesuree) reste brute
                if ($null -eq $p -or [double]::IsNaN([double]$p.Cell) -or [double]$p.Cell -lt 1700 -or [double]$p.Cell -gt 2300) { $res.Guard[$k] = 'cell'; continue }
                $cellT = [double]$p.Cell / $tres
                $pv = 0.0; if ($prec -and $prec.ContainsKey($k)) { $pv = [double]$prec[$k] }
                $pT = [int][math]::Round($pv / $tres)
                $news = @(); $offs = @(); $bad = ''
                for ($r = 0; $r -lt 2; $r++) {
                    $ln = [int][BitConverter]::ToUInt32($d, [int]($o + 8 + 12 * $r)); [long]$doff = [BitConverter]::ToUInt32($d, [int]($o + 12 + 12 * $r))
                    $fl = [ScpStats]::Decode($d, [int]($o + $doff), $ln, 1)
                    if ($fl.Length -ne $ln) { $bad = 'carry'; break }
                    if ([ScpStats]::Ambiguous($fl, $cellT, $keepT, [double]$script:FluxAmbigCells) -gt [int]$script:FluxAmbigMax) { $bad = 'amb'; break }
                    $rg = [ScpStats]::Regularize($fl, $cellT, $keepT, $pT, 1)
                    if ([ScpStats]::Classes($rg, $cellT) -cne [ScpStats]::Classes($fl, $cellT)) { $bad = 'class'; break }
                    if ([math]::Abs([long][System.Linq.Enumerable]::Sum($rg) - [long][System.Linq.Enumerable]::Sum($fl)) -gt 1) { $bad = 'dur'; break }
                    $news += ,$rg; $offs += [int]($o + $doff)
                }
                if ($bad) { $res.Guard[$k] = $bad; continue }
                for ($r = 0; $r -lt 2; $r++) { $bb = ConvertTo-ScpBe16 $news[$r]; [Array]::Copy($bb, 0, $w, $offs[$r], $bb.Length) }
                $rev01[$tn] = $news; $res.Reg += $k
            }
        }
        $vals = New-Object long[] 168; $nz = 0
        if ($splice -and $plan -and $plan.Tracks) {
            foreach ($k in @($plan.Points)) {
                $p = $plan.Tracks[[string]$k]
                if ($null -eq $p -or [long]$p.Splice -le 0) { continue }
                $tn = [int]$p.Tn
                [long]$o = [BitConverter]::ToUInt32($d, 16 + 4 * $tn)
                if ($o -eq 0) { continue }
                $v = [long]$p.Splice
                if ($rev01.ContainsKey($tn)) {
                    $r0 = $rev01[$tn][0]; $r1 = $rev01[$tn][1]; $tr = [int]$p.Trans; $v = -1
                    if ($tr -ge 0 -and $tr -lt $r1.Length) {
                        $part = New-Object int[] ($tr + 1); [Array]::Copy($r1, 0, $part, 0, $tr + 1)
                        [long]$i0 = [BitConverter]::ToUInt32($d, [int]($o + 4)); [long]$i1 = [BitConverter]::ToUInt32($d, [int]($o + 16))
                        $nv = [long][System.Linq.Enumerable]::Sum($r0) + [long][System.Linq.Enumerable]::Sum($part) - $i0
                        if ([math]::Abs($nv - [long]$p.Splice) * $tres -le [double]$script:FluxSpliceGuardCells * [double]$p.Cell -and $nv -gt 0 -and $nv -lt $i1) { $v = $nv }
                    }
                    if ($v -le 0) { $res.Zeroed += [string]$k; continue }
                }
                $vals[$tn] = $v; $res.Values[$tn] = $v; $res.Points += [string]$k; $nz++
            }
        }
        if ($nz -eq 0 -and $res.Reg.Count -eq 0) { $res.Why = 'none'; return $res }
        $ext = 0; if ($nz -gt 0) { $ext = 692 }
        $out = New-Object byte[] ($w.Length + $ext)
        if ($ext -gt 0) {
            [Array]::Copy($w, 0, $out, 0, 0x2b0)
            $blk = New-Object byte[] 692
            [Array]::Copy([System.Text.Encoding]::ASCII.GetBytes('EXTS'), 0, $blk, 0, 4)
            [Array]::Copy([BitConverter]::GetBytes([uint32]684), 0, $blk, 4, 4)
            [Array]::Copy([System.Text.Encoding]::ASCII.GetBytes('WRSP'), 0, $blk, 8, 4)
            [Array]::Copy([BitConverter]::GetBytes([uint32]676), 0, $blk, 12, 4)
            $u32 = New-Object uint32[] 168
            for ($t = 0; $t -lt 168; $t++) { $u32[$t] = [uint32]$vals[$t] }
            [Buffer]::BlockCopy($u32, 0, $blk, 20, 672)
            [Array]::Copy($blk, 0, $out, 0x2b0, 692)
            [Array]::Copy($w, 0x2b0, $out, 0x2b0 + 692, $w.Length - 0x2b0)
            for ($t = 0; $t -lt 168; $t++) {
                [long]$to = [BitConverter]::ToUInt32($out, 16 + 4 * $t)
                if ($to -gt 0) { [Array]::Copy([BitConverter]::GetBytes([uint32]($to + 692)), 0, $out, 16 + 4 * $t, 4) }
            }
            if ((([int]$d[8]) -band 0x20) -and $d.Length -ge 0x2b0 + 48 -and [System.Text.Encoding]::ASCII.GetString($d, $d.Length - 4, 4) -ceq 'FPCS') {
                $fo = $out.Length - 48
                for ($i = 0; $i -lt 6; $i++) {
                    [long]$x = [BitConverter]::ToUInt32($out, $fo + 4 * $i)
                    if ($x -ge 0x2b0) { [Array]::Copy([BitConverter]::GetBytes([uint32]($x + 692)), 0, $out, $fo + 4 * $i, 4) }
                }
            }
        } else { [Array]::Copy($w, 0, $out, 0, $w.Length) }
        $cs = (Get-ScpByteSum $out 16 ($out.Length - 16)) % 4294967296
        [Array]::Copy([BitConverter]::GetBytes([uint32]$cs), 0, $out, 12, 4)
        $dir = [System.IO.Path]::GetDirectoryName($dst)
        if ($dir -and -not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
        $wr = $true
        Write-FluxFileBytes $dst $out
        $res.Ok = $true; $res.Path = $dst
    } catch {
        $res.Ok = $false; $res.Path = ''; $res.Why = "$($_.Exception.Message)"
        # Relecture de la rc3 : enregistrement interrompu (disque plein) : aucun fichier tronque laisse au nom d un flux valable
        if ($wr) { try { [System.IO.File]::Delete($dst) } catch { } }
    }
    return $res
}
