param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc4 : surveillant des effacements : gw erase qui ne repond plus, arrete puis relance (Test-GwEraseHang, Test-GwHangEnd,
# Invoke-GwPortRetry, 110 ; minuteur et fermeture, 600 ; bouton « Arreter », 540).
#  A1  seuil : 14,9 s puis 15 s de silence ; une ligne recue remet le compte a zero ; repli Kill() sans argument
#  A2  jamais arretees : read, write, clean, update, convert, commande libre, --revs, aucune ligne recue, autre derniere ligne
#  A3  horloge : saut en avant, recul, PC en veille : pas d arret a tort ; « gw update » : pas de conseil a 90 s
#  B1  relance : memes arguments, file intacte (0.0 d une passe entiere, 71.1 d une passe de pistes choisies, « h1.off »)
#  B2  relance reussie : commandes, compteurs et etats egaux a ceux d une ecriture sans blocage
#  B3  trois blocages de suite : deux relances puis arret, file videe, un avis, aucune ecriture ; compte remis a zero ensuite
#  B4  --fake-index : arret sans relance ; B5 blocages de deux commandes differentes : chacune ses relances
#  C1  « Arreter » et fermeture a tout moment : jamais de relance, reprise de port comprise ; operation suivante surveillee
#  C2  gw impossible a arreter : consigne une fois, pas de relance ; C3 veille pendant l attente, operation abandonnee entre-temps
#      recul de l horloge pendant l attente ; restauration avec controle : cause exacte
#  C4  port perdu a la relance ; C5 gw.exe absent ou lancement en echec a la relance : barre de boutons rendue
#  C6  derniere commande de la file : ni fin annoncee, ni ecran de fin, ni boutons rendus pendant l attente ; garde de la restauration
#  D1  cause dite par la restauration, le controle, la calibration et les Outils : un avis, un « <<< » par « >>> gw »
#  D2  avis pendant une reecriture du controle : seules les pistes effacees et pas encore reecrites y sont dites vierges
#  E1  sans blocage : commandes, journal ligne a ligne et etats identiques avec et sans le surveillant
#  F1  anglais : aucun texte francais, tous les {n} remplaces ; F2 instructions du minuteur, de la fermeture et d « Arreter »
# Harnais : fonctions de logic-cible-facteur, logic-controle-contenu et logic-table-motif-ecriture ; toutes les fonctions reelles
# des modules, dont Start-Gw (seule la creation du processus est remplacee), la branche gw du minuteur et les gestionnaires
# d « Arreter » et de la fermeture. gw est un objet simule, l horloge aussi (Get-Date remplacee) : aucun processus, aucune
# attente reelle, aucune fenetre. Non couvert : gw et lecteur reels, Kill d un vrai processus.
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
$tSbA = [System.Management.Automation.Language.ScriptBlockExpressionAst]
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
$status = New-Object System.Windows.Forms.StatusStrip
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel; $stTrack = New-Object System.Windows.Forms.ToolStripStatusLabel; $stBar = New-Object System.Windows.Forms.ToolStripProgressBar
[void]$status.Items.AddRange(@($stOp, $stTrack, $stBar))
$g = New-FkGen $Wt 'bl'
$script:AppDir = $here
. $g.State
. $g.Fn
Set-FkStubs
. (Export-TmFunctions (Get-FkMod $Wt '110') @('Invoke-NextChainStep') 'chaine')
. (Export-TmFunctions (Get-FkMod $Wt '170') @('New-WriteCheck') 'controle')
foreach ($n in 'Set-QualityPending', 'Set-QualityRunText', 'Enter-CheckTab', 'Exit-CheckTab', 'Set-QualityStale', 'Set-QualityCheckState', 'Show-WriteCheckTable', 'Hide-WCalVerdict', 'Update-NavOp', 'Stop-LibSearch', 'Clear-QualityGdi', 'Set-LibImageWritten', 'Close-PatternFiles') { Set-Item "function:$n" { } }
function Start-WriteWarmup([string]$tspec, [bool]$noWarm) { $script:TmWarm = $tspec }
. (Export-TmFunctions $fTm @('Start-ContentRef', 'Start-PatternConvert', 'Get-TmPatternFiles', 'Read-ScpFile', 'Get-TrackMetrics', 'Get-TmStep', 'Set-TmCurves', 'New-TmIpf', 'Set-TmModeSettings', 'ConvertTo-TmText', 'Format-TmList', 'Format-TmValue', 'Invoke-TmCase') 'modele')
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
$script:TempDir = Join-Path $here 'temp'
$img = Join-Path $here 'img'
foreach ($d in $img, $script:TempDir) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force }; [void](New-Item -ItemType Directory -Path $d -Force) }
$gwHere = Join-Path $here 'gw-simule.txt'; [System.IO.File]::WriteAllText($gwHere, 'aucun gw', $utf8b)   # seule sa presence est controlee
$imAdf = Join-Path $img 'jeu.adf'; [System.IO.File]::WriteAllBytes($imAdf, (New-Object byte[] 901120))
function Set-TmCaseSettings([string]$name) {
    foreach ($w in @($name -split ';' | Where-Object { $_ })) {
        switch -Regex ($w) {
            '^n=(\d+)$' { Set-Setting 'eraseHfreqPasses' ([int]$Matches[1]) }
            '^rapide$' { $chkWSlow.Checked = $false }
            '^sans$' { $chkWPreErase.Checked = $false }
            default { throw "reglage de cas inconnu : $w" }
        }
    }
}
$im = @{ o = (New-TmIpf 'ordinaire.ipf' 101344); k = (New-TmIpf 'k.ipf' 101344 @{ '71.1' = (New-CcTrk 71 1 3 101344) }); adf = $imAdf }

# --- Controles, vrais gestionnaires, vraie Start-Gw sans creation de processus ------------------------------------------
$script:StIcons = @{}; foreach ($k in 'idle', 'run', 'ok', 'err') { $script:StIcons[$k] = New-Object System.Drawing.Bitmap(16, 16) }
$btnStop = New-Object System.Windows.Forms.Button; $chkTime = New-Object System.Windows.Forms.CheckBox; $txtCmpResult = New-Object System.Windows.Forms.TextBox
$timer = New-Object PSObject; $timer | Add-Member ScriptMethod Stop { }
$a600 = Get-Ast (Get-FkMod $Wt '600'); $a540 = Get-Ast (Get-FkMod $Wt '540')
function Get-BlHandler($ast, [string]$start) {
    $s = @($ast.EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith($start) })
    if ($s.Count -ne 1) { throw "gestionnaire introuvable : $start" }
    return @($s[0].FindAll({ param($x) $x -is $tSbA }, $true))[0]
}
$tick = Get-BlHandler $a600 '$timer.Add_Tick({'
$tkTxt = @($tick.ScriptBlock.EndBlock.Statements | ForEach-Object { $_.Extent.Text })
$keep = @('$gwDoneTick = $false', 'if ($script:GwProc) {', 'if ($script:GwPortRetry -and -not $script:GwProc', 'if ($script:GwPortRetry -and $script:GwPortRetry.Hang', 'if ($script:WriteProg) { Update-WriteProgress }', 'Update-SeqEnd', 'if ($script:GwHangMsg')
$tkKeep = @(foreach ($k in $keep) { $x = @($tkTxt | Where-Object { $_.StartsWith($k) }); if ($x.Count -ne 1) { throw "instruction du minuteur : $k ($($x.Count))" }; $x[0] })
$sg = @((Get-Ast (Get-FkMod $Wt '110')).FindAll({ param($x) $x -is $tFnA -and $x.Name -ceq 'Start-Gw' }, $false))[0].Extent.Text
$i1 = $sg.IndexOf('    $psi = New-Object System.Diagnostics.ProcessStartInfo'); $i2 = $sg.IndexOf('    $p.StartInfo = $psi')
if ($i1 -lt 0 -or $i2 -lt $i1) { throw 'Start-Gw : creation du processus introuvable' }
$sg = $sg.Substring(0, $i1) + '    $p = New-BlProc $script:GwLastArgs' + $sg.Substring($i2 + '    $p.StartInfo = $psi'.Length)
$rs = @((Get-Ast (Get-FkMod $Wt '300')).FindAll({ param($x) $x -is $tAsgA -and $x.Left.Extent.Text -ceq '$busy' -and $x.Right.Extent.Text.Contains('$r.InCall') }, $true)); if ($rs.Count -ne 1) { throw 'garde de la restauration introuvable' }
$gen = Join-Path $here 'gen-gw.ps1'
[System.IO.File]::WriteAllText($gen, ((@($sg, ("function Invoke-BlTick {`r`n" + ($tkKeep -join "`r`n") + "`r`n}"), ('function Invoke-BlStop ' + (Get-BlHandler $a540 '$btnStop.Add_Click({').Extent.Text),
    ('function Invoke-BlClose ' + (Get-BlHandler $a600 '$form.Add_FormClosing({').Extent.Text), ("function Get-BlRestoreBusy(`$r) {`r`n" + $rs[0].Extent.Text + "`r`nreturn `$busy`r`n}")) -join "`r`n`r`n") + "`r`n"), $utf8b)
