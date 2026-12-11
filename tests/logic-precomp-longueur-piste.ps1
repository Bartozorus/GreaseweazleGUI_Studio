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
#   t = (bits de la piste - bits de la famille F) / (bits de l autre famille G - bits de F), borne a [0 ; 1] ;
#   W'(c) = W(c) x (1 + t x (RG(c) / RF(c) - 1)), arrondi au ns (au pair), entre 0 et max(borne, W) ;
#   exces' = W' - D x (1 + t x (SpG / SpF - 1)).
#  B  Get-IpfTrackBits : pistes d un IPF fabrique (piste vide et piste sans bits absentes), autre image, fichier absent,
#     fichier sans signature.
#  T  part t : bornes, familles inversees (image a longues pistes), seuil de 0,25 avec les longueurs nominales (piste
#     AmigaDOS d une image standard inchangee), longueurs des familles (champ Bits des courbes, repli, incoherence),
#     fonctions d appoint.
#  V  valeur ecrite : formule, arrondi au pair, borne max(borne, W), cas inchanges (part, W ou RF nuls), RG nul.
#  L  plan d une ecriture lente : deux tetes ; hswap ; champ Pistes et tetes ecrites ; cylindre 83 et valeur au-dela ;
#     image a longues pistes ; valeur arrondie egale, RF nul, W nul, profil d une autre forme.
#  R  plan d une ecriture rapide : cylindre aux deux pistes de meme part, pistes laissees, piste seule.
#  G  rien d adapte : aucune piste d une autre longueur (chaines recues rendues telles quelles), garde « image », courbe
#     de rapport absente ou illisible, famille sans autre famille, aucune longueur.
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
#  S  source : constantes et reglage (040), cles de traduction, ligne de la page « Parametres » (540), place de l appel
#     dans Start-ImageWrite (140 : apres les autres regles, avant les commandes) ; relecture du lot A : reglage compte
#     dans la signature de la ligne « Ce qui va se passer » (Get-WritePlanSig, 145 : S5).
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
$ipfM = Join-Path $imgDir 'entre-deux.ipf'; New-TlIpf $ipfM 80 (New-TlBits 80 102500 @{ '0.0' = 100000 })
$ipfV = Join-Path $imgDir 'vide.ipf'; $hv = New-Object byte[] 12; [System.Text.Encoding]::ASCII.GetBytes('CAPS').CopyTo($hv, 0); Set-TlBE32 $hv 4 12; [System.IO.File]::WriteAllBytes($ipfV, $hv)
$ipfX = Join-Path $imgDir 'sans-signature.ipf'; [System.IO.File]::WriteAllBytes($ipfX, (New-Object byte[] 256))
$adf = Join-Path $imgDir 'essai.adf'; [System.IO.File]::WriteAllBytes($adf, (New-Object byte[] 901120))
$b1 = Get-IpfTrackBits $ipfS
Chk 'B1' ($b1 -is [hashtable] -and $b1.Count -eq 158 -and [int64]$b1['0.0'] -eq 105000 -and [int64]$b1['0.1'] -eq 105000 -and [int64]$b1['10.0'] -eq 101250 -and [int64]$b1['40.1'] -eq 102500 -and [int64]$b1['79.0'] -eq 101200 -and [int64]$b1['79.1'] -eq 100000 -and
          -not $b1.ContainsKey('12.1') -and -not $b1.ContainsKey('13.1') -and $b1['1.0'] -is [int64]) "IPF fabrique de 160 pistes : $($b1.Count) longueurs (158 : piste vide 12.1 et piste sans bits 13.1 absentes), 0.0 $($b1['0.0']), 10.0 $($b1['10.0']), 40.1 $($b1['40.1']), 79.1 $($b1['79.1'])"
