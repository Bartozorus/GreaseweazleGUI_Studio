param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.12 finale (lot E) : page « Parametres » (148, 540, 120), maquette ui2-02 validee le 27/11/2026.
#  E1  categories et lignes : huit categories dans la liste, chaque ligne dans l une d elles, titre unique, description,
#      genre connu ; chaque categorie a au moins une ligne ;
#  E2  lignes liees a un reglage de la table : controle lie (Register-SettingCtl), elements d une liste repris de la liste
#      deja liee (meme nombre que les codes), bornes d un compteur ; la valeur suit Set-Setting et Set-Setting suit le
#      controle de la page ;
#  E3  lignes miroirs d un controle d onglet : valeur par defaut egale a celle de Set-Defaults (instructions reelles de
#      120) ; le controle de la page suit celui de l onglet et l inverse ;
#  E4  « modifie » et nombre de reglages differents de leur valeur par defaut : tout au defaut, un miroir change, un
#      reglage change, retour au defaut par le lien (Reset-SetRow) ;
#  E5  recherche : sans accents ni majuscules, plusieurs mots, aucun resultat (titre de la colonne, ligne « aucun ») ;
#      retour a la categorie ;
#  E6  disposition (Update-SetLayout reelle) a la taille par defaut et en grande fenetre, pour chaque categorie : lignes
#      empilees sans chevauchement dans la colonne, controle, lien et titre sans chevauchement dans leur ligne ;
#  E7  « Reinitialiser » de la barre et « Retablir les reglages par defaut » : un seul geste (Invoke-SettingsReset), corps
#      du gestionnaire de la barre d avant (question, Set-Defaults, Update-Library, Save-Config, journal).
#  E9  12.15 : « Passes d'effacement avant une ecriture soignee » (reglage eraseHfreqPasses) : theme Ecriture, compteur
#      de 1 a 16 a 8 par defaut, trouve par la recherche, « modifie » hors de 8, valeurs bornees, retour au defaut.
#  E11 12.15 rc2 (etape 7) : tailles minimale et par defaut de la fenetre, francais et anglais : titres entiers (sur
#      plusieurs lignes au besoin), descriptions a la hauteur que demande leur libelle ; etape 9 : case a gauche du lien
#      « modifie », titre entier.
#  E12 12.15 rc3 (etape 12) : « Table par motif pour le lecteur cible (images IPF, essai) » : decochee par defaut, titre et
#      description, place, recherche, « modifie » ; ligne « Table apprise » : etat du couple du bandeau (aucune, deux
#      familles), bouton « Oublier… » actif seulement avec une table, refus, confirmation refusee puis acceptee, place de
#      la valeur. Fonctions reelles de 143 pour la ligne ; magasin remplace par $script:PpTab. E6 et E11 : avec deux familles.
#  E13 12.16 : page d aide de la page « Parametres » (Get-HelpPage, 100 ; Get-SetHelpPage, 148) avec les vraies lignes : theme
#      Precompensation, recherche qui ne montre que les lignes de la table par motif, recherche large, autres themes.
# Instructions reelles de 540 (de la creation de la page a son choix de categorie), fonctions reelles de 148 et 120 ;
# controles des onglets remplaces par de vrais controles jamais affiches. Non couvert : rendu a l ecran.
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Get-PpAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path" }
    return $a
}
$sb = New-Object System.Text.StringBuilder
$fnAst = [System.Management.Automation.Language.FunctionDefinitionAst]
foreach ($fd in (Get-PpAst (Join-Path $mods '148-fn-page-parametres.ps1')).FindAll({ param($x) $x -is $fnAst }, $false)) { [void]$sb.AppendLine($fd.Extent.Text) }
$want120 = @('ConvertTo-SettingValue', 'Get-Setting', 'Set-SettingStore', 'Set-SettingCtlValue', 'Set-Setting', 'Register-SettingCtl', 'Reset-Settings')
$a120 = Get-PpAst (Join-Path $mods '120-fn-configuration.ps1')
$f120 = @{}; foreach ($fd in $a120.FindAll({ param($x) $x -is $fnAst }, $false)) { $f120[$fd.Name] = $fd }
foreach ($n in $want120) { [void]$sb.AppendLine($f120[$n].Extent.Text) }
$want143 = @('Get-PatternStateText', 'Test-PatternStored', 'Invoke-PatternForget', 'Get-PatternTabAct', 'Get-PatternPairs', 'Get-PatternTabPair', 'Get-PatternRescuePath', 'Get-PatternKey', 'Sync-PatternRescue', 'Save-PatternRescue', 'Get-PatternAwayLine', 'Get-PatternAwayTabs', 'Get-PatternAwayBtn')
foreach ($fd in (Get-PpAst (Join-Path $mods '143-fn-table-motif.ps1')).FindAll({ param($x) $x -is $fnAst }, $false)) { if ($want143 -contains $fd.Name) { [void]$sb.AppendLine($fd.Extent.Text) } }
# Table des reglages et ses dependances (040), telles quelles
$st040 = @((Get-PpAst (Join-Path $mods '040-etat-formats.ps1')).EndBlock.Statements)
foreach ($st in $st040) {
    if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and $st.Left.Extent.Text -match '^\$script:(SettingDefs(\[.*\])?|PrecompThresholdNs|JitterStdOk|JitterStdWatch|CalWarmupMinutes|ContentKMid|ContentKLow|ContentKeepMeasures|FluxSpliceOn)$') { [void]$sb.AppendLine($st.Extent.Text) }
}
# Instructions de la page dans 540 : de la creation de $tabSet au choix de la categorie de depart
$st540 = @((Get-PpAst (Join-Path $mods '540-ui-accueil-restauration-barre.ps1')).EndBlock.Statements | ForEach-Object { $_.Extent.Text })
$i0 = [array]::IndexOf($st540, @($st540 | Where-Object { $_.StartsWith("`$tabSet = New-TabPage (T 'Paramètres')") })[0])
$i1 = [array]::IndexOf($st540, '$lstSetCat.SelectedIndex = 1')
if ($i0 -lt 0 -or $i1 -le $i0) { throw "instructions de la page Parametres introuvables dans 540 ($i0, $i1)" }
$gen = Join-Path $here 'gen-pp-fonctions.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$genPage = Join-Path $here 'gen-pp-page.ps1'
[System.IO.File]::WriteAllText($genPage, (($st540[$i0..$i1]) -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($true)))

