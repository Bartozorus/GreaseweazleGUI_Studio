param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.14 : precompensation adaptee a la longueur de chaque piste d une image IPF (142-fn-precomp-longueur.ps1 ;
# Get-IpfTrackBits, 274 ; champ Mix de la memoire d une ecriture pour un lecteur cible, 172 ; Rep.AsymMix, 170 ; pistes
# ecartees de la mesure sur l image, 276 ; reglage trackLenFix, 040 et 540). Fonctions reelles de tous les modules fn,
# extraites par l arbre syntaxique et chargees par dot-source ; constantes reelles de 040 ; bouchons pour le journal et
# l enregistrement. Donnees synthetiques seulement : lecteurs « ALPHA » (qui ecrit) et « BETA » (lecteur cible), courbes,
# longueurs de piste et relectures inventees, images IPF fabriquees ici (un enregistrement CAPS et un IMGE par piste,
# aucune donnee). Attentes ecrites ici a la main d apres la regle, sans les fonctions testees :
#   t = (bits de la piste - mediane des pistes de l image) / (bits de l autre famille G - bits de la famille F), borne
#   a [0 ; 1] ; 12.15 : borne a [0 ; 2,1] (TrackLenMaxShare) pour une image standard (G plus longue que F), et au-dela
#   de 1, part ramenee a 1 quand RG n est pas plus grand que RF au cylindre ;
#   W'(c) = W(c) x (1 + t x (RG(c) / RF(c) - 1)), arrondi au ns (au pair), entre 0 et max(borne, W) ;
#   exces' = W' - D x (1 + t x (SpG / SpF - 1)).
#  B  Get-IpfTrackBits : pistes d un IPF fabrique (piste vide et piste sans bits absentes), autre image, fichier absent,
#     fichier sans signature.
#  T  part t, mesuree depuis la mediane des pistes de l image (Get-TrackLenShareRel) : bornes, piste de l autre cote
#     de la mediane, familles inversees (image a longues pistes), seuil de 0,25 a l echelle des longueurs nominales,
#     longueurs inexploitables, longueurs des familles (champ Bits des courbes, repli, incoherence), fonctions d appoint ;
#     T6 longueur de reference (Get-TrackLenRefBits, version finale) : liste vide, une valeur, nombres pair et impair,
#     ordre quelconque, chaines, $null ignores.
#  V  valeur ecrite : formule, arrondi au pair, borne max(borne, W), cas inchanges (part, W ou RF nuls), RG nul.
#  L  plan d une ecriture lente : deux tetes ; hswap ; champ Pistes et tetes ecrites ; cylindre 83 et valeur au-dela ;
#     image a longues pistes ; valeur arrondie egale, RF nul, W nul, profil d une autre forme.
#  R  plan d une ecriture rapide : cylindre aux deux pistes de meme part, pistes laissees, piste seule.
#  G  rien d adapte : aucune piste d une autre longueur (chaines recues rendues telles quelles), image aux pistes de
#     meme longueur entre les deux familles (aucune garde, aucune ligne), courbe de rapport absente ou illisible,
#     famille sans autre famille, aucune longueur.
#  J  ligne de journal : ecriture lente (francais, anglais), rapide avec pistes laissees, pistes laissees seules.
#  A  asymetrie attendue : exces des pistes adaptees (Get-TrackLenAsymExcess), cas sans valeur, lecture par
#     Get-RepAsymExcess (pistes adaptees, autres pistes inchangees).
#  W  Get-TrackLenWrite (lecture de l onglet par des objets factices) : ecriture ordinaire lente et rapide sur un IPF
#     fabrique, valeurs deja mises a l echelle ; hors champ : reglage decoche ou absent, profil force, sans --precomp,
#     codage non MFM, autre image, haute densite, champ Pistes illisible, IPF sans piste ; IPF sans piste d une autre
#     longueur : chaines identiques ; ecriture pour un lecteur cible (courbes croisees, asymetrie attendue, courbe
#     croisee ou courbe propre de l autre famille absente) ; relecture du lot A : borne de l ecriture ($wf.Hard, sinon
#     CalHardNs : W6), reecritures du controle et des zones sur les profils adaptes (Get-RepHeadSpec, Get-WriteZoneSpec :
#     W7), forme des chaines transmises et cylindres changes, un par un (W8).
#  M  champ Mix : memoire de l ecriture (New-TargetWriteMemory), configuration (aller-retour, bloc sans « mix », valeurs
#     illisibles), estimation du recalage (Get-TargetRecalReadback : hors de l estimation, toujours dans « SUPPORT
#     SAIN »), Get-TargetWriteMix.
#  K  mesure sur l image : Get-TrackLenMeasureSkip ; vraie Test-ContentMeasurable sur l IPF fabrique (raison
#     « longueur », reglage decoche : comme avant).
#  D  part depuis la mediane de l image, longueurs de piste proches de celles d images IPF courantes, courbes aux motifs
#     de 100 000 et de 105 312 bits : D1 image a longues pistes au cylindre 0 de longueur standard ; D2 longue piste
#     d une image standard (12.15 : part 2,098, loi prolongee, valeur ramenee a la borne de precompensation ; 12.14 :
#     part bornee a 1) ; D3 image standard dont toutes les pistes depassent ensemble la longueur
#     du motif : rien ; D4 piste de l autre cote de la mediane : rien ; D5 image dont la mediane est entre les deux
#     familles, avec des pistes a part : adaptees, sans garde ; D6 ecriture rapide (deux pistes d un cylindre de meme
#     part depuis la mediane) et mesure sur l image (Get-TrackLenMeasureSkip, vraie Test-ContentMeasurable) : memes
#     pistes ecartees que celles adaptees ; D7 mediane de toutes les pistes de l image, quelles que soient les pistes
#     (champ Pistes) et les tetes ecrites ; D8 ecriture rapide : parts au-dela d un ecart entier bornees a 1 avant la
#     regle des deux pistes d un cylindre ; version finale (reference = valeur centrale haute, Get-TrackLenRefBits) :
#     D9 image coupee en deux moities egales (reference dans la moitie de sa famille, comme Get-IpfCellInfo) ; D10
#     nombre pair, valeurs centrales a 4 bits l une de l autre : rien, comme avant ; D11 nombre impair : vraie mediane.
#  S  source : constantes et reglage (040), cles de traduction, ligne de la page « Parametres » (540), place de l appel
#     dans Start-ImageWrite (140 : apres les autres regles, avant les commandes) ; relecture du lot A : reglage compte
#     dans la signature de la ligne « Ce qui va se passer » (Get-WritePlanSig, 145 : S5) ; part depuis la mediane dans
#     le plan et dans la mesure, sans l ancienne fonction de part ni garde « image » (142 : S6 ; version finale :
#     reference par Get-TrackLenRefBits et non plus par Get-Median).
#  X  12.15 : loi prolongee au-dela de la famille long track (TrackLenMaxShare = 2,1) : X1 part (Get-TrackLenShareRel) :
#     1 exact, juste au-dessus, au plafond, au-dela, image a longues pistes bornee a 1, echelle nominale ; X2 valeur
#     (Get-TrackLenValue) : t = 1 et 1 + epsilon, entre 1 et 2,1, plafond, au-dela du plafond, RG egale ou sous RF, RG
#     negative, borne, W au-dela de la borne, valeurs nulles ; X3 propriete : part entre 0 et 1, part negative et image
#     a longues pistes : valeurs et parts identiques a celles de la 12.14 (fonctions de la 12.14 recopiees ici comme
#     oracle) ; X4 ecriture rapide (parts 2,05 et 2,0 ; 1,0 et 2,1 ; 0,9 et 2,1 ; 0,5 et 2,1 ; 1,2 et 1,25) ; X5
#     asymetrie attendue avec une part au-dela de 1 ; X6 piste longue au cylindre 0 d une image standard sans la borne,
#     au-dela du plafond, courbe longue sous la courbe standard au cylindre, mesure sur l image ; X7 Get-TrackLenWrite
#     sur un IPF fabrique, reglage decoche ; X8 ligne de journal (francais, anglais) ; X9 (correction 1 du lot 3) : part
#     au-dela de 1 d une piste plus courte que la famille long track de ses courbes (part relative a la reference, comme
#     en 12.14), ecriture rapide d un cylindre a une part au plus 1 et une part au-dela (valeur de la 12.14), Ext faux
#     quand la borne rend la valeur de la 12.14.
#     Lot 3b : la loi prolongee ne vaut que dans une ecriture pour un lecteur cible avec le facteur par cylindre de la
#     calibration croisee (Get-TrackLenWrite : $tgtDrive et $xp ; Get-TrackLenPlan : argument $beyond, faux par defaut).
#     Les cas qui appellent Get-TrackLenPlan pour la loi prolongee (D2 b, D5 b, X4, X6, X8, X9) lui passent $beyond ;
#     sans lui (D2 a, D5 a, X10 g), plan de la 12.14. Ecritures ordinaires par Get-TrackLenWrite (W3, D7, X7) : valeurs et
#     lignes de la 12.14. X10 : ecriture pour le lecteur cible avec le facteur (valeurs de la loi prolongee, Ext, ligne,
#     asymetrie attendue), lecteur cible sans le facteur ($xp absent), lecteur cible egal au lecteur qui ecrit
#     (Get-TargetDrive : aucun lecteur cible), ecriture rapide pour soi et pour le lecteur cible, reglage decoche, part
#     exactement 1 (Ext faux, meme valeur dans les deux regimes), champ Mix (memoire de l ecriture) inchange.
#  S7 (12.15 rc2) : constantes TrackLenMaxExcess, TrackLenExtGain, TrackLenExtMaxRatio, TrackLenExtGainSelf,
#     TrackLenExtSelfMaxNs (TrackLenMaxShare retiree), versions de calcul des calibrations (CalibCalc 12.10, CalibCalcHd
#     12.7) inchangees, appels des fonctions Get-TrackLen* limites aux modules 140, 142 et 276 (aucun module de calibration).
#  12.15 rc2 (lot C) : part bornee par la longueur relative (TrackLenMaxExcess = 0,112 : t max = max(1 ; 0,112 x reference
#     / ecart des familles)) au lieu de 2,1 ; au-dela de 1, V = V1 + Kx x (t - 1) x (V1 - W) (V1 : valeur de la part 1),
#     lecteur cible : Kx = 3,5, V au plus 3,3 x V1 ; lecteur qui ecrit pour lui-meme : Kx = 1,74, V au plus
#     max(V1, 100 ns) ; prolongation dans toute ecriture (plus seulement pour un lecteur cible avec le facteur) : X1, X2,
#     X6, X7, X10, W3 et les lignes de journal (D5, X8, X9) suivent la loi nouvelle.
#  Y  12.15 rc2 : Y1 valeur (Get-TrackLenValue : gain, rapport au plus rMax x V1, borne absolue max(V1, selfMax), RG au
#     plus RF, gain nul, borne de precompensation, rien sous la part 1) ; Y2 propriete : gain 1 sans borne (ou rMax sans
#     effet) : valeurs identiques a la rc1 (fonction de la rc1 recopiee ici comme oracle) ; Y3 propriete de la borne
#     absolue : jamais sous la valeur de la part 1 (rc1), jamais au-dela de max(part 1, 100), part 1 au-dela de 100 :
#     valeur de la rc1 ; Y4 part bornee par la longueur relative, meme longueur bornee dans deux echelles ; Y5 plans avec
#     les constantes de 040 : lecteur pour lui-meme (C1-a), lecteur dont la part 1 depasse 100 ns (inchange), borne
#     absolue qui mord, lecteur cible et rapport qui mord, lignes « limitee(s) » en francais et en anglais ; Y5e (etape 7)
#     gain d un regime a 1 : phrase « meme progression qu entre les deux familles », francais et anglais ; Y6 gain du
#     lecteur pour lui-meme a 0 (position de repli) : valeurs et ligne de la rc1 par Get-TrackLenWrite ; Y7 (C5.5)
#     Get-IpfCellInfo : indice Floor(n / 2) pour 5, 6, 7, 159 et 160 pistes, famille de l image de 159 pistes.
#  YA a YD  12.15 rc3 (P3) : loi au-dela de la part 1 sur la valeur avant ses arrondis (Get-TrackLenValue ; propriete : part au
#     plus 1 inchangee ; Get-TrackLenWrite pour soi, Get-ScaledSpecValues, et pour le lecteur cible, champ Raw de
#     Get-TargetTransferSpec, recalage et sa limite de 25 % compris).
# Non couvert ici : une ecriture et une relecture reelles (aucun gw, aucun lecteur), la fenetre et la page
# « Parametres » affichees, Start-ImageWrite executee (son texte seulement, cas S4).
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-Ast([string]$file) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $file : $(@($er)[0].Message)" }
    return $a
}
$utf8b = New-Object System.Text.UTF8Encoding($true)
$inv = [System.Globalization.CultureInfo]::InvariantCulture
$mods = Join-Path $Wt 'src\modules'
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
# Fonctions de tous les modules fn ; versions de 000 ; constantes de 040 et de 565 (mesure sur l image, cas K2)
$fns = New-Object System.Collections.Generic.List[string]
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-4]\d\d-fn-' } | Sort-Object Name)) {
    foreach ($fd in (Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)) { $fns.Add($fd.Extent.Text) }
}
$st = New-Object System.Collections.Generic.List[string]
foreach ($s in (Get-Ast (Join-Path $mods '000-entete.ps1')).EndBlock.Statements) { $t = $s.Extent.Text; if ($t -match '^\$script:(Version|VersionLabel|CalibCalc|CalibCalcHd|ContentCalc)\s*=') { $st.Add($t) } }
$gen = Join-Path $here 'gen-fonctions.ps1'
[System.IO.File]::WriteAllText($gen, ((@($fns) -join "`r`n`r`n") + "`r`n`r`n" + (@($st) -join "`r`n") + "`r`n"), $utf8b)
. $gen
. (Join-Path $mods '040-etat-formats.ps1')
. (Join-Path $mods '565-etat-contenu.ps1')

# --- Bouchons et etat ---------------------------------------------------------------------------------------------------
$script:Log = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text) { $script:Log.Add($text) }
function Save-Config { return $true }
$cmbDrive = [pscustomobject]@{ Text = 'ALPHA' }
$cmbWProfile = [pscustomobject]@{ SelectedIndex = 0 }
$cmbWFmt = [pscustomobject]@{ Text = '(auto)' }
$txtWTracks = [pscustomobject]@{ Text = '' }
$txtWFile = [pscustomobject]@{ Text = '' }
$chkWHard = [pscustomobject]@{ Checked = $false }; $chkWTG43 = [pscustomobject]@{ Checked = $false }
$chkWLevel = [pscustomobject]@{ Checked = $false }; $cmbWCalMode = [pscustomobject]@{ SelectedIndex = 1 }
$script:CurveKeys = @('std', 'long', 'std_h0', 'std_h1', 'long_h0', 'long_h1', 'hd', 'hd_h0', 'hd_h1')
$script:PrecompCurves = @{}; $script:DriveCurves = @{}; $script:TargetDrives = @{}; $script:ContentMeasures = @(); $script:LastTargetWrites = @{}
$script:ScpStatsOk = $true; $script:FileMemo = $null
$script:CalHardNsUser = 140; $script:CalHardNs = 140; $script:CalHardAuto = $false
$D = '10/12/2026 09:00'
function Near($a, [double]$b) { return ($null -ne $a -and [math]::Abs([double]$a - $b) -lt 1e-9) }
function New-TlCurve([string]$drive, [string]$tgt, $head, [string]$spec, $bits = $null, [string]$famName = 'Standard 2 us') {
    $c = @{ Drive = $drive; Target = $tgt; Head = $head; Date = $D; Spec = $spec; Method = 'motif'; Calc = $script:CalibCalc; Test = 'fine'; Family = $famName }
    if ($null -ne $bits) { $c['Bits'] = $bits }
    return $c
}
function New-TlBits([int]$nCyl = 80, [int64]$base = 100000, $over = $null) {
    # Longueurs de piste d une image : $nCyl cylindres, deux tetes, $base bits ; $over : 'c.h' -> bits ($null : piste absente)
    $b = @{}
    for ($c = 0; $c -lt $nCyl; $c++) { foreach ($h in 0, 1) { $b["$c.$h"] = [int64]$base } }
    if ($over) { foreach ($k in @($over.Keys)) { if ($null -eq $over[$k]) { $b.Remove([string]$k) } else { $b[[string]$k] = [int64]$over[$k] } } }
    return $b
}
function Get-TlTrk($p, [string]$k) {
    $a = $p.Tracks[$k]
    if (-not $a) { return "${k}:-" }
    return ('{0}:{1}>{2}@{3}/t{4}' -f $k, $a.Old, $a.New, $a.Phys, ([double]$a.T).ToString('0.###', $inv))
}
function Get-TlDigest($p) { return ((@($p.Mix) | ForEach-Object { Get-TlTrk $p ([string]$_) }) -join ' ') }
function Get-TlFirst($p) { return ((@($p.First.Keys | Sort-Object) | ForEach-Object { $o = $p.First[$_]; "${_}=c$($o.Cyl):$($o.Old)>$($o.New)" }) -join ' ') }
function Test-SameRef($a, $b) { return [object]::ReferenceEquals($a, $b) }
# Courbes : famille standard (F) et long track (G), tetes 0 et 1 ; rapports G/F de la tete 0 : 1,2 (cylindres 0 a 39),
# 1,25 (40 a 69), 1,5 (70 et au-dela) ; tete 1 : 1,1 / 1,2 / 1,3. Longueurs des motifs : 100 000 et 105 000 bits
$F0 = '0=100:40=80:70=60'; $F1 = '0=90:40=70:70=50'
$G0 = '0=120:40=100:70=90'; $G1 = '0=99:40=84:70=65'
$LT = 'Long track 1,89 us'
$rfS = @((New-TlCurve 'ALPHA' '' 0 $F0 100000), (New-TlCurve 'ALPHA' '' 1 $F1 100000))
$rgS = @((New-TlCurve 'ALPHA' '' 0 $G0 105000 $LT), (New-TlCurve 'ALPHA' '' 1 $G1 105000 $LT))
$map = @{ 0 = 0; 1 = 1 }
# Image standard de 80 cylindres : 0.0 et 0.1 a 105 000 bits (t = 1), 10.0 a 101 250 (t = 0,25, le seuil), 40.1 a
# 102 500 (t = 0,5), 79.0 a 101 200 (t = 0,24 : sous le seuil)
$overS = @{ '0.0' = 105000; '0.1' = 105000; '10.0' = 101250; '40.1' = 102500; '79.0' = 101200 }
$bitsS = New-TlBits 80 100000 $overS

# =====================================================================================================================
# B : Get-IpfTrackBits
function Set-TlBE32([byte[]]$b, [int]$o, [int64]$v) { $b[$o] = [byte](($v -shr 24) -band 255); $b[$o + 1] = [byte](($v -shr 16) -band 255); $b[$o + 2] = [byte](($v -shr 8) -band 255); $b[$o + 3] = [byte]($v -band 255) }
function New-TlIpf([string]$path, [int]$nCyl, $bits, $empty = @()) {
    # IPF minimal : CAPS (12 octets), puis un IMGE (80 octets) par piste : cylindre (+12), tete (+16), densite 2 (+20),
    # bits de la piste (+48), nombre de blocs (+52 : 11, ou 0 pour une piste vide de $empty), cle des donnees (+64).
    # $bits : 'c.h' -> bits ; piste absente de la table : IMGE de 0 bit
    $ms = New-Object System.IO.MemoryStream
    $h = New-Object byte[] 12; [System.Text.Encoding]::ASCII.GetBytes('CAPS').CopyTo($h, 0); Set-TlBE32 $h 4 12; $ms.Write($h, 0, 12)
    $i = 0
    for ($c = 0; $c -lt $nCyl; $c++) {
        foreach ($hd in 0, 1) {
            $i++; $k = "$c.$hd"
            $nb = if ($bits.ContainsKey($k)) { [int64]$bits[$k] } else { [int64]0 }
            $bl = if (@($empty) -contains $k) { 0 } else { 11 }
            $r = New-Object byte[] 80; [System.Text.Encoding]::ASCII.GetBytes('IMGE').CopyTo($r, 0); Set-TlBE32 $r 4 80
            Set-TlBE32 $r 12 $c; Set-TlBE32 $r 16 $hd; Set-TlBE32 $r 20 2; Set-TlBE32 $r 36 2300; Set-TlBE32 $r 48 $nb; Set-TlBE32 $r 52 $bl; Set-TlBE32 $r 64 $i
            $ms.Write($r, 0, 80)
        }
    }
    [System.IO.File]::WriteAllBytes($path, $ms.ToArray()); $ms.Dispose()
}
$imgDir = Join-Path $here 'img'
if (-not (Test-Path -LiteralPath $imgDir)) { [void](New-Item -ItemType Directory -Path $imgDir -Force) }
# melange.ipf : longueurs de $bitsS ; piste 12.1 vide (0 bloc) ; piste 13.1 sans bits
$ipfS = Join-Path $imgDir 'melange.ipf'
$bitsF = New-TlBits 80 100000 $overS; $bitsF.Remove('13.1')
New-TlIpf $ipfS 80 $bitsF @('12.1')
$ipfU = Join-Path $imgDir 'uniforme.ipf'; New-TlIpf $ipfU 80 (New-TlBits 80 100000 @{ '79.0' = 101200 })
# entre-deux.ipf : pistes de 102 122 bits (mediane entre les longueurs des deux familles ; cellule de 1 958 ns : famille
# standard) ; pistes a part : 3.1 de 107 500 bits et 7.0 de 104 778 bits ; 9.0 de 99 466 bits, plus courte que la mediane
$overM = @{ '3.1' = 107500; '7.0' = 104778; '9.0' = 99466 }
$ipfM = Join-Path $imgDir 'entre-deux.ipf'; New-TlIpf $ipfM 80 (New-TlBits 80 102122 $overM)
$ipfV = Join-Path $imgDir 'vide.ipf'; $hv = New-Object byte[] 12; [System.Text.Encoding]::ASCII.GetBytes('CAPS').CopyTo($hv, 0); Set-TlBE32 $hv 4 12; [System.IO.File]::WriteAllBytes($ipfV, $hv)
$ipfX = Join-Path $imgDir 'sans-signature.ipf'; [System.IO.File]::WriteAllBytes($ipfX, (New-Object byte[] 256))
$adf = Join-Path $imgDir 'essai.adf'; [System.IO.File]::WriteAllBytes($adf, (New-Object byte[] 901120))
$b1 = Get-IpfTrackBits $ipfS
Chk 'B1' ($b1 -is [hashtable] -and $b1.Count -eq 158 -and [int64]$b1['0.0'] -eq 105000 -and [int64]$b1['0.1'] -eq 105000 -and [int64]$b1['10.0'] -eq 101250 -and [int64]$b1['40.1'] -eq 102500 -and [int64]$b1['79.0'] -eq 101200 -and [int64]$b1['79.1'] -eq 100000 -and
          -not $b1.ContainsKey('12.1') -and -not $b1.ContainsKey('13.1') -and $b1['1.0'] -is [int64]) "IPF fabrique de 160 pistes : $($b1.Count) longueurs (158 : piste vide 12.1 et piste sans bits 13.1 absentes), 0.0 $($b1['0.0']), 10.0 $($b1['10.0']), 40.1 $($b1['40.1']), 79.1 $($b1['79.1'])"
$b2 = @((Get-IpfTrackBits $adf).Count, (Get-IpfTrackBits (Join-Path $imgDir 'absent.ipf')).Count, (Get-IpfTrackBits $ipfX).Count, (Get-IpfTrackBits $ipfV).Count, (Get-IpfTrackBits '').Count)
Chk 'B2' (($b2 -join ',') -ceq '0,0,0,0,0' -and (Get-IpfTrackBits $adf) -is [hashtable]) "table vide : image ADF, fichier absent, fichier sans signature CAPS, IPF sans piste, chemin vide ($($b2 -join ','))"

# =====================================================================================================================
# T : part t, mesuree depuis la mediane des pistes de l image, a l echelle de l ecart entre les longueurs des deux familles
# T1 : image standard. Mediane a la longueur de la famille (echelle 100 000 vers 105 000 bits) : 100 000 -> 0 ; 99 000
# -> 0 (borne) ; 102 500 -> 0,5 ; 105 000 -> 1 ; 110 000 -> 2 (12.15 : sous la borne de 2,1 ; 12.14 : 1) ; 101 250 ->
# 0,25. Mediane a 101 208 bits (echelle 100 000 vers 105 312 bits : 5 312 bits) : 101 208 -> 0 ; 101 707 -> 499 / 5 312 =
# 0,094 ; 102 536 -> 1 328 / 5 312 = 0,25 ; 106 520 -> 1 ; 111 408 -> 10 200 / 5 312 = 1,920 (12.15 ; 12.14 : 1) ;
# 98 000, plus courte que la mediane -> 0 ; 100 000, la longueur de la famille -> 0 (rien n est extrapole de l autre
# cote de la mediane)
$t1 = @((Get-TrackLenShareRel 100000 100000 100000 105000), (Get-TrackLenShareRel 99000 100000 100000 105000), (Get-TrackLenShareRel 102500 100000 100000 105000), (Get-TrackLenShareRel 105000 100000 100000 105000), (Get-TrackLenShareRel 110000 100000 100000 105000), (Get-TrackLenShareRel 101250 100000 100000 105000))
$t1m = @((Get-TrackLenShareRel 101208 101208 100000 105312), (Get-TrackLenShareRel 101707 101208 100000 105312), (Get-TrackLenShareRel 102536 101208 100000 105312), (Get-TrackLenShareRel 106520 101208 100000 105312), (Get-TrackLenShareRel 111408 101208 100000 105312), (Get-TrackLenShareRel 98000 101208 100000 105312), (Get-TrackLenShareRel 100000 101208 100000 105312))
Chk 'T1' ((Near $t1[0] 0) -and (Near $t1[1] 0) -and (Near $t1[2] 0.5) -and (Near $t1[3] 1) -and (Near $t1[4] 2) -and (Near $t1[5] 0.25) -and $t1m.Count -eq 7 -and
          (Near $t1m[0] 0) -and (Near $t1m[1] (499 / 5312)) -and $t1m[1] -lt $script:TrackLenMinShare -and (Near $t1m[2] 0.25) -and (Near $t1m[3] 1) -and (Near $t1m[4] (10200 / 5312)) -and (Near $t1m[5] 0) -and (Near $t1m[6] 0)) "image standard, mediane 100 000 (100 000 vers 105 000 bits) : 100 000 -> $($t1[0]) ; 99 000 -> $($t1[1]) (borne) ; 102 500 -> $($t1[2]) ; 105 000 -> $($t1[3]) ; 110 000 -> $($t1[4]) ; 101 250 -> $($t1[5]) ; mediane 101 208 (echelle de 5 312 bits) : 101 208 -> $($t1m[0]) ; 101 707 -> $([math]::Round($t1m[1], 4)) ; 102 536 -> $($t1m[2]) ; 106 520 -> $($t1m[3]) ; 111 408 -> $([math]::Round($t1m[4], 4)) ; 98 000 -> $($t1m[5]) ; 100 000 -> $($t1m[6])"
# T2 : image a longues pistes (echelle negative). Mediane a la longueur de la famille (105 000 vers 100 000 bits) :
# 105 000 -> 0 ; 100 000 -> 1 ; 102 500 -> 0,5 ; 106 000 -> 0 (borne) ; 99 000 -> 1 (borne) ; 103 750 -> 0,25. Mediane a
# 105 560 bits (105 312 vers 100 000 bits) : 100 320 -> 5 240 / 5 312 = 0,98645 ; 100 296 -> 5 264 / 5 312 = 0,99096 ;
# 105 560 -> 0 ; 106 000, plus longue que la mediane -> 0 ; 105 312, la longueur de la famille, 248 bits sous la
# mediane -> 248 / 5 312 = 0,047 ; 104 232 -> 1 328 / 5 312 = 0,25
$t2 = @((Get-TrackLenShareRel 105000 105000 105000 100000), (Get-TrackLenShareRel 100000 105000 105000 100000), (Get-TrackLenShareRel 102500 105000 105000 100000), (Get-TrackLenShareRel 106000 105000 105000 100000), (Get-TrackLenShareRel 99000 105000 105000 100000), (Get-TrackLenShareRel 103750 105000 105000 100000))
$t2m = @((Get-TrackLenShareRel 100320 105560 105312 100000), (Get-TrackLenShareRel 100296 105560 105312 100000), (Get-TrackLenShareRel 105560 105560 105312 100000), (Get-TrackLenShareRel 106000 105560 105312 100000), (Get-TrackLenShareRel 105312 105560 105312 100000), (Get-TrackLenShareRel 104232 105560 105312 100000))
Chk 'T2' ((Near $t2[0] 0) -and (Near $t2[1] 1) -and (Near $t2[2] 0.5) -and (Near $t2[3] 0) -and (Near $t2[4] 1) -and (Near $t2[5] 0.25) -and $t2m.Count -eq 6 -and
          (Near $t2m[0] (5240 / 5312)) -and (Near $t2m[1] (5264 / 5312)) -and (Near $t2m[2] 0) -and (Near $t2m[3] 0) -and (Near $t2m[4] (248 / 5312)) -and (Near $t2m[5] 0.25)) "image a longues pistes, mediane 105 000 (105 000 vers 100 000 bits) : 105 000 -> $($t2[0]) ; 100 000 -> $($t2[1]) ; 102 500 -> $($t2[2]) ; 106 000 -> $($t2[3]) (borne) ; 99 000 -> $($t2[4]) (borne) ; 103 750 -> $($t2[5]) ; mediane 105 560 (105 312 vers 100 000 bits) : 100 320 -> $([math]::Round($t2m[0], 5)) ; 100 296 -> $([math]::Round($t2m[1], 5)) ; 105 560 -> $($t2m[2]) ; 106 000 -> $($t2m[3]) ; 105 312 -> $([math]::Round($t2m[4], 3)) ; 104 232 -> $($t2m[5])"
# T3 : echelle des longueurs nominales (040 : 100 000 et 105 500 bits, ecart de 5 500 bits). Image standard de pistes
# AmigaDOS (mediane 101 344 bits) : la piste de la longueur mediane a la part 0 ; 102 719 -> 1 375 / 5 500 = 0,25, le
# seuil : adaptee ; 102 718 -> 1 374 / 5 500 = 0,2498 : inchangee. Image a longues pistes (mediane 105 560) : piste de
# 101 344 bits -> 4 216 / 5 500 = 0,767 : adaptee. Longueur inexploitable (piste, mediane ou famille nulle ou negative,
# familles de meme longueur) : 0
$t3a = Get-TrackLenShareRel 101344 101344 $script:TrackLenStdBits $script:TrackLenLongBits
$t3s = Get-TrackLenShareRel 102719 101344 $script:TrackLenStdBits $script:TrackLenLongBits
$t3u = Get-TrackLenShareRel 102718 101344 $script:TrackLenStdBits $script:TrackLenLongBits
$t3b = Get-TrackLenShareRel 101344 105560 $script:TrackLenLongBits $script:TrackLenStdBits
$t3z = @((Get-TrackLenShareRel 0 100000 100000 105000), (Get-TrackLenShareRel (-5) 100000 100000 105000), (Get-TrackLenShareRel 102000 0 100000 105000), (Get-TrackLenShareRel 102000 (-7) 100000 105000), (Get-TrackLenShareRel 102000 100000 0 105000), (Get-TrackLenShareRel 102000 100000 100000 0),
         (Get-TrackLenShareRel 102000 100000 (-3) 105000), (Get-TrackLenShareRel 102000 100000 100000 100000))
