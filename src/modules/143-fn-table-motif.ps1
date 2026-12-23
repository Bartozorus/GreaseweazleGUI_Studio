# ============================== FONCTIONS : TABLE PAR MOTIF (LECTEUR CIBLE) ==================================
# 12.15 rc3 : ecriture soignee d une image IPF pour un lecteur cible : chaque transition est deplacee selon ses voisines,
# d apres une table apprise quand le lecteur cible mesure une disquette ecrite pour lui (calcul : ScpPattern, 030 ;
# constantes Pattern*, 040 ; reglage patternTable, decoche par defaut). Ce module tient le magasin des tables, leur forme
# dans la configuration, le champ Pat de la memoire d une ecriture (New-TargetWriteMemory, 172) et l apprentissage par une
# mesure du lecteur cible (Invoke-PatternLearn, appele par Invoke-AlignAnalysis, 190), et prepare l ecriture avec la table
# (Get-PatternPlan, appele par Start-ImageWrite, 140) : tri des pistes, flux prepare, fichiers temporaires motif-*. Interface :
# annonce avant l ecriture (Test-PatternLikely, Get-PatternSig : 145 et 147), ligne « Table apprise » de la page
# « Parametres » (Get-PatternStateText, Invoke-PatternForget : 148).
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

# --- Page « Parametres » (148) : ligne « Table apprise » ---------------------------------------------------------
function Get-PatternStateText([string]$src, [string]$tgt) {
    # Etat des tables du couple source>cible : une ligne par famille apprise (zones des tetes qui valent encore, date de
    # l apprentissage, ou « ne vaut plus ») ; « aucune » sans table ou sans lecteur cible
    $l = @()
    if ($src -and $tgt) {
        foreach ($f in 'std', 'long') {
            $e = Get-PatternEntry $src $tgt $f
            if (-not $e) { continue }
            $n = 0
            foreach ($h in 0, 1) { $t = Get-PatternTable $src $tgt $f $h; if ($t) { $n += @($t.Has | Where-Object { $_ }).Count } }
            if ($n -eq 0) { $l += ((T '{0} → {1} : {2}, {3}') -f $src, $tgt, (Get-CalibFamilyName $f), (T 'ne vaut plus')); continue }
            $d = [string]$e.At; if ($d -match '^(\d{4})-(\d\d)-(\d\d)') { $d = "$($Matches[3])/$($Matches[2])/$($Matches[1])" }
            $l += ((T '{0} → {1} : {2}, {3} zone(s), apprise le {4}') -f $src, $tgt, (Get-CalibFamilyName $f), "$n", $d)
        }
    }
    if ($l.Count -eq 0) { return (T 'aucune') }
    return ($l -join "`n")
}

function Test-PatternStored([string]$src, [string]$tgt) {
    # Une table au moins, valable ou non, pour le couple : bouton « Oublier… » actif
    if (-not $src -or -not $tgt) { return $false }
    return [bool]((Get-PatternEntry $src $tgt 'std') -or (Get-PatternEntry $src $tgt 'long'))
}

function Invoke-PatternForget([string]$src, [string]$tgt) {
    # Bouton « Oublier… » : refus pendant une operation (Get-DriveEditRefusal, 112), confirmation (retrait definitif), tables
    # des deux familles retirees, une ligne de journal, configuration enregistree, « Ce qui va se passer » de l onglet
    # Ecriture refait. Rend le nombre de tables retirees
    if (-not (Test-PatternStored $src $tgt)) { return 0 }
    $why = [string](Get-DriveEditRefusal)
    if ($why) { [void](Show-AppMessage $why (T 'Table par motif') 'OK' 'Information'); return 0 }
    $go = [bool](Show-AppConfirm -Title (T 'Table par motif') -Heading ((T 'Oublier la table par motif {0} → {1} ?') -f $src, $tgt) -Text ((T "Les écritures suivantes pour le lecteur {1} se feront sans table, jusqu'à ce qu'une autre soit apprise.") -f $src, $tgt) -GoText (T 'Oublier') -Level 'warn')
    if (-not $go) { return 0 }
    $n = [int](Remove-PatternTable $src $tgt)
    Append-Log ((T 'Table par motif {0} → {1} oubliée ({2} famille(s)).') -f $src, $tgt, "$n")
    [void](Save-Config)
    Update-WritePlanUi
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
    # Recalages @{ '0' ; '1' } (ns) de la configuration ; $null quand celui d une tete qui a une zone ($d) est illisible, ou
    # quand l un d eux depasse TargetRecalCapNs en absolu (040) : une ecriture n en applique jamais de plus grand
    # (Get-TargetRecalNs, 172), et la dose des pistes a table le reprend tel quel
    $r = @{ '0' = 0.0; '1' = 0.0 }
    foreach ($h in '0', '1') {
        $x = $null; if ($null -ne $o) { $x = ConvertTo-FiniteOrNull $o.$h }
        if ($null -ne $x -and [math]::Abs([double]$x) -gt [double]$script:TargetRecalCapNs) { return $null }
        if ($null -ne $x) { $r[$h] = [double]$x } elseif (@($d.Keys | Where-Object { ([string]$_).StartsWith("$h.") }).Count -gt 0) { return $null }
    }
    return $r
}

function Test-PatternCoefCfg([string]$r, [string]$a, [string]$b) {
    # Reponses R, A et B d une table lue dans la configuration : 18 valeurs chacune ; R de PatternRMin a PatternRMax (040) ;
    # A et B, effets du deplacement precedent et du suivant, a PatternRMin au plus en absolu : l effet d un voisin ne depasse
    # jamais la plus petite reponse admise a son propre deplacement (valeurs livrees : 0,289 au plus)
    $m = [double]$script:PatternRMin
    return ($null -ne (ConvertFrom-PatternCoefText $r $m ([double]$script:PatternRMax)) -and $null -ne (ConvertFrom-PatternCoefText $a (-$m) $m) -and $null -ne (ConvertFrom-PatternCoefText $b (-$m) $m))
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
    # faux, valeur au-dela de PatternTabMaxNs, reponse R, A ou B hors de ses bornes (Test-PatternCoefCfg), effectifs absents
    # d une zone, recalage illisible ou au-dela de son plafond (ConvertFrom-PatternOTabCfg), ou aucune zone
    if ($null -eq $v -or $v -isnot [System.Management.Automation.PSCustomObject] -or [string]$v.v -cne '1') { return $null }
    $d = ConvertFrom-PatternZoneCfg $v.d 'ns'; $n = ConvertFrom-PatternZoneCfg $v.n 'n'; $bs = ConvertFrom-PatternZoneCfg $v.base 'ns'
    if ($null -eq $d -or $null -eq $n -or $null -eq $bs -or $d.Count -eq 0) { return $null }
    foreach ($k in @($d.Keys)) { if (-not $n.ContainsKey($k)) { return $null } }
    if (-not (Test-PatternCoefCfg ([string]$v.r) ([string]$v.a) ([string]$v.b))) { return $null }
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
    #    ecrit, 'h.z' -> texte ; vide tant que le controle ne l a pas calculee).
    # No, ajoute a la fin de l ecriture (Complete-TargetWriteMemory, 172) et seulement s il y en a : pistes des cylindres 1 a
    # 79 que gw n a pas ecrites (Get-PatternUnwritten), que la mesure n apprend pas
    # Over, de meme (etape 12g) : date de la derniere ecriture plus recente pour ce lecteur cible, de la meme image ou d une
    # image inconnue, dont la memoire n a pas d empreinte (Get-PatternLearnWhy)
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
    $no = @(@($p.No) | Where-Object { $_ }); if ($no.Count -gt 0) { $o['no'] = @($no | ForEach-Object { [string]$_ }) }
    if ([string]$p.Over) { $o['over'] = [string]$p.Over }
    return $o
}

