# 12.10 RC8 (10/11/2026, v1210\rc8\make_rc8_tests.py) : copie de logic-1210-rc6fix1-c.ps1 ; passages du wiki d apres le commit 54f3e91 ; Get-CalibEnvBlock extraite.
# 12.10 RC7 (10/11/2026, v1210\rc7\make_rc7_tests.py) : copie de logic-1210-rc6fix1-b ; texte du profil Manuel du bouton « Courbe » : « une courbe MFM du lecteur » (RC7).
param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.11 : test porte dans le depot (nom dans la campagne hors depot : logic-1210-rc6fix1-d) : en-tete commun de commun.ps1, aucun
# chemin du poste, fichiers de travail sous tests\out. Cas D2 saute sans -Wiki.
# Copie adaptee par la correction fix2 de la RC6 (10/11/2026, v1210\rc6\fix2\make_fix2_tests.py, source v1210\rc6\fix1\logic-1210-rc6fix1.ps1) : T1 : cle de la ligne du profil Manuel completee ; D1 : CHANGELOG (profil Manuel complete, phrase des cas d inactivite reformulee) ; D2 : wiki (profil Manuel complete, libelle de la case avec son deux-points).
# Correction fix1 de la RC6 12.10 (relecture r13 de 2c1eb08, 10/11/2026) : bouton « Courbe » de l onglet Ecriture compare a ce
# que l ecriture transmet vraiment a gw. Cadre repris de la relecture r13 (v1210\rc6\revue\r13-2c1eb08\r13-logique.ps1) :
# fonctions reelles extraites des modules par l arbre syntaxique, ecrites dans un fichier de travail puis chargees par
# dot-source ; Update-PrecompForImage, Update-CurveButton, Get-WCurveSet, Show-WCurve et Start-ImageWrite reels ; controles
# WinForms reels jamais affiches ; bouchons pour l interface et gw (Start-Gw et Start-WriteWarmup relevent les commandes) ;
# fichiers d essai factices dans img\ (contenu nul ou en-tete minimal, aucune donnee reelle).
# Cas : C1 a C5 (temoins de la RC6 et du profil Auto) ; C6 profils forces sans lecteur cible (B1) ; C7 haute densite non
# calibrable en Auto (B1) ; C8 matrice hors profil Manuel ; C9 profil Manuel (m3) ; P1 a P3 case --precomp (m3) ; T1 cles
# i18n de l infobulle (m5) ; D1 CHANGELOG (B1, m1, m3) ; D2 wiki (B1, m3, m4).
# 12.14 : L1 a L3, precompensation adaptee a la longueur de chaque piste d un IPF (Get-TrackLenWrite, 142) par la vraie
# Start-ImageWrite : --precomp transmis a gw en ecriture lente, avec hswap et en ecriture rapide, ligne de journal ;
# reglage decoche ou absent, IPF aux pistes de meme longueur, image ADF : profils inchanges.
# 12.14 (relecture du lot A) : L4, hors champ de cette regle (profils Standard, Long track et Manuel, case --precomp
# decochee, format haute densite, format GCR, image ADF, SCP ecrit tel quel) : commandes transmises a gw et journal
# compares argument par argument a ceux du reglage decoche ; temoin en profil Auto : seules les valeurs de --precomp
# different.
# 12.14 (verification du lot A4) : L5, part mesuree depuis la longueur mediane des pistes de l image, par la vraie
# Start-ImageWrite : image standard dont toutes les pistes depassent ensemble la longueur du motif des courbes (rien
# d adapte, ecriture lente et rapide), image a longues pistes au cylindre 0 de longueur standard (parts bornees a 1).
# Sur 2c1eb08 (ancienne source), C6, C7, C8, P1, P2, T1, D1 et D2 sont NON. Aucun gw, aucune fenetre, aucun Add-Type,
# aucune evaluation de texte.
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$m = Join-Path $Wt 'src/modules'
if (-not (Test-Path -LiteralPath (Join-Path $m '230-fn-calib-courbe.ps1'))) { throw "modules introuvables sous $Wt" }
foreach ($f in @(Get-ChildItem -LiteralPath $m -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
. (Join-Path $m '040-etat-formats.ps1')

$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    if (-not $ok) { $script:Fail++; $script:FailIds += $id }
    '{0,-8} {1,-12} {2}' -f $id, $(if ($ok) { 'conforme' } else { 'NON CONFORME' }), $d
}
function Cut([string]$t, [int]$n) { return $t.Substring(0, [math]::Min($n, $t.Length)) }
function Get-Ast([string]$file) { $tok = $null; $err = $null; return [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tok, [ref]$err) }
$all = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $m -Filter '*.ps1')) {
    foreach ($fn in @((Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false))) { $all[$fn.Name] = $fn.Extent.Text }
}
$want = @('Update-SlowUi', 'Get-WarmMinutesText', 'Get-TargetDrive', 'Set-TargetDrive', 'Get-DriveIds', 'Get-TargetWriteInfo', 'Get-TargetWriteBlock',
          'Test-TargetWriteAllowed', 'Test-RawFluxWrite', 'Test-FluxImage', 'Get-ImageEncoding', 'Test-NonMfmWrite', 'Get-HighDensityReason', 'Test-HdFormat',
          'Get-ImageFamily', 'Get-HdCalibFamily', 'Get-FormatCalibInfo', 'Get-HfeCellInfo', 'Get-IpfCellInfo', 'Get-ScpCellInfo', 'Get-BE32', 'Test-AdfHd',
          'Get-TargetCurves', 'Get-DriveFamilyCurves', 'Get-DriveCurve', 'Get-DriveCurveKey', 'Set-DriveCurve', 'Split-DriveCurveKey', 'Get-CurveDate',
          'Get-CalibFamilyName', 'Get-FamilyCurves', 'Test-HeadCurvesCurrent', 'Update-CurveButton', 'Show-RsCurve', 'Update-RsCalib', 'Get-RsCalibText',
          'Get-RestoreTargetInfo', 'Get-RestoreFormat', 'Get-RestorePlan', 'Update-RsRules', 'Get-Setting', 'Write-RestoreReport', 'Format-CalDuration', 'Get-RestoreStem',
          'Get-CrossCalibTargets', 'Test-ManualPrecomp', 'Sync-PrecompCurves', 'Split-CrossDrive', 'Get-CurveKeyLabel', 'Get-DriveCurveKeys', 'Get-DriveCurveLabel',
          'Get-CalibState', 'Get-LevelBeforeWriteKind', 'Update-WLevelUi', 'Get-WCurveSet', 'Show-WCurve', 'Get-RsCurveSet', 'Get-WriteImageFamily',
          'Start-ImageWrite', 'Invoke-FluxWritePrep', 'Test-RestoreRegularWanted', 'Test-FluxWriteOpts', 'Get-FluxWriteDst', 'Get-FluxRegularPrec', 'Get-ScpExtBlock', 'Get-FluxSplicePlan', 'New-FluxWriteImage', 'Write-FluxFileBytes', 'Get-ScpByteSum', 'ConvertTo-ScpBe16', 'Update-PrecompForImage', 'Set-PrecompFields', 'Get-TargetProfileText', 'Get-WProfileSpec', 'Set-WProfileText',
          'Get-WTargetHead', 'Sync-WTargetHead', 'Get-HdProfile', 'Get-HdCommonCurve', 'Get-HdAutoFields', 'Get-HeadSpec', 'Get-WriteFormatArgs',
          'Test-ImageHighDensity', 'Get-EraseMode', 'Get-EraseFallbackNote', 'Test-ScpDensityUnknown', 'Get-TSpecHeads', 'Get-TSpecExtras', 'Set-TSpecHead',
          'Test-ScpHighDensity',
          'Set-PrecompFieldsOwner', 'Get-PrecompFieldsOwnerChange', 'Get-PrecompOwnerLogText')   # 12.15 rc2 (C3) : proprietaire des champs (Set-PrecompFields, Start-ImageWrite)
