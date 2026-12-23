# ============================== FONCTIONS : TABLE PAR MOTIF (LECTEUR CIBLE) ==================================
# 12.15 rc3 : ecriture soignee d une image IPF pour un lecteur cible : chaque transition est deplacee selon ses voisines,
# d apres une table apprise quand le lecteur cible mesure une disquette ecrite pour lui (calcul : ScpPattern, 030 ;
# constantes Pattern*, 040 ; reglage patternTable, decoche par defaut). Ce module tient le magasin des tables, leur forme
# dans la configuration, le champ Pat de la memoire d une ecriture (New-TargetWriteMemory, 172) et l apprentissage par une
# mesure du lecteur cible (Invoke-PatternLearn, appele par Invoke-AlignAnalysis, 190).
#
# Magasin $script:PatternTables (etat : 560 ; configuration : bloc write.patternTables, 120), cle « source>cible|famille »
# (famille : std ou long) -> @{ V = 1 ; At (date de l apprentissage) ; Date, Image (ecriture mesuree) ; Calc, Rule (calcul
# de calibration et regle de la courbe ecrite) ; XKey, XDate = @{ '0' ; '1' } (cle et date de la courbe croisee de chaque
# tete) ; OTab = @{ '0' ; '1' } (recalage, ns, de l ecriture mesuree : la dose des ecritures suivantes garde le meme) ;
# R, A, B (reponse du lecteur cible) ; D, N = @{ 'h.z' } (table et effectifs, tete h, zone z de PatternZones) ;
# P = @{ 'h.z' } (pistes) ; Base = @{ 'h.z' } (table vue par le lecteur qui ecrit sur la disquette ecrite sans table,
# facultative) ; Reads (nombre d apprentissages) }. Textes compacts : D et Base, 27 entiers en dixiemes de ns separes par
# des virgules, x : classe non deplacee ; N, 27 effectifs ; R, A, B, 18 entiers en milliemes, tete 0 puis tete 1.
# Tete physique = tete logique : aucune table avec hswap. Une table ne vaut que sur la courbe croisee ou elle a ete apprise
# (Test-PatternValid) ; decocher le reglage ne l efface pas.

function Test-PatternOn {
    # Reglage « table par motif » coche (reglage absent : non)
    return [bool](Get-Setting 'patternTable')
}

function Get-PatternKey([string]$src, [string]$tgt, [string]$fam) {
    # Cle du magasin $script:PatternTables
    return "$src>$tgt|$fam"
}

function Get-PatternEntry([string]$src, [string]$tgt, [string]$fam) {
    # Entree brute du magasin, sans condition ; $null sans elle
    if ($null -eq $script:PatternTables) { return $null }
    return $script:PatternTables[(Get-PatternKey $src $tgt $fam)]
}

# --- Textes compacts ---------------------------------------------------------------------------------------------
function ConvertTo-PatternNsText($v) {
    # Valeurs en ns -> dixiemes de ns separes par des virgules ; x : NaN ou infini (classe non deplacee)
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    return (@(foreach ($x in @($v)) { $d = [double]$x; if ([double]::IsNaN($d) -or [double]::IsInfinity($d)) { 'x' } else { ([long][math]::Round(10 * $d)).ToString($inv) } }) -join ',')
}

function ConvertFrom-PatternNsText([string]$s) {
    # Texte -> 27 valeurs en ns (double[], NaN pour x) ; $null : nombre de valeurs faux, valeur illisible, ou au-dela de
    # PatternTabMaxNs en absolu
    if ($s -cnotmatch '^(x|-?[0-9]{1,6})(,(x|-?[0-9]{1,6})){26}$') { return $null }
    $mx = 10 * [double]$script:PatternTabMaxNs
    $o = New-Object 'double[]' 27; $i = 0
    foreach ($t in ($s -split ',')) {
        if ($t -ceq 'x') { $o[$i] = [double]::NaN } else { $q = [double][int]$t; if ([math]::Abs($q) -gt $mx) { return $null }; $o[$i] = $q / 10 }
        $i++
    }
    return , $o
}

function ConvertTo-PatternCountText($v) {
    # 27 effectifs -> texte
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    return (@(foreach ($x in @($v)) { ([long]$x).ToString($inv) }) -join ',')
}

function ConvertFrom-PatternCountText([string]$s) {
    # Texte -> 27 effectifs (long[]) ; $null : nombre de valeurs faux ou valeur illisible
    if ($s -notmatch '^[0-9]{1,15}(,[0-9]{1,15}){26}$') { return $null }
    $o = New-Object 'long[]' 27; $i = 0
    foreach ($t in ($s -split ',')) { $o[$i] = [long]$t; $i++ }
    return , $o
}

function ConvertTo-PatternCoefText($rows) {
    # Coefficients de la reponse (9 par tete, comme PatternR, 040) -> 18 entiers en milliemes, tete 0 puis tete 1
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    return (@(foreach ($h in 0, 1) { foreach ($x in @($rows[$h])) { ([long][math]::Round(1000 * [double]$x)).ToString($inv) } }) -join ',')
}

function ConvertFrom-PatternCoefText([string]$s, [double]$min = [double]::NegativeInfinity, [double]$max = [double]::PositiveInfinity) {
    # Texte -> deux lignes de 9 coefficients (double[][]) ; $null : nombre de valeurs faux, valeur illisible ou hors de
    # $min a $max
    if ($s -notmatch '^-?[0-9]{1,6}(,-?[0-9]{1,6}){17}$') { return $null }
    $o = New-Object 'double[][]' 2; $o[0] = New-Object 'double[]' 9; $o[1] = New-Object 'double[]' 9; $i = 0
    foreach ($t in ($s -split ',')) {
        $q = [double][int]$t / 1000
        if ($q -lt $min -or $q -gt $max) { return $null }
        $o[[int][math]::Floor($i / 9)][$i % 9] = $q; $i++
    }
    return , $o
}

