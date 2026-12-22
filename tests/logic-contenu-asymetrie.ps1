param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci, [string]$Before = '')
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.11 rc6 (R15) : facteur de la disquette par l asymetrie relue, a la mesure sur l image (274, 276, 040, 000).
#  P1 a P3  Get-ContentAsymFit sur des asymetries lineaires simulees A = s.(w - k.V(c)) + bruit : retrouve k et la pente
#           (rapportee aux 2 / cellule) pour un besoin sous la courbe (k 0,75, trois niveaux), au-dessus (k 1,9, 4e passe
#           aux niveaux 1,6 et 1) et pour une disquette ou la marge serait plate ; erreur-type et jackknife par zone.
#  N1 a N6  non determine, chaque critere : trop peu de cylindres a 2 niveaux, pente nulle ou negative, pente hors de la
#           plage rapportee a la cellule, incertitude, k hors de [0,1 ; 4], extrapolation au-dela de 1,5 x le plus haut
#           niveau ; lignes sans asymetrie (NaN) ignorees.
#  C1 a C4  Get-ContentAsymChoice : asymetrie determinee retenue (ecart avec la marge signale au-dela de 0,3) ; sinon la
#           marge, puis le facteur de la marque, puis 1 (comportement de la 12.10).
#  T1 a T3  Get-ContentTrackAsym : asymetrie signee d une piste de flux factice (rapports 3T/2T et 4T/2T de ScpStats.Analyze
#           moyennes par Get-TrackMetrics, comme au controle) ; piste absente, tour illisible : NaN.
#  K1, K2   enregistrement par marque : methode, facteurs par l asymetrie et par la marge gardes dans la configuration ; k
#           au-dessus de 2 admis pour l asymetrie seulement ; ContentCalc 12.11, CalibCalc inchange ; textes du journal.
#  K3       (relecture) memoire par marque (Get-DriveK) : les mesures par l asymetrie seules dans la mediane quand il y en a.
#  K5 a K7  (12.13) tete non mesuree alors que l autre l est sur la meme disquette : rapport habituel entre les tetes du
#           lecteur (Get-DriveHeadRatio), facteur repris de l autre tete (Get-ContentOtherHead), texte du journal.
#  K8       (12.13) pente d une disquette a faible reponse gardee pour le gain du controle (Test-ContentAsymGainSlope).
#  B1       (12.13 rc6) methode du facteur mesure par tete transmise a l ecriture qui suit (WriteFactorNext.By) : texte de
#           Complete-ContentMeasure seulement (la fonction n est executee que par le banc GUI).
#  G1 a G4  (12.13 rc2) gain structurel de l asymetrie d un tour (ScpRev.Gs de ScpStats.Analyze) sur des suites
#           periodiques aux voisins comptes a la main (donnees, piste presque vide, marqueur de 5 cellules), non mesure
#           sous 30 intervalles de 3 ou de 4 cellules, voisin hors classe ; moyenne des tours (Get-TrackMetrics) ;
#           asymetrie de la mesure ramenee a celle d une piste de donnees (Get-ContentTrackAsym, Get-ContentAsymOfRevs),
#           plancher de la part.
#  NM1 a NM4  (12.14 rc2) asymetrie non mesuree d une piste presque sans intervalle de 3 ou de 4 cellules, sur le vrai
#           ScpStats.Analyze (flux fictifs, attendus calcules a la main) : NM1 un seul intervalle de 3 cellules par tour,
#           aucun de 4 (rapport 4T/2T NaN, jitter fini : la mesure levait une exception) ; NM2 sept intervalles de 3
#           cellules et deux de 4 (rapports finis, gain structurel non mesure) ; NM3 seuil de 30 intervalles de 3 et de 4
#           cellules aux deux voisins classes ; NM4 tours mixtes (un seul au gain mesure : piste mesuree), mesure sur
#           l image (Get-ContentTrackAsym, Get-ContentAsymOfRevs : A NaN, piste ecartee de l ajustement). G4 adapte : la
#           piste au gain structurel non mesure rendait son asymetrie brute, elle n en rend plus (regle de la rc2).
#  NS1 a NS4  (12.14 rc2) piste « sans signal » (cle NoSignal de Get-TrackMetrics, seuils NoSignal* de 040), sur le vrai
#           ScpStats.Analyze et la vraie analyse de stabilite (ScpStats.Instability) : NS1 bruit uniforme de 3 000 a
#           11 000 ns (suite congruente sur entiers longs, graine differente par tour) : sans signal, avec et sans analyse
#           de stabilite, criteres verifies sur les champs des tours ; NS2 le meme bruit relu a l identique : blocs
#           reproductibles, piste jugee ; NS3 piste structuree haute densite (2 000, 3 000 et 4 000 ns) : beaucoup de hors
#           classe, jitter nul, jugee ; NS4 piste MFM propre et piste MFM abimee (5 % hors classe, jitter 0,10 cellule) :
#           jugees. Etat et score de la piste inchanges (sans signal ou non).
# Fonctions reelles extraites par l arbre syntaxique (bloc C# ScpStats de 030 charge comme logic-qualite-hors-classe),
# bouchons : T, Append-Log. Aucune relecture reelle, aucun gw, aucune fenetre.
# Non couvert ici : Complete-ContentMeasure elle-meme (enchainement de la mesure, journal complet, ecriture qui suit),
# couverte par le banc GUI seulement.
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-AsAst([string]$path) {
    $tk = $null; $er = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $ast
}
$sb = New-Object System.Text.StringBuilder
$ast = Get-AsAst (Join-Path $mods '030-csharp.ps1')
$cmd = @($ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cmd.Count -ne 1) { throw "statement Add-Type ScpStats : $($cmd.Count)" }
[void]$sb.AppendLine($cmd[0].Extent.Text)
$want = @{
    '010-i18n.ps1' = @('Format-UiNum')
    '190-fn-qualite-alignement.ps1' = @('Get-TrackMetrics', 'Get-TrackScore', 'Get-HealthLevel', 'Get-AsymExpGain', 'Get-TrackAsymGain')   # 12.13 rc2 : les deux dernieres
    '274-fn-contenu-calcul.ps1' = @('Get-ContentAsymOls', 'Get-ContentAsymFit', 'Get-ContentAsymChoice', 'Get-ContentAppliedK', 'ConvertTo-FiniteOrNull', 'Get-ConfigDouble', 'Get-RecValues', 'ConvertTo-ContentConfig', 'ConvertFrom-ContentConfig')
    '276-fn-contenu-mesure.ps1' = @('Get-ContentTrackAsym', 'Get-ContentAsymWhyText', 'Get-ContentAsymText', 'Get-ContentAppliedAsymText', 'Format-ContentNum',
                                    'Get-ContentAsymOfRevs', 'Get-ContentPassStats')   # 12.12 finale (vitesse) : cas Q
    # 12.12 finale (vitesse) : bilan d une piste de la boucle de toujours (reference des cas Q)
    '192-fn-marge-flux.ps1' = @('Get-ScpRevTable', 'Read-ScpTrackRevs', 'Get-SortedCountLe', 'Get-SortedCountLt', 'Get-FluxRevPrep', 'Get-FluxMarginCount', 'Get-FluxMarginQ', 'Get-ContentTrackStats')
    # relecture de la rc6 : memoire par marque (Get-DriveK) et ses aides
    '220-fn-profil-precomp.ps1' = @('Get-CurveDate')
    '230-fn-calib-courbe.ps1' = @('Get-Median')
    '265-fn-calib-adaptative.ps1' = @('Get-LevelBrandKey')
}
$want['274-fn-contenu-calcul.ps1'] += 'Get-DriveK'
$want['274-fn-contenu-calcul.ps1'] += @('Get-DriveHeadRatio', 'Get-ContentOtherHead', 'Test-ContentAsymGainSlope')   # 12.13
$want['276-fn-contenu-mesure.ps1'] += 'Get-ContentOtherHeadText'
$want['276-fn-contenu-mesure.ps1'] += 'Get-ContentZoneText'   # 12.13 : cas Z
$found = @{}
foreach ($f in @($want.Keys)) {
    foreach ($fd in (Get-AsAst (Join-Path $mods $f)).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)) {
        if ($want[$f] -contains $fd.Name) { [void]$sb.AppendLine($fd.Extent.Text); $found[$fd.Name] = $true }
    }
}
$miss = @(foreach ($f in @($want.Keys)) { foreach ($n in $want[$f]) { if (-not $found.ContainsKey($n)) { $n } } })
if ($miss.Count) { throw "fonctions introuvables : $($miss -join ', ')" }
foreach ($m in '000-entete.ps1', '040-etat-formats.ps1') {
    foreach ($st in (Get-AsAst (Join-Path $mods $m)).EndBlock.Statements) {
        if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and $st.Left.Extent.Text -match '^\$script:(ContentAsym\w+|ContentHeadRatio\w+|ContentZoneSeMax|ContentFMax|ScoreAsymK|ContentCalc|CalibCalc|AsymExpGainFallback|AsymGainRef|AsymGainRelMin|NoSignal\w+)$') { [void]$sb.AppendLine($st.Extent.Text) }   # 12.13 rc2 : les trois dernieres ; 12.14 rc2 : seuils NoSignal* (cas NS)
    }
}
$gen = Join-Path $here 'gen-as-fonctions.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
function T([string]$s) { return $s }
$script:ALog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text) { $script:ALog.Add($text) }
$script:Lang = 'fr'
. $gen
$script:JitterOk = 120.0; $script:JitterWatch = 250.0; $script:HealthErrOk = 2; $script:ScpStatsOk = $true; $script:ContentKMax = 2.0
Set-TestCulture 'fr-FR'

# Mesure simulee : 8 blocs de 5 cylindres (0-4, 10-14, ..., 70-74), courbe V(c) = v0 + v1.c, niveaux par cylindre (chaque
# cylindre porte tous les niveaux, comme les trois passes du plan), w = round(niveau x V), A = s.(w - k.V) + bruit gaussien
# (generateur a graine fixe), cellule 2000 ns (2 / cellule = 0,001)
function New-AsRows([double]$k, [double]$srel, [double]$noise, [double[]]$levels, [int]$nBlocks = 8, [double]$v0 = 10, [double]$v1 = 1.5, [int]$seed = 7, [double]$cell = 2000) {
    $rnd = New-Object System.Random($seed)
    $s = $srel * 2.0 / $cell
    $o = New-Object System.Collections.Generic.List[object]
    for ($b = 0; $b -lt $nBlocks; $b++) {
        for ($j = 0; $j -lt 5; $j++) {
            $c = 10 * $b + $j; $v = [math]::Round($v0 + $v1 * $c)
            foreach ($l in $levels) {
                $w = [int][math]::Round($l * $v)
                $u1 = 1.0 - $rnd.NextDouble(); $u2 = $rnd.NextDouble()
                $g = [math]::Sqrt(-2.0 * [math]::Log($u1)) * [math]::Cos(2 * [math]::PI * $u2)
                $o.Add(@{ C = $c; K = $l; W = $w; V = [double]$v; A = $s * ($w - $k * $v) + $noise * $g; Cell = $cell })
            }
        }
    }
    return ,$o.ToArray()
}
$lv3 = [double[]]@(0.25, 0.6, 1.0); $lv4 = [double[]]@(0.25, 0.6, 1.0, 1.6)

'--- P : estimateur sur des asymetries lineaires simulees'
$p1 = Get-ContentAsymFit (New-AsRows 0.75 0.9 0.004 $lv3)
Chk 'P1' ($p1.Det -and [math]::Abs($p1.K - 0.75) -le 0.03 -and [math]::Abs($p1.SRel - 0.9) -le 0.05 -and $p1.NCyl -eq 40 -and $p1.N -eq 120 -and $p1.SeK -le 0.05 -and $p1.Jack -le 0.08 -and $p1.TS -ge 10) "k 0,75, pente 0,9 x 2/cellule, bruit 0,004 (residus reels 0,005 a 0,008), 3 niveaux : k = $([math]::Round($p1.K, 3)) ± $([math]::Round($p1.SeK, 3)) (jackknife $([math]::Round($p1.Jack, 3))), pente $([math]::Round($p1.SRel, 3)), t $([math]::Round($p1.TS, 0)), $($p1.NCyl) cylindres, $($p1.N) pistes"
# P2 : besoin au-dessus de la courbe (k 1,9 avec un lecteur a faible besoin), 4e passe aux niveaux 1,6 et 1
$p2 = Get-ContentAsymFit (New-AsRows 1.9 0.85 0.006 $lv4 -v0 2 -v1 0.7 -seed 11)
Chk 'P2' ($p2.Det -and [math]::Abs($p2.K - 1.9) -le 0.08 -and [math]::Abs($p2.SRel - 0.85) -le 0.05 -and $p2.KTop -eq 1.6) "k 1,9 au-dessus du plus haut niveau 1,6 (courbe de 2 a 54 ns, 4 niveaux) : k = $([math]::Round($p2.K, 3)) ± $([math]::Round($p2.SeK, 3)), pente $([math]::Round($p2.SRel, 3)), extrapolation permise jusqu a $(1.5 * $p2.KTop)"
# P3 : sans bruit, valeurs exactes a l arrondi de w pres (k et pente retrouves a 1e-6 quand w n est pas arrondi : V entiers, niveaux 0, 1, 2)
$p3 = Get-ContentAsymFit (New-AsRows 0.65 0.7 0.0 ([double[]]@(0.0, 1.0, 2.0)))
Chk 'P3' ($p3.Det -and [math]::Abs($p3.K - 0.65) -le 1e-6 -and [math]::Abs($p3.SRel - 0.7) -le 1e-6) "sans bruit, niveaux 0/1/2 (w exacts) : k = $($p3.K), pente $($p3.SRel) (0,65 et 0,7 attendus)"

