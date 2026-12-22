param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci, [string]$Before = '')
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.14 (version finale) : trou au raccord d ecriture d un duplicateur, pres de l index (Get-ScpIdxLongs,
# Get-ScpIdxJoinDrop, Get-ScpIdxJoinText, Set-ScpTrackPost, Read-ScpFile -IdxJoin, Get-TrackMetrics : 190 ; constantes
# ScpIdxJoin* : 040 ; branchement : mesure d une disquette, Invoke-AlignAnalysis, 190 ; 12.15 : aussi l original d une
# restauration, Complete-RestoreRead, 300). Un trou (intervalle de 20 us ou plus) de la zone de l index d une piste dont cette zone est
# sans donnees n est pas compte s il est le seul trou de la zone dans son tour, d au plus 32 us, et retrouve dans chaque
# autre tour a 50 us pres sous la forme d un intervalle d au moins 9 us, vu dans deux tours au moins.
#  A   constantes.
#  J   cas de la regle sur des tours synthetiques (Set-ScpTrackPost reelle, tours analyses par ScpStats.Analyze) : trou
#      ecarte a 300 us apres l index et a 80 us avant, trou au milieu du tour, dans un seul tour, de 40 us, deux trous
#      dans la zone, trou a 1,5 ms, positions differentes, premier intervalle des tours 1 et 2 (tour 0 tronque par gw),
#      deux tours, un seul tour, trou de plus hors de la zone ; bornes 32,0 / 32,1 us, partenaire 9,0 / 8,9 us, ecart de
#      position 50 / 51 us ; zone avec donnees (synchro MFM) ; zone non posee (index simule) ; Get-TrackMetrics (Dr,
#      Level, Score, JoinDrop, JoinMaxNs, JoinFarNs) ; partenaire de classe 4T (cellule de 2,1 us, J25).
#  U   sans le switch : comportement inchange (trous bruts, Post sans cle nouvelle, seul Dropouts change avec le switch) ;
#      -Before <copie de la source d avant> : Set-ScpTrackPost d avant rend exactement la meme chose (saute sans elle).
#  F   fichier SCP ecrit par le test : Read-ScpFile -IdxJoin, sans lui, -NoIndexZone, calibration (cellsPerRev > 0).
#  L   ligne du journal (Get-ScpIdxJoinText) en francais et en anglais, prefixe « Mesure : », couleur (vraie
#      Get-LogColor : texte courant), cle i18n.
#  W   branchement (lecture de la source) : -IdxJoin a l appel de la mesure (190) et, 12.15, a celui de l original d une
#      restauration (300) ; aucune mention d IdxJoin, de JoinDrop ni de Get-ScpIdxJoinText dans le controle apres
#      ecriture (170), la detection du format (185), l image a ecrire (140), la calibration (260 a 299).
#  R   12.15 : original d une restauration juge avec la regle (essai materiel du 18/12/2026 : la copie ecrite par gw ne
#      porte pas ce trou ; le controle de la copie, 170, le compte toujours) : vraie Complete-RestoreRead sur des fichiers
#      SCP ecrits par le test. Lot 2b (decision de l auteur : la regle ne reduit jamais la garde d un original) : raccord
#      ecarte seulement si la piste n a alors plus aucun trou ; piste au raccord et a un autre trou, meme dans un seul
#      tour, jugee comme en 12.14 (Undo-ScpIdxJoinDrop, 190 : reste critique, dans CritKeys, Rep.Ignore et les cylindres
#      gardes, hors de la ligne des trous ecartes). Index reel : piste au seul raccord saine, etape 1 selon les autres
#      pistes, une ligne « Restauration : » juste apres le bilan (texte exact, anglais, texte courant) ; index simule :
#      comme en 12.14 (regle sans effet) ; original aux seuls raccords accepte (index reel), refuse (index simule) ; un
#      seul trou ecarte ; raccord seul dans 2 et 3 tours ; trous hors regle comptes, sans ligne (33 us, deux dans la zone,
#      a 1,5 ms, vu dans un seul tour, un seul tour lu) ; raccord dans les 3 tours et autre trou dans un seul (loin de
#      l index, ou deuxieme intervalle du tour, dans la zone) ; vraies Set-RestoreRepRules et Get-RestoreKeepCyls ;
#      lecture du controle de la copie (Read-ScpFile sans switch, comme 170) sur le meme flux : raccord compte.
#  J28 Undo-ScpIdxJoinDrop : trous bruts gardes dans Post.JoinDrRaw, piste remise identique a la lecture sans la regle.
#  P   propriete (matrice enumeree, sans hasard) : raccord dans 0 a 3 tours x autre trou (aucun, dans la zone ou loin de
#      l index, dans 1 ou 3 tours) x duree du raccord (20 / 29 / 33 us), 60 originaux : ensembles de garde (CritKeys,
#      WeakKeys, UnstKeys, NoMeas, OverKeys, Rep.Ignore, SrcWeak, SrcOver, NoJudge, cylindres gardes, empreinte, MaxCyl)
#      egaux a ceux de la restauration sans la regle (Complete-RestoreRead sans -IdxJoin ; avec -Before, aussi la
#      Complete-RestoreRead d avant) ; niveau de la piste inchange ou « a surveiller » -> « saine », et seulement pour les
#      combinaisons attendues a la main.
#  J26, J27 (verification du lot) : trou vu dans un seul tour (tour 0 dispense, deux tours lus) : compte ; trou de 20,0 us
#      pile : ecarte.
# Attendus calcules a la main d apres la construction des tours (intervalles de 4 000 ns dans la zone : l intervalle
# d indice k commence a 4 000 x k ns de l index). Bloc C# ScpStats de 030 copie tel quel ; aucun gw, aucune fenetre.
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
function Get-RcAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$cs = @((Get-RcAst (Join-Path $mods '030-csharp.ps1')).FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine($cs[0].Extent.Text)
$f190 = @{}
foreach ($fd in (Get-RcAst (Join-Path $mods '190-fn-qualite-alignement.ps1')).FindAll({ param($x) $x -is $tFn }, $false)) {
    $f190[$fd.Name] = $fd
    if ($fd.Name -match '^(Read-Scp|Set-Scp|Get-Scp|Test-Scp|Find-Scp|Undo-Scp|Get-TrackMetrics$|Get-TrackScore$|Get-HealthLevel$)') { [void]$sb.AppendLine($fd.Extent.Text) }
}
foreach ($need in 'Get-ScpIdxLongs', 'Get-ScpIdxJoinDrop', 'Get-ScpIdxJoinText', 'Set-ScpTrackPost', 'Read-ScpFile', 'Undo-ScpIdxJoinDrop') { if (-not $f190.ContainsKey($need)) { throw "fonction $need introuvable dans 190" } }
foreach ($pair in @(@('150-fn-pistes-densite.ps1', 'Format-TrackList'), @('110-fn-coeur-gw.ps1', 'Get-LogColor'))) {
    $fd = @((Get-RcAst (Join-Path $mods $pair[0])).FindAll({ param($x) $x -is $tFn -and $x.Name -eq $pair[1] }, $false))
    if ($fd.Count -ne 1) { throw "fonction $($pair[1]) introuvable dans $($pair[0])" }
    [void]$sb.AppendLine($fd[0].Extent.Text)
}
foreach ($st in (Get-RcAst (Join-Path $mods '040-etat-formats.ps1')).EndBlock.Statements) {
    if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and ($st.Left.Extent.Text -like '$script:Scp*' -or $st.Left.Extent.Text -eq '$script:ScoreAsymK')) { [void]$sb.AppendLine($st.Extent.Text) }
}
# -Before : Set-ScpTrackPost de la source d avant, renommee (reference de U3)
$refOk = $false
if ($Before) {
    $bf = Join-Path $Before 'src\modules\190-fn-qualite-alignement.ps1'
    if (Test-Path -LiteralPath $bf) {
        $rf = @((Get-RcAst $bf).FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Set-ScpTrackPost' }, $false))
        if ($rf.Count -eq 1) { [void]$sb.AppendLine($rf[0].Extent.Text.Replace('function Set-ScpTrackPost(', 'function Set-ScpTrackPostRef(')); $refOk = $true }
    }
}
$gen = Join-Path $here 'gen-qualite-raccord.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$script:RLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:RLog.Add($text) }
. $gen
$script:JitterOk = 120.0; $script:JitterWatch = 250.0; $script:HealthErrOk = 2; $script:ScpPostFail = $null
"logic-qualite-raccord : PowerShell $($PSVersionTable.PSVersion) ; reference -Before $(if ($refOk) { 'presente' } else { 'absente (U3 saute)' })"

'--- A : constantes'
Chk 'A1' ([int]$script:ScpIdxJoinMaxNs -eq 32000 -and [int]$script:ScpIdxJoinTolNs -eq 50000 -and [int]$script:ScpIdxJoinMinNs -eq 9000 -and [int]$script:ScpIdxZoneNs -eq 1000000) "ScpIdxJoinMaxNs $($script:ScpIdxJoinMaxNs) (32 000), ScpIdxJoinTolNs $($script:ScpIdxJoinTolNs) (50 000), ScpIdxJoinMinNs $($script:ScpIdxJoinMinNs) (9 000), ScpIdxZoneNs $($script:ScpIdxZoneNs) (1 000 000)"

# ---------------------------------------------------------------- tours synthetiques
# Tour : 500 intervalles de 4 000 ns (2T d une cellule de 2 000 ns, 2 ms : zone de l index sans donnees) au debut et a la
# fin, entre les deux 20 000 intervalles de 2T, 3T ou 4T d une suite de Park-Miller fixe (memes a chaque tour) : tour de
# 124 ms environ (plus de ScpIdxMinRevNs), cellule 2 000 ns. $head : indice depuis le debut -> valeur ; $tail : indice
# depuis la fin (0 = dernier intervalle) -> valeur ; $mid : indice dans le corps -> valeur
function New-JoinRev([hashtable]$head = @{}, [hashtable]$tail = @{}, [hashtable]$mid = @{}, [int]$cell = 2000) {
    # $cell : cellule du tour (2 000 ns par defaut ; J25 : 2 100 ns)
    $nb = 500; $nd = 20000; $n = 2 * $nb + $nd
    $f = [int[]]::new($n)
    for ($i = 0; $i -lt $nb; $i++) { $f[$i] = 2 * $cell; $f[$n - 1 - $i] = 2 * $cell }
    [long]$x = 12345
    for ($i = 0; $i -lt $nd; $i++) { $x = ($x * 48271) % 2147483647; $f[$nb + $i] = $cell * (2 + [int]($x % 3)) }
    foreach ($k in @($head.Keys)) { $f[[int]$k] = [int]$head[$k] }
    foreach ($k in @($tail.Keys)) { $f[$n - 1 - [int]$k] = [int]$tail[$k] }
    foreach ($k in @($mid.Keys)) { $f[$nb + [int]$k] = [int]$mid[$k] }
    return , $f
}
function Get-RawDrop($revs) {
    # Trous bruts de chaque tour, comptes ici (intervalles de 20 000 ns ou plus)
    return ((@(foreach ($f in $revs) { $c = 0; foreach ($v in $f) { if ($v -ge 20000) { $c++ } }; $c })) -join '/')
}
function Invoke-Join($revs, [bool]$join, [bool]$zone = $true, [switch]$Ref) {
    $fl = New-Object 'System.Collections.Generic.List[int[]]'; $list = @()
    foreach ($f in $revs) { $c = [int[]]$f.Clone(); $fl.Add($c); $list += [ScpStats]::Analyze($c, [double][System.Linq.Enumerable]::Sum($c)) }
    if ($Ref) { Set-ScpTrackPostRef $fl $list $zone } else { Set-ScpTrackPost $fl $list $zone $join }
    $pp = $list[0].PSObject.Properties['Post']
    return @{ Dr = ((@($list | ForEach-Object { [int]$_.Dropouts })) -join '/'); M = (Get-TrackMetrics $list); Post = $(if ($pp) { $pp.Value } else { $null }); List = $list }
}
function Get-Rev3([hashtable]$head = @{}, [hashtable]$tail = @{}, [hashtable]$mid = @{}) { return @((New-JoinRev $head $tail $mid), (New-JoinRev $head $tail $mid), (New-JoinRev $head $tail $mid)) }
$plain = New-JoinRev
$sync = @{ 25 = 6000; 26 = 8000; 27 = 6000; 28 = 8000; 29 = 6000; 30 = 4000; 31 = 8000; 32 = 6000; 33 = 8000; 34 = 6000 }   # classes 3434324343 a 100 us
$syncGap = @{}; foreach ($k in $sync.Keys) { $syncGap[$k] = $sync[$k] }; $syncGap[75] = 25000
# Cas : nom -> @(tours, trous attendus apres la regle par tour, JoinDrop, JoinMaxNs, JoinFarNs, description)
$cases = [ordered]@{
    'J1'  = @((Get-Rev3 @{ 75 = 25000 }), '0/0/0', 3, 25000, 300000, 'A trou de 25 us a 300 us apres l index, 3 tours : ecarte partout')
    'J2'  = @((Get-Rev3 @{} @{} @{ 10000 = 25000 }), '1/1/1', 0, 0, 0, 'B trou de 25 us au milieu du tour (hors zone), 3 tours : compte')
    'J3'  = @(@($plain, (New-JoinRev @{ 75 = 25000 }), $plain), '0/1/0', 0, 0, 0, 'C trou de 25 us a 300 us au tour 1 seulement : compte')
    'J4'  = @((Get-Rev3 @{ 75 = 40000 }), '1/1/1', 0, 0, 0, 'D trou de 40 us (plus de 32 us), 3 tours : compte')
    'J5'  = @((Get-Rev3 @{ 75 = 25000; 150 = 25000 }), '2/2/2', 0, 0, 0, 'E deux trous de 25 us dans la zone (300 et 621 us), 3 tours : comptes')
    'J6'  = @((Get-Rev3 @{ 375 = 25000 }), '1/1/1', 0, 0, 0, 'F trou de 25 us a 1,5 ms de l index (hors zone), 3 tours : compte')
    'J7'  = @((Get-Rev3 @{} @{ 20 = 25000 }), '0/0/0', 3, 25000, 80000, 'G trou de 25 us finissant 80 us avant l index, 3 tours : ecarte')
    'J8'  = @(@((New-JoinRev @{ 125 = 25000 }), (New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 125 = 25000 })), '1/1/1', 0, 0, 0, 'H trou a 300 us au tour 1, a 500 us aux tours 0 et 2 (200 us d ecart) : comptes')
    'J9'  = @(@($plain, (New-JoinRev @{ 0 = 25000 }), (New-JoinRev @{ 0 = 25000 })), '0/0/0', 2, 25000, 0, 'I trou de 25 us premier intervalle des tours 1 et 2, tour 0 tronque par gw (dispense) : ecarte')
    'J10' = @(@((New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 75 = 25000 })), '0/0', 2, 25000, 300000, 'J trou de 25 us a 300 us, deux tours : ecarte')
    'J11' = @(@(, (New-JoinRev @{ 75 = 25000 })), '1', 0, 0, 0, 'K trou de 25 us a 300 us, un seul tour lu : compte')
    'J12' = @(@((New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 75 = 25000 } @{} @{ 12000 = 30000 }), (New-JoinRev @{ 75 = 25000 })), '0/1/0', 3, 25000, 300000, 'L raccord de 25 us a 300 us et trou de 30 us au milieu du tour 1 : raccord ecarte, l autre reste')
    'J13' = @((Get-Rev3 @{ 75 = 32000 }), '0/0/0', 3, 32000, 300000, 'borne : trou de 32,0 us ecarte')
    'J14' = @((Get-Rev3 @{ 75 = 32100 }), '1/1/1', 0, 0, 0, 'borne : trou de 32,1 us compte')
    'J15' = @(@((New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 75 = 9000 }), (New-JoinRev @{ 75 = 9000 })), '0/0/0', 1, 25000, 300000, 'borne : trou au tour 0, intervalle de 9,0 us a la meme position aux tours 1 et 2 : ecarte')
    'J16' = @(@((New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 75 = 8900 }), (New-JoinRev @{ 75 = 8900 })), '1/0/0', 0, 0, 0, 'borne : partenaires de 8,9 us : compte')
    'J17' = @(@((New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 10 = 6000; 87 = 25000 }), (New-JoinRev @{ 10 = 6000; 87 = 25000 })), '0/0/0', 3, 25000, 350000, 'borne : trou a 300 us au tour 0, a 350 us aux tours 1 et 2 (50 us d ecart) : ecarte')
    'J18' = @(@((New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 10 = 6000; 20 = 4500; 30 = 4500; 87 = 25000 }), (New-JoinRev @{ 10 = 6000; 20 = 4500; 30 = 4500; 87 = 25000 })), '1/1/1', 0, 0, 0, 'borne : a 300 us au tour 0, a 351 us aux tours 1 et 2 (51 us d ecart) : comptes')
    'J19' = @((Get-Rev3 $syncGap), '1/1/1', 0, 0, 0, 'zone avec donnees (synchro MFM a 100 us) et trou a 300 us : compte')
    # Cellule de 2 100 ns : un intervalle de 9,1 us est un 4T (9 100 / 2 100 = 4,33) ; l indice 75 commence a 75 x 4 200 ns
    'J25' = @(@((New-JoinRev @{ 75 = 25000 } @{} @{} 2100), (New-JoinRev @{ 75 = 9100 } @{} @{} 2100), (New-JoinRev @{ 75 = 9100 } @{} @{} 2100)), '0/0/0', 1, 25000, 315000, 'cellule de 2,1 us : partenaires de 9,1 us de classe 4T aux tours 1 et 2 : ecarte')
    # 12.14 (verification du lot) : vu dans un seul tour : tour 0 dispense (rien a la position, premier intervalle tronque
    # par gw), trou au premier intervalle du tour 1 : aucune preuve, compte (regle « vu dans deux tours au moins »)
    'J26' = @(@($plain, (New-JoinRev @{ 0 = 25000 })), '0/1', 0, 0, 0, 'deux tours, trou de 25 us premier intervalle du tour 1 seulement (tour 0 dispense) : vu dans un seul tour, compte')
    # Seuil exact du trou : 20 000 ns pile, compte comme trou par ScpStats (>= 20 000) et par la regle
    'J27' = @((Get-Rev3 @{ 75 = 20000 }), '0/0/0', 3, 20000, 300000, 'borne : trou de 20,0 us pile a 300 us, 3 tours : ecarte')
}
'--- J : cas de la regle (Set-ScpTrackPost avec le switch)'
$res = @{}; $resNo = @{}
foreach ($id in @($cases.Keys)) {
    $c = $cases[$id]
    $r = Invoke-Join $c[0] $true; $res[$id] = $r
    $resNo[$id] = Invoke-Join $c[0] $false
    $p = $r.Post; $m = $r.M
    $pj = if ($p -and $p.ContainsKey('JoinDrop')) { "$($p.JoinDrop)/$($p.JoinMaxNs)/$($p.JoinFarNs)" } else { 'absent' }
    $ok = ($r.Dr -ceq $c[1] -and $p -and $p.ContainsKey('JoinDrop') -and [int]$p.JoinDrop -eq $c[2] -and [int]$p.JoinMaxNs -eq $c[3] -and [int]$p.JoinFarNs -eq $c[4] -and
           [int]$m.JoinDrop -eq $c[2] -and [int]$m.JoinMaxNs -eq $c[3] -and [int]$m.JoinFarNs -eq $c[4])
    Chk $id $ok "$($c[5]) : trous bruts $(Get-RawDrop $c[0]), apres $($r.Dr) ($($c[1])) ; Post Join $pj ($($c[2])/$($c[3])/$($c[4]))"
}
$zA = $res['J1'].Post; $zS = $res['J19'].Post
Chk 'J20' ($zA.Zone -and -not $zA.ZoneData -and $zS.ZoneData -and -not $zS.Zone) "zone de l index : sans donnees pour les tours simples (Zone $($zA.Zone), ZoneData $($zA.ZoneData)) ; avec donnees pour la synchro a 100 us (Zone $($zS.Zone), ZoneData $($zS.ZoneData))"
$rz = Invoke-Join $cases['J1'][0] $true $false
Chk 'J21' ($rz.Dr -ceq '1/1/1' -and -not $rz.Post.Zone -and [int]$rz.Post.JoinDrop -eq 0 -and [int]$rz.M.JoinDrop -eq 0) "zone non posee (index simule, -NoIndexZone) : trous comptes $($rz.Dr) (1/1/1), JoinDrop $($rz.Post.JoinDrop)"
# Metriques du cas A : Dr 1 -> 0, Level 1 -> 0, score : 50 points de moins (50 x Dr, Get-TrackScore)
$mA = $res['J1'].M; $mA0 = $resNo['J1'].M
Chk 'J22' ([double]$mA.Dr -eq 0 -and $mA.Level -eq 0 -and [double]$mA0.Dr -eq 1 -and $mA0.Level -eq 1 -and ([double]$mA0.Score - [double]$mA.Score) -eq 50 -and [int]$mA0.JoinDrop -eq 0 -and [int]$mA0.JoinMaxNs -eq 0 -and [int]$mA0.JoinFarNs -eq 0) "Get-TrackMetrics, cas A : avec le switch Dr $($mA.Dr), Level $($mA.Level), score $($mA.Score) ; sans Dr $($mA0.Dr), Level $($mA0.Level) (« À SURVEILLER »), score $($mA0.Score) (50 de plus) ; cles Join a 0 sans le switch"
$mL = $res['J12'].M
Chk 'J23' ([math]::Abs([double]$mL.Dr - 1.0 / 3.0) -lt 1e-9 -and $mL.Level -eq 1) "cas L : le trou hors zone reste (Dr $('{0:0.000}' -f $mL.Dr), 1/3), piste « À SURVEILLER » (Level $($mL.Level))"
# Get-ScpIdxLongs directement : distances signees et longueurs, intervalles d au moins 9 us seulement
$fG = New-JoinRev @{ 75 = 25000; 100 = 9000; 101 = 8900 } @{ 20 = 25000 }
$eG = Get-ScpEdgeClasses $fG 2000.0 ([int]$script:ScpRevWin)
$lgG = Get-ScpIdxLongs $fG ([string]$eG[0]) ([string]$eG[1]) ([int]$eG[2]) 9000
$lgT = (@($lgG | ForEach-Object { "$([int]$_[0]):$([int]$_[1])" })) -join ' '
# 75 : 300 000 ; 100 : 100 x 4 000 + 21 000 (le trou de 25 us a la place d un 2T) = 421 000 ; 101 (8,9 us) absent ;
# fin : 20 x 4 000 = 80 000 avant l index
Chk 'J24' ($lgT -ceq '300000:25000 421000:9000 -80000:25000') "Get-ScpIdxLongs : $lgT (300000:25000 421000:9000 -80000:25000 attendu)"

