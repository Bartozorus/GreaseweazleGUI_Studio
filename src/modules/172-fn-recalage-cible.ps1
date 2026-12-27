# --- 12.11 rc8 (R17) : recalage de la courbe croisee par une relecture du lecteur cible ---------------------------------
# Les ecritures pour un lecteur cible (regle rc6 : courbe ecrite = min(k x X, X + (k - 1) x Sp), X courbe croisee, Sp courbe
# propre du lecteur qui ecrit, k facteur de la disquette ; correction par zones rc7) sont relues par le lecteur cible avec
# une asymetrie signee legerement positive : quelques ns de trop, que le lecteur qui ecrit ne peut pas voir. Le recalage est
# un decalage constant par tete, en ns, ajoute a la courbe ecrite apres la regle (Get-TargetTransferSpec, 140), appris sur
# la relecture par le lecteur cible d une disquette ecrite pour lui (mesure de l onglet Qualite : Invoke-AlignAnalysis,
# 190). Il est range a cote de la courbe croisee, qu il ne modifie jamais, et lie a la date de la courbe croisee employee
# (XDate) et au calcul de calibration (Calc) : une nouvelle calibration croisee, ou un autre calcul, le rend sans effet et
# la relecture suivante repart de zero. Magasins (etat : 560 ; configuration : blocs write.targetRecal et
# write.lastTargetWrite, 120) : $script:TargetRecal, « source>cible|famille_hN » (N : tete physique du lecteur qui ecrit,
# celle de la courbe croisee) -> @{ Ns ; N ; Items ; XDate ; XKey ; Calc ; At } ; $script:LastTargetWrites, « source>cible » ->
# memoire de la derniere ecriture pour ce lecteur cible (New-TargetWriteMemory). Constantes : 040 (TargetRecal*).
# Validation (hors depot, quatre ecritures bien reglees, une paire de lecteurs, double densite standard) : decalage constant
# en ns, plafond 8 ns ; jamais appris ni applique quand le facteur k de l ecriture n a pas ete mesure. 12.11, decision de
# l utilisateur pour la version finale : part de l ecart moyen retenue f = n / (n + p), p = 1/3 (TargetRecalFirstShare,
# 040 : les trois quarts des la premiere ecriture relue ; rc8 : f = n / (n + 1)) ; seule une ecriture dont le facteur k a
# ete mesure sur la disquette elle-meme (origine 'mesure') apprend le recalage a sa relecture (Test-TargetRecalKLearn a
# l ecriture, Get-TargetWriteKLearnWhy a la relecture) ; un facteur repris des mesures du lecteur pour la marque
# ('lecteur') applique le recalage sans l apprendre (Test-TargetRecalKMeasured), sa relecture n est pas proposee et le
# journal dit pourquoi. Les ecritures deja relues du magasin (Items) ne portent pas l origine de leur k : elles restent.

# 12.12 (rc5, relectures du 22 au 28/11/2026, decision de l utilisateur) : regle unique de la courbe ecrite (moyenne de la
# part en rapport et de la part en ns, Get-TargetTransferSpec) et un seul recalage par tete. Les rc1 a rc4 tenaient un
# recalage par regime d ecriture (entree « + » pour un facteur de la disquette au-dessus de 1) : les estimations de
# signes opposes selon le regime venaient de la regle elle-meme, qui suivait le facteur trop fort sous 1 et trop peu
# au-dessus. Un recalage ne vaut que sous la regle ou il a ete appris ($script:TargetRule, 040) : blocs
# write.targetRecal2 et write.lastTargetWrite2 ; un bloc write.targetRecal anterieur est converti au chargement
# (Import-TargetRecal -Legacy, Get-TargetRuleShift) et garde tel quel pour une version anterieure (120) ; une memoire
# d ecriture anterieure (write.lastTargetWrite) n apprend plus (OldRule, Get-TargetWriteKLearnWhy)

# 12.15 rc2 (lot C5, restes du recalage) : (C5.1) pistes des zones corrigees comptees dans l estimation, leur correction
# retiree (ZoneDz par tete de la memoire, Get-TargetWriteZoneDz ; signe tire du code, Get-TargetRecalReadback) ; (C5.2)
# relectures d avant une date oubliees sans etre supprimees ($script:TargetRecalSince, « source>cible » -> date,
# Set-TargetRecalSince ; bloc write.targetRecalSince) ; (C5.7) recalage d une ecriture calcule sur les relectures des
# disquettes de sa marque quand au moins deux le sont (Brand des ecritures relues, Select-TargetRecalItems ; etape 12t :
# cette valeur part de celle de toutes les disquettes, Get-TargetRecalApplied) ; (C5.4 avec
# D8-l) jusqu a TargetWriteMemMax memoires par couple (la plus recente dans $script:LastTargetWrites, les autres dans son
# champ Older), chacune avec l empreinte d une piste de la relecture de controle (Fp, FpTn, FpCell : [ScpStats]::Fingerprint
# de 030, Update-TargetWriteFp) ; a la mesure par le lecteur cible, memoire de la disquette reconnue (regle des trois quarts
# des blocs de la serie de l onglet Qualite, Test-AlignSameDisk, 190), sinon la plus recente comme avant, refusee si son
# empreinte n est pas retrouvee (Get-TargetWriteMemoryFor). Champs nouveaux de la configuration ecrits seulement quand ils
# portent une valeur, dans les blocs existants : une 12.14 relit le fichier sans erreur et ne les voit pas

function Get-TargetRuleShift([string]$src, [string]$tgt, [string]$fam, [int]$h, [string]$xKey, [string]$xDate, [double]$k) {
    # Ecart median, en ns, entre la regle unique de la courbe ecrite pour le lecteur cible et la regle precedente (k <= 1 :
    # k x X ; k > 1 : min(k x X, X + (k - 1) x Sp)), pour une disquette de facteur k : ce qu une estimation apprise sous la
    # regle precedente doit perdre pour valoir sous la regle unique (meme besoin du lecteur cible : regle precedente +
    # estimation = regle unique + estimation convertie). Courbes du magasin : croisee de la cle $xKey (a defaut par tete
    # puis commune) a la date $xDate, propre du lecteur qui ecrit sous la meme cle, a defaut celle de la tete puis la
    # commune (courbe croisee commune avec des courbes propres par tete seulement, en ecriture lente) ; cylindres 0 a 79
    # ou la courbe croisee n est pas nulle. $null sans ces courbes ou pour un facteur illisible : rien a convertir
    if ([double]::IsNaN($k) -or [double]::IsInfinity($k) -or -not ($k -gt 0)) { return $null }
    $x = $null; $ck = ''
    $cks = if ($xKey) { @($xKey) } else { @("$($fam)_h$h", $fam) }
    foreach ($q in $cks) { $cv = Get-DriveCurve "$src>$tgt" $q; if ($cv -and [string]$cv.Date -ceq $xDate -and [string]$cv.Spec) { $x = $cv; $ck = [string]$q; break } }
    if (-not $x) { return $null }
    $own = $null
    foreach ($q in @($ck, "$($fam)_h$h", $fam)) { $ov = Get-DriveCurve $src $q; if ($ov -and [string]$ov.Spec) { $own = $ov; break } }
    if (-not $own) { return $null }
    $d = New-Object System.Collections.Generic.List[double]
    for ($c = 0; $c -lt 80; $c++) {
        $xv = [double](Get-SpecValue ([string]$x.Spec) $c); $sp = [double](Get-SpecValue ([string]$own.Spec) $c)
        if (-not ($xv -gt 0)) { continue }
        $ratio = $k * $xv; $ns = $xv + ($k - 1) * $sp
        if ($k -gt 1) { $old = [math]::Min($ratio, $ns); $alt = $old } else { $old = $ratio; $alt = [math]::Max($ratio, $ns) }
        $d.Add((($ratio + $alt) / 2) - $old)
    }
    if ($d.Count -eq 0) { return $null }
    return [double](Get-Median $d.ToArray())
}

function Get-TargetRecalK($wf, [int]$h, [bool]$slow) {
    # Facteur de la disquette d une tete physique d une ecriture (Get-WriteFactorPlan, 140) : K de la tete en ecriture
    # lente, facteur moyen des deux tetes (FMean) en ecriture rapide ; 1 sans lui (plan partiel)
    $kv = 1.0
    if ($slow) { if ($wf -and $wf.K -and $null -ne $wf.K[$h]) { $kv = [double]$wf.K[$h] } } elseif ($wf -and $null -ne $wf.FMean) { $kv = [double]$wf.FMean }
    return $kv
}

function Get-TargetRecalKey([string]$src, [string]$tgt, [string]$fam, [int]$h) {
    # Cle du magasin $script:TargetRecal : « source>cible|famille_hN » (N : tete physique du lecteur qui ecrit)
    return "$src>$tgt|$($fam)_h$h"
}

function Get-TargetRecalEntry([string]$src, [string]$tgt, [string]$fam, [int]$h) {
    # Entree brute du magasin, sans condition ; $null sans elle
    if ($null -eq $script:TargetRecal) { return $null }
    return $script:TargetRecal[(Get-TargetRecalKey $src $tgt $fam $h)]
}

function Get-TargetRecalItemK([string]$drive, [string]$fam, [int]$h, [string]$writeId) {
    # Facteur k d une ecriture relue par une 12.11 (Items sans K), retrouve dans les mesures sur l image gardees
    # ($script:ContentMeasures) : mesure du lecteur qui a ecrit, de cette famille et de cette tete, terminee dans les
    # TargetRecalItemKMin minutes qui precedent le lancement de l ecriture (identifiant « W » + date du lancement, que la
    # mesure precede de moins d une minute) ; la plus proche. $null sans mesure correspondante ou identifiant illisible
    $wd = [datetime]::MinValue
    if (-not $writeId -or -not [datetime]::TryParseExact($writeId.TrimStart('W'), 'yyyyMMddHHmmss', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$wd)) { return $null }
    $best = $null; $lim = [double]$script:TargetRecalItemKMin; $ba = [double]::MaxValue
    foreach ($r in @($script:ContentMeasures)) {
        if ($null -eq $r -or [string]$r.Drive -cne $drive -or [string]$r.Family -ne $fam -or $null -eq $r.Head -or [int]$r.Head -ne $h) { continue }
        $k = [double]$r.K
        if ([double]::IsNaN($k) -or [double]::IsInfinity($k)) { continue }
        $d = Get-CurveDate $r
        if ($d -eq [datetime]::MinValue) { continue }
        # Date de la mesure a la minute : le lancement de l ecriture peut tomber jusqu a 59 s « avant » elle
        $dm = ($wd - $d).TotalMinutes; $ad = [math]::Abs($dm)
        if ($dm -gt -1 -and $dm -lt $lim -and $ad -lt $ba) { $best = $k; $ba = $ad }
    }
    return $best
}

function Test-TargetRecalValid($e, [string]$xDate) {
    # Entree applicable a une ecriture faite avec une courbe croisee de date $xDate : meme date que la courbe qui a servi a
    # l apprendre, calcul de calibration courant, au moins une ecriture relue
    return ($null -ne $e -and [string]$e.XDate -ceq $xDate -and [string]$e.Calc -ceq [string]$script:CalibCalc -and @($e.Items | Where-Object { $_ }).Count -gt 0)
}

function Get-TargetRecalNs($items, [string]$since = '') {
    # Recalage d une tete : borne(somme des estimations / (n + p), +/- TargetRecalCapNs), une decimale ; n : ecritures relues
    # (TargetRecalMaxItems au plus) ; p = (1 - F) / F, F = TargetRecalFirstShare (040). Revient a f = n / (n + p) de la
    # moyenne des estimations ; F = 0,75 (12.11, decision de l utilisateur pour la version finale ; rc8 : p = 1) : 0,75 apres
    # une relecture, puis 6/7, 0,9, 12/13 et 15/16 ; moyenne retrecie vers 0, sans integrateur, donc sans oscillation.
    # Calcule sous la forme egale somme x F / (n x F + 1 - F), exacte pour F = 0,75 (n x 0,75 + 0,25 sans erreur
    # d arrondi : une moitie exacte comme -3,75 reste exacte pour l arrondi au pair de [math]::Round, -3,8). F hors de
    # ]0 ; 1] : 0 (aucun recalage). Aucune ecriture : 0. Seul calcul du recalage de toutes les disquettes : cumul apres une
    # relecture (Get-TargetRecalUpdate) et chargement de la configuration (Import-TargetRecal : une entree enregistree par une
    # version anterieure suit la regle courante). Valeur d une marque : Get-TargetRecalApplied, meme expression plus un terme
    # d ecart (etape 12t) : changer l une demande de changer l autre
    # 12.15 rc2 (C5.2) : $since, relectures d avant cette date non comptees (Select-TargetRecalItems) ; '' : toutes
    $it = @((Select-TargetRecalItems $items $since).Items)
    if ($it.Count -eq 0) { return 0.0 }
    $f = [double]$script:TargetRecalFirstShare
    if (-not ($f -gt 0 -and $f -le 1)) { return 0.0 }
    $s = 0.0
    foreach ($x in $it) { $s += [double]$x.Est }
    $cap = [double]$script:TargetRecalCapNs
    return [double][math]::Round([math]::Max(-$cap, [math]::Min($cap, $s * $f / ($it.Count * $f + (1 - $f)))), 1)
}