function Get-DriveIds { return , @('ALPHA', 'BETA', 'GAMMA') }   # d un bloc, comme la vraie (140)
# Bouchons et etat : theme, controles des onglets (valeurs de Set-Defaults posees plus bas), listes deja liees
function T([string]$s) { return $s }
$script:Lang = 'fr'
$script:Theme = @{ Accent = [System.Drawing.Color]::FromArgb(30, 100, 200); Accent2 = [System.Drawing.Color]::FromArgb(20, 60, 140); Muted = [System.Drawing.Color]::FromArgb(110, 116, 128) }
$script:Calls = New-Object System.Collections.Generic.List[string]
function Set-Btn($btn, [string]$glyph, [string]$style = 'normal') { }
function Set-Cue($tb, [string]$text) { $script:CueText = $text }
function Get-DlgButtonWidth([string]$text, [string]$glyph = '', [int]$min = 110) { return [math]::Max($min, 8 * $text.Length) }
function New-TabPage($text) { $p = New-Object System.Windows.Forms.TabPage; $p.Text = $text; return $p }
function Update-SettingDependents([string]$k) { $script:Calls.Add("dep $k") }
function Set-JitterThresholds([int]$ok, [int]$watch) { $ok = [math]::Max(30, [math]::Min(300, $ok)); $watch = [math]::Max($ok + 10, [math]::Min(600, $watch)); $script:JitterOk = $ok; $script:JitterWatch = $watch }
function Sync-DriveCombo { }
function Show-JitterSettings { $script:Calls.Add('Show-JitterSettings') }
function Select-LibDatFile { $script:Calls.Add('Select-LibDatFile') }
function Show-Tab($p) { $script:Calls.Add('Show-Tab ' + $p.Text) }
function Show-AppMessage([string]$text, [string]$title, [string]$buttons, [string]$icon) { $script:Calls.Add("Show-AppMessage $title"); return $script:AnswerReset }
function Set-Defaults { $script:Calls.Add('Set-Defaults') }
function Update-Library { $script:Calls.Add('Update-Library') }
function Save-Config { $script:Calls.Add('Save-Config'); return $true }
function Append-Log([string]$t) { $script:Calls.Add("log $t") }
# Magasin des tables par motif : $script:PpTab, famille -> date ; couple du bandeau ALPHA → BETA
$script:PpTab = @{}; $script:PpBusy = ''; $script:PpGo = $false; $script:PatternTables = @{}
function Set-PpTab($t) { $script:PpTab = $t; $script:PatternTables = @{}; foreach ($f in @($t.Keys)) { $script:PatternTables["ALPHA>BETA|$f"] = @{} } }
$cmbDrive = New-Object System.Windows.Forms.ComboBox; $cmbDrive.Text = 'ALPHA'
function Get-TargetDrive { return 'BETA' }
function Get-CalibFamilyName([string]$f) { if ($f -ceq 'long') { return 'Long track 1,89 us' }; return 'Standard 2 us' }
function Get-PatternEntry([string]$s, [string]$t, [string]$f) { if ($s -ceq 'ALPHA' -and $t -ceq 'BETA' -and $script:PpTab[$f]) { return @{ At = $script:PpTab[$f] } }; return $null }
function Get-PatternTable([string]$s, [string]$t, [string]$f, [int]$h) { if (Get-PatternEntry $s $t $f) { return @{ Has = @($true, $true, $true, $true) } }; return $null }
function Remove-PatternTable([string]$s, [string]$t) { $n = $script:PpTab.Count; Set-PpTab @{}; return $n }
function Invoke-PatternResume([string]$s, [string]$t) { $script:Calls.Add("reprise $s $t"); return 1 }
function Invoke-PatternForgetAway { $script:Calls.Add('oubli absents'); $script:PatternRescue = $null; $script:ConfigFile = ''; return 1 }   # etape 12l
function Get-PatternWant { }
function Find-PatternCopy { return @{ File = ''; N = 0 } }
function Get-DriveEditRefusal { return $script:PpBusy }
function Update-WritePlanUi { $script:Calls.Add('Update-WritePlanUi') }
function Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$GoText = '', [string]$Level = '', [string]$HelpPage = '') { $script:Calls.Add("Show-AppConfirm $Heading"); return $script:PpGo }
$script:Settings = @{}; $script:SettingCtl = @{}; $script:SettingOf = @{}; $script:DriveReg = @{}
$script:JitterOk = 120; $script:JitterWatch = 250
. $gen
$tabs = New-Object System.Windows.Forms.TabControl
$tabD = New-TabPage 'Délais'
function New-PpChk([string]$n) { $c = New-Object System.Windows.Forms.CheckBox; $c.Name = $n; return $c }
function New-PpNum([string]$n, [int]$min, [int]$max) { $c = New-Object System.Windows.Forms.NumericUpDown; $c.Name = $n; $c.Minimum = $min; $c.Maximum = $max; return $c }
$chkExpert = New-PpChk 'chkExpert'; $chkTime = New-PpChk 'chkTime'; $chkWPreErase = New-PpChk 'chkWPreErase'; $chkWEraseEmpty = New-PpChk 'chkWEraseEmpty'
$chkWPostCheck = New-PpChk 'chkWPostCheck'; $chkWZones = New-PpChk 'chkWZones'; $chkWNoVerify = New-PpChk 'chkWNoVerify'
$numWRetries = New-PpNum 'numWRetries' 0 99; $numWRepair = New-PpNum 'numWRepair' 0 9; $numRevs = New-PpNum 'numRevs' 1 20; $numRRetries = New-PpNum 'numRRetries' 0 99; $numCmpRetries = New-PpNum 'numCmpRetries' 0 99
# Listes et compteur deja lies dans les onglets (520, 530, 540) : leurs elements sont repris par la page
$bound = @{}
foreach ($k in 'levelBeforeWriteMode', 'precompProfile', 'calMode', 'alignPreset', 'restoreFormat', 'compareFormat') {
    $c = New-Object System.Windows.Forms.ComboBox; $c.DropDownStyle = 'DropDownList'
    foreach ($code in $script:SettingDefs[$k].Codes) { [void]$c.Items.Add("texte de $code") }
    Register-SettingCtl $k $c; $bound[$k] = $c
}
$numWWarmMin = New-Object System.Windows.Forms.NumericUpDown; $numWWarmMin.Minimum = 0; $numWWarmMin.Maximum = 30; $numWWarmMin.DecimalPlaces = 1; $numWWarmMin.Increment = 0.5
Register-SettingCtl 'warmMinutes' $numWWarmMin
Reset-Settings
# Valeurs de Set-Defaults (instructions reelles de 120) posees sur les controles des onglets
$defs = [ordered]@{}
foreach ($st in @($f120['Set-Defaults'].Body.EndBlock.Statements)) {
    $t = $st.Extent.Text
    if ($t -match '^\$(\w+)\.(Checked|Value) = (\$true|\$false|\d+)$') { $defs[$Matches[1]] = $(if ($Matches[3] -eq '$true') { $true } elseif ($Matches[3] -eq '$false') { $false } else { [int]$Matches[3] }) }
}
foreach ($n in @($defs.Keys)) { $v = Get-Variable -Name $n -ValueOnly -ErrorAction SilentlyContinue; if ($v -is [System.Windows.Forms.CheckBox]) { $v.Checked = [bool]$defs[$n] } elseif ($v -is [System.Windows.Forms.NumericUpDown]) { $v.Value = [decimal]$defs[$n] } }
. $genPage
$rows = @($script:SetRows)