# --- Lecture d une table -----------------------------------------------------------------------------------------
function New-PatternTab($e, [int]$h) {
    # Table d une tete prete pour le calcul (ScpPattern, 030), d une entree du magasin ou d un champ Pat (memes textes D, R,
    # A, B et OTab) : @{ D (double[4][27], ns, NaN : classe non deplacee) ; R ; A ; B (double[9]) ; OTab ; Has (bool[4] :
    # zone apprise) } ; $null sans aucune zone lisible pour cette tete
    if (-not $e -or -not $e.D) { return $null }
    $r = ConvertFrom-PatternCoefText ([string]$e.R); $a = ConvertFrom-PatternCoefText ([string]$e.A); $b = ConvertFrom-PatternCoefText ([string]$e.B)
    if ($null -eq $r -or $null -eq $a -or $null -eq $b) { return $null }
    $d = New-Object 'double[][]' 4; $has = New-Object 'bool[]' 4; $any = $false
    foreach ($z in 0..3) {
        $v = ConvertFrom-PatternNsText ([string]$e.D["$h.$z"])
        if ($null -eq $v) { $v = New-Object 'double[]' 27; for ($i = 0; $i -lt 27; $i++) { $v[$i] = [double]::NaN } }
        else { foreach ($x in $v) { if (-not [double]::IsNaN($x)) { $has[$z] = $true; $any = $true; break } } }
        $d[$z] = $v
    }
    if (-not $any) { return $null }
    $o = 0.0; if ($e.OTab) { $o = [double]$e.OTab["$h"] }
    return @{ D = $d; R = [double[]]$r[$h]; A = [double[]]$a[$h]; B = [double[]]$b[$h]; OTab = $o; Has = $has }
}

function Get-PatternCurve([string]$src, [string]$tgt, [string]$fam, [int]$h) {
    # Courbe croisee qu une ecriture soignee emploie aujourd hui pour la tete $h (Get-TargetCurves, 140) : @{ Key ; Date } ;
    # $null sans courbe. La courbe commune et celles par tete peuvent etre toutes les deux au magasin : une seule sert
    $l = @(Get-TargetCurves $fam $true $src $tgt)
    if ($l.Count -eq 0) { return $null }
    if ($l.Count -ge 2) { return @{ Key = "$($fam)_h$h"; Date = [string]$l[$h].Date } }
    return @{ Key = $fam; Date = [string]$l[0].Date }
}

function Test-PatternValid($e, [string]$src, [string]$tgt, [string]$fam, [int]$h) {
    # Entree encore valable pour la tete $h : calcul de calibration et regle de la courbe ecrite courants, et courbe croisee
    # de l apprentissage (XKey, XDate) toujours celle qu une ecriture emploie (Get-PatternCurve) : une calibration croisee
    # de l autre sorte (commune ou par tete) la remplace sans la retirer du magasin
    if (-not $e -or [string]$e.Calc -cne [string]$script:CalibCalc -or [string]$e.Rule -cne [string]$script:TargetRule) { return $false }
    $k = ''; $d = ''
    if ($e.XKey) { $k = [string]$e.XKey["$h"] }; if ($e.XDate) { $d = [string]$e.XDate["$h"] }
    if (-not $k -or -not $d) { return $false }
    $cv = Get-PatternCurve $src $tgt $fam $h
    return [bool]($cv -and [string]$cv.Key -ceq $k -and [string]$cv.Date -ceq $d)
}

function Get-PatternTable([string]$src, [string]$tgt, [string]$fam, [int]$h) {
    # Table valable de la tete $h pour une ecriture de $src pour $tgt dans la famille $fam (forme : New-PatternTab) ; $null
    # sans entree, sans zone apprise pour cette tete, ou quand l entree ne vaut plus (raison : Test-PatternStale). Jamais la
    # table de l autre famille
    $e = Get-PatternEntry $src $tgt $fam
    if (-not (Test-PatternValid $e $src $tgt $fam $h)) { return $null }
    return (New-PatternTab $e $h)
}

function Test-PatternStale([string]$src, [string]$tgt, [string]$fam, [int]$h = -1) {
    # Raison, pour le journal et l interface, pour laquelle une table apprise ne sert plus ; '' sans table apprise ou
    # quand elle vaut encore. $h : tete ; -1 : les deux ('' des qu une tete apprise vaut encore)
    $e = Get-PatternEntry $src $tgt $fam
    if (-not $e) { return '' }
    $n = 0
    foreach ($q in $(if ($h -lt 0) { @(0, 1) } else { @($h) })) {
        if ($null -eq (New-PatternTab $e $q)) { continue }
        if (Test-PatternValid $e $src $tgt $fam $q) { return '' }
        $n++
    }
    if ($n -eq 0) { return '' }
    return (T "la table ne vaut plus : courbe croisée ou calcul de calibration changé depuis l'apprentissage")
}

function Remove-PatternTable([string]$src, [string]$tgt) {
    # Oubli des tables du couple source>cible, les deux familles ; rend le nombre de tables retirees. Definitif : seule une
    # nouvelle mesure par le lecteur cible en apprend une autre
    $n = 0
    if ($null -eq $script:PatternTables) { return $n }
    foreach ($f in 'std', 'long') { $k = Get-PatternKey $src $tgt $f; if ($script:PatternTables.ContainsKey($k)) { $script:PatternTables.Remove($k); $n++ } }
    return $n
}

# --- Configuration (bloc write.patternTables, 120) ----------------------------------------------------------------
function ConvertTo-PatternMapCfg($t) {
    # Table @{ 'h.z' } ou @{ '0' ; '1' } -> objet de la configuration, cles triees
    $o = [ordered]@{}
    if ($t) { foreach ($k in @($t.Keys | ForEach-Object { [string]$_ } | Sort-Object)) { $o[$k] = $t[$k] } }
    return $o
}