$code = (@($want | ForEach-Object { if (-not $all.ContainsKey($_)) { throw "fonction $_ introuvable" }; $all[$_] }) -join "`r`n`r`n")
# 12.11 (lot L10) : decisions extraites de Start-WriteTabWrite, Start-LevelBeforeWrite et Start-ImageWrite (140, 260),
# chargees quand la source les a (une source d avant le lot n en a pas)
$code += "`r`n`r`n" + (@(@('Get-WriteLevelPlan', 'Get-LevelBeforeWritePlan', 'Get-WriteHeads', 'Get-WriteErasePlan', 'Get-WriteSpecPlan', 'Get-WriteHeadSpecs', 'Get-WriteCheckPlan', 'Get-WriteContentPlan', 'Get-PatternPlan', 'Test-PatternOn', 'Test-ContentRefApplies', 'Test-ContentOff', 'Get-ContentSureKeys', 'Get-WriteVerifyPlan', 'Get-WriteVerifyText') | Where-Object { $all.ContainsKey($_) } | ForEach-Object { $all[$_] }) -join "`r`n`r`n")
# 12.11 (rc2) : ecriture pour un lecteur cible avec le facteur par cylindre de la calibration croisee (140) et ses
# fonctions (230, 274), chargees quand la source les a ; seuil XferMinNs (040)
$code += "`r`n`r`n" + (@(@('Get-TargetDFields', 'Get-TargetTransferPlan', 'Get-TargetTransferSpec', 'Get-TargetTransferSummary', 'Get-TargetCurvesText', 'Get-SpecValue', 'Build-CurveProfile', 'ConvertTo-ScaledSpec', 'Get-Median', 'Format-CylList') | Where-Object { $all.ContainsKey($_) } | ForEach-Object { $all[$_] }) -join "`r`n`r`n")
# 12.11 rc8 (R17) : recalage du lecteur cible lu par Get-TargetTransferPlan (172 ; aucun recalage en memoire ici : sans effet) ;
# version finale : Test-TargetRecalKLearn, appelee par New-TargetWriteMemory ; 12.12 : regime d ecriture
# (Get-TargetRecalK, Test-TargetRecalUp), lus par Get-TargetRecalPlan et New-TargetWriteMemory
$code += "`r`n`r`n" + (@(@('Get-TargetRecalPlan', 'Get-TargetRecalEntry', 'Get-TargetRecalKey', 'Get-TargetRecalK', 'Test-TargetRecalUp', 'Test-ManualPrecomp', 'New-TargetWriteMemory', 'Test-TargetRecalKMeasured', 'Test-TargetRecalKLearn', 'Set-TargetWritePending') | Where-Object { $all.ContainsKey($_) } | ForEach-Object { $all[$_] }) -join "`r`n`r`n")
$code += "`r`n`r`n" + [regex]::Match([System.IO.File]::ReadAllText((Join-Path $m '040-etat-formats.ps1'), [System.Text.Encoding]::UTF8), '(?m)^\$script:XferMinNs = \d+').Value
# 12.14 : precompensation selon la longueur de chaque piste d un IPF, appelee par Start-ImageWrite (142, 274, 150),
# chargee quand la source l a ; reglage trackLenFix absent de la table d ici : sans effet hors des cas L
$code += "`r`n`r`n" + (@(@('Get-TrackLenOther', 'Test-TrackLenSpec', 'Get-TrackLenCurve', 'Get-TrackLenFamilyBits', 'Get-TrackLenRefBits', 'Get-TrackLenShareRel', 'Get-TrackLenValue', 'Get-TrackLenPlan', 'Get-TrackLenAsymExcess', 'Get-TrackLenLogText', 'Get-TrackLenValuesText', 'Get-TrackLenWrite', 'Get-IpfTrackBits', 'Get-IpfTrackInfo', 'Get-TSpecSelection', 'Test-TSpecKey', 'Get-TrackKeyOrder', 'Sort-TrackKeys', 'Format-TrackList') | Where-Object { $all.ContainsKey($_) } | ForEach-Object { $all[$_] }) -join "`r`n`r`n")
$gen = Join-Path $here 'gen-1210-rc6fix1-d.ps1'
[System.IO.File]::WriteAllText($gen, $code, (New-Object System.Text.UTF8Encoding($true)))
. $gen
"source : $Wt ; $($want.Count) fonctions reelles chargees ; wiki : $Wiki"

# --- Etat, controles et bouchons (repris de r13) --------------------------------------------------------------------
$script:Settings = @{ levelBeforeWrite = $true; levelBeforeWriteMode = 'content'; restoreFormat = 'auto'; calMode = 'std'; warmFullCalib = $true }
$script:CalWarmupMinutes = 5.0; $script:ScpStatsOk = $false; $script:DriveCurves = @{}; $script:PrecompCurves = @{}; $script:TargetDrives = @{}
$rr = (Get-Content -LiteralPath (Join-Path $m '580-etat-restauration.ps1') -Encoding UTF8 -Raw)
if ($rr -notmatch '\$script:RestoreRules = @\{ ReadRevs = (\d+); ReadRetries = (\d+); SeekRetries = (\d+); WriteRetries = (\d+); RepairPasses = (\d+)') { throw 'RestoreRules introuvable' }
$script:RestoreRules = @{ ReadRevs = [int]$Matches[1]; ReadRetries = [int]$Matches[2]; SeekRetries = [int]$Matches[3]; WriteRetries = [int]$Matches[4]; RepairPasses = [int]$Matches[5] }
$script:Restore = $null; $script:GwProc = $null; $script:GwExe = $PSCommandPath; $script:OpOverride = $null
$script:CurveKeys = @('std', 'std_h0', 'std_h1', 'long', 'long_h0', 'long_h1', 'hd', 'hd_h0', 'hd_h1')
$script:SettingDefs['drive'] = @{ Codes = @('A', 'B', '0', '1', '2', '3') }
# 12.15 : effacement d une ecriture lente en une seule passe, comme en 12.14 (Get-WriteErasePasses, 150 ; N passes :
# logic-effacement-passes)
function Get-WriteErasePasses([bool]$slow) { return 1 }
# 12.15 rc3 : aucun effacement renforce des pistes difficiles (150), sans rapport avec --precomp : logic-effacement-renforce
function Test-HardErase([bool]$slow, [string]$mode) { return $false }
function Get-HardErasePlan([string]$img, [string]$fmt, [bool]$slow, [string]$mode, [int]$np, $keys, $tw) { return @{ Keys = @(); Pre = 0; Post = 0 } }
$script:Version = '12.10'; $script:RsStepNames = @('Lire', 'Verifier', 'Changer', 'Sonder', 'Calibrer', 'Ecrire', 'Controler', 'Comparer')
$script:PrecompThresholdNs = 1950
$form = New-Object System.Windows.Forms.Form; $form.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
$tip = New-Object System.Windows.Forms.ToolTip
function New-Chk([bool]$c) { $x = New-Object System.Windows.Forms.CheckBox; $x.Checked = $c; return $x }
$chkWSlow = New-Chk $true; $chkWPrecomp = New-Chk $true; $chkWLevel = New-Chk $true; $chkWWarm = New-Chk $true; $chkWCalWarm = New-Chk $true
$chkWHard = New-Chk $false; $chkWTG43 = New-Chk $false; $chkWEraseEmpty = New-Chk $false; $chkWPostCheck = New-Chk $false
$chkWPreErase = New-Chk $false; $chkWNoVerify = New-Chk $false; $chkWReverse = New-Chk $false
$numWRetries = New-Object System.Windows.Forms.NumericUpDown; $numWRetries.Value = 3
$numWRepair = New-Object System.Windows.Forms.NumericUpDown; $numWRepair.Value = 2
$cmbWDensel = New-Object System.Windows.Forms.ComboBox; $cmbWDensel.Text = '(non)'
$txtWFakeIdx = New-Object System.Windows.Forms.TextBox; $txtWDiskdefs = New-Object System.Windows.Forms.TextBox
$txtWPrecomp = New-Object System.Windows.Forms.TextBox; $txtWPrecomp1 = New-Object System.Windows.Forms.TextBox; $lblWPrecomp1 = New-Object System.Windows.Forms.Label
$numWWarmMin = New-Object System.Windows.Forms.NumericUpDown
$cmbWCalMode = New-Object System.Windows.Forms.ComboBox; [void]$cmbWCalMode.Items.AddRange(@('std', 'fine', 'level')); $cmbWCalMode.SelectedIndex = 0
$cmbWLevelMode = New-Object System.Windows.Forms.ComboBox; $lblWLevelMode = New-Object System.Windows.Forms.Label
$cmbWProfile = New-Object System.Windows.Forms.ComboBox; [void]$cmbWProfile.Items.AddRange(@((T 'Auto (selon image)'), (T 'Standard 2 us'), (T 'Long track 1,89 us'), (T 'Manuel'))); $cmbWProfile.SelectedIndex = 0
$cmbWFmt = New-Object System.Windows.Forms.ComboBox; [void]$cmbWFmt.Items.AddRange([object[]]$Formats); $cmbWFmt.SelectedIndex = 0
$txtWFile = New-Object System.Windows.Forms.TextBox; $txtWTracks = New-Object System.Windows.Forms.TextBox
$cmbDrive = New-Object System.Windows.Forms.ComboBox; [void]$cmbDrive.Items.AddRange(@('A', 'B', '0', '1', '2', '3')); $cmbDrive.Text = 'A'
$cmbWTarget = New-Object System.Windows.Forms.ComboBox; $lblWTarget = New-Object System.Windows.Forms.Label
$btnWCurve = New-Object System.Windows.Forms.Button; $btnRsCurve = New-Object System.Windows.Forms.Button
$lblWProfileInfo = New-Object System.Windows.Forms.Label
$lblRsCal = New-Object System.Windows.Forms.Label; $lblRsCal.Font = $form.Font; $lblRsCal.Size = New-Object System.Drawing.Size(262, 54); $lblRsCal.AutoEllipsis = $true; $lblRsCal.UseCompatibleTextRendering = $true
$lblRsRules = New-Object System.Windows.Forms.Label; $lblRsRules.Font = $form.Font; $lblRsRules.UseCompatibleTextRendering = $true
$stOp = New-Object System.Windows.Forms.Label; $status = New-Object System.Windows.Forms.Label
$script:UiReady = $true
$script:WLevelTip = 'INFOBULLE D ORIGINE'
$script:Log = New-Object System.Collections.Generic.List[string]
$script:Calls = New-Object System.Collections.Generic.List[string]
$script:Shown = New-Object System.Collections.Generic.List[object]
$script:WriteQueue = New-Object 'System.Collections.Generic.Queue[object]'; $script:Chain = New-Object 'System.Collections.Generic.Queue[object]'
$script:LevelPostForce = $false; $script:WriteFactorNext = $null; $script:WFactorNote = $null; $script:WTargetHead = ''; $script:WProfileLabel = ''
$script:WProfilePath = ''; $script:WProfileBuilding = $false; $script:WProfileHd = $false
function Append-Log([string]$t) { $script:Log.Add($t) }
function Show-AppMessage($t, $c, $b = 'OK', $i = '') { $script:Calls.Add("Show-AppMessage[$c] $t"); $script:Log.Add($t); return 'OK' }
function Show-AppConfirm { $script:Calls.Add('Show-AppConfirm'); return $false }
function Get-ImageTrackSet($p) { return @{ '0.0' = $true; '0.1' = $true } }
function Get-AppBusy([switch]$Text) { return '' }
function Get-CurveCalcText($cv, [switch]$Plain) { return 'v12.10' }
function Show-CurvesWindow($cvs, $Owner = $null) { $script:Shown.Add(@{ Via = 'Show-CurvesWindow'; Curves = @($cvs | Where-Object { $_ }) }) }
function Save-Config { }
function Get-CurveCalc($cv) { return '12.10' }
function Get-CurveCalcRef($cv) { return '12.10' }
function Get-CommonArgs { return @('--drive=A') }
function Get-WriteFactorPlan { return @{ Apply = $false; Lines = @(); F0 = 1.0; F1 = 1.0; FMean = 1.0; Hard = 400 } }
function Get-WriteFactorNote([string]$p) { return '' }
function Update-WriteFactorNote { }
function Test-LevelAdaptedSpec($s) { return $false }
function Get-WriteCheckBlocker($i, $f) { return $null }
function Get-WriteWarmupTSpec { return $null }
function Get-WriteEraseKeys { return $null }
function Invoke-NextChainStep { }
$script:GwA = $null; $script:WQ = $null
function Start-Gw($a) { $script:GwA = @($a) }
function Start-WriteWarmup($ts, $nw) { $script:WQ = @($script:WriteQueue.ToArray()) }
# 12.11 (lot L11) : barre de l onglet pendant l ecriture (Start-WriteProgress, 160), affichage seulement, sans effet sur
# --precomp : bouchon (la file des commandes est relevee par Start-Gw et Start-WriteWarmup)
function Start-WriteProgress($cmds, $check) { }