function ConvertFrom-PatternMemCfg($v) {
    # Objet de la configuration -> champ Pat ; $null : illisible (memes refus que ConvertFrom-PatternCfg)
    if ($null -eq $v -or $v -isnot [System.Management.Automation.PSCustomObject]) { return $null }
    $q = ConvertTo-FiniteOrNull $v.q
    if ($null -eq $q -or $q -lt 0 -or $q -gt 1 -or $null -eq $v.kl) { return $null }
    $kl = @{}; foreach ($h in '0', '1') { $kl[$h] = ($v.kl.$h -eq $true) }
    # Pistes non ecrites (No) : champ absent sans elles, et dans une configuration d avant ce champ
    $no = [string[]]@(@($v.no) | Where-Object { $null -ne $_ -and [string]$_ -match '^\d+\.[01]$' } | ForEach-Object { [string]$_ })
    $ov = ''; if ([string]$v.over -match '^\d{2}/\d{2}/\d{4} \d{2}:\d{2}$') { $ov = [string]$v.over }   # Over : absent de meme
    if ($q -eq 0) {
        $bs = ConvertFrom-PatternZoneCfg $v.base 'ns'; if ($null -eq $bs) { $bs = @{} }
        $r = @{ Q = 0.0; KL = $kl; Base = $bs }; if ($no.Count -gt 0) { $r.No = $no }; if ($ov) { $r.Over = $ov }
        return $r
    }
    $d = ConvertFrom-PatternZoneCfg $v.d 'ns'
    if ($null -eq $d -or $d.Count -eq 0) { return $null }
    if (-not (Test-PatternCoefCfg ([string]$v.r) ([string]$v.a) ([string]$v.b))) { return $null }
    $ot = ConvertFrom-PatternOTabCfg $v.oTab $d
    if ($null -eq $ot) { return $null }
    $w = @{}; foreach ($h in '0', '1') { $w[$h] = [string]$v.w.$h }
    $r = @{ Q = [double]$q; D = $d; R = [string]$v.r; A = [string]$v.a; B = [string]$v.b; OTab = $ot; W = $w; KL = $kl
            Dir = [string[]]@(@($v.dir) | Where-Object { $null -ne $_ -and [string]$_ -match '^\d+\.[01]$' } | ForEach-Object { [string]$_ }) }
    if ($no.Count -gt 0) { $r.No = $no }
    if ($ov) { $r.Over = $ov }
    return $r
}

function Get-PatternUnwritten($mem, $written) {
    # Pistes des cylindres 1 a 79 des tetes de l ecriture $mem que gw n a pas dit avoir ecrites ($written : cles 'c.h' ; vide
    # ou absent : inconnu, aucune) : absentes de l image, vides, ou hors du champ Pistes. Elles portent encore ce que la
    # disquette portait avant : lues saines, elles fausseraient la table
    if ($null -eq $written -or $written.Count -eq 0) { return }
    foreach ($h in @($mem.H.Keys | ForEach-Object { [string]$_ } | Sort-Object)) { foreach ($c in 1..79) { if (-not $written.ContainsKey("$c.$h")) { "$c.$h" } } }
}

function Get-PatternSkip($mem) {
    # Pistes d une ecriture qui n apprennent jamais la table, cle 'c.h' -> vrai : protegees, a dose adaptee a leur longueur,
    # et celles que gw n a pas ecrites
    $r = @{}; foreach ($k in @($mem.Prot) + @($mem.Mix) + @($mem.Pat.No)) { if ($k) { $r[[string]$k] = $true } }
    return $r
}

function Get-PatternMemState($mem) {
    # Ce qu une mesure par le lecteur cible pourra apprendre d une ecriture dont la memoire porte Pat : @{ Learn (une tete au
    # moins peut apprendre, et la disquette a une empreinte : sans elle, elle ne serait pas reconnue) ; Fp ; Miss (tetes
    # ecrites sans facteur mesure sur la disquette, triees) ; Full (tetes au facteur mesure, mais que le controle a corrigees
    # sur trop de cylindres d une valeur inconnue de la mesure, Get-PatternTrackDose : correction de tete entiere surtout) }.
    # Une tete peut apprendre si les pistes que Get-PatternLearn retiendrait, toutes saines, suffisent : PatternMinTracksHead
    # en tout et PatternMinTracks dans une zone. Trop peu de pistes ecrites, sans correction : ni Miss, ni Full
    $hs = @($mem.H.Keys | ForEach-Object { [string]$_ } | Sort-Object)
    $miss = @($hs | Where-Object { $mem.Pat.KL[$_] -ne $true })
    $fp = (@($mem.Fp | Where-Object { $_ }).Count -gt 0)
    $skip = Get-PatternSkip $mem; $full = @(); $can = 0
    foreach ($lk in $hs) {
        if ($miss -contains $lk) { continue }
        $h = [int]$lk; $tab = Get-PatternWriteTab $mem.Pat $h; $n = New-Object int[] 4; $all = New-Object int[] 4
        foreach ($c in 1..79) {
            if ($skip.ContainsKey("$c.$lk")) { continue }
            $z = Get-PatternZone $c; $all[$z]++
            if ($null -ne (Get-PatternTrackDose $mem $h $c $tab)) { $n[$z]++ }
        }
        $ok = @(foreach ($q in $n, $all) { $s = $q | Measure-Object -Sum -Maximum; ($s.Sum -ge [int]$script:PatternMinTracksHead -and $s.Maximum -ge [int]$script:PatternMinTracks) })
        if ($ok[0]) { $can++ } elseif ($ok[1]) { $full += $lk }
    }
    return @{ Learn = ($fp -and $can -gt 0); Fp = $fp; Miss = $miss; Full = $full }
}