function ConvertTo-RecalDate([string]$s) {
    # Date d une memoire ou d un recalage (yyyy-MM-dd HH:mm:ss, culture invariante) ; MinValue si elle est vide ou
    # illisible (meme forme que les fiches des lecteurs, sans dependre du module 112)
    $d = [datetime]::MinValue
    if ($s -and [datetime]::TryParseExact($s, 'yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$d)) { return $d }
    return [datetime]::MinValue
}

function Get-TargetRecalSince([string]$key) {
    # 12.15 rc2 (C5.2) : date (yyyy-MM-dd HH:mm:ss) a partir de laquelle les relectures du couple de la cle comptent
    # (« source>cible », ou cle du magasin « source>cible|famille_hN ») ; '' : toutes (comme avant la 12.15)
    if ($null -eq $script:TargetRecalSince -or -not $key) { return '' }
    $pk = @(([string]$key) -split '\|')[0]
    if ($script:TargetRecalSince.ContainsKey($pk)) { return [string]$script:TargetRecalSince[$pk] }
    return ''
}

function Select-TargetRecalItems($items, [string]$since = '', [string]$brand = '') {
    # 12.15 rc2 : ecritures relues d une entree du magasin qui comptent : (C5.2) relues a partir de $since (date
    # yyyy-MM-dd HH:mm:ss ; '' ou illisible : toutes ; une relecture sans date est d avant), puis (C5.7) celles des
    # disquettes de la marque $brand quand au moins deux le sont (marque comparee sans les espaces du bord, casse ignoree ;
    # '' ou moins de deux : toutes). Rend @{ Items (tableau) ; Old (relectures d avant $since) ; Brand (marque retenue,
    # '' sans tri par marque) }
    $all = @($items | Where-Object { $_ })
    $sd = ConvertTo-RecalDate $since
    $live = @(); $old = 0
    foreach ($x in $all) {
        if ($sd -ne [datetime]::MinValue -and (ConvertTo-RecalDate ([string]$x.Read)) -lt $sd) { $old++ } else { $live += , $x }
    }
    $b = ([string]$brand).Trim(); $used = ''
    if ($b) {
        $bm = @(foreach ($x in $live) { if (([string]$x.Brand).Trim() -eq $b) { $x } })
        if ($bm.Count -ge 2) { $live = $bm; $used = $b }
    }
    return @{ Items = $live; Old = $old; Brand = $used }
}

function Get-TargetRecalApplied($e, [string]$since, [string]$brand) {
    # Recalage qu une ecriture sur une disquette de la marque $brand recoit de l entree $e du magasin : relectures qui comptent
    # (Items : C5.2, apres la date d oubli $since), celles de cette marque quand au moins deux le sont (BrandItems, C5.7 ;
    # vide sans tri par marque) et leur valeur Ns. Sans relecture oubliee ni tri par marque : valeur du magasin. Seul calcul,
    # pour l ecriture (Get-TargetRecalPlan), l offre apres une relecture (Get-TargetRecalUpdate) et la page « Lecteurs »
    # (Get-TargetRecalBrandsText). Rend @{ Items ; BrandItems ; Old ; Brand ; Ns }
    # 12.15 (etape 12t) : la valeur d une marque part de celle de toutes les disquettes et s en ecarte avec la meme part de
    # prudence f(n) = n x F / (n x F + 1 - F) (Get-TargetRecalNs) : f(n) x (m + f(nb) x (mb - m)), n et m : nombre et moyenne
    # de toutes, nb et mb : de la marque. Calculee seule, la marque repartait de zero : moins de recalage que toutes les
    # disquettes, meme a moyennes egales. Forme : expression de Get-TargetRecalNs + ecart n x sb - nb x s (sommes), arrondi a
    # 1e-6 pour etre nul a moyennes egales (estimations a deux decimales)
    $r = Select-TargetRecalItems $e.Items $since $brand
    $r.BrandItems = @()
    if (-not $r.Brand) {
        $r.Ns = $(if ([int]$r.Old -eq 0) { [double]$e.Ns } else { [double](Get-TargetRecalNs $r.Items) })
        return $r
    }
    $r.BrandItems = @($r.Items); $r.Items = @((Select-TargetRecalItems $e.Items $since).Items); $r.Ns = 0.0
    $f = [double]$script:TargetRecalFirstShare
    if (-not ($f -gt 0 -and $f -le 1)) { return $r }
    $n = $r.Items.Count; $nb = $r.BrandItems.Count; $s = 0.0; $sb = 0.0
    foreach ($x in $r.Items) { $s += [double]$x.Est }
    foreach ($x in $r.BrandItems) { $sb += [double]$x.Est }
    $v = $s * $f / ($n * $f + (1 - $f))
    $v += [math]::Round($n * $sb - $nb * $s, 6) * ($f / ($n * $f + (1 - $f))) * ($f / ($nb * $f + (1 - $f)))
    $cap = [double]$script:TargetRecalCapNs
    $r.Ns = [double][math]::Round([math]::Max(-$cap, [math]::Min($cap, $v)), 1)
    return $r
}

function Set-TargetRecalSince([string]$src, [string]$tgt, $now) {
    # 12.15 rc2 (C5.2) : geste « Oublier les relectures passees » (Undo-TargetRecalGesture, 112) : relectures du couple
    # source>cible d avant $now non comptees, toutes familles ; gardees dans le magasin (historique). Recalage de chaque
    # entree du couple recalcule sans elles (0 tant qu aucune nouvelle relecture). Rend la date posee
    if ($null -eq $script:TargetRecalSince) { $script:TargetRecalSince = @{} }
    $st = ([datetime]$now).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)
    $script:TargetRecalSince["$src>$tgt"] = $st
    if ($null -ne $script:TargetRecal) {
        foreach ($k in @($script:TargetRecal.Keys)) {
            if (([string]$k).StartsWith("$src>$tgt|", [System.StringComparison]::Ordinal) -and $script:TargetRecal[$k]) { $e = $script:TargetRecal[$k]; $e.Ns = Get-TargetRecalNs $e.Items $st }
        }
    }
    return $st
}

function Get-TargetRecalReads($e, $items = $null) {
    # Relectures acceptees d une entree (somme des relectures de ses ecritures) et date de la derniere : @{ N ; Last }
    # 12.15 rc2 : $items, ecritures relues qui comptent (Select-TargetRecalItems) ; $null : toutes celles de l entree
    $n = 0; $last = ''
    $src = if ($null -ne $items) { $items } else { $e.Items }
    foreach ($x in @($src | Where-Object { $_ })) { $n += [math]::Max(1, [int]$x.NR) }
    if ($e -and $e.At) { $last = [string]$e.At }
    return @{ N = $n; Last = $last }
}

function Test-TargetRecalKMeasured($wf, [int]$h, [bool]$slow) {
    # APPLICATION du recalage (Get-TargetRecalPlan) : facteur k de la disquette mesure pour la tete physique $h ($wf :
    # Get-WriteFactorPlan, 140) : facteur applique, origine mesure sur cette disquette ('mesure') ou mesures du lecteur pour
    # la marque ('lecteur' : derniere, ou mediane des 3 dernieres) ; 'defaut' (k = 1, aucune mesure) : non. Ecriture
    # rapide : facteur moyen des deux tetes, mesure si les deux le sont. L apprentissage est plus strict :
    # Test-TargetRecalKLearn
    if (-not $wf -or -not $wf.Apply -or -not $wf.Src) { return $false }
    $hs = if ($slow) { @($h) } else { @(0, 1) }
    foreach ($q in $hs) {
        $s = [string]$wf.Src[$q]
        if (-not $s) { $s = [string]$wf.Src["$q"] }
        if (-not $s -or $s -eq 'defaut') { return $false }
    }
    return $true
}

function Test-TargetRecalKLearn($wf, [int]$h, [bool]$slow) {
    # APPRENTISSAGE du recalage (12.11, decision de l utilisateur pour la version finale : mesure obligatoire) : ecriture
    # dont la relecture par le lecteur cible pourra recaler la courbe croisee pour la tete physique $h : facteur applique
    # (Test-TargetRecalKMeasured) et mesure sur cette disquette elle-meme (origine 'mesure'), pour cette tete en ecriture
    # lente, pour les deux tetes en ecriture rapide (facteur moyen). Facteur repris des mesures du lecteur pour la marque
    # ('lecteur') : applique, jamais appris ; 'defaut' : ni l un ni l autre. Garde dans la memoire de l ecriture (KLearn,
    # New-TargetWriteMemory), lue a la relecture par Get-TargetWriteKLearnWhy
    if (-not (Test-TargetRecalKMeasured $wf $h $slow)) { return $false }
    $hs = if ($slow) { @($h) } else { @(0, 1) }
    foreach ($q in $hs) {
        $s = [string]$wf.Src[$q]
        if (-not $s) { $s = [string]$wf.Src["$q"] }
        if ($s -cne 'mesure') { return $false }
    }
    return $true
}

function Get-TargetWriteKLearnWhy($mem, [string]$lk) {
    # Raison, pour le journal, pour laquelle la tete logique $lk d une ecriture gardee en memoire (New-TargetWriteMemory) ne
    # peut pas recaler la courbe croisee ; '' quand elle le peut. Origine du facteur de cette tete (KSrc) : 'lecteur' (mesures
    # du lecteur pour la marque), 'defaut' (k = 1) ou absente et inconnue (prudence) : refus. Origine 'mesure' : memoire de la
    # version finale, KLearn et KMeasured (Test-TargetRecalKLearn a l ecriture : en ecriture rapide, l autre tete compte
    # aussi) ; memoire de la rc8, sans KLearn : KMeasured, et en ecriture rapide l origine 'mesure' des deux tetes ecrites
    # (une seule tete ecrite : origine de l autre inconnue, refus). Relecture : le fait seul, sans conclusion, comme les
    # raisons voisines (la fenetre de confirmation liste aussi la raison d une tete exclue quand l autre recale)
    # 12.12 (rc5) : ecriture faite sous une regle anterieure de la courbe ecrite (memoire d une version precedente,
    # Import-LastTargetWrites -Legacy) : son ecart relu ne vaut pas pour la regle actuelle
    if ($mem -and $mem.OldRule -eq $true) { return ((T "tête {0} : écriture faite avec la règle d'une version précédente, réécrivez la disquette avec cette version") -f $lk) }
    # 12.15 rc3 : ecriture faite avec la table par motif (Pat, 143) : elle change l asymetrie relue ; avant l origine du
    # facteur, qui n y est pour rien
    if ($mem -and $mem.Pat -and [double]$mem.Pat.Q -gt 0) { return ((T 'tête {0} : écriture faite avec la table par motif, son asymétrie ne dit rien de la courbe croisée') -f $lk) }
    $hm = $null
    if ($mem -and $mem.H) { $hm = $mem.H[$lk] }
    $ks = if ($hm) { [string]$hm.KSrc } else { '' }
    if ($ks -ceq 'lecteur') { return ((T 'tête {0} : facteur de la disquette repris des mesures du lecteur pour la marque, pas mesuré sur cette disquette') -f $lk) }
    if ($ks -ceq 'defaut') { return ((T "tête {0} : facteur de la disquette non mesuré à l'écriture (k = 1 par défaut)") -f $lk) }
    if ($ks -ceq 'tete') { return ((T "tête {0} : facteur de la disquette repris de l'autre tête, pas mesuré sur cette tête") -f $lk) }   # 12.13
    $unk = (T 'tête {0} : origine du facteur de la disquette inconnue') -f $lk
    if ($ks -cne 'mesure') { return $unk }
    $fast = (T "tête {0} : écriture rapide avec le facteur moyen des deux têtes, dont une n'a pas été mesurée sur cette disquette") -f $lk
    $km = ($hm.KMeasured -eq $true)
    if ($null -ne $hm.KLearn) {
        if ($hm.KLearn -eq $true -and $km) { return '' }
        if (-not $mem.Slow) { return $fast }
        return $unk
    }
    if ($mem.Slow) { if ($km) { return '' } else { return $unk } }
    # Memoire de la rc8, ecriture rapide : KMeasured faux avec cette tete 'mesure' : l autre etait a k = 1
    if (-not $km) { return $fast }
    foreach ($q in '0', '1') {
        $x = $mem.H[$q]
        if (-not $x) { return $unk }
        if ([string]$x.KSrc -cne 'mesure') { return $fast }
    }
    return ''
}

function Get-TargetWriteFewWhy($mem, [string]$lk) {
    # 12.15 (etape 12q) : raison pour laquelle l ecriture $mem a trop peu de pistes sur la tete logique $lk pour recaler la
    # courbe croisee, d apres la liste des pistes ecrites (Wrote) : pistes des cylindres 0 a 79, hors pistes protegees (Prot)
    # et adaptees a leur longueur (Mix), que l estimation ne compte pas (Get-TargetRecalReadback) ; la relecture serait
    # toujours refusee. '' : assez de pistes, ou memoire sans liste
    if (-not $mem -or -not [string]$mem.Wrote) { return '' }
    $x = @{}; foreach ($k in @(@($mem.Prot) + @($mem.Mix))) { if ($k) { $x[[string]$k] = $true } }
    $n = 0
    foreach ($k in @((ConvertFrom-TrackSpans ([string]$mem.Wrote)).Keys)) {
        $c, $h = $k -split '\.'
        if ($h -ceq $lk -and [int]$c -le 79 -and -not $x.ContainsKey($k)) { $n++ }
    }
    if ($n -ge [int]$script:TargetRecalMinTracks) { return '' }
    return ((T 'tête {0} : {1} piste(s) écrite(s) sur les cylindres 0 à 79, hors pistes protégées ou adaptées à leur longueur, il en faut {2}') -f $lk, "$n", "$([int]$script:TargetRecalMinTracks)")
}

function Get-TargetWriteNoLearn($mem) {
    # Tetes logiques ecrites d une memoire (New-TargetWriteMemory) qui ne peuvent pas recaler la courbe croisee
    # (Get-TargetWriteKLearnWhy ; etape 12q : ou trop peu de pistes ecrites, Get-TargetWriteFewWhy, Few vrai), triees :
    # Heads = @(@{ Lk ; Phys (tete physique qui l a ecrite) ; Why ; Few }) ; All : aucune
    # tete ecrite ne le peut (fin de l ecriture : ligne sans promesse ; relecture : refus avec ces raisons, quelle que soit
    # la couverture de la mesure)
    $out = @(); $n = 0
    if ($mem -and $mem.H) {
        foreach ($lk in @($mem.H.Keys | ForEach-Object { [string]$_ } | Sort-Object)) {
            $n++
            $w = Get-TargetWriteKLearnWhy $mem $lk; $few = $false
            if (-not $w) { $w = Get-TargetWriteFewWhy $mem $lk; $few = [bool]$w }
            if ($w) { $out += ,@{ Lk = $lk; Phys = [int]$mem.H[$lk].Phys; Why = $w; Few = $few } }
        }
    }
    return @{ Heads = $out; All = ($n -gt 0 -and $out.Count -eq $n) }
}

function Get-TargetWriteLearnHow($wf, [bool]$slow, [string]$img) {
    # Consigne de la ligne de fin d une ecriture pour un lecteur cible dont aucune tete ne peut recaler la courbe croisee
    # (Complete-TargetWriteMemory), decidee au lancement (New-TargetWriteMemory) d apres l onglet Ecriture, avec les gardes
    # de Get-WriteFactorHint (140) pour ne jamais demander ce qui est deja fait ou sans effet. Rend un code :
    #  - 'mesure' : une mesure sur l image a precede l ecriture (Get-WriteFactorPlan, Next) sans determiner le facteur ;
    #  - 'sans' : « Ecrire sans mesure » choisi dans la fenetre de la mesure ;
    #  sinon, seulement si la mesure sur l image est possible pour cette image (Get-LevelWriteSkip, Test-ContentMeasurable) :
    #  - 'quickslow', 'quickfast' : « Test rapide » (mesure au motif, case cochee et verrouillee) ;
    #  - 'fast' : ecriture rapide, jamais mesuree ; 'slow' : case « Mesurer la disquette » decochee ;
    #  - 'mode' : case cochee, liste « Mesure » autre que sur l image (Get-LevelBeforeWriteKind).
    # '' : aucune consigne (facteur non applique, restauration, image non mesurable sur son contenu, ou mesure demandee qui
    # n a pas eu lieu pour une autre raison)
    if (-not $wf -or -not $wf.Apply -or $script:Restore) { return '' }
    $nx = [string]$wf.Next
    if ($nx -ceq 'mesure' -or $nx -ceq 'sans') { return $nx }
    try {
        $fmt = [string]$cmbWFmt.Text
        if (Get-LevelWriteSkip $img $fmt ([string]$txtWTracks.Text)) { return '' }
        if (-not (Test-ContentMeasurable $img $fmt).Ok) { return '' }
    } catch { return '' }
    if ($cmbWCalMode.SelectedIndex -eq 2) { if ($slow) { return 'quickslow' } else { return 'quickfast' } }
    if (-not $slow) { return 'fast' }
    if (-not (Test-WriteLevelWanted 'slow')) { return 'slow' }
    if ([string](Get-LevelBeforeWriteKind 'slow' $false $true) -cne 'content') { return 'mode' }
    return ''
}

function Get-TargetWriteLearnHowText([string]$how) {
    # Phrase de la consigne (Get-TargetWriteLearnHow) ajoutee a la ligne de fin d ecriture ; '' sans consigne
    if ($how -ceq 'mesure') { return (T "La mesure sur l'image faite avant cette écriture n'a pas déterminé ce facteur (voir ses lignes dans le journal) : une écriture recalera cette courbe quand cette mesure le déterminera.") }
    $x = Get-TargetWriteHowPhrase $how
    if (-not $x) { return '' }
    return ((T "Pour qu'une écriture recale cette courbe, {0}.") -f $x)
}

function Get-TargetWriteHowPhrase([string]$how) {
    # Geste a faire pour mesurer la disquette sur l image avant une ecriture, d apres un code de Get-TargetWriteLearnHow
    # ('sans', 'slow', 'fast', 'mode', 'quickslow', 'quickfast') ; '' pour 'mesure', '' ou un code inconnu. Lue par la
    # ligne de fin d ecriture (Get-TargetWriteLearnHowText) et, 12.11 (version finale), par le conseil des zones qui
    # couvrent presque toute une tete (Get-WriteZoneHeadAdvice, 170)
    switch -CaseSensitive ($how) {
        'sans' { return (T "mesurez la disquette au lieu de choisir « Écrire sans mesure »") }
        'slow' { return (T "cochez « Mesurer la disquette avant l'écriture lente », avec la mesure « sur l'image à écrire »") }
        'fast' { return (T "écrivez l'image en écriture lente, avec « Mesurer la disquette avant l'écriture lente » cochée et la mesure « sur l'image à écrire »") }
        'mode' { return (T "choisissez la mesure « sur l'image à écrire »") }
        'quickslow' { return (T "choisissez le test standard ou fin dans « Calibration précomp », avec « Mesurer la disquette avant l'écriture lente » cochée et la mesure « sur l'image à écrire »") }
        'quickfast' { return (T "écrivez l'image en écriture lente, avec le test standard ou fin dans « Calibration précomp », « Mesurer la disquette avant l'écriture lente » cochée et la mesure « sur l'image à écrire »") }
    }
    return ''
}

function Get-TargetZoneAdvice($wf, [bool]$slow, [string]$userTs, [string]$img) {
    # 12.11 (version finale) : ce que peut demander le conseil des zones qui couvrent presque toute une tete
    # (Get-WriteZoneHeadAdvice, 170), decide au lancement d une ecriture pour un lecteur cible avec correction par zones
    # (Start-ImageWrite, 140 : Rep.ZoneAdvice), d apres l onglet a ce moment-la. KSrc : origine du facteur de la disquette
    # de chaque tete logique relue ('mesure', 'lecteur', 'defaut' ; $wf : Get-WriteFactorPlan, par tete physique ; hswap
    # compris, Get-WriteHeadSpecs) ; ecriture rapide, facteur moyen des deux tetes : 'mesure' seulement si les deux le sont
    # (comme Test-TargetRecalKLearn). How : consigne de mesure de Get-TargetWriteLearnHow (jamais ce qui est deja fait ou
    # sans effet ; '' : aucune, restauration ou image non mesurable par exemple). Relecture de la version finale : KSrc est
    # une precaution ; aujourd hui une origine 'mesure' implique How 'mesure' (facteur mesure sur l image juste avant
    # l ecriture, Next), et le texte du conseil ne depend que de How
    # 12.13 rc6 : KBy, methode du facteur mesure de chaque tete logique relue ('asym', 'marge', '' : $wf.By, par tete
    # physique ; hswap compris), '' pour une origine autre que 'mesure' ; ecriture rapide : 'marge' des qu une tete l est
    # (le facteur moyen porte l incertitude de la marge), 'asym' si les deux le sont, '' sinon ou si KSrc n est pas 'mesure'
    $s = @{}; $b = @{}
    foreach ($p in 0, 1) {
        $v = ''; if ($wf -and $wf.Src) { $v = [string]$wf.Src[$p]; if (-not $v) { $v = [string]$wf.Src["$p"] } }; $s[$p] = $v
        $u = ''; if ($wf -and $wf.By) { $u = [string]$wf.By[$p]; if (-not $u) { $u = [string]$wf.By["$p"] } }
        $b[$p] = $(if ($v -ceq 'mesure' -and @('asym', 'marge') -ccontains $u) { $u } else { '' })
    }
    if (-not $slow) {
        $m = if ($s[0] -ceq 'mesure' -and $s[1] -ceq 'mesure') { 'mesure' } elseif ($s[0] -ceq 'lecteur' -or $s[1] -ceq 'lecteur') { 'lecteur' } elseif ($s[0] -ceq 'tete' -or $s[1] -ceq 'tete') { 'tete' } else { 'defaut' }
        $mb = if ($m -cne 'mesure') { '' } elseif ($b[0] -ceq 'marge' -or $b[1] -ceq 'marge') { 'marge' } elseif ($b[0] -ceq 'asym' -and $b[1] -ceq 'asym') { 'asym' } else { '' }
        $s[0] = $m; $s[1] = $m; $b[0] = $mb; $b[1] = $mb
    }
    return @{ KSrc = (Get-WriteHeadSpecs $userTs $s[0] $s[1]); KBy = (Get-WriteHeadSpecs $userTs $b[0] $b[1]); How = [string](Get-TargetWriteLearnHow $wf $slow $img) }
}

function Get-TargetRecalPlan($tw, $wf, $xc, [bool]$slow) {
    # Recalage a passer a Get-TargetTransferSpec pour chaque tete physique d une ecriture pour un lecteur cible
    # (Get-TargetTransferPlan, 140) : entree du magasin valable pour la courbe croisee employee (meme date, calcul courant :
    # Test-TargetRecalValid), facteur k mesure pour cette tete (Test-TargetRecalKMeasured : sur cette disquette ou par les
    # mesures du lecteur pour la marque ; la version finale n exige la mesure sur la disquette que pour l apprentissage,
    # Test-TargetRecalKLearn), hors profil Manuel ; sinon 0.
    # Ecriture rapide : moyenne des recalages des deux tetes (0 pour une tete sans entree valable), sur la courbe commune.
    # Rend @{ O = @{ 0 ; 1 } (ns) ; Used (au moins une entree appliquee) ; Text (segment du journal, '' sans entree) ;
    # XDate, XKey = @{ 0 ; 1 } (date et cle de la courbe croisee de chaque tete) ; Reads ; Last }
    $src = [string]$tw.Src; $tgt = [string]$tw.Tgt; $fam = [string]$tw.Fam
    $l = @($xc | Where-Object { $_ })
    $r = @{ O = @{ 0 = 0.0; 1 = 0.0 }; Used = $false; Text = ''; XDate = @{ 0 = ''; 1 = '' }; XKey = @{ 0 = ''; 1 = '' }; Reads = 0; Last = ''; Brand = ''; BrandText = '' }
    if ($l.Count -eq 0) { return $r }
    $why = New-Object System.Collections.Generic.List[string]
    $any = $false; $ap = @{ 0 = $false; 1 = $false }; $nBr = @{}      # $nBr : tete -> relectures de la marque (etape 12u)
    $man = [bool](Test-ManualPrecomp)
    foreach ($h in 0, 1) {
        $cv = if ($slow) { $l[$(if ($h -eq 0) { 0 } else { $l.Count - 1 })] } else { $l[0] }
        $r.XDate[$h] = [string]$cv.Date
        $r.XKey[$h] = $(if ($null -ne $cv.Head) { "$($fam)_h$([int]$cv.Head)" } else { $fam })
        # 12.12 (rc5) : une entree par tete, quel que soit le facteur de la disquette (regle unique)
        $e = Get-TargetRecalEntry $src $tgt $fam $h
        if ($null -eq $e) { continue }
        # 12.15 rc2 : relectures qui comptent (C5.2 : d apres le geste « Oublier les relectures passees » ; C5.7 : de la
        # marque de cette ecriture, $wf.Brand, quand au moins deux le sont ; etape 12t : valeur qui part de celle de toutes les
        # disquettes, Reads les compte toutes, BrandText dit celles de la marque). Aucune : comme sans entree. Sans date d oubli
        # ni tri par marque : valeur du magasin, comme avant (meme calcul, Get-TargetRecalNs)
        $sel = Get-TargetRecalApplied $e (Get-TargetRecalSince "$src>$tgt") $(if ($wf) { [string]$wf.Brand } else { '' })
        if (@($sel.Items).Count -eq 0) { continue }
        $any = $true
        if ($man) { continue }
        if (-not (Test-TargetRecalValid $e $r.XDate[$h])) { $why.Add(((T 'tête {0} : courbe croisée recalibrée ou calcul changé depuis le recalage') -f "$h")); continue }
        if (-not (Test-TargetRecalKMeasured $wf $h $slow)) { $why.Add(((T 'tête {0} : facteur de la disquette non mesuré (k = 1 par défaut)') -f "$h")); continue }
        $r.O[$h] = [double]$sel.Ns; $r.Used = $true; $ap[$h] = $true
        if ($sel.Brand) { $r.Brand = [string]$sel.Brand; $nBr[$h] = [int](Get-TargetRecalReads $e $sel.BrandItems).N }
        $rd = Get-TargetRecalReads $e $sel.Items
        if ([int]$rd.N -gt $r.Reads) { $r.Reads = [int]$rd.N }
        if ([string]$rd.Last -and (-not $r.Last -or (ConvertTo-RecalDate ([string]$rd.Last)) -gt (ConvertTo-RecalDate $r.Last))) { $r.Last = [string]$rd.Last }
    }
    if (-not $slow) { $m = ([double]$r.O[0] + [double]$r.O[1]) / 2; $r.O[0] = $m; $r.O[1] = $m }
    if (-not $any) { return $r }
    if ($man) { $r.Text = (T 'recalage du lecteur cible non appliqué : profil Manuel'); return $r }
    $sg = '+0.0;-0.0;0.0'
    $lastTxt = if ($r.Last) { (ConvertTo-RecalDate $r.Last).ToString('dd/MM/yyyy', [System.Globalization.CultureInfo]::InvariantCulture) } else { '?' }
    if ($r.Used) {
        $hv = @{}; foreach ($h in 0, 1) { $hv[$h] = $(if ($ap[$h]) { (T '{0} ns') -f (Format-UiNum ([double]$r.O[$h]) $sg) } else { (T 'aucun') }) }
        $vals = if ($slow) { (T 'tête 0 {0}, tête 1 {1}') -f $hv[0], $hv[1] } else { (T '{0} ns, moyenne des deux têtes') -f (Format-UiNum ([double]$r.O[0]) $sg) }
        $r.Text = (T 'recalage du lecteur cible : {0} ({1} relecture(s), dernière le {2}), arrondi au ns et ajouté à la courbe écrite') -f $vals, "$($r.Reads)", $lastTxt
        # 12.15 rc2 (C5.7) : valeur de la marque de cette ecriture : phrase a part (BrandText, journal de l ecriture)
        if ($r.Brand) {
            # Etape 12u : tete(s) qui ont la valeur de la marque, et leurs relectures
            $bh = @($nBr.Keys | Sort-Object)
            $r.BrandText = if ($bh.Count -eq 1) { (T 'Recalage des disquettes {1}, tête {2} seulement : celui de toutes les disquettes, rapproché des {0} relecture(s) de cette marque.') -f "$($nBr[$bh[0]])", $r.Brand, "$($bh[0])" }
                           elseif ($nBr[0] -ne $nBr[1]) { (T 'Recalage des disquettes {1} : celui de toutes les disquettes, rapproché des relectures de cette marque ({0} pour la tête 0, {2} pour la tête 1).') -f "$($nBr[0])", $r.Brand, "$($nBr[1])" }
                           else { (T 'Recalage des disquettes {1} : celui de toutes les disquettes, rapproché des {0} relecture(s) de cette marque.') -f "$($nBr[0])", $r.Brand }
        }
        if ($why.Count -gt 0) { $r.Text += ' (' + ((T 'non appliqué : {0}') -f ($why -join ', ')) + ')' }
    } else {
        $r.Text = (T 'recalage du lecteur cible non appliqué : {0}') -f ($why -join ', ')
    }
    return $r
}

function New-TargetWriteMemory($tw, $wf, $xp, $rc, [bool]$slow, [string]$userTs, [string]$img, $heads, [bool]$check, [int]$planTracks, $mix = $null, $pat = $null) {
    # Memoire d une ecriture pour un lecteur cible, posee au lancement (Start-ImageWrite, 140 : $script:TargetWritePending)
    # et gardee a la fin de l ecriture (Complete-TargetWriteMemory) : identifiant, lecteurs, famille, image, ecriture lente
    # ou rapide, tetes logiques ecrites, controle prevu ; par tete logique ecrite (H, cle '0' ou '1') : tete physique qui
    # l ecrit (hswap compris, Get-WriteHeadSpecs), courbe ecrite (profil --precomp, apres le recalage ; zones de la
    # correction R16 ajoutees a la fin), recalage applique (O : ns entiers ajoutes, ORecal : valeur du magasin), date et cle
    # de la courbe croisee employee, facteur k, son origine (KSrc, origine de la tete physique), s il est mesure
    # (KMeasured : le recalage s applique) et s il apprend (KLearn, version finale : mesure sur la disquette elle-meme,
    # Test-TargetRecalKLearn), cylindres des zones. $planTracks : pistes de l operation (Get-WriteErasePlan), repli du
    # nombre de pistes ecrites
    # 12.15 rc3 : reglage patternTable coche, ecriture lente, tete physique = tete logique : champ Pat (New-PatternWriteMem,
    # 143). $pat : @{ Q ; Tab ; W ; Dir } d une ecriture faite avec la table (Q > 0) : KLearn faux, la vraie valeur est dans
    # Pat.KL ; sans $pat : forme sans table (premier apprentissage). Reglage decoche, ou image autre qu un IPF (la table ne
    # sert qu a eux, Get-PatternCtxWhy) : aucun champ de plus
    $map = Get-WriteHeadSpecs $userTs 0 1
    $hs = @{}
    foreach ($lh in @($heads | ForEach-Object { [int]$_ } | Sort-Object -Unique)) {
        $p = [int]$map[$lh]
        $t = if ($slow) { $xp.T[$p] } else { $xp.T[0] }
        # Champs absents (plan partiel) : k 1, origine vide (non mesure), recalage 0
        $kv = Get-TargetRecalK $wf $p $slow
        $ks = if ($wf.Src) { [string]$wf.Src[$p] } else { '' }
        $ro = 0.0; $rx = ''; $rk = ''
        if ($rc) { if ($rc.O) { $ro = [double]$rc.O[$p] }; if ($rc.XDate) { $rx = [string]$rc.XDate[$p] }; if ($rc.XKey) { $rk = [string]$rc.XKey[$p] } }
        $hs["$lh"] = @{ Phys = $p; W = [string]$t.Spec; O = [int]$t.Recal; ORecal = $ro; XDate = $rx; XKey = $rk
                         K = [math]::Round($kv, 3); KSrc = $ks; KMeasured = [bool](Test-TargetRecalKMeasured $wf $p $slow); KLearn = [bool](Test-TargetRecalKLearn $wf $p $slow); Zones = [int[]]@(); ZoneDz = @{} }
    }
    $pm = $null
    if ($slow -and (Test-PatternOn) -and [System.IO.Path]::GetExtension($img) -ieq '.ipf' -and @('std', 'long') -contains [string]$tw.Fam -and @($hs.Keys | Where-Object { [int]$hs[$_].Phys -ne [int]$_ }).Count -eq 0) {
        $kl = @{}; foreach ($lk in @($hs.Keys)) { $kl[[int]$lk] = [bool]$hs[$lk].KLearn }
        if ($pat -and [double]$pat.Q -gt 0) {
            $pm = New-PatternWriteMem $kl ([double]$pat.Q) $pat.Tab $pat.W $pat.Dir
            foreach ($lk in @($hs.Keys)) { $hs[$lk].KLearn = $false }
        } else { $pm = New-PatternWriteMem $kl }
    }
    # Aucune tete n apprend : consigne de la ligne de fin d ecriture decidee maintenant, d apres l onglet au lancement
    # (Get-TargetWriteLearnHow) ; How, comme ImgPath, n est pas garde dans la memoire finale
    $how = ''
    # Consigne seulement : une erreur ici ne prive pas l ecriture de sa memoire (raison du refus a la relecture)
    if (-not ($pm -and [double]$pm.Q -gt 0) -and @($hs.Values | Where-Object { $_.KLearn }).Count -eq 0) { try { $how = Get-TargetWriteLearnHow $wf $slow $img } catch { $how = '' } }
    # 12.13 (version finale) : pistes protegees contre la copie de l image IPF (densite non standard, Get-IpfProtectedKeys,
    # 274), triees, gardees avec la memoire : la mesure de qualite par le lecteur cible ne les juge pas (Get-TargetWriteProt)
    # et la relecture ne les compte pas (Get-TargetRecalReadback) ; aucune hors IPF
    $prot = [string[]]@()
    try { $pkm = Get-IpfProtectedKeys $img; if ($pkm.Count -gt 0) { $pks = Sort-TrackKeys @($pkm.Keys | ForEach-Object { [string]$_ }); $prot = [string[]]@($pks) } } catch { $prot = [string[]]@() }
    # 12.14 : pistes dont la precompensation a ete adaptee a leur longueur ($mix : cles 'c.h', Get-TrackLenPlan, 142),
    # triees, gardees avec la memoire (Mix) : elles ne portent pas la courbe de la famille de l image, la relecture par le
    # lecteur cible ne les compte pas dans l estimation du recalage (Get-TargetRecalReadback) ; aucune sans elles
    $mx = [string[]]@()
    try { $mkl = @(@($mix) | Where-Object { $_ } | ForEach-Object { [string]$_ }); if ($mkl.Count -gt 0) { $mks = Sort-TrackKeys $mkl; $mx = [string[]]@($mks) } } catch { $mx = [string[]]@() }
    $now = Get-Date
    # 12.15 rc2 : marque de la disquette de l ecriture (C5.7 : $wf.Brand, Get-WriteFactorPlan, 140) ; empreinte de la
    # relecture de controle (C5.4, D8-l : Update-TargetWriteFp ; aucune sans controle)
    $r = @{ Id = 'W' + $now.ToString('yyyyMMddHHmmss', [System.Globalization.CultureInfo]::InvariantCulture); Src = [string]$tw.Src; Tgt = [string]$tw.Tgt
              Fam = [string]$tw.Fam; Image = [System.IO.Path]::GetFileName($img); Prot = $prot; Mix = $mx; Slow = $slow; Heads = [int[]]@($hs.Keys | ForEach-Object { [int]$_ } | Sort-Object)
              Check = $check; Written = @{}; PlanTracks = $planTracks; ImgPath = $img; How = $how; Tracks = 0; H = $hs; Verdict = ''; Calc = [string]$script:CalibCalc; Rule = [string]$script:TargetRule; Date = ''; At = ''
              Brand = $(if ($wf) { [string]$wf.Brand } else { '' }); Fp = $null; FpTn = -1; FpCell = 0.0 }
    if ($pm) { $r.Pat = $pm }
    return $r
}

function Set-TargetWritePending($p) {
    # Memoire d une ecriture pour un lecteur cible mise en attente au lancement (Start-ImageWrite, 140 ; $p :
    # New-TargetWriteMemory). Relecture de la rc8 : la memoire de l ecriture precedente pour la meme paire source>cible est
    # retiree des maintenant, et non a la fin : ce n est plus la derniere ecriture pour ce lecteur cible, et une ecriture
    # coupee sans fin traitee (fenetre fermee pendant l ecriture, arret brutal) ne doit pas la laisser proposer sur une
    # disquette en partie reecrite. Le retrait est enregistre par le Save-Config du lancement de gw (Start-Gw, 110)
    # 12.15 rc2 (C5.4) : memoires retirees gardees dans la memoire en attente (Prev) : l ecriture reussie garde celles des
    # autres disquettes (Get-TargetWriteOlder) ; interrompue, elle les perd toutes, comme la 12.15 rc1 perdait la seule
    $script:TargetWritePending = $p
    if ($p -and $null -ne $script:LastTargetWrites) {
        $pk = "$([string]$p.Src)>$([string]$p.Tgt)"
        if ($script:LastTargetWrites.ContainsKey($pk) -and $script:LastTargetWrites[$pk]) { $p.Prev = $script:LastTargetWrites[$pk] }
        $script:LastTargetWrites.Remove($pk)
    }
}

function Get-TargetWriteZoneDz($rep, [int]$lh) {
    # 12.15 rc2 (C5.1) : correction reellement ecrite sur les cylindres des zones gardees (State 'ok') d une tete logique :
    # cylindre -> ns, difference entre le profil final de la tete (Rep.HeadPrecomp, celui des reecritures et de la memoire)
    # et son profil d origine (Rep.HeadPrecompOrig) : correction Dz ou DzMap apres la borne de Get-WriteZoneSpec (170).
    # Cylindres d une zone non gardee (en attente, reprise) jamais ici : ils restent exclus de l estimation comme avant
    # (Get-TargetWriteZoneCyls). Table vide sans zone gardee ou sans profil d origine. Cloture de l etape 2 : correction de
    # tete entiere (zone Head, Get-WriteHeadZones, 170) jamais ici, ni les zones locales qu elle recouvre : le disque n y
    # repond qu en partie (reponse mesuree Resp, seuil WriteHeadRespMin), retirer toute la correction biaiserait
    # l estimation ; leurs cylindres restent exclus comme en 12.15 rc1 (Get-TargetWriteZoneCyls)
    $out = @{}
    if (-not $rep -or -not $rep.HeadPrecompOrig -or $null -eq $rep.HeadPrecomp) { return $out }
    $a = [string]$rep.HeadPrecompOrig[$lh]; $b = [string]$rep.HeadPrecomp[$lh]
    if (-not $a -or -not $b) { return $out }
    $no = @{}
    foreach ($z in @(@($rep.Zones) | Where-Object { $_ -and [int]$_.H -eq $lh -and ([string]$_.State -cne 'ok' -or $_.Head) })) { for ($c = [int]$z.C0; $c -le [int]$z.C1; $c++) { $no[$c] = $true } }
    foreach ($z in @(@($rep.Zones) | Where-Object { $_ -and [int]$_.H -eq $lh -and [string]$_.State -ceq 'ok' -and -not $_.Head })) {
        for ($c = [int]$z.C0; $c -le [int]$z.C1; $c++) { if (-not $no.ContainsKey($c)) { $out[$c] = [int]((Get-SpecValue $b $c) - (Get-SpecValue $a $c)) } }
    }
    return $out
}

function Test-TargetWriteFpSame($a, $b) {
    # 12.15 rc2 (C5.4) : deux memoires d ecriture d une meme disquette ? Meme piste d empreinte et au moins les trois quarts
    # des blocs de l empreinte de $b dans celle de $a (seuil de Test-AlignSameDisk, 190) ; faux sans empreinte
    # Etape 12u ($a : la nouvelle ecriture) : ou contenu de $b retrouve au controle de $a (Same, Set-TargetWriteSame), si $a
    # couvre toutes les pistes de $b. $b sans liste (Wrote) : $a doit avoir ecrit les cylindres 0 a 79 de chaque tete de $b,
    # et au moins autant de pistes sur elles
    $fa = @($a.Fp | Where-Object { $_ }); $fb = @($b.Fp | Where-Object { $_ })
    if ($fa.Count -eq 0 -or $fb.Count -eq 0 -or [int]$a.FpTn -ne [int]$b.FpTn) { return $false }
    if ($a.Same -and $a.Same.ContainsKey([string]$b.Id)) {
        $w = ConvertFrom-TrackSpans ([string]$a.Wrote); $o = ConvertFrom-TrackSpans ([string]$b.Wrote)
        if ($o.Count -eq 0) {
            $hs = @(@($b.Heads) | Where-Object { $null -ne $_ } | Sort-Object -Unique); if ($hs.Count -eq 0) { $hs = @(0, 1) }
            foreach ($h in $hs) { foreach ($c in 0..79) { $o["$c.$h"] = $true } }
            if (@($w.Keys | Where-Object { $hs -contains [int](@($_ -split '\.')[1]) }).Count -lt [int]$b.Tracks) { $o['-'] = $true }
        }
        if (@($o.Keys | Where-Object { -not $w.ContainsKey($_) }).Count -eq 0) { return $true }
    }
    $set = @{}; foreach ($x in $fa) { $set[[string]$x] = $true }
    $n = 0; foreach ($x in $fb) { if ($set.ContainsKey([string]$x)) { $n++ } }
    return ($n * 4 -ge $fb.Count * 3)
}

function Get-TargetWriteOlder($new, $prev) {
    # 12.15 rc2 (C5.4) : memoires plus anciennes gardees avec la nouvelle memoire d un couple ($new ; $prev : memoire
    # retiree au lancement, Set-TargetWritePending, avec ses Older), de la plus recente a la plus ancienne, TargetWriteMemMax
    # - 1 au plus. Sans empreinte : retiree, comme la 12.15 rc1 remplacait la memoire (on ne peut pas dire si c est la meme
    # disquette) ; meme disquette que $new (Test-TargetWriteFpSame) : retiree (reecrite)
    $out = @()
    if (-not $prev) { return , $out }
    $mx = 4; if ($null -ne $script:TargetWriteMemMax) { $mx = [math]::Max(1, [int]$script:TargetWriteMemMax) }
    $cands = @($prev) + @(@($prev.Older) | Where-Object { $_ })
    foreach ($m in $cands) {
        if ($out.Count -ge $mx - 1) { break }
        if (-not $m -or @($m.Fp | Where-Object { $_ }).Count -eq 0) { continue }
        if (Test-TargetWriteFpSame $new $m) { continue }
        $c = @{}; foreach ($k in @($m.Keys)) { if ([string]$k -cne 'Older') { $c[$k] = $m[$k] } }
        $out += , $c
    }
    return , $out
}

function Update-TargetWriteFp($rep, $reads) {
    # 12.15 rc2 (C5.4, D8-l) : empreinte de la disquette d une ecriture pour un lecteur cible, prise sur la relecture de
    # controle (l image IPF n a pas de flux) et gardee avec la memoire en attente ($script:TargetWritePending : Fp, FpTn,
    # FpCell). $reads : fichiers lus par l analyse (Invoke-WriteCheckAnalysis, 170), @(@{ Path ; Tracks : Read-ScpFile }).
    # Premier controle (Round 0) : piste choisie comme la serie de l onglet Qualite (Get-AlignDiskId, 190 ; pistes protegees
    # d un IPF ecartees) ; passe suivante qui relit cette piste (reecrite) : empreinte reprise sur la nouvelle lecture, ou
    # retiree si elle a moins de 6 blocs. Rien sans memoire en attente ni module ScpStats
    $p = $script:TargetWritePending
    if (-not $p -or -not $rep -or -not $script:ScpStatsOk) { return }
    if ([int]$rep.Round -eq 0) {
        foreach ($rd in @($reads)) {
            if (-not $rd -or -not $rd.Tracks) { continue }
            $id = Get-AlignDiskId $rd.Tracks ([string]$rd.Path) '' $rep.State $rep.IpfProt
            if ($id.Fp) { $p.Fp = [string[]]$id.Fp; $p.FpTn = [int]$id.Tn; $p.FpCell = [double]$id.Cell; return }
        }
        return
    }
    if (@($p.Fp | Where-Object { $_ }).Count -eq 0) { return }
    foreach ($rd in @($reads)) {
        if (-not $rd -or -not $rd.Tracks -or -not $rd.Tracks.ContainsKey([int]$p.FpTn)) { continue }
        $fp = $null
        try {
            $cell = [double]@($rd.Tracks[[int]$p.FpTn])[0].Cell
            $fl = Read-ScpTrackFlux ([string]$rd.Path) ([int]$p.FpTn)
            if ($fl -and $fl.Count -gt 0 -and $cell -gt 0) { $fp = [string[]]@([ScpStats]::Fingerprint([int[]]$fl[0], $cell, 8)); $p.FpCell = $cell }
        } catch { $fp = $null }
        if ($fp -and $fp.Count -ge 6) { $p.Fp = $fp } else { $p.Fp = $null; $p.FpTn = -1; $p.FpCell = 0.0 }
        return
    }
}

function Test-TargetWriteSameDisk($mem, [byte[]]$data, $tracks) {
    # 12.15 rc2 (C5.4, D8-l) : la mesure ($data : octets du SCP de la mesure ; $tracks : cle « c.h » -> metriques) lit-elle
    # la disquette de la memoire $mem ? 'same' : au moins les trois quarts des blocs de l empreinte retrouves dans les tours
    # de la meme piste ([ScpStats]::Match, 030 ; regle de Test-AlignSameDisk, 190), a la cellule mesuree de cette piste
    # (celle du controle a defaut) ; 'other' : moins ; '' : on ne peut pas le dire (memoire sans empreinte, piste absente
    # de la mesure, flux illisible) : regle d avant la 12.15
    $fp = [string[]]@($mem.Fp | Where-Object { $_ })
    if ($fp.Count -eq 0 -or [int]$mem.FpTn -lt 0 -or $null -eq $data) { return '' }
    $hit = 0
    try {
        $fl = Read-ScpTrackFlux '' ([int]$mem.FpTn) $data
        if (-not $fl -or $fl.Count -eq 0) { return '' }
        $cell = [double]$mem.FpCell
        $k = "$([math]::Floor([int]$mem.FpTn / 2)).$([int]$mem.FpTn % 2)"
        if ($tracks -and $tracks.ContainsKey($k) -and $tracks[$k] -and [double]$tracks[$k].Cell -gt 0) { $cell = [double]$tracks[$k].Cell }
        if (-not ($cell -gt 0)) { return '' }
        $hit = [int][ScpStats]::Match($fl, $cell, $fp)
    } catch { return '' }
    if ($hit * 4 -ge $fp.Count * 3) { return 'same' }
    return 'other'
}

function Set-TargetWriteSame($rep, $reads) {
    # 12.15 (etape 12u) : memoires plus anciennes du couple ($p.Prev, Older compris) de la MEME image dont l empreinte est
    # retrouvee dans cette relecture de controle, ou que commence le tour (Test-TargetWriteSameDisk, recherche de la mesure) :
    # Same de la memoire en attente, identifiant -> $true, lu par Test-TargetWriteFpSame ; jamais enregistre. Seulement sur la
    # piste de l empreinte de la nouvelle ecriture : une mesure qui n a que la piste de l ancienne la choisirait encore
    # (Get-TargetWriteMemoryFor) ; et cette piste relue saine : l empreinte d une piste reecrite encore faible pourrait n etre
    # pas retrouvee sur la disquette de l ancienne. Passe qui relit cette piste : juge de nouveau ; qui ne la relit pas :
    # inchange. Apres Update-TargetWriteFp ; une erreur laisse la regle d avant (blocs egaux)
    $p = $script:TargetWritePending
    if (-not $p -or -not $p.Prev -or -not $rep -or -not $script:ScpStatsOk -or -not [string]$p.Image) { return }
    if (@($p.Fp | Where-Object { $_ }).Count -eq 0) { $p.Remove('Same'); return }
    foreach ($rd in @($reads)) {
        if (-not $rd -or -not $rd.Tracks -or -not $rd.Tracks.ContainsKey([int]$p.FpTn)) { continue }
        $p.Same = @{}
        $s = $null; if ($rep.State) { $s = $rep.State["$([math]::Floor([int]$p.FpTn / 2)).$([int]$p.FpTn % 2)"] }
        if (-not $s -or $s.Bad -or $s.NoSignal -or $s.Weak -or [int]$s.Level -ne 0) { return }
        $c = @(@(@($p.Prev) + @($p.Prev.Older)) | Where-Object { $_ -and [string]$_.Id -and [string]$_.Image -ieq [string]$p.Image -and @($_.Fp | Where-Object { $_ }).Count -gt 0 -and [int]$_.FpTn -eq [int]$p.FpTn })
        if ($c.Count -eq 0) { return }
        $data = [System.IO.File]::ReadAllBytes([string]$rd.Path)
        foreach ($m in $c) { if ([string](Test-TargetWriteSameDisk $m $data $rep.State) -ceq 'same') { $p.Same[[string]$m.Id] = $true } }
        return
    }
}

function ConvertTo-TrackSpans($keys) {
    # 12.15 (etape 12q) : pistes (cles « c.h ») en un texte court, etendues de cylindres par tete : « 0:0-79;1:0-39,41-79 »
    # (champ Wrote de la memoire d une ecriture) ; '' sans piste
    $p = @(foreach ($h in 0, 1) {
        $cs = [int[]]@(foreach ($k in @($keys)) { if ([string]$k -match "^(\d+)\.$h$") { [int]$Matches[1] } })
        if ($cs.Count -gt 0) { "$($h):" + (Format-CylRanges $cs) }
    })
    return ($p -join ';')
}

function ConvertFrom-TrackSpans([string]$s) {
    # Inverse de ConvertTo-TrackSpans : table 'c.h' -> $true ; vide pour un texte vide ou illisible (cylindre au-dela de 255
    # compris)
    $r = @{}
    if ($s -notmatch '^[01]:\d{1,3}(-\d{1,3})?(,\d{1,3}(-\d{1,3})?)*(;[01]:\d{1,3}(-\d{1,3})?(,\d{1,3}(-\d{1,3})?)*)?$') { return $r }
    foreach ($p in ($s -split ';')) {
        $h, $l = $p -split ':'
        foreach ($x in ($l -split ',')) {
            $ab = @($x -split '-'); $a = [int]$ab[0]; $b = [int]$ab[$ab.Count - 1]
            if ($b -lt $a -or $b -gt 255) { return @{} }
            for ($c = $a; $c -le $b; $c++) { $r["$c.$h"] = $true }
        }
    }
    return $r
}

function Get-TargetReadCover($mem, $keys) {
    # 12.15 (etape 12q) : la mesure (cles « c.h » $keys) couvre-t-elle l ecriture $mem, d apres la liste des pistes ecrites
    # (Wrote) ? Le lecteur cible n est jamais mene au-dela du cylindre 79 et une piste vide n est pas ecrite : seules les
    # pistes ecrites des cylindres 0 a 79 sont exigees. Rend @{ Same (memes pistes, exactement, aucune au-dela de 79) ; Plain (image ordinaire :
    # memes cylindres, d un seul tenant, sur chaque tete ecrite, 79 au plus : une mesure peut porter sur les memes pistes) ;
    # Miss (pistes exigees absentes de la mesure, triees) ; Use (pistes exigees et mesurees, cle -> $true) }. $null : memoire
    # sans liste (version anterieure), ou rien d ecrit jusqu au cylindre 79 : regle d avant, au nombre de pistes
    if (-not $mem -or -not [string]$mem.Wrote) { return $null }
    $w = ConvertFrom-TrackSpans ([string]$mem.Wrote)
    $has = @{}; foreach ($k in @($keys)) { $has[[string]$k] = $true }
    $use = @{}; $miss = @(); $n = 0
    foreach ($k in @($w.Keys)) {
        if ([int](@($k -split '\.')[0]) -gt 79) { continue }
        $n++; if ($has.ContainsKey($k)) { $use[$k] = $true } else { $miss += $k }
    }
    if ($n -eq 0) { return $null }
    $all = @(foreach ($k in @($w.Keys)) { if (-not $has.ContainsKey($k)) { $k } }).Count
    $sp = @(([string]$mem.Wrote) -split ';' | ForEach-Object { ($_ -split ':')[1] })
    return @{ Same = ($all -eq 0 -and $has.Count -eq $w.Count -and $n -eq $w.Count); Plain = ($n -eq $w.Count -and $sp[0] -notmatch ',' -and $sp[0] -ceq $sp[$sp.Count - 1])
              Miss = (Sort-TrackKeys $miss); Use = $use }
}

function Test-TargetWriteBeyond($mem) {
    # 12.15 (etape 12r) : memoire sans la liste des pistes ecrites (version anterieure) d une ecriture de plus de pistes que
    # « Complet (0-79) » n en relit (80 par tete ecrite) : la relire toute menerait le lecteur cible au-dela du cylindre
    # 79 ; il faut reecrire la disquette, la nouvelle memoire aura la liste (Get-TargetReadCover)
    if (-not $mem -or [string]$mem.Wrote) { return $false }
    $nh = @(@($mem.Heads) | Where-Object { $null -ne $_ } | Sort-Object -Unique).Count; if ($nh -eq 0) { $nh = 2 }
    return ([int]$mem.Tracks -gt 80 * $nh)
}

function Test-TargetWriteVague($mem) {
    # 12.15 (etape 12u) : memoire sans la liste des pistes ecrites, d une ecriture de moins de pistes que « Complet (0-79) »
    # n en relit (80 par tete ecrite) : cylindres choisis a l ecriture, ou image a pistes vides, qui peut depasser le
    # cylindre 79 : la memoire ne permet pas de le dire
    if (-not $mem -or [string]$mem.Wrote) { return $false }
    $nh = @(@($mem.Heads) | Where-Object { $null -ne $_ } | Sort-Object -Unique).Count; if ($nh -eq 0) { $nh = 2 }
    return ([int]$mem.Tracks -gt 0 -and [int]$mem.Tracks -lt 80 * $nh)
}

function Get-TargetWriteZoneCyls($rep, [int]$lh) {
    # Cylindres d une tete logique que la relecture par le lecteur cible ne doit pas compter (Get-TargetRecalReadback) :
    # ceux des zones de la correction R16 (Rep.Zones, 170) dont les pistes ne portent pas la courbe d origine, tries ; aucun
    # sans zone. 12.12 : une zone reprise (State 'back') dont les pistes ont ete reecrites avec la courbe d origine n est
    # plus exclue : c est le cas des qu une passe de reecriture a suivi son jugement (Rep.Round >= 2 : ses pistes
    # rejoignent les pistes faibles de la passe 2, Complete-WriteZonePass, et une erreur de gw retire la memoire). Avant,
    # toute zone etait exclue, meme reprise : une tete a grandes zones reprises n avait plus assez de pistes pour recaler.
    # Zone gardee, non jugee, ou reprise sans passe de reecriture ensuite (Rep.Round < 2) : exclue comme avant
    $cs = @{}
    $rew = ([int]$rep.Round -ge 2)
    foreach ($z in @(@($rep.Zones) | Where-Object { $_ -and [int]$_.H -eq $lh })) {
        if ($rew -and [string]$z.State -ceq 'back') { continue }
        for ($c = [int]$z.C0; $c -le [int]$z.C1; $c++) { $cs[$c] = $true }
    }
    return ,[int[]]@($cs.Keys | ForEach-Object { [int]$_ } | Sort-Object)
}

function Complete-TargetWriteMemory([bool]$ok, $rep = $null) {
    # Fin d une ecriture pour un lecteur cible dont la memoire est en attente ($script:TargetWritePending) : avec controle
    # (Complete-WriteCheck, Stop-WriteCheck, 170), sinon a la fin de la derniere commande gw write (Update-TargetWriteMemoryGw).
    # Ecriture reussie : verdict R10 du controle (Get-AsymSummary, Judge : 'ok', 'near', 'off' ; '' sans controle), courbe
    # finale de chaque tete (Get-RepHeadSpec : zones gardees comprises) et cylindres des zones, pistes ecrites (Rep.Written
    # ou pistes « Writing Track » des commandes, a defaut celles du plan), date ; memoire gardee pour la paire source>cible
    # (elle remplace la precedente), une ligne de journal, configuration enregistree (hors restauration). Ecriture
    # interrompue : memoire de cette paire retiree (la disquette ne porte plus l ecriture precedente), une ligne
    $p = $script:TargetWritePending; $script:TargetWritePending = $null
    if (-not $p) { return }
    if ($null -eq $script:LastTargetWrites) { $script:LastTargetWrites = @{} }
    $src = [string]$p.Src; $tgt = [string]$p.Tgt
    $pk = "$src>$tgt"
    if (-not $ok) {
        $had = $script:LastTargetWrites.ContainsKey($pk)
        if ($had) { $script:LastTargetWrites.Remove($pk) }
        Append-Log ((T "Écriture pour le lecteur cible {0} interrompue : elle ne servira pas à recaler la courbe croisée {1} → {0}.") -f $tgt, $src)
        $lost = ''; if ($p.Prev) { $lost = [string](Get-PatternLostLine $p.Prev $src $tgt); if ($lost) { Append-Log $lost; Add-PatternRunNote $lost } }   # 12.15 rc3 (143)
        try { Set-PatternEnd $src $tgt @($lost) $false } catch { }   # etape 12j : affichage seul
        if ($had -and -not $script:Restore) { [void](Save-Config) }
        return
    }
    $n = 0
    # 12.15 (etape 12q) : liste des pistes ecrites (« Writing Track »), pour juger la relecture sur elles (Get-TargetReadCover) ;
    # inconnue : aucune, regle au nombre de pistes
    $wrote = ConvertTo-TrackSpans @($(if ($rep) { $rep.Written.Keys } else { $p.Written.Keys })); if ($wrote) { $p.Wrote = $wrote }
    # 12.15 rc3 : pistes que gw n a pas ecrites, que la mesure ne doit pas apprendre (Get-PatternUnwritten, 143)
    if ($p.Pat) { $nw = [string[]]@(Get-PatternUnwritten $p $(if ($rep) { $rep.Written } else { $p.Written })); if ($nw.Count -gt 0) { $p.Pat.No = $nw } }
    if ($rep) {
        $p.Verdict = [string](Get-AsymSummary @(@($rep.State.Keys) | ForEach-Object { $rep.State[$_] })).Judge
        foreach ($lk in @($p.H.Keys)) {
            $sp = Get-RepHeadSpec $rep ([int]$lk)
            if ($sp) { $p.H[$lk].W = [string]$sp }
            $p.H[$lk].Zones = Get-TargetWriteZoneCyls $rep ([int]$lk)
            $p.H[$lk].ZoneDz = Get-TargetWriteZoneDz $rep ([int]$lk)   # 12.15 rc2 (C5.1)
        }
        $n = @($rep.Written.Keys).Count
        if ($n -eq 0) { $n = @($rep.State.Keys).Count }
        # 12.15 rc3 : ecriture avec la table par motif : pistes finalement reecrites depuis l image, sans elle (143)
        if ($p.Pat -and [double]$p.Pat.Q -gt 0 -and $rep.Pat -and $rep.Pat.Direct.Count -gt 0) {
            $dr = Sort-TrackKeys @(@(@($p.Pat.Dir) + @($rep.Pat.Direct.Keys)) | Where-Object { $_ } | Select-Object -Unique)
            $p.Pat.Dir = [string[]]@($dr)
        }
    } else { $n = @($p.Written.Keys).Count }
    if ($n -eq 0) { $n = [int]$p.PlanTracks }
    $p.Tracks = $n
    $now = Get-Date
    $p.Date = $now.ToString('dd/MM/yyyy HH:mm', [System.Globalization.CultureInfo]::InvariantCulture)
    $p.At = $now.ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)
    # Lecteurs tires de la cle (une memoire relue ou deplacee par Edit-DriveData ne les porte pas)
    $how = [string]$p.How
    $prev = $p.Prev
    foreach ($f in 'Written', 'PlanTracks', 'Check', 'ImgPath', 'How', 'Src', 'Tgt', 'Prev') { $p.Remove($f) }
    # 12.15 rc3 (etape 12g) : ecriture sans empreinte (sans controle, par exemple) : elle a pu reecrire la disquette d une
    # memoire plus ancienne de ce lecteur cible, quel que soit le lecteur qui l avait ecrite, si l image est la meme ou
    # inconnue. Cette memoire-ci sera retiree par l ecriture suivante du couple (Get-TargetWriteOlder) : la date reste donc avec
    # les plus anciennes qui portent la table par motif (Pat.Over), que la mesure n apprend plus (Get-PatternLearnWhy, 143)
    # Etape 12m : celles qui attendaient leur mesure ($over) sont dites plus bas (Get-PatternOverLines, 143)
    $over = @()
    if (@($p.Fp | Where-Object { $_ }).Count -eq 0) {
        $olds = @(@{ S = $src; M = $prev }); foreach ($k in @($script:LastTargetWrites.Keys)) { $x = Split-CrossDrive ([string]$k); if ($x -and [string]$x.Tgt -ceq $tgt) { $olds += @{ S = [string]$x.Src; M = $script:LastTargetWrites[$k] } } }
        foreach ($m in $olds) { foreach ($o in @(@($m.M) + @($m.M.Older))) {
            if ($o -and $o.Pat -and (-not [string]$o.Image -or -not [string]$p.Image -or [string]$o.Image -ieq [string]$p.Image)) {
                if ((Test-PatternOn) -and (Test-PatternWaits $o $m.S $tgt) -and -not (Get-PatternSpent $o $m.S $tgt)) { $over += @{ S = $m.S; M = $o } }
                $o.Pat.Over = [string]$p.Date
            }
        } }
    }
    # 12.15 rc2 (C5.4) : memoires des autres disquettes gardees avec celle-ci (Get-TargetWriteOlder)
    $p.Older = Get-TargetWriteOlder $p $prev
    $script:LastTargetWrites[$pk] = $p
    # Version finale (mesure obligatoire) : tetes dont le facteur n a pas ete mesure sur la disquette elle-meme
    # (Get-TargetWriteNoLearn). Aucune tete ne peut apprendre : la ligne ne promet plus de recalage, avec la consigne
    # decidee au lancement (Get-TargetWriteLearnHow : jamais ce qui est deja fait ou sans effet, aucune quand la mesure sur
    # l image est impossible) ; la memoire est gardee quand meme : une relecture par le lecteur cible dit alors pourquoi
    # elle n est pas proposee, et non qu aucune ecriture n est en memoire. Tete exclue nommee par la tete physique qui l a
    # ecrite, comme les lignes du facteur de cette ecriture (Get-TargetTransferPlan, 140)
    # 12.15 rc3 : ecriture avec la table par motif (Pat.Q > 0) : ligne propre, qui ne promet une mise a jour de la table que
    # si une mesure peut la faire (Get-PatternMemState, 143) ; sans table, reglage coche : la ligne habituelle, suivie de la
    # promesse du premier apprentissage ; une ligne par tete qui n apprendra pas la table
    $pst = $null; if ($p.Pat) { $pst = Get-PatternMemState $p }
    # Etape 12q : tetes ou l ecriture a trop peu de pistes (Few) : jamais promises, une phrase a la suite de la ligne
    $nlw = Get-TargetWriteNoLearn $p
    $few = @(@($nlw.Heads) | Where-Object { $_ -and $_.Few }); $kno = @(@($nlw.Heads) | Where-Object { $_ -and -not $_.Few })
    $fewT = ''; if ($few.Count -gt 0) { $fewT = ' ' + ((T "La tête {0} ne servira pas à ce recalage : trop peu de pistes y ont été écrites (il en faut {1} sur les cylindres 0 à 79, sans compter les pistes protégées ou adaptées à leur longueur).") -f ((@($few) | ForEach-Object { "$($_.Phys)" }) -join ', '), "$([int]$script:TargetRecalMinTracks)") }
    $knoT = ''; if ($kno.Count -gt 0) { $knoT = ' ' + ((T "La tête {0} ne servira pas à ce recalage : son facteur n'a pas été mesuré sur la disquette elle-même.") -f ((@($kno) | ForEach-Object { "$($_.Phys)" }) -join ', ')) }
    if ($pst -and [double]$p.Pat.Q -gt 0) {
        $lk = @(Get-PatternLacks $p $src $tgt) -join (T ' ; ')
        $pl = if ($pst.Learn -and $lk) { (T "Écriture pour le lecteur cible {0} faite avec la table par motif et gardée en mémoire ({1}, {2} piste(s)) : la table sert déjà, mais il lui manque : {4}. Une mesure de cette disquette par le lecteur {0} dans l'onglet « Qualité & alignement » la complétera, sans changer la courbe croisée {3} → {0} ; faites-la tant que ce lecteur est branché à ce PC.") }
              elseif ($pst.Learn) { (T "Écriture pour le lecteur cible {0} faite avec la table par motif et gardée en mémoire ({1}, {2} piste(s)) : la table sert déjà, sans autre mesure. Facultatif : une mesure de cette disquette par le lecteur {0} dans l'onglet « Qualité & alignement » mettra la table à jour, pas la courbe croisée {3} → {0}.") }
              else { (T "Écriture pour le lecteur cible {0} faite avec la table par motif et gardée en mémoire ({1}, {2} piste(s)) : une mesure de cette disquette par le lecteur {0} ne mettra à jour ni la table, ni la courbe croisée {3} → {0}.") }
        $pl = $pl -f $tgt, "$($p.Date)", "$n", $src, $lk
        if ($pst.Learn) { $pl += ' ' + (T 'Pour cela, elle doit porter sur les cylindres 0 à 79 des deux têtes (« Complet (0-79) », têtes 0+1).') }
        Append-Log $pl
    } elseif ($nlw.All -and $few.Count -gt 0) {
        $line = ((T "Écriture pour le lecteur cible {0} terminée ({1}, {2} piste(s)) : elle ne pourra pas recaler la courbe croisée {3} → {0}.") -f $tgt, "$($p.Date)", "$n", $src) + $knoT + $fewT
        if ($pst -and $pst.Learn) { $line += ' ' + ((T 'Une mesure de cette disquette par le lecteur {0} apprendra la table par motif si elle porte sur les cylindres 0 à 79 des deux têtes (« Complet (0-79) », têtes 0+1).') -f $tgt) }
        Append-Log $line
    } elseif ($nlw.All) {
        $line = (T "Écriture pour le lecteur cible {0} terminée ({1}, {2} piste(s)) : elle ne pourra pas recaler la courbe croisée {3} → {0}, car son facteur n'a pas été mesuré sur la disquette elle-même.") -f $tgt, "$($p.Date)", "$n", $src
        $ht = Get-TargetWriteLearnHowText $how
        if ($ht) { $line += ' ' + $ht }
        Append-Log $line
    } else {
        $m17 = ''; if ($pst -and $pst.Learn) { $m17 = ' ' + (T 'Cette mesure apprendra aussi la table par motif si elle porte sur les cylindres 0 à 79 des deux têtes (« Complet (0-79) », têtes 0+1).') }
        $line = (T "Écriture pour le lecteur cible {0} gardée en mémoire ({1}, {2} piste(s)) : une mesure de cette disquette par le lecteur {0} dans l'onglet « Qualité & alignement » pourra recaler la courbe croisée {3} → {0}.") -f $tgt, "$($p.Date)", "$n", $src
        Append-Log ($line + $knoT + $fewT + $m17)
    }
    if ($pst) {
        foreach ($l in @(Get-PatternMemLines $pst)) { Append-Log $l }
        # 12.15 rc3 (etape 12i) : ecriture sans empreinte, que la mesure ne reconnaitra pas
        $l = [string](Get-PatternNoFpLine $p $pst $src $tgt); if ($l) { Append-Log $l }
    }
    # 12.15 rc3 (etape 12i) : ecritures en attente de mesure que la limite de memoires par couple vient de retirer
    $drop = @(); if ($prev) { $drop = @(Get-PatternDropLines $p $prev $src $tgt); foreach ($q in $drop) { $l = [string](ConvertTo-PatternShown $q $tgt); Append-Log $l; Add-PatternRunNote $l } }
    $p.Remove('Same')   # etape 12u : sert aux deux tris ci-dessus (Get-TargetWriteOlder, Get-PatternDropLines), jamais garde
    if ($over.Count -gt 0) { foreach ($l in @(Get-PatternOverLines $over $tgt)) { Append-Log $l; Add-PatternRunNote $l } }
    try { Set-PatternEnd $src $tgt $drop $true } catch { }   # etape 12j : onglet « Ecriture », affichage seul
    if (-not $script:Restore) { [void](Save-Config) }
}

