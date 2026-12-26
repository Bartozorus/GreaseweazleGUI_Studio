param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3 (etape 12g) : effacement renforce des pistes difficiles en ecriture « Soignee » (reglage hardErase, 040).
#  A1  regle A, une piste protegee (40.1) puis deux pistes sur deux tetes (10.0 tres longue, 40.1), reglage a 1, 7, 8, 12 et
#      16 passes : file entiere, dans l ordre, nombre et nature des passes, pistes, derniere passe haute frequence
#  A2  piste tres longue seule ; piste un peu longue, image sans piste difficile, piste difficile hors du champ « Pistes » :
#      aucune passe de plus ; reglage trackLenFix decoche : meme file
#  A3  hors du champ, avec les pistes difficiles : reglage decoche, ecriture rapide, restauration (autre disquette, original),
#      sans effacement, haute densite : aucune passe ajoutee, file du reglage decoche
#  A4  journal et texte de l etape pendant les passes (vraie Invoke-WriteQueueNext), « passe k sur N » vraie, arret
#      (Get-WriteStopEraseText) ; francais et anglais
#  A5  « Ce qui va se passer » (Get-WritePlan, Get-WrPlanLines), signature du plan, duree de la page « Ecrire »
#  B1  regle B : 1, 16 et 17 pistes a reecrire : effacements avant chaque reecriture, journal ; reglage decoche, ecriture
#      rapide, restauration, sans effacement : comme avant
#  B2  arret pendant une passe renforcee : pistes effacees et non reecrites citees ; libelle ; francais et anglais
#  S   constantes de 040 dites par la page « Parametres », appelants (arbre syntaxique)
# Avec la table par motif : logic-table-motif-controle (7b0, 7b2) et logic-table-motif-ecriture (6b1). Harnais : fonctions de
# logic-cible-facteur, logic-controle-contenu et logic-table-motif-ecriture. Lecteur A, cible 0, courbes fabriquees. Aucun gw,
# aucune fenetre, aucune compilation. Non couvert : effet sur la disquette et duree reelle (materiel).
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-Bad($a) { $x = @($a); if ($x.Count -eq 0) { return 'aucun' }; return (@($x | Select-Object -First 4) -join ' | ') }
$utf8b = New-Object System.Text.UTF8Encoding($true)
$tAsgA = [System.Management.Automation.Language.AssignmentStatementAst]
$tFnA = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmdA = [System.Management.Automation.Language.CommandAst]
function Get-Ast([string]$file) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $file : $(@($er)[0].Message)" }
    return $a
}
function Export-TmFunctions([string]$file, [string[]]$names, [string]$tag) {
    # Fonctions nommees d un fichier, ecrites telles quelles dans un fichier de travail a charger ; absente : erreur
    $all = @((Get-Ast $file).FindAll({ param($x) $x -is $tFnA }, $false))
    $txt = @(foreach ($n in $names) { $f = @($all | Where-Object { $_.Name -ceq $n }); if ($f.Count -lt 1) { throw "fonction $n introuvable dans $file" }; $f[0].Extent.Text })
    $p = Join-Path $here "gen-$tag.ps1"; [System.IO.File]::WriteAllText($p, (($txt -join "`r`n`r`n") + "`r`n"), $utf8b); return $p
}
$fFk = Join-Path $PSScriptRoot 'logic-cible-facteur.ps1'; $fTm = Join-Path $PSScriptRoot 'logic-table-motif-ecriture.ps1'
. (Export-TmFunctions $fFk @('Get-FkMod', 'Write-FkGen', 'New-FkGen', 'Set-FkStubs', 'New-FkCurve', 'Reset-FkState', 'Set-FkBrand') 'harnais')
. (Export-TmFunctions (Join-Path $PSScriptRoot 'logic-controle-contenu.ps1') @('Set-CcBE32', 'New-CcIpf', 'New-CcTrk') 'ipf')
$fkCtl = @()
foreach ($s in (Get-Ast $fFk).EndBlock.Statements) {
    if ($s -is $tAsgA -and $s.Left.Extent.Text -ceq '$fkCtl') { $fkCtl = @($s.Right.FindAll({ param($x) $x -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) | ForEach-Object { [string]$_.Value }) }
}
foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Wt 'src\modules') -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:FkTrace = New-Object System.Collections.Generic.List[string]
$script:FkLog = New-Object System.Collections.Generic.List[string]
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel; $status = New-Object System.Windows.Forms.StatusStrip
$g = New-FkGen $Wt 'er'
$script:AppDir = $here
. $g.State
. $g.Fn
Set-FkStubs
. (Export-TmFunctions (Get-FkMod $Wt '170') @('New-WriteCheck', 'Stop-WriteCheck', 'Update-RepPartial') 'controle')
foreach ($n in 'Invoke-NextChainStep', 'Set-QualityPending', 'Set-QualityRunText', 'Enter-CheckTab', 'Exit-CheckTab', 'Set-QualityStale', 'Set-QualityCheckState', 'Stop-WriteWarmup', 'Set-SeqEnd', 'Show-WriteCheckTable', 'Complete-WriteCheck') { Set-Item "function:$n" { } }
function Start-WriteWarmup([string]$tspec, [bool]$noWarm) { $script:TmWarm = $tspec }
. (Export-TmFunctions $fTm @('Start-ContentRef', 'New-TmProc', 'Start-PatternConvert', 'Get-TmPatternFiles', 'Read-ScpFile', 'Get-TrackMetrics', 'Get-TmStep', 'Set-TmCurves', 'New-TmIpf', 'Set-TmModeSettings', 'ConvertTo-TmText', 'Format-TmList', 'Format-TmValue', 'Invoke-TmCase') 'modele')
$script:Lang = 'fr'; $script:UiReady = $false; $script:ScpStatsOk = $true
. $g.U500
. $g.U510
. $g.U520
. $g.U540
. $g.Def
$tabW.Font = $form.Font
Set-WriteTabLayout
Invoke-FkDefaults
$script:UiReady = $true
$script:TempDir = Join-Path $here 'temp'; $script:GwExe = Join-Path $here 'aucun-gw'
$img = Join-Path $here 'img'
foreach ($d in $img, $script:TempDir) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force }; [void](New-Item -ItemType Directory -Path $d -Force) }
$imAdf = Join-Path $img 'jeu.adf'; [System.IO.File]::WriteAllBytes($imAdf, (New-Object byte[] 901120))
$imHd = Join-Path $img 'hd.adf'; [System.IO.File]::WriteAllBytes($imHd, (New-Object byte[] 1802240))
$hasSet = $script:SettingDefs.Contains('hardErase')   # faux sur une source d avant (-Root) : seul le releve sert alors
function Set-TmCaseSettings([string]$name) {
    # Reglages d un cas, mots separes par « ; » : n=<passes>, off (reglage decoche), rapide, restau, orig, sans, hd, court, pistes
    foreach ($w in @($name -split ';' | Where-Object { $_ })) {
        switch -Regex ($w) {
            '^n=(\d+)$' { Set-Setting 'eraseHfreqPasses' ([int]$Matches[1]) }
            '^off$' { if ($hasSet) { Set-Setting 'hardErase' $false } }
            '^rapide$' { $chkWSlow.Checked = $false }
            '^restau$' { $script:Restore = @{ OnOriginal = $false; Saved = $null } }
            '^orig$' { $script:Restore = @{ OnOriginal = $true; Saved = $null } }
            '^sans$' { $chkWPreErase.Checked = $false }
            '^hd$' { $cmbWFmt.SelectedItem = 'amiga.amigados_hd' }
            '^court$' { Set-Setting 'trackLenFix' $false }
            '^pistes$' { $txtWTracks.Text = 'c=0-19' }
            default { throw "reglage de cas inconnu : $w" }
        }
    }
}
# Images : p, 40.1 protegee (densite 3) ; pl, en plus 10.0 tres longue ; l, 10.0 seule ; m, 10.0 un peu longue ; o, ordinaire
$im = @{ o = (New-TmIpf 'ordinaire.ipf' 101344); p = (New-TmIpf 'p.ipf' 101344 @{ '40.1' = (New-CcTrk 40 1 3 101344) })
         pl = (New-TmIpf 'pl.ipf' 101344 @{ '10.0' = (New-CcTrk 10 0 2 110000); '40.1' = (New-CcTrk 40 1 3 101344) })
         l = (New-TmIpf 'l.ipf' 101344 @{ '10.0' = (New-CcTrk 10 0 2 110000) }); m = (New-TmIpf 'm.ipf' 101344 @{ '10.0' = (New-CcTrk 10 0 2 103844) }); adf = $imAdf; hd = $imHd }
