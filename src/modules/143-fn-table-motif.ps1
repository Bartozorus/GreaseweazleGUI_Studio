# ============================== FONCTIONS : TABLE PAR MOTIF (LECTEUR CIBLE) ==================================
# 12.15 rc3 : ecriture soignee d une image IPF pour un lecteur cible : chaque transition est deplacee selon ses voisines,
# d apres une table apprise quand le lecteur cible mesure une disquette ecrite pour lui (calcul : ScpPattern, 030 ;
# constantes Pattern*, 040 ; reglage patternTable, coche par defaut). Ce module tient le magasin des tables, leur forme
# dans la configuration, le champ Pat de la memoire d une ecriture (New-TargetWriteMemory, 172) et l apprentissage par une
# mesure du lecteur cible (Invoke-PatternLearn, appele par Invoke-AlignAnalysis, 190 ; question avant une mesure qui n y
# suffirait pas : Confirm-PatternMeasure, appelee par « MESURER LA DISQUETTE », 530), et prepare l ecriture avec la table
# (Get-PatternPlan, appele par Start-ImageWrite, 140) : tri des pistes, flux prepare, fichiers temporaires motif-*. Interface :
# annonce avant l ecriture (Test-PatternLikely, Get-PatternLikely, Get-PatternSig : 145 et 147), ligne « Table apprise » de la page
# « Parametres » (Get-PatternStateText, Get-PatternTabPair, Invoke-PatternForget, Invoke-PatternResume : 148). Copie de
# secours des tables : <configuration>.motifs (Sync-, Save- et Resume-PatternRescue).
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
    # Reglage « table par motif » coche (reglage absent : son defaut, 040)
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
    # Calcul ou regle d une autre version : retablir la courbe ne suffirait pas (Test-PatternValid)
    if ([string]$e.Calc -cne [string]$script:CalibCalc -or [string]$e.Rule -cne [string]$script:TargetRule) { return (T "la table ne vaut plus : elle a été apprise avec un autre calcul que celui de cette version ; réapprenez-la avec le lecteur cible") }
    # Etape 12j : « Revenir… » conseille seulement si une copie de la configuration contient cette courbe
    if (-not (Find-PatternCopy @(Get-PatternWant $e $src $tgt)).File) { return (T "la table ne vaut plus : courbe croisée ou calcul de calibration changé depuis l'apprentissage ; réapprenez-la avec le lecteur cible") }
    return (T "la table ne vaut plus : courbe croisée ou calcul de calibration changé depuis l'apprentissage ; réapprenez-la avec le lecteur cible, ou rétablissez sa courbe (« Revenir à une calibration précédente »)")
}

function Get-PatternGaps([string]$src, [string]$tgt, [string]$fam, $heads = @(0, 1)) {
    # Etape 12i : parties sans table valable d une ecriture des tetes $heads, dites une a une comme Get-PatternMissing : « tete 1 »,
    # « tete 0, cylindres 65-79 »
    foreach ($h in @($heads)) {
        $t = Get-PatternTable $src $tgt $fam ([int]$h)
        if (-not $t) { (T 'tête {0}') -f "$h"; continue }
        $c = @(foreach ($z in 0..3) { if (-not $t.Has[$z]) { "$([int]$script:PatternZones[$z][0])-$([int]$script:PatternZones[$z][1])" } })
        if ($c.Count -gt 0) { (T 'tête {0}, cylindres {1}') -f "$h", ($c -join ', ') }
    }
}

function Get-PatternGapText([string]$src, [string]$tgt, [string]$fam, $heads = @(0, 1)) {
    # Suite de « table par motif ... » quand la table est partielle, avec son espace : « (sans table : tete 1) » ; '' si complete
    $g = @(Get-PatternGaps $src $tgt $fam $heads)
    if ($g.Count -eq 0) { return '' }
    return (' ' + ((T '(sans table : {0})') -f ($g -join (T ' ; '))))
}

function Remove-PatternTable([string]$src, [string]$tgt) {
    # Oubli des tables du couple source>cible, les deux familles ; rend le nombre de tables retirees. Magasin seul : la copie
    # de secours n est ni lue ni marquee ici (Invoke-PatternForget)
    $n = 0
    if ($null -eq $script:PatternTables) { return $n }
    foreach ($f in 'std', 'long') { $k = Get-PatternKey $src $tgt $f; if ($script:PatternTables.ContainsKey($k)) { $script:PatternTables.Remove($k); $n++ } }
    return $n
}

# --- Page « Parametres » (148) : ligne « Table apprise » ---------------------------------------------------------
function Get-PatternPairs([switch]$Rescue) {
    # Couples de lecteurs du magasin, tries, une fois chacun : @{ Src ; Tgt } ; -Rescue : ceux de la copie de secours aussi
    $ks = @(); if ($null -ne $script:PatternTables) { $ks += @($script:PatternTables.Keys) }
    $p = ''; if ($Rescue) { $p = [string](Get-PatternRescuePath) }
    if ($p) {
        $r = $script:PatternRescue
        if (-not $r -or [string]$r.Path -cne $p) { $r = Read-PatternRescue }
        $ks += @($r.Items.Keys)
    }
    $seen = @{}
    foreach ($k in @($ks | Sort-Object)) {
        if ([string]$k -notmatch '^([^>|]+)>([^>|]+)\|(std|long)$') { continue }
        $s = [string]$Matches[1]; $t = [string]$Matches[2]
        if (-not $seen.ContainsKey("$s>$t")) { $seen["$s>$t"] = $true; @{ Src = $s; Tgt = $t } }
    }
}

function Get-PatternTabPair([string]$drv) {
    # Couple sur lequel agit le bouton de la ligne « Table apprise », pour le lecteur qui ecrit, choisi page « Lecteurs » : celui ou
    # il ecrit (son lecteur cible courant d abord, sinon le seul), sinon le seul dont il est la cible. @{ Src ; Tgt ; Act
    # (Get-PatternTabAct) } ; $null : aucun, ou plusieurs sans moyen de choisir (bouton grise). Couple de la seule copie de
    # secours : admis si ses deux lecteurs existent encore (la copie garde les tables d un lecteur supprime), et apres ceux du
    # magasin. Etape 12l : au lieu d un bouton grise, Act 'away' (Src et Tgt vides) quand la copie de secours a des tables de
    # lecteurs absents (Get-PatternAwayTabs) : « Oublier… » agit sur elles (Invoke-PatternForgetAway)
    $none = $null; if ((Get-PatternAwayTabs).N -gt 0) { $none = @{ Src = ''; Tgt = ''; Act = 'away'; Sto = $false } }
    if (-not $drv) { return $none }
    $ids = @((Get-DriveIds) | ForEach-Object { [string]$_ })   # parentheses : Get-DriveIds rend son tableau d un bloc
    $all = @(foreach ($x in @(Get-PatternPairs -Rescue)) {
            $sto = [bool](Test-PatternStored $x.Src $x.Tgt)
            if (-not $sto -and ($ids -notcontains [string]$x.Src -or $ids -notcontains [string]$x.Tgt)) { continue }
            $a = [string](Get-PatternTabAct $x.Src $x.Tgt); if ($a) { @{ Src = $x.Src; Tgt = $x.Tgt; Act = $a; Sto = $sto } }
        })
    $own = @($all | Where-Object { [string]$_.Src -eq $drv })
    if ($own.Count -gt 0) {
        $cur = [string](Get-TargetDrive $drv)
        foreach ($x in $own) { if ($cur -and [string]$x.Tgt -eq $cur) { return $x } }
    } else { $own = @($all | Where-Object { [string]$_.Tgt -eq $drv }) }
    $st = @($own | Where-Object { $_.Sto }); if ($st.Count -gt 0) { $own = $st }
    if ($own.Count -eq 1) { return $own[0] }
    return $none
}

function Get-PatternStateText {
    # Etat des tables du magasin, quel que soit le lecteur choisi : deux lignes par couple, une par famille (zones des tetes qui
    # valent encore, « sur 8 » quand il en manque, date de l apprentissage ; « ne vaut plus » ; « aucune » pour la famille sans
    # table) ; « aucune » sans aucune table ; derniere ligne : copie de secours illisible, ou (etape 12j) tables de cette copie
    # dont un lecteur manque a la configuration (Get-PatternAwayLine)
    $l = @()
    foreach ($pr in @(Get-PatternPairs)) {
        $src = [string]$pr.Src; $tgt = [string]$pr.Tgt
        foreach ($f in 'std', 'long') {
            $e = Get-PatternEntry $src $tgt $f
            if (-not $e) { $l += ((T '{0} → {1} : {2}, {3}') -f $src, $tgt, (Get-CalibFamilyName $f), (T 'aucune')); continue }
            $n = 0
            foreach ($h in 0, 1) { $t = Get-PatternTable $src $tgt $f $h; if ($t) { $n += @($t.Has | Where-Object { $_ }).Count } }
            if ($n -eq 0) { $l += ((T '{0} → {1} : {2}, {3}') -f $src, $tgt, (Get-CalibFamilyName $f), (T 'ne vaut plus, à réapprendre')); continue }
            $d = [string]$e.At; if ($d -match '^(\d{4})-(\d\d)-(\d\d)') { $d = "$($Matches[3])/$($Matches[2])/$($Matches[1])" }
            $m = $(if ($n -lt 8) { (T '{0} → {1} : {2}, {3} zone(s) sur 8, apprise le {4}') } else { (T '{0} → {1} : {2}, {3} zone(s), apprise le {4}') })
            $l += ($m -f $src, $tgt, (Get-CalibFamilyName $f), "$n", $d)
        }
    }
    if ($l.Count -eq 0) { $l += (T 'aucune') }
    if ($script:PatternRescue -and [string]$script:PatternRescue.Why -and [string]$script:PatternRescue.Path -ceq [string](Get-PatternRescuePath)) { $l += (T 'Copie de secours des tables illisible : voir le journal.') }
    $w = ''; try { $w = [string](Get-PatternAwayLine) } catch { $w = '' }; if ($w) { $l += $w }
    return ($l -join "`n")
}

function Test-PatternStored([string]$src, [string]$tgt) {
    # Une table au moins, valable ou non, pour le couple : elle peut etre oubliee
    if (-not $src -or -not $tgt) { return $false }
    return [bool]((Get-PatternEntry $src $tgt 'std') -or (Get-PatternEntry $src $tgt 'long'))
}

function Invoke-PatternForget([string]$src, [string]$tgt) {
    # Bouton « Oublier… » : refus pendant une operation (Get-DriveEditRefusal, 112), confirmation, tables des deux familles
    # retirees du magasin et marquees « oubliees » dans la copie de secours, ou elles restent (« Reprendre… »), une ligne de
    # journal, configuration enregistree, « Ce qui va se passer » de l onglet Ecriture refait. Copie non ecrite : rien n est
    # oublie, un message le dit. Etape 12l : tables de lecteurs absents dans la copie de secours : second bouton, qui agit sur
    # elles seules (Invoke-PatternForgetAway). Rend le nombre de tables retirees
    if (-not (Test-PatternStored $src $tgt)) { return 0 }
    $why = [string](Get-DriveEditRefusal)
    if ($why) { [void](Show-AppMessage $why (T 'Table par motif') 'OK' 'Information'); return 0 }
    $aw = [string](Get-PatternAwayBtn); $script:ConfirmChoice = ''
    $go = [bool](Show-AppConfirm -Title (T 'Table par motif') -Heading ((T 'Oublier la table par motif {0} → {1} ?') -f $src, $tgt) -Text (((T "Les écritures suivantes pour le lecteur {1} se feront sans table, jusqu'à ce qu'une autre soit apprise.") -f $src, $tgt) + "`n`n" + (T 'Une copie de secours est gardée : « Reprendre… » la rétablit.')) -GoText (T 'Oublier') -Level 'warn' -AltText $aw -HelpPage 'Table-par-motif')
    if (-not $go) { if ($aw -and [string]$script:ConfirmChoice -ceq 'alt') { return [int](Invoke-PatternForgetAway) }; return 0 }
    # 12.15 : copie ecrite avec la table avant tout retrait : illisible, elle est d abord mise de cote et refaite ; sans cela, la
    # relecture d une copie illisible oubliait la table et sa marque, et l oubli passait pour reussi
    if (-not (Save-PatternRescue)) {
        [void](Show-AppMessage (T "La copie de secours des tables par motif n'a pas pu être écrite (voir le journal) : rien n'est oublié.") (T 'Table par motif') 'OK' 'Warning')
        return 0
    }
    $rs = Sync-PatternRescue; $was = @{}; $mk = @{}
    foreach ($f in 'std', 'long') { $e = Get-PatternEntry $src $tgt $f; if ($e) { $was[(Get-PatternKey $src $tgt $f)] = $e } }
    $n = [int](Remove-PatternTable $src $tgt)
    if ($rs) {
        # Les deux versions marquees : l autre ne revient pas d elle-meme non plus ; une marque plus ancienne est gardee
        foreach ($k in @($was.Keys)) {
            $i = $rs.Items[$k]; if (-not $i) { continue }
            $mk[$k] = [string]$i.POff; $i.Off = Get-DriveNow
            if ($i.Prev -and -not $i.POff) { $i.POff = $i.Off }
        }
    }
    if (-not (Save-PatternRescue)) {
        foreach ($k in @($was.Keys)) { $script:PatternTables[$k] = $was[$k]; if ($rs.Items[$k]) { $rs.Items[$k].Off = ''; $rs.Items[$k].POff = $mk[$k] } }
        [void](Show-AppMessage (T "La copie de secours des tables par motif n'a pas pu être écrite (voir le journal) : rien n'est oublié.") (T 'Table par motif') 'OK' 'Warning')
        return 0
    }
    Append-Log ((T 'Table par motif {0} → {1} oubliée ({2} famille(s)).') -f $src, $tgt, "$n")
    # Etape 12n : disquettes dont aucune tete ne peut apprendre : leur remede n est plus montre, jusqu a une nouvelle mesure
    $m0 = $script:LastTargetWrites; if ($m0) { $m0 = $m0["$src>$tgt"] }; foreach ($m in @(@($m0) + @($m0.Older))) { if ($m -and [string](Get-PatternSaid $m) -ceq 'miss') { Set-PatternSaid $m } }
    if ($script:PatternEnd) { try { Update-PatternEnd } catch { } }   # une table oubliee peut etre rapprise : le rappel le suit
    [void](Save-Config)
    Update-WritePlanUi
    return $n
}

function Get-PatternAwayBtn {
    # Etape 12l : second bouton de « Oublier… » et de « Reprendre… » quand la copie de secours a des tables de lecteurs absents ; ''
    if ((Get-PatternAwayTabs).N -eq 0) { return '' }
    return (T 'Oublier celles des lecteurs absents…')
}

function Invoke-PatternForgetAway {
    # Etape 12l : tables de la copie de secours dont un lecteur manque a la configuration (Get-PatternAwayTabs), que la ligne
    # « Table apprise » cite a chaque demarrage : refus pendant une operation, confirmation qui les nomme et dit comment les
    # retrouver, puis marque « oubliee » dans la copie, comme Invoke-PatternForget ; la ligne ne les cite plus. Le magasin et la
    # configuration ne changent pas. Copie non ecrite : rien n est oublie, un message le dit. Rend le nombre de tables oubliees
    if ((Get-PatternAwayTabs).N -eq 0) { return 0 }
    $why = [string](Get-DriveEditRefusal)
    if ($why) { [void](Show-AppMessage $why (T 'Table par motif') 'OK' 'Information'); return 0 }
    $rs = Sync-PatternRescue; $ks = @((Get-PatternAwayTabs).K); if (-not $rs -or $ks.Count -eq 0) { return 0 }
    $l = @(foreach ($k in $ks) {
            $nm = '{0} ({1})' -f ([string]$k -replace '\|.*$', '' -replace '>', ' → '), (Get-CalibFamilyName ([string]$k -replace '^.*\|', ''))
            $at = [string]$rs.Items[$k].Table.at; if ($at) { (T '- {0} : apprise le {1}.') -f $nm, (Format-PatternAt $at) } else { "- $nm" }
        })
    $go = [bool](Show-AppConfirm -Title (T 'Table par motif') -Heading (T 'Oublier les tables apprises avec des lecteurs absents ?') -Text ((T 'Tables de la copie de secours :') + "`n" + ($l -join "`n") + "`n`n" + (T "« Table apprise » ne les citera plus. Elles restent dans la copie de secours : quand ces lecteurs seront de nouveau dans la configuration, « Reprendre… » permettra de les rétablir, si leur courbe croisée est encore celle de l'apprentissage.")) -GoText (T 'Oublier') -Level 'warn' -HelpPage 'Table-par-motif')
    if (-not $go) { return 0 }
    $was = @{}
    foreach ($k in $ks) {
        $i = $rs.Items[$k]; $was[$k] = @([string]$i.Off, [string]$i.POff); $i.Off = Get-DriveNow
        if ($i.Prev -and -not $i.POff) { $i.POff = $i.Off }
    }
    if (-not (Save-PatternRescue)) {
        foreach ($k in $ks) { $rs.Items[$k].Off = $was[$k][0]; $rs.Items[$k].POff = $was[$k][1] }
        [void](Show-AppMessage (T "La copie de secours des tables par motif n'a pas pu être écrite (voir le journal) : rien n'est oublié.") (T 'Table par motif') 'OK' 'Warning')
        return 0
    }
    Append-Log ((T 'Tables par motif apprises avec des lecteurs absents : {0} oubliée(s), gardée(s) dans la copie de secours.') -f "$($ks.Count)")
    return $ks.Count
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
    # (Save-Config) ; une version anterieure l ignore, et le perd si elle enregistre : la copie de secours le rend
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

# --- Copie de secours des tables (<configuration>.motifs) ----------------------------------------------------------
# Le lecteur cible reparti, une table perdue ne se reapprend plus : fichier a cote de la configuration, tenu par Save-Config et
# relu par Load-Config (120), sur le modele de la copie de secours des lecteurs (112). Forme : { _comment, _saved, version,
# tables : { « source>cible|famille » : { forgotten (date de « Oublier… », '' : non), table, previousForgotten, previous } } } ;
# table (la derniere vue au magasin) et previous (celle d avant, null sans elle) ont la forme de write.patternTables ; chacune a
# sa marque « oubliee », qui la suit quand la table devient la precedente. Rien n en est retire que par une version plus
# recente de la meme cle, ou par un lecteur renomme vers un nom deja pris (Move-PatternRescue, qui le dit) ; une table d un
# autre calcul ou d une autre forme y reste telle quelle. Sans table, aucun fichier.
# $script:PatternRescue (560) : @{ Path ; Items = @{ cle -> @{ Off ; Table ; Prev ; POff (marque de Prev) } } ; Text (contenu lu
# ou ecrit en dernier, $null sans fichier lisible) ; Why (fichier present mais illisible : raison) }, relu quand le fichier de
# configuration change.

function Get-PatternRescuePath {
    # Chemin de la copie de secours ; '' sans fichier de configuration
    $c = [string]$script:ConfigFile
    if (-not $c) { return '' }
    return ($c + '.motifs')
}

function Get-PatternWant($e, [string]$src, [string]$tgt) {
    # Courbes croisees dont une table ($e, forme du magasin) a besoin pour resservir : @{ Src ; Tgt ; K (cle de courbe -> date) } ;
    # $null : aucune ne suffirait (autre calcul, autre regle, table sans zone ou sans cle de courbe)
    if (-not $e -or [string]$e.Calc -cne [string]$script:CalibCalc -or [string]$e.Rule -cne [string]$script:TargetRule) { return $null }
    $k = @{}
    foreach ($h in 0, 1) { if ($null -ne (New-PatternTab $e $h) -and [string]$e.XKey["$h"] -and [string]$e.XDate["$h"]) { $k[[string]$e.XKey["$h"]] = [string]$e.XDate["$h"] } }
    if ($k.Count -eq 0) { return $null }
    return @{ Src = $src; Tgt = $tgt; K = $k }
}

function Find-PatternCopy($want, [switch]$Whole) {
    # Etape 12j : copie de la configuration (Get-CalibBackFiles, 120) qui contient la courbe croisee de tables par motif ($want :
    # Get-PatternWant, une tete au moins) : @{ File (son nom, '' : aucune) ; N (tables servies) }. Celle qui en sert le plus, puis
    # la plus recente. Sans -Whole : par « Revenir a une calibration precedente », donc pour les lecteurs d aujourd hui
    # (Get-CalibBackItems, Get-CalibBackInfo, 240) ; -Whole : copie remise a la place de la configuration. Un fichier n est
    # analyse que si son texte porte une des dates. Resultat garde tant que ni les copies, ni les lecteurs ne changent
    $no = @{ File = ''; N = 0 }
    $want = @($want | Where-Object { $_ }); if ($want.Count -eq 0) { return $no }
    try {
        $fs = @(Get-CalibBackFiles | ForEach-Object { New-Object System.IO.FileInfo([string]$_) }); if ($fs.Count -eq 0) { return $no }
        $sig = (@("$([bool]$Whole)") + @($want | ForEach-Object { $w = $_; "$($w.Src)>$($w.Tgt) $(@($w.K.Keys | Sort-Object | ForEach-Object { "$_=$($w.K[$_])" }) -join ',')" }) +
                @($fs | ForEach-Object { "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" }) + @((Get-DriveIds) | ForEach-Object { [string]$_ }) +
                @($(if ($script:DriveReg) { $script:DriveReg.GetEnumerator() | ForEach-Object { "$($_.Key)|$($_.Value.Created)" } }))) -join "`n"   # date de creation : lecteur recree sous le meme nom
        if ($null -eq $script:PatternCopyMemo -or $script:PatternCopyMemo.Count -gt 20) { $script:PatternCopyMemo = @{} }
        if ($script:PatternCopyMemo.ContainsKey($sig)) { return $script:PatternCopyMemo[$sig] }
        $i = 0
        $l = @(foreach ($f in $fs) {
                $s = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8); $i++
                $n = @($want | Where-Object { @($_.K.Values | Where-Object { $s.Contains([string]$_) }).Count -gt 0 }).Count
                if ($n -gt 0) { @{ F = $f; N = $n; I = $i } }
            })
        $res = $no
        foreach ($c in @($l | Sort-Object @{ Expression = { $_.N }; Descending = $true }, @{ Expression = { $_.I } })) {
            if ($res.N -ge $c.N) { break }
            $b = Read-CalibBackup $c.F.FullName; if (-not $b.Ok) { continue }
            $it = @(); if (-not $Whole) { $it = @(Get-CalibBackItems @($b)) }
            $n = 0
            foreach ($w in $want) {
                $dr = "$($w.Src)>$($w.Tgt)"; $hit = $false
                foreach ($k in @($w.K.Keys)) {
                    if ($Whole) { $cv = $b.Curves[(Get-DriveCurveKey $dr $k)]; if ($cv -and [string]$cv.Date -ceq [string]$w.K[$k]) { $hit = $true } }
                    else { foreach ($g in $it) { if (@($g.CurveKeys) -ccontains $k -and [string]$g.Date -ceq [string]$w.K[$k]) { $inf = Get-CalibBackInfo $g; if ($inf.Ok -and [string]$inf.Drive -ceq $dr) { $hit = $true } } } }
                }
                if ($hit) { $n++ }
            }
            if ($n -gt $res.N) { $res = @{ File = [string]$c.F.Name; N = $n } }
        }
        $script:PatternCopyMemo[$sig] = $res
        return $res
    } catch { return $no }                                 # copies illisibles : rien n est conseille
}

