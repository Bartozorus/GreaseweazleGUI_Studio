param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.11 : test porte dans le depot (nom dans la campagne hors depot : logic-1210-rc11) : en-tete commun de commun.ps1, aucun
# chemin du poste, fichiers de travail sous tests\out.
# 12.10 RC11 (10/11/2026, v1210\rc11\make_rc11_test.py) : copie de v1210\rc10\logic-1210-rc10, qui la remplace dans la
# campagne : R9 a R12 (barre d etat quand gw.exe n a pas pu etre lance : Set-GwLaunchFailedStatus, 110 ; Start-Progress
# reel apres l attente) ; libelles de R3 et R7 (commande gw et echec simules).
# 12.10 RC10 (10/11/2026, v1210\rc10) : remplace logic-1210-rc9 dans la campagne (memes cas E1 a E8, R1, R4, R4b, R5 ;
# cas de la relecture de la RC9 repris de v1210\rc9\revue\revue-rc9.ps1 sur les chemins reels).
#  E  Get-CalibEnvBlock (260) : refus, titre et icone (module d analyse SCP : Warning ; gw.exe : Error), ordre quand les deux
#     manquent ; Test-CalibImage et Start-CrossCalib (270) reels : icone transmise ; refus d occupation, calibration B et
#     « aucun autre lecteur » avant le refus d installation ;
#  R  Enter-RestoreWait, Close-Restore, Fail-Restore, Stop-Restore, Resume-Restore reels et gestionnaire reel de « Annuler »
#     (540) : compteur de pistes et barre effaces, icone neutre, consigne entiere (fr, en) ; « Annuler » pendant l attente :
#     « Pret. », icone neutre ; confirmation de « Continuer » refusee puis « Annuler » : idem ; « Ecraser quand meme » puis
#     echec avant toute commande gw : idem (RC10) ; « Continuer » puis echec apres une commande gw : barre d etat intacte ;
#     « Arreter » inactif pendant l attente (Set-Busy et Get-AppBusy reels).
# Fonctions reelles extraites des modules par l arbre syntaxique, ecrites dans des fichiers de travail puis chargees par
# dot-source (son de Enter-RestoreWait retire) ; controles WinForms reels jamais affiches ; bouchons pour le reste.
# Aucun gw, aucune fenetre, aucun Add-Type, aucune evaluation de texte.
# Attendu NON CONFORME : sur 9c1d1ee (RC10) R9, R10, R12, R13 ; sur 0a06387 (RC9) R1, R7, R9, R10, R12, R13 ; sur fa64535
# (RC8) R1, R2, R4b, R6, R7, R9, R10, R12, R13. (11/11/2026, relecture de la RC11, m2 : compteur rempli avant R9, R13.)
# 12.11 (lot L8, progression par piste) : Close-Restore pose l etat de fin de sequence de la restauration (Set-SeqEnd, 110),
# d apres l icone du verdict de Show-RestoreResult, et Update-SeqEnd l applique au repos. Adapte : Set-SeqEnd,
# Clear-SeqEnd (appelee par Enter-RestoreWait) et Update-SeqEnd reels charges ; le remplacant de Show-RestoreResult
# enregistre l appel puis appelle la vraie fonction (elle pose l icone que lit Close-Restore). R1 a R13 gardent leur attendu. Ajoutes : R14 (apres R3, restauration echouee sur
# une commande reussie : barre d etat intacte a la fin de Close-Restore, puis « Restauration echouee » au repos), R15
# (annulations de R2, R6 et R7 : « Pret. », rien en attente), R16 (apres R12, gw non lance : etat en attente annule par
# Set-GwLaunchFailedStatus, la barre d etat garde l echec), R17 (etat en attente d une calibration annule par la consigne
# de l attente de la destination). Sur une source d avant le lot L8 : R14 a R17 NON CONFORMES.
# 12.13 (revue de la rc1) : R18, calibration faite sur une disquette sacrifiee (Enter-RestoreSwapBack reel, qui ramene la
# restauration a l attente de la destination), puis « Annuler » : une disquette a ete ecrite, la note du resultat ne dit
# pas « Rien n a ete ecrit » (elle le dit pour l attente simple, R2). Sur une source d avant : R18 NON CONFORME.
# 12.15 (etape 12u) : R21d, piste en cours d ecriture a l arret de gw (WriteOpen) citee parmi les pistes a retablir, sans et avec
# cylindres preserves, francais et anglais, journal et ecran de fin (sur une source d avant : NON CONFORME) ; R22 (temoin) :
# apres la vraie Set-RsStep, l infobulle d une etape porte son texte entier, que la ligne peut couper.
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$m = Join-Path $Wt 'src/modules'
if (-not (Test-Path -LiteralPath (Join-Path $m '260-fn-calib-rapide.ps1'))) { throw "modules introuvables sous $Wt" }
foreach ($f in @(Get-ChildItem -LiteralPath $m -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'

$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    if (-not $ok) { $script:Fail++; $script:FailIds += $id }
    '{0,-8} {1,-12} {2}' -f $id, $(if ($ok) { 'conforme' } else { 'NON CONFORME' }), $d
}
function Get-Ast([string]$file) { $tok = $null; $err = $null; return [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tok, [ref]$err) }
$all = @{}; $allAst = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $m -Filter '*.ps1')) {
    foreach ($fn in @((Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false))) { $all[$fn.Name] = $fn.Extent.Text; $allAst[$fn.Name] = $fn }
}
# Gestionnaire Click reel de « Annuler » (540)
$ui = Get-Ast (Join-Path $m '540-ui-accueil-restauration-barre.ps1')
$hit = @($ui.FindAll({ param($x) $x -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and [string]$x.Expression -eq '$btnRsCancel' -and [string]$x.Member -eq 'Add_Click' }, $true))
if ($hit.Count -ne 1) { throw "Add_Click de btnRsCancel : $($hit.Count)" }
$cancelBody = $hit[0].Arguments[0].ScriptBlock.Extent.Text.Trim().TrimStart('{').TrimEnd('}')

