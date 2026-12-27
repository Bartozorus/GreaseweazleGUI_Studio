param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3 (etape 12i, « ne rien perdre ») : copie de secours des tables par motif (<configuration>.motifs, 143). Fonctions
# reelles de tous les modules fn, dont Save-Config, Load-Config, Edit-DriveData et Restore-CalibBack, sur des controles jamais
# affiches ; bouchons pour le journal et les fenetres. Aucun bloc C# compile, aucun gw. Donnees fabriquees : lecteur « A »
# (qui ecrit) et lecteur « 0 » (cible), renommes « ALPHA » et « BETA ». Textes attendus ecrits ici en toutes lettres.
#  S1  configuration sans table : aucun fichier de copie. Tables enregistrees : copie ecrite, une fois tant que rien ne change.
#  S2  reprise au chargement : bloc absent, bloc vide, une seule famille absente (l autre garde celle de la configuration).
#  S3  configuration illisible, puis enregistree de nouveau : copie intacte ; courbes remises : tables reprises.
#  S4  copie illisible ou vide : une ligne, rien de repris, rien de casse, fichier intact ; table a garder : illisible mis de cote.
#  S5  lecteur renomme puis renomme en sens inverse, cle deja prise dans la copie, lecteur retire.
#  S6  entree d un autre calcul ou d une autre forme : jamais reprise, gardee telle quelle.
#  S7  version precedente : gardee, reprise quand la derniere ne vaut plus.
#  S8  « Oublier… » : question, marque, chargement sans reprise ; « Reprendre… » : textes, choix de la precedente, refus.
#  S9  copie qui ne peut pas s ecrire : une ligne, configuration enregistree, nouvel essai ; « Oublier… » refuse.
#  S10 « Revenir a une calibration precedente » (vraie Restore-CalibBack) : table reprise avec sa courbe, sauf « oubliee ».
#  S11 role du bouton (Get-PatternTabAct) ; textes anglais.
#  S12 configuration supprimee : dit au demarrage ; copie de la configuration remise a sa place : tables de retour.
#  S13 a S15 etape 12j : remedes possibles seulement, lecteurs absents, configuration illisible gardee.
#  S16 lecteur recree sous le meme nom, configuration refaite avec les memes noms : la copie qui rend la table est nommee.
#  S17 « Reprendre… » d une famille quand l autre est en place : « Oublier… » depuis la meme fenetre.
#  S18 etape 12l : « Oublier… » les tables de lecteurs absents ; S19 : niveau et pictogramme des fenetres ; S20 : rappel de
#      mesure refait apres une reprise.
# Non couvert ici : bouton de la page « Parametres » (logic-page-parametres, E12), rendu a l ecran, materiel.
Import-TestWinForms
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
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
$mods = Join-Path $Wt 'src\modules'
$utf8 = New-Object System.Text.UTF8Encoding($true)
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'; $Language = 'fr'
$fns = New-Object System.Collections.Generic.List[string]
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-4]\d\d-fn-' } | Sort-Object Name)) {
    foreach ($fd in (Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)) { $fns.Add($fd.Extent.Text) }
}
foreach ($s in (Get-Ast (Join-Path $mods '000-entete.ps1')).EndBlock.Statements) { $t = $s.Extent.Text; if ($t -match '^\$script:(Version|VersionLabel|CalibCalc|CalibCalcHd|ContentCalc|CalibAlgo|OldCalib)\s*=') { $fns.Add($t) } }
foreach ($m in '550', '560', '565') {
    $mf = @(Get-ChildItem -LiteralPath $mods -Filter "$m-*.ps1" -File)[0].FullName
    foreach ($s in (Get-Ast $mf).EndBlock.Statements) {
        if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -and $s.Left.Extent.Text -match '^\$script:(CleanPrefs|CalRedo|CalHard\w+|CalWarmup\w+|DriveCurves|PrecompCurves|CurveKeys|LevelFormat|LevelShifts|LevelBrands?|ConfigRefBackupKeep|TargetDrives|PatternTables|PatternRescue|PatternRescueSaid|ContentKMax|ContentMeasures)$') { $fns.Add($s.Extent.Text) }
    }
}
$gen = Join-Path $here 'gen-table-motif-secours.ps1'
[System.IO.File]::WriteAllText($gen, (($fns.ToArray() -join "`r`n`r`n") + "`r`n"), $utf8)
. (Join-Path $mods '040-etat-formats.ps1')
. $gen