function Get-PatternAwayTabs([switch]$All) {
    # Tables de la copie de secours, « oubliees » exceptees, dont un des deux lecteurs manque a la configuration (-All : toutes) :
    # @{ N ; K (leurs cles) ; Want (Get-PatternWant de celles qui peuvent encore servir) }
    $r = @{ N = 0; K = @(); Want = @() }
    $p = [string](Get-PatternRescuePath); if (-not $p) { return $r }
    $rs = $script:PatternRescue; if (-not $rs -or [string]$rs.Path -cne $p) { $rs = Read-PatternRescue }
    if ($rs.Items.Count -eq 0) { return $r }
    $ids = @((Get-DriveIds) | ForEach-Object { [string]$_ })   # parentheses : Get-DriveIds rend son tableau d un bloc
    foreach ($k in @($rs.Items.Keys | Sort-Object)) {
        if ([string]$rs.Items[$k].Off -or [string]$k -notmatch '^([^>|]+)>([^>|]+)\|(std|long)$') { continue }
        $s = [string]$Matches[1]; $t = [string]$Matches[2]
        if (-not $All -and $ids -contains $s -and $ids -contains $t) { continue }
        $r.N++; $r.K += [string]$k
        $e = $null; try { $e = ConvertFrom-PatternCfg $rs.Items[$k].Table } catch { $e = $null }
        $w = Get-PatternWant $e $s $t; if ($w) { $r.Want += $w }
    }
    return $r
}

function Get-PatternAwayLine {
    # Etape 12j : derniere ligne de « Table apprise » : tables de la copie de secours pour des lecteurs que la configuration n a pas
    # (configuration supprimee ou refaite, lecteur supprime), et ce qui permet de les retrouver ; '' sans elles
    $a = Get-PatternAwayTabs; if ($a.N -eq 0) { return '' }
    $t = (T "La copie de secours garde {0} table(s) apprise(s) avec des lecteurs absents de cette configuration.") -f "$($a.N)"
    $c = Find-PatternCopy $a.Want -Whole
    if ($c.File) { return ($t + ' ' + ((T "Pour en retrouver {0}, fermez l'application, gardez « {1} » sous un autre nom, puis mettez à sa place une copie de « {2} » : réglages et lecteurs redeviendront ceux de cette copie.") -f "$($c.N)", [System.IO.Path]::GetFileName([string]$script:ConfigFile), $c.File)) }
    return ($t + ' ' + (T "Aucune copie de la configuration ne contient leurs courbes : ces tables ne peuvent pas resservir. Une calibration croisée, une écriture « Soignée » d'une image IPF, puis sa mesure par le lecteur cible en feront apprendre d'autres."))
}

function Get-PatternAloneLine {
    # Configuration absente ou illisible au demarrage (Load-Config, 120) alors que la copie de secours garde des tables : une ligne,
    # ce qu elle attend pour resservir (la courbe croisee de l apprentissage, donc une copie de la configuration) ; '' sans elle.
    # Etape 12j : la copie qui la contient est nommee ; sans elle, ce qui reste possible
    $p = [string](Get-PatternRescuePath)
    if (-not $p -or -not (Test-Path -LiteralPath $p)) { return '' }
    $a = Get-PatternAwayTabs -All; if ($a.N -eq 0) { return '' }
    $c = Find-PatternCopy $a.Want -Whole; $n = [System.IO.Path]::GetFileName($p)
    if ($c.File) { return ((T "Les tables par motif restent dans « {0} », mais ne servent qu'avec les lecteurs et les courbes de leur apprentissage. Pour en retrouver {1}, fermez l'application et mettez une copie de « {2} » (même dossier) à la place de « {3} ».") -f $n, "$($c.N)", $c.File, [System.IO.Path]::GetFileName([string]$script:ConfigFile)) }
    return ((T "Les tables par motif restent dans « {0} », mais ne servent qu'avec les lecteurs et les courbes de leur apprentissage, et aucune copie de la configuration ne contient ces courbes. Une calibration croisée, une écriture « Soignée » d'une image IPF, puis sa mesure par le lecteur cible en feront apprendre d'autres.") -f $n)
}

function Get-PatternHeadCount($e, [string]$src, [string]$tgt, [string]$fam) {
    # Nombre de tetes auxquelles l entree sert aujourd hui (Test-PatternValid, une zone apprise)
    return @(foreach ($h in 0, 1) { if ((Test-PatternValid $e $src $tgt $fam $h) -and $null -ne (New-PatternTab $e $h)) { $h } }).Count
}

function Test-PatternUsable($e, [string]$src, [string]$tgt, [string]$fam) {
    # Entree qui sert aujourd hui a une tete au moins
    return ((Get-PatternHeadCount $e $src $tgt $fam) -gt 0)
}

function Get-PatternCfgText($o) {
    # Texte de comparaison d une table de la copie : relue et recrite par cette version quand elle la comprend, sinon telle quelle
    if ($null -eq $o) { return '' }
    $e = $null; try { $e = ConvertFrom-PatternCfg $o } catch { $e = $null }
    if ($e) { return (ConvertTo-PatternCfg $e | ConvertTo-Json -Depth 12 -Compress) }
    return ($o | ConvertTo-Json -Depth 12 -Compress)
}

function Get-PatternRescueText($items) {
    # Contenu utile de la copie en un texte : elle n est reecrite que s il change
    return (@(foreach ($k in @($items.Keys | Sort-Object)) { $i = $items[$k]; "$k`n$($i.Off)`n$(Get-PatternCfgText $i.Table)`n$($i.POff)`n$(Get-PatternCfgText $i.Prev)" }) -join "`n")
}

function Write-PatternRescueLog([string]$text) {
    # Defaut de la copie de secours au journal, une fois tant que rien ne change ('' : plus de defaut)
    if ($text -and $text -cne [string]$script:PatternRescueSaid) { Append-Log $text }
    $script:PatternRescueSaid = $text
}

function Read-PatternRescue {
    # Copie de secours lue dans $script:PatternRescue, qui est rendue. Fichier absent : aucune entree. Fichier illisible : une
    # ligne de journal, aucune entree, Why
    $p = Get-PatternRescuePath
    $r = @{ Path = $p; Items = @{}; Text = $null; Why = '' }
    $script:PatternRescue = $r
    if (-not $p -or -not (Test-Path -LiteralPath $p -PathType Leaf)) { return $r }
    try {
        $s = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8); $t = $null
        if ($s.Trim()) { $t = Get-DriveField ($s | ConvertFrom-Json -ErrorAction Stop) 'tables' }
        if ($t -isnot [System.Management.Automation.PSCustomObject]) { throw (T 'contenu inattendu') }
        $it = @{}
        foreach ($q in @($t.PSObject.Properties)) {
            $v = Get-DriveField $q.Value 'table'; $pv = Get-DriveField $q.Value 'previous'
            if ($v -isnot [System.Management.Automation.PSCustomObject]) { continue }
            if ($pv -isnot [System.Management.Automation.PSCustomObject]) { $pv = $null }
            $it[[string]$q.Name] = @{ Off = [string](Get-DriveField $q.Value 'forgotten'); Table = $v; Prev = $pv; POff = [string](Get-DriveField $q.Value 'previousForgotten') }
        }
        $r.Items = $it; $r.Text = Get-PatternRescueText $it
        Write-PatternRescueLog ''
    } catch {
        $r.Why = ([string]$_.Exception.Message).Trim()
        Write-PatternRescueLog ((T 'Copie de secours des tables par motif illisible ({0}) : {1}') -f $p, $r.Why)
    }
    return $r
}

function Sync-PatternRescue($tables = $null) {
    # Tables du magasin ($tables : bloc d Export-PatternTables, deja calcule) reportees dans la copie en memoire, relue d abord si
    # elle ne l a pas ete ou etait illisible : table nouvelle ou changee : celle d avant devient la precedente, avec sa marque
    # « oubliee » ; table presente au magasin : plus « oubliee », ni la precedente si le meme oubli l avait marquee ; cle absente
    # du magasin : gardee. N ecrit rien. Rend $script:PatternRescue ; $null sans fichier de configuration
    $p = Get-PatternRescuePath
    if (-not $p) { return $null }
    if (-not $script:PatternRescue -or [string]$script:PatternRescue.Path -cne $p -or $script:PatternRescue.Why) { [void](Read-PatternRescue) }
    $r = $script:PatternRescue
    if ($null -eq $tables) { $tables = Export-PatternTables }
    foreach ($k in @($tables.Keys)) {
        $o = $tables[$k] | ConvertTo-Json -Depth 12 -Compress | ConvertFrom-Json
        $i = $r.Items[$k]
        if (-not $i) { $r.Items[$k] = @{ Off = ''; Table = $o; Prev = $null; POff = '' }; continue }
        if ((Get-PatternCfgText $i.Table) -cne (Get-PatternCfgText $o)) { $i.Prev = $i.Table; $i.POff = [string]$i.Off; $i.Table = $o }
        elseif ($i.Off -and [string]$i.POff -ceq [string]$i.Off) { $i.POff = '' }
        $i.Off = ''
    }
    return $r
}

function Save-PatternRescue($tables = $null) {
    # Copie de secours mise a jour (Sync-PatternRescue) et ecrite si son contenu change ; jamais creee sans table. Fichier
    # illisible : garde d abord sous un nom date (Copy-ConfigBad, 120) ; cette copie en echec : fichier laisse tel quel, tables
    # gardees en memoire et dans la configuration, nouvel essai au prochain enregistrement. Rend faux si elle devait etre ecrite et ne l a pas ete (une ligne de
    # journal ; l enregistrement de la configuration reste reussi)
    $r = Sync-PatternRescue $tables
    if (-not $r -or $r.Items.Count -eq 0) { return $true }
    $txt = Get-PatternRescueText $r.Items
    if ($null -ne $r.Text -and $txt -ceq [string]$r.Text -and (Test-Path -LiteralPath $r.Path -PathType Leaf)) { return $true }
    try {
        $t = [ordered]@{}
        foreach ($k in @($r.Items.Keys | Sort-Object)) { $i = $r.Items[$k]; $t[[string]$k] = [ordered]@{ forgotten = [string]$i.Off; table = $i.Table; previousForgotten = [string]$i.POff; previous = $i.Prev } }
        $o = [ordered]@{ _comment = (T 'Copie de secours des tables par motif de Greaseweazle Studio - régénérée automatiquement. À garder : une table perdue ne se réapprend que par une mesure du lecteur cible.')
                         _saved = (Get-DriveNow); version = [string]$script:Version; tables = $t }
        if ($r.Why) {
            $bad = [string](Copy-ConfigBad ([string]$r.Path))   # etape 12s : nom date, aucune copie n en remplace une autre
            Append-Log ((T 'Copie de secours des tables par motif illisible gardée sous le nom {0} ; une nouvelle la remplace.') -f $bad)
        }
        $o | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $r.Path -Encoding UTF8 -ErrorAction Stop
        $r.Text = $txt; $r.Why = ''
        Write-PatternRescueLog ''
        return $true
    } catch {
        Write-PatternRescueLog ((T 'Copie de secours des tables par motif non écrite ({0}) : {1}') -f [string]$r.Path, ([string]$_.Exception.Message).Trim())
        return $false
    }
}

function Move-PatternRescue([string]$from, [string]$to) {
    # Edit-DriveData (112), avant qu elle change le magasin : tables du magasin reportees dans la copie, puis cles de $from
    # passees sous $to, comme au magasin. $to vide (lecteur supprime) : la copie garde ses tables. Cle d arrivee deja prise
    # (reste d un lecteur supprime du meme nom) : la table deplacee passe devant, l autre devient la precedente s il n y en a
    # pas, sinon elle est retiree et une ligne de journal la nomme. Un defaut est dit au journal et n arrete pas le deplacement
    # des autres donnees
    try {
        $r = Sync-PatternRescue
        if (-not $r -or -not $to -or $r.Items.Count -eq 0) { return }
        $new = @{}; $mv = @{}
        foreach ($k in @($r.Items.Keys)) { $m = Get-DriveMovedKey ([string]$k) $from $to; if ($m.Moved) { $mv[[string]$m.Key] = $r.Items[$k] } else { $new[[string]$k] = $r.Items[$k] } }
        foreach ($k in @($mv.Keys)) {
            if ($new.ContainsKey($k)) {
                if (-not $mv[$k].Prev) { $mv[$k].Prev = $new[$k].Table; $mv[$k].POff = [string]$new[$k].Off }
                else { foreach ($o in @($new[$k].Table, $new[$k].Prev)) { if ($o) { Append-Log ((T 'Copie de secours : table par motif {0} ({1}) apprise le {2} retirée, le lecteur renommé en apportant deux versions sous le même nom.') -f ([string]$k -replace '\|.*$', '' -replace '>', ' → '), (Get-CalibFamilyName ([string]$k -replace '^.*\|', '')), (Format-PatternAt ([string]$o.at))) } } }
            }
            $new[$k] = $mv[$k]
        }
        $r.Items = $new
    } catch { Write-PatternRescueLog ((T 'Copie de secours des tables par motif non écrite ({0}) : {1}') -f (Get-PatternRescuePath), ([string]$_.Exception.Message).Trim()) }
}

function Get-PatternRescueWhy($raw, [string]$src, [string]$tgt, [string]$fam) {
    # Raison pour laquelle une table de la copie ne sert plus aujourd hui, et ce qui la rend : « Revenir a une calibration
    # precedente », sinon (lecteur recree sous le meme nom, configuration refaite) la copie de la configuration remise a sa
    # place, sinon une nouvelle ecriture mesuree par le lecteur cible
    $e = $null; try { $e = ConvertFrom-PatternCfg $raw } catch { $e = $null }
    if (-not $e) { return (T "faite par une autre version de l'application, ou illisible") }
    if ([string]$e.Calc -cne [string]$script:CalibCalc -or [string]$e.Rule -cne [string]$script:TargetRule) { return (T "le calcul de calibration a changé depuis l'apprentissage") }
    if ((Find-PatternCopy @(Get-PatternWant $e $src $tgt)).File) { return ((T "la courbe croisée {0} → {1} n'est plus celle de l'apprentissage ; « Revenir à une calibration précédente » la rétablit") -f $src, $tgt) }
    $c = Find-PatternCopy @(Get-PatternWant $e $src $tgt) -Whole
    if ($c.File) { return ((T "la courbe croisée {0} → {1} n'est plus celle de l'apprentissage, mais une copie de la configuration la contient. Pour retrouver cette courbe et la table, fermez l'application, gardez « {2} » sous un autre nom, puis mettez à sa place une copie de « {3} » : réglages et lecteurs redeviendront ceux de cette copie") -f $src, $tgt, [System.IO.Path]::GetFileName([string]$script:ConfigFile), $c.File) }
    return ((T "la courbe croisée {0} → {1} n'est plus celle de l'apprentissage, et aucune copie de la configuration ne la contient ; une nouvelle écriture « Soignée », mesurée par le lecteur cible, en fera apprendre une autre") -f $src, $tgt)
}

function Get-PatternRescueList([string]$src = '', [string]$tgt = '', [string]$fam = '', [switch]$Stale, [switch]$Fuller) {
    # Tables de la copie dont la cle manque au magasin (-Stale : ou n y vaut plus), une a une, cles triees ; $src, $tgt, $fam :
    # ce couple et cette famille seulement. @{ Key ; Src ; Tgt ; Fam ; Off ; Ver (versions qui valent aujourd hui, la courante
    # puis la precedente : @{ E (entree du magasin) ; Prev ; Off (sa marque « oubliee ») }) ; Why (raison, sans version valable) }
    # 12.15 (etape 12p) : -Fuller : aussi une cle dont la table du magasin vaut, avec les seules versions qui servent a plus de
    # tetes qu elle (table du magasin melee de deux courbes) ; la version qui sert au plus de tetes d abord
    $p = Get-PatternRescuePath
    if (-not $p) { return }
    $r = $script:PatternRescue
    if (-not $r -or [string]$r.Path -cne $p) { $r = Read-PatternRescue }
    foreach ($k in @($r.Items.Keys | Sort-Object)) {
        if ([string]$k -notmatch '^([^>|]+)>([^>|]+)\|(std|long)$') { continue }
        $s = [string]$Matches[1]; $t = [string]$Matches[2]; $f = [string]$Matches[3]
        if (($src -and $s -ne $src) -or ($tgt -and $t -ne $tgt) -or ($fam -and $f -ne $fam)) { continue }
        $e = Get-PatternEntry $s $t $f
        $nh = 0; if ($e) { $nh = Get-PatternHeadCount $e $s $t $f }
        if ($e -and -not $Fuller -and (-not $Stale -or $nh -gt 0)) { continue }
        $i = $r.Items[$k]; $v = @()
        foreach ($n in 'Table', 'Prev') {
            $q = $null; try { $q = ConvertFrom-PatternCfg $i[$n] } catch { $q = $null }
            $qh = 0; if ($q) { $qh = Get-PatternHeadCount $q $s $t $f }
            if ($qh -gt 0 -and (-not $Fuller -or $qh -gt $nh)) { $v += , @{ E = $q; Prev = ($n -ceq 'Prev'); Off = [string]$(if ($n -ceq 'Prev') { $i.POff } else { $i.Off }); Heads = $qh } }
        }
        if ($Fuller -and $nh -gt 0 -and $v.Count -eq 0) { continue }
        if ($Fuller -and $v.Count -eq 2 -and [int]$v[1].Heads -gt [int]$v[0].Heads) { $v = @($v[1], $v[0]) }
        @{ Key = [string]$k; Src = $s; Tgt = $t; Fam = $f; Ver = $v; Why = $(if ($v.Count) { '' } else { Get-PatternRescueWhy $i.Table $s $t $f }) }
    }
}

function Format-PatternAt([string]$at) {
    # Date et heure d un apprentissage (yyyy-MM-dd HH:mm:ss) pour l interface et le journal ; texte rendu tel quel sinon
    if ($at -match '^(\d{4})-(\d\d)-(\d\d) (\d\d:\d\d)') { return "$($Matches[3])/$($Matches[2])/$($Matches[1]) $($Matches[4])" }
    return $at
}