$want = @('Test-CalibImage', 'Format-CylRanges', 'Start-CrossCalib', 'Enter-RestoreWait', 'Close-Restore', 'Fail-Restore', 'Stop-Restore', 'Resume-Restore', 'Get-RestoreKeepCyls', 'Start-Progress', 'Enter-RestoreSwapBack', 'Get-TSpecHeads', 'Get-TSpecSelection')
$wantNew = @('Get-RestoreLostText', 'Get-CalibEnvBlock', 'Set-GwLaunchFailedStatus', 'Set-SeqEnd', 'Clear-SeqEnd', 'Update-SeqEnd')
$snd = '[System.Media.SystemSounds]::Exclamation.Play()'
$ew = [string]$all['Enter-RestoreWait']
$nSnd = ([regex]::Matches($ew, [regex]::Escape($snd))).Count
if ($nSnd -ne 1) { throw "son de Enter-RestoreWait : $nSnd fois" }
$all['Enter-RestoreWait'] = $ew.Replace($snd, '$script:Sound++')
$code = (@($want | ForEach-Object { if (-not $all.ContainsKey($_)) { throw "fonction $_ introuvable" }; $all[$_] }) -join "`r`n`r`n")
$code += "`r`n`r`n" + (@($wantNew | Where-Object { $all.ContainsKey($_) } | ForEach-Object { $all[$_] }) -join "`r`n`r`n")
$code += "`r`n`r`nfunction Invoke-RsCancelClick {`r`n" + $cancelBody + "`r`n}`r`n"
# 12.11 (lot L8) : vraie Show-RestoreResult sous un autre nom, appelee par son remplacant : elle pose l icone du verdict
# ($script:RsResultIcon) d apres laquelle Close-Restore pose l etat de fin de sequence
$srr = [string]$all['Show-RestoreResult']
if (-not $srr.StartsWith('function Show-RestoreResult')) { throw 'en-tete inattendu pour Show-RestoreResult' }
$code += "`r`nfunction Show-RestoreResultReal" + $srr.Substring('function Show-RestoreResult'.Length) + "`r`n"
# Etape 12u : vraie Set-RsStep sous un autre nom (R22), le remplacant reste employe par les autres cas
$srs = [string]$all['Set-RsStep']; if (-not $srs.StartsWith('function Set-RsStep(')) { throw 'en-tete inattendu pour Set-RsStep' }
$code += "`r`nfunction Set-RsStepReal" + $srs.Substring('function Set-RsStep'.Length) + "`r`n"
$gen = Join-Path $here 'gen-1210-rc11.ps1'
[System.IO.File]::WriteAllText($gen, $code, (New-Object System.Text.UTF8Encoding($true)))
# Set-Busy et Get-AppBusy reels, charges seulement pour R8 (les cas E simulent l occupation)
foreach ($x in 'Set-Busy', 'Get-AppBusy') { if (-not $all.ContainsKey($x)) { throw "fonction $x introuvable" } }
$gen2 = Join-Path $here 'gen-1210-rc11-busy.ps1'
[System.IO.File]::WriteAllText($gen2, ($all['Set-Busy'] + "`r`n`r`n" + $all['Get-AppBusy'] + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
$hasNew = @($wantNew | Where-Object { $all.ContainsKey($_) })
"source : $Wt ; nouvelles fonctions presentes : $($hasNew.Count) sur $($wantNew.Count) ($($hasNew -join ', '))"

# --- Bouchons ------------------------------------------------------------------------------------------------------
$script:Calls = New-Object System.Collections.Generic.List[string]
$script:Sound = 0
$script:Busy = ''
function Show-AppMessage($t, $c, $b = 'OK', $i = '') { $script:Calls.Add("Show-AppMessage[$c][$i] $t"); return 'OK' }
$script:ConfirmAnswer = $true
function Show-AppConfirm { $script:Calls.Add('Show-AppConfirm'); return $script:ConfirmAnswer }
function Get-AppBusy([switch]$Text) { return $script:Busy }
function Get-CrossCalibTargets($items, $src) { return @($items | Where-Object { $_ -ne $src }) }
function Get-CalibSettingBlock { $script:Calls.Add('Get-CalibSettingBlock'); return 'STOP-SB' }
function Get-CalibImageCheck($Geom = $null) { $script:Calls.Add('Get-CalibImageCheck'); return @{ Ok = $false; Why = 'STOP-IC' } }
function Set-RsStep([int]$i, [string]$state, [string]$detail = '') { $script:Calls.Add("Set-RsStep $i $state"); if ($script:Restore -and $state -eq 'run') { $script:Restore.Cur = $i } }
function Show-Tab($t) { $script:Calls.Add('Show-Tab') }
function Append-Log($t) { $script:Calls.Add("Append-Log $t") }
function Exit-OpOverride([switch]$Keep) { $script:Calls.Add('Exit-OpOverride') }
function Restore-WriteTabState($s) { $script:Calls.Add('Restore-WriteTabState') }
function Save-Config { $script:Calls.Add('Save-Config'); return $true }
function Set-RsLock($b) { $script:Calls.Add("Set-RsLock $b") }
function Update-RsCalib { $script:Calls.Add('Update-RsCalib') }
function Set-RsCalibDone { $script:Calls.Add('Set-RsCalibDone') }
function Stop-WriteWarmup { }
function Write-RestoreReport([bool]$ok, [string]$verdict) { $script:Calls.Add("Write-RestoreReport $verdict") }
function Show-RestoreResult([bool]$ok, [string]$text, [string]$icon = '') { $script:Calls.Add("Show-RestoreResult $text"); Show-RestoreResultReal $ok $text $icon }
function Format-CylList($c) { return (@($c) -join ',') }
function Format-TrackList($c) { return (@($c) -join ',') }
function Sort-TrackKeys($c) { return @($c) }
function Start-RestoreProbe { $script:Calls.Add('Start-RestoreProbe'); $script:Restore.Stage = 'probe' }
$script:WriteFails = $false
function Start-RestoreWrite { $script:Calls.Add('Start-RestoreWrite'); $script:Restore.Stage = 'write'; if ($script:WriteFails) { Fail-Restore 4 (T 'l''écriture n''a pas démarré (calibration refusée ou annulée ? voir le journal)') } }
. $gen
function Get-Calls([string]$like) { return @($script:Calls | Where-Object { $_ -like $like }) }
function Get-CallsPre([string]$pre) { return @($script:Calls | Where-Object { ([string]$_).StartsWith($pre, [System.StringComparison]::Ordinal) }) }

# Controles reels, jamais affiches
$status = New-Object System.Windows.Forms.StatusStrip
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel; $stTrack = New-Object System.Windows.Forms.ToolStripStatusLabel
$stBar = New-Object System.Windows.Forms.ToolStripProgressBar
[void]$status.Items.AddRange(@($stOp, $stTrack, $stBar))
$script:StIcons = @{ idle = New-Object System.Drawing.Bitmap(16, 16); run = New-Object System.Drawing.Bitmap(16, 16); ok = New-Object System.Drawing.Bitmap(16, 16); err = New-Object System.Drawing.Bitmap(16, 16) }
$tabRs = New-Object System.Windows.Forms.TabPage; $tabRs.AutoScroll = $true; $tabRs.Size = New-Object System.Drawing.Size(800, 500)
$pnlRsWait = New-Object System.Windows.Forms.Panel; $pnlRsWait.Size = New-Object System.Drawing.Size(760, 120); $tabRs.Controls.Add($pnlRsWait)
$lblRsWait = New-Object System.Windows.Forms.Label; $lblRsWait.Size = New-Object System.Drawing.Size(740, 60); $pnlRsWait.Controls.Add($lblRsWait)
$btnRsGo = New-Object System.Windows.Forms.Button; $btnRsCancel = New-Object System.Windows.Forms.Button; $btnRsForce = New-Object System.Windows.Forms.Button
$pnlRsWait.Controls.AddRange(@($btnRsGo, $btnRsCancel, $btnRsForce))
$lblRsRules = New-Object System.Windows.Forms.Label; $lblRsNow = New-Object System.Windows.Forms.Label
# 12.11 (lot L8) : libelle du verdict et encre de la reserve, pour la vraie Show-RestoreResult
$lblRsResult = New-Object System.Windows.Forms.Label; $tabRs.Controls.Add($lblRsResult)
$script:Theme = @{ WarnInk = [System.Drawing.Color]::FromArgb(138, 90, 0) }
$script:SeqEnd = $null; $script:SeqCmds = 0; $script:ProgPlan = $null; $script:ProgCmd = $null; $script:ProgFailed = $false; $script:RsResultIcon = $null
$cmbDrive = New-Object System.Windows.Forms.ComboBox
$tabs = New-Object System.Windows.Forms.TabControl
$btnStop = New-Object System.Windows.Forms.Button; $btnCfgSave = New-Object System.Windows.Forms.Button; $btnCfgReset = New-Object System.Windows.Forms.Button
$script:CalRedo = $null; $script:OpOverride = $null; $script:GwProc = $null; $script:Cal = $null; $script:Rep = $null; $script:WriteWarm = $null
$script:Detect = $null; $script:AlignLoop = $false; $script:QualPauseBar = $false; $script:FmtDetect = $null; $script:EraseLog = $null
$script:Chain = New-Object System.Collections.Queue; $script:WriteQueue = New-Object System.Collections.Queue
$script:QualView = @{ State = 'idle'; Kind = '' }; $script:AfterCalib = ''; $script:GwCapture = $null

$scpMsg = (T 'Calibration : module d''analyse SCP indisponible (Add-Type).')
$gwOk = $MyInvocation.MyCommand.Path
$gwAbs = Join-Path $here 'gw-absent-rc11\gw.exe'
function Set-Env([bool]$scp, [bool]$gw) { $script:ScpStatsOk = $scp; $script:GwExe = $(if ($gw) { $gwOk } else { $gwAbs }); $script:Calls.Clear(); $script:Busy = ''; $script:CalRedo = $null }
function Set-Drives([string[]]$ids) { $cmbDrive.Items.Clear(); foreach ($x in $ids) { [void]$cmbDrive.Items.Add($x) }; $cmbDrive.Text = $ids[0] }
$gwMsg = (T "gw.exe introuvable : {0}`n`nPlacez ce script dans le même répertoire que gw.exe.") -f "$gwAbs"

# --- E : refus d installation ---------------------------------------------------------------------------------------
$hasEb = [bool](Get-Command Get-CalibEnvBlock -ErrorAction SilentlyContinue)
Set-Env $true $true
Chk 'E1' ($hasEb -and $null -eq (Get-CalibEnvBlock)) "installation complete : aucun refus"
Set-Env $false $true; $e = if ($hasEb) { Get-CalibEnvBlock } else { $null }
Chk 'E2' ($e -and [string]$e.Why -eq $scpMsg -and [string]$e.Title -eq (T 'Calibration precomp') -and [string]$e.Icon -eq 'Warning') "module d analyse SCP indisponible : message, titre « Calibration precomp », icone Warning"
Set-Env $true $false; $e = if ($hasEb) { Get-CalibEnvBlock } else { $null }
Chk 'E3' ($e -and [string]$e.Why -eq $gwMsg -and [string]$e.Title -eq (T 'Erreur') -and [string]$e.Icon -eq 'Error') "gw.exe introuvable : message avec le chemin, titre « Erreur », icone Error"
Set-Env $false $false; $e = if ($hasEb) { Get-CalibEnvBlock } else { $null }
Chk 'E4' ($e -and [string]$e.Why -eq $scpMsg) "les deux manquent : refus du module d analyse SCP d abord (ordre de Test-CalibImage d avant)"
Set-Env $false $true; $t = Test-CalibImage
$ok5a = ($null -eq $t -and (Get-CallsPre "Show-AppMessage[$(T 'Calibration precomp')][Warning] $scpMsg").Count -eq 1 -and @(Get-Calls 'Show-AppMessage*').Count -eq 1 -and (Get-Calls 'Get-CalibImageCheck').Count -eq 0)
Set-Env $true $false; $t = Test-CalibImage
$ok5b = ($null -eq $t -and (Get-CallsPre "Show-AppMessage[$(T 'Erreur')][Error] $gwMsg").Count -eq 1 -and @(Get-Calls 'Show-AppMessage*').Count -eq 1 -and (Get-Calls 'Get-CalibImageCheck').Count -eq 0)
Chk 'E5' ($ok5a -and $ok5b) "Test-CalibImage : titre et icone du refus transmis (Warning, Error), image non controlee"
Set-Drives @('0', 'A'); Set-Env $false $false; $script:Busy = 'écriture'
$r = Start-CrossCalib
Chk 'E6' (-not $r.Started -and $r.Why -eq 'écriture' -and @(Get-Calls 'Show-AppMessage*').Count -eq 1 -and @(Get-Calls "Show-AppMessage*$scpMsg").Count -eq 0) "Start-CrossCalib, operation en cours et installation incomplete : refus d occupation seul ($($script:Calls -join ' | '))"
Set-Drives @('0'); Set-Env $false $false
$r = Start-CrossCalib
Chk 'E7' (-not $r.Started -and $r.Why -eq (T 'aucun autre lecteur') -and @(Get-Calls 'Show-AppMessage*').Count -eq 1) "Start-CrossCalib, aucun autre lecteur et installation incomplete : refus « aucun autre lecteur » seul ($($script:Calls -join ' | '))"
Set-Drives @('0', 'A'); Set-Env $false $true
$r = Start-CrossCalib; $okA = (-not $r.Started -and $r.Why -eq $scpMsg -and (Get-CallsPre "Show-AppMessage[$(T 'Calibration precomp')][Warning] $scpMsg").Count -eq 1 -and (Get-Calls 'Get-CalibSettingBlock').Count -eq 0)
Set-Env $true $false
$r = Start-CrossCalib; $okB = (-not $r.Started -and $r.Why -eq $gwMsg -and (Get-CallsPre "Show-AppMessage[$(T 'Erreur')][Error] $gwMsg").Count -eq 1 -and (Get-Calls 'Get-CalibSettingBlock').Count -eq 0)
Set-Env $true $true
$r = Start-CrossCalib; $okC = (-not $r.Started -and $r.Why -eq 'STOP-SB' -and (Get-Calls 'Get-CalibSettingBlock').Count -eq 1)
Chk 'E8' ($okA -and $okB -and $okC) "Start-CrossCalib : titre et icone du refus d installation (Warning, Error), avant Get-CalibSettingBlock ; installation complete : suite jusqu a Get-CalibSettingBlock"
Set-Drives @('0', 'A'); Set-Env $false $false; $script:CalRedo = @{ State = 'wait' }
$r = Start-CrossCalib
Chk 'E9' (-not $r.Started -and $r.Why -eq (T 'calibration B') -and @(Get-Calls 'Show-AppMessage*').Count -eq 1 -and @(Get-Calls "Show-AppMessage*$scpMsg").Count -eq 0) "Start-CrossCalib, calibration B en cours et installation incomplete : refus de la calibration B seul ($($script:Calls -join ' | '))"
$script:CalRedo = $null

# --- R : barre d etat de la restauration -----------------------------------------------------------------------------
$waitFr = (T 'Restauration : changez de disquette, puis cliquez sur « Continuer ».')
$ready = (T 'Prêt.')
function New-Rs([string]$mode = 'sector') {
    $script:Restore = @{ Drive = '0'; SwapBack = $false; Mode = $mode; Read = $null; Override = $false; Stage = 'read'; Waiting = $false
                         Saved = $null; Cur = 1; Finger = $null; OnOriginal = $false; Steps = @{}; Idle = (Get-Date); Orig = 'orig.adf' }
}
function Enter-Wait([switch]$Override) {
    $stOp.Text = 'Lecture terminé(e)  -  21:00:00'; $stOp.Image = $script:StIcons.ok
    $stTrack.Text = 'piste 79.1  (160/160, 100 %)'; $stBar.Visible = $true
    if ($Override) { $script:Restore.Override = $true }
    Enter-RestoreWait ''
}
function Test-Idle { return ($stOp.Text -eq $ready -and [object]::ReferenceEquals($stOp.Image, $script:StIcons.idle)) }

New-Rs; Enter-Wait
Chk 'R1' ($stTrack.Text -eq '' -and -not $stBar.Available -and $stOp.Text -eq $waitFr -and [object]::ReferenceEquals($stOp.Image, $script:StIcons.idle) -and $script:Sound -eq 1 -and $script:Restore.Waiting) "attente de la destination : compteur vide, barre masquee, icone neutre, consigne « $($stOp.Text) »"
$script:Calls.Clear()
Invoke-RsCancelClick
$pend2 = ($null -ne $script:SeqEnd)      # 12.11 (lot L8) : etat de fin de sequence en attente apres l annulation (R15)
Chk 'R2' ((Test-Idle) -and $stTrack.Text -eq '' -and -not $stBar.Available -and $null -eq $script:Restore -and (Get-Calls "Show-RestoreResult*$(T 'annulée par l''utilisateur')*").Count -eq 1 -and (Get-Calls "Show-RestoreResult*$(T 'annulée par l''utilisateur')*$(T 'Rien n''a été écrit : la disquette de destination n''a pas été touchée.')").Count -eq 1 -and (Get-Calls "Show-RestoreResult*$(T 'Le détail est dans le journal et dans le rapport.')*").Count -eq 0 -and (Get-Calls 'Set-RsLock False').Count -eq 1) "« Annuler » pendant l attente, note « rien n a ete ecrit » (12.13) (gestionnaire reel, Stop-Restore, Fail-Restore, Close-Restore) : barre d etat « $($stOp.Text) », icone neutre"
$script:Lang = 'en'
New-Rs; Enter-Wait
$enWait = [string]$stOp.Text
Invoke-RsCancelClick
$enIdle = [string]$stOp.Text
$script:Lang = 'fr'
Chk 'R4' ($enWait -eq 'Restore: swap disks, then click "Continue".') "consigne en anglais : « $enWait »"
Chk 'R4b' ($enIdle -eq 'Ready.') "« Annuler » pendant l attente, en anglais : « $enIdle »"
New-Rs; Enter-Wait
Resume-Restore $false
$wf = (-not $script:Restore.Waiting -and (Get-Calls 'Start-RestoreProbe').Count -ge 1)
$stOp.Text = 'Lecture terminé(e)  -  21:05:00'; $stOp.Image = $script:StIcons.ok
$stTrack.Text = 'piste 79.1  (160/160, 100 %)'; $stBar.Visible = $true     # 12.11 (lot L8) : compteur et barre de la sonde (R14)
Stop-Restore 'essai'
Chk 'R3' ($wf -and $stOp.Text -eq 'Lecture terminé(e)  -  21:05:00' -and [object]::ReferenceEquals($stOp.Image, $script:StIcons.ok)) "« Continuer » (sonde, commande gw simulee) puis echec : barre d etat de la sonde intacte (« $($stOp.Text) »)"
# R14 (12.11, lot L8) : la restauration a echoue alors que sa derniere commande gw avait reussi : Close-Restore a pose
# l etat de fin de sequence sans toucher a la barre d etat (R3) ; au repos, Update-SeqEnd annonce le resultat de la
# restauration, sans compteur ni barre
$hasSe = [bool](Get-Command Update-SeqEnd -ErrorAction SilentlyContinue)
$pend3 = if ($script:SeqEnd) { "$($script:SeqEnd.Text)|$($script:SeqEnd.Icon)" } else { '' }
$keep3 = ($stTrack.Text -eq 'piste 79.1  (160/160, 100 %)' -and $stBar.Available)
if ($hasSe) { Update-SeqEnd }
Chk 'R14' ($hasSe -and $pend3 -eq ((T 'Restauration échouée') + '|err') -and $keep3 -and $stOp.Text -match ('^' + [regex]::Escape((T 'Restauration échouée')) + '  -  \d\d:\d\d:\d\d$') -and [object]::ReferenceEquals($stOp.Image, $script:StIcons.err) -and $stTrack.Text -eq '' -and -not $stBar.Available -and $null -eq $script:SeqEnd) "restauration echouee, derniere commande reussie : etat pose par Close-Restore (« $pend3 »), compteur et barre gardes jusqu au repos ($keep3), puis « $($stOp.Text) », icone d erreur, compteur vide, barre masquee"
New-Rs 'flux'; Enter-Wait
$script:ConfirmAnswer = $false
Resume-Restore $false
$keep = ($script:Restore -and $script:Restore.Waiting -and $stOp.Text -eq $waitFr)
$script:ConfirmAnswer = $true
Invoke-RsCancelClick
$pend6 = ($null -ne $script:SeqEnd)
Chk 'R6' ($keep -and (Test-Idle)) "« Continuer » puis confirmation refusee : attente gardee ($keep) ; puis « Annuler » : « $($stOp.Text) »"
$nDet0 = (Get-Calls "Show-RestoreResult*$(T 'Le détail est dans le journal et dans le rapport.')*").Count   # 12.13 : note d un echec pendant l ecriture
New-Rs 'sector'; Enter-Wait -Override
$script:WriteFails = $true
Resume-Restore $true
$script:WriteFails = $false
$pend7 = ($null -ne $script:SeqEnd)
Chk 'R7' ($null -eq $script:Restore -and (Test-Idle) -and (Get-Calls "Show-RestoreResult*$(T 'Le détail est dans le journal et dans le rapport.')*").Count -eq $nDet0 + 1) "« Ecraser quand meme » puis echec simule avant toute commande gw (comme une fenetre « Calibration precomp » annulee) : « $($stOp.Text) » ; etape d ecriture : note « le detail est dans le journal » gardee"
# R15 (12.11, lot L8) : ces trois fins sans commande gw reviennent a « Pret. » aussitot (R2, R6, R7) : Close-Restore ne
# pose alors aucun etat de fin de sequence, et Update-SeqEnd ne change rien
if ($hasSe) { Update-SeqEnd }
Chk 'R15' ($hasSe -and -not $pend2 -and -not $pend6 -and -not $pend7 -and (Test-Idle) -and $stTrack.Text -eq '' -and -not $stBar.Available) "annulation pendant l attente, confirmation refusee puis annulation, echec avant toute commande gw : rien en attente ($pend2, $pend6, $pend7), « $($stOp.Text) » garde au repos"
# R17 (12.11, lot L8) : calibration terminee sur une disquette sacrifiee (son etat de fin de sequence est en attente), puis
# attente de la disquette de destination : la consigne d Enter-RestoreWait annule cet etat (Clear-SeqEnd) ; « Annuler »
# pendant l attente : « Pret. », qui reste au repos (sans cela, le titre de la calibration le remplacerait)
$pend17 = $true; $wait17 = ''
if ($hasSe) {
    New-Rs; Set-SeqEnd (T 'Calibration terminée : courbe convergée') 'ok'
    $script:Restore.SwapBack = $true
    Enter-Wait
    $pend17 = ($null -ne $script:SeqEnd); $wait17 = [string]$stOp.Text
    Invoke-RsCancelClick
    Update-SeqEnd
}
Chk 'R17' ($hasSe -and -not $pend17 -and $wait17 -eq $waitFr -and (Test-Idle) -and $null -eq $script:SeqEnd) "calibration terminee puis attente de la destination : etat en attente annule par la consigne ($(-not $pend17)) ; « Annuler » : « $($stOp.Text) » garde au repos"
# R18 (12.13, revue de la rc1) : meme attente, mais apres une calibration faite sur une disquette sacrifiee
# (Enter-RestoreSwapBack reel) : une disquette a ete ecrite, la note ne l ignore pas
$noteNone = (T 'Rien n''a été écrit : la disquette de destination n''a pas été touchée.'); $noteLog = (T 'Le détail est dans le journal et dans le rapport.')
$n18a = (Get-Calls "Show-RestoreResult*$noteNone").Count; $n18b = (Get-Calls "Show-RestoreResult*$noteLog*").Count
New-Rs
$stOp.Text = 'Calibration terminé(e)  -  21:10:00'; $stOp.Image = $script:StIcons.ok
Enter-RestoreSwapBack
$st18 = "$($script:Restore.Stage)/$($script:Restore.CalibDone)/$($script:Restore.Waiting)/$($script:Restore.Cur)"
Invoke-RsCancelClick
$d18a = (Get-Calls "Show-RestoreResult*$noteNone").Count - $n18a; $d18b = (Get-Calls "Show-RestoreResult*$noteLog*").Count - $n18b
Chk 'R18' ($st18 -ceq 'wait/True/True/2' -and $null -eq $script:Restore -and $d18a -eq 0 -and $d18b -eq 1) "calibration faite sur une disquette sacrifiee puis attente de la destination ($st18) ; « Annuler » : note « rien n a ete ecrit » $d18a fois, « le detail est dans le journal et dans le rapport » $d18b fois"
# R19 (12.15 rc3) : attente du changement de disquette comptee par les vraies Enter-RestoreWait et Resume-Restore : deux
# attentes additionnees, confirmation refusee sans remise a zero ; abandon pendant l attente : debut garde pour le rapport
New-Rs; Enter-Wait
$s19 = ($null -ne $script:Restore.WaitStart); $script:Restore.WaitStart = (Get-Date).AddSeconds(-90)
Enter-Wait; $k19 = [double]((Get-Date) - $script:Restore.WaitStart).TotalSeconds
Resume-Restore $false
$a19 = [double]$script:Restore.WaitSec; $z19 = ($null -eq $script:Restore.WaitStart)
Enter-Wait; $script:Restore.WaitStart = (Get-Date).AddSeconds(-30); Resume-Restore $false
$b19 = [double]$script:Restore.WaitSec
Stop-Restore 'essai'; if ($hasSe) { Update-SeqEnd }
Chk 'R19' ($s19 -and $k19 -ge 89 -and $z19 -and $a19 -ge 90 -and $a19 -lt 95 -and $b19 -ge 120 -and $b19 -lt 130) "attente du changement de disquette : 90 s puis 30 s, total $([math]::Round($b19)) s ; attente redemandee sans remise a zero ($([math]::Round($k19)) s)"
# R20 (12.15 rc3) : verdict « a verifier » (Restore.ToCheck, pose par Finish-Restore) : barre d etat au repos, icone neutre ;
# meme icone sans ToCheck : « reussie avec reserve », comme avant
$t20 = @()
foreach ($c in @(@('fr', $true), @('en', $true), @('fr', $false))) {
    $script:Lang = $c[0]; New-Rs 'flux'; $script:Restore.ToCheck = $c[1]
    Show-RestoreResult $true 'essai' 'h1'; Close-Restore; Update-SeqEnd
    $t20 += ([string]$stOp.Text -replace '  -  \d\d:\d\d:\d\d$', '') + '|' + [object]::ReferenceEquals($stOp.Image, $script:StIcons.idle)
}
$script:Lang = 'fr'
Chk 'R20' (($t20 -join '/') -ceq 'Restauration terminée, à vérifier|True/Restore finished, to be checked|True/Restauration réussie avec réserve|True') "barre d etat : $($t20 -join ' / ')"
# R21 (relecture de la rc3) : disquette d origine, pistes effacees et non reecrites citees aussi quand l arret survient
# pendant une passe de reecriture du controle ; rien sur une autre disquette, ni quand tout a ete reecrit
$t21 = @(foreach ($c in @('write', $true, $false), @('check', $true, $false), @('check', $false, $false), @('check', $true, $true), @('autre', $true, $false)) {
    New-Rs 'flux'; $script:Restore.Stage = 'write'; $script:Restore.OnOriginal = $c[1]; $script:Calls.Clear()
    $script:EraseLog = @{ Owner = $c[0]; Round = 1; Erased = @{ '12.0' = $true; '12.1' = $true }; Written = @{ '12.0' = $true } }; if ($c[2]) { $script:EraseLog.Written['12.1'] = $true }
    Fail-Restore 6 'essai'
    $x = "Pistes de la disquette d'origine effacées et non réécrites : 12.1. Leur contenu est dans l'image lue orig.adf : écrivez cette image sur la disquette pour les rétablir."
    "$(@(Get-CallsPre "Append-Log $x").Count)$(@($script:Calls | Where-Object { ([string]$_).StartsWith('Show-RestoreResult ') -and ([string]$_).Contains($x) }).Count)$(@($script:Calls | Where-Object { ([string]$_).Contains('effacées et non réécrites') }).Count)"
})
$script:EraseLog = $null; $script:Restore = $null
Chk 'R21' (($t21 -join ' ') -ceq '112 112 000 000 000') "pistes perdues citees au journal et a l ecran de fin (journal, ecran, total) : ecriture, passe de reecriture du controle, autre disquette, tout reecrit, autre commande : $($t21 -join ' / ')"
# R21b (12.15, etape 12p) : cylindres preserves (Preserved, KeepSpec : Start-RestoreWrite) : le conseil donne le champ Pistes
# de cette ecriture et dit de ne pas ecrire l image entiere ; sans eux, texte de R21
$t21b = @(foreach ($c in @('fr', @(40, 41)), @('en', @(40, 41)), @('fr', @())) {
    $script:Lang = $c[0]; New-Rs 'flux'; $script:Restore.Stage = 'write'; $script:Restore.OnOriginal = $true; $script:Restore.Preserved = $c[1]; $script:Restore.KeepSpec = 'c=0-39,42-79'; $script:Calls.Clear()
    $script:EraseLog = @{ Owner = 'write'; Round = 1; Erased = @{ '12.0' = $true; '12.1' = $true }; Written = @{ '12.0' = $true } }
    Fail-Restore 6 'essai'
    $x = $(if ($c[0] -ceq 'en') { 'Tracks of the original disk erased and not rewritten: 12.1. Their content is in the read image orig.adf. Do not write this whole image: cylinders 40-41, left untouched to keep the protection, would be lost. To restore the erased tracks, choose this image in the Write tab, type "c=0-39,42-79" in the Tracks field of its advanced options, then click "WRITE THE DISK".' }
           elseif ($c[1].Count) { "Pistes de la disquette d'origine effacées et non réécrites : 12.1. Leur contenu est dans l'image lue orig.adf. N'écrivez pas cette image en entier : les cylindres 40-41, laissés intacts pour garder la protection, seraient perdus. Pour rétablir les pistes effacées, choisissez cette image dans l'onglet Écriture, tapez « c=0-39,42-79 » dans le champ Pistes de ses options avancées, puis cliquez sur « ÉCRIRE LA DISQUETTE »." }
           else { "Pistes de la disquette d'origine effacées et non réécrites : 12.1. Leur contenu est dans l'image lue orig.adf : écrivez cette image sur la disquette pour les rétablir." })
    "$(@(Get-CallsPre "Append-Log $x").Count)$(@($script:Calls | Where-Object { ([string]$_).StartsWith('Show-RestoreResult ') -and ([string]$_).Contains($x) }).Count)"
})
$script:Lang = 'fr'; $script:EraseLog = $null; $script:Restore = $null
$rg21 = @(0..79 | Where-Object { 40, 41 -notcontains $_ }); $rg21 = "$(Format-CylRanges ([int[]]$rg21)) $(Format-CylRanges ([int[]]@(0..39)))"
# Memes cylindres dans le champ ecrit et dans le champ conseille, elements du lecteur compris (Extras)
foreach ($x in '', ':h1.off=2', ':step=2') { $inc = [int[]]@(0..79 | Where-Object { 0, 1, 40, 79 -notcontains $_ }); $s1 = Get-TSpecSelection "c=$(Format-CylList $inc)$x"; $s2 = Get-TSpecSelection "c=$(Format-CylRanges $inc)$x"
    if ((@($s1.Cyls.Keys | Sort-Object) -join ',') -cne (@($inc | Sort-Object) -join ',') -or (@($s2.Cyls.Keys | Sort-Object) -join ',') -cne (@($inc | Sort-Object) -join ',')) { $t21b += "$x : cylindres differents" } }
$srw = [string]$allAst['Start-RestoreWrite'].Extent.Text
Chk 'R21b' (($t21b -join ' ') -ceq '11 11 11' -and $rg21 -ceq '0-39,42-79 0-39' -and $srw.Contains('$txtWTracks.Text = "c=$(Format-CylList $inc)$($r.Extras)"') -and $srw.Contains('$r.KeepSpec = "c=$(Format-CylRanges ([int[]]$inc))$($r.Extras)"')) "cylindres preserves : champ Pistes de l ecriture conseille, au journal et a l ecran de fin, francais et anglais ; sans eux, texte de R21 : $($t21b -join ' / ')"
# R21c (etape 12q) : vraies instructions de Start-RestoreWrite qui calculent le champ ecrit et le champ conseille, avec des
# cylindres preserves ET des elements du lecteur (Extras) ; le conseil de Fail-Restore, au journal et a l ecran, porte ce champ ;
# memes cylindres, tetes et elements ; le conseil dit aussi de ne pas relancer la restauration
$g21 = @($allAst['Start-RestoreWrite'].FindAll({ param($x) $x -is [System.Management.Automation.Language.IfStatementAst] -and $x.Clauses[0].Item1.Extent.Text -ceq '$inc.Count -gt 0' }, $true))
$b21 = @(); if ($g21.Count -ne 1) { $b21 += "instructions introuvables ($($g21.Count))" }
else {
    $gen3 = Join-Path $here 'gen-1210-rc11-pistes.ps1'
    [System.IO.File]::WriteAllText($gen3, "function Set-RsKeepSpec(`$r, [int[]]`$keep) {`r`n" + '$inc = @(0..([int]$r.Read.MaxCyl) | Where-Object { $keep -notcontains $_ })' + "`r`n" + $g21[0].Extent.Text + "`r`n}", (New-Object System.Text.UTF8Encoding($true)))
    . $gen3
    $nr21 = ' Ne relancez pas la restauration sur cette disquette : elle relirait des pistes vierges.'
    foreach ($x in '', ':step=2', ':h1.off=-8', ':h0.off=+1:h1.off=-8:step=2:hswap') { foreach ($kp in @(, [int[]]@(40, 41)) + @(, [int[]]@(0, 1, 39, 79))) {
        New-Rs 'flux'; $txtWTracks = New-Object System.Windows.Forms.TextBox
        $script:Restore.Stage = 'write'; $script:Restore.OnOriginal = $true; $script:Restore.Extras = $x; $script:Restore.Read = @{ MaxCyl = 79 }
        Set-RsKeepSpec $script:Restore $kp
        $w21 = [string]$txtWTracks.Text; $k21 = [string]$script:Restore.KeepSpec; $s1 = Get-TSpecSelection $w21; $s2 = Get-TSpecSelection $k21
        $c1 = @($s1.Cyls.Keys | Sort-Object) -join ','; $c2 = @($s2.Cyls.Keys | Sort-Object) -join ','; $c0 = @(0..79 | Where-Object { $kp -notcontains $_ }) -join ','
        $e1 = ($w21 -replace '^c=[\d,\-]+', ''); $e2 = ($k21 -replace '^c=[\d,\-]+', '')
        if ($c1 -cne $c0 -or $c2 -cne $c0 -or $e1 -cne $x -or $e2 -cne $x -or $k21 -notmatch '^c=\d+-\d+' -or (@($s1.Heads | Sort-Object) -join ',') -cne (@($s2.Heads | Sort-Object) -join ',')) { $b21 += "« $x », $($kp -join ',') : ecrit « $w21 », conseille « $k21 »" }
        $script:Calls.Clear(); $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '12.1' = $true }; Written = @{} }; Fail-Restore 6 'essai'
        $x21 = "tapez « $k21 » dans le champ Pistes de ses options avancées, puis cliquez sur « ÉCRIRE LA DISQUETTE ».$nr21"
        if (@($script:Calls | Where-Object { ([string]$_).StartsWith('Append-Log ') -and ([string]$_).EndsWith($x21) }).Count -ne 1 -or @($script:Calls | Where-Object { ([string]$_).StartsWith('Show-RestoreResult ') -and ([string]$_).Contains($x21) }).Count -ne 1) { $b21 += "« $x », $($kp -join ',') : conseil" }
    } }
    $script:EraseLog = $null; $script:Restore = $null
}
Chk 'R21c' ($b21.Count -eq 0) "cylindres preserves et elements du lecteur ensemble (8 cas) : champ ecrit et champ conseille calcules par les vraies instructions, memes cylindres et memes elements ; conseil au journal et a l ecran de fin, sans relancer la restauration ; ecarts : $(if ($b21.Count) { $b21 -join ' // ' } else { 'aucun' })"
# R21d (etape 12u) : piste annoncee par gw write et pas finie a l arret : dans la liste avec les pistes effacees, ou seule sans
# effacement separe (EraseLog nul) ; textes propres ; deja dans la liste : une fois ; autre disquette : rien
$t21d = @(foreach ($c in @('fr', @(), $true, '2.1', '2.1,3.1'), @('en', @(), $true, '2.1', '2.1,3.1'), @('fr', @(40, 41), $true, '2.1', '2.1,3.1'), @('en', @(40, 41), $true, '2.1', '2.1,3.1'),
                           @('fr', @(), $false, '2.1', '2.1'), @('en', @(40, 41), $false, '2.1', '2.1'), @('fr', @(), $true, '3.1', '3.1')) {
    $script:Lang = $c[0]; New-Rs 'flux'; $script:Restore.Stage = 'write'; $script:Restore.OnOriginal = $true; $script:Restore.Preserved = $c[1]; $script:Restore.KeepSpec = 'c=0-39,42-79'; $script:Calls.Clear(); $script:WriteOpen = $c[3]
    $script:EraseLog = $(if ($c[2]) { @{ Owner = 'write'; Round = 0; Erased = @{ '1.1' = $true; '2.1' = $true; '3.1' = $true }; Written = @{ '1.1' = $true; '2.1' = $true } } })
    Fail-Restore 5 'essai'
    # Sort-TrackKeys est remplacee ici (ordre d ajout) : pistes comparees dans les deux ordres
    $ok = 0
    foreach ($k in @($c[4], (@($c[4] -split ',')[-1..-(@($c[4] -split ',').Count)] -join ',')) | Select-Object -Unique) {
        $x = $(if ($c[0] -ceq 'en') { "Tracks of the original disk erased and not rewritten, or being written when gw stopped: $k. Their content is in the read image orig.adf" + $(if ($c[1].Count) { '. Do not write this whole image: cylinders 40-41, left untouched to keep the protection, would be lost. To restore these tracks, choose this image in the Write tab, type "c=0-39,42-79" in the Tracks field of its advanced options, then click "WRITE THE DISK".' } else { ': write this image to the disk to restore them.' }) + ' Do not start the restoration again on this disk: it would read blank or incomplete tracks.' }
               else { "Pistes de la disquette d'origine effacées et non réécrites, ou en cours d'écriture à l'arrêt de gw : $k. Leur contenu est dans l'image lue orig.adf" + $(if ($c[1].Count) { ". N'écrivez pas cette image en entier : les cylindres 40-41, laissés intacts pour garder la protection, seraient perdus. Pour rétablir ces pistes, choisissez cette image dans l'onglet Écriture, tapez « c=0-39,42-79 » dans le champ Pistes de ses options avancées, puis cliquez sur « ÉCRIRE LA DISQUETTE »." } else { ' : écrivez cette image sur la disquette pour les rétablir.' }) + ' Ne relancez pas la restauration sur cette disquette : elle relirait des pistes vierges ou incomplètes.' })
        if ($script:Calls.Contains("Append-Log $x") -and @($script:Calls | Where-Object { ([string]$_).StartsWith('Show-RestoreResult ') -and ([string]$_).Contains($x) }).Count -eq 1) { $ok++ }
    }
    "$ok"
})
$script:Lang = 'fr'; New-Rs 'flux'; $script:Restore.Stage = 'write'; $script:Restore.OnOriginal = $false; $script:EraseLog = $null; $script:WriteOpen = '2.1'; $script:Calls.Clear(); Fail-Restore 5 'essai'
$n21d = @($script:Calls | Where-Object { ([string]$_).Contains("disquette d'origine") }).Count
$script:EraseLog = $null; $script:Restore = $null; $script:WriteOpen = ''
Chk 'R21d' (($t21d -join ' ') -ceq '1 1 1 1 1 1 1' -and $n21d -eq 0) "piste en cours d ecriture a l arret : citee au journal et a l ecran de fin, avec les pistes effacees ou seule, sans et avec cylindres preserves, francais et anglais : $($t21d -join ' ') ; autre disquette : $n21d"
# R22 (etape 12u, temoin) : etape de la restauration plus longue que sa ligne (372 px, 540) : l infobulle porte le texte entier
$th22 = $script:Theme; $script:Theme = @{ WarnInk = $th22.WarnInk; Muted = [System.Drawing.Color]::Gray; Accent = [System.Drawing.Color]::Navy; Ok = [System.Drawing.Color]::Green; Danger = [System.Drawing.Color]::Red }
$tip = New-Object System.Windows.Forms.ToolTip; $form = New-Object System.Windows.Forms.Label; $bold = New-Object System.Drawing.Font($form.Font, [System.Drawing.FontStyle]::Bold); $b22 = @(); $w22 = 0
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg; New-Rs 'flux'
    $script:RsStepNames = @((T 'Lire la disquette d''origine'), (T 'Écrire la tête 0 puis la tête 1'), (T 'Comparer la copie à l''original'))
    $script:RsStepLabels = @(foreach ($q in $script:RsStepNames) { $l = New-Object System.Windows.Forms.Label; $l.Size = New-Object System.Drawing.Size(372, 20); $l.AutoEllipsis = $true; $l })
    foreach ($s in @(0, 'run', ''), @(1, 'fail', (T "aucun cylindre réécrivable sans toucher aux pistes non reproductibles : rien n'a été écrit")), @(2, 'warn', (T "Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine."))) {
        Set-RsStepReal $s[0] $s[1] $s[2]; $l = $script:RsStepLabels[$s[0]]; $x = [string]$tip.GetToolTip($l)
        $w22 = [math]::Max($w22, [System.Windows.Forms.TextRenderer]::MeasureText($x, $l.Font).Width)
        if ($x -cne [string]$l.Text -or -not $x.EndsWith($script:RsStepNames[$s[0]] + $(if ($s[2]) { "  -  $($s[2])" })) -or [string]$script:Restore.Steps[$s[0]].Detail -cne $s[2]) { $b22 += "$lg, etape $($s[0]) : « $x »" }
    }
}
$script:Lang = 'fr'; $script:Theme = $th22; $script:Restore = $null
Chk 'R22' ($b22.Count -eq 0 -and $w22 -gt 372) "etape de la restauration : infobulle egale au texte entier, meme plus long que la ligne ($w22 px pour 372), francais et anglais ; ecarts : $(if ($b22.Count) { $b22 -join ' // ' } else { 'aucun' })"
$fr = $allAst['Fail-Restore']
$callsFr = @($fr.Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Close-Restore' }, $true)).Count
$sr = $allAst['Stop-Restore']
$callsSr = @($sr.Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Fail-Restore' }, $true)).Count
Chk 'R5' ($callsFr -eq 1 -and $callsSr -eq 1) "Stop-Restore appelle Fail-Restore ($callsSr), qui appelle Close-Restore ($callsFr) : toute fin de restauration passe par Close-Restore"
# R9 a R12 : gw.exe n a pas pu etre lance (Process.Start en echec apres Start-Progress, catch de Start-Gw)
$hasLf = [bool](Get-Command Set-GwLaunchFailedStatus -ErrorAction SilentlyContinue)
$lfFr = ''; $lfEn = ''; $okLf = $false
if ($hasLf) {
    $script:Restore = $null
    Start-Progress (T 'Lecture'); $stTrack.Text = 'piste 3.0  (7/160, 4 %)'
    Set-GwLaunchFailedStatus
    $lfFr = [string]$stOp.Text
    $okLf = ($lfFr -match ('^' + [regex]::Escape((T 'Lecture') + " : gw n'a pas pu être lancé, voir le journal  -  ") + '\d\d:\d\d:\d\d$') -and [object]::ReferenceEquals($stOp.Image, $script:StIcons.err) -and $stTrack.Text -eq '' -and -not $stBar.Available -and [string]$stBar.Style -eq 'Continuous')
    $script:Lang = 'en'
    Start-Progress (T 'Lecture'); $stTrack.Text = 'track 3.0  (7/160, 4 %)'; Set-GwLaunchFailedStatus; $lfEn = [string]$stOp.Text
    $okLf = $okLf -and $stTrack.Text -eq ''
    $script:Lang = 'fr'
}
Chk 'R9' ($okLf -and $lfEn -match '^Read: gw could not be started, see the log  -  \d\d:\d\d:\d\d$') "Set-GwLaunchFailedStatus : « $lfFr » / « $lfEn », icone err, compteur vide, barre masquee et arretee"
$sg = $allAst['Start-Gw']
$try = @($sg.Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.TryStatementAst] }, $true) | Where-Object { $_.Body.Extent.Text.Contains('$p.Start()') })
$seq = @()
if ($try.Count -eq 1 -and $try[0].CatchClauses.Count -eq 1) {
    $seq = @($try[0].CatchClauses[0].Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -in 'Reset-GwSequence', 'Set-GwLaunchFailedStatus', 'Set-Busy' })
}
Chk 'R10' (($seq -join ',') -eq 'Reset-GwSequence,Set-GwLaunchFailedStatus,Set-Busy') "catch du lancement de Start-Gw : Reset-GwSequence, puis Set-GwLaunchFailedStatus, puis Set-Busy ($($seq -join ', '))"
# R13 (relecture de la RC11, m2) : Set-GwLaunchFailedStatus appelee une seule fois dans tout le code des modules (fonctions
# et gestionnaires), dans le catch du lancement de Start-Gw (ni « gw.exe introuvable », ni « gw deja en cours », ni ailleurs)
$nLf = 0
foreach ($f in @(Get-ChildItem -LiteralPath $m -Filter '*.ps1')) { $nLf += @((Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Set-GwLaunchFailedStatus' }, $true)).Count }
Chk 'R13' ($nLf -eq 1 -and ($seq -contains 'Set-GwLaunchFailedStatus')) "Set-GwLaunchFailedStatus appelee une seule fois dans les modules, dans le catch du lancement de Start-Gw ($nLf)"
New-Rs; Enter-Wait
Start-Progress (T 'Lecture')
Chk 'R11' ($stOp.Text -eq ((T "{0} en cours...") -f (T 'Lecture')) -and [object]::ReferenceEquals($stOp.Image, $script:StIcons.run) -and $stTrack.Text -eq '' -and $stBar.Available) "commande gw apres l attente (Start-Progress reel) : « $($stOp.Text) », icone run, barre visible"
$script:Restore.Waiting = $false
Stop-Restore (T 'gw n''a pas pu être lancé')
$afterClose = [string]$stOp.Text
$pend12 = ($null -ne $script:SeqEnd)
if ($hasLf) { Set-GwLaunchFailedStatus }
Chk 'R12' ($hasLf -and $afterClose -eq ((T "{0} en cours...") -f (T 'Lecture')) -and [string]$stOp.Text -match "gw n'a pas pu être lancé, voir le journal" -and [object]::ReferenceEquals($stOp.Image, $script:StIcons.err)) "restauration, gw non lance apres « Continuer » : Close-Restore laisse la barre (« $afterClose »), puis Set-GwLaunchFailedStatus : « $($stOp.Text) »"
# R16 (12.11, lot L8) : l etat de fin de sequence pose par Close-Restore est annule par Set-GwLaunchFailedStatus ; au
# repos, Update-SeqEnd laisse la barre d etat de l echec, qui dit la cause
$txt12 = [string]$stOp.Text; $left12 = ($null -eq $script:SeqEnd)
$script:Restore = $null
if ($hasSe) { Update-SeqEnd }
Chk 'R16' ($hasSe -and $pend12 -and $left12 -and [string]$stOp.Text -eq $txt12 -and [object]::ReferenceEquals($stOp.Image, $script:StIcons.err) -and $stTrack.Text -eq '' -and -not $stBar.Available) "gw non lance : etat pose par Close-Restore ($pend12) puis annule par Set-GwLaunchFailedStatus ($left12) ; au repos la barre d etat garde « $($stOp.Text) »"
. $gen2
New-Rs; Enter-Wait
$btnStop.Enabled = $true
Set-Busy $false
Chk 'R8' (-not $btnStop.Enabled -and [string](Get-AppBusy) -eq 'restore') "« Arreter » inactif pendant l attente (Set-Busy et Get-AppBusy reels : « $(Get-AppBusy) », btnStop.Enabled $($btnStop.Enabled)) : seule « Annuler » la termine"

$nk = if ($script:Fail) { ' ; NON CONFORMES : ' + ($script:FailIds -join ', ') } else { '' }
"=== bilan logic-1210-rc11 : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
exit $(if ($script:Fail) { 1 } else { 0 })