# --- Fichiers d essai (contenu nul ou en-tete minimal, aucune donnee reelle) ----------------------------------------
$img = Join-Path $here 'img'; if (-not (Test-Path -LiteralPath $img)) { New-Item -ItemType Directory -Path $img | Out-Null }
$adf = Join-Path $img 'essai.adf'; [System.IO.File]::WriteAllBytes($adf, (New-Object byte[] 901120))
$adfHd = Join-Path $img 'essai-hd.adf'; [System.IO.File]::WriteAllBytes($adfHd, (New-Object byte[] 1802240))
$imgHd = Join-Path $img 'essai-hd.img'; [System.IO.File]::WriteAllBytes($imgHd, (New-Object byte[] 1474560))
$scp = Join-Path $img 'essai.scp'; $b = New-Object byte[] 4096; [System.Text.Encoding]::ASCII.GetBytes('SCP').CopyTo($b, 0); [System.IO.File]::WriteAllBytes($scp, $b)
$d64 = Join-Path $img 'essai.d64'; [System.IO.File]::WriteAllBytes($d64, (New-Object byte[] 174848))
$hfe = Join-Path $img 'essai-fm.hfe'; $h = New-Object byte[] 1024; [System.Text.Encoding]::ASCII.GetBytes('HXCPICFE').CopyTo($h, 0); $h[9] = 80; $h[10] = 2; $h[11] = 2; [BitConverter]::GetBytes([uint16]250).CopyTo($h, 12); [System.IO.File]::WriteAllBytes($hfe, $h)
$hfeL = Join-Path $img 'essai-long.hfe'; $h = New-Object byte[] 1024; [System.Text.Encoding]::ASCII.GetBytes('HXCPICFE').CopyTo($h, 0); $h[9] = 80; $h[10] = 2; $h[11] = 0; [BitConverter]::GetBytes([uint16]265).CopyTo($h, 12); [System.IO.File]::WriteAllBytes($hfeL, $h)
$ipf = Join-Path $img 'essai.ipf'; $b = New-Object byte[] 2048; [System.Text.Encoding]::ASCII.GetBytes('CAPS').CopyTo($b, 0); [System.IO.File]::WriteAllBytes($ipf, $b)

function New-Curve([string]$drv, [string]$tgt, [string]$spec, [string]$fam = 'Standard 2 us') { return @{ Family = $fam; Drive = $drv; Target = $tgt; Date = '01/11/2026 17:49'; Spec = $spec; Method = 'motif'; Values = [int[]]@(1..80); Test = 'fine'; Converged = $true } }
$SP = @{ std = 'S=60'; std0 = 'S0=61'; std1 = 'S1=62'; long = 'L=70'; hd = 'H=40'; xstd = 'XS=90'; xlong = 'XL=95' }
function Set-Curves([string]$mode = 'all') {
    # all : courbes propres du lecteur A et courbes croisees A>0 ; nocross : sans courbe croisee ; noown : sans courbe propre
    $script:DriveCurves = @{}; $script:PrecompCurves = @{}
    if ($mode -ne 'noown') {
        Set-DriveCurve 'A' 'std' (New-Curve 'A' '' $SP.std); Set-DriveCurve 'A' 'std_h0' (New-Curve 'A' '' $SP.std0); Set-DriveCurve 'A' 'std_h1' (New-Curve 'A' '' $SP.std1)
        Set-DriveCurve 'A' 'long' (New-Curve 'A' '' $SP.long 'Long track 1,89 us'); Set-DriveCurve 'A' 'hd' (New-Curve 'A' '' $SP.hd 'Haute densité 1 us')
    }
    if ($mode -ne 'nocross') { Set-DriveCurve 'A>0' 'std' (New-Curve 'A' '0' $SP.xstd); Set-DriveCurve 'A>0' 'long' (New-Curve 'A' '0' $SP.xlong 'Long track 1,89 us') }
    Sync-PrecompCurves
}
function Get-Spec($cs) { return (@($cs | Where-Object { $_ } | ForEach-Object { [string]$_.Spec }) -join '/') }
function Get-Click {
    # Courbes du clic : Show-WCurve reel (fenetre remplacee par le releve de Show-CurvesWindow) ; '' si bouton grise
    $script:Shown.Clear()
    if (-not $btnWCurve.Enabled) { return '' }
    Show-WCurve
    if ($script:Shown.Count -eq 0) { return '' }
    return (Get-Spec $script:Shown[0].Curves)
}
function Get-WritePc {
    # --precomp transmis par Start-ImageWrite : 'refus' (Test-TargetWriteAllowed), sinon par commande ('-' : aucun)
    if (@($script:Calls | Where-Object { $_ -like 'Show-AppMessage*refus*' }).Count -gt 0) { return @{ Kind = 'refus'; Pc = @() } }
    $cmds = New-Object System.Collections.Generic.List[object]
    if ($null -ne $script:WQ) { foreach ($q in $script:WQ) { $cmds.Add($q) } } elseif ($null -ne $script:GwA) { $cmds.Add([object[]]$script:GwA) }
    if ($cmds.Count -eq 0) { return @{ Kind = 'rien'; Pc = @() } }
    $pcs = @()
    foreach ($c in $cmds) { $a = @($c); $i = [array]::IndexOf([object[]]$a, '--precomp'); $pcs += $(if ($i -ge 0) { [string]$a[$i + 1] } else { '-' }) }
    if (@($pcs | Where-Object { $_ -ne '-' }).Count -eq 0) { return @{ Kind = 'aucune'; Pc = $pcs } }
    return @{ Kind = 'pc'; Pc = $pcs }
}
function Reset-Run { $script:Calls.Clear(); $script:Log.Clear(); $script:Shown.Clear(); $script:WQ = $null; $script:GwA = $null; $script:WriteQueue.Clear(); $script:Chain.Clear() }
function Invoke-Scn([string]$file, [string]$fmt, [int]$prof, [string]$tgt, [bool]$slow, [bool]$precompBefore = $true, [string]$curves = 'all') {
    # Etat de l onglet, profil calcule par Update-PrecompForImage reel (image choisie ou profil change), bouton et clic,
    # puis ecriture par Start-ImageWrite reel ; $precompBefore : case --precomp avant le calcul du profil (P2) ; $curves :
    # magasin de courbes (Set-Curves)
    Set-Curves $curves
    $script:TargetDrives = @{}; if ($tgt) { $script:TargetDrives['A'] = $tgt }
    $chkWSlow.Checked = $slow; $chkWPrecomp.Checked = $precompBefore
    $txtWFile.Text = $file; $cmbWFmt.Text = $fmt; $cmbWProfile.SelectedIndex = $prof
    $txtWPrecomp.Text = 'MAN0'; $txtWPrecomp1.Text = 'MAN1'
    Reset-Run
    Update-PrecompForImage $file
    $en = [bool]$btnWCurve.Enabled
    $click = Get-Click
    $pcOn = [bool]$chkWPrecomp.Checked
    Reset-Run
    Start-ImageWrite
    $w = Get-WritePc
    return @{ En = $en; Click = $click; W = $w; Fam = [string]$script:CurveFamily; PcOn = $pcOn; NonMfm = (Test-NonMfmWrite $file $fmt); Raw = (Test-RawFluxWrite $file $fmt) }
}
function Test-Match($r, [bool]$slow) {
    # Bouton conforme a l ecriture : aucune precompensation (refus, aucune) -> bouton grise ; precompensation -> bouton actif,
    # courbes du clic = profils transmis (ecriture rapide : un profil ; lente : tete 0 / tete 1, ou commun aux deux)
    if ($r.W.Kind -ne 'pc') { return (-not $r.En) }
    if (-not $r.En) { return $false }
    $sp = @($r.Click -split '/' | Where-Object { $_ })
    if (-not $slow) { return ($sp.Count -eq 1 -and $sp[0] -eq $r.W.Pc[0]) }
    if ($sp.Count -eq 2) { return ($sp[0] -eq $r.W.Pc[0] -and $sp[1] -eq $r.W.Pc[1]) }
    if ($sp.Count -eq 1) { return (@($r.W.Pc | Where-Object { $_ -ne $sp[0] }).Count -eq 0) }
    return $false
}

