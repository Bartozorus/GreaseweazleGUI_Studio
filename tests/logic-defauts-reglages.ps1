param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 (D7) : valeurs par defaut des reglages figees. Aucun defaut n a change entre la 12.14 et la 12.15 rc1 (hors
# l ajout de eraseHfreqPasses) ; ce test fait echouer tout changement de defaut non voulu, qui doit alors y etre reporte
# expres.
#  R1  table $script:SettingDefs (040) evaluee : liste exacte des reglages et de leur defaut (instantane) ;
#  R2  vraie Reset-Settings (120, appelee par Set-Defaults) : chaque reglage recoit son defaut (Set-Setting remplace) ;
#      measureAsk 'ask', restoreFormat 'auto', eraseHfreqPasses 8 ;
#  R3  (statique) Set-Defaults appelle Reset-Settings et coche la correction par zones ; Save-Config ecrit les marqueurs
#      de migration zoneFixDef 'off' et zoneFixDef1213 'on'.
#  R4  (12.15 rc2, etape 7) constantes ajoutees par la rc2 (040, affectations reelles evaluees) : valeurs du bloc P du
#      materiel (20/12/2026 : gains 3,5 et 1,74, rapport 3,3, borne 100 ns, 1 effacement avant une reecriture de zone),
#      du tableau 4.2 du plan (point de fin d ecriture actif, relecture de 8 pistes au plus) et des bornes de la cloture de
#      l etape 5 (50 ns, 195 ns, 500 000 ns, 64 cellules) ; TrackLenMaxShare (12.15 rc1) retiree.
# Fonctions et instructions reelles extraites par l arbre syntaxique. Aucun gw, aucune fenetre, aucune configuration.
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
$tAsg = [System.Management.Automation.Language.AssignmentStatementAst]
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
function Get-DrAst([string]$name) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $mods $name), [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $name : $(@($er)[0].Message)" }
    return $a
}
$a040 = Get-DrAst '040-etat-formats.ps1'; $a120 = Get-DrAst '120-fn-configuration.ps1'
$sb = New-Object System.Text.StringBuilder
foreach ($l in '$script:PrecompThresholdNs', '$script:JitterStdOk', '$script:JitterStdWatch', '$script:SettingDefs') {
    $s = @($a040.EndBlock.Statements | Where-Object { $_ -is $tAsg -and $_.Left.Extent.Text -ceq $l })
    if ($s.Count -ne 1) { throw "affectation $l de 040 : $($s.Count)" }
    [void]$sb.AppendLine($s[0].Extent.Text)
}
$fns = @{}; foreach ($fd in $a120.FindAll({ param($x) $x -is $tFn }, $false)) { $fns[$fd.Name] = $fd }
[void]$sb.AppendLine($fns['Reset-Settings'].Extent.Text)
$gen = Join-Path $here 'gen-defauts.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
. $gen
$inv = [System.Globalization.CultureInfo]::InvariantCulture
function Format-DrVal($v) { if ($v -is [bool]) { return "`$$($v.ToString().ToLowerInvariant())" } elseif ($v -is [double]) { return $v.ToString('R', $inv) } else { return [string]$v } }

# Instantane : reglage=defaut, dans l ordre de la table
$expect = @('drive=A', 'calMode=std', 'slowWrite=$false', 'warmSlowWrite=$true', 'warmFullCalib=$true', 'warmMinutes=5', 'levelBeforeWrite=$true',
            'levelBeforeWriteMode=content', 'measureAsk=ask', 'contentKMid=0.6', 'contentKLow=0.25', 'contentKeepMeasures=5', 'precompProfile=auto',
            'precompThresholdNs=1950', 'homeCalHeads=$true', 'homeCalCyls=0', 'curveTrend=$true', 'alignPreset=std', 'alTargetJudge=$true',
            'targetHeadFix=$true', 'trackLenFix=$true', 'eraseHfreqPasses=8', 'hardErase=$true', 'fluxSplice=$true', 'restoreRegular=$false', 'patternTable=$false', 'jitterOk=120', 'jitterWatch=250', 'cleanPasses=3', 'cleanLinger=500',
            'restoreFormat=auto')
$got = @(foreach ($k in @($script:SettingDefs.Keys)) { "$k=$(Format-DrVal $script:SettingDefs[$k].Def)" })
$miss = @($expect | Where-Object { $got -cnotcontains $_ }); $extra = @($got | Where-Object { $expect -cnotcontains $_ })
Chk 'R1' (($got -join '|') -ceq ($expect -join '|')) "$($got.Count) reglages (attendus $($expect.Count)) ; defauts absents ou changes : $(if ($miss.Count) { $miss -join ', ' } else { 'aucun' }) ; en plus : $(if ($extra.Count) { $extra -join ', ' } else { 'aucun' })"

