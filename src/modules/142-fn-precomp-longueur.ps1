# ============================== FONCTIONS : PRECOMPENSATION SELON LA LONGUEUR DES PISTES ====================
# 12.14 : une image IPF est ecrite avec la courbe de precompensation de sa famille (standard 2 us ou long track 1,89 us,
# d apres sa cellule mediane), alors que certaines de ses pistes n ont pas la longueur des autres : pistes de longueur
# standard d une image a longues pistes (cylindre 0, piste d une protection), longue piste d une image standard. Ces
# pistes etaient ecrites avec la precompensation de l autre longueur. Ici, chaque piste recoit la part t de l ecart entre
# les courbes des deux familles qui correspond a sa longueur (constantes TrackLen*, 040) :
#   t = (bits de la piste - longueur de reference des pistes de l image) / (bits de l autre famille G - bits de la
#   famille F), borne a [0 ; 1] ; 12.15 : image standard (G plus longue que F) : borne a [0 ; t max], t max etant la
#   part d une piste plus longue que la reference de TrackLenMaxExcess (040 : plus longue piste essayee sur le materiel,
#   Get-TrackLenShareRel). Une piste dont l ecart a la reference depasse l ecart entre les longueurs des deux familles
#   (t > 1 ; ces longueurs sont celles des courbes utilisees : une piste un peu plus courte que la famille long track
#   peut donc etre concernee) recoit une loi prolongee au-dela de la valeur V1 de la part 1 (12.15 rc2, lot C :
#   Get-TrackLenValue) : V = V1 + Kx x (t - 1) x (V1 - W), Kx etant le gain mesure pour le regime de l ecriture, puis
#   bornee au maximum de ce regime, tire des essais ou choisi par prudence (040 : lecteur cible : TrackLenExtGain,
#   TrackLenExtMaxRatio x V1 et max(V1, TrackLenExtTargetMaxNs) ; lecteur qui ecrit pour lui-meme : TrackLenExtGainSelf et
#   max(V1, TrackLenExtSelfMaxNs), jamais sous V1, la valeur de la 12.15 rc1, et seulement quand V1 ne depasse pas
#   TrackLenExtSelfBaseMaxNs) ; Get-TrackLenWrite ;
#   au-dela de la part 1 seulement, W est prise avant ses arrondis au ns (12.15 rc3, P3 : la pente y est forte), la valeur
#   n etant jamais sous celle de la 12.14 (part 1 sur W arrondie) ;
#   jusqu a la part 1 : W'(c) = W(c) x (1 + t x (RG(c) / RF(c) - 1)), arrondi au ns ;
# W : valeur de la tete apres toutes les autres regles (facteur de la disquette, courbe pour le lecteur cible, recalage) ;
# RF, RG : courbes des deux familles de meme origine que la courbe ecrite et de la meme tete physique (courbes croisees
# « source>cible » d une ecriture pour un lecteur cible, courbes du lecteur sinon).
# La part est mesuree depuis la longueur de reference des pistes de l image (Get-TrackLenRefBits : leur mediane ; pour
# un nombre pair de pistes, la valeur centrale HAUTE, celle qui donne la famille de l image), et non depuis la longueur
# de la courbe de sa famille : W est reglee pour le gros des pistes de l image (facteur de la disquette mesure sur
# l image meme), une piste « a part » l est par rapport a elles, et les images n ont pas exactement la longueur du
# motif des courbes (une piste AmigaDOS d un IPF est plus longue que le motif standard de 1,3 %) : mesuree depuis le
# motif, la part de toutes les pistes d une telle image approcherait le seuil, qui la couperait en pistes adaptees et
# pistes laissees sans que rien les distingue. Les longueurs des deux familles ne donnent que l echelle, avec son
# signe : pour une image a longues
# pistes, G - F est negatif et une piste plus COURTE que la reference a une part positive. Une piste de l autre cote de
# la reference a la part 0 (rien n est extrapole) ; la reference a la part 0 par construction : aucune garde sur la
# longueur courante de l image.
# Fonctions de calcul sans interface (Get-TrackLenRefBits, Get-TrackLenShareRel, Get-TrackLenValue, Get-TrackLenPlan,
# Get-TrackLenAsymExcess, Get-TrackLenLogText, Get-TrackLenMeasureSkip) ; Get-TrackLenWrite lit l onglet pour
# Start-ImageWrite (140). Reglage trackLenFix (040, page « Parametres ») ; decoche : rien n est calcule, profils
# transmis identiques a ceux de la 12.13

function Get-TrackLenOther([string]$fam) {
    # Autre famille double densite : 'long' pour 'std', 'std' pour 'long' ; '' pour toute autre famille (haute densite)
    if ($fam -eq 'std') { return 'long' }
    if ($fam -eq 'long') { return 'std' }
    return ''
}

function Test-TrackLenSpec([string]$spec) {
    # Profil --precomp fait des seules entrees « cylindre=ns » jointes par « : » (profils du mode Auto) ; un profil d une
    # autre forme (type=..., champ vide) n est jamais reconstruit
    return [bool]($spec -and $spec -match '^\s*\d+\s*=\s*\d+\s*(:\s*\d+\s*=\s*\d+\s*)*$')
}

function Get-TrackLenCurve($curves, [int]$phys) {
    # Courbe de la tete physique $phys dans les courbes appliquees a une famille (une courbe commune, ou deux par tete :
    # Get-FamilyCurves, Get-DriveFamilyCurves, Get-TargetCurves) : la premiere pour la tete 0, la derniere pour la tete 1 ;
    # $null sans courbe ou sans profil lisible
    $l = @(foreach ($c in $curves) { if ($c) { $c } })
    if ($l.Count -eq 0) { return $null }
    $cv = $l[$(if ($phys -eq 0) { 0 } else { $l.Count - 1 })]
    if (-not (Test-TrackLenSpec ([string]$cv.Spec))) { return $null }
    return $cv
}

