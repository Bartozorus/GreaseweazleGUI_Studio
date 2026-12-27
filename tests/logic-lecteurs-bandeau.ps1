param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci, [string]$Before = '')
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.11 (lot LN-b) : lecteurs enregistres, interface (fin du module 112, et les lignes ajoutees a 110, 120, 140, 240, 250,
# 260, 270, 276, 300, 510, 520, 540 et 600). Liste « Lecteur : » du bandeau, liaison au reglage drive, lecteur a confirmer,
# verrou et molette, fenetre « Lecteurs enregistres » construite sans etre affichee.
#  U  bandeau : instructions reelles de 510 sur des controles jamais affiches, fenetre de 800 px : registre vide, positions,
#     libelles et infobulle de la 12.10 au pixel pres ; disposition elargie en francais et en anglais (aucun
#     chevauchement, rien sur le sous-titre, nom le plus large admis entier), retour a la 12.10 ; textes courts de la ligne
#     d etat (439 px) et du libelle de la restauration (290 px), texte d etat et controles de la fenetre (aucun texte coupe).
#  D  liste, reglage drive, gestionnaire reel du bandeau (520), detection, en-tete du journal ; D7 lecteur du bandeau
#     deplace puis rechargement par la vraie Load-Config, nomme vers sa fiche ; D8 dernier lecteur relu, courbes d un
#     autre calcul mises de cote avec lui ; D11 fiche sans connexion hors de la liste.
#  K  lecteur a confirmer, confirmation (textes, refus, -Write, -Target), K4 calibration croisee reelle (lecteur cible
#     enregistre ou non) ; K5 les cinq fonctions reelles qui engagent une operation (Start-ImageWrite, Start-LevelCalib,
#     Start-PrecompCalib, Start-ContentMeasure, Start-Restore) : jamais sans la confirmation quand elle est due, jamais
#     avec un registre vide, refus note dans la surcharge de la Bibliotheque ; K6 confirmation de nouveau due quand la
#     fenetre ajoute un lecteur a la connexion du lecteur du bandeau.
#  L  verrou de la liste (Update-DriveLock), branche au minuteur principal (600) ; molette et choix a la main
#     (gestionnaires reels de 510).
#  P  fenetre : Get-DriveEditPlan, Invoke-DriveEditPlan, Get-DriveRows, suppression, textes qui annoncent la copie.
#  Y  textes completes pour un lecteur enregistre seulement (case de la mesure, fenetre de decision, cibles ecartees,
#     libelle de la restauration) : sinon ceux de la 12.10, mot pour mot.
#  I  statique : confirmation avant toute creation d etat, gestionnaire du bandeau, lignes ajoutees gardees par « registre
#     non vide », textes francais et anglais de la specification, documents (D12 : entrees du CHANGELOG conformes au
#     comportement prouve par L1, Y2b et P1).
#  Q  avec -Before <copie de la source d avant le lot> (aucune dans le depot) : bandeau de cette source, memes positions,
#     libelles et infobulle.
#  W  (12.11 rc2.2) choix de l utilisateur dans la liste deroulee : la liste du bandeau recoit sa poignee (fenetre jamais
#     affichee) et le clic sur un element est rejoue par les messages natifs que la liste recoit alors (CB_SETCURSEL, puis
#     CBN_SELENDOK et CBN_SELCHANGE reflechis, passes a sa methode WndProc) : vue, libelle du bandeau, libelle « Lecteur qui
#     ecrit », sonde de la case et de la ligne, garde de l ecriture pour un lecteur cible, dernier lecteur, journal ; choix
#     par le code avec poignee (gestionnaire execute une fois) ; corps des deux gestionnaires de 520 identiques ; fleches
#     sur la liste fermee et clic liste ouverte, avant ou apres CBN_SELCHANGE : lecteur a confirmer (W6).
# Fonctions et instructions reelles extraites par l arbre syntaxique, ecrites dans des fichiers de travail puis chargees
# par dot-source. Aucun gw, aucune fenetre affichee, aucune compilation. Non couvert ici : les evenements reels d une
# liste WinForms affichee autres que ceux rejoues en W (ordre exact des messages d un clic reel, molette, clavier,
# DroppedDown pendant un clic), le rendu du bandeau et de la fenetre.
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
Import-TestWinForms
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tAsg = [System.Management.Automation.Language.AssignmentStatementAst]
$tVar = [System.Management.Automation.Language.VariableExpressionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
$tIf = [System.Management.Automation.Language.IfStatementAst]
$tStr = [System.Management.Automation.Language.StringConstantExpressionAst]
$tExp = [System.Management.Automation.Language.ExpandableStringExpressionAst]
$utf8 = New-Object System.Text.UTF8Encoding($false)
$mods = Join-Path $Wt 'src\modules'

# ---------------------------------------------------------------- arbres, fonctions, instructions
$script:AstOf = @{}
function Get-LbAst([string]$path) {
    if (-not $script:AstOf.ContainsKey($path)) {
        $tk = $null; $er = $null
        $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
        if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
        $script:AstOf[$path] = $a
    }
    return $script:AstOf[$path]
}
function Get-LbModule([string]$dir, [string]$prefix) {
    $f = @(Get-ChildItem -LiteralPath $dir -Filter "$prefix-*.ps1" -File)
    if ($f.Count -ne 1) { return '' }
    return $f[0].FullName
}
function Get-LbFnAsts([string]$path) { return @((Get-LbAst $path).FindAll({ param($x) $x -is $tFn }, $false)) }
function Get-LbFnAst([string]$dir, [string]$prefix, [string]$name) {
    $p = Get-LbModule $dir $prefix
    if (-not $p) { return $null }
    foreach ($fd in (Get-LbFnAsts $p)) { if ($fd.Name -eq $name) { return $fd } }
    return $null
}
function Write-LbGen([string]$path, [string[]]$parts) { [System.IO.File]::WriteAllText($path, ((@($parts) -join "`r`n`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true))) }
function Get-LbStmts([string]$dir, [string]$prefix, [string]$from, [string]$to) {
    # Instructions du niveau du script d un module, de celle qui commence par $from a celle qui commence par $to comprises
    $p = Get-LbModule $dir $prefix
    $l = @(); $on = $false
    foreach ($s in (Get-LbAst $p).EndBlock.Statements) {
        $t = $s.Extent.Text
        if (-not $on -and $t.StartsWith($from)) { $on = $true }
        if ($on) { $l += $t }
        if ($on -and $t.StartsWith($to)) { break }
    }
    return ,@($l)
}
$want = [ordered]@{
    '100' = @('New-GlyphBitmap', 'New-ButtonIcon', 'New-RoundRect', 'Set-Btn', 'New-Label', 'New-BannerLabel', 'Get-HomeCard', 'New-HomeCard', 'Get-DlgPalette', 'New-DlgPicto', 'New-DlgBanner', 'Draw-DlgBanner',
              'Get-DlgButtonWidth', 'Set-DlgFit', 'Clear-DlgGdi', 'Fit-ControlText')
    '110' = @('Get-CommonArgs', 'Get-AppBusy', 'Complete-DriveDetect', 'Get-LogExportHeader')
    '112' = @('*')
    '149' = @('*')                    # 12.12 finale (lot D) : page « Lecteurs » (cas G)
    '120' = @('ConvertTo-SettingValue', 'Get-Setting', 'Set-SettingStore', 'Set-SettingCtlValue', 'Set-Setting', 'Register-SettingCtl', 'Update-SettingDependents', 'Get-SettingText', 'Reset-Settings', 'Import-Settings', 'Export-Settings',
              'Update-LegacyCleanDefault', 'Update-LegacyLevelMode', 'Update-LegacyEraseMode', 'Update-LegacyZoneFix', 'Test-ContentLevelSettings', 'Backup-ConfigBeforeRef', 'Export-CurveView', 'Export-DriveCurves', 'Import-DriveCurves',
              'Export-TargetDrives', 'Import-TargetDrives', 'Get-FileStamp', 'Test-ConfigSaved', 'Get-ConfigHoldLine', 'Test-ConfigFree', 'Save-Config', 'Get-Cfg', 'Set-Num', 'Set-Combo', 'Load-Config')
    '140' = @('Get-DriveIds', 'Get-TargetDrive', 'Set-TargetDrive', 'Get-TargetDriveItems', 'Get-TargetCurves', 'Update-TargetDriveUi', 'Start-ImageWrite', 'Get-TargetWriteInfo')
    # 12.11 rc8 (R17) : configuration des recalages et de la memoire des ecritures pour un lecteur cible (Save-Config,
    # Load-Config), recalage de la courbe choisie dans la fenetre « Lecteurs » (Set-DrivesDialogDetail)
    '172' = @('Get-TargetRecalBrandsText', 'Get-TargetRecalBrandCounts', 'Get-TargetRecalApplied',   # 12.15 (etape 12r) : valeur de chaque marque
              'Export-TargetRecal', 'Export-LastTargetWrites', 'Import-TargetRecal', 'Import-LastTargetWrites', 'Get-TargetRecalNs', 'Get-TargetRecalSummaryText', 'Get-TargetRecalEntry', 'Get-TargetRecalKey',
              'Get-TargetRecalReads', 'ConvertTo-RecalDate', 'Remove-TargetRecal', 'Get-TargetRuleShift', 'Get-TargetRecalItemK',
              'Export-TargetRecalSince', 'Import-TargetRecalSince', 'Get-TargetRecalSince', 'Select-TargetRecalItems', 'ConvertTo-TargetWriteMemCfg', 'ConvertFrom-TargetWriteMemCfg', 'ConvertFrom-TrackSpans')   # 12.15 rc2 (C5.2, C5.4) ; etape 12q (liste des pistes ecrites)
    '143' = @('Export-PatternTables', 'Import-PatternTables', 'ConvertTo-PatternCfg', 'ConvertFrom-PatternCfg', 'ConvertTo-PatternMemCfg', 'ConvertFrom-PatternMemCfg',   # 12.15 rc3 (Save-Config, Load-Config)
              'Get-PatternRescuePath', 'Read-PatternRescue', 'Sync-PatternRescue', 'Save-PatternRescue', 'Resume-PatternRescue', 'Get-PatternRescueList', 'Get-PatternRescueText', 'Get-PatternCfgText', 'Move-PatternRescue', 'Write-PatternRescueLog',
              'ConvertTo-PatternMapCfg', 'ConvertFrom-PatternZoneCfg', 'Get-PatternRescueWhy')   # copie de secours des tables
    '145' = @('Update-WSourceLabel')
    '210' = @('Draw-PictoFloppy', 'Draw-PictoDrive')
    '220' = @('Get-CurveDate', 'Get-DriveFamilyCurves', 'Set-PrecompFieldsOwner')   # 12.15 rc2 (C3) : proprietaire des champs (Set-Defaults, Load-Config)
    '230' = @('Set-PrecompBound', 'Test-CurveHd', 'Get-CalibFamilyName', 'Get-Median', 'Get-CurveCalc', 'Get-CurveCalcRef', 'Test-CurveCalcOk', 'Get-CurveCalcText', 'ConvertTo-CurveConfig', 'ConvertTo-LevelConfig', 'ConvertTo-LevelBrandConfig',
              'ConvertFrom-LevelBrandConfig', 'ConvertFrom-LevelConfig', 'ConvertFrom-CurveConfig')
    '240' = @('Get-CalibDriveArgsFor', 'Get-CalibStoreDrive', 'Split-CrossDrive', 'Get-CrossCalibTargets', 'Get-CurveKeyLabel', 'Get-DriveCurveKey', 'Split-DriveCurveKey', 'Get-DriveCurve', 'Set-DriveCurve', 'Sync-PrecompCurves',
              'Get-DriveCurveKeys', 'Get-DriveCurveLabel')
    '260' = @('Start-LevelCalib')
    '265' = @('Get-LevelBrandKey')
    '270' = @('Start-PrecompCalib', 'Start-CrossCalib', 'Update-CalibProgress')
    '274' = @('Get-DriveK', 'Get-StaleDriveFactors', 'ConvertTo-FiniteOrNull', 'Get-ConfigDouble', 'Get-RecValues', 'ConvertTo-ContentConfig', 'ConvertFrom-ContentConfig')
    '276' = @('Start-ContentMeasure')
    '300' = @('Update-RsDrive', 'Start-Restore', 'Get-RestoreDefaultDir', 'Get-RestoreFolderLoaded')   # 12.15 rc2 (D4) : les deux dernieres (Load-Config)
}
$parts = New-Object System.Collections.Generic.List[string]
$missing = @(); $nFn = 0
foreach ($px in @($want.Keys)) {
    $p = Get-LbModule $mods $px
    if (-not $p) { $missing += "module $px"; continue }
    $fds = Get-LbFnAsts $p
    if (@($want[$px]) -contains '*') { foreach ($fd in $fds) { $parts.Add($fd.Extent.Text); $nFn++ }; continue }
    foreach ($n in @($want[$px])) {
        $hit = @($fds | Where-Object { $_.Name -eq $n })
        if ($hit.Count -ne 1) { $missing += $n; continue }
        $parts.Add($hit[0].Extent.Text); $nFn++
    }
}
$genFn = Join-Path $here 'gen-fonctions.ps1'
Write-LbGen $genFn @($parts)
# Etat reel : affectations du niveau du script, dans l ordre du module
$wantState = [ordered]@{
    '000' = @('$script:Version', '$script:CalibCalc', '$script:CalibCalcHd', '$script:ContentCalc', '$script:CalibAlgo', '$script:OldCalib')
    '040' = @('$script:AlignRef', '$script:PrecompStd', '$script:PrecompLong', '$script:PrecompStdDefault', '$script:PrecompLongDefault', '$script:PrecompThresholdNs', '$script:JitterStdOk', '$script:JitterStdWatch',
              '$script:JitterOk', '$script:JitterWatch', '$script:AlignRefLabel', '$script:SettingDefs', '$script:Settings', '$script:SettingCtl', '$script:SettingOf', '$script:SettingSync', '$script:OpOverride',
              '$script:ContentKMid', '$script:ContentKLow', '$script:ContentKeepMeasures', '$script:HomeCalApp', '$script:HomeCalFmt',
              '$script:DriveReg', '$script:DriveLast', '$script:DriveChecked', '$script:DriveCur', '$script:DriveRescued', '$script:DriveRescueText', '$script:DriveRescuePairs', '$script:DriveBlockKeep',
              '$script:DriveNameMax', '$script:DriveListWidth', '$script:DriveBackupKeep', '$script:DriveReserved')
    '500' = @('$script:Theme', '$script:Glyph', '$script:BtnHoverNormal')
    '520' = @('$script:BtnFont', '$script:BtnFontBold')
    '550' = @('$script:CleanPrefs')
    '560' = @('$script:CalRedo', '$script:CalHardNsDefault', '$script:CalHardMinNs', '$script:CalHardMaxNs', '$script:CalHardNs', '$script:CalWarmupDefault', '$script:CalWarmupMinutes', '$script:DriveActivity', '$script:DriveCurves',
              '$script:PrecompCurves', '$script:CurveKeys', '$script:LevelFormat', '$script:LevelShifts', '$script:LevelBrand', '$script:LevelBrands', '$script:ConfigRefBackupKeep', '$script:TargetDrives', '$script:CalHardNsUser', '$script:CalHardAuto')
    '565' = @('$script:ContentKMax', '$script:ContentMeasures')
}
$stateParts = New-Object System.Collections.Generic.List[string]
$stateMissing = @()
foreach ($px in @($wantState.Keys)) {
    $ast = Get-LbAst (Get-LbModule $mods $px)
    $names = @($wantState[$px]); $seen = @{}
    foreach ($st in $ast.EndBlock.Statements) {
        if ($st -is $tAsg -and $names -contains $st.Left.Extent.Text -and -not $seen.ContainsKey($st.Left.Extent.Text)) { $stateParts.Add($st.Extent.Text); $seen[$st.Left.Extent.Text] = $true }
    }
    foreach ($n in $names) { if (-not $seen.ContainsKey($n)) { $stateMissing += "$px $n" } }
}
$genState = Join-Path $here 'gen-etat.ps1'
Write-LbGen $genState @($stateParts)
# Instructions reelles : bandeau (510, jusqu a la remise a zero de ses positions relevees), gestionnaire du bandeau (520),
# carte de l Accueil (540)
$st510 = Get-LbStmts $mods '510' '$pnlTop = ' '$script:DriveBanner = '
# 12.11 rc2.2 : gestionnaires du changement de lecteur : TextChanged (choix par le code) et SelectedIndexChanged (choix de
# l utilisateur dans la liste deroulee, fenetre affichee)
$st520 = @((Get-LbAst (Get-LbModule $mods '520')).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$cmbDrive.Add_TextChanged(') -or $_.Extent.Text.StartsWith('$cmbDrive.Add_SelectedIndexChanged(') } | ForEach-Object { $_.Extent.Text })
$st540 = Get-LbStmts $mods '540' '$cardDrives' '$script:DrvDlg'
$genBan = Join-Path $here 'gen-bandeau.ps1'; Write-LbGen $genBan @($st510)
$genHdl = Join-Path $here 'gen-gestionnaire.ps1'; Write-LbGen $genHdl @($st520)
$genCard = Join-Path $here 'gen-carte.ps1'; Write-LbGen $genCard @($st540)

# ---------------------------------------------------------------- table I18n reelle, T, etat, fonctions
$Language = 'fr'
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' -File | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$script:IconFont = $null
$fams = @((New-Object System.Drawing.Text.InstalledFontCollection).Families | ForEach-Object { $_.Name })
foreach ($fx in @('Segoe Fluent Icons', 'Segoe MDL2 Assets')) { if ($fams -contains $fx) { $script:IconFont = $fx; break } }
. $genState
. $genFn

# ---------------------------------------------------------------- remplacants (gw, fenetres, onglets) et horloge
$script:Log = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text) { $script:Log.Add($text) }
function Get-LbLog([string]$like) { return @($script:Log | Where-Object { $_ -like $like }) }
$script:Asks = New-Object System.Collections.Generic.List[object]
$script:AskAnswer = 'go'
function Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null, [string]$HelpPage = '') {
    # Confirmation repondue par le test : 'go' (bouton principal, case cochee), 'alt' (second bouton), 'close' (Fermer)
    $script:Asks.Add(@{ Title = $Title; Heading = $Heading; Text = $Text; Check = $Check; GoText = $GoText; GoGlyph = $GoGlyph; Level = $Level; AltText = $AltText })
    $a = [string]$script:AskAnswer
    if ($a -eq 'alt' -and -not $AltText) { $a = 'close' }
    $script:ConfirmChoice = $a
    return ($a -eq 'go')
}
$script:Msgs = New-Object System.Collections.Generic.List[object]
$script:MsgAnswer = 'Yes'
function Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') {
    $script:Msgs.Add(@{ Text = $text; Title = $title; Buttons = $buttons })
    if ($buttons -eq 'YesNo') { return [string]$script:MsgAnswer }
    return 'OK'
}
function Set-CalibScale([string]$fam) { }
function Update-WBoundUi { }      # 12.11 rc4 (R2) : liste « Borne de precompensation » de l onglet Ecriture (145), mise a jour par la vraie Set-PrecompBound (Load-Config)
function Update-SlowUi { }
function Update-RsRules { }
function Update-RsFmtFound { }
function Update-RsCalib { }
function Update-CmpFmtFound { }
function Reset-LibDat { }
function Update-WritePlanUi { }   # 12.15 rc3 : reglage patternTable (Update-SettingDependents)
function Set-JitterThresholds([int]$ok, [int]$watch) { $script:JitterOk = $ok; $script:JitterWatch = $watch }
function Test-RawFluxWrite([string]$img, [string]$fmt) { return $false }
function Get-ImageEncoding([string]$path, [string]$fmt) { return @{ NonMfm = $false; Name = 'MFM' } }
function Render-Banner { }
function Open-HelpForTab { }
function Set-TargetDriveLayout { }
$script:PrecompCalls = 0
function Update-PrecompForImage([string]$p) { $script:PrecompCalls++ }
function Show-DrivesDialog { $script:DrvShown++ }
# 12.11 rc4 (R1) : fenetre d un geste repondue par le test ; fenetre Courbe remplacee
$script:EditCalls = New-Object System.Collections.Generic.List[string]
$script:EditAnswer = $null
function Show-DriveEditDialog([string]$mode, $row) { $script:EditCalls.Add("$mode|$(if ($row) { [string]$row.Drive })"); return $script:EditAnswer }
$script:CurveShown = New-Object System.Collections.Generic.List[object]
function Show-CurvesWindow($cvs, $Owner = $null) { $script:CurveShown.Add(@($cvs | Where-Object { $_ })) }
$script:TNow = New-Object datetime(2026, 11, 20, 18, 2, 11)
function Get-Date {
    param([string]$Format)
    if ($Format) { return $script:TNow.ToString($Format, [System.Globalization.CultureInfo]::InvariantCulture) }
    return $script:TNow
}
function Step-LbClock([int]$seconds = 60) { $script:TNow = $script:TNow.AddSeconds($seconds) }

# ---------------------------------------------------------------- controles reels, jamais affiches
$tip = New-Object System.Windows.Forms.ToolTip
$form = New-Object System.Windows.Forms.Form
$form.ClientSize = New-Object System.Drawing.Size(800, 682)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
$bold = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold)
$split = New-Object System.Windows.Forms.SplitContainer
$ctlNames = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
foreach ($v in (Get-LbAst (Get-LbModule $mods '120')).FindAll({ param($x) $x -is $tVar }, $true)) {
    $n = [string]$v.VariablePath.UserPath
    if ($n -cmatch '^(txt|chk|cmb|num|lbl)[A-Z]\w*$') { [void]$ctlNames.Add($n) }
}
foreach ($n in @('cmbWProfile', 'chkWPrecomp', 'cmbWTarget', 'lblWTarget', 'lblWCal', 'lblRsDrive')) { [void]$ctlNames.Add($n) }
$nCtl = 0
foreach ($n in @($ctlNames)) {
    $c = $null
    if ($n -like 'txt*') { $c = New-Object System.Windows.Forms.TextBox }
    elseif ($n -like 'chk*') { $c = New-Object System.Windows.Forms.CheckBox }
    elseif ($n -like 'cmb*') { $c = New-Object System.Windows.Forms.ComboBox }
    elseif ($n -like 'num*') { $c = New-Object System.Windows.Forms.NumericUpDown }
    else { $c = New-Object System.Windows.Forms.Label }
    Set-Variable -Name $n -Value $c -Scope Script
    $nCtl++
}
[void]$cmbWProfile.Items.AddRange([object[]]@('Auto', 'Standard 2 us', 'Long track', 'Manuel'))
$cmbWProfile.SelectedIndex = 0; $chkWPrecomp.Checked = $true
$cmbWTarget.DropDownStyle = 'DropDownList'; $cmbWTarget.Width = 150
$lblRsDrive.Size = New-Object System.Drawing.Size(290, 20); $lblRsDrive.AutoEllipsis = $true
$script:DelayCtrls = [ordered]@{}
$script:GwFormats = @{ 'amiga.amigados' = $true }
$script:GwExe = Join-Path $here 'gw-absent.exe'
$codes = [string[]]@($script:SettingDefs['drive'].Codes)
$nCtlDrive0 = 0; if ($script:SettingCtl.ContainsKey('drive')) { $nCtlDrive0 = @($script:SettingCtl['drive']).Count }
# Bandeau (510) puis gestionnaire du bandeau (520) et carte de l Accueil (540), instructions reelles
. $genBan
$form.Controls.Add($pnlTop)
Fit-ControlText $form
. $genHdl
$tabH = New-Object System.Windows.Forms.Panel
. $genCard
$nCtlDrive1 = @($script:SettingCtl['drive']).Count

# ---------------------------------------------------------------- donnees factices
function New-Cv([string]$drive, [string]$fam, $head, [string]$date, [string]$spec, [string]$target = '') {
    $v0 = [int](($spec -split '[=:]')[1])
    return @{ Family = (Get-CalibFamilyName $fam); Head = $head; Drive = $drive; Target = $target; Date = $date; Model = 'M1'; Spec = $spec; Method = 'motif'
              Version = '12.10'; Algo = 'seg1'; Calc = [string]$script:CalibCalc; KeptFor = ''; Breaks = [int[]]@(); Values = [int[]]@(0..79 | ForEach-Object { $v0 + $_ }); Cyls = [int[]]@(0, 40, 79)
              Ys = [double[]]@(40.5, 80.5, 119.5); Sig = [double[]]@(3.5, 3.5, 3.5); Kinds = [string[]]@('zero', 'zero', 'zero'); Res = [double[]]@(0.5, -0.5, 0.25); Converged = $true
              MaxX = 300; MaxNs = 400; Slope = 0.8; Bits = 100000; Test = 'fine'; Contra = [int[]]@(); DentLo = [int[]]@(); DentHi = [int[]]@(); DentNs = [double[]]@() }
}
function Select-LbDrive([string]$id) {
    # Choix par le code (liste fermee ou chargement) : le gestionnaire reel du bandeau s execute
    $cmbDrive.SelectedItem = $id
    if ([string]$cmbDrive.Text -cne $id) { throw "liste du bandeau : « $($cmbDrive.Text) » au lieu de « $id »" }
}
function Reset-LbWorld([string]$tag) {
    # Depart de chaque cas : memoire neuve, registre vide, liste de six elements sur A, application au repos, dossier de
    # configuration neuf sous le dossier de travail du test
    $dir = Join-Path (Join-Path $here 'cfg') $tag
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    [void](New-Item -ItemType Directory -Path $dir -Force)
    $script:ConfigFile = Join-Path $dir 'GreaseweazleGUI.json'
    $script:TNow = New-Object datetime(2026, 11, 20, 18, 2, 11)
    $script:DriveCurves = @{}; foreach ($k in $script:CurveKeys) { $script:PrecompCurves[$k] = $null }
    $script:PrecompStd = $script:PrecompStdDefault; $script:PrecompLong = $script:PrecompLongDefault
    $script:OldCalib = $null; $script:LevelShifts = @{}; $script:LevelBrands = @(); $script:ContentMeasures = @(); $script:TargetDrives = @{}; $script:LevelBrand = ''
    $script:DriveReg = [ordered]@{}; $script:DriveLast = @{}; $script:DriveChecked = ''
    $script:DriveRescued = $false; $script:DriveRescueText = $null; $script:DriveRescuePairs = $null; $script:DriveBlockKeep = $false
    $script:Restore = $null; $script:Cal = $null; $script:Rep = $null; $script:WriteWarm = $null; $script:Detect = $null; $script:GwProc = $null
    $script:Chain = New-Object 'System.Collections.Generic.Queue[scriptblock]'; $script:AlignLoop = $false; $script:CalRedo = $null
    $script:DriveActivity = @{}; $script:OpOverride = $null; $script:CurveForm = $null; $script:AfterCalib = ''; $script:CalCrossAsk = $null
    $txtDev.Text = ''
    Update-DriveList
    if ([string]$cmbDrive.Text -cne 'A') { Select-LbDrive 'A' }
    Set-Setting 'drive' 'A'
    $script:DriveCur = 'A'; $script:DriveChecked = ''
    $script:Log.Clear(); $script:Asks.Clear(); $script:Msgs.Clear(); $script:AskAnswer = 'go'; $script:MsgAnswer = 'Yes'
}
function Add-LbDrive([string]$name, [string]$conn, [string]$from = '') {
    # Lecteur enregistre par l action reelle du registre, puis liste du bandeau (ce que fait la fenetre)
    Step-LbClock 1
    $r = Add-NamedDrive $name $conn $from
    if (-not $r.Ok) { throw "Add-NamedDrive $name : $($r.Why)" }
    Update-DriveList
    return $r
}
function Set-LbTwoOnA {
    # Deux lecteurs sur A : Sony MPF920 (lecteur non enregistre de A nomme, ses courbes) et TEAC FD-235HF (neuf) ; un
    # lecteur non enregistre sur 0 avec une courbe
    Set-DriveCurve 'A' 'std' (New-Cv 'A' 'std' $null '30/10/2026 09:00' '0=20:40=60')
    Set-DriveCurve '0' 'std' (New-Cv '0' 'std' $null '02/11/2026 10:00' '0=23:40=63')
    Sync-PrecompCurves
    [void](Add-LbDrive 'Sony MPF920' 'A' 'A')
    [void](Add-LbDrive 'TEAC FD-235HF' 'A')
}
function Get-LbRow([string]$drive) { foreach ($r in (Get-DriveRows)) { if ([string]$r.Drive -ceq $drive) { return $r } }; return $null }
function Get-LbBaks { return @(Get-ChildItem -LiteralPath (Split-Path -Parent $script:ConfigFile) -File | Where-Object { $_.Name -like '*.lecteurs-*.bak' }).Count }
function Get-LbView { return (@($script:CurveKeys | Where-Object { $script:PrecompCurves[$_] } | ForEach-Object { "$_=$($script:PrecompCurves[$_].Spec)" }) -join ',') }
function Get-LbItems { return (@($cmbDrive.Items | ForEach-Object { [string]$_ }) -join ',') }
function Invoke-En([scriptblock]$b) { $script:Lang = 'en'; try { return (& $b) } finally { $script:Lang = 'fr' } }
function W([string]$s, $f = $form.Font) { return [System.Windows.Forms.TextRenderer]::MeasureText($s, $f).Width }
$wide = Get-DriveWidestName $form.Font

"logic-lecteurs-bandeau : $Wt ; $nFn fonctions reelles, $($stateParts.Count) affectations d etat, $($st510.Count) instructions du bandeau, $nCtl controles jamais affiches ; PowerShell $($PSVersionTable.PSVersion)$(if ($Before) { ' ; source d avant fournie (-Before)' })"

# ================================================================ H. harnais
'--- H. harnais'
Chk 'H1' ($missing.Count -eq 0 -and $stateMissing.Count -eq 0 -and $st510.Count -ge 20 -and $st520.Count -eq 2 -and $st540.Count -eq 2 -and $cardDrives -and $lblDrive -and $lblCom -and -not $form.Visible) "fonctions, etat et instructions reels trouves (absents : $(@($missing + $stateMissing) -join ', ')) ; bandeau, carte et libelles nommes crees, fenetre jamais affichee"
Chk 'H2' ($nCtlDrive1 -eq $nCtlDrive0 + 1 -and $pnlTop.Width -eq 800 -and $cmbDrive.Items.Count -eq 6 -and $script:CalibCalc -eq '12.10' -and $script:ContentCalc -eq '12.11') "liste du bandeau liee au reglage drive par Register-SettingCtl (une liaison de plus que l etat de 040 : $nCtlDrive0 -> $nCtlDrive1) ; bandeau de $($pnlTop.Width) px ; CalibCalc $($script:CalibCalc) inchange, ContentCalc $($script:ContentCalc) (12.11 rc6, R15 : facteur par l asymetrie)"

# ================================================================ U. bandeau, registre vide : 12.10 au pixel pres
'--- U. bandeau et textes courts'
# Positions de la 12.10 dans 510 (repere de 790 px, 510:8-47 de la 12.10, specification § 6.1) : litteraux de la source
$ban1210 = [ordered]@{ lblGwStatus = @("New-BannerLabel '' '556,10'"); lblDrive = @("New-BannerLabel (T 'Lecteur :') '500,37'"); cmbDrive = @("`$cmbDrive.Location = '556,34'", "`$cmbDrive.Width = 45"); lblCom = @("New-BannerLabel (T 'COM :') '612,37'")
             txtDev = @("`$txtDev.Location = '652,34'", "`$txtDev.Width = 50"); chkTime = @("`$chkTime.Location = '712,35'", "`$chkTime.Width = 70"); chkExpert = @("`$chkExpert.Location = '404,5'"); btnHelpTop = @("`$btnHelpTop.Location = '404,28'", "`$btnHelpTop.Size = '84,34'") }
$lit = @(); $all510 = ($st510 -join "`n"); foreach ($k in @($ban1210.Keys)) { foreach ($x in @($ban1210[$k])) { if (-not $all510.Contains([string]$x)) { $lit += "$k ($x)" } } }
function Get-LbBannerPos {
    $o = [ordered]@{}
    $o.lblGwStatus = "$($lblGwStatus.Left),$($lblGwStatus.Top)"; $o.lblDrive = "$($lblDrive.Left),$($lblDrive.Top)"
    $o.cmbDrive = "$($cmbDrive.Left),$($cmbDrive.Top) w$($cmbDrive.Width)"; $o.lblCom = "$($lblCom.Left),$($lblCom.Top)"
    $o.txtDev = "$($txtDev.Left),$($txtDev.Top) w$($txtDev.Width)"; $o.chkTime = "$($chkTime.Left),$($chkTime.Top) w$($chkTime.Width)"
    $o.chkExpert = "$($chkExpert.Left),$($chkExpert.Top)"; $o.btnHelpTop = "$($btnHelpTop.Left),$($btnHelpTop.Top) w$($btnHelpTop.Width)"
    return $o
}
function Get-LbPosText($o) { return (@($o.Keys | ForEach-Object { "$_ $($o[$_])" }) -join ' ; ') }
# 12.11 (version finale, adapte a dessein) : infobulle de la liste « Lecteur : » sans la detection au demarrage, retiree en
# rc3 ($tipBan, 510 et 019) ; celle de la 12.10 ($tip1210, texte seul : sa cle n est plus dans la table) ne sert plus qu a la
# source d avant le lot (Q1, -Before)
$tip1210 = "A/B = bus IBM-PC (nappe avec twist) - typiquement le lecteur PC`n0 à 3 = bus Shugart (nappe droite) - typiquement le lecteur Amiga`nAu démarrage, l'application sélectionne le premier lecteur qui répond."
$tipBan = (T "A/B = bus IBM-PC (nappe avec twist) - typiquement le lecteur PC`n0 à 3 = bus Shugart (nappe droite) - typiquement le lecteur Amiga`nAu démarrage, l'application ne cherche pas les lecteurs : elle reprend la connexion choisie à la session précédente.`nLa carte « Tester le Greaseweazle » de l'Accueil dit quelles connexions répondent.")
$pos0 = Get-LbBannerPos
$tip0 = [string]$tip.GetToolTip($cmbDrive)
$mov = @($pnlTop.Controls | Where-Object { $_.Left -lt 400 -or $_.Top -lt 0 }).Count
Chk 'U0' ($lit.Count -eq 0 -and $pos0.cmbDrive -ceq '566,34 w45' -and $pos0.lblDrive -ceq '510,37' -and $pos0.lblCom -ceq '622,37' -and $pos0.txtDev -ceq '662,34 w50' -and $mov -eq 0 -and $lblDrive.Text -ceq 'Lecteur :' -and $lblCom.Text -ceq 'COM :' -and $tip0 -ceq $tipBan -and (Get-LbItems) -ceq 'A,B,0,1,2,3' -and $cmbDrive.Enabled -and $null -eq $script:DriveBanner) "registre vide : positions et tailles du bandeau donnees par les litteraux de la 12.10 (510:8-47 ; absents : $($lit -join ', ')), instructions reelles executees dans une fenetre de 800 px puis Fit-ControlText (+10 px, « Chrono » et « Mode expert » ajustes a leur texte comme en 12.10) : $(Get-LbPosText $pos0) ; libelles « Lecteur : » et « COM : », infobulle de la 12.11 (sans detection au demarrage), six elements, aucune fonction de disposition appelee"
# U0b (12.11, version finale) : infobulle d apres le demarrage de la 12.11 : ni « premier lecteur qui repond », ni
# detection ; connexion reprise, diagnostic de la carte « Tester le Greaseweazle » ; anglais mot pour mot ; ancienne cle
# retiree de la table
$tipEn = Invoke-En { T $tipBan }
$tipEnWant = "A/B = IBM-PC bus (twisted cable) - typically the PC drive`n0 to 3 = Shugart bus (straight cable) - typically the Amiga drive`nAt startup, the application does not look for drives: it restores the connection chosen in the previous session.`nThe `"Test the Greaseweazle`" card on the Home tab tells which connections respond."
Chk 'U0b' (-not $tip0.Contains('premier lecteur qui répond') -and $tip0.Contains("l'application ne cherche pas les lecteurs : elle reprend la connexion choisie") -and $tip0.Contains('« Tester le Greaseweazle »') -and $tipEn -ceq $tipEnWant -and -not $script:I18n.ContainsKey($tip1210)) "infobulle : « $($tip0 -replace "`n", ' / ') » ; anglais : « $($tipEn -replace "`n", ' / ') »"
Reset-LbWorld 'u'
Set-LbTwoOnA
Select-LbDrive 'Sony MPF920'
$posW = Get-LbBannerPos
$lblA = [string]$lblDrive.Text; $pwA = $lblDrive.PreferredWidth
Select-LbDrive 'TEAC FD-235HF'
$lblT = [string]$lblDrive.Text; $posT = Get-LbBannerPos
Select-LbDrive 'A'
$lblM = [string]$lblDrive.Text; $posM = Get-LbBannerPos
$tipW = [string]$tip.GetToolTip($cmbDrive)
$tipWant = $tipBan + "`n`n" + ((T "Lecteurs : {0}.`nLeurs calibrations sont rangées sous leur nom, quelle que soit leur connexion.`nL'application ne reconnaît pas le lecteur branché : choisissez-le ici chaque fois que vous en changez`n(pour les nommer : Accueil, « Lecteurs »).") -f 'Sony MPF920 (A), TEAC FD-235HF (A)')
Chk 'U1a' ($lblA -ceq 'Lecteur (A) :' -and $lblT -ceq 'Lecteur (A) :' -and $lblM -ceq 'Lecteur :' -and $cmbDrive.Width -eq 150 -and $posW.cmbDrive -ceq '541,34 w150' -and $posW.lblCom -ceq '702,37' -and $posW.txtDev -ceq '742,34 w50' -and $posW.chkTime -ceq ($pos0.chkTime -replace ',35 ', ',8 ') -and $posW.btnHelpTop -ceq '368,28 w84' -and $posW.chkExpert -ceq '368,5' -and $posW.lblDrive -ceq "$(541 - $pwA),37" -and $posW.lblGwStatus -ceq '566,10' -and $posW.btnHelpTop -ceq $posT.btnHelpTop -and $posW.btnHelpTop -ceq $posM.btnHelpTop -and $tipW -ceq $tipWant) "disposition elargie (maquette approuvee) : liste de 150 px en 541, « COM : » 702, champ 742, « Chrono » remonte en 722,8, etat de gw inchange ; libelle « Lecteur (A) : » pour un lecteur enregistre, « Lecteur : » pour A non enregistre ; « Aide » a la meme place quel que soit le lecteur ; infobulle de la 12.10 suivie des lecteurs : $(Get-LbPosText $posW)"
# Disposition mesuree en francais et en anglais (instructions reelles de 510 dans une portee d essai), nom le plus large admis
function Get-LbSubRight {
    $bmp = New-Object System.Drawing.Bitmap(10, 10); $g = [System.Drawing.Graphics]::FromImage($bmp)
    try { $f9 = New-Object System.Drawing.Font('Segoe UI', 9); return (70 + [int][math]::Ceiling($g.MeasureString((T 'Préservation, écriture et contrôle de disquettes'), $f9).Width)) } finally { $g.Dispose(); $bmp.Dispose() }
}
function Get-LbOverlaps($ctl, $nm) {
    # Paires de controles du bandeau qui se recouvrent, avec la taille du recouvrement
    $o = [ordered]@{}
    for ($i = 0; $i -lt $ctl.Count; $i++) {
        for ($j = $i + 1; $j -lt $ctl.Count; $j++) {
            $a = $ctl[$i].Bounds; $b = $ctl[$j].Bounds
            if ($a.IntersectsWith($b)) { $ix = [System.Drawing.Rectangle]::Intersect($a, $b); $o["$($nm[$i])/$($nm[$j])"] = "$($ix.Width)x$($ix.Height)" }
        }
    }
    return $o
}
function Test-LbBanner([string]$lang, [int]$width = 800) {
    # Bandeau de 510 refait dans la langue $lang, fenetre de $width px (portee d essai : les controles et la liaison du
    # script ne changent pas), deux lecteurs enregistres sur A et 0 (dont le nom le plus large admis) ; defauts de la
    # disposition elargie. 12.11 (relecture du lot) : seul un recouvrement deja present, a l identique, dans le bandeau de
    # la 12.10 a la meme largeur est admis (avant : tout recouvrement de 8 px au plus qui touchait un libelle)
    $script:Lang = $lang
    $res = @{ Bad = @(); Back = ''; Gap = 0 }
    $saveReg = $script:DriveReg; $saveLast = $script:DriveLast; $saveSet = Get-Setting 'drive'; $saveBan = $script:DriveBanner
    try {
        & {
            function Register-SettingCtl([string]$k, $c) { }
            . $genBan
            $fx = New-Object System.Windows.Forms.Form; $fx.ClientSize = New-Object System.Drawing.Size($width, 682); $fx.Font = $form.Font
            $fx.Controls.Add($pnlTop); Fit-ControlText $fx
            $p1210 = Get-LbBannerPos
            $ctl = @($lblGwStatus, $chkExpert, $btnHelpTop, $lblDrive, $cmbDrive, $lblCom, $txtDev, $chkTime)
            $nm = @('lblGwStatus', 'chkExpert', 'btnHelpTop', 'lblDrive', 'cmbDrive', 'lblCom', 'txtDev', 'chkTime')
            $ov0 = Get-LbOverlaps $ctl $nm
            $script:DriveReg = [ordered]@{}
            $script:DriveReg['Sony MPF920'] = @{ Name = 'Sony MPF920'; Conn = 'A'; Id = 'L20261120180211-01'; Created = '2026-11-20 18:02:11'; From = ''; At = '' }
            $script:DriveReg[$wide] = @{ Name = $wide; Conn = '0'; Id = 'L20261120180211-02'; Created = '2026-11-20 18:02:11'; From = ''; At = '' }
            $script:DriveLast = @{}
            Update-DriveList $wide
            $sub = Get-LbSubRight
            $left = 9999; foreach ($c in $ctl) { if ($c.Left -lt $left) { $left = $c.Left } }
            $res.Gap = $left - $sub
            if ($res.Gap -lt 12) { $res.Bad += "controle a $left px, fin du sous-titre a $sub px" }
            for ($i = 0; $i -lt $ctl.Count; $i++) { if ($ctl[$i].Right -gt $pnlTop.Width - 2) { $res.Bad += "$($nm[$i]) depasse a droite" } }
            $ov = Get-LbOverlaps $ctl $nm
            foreach ($k in @($ov.Keys)) {
                if ($ov0.Contains($k) -and [string]$ov0[$k] -ceq [string]$ov[$k]) { continue }
                $res.Bad += "chevauchement $k ($($ov[$k]))"
            }
            if ((W $wide) + 24 -gt $cmbDrive.Width) { $res.Bad += "nom le plus large ($(W $wide) px) coupe dans la liste de $($cmbDrive.Width) px" }
            if ($lblDrive.Text -cne ((T 'Lecteur ({0}) :') -f '0')) { $res.Bad += "libelle : $($lblDrive.Text)" }
            foreach ($c in @($chkExpert, $lblDrive, $lblCom)) { if ($c.PreferredSize.Width -gt $c.Width) { $res.Bad += "texte coupe : $($c.Text)" } }
            $script:DriveReg = [ordered]@{}; $script:DriveLast = @{}
            Update-DriveList
            $res.Back = ((Get-LbPosText (Get-LbBannerPos)) -ceq (Get-LbPosText $p1210)) -and ($lblDrive.Text -ceq (T 'Lecteur :')) -and ($cmbDrive.Items.Count -eq 6)
            $fx.Dispose()
        } | Out-Null
    } finally { $script:Lang = 'fr'; $script:DriveReg = $saveReg; $script:DriveLast = $saveLast; $script:DriveBanner = $saveBan; Set-Setting 'drive' $saveSet }
    return $res
}
Reset-LbWorld 'u1b'
$ub = @(); $ubGap = @()
foreach ($wx in 800, 816, 1024) {
    foreach ($lg in 'fr', 'en') {
        $ubr = Test-LbBanner $lg $wx
        $ubGap += "$lg $wx : $($ubr.Gap)"
        if ($ubr.Bad.Count -or -not $ubr.Back) { $ub += "$lg $wx px : $(@($ubr.Bad) -join ' ; ')$(if (-not $ubr.Back) { ' ; retour a la 12.10 en defaut' })" }
    }
}
Chk 'U1b' ($ub.Count -eq 0) "disposition elargie mesuree dans des fenetres de 800, 816 et 1 024 px, en francais et en anglais, nom le plus large admis « $wide » ($(W $wide) px) sur 0 : aucun chevauchement qui ne soit deja, a l identique, dans le bandeau de la 12.10 a la meme largeur, rien sur le sous-titre du bandeau (marges : $($ubGap -join ', ') px), nom entier dans la liste, aucun libelle coupe ; registre vide de nouveau : positions et libelle de la 12.10 ; defauts : $(if ($ub.Count) { $ub -join ' | ' } else { 'aucun' })"
# Retour a la 12.10 dans le bandeau du script : registre vide de nouveau, positions et infobulle de depart
Reset-LbWorld 'u2'
$pos2 = Get-LbBannerPos
Chk 'U1c' ((Get-LbPosText $pos2) -ceq (Get-LbPosText $pos0) -and [string]$tip.GetToolTip($cmbDrive) -ceq $tipBan -and $lblDrive.Text -ceq 'Lecteur :' -and (Get-LbItems) -ceq 'A,B,0,1,2,3') "dernier lecteur retire : bandeau, libelle et liste de la 12.10, au pixel pres, infobulle de la 12.11 (sans detection au demarrage)"
# U2 : textes courts de la ligne d etat (lblWCal, 439 px) et du libelle de la restauration (290 px), deux noms les plus
# larges admis, francais et anglais ; texte d etat de la fenetre « Lecteurs enregistres »
$wide2 = $wide
$u2 = @()
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg
    $t72 = (T '{0} → {1} : déplacez la disquette') -f $wide, $wide2
    $t73 = (T '{0} : contrôle de surface, décision demandée') -f $wide
    $t74 = (T '{0}  (lecteur choisi)') -f ($wide + ' (A)')
    if ((W $t72) -gt 439) { $u2 += "$lg T72 $(W $t72) px" }
    if ((W $t73) -gt 439) { $u2 += "$lg T73 $(W $t73) px" }
    if ((W $t74) -gt 290) { $u2 += "$lg T74 $(W $t74) px" }
}
$script:Lang = 'fr'
# Liste « Lecteur cible » de l onglet Ecriture (520) : 150 px, le nom le plus large admis y tient (126 px + 24)
$s520w = [System.IO.File]::ReadAllText((Get-LbModule $mods '520'), [System.Text.Encoding]::UTF8)
if (-not $s520w.Contains("`$cmbWTarget.Width = 150") -or (W $wide) + 24 -gt 150) { $u2 += "liste Lecteur cible : $(W $wide) px + 24 pour 150" }
Chk 'U2a' ($u2.Count -eq 0) "ligne d etat de l echange et du controle de surface (T72, T73) : 439 px au plus, libelle de la restauration (T74) : 290 px au plus, avec les noms les plus larges admis, en francais et en anglais ; nom le plus large ($(W $wide) px) entier dans la liste « Lecteur cible » de 150 px ; depassements : $(if ($u2.Count) { $u2 -join ' ; ' } else { 'aucun' })"
function Test-LbDialog([string]$lang) {
    # 12.11 rc4 (R1) : fenetre « Lecteurs » (vraie New-DrivesDialog) et fenetres des gestes (vraie New-DriveEditDialog,
    # quatre modes) construites sans etre affichees dans la langue $lang, avec le nom le plus large admis : aucun texte
    # coupe (etat, zones Info et Help, question, refus), aucun bouton etroit, colonnes sans barre horizontale, rien hors
    # de la fenetre
    $script:Lang = $lang
    $o = @{ Bad = @() }
    try {
        $s = New-DrivesDialog
        $f = $s.State.Font
        foreach ($t in @(Get-DrivesStateSamples $f)) { $s.State.Text = [string]$t; $h = $s.State.GetPreferredSize((New-Object System.Drawing.Size($s.State.Width, 0))).Height; if ($h -gt $s.State.Height) { $o.Bad += "etat coupe ($h > $($s.State.Height)) : $(([string]$t).Substring(0, 30))" } }
        $smp = Get-DrivesDetailSamples
        foreach ($t in @($smp.Info)) { $s.Info.Text = [string]$t; $h = $s.Info.GetPreferredSize((New-Object System.Drawing.Size($s.Info.Width, 0))).Height; if ($h -gt $s.Info.Height) { $o.Bad += "Info coupee ($h > $($s.Info.Height))" } }
        # Rendu de la rc8 : deux exemples de trois lignes (lecteur nomme, lecteur sans nom), et non un texte qui les met bout a
        # bout : zone Info haute du plus haut des deux
        $hMax = 0; foreach ($t in @($smp.Info)) { $hMax = [math]::Max($hMax, (Get-DrvTextHeight @([string]$t) $s.Info.Font $s.Info.Width)) }
        if (@($smp.Info).Count -ne 2 -or @($smp.Info | Where-Object { ([string]$_).Split("`n").Count -ne 3 }).Count -gt 0 -or $s.Info.Height -ne $hMax) { $o.Bad += "exemples de la zone Info : $(@($smp.Info).Count) (2 de 3 lignes attendus), hauteur $($s.Info.Height) pour $hMax" }
        foreach ($t in @($smp.Help)) { $s.Help.Text = [string]$t; $h = $s.Help.GetPreferredSize((New-Object System.Drawing.Size($s.Help.Width, 0))).Height; if ($h -gt $s.Help.Height) { $o.Bad += "Help coupee ($h > $($s.Help.Height))" } }
        foreach ($k in @('rec', 'conn')) {
            $i = -1; for ($j = 0; $j -lt @($s.Rows).Count; $j++) { if ($i -lt 0 -and $s.Rows[$j].Kind -eq $k) { $i = $j } }
            Update-DrivesDialog $s ([string]$s.Rows[$i].Drive)
            $bs = @($s.A, $s.B, $s.View, $s.Add, $s.Close); if ($k -eq 'rec') { $bs += $s.C }
            foreach ($bx in $bs) { $pw = $bx.GetPreferredSize([System.Drawing.Size]::Empty).Width; if ($pw -gt $bx.Width) { $o.Bad += "bouton $($bx.Name) etroit ($pw > $($bx.Width))" } }
            $lastB = if ($k -eq 'rec') { $s.C } else { $s.B }
            if ($lastB.Right -gt 944) { $o.Bad += "gestes hors du volet ($k : $($lastB.Right))" }
        }
        foreach ($lvx in @($s.Lv, $s.Curves)) {
            $tot = 0
            foreach ($cl in $lvx.Columns) { $tot += $cl.Width; if ((W ([string]$cl.Text)) + 6 -gt $cl.Width) { $o.Bad += "en-tete $($cl.Text) coupe" } }
            if ($tot -gt $lvx.Width - 4 - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth) { $o.Bad += "colonnes de $($lvx.Name) : $tot px" }
        }
        if ($s.Lv.Columns[0].Width -lt (W $wide) + 6) { $o.Bad += 'nom le plus large coupe dans la colonne Lecteur' }
        if ($s.Lv.Columns[1].Width -lt (W ((T '{0} courbe(s), dont {1} croisée(s)') -f '99', '99')) + 6) { $o.Bad += 'colonne Calibrations coupee' }
        $cw = @((Get-CalibFamilyName 'hd'), ((T 'tête {0}') -f '1'), (T 'test standard'), '30/10/2026 09:00', 'v12.10', '470 ns')
        for ($k = 0; $k -lt 6; $k++) { if ((W ([string]$cw[$k])) + 8 -gt $s.Curves.Columns[$k].Width) { $o.Bad += "colonne $($s.Curves.Columns[$k].Text) etroite pour $($cw[$k]) ($(W ([string]$cw[$k])) + 10 pour $($s.Curves.Columns[$k].Width) ; colonnes $(@($s.Curves.Columns | ForEach-Object { $_.Width }) -join '/'))" } }
        if ((W (T 'non convergée')) + 8 -gt $s.Curves.Columns[2].Width) { $o.Bad += 'colonne Test etroite pour non convergee' }
        foreach ($c in @($s.Dlg.Controls)) { if ($c.Right -gt $s.Dlg.ClientSize.Width - 16) { $o.Bad += "$($c.Name) depasse a droite" } }
        $o.Name = $s.Dlg.Name; $o.Visible = $s.Dlg.Visible; $o.Accept = $s.Dlg.AcceptButton; $o.Cancel = [object]::ReferenceEquals($s.Dlg.CancelButton, $s.Close)
        $o.Groups = $s.Lv.Groups.Count
        $rowR = @($s.Rows | Where-Object { $_.Kind -eq 'rec' })[0]; $rowC = @($s.Rows | Where-Object { $_.Kind -eq 'conn' })[0]
        Clear-DlgGdi $s.Dlg $s.Gdi
        $script:DrvDlg = $null
        foreach ($m in @('add', 'name', 'rename', 'move')) {
            $row = if ($m -eq 'add') { $null } elseif ($m -eq 'name') { $rowC } else { $rowR }
            $e = New-DriveEditDialog $m $row
            $script:DeDlg = $e
            $ctls = @($e.Dlg.Controls) + @(foreach ($pc in @($e.Dlg.Controls | Where-Object { $_ -is [System.Windows.Forms.Panel] })) { @($pc.Controls) })
            foreach ($c in @($e.Dlg.Controls)) { if ($c.Right -gt $e.Dlg.ClientSize.Width - 16) { $o.Bad += "$m : $($c.Name) depasse a droite ($($c.Right))" } }
            if ($e.AskText) { $e.AskText.Text = (T 'La connexion {0} a déjà des calibrations sans nom de lecteur : {1}. Ont-elles été faites avec ce lecteur ?') -f 'A', ((T '{0} courbe(s) dont {1} croisée(s), dernière : {2}') -f '99', '99', '30/10/2026 09:00') }
            foreach ($c in $ctls) {
                if ($c -is [System.Windows.Forms.Label] -and -not $c.AutoSize -and $c.Text) { $h = $c.GetPreferredSize((New-Object System.Drawing.Size($c.Width, 0))).Height; if ($h -gt $c.Height) { $o.Bad += "$m : $($c.Name) coupe ($h > $($c.Height))" } }
                if (($c -is [System.Windows.Forms.RadioButton] -or $c -is [System.Windows.Forms.CheckBox]) -and $c.Text) {
                    $tw = [System.Windows.Forms.TextRenderer]::MeasureText([string]$c.Text, $c.Font, (New-Object System.Drawing.Size(($c.Width - 22), 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
                    if ($tw.Height -gt $c.Height) { $o.Bad += "$m : $($c.Name) coupe ($($tw.Height) > $($c.Height))" }
                }
                if ($c -is [System.Windows.Forms.Button]) { $pw = $c.GetPreferredSize([System.Drawing.Size]::Empty).Width; if ($pw -gt $c.Width) { $o.Bad += "$m : bouton $($c.Name) etroit" } }
            }
            foreach ($t in @(Get-DrivesStateSamples $e.Err.Font)) { $e.Err.Text = [string]$t; $h = $e.Err.GetPreferredSize((New-Object System.Drawing.Size($e.Err.Width, 0))).Height; if ($h -gt $e.Err.Height) { $o.Bad += "$m : refus coupe" } }
            $script:DeDlg = $null
            Clear-DlgGdi $e.Dlg $e.Gdi
        }
    } finally { $script:Lang = 'fr' }
    return $o
}
Reset-LbWorld 'u2b'
[void](Add-LbDrive $wide 'A')
$dFr = Test-LbDialog 'fr'; $dEn = Test-LbDialog 'en'
Chk 'U2b' ($dFr.Bad.Count -eq 0 -and $dEn.Bad.Count -eq 0 -and $dFr.Name -ceq 'frmDrives' -and -not $dFr.Visible -and $null -eq $dFr.Accept -and $dFr.Cancel -and $dFr.Groups -eq 6) "fenetre frmDrives (rc4 R1) et fenetres frmDriveEdit des quatre gestes construites sans etre affichees, en francais et en anglais, nom le plus large admis : six groupes de connexions, aucun texte coupe (etat, Info, Help, question, refus, choix), aucun bouton etroit, colonnes sans barre horizontale, rien hors de la fenetre, aucun AcceptButton, « Fermer » en CancelButton ; defauts : $(@($dFr.Bad + $dEn.Bad) -join ' ; ')"
# U2c (rc4 R1, maquette 01a) : bouton « Lecteurs... » du bandeau, sur la premiere rangee, sans chevauchement
Reset-LbWorld 'u2c'
Set-DriveBannerLayout
$u2c = @()
if (-not $btnDrivesTop) { $u2c += 'bouton absent' } else {
    if ($btnDrivesTop.Right -ne $chkTime.Right -or $btnDrivesTop.Top -ne 5) { $u2c += "sans lecteur nomme : $($btnDrivesTop.Location) (Chrono a droite $($chkTime.Right))" }
    [void](Add-LbDrive $wide 'A'); Select-LbDrive $wide; Set-DriveBannerLayout
    if ($btnDrivesTop.Left -ne $chkExpert.Left + $chkExpert.PreferredSize.Width + 5) { $u2c += "lecteur nomme : $($btnDrivesTop.Left)" }
    $rb = New-Object System.Drawing.Rectangle($btnDrivesTop.Left, $btnDrivesTop.Top, $btnDrivesTop.Width, $btnDrivesTop.Height)
    foreach ($c in @($lblGwStatus, $chkExpert, $btnHelpTop, $lblDrive, $cmbDrive, $lblCom, $txtDev, $chkTime)) {
        $rc = New-Object System.Drawing.Rectangle($c.Left, $c.Top, $(if ($c -is [System.Windows.Forms.CheckBox] -or $c -is [System.Windows.Forms.Label]) { $c.PreferredSize.Width } else { $c.Width }), $c.Height)
        if ($rb.IntersectsWith($rc)) { $u2c += "chevauche $($c.Text)" }
    }
}
Chk 'U2c' ($u2c.Count -eq 0) "bouton « Lecteurs... » (btnDrivesTop, 510) : contre le bord droit de « Chrono » sans lecteur nomme, 5 px a droite de « Mode expert » sinon, aucun chevauchement ; defauts : $($u2c -join ' ; ')"

# ================================================================ D. liste, reglage, gestionnaire du bandeau
'--- D. liste du bandeau et reglage drive'
Reset-LbWorld 'd1'
Set-LbTwoOnA
Select-LbDrive 'Sony MPF920'; $vS = Get-LbView
Select-LbDrive 'TEAC FD-235HF'; $vT = Get-LbView
Chk 'D1' ($vS -ceq 'std=0=20:40=60' -and $vT -ceq '' -and $script:PrecompStd -ceq $script:PrecompStdDefault -and (Get-LbItems) -ceq 'A,B,0,1,2,3,Sony MPF920,TEAC FD-235HF') "deux lecteurs sur A, un seul calibre : vue du Sony « $vS », vue du TEAC vide, profil d origine ; liste : six connexions puis les noms ($(Get-LbItems))"
Reset-LbWorld 'd2'
Set-LbTwoOnA
Select-LbDrive 'Sony MPF920'
[void](Set-TargetDrive 'Sony MPF920' '0')
$script:DriveActivity = @{ '|A' = @{ Start = 1; End = 2 }; 'COM7|A' = @{ Start = 1; End = 2 }; '|0' = @{ Start = 1; End = 2 } }
$script:Log.Clear()
Select-LbDrive 'TEAC FD-235HF'
$d2Log = @(Get-LbLog 'Lecteur choisi*')
$d2Act = (@($script:DriveActivity.Keys | Sort-Object) -join ',')
$d2Tgt = "$($cmbWTarget.Text)/$((@($cmbWTarget.Items | ForEach-Object { [string]$_ })) -join ',')"
$d2Last = [string]$script:DriveLast['A']
Select-LbDrive '0'
$d2Act2 = (@($script:DriveActivity.Keys | Sort-Object) -join ',')
Chk 'D2' ($d2Log.Count -eq 1 -and $d2Log[0] -ceq 'Lecteur choisi : TEAC FD-235HF (A) (avant : Sony MPF920 (A)).' -and $d2Act -ceq '|0' -and $d2Last -ceq 'TEAC FD-235HF' -and $d2Tgt -ceq '(même lecteur)/(même lecteur),A,B,0,1,2,3,Sony MPF920' -and $lblDrive.Text -ceq 'Lecteur :' -and $d2Act2 -ceq '|0' -and [string](Get-Setting 'drive') -ceq '0') "passage de Sony a TEAC sur A : ligne « $($d2Log -join ' | ') », activite du prechauffage de A oubliee (reste : $d2Act), dernier lecteur de A : $d2Last, liste « Lecteur cible » du TEAC ($d2Tgt) ; passage a 0 : activite de 0 gardee ($d2Act2), reglage 0"
Reset-LbWorld 'd3'
Set-LbTwoOnA
$d3 = @(); foreach ($it in @($cmbDrive.Items)) { Select-LbDrive ([string]$it); $d3 += "$it=$((Get-CommonArgs) -join ' ')" }
Chk 'D3' (($d3 -join ' ; ') -ceq 'A=--drive=A ; B=--drive=B ; 0=--drive=0 ; 1=--drive=1 ; 2=--drive=2 ; 3=--drive=3 ; Sony MPF920=--drive=A ; TEAC FD-235HF=--drive=A') "chaque element de la liste : --drive= une des six connexions, jamais un nom ($($d3 -join ' ; '))"
Reset-LbWorld 'd4'
Set-LbTwoOnA
[void](Add-LbDrive 'Mitsumi D359' '0')
Select-LbDrive 'Mitsumi D359'; Select-LbDrive 'Sony MPF920'
Set-Setting 'drive' '0'; $d4a = "$($cmbDrive.Text)/$(Get-Setting 'drive')"
Set-Setting 'drive' 'A'; $d4b = "$($cmbDrive.Text)/$(Get-Setting 'drive')"
Set-Setting 'drive' 'A'; $d4c = "$($cmbDrive.Text)/$(Get-Setting 'drive')"
Select-LbDrive 'Mitsumi D359'; $d4d = "$($cmbDrive.Text)/$(Get-Setting 'drive')"
Select-LbDrive 'TEAC FD-235HF'; $d4e = "$($cmbDrive.Text)/$(Get-Setting 'drive')"
Chk 'D4' ($d4a -ceq 'Mitsumi D359/0' -and $d4b -ceq 'Sony MPF920/A' -and $d4c -ceq 'Sony MPF920/A' -and $d4d -ceq 'Mitsumi D359/0' -and $d4e -ceq 'TEAC FD-235HF/A') "reglage 0 (fenetre de nettoyage) : lecteur retenu pour 0 ($d4a) ; retour a A : dernier lecteur de A ($d4b) ; liste deja sur la connexion : inchangee ($d4c) ; choix d un lecteur enregistre : reglage = sa connexion ($d4d, $d4e)"
# D5 : registre vide, sequence du cas ST1 du banc (bandeau B, nettoyage sur 1, Set-Defaults, Load-Config)
Reset-LbWorld 'd5'
Select-LbDrive 'B'; $d5a = [string](Get-Setting 'drive')
Set-Setting 'drive' '1'; $d5b = [string]$cmbDrive.Text
[void](Save-Config); $d5j = [string]((Get-Content -LiteralPath $script:ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json).global.drive)
Reset-Settings; $d5c = "$(Get-Setting 'drive')/$($cmbDrive.Text)"
[void](Load-Config); $d5d = "$(Get-Setting 'drive')/$($cmbDrive.Text)"
$d5n = @($script:SettingCtl['drive']).Count
Chk 'D5' ($d5a -ceq 'B' -and $d5b -ceq '1' -and $d5j -ceq '1' -and $d5c -ceq 'A/A' -and $d5d -ceq '1/1' -and $d5n -eq $nCtlDrive1 -and $script:Log.Count -eq 0 -and (Get-LbItems) -ceq 'A,B,0,1,2,3') "registre vide, sequence ST1 : bandeau B -> reglage $d5a ; reglage 1 -> bandeau $d5b ; enregistre $d5j ; Reset-Settings $d5c ; Load-Config $d5d ; liaisons du reglage drive inchangees ($d5n) ; aucune ligne de journal"
# D6 : detection de la carte « Tester le Greaseweazle » dont la connexion du bandeau ne repond pas. 12.11 rc3 (R3, adapte
# a dessein) : diagnostic seulement, le lecteur du bandeau ne change plus (la rc2.2 passait au lecteur retenu de 0)
Reset-LbWorld 'd6'
Set-LbTwoOnA
[void](Add-LbDrive 'Mitsumi D359' '0')
Select-LbDrive 'Mitsumi D359'; Select-LbDrive 'Sony MPF920'
$script:Log.Clear()
function Set-SeqEnd { }
$d6due = Test-DriveCheckDue
$script:Detect = @{ Found = @('0'); Cur = 'A'; Tried = @('A', '0') }
Complete-DriveDetect
$d6 = @($script:Log)
Chk 'D6' ([string]$cmbDrive.Text -ceq 'Sony MPF920' -and [string](Get-Setting 'drive') -ceq 'A' -and $d6.Count -eq 2 -and $d6[0] -ceq 'Connexions qui répondent : 0.' -and $d6[1] -ceq 'La connexion A du lecteur choisi ne répond pas. Le lecteur choisi reste « Sony MPF920 » : branchez-le, ou choisissez le lecteur branché dans la page « Lecteurs ».' -and (Test-DriveCheckDue) -eq $d6due -and $null -eq $script:Detect) "Complete-DriveDetect reelle, A ne repond pas, 0 repond : bandeau $($cmbDrive.Text), reglage $(Get-Setting 'drive'), journal « $($d6 -join ' / ') », confirmation due inchangee ($d6due)"
# D6b (12.11 rc3, R3) : plus de detection au demarrage : ni DetectAt ni DetectNone dans les modules, Start-DriveDetect
# appele par la seule carte « Tester le Greaseweazle » (540), aucun Set-Combo ni SelectedItem dans Complete-DriveDetect
$d6src = @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -notmatch '^0' } | ForEach-Object { $tx = [System.IO.File]::ReadAllText($_.FullName, [System.Text.Encoding]::UTF8); foreach ($mm in [regex]::Matches($tx, '\$script:Detect(At|None)\b|Start-DriveDetect\b[^\r\n]*')) { "$($_.Name.Substring(0, 3)) $($mm.Value)" } })
$d6call = @($d6src | Where-Object { $_ -match '^\d{3} Start-DriveDetect' -and $_ -notmatch '^110 Start-DriveDetect \{' })
$d6f = @(Get-ChildItem -LiteralPath $mods -Filter '110-*.ps1' -File)[0].FullName
$d6det = [regex]::Match([System.IO.File]::ReadAllText($d6f, [System.Text.Encoding]::UTF8), '(?s)function Complete-DriveDetect \{.*?\r?\n\}').Value
Chk 'D6b' (@($d6src | Where-Object { $_ -match 'Detect(At|None)' }).Count -eq 0 -and $d6call.Count -eq 1 -and $d6call[0] -ceq '540 Start-DriveDetect })' -and $d6det.Length -gt 100 -and $d6det -notmatch 'Set-Combo|cmbDrive\.(SelectedItem|SelectedIndex|Text)\s*=') "references : $(@($d6src | Where-Object { $_ -match 'Detect(At|None)' }).Count) a DetectAt ou DetectNone ; appels de Start-DriveDetect : $($d6call -join ' ; ')"
# D7 : lecteur du bandeau deplace de A vers 0, enregistre, puis instructions reelles de Load-Config
Reset-LbWorld 'd7'
Set-LbTwoOnA
Select-LbDrive 'Sony MPF920'; $script:DriveChecked = 'Sony MPF920'
$script:DriveActivity = @{ '|A' = @{ Start = 1; End = 2 }; '|0' = @{ Start = 1; End = 2 } }
$script:Log.Clear()
$p7 =Get-DriveEditPlan (Get-LbRow 'Sony MPF920') 'Sony MPF920' '0'
$r7 = Invoke-DriveEditPlan $p7
$d7a = @{ Kind = $p7.Kind; Ok = $r7.Ok; Banner = [string]$cmbDrive.Text; Set = [string](Get-Setting 'drive'); Args = ((Get-CommonArgs) -join ' '); Last = (@($script:DriveLast.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ','); Due = (Test-DriveCheckDue); Checked = [string]$script:DriveChecked; Act = (@($script:DriveActivity.Keys | Sort-Object) -join ','); Lbl = [string]$lblDrive.Text; Log54 = @(Get-LbLog 'Lecteur choisi*').Count }
$cfg7 = Get-Content -LiteralPath $script:ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json
# Demarrage suivant : memoire neuve, liste de six elements sur A (Set-Defaults), puis la vraie Load-Config
$script:DriveCurves = @{}; $script:DriveReg = [ordered]@{}; $script:DriveLast = @{}; $script:TargetDrives = @{}; $script:DriveChecked = ''
Update-DriveList; Select-LbDrive 'A'; Reset-Settings; $script:DriveCur = 'A'; $script:Log.Clear()
[void](Load-Config)
$d7b = @{ Banner = [string]$cmbDrive.Text; Set = [string](Get-Setting 'drive'); View = (Get-LbView); ForA = (Get-DriveForConn 'A'); Log54 = @(Get-LbLog 'Lecteur choisi*').Count; Items = (Get-LbItems); Lbl = [string]$lblDrive.Text }
Chk 'D7a' ($d7a.Kind -ceq 'move' -and $d7a.Ok -and $d7a.Banner -ceq 'Sony MPF920' -and $d7a.Set -ceq '0' -and $d7a.Args -ceq '--drive=0' -and $d7a.Last -ceq '0=Sony MPF920' -and $d7a.Due -and $d7a.Checked -ceq '' -and $d7a.Act -ceq '|A' -and $d7a.Lbl -ceq 'Lecteur (0) :' -and $d7a.Log54 -eq 0 -and [string]$cfg7.global.drive -ceq '0') "lecteur du bandeau deplace sur 0 par Invoke-DriveEditPlan ($($d7a.Kind), $($d7a.Ok), bandeau $($d7a.Banner), confirme « $($d7a.Checked) », due $($d7a.Due)) : reglage $($d7a.Set) (global.drive enregistre : $($cfg7.global.drive)), $($d7a.Args), dernier lecteur $($d7a.Last), confirmation de nouveau due, activite de 0 oubliee (reste : $($d7a.Act)), libelle « $($d7a.Lbl) », aucune ligne « Lecteur choisi »"
# 12.11 rc2.2 (adapte a dessein) : A, sans dernier lecteur, porte encore TEAC FD-235HF : il est le lecteur retenu pour A
Chk 'D7b' ($d7b.Banner -ceq 'Sony MPF920' -and $d7b.Set -ceq '0' -and $d7b.View -ceq 'std=0=20:40=60' -and $d7b.ForA -ceq 'TEAC FD-235HF' -and $d7b.Log54 -eq 0 -and $d7b.Items -ceq 'A,B,0,1,2,3,Sony MPF920,TEAC FD-235HF' -and $d7b.Lbl -ceq 'Lecteur (0) :') "apres rechargement par la vraie Load-Config : bandeau sur $($d7b.Banner) (reglage $($d7b.Set)), vue = ses courbes ($($d7b.View)), Get-DriveForConn 'A' rend $($d7b.ForA), aucune ligne « Lecteur choisi »"
# D7c (relecture du lot) : la ligne « 0 (non enregistre) » recoit le nom du lecteur du bandeau (fiche sans donnee) et la
# connexion 0 : ce lecteur passe sur 0, reste au bandeau et devient le dernier lecteur de 0 (repris au demarrage suivant)
Reset-LbWorld 'd7c'
Set-DriveCurve '0' 'std' (New-Cv '0' 'std' $null '02/11/2026 10:00' '0=23:40=63'); Sync-PrecompCurves
[void](Add-LbDrive 'Sony MPF920' 'A'); Select-LbDrive 'Sony MPF920'
$script:Log.Clear(); $script:AskAnswer = 'go'
$p7c = Get-DriveEditPlan (Get-LbRow '0') 'Sony MPF920' '0'
$r7c = Invoke-DriveEditPlan $p7c
$d7c = "$($p7c.Kind)/$($r7c.Ok) : bandeau $($cmbDrive.Text), connexion $(Get-DriveConn 'Sony MPF920'), reglage $(Get-Setting 'drive'), Get-DriveForConn 0 = $(Get-DriveForConn '0'), vue $(Get-LbView), lignes « Lecteur choisi » $(@(Get-LbLog 'Lecteur choisi*').Count)"
Chk 'D7c' ($d7c -ceq 'adopt/True : bandeau Sony MPF920, connexion 0, reglage 0, Get-DriveForConn 0 = Sony MPF920, vue std=0=23:40=63, lignes « Lecteur choisi » 0') "nommer « 0 (non enregistre) » du nom du lecteur du bandeau, sans donnee, avec la connexion 0 : lecteur du bandeau sur 0, dernier lecteur de 0, ses courbes ($d7c)"
# D8 : global.drive A et last.A ecrit avec une autre casse que la fiche
Reset-LbWorld 'd8'
Set-DriveCurve 'Sony MPF920' 'std' (New-Cv 'Sony MPF920' 'std' $null '30/10/2026 09:00' '0=31:40=71')
$j8 = [ordered]@{
    global = [ordered]@{ drive = 'A' }
    write = [ordered]@{ eraseMode = 'hfreq'; contentCalc = '12.9'; calibCalc = [string]$script:CalibCalc; driveCurves = (Export-DriveCurves $null) }
    drives = [ordered]@{ list = @([ordered]@{ id = 'L20261120180211-01'; name = 'Sony MPF920'; conn = 'A'; created = '2026-11-20 18:02:11'; from = ''; at = '' }); last = [ordered]@{ A = 'sony mpf920' } }
}
[System.IO.File]::WriteAllText($script:ConfigFile, ($j8 | ConvertTo-Json -Depth 8), $utf8)
$script:DriveCurves = @{}; Sync-PrecompCurves; $script:Log.Clear()
[void](Load-Config)
Chk 'D8' ([string]$cmbDrive.Text -ceq 'Sony MPF920' -and [string]$script:DriveLast['A'] -ceq 'Sony MPF920' -and (Get-LbView) -ceq 'std=0=31:40=71' -and @(Get-LbLog 'Lecteur choisi*').Count -eq 0 -and $script:DriveCur -ceq 'Sony MPF920' -and $lblDrive.Text -ceq 'Lecteur (A) :') "global.drive A et last.A « sony mpf920 » : bandeau sur « $($cmbDrive.Text) » (casse de la fiche), vue $(Get-LbView), aucune ligne « Lecteur choisi »"
# D8b (relecture du lot) : la vraie Load-Config retient le dernier lecteur de la connexion relue avant de mettre de cote
# ses courbes d un autre calcul : le profil de famille de la configuration est mis de cote avec la courbe du lecteur
Reset-LbWorld 'd8b'
$cv8 = New-Cv 'Sony MPF920' 'std' $null '30/10/2026 09:00' '0=31:40=71'; $cv8.Calc = '12.9'; $cv8.Version = '12.9'
Set-DriveCurve 'Sony MPF920' 'std' $cv8
$j8b = [ordered]@{
    global = [ordered]@{ drive = 'A' }
    write = [ordered]@{ eraseMode = 'hfreq'; contentCalc = '12.9'; calibCalc = [string]$script:CalibCalc; precompStd = '0=33:40=77:65=99'; driveCurves = (Export-DriveCurves $null) }
    drives = [ordered]@{ list = @([ordered]@{ id = 'L20261120180211-01'; name = 'Sony MPF920'; conn = 'A'; created = '2026-11-20 18:02:11'; from = ''; at = '' }); last = [ordered]@{ A = 'Sony MPF920' } }
}
[System.IO.File]::WriteAllText($script:ConfigFile, ($j8b | ConvertTo-Json -Depth 8), $utf8)
$script:DriveCurves = @{}; Sync-PrecompCurves; $script:Log.Clear()
[void](Load-Config)
$d8b = "bandeau $($cmbDrive.Text), mises de cote : $(if ($script:OldCalib) { (@($script:OldCalib.Curves.Keys) -join ',') + ' ; profil ' + [string]$script:OldCalib.Std } else { 'aucune' })"
Chk 'D8b' ($d8b -ceq 'bandeau Sony MPF920, mises de cote : Sony MPF920|std ; profil 0=33:40=77:65=99') "configuration avec last.A = Sony MPF920 et sa courbe d un autre calcul : lecteur retenu avant la mise de cote, profil de famille de la configuration mis de cote avec sa courbe ($d8b)"
# V (12.11 rc2.1) : configuration de la forme relevee sur une rc2 (noms de lecteurs factices) : un lecteur enregistre sur
# A (courbes par tete), un sur 0 (courbe commune), courbes croisees du premier vers le second, son lecteur cible, dernier
# lecteur par connexion vide, vue enregistree vide. Sonde : Update-SlowUi (case de la mesure et ligne « Ce qui va se
# passer », 140) releve le lecteur du bandeau et la vue au moment ou le gestionnaire reel du bandeau (520) l appelle
$nV = 'Vega FD-2'; $nO = 'Orion FD-1'
function Reset-LbMemory {
    # Demarrage suivant : memoire neuve, liste de six elements sur A (Set-Defaults), vue vide
    $script:DriveCurves = @{}; $script:DriveReg = [ordered]@{}; $script:DriveLast = @{}; $script:TargetDrives = @{}; $script:DriveChecked = ''
    Update-DriveList; Select-LbDrive 'A'; Reset-Settings; $script:DriveCur = 'A'
    foreach ($k in $script:CurveKeys) { $script:PrecompCurves[$k] = $null }
    $script:Log.Clear(); $script:LbSlow.Clear()
}
$script:LbSlow = New-Object System.Collections.Generic.List[string]
function Update-SlowUi { $script:LbSlow.Add("$($cmbDrive.Text) : $(Get-LbView)") }
Reset-LbWorld 'v1'
Set-DriveCurve $nV 'std_h0' (New-Cv $nV 'std' 0 '10/11/2026 09:00' '0=30:40=70')
Set-DriveCurve $nV 'std_h1' (New-Cv $nV 'std' 1 '10/11/2026 09:00' '0=32:40=72')
Set-DriveCurve "$nV>$nO" 'std_h0' (New-Cv $nV 'std' 0 '11/11/2026 09:00' '0=40:40=80' $nO)
Set-DriveCurve "$nV>$nO" 'std_h1' (New-Cv $nV 'std' 1 '11/11/2026 09:00' '0=42:40=82' $nO)
Set-DriveCurve $nO 'std' (New-Cv $nO 'std' $null '09/11/2026 09:00' '0=20:40=60')
$jv = [ordered]@{
    global = [ordered]@{ drive = 'A' }
    write = [ordered]@{ eraseMode = 'hfreq'; contentCalc = '12.9'; calibCalc = [string]$script:CalibCalc; precompCurves = (Export-CurveView $null); driveCurves = (Export-DriveCurves $null); targetDrive = [ordered]@{ $nV = $nO } }
    drives = [ordered]@{ list = @([ordered]@{ id = 'L20261110090000-01'; name = $nO; conn = '0'; created = '2026-11-10 09:00:00'; from = ''; at = '' },
                                  [ordered]@{ id = 'L20261110090000-02'; name = $nV; conn = 'A'; created = '2026-11-10 09:00:00'; from = ''; at = '' }); last = [ordered]@{} }
}
[System.IO.File]::WriteAllText($script:ConfigFile, ($jv | ConvertTo-Json -Depth 8), $utf8)
Reset-LbMemory
[void](Load-Config)
$vView = 'std_h0=0=30:40=70,std_h1=0=32:40=72'
function Get-LbLast { return (@($script:DriveLast.GetEnumerator() | Sort-Object Key | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ',') }
# 12.11 rc2.2 (adapte a dessein) : la rc2.1 laissait A sur son lecteur non enregistre (bandeau « A », vue vide : profil
# d origine, lecteur cible sans courbe croisee « A -> Orion FD-1 ») ; chaque connexion sans dernier lecteur demarre sur le
# premier lecteur enregistre sur elle
$v1 = "bandeau $($cmbDrive.Text), libelle $($lblDrive.Text), liste $(Get-LbItems), vue [$(Get-LbView)], derniere sonde [$(@($script:LbSlow)[-1])], dernier lecteur [$(Get-LbLast)], cible de $nV : $(Get-TargetDrive $nV), lignes « Lecteur choisi » $(@(Get-LbLog 'Lecteur choisi*').Count)"
Chk 'V1' ($v1 -ceq "bandeau $nV, libelle Lecteur (A) :, liste A,B,0,1,2,3,$nO,$nV, vue [$vView], derniere sonde [$nV : $vView], dernier lecteur [0=$nO,A=$nV], cible de ${nV} : $nO, lignes « Lecteur choisi » 0") "configuration de la forme relevee sur la rc2 (dernier lecteur par connexion vide) : le bandeau demarre sur le seul lecteur enregistre de A, vue, case de la mesure et ligne de ce lecteur ; dernier lecteur pose pour A et 0 ($v1)"
$script:LbSlow.Clear()
Select-LbDrive $nO
Select-LbDrive $nV
$v2 = "sonde [$($script:LbSlow -join ' | ')], vue [$(Get-LbView)], dernier lecteur [$(Get-LbLast)]"
Chk 'V2' ($v2 -ceq "sonde [$nO : std=0=20:40=60 | $nV : $vView], vue [$vView], dernier lecteur [0=$nO,A=$nV]") "choix de $nO puis de $nV dans le bandeau (par le code) : la case de la mesure et la ligne sont calculees apres la vue de chaque lecteur, une fois par choix ($v2)"
[void](Save-Config)
$cv3 = Get-Content -LiteralPath $script:ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json
$v3a = "last.A $($cv3.drives.last.A), vue enregistree [$(@($cv3.write.precompCurves.PSObject.Properties | Where-Object { $_.Value } | ForEach-Object { $_.Name }) -join ',')], global.drive $($cv3.global.drive)"
Reset-LbMemory
[void](Load-Config)
$v3b = "bandeau $($cmbDrive.Text), vue [$(Get-LbView)], derniere sonde [$(@($script:LbSlow)[-1])], lignes « Lecteur choisi » $(@(Get-LbLog 'Lecteur choisi*').Count)"
Chk 'V3' ($v3a -ceq "last.A $nV, vue enregistree [std_h0,std_h1], global.drive A" -and $v3b -ceq "bandeau $nV, vue [$vView], derniere sonde [$nV : $vView], lignes « Lecteur choisi » 0") "enregistre puis relu par la vraie Load-Config : $v3a ; $v3b"
# V4 : configuration 12.10 (aucun bloc drives) : chargement, choix d un autre lecteur, enregistrement comme avant
Reset-LbWorld 'v4'
Set-DriveCurve 'A' 'std' (New-Cv 'A' 'std' $null '30/10/2026 09:00' '0=20:40=60')
Set-DriveCurve '0' 'std' (New-Cv '0' 'std' $null '02/11/2026 10:00' '0=23:40=63')
$j4 = [ordered]@{ global = [ordered]@{ drive = 'A' }; write = [ordered]@{ eraseMode = 'hfreq'; contentCalc = '12.9'; calibCalc = [string]$script:CalibCalc; precompCurves = (Export-CurveView $null); driveCurves = (Export-DriveCurves $null) } }
[System.IO.File]::WriteAllText($script:ConfigFile, ($j4 | ConvertTo-Json -Depth 8), $utf8)
Reset-LbMemory
[void](Load-Config)
$v4a = "bandeau $($cmbDrive.Text), liste $(Get-LbItems), vue [$(Get-LbView)], registre $($script:DriveReg.Count)"
$script:LbSlow.Clear(); Select-LbDrive '0'
$v4b = "sonde [$($script:LbSlow -join ' | ')], vue [$(Get-LbView)], dernier lecteur [$(@($script:DriveLast.Keys) -join ',')]"
[void](Save-Config)
$cv4 = Get-Content -LiteralPath $script:ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json
$v4c = "global.drive $($cv4.global.drive), bloc drives $(@($cv4.PSObject.Properties | Where-Object { $_.Name -eq 'drives' }).Count), journal $($script:Log.Count)"
Chk 'V4' ($v4a -ceq 'bandeau A, liste A,B,0,1,2,3, vue [std=0=20:40=60], registre 0' -and $v4b -ceq 'sonde [0 : std=0=23:40=63], vue [std=0=23:40=63], dernier lecteur []' -and $v4c -ceq 'global.drive 0, bloc drives 0, journal 0') "configuration 12.10 sans registre : $v4a ; $v4b ; $v4c"
function Update-SlowUi { }
# D9 : en-tete du journal exporte (lot L6), deux lecteurs sur A
Reset-LbWorld 'd9'
$h0 = Get-LogExportHeader
Set-LbTwoOnA
Select-LbDrive 'Sony MPF920'; $hS = Get-LogExportHeader
Select-LbDrive 'TEAC FD-235HF'; [void](Set-TargetDrive 'TEAC FD-235HF' 'Sony MPF920'); $hT = Get-LogExportHeader
Chk 'D9' ([string]$h0[1] -ceq 'Lecteur qui écrit : A ; lecteur cible de ses écritures : (même lecteur).' -and [string]$hS[1] -ceq 'Lecteur qui écrit : Sony MPF920 (A) ; lecteur cible de ses écritures : (même lecteur).' -and [string]$hT[1] -ceq 'Lecteur qui écrit : TEAC FD-235HF (A) ; lecteur cible de ses écritures : Sony MPF920 (A).' -and $hS[1] -cne $hT[1]) "en-tete : registre vide « $($h0[1]) » ; deux lecteurs sur A : « $($hS[1]) » / « $($hT[1]) »"
# D11 (relecture du lot) : une fiche sans connexion n est pas dans la liste du bandeau (choisie, elle donnerait un
# « --drive= » vide, que gw refuse)
Reset-LbWorld 'd11'
[void](Add-LbDrive 'Sony MPF920' 'A')
$script:DriveReg['Sans Conn'] = @{ Name = 'Sans Conn'; Conn = ''; Id = 'R20261120180211-09'; Created = '2026-11-20 18:02:11'; From = ''; At = '' }
Update-DriveList
$d11 = Get-LbItems
$script:DriveReg.Remove('Sans Conn'); Update-DriveList
Chk 'D11' ($d11 -ceq 'A,B,0,1,2,3,Sony MPF920') "fiche sans connexion absente de la liste du bandeau ($d11)"

# ================================================================ K. lecteur a confirmer, confirmation
'--- K. confirmation du lecteur branche'
Reset-LbWorld 'k1'
$k1 = [ordered]@{}
$k1.Vide = Test-DriveCheckDue
Set-DriveCurve 'A' 'std' (New-Cv 'A' 'std' $null '30/10/2026 09:00' '0=20:40=60'); Sync-PrecompCurves
[void](Add-LbDrive 'Sony MPF920' 'A' 'A')
Select-LbDrive 'Sony MPF920'
$k1.Un = Test-DriveCheckDue
[void](Add-LbDrive 'TEAC FD-235HF' 'A')
Select-LbDrive 'TEAC FD-235HF'; Select-LbDrive 'Sony MPF920'
$k1.Code = Test-DriveCheckDue
# Choix a la main dans la liste deroulee, dans les deux ordres d evenements
Select-LbDrive 'TEAC FD-235HF'; Set-DriveHandChoice $true
$k1.Main1 = Test-DriveCheckDue
Set-DriveHandChoice $true; $script:DriveCur = 'x'; Update-DriveChoice
$k1.Main2 = Test-DriveCheckDue
# Liste fermee : molette, fleches ou lettre (SelectionChangeCommitted reel, DroppedDown faux sans poignee)
Select-LbDrive 'Sony MPF920'
[System.Windows.Forms.ComboBox].GetMethod('OnSelectionChangeCommitted', [System.Reflection.BindingFlags]'Instance,NonPublic').Invoke($cmbDrive, @([System.EventArgs]::Empty)) | Out-Null
$k1.Ferme = Test-DriveCheckDue
Set-DriveHandChoice $false
$k1.Ferme2 = Test-DriveCheckDue
# Lecteur confirme, renomme ; lecteur confirme, supprime puis recree sous le meme nom
$script:DriveChecked = 'Sony MPF920'
$k1.Conf = Test-DriveCheckDue
$rn = Rename-NamedDrive 'Sony MPF920' 'Sony MPF-920'
$k1.RenVide = ([string]$script:DriveChecked -ceq '')
Update-DriveList
$k1.Ren = Test-DriveCheckDue
Select-LbDrive 'TEAC FD-235HF'; $script:DriveChecked = 'TEAC FD-235HF'
$rm = Remove-NamedDrive 'TEAC FD-235HF'
$k1.SupprVide = ([string]$script:DriveChecked -ceq '')
[void](Add-LbDrive 'TEAC FD-235HF' 'A')
$k1.Recree = ([string]$cmbDrive.Text -ceq 'TEAC FD-235HF' -and (Test-DriveCheckDue))
# Lecteur non enregistre de A avec des donnees, et un lecteur enregistre sur A
Reset-LbWorld 'k1b'
Set-DriveCurve 'A' 'std' (New-Cv 'A' 'std' $null '30/10/2026 09:00' '0=20:40=60'); Sync-PrecompCurves
[void](Add-LbDrive 'TEAC FD-235HF' 'A')
$k1.NonEnr = Test-DriveCheckDue
# Un seul lecteur sur A, registre relu dans la copie de secours
Reset-LbWorld 'k1c'
[void](Add-LbDrive 'Sony MPF920' 'A'); Select-LbDrive 'Sony MPF920'
$k1.UnSeul = Test-DriveCheckDue
$script:DriveRescued = $true
$k1.Secours = Test-DriveCheckDue
$k1t = (@($k1.Keys | ForEach-Object { "$_=$($k1[$_])" }) -join ' ')
Chk 'K1' (-not $k1.Vide -and -not $k1.Un -and $k1.Code -and -not $k1.Main1 -and -not $k1.Main2 -and $k1.Ferme -and $k1.Ferme2 -and -not $k1.Conf -and $k1.RenVide -and $k1.Ren -and $k1.SupprVide -and $k1.Recree -and $k1.NonEnr -and -not $k1.UnSeul -and $k1.Secours -and $rn.Ok -and $rm.Ok) "confirmation due : jamais sans lecteur enregistre ; non avec un seul lecteur sur la connexion ; due apres un changement par le code ; non due apres un choix dans la liste deroulee (deux ordres d evenements) ; due apres la liste fermee (SelectionChangeCommitted reel, DroppedDown faux) ; due de nouveau apres un renommage, et pour un lecteur supprime puis recree sous le meme nom ; due avec le lecteur non enregistre de A qui a des donnees ; due avec un seul lecteur apres relecture de la copie de secours : $k1t"
# K2 : Confirm-DriveIdentity : refus, accord, textes
Reset-LbWorld 'k2'
Set-LbTwoOnA
Select-LbDrive 'TEAC FD-235HF'; Select-LbDrive 'Sony MPF920'
$script:AskAnswer = 'close'
$k2r = Confirm-DriveIdentity
$k2rLog = @(Get-LbLog 'Opération annulée : lecteur branché non confirmé.').Count
$ask1 = $script:Asks[0]
$script:AskAnswer = 'go'; $script:Asks.Clear()
$k2a = Confirm-DriveIdentity; $k2a2 = Confirm-DriveIdentity
$k2n = $script:Asks.Count
$txtWant = ((T "La connexion {0} porte plusieurs lecteurs : {1}. L'application ne reconnaît pas celui qui est branché.") -f 'A', 'Sony MPF920, TEAC FD-235HF') + "`n`n" + ((T "Lecteur choisi : {0}`nSes calibrations : {1}`n`nL'écriture et la calibration emploient ses courbes et rangent leurs résultats sous son nom. Si un autre lecteur est branché, fermez cette fenêtre et choisissez-le dans la page « Lecteurs » : avec la courbe d'un autre lecteur, la disquette serait mal précompensée, sans aucun message d'erreur.") -f 'Sony MPF920 (A)', '1 courbe(s), dernière : 30/10/2026 09:00')
Select-LbDrive 'A'; $script:Asks.Clear()
$k2u = Confirm-DriveIdentity
$askU = $script:Asks[0]
Chk 'K2' (-not $k2r -and $k2rLog -eq 1 -and $ask1.Check -ceq 'Le lecteur branché sur la connexion A est bien « Sony MPF920 »' -and $ask1.Title -ceq 'Lecteur branché' -and $ask1.Heading -ceq 'Quel lecteur est branché sur la connexion A ?' -and $ask1.Level -ceq 'warn' -and $ask1.Text -ceq $txtWant -and $k2a -and $k2a2 -and $k2n -eq 1 -and $script:DriveChecked -ceq 'A' -and $k2u -and $askU.Check -ceq "Le lecteur branché sur la connexion A n'est aucun des lecteurs" -and $askU.Text.Contains('Sony MPF920, TEAC FD-235HF, A (sans nom)')) "refus : faux, ligne T68 ; accord : confirme, pas de seconde question ($k2n) ; case T53 « $($ask1.Check) », texte T50 + T52 (lecteurs de la connexion, calibrations du lecteur choisi) ; lecteur non enregistre : case T53b, liste « …, A (sans nom) »"
# K3 : -Write : ligne « Lecteur qui ecrit » egale a Get-WriteSourceText
$script:Log.Clear(); Select-LbDrive 'TEAC FD-235HF'; Set-DriveHandChoice $true
$k3 = Confirm-DriveIdentity -Write
$k3l = @(Get-LbLog 'Lecteur qui écrit*')
Chk 'K3' ($k3 -and $k3l.Count -eq 1 -and $k3l[0] -ceq (Get-WriteSourceText) -and $k3l[0] -ceq 'Lecteur qui écrit : TEAC FD-235HF (A)' -and (Invoke-En { Get-WriteSourceText }) -ceq 'Writing drive: TEAC FD-235HF (A)') "-Write : « $($k3l -join ' | ') », texte de Get-WriteSourceText (anglais : « $(Invoke-En { Get-WriteSourceText }) »)"
# K4 : calibration croisee reelle (Start-CrossCalib) : lecteur cible dont la connexion porte deux lecteurs
function Invoke-LbCross([string]$pick) {
    # Start-CrossCalib reelle ; fenetre de choix, image, geometrie et calibration remplaces dans une portee d essai
    $o = @{ Targets = ''; Info = ''; Started = $false; Ask = $null; Res = $null }
    $script:LbCx = $null
    $o.Res = & {
        function Get-CalibEnvBlock { return $null }
        function Get-CalibSettingBlock { return '' }
        function Get-CalibImageCheck { return @{ Ok = $false } }
        function Get-CrossSwapEstimate { return @{ Min = 7; Max = 13 } }
        function Show-CrossCalibDialog { $script:LbDlgTargets = (@($args[1]) -join ','); $script:LbDlgInfo = [string]$args[4]; return @{ Ok = $true; Target = $pick; Family = 'std'; Fine = $false } }
        function Get-HomeCalibInfo { return @{ Label = 'x'; BitsSrc = '' } }
        function New-CalibGeometry { return 'geom.img' }
        function Get-ImageFamily { return 'std' }
        function Start-PrecompCalib { $script:LbCx = $script:CalCrossAsk }
        Start-CrossCalib
    }
    $o.Targets = [string]$script:LbDlgTargets; $o.Info = [string]$script:LbDlgInfo; $o.Cx = $script:LbCx
    return $o
}
Reset-LbWorld 'k4'
$script:CalCoarse = @(0, 1, 2); $script:CalMaxVerify = 2; $script:CalMaxRetest = 2
[void](Add-LbDrive 'Sony MPF920' 'A'); [void](Add-LbDrive 'TEAC FD-235HF' '0'); [void](Add-LbDrive 'Mitsumi D359' '0'); [void](Add-LbDrive 'Panasonic' 'A')
Select-LbDrive 'Sony MPF920'
$script:AskAnswer = 'close'; $script:Asks.Clear(); $script:Log.Clear()
$k4r = Invoke-LbCross 'TEAC FD-235HF'
$k4rAsk = $script:Asks.Count; $k4rCheck = if ($k4rAsk) { $script:Asks[0].Check } else { '' }; $k4rText = if ($k4rAsk) { $script:Asks[0].Text } else { '' }
$k4rLog = @(Get-LbLog 'Opération annulée : lecteur branché non confirmé.').Count
$script:AskAnswer = 'go'; $script:Asks.Clear()
$k4a = Invoke-LbCross 'TEAC FD-235HF'; $k4aAsk = $script:Asks.Count
$script:Asks.Clear()
$k4b = Invoke-LbCross 'TEAC FD-235HF'; $k4bAsk = $script:Asks.Count
$script:Asks.Clear()
$k4c = Invoke-LbCross 'B'; $k4cAsk = $script:Asks.Count
$k4Info = (T 'Non proposés, parce qu''ils sont sur la connexion {0} du lecteur qui écrit : {1}. Les deux lecteurs d''une calibration croisée sont branchés en même temps, chacun sur sa connexion.') -f 'A', 'A (sans nom), Panasonic'
Chk 'K4' ($k4rAsk -eq 1 -and $k4rCheck -ceq 'Le lecteur branché sur la connexion 0 est bien « TEAC FD-235HF »' -and $k4rText.Contains('Lecteur cible de cette calibration croisée : TEAC FD-235HF (0)') -and $k4rText.Contains('écritures du lecteur Sony MPF920 (A)') -and $null -eq $k4r.Cx -and -not $k4r.Res.Started -and $k4rLog -eq 1 -and
          $k4aAsk -eq 1 -and $k4a.Cx -and [string]$k4a.Cx.Tgt -ceq 'TEAC FD-235HF' -and $k4bAsk -eq 1 -and $k4cAsk -eq 0 -and [string]$k4c.Cx.Tgt -ceq 'B' -and $k4a.Targets -ceq 'B,0,1,2,3,TEAC FD-235HF,Mitsumi D359' -and $k4a.Info.EndsWith("`n" + $k4Info)) "Start-CrossCalib reelle, Sony sur A : cibles proposees $($k4a.Targets) (A et Panasonic, sur A, ecartes ; texte T67 dans la fenetre de choix) ; TEAC sur 0, qui porte deux lecteurs : confirmation a case du lecteur cible ($k4rCheck), refus : demande non posee, ligne T68 ; accord : demande posee ; redemandee a la calibration suivante ($k4bAsk) ; cible B, un seul lecteur : jamais demandee"
# K4b (relecture du lot) : lecteur cible non enregistre choisi sur une connexion qui porte un lecteur enregistre :
# confirmation (T53b)
Reset-LbWorld 'k4b'
$script:CalCoarse = @(0, 1, 2); $script:CalMaxVerify = 2; $script:CalMaxRetest = 2
[void](Add-LbDrive 'Sony MPF920' 'A'); [void](Add-LbDrive 'TEAC FD-235HF' '0'); Select-LbDrive 'Sony MPF920'
$script:AskAnswer = 'close'; $script:Asks.Clear()
$k4bx = Invoke-LbCross '0'
$k4bChk = if ($script:Asks.Count) { [string]$script:Asks[0].Check } else { '' }
Chk 'K4b' ($script:Asks.Count -eq 1 -and $k4bChk -ceq "Le lecteur branché sur la connexion 0 n'est aucun des lecteurs" -and $null -eq $k4bx.Cx) "calibration croisee vers « 0 » (non enregistre) alors que TEAC est enregistre sur 0 : confirmation du lecteur cible (case T53b : $k4bChk), refus : demande non posee"
# K5 : les cinq fonctions reelles qui engagent une operation sous l identite du lecteur
$imgDummy = Join-Path $here 'image.adf'; [System.IO.File]::WriteAllBytes($imgDummy, [byte[]]@(0, 1, 2))
$txtWFile.Text = $imgDummy
function Invoke-LbOp([string]$op) {
    # Lance la fonction reelle $op ; ce qui suit la confirmation est remplace par un releve (« atteint ») puis un arret
    $script:LbReached = $false
    try {
        & {
            function Test-TargetWriteAllowed { return $true }
            function Get-TargetWriteInfo { $script:LbReached = $true; throw 'LB-STOP' }
            function Test-CalibImage { $script:LbReached = $true; return $null }
            function Get-ContentMeasureMinutes { $script:LbReached = $true; throw 'LB-STOP' }
            switch ($op) {
                'write'   { Start-ImageWrite }
                'level'   { Start-LevelCalib @{ Family = 'std'; Units = @() } }
                'precomp' { Start-PrecompCalib }
                'content' { $script:AfterCalib = 'write'; Start-ContentMeasure @{ Drive = 'x'; Img = 'i'; Fam = 'std'; Plan = @{ Cyls = @(0, 1); NCylHead = @(1, 1) }; Levels = @(0.5) } }
                'restore' { Start-Restore }
            }
        }
    } catch { if ([string]$_.Exception.Message -notmatch 'LB-STOP') { throw } }
    if ($op -eq 'restore' -and @($script:Msgs | Where-Object { [string]$_.Text -like 'gw.exe introuvable*' }).Count -gt 0) { $script:LbReached = $true }
    return [bool]$script:LbReached
}
$k5 = @(); $k5txt = @()
foreach ($op in 'write', 'level', 'precomp', 'content', 'restore') {
    Reset-LbWorld "k5-$op"
    $script:Msgs.Clear(); $script:Asks.Clear()
    $e0 = Invoke-LbOp $op; $e0n = $script:Asks.Count; $e0l = $script:Log.Count
    Set-LbTwoOnA; Select-LbDrive 'TEAC FD-235HF'; Select-LbDrive 'Sony MPF920'
    $script:Asks.Clear(); $script:Msgs.Clear(); $script:Log.Clear(); $script:AskAnswer = 'close'
    $r1 = Invoke-LbOp $op; $r1n = $script:Asks.Count; $r1l = @(Get-LbLog 'Opération annulée : lecteur branché non confirmé.').Count
    $r1s = ($null -eq $script:Cal -and $null -eq $script:Restore -and $null -eq $script:CalCrossAsk -and ($op -ne 'content' -or $script:AfterCalib -eq ''))
    $script:AskAnswer = 'go'; $script:Asks.Clear(); $script:Msgs.Clear()
    $r2 = Invoke-LbOp $op; $r2n = $script:Asks.Count; $r2c = [string]$script:DriveChecked
    $script:Asks.Clear(); $script:Msgs.Clear()
    $r3 = Invoke-LbOp $op; $r3n = $script:Asks.Count
    Select-LbDrive 'TEAC FD-235HF'; Set-DriveHandChoice $true; $script:Asks.Clear(); $script:Msgs.Clear()
    $r4 = Invoke-LbOp $op; $r4n = $script:Asks.Count
    $w55 = if ($op -eq 'write') { @(Get-LbLog 'Lecteur qui écrit : *').Count -ge 1 } else { @(Get-LbLog 'Lecteur qui écrit : *').Count -eq 0 }
    $ok = ($e0 -and $e0n -eq 0 -and $e0l -eq 0 -and -not $r1 -and $r1n -eq 1 -and $r1l -eq 1 -and $r1s -and $r2 -and $r2n -eq 1 -and $r2c -ceq 'Sony MPF920' -and $r3 -and $r3n -eq 0 -and $r4 -and $r4n -eq 0 -and $w55)
    $k5 += $ok
    $k5txt += "$op : vide $e0/$e0n, refus $r1/$r1n/T68 $r1l, accord $r2/$r2n, suivante $r3/$r3n, liste deroulee $r4/$r4n"
    $id = @{ write = 'K5a'; level = 'K5b'; precomp = 'K5c'; content = 'K5d'; restore = 'K5e' }[$op]
    $fname = @{ write = 'Start-ImageWrite'; level = 'Start-LevelCalib'; precomp = 'Start-PrecompCalib'; content = 'Start-ContentMeasure'; restore = 'Start-Restore' }[$op]
    Chk $id $ok "$fname reelle : registre vide, aucune confirmation et operation atteinte ; deux lecteurs sur A, lecteur choisi par le code : confirmation a case, refus = operation non lancee (aucun etat cree, ligne T68), accord = lancee, lecteur confirme ; etape suivante sans seconde question ; apres un choix dans la liste deroulee, sans question$(if ($op -eq 'write') { ' ; ligne « Lecteur qui écrit » au journal' }) ($($k5txt[-1]))"
}
# K5f (relecture du lot) : ecriture de la Bibliotheque (surcharge de l onglet Ecriture) refusee a la confirmation : refus
# note dans la surcharge, d ou l avis « ecriture refusee »
Reset-LbWorld 'k5f'
Set-LbTwoOnA; Select-LbDrive 'TEAC FD-235HF'; Select-LbDrive 'Sony MPF920'
$script:AskAnswer = 'close'; $script:Asks.Clear()
$script:OpOverride = @{ Refused = $false }
$k5f = Invoke-LbOp 'write'
Chk 'K5f' (-not $k5f -and $script:Asks.Count -eq 1 -and $script:OpOverride.Refused -eq $true) "Start-ImageWrite reelle sous la surcharge de la Bibliotheque, confirmation refusee : ecriture non lancee ($k5f), refus note dans la surcharge (Refused $($script:OpOverride.Refused))"
$script:OpOverride = $null
# K6 (relecture du lot) : lecteur du bandeau choisi a la main, puis un lecteur de plus sur sa connexion par la fenetre
# (deplace, nouveau, nomme) : confirmation de nouveau due
$k6 = @()
foreach ($cas in 'move', 'new', 'adopt') {
    Reset-LbWorld "k6-$cas"
    Set-DriveCurve '0' 'std' (New-Cv '0' 'std' $null '02/11/2026 10:00' '0=23:40=63'); Sync-PrecompCurves
    [void](Add-LbDrive 'Sony MPF920' 'A'); if ($cas -eq 'move') { [void](Add-LbDrive 'TEAC FD-235HF' '0') }
    Select-LbDrive 'Sony MPF920'; Set-DriveHandChoice $true
    $row = switch ($cas) { 'move' { Get-LbRow 'TEAC FD-235HF' } 'new' { $null } default { Get-LbRow '0' } }
    $script:AskAnswer = 'go'
    $r = Invoke-DriveEditPlan (Get-DriveEditPlan $row 'TEAC FD-235HF' 'A')
    $k6 += "$cas=$($r.Ok)/$(Test-DriveCheckDue)"
}
Chk 'K6' (($k6 -join ',') -ceq 'move=True/True,new=True/True,adopt=True/True') "lecteur du bandeau choisi a la main, puis un lecteur de plus sur sa connexion par la fenetre (deplace, nouveau, nomme) : confirmation de nouveau due ($($k6 -join ', '))"

# ================================================================ L. verrou de la liste, molette
'--- L. verrou et molette'
Reset-LbWorld 'l1'
$l1 = @()
$reasons = [ordered]@{ restore = { $script:Restore = @{ Step = 1 } }; calib = { $script:Cal = @{ Mode = 'fine' } }; check = { $script:Rep = @{ X = 1 } }; warmup = { $script:WriteWarm = @{ X = 1 } }; detect = { $script:Detect = @{ X = 1 } }
             gw = { $script:GwProc = [pscustomobject]@{ HasExited = $false } }; chain = { $script:Chain.Enqueue({ 1 }) }; quality = { $script:AlignLoop = $true } }
foreach ($k in @($reasons.Keys)) {
    Reset-LbWorld 'l1'
    & $reasons[$k]
    $b = Get-AppBusy
    Update-DriveLock
    $l1 += "$k/$b=$($cmbDrive.Enabled)"
    Reset-LbWorld 'l1'; Update-DriveLock
}
$l1r = $cmbDrive.Enabled
Chk 'L1' (($l1 -join ',') -ceq 'restore/restore=False,calib/calib=False,check/check=False,warmup/warmup=False,detect/detect=False,gw/gw=False,chain/chain=False,quality/quality=True' -and $l1r) "Update-DriveLock : liste inactive pour chaque raison de Get-AppBusy sauf la pause d une mesure continue, active au repos, registre vide compris ($($l1 -join ', '))"
Set-LbTwoOnA; $script:Cal = @{ Mode = 'fine' }; Update-DriveLock; Select-LbDrive 'TEAC FD-235HF'
$l1c = "$($cmbDrive.Enabled)/$($cmbDrive.Text)"
$script:Cal = $null; Update-DriveLock
Chk 'L1b' ($l1c -ceq 'False/TEAC FD-235HF' -and $cmbDrive.Enabled) "avec des lecteurs enregistres, meme verrou ; un changement fait par le code reste possible ($l1c)"
# L2 : gestionnaire MouseWheel reel (510)
$ev = New-Object System.Windows.Forms.HandledMouseEventArgs([System.Windows.Forms.MouseButtons]::None, 0, 5, 5, -120)
$sel0 = [string]$cmbDrive.Text
[System.Windows.Forms.Control].GetMethod('OnMouseWheel', [System.Reflection.BindingFlags]'Instance,NonPublic').Invoke($cmbDrive, [object[]]@([System.Windows.Forms.MouseEventArgs]$ev)) | Out-Null
$l2a = $ev.Handled
$l2a2 = ([string]$cmbDrive.Text -ceq $sel0)
# Liste deroulee (DroppedDown vrai, impossible sans l afficher) : corps reel des deux gestionnaires de 510, enveloppe dans
# une fonction de travail ($this et $_ poses comme WinForms les pose)
function Get-LbHandlerBody([string]$prefix) {
    foreach ($s in @($st510)) {
        if (-not $s.StartsWith($prefix)) { continue }
        $a = [System.Management.Automation.Language.Parser]::ParseInput($s, [ref]$null, [ref]$null)
        $sb = @($a.FindAll({ param($x) $x -is [System.Management.Automation.Language.ScriptBlockExpressionAst] }, $true))[0]
        return [string]$sb.ScriptBlock.EndBlock.Extent.Text
    }
    return ''
}
$bodyW = Get-LbHandlerBody '$cmbDrive.Add_MouseWheel('
$bodyS = Get-LbHandlerBody '$cmbDrive.Add_SelectionChangeCommitted('
$genH = Join-Path $here 'gen-gestionnaires-510.ps1'
Write-LbGen $genH @(("function Invoke-LbWheel(`$o, `$e) {`r`n    `$this = `$o; `$_ = `$e`r`n    " + $bodyW + "`r`n}"), ("function Invoke-LbCommit(`$o) {`r`n    `$this = `$o`r`n    " + $bodyS + "`r`n}"))
. $genH
$evO = New-Object System.Windows.Forms.HandledMouseEventArgs([System.Windows.Forms.MouseButtons]::None, 0, 5, 5, -120)
Invoke-LbWheel ([pscustomobject]@{ DroppedDown = $true }) $evO
$evC = New-Object System.Windows.Forms.HandledMouseEventArgs([System.Windows.Forms.MouseButtons]::None, 0, 5, 5, 120)
Invoke-LbWheel ([pscustomobject]@{ DroppedDown = $false }) $evC
Chk 'L2' ($bodyW -and $l2a -and $l2a2 -and -not $evO.Handled -and $evC.Handled) "gestionnaire MouseWheel reel de 510 : liste fermee (evenement reel sur la liste du bandeau, sans poignee : DroppedDown faux), evenement marque traite, lecteur inchange ; liste deroulee, rien (la molette la fait defiler) ; registre vide : meme regle"
Reset-LbWorld 'l2'
Set-LbTwoOnA
Select-LbDrive 'TEAC FD-235HF'
Invoke-LbCommit ([pscustomobject]@{ DroppedDown = $true })
$l2c = [string]$script:DriveChecked
Select-LbDrive 'Sony MPF920'
Invoke-LbCommit ([pscustomobject]@{ DroppedDown = $false })
$l2d = [string]$script:DriveChecked
Chk 'L2b' ($bodyS.Contains('Set-DriveHandChoice $this.DroppedDown') -and $l2c -ceq 'TEAC FD-235HF' -and $l2d -ceq '' -and (Test-DriveCheckDue)) "gestionnaire SelectionChangeCommitted reel de 510 : liste deroulee, lecteur choisi tenu pour confirme ($l2c) ; liste fermee, rien (confirmation due)"
# L3 (relecture du lot) : verrou branche au minuteur principal (600) : Update-DriveLock est une instruction du premier
# niveau du gestionnaire Tick (hors de toute condition : a chaque tick, avec ou sans lecteur enregistre)
$tickSt = @((Get-LbAst (Get-LbModule $mods '600')).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$timer.Add_Tick(') })
$tickSb = if ($tickSt.Count -eq 1) { @($tickSt[0].FindAll({ param($x) $x -is [System.Management.Automation.Language.ScriptBlockExpressionAst] }, $true))[0] } else { $null }
$l3 = if ($tickSb) { @($tickSb.ScriptBlock.EndBlock.Statements | Where-Object { $_.Extent.Text -ceq 'Update-DriveLock' }).Count } else { 0 }
Chk 'L3' ($tickSt.Count -eq 1 -and $l3 -eq 1) "verrou branche : Update-DriveLock, instruction du premier niveau du gestionnaire Tick du minuteur principal (600), hors de toute condition ($($tickSt.Count) gestionnaire, $l3 appel)"

# ================================================================ P. fenetre « Lecteurs enregistres »
'--- P. fenetre : decision, execution, lignes, suppression, copies'
Reset-LbWorld 'p1'
Set-DriveCurve 'A' 'std' (New-Cv 'A' 'std' $null '30/10/2026 09:00' '0=20:40=60')
Set-DriveCurve 'A>0' 'std' (New-Cv 'A' 'std' $null '05/11/2026 10:00' '0=25:40=65' '0')
Set-DriveCurve '0' 'std' (New-Cv '0' 'std' $null '02/11/2026 10:00' '0=23:40=63')
$script:TargetDrives['1'] = '2'
Sync-PrecompCurves
$p1 = [ordered]@{}
# Refus, rendus par la fonction qui decide (Test-DriveName, Edit-DriveData, Get-DriveEditRefusal)
$p1.vide = (Get-DriveEditPlan $null '  ' 'A').Error -ceq (T 'Donnez un nom au lecteur.')
$p1.code = (Get-DriveEditPlan $null 'b' 'A').Error -ceq ((T '« {0} » désigne une connexion : choisissez un autre nom.') -f 'b')
$p1.res = (Get-DriveEditPlan $null 'count' 'A').Error -ceq ((T '« {0} » est un mot réservé : choisissez un autre nom.') -f 'count')
$p1.car = (Get-DriveEditPlan $null 'A|B' 'A').Error -ceq ((T "Caractère non admis : « {0} ». Un nom se compose de lettres, de chiffres, d'espaces et des signes - . _ + # °") -f '|')
$p1.large = (Get-DriveEditPlan $null ($wide + 'W') 'A').Error -ceq (T "Nom trop large pour s'afficher en entier dans les listes de lecteurs (environ 17 caractères) : raccourcissez-le.")
$p1.conn = (Get-DriveEditPlan $null 'Sony' '').Error -ceq (T 'Choisissez la connexion du lecteur.')
$script:Cal = @{ Mode = 'fine' }; $p1.busy = (Get-DriveEditPlan $null 'Sony' 'A').Error -ceq ((T 'Lecteurs : opération en cours ({0}). Réessayez quand elle est terminée.') -f (T 'calibration')); $script:Cal = $null
$script:CalRedo = @{ Stage = 'wait' }; $p1.redo = (Get-DriveEditPlan $null 'Sony' 'A').Error -ceq (T "Calibration B en cours ou en attente de décision : terminez-la d'abord."); $script:CalRedo = $null
# Nouveau lecteur : note de la connexion qui a des calibrations sans nom (T17), avant l enregistrement
$pn = Get-DriveEditPlan $null 'TEAC FD-235HF' 'A'
$p1.new = ($pn.Kind -ceq 'new' -and $pn.Ask -eq '' -and $pn.Note -ceq '' -and $pn.Text -ceq 'Lecteur « TEAC FD-235HF » ajouté sur la connexion A, sans calibration. Choisissez-le dans la page « Lecteurs » quand il est branché.')
$p1.noNote = ((Get-DriveEditPlan $null 'TEAC FD-235HF' 'B').Note -ceq '')
# 12.11 rc4 (R1) : gestes de la fenetre construite sans etre affichee ; la fenetre de chaque geste est repondue par le
# bouchon Show-DriveEditDialog ($script:EditAnswer ; $null : fermee sans valider)
$s = New-DrivesDialog
$script:EditAnswer = @{ Name = 'TEAC FD-235HF'; Conn = 'A'; Adopt = $false; Pick = $false }
$script:EditCalls.Clear(); $script:Log.Clear()
$rN = Invoke-DrivesDialogGesture $s 'add'
$p1.newDone = ($rN.Ok -and [string]$script:EditCalls[0] -ceq 'add|' -and $s.State.Text -ceq $pn.Text -and @(Get-LbLog $pn.Text).Count -eq 1 -and (Test-DriveRegistered 'TEAC FD-235HF') -and (Get-LbItems) -ceq 'A,B,0,1,2,3,TEAC FD-235HF' -and [string]$cmbDrive.Text -ceq 'A' -and $script:Asks.Count -eq 0 -and (Get-LbBaks) -eq 0 -and [string](Get-DrivesDialogRow $s).Drive -ceq 'TEAC FD-235HF')
# Nommer A (courbes) : « Donner un nom... » sur la ligne « A (sans nom) », reponse « Oui » : la fenetre du geste a pose la
# question, aucune autre confirmation ; copie, le bandeau passe au lecteur nomme
$rowA = Get-LbRow 'A'
$pa = Get-DriveEditPlan $rowA 'Sony MPF920' 'A'
$leaf = [System.IO.Path]::GetFileName($script:ConfigFile)
$p1.adoptPlan = ($pa.Kind -ceq 'adopt' -and $pa.Ask -ceq 'check' -and $pa.N -eq 2 -and $pa.AskCheck -ceq 'Les calibrations de la connexion A ont été faites avec le lecteur « Sony MPF920 »' -and $pa.AskGo -ceq 'Attribuer ces calibrations' -and $pa.AskHeading -ceq 'Attribuer à ce lecteur les calibrations de la connexion A ?' -and $pa.AskText.Contains('2 courbe(s) dont 1 croisée(s), dernière : 05/11/2026 10:00') -and $pa.AskText.Contains("« $leaf.lecteurs-….bak »"))
$pg = Get-DriveGesturePlan 'name' $rowA @{ Name = 'Sony MPF920'; Conn = 'A'; Adopt = $true; Pick = $false }
$pg2 = Get-DriveGesturePlan 'add' $null @{ Name = 'Sony MPF920'; Conn = 'A'; Adopt = $false; Pick = $false }
$p1.gesturePlan = ($pg.Kind -ceq 'adopt' -and $pg.Ask -ceq '' -and $pg.Text -ceq $pa.Text -and $pg2.Kind -ceq 'new')
$script:Asks.Clear()
Update-DrivesDialog $s 'A'
$script:EditAnswer = $null
$rRef = Invoke-DrivesDialogGesture $s 'name'
$p1.adoptRefus = (-not $rRef.Ok -and -not $rRef.Error -and [string]$script:EditCalls[-1] -ceq 'name|A' -and -not (Test-DriveRegistered 'Sony MPF920') -and (Get-LbBaks) -eq 0 -and (Get-DriveCurve 'A' 'std'))
$script:EditAnswer = @{ Name = 'Sony MPF920'; Conn = 'A'; Adopt = $true; Pick = $false }
$script:CurveForm = [pscustomobject]@{ IsDisposed = $false; Closed = $false }
$script:CurveForm | Add-Member -MemberType ScriptMethod -Name Close -Value { $this.Closed = $true }
$rA = Invoke-DrivesDialogGesture $s 'name'
$p1.adopt = ($rA.Ok -and $s.State.Text -ceq $pa.Text -and $pa.Text -ceq 'Lecteur « Sony MPF920 » ajouté sur la connexion A : les calibrations faites sans nom sur la connexion A (2 courbe(s)) sont maintenant les siennes.' -and $script:Asks.Count -eq 0 -and (Get-LbBaks) -eq 1 -and [string]$cmbDrive.Text -ceq 'Sony MPF920' -and (Get-DriveCurve 'Sony MPF920' 'std') -and $script:CurveForm.Closed -and @(Get-LbLog 'Lecteur choisi*').Count -eq 0 -and [string]$script:DriveLast['A'] -ceq 'Sony MPF920' -and [string](Get-DrivesDialogRow $s).Drive -ceq 'Sony MPF920')
# Nommer en changeant de connexion : lecteur non enregistre de 0 nomme Mitsumi D359 sur 1
$p0 = Get-DriveEditPlan (Get-LbRow '0') 'Mitsumi D359' '1'
$r0 = Invoke-DriveEditPlan $p0
$p1.adoptMove = ($p0.Kind -ceq 'adopt' -and $r0.Ok -and [string](Get-DriveConn 'Mitsumi D359') -ceq '1' -and (Get-DriveCurve 'Mitsumi D359' 'std') -and [string]$cmbDrive.Text -ceq 'Sony MPF920' -and [string](Get-Setting 'drive') -ceq 'A')
# Nommer sans courbe (lecteur cible seulement) : question simple T70, pas de case
$p2p = Get-DriveEditPlan (Get-LbRow '1') 'Lecteur X' '1'
$p1.yesno = ($p2p.Kind -ceq 'adopt' -and $p2p.Ask -ceq 'yesno' -and $p2p.AskText -ceq "Le lecteur sans nom de la connexion 1 n'a aucune calibration. Son lecteur cible, ses niveaux, sa mémoire par marque et ses facteurs mesurés passent sous le nom « Lecteur X ». Continuer ?" -and -not $p2p.AskCheck)
$script:MsgAnswer = 'No'; $rY0 = Invoke-DriveEditPlan $p2p; $script:MsgAnswer = 'Yes'
$nb0 = Get-LbBaks
$rY1 = Invoke-DriveEditPlan $p2p
$p1.yesnoDone = (-not $rY0.Ok -and $rY1.Ok -and [string](Get-TargetDrive 'Lecteur X') -ceq '2' -and (Get-LbBaks) -eq $nb0 + 1)
# 12.11 (relecture du lot) : resultat sans courbe (T32b) : il ne parle pas de calibrations, comme la question T70
$p1.yesnoText = ($rY1.Text -ceq $p2p.Text -and $p2p.Text -ceq 'Lecteur « Lecteur X » ajouté sur la connexion 1 : le lecteur cible, les niveaux, la mémoire par marque et les facteurs mesurés de la connexion 1 sont maintenant les siens.' -and @(Get-LbLog $p2p.Text).Count -eq 1)
# Fusion refusee : nommer B du nom d une fiche qui a des donnees
Set-DriveCurve 'B' 'std' (New-Cv 'B' 'std' $null '06/11/2026 10:00' '0=27:40=67')
$pf = Get-DriveEditPlan (Get-LbRow 'B') 'sony mpf920' 'B'
$p1.fusion = ($pf.Error -ceq ((T 'Le lecteur {0} a déjà des données (courbes, lecteur cible, niveaux, mémoire par marque ou facteurs) : celles de la connexion {1} ne peuvent pas lui être attribuées.') -f 'Sony MPF920', 'B'))
# Renommer, corriger la casse, deplacer, renommer et deplacer, rien a enregistrer
$rowS = Get-LbRow 'Sony MPF920'
$p1.none = ((Get-DriveEditPlan $rowS 'Sony MPF920' 'A').Error -ceq (T "Rien à enregistrer : le nom et la connexion n'ont pas changé.") -and (Get-DriveEditPlan $rowS 'Sony MPF920' 'A').Kind -ceq 'none')
$pc = Get-DriveEditPlan $rowS 'sony mpf920' 'A'
$p1.case = ($pc.Kind -ceq 'rename' -and -not $pc.Error)
$rc = Invoke-DriveEditPlan $pc
$p1.caseDone = ($rc.Ok -and [string]$cmbDrive.Text -ceq 'sony mpf920' -and (Get-LbItems) -ceq 'A,B,0,1,2,3,TEAC FD-235HF,sony mpf920,Mitsumi D359,Lecteur X' -and @(Get-LbLog 'Lecteur choisi*').Count -eq 0 -and $rc.Text -ceq "Lecteur « sony mpf920 » : il s'appelait « Sony MPF920 ». Ses calibrations (2 courbe(s)), ses niveaux, sa mémoire par marque, ses facteurs et ses lecteurs cibles portent son nouveau nom.")
$pr = Get-DriveEditPlan (Get-LbRow 'sony mpf920') 'Sony MPF920' 'A'; [void](Invoke-DriveEditPlan $pr)
$prm = Get-DriveEditPlan (Get-LbRow 'TEAC FD-235HF') 'TEAC FD-235HF n°2' '0'
$rrm = Invoke-DriveEditPlan $prm
$p1.renMove = ($prm.Kind -ceq 'rename+move' -and $rrm.Ok -and @($prm.Log).Count -eq 2 -and $rrm.Text -ceq [string]$prm.Log[1] -and $rrm.Text -ceq 'Lecteur « TEAC FD-235HF n°2 » : connexion 0 (avant : A). Ses calibrations le suivent. Après un changement de nappe, contrôlez une écriture (onglet Qualité) ou refaites une calibration rapide.' -and @(Get-LbLog ([string]$prm.Log[0])).Count -eq 1 -and @(Get-LbLog ([string]$prm.Log[1])).Count -eq 1 -and (Get-LbItems) -ceq 'A,B,0,1,2,3,TEAC FD-235HF n°2,Sony MPF920,Mitsumi D359,Lecteur X')
$p1t = (@($p1.Keys | Where-Object { -not $p1[$_] }) -join ', ')
Chk 'P1' ($p1t -eq '') "Get-DriveEditPlan et Invoke-DriveEditPlan : refus (vide, connexion, mot reserve, caractere, largeur, connexion non choisie, operation en cours, calibration B), nouveau lecteur (note T17 avant l enregistrement), nommer avec courbes (case T39, copie datee, bandeau qui suit sans ligne « Lecteur choisi », fenetre Courbe fermee), refus de la case (rien change), nommer en changeant de connexion, nommer sans courbe (question T70), fusion refusee, rien a enregistrer, correction de casse (rename), renommer et deplacer (deux lignes de journal, resultat affiche : le deplacement) ; texte affiche = plan execute ; en defaut : $(if ($p1t) { $p1t } else { 'aucun' })"
$t39 = (T 'Les calibrations de la connexion {0} ont été faites avec le lecteur « {1} »') -f 'A', $wide
$t39e = (Invoke-En { (T 'Les calibrations de la connexion {0} ont été faites avec le lecteur « {1} »') -f 'A', $wide })
Chk 'P1b' ((W $t39 $bold) -le 576 -and (W $t39e $bold) -le 576) "case T39 avec le nom le plus large admis, en gras : $(W $t39 $bold) px (anglais $(W $t39e $bold) px) pour les 576 px de la case de frmConfirm : une ligne, entiere"
# P2 : lignes de la fenetre
$rows = Get-DriveRows
$p2 = @($rows | ForEach-Object { "$($_.Kind):$($_.Text)|$($_.ConnText)|$($_.Cal)" }) -join ' ; '
$p2want = 'rec:Sony MPF920|A|2 courbe(s), dont 1 croisée(s) ; conn:A (sans nom)|A|aucune calibration ; conn:B (sans nom)|B|1 courbe(s) ; rec:TEAC FD-235HF n°2|0|aucune calibration ; conn:0 (sans nom)|0|aucune calibration ; rec:Mitsumi D359|1|2 courbe(s), dont 1 croisée(s) ; rec:Lecteur X|1|aucune calibration ; conn:1 (sans nom)|1|aucune calibration ; conn:2 (sans nom)|2|aucune calibration ; conn:3 (sans nom)|3|aucune calibration'
$script:DriveReg['Sans Conn'] = @{ Name = 'Sans Conn'; Conn = ''; Id = 'R20261120180211-09'; Created = '2026-11-20 18:02:11'; From = ''; At = '' }
$rowsX = Get-DriveRows
$px = @($rowsX | Where-Object { $_.Drive -ceq 'Sans Conn' })[0]
$cardTxt = Get-DrivesCardText
$script:DriveReg.Remove('Sans Conn')
Chk 'P2' ($p2 -ceq $p2want -and [string]$px.ConnText -ceq 'à préciser' -and $cardTxt -ceq '1 lecteur(s) sans connexion : redonnez-la ici pour retrouver leurs calibrations.' -and (Get-DrivesCardText) -ceq 'Nommer vos lecteurs : plusieurs sur une même connexion, chacun avec ses calibrations.') "Get-DriveRows : fiches dans l ordre du registre, puis lecteurs non enregistres qui ont des donnees ; colonnes « $p2 » ; fiche sans connexion « à préciser », carte de l Accueil qui la compte"
# P3 : suppression, « Retirer seulement le nom », textes de la confirmation
$dS = Get-DriveDeletePlan (Get-LbRow 'Sony MPF920')
$dM = Get-DriveDeletePlan (Get-LbRow 'Mitsumi D359')
$p3a = ($dS.Any -and $dS.Keep -and $dS.Alt -ceq 'Retirer seulement le nom' -and $dS.Go -ceq 'Supprimer avec ses calibrations' -and $dS.Check -ceq 'Le lecteur « Sony MPF920 » ne servira plus' -and $dS.Check -notmatch 'calibrations|nom de lecteur' -and $dS.Text.EndsWith("`n`n« Retirer seulement le nom » : ses calibrations restent, rangées sous la connexion A, sans nom de lecteur."))
Set-DriveCurve '1' 'std' (New-Cv '1' 'std' $null '07/11/2026 10:00' '0=29:40=69')
$dM2 = Get-DriveDeletePlan (Get-LbRow 'Mitsumi D359')
$p3b = (-not $dM2.Keep -and -not $dM2.Alt -and -not $dM2.Text.Contains('Retirer seulement le nom'))
# 12.15 rc3 : tables par motif du lecteur, ecrivain ou cible, citees et comptees ; celles des autres non ; sans table : rien
$script:PatternTables = @{ 'Mitsumi D359>0|std' = @{}; 'Mitsumi D359>0|long' = @{}; 'A>Mitsumi D359|std' = @{}; 'A>1|std' = @{}; 'A>0|std' = @{} }
$dM3 = Get-DriveDeletePlan (Get-LbRow 'Mitsumi D359'); $ptS = 'Ses tables par motif apprises pour un lecteur cible ({0}) sont retirées aussi.'
$script:AskAnswer = 'close'; $script:Asks.Clear(); $rC = Remove-ConnDataEntry (Get-LbRow '1'); $askC = [string]$script:Asks[0].Text
$script:PatternTables = @{ 'A>0|std' = @{} }; $script:Asks.Clear(); [void](Remove-ConnDataEntry (Get-LbRow '1')); $askC0 = [string]$script:Asks[0].Text
$p3d = ($dM3.Text -ceq ($dM2.Text + "`n`n" + ($ptS -f 3)) -and -not $rC.Ok -and $askC.EndsWith("`n`n" + ($ptS -f 1)) -and $askC0.Length -gt 100 -and -not $askC0.Contains('motif'))
$script:PatternTables = $null
[void](Remove-NamedDrive 'Mitsumi D359'); Update-DriveList; $script:DriveCurves.Remove('1|std') | Out-Null
$script:AskAnswer = 'alt'; $script:Asks.Clear(); $script:Log.Clear()
Select-LbDrive 'Sony MPF920'
$rK = Remove-DriveEntry (Get-LbRow 'Sony MPF920')
$p3c = ($rK.Ok -and $script:Asks[0].Level -ceq 'danger' -and $script:Asks[0].AltText -ceq 'Retirer seulement le nom' -and $script:Asks[0].GoText -ceq 'Supprimer avec ses calibrations' -and $rK.Text -ceq 'Nom « Sony MPF920 » retiré : ses calibrations sont rangées sous la connexion A, sans nom de lecteur.' -and (Get-DriveCurve 'A' 'std') -and [string]$cmbDrive.Text -ceq 'A' -and -not (Test-DriveRegistered 'Sony MPF920'))
$script:AskAnswer = 'go'
Chk 'P3' ($p3a -and $p3b -and $p3c -and $p3d) "suppression : « Retirer seulement le nom » propose seulement quand le lecteur non enregistre de la connexion n a aucune donnee ; la case (T44) ne nomme aucune des deux issues, chaque bouton nomme la sienne (T45, T46) ; niveau danger ; retrait du nom : calibrations sous A, bandeau sur A ; tables par motif du lecteur citees et comptees, lecteur nomme ou sans nom ($p3a/$p3b/$p3c/$p3d)"
# P4 : textes qui annoncent la copie (T38, T42) affiches si et seulement si la copie est faite
Reset-LbWorld 'p4'
[void](Add-LbDrive 'Cible Seule' 'A'); [void](Add-LbDrive 'Vide' 'B'); [void](Add-LbDrive 'Courbes' '0')
[void](Set-TargetDrive 'Cible Seule' '0')
Set-DriveCurve 'Courbes' 'std' (New-Cv 'Courbes' 'std' $null '08/11/2026 10:00' '0=30:40=70')
$script:LevelShifts['std|c'] = @{ RefKey = 'std'; Tag = 'c'; Drive = 'Courbes'; RefDate = '08/11/2026 10:00' }
$p4 = @()
foreach ($d in 'Cible Seule', 'Vide', 'Courbes') {
    if ($d -eq 'Courbes') { $script:DriveCurves.Remove('Courbes|std') | Out-Null; Sync-PrecompCurves }   # « Effacer les calibrations » : niveaux gardes
    $script:Asks.Clear(); $script:Msgs.Clear()
    $nb = Get-LbBaks
    $r4 = Remove-DriveEntry (Get-LbRow $d)
    $shown42 = (@($script:Asks | Where-Object { [string]$_.Text -like '*.lecteurs-….bak*' }).Count -gt 0)
    $copied = ((Get-LbBaks) -gt $nb)
    $p4 += "$d : T42 $shown42, copie $copied, question T47 $(@($script:Msgs | Where-Object { [string]$_.Text -like '*Il n''a aucune calibration.' }).Count)"
    if (-not $r4.Ok -or $shown42 -ne $copied) { $p4 += 'ECART' }
}
Reset-LbWorld 'p4b'
Set-DriveCurve 'A' 'std' (New-Cv 'A' 'std' $null '30/10/2026 09:00' '0=20:40=60'); $script:TargetDrives['B'] = '0'; Sync-PrecompCurves
$pA = Get-DriveEditPlan (Get-LbRow 'A') 'Sony' 'A'; $pB = Get-DriveEditPlan (Get-LbRow 'B') 'Teac' 'B'
$p4b = ($pA.AskText.Contains('.lecteurs-….bak') -and $pA.Ask -ceq 'check' -and $pB.Ask -ceq 'yesno' -and -not $pB.AskText.Contains('.bak') -and -not $pB.AskText.Contains('a des calibrations faites sans nom') -and -not $pB.AskCheck)
Chk 'P4' (($p4 -join ' | ') -ceq 'Cible Seule : T42 True, copie True, question T47 0 | Vide : T42 False, copie False, question T47 1 | Courbes : T42 True, copie True, question T47 0' -and $p4b) "texte qui annonce la copie (T42) affiche si et seulement si la copie est faite : lecteur qui n a qu un lecteur cible, lecteur sans aucune donnee (question T47, aucune copie), lecteur sans courbe apres « Effacer les calibrations » (niveaux gardes) ; T38 seulement avec des courbes, question T70 sans courbe ($($p4 -join ' | '))"

# P5 (12.11 rc4, R1) : jeu fictif, plusieurs lecteurs sur une connexion ; detail des courbes ; « Voir la courbe » sans
# changement du bandeau ; chaque geste par la nouvelle interface (fenetres repondues par les bouchons)
Reset-LbWorld 'p5'
[void](Add-LbDrive 'Atelier PC' 'A'); [void](Add-LbDrive 'Atelier PC n°2' 'A'); [void](Add-LbDrive 'Amiga 500' '0')
Set-DriveCurve 'Atelier PC' 'std' (New-Cv 'Atelier PC' 'std' $null '03/10/2026 21:40' '0=20:40=60')
Set-DriveCurve 'Atelier PC' 'std_h0' (New-Cv 'Atelier PC' 'std' 0 '04/10/2026 18:02' '0=21:40=61')
$cvL = New-Cv 'Atelier PC' 'long' 1 '04/10/2026 19:15' '0=30:40=70'; $cvL.Converged = $false
Set-DriveCurve 'Atelier PC' 'long_h1' $cvL
Set-DriveCurve 'Atelier PC>Amiga 500' 'std_h0' (New-Cv 'Atelier PC' 'std' 0 '05/10/2026 10:12' '0=25:40=65' 'Amiga 500')
Set-DriveCurve 'A' 'std_h1' (New-Cv 'A' 'std' 1 '28/09/2026 20:05' '0=22:40=62')
[void](Set-TargetDrive 'Atelier PC' 'Amiga 500')
Select-LbDrive 'Atelier PC'; Sync-PrecompCurves
$p5 = [ordered]@{}
$cr = Get-DriveCurveRows 'Atelier PC'
$p5.rows = ((@($cr | ForEach-Object { "$($_.Group)/$($_.Other)/$($_.FamText)/$($_.KindText)/$($_.TestText)/$($_.Date)/$($_.Calc)/$($_.Bound)" }) -join ' ; ') -ceq "own//Standard 2 us/commune/test fin/03/10/2026 21:40/v$($script:CalibCalc)/400 ns ; own//Standard 2 us/tête 0/test fin/04/10/2026 18:02/v$($script:CalibCalc)/400 ns ; own//Long track 1,89 us/tête 1/non convergée/04/10/2026 19:15/v$($script:CalibCalc)/400 ns ; out/Amiga 500/Standard 2 us/tête 0/test fin/05/10/2026 10:12/v$($script:CalibCalc)/400 ns")
$crA = Get-DriveCurveRows 'Amiga 500'; $crU = Get-DriveCurveRows 'A'
$p5.inRows = ((@($crA | ForEach-Object { "$($_.Group)/$($_.Other)/$($_.KindText)" }) -join ' ; ') -ceq 'in/Atelier PC/tête 0' -and (@($crU | ForEach-Object { "$($_.Group)/$($_.KindText)" }) -join ' ; ') -ceq 'own/tête 1')
$rr5 = Get-DriveRows
$p5.connRows = ((@($rr5 | Where-Object { $_.Conn -ceq 'A' } | ForEach-Object { $_.Text }) -join ',') -ceq 'Atelier PC,Atelier PC n°2,A (sans nom)' -and (Get-DriveConnGroupText 'A') -ceq 'Connexion A  ·  nappe PC avec twist  ·  2 lecteurs nommés' -and (Get-DriveConnGroupText '0') -ceq 'Connexion 0  ·  nappe droite  ·  1 lecteur nommé' -and (Get-DriveConnGroupText 'B') -ceq 'Connexion B  ·  nappe PC avec twist  ·  aucun lecteur nommé')
$tx5 = Get-DriveDetailTexts (Get-LbRow 'Atelier PC')
$p5.texts = ($tx5.Sub -ceq 'Connexion A (nappe PC avec twist)  ·  lecteur choisi' -and $tx5.Info.StartsWith('Lecteur cible de ses écritures : Amiga 500 (0) (réglé dans la page « Lecteurs »).') -and $tx5.Help.StartsWith('Renommer : '))
$s = New-DrivesDialog
$p5.dlg = ([string](Get-DrivesDialogRow $s).Drive -ceq 'Atelier PC' -and $s.Curves.Items.Count -eq 4 -and $s.Curves.Groups.Count -eq 2 -and "$($s.A.Text)|$($s.B.Text)|$($s.C.Text)" -ceq 'Renommer…|Changer de connexion…|Supprimer…' -and $s.Lv.Items.Count -eq 9)
# Rendu de la rc8 : en-tetes des courbes croisees sans double parenthese (le lecteur se lit deja « nom (connexion) »)
$p5.groups = ([string]$s.Curves.Groups[1].Header -ceq 'Courbes croisées écrites par ce lecteur pour le lecteur cible Amiga 500 (0)')
Update-DrivesDialog $s 'Amiga 500'
$p5.groups = ($p5.groups -and [string]$s.Curves.Groups[0].Header -ceq 'Courbes croisées écrites par le lecteur Atelier PC (A) pour ce lecteur')
$s.Curves.Items[0].Selected = $true
$script:CurveShown.Clear(); $chk0 = [string]$script:DriveChecked
$v5 = Show-DrivesDialogCurve $s
$p5.view = ($v5 -and $script:CurveShown.Count -eq 1 -and @($script:CurveShown[0] | Where-Object { [string]$_.Target -ceq 'Amiga 500' }).Count -ge 1 -and [string]$cmbDrive.Text -ceq 'Atelier PC' -and [string]$script:DriveChecked -ceq $chk0)
# Lecteur sans nom : « Supprimer ses calibrations... » refusee puis confirmee (copie, courbe retiree)
Update-DrivesDialog $s 'A'
$p5.connBtns = ("$($s.A.Text)|$($s.B.Text)" -ceq 'Donner un nom…|Supprimer ses calibrations…' -and $s.B.Enabled)
$script:Asks.Clear(); $script:AskAnswer = 'close'; $nb5 = Get-LbBaks
$rP0 = Invoke-DrivesDialogGesture $s 'purge'
$script:AskAnswer = 'go'
$rP = Invoke-DrivesDialogGesture $s 'purge'
$p5.purge = (-not $rP0.Ok -and $rP.Ok -and $script:Asks.Count -eq 2 -and [string]$script:Asks[1].Level -ceq 'danger' -and [string]$script:Asks[1].Check -ceq 'Les calibrations de « A (sans nom) » ne serviront plus' -and -not (Get-DriveCurve 'A' 'std_h1') -and (Get-DriveCurve 'Atelier PC' 'std') -and (Get-LbBaks) -eq $nb5 + 1 -and $rP.Text -ceq 'Calibrations de « A (sans nom) » supprimées : 1 courbe(s) retirée(s).' -and [string](Get-DrivesDialogRow $s).Drive -ceq 'A' -and -not $s.B.Enabled)
# Renommer, changer de connexion, supprimer (lecteur sans donnee : question simple)
Update-DrivesDialog $s 'Atelier PC n°2'
$script:EditAnswer = @{ Name = 'Atelier PC 2'; Conn = ''; Adopt = $false; Pick = $false }
$rR = Invoke-DrivesDialogGesture $s 'rename'
$script:EditAnswer = @{ Name = ''; Conn = 'B'; Adopt = $false; Pick = $false }
$rM = Invoke-DrivesDialogGesture $s 'move'
$p5.renMove = ($rR.Ok -and $rM.Ok -and [string](Get-DriveConn 'Atelier PC 2') -ceq 'B' -and (Get-LbItems).Contains('Atelier PC 2') -and [string]$cmbDrive.Text -ceq 'Atelier PC' -and [string](Get-DrivesDialogRow $s).Drive -ceq 'Atelier PC 2' -and (Get-DriveConnGroupText 'B').EndsWith('1 lecteur nommé'))
$script:MsgAnswer = 'Yes'
$rD = Invoke-DrivesDialogGesture $s 'delete'
$p5.delete = ($rD.Ok -and -not (Test-DriveRegistered 'Atelier PC 2') -and [string](Get-DrivesDialogRow $s).Drive -ceq 'B')
# Ajouter : « Oui » a la question (courbes sans nom de la connexion 1) : elles deviennent les siennes, sans confirmation
Set-DriveCurve '1' 'std' (New-Cv '1' 'std' $null '06/10/2026 10:00' '0=27:40=67')
$script:Asks.Clear()
$script:EditAnswer = @{ Name = 'Atelier 1'; Conn = '1'; Adopt = $true; Pick = $false }
$rY = Invoke-DrivesDialogGesture $s 'add'
$p5.addYes = ($rY.Ok -and (Get-DriveCurve 'Atelier 1' 'std') -and -not (Get-DriveCurve '1' 'std') -and $script:Asks.Count -eq 0 -and [string]$cmbDrive.Text -ceq 'Atelier PC')
# Ajouter avec « le choisir comme lecteur qui écrit » : lecteur du bandeau, tenu pour confirme
$script:EditAnswer = @{ Name = 'Atelier 5'; Conn = 'A'; Adopt = $false; Pick = $true }
$rK = Invoke-DrivesDialogGesture $s 'add'
$p5.pick = ($rK.Ok -and [string]$cmbDrive.Text -ceq 'Atelier 5' -and [string]$script:DriveChecked -ceq 'Atelier 5' -and @(Get-LbLog 'Lecteur « Atelier 5 » choisi à son ajout.').Count -eq 1 -and [string](Get-DrivesDialogRow $s).Drive -ceq 'Atelier 5')
# Refus pendant une operation : aucune fenetre de geste
$nE = $script:EditCalls.Count
$script:Cal = @{ Mode = 'fine' }
$rB = Invoke-DrivesDialogGesture $s 'add'
$script:Cal = $null
$p5.busy = (-not $rB.Ok -and $rB.Error -ceq ((T 'Lecteurs : opération en cours ({0}). Réessayez quand elle est terminée.') -f (T 'calibration')) -and $script:EditCalls.Count -eq $nE -and $s.State.Text -ceq $rB.Error)
Clear-DlgGdi $s.Dlg $s.Gdi; $script:DrvDlg = $null
# Fenetre d un geste (vraie, construite sans etre affichee) : refus affiche, question montree pour une connexion qui a des
# courbes sans nom, « Non » par defaut ; « Donner un nom » : « Oui » preselectionne, connexion imposee
Set-DriveCurve '2' 'std' (New-Cv '2' 'std' $null '07/10/2026 10:00' '0=28:40=68')
$e = New-DriveEditDialog 'add' $null; $script:DeDlg = $e
$e.Name.Text = ''
$c0 = Confirm-DriveEditDialog $e
$e0 = [string]$e.Err.Text
foreach ($rb in $e.Conns) { if ([string]$rb.Tag -ceq '2') { $rb.Checked = $true } }
$e.Name.Text = 'Atelier 2'
$a0 = Get-DriveEditDialogAnswer $e
$e.Yes.Checked = $true
$a1 = Get-DriveEditDialogAnswer $e
$c1 = Confirm-DriveEditDialog $e
$p5.editDlg = (-not $c0 -and $e0 -ceq (T 'Donnez un nom au lecteur.') -and $e.AskOn -and $a0.Conn -ceq '2' -and -not $a0.Adopt -and $a0.Pick -and $a1.Adopt -and $c1 -and $e.Answer.Name -ceq 'Atelier 2' -and $e.Pick.Text.Contains('connexion 2'))
# Rendu de la rc8 : options hautes de leur texte reel : « Non » (une ligne, entiere sur sa largeur moins 22 px) haut d une
# ligne, « Oui » (deux lignes) plus haut, a 4 px dessous, panneau 8 px sous lui ; date et heure de la question insecables
$tfE = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
$hNoTxt = [System.Windows.Forms.TextRenderer]::MeasureText([string]$e.No.Text, $e.No.Font, (New-Object System.Drawing.Size(($e.No.Width - 22), 10000)), $tfE).Height
$hLine = [System.Windows.Forms.TextRenderer]::MeasureText('W', $e.No.Font, (New-Object System.Drawing.Size(($e.No.Width - 22), 10000)), $tfE).Height
$p5.askLayout = ($hNoTxt -eq $hLine -and $e.No.Height -eq (Get-DeOptionHeight 'W' $e.No.Font $e.No.Width) -and $e.Yes.Height -gt $e.No.Height -and $e.Yes.Top -eq $e.No.Bottom + 4 -and
                 $e.Ask.Height -eq $e.Yes.Bottom + 8 -and $e.No.Right -le $e.Ask.ClientSize.Width -and ([string]$e.AskText.Text).Contains('07/10/2026' + [char]0x00A0 + '10:00'))
$script:DeDlg = $null; Clear-DlgGdi $e.Dlg $e.Gdi
$e = New-DriveEditDialog 'name' (Get-LbRow '2')
$en = @($e.Conns | Where-Object { $_.Enabled } | ForEach-Object { [string]$_.Tag })
$p5.nameDlg = ($e.Yes.Checked -and ($en -join ',') -ceq '2' -and $e.AskOn)
Clear-DlgGdi $e.Dlg $e.Gdi
# Relecture rc4 : « Donner un nom » a un lecteur sans nom sans courbe (connexion 3, aucune donnee) : pas de question, et
# c est bien lui qui recoit le nom (adopt), pas une fiche nouvelle a cote
$e = New-DriveEditDialog 'name' (Get-LbRow '3')
$e.Name.Text = 'Atelier 3'
$a3 = Get-DriveEditDialogAnswer $e
$pg3 = Get-DriveGesturePlan 'name' (Get-LbRow '3') $a3
$p5.nameNoAsk = (-not $e.AskOn -and $a3.Adopt -and [string]$pg3.Kind -ceq 'adopt' -and [string]$pg3.From -ceq '3' -and -not $pg3.Error)
Clear-DlgGdi $e.Dlg $e.Gdi
$p5t = (@($p5.Keys | Where-Object { -not $p5[$_] }) -join ', ')
if ($p5t) { $p5t += " [rows A : $((@(Get-DriveRows | Where-Object { $_.Conn -ceq 'A' } | ForEach-Object { $_.Text }) -join ','))] [gA : $(Get-DriveConnGroupText 'A')] [g0 : $(Get-DriveConnGroupText '0')] [view : $v5 / $($script:CurveShown.Count) / $(@($script:CurveShown | ForEach-Object { @($_ | ForEach-Object { [string]$_.Target }) -join '+' }) -join '|')]" }
Chk 'P5' ($p5t -eq '') "rc4 (R1) : lignes par connexion (deux lecteurs nommes et « A (sans nom) » sur A), en-tetes de connexion, detail des courbes d un jeu fictif (propres, croisees dans les deux sens, non convergee), textes du detail, « Voir la courbe » d un autre lecteur sans changer le bandeau, « Supprimer ses calibrations... » (refus puis copie), renommer, changer de connexion, supprimer, ajouter avec « Oui », ajouter et choisir dans le bandeau, refus pendant une operation sans fenetre, fenetre d un geste (refus, question, « Non » par defaut, « Donner un nom ») ; en defaut : $(if ($p5t) { $p5t } else { 'aucun' })"

# ================================================================ G. page « Lecteurs » (12.12 finale, lot D)
'--- G. page « Lecteurs » (12.12 finale, lot D)'
#  G1  etat de la page de meme forme que celui de la fenetre (cles de New-DrivesDialog sauf « Fermer ») ;
#  G2  vraie Show-DrvPage : memes lignes que la fenetre construite au meme moment, ligne du lecteur du bandeau choisie, meme
#      fiche (titre, gestes, courbes) ;
#  G3  listes du haut : elements et choix de la liste du bandeau et de la liste « La disquette sera lue par » ; un choix
#      dans la page est rejoue dans la liste d origine ;
#  G4  etat de la calibration croisee : meme lecteur, courbes croisees presentes, absentes ;
#  G5  disposition (vraie Update-DrvPageLayout) a 836 x 495 et 1 772 x 700 : colonnes sans chevauchement, rien hors de la
#      page, boutons des calibrations sur une ligne ou deux sans chevauchement ;
#  G6  statique : bouton « Lecteurs… » du bandeau et carte de l Accueil vers la page, la page « Ecrire » garde la fenetre.
$script:PgCalls = New-Object System.Collections.Generic.List[string]
function Show-HomeCalib { $script:PgCalls.Add('Show-HomeCalib') }
function Start-CalibBack { $script:PgCalls.Add('Start-CalibBack'); return $false }
$tabDrG = New-Object System.Windows.Forms.TabPage; $tabDrG.AutoScroll = $true; $tabDrG.Size = New-Object System.Drawing.Size(836, 495)
$sD = New-DrivesDialog
$sP = New-DrvPage $tabDrG
Show-DrvPage
$g1miss = @($sD.Keys | Where-Object { $_ -ne 'Close' -and -not $sP.ContainsKey($_) })
Chk 'G1' ($g1miss.Count -eq 0 -and [object]::ReferenceEquals($script:DrvPage, $sP) -and [object]::ReferenceEquals($sP.Dlg, $form)) "etat de la page : cles de la fenetre absentes : $(if ($g1miss.Count) { $g1miss -join ', ' } else { 'aucune' }) ; proprietaire de la fenetre Courbe : la fenetre principale"
$rowsD = (@($sD.Lv.Items | ForEach-Object { "$($_.Text)/$($_.SubItems[1].Text)" }) -join ' ; ')
$rowsP = (@($sP.Lv.Items | ForEach-Object { "$($_.Text)/$($_.SubItems[1].Text)" }) -join ' ; ')
$selP = [string](Get-DrivesDialogRow $sP).Drive
$g2 = ($rowsP -ceq $rowsD -and $sP.Lv.Groups.Count -eq $sD.Lv.Groups.Count -and $selP -ceq [string]$cmbDrive.Text -and [string]$sP.Title.Text -ceq [string]$sD.Title.Text -and "$($sP.A.Text)|$($sP.B.Text)|$($sP.C.Text)" -ceq "$($sD.A.Text)|$($sD.B.Text)|$($sD.C.Text)" -and $sP.Curves.Items.Count -eq $sD.Curves.Items.Count)
Chk 'G2' $g2 "lignes de la page et de la fenetre : $(@($sP.Lv.Items).Count) / $(@($sD.Lv.Items).Count) ; ligne choisie : $selP (bandeau : $($cmbDrive.Text)) ; fiche : « $($sP.Title.Text) », gestes « $($sP.A.Text) | $($sP.B.Text) | $($sP.C.Text) », $($sP.Curves.Items.Count) courbe(s)"
Clear-DlgGdi $sD.Dlg $sD.Gdi
$wItems = (@($sP.Writer.Items | ForEach-Object { [string]$_ }) -join '|'); $bItems = (@($cmbDrive.Items | ForEach-Object { [string]$_ }) -join '|')
$rItems = (@($sP.Reader.Items | ForEach-Object { [string]$_ }) -join '|'); $tItems = (@($cmbWTarget.Items | ForEach-Object { [string]$_ }) -join '|')
$g3a = ($wItems -ceq $bItems -and $sP.Writer.SelectedIndex -eq $cmbDrive.SelectedIndex -and $rItems -ceq $tItems -and $sP.Reader.SelectedIndex -eq $cmbWTarget.SelectedIndex)
$g3b = $true
if ($cmbWTarget.Items.Count -ge 2) {
    $t0 = $cmbWTarget.SelectedIndex; $t1 = $(if ($t0 -eq 0) { 1 } else { 0 })
    $sP.Reader.SelectedIndex = $t1; $g3b = ($cmbWTarget.SelectedIndex -eq $t1)
    $cmbWTarget.SelectedIndex = $t0; Sync-DrvPageCombos; $g3b = ($g3b -and $sP.Reader.SelectedIndex -eq $t0)
}
$sP.Sync = $true; $sP.Writer.SelectedIndex = -1; $sP.Sync = $false; Sync-DrvPageCombos
$g3c = ($sP.Writer.SelectedIndex -eq $cmbDrive.SelectedIndex)
Chk 'G3' ($g3a -and $g3b -and $g3c) "listes du haut : elements et choix de la liste du bandeau ($($sP.Writer.Items.Count)) et de la liste du lecteur cible ($($sP.Reader.Items.Count)) ($g3a) ; choix rejoue dans la liste d origine et repris ($g3b) ; resynchronisation ($g3c)"
$srcG = [string]$cmbDrive.Text
$x0 = Get-DrvCrossState $srcG ''
$x2 = Get-DrvCrossState $srcG 'Lecteur absent'
$tgtG = [string](Get-TargetDrive $srcG)
$x1 = if ($tgtG) { Get-DrvCrossState $srcG $tgtG } else { $null }
$hasCross = ($tgtG -and @(Get-TargetCurves 'std' $true $srcG $tgtG).Count + @(Get-TargetCurves 'long' $true $srcG $tgtG).Count -gt 0)
$g4 = ([string]$x0.Title -ceq 'Lecture par le même lecteur' -and $x0.Ink -ceq 'muted' -and [string]$x2.Title -ceq 'Calibration croisée : à faire' -and $x2.Ink -ceq 'warn' -and ([string]$x2.Sub).Contains('« Calibrer pour Lecteur absent… »'))
if ($x1) { $g4 = ($g4 -and $(if ($hasCross) { [string]$x1.Title -ceq 'Calibration croisée : faite' -and $x1.Ink -ceq 'ok' -and ([string]$x1.Sub).Contains("sont réglées pour être lues par $tgtG.") } else { $x1.Ink -ceq 'warn' })) }
Chk 'G4' $g4 "meme lecteur : « $($x0.Title) » ; lecteur cible $(if ($tgtG) { $tgtG } else { 'aucun' }) : « $(if ($x1) { $x1.Title }) » ; lecteur sans courbe croisee : « $($x2.Title) »"
$g5 = @()
foreach ($sz in @(@(836, 495), @(1772, 700))) {
    $tabDrG.Size = New-Object System.Drawing.Size($sz[0], $sz[1]); Update-DrvPageLayout
    $w = "$($sz[0])x$($sz[1])"
    $right = @($sP.Title, $sP.Sub, $sP.Curves, $sP.Info, $sP.Help, $sP.View, $sP.Calib)
    $left = @($sP.ListTitle, $sP.Lv, $sP.Add, $sP.State, $sP.Gw)
    $maxL = ($left | ForEach-Object { $_.Right } | Measure-Object -Maximum).Maximum
    $minR = ($right | ForEach-Object { $_.Left } | Measure-Object -Minimum).Minimum
    if ($maxL -ge $minR) { $g5 += "$w colonnes" }
    foreach ($c in @($sP.Who) + $left + $right + @($sP.Cross, $sP.Back, $sP.Recal)) { if ($c.Right -gt $tabDrG.ClientSize.Width) { $g5 += "$w $($c.Name) hors de la page" } }
    if ($sP.Cross.Left -lt $sP.Calib.Right -and $sP.Cross.Top -eq $sP.Calib.Top) { $g5 += "$w boutons des calibrations" }
    if ($sP.Back.Top -eq $sP.Cross.Top -and $sP.Back.Left -lt $sP.Cross.Right) { $g5 += "$w calibration precedente" }
    if ($sP.Back.Top -gt $sP.Cross.Top -and $sP.Back.Top -lt $sP.Calib.Bottom) { $g5 += "$w seconde ligne" }
    if ($sP.Recal.Left -lt $sP.CurvesTitle.Left -or $sP.Recal.Right -gt $sP.View.Left) { $g5 += "$w boutons des courbes" }
    foreach ($b in @($sP.A, $sP.B, $sP.C)) { if ($b.Right -gt $sP.Curves.Right) { $g5 += "$w geste $($b.Text) hors de la colonne" } }
    if (($sP.B.Top -eq $sP.A.Top -and $sP.B.Left -lt $sP.A.Right) -or ($sP.C.Top -eq $sP.B.Top -and $sP.C.Left -lt $sP.B.Right) -or $sP.View.Top -lt [math]::Max($sP.B.Bottom, $sP.C.Bottom)) { $g5 += "$w gestes" }
    if ($sP.Writer.Right -gt $sP.CrossTitle.Left -or $sP.Reader.Right -gt $sP.CrossTitle.Left) { $g5 += "$w listes du haut sur l etat" }
    if ($sP.Info.Height -le 0 -or $sP.Help.Height -le 0 -or $sP.Help.Top -lt $sP.Info.Bottom -or $sP.Calib.Top -lt $sP.Help.Bottom) { $g5 += "$w fiche" }
    if ($sP.GwTools.Right -gt $sP.Gw.Width -or $sP.GwTest.Right -gt $sP.Gw.Width -or $sP.Gw.Height -lt $sP.GwTools.Bottom + 4) { $g5 += "$w carte Greaseweazle" }
}
# Etape 12s : page de la fenetre minimale (964 x 620 : 783 px a cote de la barre verticale) : rien hors de la page, listes du haut
# et liste des lecteurs un peu moins larges, etat de la calibration croisee et fiche aussi larges qu avant ; a 822 px : comme avant
$g5w = @{}
foreach ($x5 in 783, 822) {
    $tabDrG.Size = New-Object System.Drawing.Size($x5, 495); $tabDrG.AutoScroll = $false; Update-DrvPageLayout; $w = "$x5 px"; $g5w[$x5] = @($sP.CrossSub.Width, $sP.Curves.Width, $sP.Lv.Width, $sP.Writer.Width)
    foreach ($c in @($sP.Who, $sP.ListTitle, $sP.Lv, $sP.Add, $sP.State, $sP.Gw, $sP.Title, $sP.Sub, $sP.Curves, $sP.Info, $sP.Help, $sP.View, $sP.Recal, $sP.A, $sP.B, $sP.C, $sP.Calib, $sP.Cross, $sP.Back)) { if ($c.Right -gt $x5) { $g5 += "$w $($c.Name) hors de la page ($($c.Right))" } }
    if ($sP.CrossSub.Right -gt $sP.Who.Width -or $sP.Writer.Right -gt $sP.CrossTitle.Left -or $sP.Lv.Right -ge $sP.Curves.Left -or $sP.Lv.Width -lt 300 -or $sP.Curves.Width -lt (Get-DrvPageSheetMinWidth $sP)) { $g5 += "$w places" }
}
if ($g5w[783][0] -ne $g5w[822][0] -or $g5w[822][3] -ne 250 -or $g5w[822][0] -ne 278) { $g5 += "largeurs $($g5w[783] -join '/') puis $($g5w[822] -join '/')" }
$tabDrG.AutoScroll = $true
Chk 'G5' ($g5.Count -eq 0) "disposition (vraie Update-DrvPageLayout) a 836 x 495, 1 772 x 700, 783 et 822 px : $(if ($g5.Count) { $g5 -join ' ; ' } else { 'colonnes separees, rien hors de la page, boutons sans chevauchement' })"
# G11 (12.15 rc2, D8-n) : fiche de la page « Lecteurs » sans « (regle dans la page « Lecteurs ») », puisqu elle est cette
# page (vraies Get-DriveDetailTexts -OnPage et Set-DrivesDialogDetail par Update-DrivesDialog, ligne du lecteur choisie :
# Show-DrvPage garde la ligne choisie avant) ; la fenetre « Lecteurs » garde la parenthese ; anglais
Select-LbDrive 'Atelier PC'; Show-DrvPage; Update-DrivesDialog $sP 'Atelier PC'
$g8p = Get-DriveDetailTexts (Get-LbRow 'Atelier PC') -OnPage; $g8d = Get-DriveDetailTexts (Get-LbRow 'Atelier PC')
$script:Lang = 'en'; $g8e = Get-DriveDetailTexts (Get-LbRow 'Atelier PC') -OnPage; $script:Lang = 'fr'
$g8i = [string]$sP.Info.Text
Chk 'G11' ($g8p.Info.StartsWith('Lecteur cible de ses écritures : Amiga 500 (0).') -and -not $g8p.Info.Contains('réglé dans la page') -and
          $g8d.Info.StartsWith('Lecteur cible de ses écritures : Amiga 500 (0) (réglé dans la page « Lecteurs »).') -and $g8e.Info.StartsWith('Target drive of its writes: Amiga 500 (0).') -and
          $g8i.Contains('Lecteur cible de ses écritures : Amiga 500 (0).') -and -not $g8i.Contains('réglé dans la page')) "page : « $(($g8p.Info -split "`n")[0]) » ; fenetre : « $(($g8d.Info -split "`n")[0]) » ; anglais : « $(($g8e.Info -split "`n")[0]) » ; fiche affichee : « $(($g8i -split "`n")[0]) »"
# G12 (12.15 rc2, D8-o) : liste des lecteurs de la page assez large pour les en-tetes de connexion (six connexions, 0, 1
# et 12 lecteurs nommes, police de la liste : en-tetes de groupe sans gras) et pour la colonne des calibrations
# (« 12 courbe(s), dont 3 croisee(s) ») a cote de la colonne des noms (largeur du nom le plus large admis, en gras, 190 px
# au plus, comme Update-DrvPageLayout), en francais et en anglais (vraie Get-DrvPageListWidth) ; de 300 a 400 px.
# Vraie Update-DrvPageLayout : la fiche garde sa largeur minimale (vraie Get-DrvPageSheetMinWidth : colonne « Famille »
# des courbes au nom de famille le plus large) ; a 1 000 x 700, liste a sa largeur voulue, en-tetes, colonne des
# calibrations et colonne « Famille » des courbes du lecteur choisi affiches entiers ; a 836 x 495 (page la plus etroite),
# colonne « Famille » entiere, liste entre 300 px et sa largeur voulue, egale a la place laissee par la fiche (le manque
# des en-tetes y est dit dans le detail). 300 px fixes avant : en-tetes et colonne des calibrations coupes (rendu 12.14)
$g9 = @(); $g9w = @()
$sbW = [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg
    $wl = Get-DrvPageListWidth $form.Font $sP.Bold; $g9w += "$lg $wl px"
    if ($wl -lt 300 -or $wl -gt 400) { $g9 += "$lg largeur $wl" }
    foreach ($c in @($script:SettingDefs['drive'].Codes)) {
        foreach ($nt in @((T 'aucun lecteur nommé'), (T '1 lecteur nommé'), ((T '{0} lecteurs nommés') -f '12'))) {
            $hd = ((T 'Connexion {0}') -f $c) + '  ·  ' + (Get-DriveCableText $c) + '  ·  ' + $nt
            if ([System.Windows.Forms.TextRenderer]::MeasureText($hd, $sP.Lv.Font).Width + 16 + 4 + $sbW -gt $wl) { $g9 += "$lg en-tete « $hd »" }
        }
    }
    $calT = (T '{0} courbe(s), dont {1} croisée(s)') -f '12', '3'
    $c0n = [math]::Min(190, [System.Windows.Forms.TextRenderer]::MeasureText((Get-DriveWidestName $sP.Bold), $sP.Bold).Width + 8)
    if ($c0n + [System.Windows.Forms.TextRenderer]::MeasureText($calT, $sP.Lv.Font).Width + 12 + 4 + $sbW -gt $wl) { $g9 += "$lg calibrations « $calT » (noms $c0n px)" }
}
$script:Lang = 'fr'
$wNeed = Get-DrvPageListWidth $form.Font $sP.Bold; $g9d = @()
# Cloture de l etape 1 : page de la taille par defaut de la fenetre (client 1 000 px moins le rail de 148 px : 852 px) et
# page la plus etroite (836 px) : en-tetes de connexion jamais coupes (rendus sans la nappe, dite dans la fiche, quand la
# liste est sous sa largeur voulue) ; a 1 000 px, en-tetes entiers avec la nappe. rc2 avant cloture : coupes de 46 px
$g9h = @()
foreach ($sz in @(@(1000, 700), @(852, 660), @(836, 495))) {
    $tabDrG.Size = New-Object System.Drawing.Size($sz[0], $sz[1]); Update-DrvPageLayout
    $w = "$($sz[0])x$($sz[1])"; $wide = ($sz[0] -eq 1000)
    foreach ($gr in @($sP.Lv.Groups)) {
        $gh = [string]$gr.Header; $gc = ([string]$gr.Name).Substring(1)
        if ($gc -and -not $gh.StartsWith(((T 'Connexion {0}') -f $gc) + '  ·  ')) { $g9 += "$w en-tete « $gh »" }
        if ($gc -and $wide -and -not $gh.Contains((Get-DriveCableText $gc))) { $g9 += "$w en-tete sans la nappe « $gh »" }
        if ($gc -and $gh -cne (Get-DriveConnGroupText $gc) -and $gh -cne (((T 'Connexion {0}') -f $gc) + '  ·  ' + ((Get-DriveConnGroupText $gc) -split '  ·  ')[2])) { $g9 += "$w en-tete inattendu « $gh »" }
        $g9h += "$w « $gh »"
    }
    $short = 0
    foreach ($gr in @($sP.Lv.Groups)) { $short = [math]::Max($short, [System.Windows.Forms.TextRenderer]::MeasureText([string]$gr.Header, $sP.Lv.Font).Width + 16 - ($sP.Lv.Width - 4 - $sbW)) }
    foreach ($it in @($sP.Lv.Items)) { $short = [math]::Max($short, [System.Windows.Forms.TextRenderer]::MeasureText([string]$it.SubItems[1].Text, $sP.Lv.Font).Width + 12 - $sP.Lv.Columns[1].Width) }
    $nf = 0
    foreach ($it in @($sP.Curves.Items)) { $nf++; if ([System.Windows.Forms.TextRenderer]::MeasureText([string]$it.Text, $sP.Curves.Font).Width + 8 -gt $sP.Curves.Columns[0].Width) { $g9 += "$w famille affichee « $($it.Text) »" } }
    if ($nf -eq 0) { $g9 += "$w aucune courbe affichee pour le lecteur choisi" }
    $sm = Get-DrvPageSheetMinWidth $sP
    if ($sP.Curves.Width -lt $sm) { $g9 += "$w fiche de $($sP.Curves.Width) px sous son minimum $sm px" }
    if ($sP.Lv.Width -lt 300 -or $sP.Lv.Width -gt $wNeed) { $g9 += "$w liste de $($sP.Lv.Width) px" }
    if ($wide -and ($sP.Lv.Width -ne $wNeed -or $short -gt 0)) { $g9 += "$w liste de $($sP.Lv.Width) px (voulue $wNeed), textes coupes de $short px" }
    if (-not $wide -and $short -gt 0) { $g9 += "$w textes de la liste coupes de $short px" }
    if (-not $wide -and $sP.Lv.Width -lt $wNeed -and $sP.Lv.Width -gt 300 -and $sP.Curves.Width -ne $sm) { $g9 += "$w liste de $($sP.Lv.Width) px sans etre a la place laissee par la fiche" }
    $g9d += "$w : liste $($sP.Lv.Width) px (colonnes $($sP.Lv.Columns[0].Width) + $($sP.Lv.Columns[1].Width)), textes de la liste coupes de $([math]::Max(0, $short)) px, fiche $($sP.Curves.Width) px (minimum $sm), « Famille » $($sP.Curves.Columns[0].Width) px, $nf courbe(s)"
}
$tabDrG.Size = New-Object System.Drawing.Size(836, 495); Update-DrvPageLayout
Chk 'G12' ($g9.Count -eq 0) "largeur voulue de la liste : $($g9w -join ', ') ; $($g9d -join ' ; ') ; en-tetes : $($g9h -join ' ; ') ; ecarts : $(if ($g9.Count) { $g9 -join ' ; ' } else { 'aucun' })"
# G13 (12.15 rc2, etape 7, rendu hors ecran) : titre « Ses calibrations » entier a cote de « Annuler le recalage… » et
# « Voir la courbe » (vraies Update-DrvPageLayout et Get-DrvPageSheetMinWidth), page de la taille par defaut de la
# fenetre (852 px), de la fenetre minimale (836 px : W 820) et grande (1 000 px), francais et anglais (texte du titre
# remplace par son entree anglaise) ; titre seul sur sa ligne et boutons dessous quand ils ne tiennent pas a cote, sans
# chevauchement ni empietement sur le tableau ; liste a 300 px au moins (G12 : sa largeur ne change pas). rc2 avant
# l etape 7 : « Ses calibrati » (101 px pour 80) aux deux premieres tailles
$g13 = @(); $g13d = @()
$ctSave = [string]$sP.CurvesTitle.Text
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg; $sP.CurvesTitle.Text = (T 'Ses calibrations')
    foreach ($sz in @(@(852, 660), @(836, 495), @(1000, 700))) {
        $tabDrG.Size = New-Object System.Drawing.Size($sz[0], $sz[1]); Update-DrvPageLayout
        $need = [System.Windows.Forms.TextRenderer]::MeasureText([string]$sP.CurvesTitle.Text, $sP.CurvesTitle.Font).Width
        $w = "$lg $($sz[0])x$($sz[1])"
        if ($need -gt $sP.CurvesTitle.Width) { $g13 += "$w titre $need px pour $($sP.CurvesTitle.Width)" }
        if (($sP.CurvesTitle.Bottom -gt $sP.Recal.Top -and $sP.CurvesTitle.Right -gt $sP.Recal.Left) -or $sP.Recal.Right -gt $sP.View.Left -or $sP.View.Right -gt $sP.Curves.Right -or $sP.Recal.Bottom -gt $sP.Curves.Top) { $g13 += "$w boutons" }
        if ($sP.Recal.Top -gt $sP.CurvesTitle.Top) { $g13d += "$w : boutons sous le titre" }
        if ($sP.Lv.Width -lt 300) { $g13 += "$w liste de $($sP.Lv.Width) px" }
        $g13d += "$w : titre $need/$($sP.CurvesTitle.Width) px, liste $($sP.Lv.Width) px"
    }
}
$script:Lang = 'fr'; $sP.CurvesTitle.Text = $ctSave
$tabDrG.Size = New-Object System.Drawing.Size(836, 495); Update-DrvPageLayout
Chk 'G13' ($g13.Count -eq 0) "$($g13d -join ' ; ') ; ecarts : $(if ($g13.Count) { $g13 -join ' ; ' } else { 'aucun' })"
$sb510 = [string]@((Get-LbAst (Get-LbModule $mods '510')).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$btnDrivesTop.Add_Click(') })[0].Extent.Text
$sb522 = [string]@((Get-LbAst (Get-LbModule $mods '522')).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$btnWrDrives.Add_Click(') })[0].Extent.Text
$sb540 = [string]@((Get-LbAst (Get-LbModule $mods '540')).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith('$cardDrives ') })[0].Extent.Text
$pg540 = @((Get-LbAst (Get-LbModule $mods '540')).EndBlock.Statements | Where-Object { $_.Extent.Text -ceq '$drvPage = New-DrvPage $tabDr' }).Count
Chk 'G6' ($sb510.Contains("Show-NavPage 'Drives' -Entry") -and -not $sb510.Contains('Show-DrivesDialog') -and $sb540.Contains("{ Show-NavPage 'Drives' -Entry }") -and $sb522.Contains('Show-DrivesDialog') -and $pg540 -eq 1) "bouton « Lecteurs… » du bandeau et carte de l Accueil : page « Lecteurs » ; bouton de la page « Ecrire » : fenetre ; page construite par New-DrvPage ($pg540)"
# G7 (relecture finale) : pendant une operation (Get-AppBusy), les listes du haut sont inactives et un choix y est refuse :
# le lecteur du bandeau et le lecteur cible ne changent pas, la liste de la page revient sur eux ; zone des pages
# reactivee et verrou du lecteur leve : page a jour (gestionnaires de 540)
$tabDrG.Size = New-Object System.Drawing.Size(836, 495); Show-DrvPage
$b0 = $cmbDrive.SelectedIndex; $t0 = $cmbWTarget.SelectedIndex
$script:Cal = @{ Mode = 'calib' }
Sync-DrvPageCombos
$g7a = (-not $sP.Writer.Enabled -and -not $sP.Reader.Enabled)
$other = @(0..([math]::Max(0, $cmbDrive.Items.Count - 1)) | Where-Object { $_ -ne $b0 })
if ($other.Count) { $sP.Writer.Enabled = $true; $sP.Writer.SelectedIndex = $other[0] }
$tOther = @(0..([math]::Max(0, $cmbWTarget.Items.Count - 1)) | Where-Object { $_ -ne $t0 })
if ($tOther.Count) { $sP.Reader.Enabled = $true; $sP.Reader.SelectedIndex = $tOther[0] }
$g7b = ($cmbDrive.SelectedIndex -eq $b0 -and $cmbWTarget.SelectedIndex -eq $t0 -and $sP.Writer.SelectedIndex -eq $b0 -and $sP.Reader.SelectedIndex -eq $t0)
$script:Cal = $null
Sync-DrvPageCombos
$g7c = ($sP.Writer.Enabled -eq $cmbDrive.Enabled)
$st540g = @((Get-LbAst (Get-LbModule $mods '540')).EndBlock.Statements | ForEach-Object { $_.Extent.Text })
$g7d = (@($st540g | Where-Object { $_ -ceq '$tabs.Add_EnabledChanged({ if ($tabs.Enabled -and $tabs.SelectedTab -eq $tabDr) { Show-DrvPage } })' -or $_ -ceq '$cmbDrive.Add_EnabledChanged({ if ($tabs.SelectedTab -eq $tabDr) { Show-DrvPage } })' }).Count -eq 2)
# G8 (pastille « materiel », 12.12 finale) : textes (vraie Get-HwChipModel : gw.exe, lecteur qui ecrit, lecteur qui lira,
# port), place a deux largeurs du bandeau (vraie Set-HwChipLayout : « Changer » au bord droit, pastille a sa gauche, « Aide »
# a gauche de la pastille, jamais sur le titre), dessin sans erreur, redessin quand un texte change seulement
$script:HwGwFound = $true
$hwP = New-Object System.Windows.Forms.Panel; $hwH = New-Object System.Windows.Forms.Button; $hwH.Size = New-Object System.Drawing.Size(64, 32)
$hwC = New-Object System.Windows.Forms.Button; $hwC.Size = New-Object System.Drawing.Size(96, 32)
$script:HwChip = @{ Panel = $hwP; Help = $hwH; Change = $hwC; Font = (New-Object System.Drawing.Font('Segoe UI', 9)); Model = $null; Sig = ''; W = @(0, 0, 0); Pad = 12; Gap = 16; Dot = 14; Left = 325 }
$wPt0 = $pnlTop.Width
Update-HwChip -Force
$m8 = $script:HwChip.Model; $tg8 = [string](Get-TargetDrive ([string]$cmbDrive.Text))
$g8a = ($m8.Gw -ceq 'gw.exe prêt' -and $m8.Writer -ceq ('Écrit : ' + (Get-DriveLabel ([string]$cmbDrive.Text))) -and $m8.Reader -ceq $(if ($tg8) { 'Lu par : ' + (Get-DriveLabel $tg8) } else { 'Lu par : le même lecteur' }) -and ([string]$m8.Tip).Contains('Cliquez pour changer'))
$g8b = @()
foreach ($wB in 1000, 1914) {
    $pnlTop.Width = $wB; Set-HwChipLayout
    $W8 = [int]$pnlTop.ClientSize.Width; $k8 = $script:HwChip
    $nat = 2 * $k8.Pad + $k8.W[0] + 2 * $k8.Gap + $k8.W[1] + $k8.W[2]
    if ($k8.Change.Right -ne $W8 - 14 -or $k8.Panel.Right -ne $k8.Change.Left - 10 -or $k8.Help.Right -ne $k8.Panel.Left - 10 -or $k8.Help.Left -lt 325 -or $k8.Panel.Width -gt $nat) { $g8b += "$wB px" }
}
$pnlTop.Width = $wPt0; Set-HwChipLayout
$bmp8 = New-Object System.Drawing.Bitmap([math]::Max(1, $hwP.Width), 32); $gr8 = [System.Drawing.Graphics]::FromImage($bmp8)
$g8c = $true; try { Draw-HwChip $gr8 } catch { $g8c = $false }; $gr8.Dispose(); $bmp8.Dispose()
$sig0 = [string]$script:HwChip.Sig; Update-HwChip; $g8d = ([string]$script:HwChip.Sig -ceq $sig0)
$dev0 = [string]$txtDev.Text; $txtDev.Text = 'COM9'; Update-HwChip; $g8e = ([string]$script:HwChip.Model.Port -ceq 'COM9' -and [string]$script:HwChip.Sig -cne $sig0); $txtDev.Text = $dev0; Update-HwChip
Chk 'G8' ($g8a -and $g8b.Count -eq 0 -and $g8c -and $g8d -and $g8e) "pastille : textes ($g8a) ; place a 1 000 et 1 914 px : $(if ($g8b.Count) { 'ecarts ' + ($g8b -join ', ') } else { 'Changer au bord, pastille, Aide hors du titre' }) ; dessin ($g8c) ; rien a redessiner sans changement ($g8d) ; port change : redessin ($g8e)"
$script:HwChip = $null
# G9 : un choix fait a la main dans la liste deroulee « Lecteur qui ecrit » vaut confirmation du lecteur branche (la liste
# du bandeau, qui le faisait, est masquee) ; un choix par le code, non
$script:DrvPage = $sP; Sync-DrvPageCombos
$i9 = $cmbDrive.SelectedIndex; $chk9 = [string]$script:DriveChecked
$o9 = @(0..([math]::Max(0, $cmbDrive.Items.Count - 1)) | Where-Object { $_ -ne $i9 })
$g9 = $true
if ($o9.Count) {
    $sP.HandPick = $true; $sP.Writer.SelectedIndex = $o9[0]
    $g9 = ([string]$script:DriveChecked -ceq [string]$cmbDrive.Text -and $cmbDrive.SelectedIndex -eq $o9[0] -and -not $sP.HandPick)
    $sP.HandPick = $false; $sP.Writer.SelectedIndex = $i9
    $g9 = ($g9 -and ([string]$script:DriveChecked -cne [string]$cmbDrive.Text -or [string]$script:DriveChecked -ceq ''))
}
$script:DriveChecked = $chk9
Chk 'G9' $g9 "choix a la main dans la liste « Lecteur qui ecrit » de la page : lecteur confirme ; retour par le code : confirmation due"
# G10 : statique : pastille construite apres le bandeau (510), redessinee par le minuteur (600), controles d avant masques,
# port en miroir dans la carte Greaseweazle (540)
$st510g = @((Get-LbAst (Get-LbModule $mods '510')).EndBlock.Statements | ForEach-Object { $_.Extent.Text })
$iB = [array]::IndexOf($st510g, @($st510g | Where-Object { $_.StartsWith('$script:DriveBanner = $null') })[0])
$nhw = (New-Object System.Collections.Generic.List[string]); foreach ($x in $st510g) { [void]$nhw.Add($x) }
$t600 = [System.IO.File]::ReadAllText((Get-LbModule $mods '600'), [System.Text.Encoding]::UTF8)
$fHw = [string](Get-LbFnAst $mods '149' 'New-HwChip').Extent.Text
$fPg = [string](Get-LbFnAst $mods '149' 'New-DrvPage').Extent.Text
$g10 = ($fPg.Contains('foreach ($cb in @($cW, $cR)) { $cb.Add_MouseWheel({ if (-not $this.DroppedDown') -and $iB -ge 0 -and $nhw[$iB + 1] -ceq 'New-HwChip' -and [regex]::Matches($t600, '(?m)^\s+Update-HwChip\b').Count -eq 1 -and $fHw.Contains('foreach ($o in @($lblGwStatus, $lblDrive, $cmbDrive, $lblCom, $txtDev, $chkTime, $chkExpert, $btnHelpTop, $btnDrivesTop)) { if ($o) { $o.Visible = $false } }') -and @($st540g | Where-Object { $_.StartsWith('$txtDrCom.Add_TextChanged(') -or $_.StartsWith('$txtDev.Add_TextChanged(') }).Count -eq 2)
Chk 'G10' $g10 "pastille construite juste apres le bandeau, redessinee par le minuteur, liste du lecteur, port, Chrono, Mode expert, Lecteurs… et Aide d avant masques, port en miroir dans la page « Lecteurs »"
Chk 'G7' ($g7a -and $g7b -and $g7c -and $g7d) "operation en cours : listes du haut inactives ($g7a), choix refuses, lecteur du bandeau et lecteur cible inchanges ($g7b) ; au repos : liste active comme celle du bandeau ($g7c) ; page a jour a la fin d une operation et au verrou leve ($g7d)"
$script:DrvPage = $null

# ================================================================ Y. textes completes pour un lecteur enregistre
'--- Y. textes completes : un lecteur enregistre en jeu, sinon ceux de la 12.10'
$fW = Get-LbFnAst $mods '140' 'Update-WLevelUi'
$stW = @($fW.Body.EndBlock.Statements | Where-Object { $_ -is $tAsg -and $_.Left.Extent.Text -eq '$chkWLevel.Text' })[0]
$genY = Join-Path $here 'gen-case-mesure.ps1'
Write-LbGen $genY @("function Get-LbLevelText(`$quick, `$ta, `$tw, `$lk, `$lm, `$full) {`r`n    `$chkWLevel = [pscustomobject]@{ Text = '' }`r`n    " + $stW.Extent.Text + "`r`n    return `$chkWLevel.Text`r`n}")
. $genY
Reset-LbWorld 'y'
$y1a = Get-LbLevelText $true $true @{ Tgt = '0'; Src = 'A' } '' 'content' $false
Set-LbTwoOnA
$y1b = Get-LbLevelText $true $true @{ Tgt = '0'; Src = 'Sony MPF920' } '' 'content' $false
$y1c = Get-LbLevelText $true $true @{ Tgt = '0'; Src = 'A' } '' 'content' $false
$y1d = Get-LbLevelText $true $true @{ Tgt = 'TEAC FD-235HF'; Src = 'B' } '' 'content' $false
Chk 'Y1' ($y1a -ceq ((T "Mesurer la disquette avant l'écriture : toujours en « Test rapide », sauf pour le lecteur cible {0} (sans courbe du lecteur {1})") -f '0', 'A') -and $y1c -ceq $y1a -and $y1b -ceq "Mesurer la disquette avant l'écriture : toujours en « Test rapide », sauf pour un lecteur cible" -and $y1d -ceq $y1b -and (W $y1b) -lt (W ((T "Mesurer la disquette avant l'écriture : toujours en « Test rapide », sauf pour le lecteur cible {0} (sans courbe du lecteur {1})") -f $wide, $wide2))) "case de la mesure (affectation reelle d Update-WLevelUi) : texte de la 12.10 sans lecteur enregistre en jeu (« $y1a »), texte court T64 quand le lecteur qui ecrit ou le lecteur cible est enregistre"
$fR = Get-LbFnAst $mods '250' 'Show-CalibReview'
$stR = @($fR.Body.EndBlock.Statements | Where-Object { $_ -is $tAsg -and $_.Left.Extent.Text -eq '$head' -and $_.Operator -eq 'Equals' })[0]
$genR = Join-Path $here 'gen-decision.ps1'
Write-LbGen $genR @("function Get-LbReviewHead(`$cal, [bool]`$toWrite, [bool]`$lvl, [bool]`$infoWin, `$lvl2, [bool]`$noFields) {`r`n    `$tgtR = ''`r`n    " + $stR.Extent.Text + "`r`n    return `$head`r`n}")
. $genR
$y2a = Get-LbReviewHead @{ Mode = 'fine'; Drive = 'A'; DiskOnly = $false } $false $false $false $null $false
$y2b = Get-LbReviewHead @{ Mode = 'fine'; Drive = 'Sony MPF920'; DiskOnly = $false } $false $false $false $null $false
$y2c = Invoke-En { Get-LbReviewHead @{ Mode = 'fine'; Drive = 'Sony MPF920'; DiskOnly = $false } $false $false $false $null $false }
Chk 'Y2' ($y2a -ceq "Conserver la courbe : elle est enregistrée et appliquée aux prochaines écritures.`nAbandonner la courbe : la calibration précédente est rétablie." -and $y2b -ceq "Conserver la courbe : elle est enregistrée pour le lecteur Sony MPF920 et appliquée à ses prochaines écritures.`nAbandonner la courbe : la calibration précédente est rétablie." -and $y2c -ceq "Keep the curve: it is saved for drive Sony MPF920 and applied to its next writes.`nDiscard the curve: the previous calibration is restored.") "fenetre de decision (affectation reelle de `$head, Show-CalibReview) : texte de la 12.10 pour A, texte T65 qui nomme le lecteur enregistre (francais et anglais)"
# Y2b (relecture du lot) : calibration suivie de l ecriture de l image : texte de la 12.10, sans le nom du lecteur (l entree
# du CHANGELOG le dit : D12)
$y2d = Get-LbReviewHead @{ Mode = 'fine'; Drive = 'Sony MPF920'; DiskOnly = $false } $true $false $false $null $false
$y2e = Get-LbReviewHead @{ Mode = 'fine'; Drive = 'A'; DiskOnly = $false } $true $false $false $null $false
Chk 'Y2b' ($y2d -ceq $y2e -and -not $y2d.Contains('Sony') -and $y2d.StartsWith("Écrire l'image : la courbe est conservée")) "fenetre de decision d une calibration suivie de l ecriture de l image : meme texte pour un lecteur enregistre que pour A, sans son nom (« $(($y2d -split "`n")[0]) »)"
Reset-LbWorld 'y3'
$script:CalCoarse = @(0, 1, 2); $script:CalMaxVerify = 2; $script:CalMaxRetest = 2
$y3a = Invoke-LbCross 'B'
Chk 'Y3' ($y3a.Targets -ceq 'B,0,1,2,3' -and $y3a.Info -ceq (T "Aucune image calibrable dans l'onglet Écriture : 80 cylindres, à la densité de la famille choisie.") -and $script:Asks.Count -eq 0) "registre vide : cibles de la calibration croisee et texte de la fenetre de choix de la 12.10 ($($y3a.Targets)), aucune confirmation ; avec des lecteurs enregistres : K4 (texte T67)"
Reset-LbWorld 'y4'
$lblWCal.Text = ''
$script:Cal = @{ Hold = $true; Drive = 'A' }; Update-CalibProgress; $y4a = [string]$lblWCal.Text
$script:Cal = @{ SwapHold = @{ From = 'A'; To = '0' } }; Update-CalibProgress; $y4b = [string]$lblWCal.Text
$script:Cal = $null; Update-RsDrive; $y4c = [string]$lblRsDrive.Text
Set-LbTwoOnA; Select-LbDrive 'Sony MPF920'
$script:Cal = @{ Hold = $true; Drive = 'Sony MPF920' }; Update-CalibProgress; $y4d = [string]$lblWCal.Text
$script:Cal = @{ SwapHold = @{ From = 'Sony MPF920'; To = '0' } }; Update-CalibProgress; $y4e = [string]$lblWCal.Text
$script:Cal = @{ SwapHold = @{ From = 'A'; To = '0' } }; Update-CalibProgress; $y4f = [string]$lblWCal.Text
$script:Cal = $null; $y4g = [string]$lblRsDrive.Text
Select-LbDrive '0'; $y4h = [string]$lblRsDrive.Text
Chk 'Y4' ($y4a -ceq 'Calibration en attente : décision sur le contrôle de surface (lecteur A).' -and $y4b -ceq 'Calibration croisée : déplacez la disquette du lecteur A vers le lecteur 0' -and $y4c -ceq 'A  (lecteur choisi, page « Lecteurs »)' -and $y4d -ceq 'Sony MPF920 : contrôle de surface, décision demandée' -and $y4e -ceq 'Sony MPF920 → 0 : déplacez la disquette' -and $y4f -ceq $y4b -and $y4g -ceq 'Sony MPF920 (A)  (lecteur choisi)' -and $y4h -ceq '0  (lecteur choisi, page « Lecteurs »)') "ligne d etat (Update-CalibProgress reelle) et libelle de la restauration (Update-RsDrive reelle) : textes de la 12.10 sans lecteur enregistre en jeu ; textes courts T73, T72 et T74, nom en tete, avec un lecteur enregistre ; le libelle de la restauration suit le lecteur du bandeau sur une meme connexion ($y4g)"

# ================================================================ I. statique
'--- I. statique'
$modFiles = @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Sort-Object Name)
function Get-LbOwner($node) { $p = $node.Parent; while ($p) { if ($p -is $tFn) { return [string]$p.Name }; $p = $p.Parent }; return '' }
# I2 : les trois fonctions qui creent $script:Cal, celle qui cree $script:Restore et Start-ImageWrite appellent
# Confirm-DriveIdentity avant ; aucune autre fonction ne cree ces etats
$creators = @{}
foreach ($f in $modFiles) {
    foreach ($a in (Get-LbAst $f.FullName).FindAll({ param($x) $x -is $tAsg -and @('$script:Cal', '$script:Restore') -contains $x.Left.Extent.Text -and $x.Right.Extent.Text.StartsWith('@{') }, $true)) {
        $creators["$(Get-LbOwner $a)"] = $a
    }
}
$i2 = @()
$i2Want = @('Start-ContentMeasure', 'Start-ImageWrite', 'Start-LevelCalib', 'Start-PrecompCalib', 'Start-Restore')
$i2Found = @(@($creators.Keys) + @('Start-ImageWrite') | Sort-Object -Unique)
foreach ($n in $i2Want) {
    $fd = $null; foreach ($f in $modFiles) { foreach ($x in (Get-LbFnAsts $f.FullName)) { if ($x.Name -eq $n) { $fd = $x } } }
    if (-not $fd) { $i2 += "$n absente"; continue }
    $calls = @($fd.Body.FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Confirm-DriveIdentity' }, $true))
    if ($calls.Count -ne 1) { $i2 += "$n : $($calls.Count) appel(s)"; continue }
    $c = $calls[0]
    $guard = $c.Parent; while ($guard -and $guard -isnot $tIf) { $guard = $guard.Parent }
    if (-not $guard -or -not ([string]$guard.Clauses[0].Item1.Extent.Text).StartsWith('$script:DriveReg.Count -gt 0 -and -not (Confirm-DriveIdentity')) { $i2 += "$n : appel non garde" }
    $stop = if ($creators.ContainsKey($n)) { $creators[$n].Extent.StartOffset } else { @($fd.Body.FindAll({ param($x) $x -is $tCmd -and @('Start-Gw', 'Start-WriteWarmup') -contains $x.GetCommandName() }, $true) | ForEach-Object { $_.Extent.StartOffset } | Sort-Object)[0] }
    if (-not $stop -or $c.Extent.StartOffset -gt $stop) { $i2 += "$n : confirmation apres la creation de l etat ou le lancement de gw" }
    if ($n -eq 'Start-ImageWrite' -and -not $c.Extent.Text.Contains('-Write')) { $i2 += 'Start-ImageWrite sans -Write' }
}
Chk 'I2' ($i2.Count -eq 0 -and ($i2Found -join ',') -ceq ($i2Want -join ',')) "fonctions qui creent `$script:Cal ou `$script:Restore, et Start-ImageWrite : $($i2Found -join ', ') ; chacune appelle Confirm-DriveIdentity une fois, sous la garde « registre non vide », avant la creation de l etat ou le lancement de gw ; ecarts : $(if ($i2.Count) { $i2 -join ' ; ' } else { 'aucun' })"
# I4 : gestionnaire du bandeau : vue d abord (12.11 rc2.1), puis liste « Lecteur cible » et case de la mesure, puis Update-DriveChoice
$s520 = [System.IO.File]::ReadAllText((Get-LbModule $mods '520'), [System.Text.Encoding]::UTF8)
Chk 'I4' ($s520.Contains("`$cmbDrive.Add_TextChanged({`r`n    Sync-PrecompCurves`r`n    Update-TargetDriveUi; Update-SlowUi`r`n    Update-DriveChoice ") -and $s520.Contains('if ($form.Visible) { Update-PrecompForImage $txtWFile.Text }')) "gestionnaire du bandeau (520) : vue d abord (Sync-PrecompCurves), puis liste « Lecteur cible » et case de la mesure (meme debut que logic-courbes-par-lecteur S3), puis Update-DriveChoice ; profil de l image recalcule quand la fenetre est affichee"
# I5 : invariant 9 : sans lecteur enregistre, le code de la 12.10 : toute ligne ajoutee a une fonction existante qui appelle
# une fonction du module 112 est gardee par « $script:DriveReg.Count -gt 0 », sauf les conversions de --drive=, les
# lignes du socle (configuration, LN-a), la fonction nouvelle du retour a une calibration precedente (L7, absente de la
# 12.10) et le verrou, la molette, le choix a la main, la carte et le gestionnaire
$fn112 = @((Get-LbFnAsts (Get-LbModule $mods '112')) | ForEach-Object { $_.Name })
$allow = @('110 Get-CommonArgs Get-DriveConn', '110 Start-DriveDetect Get-DriveConn', '240 Get-CalibDriveArgsFor Get-DriveConn', '140 Get-DriveIds Get-DriveIds',
           '120 Save-Config Export-DriveRegistry', '120 Save-Config Save-DriveRescue', '120 Load-Config Import-DriveRegistry', '120 Load-Config Repair-DriveRegistry', '120 Load-Config Restore-DriveRescueTargets',
           '120 Register-SettingCtl Get-DriveConn', '240 Get-CalibBackInfo Resolve-DriveOfEra', '510  Set-DriveHandChoice', '510  Show-DrivesDialog', '520  Update-DriveChoice', '540  Get-DrivesCardText', '540  Show-DrivesDialog', '600  Update-DriveLock',
           '145 Update-WSourceLabel Get-WriteSourceText', '145 Get-WritePlan Get-WriteSourceText', '145 Get-WritePlanSig Get-DriveLabel',
           '147 Get-WrDriveLine Get-DriveLabel', '147 Get-WrResult Get-DriveLabel', '522  Get-DriveLabel', '522  Show-DrivesDialog',
           '149 New-DrvPage Set-DrivesDialogDetail', '149 New-DrvPage Update-DrivesDialogRecal', '149 New-DrvPage Undo-TargetRecalGesture', '149 New-DrvPage Get-DrivesDialogRow',
           '149 New-DrvPage Invoke-DrivesDialogGesture', '149 New-DrvPage Show-DrivesDialogCurve', '149 Show-DrvPage Get-DrivesDialogRow', '149 Show-DrvPage Update-DrivesDialog',
           '149 Update-DrvPageLayout Get-DriveWidestName', '149 Update-DrvPageLayout Get-DrvTextHeight', '149 Update-DrvPageLayout Get-DrivesStateSamples', '149 Update-DrvPageLayout Get-DrivesDetailSamples', '149 Update-DrvPageLayout Get-DrivesDialogRow', '149 Get-HwChipModel Get-DriveLabel', '510  New-HwChip', '600  Update-HwChip',
           '149 Get-DrvPageListWidth Get-DriveCableText', '149 Get-DrvPageListWidth Get-DriveWidestName', '149 Update-DrvPageLayout Get-DriveConnGroupText',
           '143 Invoke-PatternForget Get-DriveEditRefusal', '143 Invoke-PatternForget Get-DriveNow', '143 Invoke-PatternResume Get-DriveEditRefusal',
           '143 Invoke-PatternForgetAway Get-DriveEditRefusal', '143 Invoke-PatternForgetAway Get-DriveNow',
           '143 Read-PatternRescue Get-DriveField', '143 Save-PatternRescue Get-DriveNow', '143 Move-PatternRescue Get-DriveMovedKey')
# 12.15 rc3 (etape 12i) : copie de secours des tables par motif (143), pour tous : lecture d un champ, date, cle deplacee avec
# les donnees d un lecteur, et le refus commun pour « Reprendre… » ; ajoutes a dessein
# 12.15 rc3 (etape 12) : « Oublier… » de la table par motif (143), pour tous, lecteurs enregistres ou non : refus commun
# pendant une operation ou une calibration B ; ajoute a dessein
# 12.15 rc2 (D8-o) : largeur de la liste de la page « Lecteurs » (Get-DrvPageListWidth, 149), pour tous comme
# Update-DrvPageLayout qui l appelle : textes des en-tetes de connexion (nappe) et nom le plus large admis ; ajoutes a dessein ;
# cloture de l etape 1 : en-tetes refaits par Update-DrvPageLayout (Get-DriveConnGroupText, sans la nappe sur une liste etroite)
# 12.12 finale (lot D) : page « Lecteurs » (149), pour tous comme la fenetre « Lecteurs » : la liste et la fiche de la
# fenetre, ses gestes et ses mesures de textes, sur l etat de la page ; ajoutes a dessein
# 12.12 rc9 : page « Ecrire » (147, 522), pour tous : libelles des lecteurs (Get-DriveLabel rend le code du lecteur sans
# registre) et bouton « Lecteurs… » (fenetre des lecteurs, comme le bouton du bandeau et la carte de 540) ; ajoutes a dessein
# 12.11 (lot L10) : ligne « Ce qui va se passer » de l onglet Ecriture (module 145, absent de la 12.10), pour tous : son
# premier segment est le texte de Get-WriteSourceText, et sa memoire est invalidee par le libelle du lecteur du bandeau
# (Get-DriveLabel : identite et connexion), comme le demande l amendement du plan (lot L10) ; ajoutes a dessein
# 12.11 (lot L9) : libelle « Lecteur qui ecrit » de l onglet Ecriture (module 145, nouveau, absent de la 12.10), pour tous,
# avec ou sans lecteur enregistre (amendement « lecteur qui ecrit », decision DL4 : « Lecteur qui ecrit : A ») ; ajoute a
# dessein a la liste des appels admis
$i5 = @(); $i5n = 0
foreach ($f in $modFiles) {
    if ($f.Name -match '^(0|112)') { continue }
    foreach ($c in (Get-LbAst $f.FullName).FindAll({ param($x) $x -is $tCmd -and $fn112 -contains $x.GetCommandName() }, $true)) {
        $i5n++
        $own = Get-LbOwner $c
        $key = "$($f.Name.Substring(0, 3)) $own $($c.GetCommandName())"
        if ($allow -contains $key) { continue }
        $ok = $false; $p = $c.Parent; $child = $c
        while ($p -and $p -isnot $tFn) {
            if ($p -is $tIf) {
                foreach ($cl in $p.Clauses) {
                    $cond = [string]$cl.Item1.Extent.Text
                    $inCond = ($child.Extent.StartOffset -ge $cl.Item1.Extent.StartOffset -and $child.Extent.EndOffset -le $cl.Item1.Extent.EndOffset)
                    $inBody = ($child.Extent.StartOffset -ge $cl.Item2.Extent.StartOffset -and $child.Extent.EndOffset -le $cl.Item2.Extent.EndOffset)
                    if ($inCond) { $pre = $cond.Substring(0, $c.Extent.StartOffset - $cl.Item1.Extent.StartOffset); if ($pre.Contains('$script:DriveReg.Count -gt 0')) { $ok = $true } }
                    if ($inBody -and $cond.Contains('$script:DriveReg.Count -gt 0')) { $ok = $true }
                }
            }
            if ($ok) { break }
            $child = $p; $p = $p.Parent
        }
        if (-not $ok) { $i5 += $key }
    }
}
Chk 'I5' ($i5.Count -eq 0 -and $i5n -ge 25) "registre vide, code de la 12.10 : $i5n appels de fonctions du module 112 hors du module, tous gardes par « registre non vide » sauf les conversions de --drive=, le socle (configuration) et les lignes voulues pour tous (choix a la main, gestionnaire, carte, verrou) ; non gardes : $(if ($i5.Count) { $i5 -join ' ; ' } else { 'aucun' })"
# I6 : la fenetre ne decide rien et n ouvre aucune boite de message directe ; les fonctions de l interface n ecrivent
# aucun porteur de l identite (Edit-DriveData reste la seule, LN-a I6)
$ast112 = Get-LbAst (Get-LbModule $mods '112')
$t112 = [System.IO.File]::ReadAllText((Get-LbModule $mods '112'), [System.Text.Encoding]::UTF8)
$mb = @($ast112.FindAll({ param($x) $x -is [System.Management.Automation.Language.TypeExpressionAst] -and [string]$x.TypeName.FullName -like '*MessageBox*' }, $true)).Count
$dlgFns = @('New-DrivesDialog', 'Update-DrivesDialog', 'Set-DrivesDialogDetail', 'Invoke-DrivesDialogGesture', 'Show-DrivesDialogCurve', 'Show-DrivesDialog', 'Get-DrivesDialogRow', 'Set-DrivesDialogState', 'New-DriveEditDialog', 'Update-DriveEditDialog', 'Get-DriveEditDialogAnswer', 'Confirm-DriveEditDialog', 'Show-DriveEditDialog')
$dlgActs = @()
foreach ($n in $dlgFns) { $fd = Get-LbFnAst $mods '112' $n; if ($fd) { foreach ($c in $fd.Body.FindAll({ param($x) $x -is $tCmd -and @('Add-NamedDrive', 'Rename-NamedDrive', 'Move-NamedDrive', 'Remove-NamedDrive', 'Edit-DriveData', 'Test-DriveName') -contains $x.GetCommandName() }, $true)) { $dlgActs += "$n $($c.GetCommandName())" } } }
Chk 'I6' ($mb -eq 0 -and $dlgActs.Count -eq 0 -and -not $t112.Contains('MessageBox]::Show')) "module 112 : aucune boite de message directe ($mb) ; les fonctions de la fenetre n appellent aucune action du registre ni Test-DriveName : Get-DriveEditPlan, Invoke-DriveEditPlan, Get-DriveDeletePlan et Remove-DriveEntry decident et agissent ($(if ($dlgActs.Count) { $dlgActs -join ' ; ' } else { 'aucun appel direct' }))"
# I3 : textes de la specification (§ 6.5, section LN-b), francais et anglais, mot pour mot ; memes parametres {n}
$TX = [ordered]@{
    T1 = @('Lecteur ({0}) :', 'Drive ({0}):')
    # T2 : une phrase par ligne depuis la relecture du lot (une infobulle ne coupe ses lignes qu aux retours a la ligne)
    T2 = @("Lecteurs : {0}.`nLeurs calibrations sont rangées sous leur nom, quelle que soit leur connexion.`nL'application ne reconnaît pas le lecteur branché : choisissez-le ici chaque fois que vous en changez`n(pour les nommer : Accueil, « Lecteurs »).", "Drives: {0}.`nTheir calibrations are filed under their name, whatever their connection.`nThe application cannot recognise the drive that is plugged in: select it here each time you change it`n(to name them: Home, `"Drives`").")
    T3 = @('Lecteurs', 'Drives')
    T4 = @('Nommer vos lecteurs : plusieurs sur une même connexion, chacun avec ses calibrations.', 'Name your drives: several on one connection, each with its own calibrations.')
    T5 = @('{0} lecteur(s) sans connexion : redonnez-la ici pour retrouver leurs calibrations.', '{0} drive(s) without a connection: set it again here to get their calibrations back.')
    T6 = @('Vos lecteurs de disquette', 'Your floppy drives')
    T7 = @("Un lecteur enregistré a un nom et une connexion au Greaseweazle (A ou B : nappe PC avec twist ; 0 à 3 : nappe droite). Ses calibrations, son lecteur cible et ses facteurs mesurés sont rangés sous son nom : plusieurs lecteurs peuvent partager une connexion, et un lecteur garde ses calibrations quand il change de connexion.`n`nL'application ne reconnaît pas le lecteur branché : celui qui compte est le lecteur choisi dans la page « Lecteurs ». Un lecteur nouveau part sans calibration, avec le profil d'origine.", "A registered drive has a name and a connection to the Greaseweazle (A or B: PC cable with twist; 0 to 3: straight cable). Its calibrations, its target drive and its measured factors are filed under its name: several drives can share a connection, and a drive keeps its calibrations when its connection changes.`n`nThe application cannot recognise the drive that is plugged in: the one that counts is the drive selected on the `"Drives`" page. A new drive starts without calibration, with the original profile.")
    T8 = @('Connexion', 'Connection'); T9 = @('Calibrations', 'Calibrations'); T10 = @('{0} (sans nom)', '{0} (no name)'); T11 = @('à préciser', 'to be set')
    T14 = @('Connexion :', 'Connection:'); T15 = @('Nouveau lecteur', 'New drive'); T16 = @('Supprimer…', 'Delete…')
    T17 = @('La connexion {0} a déjà des calibrations sans nom de lecteur. Pour les garder avec ce lecteur, sélectionnez la ligne « {0} (sans nom) » et donnez-lui ce nom ; sinon ce lecteur sera calibré à part.', 'Connection {0} already has calibrations without a drive name. To keep them with this drive, select the row "{0} (no name)" and give it this name; otherwise this drive will be calibrated separately.')
    T26 = @("Rien à enregistrer : le nom et la connexion n'ont pas changé.", 'Nothing to save: the name and the connection have not changed.')
    T31 = @('Lecteur « {0} » ajouté sur la connexion {1}, sans calibration. Choisissez-le dans la page « Lecteurs » quand il est branché.', 'Drive "{0}" added on connection {1}, without calibration. Select it in the "Drives" page when it is plugged in.')
    T32 = @('Lecteur « {0} » ajouté sur la connexion {1} : les calibrations faites sans nom sur la connexion {2} ({3} courbe(s)) sont maintenant les siennes.', 'Drive "{0}" added on connection {1}: the calibrations made without a name on connection {2} ({3} curve(s)) are now its own.')
    # T32b (relecture du lot) : nommer un lecteur non enregistre sans courbe (question T70)
    T32b = @('Lecteur « {0} » ajouté sur la connexion {1} : le lecteur cible, les niveaux, la mémoire par marque et les facteurs mesurés de la connexion {2} sont maintenant les siens.', 'Drive "{0}" added on connection {1}: the target drive, the levels, the per-brand memory and the measured factors of connection {2} are now its own.')
    T33 = @("Lecteur « {0} » : il s'appelait « {1} ». Ses calibrations ({2} courbe(s)), ses niveaux, sa mémoire par marque, ses facteurs et ses lecteurs cibles portent son nouveau nom.", 'Drive "{0}": it was called "{1}". Its calibrations ({2} curve(s)), its levels, its per-brand memory, its factors and its target drives carry its new name.')
    T34 = @('Lecteur « {0} » : connexion {1} (avant : {2}). Ses calibrations le suivent. Après un changement de nappe, contrôlez une écriture (onglet Qualité) ou refaites une calibration rapide.', 'Drive "{0}": connection {1} (before: {2}). Its calibrations follow it. After a cable change, check a write (Quality tab) or run a quick calibration again.')
    T35 = @('Lecteur « {0} » supprimé : {1} courbe(s) retirée(s).', 'Drive "{0}" deleted: {1} curve(s) removed.')
    T36 = @('Nom « {0} » retiré : ses calibrations sont rangées sous la connexion {1}, sans nom de lecteur.', 'Name "{0}" removed: its calibrations are filed under connection {1}, without a drive name.')
    T37 = @('Attribuer à ce lecteur les calibrations de la connexion {0} ?', 'Assign the calibrations of connection {0} to this drive?')
    T38 = @("La connexion {0} a des calibrations faites sans nom de lecteur : {1}.`n`nEn nommant ce lecteur « {2} », vous déclarez qu'elles ont été faites avec lui : elles deviennent les siennes, avec ses niveaux, sa mémoire par marque, ses facteurs mesurés et son lecteur cible. Rien n'est recalculé ni effacé ; la configuration est d'abord copiée dans un fichier « {3}.lecteurs-….bak ». La connexion {0} garde un lecteur sans nom, sans calibration.`n`nSi elles viennent d'un autre lecteur, fermez cette fenêtre et choisissez « Nouveau lecteur » : il partira sans calibration.", "Connection {0} has calibrations made without a drive name: {1}.`n`nBy naming this drive `"{2}`", you state that they were made with it: they become its own, with its levels, its per-brand memory, its measured factors and its target drive. Nothing is recomputed or erased; the configuration is first copied to a `"{3}.lecteurs-….bak`" file. Connection {0} keeps an unnamed drive, with no calibration.`n`nIf they come from another drive, close this window and choose `"New drive`": it will start without calibration.")
    T39 = @('Les calibrations de la connexion {0} ont été faites avec le lecteur « {1} »', 'The calibrations of connection {0} were made with drive "{1}"')
    T40 = @('Attribuer ces calibrations', 'Assign these calibrations')
    T70 = @("Le lecteur sans nom de la connexion {0} n'a aucune calibration. Son lecteur cible, ses niveaux, sa mémoire par marque et ses facteurs mesurés passent sous le nom « {1} ». Continuer ?", 'The unnamed drive of connection {0} has no calibration. Its target drive, its levels, its per-brand memory and its measured factors move under the name "{1}". Continue?')
    T41 = @('Supprimer le lecteur « {0} » ?', 'Delete drive "{0}"?')
    T42 = @("Sont retirés : ses calibrations ({0}), ses niveaux, sa mémoire par marque, ses facteurs mesurés et son lecteur cible, ainsi que les courbes croisées dont il est le lecteur cible et le choix de ce lecteur comme cible d'un autre.`n`nL'application ne peut pas annuler cette suppression. Elle copie d'abord la configuration dans « {1}.lecteurs-….bak », dans le même dossier : pour revenir en arrière, fermez l'application, puis remettez cette copie à la place de « {1} ».", "Removed: its calibrations ({0}), its levels, its per-brand memory, its measured factors and its target drive, as well as the cross curves of which it is the target drive and the choice of this drive as the target of another one.`n`nThe application cannot undo this deletion. It first copies the configuration to `"{1}.lecteurs-….bak`", in the same folder: to go back, close the application, then put this copy in place of `"{1}`".")
    T43 = @('« Retirer seulement le nom » : ses calibrations restent, rangées sous la connexion {0}, sans nom de lecteur.', '"Remove the name only": its calibrations remain, filed under connection {0}, without a drive name.')
    T44 = @('Le lecteur « {0} » ne servira plus', 'Drive "{0}" will no longer be used')
    T45 = @('Supprimer avec ses calibrations', 'Delete with its calibrations'); T46 = @('Retirer seulement le nom', 'Remove the name only')
    T47 = @("Supprimer le lecteur « {0} » ? Il n'a aucune calibration.", 'Delete drive "{0}"? It has no calibration.')
    T48 = @('Lecteur branché', 'Plugged-in drive'); T49 = @('Quel lecteur est branché sur la connexion {0} ?', 'Which drive is plugged into connection {0}?')
    T50 = @("La connexion {0} porte plusieurs lecteurs : {1}. L'application ne reconnaît pas celui qui est branché.", 'Connection {0} carries several drives: {1}. The application cannot recognise the one that is plugged in.')
    T51 = @("Vos lecteurs viennent d'être relus dans leur copie de secours : le fichier de configuration ne les contenait pas. L'application ne reconnaît pas le lecteur branché sur la connexion {0}.", 'Your drives have just been read back from their rescue copy: the configuration file did not contain them. The application cannot recognise the drive plugged into connection {0}.')
    T52 = @("Lecteur choisi : {0}`nSes calibrations : {1}`n`nL'écriture et la calibration emploient ses courbes et rangent leurs résultats sous son nom. Si un autre lecteur est branché, fermez cette fenêtre et choisissez-le dans la page « Lecteurs » : avec la courbe d'un autre lecteur, la disquette serait mal précompensée, sans aucun message d'erreur.", "Selected drive: {0}`nIts calibrations: {1}`n`nWriting and calibration use its curves and file their results under its name. If another drive is plugged in, close this window and select it in the `"Drives`" page: with the curve of another drive, the disk would be badly precompensated, without any error message.")
    T53 = @('Le lecteur branché sur la connexion {0} est bien « {1} »', 'The drive plugged into connection {0} is indeed "{1}"')
    T53b = @("Le lecteur branché sur la connexion {0} n'est aucun des lecteurs", 'The drive plugged into connection {0} is none of the drives')
    T75 = @("Lecteur cible de cette calibration croisée : {0}`nLa courbe mesurée servira aux écritures du lecteur {1} destinées à ce lecteur. Si un autre lecteur est branché sur la connexion {2}, fermez cette fenêtre et relancez la calibration croisée avec le bon lecteur cible : mesurée avec un autre lecteur, la courbe serait fausse, sans aucun message d'erreur.", "Target drive of this cross calibration: {0}`nThe measured curve will be used for the writes of drive {1} intended for this drive. If another drive is plugged into connection {2}, close this window and start the cross calibration again with the right target drive: measured with another drive, the curve would be wrong, without any error message.")
    T54 = @('Lecteur choisi : {0} (avant : {1}).', 'Drive selected: {0} (before: {1}).'); T55 = @('Lecteur qui écrit : {0}', 'Writing drive: {0}')
    # 12.11 rc3 (R3, adapte a dessein) : T56 retire avec le changement de lecteur par la detection ; T56b et T56c a sa place
    T56b = @('Connexions qui répondent : {0}.', 'Connections that respond: {0}.')
    T56c = @('La connexion {0} du lecteur choisi ne répond pas. Le lecteur choisi reste « {1} » : branchez-le, ou choisissez le lecteur branché dans la page « Lecteurs ».', 'Connection {0} of the selected drive does not respond. The selected drive stays "{1}": plug it in, or choose the plugged-in drive in the "Drives" page.')
    T68 = @('Opération annulée : lecteur branché non confirmé.', 'Operation cancelled: plugged-in drive not confirmed.')
    T64 = @("Mesurer la disquette avant l'écriture : toujours en « Test rapide », sauf pour un lecteur cible", 'Measure the disk before the write: always with "Quick test", except for a target drive')
    T65 = @("Conserver la courbe : elle est enregistrée pour le lecteur {0} et appliquée à ses prochaines écritures.`nAbandonner la courbe : la calibration précédente est rétablie.", "Keep the curve: it is saved for drive {0} and applied to its next writes.`nDiscard the curve: the previous calibration is restored.")
    T67 = @("Non proposés, parce qu'ils sont sur la connexion {0} du lecteur qui écrit : {1}. Les deux lecteurs d'une calibration croisée sont branchés en même temps, chacun sur sa connexion.", 'Not offered, because they are on connection {0} of the writing drive: {1}. The two drives of a cross calibration are plugged in at the same time, each on its own connection.')
    T72 = @('{0} → {1} : déplacez la disquette', '{0} → {1}: move the disk'); T73 = @('{0} : contrôle de surface, décision demandée', '{0}: surface check, decision requested')
    T74 = @('{0}  (lecteur choisi)', '{0}  (selected drive)')
}
$i3 = @()
foreach ($k in @($TX.Keys)) {
    $fr = [string]$TX[$k][0]; $en = [string]$TX[$k][1]
    $got = Invoke-En { T $fr }
    $phF = (@([regex]::Matches($fr, '\{(\d+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique) -join ','); $phE = (@([regex]::Matches($en, '\{(\d+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique) -join ',')
    if ($got -cne $en -or $phF -cne $phE) { $i3 += $k }
}
# Cles de T() ecrites par le lot (fin du module 112, lignes ajoutees aux autres modules) : chacune est l une de ces
# cles, une cle du socle (LN-a) ou une cle existante reemployee
$lnb = $t112.IndexOf('# ============================== LN-b')
$usedB = @($ast112.FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'T' -and $x.Extent.StartOffset -gt $lnb -and $x.CommandElements.Count -ge 2 -and ($x.CommandElements[1] -is $tStr -or $x.CommandElements[1] -is $tExp) }, $true) | ForEach-Object { [string]$_.CommandElements[1].Value } | Sort-Object -Unique)
$knownB = @($TX.Keys | ForEach-Object { [string]$TX[$_][0] }) + @('Lecteur :', 'Lecteur', 'Nom :', 'Enregistrer', 'Fermer', 'aucune', 'mesure continue de la qualité', 'Choisissez la connexion du lecteur.', "Configuration non sauvegardée : rien n'a été modifié (voir le journal).",
    'Lecteurs : opération en cours ({0}). Réessayez quand elle est terminée.', 'Le lecteur {0} a déjà des données (courbes, lecteur cible, niveaux, mémoire par marque ou facteurs) : celles de la connexion {1} ne peuvent pas lui être attribuées.',
    'La connexion {0} a déjà des données sans nom de lecteur (courbes, lecteur cible, niveaux, mémoire par marque ou facteurs) : le nom ne peut pas être retiré seul.', "Nom trop large pour s'afficher en entier dans les listes de lecteurs (environ 17 caractères) : raccourcissez-le.")
$unkB = @($usedB | Where-Object { $knownB -cnotcontains $_ -and -not $script:I18n.ContainsKey($_) })   # 12.11 rc4 (R1, adapte a dessein) : textes de la fenetre refaite, traduits dans la section « rc4 » de 019
$t019 = [System.IO.File]::ReadAllText((Get-LbModule $mods '019'), [System.Text.Encoding]::UTF8)
Chk 'I3' ($i3.Count -eq 0 -and $unkB.Count -eq 0 -and $t019.Contains('# --- LN-b : lecteurs enregistres, interface') -and $usedB.Count -ge 40) "$(@($TX.Keys).Count) textes de l interface (specification, § 6.5) : entree anglaise mot pour mot (section « LN-b » de 019), memes parametres {n} ; $($usedB.Count) cles de T() de l interface du module 112, toutes connues ; ecarts : $(@($i3 + $unkB) -join ' ; ')"

# ================================================================ D. documents
'--- D. documents'
$ch = [System.IO.File]::ReadAllText((Join-Path $Wt 'CHANGELOG.md'), [System.Text.Encoding]::UTF8)
$rd = [System.IO.File]::ReadAllText((Join-Path $mods 'README.md'), [System.Text.Encoding]::UTF8)
$trd = [System.IO.File]::ReadAllText((Join-Path $Wt 'tests\README.md'), [System.Text.Encoding]::UTF8)
$sec = ''; $mm = [regex]::Match($ch, '(?s)## \[12\.11\].*?(?=\n## \[)'); if ($mm.Success) { $sec = $mm.Value }
Chk 'D10' ($sec.Contains('**Lecteurs.** Donnez un nom à vos lecteurs de disquette') -and $sec.Contains('**Lecteur verrouillé pendant une opération.**') -and $sec.Contains('**Lecteur à l''abri d''un geste involontaire.**') -and $sec.Contains('**La fenêtre de décision d''une calibration nomme le lecteur enregistré**') -and $sec.Contains('**Rien à recalibrer ; facteurs mesurés sur l''image à refaire.**') -and $sec.Contains('**Lecteurs nommés et versions antérieures.**') -and $sec.Contains('**Choisissez le lecteur branché.**') -and $sec -notmatch 'vérifié sur (le )?matériel' -and $rd.Contains('`Confirm-DriveIdentity`') -and $trd.Contains('| `logic-lecteurs-bandeau` |')) "CHANGELOG 12.11 : Nouveautés, Améliorations et À savoir du lot (textes de la specification, § 11.2), aucun comportement dit verifie sur materiel ; README des modules et des tests"
# D12 (relecture du lot) : entrees du CHANGELOG fideles au comportement prouve plus haut : verrou (L1 : liste active
# pendant la pause d une mesure continue), fenetre de decision (Y2b : lecteur non nomme quand la calibration est suivie
# de l ecriture), socle (la fenetre affiche des refus de la section LN-a avant tout enregistrement : P1)
$eLock = [regex]::Match($sec, '(?m)^- \*\*Lecteur verrouillé pendant une opération\.\*\*.*$').Value
$eRev = [regex]::Match($sec, '(?m)^- \*\*La fenêtre de décision d''une calibration nomme le lecteur enregistré\*\*.*$').Value
$eBase = [regex]::Match($sec, '(?m)^- \*\*Lecteurs, socle\.\*\*.*$').Value
Chk 'D12' ($l1 -ccontains 'quality/quality=True' -and $eLock.Contains('Elle reste active pendant la pause d''une mesure continue de l''onglet Qualité') -and -not $y2d.Contains('Sony') -and $eRev.Contains('quand la calibration n''est pas suivie de l''écriture de l''image') -and $p1.vide -and $eBase -and -not $eBase.Contains('rien ne change à l''écran') -and -not $eBase.Contains('jamais atteints avec une configuration qui n''a jamais eu de lecteur enregistré ni de nom')) "CHANGELOG 12.11 : verrou (pause de la mesure continue : liste active, L1), fenetre de decision (pas de nom avant l ecriture de l image, Y2b), socle (refus d un nom affiches sans lecteur enregistre, P1) : entrees conformes au comportement"

# ================================================================ Q. source d avant le lot (-Before)
'--- Q. bandeau de la source d avant le lot (-Before)'
if (-not $Before) {
    'Q1       saute : sans -Before <copie de la source d avant le lot>, le bandeau n est pas compare a celui de cette source (U0 le compare aux positions de 510 de la 12.10)'
} else {
    $mb = Join-Path $Before 'src\modules'
    $st510b = Get-LbStmts $mb '510' '$pnlTop = ' '$pnlTop.Controls.AddRange('
    $genBanB = Join-Path $here 'gen-bandeau-avant.ps1'; Write-LbGen $genBanB @($st510b)
    $qb = & {
        function Register-SettingCtl([string]$k, $c) { }
        . $genBanB
        $fx = New-Object System.Windows.Forms.Form; $fx.ClientSize = New-Object System.Drawing.Size(800, 682); $fx.Font = $form.Font
        $fx.Controls.Add($pnlTop); Fit-ControlText $fx
        $o = @{ Pos = @(); Tip = [string]$tip.GetToolTip($cmbDrive) }
        # Texte d une liste : son choix (etat), pas sa disposition : ses elements a la place
        foreach ($c in @($pnlTop.Controls)) { $tx = if ($c -is [System.Windows.Forms.ComboBox]) { (@($c.Items) -join ',') } else { $c.Text }; $o.Pos += "$($c.GetType().Name) $tx $($c.Left),$($c.Top) $($c.Width)x$($c.Height)" }
        $fx.Dispose()
        return $o
    }
    Reset-LbWorld 'q'
    $qa = @(); foreach ($c in @($pnlTop.Controls)) { $tx = if ($c -is [System.Windows.Forms.ComboBox]) { (@($c.Items) -join ',') } else { $c.Text }; $qa += "$($c.GetType().Name) $tx $($c.Left),$($c.Top) $($c.Width)x$($c.Height)" }
    Chk 'Q1' (($qa -join ' ; ') -ceq ($qb.Pos -join ' ; ') -and $qb.Tip -ceq $tip1210 -and [string]$tip.GetToolTip($cmbDrive) -ceq $tipBan) "bandeau de la source d avant le lot (instructions de 510) : memes controles, textes, elements de la liste, positions et tailles ; infobulle de la 12.10 avant, de la 12.11 (sans detection au demarrage) dans le lot ; avant : $($qb.Pos -join ' ; ') ; lot : $($qa -join ' ; ')"
}

# ================================================================ W. choix de l utilisateur, fenetre affichee (12.11 rc2.2)
'--- W. choix de l utilisateur dans la liste deroulee (poignee creee, fenetre jamais affichee)'
# Constat sur la rc2.1 : le clic sur un element de la liste deroulee changeait le lecteur de gw (reglage drive, lie a
# SelectedIndexChanged) sans executer le gestionnaire du bandeau, lie a TextChanged : vue, libelle « Lecteur qui ecrit »,
# case de la mesure, ligne et dernier lecteur restaient ceux du lecteur precedent (garde de l ecriture pour un lecteur
# cible declenchee, dernier lecteur jamais enregistre). Configuration de V (noms factices), relue par la vraie
# Load-Config ; la liste du bandeau, retiree de la fenetre (aucune poignee de fenetre), recoit sa poignee ; image factice,
# profil Standard (famille sans lecture de l image)
$script:LbSlow = New-Object System.Collections.Generic.List[string]
function Update-SlowUi { $script:LbSlow.Add("$($cmbDrive.Text) : $(Get-LbView)") }
$lblWSource = New-Object System.Windows.Forms.Label; $grpWOpt = New-Object System.Windows.Forms.GroupBox
$wImg = Join-Path $here 'w-jeu.adf'; [System.IO.File]::WriteAllBytes($wImg, (New-Object byte[] 16))
$cmbWProfile.SelectedIndex = 1; $chkWPrecomp.Checked = $true
Reset-LbWorld 'w'
Set-DriveCurve $nV 'std_h0' (New-Cv $nV 'std' 0 '10/11/2026 09:00' '0=30:40=70')
Set-DriveCurve $nV 'std_h1' (New-Cv $nV 'std' 1 '10/11/2026 09:00' '0=32:40=72')
Set-DriveCurve "$nV>$nO" 'std_h0' (New-Cv $nV 'std' 0 '11/11/2026 09:00' '0=40:40=80' $nO)
Set-DriveCurve "$nV>$nO" 'std_h1' (New-Cv $nV 'std' 1 '11/11/2026 09:00' '0=42:40=82' $nO)
Set-DriveCurve $nO 'std' (New-Cv $nO 'std' $null '09/11/2026 09:00' '0=20:40=60')
$jw = [ordered]@{
    global = [ordered]@{ drive = 'A' }
    write = [ordered]@{ eraseMode = 'hfreq'; contentCalc = '12.9'; calibCalc = [string]$script:CalibCalc; precompCurves = (Export-CurveView $null); driveCurves = (Export-DriveCurves $null); targetDrive = [ordered]@{ A = $nO; $nV = $nO } }
    drives = [ordered]@{ list = @([ordered]@{ id = 'L20261110090000-01'; name = $nO; conn = '0'; created = '2026-11-10 09:00:00'; from = ''; at = '' },
                                  [ordered]@{ id = 'L20261110090000-02'; name = $nV; conn = 'A'; created = '2026-11-10 09:00:00'; from = ''; at = '' }); last = [ordered]@{} }
}
[System.IO.File]::WriteAllText($script:ConfigFile, ($jw | ConvertTo-Json -Depth 8), $utf8)
Reset-LbMemory
[void](Load-Config)
$w0 = "bandeau $($cmbDrive.Text), « $($lblWSource.Text) »"
if ($form.Controls.Contains($pnlTop)) { $form.Controls.Remove($pnlTop) }
$script:LbTc = New-Object System.Collections.Generic.List[string]
$cmbDrive.Add_TextChanged({ $script:LbTc.Add([string]$this.Text) })
$hW = [IntPtr]::Zero; $wErr = ''
try { $hW = $cmbDrive.Handle } catch { $wErr = [string]$_.Exception.Message }
$wpW = [System.Windows.Forms.Control].GetMethod('WndProc', [System.Reflection.BindingFlags]'NonPublic,Instance')
function Send-LbNative([int]$msg, [long]$w, [long]$l) { $m = [System.Windows.Forms.Message]::Create($hW, $msg, [IntPtr]$w, [IntPtr]$l); [void]$wpW.Invoke($cmbDrive, [object[]]@($m)) }
function Select-LbUser([string]$item) {
    # Clic sur un element de la liste deroulee : selection du controle natif (CB_SETCURSEL), puis notifications que la liste
    # recoit de son parent (WM_REFLECT + WM_COMMAND) : CBN_SELENDOK (9), puis CBN_SELCHANGE (1)
    Send-LbNative 0x014E ($cmbDrive.Items.IndexOf($item)) 0
    Send-LbNative 0x2111 (9 -shl 16) ([long]$hW)
    Send-LbNative 0x2111 (1 -shl 16) ([long]$hW)
}
function Get-LbW {
    $tw = Get-TargetWriteInfo $wImg 'amiga.amigados' $true
    return "bandeau $($cmbDrive.Text), libelle $($lblDrive.Text), vue [$(Get-LbView)], sonde [$($script:LbSlow -join ' | ')], « $($lblWSource.Text) », dernier lecteur [$(Get-LbLast)], lecteur cible [$($tw.Tgt)], facteur par cylindre $($tw.Xfer), garde [$($tw.ViewWhy)]"
}
Chk 'W0' ($w0 -ceq "bandeau $nV, « Lecteur qui écrit : $nV (A) »" -and $cmbDrive.IsHandleCreated -and -not $wErr -and -not $form.Visible) "demarrage sur la configuration de V : $w0 ; poignee de la liste creee ($($cmbDrive.IsHandleCreated)$(if ($wErr) { ", $wErr" })), fenetre jamais affichee"
$script:LbSlow.Clear(); $script:Log.Clear(); $script:LbTc.Clear()
Select-LbUser $nO
$w1 = Get-LbW; $w1l = @(Get-LbLog 'Lecteur choisi*'); $w1tc = $script:LbTc.Count
Chk 'W1' ($w1 -ceq "bandeau $nO, libelle Lecteur (0) :, vue [std=0=20:40=60], sonde [$nO : std=0=20:40=60], « Lecteur qui écrit : $nO (0) », dernier lecteur [0=$nO,A=$nV], lecteur cible [], facteur par cylindre False, garde []" -and $w1l.Count -eq 1 -and $w1l[0] -ceq "Lecteur choisi : $nO (0) (avant : $nV (A))." -and $w1tc -eq 0) "clic sur $nO dans la liste deroulee (TextChanged leve $w1tc fois) : vue, libelle du bandeau, libelle « Lecteur qui ecrit », case et ligne (sonde), dernier lecteur et journal de ce lecteur ($w1 ; journal : $($w1l -join ' / '))"
$script:LbSlow.Clear(); $script:Log.Clear(); $script:LbTc.Clear()
Select-LbUser $nV
$w2 = Get-LbW; $w2l = @(Get-LbLog 'Lecteur choisi*'); $w2tc = $script:LbTc.Count
Chk 'W2' ($w2 -ceq "bandeau $nV, libelle Lecteur (A) :, vue [$vView], sonde [$nV : $vView], « Lecteur qui écrit : $nV (A) », dernier lecteur [0=$nO,A=$nV], lecteur cible [$nO], facteur par cylindre True, garde []" -and $w2l.Count -eq 1 -and $w2l[0] -ceq "Lecteur choisi : $nV (A) (avant : $nO (0))." -and $w2tc -eq 0) "clic sur $nV ensuite (TextChanged leve $w2tc fois) : courbes de $nV chargees, garde de l ecriture pour le lecteur cible $nO non declenchee (courbe de cette disquette x facteur par cylindre) ($w2 ; journal : $($w2l -join ' / '))"
$script:LbSlow.Clear(); $script:LbTc.Clear()
Select-LbDrive $nO; Select-LbDrive $nV
$w3 = "sonde [$($script:LbSlow -join ' | ')], TextChanged $($script:LbTc.Count)"
Chk 'W3' ($w3 -ceq "sonde [$nO : std=0=20:40=60 | $nV : $vView], TextChanged 2") "choix par le code, liste avec poignee : TextChanged leve, gestionnaire execute une fois par choix, jamais une seconde fois par SelectedIndexChanged ($w3)"
[void](Save-Config)
$cw4 = Get-Content -LiteralPath $script:ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json
$w4 = "global.drive $($cw4.global.drive), last $(@($cw4.drives.last.PSObject.Properties | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ',')"
Chk 'W4' ($w4 -ceq "global.drive A, last 0=$nO,A=$nV") "dernier lecteur de chaque connexion enregistre ($w4)"
# W5 (statique) : le gestionnaire de SelectedIndexChanged a le corps de celui de TextChanged, apres sa garde
$tcB = @(); $sicB = @()
foreach ($s in @($st520)) {
    $tkW = $null; $erW = $null
    $sb = ([System.Management.Automation.Language.Parser]::ParseInput($s, [ref]$tkW, [ref]$erW)).Find({ param($x) $x -is [System.Management.Automation.Language.ScriptBlockExpressionAst] }, $true)
    $b = @(); if ($sb) { $b = @($sb.ScriptBlock.EndBlock.Statements | ForEach-Object { $_.Extent.Text }) }
    if ($s.StartsWith('$cmbDrive.Add_TextChanged(')) { $tcB = $b } else { $sicB = $b }
}
$w5 = ($tcB.Count -ge 6 -and $sicB.Count -eq $tcB.Count + 1 -and (($sicB | Select-Object -Skip 1) -join "`n") -ceq ($tcB -join "`n") -and ([string]$sicB[0]).Contains('[string]$script:DriveHandled'))
Chk 'W5' $w5 "520 : gestionnaire de SelectedIndexChanged = garde (texte vide ou deja traite, `$script:DriveHandled) puis les $($tcB.Count) instructions du gestionnaire de TextChanged, a l identique"
# W6 (relecture de la rc2.2) : lecteur a confirmer apres un choix fait par le seul gestionnaire de SelectedIndexChanged.
# Fleche sur la liste fermee (CB_SETCURSEL puis CBN_SELCHANGE, sans SelectionChangeCommitted liste ouverte) : vue du
# lecteur choisi ; la connexion A porte $nV et son lecteur non enregistre (qui a un lecteur cible), la confirmation reste
# due. Clic dans la liste deroulee : SelectionChangeCommitted liste ouverte (Set-DriveHandChoice $true : DroppedDown ne
# peut etre vrai sans fenetre affichee), avant ou apres CBN_SELCHANGE : le lecteur clique est confirme (Update-DriveChoice
# ne vide pas $script:DriveChecked)
function Get-LbW6 { return "$($cmbDrive.Text) : confirme [$($script:DriveChecked)], due $(Test-DriveCheckDue), vue [$(Get-LbView)]" }
function Select-LbKey([string]$item) { Send-LbNative 0x014E ($cmbDrive.Items.IndexOf($item)) 0; Send-LbNative 0x2111 (1 -shl 16) ([long]$hW) }
$w6 = @()
Select-LbKey $nO; $w6 += Get-LbW6; Select-LbKey $nV; $w6 += Get-LbW6
Select-LbKey $nO; Send-LbNative 0x014E ($cmbDrive.Items.IndexOf($nV)) 0; Set-DriveHandChoice $true; Send-LbNative 0x2111 (1 -shl 16) ([long]$hW); $w6 += Get-LbW6
Select-LbKey $nO; Send-LbNative 0x014E ($cmbDrive.Items.IndexOf($nV)) 0; Send-LbNative 0x2111 (1 -shl 16) ([long]$hW); Set-DriveHandChoice $true; $w6 += Get-LbW6
$w6t = $w6 -join ' | '
Chk 'W6' ($w6t -ceq "$nO : confirme [], due False, vue [std=0=20:40=60] | $nV : confirme [], due True, vue [$vView] | $nV : confirme [$nV], due False, vue [$vView] | $nV : confirme [$nV], due False, vue [$vView]") "fleches sur la liste fermee : vue du lecteur choisi, confirmation due sur A (deux lecteurs) ; clic, SelectionChangeCommitted avant puis apres CBN_SELCHANGE : lecteur clique confirme ($w6t)"

"=== bilan logic-lecteurs-bandeau : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { ' ; NON CONFORMES : ' + ($script:FailIds -join ', ') }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