. $gen
$realHang = ${function:Test-GwEraseHang}; $realEnd = ${function:Test-GwHangEnd}
function Get-Date([string]$Format = '') { if ($Format) { return $script:Now.ToString($Format) }; return $script:Now }
function Append-Log($t, $raw) { [void]$script:FkLog.Add([string]$t) }
function Set-Busy([bool]$b) { $btnStop.Enabled = $b; $script:BlBusy.Add([string]$b) }
function Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') { $script:BlMsg.Add("$title|$buttons|$icon|$text"); if ($buttons -eq 'YesNo') { return 'Yes' }; return 'OK' }
function Stop-Restore([string]$why) { $script:BlWhy.Add("restauration : $why"); $script:Restore = $null }
function Stop-PrecompCalib([switch]$GwError) { $script:BlWhy.Add("calibration : $((Get-CalibStopCause $script:Cal ([bool]$GwError)).Text)"); $script:Cal = $null }

# --- gw simule ------------------------------------------------------------------------------------------------------------
$script:Now = [datetime]'2026-01-02T10:00:00'
function Get-BlTracks([string[]]$a) {
    # Pistes de --tracks (c= et h= ; toutes sinon), dans l ordre de gw
    $ts = "$(@($a | Where-Object { $_ -like '--tracks=*' })[0])"; $cs = '0-79'; $hs = '0-1'
    if ($ts -match '[=:]c=([\d,\-]+)') { $cs = $Matches[1] }; if ($ts -match '[=:]h=([\d,\-]+)') { $hs = $Matches[1] }
    $ex = { param($s) foreach ($p in ($s -split ',')) { if ($p -match '^(\d+)-(\d+)$') { [int]$Matches[1]..[int]$Matches[2] } else { [int]$p } } }
    return , [string[]]@(foreach ($c in @(& $ex $cs)) { foreach ($h in @(& $ex $hs)) { "$c.$h" } })
}
function Get-BlState {
    $e = $script:ErasePass; $p = $script:ProgPlan
    return (@("passe $(if ($e) { "$($e.Done)/$($e.N)/$($e.Per) dur $(if ($e.Hard) { "$($e.Hard.Seen) $($e.Hard.In)" })" })", "plan $(if ($p) { "$($p.Got) $(([double]$p.Done).ToString('0.###'))" })",
              "seq $($script:SeqCmds)", "etapes $($script:Chain.Count)", "file $($script:WriteQueue.Count)", "op $($script:ProgOp)", "efface $([bool]$script:GwIsErase)", "lecteur $($script:GwDriveKey)", "controle $([bool]$script:Rep)") -join ' ; ')
}
function New-BlProc([string[]]$a) {
    # Objet simule : n° de lancement -> comportement ($script:BlPlan) : K lignes « Erasing Track » puis silence (Kill : now, never,
    # late = parti au troisieme passage, old = Kill($true) refuse), Port : port introuvable, Code et Last : fin en erreur, Fail
    $n = $script:BlCmds.Count; $script:BlCmds.Add(@($a) -join ' '); $script:BlState.Add((Get-BlState))
    $b = $script:BlPlan[$n]; if (-not $b) { $b = @{} }
    $v = [string]$a[0]; $l = New-Object System.Collections.Generic.List[string]
    if ($b.Port) { $l.Add("could not open port 'COM9': FileNotFoundError(2, 'introuvable')") }
    elseif ($v -ceq 'erase') { $l.Add("Erasing $("$(@($a | Where-Object { $_ -like '--tracks=*' })[0])" -replace '^--tracks=', ''), revs=1"); foreach ($t in (Get-BlTracks $a)) { $l.Add("T${t}: Erasing Track") } }
    elseif ($v -ceq 'write') { $l.Add('Writing c=0-79:h=0-1'); foreach ($t in (Get-BlTracks $a)) { $l.Add("T${t}: Writing Track (Flux: 199.9ms period, 199.9 ms total, Terminate at index)") }; $l.Add('No tracks verified') }
    if ($b.Last) { $l.Add([string]$b.Last) }
    $code = 0; if ($b.Port) { $code = 1 } elseif ($b.Code) { $code = [int]$b.Code }
    $p = New-Object PSObject -Property @{ Args = $a; Lines = $l; Pos = 0; Stop = $(if ($b.K) { [int]$b.K + 1 } else { -1 }); Mode = $(if ($b.Kill) { [string]$b.Kill } else { 'now' }); Kills = 0; Left = -1; Gone = $false; ExitCode = $code; Fail = [bool]$b.Fail
                                          StandardOutput = (New-Object System.IO.StringReader('')); StandardError = (New-Object System.IO.StringReader('')) }
    $p | Add-Member ScriptProperty HasExited { [bool]$this.Gone }
    $p | Add-Member ScriptMethod Start { if ($this.Fail) { throw 'lancement refuse' }; return $true }
    $p | Add-Member ScriptMethod WaitForExit { param($ms) return [bool]$this.Gone }
    $p | Add-Member ScriptMethod Kill {
        if ($this.Mode -ceq 'old' -and $args.Count) { throw 'Kill(bool) absent' }
        $this.Kills++; if ($this.Gone) { return }
        if ($this.Mode -ceq 'late') { if ($this.Left -lt 0) { $this.Left = 3 } } elseif ($this.Mode -cne 'never') { $this.Gone = $true; $this.ExitCode = -1 }
    }
    [void]$script:BlProcs.Add($p)
    return $p
}
function Step-Bl([double]$ms = 200) {
    # Un passage du minuteur, $ms apres le precedent ; gw rend 60 lignes au plus par passage
    $script:Now = $script:Now.AddMilliseconds($ms); $p = $script:GwProc
    if ($p -and -not $p.Gone) {
        if ($p.Left -ge 0) { $p.Left--; if ($p.Left -lt 0) { $p.Gone = $true; $p.ExitCode = -1 } }
        else {
            for ($i = 0; $i -lt 60 -and $p.Pos -lt $p.Lines.Count -and $p.Pos -ne $p.Stop; $i++) { $script:OutQueue.Enqueue($p.Lines[$p.Pos]); $p.Pos++ }
            if ($p.Pos -ge $p.Lines.Count -and $p.Stop -lt 0) { $p.Gone = $true }
        }
    }
    Invoke-BlTick
}
function Reset-Bl($plan) {
    $script:BlPlan = $(if ($plan) { $plan } else { @{} }); $script:BlEnd = ''; $script:GwExe = $gwHere
    foreach ($n in 'BlCmds', 'BlState', 'BlBusy', 'BlMsg', 'BlWhy') { Set-Variable -Scope Script -Name $n -Value (New-Object System.Collections.Generic.List[string]) }
    $script:BlProcs = New-Object System.Collections.ArrayList
    $script:FkLog.Clear(); $script:Chain.Clear(); $script:WriteQueue.Clear(); $btnStop.Enabled = $false; $stOp.Text = ''
    foreach ($n in 'GwProc', 'GwDriveKey', 'GwPortRetry', 'GwHang', 'Restore', 'Rep', 'Cal', 'EraseLog', 'ErasePass', 'WriteProg', 'WriteProgLast', 'ProgPlan', 'SeqEnd', 'Detect', 'OpOverride', 'WriteWarm', 'TargetWritePending', 'GwCapture', 'QualView', 'WriteArgs') { Set-Variable -Scope Script -Name $n -Value $null }
    $script:QualView = @{ State = '' }; $script:GwHangN = 0; $script:GwHangOff = $false; $script:GwHangMsg = ''; $script:SeqCmds = 0; $script:GwIsErase = $false; $script:GwIsWrite = $false; $script:GwLastIncomplete = $false; $script:DriveActivity = @{}; $script:CalRedo = $null; $script:AlignLoop = $false; $script:LevelFieldsPending = $false
}
function Start-BlWrite([string]$i, [string]$reg, $plan) {
    # Vraie ecriture de l onglet, jusqu au lancement de sa premiere commande
    Reset-Bl $plan
    $r = Invoke-TmCase @{ Img = $im[$i]; Tgt = $true; Reg = $reg } '' -WriteOnly
    $e = @($r.F | Where-Object { "$_".StartsWith('ERREUR') }); if ($e.Count) { throw "$i $reg : $($e[0])" }
    if (-not $script:GwProc) { Invoke-NextChainStep }
    if (-not $script:GwProc) { throw "$i $reg : aucune commande lancee ; $($script:FkLog -join ' / ') ; $($script:BlMsg -join ' / ') ; $($r.F -join ' / ')" }
}
function Start-BlErase([string[]]$a, $plan) { Reset-Bl $plan; $null = New-ProgPlan @(, $a); Start-Gw $a }
function Wait-Bl([scriptblock]$until, [int]$max = 3000) { for ($i = 0; $i -lt $max; $i++) { if (& $until) { return $true }; Step-Bl }; return $false }
function Wait-BlEnd {
    # Jusqu au repos, ou jusqu a la relecture du controle (premiere commande read), ou a une etape sans gw
    if (-not (Wait-Bl { ($script:GwProc -and [string]$script:GwProc.Args[0] -ceq 'read') -or (-not $script:GwProc -and -not $script:GwPortRetry) } 6000)) { throw "operation sans fin : $($script:BlCmds.Count) commandes" }
    $script:BlEnd = $(if ($script:GwProc) { 'controle' } else { 'repos' })
}
function Get-BlFinal {
    # Etats a la fin de l operation, une fois le minuteur passe
    $e = $script:EraseLog
    return (@((Get-BlState), "effacees $(if ($e) { @($e.Erased.Keys | Sort-Object) -join ',' })", "ecrites $(if ($e) { @($e.Written.Keys | Sort-Object) -join ',' })", "code $($script:GwLastCode) $($script:GwLastIncomplete)", "fin $($script:BlEnd) $(if ($script:WriteProgLast) { $script:WriteProgLast.Text })",
              "activite $(@($script:DriveActivity.Keys | Sort-Object) -join ',')", "barre $($stOp.Text -replace '\d\d:\d\d:\d\d$', '')") -join ' ; ')
}
function Get-LogCount([string]$start) { return @($script:FkLog | Where-Object { "$_".StartsWith($start) }).Count }
function Test-Same($a, $b) { return ((@($a) -join "`n") -ceq (@($b) -join "`n")) }
$tR = 'gw ne répondait plus depuis {0} s pendant l''effacement de la piste {1} : Studio l''a arrêté et relance l''effacement (essai {2} sur {3}). Laissez la disquette en place.'
$tS = 'gw ne répondait plus pendant l''effacement : l''opération est arrêtée.'
$tN = 'gw ne répondait plus pendant l''effacement de la piste {0} : l''opération est interrompue.'
$tV = 'Les pistes déjà effacées sont vierges.'
$tH = 'Vérifiez le câble USB et l''alimentation du lecteur, puis relancez l''opération. Si le blocage revient, insérez une disquette déjà enregistrée, cliquez sur « MESURER LA DISQUETTE », puis remettez votre disquette et relancez.'
$tL = 'Relance de l''effacement annulée : trop de temps a passé depuis l''arrêt de gw (ordinateur en veille ?). Vérifiez la disquette, puis relancez l''opération.'
$tO = 'Relance de l''effacement annulée : l''opération a été abandonnée entre-temps.'
$tB = 'Relance de l''effacement annulée : l''heure de l''ordinateur a changé pendant l''attente. Vérifiez la disquette, puis relancez l''opération.'
$tK = 'gw ne répond plus et Studio n''a pas pu l''arrêter. Débranchez le câble USB du Greaseweazle, attendez quelques secondes et rebranchez-le ; l''opération sera abandonnée.'
$tC = 'gw ne répondait plus pendant un effacement'
$eOne = [string[]]@('erase', '--drive=A', '--hfreq', '--tracks=c=0-3:h=0-1')