$b2 = @((Get-IpfTrackBits $adf).Count, (Get-IpfTrackBits (Join-Path $imgDir 'absent.ipf')).Count, (Get-IpfTrackBits $ipfX).Count, (Get-IpfTrackBits $ipfV).Count, (Get-IpfTrackBits '').Count)
Chk 'B2' (($b2 -join ',') -ceq '0,0,0,0,0' -and (Get-IpfTrackBits $adf) -is [hashtable]) "table vide : image ADF, fichier absent, fichier sans signature CAPS, IPF sans piste, chemin vide ($($b2 -join ','))"

# =====================================================================================================================
# T : part t
$t1 = @((Get-TrackLenShare 100000 100000 105000), (Get-TrackLenShare 99000 100000 105000), (Get-TrackLenShare 102500 100000 105000), (Get-TrackLenShare 105000 100000 105000), (Get-TrackLenShare 110000 100000 105000), (Get-TrackLenShare 101250 100000 105000))
Chk 'T1' ((Near $t1[0] 0) -and (Near $t1[1] 0) -and (Near $t1[2] 0.5) -and (Near $t1[3] 1) -and (Near $t1[4] 1) -and (Near $t1[5] 0.25)) "image standard (100 000 vers 105 000 bits) : 100 000 -> $($t1[0]) ; 99 000 -> $($t1[1]) (borne) ; 102 500 -> $($t1[2]) ; 105 000 -> $($t1[3]) ; 110 000 -> $($t1[4]) (borne) ; 101 250 -> $($t1[5])"
$t2 = @((Get-TrackLenShare 105000 105000 100000), (Get-TrackLenShare 100000 105000 100000), (Get-TrackLenShare 102500 105000 100000), (Get-TrackLenShare 106000 105000 100000), (Get-TrackLenShare 99000 105000 100000), (Get-TrackLenShare 103750 105000 100000))
Chk 'T2' ((Near $t2[0] 0) -and (Near $t2[1] 1) -and (Near $t2[2] 0.5) -and (Near $t2[3] 0) -and (Near $t2[4] 1) -and (Near $t2[5] 0.25)) "image a longues pistes (105 000 vers 100 000 bits) : 105 000 -> $($t2[0]) ; 100 000 -> $($t2[1]) ; 102 500 -> $($t2[2]) ; 106 000 -> $($t2[3]) (borne) ; 99 000 -> $($t2[4]) (borne) ; 103 750 -> $($t2[5])"
# Longueurs nominales (040 : 100 000 et 105 500 bits) : une piste AmigaDOS de 101 344 bits d une image standard donne
# 1 344 / 5 500 = 0,244, sous le seuil de 0,25 : inchangee ; la meme piste dans une image a longues pistes donne
# 4 156 / 5 500 = 0,756 : adaptee. Longueur inexploitable : 0
$t3a = Get-TrackLenShare 101344 $script:TrackLenStdBits $script:TrackLenLongBits
$t3b = Get-TrackLenShare 101344 $script:TrackLenLongBits $script:TrackLenStdBits
$t3z = @((Get-TrackLenShare 0 100000 105000), (Get-TrackLenShare (-5) 100000 105000), (Get-TrackLenShare 102000 0 105000), (Get-TrackLenShare 102000 100000 0), (Get-TrackLenShare 102000 100000 100000))
Chk 'T3' ($script:TrackLenStdBits -eq 100000 -and $script:TrackLenLongBits -eq 105500 -and $script:TrackLenMinShare -eq 0.25 -and [math]::Abs($t3a - 1344 / 5500) -lt 1e-9 -and $t3a -lt $script:TrackLenMinShare -and
          [math]::Abs($t3b - 4156 / 5500) -lt 1e-9 -and $t3b -ge $script:TrackLenMinShare -and @($t3z | Where-Object { $_ -ne 0 }).Count -eq 0) "longueurs nominales : piste de 101 344 bits, image standard $([math]::Round($t3a, 3)) (sous le seuil de $($script:TrackLenMinShare) : inchangee), image a longues pistes $([math]::Round($t3b, 3)) (adaptee) ; longueur nulle, negative ou egales : 0"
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