'--- E1 : categories et lignes'
$cats = Get-SetCategories
$e1Bad = @()
foreach ($r in $rows) {
    if (-not $cats.Contains([string]$r.Cat)) { $e1Bad += "categorie de « $($r.Title) »" }
    if (@('chk', 'num', 'cmb', 'act') -notcontains $r.Kind) { $e1Bad += "genre de « $($r.Title) »" }
    if (-not ([string]$r.Desc).EndsWith('.')) { $e1Bad += "description de « $($r.Title) »" }
}
$dupT = @($rows | Group-Object { [string]$_.Title } | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
$emptyC = @($cats.Keys | Where-Object { $k = $_; @($rows | Where-Object { $_.Cat -eq $k }).Count -eq 0 })
Chk 'E1' ($cats.Count -eq 8 -and $lstSetCat.Items.Count -eq 8 -and $rows.Count -ge 25 -and $e1Bad.Count -eq 0 -and $dupT.Count -eq 0 -and $emptyC.Count -eq 0) "$($cats.Count) categories, $($rows.Count) lignes ; en defaut : $(if ($e1Bad.Count) { $e1Bad -join ', ' } else { 'aucune' }) ; titres en double : $($dupT.Count) ; categories vides : $(if ($emptyC.Count) { $emptyC -join ', ' } else { 'aucune' })"

'--- E2 : lignes liees a un reglage de la table'
$e2 = @()
foreach ($r in @($rows | Where-Object { $_.Src -is [string] })) {
    $k = [string]$r.Src; $d = $script:SettingDefs[$k]
    if (-not $d) { $e2 += "$k inconnu"; continue }
    if (@($script:SettingCtl[$k]) -notcontains $r.Ctl) { $e2 += "$k non lie" }
    if ($r.Kind -eq 'cmb' -and $r.Ctl.Items.Count -ne @($d.Codes).Count) { $e2 += "$k : $($r.Ctl.Items.Count) elements pour $(@($d.Codes).Count) codes" }
    if ($r.Kind -eq 'num' -and ([double]$r.Ctl.Minimum -ne [double]$d.Min -or [double]$r.Ctl.Maximum -ne [double]$d.Max)) { $e2 += "$k : bornes" }
    if ($r.Kind -eq 'chk' -and $d.Type -ne 'bool') { $e2 += "$k : case sur un reglage $($d.Type)" }
}
$rW = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'warmMinutes' })[0]
Set-Setting 'warmMinutes' 12.5; $a1 = ([double]$rW.Ctl.Value -eq 12.5 -and [double]$numWWarmMin.Value -eq 12.5)
$rW.Ctl.Value = 7; $a2 = ([double](Get-Setting 'warmMinutes') -eq 7 -and [double]$numWWarmMin.Value -eq 7)
$rM = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'measureAsk' })[0]
$rM.Ctl.SelectedIndex = 2; $a3 = ([string](Get-Setting 'measureAsk') -ceq 'nomeasure')
Set-Setting 'measureAsk' 'measure'; $a4 = ($rM.Ctl.SelectedIndex -eq 1 -and [object]::ReferenceEquals($rM.Ctl, $cmbSetMeasure) -and $cmbSetMeasure.Name -ceq 'cmbSetMeasure')
$rP = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'precompProfile' })[0]
$a5 = ([string]$rP.Ctl.Items[3] -ceq [string]$bound['precompProfile'].Items[3])
Set-Setting 'warmMinutes' 5.0; Set-Setting 'measureAsk' 'ask'
Chk 'E2' ($e2.Count -eq 0 -and $a1 -and $a2 -and $a3 -and $a4 -and $a5) "lignes de la table : $(@($rows | Where-Object { $_.Src -is [string] }).Count) ; ecarts : $(if ($e2.Count) { $e2 -join ', ' } else { 'aucun' }) ; Set-Setting vers la page ($a1), page vers le reglage et la liste de l onglet ($a2), liste de la fenetre de mesure ($a3, $a4), elements repris ($a5)"

'--- E3 : lignes miroirs d un controle d onglet'
$e3 = @()
foreach ($r in @($rows | Where-Object { $_.Src -isnot [string] -and $_.Kind -ne 'act' })) {
    $n = [string]$r.Src.Name
    if ($n -ceq 'chkExpert') { if ($null -ne $r.Def) { $e3 += 'chkExpert : defaut' }; continue }
    if (-not $defs.Contains($n)) { $e3 += "$n absent de Set-Defaults"; continue }
    if ($r.Kind -eq 'chk' -and [bool]$r.Def -ne [bool]$defs[$n]) { $e3 += "$n : defaut $($r.Def) au lieu de $($defs[$n])" }
    if ($r.Kind -eq 'num' -and [int]$r.Def -ne [int]$defs[$n]) { $e3 += "$n : defaut $($r.Def) au lieu de $($defs[$n])" }
}
$rR = @($rows | Where-Object { $_.Src -is [System.Windows.Forms.NumericUpDown] -and $_.Src.Name -ceq 'numWRepair' })[0]
$rZ = @($rows | Where-Object { $_.Src -is [System.Windows.Forms.CheckBox] -and $_.Src.Name -ceq 'chkWZones' })[0]
$numWRepair.Value = 5; $b1 = ($rR.Ctl.Value -eq 5)
$rR.Ctl.Value = 1; $b2 = ($numWRepair.Value -eq 1)
$chkWZones.Checked = $false; $b3 = (-not $rZ.Ctl.Checked)   # 12.13 rc3 : case cochee par defaut, le sens onglet vers page part de la decocher
$rZ.Ctl.Checked = $true; $b4 = $chkWZones.Checked
$b5 = ([decimal]$rR.Ctl.Maximum -eq $numWRepair.Maximum -and [decimal]$rR.Ctl.Minimum -eq $numWRepair.Minimum)
$numWRepair.Value = 3; $chkWZones.Checked = $true   # defauts rendus (12.13 rc3 : case des zones cochee par defaut)
Chk 'E3' ($e3.Count -eq 0 -and $b1 -and $b2 -and $b3 -and $b4 -and $b5) "miroirs : $(@($rows | Where-Object { $_.Src -isnot [string] -and $_.Kind -ne 'act' }).Count), defauts compares a Set-Defaults ($($defs.Count) valeurs) : $(if ($e3.Count) { $e3 -join ', ' } else { 'tous egaux' }) ; onglet vers page ($b1, $b3), page vers onglet ($b2, $b4), bornes ($b5)"

'--- E4 : modifie'
$lstSetCat.SelectedIndex = 1; Show-SetRows
$c0 = [string]$lblSetCount.Text; $m0 = @($rows | Where-Object { $_.IsMod }).Count
$numWRepair.Value = 2; $c1 = [string]$lblSetCount.Text; $m1 = $rR.IsMod
Set-Setting 'warmMinutes' 10; $c2 = [string]$lblSetCount.Text; $m2 = $rW.IsMod
Reset-SetRow $rR; Reset-SetRow $rW
# Case miroir : decochee dans l onglet, lien « modifie » : cochee dans l onglet et dans la page (12.13 rc3 : cochee par defaut)
$chkWZones.Checked = $false; $m5a = $rZ.IsMod; Reset-SetRow $rZ; $m5 = ($m5a -and $chkWZones.Checked -and $rZ.Ctl.Checked -and -not $rZ.IsMod)
$c3 = [string]$lblSetCount.Text; $m3 = (-not $rR.IsMod -and -not $rW.IsMod -and $numWRepair.Value -eq 3 -and [double](Get-Setting 'warmMinutes') -eq 5)
$rE = @($rows | Where-Object { $_.Src -is [System.Windows.Forms.CheckBox] -and $_.Src.Name -ceq 'chkExpert' })[0]
$chkExpert.Checked = $true; $m4 = (-not (Test-SetRowModified $rE))
$chkExpert.Checked = $false
Chk 'E4' ($m0 -eq 0 -and $c0 -ceq 'Réglages à leur valeur par défaut' -and $m1 -and $c1 -ceq '1 réglage différent de sa valeur par défaut' -and $m2 -and $c2 -ceq '2 réglages différents de leur valeur par défaut' -and $m3 -and $c3 -ceq $c0 -and $m4 -and $m5) "tout au defaut : « $c0 » ; passes de reecriture a 2 : « $c1 » ; prechauffage de 10 min : « $c2 » ; liens « modifie » : retour au defaut ($m3) ; mode expert sans valeur par defaut ($m4) ; case miroir ($m5)"