# Images : nom, fichier, format, famille de l image attendue (ecrite ici, independante du code : profil Manuel, C9), haute
# densite non calibrable (profil d origine en Auto, C7)
$imgs = @(@('ADF', $adf, '(auto)', 'std', $false), @('ADF+amiga', $adf, 'amiga.amigados', 'std', $false), @('SCP brut', $scp, '(auto)', 'std', $false),
          @('SCP+amiga', $scp, 'amiga.amigados', 'std', $false), @('SCP+c1541', $scp, 'commodore.1541', 'std', $false), @('SCP+mac800', $scp, 'mac.800', 'std', $false),
          @('D64', $d64, '(auto)', 'std', $false), @('HFE FM', $hfe, '(auto)', 'std', $false), @('HFE long', $hfeL, '(auto)', 'long', $false), @('IPF', $ipf, '(auto)', 'std', $false),
          @('ADF HD', $adfHd, '(auto)', 'hd', $false), @('IMG HD', $imgHd, '(auto)', 'std', $true), @('IMG+ibm1440', $imgHd, 'ibm.1440', 'hd', $false),
          @('SCP+ibm2880', $scp, 'ibm.2880', 'std', $true))
$pn = @('Auto', 'Std', 'Long', 'Manuel')
function Get-OwnSpec([string]$fam, [bool]$slow) {
    # Courbes propres attendues du lecteur A pour une famille (magasin de Set-Curves) : std par tete en ecriture lente
    if ($fam -eq 'std') { if ($slow) { return "$($SP.std0)/$($SP.std1)" } else { return $SP.std } }
    return $SP[$fam]
}

# ================================================================ C. matrice du bouton « Courbe » contre Start-ImageWrite
"--- C : bouton « Courbe » (Update-PrecompForImage, Update-CurveButton, Show-WCurve reels) contre --precomp transmis par Start-ImageWrite reel"
"    courbes : A std $($SP.std) (tete 0 $($SP.std0), tete 1 $($SP.std1)), A long $($SP.long), A hd $($SP.hd), A>0 std $($SP.xstd), A>0 long $($SP.xlong) ; champs Manuel MAN0/MAN1"
$res = @{}
foreach ($im in $imgs) { foreach ($tg in '', '0') { foreach ($p in 0, 1, 2, 3) { foreach ($sl in $true, $false) {
    $r = Invoke-Scn $im[1] $im[2] $p $tg $sl
    $tag = "$($im[0])|cible=$(if ($tg) { $tg } else { '-' })|$($pn[$p])|$(if ($sl) { 'lente' } else { 'rapide' })"
    $res[$tag] = $r
} } } }
function Get-Row([string]$tag) { $r = $res[$tag]; return ("{0,-42} bouton {1,-5} clic [{2}] ; ecriture {3} [{4}] ; fam {5}" -f $tag, $r.En, $r.Click, $r.W.Kind, ($r.W.Pc -join '/'), $r.Fam) }
function Get-Tag($im, [string]$tg, [int]$p, [bool]$sl) { return "$($im[0])|cible=$(if ($tg) { $tg } else { '-' })|$($pn[$p])|$(if ($sl) { 'lente' } else { 'rapide' })" }
foreach ($k in @($res.Keys | Sort-Object)) { "  $(if ($k -like '*|Manuel|*' -or (Test-Match $res[$k] ($k -like '*|lente'))) { 'ok  ' } else { 'DIFF' }) $(Get-Row $k)" }

# C1 : FM, GCR, codage propre hors Manuel : bouton grise, ecriture sans --precomp
$c1 = @(); foreach ($im in $imgs) { if (-not (Test-NonMfmWrite $im[1] $im[2])) { continue }; foreach ($tg in '', '0') { foreach ($p in 0, 1, 2) { foreach ($sl in $true, $false) { $t = Get-Tag $im $tg $p $sl; $r = $res[$t]; if ($r.En -or $r.W.Kind -eq 'pc') { $c1 += $t } } } } }
Chk 'C1' ($c1.Count -eq 0) "temoin RC6 : image FM, GCR ou a codage propre (SCP+commodore.1541, SCP+mac.800, D64, HFE FM), profils Auto, Std, Long, avec et sans lecteur cible : bouton grise, ecriture sans --precomp ; ecarts : $($c1 -join ', ')"
# C2 : Manuel sur ces images : champ transmis, bouton actif
$c2 = @(); foreach ($im in $imgs) { if (-not (Test-NonMfmWrite $im[1] $im[2])) { continue }; foreach ($tg in '', '0') { foreach ($sl in $true, $false) { $t = Get-Tag $im $tg 3 $sl; $r = $res[$t]; if (-not ($r.En -and $r.W.Kind -eq 'pc' -and $r.W.Pc[0] -eq 'MAN0')) { $c2 += $t } } } }
Chk 'C2' ($c2.Count -eq 0) "temoin RC6 : profil Manuel sur image FM/GCR : champ MAN0 transmis tel quel, bouton actif ; ecarts : $($c2 -join ', ')"
# C3 : flux tel quel, tous profils : bouton grise, aucun --precomp
$c3 = @(); foreach ($tg in '', '0') { foreach ($p in 0, 1, 2, 3) { foreach ($sl in $true, $false) { $t = Get-Tag $imgs[2] $tg $p $sl; $r = $res[$t]; if ($r.En -or $r.W.Kind -eq 'pc') { $c3 += $t } } } }
Chk 'C3' ($c3.Count -eq 0) "temoin : SCP sans format (flux ecrit tel quel), 4 profils, avec et sans lecteur cible : bouton grise, aucun --precomp ; ecarts : $($c3 -join ', ')"
# C4 : Auto, images MFM calibrables ou double densite : bouton = ecriture
$c4 = @(); foreach ($im in $imgs) { if ((Test-NonMfmWrite $im[1] $im[2]) -or (Test-RawFluxWrite $im[1] $im[2]) -or $im[4]) { continue }; foreach ($tg in '', '0') { foreach ($sl in $true, $false) { $t = Get-Tag $im $tg 0 $sl; if (-not (Test-Match $res[$t] $sl)) { $c4 += $t } } } }
Chk 'C4' ($c4.Count -eq 0) "temoin : profil Auto, images MFM (secteur DD, flux + format MFM, long track, IPF, haute densite calibrable), avec et sans lecteur cible : clic = --precomp transmis, bouton grise sur refus ; ecarts : $($c4 -join ', ')"
# C5 : profils forces avec lecteur cible : courbes croisees de la famille du profil
$c5 = @(); foreach ($im in $imgs) { if ((Test-NonMfmWrite $im[1] $im[2]) -or (Test-RawFluxWrite $im[1] $im[2])) { continue }; foreach ($p in 1, 2) { foreach ($sl in $true, $false) { $t = Get-Tag $im '0' $p $sl; if (-not (Test-Match $res[$t] $sl)) { $c5 += $t } } } }
Chk 'C5' ($c5.Count -eq 0) "temoin : profils forces Std et Long, lecteur cible 0, images MFM : clic = --precomp transmis (courbe croisee du profil) ; ecarts : $($c5 -join ', ')"
# C6 (B1) : profils forces sans lecteur cible : courbe de la famille du profil, celle que l ecriture applique
$c6 = @(); foreach ($im in $imgs) { if ((Test-NonMfmWrite $im[1] $im[2]) -or (Test-RawFluxWrite $im[1] $im[2])) { continue }; foreach ($p in 1, 2) { foreach ($sl in $true, $false) { $t = Get-Tag $im '' $p $sl; $r = $res[$t]; $wantF = if ($p -eq 1) { 'std' } else { 'long' }; if (-not ((Test-Match $r $sl) -and $r.Fam -eq $wantF)) { $c6 += "$t : clic [$($r.Click)] ecriture [$($r.W.Pc -join '/')]" } } } }
Chk 'C6' ($c6.Count -eq 0) "B1 : profils forces Std et Long sans lecteur cible, images MFM (ADF, SCP+amiga, HFE long, IPF, haute densite) : famille du profil, clic = --precomp transmis ; ecarts ($($c6.Count)) : $(Cut ($c6 -join ' ; ') 600)"
# C7 (B1) : haute densite non calibrable en Auto : profil d origine ecrit (sans lecteur cible), refus (lecteur cible) : bouton grise
$c7 = @(); $c7s = @()
foreach ($im in @($imgs | Where-Object { $_[4] })) { foreach ($tg in '', '0') { foreach ($sl in $true, $false) {
    $t = Get-Tag $im $tg 0 $sl; $r = $res[$t]
    $wOk = if ($tg) { $r.W.Kind -eq 'refus' } else { $r.W.Kind -eq 'pc' -and @($r.W.Pc | Where-Object { $_ -ne '0=70:40=100:65=140' }).Count -eq 0 }
    if ($r.En -or -not $wOk) { $c7 += "$t : bouton $($r.En), clic [$($r.Click)], ecriture $($r.W.Kind) [$($r.W.Pc -join '/')]" }
    $c7s += "$t : bouton $($r.En), ecriture $($r.W.Kind) [$($r.W.Pc -join '/')]"
} } }
"  C7 : $($c7s -join ' ; ')"
Chk 'C7' ($c7.Count -eq 0) "B1 : haute densite non calibrable en Auto (IMG de 1 474 560 octets sans format, SCP + ibm.2880) : profil d origine ecrit sans lecteur cible, ecriture refusee avec le lecteur cible 0 : bouton grise dans tous les cas ; ecarts : $($c7 -join ' ; ')"
# C8 : matrice entiere hors profil Manuel : bouton = ecriture ; haute densite non calibrable en Auto sans lecteur cible
# (profil d origine ecrit, aucune courbe calibree : C7) : bouton grise
$hdoNames = @($imgs | Where-Object { $_[4] } | ForEach-Object { $_[0] })
$c8 = @($res.Keys | Where-Object { $_ -notlike '*|Manuel|*' } | Where-Object {
    $k = $_; $r = $res[$k]
    if ($hdoNames -contains ($k -split '\|')[0] -and $k -like '*|cible=-|Auto|*') { $r.En } else { -not (Test-Match $r ($k -like '*|lente')) } } | Sort-Object)