# --- Bouchons et controles ------------------------------------------------------------------------------------------------
$script:Log = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:Log.Add($text) }
function Get-LogN([string]$like) { return @($script:Log | Where-Object { $_ -like $like }).Count }
$script:MsgText = @(); $script:Ask = @(); $script:AskLook = @(); $script:Go = $false; $script:Alt = $false; $script:BusyWhy = ''
$script:Answer = 'OK'
function Show-AppMessage([string]$Text, [string]$Title = '', $Buttons = 'OK', $Icon = 'Information') { $script:MsgText += $Text; return $script:Answer }
function Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null, [string]$Remember = '', [string]$HelpPage = '') {
    $script:Ask += "$Heading / $Text / $GoText / $AltText"; $script:AskLook += "$Level $Picto"
    if ($script:Rep8 -and $script:Rep8.ContainsKey($Heading)) { $script:ConfirmChoice = [string]$script:Rep8[$Heading]; return ($script:ConfirmChoice -ceq 'go') }   # reponse par question
    $script:ConfirmChoice = if ($script:Go) { 'go' } elseif ($script:Alt) { 'alt' } else { 'close' }
    return $script:Go
}
function Get-DriveEditRefusal { return $script:BusyWhy }
function Get-AppBusy([switch]$Text) { return '' }
foreach ($n in 'Set-CalibScale', 'Update-WBoundUi', 'Update-SlowUi', 'Update-TargetDriveUi', 'Update-RsRules', 'Update-RsDrive', 'Update-RsFmtFound', 'Update-RsCalib', 'Update-CmpFmtFound', 'Reset-LibDat', 'Update-WritePlanUi', 'Update-PrecompForImage', 'Update-CurveButton', 'Update-SettingDependents', 'Update-PatternUi') { Set-Item -Path "function:script:$n" -Value { } }
function Set-JitterThresholds([int]$ok, [int]$watch) { $script:JitterOk = $ok; $script:JitterWatch = $watch }
$script:TNow = New-Object datetime(2026, 12, 23, 9, 0, 0)
function Get-Date {
    param([string]$Format)
    if ($Format) { return $script:TNow.ToString($Format, [System.Globalization.CultureInfo]::InvariantCulture) }
    return $script:TNow
}
$form = New-Object System.Windows.Forms.Form
$split = New-Object System.Windows.Forms.SplitContainer
$ctlNames = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
foreach ($v in (Get-Ast (Join-Path $mods '120-fn-configuration.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.VariableExpressionAst] }, $true)) { $n = [string]$v.VariablePath.UserPath; if ($n -cmatch '^(txt|chk|cmb|num|lbl)[A-Z]\w*$') { [void]$ctlNames.Add($n) } }
foreach ($n in 'cmbWProfile', 'chkWPrecomp', 'txtDev', 'cmbDrive', 'txtWFile', 'lblWCal') { [void]$ctlNames.Add($n) }
foreach ($n in @($ctlNames)) {
    $c = $null
    if ($n -like 'txt*') { $c = New-Object System.Windows.Forms.TextBox } elseif ($n -like 'chk*') { $c = New-Object System.Windows.Forms.CheckBox } elseif ($n -like 'cmb*') { $c = New-Object System.Windows.Forms.ComboBox } elseif ($n -like 'num*') { $c = New-Object System.Windows.Forms.NumericUpDown } else { $c = New-Object System.Windows.Forms.Label }
    Set-Variable -Name $n -Value $c -Scope Script
}
$pbWCal = New-Object System.Windows.Forms.ProgressBar
$cmbDrive.DropDownStyle = 'DropDownList'; [void]$cmbDrive.Items.AddRange([object[]]@($script:SettingDefs['drive'].Codes)); $cmbDrive.SelectedItem = 'A'
[void]$cmbWProfile.Items.AddRange([object[]]@('Auto', 'Standard 2 us', 'Long track', 'Manuel')); $cmbWProfile.SelectedIndex = 0
$script:DelayCtrls = [ordered]@{}; $script:GwFormats = @{ 'amiga.amigados' = $true }

# --- Donnees fabriquees -----------------------------------------------------------------------------------------------------
$XD = '05/11/2026 10:00'
function New-SkCurve([string]$fam, [int]$h, [string]$date) {
    return @{ Family = (Get-CalibFamilyName $fam); Head = $h; Drive = 'A'; Target = '0'; Date = $date; Model = 'M1'; Spec = "0=$(25 + $h):40=65"; Method = 'motif'; Version = '12.10'; Algo = 'seg1'; Calc = $script:CalibCalc; KeptFor = ''
              Breaks = [int[]]@(); Values = [int[]]@(0..79 | ForEach-Object { 25 + $h + $_ }); Cyls = [int[]]@(0, 40, 79); Ys = [double[]]@(40.5, 80.5, 119.5); Sig = [double[]]@(3.5, 3.5, 3.5); Kinds = [string[]]@('zero', 'zero', 'zero')
              Res = [double[]]@(0.5, -0.5, 0.25); Converged = $true; MaxX = 300; MaxNs = 400; Slope = 0.8; Bits = 100000; Test = 'fine'; Contra = [int[]]@(); DentLo = [int[]]@(); DentHi = [int[]]@(); DentNs = [double[]]@() }
}
function Set-SkCurves([string]$date = $XD) { foreach ($f in 'std', 'long') { foreach ($h in 0, 1) { Set-DriveCurve 'A>0' "$($f)_h$h" (New-SkCurve $f $h $date) } } }
function Clear-Sk {
    # Session neuve : memoire vide, copie de secours pas encore lue
    foreach ($n in 'DriveCurves', 'PatternTables', 'LevelShifts', 'TargetDrives', 'TargetRecal', 'LastTargetWrites', 'TargetRecalSince', 'DriveLast') { Set-Variable -Name $n -Value @{} -Scope Script }
    $script:PrecompCurves = @{}; foreach ($k in $script:CurveKeys) { $script:PrecompCurves[$k] = $null }
    $script:OldCalib = $null; $script:LevelBrands = @(); $script:ContentMeasures = @(); $script:LevelBrand = ''; $script:DriveReg = [ordered]@{}; $script:DriveChecked = ''; $script:DriveCur = ''
    $script:DriveRescued = $false; $script:DriveRescueText = $null; $script:DriveRescuePairs = $null; $script:DriveBlockKeep = $false
    $script:Restore = $null; $script:Cal = $null; $script:Rep = $null; $script:LastCfgSave = $null; $script:TargetWritePending = $null; $script:TargetRecalLegacy = $null
    $script:PatternRescue = $null; $script:PatternRescueSaid = ''; $script:Rep8 = $null
    $script:Log.Clear(); $script:MsgText = @(); $script:Ask = @(); $script:Go = $false; $script:Alt = $false; $script:BusyWhy = ''; $script:Lang = 'fr'
}
function Reset-Sk([string]$tag) {
    $d = Join-Path $here "cfg-$tag"
    if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force }
    [void](New-Item -ItemType Directory -Path $d)
    $script:ConfigFile = Join-Path $d 'GreaseweazleGUI.json'; $script:Resc = $script:ConfigFile + '.motifs'
    Clear-Sk; Set-SkCurves
}
function New-SkTable([string]$fam, [string]$at, [int]$v = 0, [string]$date = $XD) {
    $ns = ConvertTo-PatternNsText @(1..27 | ForEach-Object { $_ - 14.5 + $v }); $n = ConvertTo-PatternCountText @(1..27 | ForEach-Object { 1000 * $_ })
    $r = ConvertTo-PatternCoefText @(, @(1..9 | ForEach-Object { 1.0 }) + , @(1..9 | ForEach-Object { 1.1 })); $c = ConvertTo-PatternCoefText @(, @(1..9 | ForEach-Object { 0.2 }) + , @(1..9 | ForEach-Object { -0.1 }))
    return @{ V = 1; At = $at; Date = '20/11/2026 17:00'; Image = 'essai.ipf'; Calc = $script:CalibCalc; Rule = $script:TargetRule; XKey = @{ '0' = "$($fam)_h0"; '1' = "$($fam)_h1" }; XDate = @{ '0' = $date; '1' = $date }
              OTab = @{ '0' = -23.0; '1' = 4.0 }; R = $r; A = $c; B = $c; D = @{ '0.0' = $ns; '1.3' = $ns }; N = @{ '0.0' = $n; '1.3' = $n }; P = @{ '0.0' = 19; '1.3' = 15 }; Base = @{ '0.0' = $ns }; Reads = 2 }
}
function Set-SkBoth { $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-20 18:00:00'; $script:PatternTables['A>0|long'] = New-SkTable 'long' '2026-12-21 18:00:00' }
function Get-SkStore { return (@(foreach ($k in @($script:PatternTables.Keys | Sort-Object)) { "$k=$($script:PatternTables[$k].At)" }) -join ' ') }
function Get-SkJson { return ((Export-PatternTables) | ConvertTo-Json -Depth 10 -Compress) }
function Read-Sk([string]$p) { return ([System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) | ConvertFrom-Json) }
function Get-SkCopy([string]$k) { $q = (Read-Sk $script:Resc).tables.PSObject.Properties[$k]; if ($q) { return $q.Value }; return $null }
function Set-SkBlock([scriptblock]$do) { $o = Read-Sk $script:ConfigFile; & $do $o; [System.IO.File]::WriteAllText($script:ConfigFile, ($o | ConvertTo-Json -Depth 12), $utf8) }
$fS = Get-CalibFamilyName 'std'; $fL = Get-CalibFamilyName 'long'
$BS = "Table par motif A → 0 ($fS) reprise de la copie de secours (apprise le 20/12/2026 18:00)."
$BL = "Table par motif A → 0 ($fL) reprise de la copie de secours (apprise le 21/12/2026 18:00)."
# === fin du harnais

'--- S1 : ecriture de la copie'
Reset-Sk 's1'; $s1 = [bool](Save-Config); $n1 = Test-Path -LiteralPath $script:Resc
Clear-Sk; [void](Load-Config); $script:LastCfgSave = $null; [void](Save-Config)
Chk 'S1a' ($s1 -and -not $n1 -and -not (Test-Path -LiteralPath $script:Resc) -and -not [System.IO.File]::ReadAllText($script:ConfigFile).Contains('patternTables') -and (Get-LogN '*par motif*') -eq 0) 'configuration sans table, enregistree, relue, enregistree : aucun fichier .motifs, aucun bloc, aucune ligne'
Set-SkBoth; [void](Save-Config); $r = Read-Sk $script:Resc; $k = @($r.tables.PSObject.Properties | ForEach-Object { $_.Name }) -join ','
$same = (($r.tables.'A>0|std'.table | ConvertTo-Json -Depth 10 -Compress) -ceq ((Read-Sk $script:ConfigFile).write.patternTables.'A>0|std' | ConvertTo-Json -Depth 10 -Compress))
$script:TNow = $script:TNow.AddMinutes(5); $script:LastCfgSave = $null; [void](Save-Config); $r2 = Read-Sk $script:Resc
Chk 'S1b' ($k -ceq 'A>0|long,A>0|std' -and $same -and $r.tables.'A>0|std'.forgotten -ceq '' -and $null -eq $r.tables.'A>0|std'.previous -and [string]$r._comment -and [string]$r.version -ceq [string]$script:Version -and [string]$r2._saved -ceq [string]$r._saved) "deux tables : cles $k, table de meme forme que dans la configuration, ni oubliee ni precedente ; rien n a change : copie non reecrite"

'--- S2 : reprise au chargement'
Reset-Sk 's2'; Set-SkBoth; [void](Save-Config); $j0 = Get-SkJson; $cfg0 = [System.IO.File]::ReadAllText($script:ConfigFile)
$e2 = @()
foreach ($c in 'absent', 'vide') {
    [System.IO.File]::WriteAllText($script:ConfigFile, $cfg0, $utf8)
    if ($c -ceq 'absent') { Set-SkBlock { param($o) $o.write.PSObject.Properties.Remove('patternTables') } } else { Set-SkBlock { param($o) $o.write.patternTables = [pscustomobject]@{} } }
    Clear-Sk; [void](Load-Config)
    if ((Get-SkJson) -cne $j0 -or (Get-LogN '*reprise*') -ne 2 -or (Get-LogN $BS) -ne 1 -or (Get-LogN $BL) -ne 1) { $e2 += "$c : $(Get-SkStore) ; $(@($script:Log) -join ' | ')" }
    [void](Save-Config); if (-not [System.IO.File]::ReadAllText($script:ConfigFile).Contains('"patternTables"')) { $e2 += "$c : bloc pas enregistre" }
}
Chk 'S2a' ($e2.Count -eq 0) "configuration enregistree par une version qui ignore le bloc, et bloc vide : deux tables reprises a l identique, une ligne chacune, bloc de nouveau enregistre ; ecarts : $(if ($e2.Count) { $e2 -join ' // ' } else { 'aucun' })"
[System.IO.File]::WriteAllText($script:ConfigFile, $cfg0, $utf8)
Set-SkBlock { param($o) $o.write.patternTables.PSObject.Properties.Remove('A>0|long'); $o.write.patternTables.'A>0|std'.at = '2026-12-22 08:00:00' }
Clear-Sk; [void](Load-Config)
Chk 'S2b' ((Get-SkStore) -ceq 'A>0|long=2026-12-21 18:00:00 A>0|std=2026-12-22 08:00:00' -and (Get-LogN '*reprise*') -eq 1 -and (Get-LogN $BL) -eq 1) "une seule famille absente : elle seule reprise, l autre reste celle de la configuration ($(Get-SkStore))"
[System.IO.File]::WriteAllText($script:ConfigFile, $cfg0, $utf8); Clear-Sk; [void](Load-Config)
Chk 'S2c' ((Get-SkJson) -ceq $j0 -and (Get-LogN '*par motif*') -eq 0) 'configuration complete : rien de repris, aucune ligne'

'--- S3 : configuration illisible'
Reset-Sk 's3'; Set-SkBoth; [void](Save-Config); $cfg0 = [System.IO.File]::ReadAllText($script:ConfigFile); $res0 = [System.IO.File]::ReadAllText($script:Resc)
[System.IO.File]::WriteAllText($script:ConfigFile, '{ "write": { tronque', $utf8); Clear-Sk; [void](Load-Config); $a = Get-SkStore
$sv = [bool](Save-Config); $res1 = [System.IO.File]::ReadAllText($script:Resc); Clear-Sk; [void](Load-Config); $b = Get-SkStore; $script:LastCfgSave = $null; [void](Save-Config); $res2 = [System.IO.File]::ReadAllText($script:Resc)
Chk 'S3a' ($a -ceq '' -and $sv -and $b -ceq '' -and $res1 -ceq $res0 -and $res2 -ceq $res0) 'configuration illisible, enregistree de nouveau sans courbe ni table, relue : rien de repris sans la courbe croisee, copie intacte a l octet'
Set-SkCurves; [void](Save-Config); Clear-Sk; [void](Load-Config)
Chk 'S3b' ((Get-SkStore) -ceq 'A>0|long=2026-12-21 18:00:00 A>0|std=2026-12-20 18:00:00' -and (Get-LogN '*reprise*') -eq 2) 'courbes croisees revenues, de la meme date : les deux tables reprises au chargement suivant'

'--- S4 : copie illisible'
$e4 = @()
foreach ($c in @(@('tronquee', '{ "tables": { "A>0|std'), @('vide', ''), @('tables absentes', '{ "version": "1" }'), @('tables en texte', '{ "tables": "x" }'))) {
    Reset-Sk 's4'; [void](Save-Config); [System.IO.File]::WriteAllText($script:Resc, $c[1], $utf8); $o0 = [System.IO.File]::ReadAllText($script:Resc)
    Clear-Sk; $l = [bool](Load-Config); $script:LastCfgSave = $null; $s = [bool](Save-Config)
    if (-not $s -or $script:DriveCurves.Count -ne 4 -or $script:PatternTables.Count -ne 0 -or (Get-PatternStateText) -cne "aucune`nCopie de secours des tables illisible : voir le journal." -or (Get-LogN 'Copie de secours des tables par motif illisible (*) : *') -ne 1 -or [System.IO.File]::ReadAllText($script:Resc) -cne $o0) { $e4 += "$($c[0]) : $(@($script:Log) -join ' | ')" }
    Set-SkBoth; [void](Save-Config)
    $f4 = "$($script:Resc).illisible-20261223-090500"   # etape 12s : nom date (Copy-ConfigBad, heure figee), avant : « .illisible » ecrase a chaque fois
    if (-not (Test-Path -LiteralPath $f4) -or [System.IO.File]::ReadAllText($f4) -cne $o0 -or (Test-Path -LiteralPath ($script:Resc + '.illisible')) -or -not (Get-SkCopy 'A>0|std') -or (Get-LogN 'Copie de secours des tables par motif illisible gardée sous le nom GreaseweazleGUI.json.motifs.illisible-20261223-090500 ; une nouvelle la remplace.') -ne 1) { $e4 += "$($c[0]) : pas mise de cote" }
    # Une seconde copie illisible, a la meme seconde : la premiere reste
    [System.IO.File]::WriteAllText($script:Resc, 'seconde', $utf8); Clear-Sk; [void](Load-Config); Set-SkBoth; [void](Save-Config)
    if ([System.IO.File]::ReadAllText($f4) -cne $o0 -or -not (Test-Path -LiteralPath "$f4-2") -or [System.IO.File]::ReadAllText("$f4-2") -cne 'seconde') { $e4 += "$($c[0]) : copie precedente ecrasee" }
}
# Mise de cote impossible (simulee) : dite au journal, copie illisible intacte, configuration enregistree avec ses tables ; ensuite possible : mise de cote
Reset-Sk 's4b'; [void](Save-Config); [System.IO.File]::WriteAllText($script:Resc, 'illisible', $utf8); Clear-Sk; [void](Load-Config); Set-SkBoth
$cb4 = ${function:Copy-ConfigBad}; function Copy-ConfigBad([string]$path) { throw 'mise de cote impossible' }
$ea4 = $ErrorActionPreference; $ErrorActionPreference = 'Continue'; $s1 = [bool](Save-Config); $s2 = [bool](Save-Config); $ErrorActionPreference = $ea4
if (-not $s1 -or -not $s2 -or [System.IO.File]::ReadAllText($script:Resc) -cne 'illisible' -or $script:PatternTables.Count -ne 2 -or -not (Read-Sk $script:ConfigFile).write.patternTables -or (Get-LogN 'Copie de secours des tables par motif non écrite (*) : mise de cote impossible') -lt 1 -or (Get-LogN '*gardée sous le nom*')) { $e4 += "mise de cote impossible : $s1 $s2, $(@($script:Log) -join ' | ')" }
${function:Copy-ConfigBad} = $cb4; [void](Save-Config); if (-not (Test-Path -LiteralPath "$($script:Resc).illisible-20261223-090500") -or -not (Get-SkCopy 'A>0|std')) { $e4 += 'mise de cote de nouveau possible' }
Chk 'S4' ($e4.Count -eq 0) "copie tronquee, vide, sans tables, tables en texte : une ligne, rien de repris, courbes chargees, fichier intact ; avec une table a garder : illisible mise de cote, nouvelle copie ecrite ; ecarts : $(if ($e4.Count) { $e4 -join ' // ' } else { 'aucun' })"

'--- S5 : lecteur renomme'
Reset-Sk 's5'; Set-SkBoth; [void](Save-Config); $j0 = Get-SkJson
$m1 = Edit-DriveData 'A' 'ALPHA'; $m2 = Edit-DriveData '0' 'BETA'; [void](Save-Config); $k1 = @((Read-Sk $script:Resc).tables.PSObject.Properties | ForEach-Object { $_.Name }) -join ','; $st1 = Get-SkStore
Set-SkBlock { param($o) $o.write.PSObject.Properties.Remove('patternTables') }; Clear-Sk; [void](Load-Config); $st2 = Get-SkStore
$m3 = Edit-DriveData 'ALPHA' 'A'; $m4 = Edit-DriveData 'BETA' '0'; [void](Save-Config); $k2 = @((Read-Sk $script:Resc).tables.PSObject.Properties | ForEach-Object { $_.Name }) -join ','
Chk 'S5a' ($m1.Ok -and $m2.Ok -and $m3.Ok -and $m4.Ok -and $k1 -ceq 'ALPHA>BETA|long,ALPHA>BETA|std' -and $st2 -ceq $st1 -and $st2.StartsWith('ALPHA>BETA|long=') -and $k2 -ceq 'A>0|long,A>0|std' -and (Get-SkJson) -ceq $j0) "les deux lecteurs renommes : cles de la copie suivies ($k1), tables reprises sous le nouveau nom ; renommes en sens inverse : cles et tables du depart, aucune en double"
[void](Edit-DriveData 'A' ''); [void](Save-Config); $c5 = Get-SkCopy 'A>0|std'
Set-SkCurves; $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-22 10:00:00' 1; [void](Edit-DriveData 'A' 'ALPHA'); Set-SkCurves
$script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-22 12:00:00' 2; [void](Edit-DriveData 'ALPHA' ''); [void](Save-Config)
[void](Edit-DriveData 'A' 'ALPHA'); [void](Save-Config); $c6 = Get-SkCopy 'ALPHA>0|std'
Chk 'S5b' ($c5 -and [string]$c5.table.at -ceq '2026-12-20 18:00:00' -and $c6 -and [string]$c6.table.at -ceq '2026-12-22 12:00:00' -and [string]$c6.previous.at -ceq '2026-12-22 10:00:00' -and -not (Get-SkCopy 'A>0|std')) 'lecteur retire : la copie garde ses tables ; nom deja pris dans la copie : table deplacee gardee, celle de l ancien lecteur du meme nom devient la precedente'

'--- S6 : autre calcul, autre forme'
Reset-Sk 's6'; Set-SkBoth; [void](Save-Config)
$o = Read-Sk $script:Resc; $o.tables.'A>0|std'.table.calc = '99.1'; $o.tables.'A>0|long'.table.v = 2; $o.tables.'A>0|long'.table | Add-Member -NotePropertyName 'zz' -NotePropertyValue ([pscustomobject]@{ a = @(1, 2, 3) }); [System.IO.File]::WriteAllText($script:Resc, ($o | ConvertTo-Json -Depth 12), $utf8)
$w6 = @('A>0|std', 'A>0|long' | ForEach-Object { (Get-SkCopy $_).table | ConvertTo-Json -Depth 10 -Compress })
Set-SkBlock { param($q) $q.write.PSObject.Properties.Remove('patternTables') }; Clear-Sk; [void](Load-Config); $st = Get-SkStore; $lg = Get-LogN '*par motif*'
$script:PatternTables['1>0|std'] = New-SkTable 'std' '2026-12-22 10:00:00'; [void](Save-Config)
$g6 = @('A>0|std', 'A>0|long' | ForEach-Object { (Get-SkCopy $_).table | ConvertTo-Json -Depth 10 -Compress })
Chk 'S6' ($st -ceq '' -and $lg -eq 0 -and ($g6 -join '|') -ceq ($w6 -join '|') -and $g6[1].Contains('"zz":{"a":[1,2,3]}') -and (Get-SkCopy '1>0|std')) 'table d un autre calcul et table d une autre forme : pas reprises, gardees telles quelles quand la copie est reecrite'

'--- S7 : version precedente'
Reset-Sk 's7'; $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-20 18:00:00' 0; [void](Save-Config)
$script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-21 18:00:00' 1; [void](Save-Config); $c1 = Get-SkCopy 'A>0|std'
$script:LastCfgSave = $null; Clear-Sk; [void](Load-Config); $script:LastCfgSave = $null; [void](Save-Config); $c2 = Get-SkCopy 'A>0|std'
$script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-22 18:00:00' 2 '01/12/2026 10:00'; [void](Save-Config); $c3 = Get-SkCopy 'A>0|std'
Set-SkBlock { param($o) $o.write.PSObject.Properties.Remove('patternTables') }; Clear-Sk; [void](Load-Config)
Chk 'S7' ([string]$c1.table.at -ceq '2026-12-21 18:00:00' -and [string]$c1.previous.at -ceq '2026-12-20 18:00:00' -and [string]$c2.previous.at -ceq '2026-12-20 18:00:00' -and [string]$c3.previous.at -ceq '2026-12-21 18:00:00' -and (Get-SkStore) -ceq 'A>0|std=2026-12-21 18:00:00') 'table remplacee : l ancienne devient la precedente ; la meme table relue et enregistree ne la pousse pas dehors ; derniere apprise sur une autre courbe : la precedente, qui vaut, est reprise'

'--- S8 : oublier, reprendre'
Reset-Sk 's8'; Set-SkBoth; [void](Save-Config); $j0 = Get-SkJson; $act0 = Get-PatternTabAct 'A' '0'
$n0 = Invoke-PatternForget 'A' '0'; $q0 = $script:Ask[-1]
$script:Go = $true; $n1 = Invoke-PatternForget 'A' '0'; $c = Get-SkCopy 'A>0|std'; $act1 = Get-PatternTabAct 'A' '0'
$l1 = @($script:Log)[-1]; Clear-Sk; [void](Load-Config); $st = Get-SkStore; $lg = Get-LogN '*par motif*'
Chk 'S8a' ($act0 -ceq 'forget' -and $n0 -eq 0 -and $q0 -ceq "Oublier la table par motif A → 0 ? / Les écritures suivantes pour le lecteur 0 se feront sans table, jusqu'à ce qu'une autre soit apprise.`n`nUne copie de secours est gardée : « Reprendre… » la rétablit. / Oublier / " -and $n1 -eq 2 -and $l1 -ceq 'Table par motif A → 0 oubliée (2 famille(s)).' -and
           [string]$c.forgotten -match '^2026-12-23 09:' -and [string]$c.table.at -ceq '2026-12-20 18:00:00' -and $act1 -ceq 'resume' -and $st -ceq '' -and $lg -eq 0) "question refusee : rien ; acceptee : tables marquees et gardees dans la copie, bouton « Reprendre… » ; au chargement suivant : rien de repris. Question : « $($q0.Replace("`n", ' ')) »"
$n2 = Invoke-PatternResume 'A' '0'; $q2 = $script:Ask[-1]; $st2 = Get-SkStore
$script:BusyWhy = 'occupe'; $n3 = Invoke-PatternResume 'A' '0'; $m3 = $script:MsgText -join ''; $script:BusyWhy = ''
$script:Go = $true; $script:Log.Clear(); $n4 = Invoke-PatternResume 'A' '0'; $act4 = Get-PatternTabAct 'A' '0'; $c = Get-SkCopy 'A>0|std'
Chk 'S8b' ($n2 -eq 0 -and $st2 -ceq '' -and $n3 -eq 0 -and $m3 -ceq 'occupe' -and $n4 -eq 2 -and (Get-SkJson) -ceq $j0 -and $act4 -ceq 'forget' -and [string]$c.forgotten -ceq '' -and (Get-LogN $BS) -eq 1 -and
           $q2 -ceq "Reprendre la table par motif A → 0 ? / Tables de la copie de secours :`n- $fL : apprise le 21/12/2026 18:00.`n- $fS : apprise le 20/12/2026 18:00.`n`nRéglage coché, les écritures soignées d'une image IPF pour le lecteur 0 l'emploieront de nouveau. / Reprendre / ") "« Reprendre… » : refuse, occupe, accepte ; tables rendues a l identique, marque retiree. Question : « $($q2.Replace("`n", ' ')) »"
# Table apprise a tort : la precedente, encore valable, se choisit
$script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-22 18:00:00' 3; [void](Save-Config); [void](Invoke-PatternForget 'A' '0')
$script:Rep8 = @{ "Reprendre la table par motif A → 0 ($fL) ?" = 'go'; "Reprendre la table par motif A → 0 ($fS) ?" = 'alt' }; $n5 = Invoke-PatternResume 'A' '0'; $script:Rep8 = $null; $q5 = $script:Ask[-1]; $q5l = $script:Ask[-2]; $script:Go = $false; $st5 = Get-SkStore; $c = Get-SkCopy 'A>0|std'
Chk 'S8c' ($n5 -eq 2 -and $st5 -ceq 'A>0|long=2026-12-21 18:00:00 A>0|std=2026-12-20 18:00:00' -and [string]$c.table.at -ceq '2026-12-20 18:00:00' -and [string]$c.previous.at -ceq '2026-12-22 18:00:00' -and $q5.Contains("- $fS : apprise le 22/12/2026 18:00 ; autre version, apprise le 20/12/2026 18:00.") -and $q5.EndsWith(' / Reprendre celle du 22/12/2026 18:00 / Reprendre celle du 20/12/2026 18:00') -and $q5l.StartsWith("Reprendre la table par motif A → 0 ($fL) ?") -and $q5l.EndsWith(' / Reprendre / ')) "deux versions valables d une famille : elle a sa question, le bouton de l autre date rend l ancienne ; l autre famille a la sienne, l autre reste dans la copie ($st5)"
# Une famille seule a manquer ; plus rien de valable : la raison
$script:Alt = $false; $script:PatternTables.Remove('A>0|long'); $act6 = Get-PatternTabAct 'A' '0'; $script:Go = $true; $n6 = Invoke-PatternResume 'A' '0'
[void](Invoke-PatternForget 'A' '0'); Set-SkCurves '20/12/2026 10:00'; $script:MsgText = @(); $na = $script:Ask.Count; $n7 = Invoke-PatternResume 'A' '0'; $m7 = $script:MsgText -join ''
$WX = "ne peut pas être reprise : la courbe croisée A → 0 n'est plus celle de l'apprentissage, et aucune copie de la configuration ne la contient ; une nouvelle écriture « Soignée », mesurée par le lecteur cible, en fera apprendre une autre."
$script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-22 20:00:00' 4 '20/12/2026 10:00'; $script:Go = $false; $n8 = Invoke-PatternResume 'A' '0'; $q8 = $script:Ask[-1]
$script:PatternRescue.Items['A>0|long'].Table.calc = '99.1'; $w9 = @(Get-PatternRescueList 'A' '0' 'long')[0].Why; $script:PatternRescue.Items['A>0|long'].Table.v = 7; $w10 = @(Get-PatternRescueList 'A' '0' 'long')[0].Why
Chk 'S8d' ($act6 -ceq 'resume' -and $n6 -eq 1 -and $n7 -eq 0 -and $script:Ask.Count -eq $na + 1 -and $m7 -ceq "Tables de la copie de secours :`n- $fL : $WX`n- $fS : $WX" -and $n8 -eq 0 -and $q8.StartsWith('Table par motif A → 0 : rien à reprendre / ') -and $q8.EndsWith("La table encore en place n'est pas touchée. « Oublier… » la retire. / Oublier… / ") -and
           $w9 -ceq "le calcul de calibration a changé depuis l'apprentissage" -and $w10 -ceq "faite par une autre version de l'application, ou illisible") "une famille manquante : reprise seule ; courbe croisee refaite : raison dite, rien de repris ; autre famille en place : elle peut etre oubliee d ici ; raisons : « $w9 », « $w10 »"

# Marque « oubliee » : une par version. Table d une premiere courbe oubliee, autre courbe, autre table ; retour a la premiere
$X2 = '20/12/2026 10:00'; $e8 = @()
foreach ($c in 'oubliee', 'temoin') {
    Reset-Sk "s8e$c"; $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-20 18:00:00'; [void](Save-Config)
    if ($c -ceq 'oubliee') { $script:Go = $true; [void](Invoke-PatternForget 'A' '0') }
    Set-SkCurves $X2; $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-22 18:00:00' 1 $X2; [void](Save-Config); $k = Get-SkCopy 'A>0|std'
    Set-SkCurves; $script:LastCfgSave = $null; [void](Save-Config); Clear-Sk; [void](Load-Config); $u = [string]$script:PatternTables['A>0|std'].At; $w = '2026-12-22 18:00:00'; if ($c -ceq 'temoin') { $w = '2026-12-20 18:00:00' }
    if ($u -cne $w -or [string]$k.forgotten -cne '' -or ([string]$k.previousForgotten -cne '') -ne ($c -ceq 'oubliee')) { $e8 += "$c : $u, marques « $($k.forgotten) » « $($k.previousForgotten) »" }
    # Demandee, elle revient, et sa marque part
    if ($c -ceq 'oubliee') { $script:PatternTables = @{}; $script:Go = $true; $n = Invoke-PatternResume 'A' '0'; $k = Get-SkCopy 'A>0|std'; if ($n -ne 1 -or (Get-SkStore) -cne 'A>0|std=2026-12-20 18:00:00' -or [string]$k.forgotten -cne '') { $e8 += "reprise demandee : $n, $(Get-SkStore)" } }
}
# Deux versions valables, oubliees d un coup : aucune ne revient seule ; annuler l oubli retire les deux marques
Reset-Sk 's8f'; foreach ($i in 0, 1) { $script:PatternTables['A>0|std'] = New-SkTable 'std' "2026-12-2$i 18:00:00" $i; [void](Save-Config) }
$script:Go = $true; [void](Invoke-PatternForget 'A' '0'); $k1 = Get-SkCopy 'A>0|std'; Clear-Sk; [void](Load-Config); $u1 = Get-SkStore; $script:Go = $true; [void](Invoke-PatternResume 'A' '0'); $k2 = Get-SkCopy 'A>0|std'
if ([string]$k1.forgotten -ceq '' -or [string]$k1.previousForgotten -cne [string]$k1.forgotten -or $u1 -cne '' -or (Get-SkStore) -cne 'A>0|std=2026-12-21 18:00:00' -or [string]$k2.forgotten -or [string]$k2.previousForgotten) { $e8 += "deux versions : « $u1 », « $(Get-SkStore) », « $($k2.previousForgotten) »" }
Chk 'S8e' ($e8.Count -eq 0) "table oubliee devenue la version precedente : sa marque la suit, aucun retour de la courbe ne la reprend sans demande ; jamais oubliee : reprise ; ecarts : $(if ($e8.Count) { $e8 -join ' // ' } else { 'aucun' })"
# Deux familles a deux versions chacune : une question par famille, le choix de l une ne touche pas l autre
Reset-Sk 's8g'; foreach ($i in 0, 1) { $script:PatternTables['A>0|std'] = New-SkTable 'std' "2026-12-2$i 18:00:00" $i; $script:PatternTables['A>0|long'] = New-SkTable 'long' "2026-12-1$i 18:00:00" $i; [void](Save-Config) }
$script:Go = $true; [void](Invoke-PatternForget 'A' '0'); $g8 = @()
$hL = "Reprendre la table par motif A → 0 ($fL) ?"; $hS = "Reprendre la table par motif A → 0 ($fS) ?"
foreach ($c in @(@('go', 'alt', 'A>0|long=2026-12-11 18:00:00 A>0|std=2026-12-20 18:00:00', 2), @('alt', 'go', 'A>0|long=2026-12-10 18:00:00 A>0|std=2026-12-21 18:00:00', 2), @('', 'alt', 'A>0|std=2026-12-20 18:00:00', 1), @('', '', '', 0))) {
    $txt = [System.IO.File]::ReadAllText($script:Resc); $cf = [System.IO.File]::ReadAllText($script:ConfigFile); $script:Ask = @(); $script:Rep8 = @{ $hL = $c[0]; $hS = $c[1] }
    $n = Invoke-PatternResume 'A' '0'; $script:Rep8 = $null
    if ($n -ne $c[3] -or (Get-SkStore) -cne $c[2] -or $script:Ask.Count -ne 2 -or -not $script:Ask[0].StartsWith($hL) -or -not $script:Ask[1].StartsWith($hS) -or -not $script:Ask[1].EndsWith(' / Reprendre celle du 21/12/2026 18:00 / Reprendre celle du 20/12/2026 18:00')) { $g8 += "$($c[0]),$($c[1]) : $n, $(Get-SkStore), $($script:Ask -join ' // ')" }
    [System.IO.File]::WriteAllText($script:Resc, $txt, $utf8); [System.IO.File]::WriteAllText($script:ConfigFile, $cf, $utf8); Clear-Sk; [void](Load-Config)
}
Chk 'S8f' ($g8.Count -eq 0) "deux familles a deux versions : deux questions nommant la famille et la date de chaque version ; choix croises, une fenetre fermee, les deux ; ecarts : $(if ($g8.Count) { $g8 -join ' | ' } else { 'aucun' })"
# Lecteur renomme vers un nom deja pris, deux versions deplacees : celle qui sort de la copie est nommee
Reset-Sk 's8h'; Set-DriveCurve 'ALPHA>0' 'std_h0' (New-SkCurve 'std' 0 $XD); $script:PatternTables['ALPHA>0|std'] = New-SkTable 'std' '2026-12-19 09:00:00'; [void](Save-Config); [void](Edit-DriveData 'ALPHA' ''); [void](Save-Config)
foreach ($i in 0, 1) { $script:PatternTables['A>0|std'] = New-SkTable 'std' "2026-12-2$i 18:00:00" $i; [void](Save-Config) }; $script:Log.Clear(); [void](Edit-DriveData 'A' 'ALPHA'); [void](Save-Config); $k = Get-SkCopy 'ALPHA>0|std'
Chk 'S8g' ((Get-LogN "Copie de secours : table par motif ALPHA → 0 ($fS) apprise le 19/12/2026 09:00 retirée, le lecteur renommé en apportant deux versions sous le même nom.") -eq 1 -and [string]$k.table.at -ceq '2026-12-21 18:00:00' -and [string]$k.previous.at -ceq '2026-12-20 18:00:00') "nom deja pris dans la copie, deux versions deplacees : la table retiree est nommee au journal"

'--- S9 : copie impossible a ecrire'
Reset-Sk 's9'; [void](New-Item -ItemType Directory -Path $script:Resc); Set-SkBoth
$s = [bool](Save-Config); $h1 = [System.IO.File]::ReadAllText($script:ConfigFile).Contains('"patternTables"'); $null1 = ($null -eq $script:LastCfgSave); [void](Save-Config); $lg = Get-LogN 'Copie de secours des tables par motif non écrite (*) : *'
$script:Go = $true; $n = Invoke-PatternForget 'A' '0'; $st = Get-SkStore
Remove-Item -LiteralPath $script:Resc -Recurse; [void](Save-Config); $c = Get-SkCopy 'A>0|std'
Chk 'S9' ($s -and $h1 -and $null1 -and $lg -eq 1 -and $n -eq 0 -and $st -ceq 'A>0|long=2026-12-21 18:00:00 A>0|std=2026-12-20 18:00:00' -and ($script:MsgText -join '') -ceq "La copie de secours des tables par motif n'a pas pu être écrite (voir le journal) : rien n'est oublié." -and $c -and [string]$c.forgotten -ceq '') 'copie impossible a ecrire : configuration enregistree, une seule ligne, « Oublier… » n oublie rien et le dit ; obstacle leve : ecrite a l enregistrement suivant, sans marque'

'--- S10 : retour a une calibration precedente'
$e10 = @()
foreach ($c in 'reprise', 'oubliee') {
    Reset-Sk "s10$c"; Set-SkBoth; [void](Save-Config)
    if ($c -ceq 'oubliee') { $script:Go = $true; [void](Invoke-PatternForget 'A' '0') }
    $script:TNow = $script:TNow.AddMinutes(1); [void](Backup-ConfigBeforeRef @('A>0|std_h0', 'A>0|std_h1') 'replace')
    foreach ($h in 0, 1) { Set-DriveCurve 'A>0' "std_h$h" (New-SkCurve 'std' $h '20/12/2026 10:00') }
    $script:PatternTables = @{}; [void](Save-Config)
    $rd = @(); foreach ($f in @(Get-CalibBackFiles)) { $b = Read-CalibBackup $f; if ($b.Ok) { $rd += , $b } }
    $it = @(@(Get-CalibBackItems $rd) | Where-Object { [string]$_.EraDrive -eq 'A>0' -and [string]$_.Family -ceq 'std' })
    $script:Log.Clear(); $script:TNow = $script:TNow.AddMinutes(1); $ok = ($it.Count -ge 1 -and (Restore-CalibBack $it[0] -Confirmed))
    $w = 'A>0|std=2026-12-20 18:00:00'; if ($c -ceq 'oubliee') { $w = '' }
    $inCfg = [System.IO.File]::ReadAllText($script:ConfigFile).Contains('"patternTables"')
    if (-not $ok -or (Get-SkStore) -cne $w -or (Get-LogN $BS) -ne [int][bool]$w -or $inCfg -ne [bool]$w) { $e10 += "$c : retour $ok, $($it.Count) ligne(s), « $(Get-SkStore) », $(@($script:Log) -join ' | ')" }
}
Chk 'S10' ($e10.Count -eq 0) "courbe croisee retablie : sa table, et elle seule, reprise et enregistree avec elle ; table « oubliee » : pas reprise ; ecarts : $(if ($e10.Count) { $e10 -join ' // ' } else { 'aucun' })"
# S10d (12.15, etape 12p) : table du magasin melee de deux courbes (une seule tete vaut apres le retour), la complete dans la
# copie : le retour la reprend ; deux tetes deja servies, ou complete oubliee : rien ; jamais au demarrage
$e10d = @()
foreach ($c in @(@('melee', 'A>0|std=2026-12-20 18:00:00', 1), @('egale', 'A>0|std=2026-12-22 18:00:00', 0), @('oubliee', 'A>0|std=2026-12-22 18:00:00', 0))) {
    Reset-Sk "s10d$($c[0])"; $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-20 18:00:00'; [void](Save-Config)
    $script:TNow = $script:TNow.AddMinutes(1); [void](Backup-ConfigBeforeRef @('A>0|std_h0', 'A>0|std_h1') 'replace')
    $mix = New-SkTable 'std' '2026-12-22 18:00:00' 1; if ($c[0] -cne 'egale') { $mix.XDate['1'] = '20/12/2026 10:00' }
    foreach ($h in 0, 1) { Set-DriveCurve 'A>0' "std_h$h" (New-SkCurve 'std' $h '20/12/2026 10:00') }
    $script:PatternTables['A>0|std'] = $mix; [void](Save-Config)
    if ($c[0] -ceq 'oubliee') { $o = Read-Sk $script:Resc; $q = $o.tables.PSObject.Properties['A>0|std'].Value; if ($q.PSObject.Properties['previousForgotten']) { $q.previousForgotten = '22/12/2026' } else { $q | Add-Member -NotePropertyName previousForgotten -NotePropertyValue '22/12/2026' }; [System.IO.File]::WriteAllText($script:Resc, ($o | ConvertTo-Json -Depth 12), $utf8); $script:PatternRescue = $null }
    $rd = @(); foreach ($f in @(Get-CalibBackFiles)) { $b = Read-CalibBackup $f; if ($b.Ok) { $rd += , $b } }
    $it = @(@(Get-CalibBackItems $rd) | Where-Object { [string]$_.EraDrive -eq 'A>0' -and [string]$_.Family -ceq 'std' })
    $script:Log.Clear(); $script:TNow = $script:TNow.AddMinutes(1); $ok = ($it.Count -ge 1 -and (Restore-CalibBack $it[0] -Confirmed))
    if (-not $ok -or (Get-SkStore) -cne $c[1] -or (Get-LogN $BS) -ne $c[2]) { $e10d += "$($c[0]) : retour $ok, « $(Get-SkStore) », $(@($script:Log) -join ' | ')" }
}
Reset-Sk 's10dd'; $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-20 18:00:00'; [void](Save-Config)
$mix = New-SkTable 'std' '2026-12-22 18:00:00' 1; $mix.XDate['1'] = '20/12/2026 10:00'; $script:PatternTables['A>0|std'] = $mix; [void](Save-Config)
Clear-Sk; [void](Load-Config); if ((Get-SkStore) -cne 'A>0|std=2026-12-22 18:00:00') { $e10d += "demarrage : « $(Get-SkStore) »" }
Chk 'S10d' ($e10d.Count -eq 0) "retour a une calibration precedente : table melee de deux courbes remplacee par la complete de la copie ; table qui sert deja aux deux tetes, version oubliee, demarrage : rien ne change ; ecarts : $(if ($e10d.Count) { $e10d -join ' // ' } else { 'aucun' })"
Reset-Sk 's10e'; Set-SkBoth; [void](Save-Config)
$script:MsgText = @(); $script:DriveCurves['A|std'] = $script:DriveCurves['A>0|std_h0']; $script:Answer = 'Yes'; Reset-CalibProfiles; $script:Answer = 'OK'; [void](Save-Config); $mg = $script:MsgText -join ''; $st = Get-SkStore; $nc = $script:DriveCurves.Count; $c = Get-SkCopy 'A>0|std'
Clear-Sk; [void](Load-Config); $st2 = Get-SkStore
Chk 'S10b' ($st -ceq '' -and $nc -eq 0 -and $st2 -ceq '' -and $c -and [string]$c.forgotten -ceq '' -and [string]$c.table.at -ceq '2026-12-20 18:00:00' -and $mg.Contains("Les tables par motif apprises pour un lecteur cible (2) sont effacées aussi. Leur copie de secours est gardée : une table revient avec sa courbe croisée si « Revenir à une calibration précédente » la rétablit, et si la copie la garde encore (deux versions au plus).")) '« Effacer les calibrations » : fenetre exacte, magasin vide, rien de repris au chargement suivant (plus de courbe) ; la copie garde les tables, sans marque'

Reset-Sk 's10f'; [void](New-Item -ItemType Directory -Path $script:Resc); Set-SkBoth; $script:DriveCurves['A|std'] = $script:DriveCurves['A>0|std_h0']; $script:Answer = 'No'; Reset-CalibProfiles; $script:Answer = 'OK'; $mg = $script:MsgText -join ''
Chk 'S10c' ($mg.Contains("Les tables par motif apprises pour un lecteur cible (2) sont effacées aussi, et leur copie de secours n'a pas pu être écrite (voir le journal) : répondez Non pour les garder. Une fois effacées, seules des mesures par le lecteur cible en feront apprendre d'autres.") -and -not $mg.Contains('Leur copie de secours est gardée') -and $script:PatternTables.Count -eq 2 -and (Get-LogN 'Copie de secours des tables par motif non écrite (*) : *') -eq 1) '« Effacer les calibrations » sans copie possible : la fenetre le dit au lieu de promettre la copie ; « Non » garde tout'

'--- S11 : bouton, anglais'
Reset-Sk 's11'; $a0 = Get-PatternTabAct 'A' '0'; $a1 = Get-PatternTabAct 'A' ''; Set-SkBoth; $a2 = Get-PatternTabAct 'A' '0'; $a3 = Get-PatternTabAct '0' 'A'
$script:Go = $true; [void](Invoke-PatternForget 'A' '0'); $script:Lang = 'en'; $script:Log.Clear(); [void](Invoke-PatternResume 'A' '0'); $q = $script:Ask[-1]; $l = @($script:Log)[-1]; [void](Invoke-PatternForget 'A' '0'); $qf = $script:Ask[-1]; $script:Lang = 'fr'
Chk 'S11' ($a0 -ceq '' -and $a1 -ceq '' -and $a2 -ceq 'forget' -and $a3 -ceq '' -and $q.StartsWith('Restore the pattern table A → 0? / Tables in the backup copy:') -and $q.Contains(': learned on 21/12/2026 18:00.') -and $q.EndsWith('With the setting ticked, careful writes of an IPF image for drive 0 will use it again. / Restore / ') -and $l.EndsWith(' restored from the backup copy (learned on 20/12/2026 18:00).') -and $qf.Contains('A backup copy is kept: "Restore…" brings it back.')) "sans table ni copie, sans cible, autre sens : aucun role ; anglais : « $($q.Replace("`n", ' ')) »"

'--- S12 : configuration supprimee ou illisible, puis sa copie remise'
$e12 = @(); $LS = "Les tables par motif restent dans « GreaseweazleGUI.json.motifs », mais ne servent qu'avec les lecteurs et les courbes de leur apprentissage. Pour en retrouver 2, fermez l'application et mettez une copie de « GreaseweazleGUI.json.lecteurs-20261222-090000.bak » (même dossier) à la place de « GreaseweazleGUI.json »."
Reset-Sk 's12a'; [void](Load-Config); if ((Get-LogN '*par motif*') -ne 0) { $e12 += 'premier demarrage : ligne' }
foreach ($c in 'supprimee', 'illisible') {
    # Copie de la configuration faite avant l apprentissage : ses courbes, aucune table ; les tables viennent de la copie .motifs
    Reset-Sk "s12$c"; [void](Edit-DriveData 'A' 'ALPHA'); [void](Edit-DriveData '0' 'BETA'); [void](Save-Config); $bak = $script:ConfigFile + '.lecteurs-20261222-090000.bak'; [System.IO.File]::Copy($script:ConfigFile, $bak)
    foreach ($f in 'std', 'long') { $script:PatternTables["ALPHA>BETA|$f"] = New-SkTable $f '2026-12-20 18:00:00' }; [void](Save-Config); $st = Get-SkStore
    if ($c -ceq 'supprimee') { [System.IO.File]::Delete($script:ConfigFile) } else { [System.IO.File]::WriteAllText($script:ConfigFile, '{ "write": { tronque', $utf8) }
    Clear-Sk; $l = [bool](Load-Config); $n1 = Get-LogN $LS; $s1 = Get-SkStore; [void](Save-Config)
    [System.IO.File]::Copy($bak, $script:ConfigFile, $true); Clear-Sk; [void](Load-Config); $n2 = Get-LogN $LS; $s2 = Get-SkStore
    if ($l -or $n1 -ne 1 -or $s1 -cne '' -or $n2 -ne 0 -or -not $st -or $s2 -cne $st) { $e12 += "$c : charge $l, ligne $n1 puis $n2, « $s1 » puis « $s2 »" }
}
$script:Lang = 'en'; [System.IO.File]::Delete($script:ConfigFile); Clear-Sk; $script:Lang = 'en'; [void](Load-Config); $script:Lang = 'fr'; if ((Get-LogN 'The pattern tables remain in "GreaseweazleGUI.json.motifs", but only work with the drives*') -ne 1) { $e12 += "anglais : $(@($script:Log) -join ' | ')" }
Chk 'S12' ($e12.Count -eq 0) "configuration supprimee ou illisible, tables dans leur copie de secours : dit au demarrage, avec ce qu il faut faire ; copie de la configuration remise a sa place : les deux tables reviennent ; premier demarrage : rien ; ecarts : $(if ($e12.Count) { $e12 -join ' // ' } else { 'aucun' })"

'--- S13 : etape 12j, remedes possibles seulement'
# Copie de la configuration avec la courbe de la table, avec une autre courbe, aucune copie, copie illisible : « Revenir a une
# calibration precedente » conseille dans le premier cas seulement (table perimee du magasin, table de la copie de secours)
$b13 = @(); $sY = "la table ne vaut plus : courbe croisée ou calcul de calibration changé depuis l'apprentissage ; réapprenez-la avec le lecteur cible"; $sR = ', ou rétablissez sa courbe (« Revenir à une calibration précédente »)'
$wR = "la courbe croisée A → 0 n'est plus celle de l'apprentissage ; « Revenir à une calibration précédente » la rétablit"; $wN = $WX.Substring('ne peut pas être reprise : '.Length).TrimEnd('.')
foreach ($c in 'courbe', 'une tete', 'autre courbe', 'aucune copie', 'copie illisible', 'autre lecteur') {
    Reset-Sk 's13'; $bak = $script:ConfigFile + '.ref-20261222-090000.bak'
    if ($c -ceq 'autre courbe') { Set-SkCurves '18/12/2026 10:00' }; if ($c -ceq 'une tete') { $script:DriveCurves['A>0|std_h1'].Date = '18/12/2026 10:00' }
    [void](Save-Config); if ($c -cne 'aucune copie') { [System.IO.File]::Copy($script:ConfigFile, $bak) }; if ($c -ceq 'copie illisible') { [System.IO.File]::WriteAllText($bak, "{ `"date`": `"$XD`", tronque", $utf8) }
    if ($c -ceq 'autre lecteur') { [System.IO.File]::WriteAllText($bak, [System.IO.File]::ReadAllText($bak).Replace('A>0|', '1>0|').Replace('A\u003e0|', '1\u003e0|'), $utf8) }
    Set-SkCurves '20/12/2026 10:00'; $e = New-SkTable 'std' '2026-12-20 18:00:00'; $script:PatternTables['A>0|std'] = $e
    $s = [string](Test-PatternStale 'A' '0' 'std'); $w = [string](Get-PatternRescueWhy (ConvertTo-PatternCfg $e | ConvertTo-Json -Depth 12 | ConvertFrom-Json) 'A' '0' 'std'); $yes = @('courbe', 'une tete') -ccontains $c
    if ($s -cne $(if ($yes) { $sY + $sR } else { $sY }) -or $w -cne $(if ($yes) { $wR } else { $wN })) { $b13 += "$c : « $s », « $w »" }
}
Chk 'S13' ($b13.Count -eq 0) "« Revenir a une calibration precedente » conseille seulement si une copie contient la courbe de la table, meme pour une tete ; sinon : reapprendre ; ecarts : $(if ($b13.Count) { $b13 -join ' // ' } else { 'aucun' })"