'--- U : sans le switch, comportement inchange'
$histKeys = 'First,PA,PB,StabAl,StructOoc,StructOver,Tried,Zone,ZoneData,ZoneFarNs,ZoneOoc'
function Format-RcRev($rv) { return ((@($rv.PSObject.Properties | Where-Object { $_.Name -ne 'Post' } | Sort-Object Name | ForEach-Object { "$($_.Name)=$(if ($_.Value -is [double]) { [BitConverter]::DoubleToInt64Bits($_.Value) } elseif ($_.Value -is [array]) { $_.Value -join ',' } else { $_.Value })" })) -join ' ') }
function Format-RcPost($p, [string[]]$skip = @()) { if (-not $p) { return 'nul' }; return ((@($p.Keys | Where-Object { $skip -notcontains $_ } | Sort-Object | ForEach-Object { "$_=$(if ($p[$_] -is [array]) { $p[$_] -join ',' } else { $p[$_] })" })) -join ' ') }
$u1 = @(); $u2 = @()
foreach ($id in @($cases.Keys)) {
    $a = $resNo[$id]; $b = $res[$id]
    $kA = if ($a.Post) { (@($a.Post.Keys | Sort-Object)) -join ',' } else { 'nul' }
    if ($a.Dr -cne (Get-RawDrop $cases[$id][0]) -or $kA -cne $histKeys -or [int]$a.M.JoinDrop -ne 0) { $u1 += $id }
    # Avec le switch : seul Dropouts change dans les tours, seules les cles Join s ajoutent a Post
    # 12.15 rc2 (A4) : avec le switch, Post porte aussi JoinRef (plages du raccord de l original)
    $same = ((Format-RcPost $a.Post) -ceq (Format-RcPost $b.Post @('JoinDrop', 'JoinMaxNs', 'JoinFarNs', 'JoinDrRaw', 'JoinRef')))
    for ($r = 0; $r -lt $a.List.Count; $r++) {
        $x = $a.List[$r]; $y = $b.List[$r]
        $sx = (Format-RcRev $x) -replace 'Dropouts=\d+', ''; $sy = (Format-RcRev $y) -replace 'Dropouts=\d+', ''
        if ($sx -cne $sy) { $same = $false }
    }
    if (-not $same) { $u2 += $id }
}
Chk 'U1' ($u1.Count -eq 0) "sans le switch, $(@($cases.Keys).Count) cas : trous de chaque tour = trous bruts comptes par le test, Post aux seules cles d avant ($histKeys), JoinDrop des metriques 0 ; en defaut : $(if ($u1.Count) { $u1 -join ', ' } else { 'aucun' })"
Chk 'U2' ($u2.Count -eq 0) "avec le switch : tours identiques hors Dropouts (doubles compares par leurs 64 bits), Post identique hors JoinDrop / JoinMaxNs / JoinFarNs / JoinDrRaw / JoinRef ; en defaut : $(if ($u2.Count) { $u2 -join ', ' } else { 'aucun' })"
if ($refOk) {
    $u3 = @()
    foreach ($id in @($cases.Keys)) {
        $a = $resNo[$id]; $o = Invoke-Join $cases[$id][0] $false -Ref
        $ok = ((Format-RcPost $a.Post) -ceq (Format-RcPost $o.Post) -and $a.Dr -ceq $o.Dr)
        for ($r = 0; $r -lt $a.List.Count; $r++) { if ((Format-RcRev $a.List[$r]) -cne (Format-RcRev $o.List[$r])) { $ok = $false } }
        if ((Format-RcPost $a.M @('JoinDrop', 'JoinMaxNs', 'JoinFarNs')) -cne (Format-RcPost $o.M @('JoinDrop', 'JoinMaxNs', 'JoinFarNs'))) { $ok = $false }
        if (-not $ok) { $u3 += $id }
    }
    Chk 'U3' ($u3.Count -eq 0) "Set-ScpTrackPost d avant (-Before) : memes tours, meme Post, memes metriques (hors cles Join) que la nouvelle sans le switch, $(@($cases.Keys).Count) cas ; en defaut : $(if ($u3.Count) { $u3 -join ', ' } else { 'aucun' })"
} else { '  U3 saute (-Before absent)' }
# 12.15 (lot 2b) : Undo-ScpIdxJoinDrop. Cas L (J12 : raccord ecarte aux 3 tours, trou du milieu au tour 1) : JoinDrRaw
# = trous bruts 1/2/1 ; remise : trous 1/2/1, JoinDrop 0, Post sans JoinDrRaw, metriques egales a celles de la lecture
# sans la regle (Dr 4/3, CRITIQUE). Cas B (J2, aucun trou ecarte) : ni JoinDrRaw ni remise. Second appel : rien a remettre
$uL = Invoke-Join $cases['J12'][0] $true
$rawL = if ($uL.Post.ContainsKey('JoinDrRaw')) { (@($uL.Post.JoinDrRaw)) -join '/' } else { 'absent' }
$undoL = Undo-ScpIdxJoinDrop $uL.List; $undoL2 = Undo-ScpIdxJoinDrop $uL.List
$drL = (@($uL.List | ForEach-Object { [int]$_.Dropouts })) -join '/'
$mUL = Get-TrackMetrics $uL.List; $mNL = $resNo['J12'].M
$eqL = ((Format-RcPost $mUL) -ceq (Format-RcPost $mNL))
$uB = Invoke-Join $cases['J2'][0] $true; $undoB = Undo-ScpIdxJoinDrop $uB.List
Chk 'J28' ($rawL -ceq '1/2/1' -and $undoL -and -not $undoL2 -and $drL -ceq '1/2/1' -and [int]$uL.Post.JoinDrop -eq 0 -and -not $uL.Post.ContainsKey('JoinDrRaw') -and $eqL -and $mUL.Level -eq 2 -and -not $uB.Post.ContainsKey('JoinDrRaw') -and -not $undoB -and $uB.Dr -ceq '1/1/1') "Undo-ScpIdxJoinDrop, cas L : JoinDrRaw $rawL (1/2/1), remise $undoL puis $undoL2 (vrai puis faux), trous $drL (1/2/1), metriques egales a la lecture sans la regle $eqL (Level $($mUL.Level), 2) ; cas B : JoinDrRaw absent, remise $undoB (faux)"