'--- N : non determine'
$n1 = Get-ContentAsymFit (New-AsRows 0.75 0.9 0.004 $lv3 -nBlocks 4)
$n1b = Get-ContentAsymFit (New-AsRows 0.75 0.9 0.004 ([double[]]@(0.6)))
Chk 'N1' (-not $n1.Det -and $n1.Why -eq 'peu' -and $n1.NCyl -eq 20 -and -not $n1b.Det -and $n1b.Why -eq 'peu' -and $n1b.NCyl -eq 0) "20 cylindres a 2 niveaux : $($n1.Why) ($($n1.NCyl)) ; un seul niveau par cylindre : $($n1b.Why) ($($n1b.NCyl) cylindres a 2 niveaux)"
$n2a = Get-ContentAsymFit (New-AsRows 0.75 -0.5 0.004 $lv3)
$n2b = Get-ContentAsymFit (New-AsRows 0.75 0.2 0.0005 $lv3)
$n2c = Get-ContentAsymFit (New-AsRows 0.75 2.0 0.004 $lv3)
Chk 'N2' (-not $n2a.Det -and $n2a.Why -eq 'pente' -and -not $n2b.Det -and $n2b.Why -eq 'pente' -and -not $n2c.Det -and $n2c.Why -eq 'pente') "pente negative : $($n2a.Why) ; 0,2 x 2/cellule : $($n2b.Why) ($([math]::Round($n2b.SRel, 2))) ; 2 x 2/cellule : $($n2c.Why) ($([math]::Round($n2c.SRel, 2)))"
$n3 = Get-ContentAsymFit (New-AsRows 0.75 0.0 0.004 $lv3)
$n3b = Get-ContentAsymFit (New-AsRows 0.75 0.5 0.08 $lv3)
Chk 'N3' (-not $n3.Det -and @('pente', 'tpente') -contains $n3.Why -and -not $n3b.Det -and @('pente', 'tpente', 'incert') -contains $n3b.Why) "asymetrie sans pente (disquette insensible) : $($n3.Why) ; bruit 0,08 (dix fois le reel) : $($n3b.Why) (k $([math]::Round($n3b.K, 2)) ± $([math]::Round($n3b.SeK, 2)), t $([math]::Round($n3b.TS, 1)))"
$n4 = Get-ContentAsymFit (New-AsRows 0.05 0.9 0.002 $lv3)
$n4b = Get-ContentAsymFit (New-AsRows 4.6 0.9 0.004 ([double[]]@(1.0, 2.0, 3.2)))
Chk 'N4' (-not $n4.Det -and $n4.Why -eq 'borne' -and -not $n4b.Det -and $n4b.Why -eq 'borne') "k 0,05 sous 0,1 : $($n4.Why) (k $([math]::Round($n4.K, 3))) ; k 4,6 au-dessus de ContentFMax 4 : $($n4b.Why) (k $([math]::Round($n4b.K, 2)))"
$n5 = Get-ContentAsymFit (New-AsRows 1.8 0.9 0.004 $lv3)
Chk 'N5' (-not $n5.Det -and $n5.Why -eq 'extrap' -and [math]::Abs($n5.K - 1.8) -le 0.1) "k 1,8 pour un plus haut niveau ecrit de 1 (1,5 permis) : $($n5.Why) (k $([math]::Round($n5.K, 2)))"
$rn = New-AsRows 0.75 0.9 0.004 $lv3
$rn6 = @($rn) + @(@{ C = 5; K = 1.6; W = 30; V = 18.0; A = [double]::NaN; Cell = 2000.0 }, @{ C = 15; K = 1.6; W = 50; V = 33.0; A = [double]::PositiveInfinity; Cell = 2000.0 })
$p6 = Get-ContentAsymFit $rn6
Chk 'N6' ($p6.Det -and $p6.N -eq 120 -and [math]::Abs($p6.K - $p1.K) -lt 1e-12 -and $p6.KTop -eq 1.0) "lignes sans asymetrie (NaN, infinie) ignorees : $($p6.N) pistes, k identique ($([math]::Round($p6.K, 4))), plus haut niveau $($p6.KTop)"

'--- C : facteur applique'
$c1 = Get-ContentAsymChoice $p1 'mesure' 0.7 1.3 2.0
$c1b = Get-ContentAsymChoice $p1 'mesure' 1.2 $null 2.0
Chk 'C1' ($c1.By -eq 'asym' -and $c1.Src -eq 'mesure' -and $c1.K -eq $p1.K -and -not $c1.Gap -and $c1b.By -eq 'asym' -and $c1b.Gap) "asymetrie determinee : k $([math]::Round($c1.K, 3)) par l asymetrie (marge 0,70, ecart sous 0,3 : non signale) ; marge 1,20 : ecart signale ($($c1b.Gap)), l asymetrie reste retenue"
$c2 = Get-ContentAsymChoice $p2 'plate' 2.35 0.8 2.0
Chk 'C2' ($c2.By -eq 'asym' -and [math]::Abs($c2.K - $p2.K) -lt 1e-12 -and -not $c2.Gap) "marge plate et asymetrie determinee : k $([math]::Round($c2.K, 2)) applique, et non le facteur de la marque 0,8 ; pas d ecart signale (marge non determinee)"
$c3 = Get-ContentAsymChoice $n1 'mesure' 0.82 1.3 2.0
$c3b = Get-ContentAsymChoice $n1 'haute' 2.6 $null 2.0
Chk 'C3' ($c3.By -eq 'marge' -and $c3.K -eq 0.82 -and $c3.Src -eq 'mesure' -and $c3b.K -eq 2.0 -and $c3b.By -eq 'marge') "asymetrie non determinee, marge determinee : k $($c3.K) par la marge ; optimum de la marge au-dela de 2 : $($c3b.K) (borne, comme en 12.10)"
$c4 = Get-ContentAsymChoice $n1 'plate' 2.3 0.9 2.0
$c4b = Get-ContentAsymChoice $null 'peu' 2.0 $null 2.0
$c4c = Get-ContentAsymChoice $n1 'echec' ([double]::NaN) $null 2.0
Chk 'C4' ($c4.K -eq 0.9 -and $c4.Src -eq 'lecteur' -and $c4.By -eq '' -and $c4b.K -eq 1.0 -and $c4b.Src -eq 'defaut' -and $c4c.K -eq 1.0 -and $c4c.Src -eq 'defaut') "rien de determine : facteur de la marque $($c4.K) ($($c4.Src)) ; sans marque : $($c4b.K) ($($c4b.Src)) ; sans ajustement de la marge : $($c4c.K) ($($c4c.Src))"

'--- T : asymetrie d une piste relue'
# Tours factices : 2T, 3T, 4T en sequence fixe (cellule 2000 ns), 3T et 4T allonges de d3 et d4 ns : A = d3/4000 + 2.d4/4000
function New-AsRev([int]$d3, [int]$d4, [int]$n = 3000) {
    $seq = @(2, 3, 2, 4, 2, 2, 3, 4, 2, 3)
    $f = New-Object int[] $n
    for ($i = 0; $i -lt $n; $i++) { $t = $seq[$i % $seq.Count]; $f[$i] = switch ($t) { 2 { 4000 } 3 { 6000 + $d3 } 4 { 8000 + $d4 } } }
    return @{ Flux = $f; DurNs = 200000000.0 }
}
$ta = Get-ContentTrackAsym @((New-AsRev 40 40), (New-AsRev 40 40), (New-AsRev 40 40))
$tb = Get-ContentTrackAsym @((New-AsRev -60 -20), (New-AsRev -60 -20))
$want1 = 40 / 4000.0 + 40 / 4000.0; $want2 = -60 / 4000.0 - 20 / 4000.0
Chk 'T1' ([math]::Abs($ta.A - $want1) -lt 1e-9 -and [math]::Abs($ta.Cell - 2000) -lt 1e-9 -and [math]::Abs($tb.A - $want2) -lt 1e-9) "3T et 4T relus 40 ns trop longs : A = $([math]::Round($ta.A, 6)) ($want1 attendu), cellule $($ta.Cell) ns ; 60 et 20 ns trop courts : $([math]::Round($tb.A, 6)) ($want2)"
$mx = Get-ContentTrackAsym @((New-AsRev 40 40), (New-AsRev 0 0))
Chk 'T2' ([math]::Abs($mx.A - $want1 / 2) -lt 1e-9) "rapports moyennes sur les tours (Get-TrackMetrics) : tours a +0,02 et 0 : A = $([math]::Round($mx.A, 6)) ($($want1 / 2) attendu)"
$bad = Get-ContentTrackAsym @((New-AsRev 40 40), @{ Flux = [int[]]@(4000, 6000, 8000); DurNs = 1.0 })
$none = Get-ContentTrackAsym $null
$script:ScpStatsOk = $false; $noCs = Get-ContentTrackAsym @((New-AsRev 40 40)); $script:ScpStatsOk = $true
Chk 'T3' ([double]::IsNaN($bad.A) -and [double]::IsNaN($none.A) -and [double]::IsNaN($noCs.A)) "un tour sans cellule mesuree (piste illisible pour le controle) : A NaN ($($bad.A)) ; piste absente : $($none.A) ; analyse compilee absente : $($noCs.A)"