function Get-PatternMemLines($st) {
    # Lignes de journal des tetes qui n apprendront pas la table ($st : Get-PatternMemState), les memes a la fin de l ecriture
    # (Complete-TargetWriteMemory, 172) et a la mesure (Invoke-PatternLearn)
    foreach ($lk in @($st.Miss)) { (T 'Table par motif, tête {0} non apprise : facteur de la disquette non mesuré sur elle.') -f $lk }
    foreach ($lk in @($st.Full)) { (T "Table par motif, tête {0} non apprise : corrigée au contrôle après écriture sur toute son étendue ou presque, d'une valeur que la mesure ne sait pas retirer.") -f $lk }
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
    # $amk : cle 'c.h' -> metriques de la mesure ; $at : heure de la mesure. Empreinte exigee (elle
    # prouve le meme contenu, pas la meme disquette : une autre copie de la meme image passe ici, Confirm-PatternLearn demande) ;
    # regle de la courbe ecrite, calcul et courbe croisee de l ecriture encore ceux d aujourd hui, pour chaque tete qui
    # pourrait apprendre ; meme famille ; mesure posterieure a l ecriture. Aucune ecriture plus recente pour ce lecteur, de
    # quelque lecteur que ce soit, dont la memoire n a pas d empreinte (sans controle apres ecriture, par exemple) : elle a pu
    # reecrire cette disquette avec la meme image, et sa memoire ne peut pas dire que c est une autre. Ecriture d une autre
    # image (nom du fichier) : admise, l empreinte vient de montrer que la disquette porte encore le contenu de celle-ci
    # Etape 12g : cette memoire sans empreinte peut avoir ete remplacee depuis par celle d une troisieme ecriture
    # (Get-TargetWriteOlder, 172) : la memoire mesuree en garde la date (Pat.Over)
    if ([string]$wm.Disk -cne 'same') { return (T 'disquette non reconnue') }
    $mem = $wm.Mem; $wd = ConvertTo-RecalDate ([string]$mem.At)
    $ovT = (T "une écriture plus récente pour ce lecteur ({0}) n'a pas gardé de quoi reconnaître sa disquette : celle-ci a peut-être été réécrite depuis")
    if ([string]$mem.Pat.Over) { return ($ovT -f "$($mem.Pat.Over)") }
    foreach ($k in @($script:LastTargetWrites.Keys)) {
        $x = Split-CrossDrive ([string]$k)
        if (-not $x -or [string]$x.Tgt -cne [string]$wm.Tgt) { continue }
        $m = $script:LastTargetWrites[$k]
        foreach ($o in @(@($m) + @($m.Older))) {
            if ($o -and [string]$o.Image -and [string]$mem.Image -and [string]$o.Image -ine [string]$mem.Image) { continue }
            if ($o -and @($o.Fp | Where-Object { $_ }).Count -eq 0 -and (ConvertTo-RecalDate ([string]$o.At)) -gt $wd) { return ($ovT -f "$($o.Date)") }
        }
    }
    $chg = ($mem.OldRule -eq $true -or [string]$mem.Calc -cne [string]$script:CalibCalc -or [string]$mem.Rule -cne [string]$script:TargetRule)
    foreach ($h in @($mem.H.Keys)) { if ($mem.Pat.KL["$h"] -eq $true -and -not (Get-PatternCurveKey $mem $wm.Src $wm.Tgt "$h")) { $chg = $true } }
    if ($chg) { return (T "table ou courbe changée depuis l'écriture") }
    $rf = Get-TargetReadFamily $amk
    if ([string]$rf.Fam -cne [string]$mem.Fam) { return ((T "famille de la relecture : {0} (cellule médiane {1} ns), celle de l'écriture : {2}") -f $(if ($rf.Fam) { Get-CalibFamilyName $rf.Fam } else { '-' }), (Format-UiNum ([double]$rf.Cell) '0'), (Get-CalibFamilyName ([string]$mem.Fam))) }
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
    # leur longueur, que gw n a pas ecrites (Get-PatternSkip), zone corrigee sans correction connue, moins de PatternMin34 intervalles de 3 ou de 4 cellules. Les autres :
    # saines (niveau 0, sans erreur ni zone instable), PatternMaxBad autres au plus sur toute la disquette. Seules les tetes
    # dont le facteur a ete mesure sur la disquette apprennent (Pat.KL). Zone : PatternMinTracks pistes, tete :
    # PatternMinTracksHead ; sinon inchangee
    $r = @{ Why = ''; Entry = $null; Zones = 0; Tracks = 0; Max = 0.0 }
    $data = Get-TargetWriteScpBytes $path
    $skip = Get-PatternSkip $mem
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

function Confirm-PatternLearn($mem, [string]$src, [string]$tgt) {
    # Confirmation avant d enregistrer une table apprise ou mise a jour (modele : Invoke-TargetRecalOffer, 172) : l empreinte
    # reconnait un contenu, pas une disquette : une autre copie de la meme image passerait, comme la meme disquette reecrite
    # depuis par un autre moyen. Vrai pour « Apprendre » seulement
    $t = ((T "Le lecteur {0} a mesuré une disquette au contenu de celle que le lecteur {1} a écrite pour lui.`n`nCouple de lecteurs : {1} → {0}`nImage : « {2} »`nÉcriture gardée en mémoire : {3}") -f $tgt, $src, "$($mem.Image)", "$($mem.Date)") + "`n`n" +
         (T "Confirmez seulement si la disquette mesurée est bien celle de cette écriture et n'a pas été réécrite depuis : une autre disquette du même contenu, ou une réécriture, donnerait une table fausse.")
    return [bool](Show-AppConfirm -Title (T 'Table par motif') -Heading (T 'Apprendre la table par motif ?') -Text $t -GoText (T 'Apprendre') -GoGlyph 'Check' -Level 'info' -Picto 'data' -AltText (T 'Ne pas apprendre'))
}

function Invoke-PatternLearn($res, $amk, [string]$path = '') {
    # Fin d une mesure de l onglet Qualite (Invoke-AlignAnalysis, 190), avant la proposition du recalage : reglage coche,
    # mesure simple par le lecteur cible d une disquette ecrite pour lui et reconnue par son empreinte : table du couple
    # apprise ou remise a jour (Get-PatternLearn), une ligne de journal, configuration enregistree. Refus : une ligne qui dit
    # pourquoi ; tete qui ne peut pas apprendre (Get-PatternMemLines) : une ligne par tete. Rien au journal, rien de calcule quand
    # l ecriture a ete faite reglage decoche (memoire sans Pat), pendant une mesure continue ou sans ecriture en memoire.
    # Une erreur est dite au journal et laisse la suite de la mesure se faire. $amk : cle 'c.h' -> metriques ; $path : SCP de
    # la mesure. Rend 'off', 'none', 'refused' ou 'stored'. Table prete : confirmation (Confirm-PatternLearn) avant de
    # l enregistrer ; refus : rien d enregistre
    if (-not (Test-PatternOn)) { return 'off' }
    if (-not $res -or [string]$res.Kind -cne 'measure' -or $script:AlignLoop) { return 'none' }
    $drv = if ($res.Ctx -and $res.Ctx.Drive) { [string]$res.Ctx.Drive } else { [string]$cmbDrive.Text }
    $wm = Get-TargetWriteMemoryFor $drv $path $amk
    if (-not $wm -or -not $wm.Mem -or -not $wm.Mem.Pat -or -not $wm.Mem.Slow) { return 'none' }
    $mem = $wm.Mem; $src = [string]$wm.Src; $tgt = [string]$wm.Tgt
    try {
        $why = Get-PatternLearnWhy $wm $amk $res.At
        if (-not $why) {
            $st = Get-PatternMemState $mem
            foreach ($l in @(Get-PatternMemLines $st)) { Append-Log $l }
            if (@($st.Miss).Count + @($st.Full).Count -ge $mem.H.Count) { return 'refused' }
            $r = Get-PatternLearn $mem $src $tgt $amk $path
            $why = [string]$r.Why
        }
        if (-not $why -and -not (Confirm-PatternLearn $mem $src $tgt)) { $why = (T 'non confirmé') }
        if ($why) { Append-Log ((T 'Table par motif {0} → {1} non apprise : {2}.') -f $src, $tgt, $why); return 'refused' }
        if ($null -eq $script:PatternTables) { $script:PatternTables = @{} }
        $script:PatternTables[(Get-PatternKey $src $tgt ([string]$mem.Fam))] = $r.Entry
        Append-Log ((T "Table par motif {0} → {1} ({2}) apprise sur une disquette reconnue à son contenu (écriture du {3}) : {4} zone(s), {5} pistes, changement maximal {6} ns. Elle servira aux prochaines écritures soignées pour le lecteur {1}.") -f $src, $tgt, (Get-CalibFamilyName ([string]$mem.Fam)), "$($mem.Date)", "$($r.Zones)", "$($r.Tracks)", (Format-UiNum ([double]$r.Max) '0.0'))
        [void](Save-Config)
        try { Update-WritePlanUi } catch { }               # affichage seul : son echec ne fait pas dire « non apprise »
        return 'stored'
    } catch { Append-Log ((T 'Table par motif {0} → {1} non apprise : {2}.') -f $src, $tgt, ([string]$_.Exception.Message).TrimEnd('.', ' ')); return 'refused' }
}

# --- Ecriture avec la table --------------------------------------------------------------------------------------
# Piste « a table » : ecrite depuis un fichier de flux prepare par l application (ScpPattern, 030), que gw ne verifie pas ;
# piste directe : ecrite par gw depuis l image, avec --precomp et sa verification, comme sans la table. $script:PatternPlan :
# plan de l ecriture en cours (ses fichiers existent), $null sinon.

function Get-PatternPath([string]$base) {
    # Premier des noms $base.scp, $base-2.scp, $base-3.scp du dossier temporaire qui se laisse supprimer ; '' : tous occupes.
    # Les suivants, restes d une ecriture precedente, sont supprimes aussi quand ils se laissent faire
    if (-not (Test-Path -LiteralPath $script:TempDir)) { [void](New-Item -ItemType Directory -Path $script:TempDir -Force) }
    $r = ''
    foreach ($n in '', '-2', '-3') {
        $p = Join-Path $script:TempDir "$base$n.scp"
        try { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force -ErrorAction Stop }; if (-not $r) { $r = $p } } catch { }
    }
    return $r
}

function Remove-PatternFiles($p = $null) {
    # Fichiers temporaires d une ecriture avec table supprimes : $p (plan ou Rep.Pat : File, Ref, Hold), sinon le plan en
    # cours ; sans plan : rien. Hold (fichier ecrit tenu ouvert) est ferme d abord. Echec : une ligne de journal, sans autre
    # effet (le nom suivant servira a la prochaine ecriture)
    if ($null -eq $p) { $p = $script:PatternPlan }
    $script:PatternPlan = $null
    if ($null -eq $p) { return }
    if ($p.Hold) { $p.Hold.Dispose() }
    foreach ($f in @([string]$p.File, [string]$p.Ref, (Join-Path $script:TempDir 'motif-ecrit.tmp'))) {
        if (-not $f) { continue }
        try { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force -ErrorAction Stop } }
        catch { Append-Log ((T 'Table par motif : fichier temporaire {0} non supprimé ({1}).') -f [System.IO.Path]::GetFileName($f), ([string]$_.Exception.Message).TrimEnd('.', ' ')) }
    }
}

function Close-PatternFiles {
    # Fermeture de la fenetre (600), gw deja arrete : fichiers de l ecriture en cours supprimes. gw tient son fichier jusqu a
    # sa fin, attendue 3 s au plus
    if (-not $script:PatternPlan) { return }
    if ($script:GwProc) { try { [void]$script:GwProc.WaitForExit(3000) } catch { } }
    Remove-PatternFiles
}

function Start-PatternConvert([string]$image, [string]$ref) {
    # gw convert de l image vers le flux de reference $ref, lance a part comme Start-ContentRef (170), sans materiel
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $script:GwExe; $psi.Arguments = "convert `"$image`" `"$ref`""; $psi.WorkingDirectory = $script:AppDir
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    return [System.Diagnostics.Process]::Start($psi)
}

