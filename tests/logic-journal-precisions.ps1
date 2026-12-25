param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 (D8-c, D8-d, D8-f, D8-h) : lignes du journal plus exactes.
#  JP1 vraie Get-WriteStopEraseText (170) : arret pendant l effacement haute frequence qui precede une ecriture (passe 1,
#      2 et 8 sur 8 ; effacement en une passe) ; rien quand une piste est deja ecrite, quand la commande en cours n est pas
#      un effacement, quand la file d ecriture est vide (effacement de l onglet Outils), ou pour l effacement d une passe
#      de reecriture du controle ; anglais ;
#  JP2 vraie Stop-WriteCheck (170) avec -Erasing : verdict « rien n a ete ecrit », ni « Controle apres ecriture
#      interrompu. » ni la ligne du contenu non verifie ; sans -Erasing : lignes de la rc1 ;
#  JP3 (statique) bouton « Arreter » (540) : gw arrete, sortie encore dans le tube lue (200 ms au plus) avant les lignes de
#      l interruption ; texte de l arret pendant l effacement calcule avant que la file soit videe, ecrit apres le
#      controle, avant « *** Interrompu par l utilisateur *** » ;
#  JP4 pistes nommees des intervalles hors classe reproductibles (190 mesure, 170 controle) : 1, 12 et 13 pistes (liste
#      tronquee a 12), francais et anglais, avec la vraie Format-TrackList ;
#  JP5 vraie Invoke-ContentAnalysis (276) apres la 3e passe : 4e passe pour une tete (k 1,2), pour deux tetes, ou aucune :
#      ligne de la raison puis ligne qui dit d ou vient le facteur retenu, une fois ; aucune sans 4e passe ;
#  JP6 (cloture de l etape 1, D8-d) gestionnaire reel du bouton « Arreter » (540, corps recopie par l arbre syntaxique)
#      avec les vraies Read-GwOutput et Drain-GwReader (110) : trois lignes de gw deja recues (lecteur de texte en memoire,
#      taches de lecture terminees) ecrites AVANT « *** Interrompu par l utilisateur *** » ; tache de lecture encore en
#      attente : aucune attente, rien d ecrit, ligne de l interruption quand meme. rc1 : lignes jamais lues par le bouton.
# Fonctions reelles extraites par l arbre syntaxique ; bouchons pour le reste. Aucun gw, aucune fenetre, aucun processus
# (gw simule par une table : Kill et WaitForExit y echouent, comme le prevoient les try du gestionnaire). Non couvert :
# la temporisation d un vrai processus gw tue.
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$mods = Join-Path $Wt 'src\modules'
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
function Get-JpAst([string]$name) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $mods $name), [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $name : $(@($er)[0].Message)" }
    return $a
}
$fns = @{}
foreach ($m in '150-fn-pistes-densite.ps1', '170-fn-controle-ecriture.ps1', '190-fn-qualite-alignement.ps1', '274-fn-contenu-calcul.ps1', '276-fn-contenu-mesure.ps1') {
    foreach ($fd in (Get-JpAst $m).FindAll({ param($x) $x -is $tFn }, $false)) { $fns[$fd.Name] = $fd }
}
$load = @('Format-TrackList', 'Test-WriteErased', 'Get-WriteErasedOne', 'Get-WriteStopEraseText', 'Stop-WriteCheck', 'Invoke-ContentAnalysis', 'Test-ContentNeedFourth')
$gen = Join-Path $here 'gen-journal-precisions.ps1'
[System.IO.File]::WriteAllText($gen, ((@($load | ForEach-Object { $fns[$_].Extent.Text }) -join "`r`n`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
. $gen
$script:JLog = New-Object System.Collections.Generic.List[string]
$script:Calls = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:JLog.Add($text) }
function Sort-TrackKeys($keys) { return ,@(@($keys) | Where-Object { $_ }) }
function Exit-CheckTab([switch]$Stay) { $script:Calls.Add('Exit-CheckTab') }
function Set-WCalVerdict([string]$text, [string]$kind) { $script:Calls.Add("Set-WCalVerdict $text") }
function Complete-TargetWriteMemory([bool]$ok, $rep = $null) { $script:Calls.Add('Complete-TargetWriteMemory') }
function Set-QualityStale([string]$r) { $script:Calls.Add("Set-QualityStale $r") }
function Stop-Restore([string]$why) { $script:Calls.Add('Stop-Restore') }

'--- JP1 : Get-WriteStopEraseText'
function Set-JpErase([string]$owner, [int]$written, [bool]$isErase, [int]$queue, $pass) {
    $script:EraseLog = @{ Owner = $owner; Round = 0; Erased = @{ '0.0' = $true; '0.1' = $true }; Written = @{} }
    for ($i = 0; $i -lt $written; $i++) { $script:EraseLog.Written["$i.0"] = $true }
    $script:GwIsErase = $isErase
    $script:WriteQueue = New-Object System.Collections.Generic.Queue[string[]]
    for ($i = 0; $i -lt $queue; $i++) { $script:WriteQueue.Enqueue([string[]]@('write')) }
    $script:ErasePass = $pass
}
$k8 = "Écriture arrêtée pendant l'effacement (passe {0} sur {1}) : rien n'a été écrit ; les pistes déjà effacées sont vierges."
$k1 = "Écriture arrêtée pendant l'effacement : rien n'a été écrit ; les pistes déjà effacées sont vierges."
$jp1 = [ordered]@{}
Set-JpErase 'write' 0 $true 17 @{ N = 8; Per = 2; Done = 1 }; $jp1['passe 1 sur 8'] = ((Get-WriteStopEraseText) -ceq ($k8 -f '1', '8'))
Set-JpErase 'write' 0 $true 15 @{ N = 8; Per = 2; Done = 3 }; $jp1['passe 2 sur 8'] = ((Get-WriteStopEraseText) -ceq ($k8 -f '2', '8'))
Set-JpErase 'write' 0 $true 2 @{ N = 8; Per = 2; Done = 16 }; $jp1['passe 8 sur 8'] = ((Get-WriteStopEraseText) -ceq ($k8 -f '8', '8'))
Set-JpErase 'write' 0 $true 2 $null; $jp1['une seule passe'] = ((Get-WriteStopEraseText) -ceq $k1)
# Etape 12r : une seule piste annoncee, puis aucune
$script:EraseLog.Erased = @{ '3.1' = $true }; $jp1['une seule piste annoncee : nommee'] = ((Get-WriteStopEraseText) -ceq "Écriture arrêtée pendant l'effacement : rien n'a été écrit ; la piste 3.1 a peut-être été effacée.")
$script:EraseLog.Erased = @{}; $jp1['aucune piste annoncee : rien d efface'] = ((Get-WriteStopEraseText) -ceq "Écriture arrêtée avant l'effacement de la première piste : rien n'a été effacé ni écrit.")
Set-JpErase 'write' 1 $true 2 @{ N = 8; Per = 2; Done = 16 }; $jp1['piste deja ecrite : rien'] = ((Get-WriteStopEraseText) -ceq '')
Set-JpErase 'write' 0 $false 2 $null; $jp1['commande d ecriture en cours : rien'] = ((Get-WriteStopEraseText) -ceq '')
Set-JpErase 'write' 0 $true 0 $null; $jp1['file vide (effacement de l onglet Outils) : rien'] = ((Get-WriteStopEraseText) -ceq '')
Set-JpErase 'check' 0 $true 2 $null; $jp1['passe de reecriture du controle : rien'] = ((Get-WriteStopEraseText) -ceq '')
$script:EraseLog = $null; $jp1['aucun effacement : rien'] = ((Get-WriteStopEraseText) -ceq '')
Set-JpErase 'write' 0 $true 17 @{ N = 8; Per = 2; Done = 1 }; $script:Lang = 'en'; $en1 = Get-WriteStopEraseText; $script:Lang = 'fr'
$jp1['anglais'] = ($en1 -ceq 'Write stopped during erasing (pass 1 of 8): nothing was written; tracks already erased are blank.')
$jp1Bad = @($jp1.Keys | Where-Object { -not $jp1[$_] })
Chk 'JP1' ($jp1Bad.Count -eq 0) "$(@($jp1.Keys) -join ' ; ') ; ecarts : $(if ($jp1Bad.Count) { $jp1Bad -join ', ' } else { 'aucun' })"

'--- JP2 : Stop-WriteCheck -Erasing'
function Invoke-JpStop([bool]$erasing) {
    $script:JLog.Clear(); $script:Calls.Clear(); $script:Restore = $null; $script:EraseLog = $null
    $script:Rep = @{ Round = 0; State = @{}; Weak = @(); ByContent = $true; Content = $null }
    Stop-WriteCheck -Erasing:$erasing
    return @{ Log = @($script:JLog); Calls = @($script:Calls); Rep = $script:Rep }
}
$e = Invoke-JpStop $true; $n = Invoke-JpStop $false
$kInt = 'Contrôle après écriture interrompu.'
$kNv = "La vérification de gw n'était pas demandée pour cette écriture : le contenu de la disquette n'est pas vérifié. Réécrivez l'image."
Chk 'JP2' ($null -eq $e.Rep -and $e.Log.Count -eq 0 -and @($e.Calls) -ccontains "Set-WCalVerdict Écriture arrêtée pendant l'effacement : rien n'a été écrit." -and @($e.Calls) -ccontains 'Set-QualityStale checkabort' -and @($e.Calls) -ccontains 'Complete-TargetWriteMemory' -and @($n.Log) -ccontains $kInt -and @($n.Log) -ccontains $kNv -and @($n.Calls) -ccontains "Set-WCalVerdict $kInt") "-Erasing : controle abandonne, verdict « rien n'a ete ecrit », aucune ligne ($($e.Log.Count)) ; sans -Erasing : « $kInt » et ligne du contenu non verifie, comme en 12.15 rc1"

'--- JP3 : bouton « Arreter » (540, statique)'
$s540 = [System.IO.File]::ReadAllText((Join-Path $mods '540-ui-accueil-restauration-barre.ps1'), [System.Text.Encoding]::UTF8)
$iS = $s540.IndexOf('$btnStop.Add_Click({'); $blk = $s540.Substring($iS, $s540.IndexOf('$btnLogToggle', $iS) - $iS)
$pos = [ordered]@{}
foreach ($t in @('$script:GwProc.Kill($true)', 'WaitForExit(200)', 'Read-GwOutput $false', '$eraseStop = Get-WriteStopEraseText', '$script:WriteQueue.Clear()', 'Stop-WriteCheck -Erasing:([bool]$eraseStop)', 'if ($eraseStop) { Append-Log $eraseStop }', "Append-Log (T '*** Interrompu par l''utilisateur ***')")) { $pos[$t] = $blk.IndexOf($t) }
$pv = @($pos.Values); $ordOk = $true; for ($i = 0; $i -lt $pv.Count; $i++) { if ($pv[$i] -lt 0 -or ($i -gt 0 -and $pv[$i] -le $pv[$i - 1])) { $ordOk = $false } }
Chk 'JP3' ($iS -gt 0 -and $ordOk) "ordre des instructions du gestionnaire : $(@($pos.Keys | ForEach-Object { "$_ ($($pos[$_]))" }) -join ' < ')"

'--- JP4 : pistes nommees (190, 170)'
$kM = "Mesure : {0} intervalle(s) hors classe reproductibles d'un tour à l'autre à la même position, sur {1} piste(s) ({3}), non compté(s) : raccord d'écriture d'une longue piste ou protection ; un petit défaut fixe du support (jusqu'à {2} intervalles par tour) y passerait aussi."
$kC = "Contrôle après écriture : {0} intervalle(s) hors classe reproductibles d'un tour à l'autre à la même position, sur {1} piste(s) ({2}), non compté(s) : raccord d'écriture d'une longue piste ou protection."
$l13 = @(0..12 | ForEach-Object { "$_.1" })
$t1 = (T $kM) -f '2', '1', '24', (Format-TrackList @('0.1') 12)
$t12 = (T $kC) -f '24', '12', (Format-TrackList $l13[0..11] 12)
$t13 = (T $kC) -f '26', '13', (Format-TrackList $l13 12)
$script:Lang = 'en'; $e13 = (T $kC) -f '26', '13', (Format-TrackList $l13 12); $eM = (T $kM) -f '2', '1', '24', (Format-TrackList @('0.1') 12); $script:Lang = 'fr'
$s190 = [string]$fns['Invoke-AlignAnalysis'].Extent.Text; $s170 = [string]$fns['Invoke-WriteCheckAnalysis'].Extent.Text
Chk 'JP4' ($t1.Contains('sur 1 piste(s) (0.1), non compté(s)') -and $t12.Contains('(0.1, 1.1, 2.1, 3.1, 4.1, 5.1, 6.1, 7.1, 8.1, 9.1, 10.1, 11.1), non') -and $t13.Contains('(0.1, 1.1, 2.1, 3.1, 4.1, 5.1, 6.1, 7.1, 8.1, 9.1, 10.1, 11.1 ... (+1)), non') -and $e13.Contains('on 13 track(s) (0.1, 1.1, 2.1') -and $eM.StartsWith('Measurement: 2 out-of-class') -and $s190.Contains('"$(Format-TrackList $soL 12)"') -and $s170.Contains('"$(Format-TrackList (Sort-TrackKeys @($soL)) 12)"')) "1 piste : « $($t1.Substring(0, 110))... » ; 13 pistes : liste tronquee a 12 « ... (+1) » ; anglais ; 190 et 170 passent leurs pistes"

'--- JP5 : 4e passe de la mesure sur l image (vraie Invoke-ContentAnalysis)'
$scpF = Join-Path $here 'passe.scp'; [System.IO.File]::WriteAllBytes($scpF, [byte[]]@(0x53, 0x43, 0x50))
$chkTime = $null
function Get-ContentPassStats([string]$p, $ct, [int]$pass) { return @() }
function Write-ContentPassLog($cal, $stats) { }
function Save-ContentCompanion($cal, [string]$st) { }
function New-ContentPass { $script:Calls.Add('New-ContentPass') }
function Complete-ContentMeasure($cal) { $script:Calls.Add('Complete-ContentMeasure') }
function Get-ContentFourthPass($plan, $v0, $v1, $hard, $preSkip) { return @{ H = @{}; BlockK = @(); NCylHead = @(10, 10) } }
function Get-ContentMeasureMinutes([int]$n, [int]$p, [switch]$NoWarmup) { return 3 }
function Format-ContentKGuess([double]$k) { return ('k ' + $k.ToString('0.00', [System.Globalization.CultureInfo]::InvariantCulture)) }
$script:FitsJp = $null
function Get-ContentHeadFits($ct) { return @{ Fit = $script:FitsJp } }
$script:ContentFourthTrigger = 0.9
function Invoke-JpContent($fits) {
    $script:JLog.Clear(); $script:Calls.Clear(); $script:FitsJp = $fits
    $ct = @{ Pass = 2; Fourth = $false; Obs = (New-Object System.Collections.Generic.List[object]); Plan = @{ Pass = @(1, 2, 3) }; V = @{ 0 = @(100); 1 = @(100) }; Hard = 400; PreSkip = @{} }
    $script:Cal = @{ Mode = 'content'; Content = $ct; ReadDurs = @(); PhaseStart = (Get-Date); Scp = $scpF; PassesDone = 2; TotalPasses = 3 }
    Invoke-ContentAnalysis
    return @{ Log = @($script:JLog); Calls = @($script:Calls) }
}
$kWhy = "Mesure sur l'image : cette 4e passe est décidée d'après la marge seule ; à la fin de la mesure, le facteur retenu est celui de l'asymétrie quand elle le détermine, sinon celui de la marge, à défaut le facteur mémorisé pour la marque, ou 1."
$c1 = Invoke-JpContent @{ 0 = @{ Ok = $true; K = 1.2; Q = 1.0 }; 1 = @{ Ok = $true; K = 0.5; Q = 1.0 } }
$c2 = Invoke-JpContent @{ 0 = @{ Ok = $true; K = 1.2; Q = 1.0 }; 1 = @{ Ok = $true; K = [double]::NaN; Q = 0.0 } }
$c0 = Invoke-JpContent @{ 0 = @{ Ok = $true; K = 0.5; Q = 1.0 }; 1 = @{ Ok = $true; K = 0.6; Q = 1.0 } }
$script:Lang = 'en'; $enWhy = T $kWhy; $script:Lang = 'fr'
Chk 'JP5' ($c1.Log.Count -eq 2 -and $c1.Log[0].Contains('(tête 0 : k 1.20)') -and $c1.Log[1] -ceq $kWhy -and @($c1.Calls) -ccontains 'New-ContentPass' -and $c2.Log.Count -eq 2 -and $c2.Log[1] -ceq $kWhy -and $c0.Log.Count -eq 0 -and @($c0.Calls) -ccontains 'Complete-ContentMeasure' -and $enWhy.StartsWith('Measurement on the image: this 4th pass is decided from the margin alone')) "une tete : « $(if ($c1.Log.Count) { $c1.Log[0] } else { '' }) » puis la ligne du facteur ; deux tetes : une raison, une ligne du facteur ; sans 4e passe : aucune ligne ($($c0.Log.Count)) ; anglais"

'--- JP6 : bouton « Arreter » : lignes de gw deja recues avant la ligne de l interruption (540, 110)'
$a540 = Get-JpAst '540-ui-accueil-restauration-barre.ps1'
$stp = @($a540.EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$btnStop.Add_Click({') })
$sbStop = @($stp[0].FindAll({ param($x) $x -is [System.Management.Automation.Language.ScriptBlockExpressionAst] }, $true))[0]
$f110 = @{}; foreach ($fd in (Get-JpAst '110-fn-coeur-gw.ps1').FindAll({ param($x) $x -is $tFn }, $false)) { $f110[$fd.Name] = $fd }
$gen6 = Join-Path $here 'gen-arret.ps1'
[System.IO.File]::WriteAllText($gen6, ($f110['Read-GwOutput'].Extent.Text + "`r`n`r`n" + $f110['Drain-GwReader'].Extent.Text + "`r`n`r`nfunction Invoke-JpStopClick " + $sbStop.Extent.Text + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen6
function Get-AppBusy { return 'write' }
function Update-Progress([string]$l, [switch]$Defer) { }
function Show-GwProgress { }
function Stop-WriteWarmup { $script:Calls.Add('Stop-WriteWarmup') }
function Stop-PrecompCalib { }
function Stop-Progress([int]$c) { }
function Set-Busy([bool]$b) { }
function Invoke-JpStop6($task, $reader) {
    $script:JLog.Clear(); $script:Calls.Clear()
    $script:Detect = $null; $script:GwPortRetry = $null; $script:OpOverride = $null; $script:Restore = $null; $script:Rep = $null; $script:EraseLog = $null
    $script:TargetWritePending = $false; $script:Cal = $null; $script:QualView = @{ State = 'idle' }; $script:AlignLoop = $false
    $script:Chain = New-Object System.Collections.Generic.Queue[object]; $script:WriteQueue = New-Object System.Collections.Generic.Queue[string[]]
    $script:GwIsWrite = $false; $script:GwIsErase = $false; $script:GwCapture = $null; $script:GwLines = 0
    $script:OutQueue = New-Object System.Collections.Queue
    $script:OutStdoutReader = $reader; $script:OutStdoutTask = $task; $script:OutStderrReader = $null; $script:OutStderrTask = $null
    $script:GwProc = @{ HasExited = $false }
    $t0 = [System.Diagnostics.Stopwatch]::StartNew()
    Invoke-JpStopClick
    return @{ Log = @($script:JLog); Ms = $t0.ElapsedMilliseconds }
}
$kStop = "*** Interrompu par l'utilisateur ***"
$rd6 = New-Object System.IO.StringReader(("T40.0: Writing Track (ligne fabriquee)`nT40.1: Writing Track (ligne fabriquee)`nT41.0: Writing Track (ligne fabriquee)"))
$r6 = Invoke-JpStop6 ($rd6.ReadLineAsync()) $rd6
$i6g = -1; $i6s = [array]::IndexOf([string[]]$r6.Log, $kStop)
for ($i = 0; $i -lt $r6.Log.Count; $i++) { if ($i6g -lt 0 -and ([string]$r6.Log[$i]).Contains('T41.0: Writing Track')) { $i6g = $i } }
$tcs = New-Object 'System.Threading.Tasks.TaskCompletionSource[string]'
$r6w = Invoke-JpStop6 $tcs.Task (New-Object System.IO.StringReader(''))
$i6w = [array]::IndexOf([string[]]$r6w.Log, $kStop)
$j6 = ([string]$(if ($i6g -ge 0) { $r6.Log[$i6g] } else { '' }))
Chk 'JP6' ($i6g -ge 0 -and $i6s -gt $i6g -and $j6.Contains('T40.0: Writing Track') -and $j6.Contains('T40.1: Writing Track') -and $i6w -ge 0 -and $r6w.Log.Count -eq 1 -and $r6w.Ms -lt 2000) "trois lignes recues : journal $($r6.Log.Count) ligne(s), lignes de gw en position $i6g, interruption en position $i6s ; lecture en attente : $($r6w.Log.Count) ligne(s) ($(@($r6w.Log) -join ' | ')), $($r6w.Ms) ms"

$nk = if ($script:Fail) { " ; non conformes : $($script:FailIds -join ', ')" } else { '' }
"=== bilan logic-journal-precisions : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