$nC8 = @($res.Keys | Where-Object { $_ -notlike '*|Manuel|*' }).Count
Chk 'C8' ($c8.Count -eq 0 -and $nC8 -eq 168) "matrice hors profil Manuel ($nC8 combinaisons : 14 images x 3 profils x lecteur cible x ecriture lente) : bouton actif si et seulement si l ecriture applique une courbe calibree (--precomp transmis, hors profil d origine de la haute densite non calibrable), clic = profils transmis ; ecarts ($($c8.Count)) : $(Cut ($c8 -join ', ') 400)"
# C9 (m3) : profil Manuel : champ transmis tel quel ; bouton actif (sauf flux tel quel) sur la courbe calibree du lecteur
# pour la famille de l image (attente ecrite dans $imgs), meme avec un lecteur cible (sans effet en Manuel)
$c9 = @(); $nC9 = 0
foreach ($im in $imgs) { foreach ($tg in '', '0') { foreach ($sl in $true, $false) {
    $t = Get-Tag $im $tg 3 $sl; $r = $res[$t]; $nC9++
    if (Test-RawFluxWrite $im[1] $im[2]) { if ($r.En -or $r.W.Kind -eq 'pc') { $c9 += "$t : flux tel quel" }; continue }
    $wantW = if ($sl) { 'MAN0/MAN1' } else { 'MAN0' }
    $wantC = Get-OwnSpec $im[3] $sl
    if (-not ($r.En -and $r.Click -eq $wantC -and $r.W.Kind -eq 'pc' -and ($r.W.Pc -join '/') -eq $wantW)) { $c9 += "$t : bouton $($r.En), clic [$($r.Click)] (attendu [$wantC]), ecriture [$($r.W.Pc -join '/')]" }
} } }
Chk 'C9' ($c9.Count -eq 0 -and $nC9 -eq 56) "m3 : profil Manuel ($nC9 combinaisons) : champ MAN0 (MAN0/MAN1 en ecriture lente) transmis tel quel ; bouton actif sur la courbe du lecteur pour la famille de l image (standard, long track, haute densite), lecteur cible sans effet ; flux tel quel grise ; ecarts : $(Cut ($c9 -join ' ; ') 500)"

# ================================================================ P. case « Precompensation (--precomp) »
"--- P : case « Precompensation (--precomp) » : decochee apres le profil (gestionnaire de 520 : Update-WLevelUi, Update-CurveButton) ; decochee avant le profil (Update-PrecompForImage la recoche)"
$p1 = @()
foreach ($im in @($imgs[0], $imgs[3], $imgs[8], $imgs[10])) { foreach ($tg in '', '0') { foreach ($p in 0, 1, 3) {
    Set-Curves; $script:TargetDrives = @{}; if ($tg) { $script:TargetDrives['A'] = $tg }
    $chkWSlow.Checked = $false; $chkWPrecomp.Checked = $true; $txtWFile.Text = $im[1]; $cmbWFmt.Text = $im[2]; $cmbWProfile.SelectedIndex = $p
    $txtWPrecomp.Text = 'MAN0'; $txtWPrecomp1.Text = 'MAN1'
    Update-PrecompForImage $im[1]
    $chkWPrecomp.Checked = $false; Update-WLevelUi; Update-CurveButton $im[1]
    $en = [bool]$btnWCurve.Enabled
    Reset-Run; Start-ImageWrite; $w = Get-WritePc
    $t = "$($im[0])|cible=$(if ($tg) { $tg } else { '-' })|$($pn[$p])"
    "  P1 $t : bouton $en ; ecriture $($w.Kind) [$($w.Pc -join '/')]"
    if ($en -or $w.Kind -eq 'pc') { $p1 += $t }
    $chkWPrecomp.Checked = $true
} } }
Chk 'P1' ($p1.Count -eq 0) "m3 : case --precomp decochee (ADF, SCP+amiga, HFE long, ADF HD ; profils Auto, Std, Manuel ; avec et sans lecteur cible 0) : aucun --precomp transmis, bouton grise ; ecarts : $($p1 -join ', ')"
# P2 : case decochee, puis image choisie de nouveau (Update-PrecompForImage) : case recochee par le profil, bouton = ecriture
# Magasins : complet ; sans courbe croisee (lecteur cible 0 : ecriture refusee, bouton grise) ; sans courbe propre (lecteur
# cible 0 : courbe croisee ecrite, bouton actif)
$p2 = @()
foreach ($cv in @(@('all', ''), @('all', '0'), @('nocross', '0'), @('noown', '0'))) { foreach ($sl in $true, $false) {
    $r = Invoke-Scn $adf 'amiga.amigados' 0 $cv[1] $sl $false $cv[0]
    $ok = $r.PcOn -and (Test-Match $r $sl)
    "  P2 ADF+amiga|courbes=$($cv[0])|cible=$(if ($cv[1]) { $cv[1] } else { '-' })|$(if ($sl) { 'lente' } else { 'rapide' }) : case recochee $($r.PcOn) ; bouton $($r.En), clic [$($r.Click)] ; ecriture $($r.W.Kind) [$($r.W.Pc -join '/')]"
    if (-not $ok) { $p2 += "$($cv[0])|cible=$($cv[1])|$sl" }
} }
Chk 'P2' ($p2.Count -eq 0) "m3 : case decochee avant le calcul du profil (image choisie de nouveau, Update-PrecompForImage) : case recochee, bouton recalcule apres elle = ecriture (actif sur la courbe du lecteur ; sur la courbe croisee XS=90 sans courbe propre ; grise sur le refus sans courbe croisee) ; ecarts : $($p2 -join ', ')"
# P3 : temoin : sans image, case decochee : bouton comme avant (courbe standard du lecteur)
Set-Curves; $script:TargetDrives = @{}; $chkWSlow.Checked = $false; $txtWFile.Text = ''; $cmbWFmt.Text = '(auto)'; $cmbWProfile.SelectedIndex = 0
$chkWPrecomp.Checked = $false; Update-CurveButton ''; $p3en = [bool]$btnWCurve.Enabled; $p3c = Get-Click; $chkWPrecomp.Checked = $true
Chk 'P3' ($p3en -and $p3c -eq $SP.std) "temoin : sans image, case --precomp decochee : bouton actif sur la courbe standard du lecteur, comme avant (bouton $p3en, clic [$p3c])"