'--- F : fichier SCP ecrit par le test (Read-ScpFile)'
function Write-RcScp([string]$path, $tracks, [int]$revs, [int]$flags) {
    # SCP minimal (comme logic-scp-lecture-parallele) : en-tete de 16 octets, table de 168 decalages, par piste « TRK »,
    # numero, puis par tour duree (tics de 25 ns), nombre d intervalles et decalage des donnees ; mots de 16 bits, poids fort d abord
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 0x53; $hd[1] = 0x43; $hd[2] = 0x50; $hd[5] = [byte]$revs; $hd[8] = [byte]$flags
    $bw.Write($hd)
    $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $offs[[int]$tn] = [int]$ms.Position
        $list = $tracks[$tn]
        $bw.Write([byte[]]@(0x54, 0x52, 0x4B, [byte]$tn))
        [int]$doff = 4 + 12 * $revs
        for ($r = 0; $r -lt $revs; $r++) {
            $f = [int[]]$list[$r]; $t = [long]0; foreach ($v in $f) { $t += $v }
            $bw.Write([uint32]($t / 25)); $bw.Write([uint32]$f.Length); $bw.Write([uint32]$doff)
            $doff += 2 * $f.Length
        }
        for ($r = 0; $r -lt $revs; $r++) {
            $f = [int[]]$list[$r]; $b = New-Object 'byte[]' (2 * $f.Length)
            for ($i = 0; $i -lt $f.Length; $i++) { $v = [int]($f[$i] / 25); $b[2 * $i] = [byte]($v -shr 8); $b[2 * $i + 1] = [byte]($v -band 255) }
            $bw.Write($b)
        }
    }
    $bw.Flush(); $d = $ms.ToArray(); $bw.Dispose()
    foreach ($slot in @($offs.Keys)) { [array]::Copy([BitConverter]::GetBytes([uint32]$offs[$slot]), 0, $d, 16 + 4 * $slot, 4) }
    [System.IO.File]::WriteAllBytes($path, $d)
}
$fS = Join-Path $here 'raccord-3-tours.scp'
Write-RcScp $fS @{ 0 = $cases['J1'][0]; 1 = $cases['J2'][0]; 2 = $cases['J7'][0] } 3 0x01
function Get-FileDr($t, [int]$tn) { return ((@($t[$tn] | ForEach-Object { [int]$_.Dropouts })) -join '/') }
$tJ = Read-ScpFile $fS -IdxJoin; $tN = Read-ScpFile $fS; $tZ = Read-ScpFile $fS -IdxJoin -NoIndexZone; $tC = Read-ScpFile $fS 24000 -IdxJoin
$mJ0 = Get-TrackMetrics $tJ[0]; $mN0 = Get-TrackMetrics $tN[0]
Chk 'F1' ((Get-FileDr $tJ 0) -ceq '0/0/0' -and (Get-FileDr $tJ 1) -ceq '1/1/1' -and (Get-FileDr $tJ 2) -ceq '0/0/0' -and [int]$mJ0.JoinDrop -eq 3 -and [int]$mJ0.JoinFarNs -eq 300000 -and $mJ0.Level -eq 0) "Read-ScpFile -IdxJoin : piste 0 (raccord a 300 us) $(Get-FileDr $tJ 0) (0/0/0), JoinDrop $($mJ0.JoinDrop), Level $($mJ0.Level) ; piste 1 (trou au milieu) $(Get-FileDr $tJ 1) (1/1/1) ; piste 2 (80 us avant l index) $(Get-FileDr $tJ 2) (0/0/0)"
Chk 'F2' ((Get-FileDr $tN 0) -ceq '1/1/1' -and (Get-FileDr $tN 2) -ceq '1/1/1' -and -not $tN[0][0].Post.ContainsKey('JoinDrop') -and $mN0.Level -eq 1 -and [int]$mN0.JoinDrop -eq 0) "Read-ScpFile sans -IdxJoin (controle apres ecriture) : trous comptes $(Get-FileDr $tN 0) et $(Get-FileDr $tN 2) (1/1/1), Post sans cle Join, Level $($mN0.Level) (1)"
Chk 'F3' ((Get-FileDr $tZ 0) -ceq '1/1/1' -and -not $tZ[0][0].Post.Zone) "Read-ScpFile -IdxJoin -NoIndexZone (--fake-index) : $(Get-FileDr $tZ 0) (1/1/1), zone non posee"
Chk 'F4' ((Get-FileDr $tC 0) -ceq '1/1/1' -and (Get-FileDr $tC 2) -ceq '1/1/1' -and $null -eq $tC[0][0].PSObject.Properties['Post']) "calibration (cellsPerRev 24 000), meme avec -IdxJoin : trous bruts $(Get-FileDr $tC 0) et $(Get-FileDr $tC 2) (1/1/1), aucun post-traitement"

