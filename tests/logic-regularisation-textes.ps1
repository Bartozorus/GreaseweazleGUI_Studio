param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3 : textes du reglage « Regulariser le flux d une copie de flux » (restoreRegular) selon ce qui est fait : fonctions
# et instructions reelles extraites des modules par l arbre syntaxique, ecrites dans un fichier de travail puis chargees par
# dot-source ; controles WinForms jamais affiches ; lecteurs « ALPHA » (avec une courbe) et « BETA » (sans courbe) fabriques.
#  T1 regles de la page de restauration ; T2 note de l infobulle du cadre 2 ; T3 bouton « Courbe » (etat et courbes) ; T4 la page
#     suit le reglage (Update-SettingDependents) ; T5 hauteur des regles : pas plus de lignes que la copie secteur
#  T6 fenetre de confirmation et titre du journal (Start-Restore) ; T7 journal de Start-RestoreWrite ; T8 journal de
#     Start-ImageWrite (coche avec et sans courbe, rien de regularise, decoche, original reconnu) ; T9 raison du lecteur
#     cible, note du profil, segment du resume ; T10 rapport ; T11 ecran de fin ; T12 description et infobulle ; T13 aucune
#     ligne du journal ne dit « telle quelle » ou « sans precompensation » d un flux regularise avec une courbe
#  T14 recensement par l arbre syntaxique des textes « exacte », « tel quel », « sans precompensation » (liste fermee)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$m = Join-Path $Wt 'src/modules'
foreach ($f in @(Get-ChildItem -LiteralPath $m -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    if (-not $ok) { $script:Fail++; $script:FailIds += $id }
    '{0,-5} {1,-12} {2}' -f $id, $(if ($ok) { 'conforme' } else { 'NON CONFORME' }), $d
}
function Get-List($a) { $x = @($a); if ($x.Count -eq 0) { return 'aucun' }; return ($x -join ' ; ') }

# --- Fonctions et instructions reelles ------------------------------------------------------------------------------------
$fa = @{}
foreach ($n in '120-fn-configuration', '140-fn-ecriture', '145-fn-onglet-ecriture', '150-fn-pistes-densite', '220-fn-profil-precomp', '230-fn-calib-courbe', '260-fn-calib-rapide', '270-fn-calib-complete', '300-fn-restauration') {
    $tok = $null; $err = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $m "$n.ps1"), [ref]$tok, [ref]$err)
    foreach ($fd in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)) { $fa[$fd.Name] = $fd }
}
function Get-One([string]$fn, [string]$type, [string]$start) {
    # Instruction la plus large de la fonction $fn, par son type et son debut ; erreur si elle est absente
    $h = @($fa[$fn].Body.FindAll({ param($x) $x.GetType().Name -eq $type -and $x.Extent.Text.StartsWith($start) }, $true) | Sort-Object { $_.Extent.Text.Length } -Descending)
    if ($h.Count -eq 0) { throw "$fn : instruction absente : $start" }
    return $h[0].Extent.Text
}
$code = New-Object System.Collections.Generic.List[string]
foreach ($n in 'Get-RestoreFormat', 'Get-RsCalibText', 'Get-RestoreTargetInfo', 'Get-RestorePlan', 'Update-RsCalib', 'Update-RsRules', 'Get-RsCurveSet', 'Test-RegularCurve', 'Get-RegularPrecText', 'Get-RestoreRegularInfo',
    'Write-RestoreReport', 'Get-RestoreStem', 'Update-SettingDependents', 'Test-RestoreRegularWanted', 'Test-RawFluxWrite', 'Get-TargetWriteInfo', 'Get-DriveFamilyCurves', 'Get-CurveDate', 'Get-CalibFamilyName',
    'Format-CalDuration', 'Test-HdFormat', 'Get-LevelBeforeWriteKind') { if (-not $fa[$n]) { throw "fonction absente : $n" }; $code.Add($fa[$n].Extent.Text) }