# ================================================================ L. 12.14 : precompensation selon la longueur des pistes
"--- L : precompensation adaptee a la longueur de chaque piste d un IPF (vraies Start-ImageWrite et Get-TrackLenWrite)"
# IPF fabrique (enregistrement CAPS, un IMGE par piste, aucune donnee) : 80 cylindres, deux tetes, 100 000 bits par piste ;
# pistes 0.0 et 0.1 de 105 000 bits (longueur du motif long track : part 1) ; piste 10.0 de 104 000 bits (part 0,8).
# Courbes du lecteur A, communes et par tete, des deux familles (motifs de 100 000 et de 105 000 bits) ; rapports long
# track / standard aux cylindres 0 et 10 : tete 0 : 1,2 ; tete 1 : 1,1 ; courbe commune : 1,2. Attentes a la main :
#   lente : tete 0 : cylindre 0 : 100 x 1,2 = 120 ; cylindre 10 : 100 x (1 + 0,8 x 0,2) = 116 ; tete 1 : cylindre 0 :
#   90 x 1,1 = 99 ;
#   lente avec hswap (la face h est ecrite par la tete 1 - h) : face 0 par la tete 1 : cylindre 0 : 99 ; cylindre 10 :
#   90 x (1 + 0,8 x 0,1) = 97,2 -> 97 ; face 1 par la tete 0 : cylindre 0 : 120 ;
#   rapide (courbe commune) : cylindre 0, deux pistes de part 1 : 95 x 1,2 = 114 ; cylindre 10 : une piste de part 0,8
#   face a une piste de la longueur de la famille : laissee
function Set-LenBE32([byte[]]$b, [int]$o, [int64]$v) { $b[$o] = [byte](($v -shr 24) -band 255); $b[$o + 1] = [byte](($v -shr 16) -band 255); $b[$o + 2] = [byte](($v -shr 8) -band 255); $b[$o + 3] = [byte]($v -band 255) }
function New-LenIpf([string]$path, $over, [int64]$base = 100000) {
    # CAPS (12 octets), puis un IMGE (80 octets) par piste : cylindre (+12), tete (+16), densite 2 (+20), bits de la
    # piste (+48 : $base, 100 000 par defaut, ou la valeur de $over), 11 blocs (+52), cle des donnees (+64)
    $ms = New-Object System.IO.MemoryStream
    $hd = New-Object byte[] 12; [System.Text.Encoding]::ASCII.GetBytes('CAPS').CopyTo($hd, 0); Set-LenBE32 $hd 4 12; $ms.Write($hd, 0, 12)
    $n = 0
    for ($c = 0; $c -lt 80; $c++) {
        foreach ($s in 0, 1) {
            $n++; $nb = if ($over.ContainsKey("$c.$s")) { [int64]$over["$c.$s"] } else { [int64]$base }
            $rec = New-Object byte[] 80; [System.Text.Encoding]::ASCII.GetBytes('IMGE').CopyTo($rec, 0); Set-LenBE32 $rec 4 80
            Set-LenBE32 $rec 12 $c; Set-LenBE32 $rec 16 $s; Set-LenBE32 $rec 20 2; Set-LenBE32 $rec 36 2300; Set-LenBE32 $rec 48 $nb; Set-LenBE32 $rec 52 11; Set-LenBE32 $rec 64 $n
            $ms.Write($rec, 0, 80)
        }
    }
    [System.IO.File]::WriteAllBytes($path, $ms.ToArray()); $ms.Dispose()
}
$ipfLen = Join-Path $img 'longueurs.ipf'; New-LenIpf $ipfLen @{ '0.0' = 105000; '0.1' = 105000; '10.0' = 104000 }
$ipfSame = Join-Path $img 'longueur-unique.ipf'; New-LenIpf $ipfSame @{}
$LF0 = '0=100:40=80:70=60'; $LF1 = '0=90:40=70:70=50'; $LG0 = '0=120:40=100:70=90'; $LG1 = '0=99:40=84:70=65'; $LFC = '0=95:40=75:70=55'; $LGC = '0=114:40=90:70=66'
function New-LenCurve([string]$spec, [int]$bits, [string]$fam = 'Standard 2 us') {
    $cv = New-Curve 'A' '' $spec $fam; $cv['Bits'] = $bits; $cv['Values'] = [int[]]@(0..79 | ForEach-Object { Get-SpecValue $spec $_ }); return $cv
}
function Invoke-LenScn([string]$file, [bool]$slow, $fix, [string]$ts = '') {
    # Comme Invoke-Scn (profil Auto, sans lecteur cible), avec les courbes ci-dessus ; $fix : reglage trackLenFix ($null :
    # absent de la table, comme dans les autres cas de ce test) ; $ts : champ Pistes
    $script:DriveCurves = @{}; $script:PrecompCurves = @{}
    $lt = 'Long track 1,89 us'
    Set-DriveCurve 'A' 'std' (New-LenCurve $LFC 100000); Set-DriveCurve 'A' 'std_h0' (New-LenCurve $LF0 100000); Set-DriveCurve 'A' 'std_h1' (New-LenCurve $LF1 100000)
    Set-DriveCurve 'A' 'long' (New-LenCurve $LGC 105000 $lt); Set-DriveCurve 'A' 'long_h0' (New-LenCurve $LG0 105000 $lt); Set-DriveCurve 'A' 'long_h1' (New-LenCurve $LG1 105000 $lt)
    Sync-PrecompCurves
    $script:TargetDrives = @{}
    if ($null -eq $fix) { $script:Settings.Remove('trackLenFix') } else { $script:Settings['trackLenFix'] = [bool]$fix }
    $chkWSlow.Checked = $slow; $chkWPrecomp.Checked = $true
    $txtWFile.Text = $file; $cmbWFmt.Text = '(auto)'; $cmbWProfile.SelectedIndex = 0; $txtWTracks.Text = $ts
    $txtWPrecomp.Text = 'MAN0'; $txtWPrecomp1.Text = 'MAN1'
    Reset-Run
    Update-PrecompForImage $file
    Reset-Run
    $err = ''
    try { Start-ImageWrite } catch { $err = "$($_.Exception.Message)" }
    $w = Get-WritePc
    $lg = @($script:Log.ToArray())
    $txtWTracks.Text = ''; $script:Settings.Remove('trackLenFix')
    return @{ Pc = ($w.Pc -join ' | '); Kind = $w.Kind; Log = $lg; Len = @($lg | Where-Object { $_ -like 'Précompensation*longueur*' }); Err = $err }
}
$lS = Invoke-LenScn $ipfLen $true $true; $lSoff = Invoke-LenScn $ipfLen $true $false; $lSabs = Invoke-LenScn $ipfLen $true $null
$wS0 = '0=120:1=100:10=116:11=100:40=80:70=60'; $wS1 = '0=99:1=90:40=70:70=50'
$lineS = "Précompensation adaptée à la longueur de 3 piste(s) : 0.0, 0.1, 10.0. Ces pistes n'ont pas la longueur des autres pistes de l'image (Standard 2 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Standard 2 us et celle de la famille Long track 1,89 us ; tête 0 : cylindre 0, 100 → 120 ns ; tête 1 : cylindre 0, 90 → 99 ns."
$iLen = [array]::IndexOf([string[]]$lS.Log, $lineS); $iSlow = -1
for ($i = 0; $i -lt $lS.Log.Count; $i++) { if ($lS.Log[$i] -like 'Écriture lente :*') { $iSlow = $i } }
$l1 = ($lS.Kind -eq 'pc' -and $lS.Pc -ceq "$wS0 | $wS1" -and -not $lS.Err -and $lS.Len.Count -eq 1 -and $iLen -ge 0 -and $iSlow -gt $iLen -and $lS.Log[$iSlow].Contains("precomp tête 0 : $wS0 ; tête 1 : $wS1"))
$l1off = ($lSoff.Pc -ceq "$LF0 | $LF1" -and $lSoff.Len.Count -eq 0 -and -not $lSoff.Err -and $lSabs.Pc -ceq "$LF0 | $LF1" -and $lSabs.Len.Count -eq 0 -and -not $lSabs.Err)
Chk 'L1' ($l1 -and $l1off) "ecriture lente, reglage coche : --precomp [$($lS.Pc)], ligne de journal avant « Ecriture lente », qui cite les profils adaptes ($l1)$(if ($lS.Err) { " ; erreur : $($lS.Err)" }) ; reglage decoche [$($lSoff.Pc)] ou absent [$($lSabs.Pc)] : courbes du lecteur telles quelles, aucune ligne ($l1off)"
$lH = Invoke-LenScn $ipfLen $true $true 'hswap'; $lF = Invoke-LenScn $ipfLen $false $true; $lFoff = Invoke-LenScn $ipfLen $false $false
$l2h = ($lH.Pc -ceq '0=99:1=90:10=97:11=90:40=70:70=50 | 0=120:1=100:40=80:70=60' -and $lH.Len.Count -eq 1 -and -not $lH.Err)
$l2f = ($lF.Pc -ceq '0=114:1=95:40=75:70=55' -and $lF.Len.Count -eq 1 -and ([string]$lF.Len[0]).Contains('cylindre 0 : 95 → 114 ns. 1 piste(s)') -and ([string]$lF.Len[0]).EndsWith(': 10.0.') -and -not $lF.Err -and $lFoff.Pc -ceq $LFC -and $lFoff.Len.Count -eq 0)
Chk 'L2' ($l2h -and $l2f) "hswap : face 0 par la tete 1, face 1 par la tete 0 : --precomp [$($lH.Pc)] ($l2h)$(if ($lH.Err) { " ; erreur : $($lH.Err)" }) ; ecriture rapide : --precomp [$($lF.Pc)], piste 10.0 laissee et citee au journal, reglage decoche [$($lFoff.Pc)] ($l2f)$(if ($lF.Err) { " ; erreur : $($lF.Err)" })"
$lU = Invoke-LenScn $ipfSame $true $true; $lA = Invoke-LenScn $adf $true $true
Chk 'L3' ($lU.Pc -ceq "$LF0 | $LF1" -and $lU.Len.Count -eq 0 -and -not $lU.Err -and $lA.Pc -ceq "$LF0 | $LF1" -and $lA.Len.Count -eq 0 -and -not $lA.Err) "temoins, reglage coche : IPF aux pistes de meme longueur [$($lU.Pc)] et image ADF [$($lA.Pc)] : courbes du lecteur telles quelles, aucune ligne de journal"
Set-Curves; $script:TargetDrives = @{}