'--- L : ligne du journal'
$script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
$kJ = "{0} trou(s) de signal au raccord d'écriture près de l'index, non compté(s), sur {1} piste(s) : {2}. Un seul par tour, jusqu'à {3} µs de long et à {4} µs de l'index au plus, retrouvé à la même position aux autres tours : raccord laissé par le duplicateur d'une disquette du commerce ; un petit défaut fixe du support à cet endroit y passerait aussi."
$expFr = "5 trou(s) de signal au raccord d'écriture près de l'index, non compté(s), sur 2 piste(s) : 10.0, 11.1. Un seul par tour, jusqu'à 29,1 µs de long et à 162 µs de l'index au plus, retrouvé à la même position aux autres tours : raccord laissé par le duplicateur d'une disquette du commerce ; un petit défaut fixe du support à cet endroit y passerait aussi."
$expEn = '5 signal gap(s) at the write splice near the index, not counted, on 2 track(s): 10.0, 11.1. One per revolution at most, up to 29.1 µs long and 162 µs from the index, found at the same position in the other revolutions: splice left by the duplicator of a commercial disk; a small fixed media defect at that spot would pass as well.'
$script:Lang = 'fr'; $tFr = Get-ScpIdxJoinText 5 @('10.0', '11.1') 29100 162400
$colFr = @([string](Get-LogColor ((T 'Mesure : {0}') -f $tFr)))
$script:Lang = 'en'; $tEn = Get-ScpIdxJoinText 5 @('10.0', '11.1') 29100 162400
$colEn = @([string](Get-LogColor ((T 'Mesure : {0}') -f $tEn)))
$lineEn = (T 'Mesure : {0}') -f $tEn
$script:Lang = 'fr'
Chk 'L1' ($tFr -ceq $expFr) "texte francais : « $tFr »"
Chk 'L2' ($tEn -ceq $expEn -and $lineEn.StartsWith('Measurement: 5 signal gap(s)')) "texte anglais : « $lineEn »"
Chk 'L3' (($colFr + $colEn) -join ' ' -ceq 'std std') "couleur au journal (vraie Get-LogColor) : mesure, francais puis anglais : $(($colFr + $colEn) -join ' ') (texte courant attendu)"
$vJ = [string]$script:I18n[$kJ]
$phOk = $true; foreach ($ph in '{0}', '{1}', '{2}', '{3}', '{4}') { if (-not $vJ.Contains($ph)) { $phOk = $false } }
Chk 'L4' ($vJ -and $phOk -and $vJ -notmatch '[éèêëàâçùûôîïÉÈÊÀÇ]' -and $script:I18n.ContainsKey('Mesure : {0}')) "cle i18n de la ligne : traduite, {0} a {4} presents, sans accent ; prefixe « Mesure : {0} » traduit"