$script:SetLog = [ordered]@{}
function Set-Setting([string]$k, $v) { $script:SetLog[$k] = $v }
Reset-Settings
$r2Bad = @(@($script:SettingDefs.Keys) | Where-Object { -not $script:SetLog.Contains($_) -or (Format-DrVal $script:SetLog[$_]) -cne (Format-DrVal $script:SettingDefs[$_].Def) })
Chk 'R2' ($r2Bad.Count -eq 0 -and $script:SetLog.Count -eq $script:SettingDefs.Count -and [string]$script:SetLog['measureAsk'] -ceq 'ask' -and [string]$script:SetLog['restoreFormat'] -ceq 'auto' -and [int]$script:SetLog['eraseHfreqPasses'] -eq 8) "vraie Reset-Settings : $($script:SetLog.Count) reglages remis a leur defaut (measureAsk $($script:SetLog['measureAsk']), restoreFormat $($script:SetLog['restoreFormat']), eraseHfreqPasses $($script:SetLog['eraseHfreqPasses'])) ; ecarts : $(if ($r2Bad.Count) { $r2Bad -join ', ' } else { 'aucun' })"

$sd = [string]$fns['Set-Defaults'].Extent.Text; $sc = [string]$fns['Save-Config'].Extent.Text
Chk 'R3' ($sd.Contains('$chkWZones.Checked = $true') -and $sd -match '(?m)^\s*Reset-Settings\s*$' -and $sc.Contains("zoneFixDef = 'off'") -and $sc.Contains("zoneFixDef1213 = 'on'")) "Set-Defaults : correction par zones cochee, Reset-Settings appelee ; Save-Config : marqueurs zoneFixDef 'off' et zoneFixDef1213 'on'"

# R4 : constantes de la rc2 (liste exacte des affectations ajoutees a 040 depuis la rc1, hors etats nuls ou faux)
$r4Want = [ordered]@{ TrackLenMaxExcess = '0.112'; TrackLenExtGain = '3.5'; TrackLenExtMaxRatio = '3.3'; TrackLenExtGainSelf = '1.74'; TrackLenExtSelfMaxNs = '100'
    TrackLenExtSelfBaseMaxNs = '50'; TrackLenExtTargetMaxNs = '195'; StabFallbackOk = '6'; AlignRereadMax = '8'; TargetWriteMemMax = '4'; ContentSpliceWinNs = '6000000'
    ContentSpliceMinAnchors = '1'; ScpIdxJoinTolAlignNs = '20000'; FluxSpliceOn = '$true'; FluxSpliceGuardCells = '64'; FluxRegularKeepNs = '1000000'; WrRewriteShare = '0.25'
    RewriteErasePasses = '1'; ContentSpliceWrspMarginNs = '500000'; ContentSpliceEdgeNs = '500000'; ScpCzWin = '512'; ScpCzCore = '0.03'; ScpCzEdge = '0.015'; ScpCzMinWin = '4'
    ScpCzOverlap = '0.5'; ScpCzMaxShare = '0.5'; ScpCzDiffSame = '0.01'; ScpCzDiffCross = '0.015'; ScpCzDispK = '1.5'; ScpCzOocTol = '1'; RestoreStdCyls = '80'; RestoreEdgeMin = '3'
    RestoreEdgeSpan = '10'; GwSilentWarnSec = '90' }
$r4Asg = @{}
foreach ($st in @($a040.FindAll({ param($x) $x -is $tAsg }, $true))) { $n = [string]$st.Left.Extent.Text; if ($n.StartsWith('$script:')) { if (-not $r4Asg.ContainsKey($n)) { $r4Asg[$n] = @() }; $r4Asg[$n] += $st.Extent.Text } }
$r4Bad = @(); $r4Got = @()
$sb4 = New-Object System.Text.StringBuilder
foreach ($k in @($r4Want.Keys)) {
    $a = @($r4Asg['$script:' + $k])
    if ($a.Count -ne 1) { $r4Bad += "$k : $($a.Count) affectation(s)"; continue }
    [void]$sb4.AppendLine($a[0])
}
$gen4 = Join-Path $here 'gen-defauts-r4.ps1'
[System.IO.File]::WriteAllText($gen4, $sb4.ToString(), (New-Object System.Text.UTF8Encoding($true)))
. $gen4
foreach ($k in @($r4Want.Keys)) {
    $v = Get-Variable -Scope Script -Name $k -ValueOnly -ErrorAction SilentlyContinue
    $g = Format-DrVal $v; $r4Got += "$k=$g"
    if ($r4Asg.ContainsKey('$script:' + $k) -and $g -cne $r4Want[$k]) { $r4Bad += "$k = $g (attendu $($r4Want[$k]))" }
}
if ($r4Asg.ContainsKey('$script:TrackLenMaxShare')) { $r4Bad += 'TrackLenMaxShare encore affectee' }
Chk 'R4' ($r4Bad.Count -eq 0) "$($r4Want.Count) constantes de la rc2 : $($r4Got -join ', ') ; ecarts : $(if ($r4Bad.Count) { $r4Bad -join ' ; ' } else { 'aucun' })"

$nk = if ($script:Fail) { " ; non conformes : $($script:FailIds -join ', ')" } else { '' }
"=== bilan logic-defauts-reglages : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