# L4 (relecture du lot A) : hors champ, les commandes transmises a gw et le journal sont ceux du reglage decoche, argument
# par argument (toutes les commandes de l ecriture : file de l ecriture lente, commande de l ecriture rapide). IPF aux
# pistes de deux longueurs hors du profil Auto (Standard, Long track, Manuel aux champs « 0=100:40=80 » et « 0=90:40=70 »,
# des chaines que la regle saurait adapter), sans --precomp (case decochee apres le calcul du profil, comme P1), avec un
# format haute densite, avec un format GCR ; images autres qu un IPF (ADF, SCP ecrit tel quel). --precomp attendu ecrit
# ici a la main : les courbes du lecteur ou les champs du profil Manuel, tels quels. Temoins : le meme IPF en profil
# Auto, ecriture lente et rapide : memes commandes, seules les valeurs de --precomp different
function Get-LenCmdText {
    # Commandes relevees par les bouchons (Start-WriteWarmup : file de l ecriture lente ; Start-Gw : ecriture rapide) :
    # arguments separes par « | », une commande par ligne
    $cmds = New-Object System.Collections.Generic.List[string]
    if ($null -ne $script:WQ) { foreach ($q in $script:WQ) { $cmds.Add((@($q | ForEach-Object { [string]$_ }) -join '|')) } }
    if ($null -ne $script:GwA) { $cmds.Add((@($script:GwA | ForEach-Object { [string]$_ }) -join '|')) }
    return ($cmds -join "`n")
}
function Get-LenMasked([string]$t) { return [regex]::Replace($t, '(?<=\|--precomp\|)[^|\n]*', 'PC') }
function Invoke-LenArgs([string]$file, [string]$fmt, [int]$prof, [bool]$slow, [bool]$precomp, [bool]$fix) {
    # Comme Invoke-LenScn, avec le format, le profil et la case --precomp ; courbe haute densite du lecteur A en plus.
    # Rend les commandes (Get-LenCmdText), les --precomp (Get-WritePc), le journal et l erreur
    $script:DriveCurves = @{}; $script:PrecompCurves = @{}
    $lt = 'Long track 1,89 us'
    Set-DriveCurve 'A' 'std' (New-LenCurve $LFC 100000); Set-DriveCurve 'A' 'std_h0' (New-LenCurve $LF0 100000); Set-DriveCurve 'A' 'std_h1' (New-LenCurve $LF1 100000)
    Set-DriveCurve 'A' 'long' (New-LenCurve $LGC 105000 $lt); Set-DriveCurve 'A' 'long_h0' (New-LenCurve $LG0 105000 $lt); Set-DriveCurve 'A' 'long_h1' (New-LenCurve $LG1 105000 $lt)
    Set-DriveCurve 'A' 'hd' (New-Curve 'A' '' $SP.hd 'Haute densité 1 us')
    Sync-PrecompCurves
    $script:TargetDrives = @{}
    $script:Settings['trackLenFix'] = $fix
    $chkWSlow.Checked = $slow; $chkWPrecomp.Checked = $true
    $txtWFile.Text = $file; $cmbWFmt.Text = $fmt; $cmbWProfile.SelectedIndex = $prof; $txtWTracks.Text = ''
    $txtWPrecomp.Text = '0=100:40=80'; $txtWPrecomp1.Text = '0=90:40=70'
    Reset-Run
    Update-PrecompForImage $file
    if (-not $precomp) { $chkWPrecomp.Checked = $false; Update-WLevelUi; Update-CurveButton $file }
    Reset-Run
    $err = ''
    try { Start-ImageWrite } catch { $err = "$($_.Exception.Message)" }
    $w = Get-WritePc
    $r = @{ Cmd = (Get-LenCmdText); Pc = ($w.Pc -join ' | '); Kind = [string]$w.Kind; Log = (@($script:Log.ToArray()) -join "`n"); Err = $err }
    $chkWPrecomp.Checked = $true; $script:Settings.Remove('trackLenFix'); $cmbWFmt.Text = '(auto)'; $cmbWProfile.SelectedIndex = 0; $chkWSlow.Checked = $true
    return $r
}
# Cas : nom, image, format, profil, ecriture lente, case --precomp, --precomp attendu ($null : non compare), nature
$l4cases = @(@('IPF, profil Standard, lente', $ipfLen, '(auto)', 1, $true, $true, "$LF0 | $LF1", 'pc'), @('IPF, profil Standard, rapide', $ipfLen, '(auto)', 1, $false, $true, $LFC, 'pc'),
             @('IPF, profil Long track, lente', $ipfLen, '(auto)', 2, $true, $true, "$LG0 | $LG1", 'pc'), @('IPF, profil Long track, rapide', $ipfLen, '(auto)', 2, $false, $true, $LGC, 'pc'),
             @('IPF, profil Manuel, lente', $ipfLen, '(auto)', 3, $true, $true, '0=100:40=80 | 0=90:40=70', 'pc'), @('IPF, profil Manuel, rapide', $ipfLen, '(auto)', 3, $false, $true, '0=100:40=80', 'pc'),
             @('IPF, case --precomp decochee, lente', $ipfLen, '(auto)', 0, $true, $false, $null, 'aucune'), @('IPF, case --precomp decochee, rapide', $ipfLen, '(auto)', 0, $false, $false, $null, 'aucune'),
             @('IPF, format haute densite', $ipfLen, 'ibm.1440', 0, $true, $true, $null, 'pc'), @('IPF, format GCR', $ipfLen, 'commodore.1541', 0, $true, $true, $null, 'aucune'),
             @('ADF, lente', $adf, '(auto)', 0, $true, $true, "$LF0 | $LF1", 'pc'), @('ADF, rapide', $adf, '(auto)', 0, $false, $true, $LFC, 'pc'),
             @('SCP ecrit tel quel', $scp, '(auto)', 0, $true, $true, $null, 'aucune'))
$l4Bad = @()
foreach ($cs in $l4cases) {
    $on = Invoke-LenArgs $cs[1] $cs[2] $cs[3] $cs[4] $cs[5] $true; $off = Invoke-LenArgs $cs[1] $cs[2] $cs[3] $cs[4] $cs[5] $false
    $why = @()
    if ($on.Err -or $off.Err) { $why += "erreur « $($on.Err)$($off.Err) »" }
    if (-not $on.Cmd) { $why += 'aucune commande' }
    if ($on.Cmd -cne $off.Cmd) { $why += "commandes [$($on.Pc)] / [$($off.Pc)]" }
    if ($on.Log -cne $off.Log) { $why += 'journal' }
    if ($on.Kind -cne $cs[7]) { $why += "nature $($on.Kind)" }
    if ($null -ne $cs[6] -and $on.Pc -cne [string]$cs[6]) { $why += "--precomp [$($on.Pc)]" }
    "  L4 $($cs[0]) : $($on.Kind) [$($on.Pc)]$(if ($why.Count) { ' ; ECART : ' + ($why -join ', ') })"
    if ($why.Count) { $l4Bad += "$($cs[0]) ($($why -join ', '))" }
}
$l4s1 = Invoke-LenArgs $ipfLen '(auto)' 0 $true $true $true; $l4s0 = Invoke-LenArgs $ipfLen '(auto)' 0 $true $true $false
$l4f1 = Invoke-LenArgs $ipfLen '(auto)' 0 $false $true $true; $l4f0 = Invoke-LenArgs $ipfLen '(auto)' 0 $false $true $false
$l4sOk = ($l4s1.Pc -ceq "$wS0 | $wS1" -and $l4s0.Pc -ceq "$LF0 | $LF1" -and $l4s1.Cmd -cne $l4s0.Cmd -and (Get-LenMasked $l4s1.Cmd) -ceq (Get-LenMasked $l4s0.Cmd) -and (Get-LenMasked $l4s1.Cmd).Contains('|--precomp|PC|') -and -not $l4s1.Err -and -not $l4s0.Err)
$l4fOk = ($l4f1.Pc -ceq '0=114:1=95:40=75:70=55' -and $l4f0.Pc -ceq $LFC -and $l4f1.Cmd -cne $l4f0.Cmd -and (Get-LenMasked $l4f1.Cmd) -ceq (Get-LenMasked $l4f0.Cmd) -and (Get-LenMasked $l4f1.Cmd).Contains('|--precomp|PC|') -and -not $l4f1.Err -and -not $l4f0.Err)
Chk 'L4' ($l4Bad.Count -eq 0 -and $l4sOk -and $l4fOk) "hors champ ($($l4cases.Count) cas : profils Standard, Long track et Manuel, case --precomp decochee, haute densite, GCR, ADF, SCP ecrit tel quel) : commandes gw et journal identiques a ceux du reglage decoche ; ecarts : $(if ($l4Bad.Count) { $l4Bad -join ' ; ' } else { 'aucun' }) ; temoins en profil Auto : seules les valeurs de --precomp different, lente [$($l4s1.Pc)] contre [$($l4s0.Pc)] ($l4sOk), rapide [$($l4f1.Pc)] contre [$($l4f0.Pc)] ($l4fOk)"
# L5 (verification du lot A4) : part mesuree depuis la longueur mediane des pistes de l image, par la vraie
# Start-ImageWrite, sur des IPF dont la mediane n est pas la longueur du motif des courbes (100 000 et 105 000 bits :
# echelle de 5 000 bits). Attentes a la main :
#   a) image standard dont toutes les pistes depassent ensemble le motif : 100 pistes de 101 208 bits, tete 0 des
#      cylindres 0 a 29 de 101 600 bits, tete 1 des memes cylindres de 101 707 bits ; mediane 101 208 ; part la plus
#      forte : 499 / 5 000 = 0,0998, sous le seuil de 0,25 : courbes du lecteur telles quelles, aucune ligne, en
#      ecriture lente comme en ecriture rapide (mesurees depuis le motif, les 60 pistes auraient les parts 0,32 et 0,34,
#      au-dessus du seuil) ;
#   b) image a longues pistes (mediane 105 560 bits : famille long track), cylindre 0 de longueur standard : 0.0 de
#      100 320 bits, 0.1 de 100 296 bits : parts 5 240 / 5 000 et 5 264 / 5 000, bornees a 1 : tete 0 : 120 x 100 / 120
#      = 100 ; tete 1 : 99 x 90 / 99 = 90 (mesurees depuis le motif de 105 000 bits : parts 0,936 et 0,941, valeurs 101
#      et 91) ; reglage decoche : courbes long track du lecteur telles quelles
$ovTog = @{}; foreach ($c in 0..29) { $ovTog["$c.0"] = 101600; $ovTog["$c.1"] = 101707 }
$ipfTog = Join-Path $img 'standard-ensemble.ipf'; New-LenIpf $ipfTog $ovTog 101208
$ipfLng = Join-Path $img 'longues-cylindre0.ipf'; New-LenIpf $ipfLng @{ '0.0' = 100320; '0.1' = 100296 } 105560
$l5a = Invoke-LenScn $ipfTog $true $true; $l5af = Invoke-LenScn $ipfTog $false $true
$l5b = Invoke-LenScn $ipfLng $true $true; $l5bo = Invoke-LenScn $ipfLng $true $false
$w5 = '0=100:1=120:40=100:70=90 | 0=90:1=99:40=84:70=65'
$line5 = "Précompensation adaptée à la longueur de 2 piste(s) : 0.0, 0.1. Ces pistes n'ont pas la longueur des autres pistes de l'image (Long track 1,89 us) et reçoivent la précompensation de leur longueur, entre celle de la famille Long track 1,89 us et celle de la famille Standard 2 us ; tête 0 : cylindre 0, 120 → 100 ns ; tête 1 : cylindre 0, 99 → 90 ns."
$l5aOk = ($l5a.Kind -eq 'pc' -and $l5a.Pc -ceq "$LF0 | $LF1" -and $l5a.Len.Count -eq 0 -and -not $l5a.Err -and $l5af.Pc -ceq $LFC -and $l5af.Len.Count -eq 0 -and -not $l5af.Err)
$l5bOk = ($l5b.Kind -eq 'pc' -and $l5b.Pc -ceq $w5 -and $l5b.Len.Count -eq 1 -and [string]$l5b.Len[0] -ceq $line5 -and -not $l5b.Err -and $l5bo.Pc -ceq "$LG0 | $LG1" -and $l5bo.Len.Count -eq 0 -and -not $l5bo.Err)
Chk 'L5' ($l5aOk -and $l5bOk) "part depuis la mediane de l image : image standard dont toutes les pistes depassent ensemble le motif : lente [$($l5a.Pc)], rapide [$($l5af.Pc)], aucune ligne ($l5aOk)$(if ($l5a.Err) { " ; erreur : $($l5a.Err)" }) ; image a longues pistes, cylindre 0 de longueur standard : [$($l5b.Pc)], reglage decoche [$($l5bo.Pc)] ($l5bOk)$(if ($l5b.Err) { " ; erreur : $($l5b.Err)" })"
Set-Curves; $script:TargetDrives = @{}