'--- W : branchement (lecture de la source)'
$calls = @(); $posts = @()
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Sort-Object Name)) {
    $ast = Get-RcAst $f.FullName
    foreach ($c in $ast.FindAll({ param($x) $x -is $tCmd -and ($x.GetCommandName() -eq 'Read-ScpFile' -or $x.GetCommandName() -eq 'Set-ScpTrackPost') }, $true)) {
        $fn = $c.Parent; while ($fn -and $fn -isnot $tFn) { $fn = $fn.Parent }
        $where = "$($f.Name.Substring(0, 3)):$(if ($fn) { $fn.Name } else { '-' })"
        $hasJ = @($c.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.CommandParameterAst] -and $_.ParameterName -eq 'IdxJoin' }).Count -gt 0
        if ($c.GetCommandName() -eq 'Read-ScpFile') { $calls += "$where$(if ($hasJ) { '+IdxJoin' })" } else { $posts += "$where/$($c.CommandElements.Count - 1)" }
    }
}
$withJ = @($calls | Where-Object { $_.EndsWith('+IdxJoin') } | Sort-Object)
$noJ = @($calls | Where-Object { -not $_.EndsWith('+IdxJoin') } | Sort-Object)
Chk 'W1' (($withJ -join ', ') -ceq '190:Complete-AlignReread+IdxJoin, 190:Invoke-AlignAnalysis+IdxJoin, 300:Complete-RestoreRead+IdxJoin') "Read-ScpFile -IdxJoin : $($withJ -join ', ') (mesure 190, 12.15 rc2 (D5) relecture des pistes en erreur de la mesure 190, original d une restauration 300)"
Chk 'W2' (@($noJ | Where-Object { $_ -like '170:*' }).Count -eq 5 -and @($noJ | Where-Object { $_ -like '185:*' }).Count -eq 2 -and @($noJ | Where-Object { $_ -like '140:*' }).Count -eq 1 -and @($noJ | Where-Object { $_ -like '270:*' }).Count -eq 1 -and @($noJ | Where-Object { $_ -like '300:*' }).Count -eq 0) "sans -IdxJoin : $($noJ -join ', ') (controle apres ecriture 170 x 5 : 12.15 rc2 (A4) relecture avec -JoinRef et relecture sans la tolerance (Set-ContentJoinTolGuard), 12.15 rc3 relecture avec la tolerance libre (idem), copie d une restauration comprise, detection du format 185 x 2, image a ecrire 140, calibration 270 ; aucun dans 300)"
# Aucune mention de la regle dans les modules qui ne l appliquent pas (texte brut, commentaires compris)
$noRule = @()
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^(140|170|185|2[6-9]\d)-' } | Sort-Object Name)) {
    $tx = [System.IO.File]::ReadAllText($f.FullName)
    foreach ($w in 'IdxJoin', 'JoinDrop', 'Get-ScpIdxJoinText') { if ($tx.Contains($w)) { $noRule += "$($f.Name.Substring(0, 3)):$w" } }
}
$nW3 = @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^(140|170|185)-' }).Count
Chk 'W3' ($nW3 -eq 3 -and $noRule.Count -eq 0 -and ($posts -join ', ') -ceq '190:Read-ScpFile/5') "controle apres ecriture (170), detection du format (185), image a ecrire (140), calibration (260 a 299) : $nW3 modules nommes trouves (3), mentions d IdxJoin, JoinDrop ou Get-ScpIdxJoinText : $(if ($noRule.Count) { $noRule -join ', ' } else { 'aucune' }) ; appels de Set-ScpTrackPost : $($posts -join ', ') (Read-ScpFile seul, 5 arguments : 12.15 rc2 (A4) plages du raccord de l original)"
$ia = $f190['Invoke-AlignAnalysis'].Extent.Text
$okW4 = ($ia.Contains('if ($m.JoinDrop -gt 0) { $jn += [int]$m.JoinDrop; $jt += $lab;') -and $ia.Contains('if ($jn -gt 0) { Append-Log ((T "Mesure : {0}") -f (Get-ScpIdxJoinText $jn $jt $jm $jf)) }') -and
         $ia.IndexOf('if ($jn -gt 0) {') -gt $ia.IndexOf('if (-not $script:AlignLoop -or [int]$script:QualView.Pass -le 1) {') -and
         $ia.IndexOf('if ($m.JoinDrop -gt 0)') -gt $ia.IndexOf('$nsL += $lab; continue'))
Chk 'W4' $okW4 'mesure : trous recueillis apres les pistes sans signal, ligne a la premiere passe seulement'
# 12.15 : restauration (lecture de la source, en complement de R) : cumul dans la boucle des pistes, ligne apres celle
# du bilan de l original (donc apres le test de refus)
$crr = @((Get-RcAst (Join-Path $mods '300-fn-restauration.ps1')).FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Complete-RestoreRead' }, $false))
$cr = if ($crr.Count -eq 1) { $crr[0].Extent.Text } else { '' }
$iCum = $cr.IndexOf('if ([int]$m.JoinDrop -gt 0) { $jn += [int]$m.JoinDrop; $jt += $key;')
$iLine = $cr.IndexOf('if ($jn -gt 0) { Append-Log ((T "Restauration : {0}") -f (Get-ScpIdxJoinText $jn $jt $jm $jf)) }')
$iSum = $cr.IndexOf('Append-Log ((T "Restauration : flux de l''original, {0}.") -f "$txt")')
$iRef = $cr.IndexOf('if ($sane -eq 0 -or $crit * 2 -gt $n) {')
Chk 'W5' ($iCum -gt $cr.IndexOf('$m = Get-TrackMetrics $t[$tn]; $n++') -and $iCum -lt $iRef -and $iLine -gt $iSum -and $iSum -gt $iRef -and $iRef -gt 0) "restauration (300) : cumul des trous ecartes dans la boucle des pistes (position $iCum), ligne « Restauration : » apres le bilan ($iLine > $iSum) et apres le test de refus ($iRef)"
# 12.15 (lot 2b) : remise de la piste qui garde un autre trou juste apres ses metriques, avant le niveau et le cumul ;
# Undo-ScpIdxJoinDrop appelee de 300 seulement (ni la mesure, 190, ni le controle de la copie, 170)
$iMet = $cr.IndexOf('$m = Get-TrackMetrics $t[$tn]; $n++')
$iUndo = $cr.IndexOf('if ([int]$m.JoinDrop -gt 0 -and [double]$m.Dr -gt 0) { if (Undo-ScpIdxJoinDrop $t[$tn]) { $m = Get-TrackMetrics $t[$tn]; $undone = $true } }')   # 12.15 rc2 (A4) : $undone
$iLv = $cr.IndexOf('$lv = if ($m.Bad) { 2 }')
$undoCalls = @()
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Sort-Object Name)) {
    foreach ($c in (Get-RcAst $f.FullName).FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Undo-ScpIdxJoinDrop' }, $true)) {
        $fn = $c.Parent; while ($fn -and $fn -isnot $tFn) { $fn = $fn.Parent }
        $undoCalls += "$($f.Name.Substring(0, 3)):$(if ($fn) { $fn.Name } else { '-' })"
    }
}
Chk 'W6' ($iMet -gt 0 -and $iUndo -gt $iMet -and $iUndo -lt $iLv -and $iLv -lt $iCum -and ($undoCalls -join ', ') -ceq '300:Complete-RestoreRead') "restauration (300) : remise de la piste au raccord et a un autre trou (position $iUndo) apres ses metriques ($iMet), avant son niveau ($iLv) et le cumul ($iCum) ; appels de Undo-ScpIdxJoinDrop : $($undoCalls -join ', ') (300:Complete-RestoreRead seul)"