# =====================================================================================================================
# V : valeur ecrite. Attentes a la main : 100 x 1,2 = 120 ; 100 x (1 + 0,5 x 0,2) = 110 ; 100 x 1,05 = 105 ;
# 45 x 1,05 = 47,25 -> 47 ; 50 x 1,05 = 52,5 -> 52 (au pair) ; 30 x 1,05 = 31,5 -> 32 (au pair) ; 120 x (100 / 120) = 100
$v1 = @((Get-TrackLenValue 100 1 100 120 140), (Get-TrackLenValue 100 0.5 100 120 140), (Get-TrackLenValue 100 0.25 100 120 140), (Get-TrackLenValue 45 0.5 100 110 140), (Get-TrackLenValue 50 0.5 100 110 140),
        (Get-TrackLenValue 30 0.5 100 110 140), (Get-TrackLenValue 120 1 120 100 140), (Get-TrackLenValue 100 2 100 120 140))
Chk 'V1' (($v1 -join ',') -ceq '120,110,105,47,52,32,100,120' -and $v1[0] -is [int]) "W' = W x (1 + t x (RG / RF - 1)) arrondi au ns, au pair : $($v1 -join ', ') (120, 110, 105, 47, 52, 32, 100 ; part au-dela de 1 : 120)"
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
# G2 : garde « image » : pistes de 102 500 bits, entre les deux familles (t 0,5) : toutes les pistes changeraient : rien
$pI = Get-TrackLenPlan (New-TlBits 80 102500 @{ '0.0' = 100000 }) 'std' $true @{ 0 = $F0; 1 = $F1 } $map @(0, 1) $null $rfS $rgS 140
$tI = Get-TrackLenLogText $pI $true 'ALPHA' ''
Chk 'G2' ($pI.On -eq $false -and [string]$pI.Why -ceq 'image' -and @($pI.Concerned).Count -eq 159 -and @($pI.Mix).Count -eq 0 -and $pI.MedBits -eq 102500 -and (Test-SameRef $pI.Specs[0] $F0) -and (Test-SameRef $pI.Specs[1] $F1) -and
          $tI -ceq "Précompensation non adaptée à la longueur des pistes : les pistes de l'image ont une longueur médiane de 102500 bits, éloignée de celle de la courbe de sa famille (Standard 2 us, 100000 bits) ; toutes les pistes gardent la précompensation de cette famille.") "image entre les deux familles : rien d adapte, profils tels quels ; journal : « $tI »"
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
# W3 : IPF sans piste d une autre longueur, IPF entre les deux familles : chaines transmises identiques
$w3 = Get-TrackLenWrite $ipfU '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
$w3m = Get-TrackLenWrite $ipfM '(auto)' $true '' @(0, 1) $F0 $F1 $twO '' $wfW $null $null
Chk 'W3' ($w3 -and (Test-SameRef $w3.P0 $F0) -and (Test-SameRef $w3.P1 $F1) -and [string]$w3.Line -ceq '' -and @($w3.Mix).Count -eq 0 -and $null -eq $w3.Asym -and
          $w3m -and (Test-SameRef $w3m.P0 $F0) -and (Test-SameRef $w3m.P1 $F1) -and @($w3m.Mix).Count -eq 0 -and ([string]$w3m.Line).StartsWith('Précompensation non adaptée à la longueur des pistes : ')) "IPF aux pistes de meme longueur : profils identiques, aucune ligne ; IPF entre les deux familles : profils identiques, ligne « $(if ($w3m) { [string]$w3m.Line } else { '-' }) »"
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
$k1z = @((Get-TrackLenMeasureSkip $ipfS 'hd' $rfS $rgS).Count, (Get-TrackLenMeasureSkip $adf 'std' $rfS $rgS).Count, (Get-TrackLenMeasureSkip $ipfM 'std' $rfS $rgS).Count, (Get-TrackLenMeasureSkip $ipfU 'std' $rfS $rgS).Count, $k1o.Count)
Chk 'K1' ((@($k1.Keys | Sort-Object) -join ',') -ceq '0.0,0.1,10.0,40.1' -and $k1['10.0'] -eq $true -and (@($k1n.Keys | Sort-Object) -join ',') -ceq '0.0,0.1,40.1' -and ($k1z -join ',') -ceq '0,0,0,0,0') "pistes a ecarter de la mesure : $(@($k1.Keys | Sort-Object) -join ', ') ; longueurs nominales (sans courbe) : $(@($k1n.Keys | Sort-Object) -join ', ') ; aucune : haute densite, ADF, image entre les deux familles, pistes de meme longueur, reglage decoche ($($k1z -join ','))"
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
# S : source
$sd = $script:SettingDefs['trackLenFix']
Chk 'S1' ($sd -and [string]$sd.Sec -ceq 'write' -and [string]$sd.Key -ceq 'trackLenFix' -and [string]$sd.Type -ceq 'bool' -and $sd.Def -eq $true -and $script:TrackLenPairTol -eq 0.1 -and $script:TrackLenMinShare -eq 0.25 -and
          $script:TrackLenStdBits -eq 100000 -and $script:TrackLenLongBits -eq 105500) "reglage write.trackLenFix (case, coche par defaut) ; constantes TrackLenStdBits $($script:TrackLenStdBits), TrackLenLongBits $($script:TrackLenLongBits), TrackLenMinShare $($script:TrackLenMinShare), TrackLenPairTol $($script:TrackLenPairTol)"
