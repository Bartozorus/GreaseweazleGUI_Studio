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
            'targetHeadFix=$true', 'trackLenFix=$true', 'eraseHfreqPasses=8', 'fluxSplice=$true', 'restoreRegular=$false', 'jitterOk=120', 'jitterWatch=250', 'cleanPasses=3', 'cleanLinger=500',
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

$nk = if ($script:Fail) { " ; non conformes : $($script:FailIds -join ', ')" } else { '' }
"=== bilan logic-defauts-reglages : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