Chk 'T3' ($script:TrackLenStdBits -eq 100000 -and $script:TrackLenLongBits -eq 105500 -and $script:TrackLenMinShare -eq 0.25 -and (Near $t3a 0) -and (Near $t3s 0.25) -and $t3s -ge $script:TrackLenMinShare -and (Near $t3u (1374 / 5500)) -and $t3u -lt $script:TrackLenMinShare -and
          (Near $t3b (4216 / 5500)) -and $t3b -ge $script:TrackLenMinShare -and $t3z.Count -eq 8 -and @($t3z | Where-Object { $_ -ne 0 }).Count -eq 0 -and $t3a -is [double] -and $t3z[0] -is [double]) "echelle nominale de 5 500 bits : image standard de mediane 101 344 : piste mediane $t3a ; 102 719 -> $t3s (le seuil de $($script:TrackLenMinShare) : adaptee) ; 102 718 -> $([math]::Round($t3u, 4)) (inchangee) ; image a longues pistes de mediane 105 560 : 101 344 -> $([math]::Round($t3b, 3)) (adaptee) ; piste, mediane ou famille nulle ou negative, familles egales : 0"
$fb1 = Get-TrackLenFamilyBits 'std' $rfS[0] $rgS[0]; $fb2 = Get-TrackLenFamilyBits 'long' $rgS[0] $rfS[0]
$fb3 = Get-TrackLenFamilyBits 'std' (New-TlCurve 'ALPHA' '' 0 $F0) $null; $fb4 = Get-TrackLenFamilyBits 'long' $null $null
$fb5 = Get-TrackLenFamilyBits 'std' (New-TlCurve 'ALPHA' '' 0 $F0 100000) (New-TlCurve 'ALPHA' '' 0 $G0 99000 $LT)
$fb6 = Get-TrackLenFamilyBits 'long' (New-TlCurve 'ALPHA' '' 0 $G0 100000 $LT) (New-TlCurve 'ALPHA' '' 0 $F0 100000)
$fb7 = Get-TrackLenFamilyBits 'hd' $rfS[0] $rgS[0]; $fb8 = Get-TrackLenFamilyBits 'std' (New-TlCurve 'ALPHA' '' 0 $F0 0) (New-TlCurve 'ALPHA' '' 0 $G0 (-3) $LT)
Chk 'T4' ($fb1.F -eq 100000 -and $fb1.G -eq 105000 -and $fb2.F -eq 105000 -and $fb2.G -eq 100000 -and $fb3.F -eq 100000 -and $fb3.G -eq 105500 -and $fb4.F -eq 105500 -and $fb4.G -eq 100000 -and
          $fb5.F -eq 100000 -and $fb5.G -eq 105500 -and $fb6.F -eq 105500 -and $fb6.G -eq 100000 -and $fb7.F -eq 0 -and $fb7.G -eq 0 -and $fb8.F -eq 100000 -and $fb8.G -eq 105500) "longueurs des familles : champ Bits des courbes ($($fb1.F)/$($fb1.G), image a longues pistes $($fb2.F)/$($fb2.G)) ; sans Bits ou Bits nul : constantes ($($fb3.F)/$($fb3.G), $($fb4.F)/$($fb4.G)) ; long track pas plus longue que la standard : constantes ($($fb5.F)/$($fb5.G), $($fb6.F)/$($fb6.G)) ; haute densite : $($fb7.F)/$($fb7.G)"
$t5 = [ordered]@{}
$t5['autre famille'] = ((Get-TrackLenOther 'std') -ceq 'long' -and (Get-TrackLenOther 'long') -ceq 'std' -and (Get-TrackLenOther 'hd') -ceq '' -and (Get-TrackLenOther '') -ceq '')
$t5['profil lisible'] = ((Test-TrackLenSpec '0=100:40=80') -and (Test-TrackLenSpec '0=100') -and (Test-TrackLenSpec ' 0 = 100 : 40 = 80 ') -and -not (Test-TrackLenSpec '') -and -not (Test-TrackLenSpec 'S0=61') -and
                         -not (Test-TrackLenSpec '0=100:type=x') -and -not (Test-TrackLenSpec '0=100:') -and -not (Test-TrackLenSpec '0=1.5'))
$one = @((New-TlCurve 'ALPHA' '' $null '0=95' 100000))
$t5['courbe de la tete'] = ((Test-SameRef (Get-TrackLenCurve $rfS 0) $rfS[0]) -and (Test-SameRef (Get-TrackLenCurve $rfS 1) $rfS[1]) -and (Test-SameRef (Get-TrackLenCurve $one 0) $one[0]) -and (Test-SameRef (Get-TrackLenCurve $one 1) $one[0]) -and
                            $null -eq (Get-TrackLenCurve @() 0) -and $null -eq (Get-TrackLenCurve $null 1) -and $null -eq (Get-TrackLenCurve @($null) 0) -and $null -eq (Get-TrackLenCurve @((New-TlCurve 'ALPHA' '' 0 'XL=95')) 0))
$t5Bad = @($t5.Keys | Where-Object { -not $t5[$_] })
Chk 'T5' ($t5Bad.Count -eq 0) "fonctions d appoint : $(@($t5.Keys) -join ' ; ') ; ecarts : $(if ($t5Bad.Count) { $t5Bad -join ', ' } else { 'aucun' })"
# T6 (version finale) : longueur de reference des pistes d une image (Get-TrackLenRefBits) : valeurs triees, indice
# Floor(n / 2). Attentes a la main : rien, $null, @($null) -> 0 ; 100 -> 100 ; 4, 2, 3, 1 (tri 1 2 3 4, indice 2) -> 3
# (Get-Median : 2,5) ; 105 672, 100 400 (indice 1) -> 105 672 ; 3, 1, 2 (indice 1) -> 2 ([int](1,5) = 2 donnerait 3) ;
# 5, 1, 4, 2, 3 (indice 2) -> 3 ; table de hachage 101 212 / 101 208 -> 101 212 ; chaines '102000', '99000' triees
# comme nombres -> 102 000 (triees comme textes : 99 000) ; 5, $null, 1 ($null ignore : 1 5, indice 1) -> 5
$t6 = [ordered]@{}
$t6['vide, $null, @($null) : 0'] = ((Get-TrackLenRefBits @()) -eq 0 -and (Get-TrackLenRefBits $null) -eq 0 -and (Get-TrackLenRefBits @($null)) -eq 0 -and (Get-TrackLenRefBits @()) -is [double])
$t6['une valeur'] = ((Get-TrackLenRefBits @(100)) -eq 100 -and (Get-TrackLenRefBits 100) -eq 100)
$t6['pair : valeur centrale haute'] = ((Get-TrackLenRefBits @(4, 2, 3, 1)) -eq 3 -and (Get-TrackLenRefBits @(105672, 100400)) -eq 105672 -and (Get-TrackLenRefBits @([int64]105672, [int64]100400)) -is [double])
$t6['impair : mediane'] = ((Get-TrackLenRefBits @(3, 1, 2)) -eq 2 -and (Get-TrackLenRefBits @(5, 1, 4, 2, 3)) -eq 3)
$t6['valeurs d une table'] = ((Get-TrackLenRefBits @(@{ a = [int64]101212; b = [int64]101208 }.Values)) -eq 101212)
$t6['chaines triees comme nombres'] = ((Get-TrackLenRefBits @('102000', '99000')) -eq 102000)
$t6['$null ignore'] = ((Get-TrackLenRefBits @(5, $null, 1)) -eq 5)
$t6Bad = @($t6.Keys | Where-Object { -not $t6[$_] })
Chk 'T6' ($t6Bad.Count -eq 0) "longueur de reference (Get-TrackLenRefBits) : $(@($t6.Keys) -join ' ; ') ; 4,2,3,1 -> $(Get-TrackLenRefBits @(4, 2, 3, 1)) ; 3,1,2 -> $(Get-TrackLenRefBits @(3, 1, 2)) ; ecarts : $(if ($t6Bad.Count) { $t6Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
# V : valeur ecrite. Attentes a la main : 100 x 1,2 = 120 ; 100 x (1 + 0,5 x 0,2) = 110 ; 100 x 1,05 = 105 ;
# 45 x 1,05 = 47,25 -> 47 ; 50 x 1,05 = 52,5 -> 52 (au pair) ; 30 x 1,05 = 31,5 -> 32 (au pair) ; 120 x (100 / 120) = 100 ;
# part 2 (12.15, loi prolongee) : 100 x (1 + 2 x 0,2) = 140 (12.14 : part bornee a 1, 120)
$v1 = @((Get-TrackLenValue 100 1 100 120 140), (Get-TrackLenValue 100 0.5 100 120 140), (Get-TrackLenValue 100 0.25 100 120 140), (Get-TrackLenValue 45 0.5 100 110 140), (Get-TrackLenValue 50 0.5 100 110 140),
        (Get-TrackLenValue 30 0.5 100 110 140), (Get-TrackLenValue 120 1 120 100 140), (Get-TrackLenValue 100 2 100 120 140))
Chk 'V1' (($v1 -join ',') -ceq '120,110,105,47,52,32,100,140' -and $v1[0] -is [int]) "W' = W x (1 + t x (RG / RF - 1)) arrondi au ns, au pair : $($v1 -join ', ') (120, 110, 105, 47, 52, 32, 100 ; part 2, loi prolongee : 140)"
# Borne : 130 x 1,2 = 156 -> 140 ; W deja au-dela de la borne (150) : 180 -> 150, jamais abaissee par la borne ;
# W au-dela de la borne et rapport sous 1 : 150 x 0,5 = 75 ; 116 x 1,2 = 139,2 -> 139 ; 117 x 1,2 = 140,4 -> 140
$v2 = @((Get-TrackLenValue 130 1 100 120 140), (Get-TrackLenValue 150 1 100 120 140), (Get-TrackLenValue 150 1 100 50 140), (Get-TrackLenValue 116 1 100 120 140), (Get-TrackLenValue 117 1 100 120 140))
Chk 'V2' (($v2 -join ',') -ceq '140,150,75,139,140') "borne max(borne, W), borne 140 : $($v2 -join ', ') (140 ; 150 ; 75 ; 139 ; 140)"
# Inchangee : part nulle ou negative, W nul ou negatif, RF nul ou negatif ; RG nul ou negatif : 100 x (1 - t)
$v3 = @((Get-TrackLenValue 100 0 100 120 140), (Get-TrackLenValue 100 (-0.5) 100 120 140), (Get-TrackLenValue 0 1 100 120 140), (Get-TrackLenValue (-4) 1 100 120 140), (Get-TrackLenValue 100 1 0 120 140), (Get-TrackLenValue 100 1 (-10) 120 140),
        (Get-TrackLenValue 100 1 100 0 140), (Get-TrackLenValue 100 0.5 100 0 140), (Get-TrackLenValue 100 1 100 (-20) 140))
Chk 'V3' (($v3 -join ',') -ceq '100,100,0,-4,100,100,0,50,0') "inchangee : part nulle ou negative, W nul ou negatif, RF nul ou negatif ; RG nul ou negatif : 0 a t = 1, 50 a t = 0,5 ($($v3 -join ', '))"

# =====================================================================================================================
# L : plan d une ecriture lente (un profil par tete)
# L1 : tete 0 : 0.0 (t 1) 100 x 1,2 = 120 ; 10.0 (t 0,25) 100 x 1,05 = 105 ; tete 1 : 0.1 (t 1) 90 x 1,1 = 99 ; 40.1
# (t 0,5) 70 x (1 + 0,5 x 0,2) = 77 ; 79.0 (t 0,24) inchangee
$pL = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
$l1 = [ordered]@{}
$l1['plan actif, familles, longueurs'] = ($pL.On -eq $true -and [string]$pL.Why -ceq '' -and [string]$pL.Fam -ceq 'std' -and [string]$pL.Other -ceq 'long' -and $pL.BitsF -eq 100000 -and $pL.BitsG -eq 105000 -and $pL.MedBits -eq 100000)
$l1['pistes adaptees'] = ((Get-TlDigest $pL) -ceq '0.0:100>120@0/t1 0.1:90>99@1/t1 10.0:100>105@0/t0.25 40.1:70>77@1/t0.5' -and $pL.Mix -is [string[]])
$l1['profils par tete'] = ([string]$pL.Specs[0] -ceq '0=120:1=100:10=105:11=100:40=80:70=60' -and [string]$pL.Specs[1] -ceq '0=99:1=90:40=77:41=70:70=50')
$l1['pistes concernees, aucune laissee'] = ((@($pL.Concerned) -join ',') -ceq '0.0,0.1,10.0,40.1' -and @($pL.Left).Count -eq 0)
$l1['premier cylindre de chaque tete'] = ((Get-TlFirst $pL) -ceq '0=c0:100>120 1=c0:90>99')
$l1['piste sous le seuil inchangee'] = (-not $pL.Tracks.ContainsKey('79.0') -and (Get-SpecValue ([string]$pL.Specs[0]) 79) -eq 60 -and (Get-SpecValue ([string]$pL.Specs[0]) 120) -eq 60)
$l1Bad = @($l1.Keys | Where-Object { -not $l1[$_] })
Chk 'L1' ($l1Bad.Count -eq 0) "ecriture lente, deux tetes : $(Get-TlDigest $pL) ; tete 0 « $($pL.Specs[0]) », tete 1 « $($pL.Specs[1]) » ; ecarts : $(if ($l1Bad.Count) { $l1Bad -join ', ' } else { 'aucun' })"
# L2 : hswap (tete logique 0 ecrite par la tete physique 1) : 0.0 : 90 x 1,1 = 99 ; 10.0 : 90 x 1,025 = 92,25 -> 92 ;
# 0.1 (tete physique 0) : 100 x 1,2 = 120 ; 40.1 : 80 x (1 + 0,5 x 0,25) = 90
$pH = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } @{ 0 = 1; 1 = 0 } @(0, 1) $null $rfS $rgS 140
Chk 'L2' ((Get-TlDigest $pH) -ceq '0.0:90>99@1/t1 0.1:100>120@0/t1 10.0:90>92@1/t0.25 40.1:80>90@0/t0.5' -and [string]$pH.Specs[0] -ceq '0=120:1=100:40=90:41=80:70=60' -and [string]$pH.Specs[1] -ceq '0=99:1=90:10=92:11=90:40=70:70=50' -and
          (Get-TlFirst $pH) -ceq '0=c0:90>99 1=c0:100>120') "hswap : $(Get-TlDigest $pH) ; tete physique 0 « $($pH.Specs[0]) », tete physique 1 « $($pH.Specs[1]) » ; premier cylindre par tete logique : $(Get-TlFirst $pH)"
# L3 : champ Pistes (c=0-9 : cylindres 0 a 9) et tetes ecrites ; champ illisible : rien
$pS1 = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) (Get-TSpecSelection 'c=0-9') $rfS $rgS 140
$pS2 = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(1) $null $rfS $rgS 140
$pS3 = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0) (Get-TSpecSelection 'c=0-9:h=0') $rfS $rgS 140
$selBad = Get-TSpecSelection 'c=abc'
$pS4 = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $selBad $rfS $rgS 140
$l3 = ((@($pS1.Mix) -join ',') -ceq '0.0,0.1' -and [string]$pS1.Specs[0] -ceq '0=120:1=100:40=80:70=60' -and [string]$pS1.Specs[1] -ceq '0=99:1=90:40=70:70=50' -and
       (@($pS2.Mix) -join ',') -ceq '0.1,40.1' -and (Test-SameRef $pS2.Specs[0] $F0) -and [string]$pS2.Specs[1] -ceq '0=99:1=90:40=77:41=70:70=50' -and
       (@($pS3.Mix) -join ',') -ceq '0.0' -and (Test-SameRef $pS3.Specs[1] $F1) -and
       $selBad.Ok -eq $false -and $pS4.On -eq $false -and @($pS4.Concerned).Count -eq 0 -and (Test-SameRef $pS4.Specs[0] $F0) -and (Test-SameRef $pS4.Specs[1] $F1))
Chk 'L3' $l3 "champ Pistes c=0-9 : $(@($pS1.Mix) -join ', ') ; tete 1 seule : $(@($pS2.Mix) -join ', ') (profil de la tete 0 rendu tel quel) ; c=0-9:h=0 : $(@($pS3.Mix) -join ', ') ; champ illisible : rien"
# L4 : piste adaptee au cylindre 83 (image de 84 cylindres) : 60 x 1,5 = 90 ; le profil reconstruit rend la valeur recue
# au-dela (gw garde la derniere valeur)
$pE = Get-TrackLenPlan (New-TlBits 84 100000 @{ '83.0' = 105000 }) 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
Chk 'L4' ((Get-TlDigest $pE) -ceq '83.0:60>90@0/t1' -and [string]$pE.Specs[0] -ceq '0=100:40=80:70=60:83=90:84=60' -and (Get-SpecValue ([string]$pE.Specs[0]) 82) -eq 60 -and (Get-SpecValue ([string]$pE.Specs[0]) 83) -eq 90 -and
          (Get-SpecValue ([string]$pE.Specs[0]) 84) -eq 60 -and (Get-SpecValue ([string]$pE.Specs[0]) 120) -eq 60 -and (Test-SameRef $pE.Specs[1] $F1)) "cylindre 83 : $(Get-TlDigest $pE) ; profil « $($pE.Specs[0]) » : valeur recue (60) au-dela"
# L5 : image a longues pistes (105 000 bits), familles inversees : 0.0 et 0.1 standard (t 1) : 120 x 100/120 = 100 ;
# 99 x 90/99 = 90 ; 20.1 a 103 750 (t 0,25) : 99 x (1 + 0,25 x (90/99 - 1)) = 96,75 -> 97 ; 30.0 a 104 000 (t 0,2) et
# 50.0 a 106 000 (plus longue : t 0) inchangees
$bitsL = New-TlBits 80 105000 @{ '0.0' = 100000; '0.1' = 100000; '20.1' = 103750; '30.0' = 104000; '50.0' = 106000 }
$pG = Get-TrackLenPlan $bitsL 'long' $true @{ 0 = $G0; 1 = $G1 } $map @(0, 1) $null $rgS $rfS 140
Chk 'L5' ($pG.On -and [string]$pG.Other -ceq 'std' -and $pG.BitsF -eq 105000 -and $pG.BitsG -eq 100000 -and (Get-TlDigest $pG) -ceq '0.0:120>100@0/t1 0.1:99>90@1/t1 20.1:99>97@1/t0.25' -and
          [string]$pG.Specs[0] -ceq '0=100:1=120:40=100:70=90' -and [string]$pG.Specs[1] -ceq '0=90:1=99:20=97:21=99:40=84:70=65') "image a longues pistes : $(Get-TlDigest $pG) ; tete 0 « $($pG.Specs[0]) », tete 1 « $($pG.Specs[1]) »"
# L6 : a) courbes des deux familles egales : regle appliquee, valeur egale, piste dans Mix, chaine recue rendue telle
# quelle ; b) RF nul au cylindre 0 : 0.0 inchangee, hors de Mix ; c) W nul au cylindre 0 : de meme ; d) profil de la
# tete 0 d une autre forme : tete laissee, tete 1 adaptee
$rgEq = @((New-TlCurve 'ALPHA' '' 0 $F0 105000 $LT), (New-TlCurve 'ALPHA' '' 1 $F1 105000 $LT))
$p6a = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgEq 140
$rfZ = @((New-TlCurve 'ALPHA' '' 0 '0=0:1=100:40=80:70=60' 100000), $rfS[1])
$p6b = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfZ $rgS 140
$wZ = '0=0:1=100:40=80:70=60'
$p6c = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $wZ; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
$wO = '0=100:type=x'
$p6d = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $wO; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
$l6 = [ordered]@{}
$l6['valeur egale : dans Mix, chaines telles quelles'] = ($p6a.On -and (Get-TlDigest $p6a) -ceq '0.0:100>100@0/t1 0.1:90>90@1/t1 10.0:100>100@0/t0.25 40.1:70>70@1/t0.5' -and (Test-SameRef $p6a.Specs[0] $F0) -and (Test-SameRef $p6a.Specs[1] $F1))
$l6['RF nul au cylindre : piste inchangee'] = ((@($p6b.Mix) -join ',') -ceq '0.1,10.0,40.1' -and [string]$p6b.Specs[0] -ceq '0=100:10=105:11=100:40=80:70=60')
$l6['W nul au cylindre : piste inchangee'] = ((@($p6c.Mix) -join ',') -ceq '0.1,10.0,40.1' -and [string]$p6c.Specs[0] -ceq '0=0:1=100:10=105:11=100:40=80:70=60')
$l6['profil d une autre forme : tete laissee'] = ((@($p6d.Mix) -join ',') -ceq '0.1,40.1' -and (Test-SameRef $p6d.Specs[0] $wO) -and [string]$p6d.Specs[1] -ceq '0=99:1=90:40=77:41=70:70=50')
$l6Bad = @($l6.Keys | Where-Object { -not $l6[$_] })
Chk 'L6' ($l6Bad.Count -eq 0) "cas limites : $(@($l6.Keys) -join ' ; ') ; ecarts : $(if ($l6Bad.Count) { $l6Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
# R : plan d une ecriture rapide (un seul profil pour les deux tetes). Courbes communes, rapport 1,2 partout.
# cylindre 0 : deux pistes a t 1 : 95 x 1,2 = 114 ; cylindre 10 : t 0,25 et 0 : laissee ; cylindre 20 : t 0,5 et 0,58
# (ecart 0,08 <= 0,1) : moyenne 0,54, 95 x 1,108 = 105,26 -> 105 ; cylindre 30 : t 0,25 et 0,18, moyenne 0,215 sous le
# seuil : laissee ; cylindre 40 : t 0 et 0,5 : laissee ; cylindre 50 : piste 50.1 absente, 50.0 a t 1 : 75 x 1,2 = 90
$FC = '0=95:40=75:70=55'; $GC = '0=114:40=90:70=66'
$rfC = @((New-TlCurve 'ALPHA' '' $null $FC 100000)); $rgC = @((New-TlCurve 'ALPHA' '' $null $GC 105000 $LT))
$bitsR = New-TlBits 80 100000 @{ '0.0' = 105000; '0.1' = 105000; '10.0' = 101250; '20.0' = 102500; '20.1' = 102900; '30.0' = 101250; '30.1' = 100900; '40.1' = 102500; '50.0' = 105000; '50.1' = $null }
$pR = Get-TrackLenPlan $bitsR 'std' $false @{ 0 = $FC; 1 = $null } $map @(0, 1) $null $rfC $rgC 140
$r1 = [ordered]@{}
$r1['pistes adaptees'] = ((Get-TlDigest $pR) -ceq '0.0:95>114@0/t1 0.1:95>114@0/t1 20.0:95>105@0/t0.54 20.1:95>105@0/t0.54 50.0:75>90@0/t1')
$r1['profil commun'] = ([string]$pR.Specs[0] -ceq '0=114:1=95:20=105:21=95:40=75:50=90:51=75:70=55' -and $null -eq $pR.Specs[1])
$r1['pistes laissees'] = ((@($pR.Left) -join ',') -ceq '10.0,30.0,40.1' -and (@($pR.Concerned) -join ',') -ceq '0.0,0.1,10.0,20.0,20.1,30.0,40.1,50.0')
$r1['premier cylindre'] = ((Get-TlFirst $pR) -ceq '0=c0:95>114')
$r1Bad = @($r1.Keys | Where-Object { -not $r1[$_] })
Chk 'R1' ($r1Bad.Count -eq 0) "ecriture rapide : $(Get-TlDigest $pR) ; laissees : $(@($pR.Left) -join ', ') ; profil « $($pR.Specs[0]) » ; ecarts : $(if ($r1Bad.Count) { $r1Bad -join ', ' } else { 'aucun' })"
# R2 : une seule tete ecrite (tete 0) : chaque piste prend sa part : 0.0 : 114 ; 10.0 (t 0,25) : 95 x 1,05 = 99,75 -> 100
$pR2 = Get-TrackLenPlan $bitsS 'std' $false @{ 0 = $FC; 1 = $null } $map @(0) $null $rfC $rgC 140
# Une seule piste d une autre longueur, l autre tete a la longueur de la famille : rien d adapte, piste laissee
$pR3 = Get-TrackLenPlan (New-TlBits 80 100000 @{ '10.0' = 105000 }) 'std' $false @{ 0 = $FC; 1 = $null } $map @(0, 1) $null $rfC $rgC 140
Chk 'R2' ((Get-TlDigest $pR2) -ceq '0.0:95>114@0/t1 10.0:95>100@0/t0.25' -and @($pR2.Left).Count -eq 0 -and [string]$pR2.Specs[0] -ceq '0=114:1=95:10=100:11=95:40=75:70=55' -and
          $pR3.On -eq $false -and (@($pR3.Left) -join ',') -ceq '10.0' -and @($pR3.Mix).Count -eq 0 -and (Test-SameRef $pR3.Specs[0] $FC)) "ecriture rapide d une seule tete : $(Get-TlDigest $pR2) ; une piste d une autre longueur face a une piste de la famille : laissee ($(@($pR3.Left) -join ', ')), profil rendu tel quel"

# =====================================================================================================================
# G : rien d adapte
$pN = Get-TrackLenPlan (New-TlBits 80 100000 @{ '79.0' = 101200 }) 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
Chk 'G1' ($pN.On -eq $false -and [string]$pN.Why -ceq '' -and @($pN.Concerned).Count -eq 0 -and @($pN.Mix).Count -eq 0 -and $pN.Tracks.Count -eq 0 -and (Test-SameRef $pN.Specs[0] $F0) -and (Test-SameRef $pN.Specs[1] $F1) -and
          (Get-TrackLenLogText $pN $true 'ALPHA' '') -ceq '') "aucune piste d une autre longueur (79.0 sous le seuil) : rien d adapte, chaines recues rendues telles quelles, aucune ligne de journal"
# G2 : image dont les pistes ont toutes la meme longueur entre les deux familles (102 500 bits), avec une piste de la
# longueur de la famille (0.0 de 100 000 bits : plus courte que la mediane d une image standard, part 0) : la part se
# mesure depuis la mediane, aucune piste n est concernee, aucune ligne de journal, aucune raison (pas de garde sur la
# longueur courante de l image)
$pI = Get-TrackLenPlan (New-TlBits 80 102500 @{ '0.0' = 100000 }) 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
$tI = Get-TrackLenLogText $pI $true 'ALPHA' ''
Chk 'G2' ($pI.On -eq $false -and [string]$pI.Why -ceq '' -and @($pI.Concerned).Count -eq 0 -and @($pI.Mix).Count -eq 0 -and $pI.Tracks.Count -eq 0 -and $pI.MedBits -eq 102500 -and (Test-SameRef $pI.Specs[0] $F0) -and (Test-SameRef $pI.Specs[1] $F1) -and
          $tI -ceq '') "image aux pistes de 102 500 bits, entre les deux familles, et une piste de 100 000 bits : aucune piste concernee ($(@($pI.Concerned).Count)), aucune raison (« $($pI.Why) »), profils tels quels, aucune ligne de journal (« $tI »)"
# G3 : courbe de rapport de l autre famille absente (longueur nominale 105 500 : 0.0 et 0.1 a t 0,909, 40.1 a 0,455,
# 10.0 a 0,227 sous le seuil) ou sans profil lisible ; courbe de la famille de l image absente
$pC1 = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS @() 140
$pC2 = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS @((New-TlCurve 'ALPHA' '' $null 'XL=95' 105000 $LT)) 140
$pC3 = Get-TrackLenPlan $bitsS 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null @() $rgS 140
$tC1 = Get-TrackLenLogText $pC1 $true 'ALPHA' ''; $tC1t = Get-TrackLenLogText $pC1 $true 'ALPHA' 'BETA'; $tC3 = Get-TrackLenLogText $pC3 $true 'ALPHA' ''
$g3 = [ordered]@{}
$g3['autre famille absente'] = ($pC1.On -eq $false -and [string]$pC1.Why -ceq 'curveG' -and $pC1.BitsG -eq 105500 -and (@($pC1.Concerned) -join ',') -ceq '0.0,0.1,40.1' -and (Test-SameRef $pC1.Specs[0] $F0) -and (Test-SameRef $pC1.Specs[1] $F1))
$g3['autre famille sans profil lisible'] = ($pC2.On -eq $false -and [string]$pC2.Why -ceq 'curveG' -and (Test-SameRef $pC2.Specs[0] $F0))
$g3['famille de l image absente'] = ($pC3.On -eq $false -and [string]$pC3.Why -ceq 'curveF' -and (@($pC3.Concerned) -join ',') -ceq '0.0,0.1,10.0,40.1')
$g3['journal, meme lecteur'] = ($tC1 -ceq "Précompensation non adaptée à la longueur de 3 piste(s) d'une autre longueur que les autres pistes de l'image (0.0, 0.1, 40.1) : aucune courbe du lecteur ALPHA pour la famille Long track 1,89 us ; ces pistes gardent la précompensation de la famille de l'image (Standard 2 us).")
$g3['journal, lecteur cible'] = ($tC1t -ceq "Précompensation non adaptée à la longueur de 3 piste(s) d'une autre longueur que les autres pistes de l'image (0.0, 0.1, 40.1) : aucune courbe croisée ALPHA → BETA pour la famille Long track 1,89 us ; ces pistes gardent la précompensation de la famille de l'image (Standard 2 us).")
$g3['journal, famille de l image'] = ($tC3.Contains('aucune courbe du lecteur ALPHA pour la famille Standard 2 us ;') -and $tC3.Contains('4 piste(s)'))
$g3Bad = @($g3.Keys | Where-Object { -not $g3[$_] })
Chk 'G3' ($g3Bad.Count -eq 0) "courbe de rapport absente : $(@($g3.Keys) -join ' ; ') ; « $tC1 » ; ecarts : $(if ($g3Bad.Count) { $g3Bad -join ', ' } else { 'aucun' })"
$pX1 = Get-TrackLenPlan $bitsS 'hd' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
$pX2 = Get-TrackLenPlan @{} 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
$pX3 = Get-TrackLenPlan $null 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
Chk 'G4' (@(@($pX1, $pX2, $pX3) | Where-Object { $_.On -ne $false -or @($_.Concerned).Count -ne 0 -or -not (Test-SameRef $_.Specs[0] $F0) -or -not (Test-SameRef $_.Specs[1] $F1) }).Count -eq 0 -and [string]$pX1.Other -ceq '' -and
          (Get-TrackLenLogText $pX1 $true 'ALPHA' '') -ceq '' -and (Get-TrackLenLogText $null $true 'ALPHA' '') -ceq '') 'haute densite, table des longueurs vide ou absente : rien, profils tels quels, aucune ligne'