function New-PatternRef([string]$image) {
    # Flux de reference de l image : @{ Path ; Why (raison de l echec, '' : fait) }. Un fichier deja la n est jamais lu :
    # supprime avant la conversion, et le fichier rendu doit dater d apres son lancement. Attente de PatternRefWaitMs au
    # plus, puis arret du seul processus lance ici
    $r = @{ Path = (Get-PatternPath 'motif-ref'); Why = '' }
    if (-not $r.Path) { $r.Why = (T 'fichier de référence occupé'); return $r }
    $t0 = (Get-Date).ToUniversalTime().AddSeconds(-2)   # pas de date de certains systemes de fichiers : 2 s
    $pr = $null
    try { $pr = Start-PatternConvert $image $r.Path } catch { $r.Why = ((T 'gw convert non lancé ({0})') -f "$($_.Exception.Message)"); return $r }
    try {
        if (-not $pr.WaitForExit([int]$script:PatternRefWaitMs)) {
            try { $pr.Kill() } catch { }
            [void]$pr.WaitForExit(5000)
            $r.Why = ((T 'gw convert non terminé après {0} s') -f "$([int]($script:PatternRefWaitMs / 1000))")
        } elseif ([int]$pr.ExitCode -ne 0) { $r.Why = ((T 'gw convert a rendu le code {0}') -f "$($pr.ExitCode)") }
        elseif (-not (Test-Path -LiteralPath $r.Path) -or [System.IO.File]::GetLastWriteTimeUtc($r.Path) -lt $t0) { $r.Why = (T 'fichier de référence absent') }
    } finally { $pr.Dispose() }
    return $r
}

function Read-PatternRef([string]$path) {
    # Flux de reference lu une fois : @{ Tracks = numero de piste -> List[int[]] des tours non vides, en ns ; Wrsp (168 points
    # de raccord en tics, $null sans bloc) } ; $null : fichier illisible
    $d = [System.IO.File]::ReadAllBytes($path)
    $tt = Get-ScpRevTable $d
    if ($null -eq $tt) { return $null }
    $x = Get-ScpExtBlock $d; $t = @{}
    foreach ($tn in @($tt.Tracks.Keys)) {
        $l = New-Object 'System.Collections.Generic.List[int[]]'
        foreach ($rv in @($tt.Tracks[$tn])) { if ([int]$rv.Len -gt 0) { $l.Add([int[]][ScpStats]::Decode($d, [int]$rv.Off, [int]$rv.Len, [int]$tt.Res)) } }
        $t[[int]$tn] = $l
    }
    return @{ Tracks = $t; Wrsp = $(if ($x) { $x.Wrsp } else { $null }) }
}

function Test-PatternGap($revs, [double]$splice, [long]$bits, $win) {
    # Le raccord d ecriture de la piste tombe-t-il dans du blanc ? A l index ($splice 0) : le flux de reference ne porte que du
    # blanc autour de lui (Test-RefIndexGap, 170). Ailleurs : deux tours, et point dans la moitie centrale du blanc de piste
    # de l image ($win, Get-ContentGapWindows, 170 ; $null : blanc inconnu ou trop court), F0 > F1 : elle passe sur l index
    if ($splice -le 0) { return [bool](Test-RefIndexGap @{ Flux = $revs[0] } ([double]$script:ContentSureGapNs)) }
    if ($revs.Count -lt 2 -or $null -eq $win) { return $false }
    $f = $splice / $bits; $a = [double]$win.F0; $b = [double]$win.F1
    if ($a -le $b) { return ($f -ge $a -and $f -le $b) }
    return ($f -ge $a -or $f -le $b)
}

function Get-PatternDose($xp, [int]$h, [double]$oTab) {
    # Dose (ns par cylindre) des pistes a table de la tete $h : la courbe ecrite pour le lecteur cible (Get-TargetTransferSpec,
    # 140), memes arguments ($xp.Args), avec le recalage $oTab de l ecriture ou la table a ete mesuree au lieu du recalage
    # courant, qui compterait deux fois
    $x = $xp.Args[$h]
    return (Get-TargetTransferSpec $x.D $x.Sp $x.X 0 $x.Cap $oTab $x.Base $x.F $x.Hard)
}

function Get-PatternFlux([string]$img, $xp, $mix, $heads, $sel, $tab, $ref, $base) {
    # Tri des pistes de l image demandees (tetes $heads, champ Pistes $sel) et calcul de leur flux : @{ Tracks ; Direct (cle ->
    # raison) ; W (tete -> profil de dose) ; Tn, Built (ScpPattern.File) ; MaxNs, MinNs }. Raisons, la premiere vraie : cyl0,
    # cyl (au-dela de 79), len (precompensation adaptee a sa longueur, $mix), den (densite non standard, piste absente de la
    # reference), ref (reference refusee), gap (raccord hors du blanc), tab (zone sans table), max, min, self (bornes et
    # controle du calcul). Off : pistes a table dont l ecriture finit hors de l index. Pistes que gw n ecrit pas, ni a table ni
    # directes : vides dans l image, et cylindres au-dela de 81 sans champ Pistes (Get-PatternCyls)
    $r = @{ Tracks = @{}; Direct = @{}; Off = @{}; W = @{ 0 = ''; 1 = '' }; Tn = $null; Built = $null; MaxNs = 0.0; MinNs = 0.0 }
    $info = Get-IpfTrackInfo $img
    if ($null -eq $info) { throw (T 'image illisible') }
    $win = Get-ContentGapWindows $img $base
    $dose = @{}
    foreach ($h in 0, 1) { if ($tab[$h]) { $s = Get-PatternDose $xp $h ([double]$tab[$h].OTab); $dose[$h] = @($s.Values); $r.W[$h] = Build-CurveProfile $s.Values } }
    $ks = New-Object System.Collections.Generic.List[string]; $ts = New-Object System.Collections.Generic.List[object]
    foreach ($k in @($info.Keys)) {
        $p = $k -split '\.'; $c = [int]$p[0]; $h = [int]$p[1]
        if (@($heads) -notcontains $h -or ($sel.Cyls -and -not $sel.Cyls.ContainsKey($c)) -or (-not $sel.Cyls -and $c -gt 81)) { continue }
        if ([long]$info[$k].Blocks -le 0 -or [long]$info[$k].Bits -le 0) { continue }
        $z = Get-PatternZone $c; $i = $info[$k]; $rv = $ref.Tracks[2 * $c + $h]; $why = ''; $t = $null
        if ($c -eq 0) { $why = 'cyl0' } elseif ($z -lt 0) { $why = 'cyl' }
        elseif (@($mix) -contains $k) { $why = 'len' }
        elseif ([long]$i.Den -ne 2 -or $null -eq $rv -or $rv.Count -eq 0) { $why = 'den' }
        else {
            $w = [long]0; if ($ref.Wrsp) { $w = [long]$ref.Wrsp[2 * $c + $h] }
            $t = [ScpPattern]::Reference($rv, $w, [int]$i.Bits, [double]$script:PatternDevNs)
            if ($t.Why) { $why = 'ref' }
            elseif (-not (Test-PatternGap $rv ([double]$t.Splice) ([long]$i.Bits) $win[$k])) { $why = 'gap' }
            elseif (-not $tab[$h] -or -not $tab[$h].Has[$z]) { $why = 'tab' }
        }
        if ($why) { $r.Direct[$k] = $why } else { $ks.Add($k); $ts.Add($t) }
    }
    $n = $ks.Count
    if ($n -eq 0) { return $r }
    $pt = New-Object 'PatTrack[]' $n; $ds = New-Object 'double[]' $n; $tn = New-Object 'int[]' $n
    $td = New-Object 'double[][]' $n; $cr = New-Object 'double[][]' $n; $ca = New-Object 'double[][]' $n; $cb = New-Object 'double[][]' $n
    for ($j = 0; $j -lt $n; $j++) {
        $p = $ks[$j] -split '\.'; $c = [int]$p[0]; $h = [int]$p[1]; $q = $tab[$h]
        $pt[$j] = $ts[$j]; $tn[$j] = 2 * $c + $h; $ds[$j] = [double]$dose[$h][[math]::Min($c, $dose[$h].Count - 1)]
        $td[$j] = $q.D[(Get-PatternZone $c)]; $cr[$j] = $q.R; $ca[$j] = $q.A; $cb[$j] = $q.B
    }
    $r.Tn = $tn
    $r.Built = [ScpPattern]::BuildAll($pt, $ds, $td, $cr, $ca, $cb, [double]$script:PatternQ, [double]$script:PatternMaxNs, [double]$script:PatternMinNs)
    for ($j = 0; $j -lt $n; $j++) {
        $x = $r.Built[$j]
        if ($x.Why) { $r.Direct[$ks[$j]] = [string]$x.Why; continue }
        if ($r.Tracks.Count -eq 0 -or $x.MinNs -lt $r.MinNs) { $r.MinNs = [double]$x.MinNs }
        if ($x.MaxTabNs -gt $r.MaxNs) { $r.MaxNs = [double]$x.MaxTabNs }
        $r.Tracks[$ks[$j]] = $true; if ([double]$pt[$j].Splice -gt 0) { $r.Off[$ks[$j]] = $true }
    }
    return $r
}