function Get-TrackLenFamilyBits([string]$fam, $curveF = $null, $curveG = $null) {
    # Longueurs de piste des deux familles, en bits : @{ F ; G }, F pour la famille $fam de l ecriture, G pour l autre.
    # Champ Bits des courbes (bits du motif de leur calibration) quand il est renseigne, sinon TrackLenStdBits ou
    # TrackLenLongBits ; longueurs incoherentes (famille long track pas plus longue que la standard) : les deux
    # constantes
    $nom = @{ std = [double]$script:TrackLenStdBits; long = [double]$script:TrackLenLongBits }
    $g = Get-TrackLenOther $fam
    if (-not $g) { return @{ F = 0.0; G = 0.0 } }
    $bf = if ($curveF -and $null -ne $curveF.Bits -and [double]$curveF.Bits -gt 0) { [double]$curveF.Bits } else { [double]$nom[$fam] }
    $bg = if ($curveG -and $null -ne $curveG.Bits -and [double]$curveG.Bits -gt 0) { [double]$curveG.Bits } else { [double]$nom[$g] }
    $lg = if ($fam -eq 'long') { $bf } else { $bg }
    $st = if ($fam -eq 'long') { $bg } else { $bf }
    if (-not ($lg -gt $st)) { $bf = [double]$nom[$fam]; $bg = [double]$nom[$g] }
    return @{ F = $bf; G = $bg }
}

function Get-TrackLenRefBits($vals) {
    # 12.14 (version finale) : longueur de reference des pistes d une image, depuis laquelle leur part est mesuree
    # (Get-TrackLenShareRel) : valeur centrale des longueurs $vals triees, d indice Floor(n / 2) : la mediane pour un
    # nombre impair, la valeur centrale HAUTE pour un nombre pair ; 0 sans longueur ($null ignores). Pour un nombre pair,
    # c est la valeur qui donne la famille de l image (Get-IpfCellInfo, 220 : valeur centrale haute) : une image coupee
    # en deux moities egales de longueurs differentes a sa reference dans la moitie de sa famille, et ses pistes de
    # l autre longueur recoivent la part de leur longueur (pres de 1). Get-Median (230), utilisee jusqu a la rc2, prenait
    # la moyenne des deux valeurs centrales, entre les deux moities : ces pistes n en recevaient que la moitie. Deux
    # valeurs centrales egales : meme reference qu avec Get-Median ; a quelques bits l une de l autre : reference plus
    # haute de ces quelques bits. Nombre impair : la vraie mediane, comme avec Get-Median (12.15 rc2, C5.5 :
    # Get-IpfCellInfo, 220, prend le meme indice Floor(n / 2) ; jusqu a la rc1, il arrondissait n / 2 au pair, un rang
    # plus haut quand (n - 1) / 2 est impair)
    $s = @(@(foreach ($v in @($vals)) { if ($null -ne $v) { [double]$v } }) | Sort-Object)
    if ($s.Count -eq 0) { return 0.0 }
    return [double]$s[[int][math]::Floor($s.Count / 2)]
}

function Get-TrackLenShareRel([double]$bits, [double]$ref, [double]$bitsF, [double]$bitsG) {
    # Part t d une piste de $bits bits, mesuree depuis la longueur de reference $ref (Get-TrackLenRefBits de l image :
    # t = 0) a l echelle de l ecart entre les longueurs des deux familles ($bitsG - $bitsF, avec son signe : negatif pour
    # une image a longues pistes, dont une piste plus courte que la reference a une part positive), bornee a [0 ; 1] :
    # 0 pour une piste de l autre cote de la reference (rien n est extrapole), 1 au-dela d un ecart entier. 0 sans
    # longueur exploitable : piste, reference ou famille nulle ou negative, familles de meme longueur.
    # 12.15 : image standard ($bitsG plus longue que $bitsF) : une piste dont l ecart a la reference depasse celui des
    # deux familles a une part au-dela de 1 (Get-TrackLenValue prolonge la loi) ; image a longues pistes : bornee a 1
    # comme en 12.14 (une piste plus courte que la famille standard n a pas ete essayee). Part au-dela de 1 ramenee a 1
    # par Get-TrackLenPlan sans $beyond.
    # 12.15 rc2 (lot C, C2) : borne haute de la part d une image standard : t max = max(1 ; TrackLenMaxExcess x $ref /
    # ($bitsG - $bitsF)), la part d une piste plus longue que la reference de TrackLenMaxExcess (11,2 %, plus longue piste
    # essayee) ; une piste plus longue encore a la part t max. Une meme piste a ainsi la meme longueur bornee avec les
    # courbes propres et les courbes croisees (la rc1 bornait la part a 2,1 : 2,50 avec les unes, 2,10 avec les autres)
    if (-not ($bits -gt 0) -or -not ($ref -gt 0) -or -not ($bitsF -gt 0) -or -not ($bitsG -gt 0) -or $bitsF -eq $bitsG) { return 0.0 }
    $max = 1.0
    if ($bitsG -gt $bitsF) { $max = [double][math]::Max(1.0, [double]$script:TrackLenMaxExcess * $ref / ($bitsG - $bitsF)) }
    return [double][math]::Max(0.0, [math]::Min($max, ($bits - $ref) / ($bitsG - $bitsF)))
}