# =====================================================================================================================
# J : ligne de journal
$nS = 'Standard 2 us'; $nL = 'Long track 1,89 us'
$jL = Get-TrackLenLogText $pL $true 'ALPHA' ''
$jLw = "Précompensation adaptée à la longueur de 4 piste(s) : 0.0, 0.1, 10.0, 40.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 0 : cylindre 0, 100 → 120 ns ; tête 1 : cylindre 0, 90 → 99 ns."
$script:Lang = 'en'
$jLe = Get-TrackLenLogText $pL $true 'ALPHA' ''; $eS = (T $nS); $eL = (T $nL)
$script:Lang = 'fr'
$jLew = ('Precompensation adapted to the length of 4 track(s): 0.0, 0.1, 10.0, 40.1. These tracks do not have the length of the other tracks of the image ({0}) and receive the precompensation of their length, between that of the {0} family and that of the {1} family; head 0: cylinder 0, 100 → 120 ns; head 1: cylinder 0, 90 → 99 ns.' -f $eS, $eL)
Chk 'J1' ($jL -ceq $jLw -and $jLe -ceq $jLew -and -not $jLe.Contains('é') -and (Get-TrackLenLogText $pL $true 'ALPHA' 'BETA') -ceq $jLw) "ecriture lente : « $jL » ; anglais : « $jLe »"
$jR = Get-TrackLenLogText $pR $false 'ALPHA' ''
$jRw = "Précompensation adaptée à la longueur de 5 piste(s) : 0.0, 0.1, 20.0, 20.1, 50.0. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; cylindre 0 : 95 → 114 ns. 3 piste(s) d'une autre longueur gardent la précompensation de la famille de l'image, les deux têtes de leur cylindre n'ayant pas la même longueur (une écriture rapide n'a qu'une valeur par cylindre, l'écriture lente en a une par tête) : 10.0, 30.0, 40.1."
$jO = Get-TrackLenLogText $pR3 $false 'ALPHA' ''
$jOw = "Précompensation selon la longueur des pistes : 1 piste(s) d'une autre longueur gardent la précompensation de la famille de l'image, les deux têtes de leur cylindre n'ayant pas la même longueur (une écriture rapide n'a qu'une valeur par cylindre, l'écriture lente en a une par tête) : 10.0."
Chk 'J2' ($jR -ceq $jRw -and $jO -ceq $jOw) "ecriture rapide : « $jR » ; pistes laissees seules : « $jO »"

# =====================================================================================================================
# A : asymetrie attendue du controle d une ecriture pour un lecteur cible. Plan de L1 (valeurs ecrites 120, 105, 99,
# 77) ; valeurs ecrites avant l adaptation et exces par tete (tete 0 : exces 30, tete 1 : 20) ; courbes PROPRES du
# lecteur qui ecrit : famille F tete 0 « 0=70:40=56:70=42 », tete 1 « 0=80:40=50:70=40 » ; famille G tete 0
# « 0=84:40=70:70=63 » (rapport 1,2 au cylindre 0), tete 1 « 0=88:40=55:70=44 » (rapport 1,1).
#   0.0 : D = 100 - 30 = 70 ; besoin' = 70 x 1,2 = 84 ; exces' = 120 - 84 = 36
#   10.0 : besoin' = 70 x (1 + 0,25 x 0,2) = 73,5 ; exces' = 105 - 73,5 = 31,5
#   0.1 : D = 90 - 20 = 70 ; besoin' = 70 x 1,1 = 77 ; exces' = 99 - 77 = 22
#   40.1 : D = 70 - 20 = 50 ; besoin' = 50 x (1 + 0,5 x 0,1) = 52,5 ; exces' = 77 - 52,5 = 24,5
function Get-TlValues([string]$spec, [int]$n = 84) { return [int[]]@(0..($n - 1) | ForEach-Object { Get-SpecValue $spec $_ }) }
function New-TlFill([int]$v, [int]$n = 84) { return [int[]]@(1..$n | ForEach-Object { $v }) }
$xt = @{ 0 = @{ Spec = $F0; Values = (Get-TlValues $F0); Excess = (New-TlFill 30) }; 1 = @{ Spec = $F1; Values = (Get-TlValues $F1); Excess = (New-TlFill 20) } }
$ownF = @((New-TlCurve 'ALPHA' '' 0 '0=70:40=56:70=42' 100000), (New-TlCurve 'ALPHA' '' 1 '0=80:40=50:70=40' 100000))
$ownG = @((New-TlCurve 'ALPHA' '' 0 '0=84:40=70:70=63' 105000 $LT), (New-TlCurve 'ALPHA' '' 1 '0=88:40=55:70=44' 105000 $LT))
$ax = Get-TrackLenAsymExcess $pL $xt $ownF $ownG
# Tableaux d une seule valeur (profil constant) : la derniere valeur vaut pour tous les cylindres
$axS = Get-TrackLenAsymExcess $pL @{ 0 = @{ Values = [int[]]@(100); Excess = [int[]]@(30) }; 1 = @{ Values = [int[]]@(70); Excess = [int[]]@(20) } } $ownF $ownG
Chk 'A1' ($ax.Count -eq 4 -and (Near $ax['0.0'] 36) -and (Near $ax['10.0'] 31.5) -and (Near $ax['0.1'] 22) -and (Near $ax['40.1'] 24.5) -and (Near $axS['10.0'] 31.5) -and (Near $axS['40.1'] 24.5)) "exces' = W' - D x (1 + t x (SpG / SpF - 1)) : 0.0 $($ax['0.0']), 10.0 $($ax['10.0']), 0.1 $($ax['0.1']), 40.1 $($ax['40.1']) (36 ; 31,5 ; 22 ; 24,5)"
$a2 = [ordered]@{}
$axG = Get-TrackLenAsymExcess $pL $xt $ownF @()
$a2['aucune courbe propre de l autre famille : aucune asymetrie attendue'] = ($axG.Count -eq 4 -and @(@($axG.Keys) | Where-Object { $null -ne $axG[$_] }).Count -eq 0 -and $axG.ContainsKey('0.0'))
$axZ = Get-TrackLenAsymExcess $pL $xt @((New-TlCurve 'ALPHA' '' 0 '0=0:1=70:40=56:70=42' 100000), $ownF[1]) $ownG
$a2['SpF nul au cylindre'] = ($null -eq $axZ['0.0'] -and $axZ.ContainsKey('0.0') -and (Near $axZ['10.0'] 31.5) -and (Near $axZ['0.1'] 22))
$axH = Get-TrackLenAsymExcess $pL @{ 0 = $xt[0] } $ownF $ownG
$a2['valeurs d une tete absentes'] = ((Near $axH['0.0'] 36) -and $null -eq $axH['0.1'] -and $null -eq $axH['40.1'] -and $axH.Count -eq 4)
$axN = Get-TrackLenAsymExcess $pL @{ 0 = @{ Values = (Get-TlValues $F0); Excess = (New-TlFill 150) }; 1 = $xt[1] } $ownF $ownG
$a2['besoin negatif ramene a zero'] = ((Near $axN['0.0'] 120) -and (Near $axN['10.0'] 105))
$a2['plan inactif, sans plan, sans valeurs'] = ((Get-TrackLenAsymExcess $pN $xt $ownF $ownG).Count -eq 0 -and (Get-TrackLenAsymExcess $null $xt $ownF $ownG).Count -eq 0 -and (Get-TrackLenAsymExcess $pL $null $ownF $ownG).Count -eq 0)
$a2Bad = @($a2.Keys | Where-Object { -not $a2[$_] })
Chk 'A2' ($a2Bad.Count -eq 0) "asymetrie attendue, cas sans valeur : $(@($a2.Keys) -join ' ; ') ; ecarts : $(if ($a2Bad.Count) { $a2Bad -join ', ' } else { 'aucun' })"
# A3 : Get-RepAsymExcess (170) : piste adaptee : valeur de Rep.AsymMix ($null : aucune) ; autres pistes : Rep.AsymExcess
$repA = @{ AsymExcess = @{ 0 = [int[]]@(30, 31); 1 = [int[]]@(20) }; AsymMix = @{ '0.0' = 36.0; '40.1' = $null; '10.0' = 31.5 } }
$repB = @{ AsymExcess = @{ 0 = [int[]]@(30, 31); 1 = [int[]]@(20) } }
$a3 = @((Get-RepAsymExcess $repA '0.0'), (Get-RepAsymExcess $repA '10.0'), (Get-RepAsymExcess $repA '1.0'), (Get-RepAsymExcess $repA '5.1'), (Get-RepAsymExcess $repB '0.0'), (Get-RepAsymExcess $repB '40.1'))
Chk 'A3' ((Near $a3[0] 36) -and (Near $a3[1] 31.5) -and (Near $a3[2] 31) -and (Near $a3[3] 20) -and (Near $a3[4] 30) -and (Near $a3[5] 20) -and $null -eq (Get-RepAsymExcess $repA '40.1') -and
          $null -eq (Get-RepAsymExcess @{ AsymMix = @{ '0.0' = 36.0 } } '0.0') -and (Get-RepAsymExcess $repA '0.0') -is [double]) "controle : pistes adaptees $($a3[0]) et $($a3[1]), sans asymetrie attendue pour 40.1 ; autres pistes inchangees ($($a3[2]), $($a3[3])) ; sans AsymMix : $($a3[4]), $($a3[5])"

# =====================================================================================================================
# W : Get-TrackLenWrite. Courbes du lecteur ALPHA (vue du bandeau et magasin) : par tete et communes, deux familles.
# Courbes croisees ALPHA>BETA : famille F tete 0 et tete 1, famille G (rapports 1,2 / 1,1 / 1,2 et 1,1 / 1,2 / 1,1)
$X0 = '0=110:40=90:70=70'; $X1 = '0=100:40=80:70=60'; $Y0 = '0=132:40=99:70=84'; $Y1 = '0=110:40=96:70=66'
function Reset-TlStore([bool]$long = $true, [bool]$cross = $true, [bool]$crossLong = $true) {
    $script:DriveCurves = @{}; $script:PrecompCurves = @{}; $script:Log.Clear(); $script:FileMemo = $null
    $cmbDrive.Text = 'ALPHA'; $cmbWProfile.SelectedIndex = 0; $script:Settings['trackLenFix'] = $true
    Set-DriveCurve 'ALPHA' 'std' (New-TlCurve 'ALPHA' '' $null $FC 100000); Set-DriveCurve 'ALPHA' 'std_h0' (New-TlCurve 'ALPHA' '' 0 $F0 100000); Set-DriveCurve 'ALPHA' 'std_h1' (New-TlCurve 'ALPHA' '' 1 $F1 100000)
    if ($long) { Set-DriveCurve 'ALPHA' 'long' (New-TlCurve 'ALPHA' '' $null $GC 105000 $LT); Set-DriveCurve 'ALPHA' 'long_h0' (New-TlCurve 'ALPHA' '' 0 $G0 105000 $LT); Set-DriveCurve 'ALPHA' 'long_h1' (New-TlCurve 'ALPHA' '' 1 $G1 105000 $LT) }
    if ($cross) { Set-DriveCurve 'ALPHA>BETA' 'std_h0' (New-TlCurve 'ALPHA' 'BETA' 0 $X0 100000); Set-DriveCurve 'ALPHA>BETA' 'std_h1' (New-TlCurve 'ALPHA' 'BETA' 1 $X1 100000) }
    if ($cross -and $crossLong) { Set-DriveCurve 'ALPHA>BETA' 'long_h0' (New-TlCurve 'ALPHA' 'BETA' 0 $Y0 105000 $LT); Set-DriveCurve 'ALPHA>BETA' 'long_h1' (New-TlCurve 'ALPHA' 'BETA' 1 $Y1 105000 $LT) }
}
$wfW = @{ Apply = $false; Hard = 140 }
$twO = @{ Src = 'ALPHA'; Tgt = ''; Fam = 'std'; Curves = @(); Own = @(); Xfer = $false }
Reset-TlStore
$w1 = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
# Valeurs deja mises a l echelle par le facteur de la disquette (tete 0 a la moitie) : 50 x 1,2 = 60 ; 50 x 1,05 = 52,5 -> 52
$w1k = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) '0=50:40=40:70=30' $F1 $twO '' $wfW $null $null
Chk 'W1' ($w1 -and [string]$w1.P0 -ceq '0=120:1=100:10=105:11=100:40=80:70=60' -and [string]$w1.P1 -ceq '0=99:1=90:40=77:41=70:70=50' -and (@($w1.Mix) -join ',') -ceq '0.0,0.1,10.0,40.1' -and [string]$w1.Line -ceq $jLw -and $null -eq $w1.Asym -and $w1.Plan.On -and
          $w1k -and [string]$w1k.P0 -ceq '0=60:1=50:10=52:11=50:40=40:70=30' -and [string]$w1k.P1 -ceq '0=99:1=90:40=77:41=70:70=50') "ecriture ordinaire lente sur l IPF fabrique : tete 0 « $($w1.P0) », tete 1 « $($w1.P1) », pistes $(@($w1.Mix) -join ', ') ; valeurs a l echelle : « $($w1k.P0) »"