function Save-PatternFlux([int[]]$tn, $built) {
    # Fichier de flux ecrit sous un nom provisoire, relu et compare (pistes, intervalles, points de fin d ecriture), puis
    # renomme : chemin rendu, '' quand les trois noms sont occupes. Relecture differente : exception
    $b = [ScpPattern]::File($tn, $built)
    $tmp = Join-Path $script:TempDir 'motif-ecrit.tmp'
    [System.IO.File]::WriteAllBytes($tmp, $b)
    $d = [System.IO.File]::ReadAllBytes($tmp); $tt = Get-ScpRevTable $d; $x = Get-ScpExtBlock $d; $n = 0
    $ok = [bool]($tt -and $x -and $x.Wrsp)
    for ($i = 0; $ok -and $i -lt $tn.Length; $i++) {
        $u = $built[$i]; if ($u.Why) { continue }
        $n++; $rv = @($tt.Tracks[$tn[$i]])
        $ok = ($rv.Count -eq 2 -and [long]$x.Wrsp[$tn[$i]] -eq [long]$u.Wrsp)
        foreach ($j in 0, 1) { if ($ok) { $ok = [System.Linq.Enumerable]::SequenceEqual([int[]][ScpStats]::Decode($d, [int]$rv[$j].Off, [int]$rv[$j].Len, 1), [int[]]$(if ($j) { $u.T1 } else { $u.T0 })) } }
    }
    if (-not $ok -or $n -ne $tt.Tracks.Count) { throw (T 'flux préparé différent à la relecture du fichier') }
    $p = Get-PatternPath 'motif-ecrit'
    if ($p) { [System.IO.File]::Move($tmp, $p) }
    return $p
}

function Get-PatternCtxWhy([string]$img, $xp) {
    # Raison pour laquelle une ecriture soignee pour un lecteur cible n est pas du ressort de la table ; '' : elle l est
    if ($script:Restore) { return (T 'restauration') }
    if ([System.IO.Path]::GetExtension($img).ToLower() -ne '.ipf') { return (T "image autre qu'un IPF") }
    if ([int]$cmbWProfile.SelectedIndex -ne 0 -or -not $chkWPrecomp.Checked) { return (T 'profil de précompensation autre que « Auto »') }
    if ($null -eq $xp) { return (T 'aucune courbe propre du lecteur qui écrit pour cette image') }
    if (-not $script:ScpStatsOk) { return (T "module d'analyse SCP indisponible") }
    return ''
}

function Get-PatternOptWhy($opts, [string]$userTs, [switch]$Preset) {
    # Option de l ecriture qui exclut la table ; '' sans elle. Preset : sans la case « Sans verification », que « Soignee »
    # decoche (Test-PatternLikely)
    $o = [string](Test-FluxWriteOpts $opts $userTs)
    if (-not $o) { $o = [string](@(@($opts) | Where-Object { "$_" -like '--format=*' -or "$_" -like '--diskdefs=*' }) | Select-Object -First 1) }
    if ($o) { return ((T 'option {0}') -f $o) }
    if (-not $Preset -and $chkWNoVerify.Checked) { return (T 'case « Sans vérification » cochée') }
    if (-not (Get-TSpecSelection $userTs).Ok) { return (T 'cylindres du champ Pistes non reconnus') }
    return ''
}

function Test-PatternLikely([string]$img, [bool]$slow, $tw, $cp, $heads, [string]$userTs, $opts, [string]$eraseMode, [switch]$Preset) {
    # Avant l ecriture (Get-WritePlan, 145 ; Get-WrModeMinutes, 147) : Get-PatternPlan retiendrait-il la table, d apres ses
    # seules conditions connues sans conversion (off, ctx, opt, check, notab, dans le meme ordre) ? La conversion de l image
    # et le tri des pistes peuvent encore l ecarter : aucun nombre de pistes n est annonce. Aucun effet : ni journal, ni
    # fichier, ni barre d etat. Reglage decoche : faux aussitot. Une erreur : faux (Get-PatternPlan la dira). Preset : carte
    # « Soignee », choisie ou non : la case « Sans verification » et le nombre de passes sont ceux que Set-WritePreset (140)
    # poserait, pas ceux de l onglet
    if (-not (Test-PatternOn)) { return $false }
    try {
        if (-not $slow -or -not $tw -or -not $tw.Applies -or -not $tw.Tgt) { return $false }
        if (Get-PatternCtxWhy $img $(if ($tw.Xfer) { $tw } else { $null })) { return $false }
        if (Get-PatternOptWhy $opts $userTs -Preset:$Preset) { return $false }
        if (-not $cp -or -not $cp.Post -or $cp.Blocker -or (-not $Preset -and [int]$numWRepair.Value -lt 2)) { return $false }
        if (-not (Test-ContentRefApplies $img $eraseMode $opts $userTs) -or (Test-ContentOff $img)) { return $false }
        foreach ($h in @($heads)) { if (Get-PatternTable ([string]$tw.Src) ([string]$tw.Tgt) ([string]$tw.Fam) ([int]$h)) { return $true } }
    } catch { }
    return $false
}

function Get-PatternSig {
    # Ce que la table change au plan de l ecriture, pour sa memoire (Get-WritePlanSig, 145) : reglage, puis date et validite
    # par tete des tables du couple du bandeau. Reglage decoche : '0' seul, rien n est lu
    if (-not (Test-PatternOn)) { return '0' }
    $s = [string]$cmbDrive.Text; $t = [string](Get-TargetDrive); $o = '1'
    if ($s -and $t) { foreach ($f in 'std', 'long') { $e = Get-PatternEntry $s $t $f; if ($e) { $o += "|$f=$($e.At),$($e.Reads),$(Test-PatternValid $e $s $t $f 0),$(Test-PatternValid $e $s $t $f 1)" } } }
    return $o
}