function Update-TargetWriteMemoryGw([int]$code, [bool]$incomplete) {
    # Fin d une commande gw write (minuteur, 600) pendant une ecriture pour un lecteur cible sans controle complet : pistes
    # « Writing Track » de la commande ajoutees a la memoire en attente ; erreur ou commande incomplete : ecriture
    # interrompue ; derniere commande de la file (WriteQueue vide) : ecriture terminee. Avec controle : rien (le controle
    # termine la memoire, 170). Commande d une autre operation (calibration, mesure sur l image) ou d une autre image
    # (derniere commande gw, GwLastArgs, sans l image de la memoire) : rien
    $p = $script:TargetWritePending
    if (-not $p -or $p.Check -or $script:Cal) { return }
    if (@($script:GwLastArgs) -notcontains ('"' + [string]$p.ImgPath + '"')) { return }
    foreach ($k in @($script:WriteTracks.Keys)) { $p.Written[[string]$k] = $true }
    if ($code -ne 0 -or $incomplete) { Complete-TargetWriteMemory $false; return }
    if ($script:WriteQueue.Count -eq 0) { Complete-TargetWriteMemory $true }
}

function Get-TargetWriteMemoryFor([string]$tgt, [string]$path = '', $tracks = $null) {
    # Memoire de la derniere ecriture pour le lecteur cible $tgt, toutes sources confondues (la plus recente) :
    # @{ Key ; Src ; Tgt ; Mem } ; $null sans elle
    # 12.15 rc2 (C5.4, D8-l) : $path, SCP de la mesure par le lecteur cible ($tracks : cle « c.h » -> metriques) : parmi
    # toutes les memoires de ce lecteur (Older compris), la plus recente dont l empreinte est retrouvee dans la mesure
    # (Test-TargetWriteSameDisk) : Disk 'same' ; sinon la plus recente, comme avant : Disk 'other' quand son empreinte
    # n est pas retrouvee (ni pistes protegees ni recalage repris d elle), '' quand on ne peut pas le dire (sans empreinte :
    # regle d avant). Rend aussi Latest (memoire la plus recente de son couple). Sans $path : comme avant, Disk ''
    # Etape 4 (reste de l etape 2) : octets du SCP lus par Get-TargetWriteScpBytes : une seule lecture du fichier pendant
    # l analyse d une mesure (Invoke-AlignAnalysis), qui appelle cette fonction jusqu a cinq fois ; resultats inchanges
    if (-not $tgt -or $null -eq $script:LastTargetWrites) { return $null }
    $best = $null; $bd = [datetime]::MinValue
    $cands = @()
    foreach ($k in @($script:LastTargetWrites.Keys)) {
        $x = Split-CrossDrive ([string]$k)
        if (-not $x -or [string]$x.Tgt -cne $tgt) { continue }
        $m = $script:LastTargetWrites[$k]
        if (-not $m) { continue }
        $d = ConvertTo-RecalDate ([string]$m.At)
        if (-not $best -or $d -gt $bd) { $best = @{ Key = [string]$k; Src = [string]$x.Src; Tgt = [string]$x.Tgt; Mem = $m; Disk = ''; Latest = $true }; $bd = $d }
        if ($path) {
            $cands += , @{ Key = [string]$k; Src = [string]$x.Src; Tgt = [string]$x.Tgt; Mem = $m; D = $d; Latest = $true }
            foreach ($o in @($m.Older)) { if ($o) { $cands += , @{ Key = [string]$k; Src = [string]$x.Src; Tgt = [string]$x.Tgt; Mem = $o; D = (ConvertTo-RecalDate ([string]$o.At)); Latest = $false } } }
        }
    }
    if (-not $best -or -not $path) { return $best }
    $fpc = @(foreach ($c in $cands) { if (@($c.Mem.Fp | Where-Object { $_ }).Count -gt 0) { $c } })
    if ($fpc.Count -eq 0) { return $best }
    $data = $null
    try { $data = Get-TargetWriteScpBytes $path } catch { return $best }
    $same = $null; $bv = ''
    foreach ($c in $fpc) {
        $v = [string](Test-TargetWriteSameDisk $c.Mem $data $tracks)
        if ([object]::ReferenceEquals($c.Mem, $best.Mem)) { $bv = $v }
        if ($v -ceq 'same' -and (-not $same -or $c.D -gt $same.D)) { $same = $c }
    }
    if ($same) { return @{ Key = [string]$same.Key; Src = [string]$same.Src; Tgt = [string]$same.Tgt; Mem = $same.Mem; Disk = 'same'; Latest = [bool]$same.Latest } }
    if ($bv -ceq 'other') { $best.Disk = 'other' }
    return $best
}