# Configuration refaite : les tables de la copie de secours attendent des lecteurs absents
$b14 = @(); $aw = 'La copie de secours garde {0} table(s) apprise(s) avec des lecteurs absents de cette configuration.'; $aB = ' Pour en retrouver {0}, fermez l''application, gardez « GreaseweazleGUI.json » sous un autre nom, puis mettez à sa place une copie de « GreaseweazleGUI.json.lecteurs-20261222-090000.bak » : réglages et lecteurs redeviendront ceux de cette copie.'
$aN = " Aucune copie de la configuration ne contient leurs courbes : ces tables ne peuvent pas resservir. Une calibration croisée, une écriture « Soignée » d'une image IPF, puis sa mesure par le lecteur cible en feront apprendre d'autres."
foreach ($c in @(@('copie', "aucune`n$($aw -f 2)$($aB -f 2)"), @('copie d une famille', "aucune`n$($aw -f 2)$($aB -f 1)"), @('sans copie', "aucune`n$($aw -f 2)$aN"), @('une oubliee', "aucune`n$($aw -f 1)$($aB -f 1)"), @('autre calcul', "aucune`n$($aw -f 2)$aN"), @('lecteurs presents', 'aucune'), @('copie de secours absente', 'aucune'))) {
    Reset-Sk 's14'; [void](Edit-DriveData 'A' 'ALPHA'); [void](Edit-DriveData '0' 'BETA'); if ($c[0] -ceq 'copie d une famille') { foreach ($h in 0, 1) { $script:DriveCurves["ALPHA>BETA|long_h$h"].Date = '18/12/2026 10:00' } }
    $script:LastCfgSave = $null; [void](Save-Config); foreach ($x in @([System.IO.Directory]::GetFiles((Split-Path -Parent $script:ConfigFile), '*.bak'))) { [System.IO.File]::Delete($x) }
    if ($c[0] -cne 'sans copie') { [System.IO.File]::Copy($script:ConfigFile, $script:ConfigFile + '.lecteurs-20261222-090000.bak') }
    foreach ($f in 'std', 'long') { $t = New-SkTable $f '2026-12-20 18:00:00'; if ($c[0] -ceq 'autre calcul') { $t.Calc = '99.1' }; $script:PatternTables["ALPHA>BETA|$f"] = $t }; [void](Save-Config)
    if ($c[0] -ceq 'une oubliee') { $script:PatternRescue.Items['ALPHA>BETA|long'].Off = '2026-12-21 18:00:00'; [void](Save-PatternRescue @{}) }
    Clear-Sk; if ($c[0] -ceq 'lecteurs presents') { $script:DriveReg = New-DriveRegTable @(foreach ($r in @('ALPHA', 'A'), @('BETA', '0')) { @{ Name = $r[0]; Conn = $r[1]; Id = "$($r[1])1"; Created = '2026-12-01 10:00:00'; From = ''; At = '' } }) } else { [System.IO.File]::Delete($script:ConfigFile); [void](Load-Config) }
    if ($c[0] -ceq 'copie de secours absente') { [System.IO.File]::Delete($script:Resc); Clear-Sk }
    $s = @(foreach ($q in 1, 2) { Get-PatternStateText; $script:LastCfgSave = $null; [void](Save-Config) })   # toujours vrai apres un enregistrement
    if ($s[0] -cne $c[1] -or $s[1] -cne $c[1]) { $b14 += "$($c[0]) : « $($s -join ' » puis « ') »" }
}
Reset-Sk 's14e'; [void](Edit-DriveData 'A' 'ALPHA'); $script:PatternTables['ALPHA>0|std'] = New-SkTable 'std' '2026-12-20 18:00:00'; [void](Save-Config); foreach ($x in @([System.IO.Directory]::GetFiles((Split-Path -Parent $script:ConfigFile), '*.bak'))) { [System.IO.File]::Delete($x) }; Clear-Sk; $script:Lang = 'en'; $s = Get-PatternStateText; $script:Lang = 'fr'
if (-not $s.EndsWith('The backup copy keeps 1 table(s) learned with drives missing from this configuration. No copy of the configuration contains their curves: these tables cannot be used again. A cross calibration, a "Careful" write of an IPF image, then its measurement by the target drive will let others be learned.')) { $b14 += "anglais : « $s »" }
Chk 'S14' ($b14.Count -eq 0) "« Table apprise » : tables gardees pour des lecteurs absents, comptees, et copie de la configuration nommee si elle les rend ; « oubliees », lecteurs presents, sans copie de secours : rien ; ecarts : $(if ($b14.Count) { $b14 -join ' // ' } else { 'aucun' })"