# ================================================================ T. infobulle du bouton (520, cles i18n)
"--- T : infobulle du bouton « Courbe » (520) et cles i18n"
$src520 = [System.IO.File]::ReadAllText((Join-Path $m '520-ui-ecriture.ps1'), [System.Text.Encoding]::UTF8)
$kNew = "Affiche la courbe de précompensation calibrée que l'écriture applique, pour la famille du profil forcé, sinon de l'image (standard, long track ou haute densité) : mesures, courbe ajustée et valeur retenue pour chaque cylindre."
$kMan = "Profil Manuel : la courbe calibrée du lecteur pour la famille de l'image ; le champ --precomp est transmis tel quel. Pour une image FM, GCR, à codage propre ou haute densité non calibrable, c'est une courbe MFM du lecteur, sans objet pour cette image."
$kOld = "Affiche la courbe de précompensation calibrée pour la famille de l'image (standard ou long track) : mesures, courbe ajustée et valeur retenue pour chaque cylindre."
$tNew = $script:I18n.ContainsKey($kNew) -and $script:I18n[$kNew] -like '*standard, long track or high density*'
$tMan = $script:I18n.ContainsKey($kMan) -and $script:I18n[$kMan] -like 'Manual profile:*'
$cNew = $src520.Contains("(T '" + $kNew.Replace("'", "''") + "')"); $cMan = $src520.Contains('(T "' + $kMan + '")')
$oLeft = $script:I18n.ContainsKey($kOld) -or $src520.Contains($kOld.Replace("'", "''"))
"  cle de l infobulle traduite $tNew, appelee $cNew ; cle du profil Manuel traduite $tMan, appelee $cMan ; ancienne cle restante $oLeft"
if ($tNew) { "  anglais : $($script:I18n[$kNew])" }
Chk 'T1' ($tNew -and $tMan -and $cNew -and $cMan -and -not $oLeft) "m5 : infobulle « ... que l ecriture applique, pour la famille du profil force, sinon de l image (standard, long track ou haute densite) ... » et ligne du profil Manuel, appelees par 520 et traduites ; ancienne cle « (standard ou long track) » retiree"

# ================================================================ D. CHANGELOG et wiki
"--- D : CHANGELOG du worktree et pages du wiki ($Wiki)"
$cl = [System.IO.File]::ReadAllText((Join-Path $Wt 'CHANGELOG.md'), [System.Text.Encoding]::UTF8)
$dNew = @("Avec le profil « Standard 2 us » ou « Long track 1,89 us », il montre la courbe de la famille du profil, celle que l'écriture applique, et non plus celle de l'image. En profil Manuel, il montre la courbe calibrée du lecteur pour la famille de l'image, le champ --precomp étant transmis tel quel ; pour une image FM, GCR, à codage propre ou haute densité non calibrable, c'est une courbe MFM du lecteur, sans objet pour cette image.",
          "Comme pour un flux écrit tel quel, sans format, il est maintenant inactif quand l'écriture n'applique aucune courbe calibrée : case « Précompensation (--precomp) : » (« Précomp. tête 0 (--precomp) : » en écriture lente) décochée ; image FM, GCR ou à codage propre, écrite sans précompensation (sauf avec le profil Manuel) ; en profil Auto, image haute densité non calibrable, écrite avec le profil d'origine.",
          "``Update-CurveButton``, appelé en sortie d'``Update-PrecompForImage`` (case --precomp recochée) et par le gestionnaire de la case --precomp, prend la famille de la décision d'écriture (profil forcé, sinon ``Get-WriteImageFamily``)")
$dOld = @("et ne reste inactif que pour une image à laquelle l'écriture ne transmet pas --precomp", "qui ne grise plus qu'une image à laquelle l'écriture ne transmet pas --precomp")
$dMiss = @($dNew | Where-Object { -not $cl.Contains($_) } | ForEach-Object { Cut $_ 60 }); $dLeft = @($dOld | Where-Object { $cl.Contains($_) })
Chk 'D1' ($dMiss.Count -eq 0 -and $dLeft.Count -eq 0) "B1, m1, m3 : CHANGELOG : entree « Boutons « Courbe » » (profil force, profil Manuel, inactif quand l ecriture n applique aucune courbe calibree, changement annonce) et ligne des developpeurs ; $($dMiss.Count) passage(s) absent(s)$(if ($dMiss.Count) { ' : ' + ($dMiss -join ' | ') }) ; anciens restants : $($dLeft -join ' | ')"
if ($Wiki -and (Test-Path -LiteralPath $Wiki)) {
function Get-WikiText([string]$n) { $p = Join-Path $Wiki $n; if (-not (Test-Path -LiteralPath $p)) { return '' }; return [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) }
$wk = @{ E = (Get-WikiText 'Écriture.md'); P = (Get-WikiText 'Précompensation-et-calibration.md') }
# 12.14 (version finale) : passage du wiki au vocabulaire de la 12.12 (« lecteur qui écrit » : la liste « Lecteur : » du
# bandeau est masquee depuis la 12.12, 149) ; l ancien passage (« choisi dans « Lecteur : » ») devient un passage interdit
$wNew = @(@('E', "affiche la courbe de précompensation calibrée que l'écriture applique, pour le lecteur qui écrit : en profil « Auto », celle de la famille de l'image choisie, standard, long track ou haute densité ; avec « Standard 2 us » ou « Long track 1,89 us », celle de la famille du profil."),
          @('E', "En profil « Manuel », il montre la courbe calibrée du lecteur pour la famille de l'image ; le champ --precomp est transmis tel quel ; pour une image FM"),
          @('E', "Il reste grisé quand l'écriture n'applique aucune courbe calibrée : case « Précompensation (--precomp) : » (« Précomp. tête 0 (--precomp) : » en écriture lente) décochée ; flux écrit tel quel, sans format : SCP, RAW… ; image FM, GCR ou à codage propre, hors profil « Manuel » ; en profil « Auto », image haute densité non calibrable (voir [Formats et limites](Formats-et-limites#détection-de-la-haute-densité)), écrite avec le profil d'origine."),
          @('P', "la courbe que l'écriture applique, de la famille de l'image choisie dans « Image : » en profil « Auto », de celle du profil avec « Standard 2 us » ou « Long track 1,89 us »."),
          @('P', "En profil « Manuel », il montre la courbe calibrée du lecteur pour la famille de l'image, le champ --precomp étant transmis tel quel ; pour une image FM, GCR, à codage propre ou haute densité non calibrable, c'est une courbe MFM du lecteur, sans objet pour cette image."),
          @('P', "Il est grisé quand l'écriture n'applique aucune courbe calibrée (case « Précompensation (--precomp) : », « Précomp. tête 0 (--precomp) : » en écriture lente, décochée ; flux écrit tel quel, sans format : SCP, RAW… ; image FM, GCR ou à codage propre, hors profil « Manuel » ; image haute densité non calibrable en profil « Auto », écrite avec le profil d'origine)"))
$wOld = @(@('E', 'sans format (SCP, RAW...)'), @('E', "pour le lecteur choisi dans « Lecteur : »"), @('E', "pour la famille de l'image choisie, standard, long track ou haute densité, et pour le lecteur"), @('P', 'sans format, SCP, RAW…'),
          @('P', "« Profil précomp. : » : la courbe de la famille de l'image choisie dans « Image : »."))
$wMiss = @($wNew | Where-Object { -not $wk[$_[0]].Contains($_[1]) } | ForEach-Object { "$($_[0]) : $(Cut $_[1] 70)" })
$wLeft = @($wOld | Where-Object { $wk[$_[0]].Contains($_[1]) } | ForEach-Object { "$($_[0]) : $($_[1])" })
Chk 'D2' ($wk.E -and $wk.P -and $wMiss.Count -eq 0 -and $wLeft.Count -eq 0) "B1, m3, m4 : wiki Ecriture.md et Precompensation-et-calibration.md : profil force, profil Manuel, grisage (case decochee, flux tel quel « sans format : SCP, RAW… », FM/GCR, haute densite non calibrable) ; $($wMiss.Count) absent(s)$(if ($wMiss.Count) { ' : ' + ($wMiss -join ' | ') }) ; anciens restants : $($wLeft -join ' | ')"
} else { "  D2 saute (wiki absent)" }

$nk = if ($script:Fail) { ' ; NON CONFORMES : ' + ($script:FailIds -join ', ') } else { '' }
"=== bilan logic-1210-rc6fix1-d : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
exit $(if ($script:Fail) { 1 } else { 0 })