'--- K : enregistrement, calcul, textes'
$recA = @{ Model = 'contenu'; Drive = 'A'; Family = 'std'; Head = 0; Date = '05/03/2026 09:30'; K = 3.1; Etat = 'mesure'; Method = 'asym'; KAsym = 3.1; SeKAsym = 0.04; SRelAsym = 0.85; KMarge = 2.35; EtatMarge = 'plate'; Levels = @(1.0); Values = @(10, 20) }
$recM = @{} + $recA; $recM.Method = 'marge'
$ra = ConvertFrom-ContentConfig ((ConvertTo-ContentConfig $recA) | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
$rm = ConvertFrom-ContentConfig ((ConvertTo-ContentConfig $recM) | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
Chk 'K1' ($ra -and $ra.K -eq 3.1 -and $ra.Method -eq 'asym' -and $ra.KAsym -eq 3.1 -and $ra.KMarge -eq 2.35 -and $ra.EtatMarge -eq 'plate' -and $ra.SRelAsym -eq 0.85 -and $null -eq $rm) "configuration : methode $($ra.Method), k $($ra.K) par l asymetrie (marge $($ra.KMarge), $($ra.EtatMarge)) relus ; k 3,1 par la marge : rejete comme avant (au-dela de ContentKMax 2) : $($null -eq $rm)"
# 12.12 : pente hors de [ContentAsymSRelMin ; ContentAsymSRelMax] (fichier modifie a la main) : ignoree au chargement,
# l enregistrement et son k restent ; bornes comprises
$k1b = @(foreach ($sv in 0.14, 0.39, 0.4, 1.5, 1.51, 2.6) { $rq = @{} + $recA; $rq.SRelAsym = $sv; $rr = ConvertFrom-ContentConfig ((ConvertTo-ContentConfig $rq) | ConvertTo-Json -Depth 5 | ConvertFrom-Json); if ($rr -and $rr.K -eq 3.1 -and $rr.Method -eq 'asym') { if ([double]::IsNaN([double]$rr.SRelAsym)) { 'x' } else { 'g' } } else { '?' } }) -join ''
Chk 'K1b' ($k1b -ceq 'xxggxx') "pente hors plage ignoree au chargement, enregistrement garde : 0,14 0,39 0,4 1,5 1,51 2,6 -> $k1b (x : ignoree, g : gardee)"
$txD = Get-ContentAsymText $p1; $txN = Get-ContentAsymText $n1; $txG = Get-ContentAppliedAsymText '[tête 0] ' $c1b 1.2
Chk 'K2' ($script:ContentCalc -eq '12.11' -and $script:CalibCalc -eq '12.10' -and $txD.StartsWith("Facteur par l'asymétrie : k = 0,7") -and $txN -ceq "Facteur par l'asymétrie non déterminé (20 cylindres à 2 niveaux lisibles, il en faut 24) : la marge décide." -and $txG.Contains('la marge donnait k = 1,20, écart au-delà de 0,3')) "ContentCalc $($script:ContentCalc) (mesures 12.9 mises de cote), CalibCalc $($script:CalibCalc) (courbes gardees) ; journal : « $txD » ; « $txN » ; « $txG »"

# K3 (relecture de la rc6) : memoire par marque, un seul calcul dans la mediane : des qu une mesure par l asymetrie existe
# pour ce lecteur, cette famille, cette tete et cette marque, les mesures dont la marge a decide (etat 'mesure' aussi) ne
# comptent plus ; sans mesure par l asymetrie, la marge reste le facteur memorise (repli de la 12.10)
function New-K3Rec([string]$date, [double]$k, [string]$meth) { return @{ Model = 'contenu'; Drive = 'A'; Family = 'std'; Head = 0; Date = $date; K = $k; Etat = 'mesure'; Method = $meth; Brand = 'X'; ContentCalc = $script:ContentCalc; Calc = $script:CalibCalc } }
$script:ContentMeasures = @((New-K3Rec '03/03/2026 10:00' 1.12 'marge'), (New-K3Rec '04/03/2026 10:00' 0.71 'asym'), (New-K3Rec '04/03/2026 11:00' 1.15 'marge'))
$k3a = Get-DriveK 'A' 'std' 0 'X'
$script:ContentMeasures = @((New-K3Rec '03/03/2026 10:00' 1.12 'marge'), (New-K3Rec '04/03/2026 11:00' 0.90 'marge'))
$k3b = Get-DriveK 'A' 'std' 0 'X'
Chk 'K3' ($k3a.K -eq 0.71 -and $k3a.N -eq 1 -and $k3a.Src -eq 'lecteur' -and [math]::Abs($k3b.K - 1.01) -lt 1e-9 -and $k3b.N -eq 2) "mesures marge 1,12 et 1,15 et asymetrie 0,71 : k memorise $($k3a.K) ($($k3a.N) mesure, et non la mediane 1,12 des trois) ; marge seule 1,12 et 0,90 : $($k3b.K) ($($k3b.N) mesures)"
# K4 (12.11 rc7, R16) : pente de l asymetrie relue memorisee (SRel de Get-DriveK, gain de l asymetrie attendue du controle
# d une ecriture pour un lecteur cible) : mediane des pentes des mesures retenues dont l asymetrie a decide ; aucune pour une
# mesure par la marge, une pente absente (mesure d avant la rc6 : NaN a la lecture de la configuration) ou sans mesure
function New-K4Rec([string]$date, [double]$k, [string]$meth, $s) { $r = New-K3Rec $date $k $meth; if ($null -ne $s) { $r.SRelAsym = [double]$s }; return $r }
$script:ContentMeasures = @((New-K4Rec '01/03/2026 10:00' 0.70 'asym' 0.935), (New-K4Rec '02/03/2026 10:00' 0.72 'asym' 0.815), (New-K4Rec '03/03/2026 10:00' 0.74 'asym' 0.875), (New-K4Rec '03/03/2026 11:00' 1.10 'marge' 1.40))
$k4a = Get-DriveK 'A' 'std' 0 'X'
$script:ContentMeasures = @((New-K4Rec '01/03/2026 10:00' 0.70 'asym' ([double]::NaN)), (New-K4Rec '02/03/2026 10:00' 0.72 'asym' 0.80))
$k4b = Get-DriveK 'A' 'std' 0 'X'
$script:ContentMeasures = @((New-K4Rec '01/03/2026 10:00' 1.12 'marge' 0.80))
$k4c = Get-DriveK 'A' 'std' 0 'X'
$script:ContentMeasures = @((New-K4Rec '01/03/2026 10:00' 0.70 'asym' ([double]::NaN)))
$k4d = Get-DriveK 'A' 'std' 0 'X'
$script:ContentMeasures = @(); $k4e = Get-DriveK 'A' 'std' 0 'X'
Chk 'K4' ([math]::Abs([double]$k4a.SRel - 0.875) -lt 1e-9 -and [math]::Abs([double]$k4b.SRel - 0.80) -lt 1e-9 -and $null -eq $k4c.SRel -and $null -eq $k4d.SRel -and $null -eq $k4e.SRel -and $k4e.ContainsKey('SRel')) "pentes fictives 0,935, 0,815 et 0,875 par l asymetrie (et une mesure par la marge) : SRel $($k4a.SRel) (mediane 0,875) ; une pente absente sur deux : $($k4b.SRel) ; marge seule, pente absente, aucune mesure : aucune"

'--- K5 a K7 : facteur d une tete non mesuree repris de la tete mesuree de la meme disquette (12.13)'
function New-K5Pair([string]$date, [double]$k0, [double]$k1, [string]$meth = 'asym', [string]$brand = 'X', [string]$drive = 'A', [string]$fam = 'std') {
    return @(foreach ($h5 in 0, 1) { @{ Model = 'contenu'; Drive = $drive; Family = $fam; Head = $h5; Date = $date; Image = 'img.adf'; K = $(if ($h5 -eq 0) { $k0 } else { $k1 }); Etat = 'mesure'; Method = $meth; Brand = $brand; ContentCalc = $script:ContentCalc; Calc = $script:CalibCalc } })
}
function Test-K5Near($a, [double]$b) { return ($null -ne $a -and [math]::Abs([double]$a - $b) -lt 1e-9) }
# K5 : rapport habituel entre les tetes (Get-DriveHeadRatio) : mediane des 5 dernieres mesures a deux tetes mesurees,
# toutes marques ; la plus ancienne (rapport 2) hors des 5 ; tete 1 : rapports inverses ; moins de 3 mesures : 1
$k5base = @(New-K5Pair '01/03/2026 10:00' 2.00 1.00; New-K5Pair '02/03/2026 10:00' 1.10 1.00 'asym' 'Y'; New-K5Pair '03/03/2026 10:00' 1.00 1.00; New-K5Pair '04/03/2026 10:00' 1.20 1.00 'asym' 'Z'; New-K5Pair '05/03/2026 10:00' 0.90 1.00; New-K5Pair '06/03/2026 10:00' 1.08 1.00)
$script:ContentMeasures = $k5base
$k5a0 = Get-DriveHeadRatio 'A' 'std' 0; $k5a1 = Get-DriveHeadRatio 'A' 'std' 1
$script:ContentMeasures = @(New-K5Pair '05/03/2026 10:00' 0.90 1.00; New-K5Pair '06/03/2026 10:00' 1.08 1.00)
$k5b = Get-DriveHeadRatio 'A' 'std' 0
# Ecartes : mesure par la marge (des mesures par l asymetrie existent), autre lecteur, autre famille, autre calcul, tete
# seule, tete a l etat 'plate', k nul
$k5old = @(New-K5Pair '07/03/2026 13:00' 3.00 1.00); foreach ($k5r in $k5old) { $k5r.ContentCalc = '12.9' }
$k5flat = @(New-K5Pair '07/03/2026 14:00' 3.00 1.00); $k5flat[1].Etat = 'plate'
$k5zero = @(New-K5Pair '07/03/2026 15:00' 3.00 0.00)
$k5one = @(New-K5Pair '07/03/2026 16:00' 3.00 1.00)[0]
$script:ContentMeasures = @($k5base; New-K5Pair '07/03/2026 10:00' 3.00 1.00 'marge'; New-K5Pair '07/03/2026 11:00' 3.00 1.00 'asym' 'X' 'B'; New-K5Pair '07/03/2026 12:00' 3.00 1.00 'asym' 'X' 'A' 'long'; $k5old; $k5flat; $k5zero; $k5one)
$k5c = Get-DriveHeadRatio 'A' 'std' 0
$k5cRs = (@($k5c.Rs) | ForEach-Object { ([double]$_).ToString('0.00', [Globalization.CultureInfo]::InvariantCulture) }) -join ' '
$script:ContentMeasures = @(New-K5Pair '01/03/2026 10:00' 1.30 1.00 'marge'; New-K5Pair '02/03/2026 10:00' 1.30 1.00 'marge'; New-K5Pair '03/03/2026 10:00' 1.30 1.00 'marge')
$k5d = Get-DriveHeadRatio 'A' 'std' 0
$script:ContentMeasures = @(New-K5Pair '01/03/2026 10:00' 2.00 1.00; New-K5Pair '02/03/2026 10:00' 2.00 1.00; New-K5Pair '03/03/2026 10:00' 2.00 1.00)
$k5e0 = Get-DriveHeadRatio 'A' 'std' 0; $k5e1 = Get-DriveHeadRatio 'A' 'std' 1
Chk 'K5' ((Test-K5Near $k5a0.R 1.08) -and $k5a0.N -eq 5 -and (Test-K5Near $k5a1.R (1 / 1.08)) -and (Test-K5Near $k5b.R 1.0) -and $k5b.N -eq 2 -and (Test-K5Near $k5c.R 1.08) -and $k5c.N -eq 5 -and $k5cRs -ceq '1.08 0.90 1.20 1.00 1.10' -and (Test-K5Near $k5d.R 1.3) -and $k5d.N -eq 3 -and (Test-K5Near $k5e0.R 1.5) -and (Test-K5Near $k5e1.R (1 / 1.5)) -and $script:ContentHeadRatioN -eq 5 -and $script:ContentHeadRatioMin -eq 3 -and $script:ContentHeadRatioMax -eq 1.5) "rapport habituel k tete 0 / k tete 1 : 6 mesures a deux tetes (2 ; 1,10 ; 1 ; 1,20 ; 0,90 ; 1,08), mediane des 5 dernieres $($k5a0.R) ($($k5a0.N) mesures), tete 1 $($k5a1.R) ; 2 mesures : $($k5b.R) ; marge, autre lecteur, autre famille, autre calcul, tete seule, etat plate, k nul ecartes : $($k5c.R) ($($k5c.N) : $k5cRs) ; marge seule (3 x 1,30) : $($k5d.R) ; rapport 2 borne a $($k5e0.R) et $($k5e1.R)"
# K6 : Get-ContentOtherHead : une tete mesuree, l autre non (memoire de la marque ou 1) : k = k de l autre tete x rapport ;
# rien quand les deux tetes sont mesurees ou qu aucune ne l est, ni pour un facteur de l autre tete nul ou non fini ;
# borne du facteur ; sans memoire du rapport : facteur de l autre tete tel quel
$script:ContentMeasures = $k5base
$k6a = Get-ContentOtherHead @{ 0 = @{ K = 0.79; Src = 'lecteur' }; 1 = @{ K = 1.72; Src = 'mesure' } } 'A' 'std' 2.0
$k6b = Get-ContentOtherHead @{ 0 = @{ K = 0.80; Src = 'mesure' }; 1 = @{ K = 1.0; Src = 'defaut' } } 'A' 'std' 2.0
$k6c = Get-ContentOtherHead @{ 0 = @{ K = 0.80; Src = 'mesure' }; 1 = @{ K = 0.9; Src = 'mesure' } } 'A' 'std' 2.0
$k6d = Get-ContentOtherHead @{ 0 = @{ K = 0.80; Src = 'lecteur' }; 1 = @{ K = 1.0; Src = 'defaut' } } 'A' 'std' 2.0
$k6e = Get-ContentOtherHead @{ 0 = @{ K = 0.79; Src = 'lecteur' }; 1 = @{ K = [double]::NaN; Src = 'mesure' } } 'A' 'std' 2.0
$k6f = Get-ContentOtherHead @{ 0 = @{ K = 0.79; Src = 'lecteur' }; 1 = @{ K = 0.0; Src = 'mesure' } } 'A' 'std' 2.0
$k6g = Get-ContentOtherHead @{ 0 = @{ K = 0.79; Src = 'lecteur' }; 1 = @{ K = 1.95; Src = 'mesure' } } 'A' 'std' 2.0
$script:ContentMeasures = @()
$k6h = Get-ContentOtherHead @{ 0 = @{ K = 0.79; Src = 'lecteur' }; 1 = @{ K = 1.72; Src = 'mesure' } } 'A' 'std' 2.0
$k6ok = ($k6a.Count -eq 1 -and (Test-K5Near $k6a[0].K (1.72 * 1.08)) -and $k6a[0].From -eq 1 -and (Test-K5Near $k6a[0].KFrom 1.72) -and (Test-K5Near $k6a[0].R 1.08) -and $k6a[0].N -eq 5 -and -not $k6a[0].Cap)
$k6ok = ($k6ok -and $k6b.Count -eq 1 -and (Test-K5Near $k6b[1].K (0.80 / 1.08)) -and $k6b[1].From -eq 0 -and $k6c.Count -eq 0 -and $k6d.Count -eq 0 -and $k6e.Count -eq 0 -and $k6f.Count -eq 0)
$k6ok = ($k6ok -and (Test-K5Near $k6g[0].K 2.0) -and $k6g[0].Cap -eq $true -and $k6h.Count -eq 1 -and (Test-K5Near $k6h[0].K 1.72) -and (Test-K5Near $k6h[0].R 1.0) -and $k6h[0].N -eq 0)
Chk 'K6' $k6ok "tete 0 non mesuree (marque 0,79), tete 1 mesuree 1,72, rapport 1,08 : k $(if ($k6a.Count) { $k6a[0].K }) ; tete 1 non mesuree, tete 0 mesuree 0,80 : $(if ($k6b.Count) { $k6b[1].K }) ; deux tetes mesurees, aucune, autre tete NaN ou nulle : $($k6c.Count + $k6d.Count + $k6e.Count + $k6f.Count) reprise ; 1,95 x 1,08 borne a $(if ($k6g.Count) { $k6g[0].K }) ; sans memoire du rapport : $(if ($k6h.Count) { $k6h[0].K })"
# K7 : texte du journal (Get-ContentOtherHeadText)
$k7a = Get-ContentOtherHeadText $k6a[0]; $k7g = Get-ContentOtherHeadText $k6g[0]; $k7h = Get-ContentOtherHeadText $k6h[0]
$k7ok = ($k7a -ceq 'k 1,86 = k 1,72 mesuré sur la tête 1 de cette disquette × 1,08, rapport habituel entre les têtes de ce lecteur (médiane de 5 mesures)' -and $k7g -ceq 'k 2,11 = k 1,95 mesuré sur la tête 1 de cette disquette × 1,08, rapport habituel entre les têtes de ce lecteur (médiane de 5 mesures), ramené à la borne 2,00 du facteur' -and $k7h -ceq 'k 1,72 mesuré sur la tête 1 de cette disquette, rapport entre les têtes de ce lecteur pas encore connu')
Chk 'K7' $k7ok "textes : « $k7a » ; « $k7g » ; « $k7h »"
$script:ContentMeasures = @()
# K8 (12.13) : pente gardee pour le gain du controle (Test-ContentAsymGainSlope) : disquette a faible reponse (0,25 x
# 2/cellule : facteur non determine, pente gardee) ; sous 0,15, au-dessus de 1,5, t sous 10, trop peu de cylindres, pente
# negative, non finie ou absente : non
$k8a = Get-ContentAsymFit (New-AsRows 0.75 0.25 0.0005 $lv3)
$k8b = Get-ContentAsymFit (New-AsRows 0.75 0.10 0.0005 $lv3)
function New-K8Fit([double]$srel, [double]$ts, [int]$ncyl, [double]$s = 1e-4) { return @{ Det = $false; Why = 'pente'; S = $s; SRel = $srel; TS = $ts; NCyl = $ncyl } }
$k8Yes = @((Test-ContentAsymGainSlope $k8a), (Test-ContentAsymGainSlope $p1), (Test-ContentAsymGainSlope (New-K8Fit 0.15 10 24)), (Test-ContentAsymGainSlope (New-K8Fit 1.5 50 40)))
$k8No = @((Test-ContentAsymGainSlope $k8b), (Test-ContentAsymGainSlope $n2a), (Test-ContentAsymGainSlope $n2c), (Test-ContentAsymGainSlope $n1), (Test-ContentAsymGainSlope $null),
          (Test-ContentAsymGainSlope (New-K8Fit 0.149 50 40)), (Test-ContentAsymGainSlope (New-K8Fit 1.51 50 40)), (Test-ContentAsymGainSlope (New-K8Fit 0.25 9.9 40)), (Test-ContentAsymGainSlope (New-K8Fit 0.25 50 23)),
          (Test-ContentAsymGainSlope (New-K8Fit 0.25 50 40 -1e-4)), (Test-ContentAsymGainSlope (New-K8Fit ([double]::NaN) 50 40)), (Test-ContentAsymGainSlope (New-K8Fit 0.25 ([double]::NaN) 40)))
Chk 'K8' (-not $k8a.Det -and $k8a.Why -eq 'pente' -and [math]::Abs($k8a.SRel - 0.25) -lt 0.02 -and @($k8Yes | Where-Object { $_ -ne $true }).Count -eq 0 -and @($k8No | Where-Object { $_ -ne $false }).Count -eq 0 -and $script:ContentAsymGainSRelMin -eq 0.15) "pente 0,25 x 2/cellule : facteur $($k8a.Why), pente $([math]::Round($k8a.SRel, 2)) gardee pour le gain ; gardees : $(($k8Yes | ForEach-Object { [int][bool]$_ }) -join '') (faible reponse, facteur determine, bornes 0,15 et 1,5) ; refusees : $(($k8No | ForEach-Object { [int][bool]$_ }) -join '') (0,10, negative, 2,0, trop peu de cylindres, absente, 0,149, 1,51, t 9,9, 23 cylindres, s negatif, pente NaN, t NaN)"

'--- Q : bilan compile d une passe de la mesure sur l image (12.12 finale, vitesse)'
#  Q1  ScpStats.ContentTracks contre Get-ContentTrackStats et Get-ContentTrackAsym, piste par piste, champs au bit pres
#      (Mfix, ZFrac, T, A, Cell en doubles ; N, Z, NRev, It ; cellules, intervalles et horloge de chaque tour) ; jeu qui
#      passe par chaque branche : horloge de l image et horloge des 2T, marge nulle suffisante, dichotomie, tour trop
#      court, tour vide, piste d un seul tour, piste absente ;
#  Q2  Get-ContentPassStats compilee contre la meme avec -Ps, sur un vrai fichier SCP ecrit par le test (plan sur les deux
#      tetes, cylindre saute, piste absente du fichier) : memes lectures, dans le meme ordre, memes types de tableaux ;
#  Q3  sans type compile : la boucle de toujours, memes lectures ;
#  Q4  un tour d une piste a 1 tour, sans intervalle : NRev 0 et asymetrie NaN des deux cotes
# Generateur a graine fixe : classes 2 / 3 / 4 (50 / 35 / 15 %), gigue uniforme, intervalles multiples de 25 ns (resolution
# du SCP ecrit)
$prnd = New-Object System.Random 4242
function New-PRev([int]$n, [double]$cell, [int]$jit, [double]$oocFrac = 0.0) {
    $f = New-Object 'int[]' $n; [double]$t = 0
    for ($i = 0; $i -lt $n; $i++) {
        $u = $prnd.NextDouble(); $k = if ($u -lt 0.50) { 2 } elseif ($u -lt 0.85) { 3 } else { 4 }
        if ($oocFrac -gt 0 -and $prnd.NextDouble() -lt $oocFrac) { $k = 6 }
        $v = [int]($k * $cell) + $prnd.Next(-$jit, $jit + 1); $v = 25 * [int][math]::Round($v / 25.0); if ($v -lt 25) { $v = 25 }
        $f[$i] = $v; $t += $v
    }
    return @{ Flux = $f; DurNs = $t }
}
function New-PRangs {
    # 1 999 intervalles au centre de leur classe et 4 ecartes de 700, 675, 650 et 625 ns : marges distinctes au bas du
    # classement, le quantile (rang 3 sur 2 003) donne une marge que le rang 4 ne donne pas
    $seq = @(4000, 6000, 4000, 8000, 6000); $f = New-Object 'int[]' 2003; [double]$t = 0
    for ($i = 0; $i -lt 1999; $i++) { $f[$i] = $seq[$i % 5] }
    $f[1999] = 6700; $f[2000] = 6675; $f[2001] = 6650; $f[2002] = 6625
    foreach ($v in $f) { $t += $v }
    return @{ Flux = $f; DurNs = $t }
}
$ptr = [ordered]@{
    'image'     = @((New-PRev 3000 2000 120), (New-PRev 3000 2000 120), (New-PRev 3000 2000 120))
    'deux-T'    = @((New-PRev 3000 1880 150), (New-PRev 3000 1880 150))
    'hors-cl'   = @((New-PRev 3000 2000 60 0.02), (New-PRev 3000 2000 60 0.02))
    'serree'    = @((New-PRev 3000 2000 20), (New-PRev 3000 2000 20), (New-PRev 3000 2000 20))
    'courte'    = @(@{ Flux = [int[]]@(4000, 6000); DurNs = 10000.0 }, (New-PRev 2000 2000 100))
    'un-tour'   = @((New-PRev 2500 2000 100))
    'vide'      = @(@{ Flux = [int[]]@(); DurNs = 1.0 })
    'rangs'     = @((New-PRangs))
}
$ncP = 3000 * 2.85                                       # cellules de l image : 3 000 intervalles de 2,85 cellules en moyenne
function Get-PBits([double]$x) { return [BitConverter]::DoubleToInt64Bits($x) }
function Get-PDiff($ps, $pa, $x, $ca) {
    if ($ps.NRev -ne $x.NRev -or $ps.N -ne $x.N -or $ps.Z -ne $x.Z -or $ps.It -ne $x.It) { return 'comptes' }
    if ((Get-PBits $ps.Mfix) -ne (Get-PBits $x.Mfix) -or (Get-PBits $ps.ZFrac) -ne (Get-PBits $x.ZFrac) -or (Get-PBits $ps.T) -ne (Get-PBits $x.T)) { return 'doubles' }
    if ((@($ps.Cells) -join ',') -cne (@($x.Cells) -join ',') -or (@($ps.Flux) -join ',') -cne (@($x.Flux) -join ',') -or (@($ps.T0Src) -join ',') -cne (@($x.T0Src) -join ',')) { return 'tableaux' }
    if ((Get-PBits $pa.A) -ne (Get-PBits $ca.A) -or (Get-PBits $pa.Cell) -ne (Get-PBits $ca.Cell)) { return 'asymetrie' }
    return ''
}
$names = @($ptr.Keys) + @('absente')
$fl = New-Object 'int[][][]' $names.Count; $du = New-Object 'double[][]' $names.Count
for ($i = 0; $i -lt $ptr.Count; $i++) {
    $rl = @($ptr[$i]); $a = New-Object 'int[][]' $rl.Count; $b = New-Object 'double[]' $rl.Count
    for ($j = 0; $j -lt $rl.Count; $j++) { $a[$j] = [int[]]$rl[$j].Flux; $b[$j] = [double]$rl[$j].DurNs }
    $fl[$i] = $a; $du[$i] = $b
}
$csP = [ScpStats]::ContentTracks($fl, $du, 25, [int]$ncP)
$p1 = [ordered]@{}; $seen = @{ duree = 0; mediane = 0; zero = 0; dicho = 0; nrev0 = 0 }
for ($i = 0; $i -lt $names.Count; $i++) {
    $tr = if ($i -lt $ptr.Count) { @($ptr[$i]) } else { $null }
    $ps = Get-ContentTrackStats $tr 25 ([int]$ncP); $pa = Get-ContentTrackAsym $tr
    $x = $csP[$i]; $ca = Get-ContentAsymOfRevs @($x.Revs)
    $d = Get-PDiff $ps $pa $x $ca
    $p1[$names[$i]] = $(if ($d) { $d } else { 'identique' })
    foreach ($s in @($x.T0Src)) { $seen[$s]++ }
    if ($x.NRev -gt 0 -and [double]$x.Mfix -eq 0) { $seen.zero++ }
    if ([int]$x.It -gt 0) { $seen.dicho++ }
    if ($x.NRev -eq 0) { $seen.nrev0++ }
}
$p1Bad = @($p1.Keys | Where-Object { $p1[$_] -cne 'identique' })
Chk 'Q1' ($p1Bad.Count -eq 0 -and $seen.duree -gt 0 -and $seen.mediane -gt 0 -and $seen.zero -gt 0 -and $seen.dicho -gt 0 -and $seen.nrev0 -ge 2) "pistes $(@($p1.Keys | ForEach-Object { "$_ : $($p1[$_])" }) -join ', ') ; branches : horloge de l image $($seen.duree) tour(s), des 2T $($seen.mediane), marge nulle $($seen.zero), dichotomie $($seen.dicho), sans tour exploitable $($seen.nrev0)"
# Vrai fichier SCP : pistes 0.0 (image), 0.1 (deux-T), 1.0 (hors-cl), 1.1 (serree), 2.0 (courte), 2.1 (un-tour) ; tete 0
# cylindre 3 absent du fichier, cylindre 1 de la tete 1 saute
function Write-PScp([string]$path, $tracks, [int]$revs) {
    $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 0x53; $hd[1] = 0x43; $hd[2] = 0x50; $hd[5] = [byte]$revs; $hd[8] = 0x03
    $bw.Write($hd); $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $offs[[int]$tn] = [int]$ms.Position; $list = @($tracks[$tn])
        $bw.Write([byte[]]@(0x54, 0x52, 0x4B, [byte]$tn)); [int]$doff = 4 + 12 * $revs
        for ($r = 0; $r -lt $revs; $r++) { $rv = $list[[math]::Min($r, $list.Count - 1)]; $f = [int[]]$rv.Flux; $bw.Write([uint32][math]::Round([double]$rv.DurNs / 25)); $bw.Write([uint32]$f.Length); $bw.Write([uint32]$doff); $doff += 2 * $f.Length }
        for ($r = 0; $r -lt $revs; $r++) {
            $rv = $list[[math]::Min($r, $list.Count - 1)]; $f = [int[]]$rv.Flux; $b = New-Object 'byte[]' (2 * $f.Length)
            for ($i = 0; $i -lt $f.Length; $i++) { $v = [int]($f[$i] / 25); $b[2 * $i] = [byte]($v -shr 8); $b[2 * $i + 1] = [byte]($v -band 255) }
            $bw.Write($b)
        }
    }
    $bw.Flush(); $d = $ms.ToArray(); $bw.Dispose()
    foreach ($tn in @($offs.Keys)) { [array]::Copy([BitConverter]::GetBytes([uint32]$offs[$tn]), 0, $d, 16 + 4 * $tn, 4) }
    [System.IO.File]::WriteAllBytes($path, $d)
}
$scpP = Join-Path $here 'passe-p1.scp'
Write-PScp $scpP @{ 0 = $ptr['image']; 1 = $ptr['deux-T']; 2 = $ptr['hors-cl']; 3 = $ptr['serree']; 4 = $ptr['courte']; 5 = $ptr['un-tour'] } 3
$ctP = @{ Ncell0 = [int]$ncP; Skip = @{ '1|1|1' = $true }
          Plan = @{ Pass = @{ 1 = @{ H = @{ 0 = @{ Cyls = @(0, 1, 2, 3); K = @{ 0 = 1.0; 1 = 0.6; 2 = 0.25; 3 = 1.0 }; W = @{ 0 = 40; 1 = 24; 2 = 10; 3 = 40 } }
                                            1 = @{ Cyls = @(0, 1, 2); K = @{ 0 = 1.0; 1 = 0.6; 2 = 0.25 }; W = @{ 0 = 44; 1 = 26; 2 = 11 } } } } } } }
$rC = @(Get-ContentPassStats $scpP $ctP 1); $rP = @(Get-ContentPassStats $scpP $ctP 1 -Ps)
$p2 = @(); $keys = @('C', 'H', 'P', 'K', 'W', 'NRev', 'Mfix', 'N', 'Z', 'ZFrac', 'A', 'Cell')
for ($i = 0; $i -lt [math]::Max($rC.Count, $rP.Count); $i++) {
    if ($i -ge $rC.Count -or $i -ge $rP.Count) { $p2 += "lecture $i absente"; continue }
    foreach ($k in $keys) { if ((Get-PBits ([double]$rC[$i][$k])) -ne (Get-PBits ([double]$rP[$i][$k]))) { $p2 += "$($rC[$i].C).$($rC[$i].H) $k" } }
    if ((@($rC[$i].Cells) -join ',') -cne (@($rP[$i].Cells) -join ',') -or (@($rC[$i].Flux) -join ',') -cne (@($rP[$i].Flux) -join ',')) { $p2 += "$($rC[$i].C).$($rC[$i].H) tableaux" }
    if ($rC[$i].Cells.GetType().FullName -cne $rP[$i].Cells.GetType().FullName -or $rC[$i].Flux.GetType().FullName -cne $rP[$i].Flux.GetType().FullName) { $p2 += "$($rC[$i].C).$($rC[$i].H) types" }
}
$ordre = (@($rC | ForEach-Object { "$($_.C).$($_.H)" }) -join ' ')
Chk 'Q2' ($p2.Count -eq 0 -and $rC.Count -eq 6 -and $ordre -ceq '0.0 1.0 2.0 3.0 0.1 2.1' -and $rC[3].NRev -eq 0 -and $rC[0].NRev -eq 3) "vrai SCP, plan sur les deux tetes, 1.1 saute, 3.0 absente : $($rC.Count) lectures ($ordre), compilee contre -Ps : $(if ($p2.Count) { $p2 -join ', ' } else { 'identiques au bit pres' })"
$script:ScpStatsOk = $false; $rN = @(Get-ContentPassStats $scpP $ctP 1); $script:ScpStatsOk = $true
$p3 = @(for ($i = 0; $i -lt $rN.Count; $i++) { foreach ($k in 'NRev', 'Mfix', 'N', 'Z') { if ((Get-PBits ([double]$rN[$i][$k])) -ne (Get-PBits ([double]$rP[$i][$k]))) { "$i $k" } } })
Chk 'Q3' ($rN.Count -eq $rP.Count -and $p3.Count -eq 0 -and [double]::IsNaN([double]$rN[0].A)) "sans type compile : boucle de toujours, $($rN.Count) lectures, marges identiques, asymetrie NaN (analyse compilee absente)"
$v4a = $csP[[array]::IndexOf($names, 'vide')]; $v4b = Get-ContentTrackStats @($ptr['vide']) 25 ([int]$ncP)
Chk 'Q4' ($v4a.NRev -eq 0 -and [double]::IsNaN($v4a.Mfix) -and $v4b.NRev -eq 0 -and [double]::IsNaN((Get-ContentAsymOfRevs @($v4a.Revs)).A) -and [double]::IsNaN((Get-ContentTrackAsym @($ptr['vide'])).A)) "piste d un tour sans intervalle : NRev 0, Mfix NaN, asymetrie NaN des deux cotes"

# Z (12.13) : « Optimums par zone » du journal de la mesure : facteur et incertitude de chaque zone, zone non determinee
'--- G : gain structurel de l asymetrie et asymetrie ramenee a celle d une piste de donnees (12.13 rc2)'
# Tours factices, cellule de 2000 ns : suite periodique d intervalles de 2, 3, 4 ou 5 cellules (9 : 2,5 cellules, hors
# classe), 3T et 4T allonges de d ns. Gs = (a3 + a4 + 3,5 x b2) / 2 : a3 (a4) nombre moyen de voisins de 2 cellules d un
# 3T (4T), b2 nombre moyen de voisins longs d un 2T, comptes a la main sur la periode
function New-GsFlux([int[]]$period, [int]$n = 3000, [int]$d = 0) {
    $f = New-Object int[] $n
    for ($i = 0; $i -lt $n; $i++) { $f[$i] = switch ($period[$i % $period.Count]) { 2 { 4000 } 3 { 6000 + $d } 4 { 8000 + $d } 5 { 10000 } 9 { 5000 } } }
    return ,$f
}
function Get-Gs([int[]]$f) { return [double]([ScpStats]::Analyze($f, 200000000.0)).Gs }
$gsData = [int[]]@(2, 2, 3, 4)                                 # a3 = a4 = b2 = 1 : 2,75 (modele ideal)
$gsSeq = [int[]]@(2, 3, 2, 4, 2, 2, 3, 4, 2, 3)                # a3 = 5/3, a4 = 3/2, b2 = 8/5 : 4,383
$gsMark = [int[]]@(2, 5, 2, 3, 4, 3, 4)                        # a3 = a4 = 1/2, b2 = 2 (le 5T compte comme voisin long) : 4,0
$gsEmpty = [int[]](@(1..96 | ForEach-Object { 2 }) + @(4, 3, 4, 3))   # a3 = a4 = 1/2, b2 = 2/96 ; 30 periodes, bords : 0,5316
$gsRun = [int[]](@(1..200 | ForEach-Object { 2 }) + @(1..20 | ForEach-Object { 4; 3 }))   # a3 = a4 = 1/20, b2 = 2/200 ; 10 periodes, bords : 0,0642
$g1 = @((Get-Gs (New-GsFlux $gsData)), (Get-Gs (New-GsFlux $gsSeq)), (Get-Gs (New-GsFlux $gsMark 3003)), (Get-Gs (New-GsFlux $gsEmpty)), (Get-Gs (New-GsFlux $gsRun 2400)))
Chk 'G1' ([math]::Abs($g1[0] - 2.75) -lt 0.005 -and [math]::Abs($g1[1] - 4.3833) -lt 0.01 -and [math]::Abs($g1[2] - 4.0) -lt 0.01 -and [math]::Abs($g1[3] - 0.5316) -lt 0.001 -and [math]::Abs($g1[4] - 0.0642) -lt 0.001) "gain structurel : donnees 2-2-3-4 $([math]::Round($g1[0], 4)) (2,75) ; suite des cas T $([math]::Round($g1[1], 4)) (4,383) ; marqueur de 5 cellules voisin long $([math]::Round($g1[2], 4)) (4,0) ; piste presque vide $([math]::Round($g1[3], 4)) (0,5316) ; suite de 4T-3T $([math]::Round($g1[4], 4)) (0,0642)"
# G2 : 30 intervalles de 3 et de 4 cellules aux deux voisins classes, pas moins (29 : non mesure, rapports gardes) ;
# intervalle au voisin hors classe ecarte du compte (une periode sur deux : 2,75 garde, 2,5 s il etait compte) ; chaque
# seuil a part : 30 intervalles de 4 cellules et 29 de 3, ou l inverse : non mesure ; 49 intervalles de 2 cellules parmi
# des 4T et des 3T alternes : non mesure, 50 : mesure (a3 = 100 / 1499, a4 = 0, b2 = 2 : 3,533)
function New-GsSparse2([int]$k4, [int]$k3) { $f = New-Object int[] 3000; for ($i = 0; $i -lt 3000; $i++) { $f[$i] = 4000 }; for ($j = 0; $j -lt $k4; $j++) { $f[50 + 90 * $j] = 8000 }; for ($j = 0; $j -lt $k3; $j++) { $f[51 + 90 * $j] = 6000 }; return ,$f }
function New-GsFew([int]$n2) { $f = New-Object int[] 3000; for ($i = 0; $i -lt 3000; $i++) { $f[$i] = $(if ($i % 2) { 6000 } else { 8000 }) }; for ($j = 0; $j -lt $n2; $j++) { $f[100 + 20 * $j] = 4000 }; return ,$f }
$g2s = @((Get-Gs (New-GsSparse2 30 29)), (Get-Gs (New-GsSparse2 29 30)), (Get-Gs (New-GsSparse2 30 30)), (Get-Gs (New-GsFew 49)), (Get-Gs (New-GsFew 50)))
Chk 'G2b' ([double]::IsNaN($g2s[0]) -and [double]::IsNaN($g2s[1]) -and [math]::Abs($g2s[2] - 1.0357) -lt 0.001 -and [double]::IsNaN($g2s[3]) -and [math]::Abs($g2s[4] - 3.533) -lt 0.005) "30 de 4 cellules et 29 de 3 : $($g2s[0]) ; 29 et 30 : $($g2s[1]) ; 30 et 30 : $([math]::Round($g2s[2], 4)) (1,0357) ; 49 intervalles de 2 cellules : $($g2s[3]) ; 50 : $([math]::Round($g2s[4], 4)) (3,533)"
function New-GsSparse([int]$k) { $f = New-Object int[] 3000; for ($i = 0; $i -lt 3000; $i++) { $f[$i] = 4000 }; for ($j = 0; $j -lt $k; $j++) { $f[50 + 90 * $j] = 8000; $f[51 + 90 * $j] = 6000 }; return ,$f }
$g2a = [ScpStats]::Analyze((New-GsSparse 30), 200000000.0); $g2b = [ScpStats]::Analyze((New-GsSparse 29), 200000000.0)
$g2x = Get-Gs (New-GsFlux ([int[]]@(2, 2, 3, 4, 2, 9, 3, 4)))
Chk 'G2' ([math]::Abs([double]$g2a.Gs - 1.0357) -lt 0.001 -and [double]::IsNaN([double]$g2b.Gs) -and [math]::Abs([double]$g2b.R3 - 1.5) -lt 1e-9 -and [math]::Abs([double]$g2b.R4 - 2.0) -lt 1e-9 -and [ScpStats]::GsMinN -eq 30 -and [math]::Abs($g2x - 2.75) -lt 0.005) "30 intervalles de 3 et de 4 cellules : $([math]::Round([double]$g2a.Gs, 4)) (1,0357) ; 29 : $($g2b.Gs), rapports 3T/2T $($g2b.R3) et 4T/2T $($g2b.R4) gardes ; voisin hors classe ecarte : $([math]::Round($g2x, 4)) (2,75 ; 2,5 s il comptait)"
# G2c : le seuil de 50 porte sur les intervalles de 2 cellules aux deux voisins classes : 60 intervalles de 2 cellules
# dont 11 au voisin hors classe (9 cellules) : 49 comptes, non mesure ; dont 10 : 50 comptes, mesure
function New-GsFewX([int]$n2, [int]$nx) { $f = New-GsFew $n2; for ($j = 0; $j -lt $nx; $j++) { $f[101 + 20 * $j] = 18000 }; return ,$f }
$g2t = @((Get-Gs (New-GsFewX 60 11)), (Get-Gs (New-GsFewX 60 10)))
Chk 'G2c' ([double]::IsNaN($g2t[0]) -and -not [double]::IsNaN($g2t[1]) -and $g2t[1] -gt 3.0) "60 intervalles de 2 cellules dont 11 au voisin hors classe : $($g2t[0]) (NaN) ; dont 10 : $([math]::Round($g2t[1], 4)) (mesure, plus de 3)"
# G3 : Get-TrackMetrics : moyenne des tours qui portent le gain ; tour sans gain mesure hors de la moyenne ; aucun : NaN
$g3rD = [ScpStats]::Analyze((New-GsFlux $gsData), 200000000.0); $g3rE = [ScpStats]::Analyze((New-GsFlux $gsEmpty), 200000000.0)
$g3a = [double](Get-TrackMetrics @($g3rD, $g3rE)).Gs; $g3b = [double](Get-TrackMetrics @($g3rD, $g2b)).Gs; $g3c = [double](Get-TrackMetrics @($g2b, $g2b)).Gs
Chk 'G3' ([math]::Abs($g3a - ($g1[0] + $g1[3]) / 2) -lt 1e-9 -and [math]::Abs($g3b - $g1[0]) -lt 1e-9 -and [double]::IsNaN($g3c)) "gain de la piste : moyenne de deux tours $([math]::Round($g3a, 4)) ; tour sans gain mesure hors de la moyenne : $([math]::Round($g3b, 4)) ; aucun tour mesure : $g3c"
# G4 : mesure sur l image : 3T et 4T relus 12 ns trop longs, A brute 0,006. Piste de donnees : 0,006 ; piste presque vide
# (part 0,5316 / 2,2) : 0,006 / 0,2416 = 0,02483 ; suite de 4T-3T (part sous le plancher de 0,2) : 0,006 / 0,2 = 0,03 ;
# tours deja analyses (Get-ContentAsymOfRevs) : meme valeur ; gain non mesure dans le seul tour de la piste (29 intervalles
# de 3 et de 4 cellules) : asymetrie non mesuree, A NaN (12.14 rc2, adapte a dessein : A brute de 0,006 jusqu a la rc1 ;
# une piste presque sans intervalle long ne dit rien de l asymetrie, Get-TrackMetrics la declare non mesuree)
$g4D = Get-ContentTrackAsym @(@{ Flux = (New-GsFlux $gsData 3000 12); DurNs = 200000000.0 })
$g4E = Get-ContentTrackAsym @(@{ Flux = (New-GsFlux $gsEmpty 3000 12); DurNs = 200000000.0 }, @{ Flux = (New-GsFlux $gsEmpty 3000 12); DurNs = 200000000.0 })
$g4R = Get-ContentTrackAsym @(@{ Flux = (New-GsFlux $gsRun 2400 12); DurNs = 200000000.0 })
$g4O = Get-ContentAsymOfRevs @([ScpStats]::Analyze((New-GsFlux $gsEmpty 3000 12), 200000000.0), [ScpStats]::Analyze((New-GsFlux $gsEmpty 3000 12), 200000000.0))
$g4sp = New-GsSparse 29; for ($i = 0; $i -lt 3000; $i++) { if ($g4sp[$i] -gt 4000) { $g4sp[$i] += 12 } }
$g4N = Get-ContentTrackAsym @(@{ Flux = $g4sp; DurNs = 200000000.0 })
$g4 = ([math]::Abs($g4D.A - 0.006) -lt 1e-9 -and [math]::Abs($g4E.A - 0.006 / (0.5316 / 2.2)) -lt 0.0001 -and [math]::Abs($g4R.A - 0.03) -lt 1e-9 -and $g4O.A -eq $g4E.A -and [double]::IsNaN([double]$g4N.A) -and [math]::Abs([double]$g4N.Cell - 2000) -lt 1e-9 -and
       [double]$script:AsymGainRef -eq 2.2 -and [double]$script:AsymGainRelMin -eq 0.2)
Chk 'G4' $g4 "A brute 0,006 : piste de donnees $([math]::Round($g4D.A, 5)) ; piste presque vide $([math]::Round($g4E.A, 5)) (0,02483), tours deja analyses $([math]::Round($g4O.A, 5)) ; part sous le plancher : $([math]::Round($g4R.A, 5)) (0,03) ; gain non mesure dans le seul tour : asymetrie non mesuree, A $($g4N.A) (NaN), cellule $($g4N.Cell) ; reference $($script:AsymGainRef), plancher $($script:AsymGainRelMin)"

'--- NM : asymetrie non mesuree d une piste presque sans intervalle de 3 ou de 4 cellules (12.14 rc2)'
# Flux fictifs, vrai ScpStats.Analyze, attendus calcules a la main. Intervalles de 2 cellules : tous de 4 000 ns (jitter 0,
# cellule 2 000 ns) ou, avec -Jit, trois de 3 980 ns pour un de 4 060 ns : moyenne 4 000 ns, variance
# (3 x 20² + 60²) / 4 = 1 200, jitter racine(1 200) = 34,641 ns, mediane 3 980 ns donc cellule 1 990 ns. Intervalles longs
# isoles parmi eux, a pas regulier : 6 160 ns (3 cellules, rapport 6 160 / 4 000 = 1,54), 8 120 ns (4 cellules, 2,03),
# 9 950 ns (5 cellules : marqueur tolere, hors des rapports), 6 550 ns (3 cellules, 1,6375). Asymetrie d une piste
# mesuree : |1,54 - 1,5| + |2,03 - 2| = 0,07, soit 2 000 x 0,07 = 140 points de score. Variables prefixees nm
function New-NmFlux([int]$n2, [int[]]$longs, [switch]$Jit) {
    $n = $n2 + $longs.Count; $f = New-Object int[] $n
    $step = [int][math]::Floor($n / ($longs.Count + 1)); $j = 0; $k = 0
    for ($i = 0; $i -lt $n; $i++) {
        if ($j -lt $longs.Count -and $i -eq ($j + 1) * $step) { $f[$i] = $longs[$j]; $j++; continue }
        $f[$i] = $(if (-not $Jit) { 4000 } elseif ($k % 4 -eq 3) { 4060 } else { 3980 }); $k++
    }
    return ,$f
}
function Get-NmRev([int[]]$f) { return [ScpStats]::Analyze($f, 200000000.0) }
function Test-NmNear($a, [double]$b, [double]$tol = 1e-9) { return ($null -ne $a -and -not [double]::IsNaN([double]$a) -and [math]::Abs([double]$a - $b) -lt $tol) }
function Test-NmNA($m, [int]$score) {
    # Piste lisible a asymetrie non mesuree : Asym 0, rapports NaN, score attendu, etat SAIN ; aucun NaN converti en entier
    return (-not $m.Bad -and $m.AsymNA -eq $true -and [double]$m.Asym -eq 0 -and [double]::IsNaN([double]$m.R3) -and [double]::IsNaN([double]$m.R4) -and [int]$m.Score -eq $score -and [int]$m.Level -eq 0)
}
function Get-NmLongs([int]$n3, [int]$n4, [int]$n5 = 0) {
    # $n3 intervalles de 3 cellules, $n4 de 4 et $n5 de 5, alternes tant qu il en reste de chaque sorte
    $l = New-Object System.Collections.Generic.List[int]
    for ($i = 0; $i -lt [math]::Max($n3, [math]::Max($n4, $n5)); $i++) { if ($i -lt $n3) { $l.Add(6160) }; if ($i -lt $n4) { $l.Add(8120) }; if ($i -lt $n5) { $l.Add(9950) } }
    return ,[int[]]$l.ToArray()
}
# NM1 : 50 000 intervalles de 2 cellules et UN de 3 cellules par tour, aucun de 4 : rapport 4T/2T NaN, jitter fini. Avant
# la rc2 : Asym et Score NaN, exception a la conversion en entier du resume. Score = jitter arrondi : 0, et 35 avec -Jit
$nmR1 = Get-NmRev (New-NmFlux 50000 ([int[]]@(6550))); $nmR1j = Get-NmRev (New-NmFlux 50000 ([int[]]@(6550)) -Jit)
$nmM1 = Get-TrackMetrics @($nmR1, $nmR1, $nmR1); $nmM1j = Get-TrackMetrics @($nmR1j, $nmR1j, $nmR1j)
$nm1a = ($nmR1.NFlux -eq 50001 -and (Test-NmNear $nmR1.R3 1.6375) -and [double]::IsNaN([double]$nmR1.R4) -and [double]$nmR1.Jitter -eq 0 -and (Test-NmNear $nmR1.Cell 2000) -and [double]::IsNaN([double]$nmR1.Gs) -and
         (Test-NmNear $nmR1j.R3 1.6375) -and [double]::IsNaN([double]$nmR1j.R4) -and (Test-NmNear $nmR1j.Jitter 34.641016 1e-5) -and (Test-NmNear $nmR1j.Cell 1990))
$nm1b = ((Test-NmNA $nmM1 0) -and (Test-NmNA $nmM1j 35) -and (Test-NmNear $nmM1j.J 34.641016 1e-5) -and (Test-NmNear $nmM1j.Cell 1990) -and [double]$nmM1j.Ooc -eq 0 -and [double]$nmM1j.Stab -eq 0 -and [double]::IsNaN([double]$nmM1j.Gs) -and $nmM1.ContainsKey('AsymNA'))
Chk 'NM1' ($nm1a -and $nm1b) "50 000 intervalles de 2 cellules et un de 3 par tour : tour au rapport 3T/2T $($nmR1.R3), 4T/2T $($nmR1.R4), jitter $([math]::Round([double]$nmR1j.Jitter, 3)) ns avec -Jit (34,641) ($nm1a) ; piste lisible, asymetrie non mesuree : AsymNA $($nmM1j.AsymNA), Asym $($nmM1j.Asym), R3 $($nmM1j.R3), R4 $($nmM1j.R4), score $($nmM1.Score) et $($nmM1j.Score) (0 et 35 : le jitter arrondi), etat $($nmM1j.Level) ($nm1b)"
# NM2 : 7 intervalles de 3 cellules et 2 de 4 par tour : rapports finis (1,54 et 2,03) mais gain structurel non mesure
# (moins de 30) : non mesuree, score 35 ; jusqu a la rc1, 35 + 140 = 175 et la piste devenait la pire d un original sain
$nmR2 = Get-NmRev (New-NmFlux 4000 (Get-NmLongs 7 2) -Jit)
$nmM2 = Get-TrackMetrics @($nmR2, $nmR2, $nmR2)
$nm2a = ($nmR2.NFlux -eq 4009 -and (Test-NmNear $nmR2.R3 1.54) -and (Test-NmNear $nmR2.R4 2.03) -and [double]::IsNaN([double]$nmR2.Gs) -and (Test-NmNear $nmR2.Jitter 34.641016 1e-5) -and [int]$nmR2.OutOfClass -eq 0)
Chk 'NM2' ($nm2a -and (Test-NmNA $nmM2 35)) "7 intervalles de 3 cellules et 2 de 4 par tour : tour aux rapports $($nmR2.R3) et $($nmR2.R4) (1,54 et 2,03), gain structurel $($nmR2.Gs) ($nm2a) ; piste : AsymNA $($nmM2.AsymNA), Asym $($nmM2.Asym), R3 $($nmM2.R3), R4 $($nmM2.R4), score $($nmM2.Score) (35 ; 175 avec l asymetrie de 0,07), etat $($nmM2.Level)"
# NM3 : seuil. 30 intervalles de 3 cellules et 30 de 4, isoles (deux voisins de 2 cellules chacun) : gain structurel
# (2 + 2 + 3,5 x 120 / 3 998) / 2 = 2,0525, piste mesuree, asymetrie 0,07, score 35 + 140 = 175. 29 de l un ou de
# l autre : non mesuree, score 35. Sans -Jit : 30 et 30, score 140 ; le voisin d un intervalle de 3 cellules remplace par
# un intervalle hors classe (5 000 ns, 2,5 cellules) : 29 comptes, non mesuree, 1 erreur par tour, score 5 x 1 = 5
$nmR3 = Get-NmRev (New-NmFlux 4000 (Get-NmLongs 30 30) -Jit); $nmR3a = Get-NmRev (New-NmFlux 4000 (Get-NmLongs 29 30) -Jit); $nmR3b = Get-NmRev (New-NmFlux 4000 (Get-NmLongs 30 29) -Jit)
$nmM3 = Get-TrackMetrics @($nmR3, $nmR3, $nmR3); $nmM3a = Get-TrackMetrics @($nmR3a, $nmR3a, $nmR3a); $nmM3b = Get-TrackMetrics @($nmR3b, $nmR3b, $nmR3b)
$nmF3 = New-NmFlux 4000 (Get-NmLongs 30 30); $nmR3n = Get-NmRev $nmF3
$nmP3 = [array]::IndexOf($nmF3, 6160); $nmF3x = [int[]]$nmF3.Clone(); $nmF3x[$nmP3 + 1] = 5000; $nmR3x = Get-NmRev $nmF3x
$nmM3n = Get-TrackMetrics @($nmR3n, $nmR3n, $nmR3n); $nmM3x = Get-TrackMetrics @($nmR3x, $nmR3x, $nmR3x)
$nm3a = ((Test-NmNear $nmR3.Gs 2.0525 0.001) -and -not $nmM3.Bad -and $nmM3.AsymNA -eq $false -and (Test-NmNear $nmM3.Asym 0.07) -and (Test-NmNear $nmM3.R3 1.54) -and (Test-NmNear $nmM3.R4 2.03) -and [int]$nmM3.Score -eq 175 -and [int]$nmM3.Level -eq 0)
$nm3b = ((Test-NmNear $nmR3a.R3 1.54) -and (Test-NmNear $nmR3a.R4 2.03) -and [double]::IsNaN([double]$nmR3a.Gs) -and (Test-NmNA $nmM3a 35) -and (Test-NmNear $nmR3b.R3 1.54) -and (Test-NmNear $nmR3b.R4 2.03) -and [double]::IsNaN([double]$nmR3b.Gs) -and (Test-NmNA $nmM3b 35))
$nm3c = ($nmP3 -gt 0 -and $nmM3n.AsymNA -eq $false -and [int]$nmM3n.Score -eq 140 -and (Test-NmNear $nmM3n.Asym 0.07) -and [int]$nmR3x.OutOfClass -eq 1 -and (Test-NmNear $nmR3x.R3 1.54) -and (Test-NmNear $nmR3x.R4 2.03) -and [double]::IsNaN([double]$nmR3x.Gs) -and
         [double]$nmM3x.Ooc -eq 1 -and (Test-NmNA $nmM3x 5))
Chk 'NM3' ($nm3a -and $nm3b -and $nm3c) "30 intervalles de 3 cellules et 30 de 4 : gain structurel $([math]::Round([double]$nmR3.Gs, 4)) (2,0525), mesuree, asymetrie $([math]::Round([double]$nmM3.Asym, 4)), score $($nmM3.Score) (175) ($nm3a) ; 29 et 30, 30 et 29 : non mesuree, scores $($nmM3a.Score) et $($nmM3b.Score) (35) ($nm3b) ; sans jitter : score $($nmM3n.Score) (140) ; un voisin hors classe : 29 comptes, AsymNA $($nmM3x.AsymNA), $($nmM3x.Ooc) erreur par tour, score $($nmM3x.Score) (5) ($nm3c)"
# NM4 : tours mixtes, meme nombre d intervalles (4 060) : un tour au gain mesure (30 et 30), un tour sans (7 de 3 cellules,
# 2 de 4, 51 marqueurs de 5 cellules) : piste mesuree comme jusqu ici (rapports moyens 1,54 et 2,03, score 175) ; deux
# tours sans gain mesure : non mesuree. Mesure sur l image (276) : A NaN pour la piste non mesuree, qui sort de
# l ajustement ; piste mesuree : 0,07 / (2,0525 / 2,2) = 0,07503
$nmF4 = New-NmFlux 4000 (Get-NmLongs 7 2 51) -Jit; $nmR4 = Get-NmRev $nmF4
$nmM4 = Get-TrackMetrics @($nmR3, $nmR4); $nmM4b = Get-TrackMetrics @($nmR4, $nmR4)
$nm4a = ($nmR4.NFlux -eq 4060 -and $nmR3.NFlux -eq 4060 -and (Test-NmNear $nmR4.R3 1.54) -and (Test-NmNear $nmR4.R4 2.03) -and [double]::IsNaN([double]$nmR4.Gs) -and [int]$nmR4.OutOfClass -eq 0 -and
         $nmM4.AsymNA -eq $false -and (Test-NmNear $nmM4.Asym 0.07) -and (Test-NmNear $nmM4.R3 1.54) -and (Test-NmNear $nmM4.R4 2.03) -and [int]$nmM4.Score -eq 175 -and [int]$nmM4.Level -eq 0 -and (Test-NmNear $nmM4.Gs ([double]$nmR3.Gs)) -and (Test-NmNA $nmM4b 35))
$nmC4 = Get-ContentTrackAsym @(@{ Flux = (New-NmFlux 4000 (Get-NmLongs 7 2) -Jit); DurNs = 200000000.0 }, @{ Flux = (New-NmFlux 4000 (Get-NmLongs 7 2) -Jit); DurNs = 200000000.0 })
$nmC4o = Get-ContentAsymOfRevs @($nmR2, $nmR2); $nmC4m = Get-ContentTrackAsym @(@{ Flux = (New-NmFlux 4000 (Get-NmLongs 30 30) -Jit); DurNs = 200000000.0 })
$nmC4one = Get-ContentTrackAsym @(@{ Flux = (New-NmFlux 50000 ([int[]]@(6550))); DurNs = 200000000.0 })
$nm4b = ([double]::IsNaN([double]$nmC4.A) -and (Test-NmNear $nmC4.Cell 1990) -and [double]::IsNaN([double]$nmC4o.A) -and [double]::IsNaN([double]$nmC4one.A) -and (Test-NmNear $nmC4m.A 0.07503 0.0001))
Chk 'NM4' ($nm4a -and $nm4b) "tour au gain mesure et tour sans (rapports $($nmR4.R3) et $($nmR4.R4)) : mesuree, asymetrie $([math]::Round([double]$nmM4.Asym, 4)), score $($nmM4.Score) (175) ; deux tours sans : AsymNA $($nmM4b.AsymNA), score $($nmM4b.Score) (35) ($nm4a) ; mesure sur l image : A $($nmC4.A), $($nmC4o.A) et $($nmC4one.A) pour les pistes non mesurees (NaN), $([math]::Round([double]$nmC4m.A, 5)) pour la piste mesuree (0,07503) ($nm4b)"

'--- TI : ecart de tous les intervalles sur le vrai ScpStats.Analyze (12.15 rc3)'
# Flux fictifs, attendus calcules a la main. Suite de quatre intervalles, cellule de 2 000 ns : 4 040 (2 cellules, +40), 5 940
# (3 cellules, -60), 4 000 (2, 0), 8 020 (4, +20) : ecarts de somme nulle, donc cellule affinee de 2 000 ns exactement.
# 6 000 intervalles : 5 996 comptes (ni les deux premiers ni les deux derniers, soit une suite entiere en moins), moyenne des
# carres (1 600 + 3 600 + 0 + 400) / 4 = 1 400, AllRms = racine(1 400) = 37,4166 ; AllP999 = rang 5 990 sur 5 996 = 60
function New-TiFlux([int]$n, [int[]]$out = @(), [int]$dev = 0) {
    # $out : numeros de suites dont le 3e intervalle (4 000 ns) devient, en alternance, 4 000 + $dev et 4 000 - $dev
    $f = New-Object int[] $n; $p = 4040, 5940, 4000, 8020
    for ($i = 0; $i -lt $n; $i++) { $f[$i] = $p[$i % 4] }
    $s = 1; foreach ($o in $out) { $f[4 * $o + 2] = 4000 + $s * $dev; $s = -$s }
    return ,$f
}
function Test-TiNear($a, [double]$b, [double]$tol = 0.0001) { return (-not [double]::IsNaN([double]$a) -and [math]::Abs([double]$a - $b) -lt $tol) }
$tiA = [ScpStats]::Analyze((New-TiFlux 6000), 200000000.0)
# TI2 : 6 intervalles a +/- 500 ns : (5 996 x 1 400 + 6 x 250 000) / 5 996 = 1 650,1668, racine 40,6223 ; rang 5 990 : le plus
# petit des six : 500. Avec 4 seulement : rang 5 990 encore a 60, moyenne (8 394 400 + 1 000 000) / 5 996, racine 39,5825
$tiB = [ScpStats]::Analyze((New-TiFlux 6000 @(100, 300, 500, 700, 900, 1100) 500), 200000000.0)
$tiC = [ScpStats]::Analyze((New-TiFlux 6000 @(100, 300, 500, 700) 500), 200000000.0)
Chk 'TI1' ($tiA.AllN -eq 5996 -and (Test-TiNear $tiA.AllRms 37.416574) -and [double]$tiA.AllP999 -eq 60) "ecarts +40, -60, 0, +20 ns : $([math]::Round([double]$tiA.AllRms, 4)) ns (37,4166), 1 sur 1 000 : $($tiA.AllP999) (60), $($tiA.AllN) intervalles (5 996)"
Chk 'TI2' ((Test-TiNear $tiB.AllRms 40.622245 0.001) -and [double]$tiB.AllP999 -eq 500 -and (Test-TiNear $tiC.AllRms 39.582546 0.001) -and [double]$tiC.AllP999 -eq 60) "6 intervalles a 500 ns : $([math]::Round([double]$tiB.AllRms, 4)) (40,6222) et $($tiB.AllP999) (500) ; 4 : $([math]::Round([double]$tiC.AllRms, 4)) (39,5825) et $($tiC.AllP999) (60)"
# TI3 : un intervalle hors classe (5 000 ns, 2,5 cellules) a la place d un 4 000 : lui et ses deux voisins (-60 et +20) sortent
# du compte : 5 993, (8 394 400 - 4 000) / 5 993 ; un marqueur de 5 cellules (10 000) : lui seul sort : 5 995, 8 394 400 / 5 995
$tiF = New-TiFlux 6000; $tiF[402] = 5000; $tiD = [ScpStats]::Analyze($tiF, 200000000.0)
$tiF = New-TiFlux 6000; $tiF[402] = 10000; $tiE = [ScpStats]::Analyze($tiF, 200000000.0)
Chk 'TI3' ($tiD.AllN -eq 5993 -and (Test-TiNear $tiD.AllRms ([math]::Sqrt(8390400 / 5993))) -and $tiE.AllN -eq 5995 -and (Test-TiNear $tiE.AllRms ([math]::Sqrt(8394400 / 5995)))) "intervalle hors classe : $($tiD.AllN) comptes (5 993) ; marqueur de 5 cellules : $($tiE.AllN) (5 995)"
# TI4 : non mesure : 996 intervalles comptes (1 000 : mesure), moins de la moitie du tour (1 200 intervalles de la suite puis
# 1 800 de 5 000 ns), nombre de cellules impose (motif de calibration), tour vide
$tiF = New-Object int[] 3000; [array]::Copy((New-TiFlux 1200), $tiF, 1200); for ($i = 1200; $i -lt 3000; $i++) { $tiF[$i] = 5000 }
$tiH = [ScpStats]::Analyze($tiF, 200000000.0)
$tiN = @([ScpStats]::Analyze((New-TiFlux 1000), 200000000.0), $tiH, [ScpStats]::Analyze((New-TiFlux 6000), 200000000.0, 100000), [ScpStats]::Analyze((New-Object int[] 0), 200000000.0))
$tiO = [ScpStats]::Analyze((New-TiFlux 1004), 200000000.0)
Chk 'TI4' (@($tiN | Where-Object { -not [double]::IsNaN([double]$_.AllRms) -or -not [double]::IsNaN([double]$_.AllP999) }).Count -eq 0 -and $tiN[0].AllN -eq 996 -and $tiH.AllN -ge 1000 -and $tiO.AllN -eq 1000 -and (Test-TiNear $tiO.AllRms 37.416574)) "non mesure : $($tiN[0].AllN) intervalles comptes, $($tiH.AllN) sur 3 000, nombre de cellules impose, tour vide ; mesure a $($tiO.AllN)"
# TI5 : piste : moyenne des tours (37,4166 et 40,6222 : 39,0194 ; 60 et 500 : 280), tour non mesure hors de la moyenne ; aucun
# jugement ne lit la mesure : memes score, etat, asymetrie et jitter quand elle vaut 9 999 ou manque
$tiM = Get-TrackMetrics @($tiA, $tiB); $tiM1 = Get-TrackMetrics @($tiA, $tiN[0]); $tiM0 = Get-TrackMetrics @()
$tiV = @('Score', 'Level', 'Asym', 'AsymNA', 'J', 'Ooc', 'Dr', 'Stab', 'Cell', 'R3', 'R4', 'Gs', 'Bad', 'NoSignal')
$tiX = (@($tiV | ForEach-Object { [string]$tiM[$_] }) -join '|')
$tiW = @(foreach ($v in 9999.0, [double]::NaN) { foreach ($r in $tiA, $tiB) { $r.AllRms = $v; $r.AllP999 = $v }; $m = Get-TrackMetrics @($tiA, $tiB); (@($tiV | ForEach-Object { [string]$m[$_] }) -join '|') })
Chk 'TI5' ((Test-TiNear $tiM.AllRms 39.019410 0.001) -and [double]$tiM.AllP999 -eq 280 -and (Test-TiNear $tiM1.AllRms 37.416574) -and $tiM0.Bad -and [double]::IsNaN([double]$tiM0.AllRms) -and $tiW.Count -eq 2 -and $tiW[0] -ceq $tiX -and $tiW[1] -ceq $tiX) "moyenne des tours $([math]::Round([double]$tiM.AllRms, 4)) (39,0194) et $($tiM.AllP999) (280) ; piste absente : $($tiM0.AllRms) ; jugement inchange a 9 999 ou sans mesure : $($tiX)"

'--- NS : piste sans signal sur le vrai ScpStats.Analyze (12.14 rc2)'
# Flux fictifs, vrai ScpStats.Analyze, vraie ScpStats.Instability (premier tour : blocs de 32 intervalles absents d au
# moins deux autres tours, poses sur le premier tour comme le fait AnalyzeFile, 030). Attendus calcules a la main.
# Bruit uniforme de 3 000 a 11 000 ns, cellule ~2 000 ns (mediane des intervalles de 3 000 a 5 000 ns) : de 1,5 a 5,5
# cellules ; fenetre de classe de ± 0,35 cellule autour de 2, 3, 4 et 5 (5 : marqueur tolere) : 4 x 0,7 = 2,8 cellules
# classees sur 4, part hors classe 1,2 / 4 = 0,30 ; intervalles de 2 cellules uniformes sur 3 300 a 4 700 ns : jitter
# 1 400 / racine(12) = 404,1 ns, 0,202 cellule. Tirage : x <- (48 271 x + 11) mod 2 147 483 647 sur entiers longs
# (multiplication, addition, modulo), intervalle 3 000 + (x mod 8 001). 20 000 intervalles par tour : 625 blocs, dont
# 623 jugeables (premier et dernier ignores). Cellule : mediane d environ 5 000 intervalles tires, a 2,5 % pres (50 ns).
# Variables prefixees ns
function New-NsNoise([long]$seed, [int]$n) {
    $f = New-Object int[] $n; $x = [long]$seed
    for ($i = 0; $i -lt $n; $i++) { $x = ($x * 48271 + 11) % 2147483647; $f[$i] = [int](3000 + ($x % 8001)) }
    return ,$f
}
function Get-NsRevs([object[]]$fluxes, [switch]$Stab) {
    # Tours analyses ; -Stab : analyse de stabilite posee sur le premier tour (AnalyzeFile, 030)
    $revs = @(foreach ($f in $fluxes) { [ScpStats]::Analyze([int[]]$f, 200000000.0) })
    if ($Stab) {
        $l = New-Object 'System.Collections.Generic.List[int[]]'
        foreach ($f in $fluxes) { $l.Add([int[]]$f) }
        $ins = [ScpStats]::Instability($l, [double]$revs[0].Cell)
        $revs[0].Blocks = $ins[0]; $revs[0].Unstable = $ins[1]; $revs[0].MaxRun = $ins[2]; $revs[0].RunPos = $ins[3]
    }
    return ,$revs
}
function Test-NsCrit($revs) {
    # Calcul independant des trois criteres sur les champs des tours : @{ Ooc ; Jit ; Stab } (vrai ou faux)
    $o = $true; $j = $true
    foreach ($r in $revs) { if (-not ([double]$r.OutOfClass / [double]$r.NFlux -ge 0.20)) { $o = $false }; if (-not ([double]$r.Jitter / [double]$r.Cell -ge 0.15)) { $j = $false } }
    $s = ([int]$revs[0].Blocks -eq 0 -or [double]$revs[0].Unstable / [double]$revs[0].Blocks -ge 0.5)
    return @{ Ooc = $o; Jit = $j; Stab = $s }
}
$nsC = ([double]$script:NoSignalOocShare -eq 0.20 -and [double]$script:NoSignalJitterCell -eq 0.15 -and [double]$script:NoSignalUnstableShare -eq 0.5)
# NS1 : trois tours de bruit, graines 101, 202 et 303
$nsF1 = @((New-NsNoise 101 20000), (New-NsNoise 202 20000), (New-NsNoise 303 20000))
$nsR1 = Get-NsRevs $nsF1 -Stab; $nsR1b = Get-NsRevs $nsF1
$nsM1 = Get-TrackMetrics $nsR1; $nsM1b = Get-TrackMetrics $nsR1b
$nsK1 = Test-NsCrit $nsR1
$nsSh1 = @($nsR1 | ForEach-Object { [double]$_.OutOfClass / [double]$_.NFlux }); $nsJc1 = @($nsR1 | ForEach-Object { [double]$_.Jitter / [double]$_.Cell })
$ns1a = ($nsC -and @($nsR1 | Where-Object { [int]$_.NFlux -ne 20000 -or [math]::Abs([double]$_.Cell - 2000) -gt 50 }).Count -eq 0 -and @($nsSh1 | Where-Object { $_ -lt 0.27 -or $_ -gt 0.33 }).Count -eq 0 -and
         @($nsJc1 | Where-Object { $_ -lt 0.19 -or $_ -gt 0.215 }).Count -eq 0 -and [int]$nsR1[0].Blocks -eq 625 -and [int]$nsR1[0].Unstable -eq 623 -and $nsK1.Ooc -and $nsK1.Jit -and $nsK1.Stab)
$ns1b = (-not $nsM1.Bad -and $nsM1.NoSignal -eq $true -and $nsM1.AsymNA -eq $false -and [int]$nsM1.Level -eq 2 -and [int]$nsM1.Blocks -eq 625 -and $nsM1b.NoSignal -eq $true -and [int]$nsM1b.Blocks -eq 0 -and [int]$nsM1b.Score -eq [int]$nsM1.Score)
Chk 'NS1' ($ns1a -and $ns1b) "bruit de 3 000 a 11 000 ns, trois graines : part hors classe $(($nsSh1 | ForEach-Object { $_.ToString('0.000') }) -join ' / ') (0,30), jitter / cellule $(($nsJc1 | ForEach-Object { $_.ToString('0.000') }) -join ' / ') (0,202), blocs $($nsR1[0].Unstable) instables sur $($nsR1[0].Blocks) (623 sur 625), cellules $(($nsR1 | ForEach-Object { ([double]$_.Cell).ToString('0.0') }) -join ' / ') ns, $(($nsR1 | ForEach-Object { $_.NFlux }) -join ' / ') intervalles ; seuils de 040 $nsC ($ns1a) ; sans signal $($nsM1.NoSignal), asymetrie non mesuree $($nsM1.AsymNA), etat $($nsM1.Level) (CRITIQUE, inchange) ; sans analyse de stabilite : $($nsM1b.NoSignal) ($ns1b)"
# NS2 : le meme bruit (graine 101) relu a l identique sur trois tours : blocs retrouves a leur place, aucun instable ;
# part hors classe et jitter au-dessus des seuils, mais la piste se relit pareil : jugee (et CRITIQUE). Sans analyse de
# stabilite (moins de 3 tours, ou piste hors double densite) : les deux premiers criteres seuls, sans signal
$nsF2 = @($nsF1[0], $nsF1[0], $nsF1[0])
$nsR2 = Get-NsRevs $nsF2 -Stab; $nsM2 = Get-TrackMetrics $nsR2; $nsK2 = Test-NsCrit $nsR2
$nsM2b = Get-TrackMetrics (Get-NsRevs $nsF2)
$ns2 = ([int]$nsR2[0].Blocks -eq 625 -and [int]$nsR2[0].Unstable -eq 0 -and $nsK2.Ooc -and $nsK2.Jit -and -not $nsK2.Stab -and $nsM2.NoSignal -eq $false -and [int]$nsM2.Level -eq 2 -and $nsM2b.NoSignal -eq $true)
Chk 'NS2' $ns2 "bruit relu a l identique : $($nsR2[0].Unstable) bloc instable sur $($nsR2[0].Blocks) (0), hors classe et jitter au-dessus des seuils : sans signal $($nsM2.NoSignal) (faux), etat $($nsM2.Level) (CRITIQUE) ; sans analyse de stabilite : $($nsM2b.NoSignal) (vrai)"
# NS3 : piste structuree haute densite, 2 000, 3 000 et 4 000 ns en alternance (21 000 intervalles, 7 000 de chaque) :
# cellule 2 000 ns (seuls les 4 000 ns sont entre 3 000 et 5 000 ns), 2 000 ns (1 cellule) et 3 000 ns (1,5 cellule) hors
# classe : part 14 000 / 21 000 = 2/3 ; intervalles de 2 cellules tous de 4 000 ns : jitter 0. Jugee (CRITIQUE)
$nsF3 = New-Object int[] 21000; for ($i = 0; $i -lt 21000; $i++) { $nsF3[$i] = @(2000, 3000, 4000)[$i % 3] }
$nsR3 = Get-NsRevs @($nsF3, $nsF3, $nsF3) -Stab; $nsM3 = Get-TrackMetrics $nsR3; $nsK3 = Test-NsCrit $nsR3
$ns3 = ([int]$nsR3[0].OutOfClass -eq 14000 -and [double]$nsR3[0].Jitter -eq 0 -and [double]$nsR3[0].Cell -eq 2000 -and $nsK3.Ooc -and -not $nsK3.Jit -and $nsM3.NoSignal -eq $false -and [int]$nsM3.Level -eq 2)
Chk 'NS3' $ns3 "haute densite structuree : $($nsR3[0].OutOfClass) hors classe sur $($nsR3[0].NFlux) (14 000, 2/3), jitter $($nsR3[0].Jitter) ns (0) : sans signal $($nsM3.NoSignal) (faux), etat $($nsM3.Level)"
# NS4 : piste MFM propre (4 000, 6 000, 4 000, 8 000 ns en boucle : aucun hors classe, jitter 0) ; piste MFM abimee de
# 20 000 intervalles : un sur vingt de 5 000 ns (2,5 cellules, hors classe : 1 000, part 0,05), six de 6 000 ou 8 000
# ns, treize de 2 cellules a 3 755, 4 000 et 4 245 ns en boucle (4 334, 4 333 et 4 333 : mediane 4 000 ns, cellule
# 2 000 ns ; jitter 245 x racine(2/3) = 200,0 ns, 0,100 cellule). Jugees ; l abimee est CRITIQUE (1 000 erreurs par tour)
$nsF4 = New-Object int[] 20000; for ($i = 0; $i -lt 20000; $i++) { $nsF4[$i] = @(4000, 6000, 4000, 8000)[$i % 4] }
$nsF5 = New-Object int[] 20000; $nsK = 0
for ($i = 0; $i -lt 20000; $i++) {
    $j = $i % 20
    if ($j -eq 19) { $nsF5[$i] = 5000 } elseif ($j % 3 -eq 2) { $nsF5[$i] = @(6000, 8000)[[int][math]::Floor($i / 20) % 2] } else { $nsF5[$i] = @(3755, 4000, 4245)[$nsK % 3]; $nsK++ }
}
$nsR4 = Get-NsRevs @($nsF4, $nsF4, $nsF4) -Stab; $nsM4 = Get-TrackMetrics $nsR4
$nsR5 = Get-NsRevs @($nsF5, $nsF5, $nsF5) -Stab; $nsM5 = Get-TrackMetrics $nsR5; $nsK5 = Test-NsCrit $nsR5
$nsJ5 = 245.0 * [math]::Sqrt(2.0 / 3.0)
$ns4 = ([int]$nsR4[0].OutOfClass -eq 0 -and [double]$nsR4[0].Jitter -eq 0 -and $nsM4.NoSignal -eq $false -and [int]$nsM4.Level -eq 0 -and
        $nsK -eq 13000 -and [int]$nsR5[0].OutOfClass -eq 1000 -and [double]$nsR5[0].Cell -eq 2000 -and [math]::Abs([double]$nsR5[0].Jitter - $nsJ5) -lt 0.1 -and -not $nsK5.Ooc -and -not $nsK5.Jit -and $nsM5.NoSignal -eq $false -and [int]$nsM5.Level -eq 2)
Chk 'NS4' $ns4 "MFM propre : $($nsR4[0].OutOfClass) hors classe, jitter $($nsR4[0].Jitter), sans signal $($nsM4.NoSignal), etat $($nsM4.Level) (SAIN) ; MFM abimee : $($nsR5[0].OutOfClass) hors classe sur 20 000 (0,05), jitter $([math]::Round([double]$nsR5[0].Jitter, 2)) ns ($([math]::Round($nsJ5, 2)), $([math]::Round([double]$nsR5[0].Jitter / [double]$nsR5[0].Cell, 3)) cellule), sans signal $($nsM5.NoSignal) (faux), etat $($nsM5.Level) (CRITIQUE)"

'--- Z : optimums par zone du journal (12.13)'
$nanZ = [double]::NaN
$zT = [ordered]@{
    'c20-24 : 0,87 ± 0,20'            = @{ Cyl = '20-24'; K = 0.87; Se = 0.2 }
    'c0-4 : -0,37 ± 0,10'             = @{ Cyl = '0-4'; K = -0.37; Se = 0.1 }
    'c10-14 : 5,84 ± 0,49'            = @{ Cyl = '10-14'; K = 5.84; Se = 0.49 }
    'c10-14 : non déterminé (± 0,50)' = @{ Cyl = '10-14'; K = 0.36; Se = 0.5 }
    'c0-4 : non déterminé (± 6,65)'   = @{ Cyl = '0-4'; K = 3.52; Se = 6.65 }
    'c0-4 : non déterminé'            = @{ Cyl = '0-4'; K = $nanZ; Se = $nanZ }
    'c5-9 : non déterminé'            = @{ Cyl = '5-9'; K = 0.9; Se = $nanZ }
    'c15-19 : non déterminé'          = @{ Cyl = '15-19'; K = [double]::PositiveInfinity; Se = 0.1 }
}
$zBad = @(foreach ($zk in @($zT.Keys)) { $zg = Get-ContentZoneText $zT[$zk]; if ($zg -cne $zk) { "attendu « $zk », rendu « $zg »" } })
Chk 'Z1' ($zBad.Count -eq 0 -and [double]$script:ContentZoneSeMax -eq 0.5) "$($zT.Count) zones : facteur et incertitude, « non déterminé » a partir de ± $($script:ContentZoneSeMax) ou sans valeur finie ; ecarts : $(if ($zBad.Count) { $zBad -join ' | ' } else { 'aucun' })"
$z276 = [System.IO.File]::ReadAllText((Join-Path $mods '276-fn-contenu-mesure.ps1'), [System.Text.Encoding]::UTF8)
$z016 = [System.IO.File]::ReadAllText((Join-Path $mods '016-i18n-mesure-129.ps1'), [System.Text.Encoding]::UTF8)
$zKeys = @("`$script:I18n['{0}Optimums par zone (cylindres : k ± incertitude) : {1}.'] = '{0}Optimum per zone (cylinders: k ± uncertainty): {1}.'", "`$script:I18n['non déterminé'] = 'not determined'", "`$script:I18n['non déterminé (± {0})'] = 'not determined (± {0})'")
$zMiss = @($zKeys | Where-Object { $z016.IndexOf($_, [System.StringComparison]::Ordinal) -lt 0 })
Chk 'Z2' ($zMiss.Count -eq 0 -and $z276.Contains("(T '{0}Optimums par zone (cylindres : k ± incertitude) : {1}.') -f `"`$pre`", ((@(`$fit.Zones) | ForEach-Object { Get-ContentZoneText `$_ }) -join (T ' ; '))") -and -not $z276.Contains('(cylindres : k) :')) "journal de la mesure : zones rendues par Get-ContentZoneText, ancienne ligne retiree ; entrees anglaises absentes : $($zMiss.Count)"
# B1 (12.13 rc6) : methode du facteur mesure de chaque tete transmise a l ecriture qui suit (WriteFactorNext.By, lue par
# Get-WriteFactorPlan, 140) : 'asym' quand l asymetrie determine le facteur, 'marge' quand la marge seule le mesure, ''
# pour une autre origine (facteur repris de l autre tete, de la marque, k = 1). Texte de Complete-ContentMeasure (276) :
# executee par le banc GUI seulement ; Get-ContentAsymChoice, qui decide la methode, est couverte par C1 a C4
$b1 = [ordered]@{
    'methodes vides au depart' = $z276.Contains("    `$by = @{ 0 = ''; 1 = '' }")
    'facteur mesure : asym ou marge selon l asymetrie' = $z276.Contains("if ([string]`$ap.Src -ceq 'mesure') { `$by[`$h] = `$(if (`$aDet) { 'asym' } else { 'marge' }) }")
    'asymetrie seule : asym' = $z276.Contains("`$src[`$h] = 'mesure'; `$sRel[`$h] = [double]`$af.SRel; `$by[`$h] = 'asym'")
    'transmise avec le facteur' = $z276.Contains("By = @{ 0 = [string]`$by[0]; 1 = [string]`$by[1] } }")
}
Chk 'B1' (@($b1.Keys | Where-Object { -not $b1[$_] }).Count -eq 0) "texte de Complete-ContentMeasure : $(@($b1.Keys) -join ' ; ') ; absents : $(@($b1.Keys | Where-Object { -not $b1[$_] }) -join ', ')"

$nk = if ($script:Fail) { ' ; NON CONFORMES : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-contenu-asymetrie : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