# Configuration illisible : gardee avant le premier enregistrement, etape 12r : sous un nom date, jamais par-dessus une autre ;
# copie impossible : dit, chargement inchange (nom date plus long que la limite du disque)
$b15 = @(); Reset-Sk 's15'; $cf15 = $script:ConfigFile; $dir15 = Split-Path -Parent $cf15; function Get-SkIll { return @([System.IO.Directory]::GetFiles($dir15, 'GreaseweazleGUI.json.illisible*')) }
[void](Load-Config); [void](Save-Config); if (@(Get-SkIll).Count) { $b15 += 'configuration saine : copie' }; $seen15 = @()
foreach ($i in 1, 2) {
    $bad = "{ `"write`": { tronque $i é"; [System.IO.File]::WriteAllText($script:ConfigFile, $bad, $utf8); Clear-Sk; $l = [bool](Load-Config); [void](Save-Config)
    $new15 = @(Get-SkIll | Where-Object { $seen15 -cnotcontains $_ }); $seen15 += $new15
    if ($l -or $new15.Count -ne 1 -or $seen15.Count -ne $i -or [System.IO.File]::ReadAllText($new15[0]) -cne $bad -or (Get-LogN "Configuration illisible gardée sous le nom $([System.IO.Path]::GetFileName($new15[0])) ; le prochain enregistrement en écrira une nouvelle.") -ne 1 -or -not ([System.IO.File]::ReadAllText($script:ConfigFile) | ConvertFrom-Json).write) { $b15 += "essai $i" }
}
$script:ConfigFile = Join-Path $dir15 ('c' * 235 + '.json'); [System.IO.File]::WriteAllText($script:ConfigFile, '{ tronque', $utf8); Clear-Sk; $l = [bool](Load-Config); $script:ConfigFile = $cf15; if ($l -or (Get-LogN 'Configuration illisible non gardée : *') -ne 1) { $b15 += 'copie impossible' }
Chk 'S15' ($b15.Count -eq 0) "configuration illisible au demarrage : une copie datee a chaque fois, avant que l enregistrement la remplace ; ecarts : $(if ($b15.Count) { $b15 -join ' // ' } else { 'aucun' })"

# Vraies Add-NamedDrive et Remove-NamedDrive (112) : « Revenir a une calibration precedente » refuse ces copies ; le remede nomme
# est joue jusqu au bout. Sans copie : aucune promesse
$b16 = @(); $w16 = "- {0} : ne peut pas être reprise : la courbe croisée ALPHA → BETA n'est plus celle de l'apprentissage, mais une copie de la configuration la contient. Pour retrouver cette courbe et la table, fermez l'application, gardez « GreaseweazleGUI.json » sous un autre nom, puis mettez à sa place une copie de « {1} » : réglages et lecteurs redeviendront ceux de cette copie."
foreach ($c in 'lecteur recree', 'configuration refaite', 'sans copie') {
    Reset-Sk 's16'; $script:TNow = New-Object datetime(2026, 12, 1, 9, 0, 0); $r1 = Add-NamedDrive 'ALPHA' 'A' 'A'; $r2 = Add-NamedDrive 'BETA' '0' '0'; $script:TNow = New-Object datetime(2026, 12, 23, 9, 0, 0)
    foreach ($f in 'std', 'long') { $script:PatternTables["ALPHA>BETA|$f"] = New-SkTable $f '2026-12-20 18:00:00' }; $script:LastCfgSave = $null; [void](Save-Config); $st = Get-SkStore
    if ($c -ceq 'lecteur recree') { [void](Remove-NamedDrive 'BETA'); [void](Add-NamedDrive 'BETA' '0') }
    else {
        [System.IO.File]::Copy($script:ConfigFile, $script:ConfigFile + '.ref-20261222-090000.bak'); [System.IO.File]::Delete($script:ConfigFile); Clear-Sk; [void](Load-Config)
        [void](Add-NamedDrive 'ALPHA' 'A'); [void](Add-NamedDrive 'BETA' '0')
    }
    $script:LastCfgSave = $null; [void](Save-Config)
    if ($c -ceq 'sans copie') { foreach ($x in @([System.IO.Directory]::GetFiles((Split-Path -Parent $script:ConfigFile), '*.bak'))) { [System.IO.File]::Delete($x) } }
    $script:MsgText = @(); $n = Invoke-PatternResume 'ALPHA' 'BETA'; $m = $script:MsgText -join ''
    if (-not $r1.Ok -or -not $r2.Ok -or -not $st -or $n -ne 0 -or (Get-SkStore) -cne '') { $b16 += "$c : depart" }
    if ($c -ceq 'sans copie') { if (-not $m.Contains('aucune copie de la configuration ne la contient') -or $m.Contains('.bak')) { $b16 += "$c : « $m »" }; continue }
    $bk = [string][regex]::Match($m, '« (GreaseweazleGUI\.json\.[^ »]+\.bak) »').Groups[1].Value
    if (-not $bk -or $m -cne "Tables de la copie de secours :`n$($w16 -f $fL, $bk)`n$($w16 -f $fS, $bk)") { $b16 += "$c : « $m »"; continue }
    $script:Lang = 'en'; $we = @(Get-PatternRescueList 'ALPHA' 'BETA' 'std')[0].Why; $script:Lang = 'fr'; if (-not $we.StartsWith('the cross curve ALPHA → BETA is no longer the one it was learned on, but a copy of the configuration contains it.') -or -not $we.Contains("a copy of `"$bk`"")) { $b16 += "$c, anglais : « $we »" }
    [System.IO.File]::Copy((Join-Path (Split-Path -Parent $script:ConfigFile) $bk), $script:ConfigFile, $true); Clear-Sk; [void](Load-Config)
    if ((Get-SkStore) -cne $st -or -not (Test-PatternUsable (Get-PatternEntry 'ALPHA' 'BETA' 'std') 'ALPHA' 'BETA' 'std')) { $b16 += "$c, copie remise : « $(Get-SkStore) »" }
}
Chk 'S16' ($b16.Count -eq 0) "lecteur recree sous le meme nom, ou configuration refaite avec les memes noms : « Reprendre… » nomme la copie de la configuration qui contient la courbe, et cette copie remise rend les deux tables ; sans copie : reapprendre ; ecarts : $(if ($b16.Count) { $b16 -join ' // ' } else { 'aucun' })"