$keysT = @('Adapter la précompensation à la longueur de chaque piste (images IPF)',
           "Image IPF : une piste qui n'a pas la longueur des autres pistes de l'image (piste de longueur standard d'une image à longues pistes, ou l'inverse) est écrite avec la précompensation de sa longueur, d'après les courbes de calibration des deux familles.",
           'Précompensation selon la longueur des pistes non appliquée : {0}',
           "Précompensation non adaptée à la longueur des pistes : les pistes de l'image ont une longueur médiane de {0} bits, éloignée de celle de la courbe de sa famille ({1}, {2} bits) ; toutes les pistes gardent la précompensation de cette famille.",
           'aucune courbe du lecteur {0} pour la famille {1}', 'aucune courbe croisée {0} → {1} pour la famille {2}',
           "Précompensation non adaptée à la longueur de {0} piste(s) d'une autre longueur que les autres pistes de l'image ({1}) : {2} ; ces pistes gardent la précompensation de la famille de l'image ({3}).",
           "{0} piste(s) d'une autre longueur gardent la précompensation de la famille de l'image, les deux têtes de leur cylindre n'ayant pas la même longueur (une écriture rapide n'a qu'une valeur par cylindre, l'écriture lente en a une par tête) : {1}.",
           'Précompensation selon la longueur des pistes : {0}', 'tête {0} : cylindre {1}, {2} → {3} ns', 'cylindre {0} : {1} → {2} ns',
           "Précompensation adaptée à la longueur de {0} piste(s) : {1}. Ces pistes n'ont pas la longueur des autres pistes de l'image ({2}) et reçoivent la précompensation de leur longueur, entre celle de la famille {2} et celle de la famille {3} ; {4}.")