function Get-TrackLenValue([int]$w, [double]$t, [double]$rf, [double]$rg, [int]$hard, [double]$kx = 1.0, [double]$rMax = 0, [double]$selfMax = 0, [double]$baseMax = 0, [double]$raw = [double]::NaN) {
    # Valeur ecrite d une piste de part $t : W' = W x (1 + t x (RG / RF - 1)), arrondie au ns (au pair, comme
    # ConvertTo-ScaledSpec, 274), au moins 0 et au plus max($hard, W) : la borne de precompensation en vigueur, sans
    # jamais abaisser par elle une valeur qui la depasse deja. Inchangee : part nulle, valeur nulle, RF nul ou negatif.
    # 12.15 : au-dela de 1 (part bornee par Get-TrackLenShareRel), la loi n est prolongee que vers le haut : RG pas plus
    # grand que RF au cylindre (ou RG negatif, ramene a 0), la part revient a 1, valeur de la 12.14. Part entre 0 et 1 :
    # calcul de la 12.14, inchange.
    # 12.15 rc2 (lot C, C2 puis C1) : au-dela de 1, avec V1 = W x RG / RF (valeur de la part 1) :
    #   V = V1 + $kx x (t - 1) x (V1 - W), soit W x (1 + (1 + $kx x (t - 1)) x (RG / RF - 1)) ; $kx a 1 : calcul de la
    #   12.15 rc1, a l identique ; $kx nul ou negatif : part ramenee a 1 ;
    #   $rMax > 0 (ecriture pour un lecteur cible) : V au plus $rMax x V1 ;
    #   $selfMax > 0 : borne absolue : V au plus max(V1, $selfMax) : jamais au-dela de la plus forte valeur retenue par
    #   les essais, sauf la valeur V1, deja ecrite par la rc1, gardee telle quelle (cloture de l etape 5 : lecteur qui ecrit
    #   pour lui-meme, TrackLenExtSelfMaxNs, et lecteur cible, TrackLenExtTargetMaxNs) ;
    #   $baseMax > 0 (cloture de l etape 5, lecteur qui ecrit pour lui-meme) : V1 au-dela de $baseMax : part ramenee a 1,
    #   valeur de la rc1 (la loi prolongee n a ete essayee que pour un lecteur dont V1 est loin sous la borne absolue) ;
    #   puis arrondi et borne de precompensation comme avant. $rMax, $selfMax et $baseMax a 0 : aucune de ces bornes
    # 12.15 rc3 (P3) : $raw, valeur W avant ses arrondis (NaN, defaut : W). Au-dela de 1, la pente est forte : 1 ns d arrondi
    # de W vaut jusqu a 20 ns environ de V. La loi prolongee et ses trois bornes ($rMax, $selfMax, $baseMax) sont donc
    # calculees sur $raw, arrondies une seule fois a la fin. Part au plus 1, ou ramenee a 1 (RG au plus RF, $kx nul,
    # $baseMax) : calcul sur W arrondi, inchange. Plancher au-dela de 1 : valeur de la part 1 sur W arrondi (12.14) ; sans
    # lui, une part a peine au-dela de 1, ou V1 au-dela de $selfMax, donnait moins qu elle quand $raw est sous W
    if (-not ($t -gt 0) -or $w -le 0 -or -not ($rf -gt 0)) { return $w }
    if ($rg -lt 0) { $rg = 0.0 }
    if ($t -gt 1 -and -not ($rg -gt $rf)) { $t = 1.0 }
    if ($t -gt 1 -and -not ($kx -gt 0)) { $t = 1.0 }
    $wx = [double]$w
    if ($t -gt 1 -and $raw -gt 0) { $wx = $raw }
    if ($t -gt 1 -and $baseMax -gt 0 -and $wx * $rg / $rf -gt $baseMax) { $t = 1.0; $wx = [double]$w }
    $te = $t
    if ($t -gt 1 -and $kx -ne 1) { $te = 1.0 + $kx * ($t - 1.0) }
    $v = $wx * (1.0 + $te * ($rg / $rf - 1.0))
    if ($t -gt 1) {
        $v1 = $wx * (1.0 + ($rg / $rf - 1.0))
        if ($rMax -gt 0) { $v = [math]::Min($v, $rMax * $v1) }
        if ($selfMax -gt 0) { $v = [math]::Min($v, [math]::Max($v1, $selfMax)) }
    }
    $v = [math]::Round($v)
    if ($t -gt 1) { $v = [math]::Max($v, [math]::Round([double]$w * (1.0 + ($rg / $rf - 1.0)))) }
    return [int][math]::Max(0.0, [math]::Min($v, [double][math]::Max($hard, $w)))
}