# Table standard en place, table long track oubliee : reprendre l une ou oublier l autre depuis la meme fenetre
$b17 = @(); $hR = 'Reprendre la table par motif A → 0 ?'; $hO = 'Oublier la table par motif A → 0 ?'; $kS = 'A>0|std=2026-12-20 18:00:00'; $kL = 'A>0|long=2026-12-21 18:00:00'
foreach ($c in @(@('go', '', "$kL $kS", 1, 1), @('alt', 'go', '', 0, 2), @('alt', 'close', $kS, 0, 2), @('close', '', $kS, 0, 1))) {
    Reset-Sk 's17'; Set-SkBoth; [void](Save-Config); $script:PatternTables.Remove('A>0|long'); $script:PatternRescue.Items['A>0|long'].Off = '2026-12-22 18:00:00'
    $script:Rep8 = @{ $hR = $c[0]; $hO = $c[1] }; $n = Invoke-PatternResume 'A' '0'; $script:Rep8 = $null; $q = [string]$script:Ask[0]
    if ($n -ne $c[3] -or (Get-SkStore) -cne $c[2] -or $script:Ask.Count -ne $c[4] -or -not $q.StartsWith("$hR / ") -or -not $q.EndsWith("La table encore en place n'est pas touchée. « Oublier… » la retire. / Reprendre / Oublier…")) { $b17 += "$($c[0]),$($c[1]) : $n, « $(Get-SkStore) », $($script:Ask -join ' // ')" }
}
Reset-Sk 's17v'; $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-20 18:00:00'; foreach ($i in 0, 1) { $script:PatternTables['A>0|long'] = New-SkTable 'long' "2026-12-1$i 18:00:00" $i; [void](Save-Config) }; $script:PatternTables.Remove('A>0|long')
$script:Alt = $true; $n = Invoke-PatternResume 'A' '0'; $q = [string]$script:Ask[0]; if ($n -ne 1 -or $script:Ask.Count -ne 1 -or (Get-SkStore) -cne "A>0|long=2026-12-10 18:00:00 $kS" -or -not $q.Contains("La table encore en place n'est pas touchée. Pour la retirer, reprenez d'abord celle-ci : le bouton redevient « Oublier… », qui retire les deux.")) { $b17 += "deux versions : $n, « $(Get-SkStore) », « $q »" }
if ((Get-PatternTabAct 'A' '0') -cne 'forget') { $b17 += 'deux versions : bouton' }
Chk 'S17' ($b17.Count -eq 0) "une famille a reprendre, l autre en place : « Reprendre… » permet aussi d « Oublier… » celle-ci, avec sa confirmation ; second bouton pris par une autre version : le texte dit comment faire ; ecarts : $(if ($b17.Count) { $b17 -join ' // ' } else { 'aucun' })"