function Get-PatternPlan([string]$img, [bool]$slow, $tw, [string]$tgtDrive, $xp, $tl, $cp, $heads, [string]$userTs, $opts, [string]$eraseMode, $wf = $null) {
    # Decision et preparation d une ecriture avec la table (Start-ImageWrite, 140, apres Get-WriteCheckPlan) : @{ On ; Why ('off',
    # 'ctx', 'opt', 'check', 'notab', 'ref', 'none', 'err' : premiere condition non remplie) ; Text (ligne de journal, '' sans
    # rien a dire) ; File, Ref (fichiers temporaires, a supprimer par Remove-PatternFiles) ; Tracks (cles des pistes a table) ;
    # Off (celles dont l ecriture finit hors de l index) ; Direct (cle -> raison, Get-PatternFlux) ; Dir (les memes cles,
    # triees) ; W ; Tab ; Q ; MaxNs ; MinNs ; Hold (File tenu ouvert en lecture partagee : gw peut le lire, une autre fenetre
    # de l application, qui partage le dossier temporaire, ne peut ni le supprimer ni le remplacer) }.
    # Reglage decoche : retour immediat, aucun effet. ctx, opt, check : dits au journal seulement pour une ecriture soignee
    # pour un lecteur cible. Une erreur n arrete jamais l ecriture : On faux, une ligne, ecriture habituelle. Ecriture lancee de
    # la page « Ecrire » : WrRun.NoPat dit a son suivi si la table annoncee n est pas employee (Update-WrSteps, 147). $wf :
    # Get-WriteFactorPlan (140) : sans table apprise, la ligne ne propose de mesurer la disquette apres l ecriture que si le
    # facteur d une tete a ete mesure sur elle (Test-TargetRecalKLearn, 172 ; Pat.KL de la memoire) ; sinon elle dit ce qu il
    # faudra
    $r = @{ On = $false; Why = 'off'; Text = ''; File = ''; Ref = ''; Tracks = @{}; Off = @{}; Direct = @{}; Dir = @(); W = @{ 0 = ''; 1 = '' }; Tab = @{ 0 = $null; 1 = $null }; Q = 0.0; MaxNs = 0.0; MinNs = 0.0; Hold = $null }
    if ($script:WrRun) { $script:WrRun.NoPat = $true }
    if (-not (Test-PatternOn)) { return $r }
    $r.Why = 'ctx'
    if (-not $slow -or -not $tgtDrive) { return $r }
    $no = (T 'Table par motif non employée : {0}. Écriture habituelle.'); $old = [string]$stOp.Text
    try {
        $w = Get-PatternCtxWhy $img $xp
        if (-not $w) { $r.Why = 'opt'; $w = Get-PatternOptWhy $opts $userTs }
        if (-not $w) {
            $r.Why = 'check'
            if (-not $cp.Post -or $cp.Blocker -or [int]$numWRepair.Value -lt 2) { $w = (T 'contrôle après écriture et au moins 2 passes de réécriture nécessaires') }
            elseif (-not (Test-ContentRefApplies $img $eraseMode $opts $userTs) -or (Test-ContentOff $img)) { $w = (T "contenu de cette image non comparable par l'application") }
        }
        $src = [string]$tw.Src; $fam = [string]$tw.Fam
        if (-not $w) {
            $r.Why = 'notab'; $any = $false
            foreach ($h in @($heads)) { $r.Tab[[int]$h] = Get-PatternTable $src $tgtDrive $fam ([int]$h); if ($r.Tab[[int]$h]) { $any = $true } }
            if (-not $any) {
                $w = Test-PatternStale $src $tgtDrive $fam
                if (-not $w) {
                    $kl = @(@($heads) | Where-Object { Test-TargetRecalKLearn $wf ([int]$_) $slow }).Count
                    $w = $(if ($kl -gt 0) { (T "aucune table apprise pour {0} → {1} ({2}) ; pour l'apprendre, mesurez cette disquette avec le lecteur {1} après l'écriture") }
                           else { (T "aucune table apprise pour {0} → {1} ({2}) ; cette écriture ne permettra pas de l'apprendre, son facteur n'ayant pas été mesuré sur la disquette : il faudra une écriture dont « Mesurer la disquette avant l'écriture lente » aura déterminé ce facteur sur l'image à écrire, puis une mesure de la disquette par le lecteur {1}") }) -f $src, $tgtDrive, (Get-CalibFamilyName $fam)
                }
            }
        }
        if (-not $w) {
            $r.Why = 'ref'
            $stOp.Text = (T "Préparation du flux de l'image…"); $status.Refresh()
            $cf = New-PatternRef $img; $r.Ref = [string]$cf.Path; $w = [string]$cf.Why; $ref = $null
            if (-not $w) { $ref = Read-PatternRef $r.Ref; if ($null -eq $ref) { $w = (T 'fichier de référence illisible') } }
            if (-not $w) {
                $f = Get-PatternFlux $img $xp $(if ($tl) { $tl.Mix } else { $null }) $heads (Get-TSpecSelection $userTs) $r.Tab $ref $opts
                foreach ($n in 'Tracks', 'Off', 'Direct', 'W', 'MaxNs', 'MinNs') { $r[$n] = $f[$n] }
                if ($r.Tracks.Count -gt 0) { $r.File = [string](Save-PatternFlux $f.Tn $f.Built); if ($r.File) { $r.Hold = [System.IO.File]::Open($r.File, 'Open', 'Read', 'Read') } else { $w = (T 'fichier du flux préparé occupé') } }
            }
            if ($w) { $w = ((T "conversion de l'image impossible ({0})") -f $w) }
            elseif ($r.Tracks.Count -eq 0) { $r.Why = 'none'; $w = (T "aucune piste de cette écriture ne peut l'employer") }
        }
        if ($w) { $r.Text = $no -f $w }
        else {
            $r.On = $true; $r.Why = ''; $r.Q = [double]$script:PatternQ
            $sk = Sort-TrackKeys @($r.Direct.Keys); $r.Dir = [string[]]@($sk)
            $r.Text = ((T "Table par motif {0} → {1} : {2} piste(s) écrites par un flux préparé (dosage {3}, déplacement maximal {4} ns), {5} piste(s) écrites directement depuis l'image : {6}.") -f $src, $tgtDrive, "$($r.Tracks.Count)",
                (Format-UiNum $r.Q '0.0#'), (Format-UiNum $r.MaxNs '0'), "$($r.Direct.Count)", $(if ($r.Dir.Count) { Format-TrackList $r.Dir } else { (T 'aucune') }))
        }
    } catch { $r.On = $false; $r.Why = 'err'; $r.Text = $no -f ((T 'erreur : {0}') -f ([string]$_.Exception.Message).TrimEnd('.', ' ')) }
    finally { $stOp.Text = $old }
    if ($r.On) { $script:PatternPlan = $r; if ($script:WrRun) { $script:WrRun.NoPat = $false } } else { Remove-PatternFiles $r; $r.File = ''; $r.Ref = '' }
    return $r
}

function Get-PatternCyls($plan, [int]$h, [string]$userTs) {
    # Cylindres des deux commandes gw write d une tete, syntaxe de gw : @{ Direct ; Flux } ('' : aucune commande). Directs :
    # ceux du champ Pistes, sinon 0 a 81 (etendue de gw), moins ceux a table
    $fx = [int[]]@(foreach ($k in @($plan.Tracks.Keys)) { $p = $k -split '\.'; if ([int]$p[1] -eq $h) { [int]$p[0] } })
    $sel = Get-TSpecSelection $userTs
    $all = if ($sel.Cyls) { @($sel.Cyls.Keys) } else { 0..81 }
    return @{ Direct = (Format-CylRanges ([int[]]@($all | Where-Object { $fx -notcontains [int]$_ }))); Flux = (Format-CylRanges $fx) }
}

function New-PatternRep($plan) {
    # Champ Pat du controle (Rep, 170) d une ecriture avec table : File, Ref, Hold (Get-PatternPlan) ; Flux : cles dont la derniere ecriture vient du
    # flux prepare ; Ok : celles dont le contenu a ete compare avec succes depuis (Set-PatternVerdicts seule l ecrit) ; NoCmp :
    # celles que rien n a pu comparer ; Direct : cles reecrites depuis l image ; Off : ecriture finie hors de l index ;
    # Forced : cles ou la comparaison decide a cause du flux prepare seul (Add-PatternSure) ; Tab ; Q. Une cle de Flux absente
    # de Ok n est verifiee par personne (Get-PatternOpen). Mix : Rep.AsymMix d avant Get-PatternAsymMix (Start-ImageWrite)
    $fx = @{}; foreach ($k in @($plan.Tracks.Keys)) { $fx[[string]$k] = $true }
    $of = @{}; if ($plan.Off) { foreach ($k in @($plan.Off.Keys)) { $of[[string]$k] = $true } }
    return @{ File = [string]$plan.File; Ref = [string]$plan.Ref; Hold = $plan.Hold; Flux = $fx; Ok = @{}; NoCmp = @{}; Direct = @{}; Off = $of; Forced = @{}; Mix = $null; Run = $false; Tab = $plan.Tab; Q = [double]$plan.Q }
}

function Get-PatternAsymMix($mix, $plan) {
    # Rep.AsymMix d une ecriture avec table : copie de $mix (jamais modifiee) ou les pistes a table n ont pas d asymetrie
    # attendue ($null, Get-RepAsymExcess, 170) : la table la change expres
    $o = @{}; if ($mix) { foreach ($k in @($mix.Keys)) { $o[[string]$k] = $mix[$k] } }
    foreach ($k in @($plan.Tracks.Keys)) { $o[[string]$k] = $null }
    return $o
}

function Get-PatternOpen($rep, [switch]$NoDiff) {
    # Pistes dont la derniere ecriture vient du flux prepare et dont rien n a verifie le contenu (Rep.Pat : cles de Flux sans
    # Ok), triees ; aucune sans table. Jamais tirees de Rep.State, vide avant la premiere relecture. -NoDiff (etape 12h), pour
    # les textes montres : sans celles dont la derniere mesure dit le contenu different (State[k].Content 'diff') : comparees,
    # elles sont dites differentes, pas non verifiees. Les decisions (niveau, reecritures) gardent la liste entiere. Piste deja
    # reecrite depuis l image par une commande que gw n a pas finie (Pat.Run, WriteTracks) : sa mesure date d avant cette
    # reecriture, elle reste non verifiee
    if (-not $rep -or -not $rep.Pat -or -not $rep.Pat.Flux) { return }
    foreach ($k in (Sort-TrackKeys @(@($rep.Pat.Flux.Keys) | Where-Object { -not $rep.Pat.Ok.ContainsKey([string]$_) }))) {
        if ($NoDiff -and $rep.State -and $rep.State[[string]$k] -and [string]$rep.State[[string]$k].Content -ceq 'diff' -and
            -not ($rep.Pat.Run -and $script:WriteTracks -and $script:WriteTracks.ContainsKey([string]$k))) { continue }
        [string]$k
    }
}