# E8 (relecture finale) : seuils de jitter : la page montre les valeurs de la table, bornees ensemble, et celles posees
# par la fenetre « Regler le jitter » (Set-JitterThresholds directe)
$rJo = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'jitterOk' })[0]
$rJw = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'jitterWatch' })[0]
$lstSetCat.SelectedIndex = 4; Show-SetRows
Set-JitterThresholds 90 180; Update-SetMods
$e8a = ($rJo.Ctl.Value -eq 90 -and $rJw.Ctl.Value -eq 180 -and $rJo.IsMod -and $rJw.IsMod)
Set-Setting 'jitterOk' 120; Set-Setting 'jitterWatch' 250
$rJw.Ctl.Value = 100
$e8b = ([int](Get-Setting 'jitterWatch') -eq 130 -and $rJw.Ctl.Value -eq 130)
$rJo.Ctl.Value = 245
$e8c = ([int](Get-Setting 'jitterWatch') -eq 255 -and $rJw.Ctl.Value -eq 255 -and $rJo.Ctl.Value -eq 245)
Set-Setting 'jitterOk' 120; Set-Setting 'jitterWatch' 250; Update-SetMods
$e8d = ($rJo.Ctl.Value -eq 120 -and $rJw.Ctl.Value -eq 250 -and -not $rJo.IsMod -and -not $rJw.IsMod)
$lstSetCat.SelectedIndex = 1; Show-SetRows
Chk 'E8' ($e8a -and $e8b -and $e8c -and $e8d) "seuils de jitter : fenetre « Regler le jitter » (90 / 180) montree ($e8a) ; 100 saisi sous un seuil sain de 120 : 130 montre ($e8b) ; seuil sain a 245 : l autre ligne passe a 255 ($e8c) ; retour au defaut ($e8d)"

'--- E5 : recherche'
$txtSetSearch.Text = 'PRECHAUFF'
$s1 = @($script:SetShown | ForEach-Object { $_.Cat } | Sort-Object -Unique) -join ','
$s1n = @($script:SetShown).Count; $h1 = [string]$lblSetHead.Text
$txtSetSearch.Text = 'JITTER strict'; $s2 = @($script:SetShown | ForEach-Object { $_.Title })
$txtSetSearch.Text = 'zzzz'; $s3 = (@($script:SetShown).Count -eq 0 -and $script:SetNone)
$txtSetSearch.Text = ''; $s4 = ([string]$lblSetHead.Text -ceq 'Écriture' -and -not $script:SetNone -and @($script:SetShown | Where-Object { $_.Cat -ne 'write' }).Count -eq 0)
Chk 'E5' ($s1 -ceq 'precomp,write' -and $s1n -ge 3 -and $h1 -ceq 'Recherche : « PRECHAUFF »' -and $s2.Count -eq 1 -and $s2[0] -ceq "Jitter maximal d'une piste saine, en ns" -and $s3 -and $s4) "« PRECHAUFF » : $s1n lignes ($s1), titre « $h1 » ; « JITTER strict » : $($s2 -join ' / ') ; « zzzz » : aucune ($s3) ; recherche videe : categorie Ecriture ($s4)"

'--- E6 : disposition'
$e6 = @()
Set-PpTab @{ std = '2026-12-23 10:00:00'; long = '2026-12-22 09:00:00' }   # valeur sur deux lignes, sous son titre
foreach ($size in @(@(852, 346), @(1772, 700))) {
    $tabSet.Size = New-Object System.Drawing.Size($size[0], $size[1])
    for ($cx = 0; $cx -lt 8; $cx++) {
        $lstSetCat.SelectedIndex = $cx; Show-SetRows
        $prev = $null
        foreach ($r in @($script:SetShown)) {
            $b = $r.Box; $w = "$($size[0])x$($size[1]) « $($r.Title) »"
            if ($prev -and $b.Top -ne $prev.Bottom) { $e6 += "$w empilement" }
            if ($b.Right -gt $pnlSetRows.ClientSize.Width) { $e6 += "$w deborde de la colonne" }
            if ($r.Ctl.Right -gt $b.Width - 8 -or $r.Mod.Right -gt $b.Width - 8) { $e6 += "$w controle ou lien hors de la ligne" }
            if (@('num', 'cmb') -contains $r.Kind -and ($r.Mod.Right -gt $r.Ctl.Left -or $r.Lbl.Right -gt $r.Mod.Left)) { $e6 += "$w titre, lien et controle se chevauchent" }
            # 12.15 rc3 : valeur longue ou sur plusieurs lignes : sous le titre et le bouton, au-dessus de la description
            $un = ($r.Kind -eq 'act' -and $r.Val.Top -ge $r.Lbl.Bottom -and $r.Val.Top -ge $r.Ctl.Bottom)
            if ($un -and ($r.Lbl.Right -gt $r.Ctl.Left -or $r.Val.Bottom -gt $r.LblD.Top -or $r.Val.Right -gt $b.Width - 8)) { $e6 += "$w valeur sous le titre mal placee" }
            if ($r.Act -ceq 'patTab' -and -not $un) { $e6 += "$w valeur de deux lignes a cote du titre" }
            if (-not $un -and $r.Kind -eq 'act' -and ($r.Lbl.Right -gt $r.Val.Left -or $r.Val.Right -gt $r.Ctl.Left)) { $e6 += "$w titre, valeur et bouton se chevauchent" }
            if (-not $un -and $r.Val -and $r.Val.Right -gt $r.Ctl.Left) { $e6 += "$w valeur sur le bouton" }
            if ($r.LblD.Top -lt $r.Ctl.Bottom -and $r.Kind -ne 'chk') { $e6 += "$w description sous le controle" }
            $prev = $b
        }
    }
}
Chk 'E6' ($e6.Count -eq 0) "huit categories a 852 x 346 et 1 772 x 700 (Update-SetLayout reelle) : $(if ($e6.Count) { ($e6 | Select-Object -First 6) -join ' ; ' } else { 'lignes empilees, rien ne deborde ni ne se chevauche' })"