# Etape 12l : tables de lecteurs absents, que « Table apprise » cite a chaque demarrage : « Oublier… » les marque dans la copie
$b18 = @(); $hA = 'Oublier les tables apprises avec des lecteurs absents ?'; $tA = "« Table apprise » ne les citera plus. Elles restent dans la copie de secours : quand ces lecteurs seront de nouveau dans la configuration, « Reprendre… » permettra de les rétablir, si leur courbe croisée est encore celle de l'apprentissage."
$bA = 'Oublier celles des lecteurs absents…'; $lA = 'Tables par motif apprises avec des lecteurs absents : {0} oubliée(s), gardée(s) dans la copie de secours.'
$script:TNow = New-Object datetime(2026, 12, 23, 9, 0, 0)
foreach ($n in 'Invoke-PatternForgetAway', 'Get-PatternAwayBtn') { if (-not (Get-Command $n -ErrorAction SilentlyContinue)) { Set-Item -Path "function:script:$n" -Value { return 0 } } }   # source d avant (contre-epreuve)
function Set-S18([switch]$Pair) {
    # Configuration ou le lecteur « GAMMA » a ete supprime ; -Pair : ALPHA -> BETA a encore ses tables
    Reset-Sk 's18'; $script:TNow = New-Object datetime(2026, 12, 1, 9, 0, 0); foreach ($r in @('ALPHA', 'A', 'A'), @('BETA', '0', '0'), @('GAMMA', '1', '')) { [void](Add-NamedDrive $r[0] $r[1] $r[2]) }; $script:TNow = New-Object datetime(2026, 12, 23, 9, 0, 0)
    foreach ($f in 'std', 'long') { foreach ($h in 0, 1) { Set-DriveCurve 'ALPHA>GAMMA' "$($f)_h$h" (New-SkCurve $f $h $XD) }; $script:PatternTables["ALPHA>GAMMA|$f"] = New-SkTable $f '2026-12-20 18:00:00'; if ($Pair) { $script:PatternTables["ALPHA>BETA|$f"] = New-SkTable $f '2026-12-21 18:00:00' } }
    $script:LastCfgSave = $null; [void](Save-Config); $script:S18Bak = [System.IO.File]::ReadAllBytes($script:ConfigFile); [void](Remove-NamedDrive 'GAMMA'); $script:LastCfgSave = $null; [void](Save-Config); $script:Log.Clear(); $script:Ask = @(); $script:MsgText = @()
}
Set-S18; $s0 = Get-PatternStateText; $p = Get-PatternTabPair 'ALPHA'; $p2 = Get-PatternTabPair ''; if (-not $s0.Contains('La copie de secours garde 2 table(s)') -or [string]$p.Act -cne 'away' -or [string]$p2.Act -cne 'away') { $b18 += "depart : « $s0 », bouton « $($p.Act) », « $($p2.Act) »" }
$c0 = [System.IO.File]::ReadAllText($script:Resc); $n = Invoke-PatternForgetAway; $q = [string]$script:Ask[0]; if ($n -ne 0 -or [System.IO.File]::ReadAllText($script:Resc) -cne $c0 -or (Get-PatternStateText) -cne $s0) { $b18 += "refusee : $n" }
if ($q -cne "$hA / Tables de la copie de secours :`n- ALPHA → GAMMA ($fL) : apprise le 20/12/2026 18:00.`n- ALPHA → GAMMA ($fS) : apprise le 20/12/2026 18:00.`n`n$tA / Oublier / ") { $b18 += "question : « $q »" }
$script:BusyWhy = 'occupe'; $n = Invoke-PatternForgetAway; $script:BusyWhy = ''; if ($n -ne 0 -or ($script:MsgText -join '') -cne 'occupe' -or $script:Ask.Count -ne 1) { $b18 += 'pendant une operation' }
$cf = [System.IO.File]::ReadAllText($script:ConfigFile); $script:Go = $true; $n = Invoke-PatternForgetAway; $script:Go = $false; $c = Get-SkCopy 'ALPHA>GAMMA|std'
if ($n -ne 2 -or (Get-PatternStateText) -cne 'aucune' -or (Get-PatternTabPair 'ALPHA') -or [string]$c.forgotten -notmatch '^2026-12-23 09:' -or [string]$c.table.at -cne '2026-12-20 18:00:00' -or @($script:Log)[-1] -cne ($lA -f 2) -or [System.IO.File]::ReadAllText($script:ConfigFile) -cne $cf) { $b18 += "acceptee : $n, « $(Get-PatternStateText) », « $(@($script:Log) -join ' // ') »" }
# Demarrages suivants, avec et sans configuration : plus rien ; lecteur recree : « Reprendre… » ; copie de la configuration remise : tables de retour
foreach ($i in 1, 2) { Clear-Sk; [void](Load-Config); $script:LastCfgSave = $null; [void](Save-Config); if ((Get-PatternStateText) -cne 'aucune' -or (Get-LogN '*par motif*')) { $b18 += "demarrage $i : « $(Get-PatternStateText) », « $(@($script:Log) -join ' // ') »" } }
[void](Add-NamedDrive 'GAMMA' '1'); foreach ($f in 'std', 'long') { foreach ($h in 0, 1) { Set-DriveCurve 'ALPHA>GAMMA' "$($f)_h$h" (New-SkCurve $f $h $XD) } }
$p = Get-PatternTabPair 'ALPHA'; $script:Go = $true; $n = Invoke-PatternResume 'ALPHA' 'GAMMA'; $script:Go = $false; if ([string]$p.Act -cne 'resume' -or $n -ne 2 -or (Get-SkStore) -cne 'ALPHA>GAMMA|long=2026-12-20 18:00:00 ALPHA>GAMMA|std=2026-12-20 18:00:00') { $b18 += "reprises : « $($p.Act) », $n, « $(Get-SkStore) »" }
Set-S18; $script:Go = $true; [void](Invoke-PatternForgetAway); $script:Go = $false; [System.IO.File]::WriteAllBytes($script:ConfigFile, $script:S18Bak); Clear-Sk; [void](Load-Config); if ((Get-SkStore) -cne 'ALPHA>GAMMA|long=2026-12-20 18:00:00 ALPHA>GAMMA|std=2026-12-20 18:00:00' -or (Get-PatternStateText).Contains('absents')) { $b18 += "configuration remise : « $(Get-SkStore) »" }
# Lecteur choisi qui a sa table : second bouton d « Oublier… », puis de « Reprendre… » ; la table en place ne bouge pas
Set-S18 -Pair; $hP = 'Oublier la table par motif ALPHA → BETA ?'; $st = Get-SkStore; $p = Get-PatternTabPair 'ALPHA'; $script:Rep8 = @{ $hP = 'alt'; $hA = 'go' }; $n = Invoke-PatternForget 'ALPHA' 'BETA'; $script:Rep8 = $null
if ([string]$p.Act -cne 'forget' -or -not ([string]$script:Ask[0]).EndsWith(" / Oublier / $bA") -or $n -ne 2 -or $script:Ask.Count -ne 2 -or (Get-SkStore) -cne $st -or (Get-PatternStateText).Contains('absents')) { $b18 += "second bouton d Oublier : $n, « $($script:Ask -join ' // ') »" }
$script:Ask = @(); [void](Invoke-PatternForget 'ALPHA' 'BETA'); if (-not ([string]$script:Ask[0]).EndsWith(' / Oublier / ')) { $b18 += 'second bouton sans objet' }
Set-S18 -Pair; $script:Go = $true; [void](Invoke-PatternForget 'ALPHA' 'BETA'); $script:Go = $false; $script:Ask = @(); $script:Rep8 = @{ 'Reprendre la table par motif ALPHA → BETA ?' = 'alt'; $hA = 'go' }; $n = Invoke-PatternResume 'ALPHA' 'BETA'; $script:Rep8 = $null
if ($n -ne 0 -or -not ([string]$script:Ask[0]).EndsWith(" / Reprendre / $bA") -or $script:Ask.Count -ne 2 -or (Get-SkStore) -cne '' -or (Get-PatternStateText) -cne 'aucune') { $b18 += "second bouton de Reprendre : $n, « $($script:Ask -join ' // ') »" }
Set-S18 -Pair; $script:Go = $true; [void](Invoke-PatternForget 'ALPHA' 'BETA'); $script:Ask = @(); foreach ($f in 'std', 'long') { foreach ($h in 0, 1) { Set-DriveCurve 'ALPHA>BETA' "$($f)_h$h" (New-SkCurve $f $h '22/12/2026 10:00') } }; $n = Invoke-PatternResume 'ALPHA' 'BETA'; $script:Go = $false
if ($n -ne 0 -or -not ([string]$script:Ask[0]).StartsWith('Table par motif ALPHA → BETA : rien à reprendre / ') -or -not ([string]$script:Ask[0]).EndsWith(" / $bA / ") -or $script:Ask.Count -ne 2 -or (Get-PatternStateText) -cne 'aucune') { $b18 += "rien a reprendre : $n, « $($script:Ask -join ' // ') »" }
# Copie qui ne peut pas s ecrire : rien n est oublie ; anglais ; aucune table absente : rien
Set-S18; [System.IO.File]::Delete($script:Resc); [void](New-Item -ItemType Directory -Path $script:Resc); $script:Go = $true; $n = Invoke-PatternForgetAway; $script:Go = $false; if ($n -ne 0 -or ($script:MsgText -join '') -cne "La copie de secours des tables par motif n'a pas pu être écrite (voir le journal) : rien n'est oublié." -or -not (Get-PatternStateText).Contains('garde 2 table(s)')) { $b18 += "copie non ecrite : $n, « $($script:MsgText -join ' // ') »" }
[System.IO.Directory]::Delete($script:Resc)
Set-S18; $script:Lang = 'en'; $script:Go = $true; $n = Invoke-PatternForgetAway; $script:Go = $false; $script:Lang = 'fr'; if ($n -ne 2 -or -not ([string]$script:Ask[0]).StartsWith("Forget the tables learned with missing drives? / Tables in the backup copy:`n- ALPHA → GAMMA (") -or -not ([string]$script:Ask[0]).Contains('"Learned table" will no longer mention them. They stay in the backup copy:') -or @($script:Log)[-1] -cne 'Pattern tables learned with missing drives: 2 forgotten, kept in the backup copy.') { $b18 += "anglais : « $($script:Ask -join ' // ') », « $(@($script:Log) -join ' // ') »" }
Reset-Sk 's18v'; Set-SkBoth; [void](Save-Config); $c0 = [System.IO.File]::ReadAllText($script:Resc); $script:Go = $true; $n = Invoke-PatternForgetAway; $script:Go = $false; if ($n -ne 0 -or $script:Ask.Count -or [System.IO.File]::ReadAllText($script:Resc) -cne $c0) { $b18 += 'aucune table absente' }
Reset-Sk 's18n'; [void](Save-Config); if ((Invoke-PatternForgetAway) -ne 0 -or (Get-PatternTabPair 'A') -or (Test-Path -LiteralPath $script:Resc)) { $b18 += 'sans copie de secours' }
Chk 'S18' ($b18.Count -eq 0) "tables de lecteurs absents : « Oublier… » actif, confirmation qui les nomme et dit comment les retrouver, marque dans la copie, ligne disparue, aussi aux demarrages suivants ; « Reprendre… » ou la configuration d avant les rendent ; accessible aussi depuis le couple du lecteur choisi ; ecarts : $(if ($b18.Count) { $b18 -join ' // ' } else { 'aucun' })"