function ConvertFrom-PatternZoneCfg($o, [string]$kind) {
    # Objet @{ 'h.z' = texte } de la configuration -> table ; $null des qu une cle ou un texte est refuse. $kind : 'ns'
    # (tables) ou 'n' (effectifs). Objet absent : table vide
    $r = @{}
    if ($null -eq $o) { return $r }
    if ($o -isnot [System.Management.Automation.PSCustomObject]) { return $null }
    foreach ($p in @($o.PSObject.Properties)) {
        $k = [string]$p.Name; $s = [string]$p.Value
        if ($k -notmatch '^[01]\.[0-3]$') { return $null }
        $v = if ($kind -ceq 'n') { ConvertFrom-PatternCountText $s } else { ConvertFrom-PatternNsText $s }
        if ($null -eq $v) { return $null }
        $r[$k] = $s
    }
    return $r
}

function ConvertFrom-PatternOTabCfg($o, $d) {
    # Recalages @{ '0' ; '1' } (ns) de la configuration ; $null quand celui d une tete qui a une zone ($d) est illisible
    $r = @{ '0' = 0.0; '1' = 0.0 }
    foreach ($h in '0', '1') {
        $x = $null; if ($null -ne $o) { $x = ConvertTo-FiniteOrNull $o.$h }
        if ($null -ne $x) { $r[$h] = [double]$x } elseif (@($d.Keys | Where-Object { ([string]$_).StartsWith("$h.") }).Count -gt 0) { return $null }
    }
    return $r
}

function ConvertTo-PatternCfg($e) {
    # Entree du magasin -> objet de la configuration
    $o = [ordered]@{ v = 1; at = [string]$e.At; date = [string]$e.Date; image = [string]$e.Image; calc = [string]$e.Calc; rule = [string]$e.Rule
                     xKey = (ConvertTo-PatternMapCfg $e.XKey); xDate = (ConvertTo-PatternMapCfg $e.XDate); oTab = (ConvertTo-PatternMapCfg $e.OTab)
                     r = [string]$e.R; a = [string]$e.A; b = [string]$e.B; d = (ConvertTo-PatternMapCfg $e.D); n = (ConvertTo-PatternMapCfg $e.N); p = (ConvertTo-PatternMapCfg $e.P) }
    if ($e.Base -and $e.Base.Count -gt 0) { $o['base'] = (ConvertTo-PatternMapCfg $e.Base) }
    $o['reads'] = [int]$e.Reads
    return $o
}

function ConvertFrom-PatternCfg($v) {
    # Objet de la configuration -> entree du magasin ; $null : forme d une autre version (v autre que 1), nombre de valeurs
    # faux, valeur au-dela de PatternTabMaxNs, reponse R hors de PatternRMin a PatternRMax, effectifs absents d une zone,
    # recalage illisible, ou aucune zone
    if ($null -eq $v -or $v -isnot [System.Management.Automation.PSCustomObject] -or [string]$v.v -cne '1') { return $null }
    $d = ConvertFrom-PatternZoneCfg $v.d 'ns'; $n = ConvertFrom-PatternZoneCfg $v.n 'n'; $bs = ConvertFrom-PatternZoneCfg $v.base 'ns'
    if ($null -eq $d -or $null -eq $n -or $null -eq $bs -or $d.Count -eq 0) { return $null }
    foreach ($k in @($d.Keys)) { if (-not $n.ContainsKey($k)) { return $null } }
    if ($null -eq (ConvertFrom-PatternCoefText ([string]$v.r) ([double]$script:PatternRMin) ([double]$script:PatternRMax)) -or
        $null -eq (ConvertFrom-PatternCoefText ([string]$v.a)) -or $null -eq (ConvertFrom-PatternCoefText ([string]$v.b))) { return $null }
    $ot = ConvertFrom-PatternOTabCfg $v.oTab $d
    if ($null -eq $ot) { return $null }
    $xk = @{}; $xd = @{}; foreach ($h in '0', '1') { $xk[$h] = [string]$v.xKey.$h; $xd[$h] = [string]$v.xDate.$h }
    $p = @{}; foreach ($k in @($d.Keys)) { $p[$k] = [int](Get-ConfigDouble $v.p.$k 0) }
    return @{ V = 1; At = [string]$v.at; Date = [string]$v.date; Image = [string]$v.image; Calc = [string]$v.calc; Rule = [string]$v.rule; XKey = $xk; XDate = $xd; OTab = $ot
              R = [string]$v.r; A = [string]$v.a; B = [string]$v.b; D = $d; N = $n; P = $p; Base = $bs; Reads = [int](Get-ConfigDouble $v.reads 1) }
}

function Export-PatternTables {
    # Bloc write.patternTables : « source>cible|famille » -> table, cles triees ; ecrit seulement avec une entree
    # (Save-Config) ; une version anterieure l ignore, et le perd si elle enregistre
    $o = [ordered]@{}
    if ($null -eq $script:PatternTables) { return $o }
    foreach ($k in @($script:PatternTables.Keys | Sort-Object)) { $e = $script:PatternTables[$k]; if ($e) { $o[[string]$k] = ConvertTo-PatternCfg $e } }
    return $o
}

function Import-PatternTables($o) {
    # Bloc write.patternTables -> $script:PatternTables (vide d abord) ; entree refusee (ConvertFrom-PatternCfg) ou cle
    # illisible : ignoree et comptee. Rend @{ N ; Bad }
    $script:PatternTables = @{}
    $n = 0; $bad = 0
    if ($null -eq $o -or $o -is [array] -or $o -is [string] -or $o -is [ValueType]) { return @{ N = 0; Bad = 0 } }
    foreach ($p in @($o.PSObject.Properties)) {
        $k = [string]$p.Name; $e = $null
        try { if ($k -match '^[^>|]+>[^>|]+\|(std|long)$') { $e = ConvertFrom-PatternCfg $p.Value } } catch { $e = $null }
        if ($e) { $script:PatternTables[$k] = $e; $n++ } else { $bad++ }
    }
    return @{ N = $n; Bad = $bad }
}