function Resume-PatternRescue([string]$src = '', [string]$tgt = '', [string]$fam = '', [switch]$Forgotten, [switch]$Previous, [switch]$Fuller) {
    # Regle unique de reprise, cle par cle : toute table de la copie qui manque au magasin, ou n y vaut plus, revient au magasin
    # par une version qui n est pas « oubliee » et qui vaut aujourd hui (Test-PatternUsable), une ligne de journal chacune : la
    # courante, sinon la precedente. Appels : Load-Config (toutes), Restore-CalibBack (240 ; couple et famille retablis).
    # -Forgotten (« Reprendre… ») : les oubliees aussi, celles qui manquent seulement ; -Previous : la precedente d abord ;
    # -Fuller (Restore-CalibBack seule, jamais au demarrage) : aussi une version non oubliee qui sert a plus de tetes que la
    # table du magasin. La configuration n est pas enregistree ici. Rend le nombre de tables reprises
    $n = 0
    foreach ($x in @(Get-PatternRescueList $src $tgt $fam -Stale:(-not $Forgotten) -Fuller:$Fuller)) {
        $v = @($x.Ver | Where-Object { $Forgotten -or -not $_.Off })
        if ($v.Count -eq 0) { continue }
        $e = $v[$(if ($Previous) { $v.Count - 1 } else { 0 })].E
        if ($null -eq $script:PatternTables) { $script:PatternTables = @{} }
        $script:PatternTables[$x.Key] = $e; $n++
        Append-Log ((T 'Table par motif {0} → {1} ({2}) reprise de la copie de secours (apprise le {3}).') -f $x.Src, $x.Tgt, (Get-CalibFamilyName $x.Fam), (Format-PatternAt ([string]$e.At)))
    }
    if ($n -gt 0 -and $script:PatternEnd) { try { Update-PatternEnd } catch { } }   # etape 12l : le rappel ne demande plus une mesure devenue inutile
    return $n
}

function Get-PatternTabAct([string]$src, [string]$tgt) {
    # Role du bouton de la ligne « Table apprise » pour le couple : 'resume' (« Reprendre… ») des qu une famille manque au
    # magasin et existe dans la copie de secours, sinon 'forget' (« Oublier… ») avec une table, sinon ''
    if (-not $src -or -not $tgt) { return '' }
    $p = Get-PatternRescuePath
    if ($p) {
        $r = $script:PatternRescue
        if (-not $r -or [string]$r.Path -cne $p) { $r = Read-PatternRescue }
        foreach ($f in 'std', 'long') { if ($r.Items.ContainsKey((Get-PatternKey $src $tgt $f)) -and -not (Get-PatternEntry $src $tgt $f)) { return 'resume' } }
    }
    if (Test-PatternStored $src $tgt) { return 'forget' }
    return ''
}