function Start-TargetWriteScpCache([string]$path) {
    # Etape 4 (reste de l etape 2) : debut de l analyse d une mesure de l onglet Qualite (Invoke-AlignAnalysis, 190) :
    # les octets du SCP de la mesure $path seront lus une fois au plus, au premier besoin (Get-TargetWriteScpBytes), et
    # gardes jusqu a Stop-TargetWriteScpCache. Reads : nombre de lectures du fichier depuis ce debut (essais)
    $script:TargetWriteScpCache = @{ On = $true; Path = $path; Data = $null; Len = [long]-1; Time = [long]-1; Reads = 0 }
}

function Stop-TargetWriteScpCache {
    # Etape 4 (reste de l etape 2) : fin de l analyse d une mesure : octets oublies, lectures directes ensuite ; Reads garde
    $c = $script:TargetWriteScpCache
    if ($c) { $c.On = $false; $c.Data = $null }
}

function Get-TargetWriteScpBytes([string]$path) {
    # Etape 4 (reste de l etape 2) : octets du SCP $path pour la reconnaissance de la disquette (Get-TargetWriteMemoryFor).
    # Pendant l analyse d une mesure de ce fichier (Start-TargetWriteScpCache) : lus une fois, puis rendus tels quels ;
    # relus si la taille ou la date du fichier ont change (jamais d octets perimes). Sinon : lecture directe, comme
    # avant. Une erreur de lecture remonte a l appelant, comme avant
    $c = $script:TargetWriteScpCache
    if (-not $c -or -not $c.On -or [string]$c.Path -cne $path) { return , ([System.IO.File]::ReadAllBytes($path)) }
    $fi = New-Object System.IO.FileInfo($path)
    $len = [long]$fi.Length; $tm = [long]$fi.LastWriteTimeUtc.Ticks
    if ($null -eq $c.Data -or [long]$c.Len -ne $len -or [long]$c.Time -ne $tm) {
        $c.Data = [System.IO.File]::ReadAllBytes($path); $c.Len = $len; $c.Time = $tm; $c.Reads = 1 + [int]$c.Reads
    }
    return , ([byte[]]$c.Data)
}

function Get-TargetReadGain([string]$drive, [string]$fam, [int]$h) {
    # Gain de l asymetrie relue par le lecteur cible : 2 x pente de la derniere mesure sur l image de ce lecteur, de cette
    # famille et de cette tete (SRelAsym fini et positif, calculs ContentCalc et CalibCalc courants ; plus recente par date,
    # puis ordre d ajout), bornee a ContentAsymSRelMin et ContentAsymSRelMax ; sans elle, AsymExpGainFallback (040).
    # Rend @{ G ; Measured }
    $best = $null; $bd = [datetime]::MinValue; $i = 0
    foreach ($r in @($script:ContentMeasures)) {
        $i++
        if ($null -eq $r -or [string]$r.Drive -cne $drive -or [string]$r.Family -ne $fam -or $null -eq $r.Head -or [int]$r.Head -ne $h) { continue }
        if ([string]$r.ContentCalc -ne [string]$script:ContentCalc -or [string]$r.Calc -ne [string]$script:CalibCalc) { continue }
        if ($null -eq $r.SRelAsym) { continue }
        $s = [double]$r.SRelAsym
        if ([double]::IsNaN($s) -or [double]::IsInfinity($s) -or $s -le 0) { continue }
        $d = Get-CurveDate $r
        if ($null -eq $best -or $d -ge $bd) { $best = $s; $bd = $d }
    }
    if ($null -eq $best) { return @{ G = [double]$script:AsymExpGainFallback; Measured = $false } }
    $s = [math]::Max([double]$script:ContentAsymSRelMin, [math]::Min([double]$script:ContentAsymSRelMax, [double]$best))
    return @{ G = 2 * $s; Measured = $true }
}

function Get-TargetWriteTracks($wm, $tracks) {
    # Pistes de la mesure $tracks (cle « c.h » -> metriques) qui portent l ecriture gardee en memoire $wm
    # (Get-TargetWriteMemoryFor), pour ses pistes protegees et adaptees (Get-TargetWriteProt, Get-TargetWriteMix) ; $null :
    # mesure non rapprochee. 12.15 (etape 12q) : disquette reconnue et liste des pistes ecrites connue (Wrote) : les pistes
    # ecrites mesurees, quelle que soit l etendue de la mesure ; sinon, comme avant, toute la mesure, si elle compte autant
    # de pistes que l ecriture. Meme famille exigee dans les deux cas
    $mem = $wm.Mem; $t = $tracks
    if ([string]$wm.Disk -ceq 'same' -and [string]$mem.Wrote) {
        $w = ConvertFrom-TrackSpans ([string]$mem.Wrote); $t = @{}
        foreach ($k in @($tracks.Keys)) { if ($w.ContainsKey([string]$k)) { $t[[string]$k] = $tracks[$k] } }
    } elseif (@($tracks.Keys).Count -ne [int]$mem.Tracks) { return $null }
    if ([string](Get-TargetReadFamily $t).Fam -ne [string]$mem.Fam) { return $null }
    return $t
}

function Get-TargetWriteProt([string]$drive, $tracks, [string]$path = '') {
    # 12.13 (version finale) : pistes protegees contre la copie de l image IPF de la derniere ecriture gardee en memoire
    # pour le lecteur cible $drive (Get-TargetWriteMemoryFor ; Prot, New-TargetWriteMemory), que la mesure de qualite par
    # ce lecteur ne juge pas (Invoke-AlignAnalysis, 190) : seulement quand la mesure $tracks (cle 'cylindre.tete' ->
    # metriques, Get-TrackMetrics) est rapprochee de cette ecriture (Get-TargetWriteTracks : disquette reconnue, ou autant
    # de pistes que l ecriture ; meme famille). Rend @{ Prot = @{ 'c.h' = $true } ; Image ; Date } ; $null sinon
    # (aucune memoire pour ce lecteur, ecriture sans piste protegee, mesure d une autre etendue ou d une autre famille)
    # 12.15 rc2 (D8-l) : $path, SCP de la mesure : memoire de la disquette reconnue, aucune si l empreinte de la plus
    # recente n est pas retrouvee (Get-TargetWriteMemoryFor)
    if (-not $tracks) { return $null }
    $wm = Get-TargetWriteMemoryFor $drive $path $tracks
    if (-not $wm -or -not $wm.Mem -or [string]$wm.Disk -ceq 'other') { return $null }
    $mem = $wm.Mem
    $pk = @(@($mem.Prot) | Where-Object { $_ } | ForEach-Object { [string]$_ })
    if ($pk.Count -eq 0) { return $null }
    $wt = Get-TargetWriteTracks $wm $tracks
    if ($null -eq $wt) { return $null }
    $ks = @{}
    foreach ($k in $pk) { if ($wt.ContainsKey($k)) { $ks[$k] = $true } }
    if ($ks.Count -eq 0) { return $null }
    return @{ Prot = $ks; Image = [string]$mem.Image; Date = [string]$mem.Date }
}

function Get-TargetWriteUnwritten([string]$drive, $tracks, [string]$path) {
    # 12.15 (etape 12r) : pistes de la mesure $tracks (cle « c.h » -> metriques) par le lecteur cible $drive que l ecriture
    # gardee en memoire n a pas ecrites (piste vide de l image, ou hors des pistes choisies) : la mesure ne les juge pas
    # (Invoke-AlignAnalysis, 190). Seulement une disquette reconnue par son empreinte dans $path ('same') et une memoire
    # avec la liste des pistes ecrites (Wrote). Rend @{ Keys = @{ 'c.h' = $true } ; Image ; Date } ; $null sinon, ou sans
    # piste de ce genre. Reecriture d une partie d une disquette deja ecrite : ses autres pistes viennent de l ecriture d avant,
    # la mesure les juge : rien n est ecarte quand plus d un quart des pistes mesurees n ont pas ete ecrites, ni une piste qu une
    # autre memoire de la meme disquette (Older compris) dit ecrite ; rien non plus si cette memoire n a pas de liste
    if (-not $tracks -or -not $path) { return $null }
    $wm = Get-TargetWriteMemoryFor $drive $path $tracks
    if (-not $wm -or -not $wm.Mem -or [string]$wm.Disk -cne 'same') { return $null }
    $w = ConvertFrom-TrackSpans ([string]$wm.Mem.Wrote)
    if ($w.Count -eq 0) { return $null }
    $ks = @{}
    foreach ($k in @($tracks.Keys)) { if (-not $w.ContainsKey([string]$k)) { $ks[[string]$k] = $true } }
    if ($ks.Count -eq 0 -or $ks.Count * 4 -gt @($tracks.Keys).Count) { return $null }
    $data = Get-TargetWriteScpBytes $path
    foreach ($k in @($script:LastTargetWrites.Keys)) {
        $x = Split-CrossDrive ([string]$k); if (-not $x -or [string]$x.Tgt -cne $drive) { continue }
        foreach ($m in @(@($script:LastTargetWrites[$k]) + @($script:LastTargetWrites[$k].Older))) {
            if (-not $m -or [object]::ReferenceEquals($m, $wm.Mem) -or [string](Test-TargetWriteSameDisk $m $data $tracks) -cne 'same') { continue }
            $o = ConvertFrom-TrackSpans ([string]$m.Wrote); if ($o.Count -eq 0) { return $null }
            foreach ($q in @($ks.Keys)) { if ($o.ContainsKey($q)) { $ks.Remove($q) } }
        }
    }
    if ($ks.Count -eq 0) { return $null }
    return @{ Keys = $ks; Image = [string]$wm.Mem.Image; Date = [string]$wm.Mem.Date }
}