function Get-TrackLenPlan($bits, [string]$fam, [bool]$slow, $specs, $physMap, $heads, $sel, $rf, $rg, [int]$hard, [bool]$beyond = $false, [double]$kx = 1.0, [double]$rMax = 0, [double]$selfMax = 0, [double]$baseMax = 0, $raw = $null) {
    # Plan de l adaptation d une ecriture, sans interface. $bits : 'c.h' -> bits des pistes de l image (Get-IpfTrackBits,
    # 274) ; $fam : famille de l ecriture ; $specs : profils --precomp des tetes PHYSIQUES apres toutes les autres regles
    # (@{ 0 ; 1 } ; ecriture rapide : profil commun en 0) ; $physMap : tete logique -> tete physique qui l ecrit
    # (Get-WriteHeadSpecs, hswap compris) ; $heads : tetes logiques ecrites ; $sel : pistes retenues par le champ Pistes
    # (Get-TSpecSelection, $null : toutes) ; $rf, $rg : courbes de rapport des familles F et G ; $hard : borne en vigueur ;
    # $beyond (12.15) : loi prolongee au-dela de la part 1 permise (toute ecriture de Get-TrackLenWrite depuis la rc2) ;
    # faux par defaut : part bornee a 1, plan de la 12.14. $kx, $rMax, $selfMax (12.15 rc2, lot C) : gain de la pente
    # au-dela de 1 et bornes de la valeur (Get-TrackLenValue) ; par defaut 1, 0 et 0 : loi de la 12.15 rc1. $baseMax
    # (cloture de l etape 5) : V1 au-dela duquel la loi n est pas prolongee (Get-TrackLenValue) ; 0 : aucune limite.
    # $raw (12.15 rc3, P3) : valeurs des profils $specs avant leurs arrondis, tete physique -> tableau par cylindre (la
    # derniere valeur vaut au-dela), pour la loi prolongee seulement ; $null ou tete absente : valeurs de $specs.
    # Rend @{ On (une piste adaptee au moins) ; Why ('' ; 'curveF', 'curveG' : rien n est adapte, voir plus bas) ;
    # Fam ; Other ; Specs = @{ 0 ; 1 } (profils des tetes physiques : la chaine recue, telle quelle, quand aucune de ses
    # valeurs ne change) ; Mix (cles 'c.h' adaptees, triees) ; Tracks ('c.h' -> @{ T ; Cyl ; Phys ; Old ; New ; Ext ; Cap }) ;
    # First (ecriture lente : tete logique -> @{ Cyl ; Old ; New } de son premier cylindre adapte ; rapide : cle 0) ;
    # Concerned (pistes ecrites de part t >= TrackLenMinShare, triees) ; Left (ecriture rapide : pistes concernees
    # laissees, les deux pistes du cylindre n ayant pas la meme part) ; BitsF ; BitsG ; MedBits }.
    #  - Part de chaque piste (Get-TrackLenShareRel) : mesuree depuis MedBits, longueur de reference de TOUTES les pistes
    #    de $bits (Get-TrackLenRefBits : mediane, valeur centrale haute pour un nombre pair ; pistes de l image qui
    #    portent des donnees, quelles que soient les tetes et les pistes ecrites), a l echelle de l ecart entre les
    #    longueurs des deux familles, celles des courbes de la tete 0
    #    (Get-TrackLenFamilyBits). Une image dont toutes les pistes s ecartent ensemble de la longueur du motif de sa
    #    courbe n a donc aucune piste concernee, et une piste de l autre cote de la reference non plus.
    #  - 'curveF', 'curveG' : courbe de rapport de la famille absente ou sans profil lisible : rien.
    #  - Ecriture lente : chaque tete a son profil, chaque piste concernee recoit sa part. Ecriture rapide : un seul profil
    #    pour les deux tetes : un cylindre n est adapte que si ses deux pistes ecrites ont la meme part a TrackLenPairTol
    #    pres (moyenne des deux, au moins TrackLenMinShare) ; une seule piste ecrite de longueur connue : la sienne.
    #    12.15 : la part commune ne depasse 1 que si les deux parts depassent 1 et sont proches ; sinon (l une au plus a
    #    1, ou parts trop differentes) regle appliquee aux parts bornees a 1, comme en 12.14 : un cylindre adapte en 12.14
    #    l est encore, a la meme valeur, et une piste de part au plus 1 garde toujours sa valeur de la 12.14.
    #  - 12.15 : Ext d une piste : loi prolongee au-dela de la famille long track qui change sa valeur (part au-dela de 1
    #    et valeur differente de celle de la part 1, Get-TrackLenValue : RG pas plus grand que RF, borne), pour la ligne
    #    de journal. 12.15 rc2 : Cap d une piste : piste Ext dont la valeur est ramenee par $rMax ou $selfMax (ligne de
    #    journal « limitee(s) »).
    #  - 12.15 (lot 3b) : sans $beyond, part de chaque piste bornee a 1 des sa mesure : valeurs, Mix, Left, First, Ext
    #    (toujours faux), ligne de journal et asymetrie attendue (Get-TrackLenAsymExcess lit T) de la 12.14.
    #  - Piste inchangee, donc hors de Mix : valeur ecrite nulle, RF nul au cylindre, profil de la tete d une autre forme.
    $g = Get-TrackLenOther $fam
    $r = @{ On = $false; Why = ''; Fam = $fam; Other = $g; Specs = @{ 0 = $null; 1 = $null }; Mix = [string[]]@(); Tracks = @{}; First = @{}
            Concerned = [string[]]@(); Left = [string[]]@(); BitsF = 0.0; BitsG = 0.0; MedBits = 0.0 }
    if ($specs) { $r.Specs[0] = $specs[0]; $r.Specs[1] = $specs[1] }
    if (-not $g -or -not $bits -or $bits.Count -eq 0) { return $r }
    if ($sel -and $null -ne $sel.Ok -and -not $sel.Ok) { return $r }
    $len = Get-TrackLenFamilyBits $fam (Get-TrackLenCurve $rf 0) (Get-TrackLenCurve $rg 0)
    $r.BitsF = [double]$len.F; $r.BitsG = [double]$len.G
    $r.MedBits = [double](Get-TrackLenRefBits @($bits.Values))
    $min = [double]$script:TrackLenMinShare
    $hs = @{}; foreach ($h in @($heads)) { if ($null -ne $h) { $hs[[int]$h] = $true } }
    $share = @{}
    foreach ($k in @($bits.Keys)) {
        $ks = [string]$k; $p = @($ks -split '\.')
        if ($p.Count -ne 2 -or -not $hs.ContainsKey([int]$p[1])) { continue }
        if ($sel -and -not (Test-TSpecKey $sel $ks)) { continue }
        $share[$ks] = Get-TrackLenShareRel ([double]$bits[$k]) $r.MedBits $r.BitsF $r.BitsG
        if (-not $beyond -and [double]$share[$ks] -gt 1) { $share[$ks] = 1.0 }
    }
    $conc = @($share.Keys | Where-Object { [double]$share[$_] -ge $min })
    if ($conc.Count -eq 0) { return $r }
    $cs = Sort-TrackKeys $conc
    $r.Concerned = [string[]]@($cs)
    if ($null -eq (Get-TrackLenCurve $rg 0)) { $r.Why = 'curveG'; return $r }
    if ($null -eq (Get-TrackLenCurve $rf 0)) { $r.Why = 'curveF'; return $r }
    $jobs = if ($slow) { @(foreach ($h in @($hs.Keys | Sort-Object)) { @{ H = [int]$h; Phys = [int]$physMap[[int]$h]; Heads = @([int]$h) } }) }
            else { @(@{ H = 0; Phys = 0; Heads = @($hs.Keys | Sort-Object) }) }
    $tol = [double]$script:TrackLenPairTol
    $left = @{}
    foreach ($j in $jobs) {
        $ph = [int]$j.Phys
        $spec = [string]$r.Specs[$ph]
        $cF = Get-TrackLenCurve $rf $ph; $cG = Get-TrackLenCurve $rg $ph
        if (-not (Test-TrackLenSpec $spec) -or -not $cF -or -not $cG) { continue }
        $byCyl = @{}
        foreach ($k in $conc) { $p = @($k -split '\.'); if (@($j.Heads) -contains [int]$p[1]) { $byCyl[[int]$p[0]] = $true } }
        $new = @{}; $chg = $false
        foreach ($c in @($byCyl.Keys | Sort-Object)) {
            $ks = @(foreach ($h in @($j.Heads)) { if ($share.ContainsKey("$c.$h")) { "$c.$h" } })
            if ($ks.Count -eq 0) { continue }
            $t = [double]$share[$ks[0]]
            if ($ks.Count -ge 2) {
                $tb = [double]$share[$ks[1]]
                # 12.15 : part commune au-dela de 1 seulement pour deux parts au-dela de 1 et proches ; sinon regle de la
                # 12.14, sur les parts bornees a 1
                if ([math]::Abs($t - $tb) -gt $tol -or -not ($t -gt 1) -or -not ($tb -gt 1)) { $t = [math]::Min($t, 1.0); $tb = [math]::Min($tb, 1.0) }
                if ([math]::Abs($t - $tb) -gt $tol -or (($t + $tb) / 2) -lt $min) { foreach ($k in $ks) { if ([double]$share[$k] -ge $min) { $left[$k] = $true } }; continue }
                $t = ($t + $tb) / 2
            }
            $w = [int](Get-SpecValue $spec $c)
            $f = [double](Get-SpecValue ([string]$cF.Spec) $c); $gv = [double](Get-SpecValue ([string]$cG.Spec) $c)
            if ($w -le 0 -or -not ($f -gt 0)) { continue }
            $wr = [double]::NaN
            if ($raw -and $null -ne $raw[$ph]) { $ra = @($raw[$ph]); if ($ra.Count -gt 0) { $wr = [double]$ra[[math]::Min([int]$c, $ra.Count - 1)] } }
            $v = [int](Get-TrackLenValue $w $t $f $gv $hard $kx $rMax $selfMax $baseMax $wr)
            $new[$c] = $v
            if ($v -ne $w) { $chg = $true }
            $ext = [bool]($t -gt 1 -and $v -ne [int](Get-TrackLenValue $w 1.0 $f $gv $hard))
            $cap = [bool]($ext -and ($rMax -gt 0 -or $selfMax -gt 0) -and $v -ne [int](Get-TrackLenValue $w $t $f $gv $hard $kx 0 0 0 $wr))
            foreach ($k in $ks) { $r.Tracks[$k] = @{ T = $t; Cyl = [int]$c; Phys = $ph; Old = $w; New = $v; Ext = $ext; Cap = $cap } }
        }
        if ($new.Count -eq 0) { continue }
        $c0 = [int](@($new.Keys | Sort-Object)[0])
        $r.First[[int]$j.H] = @{ Cyl = $c0; Old = [int](Get-SpecValue $spec $c0); New = [int]$new[$c0] }
        if (-not $chg) { continue }
        # Profil reconstruit par cylindre : jusqu au dernier cylindre de la chaine et un cylindre au moins apres le dernier
        # cylindre adapte (gw garde la derniere valeur au-dela : elle doit etre celle de la chaine recue)
        $n = 84
        foreach ($m in [regex]::Matches($spec, '(\d+)\s*=')) { $n = [math]::Max($n, [int]$m.Groups[1].Value + 1) }
        foreach ($c in @($new.Keys)) { $n = [math]::Max($n, [int]$c + 2) }
        $vals = New-Object int[] $n
        for ($c = 0; $c -lt $n; $c++) { $vals[$c] = [int](Get-SpecValue $spec $c) }
        foreach ($c in @($new.Keys)) { $vals[[int]$c] = [int]$new[$c] }
        $r.Specs[$ph] = Build-CurveProfile $vals
    }
    if ($left.Count -gt 0) { $ls = Sort-TrackKeys @($left.Keys); $r.Left = [string[]]@($ls) }
    if ($r.Tracks.Count -gt 0) { $ms = Sort-TrackKeys @($r.Tracks.Keys); $r.Mix = [string[]]@($ms); $r.On = $true }
    return $r
}

