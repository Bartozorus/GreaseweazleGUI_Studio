param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc4 : surveillant des effacements : gw erase qui ne repond plus, arrete puis relance (Test-GwEraseHang, Test-GwHangEnd,
# Invoke-GwPortRetry, 110 ; minuteur et fermeture, 600 ; bouton « Arreter », 540).
#  A1  seuil : 14,9 s puis 15 s de silence ; une ligne recue remet le compte a zero ; repli Kill() sans argument
#  A2  jamais arretees : read, write, clean, update, convert, commande libre, --revs, aucune ligne recue, autre derniere ligne
#  A3  horloge : saut en avant, recul, PC en veille : pas d arret a tort ; « gw update », « gw clean » (12.16) : pas d avis a 90 s
#  B1  relance : memes arguments, file intacte (0.0 d une passe entiere, 71.1 d une passe de pistes choisies, « h1.off »)
#  B2  relance reussie : commandes, compteurs et etats egaux a ceux d une ecriture sans blocage
#  B3  trois blocages de suite : deux relances puis arret, file videe, un avis, aucune ecriture ; compte remis a zero ensuite
#  B4  --fake-index : arret sans relance ; B5 blocages de deux commandes differentes : chacune ses relances
#  C1  « Arreter » et fermeture a tout moment : jamais de relance, reprise de port comprise ; operation suivante surveillee
#  C2  gw impossible a arreter : consigne une fois, pas de relance ; C3 veille pendant l attente, operation abandonnee entre-temps
#      recul de l horloge pendant l attente ; restauration avec controle : cause exacte
#  C4  port perdu a la relance ; C5 gw.exe absent ou lancement en echec a la relance : barre de boutons rendue
#  C6  derniere commande de la file : ni fin annoncee, ni ecran de fin, ni boutons rendus pendant l attente ; garde de la restauration
#  C7  (etape 12u) heure de l ordinateur avancee pendant l attente, sans veille : annulee comme avant, avec la vraie raison ; veille :
#      raison d avant ; de meme sur la disquette d origine d une restauration (D3)
#  D1  cause dite par la restauration, le controle, la calibration et les Outils : un avis, un « <<< » par « >>> gw »
#  D2  avis pendant une reecriture du controle : seules les pistes effacees et pas encore reecrites y sont dites vierges
#  E1  sans blocage : commandes, journal ligne a ligne et etats identiques avec et sans le surveillant
#  G1  (etape 12p) port perdu un instant a la derniere commande (effacement, ecriture) : operation en cours pendant l attente, fin
#      de la commande relancee ; perdu deux fois : interrompue ; gw.exe disparu pendant l attente : boutons rendus
#  G2  effacement en echec avant l ecriture (code non nul, « Command Failed » avec le code 0, port perdu deux fois, « Arreter »
#      pendant l attente) : etat de la disquette au journal, une fois ; echec sur la premiere piste : elle est nommee (etape 12r)
#  G6  (etape 12q) de meme avant une ecriture « Rapide », avec et sans controle : son seul effacement en echec, bloque, port perdu,
#      ou « Arreter » pendant lui et pendant l attente ; suivi perime d une ecriture arretee : rien pour une autre operation
#  D3  (etape 12q) effacement bloque sur la disquette d origine d une restauration : l avis dit les pistes a retablir et de ne pas
#      relancer la restauration ; sur une copie : avis d avant
#  D5  (etape 12u) restauration arretee sur la disquette d origine pendant une ecriture : la piste en cours est citee, meme seule, meme
#      sans effacement separe ; bilan de gw recu : rien ; suivi des pistes ecrites inchange
#  G3  mesure : port perdu deux fois a la relecture des pistes en erreur : l analyse a lieu, cause gardee, relectures suivantes sautees
#  G4  mesure sur l image : phase « effacement » pendant l attente d une relance ; « ecriture » pendant celle d une ecriture
#  G5  gw en echec a la premiere relecture du controle : ecriture finie, controle interrompu ; bilan de verification de gw garde
#  F1  anglais : aucun texte francais, tous les {n} remplaces ; F2 instructions du minuteur, de la fermeture et d « Arreter »
#  H1  (etape 12r) une seule piste annoncee : « peut-etre effacee », nommee ; aucune : rien d efface ; plusieurs blocages, autres
#      commandes avant, image d une seule piste : « vierges »
#  H2  commande incomplete avec le code 0 (effacement, ecriture, lecture) : barre d etat en echec, comme le journal ; code non nul,
#      reussite, detection, commande douce : comme avant
#  H3  effacement sans aucune piste annoncee (aucune ligne, ou l annonce seule) : dit une fois a 30 s, gw jamais arrete, barre d etat
#      retablie a la premiere ligne ; autres commandes : rien
#  H4  « Arreter » pendant l effacement d une ecriture de la Bibliotheque : avis de fin et issue gardee pour l ecran de fin
#  W1 a W23  (12.16) disquette protegee en ecriture : refusee des la premiere commande d effacement ou d ecriture de l operation :
#      « rien n a ete efface ni ecrit » (ecriture, effacement seul, calibration, restauration, Bibliotheque) ; au moindre doute (passe
#      deja faite, reecriture du controle, nouvel essai, --revs, relance d un blocage) : anciens textes (cas « temoin »)
#  W24 (12.16) avis de fin de la Bibliotheque : ecriture en echec dite (code, commande incomplete, port) ; aucun gw write demarre (gw
#      non lance, effacement en echec) : « rien n a ete ecrit ». W25 : de meme quand gw ecrit un fichier prepare pour l image
#      (copie d un flux SCP) ; W26 : commandes que la vraie Set-LibImageWritten reconnait
#  H5  fermeture, enregistrement en echec : « Non » : gw continue ; « Oui » : arrete ; restauration deja arretee : dit
#  S1 a S3, S12  (12.16) plus long silence d une commande dit au journal a sa fin, au-dela de 20 s ; rien pour une veille, pour une
#      commande arretee par le surveillant, pour une ecriture saine
#  S4, S11  regle Get-GwHangRule seule : chaque ligne de sa table ; effacement : memes conditions qu avant
#  S5 a S9, S13 a S15, S17  avis de 90 s de silence observe, d apres ce que gw fait : ecriture, image en preparation, bilan recu,
#      lecture finie, prechauffage, une seule piste ; anglais. S16 : lecture muette entre deux pistes : avis, pas encore d arret ;
#      S18 : couleur de ces textes au journal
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
            '^seule$' { $chkWPostCheck.Checked = $false }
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
# 12.16 : Invoke-BlTickFull : en plus, fins de calibration et passes suivantes d une mesure continue ou de l assistant d alignement,
# dans l ordre du minuteur ($script:BlFull, lu par Step-Bl)
$keepF = @('if ($script:CalRedo -and', 'if ($script:Cal -and $script:Cal.RetestEnd', 'if ($script:AlignLoop -and $script:AlignNextAt', 'if ($script:AlAssist -and')
foreach ($k in $keepF) { $n = @($tkTxt | Where-Object { $_.StartsWith($k) }).Count; if ($n -ne 1) { throw "instruction du minuteur : $k ($n)" } }
$tkFull = @($tkTxt | Where-Object { $t = $_; @(($keep + $keepF) | Where-Object { $t.StartsWith($_) }).Count })
$sg = @((Get-Ast (Get-FkMod $Wt '110')).FindAll({ param($x) $x -is $tFnA -and $x.Name -ceq 'Start-Gw' }, $false))[0].Extent.Text
$i1 = $sg.IndexOf('    $psi = New-Object System.Diagnostics.ProcessStartInfo'); $i2 = $sg.IndexOf('    $p.StartInfo = $psi')
if ($i1 -lt 0 -or $i2 -lt $i1) { throw 'Start-Gw : creation du processus introuvable' }
$sg = $sg.Substring(0, $i1) + '    $p = New-BlProc $script:GwLastArgs' + $sg.Substring($i2 + '    $p.StartInfo = $psi'.Length)
$rs = @((Get-Ast (Get-FkMod $Wt '300')).FindAll({ param($x) $x -is $tAsgA -and $x.Left.Extent.Text -ceq '$busy' -and $x.Right.Extent.Text.Contains('$r.InCall') }, $true)); if ($rs.Count -ne 1) { throw 'garde de la restauration introuvable' }
$gen = Join-Path $here 'gen-gw.ps1'
[System.IO.File]::WriteAllText($gen, ((@($sg, ("function Invoke-BlTick {`r`n" + ($tkKeep -join "`r`n") + "`r`n}"), ('function Invoke-BlStop ' + (Get-BlHandler $a540 '$btnStop.Add_Click({').Extent.Text),
    ('function Invoke-BlClose ' + (Get-BlHandler $a600 '$form.Add_FormClosing({').Extent.Text), ("function Get-BlRestoreBusy(`$r) {`r`n" + $rs[0].Extent.Text + "`r`nreturn `$busy`r`n}"),
    ("function Invoke-BlTickFull {`r`n" + ($tkFull -join "`r`n") + "`r`n}")) -join "`r`n`r`n") + "`r`n"), $utf8b)
. $gen
$realHang = ${function:Test-GwEraseHang}; $realEnd = ${function:Test-GwHangEnd}
function Get-Date([string]$Format = '') { if ($Format) { return $script:Now.ToString($Format) }; return $script:Now }
$realTick = ${function:Get-GwTick}
function Get-GwTick { return [double]$script:Tick }      # etape 12u : compteur du systeme simule (Step-Bl)
function Append-Log($t, $raw) { [void]$script:FkLog.Add([string]$t) }
function Set-Busy([bool]$b) { $btnStop.Enabled = $b; $script:BlBusy.Add([string]$b) }
function Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') { $script:BlMsg.Add("$title|$buttons|$icon|$text"); if ($buttons -eq 'YesNo') { return 'Yes' }; return 'OK' }
function Stop-Restore([string]$why) { $script:BlWhy.Add("restauration : $why"); $script:Restore = $null }
function Stop-PrecompCalib([switch]$GwError) { $script:BlWhy.Add("calibration : $((Get-CalibStopCause $script:Cal ([bool]$GwError)).Text)"); $script:Cal = $null }

# --- gw simule ------------------------------------------------------------------------------------------------------------
$script:Now = [datetime]'2026-01-02T10:00:00'; $script:Tick = 5000.0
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
    # late = parti au troisieme passage, old = Kill($true) refuse, zero = fini de lui-meme, code 0), Ann : ligne d annonce seule, puis silence, Port : port
    # introuvable, Code et Last : fin en erreur, Fail, Raw : lignes donnees par l essai
    $n = $script:BlCmds.Count; $script:BlCmds.Add(@($a) -join ' '); $script:BlState.Add((Get-BlState))
    $b = $script:BlPlan[$n]; if (-not $b) { $b = @{} }
    $v = [string]$a[0]; $l = New-Object System.Collections.Generic.List[string]
    if ($b.Port) { $l.Add("could not open port 'COM9': FileNotFoundError(2, 'introuvable')") }
    elseif ($v -ceq 'erase') { $l.Add("Erasing $("$(@($a | Where-Object { $_ -like '--tracks=*' })[0])" -replace '^--tracks=', ''), revs=1"); foreach ($t in (Get-BlTracks $a)) { $l.Add("T${t}: Erasing Track") } }
    elseif ($v -ceq 'write') { $l.Add('Writing c=0-79:h=0-1'); foreach ($t in (Get-BlTracks $a)) { $l.Add("T${t}: Writing Track (Flux: 199.9ms period, 199.9 ms total, Terminate at index)") }; $l.Add('No tracks verified') }
    if ($b.Raw) { $l.Clear(); $l.AddRange([string[]]$b.Raw) }
    if ($b.Cut) { while ($l.Count -gt [int]$b.Cut + 1) { $l.RemoveAt($l.Count - 1) } }      # arret apres Cut pistes annoncees
    if ($b.Last) { $l.Add([string]$b.Last) }
    $code = 0; if ($b.Port) { $code = 1 } elseif ($b.Code) { $code = [int]$b.Code }
    $p = New-Object PSObject -Property @{ Args = $a; Lines = $l; Pos = 0; Stop = $(if ($b.Ann) { 1 } elseif ($b.K) { [int]$b.K + 1 } else { -1 }); Mode = $(if ($b.Kill) { [string]$b.Kill } else { 'now' }); Kills = 0; Left = -1; Gone = $false; ExitCode = $code; Fail = [bool]$b.Fail
                                          StandardOutput = (New-Object System.IO.StringReader('')); StandardError = (New-Object System.IO.StringReader('')) }
    $p | Add-Member ScriptProperty HasExited { [bool]$this.Gone }
    $p | Add-Member ScriptMethod Start { if ($this.Fail) { throw 'lancement refuse' }; return $true }
    $p | Add-Member ScriptMethod WaitForExit { param($ms) return [bool]$this.Gone }
    $p | Add-Member ScriptMethod Kill {
        if ($this.Mode -ceq 'old' -and $args.Count) { throw 'Kill(bool) absent' }
        $this.Kills++; if ($this.Gone) { return }
        if ($this.Mode -ceq 'late') { if ($this.Left -lt 0) { $this.Left = 3 } } elseif ($this.Mode -cne 'never') { $this.Gone = $true; $this.ExitCode = $(if ($this.Mode -ceq 'zero') { 0 } else { -1 }) }
    }
    [void]$script:BlProcs.Add($p)
    return $p
}
function Step-Bl([double]$ms = 200, [switch]$Clock) {
    # Un passage du minuteur, $ms apres le precedent ; gw rend 60 lignes au plus par passage. Compteur du systeme (Tick) : avance
    # avec l heure (temps passe, veille comprise) ; -Clock, ou recul : l heure du poste seule est changee
    $script:Tick += $(if ($Clock -or $ms -lt 0) { 0.2 } else { $ms / 1000 })
    $script:Now = $script:Now.AddMilliseconds($ms); $p = $script:GwProc
    if ($p -and -not $p.Gone) {
        if ($p.Left -ge 0) { $p.Left--; if ($p.Left -lt 0) { $p.Gone = $true; $p.ExitCode = -1 } }
        else {
            for ($i = 0; $i -lt 60 -and $p.Pos -lt $p.Lines.Count -and $p.Pos -ne $p.Stop; $i++) { $script:OutQueue.Enqueue($p.Lines[$p.Pos]); $p.Pos++ }
            if ($p.Pos -ge $p.Lines.Count -and $p.Stop -lt 0) { $p.Gone = $true }
        }
    }
    if ($script:BlFull) { Invoke-BlTickFull } else { Invoke-BlTick }
}
function Wait-BlQuiet([int]$n = 200) {
    # $n passages : vrai si aucune commande gw n est lancee entre-temps
    $c = $script:BlCmds.Count; for ($i = 0; $i -lt $n; $i++) { Step-Bl }; return ($script:BlCmds.Count -eq $c)
}
function Reset-Bl($plan) {
    $script:BlPlan = $(if ($plan) { $plan } else { @{} }); $script:BlEnd = ''; $script:GwExe = $gwHere
    foreach ($n in 'BlCmds', 'BlState', 'BlBusy', 'BlMsg', 'BlWhy') { Set-Variable -Scope Script -Name $n -Value (New-Object System.Collections.Generic.List[string]) }
    $script:BlProcs = New-Object System.Collections.ArrayList
    $script:FkLog.Clear(); $script:Chain.Clear(); $script:WriteQueue.Clear(); $btnStop.Enabled = $false; $stOp.Text = ''
    foreach ($n in 'GwProc', 'GwDriveKey', 'GwPortRetry', 'GwHang', 'Restore', 'Rep', 'Cal', 'EraseLog', 'ErasePass', 'WriteProg', 'WriteProgLast', 'ProgPlan', 'SeqEnd', 'Detect', 'OpOverride', 'WriteWarm', 'TargetWritePending', 'GwCapture', 'QualView', 'WriteArgs', 'PatternPlan', 'AlignReread', 'AlAssist', 'AlignNextAt') { Set-Variable -Scope Script -Name $n -Value $null }
    $script:BlFull = $false; $script:AfterCalib = ''; $script:GwHangWhy = ''; $script:GwQuietMax = 0.0; $script:GwQuietMaxLine = ''; $script:ProgTotal = 0; $script:ProgSeen = New-Object 'System.Collections.Generic.HashSet[string]'
    $script:WriteOpen = ''; $script:QualView = @{ State = '' }; $script:GwHangN = 0; $script:GwHangOff = $false; $script:GwHangMsg = ''; $script:SeqCmds = 0; $script:GwIsErase = $false; $script:GwIsWrite = $false; $script:GwLastIncomplete = $false; $script:DriveActivity = @{}; $script:CalRedo = $null; $script:AlignLoop = $false; $script:LevelFieldsPending = $false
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
$tP = 'La piste {0} a peut-être été effacée.'      # etape 12r : une seule piste annoncee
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
    foreach ($x in @(@(@('update'), $false), @(@('update --bootloader'), $false), @(@('update', '--tag=v1'), $false), @(@('read', '--drive=0', '"update.scp"'), $true), @(@('clean', '--drive=0'), $false))) {
        Set-BlDirect ([string[]]$x[0]) ''; $script:GwQuietRef = $script:GwLastOut; $script:GwQuietMs = 95000.0; $q = Test-GwSilence $script:Now.AddSeconds(95)      # 12.16 : silence observe
        if ($q -ne $x[1] -or $script:FkLog.Count -ne [int]$x[1]) { $b += "silence de 95 s, $($x[0] -join ' ') : $q" }
    }
    Chk 'A3' ($b.Count -eq 0) "saut de 2 h, de 8 h : 1 s comptee ; recul de 1 h : rien ; « gw update » et « gw clean » sans avis a 90 s, read avec ; ecarts : $(Get-Bad $b)"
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
    if ($script:BlCmds.Count -ne 1 -or $script:BlMsg.Count -ne 1 -or -not $script:BlMsg[0].Contains("`n`n$($tP -f '0.0')`n`n") -or $script:GwLastCode -ne -1 -or $script:BlProcs[0].Kills -ne 1 -or (Get-LogCount $tS) -ne 1) { $b += "$($script:BlCmds.Count) commande(s), $($script:BlMsg.Count) avis" }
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
    # Etape 12u : heure de l ordinateur avancee seule (Clock) de 90 s et d une heure ; avance de 50 s : relance, comme avant ; de meme
    # apres une veille (V, en s : le minuteur ne passe pas entre la veille et l avance) : de 50 s, trop courte pour annuler a elle
    # seule : heure changee ; de 90 s : veille. Toujours les memes annulations, seule la raison change
    $b = @()
    foreach ($c in @(@{ N = 'avance de 90 s'; J = @(, @(90, $true)); T = $tB }, @{ N = 'avance d une heure'; J = @(, @(3600, $true)); T = $tB }, @{ N = 'avance de 50 s'; J = @(, @(50, $true)); T = '' },
                     @{ N = 'veille de 50 s puis avance de 90 s'; V = 50; J = @(, @(90, $true)); T = $tB }, @{ N = 'veille de 2 s, passage du minuteur, avance de 90 s'; J = @(@(2, $false), @(90, $true)); T = $tB },
                     @{ N = 'veille de 90 s'; J = @(, @(90, $false)); T = $tL }, @{ N = 'veille de 90 s puis avance d une heure'; V = 90; J = @(, @(3600, $true)); T = $tL })) {
        Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); if ($c.V) { $script:Now = $script:Now.AddSeconds($c.V); $script:Tick += $c.V }; foreach ($j in $c.J) { Step-Bl (1000 * $j[0]) -Clock:([bool]$j[1]) }; $n = $script:BlMsg.Count; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        $w = [int][bool]$c.T
        if (($script:BlCmds.Count -eq $iF + 1) -ne [bool]$c.T -or $n -ne $w -or $script:BlMsg.Count -ne $w) { $b += "$($c.N) : $($script:BlCmds.Count) commandes, $($script:BlMsg.Count) avis" }
        if ($c.T -and (-not ([string]$script:BlMsg[0]).Contains($c.T + "`n`n" + 'Écriture arrêtée pendant l''effacement (passe 5 sur 8)') -or $btnStop.Enabled -or $script:WriteQueue.Count -or $script:Chain.Count -or $script:GwHangN)) { $b += "$($c.N) : « $($script:BlMsg[0]) »" }
    }
    # Decision seule : heure ecoulee, compteur ecoule -> raison ; bornes ; releve sans compteur (Tick absent) : raison d avant
    foreach ($c in @(@(61, 60, $tB), @(61, 60.5, $tL), @(70, 50, $tB), @(7200, 7200, $tL), @(-3600, 7200, $tB), @(-6, 0.2, $tB), @(3600, $null, $tL))) {
        Reset-Bl $null; $script:GwLastArgs = $eOne; $script:GwStart = $script:Now; $rt = @{ Args = $eOne; Soft = $false; Code = -1; Fresh = $true; At = $script:Now }
        Add-GwHangGuard $rt $null; $rt.From = $script:Now.AddSeconds(-$c[0]); $rt.Tick = $(if ($null -ne $c[1]) { $script:Tick - $c[1] }); $script:GwPortRetry = $rt; Invoke-GwPortRetry
        if ($script:BlCmds.Count -or -not ([string]$script:GwHangMsg).StartsWith($c[2])) { $b += "heure $($c[0]) s, compteur $($c[1]) s : $($script:BlCmds.Count) commande(s), « $($script:GwHangMsg) »" }
    }
    $script:GwHangMsg = ''; $script:GwPortRetry = $null
    # Port perdu par la relance, heure avancee pendant la seconde attente
    Start-BlErase $eOne @{ 0 = @{ K = 1 }; 1 = @{ Port = $true } }; [void](Wait-Bl { $script:BlCmds.Count -eq 2 }); [void](Wait-Bl { $script:GwPortRetry }); Step-Bl 3600000 -Clock; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
    if ($script:BlCmds.Count -ne 2 -or $script:BlMsg.Count -ne 1 -or -not ([string]$script:BlMsg[0]).Contains($tB)) { $b += "port perdu, puis avance : $($script:BlCmds.Count) commandes, « $($script:BlMsg[0]) »" }
    # Operation abandonnee ET heure avancee : abandon dit, comme avant
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); $script:Chain.Clear(); $script:WriteQueue.Clear(); $script:Rep = $null; Step-Bl 3600000 -Clock; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
    if ($script:BlCmds.Count -ne $iF + 1 -or (Get-LogCount $tO) -ne 1 -or $script:BlMsg.Count) { $b += 'operation abandonnee, heure avancee' }
    $script:Lang = 'en'; Start-BlErase $eOne @{ 0 = @{ K = 1 } }; [void](Wait-Bl { $script:GwPortRetry }); Step-Bl 3600000 -Clock; $e = [string]$script:BlMsg[0]; $script:Lang = 'fr'
    if (-not $e.Contains('computer clock changed') -or $e.Contains('asleep')) { $b += "anglais : « $e »" }
    # Vrai compteur : secondes, jamais en arriere, sans rapport avec l heure simulee
    $q = @(); if ($realTick) { $q = @((& $realTick), (& $realTick)) }; if ($q.Count -ne 2 -or $q[0] -isnot [double] -or $q[0] -le 0 -or $q[1] -lt $q[0] -or $q[1] - $q[0] -gt 30) { $b += "compteur : $($q -join ' , ')" }
    Chk 'C7' ($b.Count -eq 0) "heure de l ordinateur avancee pendant l attente : annulee comme avant, raison exacte ; veille : raison d avant ; ecarts : $(Get-Bad $b)"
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
        if ($m -ceq 'controle' -and (-not $script:LastCheck.GwError -or $script:LastCheck.GwVerFail)) { $b += "$m : bilan sans erreur de gw, ou refus de verification" }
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
    # Restauration (Rep.Rst, Set-RestoreRepRules) : jamais « reecrivez l image » ; relancer la restauration, sauf sur l original
    foreach ($oo in $false, $true) {
        Start-BlCheck @('1.0', '2.1') @{ $i2 = @{ K = 1 }; ($i2 + 1) = @{ K = 1 }; ($i2 + 2) = @{ K = 1 } }; $script:Rep.Rst = @{ OnOriginal = $oo }
        [void](Wait-Bl { $script:BlMsg.Count } 2000); $t = [string]$script:BlMsg[0]; $x = "après l'arrêt de gw : 2.1. Elles sont vierges sur la disquette." + $(if (-not $oo) { ' Relancez la restauration.' }) + "`n`n"
        if (-not $t.Contains($x) -or $t.Contains("réécrivez l'image") -or @($script:FkLog | Where-Object { "$_".Contains("réécrivez l'image") }).Count) { $b += "restauration, sur l original $oo : « $t »" }
    }
    # Effacement des Outils apres un controle fini : l ancien suivi de ses pistes ne sert pas
    Start-BlErase $eOne @{ 0 = @{ K = 1 }; 1 = @{ K = 1 }; 2 = @{ K = 1 } }; $script:EraseLog = @{ Owner = 'check'; Round = 1; Erased = @{ '5.0' = $true }; Written = @{} }; [void](Wait-Bl { $script:BlMsg.Count } 2000)
    if (-not ([string]$script:BlMsg[0]).Contains("`n`n$($tP -f '0.0')`n`n")) { $b += "Outils apres un controle : « $($script:BlMsg[0]) »" }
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