# --- Champ Pat de la memoire d une ecriture (172) ------------------------------------------------------------------
function New-PatternWriteMem($kl, [double]$q = 0, $tab = $null, $w = $null, $dir = $null, $base = $null) {
    # Champ Pat d une ecriture lente pour un lecteur cible, reglage coche. $kl : @{ 0 ; 1 }, facteur de la disquette mesure
    # sur elle pour cette tete (Test-TargetRecalKLearn, 172) : seule une telle tete apprendra la table.
    #  - ecriture avec table ($q > 0, part appliquee) : @{ Q ; D ; R ; A ; B ; OTab ; W ; KL ; Dir } : valeurs de la table
    #    employee ($tab : @{ 0 ; 1 } -> Get-PatternTable ou $null), profils de dose des pistes a table ($w : @{ 0 ; 1 }) et
    #    pistes ecrites depuis l image ($dir, cles 'c.h') : valeurs, pas un renvoi, car le magasin peut changer avant la mesure ;
    #  - ecriture sans table ($q = 0, premier apprentissage) : @{ Q = 0 ; KL ; Base } ($base : table vue par le lecteur qui
    #    ecrit, 'h.z' -> texte ; vide tant que le controle ne l a pas calculee)
    $k2 = @{}; foreach ($h in 0, 1) { $k2["$h"] = [bool]($kl -and ($kl[$h] -eq $true -or $kl["$h"] -eq $true)) }
    if (-not ($q -gt 0)) { $bs = @{}; if ($base) { foreach ($z in @($base.Keys)) { $bs[[string]$z] = [string]$base[$z] } }; return @{ Q = 0.0; KL = $k2; Base = $bs } }
    $d = @{}; $o2 = @{}; $w2 = @{}; $cf = @{ R = @($script:PatternR[0], $script:PatternR[1]); A = @($script:PatternA[0], $script:PatternA[1]); B = @($script:PatternB[0], $script:PatternB[1]) }
    foreach ($h in 0, 1) {
        $t = $null; if ($tab) { $t = $tab[$h]; if ($null -eq $t) { $t = $tab["$h"] } }
        $o2["$h"] = 0.0; $w2["$h"] = ''
        if ($w) { $w2["$h"] = [string]$(if ($null -ne $w[$h]) { $w[$h] } else { $w["$h"] }) }
        if ($null -eq $t) { continue }
        $o2["$h"] = [double]$t.OTab
        foreach ($n in 'R', 'A', 'B') { $cf[$n][$h] = $t[$n] }
        foreach ($z in 0..3) { if ($t.Has[$z]) { $d["$h.$z"] = ConvertTo-PatternNsText $t.D[$z] } }
    }
    if ($d.Count -eq 0) { throw (T 'écriture notée avec la table par motif, sans table') }
    return @{ Q = $q; D = $d; R = (ConvertTo-PatternCoefText $cf.R); A = (ConvertTo-PatternCoefText $cf.A); B = (ConvertTo-PatternCoefText $cf.B); OTab = $o2; W = $w2; KL = $k2
              Dir = [string[]]@(@($dir) | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
}

function Get-PatternWriteTab($pat, [int]$h) {
    # Table employee par une ecriture (champ Pat) pour la tete $h, forme de New-PatternTab ; $null : ecriture sans table
    if (-not $pat -or -not ([double]$pat.Q -gt 0)) { return $null }
    return (New-PatternTab $pat $h)
}

function ConvertTo-PatternMemCfg($p) {
    # Champ Pat -> objet de la configuration (ConvertTo-TargetWriteMemCfg, 172)
    $o = [ordered]@{ q = [double]$p.Q; kl = (ConvertTo-PatternMapCfg $p.KL) }
    if ([double]$p.Q -gt 0) {
        $o['d'] = (ConvertTo-PatternMapCfg $p.D); $o['r'] = [string]$p.R; $o['a'] = [string]$p.A; $o['b'] = [string]$p.B
        $o['w'] = (ConvertTo-PatternMapCfg $p.W); $o['oTab'] = (ConvertTo-PatternMapCfg $p.OTab); $o['dir'] = @(@($p.Dir) | Where-Object { $_ } | ForEach-Object { [string]$_ })
    } elseif ($p.Base -and $p.Base.Count -gt 0) { $o['base'] = (ConvertTo-PatternMapCfg $p.Base) }
    return $o
}

function ConvertFrom-PatternMemCfg($v) {
    # Objet de la configuration -> champ Pat ; $null : illisible (memes refus que ConvertFrom-PatternCfg)
    if ($null -eq $v -or $v -isnot [System.Management.Automation.PSCustomObject]) { return $null }
    $q = ConvertTo-FiniteOrNull $v.q
    if ($null -eq $q -or $q -lt 0 -or $q -gt 1 -or $null -eq $v.kl) { return $null }
    $kl = @{}; foreach ($h in '0', '1') { $kl[$h] = ($v.kl.$h -eq $true) }
    if ($q -eq 0) {
        $bs = ConvertFrom-PatternZoneCfg $v.base 'ns'; if ($null -eq $bs) { $bs = @{} }
        return @{ Q = 0.0; KL = $kl; Base = $bs }
    }
    $d = ConvertFrom-PatternZoneCfg $v.d 'ns'
    if ($null -eq $d -or $d.Count -eq 0) { return $null }
    if ($null -eq (ConvertFrom-PatternCoefText ([string]$v.r) ([double]$script:PatternRMin) ([double]$script:PatternRMax)) -or
        $null -eq (ConvertFrom-PatternCoefText ([string]$v.a)) -or $null -eq (ConvertFrom-PatternCoefText ([string]$v.b))) { return $null }
    $ot = ConvertFrom-PatternOTabCfg $v.oTab $d
    if ($null -eq $ot) { return $null }
    $w = @{}; foreach ($h in '0', '1') { $w[$h] = [string]$v.w.$h }
    return @{ Q = [double]$q; D = $d; R = [string]$v.r; A = [string]$v.a; B = [string]$v.b; OTab = $ot; W = $w; KL = $kl
              Dir = [string[]]@(@($v.dir) | Where-Object { $null -ne $_ -and [string]$_ -match '^\d+\.[01]$' } | ForEach-Object { [string]$_ }) }
}

function Get-PatternMemState($mem) {
    # Ce qu une mesure par le lecteur cible pourra apprendre d une ecriture dont la memoire porte Pat : @{ Learn (une tete au
    # moins a son facteur mesure sur la disquette, et la disquette a une empreinte : sans elle, elle ne serait pas reconnue) ;
    # Fp ; Miss (tetes ecrites sans facteur mesure, triees) }
    $hs = @($mem.H.Keys | ForEach-Object { [string]$_ } | Sort-Object)
    $miss = @($hs | Where-Object { $mem.Pat.KL[$_] -ne $true })
    $fp = (@($mem.Fp | Where-Object { $_ }).Count -gt 0)
    return @{ Learn = ($fp -and $miss.Count -lt $hs.Count); Fp = $fp; Miss = $miss }
}

# --- Apprentissage par une mesure du lecteur cible (onglet Qualite) --------------------------------------------------
function Get-PatternZone([int]$c) {
    # Zone (0 a 3, PatternZones, 040) du cylindre $c ; -1 : cylindre 0 ou au-dela de 79, sans table
    for ($z = 0; $z -lt $script:PatternZones.Count; $z++) { if ($c -ge [int]$script:PatternZones[$z][0] -and $c -le [int]$script:PatternZones[$z][1]) { return $z } }
    return -1
}

function Get-PatternTrackTable($s) {
    # Table d une piste relue ($s : ScpPattern.Sums) : deplacements mesures, moins le deplacement obtenu de l ecriture
    # (table et dose en plus : Ob/C), moyenne ponderee nulle : ce qu une ecriture sans table aurait donne. @{ D ; N }
    $d = [ScpPattern]::Fit($s.N, $s.S); $t = 0.0; $n = 0.0
    for ($i = 0; $i -lt 27; $i++) { if ($s.C[$i] -gt 0) { $d[$i] -= $s.Ob[$i] / $s.C[$i]; $t += $s.C[$i] * $d[$i]; $n += $s.C[$i] } }
    if ($n -gt 0) { for ($i = 0; $i -lt 27; $i++) { $d[$i] -= $t / $n } }
    return @{ D = [double[]]$d; N = [long[]]$s.C }
}

function Merge-PatternTracks($list) {
    # Table d une tete et d une zone : moyenne par classe de ses pistes (Get-PatternTrackTable). @{ D ; N (intervalles de
    # tous les tours) ; P (pistes) } ; une classe sans intervalle n a pas de valeur utile dans D
    $l = @($list); $dd = New-Object 'double[][]' $l.Count; $nn = New-Object 'long[][]' $l.Count; $nt = New-Object 'long[]' 27
    for ($p = 0; $p -lt $l.Count; $p++) { $dd[$p] = $l[$p].D; $nn[$p] = $l[$p].N; for ($i = 0; $i -lt 27; $i++) { $nt[$i] += $l[$p].N[$i] } }
    return @{ D = [ScpPattern]::Merge($dd, $nn); N = $nt; P = $l.Count }
}

function Get-PatternHeadUpdate($meas, $old) {
    # Mise a jour des zones d une tete : $meas, zone -> Merge-PatternTracks (zones assez mesurees) ; $old, table encore
    # valable de cette tete (New-PatternTab) ou $null. Remplacement entier : classe de PatternMinCls intervalles au moins,
    # valeur mesuree, a PatternStepNs au plus de l ancienne quand il y en a une ; sinon, ou au-dela de PatternTabMaxNs (que la
    # configuration refuserait), ancienne valeur ; sinon celle de la zone voisine (la plus proche, puis la plus basse, sans
    # reprendre une valeur elle-meme empruntee) ; sinon NaN (classe non deplacee). Zones non mesurees : jamais rendues.
    # Rend @{ D = zone -> double[27] ; Max (plus grand changement, ns ; sans ancienne valeur : depuis 0) }
    $min = [long]$script:PatternMinCls; $st = [double]$script:PatternStepNs; $mx = [double]$script:PatternTabMaxNs
    $was = @{}; if ($old) { foreach ($z in 0..3) { if ($old.Has[$z]) { $was[$z] = $old.D[$z] } } }
    $now = @{}
    foreach ($z in @($meas.Keys)) {
        $v = New-Object 'double[]' 27
        for ($i = 0; $i -lt 27; $i++) {
            $o = [double]::NaN; if ($was.ContainsKey($z)) { $o = [double]$was[$z][$i] }
            $x = [double]$meas[$z].D[$i]
            if ($meas[$z].N[$i] -ge $min -and [math]::Abs($x) -le $mx) {
                if (-not [double]::IsNaN($o)) { $x = [math]::Max($o - $st, [math]::Min($o + $st, $x)) }
                $v[$i] = $x
            } else { $v[$i] = $o }
        }
        $now[$z] = $v
    }
    $src = @{}; foreach ($z in 0..3) { if ($now.ContainsKey($z)) { $src[$z] = $now[$z] } elseif ($was.ContainsKey($z)) { $src[$z] = $was[$z] } }
    $r = @{ D = @{}; Max = 0.0 }
    foreach ($z in @($now.Keys)) {
        $near = @($src.Keys | Where-Object { $_ -ne $z } | Sort-Object @{ Expression = { [math]::Abs($_ - $z) } }, @{ Expression = { $_ } })
        $v = [double[]]$now[$z].Clone(); $any = $false
        for ($i = 0; $i -lt 27; $i++) {
            if ([double]::IsNaN($v[$i])) { foreach ($q in $near) { if (-not [double]::IsNaN($src[$q][$i])) { $v[$i] = $src[$q][$i]; break } } }
            if ([double]::IsNaN($v[$i])) { continue }
            $any = $true; $o = 0.0
            if ($was.ContainsKey($z) -and -not [double]::IsNaN($was[$z][$i])) { $o = [double]$was[$z][$i] }
            $r.Max = [math]::Max($r.Max, [math]::Abs($v[$i] - $o))
        }
        if ($any) { $r.D[$z] = $v }
    }
    return $r
}

function Get-PatternLearnWhy($wm, $amk, $at) {
    # Raison qui empeche toute la mesure d apprendre la table ; '' sinon. $wm : Get-TargetWriteMemoryFor (memoire avec Pat) ;
    # $amk : cle 'c.h' -> metriques de la mesure ; $at : heure de la mesure. Empreinte exigee (aucune fenetre a confirmer ;
    # elle prouve le meme contenu, pas la meme disquette : une autre copie de la meme image serait admise, le journal le dit) ;
    # regle de la courbe ecrite, calcul et courbe croisee de l ecriture encore ceux d aujourd hui, pour chaque tete qui
    # pourrait apprendre ; meme famille ; mesure posterieure a l ecriture
    if ([string]$wm.Disk -cne 'same') { return (T 'disquette non reconnue') }
    $mem = $wm.Mem
    $chg = ($mem.OldRule -eq $true -or [string]$mem.Calc -cne [string]$script:CalibCalc -or [string]$mem.Rule -cne [string]$script:TargetRule)
    foreach ($h in @($mem.H.Keys)) { if ($mem.Pat.KL["$h"] -eq $true -and -not (Get-PatternCurveKey $mem $wm.Src $wm.Tgt "$h")) { $chg = $true } }
    if ($chg) { return (T "table ou courbe changée depuis l'écriture") }
    $rf = Get-TargetReadFamily $amk
    if ([string]$rf.Fam -cne [string]$mem.Fam) { return ((T "famille de la relecture : {0} (cellule médiane {1} ns), celle de l'écriture : {2}") -f $(if ($rf.Fam) { Get-CalibFamilyName $rf.Fam } else { '-' }), (Format-UiNum ([double]$rf.Cell) '0'), (Get-CalibFamilyName ([string]$mem.Fam))) }
    $wd = ConvertTo-RecalDate ([string]$mem.At)
    if ($null -ne $at -and $wd -ne [datetime]::MinValue -and ([datetime]$at) -lt $wd) { return ((T "relecture antérieure à l'écriture du {0}") -f "$($mem.Date)") }
    return ''
}

function Get-PatternCurveKey($mem, [string]$src, [string]$tgt, [string]$lk) {
    # Cle de la courbe croisee employee par l ecriture pour la tete $lk, si c est encore celle qu une ecriture emploie
    # aujourd hui (Get-PatternCurve : meme cle, meme date) ; '' sinon. Memoire sans cle : la date suffit
    $hm = $mem.H[$lk]
    if (-not $hm -or -not [string]$hm.XDate) { return '' }
    $cv = Get-PatternCurve $src $tgt ([string]$mem.Fam) ([int]$hm.Phys)
    if (-not $cv -or [string]$cv.Date -cne [string]$hm.XDate) { return '' }
    if ([string]$hm.XKey -and [string]$hm.XKey -cne [string]$cv.Key) { return '' }
    return [string]$cv.Key
}

function Get-PatternTrackDose($mem, [int]$h, [int]$c, $tab) {
    # Ce que l ecriture a ajoute a la piste $c.$h au-dela de la dose du recalage OTab : @{ T (table, double[27] ou $null) ; Q ;
    # X (dose en plus, ns) } ; $null : inconnu, piste ecartee. $tab : table employee pour cette tete (Get-PatternWriteTab) ou
    # $null. Tete ecrite sans table : correction de zone du cylindre (ZoneDz), 0 hors zone. Tete ecrite avec : table et part Q ;
    # piste ecrite depuis l image (Pat.Dir) : aucune table, mais la dose de l ecriture directe moins celle des pistes a table
    $hm = $mem.H["$h"]
    if (-not $tab) {
        $zn = $false; foreach ($q in @($hm.Zones)) { if ($null -ne $q -and [int]$q -eq $c) { $zn = $true } }
        if (-not $zn) { return @{ T = $null; Q = 0.0; X = 0.0 } }
        if ($hm.ZoneDz) { foreach ($q in @($hm.ZoneDz.Keys)) { if ([int]$q -eq $c) { return @{ T = $null; Q = 0.0; X = [double]$hm.ZoneDz[$q] } } } }
        return $null
    }
    if (@($mem.Pat.Dir) -notcontains "$c.$h") { return @{ T = [double[]]$tab.D[(Get-PatternZone $c)]; Q = [double]$mem.Pat.Q; X = 0.0 } }
    $wt = [string]$mem.Pat.W["$h"]
    if (-not $wt -or -not [string]$hm.W) { return $null }
    return @{ T = $null; Q = 0.0; X = [double]((Get-SpecValue ([string]$hm.W) $c) - (Get-SpecValue $wt $c)) }
}

function Get-PatternLearn($mem, [string]$src, [string]$tgt, $amk, [string]$path) {
    # Entree du magasin apprise sur une mesure admise (Get-PatternLearnWhy), sans rien changer : @{ Why ('' : apprise) ; Entry ;
    # Zones ; Tracks ; Max }. Pistes ecartees d office : hors zones (cylindre 0, au-dela de 79), protegees, a dose adaptee a
    # leur longueur, zone corrigee sans correction connue, moins de PatternMin34 intervalles de 3 ou de 4 cellules. Les autres :
    # saines (niveau 0, sans erreur ni zone instable), PatternMaxBad autres au plus sur toute la disquette. Seules les tetes
    # dont le facteur a ete mesure sur la disquette apprennent (Pat.KL). Zone : PatternMinTracks pistes, tete :
    # PatternMinTracksHead ; sinon inchangee
    $r = @{ Why = ''; Entry = $null; Zones = 0; Tracks = 0; Max = 0.0 }
    $data = Get-TargetWriteScpBytes $path
    $skip = @{}; foreach ($k in @($mem.Prot) + @($mem.Mix)) { if ($k) { $skip[[string]$k] = $true } }
    $old = Get-PatternEntry $src $tgt ([string]$mem.Fam)
    $keep = [bool]($old -and [string]$old.Calc -ceq [string]$script:CalibCalc -and [string]$old.Rule -ceq [string]$script:TargetRule)
    # Reponse du lecteur : celle de la table en place, de l ecriture, sinon celle livree (040) ; jamais reapprise
    $cf = if ($keep) { @{ R = $old.R; A = $old.A; B = $old.B } } elseif ([double]$mem.Pat.Q -gt 0) { @{ R = $mem.Pat.R; A = $mem.Pat.A; B = $mem.Pat.B } }
          else { @{ R = (ConvertTo-PatternCoefText $script:PatternR); A = (ConvertTo-PatternCoefText $script:PatternA); B = (ConvertTo-PatternCoefText $script:PatternB) } }
    $rr = ConvertFrom-PatternCoefText ([string]$cf.R); $ra = ConvertFrom-PatternCoefText ([string]$cf.A); $rb = ConvertFrom-PatternCoefText ([string]$cf.B)
    $tab = @{}; $good = @(); $bad = 0
    foreach ($h in 0, 1) { $tab[$h] = Get-PatternWriteTab $mem.Pat $h }
    $keys = Sort-TrackKeys @($amk.Keys)
    foreach ($k in $keys) {
        $pp = @([string]$k -split '\.')
        if ($pp.Count -ne 2 -or $skip.ContainsKey([string]$k) -or -not $mem.H.ContainsKey([string]$pp[1])) { continue }
        $c = [int]$pp[0]; $h = [int]$pp[1]; $m = $amk[$k]
        if ((Get-PatternZone $c) -lt 0) { continue }
        $w = Get-PatternTrackDose $mem $h $c $tab[$h]
        if ($null -eq $w) { continue }
        if ($m -and -not $m.Bad -and [int]$m.Level -eq 0 -and -not $m.Weak -and [double]$m.Ooc -eq 0) { $good += , @{ C = $c; H = $h; W = $w }; continue }
        # Piste non saine : comptee, sauf si elle porte trop peu d intervalles de 3 ou de 4 cellules pour servir de toute facon
        if ($m -and -not $m.Bad -and -not $m.NoSignal) { $s = [ScpPattern]::Sums((Read-ScpTrackFlux '' (2 * $c + $h) $data), $null, $null, $null, $null, 0, 0); if (-not $s.Why -and $s.Min34 -lt [int]$script:PatternMin34) { continue } }
        $bad++
    }
    if ($bad -gt [int]$script:PatternMaxBad) { $r.Why = (T '{0} piste(s) non saine(s), {1} au plus') -f "$bad", "$([int]$script:PatternMaxBad)"; return $r }
    $byZ = @{}; $nh = @{ 0 = 0; 1 = 0 }
    foreach ($g in $good) {
        $h = $g.H; $w = $g.W
        if ($mem.Pat.KL["$h"] -ne $true) { continue }
        $r1 = $rr[$h]; $a1 = $ra[$h]; $b1 = $rb[$h]; if ($tab[$h]) { $r1 = $tab[$h].R; $a1 = $tab[$h].A; $b1 = $tab[$h].B }
        $s = [ScpPattern]::Sums((Read-ScpTrackFlux '' (2 * $g.C + $h) $data), $w.T, $r1, $a1, $b1, $w.Q, $w.X)
        if ($s.Why -or $s.Min34 -lt [int]$script:PatternMin34) { continue }
        $zk = "$h.$(Get-PatternZone $g.C)"; if (-not $byZ.ContainsKey($zk)) { $byZ[$zk] = New-Object 'System.Collections.Generic.List[object]' }
        $byZ[$zk].Add((Get-PatternTrackTable $s)); $nh[$h]++
    }
    # Entree nouvelle : celle en place, recopiee, si elle vaut encore ; les zones d une tete qui ne valait plus (courbe croisee
    # changee) ne sont jamais gardees sous la nouvelle courbe
    $e = @{ V = 1; At = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture); Date = [string]$mem.Date; Image = [string]$mem.Image; Calc = [string]$script:CalibCalc; Rule = [string]$script:TargetRule
            XKey = @{ '0' = ''; '1' = '' }; XDate = @{ '0' = ''; '1' = '' }; OTab = @{ '0' = 0.0; '1' = 0.0 }; R = [string]$cf.R; A = [string]$cf.A; B = [string]$cf.B; D = @{}; N = @{}; P = @{}; Base = @{}; Reads = 1 }
    if ($keep) { foreach ($n in 'XKey', 'XDate', 'OTab', 'D', 'N', 'P', 'Base') { if ($old[$n]) { foreach ($k in @($old[$n].Keys)) { $e[$n][[string]$k] = $old[$n][$k] } } }; $e.Reads = 1 + [int]$old.Reads }
    foreach ($h in 0, 1) {
        if ($nh[$h] -lt [int]$script:PatternMinTracksHead) { continue }
        $meas = @{}
        foreach ($z in 0..3) { $l = $byZ["$h.$z"]; if ($l -and $l.Count -ge [int]$script:PatternMinTracks) { $meas[$z] = Merge-PatternTracks $l.ToArray() } }
        $o = $null; if ($keep -and (Test-PatternValid $old $src $tgt ([string]$mem.Fam) $h)) { $o = New-PatternTab $old $h }
        $u = Get-PatternHeadUpdate $meas $o
        if ($u.D.Count -eq 0) { continue }
        # Recalage de l ecriture mesuree : la dose des ecritures suivantes le garde (la table a ete mesuree au-dessus de lui).
        # S il change de 1 ns ou plus, les zones non mesurees, apprises au-dessus de l ancien, sont retirees (elles repassent en
        # ecriture directe) ; une classe trop peu vue d une zone mesuree garde sa valeur, a l ecart des deux recalages pres
        $ot = if ($tab[$h]) { [double]$tab[$h].OTab } else { [double]$mem.H["$h"].O }
        $mv = [bool]($o -and [math]::Abs($ot - [double]$o.OTab) -ge 1)
        foreach ($z in 0..3) { if (-not $o -or ($mv -and -not $u.D.ContainsKey($z))) { foreach ($n in 'D', 'N', 'P', 'Base') { $e[$n].Remove("$h.$z") } } }
        foreach ($z in @($u.D.Keys)) { $e.D["$h.$z"] = ConvertTo-PatternNsText $u.D[$z]; $e.N["$h.$z"] = ConvertTo-PatternCountText $meas[$z].N; $e.P["$h.$z"] = [int]$meas[$z].P; $r.Zones++; $r.Tracks += [int]$meas[$z].P }
        if ($mem.Pat.Base) { foreach ($k in @($mem.Pat.Base.Keys)) { if (([string]$k).StartsWith("$h.") -and -not $e.Base.ContainsKey([string]$k)) { $e.Base[[string]$k] = [string]$mem.Pat.Base[$k] } } }
        $e.OTab["$h"] = $ot
        $e.XKey["$h"] = Get-PatternCurveKey $mem $src $tgt "$h"; $e.XDate["$h"] = [string]$mem.H["$h"].XDate
        $r.Max = [math]::Max($r.Max, [double]$u.Max)
    }
    if ($r.Zones -gt 0) { $r.Entry = $e; return $r }
    # Zone assez fournie sur une tete qui ne l est pas : c est le compte de la tete qui manque
    $zOk = @($byZ.Keys | Where-Object { $byZ[$_].Count -ge [int]$script:PatternMinTracks }).Count
    $r.Why = if ($zOk -gt 0) { (T 'trop peu de pistes saines par tête (il en faut {0})') -f "$([int]$script:PatternMinTracksHead)" } else { (T 'trop peu de pistes saines par zone (il en faut {0})') -f "$([int]$script:PatternMinTracks)" }
    return $r
}

function Invoke-PatternLearn($res, $amk, [string]$path = '') {
    # Fin d une mesure de l onglet Qualite (Invoke-AlignAnalysis, 190), avant la proposition du recalage : reglage coche,
    # mesure simple par le lecteur cible d une disquette ecrite pour lui et reconnue par son empreinte : table du couple
    # apprise ou remise a jour (Get-PatternLearn), une ligne de journal, configuration enregistree. Refus : une ligne qui dit
    # pourquoi ; tete sans facteur mesure sur la disquette : une ligne par tete. Rien au journal, rien de calcule quand
    # l ecriture a ete faite reglage decoche (memoire sans Pat), pendant une mesure continue ou sans ecriture en memoire.
    # Une erreur est dite au journal et laisse la suite de la mesure se faire. $amk : cle 'c.h' -> metriques ; $path : SCP de
    # la mesure. Rend 'off', 'none', 'refused' ou 'stored'
    if (-not (Test-PatternOn)) { return 'off' }
    if (-not $res -or [string]$res.Kind -cne 'measure' -or $script:AlignLoop) { return 'none' }
    $drv = if ($res.Ctx -and $res.Ctx.Drive) { [string]$res.Ctx.Drive } else { [string]$cmbDrive.Text }
    $wm = Get-TargetWriteMemoryFor $drv $path $amk
    if (-not $wm -or -not $wm.Mem -or -not $wm.Mem.Pat -or -not $wm.Mem.Slow) { return 'none' }
    $mem = $wm.Mem; $src = [string]$wm.Src; $tgt = [string]$wm.Tgt
    try {
        $why = Get-PatternLearnWhy $wm $amk $res.At
        if (-not $why) {
            $miss = @((Get-PatternMemState $mem).Miss)
            foreach ($lk in $miss) { Append-Log ((T 'Table par motif, tête {0} non apprise : facteur de la disquette non mesuré sur elle.') -f $lk) }
            if ($miss.Count -ge $mem.H.Count) { return 'refused' }
            $r = Get-PatternLearn $mem $src $tgt $amk $path
            $why = [string]$r.Why
        }
        if ($why) { Append-Log ((T 'Table par motif {0} → {1} non apprise : {2}.') -f $src, $tgt, $why); return 'refused' }
        if ($null -eq $script:PatternTables) { $script:PatternTables = @{} }
        $script:PatternTables[(Get-PatternKey $src $tgt ([string]$mem.Fam))] = $r.Entry
        Append-Log ((T "Table par motif {0} → {1} ({2}) apprise sur une disquette reconnue à son contenu (écriture du {3}) : {4} zone(s), {5} pistes, changement maximal {6} ns. Elle servira aux prochaines écritures soignées pour le lecteur {1}.") -f $src, $tgt, (Get-CalibFamilyName ([string]$mem.Fam)), "$($mem.Date)", "$($r.Zones)", "$($r.Tracks)", (Format-UiNum ([double]$r.Max) '0.0'))
        [void](Save-Config)
        return 'stored'
    } catch { Append-Log ((T 'Table par motif {0} → {1} non apprise : {2}.') -f $src, $tgt, ([string]$_.Exception.Message).TrimEnd('.', ' ')); return 'refused' }
}