function Get-TrackLenAsymExcess($plan, $xt, $spF, $spG, [double]$kx = 1.0) {
    # Asymetrie attendue du controle d une ecriture pour un lecteur cible (Rep.AsymMix, Get-RepAsymExcess, 170) : exces
    # de precompensation de chaque piste adaptee, calcule avec la valeur reellement ecrite et le besoin du lecteur qui
    # ecrit ramene a la longueur de la piste : exces' = W' - D x (1 + t x (SpG(c) / SpF(c) - 1)). D : courbe de cette
    # disquette pour le lecteur qui ecrit, valeur ecrite avant l adaptation moins son exces ($xt : tete physique ->
    # Get-TargetTransferSpec, champs Values et Excess) ; SpF, SpG : courbes PROPRES du lecteur qui ecrit pour les deux
    # familles. Rend 'c.h' -> exces' en ns, ou $null (aucune asymetrie attendue pour cette piste) : pas de courbe propre
    # de l autre famille, SpF nul au cylindre, valeurs de la tete absentes. Table vide sans piste adaptee.
    # 12.15 : part au-dela de 1 (Get-TrackLenShareRel) : meme regle que Get-TrackLenValue, ramenee a 1 quand SpG n est
    # pas plus grand que SpF au cylindre. 12.15 rc2 (lot C) : au-dela de 1, besoin du lecteur qui ecrit selon la meme loi
    # que Get-TrackLenValue, au gain $kx (Get-TrackLenWrite : TrackLenExtGainSelf, le gain mesure du lecteur qui ecrit
    # pour lui-meme), sans borne (un besoin, pas une valeur ecrite) ; $kx a 1 : calcul de la rc1 ; nul : part 1
    # 12.15 rc3 : D reste pris sur des valeurs arrondies au ns, alors que W' ne l est plus qu une fois (Get-TrackLenValue,
    # $raw) : l asymetrie attendue d une piste de part au-dela de 1 peut s ecarter de quelques ns de la loi exacte ; aucun
    # effet sur la valeur ecrite
    $out = @{}
    if (-not $plan -or -not $plan.On -or -not $xt) { return $out }
    foreach ($k in @($plan.Mix)) {
        $a = $plan.Tracks[[string]$k]
        if (-not $a) { continue }
        $out[[string]$k] = $null
        $p = [int]$a.Phys; $c = [int]$a.Cyl
        $t = $xt[$p]
        if (-not $t) { continue }
        $vals = @($t['Values']); $exc = @($t['Excess'])
        if ($vals.Count -eq 0 -or $exc.Count -eq 0 -or $null -eq $vals[0] -or $null -eq $exc[0]) { continue }
        $d = [double]$vals[[math]::Min($c, $vals.Count - 1)] - [double]$exc[[math]::Min($c, $exc.Count - 1)]
        $cF = Get-TrackLenCurve $spF $p; $cG = Get-TrackLenCurve $spG $p
        if (-not $cF -or -not $cG) { continue }
        $f = [double](Get-SpecValue ([string]$cF.Spec) $c); $gv = [double](Get-SpecValue ([string]$cG.Spec) $c)
        if (-not ($f -gt 0)) { continue }
        $ta = [double]$a.T
        if ($ta -gt 1 -and -not ($gv -gt $f)) { $ta = 1.0 }
        if ($ta -gt 1 -and -not ($kx -gt 0)) { $ta = 1.0 }
        if ($ta -gt 1 -and $kx -ne 1) { $ta = 1.0 + $kx * ($ta - 1.0) }
        $need = [math]::Max(0.0, $d * (1.0 + $ta * ($gv / $f - 1.0)))
        $out[[string]$k] = [double]$a.New - $need
    }
    return $out
}