function Get-TargetWriteMix([string]$drive, $tracks, [string]$path = '') {
    # 12.14 : pistes dont la precompensation a ete adaptee a leur longueur (Mix, New-TargetWriteMemory) dans la derniere
    # ecriture gardee en memoire pour le lecteur cible $drive, presentes dans la mesure $tracks (cle 'cylindre.tete' ->
    # metriques) : @{ 'c.h' = $true }, aux conditions de Get-TargetWriteProt (Get-TargetWriteTracks) ; table vide sinon.
    # Pour l avis d une mesure jugee pour le lecteur cible (Get-TargetMeasureWarn, 190)
    # 12.15 rc2 (D8-l) : $path comme Get-TargetWriteProt
    $ks = @{}
    if (-not $tracks) { return $ks }
    $wm = Get-TargetWriteMemoryFor $drive $path $tracks
    if (-not $wm -or -not $wm.Mem -or [string]$wm.Disk -ceq 'other') { return $ks }
    $mem = $wm.Mem
    $mk = @(@($mem.Mix) | Where-Object { $_ } | ForEach-Object { [string]$_ })
    if ($mk.Count -eq 0) { return $ks }
    $wt = Get-TargetWriteTracks $wm $tracks
    if ($null -eq $wt) { return $ks }
    foreach ($k in $mk) { if ($wt.ContainsKey($k)) { $ks[$k] = $true } }
    return $ks
}

function Get-TargetReadFamily($tracks) {
    # Famille d une relecture d apres la cellule mediane de ses pistes lisibles : sous 1 500 ns, haute densite ; sous
    # PrecompThresholdNs, long track ; sinon standard. Rend @{ Fam ; Cell }
    # 12.14 : sans les pistes sans signal (cle NoSignal, Get-TrackMetrics, 190) : leur cellule est celle du bruit
    $cs = @(foreach ($k in @($tracks.Keys)) { $m = $tracks[$k]; if ($m -and -not $m.Bad -and -not $m.NoSignal -and [double]$m.Cell -gt 0) { [double]$m.Cell } })
    if ($cs.Count -eq 0) { return @{ Fam = ''; Cell = 0.0 } }
    $c = [double](Get-Median $cs)
    $f = if ($c -lt 1500) { 'hd' } elseif ($c -lt [double]$script:PrecompThresholdNs) { 'long' } else { 'std' }
    return @{ Fam = $f; Cell = $c }
}

function Get-ReadOffsetMem([string]$drive, [string]$path, $tracks) {
    # Etape 4 (reste de l etape 2) : memoire d ecriture a laquelle la mesure $path ($tracks : cle « c.h » -> metriques) par
    # le lecteur $drive est rapprochee pour le decalage corrigible (Get-ReadOffset) : seulement celle de la disquette
    # reconnue par son empreinte (Get-TargetWriteMemoryFor, Disk 'same') ; $null sinon (aucune memoire, autre disquette,
    # empreinte absente ou illisible)
    if (-not $drive -or -not $path) { return $null }
    $wm = Get-TargetWriteMemoryFor $drive $path $tracks
    if ($wm -and $wm.Mem -and [string]$wm.Disk -ceq 'same') { return $wm.Mem }
    return $null
}

function Get-ReadOffset($tracks, [string]$drive, $skip = $null, $mem = $null) {
    # 12.15 rc2 (C5.3) : decalage de precompensation corrigible lu sur une mesure de l onglet Qualite par le lecteur
    # $drive, par tete physique : mediane de e(c) = (ecart 3T + ecart 4T) x cellule / g (g : Get-TargetReadGain de ce
    # lecteur, de la famille de la mesure et de cette tete), sur les memes pistes que l estimation d une relecture
    # (Get-TargetRecalReadback) : SAINES (niveau 0, ni illisibles ni faibles), sans erreur par tour, rapports et cellule
    # mesures, hors $skip (cles « c.h » : pistes protegees d un IPF, pistes a precompensation adaptee a leur longueur).
    # Meme signe : + = precompensation trop forte. A part de la forme (asymetrie, score), qu il ne change pas. Rend
    # @{ Fam ; H = @{ 0 ; 1 -> @{ N ; Med ($null sans piste) ; G (gain de lecture) ; GMeasured } } }
    # Etape 4 (reste de l etape 2) : $mem, memoire de l ecriture de la disquette reconnue (Get-ReadOffsetMem) : pistes des
    # zones de cette ecriture comptees comme les compte le recalage (Get-TargetRecalReadback) : correction connue (ZoneDz,
    # Get-TargetWriteZoneDz) retiree ; zone sans correction connue (correction de tete entiere, zone non gardee : cylindre
    # de Zones sans ZoneDz) ecartee. Par tete aussi NZ (pistes de zone comptees, correction retiree) et NX (pistes de zone
    # ecartees) ; MemDate : date de l ecriture ('' sans $mem). Sans $mem : comme avant (pistes des zones telles quelles)
    $r = @{ Fam = ''; MemDate = ''; H = @{ 0 = @{ N = 0; Med = $null; G = 0.0; GMeasured = $false; NZ = 0; NX = 0 }; 1 = @{ N = 0; Med = $null; G = 0.0; GMeasured = $false; NZ = 0; NX = 0 } } }
    if ($mem) { $r.MemDate = [string]$mem.Date }
    if (-not $tracks) { return $r }
    $rf = Get-TargetReadFamily $tracks
    $r.Fam = [string]$rf.Fam
    if (-not $r.Fam) { return $r }
    foreach ($h in 0, 1) {
        $gn = Get-TargetReadGain $drive $r.Fam $h
        $g = [double]$gn.G; $r.H[$h].G = $g; $r.H[$h].GMeasured = [bool]$gn.Measured   # cloture de l etape 2 (C5.8 n 59)
        if (-not ($g -gt 0)) { continue }
        $zs = @{}; $zd = @{}
        $hm = $null; if ($mem -and $mem.H) { $hm = $mem.H["$h"] }
        if ($hm) {
            foreach ($c in @($hm.Zones)) { if ($null -ne $c) { $zs[[int]$c] = $true } }
            if ($hm.ZoneDz) { foreach ($q in @($hm.ZoneDz.Keys)) { $zd[[int]$q] = [double]$hm.ZoneDz[$q] } }
        }
        $es = New-Object System.Collections.Generic.List[double]
        foreach ($k in @($tracks.Keys)) {
            $pp = @(([string]$k) -split '\.')
            if ($pp.Count -ne 2 -or [int]$pp[1] -ne $h) { continue }
            $m = $tracks[$k]
            if (($skip -and $skip.ContainsKey([string]$k)) -or -not $m -or $m.Bad -or [int]$m.Level -ne 0 -or $m.Weak -or [double]$m.Ooc -ne 0) { continue }
            $d3 = [double]$m.R3 - 1.5; $d4 = [double]$m.R4 - 2.0; $cell = [double]$m.Cell
            if ([double]::IsNaN($d3) -or [double]::IsNaN($d4) -or -not ($cell -gt 0)) { continue }
            $cz = [int]$pp[0]
            if ($zs.ContainsKey($cz) -and -not $zd.ContainsKey($cz)) { $r.H[$h].NX++; continue }
            $ev = ($d3 + $d4) * $cell / $g
            if ($zs.ContainsKey($cz)) { $ev -= [double]$zd[$cz]; $r.H[$h].NZ++ }
            $es.Add($ev)
        }
        $r.H[$h].N = $es.Count
        if ($es.Count -gt 0) { $r.H[$h].Med = [double](Get-Median $es.ToArray()) }
    }
    return $r
}

function Get-ReadGainText($off) {
    # 12.15 rc2 (C5.8 n 59) : gain de lecture de chaque tete ($off : Get-ReadOffset, G et GMeasured), au centieme, et son
    # origine : derniere mesure sur l image de ce lecteur (Get-TargetReadGain) ou valeur par defaut (AsymExpGainFallback) ;
    # tete sans gain : « - » ; '' sans famille. Ligne « Gain de lecture » de l en-tete de l export de l onglet Qualite
    if (-not $off -or -not $off.H -or -not [string]$off.Fam) { return '' }
    $parts = @()
    foreach ($h in 0, 1) {
        $e = $off.H[$h]
        if (-not $e -or -not ([double]$e.G -gt 0)) { $parts += ((T 'tête {0} : -') -f "$h"); continue }
        $src = if ($e.GMeasured) { (T "d'après la mesure sur l'image") } else { (T 'valeur par défaut') }
        $parts += ((T 'tête {0} : {1} ({2})') -f "$h", (Format-UiNum ([double]$e.G) '0.00'), $src)
    }
    return ($parts -join (T ' ; '))
}

function Get-ReadOffsetText($off) {
    # 12.15 rc2 (C5.3) : phrase du decalage corrigible ($off : Get-ReadOffset), au dixieme de ns signe ; tete sans piste
    # retenue : « non mesuré » ; '' quand aucune tete n en a
    # Etape 4 (reste de l etape 2) : mesure rapprochee de l ecriture de la disquette reconnue (Get-ReadOffset avec $mem) :
    # phrase qui dit les pistes des zones de cette ecriture comptees, correction retiree (NZ), ou ecartees (NX), comme
    # pour le recalage ; rien sans elles
    if (-not $off -or -not $off.H) { return '' }
    $sg = '+0.0;-0.0;0.0'
    $v0 = $off.H[0].Med; $v1 = $off.H[1].Med
    if ($null -eq $v0 -and $null -eq $v1) { return '' }
    $a = if ($null -ne $v0) { Format-UiNum ([double]$v0) $sg } else { '' }
    $b = if ($null -ne $v1) { Format-UiNum ([double]$v1) $sg } else { '' }
    if ($null -eq $v0) { $t = ((T 'Décalage corrigible : tête 0 non mesuré, tête 1 {0} ns (signe + : précompensation trop forte).') -f $b) }
    elseif ($null -eq $v1) { $t = ((T 'Décalage corrigible : tête 0 {0} ns, tête 1 non mesuré (signe + : précompensation trop forte).') -f $a) }
    else { $t = ((T 'Décalage corrigible : tête 0 {0} ns, tête 1 {1} ns (signe + : précompensation trop forte).') -f $a, $b) }
    $nz = 0; $nx = 0
    foreach ($h in 0, 1) { $e = $off.H[$h]; if ($e) { $nz += [int]$e.NZ; $nx += [int]$e.NX } }
    $parts = @()
    if ($nz -gt 0) { $parts += ((T '{0} piste(s) des zones corrigées, leur correction retirée') -f "$nz") }
    if ($nx -gt 0) { $parts += ((T "{0} piste(s) d'une correction de tête entière ou d'une zone non gardée écartée(s)") -f "$nx") }
    if ($parts.Count -gt 0) { $t += ' ' + ((T 'Disquette reconnue (écriture du {0}), pistes comptées comme pour le recalage : {1}.') -f [string]$off.MemDate, ($parts -join (T ' ; '))) }
    return $t
}

function Get-TargetMeasurePlan([string]$drive, $tracks, $brand = $null) {
    # 12.12 rc12 (demande de l utilisateur du 30/11/2026 : un test de qualite a part, fait par le lecteur qui ecrit, ne
    # tenait pas compte de la relecture par le lecteur cible) : mesure de l onglet Qualite par le lecteur $drive, jugee pour
    # son lecteur cible (Get-TargetDrive, 140 : « La disquette sera lue par ») : asymetrie qu une ecriture lente de
    # l application pour le lecteur cible, sans mesure de la disquette, montrerait aujourd hui au lecteur qui mesure. Memes
    # fonctions et memes regles que l ecriture (Get-TargetTransferPlan, 140) : courbe propre du lecteur (Sp, par tete si
    # elle est a jour) mise a l echelle par le facteur de la marque ($brand ; $null : derniere marque choisie, Get-DriveK ;
    # sans mesure de la marque : 1), courbe croisee (X), recalage du lecteur cible (Get-TargetRecalPlan), regle unique
    # (Get-TargetTransferSpec). Excess, par tete physique (courbe ecrite - D, ns par cylindre), et Gain (2 x pente de la
    # marque, sinon le repli, Get-AsymExpGain), comme Rep.AsymExcess et Rep.AsymGain d une ecriture (Start-ImageWrite).
    # Famille d apres la cellule mediane des pistes mesurees ($tracks : cle 'cylindre.tete' -> metriques,
    # Get-TargetReadFamily). Rend @{ On ; Why ; Tgt ; Src ; Fam ; Cell ; Excess = @{ 0 ; 1 } ; Gain = @{ 0 ; 1 } ;
    # K, KSrc = @{ 0 ; 1 } ; Brand ; Text (ligne de journal) }. On faux : aucun lecteur cible (Why vide), ou Why :
    # disquette haute densite ou sans piste lisible, aucune courbe croisee, aucune courbe propre (une ecriture ecrirait la
    # courbe croisee telle quelle, sans asymetrie attendue). Le facteur de la disquette mesuree n est pas connu : l avis
    # en tient compte (Get-TargetMeasureWarn, 190)
    $r = @{ On = $false; Why = ''; Tgt = ''; Src = $drive; Fam = ''; Cell = 0.0; Excess = @{}; Gain = @{}; K = @{ 0 = 1.0; 1 = 1.0 }; KSrc = @{ 0 = 'defaut'; 1 = 'defaut' }; Brand = ''; Text = '' }
    $tgt = Get-TargetDrive $drive
    if (-not $tgt) { return $r }
    $r.Tgt = $tgt
    $rf = Get-TargetReadFamily $tracks
    $r.Fam = [string]$rf.Fam; $r.Cell = [double]$rf.Cell
    if (@('std', 'long') -notcontains $r.Fam) {
        $r.Why = if ($r.Fam) { (T "disquette haute densité (cellule médiane {0} ns) : la calibration croisée n'existe qu'en double densité") -f (Format-UiNum $r.Cell '0') } else { (T 'aucune piste lisible') }
        return $r
    }
    $xc = @(Get-TargetCurves $r.Fam $true $drive $tgt)
    if ($xc.Count -eq 0) { $r.Why = (T 'aucune courbe croisée {0} → {1} pour la famille {2}') -f "$drive", "$tgt", (Get-CalibFamilyName $r.Fam); return $r }
    # Tableau protege par la virgule : pas de @() autour de l appel
    $own = Get-DriveFamilyCurves $drive $r.Fam $true
    if (@($own).Count -eq 0) { $r.Why = (T "aucune courbe du lecteur {0} pour la famille {1} : une écriture pour le lecteur {2} écrirait la courbe croisée telle quelle, sans asymétrie attendue") -f "$drive", (Get-CalibFamilyName $r.Fam), "$tgt"; return $r }
    # Borne de la courbe ecrite : celle de Get-WriteFactorPlan (long track en reglage automatique : CalHardMaxNs)
    $hard = [int]$script:CalHardNsUser; if ($hard -le 0) { $hard = [int]$script:CalHardNs }
    if ([bool]$script:CalHardAuto -and $r.Fam -eq 'long') { $hard = [int]$script:CalHardMaxNs }
    $br = if ($null -eq $brand) { [string]$script:LevelBrand } else { [string]$brand }
    $r.Brand = $br
    # Facteur de la disquette comme une ecriture « Ecrire sans mesure » (Get-WriteFactorPlan sans $next) : Get-DriveK de la
    # marque, ramene a [0 ; ContentFMax] ; pente de la marque quand son facteur vient de l asymetrie
    $wf = @{ Apply = $true; Hard = $hard; F0 = 1.0; F1 = 1.0; K = @{}; Src = @{}; SRel = @{ 0 = $null; 1 = $null }; Brand = $br }   # 12.15 rc2 (C5.7) : Brand
    $st = @{}
    foreach ($h in 0, 1) {
        $dk = Get-DriveK $drive $r.Fam $h $br
        $k = [double]$dk.K
        $fv = [double](Limit-WriteFactor $k ([double]$script:ContentFMax)).F
        if ($h -eq 0) { $wf.F0 = $fv } else { $wf.F1 = $fv }
        $wf.K[$h] = $k; $wf.Src[$h] = [string]$dk.Src
        $r.K[$h] = $k; $r.KSrc[$h] = [string]$dk.Src
        if ([string]$dk.Src -eq 'lecteur' -and $null -ne $dk.SRel -and [double]$dk.SRel -gt 0) { $wf.SRel[$h] = [double]$dk.SRel }
        $st[$h] = Get-WriteFactorSrcText $drive $r.Fam $h $k ([string]$dk.Src) $br
    }
    $rc = Get-TargetRecalPlan @{ Src = $drive; Tgt = $tgt; Fam = $r.Fam } $wf $xc $true
    $ol = @($own)
    foreach ($h in 0, 1) {
        $base = [string]$ol[$(if ($h -eq 0) { 0 } else { $ol.Count - 1 })].Spec
        $fv = if ($h -eq 0) { [double]$wf.F0 } else { [double]$wf.F1 }
        $d = ConvertTo-ScaledSpec $base $fv $hard
        $t = Get-TargetTransferSpec $d $base ([string]$xc[$(if ($h -eq 0) { 0 } else { $xc.Count - 1 })].Spec) 0 $hard ([double]$rc.O[$h]) $base $fv $hard
        $r.Excess[$h] = @($t.Excess)
        $r.Gain[$h] = [double](Get-AsymExpGain $(if ($null -ne $wf.SRel[$h]) { 2 * [double]$wf.SRel[$h] } else { [double]::NaN }))
    }
    $r.On = $true
    $r.Text = (T "Mesure jugée pour une lecture par le lecteur cible {0} : asymétrie attendue d'une écriture lente de l'application pour lui, par le lecteur {1} et sans mesure de la disquette, marque « {2} » : tête 0 × {3} ({4}) ; tête 1 × {5} ({6}). Le facteur de la disquette mesurée n'est pas connu.") -f "$tgt", "$drive", (Format-ContentBrand $br), (Format-UiNum ([double]$wf.F0) '0.00'), "$($st[0])", (Format-UiNum ([double]$wf.F1) '0.00'), "$($st[1])"
    if ($rc.Text) { $rt = [string]$rc.Text; $r.Text += ' ' + $rt.Substring(0, 1).ToUpper() + $rt.Substring(1) + '.' }
    return $r
}