# Start-Restore : phrase du mode (fenetre de confirmation et titre du journal)
$code.Add("function Get-RtModeText([string]`$fmt) {`r`n" + (Get-One 'Start-Restore' 'AssignmentStatementAst' '$modeTxt = ') + "`r`nreturn `$modeTxt`r`n}")
# Start-RestoreWrite : decision, lignes de la mesure, ligne des regles d ecriture
$code.Add("function Invoke-RtWrite(`$r) {`r`n" + ((@(
    (Get-One 'Start-RestoreWrite' 'AssignmentStatementAst' '$r.Regular = $false'), (Get-One 'Start-RestoreWrite' 'AssignmentStatementAst' '$r.RegNo = '''''),
    (Get-One 'Start-RestoreWrite' 'IfStatementAst' 'if ($r.Mode -eq ''flux'') { $r.Regular'), (Get-One 'Start-RestoreWrite' 'AssignmentStatementAst' '$measure = -not $r.OnOriginal'),
    (Get-One 'Start-RestoreWrite' 'AssignmentStatementAst' '$skipFmt = '), (Get-One 'Start-RestoreWrite' 'IfStatementAst' 'if ($r.Mode -eq ''flux'' -and $r.RegNo'),
    (Get-One 'Start-RestoreWrite' 'IfStatementAst' 'if ($r.Mode -eq ''flux'' -and $r.Regular'), (Get-One 'Start-RestoreWrite' 'AssignmentStatementAst' '$r.Plan = if'),
    (Get-One 'Start-RestoreWrite' 'IfStatementAst' 'if ($r.Plan -eq ''flux'')'))) -join "`r`n") + "`r`n}")
# Start-ImageWrite : lignes de l image flux avant et apres la preparation ($fw : FluxWrite qu elle laisse), ligne « Ecriture lente »
$code.Add("function Invoke-RtImage(`$fw) {`r`n`$sp = @{ Flux = `$true }; `$heads = @(0, 1); `$headPc = @{ 0 = ''; 1 = '' }`r`n" + ((@(
    (Get-One 'Start-ImageWrite' 'AssignmentStatementAst' '$regAsk = '), (Get-One 'Start-ImageWrite' 'IfStatementAst' 'if ($sp.Flux -and -not $regAsk)'), '$script:FluxWrite = $fw',
    (Get-One 'Start-ImageWrite' 'IfStatementAst' 'if ($script:Restore -and $script:Restore.Regular -and -not'), (Get-One 'Start-ImageWrite' 'IfStatementAst' 'if ($regAsk -and $sp.Flux)'),
    (Get-One 'Start-ImageWrite' 'AssignmentStatementAst' '$none = (T ''aucune'')'), (Get-One 'Start-ImageWrite' 'IfStatementAst' 'if ($regAsk -and $script:Restore.Regular -and $script:FluxWrite.Prec)'),
    (Get-One 'Start-ImageWrite' 'PipelineAst' 'Append-Log ((T "Écriture lente :'))) -join "`r`n") + "`r`n}")
$code.Add("function Get-RtProfNote([string]`$path) {`r`n" + (Get-One 'Update-PrecompForImage' 'AssignmentStatementAst' '$fxNote = ') + "`r`nreturn `$fxNote`r`n}")
$code.Add("function Get-RtVerify([string]`$img, [string]`$fmt) {`r`n`$r = @{ Verify = @{ NoVerify = `$false } }`r`n" + (Get-One 'Get-WritePlan' 'AssignmentStatementAst' '$vraw = ') + "`r`n" + (Get-One 'Get-WritePlan' 'AssignmentStatementAst' '$vseg = ') + "`r`nreturn `$vseg`r`n}")
$code.Add("function Get-RtEnd(`$r) {`r`n`$detail = 'X.'`r`n" + (Get-One 'Finish-Restore' 'AssignmentStatementAst' '$rgi = ') + "`r`n" + (Get-One 'Finish-Restore' 'IfStatementAst' 'if ($rgi)') + "`r`nreturn `$detail`r`n}")
$gen = Join-Path $here 'gen-regularisation-textes.ps1'
[System.IO.File]::WriteAllText($gen, ($code -join "`r`n`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen

# --- Controles et bouchons ------------------------------------------------------------------------------------------------
$font = New-Object System.Drawing.Font('Segoe UI', 9.75)
$tip = New-Object System.Windows.Forms.ToolTip
$lblRsCal = New-Object System.Windows.Forms.Label; $lblRsCal.Size = '262,54'
$lblRsRules = New-Object System.Windows.Forms.Label
$btnRsCurve = New-Object System.Windows.Forms.Button
$cmbDrive = [pscustomobject]@{ Text = 'ALPHA' }; $cmbWFmt = [pscustomobject]@{ Text = '' }; $txtWFile = [pscustomobject]@{ Text = '' }
$cmbWProfile = [pscustomobject]@{ SelectedIndex = 0 }; $chkWPrecomp = [pscustomobject]@{ Checked = $true }
$script:S = @{ Reg = $false; Fmt = 'flux'; Tgt = '' }
function Get-Setting([string]$k) { if ($k -eq 'restoreFormat') { return [string]$script:S.Fmt }; if ($k -eq 'restoreRegular') { return [bool]$script:S.Reg }; if ($k -eq 'levelBeforeWriteMode') { return 'content' }; return $null }
function Get-TargetDrive([string]$src = '') { return [string]$script:S.Tgt }
$cv = @{ Drive = 'ALPHA'; Spec = '0=70:40=100'; Date = '01/11/2026 10:00'; Converged = $true; Family = 'std' }
function Get-DriveCurve([string]$d, [string]$k) { if ($d -eq 'ALPHA' -and @('std_h0', 'std_h1') -contains $k) { return $cv }; return $null }
function Get-FamilyCurves([string]$f, [bool]$h) { if ($f -ne 'std') { return ,@() }; $c = Get-DriveFamilyCurves ([string]$cmbDrive.Text) 'std' $true; return ,@($c) }
function Get-TargetCurves { }
function Get-HdCalibFamily { return '' }
function Get-ImageEncoding { return @{ NonMfm = $false; Enc = 'mfm' } }
function Test-FluxImage([string]$p) { return ([System.IO.Path]::GetExtension($p).ToLower() -eq '.scp') }
function Test-ManualPrecomp { return $false }
foreach ($n in 'Update-RsFmtFound', 'Update-SlowUi', 'Update-RsDrive', 'Update-CmpFmtFound', 'Reset-LibDat') { Set-Item -Path "function:$n" -Value { } }
$script:LogL = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$s) { $script:LogL.Add($s) }
$script:RsStepNames = @('Lire'); $script:LastCheck = $null; $script:VersionLabel = 'x'; $script:ContentCheckOn = $true
$script:RestoreRules = @{ ReadRevs = 5; ReadRetries = 3; SeekRetries = 1; WriteRetries = 5; RepairPasses = 4 }
$scp = Join-Path $here 'essai.scp'; [System.IO.File]::WriteAllText($scp, 'x')
$txtWFile.Text = $scp
function Set-Rt([string]$drv, [bool]$reg, [string]$lg = 'fr', [bool]$orig = $false) {
    $script:Lang = $lg; $cmbDrive.Text = $drv; $script:S.Reg = $reg; $script:LogL.Clear(); $script:FluxWrite = $null; $script:LastCheck = $null
    $script:Restore = @{ Mode = 'flux'; Fmt = ''; HD = ''; Target = ''; Plan = ''; TgtChoice = ''; Choice = 'flux'; Drive = $drv; OnOriginal = $orig; Regular = $false; RegNo = ''; Orig = $scp; Name = 'essai'; Dir = $here; Found = ''; Back = ''
        Report = (Join-Path $here 'essai - rapport.txt'); Stem = (Join-Path $here 'essai'); SectorRead = $null; Read = $null; Level = $null; Preserved = @(); Start = (Get-Date); Steps = @{} }
}
function New-RtFw([int]$n, [int]$raw, [bool]$prec) { return @{ Src = $scp; Path = 'x'; Splice = $false; Points = @(); Zeroed = @(); NoFollow = @(); Regular = ($n -gt 0); Prec = $prec
        Reg = @(for ($i = 0; $i -lt $n; $i++) { "$i.0" }); Raw = @(for ($i = 0; $i -lt $raw; $i++) { "$i.1" }) } }
$prA = @{ fr = 'avec la précompensation de la courbe du lecteur ALPHA'; en = 'with the precompensation of the curve of drive ALPHA' }
$prB = @{ fr = 'sans précompensation (aucune courbe double densité du lecteur BETA)'; en = 'without precompensation (no double-density curve for drive BETA)' }

'--- T1 a T5 : page de restauration'
$tRule = @{ fr = "Règles appliquées à la copie : flux régularisé par l'application, {0} ; pistes protégées ou irrégulières recopiées telles quelles ; ni calibration du lecteur ni mesure de la destination ; écriture tête par tête, effacement avant l'écriture, contrôle de toutes les pistes (4 passes de réécriture au plus), sans vérification par gw ni comparaison secteur par secteur."
            en = 'Rules applied to the copy: flux regularised by the application, {0}; protected or irregular tracks copied as is; no drive calibration or destination measurement; head-by-head write, erase before writing, check of all tracks (up to 4 rewrite passes), no gw verification or sector-by-sector comparison.' }
$e1 = @(); $e2 = @(); $e3 = @()
foreach ($lg in 'fr', 'en') {
    foreach ($d in 'ALPHA', 'BETA') {
        $script:Restore = $null; $script:Lang = $lg; $cmbDrive.Text = $d; $script:S.Reg = $true; $lblRsRules.Text = ''; $tip.SetToolTip($lblRsCal, '')
        Update-RsCalib
        $pr = if ($d -eq 'ALPHA') { $prA[$lg] } else { $prB[$lg] }
        if ($lblRsRules.Text -cne ($tRule[$lg] -f $pr)) { $e1 += "$lg $d : $($lblRsRules.Text)" }
        $t = [string]$tip.GetToolTip($lblRsCal)
        $w = if ($lg -eq 'fr') { if ($d -eq 'ALPHA') { "l'application met elle-même la précompensation de la courbe double densité du lecteur ALPHA dans les pistes régularisées" } else { "sans précompensation : le lecteur BETA n'a pas de courbe double densité." } } elseif ($d -eq 'ALPHA') { 'the application itself puts the precompensation of the double-density curve of drive ALPHA into the regularised tracks' } else { 'without precompensation: drive BETA has no double-density curve.' }
        if (-not $t.Contains($w) -or $t -match "aucune de ces courbes|none of these curves") { $e2 += "$lg $d : $t" }
        $c = Get-RsCurveSet; $nb = @($c).Count; $wn = if ($d -eq 'ALPHA') { 2 } else { 0 }
        if ($nb -ne $wn -or $btnRsCurve.Enabled -ne ($wn -gt 0)) { $e3 += "$lg $d coche : $nb courbe(s), bouton $($btnRsCurve.Enabled)" }
        $script:S.Reg = $false; Update-RsCalib
        if ($lblRsRules.Text -notmatch 'écrite telle quelle par gw \(ni précompensation|written as is by gw \(no precompensation') { $e1 += "$lg $d decoche : $($lblRsRules.Text)" }
        if ([string]$tip.GetToolTip($lblRsCal) -notmatch 'aucune de ces courbes|none of these curves') { $e2 += "$lg $d decoche" }
        if (@(Get-RsCurveSet).Count -ne 0 -and (Get-RsCurveSet).Count -ne 0 -or $btnRsCurve.Enabled) { $e3 += "$lg $d decoche : bouton $($btnRsCurve.Enabled)" }
    }
}
$script:Lang = 'fr'; $cmbDrive.Text = 'ALPHA'
Chk 'T1' ($e1.Count -eq 0) "regles de la page, coche (courbe, sans courbe) et decoche, francais et anglais ; ecarts : $(Get-List $e1)"
Chk 'T2' ($e2.Count -eq 0) "note de l infobulle du cadre 2, memes cas ; ecarts : $(Get-List $e2)"
Chk 'T3' ($e3.Count -eq 0) "bouton « Courbe » : actif avec les deux courbes du lecteur quand le flux est regularise, inactif sans courbe ou decoche ; ecarts : $(Get-List $e3)"
Update-RsCalib; $r0 = [string]$lblRsRules.Text; $b0 = $btnRsCurve.Enabled
$script:S.Reg = $true; Update-SettingDependents 'restoreRegular'; $r1 = [string]$lblRsRules.Text; $b1 = $btnRsCurve.Enabled
$script:S.Reg = $false; Update-SettingDependents 'restoreRegular'; $r2 = [string]$lblRsRules.Text; $b2 = $btnRsCurve.Enabled
Chk 'T4' ($r1 -ceq ($tRule['fr'] -f $prA['fr']) -and $b1 -and $r2 -ceq $r0 -and -not $b0 -and -not $b2) "reglage coche puis decoche : regles et bouton refaits aussitot, sans changer de page"
$e5 = @(); $l5 = @()
foreach ($dpi in 96, 120, 144) {
    $sc = $dpi / 96.0; $w = [int][math]::Round(372 * $sc)
    $bmp = New-Object System.Drawing.Bitmap(4, 4); $bmp.SetResolution($dpi, $dpi); $g = [System.Drawing.Graphics]::FromImage($bmp)
    $sf = New-Object System.Drawing.StringFormat; $sf.FormatFlags = [System.Drawing.StringFormatFlags]::LineLimit
    foreach ($lg in 'fr', 'en') {
        $script:Lang = $lg; $script:S.Reg = $false; $script:S.Fmt = 'amiga.amigados'; $script:Lang = 'fr'; Update-RsRules; $base = [string]$lblRsRules.Text
        $script:Lang = $lg; $script:S.Reg = $true; $script:S.Fmt = 'flux'
        $cf = 0; $lb = 0; [void]$g.MeasureString($base, $font, (New-Object System.Drawing.SizeF($w, 10000)), $sf, [ref]$cf, [ref]$lb)
        foreach ($d in 'A', 'BETA') {
            $cmbDrive.Text = $d; Update-RsRules
            $cf = 0; $lf = 0; $h = $g.MeasureString([string]$lblRsRules.Text, $font, (New-Object System.Drawing.SizeF($w, 10000)), $sf, [ref]$cf, [ref]$lf).Height
            $l5 += "$lf/$lb"
            if ($lf -gt $lb -or (232 + $h / $sc) -gt 516) { $e5 += "$dpi ppp $lg $d : $lf lignes pour $lb, bas $([math]::Round(232 + $h / $sc, 1))" }
        }
    }
    $sf.Dispose(); $g.Dispose(); $bmp.Dispose()
}
$script:Lang = 'fr'; $cmbDrive.Text = 'ALPHA'
Chk 'T5' ($e5.Count -eq 0) "regles du flux regularise (sans courbe : texte le plus long), 372 px, 96 a 144 ppp : lignes / lignes de la copie secteur en francais $($l5 -join ' ') ; bas sous 516 px ; ecarts : $(Get-List $e5)"

'--- T6 a T9 : fenetre de confirmation et journal'
$g6 = @(); foreach ($lg in 'fr', 'en') { foreach ($v in $true, $false) { $script:Lang = $lg; $script:S.Reg = $v; $g6 += (Get-RtModeText '') } }
$script:Lang = 'fr'; $script:S.Reg = $true; $g6 += (Get-RtModeText 'auto')
$w6 = @("copie du flux, régularisée par l'application, sans comparaison par secteur", 'copie exacte du flux, sans précompensation ni comparaison par secteur', 'flux copy, regularised by the application, without sector comparison', 'exact flux copy, without precompensation or sector comparison', 'format détecté à la lecture')
Chk 'T6' (($g6 -join '|') -ceq ($w6 -join '|')) "phrase du mode de la fenetre de confirmation et du titre du journal, coche et decoche, francais et anglais ; format detecte inchange : $($g6 -join ' | ')"
$cases = [ordered]@{
    'coche'     = @{ D = 'ALPHA'; Reg = $true;  O = $false; Fw = (New-RtFw 98 66 $true) }
    'sans'      = @{ D = 'BETA';  Reg = $true;  O = $false; Fw = (New-RtFw 98 66 $false) }
    'rien'      = @{ D = 'ALPHA'; Reg = $true;  O = $false; Fw = $null }
    'points'    = @{ D = 'ALPHA'; Reg = $true;  O = $false; Fw = (New-RtFw 0 164 $true) }
    'decoche'   = @{ D = 'ALPHA'; Reg = $false; O = $false; Fw = $null }
    'original'  = @{ D = 'ALPHA'; Reg = $true;  O = $true;  Fw = $null }
}
$log = @{}; $note = @{}; $seg = @{}; $why = @{}; $repL = @{}; $end = @{}
foreach ($lg in 'fr', 'en') { foreach ($k in $cases.Keys) {
    $c = $cases[$k]; Set-Rt $c.D $c.Reg $lg $c.O
    Invoke-RtWrite $script:Restore
    $script:S.Tgt = 'BETA'; $why["$lg $k"] = [string](Get-TargetWriteInfo $scp '' $true).Why; $script:S.Tgt = ''
    $note["$lg $k"] = [string](Get-RtProfNote $scp); $seg["$lg $k"] = [string](Get-RtVerify $scp '')
    $log["$lg $k w"] = @($script:LogL); $script:LogL.Clear()
    Invoke-RtImage $c.Fw
    $log["$lg $k i"] = @($script:LogL)
    if (Test-Path -LiteralPath $script:Restore.Report) { Remove-Item -LiteralPath $script:Restore.Report -Force }
    Write-RestoreReport $true 'X'
    $repL["$lg $k"] = @(Get-Content -LiteralPath $script:Restore.Report -Encoding UTF8)
    $end["$lg $k"] = [string](Get-RtEnd $script:Restore)
} }
$script:Lang = 'fr'
function Test-Lines($got, $want) { return ((@($got) -join "`n") -ceq (@($want) -join "`n")) }
$sk = 'Restauration : disquette de destination non mesurée avant l''écriture : '
$x7 = @{
    'coche' = @(($sk + "copie du flux régularisée par l'application, précompensation de la courbe du lecteur ALPHA ; la mesure ne servirait pas."), 'Restauration : copie du flux écrite tête par tête, contrôle de toutes les pistes (4 passes au plus).')
    'sans' = @(($sk + "copie du flux régularisée par l'application, sans précompensation (aucune courbe double densité du lecteur BETA) ; la mesure ne servirait pas."), 'Restauration : copie du flux écrite tête par tête, contrôle de toutes les pistes (4 passes au plus).')
    'decoche' = @(($sk + 'copie exacte du flux, écrite telle quelle par gw, sans précompensation ; la mesure ne servirait pas.'), 'Restauration : copie exacte du flux écrite tête par tête, telle quelle, contrôle de toutes les pistes (4 passes au plus).')
}
$x7['rien'] = $x7['coche']; $x7['points'] = $x7['coche']; $x7['original'] = @("Restauration : flux non régularisé : la disquette est reconnue comme l'original.") + $x7['decoche']
$e7 = @(foreach ($k in $cases.Keys) { if (-not (Test-Lines $log["fr $k w"] $x7[$k])) { "$k : $($log["fr $k w"] -join ' | ')" } })
$e7 += @(foreach ($k in $cases.Keys) { if (@($log["en $k w"]).Count -ne @($x7[$k]).Count -or ($log["en $k w"] -join ' ') -match '[éèàê]') { "anglais $k : $($log["en $k w"] -join ' | ')" } })
Chk 'T7' ($e7.Count -eq 0) "Start-RestoreWrite (decision, mesure de la destination, regles d ecriture) : six cas ; ecarts : $(Get-List $e7)"
$im = 'Image flux essai.scp : gw n''applique pas la précompensation à un flux, --precomp n''est pas transmis'
$iq = 'Image flux essai.scp écrite telle quelle (sans --format) : gw n''applique pas la précompensation à un flux, --precomp n''est pas transmis.'
$el = 'Écriture lente : 2 commande(s) gw write, tête 0 puis tête 1 ; precomp tête 0 : {0} ; tête 1 : {0}'
$no = "Restauration : aucune piste régularisée : le flux est écrit tel quel, sans précompensation."
$x8 = @{ 'coche' = @(($im + ' ; l''application l''a mise elle-même dans les pistes régularisées.'), ($el -f 'aucune transmise à gw (déjà mise dans les pistes régularisées)')); 'sans' = @(($im + '.'), ($el -f 'aucune'))
         'rien' = @($no, $iq, ($el -f 'aucune')); 'points' = @($no, $iq, ($el -f 'aucune')); 'decoche' = @($iq, ($el -f 'aucune')); 'original' = @($iq, ($el -f 'aucune')) }
$e8 = @(foreach ($k in $cases.Keys) { if (-not (Test-Lines $log["fr $k i"] $x8[$k])) { "$k : $($log["fr $k i"] -join ' | ')" } })
$e8 += @(foreach ($k in $cases.Keys) { if (@($log["en $k i"]).Count -ne @($x8[$k]).Count -or ($log["en $k i"] -join ' ') -match '[éèàê]') { "anglais $k : $($log["en $k i"] -join ' | ')" } })
Chk 'T8' ($e8.Count -eq 0) "Start-ImageWrite (image flux, precompensation par tete) : regularise avec courbe, sans courbe, aucune piste regularisee (sans fichier derive, ou avec des points de fin seulement), decoche, original reconnu ; ecarts : $(Get-List $e8)"
$e9 = @()
foreach ($k in $cases.Keys) {
    $rg = (@('decoche', 'original') -notcontains $k)
    if ($why["fr $k"] -cne $(if ($rg) { "une copie de flux n'utilise pas la courbe croisée" } else { 'image flux écrite telle quelle, sans précompensation' })) { $e9 += "raison $k : $($why["fr $k"])" }
    if ($note["fr $k"] -cne $(if ($rg) { " ; image flux (sans --format) : gw n'applique pas la précompensation, --precomp n'est pas transmis" } else { " ; image flux écrite telle quelle (sans --format) : gw n'applique pas la précompensation, --precomp n'est pas transmis" })) { $e9 += "note $k : $($note["fr $k"])" }
    if ($seg["fr $k"] -cne $(if ($rg) { 'sans vérification gw (image flux)' } else { 'sans vérification gw (image flux écrite telle quelle)' })) { $e9 += "resume $k : $($seg["fr $k"])" }
    foreach ($t in $why["en $k"], $note["en $k"], $seg["en $k"]) { if (-not $t -or $t -match '[éèàê]' -or ($rg -and $t -match 'as is')) { $e9 += "anglais $k : $t" } }
}
$script:Restore = $null; $h9 = @([string](Get-RtProfNote $scp), [string](Get-RtVerify $scp ''))
if ($h9[0] -notlike '*écrite telle quelle*' -or $h9[1] -notlike '*écrite telle quelle*') { $e9 += "hors restauration : $($h9 -join ' | ')" }
Chk 'T9' ($e9.Count -eq 0) "raison du lecteur cible sans effet, note du profil et segment du resume : ni « telle quelle » ni « sans precompensation » pour un flux a regulariser ; textes d avant sinon et hors restauration ; ecarts : $(Get-List $e9)"

'--- T10, T11 : rapport et ecran de fin'
$x10 = @{
    'coche' = @("Mode        : copie du flux, régularisée par l'application", 'Flux        : régularisé sur 98 piste(s), avec la précompensation de la courbe du lecteur ALPHA ; 66 piste(s) recopiée(s) telles quelles.')
    'sans' = @("Mode        : copie du flux, régularisée par l'application", 'Flux        : régularisé sur 98 piste(s), sans précompensation (aucune courbe double densité du lecteur BETA) ; 66 piste(s) recopiée(s) telles quelles.')
    'rien' = @('Mode        : copie exacte du flux', "Flux        : non régularisé, aucune piste n'a pu l'être (voir le journal).")
    'decoche' = @('Mode        : copie exacte du flux')
    'original' = @('Mode        : copie exacte du flux', "Flux        : non régularisé, la disquette est reconnue comme l'original.")
}
$x10['points'] = $x10['rien']; $e10 = @()
foreach ($k in $cases.Keys) {
    $gl = @($repL["fr $k"] | Where-Object { $_ -match '^(Mode|Flux) ' })
    if (-not (Test-Lines $gl $x10[$k])) { $e10 += "$k : $($gl -join ' | ')" }
    $rl = @($repL["fr $k"] | Where-Object { $_ -match '^Règles ' }); $rg = (@('coche', 'sans') -contains $k)
    $pr = if ($k -eq 'sans') { $prB['fr'] } else { $prA['fr'] }
    $wr = if ($rg) { "Règles      : lecture 5 tours ; flux régularisé par l'application (intervalles ramenés à leur longueur exacte), $pr, sauf les pistes protégées ou irrégulières, recopiées telles quelles ; ni vérification gw, ni calibration du lecteur, ni mesure de la destination ; écriture tête par tête, effacement avant l'écriture ; contrôle de toutes les pistes, 4 passes de réécriture au plus ; pas de comparaison secteur par secteur." } else { "Règles      : lecture 5 tours ; copie exacte du flux, écrite telle quelle par gw (ni précompensation, *" }
    if ($rl.Count -ne 1 -or ($rg -and $rl[0] -cne $wr) -or (-not $rg -and $rl[0] -notlike $wr)) { $e10 += "regles $k : $($rl -join ' | ')" }
    $ge = @($repL["en $k"] | Where-Object { $_ -match '^(Mode|Flux|Rules) ' }); if ($ge.Count -ne (@($x10[$k]).Count + 1) -or ($ge -join ' ') -match '[éèàê]|régularis') { $e10 += "anglais $k : $($ge -join ' | ')" }
}
# Comparaison a l original faite (LastCheck.Cmp) : fin de la ligne « Regles » ; avant l ecriture (Plan vide) : le reglage
Set-Rt 'ALPHA' $true; $script:Restore.Plan = 'flux'; $script:Restore.Regular = $true; $script:FluxWrite = New-RtFw 98 66 $true
$fin = @()
foreach ($cmp in @(@{ Done = @{ '0.0' = 1 }; Why = ''; Excl = @{}; Skip = @{}; Slip = @{}; Diff = @() }, @{ Done = @{ '0.0' = 1 }; Why = ''; Excl = @{ '1.0' = $true }; Skip = @{}; Slip = @{}; Diff = @() })) {
    $script:LastCheck = @{ Cmp = $cmp; Ok = $true }
    Remove-Item -LiteralPath $script:Restore.Report -Force; Write-RestoreReport $true 'X'
    $fin += @(Get-Content -LiteralPath $script:Restore.Report -Encoding UTF8 | Where-Object { $_ -match '^Règles ' })
}
$cz = "comparé à celui de l'original, autour de l'index compris ; pas de décodage des secteurs."
if ($fin.Count -ne 2 -or -not $fin[0].EndsWith(" ; contenu de chaque piste $cz") -or -not $fin[1].EndsWith(" ; contenu des pistes comparables $cz")) { $e10 += "comparaison faite : $($fin -join ' | ')" }
$script:LastCheck = $null; Set-Rt 'BETA' $true; Remove-Item -LiteralPath $script:Restore.Report -Force -ErrorAction SilentlyContinue
Write-RestoreReport $false 'X'; $av = @(Get-Content -LiteralPath $script:Restore.Report -Encoding UTF8 | Where-Object { $_ -match '^(Mode|Flux|Règles) ' })
if ($av.Count -ne 2 -or $av[0] -cne $x10['sans'][0] -or -not $av[1].Contains($prB['fr'])) { $e10 += "avant l ecriture : $($av -join ' | ')" }
# Format automatique, lecture relancee en copie de flux (cloture) : lignes « Detection » et « Incomplete » comprises
Set-Rt 'ALPHA' $true; $r10 = $script:Restore; $r10.Plan = 'flux'; $r10.Regular = $true; $r10.Choice = 'auto'; $r10.Found = 'Format essai : piste 2.0 incomplète'; $r10.FluxWhy = 'relance'; $r10.SectorRead = @{ Path = 'essai.adf'; Miss = 3; Extra = 0 }
$script:FluxWrite = New-RtFw 98 66 $true; Remove-Item -LiteralPath $r10.Report -Force; Write-RestoreReport $true 'X'; $au = @(Get-Content -LiteralPath $r10.Report -Encoding UTF8)
if (@($au | Where-Object { $_ -match '^Détection ' }).Count -ne 1 -or @($au | Where-Object { $_ -match '^Incomplète .*relancée en copie du flux\)$' }).Count -ne 1 -or ($au -join ' ') -match 'copie exacte') { $e10 += "format automatique : $($au -join ' | ')" }
Chk 'T10' ($e10.Count -eq 0) "rapport : Mode, Flux (pistes regularisees et recopiees, precompensation) et Regles, six cas, comparaison faite, arret avant l ecriture, format automatique relance ; ecarts : $(Get-List $e10)"
$x11 = @{ 'coche' = "X. Avant l'écriture, l'application a régularisé 98 piste(s), avec la précompensation de la courbe du lecteur ALPHA, et recopié 66 piste(s) telles quelles."; 'sans' = "X. Avant l'écriture, l'application a régularisé 98 piste(s), sans précompensation (aucune courbe double densité du lecteur BETA), et recopié 66 piste(s) telles quelles." }
$e11 = @(foreach ($k in $cases.Keys) { $w = if ($x11[$k]) { $x11[$k] } else { 'X.' }; if ($end["fr $k"] -cne $w) { "$k : $($end["fr $k"])" } })
if ($end['en coche'] -cne 'X. Before writing, the application regularised 98 track(s), with the precompensation of the curve of drive ALPHA, and copied 66 track(s) as is.') { $e11 += "anglais : $($end['en coche'])" }
Set-Rt 'ALPHA' $true; $script:Restore.Regular = $true; $script:FluxWrite = New-RtFw 98 66 $true; $script:FluxWrite.Src = 'autre.scp'
if ((Get-RtEnd $script:Restore) -cne 'X.') { $e11 += 'preparation d un autre original comptee' }
$script:FluxWrite = New-RtFw 98 66 $true; $script:Restore.Mode = 'sector'; if ((Get-RtEnd $script:Restore) -cne 'X.') { $e11 += 'copie secteur' }
Chk 'T11' ($e11.Count -eq 0) "ecran de fin : pistes regularisees, precompensation, pistes recopiees ; rien si rien n est regularise, decoche, original reconnu, autre original, copie secteur ; ecarts : $(Get-List $e11)"

'--- T12, T13 : description, infobulle et recensement'
$s540 = Get-Content -LiteralPath (Join-Path $m '540-ui-accueil-restauration-barre.ps1') -Encoding UTF8 -Raw
$fin12 = "Essayé sur un seul original, avec un seul couple de lecteurs : les pistes régularisées, pistes au raccord d'écriture comprises, y ont été relues par le lecteur cible aussi bien ou mieux que celles de l'original. La copie n'a pas encore été essayée sur la machine d'origine."
$ds = @([regex]::Matches($s540, '"(Restauration par copie de flux : [^"]*)"') | ForEach-Object { $_.Groups[1].Value })
$bt = @([regex]::Matches($s540, '"(Affiche la courbe de précompensation appliquée par la restauration[^"]*)"') | ForEach-Object { $_.Groups[1].Value })
$ok12 = ($ds.Count -eq 1 -and $ds[0].EndsWith(" $fin12") -and -not $s540.Contains('Pas encore essayé sur le matériel') -and -not $ds[0].Contains("ou au raccord d'écriture") -and $ds[0].Contains("le raccord d'écriture près de l'index n'est pas modifié.") -and [string]$script:I18n[$ds[0]] -like '*Tried on a single original, with a single pair of drives: there, the regularised tracks, including those with a write splice, were read back by the target drive as well as or better than those of the original. The copy has not yet been tried on the original machine.')
$ok12b = ($bt.Count -eq 1 -and $bt[0].Contains('cochée, la courbe double densité du lecteur') -and $bt[0].Contains('copie exacte du flux non régularisée (écrite sans précompensation)') -and [string]$script:I18n[$bt[0]] -like '*exact flux copy not regularised*')
$s040 = Get-Content -LiteralPath (Join-Path $m '040-etat-formats.ps1') -Encoding UTF8 -Raw
$def = [regex]::Match($s040, 'restoreRegular\s*=\s*@\{[^\r\n]*?Def = (\$\w+)').Groups[1].Value
Chk 'T12' ($ok12 -and $ok12b -and $def -ceq '$false') "description du reglage finie par « $fin12 », infobulle du bouton « Courbe », traductions ; decoche par defaut ($def) ; description $ok12, infobulle $ok12b"
$all = @($log['fr coche w']) + @($log['fr coche i']) + @($why['fr coche'], $note['fr coche'], $seg['fr coche'])
$bad = @($all | Where-Object { $_ -match 'telle quelle|tel quel|sans précompensation|copie exacte' })
$allE = @($log['en coche w']) + @($log['en coche i']) + @($why['en coche'], $note['en coche'], $seg['en coche'])
$bad += @($allE | Where-Object { $_ -match '\bas is\b|without precompensation|exact flux' })
Chk 'T13' ($all.Count -ge 7 -and $bad.Count -eq 0) "flux regularise avec une courbe : aucune des $($all.Count) lignes et phrases du journal ne dit « telle quelle », « copie exacte » ou « sans precompensation », en francais ni en anglais ; ecarts : $(Get-List $bad)"

# T14 (cloture) : recensement des textes traduits (arguments de T) qui disent « exacte », « tel quel » ou « sans
# precompensation », par module et fonction, compare a une liste fermee : tout texte ajoute doit etre relu. Admis :
#  « exacte » : nom du choix de la liste des formats (« Copie exacte du flux »), ou branche du flux non regularise ;
#  « tel quel » : pistes recopiees, courbe croisee ou champ --precomp transmis tels quels, branche du flux non regularise ;
#  « sans precompensation » : lecteur sans courbe, image FM ou GCR, case --precomp decochee, flux non regularise.
$cen = @{}
foreach ($n in '140-fn-ecriture', '145-fn-onglet-ecriture', '185-fn-detection-format', '220-fn-profil-precomp', '300-fn-restauration') {
    $tok = $null; $err = $null; $a14 = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $m "$n.ps1"), [ref]$tok, [ref]$err)
    foreach ($c in $a14.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -ceq 'T' }, $true)) {
        $v = [string]$c.CommandElements[1].Value; $p = $c.Parent; while ($p -and $p -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $p = $p.Parent }
        foreach ($q in @(@('exacte', 'copie exacte'), @('tel quel', 'tel(le)?s? quel(le)?s?'), @('sans', 'sans précompensation'))) {
            if ($v -match $q[1]) { $k = "$($n.Substring(0, 3)) $($p.Name) $($q[0])"; $cen[$k] = 1 + [int]$cen[$k] }
        }
    }
}
$g14 = @($cen.Keys | Sort-Object | ForEach-Object { "$_=$($cen[$_])" })
$x14 = @('140 Get-TargetWriteInfo sans=2', '140 Get-TargetWriteInfo tel quel=2', '140 Get-WriteFactorPlan tel quel=3', '140 Invoke-FluxWritePrep sans=1',
         '140 Invoke-FluxWritePrep tel quel=5', '140 Start-ImageWrite sans=2', '140 Start-ImageWrite tel quel=5', '140 Start-PresetWrite tel quel=2',
         '140 Start-WriteTabWrite sans=1', '140 Start-WriteTabWrite tel quel=2', '140 Update-TargetDriveUi tel quel=1', '140 Update-WLevelUi tel quel=2',
         '140 Write-FluxLevelSkip tel quel=1', '140 Write-NonMfmSkip sans=1', '145 Get-WritePlan tel quel=4', '220 Update-PrecompForImage sans=1',
         '220 Update-PrecompForImage tel quel=1', '300 Complete-RestoreRead exacte=3', '300 Finish-Restore tel quel=1', '300 Get-RegularPrecText sans=1',
         '300 Resume-Restore exacte=1', '300 Start-Restore exacte=1', '300 Start-Restore sans=1', '300 Start-RestoreWrite exacte=2',
         '300 Start-RestoreWrite sans=2', '300 Start-RestoreWrite tel quel=2', '300 Update-RsCalib exacte=1', '300 Update-RsCalib sans=2',
         '300 Update-RsCalib tel quel=3', '300 Update-RsRules exacte=1', '300 Update-RsRules tel quel=2', '300 Write-RestoreReport exacte=4',
         '300 Write-RestoreReport tel quel=5')
$d14 = @(Compare-Object @($x14 | Sort-Object) $g14 -CaseSensitive | ForEach-Object { "$($_.SideIndicator) $($_.InputObject)" })
Chk 'T14' ($d14.Count -eq 0) "recensement des textes « exacte », « tel quel », « sans precompensation » : $($g14.Count) couples fonction et expression, tous connus ; ecarts : $(Get-List $d14)"

"=== bilan logic-regularisation-textes : $($script:NChk - $script:Fail) conformes sur $($script:NChk) ; $([int]$sw.Elapsed.TotalSeconds) s$(if ($script:Fail) { ' ; NON CONFORMES : ' + ($script:FailIds -join ', ') })"
if ($script:Fail) { exit 1 }
exit 0