function Get-PatternOpenText($rep, [switch]$WrittenOnly, [switch]$NoAdvice) {
    # Texte de ces pistes (-NoDiff) pour le verdict et le journal ; '' sans elles. -WrittenOnly : arret pendant l ecriture : seulement
    # celles que gw a deja ecrites (Rep.Written, et WriteTracks pour la commande en cours). -NoAdvice : sans « Reecrivez
    # l image » : le verdict vient de le dire, ou conseille une autre disquette (Get-ContentVerdict, 170 : Redo)
    $k = @(Get-PatternOpen $rep -NoDiff)
    if ($WrittenOnly) { $k = @($k | Where-Object { ($rep.Written -and $rep.Written.ContainsKey($_)) -or ($script:WriteTracks -and $script:WriteTracks.ContainsKey($_)) }) }
    if ($k.Count -eq 0) { return '' }
    if ($NoAdvice) { return ((T '{0} piste(s) écrites par le flux préparé non vérifiées : {1}') -f "$($k.Count)", (Format-TrackList $k)) }
    return ((T "{0} piste(s) écrites par le flux préparé non vérifiées : {1}. Réécrivez l'image.") -f "$($k.Count)", (Format-TrackList $k))
}

# --- Controle d une ecriture avec la table (170) ------------------------------------------------------------------
function Add-PatternSure($rep, $c) {
    # Champ Content du controle ($c, Start-ContentRef, 170) : la comparaison decide pour toute piste du flux prepare, que gw ne
    # verifie pas (Sure), sans second examen du blanc a l index (Guard : fait avant l ecriture, Test-PatternGap). Pistes qui ne
    # l etaient pas d elles-memes gardees dans Rep.Pat.Forced : elles perdent cet etat une fois reecrites depuis l image
    $rep.Pat.Forced = @{}
    foreach ($k in @($rep.Pat.Flux.Keys)) {
        if (-not $c.Sure.ContainsKey([string]$k)) { $c.Sure[[string]$k] = $true; $rep.Pat.Forced[[string]$k] = $true }
        $c.Guard[[string]$k] = $true
    }
}

function Compare-PatternTrack($rep, [string]$k, $ro, $revs, [double]$cell, $win) {
    # Piste du flux prepare relue ($revs) comparee a l image ($ro : tours de gw convert) : nombre de blocs differents ; $null :
    # non comparable. Compare-ContentRefs (170) ecarte 1 ms de chaque cote de l index : quand l ecriture finit ailleurs, il y a
    # la des donnees, comparees par Compare-TrackSplice (170) ; il faut alors les deux comparaisons
    $r = Compare-ContentRefs $ro $revs $cell $win
    if ($null -eq $r) { return $null }
    $n = [int]$r.Miss
    if ($rep.Pat.Off -and $rep.Pat.Off.ContainsKey($k)) {
        $x = Compare-TrackSplice $ro $revs $cell
        if ($null -ne $x) { $n += [int]$x.DataMiss } elseif ($n -eq 0) { return $null }
    }
    return $n
}

function Redo-PatternContent($rep, $expected) {
    # Premier controle d une ecriture avec table dont la comparaison n a pas ete lancee ou a fait defaut : une seule nouvelle
    # comparaison des pistes du flux prepare avec la reference faite avant l ecriture (Rep.Pat.Ref : meme outil, meme image),
    # dans un champ Content refait ; une ligne de journal. Encore en defaut : ces pistes restent non verifiees
    if (-not $rep.Pat -or [int]$rep.Round -ne 0) { return }
    $c = $rep.Content
    if ($c -and -not $c.Why) { return }
    $why = $(if ($c) { [string]$c.Why } else { (T 'comparaison non lancée') }); $ref = $null
    try { $ref = Read-ScpTrackRevs ([string]$rep.Pat.Ref) } catch { }
    if ($null -ne $ref -and $ref.Tracks.Count -gt 0) {
        $n = @{ Path = [string]$rep.Pat.Ref; Proc = $null; Why = ''; Ref = $ref; Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = $false; Gap = @{} }
        try { $n.Gap = Get-ContentGapWindows ([string]$rep.Image) $rep.Base } catch { $n.Gap = @{} }
        Add-PatternSure $rep $n
        $rep.Content = $n
        Add-ContentCheck $rep @(@($expected) | Where-Object { $rep.Pat.Flux.ContainsKey([string]$_) })
        if (-not $n.Why) { Append-Log ((T "Table par motif : flux de référence du contrôle indisponible ({0}) ; pistes du flux préparé comparées à celui préparé avant l'écriture.") -f $why.TrimEnd('.', ' ')); return }
    }
    Append-Log ((T "Table par motif : flux de référence du contrôle indisponible ({0}), et celui préparé avant l'écriture aussi : pistes du flux préparé non comparées à l'image.") -f $why.TrimEnd('.', ' '))
}

function Set-PatternVerdicts($rep, $expected) {
    # Regle unique des pistes du flux prepare, apres Set-ContentVerdicts (170) et hors de sa garde : Rep.Pat.Ok[k] n est pose
    # qu ici, et seulement si tout est vrai a cette passe : comparaison sans defaut (Rep.Content, Why vide), piste relue, gw a
    # dit avoir ecrit toute la piste (« Write all »), comparaison faite et sans difference. Sinon, si la piste n est pas deja
    # « differente » : NoCmp, contenu 'nocmp', niveau critique : reecrite avec les pistes faibles. CmpOnly : elle n a pas
    # d autre defaut (Complete-WriteCheck, 170 : pas dite faible). Rend ces pistes, triees. Content.WhyPass : passe ou la
    # comparaison a fait defaut pour la premiere fois (0 : premier controle), pour la ligne de fin (Get-ContentCheckText, 170)
    if (-not $rep.Pat) { return }
    $c = $rep.Content; $can = [bool]($c -and -not $c.Why -and $null -ne $script:WriteSplice); $out = @()
    if ($c -and $c.Why -and $null -eq $c.WhyPass) { $c.WhyPass = [int]$rep.Round }
    foreach ($k0 in @($expected)) {
        $k = [string]$k0
        if (-not $rep.Pat.Flux.ContainsKey($k)) { continue }
        $m = $rep.State[$k]; $rep.Pat.Ok.Remove($k); $rep.Pat.NoCmp.Remove($k)
        if (-not $m) { continue }
        if ($can -and -not $m.Missing -and [string]$m.Content -cne 'diff' -and [string]$script:WriteSplice[$k] -ceq 'Write all' -and $c.Done.ContainsKey($k) -and [int]$c.Done[$k] -eq 0) { $rep.Pat.Ok[$k] = $true; continue }
        if ([string]$m.Content -ceq 'diff') { continue }
        $rep.Pat.NoCmp[$k] = $true; $m.CmpOnly = [bool](-not $m.Bad -and [int]$m.Level -lt 1); $m.Content = 'nocmp'; if ([int]$m.Level -lt 2) { $m.Level = 2 }; $out += $k
    }
    foreach ($k in (Sort-TrackKeys $out)) { [string]$k }
}

function Get-PatternNoCmp($rep) {
    # Pistes au contenu 'nocmp' a leur derniere mesure, triees ; aucune sans table
    if (-not $rep -or -not $rep.Pat) { return }
    foreach ($k in (Sort-TrackKeys @(@($rep.State.Keys) | Where-Object { $rep.State[$_] -and [string]$rep.State[$_].Content -ceq 'nocmp' }))) { [string]$k }
}

function Start-PatternPass($rep, $keys) {
    # Lancement d une passe de reecriture : pistes de $keys reecrites depuis le flux prepare (cle -> vrai) : passe 1 seulement,
    # derniere ecriture par ce flux, contenu verifie (piste faible, ou saine avec des erreurs comptees) et fichier encore la.
    # Les autres : depuis l image, avec --precomp et la verification de gw ; celles au contenu different ou non comparable sont
    # dites au journal. Toute piste du flux reecrite, par l un ou par l autre, n est plus verifiee : Ok, la ligne « Write all »
    # et le resultat de la comparaison d avant sont retires
    $fx = @{}; $bad = @(); $has = (Test-Path -LiteralPath ([string]$rep.Pat.File))
    foreach ($k0 in @($keys)) {
        $k = [string]$k0
        if (-not $rep.Pat.Flux.ContainsKey($k)) { continue }
        if (-not $rep.Pat.Ok.ContainsKey($k)) { $bad += $k } elseif ([int]$rep.Round -eq 1 -and $has) { $fx[$k] = $true }
        $rep.Pat.Ok.Remove($k)
        if ($null -ne $script:WriteSplice) { $script:WriteSplice.Remove($k) }
        if ($rep.Content) { $rep.Content.Done.Remove($k); $rep.Content.Skip.Remove($k) }
    }
    if ($bad.Count -gt 0) { Append-Log ((T "Table par motif : {0} piste(s) au contenu différent ou non comparable, réécrites directement depuis l'image avec la vérification de gw : {1}") -f "$($bad.Count)", "$(Format-TrackList (Sort-TrackKeys $bad))") }
    return $fx
}