'--- R : jugement de l original d une restauration, avec la regle (12.15 ; vraie Complete-RestoreRead, copie de flux)'
# Vraie Complete-RestoreRead (300) sur des fichiers SCP ecrits par le test ; Test-SrcOverErr (170), Sort-TrackKeys (150),
# Set-RestoreRepRules et Get-RestoreKeepCyls (300) reels ; bouchons : Set-RsStep, Fail-Restore, Enter-RestoreWait (appels
# releves), Test-ScpHighDensity (faux : flux double densite). Attendus a la main (Get-HealthLevel, seuils Standard : SAIN
# sans trou, A SURVEILLER a 1 trou par tour au plus, CRITIQUE au-dela) : piste 0.0 raccord seul (1 trou par tour), 0.1
# raccord et trou au milieu du tour (2), 1.0 sans trou. Index reel (zone posee), regle appliquee (12.15) : raccord ecarte
# a chaque tour sur 0.0 seule (3 trous, 25,0 us, 300 us de l index) : 0.0 saine ; 0.1 garde un autre trou, donc jugee
# comme en 12.14 (critique, garde inchangee) ; 1.0 saine, soit 3/2/0/1, etape 1 « warn ». Index simule (-NoIndexZone) : zone non posee, regle sans
# effet : 3/1/1/1 comme en 12.14. Original aux seuls raccords (0.0 a 300 us, 0.1 a 80 us avant l index) : 2/2/0/0
# avec un index reel ; refuse avec un index simule (aucune piste saine)
# 12.15 rc2 : Get-RestoreEdgeGroup (B6), appelee par Complete-RestoreRead (sans RestoreEdgeMin, chargee sans 040 : aucun conseil)
foreach ($pair in @(@('300-fn-restauration.ps1', 'Complete-RestoreRead'), @('300-fn-restauration.ps1', 'Set-RestoreRepRules'), @('300-fn-restauration.ps1', 'Get-RestoreKeepCyls'), @('300-fn-restauration.ps1', 'Get-RestoreEdgeGroup'), @('170-fn-controle-ecriture.ps1', 'Test-SrcOverErr'), @('150-fn-pistes-densite.ps1', 'Sort-TrackKeys'))) {
    $fd = @((Get-RcAst (Join-Path $mods $pair[0])).FindAll({ param($x) $x -is $tFn -and $x.Name -eq $pair[1] }, $false))
    if ($fd.Count -ne 1) { throw "fonction $($pair[1]) introuvable dans $($pair[0])" }
    $genR = Join-Path $here "gen-raccord-$($pair[1]).ps1"
    [System.IO.File]::WriteAllText($genR, $fd[0].Extent.Text + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
    . $genR
    Remove-Item -LiteralPath $genR -Force
}
$script:JitterStdOk = 120.0; $script:JitterStdWatch = 250.0
$script:RsCalls = New-Object System.Collections.Generic.List[string]
function Set-RsStep([int]$i, [string]$st, [string]$d = '') { $script:RsCalls.Add("step $i $st") }
function Fail-Restore([int]$i, [string]$msg) { $script:RsCalls.Add("fail $i $msg") }
function Enter-RestoreWait([string]$extra) { $script:RsCalls.Add('wait') }
function Test-ScpHighDensity([string]$path) { return $false }
function Get-RcShort([string]$s, [int]$n) { if ($s.Length -le $n) { return $s }; return $s.Substring(0, $n) + '...' }
$both = New-JoinRev @{ 75 = 25000 } @{} @{ 10000 = 25000 }
$fR1 = Join-Path $here 'raccord-restauration-1.scp'; $fR2 = Join-Path $here 'raccord-restauration-2.scp'
Write-RcScp $fR1 @{ 0 = $cases['J1'][0]; 1 = @($both, $both, $both); 2 = (Get-Rev3) } 3 0x01
Write-RcScp $fR2 @{ 0 = $cases['J1'][0]; 1 = $cases['J7'][0] } 3 0x01
function Invoke-RcRestore([string]$path, [bool]$fake) {
    $script:RsCalls.Clear(); $script:RLog.Clear(); $script:GwCapture = $null
    $script:Restore = @{ Orig = $path; Mode = 'flux'; FakeIndex = $fake; Choice = 'flux'; Drive = 'ALPHA'; FluxWhy = '' }
    Complete-RestoreRead
    $rd = $script:Restore.Read
    $lg = @($script:RLog)
    return @{ Calls = (@($script:RsCalls) -join ' | '); Read = $rd; Crit = $(if ($rd) { (@($rd.CritKeys.Keys | Sort-Object)) -join ',' } else { '' })
              Cnt = $(if ($rd) { "$($rd.Tracks)/$($rd.Sane)/$($rd.Watch)/$($rd.Crit)" } else { 'aucun' }); Log = $lg
              Raccord = @($lg | Where-Object { $_.Contains('raccord') })
              Join = @($lg | Where-Object { ($_.StartsWith('Restauration : ') -and $_.Contains("trou(s) de signal au raccord d'écriture")) -or ($_.StartsWith('Restore: ') -and $_.Contains('signal gap(s) at the write splice')) }) }
}
function Get-RcJoinLine([string]$n, [string]$nt, [string]$tl, [string]$max, [string]$far) {
    # Texte attendu, ecrit en entier (cle de Get-ScpIdxJoinText, 190)
    return "Restauration : $n trou(s) de signal au raccord d'écriture près de l'index, non compté(s), sur $nt piste(s) : $tl. Un seul par tour, jusqu'à $max µs de long et à $far µs de l'index au plus, retrouvé à la même position aux autres tours : raccord laissé par le duplicateur d'une disquette du commerce ; un petit défaut fixe du support à cet endroit y passerait aussi."
}
function Test-RcAfterSum($res, [string]$sum) {
    # La ligne du raccord suit immediatement la ligne du bilan de l original
    $i = [array]::IndexOf([string[]]$res.Log, $sum)
    return ($i -ge 0 -and $i + 1 -lt $res.Log.Count -and $res.Log[$i + 1] -ceq [string]$res.Join[0])
}
$rA = Invoke-RcRestore $fR1 $false; $rB = Invoke-RcRestore $fR1 $true
$sumA = "Restauration : flux de l'original, 3 pistes : 2 saines, 0 à surveiller, 1 critiques."
# Lot 2b : 0.0 (J1) : 3 trous ecartes ; 0.1 (raccord et trou au milieu, 2 trous par tour) : jugee comme en 12.14,
# critique, ses 3 raccords hors de la ligne ; plus long 25 000 ns, plus lointain 300 000 ns
$expA = Get-RcJoinLine '3' '1' '0.0' '25,0' '300'
Chk 'R1' ($rA.Cnt -ceq '3/2/0/1' -and $rA.Crit -ceq '0.1' -and $rA.Calls -ceq 'step 0 ok | step 1 run | step 1 warn | wait' -and $rA.Join.Count -eq 1 -and [string]$rA.Join[0] -ceq $expA -and $rA.Raccord.Count -eq 1 -and (Test-RcAfterSum $rA $sumA)) "index reel, zone posee : pistes/saines/a surveiller/critiques $($rA.Cnt) (3/2/0/1 : 0.0 au seul raccord saine, 0.1 raccord et trou au milieu critique comme en 12.14), CritKeys « $($rA.Crit) » (0.1), appels « $($rA.Calls) » (etape 1 warn), ligne du raccord $($rA.Join.Count) (1, 3 trous sur 0.0 seule), juste apres le bilan : « $(Get-RcShort ([string]$rA.Join[0]) 110) »"
Chk 'R2' ($rB.Cnt -ceq '3/1/1/1' -and $rB.Crit -ceq '0.1' -and $rB.Calls -ceq 'step 0 ok | step 1 run | step 1 warn | wait' -and $rB.Join.Count -eq 0 -and $rB.Raccord.Count -eq 0) "index simule (regle sans effet, comme en 12.14) : $($rB.Cnt) (3/1/1/1), CritKeys « $($rB.Crit) » (0.1), appels « $($rB.Calls) » (etape 1 warn), ligne du raccord $($rB.Join.Count) (0)"
# R11 (lot 2b) : raccord aux 3 tours et autre trou dans UN seul tour (cas L, J12 : trou de 30 us au milieu du tour 1) :
# trous bruts 1/2/1 (Dr 4/3 : critique en 12.14) ; la regle laisserait 0/1/0 (a surveiller) : remise, critique, dans
# CritKeys, Rep.Ignore et les cylindres gardes, aucune ligne. R12 : raccord aux 3 tours et autre trou dans la zone, au
# deuxieme intervalle du tour 1 seulement (4 us apres l index) : deux trous dans la zone au tour 1 (non ecarte), raccord
# ecarte aux tours 0 et 2 : remise, trous bruts 1/2/1, critique. Piste 0.1 sans trou
function Format-RcKeys($h) { if ($h) { return ((@($h.Keys | ForEach-Object { [string]$_ } | Sort-Object)) -join ',') }; return '' }
function Get-RcGuard($res) {
    # Ensembles de garde apres une restauration (Invoke-RcRestore) : listes de la lecture, regles du controle de la copie
    # (vraie Set-RestoreRepRules), cylindres gardes (vraie Get-RestoreKeepCyls), empreinte, MaxCyl
    $rd = $res.Read
    if (-not $rd) { return 'aucune lecture' }
    $script:Rep = @{}
    Set-RestoreRepRules
    $fp = $script:Restore.Finger
    return ("Crit[$(Format-RcKeys $rd.CritKeys)] Weak[$(Format-RcKeys $rd.WeakKeys)] Unst[$(Format-RcKeys $rd.UnstKeys)] NoMeas[$(Format-RcKeys $rd.NoMeas)] Over[$(Format-RcKeys $rd.OverKeys)] " +
            "Ignore[$(if ($script:Rep.ContainsKey('Ignore')) { Format-RcKeys $script:Rep.Ignore })] SrcWeak[$(Format-RcKeys $script:Rep.SrcWeak)] SrcOver[$(Format-RcKeys $script:Rep.SrcOver)] NoJudge[$(Format-RcKeys $script:Rep.NoJudge)] " +
            "Keep[$((@(Get-RestoreKeepCyls)) -join ',')] Fp[$(if ($fp) { "$($fp.Tn):$($fp.Fp.Count)" })] MaxCyl[$($rd.MaxCyl)]")
}
$fR11 = Join-Path $here 'raccord-restauration-11.scp'
Write-RcScp $fR11 @{ 0 = $cases['J12'][0]; 1 = (Get-Rev3) } 3 0x01
$rK = Invoke-RcRestore $fR11 $false; $gK = Get-RcGuard $rK
Chk 'R11' ($rK.Cnt -ceq '2/1/0/1' -and $rK.Crit -ceq '0.0' -and $rK.Join.Count -eq 0 -and $rK.Raccord.Count -eq 0 -and $gK.Contains('Ignore[0.0]') -and $gK.Contains('Keep[0]') -and $rK.Calls -ceq 'step 0 ok | step 1 run | step 1 warn | wait') "raccord aux 3 tours, autre trou au tour 1 seulement (loin de l index) : $($rK.Cnt) (2/1/0/1 : critique comme en 12.14), CritKeys « $($rK.Crit) » (0.0), ligne du raccord $($rK.Join.Count) (0), garde « $gK »"
$fR12 = Join-Path $here 'raccord-restauration-12.scp'
Write-RcScp $fR12 @{ 0 = @((New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 1 = 25000; 75 = 25000 }), (New-JoinRev @{ 75 = 25000 })); 1 = (Get-Rev3) } 3 0x01
$rL = Invoke-RcRestore $fR12 $false; $gL = Get-RcGuard $rL
Chk 'R12' ($rL.Cnt -ceq '2/1/0/1' -and $rL.Crit -ceq '0.0' -and $rL.Join.Count -eq 0 -and $gL.Contains('Ignore[0.0]') -and $gL.Contains('Keep[0]')) "raccord aux 3 tours, autre trou dans la zone (deuxieme intervalle du tour 1) : $($rL.Cnt) (2/1/0/1), CritKeys « $($rL.Crit) » (0.0), ligne du raccord $($rL.Join.Count) (0), garde « $gL »"
# R13 : raccord seul dans 2 tours (tours 0 et 1, intervalle de 10 us au tour 2) et dans 3 tours : saines, 5 trous ecartes
$fR13 = Join-Path $here 'raccord-restauration-13.scp'
Write-RcScp $fR13 @{ 0 = @((New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 75 = 25000 }), (New-JoinRev @{ 75 = 10000 })); 1 = $cases['J1'][0]; 2 = (Get-Rev3) } 3 0x01
$rM = Invoke-RcRestore $fR13 $false
Chk 'R13' ($rM.Cnt -ceq '3/3/0/0' -and $rM.Join.Count -eq 1 -and [string]$rM.Join[0] -ceq (Get-RcJoinLine '5' '2' '0.0, 0.1' '25,0' '300')) "raccord seul dans 2 tours (0.0) et dans 3 tours (0.1) : $($rM.Cnt) (3/3/0/0), ligne du raccord : « $(Get-RcShort ([string]$rM.Join[0]) 70) »"
$rC = Invoke-RcRestore $fR2 $false; $rD = Invoke-RcRestore $fR2 $true
# 0.0 (J1) : 3 trous ecartes a 300 us ; 0.1 (J7) : 3 a 80 us avant l index ; plus lointain : 300 us
$expC = Get-RcJoinLine '6' '2' '0.0, 0.1' '25,0' '300'
Chk 'R3' ($rC.Cnt -ceq '2/2/0/0' -and $rC.Calls -ceq 'step 0 ok | step 1 run | step 1 ok | wait' -and $rC.Join.Count -eq 1 -and [string]$rC.Join[0] -ceq $expC -and (Test-RcAfterSum $rC "Restauration : flux de l'original, 2 pistes : 2 saines, 0 à surveiller, 0 critiques.")) "original aux seuls raccords, index reel : $($rC.Cnt) (2/2/0/0, accepte ; refuse en 12.14), appels « $($rC.Calls) », ligne du raccord $($rC.Join.Count) (1, 6 trous sur 0.0 et 0.1)"
Chk 'R4' ($rD.Cnt -ceq 'aucun' -and $rD.Calls.StartsWith('step 0 ok | step 1 run | fail 1 lecture sans données exploitables : 0 piste(s) critique(s) sur 2.') -and -not $rD.Calls.Contains('wait') -and $rD.Join.Count -eq 0 -and $rD.Raccord.Count -eq 0) "meme original, index simule : comptes $($rD.Cnt) (aucun), appels « $(Get-RcShort $rD.Calls 120) » (refus, comme en 12.14), ligne du raccord $($rD.Join.Count) (0)"
# R5 : un seul trou ecarte (cas J15 : trou au tour 0, partenaires de 9,0 us aux tours 1 et 2), piste 1.0 sans trou
$fR5 = Join-Path $here 'raccord-restauration-5.scp'
Write-RcScp $fR5 @{ 0 = $cases['J15'][0]; 1 = (Get-Rev3) } 3 0x01
$rE = Invoke-RcRestore $fR5 $false
$expE = Get-RcJoinLine '1' '1' '0.0' '25,0' '300'
Chk 'R5' ($rE.Cnt -ceq '2/2/0/0' -and $rE.Calls -ceq 'step 0 ok | step 1 run | step 1 ok | wait' -and $rE.Join.Count -eq 1 -and [string]$rE.Join[0] -ceq $expE) "un seul trou ecarte (tour 0 seulement) : $($rE.Cnt) (2/2/0/0), ligne du raccord $($rE.Join.Count) (1) : « $(Get-RcShort ([string]$rE.Join[0]) 60) »"
# R6 : trous hors de la regle sur l original, comptes, aucune ligne : 0.0 trou de 33 us a 300 us (plus de 32 us, 1 par
# tour : a surveiller) ; 0.1 deux trous dans la zone (J5, 2 par tour : critique) ; 1.0 trou a 1,5 ms de l index (J6 : a
# surveiller) ; 1.1 trou dans un seul tour (J3, 1/3 par tour : a surveiller) ; 2.0 trou au premier intervalle du seul
# tour 1, tour 0 dispense, tour 2 sans trou (vu dans un seul tour : 1/3, a surveiller) ; 2.1 sans trou
$fR6 = Join-Path $here 'raccord-restauration-6.scp'
$r33 = Get-Rev3 @{ 75 = 33000 }
$one = @($plain, (New-JoinRev @{ 0 = 25000 }), $plain)
Write-RcScp $fR6 @{ 0 = $r33; 1 = $cases['J5'][0]; 2 = $cases['J6'][0]; 3 = $cases['J3'][0]; 4 = $one; 5 = (Get-Rev3) } 3 0x01
$rF = Invoke-RcRestore $fR6 $false
Chk 'R6' ($rF.Cnt -ceq '6/1/4/1' -and $rF.Crit -ceq '0.1' -and $rF.Calls -ceq 'step 0 ok | step 1 run | step 1 warn | wait' -and $rF.Join.Count -eq 0 -and $rF.Raccord.Count -eq 0) "trous hors regle, index reel (33 us ; deux dans la zone ; a 1,5 ms ; dans un seul tour ; premier intervalle d un seul tour) : $($rF.Cnt) (6/1/4/1), CritKeys « $($rF.Crit) » (0.1), appels « $($rF.Calls) », ligne du raccord $($rF.Join.Count) (0)"
# R7 : un seul tour lu (SCP a 1 tour) : aucun autre tour pour retrouver le raccord : compte (0.0 a surveiller)
$fR7 = Join-Path $here 'raccord-restauration-7.scp'
Write-RcScp $fR7 @{ 0 = $cases['J11'][0]; 1 = @(, $plain) } 1 0x01
$rG = Invoke-RcRestore $fR7 $false
Chk 'R7' ($rG.Cnt -ceq '2/1/1/0' -and $rG.Join.Count -eq 0 -and $rG.Raccord.Count -eq 0 -and $rG.Calls.EndsWith('| wait')) "un seul tour lu, trou de 25 us a 300 us : $($rG.Cnt) (2/1/1/0 : compte, piste a surveiller), appels « $($rG.Calls) », ligne du raccord $($rG.Join.Count) (0)"
# R8 : vraies Set-RestoreRepRules et Get-RestoreKeepCyls apres R1 (index reel) et R2 (index simule) : 0.1 (raccord et
# trou au milieu) reste ignoree au controle de la copie et gardee sur une disquette identique a l original, avec l index
# reel comme avec l index simule (lot 2b de la 12.15 : la regle ne reduit jamais la garde d un original)
function Get-RcRules([string]$path, [bool]$fake) {
    [void](Invoke-RcRestore $path $fake)
    $script:Rep = @{}
    Set-RestoreRepRules
    $ig = if ($script:Rep.ContainsKey('Ignore') -and $script:Rep.Ignore) { (@($script:Rep.Ignore.Keys | Sort-Object)) -join ',' } else { '' }
    return "Ignore [$ig] ; gardes [$((@(Get-RestoreKeepCyls)) -join ',')]"
}
$kA = Get-RcRules $fR1 $false; $kB = Get-RcRules $fR1 $true
Chk 'R8' ($kA -ceq 'Ignore [0.1] ; gardes [0]' -and $kB -ceq 'Ignore [0.1] ; gardes [0]') "regles du controle de la copie (lot 2b : garde jamais reduite) : index reel « $kA » (0.1, raccord et trou au milieu, ignoree, cylindre 0 garde, comme en 12.14) ; index simule « $kB » (de meme)"
# R9 : lecture du controle de la copie (170 : Read-ScpFile sans -IdxJoin, zone posee) sur le meme flux : le raccord y
# compte toujours (0.0 : 1 trou par tour, a surveiller ; 0.1 : 2, critique)
$tK = Read-ScpFile $fR1 -NoIndexZone:$false
$mK0 = Get-TrackMetrics $tK[0]; $mK1 = Get-TrackMetrics $tK[1]
Chk 'R9' ((Get-FileDr $tK 0) -ceq '1/1/1' -and $mK0.Level -eq 1 -and [int]$mK0.JoinDrop -eq 0 -and (Get-FileDr $tK 1) -ceq '2/2/2' -and $mK1.Level -eq 2 -and $tK[0][0].Post.Zone) "controle de la copie (sans la regle) sur le meme flux : 0.0 trous $(Get-FileDr $tK 0) (1/1/1), Level $($mK0.Level) (1) ; 0.1 trous $(Get-FileDr $tK 1) (2/2/2), Level $($mK1.Level) (2) ; zone posee"
# R10 : ligne en anglais et couleur au journal (vraie Get-LogColor : texte courant), francais et anglais
$colR = @([string](Get-LogColor ([string]$rA.Join[0])))
$script:Lang = 'en'; $rH = Invoke-RcRestore $fR1 $false; $script:Lang = 'fr'
$colR += @([string](Get-LogColor ([string]$rH.Join[0])))
Chk 'R10' ($rH.Join.Count -eq 1 -and ([string]$rH.Join[0]).StartsWith('Restore: 3 signal gap(s) at the write splice near the index, not counted, on 1 track(s): 0.0. One per revolution at most, up to 25.0 µs long and 300 µs from the index') -and ($colR -join ' ') -ceq 'std std') "anglais : « $(Get-RcShort ([string]$rH.Join[0]) 90) » ; couleurs francais puis anglais : $($colR -join ' ') (std std)"