function Get-TargetRecalReadback($mem, $tracks, [int]$health, $at, [string]$drive, [string]$tgt, [string]$src = '') {
    # Relecture par le lecteur cible d une disquette ecrite pour lui, jugee par la regle R17 sans rien changer. $mem :
    # memoire de l ecriture (New-TargetWriteMemory) ; $tracks : cle 'cylindre.tete' -> metriques de la mesure (Get-TrackMetrics,
    # 190 : Level, Bad, Weak, Ooc, R3, R4, Cell) ; $health : etat du support de la mesure (0 : « SUPPORT SAIN ») ; $at : heure
    # de la mesure ; $drive : lecteur qui a relu ; $tgt : lecteur cible de l ecriture (cle de la memoire,
    # Get-TargetWriteMemoryFor : la memoire ne porte pas les lecteurs). Refus de toute la relecture (Why, codes et textes) : aucune memoire ou
    # autre lecteur que le lecteur cible (1) ; relecture pas « SUPPORT SAIN », une piste illisible, marginale, en erreur ou
    # instable suffit (2) ; nombre de pistes, tetes ou famille autres que ceux de l ecriture, ou relecture anterieure a
    # l ecriture (3) ; controle de l ecriture « eloigne de l attendu » (6). Par tete logique ecrite (Heads) : pistes retenues
    # SAINES, sans erreur par tour, hors cylindres des zones R16, cellule et rapports mesures ; refus de la tete : facteur k
    # non mesure sur la disquette elle-meme (5 ; version finale : origine 'lecteur', 'defaut' ou inconnue, ecriture rapide
    # dont une tete n est pas 'mesure' : Get-TargetWriteKLearnWhy), moins de TargetRecalMinTracks pistes retenues ou moins
    # de TargetRecalMinBlocks blocs de 10 cylindres a TargetRecalBlockTracks pistes (4), |mediane de e| au-dela de TargetRecalMaxGapNs (7). e(c) = (ecart 3T + ecart 4T)
    # x cellule / g (Get-TargetReadGain : g de la tete qui relit) ; Est = recalage applique a cette ecriture (O, ns entiers)
    # - mediane de e : estimation absolue, l ecriture portant deja son recalage. La confirmation de l utilisateur (8) est
    # demandee par Invoke-TargetRecalOffer. Rend @{ Ok (aucun refus global et une tete retenue) ; Why ; Fam ; Cell ;
    # Heads = @{ '0' ; '1' -> @{ Ok ; Why ; N ; Blocks ; Med ; Est ; G ; GMeasured ; Phys ; O } } }
    # Relecture de la rc8 : $src, lecteur qui a ecrit (Invoke-TargetRecalOffer) : refus aussi d une tete dont la courbe
    # croisee employee par l ecriture (XKey, a defaut la courbe par tete puis la commune ; XDate) n est plus celle du magasin,
    # ou dont le calcul de calibration a change depuis l ecriture : le recalage appris ne vaudrait que pour l ancienne courbe
    # (Test-TargetRecalValid) et la fenetre annoncerait un effet qu il n aurait pas. $src vide : pas de ce controle
    # 12.14 (version finale) : la mesure ne compte pas le trou du raccord d ecriture d un duplicateur pres de l index
    # (Read-ScpFile -IdxJoin, 190 ; ScpIdxJoin*, 040) : un tel trou ne rend plus la relecture « pas SUPPORT SAIN »
    # 12.15 (etape 12q) : memoire avec la liste des pistes ecrites (Get-TargetReadCover) et mesure sur d autres pistes : la
    # mesure doit contenir les pistes ecrites des cylindres 0 a 79, et seules celles-la sont jugees (etat du support, famille,
    # estimation) ; $health, qui vient de toute la mesure, ne compte pas. Memes pistes, ou memoire sans liste : comme avant
    $r = @{ Ok = $false; Why = New-Object System.Collections.Generic.List[object]; Fam = ''; Cell = 0.0; Heads = @{} }
    if (-not $mem) { $r.Why.Add(@{ Code = 'nomem'; Text = ((T 'aucune écriture pour le lecteur cible {0} en mémoire') -f $drive) }); return $r }
    if ($tgt -cne $drive) { $r.Why.Add(@{ Code = 'notarget'; Text = ((T "lecteur {0} : ce n'est pas le lecteur cible de l'écriture ({1})") -f $drive, $tgt) }) }
    $keys = @($tracks.Keys | ForEach-Object { [string]$_ })
    $cv = Get-TargetReadCover $mem $keys
    $part = [bool]($cv -and -not $cv.Same -and -not ($cv.Plain -and $cv.Miss.Count -gt 0))
    if ($part) {
        $jt = @{}; foreach ($k in $keys) { if ($cv.Use.ContainsKey($k)) { $jt[$k] = $tracks[$k] } }
        $tracks = $jt; $keys = @($jt.Keys | ForEach-Object { [string]$_ }); $health = 0
    }
    # 12.13 (version finale) : pistes protegees contre la copie de l image IPF ecrite (Prot, New-TargetWriteMemory) : ni
    # dans le refus de la relecture ni dans l estimation (leurs intervalles voulus ne disent rien de l ecriture)
    $pt = @{}; foreach ($pk in @($mem.Prot)) { if ($pk) { $pt[[string]$pk] = $true } }
    # 12.14 : pistes dont la precompensation a ete adaptee a leur longueur (Mix, New-TargetWriteMemory) : hors de
    # l estimation seulement (elles ne portent pas la courbe croisee de la famille de l image) ; leur etat compte
    # toujours pour « SUPPORT SAIN »
    $mxk = @{}; foreach ($pk in @($mem.Mix)) { if ($pk) { $mxk[[string]$pk] = $true } }
    $bad = @($keys | Where-Object { $m = $tracks[$_]; -not $pt.ContainsKey([string]$_) -and (-not $m -or $m.Bad -or [int]$m.Level -ne 0 -or $m.Weak -or ($part -and $m.NoSignal)) })
    if ($health -ne 0 -or $bad.Count -gt 0) {
        # 12.14 : pistes relues sans signal (cle NoSignal, Get-TrackMetrics, 190) nommees a part : ni illisibles ni en
        # erreur au sens de l etat ; le refus ne change pas (sur une disquette ecrite pour ce lecteur, c est un defaut)
        $nsb = @($bad | Where-Object { $m = $tracks[$_]; $m -and -not $m.Bad -and $m.NoSignal })
        $oth = @($bad | Where-Object { $nsb -notcontains $_ })
        $bl = if ($oth.Count -gt 0) { Format-TrackList (Sort-TrackKeys $oth) } else { '-' }
        if ($nsb.Count -gt 0 -and $oth.Count -gt 0) {
            $r.Why.Add(@{ Code = 'health'; Text = ((T "la relecture n'est pas « SUPPORT SAIN » (piste(s) relue(s) sans signal : {0} ; piste(s) illisible(s), marginale(s), en erreur ou instable(s) : {1})") -f (Format-TrackList (Sort-TrackKeys $nsb)), $bl) })
        } elseif ($nsb.Count -gt 0) {
            $r.Why.Add(@{ Code = 'health'; Text = ((T "la relecture n'est pas « SUPPORT SAIN » (piste(s) relue(s) sans signal : {0})") -f (Format-TrackList (Sort-TrackKeys $nsb))) })
        } else {
            $r.Why.Add(@{ Code = 'health'; Text = ((T "la relecture n'est pas « SUPPORT SAIN » (piste(s) illisible(s), marginale(s), en erreur ou instable(s) : {0})") -f $bl) })
        }
    }
    if ($part) {
        if ($cv.Miss.Count -gt 0) { $r.Why.Add(@{ Code = 'tracks'; Text = ((T "la mesure ne contient pas {0} piste(s) écrite(s) ({1}) : mesurez « Complet (0-79) », têtes 0+1") -f "$($cv.Miss.Count)", (Format-TrackList $cv.Miss)) }) }
    } elseif ($keys.Count -ne [int]$mem.Tracks -and (Test-TargetWriteBeyond $mem)) {
        $r.Why.Add(@{ Code = 'tracks'; Text = ((T "{0} piste(s) relue(s), l'écriture en a écrit {1}, au-delà du cylindre 79, avec une version précédente : réécrivez la disquette avec cette version, puis mesurez « Complet (0-79) », têtes 0+1") -f "$($keys.Count)", "$([int]$mem.Tracks)") })
    } elseif ($keys.Count -ne [int]$mem.Tracks -and (Test-TargetWriteVague $mem)) {
        $r.Why.Add(@{ Code = 'tracks'; Text = ((T "{0} piste(s) relue(s), l'écriture en a écrit {1}, mais Studio n'a pas gardé lesquelles : si vous aviez choisi à l'écriture une partie des cylindres 0 à 79, mesurez ces mêmes cylindres et les mêmes têtes ; sinon (image à pistes vides ou au-delà du cylindre 79, par exemple), réécrivez la disquette avec cette version, puis mesurez « Complet (0-79) », têtes 0+1") -f "$($keys.Count)", "$([int]$mem.Tracks)") })
    } elseif ($keys.Count -ne [int]$mem.Tracks -or ($cv -and $cv.Miss.Count -gt 0)) { $r.Why.Add(@{ Code = 'tracks'; Text = ((T "{0} piste(s) relue(s), l'écriture en a écrit {1} : mesurez les mêmes cylindres et les mêmes têtes") -f "$($keys.Count)", "$([int]$mem.Tracks)") }) }
    $rh = @($keys | ForEach-Object { [int](@($_ -split '\.')[1]) } | Sort-Object -Unique)
    $wh = @(@($mem.Heads) | ForEach-Object { [int]$_ } | Sort-Object -Unique)
    if (-not $part -and ($rh -join '+') -ne ($wh -join '+')) { $r.Why.Add(@{ Code = 'heads'; Text = ((T 'têtes relues {0}, têtes écrites {1}') -f $(if ($rh.Count) { $rh -join '+' } else { '-' }), ($wh -join '+')) }) }
    $rf = Get-TargetReadFamily $tracks
    $r.Fam = [string]$rf.Fam; $r.Cell = [double]$rf.Cell
    if ($r.Fam -ne [string]$mem.Fam) { $r.Why.Add(@{ Code = 'family'; Text = ((T "famille de la relecture : {0} (cellule médiane {1} ns), celle de l'écriture : {2}") -f $(if ($r.Fam) { Get-CalibFamilyName $r.Fam } else { '-' }), (Format-UiNum $r.Cell '0'), (Get-CalibFamilyName ([string]$mem.Fam))) }) }
    $wd = ConvertTo-RecalDate ([string]$mem.At)
    if ($null -ne $at -and $wd -ne [datetime]::MinValue -and ([datetime]$at) -lt $wd) { $r.Why.Add(@{ Code = 'before'; Text = ((T "relecture antérieure à l'écriture du {0}") -f "$($mem.Date)") }) }
    if ([string]$mem.Verdict -eq 'off') { $r.Why.Add(@{ Code = 'verdict'; Text = (T "le contrôle de cette écriture a jugé l'asymétrie « éloignée de l'attendu »") }) }
    $nMin = [int]$script:TargetRecalMinTracks; $bMin = [int]$script:TargetRecalMinBlocks; $bTr = [int]$script:TargetRecalBlockTracks; $gMax = [double]$script:TargetRecalMaxGapNs
    $nOk = 0
    foreach ($lh in $wh) {
        $hm = $mem.H["$lh"]
        $o = @{ Ok = $false; Why = New-Object System.Collections.Generic.List[string]; N = 0; Blocks = 0; Med = $null; Est = $null; G = 0.0; GMeasured = $false; Phys = $lh; O = 0; NZ = 0 }
        if ($hm) { $o.Phys = [int]$hm.Phys; $o.O = [int]$hm.O }
        $zs = @{}; if ($hm) { foreach ($c in @($hm.Zones)) { $zs[[int]$c] = $true } }
        # 12.15 rc2 (C5.1) : cylindres des zones gardees dont la correction ecrite est connue (ZoneDz, Get-TargetWriteZoneDz) :
        # comptes, correction retiree. SIGNE, tire du code : une piste de zone est ecrite avec W + Dz (170, Get-WriteZoneSpec :
        # W'(c) = W(c) + Dz), W etant la courbe ecrite hors zone (recalage O compris) ; e = (ecart 3T + ecart 4T) x cellule / g
        # croit avec la precompensation ecrite (e > 0 : trop de precompensation, Get-TargetRecalHeadText ; 170,
        # Get-WriteZoneScan : Dz = -F x E0, un ecart positif corrige en baissant W) ; la piste de zone relit donc e + Dz,
        # et l echantillon comparable aux autres pistes est e - Dz. Memoire sans ZoneDz (version anterieure) : exclus comme avant
        $zd = @{}; if ($hm -and $hm.ZoneDz) { foreach ($q in @($hm.ZoneDz.Keys)) { $zd[[int]$q] = [double]$hm.ZoneDz[$q] } }
        $o.NZ = 0
        $gn = Get-TargetReadGain $drive ([string]$mem.Fam) $lh
        $o.G = [double]$gn.G; $o.GMeasured = [bool]$gn.Measured
        $es = New-Object System.Collections.Generic.List[double]; $blk = @{}
        foreach ($k in $keys) {
            $pp = @($k -split '\.')
            if ($pp.Count -ne 2 -or [int]$pp[1] -ne $lh) { continue }
            $c = [int]$pp[0]; $m = $tracks[$k]
            if ($pt.ContainsKey($k) -or $mxk.ContainsKey($k) -or -not $m -or $m.Bad -or [int]$m.Level -ne 0 -or $m.Weak -or [double]$m.Ooc -ne 0 -or ($zs.ContainsKey($c) -and -not $zd.ContainsKey($c))) { continue }
            $d3 = [double]$m.R3 - 1.5; $d4 = [double]$m.R4 - 2.0; $cell = [double]$m.Cell
            if ([double]::IsNaN($d3) -or [double]::IsNaN($d4) -or -not ($cell -gt 0)) { continue }
            $ev = ($d3 + $d4) * $cell / $o.G
            if ($zs.ContainsKey($c)) { $ev -= [double]$zd[$c]; $o.NZ++ }
            $es.Add($ev)
            $b = [int][math]::Floor($c / 10); $blk[$b] = 1 + $(if ($blk.ContainsKey($b)) { [int]$blk[$b] } else { 0 })
        }
        $o.N = $es.Count
        $o.Blocks = @($blk.Keys | Where-Object { [int]$blk[$_] -ge $bTr }).Count
        if ($es.Count -gt 0) { $o.Med = [double](Get-Median $es.ToArray()); $o.Est = [double]$o.O - [double]$o.Med }
        # Version finale (mesure obligatoire) : facteur de cette tete mesure sur la disquette elle-meme, sinon la raison
        $kw = Get-TargetWriteKLearnWhy $mem "$lh"
        if ($kw) { $o.Why.Add($kw) }
        if ($src -and $hm) {
            $cur = $false
            $cks = if ([string]$hm.XKey) { @([string]$hm.XKey) } else { @("$($mem.Fam)_h$([int]$hm.Phys)", [string]$mem.Fam) }
            foreach ($ck in $cks) { $cv = Get-DriveCurve "$src>$tgt" $ck; if ($cv -and [string]$cv.Date -ceq [string]$hm.XDate) { $cur = $true; break } }
            if (-not $cur -or [string]$mem.Calc -cne [string]$script:CalibCalc) { $o.Why.Add(((T 'tête {0} : courbe croisée recalibrée ou calcul changé depuis cette écriture, le recalage ne vaudrait plus pour la courbe croisée actuelle') -f "$lh")) }
        }
        if ($o.N -lt $nMin) {
            if ($zd.Count -gt 0) { $o.Why.Add(((T 'tête {0} : {1} piste(s) retenue(s) (saines, sans erreur ; zones corrigées comptées, leur correction retirée), il en faut {2}') -f "$lh", "$($o.N)", "$nMin")) }
            else { $o.Why.Add(((T 'tête {0} : {1} piste(s) retenue(s) (saines, sans erreur, hors zones corrigées), il en faut {2}') -f "$lh", "$($o.N)", "$nMin")) }
        }
        elseif ($o.Blocks -lt $bMin) { $o.Why.Add(((T 'tête {0} : {1} bloc(s) de 10 cylindres ayant au moins {2} pistes retenues, il en faut {3}') -f "$lh", "$($o.Blocks)", "$bTr", "$bMin")) }
        if ($null -ne $o.Med -and [math]::Abs([double]$o.Med) -gt $gMax) { $o.Why.Add(((T 'tête {0} : écart médian {1} ns, au-delà de ± {2} ns : trop grand pour venir de la courbe croisée, vérifiez le facteur de la disquette') -f "$lh", (Format-UiNum ([double]$o.Med) '+0.0;-0.0;0.0'), (Format-UiNum $gMax '0'))) }
        $o.Ok = ($o.Why.Count -eq 0)
        if ($o.Ok) { $nOk++ }
        $o.Why = [string[]]$o.Why.ToArray()
        $r.Heads["$lh"] = $o
    }
    $r.Ok = ($r.Why.Count -eq 0 -and $nOk -gt 0)
    # Tableaux et non listes : sous PowerShell 7, @() sur une List[object] de tables echoue (liaison dynamique)
    $r.Why = [object[]]$r.Why.ToArray()
    return $r
}

function Get-TargetRecalBrandCounts($items, [string]$since = '') {
    # Relectures qui comptent (Select-TargetRecalItems) par marque de disquette, casse et espaces du bord ignores ; sans marque : omises
    $r = @{}
    foreach ($x in @((Select-TargetRecalItems $items $since).Items)) { $b = ([string]$x.Brand).Trim(); if ($b) { $r[$b] = 1 + [int]$r[$b] } }
    return $r
}

function Get-TargetRecalUpdate([string]$src, [string]$tgt, $mem, $ev, $now) {
    # Entrees du magasin apres une relecture admise (Get-TargetRecalReadback), sans rien changer : par tete logique retenue,
    # entree de sa tete physique (cle Get-TargetRecalKey). Entree d une autre courbe croisee (XDate) ou d un autre calcul :
    # remise a zero. Ecriture deja relue (meme identifiant) : son estimation devient la moyenne de ses relectures (NR) ;
    # sinon elle s ajoute, et seules les TargetRecalMaxItems ecritures les plus recentes restent. Ns : Get-TargetRecalNs.
    # Rend une liste de @{ Key ; Head (logique) ; Phys ; Old (entree d avant ou $null) ; Reset ; New }
    # 12.15 (etape 12q) : Br, seulement quand l ecriture sur cette marque trie les relectures par marque
    # (Get-TargetRecalApplied, avant ou apres cette relecture) : @{ Name (marque) ; Old ; New (recalage que recoit une
    # ecriture sur cette marque, avant et apres) ; Reads (relectures d avant, de toutes les marques : etape 12t) } ; New.Ns
    # reste celui de toutes les marques.
    # First, marque sans aucune relecture gardee avant celle-ci, dont l estimation s ecarte du recalage en vigueur d au moins
    # TargetRecalMinStepNs : relecture proposee (Test-TargetRecalWorth), sans quoi la marque n aurait jamais ses deux
    # relectures quand le magasin est plein d une autre. Lost, marques que la sortie de la plus ancienne relecture laisse avec
    # moins de deux, si leur valeur change : @(@{ Name ; Old ; New }) (Get-TargetRecalNotes)
    # 12.15 rc2 : marque de l ecriture relue gardee (Brand, C5.7) ; relectures d avant la date d oubli du couple non
    # comptees (C5.2) : une ecriture deja relue avant cette date prend l estimation de cette relecture seule
    $out = New-Object System.Collections.Generic.List[object]
    $stamp = ([datetime]$now).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)
    $max = [math]::Max(1, [int]$script:TargetRecalMaxItems)
    $since = Get-TargetRecalSince "$src>$tgt"
    $sinceD = ConvertTo-RecalDate $since
    foreach ($lk in @($ev.Heads.Keys | Sort-Object)) {
        $o = $ev.Heads[$lk]
        if (-not $o.Ok) { continue }
        $hm = $mem.H[[string]$lk]
        # 12.12 : chaque ecriture relue garde son k (rc5 : une seule entree par tete, regle unique)
        $kw = if ($hm -and $null -ne $hm.K) { [double]$hm.K } else { 1.0 }
        $key = Get-TargetRecalKey $src $tgt ([string]$mem.Fam) ([int]$o.Phys)
        $old = $null; if ($script:TargetRecal) { $old = $script:TargetRecal[$key] }
        $xd = [string]$hm.XDate
        $reset = ($null -ne $old -and ([string]$old.XDate -cne $xd -or [string]$old.Calc -cne [string]$script:CalibCalc))
        $items = New-Object System.Collections.Generic.List[object]
        if ($old -and -not $reset) { foreach ($it in @($old.Items | Where-Object { $_ })) { $items.Add(@{ WriteId = [string]$it.WriteId; Date = [string]$it.Date; Est = [double]$it.Est; Tracks = [int]$it.Tracks; NR = [math]::Max(1, [int]$it.NR); Read = [string]$it.Read; K = $it.K; Brand = [string]$it.Brand }) } }
        $hit = $null
        foreach ($it in $items) { if ([string]$it.WriteId -ceq [string]$mem.Id) { $hit = $it } }
        if ($hit -and $sinceD -ne [datetime]::MinValue -and (ConvertTo-RecalDate ([string]$hit.Read)) -lt $sinceD) {
            # 12.15 rc2 (C5.2) : ecriture relue avant la date d oubli : ses relectures passees ne comptent plus
            $hit.Est = [math]::Round([double]$o.Est, 2); $hit.NR = 1; $hit.Read = $stamp; $hit.Tracks = [int]$o.N; $hit.K = $kw
        } elseif ($hit) {
            # Ecriture deja relue : moyenne de ses relectures, a sa place (ordre des ecritures)
            $hit.Est = [math]::Round(([double]$hit.Est * [int]$hit.NR + [double]$o.Est) / ([int]$hit.NR + 1), 2)
            $hit.NR = [int]$hit.NR + 1; $hit.Read = $stamp; $hit.Tracks = [int]$o.N; $hit.K = $kw
        } else {
            $items.Add(@{ WriteId = [string]$mem.Id; Date = [string]$mem.Date; Est = [math]::Round([double]$o.Est, 2); Tracks = [int]$o.N; NR = 1; Read = $stamp; K = $kw; Brand = [string]$mem.Brand })
        }
        while ($items.Count -gt $max) { $items.RemoveAt(0) }
        $arr = $items.ToArray()
        $new = @{ Ns = (Get-TargetRecalNs $arr $since); N = $arr.Count; Items = $arr; XDate = $xd; XKey = [string]$hm.XKey; Calc = [string]$script:CalibCalc; At = $stamp }
        $row = @{ Key = $key; Head = [int]$lk; Phys = [int]$o.Phys; Old = $old; Reset = $reset; New = $new }
        $an = Get-TargetRecalApplied $new $since ([string]$mem.Brand)
        $ao = @{ Brand = ''; Ns = 0.0; Items = @() }; if ($old -and -not $reset) { $ao = Get-TargetRecalApplied $old $since ([string]$mem.Brand) }
        if ($an.Brand -or $ao.Brand) { $row.Br = @{ Name = $(if ($an.Brand) { [string]$an.Brand } else { [string]$ao.Brand }); Old = [double]$ao.Ns; New = [double]$an.Ns; Reads = [int](Get-TargetRecalReads $old $ao.Items).N } }
        if ($old -and -not $reset) {
            $cb = Get-TargetRecalBrandCounts $old.Items $since; $ca = Get-TargetRecalBrandCounts $arr $since; $bn = ([string]$mem.Brand).Trim()
            if ($bn -and [int]$cb[$bn] -eq 0 -and [int]$ca[$bn] -eq 1 -and @($ao.Items).Count -gt 0 -and [math]::Abs([double]$o.Est - [double]$ao.Ns) -ge [double]$script:TargetRecalMinStepNs) { $row.First = $bn }
            $lost = @(foreach ($b in @($cb.Keys | Sort-Object)) { if ([int]$cb[$b] -ge 2 -and [int]$ca[$b] -lt 2) { @{ Name = [string]$b; Old = [double](Get-TargetRecalApplied $old $since $b).Ns; New = [double]$new.Ns } } })
            $lost = @($lost | Where-Object { $_.Old -ne $_.New })   # etape 12t : meme valeur que toutes les disquettes : rien a dire
            if ($lost.Count -gt 0) { $row.Lost = $lost }
        }
        $out.Add($row)
    }
    return ,$out.ToArray()
}

function Get-TargetRecalHeadText($mem, $o, $u, [string]$tgt) {
    # Ligne d une tete dans la fenetre de confirmation : pistes retenues, ecart median relu, recalage propose et recalage
    # d avant, effet sur la courbe ecrite pour le lecteur cible par rapport a l ecriture relue (ns entiers, et en % de cette
    # courbe sur ses cylindres non nuls ; relecture de la rc8 : decalage de chaque cylindre limite a TargetRecalWShare de sa
    # valeur, comme Get-TargetTransferSpec, pour ne jamais annoncer plus que ce qui sera ecrit)
    # 12.15 (etape 12q) : relectures triees par marque ($u.Br, Get-TargetRecalUpdate) : valeurs de la marque de la disquette
    # relue, celles que son ecriture emploiera, puis celles des marques peu relues (Ns du magasin)
    $sg = '+0.0;-0.0;0.0'
    $lk = [int]$u.Head
    $med = [double]$o.Med
    $nv = if ($u.Br) { [double]$u.Br.New } else { [double]$u.New.Ns }
    $sens = if ($med -gt 0) { (T 'trop de précompensation pour le lecteur cible') } elseif ($med -lt 0) { (T 'pas assez de précompensation pour le lecteur cible') } else { (T 'centrée pour le lecteur cible') }
    $oldTxt = if ($u.Reset) { (T 'aucun, le précédent est remis à zéro (courbe croisée recalibrée ou calcul changé)') }
              elseif ($u.Br) { (T '{0} ns sur {1} relecture(s)') -f (Format-UiNum ([double]$u.Br.Old) $sg), "$([int]$u.Br.Reads)" }
              elseif ($u.Old) { (T '{0} ns sur {1} relecture(s)') -f (Format-UiNum ([double]$u.Old.Ns) $sg), "$((Get-TargetRecalReads $u.Old).N)" }
              else { (T 'aucun') }
    $dl = [int][math]::Round($nv) - [int]$o.O
    $hm = $mem.H["$lk"]
    $pc = @()
    if ($hm) { foreach ($m in [regex]::Matches([string]$hm.W, '(\d+)\s*=\s*(\d+)')) { $w = [int]$m.Groups[2].Value; if ($w -gt 0) { $lw = [int][math]::Floor([double]$script:TargetRecalWShare * $w); $pc += 100.0 * [math]::Max(-$lw, [math]::Min($lw, $dl)) / $w } } }
    # 12.11 (version finale, rendu de la fenetre) : « (-3 % a -2 % selon le cylindre) » se coupait entre la valeur et « % » :
    # valeurs et unites de l effet insecables, comme Get-TargetRecalSummaryText (espace insecable avant « % » et « ns » dans
    # le modele traduit, signe moins U+2212 des seules valeurs) ; nom du lecteur cible et cles I18n inchanges
    $nb = [string][char]0x00A0; $mn = [string][char]0x2212
    $dlt = ('{0:+0;-0;0}' -f $dl).Replace('-', $mn)
    $eff = if ($dl -eq 0) { (T 'courbe écrite pour le lecteur {0} inchangée par rapport à cette écriture') -f $tgt }
           elseif ($pc.Count -gt 0) { (T 'courbe écrite pour le lecteur {0} : {1} ns par rapport à cette écriture ({2} % à {3} % selon le cylindre)').Replace(' %', $nb + '%').Replace(' ns', $nb + 'ns') -f $tgt, $dlt, (Format-UiNum ([double]($pc | Measure-Object -Minimum).Minimum) '+0;-0;0').Replace('-', $mn), (Format-UiNum ([double]($pc | Measure-Object -Maximum).Maximum) '+0;-0;0').Replace('-', $mn) }
           else { (T 'courbe écrite pour le lecteur {0} : {1} ns par rapport à cette écriture').Replace(' ns', $nb + 'ns') -f $tgt, $dlt }
    $line = ((T 'Tête {0} : {1} pistes retenues, écart médian {2} ns ({3}) ; recalage {4} ns, au lieu de {5} ; {6}.') -f "$lk", "$($o.N)", (Format-UiNum $med $sg), $sens, (Format-UiNum $nv $sg), $oldTxt, $eff)
    # 12.14 : recalage calcule au plafond (Get-TargetRecalStep) : dit a la suite de la ligne de la tete, avec le conseil
    if ((Get-TargetRecalStep $u).Cap) { $line += ' ' + ((T "Recalage au plafond de ± {0} ns : l'écart entre la courbe croisée et le besoin du lecteur {1} dépasse ce qu'un recalage corrige ; refaites la calibration croisée ({2}).") -f (Format-UiNum ([double]$script:TargetRecalCapNs) '0'), $tgt, (Get-CalibFamilyName ([string]$mem.Fam))) }
    if ($u.Br) { $line += ' ' + ((T 'Valeurs des disquettes {0} ; pour une marque dont moins de deux écritures ont été relues : {1} ns, au lieu de {2} ns (la fenêtre « Lecteurs » montre la valeur en vigueur, et celle de chaque marque qui a la sienne).') -f [string]$u.Br.Name, (Format-UiNum ([double]$u.New.Ns) $sg), (Format-UiNum ([double]$u.Old.Ns) $sg)) }
    return $line
}