$rel = New-Object System.Collections.Generic.List[string]
function Get-ErQueue([string]$i, [string]$reg) {
    # File de l ecriture, commande par commande (vraie Start-WriteTabWrite ou Start-ImageWrite) ; restee en place
    $r = Invoke-TmCase @{ Img = $im[$i]; Tgt = $true; Reg = $reg } '' -WriteOnly
    $e = @($r.F | Where-Object { "$_".StartsWith('ERREUR') }); if ($e.Count) { throw "$i $reg : $($e[0])" }
    $q = @($script:WriteQueue.ToArray() | ForEach-Object { ConvertTo-TmText (@($_) -join ' ') }); if ($script:WriteArgs) { $q += (ConvertTo-TmText (@($script:WriteArgs) -join ' ')) }
    $rel.Add("== $i ; $reg"); foreach ($x in $q) { $rel.Add($x) }; foreach ($x in $script:FkLog) { $rel.Add('log ' + (ConvertTo-TmText $x)) }
    return , [string[]]$q
}
function Test-Same($a, $b) { return ((@($a) -join "`n") -ceq (@($b) -join "`n")) }
$eS = 'erase --drive=A --tracks='; $eH = 'erase --drive=A --hfreq --tracks='; $all = 'c=0-79:h=0-1'
# Passes attendues, ecrites a la main : simples des difficiles, simples de toutes, haute frequence de toutes, haute frequence des difficiles
$tab = [ordered]@{ '1' = @(8, 0, 1, 7); '7' = @(8, 0, 7, 1); '8' = @(4, 4, 4, 4); '12' = @(2, 6, 6, 2); '16' = @(0, 8, 8, 0) }