'--- P : propriete, garde de l original jamais reduite (matrice enumeree)'
# Reference « sans la regle » : la vraie Complete-RestoreRead lue dans 300, sans -IdxJoin a la lecture de l original
# (chemin de la 12.14 : sans le switch, aucun trou ecarte, cumul et remise sans effet), renommee ; avec -Before, aussi la
# Complete-RestoreRead d avant, renommee. Chaque original : piste 0.0 de la combinaison, piste 0.1 sans trou (saine :
# jamais refuse, niveau de 0.0 lu dans les comptes). Raccord : trou de la duree a 300 us de l index aux k premiers
# tours, intervalle de 10 us au meme endroit aux autres (k = 0 : rien) ; autre trou de 25 us : dans la zone a 621 us de
# l index ou au milieu du tour, au tour 1 seulement ou aux 3 tours. Attendu a la main : niveau change (« a surveiller »
# -> « saine », une ligne du raccord sur 0.0) pour k >= 1, duree <= 32 us et aucun autre trou (6 cas), et pour k = 0
# avec un trou aux 3 tours a 621 us (seul de la zone a chaque tour : c est alors lui le raccord, 3 cas) ; ailleurs,
# memes comptes et aucune ligne
$crText = $crr[0].Extent.Text
$nIdx = ([regex]::Matches($crText, [regex]::Escape(' -IdxJoin }'))).Count
$genP = Join-Path $here 'gen-raccord-ref.ps1'
[System.IO.File]::WriteAllText($genP, $crText.Replace('function Complete-RestoreRead {', 'function Complete-RestoreReadRef {').Replace(' -IdxJoin }', ' }') + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
. $genP
Remove-Item -LiteralPath $genP -Force
$oldOk = $false
if ($Before) {
    $bf3 = Join-Path $Before 'src\modules\300-fn-restauration.ps1'
    if (Test-Path -LiteralPath $bf3) {
        $of = @((Get-RcAst $bf3).FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Complete-RestoreRead' }, $false))
        if ($of.Count -eq 1) {
            $genO = Join-Path $here 'gen-raccord-old.ps1'
            [System.IO.File]::WriteAllText($genO, $of[0].Extent.Text.Replace('function Complete-RestoreRead {', 'function Complete-RestoreReadOld {') + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
            . $genO
            Remove-Item -LiteralPath $genO -Force
            $oldOk = $true
        }
    }
}
function Invoke-RcRestoreAs([string]$path, [string]$which) {
    # Comme Invoke-RcRestore, avec la fonction de reference (Ref : sans -IdxJoin ; Old : celle de -Before)
    $script:RsCalls.Clear(); $script:RLog.Clear(); $script:GwCapture = $null
    $script:Restore = @{ Orig = $path; Mode = 'flux'; FakeIndex = $false; Choice = 'flux'; Drive = 'ALPHA'; FluxWhy = '' }
    if ($which -eq 'Old') { Complete-RestoreReadOld } else { Complete-RestoreReadRef }
    $rd = $script:Restore.Read; $lg = @($script:RLog)
    return @{ Calls = (@($script:RsCalls) -join ' | '); Read = $rd; Crit = $(if ($rd) { (@($rd.CritKeys.Keys | Sort-Object)) -join ',' } else { '' })
              Cnt = $(if ($rd) { "$($rd.Tracks)/$($rd.Sane)/$($rd.Watch)/$($rd.Crit)" } else { 'aucun' }); Log = $lg
              Raccord = @($lg | Where-Object { $_.Contains('raccord') }); Join = @($lg | Where-Object { $_.StartsWith('Restauration : ') -and $_.Contains("trou(s) de signal au raccord d'écriture") }) }
}
function Get-RcLevel([string]$cnt) {
    # Niveau de la piste 0.0 d apres les comptes « 2/saines/a surveiller/critiques » (0.1 toujours saine)
    switch ($cnt) { '2/2/0/0' { return 0 } '2/1/1/0' { return 1 } '2/1/0/1' { return 2 } default { return -1 } }
}
function New-RcPropRevs([int]$k, [string]$other, [int]$dur) {
    $revs = @()
    for ($r = 0; $r -lt 3; $r++) {
        $h = @{}; $mid = @{}
        if ($k -gt 0) { $h[75] = $(if ($r -lt $k) { $dur } else { 10000 }) }
        $inO = ($other.EndsWith('3') -or ($other.EndsWith('1') -and $r -eq 1))
        if ($inO -and $other.StartsWith('zone')) { $h[150] = 25000 }
        if ($inO -and $other.StartsWith('loin')) { $mid[10000] = 25000 }
        $revs += , (New-JoinRev $h @{} $mid)
    }
    return , $revs
}
$fP = Join-Path $here 'raccord-propriete.scp'
$pN = 0; $pGuard = @(); $pLevel = @(); $pOracle = @(); $pOld = @(); $pChanged = @()
foreach ($k in 0, 1, 2, 3) {
    foreach ($other in 'aucun', 'zone1', 'zone3', 'loin1', 'loin3') {
        foreach ($dur in 20000, 29000, 33000) {
            $id = "k$k/$other/$($dur / 1000)us"; $pN++
            Write-RcScp $fP @{ 0 = (New-RcPropRevs $k $other $dur); 1 = (Get-Rev3) } 3 0x01
            $rN = Invoke-RcRestore $fP $false; $gN = Get-RcGuard $rN
            $rR = Invoke-RcRestoreAs $fP 'Ref'; $gR = Get-RcGuard $rR
            if ($gN -cne $gR) { $pGuard += "$id ($gN <> $gR)" }
            $lN = Get-RcLevel $rN.Cnt; $lR = Get-RcLevel $rR.Cnt
            $chg = ($lN -ne $lR)
            if ($lN -lt 0 -or $lR -lt 0 -or ($chg -and -not ($lR -eq 1 -and $lN -eq 0)) -or ($chg -ne ($rN.Join.Count -eq 1)) -or $rR.Join.Count -ne 0 -or
                ($chg -and -not ([string]$rN.Join[0]).Contains('sur 1 piste(s) : 0.0.'))) { $pLevel += "$id (avec $($rN.Cnt), sans $($rR.Cnt), ligne $($rN.Join.Count))" }
            $exp = (($k -ge 1 -and $dur -le 32000 -and $other -eq 'aucun') -or ($k -eq 0 -and $other -eq 'zone3'))
            if ($chg) { $pChanged += $id }
            if ($chg -ne $exp) { $pOracle += "$id (change $chg, attendu $exp)" }
            if ($oldOk) {
                $rO = Invoke-RcRestoreAs $fP 'Old'; $gO = Get-RcGuard $rO
                if ($gO -cne $gN -or $rO.Cnt -cne $rR.Cnt -or $rO.Raccord.Count -ne 0) { $pOld += "$id ($gO, $($rO.Cnt))" }
            }
        }
    }
}
Chk 'P1' ($nIdx -eq 1 -and $pN -eq 60 -and $pGuard.Count -eq 0) "$pN originaux (60), reference sans -IdxJoin ($nIdx appel remplace, 1) : ensembles de garde egaux avec et sans la regle ; en defaut : $(if ($pGuard.Count) { Get-RcShort ($pGuard -join ' ; ') 400 } else { 'aucun' })"
Chk 'P2' ($pLevel.Count -eq 0) "niveau de la piste inchange ou « a surveiller » -> « saine », ligne du raccord (sur 0.0 seule) si et seulement si le niveau change, aucune sans la regle ; en defaut : $(if ($pLevel.Count) { Get-RcShort ($pLevel -join ' ; ') 400 } else { 'aucun' })"
Chk 'P3' ($pOracle.Count -eq 0 -and $pChanged.Count -eq 9) "niveau change pour $($pChanged.Count) combinaison(s) (9 attendues a la main) : $($pChanged -join ', ') ; ecarts a l attendu : $(if ($pOracle.Count) { $pOracle -join ' ; ' } else { 'aucun' })"
if ($oldOk) { Chk 'P4' ($pOld.Count -eq 0) "Complete-RestoreRead d avant (-Before) : memes ensembles de garde que la nouvelle, memes comptes que la reference sans -IdxJoin, aucune ligne du raccord, $pN originaux ; en defaut : $(if ($pOld.Count) { Get-RcShort ($pOld -join ' ; ') 400 } else { 'aucun' })" }
else { '  P4 saute (-Before absent ou sans Complete-RestoreRead)' }

foreach ($p in @($gen, $fS, $fR1, $fR2, $fR5, $fR6, $fR7, $fR11, $fR12, $fR13, $fP)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$nk = ''; if ($script:Fail) { $nk = ' ; non conformes : ' + (@($script:FailIds) -join ', ') }
"=== bilan logic-qualite-raccord : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