'--- E7 : retour aux valeurs par defaut'
$bar = @($st540 | Where-Object { $_.StartsWith('$btnCfgReset.Add_Click(') })
$fnR = [string]((Get-PpAst (Join-Path $mods '148-fn-page-parametres.ps1')).FindAll({ param($x) $x -is $fnAst -and $x.Name -eq 'Invoke-SettingsReset' }, $false)[0].Extent.Text)
$script:AnswerReset = 'No'; $script:Calls.Clear(); Invoke-SettingsReset; $r7a = (@($script:Calls) -join '|') -ceq 'Show-AppMessage Réinitialiser les paramètres'
$script:AnswerReset = 'Yes'; $script:Calls.Clear(); $btnSetDefaults.PerformClick(); Invoke-SettingsReset
$one = 'Show-AppMessage Réinitialiser les paramètres|Set-Defaults|Update-Library|Save-Config|log Valeurs par défaut restaurées ; lecteurs et calibrations gardés, configuration réenregistrée.'
# bouton de la page puis appel direct : deux fois le meme geste
$r7b = (@($script:Calls) -join '|') -ceq ($one + '|' + $one)
Chk 'E7' ($bar.Count -eq 1 -and $bar[0].Contains('Invoke-SettingsReset') -and -not $bar[0].Contains('Set-Defaults') -and $fnR.Contains("Vos lecteurs et leurs calibrations ne sont pas touchés") -and $r7a -and $r7b) "« Reinitialiser » de la barre appelle Invoke-SettingsReset, qui porte la question et les gestes d avant ; Non : rien ($r7a) ; Oui : Set-Defaults, Update-Library, Save-Config, journal ($r7b)"

'--- E9 : passes d effacement avant une ecriture soignee (12.15)'
$r9 = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'eraseHfreqPasses' })
$t9 = "Passes d'effacement avant une écriture soignée"   # 12.15 rc3 : titre de la rc1 (une restauration n efface qu une fois)
$lstSetCat.SelectedIndex = 1; Show-SetRows
$g1 = ($r9.Count -eq 1 -and $r9[0].Cat -ceq 'write' -and $r9[0].Kind -ceq 'num' -and [string]$r9[0].Title -ceq $t9 -and [int]$r9[0].Ctl.Minimum -eq 1 -and [int]$r9[0].Ctl.Maximum -eq 16 -and [int]$r9[0].Ctl.Value -eq 8 -and -not $r9[0].IsMod)
$txtSetSearch.Text = 'passes effacement'; $f1 = @($script:SetShown | ForEach-Object { [string]$_.Title })
$txtSetSearch.Text = 'SOIGNEE'; $f2 = @($script:SetShown | ForEach-Object { [string]$_.Title })
$txtSetSearch.Text = 'effacement'; $f3 = @($script:SetShown | ForEach-Object { [string]$_.Title })
$txtSetSearch.Text = ''
$g2 = $false; $g3 = $false; $g4 = $false; $g5 = $false; $g6 = $false
if ($r9.Count -eq 1) {
    Set-Setting 'eraseHfreqPasses' 1; Update-SetMods; $g2 = ([int]$r9[0].Ctl.Value -eq 1 -and $r9[0].IsMod)
    $r9[0].Ctl.Value = 16; $g3 = ([int](Get-Setting 'eraseHfreqPasses') -eq 16)
    Set-Setting 'eraseHfreqPasses' 40; $g4 = ([int](Get-Setting 'eraseHfreqPasses') -eq 16 -and [int]$r9[0].Ctl.Value -eq 16)
    Set-Setting 'eraseHfreqPasses' 0; $g5 = ([int](Get-Setting 'eraseHfreqPasses') -eq 1 -and [int]$r9[0].Ctl.Value -eq 1)
    Reset-SetRow $r9[0]; Update-SetMods; $g6 = ([int](Get-Setting 'eraseHfreqPasses') -eq 8 -and [int]$r9[0].Ctl.Value -eq 8 -and -not $r9[0].IsMod)
}
# 12.15 rc3 : la ligne « Effacement renforce des pistes difficiles » (hardErase), juste apres, cite aussi les passes
Chk 'E9' ($g1 -and ($f1 -join '|') -ceq "$t9|Effacement renforcé des pistes difficiles" -and $f2 -contains $t9 -and $f3 -contains $t9 -and $g2 -and $g3 -and $g4 -and $g5 -and $g6) "ligne « $t9 » : theme Ecriture, compteur 1 a 16, 8 par defaut ($g1) ; recherche « passes effacement » : $($f1 -join ' / ') ; « SOIGNEE » et « effacement » la trouvent ($($f2 -contains $t9), $($f3 -contains $t9)) ; 1 : « modifie » ($g2) ; saisie 16 ($g3) ; 40 ramene a 16 ($g4), 0 a 1 ($g5) ; retour au defaut 8 ($g6)"
$r9b = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'hardErase' }); $h1 = $false; $h2 = $false; $h3 = $false
if ($r9b.Count -eq 1) {
    $h1 = ([bool]$r9b[0].Ctl.Checked -and -not $r9b[0].IsMod -and $r9b[0].Kind -ceq 'chk' -and [string]$r9b[0].Cat -ceq 'write')
    $r9b[0].Ctl.Checked = $false; Update-SetMods; $h2 = (-not (Get-Setting 'hardErase') -and $r9b[0].IsMod)
    Reset-SetRow $r9b[0]; Update-SetMods; $h3 = ([bool](Get-Setting 'hardErase') -and [bool]$r9b[0].Ctl.Checked)
}
Chk 'E9b' ($h1 -and $h2 -and $h3) "ligne « Effacement renforcé des pistes difficiles » : theme Ecriture, cochee par defaut ($h1) ; decochee, « modifie » ($h2) ; retour au defaut ($h3)"

'--- E10 : fin d ecriture et regularisation d une copie de flux (12.15 rc2, A1 et B4)'
$tA = "Placer la fin de l'écriture d'une copie de flux dans un espace vide"; $tB = "Régulariser le flux d'une copie de flux"
$rA = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'fluxSplice' }); $rB = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'restoreRegular' })
$e10 = @()
if ($rA.Count -ne 1 -or $rA[0].Cat -cne 'write' -or $rA[0].Kind -cne 'chk' -or [string]$rA[0].Title -cne $tA) { $e10 += "ligne fluxSplice : $($rA.Count)" }
if ($rB.Count -ne 1 -or $rB[0].Cat -cne 'read' -or $rB[0].Kind -cne 'chk' -or [string]$rB[0].Title -cne $tB) { $e10 += "ligne restoreRegular : $($rB.Count)" }
if ($rA.Count -eq 1 -and $rB.Count -eq 1) {
    $lstSetCat.SelectedIndex = 1; Show-SetRows
    foreach ($c in 0..($lstSetCat.Items.Count - 1)) { $lstSetCat.SelectedIndex = $c; Show-SetRows }
    Update-SetMods
    if (-not $rA[0].Ctl -or -not $rB[0].Ctl) { $e10 += 'cases non creees' }
    if ($rA[0].Ctl -and (-not $rA[0].Ctl.Checked -or $rA[0].IsMod)) { $e10 += 'fluxSplice non cochee par defaut' }
    if ($rB[0].Ctl -and ($rB[0].Ctl.Checked -or $rB[0].IsMod)) { $e10 += 'restoreRegular cochee par defaut' }
    if (-not [bool](Get-Setting 'fluxSplice') -or [bool](Get-Setting 'restoreRegular')) { $e10 += 'valeurs de la table' }
    if ($rA[0].Ctl) { $rA[0].Ctl.Checked = $false; if ([bool](Get-Setting 'fluxSplice') -or [bool]$script:FluxSpliceOn) { $e10 += 'case fluxSplice sans effet sur FluxSpliceOn' } }
    if ($rB[0].Ctl) { $rB[0].Ctl.Checked = $true; if (-not [bool](Get-Setting 'restoreRegular')) { $e10 += 'case restoreRegular sans effet' } }
    Reset-SetRow $rA[0]; Reset-SetRow $rB[0]; Update-SetMods
    if (-not [bool]$script:FluxSpliceOn -or [bool](Get-Setting 'restoreRegular')) { $e10 += 'remise au defaut' }
    $lstSetCat.SelectedIndex = 1; Show-SetRows
}
# Entrees anglaises : controle I1 de check-source (T est un bouchon ici)
Chk 'E10' ($e10.Count -eq 0) "lignes « $tA » (theme Ecriture, cochee par defaut, liee a FluxSpliceOn) et « $tB » (theme Lecture et restauration, decochee) ; ecarts : $(if ($e10.Count) { $e10 -join ', ' } else { 'aucun' })"