$kMiss = @($keysT | Where-Object { -not $script:I18n.ContainsKey($_) -or -not [string]$script:I18n[$_] -or [string]$script:I18n[$_] -ceq $_ -or [string]$script:I18n[$_] -match '[éèàç]' })
Chk 'S2' ($kMiss.Count -eq 0) "$($keysT.Count) textes du lot traduits en anglais ; absents ou non traduits : $(if ($kMiss.Count) { ($kMiss | ForEach-Object { $_.Substring(0, [math]::Min(40, $_.Length)) }) -join ' | ' } else { 'aucun' })"
$src540 = [System.IO.File]::ReadAllText((Join-Path $mods '540-ui-accueil-restauration-barre.ps1'), [System.Text.Encoding]::UTF8)
$row = [regex]::Match($src540, "(?m)^\s*\`$rowsSet \+= New-SetRow 'write' \(T 'Adapter la précompensation à la longueur de chaque piste \(images IPF\)'\) \(T ""[^""]+""\) 'chk' 'trackLenFix'\s*$")
Chk 'S3' ($row.Success -and @([regex]::Matches($src540, "'trackLenFix'")).Count -eq 1) "page « Parametres » (540) : une ligne a case pour le reglage trackLenFix, section Ecriture, avec son infobulle"
# S4 : place de l appel dans Start-ImageWrite (140) : apres le facteur de la disquette et la courbe pour le lecteur
# cible, avant les profils par tete des commandes et le --precomp de l ecriture rapide ; les profils rendus remplacent
# ceux de l ecriture ; controle sur le texte de la fonction seulement
$fdW = @((Get-Ast (Join-Path $mods '140-fn-ecriture.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false) | Where-Object { $_.Name -ceq 'Start-ImageWrite' })
$txW = if ($fdW.Count -eq 1) { [string]$fdW[0].Extent.Text } else { '' }
$iCall = $txW.IndexOf('$tl = Get-TrackLenWrite '); $iUse = $txW.IndexOf('if ($tl) { $pc0 = $tl.P0; $pc1 = $tl.P1')
$iScale = $txW.IndexOf('ConvertTo-ScaledSpec $pc0 $wf.FMean $wf.Hard'); $iXfer = $txW.IndexOf('$pc0 = $xp.P0; $pc1 = $xp.P1')
$iFast = $txW.IndexOf("`$base += '--precomp'; `$base += `$pc0"); $iHead = $txW.IndexOf('$headPc = ')
Chk 'S4' ($iCall -gt 0 -and $iUse -gt $iCall -and $iScale -gt 0 -and $iScale -lt $iCall -and $iXfer -gt 0 -and $iXfer -lt $iCall -and $iFast -gt $iUse -and $iHead -gt $iUse -and @([regex]::Matches($txW, 'Get-TrackLenWrite ')).Count -eq 1 -and
          $txW.Contains('$(if ($tl) { $tl.Mix } else { $null })') -and $txW.Contains('$script:Rep.AsymMix = $tl.Asym')) "Start-ImageWrite : un appel de Get-TrackLenWrite, apres le facteur de la disquette et la courbe du lecteur cible, avant les profils des commandes ; Mix transmis a la memoire, exces transmis au controle"

# S5 (relecture du lot A) : la ligne « Ce qui va se passer » de l onglet Ecriture (Get-WritePlan, 145) lit ce reglage par
# la consigne de mesure (Test-ContentMeasurable, 276 : pistes ecartees de la mesure) : il compte dans la signature de ses
# entrees (Get-WritePlanSig), sans quoi la ligne gardee en memoire ne suivrait pas la case de la page « Parametres » ;
# controle sur le texte de la fonction seulement
$fdP = @((Get-Ast (Join-Path $mods '145-fn-onglet-ecriture.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false) | Where-Object { $_.Name -ceq 'Get-WritePlanSig' })
$txP = if ($fdP.Count -eq 1) { [string]$fdP[0].Extent.Text } else { '' }
Chk 'S5' ($txP.Contains("[string](Get-Setting 'trackLenFix')") -and $txP.Contains("[string](Get-Setting 'targetHeadFix')")) "signature de la ligne « Ce qui va se passer » (Get-WritePlanSig, 145) : reglage trackLenFix compte, comme targetHeadFix"

"=== bilan logic-precomp-longueur-piste : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail -gt 0) { exit 1 }
exit 0