function Move-PatternDirect($rep) {
    # Commande de reecriture depuis l image finie (code 0 : Merge-RepRetries, 170) : pistes que gw a ecrites
    # ($script:WriteTracks) et qui venaient du flux prepare : desormais directes, verifiees par gw ; la comparaison ne decide
    # plus pour elles que si elle le faisait d elle-meme. Leur asymetrie attendue, si elles en ont une, est retrouvee
    $rep.Pat.Run = $false
    foreach ($k0 in @($script:WriteTracks.Keys)) {
        $k = [string]$k0
        if (-not $rep.Pat.Flux.ContainsKey($k)) { continue }
        $rep.Pat.Flux.Remove($k); $rep.Pat.Ok.Remove($k); $rep.Pat.NoCmp.Remove($k); $rep.Pat.Direct[$k] = $true
        if ($rep.AsymMix) { $rep.AsymMix.Remove($k); if ($rep.Pat.Mix -and $rep.Pat.Mix.ContainsKey($k)) { $rep.AsymMix[$k] = $rep.Pat.Mix[$k] } }
        if ($rep.Content) { $rep.Content.Guard.Remove($k); if ($rep.Pat.Forced.ContainsKey($k)) { $rep.Content.Sure.Remove($k) } }
    }
}

function Get-PatternReadTables($rep, $mem, $base) {
    # Tables lues par le lecteur qui ecrit au premier controle : pistes saines de ce controle, hors pistes protegees ou a dose
    # adaptee. $base $null : ecriture sans table. Sinon : pistes du flux prepare verifiees, zones de $base seulement, avec le
    # deplacement de la table ecrit. 'h.z' -> liste de @{ D ; N ; W }.
    # W : table du flux ecrit lui-meme (Rep.Pat.File), calculee comme D, moins la dose de la piste (Pat.W ; regle de gw, une
    # valeur par classe). La moyenne du deplacement ecrit par classe (Sums.W / C) ne convient pas : il depend aussi des
    # transitions voisines, et la part retrouvee serait fausse de 0,3 sur une ecriture d essai. Durees du fichier x 4
    # (ScpPattern.Speed) : lues par pas de 6 ns au lieu de 6,25, resultat remis a l echelle
    $wd = $null; $wt = $null; if ($null -ne $base) { $wd = [System.IO.File]::ReadAllBytes([string]$rep.Pat.File); $wt = Get-ScpRevTable $wd }
    $byZ = @{}; $skip = @{}; foreach ($k in @($mem.Prot) + @($mem.Mix)) { if ($k) { $skip[[string]$k] = $true } }
    foreach ($scp in @($rep.Scps)) {
        $data = [System.IO.File]::ReadAllBytes($scp); $tt = Get-ScpRevTable $data
        if ($null -eq $tt) { continue }
        foreach ($tn in @($tt.Tracks.Keys)) {
            $c = [int][math]::Floor([int]$tn / 2); $h = [int]$tn % 2; $k = "$c.$h"; $z = Get-PatternZone $c; $m = $rep.State[$k]
            if ($z -lt 0 -or $skip.ContainsKey($k) -or -not $m -or $m.Bad -or $m.Weak -or [int]$m.Level -ne 0 -or [double]$m.Ooc -ne 0) { continue }
            if ($null -ne $base -and (-not $base["$h.$z"] -or -not $rep.Pat.Flux.ContainsKey($k) -or -not $rep.Pat.Ok.ContainsKey($k) -or -not $wt -or -not $wt.Tracks[[int]$tn])) { continue }
            $s = [ScpPattern]::Sums((Read-ScpTrackFlux '' ([int]$tn) $data), $null, $null, $null, $null, 0, 0)
            if ($s.Why -or $s.Min34 -lt [int]$script:PatternMin34) { continue }
            $w = $null
            if ($null -ne $base) {
                $fl = New-Object 'System.Collections.Generic.List[int[]]'
                foreach ($rv in @($wt.Tracks[[int]$tn])) { $fl.Add([ScpStats]::Decode($wd, [int]$rv.Off, [int]$rv.Len, 6)) }
                $x = [ScpPattern]::Sums($fl, $null, $null, $null, $null, 0, 0); if ($x.Why) { continue }
                $w = [double[]][ScpPattern]::Fit($x.N, $x.S); $do = [double](Get-SpecValue ([string]$mem.Pat.W["$h"]) $c)
                for ($i = 0; $i -lt 27; $i++) { $w[$i] = $w[$i] * 25 / 24; $j = $i % 9; if ($j -eq 1 -or $j -eq 2) { $w[$i] += $do } elseif ($j -eq 3 -or $j -eq 6) { $w[$i] -= $do } }
            }
            if (-not $byZ.ContainsKey("$h.$z")) { $byZ["$h.$z"] = New-Object 'System.Collections.Generic.List[object]' }
            $byZ["$h.$z"].Add(@{ D = [double[]][ScpPattern]::Fit($s.N, $s.S); N = [long[]]$s.C; W = $w })
        }
    }
    return $byZ
}

function Invoke-PatternReadback($rep) {
    # Constat du premier controle, sans effet sur l ecriture ni sur le verdict. Ecriture sans table, reglage coche : table vue
    # par le lecteur qui ecrit, gardee avec la memoire de l ecriture (Pat.Base ; PatternMinTracks pistes par zone au moins),
    # recopiee au premier apprentissage. Ecriture avec table, et cette table de base connue : pour chaque couple d intervalles,
    # part du deplacement ecrit que ce lecteur retrouve (ScpPattern.Response, 030), une ligne par tete ; « - » : non mesuree
    $mem = $script:TargetWritePending
    if (-not $mem -or -not $mem.Pat -or [int]$rep.Round -ne 0) { return }
    try {
        if (-not ([double]$mem.Pat.Q -gt 0)) {
            $byZ = Get-PatternReadTables $rep $mem $null; $bs = @{}
            foreach ($zk in @($byZ.Keys)) {
                if ($byZ[$zk].Count -lt [int]$script:PatternMinTracks) { continue }
                $g = Merge-PatternTracks $byZ[$zk].ToArray(); $v = [double[]]$g.D
                for ($i = 0; $i -lt 27; $i++) { if ($g.N[$i] -le 0 -or [math]::Abs($v[$i]) -gt [double]$script:PatternTabMaxNs) { $v[$i] = [double]::NaN } }
                $bs[$zk] = ConvertTo-PatternNsText $v
            }
            $mem.Pat.Base = $bs
            return
        }
        $e = Get-PatternEntry ([string]$mem.Src) ([string]$mem.Tgt) ([string]$mem.Fam)
        if (-not $rep.Pat -or -not $e -or -not $e.Base -or $e.Base.Count -eq 0) { return }
        $byZ = Get-PatternReadTables $rep $mem $e.Base
        foreach ($h in 0, 1) {
            $zs = @(0..3 | Where-Object { $byZ.ContainsKey("$h.$_") }); if ($zs.Count -eq 0) { continue }
            $dd = New-Object 'double[][]' $zs.Count; $ww = New-Object 'double[][]' $zs.Count; $nn = New-Object 'long[][]' $zs.Count
            for ($j = 0; $j -lt $zs.Count; $j++) {
                $l = $byZ["$h.$($zs[$j])"].ToArray(); $g = Merge-PatternTracks $l; $gw = Merge-PatternTracks @($l | ForEach-Object { @{ D = $_.W; N = $_.N } }); $b0 = ConvertFrom-PatternNsText ([string]$e.Base["$h.$($zs[$j])"])
                $d = New-Object 'double[]' 27; $w = New-Object 'double[]' 27; $n = New-Object 'long[]' 27
                for ($i = 0; $i -lt 27; $i++) {
                    if ($g.N[$i] -le 0 -or $null -eq $b0 -or [double]::IsNaN($b0[$i])) { continue }
                    $n[$i] = $g.N[$i]; $d[$i] = $g.D[$i] - $b0[$i]; $w[$i] = $gw.D[$i]
                }
                $dd[$j] = $d; $ww[$j] = $w; $nn[$j] = $n
            }
            $rs = [ScpPattern]::Response($dd, $ww, $nn)
            $tx = @(for ($i = 0; $i -lt 9; $i++) { "$(2 + [int][math]::Floor($i / 3))|$(2 + $i % 3) $(if ([double]::IsNaN($rs[$i])) { '-' } else { Format-UiNum $rs[$i] '0.00' })" }) -join (T ' ; ')
            Append-Log ((T "Table par motif, tête {0} : déplacement relu par le lecteur {1}, en part du déplacement écrit : {2} (constat, sans effet)") -f "$h", "$($mem.Src)", $tx)
        }
    } catch { Append-Log ((T "Table par motif : constat à la relecture non fait ({0}).") -f ([string]$_.Exception.Message).TrimEnd('.', ' ')) }
}