# Niveau et pictogramme : « Reprendre… » informe, « Oublier… » avertit
Reset-Sk 's19'; Set-SkBoth; [void](Save-Config); $script:AskLook = @(); [void](Invoke-PatternForget 'A' '0'); $script:Go = $true; [void](Invoke-PatternForget 'A' '0'); $script:Go = $false; [void](Invoke-PatternResume 'A' '0'); $script:PatternTables['A>0|std'] = New-SkTable 'std' '2026-12-20 18:00:00'; $script:PatternRescue.Items['A>0|long'].Table.v = 7; [void](Invoke-PatternResume 'A' '0')
$k = $script:AskLook -join ', '; Chk 'S19' ($k -ceq 'warn warn, warn warn, info data, info data') "fenetre « Reprendre… », a reprendre ou non : information, pas alerte ; « Oublier… » : alerte ($k)"

# Rappel de mesure montre dans les pages (PatternEnd) : table reprise, plus rien n attend : seules restent les disquettes perdues
$b20 = @(); foreach ($c in @(@('sans disquette perdue', '', $true, ''), @('disquettes perdues', 'PERDUES', $true, 'PERDUES'), @('reprise refusee', '', $false, 'RAPPEL'))) {
    Reset-Sk 's20'; Set-SkBoth; [void](Save-Config); $script:Go = $true; [void](Invoke-PatternForget 'A' '0'); $script:Go = $c[2]
    $script:PatternEnd = @{ Text = 'RAPPEL'; Lost = $c[1]; Wait = $true; Img = 'a.ipf'; Tgt = '0' }; $n = Invoke-PatternResume 'A' '0'; $script:Go = $false; $t = [string]$script:PatternEnd.Text; $script:PatternEnd = $null
    if (($n -gt 0) -ne $c[2] -or $t -cne $c[3]) { $b20 += "$($c[0]) : $n, « $t »" }
}
Chk 'S20' ($b20.Count -eq 0) "« Reprendre… » : le rappel de mesure est refait, il ne demande plus une mesure devenue inutile ; disquettes perdues gardees ; ecarts : $(if ($b20.Count) { $b20 -join ' // ' } else { 'aucun' })"

"=== bilan logic-table-motif-secours : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