function Invoke-PatternResume([string]$src, [string]$tgt) {
    # Bouton « Reprendre… » : refus pendant une operation, puis confirmation qui donne, famille par famille, la date de la
    # table gardee, celle de l autre version si elle vaut encore, ou la raison qui empeche la reprise. Second bouton quand deux
    # versions valent encore, chaque bouton nommant la sienne par sa date : une table apprise a tort se defait ainsi
    # (« Oublier… », puis « Reprendre celle du … »). Le choix ne vaut que pour une famille : une fenetre par famille quand les
    # deux peuvent etre reprises et que l une a deux versions ; fermer une fenetre laisse cette famille. Rien a reprendre : la
    # raison ; une autre famille encore en place peut alors etre oubliee d ici, de meme par le second bouton quand il est libre
    # (« Oublier… » ; pris par une autre version : le texte dit comment faire). Etape 12l : second bouton encore libre : tables de
    # lecteurs absents (Get-PatternAwayBtn). Rend le nombre de tables reprises
    $l = @(Get-PatternRescueList $src $tgt)
    if ($l.Count -eq 0) { return 0 }
    $why = [string](Get-DriveEditRefusal)
    if ($why) { [void](Show-AppMessage $why (T 'Table par motif') 'OK' 'Information'); return 0 }
    $line = {
        param($x)
        $nm = Get-CalibFamilyName $x.Fam
        if ($x.Ver.Count -eq 0) { return ((T '- {0} : ne peut pas être reprise : {1}.') -f $nm, $x.Why) }
        $d = Format-PatternAt ([string]$x.Ver[0].E.At)
        if ($x.Ver.Count -ge 2) { return ((T '- {0} : apprise le {1} ; autre version, apprise le {2}.') -f $nm, $d, (Format-PatternAt ([string]$x.Ver[1].E.At))) }
        if ($x.Ver[0].Prev) { return ((T '- {0} : autre version, apprise le {1}.') -f $nm, $d) }
        return ((T '- {0} : apprise le {1}.') -f $nm, $d)
    }
    $can = @($l | Where-Object { $_.Ver.Count -gt 0 })
    if ($can.Count -eq 0) {
        $tx = (T 'Tables de la copie de secours :') + "`n" + (@($l | ForEach-Object { & $line $_ }) -join "`n")
        if (-not (Test-PatternStored $src $tgt)) {
            $aw = [string](Get-PatternAwayBtn)
            if (-not $aw) { [void](Show-AppMessage $tx (T 'Table par motif') 'OK' 'Information') }
            elseif (Show-AppConfirm -Title (T 'Table par motif') -Heading ((T 'Table par motif {0} → {1} : rien à reprendre') -f $src, $tgt) -Text $tx -GoText $aw -Level 'info' -Picto 'data' -HelpPage 'Table-par-motif') { [void](Invoke-PatternForgetAway) }
            return 0
        }
        if (Show-AppConfirm -Title (T 'Table par motif') -Heading ((T 'Table par motif {0} → {1} : rien à reprendre') -f $src, $tgt) -Text ($tx + "`n`n" + (T "La table encore en place n'est pas touchée. « Oublier… » la retire.")) -GoText (T 'Oublier…') -Level 'info' -Picto 'data' -HelpPage 'Table-par-motif') { [void](Invoke-PatternForget $src $tgt) }
        return 0
    }
    $two = @($can | Where-Object { $_.Ver.Count -ge 2 }); $n = 0; $all = $l
    $wins = 1; if ($two.Count -gt 0 -and $can.Count -gt 1) { $wins = $can.Count }
    for ($i = 0; $i -lt $wins; $i++) {
        $f = ''; $hd = (T 'Reprendre la table par motif {0} → {1} ?') -f $src, $tgt
        if ($wins -gt 1) { $f = [string]$can[$i].Fam; $all = @($can[$i]); $hd = (T 'Reprendre la table par motif {0} → {1} ({2}) ?') -f $src, $tgt, (Get-CalibFamilyName $f) }
        $tx = (T 'Tables de la copie de secours :') + "`n" + (@($all | ForEach-Object { & $line $_ }) -join "`n")
        $x = @($all | Where-Object { $_.Ver.Count -ge 2 }) | Select-Object -First 1
        $gt = (T 'Reprendre'); $alt = ''
        if ($x) { $gt = (T 'Reprendre celle du {0}') -f (Format-PatternAt ([string]$x.Ver[0].E.At)); $alt = (T 'Reprendre celle du {0}') -f (Format-PatternAt ([string]$x.Ver[1].E.At)) }
        $tx += "`n`n" + ((T "Réglage coché, les écritures soignées d'une image IPF pour le lecteur {0} l'emploieront de nouveau.") -f $tgt)
        $fgt = $false
        if (Test-PatternStored $src $tgt) {
            if ($alt) { $tx += "`n`n" + (T "La table encore en place n'est pas touchée. Pour la retirer, reprenez d'abord celle-ci : le bouton redevient « Oublier… », qui retire les deux.") }
            else { $fgt = $true; $alt = (T 'Oublier…'); $tx += "`n`n" + (T "La table encore en place n'est pas touchée. « Oublier… » la retire.") }
        }
        $aw = ''; if (-not $alt) { $aw = [string](Get-PatternAwayBtn); $alt = $aw }
        $script:ConfirmChoice = ''
        $go = [bool](Show-AppConfirm -Title (T 'Table par motif') -Heading $hd -Text $tx -GoText $gt -Level 'info' -Picto 'data' -AltText $alt -HelpPage 'Table-par-motif')
        $prev = (-not $go -and $alt -and [string]$script:ConfirmChoice -ceq 'alt')
        if ($prev -and $fgt) { [void](Invoke-PatternForget $src $tgt); return 0 }
        if ($prev -and $aw) { [void](Invoke-PatternForgetAway); return 0 }
        if ($go -or $prev) { $n += [int](Resume-PatternRescue $src $tgt $f -Forgotten -Previous:$prev) }
    }
    if ($n -eq 0) { return 0 }
    [void](Save-Config)
    Update-WritePlanUi
    return $n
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
    # Redo, de meme (etape 12j) : le controle a dit la disquette « a refaire » (Complete-WriteCheck, 170) : elle n attend aucune
    # mesure (Test-PatternWaits)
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
    if ($p.Redo) { $o['redo'] = $true }
    if (@('bad', 'other', 'part', 'rewrite', 'miss') -ccontains [string]$p.Said) { $o['said'] = [string]$p.Said }   # etape 12l : absent des parcours ordinaires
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
    $sd = ''; if (@('bad', 'other', 'part', 'rewrite', 'miss') -ccontains [string]$v.said) { $sd = [string]$v.said }   # Said (Set-PatternSaid) : absent de meme
    if ($q -eq 0) {
        $bs = ConvertFrom-PatternZoneCfg $v.base 'ns'; if ($null -eq $bs) { $bs = @{} }
        $r = @{ Q = 0.0; KL = $kl; Base = $bs }; if ($no.Count -gt 0) { $r.No = $no }; if ($ov) { $r.Over = $ov }; if ($v.redo -eq $true) { $r.Redo = $true }; if ($sd) { $r.Said = $sd }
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
    if ($v.redo -eq $true) { $r.Redo = $true }
    if ($sd) { $r.Said = $sd }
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
    # moins peut apprendre, et la disquette a une empreinte : sans elle, elle ne serait pas reconnue) ; Can (tetes qui peuvent
    # apprendre, triees) ; N (tete -> int[4], pistes utiles par zone) ; Fp ; Miss (tetes
    # ecrites sans facteur mesure sur la disquette, triees) ; Full (tetes au facteur mesure, mais que le controle a corrigees
    # sur trop de cylindres d une valeur inconnue de la mesure, Get-PatternTrackDose : correction de tete entiere surtout) }.
    # Une tete peut apprendre si les pistes que Get-PatternLearn retiendrait, toutes saines, suffisent : PatternMinTracksHead
    # en tout et PatternMinTracks dans une zone. Trop peu de pistes ecrites, sans correction : ni Miss, ni Full
    $hs = @($mem.H.Keys | ForEach-Object { [string]$_ } | Sort-Object)
    $miss = @($hs | Where-Object { $mem.Pat.KL[$_] -ne $true })
    $fp = (@($mem.Fp | Where-Object { $_ }).Count -gt 0)
    $skip = Get-PatternSkip $mem; $full = @(); $can = @(); $nz = @{}
    foreach ($lk in $hs) {
        if ($miss -contains $lk) { continue }
        $h = [int]$lk; $tab = Get-PatternWriteTab $mem.Pat $h; $n = New-Object int[] 4; $all = New-Object int[] 4
        foreach ($c in 1..79) {
            if ($skip.ContainsKey("$c.$lk")) { continue }
            $z = Get-PatternZone $c; $all[$z]++
            if ($null -ne (Get-PatternTrackDose $mem $h $c $tab)) { $n[$z]++ }
        }
        $ok = @(foreach ($q in $n, $all) { $s = $q | Measure-Object -Sum -Maximum; ($s.Sum -ge [int]$script:PatternMinTracksHead -and $s.Maximum -ge [int]$script:PatternMinTracks) })
        $nz[$lk] = $n
        if ($ok[0]) { $can += $lk } elseif ($ok[1]) { $full += $lk }
    }
    return @{ Learn = ($fp -and $can.Count -gt 0); Can = $can; N = $nz; Fp = $fp; Miss = $miss; Full = $full }
}

function Get-PatternMemLines($st) {
    # Lignes de journal des tetes qui n apprendront pas la table ($st : Get-PatternMemState), chacune avec ce qu il faut faire,
    # les memes a la fin de l ecriture (Complete-TargetWriteMemory, 172) et a la mesure (Invoke-PatternLearn)
    foreach ($lk in @($st.Miss)) { ((T 'Table par motif, tête {0} non apprise : facteur de la disquette non mesuré sur elle.') -f $lk) + ' ' + (T "Pour l'apprendre, réécrivez l'image en « Soignée », disquette mesurée sur l'image à écrire avant l'écriture.") }
    # Etape 12o : reglage deja decoche : il ne reste qu a reecrire
    foreach ($lk in @($st.Full)) { ((T "Table par motif, tête {0} non apprise : corrigée au contrôle après écriture sur toute son étendue ou presque, d'une valeur que la mesure ne sait pas retirer.") -f $lk) + ' ' + $(if (Get-Setting 'targetHeadFix') { (T "Pour l'apprendre, décochez « {0} » dans la page « Paramètres », puis réécrivez l'image.") -f (T "Corriger une tête écartée de l'attendu (lecteur cible)") } else { (T "Pour l'apprendre, réécrivez l'image en « Soignée », disquette mesurée sur l'image à écrire avant l'écriture.") }) }
}

function Get-PatternMemWhy($mem, [string]$src, [string]$tgt) {
    # Raison, connue sans mesure, pour laquelle une ecriture dont la memoire porte Pat n apprendra plus la table ; '' sinon.
    # Aucune ecriture plus recente pour ce lecteur, de quelque lecteur que ce soit, dont la memoire n a pas d empreinte (sans
    # controle apres ecriture, par exemple) : elle a pu reecrire cette disquette avec la meme image, et sa memoire ne peut pas
    # dire que c est une autre. Ecriture d une autre image (nom du fichier) : admise, l empreinte montre que la disquette porte
    # encore le contenu de celle-ci. Etape 12g : cette memoire sans empreinte peut avoir ete remplacee depuis par celle d une
    # troisieme ecriture (Get-TargetWriteOlder, 172) : la memoire mesuree en garde la date (Pat.Over). Puis : regle de la courbe
    # ecrite, calcul et courbe croisee de l ecriture encore ceux d aujourd hui, pour chaque tete qui pourrait apprendre
    $wd = ConvertTo-RecalDate ([string]$mem.At)
    $ovT = (T "une écriture plus récente pour ce lecteur ({0}) n'a pas gardé de quoi reconnaître sa disquette : celle-ci a peut-être été réécrite depuis")
    if ([string]$mem.Pat.Over) { return ($ovT -f "$($mem.Pat.Over)") }
    foreach ($k in @($script:LastTargetWrites.Keys)) {
        $x = Split-CrossDrive ([string]$k)
        if (-not $x -or [string]$x.Tgt -cne $tgt) { continue }
        $m = $script:LastTargetWrites[$k]
        foreach ($o in @(@($m) + @($m.Older))) {
            if ($o -and [string]$o.Image -and [string]$mem.Image -and [string]$o.Image -ine [string]$mem.Image) { continue }
            if ($o -and @($o.Fp | Where-Object { $_ }).Count -eq 0 -and (ConvertTo-RecalDate ([string]$o.At)) -gt $wd) { return ($ovT -f "$($o.Date)") }
        }
    }
    $chg = ($mem.OldRule -eq $true -or [string]$mem.Calc -cne [string]$script:CalibCalc -or [string]$mem.Rule -cne [string]$script:TargetRule)
    foreach ($h in @($mem.H.Keys)) { if ($mem.Pat.KL["$h"] -eq $true -and -not (Get-PatternCurveKey $mem $src $tgt "$h")) { $chg = $true } }
    if ($chg) { return (T "table ou courbe changée depuis l'écriture") }
    return ''
}

# --- Ecritures en attente d apprentissage --------------------------------------------------------------------------
function Get-PatternFpKey($mem) {
    # Piste de l empreinte d une ecriture (FpTn, 172), cle 'c.h'
    return "$([math]::Floor([int]$mem.FpTn / 2)).$([int]$mem.FpTn % 2)"
}

function Get-PatternMissing($st, $has) {
    # Parties qu une ecriture peut faire apprendre ($st : Get-PatternMemState) et que $has n a pas (tete -> bool[4], zones
    # apprises ; absente : aucune), dites une a une : « tete 1 », « tete 0, cylindres 65-79 ». Zone : seulement celles ou
    # l ecriture a PatternMinTracks pistes utiles
    foreach ($lk in @($st.Can)) {
        $z0 = $has[$lk]
        if (-not $z0) { (T 'tête {0}') -f $lk; continue }
        $c = @(foreach ($z in 0..3) { if ([int]$st.N[$lk][$z] -ge [int]$script:PatternMinTracks -and -not $z0[$z]) { "$([int]$script:PatternZones[$z][0])-$([int]$script:PatternZones[$z][1])" } })
        if ($c.Count -gt 0) { (T 'tête {0}, cylindres {1}') -f $lk, ($c -join ', ') }
    }
}

function Get-PatternLacks($mem, [string]$src, [string]$tgt) {
    # Parties qu une mesure de cette ecriture apprendrait et que la table valable d aujourd hui n a pas (Get-PatternMissing)
    $has = @{}; foreach ($h in 0, 1) { $t = Get-PatternTable $src $tgt ([string]$mem.Fam) $h; if ($t) { $has["$h"] = $t.Has } }
    return @(Get-PatternMissing (Get-PatternMemState $mem) $has)
}

function Test-PatternNeeds($mem, [string]$src, [string]$tgt) {
    # Une tete, ou une zone, que cette ecriture peut faire apprendre n a pas de table valable
    return (@(Get-PatternLacks $mem $src $tgt).Count -gt 0)
}

function Test-PatternWaits($mem, [string]$src, [string]$tgt, [switch]$NoFp) {
    # L ecriture attend une mesure du lecteur cible qui apprendrait une table manquante : memoire avec Pat et empreinte, encore
    # bonne a apprendre (Get-PatternMemWhy) ; ecriture « a refaire » (Pat.Redo) : non. -NoFp : sans regarder l empreinte
    if (-not $mem -or -not $mem.Pat -or $mem.Pat.Redo -or -not $mem.Slow -or (-not $NoFp -and @($mem.Fp | Where-Object { $_ }).Count -eq 0)) { return $false }
    if (Get-PatternMemWhy $mem $src $tgt) { return $false }
    return [bool](Test-PatternNeeds $mem $src $tgt)
}

function Get-PatternWaiting([string]$tgt) {
    # Toutes les ecritures gardees en memoire pour le lecteur cible $tgt, plus anciennes comprises, qui attendent encore leur
    # mesure (Test-PatternWaits), de la plus recente a la plus ancienne : @{ Src ; Tgt ; Mem ; D }. Etape 12l : sans celles dont
    # une mesure a deja montre qu elle n apprendra rien de plus (Get-PatternSpent)
    if (-not $tgt -or $null -eq $script:LastTargetWrites) { return }
    $l = @(foreach ($k in @($script:LastTargetWrites.Keys)) {
            $x = Split-CrossDrive ([string]$k)
            if (-not $x -or [string]$x.Tgt -cne $tgt -or -not $script:LastTargetWrites[$k]) { continue }
            foreach ($m in @(@($script:LastTargetWrites[$k]) + @($script:LastTargetWrites[$k].Older))) {
                if ((Test-PatternWaits $m ([string]$x.Src) $tgt) -and -not (Get-PatternSpent $m ([string]$x.Src) $tgt)) { @{ Src = [string]$x.Src; Tgt = $tgt; Mem = $m; D = (ConvertTo-RecalDate ([string]$m.At)) } }
            }
        })
    $l | Sort-Object @{ Expression = { $_.D }; Descending = $true }
}

function Get-PatternRedo([string]$tgt) {
    # Etape 12l : ecritures « a refaire » (Pat.Redo) gardees en memoire pour le lecteur cible $tgt, d une famille sans table
    # complete, de la plus recente a la plus ancienne (forme de Get-PatternWaiting) ; empreinte non exigee. Image
    # reecrite depuis sans ce verdict : elle est deja refaite, rien. Etape 12m : ecriture deja apprise dans la seance : rien
    if (-not $tgt -or $null -eq $script:LastTargetWrites) { return }
    $l = @(foreach ($k in @($script:LastTargetWrites.Keys)) {
            $x = Split-CrossDrive ([string]$k)
            if (-not $x -or [string]$x.Tgt -cne $tgt -or -not $script:LastTargetWrites[$k]) { continue }
            foreach ($m in @(@($script:LastTargetWrites[$k]) + @($script:LastTargetWrites[$k].Older))) { if ($m) { @{ Src = [string]$x.Src; Tgt = $tgt; Mem = $m; D = (ConvertTo-RecalDate ([string]$m.At)) } } }
        })
    $done = @{}
    foreach ($x in @($l | Sort-Object @{ Expression = { $_.D }; Descending = $true })) {
        if (-not $x.Mem.Pat -or -not $x.Mem.Pat.Redo) { $done[[string]$x.Mem.Image] = $true; continue }
        if ($x.Mem.Slow -and -not $done.ContainsKey([string]$x.Mem.Image) -and [string](Get-PatternSaid $x.Mem) -cne 'done' -and @(Get-PatternGaps $x.Src $tgt ([string]$x.Mem.Fam) @(0, 1)).Count -gt 0) { $x }
    }
}

function Get-PatternRedoText($w, [string]$tgt) {
    # Etape 12l : ce qu il faut faire quand la disquette mesuree peut etre celle d une ecriture « a refaire » ($w : Get-PatternRedo).
    # Toujours au conditionnel : l empreinte dit le meme contenu, pas la meme disquette, et une disquette mal ecrite n est
    # souvent pas reconnue. Rien de plus a apprendre : la mesure n est pas demandee
    $t = (T "Écrivez l'image sur une autre disquette, si la disquette mesurée vient d'une écriture à refaire :")
    if (@($w | Where-Object { @(Get-PatternGaps $_.Src $tgt ([string]$_.Mem.Fam) @(0, 1)).Count -gt 0 }).Count -gt 0) { $t = (T "Écrivez l'image sur une autre disquette, puis mesurez-la avec le lecteur {0}, si la disquette mesurée vient d'une écriture à refaire :") -f $tgt }
    return ($t + "`n" + (Get-PatternWaitText $w))
}

function Test-PatternCover($mem, $has) {
    # Les pistes $has (cles 'c.h') suffisent-elles pour apprendre de cette ecriture tout ce qu elle peut donner ? Piste
    # d empreinte comprise, et pour chaque tete qui peut apprendre PatternMinTracksHead pistes utiles, dont PatternMinTracks
    # dans chaque zone ou l ecriture en a autant. Pistes supposees saines
    if (-not $has.ContainsKey((Get-PatternFpKey $mem))) { return $false }
    $skip = Get-PatternSkip $mem; $mn = [int]$script:PatternMinTracks
    foreach ($lk in @((Get-PatternMemState $mem).Can)) {
        $h = [int]$lk; $tab = Get-PatternWriteTab $mem.Pat $h; $all = New-Object int[] 4; $got = New-Object int[] 4
        foreach ($c in 1..79) {
            if ($skip.ContainsKey("$c.$lk") -or $null -eq (Get-PatternTrackDose $mem $h $c $tab)) { continue }
            $z = Get-PatternZone $c; $all[$z]++; if ($has.ContainsKey("$c.$lk")) { $got[$z]++ }
        }
        if ($got[0] + $got[1] + $got[2] + $got[3] -lt [int]$script:PatternMinTracksHead) { return $false }
        foreach ($z in 0..3) { if ($all[$z] -ge $mn -and $got[$z] -lt $mn) { return $false } }
    }
    return $true
}

function Get-PatternWaitText($w) {
    # Liste des ecritures en attente de mesure ($w : Get-PatternWaiting), une par ligne
    return (@($w | ForEach-Object { (T '- {0} : « {1} », écrite par le lecteur {2}') -f "$($_.Mem.Date)", "$($_.Mem.Image)", $_.Src }) -join "`n")
}

function Confirm-PatternMeasure {
    # « MESURER LA DISQUETTE » (530), mesure simple : des ecritures gardees pour ce lecteur attendent-elles une mesure que la
    # selection ne permettrait pas d apprendre ? Elles sont alors toutes listees, car la disquette inseree peut etre n importe
    # laquelle, ou une autre. « Mesurer les 80 cylindres » : « Complet (0-79) » et les deux tetes choisis dans l onglet ;
    # « Garder ma selection » : rien ne change. Rend faux si la fenetre est fermee : aucune mesure. Aucune question sans ecriture
    # en attente, avec une selection suffisante, reglage decoche, en mesure continue, ou quand la mesure ne partirait pas ;
    # apres « Garder ma selection », aucune non plus de la seance tant qu aucune nouvelle ecriture ne s ajoute (etape 12j).
    # $script:PatternAsk (560) : mesure faite pour apprendre, dont Invoke-PatternLearn montre le resultat meme sans rien
    # reconnaitre
    $script:PatternAsk = $false
    try {
        if (-not (Test-PatternOn) -or $script:AlignLoop -or ($script:GwProc -and -not $script:GwProc.HasExited)) { return $true }
        $cy = @(Get-AlignCyls); if ($cy.Count -eq 0) { return $true }
        $tgt = [string]$cmbDrive.Text; $w = @(Get-PatternWaiting $tgt)
        $has = @{}; foreach ($c in $cy) { foreach ($h in @([string]$cmbAlHead.Text -split '\+')) { $has["$c.$h"] = $true } }
        $keep = { param($x) "keep|$($x.Src)>$tgt|$($x.Mem.At)" }; $told = $script:PatternTold; if ($null -eq $told) { $told = @{} }
        if (@($w | Where-Object { -not (Test-PatternCover $_.Mem $has) -and -not $told.ContainsKey((& $keep $_)) }).Count -eq 0) { return $true }
        $l = Get-PatternWaitText $w
        $t = ((T "Disquettes écrites pour le lecteur {0}, dont la mesure peut lui apprendre la table par motif :") -f $tgt) + "`n" + $l + "`n`n" +
             (T "Votre sélection n'y suffit pas. Si la disquette insérée est l'une d'elles, mesurez les 80 cylindres des deux têtes : comptez environ 3 minutes. Sinon, gardez votre sélection.")
    } catch { Append-Log ((T 'Table par motif : écritures en attente non examinées ({0}).') -f ([string]$_.Exception.Message).TrimEnd('.', ' ')); return $true }
    $script:ConfirmChoice = ''
    if (Show-AppConfirm -Title (T 'Table par motif') -Heading (T 'Mesurer les 80 cylindres pour apprendre la table ?') -Text $t -GoText (T 'Mesurer les 80 cylindres') -Level 'info' -Picto 'data' -AltText (T 'Garder ma sélection') -HelpPage 'Table-par-motif') {
        $cmbAlPreset.SelectedIndex = 2; $txtAlCyls.Text = (0..79) -join ','; $cmbAlHead.SelectedIndex = 2
        $script:PatternAsk = $true
        return $true
    }
    if ([string]$script:ConfirmChoice -cne 'alt') { return $false }
    foreach ($x in $w) { [void](Test-PatternFirst (& $keep $x)) }
    return $true
}

function Get-PatternLostLine($prev, [string]$src, [string]$tgt) {
    # Ecriture interrompue (Complete-TargetWriteMemory, 172) : ligne qui dit combien d ecritures precedentes du couple, retirees de
    # la memoire avec elle ($prev : Set-TargetWritePending), attendaient encore leur mesure ; '' sans aucune, ou reglage decoche
    if (-not $prev -or -not (Test-PatternOn)) { return '' }
    $n = @(@(@($prev) + @($prev.Older)) | Where-Object { Test-PatternWaits $_ $src $tgt }).Count
    if ($n -eq 0) { return '' }
    return ((T 'Réécrivez {0} disquette(s) écrite(s) avant pour le lecteur {1} : la table par motif ne peut plus être apprise de leur écriture actuelle.') -f "$n", $tgt)
}

function Get-PatternOverLines($over, [string]$tgt) {
    # Fin d une ecriture sans empreinte (Complete-TargetWriteMemory, 172 ; « Rapide », ou sans controle) : une ligne par ecriture de la
    # meme image qui attendait sa mesure et qui ne peut plus rien apprendre ($over : @{ S (lecteur qui l a ecrite) ; M (memoire) },
    # Pat.Over pose). Pour le journal et l ecran de fin : les deux pages en donnent deja le remede (Get-PatternStale)
    foreach ($o in @($over)) {
        $m = $o.M; $w = @(Get-PatternWaiting $tgt | Where-Object { [string]$_.Src -ceq [string]$o.S -and [string]$_.Mem.Fam -ceq [string]$m.Fam }) | Select-Object -First 1
        $l = $(if ($w) { (T "Mesurez la disquette du {4} (« {5} ») avec le lecteur {2}, pas celle du {0} (« {1} ») : l'écriture qui vient de finir n'a pas gardé de quoi reconnaître sa disquette. Elle a peut-être remplacé celle du {0}, dont la table par motif ne peut donc plus être apprise.") }
               else { (T "Réécrivez « {1} » en « Soignée » avec le lecteur {3}, « Contrôler toutes les pistes » coché, disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {2} : l'écriture qui vient de finir n'a pas gardé de quoi reconnaître sa disquette. Elle a peut-être remplacé celle du {0}, dont la table par motif ne peut donc plus être apprise.") })
        $l -f "$($m.Date)", "$($m.Image)", $tgt, [string]$o.S, "$($w.Mem.Date)", "$($w.Mem.Image)"
    }
}

function Get-PatternDropLines($p, $prev, [string]$src, [string]$tgt) {
    # Fin d une ecriture (Complete-TargetWriteMemory, 172) : une ligne par ecriture precedente du couple ($prev, avec ses Older)
    # qui attendait encore sa mesure et que la limite de memoires par couple (Get-TargetWriteOlder) vient de retirer. Meme
    # disquette reecrite : rien, la nouvelle ecriture la remplace ; etape 12m : sauf si la nouvelle est « a refaire », ou n attend
    # aucune mesure (disquette non mesuree avant l ecriture, ecriture rapide), car l empreinte dit le meme contenu et non la meme
    # disquette : la perte est dite. Ecriture remplacee qui n apprenait deja plus rien, remede montre dans les pages
    # (Get-PatternStaleCure) : il reste montre, sauf si une autre ecriture du couple et de la famille a sa propre consigne.
    # Etape 12o : un reglage a decocher est toujours dit ici ; ConvertTo-PatternShown l adapte au reglage au moment de le montrer
    if (-not $prev -or -not (Test-PatternOn)) { return }
    $kept = @{}; foreach ($m in @($p.Older)) { if ($m) { $kept[[string]$m.At] = $true } }
    foreach ($m in @(@($prev) + @($prev.Older))) {
        if (-not $m -or $kept.ContainsKey([string]$m.At)) { continue }
        $sm = Test-TargetWriteFpSame $p $m; $cu = ''; if ($sm) { $cu = [string](Get-PatternStaleCure $m $src $tgt) }
        if ($cu) {
            if ((Test-PatternWaits $p $src $tgt) -or @(@(Get-PatternWaiting $tgt) + @(Get-PatternStale $tgt $null) | Where-Object { $_ -and [string]$_.Src -ceq $src -and [string]$_.Mem.Fam -ceq [string]$m.Fam }).Count -gt 0) { continue }
            (Get-PatternCure $cu $tgt -Ask) + ' ' + ((T "L'écriture de « {1} » qui vient de finir ne peut pas apporter ce qui manque à la table par motif, et elle remplace en mémoire celle du {0}, qui ne le pouvait pas non plus.") -f "$($m.Date)", "$($m.Image)")
            continue
        }
        if (-not (Test-PatternWaits $m $src $tgt)) { continue }
        if ($sm) {
            if (Get-PatternSpent $m $src $tgt) { continue }
            if ($p.Pat -and $p.Pat.Redo) { (T "Réécrivez « {1} » en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {2} : l'écriture qui vient de finir est à refaire, et elle remplace en mémoire celle du {0}, même faite sur une autre disquette, qui pouvait faire apprendre la table par motif.") -f "$($m.Date)", "$($m.Image)", $tgt }
            elseif (-not (Test-PatternWaits $p $src $tgt)) { (T "Réécrivez « {1} » en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {2} : l'écriture qui vient de finir ne peut pas faire apprendre la table par motif, et elle remplace en mémoire celle du {0}, même faite sur une autre disquette, qui le pouvait.") -f "$($m.Date)", "$($m.Image)", $tgt }
            continue
        }
        $w = @(@(@($p) + @($p.Older)) | Where-Object { $_ -and [string]$_.Fam -ceq [string]$m.Fam -and (Test-PatternWaits $_ $src $tgt) -and -not (Get-PatternSpent $_ $src $tgt) }) | Select-Object -First 1
        # Etape 12l : ce qu il faut faire d abord, la raison ensuite
        $l = $(if ($w) { (T "Mesurez la disquette du {6} (« {7} ») avec le lecteur {1}, pas celle du {3} (« {4} ») : cette écriture n'est plus gardée en mémoire ({5} au plus par couple de lecteurs) et ne peut plus faire apprendre la table par motif {0} → {1} ({2}).") }
               else { (T "Réécrivez « {4} » en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {1} : l'écriture du {3} n'est plus gardée en mémoire ({5} au plus par couple de lecteurs) et ne peut plus faire apprendre la table par motif {0} → {1} ({2}).") })
        $l -f $src, $tgt, (Get-CalibFamilyName ([string]$m.Fam)), "$($m.Date)", "$($m.Image)", "$([int]$script:TargetWriteMemMax)", "$($w.Date)", "$($w.Image)"
    }
}

function Add-PatternRunNote([string]$text) {
    # Ligne de fin d ecriture (Complete-TargetWriteMemory, 172) a montrer aussi a l ecran de fin (Get-PatternRunAdvice) quand
    # l ecriture vient de la page « Ecrire » ; Set-PatternEnd la montre dans les deux autres pages
    if (-not $text -or -not $script:WrRun -or $script:WrRun.Done) { return }
    $script:WrRun.PatNote = @(@($script:WrRun.PatNote) + @($text) | Where-Object { $_ })
}

# Etape 12j : ce que l ecran de fin dit de la table, pour une ecriture lancee de l onglet « Ecriture », et l effet d une mesure :
# texte entier dans la page, jamais une fenetre (la fin d une ecriture vient du minuteur, 600). Deux etiquettes, cachees sans
# texte : $lblWPat (onglet « Ecriture », 520) et $lblAlPat (page « Qualite & alignement », 530, ou un controle laisse
# l utilisateur). $script:PatternEnd (560) : @{ Text ; Wait (la disquette qui vient d etre ecrite est a mesurer) ; Img ; Tgt ;
# Lost (lignes des disquettes perdues, comprises dans Text) ; etape 12m : Own (mesure de la disquette qui vient d etre ecrite,
# debut de Text) ; Ts (lecteurs cibles dont Text demande une mesure) ; Re (Text demande de reecrire) ; Rn (images a reecrire, @{ D
# (lecteur cible) ; N } ; vide quand Lost en demande d autres) ; etape 12n : Ot (lecteurs cibles pour lesquels Text demande d ecrire
# une autre image) ; Fu (images a reecrire, un reglage decoche d abord, @{ D ; N ('' : inconnu) }) } de la derniere ecriture
# ou $null ; $script:PatternNote : texte de la derniere mesure ; $script:PatternNext (etape 12l) : une
# ecriture vient de finir, l annonce parle de la prochaine ; $script:PatternSaid (etape 12m) : ecritures que le rappel a nommees
# dans la seance, « identifiant|image » -> '', 'bad' ou 'other' (mesure refusee, Get-PatternCure), 'part' (table apprise en partie,
# une nouvelle mesure n en apprendrait pas plus), 'done' (« a refaire », famille complete). 'bad', 'other' et 'part' sont gardes
# aussi avec la memoire de l ecriture (Pat.Said), car l application est fermee entre l ecriture et la mesure ; de meme 'rewrite',
# pour une ecriture nommee par le rappel qui n apprendra plus (courbe croisee refaite : Get-PatternStale) ; etape 12n : 'miss',
# aucune tete de l ecriture ne peut apprendre (facteur non mesure sur la disquette, tete corrigee), ou une seule des deux
function Get-PatternSaid($mem) {
    # Etape 12m : etat de cette ecriture dans la seance ($script:PatternSaid), sinon celui garde avec elle ; $null : aucun
    if (-not $mem) { return $null }
    $s = $null; if ($null -ne $script:PatternSaid) { $s = $script:PatternSaid["$($mem.Id)|$($mem.Image)"] }
    if ($null -eq $s -and $mem.Pat -and [string]$mem.Pat.Said) { $s = [string]$mem.Pat.Said }
    return $s
}

function Get-PatternSpent($mem, [string]$src, [string]$tgt) {
    # Remede ('bad' ou 'other', Get-PatternCure) d une ecriture dont une mesure a deja montre qu une autre n apprendra rien de
    # plus ; '' sinon. 'part' ne vaut que tant que la table de la famille vaut encore : oubliee, la mesure la rapprendrait
    $c = [string](Get-PatternSaid $mem)
    if ($c -ceq 'part') { if (Test-PatternUsable (Get-PatternEntry $src $tgt ([string]$mem.Fam)) $src $tgt ([string]$mem.Fam)) { return 'other' }; return '' }
    if (@('bad', 'other') -ccontains $c) { return $c }
    return ''
}

function Set-PatternSaid($mem, [string]$st = '', [switch]$Keep) {
    # -Keep : un etat deja pose est garde
    if ($null -eq $script:PatternSaid) { $script:PatternSaid = @{} }
    if (-not $mem -or ($Keep -and $null -ne (Get-PatternSaid $mem))) { return }
    $script:PatternSaid["$($mem.Id)|$($mem.Image)"] = $st
    if ($mem.Pat) { if (@('bad', 'other', 'part', 'miss') -ccontains $st) { $mem.Pat.Said = $st } else { $mem.Pat.Remove('Said') } }
}

function Get-PatternStaleCure($mem, [string]$src, [string]$tgt) {
    # Remede (Get-PatternCure) d une ecriture nommee par le rappel et que la mesure n apprendra pas, tant qu il lui manque une
    # table ; '' sinon (Get-PatternStale)
    $c = Get-PatternSaid $mem
    if ($null -eq $c -or $c -ceq 'done' -or -not $mem.Pat -or $mem.Pat.Redo -or -not $mem.Slow -or @($mem.Fp | Where-Object { $_ }).Count -eq 0) { return '' }
    # Etape 12n : tetes qui ne peuvent pas apprendre : rien a comparer (Test-PatternNeeds), leur table dit ce qui manque
    if ($c -ceq 'miss') { $st = Get-PatternMemState $mem; foreach ($q in 'Full', 'Miss') { if (@(Get-PatternGaps $src $tgt ([string]$mem.Fam) @($st[$q])).Count -gt 0) { return $q.ToLowerInvariant() } }; return '' }
    $c = $(if (Get-PatternMemWhy $mem $src $tgt) { 'rewrite' } else { [string](Get-PatternSpent $mem $src $tgt) })
    if (-not $c -or -not (Test-PatternNeeds $mem $src $tgt)) { return '' }
    return $c
}

function Get-PatternStale([string]$tgt, $w) {
    # Etape 12m : ecritures pour le lecteur cible $tgt que la mesure n apprendra pas : nommees par le rappel dans la seance et
    # courbe croisee refaite depuis (Get-PatternMemWhy), ou mesure deja refusee ou sans plus rien a apprendre
    # (Get-PatternSpent), meme dans une seance d avant ; forme de Get-PatternWaiting, et Cure
    # (Get-PatternCure). La plus recente de chaque couple et famille, tant qu il lui manque une table et qu aucune ecriture de
    # $w (qui attendent leur mesure) ne peut la donner
    if ($null -eq $script:LastTargetWrites) { return }
    $l = @(foreach ($k in @($script:LastTargetWrites.Keys)) {
            $x = Split-CrossDrive ([string]$k)
            if (-not $x -or [string]$x.Tgt -cne $tgt -or -not $script:LastTargetWrites[$k]) { continue }
            foreach ($m in @(@($script:LastTargetWrites[$k]) + @($script:LastTargetWrites[$k].Older))) {
                if (-not $m) { continue }
                $c = [string](Get-PatternStaleCure $m ([string]$x.Src) $tgt); if (-not $c) { continue }
                if ($c -ceq 'rewrite' -and -not [string]$m.Pat.Said) { $m.Pat.Said = $c }   # rappele aussi au demarrage suivant
                @{ Src = [string]$x.Src; Tgt = $tgt; Mem = $m; D = (ConvertTo-RecalDate ([string]$m.At)); Cure = $c }
            }
        })
    $seen = @{}; foreach ($q in @($w)) { if ($q) { $seen["$($q.Src)|$($q.Mem.Fam)"] = $true } }
    foreach ($q in @($l | Sort-Object @{ Expression = { $_.D }; Descending = $true })) { $f = "$($q.Src)|$($q.Mem.Fam)"; if (-not $seen.ContainsKey($f)) { $seen[$f] = $true; $q } }
}

function Get-PatternStillEnd([string]$tgt, $but = $null, [switch]$Other) {
    # Etape 12l : rappel ($script:PatternEnd) qui nomme les ecritures qui attendent encore leur mesure (Get-PatternWaiting), une
    # liste par lecteur cible, $tgt d abord (-Other : les autres seuls), $but exceptee (memoire de celle qui vient d etre ecrite
    # ou mesuree) ; $null quand plus rien n attend. Etape 12m : puis celles que la mesure n apprendra pas (Get-PatternStale),
    # avec leur remede au lieu d une mesure ; etape 12n : ecrire une autre image ('other') n est pas reecrire la disquette (Ot), et
    # un reglage a decocher avant de reecrire ('full') est dit a part (Fu) ; etape 12o : deja decoche, c est reecrire (Rn)
    $ts = @(if ($tgt -and -not $Other) { $tgt })
    if ($script:LastTargetWrites) { foreach ($k in @($script:LastTargetWrites.Keys | Sort-Object)) { $x = Split-CrossDrive ([string]$k); if ($x -and [string]$x.Tgt -cne $tgt -and $ts -cnotcontains [string]$x.Tgt) { $ts += [string]$x.Tgt } } }
    $mt = @(); $re = $false; $st = @(); $rn = @(); $ot = @(); $fu = @()
    $l = @(foreach ($d in $ts) {
            $a = @(Get-PatternWaiting $d); $w = @($a | Where-Object { -not [object]::ReferenceEquals($_.Mem, $but) })
            foreach ($x in @(Get-PatternStale $d $a)) {
                $q = (T "La table par motif ne peut pas être apprise de l'écriture actuelle :"); $f = [string]$x.Mem.Fam
                $no = (@('miss', 'full') -ccontains $x.Cure)
                if (Test-PatternUsable (Get-PatternEntry $x.Src $d $f) $x.Src $d $f) { $q = (T "La table par motif ne peut pas être complétée avec l'écriture actuelle (il manque : {0}) :") -f (@(if ($no) { Get-PatternGaps $x.Src $d $f @($x.Mem.H.Keys | Sort-Object) } else { Get-PatternLacks $x.Mem $x.Src $d }) -join (T ' ; ')) }
                if ($no) {
                    $mi = @((Get-PatternMemState $x.Mem).Miss)
                    $q = $(if ($x.Cure -ceq 'full') { (T 'Le contrôle a corrigé cette écriture sur toute une tête ou presque.') } elseif ($mi.Count -lt $x.Mem.H.Count) { (T 'Cette écriture a été faite sans facteur mesuré sur la tête {0} de sa disquette.') -f ($mi -join ', ') } else { (T "Cette écriture a été faite sans facteur mesuré sur sa disquette.") }) + ' ' + $q
                }
                $nm = @{ D = $d; N = [System.IO.Path]::GetFileNameWithoutExtension([string]$x.Mem.Image) }
                if ($x.Cure -ceq 'other') { if ($ot -cnotcontains $d) { $ot += $d } } elseif ($x.Cure -ceq 'full' -and (Get-Setting 'targetHeadFix')) { $fu += , $nm } else { $re = $true; $rn += , $nm }
                $st += (Get-PatternCure $x.Cure $d) + ' ' + $q + "`n" + (Get-PatternWaitText $x)
            }
            foreach ($x in $w) { Set-PatternSaid $x.Mem -Keep }
            if ($w.Count -gt 0) { $mt += $d; ((T "Avant de rendre le lecteur {0}, mesurez avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) les disquettes qui peuvent encore faire apprendre la table par motif :") -f $d) + "`n" + (Get-PatternWaitText $w) }
        })
    $l += $st; if ($l.Count -eq 0) { return $null }
    return @{ Text = ($l -join "`n"); Wait = $false; Img = ''; Tgt = $tgt; Lost = ''; Own = ''; Ts = $mt; Re = $re; Rn = $rn; Ot = $ot; Fu = $fu; But = $but }
}

function ConvertTo-PatternShown([string]$lost, [string]$tgt) {
    # Etape 12o : lignes des disquettes perdues (Get-PatternDropLines) telles qu elles sont montrees : reglage targetHeadFix deja
    # decoche, « Decochez… » devient « Reecrivez… » ; coche : telles quelles
    if (-not $lost -or (Get-Setting 'targetHeadFix')) { return $lost }
    $o = [string](Get-PatternCure 'full' $tgt -Ask); $r = [string](Get-PatternCure 'rewrite' $tgt)
    return (@(foreach ($x in @($lost -split "`n")) { if ($x.StartsWith($o, [System.StringComparison]::Ordinal)) { $r + $x.Substring($o.Length) } else { $x } }) -join "`n")
}

function Add-PatternEndLost($e, [string]$lost, [string]$tgt) {
    # Rappel $e (ou $null) avec les lignes des disquettes perdues ; $null sans rien a dire. Etape 12m : apres la mesure de la
    # disquette qui vient d etre ecrite, avant les listes, qui les cachaient dans une petite page. Etape 12n : une perte dont le
    # remede est une autre image ne demande pas de reecrire (Ot), un reglage a decocher d abord est dit a part (Fu). Etape 12o :
    # reglage decoche : la ligne montree dit seulement de reecrire (ConvertTo-PatternShown) ; Lost garde la ligne d origine
    if (-not $lost) { return $e }
    $raw = $lost; $lost = [string](ConvertTo-PatternShown $lost $tgt)
    $m = (T "Mesurez la disquette du {6} (« {7} ») avec le lecteur {1}, pas celle du {3} (« {4} ») : cette écriture n'est plus gardée en mémoire ({5} au plus par couple de lecteurs) et ne peut plus faire apprendre la table par motif {0} → {1} ({2}).")
    $m = $m.Substring(0, $m.IndexOf('{')); $ll = @($lost -split "`n" | Where-Object { $_ -and -not $_.StartsWith($m, [System.StringComparison]::Ordinal) })
    $o = [string](Get-PatternCure 'other' $tgt); $lo = @($ll | Where-Object { $_.StartsWith($o, [System.StringComparison]::Ordinal) }); $ot = @(if ($lo.Count -gt 0) { $tgt })
    $o = [string](Get-PatternCure 'full' $tgt -Ask); $lf = @($ll | Where-Object { $_.StartsWith($o, [System.StringComparison]::Ordinal) }); $fu = @(if ($lf.Count -gt 0) { @{ D = $tgt; N = '' } }); $re = ($ll.Count -gt $lo.Count + $lf.Count)
    if (-not $e) { return @{ Text = $lost; Wait = $false; Img = ''; Tgt = $tgt; Lost = $raw; Own = ''; Ts = @(); Re = $re; Ot = $ot; Fu = $fu } }
    $own = [string]$e.Own; $l = ([string]$e.Text).Substring($own.Length).TrimStart([char]10)
    $e.Text = (@($own, $lost, $l) | Where-Object { $_ }) -join "`n"; $e.Lost = $raw; $e.Re = [bool]($e.Re -or $re); if ($re) { $e.Rn = @() }; $e.Ot = @(@($e.Ot) + $ot | Where-Object { $_ } | Select-Object -Unique); $e.Fu = @(@($e.Fu) + $fu | Where-Object { $_ })
    return $e
}

function Update-PatternEnd([string]$tgt = '') {
    # Table reprise de la copie de secours (Resume-PatternRescue) : le rappel montre ne nomme plus que les ecritures qui attendent
    # encore, et garde les disquettes perdues. Etape 12m : aussi quand une courbe croisee change (Set-DriveCurve, 240), quand un
    # lecteur est renomme ou supprime (Rename-PatternNotes) et apres une mesure refusee ; $tgt : lecteur cible, pour un rappel qui
    # n existait pas encore. La meme image reste annoncee « a mesurer » tant que son ecriture attend. Etape 12o : aussi quand le
    # reglage targetHeadFix change (Update-SettingDependents, 120)
    $e = $script:PatternEnd; if (-not $e) { if (-not $tgt) { return }; $e = @{ Tgt = $tgt; Lost = ''; Wait = $false; Img = '' } }
    $n = Add-PatternEndLost (Get-PatternStillEnd ([string]$e.Tgt)) ([string]$e.Lost) ([string]$e.Tgt)
    if ($n -and $e.Wait -and [string]$e.Img -and [string]$e.Tgt) { $f = [System.IO.Path]::GetFileName([string]$e.Img); if (@(Get-PatternWaiting ([string]$e.Tgt) | Where-Object { [string]$_.Mem.Image -ieq $f }).Count -gt 0) { $n.Wait = $true; $n.Img = $e.Img } }
    $script:PatternEnd = $n
    Update-PatternNotes
}

function Rename-PatternNotes([string]$from, [string]$to) {
    # Etape 12m : lecteur renomme $from -> $to, ou supprime ($to vide), par Edit-DriveData (112), memoires deja deplacees : le
    # rappel est refait depuis elles ; le texte de la derniere mesure et les lignes des disquettes perdues prennent le nouveau nom,
    # ou sont retires s ils nomment le lecteur supprime. Nom cherche seulement la ou ces textes nomment un lecteur ; un point ne
    # le finit que devant une espace ou une fin de ligne (« BETA.2 » est un autre nom)
    if (-not $from -or (-not $script:PatternEnd -and -not [string]$script:PatternNote)) { return }
    $rx = '(?i)(?<=(?:lecteur|drive|motif|table) |→ )' + [regex]::Escape($from) + "(?= ?[,:;(]| ?\.(?=\s|$)| →| n'| learns|\r?\n|$)"; $nw = $to.Replace('$', '$$')
    $fix = { param($s) (@(foreach ($l in @([string]$s -split "`n")) { if (-not $l) { continue }; if ($to) { [regex]::Replace($l, $rx, $nw) } elseif (-not [regex]::IsMatch($l, $rx)) { $l } }) -join "`n") }
    if ($to -or [regex]::IsMatch([string]$script:PatternNote, $rx)) { $script:PatternNote = $(if ($to) { [string](& $fix $script:PatternNote) } else { '' }) }
    $e = $script:PatternEnd; if (-not $e) { Update-PatternNotes; return }
    # Etape 12u : lignes « a refaire » du demarrage encore montrees : relues dans les memoires, car elles ne nomment pas le lecteur
    # qui a ecrit : supprime, ses ecritures n y sont plus
    $l = @(([string]$e.Lost) -split "`n" | Where-Object { $_ }); $o = @($l | Where-Object { @($script:PatternRedoEnd) -cnotcontains $_ }); $rd = @()
    if ($o.Count -lt $l.Count) { $rd = @(Get-PatternRedoLines); $script:PatternRedoEnd = $rd }
    $e.Lost = (@($rd) + @(([string](& $fix ($o -join "`n"))) -split "`n") | Where-Object { $_ }) -join "`n"; if ([string]$e.Tgt -ieq $from) { $e.Tgt = $to }
    Update-PatternEnd
}

function Get-PatternRedoLines {
    # Etape 12u : ecritures « a refaire » (Get-PatternRedo) des memoires, pour le rappel du demarrage (Show-PatternStart) : une
    # ligne par image et par lecteur cible (la plus recente)
    $ts = @(); if ($script:LastTargetWrites) { foreach ($k in @($script:LastTargetWrites.Keys | Sort-Object)) { $x = Split-CrossDrive ([string]$k); if ($x -and $ts -cnotcontains [string]$x.Tgt) { $ts += [string]$x.Tgt } } }
    foreach ($d in $ts) {
        $seen = @{}
        foreach ($x in @(Get-PatternRedo $d)) {
            if ($seen.ContainsKey([string]$x.Mem.Image)) { continue }; $seen[[string]$x.Mem.Image] = $true
            (T "Réécrivez « {1} » sur une autre disquette, en « Soignée », disquette mesurée avant l'écriture : l'écriture du {0} était à refaire. Si vous avez encore le lecteur {2}, mesurez ensuite cette disquette avec lui : elle peut faire apprendre ou compléter la table par motif.") -f "$($x.Mem.Date)", "$($x.Mem.Image)", $d
        }
    }
}

function Show-PatternStart {
    # Etape 12m : demarrage (600), configuration chargee : ecritures des seances precedentes qui attendent encore leur mesure,
    # rappelees dans les deux pages, sans fenetre ; rien sans elles, ni reglage decoche (Update-PatternNotes). Etape 12l : celles
    # dont une mesure a deja montre qu elle n apprendra rien de plus : leur remede a la place. Etape 12u : ecritures « a refaire »
    # (Get-PatternRedoLines), gardees comme une disquette perdue (Lost) ; $script:PatternRedoEnd : leurs lignes (Rename-PatternNotes)
    try {
        $script:PatternRedoEnd = @(Get-PatternRedoLines)
        $script:PatternEnd = Add-PatternEndLost (Get-PatternStillEnd '') ($script:PatternRedoEnd -join "`n") ''
        if ($script:PatternEnd) { Update-PatternNotes }
    } catch { }
}

function Set-PatternEnd([string]$src, [string]$tgt, $lost, [bool]$ok) {
    # Fin d une ecriture pour un lecteur cible (Complete-TargetWriteMemory, 172) : le conseil de l ecran de fin
    # (Get-PatternRunAdvice), la mesure a faire puis les disquettes perdues ($lost). Etape 12l : cette ecriture n a rien a faire
    # apprendre : celles qui attendent encore leur mesure (Get-PatternStillEnd) ; restauration : elles et les disquettes perdues,
    # rien sur l ecriture de la restauration ; page « Ecrire » : toutes, celle-ci comprise, et les disquettes perdues, que l ecran
    # de fin (quitte avant la mesure) dit aussi. Les ecritures pour un autre lecteur cible restent nommees dans tous les cas
    $script:PatternNext = $true
    $pg = [bool]($script:WrRun -and -not $script:WrRun.Done); $own = $null; if ($script:LastTargetWrites -and ($script:Restore -or -not $pg)) { $own = $script:LastTargetWrites["$src>$tgt"] }
    $l = @(@($lost) | Where-Object { $_ })
    $t = ''; if (-not $pg -and -not $script:Restore) { $t = [string](Get-PatternRunAdvice @{ Drive = $src; Target = $tgt; Start = (Get-Date).AddMinutes(-1); PatNote = @() } $(if ($ok) { 'ok' } else { 'redo' })) }
    if ($t) { Set-PatternSaid $own -Keep; $o = Get-PatternStillEnd $tgt $null -Other; $e = @{ Text = $t; Wait = $true; Img = [string]$txtWFile.Text; Tgt = $tgt; Lost = ''; Own = $t; Ts = @($tgt); Re = $false }; if ($o) { $e.Text += "`n" + $o.Text; $e.Ts += @($o.Ts); $e.Re = $o.Re; $e.Rn = $o.Rn; $e.Ot = $o.Ot; $e.Fu = $o.Fu } } else { $e = Get-PatternStillEnd $tgt $own }
    $script:PatternEnd = Add-PatternEndLost $e ($l -join "`n") $tgt
    Update-PatternNotes
}

function Clear-PatternNotes {
    # Nouvelle ecriture (Get-PatternPlan) : ce que la precedente et la derniere mesure ont dit n est plus d actualite. Etape 12l :
    # les disquettes qui attendent encore leur mesure restent nommees, meme si cette ecriture n a pas de lecteur cible
    $e = $script:PatternEnd; $script:PatternEnd = $null; $script:PatternNote = ''; $script:PatternNext = $false
    if ($e) { $script:PatternEnd = Get-PatternStillEnd ([string]$e.Tgt) }
    Update-PatternNotes
}

function Update-PatternNext {
    # Etape 12l : minuteur (600) : la barre d une ecriture vient de finir ($script:WriteProgLast, 160), quelle que soit l ecriture
    # (rapide, sans lecteur cible, arretee) : l annonce parle desormais de la prochaine (Update-PatternNotes). Une fois par ecriture
    $p = $script:WriteProgLast
    if (-not $p -or [object]::ReferenceEquals($p, $script:PatternProgSeen)) { return }
    $script:PatternProgSeen = $p; $script:PatternNext = $true
    try { Update-PatternNotes } catch { }
}

function Get-PatternPlanLearn([string]$img, [bool]$slow, $tw, $cp, $heads, [string]$userTs, $opts, [bool]$meas, [switch]$Next) {
    # Avant l ecriture (Get-WritePlan, 145, champ Learn) : sa mesure par le lecteur cible ferait-elle apprendre la table, ou la
    # completerait-elle, d apres ce qui est connu avant elle ? Ecriture soignee et entiere d un IPF pour un lecteur cible, facteur
    # mesure sur la disquette ($meas : mesure sur l image prevue), controle de toutes les pistes (il releve l empreinte), et une
    # partie sans table valable. La phrase a montrer ; '' sinon. -Next (etape 12l, champ LearnNext) : la meme, pour l ecriture qui
    # suit celle qui vient de finir (« Apres la prochaine ecriture »)
    try {
        if (-not (Test-PatternOn) -or -not $slow -or -not $meas -or -not $tw -or -not $tw.Xfer -or -not $tw.Tgt -or $userTs -or -not $cp -or -not $cp.Post -or $cp.Blocker) { return '' }
        if ((Get-PatternCtxWhy $img $tw) -or (Get-PatternOptWhy $opts $userTs -Preset)) { return '' }
        $src = [string]$tw.Src; $tgt = [string]$tw.Tgt; $fam = [string]$tw.Fam
        $g = @(Get-PatternGaps $src $tgt $fam $heads); if ($g.Count -eq 0) { return '' }
        if ($Next) {
            if (Test-PatternUsable (Get-PatternEntry $src $tgt $fam) $src $tgt $fam) { return ((T "Après la prochaine écriture, avant de rendre le lecteur {0}, mesurez sa disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle pourra compléter la table par motif, à laquelle il manque : {1}.") -f $tgt, ($g -join (T ' ; '))) }
            return ((T "Après la prochaine écriture, avant de rendre le lecteur {0}, mesurez sa disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle pourra faire apprendre la table par motif, qu'emploieront les écritures « Soignée » suivantes pour ce lecteur.") -f $tgt)
        }
        if (Test-PatternUsable (Get-PatternEntry $src $tgt $fam) $src $tgt $fam) { return ((T "Après cette écriture, avant de rendre le lecteur {0}, mesurez la disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle pourra compléter la table par motif, à laquelle il manque : {1}.") -f $tgt, ($g -join (T ' ; '))) }
        return ((T "Après cette écriture, avant de rendre le lecteur {0}, mesurez la disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle pourra faire apprendre la table par motif, qu'emploieront les écritures « Soignée » suivantes pour ce lecteur.") -f $tgt)
    } catch { return '' }                                  # information seule
}

function Get-PatternBrief([string]$note, $e) {
    # Etape 12m : page « Qualite » trop courte pour le texte entier (Set-QualityTableHeight, 195) : une ligne qui dit tout ce
    # qu il y a a faire, montree au-dessus de lui, avec le lecteur et les disquettes (nom de l image), que le texte coupe cache.
    # Rend ses variantes, une par ligne, de la plus complete a la plus courte (moins de noms, puis aucun) : la premiere qui tient
    # sur une ligne est montree. '' quand la premiere ligne du texte dit deja tout : remede de la derniere mesure ($note) seul,
    # disquettes perdues seules, dont la memoire n a plus le nom. $e : rappel (PatternEnd ; But : ecriture que son texte excepte).
    # Etape 12n : remede « une autre image » (Ot) : jamais dans la liste a reecrire ; il ne nomme aucune disquette. Reglage a
    # decocher avant de reecrire (Fu) : avant les reecritures ; seul, la premiere ligne du texte le dit deja. Etape 12o : la mesure
    # a faire vient en premier (le lecteur cible est encore la), comme dans le texte entier ; deux variantes de plus, sans noms de
    # disquettes puis sans noms de lecteurs, pour que la ligne tienne a la taille minimale de la fenetre. Derniere mesure trop
    # courte ('cover', 'again') : la disquette en main d abord, a mesurer de nouveau ; derniere variante : la premiere consigne
    # seule, et l infobulle (etape 12u : pour tous les melanges)
    if (-not $e) { return '' }
    $ts = @($e.Ts | Where-Object { $_ }); $ot = @($e.Ot | Where-Object { $_ })
    $fu = @($e.Fu | Where-Object { $_ })
    if (-not $note -and $ot.Count -eq 1 -and $ts.Count -eq 0 -and -not $e.Re -and $fu.Count -eq 0) { return ((T 'À écrire pour {0} : une autre image IPF du même type de pistes') -f $ot[0]) }
    $g = @(foreach ($d in $ts) { @{ Me = $true; Re = $false; D = $d; N = @(Get-PatternWaiting $d | Where-Object { -not [object]::ReferenceEquals($_.Mem, $e.But) } | ForEach-Object { [System.IO.Path]::GetFileNameWithoutExtension([string]$_.Mem.Image) } | Select-Object -Unique) } })
    foreach ($d in @($fu | ForEach-Object { $_.D } | Select-Object -Unique)) { $q = @($fu | Where-Object { $_.D -ceq $d } | ForEach-Object { $_.N } | Select-Object -Unique); if ($q -ccontains '') { $q = @() }; $g += , @{ Fu = $true; D = $d; N = $q } }
    if ($e.Re) { $rn = @($e.Rn | Where-Object { $_ }); if ($rn.Count -eq 0) { $g += , @{ Re = $true; D = ''; N = @() } }; foreach ($d in @($rn | ForEach-Object { $_.D } | Select-Object -Unique)) { $g += , @{ Re = $true; D = $d; N = @($rn | Where-Object { $_.D -ceq $d } | ForEach-Object { $_.N } | Select-Object -Unique) } } }
    foreach ($d in $ot) { $g += , @{ Ot = $true; D = $d; N = @() } }
    $n0 = @($g | ForEach-Object { $_.N.Count } | Sort-Object -Descending)[0]
    if ($g.Count -eq 0 -or (-not $note -and $g.Count -eq 1 -and ($n0 -eq 0 -or $g[0].Fu))) { return '' }
    $hd = { param($s) ([string]$s -split '[,:\n]')[0].Trim() }
    $h = @(); $cv = @(); if ($note) { $x = [string](& $hd $note); if ($x -ieq (& $hd (Get-PatternCure 'cover' ''))) { $cv = @((T 'mesurez de nouveau cette disquette, « Complet (0-79) »')) } else { $h += $x.Substring(0, 1).ToLower() + $x.Substring(1) } }
    $r = @(for ($k = $n0; $k -gt 0; $k--) {
            $l = @(foreach ($q in $g) {
                    if ($q.Ot) { (T 'écrivez une autre image IPF du même type pour {0}') -f $q.D; continue }
                    if ($q.N.Count -eq 0) { if ($q.Fu) { (T "décochez un réglage (voir l'infobulle), puis réécrivez des disquettes") } elseif ($q.Re) { (T 'réécrivez des disquettes') } else { (T 'mesurez des disquettes avec {0}') -f $q.D }; continue }
                    $s = @($q.N | Select-Object -First $k) -join ', '; if ($q.N.Count -gt $k) { $s = (T '{0} et {1} de plus') -f $s, "$($q.N.Count - $k)" }
                    if ($q.Fu) { (T "décochez un réglage (voir l'infobulle), puis réécrivez {0} pour {1}") -f $s, $q.D; continue }
                    if (-not $note -and $g.Count -eq 1) { $(if ($q.Re) { (T 'À réécrire pour {0} : {1}') } else { (T 'À mesurer avec {0} : {1}') }) -f $q.D, $s } else { $(if ($q.Re) { (T 'réécrivez {0} pour {1}') } else { (T 'mesurez {0} avec {1}') }) -f $s, $q.D }
                })
            if (-not $note -and $g.Count -eq 1) { $l[0] } else { $l = @($l); $k0 = $ts.Count; (T 'À faire : {0}') -f (($cv + @($l | Select-Object -First $k0) + $h + @($l | Select-Object -Skip $k0)) -join (T ' ; ')) }
        })
    $l = @($cv); if ($ts.Count -gt 0) { $l += (T 'mesurez des disquettes avec {0}') -f ($ts -join ', ') }; $l += $h; if ($fu.Count -gt 0) { $l += (T "décochez un réglage (voir l'infobulle), puis réécrivez des disquettes") } elseif ($e.Re) { $l += (T 'réécrivez des disquettes') }; if ($ot.Count -gt 0) { $l += (T 'écrivez une autre image IPF du même type pour {0}') -f ($ot -join ', ') }
    $r = @($r) + @((T 'À faire : {0}') -f ($l -join (T ' ; ')))
    # Dernier recours : lecteurs nommes, sinon aucun nom, et le remede de la derniere mesure a la fin, fondu avec le meme remede,
    # ou, s il est de reecrire, avec une reecriture deja dite (le texte entier garde son detail)
    $re = @(if ($fu.Count -gt 0) { (T "décochez un réglage (voir l'infobulle), puis réécrivez") } elseif ($e.Re) { (T 'réécrivez des disquettes') })
    $l = $cv + @(if ($ts.Count -gt 0) { (T 'mesurez avec {0}') -f ($ts -join ', ') }) + $h + $re + @(if ($ot.Count -gt 0) { (T 'écrivez une autre image IPF pour {0}') -f ($ot -join ', ') })
    $r += (T 'À faire : {0}') -f ($l -join (T ' ; '))
    $c2 = @(foreach ($q in 'other', 'full') { & $hd (Get-PatternCure $q '' -Ask) }); $x = "$h"; if ($c2 -contains $x) { $h = @() }
    if ($re.Count -gt 0 -and @((& $hd (Get-PatternCure 'rewrite' '')), (& $hd (Get-PatternCure 'bad' '')), (& $hd (T "Écrivez l'image sur une autre disquette, si la disquette mesurée vient d'une écriture à refaire :"))) -contains $x) { $h = @() }
    if ($x -ieq $c2[1]) { $re = @((T "décochez un réglage (voir l'infobulle), puis réécrivez")) }
    $l = $cv + @(if ($ts.Count -gt 0) { (T 'mesurez des disquettes') }) + $re + @(if ($ot.Count -gt 0 -or $x -ieq $c2[0]) { (T 'écrivez une autre image IPF') }) + $h
    $r += (T 'À faire : {0}') -f ($l -join (T ' ; '))
    if (@($l).Count -gt 1) { $r += (T 'À faire : {0}') -f ((@(@($l)[0]) + @((T "la suite est dans l'infobulle"))) -join (T ' ; ')) }   # etape 12u : pour tous les melanges
    return $r -join "`n"
}

function Update-PatternNotes {
    # Les deux etiquettes d apres l etat courant. Onglet « Ecriture » : fin de la derniere ecriture, et annonce de la suivante
    # (WPlanCur.Learn, ou LearnNext des qu une ecriture vient de finir), sauf pour la meme image tant que la premiere demande deja
    # sa mesure. Page « Qualite » : derniere mesure, puis fin de la derniere ecriture. Reglage decoche : ni fin, ni annonce
    $e = $null; if (Test-PatternOn) { $e = $script:PatternEnd }
    $end = ''; if ($e) { $end = [string]$e.Text }
    if ($lblWPat) {
        $ln = ''; if ($script:WPlanCur -and (Test-PatternOn)) { $ln = [string]$script:WPlanCur.Learn; if ($script:PatternNext -and [string]$script:WPlanCur.LearnNext) { $ln = [string]$script:WPlanCur.LearnNext } }
        if ($e -and $e.Wait -and [string]$e.Img -ieq [string]$txtWFile.Text) { $ln = '' }
        $lblWPat.Text = (@($end, $ln) | Where-Object { $_ }) -join "`n"
        Set-PatternWLayout
    }
    if ($lblAlPat) {
        $lblAlPat.Text = (@([string]$script:PatternNote, $end) | Where-Object { $_ }) -join "`n"; $lblAlPat.Tag = [string](Get-PatternBrief ([string]$script:PatternNote) $e)
        Set-QualityTableHeight
    }
}

function Get-PatternRunAdvice($run, [string]$kind) {
    # Conseil de l ecran de fin (Update-WrRun, 147) : disquettes qui ne peuvent plus faire apprendre la table (PatNote) ; ecriture
    # reussie ('ok') ou a verifier ('watch' : quelques pistes en cause n empechent pas d apprendre, PatternMaxBad) pour un lecteur
    # cible, gardee en memoire et dont la mesure apprendrait la table ou la completerait
    # (Test-PatternWaits) : la mesure a faire tant que ce lecteur est la. '' sans rien a dire. Memoire d avant cette ecriture
    # (aucune posee par elle) : rien
    $l = @(@($run.PatNote) | Where-Object { $_ })
    $src = [string]$run.Drive; $tgt = [string]$run.Target
    if (@('ok', 'watch') -ccontains $kind -and $src -and $tgt -and (Test-PatternOn) -and $null -ne $script:LastTargetWrites) {
        $m = $script:LastTargetWrites["$src>$tgt"]
        if ($m -and (ConvertTo-RecalDate ([string]$m.At)) -ge ([datetime]$run.Start).AddSeconds(-1) -and (Test-PatternWaits $m $src $tgt)) {
            $x = $(if (Test-PatternUsable (Get-PatternEntry $src $tgt ([string]$m.Fam)) $src $tgt ([string]$m.Fam)) { (T "Avant de rendre le lecteur {0}, mesurez cette disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle peut compléter la table par motif, à laquelle il manque : {1}.") }
                   else { (T "Avant de rendre le lecteur {0}, mesurez cette disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle peut faire apprendre la table par motif, qu'emploieront les écritures « Soignée » suivantes pour ce lecteur.") })
            $l = @($x -f $tgt, (@(Get-PatternLacks $m $src $tgt) -join (T ' ; '))) + $l
        }
    }
    return ($l -join "`n")
}

function Get-PatternNoFpLine($mem, $st, [string]$src, [string]$tgt) {
    # Fin d une ecriture qui aurait pu faire apprendre une table manquante, mais sans empreinte de sa disquette : la mesure ne
    # la reconnaitra pas ; '' sinon. $st : Get-PatternMemState
    if ($st.Fp -or @($st.Can).Count -eq 0 -or -not (Test-PatternNeeds $mem $src $tgt)) { return '' }
    return ((T "Table par motif {0} → {1} ({2}) : cette écriture ne la fera pas apprendre, car rien ne permettra de reconnaître sa disquette (contrôle après écriture absent ou insuffisant).") -f $src, $tgt, (Get-CalibFamilyName ([string]$mem.Fam))) + ' ' + (Get-PatternCure 'nofp' $tgt)
}

function Get-PatternNoMemLine([string]$tgt, [switch]$Page) {
    # Mesure par un lecteur cible sans aucune ecriture en memoire pour lui : ligne de journal quand un couple calibre pour lui
    # (courbe croisee, 240) n a pas de table valable ; '' sinon. Une fois par lecteur et par seance (Test-PatternFirst).
    # -Page (etape 12j) : texte montre sous le tableau de la page, a chaque mesure
    $l = @()
    foreach ($k in @(Get-DriveCurveKeys)) {
        $p = Split-DriveCurveKey ([string]$k); $x = Split-CrossDrive ([string]$p.Drive); $f = [string]$p.Key -replace '_h[01]$', ''
        if (-not $x -or [string]$x.Tgt -cne $tgt -or @('std', 'long') -cnotcontains $f) { continue }
        if (Test-PatternUsable (Get-PatternEntry $x.Src $tgt $f) $x.Src $tgt $f) { continue }
        $n = '{0} → {1} ({2})' -f $x.Src, $tgt, (Get-CalibFamilyName $f); if ($l -cnotcontains $n) { $l += $n }
    }
    if ($Page -and $l.Count -gt 0) { return ((T "Écrivez une image IPF en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {0} : aucune écriture pour lui n'est gardée en mémoire, cette mesure n'apprend pas la table par motif.") -f $tgt) }
    if ($l.Count -eq 0 -or -not (Test-PatternFirst "mem|$tgt")) { return '' }
    return ((T "Table par motif : aucune écriture pour le lecteur {0} n'est gardée en mémoire, cette mesure n'apprend rien. Sans table : {1}. Une écriture interrompue, ou l'application fermée pendant une écriture, retire cette mémoire.") -f $tgt, ($l -join ', ')) + ' ' +
           ((T "Pour apprendre une table, écrivez une image IPF en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {0}.") -f $tgt)
}

function Test-PatternFirst([string]$key) {
    # Vrai la premiere fois de la seance pour $key ($script:PatternTold, 560) : une fenetre ne revient pas a chaque mesure
    if ($null -eq $script:PatternTold) { $script:PatternTold = @{} }
    if ($script:PatternTold.ContainsKey($key)) { return $false }
    $script:PatternTold[$key] = $true
    return $true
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
    # Raison qui empeche toute la mesure d apprendre la table : @{ Why ('' : aucune) ; Cure (remede, Get-PatternCure) }. $wm :
    # Get-TargetWriteMemoryFor (memoire avec Pat) ; $amk : cle 'c.h' -> metriques de la mesure ; $at : heure de la mesure.
    # Empreinte exigee (elle prouve le meme contenu, pas la meme disquette : une autre copie de la meme image passe ici,
    # Confirm-PatternLearn demande) ; ecriture encore bonne a apprendre (Get-PatternMemWhy) ; meme famille ; mesure posterieure
    # a l ecriture
    if ([string]$wm.Disk -cne 'same') {
        $mem = $wm.Mem
        if (@($mem.Fp | Where-Object { $_ }).Count -eq 0) { return @{ Why = ((T "disquette non reconnue : la dernière écriture pour ce lecteur, du {0}, n'a pas laissé de quoi reconnaître la sienne (contrôle après écriture absent ou insuffisant)") -f "$($mem.Date)"); Cure = 'nofp' } }
        if ([string]$wm.Disk -cne 'other') { return @{ Why = ((T "la piste {0}, qui permet de reconnaître la disquette de l'écriture du {1}, n'a pas pu être lue") -f (Get-PatternFpKey $mem), "$($mem.Date)"); Cure = 'again' } }
        return @{ Why = ((T "ce n'est pas la disquette d'une écriture gardée en mémoire pour ce lecteur ({0} au plus par couple de lecteurs ; une écriture interrompue retire les précédentes)") -f "$([int]$script:TargetWriteMemMax)"); Cure = '' }
    }
    $mem = $wm.Mem; $wd = ConvertTo-RecalDate ([string]$mem.At)
    $y = [string](Get-PatternMemWhy $mem ([string]$wm.Src) ([string]$wm.Tgt))
    if ($y) { return @{ Why = $y; Cure = 'rewrite' } }
    $rf = Get-TargetReadFamily $amk
    if ([string]$rf.Fam -cne [string]$mem.Fam) { return @{ Why = ((T "famille de la relecture : {0} (cellule médiane {1} ns), celle de l'écriture : {2}") -f $(if ($rf.Fam) { Get-CalibFamilyName $rf.Fam } else { '-' }), (Format-UiNum ([double]$rf.Cell) '0'), (Get-CalibFamilyName ([string]$mem.Fam))); Cure = 'again' } }
    if ($null -ne $at -and $wd -ne [datetime]::MinValue -and ([datetime]$at) -lt $wd) { return @{ Why = ((T "relecture antérieure à l'écriture du {0}") -f "$($mem.Date)"); Cure = 'again' } }
    return @{ Why = ''; Cure = '' }
}

function Get-PatternCure([string]$cure, [string]$tgt, [switch]$Ask) {
    # Ce qu il faut faire apres un refus d apprendre : 'cover' (trop peu de pistes mesurees), 'again' (mesure a refaire), 'bad'
    # (trop de pistes non saines), 'other' (image aux pistes utiles trop rares), 'rewrite' (ecriture qui n apprendra plus),
    # 'nofp' (ecriture sans empreinte), 'miss' (facteur de la disquette non mesure), 'full' (tete entiere corrigee au controle) ; ''.
    # Etape 12o : 'full' suit le reglage targetHeadFix : deja decoche, reecrire seulement ; -Ask : le decocher dans tous les cas
    if ($cure -ceq 'full' -and -not $Ask -and -not (Get-Setting 'targetHeadFix')) { $cure = 'rewrite' }
    switch ($cure) {
        { $_ -ceq 'cover' -or $_ -ceq 'again' } { return ((T "Dans l'onglet « Qualité & alignement », choisissez « Complet (0-79) » et les têtes 0+1, puis mesurez de nouveau cette disquette avec le lecteur {0}.") -f $tgt) }
        'bad' { return ((T "Réécrivez l'image en « Soignée » sur une disquette en bon état, mesurée avant l'écriture, puis mesurez-la avec le lecteur {0}.") -f $tgt) }
        'other' { return ((T "Écrivez en « Soignée » une autre image IPF du même type de pistes, disquette mesurée avant l'écriture, puis mesurez cette disquette avec le lecteur {0}.") -f $tgt) }
        { $_ -ceq 'rewrite' -or $_ -ceq 'miss' } { return ((T "Réécrivez l'image en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {0}.") -f $tgt) }
        'full' { return ((T "Décochez « {1} » dans la page « Paramètres », réécrivez l'image en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {0}.") -f $tgt, (T "Corriger une tête écartée de l'attendu (lecteur cible)")) }
        'nofp' { return ((T "Réécrivez l'image en « Soignée », « Contrôler toutes les pistes » coché, disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {0}.") -f $tgt) }
    }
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
    # Entree du magasin apprise sur une mesure admise (Get-PatternLearnWhy), sans rien changer : @{ Why ('' : apprise) ; Cure
    # (remede, Get-PatternCure) ; Entry ; Zones ; Tracks ; Max ; Few (tetes qui pouvaient apprendre, mais dont trop peu de pistes
    # saines ont ete mesurees) ; Part (parties non apprises des autres tetes, Get-PatternMissing) }. Pistes ecartees d office : hors zones (cylindre 0, au-dela de 79), protegees, a dose adaptee a
    # leur longueur, que gw n a pas ecrites (Get-PatternSkip), zone corrigee sans correction connue, moins de PatternMin34 intervalles de 3 ou de 4 cellules. Les autres :
    # saines (niveau 0, sans erreur ni zone instable), PatternMaxBad autres au plus sur toute la disquette. Seules les tetes
    # dont le facteur a ete mesure sur la disquette apprennent (Pat.KL). Zone : PatternMinTracks pistes, tete :
    # PatternMinTracksHead ; sinon inchangee
    $r = @{ Why = ''; Cure = ''; Entry = $null; Zones = 0; Tracks = 0; Max = 0.0; Few = @(); Part = @() }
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
    if ($bad -gt [int]$script:PatternMaxBad) { $r.Cure = 'bad'; $r.Why = (T '{0} piste(s) non saine(s), {1} au plus') -f "$bad", "$([int]$script:PatternMaxBad)"; return $r }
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
    $st = Get-PatternMemState $mem
    $r.Few = @(@($st.Can) | Where-Object { $nh[[int]$_] -lt [int]$script:PatternMinTracksHead })
    $hz = @{}; foreach ($lk in @($st.Can)) { $hz[$lk] = [bool[]]@(foreach ($z in 0..3) { ($r.Few -contains $lk) -or $e.D.ContainsKey("$lk.$z") }) }
    $r.Part = @(Get-PatternMissing $st $hz)
    $r.Cure = $(if (Test-PatternCover $mem $amk) { 'other' } else { 'cover' })
    if ($r.Zones -gt 0) { $r.Entry = $e; return $r }
    # Zone assez fournie sur une tete qui ne l est pas : c est le compte de la tete qui manque
    $zOk = @($byZ.Keys | Where-Object { $byZ[$_].Count -ge [int]$script:PatternMinTracks }).Count
    $r.Why = if ($zOk -gt 0) { (T 'trop peu de pistes saines par tête (il en faut {0})') -f "$([int]$script:PatternMinTracksHead)" } else { (T 'trop peu de pistes saines par zone (il en faut {0})') -f "$([int]$script:PatternMinTracks)" }
    return $r
}

function Confirm-PatternLearn($mem, [string]$src, [string]$tgt, $few = $null, $part = $null) {
    # Confirmation avant d enregistrer une table apprise ou mise a jour (modele : Invoke-TargetRecalOffer, 172) : l empreinte
    # reconnait un contenu, pas une disquette : une autre copie de la meme image passerait, comme la meme disquette reecrite
    # depuis par un autre moyen. $few, $part : tetes et cylindres que cette mesure n apprendra pas (Get-PatternLearn), dits ici.
    # Vrai pour « Apprendre » seulement
    $t = ((T "Le lecteur {0} a mesuré une disquette au contenu de celle que le lecteur {1} a écrite pour lui.`n`nCouple de lecteurs : {1} → {0}`nImage : « {2} »`nÉcriture gardée en mémoire : {3}") -f $tgt, $src, "$($mem.Image)", "$($mem.Date)") + "`n`n" +
         (T "Confirmez seulement si la disquette mesurée est bien celle de cette écriture et n'a pas été réécrite depuis : une autre disquette du même contenu, ou une réécriture, donnerait une table fausse.")
    $pt = @(@($part) | Where-Object { $_ }); if ($pt.Count -gt 0) { $t = ((T "Cette mesure n'apprendra pas tout : {0} ; trop peu de pistes saines mesurées.") -f ($pt -join (T ' ; '))) + "`n`n" + $t }
    $fw = @(@($few) | Where-Object { $_ }); if ($fw.Count -gt 0) { $t = ((T "Cette mesure n'apprendra pas la tête {0} : trop peu de pistes saines mesurées sur elle.") -f ($fw -join ', ')) + "`n`n" + $t }
    # Etape 12m : Get-PatternLearn ne retient que les pistes saines, PatternMaxBad autres au plus. L avis est celui de l ecriture
    # gardee en memoire, nommee par sa date : la disquette mesuree peut venir d une autre ecriture de la meme image
    if ($mem.Pat -and $mem.Pat.Redo) { $t = ((T "Le contrôle avait dit à refaire l'écriture du {1} : la table n'apprendra que des pistes lues saines par le lecteur {0}. Si la disquette mesurée vient de cette écriture, réécrivez-la avant de vous en servir. Studio reconnaît un contenu, pas une disquette : si elle vient d'une autre écriture de la même image, cet avis ne la concerne pas.") -f $tgt, "$($mem.Date)") + "`n`n" + $t }
    return [bool](Show-AppConfirm -Title (T 'Table par motif') -Heading (T 'Apprendre la table par motif ?') -Text $t -GoText (T 'Apprendre') -GoGlyph 'Check' -Level 'info' -Picto 'data' -AltText (T 'Ne pas apprendre') -HelpPage 'Table-par-motif')
}

function Write-PatternRefusal([string]$text, [bool]$win) {
    # Refus d apprendre : au journal, et dans une fenetre si $win (Show-AppMessage, 110, ecrit aussi au journal)
    if ($win) { [void](Show-AppMessage $text (T 'Table par motif') 'OK' 'Information') } else { Append-Log $text }
}

function Write-PatternOff($res, $amk, [string]$path) {
    # Mesure faite reglage decoche, d une disquette reconnue dont l ecriture, faite reglage coche, pouvait faire apprendre la
    # table : une ligne, au journal et dans la page (etape 12j), rien d autre
    if (-not $res -or [string]$res.Kind -cne 'measure' -or $script:AlignLoop) { return }
    try {
        $wm = Get-TargetWriteMemoryFor $(if ($res.Ctx -and $res.Ctx.Drive) { [string]$res.Ctx.Drive } else { [string]$cmbDrive.Text }) $path $amk
        if (-not $wm -or [string]$wm.Disk -cne 'same' -or -not $wm.Mem.Pat -or -not $wm.Mem.Slow) { return }
        if ((Get-PatternMemWhy $wm.Mem ([string]$wm.Src) ([string]$wm.Tgt)) -or -not (Get-PatternMemState $wm.Mem).Learn) { return }
        $t = (T "Cochez « {2} » dans « Paramètres », puis mesurez de nouveau la disquette : ce réglage est décoché, la table par motif {0} → {1} n'apprend rien de cette mesure.") -f $wm.Src, $wm.Tgt, (T 'Table par motif pour le lecteur cible (images IPF, essai)')
        Append-Log $t; $script:PatternNote = $t; Update-PatternNotes
    } catch { }                                            # information seule
}

function Invoke-PatternLearn($res, $amk, [string]$path = '') {
    # Fin d une mesure de l onglet Qualite (Invoke-AlignAnalysis, 190), avant la proposition du recalage : reglage coche,
    # mesure simple par le lecteur cible d une disquette ecrite pour lui et reconnue par son empreinte : table du couple
    # apprise ou remise a jour (Get-PatternLearn), une ligne de journal, configuration enregistree. Refus : la raison et ce qu il
    # faut faire (Get-PatternCure), au journal ; dans une fenetre aussi quand la disquette est reconnue, et, une fois par
    # ecriture et par seance (Test-PatternFirst), quand la piste d empreinte d une ecriture en attente (Get-PatternWaiting) n a
    # pas ete mesuree ou pas pu etre lue, ou quand la derniere ecriture attendrait sa mesure mais n a pas d empreinte. Journal
    # seul : autre disquette, « Ne pas apprendre », et, quand une table complete est deja en place, mesure trop courte ou
    # ecriture qui n a pas de quoi apprendre (controle de qualite ordinaire). Tete qui ne peut pas apprendre
    # (Get-PatternMemLines) ou trop peu mesuree, cylindres trop peu mesures : une ligne chacun. Ecriture soignee d un IPF dont la
    # memoire n a rien pour la table (reglage decoche a l ecriture, tetes echangees, version anterieure) : dit aussi. Rien au
    # journal, rien de calcule pour une autre image ou pendant une mesure continue ; sans ecriture en memoire :
    # Get-PatternNoMemLine ; reglage decoche : Write-PatternOff. Une erreur est dite de meme et laisse la suite de la mesure se faire. $amk : cle 'c.h' -> metriques ;
    # $path : SCP de la mesure. Rend 'off', 'none', 'refused' ou 'stored'. Table prete : confirmation (Confirm-PatternLearn)
    # avant de l enregistrer ; refus : rien d enregistre. Disquette qui n est aucune de celles qui attendent : les disquettes
    # attendues et le remede, au journal ; dans une fenetre aussi quand la mesure suffisait a l une d elles (« Complet » choisi a
    # la main, par exemple : Test-PatternCover), une fois par ecriture et par seance, et a chaque mesure lancee par « Mesurer les
    # 80 cylindres » (PatternAsk, Confirm-PatternMeasure). Etape 12l : disquette reconnue d une ecriture « a refaire », ou non reconnue
    # quand une telle ecriture est en memoire (Get-PatternRedo) : la page dit quoi faire (Get-PatternRedoText), sans fenetre
    $ask = [bool]$script:PatternAsk; $script:PatternAsk = $false
    if ($res -and [string]$res.Kind -ceq 'measure' -and [string]$script:PatternNote) { $script:PatternNote = ''; Update-PatternNotes }   # texte de la mesure d avant
    if (-not (Test-PatternOn)) { Write-PatternOff $res $amk $path; return 'off' }
    if (-not $res -or [string]$res.Kind -cne 'measure' -or $script:AlignLoop) { return 'none' }
    $drv = if ($res.Ctx -and $res.Ctx.Drive) { [string]$res.Ctx.Drive } else { [string]$cmbDrive.Text }
    $wm = Get-TargetWriteMemoryFor $drv $path $amk
    if (-not $wm -or -not $wm.Mem) { try { $nl = [string](Get-PatternNoMemLine $drv); if ($nl) { Append-Log $nl }; $nl = [string](Get-PatternNoMemLine $drv -Page); if ($nl) { $script:PatternNote = $nl; Update-PatternNotes } } catch { }; return 'none' }
    $mem = $wm.Mem; $src = [string]$wm.Src; $tgt = [string]$wm.Tgt; $same = ([string]$wm.Disk -ceq 'same'); $cure = ''
    $no = (T 'Table par motif {0} → {1} non apprise : {2}.'); $rd = @(); $rt = ''
    try {
        if ($same) { if ($mem.Pat -and $mem.Pat.Redo -and [string](Get-PatternSaid $mem) -cne 'done') { $rd = @(@{ Src = $src; Tgt = $tgt; Mem = $mem }) } } else { $rd = @(Get-PatternRedo $tgt) }
        if ($rd.Count -gt 0) { $rt = [string](Get-PatternRedoText $rd $tgt); $script:PatternNote = $rt; Update-PatternNotes }
    } catch { $rt = '' }                                   # affichage seul
    try {
        if (-not $same) {
            foreach ($x in @(Get-PatternWaiting $tgt)) {
                $fk = Get-PatternFpKey $x.Mem
                if ($amk.ContainsKey($fk)) {
                    if ([string](Test-TargetWriteSameDisk $x.Mem (Get-TargetWriteScpBytes $path) $amk)) { continue }
                    Write-PatternRefusal (($no -f $x.Src, $tgt, ((T "la piste {0}, qui permet de reconnaître la disquette de l'écriture du {1}, n'a pas pu être lue") -f $fk, "$($x.Mem.Date)")) + ' ' + ((T "Si c'est cette disquette, mesurez-la de nouveau avec le lecteur {0} ; si cette piste reste illisible, réécrivez l'image en « Soignée » sur une autre disquette, mesurée avant l'écriture.") -f $tgt)) ([bool]((Test-PatternFirst "lue|$($x.Src)>$tgt|$($x.Mem.At)") -or $ask))
                    return 'refused'
                }
                Write-PatternRefusal (($no -f $x.Src, $tgt, ((T "la piste {0}, qui permet de reconnaître la disquette de l'écriture du {1}, n'a pas été mesurée") -f $fk, "$($x.Mem.Date)")) + ' ' + ((T "Si c'est cette disquette, choisissez « Complet (0-79) » et les têtes 0+1 dans l'onglet « Qualité & alignement », puis mesurez-la de nouveau avec le lecteur {0}.") -f $tgt)) (Test-PatternFirst "mes|$($x.Src)>$tgt|$($x.Mem.At)")
                return 'refused'
            }
            $w = @(Get-PatternWaiting $tgt)
            if ($w.Count -gt 0) {
                $nw = @($w | Where-Object { (Test-PatternCover $_.Mem $amk) -and (Test-PatternFirst "aut|$($_.Src)>$tgt|$($_.Mem.At)") }).Count
                Write-PatternRefusal (((T "Table par motif non apprise : le contenu de la disquette mesurée n'est celui d'aucune des écritures qui attendent leur mesure par le lecteur {0} :") -f $tgt) + "`n" + (Get-PatternWaitText $w) + "`n" +
                    ((T "Insérez une de ces disquettes et mesurez-la de nouveau. Si vous n'en avez plus aucune, réécrivez l'image en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {0}.") -f $tgt)) ([bool]($ask -or $nw -gt 0))
                return 'refused'
            }
        }
        $has = [bool](Test-PatternUsable (Get-PatternEntry $src $tgt ([string]$mem.Fam)) $src $tgt ([string]$mem.Fam))
        if (-not $mem.Pat -or -not $mem.Slow) {
            if (-not $same -or -not $mem.Slow -or @('std', 'long') -notcontains [string]$mem.Fam -or [System.IO.Path]::GetExtension([string]$mem.Image) -ine '.ipf') { return 'none' }
            Write-PatternRefusal (($no -f $src, $tgt, (T "l'écriture de cette disquette n'a rien gardé pour cela (réglage décoché à ce moment, têtes échangées ou version antérieure)")) + ' ' + (Get-PatternCure 'rewrite' $tgt)) (-not $has)
            return 'refused'
        }
        if ($rt -and [string]$wm.Disk -ceq 'other') { Append-Log (($no -f $src, $tgt, (T "la disquette mesurée n'est pas reconnue à son contenu, ce qui arrive après une écriture à refaire")) + ' ' + $rt); return 'refused' }
        $y = Get-PatternLearnWhy $wm $amk $res.At; $why = [string]$y.Why; $cure = [string]$y.Cure
        if (-not $why) {
            $st = Get-PatternMemState $mem; $ls = @(Get-PatternMemLines $st)
            if (@($st.Miss).Count + @($st.Full).Count -ge $mem.H.Count) {
                Write-PatternRefusal ($ls -join "`n") (-not $has)
                # Etape 12n : la raison et le remede restent dans les pages, une fois : les lignes de fin de cette ecriture, qui disent
                # le meme remede (Get-PatternDropLines), leur laissent la place
                try {
                    if ($same -and -not $mem.Pat.Redo) {
                        Set-PatternSaid $mem 'miss'
                        if ($script:PatternEnd -and [string]$script:PatternEnd.Lost) {
                            $k = @(foreach ($q in (T "Réécrivez « {1} » en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {2} : l'écriture qui vient de finir ne peut pas faire apprendre la table par motif, et elle remplace en mémoire celle du {0}, même faite sur une autre disquette, qui le pouvait."),
                                    (T "L'écriture de « {1} » qui vient de finir ne peut pas apporter ce qui manque à la table par motif, et elle remplace en mémoire celle du {0}, qui ne le pouvait pas non plus.")) { ($q -f "`n", "$($mem.Image)", $tgt).Split([char]10)[0] })
                            $script:PatternEnd.Lost = @(([string]$script:PatternEnd.Lost) -split "`n" | Where-Object { -not $_.Contains($k[0]) -and -not $_.Contains($k[1]) }) -join "`n"
                        }
                        Update-PatternEnd $tgt
                    }
                } catch { }
                return 'refused'
            }
            foreach ($l in $ls) { Append-Log $l }
            $r = Get-PatternLearn $mem $src $tgt $amk $path
            $why = [string]$r.Why; $cure = [string]$r.Cure
        }
        # Etape 12m : « mesurez de nouveau » : inutile pour une ecriture dont le remede est deja connu ; la fenetre et le journal
        # disent alors le meme que le rappel (Get-PatternStale)
        if (@('cover', 'again') -ccontains $cure -and (Test-PatternNeeds $mem $src $tgt)) { $sp = $(if (Get-PatternMemWhy $mem $src $tgt) { 'rewrite' } else { [string](Get-PatternSpent $mem $src $tgt) }); if ($sp) { $cure = $sp } }
        if (-not $why -and -not (Confirm-PatternLearn $mem $src $tgt $r.Few $r.Part)) { Append-Log (($no -f $src, $tgt, (T 'non confirmé')) + ' ' + ((T "Pour l'apprendre, mesurez de nouveau cette disquette avec le lecteur {0}, puis cliquez sur « Apprendre ».") -f $tgt)); return 'refused' }
        if ($why) {
            $win = ($same -and ($cure -cne 'cover' -or (Test-PatternNeeds $mem $src $tgt)))
            if ($cure -ceq 'nofp') { $win = ((Test-PatternWaits $mem $src $tgt -NoFp) -and (Test-PatternFirst "emp|$src>$tgt|$($mem.At)")) }
            Write-PatternRefusal (($no -f $src, $tgt, $why) + ' ' + (Get-PatternCure $cure $tgt)).TrimEnd() $win
            # Etape 12m : une nouvelle mesure de cette disquette serait refusee aussi : le rappel dit le remede a sa place
            if ($same -and @('rewrite', 'bad', 'other') -ccontains $cure) { try { if (-not $mem.Pat.Redo) { Set-PatternSaid $mem $(if ($cure -ceq 'rewrite') { '' } else { $cure }); Update-PatternEnd $tgt } elseif ($cure -cne 'rewrite') { Set-PatternSaid $mem $cure } } catch { } }
            return 'refused'
        }
        if ($null -eq $script:PatternTables) { $script:PatternTables = @{} }
        $script:PatternTables[(Get-PatternKey $src $tgt ([string]$mem.Fam))] = $r.Entry
        # Etape 12l : etat de l ecriture, avant l enregistrement qui le garde. Table encore incomplete : le remede, puis ce qui
        # manque, dans la page ; mesure entiere qui n en apprendra pas plus ('part') : le rappel le dit, au demarrage aussi ;
        # etape 12n : de meme pour une tete sans facteur mesure ou corrigee en entier, et sans table ('miss')
        $gp = @(); $nt = ''
        try {
            $gp = @(Get-PatternGaps $src $tgt ([string]$mem.Fam) @(0, 1)); $pt = (@($r.Few).Count + @($r.Part).Count -gt 0)
            Set-PatternSaid $mem $(if ($mem.Pat.Redo -and $gp.Count -eq 0) { 'done' } elseif ($pt -and $cure -ceq 'bad') { 'bad' } elseif (-not $mem.Pat.Redo -and $pt -and $cure -ceq 'other') { 'part' } elseif (-not $mem.Pat.Redo -and -not $pt -and @(Get-PatternGaps $src $tgt ([string]$mem.Fam) @(@($st.Miss) + @($st.Full))).Count -gt 0) { 'miss' } else { '' })
            if ($gp.Count -gt 0) { if ($pt -and ($mem.Pat.Redo -or $cure -ceq 'cover')) { $nt = (Get-PatternCure $cure $tgt) + ' ' + ((T 'Il manque encore à la table par motif {0} → {1} : {2}.') -f $src, $tgt, ($gp -join (T ' ; '))) } else { $nt = $rt } }
        } catch { }                                        # affichage seul
        Append-Log ((T "Table par motif {0} → {1} ({2}) apprise sur une disquette reconnue à son contenu (écriture du {3}) : {4} zone(s), {5} pistes, changement maximal {6} ns. Elle servira aux prochaines écritures soignées pour le lecteur {1}.") -f $src, $tgt, (Get-CalibFamilyName ([string]$mem.Fam)), "$($mem.Date)", "$($r.Zones)", "$($r.Tracks)", (Format-UiNum ([double]$r.Max) '0.0'))
        foreach ($lk in @($r.Few)) { Append-Log (((T 'Table par motif, tête {0} non apprise : trop peu de pistes saines mesurées sur elle (il en faut {1}).') -f $lk, "$([int]$script:PatternMinTracksHead)") + ' ' + (Get-PatternCure $cure $tgt)) }
        foreach ($q in @($r.Part)) { Append-Log (((T 'Table par motif, {0} : non appris, trop peu de pistes saines mesurées dans cette zone (il en faut {1}).') -f $q, "$([int]$script:PatternMinTracks)") + ' ' + (Get-PatternCure $cure $tgt)) }
        [void](Save-Config)
        # La mesure demandee est faite : le rappel ne garde que les ecritures qui attendent encore (etape 12l). Etape 12m : ecriture
        # « a refaire » apprise : la fenetre a dit que la disquette reste a reecrire, la page ne demande plus une autre disquette,
        # sauf s il manque encore une partie de la table ($nt)
        $script:PatternEnd = $null; $script:PatternNote = $nt
        try { $script:PatternEnd = Get-PatternStillEnd $tgt $mem; Update-PatternNotes; Update-WritePlanUi } catch { }   # affichage seul : son echec ne fait pas dire « non apprise »
        return 'stored'
    } catch { Write-PatternRefusal (($no -f $src, $tgt, ([string]$_.Exception.Message).TrimEnd('.', ' ')) + ' ' + (Get-PatternCure 'again' $tgt)) $same; return 'refused' }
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
    # sa fin, attendue 3 s au plus. Conversion lancee d avance (Start-PatternEarly) : arretee, son fichier supprime
    Remove-PatternEarly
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

function Get-PatternImgKey([string]$image) {
    # Fichier de l image : chemin, taille et date ; change des que le fichier change
    $f = New-Object System.IO.FileInfo($image)
    return "$($f.FullName)|$($f.Length)|$($f.LastWriteTimeUtc.Ticks)"
}

function Start-PatternEarly([string]$img, [switch]$Page) {
    # Etape 12m : conversion de l image lancee des le debut de la mesure qui precede l ecriture (Start-ContentMeasure, 276), en
    # arriere-plan et en priorite basse comme Start-ContentRef (170) : elle est finie quand l ecriture commence, et la fenetre
    # n attend plus gw. Seulement si l ecriture aura une table (reglage, IPF, lecteur cible, table valable d une tete) ; sinon rien.
    # $script:PatternEarly (560) : @{ Key ; Gw ; Path ; T0 ; Proc ; Img ; Page }, repris par New-PatternRef (Get-PatternEarlyRef) ou retire par
    # Remove-PatternEarly (mesure arretee, ecriture lancee sans elle, fermeture). Etape 12n : -Page, lancee avant l ecriture par
    # Update-PatternEarly ; la mesure qui suit la garde quand elle vaut encore
    $was = $script:PatternEarly; if (-not $was -or -not $was.Page) { Remove-PatternEarly; $was = $null }
    $on = [bool]((Test-PatternOn) -and -not $script:Restore -and [System.IO.Path]::GetExtension($img) -ieq '.ipf')
    if ($on) {
        $tw = Get-TargetWriteInfo $img ([string]$cmbWFmt.Text) $true
        $on = [bool]($tw.Applies -and $tw.Xfer -and $tw.Tgt -and @(foreach ($h in 0, 1) { if (Get-PatternTable ([string]$tw.Src) ([string]$tw.Tgt) ([string]$tw.Fam) $h) { $h } }).Count -gt 0)
    }
    if ($was -and $on -and [string]$was.Key -ceq (Get-PatternImgKey $img) -and [string]$was.Gw -ceq [string]$script:GwExe -and (-not $was.Proc.HasExited -or [int]$was.Proc.ExitCode -eq 0)) { return }
    Remove-PatternEarly
    if (-not $on) { return }
    $e = @{ Key = (Get-PatternImgKey $img); Gw = [string]$script:GwExe; Path = (Get-PatternPath 'motif-ref'); T0 = (Get-Date).ToUniversalTime().AddSeconds(-2); Proc = $null; Img = $img; Page = [bool]$Page }
    if (-not $e.Path) { return }
    $e.Proc = Start-PatternConvert $img $e.Path
    $script:PatternEarly = $e
    try { $e.Proc.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::BelowNormal } catch { }
}

function Update-PatternEarly {
    # Etape 12n : minuteur (600), au repos : une ecriture sans mesure juste avant (« Ecrire sans mesure », choix retenu, case
    # decochee) n a pas la mesure pour convertir l image. La page « Ecrire » (vue des choix) ou l onglet « Ecriture » annonce la
    # table (Get-WritePlan, 145, champ PatImg) : conversion lancee la, une fois par image, et gardee tant que le plan l annonce
    # pour cette image. Autre image, autre lecteur, « Rapide », table oubliee : retiree. Lancement impossible : pas de nouvel
    # essai pour cette image ($script:PatternEarlyNo). Ecriture en preparation ou en cours : rien ne change
    if ($script:PatternPlan -or (Get-AppBusy)) { return }
    $img = ''; if ($script:WPlanMemo -and $script:WPlanMemo.Plan) { $img = [string]$script:WPlanMemo.Plan.PatImg }
    if ($img -cne [string]$txtWFile.Text -or -not (Test-PatternOn)) { $img = '' }
    if ($script:PatternEarly -and [string]$script:PatternEarly.Img -cne $img) { Remove-PatternEarly }
    if ([string]$script:PatternEarlyNo -cne $img) { $script:PatternEarlyNo = '' }
    if (-not $img -or $script:PatternEarly -or $script:PatternEarlyNo) { return }
    if (-not (($tabWr -and $tabs.SelectedTab -eq $tabWr -and [string]$script:WrView -eq 'form') -or $tabs.SelectedTab -eq $tabW)) { return }
    try { Start-PatternEarly $img -Page } catch { }
    if (-not $script:PatternEarly) { $script:PatternEarlyNo = $img }
}

function Remove-PatternEarly {
    # Conversion lancee d avance (Start-PatternEarly) retiree : processus arrete s il tourne encore, fichier supprime. Sans elle : rien
    $e = $script:PatternEarly; $script:PatternEarly = $null
    if (-not $e) { return }
    try { if (-not $e.Proc.HasExited) { $e.Proc.Kill(); [void]$e.Proc.WaitForExit(3000) } } catch { }
    try { $e.Proc.Dispose() } catch { }
    try { if (Test-Path -LiteralPath $e.Path) { Remove-Item -LiteralPath $e.Path -Force -ErrorAction Stop } } catch { }
}

function Get-PatternEarlyRef([string]$image) {
    # Conversion lancee d avance (Start-PatternEarly) : resultat de New-PatternRef si elle vaut pour cette image, inchangee, et ce
    # gw, reussie, avec le fichier qu elle a ecrit (date entre son lancement et sa fin : une autre fenetre de l application partage
    # le dossier) ; $null sinon, et New-PatternRef convertit comme sans elle. Pas encore finie : attendue comme elle
    $e = $script:PatternEarly; if (-not $e) { return $null }
    $r = $null
    try {
        if ([string]$e.Key -ceq (Get-PatternImgKey $image) -and [string]$e.Gw -ceq [string]$script:GwExe) {
            if (-not $e.Proc.WaitForExit([int]$script:PatternRefWaitMs)) { $r = @{ Path = ''; Why = ((T 'gw convert non terminé après {0} s') -f "$([int]($script:PatternRefWaitMs / 1000))") } }
            elseif ([int]$e.Proc.ExitCode -eq 0 -and (Test-Path -LiteralPath $e.Path)) {
                $w = [System.IO.File]::GetLastWriteTimeUtc($e.Path)
                if ($w -ge $e.T0 -and $w -le ([datetime]$e.Proc.ExitTime).ToUniversalTime()) { $r = @{ Path = [string]$e.Path; Why = '' } }
            }
        }
    } catch { $r = $null }
    if ($r -and $r.Path) { $script:PatternEarly = $null; try { $e.Proc.Dispose() } catch { } } else { Remove-PatternEarly }
    return $r
}

function New-PatternRef([string]$image) {
    # Flux de reference de l image : @{ Path ; Why (raison de l echec, '' : fait) }. Un fichier deja la n est jamais lu, sauf
    # celui de la conversion lancee d avance pour cette image (Get-PatternEarlyRef) :
    # supprime avant la conversion, et le fichier rendu doit dater d apres son lancement. Attente de PatternRefWaitMs au
    # plus, puis arret du seul processus lance ici
    $r = Get-PatternEarlyRef $image; if ($r) { return $r }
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
        # Etape 12m : tableau pris tel quel ; par $(if ...), PowerShell le recopiait valeur par valeur (plusieurs millions)
        foreach ($j in 0, 1) { if ($ok) { $t = $u.T0; if ($j) { $t = $u.T1 }; $ok = [System.Linq.Enumerable]::SequenceEqual([int[]][ScpStats]::Decode($d, [int]$rv[$j].Off, [int]$rv[$j].Len, 1), [int[]]$t) } }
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

function Get-PatternCheckWhy([string]$img, $cp, [string]$eraseMode, $opts, [string]$userTs, [switch]$Preset) {
    # Controle apres ecriture ou comparaison du contenu qui exclut la table ; '' : rien. Comparaison suspendue pour la seance
    # (Test-ContentOff, 170) d abord : pour toutes les images ('*', comparaison non lancee), un redemarrage la relance ; pour
    # celle-ci seulement, sa comparaison a echoue, et rien ne dit qu elle reussira. Preset : sans le nombre de passes
    if (-not $cp -or -not $cp.Post -or $cp.Blocker -or (-not $Preset -and [int]$numWRepair.Value -lt 2)) { return (T 'contrôle après écriture et au moins 2 passes de réécriture nécessaires') }
    if (Test-ContentOff $img) {
        if ($script:ContentOff.ContainsKey('*')) { return (T 'comparaison du contenu suspendue après un défaut pendant cette séance ; redémarrez Studio') }
        return (T 'comparaison du contenu en défaut sur cette image pendant cette séance')
    }
    if (-not (Test-ContentRefApplies $img $eraseMode $opts $userTs)) { return (T "contenu de cette image non comparable par l'application") }
    return ''
}

function Test-PatternTracks([string]$img, $tw, $heads, [string]$userTs) {
    # Etape 12u : une piste au moins de cette ecriture peut-elle encore employer la table, d apres l image, le champ Pistes et
    # les zones apprises seulement (raisons cyl0, cyl, den et tab de Get-PatternFlux) ? Sans conversion. Image illisible : vrai, la
    # decision est celle du lancement
    $info = Get-IpfTrackInfo $img
    if ($null -eq $info) { return $true }
    $sel = Get-TSpecSelection $userTs; $tab = @{}
    foreach ($h in @($heads)) { $tab["$h"] = Get-PatternTable ([string]$tw.Src) ([string]$tw.Tgt) ([string]$tw.Fam) ([int]$h) }
    foreach ($k in @($info.Keys)) {
        $p = $k -split '\.'; $c = [int]$p[0]; $t = $tab[[string]$p[1]]; $i = $info[$k]
        if (-not $t -or ($sel.Cyls -and -not $sel.Cyls.ContainsKey($c))) { continue }
        if ([long]$i.Blocks -le 0 -or [long]$i.Bits -le 0 -or [long]$i.Den -ne 2) { continue }
        $z = Get-PatternZone $c
        if ($z -ge 0 -and $t.Has[$z]) { return $true }
    }
    return $false
}

function Get-PatternFastWhy([string]$img, $tw, $heads, $opts, [string]$userTs, $cp, [string]$eraseMode) {
    # Etape 12i : ecriture rapide d un IPF pour un lecteur cible dont une tete ecrite a une table valable, que « Soignee »
    # emploierait d apres les conditions connues ici : la raison et le remede ; '' sinon. Conditions d une ecriture soignee : courbes
    # propres du lecteur qui ecrit (celles d une ecriture lente, et celles que l onglet a chargees : $tw.ViewWhy,
    # Get-TargetWriteInfo, 140), options, comparaison du contenu possible et non suspendue, avec le controle que « Soignee » pose ;
    # etape 12u : et une piste au moins qui puisse l employer (Test-PatternTracks)
    $src = [string]$tw.Src; $tgt = [string]$tw.Tgt; $fam = [string]$tw.Fam
    if (-not $src -or -not $tgt -or $tw.ViewWhy) { return '' }
    $own = Get-DriveFamilyCurves $src $fam $true           # tableau protege par la virgule : pas de @() autour de l appel
    if ((Get-PatternCtxWhy $img $(if (@($own).Count -gt 0) { $tw } else { $null })) -or (Get-PatternOptWhy $opts $userTs -Preset)) { return '' }
    if (Get-PatternCheckWhy $img @{ Post = $true; Blocker = $(if ($cp) { $cp.Blocker } else { $null }) } $eraseMode $opts $userTs -Preset) { return '' }
    foreach ($h in @($heads)) { if (Get-PatternTable $src $tgt $fam ([int]$h)) { if (Test-PatternTracks $img $tw $heads $userTs) { return (T "écriture rapide (choisissez « Soignée » pour l'employer)") }; return '' } }
    return ''
}

function Get-PatternLikely([string]$img, [bool]$slow, $tw, $cp, $heads, [string]$userTs, $opts, [string]$eraseMode, [switch]$Preset) {
    # Avant l ecriture (Get-WritePlan, 145 ; Test-PatternLikely) : @{ On ; Why ; None }. On : Get-PatternPlan retiendrait-il la table,
    # d apres ses seules conditions connues sans conversion (off, ctx, opt, check, notab, dans le meme ordre) ? La conversion de
    # l image et le tri des pistes peuvent encore l ecarter : aucun nombre de pistes n est annonce. Why (etape 12i) : raison a
    # dire quand le couple a une table et que cette ecriture d un IPF ne l emploiera pas (rapide : Get-PatternFastWhy) ; ''
    # sinon : reglage decoche, couple sans table, autre image, restauration. Aucun effet : ni journal, ni fichier, ni barre d etat.
    # Une erreur : faux, sans raison (Get-PatternPlan la dira). Preset : carte « Soignee », choisie ou non : la case « Sans
    # verification » et le nombre de passes sont ceux que Set-WritePreset (140) poserait, pas ceux de l onglet. None (etape 12u) :
    # table valable, mais aucune piste de cette ecriture ne peut l employer, ce qui se sait sans conversion (Test-PatternTracks)
    $r = @{ On = $false; Why = ''; None = $false }
    if (-not (Test-PatternOn)) { return $r }
    try {
        if (-not $tw -or -not $tw.Applies -or -not $tw.Tgt) { return $r }
        if ($script:Restore -or [System.IO.Path]::GetExtension($img) -ine '.ipf') { return $r }
        if (-not $slow) { $r.Why = [string](Get-PatternFastWhy $img $tw $heads $opts $userTs $cp $eraseMode); return $r }
        $w = Get-PatternCtxWhy $img $(if ($tw.Xfer) { $tw } else { $null })
        if (-not $w) { $w = Get-PatternOptWhy $opts $userTs -Preset:$Preset }
        if (-not $w) { $w = Get-PatternCheckWhy $img $cp $eraseMode $opts $userTs -Preset:$Preset }
        if (-not $w) {
            foreach ($h in @($heads)) {
                if (-not (Get-PatternTable ([string]$tw.Src) ([string]$tw.Tgt) ([string]$tw.Fam) ([int]$h))) { continue }
                if (Test-PatternTracks $img $tw $heads $userTs) { $r.On = $true } else { $r.None = $true; $r.Why = (T "aucune piste de cette écriture ne peut l'employer") }
                return $r
            }
            $w = Get-PatternNoTabWhy ([string]$tw.Src) ([string]$tw.Tgt) ([string]$tw.Fam) $heads
        }
        if (Test-PatternStored ([string]$tw.Src) ([string]$tw.Tgt)) { $r.Why = [string]$w }
    } catch { $r.On = $false; $r.Why = ''; $r.None = $false }
    return $r
}

function Test-PatternLikely([string]$img, [bool]$slow, $tw, $cp, $heads, [string]$userTs, $opts, [string]$eraseMode, [switch]$Preset) {
    # Get-PatternLikely, sa seule decision (durees des cartes : Get-WrModeMinutes, 147)
    return [bool](Get-PatternLikely $img $slow $tw $cp $heads $userTs $opts $eraseMode -Preset:$Preset).On
}

function Get-PatternStaleWhy([string]$src, [string]$tgt, [string]$fam, $heads) {
    # Table perimee pour une tete de l ecriture ($heads) : la raison (Test-PatternStale) ; '' sinon
    foreach ($h in @($heads)) { $w = [string](Test-PatternStale $src $tgt $fam ([int]$h)); if ($w) { return $w } }
    return ''
}

function Get-PatternNoTabWhy([string]$src, [string]$tgt, [string]$fam, $heads = @(0, 1)) {
    # Aucune tete de cette ecriture ($heads) n a de table valable : table perimee, sinon aucune pour cette famille, ou pour
    # cette tete quand l autre en a une. Forme courte, pour l interface (le journal dit en plus comment l apprendre :
    # Get-PatternPlan)
    $w = [string](Get-PatternStaleWhy $src $tgt $fam $heads)
    if ($w) { return $w }
    foreach ($h in 0, 1) { if (Get-PatternTable $src $tgt $fam $h) { return ((T 'aucune table apprise pour la tête {0}, {1} → {2} ({3})') -f (@($heads) -join ', '), $src, $tgt, (Get-CalibFamilyName $fam)) } }
    return ((T 'aucune table apprise pour {0} → {1} ({2})') -f $src, $tgt, (Get-CalibFamilyName $fam))
}

function Get-PatternCrossNote([string]$src, $targets) {
    # Fenetre de choix de la calibration croisee (Start-CrossCalib, 270) : phrase sur les tables qui valent encore et que la
    # nouvelle courbe perimerait, couple et famille nommes ; '' sans elles
    $l = @()
    foreach ($t in @($targets)) { foreach ($f in 'std', 'long') {
        $e = Get-PatternEntry $src ([string]$t) $f
        if ($e -and ((Test-PatternValid $e $src ([string]$t) $f 0) -or (Test-PatternValid $e $src ([string]$t) $f 1))) { $l += ('{0} → {1} ({2})' -f $src, [string]$t, (Get-CalibFamilyName $f)) }
    } }
    if ($l.Count -eq 0) { return '' }
    return ((T "Table par motif apprise sur la courbe actuelle : {0}. Une nouvelle courbe de cette famille pour ce lecteur cible la périme, et seul ce lecteur cible pourra en faire apprendre une autre ; « Revenir à une calibration précédente » rétablit la courbe, et sa table si la copie de secours la garde encore (deux versions au plus).") -f ($l -join ', '))
}

function Get-PatternDirectText($direct) {
    # Pistes ecrites directement malgre la table, par raison (codes de Get-PatternFlux), pour le journal ; '' sans elles
    $g = @{}
    foreach ($k in @($direct.Keys)) {
        $n = switch ([string]$direct[$k]) { 'cyl0' { 0 } 'cyl' { 1 } 'len' { 2 } 'den' { 3 } 'ref' { 3 } 'gap' { 3 } 'tab' { 4 } default { 5 } }
        if (-not $g.ContainsKey($n)) { $g[$n] = @() }; $g[$n] += [string]$k
    }
    if ($g.Count -eq 0) { return '' }
    $nm = @((T 'cylindre 0'), (T 'au-delà du cylindre 79'), (T 'précompensation adaptée à la longueur de la piste'), (T 'densité, flux de référence ou raccord'), (T 'zone sans table'), (T 'déplacement hors des limites'))
    $l = @(foreach ($n in 0..5) { if ($g.ContainsKey($n)) { (T '{0} : {1}') -f $nm[$n], (Format-TrackList (Sort-TrackKeys $g[$n])) } })
    return ((T "Pistes écrites directement depuis l'image, par raison : {0}.") -f ($l -join (T ' ; ')))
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
    # More (etape 12i) : seconde ligne de journal d une ecriture avec la table, raisons des pistes directes.
    # Reglage decoche : retour immediat, aucun effet. ctx, opt, check : dits au journal seulement pour une ecriture soignee
    # d un IPF pour un lecteur cible, hors restauration. Une erreur n arrete jamais l ecriture : On faux, une ligne, ecriture habituelle. Ecriture lancee de
    # la page « Ecrire » : WrRun.NoPat dit a son suivi si la table annoncee n est pas employee (Update-WrSteps, 147), et
    # WrRun.PatWhy (etape 12i) pourquoi, si le couple a une table ('' sinon : l ecran de fin n en dit rien) ; WrRun.PatGap :
    # parties sans table d une table partielle (Get-PatternGapText). Ecriture rapide : une ligne, et PatWhy, seulement si
    # « Soignee » emploierait une table (Get-PatternFastWhy). $wf :
    # Get-WriteFactorPlan (140) : sans table apprise, la ligne ne propose de mesurer la disquette apres l ecriture que si le
    # facteur d une tete a ete mesure sur elle (Test-TargetRecalKLearn, 172 ; Pat.KL de la memoire) ; sinon elle dit ce qu il
    # faudra
    $r = @{ On = $false; Why = 'off'; Text = ''; More = ''; File = ''; Ref = ''; Tracks = @{}; Off = @{}; Direct = @{}; Dir = @(); W = @{ 0 = ''; 1 = '' }; Tab = @{ 0 = $null; 1 = $null }; Q = 0.0; MaxNs = 0.0; MinNs = 0.0; Hold = $null }
    if ($script:WrRun) { $script:WrRun.NoPat = $true; $script:WrRun.PatWhy = ''; $script:WrRun.PatGap = '' }
    try { Clear-PatternNotes } catch { }                   # etape 12j : affichage seul
    if (-not (Test-PatternOn)) { return $r }
    $r.Why = 'ctx'
    if (-not $tgtDrive) { return $r }
    # Etape 12i : reglage coche par defaut : rien au journal pour une image que la table ne concerne jamais, ni en restauration
    if ($script:Restore -or [System.IO.Path]::GetExtension($img) -ine '.ipf') { return $r }
    $no = (T 'Table par motif non employée : {0}. Écriture habituelle.'); $old = [string]$stOp.Text; $say = ''
    if (-not $slow) {
        try { $say = [string](Get-PatternFastWhy $img $tw $heads $opts $userTs $cp $eraseMode) } catch { $say = '' }
        if ($say) { $r.Text = $no -f $say; if ($script:WrRun) { $script:WrRun.PatWhy = $say } }
        return $r
    }
    try {
        $w = Get-PatternCtxWhy $img $xp
        if (-not $w) { $r.Why = 'opt'; $w = Get-PatternOptWhy $opts $userTs }
        if (-not $w) { $r.Why = 'check'; $w = Get-PatternCheckWhy $img $cp $eraseMode $opts $userTs }
        $src = [string]$tw.Src; $fam = [string]$tw.Fam
        if (-not $w) {
            $r.Why = 'notab'; $any = $false
            foreach ($h in @($heads)) { $r.Tab[[int]$h] = Get-PatternTable $src $tgtDrive $fam ([int]$h); if ($r.Tab[[int]$h]) { $any = $true } }
            if (-not $any) {
                $w = Get-PatternStaleWhy $src $tgtDrive $fam $heads
                if (-not $w) {
                    $say = Get-PatternNoTabWhy $src $tgtDrive $fam $heads
                    $kl = @(@($heads) | Where-Object { Test-TargetRecalKLearn $wf ([int]$_) $slow }).Count
                    $w = $say + (T ' ; ') + ($(if ($kl -gt 0) { (T "pour l'apprendre, mesurez les 80 cylindres de cette disquette avec le lecteur {0} après l'écriture") }
                           else { (T "cette écriture ne permettra pas de l'apprendre, son facteur n'ayant pas été mesuré sur la disquette : il faudra une écriture dont « Mesurer la disquette avant l'écriture lente » aura déterminé ce facteur sur l'image à écrire, puis une mesure de la disquette par le lecteur {0}") }) -f $tgtDrive)
                }
            }
        }
        if (-not $w) {
            $r.Why = 'ref'
            $stOp.Text = (T "Préparation du flux de l'image…"); $status.Refresh()
            if ($null -ne $script:UiMarks) { Add-UiMark (T "préparation du flux de l'image") }   # etape 12m : duree dite a part (600)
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
        if ($w) { $r.Text = $no -f $w; if (-not $say) { $say = [string]$w } }
        else {
            $r.On = $true; $r.Why = ''; $r.Q = [double]$script:PatternQ
            $sk = Sort-TrackKeys @($r.Direct.Keys); $r.Dir = [string[]]@($sk)
            $r.Text = ((T "Table par motif {0} → {1} : {2} piste(s) écrites par un flux préparé (dosage {3}, déplacement maximal {4} ns), {5} piste(s) écrites directement depuis l'image : {6}.") -f $src, $tgtDrive, "$($r.Tracks.Count)",
                (Format-UiNum $r.Q '0.0#'), (Format-UiNum $r.MaxNs '0'), "$($r.Direct.Count)", $(if ($r.Dir.Count) { Format-TrackList $r.Dir } else { (T 'aucune') }))
            $r.More = Get-PatternDirectText $r.Direct
        }
    } catch { $r.On = $false; $r.Why = 'err'; $say = ((T 'erreur : {0}') -f ([string]$_.Exception.Message).TrimEnd('.', ' ')); $r.Text = $no -f $say }
    finally { $stOp.Text = $old; if (@('off', 'ctx', 'opt', 'check', 'notab') -cnotcontains [string]$r.Why) { if ($null -ne $script:UiMarks) { Add-UiMark (T "préparation de l'écriture") } } }
    if ($r.On) { $script:PatternPlan = $r; if ($script:WrRun) { $script:WrRun.NoPat = $false; $script:WrRun.PatGap = [string](Get-PatternGapText $src $tgtDrive $fam $heads) } } else { Remove-PatternFiles $r; $r.File = ''; $r.Ref = '' }
    if (-not $r.On -and $script:WrRun -and (Test-PatternStored ([string]$tw.Src) $tgtDrive)) { $script:WrRun.PatWhy = $say }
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
    # Champ Pat du controle (Rep, 170) d une ecriture avec table : N0, nombre de pistes ecrites avec elle au lancement ; File, Ref, Hold (Get-PatternPlan) ; Flux : cles dont la derniere ecriture vient du
    # flux prepare ; Ok : celles dont le contenu a ete compare avec succes depuis (Set-PatternVerdicts seule l ecrit) ; NoCmp :
    # celles que rien n a pu comparer ; Direct : cles reecrites depuis l image ; Off : ecriture finie hors de l index ;
    # Forced : cles ou la comparaison decide a cause du flux prepare seul (Add-PatternSure) ; Tab ; Q. Une cle de Flux absente
    # de Ok n est verifiee par personne (Get-PatternOpen). Mix : Rep.AsymMix d avant Get-PatternAsymMix (Start-ImageWrite)
    $fx = @{}; foreach ($k in @($plan.Tracks.Keys)) { $fx[[string]$k] = $true }
    $of = @{}; if ($plan.Off) { foreach ($k in @($plan.Off.Keys)) { $of[[string]$k] = $true } }
    return @{ N0 = $fx.Count; File = [string]$plan.File; Ref = [string]$plan.Ref; Hold = $plan.Hold; Flux = $fx; Ok = @{}; NoCmp = @{}; Direct = @{}; Off = $of; Forced = @{}; Mix = $null; Run = $false; Tab = $plan.Tab; Q = [double]$plan.Q }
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
    # Les autres : depuis l image, avec --precomp et la verification de gw ; dites au journal : celles au contenu different ou
    # non comparable, puis (etape 12i) les autres pistes du flux qui perdent la table (passe 2, ou fichier disparu). Toute piste du flux reecrite, par l un ou par l autre, n est plus verifiee : Ok, la ligne « Write all »
    # et le resultat de la comparaison d avant sont retires
    $fx = @{}; $bad = @(); $off = @(); $has = (Test-Path -LiteralPath ([string]$rep.Pat.File))
    foreach ($k0 in @($keys)) {
        $k = [string]$k0
        if (-not $rep.Pat.Flux.ContainsKey($k)) { continue }
        if (-not $rep.Pat.Ok.ContainsKey($k)) { $bad += $k } elseif ([int]$rep.Round -eq 1 -and $has) { $fx[$k] = $true } else { $off += $k }
        $rep.Pat.Ok.Remove($k)
        if ($null -ne $script:WriteSplice) { $script:WriteSplice.Remove($k) }
        if ($rep.Content) { $rep.Content.Done.Remove($k); $rep.Content.Skip.Remove($k) }
    }
    if ($bad.Count -gt 0) { Append-Log ((T "Table par motif : {0} piste(s) au contenu différent ou non comparable, réécrites directement depuis l'image avec la vérification de gw : {1}") -f "$($bad.Count)", "$(Format-TrackList (Sort-TrackKeys $bad))") }
    if ($off.Count -gt 0) { Append-Log ((T "Table par motif : {0} piste(s) réécrites directement depuis l'image, sans la table : {1}") -f "$($off.Count)", "$(Format-TrackList (Sort-TrackKeys $off))") }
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