function Get-TargetRecalStep($u, [switch]$All) {
    # 12.14 : pas du recalage d une tete apres une relecture admise ($u : element de Get-TargetRecalUpdate). @{ Old :
    # recalage en vigueur arrondi au ns, celui qui s ajoute a la courbe ecrite (0 sans entree, ou entree remise a zero :
    # autre courbe croisee, autre calcul) ; New : recalage arrondi au ns apres cette relecture ; Step : |New - Old| ;
    # Cap : le recalage calcule atteint le plafond +/- TargetRecalCapNs (Get-TargetRecalNs l y borne) }
    # 12.15 (etape 12q) : relectures triees par marque ($u.Br) : valeurs de la marque relue ; -All : celles de toutes les marques
    $old = 0; $new = 0; $cap = $false; $br = $null; if ($u -and -not $All) { $br = $u.Br }
    if ($u -and $u.Old -and -not $u.Reset) { $old = [int][math]::Round($(if ($br) { [double]$br.Old } else { [double]$u.Old.Ns })) }
    if ($u -and $u.New) {
        $nv = if ($br) { [double]$br.New } else { [double]$u.New.Ns }
        $new = [int][math]::Round($nv)
        $cap = ([double]$script:TargetRecalCapNs -gt 0 -and [math]::Abs($nv) -ge [double]$script:TargetRecalCapNs)
    }
    return @{ Old = $old; New = $new; Step = [int][math]::Abs($new - $old); Cap = [bool]$cap }
}

function Test-TargetRecalWorth($updates) {
    # 12.14 : une relecture admise vaut-elle d etre proposee ($updates : Get-TargetRecalUpdate) ? Vrai quand le recalage
    # arrondi au ns d une tete retenue au moins change d au moins TargetRecalMinStepNs (Get-TargetRecalStep) ; faux quand
    # toutes les tetes changent de moins (fenetre non proposee, rien d enregistre : Invoke-TargetRecalOffer), ou sans tete
    # 12.15 (etape 12q) : recalage de la marque relue ou de toutes les marques (-All) : le second sert encore aux autres marques ;
    # ou premiere relecture d une marque qui demande un autre recalage (First, Get-TargetRecalUpdate)
    $min = [int]$script:TargetRecalMinStepNs
    foreach ($u in $updates) { if ($u -and ($u.First -or [int](Get-TargetRecalStep $u).Step -ge $min -or [int](Get-TargetRecalStep $u -All).Step -ge $min)) { return $true } }
    return $false
}

function Get-TargetRecalBrandText($updates, [switch]$Stored) {
    # 12.15 (etape 12q) : suite d une ligne de journal quand les relectures sont triees par marque (Br, Get-TargetRecalUpdate) :
    # tetes physiques dont la ligne donne les valeurs de cette marque ; -Stored (recalage enregistre) : avec le recalage que
    # recoit une marque peu relue ; '' sans tri
    $l = @(foreach ($u in $updates) { if ($u -and $u.Br) { $u } })
    if ($l.Count -eq 0) { return '' }
    $hs = (@($l | ForEach-Object { "$([int]$_.Phys)" }) -join ', '); $bn = [string]$l[0].Br.Name
    if (-not $Stored) { return ' ' + ((T 'Tête {0} : valeurs des disquettes {1}.') -f $hs, $bn) }
    $v = @($l | ForEach-Object { (T 'tête {0} {1} ns') -f "$([int]$_.Phys)", (Format-UiNum ([double]$_.New.Ns) '+0.0;-0.0;0.0') }) -join (T ' ; ')
    return ' ' + ((T 'Tête {0} : valeurs des disquettes {1} ; pour une marque dont moins de deux écritures ont été relues : {2}.') -f $hs, $bn, $v)
}

function Get-TargetRecalNotes($updates, [switch]$Phys) {
    # 12.15 (etape 12q) : phrases de la fenetre et du journal (-Phys : tetes physiques) sur les marques touchees par cette
    # relecture (Get-TargetRecalUpdate) : Lost, marque qui n a plus son propre recalage, avec l ancien et le nouveau ; First,
    # premiere relecture gardee d une marque
    $fst = ''
    foreach ($u in $updates) {
        if (-not $u) { continue }
        foreach ($l in @($u.Lost | Where-Object { $_ })) { (T 'Tête {0}, disquettes {1} : {2} ns au lieu de {3} ns, car il en reste moins de deux relectures gardées.') -f $(if ($Phys) { "$([int]$u.Phys)" } else { "$([int]$u.Head)" }), [string]$l.Name, (Format-UiNum ([double]$l.New) '+0.0;-0.0;0.0'), (Format-UiNum ([double]$l.Old) '+0.0;-0.0;0.0') }
        if ($u.First) { $fst = [string]$u.First }
    }
    if ($fst) { (T 'Disquettes {0} : première relecture gardée ; elle compte avec celles des autres disquettes, et cette marque aura sa propre valeur dès que deux relectures seront gardées.') -f $fst }
}

function Get-TargetRecalCapText([string]$src, [string]$tgt, [string]$fam, $updates) {
    # 12.14 : suite d une ligne de journal quand le recalage calcule d une tete atteint le plafond (Get-TargetRecalStep) :
    # tetes physiques au plafond et conseil de refaire la calibration croisee ; '' sinon
    $hs = @(foreach ($u in $updates) { if ($u -and (Get-TargetRecalStep $u).Cap) { "$([int]$u.Phys)" } })
    if ($hs.Count -eq 0) { return '' }
    return ' ' + ((T "Tête {0} : recalage au plafond de ± {1} ns, l'écart dépasse ce qu'un recalage corrige : refaites la calibration croisée {2} → {3} ({4}).") -f ($hs -join ', '), (Format-UiNum ([double]$script:TargetRecalCapNs) '0'), $src, $tgt, (Get-CalibFamilyName $fam))
}

function Get-TargetRecalSmallText([string]$src, [string]$tgt, $mem, $ev, $updates) {
    # 12.14 : ligne de journal d une relecture admise qui n est pas proposee (Test-TargetRecalWorth faux) : par tete
    # retenue (tete physique, comme la ligne d un recalage enregistre), ecart median relu, recalage en vigueur et recalage
    # que donnerait cette relecture ; la raison ; tete au plafond dite a la suite (Get-TargetRecalCapText)
    $sg = '+0.0;-0.0;0.0'
    $it = @(foreach ($u in $updates) {
        if (-not $u) { continue }
        $o = $ev.Heads["$($u.Head)"]
        $md = if ($o -and $null -ne $o.Med) { [double]$o.Med } else { 0.0 }
        if ($u.Old -and -not $u.Reset) { (T 'tête {0} : écart relu {1} ns, recalage en vigueur {2} ns, {3} ns avec cette relecture') -f "$($u.Phys)", (Format-UiNum $md $sg), (Format-UiNum $(if ($u.Br) { [double]$u.Br.Old } else { [double]$u.Old.Ns }) $sg), (Format-UiNum $(if ($u.Br) { [double]$u.Br.New } else { [double]$u.New.Ns }) $sg) }
        else { (T 'tête {0} : écart relu {1} ns, aucun recalage en vigueur, {2} ns avec cette relecture') -f "$($u.Phys)", (Format-UiNum $md $sg), (Format-UiNum ([double]$u.New.Ns) $sg) }
    })
    $line = (T "Recalage de la courbe croisée {0} → {1} sur cette relecture non proposé : variation inférieure à {2} ns une fois le recalage arrondi au ns ({3}) ; rien n'est enregistré.") -f $src, $tgt, "$([int]$script:TargetRecalMinStepNs)", ($it -join (T ' ; '))
    return ($line + (Get-TargetRecalCapText $src $tgt ([string]$mem.Fam) $updates) + (Get-TargetRecalBrandText $updates))
}

function Invoke-TargetRecalOffer($res, $tracks, [string]$path = '') {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'recalage de la courbe croisée') }
    # Fin d une mesure de l onglet Qualite (Invoke-AlignAnalysis, 190) : quand le lecteur qui a relu est le lecteur cible de
    # la derniere ecriture gardee en memoire pour lui (Get-TargetWriteMemoryFor), la relecture est jugee par la regle R17
    # (Get-TargetRecalReadback). Refus : une ligne de journal qui dit pourquoi (ecriture dont aucune tete ne peut recaler la
    # courbe croisee : cette raison seule, avant toute autre, Get-TargetWriteNoLearn). Admise : fenetre de confirmation (frmConfirm,
    # Show-AppConfirm) qui rappelle l ecriture (date, image), demande de confirmer que c est bien cette disquette (case) et
    # montre le recalage calcule par tete (Get-TargetRecalHeadText) ; confirmee : entrees du magasin remplacees
    # (Get-TargetRecalUpdate), une ligne de journal, configuration enregistree. Pendant une mesure continue : rien
    # d evalue, une ligne a la premiere passe. Sans memoire pour ce lecteur : rien (une mesure ordinaire ne dit rien).
    # 12.14 : relecture admise qui ne changerait le recalage arrondi au ns d aucune tete retenue d au moins
    # TargetRecalMinStepNs (Test-TargetRecalWorth) : fenetre non proposee, rien d enregistre, une ligne de journal
    # (Get-TargetRecalSmallText) ; tete au plafond : dit dans la fenetre et au journal (Get-TargetRecalCapText).
    # Rend 'none', 'loop', 'refused', 'small' (12.14), 'declined' ou 'stored' ; 12.15 rc2 (D8-l) : 'other'
    # 12.15 rc2 (C5.4, D8-l) : $path, SCP de la mesure : memoire de la disquette reconnue par son empreinte, une ligne de
    # journal ; empreinte de la plus recente non retrouvee : une ligne, rien de propose ('other')
    if (-not $res -or [string]$res.Kind -ne 'measure') { return 'none' }
    $drv = if ($res.Ctx -and $res.Ctx.Drive) { [string]$res.Ctx.Drive } else { [string]$cmbDrive.Text }
    $wm = Get-TargetWriteMemoryFor $drv $path $tracks
    if (-not $wm) { return 'none' }
    $mem = $wm.Mem; $src = [string]$wm.Src; $tgt = [string]$wm.Tgt
    $once = (-not $script:AlignLoop -or [int]$script:QualView.Pass -le 1)
    if ([string]$wm.Disk -ceq 'other') {
        if ($once) { Append-Log ((T "Mesure par le lecteur {0} : disquette différente de la dernière écriture gardée en mémoire ({1}) ; ni pistes protégées ni recalage repris de cette écriture.") -f $drv, ((T 'écriture du {0}, image « {1} »') -f "$($mem.Date)", "$($mem.Image)")) }
        return 'other'
    }
    if ([string]$wm.Disk -ceq 'same' -and $once) { Append-Log ((T "Relecture rapprochée de l'écriture du {0} pour le lecteur {1} (disquette reconnue).") -f "$($mem.Date)", $tgt) }
    # Version finale (relecture) : aucune tete de cette ecriture ne peut recaler la courbe croisee (Get-TargetWriteNoLearn :
    # facteur de la marque, k = 1, origine inconnue) : cette raison seule, a toute relecture par le lecteur cible (mesure
    # partielle ou continue comprises), et jamais l invitation a mesurer toute la disquette, qui serait refusee aussi
    $nlw = Get-TargetWriteNoLearn $mem
    $nlTxt = if ($nlw.All) { (T "Recalage de la courbe croisée {0} → {1} sur cette relecture non proposé : l'écriture du {2} ne peut pas recaler la courbe croisée ({3}).") -f $src, $tgt, "$($mem.Date)", ((@($nlw.Heads) | ForEach-Object { [string]$_.Why }) -join (T ' ; ')) } else { '' }
    if ($script:AlignLoop) {
        if ([int]$script:QualView.Pass -le 1) {
            # 12.15 (etape 12q) : image qui ne se mesure pas sur les memes pistes (cylindres au-dela de 79, pistes vides)
            $cv = Get-TargetReadCover $mem @()
            if ($nlTxt) { Append-Log $nlTxt }
            elseif ($cv -and -not $cv.Plain) { Append-Log ((T "Recalage de la courbe croisée {0} → {1} : non proposé pendant une mesure continue. Faites une mesure simple de la disquette écrite le {2} (« Complet (0-79) », têtes 0+1).") -f $src, $tgt, "$($mem.Date)") }
            elseif (Test-TargetWriteBeyond $mem) { Append-Log ((T "Recalage de la courbe croisée {0} → {1} : non proposé pendant une mesure continue. La disquette a été écrite le {2} avec une version précédente, au-delà du cylindre 79 : réécrivez-la avec cette version, puis faites une mesure simple (« Complet (0-79) », têtes 0+1).") -f $src, $tgt, "$($mem.Date)") }
            elseif (Test-TargetWriteVague $mem) { Append-Log ((T "Recalage de la courbe croisée {0} → {1} : non proposé pendant une mesure continue. Studio n'a pas gardé la liste des pistes écrites le {2} : si vous aviez choisi à l'écriture une partie des cylindres 0 à 79, faites une mesure simple de ces mêmes cylindres et des mêmes têtes ; sinon (image à pistes vides ou au-delà du cylindre 79, par exemple), réécrivez la disquette avec cette version, puis faites une mesure simple (« Complet (0-79) », têtes 0+1).") -f $src, $tgt, "$($mem.Date)") }
            else { Append-Log ((T "Recalage de la courbe croisée {0} → {1} : non proposé pendant une mesure continue. Faites une mesure simple de toute la disquette écrite le {2} (mêmes cylindres et mêmes têtes que l'écriture).") -f $src, $tgt, "$($mem.Date)") }
        }
        return 'loop'
    }
    if ($nlTxt) { Append-Log $nlTxt; return 'refused' }
    $ev = Get-TargetRecalReadback $mem $tracks ([int]$res.Health) $res.At $drv $tgt $src
    $hw = @(foreach ($lk in @($ev.Heads.Keys | Sort-Object)) { foreach ($w in @($ev.Heads[$lk].Why)) { $w } })
    if (-not $ev.Ok) {
        # Mesure qui ne couvre pas l ecriture (pistes, tetes, famille : une mesure ordinaire de quelques cylindres, par
        # exemple) : ses seules raisons globales, sans le detail par tete
        $cmp = (@($ev.Why | Where-Object { @('tracks', 'heads', 'family') -contains [string]$_.Code }).Count -gt 0)
        $all = @(@($ev.Why | ForEach-Object { [string]$_.Text }) + $(if ($cmp) { @() } else { $hw }))
        Append-Log ((T 'Recalage de la courbe croisée {0} → {1} sur cette relecture non proposé : {2}.') -f $src, $tgt, ($all -join (T ' ; ')))
        return 'refused'
    }
    if ($hw.Count -gt 0) { Append-Log ((T 'Recalage de la courbe croisée {0} → {1} : {2}.') -f $src, $tgt, ($hw -join (T ' ; '))) }
    $up = Get-TargetRecalUpdate $src $tgt $mem $ev (Get-Date)
    if (-not (Test-TargetRecalWorth $up)) { Append-Log (Get-TargetRecalSmallText $src $tgt $mem $ev $up); return 'small' }
    $lines = @(foreach ($u in $up) { Get-TargetRecalHeadText $mem $ev.Heads["$($u.Head)"] $u $tgt })
    # 12.15 rc2 (C5.1) : pistes des zones corrigees comptees, leur correction retiree (Get-TargetRecalReadback)
    foreach ($u in $up) { $oz = $ev.Heads["$($u.Head)"]; if ($oz -and [int]$oz.NZ -gt 0) { $lines += ((T 'Tête {0} : {1} piste(s) des zones corrigées comptée(s), leur correction retirée.') -f "$($u.Head)", "$([int]$oz.NZ)") } }
    # etape 12t : lignes qui donnent les valeurs d une marque : d ou elles partent, une fois
    if (@($up | Where-Object { $_.Br }).Count -gt 0) { $lines += (T "La valeur des disquettes d'une marque part de celle de toutes les disquettes et s'en écarte à mesure que les relectures de cette marque s'ajoutent.") }
    $lines += @(Get-TargetRecalNotes $up)      # etape 12q : autres marques touchees, premiere relecture d une marque
    $lines += (T "En écriture rapide, quand le recalage s'applique, les deux têtes reçoivent la même valeur : la moyenne de leurs deux recalages (0 ns pour une tête sans recalage applicable).")      # 12.16 : Get-TargetRecalPlan
    $lines += @($hw)
    # rc8 (rendu) : g des deux tetes separes par T(' ; ') comme les listes de Format-WritePlan (145) : « ; » en anglais
    $gt = @(foreach ($lk in @($ev.Heads.Keys | Sort-Object)) { $o = $ev.Heads[$lk]; if ($o.GMeasured) { (T "tête {0} : g = {1}, deux fois la pente mesurée sur l'image") -f "$lk", (Format-UiNum ([double]$o.G) '0.00') } else { (T 'tête {0} : g = {1} par défaut, pente non mesurée') -f "$lk", (Format-UiNum ([double]$o.G) '0.00') } })
    $txt = ((T "Le lecteur {0} a relu la disquette écrite pour lui par le lecteur {1} le {2} (image « {3} », {4}, {5} pistes).`n`n{6}`n`nÉcart relu = (écart 3T + écart 4T) × cellule / g ({7}). Le recalage moyenne les {8} dernières écritures relues en se rapprochant de leur écart à mesure qu'elles s'ajoutent, au plus ± {9} ns ; arrondi au ns, il s'ajoute à la courbe écrite pour le lecteur {0} (au plus 25 % de sa valeur), sans modifier la courbe croisée. La fenêtre « Lecteurs » le montre et l'annule.`n`nUne autre disquette fausserait le recalage : confirmez que c'est bien celle-là.") -f $tgt, $src, "$($mem.Date)", "$($mem.Image)", (Get-CalibFamilyName ([string]$mem.Fam)), "$([int]$mem.Tracks)", ($lines -join "`n"), ($gt -join (T ' ; ')), "$($script:TargetRecalMaxItems)", (Format-UiNum ([double]$script:TargetRecalCapNs) '0'))
    $go = [bool](Show-AppConfirm -Title (T 'Recalage de la courbe croisée') -Heading ((T 'Recaler la courbe croisée {0} → {1} sur cette relecture ?') -f $src, $tgt) -Text $txt -Check ((T 'Disquette écrite le {0} pour le lecteur {1}') -f "$($mem.Date)", $tgt) -GoText (T 'Recaler la courbe croisée') -GoGlyph 'Check' -Level 'info' -Picto 'data')
    if (-not $go) { Append-Log ((T 'Recalage de la courbe croisée {0} → {1} non enregistré : non confirmé.') -f $src, $tgt); return 'declined' }
    if ($null -eq $script:TargetRecal) { $script:TargetRecal = @{} }
    $sg = '+0.0;-0.0;0.0'
    $it = @(foreach ($u in $up) { $script:TargetRecal[[string]$u.Key] = $u.New; (T 'tête {0} {1} ns') -f "$($u.Phys)", (Format-UiNum $(if ($u.Br) { [double]$u.Br.New } else { [double]$u.New.Ns }) $sg) })
    Append-Log (((T "Courbe croisée {0} → {1} recalée sur la relecture de l'écriture du {2} : {3} ; ajouté aux prochaines écritures pour le lecteur {1} (courbe croisée inchangée).") -f $src, $tgt, "$($mem.Date)", ($it -join (T ' ; '))) + (Get-TargetRecalCapText $src $tgt ([string]$mem.Fam) $up) + (Get-TargetRecalBrandText $up -Stored) + ((@(Get-TargetRecalNotes $up -Phys) | ForEach-Object { ' ' + $_ }) -join ''))
    [void](Save-Config)
    return 'stored'
}

function Remove-TargetRecal([string]$src, [string]$tgt, [string]$fam) {
    # Recalages des deux tetes d une courbe croisee source>cible d une famille retires du magasin ; rend le nombre de
    # tetes dont le recalage est retire. 12.12 (rc5) : memes cles, suivies de « + » ou non, retirees aussi du bloc d une
    # version anterieure garde pour elle (TargetRecalLegacy, 120) : un recalage annule ici ne revient pas, converti de
    # ce bloc, apres le passage d une version anterieure
    $n = 0
    foreach ($h in 0, 1) {
        $k = Get-TargetRecalKey $src $tgt $fam $h
        if ($null -ne $script:TargetRecal -and $script:TargetRecal.ContainsKey($k)) { $script:TargetRecal.Remove($k); $n++ }
        if ($null -ne $script:TargetRecalLegacy) {
            foreach ($q in @($k, ($k + '+'))) { if ($script:TargetRecalLegacy.PSObject.Properties[$q]) { $script:TargetRecalLegacy.PSObject.Properties.Remove($q) } }
        }
    }
    return $n
}

function Get-TargetRecalBrandsText($es, [string]$since) {
    # 12.15 (etape 12r) : marques qui ont leur propre recalage (deux ecritures relues au moins, sur une tete au moins) dans
    # les entrees $es (tete -> entree du magasin) : phrase de la page « Lecteurs », valeur que recoit une ecriture sur cette
    # marque, par tete (Get-TargetRecalApplied, calcul de l ecriture). Une tete ou la marque n a pas la sienne n est pas
    # dite : elle recoit la valeur de toutes les marques, montree par Get-TargetRecalSummaryText. Vide sans telle marque
    $nb = ' '; $bns = @{}   # espace insecable
    foreach ($h in 0, 1) {
        if (-not $es[$h]) { continue }
        $bc = Get-TargetRecalBrandCounts $es[$h].Items $since
        foreach ($b in @($bc.Keys)) { if ([int]$bc[$b] -ge 2) { $bns[$b] = $true } }
    }
    if ($bns.Count -eq 0) { return '' }
    $bl = @(foreach ($b in @($bns.Keys | Sort-Object)) {
        $bv = @(foreach ($h in 0, 1) {
            if (-not $es[$h]) { continue }
            $ap = Get-TargetRecalApplied $es[$h] $since $b
            if ([string]$ap.Brand) { ((T 'tête {0} {1} ns') -f "$h", (Format-UiNum ([double]$ap.Ns) '+0.0;-0.0;0.0').Replace('-', '−')).Replace(' ', $nb) }
        })
        [string]$b + ' (' + ($bv -join ', ') + ')'
    })
    return ((T "Pour une marque dont au moins deux écritures ont été relues, l'écriture emploie sa propre valeur : {0}.") -f ($bl -join (T ' ; ')))
}