'--- E11 : textes entiers aux tailles de la fenetre (12.15 rc2, etape 7, rendu hors ecran)'
# Page aux tailles relevees au rendu hors ecran du 20/12/2026 : fenetre minimale (964 x 620 : page de 783 x 465) et taille
# par defaut (client 1 000 x 700 : page de 835 x 584) ; police de la fenetre (Segoe UI 9,75) ; chaque categorie, en
# francais puis en anglais (tables reelles 010 a 01x : titre et description de chaque ligne remplaces par leur entree
# anglaise) ; vraie Update-SetLayout. Titre d un compteur, d une liste ou d un bouton : entier, sur plusieurs lignes au
# besoin (hauteur au moins celle que le libelle demande a sa largeur) ; description a la hauteur que son libelle demande
# (GetPreferredSize) ; description sous le titre ; lignes empilees. rc2 avant l etape 7 : titre « Passes d'effacement avant
# une ecriture soignee ou une restauration » coupe a la taille minimale (416 px pour 338) ; derniere ligne de la
# description de « Adapter la precompensation a la longueur de chaque piste (images IPF) » coupee (170 px pour 178)
$i18nSave = $script:I18n
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' -File | Sort-Object Name)) { . $f.FullName }
function T([string]$s) { return $s }
$en11 = $script:I18n
$fontSave = $pnlSetRows.Font; $pnlSetRows.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
$e11 = @(); $n11 = 0; $tall = @(); $tallC = @()
# 12.15 rc3 : plus aucun titre reel sur deux lignes en francais (titre des passes d effacement raccourci) : titre d essai long
# sur cette ligne, en francais ; le titre anglais le remplace ensuite, et le titre reel est remis apres la boucle
$r9[0].Lbl.Text = "Titre d'essai assez long pour ne pas tenir sur une seule ligne à la taille minimale de la fenêtre"
foreach ($lg in 'fr', 'en') {
    if ($lg -eq 'en') { foreach ($r in $rows) { $r.DescFr = [string]$r.Desc; $tE = $en11[[string]$r.Title]; $dE = $en11[[string]$r.Desc]; if ($tE) { $r.Lbl.Text = $tE }; if ($dE) { $r.LblD.Text = $dE; $r.Desc = $dE }; if ($r.Mod) { $r.Mod.Text = [string]$en11['modifié'] } } }
    foreach ($size in @(@(783, 465), @(835, 584))) {
        $tabSet.Size = New-Object System.Drawing.Size($size[0], $size[1])
        for ($cx = 0; $cx -lt 8; $cx++) {
            $lstSetCat.SelectedIndex = $cx; Show-SetRows; Update-SetLayout
            $prev = $null
            foreach ($r in @($script:SetShown)) {
                $n11++; $w = "$lg $($size[0])x$($size[1]) « $($r.Lbl.Text) »"
                if ($r.Kind -ne 'chk') {
                    $need = $r.Lbl.GetPreferredSize((New-Object System.Drawing.Size($r.Lbl.Width, 0))).Height
                    if ($r.Lbl.PreferredWidth -gt $r.Lbl.Width -and $r.Lbl.Height -lt $need) { $e11 += "$w titre coupe ($($r.Lbl.PreferredWidth) px pour $($r.Lbl.Width), hauteur $($r.Lbl.Height) pour $need)" }
                    if ($r.Lbl.PreferredWidth -gt $r.Lbl.Width) { $tall += $w }
                    if ($r.LblD.Top -lt $r.Lbl.Bottom) { $e11 += "$w description sur le titre" }
                } else {
                    # Etape 9 : case (AutoSize) : bord droit avant le lien « modifie », hauteur de son titre a cette
                    # largeur, description dessous. rc2 : « Adapter la precompensation a la longueur de chaque piste
                    # (images IPF) » passait de 16 px sur le lien a la taille minimale
                    $cb = $r.Ctl; $cb.PerformLayout()
                    if ($cb.Right -gt $r.Mod.Left - 8) { $e11 += "$w case sur le lien ($($cb.Right) px pour $($r.Mod.Left - 8))" }
                    $cn = [System.Windows.Forms.TextRenderer]::MeasureText($cb.Text, $cb.Font, (New-Object System.Drawing.Size(($cb.Width - 18), 0)), ([System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix)).Height
                    if (-not $cb.AutoSize -and $cb.Height -lt $cn) { $e11 += "$w case trop basse ($($cb.Height) px pour $cn)" }
                    if ($cb.Height -lt 1.5 * $cb.Font.Height + 6 -and $cb.Width -lt $cb.GetPreferredSize([System.Drawing.Size]::Empty).Width) { $e11 += "$w case coupee ($($cb.Width) px)" }
                    if ($r.LblD.Top -lt $cb.Bottom) { $e11 += "$w description sur la case" }
                    if ($cb.Height -gt 1.5 * $cb.Font.Height + 6) { $tallC += $w }
                }
                if ($r.Val -and ([string]$r.Val.Text).Contains("`n") -and ($r.Val.Bottom -gt $r.LblD.Top -or $r.Val.Top -lt $r.Lbl.Bottom -or $r.Val.Right -gt $r.Box.Width - 8)) { $e11 += "$w valeur sur le titre ou la description" }
                $dn = $r.LblD.GetPreferredSize((New-Object System.Drawing.Size($r.LblD.Width, 0))).Height
                if ($r.LblD.Height -lt $dn) { $e11 += "$w description coupee ($($r.LblD.Height) px pour $dn)" }
                if ($r.Box.Height -lt $r.LblD.Bottom + 12) { $e11 += "$w ligne trop basse" }
                if ($prev -and $r.Box.Top -ne $prev.Bottom) { $e11 += "$w empilement" }
                $prev = $r.Box
            }
        }
    }
}
$tallMin = @(@('fr', 'en') | Where-Object { $lx = $_; @($tallC | Where-Object { $_.StartsWith("$lx 783x465") }).Count -ge 1 })   # case sur plusieurs lignes dans chaque langue
foreach ($r in $rows) { if ($r.Mod) { $r.Mod.Text = 'modifié' }; $r.Lbl.Text = [string]$r.Title; $r.Desc = [string]$r.DescFr; $r.LblD.Text = [string]$r.DescFr; $r.Remove('DescFr') }
$pnlSetRows.Font = $fontSave
$script:I18n = $i18nSave
$tabSet.Size = New-Object System.Drawing.Size(852, 346); $lstSetCat.SelectedIndex = 1; Show-SetRows
Chk 'E11' ($e11.Count -eq 0 -and $tall.Count -ge 1 -and $tallMin.Count -eq 2 -and [string]$en11['modifié'] -ceq 'modified') "$n11 lignes placees (huit categories, deux tailles, deux langues) ; cases sur plusieurs lignes : $(if ($tallC.Count) { $tallC -join ' ; ' } else { 'aucune' }) ; titres sur plusieurs lignes : $(if ($tall.Count) { ($tall | Select-Object -First 3) -join ' ; ' } else { 'aucun' }) ; ecarts : $(if ($e11.Count) { ($e11 | Select-Object -First 6) -join ' ; ' } else { 'aucun' })"

'--- E12 : table par motif (12.15 rc3)'
$tP = 'Table par motif pour le lecteur cible (images IPF, essai)'
$dP = "1. Écrivez une image IPF en « Soignée » pour le lecteur cible, disquette mesurée sur l'image à écrire avant l'écriture.`n2. Choisissez le lecteur cible dans la page « Lecteurs » (« Lecteur qui écrit les disquettes ») et mesurez cette disquette dans « Qualité & alignement » : « Complet (0-79) », têtes 0+1.`n3. Cliquez sur « Apprendre » : les écritures suivantes d'une image IPF pour ce lecteur déplacent chaque transition selon ses voisines.`nUne table sert à un type d'image, standard ou long track : apprenez les deux avant de rendre le lecteur cible, qui n'est ensuite plus nécessaire. Sans table apprise, rien ne change. Un autre lecteur peut lire ces disquettes un peu moins bien. Essayé sur un seul couple de lecteurs."
Set-PpTab @{}; $e12 = @()
$rP = @($rows | Where-Object { $_.Src -is [string] -and $_.Src -ceq 'patternTable' }); $rT = @($rows | Where-Object { [string]$_.Act -ceq 'patTab' })
if ($rP.Count -ne 1 -or $rT.Count -ne 1) { $e12 += "lignes : $($rP.Count), $($rT.Count)" } else {
    $rP = $rP[0]; $rT = $rT[0]
    $lstSetCat.SelectedIndex = [array]::IndexOf([string[]]@($cats.Keys), 'precomp'); Show-SetRows
    $ord = @($script:SetShown | ForEach-Object { [string]$_.Title }); $ic = [array]::IndexOf($ord, 'Calibration du lecteur')
    if ($ord[$ic + 1] -cne $tP -or $ord[$ic + 2] -cne 'Table apprise' -or $ic -lt 0) { $e12 += "ordre : $($ord -join ' / ')" }
    if ($rP.Kind -cne 'chk' -or [string]$rP.Desc -cne $dP -or $rT.Kind -cne 'act') { $e12 += 'genre ou description' }
    # Etape 12o : la liste du haut est masquee depuis la 12.12 : aucune ligne de la page, aucun texte montre n y renvoie
    if (@($rows | Where-Object { [string]$_.Desc -match 'en haut de la fen|lecteur [^.;]*en haut' }).Count -or -not [string]::Concat($rT.Desc).Contains('dans la page « Lecteurs » (« Lecteur qui écrit les disquettes »)')) { $e12 += 'renvoi a la liste du haut' }
    foreach ($d in $rP, $rT) { $x = [string]$en11[[string]$d.Desc]; if (-not $x.Contains('on the "Drives" page ("Drive that writes the disks")') -or $x -match 'top of') { $e12 += "anglais : $x" } }
    if (-not $rP.Ctl.Checked -or $rP.IsMod -or -not [bool](Get-Setting 'patternTable') -or -not [bool]$script:SettingDefs['patternTable'].Def) { $e12 += 'pas cochee par defaut' }
    $rP.Ctl.Checked = $false; if ([bool](Get-Setting 'patternTable') -or -not $rP.IsMod) { $e12 += 'case sans effet' }
    Reset-SetRow $rP; if (-not [bool](Get-Setting 'patternTable') -or $rP.IsMod) { $e12 += 'remise au defaut' }
    $txtSetSearch.Text = 'motif'; if (@($script:SetShown | ForEach-Object { [string]$_.Title }) -notcontains $tP) { $e12 += 'recherche « motif »' }
    $txtSetSearch.Text = 'TABLE apprise oublier'; if (@($script:SetShown).Count -ne 1 -or -not [object]::ReferenceEquals(@($script:SetShown)[0], $rT)) { $e12 += 'recherche de la table apprise' }
    $txtSetSearch.Text = ''
    if ([string]$rT.Val.Text -cne 'aucune' -or $rT.Ctl.Enabled -or [string]$rT.Ctl.Text -cne 'Oublier…' -or $rT.Val.Top -ge $rT.Lbl.Bottom) { $e12 += "sans table : « $($rT.Val.Text) », bouton $($rT.Ctl.Enabled)" }
    Set-PpTab @{ std = '2026-12-23 10:00:00'; long = '2026-12-22 09:00:00' }; Update-SetMods
    if ([string]$rT.Val.Text -cne "ALPHA → BETA : Standard 2 us, 8 zone(s), apprise le 23/12/2026`nALPHA → BETA : Long track 1,89 us, 8 zone(s), apprise le 22/12/2026" -or -not $rT.Ctl.Enabled -or $rT.Val.Top -lt $rT.Lbl.Bottom -or $rT.Val.Bottom -gt $rT.LblD.Top) { $e12 += "deux familles : « $($rT.Val.Text) »" }
    # Meme etat quel que soit le lecteur choisi ; bouton pour la cible aussi, grise pour un lecteur sans table
    $v0 = [string]$rT.Val.Text; $en = @(foreach ($d in 'BETA', 'GAMMA', 'ALPHA') { $cmbDrive.Text = $d; Update-SetMods; "$($rT.Ctl.Enabled) $([string]$rT.Val.Text -ceq $v0)" }) -join ','
    if ($en -cne 'True True,False True,True True') { $e12 += "selon le lecteur choisi : $en" }
    $script:Calls.Clear(); $script:PpBusy = 'occupe'; $rT.Ctl.PerformClick(); $c1 = @($script:Calls) -join '|'
    $script:Calls.Clear(); $script:PpBusy = ''; $rT.Ctl.PerformClick(); $c2 = @($script:Calls) -join '|'; $n2 = $script:PpTab.Count
    $script:Calls.Clear(); $script:PpGo = $true; $rT.Ctl.PerformClick(); $c3 = @($script:Calls) -join '|'
    $qF = 'Show-AppConfirm Oublier la table par motif ALPHA → BETA ?'
    if ($c1 -cne 'Show-AppMessage Table par motif' -or $c2 -cne $qF -or $n2 -ne 2 -or $c3 -cne "$qF|log Table par motif ALPHA → BETA oubliée (2 famille(s)).|Save-Config|Update-WritePlanUi") { $e12 += "oubli : « $c1 », « $c2 », « $c3 »" }
    if ([string]$rT.Val.Text -cne 'aucune' -or $rT.Ctl.Enabled -or $rT.Val.Top -ge $rT.Lbl.Bottom) { $e12 += 'ligne pas remise a jour apres l oubli' }
    # Tables dans la seule copie de secours : le meme bouton devient « Reprendre… », assez large, puis redevient « Oublier… »
    $script:ConfigFile = 'x'; $script:PatternRescue = @{ Path = 'x.motifs'; Items = @{ 'ALPHA>BETA|long' = @{ Off = ''; Table = @{}; Prev = $null } }; Text = ''; Why = '' }; Update-SetMods
    $script:Calls.Clear(); $rT.Ctl.PerformClick()
    if ($rT.Ctl.Text -cne 'Reprendre…' -or -not $rT.Ctl.Enabled -or $rT.Ctl.Width -lt (Get-DlgButtonWidth 'Reprendre…' '' 110) -or @($script:Calls)[0] -cne 'reprise ALPHA BETA') { $e12 += "reprise : « $($rT.Ctl.Text) », $(@($script:Calls) -join '|')" }
    Set-PpTab @{ std = '2026-12-23 10:00:00' }; Update-SetMods; if ($rT.Ctl.Text -cne 'Reprendre…') { $e12 += 'une famille seule en copie : pas « Reprendre… »' }
    Set-PpTab @{ std = '2026-12-23 10:00:00'; long = '2026-12-22 09:00:00' }; Update-SetMods; if ($rT.Ctl.Text -cne 'Oublier…' -or -not $rT.Ctl.Enabled) { $e12 += 'retour a « Oublier… »' }
    $script:ConfigFile = ''; $script:PatternRescue = $null; Set-PpTab @{}; Update-SetMods; if ($rT.Ctl.Enabled) { $e12 += 'bouton actif sans table ni copie' }
    # Etape 12l : tables d un lecteur absent, sans table pour le lecteur choisi : « Oublier… » actif, agit sur elles, puis grise
    $script:ConfigFile = 'x'; $script:PatternRescue = @{ Path = 'x.motifs'; Items = @{ 'ALPHA>OMEGA|long' = @{ Off = ''; Table = @{}; Prev = $null } }; Text = ''; Why = '' }; Update-SetMods; $en = "$($rT.Ctl.Enabled) $($rT.Ctl.Text)"
    $script:Calls.Clear(); $rT.Ctl.PerformClick(); if ($en -cne 'True Oublier…' -or @($script:Calls)[0] -cne 'oubli absents' -or $rT.Ctl.Enabled) { $e12 += "lecteurs absents : $en, « $(@($script:Calls) -join '|') », puis $($rT.Ctl.Enabled)" }
    $script:ConfigFile = ''; $script:PatternRescue = $null; Update-SetMods
}
Chk 'E12' ($e12.Count -eq 0) "« $tP » : cochee par defaut, apres « Calibration du lecteur », description, « modifie », recherche ; « Table apprise » : aucune puis deux familles, bouton, refus pendant une operation, question refusee, acceptee ; tables dans la seule copie de secours : « Reprendre… » ; ecarts : $(if ($e12.Count) { $e12 -join ' ; ' } else { 'aucun' })"

'--- E13 : page d aide selon les lignes montrees (12.16)'
$e13 = @(); $e13i = @()
$fHp = @((Get-PpAst (Join-Path $mods '100-fn-interface.ps1')).FindAll({ param($x) $x -is $fnAst -and $x.Name -ceq 'Get-HelpPage' }, $false))
if ($fHp.Count -ne 1 -or -not (Get-Command -Name 'Get-SetHelpPage' -CommandType Function -ErrorAction SilentlyContinue)) { $e13 += 'Get-HelpPage ou Get-SetHelpPage absente' } else {
    $genHp = Join-Path $here 'gen-pp-aide.ps1'
    [System.IO.File]::WriteAllText($genHp, $fHp[0].Extent.Text, (New-Object System.Text.UTF8Encoding($true)))
    . $genHp
    $tabsKeep = $tabs; $tabs = [pscustomobject]@{ SelectedTab = $tabSet }
    for ($cx = 0; $cx -lt $cats.Count; $cx++) {
        $k = [string]@($cats.Keys)[$cx]; $lstSetCat.SelectedIndex = $cx; Show-SetRows
        $w = $(if ($k -ceq 'precomp') { 'Précompensation-et-calibration' } else { 'Premiers-pas' })
        $g = Get-HelpPage; if ($g -cne $w) { $e13 += "theme $k : « $g » au lieu de « $w »" }
    }
    foreach ($q in @(@('table « lecteurs »', 2, 'Table-par-motif'), @('table apprise oublier', 1, 'Table-par-motif'), @('lecteur', 0, 'Premiers-pas'), @('préchauffer calibration complète', -2, 'Premiers-pas'), @('zzzz', -1, 'Premiers-pas'))) {
        $txtSetSearch.Text = $q[0]; $sh = @($script:SetShown); $nT = @($sh | Where-Object { [string]$_.Src -ceq 'patternTable' -or [string]$_.Act -ceq 'patTab' }).Count
        # D abord : la recherche montre bien ce que le cas suppose (2 ou 1 : lignes de la table seules ; 0 : d autres aussi ;
        # -2 : lignes du theme Precompensation seules, hors de la table : une recherche garde la page habituelle ; -1 : rien)
        $okQ = $(if ($q[1] -gt 0) { $sh.Count -eq $q[1] -and $nT -eq $q[1] } elseif ($q[1] -eq 0) { $sh.Count -gt $nT -and $nT -ge 1 } elseif ($q[1] -eq -2) { $sh.Count -ge 1 -and $nT -eq 0 -and @($sh | Where-Object { [string]$_.Cat -cne 'precomp' }).Count -eq 0 } else { $sh.Count -eq 0 })
        $e13i += "« $($q[0]) » : $($sh.Count) ligne(s), dont $nT de la table"
        $g = Get-HelpPage; if (-not $okQ -or $g -cne $q[2]) { $e13 += "recherche « $($q[0]) » ($($sh.Count) lignes, $nT de la table) : « $g » au lieu de « $($q[2]) »" }
    }
    $txtSetSearch.Text = ''; $tabs = $tabsKeep; $lstSetCat.SelectedIndex = 1; Show-SetRows
}
Chk 'E13' ($e13.Count -eq 0) "page d aide : theme Precompensation, lignes de la table seules, autres themes, recherche large ou sans resultat ; $($e13i -join ' ; ') ; ecarts : $(if ($e13.Count) { $e13 -join ' ; ' } else { 'aucun' })"

$nk = if ($script:Fail) { ' ; non conformes : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-page-parametres : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