'--- A : detection'
try {
    $b = @()
    function Set-BlDirect([string[]]$a, [string]$last) { Reset-Bl $null; $script:OutQueue = New-Object System.Collections.Queue; $script:GwLastArgs = $a; $script:GwProc = New-BlProc $a; $script:GwLastOut = $script:Now; $script:GwLastLine = $last; $script:GwSilentWarned = $false; $script:GwQuietAt = $null; $script:GwQuietRef = $null }
    Set-BlDirect $eOne 'T0.0: Erasing Track'; $t0 = $script:Now; [void](Test-GwEraseHang $t0)
    for ($i = 1; $i -le 149; $i++) { if (Test-GwEraseHang $t0.AddMilliseconds(100 * $i)) { $b += "arret a $($i / 10) s" } }
    $k149 = $script:GwProc.Kills; $h15 = Test-GwEraseHang $t0.AddMilliseconds(15000)
    if ($k149 -ne 0 -or -not $h15 -or $script:GwProc.Kills -ne 1 -or $script:GwHang.Track -cne '0.0' -or $script:GwHang.Sec -ne 15) { $b += "14,9 s : $k149 ; 15 s : $h15, $($script:GwProc.Kills), piste $($script:GwHang.Track)" }
    Set-BlDirect $eOne 'T0.0: Erasing Track'; $t0 = $script:Now; [void](Test-GwEraseHang $t0)
    for ($i = 1; $i -le 74; $i++) { [void](Test-GwEraseHang $t0.AddMilliseconds(200 * $i)) }
    $script:GwLastOut = $t0.AddMilliseconds(14850); $script:GwLastLine = 'T0.1: Erasing Track'; [void](Test-GwEraseHang $t0.AddMilliseconds(15000))
    for ($i = 1; $i -le 74; $i++) { if (Test-GwEraseHang $t0.AddMilliseconds(15000 + 200 * $i)) { $b += 'arret apres une ligne recue' } }
    if (-not (Test-GwEraseHang $t0.AddMilliseconds(30000)) -or $script:GwHang.Track -cne '0.1') { $b += 'pas d arret 15 s apres la ligne recue' }
    Start-BlErase $eOne @{ 0 = @{ K = 1; Kill = 'old' } }; if (-not (Wait-Bl { $script:GwPortRetry } 100) -or $script:BlProcs[0].Kills -ne 1) { $b += 'repli Kill() (Windows PowerShell 5.1)' }
    if ([int]$script:GwHangSec -ne 15 -or [int]$script:GwHangMax -ne 2 -or [int]$script:GwHangLateSec -ne 60 -or [int]$script:GwHangStuckSec -ne 10) { $b += 'constantes' }
    Chk 'A1' ($b.Count -eq 0) "rien a 14,9 s, arret a 15 s ; une ligne recue remet le compte a zero ; repli Kill() ; ecarts : $(Get-Bad $b)"
    $b = @(); $T1 = 'T40.0: Erasing Track'
    foreach ($x in @(@(@('read', '--drive=0', '"x.scp"'), 'T0.0: Raw Flux (1 flux in 1 ms)'), @(@('read', '--drive=0', '"x.scp"'), $T1), @(@('write', '--drive=0', '--pre-erase', '"x.ipf"'), $T1), @(@('clean', '--drive=0'), $T1), @(@('update'), $T1), @(@('convert', '"a"', '"b"'), $T1),
                     @(@('erase --drive=0 --hfreq'), $T1), @(@('erase --drive=0 --hfreq', ''), $T1), @(@('erase', '--drive=0', '--revs=2'), $T1), @(@('erase', '--drive=0', '--revs', '2'), $T1), @(@('Erase', '--drive=0'), $T1),
                     @(@('erase', '--drive=0'), ''), @(@('erase', '--drive=0'), 'Erasing c=0-79:h=0-1, revs=1'), @(@('erase', '--drive=0'), 'Command Failed: Seek: Track 0 not found'))) {
        Set-BlDirect ([string[]]$x[0]) $x[1]; $n = 0
        for ($i = 0; $i -le 1200; $i++) { if (Test-GwEraseHang $script:Now.AddMilliseconds(500 * $i)) { $n++ } }
        if ($n -or $script:GwProc.Kills -or $script:GwHang) { $b += "$($x[0] -join ' ') / $($x[1])" }
    }
    Chk 'A2' ($b.Count -eq 0) "10 min de silence, 14 commandes ou dernieres lignes : jamais arretees ; ecarts : $(Get-Bad $b)"
    $b = @()
    foreach ($jump in 7200, -3600, 28800) {
        Set-BlDirect $eOne 'T0.0: Erasing Track'; $t = $script:Now; [void](Test-GwEraseHang $t)
        for ($i = 0; $i -lt 50; $i++) { $t = $t.AddMilliseconds(200); if (Test-GwEraseHang $t) { $b += "arret avant le saut de $jump s" } }
        $t = $t.AddSeconds($jump); if (Test-GwEraseHang $t) { $b += "arret au saut de $jump s" }
        $w = $(if ($jump -gt 0) { 19 } else { 24 })
        for ($i = 0; $i -lt $w; $i++) { $t = $t.AddMilliseconds(200); if (Test-GwEraseHang $t) { $b += "arret trop tot apres le saut de $jump s ($i)" } }
        if (-not (Test-GwEraseHang $t.AddMilliseconds(200))) { $b += "pas d arret apres le saut de $jump s" }
    }
    foreach ($x in @(@(@('update'), $false), @(@('update --bootloader'), $false), @(@('update', '--tag=v1'), $false), @(@('read', '--drive=0', '"update.scp"'), $true), @(@('clean', '--drive=0'), $true))) {
        Set-BlDirect ([string[]]$x[0]) ''; $q = Test-GwSilence $script:Now.AddSeconds(95)
        if ($q -ne $x[1] -or $script:FkLog.Count -ne [int]$x[1]) { $b += "silence de 95 s, $($x[0] -join ' ') : $q" }
    }
    Chk 'A3' ($b.Count -eq 0) "saut de 2 h, de 8 h : 1 s comptee ; recul de 1 h : rien ; « gw update » sans conseil a 90 s, read et clean avec ; ecarts : $(Get-Bad $b)"
} catch { Chk 'A' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- B : relance'
try {
    # Ecriture de reference : piste protegee 71.1, 8 passes (4 + 4), avec le renfort des pistes difficiles
    Start-BlWrite 'k' 'n=8' $null; Wait-BlEnd
    $r0 = @{ C = @($script:BlCmds); S = @($script:BlState); F = (Get-BlFinal); L = @($script:FkLog) }
    $iH = [array]::IndexOf([string[]]$r0.C, 'erase --drive=A --hfreq --tracks=c=71:h=1'); $iF = [array]::IndexOf([string[]]$r0.C, 'erase --drive=A --hfreq --tracks=c=0-79:h=0-1'); $nE = @($r0.C | Where-Object { $_.StartsWith('erase ') }).Count
    $b = @()
    foreach ($x in @(@($iF, '0.0'), @($iH, '71.1'), @(0, '71.1'))) {
        Start-BlWrite 'k' 'n=8' @{ $x[0] = @{ K = 1 } }
        if (-not (Wait-Bl { $script:GwPortRetry })) { $b += "$($x[1]) : pas de relance posee"; continue }
        $q = "$($script:Chain.Count)/$($script:WriteQueue.Count)"; $n = $script:BlCmds.Count; $lw = [string]$script:FkLog[$script:FkLog.Count - 1]
        $t = $script:Now; [void](Wait-Bl { $script:GwProc } 100); $ms = ($script:Now - $t).TotalMilliseconds
        if ($script:BlCmds.Count -ne $n + 1 -or $script:BlCmds[$n] -cne $script:BlCmds[$n - 1] -or $q -cne "$($script:Chain.Count)/$($script:WriteQueue.Count)") { $b += "$($x[1]) : commande ou file" }
        if ($lw -cne ($tR -f 15, $x[1], 1, 2)) { $b += "$($x[1]) : « $lw »" }; if ($ms -lt 3000 -or $ms -gt 3400) { $b += "$($x[1]) : attente $ms ms" }
    }
    $aO = [string[]]@('erase', '--drive=A', '--hfreq', '--tracks=c=0-79:h=0-1:h1.off=-8:step=1'); Start-BlErase $aO @{ 0 = @{ K = 1 } }; Wait-BlEnd
    if ($script:BlCmds.Count -ne 2 -or $script:BlCmds[0] -cne ($aO -join ' ') -or $script:BlCmds[1] -cne ($aO -join ' ')) { $b += "h1.off : $($script:BlCmds -join ' , ')" }
    Chk 'B1' ($b.Count -eq 0 -and $iH -gt 0 -and $iF -gt 0) "0.0 d une passe entiere (commande $iF), 71.1 d une passe de pistes choisies (0 et $iH), « h1.off » : memes arguments apres 3 s, file intacte ; ecarts : $(Get-Bad $b)"
    $b = @()
    foreach ($x in @(@{ $iF = @{ K = 1 } }, @{ 0 = @{ K = 1 } }, @{ $iF = @{ K = 37; Kill = 'late' }; ($iF + 1) = @{ K = 1 } }, @{ ($nE - 1) = @{ K = 1 } })) {
        Start-BlWrite 'k' 'n=8' $x; Wait-BlEnd
        $dead = @($x.Keys); $c = @(); $s = @(); for ($i = 0; $i -lt $script:BlCmds.Count; $i++) { if ($dead -notcontains $i) { $c += $script:BlCmds[$i]; $s += $script:BlState[$i] } }
        $n = "$($dead -join ',')"
        if (-not (Test-Same $c $r0.C)) { $b += "$n : commandes" }; if (-not (Test-Same $s $r0.S)) { $b += "$n : etats au lancement : $(@(for ($i = 0; $i -lt $s.Count; $i++) { if ($s[$i] -cne $r0.S[$i]) { "$i : $($s[$i]) // $($r0.S[$i])" } })[0])" }
        if ((Get-BlFinal) -cne $r0.F) { $b += "$n : fin « $(Get-BlFinal) » au lieu de « $($r0.F) »" }
        if ($script:BlMsg.Count -or (Get-LogCount '<<< ') -ne $script:BlCmds.Count - [int]($script:BlEnd -ceq 'controle') -or (Get-LogCount 'gw ne répondait plus depuis') -ne $dead.Count -or [int]$script:GwHangN) { $b += "$n : avis, lignes de fin ou compte" }
        # Journal : celui de la reference, plus trois lignes par blocage (sa fin, la relance, la commande) et ses pistes
        $l = @($script:FkLog | Where-Object { -not "$_".StartsWith('gw ne répondait') -and "$_" -notmatch '^(<<<|>>>|T\d|Erasing )' }); $l0 = @($r0.L | Where-Object { "$_" -notmatch '^(<<<|>>>|T\d|Erasing )' }); if (-not (Test-Same $l $l0)) { $b += "$n : journal" }
    }
    Chk 'B2' ($b.Count -eq 0 -and $r0.C.Count -gt $nE) "relance reussie (1re, pleine, derniere passe ; deux blocages) : $($r0.C.Count) commandes, etats a chaque lancement et a la fin egaux a l ecriture sans blocage ; ecarts : $(Get-Bad $b)"
    $b = @()
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 }; ($iF + 1) = @{ K = 2 }; ($iF + 2) = @{ K = 1 } }; [void](Wait-Bl { $script:BlMsg.Count } 2000); for ($i = 0; $i -lt 400; $i++) { Step-Bl }
    $wd = $script:BlMsg[0]; $k = $script:BlCmds.Count
    if ($k -ne $iF + 3 -or @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count) { $b += "$k commandes : $($script:BlCmds[$k - 1])" }
    if ($script:Chain.Count -or $script:WriteQueue.Count -or $script:Rep -or $script:GwProc -or $script:GwPortRetry -or $btnStop.Enabled) { $b += 'sequence ou boutons' }
    if ($script:BlMsg.Count -ne 1 -or -not $wd.StartsWith('Effacement interrompu|OK|Warning|' + ($tN -f '0.0') + "`n`n") -or -not $wd.EndsWith("`n`n" + $tH) -or -not $wd.Contains('Écriture arrêtée pendant l''effacement (passe 5 sur 8) : rien n''a été écrit ; les pistes déjà effacées sont vierges.')) { $b += "avis : $($script:BlMsg.Count) « $wd »" }
    if ((Get-LogCount $tS) -ne 1 -or -not $script:FkLog.Contains(($tR -f 15, '0.1', 2, 2)) -or (Get-LogCount '<<< ') -ne $k -or [string]$lblWCal.Text -cne 'Contrôle après écriture interrompu.') { $b += "journal, ou libelle « $($lblWCal.Text) »" }
    if ([int]$script:GwHangN -or $script:GwHang -or $script:GwHangMsg) { $b += 'etat du surveillant' }
    $script:BlPlan = @{ $k = @{ K = 1 } }; Start-Gw $eOne; Wait-BlEnd; if ($script:BlCmds.Count -ne $k + 2 -or $script:GwLastCode -ne 0 -or -not $script:FkLog.Contains(($tR -f 15, '0.0', 1, 2))) { $b += 'operation suivante : relances non remises a zero' }
    Chk 'B3' ($b.Count -eq 0) "trois blocages : deux relances, arret, file videe, un avis (cause, disquette, remede), aucune ecriture ; operation suivante : deux relances de nouveau ; ecarts : $(Get-Bad $b)"
    $b = @()
    Start-BlErase ([string[]]@('erase', '--drive=A', '--fake-index=300rpm', '--tracks=c=0-3:h=0-1')) @{ 0 = @{ K = 1 } }; Wait-BlEnd; for ($i = 0; $i -lt 400; $i++) { Step-Bl }
    if ($script:BlCmds.Count -ne 1 -or $script:BlMsg.Count -ne 1 -or -not $script:BlMsg[0].Contains("`n`n$tV`n`n") -or $script:GwLastCode -ne -1 -or $script:BlProcs[0].Kills -ne 1 -or (Get-LogCount $tS) -ne 1) { $b += "$($script:BlCmds.Count) commande(s), $($script:BlMsg.Count) avis" }
    Chk 'B4' ($b.Count -eq 0) "--fake-index : arret, un avis, aucune relance ; ecarts : $(Get-Bad $b)"
    $b = @(); $p5 = @{}; foreach ($i in 0, 1, 3, 4) { $p5[$i] = @{ K = 1 } }
    Start-BlWrite 'k' 'n=8' $p5; Wait-BlEnd; if ($script:BlMsg.Count -or $script:BlCmds.Count -ne $r0.C.Count + 4 -or (Get-LogCount 'gw ne répondait plus depuis') -ne 4) { $b += "$($script:BlCmds.Count) commandes, $($script:BlMsg.Count) avis" }
    Chk 'B5' ($b.Count -eq 0) "deux commandes bloquees deux fois chacune : quatre relances, ecriture finie ; ecarts : $(Get-Bad $b)"
} catch { Chk 'B' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- C : arret, fermeture, abandon'
try {
    $b = @(); $n = 0
    function Invoke-BlUser([string]$who) { if ($who -ceq 'fermer') { $ev = New-Object PSObject -Property @{ Cancel = $false }; $ev | ForEach-Object { Invoke-BlClose } } else { Invoke-BlStop } }
    foreach ($who in 'arreter', 'fermer') { foreach ($kill in 'now', 'late', 'never') { foreach ($rs in $false, $true) {
        foreach ($when in 'debut', '10 s', 'arret', 'arret+1', 'attente', 'attente+2s') {
            if ($kill -ceq 'never' -and $when.StartsWith('attente')) { continue }
            Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1; Kill = $kill } }; if ($rs) { $script:Restore = @{ Stage = 'write'; OnOriginal = $false } }
            [void](Wait-Bl { $script:BlCmds.Count -eq $iF + 1 }); Step-Bl
            switch -Wildcard ($when) {
                '10 s' { for ($i = 0; $i -lt 50; $i++) { Step-Bl } }
                'arret*' { [void](Wait-Bl { $script:GwHang -or $script:GwPortRetry } 100); if ($when.EndsWith('+1')) { Step-Bl } }
                'attente*' { [void](Wait-Bl { $script:GwPortRetry } 100); if ($when.EndsWith('2s')) { for ($i = 0; $i -lt 10; $i++) { Step-Bl } } }
            }
            Invoke-BlUser $who; $n++
            for ($i = 0; $i -lt 150; $i++) { Step-Bl }
            if ($kill -ceq 'never') { $script:BlProcs[$iF].Gone = $true; $script:BlProcs[$iF].ExitCode = 1; for ($i = 0; $i -lt 50; $i++) { Step-Bl } }
            $id = "$who, $when, Kill $kill, restauration $rs"
            if ($script:BlCmds.Count -ne $iF + 1) { $b += "$id : relance" }
            if ($script:GwProc -or $script:GwPortRetry -or $script:GwHangOff -or $script:BlMsg.Count -gt [int]($rs -and $who -ceq 'fermer')) { $b += "$id : etat final, $($script:BlMsg.Count) message(s)" }
            if ($who -ceq 'arreter' -and $btnStop.Enabled) { $b += "$id : boutons" }
        }
    } } }
    # gw sans port, fini apres les 200 ms d « Arreter » : pas de reprise de port non plus
    foreach ($who in 'arreter', 'fermer') { Start-BlErase $eOne @{ 0 = @{ Port = $true } }; Invoke-BlUser $who; $script:BlProcs[0].Gone = $true; $script:BlProcs[0].ExitCode = 1; $script:GwPortLost = $true; for ($i = 0; $i -lt 40; $i++) { Step-Bl }; if ($script:BlCmds.Count -ne 1) { $b += "$who : reprise de port" } }
    # Operation suivante surveillee de nouveau
    Start-BlErase $eOne @{ 0 = @{ K = 1; Kill = 'late' }; 1 = @{ K = 1 } }; Step-Bl; Invoke-BlStop; for ($i = 0; $i -lt 10; $i++) { Step-Bl }; Start-Gw $eOne; Wait-BlEnd; if ($script:BlCmds.Count -ne 3 -or $script:GwLastCode -ne 0) { $b += 'operation suivante non surveillee' }
    Chk 'C1' ($b.Count -eq 0 -and $n -eq 64) "$n arrets et fermetures : aucune relance, ni reprise de port ; operation suivante surveillee ; ecarts : $(Get-Bad $b)"
    $b = @()
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1; Kill = 'never' } }; [void](Wait-Bl { $script:GwHang }); for ($i = 0; $i -lt 48; $i++) { Step-Bl }
    if ($script:FkLog.Contains($tK)) { $b += 'consigne avant 10 s' }; for ($i = 0; $i -lt 600; $i++) { Step-Bl }
    if ((Get-LogCount $tK) -ne 1 -or $stOp.Text -cne 'gw bloqué : débranchez le câble USB du Greaseweazle' -or (Get-LogCount 'gw ne donne plus') -or $script:BlProcs[$iF].Kills -ne 1 -or $script:BlMsg.Count) { $b += "consigne : $(Get-LogCount $tK), « $($stOp.Text) »" }
    $script:BlProcs[$iF].Gone = $true; $script:BlProcs[$iF].ExitCode = 1; for ($i = 0; $i -lt 400; $i++) { Step-Bl }
    if ($script:BlCmds.Count -ne $iF + 1 -or $script:BlMsg.Count -ne 1 -or $btnStop.Enabled -or $script:WriteQueue.Count) { $b += "apres le debranchement : $($script:BlCmds.Count) commandes, $($script:BlMsg.Count) avis" }
    Chk 'C2' ($b.Count -eq 0) "gw toujours la 10 s apres l arret demande : une consigne, puis un avis ; aucune relance ; ecarts : $(Get-Bad $b)"
    $b = @()
    foreach ($s in 50, 7200) {
        Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); Step-Bl (1000 * $s); for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        $late = ($s -gt 60)
        if (($script:BlCmds.Count -eq $iF + 1) -ne $late -or $script:BlMsg.Count -ne [int]$late) { $b += "veille de $s s : $($script:BlCmds.Count) commandes, $($script:BlMsg.Count) avis" }
        if ($late -and (-not $script:BlMsg[0].Contains($tL + "`n`n" + 'Écriture arrêtée pendant l''effacement (passe 5 sur 8)') -or $btnStop.Enabled -or $script:WriteQueue.Count -or $script:Chain.Count -or $script:GwHangN)) { $b += "veille de $s s : « $($script:BlMsg[0]) »" }
    }
    # Horloge reculee pendant l attente : d une heure, annulee aussitot ; de 2 s, relancee
    foreach ($s in 3600, 2) {
        Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); Step-Bl (-1000 * $s); $n = $script:BlMsg.Count; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        $bk = ($s -gt 60)
        if (($script:BlCmds.Count -eq $iF + 1) -ne $bk -or $n -ne [int]$bk -or $script:BlMsg.Count -ne [int]$bk) { $b += "recul de $s s : $($script:BlCmds.Count) commandes, $n puis $($script:BlMsg.Count) avis" }
        if ($bk -and (-not ([string]$script:BlMsg[0]).Contains($tB + "`n`n" + 'Écriture arrêtée pendant l''effacement (passe 5 sur 8)') -or $btnStop.Enabled -or $script:WriteQueue.Count)) { $b += "recul de $s s : « $($script:BlMsg[0]) »" }
    }
    # Restauration avec controle prevu, veille pendant l attente : cause exacte, une fois, et non « controle interrompu »
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 } }; $script:Restore = @{ Stage = 'write'; OnOriginal = $false }; [void](Wait-Bl { $script:GwPortRetry }); $rp = [bool]$script:Rep; Step-Bl 7200000; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
    if (-not $rp -or "$($script:BlWhy -join ' , ')" -cne "restauration : $tC" -or $script:Rep -or $script:BlMsg.Count -ne 1) { $b += "restauration, veille : controle prevu $rp, « $($script:BlWhy -join ' , ') »" }
    # Operation abandonnee sans passer par « Arreter » : etapes videes ; puis autre commande gw lancee et finie entre-temps
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); $script:Chain.Clear(); $script:WriteQueue.Clear(); $script:Rep = $null; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
    if ($script:BlCmds.Count -ne $iF + 1 -or (Get-LogCount $tO) -ne 1 -or $btnStop.Enabled -or $script:BlMsg.Count) { $b += 'etapes videes' }
    Start-BlErase $eOne @{ 0 = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); Start-Gw ([string[]]@('rpm', '--drive=A')); for ($i = 0; $i -lt 50; $i++) { Step-Bl }
    if ($script:BlCmds.Count -ne 2 -or (Get-LogCount $tO) -ne 1 -or $btnStop.Enabled) { $b += "autre commande : $($script:BlCmds -join ' , ')" }
    # Reset-GwSequence pendant l arret : gw encore la, plus aucune relance
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1; Kill = 'late' } }; [void](Wait-Bl { $script:GwHang }); Reset-GwSequence; for ($i = 0; $i -lt 50; $i++) { Step-Bl }; if ($script:BlCmds.Count -ne $iF + 1) { $b += 'sequence abandonnee pendant l arret' }
    Chk 'C3' ($b.Count -eq 0) "veille de 50 s : relance ; de 2 h : annulee, un avis ; horloge reculee : annulee aussitot ; restauration avec controle : cause exacte ; operation abandonnee, autre commande, sequence abandonnee : aucune relance ; ecarts : $(Get-Bad $b)"
    $b = @()
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 }; ($iF + 1) = @{ Port = $true } }; Wait-BlEnd; if ($script:BlCmds.Count -ne $r0.C.Count + 2 -or $script:BlMsg.Count -or (Get-BlFinal) -cne $r0.F) { $b += "port retrouve : $($script:BlCmds.Count) commandes" }
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 }; ($iF + 1) = @{ Port = $true }; ($iF + 2) = @{ Port = $true } }; Wait-BlEnd; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
    if ($script:BlCmds.Count -ne $iF + 3 -or $script:WriteQueue.Count -or (Get-LogCount 'ERREUR : Greaseweazle déconnecté') -ne 1 -or (Get-LogCount 'Écriture arrêtée pendant l''effacement (passe 5 sur 8)') -ne 1 -or $btnStop.Enabled -or $script:GwHangN) { $b += "port perdu : $($script:BlCmds.Count) commandes" }
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 }; ($iF + 1) = @{ Port = $true } }; [void](Wait-Bl { $script:BlCmds.Count -eq $iF + 2 }); [void](Wait-Bl { $script:GwPortRetry }); $script:Chain.Clear(); $script:WriteQueue.Clear(); $script:Rep = $null; for ($i = 0; $i -lt 50; $i++) { Step-Bl }; if ($script:BlCmds.Count -ne $iF + 2) { $b += 'port perdu puis operation abandonnee : relance' }
    Chk 'C4' ($b.Count -eq 0) "port perdu a la relance : une reprise, ecriture finie ; perdu de nouveau : arret, cause et etat de la disquette ; ecarts : $(Get-Bad $b)"
    $b = @()
    foreach ($m in 'absent', 'echec') {
        Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 }; ($iF + 1) = @{ Fail = ($m -ceq 'echec') } }; [void](Wait-Bl { $script:GwPortRetry }); if ($m -ceq 'absent') { $script:GwExe = Join-Path $here 'nulle-part' }
        for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        if ($btnStop.Enabled -or $script:GwProc -or $script:WriteQueue.Count -or (Get-LogCount 'Écriture arrêtée pendant l''effacement (passe 5 sur 8)') -ne 1 -or $script:BlMsg.Count -ne [int]($m -ceq 'absent') -or $stOp.Text -like '*en cours*') { $b += "$m : boutons $($btnStop.Enabled), $($script:BlMsg.Count) message(s), « $($stOp.Text) »" }
    }
    Chk 'C5' ($b.Count -eq 0) "gw.exe absent, ou lancement en echec, a la relance : operation arretee, boutons rendus, etat de la disquette au journal ; ecarts : $(Get-Bad $b)"
    $b = @()
    Reset-Bl @{ 0 = @{ K = 1 } }; Start-WriteProgress @(, $eOne) $false; Start-Gw $eOne; $script:BlBusy.Clear(); [void](Wait-Bl { $script:GwPortRetry }); $op = [string]$stOp.Text
    for ($i = 0; $i -lt 14; $i++) { Step-Bl; if (-not $script:WriteProg -or $script:WriteProgLast -or $script:BlBusy.Contains('False') -or -not $btnStop.Enabled -or (Get-AppBusy) -cne 'gw' -or $stOp.Text -cne $op -or (Test-OpIdle)) { $b += "attente, passage $i" } }
    $r = @{ Waiting = $false; InCall = $false }; if (-not (Get-BlRestoreBusy $r)) { $b += 'garde de la restauration' }
    Wait-BlEnd; if ($script:BlCmds.Count -ne 2 -or -not $script:WriteProgLast -or $script:WriteProgLast.Text -cne 'Écriture terminée.' -or $btnStop.Enabled -or (Get-BlRestoreBusy $r)) { $b += 'fin apres la relance' }
    Chk 'C6' ($b.Count -eq 0 -and $op -like '*en cours*') "derniere commande de la file : operation toujours en cours pendant l attente, fin annoncee apres la relance ; ecarts : $(Get-Bad $b)"
} catch { Chk 'C' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- D : cause dite par chaque operation'
try {
    $b = @(); $p3 = @{ 0 = @{ K = 1 }; 1 = @{ K = 1 }; 2 = @{ K = 1 } }
    foreach ($m in 'outils', 'restauration', 'restauration-seule', 'calibration', 'controle') {
        if ($m -ceq 'controle') {
            # Reecriture d une piste faible : effacements de la passe, vrais Start-WriteCheck et Invoke-WriteCheckAnalysis
            Reset-Bl $null; $im['w'] = $im['k']; $script:BlPlan = @{ 0 = @{ K = 1 } }
            $r = Invoke-TmCase @{ Img = $im['o']; Tgt = $true; Reg = 'n=8' } '' -WriteOnly; $script:TmWeak = @('1.0'); $script:Chain.Clear(); $script:WriteQueue.Clear(); $script:GwProc = $null
            Start-WriteCheck; foreach ($f in @($script:Rep.Scps)) { [System.IO.File]::WriteAllBytes([string]$f, [byte[]]@()) }
            $script:GwProc = $null; $script:Chain.Clear(); $n0 = $script:BlCmds.Count; $script:BlPlan = @{ ($n0 + 2) = @{ K = 1 }; ($n0 + 3) = @{ K = 1 }; ($n0 + 4) = @{ K = 1 } }; $script:FkLog.Clear(); $script:BlMsg.Clear(); $script:BlCmds.Clear(); $script:BlProcs.Clear(); $script:BlPlan = @{ 2 = @{ K = 1 }; 3 = @{ K = 1 }; 4 = @{ K = 1 } }
            Invoke-WriteCheckAnalysis
        } else {
            Reset-Bl $p3; $null = New-ProgPlan @(, $eOne)
            if ($m -ne 'outils' -and $m -ne 'restauration-seule') { $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }) }
            if ($m.StartsWith('restauration')) { $script:Restore = @{ Stage = 'write' } }; if ($m -ceq 'calibration') { $script:Cal = @{ Mode = 'full' } }
            Start-Gw $eOne
        }
        [void](Wait-Bl { $script:BlMsg.Count } 2000); for ($i = 0; $i -lt 100; $i++) { Step-Bl }
        $why = "$($script:BlWhy -join ' , ')"; $w = @{ 'restauration' = "restauration : $tC"; 'restauration-seule' = "restauration : $tC"; 'calibration' = "calibration : $tC" }[$m]
        if ($why -cne "$w") { $b += "$m : cause « $why »" }
        $er = @($script:BlCmds | Where-Object { $_.StartsWith('erase') }).Count
        if ($script:BlMsg.Count -ne 1 -or $er -ne $(if ($m -ceq 'controle') { 5 } else { 3 }) -or $script:BlCmds.Count -ne $er) { $b += "$m : $($script:BlMsg.Count) avis, $($script:BlCmds.Count) commandes" }
        if ((Get-LogCount '<<< ') -ne (Get-LogCount '>>> gw')) { $b += "$m : $(Get-LogCount '<<< ') fins pour $(Get-LogCount '>>> gw') commandes" }
        if ($script:Rep -or $script:Cal -or $script:Restore -or $btnStop.Enabled -or $script:GwHangMsg) { $b += "$m : pas au repos" }
        if ($m -ceq 'controle' -and -not @($script:FkLog | Where-Object { "$_".Contains('effacée(s) et non réécrite(s) après l''arrêt de gw : 1.0.') }).Count) { $b += "$m : piste vierge non citee" }
    }
    Chk 'D1' ($b.Count -eq 0) "Outils, restauration (avec ou sans suite), calibration, reecriture du controle : cause exacte, un avis, une fin par commande ; ecarts : $(Get-Bad $b)"
} catch { Chk 'D1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    # Reecriture de deux pistes faibles, une par tete : la premiere est reecrite quand l effacement de la seconde se bloque
    function Start-BlCheck([string[]]$weak, $plan) {
        Reset-Bl $null; $im['w'] = $im['k']
        $null = Invoke-TmCase @{ Img = $im['o']; Tgt = $true; Reg = 'n=8' } '' -WriteOnly; $script:TmWeak = $weak; $script:Chain.Clear(); $script:WriteQueue.Clear(); $script:GwProc = $null
        Start-WriteCheck; foreach ($f in @($script:Rep.Scps)) { [System.IO.File]::WriteAllBytes([string]$f, [byte[]]@()) }
        $script:GwProc = $null; $script:Chain.Clear(); $script:FkLog.Clear(); $script:BlMsg.Clear(); $script:BlCmds.Clear(); $script:BlProcs.Clear(); $script:BlPlan = $plan
        Invoke-WriteCheckAnalysis
    }
    $b = @(); Start-BlCheck @('1.0', '2.1') @{}; Wait-BlEnd
    $w1 = [array]::FindIndex([string[]]$script:BlCmds, [Predicate[string]] { param($x) $x.StartsWith('write') }); $i2 = $w1 + 1; $c2 = [string]$script:BlCmds[$i2]
    if ($w1 -lt 1 -or -not $c2.StartsWith('erase') -or $c2 -notmatch 'c=2:h=1' -or @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count -ne 2) { $b += "commandes de la passe : $($script:BlCmds -join ' , ')" }
    foreach ($m in 'trois blocages', 'veille', 'premiere piste') {
        $i0 = $(if ($m -ceq 'premiere piste') { 0 } else { $i2 }); $bl = $(if ($m -ceq 'premiere piste') { '1.0' } else { '2.1' })
        Start-BlCheck @('1.0', '2.1') $(if ($m -ceq 'veille') { @{ $i0 = @{ K = 1 } } } else { @{ $i0 = @{ K = 1 }; ($i0 + 1) = @{ K = 1 }; ($i0 + 2) = @{ K = 1 } } })
        if ($m -ceq 'veille') { [void](Wait-Bl { $script:GwPortRetry }); Step-Bl 7200000 }
        [void](Wait-Bl { $script:BlMsg.Count } 2000); for ($i = 0; $i -lt 100; $i++) { Step-Bl }
        $t = [string]$script:BlMsg[0]; $p = @($t -split "`n`n"); $d = [string]$p[1]
        if ($script:BlMsg.Count -ne 1 -or -not $d.StartsWith('Contrôle après écriture : piste(s) effacée(s)') -or -not $d.Contains("non réécrite(s) après l'arrêt de gw : $bl. Elles sont vierges sur la disquette") -or $t.Contains($tV)) { $b += "$m : $($script:BlMsg.Count) avis, « $t »" }
        if (-not $p[0].Contains($(if ($m -ceq 'veille') { $tL } else { ($tN -f $bl) }))) { $b += "$m : cause « $($p[0]) »" }
        if (@($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count -ne $(if ($m -ceq 'premiere piste') { 0 } else { 1 }) -or $script:Rep -or $btnStop.Enabled) { $b += "$m : ecritures ou etat final" }
    }
    # Effacement des Outils apres un controle fini : l ancien suivi de ses pistes ne sert pas
    Start-BlErase $eOne @{ 0 = @{ K = 1 }; 1 = @{ K = 1 }; 2 = @{ K = 1 } }; $script:EraseLog = @{ Owner = 'check'; Round = 1; Erased = @{ '5.0' = $true }; Written = @{} }; [void](Wait-Bl { $script:BlMsg.Count } 2000)
    if (-not ([string]$script:BlMsg[0]).Contains("`n`n$tV`n`n")) { $b += "Outils apres un controle : « $($script:BlMsg[0]) »" }
    Chk 'D2' ($b.Count -eq 0) "avis pendant une reecriture du controle : la piste effacee et pas encore reecrite est nommee, celle deja reecrite ne l est pas, jamais « Les pistes deja effacees sont vierges. » ; relance venue trop tard : de meme ; ecarts : $(Get-Bad $b)"
} catch { Chk 'D2' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- E : sans blocage, rien ne change'
try {
    $b = @(); $tot = 0
    foreach ($x in @(@('k', 'n=8'), @('o', 'n=8'), @('o', 'n=1'), @('adf', 'n=8'), @('k', 'n=16'), @('k', 'sans'), @('k', 'rapide'))) {
        $o = @()
        foreach ($on in $true, $false) {
            if ($on) { ${function:Test-GwEraseHang} = $realHang; ${function:Test-GwHangEnd} = $realEnd } else { function Test-GwEraseHang($n) { return $false }; function Test-GwHangEnd($c) { return $false } }
            $script:Now = [datetime]'2026-01-02T10:00:00'; Start-BlWrite $x[0] $x[1] $null; Wait-BlEnd
            $o += (@($script:BlCmds) + @($script:FkLog | ForEach-Object { ConvertTo-TmText $_ }) + @($script:BlState) + @((Get-BlFinal), "$($script:BlMsg.Count) $($script:BlBusy -join '')", $script:Now.ToString('HH:mm:ss.fff'))) -join "`n"
        }
        $tot += $script:BlCmds.Count; if ($o[0] -cne $o[1]) { $l1 = $o[0] -split "`n"; $l2 = $o[1] -split "`n"; $j = 0; while ($l1[$j] -ceq $l2[$j]) { $j++ }; $b += "$($x -join ' ') : « $($l1[$j]) » au lieu de « $($l2[$j]) »" }
    }
    Chk 'E1' ($b.Count -eq 0 -and $tot -gt 60) "7 ecritures, $tot commandes : commandes, journal, etats, boutons et duree identiques avec et sans le surveillant ; ecarts : $(Get-Bad $b)"
} catch { Chk 'E1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
${function:Test-GwEraseHang} = $realHang; ${function:Test-GwHangEnd} = $realEnd

'--- F : anglais, instructions'
try {
    $b = @(); $o = New-Object System.Collections.Generic.List[string]
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 }; ($iF + 1) = @{ K = 1 }; ($iF + 2) = @{ K = 1 } }; $script:FkLog.Clear(); $script:Lang = 'en'; [void](Wait-Bl { $script:BlMsg.Count } 2000); $o.AddRange($script:FkLog); $o.AddRange($script:BlMsg)
    Start-BlErase $eOne @{ 0 = @{ K = 1; Kill = 'never' } }; [void](Wait-Bl { $script:GwHang.Stuck } 400); $o.AddRange($script:FkLog); $o.Add($stOp.Text)
    Start-BlErase $eOne @{ 0 = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); Step-Bl 7200000; $o.AddRange($script:BlMsg)
    Start-BlErase $eOne @{ 0 = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); Step-Bl -3600000; $o.AddRange($script:BlMsg)
    Start-BlErase $eOne @{ 0 = @{ K = 1 } }; $script:Cal = @{ Mode = 'full' }; [void](Wait-Bl { $script:GwPortRetry }); $script:Chain.Enqueue({ }); for ($i = 0; $i -lt 20; $i++) { Step-Bl }; $o.AddRange($script:FkLog)
    $script:GwHangMsg = 'x'; $o.Add((Get-CalibStopCause @{ Mode = 'full' } $true).Text); $script:GwHangMsg = ''
    foreach ($l in $o) { if ($l -match '[éèêàùçÉ«»]|\{\d\}|\b(gw ne|piste|pendant|disquette|effacement)\b') { $b += $l } }
    foreach ($k in 'restarting the erase (attempt 2 of 2)', 'the operation is stopped', 'while erasing track 0.0', 'MEASURE THE DISK', 'computer asleep?', 'computer clock changed', 'already erased are blank', 'abandoned in the meantime', 'could not stop it', 'gw frozen:', 'gw had stopped responding during an erase', 'Erase interrupted|') { if (-not @($o | Where-Object { "$_".Contains($k) }).Count) { $b += "absent : $k" } }
    $script:Lang = 'fr'
    foreach ($t in $tR, $tS, $tN, $tH, $tL, $tO, $tB) { if ($t -match 'd.branche|rebranche|seek|t.te') { $b += "texte : $t" } }
    Chk 'F1' ($b.Count -eq 0) "$($o.Count) lignes et avis en anglais ; conseil de debrancher seulement quand gw ne s arrete pas ; ecarts : $(Get-Bad $b)"
} catch { $script:Lang = 'fr'; Chk 'F1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
$t6 = [string]$a600.Extent.Text; $t5 = (Get-BlHandler $a540 '$btnStop.Add_Click({').Extent.Text; $tCl = (Get-BlHandler $a600 '$form.Add_FormClosing({').Extent.Text
$offN = [regex]::Matches($tCl, '\$script:GwPortRetry = \$null; \$script:GwHang = \$null; \$script:GwHangN = 0; \$script:GwHangOff = \[bool\]\$script:GwProc').Count
$f2 = @(($t6.IndexOf('if (Test-GwPortRetry $code) { return }') -gt 0 -and $t6.IndexOf('if (Test-GwHangEnd $code) { return }') -gt $t6.IndexOf('if (Test-GwPortRetry $code) { return }') -and $t6.IndexOf('if (Test-GwHangEnd $code) { return }') -lt $t6.IndexOf('$soft = [bool]$script:GwSoft')),
        ($t6.IndexOf('[void](Test-GwEraseHang (Get-Date))') -gt $t6.IndexOf('Read-GwOutput $false')), ($t5.IndexOf('$script:GwHangOff = [bool]$script:GwProc') -gt 0 -and $t5.IndexOf('$script:GwHangOff') -lt $t5.IndexOf('.Kill($true)')), ($offN -eq 2), ($tCl.IndexOf('$script:GwHangOff') -lt $tCl.IndexOf('.Kill(')))
Chk 'F2' (@($f2 | Where-Object { -not $_ }).Count -eq 0) "fin de gw apres la reprise de port et avant la regle commune, silence apres la lecture, drapeau pose avant chaque Kill : $($f2 -join ', ')"
if ($script:PatternPlan) { Remove-PatternFiles }

"=== bilan logic-gw-blocage : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