function Get-TrackLenLogText($plan, [bool]$slow, [string]$src, [string]$tgt) {
    # Ligne de journal de l adaptation d une ecriture (une par ecriture, avant sa premiere passe) ; '' quand il n y a rien
    # a dire (aucune piste d une autre longueur). $src : lecteur qui ecrit ; $tgt : lecteur cible ('' : meme lecteur).
    # Pistes adaptees : leur nombre, leurs cles, la valeur avant et apres au premier cylindre concerne de chaque tete.
    # Rien d adapte : la raison (courbe de rapport de l une des deux familles absente). Ecriture rapide : pistes laissees
    # quand les deux tetes d un cylindre n ont pas la meme longueur. 12.15 : pistes dont la loi est prolongee au-dela de
    # la famille long track (Ext, Get-TrackLenPlan) : variante de la phrase qui les nomme ; sans elles, phrase de la 12.14.
    # 12.15 rc2 (lot C, C1 et C2) : variante qui dit la progression mesuree pour le regime de l ecriture (lecteur cible
    # ou lecteur qui ecrit pour lui-meme) ; pistes ramenees au maximum de ce regime (Cap) nommees a la suite. Finale : pour
    # un lecteur cible, ce maximum vient des essais ; pour le lecteur qui ecrit pour lui-meme, TrackLenExtSelfMaxNs est une
    # borne de prudence qu aucun essai n a atteinte (040) : une phrase pour chaque cas
    # 12.15 rc2 (C4c) : valeur de chaque piste adaptee dans une ligne a part (Get-TrackLenValuesText)
    if (-not $plan -or @($plan.Concerned).Count -eq 0) { return '' }
    $fF = Get-CalibFamilyName ([string]$plan.Fam); $fG = Get-CalibFamilyName ([string]$plan.Other)
    $nC = @($plan.Concerned).Count
    if ([string]$plan.Why -eq 'curveF' -or [string]$plan.Why -eq 'curveG') {
        $mf = if ([string]$plan.Why -eq 'curveF') { $fF } else { $fG }
        $wy = if ($tgt) { (T 'aucune courbe croisée {0} → {1} pour la famille {2}') -f $src, $tgt, $mf } else { (T 'aucune courbe du lecteur {0} pour la famille {1}') -f $src, $mf }
        return ((T "Précompensation non adaptée à la longueur de {0} piste(s) d'une autre longueur que les autres pistes de l'image ({1}) : {2} ; ces pistes gardent la précompensation de la famille de l'image ({3}).") -f "$nC", (Format-TrackList @($plan.Concerned)), $wy, $fF)
    }
    $lf = ''
    if (@($plan.Left).Count -gt 0) {
        $lf = (T "{0} piste(s) d'une autre longueur gardent la précompensation de la famille de l'image, les deux têtes de leur cylindre n'ayant pas la même longueur (une écriture rapide n'a qu'une valeur par cylindre, l'écriture lente en a une par tête) : {1}.") -f "$(@($plan.Left).Count)", (Format-TrackList @($plan.Left))
    }
    if (-not $plan.On) { if ($lf) { return ((T 'Précompensation selon la longueur des pistes : {0}') -f $lf) }; return '' }
    $fs = @(foreach ($h in @($plan.First.Keys | Sort-Object)) {
        $o = $plan.First[$h]
        if ($slow) { (T 'tête {0} : cylindre {1}, {2} → {3} ns') -f "$h", "$($o.Cyl)", "$($o.Old)", "$($o.New)" }
        else { (T 'cylindre {0} : {1} → {2} ns') -f "$($o.Cyl)", "$($o.Old)", "$($o.New)" }
    })
    $ext = @(foreach ($k in @($plan.Mix)) { $a = $plan.Tracks[[string]$k]; if ($a -and $a.Ext) { [string]$k } })
    if ($ext.Count -gt 0) {
        # 12.15 rc2 (etape 7, reste de l etape 5) : gain du regime de cette ecriture (comme Get-TrackLenWrite : lecteur cible
        # TrackLenExtGain, lecteur qui ecrit pour lui-meme TrackLenExtGainSelf) a 1 ou moins (position de repli) : pente de
        # la rc1, la phrase ne dit pas « plus forte »
        $gx = if ($tgt) { [double]$script:TrackLenExtGain } else { [double]$script:TrackLenExtGainSelf }
        if ($gx -gt 1) { $extFmt = (T "Précompensation adaptée à la longueur de {0} piste(s) : {1}. Ces pistes n'ont pas la longueur des autres pistes de l'image ({2}) et reçoivent la précompensation de leur longueur, entre celle de la famille {2} et celle de la famille {3}, ou au-delà pour {5} piste(s) qui dépassent la longueur des autres pistes de plus que l'écart de longueur entre les deux familles ({6}) : progression plus forte, mesurée sur le matériel pour ce type d'écriture, jusqu'à la plus grande longueur essayée ; {4}.") }
        else { $extFmt = (T "Précompensation adaptée à la longueur de {0} piste(s) : {1}. Ces pistes n'ont pas la longueur des autres pistes de l'image ({2}) et reçoivent la précompensation de leur longueur, entre celle de la famille {2} et celle de la famille {3}, ou au-delà pour {5} piste(s) qui dépassent la longueur des autres pistes de plus que l'écart de longueur entre les deux familles ({6}) : même progression qu'entre les deux familles, jusqu'à la plus grande longueur essayée ; {4}.") }
        $line = $extFmt -f "$(@($plan.Mix).Count)", (Format-TrackList @($plan.Mix)), $fF, $fG, ($fs -join (T ' ; ')), "$($ext.Count)", (Format-TrackList $ext)
        $cap = @(foreach ($k in $ext) { if ($plan.Tracks[[string]$k].Cap) { [string]$k } })
        if ($cap.Count -gt 0 -and $tgt) { $line += ' ' + ((T '{0} piste(s) limitée(s) à la plus forte précompensation retenue par les essais pour ce cas : {1}.') -f "$($cap.Count)", (Format-TrackList $cap)) }
        elseif ($cap.Count -gt 0) { $line += ' ' + ((T '{0} piste(s) limitée(s) à {2} ns, borne de prudence non essayée pour ce cas : {1}.') -f "$($cap.Count)", (Format-TrackList $cap), "$($script:TrackLenExtSelfMaxNs)") }
    } else {
        $line = (T "Précompensation adaptée à la longueur de {0} piste(s) : {1}. Ces pistes n'ont pas la longueur des autres pistes de l'image ({2}) et reçoivent la précompensation de leur longueur, entre celle de la famille {2} et celle de la famille {3} ; {4}.") -f "$(@($plan.Mix).Count)", (Format-TrackList @($plan.Mix)), $fF, $fG, ($fs -join (T ' ; '))
    }
    if ($lf) { $line += ' ' + $lf }
    return $line
}