function Get-TargetRecalSummaryText([string]$src, [string]$tgt, [string]$fam) {
    # Ligne du recalage d une courbe croisee dans la fenetre « Lecteurs » (112) : valeur par tete, relectures, date de la
    # derniere ; « sans effet » quand la courbe croisee de la tete a ete recalibree (ou le calcul a change) depuis ; '' sans
    # recalage. rc8 (rendu) : « tete 1 -2,3 ns » insecable (jamais coupe entre la tete, la valeur et l unite) : espaces
    # insecables, et signe moins U+2212 (le trait d union, coupure possible apres lui, renvoyait « 2,3 ns » a la ligne)
    $sg = '+0.0;-0.0;0.0'
    $nb = [string][char]0x00A0
    $parts = @(); $reads = 0; $last = ''; $stale = @()
    # 12.15 rc2 (C5.2) : relectures d avant la date d oubli du couple non comptees ; entree sans relecture depuis : comme
    # sans entree, et une ligne qui le dit quand aucune tete n en a
    $since = Get-TargetRecalSince "$src>$tgt"; $hidden = $false; $nOld = 0; $es = @{}
    foreach ($h in 0, 1) {
        $e = Get-TargetRecalEntry $src $tgt $fam $h
        if (-not $e) { continue }
        $sel = Select-TargetRecalItems $e.Items $since
        $nOld += [int]$sel.Old
        if (@($sel.Items).Count -eq 0) { $hidden = $true; continue }
        $pv = ((T 'tête {0} {1} ns') -f "$h", (Format-UiNum ([double]$e.Ns) $sg).Replace('-', [string][char]0x2212)).Replace(' ', $nb)
        $parts += $pv
        $rd = Get-TargetRecalReads $e $sel.Items
        if ([int]$rd.N -gt $reads) { $reads = [int]$rd.N }
        if ([string]$rd.Last -and (-not $last -or (ConvertTo-RecalDate ([string]$rd.Last)) -gt (ConvertTo-RecalDate $last))) { $last = [string]$rd.Last }
        # Courbe croisee qui a servi a l apprendre (XKey ; sans elle, la courbe par tete puis la commune) : absente, d une autre
        # date, ou calcul change : sans effet
        $ok = $false
        $cks = if ([string]$e.XKey) { @([string]$e.XKey) } else { @("$($fam)_h$h", $fam) }
        foreach ($ck in $cks) { $cv = Get-DriveCurve "$src>$tgt" $ck; if ($cv -and [string]$cv.Date -ceq [string]$e.XDate) { $ok = $true; break } }
        if (-not $ok -or [string]$e.Calc -cne [string]$script:CalibCalc) { $stale += $h } else { $es[$h] = $e }
    }
    $sdt = if ($since) { (ConvertTo-RecalDate $since).ToString('dd/MM/yyyy', [System.Globalization.CultureInfo]::InvariantCulture) } else { '' }
    if ($parts.Count -eq 0) {
        if ($hidden) { return ((T "Recalage de la courbe croisée {0} → {1} ({2}) : relectures d'avant le {3} non comptées, aucune relecture depuis.") -f $src, $tgt, (Get-CalibFamilyName $fam), $sdt) }
        return ''
    }
    $lt = if ($last) { (ConvertTo-RecalDate $last).ToString('dd/MM/yyyy', [System.Globalization.CultureInfo]::InvariantCulture) } else { '?' }
    $t = (T 'Recalage de la courbe croisée {0} → {1} ({2}) : {3} ; {4} relecture(s), dernière le {5}.') -f $src, $tgt, (Get-CalibFamilyName $fam), ($parts -join ', '), "$reads", $lt
    if ($nOld -gt 0) { $t += ' ' + ((T "Relectures d'avant le {0} non comptées.") -f $sdt) }
    # 12.15 (etape 12r) : valeur de chaque marque qui a la sienne ; etape 12s : seulement pour les tetes dont le recalage a encore
    # un effet ($es) : sur les autres, l ecriture n emploie aucune valeur de marque (Get-TargetRecalPlan). Une seule des deux tetes
    # sans effet : elle est nommee
    $bt = Get-TargetRecalBrandsText $es $since
    if ($bt) { $t += ' ' + $bt }
    if ($stale.Count -and $stale.Count -eq $parts.Count) { $t += ' ' + (T 'Sans effet : courbe croisée recalibrée ou calcul changé depuis.') }
    elseif ($stale.Count) { $t += ' ' + ((T 'Tête {0} : sans effet, courbe croisée recalibrée ou calcul changé depuis.') -f "$($stale[0])") }
    return $t
}

function Export-TargetRecal {
    # Bloc write.targetRecal2 de la configuration (12.12 rc5 : regle unique ; write.targetRecal jusqu a la rc4) : cle ->
    # { ns ; n ; xDate ; calc ; rule ; at ; items : [ { writeId ; date ; est ; pistes ; nr ; read ; k } ] }, cles triees ;
    # une version anterieure ignore ce bloc
    $o = [ordered]@{}
    if ($null -eq $script:TargetRecal) { return $o }
    foreach ($k in @($script:TargetRecal.Keys | Sort-Object)) {
        $e = $script:TargetRecal[$k]
        if (-not $e) { continue }
        # 12.12 : k de l ecriture relue (regime), absent d une ecriture relue par une 12.11 et non retrouvee
        # 12.15 rc2 (C5.7) : marque de la disquette relue, seulement quand elle est connue
        $its = @(foreach ($it in @($e.Items | Where-Object { $_ })) { $d = [ordered]@{ writeId = [string]$it.WriteId; date = [string]$it.Date; est = [math]::Round([double]$it.Est, 2); pistes = [int]$it.Tracks; nr = [math]::Max(1, [int]$it.NR); read = [string]$it.Read }; if ($null -ne $it.K) { $d['k'] = [math]::Round([double]$it.K, 3) }; if ([string]$it.Brand) { $d['brand'] = [string]$it.Brand }; $d })
        $o[[string]$k] = [ordered]@{ ns = [double]$e.Ns; n = $its.Count; xDate = [string]$e.XDate; xKey = [string]$e.XKey; calc = [string]$e.Calc; rule = [string]$script:TargetRule; at = [string]$e.At; items = $its }
    }
    return $o
}

function Import-TargetRecal($o, [switch]$Legacy) {
    # Bloc write.targetRecal2 -> $script:TargetRecal (vide d abord). Cle « source>cible|famille_hN » et au moins une
    # estimation finie exigees ; Ns et N recalcules sur les estimations (Get-TargetRecalNs), les TargetRecalMaxItems
    # dernieres : la valeur ns enregistree n est jamais reprise. Entree illisible : ignoree et comptee.
    # -Legacy (12.12 rc5) : bloc write.targetRecal d une version anterieure, appris sous la regle precedente de la courbe
    # ecrite (cle suivie de « + » pour un facteur au-dessus de 1, rc1 a rc4). Chaque ecriture relue est convertie a la
    # regle unique par son facteur k (Get-TargetRuleShift : estimation - ecart median entre les deux regles ; k de
    # l ecriture, sinon celui de la mesure sur l image qui la precede, Get-TargetRecalItemK, apres le chargement des
    # courbes et des mesures : Load-Config) ; sans k retrouve, elle est oubliee (son estimation ne vaut que sous
    # l ancienne regle) ; sans les courbes de l entree (courbe croisee recalibree depuis), elle est oubliee aussi : la
    # garder telle quelle la rendrait valable, non convertie, au retour a la calibration precedente (relecture de la
    # rc5). Les deux entrees d une tete (avec et sans « + ») n en font qu une : memes ecritures reunies
    # quand elles viennent de la meme courbe croisee, sinon la plus recente. Rend @{ N ; Bad ; Converted ; Dropped }
    $script:TargetRecal = @{}
    $n = 0; $bad = 0; $conv = 0; $drop = 0
    if ($null -eq $o -or $o -is [array] -or $o -is [string] -or $o -is [ValueType]) { return @{ N = 0; Bad = 0; Converted = 0; Dropped = 0 } }
    $max = [math]::Max(1, [int]$script:TargetRecalMaxItems)
    $pat = if ($Legacy) { '^[^>|]+>[^>|]+\|(std|long|hd)_h[01]\+?$' } else { '^[^>|]+>[^>|]+\|(std|long|hd)_h[01]$' }
    $raw = @{}
    foreach ($p in @($o.PSObject.Properties)) {
        $k = [string]$p.Name; $v = $p.Value
        try {
            if ($k -notmatch $pat -or $null -eq $v) { $bad++; continue }
            $its = New-Object System.Collections.Generic.List[object]
            foreach ($it in @($v.items)) {
                if ($null -eq $it) { continue }
                $est = ConvertTo-FiniteOrNull $it.est
                if ($null -eq $est -or -not [string]$it.writeId) { continue }
                $its.Add(@{ WriteId = [string]$it.writeId; Date = [string]$it.date; Est = [double]$est; Tracks = [int]$it.pistes; NR = [math]::Max(1, [int]$it.nr); Read = [string]$it.read; K = (ConvertTo-FiniteOrNull $it.k); Brand = [string]$it.brand })
            }
            if ($its.Count -eq 0 -or -not [string]$v.xDate) { $bad++; continue }
            $raw[$k] = @{ Items = $its; XDate = [string]$v.xDate; XKey = [string]$v.xKey; Calc = [string]$v.calc; At = [string]$v.at }
        } catch { $bad++ }
    }
    if ($Legacy) {
        $one = @{}
        foreach ($k in @($raw.Keys | Sort-Object)) {
            try {
                $e = $raw[$k]
                if ($k -notmatch '^([^>|]+)>([^>|]+)\|(std|long|hd)_h([01])(\+?)$') { continue }
                $src = [string]$Matches[1]; $tgt = [string]$Matches[2]; $fam = [string]$Matches[3]; $h = [int]$Matches[4]
                $keep = New-Object System.Collections.Generic.List[object]
                foreach ($it in $e.Items) {
                    $ik = $it.K
                    if ($null -eq $ik) { $ik = Get-TargetRecalItemK $src $fam $h ([string]$it.WriteId) }
                    if ($null -eq $ik) { $drop++; continue }
                    $it.K = [double]$ik
                    $sh = Get-TargetRuleShift $src $tgt $fam $h ([string]$e.XKey) ([string]$e.XDate) ([double]$ik)
                    if ($null -eq $sh) { $drop++; continue }
                    $it.Est = [math]::Round([double]$it.Est - [double]$sh, 2); $conv++
                    $keep.Add($it)
                }
                if ($keep.Count -eq 0) { continue }
                $e.Items = $keep
                $bk = "$src>$tgt|$($fam)_h$h"
                $cur = $one[$bk]
                if ($null -eq $cur) { $one[$bk] = $e }
                elseif ([string]$cur.XDate -ceq [string]$e.XDate) {
                    foreach ($it in $keep) { $cur.Items.Add($it) }
                    $srt = @($cur.Items | Sort-Object -Property @{ Expression = { [string]$_.WriteId } })
                    $cur.Items = New-Object System.Collections.Generic.List[object]; foreach ($it in $srt) { $cur.Items.Add($it) }
                    if ((ConvertTo-RecalDate ([string]$e.At)) -gt (ConvertTo-RecalDate ([string]$cur.At))) { $cur.At = [string]$e.At }
                }
                elseif ((ConvertTo-RecalDate ([string]$e.At)) -gt (ConvertTo-RecalDate ([string]$cur.At))) { $one[$bk] = $e }
            } catch { $bad++ }
        }
        $raw = $one
    }
    foreach ($k in @($raw.Keys)) {
        $e = $raw[$k]
        while ($e.Items.Count -gt $max) { $e.Items.RemoveAt(0) }
        if ($e.Items.Count -eq 0) { continue }
        $arr = $e.Items.ToArray()
        $script:TargetRecal[$k] = @{ Ns = (Get-TargetRecalNs $arr (Get-TargetRecalSince $k)); N = $arr.Count; Items = $arr; XDate = [string]$e.XDate; XKey = [string]$e.XKey; Calc = [string]$e.Calc; At = [string]$e.At }   # 12.15 rc2 (C5.2) : date d oubli, relue avant (Load-Config)
        $n++
    }
    return @{ N = $n; Bad = $bad; Converted = $conv; Dropped = $drop }
}

function Export-TargetRecalSince {
    # 12.15 rc2 (C5.2) : bloc write.targetRecalSince de la configuration : « source>cible » -> date (yyyy-MM-dd HH:mm:ss),
    # cles triees ; ecrit seulement avec une entree (Save-Config) ; une version anterieure l ignore
    $o = [ordered]@{}
    if ($null -eq $script:TargetRecalSince) { return $o }
    foreach ($k in @($script:TargetRecalSince.Keys | Sort-Object)) { $v = [string]$script:TargetRecalSince[$k]; if ($v) { $o[[string]$k] = $v } }
    return $o
}

function Import-TargetRecalSince($o) {
    # 12.15 rc2 (C5.2) : bloc write.targetRecalSince -> $script:TargetRecalSince (vide d abord) ; cle « source>cible » et
    # date lisible exigees, entree illisible ignoree et comptee. A relire avant les recalages (Import-TargetRecal). Rend
    # @{ N ; Bad }
    $script:TargetRecalSince = @{}
    $n = 0; $bad = 0
    if ($null -eq $o -or $o -is [array] -or $o -is [string] -or $o -is [ValueType]) { return @{ N = 0; Bad = 0 } }
    foreach ($p in @($o.PSObject.Properties)) {
        $k = [string]$p.Name; $v = [string]$p.Value
        if (-not (Split-CrossDrive $k) -or (ConvertTo-RecalDate $v) -eq [datetime]::MinValue) { $bad++; continue }
        $script:TargetRecalSince[$k] = $v; $n++
    }
    return @{ N = $n; Bad = $bad }
}

function Export-LastTargetWrites {
    # Bloc write.lastTargetWrite2 de la configuration (12.12 rc5 : ecritures de la regle unique ; write.lastTargetWrite
    # jusqu a la rc4 ; une memoire anterieure, OldRule, y est gardee avec sa regle d origine, rule vide) :
    # « source>cible » -> memoire de la derniere ecriture pour ce lecteur
    # cible (Complete-TargetWriteMemory), cles triees ; une version anterieure ignore ce bloc. Version finale : kLearn par
    # tete (Test-TargetRecalKLearn), null pour une memoire de la rc8 qui ne l a pas (Get-TargetWriteKLearnWhy decide alors
    # d apres kSrc ; un faux ecrit a sa place la priverait de l apprentissage)
    # 12.15 rc2 (C5.4, C5.1, C5.7) : memoires plus anciennes du couple (older, meme forme sans older), empreinte (fp, fpTn,
    # fpCell), marque (brand) et correction des zones par tete (zoneDz) : ecrits seulement quand ils portent une valeur
    # (ConvertTo-TargetWriteMemCfg) ; une version anterieure lit les memes champs qu avant et ignore ceux-la
    $o = [ordered]@{}
    if ($null -eq $script:LastTargetWrites) { return $o }
    foreach ($k in @($script:LastTargetWrites.Keys | Sort-Object)) {
        $m = $script:LastTargetWrites[$k]
        if (-not $m) { continue }
        $d = ConvertTo-TargetWriteMemCfg $m
        $ol = @(foreach ($x in @($m.Older)) { if ($x) { ConvertTo-TargetWriteMemCfg $x } })
        if ($ol.Count -gt 0) { $d['older'] = $ol }
        $o[[string]$k] = $d
    }
    return $o
}

function ConvertTo-TargetWriteMemCfg($m) {
    # Memoire d ecriture (New-TargetWriteMemory) -> objet de la configuration (Export-LastTargetWrites) ; champs de la 12.14
    # dans le meme ordre, puis ceux de la 12.15 rc2 seulement quand ils portent une valeur
    $hs = [ordered]@{}
    foreach ($lk in @($m.H.Keys | Sort-Object)) {
        $h = $m.H[$lk]
        $hd = [ordered]@{ phys = [int]$h.Phys; w = [string]$h.W; o = [int]$h.O; oRecal = [double]$h.ORecal; xDate = [string]$h.XDate; xKey = [string]$h.XKey
                          k = [double]$h.K; kSrc = [string]$h.KSrc; kMeasured = [bool]$h.KMeasured; kLearn = $(if ($null -ne $h.KLearn) { [bool]$h.KLearn } else { $null })
                          zones = @(@($h.Zones) | ForEach-Object { [int]$_ }) }
        if ($h.ZoneDz -and $h.ZoneDz.Count -gt 0) { $zd = [ordered]@{}; foreach ($c in @($h.ZoneDz.Keys | ForEach-Object { [int]$_ } | Sort-Object)) { $zd["$c"] = [int]$h.ZoneDz[$c] }; $hd['zoneDz'] = $zd }
        $hs[[string]$lk] = $hd
    }
    # 12.14 : mix, pistes dont la precompensation a ete adaptee a leur longueur (Mix), comme prot
    $d = [ordered]@{ id = [string]$m.Id; date = [string]$m.Date; at = [string]$m.At; image = [string]$m.Image; prot = @(@($m.Prot) | Where-Object { $_ } | ForEach-Object { [string]$_ }); mix = @(@($m.Mix) | Where-Object { $_ } | ForEach-Object { [string]$_ }); fam = [string]$m.Fam; slow = [bool]$m.Slow
                     tracks = [int]$m.Tracks; heads = @(@($m.Heads) | ForEach-Object { [int]$_ }); verdict = [string]$m.Verdict; calc = [string]$m.Calc; rule = $(if ($m.OldRule -eq $true) { '' } else { [string]$script:TargetRule }); h = $hs }
    if ([string]$m.Brand) { $d['brand'] = [string]$m.Brand }
    $fp = @($m.Fp | Where-Object { $_ } | ForEach-Object { [string]$_ })
    if ($fp.Count -gt 0 -and [int]$m.FpTn -ge 0) { $d['fp'] = $fp; $d['fpTn'] = [int]$m.FpTn; $d['fpCell'] = [math]::Round([double]$m.FpCell, 1) }
    if ($m.Pat) { $d['pat'] = ConvertTo-PatternMemCfg $m.Pat }   # 12.15 rc3 : table par motif (143)
    if ([string]$m.Wrote) { $d['wrote'] = [string]$m.Wrote }     # 12.15 (etape 12q) : pistes ecrites (ConvertTo-TrackSpans)
    return $d
}

function Import-LastTargetWrites($o, [switch]$Legacy) {
    # Bloc write.lastTargetWrite -> $script:LastTargetWrites (vide d abord) : cle « source>cible », identifiant, date,
    # famille et une tete au moins exiges ; entree illisible ignoree et comptee. kLearn absent ou null (memoire de la rc8) :
    # KLearn $null ; kSrc absent : KSrc vide, tete qui n apprend pas (Get-TargetWriteKLearnWhy). Rend @{ N ; Bad }
    # 12.12 (rc5) : -Legacy (bloc write.lastTargetWrite d une version anterieure) ou regle autre que la regle courante :
    # OldRule, l ecriture a ete faite sous une autre regle de la courbe ecrite et sa relecture n apprend pas
    # 12.15 rc2 (C5.4) : memoires plus anciennes (older), lues comme la memoire (ConvertFrom-TargetWriteMemCfg) ; une
    # illisible est ignoree sans compter (la plus recente reste). Champs de la 12.15 rc2 absents : comme avant
    $script:LastTargetWrites = @{}
    $n = 0; $bad = 0
    if ($null -eq $o -or $o -is [array] -or $o -is [string] -or $o -is [ValueType]) { return @{ N = 0; Bad = 0 } }
    $mx = 4; if ($null -ne $script:TargetWriteMemMax) { $mx = [math]::Max(1, [int]$script:TargetWriteMemMax) }
    foreach ($p in @($o.PSObject.Properties)) {
        $k = [string]$p.Name; $v = $p.Value
        try {
            if (-not (Split-CrossDrive $k)) { $bad++; continue }
            $m = ConvertFrom-TargetWriteMemCfg $v ([bool]$Legacy)
            if (-not $m) { $bad++; continue }
            $ol = @()
            if (-not $Legacy -and $null -ne $v.older -and $v.older -is [array]) {
                foreach ($x in @($v.older)) { if ($ol.Count -ge $mx - 1) { break }; try { $om = ConvertFrom-TargetWriteMemCfg $x $false; if ($om) { $ol += , $om } } catch { } }
            }
            $m.Older = $ol
            $script:LastTargetWrites[$k] = $m
            $n++
        } catch { $bad++ }
    }
    return @{ N = $n; Bad = $bad }
}

function ConvertFrom-TargetWriteMemCfg($v, [bool]$legacy = $false) {
    # Objet de la configuration -> memoire d ecriture (Import-LastTargetWrites) ; identifiant, date, famille et une tete au
    # moins exiges, $null sinon. 12.15 rc2 : brand, fp (6 blocs au moins, sinon pas d empreinte), fpTn, fpCell, zoneDz par
    # tete ; absents : Brand '', pas d empreinte, ZoneDz vide (zones exclues de l estimation, comme avant)
    if ($null -eq $v -or $v -is [array] -or $v -is [string] -or $v -is [ValueType]) { return $null }
    if (-not [string]$v.id -or -not [string]$v.at -or -not [string]$v.fam -or $null -eq $v.h) { return $null }
    $hs = @{}
    foreach ($q in @($v.h.PSObject.Properties)) {
        $h = $q.Value
        if ([string]$q.Name -notmatch '^[01]$' -or $null -eq $h) { continue }
        $zd = @{}
        if ($null -ne $h.zoneDz -and $h.zoneDz -is [System.Management.Automation.PSCustomObject]) {
            foreach ($zp in @($h.zoneDz.PSObject.Properties)) { $zv = ConvertTo-FiniteOrNull $zp.Value; if ([string]$zp.Name -match '^\d+$' -and $null -ne $zv) { $zd[[int]$zp.Name] = [int][math]::Round([double]$zv) } }
        }
        $hs[[string]$q.Name] = @{ Phys = [int]$h.phys; W = [string]$h.w; O = [int]$h.o; ORecal = (Get-ConfigDouble $h.oRecal 0.0); XDate = [string]$h.xDate; XKey = [string]$h.xKey
                                  K = (Get-ConfigDouble $h.k 1.0); KSrc = [string]$h.kSrc; KMeasured = ($h.kMeasured -eq $true); KLearn = $(if ($null -ne $h.kLearn) { ($h.kLearn -eq $true) } else { $null })
                                  Zones = [int[]]@(@($h.zones) | Where-Object { $null -ne $_ } | ForEach-Object { [int]$_ }); ZoneDz = $zd }
    }
    if ($hs.Count -eq 0) { return $null }
    $fp = [string[]]@(@($v.fp) | Where-Object { $null -ne $_ -and [string]$_ } | ForEach-Object { [string]$_ })
    $ftn = -1; if ($null -ne $v.fpTn) { $ftn = [int]$v.fpTn }
    $fc = Get-ConfigDouble $v.fpCell 0.0
    $okFp = ($fp.Count -ge 6 -and $ftn -ge 0 -and $fc -gt 0)
    # 12.15 rc3 : pat (143) ; absent : pas de champ Pat ; illisible : Pat absent, l ecriture n apprend pas la table, et si elle
    # a ete faite avec, kLearn faux empeche deja le recalage
    $pt = $null; if ($null -ne $v.pat) { $pt = ConvertFrom-PatternMemCfg $v.pat }
    $r = @{ Id = [string]$v.id; Date = [string]$v.date; At = [string]$v.at; Image = [string]$v.image; Fam = [string]$v.fam; Slow = ($v.slow -eq $true)
              Prot = [string[]]@(@($v.prot) | Where-Object { $null -ne $_ -and [string]$_ -match '^\d+\.[01]$' } | ForEach-Object { [string]$_ })
              Mix = [string[]]@(@($v.mix) | Where-Object { $null -ne $_ -and [string]$_ -match '^\d+\.[01]$' } | ForEach-Object { [string]$_ })
              Tracks = [int]$v.tracks; Heads = [int[]]@(@($v.heads) | Where-Object { $null -ne $_ } | ForEach-Object { [int]$_ }); Verdict = [string]$v.verdict; Calc = [string]$v.calc; H = $hs
              Rule = [string]$v.rule; OldRule = [bool]($legacy -or [string]$v.rule -cne [string]$script:TargetRule)
              Brand = [string]$v.brand; Fp = $(if ($okFp) { $fp } else { $null }); FpTn = $(if ($okFp) { $ftn } else { -1 }); FpCell = $(if ($okFp) { $fc } else { 0.0 }) }
    if ($pt) { $r.Pat = $pt }
    # 12.15 (etape 12q) : wrote, liste des pistes ecrites ; absente, illisible ou en desaccord avec tracks : regle au nombre de pistes
    $wl = (ConvertFrom-TrackSpans ([string]$v.wrote)).Count; if ($wl -gt 0 -and $wl -eq [int]$v.tracks) { $r.Wrote = [string]$v.wrote }
    return $r
}