# W2 : hors champ : $null, l ecriture garde ses profils
$w2 = [ordered]@{}
$script:Settings['trackLenFix'] = $false; $w2['reglage decoche'] = ($null -eq (Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null))
$script:Settings.Remove('trackLenFix'); $w2['reglage absent'] = ($null -eq (Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null))
$script:Settings['trackLenFix'] = $true
foreach ($ix in 1, 2, 3) { $cmbWProfile.SelectedIndex = $ix; $w2["profil force ou manuel ($ix)"] = ($null -eq (Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null)) }
$cmbWProfile.SelectedIndex = 0
$w2['sans --precomp'] = ($null -eq (Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $null $null $twO '' $wfW $null $null))
$w2['codage non MFM'] = ($null -eq (Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null @{ NonMfm = $true }))
$w2['image ADF'] = ($null -eq (Get-TrackLenWrite $adf '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null))
$w2['chemin vide'] = ($null -eq (Get-TrackLenWrite '' '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null))
$hdWhy = Get-HighDensityReason $ipfS 'ibm.1440'
$w2['format haute densite'] = ([bool]$hdWhy -and $null -eq (Get-TrackLenWrite $ipfS 'ibm.1440' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null))
$w2['champ Pistes illisible'] = ($null -eq (Get-TrackLenWrite $ipfS '(auto)' $true 'c=abc' @(0, 1) $F0 $F1 $twO '' $wfW $null $null))
$w2['IPF sans piste'] = ($null -eq (Get-TrackLenWrite $ipfV '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null))
$w2['temoin dans le champ'] = ($null -ne (Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null))
$w2Bad = @($w2.Keys | Where-Object { -not $w2[$_] })
Chk 'W2' ($w2Bad.Count -eq 0) "hors champ, rien n est calcule : $(@($w2.Keys) -join ' ; ') ; ecarts : $(if ($w2Bad.Count) { $w2Bad -join ', ' } else { 'aucun' })"
# W3 : IPF sans piste d une autre longueur : chaines transmises identiques, aucune ligne. IPF dont la mediane est entre
# les deux familles (102 122 bits, famille standard d apres sa cellule), courbes du magasin (100 000 et 105 000 bits) :
# pistes a part adaptees depuis la mediane, sans garde : 3.1 (107 500 bits : 5 378 / 5 000 = 1,0756, au-dela de la
# famille long track ; 12.15 rc2 (C1) : ecriture ordinaire, lecteur pour lui-meme : V1 = 90 x 1,1 = 99 ; cloture de
# l etape 5 : V1 au-dela de TrackLenExtSelfBaseMaxNs (50) : loi non prolongee : 99, valeur de la rc1, sans Ext) ;
# 7.0 (104 778 bits : 2 656 / 5 000 = 0,5312) : 100 x (1 + 0,5312 x 0,2) = 110,6 -> 111 ; 9.0 (99 466 bits, plus courte
# que la mediane) : inchangee. Ligne de journal de la 12.14 (cloture de l etape 5), sans ligne « limitee(s) »
$w3 = Get-TrackLenWrite $ipfU '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
$w3m = Get-TrackLenWrite $ipfM '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
$w3mLine = "Précompensation adaptée à la longueur de 2 piste(s) : 3.1, 7.0. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 0 : cylindre 7, 100 → 111 ns ; tête 1 : cylindre 3, 90 → 99 ns."
Chk 'W3' ($w3 -and (Test-SameRef $w3.P0 $F0) -and (Test-SameRef $w3.P1 $F1) -and [string]$w3.Line -ceq '' -and @($w3.Mix).Count -eq 0 -and $null -eq $w3.Asym -and
          $w3m -and [string]$w3m.P0 -ceq '0=100:7=111:8=100:40=80:70=60' -and [string]$w3m.P1 -ceq '0=90:3=99:4=90:40=70:70=50' -and $w3m.Plan.Tracks['3.1'].Ext -eq $false -and $w3m.Plan.Tracks['3.1'].Cap -eq $false -and (@($w3m.Mix) -join ',') -ceq '3.1,7.0' -and [string]$w3m.Plan.Why -ceq '' -and $w3m.Plan.MedBits -eq 102122 -and [string]$w3m.Line -ceq $w3mLine) "IPF aux pistes de meme longueur : profils identiques, aucune ligne ; IPF dont la mediane est entre les deux familles : tete 0 « $(if ($w3m) { $w3m.P0 } else { '-' }) », tete 1 « $(if ($w3m) { $w3m.P1 } else { '-' }) », pistes $(if ($w3m) { @($w3m.Mix) -join ', ' } else { '-' }), ligne « $(if ($w3m) { [string]$w3m.Line } else { '-' }) »"
# W4 : ecriture ordinaire rapide (courbes communes) : cylindre 0 : 95 x 1,2 = 114 ; 10.0 et 40.1 laissees
$w4 = Get-TrackLenWrite $ipfS '(auto)' $false '' @(0, 1) $FC $null $twO '' $wfW $null $null
Chk 'W4' ($w4 -and [string]$w4.P0 -ceq '0=114:1=95:40=75:70=55' -and $null -eq $w4.P1 -and (@($w4.Mix) -join ',') -ceq '0.0,0.1' -and (@($w4.Plan.Left) -join ',') -ceq '10.0,40.1' -and ([string]$w4.Line).Contains('cylindre 0 : 95 → 114 ns. 2 piste(s)') -and ([string]$w4.Line).EndsWith(': 10.0, 40.1.')) "ecriture ordinaire rapide : « $(if ($w4) { $w4.P0 } else { '-' }) », pistes $(if ($w4) { @($w4.Mix) -join ', ' } else { '-' }), laissees $(if ($w4) { @($w4.Plan.Left) -join ', ' } else { '-' })"
# W5 : ecriture pour le lecteur cible BETA, courbes croisees par tete. tete 0 : 0.0 : 110 x 1,2 = 132 ; 10.0 : 110 x
# 1,05 = 115,5 -> 116 (au pair) ; tete 1 : 0.1 : 100 x 1,1 = 110 ; 40.1 : 80 x (1 + 0,5 x 0,2) = 88.
# Asymetrie attendue : courbes propres F0, F1 et G0, G1 (rapports 1,2 et 1,1 au cylindre 0, 1,2 pour la tete 1 au
# cylindre 40) ; exces de la tete 0 : 40, de la tete 1 : 25.
#   0.0 : D = 70 ; besoin' = 84 ; 132 - 84 = 48          10.0 : besoin' = 73,5 ; 116 - 73,5 = 42,5
#   0.1 : D = 75 ; besoin' = 82,5 ; 110 - 82,5 = 27,5    40.1 : D = 55 ; besoin' = 55 x 1,1 = 60,5 ; 88 - 60,5 = 27,5
Reset-TlStore
$twT = @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std'; Curves = @((Get-DriveCurve 'ALPHA>BETA' 'std_h0'), (Get-DriveCurve 'ALPHA>BETA' 'std_h1')); Own = @((Get-DriveCurve 'ALPHA' 'std_h0'), (Get-DriveCurve 'ALPHA' 'std_h1')); Xfer = $true }
$xpT = @{ P0 = $X0; P1 = $X1; T = @{ 0 = @{ Spec = $X0; Values = (Get-TlValues $X0); Excess = (New-TlFill 40) }; 1 = @{ Spec = $X1; Values = (Get-TlValues $X1); Excess = (New-TlFill 25) } } }
$w5 = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $X0 $X1 $twT 'BETA' $wfW $xpT $null
$w5ok = ($w5 -and [string]$w5.P0 -ceq '0=132:1=110:10=116:11=110:40=90:70=70' -and [string]$w5.P1 -ceq '0=110:1=100:40=88:41=80:70=60' -and (@($w5.Mix) -join ',') -ceq '0.0,0.1,10.0,40.1' -and
          $w5.Asym -and $w5.Asym.Count -eq 4 -and (Near $w5.Asym['0.0'] 48) -and (Near $w5.Asym['10.0'] 42.5) -and (Near $w5.Asym['0.1'] 27.5) -and (Near $w5.Asym['40.1'] 27.5) -and ([string]$w5.Line).Contains('tête 0 : cylindre 0, 110 → 132 ns ; tête 1 : cylindre 0, 100 → 110 ns.'))
# Sans courbe croisee de l autre famille : rien d adapte, la ligne le dit ; sans courbe propre de l autre famille :
# pistes adaptees, sans asymetrie attendue
Reset-TlStore $true $true $false
$w5c = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $X0 $X1 $twT 'BETA' $wfW $xpT $null
Reset-TlStore $false $true $true
$w5o = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $X0 $X1 $twT 'BETA' $wfW $xpT $null
Reset-TlStore
$w5cOk = ($w5c -and (Test-SameRef $w5c.P0 $X0) -and (Test-SameRef $w5c.P1 $X1) -and @($w5c.Mix).Count -eq 0 -and $null -eq $w5c.Asym -and [string]$w5c.Line -ceq $tC1t)
$w5oOk = ($w5o -and [string]$w5o.P0 -ceq '0=132:1=110:10=116:11=110:40=90:70=70' -and $w5o.Asym -and $w5o.Asym.Count -eq 4 -and @(@($w5o.Asym.Keys) | Where-Object { $null -ne $w5o.Asym[$_] }).Count -eq 0)
Chk 'W5' ($w5ok -and $w5cOk -and $w5oOk) "ecriture pour le lecteur cible : tete 0 « $(if ($w5) { $w5.P0 } else { '-' }) », tete 1 « $(if ($w5) { $w5.P1 } else { '-' }) », exces attendus 0.0 $(if ($w5 -and $w5.Asym) { $w5.Asym['0.0'] }), 10.0 $(if ($w5 -and $w5.Asym) { $w5.Asym['10.0'] }), 0.1 $(if ($w5 -and $w5.Asym) { $w5.Asym['0.1'] }), 40.1 $(if ($w5 -and $w5.Asym) { $w5.Asym['40.1'] }) ($w5ok) ; sans courbe croisee long track : rien ($w5cOk) ; sans courbe propre long track : adaptees, sans asymetrie attendue ($w5oOk)"

# =====================================================================================================================
# W (suite, relecture du lot A) : borne de l ecriture, reecritures du controle et des zones, forme des chaines
# W6 : borne de la valeur adaptee : celle du facteur de cette ecriture ($wf.Hard, Get-WriteFactorPlan), sinon CalHardNs.
# Attentes a la main, sur l ecriture de W1 (tete 0 : 0.0 : 100 x 1,2 = 120 ; 10.0 : 105 ; tete 1 : 0.1 : 99 ; 40.1 : 77) :
#   borne 105 : 0.0 : 120 -> 105 ; 10.0 : 105 ; tete 1 sous la borne ;
#   borne 95, sous la valeur de la tete 0 (100, jamais abaissee : chaine recue, pistes gardees dans Mix) ; tete 1 :
#   0.1 : 99 -> 95 ; 40.1 : 77 ;
#   sans facteur ($null), borne nulle ou absente : CalHardNs, mise ici a 104 : 0.0 : 104 ; 10.0 : 105 -> 104
Reset-TlStore
$w6a = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' @{ Apply = $false; Hard = 105 } $null $null
$w6b = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' @{ Apply = $false; Hard = 95 } $null $null
$hardWas = $script:CalHardNs; $script:CalHardNs = 104
$w6c = @(foreach ($wfX in @($null, @{ Apply = $false; Hard = 0 }, @{ Apply = $false })) { $x = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfX $null $null; if ($x) { "$($x.P0) | $($x.P1)" } else { '-' } })
$script:CalHardNs = $hardWas
$w6aOk = ($w6a -and [string]$w6a.P0 -ceq '0=105:1=100:10=105:11=100:40=80:70=60' -and [string]$w6a.P1 -ceq '0=99:1=90:40=77:41=70:70=50')
$w6bOk = ($w6b -and [string]$w6b.P0 -ceq $F0 -and [string]$w6b.P1 -ceq '0=95:1=90:40=77:41=70:70=50' -and (@($w6b.Mix) -join ',') -ceq '0.0,0.1,10.0,40.1')
$w6cOk = ($w6c.Count -eq 3 -and @($w6c | Where-Object { $_ -cne '0=104:1=100:10=104:11=100:40=80:70=60 | 0=99:1=90:40=77:41=70:70=50' }).Count -eq 0)
Chk 'W6' ($w6aOk -and $w6bOk -and $w6cOk -and $script:CalHardNs -eq 140) "borne de la valeur adaptee : borne du facteur 105 : tete 0 « $(if ($w6a) { $w6a.P0 } else { '-' }) » ($w6aOk) ; borne 95 sous la valeur de la tete 0 : « $(if ($w6b) { $w6b.P0 } else { '-' }) », tete 1 « $(if ($w6b) { $w6b.P1 } else { '-' }) » ($w6bOk) ; sans facteur, borne nulle ou absente : CalHardNs (104) : $($w6c -join ' / ') ($w6cOk)"
# W7 : reecritures du controle et des zones (170) sur les profils adaptes de W1 et de W4. Get-RepHeadSpec rend la chaine
# de la tete telle qu elle a ete ecrite (Rep.HeadPrecomp en ecriture lente, --precomp de Rep.Base en ecriture rapide).
# Get-WriteZoneSpec : tete 0, zone des cylindres 5 a 20 a -10 ns : hors de la zone, la piste adaptee 0.0 garde sa valeur
# (120) ; dans la zone, la piste adaptee 10.0 part de sa valeur adaptee (105 - 10 = 95), ses voisines de la leur
# (100 - 10 = 90) ; tete 1, zone des cylindres 30 a 50 a +6 ns : 40.1 : 77 + 6 = 83, voisines 90 + 6 = 96 et 70 + 6 = 76,
# piste adaptee 0.1 hors de la zone : 99 ; sans zone : meme chaine
$repZ = @{ HeadPrecomp = @{ 0 = [string]$w1.P0; 1 = [string]$w1.P1 }; Base = @('write', '--precomp', '0=1') }
$repZf = @{ HeadPrecomp = $null; Base = @('write', '--tracks=c=0-79', '--precomp', [string]$w4.P0, 'image.ipf') }
$zh = @((Get-RepHeadSpec $repZ 0), (Get-RepHeadSpec $repZ 1), (Get-RepHeadSpec $repZf 0), (Get-RepHeadSpec $repZf 1))
$z0 = Get-WriteZoneSpec $zh[0] @(@{ C0 = 5; C1 = 20; Dz = -10 }) 140
$z1 = Get-WriteZoneSpec $zh[1] @(@{ C0 = 30; C1 = 50; Dz = 6 }) 140
$zN = Get-WriteZoneSpec $zh[0] @() 140
Chk 'W7' ($zh[0] -ceq '0=120:1=100:10=105:11=100:40=80:70=60' -and $zh[1] -ceq '0=99:1=90:40=77:41=70:70=50' -and $zh[2] -ceq '0=114:1=95:40=75:70=55' -and $zh[3] -ceq $zh[2] -and
          $z0 -ceq '0=120:1=100:5=90:10=95:11=90:21=100:40=80:70=60' -and $z1 -ceq '0=99:1=90:30=96:40=83:41=76:51=70:70=50' -and $zN -ceq $zh[0]) "reecritures du controle : profils adaptes rendus par Get-RepHeadSpec (lente « $($zh[0]) » et « $($zh[1]) », rapide « $($zh[2]) ») ; zones : tete 0, cylindres 5 a 20 a -10 ns « $z0 », tete 1, cylindres 30 a 50 a +6 ns « $z1 » ; sans zone : meme chaine"
# W8 : forme des chaines transmises a gw (elements c=ns, cylindres croissants sans doublon a partir de 0) et cylindres
# dont la valeur change, un par un sur 100 cylindres (au-dela du dernier cylindre d une disquette) : ceux des pistes
# adaptees et eux seuls, le cylindre suivant garde la valeur de la chaine recue
function Test-TlChain([string]$spec) {
    if ($spec -notmatch '^\d+=\d+(:\d+=\d+)*$') { return $false }
    $prev = -1
    foreach ($e in ($spec -split ':')) { $c = [int](($e -split '=')[0]); if ($c -le $prev -or ($prev -lt 0 -and $c -ne 0)) { return $false }; $prev = $c }
    return $true
}
function Get-TlChanged([string]$from, [string]$to, [int]$n = 100) { return ((@(0..($n - 1) | Where-Object { (Get-SpecValue $from $_) -ne (Get-SpecValue $to $_) })) -join ',') }
$w8c = @([string]$w1.P0, [string]$w1.P1, [string]$w1k.P0, [string]$w4.P0, [string]$w5.P0, [string]$w5.P1, [string]$w6a.P0, [string]$w6b.P1, $z0, $z1)
$w8Bad = @($w8c | Where-Object { -not (Test-TlChain $_) })
$w8d = @((Get-TlChanged $F0 ([string]$w1.P0)), (Get-TlChanged $F1 ([string]$w1.P1)), (Get-TlChanged $FC ([string]$w4.P0)), (Get-TlChanged $X0 ([string]$w5.P0)), (Get-TlChanged $X1 ([string]$w5.P1)))
Chk 'W8' ($w8Bad.Count -eq 0 -and -not (Test-TlChain '0=100:40=80:40=70') -and -not (Test-TlChain '40=80:0=100') -and -not (Test-TlChain '1=100:40=80') -and -not (Test-TlChain '0=100:') -and
          ($w8d -join ' ; ') -ceq '0,10 ; 0,40 ; 0 ; 0,10 ; 0,40') "chaines transmises : $($w8c.Count) chaines aux cylindres croissants sans doublon (ecarts : $(if ($w8Bad.Count) { $w8Bad -join ' / ' } else { 'aucun' })) ; cylindres changes sur 100 : $($w8d -join ' ; ') (attendu 0,10 ; 0,40 ; 0 ; 0,10 ; 0,40)"

# =====================================================================================================================
# M : champ Mix de la memoire d une ecriture pour un lecteur cible
$xpM = @{ T = @{ 0 = @{ Spec = '0=50:40=40'; Recal = 0 }; 1 = @{ Spec = '0=48:40=38'; Recal = 0 } } }
$rcM = @{ O = @{ 0 = 0.0; 1 = 0.0 }; XDate = @{ 0 = $D; 1 = $D }; XKey = @{ 0 = 'std_h0'; 1 = 'std_h1' } }
$wfM = @{ Apply = $true; K = @{ 0 = 1.0; 1 = 1.0 }; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; FMean = 1.0 }
$m1 = New-TargetWriteMemory $twT $wfM $xpM $rcM $true '' $ipfS @(0, 1) $true 0 @('40.1', '0.0', $null, '', '0.1')
$m1n = New-TargetWriteMemory $twT $wfM $xpM $rcM $true '' $ipfS @(0, 1) $true 0
$m1e = New-TargetWriteMemory $twT $wfM $xpM $rcM $true '' $ipfS @(0, 1) $true 0 @()
Chk 'M1' ($m1.Mix -is [string[]] -and (@($m1.Mix) -join ',') -ceq '0.0,0.1,40.1' -and $m1n.Mix -is [string[]] -and @($m1n.Mix).Count -eq 0 -and $m1e.Mix -is [string[]] -and @($m1e.Mix).Count -eq 0 -and
          $m1.H.Count -eq 2 -and [string]$m1.H['0'].W -ceq '0=50:40=40' -and @($m1.Prot).Count -eq 0 -and [string]$m1.Image -ceq 'melange.ipf') "memoire de l ecriture : pistes adaptees triees ($(@($m1.Mix) -join ', ')), valeurs vides ecartees ; sans elles : aucune ; autres champs inchanges"
function New-TlMem($mix = @(), $prot = @(), [int]$tracks = 160, [string]$fam = 'std') {
    return @{ Id = 'W20261210100000'; Date = '10/12/2026 10:00'; At = '2026-12-10 10:00:00'; Image = 'melange.ipf'; Fam = $fam; Slow = $true; Tracks = $tracks; Heads = [int[]]@(0, 1); Verdict = 'ok'; Calc = $script:CalibCalc
              Prot = [string[]]@($prot); Mix = [string[]]@($mix)
              H = @{ '0' = @{ Phys = 0; W = $X0; O = 0; ORecal = 0.0; XDate = $D; XKey = 'std_h0'; K = 1.0; KSrc = 'mesure'; KMeasured = $true; KLearn = $true; Zones = [int[]]@() }
                     '1' = @{ Phys = 1; W = $X1; O = 0; ORecal = 0.0; XDate = $D; XKey = 'std_h1'; K = 1.0; KSrc = 'mesure'; KMeasured = $true; KLearn = $true; Zones = [int[]]@() } } }
}
# M2 : configuration : aller-retour ; bloc d une version anterieure (sans « mix ») ; valeurs illisibles ecartees
$script:LastTargetWrites = @{ 'ALPHA>BETA' = (New-TlMem @('0.0', '0.1', '40.1')) }
$oM = (@{ write = @{ lastTargetWrite = (Export-LastTargetWrites) } } | ConvertTo-Json -Depth 8) | ConvertFrom-Json
$jsHas = ((@{ w = (Export-LastTargetWrites) } | ConvertTo-Json -Depth 8) -match '"mix"')
$script:LastTargetWrites = @{}
$iM = Import-LastTargetWrites $oM.write.lastTargetWrite
$m2a = ($jsHas -and [int]$iM.N -eq 1 -and [int]$iM.Bad -eq 0 -and $script:LastTargetWrites['ALPHA>BETA'].Mix -is [string[]] -and (@($script:LastTargetWrites['ALPHA>BETA'].Mix) -join ',') -ceq '0.0,0.1,40.1' -and [string]$script:LastTargetWrites['ALPHA>BETA'].H['0'].W -ceq $X0)
$jsM = '{"ALPHA>BETA":{"id":"W1","date":"10/12/2026 10:00","at":"2026-12-10 10:00:00","image":"x.ipf","fam":"std","slow":true,"tracks":160,"heads":[0,1],"verdict":"ok","calc":"c","h":{"0":{"phys":0,"w":"0=40","o":0}}},' +
       '"ALPHA>GAMMA":{"id":"W2","date":"10/12/2026 10:00","at":"2026-12-10 10:00:00","image":"x.ipf","mix":["0.1","x",null,"3.2","12.1",5,""],"fam":"std","h":{"0":{"phys":0,"w":"0=40","o":0}}}}'
$iM2 = Import-LastTargetWrites ($jsM | ConvertFrom-Json)
$m2b = ([int]$iM2.N -eq 2 -and [int]$iM2.Bad -eq 0 -and @($script:LastTargetWrites['ALPHA>BETA'].Mix).Count -eq 0 -and $script:LastTargetWrites['ALPHA>BETA'].Mix -is [string[]] -and (@($script:LastTargetWrites['ALPHA>GAMMA'].Mix) -join ',') -ceq '0.1,12.1')
Chk 'M2' ($m2a -and $m2b) "configuration : pistes adaptees relues a l identique ($m2a) ; bloc sans « mix » : aucune, valeurs illisibles ecartees ($m2b)"
# M3 : estimation du recalage (Get-TargetRecalReadback). Relecture de 160 pistes saines ; tete 0 : ecart de +10 ns aux
# cylindres 0 a 40 (41 pistes), +2 ns aux 39 autres ; tete 1 : +3 ns. Sans Mix : 80 pistes, mediane +10, estimation -10.
# Pistes 0.0 a 40.0 dans Mix : 39 pistes, mediane +2, estimation -2 ; tete 1 inchangee. Une piste de Mix « a
# surveiller » refuse toujours la relecture (« SUPPORT SAIN ») ; la meme piste protegee (Prot) ne la refuse pas
$gF = [double]$script:AsymExpGainFallback
function New-TlRead {
    $t = @{}
    foreach ($h in 0, 1) {
        for ($c = 0; $c -lt 80; $c++) {
            $e = if ($h -eq 1) { 3.0 } elseif ($c -le 40) { 10.0 } else { 2.0 }
            $dd = $e * $gF / 2000.0 / 2
            $t["$c.$h"] = @{ Bad = $false; Weak = $false; Level = 0; Ooc = 0.0; R3 = 1.5 + $dd; R4 = 2.0 + $dd; Cell = 2000.0 }
        }
    }
    return $t
}
$AT = [datetime]::ParseExact('2026-12-10 11:00:00', 'yyyy-MM-dd HH:mm:ss', $inv)
$mixH0 = @(0..40 | ForEach-Object { "$_.0" })
$ev0 = Get-TargetRecalReadback (New-TlMem) (New-TlRead) 0 $AT 'BETA' 'BETA'
$evM = Get-TargetRecalReadback (New-TlMem $mixH0) (New-TlRead) 0 $AT 'BETA' 'BETA'
$rbW = New-TlRead; $rbW['0.0'].Level = 1
$evW = Get-TargetRecalReadback (New-TlMem $mixH0) $rbW 0 $AT 'BETA' 'BETA'
$evP = Get-TargetRecalReadback (New-TlMem @() @('0.0')) $rbW 0 $AT 'BETA' 'BETA'
function Test-TlWhy($ev, [string]$code) { return (@($ev.Why | Where-Object { [string]$_.Code -eq $code }).Count -gt 0) }
$m3 = ($gF -gt 0 -and [int]$ev0.Heads['0'].N -eq 80 -and (Near $ev0.Heads['0'].Med 10) -and (Near $ev0.Heads['0'].Est (-10)) -and [int]$evM.Heads['0'].N -eq 39 -and (Near $evM.Heads['0'].Med 2) -and (Near $evM.Heads['0'].Est (-2)) -and
       [int]$ev0.Heads['1'].N -eq 80 -and [int]$evM.Heads['1'].N -eq 80 -and (Near $evM.Heads['1'].Med 3) -and -not (Test-TlWhy $ev0 'health') -and -not (Test-TlWhy $evM 'health') -and (Test-TlWhy $evW 'health') -and -not (Test-TlWhy $evP 'health'))
Chk 'M3' $m3 "relecture : sans Mix tete 0 $($ev0.Heads['0'].N) pistes, mediane $($ev0.Heads['0'].Med), estimation $($ev0.Heads['0'].Est) ; pistes adaptees hors de l estimation : $($evM.Heads['0'].N) pistes, mediane $($evM.Heads['0'].Med), estimation $($evM.Heads['0'].Est) ; piste adaptee a surveiller : relecture refusee ($(Test-TlWhy $evW 'health')), protegee : non ($(Test-TlWhy $evP 'health'))"
# M4 : Get-TargetWriteMix : pistes de Mix presentes dans la mesure du lecteur cible, aux conditions de Get-TargetWriteProt
$rbQ = New-TlRead
$script:LastTargetWrites = @{ 'ALPHA>BETA' = (New-TlMem @('0.0', '40.1', '85.0')) }
$q1 = Get-TargetWriteMix 'BETA' $rbQ; $q2 = Get-TargetWriteMix 'ALPHA' $rbQ; $q3 = Get-TargetWriteMix 'BETA' $null
$script:LastTargetWrites = @{ 'ALPHA>BETA' = (New-TlMem @('0.0') @() 158) }; $q4 = Get-TargetWriteMix 'BETA' $rbQ
$script:LastTargetWrites = @{ 'ALPHA>BETA' = (New-TlMem @('0.0') @() 160 'long') }; $q5 = Get-TargetWriteMix 'BETA' $rbQ
$script:LastTargetWrites = @{ 'ALPHA>BETA' = (New-TlMem) }; $q6 = Get-TargetWriteMix 'BETA' $rbQ
$script:LastTargetWrites = $null; $q7 = Get-TargetWriteMix 'BETA' $rbQ
$script:LastTargetWrites = @{}
Chk 'M4' ($q1 -is [hashtable] -and (@($q1.Keys | Sort-Object) -join ',') -ceq '0.0,40.1' -and @(@($q2, $q3, $q4, $q5, $q6, $q7) | Where-Object { $_ -isnot [hashtable] -or $_.Count -ne 0 }).Count -eq 0) "pistes adaptees rendues a la mesure du lecteur cible ($(@($q1.Keys | Sort-Object) -join ', ') ; piste hors de la mesure ecartee) ; table vide : lecteur qui a ecrit, mesure absente, 158 pistes, autre famille, memoire sans Mix, aucune memoire"

# =====================================================================================================================
# K : mesure de la disquette sur l image
Reset-TlStore
$k1 = Get-TrackLenMeasureSkip $ipfS 'std' $rfS $rgS
$k1n = Get-TrackLenMeasureSkip $ipfS 'std' @() @()
$script:Settings['trackLenFix'] = $false; $k1o = Get-TrackLenMeasureSkip $ipfS 'std' $rfS $rgS; $script:Settings['trackLenFix'] = $true
$k1z = @((Get-TrackLenMeasureSkip $ipfS 'hd' $rfS $rgS).Count, (Get-TrackLenMeasureSkip $adf 'std' $rfS $rgS).Count, (Get-TrackLenMeasureSkip $ipfU 'std' $rfS $rgS).Count, $k1o.Count)
# Image dont la mediane est entre les deux familles (entre-deux.ipf) : pistes a part ecartees, celles que l ecriture
# adapte (W3), sans garde ; mesuree comme une image a longues pistes (echelle negative) : seule la piste plus courte que
# la mediane, 9.0 (2 656 / 5 000 = 0,53)
$k1m = Get-TrackLenMeasureSkip $ipfM 'std' $rfS $rgS; $k1ml = Get-TrackLenMeasureSkip $ipfM 'long' $rgS $rfS
Chk 'K1' ((@($k1.Keys | Sort-Object) -join ',') -ceq '0.0,0.1,10.0,40.1' -and $k1['10.0'] -eq $true -and (@($k1n.Keys | Sort-Object) -join ',') -ceq '0.0,0.1,40.1' -and ($k1z -join ',') -ceq '0,0,0,0' -and
          (@($k1m.Keys | Sort-Object) -join ',') -ceq '3.1,7.0' -and (@($k1ml.Keys | Sort-Object) -join ',') -ceq '9.0') "pistes a ecarter de la mesure : $(@($k1.Keys | Sort-Object) -join ', ') ; longueurs nominales (sans courbe) : $(@($k1n.Keys | Sort-Object) -join ', ') ; aucune : haute densite, ADF, pistes de meme longueur, reglage decoche ($($k1z -join ',')) ; image dont la mediane est entre les deux familles : $(@($k1m.Keys | Sort-Object) -join ', ') (famille long track : $(@($k1ml.Keys | Sort-Object) -join ', '))"
# K2 : vraie Test-ContentMeasurable sur l IPF fabrique (courbes par tete de 80 valeurs). Cylindres mesures : blocs de 5
# cylindres, dont 0 a 4 et 10 a 14. 0.0 et 0.1 (105 000 bits, plus de 1,02 x la mediane) : deja ecartees (« longue ») ;
# 10.0 (101 250 bits, t 0,25) : ecartee par la regle de la 12.14 (« longueur ») ; 40.1 : cylindre non mesure ; 12.1 :
# piste vide (« absente ») ; reglage decoche : 10.0 mesuree comme avant
foreach ($ck in 'std_h0', 'std_h1', 'long_h0', 'long_h1') { $script:PrecompCurves[$ck]['Values'] = (Get-TlValues ([string]$script:PrecompCurves[$ck].Spec) 80) }
$txtWTracks.Text = ''
$k2err = ''; $cmOn = $null; $cmOff = $null
try {
    $cmOn = Test-ContentMeasurable $ipfS '(auto)'
    $script:Settings['trackLenFix'] = $false
    $cmOff = Test-ContentMeasurable $ipfS '(auto)'
} catch { $k2err = "$($_.Exception.Message)" }
$script:Settings['trackLenFix'] = $true
$k2 = (-not $k2err -and $cmOn -and $cmOn.Ok -and $cmOff -and $cmOff.Ok -and [string]$cmOn.PreSkip['10.0'] -ceq 'longueur' -and [string]$cmOn.PreSkip['0.0'] -ceq 'longue' -and [string]$cmOn.PreSkip['0.1'] -ceq 'longue' -and [string]$cmOn.PreSkip['12.1'] -ceq 'absente' -and
       -not $cmOn.PreSkip.ContainsKey('40.1') -and -not $cmOn.PreSkip.ContainsKey('79.0') -and -not $cmOff.PreSkip.ContainsKey('10.0') -and [string]$cmOff.PreSkip['0.0'] -ceq 'longue' -and $cmOn.PreSkip.Count -eq $cmOff.PreSkip.Count + 1)
Chk 'K2' $k2 "vraie Test-ContentMeasurable : mesurable $(if ($cmOn) { $cmOn.Ok } else { '-' })$(if ($cmOn -and -not $cmOn.Ok) { ' (' + $cmOn.Why + ')' }) ; ecartees avant l ecriture : $(if ($cmOn -and $cmOn.PreSkip) { (@($cmOn.PreSkip.Keys | Sort-Object { Get-TrackKeyOrder $_ }) | ForEach-Object { "$_ $($cmOn.PreSkip[$_])" }) -join ', ' } else { '-' }) ; reglage decoche : $(if ($cmOff -and $cmOff.PreSkip) { $cmOff.PreSkip.Count } else { '-' }) piste(s)$(if ($k2err) { " ; erreur : $k2err" })"

# =====================================================================================================================
# D : part depuis la mediane de l image. Longueurs de piste proches de celles d images IPF courantes ; courbes dont les
# motifs font 100 000 bits (standard) et 105 312 bits (long track) : echelle de 5 312 bits. Courbes par tete : standard
# « 0=41:40=55:70=66 » et « 0=45:40=60:70=70 », long track « 0=96:40=110:70=120 » et « 0=90:40=105:70=112 » ; courbes
# communes d une ecriture rapide : celles de la tete 0. Valeurs ecrites avant l adaptation : image a longues pistes
# « 0=69:40=80:70=90 » et « 0=72:40=84:70=96 », image standard « 0=40:40=50:70=60 » et « 0=50:40=60:70=70 ».
# Get-TrackLenWrite et Test-ContentMeasurable lisent, eux, les courbes du magasin (motifs de 100 000 et de 105 000
# bits : echelle de 5 000 bits)
$QS0 = '0=41:40=55:70=66'; $QS1 = '0=45:40=60:70=70'; $QL0 = '0=96:40=110:70=120'; $QL1 = '0=90:40=105:70=112'
$qS = @((New-TlCurve 'ALPHA' '' 0 $QS0 100000), (New-TlCurve 'ALPHA' '' 1 $QS1 100000))
$qL = @((New-TlCurve 'ALPHA' '' 0 $QL0 105312 $LT), (New-TlCurve 'ALPHA' '' 1 $QL1 105312 $LT))
$qSC = @((New-TlCurve 'ALPHA' '' $null $QS0 100000)); $qLC = @((New-TlCurve 'ALPHA' '' $null $QL0 105312 $LT))
$WL0 = '0=69:40=80:70=90'; $WL1 = '0=72:40=84:70=96'; $WS0 = '0=40:40=50:70=60'; $WS1 = '0=50:40=60:70=70'
function Get-TlKeys($t) { if ($null -eq $t) { return '-' }; return ((@($t.Keys) | Sort-Object { Get-TrackKeyOrder $_ }) -join ',') }
function Get-TlPre($cm) {
    if ($null -eq $cm -or $null -eq $cm.PreSkip) { return '-' }
    return ((@($cm.PreSkip.Keys) | Sort-Object { Get-TrackKeyOrder $_ } | ForEach-Object { "$_ $($cm.PreSkip[$_])" }) -join ', ')
}
Reset-TlStore
foreach ($ck in 'std_h0', 'std_h1', 'long_h0', 'long_h1') { $script:PrecompCurves[$ck]['Values'] = (Get-TlValues ([string]$script:PrecompCurves[$ck].Spec) 80) }
$txtWTracks.Text = ''
# D1 : image a longues pistes (mediane 105 560 bits), cylindre 0 de longueur standard : 0.0 de 100 320 bits, 0.1 de
# 100 296 bits ; famille long track (F = 105 312), autre famille standard (G = 100 000) : echelle negative.
#   0.0 : t = (100 320 - 105 560) / (100 000 - 105 312) = 5 240 / 5 312 = 0,98645 ; W = 69, RF = 96, RG = 41 :
#         69 x (1 + 0,98645 x (41 / 96 - 1)) = 69 x 0,43485 = 30,005 -> 30
#   0.1 : t = 5 264 / 5 312 = 0,99096 ; W = 72, RF = 90, RG = 45 : 72 x (1 - 0,99096 x 0,5) = 36,33 -> 36
# (mesuree depuis la longueur de la famille, 105 312 bits, la part de 0.0 vaudrait 4 992 / 5 312 = 0,940 et sa valeur 32.)
# Par Get-TrackLenWrite sur l IPF (famille long track d apres sa cellule), courbes du magasin : parts 5 240 / 5 000 et
# 5 264 / 5 000, bornees a 1 : tete 0 : 120 x 100 / 120 = 100 ; tete 1 : 99 x 90 / 99 = 90 (depuis la longueur de la
# famille, 105 000 bits : part 0,936 et 101 pour la tete 0)
$bitsD1 = New-TlBits 80 105560 @{ '0.0' = 100320; '0.1' = 100296 }
$ipfD1 = Join-Path $imgDir 'longues-cylindre0.ipf'; New-TlIpf $ipfD1 80 $bitsD1
$pD1 = Get-TrackLenPlan $bitsD1 'long' $true @{ 0 = $WL0; 1 = $WL1 } $map @(0, 1) $null $qL $qS 140
$jD1 = Get-TrackLenLogText $pD1 $true 'ALPHA' ''
$jD1w = "Précompensation adaptée à la longueur de 2 piste(s) : 0.0, 0.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Long track 1,89 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Long track 1,89 us et celle de la famille Standard 2 us ; tête 0 : cylindre 0, 69 → 30 ns ; tête 1 : cylindre 0, 72 → 36 ns."
$wD1 = Get-TrackLenWrite $ipfD1 '(auto)' $true '' @(0, 1) $G0 $G1 $twO '' $wfW $null $null
$d1 = [ordered]@{}
$d1['mediane et longueurs des familles'] = ($pD1.On -eq $true -and [string]$pD1.Why -ceq '' -and $pD1.MedBits -eq 105560 -and $pD1.BitsF -eq 105312 -and $pD1.BitsG -eq 100000)
$d1['parts depuis la mediane'] = ($pD1.Tracks.Count -eq 2 -and (Near $pD1.Tracks['0.0'].T (5240 / 5312)) -and (Near $pD1.Tracks['0.1'].T (5264 / 5312)))
$d1['valeurs ecrites'] = ((Get-TlDigest $pD1) -ceq '0.0:69>30@0/t0.986 0.1:72>36@1/t0.991' -and (@($pD1.Concerned) -join ',') -ceq '0.0,0.1')
$d1['profils par tete'] = ([string]$pD1.Specs[0] -ceq '0=30:1=69:40=80:70=90' -and [string]$pD1.Specs[1] -ceq '0=36:1=72:40=84:70=96')
$d1['ligne de journal'] = ($jD1 -ceq $jD1w)
$d1['Get-TrackLenWrite sur l IPF'] = ($wD1 -and [string]$wD1.Plan.Fam -ceq 'long' -and $wD1.Plan.MedBits -eq 105560 -and [string]$wD1.P0 -ceq '0=100:1=120:40=100:70=90' -and [string]$wD1.P1 -ceq '0=90:1=99:40=84:70=65' -and (@($wD1.Mix) -join ',') -ceq '0.0,0.1')
$d1Bad = @($d1.Keys | Where-Object { -not $d1[$_] })
Chk 'D1' ($d1Bad.Count -eq 0) "image a longues pistes (mediane 105 560 bits), cylindre 0 de longueur standard : $(Get-TlDigest $pD1) ; tete 0 « $($pD1.Specs[0]) », tete 1 « $($pD1.Specs[1]) » ; par Get-TrackLenWrite : « $(if ($wD1) { $wD1.P0 } else { '-' }) » et « $(if ($wD1) { $wD1.P1 } else { '-' }) » ; ecarts : $(if ($d1Bad.Count) { $d1Bad -join ', ' } else { 'aucun' })"
# D2 : image standard (mediane 100 264 bits), longue piste 0.1 de 111 408 bits : t = 11 144 / 5 312 = 2,098 ; W = 50,
# RF = 45, RG = 90. a) Plan sans $beyond (lot 3b : toute ecriture autre que pour un lecteur cible avec le facteur) : part
# bornee a 1, comme en 12.14 : 50 x 90 / 45 = 100. b) Avec $beyond (12.15, sous la borne de 2,1) : 50 x (1 + 2,098 x 1) =
# 154,9, ramene a la borne de precompensation : 140 ; tete 0 : profil rendu tel quel (sans la borne : cas X6)
$bitsD2 = New-TlBits 80 100264 @{ '0.1' = 111408 }
$ipfD2 = Join-Path $imgDir 'standard-longue-piste.ipf'; New-TlIpf $ipfD2 80 $bitsD2
$pD2 = Get-TrackLenPlan $bitsD2 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140 $true
$pD2o = Get-TrackLenPlan $bitsD2 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140
Chk 'D2' ((Get-TlDigest $pD2o) -ceq '0.1:50>100@1/t1' -and [string]$pD2o.Specs[1] -ceq '0=100:1=50:40=60:70=70' -and $pD2o.Tracks['0.1'].Ext -eq $false -and (Test-SameRef $pD2o.Specs[0] $WS0) -and
          $pD2.On -eq $true -and $pD2.MedBits -eq 100264 -and $pD2.BitsF -eq 100000 -and $pD2.BitsG -eq 105312 -and $pD2.Tracks.Count -eq 1 -and (Near $pD2.Tracks['0.1'].T (11144 / 5312)) -and (Get-TlDigest $pD2) -ceq '0.1:50>140@1/t2.098' -and
          (Test-SameRef $pD2.Specs[0] $WS0) -and [string]$pD2.Specs[1] -ceq '0=140:1=50:40=60:70=70') "image standard (mediane 100 264 bits), piste 0.1 de 111 408 bits : sans `$beyond, part bornee a 1 comme en 12.14 : $(Get-TlDigest $pD2o) ; avec `$beyond, part 2,098, loi prolongee, valeur ramenee a la borne de 140 : $(Get-TlDigest $pD2) ; tete 1 « $($pD2.Specs[1]) », tete 0 telle quelle"
# D3 : image standard dont toutes les pistes depassent ensemble la longueur du motif de la courbe (100 000 bits) : 96
# pistes de 101 208 bits, 4 de 101 200 (78.0 a 79.1), 30 de 101 600 (tete 0 des cylindres 0 a 29) et 30 de 101 707
# (tete 1 des memes cylindres) ; mediane 101 208. Part la plus forte : 499 / 5 312 = 0,094 (499 / 5 000 = 0,0998 avec
# les courbes du magasin) : aucune piste concernee, plan inactif, aucune ligne, chaines rendues telles quelles, en
# ecriture lente comme en ecriture rapide. (Mesurees depuis la longueur de la famille, les 60 pistes de 101 600 et de
# 101 707 bits auraient les parts 0,30 et 0,32, au-dessus du seuil, et les 100 autres resteraient dessous.)
$overD3 = @{ '78.0' = 101200; '78.1' = 101200; '79.0' = 101200; '79.1' = 101200 }
foreach ($c in 0..29) { $overD3["$c.0"] = 101600; $overD3["$c.1"] = 101707 }
$bitsD3 = New-TlBits 80 101208 $overD3
$ipfD3 = Join-Path $imgDir 'standard-ensemble.ipf'; New-TlIpf $ipfD3 80 $bitsD3
$d3out = @(@($bitsD3.Values) | Where-Object { $_ -lt 101200 -or $_ -gt 101707 }).Count
$pD3 = Get-TrackLenPlan $bitsD3 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140
$pD3f = Get-TrackLenPlan $bitsD3 'std' $false @{ 0 = $WS0; 1 = $null } $map @(0, 1) $null $qSC $qLC 140
$wD3 = Get-TrackLenWrite $ipfD3 '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
$d3 = [ordered]@{}
$d3['image : 160 pistes de 101 200 a 101 707 bits, mediane 101 208'] = ($bitsD3.Count -eq 160 -and $d3out -eq 0 -and $pD3.MedBits -eq 101208 -and $pD3.BitsF -eq 100000 -and $pD3.BitsG -eq 105312)
$d3['ecriture lente : plan inactif, chaines telles quelles, aucune ligne'] = ($pD3.On -eq $false -and [string]$pD3.Why -ceq '' -and @($pD3.Concerned).Count -eq 0 -and @($pD3.Mix).Count -eq 0 -and $pD3.Tracks.Count -eq 0 -and (Test-SameRef $pD3.Specs[0] $WS0) -and (Test-SameRef $pD3.Specs[1] $WS1) -and (Get-TrackLenLogText $pD3 $true 'ALPHA' '') -ceq '')
$d3['ecriture rapide : de meme'] = ($pD3f.On -eq $false -and @($pD3f.Concerned).Count -eq 0 -and @($pD3f.Left).Count -eq 0 -and (Test-SameRef $pD3f.Specs[0] $WS0) -and (Get-TrackLenLogText $pD3f $false 'ALPHA' '') -ceq '')
$d3['Get-TrackLenWrite sur l IPF'] = ($wD3 -and [string]$wD3.Plan.Fam -ceq 'std' -and $wD3.Plan.MedBits -eq 101208 -and (Test-SameRef $wD3.P0 $F0) -and (Test-SameRef $wD3.P1 $F1) -and [string]$wD3.Line -ceq '' -and @($wD3.Mix).Count -eq 0)
$d3Bad = @($d3.Keys | Where-Object { -not $d3[$_] })
Chk 'D3' ($d3Bad.Count -eq 0) "image standard dont toutes les pistes font 101 200 a 101 707 bits (mediane $($pD3.MedBits)) : $(@($pD3.Concerned).Count) piste concernee, plan actif $($pD3.On), ligne « $(Get-TrackLenLogText $pD3 $true 'ALPHA' '') » ; $(@($d3.Keys) -join ' ; ') ; ecarts : $(if ($d3Bad.Count) { $d3Bad -join ', ' } else { 'aucun' })"
# D4 : piste de l autre cote de la mediane : rien n est extrapole. Image standard (mediane 100 264 bits), piste 5.0 plus
# courte (98 000 bits) ; image a longues pistes (mediane 105 560 bits), piste 5.0 plus longue (110 000 bits)
$bitsD4 = New-TlBits 80 100264 @{ '5.0' = 98000 }
$ipfD4 = Join-Path $imgDir 'standard-piste-courte.ipf'; New-TlIpf $ipfD4 80 $bitsD4
$pD4s = Get-TrackLenPlan $bitsD4 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140
$pD4l = Get-TrackLenPlan (New-TlBits 80 105560 @{ '5.0' = 110000 }) 'long' $true @{ 0 = $WL0; 1 = $WL1 } $map @(0, 1) $null $qL $qS 140
$wD4 = Get-TrackLenWrite $ipfD4 '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
Chk 'D4' ($pD4s.On -eq $false -and @($pD4s.Concerned).Count -eq 0 -and $pD4s.MedBits -eq 100264 -and (Test-SameRef $pD4s.Specs[0] $WS0) -and (Test-SameRef $pD4s.Specs[1] $WS1) -and (Get-TrackLenLogText $pD4s $true 'ALPHA' '') -ceq '' -and
          $pD4l.On -eq $false -and @($pD4l.Concerned).Count -eq 0 -and $pD4l.MedBits -eq 105560 -and (Test-SameRef $pD4l.Specs[0] $WL0) -and (Test-SameRef $pD4l.Specs[1] $WL1) -and (Get-TrackLenLogText $pD4l $true 'ALPHA' '') -ceq '' -and
          $wD4 -and (Test-SameRef $wD4.P0 $F0) -and (Test-SameRef $wD4.P1 $F1) -and [string]$wD4.Line -ceq '' -and @($wD4.Mix).Count -eq 0) "piste de l autre cote de la mediane : image standard, piste de 98 000 bits : $(@($pD4s.Concerned).Count) piste concernee ; image a longues pistes, piste de 110 000 bits : $(@($pD4l.Concerned).Count) ; profils tels quels, aucune ligne ; par Get-TrackLenWrite : de meme"
# D5 : image dont la mediane est entre les deux familles (102 122 bits, famille standard), pistes a part :
#   3.1 de 107 500 bits : t = 5 378 / 5 312 = 1,0124 ; W = 50, RF = 45, RG = 90 : a) plan sans $beyond (lot 3b) : part
#   bornee a 1 comme en 12.14 : 100, ligne de la 12.14 ; b) avec $beyond (loi prolongee) : 50 x 2,0124 = 100,62 -> 101 ;
#   7.0 de 104 778 bits : t = 2 656 / 5 312 = 0,5 ; W = 40, RF = 41, RG = 96 : 40 x (1 + 0,5 x (96 / 41 - 1)) = 66,83 -> 67 ;
#   9.0 de 99 466 bits, plus courte que la mediane : part 0.
# Aucune garde : la longueur mediane, a 2 122 / 5 312 = 0,40 de celle de la famille, ne compte pas. La meme image
# ecrite avec la famille long track (echelle negative) : seule 9.0 a une part, 2 656 / 5 312 = 0,5 ; W = 69, RF = 96,
# RG = 41 : 69 x (1 + 0,5 x (41 / 96 - 1)) = 49,23 -> 49
$bitsD5 = New-TlBits 80 102122 $overM
$pD5 = Get-TrackLenPlan $bitsD5 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140 $true
$pD5o = Get-TrackLenPlan $bitsD5 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140
$jD5ow = "Précompensation adaptée à la longueur de 2 piste(s) : 3.1, 7.0. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 0 : cylindre 7, 40 → 67 ns ; tête 1 : cylindre 3, 50 → 100 ns."
$pD5l = Get-TrackLenPlan $bitsD5 'long' $true @{ 0 = $WL0; 1 = $WL1 } $map @(0, 1) $null $qL $qS 140
$jD5 = Get-TrackLenLogText $pD5 $true 'ALPHA' ''
$jD5w = "Précompensation adaptée à la longueur de 2 piste(s) : 3.1, 7.0. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us, ou au-delà pour 1 piste(s) qui dépassent la longueur des autres pistes de plus que l'écart de longueur entre les deux familles (3.1) : progression plus forte, mesurée sur le matériel pour ce type d'écriture, jusqu'à la plus grande longueur essayée ; tête 0 : cylindre 7, 40 → 67 ns ; tête 1 : cylindre 3, 50 → 101 ns."
$d5 = [ordered]@{}
$d5['a) sans $beyond : plan et ligne de la 12.14'] = ((Get-TlDigest $pD5o) -ceq '3.1:50>100@1/t1 7.0:40>67@0/t0.5' -and [string]$pD5o.Specs[1] -ceq '0=50:3=100:4=50:40=60:70=70' -and [string]$pD5o.Specs[0] -ceq '0=40:7=67:8=40:40=50:70=60' -and
                                                   (Get-TrackLenLogText $pD5o $true 'ALPHA' '') -ceq $jD5ow)
$d5['plan actif sans raison, mediane 102 122'] = ($pD5.On -eq $true -and [string]$pD5.Why -ceq '' -and $pD5.MedBits -eq 102122 -and (@($pD5.Concerned) -join ',') -ceq '3.1,7.0')
$d5['parts depuis la mediane'] = ($pD5.Tracks.Count -eq 2 -and (Near $pD5.Tracks['3.1'].T (5378 / 5312)) -and (Near $pD5.Tracks['7.0'].T 0.5))
$d5['valeurs et profils'] = ((Get-TlDigest $pD5) -ceq '3.1:50>101@1/t1.012 7.0:40>67@0/t0.5' -and [string]$pD5.Specs[0] -ceq '0=40:7=67:8=40:40=50:70=60' -and [string]$pD5.Specs[1] -ceq '0=50:3=101:4=50:40=60:70=70')
$d5['ligne de journal'] = ($jD5 -ceq $jD5w)
$d5['famille long track : la piste plus courte seule'] = ($pD5l.On -eq $true -and (Get-TlDigest $pD5l) -ceq '9.0:69>49@0/t0.5' -and [string]$pD5l.Specs[0] -ceq '0=69:9=49:10=69:40=80:70=90' -and (Test-SameRef $pD5l.Specs[1] $WL1))
$d5Bad = @($d5.Keys | Where-Object { -not $d5[$_] })
Chk 'D5' ($d5Bad.Count -eq 0) "image dont la mediane (102 122 bits) est entre les deux familles : $(Get-TlDigest $pD5) ; tete 0 « $($pD5.Specs[0]) », tete 1 « $($pD5.Specs[1]) » ; raison « $($pD5.Why) » ; famille long track : $(Get-TlDigest $pD5l) ; ecarts : $(if ($d5Bad.Count) { $d5Bad -join ', ' } else { 'aucun' })"
# D6 : ecriture rapide (un profil pour les deux tetes, courbes communes) et mesure sur l image.
# Image de D1 : les deux pistes du cylindre 0 ont la meme part depuis la mediane (0,98645 et 0,99096, ecart 0,0045 <=
# 0,1) : moyenne 10 504 / 10 624 = 0,98870 ; W = 69 : 69 x (1 + 0,98870 x (41 / 96 - 1)) = 29,92 -> 30.
# Image standard (mediane 101 208 bits) : cylindre 0 : 0.0 de 106 520 bits (t = 5 312 / 5 312 = 1) et 0.1 de 106 200 bits
# (t = 4 992 / 5 312 = 0,93976), ecart 0,060 : moyenne 0,96988 ; W = 40 : 40 x (1 + 0,96988 x (96 / 41 - 1)) = 92,04 ->
# 92 (depuis la longueur de la famille, les deux parts seraient bornees a 1 et la valeur vaudrait 94) ; cylindre 12 :
# 12.0 de 102 536 bits (t = 1 328 / 5 312 = 0,25) face a 12.1 de la longueur mediane (t = 0) : laissee.
# La meme image en ecriture lente : 0.0 : 40 x 96 / 41 = 93,66 -> 94 ; 0.1 : 50 x (1 + 0,93976) = 96,99 -> 97 ; 12.0 :
# 40 x (1 + 0,25 x (96 / 41 - 1)) = 53,41 -> 53
$bitsD6 = New-TlBits 80 101208 @{ '0.0' = 106520; '0.1' = 106200; '12.0' = 102536 }
$ipfD6 = Join-Path $imgDir 'standard-a-part.ipf'; New-TlIpf $ipfD6 80 $bitsD6
$pD6l = Get-TrackLenPlan $bitsD1 'long' $false @{ 0 = $WL0; 1 = $null } $map @(0, 1) $null $qLC $qSC 140
$pD6f = Get-TrackLenPlan $bitsD6 'std' $false @{ 0 = $WS0; 1 = $null } $map @(0, 1) $null $qSC $qLC 140
$pD6s = Get-TrackLenPlan $bitsD6 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140
# Mesure sur l image : pistes ecartees par Get-TrackLenMeasureSkip (memes courbes que les plans) = pistes adaptees par
# l ecriture lente : D1 : 0.0 et 0.1 ; D2 : 0.1 ; D3 et D4 : aucune ; D5 : 3.1 et 7.0 ; image standard de D6 : 0.0, 0.1
# et 12.0
$kD = @((Get-TlKeys (Get-TrackLenMeasureSkip $ipfD1 'long' $qL $qS)), (Get-TlKeys (Get-TrackLenMeasureSkip $ipfD2 'std' $qS $qL)), (Get-TlKeys (Get-TrackLenMeasureSkip $ipfD3 'std' $qS $qL)), (Get-TlKeys (Get-TrackLenMeasureSkip $ipfD4 'std' $qS $qL)),
        (Get-TlKeys (Get-TrackLenMeasureSkip $ipfM 'std' $qS $qL)), (Get-TlKeys (Get-TrackLenMeasureSkip $ipfD6 'std' $qS $qL)))
$mD = @((@($pD1.Mix) -join ','), (@($pD2.Mix) -join ','), (@($pD3.Mix) -join ','), (@($pD4s.Mix) -join ','), (@($pD5.Mix) -join ','), (@($pD6s.Mix) -join ','))
# Vraie Test-ContentMeasurable (courbes du magasin, cylindres mesures : 0 a 4, 10 a 14, 20 a 24...). Image de D1 : 0.0
# et 0.1, plus courtes que la mediane, ecartees par cette regle (« longueur »). Image de D3 : aucune piste ecartee
# (depuis la longueur de la famille, 30 pistes des cylindres mesures l auraient ete). Image standard de D6 : 0.0 et 0.1
# depassent 1,02 x la mediane (« longue », regle de la mesure), 12.0 est ecartee par cette regle (« longueur »).
# Reglage decoche : aucune piste « longueur »
$d6err = ''; $cmD = @('-', '-', '-'); $cmDo = @('-', '-', '-'); $cmOk = $false
try {
    $cmA = Test-ContentMeasurable $ipfD1 '(auto)'; $cmB = Test-ContentMeasurable $ipfD3 '(auto)'; $cmC = Test-ContentMeasurable $ipfD6 '(auto)'
    $cmD = @((Get-TlPre $cmA), (Get-TlPre $cmB), (Get-TlPre $cmC))
    $script:Settings['trackLenFix'] = $false
    $cmAo = Test-ContentMeasurable $ipfD1 '(auto)'; $cmBo = Test-ContentMeasurable $ipfD3 '(auto)'; $cmCo = Test-ContentMeasurable $ipfD6 '(auto)'
    $cmDo = @((Get-TlPre $cmAo), (Get-TlPre $cmBo), (Get-TlPre $cmCo))
    $cmOk = ($cmA.Ok -eq $true -and $cmB.Ok -eq $true -and $cmC.Ok -eq $true -and $cmAo.Ok -eq $true -and $cmBo.Ok -eq $true -and $cmCo.Ok -eq $true -and [string]$cmA.Fam -ceq 'long' -and [string]$cmB.Fam -ceq 'std' -and [string]$cmC.Fam -ceq 'std')
} catch { $d6err = "$($_.Exception.Message)" }
$script:Settings['trackLenFix'] = $true
$d6 = [ordered]@{}
$d6['ecriture rapide, image a longues pistes : cylindre 0 adapte'] = ((Get-TlDigest $pD6l) -ceq '0.0:69>30@0/t0.989 0.1:69>30@0/t0.989' -and (Near $pD6l.Tracks['0.0'].T (10504 / 10624)) -and [string]$pD6l.Specs[0] -ceq '0=30:1=69:40=80:70=90' -and $null -eq $pD6l.Specs[1] -and @($pD6l.Left).Count -eq 0)
$d6['ecriture rapide, image standard : cylindre 0 adapte, 12.0 laissee'] = ((Get-TlDigest $pD6f) -ceq '0.0:40>92@0/t0.97 0.1:40>92@0/t0.97' -and (Near $pD6f.Tracks['0.1'].T ((1 + 4992 / 5312) / 2)) -and [string]$pD6f.Specs[0] -ceq '0=92:1=40:40=50:70=60' -and
                                                                           (@($pD6f.Left) -join ',') -ceq '12.0' -and (@($pD6f.Concerned) -join ',') -ceq '0.0,0.1,12.0' -and $pD6f.MedBits -eq 101208)
$d6['ecriture lente, image standard'] = ((Get-TlDigest $pD6s) -ceq '0.0:40>94@0/t1 0.1:50>97@1/t0.94 12.0:40>53@0/t0.25' -and [string]$pD6s.Specs[0] -ceq '0=94:1=40:12=53:13=40:40=50:70=60' -and [string]$pD6s.Specs[1] -ceq '0=97:1=50:40=60:70=70')
$d6['pistes ecartees de la mesure'] = (($kD -join ' | ') -ceq '0.0,0.1 | 0.1 |  |  | 3.1,7.0 | 0.0,0.1,12.0')
$d6['pistes ecartees = pistes adaptees'] = (($kD -join ' | ') -ceq ($mD -join ' | '))
$d6['vraie Test-ContentMeasurable'] = (-not $d6err -and $cmOk -and ($cmD -join ' | ') -ceq '0.0 longueur, 0.1 longueur |  | 0.0 longue, 0.1 longue, 12.0 longueur')
$d6['vraie Test-ContentMeasurable, reglage decoche'] = (-not $d6err -and ($cmDo -join ' | ') -ceq ' |  | 0.0 longue, 0.1 longue')
$d6Bad = @($d6.Keys | Where-Object { -not $d6[$_] })
Chk 'D6' ($d6Bad.Count -eq 0) "ecriture rapide : image a longues pistes $(Get-TlDigest $pD6l) ; image standard $(Get-TlDigest $pD6f), laissee $(@($pD6f.Left) -join ', ') ; mesure sur l image, pistes ecartees : $($kD -join ' | ') (adaptees : $($mD -join ' | ')) ; vraie Test-ContentMeasurable : $($cmD -join ' | ') ; reglage decoche : $($cmDo -join ' | ')$(if ($d6err) { " ; erreur : $d6err" }) ; ecarts : $(if ($d6Bad.Count) { $d6Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
# D (suite, verification du lot A4) : mediane de toute l image, borne haute de la part
# D7 : la mediane est celle de TOUTES les pistes de l image, quelles que soient les pistes et les tetes ecrites.
# a) Image standard de D6 (mediane 101 208 bits), champ Pistes « c=0 » : seules 0.0 (106 520 bits) et 0.1 (106 200 bits)
#    sont ecrites ; parts depuis la mediane de l image : 1 et 4 992 / 5 312 = 0,93976 : 40 x 96 / 41 = 93,66 -> 94 ;
#    50 x (1 + 0,93976 x (90 / 45 - 1)) = 96,99 -> 97. (Depuis la mediane des deux seules pistes ecrites, 106 360 bits,
#    les parts vaudraient 160 / 5 312 = 0,03 et 0 : rien.) Par Get-TrackLenWrite sur l IPF, champ Pistes « c=0 »,
#    courbes du magasin (echelle de 5 000 bits) : parts 5 312 / 5 000 = 1,0624 (12.15 rc2, lecteur pour lui-meme : V1 =
#    100 x 1,2 = 120 depasse deja 100 ns : borne max(120, 100), valeur de la rc1) et 4 992 / 5 000 = 0,9984 : 120 ;
#    90 x (1 + 0,9984 x 0,1) = 98,99 -> 99.
# b) Tete 1 seule ecrite : image standard, tete 0 de 101 208 bits, tete 1 : cylindres 0 a 44 de 106 520 bits (45
#    pistes), cylindres 45 a 79 de 101 208 bits ; mediane de l image : 101 208 (115 pistes sur 160) ; mediane de la
#    seule tete 1 : 106 520. Parts depuis la mediane de l image : 1 pour ces 45 pistes : cylindres 0 a 39 :
#    50 x 90 / 45 = 100 ; cylindres 40 a 44 : 60 x 105 / 60 = 105 ; profil de la tete 0, non ecrite, rendu tel quel
$selD7 = Get-TSpecSelection 'c=0'
$pD7a = Get-TrackLenPlan $bitsD6 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $selD7 $qS $qL 140
$wD7 = Get-TrackLenWrite $ipfD6 '(auto)' $true 'c=0' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
$overD7 = @{}; foreach ($c in 0..44) { $overD7["$c.1"] = 106520 }
$bitsD7 = New-TlBits 80 101208 $overD7
$pD7b = Get-TrackLenPlan $bitsD7 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(1) $null $qS $qL 140
$d7 = [ordered]@{}
$d7['champ Pistes c=0 : mediane de l image, les deux pistes ecrites adaptees'] = ($selD7.Ok -eq $true -and $pD7a.On -eq $true -and $pD7a.MedBits -eq 101208 -and (Get-TlDigest $pD7a) -ceq '0.0:40>94@0/t1 0.1:50>97@1/t0.94' -and
                                                                                 [string]$pD7a.Specs[0] -ceq '0=94:1=40:40=50:70=60' -and [string]$pD7a.Specs[1] -ceq '0=97:1=50:40=60:70=70')
$d7['champ Pistes c=0 par Get-TrackLenWrite'] = ($wD7 -and $wD7.Plan.MedBits -eq 101208 -and [string]$wD7.P0 -ceq '0=120:1=100:40=80:70=60' -and [string]$wD7.P1 -ceq '0=99:1=90:40=70:70=50' -and (@($wD7.Mix) -join ',') -ceq '0.0,0.1')
$d7['tete 1 seule : mediane de l image, 45 pistes adaptees'] = ($bitsD7.Count -eq 160 -and $pD7b.MedBits -eq 101208 -and @($pD7b.Mix).Count -eq 45 -and @($pD7b.Concerned).Count -eq 45 -and (Get-TlTrk $pD7b '0.1') -ceq '0.1:50>100@1/t1' -and
                                                               (Get-TlTrk $pD7b '44.1') -ceq '44.1:60>105@1/t1' -and -not $pD7b.Tracks.ContainsKey('45.1') -and -not $pD7b.Tracks.ContainsKey('0.0') -and
                                                               [string]$pD7b.Specs[1] -ceq '0=100:40=105:45=60:70=70' -and (Test-SameRef $pD7b.Specs[0] $WS0))
$d7Bad = @($d7.Keys | Where-Object { -not $d7[$_] })
Chk 'D7' ($d7Bad.Count -eq 0) "mediane de toutes les pistes de l image : champ Pistes c=0 : $(Get-TlDigest $pD7a) (mediane $($pD7a.MedBits)) ; par Get-TrackLenWrite : « $(if ($wD7) { $wD7.P0 } else { '-' }) » et « $(if ($wD7) { $wD7.P1 } else { '-' }) » ; tete 1 seule : $(@($pD7b.Mix).Count) pistes adaptees (mediane $($pD7b.MedBits)), profil « $($pD7b.Specs[1]) » ; ecarts : $(if ($d7Bad.Count) { $d7Bad -join ', ' } else { 'aucun' })"
# D8 : ecriture rapide, parts au-dela d un ecart entier : bornees a 1 AVANT la regle des deux pistes d un cylindre.
# Image standard (mediane 101 208 bits), cylindre 0 : 0.0 de 111 408 bits (10 200 / 5 312 = 1,92) et 0.1 de 106 520 bits
# (5 312 / 5 312 = 1) : ecart de 0,92 au-dela de TrackLenPairTol : 12.15, parts bornees a 1 comme en 12.14, meme part,
# cylindre adapte : 40 x 96 / 41 = 93,66 -> 94 ; aucune piste laissee (sans la borne, l ecart de 0,92 entre les deux
# parts laisserait le cylindre ; autres cas de l ecriture rapide au-dela de 1 : X4). Image a longues pistes (mediane 105 560
# bits), cylindre 0 : 0.0 de 95 000 bits (10 560 / 5 312 = 1,99, bornee a 1) et 0.1 de 100 248 bits (5 312 / 5 312 = 1) :
# 69 x 41 / 96 = 29,47 -> 29
$pD8s = Get-TrackLenPlan (New-TlBits 80 101208 @{ '0.0' = 111408; '0.1' = 106520 }) 'std' $false @{ 0 = $WS0; 1 = $null } $map @(0, 1) $null $qSC $qLC 140
$pD8l = Get-TrackLenPlan (New-TlBits 80 105560 @{ '0.0' = 95000; '0.1' = 100248 }) 'long' $false @{ 0 = $WL0; 1 = $null } $map @(0, 1) $null $qLC $qSC 140
Chk 'D8' ($pD8s.On -eq $true -and (Get-TlDigest $pD8s) -ceq '0.0:40>94@0/t1 0.1:40>94@0/t1' -and @($pD8s.Left).Count -eq 0 -and [string]$pD8s.Specs[0] -ceq '0=94:1=40:40=50:70=60' -and (Near $pD8s.Tracks['0.0'].T 1) -and
          $pD8l.On -eq $true -and (Get-TlDigest $pD8l) -ceq '0.0:69>29@0/t1 0.1:69>29@0/t1' -and @($pD8l.Left).Count -eq 0 -and [string]$pD8l.Specs[0] -ceq '0=29:1=69:40=80:70=90' -and (Near $pD8l.Tracks['0.1'].T 1)) "ecriture rapide, parts au-dela d un ecart entier bornees a 1 avant la regle des deux pistes : image standard $(Get-TlDigest $pD8s), laissees $(@($pD8s.Left).Count) ; image a longues pistes $(Get-TlDigest $pD8l), laissees $(@($pD8l.Left).Count)"

# =====================================================================================================================
# D (suite, version finale) : longueur de reference = valeur centrale haute des pistes (Get-TrackLenRefBits)
# D9 : image coupee en deux moities egales : cylindres 0 a 39 (80 pistes) de 100 400 bits, cylindres 40 a 79 (80 pistes)
# de 105 672 bits. Valeur centrale haute (indice 80 des 160 longueurs triees) : 105 672, celle qui donne la famille de
# l image (Get-IpfCellInfo : cellule de 200 000 000 / 105 672 = 1 892,6 ns, sous le seuil de 1 950 : long track).
# Famille long track (F = 105 312, G = 100 000) : 80 pistes de 100 400 bits, t = (100 400 - 105 672) / (100 000 -
# 105 312) = 5 272 / 5 312 = 0,99247 ; pistes de 105 672 bits : t = 0.
#   tete 0, cylindres 0 a 39 : W = 69, RF = 96, RG = 41 : 69 x (1 + 0,99247 x (41 / 96 - 1)) = 69 x 0,43140 = 29,77 -> 30
#   tete 1, cylindres 0 a 39 : W = 72, RF = 90, RG = 45 : 72 x (1 - 0,99247 x 0,5) = 36,27 -> 36
# Profils : « 0=30:40=80:70=90 » et « 0=36:40=84:70=96 ». Ecriture rapide (courbes communes de la tete 0) : les deux
# pistes de chaque cylindre 0 a 39 ont la meme part : 30, « 0=30:40=80:70=90 ». Mesure sur l image : les memes 80 pistes
# ecartees. Par Get-TrackLenWrite (courbes du magasin, echelle 5 000 bits : t = 5 272 / 5 000, bornee a 1) : tete 0
# 120 x 100 / 120 = 100 (cylindres 0 a 39, puis 100 de la chaine recue jusqu au 69) : « 0=100:70=90 » ; tete 1
# 99 x 90 / 99 = 90 : « 0=90:40=84:70=65 ».
# (Avec Get-Median, d avant la version finale : reference (100 400 + 105 672) / 2 = 103 036, t = 2 636 / 5 312 = 0,496 :
# tete 0 49 ns au lieu de 30.)
$overD9 = @{}; foreach ($c in 0..39) { $overD9["$c.0"] = 100400; $overD9["$c.1"] = 100400 }
$bitsD9 = New-TlBits 80 105672 $overD9
$ipfD9 = Join-Path $imgDir 'moities-egales.ipf'; New-TlIpf $ipfD9 80 $bitsD9
$ciD9 = Get-IpfCellInfo $ipfD9
$pD9 = Get-TrackLenPlan $bitsD9 'long' $true @{ 0 = $WL0; 1 = $WL1 } $map @(0, 1) $null $qL $qS 140
$pD9f = Get-TrackLenPlan $bitsD9 'long' $false @{ 0 = $WL0; 1 = $null } $map @(0, 1) $null $qLC $qSC 140
$kD9 = Get-TrackLenMeasureSkip $ipfD9 'long' $qL $qS
$wD9 = Get-TrackLenWrite $ipfD9 '(auto)' $true '' @(0, 1) $G0 $G1 $twO '' $wfW $null $null
$keysD9 = @(foreach ($c in 0..39) { "$c.0"; "$c.1" }) | Sort-Object
$d9 = [ordered]@{}
$d9['image : 160 pistes, moities de 80, Get-Median entre les deux (103 036)'] = ($bitsD9.Count -eq 160 -and @(@($bitsD9.Values) | Where-Object { $_ -eq 100400 }).Count -eq 80 -and (Get-Median @($bitsD9.Values)) -eq 103036)
$d9['famille de l image par sa cellule : 105 672 bits, long track'] = ($ciD9.Bits -eq 105672 -and [double]$ciD9.CellNs -lt [double]$script:PrecompThresholdNs)
$d9['reference = valeur de la famille'] = ($pD9.MedBits -eq 105672 -and $pD9.MedBits -eq [double]$ciD9.Bits -and $pD9.BitsF -eq 105312 -and $pD9.BitsG -eq 100000)
$d9['ecriture lente : 80 pistes, part 0,99247'] = ($pD9.On -eq $true -and @($pD9.Mix).Count -eq 80 -and @($pD9.Concerned).Count -eq 80 -and (Near $pD9.Tracks['0.0'].T (5272 / 5312)) -and (Near $pD9.Tracks['39.1'].T (5272 / 5312)) -and
                                                  ((@($pD9.Mix) | Sort-Object) -join ',') -ceq ($keysD9 -join ',') -and -not $pD9.Tracks.ContainsKey('40.0'))
$d9['ecriture lente : valeurs et profils'] = ((Get-TlTrk $pD9 '0.0') -ceq '0.0:69>30@0/t0.992' -and (Get-TlTrk $pD9 '39.1') -ceq '39.1:72>36@1/t0.992' -and [string]$pD9.Specs[0] -ceq '0=30:40=80:70=90' -and [string]$pD9.Specs[1] -ceq '0=36:40=84:70=96')
$d9['ecriture rapide'] = ($pD9f.On -eq $true -and @($pD9f.Mix).Count -eq 80 -and @($pD9f.Left).Count -eq 0 -and (Get-TlTrk $pD9f '20.1') -ceq '20.1:69>30@0/t0.992' -and [string]$pD9f.Specs[0] -ceq '0=30:40=80:70=90' -and $null -eq $pD9f.Specs[1])
$d9['mesure sur l image : memes 80 pistes'] = ($kD9.Count -eq 80 -and ((@($kD9.Keys) | Sort-Object) -join ',') -ceq ($keysD9 -join ','))
$d9['Get-TrackLenWrite sur l IPF'] = ($wD9 -and [string]$wD9.Plan.Fam -ceq 'long' -and $wD9.Plan.MedBits -eq 105672 -and [string]$wD9.P0 -ceq '0=100:70=90' -and [string]$wD9.P1 -ceq '0=90:40=84:70=65' -and @($wD9.Mix).Count -eq 80)
$d9Bad = @($d9.Keys | Where-Object { -not $d9[$_] })
Chk 'D9' ($d9Bad.Count -eq 0) "image en deux moities egales (80 x 100 400 et 80 x 105 672 bits) : reference $($pD9.MedBits) (cellule de l image : $($ciD9.Bits) bits), $(@($pD9.Mix).Count) pistes adaptees, tete 0 « $($pD9.Specs[0]) », tete 1 « $($pD9.Specs[1]) » ; rapide « $($pD9f.Specs[0]) » ; mesure : $($kD9.Count) pistes ecartees ; par Get-TrackLenWrite : « $(if ($wD9) { $wD9.P0 } else { '-' }) » et « $(if ($wD9) { $wD9.P1 } else { '-' }) » ; ecarts : $(if ($d9Bad.Count) { $d9Bad -join ', ' } else { 'aucun' })"
# D10 : nombre pair, valeurs centrales differentes de quelques bits (cas courant) : cylindres 0 a 39 de 101 208 bits,
# 40 a 79 de 101 212 bits. Reference : 101 212 (Get-Median : 101 210). Famille standard : pistes de 101 208 bits de
# l autre cote de la reference (part 0), pistes de 101 212 bits : part 0 : rien d adapte, chaines rendues telles quelles
# en ecriture lente et rapide, aucune piste ecartee de la mesure, aucune ligne
$overD10 = @{}; foreach ($c in 0..39) { $overD10["$c.0"] = 101208; $overD10["$c.1"] = 101208 }
$bitsD10 = New-TlBits 80 101212 $overD10
$ipfD10 = Join-Path $imgDir 'centrales-proches.ipf'; New-TlIpf $ipfD10 80 $bitsD10
$pD10 = Get-TrackLenPlan $bitsD10 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140
$pD10f = Get-TrackLenPlan $bitsD10 'std' $false @{ 0 = $WS0; 1 = $null } $map @(0, 1) $null $qSC $qLC 140
$kD10 = Get-TrackLenMeasureSkip $ipfD10 'std' $qS $qL
Chk 'D10' ($pD10.MedBits -eq 101212 -and (Get-IpfCellInfo $ipfD10).Bits -eq 101212 -and $pD10.On -eq $false -and @($pD10.Concerned).Count -eq 0 -and $pD10.Tracks.Count -eq 0 -and (Test-SameRef $pD10.Specs[0] $WS0) -and (Test-SameRef $pD10.Specs[1] $WS1) -and
           (Get-TrackLenLogText $pD10 $true 'ALPHA' '') -ceq '' -and $pD10f.On -eq $false -and @($pD10f.Left).Count -eq 0 -and (Test-SameRef $pD10f.Specs[0] $WS0) -and $kD10.Count -eq 0) "nombre pair, valeurs centrales 101 208 et 101 212 : reference $($pD10.MedBits) ; $(@($pD10.Concerned).Count) piste concernee, profils rendus tels quels (lente et rapide), mesure : $($kD10.Count) piste ecartee"
# D11 : nombre impair (159 pistes : piste 79.1 absente) : cylindres 0 a 39 (80 pistes) de 100 400 bits, tete 0 des
# cylindres 40 a 79 et tete 1 des cylindres 40 a 78 (79 pistes) de 105 672 bits. Indice Floor(159 / 2) = 79 : 100 400,
# la vraie mediane (l indice [int](159 / 2) = 80, arrondi au pair, donnerait 105 672 et aucune piste adaptee). Famille
# standard : 79 pistes de 105 672 bits, t = (105 672 - 100 400) / (105 312 - 100 000) = 5 272 / 5 312 = 0,99247 :
#   tete 0, cylindres 40 a 69 : W = 50, RF = 55, RG = 110 : 50 x (1 + 0,99247) = 99,62 -> 100 ;
#   tete 0, cylindres 70 a 79 : W = 60, RF = 66, RG = 120 : 60 x (1 + 0,99247 x 54 / 66) = 108,72 -> 109 ;
#   tete 1, cylindres 40 a 69 : W = 60, RF = 60, RG = 105 : 60 x (1 + 0,99247 x 0,75) = 104,66 -> 105 ;
#   tete 1, cylindres 70 a 78 : W = 70, RF = 70, RG = 112 : 70 x (1 + 0,99247 x 0,6) = 111,68 -> 112.
# Profils (84 cylindres, valeur recue apres le dernier cylindre adapte) : « 0=40:40=100:70=109:80=60 » et
# « 0=50:40=105:70=112:79=70 »
$overD11 = @{ '79.1' = $null }; foreach ($c in 0..39) { $overD11["$c.0"] = 100400; $overD11["$c.1"] = 100400 }
$bitsD11 = New-TlBits 80 105672 $overD11
$pD11 = Get-TrackLenPlan $bitsD11 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 140
Chk 'D11' ($bitsD11.Count -eq 159 -and $pD11.MedBits -eq 100400 -and $pD11.On -eq $true -and @($pD11.Mix).Count -eq 79 -and (Get-TlTrk $pD11 '40.0') -ceq '40.0:50>100@0/t0.992' -and (Get-TlTrk $pD11 '79.0') -ceq '79.0:60>109@0/t0.992' -and
           (Get-TlTrk $pD11 '78.1') -ceq '78.1:70>112@1/t0.992' -and -not $pD11.Tracks.ContainsKey('0.0') -and [string]$pD11.Specs[0] -ceq '0=40:40=100:70=109:80=60' -and [string]$pD11.Specs[1] -ceq '0=50:40=105:70=112:79=70') "nombre impair (159 pistes) : reference $($pD11.MedBits) (vraie mediane) ; $(@($pD11.Mix).Count) pistes adaptees ; tete 0 « $($pD11.Specs[0]) », tete 1 « $($pD11.Specs[1]) »"

# =====================================================================================================================
# X : 12.15, loi prolongee au-dela de la famille long track. Attentes ecrites a la main.
# X1 : part (12.15 rc2 : borne t max = max(1 ; 0,112 x mediane / ecart des familles)). Image standard, mediane 100 000
# (100 000 vers 105 000 bits, t max = 11 200 / 5 000 = 2,24) : 105 000 -> 1 ; 105 001 -> 1,0002 ; 110 000 -> 2 ;
# 110 500 -> 2,1 ; 110 501 -> 2,1002 ; 200 000 -> 2,24 ; 99 000 -> 0. Image a longues pistes, mediane 105 000 (105 000
# vers 100 000 bits) : 94 000 -> 11 000 / 5 000 = 2,2, bornee a 1 ; 100 000 -> 1 ; 106 000 -> 0. Echelle nominale
# (5 500 bits), image standard de mediane 101 344 (t max = 0,112 x 101 344 / 5 500 = 2,0638) : 112 894 -> 2,1 bornee a
# 2,0638 ; 113 000 -> 2,0638
$x1 = @((Get-TrackLenShareRel 105000 100000 100000 105000), (Get-TrackLenShareRel 105001 100000 100000 105000), (Get-TrackLenShareRel 110000 100000 100000 105000), (Get-TrackLenShareRel 110500 100000 100000 105000),
        (Get-TrackLenShareRel 110501 100000 100000 105000), (Get-TrackLenShareRel 200000 100000 100000 105000), (Get-TrackLenShareRel 99000 100000 100000 105000))
$x1l = @((Get-TrackLenShareRel 94000 105000 105000 100000), (Get-TrackLenShareRel 100000 105000 105000 100000), (Get-TrackLenShareRel 106000 105000 105000 100000))
$x1n = @((Get-TrackLenShareRel 112894 101344 $script:TrackLenStdBits $script:TrackLenLongBits), (Get-TrackLenShareRel 113000 101344 $script:TrackLenStdBits $script:TrackLenLongBits))
$x1tn = 0.112 * 101344 / 5500
Chk 'X1' ((Near $x1[0] 1) -and (Near $x1[1] 1.0002) -and (Near $x1[2] 2) -and (Near $x1[3] 2.1) -and (Near $x1[4] 2.1002) -and (Near $x1[5] 2.24) -and (Near $x1[6] 0) -and $x1[1] -is [double] -and
          (Near $x1l[0] 1) -and (Near $x1l[1] 1) -and (Near $x1l[2] 0) -and (Near $x1n[0] $x1tn) -and (Near $x1n[1] $x1tn)) "part, image standard : 105 000 -> $($x1[0]) ; 105 001 -> $($x1[1]) ; 110 000 -> $($x1[2]) ; 110 500 -> $($x1[3]) ; 110 501 -> $($x1[4]) ; 200 000 -> $($x1[5]) ; 99 000 -> $($x1[6]) ; image a longues pistes : 94 000 -> $($x1l[0]) (bornee a 1) ; 100 000 -> $($x1l[1]) ; 106 000 -> $($x1l[2]) ; echelle nominale : $($x1n -join ' ; ')"
# X2 : valeur. 100 x 1,2 = 120 (t = 1, 12.14) ; t = 1,0000001 : 120,000002 -> 120 ; t = 1,5 : 100 x 1,3 = 130 ; t = 2,1 :
# 100 x 1,42 = 142 (borne 200) ; t = 3 (12.15 rc2 : la part est bornee par Get-TrackLenShareRel, plus ici) : 100 x 1,6 =
# 160 ; t = 2,1, borne 140 : 140 ; RG = RF, t = 2 : part ramenee a 1,
# 100 ; RG 80 sous RF 100, t = 2 : part ramenee a 1 : 80 (12.14 : 80 ; prolongee vers le bas, elle donnerait 60) ; RG
# negative, t = 2 : RG ramenee a 0, part a 1 : 0 ; W 150 au-dela de la borne 140, t = 2 : 210 ramene a max(140, 150) = 150 ;
# 45 x (1 + 2,1 x 0,1) = 54,45 -> 54 ; W nul : 0 ; RF nul : 100
$x2 = @((Get-TrackLenValue 100 1 100 120 140), (Get-TrackLenValue 100 1.0000001 100 120 200), (Get-TrackLenValue 100 1.5 100 120 200), (Get-TrackLenValue 100 2.1 100 120 200), (Get-TrackLenValue 100 3 100 120 200),
        (Get-TrackLenValue 100 2.1 100 120 140), (Get-TrackLenValue 100 2 100 100 200), (Get-TrackLenValue 100 2 100 80 200), (Get-TrackLenValue 100 2 100 (-20) 200), (Get-TrackLenValue 150 2 100 120 140),
        (Get-TrackLenValue 45 2.1 100 110 200), (Get-TrackLenValue 0 2 100 120 200), (Get-TrackLenValue 100 2 0 120 200))
Chk 'X2' (($x2 -join ',') -ceq '120,120,130,142,160,140,100,80,0,150,54,0,100' -and $x2[3] -is [int]) "valeur au-dela de 1 : $($x2 -join ', ') (120, 120, 130, 142, 160, 140, 100, 80, 0, 150, 54, 0, 100)"
# X3 : propriete. Fonctions de la 12.14 recopiees ici (oracle) : part bornee a [0 ; 1], valeur a part bornee a 1. Grille :
# part 0 a 1 par pas de 0,01 et parts negatives, sept valeurs W, huit couples (RF, RG) dont RG sous RF, RG negative et
# RF nul, deux bornes : valeur identique. Parts : longueurs de piste de -12 000 a +12 000 bits autour de la mediane, par
# pas de 37 bits, images standard et a longues pistes : part identique pour une image a longues pistes, et pour une
# image standard tant que la part de la 12.15 ne depasse pas 1
function Get-Tl1214Share([double]$bits, [double]$ref, [double]$bitsF, [double]$bitsG) {
    if (-not ($bits -gt 0) -or -not ($ref -gt 0) -or -not ($bitsF -gt 0) -or -not ($bitsG -gt 0) -or $bitsF -eq $bitsG) { return 0.0 }
    return [double][math]::Max(0.0, [math]::Min(1.0, ($bits - $ref) / ($bitsG - $bitsF)))
}
function Get-Tl1214Value([int]$w, [double]$t, [double]$rf, [double]$rg, [int]$hard) {
    if (-not ($t -gt 0) -or $w -le 0 -or -not ($rf -gt 0)) { return $w }
    if ($t -gt 1) { $t = 1.0 }
    if ($rg -lt 0) { $rg = 0.0 }
    $v = [math]::Round($w * (1.0 + $t * ($rg / $rf - 1.0)))
    return [int][math]::Max(0.0, [math]::Min($v, [double][math]::Max($hard, $w)))
}
$x3n = 0; $x3Bad = New-Object System.Collections.Generic.List[string]
$x3t = @(@(0..100 | ForEach-Object { $_ / 100.0 }) + @(-0.5, -0.01))
$x3r = @(@(100, 50), @(100, 90), @(100, 100), @(100, 110), @(41, 96), @(45, 90), @(100, -20), @(0, 120))
foreach ($t in $x3t) { foreach ($w in 1, 20, 45, 70, 100, 133, 150) { foreach ($rr in $x3r) { foreach ($hd in 60, 140) {
    $x3n++
    $a = Get-TrackLenValue $w $t $rr[0] $rr[1] $hd; $b = Get-Tl1214Value $w $t $rr[0] $rr[1] $hd
    if ($a -ne $b -and $x3Bad.Count -lt 5) { $x3Bad.Add("W $w t $t RF $($rr[0]) RG $($rr[1]) borne $hd : $a / $b") }
} } } }
$x3s = 0; $x3sBad = New-Object System.Collections.Generic.List[string]
foreach ($d in @(-12000..12000 | Where-Object { $_ % 37 -eq 0 })) {
    foreach ($fg in @(@(101208.0, 100000.0, 105312.0), @(105560.0, 105312.0, 100000.0), @(100000.0, 100000.0, 105500.0))) {
        $bt = $fg[0] + $d; $a = Get-TrackLenShareRel $bt $fg[0] $fg[1] $fg[2]; $b = Get-Tl1214Share $bt $fg[0] $fg[1] $fg[2]
        if ($fg[2] -gt $fg[1] -and $a -gt 1) { if (-not ($b -eq 1)) { $x3sBad.Add("au-dela de 1 : $bt") }; continue }
        $x3s++
        if ($a -ne $b -and $x3sBad.Count -lt 5) { $x3sBad.Add("bits $bt mediane $($fg[0]) : $a / $b") }
    }
}
Chk 'X3' ($x3n -eq 11536 -and $x3Bad.Count -eq 0 -and $x3s -gt 1500 -and $x3sBad.Count -eq 0) "propriete : $x3n valeurs (part de 0 a 1 et negative) identiques a la 12.14 ; $x3s parts identiques (image a longues pistes, image standard jusqu a 1) ; ecarts : $(if ($x3Bad.Count + $x3sBad.Count) { (@($x3Bad) + @($x3sBad)) -join ' | ' } else { 'aucun' })"
# X4 : ecriture rapide, courbes communes F « 0=50 » (100 000 bits) et G « 0=60 » (105 000 bits) : rapport 1,2 ; profil
# ecrit « 0=90 », borne 200 ; mediane 100 000.
#   cylindre 0 : 0.0 de 110 250 bits (2,05) et 0.1 de 110 000 (2,0), ecart 0,05 : moyenne 2,025 : 90 x 1,405 = 126,45 ->
#     126 (12.14 : 1 et 1, 108) ;
#   cylindre 1 : 1.0 de 105 000 (1) et 1.1 de 110 500 (2,1), ecart 1,1 : parts bornees a 1 : 108, comme en 12.14 ;
#   cylindre 2 : 2.0 de 104 500 (0,9) et 2.1 de 110 500 (2,1) : parts bornees a 1, 0,9 et 1, moyenne 0,95 : 90 x 1,19 =
#     107,1 -> 107, comme en 12.14 ;
#   cylindre 3 : 3.0 de 102 500 (0,5) et 3.1 de 110 500 (2,1) : 0,5 et 1 : laisse, comme en 12.14 ;
#   cylindre 4 : 4.0 de 106 000 (1,2) et 4.1 de 106 250 (1,25) : moyenne 1,225 : 90 x 1,245 = 112,05 -> 112 (12.14 : 108)
$cFx = @((New-TlCurve 'ALPHA' '' $null '0=50' 100000)); $cGx = @((New-TlCurve 'ALPHA' '' $null '0=60' 105000 $LT))
$bitsX4 = New-TlBits 80 100000 @{ '0.0' = 110250; '0.1' = 110000; '1.0' = 105000; '1.1' = 110500; '2.0' = 104500; '2.1' = 110500; '3.0' = 102500; '3.1' = 110500; '4.0' = 106000; '4.1' = 106250 }
$pX4 = Get-TrackLenPlan $bitsX4 'std' $false @{ 0 = '0=90'; 1 = $null } $map @(0, 1) $null $cFx $cGx 200 $true
Chk 'X4' ($pX4.On -eq $true -and (Get-TlDigest $pX4) -ceq '0.0:90>126@0/t2.025 0.1:90>126@0/t2.025 1.0:90>108@0/t1 1.1:90>108@0/t1 2.0:90>107@0/t0.95 2.1:90>107@0/t0.95 4.0:90>112@0/t1.225 4.1:90>112@0/t1.225' -and
          (@($pX4.Left) -join ',') -ceq '3.0,3.1' -and [string]$pX4.Specs[0] -ceq '0=126:1=108:2=107:3=90:4=112:5=90' -and $pX4.Tracks['0.0'].Ext -eq $true -and $pX4.Tracks['1.1'].Ext -eq $false -and $pX4.Tracks['4.1'].Ext -eq $true) "ecriture rapide au-dela de 1 : $(Get-TlDigest $pX4) ; laissees $(@($pX4.Left) -join ', ') ; profil « $($pX4.Specs[0]) »"
# X5 : asymetrie attendue, part au-dela de 1. Plan construit ici (tete physique 1) ; D = 100 - 20 = 80 ; courbes propres :
# F « 0=50 », G « 0=60:6=40:7=60 » (rapport 1,2, sauf 0,8 au cylindre 6).
#   5.1 (t 2, ecrite 150) : besoin 80 x (1 + 2 x 0,2) = 112 : 38 ; 6.1 (t 2, rapport 0,8) : part ramenee a 1 : 80 x 0,8 = 64 :
#   86 (prolongee vers le bas : 48 et 102) ; 7.1 (t 0,5) : 80 x 1,1 = 88 : 62 ; 8.1 (t 2,1) : 80 x 1,42 = 113,6 : 36,4
$plX5 = @{ On = $true; Mix = [string[]]@('5.1', '6.1', '7.1', '8.1'); Tracks = @{ '5.1' = @{ T = 2.0; Cyl = 5; Phys = 1; Old = 100; New = 150 }; '6.1' = @{ T = 2.0; Cyl = 6; Phys = 1; Old = 100; New = 150 }
          '7.1' = @{ T = 0.5; Cyl = 7; Phys = 1; Old = 100; New = 150 }; '8.1' = @{ T = 2.1; Cyl = 8; Phys = 1; Old = 100; New = 150 } } }
$xtX5 = @{ 1 = @{ Values = (New-TlFill 100); Excess = (New-TlFill 20) } }
$axX5 = Get-TrackLenAsymExcess $plX5 $xtX5 @((New-TlCurve 'ALPHA' '' 0 '0=50' 100000), (New-TlCurve 'ALPHA' '' 1 '0=50' 100000)) @((New-TlCurve 'ALPHA' '' 0 '0=60' 105000 $LT), (New-TlCurve 'ALPHA' '' 1 '0=60:6=40:7=60' 105000 $LT))
Chk 'X5' ($axX5.Count -eq 4 -and (Near $axX5['5.1'] 38) -and (Near $axX5['6.1'] 86) -and (Near $axX5['7.1'] 62) -and (Near $axX5['8.1'] 36.4)) "asymetrie attendue au-dela de 1 : 5.1 $($axX5['5.1']), 6.1 $($axX5['6.1']), 7.1 $($axX5['7.1']), 8.1 $($axX5['8.1']) (38 ; 86 ; 62 ; 36,4)"
# X6 : image standard de D2 (mediane 100 264 bits, piste 0.1 de 111 408 bits, t = 2,098), ecriture lente, borne 300 :
#   a) 50 x (1 + 2,098 x (90 / 45 - 1)) = 154,89 -> 155 ; Ext ;
#   b) piste 0.1 de 113 544 bits (t = 2,5) : part au plafond (12.15 rc2) 0,112 x 100 264 / 5 312 = 2,114 :
#      50 x 3,114 = 155,7 -> 156 ;
#   c) courbe long track de la tete 1 sous la courbe standard au cylindre 0 (« 0=30:40=105:70=112 ») : part ramenee a 1 :
#      50 x 30 / 45 = 33,3 -> 33, comme en 12.14, sans Ext ; ligne de journal de la 12.14 ;
#   d) mesure sur l image : piste 0.1 de 113 544 bits ecartee, comme en 12.14 (part >= 0,25)
$pX6a = Get-TrackLenPlan $bitsD2 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 300 $true
$bitsX6 = New-TlBits 80 100264 @{ '0.1' = 113544 }
$ipfX6 = Join-Path $imgDir 'standard-tres-longue-piste.ipf'; New-TlIpf $ipfX6 80 $bitsX6
$pX6b = Get-TrackLenPlan $bitsX6 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qL 300 $true
$qLx = @($qL[0], (New-TlCurve 'ALPHA' '' 1 '0=30:40=105:70=112' 105312 $LT))
$pX6c = Get-TrackLenPlan $bitsD2 'std' $true @{ 0 = $WS0; 1 = $WS1 } $map @(0, 1) $null $qS $qLx 300 $true
$jX6c = Get-TrackLenLogText $pX6c $true 'ALPHA' ''
$jX6cw = "Précompensation adaptée à la longueur de 1 piste(s) : 0.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 1 : cylindre 0, 50 → 33 ns."
$x6 = [ordered]@{}
$x6['a) loi prolongee, sans la borne'] = ((Get-TlDigest $pX6a) -ceq '0.1:50>155@1/t2.098' -and [string]$pX6a.Specs[1] -ceq '0=155:1=50:40=60:70=70' -and (Test-SameRef $pX6a.Specs[0] $WS0) -and $pX6a.Tracks['0.1'].Ext -eq $true)
$x6['b) au-dela du plafond : valeur du plafond'] = ((Get-TlDigest $pX6b) -ceq '0.1:50>156@1/t2.114' -and (Near $pX6b.Tracks['0.1'].T (0.112 * 100264 / 5312)) -and [string]$pX6b.Specs[1] -ceq '0=156:1=50:40=60:70=70')
$x6['c) courbe long track sous la standard'] = ((Get-TlDigest $pX6c) -ceq '0.1:50>33@1/t2.098' -and $pX6c.Tracks['0.1'].Ext -eq $false -and $jX6c -ceq $jX6cw)
$x6['d) mesure sur l image'] = ((Get-TlKeys (Get-TrackLenMeasureSkip $ipfX6 'std' $qS $qL)) -ceq '0.1')
$x6Bad = @($x6.Keys | Where-Object { -not $x6[$_] })
Chk 'X6' ($x6Bad.Count -eq 0) "piste longue au cylindre 0 : $(Get-TlDigest $pX6a) ; au-dela du plafond : $(Get-TlDigest $pX6b) ; courbe long track sous la standard : $(Get-TlDigest $pX6c) ; ecarts : $(if ($x6Bad.Count) { $x6Bad -join ', ' } else { 'aucun' })"
# X7 : Get-TrackLenWrite sur un IPF fabrique (courbes du magasin, echelle de 5 000 bits, mediane 100 000, t max 2,24) :
# 0.1 de 110 500 bits (t = 2,1) et 5.1 de 112 000 bits (t = 2,4 bornee a 2,24) ; 12.15 rc2 (C1) : ecriture ordinaire
# (lecteur qui ecrit pour lui-meme) : loi prolongee au gain 1,74, bornee a max(V1, 100) : tete 1 : V1 = 90 x 1,1 = 99 ;
# 0.1 : 99 + 1,74 x 1,1 x 9 = 116,2 ; 5.1 : 99 + 1,74 x 1,24 x 9 = 118,4 ; bornees a 100 (rc1 : 99) ; Ext et Cap ; tete 0
# rendue telle quelle ; ligne de la loi prolongee et ligne « limitee(s) », sans asymetrie attendue. Reglage decoche :
# $null, rien n est calcule. Cloture de l etape 5 : V1 = 99 depasse TrackLenExtSelfBaseMaxNs (50) : loi non prolongee
# pour soi : 99 aux cylindres 0 et 5 (valeur de la rc1), sans Ext ni Cap, ligne de la 12.14 (comportement voulu change :
# un lecteur dont la courbe long track demande deja beaucoup n a pas ete essaye pour lui-meme)
$ipfX7 = Join-Path $imgDir 'standard-pistes-tres-longues.ipf'; New-TlIpf $ipfX7 80 (New-TlBits 80 100000 @{ '0.1' = 110500; '5.1' = 112000 })
Reset-TlStore
$wX7 = Get-TrackLenWrite $ipfX7 '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
$script:Settings['trackLenFix'] = $false
$wX7o = Get-TrackLenWrite $ipfX7 '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
$script:Settings['trackLenFix'] = $true
$jX7w = "Précompensation adaptée à la longueur de 2 piste(s) : 0.1, 5.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 1 : cylindre 0, 90 → 99 ns."
Chk 'X7' ($wX7 -and [string]$wX7.P1 -ceq '0=99:1=90:5=99:6=90:40=70:70=50' -and (Test-SameRef $wX7.P0 $F0) -and (@($wX7.Mix) -join ',') -ceq '0.1,5.1' -and (Near $wX7.Plan.Tracks['5.1'].T 2.24) -and (Near $wX7.Plan.Tracks['0.1'].T 2.1) -and
          $wX7.Plan.Tracks['0.1'].Ext -eq $false -and $wX7.Plan.Tracks['5.1'].Ext -eq $false -and $wX7.Plan.Tracks['0.1'].Cap -eq $false -and $wX7.Plan.Tracks['5.1'].Cap -eq $false -and [string]$wX7.Line -ceq $jX7w -and $null -eq $wX7.Asym -and $null -eq $wX7o) "Get-TrackLenWrite : tete 1 « $(if ($wX7) { $wX7.P1 } else { '-' }) », pistes $(if ($wX7) { @($wX7.Mix) -join ', ' } else { '-' }) ; reglage decoche : $(if ($null -eq $wX7o) { 'rien' } else { 'calcule' })"
# X8 : ligne de journal de X6 a) : variante qui nomme la piste prolongee, en francais et en anglais
$jX8 = Get-TrackLenLogText $pX6a $true 'ALPHA' ''
$jX8w = "Précompensation adaptée à la longueur de 1 piste(s) : 0.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us, ou au-delà pour 1 piste(s) qui dépassent la longueur des autres pistes de plus que l'écart de longueur entre les deux familles (0.1) : progression plus forte, mesurée sur le matériel pour ce type d'écriture, jusqu'à la plus grande longueur essayée ; tête 1 : cylindre 0, 50 → 155 ns."
$script:Lang = 'en'
$jX8e = Get-TrackLenLogText $pX6a $true 'ALPHA' ''
$script:Lang = 'fr'
$jX8ew = ('Precompensation adapted to the length of 1 track(s): 0.1. These tracks do not have the length of the other tracks of the image ({0}) and receive the precompensation of their length, between that of the {0} family and that of the {1} family, or beyond it for 1 track(s) exceeding the length of the other tracks by more than the length gap between both families (0.1): steeper progression, measured on the hardware for this kind of write, up to the greatest length tried; head 1: cylinder 0, 50 → 155 ns.' -f $eS, $eL)
Chk 'X8' ($jX8 -ceq $jX8w -and $jX8e -ceq $jX8ew -and -not $jX8e.Contains('é')) "ligne de journal, loi prolongee : « $jX8 » ; anglais : « $jX8e »"
# X9 (correction 1 du lot 3) : la part se mesure depuis la reference des pistes de l image, a l echelle de l ecart entre
# les longueurs des familles des courbes utilisees (champ Bits) ; ce n est pas la longueur absolue de la famille long track.
#   a) ecriture lente, courbes de 101 000 et 105 500 bits (ecart 4 500), mediane 100 400, piste 0.1 de 105 300 bits, plus
#      courte que la famille long track de ses courbes : t = 4 900 / 4 500 = 1,0889 > 1 : 50 x (1 + 1,0889 x 0,2) = 60,89
#      -> 61 (12.14 : 60) ; Ext ; ligne de journal de la loi prolongee ;
#   b) meme piste, borne 60 : 60, la valeur de la 12.14 : sans Ext, ligne de journal de la 12.14 ;
#   c) ecriture rapide, courbes « 0=50 » (100 000 bits) et « 0=90 » (105 000 bits), profil « 0=90 », borne 200, mediane
#      100 000 : cylindre 0 aux parts 0,95 (104 750) et 1,04 (105 200), ecart 0,09 : une seule au-dela de 1 : parts bornees
#      a 1 comme en 12.14, moyenne 0,975 : 90 x (1 + 0,975 x 0,8) = 160,2 -> 160 (moyenne non bornee 0,995 : 162) ; sans
#      Ext ; cylindre 1 aux parts 1,04 et 1,1 (105 500) : moyenne 1,07 : 90 x 1,856 = 167,04 -> 167, Ext
$cF9 = @((New-TlCurve 'ALPHA' '' 0 '0=50' 101000), (New-TlCurve 'ALPHA' '' 1 '0=50' 101000))
$cG9 = @((New-TlCurve 'ALPHA' '' 0 '0=60' 105500 $LT), (New-TlCurve 'ALPHA' '' 1 '0=60' 105500 $LT))
$bitsX9 = New-TlBits 80 100400 @{ '0.1' = 105300 }
$pX9a = Get-TrackLenPlan $bitsX9 'std' $true @{ 0 = '0=50'; 1 = '0=50' } $map @(0, 1) $null $cF9 $cG9 300 $true
$pX9b = Get-TrackLenPlan $bitsX9 'std' $true @{ 0 = '0=50'; 1 = '0=50' } $map @(0, 1) $null $cF9 $cG9 60 $true
$jX9a = Get-TrackLenLogText $pX9a $true 'ALPHA' ''; $jX9b = Get-TrackLenLogText $pX9b $true 'ALPHA' ''
$jX9aw = "Précompensation adaptée à la longueur de 1 piste(s) : 0.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us, ou au-delà pour 1 piste(s) qui dépassent la longueur des autres pistes de plus que l'écart de longueur entre les deux familles (0.1) : progression plus forte, mesurée sur le matériel pour ce type d'écriture, jusqu'à la plus grande longueur essayée ; tête 1 : cylindre 0, 50 → 61 ns."
$jX9bw = "Précompensation adaptée à la longueur de 1 piste(s) : 0.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 1 : cylindre 0, 50 → 60 ns."
$cFx9 = @((New-TlCurve 'ALPHA' '' $null '0=50' 100000)); $cGx9 = @((New-TlCurve 'ALPHA' '' $null '0=90' 105000 $LT))
$pX9c = Get-TrackLenPlan (New-TlBits 80 100000 @{ '0.0' = 104750; '0.1' = 105200; '1.0' = 105200; '1.1' = 105500 }) 'std' $false @{ 0 = '0=90'; 1 = $null } $map @(0, 1) $null $cFx9 $cGx9 200 $true
$x9 = [ordered]@{}
$x9['a) part relative au-dela de 1, piste plus courte que la famille long track'] = ((Get-TlDigest $pX9a) -ceq '0.1:50>61@1/t1.089' -and $pX9a.Tracks['0.1'].Ext -eq $true -and $jX9a -ceq $jX9aw)
$x9['b) borne : valeur de la 12.14, sans Ext'] = ((Get-TlDigest $pX9b) -ceq '0.1:50>60@1/t1.089' -and $pX9b.Tracks['0.1'].Ext -eq $false -and $jX9b -ceq $jX9bw)
$x9['c) ecriture rapide, une seule part au-dela de 1'] = ((Get-TlDigest $pX9c) -ceq '0.0:90>160@0/t0.975 0.1:90>160@0/t0.975 1.0:90>167@0/t1.07 1.1:90>167@0/t1.07' -and $pX9c.Tracks['0.1'].Ext -eq $false -and $pX9c.Tracks['1.0'].Ext -eq $true -and @($pX9c.Left).Count -eq 0)
$x9Bad = @($x9.Keys | Where-Object { -not $x9[$_] })
Chk 'X9' ($x9Bad.Count -eq 0) "part relative : $(Get-TlDigest $pX9a) ; borne : $(Get-TlDigest $pX9b) ; ecriture rapide : $(Get-TlDigest $pX9c) ; ecarts : $(if ($x9Bad.Count) { $x9Bad -join ', ' } else { 'aucun' })"
# X10 (lot 3b, repris par la rc2) : regime de la loi prolongee. IPF de X7 (0.1 de 110 500 bits, 5.1 de 112 000 bits ;
# mediane 100 000 ; echelle 5 000 bits : t = 2,1 et 2,4 ramenee a 2,24). Attentes a la main (12.15 rc2) :
#   a) lecteur cible BETA avec le facteur ($xp de W5), borne 140 : courbes croisees de la tete 1 X1 « 0=100 » et Y1
#      « 0=110 » (rapport 1,1, V1 = 110) : gain 3,5 : 0.1 : 110 + 3,5 x 1,1 x 10 = 148,5 ; 5.1 : 110 + 3,5 x 1,24 x 10 =
#      153,4 ; rapport 3,3 x 110 = 363 sans effet ; ramenees a la borne 140 aux cylindres 0 et 5 (rc1 : 121) ; Ext, sans
#      Cap (la borne de precompensation n est pas la plus forte valeur essayee) ; ligne de la loi prolongee ; asymetrie
#      attendue : D = 100 - 25 = 75, courbes propres F1 « 0=90 » et G1 « 0=99 » (rapport 1,1), besoin du lecteur qui
#      ecrit au gain 1,74 : 0.1 : 75 x (1 + (1 + 1,74 x 1,1) x 0,1) = 96,855 ; exces' = 140 - 96,855 = 43,145 ; 5.1 :
#      75 x (1 + (1 + 1,74 x 1,24) x 0,1) = 98,682 ; exces' = 140 - 98,682 = 41,318 ;
#   b) lecteur cible BETA sans le facteur ($xp absent : courbe croisee telle quelle, pas de courbe propre) : meme loi
#      (gain du lecteur cible) : memes valeurs, aucune asymetrie attendue ;
#   c) lecteur cible egal au lecteur qui ecrit : Get-TargetDrive rend '' (aucun lecteur cible) ; Get-TrackLenWrite sans
#      lecteur cible meme avec un $xp : valeurs, ligne et asymetrie de X7 (lecteur pour lui-meme) ;
#   d) ecriture rapide, IPF aux deux pistes du cylindre 0 de 110 500 bits (t = 2,1 et 2,1), borne 200 : pour soi, courbes
#      communes FC « 0=95 » et GC « 0=114 » : V1 = 114 depasse deja 100 ns : 114 (rc1), sans Ext ; pour le lecteur cible
#      avec le facteur, courbes croisees communes « 0=110 » et « 0=132 » : 132 + 3,5 x 1,1 x 22 = 216,7, cloture de
#      l etape 5 : au plus max(132, TrackLenExtTargetMaxNs = 195) : 195 (rc2 avant la cloture : borne 200), Ext ;
#      asymetrie attendue (tete physique 0, D = 110 - 40 = 70, courbes propres communes FC et GC, gain 1,74) :
#      195 - 70 x (1 + 2,914 x 0,2) = 84,204 ;
#   e) reglage decoche : $null pour le lecteur cible aussi ;
#   f) part exactement 1 (IPF de W1, pistes 0.0 et 0.1 de 105 000 bits) : ecriture pour le lecteur cible avec le facteur
#      (W5) : part 1, sans Ext, ligne de la 12.14 ; memes valeurs que sans le facteur ;
#   g) plan sans $beyond, ecriture rapide de X4 : parts bornees a 1 avant la regle des deux pistes, comme en 12.14 :
#      cylindres 0, 1 et 4 a 90 x 1,2 = 108, cylindre 2 a la moyenne 0,95 (107), cylindre 3 laisse ;
#   h) champ Mix (memoire de l ecriture pour un lecteur cible, New-TargetWriteMemory) : memes pistes dans tous les cas.
Reset-TlStore
$jX10a = "Précompensation adaptée à la longueur de 2 piste(s) : 0.1, 5.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us, ou au-delà pour 2 piste(s) qui dépassent la longueur des autres pistes de plus que l'écart de longueur entre les deux familles (0.1, 5.1) : progression plus forte, mesurée sur le matériel pour ce type d'écriture, jusqu'à la plus grande longueur essayée ; tête 1 : cylindre 0, 100 → 140 ns."
$jX10b = $jX10a
$twN = @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std'; Curves = @($twT.Curves); Own = @(); Xfer = $false }
# Profil croise de la tete 1 ecrit en clair : $X1 (insensible a la casse) est ecrase par le tableau $x1 du cas X1
$X1c = '0=100:40=80:70=60'
$wX10a = Get-TrackLenWrite $ipfX7 '(auto)' $true '' @(0, 1) $X0 $X1c $twT 'BETA' $wfW $xpT $null
$wX10b = Get-TrackLenWrite $ipfX7 '(auto)' $true '' @(0, 1) $X0 $X1c $twN 'BETA' $wfW $null $null
$wX10c = Get-TrackLenWrite $ipfX7 '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $xpT $null
$script:TargetDrives['ALPHA'] = 'ALPHA'; $tdSame = Get-TargetDrive 'ALPHA'; $script:TargetDrives = @{}
$ipfX10 = Join-Path $imgDir 'standard-cylindre0-tres-long.ipf'; New-TlIpf $ipfX10 80 (New-TlBits 80 100000 @{ '0.0' = 110500; '0.1' = 110500 })
Set-DriveCurve 'ALPHA>BETA' 'std' (New-TlCurve 'ALPHA' 'BETA' $null '0=110:40=90:70=70' 100000); Set-DriveCurve 'ALPHA>BETA' 'long' (New-TlCurve 'ALPHA' 'BETA' $null '0=132:40=99:70=84' 105000 $LT)
$twF = @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std'; Curves = @((Get-DriveCurve 'ALPHA>BETA' 'std')); Own = @((Get-DriveCurve 'ALPHA' 'std')); Xfer = $true }
$xpF = @{ P0 = '0=110:40=90:70=70'; P1 = $null; T = @{ 0 = @{ Spec = '0=110:40=90:70=70'; Values = (Get-TlValues '0=110:40=90:70=70'); Excess = (New-TlFill 40) } } }
$wf200 = @{ Apply = $false; Hard = 200 }
$wX10dO = Get-TrackLenWrite $ipfX10 '(auto)' $false '' @(0, 1) $FC $null $twO '' $wf200 $null $null
$wX10dT = Get-TrackLenWrite $ipfX10 '(auto)' $false '' @(0, 1) '0=110:40=90:70=70' $null $twF 'BETA' $wf200 $xpF $null
$script:Settings['trackLenFix'] = $false
$wX10e = Get-TrackLenWrite $ipfX7 '(auto)' $true '' @(0, 1) $X0 $X1c $twT 'BETA' $wfW $xpT $null
$script:Settings['trackLenFix'] = $true
Reset-TlStore
$wX10f = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $X0 $X1c $twT 'BETA' $wfW $xpT $null
$wX10fN = Get-TrackLenWrite $ipfS '(auto)' $true '' @(0, 1) $X0 $X1c $twN 'BETA' $wfW $null $null
$pX10g = Get-TrackLenPlan $bitsX4 'std' $false @{ 0 = '0=90'; 1 = $null } $map @(0, 1) $null $cFx $cGx 200
$x10 = [ordered]@{}
$x10['a) lecteur cible avec le facteur : loi prolongee, Ext, ligne, asymetrie attendue'] = ($wX10a -and [string]$wX10a.P1 -ceq '0=140:1=100:5=140:6=100:40=80:70=60' -and (Test-SameRef $wX10a.P0 $X0) -and (Near $wX10a.Plan.Tracks['5.1'].T 2.24) -and
    $wX10a.Plan.Tracks['0.1'].Ext -eq $true -and $wX10a.Plan.Tracks['5.1'].Ext -eq $true -and $wX10a.Plan.Tracks['0.1'].Cap -eq $false -and [string]$wX10a.Line -ceq $jX10a -and $wX10a.Asym -and $wX10a.Asym.Count -eq 2 -and
    [math]::Abs([double]$wX10a.Asym['0.1'] - 43.145) -lt 1e-6 -and [math]::Abs([double]$wX10a.Asym['5.1'] - 41.318) -lt 1e-6)
$x10['b) lecteur cible sans le facteur : meme loi, sans asymetrie attendue'] = ($wX10b -and [string]$wX10b.P1 -ceq '0=140:1=100:5=140:6=100:40=80:70=60' -and (Test-SameRef $wX10b.P0 $X0) -and (Near $wX10b.Plan.Tracks['0.1'].T 2.1) -and
    $wX10b.Plan.Tracks['0.1'].Ext -eq $true -and [string]$wX10b.Line -ceq $jX10b -and $null -eq $wX10b.Asym)
$x10['c) lecteur cible egal au lecteur qui ecrit'] = ($tdSame -ceq '' -and $wX10c -and [string]$wX10c.P1 -ceq [string]$wX7.P1 -and (Test-SameRef $wX10c.P0 $F0) -and [string]$wX10c.Line -ceq $jX7w -and $null -eq $wX10c.Asym -and $wX10c.Plan.Tracks['0.1'].Ext -eq $false)
$x10['d) ecriture rapide : pour soi V1 au-dela de 100 ns (rc1), pour le lecteur cible prolongee'] = ($wX10dO -and [string]$wX10dO.P0 -ceq '0=114:1=95:40=75:70=55' -and (Near $wX10dO.Plan.Tracks['0.0'].T 2.1) -and $wX10dO.Plan.Tracks['0.0'].Ext -eq $false -and $null -eq $wX10dO.Asym -and
    $wX10dT -and [string]$wX10dT.P0 -ceq '0=195:1=110:40=90:70=70' -and (Near $wX10dT.Plan.Tracks['0.1'].T 2.1) -and $wX10dT.Plan.Tracks['0.0'].Ext -eq $true -and $wX10dT.Plan.Tracks['0.0'].Cap -eq $true -and $wX10dT.Asym -and
    [math]::Abs([double]$wX10dT.Asym['0.0'] - 84.204) -lt 1e-6 -and [math]::Abs([double]$wX10dT.Asym['0.1'] - 84.204) -lt 1e-6)
$x10['e) reglage decoche'] = ($null -eq $wX10e)
$x10['f) part exactement 1 : sans Ext, ligne et valeurs identiques avec ou sans le facteur'] = ($wX10f -and $wX10fN -and [string]$wX10f.P0 -ceq [string]$wX10fN.P0 -and [string]$wX10f.P1 -ceq [string]$wX10fN.P1 -and [string]$wX10f.P0 -ceq '0=132:1=110:10=116:11=110:40=90:70=70' -and
    (Near $wX10f.Plan.Tracks['0.0'].T 1) -and $wX10f.Plan.Tracks['0.0'].Ext -eq $false -and [string]$wX10f.Line -ceq [string]$wX10fN.Line -and -not ([string]$wX10f.Line).Contains('au-delà'))
$x10['g) plan sans $beyond, ecriture rapide de X4'] = ((Get-TlDigest $pX10g) -ceq '0.0:90>108@0/t1 0.1:90>108@0/t1 1.0:90>108@0/t1 1.1:90>108@0/t1 2.0:90>107@0/t0.95 2.1:90>107@0/t0.95 4.0:90>108@0/t1 4.1:90>108@0/t1' -and
    (@($pX10g.Left) -join ',') -ceq '3.0,3.1' -and [string]$pX10g.Specs[0] -ceq '0=108:2=107:3=90:4=108:5=90' -and @(@($pX10g.Mix) | Where-Object { $pX10g.Tracks[$_].Ext }).Count -eq 0)
$x10['h) champ Mix identique'] = ((@($wX10a.Mix) -join ',') -ceq '0.1,5.1' -and (@($wX10b.Mix) -join ',') -ceq '0.1,5.1' -and (@($wX10c.Mix) -join ',') -ceq '0.1,5.1' -and (@($wX10dO.Mix) -join ',') -ceq '0.0,0.1' -and (@($wX10dT.Mix) -join ',') -ceq '0.0,0.1')
$x10Bad = @($x10.Keys | Where-Object { -not $x10[$_] })
Chk 'X10' ($x10Bad.Count -eq 0) "lecteur cible avec le facteur : tete 1 « $(if ($wX10a) { $wX10a.P1 } else { '-' }) » ; sans le facteur : « $(if ($wX10b) { $wX10b.P1 } else { '-' }) » ; pour soi : « $(if ($wX10c) { $wX10c.P1 } else { '-' }) » ; rapide pour soi « $(if ($wX10dO) { $wX10dO.P0 } else { '-' }) », pour le lecteur cible « $(if ($wX10dT) { $wX10dT.P0 } else { '-' }) » ; ecarts : $(if ($x10Bad.Count) { $x10Bad -join ', ' } else { 'aucun' })"
# =====================================================================================================================
# Y : 12.15 rc2 (lot C, C2 puis C1 ; C5.5). Attentes ecrites a la main.
# Y1 : valeur (W, t, RF, RG, borne, Kx, rMax, selfMax) :
#   100, 2, 100, 120, 400, Kx 3,5 : 100 x (1 + 4,5 x 0,2) = 190 ; meme, rMax 1,5 : au plus 1,5 x 120 = 180 ;
#   100, 2, 100, 120, 400, Kx 1,74, selfMax 100 : V1 = 120 depasse 100 : 120 (valeur de la rc1 pour soi) ;
#   50, 2, 100, 120, 400, Kx 1,74, selfMax 100 : V1 = 60 ; 50 x (1 + 2,74 x 0,2) = 77,4 -> 77 (sous 100) ;
#   50, 3, 100, 160, 400, Kx 1,74, selfMax 100 : 50 x (1 + 4,48 x 0,6) = 184,4, au plus max(80, 100) : 100 ;
#   RG 80 sous RF 100, t 2, Kx 3,5, rMax 3,3 : part 1 : 80 ; Kx 0 : part 1 : 120 ; borne 150 : 190 -> 150 ;
#   part 0,5 (Kx 3,5, rMax 3,3, selfMax 100) : 110, calcul de la 12.14 ; part 1 exactement : 120
$y1 = @((Get-TrackLenValue 100 2 100 120 400 3.5 0 0), (Get-TrackLenValue 100 2 100 120 400 3.5 1.5 0), (Get-TrackLenValue 100 2 100 120 400 1.74 0 100), (Get-TrackLenValue 50 2 100 120 400 1.74 0 100),
        (Get-TrackLenValue 50 3 100 160 400 1.74 0 100), (Get-TrackLenValue 100 2 100 80 400 3.5 3.3 0), (Get-TrackLenValue 100 2 100 120 400 0 0 0), (Get-TrackLenValue 100 2 100 120 150 3.5 0 0),
        (Get-TrackLenValue 100 0.5 100 120 400 3.5 3.3 100), (Get-TrackLenValue 100 1 100 120 400 3.5 3.3 0))
Chk 'Y1' (($y1 -join ',') -ceq '190,180,120,77,100,80,120,150,110,120' -and $y1[0] -is [int]) "valeur, loi de la rc2 : $($y1 -join ', ') (190, 180, 120, 77, 100, 80, 120, 150, 110, 120)"
# Y2 : propriete. Fonction de la 12.15 rc1 recopiee ici (oracle, part bornee a 2,1 dans la fonction) ; grille : parts de
# 0 a 2,1 par pas de 0,03 et parts negatives, sept valeurs W, huit couples (RF, RG), deux bornes : Kx 1 sans borne, et
# Kx 1 avec rMax 10 (sans effet : V / V1 au plus 2,1) : valeur identique a la rc1
function Get-TlRc1Value([int]$w, [double]$t, [double]$rf, [double]$rg, [int]$hard) {
    if (-not ($t -gt 0) -or $w -le 0 -or -not ($rf -gt 0)) { return $w }
    if ($t -gt 2.1) { $t = 2.1 }
    if ($rg -lt 0) { $rg = 0.0 }
    if ($t -gt 1 -and -not ($rg -gt $rf)) { $t = 1.0 }
    $v = [math]::Round($w * (1.0 + $t * ($rg / $rf - 1.0)))
    return [int][math]::Max(0.0, [math]::Min($v, [double][math]::Max($hard, $w)))
}
$y2n = 0; $y2Bad = New-Object System.Collections.Generic.List[string]
$y2t = @(@(0..70 | ForEach-Object { $_ * 0.03 }) + @(2.1, -0.5, -0.01))
foreach ($t in $y2t) { foreach ($w in 1, 20, 45, 70, 100, 133, 150) { foreach ($rr in $x3r) { foreach ($hd in 60, 140) {
    $y2n++
    $o = Get-TlRc1Value $w $t $rr[0] $rr[1] $hd; $a = Get-TrackLenValue $w $t $rr[0] $rr[1] $hd 1.0 0 0; $b = Get-TrackLenValue $w $t $rr[0] $rr[1] $hd 1.0 10 0
    if (($a -ne $o -or $b -ne $o) -and $y2Bad.Count -lt 5) { $y2Bad.Add("W $w t $t RF $($rr[0]) RG $($rr[1]) borne $hd : $a / $b / rc1 $o") }
} } } }
Chk 'Y2' ($y2n -eq 8288 -and $y2Bad.Count -eq 0) "propriete : $y2n valeurs au gain 1 (sans borne, puis rapport 10) identiques a la rc1 ; ecarts : $(if ($y2Bad.Count) { $y2Bad -join ' | ' } else { 'aucun' })"
# Y3 : propriete de la borne absolue (lecteur qui ecrit pour lui-meme : Kx 1,74, selfMax 100) : parts de 1,01 a 2,24 par
# pas de 0,01, W de 10 a 150 par pas de 7, rapports RG / RF de 1,05 a 3 (RF 100), bornes 140 et 400 : valeur au moins
# celle de la rc1 pour soi (part bornee a 1 : oracle Get-Tl1214Value), au plus max(rc1, 100) ; rc1 au-dela de 100 :
# valeur de la rc1, a l identique
$y3n = 0; $y3Bad = New-Object System.Collections.Generic.List[string]
foreach ($t in @(101..224 | ForEach-Object { $_ / 100.0 })) { foreach ($w in @(0..20 | ForEach-Object { 10 + 7 * $_ })) { foreach ($rg in 105, 120, 150, 200, 300) { foreach ($hd in 140, 400) {
    $y3n++
    $o = Get-Tl1214Value $w $t 100 $rg $hd; $a = Get-TrackLenValue $w $t 100 $rg $hd 1.74 0 100
    $ok = ($a -ge $o -and $a -le [math]::Max($o, 100))
    if ($o -gt 100 -and $a -ne $o) { $ok = $false }
    if (-not $ok -and $y3Bad.Count -lt 5) { $y3Bad.Add("W $w t $t RG $rg borne $hd : $a / rc1 $o") }
} } } }
Chk 'Y3' ($y3n -eq 26040 -and $y3Bad.Count -eq 0) "borne absolue du lecteur pour lui-meme : $y3n valeurs entre la rc1 et max(rc1, 100), rc1 gardee au-dela de 100 ; ecarts : $(if ($y3Bad.Count) { $y3Bad -join ' | ' } else { 'aucun' })"
# Y4 : part bornee par la longueur relative. Mediane 100 264 : piste de 120 000 bits (19,7 % plus longue) : part x ecart
# des familles = 0,112 x 100 264 = 11 229,568 bits dans les echelles de 5 000, 5 312 et 5 500 bits (meme longueur
# bornee) ; piste de 110 264 bits (10 000 bits plus longue, sous la borne) : 10 000 / ecart, dans les trois echelles ;
# mediane 40 000, echelle 5 000 : 0,112 x 40 000 = 4 480 < 5 000 : t max = 1 : piste de 46 000 bits -> 1 ; image a
# longues pistes : toujours bornee a 1
$y4ok = $true; $y4s = @()
foreach ($gap in 5000, 5312, 5500) {
    $ta = Get-TrackLenShareRel 120000 100264 100000 (100000 + $gap); $tb = Get-TrackLenShareRel 110264 100264 100000 (100000 + $gap)
    if (-not ([math]::Abs($ta * $gap - 0.112 * 100264) -lt 1e-6) -or -not (Near $tb (10000.0 / $gap))) { $y4ok = $false }
    $y4s += ('{0} : {1} / {2}' -f $gap, $ta.ToString('0.####', $inv), $tb.ToString('0.####', $inv))
}
$y4c = Get-TrackLenShareRel 46000 40000 100000 105000; $y4l = Get-TrackLenShareRel 90000 105000 105000 100000
Chk 'Y4' ($y4ok -and (Near $y4c 1) -and (Near $y4l 1)) "part bornee a 0,112 x mediane / ecart : $($y4s -join ' ; ') ; borne sous 1 ramenee a 1 : $y4c ; image a longues pistes : $y4l"
# Y5 : plans aux constantes de 040, lecteur cible : courbes « 0=20 » (100 000 bits) et « 0=60 » (105 000 bits), rapport 3,
# profil « 0=20 », borne 400 ; piste 0.1 de 120 000 bits : t = 4 bornee a 2,24 : 20 x (1 + (1 + 3,5 x 1,24) x 2) = 233,6,
# au plus 3,3 x 60 = 198 : 198, Ext et Cap ; ligne de la loi prolongee puis « 1 piste(s) limitee(s) ... : 0.1. » en
# francais et en anglais. Meme plan, regime du lecteur pour lui-meme (Kx 1,74, selfMax 100) : 20 x (1 + 3,1576 x 2) =
# 146,3, au plus max(60, 100) : 100, Cap
$cF5 = @((New-TlCurve 'ALPHA' '' 0 '0=20' 100000), (New-TlCurve 'ALPHA' '' 1 '0=20' 100000))
$cG5 = @((New-TlCurve 'ALPHA' '' 0 '0=60' 105000 $LT), (New-TlCurve 'ALPHA' '' 1 '0=60' 105000 $LT))
$bitsY5 = New-TlBits 80 100000 @{ '0.1' = 120000 }
$pY5t = Get-TrackLenPlan $bitsY5 'std' $true @{ 0 = '0=20'; 1 = '0=20' } $map @(0, 1) $null $cF5 $cG5 400 $true ([double]$script:TrackLenExtGain) ([double]$script:TrackLenExtMaxRatio) 0
$pY5s = Get-TrackLenPlan $bitsY5 'std' $true @{ 0 = '0=20'; 1 = '0=20' } $map @(0, 1) $null $cF5 $cG5 400 $true ([double]$script:TrackLenExtGainSelf) 0 ([double]$script:TrackLenExtSelfMaxNs)
$jY5 = Get-TrackLenLogText $pY5t $true 'ALPHA' 'BETA'
$script:Lang = 'en'; $jY5e = Get-TrackLenLogText $pY5t $true 'ALPHA' 'BETA'; $script:Lang = 'fr'
$y5 = [ordered]@{}
$y5['a) lecteur cible : rapport 3,3 x V1'] = ((Get-TlDigest $pY5t) -ceq '0.1:20>198@1/t2.24' -and $pY5t.Tracks['0.1'].Ext -eq $true -and $pY5t.Tracks['0.1'].Cap -eq $true)
$y5['b) lecteur pour lui-meme : borne absolue'] = ((Get-TlDigest $pY5s) -ceq '0.1:20>100@1/t2.24' -and $pY5s.Tracks['0.1'].Cap -eq $true)
$y5['c) ligne en francais'] = ($jY5.Contains(' : progression plus forte, mesurée sur le matériel pour ce type d''écriture, jusqu''à la plus grande longueur essayée ; ') -and $jY5.EndsWith(' 1 piste(s) limitée(s) à la plus forte précompensation retenue par les essais pour ce cas : 0.1.'))
$y5['d) ligne en anglais'] = ($jY5e.Contains(': steeper progression, measured on the hardware for this kind of write, up to the greatest length tried; ') -and $jY5e.EndsWith(' 1 track(s) limited to the highest precompensation retained by the tests for this case: 0.1.') -and -not $jY5e.Contains('é'))
# Finale : pour le lecteur qui ecrit pour lui-meme, la borne de 100 ns n a ete atteinte par aucun essai : la ligne ne la dit pas
# retenue par les essais ; une piste sous la borne n est pas dite limitee
$jY5s = Get-TrackLenLogText $pY5s $true 'ALPHA' ''; $script:Lang = 'en'; $jY5se = Get-TrackLenLogText $pY5s $true 'ALPHA' ''; $script:Lang = 'fr'
$y5['e) pour soi, en francais'] = ($jY5s.EndsWith(' 1 piste(s) limitée(s) à 100 ns, borne de prudence non essayée pour ce cas : 0.1.') -and -not $jY5s.Contains('retenue par les essais'))
$y5['f) pour soi, en anglais'] = ($jY5se.EndsWith(' 1 track(s) limited to 100 ns, a safety limit not tried for this case: 0.1.') -and -not $jY5se.Contains('retained by the tests'))
$pY5n = Get-TrackLenPlan $bitsY5 'std' $true @{ 0 = '0=10'; 1 = '0=10' } $map @(0, 1) $null $cF5 $cG5 400 $true ([double]$script:TrackLenExtGainSelf) 0 ([double]$script:TrackLenExtSelfMaxNs)
$jY5n = Get-TrackLenLogText $pY5n $true 'ALPHA' ''
$y5['g) pour soi, sous la borne'] = ($pY5n.Tracks['0.1'].Ext -eq $true -and $pY5n.Tracks['0.1'].Cap -eq $false -and $jY5n -and -not $jY5n.Contains('limitée(s)'))
$y5Bad = @($y5.Keys | Where-Object { -not $y5[$_] })
Chk 'Y5' ($y5Bad.Count -eq 0) "lecteur cible : $(Get-TlDigest $pY5t) ; pour soi : $(Get-TlDigest $pY5s) ; ligne « $jY5 » ; anglais « $jY5e » ; ecarts : $(if ($y5Bad.Count) { $y5Bad -join ', ' } else { 'aucun' })"
# Y5e (12.15 rc2, etape 7, reste de l etape 5) : gain du regime de l ecriture ramene a 1 (position de repli) : la ligne
# ne dit plus « progression plus forte, mesuree sur le materiel » mais « meme progression qu entre les deux familles »
# (lecteur cible : TrackLenExtGain ; lecteur pour lui-meme : TrackLenExtGainSelf), francais et anglais ; chaque regime
# garde la phrase de Y5 quand seul l autre gain est a 1
$svG = $script:TrackLenExtGain; $svS = $script:TrackLenExtGainSelf
$script:TrackLenExtGain = 1.0
$jE1 = Get-TrackLenLogText $pY5t $true 'ALPHA' 'BETA'; $script:Lang = 'en'; $jE1e = Get-TrackLenLogText $pY5t $true 'ALPHA' 'BETA'; $script:Lang = 'fr'
$jE2 = Get-TrackLenLogText $pY5s $true 'ALPHA' ''
$script:TrackLenExtGain = $svG; $script:TrackLenExtGainSelf = 1.0
$jE3 = Get-TrackLenLogText $pY5s $true 'ALPHA' ''; $jE4 = Get-TrackLenLogText $pY5t $true 'ALPHA' 'BETA'
$script:TrackLenExtGainSelf = $svS
$sameF = " : même progression qu'entre les deux familles, jusqu'à la plus grande longueur essayée ; "; $strongF = ' : progression plus forte, mesurée sur le matériel'
$y5e = [ordered]@{}
$y5e['lecteur cible a 1 : meme progression'] = ($jE1.Contains($sameF) -and -not $jE1.Contains($strongF) -and $jE1.Contains(' 1 piste(s) limitée(s) '))
$y5e['anglais'] = ($jE1e.Contains(': same progression as between both families, up to the greatest length tried; ') -and -not $jE1e.Contains('steeper'))
$y5e['pour soi a 1 : meme progression'] = ($jE3.Contains($sameF) -and -not $jE3.Contains($strongF))
$y5e['autre regime inchange'] = ($jE2.Contains($strongF) -and $jE4.Contains($strongF))
$y5eBad = @($y5e.Keys | Where-Object { -not $y5e[$_] })
Chk 'Y5e' ($y5eBad.Count -eq 0) "gain du lecteur cible a 1 : « $jE1 » ; anglais « $jE1e » ; gain pour soi a 1 : phrase de repli ($($y5e['pour soi a 1 : meme progression'])) ; ecarts : $(if ($y5eBad.Count) { $y5eBad -join ', ' } else { 'aucun' })"
# Y6 : position de repli (gain du lecteur pour lui-meme a 0) : Get-TrackLenWrite de X7 rend les valeurs et la ligne de la
# rc1 (tete 1 : 99 aux cylindres 0 et 5, sans Ext ni Cap)
Reset-TlStore
$kxSave = $script:TrackLenExtGainSelf; $script:TrackLenExtGainSelf = 0
$wY6 = Get-TrackLenWrite $ipfX7 '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
$script:TrackLenExtGainSelf = $kxSave
$jY6w = "Précompensation adaptée à la longueur de 2 piste(s) : 0.1, 5.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 1 : cylindre 0, 90 → 99 ns."
Chk 'Y6' ($wY6 -and [string]$wY6.P1 -ceq '0=99:1=90:5=99:6=90:40=70:70=50' -and $wY6.Plan.Tracks['0.1'].Ext -eq $false -and $wY6.Plan.Tracks['0.1'].Cap -eq $false -and [string]$wY6.Line -ceq $jY6w) "gain du lecteur pour lui-meme a 0 : tete 1 « $(if ($wY6) { $wY6.P1 } else { '-' }) »"
# Y7 (C5.5) : Get-IpfCellInfo, indice Floor(n / 2) des longueurs triees. 5 pistes (100 001 a 100 005) : 100 003 ; 6 :
# 100 004 ; 7 : 100 004 (rc1 : 100 005, indice arrondi au pair) ; 159 pistes (80 de 100 400 bits, 79 de 105 000) :
# 100 400, famille standard (rc1 : 105 000, long track) ; 160 pistes (80 et 80) : 105 000, long track (inchange)
function New-TlSeqIpf([string]$name, [int]$n) {
    $nc = [int][math]::Ceiling($n / 2.0); $b = @{}; $i = 0
    for ($c = 0; $c -lt $nc; $c++) { foreach ($h in 0, 1) { $i++; if ($i -le $n) { $b["$c.$h"] = [int64](100000 + $i) } } }
    $p = Join-Path $imgDir $name; New-TlIpf $p $nc $b; return $p
}
$y7 = [ordered]@{}
$y7['5 pistes'] = ((Get-IpfCellInfo (New-TlSeqIpf 'mediane-5.ipf' 5)).Bits -eq 100003)
$y7['6 pistes'] = ((Get-IpfCellInfo (New-TlSeqIpf 'mediane-6.ipf' 6)).Bits -eq 100004)
$y7['7 pistes'] = ((Get-IpfCellInfo (New-TlSeqIpf 'mediane-7.ipf' 7)).Bits -eq 100004)
$o159 = @{ '79.1' = $null }; foreach ($c in 40..79) { $o159["$c.0"] = 105000; if ($c -lt 79) { $o159["$c.1"] = 105000 } }
$ipf159 = Join-Path $imgDir 'mediane-159.ipf'; New-TlIpf $ipf159 80 (New-TlBits 80 100400 $o159)
$o160 = @{}; foreach ($c in 40..79) { $o160["$c.0"] = 105000; $o160["$c.1"] = 105000 }
$ipf160 = Join-Path $imgDir 'mediane-160.ipf'; New-TlIpf $ipf160 80 (New-TlBits 80 100400 $o160)
$ci159 = Get-IpfCellInfo $ipf159; $ci160 = Get-IpfCellInfo $ipf160
$y7['159 pistes'] = ($ci159.Tracks -eq 159 -and $ci159.Bits -eq 100400 -and (Get-ImageFamily $ipf159) -ceq 'std')
$y7['160 pistes'] = ($ci160.Tracks -eq 160 -and $ci160.Bits -eq 105000 -and (Get-ImageFamily $ipf160) -ceq 'long')
$y7Bad = @($y7.Keys | Where-Object { -not $y7[$_] })
Chk 'Y7' ($y7Bad.Count -eq 0) "Get-IpfCellInfo, indice Floor(n / 2) : 159 pistes : $($ci159.Bits) bits ($($ci159.Tracks) pistes) ; 160 pistes : $($ci160.Bits) bits ; ecarts : $(if ($y7Bad.Count) { $y7Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
# Y8 (cloture de l etape 5) : gardes du lecteur cible au niveau de Get-TrackLenWrite (ou le regime est cable), ecriture
# rapide, IPF dont les deux pistes du cylindre 0 ont 120 000 bits (mediane 100 000, echelle 5 000 : t = 4 bornee a 2,24),
# borne de precompensation 400 (elle ne coupe rien), courbes croisees communes ALPHA>BETA :
#   a) « 0=20 » / « 0=50 », profil « 0=20 » : 20 x (1 + (1 + 3,5 x 1,24) x 1,5) = 180,2 ; au plus 3,3 x 50 = 165 (rapport
#      TrackLenExtMaxRatio) ; max(50, 195) ne coupe pas : 165, Ext et Cap (sans le rapport : 180) ;
#   b) « 0=40 » / « 0=120 », profil « 0=40 » : 40 x (1 + 5,34 x 2) = 467,2 ; 3,3 x 120 = 396 ; au plus max(120, 195) =
#      195 (TrackLenExtTargetMaxNs) : 195, Ext et Cap (sans cette borne : 396) ;
#   c) cas a avec le facteur par cylindre ($xp) : meme valeur ;
#   d) P-1 : IPF aux pistes de meme longueur ($ipfU) ecrit pour le lecteur cible, avec puis sans le facteur : profils
#      transmis tels quels, aucune ligne, Mix vide, aucune asymetrie attendue.
# Y9 (cloture de l etape 5) : garde du lecteur qui ecrit pour lui-meme (TrackLenExtSelfBaseMaxNs = 50) :
#   a) Get-TrackLenValue : W 50, t 2, RF 100, RG 120, Kx 1,74, selfMax 100, baseMax 50 : V1 = 60 > 50 : 60 ; W 40 : V1 = 48 :
#      40 x (1 + 2,74 x 0,2) = 61,92 -> 62 ; W 40 sans baseMax : 62 ; W 50 sans baseMax : 77 ;
#   b) Get-TrackLenWrite pour soi, ecriture rapide, courbes communes du lecteur « 0=20 » / « 0=40 », profil « 0=20 » :
#      V1 = 40 : 20 x (1 + (1 + 1,74 x 1,24) x 1) = 83,15 -> 83, Ext, sans Cap ; courbes « 0=20 » / « 0=60 » : V1 = 60 >
#      50 : 60, valeur de la rc1, sans Ext.
$ipfY8 = Join-Path $imgDir 'standard-cylindre0-120000.ipf'; New-TlIpf $ipfY8 80 (New-TlBits 80 100000 @{ '0.0' = 120000; '0.1' = 120000 })
$wf400 = @{ Apply = $false; Hard = 400 }
function Invoke-TlY8([string]$sF, [string]$sG, $xp) {
    Reset-TlStore
    Set-DriveCurve 'ALPHA>BETA' 'std' (New-TlCurve 'ALPHA' 'BETA' $null $sF 100000); Set-DriveCurve 'ALPHA>BETA' 'long' (New-TlCurve 'ALPHA' 'BETA' $null $sG 105000 $LT)
    $tw = @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std'; Curves = @((Get-DriveCurve 'ALPHA>BETA' 'std')); Own = @((Get-DriveCurve 'ALPHA' 'std')); Xfer = [bool]$xp }
    return (Get-TrackLenWrite $ipfY8 '(auto)' $false '' @(0, 1) $sF $null $tw 'BETA' $wf400 $xp $null)
}
$xpY8 = @{ P0 = '0=20'; P1 = $null; T = @{ 0 = @{ Spec = '0=20'; Values = (Get-TlValues '0=20'); Excess = (New-TlFill 0) } } }
$wY8a = Invoke-TlY8 '0=20' '0=50' $null
$wY8b = Invoke-TlY8 '0=40' '0=120' $null
$wY8c = Invoke-TlY8 '0=20' '0=50' $xpY8
Reset-TlStore
$wY8d = Get-TrackLenWrite $ipfU '(auto)' $true '' @(0, 1) $X0 $X1c $twT 'BETA' $wfW $xpT $null
$wY8e = Get-TrackLenWrite $ipfU '(auto)' $true '' @(0, 1) $X0 $X1c $twN 'BETA' $wfW $null $null
$y8 = [ordered]@{}
$y8['a) rapport 3,3 x V1'] = ($wY8a -and [string]$wY8a.P0 -ceq '0=165:1=20' -and $wY8a.Plan.Tracks['0.0'].Ext -eq $true -and $wY8a.Plan.Tracks['0.0'].Cap -eq $true -and ([string]$wY8a.Line).EndsWith(' : 0.0, 0.1.'))
$y8['b) borne absolue du lecteur cible'] = ($wY8b -and [string]$wY8b.P0 -ceq '0=195:1=40' -and $wY8b.Plan.Tracks['0.1'].Ext -eq $true -and $wY8b.Plan.Tracks['0.1'].Cap -eq $true)
$y8['c) avec le facteur par cylindre'] = ($wY8c -and [string]$wY8c.P0 -ceq '0=165:1=20' -and $wY8c.Plan.Tracks['0.0'].Cap -eq $true)
$y8['d) P-1 : IPF sans piste a part, lecteur cible'] = ($wY8d -and (Test-SameRef $wY8d.P0 $X0) -and (Test-SameRef $wY8d.P1 $X1c) -and [string]$wY8d.Line -ceq '' -and @($wY8d.Mix).Count -eq 0 -and $null -eq $wY8d.Asym -and
    $wY8e -and (Test-SameRef $wY8e.P0 $X0) -and (Test-SameRef $wY8e.P1 $X1c) -and [string]$wY8e.Line -ceq '' -and @($wY8e.Mix).Count -eq 0 -and $null -eq $wY8e.Asym)
$y8Bad = @($y8.Keys | Where-Object { -not $y8[$_] })
Chk 'Y8' ($y8Bad.Count -eq 0) "lecteur cible : rapport « $(if ($wY8a) { $wY8a.P0 } else { '-' }) » (165), borne absolue « $(if ($wY8b) { $wY8b.P0 } else { '-' }) » (195), avec le facteur « $(if ($wY8c) { $wY8c.P0 } else { '-' }) » ; IPF sans piste a part : profils transmis tels quels ; ecarts : $(if ($y8Bad.Count) { $y8Bad -join ', ' } else { 'aucun' })"
$y9v = @((Get-TrackLenValue 50 2 100 120 400 1.74 0 100 50), (Get-TrackLenValue 40 2 100 120 400 1.74 0 100 50), (Get-TrackLenValue 40 2 100 120 400 1.74 0 100 0), (Get-TrackLenValue 50 2 100 120 400 1.74 0 100 0))
function Invoke-TlY9([string]$sG) {
    Reset-TlStore
    Set-DriveCurve 'ALPHA' 'std' (New-TlCurve 'ALPHA' '' $null '0=20' 100000); Set-DriveCurve 'ALPHA' 'long' (New-TlCurve 'ALPHA' '' $null $sG 105000 $LT)
    return (Get-TrackLenWrite $ipfY8 '(auto)' $false '' @(0, 1) '0=20' $null $twO '' $wf400 $null $null)
}
$wY9a = Invoke-TlY9 '0=40'; $wY9b = Invoke-TlY9 '0=60'
Reset-TlStore
$y9 = [ordered]@{}
$y9['a) valeurs'] = (($y9v -join ',') -ceq '60,62,62,77')
$y9['b) pour soi, V1 = 40 : loi prolongee'] = ($wY9a -and [string]$wY9a.P0 -ceq '0=83:1=20' -and $wY9a.Plan.Tracks['0.0'].Ext -eq $true -and $wY9a.Plan.Tracks['0.0'].Cap -eq $false)
$y9['c) pour soi, V1 = 60 : valeur de la rc1'] = ($wY9b -and [string]$wY9b.P0 -ceq '0=60:1=20' -and $wY9b.Plan.Tracks['0.0'].Ext -eq $false -and -not ([string]$wY9b.Line).Contains('au-delà'))
$y9Bad = @($y9.Keys | Where-Object { -not $y9[$_] })
Chk 'Y9' ($y9Bad.Count -eq 0) "lecteur pour lui-meme : valeurs $($y9v -join ', ') (60, 62, 62, 77) ; V1 = 40 : « $(if ($wY9a) { $wY9a.P0 } else { '-' }) » (83) ; V1 = 60 : « $(if ($wY9b) { $wY9b.P0 } else { '-' }) » (60) ; ecarts : $(if ($y9Bad.Count) { $y9Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
# YA a YD (12.15 rc3, P3) : loi au-dela de la part 1 calculee sur la valeur AVANT ses arrondis, un seul arrondi a la fin ;
# part au plus 1 : valeur arrondie, comme avant. Attentes ecrites a la main.
# YA : Get-TrackLenValue, dernier argument. W 3 (3,4 avant l arrondi), RF 5, RG 30, Kx 2, borne 400 :
#   t = 2,5 : sans lui 18 + 3 x 15 = 63 ; avec 20,4 + 3 x 17 = 71,4 -> 71 ; t = 1 exactement : 18 (et non 20,4) ;
#   t = 1,001 : 20,434 -> 20 ; t = 0,5 : 3 x 3,5 = 10,5 -> 10 (et non 12) ; au plus 3 x V1 : 61,2 -> 61 (54 sur W
#   arrondi) ; borne absolue 70 : 70 ; base 19 : V1 = 20,4 la depasse : 18, part ramenee a 1 sur W arrondi (63 avec
#   V1 = 18) ; W 4 (3,6), base 22 : V1 = 21,6 : 21,6 + 3 x 18 = 75,6 -> 76 (24 avec V1 = 24) ; Kx nul : 18 ; RG sous RF
#   (W 10 pour 9,6 ; RF 40, RG 30) : 7,5 -> 8 (et non 7) ; borne de precompensation 65 : 65 ; W 70 (70,4) deja au-dela
#   de 65 : 70 ; valeur absente, nulle ou negative : 63 ; W arrondi a 0 (0,4) : 0
function Get-TlRaw([int]$w, [double]$raw, [double]$t, [int]$hard = 400, [double]$kx = 2, [double]$rMax = 0, [double]$selfMax = 0, [double]$base = 0, [double]$rf = 5, [double]$rg = 30) { return (Get-TrackLenValue $w $t $rf $rg $hard $kx $rMax $selfMax $base $raw) }
$yaV = @((Get-TrackLenValue 3 2.5 5 30 400 2), (Get-TlRaw 3 3.4 2.5), (Get-TlRaw 3 3.4 1), (Get-TlRaw 3 3.4 1.001), (Get-TlRaw 3 3.4 0.5), (Get-TlRaw 3 3.4 2.5 400 2 3), (Get-TlRaw 3 3.4 2.5 400 2 0 70),
         (Get-TlRaw 3 3.4 2.5 400 2 0 0 19), (Get-TrackLenValue 3 2.5 5 30 400 2 0 0 19), (Get-TlRaw 4 3.6 2.5 400 2 0 0 22), (Get-TrackLenValue 4 2.5 5 30 400 2 0 0 22), (Get-TlRaw 3 3.4 2.5 400 0), (Get-TlRaw 10 9.6 2.5 400 2 0 0 0 40 30),
         (Get-TlRaw 3 3.4 2.5 65), (Get-TlRaw 70 70.4 2.5 65), (Get-TlRaw 3 ([double]::NaN) 2.5), (Get-TlRaw 3 0 2.5), (Get-TlRaw 3 -1 2.5), (Get-TlRaw 0 0.4 2.5))
# Plancher au-dela de la part 1 (relecture de la rc3) : jamais sous la valeur de la part 1 sur W arrondie (12.14). W 4 (3,6),
# t = 1,001 : 22 sans lui, 24 ; W 40 (39,5), RF 10, RG 30, Kx 3,5, t = 1,003 : 119 sans lui, 120 ; W 66 (65,6), V1 = 196,8 au-dela
# de la borne absolue 195 : 197 sans lui, 198 ; borne de precompensation 20 : 20, elle prime ; W 3 (3,4) : 20, plancher sans effet
$yaP = @((Get-TlRaw 4 3.6 1.001), (Get-TlRaw 40 39.5 1.003 400 3.5 0 0 0 10 30), (Get-TlRaw 66 65.6 1.5 400 3.5 3.3 195 0 10 30), (Get-TlRaw 4 3.6 1.001 20), (Get-TlRaw 3 3.4 1.001), (Get-TlRaw 4 3.6 1))
Chk 'YAp' (($yaP -join ',') -ceq '24,120,198,20,20,24') "plancher a la valeur de la part 1 : $($yaP -join ', ') (24, 120, 198, 20, 20, 24)"
Chk 'YA' (($yaV -join ',') -ceq '63,71,18,20,10,61,70,18,63,76,24,18,8,65,70,63,63,63,0' -and $yaV[1] -is [int]) "valeur avant arrondi, part au-dela de 1 : $($yaV -join ', ') (63, 71, 18, 20, 10, 61, 70, 18, 63, 76, 24, 18, 8, 65, 70, 63, 63, 63, 0)"
# YB : propriete. Part de 0 a 1 (bornes comprises) : la valeur avant arrondi n a aucun effet ; part au-dela de 1 : un seul
# arrondi de la formule sur la valeur avant arrondi (recalculee ici), jamais sous la valeur de la part 1 sur W arrondie, et
# l arrondi prealable changeait le resultat de plusieurs ns sur une partie des cas
$ybN = 0; $ybX = 0; $ybBad = @(); $ybMax = 0
foreach ($w in 1, 3, 7, 23, 60) { foreach ($q in -0.49, -0.2, 0.3, 0.49) { foreach ($g in 6, 12, 25) {
    foreach ($t in 0, 0.25, 0.5, 0.8, 0.999, 1) { $ybN++; if ((Get-TlRaw $w ($w + $q) $t 400 1.74 0 0 0 5 $g) -ne (Get-TrackLenValue $w $t 5 $g 400 1.74)) { $ybBad += "$w/$q/$g/$t" } }
    foreach ($t in 1.0001, 1.5, 2.4) {
        $ybX++; $x = $w + $q; $v1 = $x * $g / 5.0
        $e = [int][math]::Min([math]::Max([math]::Round($v1 + 1.74 * ($t - 1) * ($v1 - $x)), [math]::Round($w * (1.0 + ($g / 5.0 - 1.0)))), 400.0); $a = Get-TlRaw $w $x $t 400 1.74 0 0 0 5 $g
        if ($a -ne $e) { $ybBad += "$w/$q/$g/$t : $a au lieu de $e" }
        $ybMax = [math]::Max($ybMax, [math]::Abs($a - (Get-TrackLenValue $w $t 5 $g 400 1.74)))
    } } } }
Chk 'YB' ($ybN -eq 360 -and $ybX -eq 180 -and $ybBad.Count -eq 0 -and $ybMax -ge 5) "part au plus 1 : $ybN valeurs inchangees ; au-dela : $ybX valeurs arrondies une seule fois, jusqu a $ybMax ns d ecart avec l arrondi prealable ; ecarts : $(if ($ybBad.Count) { @($ybBad | Select-Object -First 4) -join ' | ' } else { 'aucun' })"
# YC : lecteur pour lui-meme, vraie Get-TrackLenWrite, courbes « 0=5 » et « 0=25 » (100 000 et 105 000 bits), IPF de
# mediane 100 000 : 0.0 et 0.1 de 120 000 bits (t = 2,24 : te = 1 + 1,74 x 1,24 = 3,1576), 2.0 de 104 000 bits (t = 0,8).
#   Lente, facteurs 0,66 et 1,34 : profils « 0=3 » (3,3) et « 0=7 » (6,7) : tete 0 : 3,3 x (1 + 3,1576 x 4) = 44,98 ->
#   45 (41 sur 3) ; tete 1 : 6,7 x 13,6304 = 91,3 -> 91 (95 sur 7) ; 2.0 : 3 x 4,2 = 12,6 -> 13, sur la valeur arrondie
#   (14 sinon) ; sans les profils d avant le facteur : 41, 95 et 13, comme avant. Facteur non applique : 5 x 13,6304 =
#   68,15 -> 68 avec ou sans eux. Rapide (IPF de Y8), facteur moyen 0,9 : « 0=4 » (4,5) : 61,3 -> 61 (55 sur 4)
$ipfYC = Join-Path $imgDir 'standard-tres-longues.ipf'; New-TlIpf $ipfYC 80 (New-TlBits 80 100000 @{ '0.0' = 120000; '0.1' = 120000; '2.0' = 104000 })
Reset-TlStore; $script:DriveCurves = @{}; $script:PrecompCurves = @{}   # courbes communes seules : aucune courbe par tete
Set-DriveCurve 'ALPHA' 'std' (New-TlCurve 'ALPHA' '' $null '0=5' 100000); Set-DriveCurve 'ALPHA' 'long' (New-TlCurve 'ALPHA' '' $null '0=25' 105000 $LT)
$wfYC = @{ Apply = $true; F0 = 0.66; F1 = 1.34; FMean = 0.9; Hard = 400 }
$pYC0 = ConvertTo-ScaledSpec '0=5' 0.66 400; $pYC1 = ConvertTo-ScaledSpec '0=5' 1.34 400; $pYCm = ConvertTo-ScaledSpec '0=5' 0.9 400
$bYC = @{ 0 = '0=5'; 1 = '0=5' }
$wYC = Get-TrackLenWrite $ipfYC '(auto)' $true '' @(0, 1) $pYC0 $pYC1 $twO '' $wfYC $null $null $bYC
$wYCo = Get-TrackLenWrite $ipfYC '(auto)' $true '' @(0, 1) $pYC0 $pYC1 $twO '' $wfYC $null $null
$wYCn = Get-TrackLenWrite $ipfYC '(auto)' $true '' @(0, 1) '0=5' '0=5' $twO '' $wf400 $null $null $bYC
$wYCr = Get-TrackLenWrite $ipfY8 '(auto)' $false '' @(0, 1) $pYCm $null $twO '' $wfYC $null $null $bYC
$wYCs = Get-TrackLenWrite $ipfYC '(auto)' $true 'hswap' @(0, 1) $pYC0 $pYC1 $twO '' $wfYC $null $null $bYC
$yc = [ordered]@{}
$yc['a) lente'] = ("$pYC0 $pYC1" -ceq '0=3 0=7' -and [string]$wYC.P0 -ceq '0=45:1=3:2=13:3=3' -and [string]$wYC.P1 -ceq '0=91:1=7' -and $wYC.Plan.Tracks['0.0'].Ext -eq $true -and $wYC.Plan.Tracks['0.0'].Cap -eq $false -and [string]$wYC.Values -ceq 'Précompensation écrite par piste adaptée : piste 0.0 : 3 → 45 ns ; piste 0.1 : 7 → 91 ns ; piste 2.0 : 3 → 13 ns.')
$yc['b) sans les profils d avant le facteur'] = ([string]$wYCo.P0 -ceq '0=41:1=3:2=13:3=3' -and [string]$wYCo.P1 -ceq '0=95:1=7')
$yc['c) facteur non applique'] = (([string]$wYCn.P0).StartsWith('0=68:1=5:') -and [string]$wYCn.P1 -ceq '0=68:1=5')
$yc['d) rapide'] = ($pYCm -ceq '0=4' -and [string]$wYCr.P0 -ceq '0=61:1=4')
$yc['e) hswap : profil et valeur de la tete physique'] = ([string]$wYCs.P0 -ceq '0=45:1=3' -and [string]$wYCs.P1 -ceq '0=91:1=7:2=29:3=7')
$gsv = Get-ScaledSpecValues '0=5:2=100:3=0' 1.5 120; $gsv0 = Get-ScaledSpecValues '' 1.5 120; $gsvH = Get-ScaledSpecValues '0=200' 1.5 120
$yc['f) Get-ScaledSpecValues : bornes'] = (($gsv | ForEach-Object { ([double]$_).ToString('0.##', $inv) }) -join ',' -ceq '7.5,7.5,120,0' -and $gsv0.Length -eq 0 -and (Near $gsvH[0] 200))
$ycBad = @($yc.Keys | Where-Object { -not $yc[$_] })
Chk 'YC' ($ycBad.Count -eq 0) "lecteur pour lui-meme : « $($wYC.P0) », « $($wYC.P1) » ; sans les profils d avant le facteur « $($wYCo.P0) », « $($wYCo.P1) » ; facteur non applique « $($wYCn.P0) » ; rapide « $($wYCr.P0) » ; hswap « $($wYCs.P0) », « $($wYCs.P1) » ; ecarts : $(if ($ycBad.Count) { $ycBad -join ', ' } else { 'aucun' })"
# YD : lecteur cible, vraies Get-TargetTransferSpec et Get-TrackLenWrite. Sp « 0=10 », X « 0=20 », facteur 0,66 : D = 7
# (6,6), courbe ecrite (20 x 0,66 + 20 - 3,4) / 2 = 14,9 -> 15. Recalage -4,4 : 15 - 3 (25 % de 15, sans la fraction) =
# 12 ; avant arrondi 14,9 - 3,725 = 11,175. Recalage -1,4 : 14 ; 13,5. Recalage -0,4 (arrondi a 0) : 15 ; 14,5. Valeurs
# et exces ecrits inchanges. Courbes croisees « 0=20 » / « 0=40 », t = 2,24 : te = 5,34 : 11,175 x 6,34 = 70,85 -> 71 (76
# sur 12) ; 13,5 : 85,59 -> 86 (89 sur 14) ; piste 2.0 (t = 0,8) : 12 x 1,8 = 21,6 -> 22, sur la valeur arrondie ;
# « 0=60 » : au plus 3,3 x 33,525 = 110,6 -> 111, Cap (119 sur 12) ; « 0=100 » et recalage nul : V1 = 74,5, borne absolue
# 195, Cap. D = Sp sans recalage : valeurs avant arrondi egales a X
function New-TlXfer([double]$recal, [double]$k = 0.66) { return (Get-TargetTransferSpec (ConvertTo-ScaledSpec '0=10' $k 400) '0=10' '0=20' 0 400 $recal '0=10' $k 400) }
function Invoke-TlYD($t0, [string]$g) {
    Reset-TlStore; $script:DriveCurves = @{}; $script:PrecompCurves = @{}
    Set-DriveCurve 'ALPHA>BETA' 'std' (New-TlCurve 'ALPHA' 'BETA' $null '0=20' 100000); Set-DriveCurve 'ALPHA>BETA' 'long' (New-TlCurve 'ALPHA' 'BETA' $null $g 105000 $LT)
    $tw = @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std'; Curves = @((Get-DriveCurve 'ALPHA>BETA' 'std')); Own = @((New-TlCurve 'ALPHA' '' $null '0=10' 100000)); Xfer = $true }
    return (Get-TrackLenWrite $ipfYC '(auto)' $true '' @(0, 1) $t0.Spec $t0.Spec $tw 'BETA' $wfYC @{ T = @{ 0 = $t0; 1 = $t0 } } $null)
}
$ydT = @((New-TlXfer -4.4), (New-TlXfer -1.4), (New-TlXfer -0.4), (New-TlXfer 0), (New-TlXfer 0 1))
$ydS = @($ydT | ForEach-Object { "$($_.Values[0])/$($_.Excess[0])/$(([double]$_.Raw[0]).ToString('0.###', $inv))" }) -join ' '
$ydW = @((Invoke-TlYD $ydT[0] '0=40'), (Invoke-TlYD $ydT[1] '0=40'), (Invoke-TlYD $ydT[0] '0=60'), (Invoke-TlYD $ydT[3] '0=100'))
$ydO = @{}; foreach ($k in @($ydT[0].Keys)) { if ($k -cne 'Raw') { $ydO[$k] = $ydT[0][$k] } }; $ydWo = Invoke-TlYD $ydO '0=40'
Reset-TlStore
$ydP = @($ydW | ForEach-Object { [string]$_.P1 }) -join ' | '
Chk 'YD' ($ydS -ceq '12/5/11.175 14/7/13.5 15/8/14.5 15/8/14.9 20/10/20' -and $ydP -ceq '0=71:1=12 | 0=86:1=14 | 0=111:1=12 | 0=195:1=15' -and [string]$ydW[0].P0 -ceq '0=71:1=12:2=22:3=12' -and [string]$ydWo.P0 -ceq '0=76:1=12:2=22:3=12' -and
          $ydW[0].Plan.Tracks['0.1'].Cap -eq $false -and $ydW[2].Plan.Tracks['0.1'].Cap -eq $true -and $ydW[3].Plan.Tracks['0.1'].Cap -eq $true) "lecteur cible : valeur ecrite / exces / valeur avant arrondi : $ydS ; tete 1 : $ydP ; tete 0 : « $($ydW[0].P0) » ; sans la valeur avant arrondi « $($ydWo.P0) »"

# =====================================================================================================================
# S : source
$sd = $script:SettingDefs['trackLenFix']
Chk 'S1' ($sd -and [string]$sd.Sec -ceq 'write' -and [string]$sd.Key -ceq 'trackLenFix' -and [string]$sd.Type -ceq 'bool' -and $sd.Def -eq $true -and $script:TrackLenPairTol -eq 0.1 -and $script:TrackLenMinShare -eq 0.25 -and
          $script:TrackLenStdBits -eq 100000 -and $script:TrackLenLongBits -eq 105500) "reglage write.trackLenFix (case, coche par defaut) ; constantes TrackLenStdBits $($script:TrackLenStdBits), TrackLenLongBits $($script:TrackLenLongBits), TrackLenMinShare $($script:TrackLenMinShare), TrackLenPairTol $($script:TrackLenPairTol)"
$keysT = @('Adapter la précompensation à la longueur de chaque piste (images IPF)',
           "Image IPF : une piste qui n'a pas la longueur des autres pistes de l'image (piste de longueur standard d'une image à longues pistes, ou l'inverse) est écrite avec la précompensation de sa longueur, d'après les courbes de calibration des deux familles. Une piste d'une image standard qui dépasse la longueur des autres pistes de plus que l'écart de longueur entre les deux familles reçoit davantage, selon une progression mesurée sur le matériel (plus forte dans une écriture pour un lecteur cible que pour le lecteur qui écrit pour lui-même, qui ne la reçoit que si sa courbe long track demande peu de précompensation), dans la limite de la plus grande longueur essayée et d'une précompensation maximale : la plus forte retenue par les essais pour un lecteur cible, une borne de prudence non essayée pour le lecteur qui écrit pour lui-même. Case décochée : toutes les pistes reçoivent la précompensation de la famille de l'image.",
           "Précompensation adaptée à la longueur de {0} piste(s) : {1}. Ces pistes n'ont pas la longueur des autres pistes de l'image ({2}) et reçoivent la précompensation de leur longueur, entre celle de la famille {2} et celle de la famille {3}, ou au-delà pour {5} piste(s) qui dépassent la longueur des autres pistes de plus que l'écart de longueur entre les deux familles ({6}) : progression plus forte, mesurée sur le matériel pour ce type d'écriture, jusqu'à la plus grande longueur essayée ; {4}.",
           '{0} piste(s) limitée(s) à la plus forte précompensation retenue par les essais pour ce cas : {1}.',
           '{0} piste(s) limitée(s) à {2} ns, borne de prudence non essayée pour ce cas : {1}.',
           'Précompensation selon la longueur des pistes non appliquée : {0}',
           'aucune courbe du lecteur {0} pour la famille {1}', 'aucune courbe croisée {0} → {1} pour la famille {2}',
           "Précompensation non adaptée à la longueur de {0} piste(s) d'une autre longueur que les autres pistes de l'image ({1}) : {2} ; ces pistes gardent la précompensation de la famille de l'image ({3}).",
           "{0} piste(s) d'une autre longueur gardent la précompensation de la famille de l'image, les deux têtes de leur cylindre n'ayant pas la même longueur (une écriture rapide n'a qu'une valeur par cylindre, l'écriture lente en a une par tête) : {1}.",
           'Précompensation selon la longueur des pistes : {0}', 'tête {0} : cylindre {1}, {2} → {3} ns', 'cylindre {0} : {1} → {2} ns',
           "Précompensation adaptée à la longueur de {0} piste(s) : {1}. Ces pistes n'ont pas la longueur des autres pistes de l'image ({2}) et reçoivent la précompensation de leur longueur, entre celle de la famille {2} et celle de la famille {3} ; {4}.")
$kMiss = @($keysT | Where-Object { -not $script:I18n.ContainsKey($_) -or -not [string]$script:I18n[$_] -or [string]$script:I18n[$_] -ceq $_ -or [string]$script:I18n[$_] -match '[éèàç]' })
$kOld = @($script:I18n.Keys | Where-Object { ([string]$_).StartsWith('Précompensation non adaptée à la longueur des pistes :') -or [string]$_ -ceq "Image IPF : une piste qui n'a pas la longueur des autres pistes de l'image (piste de longueur standard d'une image à longues pistes, ou l'inverse) est écrite avec la précompensation de sa longueur, d'après les courbes de calibration des deux familles." -or ([string]$_).EndsWith("reçoit la même progression, prolongée jusqu'à la plus grande longueur essayée sur le matériel.") -or ([string]$_).EndsWith('arrêtée à la plus grande longueur essayée sur le matériel ; {4}.') -or ([string]$_).EndsWith('dans une écriture pour un lecteur cible seulement ; {4}.') -or ([string]$_).EndsWith("dans toute autre écriture, dont celle du lecteur qui écrit pour lui-même, elle reçoit celle de la famille long track.") })
Chk 'S2' ($kMiss.Count -eq 0 -and $kOld.Count -eq 0) "$($keysT.Count) textes du lot traduits en anglais ; absents ou non traduits : $(if ($kMiss.Count) { ($kMiss | ForEach-Object { $_.Substring(0, [math]::Min(40, $_.Length)) }) -join ' | ' } else { 'aucun' }) ; texte de la garde « image », retiree : $($kOld.Count) cle dans la table"
$src540 = [System.IO.File]::ReadAllText((Join-Path $mods '540-ui-accueil-restauration-barre.ps1'), [System.Text.Encoding]::UTF8)
$row = [regex]::Match($src540, "(?m)^\s*\`$rowsSet \+= New-SetRow 'write' \(T 'Adapter la précompensation à la longueur de chaque piste \(images IPF\)'\) \(T ""([^""]+)""\) 'chk' 'trackLenFix'\s*$")
# 12.15 (correction 1 du lot 3) : l infobulle est celle de la table des textes du lot ($keysT[1]), pas une autre
# Lot 3b (mutant N19 de la verification 2) : traduction anglaise exacte de l infobulle
$ttEn = 'IPF image: a track that does not have the length of the other tracks of the image (a standard-length track in a long-track image, or the reverse) is written with the precompensation of its length, from the calibration curves of both families. A track of a standard image exceeding the length of the other tracks by more than the length gap between both families receives more, following a progression measured on the hardware (steeper in a write for a target drive than for a drive writing for itself, which only receives it when its long-track curve asks for little precompensation), within the greatest length tried and a maximum precompensation: the highest retained by the tests for a target drive, a safety limit not tried for a drive writing for itself. Unchecked: all tracks receive the precompensation of the image family.'
Chk 'S3' ($row.Success -and $row.Groups[1].Value -ceq $keysT[1] -and [string]$script:I18n[$keysT[1]] -ceq $ttEn -and @([regex]::Matches($src540, "'trackLenFix'")).Count -eq 1) "page « Parametres » (540) : une ligne a case pour le reglage trackLenFix, section Ecriture, avec son infobulle (texte du lot : $(if ($row.Success -and $row.Groups[1].Value -ceq $keysT[1]) { 'oui' } else { 'non' }))"
# S4 : place de l appel dans Start-ImageWrite (140) : apres le facteur de la disquette et la courbe pour le lecteur
# cible, avant les profils par tete des commandes et le --precomp de l ecriture rapide ; les profils rendus remplacent
# ceux de l ecriture ; controle sur le texte de la fonction seulement
$fdW = @((Get-Ast (Join-Path $mods '140-fn-ecriture.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false) | Where-Object { $_.Name -ceq 'Start-ImageWrite' })
$txW = if ($fdW.Count -eq 1) { [string]$fdW[0].Extent.Text } else { '' }
$iCall = $txW.IndexOf('$tl = Get-TrackLenWrite '); $iUse = $txW.IndexOf('if ($tl) { $pc0 = $tl.P0; $pc1 = $tl.P1')
$iScale = $txW.IndexOf('ConvertTo-ScaledSpec $pc0 $wf.FMean $wf.Hard'); $iXfer = $txW.IndexOf('$pc0 = $xp.P0; $pc1 = $xp.P1')
$iFast = $txW.IndexOf("`$base += '--precomp'; `$base += `$pc0"); $iHead = $txW.IndexOf('$headPc = ')
Chk 'S4' ($iCall -gt 0 -and $iUse -gt $iCall -and $iScale -gt 0 -and $iScale -lt $iCall -and $iXfer -gt 0 -and $iXfer -lt $iCall -and $iFast -gt $iUse -and $iHead -gt $iUse -and @([regex]::Matches($txW, 'Get-TrackLenWrite ')).Count -eq 1 -and
          $txW.Contains('$tw $tgtDrive $wf $xp $ie @{ 0 = $pc0Raw; 1 = $pc1Raw }') -and $txW.Contains('$(if ($tl) { $tl.Mix } else { $null })') -and $txW.Contains('$script:Rep.AsymMix = $tl.Asym')) "Start-ImageWrite : un appel de Get-TrackLenWrite, apres le facteur de la disquette et la courbe du lecteur cible, avant les profils des commandes ; Mix transmis a la memoire, exces transmis au controle"

# S5 (relecture du lot A) : la ligne « Ce qui va se passer » de l onglet Ecriture (Get-WritePlan, 145) lit ce reglage par
# la consigne de mesure (Test-ContentMeasurable, 276 : pistes ecartees de la mesure) : il compte dans la signature de ses
# entrees (Get-WritePlanSig), sans quoi la ligne gardee en memoire ne suivrait pas la case de la page « Parametres » ;
# controle sur le texte de la fonction seulement
$fdP = @((Get-Ast (Join-Path $mods '145-fn-onglet-ecriture.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false) | Where-Object { $_.Name -ceq 'Get-WritePlanSig' })
$txP = if ($fdP.Count -eq 1) { [string]$fdP[0].Extent.Text } else { '' }
Chk 'S5' ($txP.Contains("[string](Get-Setting 'trackLenFix')") -and $txP.Contains("[string](Get-Setting 'targetHeadFix')")) "signature de la ligne « Ce qui va se passer » (Get-WritePlanSig, 145) : reglage trackLenFix compte, comme targetHeadFix"

# S6 : la part vient de Get-TrackLenShareRel, depuis la longueur de reference des pistes de l image (version finale :
# Get-TrackLenRefBits, plus Get-Median), dans le plan de l ecriture comme dans les pistes ecartees de la mesure ; ni
# l ancienne fonction de part (depuis la longueur de la famille) ni la garde « image » ne restent dans 142 ; controle
# sur le texte des fonctions seulement
$a142 = Get-Ast (Join-Path $mods '142-fn-precomp-longueur.ps1')
$fd142 = @($a142.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false))
$n142 = @($fd142 | ForEach-Object { [string]$_.Name })
$txPl = [string](@($fd142 | Where-Object { $_.Name -ceq 'Get-TrackLenPlan' } | ForEach-Object { $_.Extent.Text }) -join '')
$txMs = [string](@($fd142 | Where-Object { $_.Name -ceq 'Get-TrackLenMeasureSkip' } | ForEach-Object { $_.Extent.Text }) -join '')
Chk 'S6' ($n142 -ccontains 'Get-TrackLenShareRel' -and $n142 -cnotcontains 'Get-TrackLenShare' -and $n142 -ccontains 'Get-TrackLenRefBits' -and $txPl.Contains('Get-TrackLenShareRel ') -and $txPl.Contains('$r.MedBits = [double](Get-TrackLenRefBits @($bits.Values))') -and -not $txPl.Contains('Get-Median') -and
          $txMs.Contains('Get-TrackLenShareRel ') -and $txMs.Contains('$med = [double](Get-TrackLenRefBits @($bits.Values))') -and -not $txMs.Contains('Get-Median') -and
          -not ([string]$a142.Extent.Text).Contains("'image'")) "module 142 : part par Get-TrackLenShareRel depuis la reference Get-TrackLenRefBits (et non Get-Median) dans Get-TrackLenPlan et Get-TrackLenMeasureSkip ; fonction Get-TrackLenShare et raison 'image' absentes ($($n142.Count) fonctions)"

# S7 (12.15 rc2) : constantes de la loi au-dela de 1 (TrackLenMaxShare retiree : absente du code des modules) ; versions
# de calcul des calibrations inchangees (une calibration enregistree
# reste valable) ; fonctions Get-TrackLen* appelees seulement par 140, 142 et 276 (arbre syntaxique de tous les modules :
# aucun module de calibration ne les appelle)
$calls = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File)) {
    foreach ($ca in (Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] }, $true)) {
        $cn = [string]$ca.GetCommandName()
        if ($cn -and $cn.StartsWith('Get-TrackLen')) { $calls[$f.Name.Substring(0, 3)] = $true }
    }
}
$callers = (@($calls.Keys) | Sort-Object) -join ','
$noMax = @(@(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File) | Where-Object { [System.IO.File]::ReadAllText($_.FullName).Contains('$script:TrackLenMaxShare') }).Count
Chk 'S7' ($noMax -eq 0 -and $script:TrackLenMaxExcess -eq 0.112 -and $script:TrackLenExtGain -eq 3.5 -and $script:TrackLenExtMaxRatio -eq 3.3 -and $script:TrackLenExtGainSelf -eq 1.74 -and $script:TrackLenExtSelfMaxNs -eq 100 -and
          $script:TrackLenExtSelfBaseMaxNs -eq 50 -and $script:TrackLenExtTargetMaxNs -eq 195 -and
          $script:CalibCalc -ceq '12.10' -and $script:CalibCalcHd -ceq '12.7' -and $callers -ceq '140,142,150,276') "TrackLenMaxShare lue par $noMax module(s) ; TrackLenMaxExcess $($script:TrackLenMaxExcess), TrackLenExtGain $($script:TrackLenExtGain), TrackLenExtMaxRatio $($script:TrackLenExtMaxRatio), TrackLenExtGainSelf $($script:TrackLenExtGainSelf), TrackLenExtSelfMaxNs $($script:TrackLenExtSelfMaxNs) ; CalibCalc $($script:CalibCalc), CalibCalcHd $($script:CalibCalcHd) ; modules qui appellent Get-TrackLen* : $callers"

"=== bilan logic-precomp-longueur-piste : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail -gt 0) { exit 1 }
exit 0
