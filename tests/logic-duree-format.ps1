param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 (D1) : durees affichees par Format-CalDuration (270) : arrondi a la seconde sur le total, avant le decoupage en
# minutes et secondes (la 12.15 rc1 arrondissait le reste apres coup : « 12 min 60 s » de 779,5 a 779,99 s).
#  F1  valeurs de la conception : 59,4 s, 59,5 s, 119,5 s, 779,4 s, 779,5 s, 779,99 s, 3 599,5 s ;
#  F2  valeurs hors domaine : 0, negatif, NaN, infinis ;
#  F3  propriete : aucune sortie ne finit par « 60 s », de 0 a 7 200 s par pas de 0,25 s ; secondes toujours sur deux
#      chiffres apres « min » ; la duree relue du texte est a une demi-seconde au plus de la valeur ;
#  F4  meme texte que la regle de la rc1 partout ou celle-ci ne donnait pas « 60 s » (aucun autre changement visible).
# Fonction reelle extraite par l arbre syntaxique ; la regle de la rc1 est recopiee ici (reference figee). Aucun gw,
# aucune fenetre.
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
$tk = $null; $er = $null
$a = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $Wt 'src\modules\270-fn-calib-complete.ps1'), [ref]$tk, [ref]$er)
$fd = @($a.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Format-CalDuration' }, $false))
if ($fd.Count -ne 1) { throw "Format-CalDuration : $($fd.Count) definition(s)" }
$gen = Join-Path $here 'gen-duree.ps1'
[System.IO.File]::WriteAllText($gen, $fd[0].Extent.Text + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
. $gen
function Format-RefRc1([double]$sec) {
    # Regle de la 12.15 rc1 (270), recopiee : reste arrondi apres le decoupage
    if ($sec -lt 0) { $sec = 0 }
    $m = [math]::Floor($sec / 60); $s = [math]::Round($sec - 60 * $m, 0)
    if ($m -gt 0) { return "$m min $('{0:00}' -f $s) s" }
    return "$s s"
}

$f1 = [ordered]@{ '59,4' = @(59.4, '59 s'); '59,5' = @(59.5, '1 min 00 s'); '119,5' = @(119.5, '2 min 00 s'); '779,4' = @(779.4, '12 min 59 s')
                  '779,5' = @(779.5, '13 min 00 s'); '779,99' = @(779.99, '13 min 00 s'); '3 599,5' = @(3599.5, '60 min 00 s'); '61' = @(61.0, '1 min 01 s') }
$f1Bad = @($f1.Keys | Where-Object { (Format-CalDuration ([double]$f1[$_][0])) -cne [string]$f1[$_][1] })
Chk 'F1' ($f1Bad.Count -eq 0) "valeurs de la conception : $(@($f1.Keys | ForEach-Object { "$_ s -> « $(Format-CalDuration ([double]$f1[$_][0])) »" }) -join ' ; ') ; ecarts : $(if ($f1Bad.Count) { $f1Bad -join ', ' } else { 'aucun' })"
$f2 = @(@(0.0, '0 s'), @(-3.0, '0 s'), @([double]::NaN, '0 s'), @([double]::PositiveInfinity, '0 s'), @([double]::NegativeInfinity, '0 s'), @(0.4, '0 s'))
$f2Bad = @($f2 | Where-Object { (Format-CalDuration ([double]$_[0])) -cne [string]$_[1] })
Chk 'F2' ($f2Bad.Count -eq 0) "0, -3, NaN, +infini, -infini, 0,4 s : « 0 s » (la rc1 donnait « NaN s » et « Infinity min NaN s ») ; ecarts : $($f2Bad.Count)"
$n = 0; $bad60 = @(); $badFmt = @(); $badVal = @(); $diff = @(); $was60 = 0
for ($i = 0; $i -le 28800; $i++) {
    $x = $i * 0.25; $t = Format-CalDuration $x; $n++
    if ($t.EndsWith(' 60 s') -or $t -ceq '60 s') { $bad60 += $x }
    $mm = [regex]::Match($t, '^(?:(\d+) min (\d{2}) s|(\d{1,2}) s)$')
    if (-not $mm.Success) { $badFmt += $x; continue }
    $v = if ($mm.Groups[1].Success) { 60 * [int]$mm.Groups[1].Value + [int]$mm.Groups[2].Value } else { [int]$mm.Groups[3].Value }
    if ([math]::Abs($v - $x) -gt 0.5) { $badVal += $x }
    $r = Format-RefRc1 $x
    if ($r.EndsWith(' 60 s') -or $r -ceq '60 s') { $was60++ } elseif ($r -cne $t) { $diff += $x }
}
Chk 'F3' ($bad60.Count -eq 0 -and $badFmt.Count -eq 0 -and $badVal.Count -eq 0) "$n valeurs de 0 a 7 200 s : aucune « 60 s » ($($bad60.Count)), forme « M min SS s » ou « S s » ($($badFmt.Count) ecart(s)), a 0,5 s au plus de la valeur ($($badVal.Count) ecart(s))"
Chk 'F4' ($diff.Count -eq 0 -and $was60 -gt 0) "regle de la rc1 : $was60 valeur(s) en « 60 s » (corrigees) ; ailleurs meme texte ($($diff.Count) ecart(s))"

$nk = if ($script:Fail) { " ; non conformes : $($script:FailIds -join ', ')" } else { '' }
"=== bilan logic-duree-format : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