function Get-TrackLenValuesText($plan) {
    # 12.15 rc2 (C4c) : ligne de journal qui suit celle de l adaptation (Get-TrackLenLogText) : precompensation avant et
    # apres l adaptation de chaque piste adaptee (Mix, dans l ordre ; Tracks : Old, New, au cylindre de la piste), 8
    # pistes au plus, puis le nombre des autres. Avant, seule la valeur au premier cylindre de chaque tete etait dite :
    # celle d une piste longue ne se lisait que dans la commande gw. '' sans adaptation (plan inactif, aucune piste)
    if (-not $plan -or -not $plan.On -or -not $plan.Tracks) { return '' }
    $vs = @(); $nv = 0
    foreach ($k in @($plan.Mix)) {
        $a = $plan.Tracks[[string]$k]
        if (-not $a) { continue }
        $nv++
        if ($nv -le 8) { $vs += (T 'piste {0} : {1} → {2} ns') -f "$k", "$($a.Old)", "$($a.New)" }
    }
    if ($vs.Count -eq 0) { return '' }
    if ($nv -gt 8) { $vs += (T 'et {0} autre(s) piste(s)') -f "$($nv - 8)" }
    return ((T 'Précompensation écrite par piste adaptée : {0}.') -f ($vs -join (T ' ; ')))
}

function Get-TrackLenBeyond([string]$img, [string]$fmt, [bool]$slow, $tw) {
    # 12.15 rc3 : pistes tres longues d une image IPF, 'c.h' -> $true : part au-dela de 1, celle ou Get-TrackLenWrite prolonge
    # la loi (memes longueur de reference, familles et courbes : Get-TrackLenRefBits, Get-TrackLenShareRel). Lue par
    # l effacement renforce des pistes difficiles (Get-HardEraseKeys, 150). $tw : Get-TargetWriteInfo. La longueur est un
    # fait de l image : ni le reglage trackLenFix ni le profil --precomp n y changent rien. Table vide : autre image,
    # famille sans autre famille, image a longues pistes (part bornee a 1), aucune piste de ce genre
    $out = @{}
    $bits = Get-IpfTrackBits $img
    if (-not $bits -or $bits.Count -eq 0) { return $out }
    $tgt = if ($tw -and $tw.Applies) { [string]$tw.Tgt } else { '' }
    $fam = if ($tgt) { [string]$tw.Fam } else { [string](Get-WriteImageFamily $img $fmt) }
    $g = Get-TrackLenOther $fam
    if (-not $g) { return $out }
    if ($tgt) { $rf = @($tw.Curves); $rg = @(Get-TargetCurves $g $slow ([string]$tw.Src) $tgt) }
    else { $rf = Get-FamilyCurves $fam $slow; $rg = Get-FamilyCurves $g $slow }
    $len = Get-TrackLenFamilyBits $fam (Get-TrackLenCurve $rf 0) (Get-TrackLenCurve $rg 0)
    $ref = [double](Get-TrackLenRefBits @($bits.Values))
    foreach ($k in @($bits.Keys)) { if ((Get-TrackLenShareRel ([double]$bits[$k]) $ref ([double]$len.F) ([double]$len.G)) -gt 1) { $out[[string]$k] = $true } }
    return $out
}

function Get-TrackLenMeasureSkip([string]$img, [string]$fam, $curvesF, $curvesG) {
    # Mesure de la disquette sur l image (Test-ContentMeasurable, 276) : pistes de l image IPF dont la longueur donne une
    # part t >= TrackLenMinShare depuis la longueur de reference des pistes de l image (meme regle que Get-TrackLenPlan :
    # Get-TrackLenRefBits, Get-TrackLenShareRel), qui ne repondent pas comme le gros des pistes mesurees : 'c.h' -> $true,
    # a ecarter avant l ecriture des passes. Table vide : reglage trackLenFix decoche, autre image, famille sans autre
    # famille, aucune piste a part. Echelle de la part : longueurs des courbes $curvesF, $curvesG recues, celles de la
    # mesure (courbes du lecteur qui ecrit les passes, 276) ; une ecriture pour un lecteur cible prend celles des courbes
    # croisees (Get-TrackLenWrite) : une piste a la limite du seuil peut etre ecartee ici sans etre adaptee a cette
    # ecriture (ou l inverse), ce qui ne change que les pistes mesurees, rien de ce qui est ecrit
    $out = @{}
    if (-not [bool](Get-Setting 'trackLenFix')) { return $out }
    if (-not (Get-TrackLenOther $fam)) { return $out }
    $bits = Get-IpfTrackBits $img
    if (-not $bits -or $bits.Count -eq 0) { return $out }
    $len = Get-TrackLenFamilyBits $fam (Get-TrackLenCurve $curvesF 0) (Get-TrackLenCurve $curvesG 0)
    $min = [double]$script:TrackLenMinShare
    $med = [double](Get-TrackLenRefBits @($bits.Values))
    foreach ($k in @($bits.Keys)) { if ((Get-TrackLenShareRel ([double]$bits[$k]) $med ([double]$len.F) ([double]$len.G)) -ge $min) { $out[[string]$k] = $true } }
    return $out
}