'--- A : avant l ecriture'
try {
    $b = @(); $n = 0
    foreach ($c in @(@('p', @('c=40:h=1')), @('pl', @('c=10:h=0', 'c=40:h=1')))) {
        foreach ($k in $tab.Keys) {
            $t = $tab[$k]; $q = Get-ErQueue $c[0] "n=$k"; $off = Get-ErQueue $c[0] "n=$k;off"; $wr = @($q | Where-Object { $_.StartsWith('write ') })
            $w = @(for ($i = 0; $i -lt $t[0]; $i++) { foreach ($x in $c[1]) { "$eS$x" } }) + @(for ($i = 0; $i -lt $t[1]; $i++) { "$eS$all" }) + @(for ($i = 0; $i -lt $t[2]; $i++) { "$eH$all" }) + @(for ($i = 0; $i -lt $t[3]; $i++) { foreach ($x in $c[1]) { "$eH$x" } }) + $wr
            $n++
            if ($wr.Count -ne 2 -or -not (Test-Same $q $w)) { $b += "$($c[0]) a $k : $(@(Format-TmList $q) -join ' , ')" }
            $e = @($q | Where-Object { $_.StartsWith('erase ') }); if (-not $e[$e.Count - 1].Contains(' --hfreq ')) { $b += "$($c[0]) a $k : derniere passe" }
            $wo = @(for ($i = 0; $i -lt $t[1]; $i++) { "$eS$all" }) + @(for ($i = 0; $i -lt $t[2]; $i++) { "$eH$all" }) + $wr
            if (-not (Test-Same $off $wo)) { $b += "$($c[0]) a $k, decoche" }
        }
    }
    Chk 'A1' ($b.Count -eq 0 -and $n -eq 10) "une puis deux pistes difficiles, reglage a 1, 7, 8, 12 et 16 : file entiere ; decoche : passes du reglage seules ; ecarts : $(Get-Bad $b)"
    $b = @()
    $q = Get-ErQueue 'l' 'n=8'; if (@($q | Where-Object { $_ -ceq "${eS}c=10:h=0" }).Count -ne 4 -or @($q | Where-Object { $_ -ceq "${eH}c=10:h=0" }).Count -ne 4 -or @($q | Where-Object { $_.Contains(' --tracks=c=') -and -not $_.EndsWith($all) -and -not $_.EndsWith('c=10:h=0') }).Count) { $b += "tres longue seule : $(@(Format-TmList $q) -join ' , ')" }
    if (-not (Test-Same @($q | Where-Object { $_.StartsWith('erase ') }) @((Get-ErQueue 'l' 'n=8;court') | Where-Object { $_.StartsWith('erase ') }))) { $b += 'trackLenFix decoche' }
    foreach ($x in @(@('m', 'n=8'), @('o', 'n=8'), @('o', 'n=1'), @('adf', 'n=8'), @('p', 'n=8;pistes'))) { if (-not (Test-Same (Get-ErQueue $x[0] $x[1]) (Get-ErQueue $x[0] "$($x[1]);off"))) { $b += "$($x -join ' ') : passes ajoutees" } }
    Chk 'A2' ($b.Count -eq 0) "piste tres longue : 4 passes de chaque nature en plus ; un peu longue, image ordinaire, ADF, piste hors du champ Pistes : aucune ; ecarts : $(Get-Bad $b)"
    $b = @()
    foreach ($m in 'rapide', 'restau', 'orig', 'restau;rapide', 'sans') { $q = Get-ErQueue 'pl' "n=8;$m"; if (-not (Test-Same $q (Get-ErQueue 'pl' "n=8;$m;off")) -or @($q | Where-Object { $_.StartsWith('erase ') -and -not $_.Contains(' --hfreq ') }).Count -or $script:ErasePass.Hard) { $b += "$m : $(@(Format-TmList $q) -join ' , ')" } }
    $q = Get-ErQueue 'hd' 'n=8;hd'; if (@($q | Where-Object { $_.StartsWith('erase ') }).Count -or -not (Test-Same $q (Get-ErQueue 'hd' 'n=8;hd;off'))) { $b += "hd : $($q -join ' , ')" }
    Chk 'A3' ($b.Count -eq 0) "rapide, restauration (autre disquette, original, rapide), sans effacement, haute densite : aucun effacement simple, file du reglage decoche ; ecarts : $(Get-Bad $b)"
} catch { Chk 'A1-A3' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

$tx = @{ fr = @('Effacement renforcé des pistes difficiles (10.0, 40.1) : {0} effacement(s) simple(s) de ces seules pistes, avant l''effacement de toutes les pistes.', 'Effacement renforcé des pistes difficiles (10.0, 40.1) : {0} effacement(s) haute fréquence de ces seules pistes, après l''effacement de toutes les pistes.',
                 'Effacement renforcé des pistes difficiles…', 'effacement renforcé des pistes difficiles (10.0, 40.1) : 8 simples puis 8 haute fréquence en tout',
                 'Effacement renforcé des pistes à réécrire (pistes faibles) avant leur réécriture (disquette double densité), 8 effacements simples puis 8 haute fréquence : c=1:h=0.',
                 'Contrôle après écriture : piste(s) effacée(s) et non réécrite(s) après l''arrêt de gw : 1.0. Elles sont vierges sur la disquette : réécrivez l''image.', 'Contrôle après écriture : effacement renforcé avant la réécriture 1/3 de 1 piste(s) (pistes faibles)...',
                 'Effacement simple : passe {0} sur {1}.', 'Effacement haute fréquence : passe {0} sur {1}.')
         en = @('Reinforced erase of the difficult tracks (10.0, 40.1): {0} plain erase(s) of these tracks only, before the erase of all tracks.', 'Reinforced erase of the difficult tracks (10.0, 40.1): {0} high-frequency erase(s) of these tracks only, after the erase of all tracks.',
                 'Reinforced erase of the difficult tracks…', 'reinforced erase of the difficult tracks (10.0, 40.1): 8 plain then 8 high-frequency in all',
                 'Reinforced erase of the tracks to rewrite (weak tracks) before their rewrite (double-density disk), 8 plain erases then 8 high-frequency: c=1:h=0.',
                 'Post-write check: track(s) erased and not rewritten after gw stopped: 1.0. They are blank on the disk: write the image again.', 'Post-write check: reinforced erase before rewrite 1/3 of 1 track(s) (weak tracks)...', '', '') }
$rel.Add('== fin du releve commun')
if ($hasSet) {
try {
    $b = @(); $tStop = 'Écriture arrêtée pendant l''effacement : rien n''a été écrit ; les pistes déjà effacées sont vierges.'
    foreach ($lg in 'fr', 'en') { foreach ($k in '1', '8') {
        $t = $tab[$k]; [void](Get-ErQueue 'pl' "n=$k"); $script:Lang = $lg; $script:GwIsErase = $true
        $w = @(); $o = @(); $i = 0
        for ($j = 0; $j -lt 2 * $t[0]; $j++) { if ($j -eq 0) { $w += ($tx[$lg][0] -f $t[0]) }; $w += "S$j" }
        for ($j = 1; $j -le $t[1] + $t[2]; $j++) { if ([int]$k -gt 1) { $w += $(if ($lg -ceq 'en') { ((T $(if ($j -le $t[1]) { $tx.fr[7] } else { $tx.fr[8] })) -f $j, $k) } else { ($(if ($j -le $t[1]) { $tx.fr[7] } else { $tx.fr[8] }) -f $j, $k) }) }; $w += "R$j" }
        for ($j = 0; $j -lt 2 * $t[3]; $j++) { if ($j -eq 0) { $w += ($tx[$lg][1] -f $t[3]) }; $w += "H$j" }
        $tot = 2 * $t[0] + $t[1] + $t[2] + 2 * $t[3]
        for ($i = 0; $i -lt $tot; $i++) {
            $script:FkLog.Clear(); Invoke-WriteQueueNext; $o += @($script:FkLog)
            $hard = ($i -lt 2 * $t[0] -or $i -ge 2 * $t[0] + $t[1] + $t[2])
            $o += $(if ($i -lt 2 * $t[0]) { "S$i" } elseif ($hard) { "H$($i - 2 * $t[0] - $t[1] - $t[2])" } else { "R$($i - 2 * $t[0] + 1)" })
            $run = Get-WrEraseRunText $script:ErasePass; if (($run -ceq $tx[$lg][2]) -ne $hard) { $b += "$lg $k, commande $i : « $run »" }
            $script:EraseLog.Erased = @{ '10.0' = $true; '40.1' = $true }      # etape 12r : pistes annoncees par gw
            $st = Get-WriteStopEraseText; $gen = (T $tStop); if ($hard -or $k -ceq '1') { if ($st -cne $gen) { $b += "$lg $k, arret $i : « $st »" } } elseif ($st -ceq $gen -or -not $st.Contains("$($i - 2 * $t[0] + 1)")) { $b += "$lg $k, arret $i : « $st »" }
        }
        if (-not (Test-Same $o $w)) { $b += "$lg $k : $(@(Compare-Object $w $o | Select-Object -First 3 | ForEach-Object { "$($_.SideIndicator) $($_.InputObject)" }) -join ' , ')" }
        $script:FkLog.Clear(); Invoke-WriteQueueNext; if ($script:FkLog.Count) { $b += "$lg $k : ligne a l ecriture" }
    } }
    $script:Lang = 'fr'
    Chk 'A4' ($b.Count -eq 0) "journal, texte de l etape et arret a chaque commande, reglage a 1 et 8, francais et anglais ; ecarts : $(Get-Bad $b)"
} catch { $script:Lang = 'fr'; Chk 'A4' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
$script:GwIsErase = $false
try {
    $b = @()
    foreach ($lg in 'fr', 'en') {
        [void](Get-ErQueue 'pl' 'n=8'); $script:Lang = $lg; $p = Get-WritePlan; $s = @($p.Segs | Where-Object { $_ -and [string]$_.K -ceq 'harderase' }); $l = @(Get-WrPlanLines $p 'slow'); $le = @($l | Where-Object { [string]$_.K -ceq 'erase' })
        if ($s.Count -ne 1 -or $s[0].T -cne $tx[$lg][3] -or $s[0].Crit) { $b += "$lg : segment « $(@($s | ForEach-Object { $_.T }) -join ' , ') »" }
        if ($le.Count -ne 1 -or -not $le[0].T.Contains($tx[$lg][3]) -or @($l | Where-Object { [string]$_.K -ceq 'harderase' }).Count) { $b += "$lg : ligne « $(@($le | ForEach-Object { $_.T }) -join ' , ') »" }
        $m1 = Get-WrModeMinutes 'slow'; $g1 = Get-WritePlanSig; Set-Setting 'hardErase' $false; $m0 = Get-WrModeMinutes 'slow'; $p0 = Get-WritePlan
        if ($m1 -le $m0) { $b += "$lg : duree $m1 au lieu de plus que $m0" }
        if ((Get-WritePlanSig) -ceq $g1) { $b += "$lg : signature du plan" }
        if (@($p0.Segs | Where-Object { $_ -and [string]$_.K -ceq 'harderase' }).Count) { $b += "$lg : segment, reglage decoche" }
    }
    $script:Lang = 'fr'
    foreach ($x in @(@('o', 'n=8'), @('pl', 'n=16'), @('pl', 'n=8;rapide'), @('pl', 'n=8;sans'))) { [void](Get-ErQueue $x[0] $x[1]); if (@((Get-WritePlan).Segs | Where-Object { $_ -and [string]$_.K -ceq 'harderase' }).Count) { $b += "$($x -join ' ') : segment" } }
    Chk 'A5' ($b.Count -eq 0) "segment nomme les pistes quand la regle s applique et seulement alors, joint a la ligne de l effacement ; duree $m0 -> $m1 min ; signature ; ecarts : $(Get-Bad $b)"
} catch { $script:Lang = 'fr'; Chk 'A5' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- B : reecritures du controle'
function Start-ErPass([string]$i, [string]$reg, [int]$n) {
    # Ecriture, relecture, puis premiere passe du controle avec $n pistes faibles, une par cylindre, tetes alternees
    [void](Get-ErQueue $i $reg); $script:TmEnd = ''; $script:TmWeak = @(for ($c = 1; $c -le $n; $c++) { "$c.$(($c + 1) % 2)" })
    Start-WriteCheck; foreach ($f in @($script:Rep.Scps)) { [System.IO.File]::WriteAllBytes([string]$f, [byte[]]@()) }
    $script:FkLog.Clear(); Invoke-WriteCheckAnalysis
    return , [string[]]@($script:Rep.Pending.ToArray() | ForEach-Object { ConvertTo-TmText (@($_) -join ' ') })
}
function Get-ErBlocks($q) {
    # Effacements avant chaque reecriture : « simples/haute frequence » par ecriture ; faux des qu un effacement simple suit un
    # effacement haute frequence, ou que les pistes effacees ne sont pas celles de l ecriture
    $o = @(); $s = 0; $h = 0; $ts = @()
    foreach ($c in @($q)) {
        $t = [regex]::Match($c, '--tracks=(\S+)').Groups[1].Value
        if ($c.StartsWith('erase ')) { $ts += $t; if ($c.Contains(' --hfreq ')) { $h++ } else { if ($h) { $o += 'ordre' }; $s++ } }
        elseif ($c.StartsWith('write ')) { if (@($ts | Where-Object { $_ -cne $t }).Count) { $o += 'pistes' }; $o += "$s/$h"; $s = 0; $h = 0; $ts = @() }
    }
    return (@($o | Select-Object -Unique) -join ',')
}
try {
    $b = @()
    foreach ($x in @(@('o', 'n=8', 1, '8/8', 1), @('o', 'n=8', 16, '8/8', 1), @('o', 'n=8', 17, '0/1', 0), @('o', 'n=1', 16, '8/8', 1), @('o', 'n=16', 16, '8/8', 1), @('pl', 'n=8', 2, '8/8', 1), @('adf', 'n=8', 3, '8/8', 1),
                     @('o', 'n=8;off', 1, '0/1', 0), @('o', 'n=8;off', 16, '0/1', 0), @('o', 'n=8;rapide', 1, '0/1', 0), @('o', 'n=8;restau', 1, '0/1', 0), @('o', 'n=8;sans', 1, '0/1', 0))) {
        $q = Start-ErPass $x[0] $x[1] $x[2]; $bl = Get-ErBlocks $q
        $nh = @($script:FkLog | Where-Object { "$_".StartsWith('Effacement renforcé des pistes à réécrire (pistes faibles) avant') }).Count; $no = @($script:FkLog | Where-Object { "$_".StartsWith('Effacement haute fréquence des pistes faibles avant') }).Count
        if ([int]$script:Rep.Round -ne 1 -or @($script:Rep.Weak).Count -ne $x[2] -or $bl -cne $x[3] -or $nh -ne $x[4] -or ($x[3] -ceq '0/1') -ne ($no -eq 1)) { $b += "$($x[0]) $($x[1]), $($x[2]) piste(s) : $bl, journal $nh et $no" }
    }
    Chk 'B1' ($b.Count -eq 0) "1, 16 pistes : 8 simples puis 8 haute frequence avant chaque reecriture ; 17 pistes, reglage decoche, rapide, restauration, sans effacement avant l ecriture : 1 haute frequence, comme avant ; ecarts : $(Get-Bad $b)"
    $b = @()
    foreach ($lg in 'fr', 'en') {
        foreach ($el in 1, 9) {
            $script:Lang = 'fr'; [void](Get-ErQueue 'o' 'n=8'); $script:TmWeak = @('1.0'); Start-WriteCheck; foreach ($f in @($script:Rep.Scps)) { [System.IO.File]::WriteAllBytes([string]$f, [byte[]]@()) }
            $script:Lang = $lg; $script:FkLog.Clear(); Invoke-WriteCheckAnalysis
            if (@($script:FkLog | Where-Object { $_ -ceq $tx[$lg][4] }).Count -ne 1) { $b += "$lg : ligne de la passe" }
            for ($i = 1; $i -le $el; $i++) { Invoke-RepNextCmd }; if ($lblWCal.Text -cne $tx[$lg][6]) { $b += "$lg : libelle « $($lblWCal.Text) »" }
            $script:EraseLog.Erased['1.0'] = $true; $script:FkLog.Clear(); Stop-WriteCheck
            if (@($script:FkLog | Where-Object { $_ -ceq $tx[$lg][5] }).Count -ne 1) { $b += "$lg, effacement $el : $(@($script:FkLog) -join ' , ')" }
        }
    }
    $script:Lang = 'fr'; [void](Start-ErPass 'o' 'n=8' 17); Invoke-RepNextCmd; $script:EraseLog.Erased['1.0'] = $true; $script:FkLog.Clear(); Stop-WriteCheck
    if (@($script:FkLog | Where-Object { "$_".Contains('effacée(s) en haute fréquence et non réécrite(s) après l''arrêt de gw : 1.0.') }).Count -ne 1) { $b += 'au-dela de la borne : texte d avant' }
    Chk 'B2' ($b.Count -eq 0) "arret pendant un effacement simple puis haute frequence d une passe renforcee : 1.0 citee, vierge ; libelle ; au-dela de la borne : texte d avant ; ecarts : $(Get-Bad $b)"
} catch { $script:Lang = 'fr'; Chk 'B1-B2' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- S : constantes, texte du reglage, appelants'
$call = @{}
foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Wt 'src\modules') -Filter '*.ps1' -File)) { foreach ($d in (Get-Ast $f.FullName).FindAll({ param($x) $x -is $tFnA }, $false)) { foreach ($n in 'Test-HardErase', 'Get-HardErasePlan', 'Get-HardEraseKeys', 'Get-TrackLenBeyond') { if (@($d.Body.FindAll({ param($x) $x -is $tCmdA -and [string]$x.GetCommandName() -ceq $n }, $true)).Count) { $call[$n] = @($call[$n]) + $d.Name } } } }
$cl = @(foreach ($n in 'Test-HardErase', 'Get-HardErasePlan', 'Get-HardEraseKeys', 'Get-TrackLenBeyond') { "$n : $(@($call[$n] | Where-Object { $_ } | Sort-Object) -join ',')" }) -join ' ; '
$s540 = [System.IO.File]::ReadAllText((Get-FkMod $Wt '540')); $ln = @($s540 -split "`r?`n" | Where-Object { $_.EndsWith("'chk' 'hardErase'") })
$okT = ($ln.Count -eq 1 -and $ln[0].Contains("$($script:HardErasePasses) effacements simples puis $($script:HardErasePasses) effacements haute fréquence") -and $ln[0].Contains("quand une passe en compte $($script:HardRewriteMaxTracks) au plus") -and $ln[0].Contains('pistes ordinaires d''une disquette, avec un couple de lecteurs') -and $ln[0].Contains('sur les pistes difficiles de quelques disquettes, relues par le lecteur cible : gain non démontré, aucun effet nuisible établi.') -and -not $ln[0].Contains('extrapolation'))
Chk 'S' ($okT -and [int]$script:HardErasePasses -eq 8 -and [int]$script:HardRewriteMaxTracks -eq 16 -and $cl -ceq 'Test-HardErase : Get-HardErasePlan,Start-ImageWrite ; Get-HardErasePlan : Get-WritePlan,Get-WrModeMinutes,Start-ImageWrite ; Get-HardEraseKeys : Get-HardErasePlan ; Get-TrackLenBeyond : Get-HardEraseKeys') "page « Parametres » : nombres des constantes, mesure sur des pistes ordinaires, essai non concluant sur les pistes difficiles dit ; $cl"
}
[System.IO.File]::WriteAllText((Join-Path $here 'releve.txt'), (($rel.ToArray() -join "`r`n") + "`r`n"), $utf8b)
"=== bilan logic-effacement-renforce : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