try {
    # Etape 12q : disquette d origine (« Ecraser quand meme ») : ecriture (premiere tete reecrite, seconde bloquee), relance trop
    # tardive, horloge reculee, reecriture du controle ; cylindres preserves ; copie : avis d avant
    foreach ($x in @('110', 'Get-GwHangOrigText'), @('300', 'Get-RestoreLostText')) { if ([System.IO.File]::ReadAllText((Get-FkMod $Wt $x[0])).Contains("function $($x[1]) ")) { . (Export-TmFunctions (Get-FkMod $Wt $x[0]) @($x[1]) "origine-$($x[0])") } }
    $b = @(); $tNr = ' Ne relancez pas la restauration sur cette disquette : elle relirait des pistes vierges.'
    $tOr = "Vérifiez le câble USB et l'alimentation du lecteur avant de rétablir ces pistes. Si le blocage revient, insérez une disquette déjà enregistrée, cliquez sur « MESURER LA DISQUETTE », puis remettez la disquette d'origine et recommencez."
    $tL2 = 'Relance de l''effacement annulée : trop de temps a passé depuis l''arrêt de gw (ordinateur en veille ?).'; $tB2 = 'Relance de l''effacement annulée : l''heure de l''ordinateur a changé pendant l''attente.'
    $hOne = [string[]]@('erase', '--drive=A', '--hfreq', '--tracks=c=0-3:h=1')
    foreach ($c in @(@{ N = 'trois blocages'; S = $tN -f '0.1' }, @{ N = 'veille'; S = $tL2; Ms = 7200000 }, @{ N = 'horloge'; S = $tB2; Ms = -3600000 }, @{ N = 'horloge avancee'; S = $tB2; Ms = 3600000; Ck = $true }, @{ N = 'preserves'; S = $tN -f '0.1' }, @{ N = 'controle'; S = $tN -f '2.1' }, @{ N = 'copie'; S = $tN -f '0.1' })) {
        $rs = @{ Stage = 'write'; OnOriginal = ($c.N -cne 'copie'); Orig = 'C:\x\orig.scp' }; if ($c.N -ceq 'preserves') { $rs.Preserved = @(40, 41); $rs.KeepSpec = 'c=0-39,42-79:step=2' }
        if ($c.N -ceq 'controle') { Start-BlCheck @('1.0', '2.1') @{ $i2 = @{ K = 1 }; ($i2 + 1) = @{ K = 1 }; ($i2 + 2) = @{ K = 1 } }; $script:Restore = $rs; $k = '2.1' }
        else {
            Reset-Bl @{ 0 = @{ K = 1 }; 1 = @{ K = 1 }; 2 = @{ K = 1 } }; $null = New-ProgPlan @(, $hOne); $script:Restore = $rs; $k = '0.1'; $script:WriteQueue.Enqueue([string[]]@('write'))
            $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true; '1.0' = $true }; Written = @{ '0.0' = $true; '1.0' = $true } }; Start-Gw $hOne
        }
        if ($c.Ms) { [void](Wait-Bl { $script:GwPortRetry }); Step-Bl $c.Ms -Clock:([bool]$c.Ck) }
        [void](Wait-Bl { $script:BlMsg.Count } 2000); for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        $lost = $(if ($c.N -ceq 'preserves') { "Pistes de la disquette d'origine effacées et non réécrites : $k. Leur contenu est dans l'image lue orig.scp. N'écrivez pas cette image en entier : les cylindres 40-41, laissés intacts pour garder la protection, seraient perdus. Pour rétablir les pistes effacées, choisissez cette image dans l'onglet Écriture, tapez « c=0-39,42-79:step=2 » dans le champ Pistes de ses options avancées, puis cliquez sur « ÉCRIRE LA DISQUETTE »." }
                  else { "Pistes de la disquette d'origine effacées et non réécrites : $k. Leur contenu est dans l'image lue orig.scp : écrivez cette image sur la disquette pour les rétablir." })
        $w = $(if ($c.N -ceq 'copie') { "$($c.S)`n`n$($tP -f '0.1')`n`n$tH" } else { "$($c.S)`n`n$lost$tNr`n`n$tOr" })
        if ($script:BlMsg.Count -ne 1 -or $script:BlMsg[0] -cne "Effacement interrompu|OK|Warning|$w" -or $btnStop.Enabled -or $script:Restore) { $b += "$($c.N) : $($script:BlMsg.Count) avis, « $($script:BlMsg[0]) »" }
        if ($c.N -cne 'copie' -and @($script:FkLog | Where-Object { "$_".Contains("relancez l'opération") }).Count) { $b += "$($c.N) : journal" }
    }
    # Etape 12u : heure avancee, sur l original, en anglais
    $script:Lang = 'en'; Reset-Bl @{ 0 = @{ K = 1 } }; $null = New-ProgPlan @(, $hOne); $script:Restore = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }; $script:WriteQueue.Enqueue([string[]]@('write'))
    $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true }; Written = @{ '0.0' = $true } }; Start-Gw $hOne; [void](Wait-Bl { $script:GwPortRetry }); Step-Bl 3600000 -Clock; $e = [string]$script:BlMsg[0]; $script:Lang = 'fr'
    if (-not $e.Contains("Erase restart cancelled: the computer clock changed during the wait.`n`nTracks of the original disk erased and not rewritten: 0.1.") -or $e.Contains('asleep')) { $b += "horloge avancee, anglais : « $e »" }
    foreach ($t in $tNr, $tOr, $tL2, $tB2) { $script:Lang = 'en'; $e = T $t; $script:Lang = 'fr'; if ($e -ceq $t -or $e -match '[éèàê«»]') { $b += "anglais : $t" } }
    Chk 'D3' ($b.Count -eq 0) "effacement bloque sur la disquette d origine : pistes a retablir, champ Pistes des cylindres preserves, jamais « relancez l operation » ; copie : avis d avant ; ecarts : $(Get-Bad $b)"
} catch { $script:Lang = 'fr'; Chk 'D3' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

try {
    # Etape 12q : effacement en echec avec le code 0, port perdu deux fois, gw silencieux pendant l ecriture : sur la disquette
    # d origine deja en partie effacee, le journal ne dit jamais de relancer ; sur une copie : textes d avant
    $b = @(); $cf = 'Command Failed: Erase: WriteProtected'; $wOr = [string[]]@('write', '--drive=A', '--no-verify', '--tracks=c=0-3:h=1', '"x.adf"')
    foreach ($c in @(@{ N = 'echec code 0'; A = $hOne; P = @{ 0 = @{ Cut = 2; Last = $cf } }; L = 'ERREUR : l''effacement a échoué' }, @{ N = 'port perdu'; A = $hOne; P = @{ 0 = @{ Port = $true }; 1 = @{ Port = $true } }; L = 'ERREUR : Greaseweazle déconnecté' },
                     @{ N = 'incomplete'; A = $wOr; P = @{ 0 = @{ Cut = 2 } }; L = 'ERREUR : opération incomplète' }, @{ N = 'silence'; A = $wOr; P = @{ 0 = @{ K = 2 } }; L = 'gw n''a rien affiché depuis' })) {
        foreach ($oo in $true, $false) {
            Reset-Bl $c.P; $null = New-ProgPlan @(, $c.A); $script:Restore = @{ Stage = 'write'; OnOriginal = $oo; Orig = 'C:\x\orig.scp' }
            $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true; '3.1' = $true }; Written = @{ '0.0' = $true } }; Start-Gw $c.A
            for ($i = 0; $i -lt 700; $i++) { Step-Bl }      # 140 s : au-dela des 90 s de silence signalees
            $l = @($script:FkLog | Where-Object { "$_".Contains($c.L) }); $rl = @($l | Where-Object { "$_" -match 'relancer|relancez' }).Count
            if ($l.Count -lt 1 -or $rl -ne $(if ($oo) { 0 } else { $l.Count })) { $b += "$($c.N), original $oo : $($l.Count) ligne(s), $rl avec « relancer » : $($l -join ' / ')" }
            $script:Restore = $null; $script:GwProc = $null; $script:GwPortRetry = $null; $script:EraseLog = $null
        }
    }
    Chk 'D4' ($b.Count -eq 0) "disquette d origine en partie effacee : effacement en echec, port perdu, ecriture incomplete, gw silencieux : jamais « relancer » ; copie : textes d avant ; ecarts : $(Get-Bad $b)"
} catch { $script:Restore = $null; Chk 'D4' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

$sr0 = ${function:Stop-Restore}; $wp0 = ${function:Set-WritePreset}
try {
    # Etape 12u : gw annonce une piste AVANT de l ecrire (tools/write.py) : arretee pendant elle, elle est peut-etre incomplete.
    # Texte releve avant l arret de la restauration, comme le fait Fail-Restore
    . (Export-TmFunctions (Get-FkMod $Wt '300') @('Start-RestoreWrite') 'origine-ecriture')
    function Stop-Restore([string]$why) { $script:BlLost = [string](Get-RestoreLostText); $script:BlWhy.Add("restauration : $why"); $script:Restore = $null }
    $b = @(); $tNo = ' Ne relancez pas la restauration sur cette disquette : elle relirait des pistes vierges ou incomplètes.'
    function Get-CutText([string]$k) { return "Pistes de la disquette d'origine effacées et non réécrites, ou en cours d'écriture à l'arrêt de gw : $k. Leur contenu est dans l'image lue orig.scp : écrivez cette image sur la disquette pour les rétablir.$tNo" }
    function Get-OldText([string]$k) { return "Pistes de la disquette d'origine effacées et non réécrites : $k. Leur contenu est dans l'image lue orig.scp : écrivez cette image sur la disquette pour les rétablir.$tNr" }
    $wP = [string[]]@('write', '--drive=A', '--pre-erase', '--tracks=c=0-3:h=0-1', '"x.adf"'); $z = 'Writing c=0-3:h=0-1'; $fx = '(Flux: 199.9ms period, 199.9 ms total, Terminate at index)'
    $el1 = { @{ Owner = 'write'; Round = 0; Erased = @{ '0.1' = $true; '1.1' = $true; '2.1' = $true; '3.1' = $true }; Written = @{} } }
    foreach ($c in @(
        @{ N = 'piste 2.1, 3.1 effacee'; A = $wOr; P = @{ K = 3 }; El = (& $el1); T = (Get-CutText '2.1, 3.1'); W = '0.1,1.1,2.1' }, @{ N = 'derniere piste'; A = $wOr; P = @{ K = 4 }; El = (& $el1); T = (Get-CutText '3.1'); W = '0.1,1.1,2.1,3.1' },
        @{ N = 'aucune piste annoncee'; A = $wOr; P = @{ K = -1 }; El = (& $el1); T = (Get-OldText '0.1, 1.1, 2.1, 3.1') },
        @{ N = 'sans effacement separe, effacement annonce'; A = $wP; P = @{ Raw = @($z, 'T0.0: Erasing Track', "T0.0: Writing Track $fx", 'T0.1: Erasing Track'); K = 3 }; T = (Get-CutText '0.1') },
        @{ N = 'sans effacement separe, ecriture annoncee'; A = $wP; P = @{ Raw = @($z, 'T0.0: Erasing Track', "T0.0: Writing Track $fx"); K = 2 }; T = (Get-CutText '0.0') },
        @{ N = 'lecteur decale'; A = $wP; P = @{ Raw = @($z, "T0.0 -> Drive 2.1: Writing Track $fx", "T1.0 -> Drive 3.1: Writing Track $fx"); K = 2 }; T = (Get-CutText '1.0') },
        @{ N = 'nouvel essai'; A = $wP; P = @{ Raw = @($z, "T1.0: Writing Track $fx", 'T1.0: Writing Track (Verify Failure: Retry #1)'); K = 2 }; T = (Get-CutText '1.0') },
        @{ N = 'refus de verification'; A = $wP; P = @{ Raw = @($z, "T2.1: Writing Track $fx", 'T2.1: Writing Track (Verify Failure: Retry #1)', '** FATAL ERROR:', 'Failed to verify Track 2.1'); Code = 1 }; T = (Get-CutText '2.1') },
        @{ N = 'bilan recu'; A = $wOr; P = @{ K = 5 }; El = (& $el1); T = '' }, @{ N = 'bilan recu, sans effacement separe'; A = $wP; P = @{ Raw = @($z, "T3.1: Writing Track $fx", 'All tracks verified'); K = 2 }; T = '' },
        @{ N = 'copie'; A = $wOr; P = @{ K = 3 }; El = (& $el1); T = ''; Copy = $true }, @{ N = 'copie, sans effacement separe'; A = $wP; P = @{ K = 3 }; T = ''; Copy = $true })) {
        Reset-Bl @{ 0 = $c.P }; $null = New-ProgPlan @(, $c.A); $script:BlLost = 'pas releve'; $script:Restore = @{ Stage = 'write'; OnOriginal = (-not $c.Copy); Orig = 'C:\x\orig.scp' }; $script:EraseLog = $c.El
        Start-Gw $c.A; for ($i = 0; $i -lt 5; $i++) { Step-Bl }; if (-not $c.P.Code) { Invoke-BlStop }
        if ($script:BlLost -cne $c.T) { $b += "$($c.N) : « $($script:BlLost) »" }
        if ($c.W -and ((@($c.El.Written.Keys | Sort-Object) -join ',') -cne $c.W -or (@($script:WriteTracks.Keys | Sort-Object) -join ',') -cne $c.W -or $c.El.Erased.Count -ne 4)) { $b += "$($c.N) : suivi des pistes ecrites" }
    }
    # Reecriture par le controle : arret pendant l ecriture d une seule piste, la premiere puis la seconde de la passe
    Start-BlCheck @('1.0', '2.1') @{}; Wait-BlEnd; $wi = @(for ($i = 0; $i -lt $script:BlCmds.Count; $i++) { if ($script:BlCmds[$i].StartsWith('write')) { $i } }); if ($wi.Count -ne 2) { $b += "commandes de la passe : $($script:BlCmds -join ' , ')" }
    foreach ($x in @(@($wi[0], '1.0'), @($wi[1], '2.1'))) {
        Start-BlCheck @('1.0', '2.1') @{ $x[0] = @{ K = 1 } }; $script:BlLost = ''; $script:Restore = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }
        [void](Wait-Bl { $script:BlCmds.Count -eq $x[0] + 1 }); Step-Bl; Invoke-BlStop
        if (-not ([string]$script:BlCmds[$x[0]]).StartsWith('write') -or $script:BlLost -cne (Get-CutText $x[1])) { $b += "reecriture du controle, $($x[1]) : « $($script:BlLost) »" }
    }
    # Premiere tete finie, arret pendant l effacement de la seconde : textes d avant
    $w0 = [string[]]@('write', '--drive=A', '--no-verify', '--tracks=c=0-3:h=0', '"x.adf"'); Reset-Bl @{ 1 = @{ K = 2 } }; $null = New-ProgPlan @($w0, $hOne); $script:BlLost = 'pas releve'
    $script:Restore = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true; '1.0' = $true; '2.0' = $true; '3.0' = $true }; Written = @{} }
    Start-Gw $w0; [void](Wait-Bl { -not $script:GwProc } 50); Start-Gw $hOne; for ($i = 0; $i -lt 5; $i++) { Step-Bl }; Invoke-BlStop
    if ($script:BlLost -cne (Get-OldText '0.1, 1.1')) { $b += "effacement de la seconde tete : « $($script:BlLost) »" }
    # Calibration : ses pistes ne comptent pas ; piste restee d une ecriture d avant : oubliee au debut de l ecriture de la restauration
    Reset-Bl $null; $script:GwIsWrite = $true; $script:OutQueue = New-Object System.Collections.Queue; $script:Cal = @{ Mode = 'full' }; $script:Restore = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }
    $script:OutQueue.Enqueue("T5.0: Writing Track $fx"); Read-GwOutput $false; if ([string](Get-RestoreLostText)) { $b += 'calibration' }; $script:Cal = $null
    $script:OutQueue.Enqueue("T6.0: Writing Track $fx"); Read-GwOutput $false; if ([string](Get-RestoreLostText) -cne (Get-CutText '6.0')) { $b += 'ecriture ordinaire' }
    foreach ($s in 'read', 'probe', 'failed') { $script:Restore.Stage = $s; if ([string](Get-RestoreLostText)) { $b += "etape $s" } }
    $script:Restore.Mode = 'sector'; $script:Restore.WriteRetries = 1; $script:Restore.RepairPasses = 1; function Set-WritePreset { throw 'arret de l essai' }
    $th = $false; try { Start-RestoreWrite } catch { $th = $_.Exception.Message -ceq 'arret de l essai' }
    if (-not $th -or $script:Restore.Stage -cne 'write' -or [string](Get-RestoreLostText)) { $b += "debut de l ecriture ($th) : « $(Get-RestoreLostText) »" }
    $script:GwIsWrite = $false
    # gw silencieux pendant l ecriture, sans effacement separe : jamais « relancez » sur l original ; sur une copie : texte d avant
    foreach ($oo in $true, $false) {
        Reset-Bl @{ 0 = @{ K = 2 } }; $null = New-ProgPlan @(, $wP); $script:Restore = @{ Stage = 'write'; OnOriginal = $oo; Orig = 'C:\x\orig.scp' }; Start-Gw $wP; for ($i = 0; $i -lt 700; $i++) { Step-Bl }
        $l = @($script:FkLog | Where-Object { "$_".StartsWith('gw n''a rien affiché') }); if ($l.Count -ne 1 -or ("$l".Contains('relancez') -eq $oo) -or $script:BlCmds.Count -ne 1 -or $script:BlProcs[0].Kills) { $b += "silence, original $oo : $($l -join ' / ')" }
        $script:Restore = $null; $script:GwProc = $null
    }
    Chk 'D5' ($b.Count -eq 0) "restauration arretee sur la disquette d origine : piste en cours d ecriture citee, seule ou non, avec ou sans effacement separe ; bilan recu, copie, calibration : rien ; ecarts : $(Get-Bad $b)"
} catch { Chk 'D5' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
${function:Stop-Restore} = $sr0; ${function:Set-WritePreset} = $wp0; $script:Restore = $null; $script:Cal = $null; $script:GwIsWrite = $false; $script:WriteOpen = ''

'--- G : fins dites telles qu elles sont (etape 12p)'
$wOne = [string[]]@('write', '--drive=A', '--no-verify', '--tracks=c=0-3:h=0-1', '"x.adf"'); $portL = 'ERREUR : Greaseweazle déconnecté'
$tE5 = 'Écriture arrêtée pendant l''effacement (passe 5 sur 8) : rien n''a été écrit ; les pistes déjà effacées sont vierges.'
$tEp = 'Écriture arrêtée pendant l''effacement : rien n''a été écrit ; la piste 0.0 a peut-être été effacée.'      # etape 12r
$tE0 = 'Écriture arrêtée avant l''effacement de la première piste : rien n''a été effacé ni écrit.'
try {
    $b = @()
    foreach ($a in @(, $eOne) + @(, $wOne)) {
        $v = [string]$a[0]
        Reset-Bl @{ 0 = @{ Port = $true } }; $script:AlignReread = $null; Start-WriteProgress @(, $a) $false; Start-Gw $a; $script:BlBusy.Clear(); [void](Wait-Bl { $script:GwPortRetry }); $op = [string]$stOp.Text
        if (-not $script:GwPortRetry -or $script:GwPortRetry.Hang) { $b += "$v : pas de reprise de port" }
        for ($i = 0; $i -lt 14; $i++) { Step-Bl; if (-not $script:WriteProg -or $script:WriteProgLast -or $script:BlBusy.Contains('False') -or -not $btnStop.Enabled -or (Get-AppBusy) -cne 'gw' -or $stOp.Text -cne $op -or (Test-OpIdle)) { $b += "$v : attente, passage $i" } }
        $r = @{ Waiting = $false; InCall = $false }; if (-not (Get-BlRestoreBusy $r)) { $b += "$v : garde de la restauration" }
        Wait-BlEnd; if ($script:BlCmds.Count -ne 2 -or -not $script:WriteProgLast -or $script:WriteProgLast.Text -cne 'Écriture terminée.' -or -not $script:WriteProgLast.Ok -or $btnStop.Enabled -or (Get-BlRestoreBusy $r)) { $b += "$v : fin apres la relance « $($script:WriteProgLast.Text) »" }
        Reset-Bl @{ 0 = @{ Port = $true }; 1 = @{ Port = $true } }; Start-WriteProgress @(, $a) $false; Start-Gw $a; Wait-BlEnd; Step-Bl
        if ($script:BlCmds.Count -ne 2 -or $script:WriteProgLast.Text -cne 'Écriture interrompue : voir le journal.' -or (Get-LogCount $portL) -ne 1 -or $btnStop.Enabled) { $b += "$v : port perdu deux fois" }
        Reset-Bl @{ 0 = @{ Port = $true } }; Start-WriteProgress @(, $a) $false; Start-Gw $a; [void](Wait-Bl { $script:GwPortRetry }); $script:GwExe = Join-Path $here 'nulle-part'; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        if ($btnStop.Enabled -or $script:GwProc -or $script:WriteProg -or $stOp.Text -like '*en cours*') { $b += "$v : gw.exe absent : boutons $($btnStop.Enabled), « $($stOp.Text) »" }
    }
    Chk 'G1' ($b.Count -eq 0) "port perdu un instant a la derniere commande : operation en cours pendant l attente, fin de la commande relancee ; perdu deux fois : interrompue ; gw.exe disparu : boutons rendus ; ecarts : $(Get-Bad $b)"
} catch { Chk 'G1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    $b = @(); $cf = 'Command Failed: Erase: WriteProtected'
    foreach ($c in @(@{ N = 'code 1'; P = @{ $iF = @{ Code = 1; Cut = 6; Last = '** FATAL ERROR: x' } }; I = $iF; W = 1 }, @{ N = 'Command Failed, code 0'; P = @{ $iF = @{ Cut = 6; Last = $cf } }; I = $iF; W = 1 },
                     @{ N = 'port perdu deux fois'; P = @{ $iF = @{ Port = $true }; ($iF + 1) = @{ Port = $true } }; I = $iF + 1; W = 1 },
                     @{ N = 'premiere piste, code 0'; P = @{ 0 = @{ Cut = 1; Last = $cf } }; I = 0; W = 1; One = $true }, @{ N = 'premiere piste, code 1'; P = @{ 0 = @{ Cut = 1; Code = 1 } }; I = 0; W = 1; One = $true }, @{ N = 'aucune piste'; P = @{ 0 = @{ Port = $true }; 1 = @{ Port = $true } }; I = 1; W = 0 })) {
        Start-BlWrite 'k' 'n=8' $c.P; Wait-BlEnd; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        $n = Get-LogCount 'Écriture arrêtée pendant l''effacement'
        if ($n -ne $c.W -or ($c.W -and -not $script:FkLog.Contains($(if ($c.One) { $tEp.Replace('0.0', '71.1') } else { $tE5 }))) -or $script:BlCmds.Count -ne $c.I + 1 -or $script:WriteQueue.Count -or $script:Chain.Count -or $btnStop.Enabled -or $script:BlMsg.Count) { $b += "$($c.N) : $n ligne(s), $($script:BlCmds.Count) commandes, file $($script:WriteQueue.Count)" }
        if ((Test-Path -LiteralPath 'function:Test-WriteErased') -and [bool](Test-WriteErased) -ne [bool]($c.W -and -not $c.One)) { $b += "$($c.N) : pistes effacees $(Test-WriteErased)" }
    }
    # « Arreter » pendant l attente d une reprise de port : pistes deja effacees dites ; avant toute piste effacee : rien
    foreach ($i0 in $iF, 0) {
        Start-BlWrite 'k' 'n=8' @{ $i0 = @{ Port = $true } }; [void](Wait-Bl { $script:GwPortRetry }); Invoke-BlStop; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        $n = Get-LogCount 'Écriture arrêtée pendant l''effacement'; if ($n -ne [int]($i0 -gt 0) -or $script:BlCmds.Count -ne $i0 + 1 -or $btnStop.Enabled) { $b += "Arreter a la commande $i0 : $n ligne(s)" }
    }
    # Reprise reussie : aucune ligne de plus ; gw.exe disparu pendant l attente : etat de la disquette
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ Port = $true } }; Wait-BlEnd; if ((Get-LogCount 'Écriture arrêtée') -or $script:BlCmds.Count -ne $r0.C.Count + 1 -or (Get-BlFinal) -cne $r0.F) { $b += "reprise reussie : $($script:BlCmds.Count) commandes" }
    Start-BlWrite 'k' 'n=8' @{ $iF = @{ Port = $true } }; [void](Wait-Bl { $script:GwPortRetry }); $script:GwExe = Join-Path $here 'nulle-part'; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
    if ((Get-LogCount 'Écriture arrêtée pendant l''effacement') -ne 1 -or $btnStop.Enabled -or $script:WriteQueue.Count) { $b += 'gw.exe absent' }
    # Effacement des Outils apres une ecriture arretee pendant le sien : l ancien suivi ne sert pas
    Start-BlErase $eOne @{ 0 = @{ Code = 1; Cut = 5 } }; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true; '0.1' = $true }; Written = @{} }; Wait-BlEnd; if (Get-LogCount 'Écriture arrêtée') { $b += 'Outils' }
    Chk 'G2' ($b.Count -eq 0) "effacement en echec avant l ecriture : etat de la disquette au journal, une fois, des qu une piste est effacee a coup sur ; ecarts : $(Get-Bad $b)"
} catch { Chk 'G2' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    # Etape 12q : ecriture « Rapide » : un seul effacement (commande 0), puis l ecriture (commande 1), etape de la chaine
    $b = @(); $tE1 = 'Écriture arrêtée pendant l''effacement : rien n''a été écrit ; les pistes déjà effacées sont vierges.'; $cf = 'Command Failed: Erase: WriteProtected'
    foreach ($rg in 'rapide', 'rapide;seule') {
        foreach ($c in @(@{ N = 'code 1'; P = @{ 0 = @{ Code = 1; Cut = 6; Last = '** FATAL ERROR: x' } }; I = 1; W = 1 }, @{ N = 'Command Failed, code 0'; P = @{ 0 = @{ Cut = 6; Last = $cf } }; I = 1; W = 1 },
                         @{ N = 'premiere piste'; P = @{ 0 = @{ Cut = 1; Last = $cf } }; I = 1; W = 1; One = $true }, @{ N = 'arret'; P = @{ 0 = @{ K = 6 } }; Stop = 'gw'; I = 1; W = 1 },
                         @{ N = 'arret pendant l attente'; P = @{ 0 = @{ K = 6 } }; Stop = 'relance'; I = 1; W = 1 }, @{ N = 'port perdu apres un blocage'; P = @{ 0 = @{ K = 6 }; 1 = @{ Port = $true }; 2 = @{ Port = $true } }; I = 3; W = 1 },
                         @{ N = 'trois blocages'; P = @{ 0 = @{ K = 6 }; 1 = @{ K = 6 }; 2 = @{ K = 6 } }; I = 3; W = 0; Avis = 1 }, @{ N = 'arret pendant l ecriture'; P = @{ 1 = @{ K = 6 } }; Stop = 'write'; I = 2; W = 0 })) {
            Start-BlWrite 'o' $rg $c.P; $n0 = "$($script:BlCmds[0])"; $el0 = $script:EraseLog
            if (-not $n0.StartsWith('erase') -or $script:WriteQueue.Count -or [bool]$script:Rep -ne ($rg -ceq 'rapide')) { $b += "$rg, $($c.N) : depart « $n0 », file $($script:WriteQueue.Count), controle $([bool]$script:Rep)" }
            if ($c.Stop) {
                [void](Wait-Bl { $(if ($c.Stop -ceq 'relance') { $script:GwPortRetry } elseif ($c.Stop -ceq 'write') { $script:EraseLog.Written.Count -gt 2 } else { $script:EraseLog.Erased.Count -gt 5 }) } 600)
                Invoke-BlStop
            }
            for ($i = 0; $i -lt 300; $i++) { Step-Bl }
            $n = Get-LogCount 'Écriture arrêtée pendant l''effacement'; $av = @($script:BlMsg | Where-Object { "$_".Contains("`n`n$tE1`n`n") }).Count
            if ($n -ne $c.W -or ($c.W -and -not $script:FkLog.Contains($(if ($c.One) { $tEp } else { $tE1 }))) -or $av -ne [int]$c.Avis -or $script:BlMsg.Count -ne [int]$c.Avis -or $script:BlCmds.Count -ne $c.I -or $script:Chain.Count -or $script:Rep -or $btnStop.Enabled) { $b += "$rg, $($c.N) : $n ligne(s), $av avis, $($script:BlCmds.Count) commandes" }
        }
        # Suivi reste d une ecriture arretee : effacement en echec, puis arrete, d une operation a etapes (calibration, Outils)
        foreach ($m in 'echec', 'arret') {
            Start-BlErase $eOne $(if ($m -ceq 'echec') { @{ 0 = @{ Code = 1; Cut = 5 } } } else { @{ 0 = @{ K = 5 } } }); $script:EraseLog = $el0; $el0.Written = @{}; $script:Cal = @{ Mode = 'full' }; $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') })
            for ($i = 0; $i -lt 20; $i++) { Step-Bl }; if ($m -ceq 'arret') { Invoke-BlStop }; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
            if ($el0.Erased.Count -lt 5 -or (Get-LogCount 'Écriture arrêtée') -or $script:BlWhy.Contains('etape suivante')) { $b += "$rg, suivi perime, $m : $(Get-LogCount 'Écriture arrêtée') ligne(s), $($el0.Erased.Count) pistes" }
        }
    }
    Chk 'G6' ($b.Count -eq 0) "ecriture rapide, avec et sans controle : effacement en echec, bloque ou arrete : etat de la disquette dit une fois, comme en « Soignee » ; premiere piste : nommee ; rien pendant l ecriture, ni pour l effacement d une autre operation ; ecarts : $(Get-Bad $b)"
} catch { $script:Cal = $null; Chk 'G6' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    $b = @(); $rA = [string[]]@('read', '--drive=A', '--tracks=c=3:h=0', '"a.scp"'); $rB = [string[]]@('read', '--drive=A', '--tracks=c=5:h=1', '"b.scp"')
    foreach ($m in 'deux', 'une', 'sans relecture') {
        Reset-Bl $(if ($m -ceq 'une') { @{ 0 = @{ Port = $true } } } else { @{ 0 = @{ Port = $true }; 1 = @{ Port = $true } } })
        $script:QualView = @{ State = 'run'; Kind = 'measure' }; $script:AlignReread = @{ Keys = @('3.0', '5.1'); Cmds = @($rA, $rB); Files = @(); Step = 0; Fault = ''; Stopped = $false }
        $script:Chain.Enqueue({ Invoke-AlignRereadStep }); $script:Chain.Enqueue({ Invoke-AlignRereadStep }); $script:Chain.Enqueue({ $script:BlWhy.Add("analyse : $($script:AlignReread.Fault)") })
        if ($m -ceq 'sans relecture') { $script:AlignReread = $null; $script:Chain.Clear(); $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }); Start-Gw $rA -Soft } else { Invoke-NextChainStep }
        # Etape 12q : nom de l operation avant la perte du port, apres la relance de la commande et a la fin
        $op = $(if ($m -ceq 'sans relecture') { 'Préchauffage' } else { 'Nouvelle lecture des pistes en erreur' }); $t1 = [string]$stOp.Text
        [void](Wait-Bl { $script:GwPortRetry } 600); [void](Wait-Bl { $script:GwProc } 600); $t2 = [string]$stOp.Text; $so = [bool]$script:GwLastSoft
        if ($script:BlCmds.Count -ne 2 -or -not $so -or $t1 -cne "$op en cours..." -or $t2 -cne "$op en cours..." -or $script:ProgOp -cne $op) { $b += "$m : libelle « $t1 », apres la relance « $t2 »" }
        [void](Wait-Bl { -not $script:GwProc -and -not $script:GwPortRetry } 6000)
        if ($m -cne 'sans relecture' -and -not ([string]$stOp.Text).StartsWith($op)) { $b += "$m : libelle a la fin « $($stOp.Text) »" }
        $w = $(if ($m -ceq 'deux') { 'analyse : gw a retourné le code 1' } elseif ($m -ceq 'une') { 'analyse : ' } else { '' }); $y = "$($script:BlWhy -join ' , ')"
        if ($y -cne $w -or $script:BlCmds.Count -ne $(if ($m -ceq 'une') { 3 } else { 2 }) -or (Get-LogCount 'Séquence interrompue') -ne [int]($m -ceq 'sans relecture') -or (Get-LogCount $portL) -ne [int]($m -cne 'une') -or $btnStop.Enabled) { $b += "$m : « $y », $($script:BlCmds.Count) commandes" }
    }
    # gw.exe disparu pendant l attente : analyse de la premiere lecture, une fois, avec la cause ; plus aucun etat pose ensuite
    function Invoke-AlignAnalysis { $script:BlWhy.Add("analyse : $($script:AlignReread.Fault)"); $script:AlignReread = $null }
    Reset-Bl @{ 0 = @{ Port = $true } }; $script:QualView = @{ State = 'run'; Kind = 'measure' }; $script:AlignReread = @{ Keys = @('3.0', '5.1'); Cmds = @($rA, $rB); Files = @(); Step = 0; Fault = ''; Stopped = $false }
    $script:Chain.Enqueue({ Invoke-AlignRereadStep }); $script:Chain.Enqueue({ Invoke-AlignRereadStep }); Invoke-NextChainStep; [void](Wait-Bl { $script:GwPortRetry }); $script:GwExe = Join-Path $here 'nulle-part'; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
    if ("$($script:BlWhy -join ' , ')" -cne "analyse : gw n'a pas pu être lancé" -or $script:AlignReread -or $btnStop.Enabled -or $script:BlCmds.Count -ne 1) { $b += "gw.exe disparu : « $($script:BlWhy -join ' , ') », etat pose $([bool]$script:AlignReread)" }
    $script:AlignReread = $null
    Chk 'G3' ($b.Count -eq 0) "relecture des pistes en erreur, port perdu deux fois : analyse faite avec la cause, relecture suivante sautee ; gw.exe disparu pendant l attente : de meme ; perdu une fois : les deux relectures ; lecture de prechauffage : arret, comme avant ; ecarts : $(Get-Bad $b)"
} catch { $script:AlignReread = $null; Chk 'G3' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    $b = @()
    foreach ($c in @(@{ N = 'blocage'; A = $eOne; P = @{ K = 1 }; W = 'effacement' }, @{ N = 'port, effacement'; A = $eOne; P = @{ Port = $true }; W = 'effacement' }, @{ N = 'port, ecriture'; A = $wOne; P = @{ Port = $true }; W = 'écriture' })) {
        Reset-Bl @{ 0 = $c.P }; $null = New-ProgPlan @(, $c.A)
        $script:Cal = @{ Mode = 'content'; Phase = 'write'; Drive = 'A'; Cyls = @(0..3); EstTrack = 0.7; EstErase = 0.2; WriteDurs = @(); ReadDurs = @(); PhaseStart = $script:Now; TotalPasses = 3; PassesDone = 0; ValueTxt = 'x' }
        Start-Gw $c.A; $seen = @()
        for ($i = 0; $i -lt 400 -and -not $script:GwPortRetry; $i++) { Step-Bl; Update-CalibProgress; $seen += [string]$lblWCal.Text }
        if (-not $script:GwPortRetry) { $b += "$($c.N) : pas de relance" }
        for ($i = 0; $i -lt 10; $i++) { Step-Bl; Update-CalibProgress; $seen += [string]$lblWCal.Text }
        $no = @($seen | Where-Object { -not $_.Contains(", $($c.W))") }); if ($no.Count) { $b += "$($c.N) : $($no.Count) fois « $($no[0]) »" }
        $script:Cal = $null; $script:GwPortRetry = $null
    }
    Chk 'G4' ($b.Count -eq 0) "mesure sur l image : la phase reste celle de la commande qui va etre relancee ; ecarts : $(Get-Bad $b)"
} catch { $script:Cal = $null; Chk 'G4' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    $b = @(); $sel = @{ Path = 'x'; Title = 'Jeu'; DiskNo = 0; DiskTot = 0 }
    foreach ($m in 'code', 'port') {
        Start-BlWrite 'k' 'n=8' $null; $c0 = $script:LastCheck; Start-WriteProgress @(, $wOne) $true
        Wait-BlEnd; if ($script:BlEnd -cne 'controle') { $b += "$m : pas de relecture" }
        $n = $script:BlCmds.Count; $p = $script:GwProc
        if ($m -ceq 'code') { $p.Gone = $true; $p.ExitCode = 1 } else { $script:OutQueue.Enqueue("could not open port 'COM9'"); $p.Gone = $true; $p.ExitCode = 1; $script:BlPlan = @{ $n = @{ Port = $true } } }
        for ($i = 0; $i -lt 80; $i++) { Step-Bl }
        $e = $script:WriteProgLast
        if (-not $e -or $e.Ok -or -not $e.Wrote -or -not $e.Check -or [string]$e.Seg -cne 'check' -or $script:Rep -or -not [object]::ReferenceEquals($c0, $script:LastCheck)) { $b += "$m : fin $($e.Ok) $($e.Wrote) $($e.Seg)" }
        $script:LibOpLast = @{ Written = $true; Stopped = $false; Refused = $false }
        $w = Get-WrResult @{ Start = (Get-Date).AddSeconds(-60); Mode = 'slow'; Sel = $sel; Last = $script:LastCheck; Drive = 'A'; Target = ''; Ctl = @{ Ask = 'yes'; Why = ''; NoVer = $true } }
        if ($w.Kind -cne 'watch' -or $w.Text -notlike '*Écriture terminée, mais contrôle interrompu*' -or $w.Tiles[0].Val -cne 'interrompu') { $b += "$m : « $($w.Title) », « $($w.Text) »" }
    }
    # Bilans de gw, toutes les commandes d ecriture de l image ensemble ; reecritures du controle et mesures exclues
    foreach ($c in @(@{ L = @('All tracks verified', 'All tracks verified'); W = 'all' }, @{ L = @('No tracks verified (Reason: Verify disabled)'); W = 'none' }, @{ L = @('All tracks verified', 'No tracks verified (Reason: Verify unavailable)'); W = 'some' }, @{ L = @('12 tracks verified; 4 tracks *not* verified (Reason: Verify unavailable)'); W = 'some' }, @{ L = @('12 tracks verified; 4 x', 'All tracks verified'); W = 'some' }, @{ L = @(); W = '' })) {
        Reset-Bl $null; $script:GwIsWrite = $true; $script:OutQueue = New-Object System.Collections.Queue; $script:WriteProg = @{ Seg = 'write'; Check = $false }
        foreach ($l in $c.L) { $script:OutQueue.Enqueue($l); Read-GwOutput $false }
        $script:WriteProg.Seg = 'check'; $script:OutQueue.Enqueue('No tracks verified'); Read-GwOutput $false
        if ([string]$script:WriteProg.Ver -cne $c.W) { $b += "bilan $($c.L -join ' + ') : « $($script:WriteProg.Ver) »" }
    }
    $script:WriteProg = $null; $script:GwIsWrite = $false
    Chk 'G5' ($b.Count -eq 0) "gw en echec a la premiere relecture du controle : ecriture finie, controle interrompu, ecran de fin de meme ; bilan de verification de gw cumule ; ecarts : $(Get-Bad $b)"
} catch { Chk 'G5' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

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
'--- H : etape 12r'
try {
    $b = @()
    foreach ($rg in 'n=8', 'rapide') { foreach ($c in @(@{ N = 'une piste'; K = 1; T = $tEp }, @{ N = 'aucune ligne'; K = -1; T = $tE0 }, @{ N = 'trois pistes'; K = 3; T = 'vierges' })) {
        Start-BlWrite 'o' $rg @{ 0 = @{ K = $c.K } }; for ($i = 0; $i -lt 5; $i++) { Step-Bl }; Invoke-BlStop; for ($i = 0; $i -lt 50; $i++) { Step-Bl }
        $l = @($script:FkLog | Where-Object { "$_".StartsWith('Écriture arrêtée') })
        if ($l.Count -ne 1 -or -not ([string]$l[0]).EndsWith($(if ($c.T -ceq 'vierges') { 'les pistes déjà effacées sont vierges.' } else { $c.T })) -or $script:BlCmds.Count -ne 1 -or $btnStop.Enabled) { $b += "$rg, $($c.N) : « $($l -join ' / ') »" }
    } }
    # Port perdu a la premiere commande, « Arreter » pendant l attente : rien d efface
    Start-BlWrite 'o' 'n=8' @{ 0 = @{ Port = $true } }; [void](Wait-Bl { $script:GwPortRetry }); Invoke-BlStop; if (-not $script:FkLog.Contains($tE0) -or $btnStop.Enabled) { $b += 'port perdu a la premiere commande' }
    # Image d une seule piste, plusieurs passes : effacee a coup sur des la deuxieme
    $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true }; Written = @{} }; $script:ErasePass = @{ N = 8; Per = 1; Done = 1; Plain = 4 }; $o1 = Get-WriteErasedOne; $script:ErasePass.Done = 2; $o2 = Get-WriteErasedOne
    if ($o1 -cne '0.0' -or $o2 -cne '' -or -not (Test-WriteErased)) { $b += "une seule piste : « $o1 », « $o2 »" }
    # Outils : trois blocages sur la premiere piste ; plus loin a l un d eux ; commandes deja faites dans la sequence
    foreach ($c in @(@{ K = 1, 1, 1; T = ($tP -f '0.0') }, @{ K = 1, 5, 1; T = $tV }, @{ K = 4, 1, 1; T = $tV }, @{ K = 1, 1, 1; T = $tV; Seq = 1 }, @{ K = 1, 1, 1; T = ($tP -f '0.0') })) {
        Start-BlErase $eOne @{ 0 = @{ K = $c.K[0] }; 1 = @{ K = $c.K[1] }; 2 = @{ K = $c.K[2] } }; if ($c.Seq) { $script:SeqCmds = 2 }; [void](Wait-Bl { $script:BlMsg.Count } 2000)
        if (-not ([string]$script:BlMsg[0]).Contains("`n`n$($c.T)`n`n")) { $b += "Outils $($c.K -join ','), suite $([bool]$c.Seq) : « $($script:BlMsg[0]) »" }
    }
    Chk 'H1' ($b.Count -eq 0) "effacement arrete a la premiere piste : elle est nommee ; avant elle : rien d efface ; ensuite : pistes vierges ; Outils de meme ; ecarts : $(Get-Bad $b)"
} catch { Chk 'H1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    $b = @(); $cf = 'Command Failed: Erase: WriteProtected'; $cw = 'Command Failed: WriteTrack: WriteProtected'; $rOne = [string[]]@('read', '--drive=A', '--revs=3', '"x.scp"')
    foreach ($c in @(@{ N = 'Command Failed, code 0'; A = $eOne; P = @{ Cut = 6; Last = $cf }; T = 'Effacement en échec, voir le journal  -  '; I = 'err' }, @{ N = 'sur la derniere piste'; A = $eOne; P = @{ Last = $cf }; T = 'Effacement en échec, voir le journal  -  '; I = 'err' },
                     @{ N = 'code 1'; A = $eOne; P = @{ Cut = 6; Code = 1 }; T = 'Effacement en échec (code 1)  -  '; I = 'err' }, @{ N = 'reussi'; A = $eOne; P = @{}; T = 'Effacement terminé(e)  -  '; I = 'ok' }, @{ N = 'ecriture'; A = $wOne; P = @{}; T = 'Écriture terminé(e)  -  '; I = 'ok' },
                     @{ N = 'ecriture, disquette protegee'; A = $wOne; P = @{ Cut = 1; Last = $cw }; T = 'Écriture en échec, voir le journal  -  '; I = 'err'; J = 1 }, @{ N = 'ecriture arretee apres 6 pistes'; A = $wOne; P = @{ Cut = 6; Last = $cw }; T = 'Écriture en échec, voir le journal  -  '; I = 'err'; J = 1 },
                     @{ N = 'lecture incomplete'; A = $rOne; P = @{ Last = 'Reading c=0-79:h=0-1 revs=3' }; T = 'Lecture en échec, voir le journal  -  '; I = 'err'; J = 1 }, @{ N = 'lecture douce incomplete'; A = $rOne; P = @{ Last = 'Reading c=0-79:h=0-1 revs=3' }; T = ''; I = 'ok'; Soft = $true })) {
        Reset-Bl @{ 0 = $c.P }; if ($c.Soft) { Start-Gw $c.A -Soft } else { Start-Gw $c.A }; for ($i = 0; $i -lt 20; $i++) { Step-Bl }
        if ((Get-LogCount 'ERREUR : opération incomplète') -ne [int]$c.J) { $b += "$($c.N) : journal" }
        if (-not ([string]$stOp.Text).StartsWith($c.T) -or -not [object]::ReferenceEquals($stOp.Image, $script:StIcons[$c.I]) -or [bool]$script:ProgFailed -ne ($c.I -ceq 'err')) { $b += "$($c.N) : « $($stOp.Text) »" }
        # Commande suivante : l echec de la precedente ne reste pas
        Start-Gw $eOne; for ($i = 0; $i -lt 20; $i++) { Step-Bl }; if (-not ([string]$stOp.Text).StartsWith('Effacement terminé(e)')) { $b += "$($c.N), commande suivante : « $($stOp.Text) »" }
    }
    $script:GwCmdFailed = $true; $script:ProgOp = 'x'; Stop-Progress 0; if (-not ([string]$stOp.Text).StartsWith('x terminé(e)')) { $b += 'detection des lecteurs' }; $script:GwCmdFailed = $false
    Chk 'H2' ($b.Count -eq 0) "barre d etat : echec dit avec le code 0 aussi ; ecarts : $(Get-Bad $b)"
} catch { Chk 'H2' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    $b = @(); $tQ = 'gw ne répond pas : cliquez sur « Arrêter », puis relancez'; $lQ = 'gw n''a rien affiché depuis 30 s et n''a annoncé aucune piste de cet effacement : il est peut-être bloqué. Studio ne l''arrête pas de lui-même. Si rien ne bouge, cliquez sur « Arrêter », puis relancez l''opération.'
    Start-BlErase $eOne @{ 0 = @{ K = -1 } }; Step-Bl; $run = [string]$stOp.Text
    for ($i = 1; $i -lt 150; $i++) { Step-Bl }; if ($stOp.Text -cne $run -or (Get-LogCount 'gw n''a rien')) { $b += "avant 30 s : « $($stOp.Text) »" }
    Step-Bl; Step-Bl; if ($stOp.Text -cne $tQ -or -not $script:FkLog.Contains($lQ)) { $b += "a 30 s : « $($stOp.Text) », $(@($script:FkLog)[-1])" }
    for ($i = 0; $i -lt 3000; $i++) { Step-Bl }; if ((Get-LogCount 'gw n''a rien') -ne 1 -or $script:BlProcs[0].Kills -or $script:GwHang -or $script:BlCmds.Count -ne 1 -or -not $btnStop.Enabled) { $b += "10 min : $(Get-LogCount 'gw n''a rien') ligne(s), $($script:BlProcs[0].Kills) arret(s)" }
    $script:BlProcs[0].Stop = 2; Step-Bl; if ($stOp.Text -cne $run -or -not [object]::ReferenceEquals($stOp.Image, $script:StIcons.run)) { $b += "premiere ligne : « $($stOp.Text) »" }
    for ($i = 0; $i -lt 100; $i++) { Step-Bl }; if ((Get-LogCount 'gw n''a rien') -ne 1 -or $script:BlProcs[0].Kills -ne 1) { $b += 'surveillant ordinaire ensuite' }
    # Ligne d annonce « Erasing c=... » recue, puis plus rien : meme avis ; des la premiere piste : surveillant ordinaire
    Start-BlErase $eOne @{ 0 = @{ Ann = $true } }; Step-Bl; $run = [string]$stOp.Text; for ($i = 1; $i -lt 150; $i++) { Step-Bl }; if ($stOp.Text -cne $run -or (Get-LogCount 'gw n''a rien') -or [int]$script:GwLines -ne 1) { $b += "annonce seule, avant 30 s : « $($stOp.Text) »" }
    for ($i = 0; $i -lt 3; $i++) { Step-Bl }; if ($stOp.Text -cne $tQ -or -not $script:FkLog.Contains($lQ)) { $b += "annonce seule, a 30 s : « $($stOp.Text) »" }
    for ($i = 0; $i -lt 1000; $i++) { Step-Bl }; if ((Get-LogCount 'gw n''a rien') -ne 1 -or $script:BlProcs[0].Kills) { $b += "annonce seule, ensuite : $(Get-LogCount 'gw n''a rien') ligne(s)" }
    $script:BlProcs[0].Stop = 2; Step-Bl; if ($stOp.Text -cne $run) { $b += "annonce, puis premiere piste : « $($stOp.Text) »" }; for ($i = 0; $i -lt 100; $i++) { Step-Bl }; if ($script:BlProcs[0].Kills -ne 1) { $b += 'annonce : surveillant ordinaire ensuite' }
    # « Arreter » apres l avis : rien n est relance ; commande suivante surveillee de nouveau
    Start-BlErase $eOne @{ 0 = @{ K = -1 }; 1 = @{ K = -1 } }; for ($i = 0; $i -lt 200; $i++) { Step-Bl }; Invoke-BlStop; for ($i = 0; $i -lt 100; $i++) { Step-Bl }
    if ($script:BlCmds.Count -ne 1 -or $btnStop.Enabled -or $stOp.Text -ceq $tQ) { $b += "Arreter : « $($stOp.Text) »" }; Start-Gw $eOne; for ($i = 0; $i -lt 200; $i++) { Step-Bl }; if ((Get-LogCount 'gw n''a rien') -ne 2) { $b += 'commande suivante' }
    foreach ($a in @(, @('read', '--drive=A', '"x.scp"')) + @(, @('write', '--drive=A', '"x.ipf"')) + @(, @('clean', '--drive=A')) + @(, @('erase', '--drive=A', '--revs=2')) + @(, @('erase --drive=A'))) {
        Start-BlErase ([string[]]$a) @{ 0 = @{ K = -1 } }; for ($i = 0; $i -lt 440; $i++) { Step-Bl }; if ($stOp.Text -like 'gw ne répond pas*' -or (Get-LogCount 'gw n''a rien')) { $b += "$($a -join ' ')" }
    }
    # Veille du poste : le temps passe n est pas du silence observe
    Start-BlErase $eOne @{ 0 = @{ K = -1 } }; Step-Bl; Step-Bl 7200000; $script:FkLog.Clear(); Step-Bl; if ($stOp.Text -ceq $tQ) { $b += 'veille' }
    # Disquette d origine en partie effacee : sans « relancez »
    Reset-Bl @{ 0 = @{ K = -1 } }; $script:Restore = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true; '3.1' = $true }; Written = @{ '0.0' = $true } }; Start-Gw $eOne; for ($i = 0; $i -lt 600; $i++) { Step-Bl }
    $l = @($script:FkLog | Where-Object { "$_".StartsWith('gw n''a rien') }); if ($stOp.Text -cne 'gw ne répond pas : cliquez sur « Arrêter »' -or $l.Count -ne 1 -or "$l" -match 'relance') { $b += "original : « $($stOp.Text) », $($l -join ' / ')" }
    $script:Restore = $null; $script:EraseLog = $null; if ([int]$script:GwNoLineSec -ne 30) { $b += 'constante' }
    Chk 'H3' ($b.Count -eq 0) "effacement sans aucune piste annoncee, avec ou sans sa ligne d annonce : dit une fois a 30 s, jamais arrete ; ecarts : $(Get-Bad $b)"
} catch { $script:Restore = $null; Chk 'H3' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    $b = @(); $sc0 = ${function:Save-Config}; function Save-Config { return $true }
    . (Export-TmFunctions (Get-FkMod $Wt '140') @('Enter-OpOverride', 'Exit-OpOverride', 'Show-LibEndNotice', 'Set-WTabNotice') 'avis')
    foreach ($rg in 'n=8', 'rapide') { foreach ($c in @(@{ N = 'effacement'; P = @{ 0 = @{ K = 6 } }; E = $true }, @{ N = 'premiere piste'; P = @{ 0 = @{ K = 1 } }; E = $true }, @{ N = 'ecriture'; P = @{ 1 = @{ K = 6 } } })) {
        if ($rg -ceq 'n=8' -and -not $c.E) { continue }
        Start-BlWrite 'o' $rg $c.P; Enter-OpOverride 'library'; $script:OpOverride.Started = $true; if (-not $c.E) { [void](Wait-Bl { $script:EraseLog.Written.Count -gt 2 } 600); $script:OpOverride.Written = $true } else { for ($i = 0; $i -lt 3; $i++) { Step-Bl } }
        Invoke-BlStop; $ph = [string]@($script:FkLog | Where-Object { "$_".StartsWith('Écriture arrêtée') })[0]; $script:FkLog.Clear(); Exit-OpOverride; $j = [string]$script:FkLog[0]; $n = [string]$script:WTabNotice; $old = ($j.Contains('n''est peut-être pas complète') -and $n.Contains('n''est peut-être pas entièrement écrite'))
        if ($c.E -and ($old -or -not $ph -or -not $j.Contains(" $ph ") -or -not $n.Contains(" $ph ") -or [string]$script:LibOpLast.EraseStop -cne $ph)) { $b += "$rg, $($c.N) : « $j » / « $n »" }
        if (-not $c.E -and (-not $old -or $script:LibOpLast.EraseStop)) { $b += "$rg, $($c.N) : « $j »" }
    } }
    Chk 'H4' ($b.Count -eq 0) "Bibliotheque arretee pendant l effacement : rien d ecrit, dit au journal, a cote du bouton et a l ecran de fin ; pendant l ecriture : textes d avant ; ecarts : $(Get-Bad $b)"
} catch { Chk 'H4' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
try {
    $b = @(); $am0 = ${function:Show-AppMessage}; function Save-Config { return $false }
    function Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') { $script:BlMsg.Add($text); if ($text.StartsWith('Une restauration')) { return 'Yes' }; return $script:BlAns }
    foreach ($ans in 'No', 'Yes') { foreach ($rs in $false, $true) {
        Start-BlErase $eOne @{ 0 = @{ K = 3 } }; Step-Bl; if ($rs) { $script:Restore = @{ Stage = 'write'; OnOriginal = $false } }; $script:BlAns = $ans
        $ev = New-Object PSObject -Property @{ Cancel = $false; CloseReason = 'UserClosing' }; $ev | ForEach-Object { Invoke-BlClose }
        $q = [string]@($script:BlMsg)[-1]; $k = [int]$script:BlProcs[0].Kills
        if ([bool]$ev.Cancel -ne ($ans -ceq 'No') -or [bool]$k -ne ($rs -or $ans -ceq 'Yes') -or $q.Contains('La restauration en cours a déjà été arrêtée.') -ne $rs) { $b += "$ans, restauration $rs : annulee $($ev.Cancel), $k arret(s), « $q »" }
        if ($ans -ceq 'No' -and -not $rs) { $script:BlProcs[0].Stop = -1; Wait-BlEnd; if ($script:GwLastCode -ne 0 -or $script:BlCmds.Count -ne 1 -or $script:GwHangOff -or -not ([string]$stOp.Text).StartsWith('Effacement terminé(e)')) { $b += "suite de l operation : « $($stOp.Text) »" } }
    } }
    ${function:Show-AppMessage} = $am0
    Chk 'H5' ($b.Count -eq 0) "fermeture avec un enregistrement rate : question avant l arret de gw, « Non » laisse l operation finir ; ecarts : $(Get-Bad $b)"
    ${function:Save-Config} = $sc0
} catch { Chk 'H5' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

# --- W (12.16) : disquette protegee en ecriture. Vrais textes de gw 1.23 ; « rien n a ete efface » seulement si c est certain
$eP = 'Command Failed: EraseFlux: Disk is Write Protected'; $wP2 = 'Command Failed: WriteFlux: Disk is Write Protected'
$pN = 'refusée dès la première commande'; $p3 = 'disquette protégée en écriture, rien n''a été effacé ni écrit'
$p1 = 'ERREUR : disquette protégée en écriture, refusée dès la première commande : rien n''a été effacé ni écrit. Retirez la protection (disquette 3,5 pouces : déplacez la languette pour fermer la petite fenêtre), puis relancez l''opération.'
$p2 = 'ERREUR : la disquette insérée est protégée en écriture, refusée dès la première commande : rien n''a été effacé ni écrit. Vérifiez que ce n''est pas la disquette d''origine avant de retirer sa protection.'
$p2b = 'ERREUR : disquette protégée en écriture, refusée dès la première commande : rien n''a été effacé ni écrit. Cette disquette a le contenu de l''original : ne retirez sa protection que si vous voulez vraiment l''écraser.'
$wOff = [string[]]@('write', '--drive=A', '"x.ipf"'); $wPre = [string[]]@('write', '--drive=A', '--pre-erase', '"x.ipf"'); $wHd = 'Writing c=0-79:h=0-1'; $wTk = 'T0.0: Writing Track (Flux: 199.9ms period, 199.9 ms total, Terminate at index)'
$scW = ${function:Save-Config}; function Save-Config { return $true }
. (Export-TmFunctions (Get-FkMod $Wt '140') @('Save-LibKeepImg', 'Set-LibImageWritten') 'ecrite')      # la vraie : bouchon jusqu ici
function Start-BlLibWrite([string]$i, [string]$rg, $plan) {
    # Ecriture de la Bibliotheque : surcharge posee juste avant l ecriture, image gardee, comme Start-LibWrite (130)
    $script:BlSw = ${function:Start-WriteTabWrite}; ${function:script:Start-WriteTabWrite} = { Enter-OpOverride 'library'; Save-LibKeepImg; & $script:BlSw }
    try { Start-BlWrite $i $rg $plan } finally { ${function:script:Start-WriteTabWrite} = $script:BlSw }
    $script:OpOverride.Started = $true
}
function Get-WpBad([string]$n, [string]$p, [int]$cmds = 1) {
    # Fin d une commande refusee : $p, texte attendu une seule fois, sans un mot de l ancien texte ; '' : ancien texte seul (prudent)
    $l = @($script:FkLog | Where-Object { "$_".Contains($pN) }); $old = @($script:FkLog | Where-Object { "$_" -match '^ERREUR : (l''effacement a échoué|opération incomplète)|peut-être été effacée|sont vierges|Réécrivez l''image' })
    if ($p -and ($l.Count -ne 1 -or $l[0] -cne $p -or $old.Count)) { "$n : « $($l -join ' / ') » ; ancien texte « $($old -join ' / ') »" }
    if (-not $p -and ($l.Count -or $script:GwWrProtFirst -or -not $old.Count)) { "$n, prudent : « $($l -join ' / ') » ; ancien texte « $($old -join ' / ') »" }
    if ($script:BlCmds.Count -ne $cmds -or $script:Chain.Count -or $script:WriteQueue.Count -or $btnStop.Enabled -or (Get-LogCount '<<< ') -ne $cmds) { "$n : $($script:BlCmds.Count) commandes, $(Get-LogCount '<<< ') fins, etapes $($script:Chain.Count), file $($script:WriteQueue.Count), Arreter $($btnStop.Enabled)" }
}
function Invoke-WpCase([string]$id, [string]$d, [scriptblock]$do) {
    try { $b = @(& $do | Where-Object { $_ }); Chk $id ($b.Count -eq 0) "$d ; ecarts : $(Get-Bad $b)" } catch { $script:Restore = $null; $script:Cal = $null; $script:Lang = 'fr'; Chk $id $false "$d ; erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
}
function Start-WpCmd([string[]]$a, $plan, $rst, $cal) { Reset-Bl $plan; $script:Restore = $rst; $script:Cal = $cal; $null = New-ProgPlan @(, $a); $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }); Start-Gw $a }
Invoke-WpCase 'W1' 'premier effacement refuse, ecriture lente (pistes choisies) et rapide (disquette entiere) : rien d efface, dit une fois' {
    foreach ($x in @('k', 'n=8', $eP), @('o', 'rapide', $eP), @('k', 'n=8', $wP2), @('o', 'rapide', $wP2)) { Start-BlWrite $x[0] $x[1] @{ 0 = @{ Cut = 1; Last = $x[2] } }; Wait-BlEnd; Get-WpBad "$($x[1]) $($x[2])" $p1; if (-not $script:BlCmds[0].StartsWith('erase')) { "$($x[1]) : $($script:BlCmds[0])" } }
}
Invoke-WpCase 'W2' 'premiere commande d ecriture refusee, sans effacement avant, avec et sans controle : rien d ecrit, sans « Reecrivez l image »' {
    foreach ($rg in 'rapide;sans;seule', 'sans') { Start-BlWrite 'o' $rg @{ 0 = @{ Cut = 1; Last = $wP2 } }; $script:BlWhy.Add("controle $([bool]$script:Rep) $([bool]$script:Rep.ByContent)"); Wait-BlEnd; Get-WpBad $rg $p1; if (-not $script:BlCmds[0].StartsWith('write') -or $script:BlWhy[0] -cne $(if ($rg -ceq 'sans') { 'controle True True' } else { 'controle False False' })) { "$rg : $($script:BlCmds[0]), $($script:BlWhy[0])" } }
}
Invoke-WpCase 'W3' 'effacement seul (Outils) refuse' { Start-BlErase $eOne @{ 0 = @{ Cut = 1; Last = $eP } }; Wait-BlEnd; Get-WpBad 'effacement' $p1 }
Invoke-WpCase 'W4' 'temoin : refus apres une passe faite : ancien texte' { Start-BlWrite 'k' 'n=8' @{ 1 = @{ Cut = 1; Last = $eP } }; Wait-BlEnd; Get-WpBad 'deuxieme passe' '' 2 }
Invoke-WpCase 'W5' 'temoin : deux pistes annoncees : ancien texte' { Start-BlWrite 'o' 'rapide' @{ 0 = @{ Cut = 2; Last = $eP } }; Wait-BlEnd; Get-WpBad 'deux pistes' ''; if (@($script:FkLog | ForEach-Object { "$_" -split "`r?`n" } | Where-Object { $_ -like 'T*Erasing Track' }).Count -ne 2) { 'deux pistes annoncees' } }
Invoke-WpCase 'W6' 'temoin : reecriture du controle, premier effacement refuse : ancien texte' {
    if (-not (Get-Command Start-BlCheck -ErrorAction SilentlyContinue)) { 'Start-BlCheck absente' }
    Start-BlCheck @('1.0', '2.1') @{ 0 = @{ Cut = 1; Last = $eP } }; if ([int]$script:Rep.Round -ne 1 -or -not $script:BlCmds[0].StartsWith('erase')) { "passe $($script:Rep.Round), $($script:BlCmds[0])" }
    [void](Wait-Bl { -not $script:GwProc } 100); $l = @($script:FkLog | Where-Object { "$_".Contains($pN) }); if ($l.Count -or $script:GwWrProtFirst -or -not (Get-LogCount 'ERREUR : l''effacement a échoué')) { "« $($script:FkLog -join ' / ') »" }
}
Invoke-WpCase 'W7' 'calibration : premiere commande refusee : cause exacte ; deuxieme : ancienne cause' {
    Start-WpCmd $eOne @{ 0 = @{ Cut = 1; Last = $eP } } $null @{ Mode = 'full'; PassesDone = 0 }; Wait-BlEnd; Get-WpBad 'premiere' $p1; if (($script:BlWhy -join '|') -cne "calibration : $p3") { "cause « $($script:BlWhy -join '|') »" }
    Reset-Bl @{ 1 = @{ Cut = 1; Last = $eP } }; $script:Cal = @{ Mode = 'full'; PassesDone = 0 }; $null = New-ProgPlan @($eOne, $eOne); $script:Chain.Enqueue({ Start-Gw $eOne }); Start-Gw $eOne; Wait-BlEnd; Get-WpBad 'deuxieme' '' 2; if (($script:BlWhy -join '|') -cne 'calibration : commande gw incomplète (disquette protégée en écriture ou absente, lecteur en défaut ?)') { "cause, deuxieme « $($script:BlWhy -join '|') »" }
}
Invoke-WpCase 'W8' 'temoin : premier effacement bloque, relance puis refuse : ancien texte' { Start-BlErase $eOne @{ 0 = @{ K = 1 }; 1 = @{ Cut = 1; Last = $eP } }; Wait-BlEnd; Get-WpBad 'relance' '' 2 }
Invoke-WpCase 'W9' 'port perdu au premier effacement (rien de fait), relance puis refuse : rien d efface' { Start-BlErase $eOne @{ 0 = @{ Port = $true }; 1 = @{ Cut = 1; Last = $eP } }; Wait-BlEnd; $l = @($script:FkLog | Where-Object { "$_".Contains($pN) }); if ($script:BlCmds.Count -ne 2 -or $l.Count -ne 1 -or $l[0] -cne $p1 -or (Get-LogCount 'La piste ')) { "$($script:BlCmds.Count) commandes, « $($script:FkLog -join ' / ') »" } }
Invoke-WpCase 'W10' 'restauration : verifier que ce n est pas l original ; sur l original, choisi : son contenu ; aucune piste a retablir ; cause exacte' {
    foreach ($o in $false, $true) {
        $n = "original $o"; $r = @{ Stage = 'write'; OnOriginal = $o; Orig = 'C:\x\orig.scp' }
        Reset-Bl @{ 0 = @{ Cut = 1; Last = $eP } }; $script:Restore = $r; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{}; Written = @{} }; $null = New-ProgPlan @(, $eOne); $script:Chain.Enqueue({ }); Start-Gw $eOne; Wait-BlEnd
        Get-WpBad $n $(if ($o) { $p2b } else { $p2 }); if (($script:BlWhy -join '|') -cne "restauration : $p3") { "$n : cause « $($script:BlWhy -join '|') »" }
        $script:Restore = $r; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true }; Written = @{} }; $t = [string](Get-RestoreLostText); $script:GwWrProtFirst = $false; $t2 = [string](Get-RestoreLostText); $script:Restore = $null; $script:EraseLog = $null
        if ($t -or [bool]$t2 -ne $o) { "$n : pistes a retablir « $t » / « $t2 »" }
    }
}
Invoke-WpCase 'W11' 'temoin : refus au nouvel essai d une piste deja ecrite : ancien texte' { Start-WpCmd $wOff @{ 0 = @{ Raw = @($wHd, $wTk, 'T0.0: Writing Track (Verify Failure: Retry #1)', $wP2) } }; Wait-BlEnd; Get-WpBad 'nouvel essai' '' }
Invoke-WpCase 'W12' 'temoin : operation suivante, autre erreur : rien de la disquette protegee' { Start-WpCmd $eOne @{ 0 = @{ Cut = 1; Last = $eP }; 1 = @{ Cut = 1; Last = 'Command Failed: GetFluxStatus: No Index' } }; Wait-BlEnd; $script:FkLog.Clear(); Start-Gw $eOne; Wait-BlEnd; if ($script:GwWrProtFirst -or @($script:FkLog | Where-Object { "$_".Contains($pN) }).Count -or -not (Get-LogCount 'ERREUR : l''effacement a échoué')) { "« $($script:FkLog -join ' / ') »" } }
Invoke-WpCase 'W13' 'anglais : aucun texte francais' {
    $script:Lang = 'en'; $n = 0
    foreach ($r in $null, @{ Stage = 'write'; OnOriginal = $false; Orig = 'x' }, @{ Stage = 'write'; OnOriginal = $true; Orig = 'x' }) { Start-WpCmd $eOne @{ 0 = @{ Cut = 1; Last = $eP } } $r; Wait-BlEnd; $n += @($script:FkLog | Where-Object { "$_" -clike 'ERROR: *write-protected*nothing was erased or written*' }).Count; foreach ($l in @($script:FkLog) + @($script:BlWhy | ForEach-Object { "$_" -replace '^restauration : ', '' })) { if ("$l" -match '[éèêàùçÉ«»]|\b(disquette|rien|piste)\b') { "« $l »" } } }
    $script:Lang = 'fr'; if ($n -ne 3) { "$n texte(s) anglais" }
}
Invoke-WpCase 'W14' 'write --pre-erase refuse a son effacement : rien d efface' { Start-WpCmd $wPre @{ 0 = @{ Raw = @($wHd, 'T0.0: Erasing Track', $eP) } }; Wait-BlEnd; Get-WpBad 'pre-erase' $p1 }
Invoke-WpCase 'W15' 'temoin : write --pre-erase (et son abreviation) refuse a l ecriture, piste deja effacee : ancien texte' { foreach ($a in '--pre-erase', '--pre-') { Start-WpCmd @('write', '--drive=A', $a, '"x.ipf"') @{ 0 = @{ Raw = @($wHd, 'T0.0: Erasing Track', $wTk, $wP2) } }; Wait-BlEnd; Get-WpBad $a '' } }
Invoke-WpCase 'W16' 'temoin : write --pre-erase refuse a l effacement d un nouvel essai : ancien texte' { Start-WpCmd $wPre @{ 0 = @{ Raw = @($wHd, 'T0.0: Erasing Track', $wTk, $eP) } }; Wait-BlEnd; Get-WpBad 'deuxieme effacement' '' }
Invoke-WpCase 'W17' 'temoin : erase --revs=2 refuse, arguments separes ou commande libre : ancien texte' { foreach ($a in @(, @('erase', '--revs=2', '--drive=A')) + @(, @('erase --revs=2 --drive=A'))) { Start-WpCmd ([string[]]$a) @{ 0 = @{ Raw = @('Erasing c=0-79:h=0-1, revs=2', 'T0.0: Erasing Track', $eP) } }; Wait-BlEnd; Get-WpBad "$($a.Count) argument(s)" '' } }
Invoke-WpCase 'W18' 'calibration demandee par une restauration : verifier la disquette, cause exacte' { Start-WpCmd $eOne @{ 0 = @{ Cut = 1; Last = $eP } } @{ Stage = 'write'; OnOriginal = $true; Orig = 'x' } @{ Mode = 'full'; PassesDone = 0 }; Wait-BlEnd; Get-WpBad 'calibration' $p2; if (@($script:BlWhy | Where-Object { -not "$_".EndsWith(" : $p3") }).Count -or -not $script:BlWhy.Count) { "cause « $($script:BlWhy -join '|') »" } }
Invoke-WpCase 'W19' 'Bibliotheque, premiere commande d ecriture refusee : « rien n a ete ecrit »' { Start-BlLibWrite 'o' 'rapide;sans' @{ 0 = @{ Cut = 1; Last = $wP2 } }; if (-not $script:OpOverride.Written) { 'ecriture non reconnue' }; Wait-BlEnd; $script:FkLog.Clear(); Exit-OpOverride; if (-not ([string]$script:FkLog[0]).StartsWith("Bibliothèque : rien n'a été écrit. ") -or -not ([string]$script:WTabNotice).StartsWith("Bibliothèque : rien n'a été écrit. ")) { "« $($script:FkLog[0]) » / « $($script:WTabNotice) »" } }
Invoke-WpCase 'W20' 'temoin : calibration reprise (une passe faite) : ancien texte' { Start-WpCmd $eOne @{ 0 = @{ Cut = 1; Last = $eP } } $null @{ Mode = 'full'; PassesDone = 1 }; Wait-BlEnd; Get-WpBad 'reprise' '' }
Invoke-WpCase 'W21' 'temoin : ecriture sans erreur : rien' { Start-BlWrite 'o' 'rapide;seule' $null; Wait-BlEnd; if ($script:GwWrProtFirst -or @($script:FkLog | Where-Object { "$_" -match 'protégée en écriture|^ERREUR' }).Count -or $script:BlEnd -cne 'repos') { "« $($script:FkLog -join ' / ') »" } }
Invoke-WpCase 'W22' 'temoin : ligne de refus lue, puis « Arreter » : une fin, jamais deux textes contraires, gw encore la ou deja parti' {
    foreach ($gone in $false, $true) { foreach ($rg in 'n=8', 'rapide;sans') {
        $er = ($rg -ceq 'n=8'); $raw = $(if ($er) { @('Erasing c=71:h=1, revs=1', 'T71.1: Erasing Track', $eP, 'fin') } else { @($wHd, $wTk, $wP2, 'fin') })
        Start-BlWrite 'k' $rg @{ 0 = @{ Raw = $raw; K = 2 } }; Step-Bl; if (-not $script:GwProc) { "$rg : deja finie" }; if ($gone) { $script:BlProcs[0].Gone = $true; $script:BlProcs[0].ExitCode = 0 }
        Invoke-BlStop; for ($i = 0; $i -lt 20; $i++) { Step-Bl }
        $n1 = @($script:FkLog | Where-Object { "$_".Contains($pN) }).Count; $n2 = @($script:FkLog | Where-Object { "$_" -match 'peut-être été effacée|sont vierges|Réécrivez l''image' }).Count
        if ((Get-LogCount '<<< ') -ne 1 -or ($n1 -and $n2) -or $script:GwProc -or $btnStop.Enabled) { "$rg, parti $gone : $(Get-LogCount '<<< ') fin(s), $n1 / $n2, « $($script:FkLog -join ' / ') »" }
    } }
}
Invoke-WpCase 'W24' 'Bibliotheque, avis de fin donne au repos avant la fin de la barre (ordre du minuteur) : ecriture en echec dite, sans et avec controle ; aucun gw write demarre : rien d ecrit ; ecriture finie, relecture interrompue : texte d avant' {
    $ko = "Bibliothèque : l'écriture a échoué, elle est à refaire. "; $fi = 'Bibliothèque : opération terminée. '; $no = "Bibliothèque : rien n'a été écrit. "
    foreach ($rg in 'rapide;sans;seule', 'rapide;sans', 'rapide;seule', 'n=8;seule', 'n=8') {
        # Rang des commandes d ecriture de ce mode
        Start-BlWrite 'o' $rg $null; Wait-BlEnd; $iw = @(for ($i = 0; $i -lt $script:BlCmds.Count; $i++) { if ($script:BlCmds[$i].StartsWith('write')) { $i } }); if (-not $iw.Count) { "$rg : aucune ecriture"; continue }
        $cs = @(@{ N = 'finie'; P = $null; T = $fi }, @{ N = 'code 1'; P = @{ $iw[0] = @{ Cut = 30; Code = 1 } }; T = $ko }, @{ N = 'code 0 incomplete'; P = @{ $iw[-1] = @{ Cut = 30; Last = 'Command Failed: WriteFlux: No Index' } }; T = $ko },
                @{ N = 'derniere commande, code 1, toutes les pistes annoncees'; P = @{ $iw[-1] = @{ Code = 1 } }; T = $ko }, @{ N = 'port perdu deux fois'; P = @{ $iw[-1] = @{ Port = $true }; ($iw[-1] + 1) = @{ Port = $true } }; T = $ko })
        # gw non lance : une premiere tete est deja ecrite en ecriture lente, rien ne l est en rapide
        if ($iw[-1] -gt 0) { $cs += @{ N = 'gw non lance'; P = @{ $iw[-1] = @{ Fail = $true } }; T = $(if ($iw.Count -gt 1) { $ko } else { $no }) }; $cs += @{ N = 'premier effacement en echec'; P = @{ 0 = @{ Cut = 30; Code = 1 } }; T = $no } }
        foreach ($c in $cs) { foreach ($late in $false, $true) {
            Start-BlLibWrite 'o' $rg $c.P; if (-not $script:WriteProg) { "$rg, $($c.N) : barre absente" }
            # $late faux : ordre du minuteur (600) : vraie Update-OpOverride juste avant Update-WriteProgress ; vrai : barre deja retiree
            $script:BlBar = ''; $upW = ${function:Update-WriteProgress}; $script:BlUpW = $upW; if (-not $late) { ${function:script:Update-WriteProgress} = { if ($script:OpOverride) { $b0 = [string][bool]$script:WriteProg; Update-OpOverride $true; if (-not $script:OpOverride) { $script:BlBar = $b0 } }; & $script:BlUpW } }
            try {
                Wait-BlEnd
                if ($script:BlEnd -ceq 'controle') {
                    if ($c.T -cne $fi) { "$rg, $($c.N) : controle commence" }
                    $script:GwProc.Gone = $true; $script:GwProc.ExitCode = 1; for ($i = 0; $i -lt 5; $i++) { Step-Bl }      # relecture interrompue, sans bilan
                }
            } finally { ${function:script:Update-WriteProgress} = $upW }
            if (-not $late -and ($script:OpOverride -or $script:BlBar -cne 'True')) { "$rg, $($c.N) : avis donne sans la barre « $($script:BlBar) »" }
            if ($late) { if ($script:WriteProg) { "$rg, $($c.N) : barre encore la" }; Exit-OpOverride }
            $j = [string]@($script:FkLog | Where-Object { "$_".StartsWith('Bibliothèque') })[-1]; $n = [string]$script:WTabNotice
            if (-not $j.StartsWith($c.T) -or -not $n.StartsWith($(if ($c.T -ceq $fi) { 'Bibliothèque terminée : ' } else { $c.T }))) { "$rg, $($c.N), barre retiree $late : « $j » / « $n »" }
        } }
    }
}
Invoke-WpCase 'W25' 'Bibliotheque, image SCP ecrite par la copie que Studio prepare : finie, en echec ou disquette protegee : avis et issue vrais ; reglages gardes pour l onglet comme avant' {
    # Invoke-FluxWritePrep simulee : memes resultats que la vraie (logic-fichier-ecrit, F13) : chemin rendu, FluxWrite.Src et Path
    $im['s'] = Join-Path $img 'flux.scp'; [System.IO.File]::WriteAllBytes($im['s'], (New-Object byte[] 4096)); $fp = ${function:Invoke-FluxWritePrep}
    ${function:script:Invoke-FluxWritePrep} = { param($i, $f, $o, $u) $script:WriteSplice = @{}; $p = Join-Path $script:TempDir 'flux - écriture.scp'; $script:FluxWrite = @{ Src = [string]$i; Path = $p; Splice = $true; Points = @('0.0'); Zeroed = @(); Regular = $false; Reg = @(); NoFollow = @(); Raw = @(); Prec = $false; Win = $null }; return $p }
    try {
        foreach ($rg in 'rapide;seule', 'rapide;sans;seule') {
            Start-BlWrite 's' $rg $null; Wait-BlEnd; $iw = @(for ($i = 0; $i -lt $script:BlCmds.Count; $i++) { if ($script:BlCmds[$i].StartsWith('write')) { $i } })
            if ($iw.Count -ne 1 -or -not $script:BlCmds[$iw[0]].Contains('flux - écriture.scp')) { "$rg : $($script:BlCmds -join ' / ')"; continue }
            # Protegee, refusee a l ecriture : la commande (--pre-erase) a pu effacer sa piste avant, ou rien n est touche
            $pre = ($iw[0] -gt 0 -or $script:BlCmds[0].Contains('--pre-erase')); if ($pre -ne ($rg -ceq 'rapide;seule')) { "$rg : effacement $pre" }
            $cs = @(@{ N = 'finie'; P = $null; T = 'Bibliothèque : opération terminée. ' }, @{ N = 'en echec'; P = @{ $iw[0] = @{ Cut = 30; Code = 1 } }; T = "Bibliothèque : l'écriture a échoué, elle est à refaire. " }, @{ N = 'protegee'; P = @{ $iw[0] = @{ Cut = 1; Last = $wP2 } }; T = $(if ($pre) { "Bibliothèque : l'écriture a échoué, elle est à refaire. " } else { "Bibliothèque : rien n'a été écrit. " }) })
            foreach ($c in $cs) {
                Start-BlLibWrite 's' $rg $c.P; Wait-BlEnd; $script:WrTabKeep = @{ Own = $null; Set = $null }; if ($script:OpOverride) { Exit-OpOverride }
                $j = [string]@($script:FkLog | Where-Object { "$_".StartsWith('Bibliothèque') })[-1]; $k = $script:WrTabKeep; $script:WrTabKeep = $null
                if (-not $j.StartsWith($c.T) -or -not $script:LibOpLast.Written -or -not $k -or -not $k.Hold) { "$rg, $($c.N) : « $j », ecrite $($script:LibOpLast.Written), reglages gardes $([bool]$k)" }
            }
        }
    } finally { ${function:script:Invoke-FluxWritePrep} = $fp; $script:FluxWrite = $null; $script:WriteSplice = $null }
}
Invoke-WpCase 'W26' 'commandes reconnues : image, copie preparee de cette image, flux de la table par motif ; jamais celles d une autre image, de la calibration, d un effacement ou d une lecture ; gw non lance : seule la marque de cette commande est retiree' {
    $f = 'C:\x\a.scp'; $d = 'C:\t\a - écriture.scp'; $m = 'C:\t\motif-ecrit.scp'
    foreach ($c in @(@('write', $f, $f, 'Written'), @('write', $d, $f, 'Prep'), @('write', $m, $f, 'Prep'), @('write', $d, 'C:\x\b.scp', ''), @('write', 'C:\t\calib.scp', $f, ''), @('erase', $d, $f, ''), @('read', $f, $f, ''))) {
        $script:OpOverride = @{ Kind = 'library'; Written = $false; KeepImg = @{ File = $f } }; $script:FluxWrite = @{ Src = $c[2]; Path = $d }; $script:PatternPlan = @{ File = $m }
        $g = [string](Set-LibImageWritten ([string[]]@($c[0], '--drive=A', "`"$($c[1])`""))); $o = $script:OpOverride
        if ($g -cne $c[3] -or [bool]$o.Written -ne ($c[3] -ceq 'Written') -or [bool]$o.Prep -ne ($c[3] -ceq 'Prep')) { "$($c[0]) $($c[1]), copie de $($c[2]) : « $g »" }
    }
    # Copie preparee, gw non lance : rien d ecrit
    Reset-Bl @{ 0 = @{ Fail = $true } }; $script:FluxWrite = @{ Src = $f; Path = $d }; $script:PatternPlan = $null; $script:OpOverride = @{ Kind = 'library'; Written = $false; KeepImg = @{ File = $f } }
    Start-Gw ([string[]]@('write', '--drive=A', "`"$d`"")); if ($script:OpOverride.Written -or $script:OpOverride.Prep -or -not $script:OpOverride.ContainsKey('Prep')) { "copie, lancement refuse : $($script:OpOverride.Written), $($script:OpOverride.Prep)" }
    # Une commande du flux prepare finie, puis l image elle-meme, gw non lance : quelque chose est ecrit
    Reset-Bl @{ 0 = @{ Fail = $true } }; $script:FluxWrite = $null; $script:PatternPlan = $null; $script:OpOverride = @{ Kind = 'library'; Written = $false; Prep = $true; KeepImg = @{ File = $f } }
    Start-Gw ([string[]]@('write', '--drive=A', "`"$f`"")); if ($script:OpOverride.Written -or -not $script:OpOverride.Prep) { "apres un lancement refuse : $($script:OpOverride.Written), $($script:OpOverride.Prep)" }
    $script:OpOverride = $null; $script:FluxWrite = $null; $script:PatternPlan = $null
}
Invoke-WpCase 'W23' 'commande suivante : etat remis a zero' { Reset-Bl $null; $script:GwWrProtFirst = $true; Start-Gw ([string[]]@('read', '--drive=A', '"x.scp"')); if ($script:GwWrProtFirst) { 'reste vrai apres une lecture lancee' }; $script:GwWrProtFirst = $false }
Reset-Bl $null; ${function:Save-Config} = $scW

# --- S (12.16) : silence de gw : plus long silence au journal, avis de 90 secondes d apres ce que gw fait
$sWr = [string[]]@('write', '--drive=A', '--tracks=c=0-3:h=0-1', '"x.ipf"'); $sR = [string[]]@('read', '--drive=A', '--revs=3', '--tracks=c=0-3:h=0-1', '"x.scp"')
$sFx = '(Flux: 199.9ms period, 199.9 ms total, Terminate at index)'
$sRl = [string[]](@('Reading c=0-3:h=0-1 revs=3') + @(foreach ($c in 0..3) { foreach ($h in 0, 1) { "T$c.${h}: Raw Flux (1 flux in 1 ms)" } }))
$tQ1 = 'Plus long silence de gw pendant cette commande : {0} s, après la ligne « {1} ».'; $tQ0 = 'Plus long silence de gw pendant cette commande : {0} s, avant sa première ligne.'
$tNr1 = 'gw n''a rien affiché depuis {0} s (dernière ligne reçue : « {1} »). Si rien ne vient, Studio arrêtera cette lecture après {2} s de silence.'
$tNs = 'gw n''a rien affiché depuis {0} s. Toutes les pistes ont été vues : gw finit la dernière ou enregistre l''image. Ne l''arrêtez pas, la lecture serait perdue. Si rien ne change après plusieurs minutes, cliquez sur « Arrêter » : la lecture sera à refaire.'
$tNh = 'gw n''a rien affiché depuis {0} s : gw finit une lecture de préchauffage. Si rien ne change après plusieurs minutes, cliquez sur « Arrêter » : l''opération sera annulée.'
$tNw = 'gw n''a rien affiché depuis {0} s pendant l''écriture de la piste {1} : il est peut-être bloqué. Studio n''arrête pas une écriture de lui-même. Si rien ne bouge, cliquez sur « Arrêter »'
$tNl = 'gw n''a rien affiché depuis {0} s (dernière ligne reçue : « {1} »). La commande continue ; si rien ne bouge, cliquez sur « Arrêter » puis relancez l''opération.'
$tNa = @{ prep = 'gw n''a rien affiché depuis 90 s et n''a annoncé aucune piste de cette écriture : il prépare peut-être l''image, ce qui peut être long. Cette commande n''a encore rien écrit. Attendez ; si rien ne change après plusieurs minutes, cliquez sur « Arrêter ».'
          start = 'gw n''a rien affiché depuis 90 s : l''écriture est annoncée, mais la première piste n''est pas commencée. Si rien ne bouge, cliquez sur « Arrêter ».'
          done = 'gw n''a rien affiché depuis 90 s, mais son bilan est reçu : l''écriture est finie et gw se ferme. Si rien ne change, cliquez sur « Arrêter ».' }
function Step-BlN([int]$n) { for ($i = 0; $i -lt $n; $i++) { Step-Bl } }
function Start-BlCmd([string[]]$a, $b0, [switch]$Soft, $cal, $warm, $rst) {
    # Une commande jusqu a sa premiere ligne ou a son silence : ce passage pose le repere, les suivants comptent 200 ms chacun
    Reset-Bl @{ 0 = $b0 }; $script:Cal = $cal; $script:WriteWarm = $warm; $script:Restore = $rst; $null = New-ProgPlan @(, $a)
    if ($Soft) { Start-Gw $a -Soft } else { Start-Gw $a }; Step-Bl
}
function Stop-BlSilence([int]$pos = -1) { $script:BlProcs[0].Stop = $pos; Step-Bl }      # gw reprend, jusqu a la ligne $pos (-1 : jusqu a sa fin)
function Get-BlSay { return @($script:FkLog | Where-Object { "$_".StartsWith('gw n''a rien affiché') }) }
function Get-BlLong { return @($script:FkLog | Where-Object { "$_".StartsWith('Plus long silence') }) }
function Get-BlSayBad([string]$n, [string]$text, [string]$bar, [string]$icon) {
    # Un seul avis, texte exact, barre d etat et icone, gw jamais arrete, aucune autre commande
    $l = @(Get-BlSay); if ($l.Count -ne 1 -or $l[0] -cne $text) { "$n : $($l.Count) avis, « $($l -join ' / ') »" }
    if ($stOp.Text -cne $bar -or -not [object]::ReferenceEquals($stOp.Image, $script:StIcons[$icon])) { "$n : barre « $($stOp.Text) »" }
    if ($script:BlProcs[0].Kills -or $script:GwHang -or $script:BlCmds.Count -ne 1 -or $script:BlMsg.Count) { "$n : $($script:BlProcs[0].Kills) arret(s), $($script:BlCmds.Count) commandes, $($script:BlMsg.Count) fenetre(s)" }
}
Invoke-WpCase 'S1' 'plus long silence dit apres la fin de la commande, au-dela de 20 s ; 20 s exactement : rien' {
    $l3 = "T1.0: Writing Track $sFx"
    foreach ($c in @(@(125, 25), @(101, 20), @(100, 0), @(95, 0))) {
        Start-BlCmd $sWr @{ K = 3 }; Step-BlN $c[0]; if (@(Get-BlLong).Count) { "$($c[0]) passages : dit avant la fin" }; Stop-BlSilence; $l = @(Get-BlLong)
        if ($script:GwProc) { "$($c[0]) passages : commande non finie" }
        if ($l.Count -ne [int]($c[1] -gt 0) -or ($c[1] -and $l[0] -cne ($tQ1 -f $c[1], $l3))) { "$($c[0]) passages : « $($l -join ' / ') »" }
        if ($c[1] -and $l.Count) { $i = $script:FkLog.IndexOf($l[0]); if (-not ([string]$script:FkLog[$i - 1]).StartsWith('<<< ')) { 'pas juste apres « <<< »' } }
    }
    # Commande saine juste apres un silence de 25 s : la mesure repart de zero
    Start-BlCmd $sWr @{ K = 3 }; Step-BlN 125; Stop-BlSilence; if (@(Get-BlLong).Count -ne 1) { 'avant la commande saine' }; $script:FkLog.Clear()
    Start-Gw $sWr; Step-BlN 20; if (@(Get-BlLong).Count -or $script:GwProc) { 'commande saine suivante' }
    # Deux silences : le plus long, avec sa ligne
    Start-BlCmd $sWr @{ K = 1 }; Step-BlN 150; Stop-BlSilence 5; Step-BlN 110; Stop-BlSilence; $l = @(Get-BlLong); if ($l.Count -ne 1 -or $l[0] -cne ($tQ1 -f 30, "T0.0: Writing Track $sFx")) { "deux silences : « $($l -join ' / ') »" }
    Start-BlCmd $sWr @{ K = -1 }; Step-BlN 150; Stop-BlSilence; $l = @(Get-BlLong); if ($l.Count -ne 1 -or $l[0] -cne ($tQ0 -f 30)) { "avant toute ligne : « $($l -join ' / ') »" }
    $x = 'T0.0: Writing Track ' + ('x' * 180); Start-BlCmd $sWr @{ Raw = @('Writing c=0-3:h=0-1', $x, 'All tracks verified'); K = 1 }; Step-BlN 125; Stop-BlSilence; $l = @(Get-BlLong); if ($l.Count -ne 1 -or $l[0] -cne ($tQ1 -f 25, ($x.Substring(0, 117) + '...'))) { "ligne longue : « $($l -join ' / ') »" }
    Start-BlCmd $sWr @{ K = 3 }; Step-BlN 125; Invoke-BlStop; Step-BlN 5; $l = @(Get-BlLong); if ($l.Count -ne 1 -or $l[0] -cne ($tQ1 -f 25, $l3)) { "Arreter : « $($l -join ' / ') »" }
    if ([int]$script:GwQuietLogSec -ne 20) { 'constante' }
}
Invoke-WpCase 'S2' 'temoin : veille de 2 h, puis suite normale ; detection des lecteurs, meme arretee par « Arreter » : rien' {
    Start-BlCmd $sWr @{ K = 3 }; Step-Bl 7200000; Stop-BlSilence; if (@(Get-BlLong).Count -or $script:GwProc) { "veille : « $(@(Get-BlLong) -join ' / ') »" }
    function Complete-DriveProbe($c) { $script:Detect = $null }
    Reset-Bl @{ 0 = @{ K = -1 } }; $script:Detect = @{ Queue = $null }; Start-Gw ([string[]]@('rpm', '--drive=A')); Step-BlN 700; Stop-BlSilence; $script:Detect = $null; if (@(Get-BlLong).Count -or @(Get-BlSay).Count -or $script:GwProc) { 'detection' }
    # « Arreter » oublie la detection avant que le minuteur ne traite la fin de gw
    Reset-Bl @{ 0 = @{ K = -1 } }; $script:Detect = @{ Queue = $null }; Start-Gw ([string[]]@('rpm', '--drive=A')); Step-BlN 125; Invoke-BlStop; Step-BlN 5; if (@(Get-BlLong).Count -or $script:GwProc -or $script:Detect) { "detection arretee : « $(@(Get-BlLong) -join ' / ') »" }
}
Invoke-WpCase 'S3' 'temoin : commande arretee par le surveillant (trois fois ; gw impossible a arreter pendant 60 s) : rien de plus' {
    Start-BlErase $eOne @{ 0 = @{ K = 1 }; 1 = @{ K = 1 }; 2 = @{ K = 1 } }; [void](Wait-Bl { $script:BlMsg.Count } 2000); if (@(Get-BlLong).Count -or $script:BlCmds.Count -ne 3) { "trois blocages : « $(@(Get-BlLong) -join ' / ') »" }
    Start-BlErase $eOne @{ 0 = @{ K = 1; Kill = 'never' } }; Step-BlN 376; if (-not $script:GwHang.Stuck) { 'gw non bloque' }; $script:BlProcs[0].Gone = $true; $script:BlProcs[0].ExitCode = 1; Step-BlN 5
    if (@(Get-BlLong).Count -or $script:GwProc -or $script:BlMsg.Count -ne 1) { "impossible a arreter : « $(@(Get-BlLong) -join ' / ') »" }
}
Invoke-WpCase 'S12' 'temoin : sept ecritures saines : ni plus long silence, ni avis ; une fois avec le minuteur etendu du harnais' {
    $o = New-Object System.Collections.Generic.List[string]
    foreach ($x in @(@('k', 'n=8'), @('o', 'n=8'), @('o', 'n=1'), @('adf', 'n=8'), @('k', 'n=16'), @('k', 'sans'), @('k', 'rapide'))) {
        $script:Now = [datetime]'2026-01-02T10:00:00'; Start-BlWrite $x[0] $x[1] $null; $script:BlFull = ($x[1] -ceq 'n=1'); Wait-BlEnd
        if (@(Get-BlLong).Count -or @(Get-BlSay).Count) { "$($x -join ' ') : « $(@(Get-BlLong) + @(Get-BlSay) -join ' / ') »" }
        $o.Add("=== $($x -join ' ') : $($script:BlEnd)"); foreach ($c in $script:BlCmds) { $o.Add("$(ConvertTo-TmText $c)") }; foreach ($l in $script:FkLog) { $o.Add("$(ConvertTo-TmText $l)") }
    }
    [System.IO.File]::WriteAllLines((Join-Path $here 'journal-ecritures-saines.txt'), $o, $utf8b)      # a comparer a la main avec une autre version
}
Invoke-WpCase 'S4' 'regle seule : chaque ligne de la table, a 89,9 s et 90 s ; seuils d une lecture ; piste de la derniere ligne' {
    if (-not (Get-Command Get-GwHangRule -ErrorAction SilentlyContinue)) { 'fonction absente'; return }
    $tr = "T2.1: Writing Track $sFx"
    foreach ($c in @(@('lecture, aucune piste', $sR, 0, 8, '', $false, 'log'), @('lecture, total inconnu', $sR, 1, 0, 'T0.0: x', $false, 'log'), @('lecture entre deux pistes', $sR, 1, 8, 'T0.0: x', $false, 'read'), @('lecture, toutes vues', $sR, 8, 8, 'T3.1: x', $false, 'save'),
                     @('une seule piste, avant', $sR, 0, 1, 'Reading c=3:h=0 revs=3', $false, 'log'), @('une seule piste, vue', $sR, 1, 1, 'T3.0: x', $false, 'save'), @('lecture, aide', @('read', '--help'), 1, 8, 'T0.0: x', $false, 'log'),
                     @('ecriture, rien', $sWr, 0, 0, '', $false, 'prep'), @('ecriture annoncee', $sWr, 0, 8, 'Writing c=0-3:h=0-1', $false, 'start'), @('ecriture d une piste', $sWr, 3, 8, $tr, $false, 'write'), @('ecriture, ligne sans piste', $sWr, 3, 8, 'autre ligne', $false, 'log'),
                     @('ecriture, bilan', $sWr, 8, 8, 'No tracks verified', $true, 'done'), @('ecriture, aide', @('write', '--help'), 0, 0, '', $false, 'log'), @('effacement', $eOne, 3, 8, 'T1.0: Erasing Track', $false, 'log'), @('effacement --revs', @('erase', '--revs=2'), 3, 8, 'T1.0: Erasing Track', $false, 'log'),
                     @('un seul argument', @('read --drive=0 "x.scp"'), 1, 8, 'T0.0: x', $false, 'log'), @('casse', @('Read', '--drive=0'), 1, 8, 'T0.0: x', $false, 'log'), @('convert', @('convert', '"a"', '"b"'), 1, 8, 'T0.0: x', $false, 'log'), @('rpm', @('rpm', '--drive=0'), 0, 0, '', $false, 'log'),
                     @('help', @('help', 'read'), 0, 0, '', $false, 'log'), @('info', @('info', '--device=x'), 0, 0, '', $false, 'log'), @('seek', @('seek', '--drive=0', '10'), 0, 0, '', $false, 'log'), @('delays', @('delays', '--step=5000'), 0, 0, '', $false, 'log'),
                     @('reset', @('reset', '--device=x'), 0, 0, '', $false, 'log'), @('pin', @('pin', 'get', '2'), 0, 0, '', $false, 'log'), @('bandwidth', @('bandwidth', '--device=x'), 0, 0, '', $false, 'log'),
                     @('clean', @('clean', '--drive=0'), 0, 0, '', $false, ''), @('update', @('update'), 0, 0, '', $false, ''), @('update, options', @('update --bootloader'), 0, 0, '', $false, ''), @('--time clean', @('--time clean'), 0, 0, '', $false, ''), @('fichier clean', @('read', 'clean.scp'), 0, 0, '', $false, 'log'), @('aucun argument', @(), 0, 0, '', $false, 'log'))) {
        $r = Get-GwHangRule ([string[]]$c[1]) $c[2] $c[3] 89900.0 $c[4] $c[5]; if ($r.Notice -cne '') { "$($c[0]), 89,9 s : $($r.Notice)" }
        $r = Get-GwHangRule ([string[]]$c[1]) $c[2] $c[3] 90000.0 $c[4] $c[5]; if ($r.Notice -cne $c[6]) { "$($c[0]), 90 s : « $($r.Notice) »" }
        $s = (Get-GwHangRule ([string[]]$c[1]) $c[2] $c[3] 600000.0 $c[4] $c[5]).Stop; if ($s -ne ($c[6] -ceq 'read' -or $c[0] -ceq 'effacement')) { "$($c[0]), 10 min : arret $s" }
    }
    foreach ($c in @(@('--revs=1', 121500.0), @('--revs=2', 123000.0), @('--revs=3', 124500.0), @('--revs=5', 127500.0), @('--revs=30', 165000.0), @('', 124500.0))) {
        $a = [string[]]@(@('read', '--drive=0', $c[0], '"x.scp"') | Where-Object { $_ }); $r0 = Get-GwHangRule $a 1 8 ($c[1] - 100) 'T1.0 <- Drive 2.0: Raw Flux' $false; $r = Get-GwHangRule $a 7 8 $c[1] 'T1.0 <- Drive 2.0: Raw Flux' $false
        if ($r0.Stop -or -not $r.Stop -or $r.Sec * 1000 -ne $c[1] -or $r.Max -ne 0 -or $r.Track -cne '1.0' -or $r.Verb -cne 'read') { "« $($c[0]) » : $($r0.Stop), $($r.Stop), $($r.Sec) s, $($r.Max), piste $($r.Track)" }
    }
}
Invoke-WpCase 'S11' 'effacement : arret decide aux memes conditions qu avant la regle, pour toutes les commandes sauf une lecture' {
    if (-not (Get-Command Get-GwHangRule -ErrorAction SilentlyContinue)) { 'fonction absente'; return }
    $n = 0
    foreach ($a in @(, $eOne) + @(, @('erase', '--drive=0')) + @(, @('erase', '--drive=0', '--revs=2')) + @(, @('erase', '--drive=0', '--revs', '2')) + @(, @('Erase', '--drive=0')) + @(, @('erase --drive=0 --hfreq')) + @(, @('erase --drive=0', '')) + @(, @('erase', '--drive=0', '--fake-index=300rpm')) + @(, @('write', '--pre-erase', '"x"')) + @(, @('clean', '--drive=0')) + @(, @('update')) + @(, @('convert', 'a', 'b'))) {
        foreach ($l in '', 'Erasing c=0-79:h=0-1, revs=1', 'T0.0: Erasing Track', 'T40.1: Erasing Track', 'T1.0 -> Drive 2.0: Erasing Track', 'T0.0: Raw Flux', 'Command Failed: Seek: Track 0 not found') { foreach ($ms in 0, 14900, 15000, 30000, 600000) { foreach ($seen in 0, 1, 8) {
            $old = ($a.Count -ge 2 -and [string]$a[0] -ceq 'erase' -and @($a -like '--revs*').Count -eq 0 -and $ms -ge 15000 -and $l -match '^T(\d+)\.(\d+)\b[^:]*: Erasing Track'); $tk = $(if ($old) { "$($Matches[1]).$($Matches[2])" } else { '' })
            $r = Get-GwHangRule ([string[]]$a) $seen 8 $ms $l $false; $n++; if ($r.Stop -ne $old -or ($old -and ($r.Track -cne $tk -or $r.Max -ne 2 -or $r.Sec -ne 15))) { "$($a -join ' ') / $l / $ms : $($r.Stop)" }
        } } }
    }
    if ($n -ne 1260) { "$n cas" }
}
Invoke-WpCase 'S5' 'ecriture muette pendant la piste 2.1 : a 90 s, journal et barre d etat la nomment ; une fois, jamais arretee ; barre retablie a la ligne suivante' {
    $bw = 'Piste 2.1 : gw ne répond pas. Si rien ne bouge, cliquez sur « Arrêter »'
    Start-BlWrite 'o' 'rapide;sans;seule' @{ 0 = @{ K = 6 } }; if (-not $script:BlCmds[0].StartsWith('write')) { $script:BlCmds[0] }; Step-Bl; $run = [string]$stOp.Text; Step-BlN 450
    if (@(Get-BlSay).Count -or $stOp.Text -cne $run) { 'dit avant 90 s' }; Step-Bl; $w = ($tNw -f 90, '2.1') + ', puis relancez l''opération.'; Get-BlSayBad 'a 90 s' $w $bw 'err'
    Step-BlN 3000; Get-BlSayBad '10 min' $w $bw 'err'; Stop-BlSilence 8
    if ($run -cne 'Écriture en cours...' -or $stOp.Text -cne $run -or -not [object]::ReferenceEquals($stOp.Image, $script:StIcons.run)) { "ligne suivante : « $($stOp.Text) »" }
    Stop-BlSilence; Step-BlN 20; if ($script:GwProc -or -not ([string]$stOp.Text).StartsWith('Écriture terminé(e)')) { "fin : « $($stOp.Text) »" }
    # Disquette d origine en partie effacee : sans « relancez »
    Reset-Bl @{ 0 = @{ K = 6 } }; $script:Restore = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true; '3.1' = $true }; Written = @{} }; Start-Gw $sWr; Step-BlN 452
    Get-BlSayBad 'original' (($tNw -f 90, '2.1') + '.') $bw 'err'; $script:Restore = $null; $script:EraseLog = $null
}
Invoke-WpCase 'S6' 'ecriture sans aucune ligne, annoncee seulement, ou bilan recu : texte propre au journal seul, jamais arretee' {
    foreach ($c in @(@('prep', @{ K = -1 }), @('start', @{ Ann = $true }), @('done', @{ K = 9 }))) { Start-BlCmd $sWr $c[1]; $run = [string]$stOp.Text; Step-BlN 450; if (@(Get-BlSay).Count) { "$($c[0]) : dit avant 90 s" }; Step-BlN 2550; Get-BlSayBad $c[0] $tNa[$c[0]] $run 'run'; if (-not $run) { "$($c[0]) : barre vide" } }
}
Invoke-WpCase 'S7' 'lecture, toutes les pistes vues : attendre, jamais arretee ; nouveaux essais de la derniere piste ; prechauffage : texte propre' {
    $bs = 'gw finit la lecture et enregistre l''image : attendez'; $bh = 'gw finit une lecture de préchauffage : attendez'
    Start-BlCmd $sR @{ Raw = $sRl; K = 8 }; Step-BlN 3000; Get-BlSayBad 'toutes vues' ($tNs -f 90) $bs 'run'
    Start-BlCmd $sR @{ Raw = ($sRl + @('T3.1: Raw Flux (1 flux in 1 ms) (Retry #1.1)')); K = 9 }; Step-BlN 3000; Get-BlSayBad 'nouveaux essais' ($tNs -f 90) $bs 'run'; Stop-BlSilence; if ($script:GwProc -or $script:BlProcs[0].ExitCode) { 'fin de la lecture' }
    Start-BlCmd $sR @{ Raw = $sRl; K = 8 } -Soft -warm @{ T0 = 1 }; $run = [string]$stOp.Text; Step-BlN 3000; Get-BlSayBad 'prechauffage, ecriture' ($tNh -f 90) $bh 'run'
    Start-BlCmd $sR @{ Raw = ($sRl + @('T3.1: Raw Flux (1 flux in 1 ms) (Retry #1.1)', 'fin')); K = 8 } -cal @{ Mode = 'full'; Stage = 'warmup' }; Step-BlN 3000; Get-BlSayBad 'prechauffage, calibration' ($tNh -f 90) $bh 'run'
    Stop-BlSilence 10; if ($stOp.Text -cne 'Préchauffage en cours...' -or $run -cne $stOp.Text) { "ligne suivante : « $($stOp.Text) »" }; $script:Cal = $null; $script:WriteWarm = $null
}
Invoke-WpCase 'S8' 'veille de 2 h pendant une ecriture : aucun avis ; puis 90 s de passages : un avis' {
    Start-BlCmd $sWr @{ K = 6 }; Step-Bl 7200000; Step-BlN 445; if (@(Get-BlSay).Count) { "apres la veille : « $(@(Get-BlSay) -join ' / ') »" }; Step-Bl; $l = @(Get-BlSay); if ($l.Count -ne 1 -or $l[0] -cne (($tNw -f 90, '2.1') + ', puis relancez l''opération.')) { "ensuite : « $($l -join ' / ') »" }
}
Invoke-WpCase 'S9' 'temoin : silence de 95 s, puis une ligne : aucun second avis ; nouveau silence : un autre' {
    Start-BlCmd $sWr @{ K = 3 }; Step-BlN 475; if (@(Get-BlSay).Count -ne 1) { 'premier silence' }; Stop-BlSilence 5; Step-BlN 5; if (@(Get-BlSay).Count -ne 1) { 'second avis a tort' }; Step-BlN 475; if (@(Get-BlSay).Count -ne 2) { 'nouveau silence' }
}
Invoke-WpCase 'S13' 'lecture d une seule piste, muette avant puis apres sa ligne : un avis par silence, jamais arretee' {
    Start-BlCmd ([string[]]@('read', '--drive=A', '--revs=3', '--tracks=c=3:h=0', '"x.scp"')) @{ Raw = @('Reading c=3:h=0 revs=3', 'T3.0: Raw Flux (1 flux in 1 ms)'); Ann = $true }; $run = [string]$stOp.Text; Step-BlN 1500; Get-BlSayBad 'avant' ($tNl -f 90, 'Reading c=3:h=0 revs=3') $run 'run'
    Stop-BlSilence 2; $script:FkLog.Clear(); Step-BlN 1500; Get-BlSayBad 'apres' ($tNs -f 90) 'gw finit la lecture et enregistre l''image : attendez' 'run'
}
Invoke-WpCase 'S14' 'temoin : « Arreter » au passage ou 90 s est atteint, gw lent a finir : aucun avis apres le clic' {
    foreach ($a in @(, $sWr) + @(, $sR)) { Start-BlCmd $a $(if ($a[0] -ceq 'read') { @{ Raw = $sRl; K = 2; Kill = 'late' } } else { @{ K = 2; Kill = 'late' } }); Step-BlN 450; Invoke-BlStop; $script:FkLog.Clear(); $k = [bool]$script:GwProc; Step-BlN 10; if (@(Get-BlSay).Count -or -not $k -or $script:GwProc -or $script:BlCmds.Count -ne 1 -or $btnStop.Enabled) { "$($a[0]) : « $(@(Get-BlSay) -join ' / ') »" } }
}
Invoke-WpCase 'S15' 'temoin : ecriture dont la derniere ligne n a pas de piste : texte general' {
    Start-BlCmd $sWr @{ Raw = @('Writing c=0-3:h=0-1', "T0.0: Writing Track $sFx", 'autre ligne de gw'); K = 2 }; $run = [string]$stOp.Text; Step-BlN 500; Get-BlSayBad 'sans piste' ($tNl -f 90, 'autre ligne de gw') $run 'run'
}
# A changer expres quand l arret d une lecture bloquee sera realise : elle ne recoit ici que l avis
Invoke-WpCase 'S16' 'lecture muette entre deux pistes, 10 min : avis a 90 s avec son delai, barre d etat ; regle « arret », mais rien n est encore arrete' {
    foreach ($c in @(@('--revs=1', '122'), @('--revs=3', '125'), @('--revs=30', '165'))) {
        $a = [string[]]@('read', '--drive=A', $c[0], '--tracks=c=0-3:h=0-1', '"x.scp"'); Start-BlCmd $a @{ Raw = $sRl; K = 2 }; Step-BlN 3000
        Get-BlSayBad $c[0] ($tNr1 -f 90, 'T0.1: Raw Flux (1 flux in 1 ms)', $c[1]) 'gw ne répond pas : Studio va bientôt arrêter cette lecture' 'err'
        if ($script:GwQuietMs -le 165000) { "$($c[0]) : silence $($script:GwQuietMs)" }; if ((Get-Command Get-GwHangRule -ErrorAction SilentlyContinue) -and -not (Get-GwHangRule $a 2 8 $script:GwQuietMs 'T0.1: Raw Flux' $false).Stop) { "$($c[0]) : regle" }
        Stop-BlSilence; if ($script:GwProc -or @(Get-BlLong).Count -ne 1 -or -not ([string]$stOp.Text).StartsWith('Lecture terminé(e)')) { "$($c[0]) : fin « $($stOp.Text) »" }
    }
}
Invoke-WpCase 'S17' 'anglais : aucun texte francais, tous les {n} remplaces' {
    $script:Lang = 'en'; $o = New-Object System.Collections.Generic.List[string]; $og = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }
    foreach ($c in @(@{ A = $sWr; P = @{ K = 6 } }, @{ A = $sWr; P = @{ K = 6 }; O = $true }, @{ A = $sWr; P = @{ K = -1 } }, @{ A = $sWr; P = @{ Ann = $true } }, @{ A = $sWr; P = @{ K = 9 } }, @{ A = $sR; P = @{ Raw = $sRl; K = 2 } }, @{ A = $sR; P = @{ Raw = $sRl; K = 8 } }, @{ A = $sR; P = @{ Raw = $sRl; K = 8 }; W = @{ T0 = 1 } })) {
        Start-BlCmd $c.A $c.P -warm $c.W -rst $(if ($c.O) { $og }); if ($c.O) { $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '3.1' = $true }; Written = @{} } }
        Step-BlN 460; $o.Add([string]$stOp.Text); $script:Restore = $null; $script:WriteWarm = $null; Stop-BlSilence; $o.AddRange($script:FkLog)
    }
    $script:Lang = 'fr'
    foreach ($l in $o) { if ($l -match '[éèêàùçÉ«»]|\{\d\}|\b(gw ne|piste|pendant|lecture|attendez)\b') { $l } }
    foreach ($k in 'Studio will stop this read after 125 s of silence.', 'saving the image. Do not stop it', 'finishing a warm-up read. If', 'while writing track 2.1: it may be stuck. Studio does not stop a write by itself. If nothing moves, click "Stop", then start the operation again.', 'If nothing moves, click "Stop".', 'has not written anything yet', 'but the first track has not started', 'its summary was received',
                   'gw is not responding: Studio will soon stop this read', 'saving the image: please wait', 'a warm-up read: please wait', 'Track 2.1: gw is not responding.', 'during this command: 92 s, after the line "T2.1:', 'during this command: 92 s, before its first line.') { if (-not @($o | Where-Object { "$_".Contains($k) }).Count) { "absent : $k" } }
}
Invoke-WpCase 'S18' 'textes du silence au journal : couleur courante, en francais et en anglais (ni reussite, ni reserve, ni erreur)' {
    $lc = $script:LogColors; $script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
    try {
        $ks = @($script:I18n.Keys | Where-Object { "$_".StartsWith('gw n''a rien affiché') -or "$_".StartsWith('Plus long silence') }); if ($ks.Count -lt 14) { "$($ks.Count) textes" }
        foreach ($k in $ks) { foreach ($l in @("$k", [string]$script:I18n[$k])) { $x = $l -f '90', '2.1', '125'; $co = [string](Get-LogColor $x); if ($co -cne 'std') { "$co : « $x »" } } }
    } finally { $script:LogColors = $lc }
}
Reset-Bl $null

$t6 = [string]$a600.Extent.Text; $t5 = (Get-BlHandler $a540 '$btnStop.Add_Click({').Extent.Text; $tCl = (Get-BlHandler $a600 '$form.Add_FormClosing({').Extent.Text
$offN = [regex]::Matches($tCl, '\$script:GwPortRetry = \$null; \$script:GwHang = \$null; \$script:GwHangN = 0; \$script:GwHangOff = \[bool\]\$script:GwProc').Count
$f2 = @(($t6.IndexOf('if (Test-GwPortRetry $code) { return }') -gt 0 -and $t6.IndexOf('if (Test-GwHangEnd $code) { return }') -gt $t6.IndexOf('if (Test-GwPortRetry $code) { return }') -and $t6.IndexOf('if (Test-GwHangEnd $code) { return }') -lt $t6.IndexOf('$soft = [bool]$script:GwSoft')),
        ($t6.IndexOf('[void](Test-GwEraseHang (Get-Date))') -gt $t6.IndexOf('Read-GwOutput $false')), ($t5.IndexOf('$script:GwHangOff = [bool]$script:GwProc') -gt 0 -and $t5.IndexOf('$script:GwHangOff') -lt $t5.IndexOf('.Kill($true)')), ($offN -eq 2), ($tCl.IndexOf('$script:GwHangOff') -lt $tCl.IndexOf('.Kill(')))
Chk 'F2' (@($f2 | Where-Object { -not $_ }).Count -eq 0) "fin de gw apres la reprise de port et avant la regle commune, silence apres la lecture, drapeau pose avant chaque Kill : $($f2 -join ', ')"
if ($script:PatternPlan) { Remove-PatternFiles }

"=== bilan logic-gw-blocage : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