function Get-TrackLenWrite([string]$img, [string]$fmt, [bool]$slow, [string]$userTs, $heads, $pc0, $pc1, $tw, [string]$tgtDrive, $wf, $xp, $ie, $base = $null) {
    # Adaptation de l ecriture lancee par Start-ImageWrite (140), appliquee en dernier aux profils --precomp des tetes
    # physiques ($pc0, $pc1 ; ecriture rapide : $pc0 seul). $null hors champ, sans rien dire : reglage trackLenFix decoche,
    # profil autre qu Auto, ecriture sans --precomp (case decochee, flux ecrit tel quel, codage non MFM), image autre
    # qu un IPF lisible, haute densite, famille autre que standard ou long track, champ Pistes illisible. Sinon
    # @{ P0 ; P1 (profils a transmettre) ; Line (ligne de journal, '' sans rien a dire) ; Mix (cles adaptees) ; Plan ;
    # Asym ('c.h' -> exces de l asymetrie attendue, Get-TrackLenAsymExcess ; $null hors ecriture pour un lecteur cible
    # avec le facteur par cylindre) }. Courbes de rapport : croisees « source>cible » des deux familles pour un lecteur
    # cible (Get-TargetCurves, memes regles que la courbe ecrite), sinon celles du lecteur du bandeau (Get-FamilyCurves)
    # 12.15 rc2 (lot C, C2 puis C1 ; la rc1 ne prolongeait la loi que pour un lecteur cible avec le facteur par cylindre)
    # : loi prolongee au-dela de la part 1 (Get-TrackLenPlan, $beyond) dans toute ecriture, avec le gain et la borne
    # mesures pour son regime (040) : lecteur cible ($tgtDrive, avec ou sans le facteur par cylindre $xp) :
    # TrackLenExtGain, valeur au plus TrackLenExtMaxRatio x V1 et au plus max(V1, TrackLenExtTargetMaxNs) (cloture de
    # l etape 5) ; lecteur qui ecrit pour lui-meme : TrackLenExtGainSelf, valeur au plus max(V1, TrackLenExtSelfMaxNs),
    # loi prolongee seulement quand V1 ne depasse pas TrackLenExtSelfBaseMaxNs (cloture de l etape 5 : sinon valeur de la
    # rc1). L asymetrie attendue ne vaut toujours qu avec $tgtDrive et $xp, au
    # besoin du lecteur qui ecrit calcule au gain TrackLenExtGainSelf (Get-TrackLenAsymExcess). Reglage trackLenFix
    # decoche : rien, comme en rc1
    # 12.15 rc3 (P3) : la loi prolongee part des valeurs avant leurs arrondis : lecteur cible, champ Raw de la courbe
    # ecrite ($xp.T, Get-TargetTransferSpec, 140) ; lecteur qui ecrit pour lui-meme, profils $base (tete physique -> profil
    # avant le facteur de la disquette) x facteur (Get-ScaledSpecValues, 274). Sans eux (facteur non applique, courbe
    # croisee telle quelle) : valeurs entieres de $pc0 et $pc1, aucun arrondi ne les precede
    if (-not [bool](Get-Setting 'trackLenFix')) { return $null }
    if ([int]$cmbWProfile.SelectedIndex -ne 0) { return $null }
    if (-not $pc0 -and -not $pc1) { return $null }
    if ($ie -and $ie.NonMfm) { return $null }
    if (-not $img -or [System.IO.Path]::GetExtension($img).ToLower() -ne '.ipf') { return $null }
    if (Get-HighDensityReason $img $fmt) { return $null }
    $fam = if ($tgtDrive) { [string]$tw.Fam } else { [string](Get-WriteImageFamily $img $fmt) }
    $g = Get-TrackLenOther $fam
    if (-not $g) { return $null }
    $bits = Get-IpfTrackBits $img
    if (-not $bits -or $bits.Count -eq 0) { return $null }
    $sel = Get-TSpecSelection $userTs
    if (-not $sel.Ok) { return $null }
    $src = if ($tw -and $tw.Src) { [string]$tw.Src } else { [string]$cmbDrive.Text }
    # Get-FamilyCurves : tableau protege par la virgule (pas de @() autour) ; Get-TargetCurves : courbes une a une
    if ($tgtDrive) { $rf = @($tw.Curves); $rg = @(Get-TargetCurves $g $slow $src $tgtDrive) }
    else { $rf = Get-FamilyCurves $fam $slow; $rg = Get-FamilyCurves $g $slow }
    $hard = 0; if ($wf -and $null -ne $wf.Hard) { $hard = [int]$wf.Hard }
    if ($hard -le 0) { $hard = [int]$script:CalHardNs }
    $map = Get-WriteHeadSpecs $userTs 0 1
    $kx = [double]$script:TrackLenExtGainSelf; $rMax = 0.0; $selfMax = [double]$script:TrackLenExtSelfMaxNs; $baseMax = [double]$script:TrackLenExtSelfBaseMaxNs
    if ($tgtDrive) { $kx = [double]$script:TrackLenExtGain; $rMax = [double]$script:TrackLenExtMaxRatio; $selfMax = [double]$script:TrackLenExtTargetMaxNs; $baseMax = 0.0 }
    $raw = @{}
    if ($tgtDrive) { if ($xp -and $xp.T) { foreach ($h in 0, 1) { if ($xp.T[$h]) { $raw[$h] = $xp.T[$h]['Raw'] } } } }
    elseif ($base -and $wf -and $wf.Apply) {
        if ($slow) { $raw[0] = Get-ScaledSpecValues ([string]$base[0]) ([double]$wf.F0) ([int]$wf.Hard); $raw[1] = Get-ScaledSpecValues ([string]$base[1]) ([double]$wf.F1) ([int]$wf.Hard) }
        else { $raw[0] = Get-ScaledSpecValues ([string]$base[0]) ([double]$wf.FMean) ([int]$wf.Hard) }
    }
    $plan = Get-TrackLenPlan $bits $fam $slow @{ 0 = $pc0; 1 = $pc1 } $map $heads $sel $rf $rg $hard $true $kx $rMax $selfMax $baseMax $raw
    $asym = $null
    if ($plan.On -and $tgtDrive -and $xp) {
        $spG = Get-DriveFamilyCurves $src $g $slow
        $asym = Get-TrackLenAsymExcess $plan $xp.T @($tw.Own) $spG ([double]$script:TrackLenExtGainSelf)
    }
    return @{ P0 = $plan.Specs[0]; P1 = $(if ($slow) { $plan.Specs[1] } else { $pc1 }); Line = (Get-TrackLenLogText $plan $slow $src $tgtDrive); Values = (Get-TrackLenValuesText $plan); Mix = $plan.Mix; Plan = $plan; Asym = $asym }
}
