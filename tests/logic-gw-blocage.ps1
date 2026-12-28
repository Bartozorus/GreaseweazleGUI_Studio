param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc4 : surveillant des effacements : gw erase qui ne repond plus, arrete puis relance (Test-GwEraseHang, Test-GwHangEnd,
# Invoke-GwPortRetry, 110 ; minuteur et fermeture, 600 ; bouton « Arreter », 540). 12.16 : lecture qui ne repond plus entre deux
# pistes, arretee sans relance, et rien ne s efface ni ne s ecrit ensuite (series S et R) ; de meme une ecriture muette 120 s pendant une
# piste (series S et Y).
#  A1  seuil : 14,9 s puis 15 s de silence ; une ligne recue remet le compte a zero ; repli Kill() sans argument
#  A2  jamais arretees : read au total de pistes inconnu, write sans piste vue, clean, update, convert, commande libre, --revs, aucune
#      ligne recue, autre derniere ligne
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
#      lecture finie, prechauffage, une seule piste ; anglais. S5, S16 : ecriture muette pendant une piste, lecture muette entre deux
#      pistes : avis, puis arret au delai annonce ; S18 : couleur de ces textes au journal
#  R1 a R7  (12.16) lecture bloquee : delai selon les tours, jamais arretees, horloge, « Arreter » et fermeture, gw impossible a arreter,
#      fini de lui-meme, port perdu
#  R8  prechauffage d une ecriture : ni effacement ni ecriture ensuite ; R9, R21 calibration ; R10 controle ; R11 relecture des pistes en
#      erreur ; R12 assistant d alignement ; R13 restauration ; R14 comparaison
#  R15 a R17, R19  textes, fichier incomplet nomme et jamais supprime, disquette d origine en partie effacee, anglais ; R20 effacement
#      bloque ensuite : ses textes a lui ; R22 analyse d une mesure impossible : relecture des pistes en erreur oubliee
#  R23  prechauffage de l ecriture d une restauration ; R24 restauration, lecture sans etape suivante ; R25 prechauffage d une
#      calibration ; R26 mesure de qualite, continue comprise ; R27 gw non lance, avis d une lecture arretee pas encore montre
#  R38, S19  (12.16) disquette d origine d une restauration deja ecrite, ou calibree : lecture arretee et avis de 90 s sans « relancez » ;
#      R39 calibration rapide suivie d un arret qui n est pas celui d une ecriture : jamais « ecriture terminee »
#  S20 a S23  (12.16) de meme pour un effacement : S20 abandonne apres trois blocages ; S21 sans aucune piste annoncee ; S22 temoins
#      (originale intacte, pistes a retablir, copie, hors restauration) : textes d avant ; S23 anglais ; S24 relance annulee (veille,
#      heure du poste changee) ; S25 port perdu deux fois, effacement en echec ou commande incomplete avec le code 0 ; S26 temoins
#  R18  image de 0 octet refusee avant tout effacement, toute mesure et toute calibration ; R28 effacement bloque trois fois avant une
#      ecriture sans controle : memoire de l ecriture pour le lecteur cible retiree et fichiers de la table par motif supprimes, comme avec un controle
#  R29 a R31  (12.16) de meme apres un effacement en echec sans blocage : code non nul ; code 0 (disquette protegee, « Command
#      Failed ») ; port perdu deux fois, prechauffage compris. R32 gw write en echec, derniere commande comprise. Temoins : R33 avec
#      un controle ; R34 ecriture saine, puis echec d une autre operation ; R35 lecture de prechauffage en erreur toleree, puis
#      ecriture saine ; R37 autre ecriture apres l echec. R36 restauration sans controle, effacement en echec
#  Y0 a Y27  (12.16) ecriture bloquee pendant une piste : arretee apres 120 s de silence observe, jamais relancee. Y0 table de
#      l application ; Y1 seuil ; Y2 veille, horloge, passages manques ; Y3 avant la premiere piste, Y5 apres le bilan, Y6 autre derniere
#      ligne, Y8 autres commandes : jamais arretee ; Y4 derniere piste, piste seule, total inconnu ; Y7 formes des lignes de piste
#  Y9 « Rapide » ; Y10 « Soignee » ; Y11 memoire du lecteur cible, une fois ; Y12 texte de l avis seul ; Y13 reecriture du controle ; Y14
#      table par motif ; Y15, Y16 calibration et nouvel essai, avis avant la decision ; Y17 mesure sur l image ; Y18, Y19 restauration ;
#      Y20 Bibliotheque ; Y21 : logic-page-ecrire ; Y22 « Arreter » et fermeture ; Y23 gw difficile a arreter ou fini de lui-meme ; Y24
#      anglais ; Y25 titres et causes ; Y26 ecritures saines, silences de 60 s et 118 s ; Y27 sortie de gw qui n est plus lue : ni lecture
#      ni ecriture arretee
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
$keepF = @('if ($script:CalRedo -and', 'if ($script:Cal -and $script:Cal.RetestEnd', 'if ($script:AlignLoop -and $script:AlignNextAt', 'if ($script:AlAssist -and', 'if ($script:LevelFieldsPending -and', 'if ($script:GwHangWr -and')
# L avis d une ecriture arretee avant une fenetre de decision (GwHangWr) manque aux versions d avant la 12.16 : exigee par Y15 et Y16
foreach ($k in $keepF) { $n = @($tkTxt | Where-Object { $_.StartsWith($k) }).Count; if ($n -gt 1 -or ($n -eq 0 -and -not $k.StartsWith('if ($script:GwHangWr'))) { throw "instruction du minuteur : $k ($n)" } }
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
    # introuvable, Code et Last : fin en erreur, Fail, Raw : lignes donnees par l essai, Late : lignes recues a l arret (Kill), une
    # seule fois, Deaf : sortie de gw perdue des la premiere lecture. Sinon, sa sortie d erreur reste ouverte tant qu il tourne, comme
    # celle du vrai gw : la tache de lecture ne finit qu avec lui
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
                                          StandardOutput = (New-Object System.IO.StringReader('')); StandardError = (New-Object System.IO.StringReader('')); ErrEnd = $null; Late = $b.Late }
    if (-not $b.Deaf) {
        # Type object, et non string : PowerShell passerait '' au lieu de $null, qui dit la fin du flux a Drain-GwReader
        $p.ErrEnd = New-Object 'System.Threading.Tasks.TaskCompletionSource[object]'
        $p.StandardError = New-Object PSObject -Property @{ End = $p.ErrEnd }; $p.StandardError | Add-Member ScriptMethod ReadLineAsync { return $this.End.Task }
    }
    $p | Add-Member ScriptProperty HasExited { if ($this.Gone -and $this.ErrEnd) { [void]$this.ErrEnd.TrySetResult($null) }; [bool]$this.Gone }
    $p | Add-Member ScriptMethod Start { if ($this.Fail) { throw 'lancement refuse' }; return $true }
    $p | Add-Member ScriptMethod WaitForExit { param($ms) return [bool]$this.Gone }
    $p | Add-Member ScriptMethod Kill {
        if ($this.Mode -ceq 'old' -and $args.Count) { throw 'Kill(bool) absent' }
        $this.Kills++; if ($this.Gone) { return }
        if ($this.Late) { foreach ($x in @($this.Late)) { $script:OutQueue.Enqueue([string]$x) }; $this.Late = $null }
        if ($this.Mode -ceq 'late') { if ($this.Left -lt 0) { $this.Left = 3 } } elseif ($this.Mode -cne 'never') { $this.Gone = $true; $this.ExitCode = $(if ($this.Mode -ceq 'zero') { 0 } else { -1 }) }
        if ($this.Gone -and $this.ErrEnd) { [void]$this.ErrEnd.TrySetResult($null) }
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
    $script:GwHangWr = $false; $script:GwHangShow = $false; $script:WriteSel = ''; $script:OutStderrReader = $null; $script:OutStderrTask = $null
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
    function Set-BlDirect([string[]]$a, [string]$last) { Reset-Bl $null; $script:OutQueue = New-Object System.Collections.Queue; $script:GwLastArgs = $a; $script:GwProc = New-BlProc $a; $script:OutStderrReader = $script:GwProc.StandardError; $script:OutStderrTask = $script:OutStderrReader.ReadLineAsync(); $script:GwLastOut = $script:Now; $script:GwLastLine = $last; $script:GwSilentWarned = $false; $script:GwQuietAt = $null; $script:GwQuietRef = $null }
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
    Chk 'A2' ($b.Count -eq 0) "10 min de silence, 14 commandes ou dernieres lignes (read : total de pistes inconnu ; write : aucune piste vue) : jamais arretees ; ecarts : $(Get-Bad $b)"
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
            for ($i = 0; $i -lt 500; $i++) { Step-Bl }      # 100 s : au-dela des 90 s de silence signalees, avant l arret a 120 s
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
        Reset-Bl @{ 0 = @{ K = 2 } }; $null = New-ProgPlan @(, $wP); $script:Restore = @{ Stage = 'write'; OnOriginal = $oo; Orig = 'C:\x\orig.scp' }; Start-Gw $wP; for ($i = 0; $i -lt 500; $i++) { Step-Bl }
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
# Image SCP et Invoke-FluxWritePrep simulee (W25, Y20) : memes resultats que la vraie (logic-fichier-ecrit, F13) : chemin rendu,
# FluxWrite.Src et Path
$im['s'] = Join-Path $img 'flux.scp'; [System.IO.File]::WriteAllBytes($im['s'], (New-Object byte[] 4096))
$script:BlFluxPrep = { param($i, $f, $o, $u) $script:WriteSplice = @{}; $p = Join-Path $script:TempDir 'flux - écriture.scp'; $script:FluxWrite = @{ Src = [string]$i; Path = $p; Splice = $true; Points = @('0.0'); Zeroed = @(); Regular = $false; Reg = @(); NoFollow = @(); Raw = @(); Prec = $false; Win = $null }; return $p }
Invoke-WpCase 'W25' 'Bibliotheque, image SCP ecrite par la copie que Studio prepare : finie, en echec ou disquette protegee : avis et issue vrais ; reglages gardes pour l onglet comme avant' {
    $fp = ${function:Invoke-FluxWritePrep}; ${function:script:Invoke-FluxWritePrep} = $script:BlFluxPrep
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
$tNw = 'gw n''a rien affiché depuis {0} s pendant l''écriture de la piste {1} : il est peut-être bloqué. Si rien ne vient, Studio arrêtera cette écriture après {2} s de silence. Vérifiez alors le câble USB et la disquette, puis relancez l''opération.'
$tNo = 'gw n''a rien affiché depuis {0} s pendant l''écriture de la piste {1} : il est peut-être bloqué. Si rien ne vient, Studio arrêtera cette écriture après {2} s de silence et vous dira quoi faire.'      # disquette d origine d une restauration
$tNb = 'Piste {0} : gw ne répond pas, Studio va bientôt arrêter cette écriture'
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
                     @('ecriture, piste sautee', $sWr, 3, 8, 'T80.0: WARNING: Out of range for format ''amiga.amigados'': Track skipped', $false, 'log'), @('ecriture, piste vue, aide', @('write', '--help'), 3, 8, $tr, $false, 'log'), @('ecriture, casse', @('Write', '--drive=0'), 3, 8, $tr, $false, 'log'),
                     @('ecriture, bilan', $sWr, 8, 8, 'No tracks verified', $true, 'done'), @('ecriture, aide', @('write', '--help'), 0, 0, '', $false, 'log'), @('effacement', $eOne, 3, 8, 'T1.0: Erasing Track', $false, 'log'), @('effacement --revs', @('erase', '--revs=2'), 3, 8, 'T1.0: Erasing Track', $false, 'log'),
                     @('un seul argument', @('read --drive=0 "x.scp"'), 1, 8, 'T0.0: x', $false, 'log'), @('casse', @('Read', '--drive=0'), 1, 8, 'T0.0: x', $false, 'log'), @('convert', @('convert', '"a"', '"b"'), 1, 8, 'T0.0: x', $false, 'log'), @('rpm', @('rpm', '--drive=0'), 0, 0, '', $false, 'log'),
                     @('help', @('help', 'read'), 0, 0, '', $false, 'log'), @('info', @('info', '--device=x'), 0, 0, '', $false, 'log'), @('seek', @('seek', '--drive=0', '10'), 0, 0, '', $false, 'log'), @('delays', @('delays', '--step=5000'), 0, 0, '', $false, 'log'),
                     @('reset', @('reset', '--device=x'), 0, 0, '', $false, 'log'), @('pin', @('pin', 'get', '2'), 0, 0, '', $false, 'log'), @('bandwidth', @('bandwidth', '--device=x'), 0, 0, '', $false, 'log'),
                     @('clean', @('clean', '--drive=0'), 0, 0, '', $false, ''), @('update', @('update'), 0, 0, '', $false, ''), @('update, options', @('update --bootloader'), 0, 0, '', $false, ''), @('--time clean', @('--time clean'), 0, 0, '', $false, ''), @('fichier clean', @('read', 'clean.scp'), 0, 0, '', $false, 'log'), @('aucun argument', @(), 0, 0, '', $false, 'log'))) {
        $r = Get-GwHangRule ([string[]]$c[1]) $c[2] $c[3] 89900.0 $c[4] $c[5]; if ($r.Notice -cne '') { "$($c[0]), 89,9 s : $($r.Notice)" }
        $r = Get-GwHangRule ([string[]]$c[1]) $c[2] $c[3] 90000.0 $c[4] $c[5]; if ($r.Notice -cne $c[6]) { "$($c[0]), 90 s : « $($r.Notice) »" }
        $s = (Get-GwHangRule ([string[]]$c[1]) $c[2] $c[3] 600000.0 $c[4] $c[5]).Stop; if ($s -ne ($c[6] -ceq 'read' -or $c[6] -ceq 'write' -or $c[0] -ceq 'effacement')) { "$($c[0]), 10 min : arret $s" }
    }
    foreach ($c in @(@('--revs=1', 121500.0), @('--revs=2', 123000.0), @('--revs=3', 124500.0), @('--revs=5', 127500.0), @('--revs=30', 165000.0), @('', 124500.0))) {
        $a = [string[]]@(@('read', '--drive=0', $c[0], '"x.scp"') | Where-Object { $_ }); $r0 = Get-GwHangRule $a 1 8 ($c[1] - 100) 'T1.0 <- Drive 2.0: Raw Flux' $false; $r = Get-GwHangRule $a 7 8 $c[1] 'T1.0 <- Drive 2.0: Raw Flux' $false
        if ($r0.Stop -or -not $r.Stop -or $r.Sec * 1000 -ne $c[1] -or $r.Max -ne 0 -or $r.Track -cne '1.0' -or $r.Verb -cne 'read') { "« $($c[0]) » : $($r0.Stop), $($r.Stop), $($r.Sec) s, $($r.Max), piste $($r.Track)" }
    }
}
Invoke-WpCase 'S11' 'effacement : arret decide aux memes conditions qu avant la regle, pour toutes les commandes sauf une lecture et une ecriture, qui a son propre delai' {
    if (-not (Get-Command Get-GwHangRule -ErrorAction SilentlyContinue)) { 'fonction absente'; return }
    $n = 0
    foreach ($a in @(, $eOne) + @(, @('erase', '--drive=0')) + @(, @('erase', '--drive=0', '--revs=2')) + @(, @('erase', '--drive=0', '--revs', '2')) + @(, @('Erase', '--drive=0')) + @(, @('erase --drive=0 --hfreq')) + @(, @('erase --drive=0', '')) + @(, @('erase', '--drive=0', '--fake-index=300rpm')) + @(, @('write', '--pre-erase', '"x"')) + @(, @('clean', '--drive=0')) + @(, @('update')) + @(, @('convert', 'a', 'b'))) {
        foreach ($l in '', 'Erasing c=0-79:h=0-1, revs=1', 'T0.0: Erasing Track', 'T40.1: Erasing Track', 'T1.0 -> Drive 2.0: Erasing Track', 'T0.0: Raw Flux', 'Command Failed: Seek: Track 0 not found') { foreach ($ms in 0, 14900, 15000, 30000, 119900, 120000, 600000) { foreach ($seen in 0, 1, 8) {
            $old = ($a.Count -ge 2 -and [string]$a[0] -ceq 'erase' -and @($a -like '--revs*').Count -eq 0 -and $ms -ge 15000 -and $l -match '^T(\d+)\.(\d+)\b[^:]*: Erasing Track'); $tk = $(if ($old) { "$($Matches[1]).$($Matches[2])" } else { '' })
            $r = Get-GwHangRule ([string[]]$a) $seen 8 $ms $l $false; $n++; if ([string]$a[0] -ceq 'write' -and $ms -ge 120000 -and $seen -and $l.EndsWith(': Erasing Track')) { if (-not $r.Stop -or $r.Max -or $r.Sec -ne 120) { "$($a -join ' ') / $l / $ms : ecriture non arretee" }; continue }; if ($r.Stop -ne $old -or ($old -and ($r.Track -cne $tk -or $r.Max -ne 2 -or $r.Sec -ne 15))) { "$($a -join ' ') / $l / $ms : $($r.Stop)" }
        } } }
    }
    if ($n -ne 1764) { "$n cas" }
}
Invoke-WpCase 'S5' 'ecriture muette pendant la piste 2.1 : a 90 s, journal et barre d etat la nomment et annoncent l arret, une fois ; gw qui reparle a 119,8 s : barre retablie, ecriture finie ; sinon arretee a 120 s' {
    $bw = $tNb -f '2.1'; $w = $tNw -f 90, '2.1', 120
    foreach ($talk in $true, $false) {
        Start-BlWrite 'o' 'rapide;sans;seule' @{ 0 = @{ K = 6 } }; if (-not $script:BlCmds[0].StartsWith('write')) { $script:BlCmds[0] }; Step-Bl; $run = [string]$stOp.Text; Step-BlN 450
        if (@(Get-BlSay).Count -or $stOp.Text -cne $run) { 'dit avant 90 s' }; Step-Bl; Get-BlSayBad 'a 90 s' $w $bw 'err'; Step-BlN 148; Get-BlSayBad '119,8 s' $w $bw 'err'
        if (-not $talk) { Step-Bl; if ($script:BlProcs[0].Kills -ne 1 -or -not $script:GwHang) { 'pas d arret a 120 s' }; Step-BlN 20; if (@(Get-BlSay).Count -ne 1 -or $script:BlMsg.Count -ne 1 -or $script:GwProc) { "arret : $(@(Get-BlSay).Count) avis de 90 s, $($script:BlMsg.Count) fenetre(s)" }; continue }
        Stop-BlSilence 8; if ($run -cne 'Écriture en cours...' -or $stOp.Text -cne $run -or -not [object]::ReferenceEquals($stOp.Image, $script:StIcons.run)) { "ligne suivante : « $($stOp.Text) »" }
        Stop-BlSilence; Step-BlN 20; if ($script:GwProc -or $script:BlProcs[0].Kills -or $script:BlMsg.Count -or -not ([string]$stOp.Text).StartsWith('Écriture terminé(e)')) { "fin : « $($stOp.Text) »" }
    }
    # Disquette d origine en partie effacee : sans « relancez »
    Reset-Bl @{ 0 = @{ K = 6 } }; $script:Restore = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '0.0' = $true; '3.1' = $true }; Written = @{} }; Start-Gw $sWr; Step-BlN 452
    Get-BlSayBad 'original' ($tNo -f 90, '2.1', 120) $bw 'err'; $script:Restore = $null; $script:EraseLog = $null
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
    Start-BlCmd $sWr @{ K = 6 }; Step-Bl 7200000; Step-BlN 445; if (@(Get-BlSay).Count) { "apres la veille : « $(@(Get-BlSay) -join ' / ') »" }; Step-Bl; $l = @(Get-BlSay); if ($l.Count -ne 1 -or $l[0] -cne ($tNw -f 90, '2.1', 120)) { "ensuite : « $($l -join ' / ') »" }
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
Invoke-WpCase 'S16' 'lecture muette entre deux pistes : avis a 90 s avec son delai, barre d etat ; arretee a ce delai, pas avant ; gw qui reprend juste avant : suite normale' {
    foreach ($c in @(@('--revs=1', '122', 608), @('--revs=3', '125', 623), @('--revs=30', '165', 825))) {
        $a = [string[]]@('read', '--drive=A', $c[0], '--tracks=c=0-3:h=0-1', '"x.scp"'); $w = $tNr1 -f 90, 'T0.1: Raw Flux (1 flux in 1 ms)', $c[1]
        Start-BlCmd $a @{ Raw = $sRl; K = 2 }; Step-BlN ($c[2] - 1); Get-BlSayBad $c[0] $w 'gw ne répond pas : Studio va bientôt arrêter cette lecture' 'err'
        Step-Bl; if ($script:BlProcs[0].Kills -ne 1 -or -not $script:GwHang) { "$($c[0]) : pas d arret au passage $($c[2])" }
        Start-BlCmd $a @{ Raw = $sRl; K = 2 }; Step-BlN ($c[2] - 1); Stop-BlSilence; if ($script:GwProc -or $script:BlProcs[0].Kills -or $script:BlMsg.Count -or @(Get-BlLong).Count -ne 1 -or -not ([string]$stOp.Text).StartsWith('Lecture terminé(e)')) { "$($c[0]) : reprise juste avant, fin « $($stOp.Text) »" }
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
    foreach ($k in 'Studio will stop this read after 125 s of silence.', 'saving the image. Do not stop it', 'finishing a warm-up read. If', 'while writing track 2.1: it may be stuck. If nothing comes, Studio will stop this write after 120 s of silence. Then check the USB cable and the disk, and start the operation again.', 'Studio will stop this write after 120 s of silence and tell you what to do.', 'If nothing moves, click "Stop".', 'has not written anything yet', 'but the first track has not started', 'its summary was received',
                   'gw is not responding: Studio will soon stop this read', 'saving the image: please wait', 'a warm-up read: please wait', 'Track 2.1: gw is not responding, Studio will soon stop this write', 'during this command: 92 s, after the line "T2.1:', 'during this command: 92 s, before its first line.') { if (-not @($o | Where-Object { "$_".Contains($k) }).Count) { "absent : $k" } }
}
Invoke-WpCase 'S18' 'textes du silence au journal : couleur courante, en francais et en anglais (ni reussite, ni reserve, ni erreur)' {
    $lc = $script:LogColors; $script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
    try {
        $ks = @($script:I18n.Keys | Where-Object { "$_".StartsWith('gw n''a rien affiché') -or "$_".StartsWith('Plus long silence') }); if ($ks.Count -lt 14) { "$($ks.Count) textes" }
        foreach ($k in $ks) { foreach ($l in @("$k", [string]$script:I18n[$k])) { $x = $l -f '90', '2.1', '125'; $co = [string](Get-LogColor $x); if ($co -cne 'std') { "$co : « $x »" } } }
    } finally { $script:LogColors = $lc }
}

# --- R (12.16) : lecture bloquee entre deux pistes : arretee, jamais relancee, rien d efface ni d ecrit ensuite
$tRl = 'gw ne répondait plus depuis {0} s pendant une lecture, après la piste {1} : Studio l''a arrêté et ne la relance pas.'
$tRc = 'gw ne répondait plus pendant une lecture'
$tRm = 'gw ne répondait plus pendant une lecture, après la piste {0} : Studio l''a arrêté.'
$tRv = 'Vérifiez le câble USB, l''alimentation du lecteur et la disquette, puis relancez l''opération.'
$tRk = 'Vérifiez le câble USB, l''alimentation du lecteur et la disquette.'
$tRs = 'L''opération est arrêtée : Studio n''efface et n''écrit rien ensuite.'
$tRw = 'L''écriture prévue est annulée : elle n''avait pas commencé.'
$tRd = 'La disquette est écrite, mais son contrôle n''est pas terminé.'
$tRt = 'Le résultat déjà obtenu par la calibration est gardé, sans le nouvel essai. Studio n''efface et n''écrit rien de lui-même ensuite.'
$rTmp = [string[]]@('read', '--drive=A', '--revs=3', '--tracks=c=0-3:h=0-1', "`"$(Join-Path $script:TempDir 'essai.scp')`"")
$rHg = @{ Raw = $sRl; K = 2 }
function Get-RdMsg([string]$what, [string]$k = '0.1', [string]$file = '', [string]$end = $tRv) { return "Lecture interrompue|OK|Warning|" + (@(@(($tRm -f $k), $file, $what, $end) | Where-Object { $_ }) -join "`n`n") }
function Set-BlReadHang { $p = $script:GwProc; if ([string]$p.Args[0] -cne 'read') { throw "lecture attendue : $($p.Args -join ' ')" }; $p.Lines.Clear(); $p.Lines.AddRange([string[]]$sRl); $p.Pos = 0; $p.Stop = 3 }
function Get-RdBad([string]$n, [string]$msg, [string]$line = ($tRl -f 125, '0.1')) {
    # Arret d une lecture, puis 200 passages : une seule demande d arret, aucune commande ensuite, une ligne au journal, un avis exact ou
    # aucun ($msg vide), aucun mot d effacement, plus rien en cours
    $p = @($script:BlProcs)[-1]; $c = $script:BlCmds.Count
    if (-not (Wait-Bl { $p.Kills } 1500)) { "$n : lecture jamais arretee" }
    if (-not (Wait-BlQuiet)) { "$n : suite lancee : $(@($script:BlCmds)[$c..($script:BlCmds.Count - 1)] -join ' , ')" }
    if ($p.Kills -ne 1) { "$n : $($p.Kills) arrets" }
    $l = @($script:FkLog | Where-Object { "$_".StartsWith('gw ne répondait plus depuis') }); if ($l.Count -ne 1 -or $l[0] -cne $line) { "$n : journal « $($l -join ' / ') »" }
    if ($script:BlMsg.Count -ne [int][bool]$msg -or ($msg -and $script:BlMsg[0] -cne $msg)) { "$n : $($script:BlMsg.Count) avis, « $($script:BlMsg -join ' / ') »" }
    $x = (@($script:BlMsg) + @($script:FkLog | Where-Object { "$_" -match 'gw ne répondait' })) -join "`n"; $x = $x.Replace('n''efface et n''écrit rien', ''); if ($x -match 'effac|vierge|MESURER LA DISQUETTE') { "$n : texte d un effacement" }
    if ($script:GwProc -or $script:GwPortRetry -or $script:GwHang -or $script:GwHangN -or $script:Chain.Count -or $script:WriteQueue.Count -or $btnStop.Enabled -or $script:GwHangMsg -or $script:GwHangWhy) { "$n : pas au repos, etapes $($script:Chain.Count), file $($script:WriteQueue.Count), cause « $($script:GwHangWhy) »" }
}
function Start-RdCmd([string[]]$a, $b0, [switch]$Soft, $cal, $rst) {
    # Lecture suivie d une etape, qui ne doit pas venir
    Reset-Bl @{ 0 = $b0 }; $script:Cal = $cal; $script:Restore = $rst; $null = New-ProgPlan @(, $a); $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') })
    if ($Soft) { Start-Gw $a -Soft } else { Start-Gw $a }; Step-Bl
}
Invoke-WpCase 'R1' 'delai d une lecture selon ses tours, au pas de 100 ms : rien 0,1 s avant, arret au delai, une seule demande ; repli Kill() ; meme duree dans l avis de 90 s' {
    foreach ($c in @(@('--revs=1', 121500, 122), @('--revs=2', 123000, 123), @('--revs=3', 124500, 125), @('--revs=5', 127500, 128), @('--revs=30', 165000, 165), @('', 124500, 125))) {
        $a = [string[]]@(@('read', '--drive=0', $c[0], '"x.scp"') | Where-Object { $_ }); Set-BlDirect $a 'T1.0 <- Drive 2.0: Raw Flux (1 flux in 1 ms)'; [void]$script:ProgSeen.Add('1.0'); $script:ProgTotal = 8; $script:GwProc.Mode = 'old'
        $t0 = $script:Now; [void](Test-GwEraseHang $t0); $n = [int]($c[1] / 100); $e = 0; for ($i = 1; $i -lt $n; $i++) { $t = $t0.AddMilliseconds(100 * $i); [void](Test-GwSilence $t); if (Test-GwEraseHang $t) { $e++ } }
        $k0 = $script:GwProc.Kills; $s = Test-GwEraseHang $t0.AddMilliseconds(100 * $n); $h = $script:GwHang
        if ($e -or $k0 -or -not $s -or $script:GwProc.Kills -ne 1 -or $h.Sec -ne $c[2] -or $h.Track -cne '1.0' -or $h.Kind -cne 'read' -or $h.Max) { "« $($c[0]) » : avant $e, au delai $s, $($script:GwProc.Kills) demande(s), $($h.Sec) s, piste $($h.Track)" }
        $l = @(Get-BlSay); if ($l.Count -ne 1 -or -not $l[0].EndsWith("arrêtera cette lecture après $($c[2]) s de silence.")) { "« $($c[0]) » : avis « $($l -join ' / ') »" }
        for ($i = 1; $i -lt 50; $i++) { [void](Test-GwEraseHang $t0.AddMilliseconds(100 * ($n + $i))) }; if ($script:GwProc.Kills -ne 1) { "« $($c[0]) » : demande repetee" }
    }
}
Invoke-WpCase 'R2' 'temoin : jamais arretees, 10 min : aucune piste, total inconnu, toutes vues, une seule piste, aide, casse, commande libre, ecriture dont la derniere ligne n est pas celle d une piste ecrite, conversion' {
    foreach ($c in @(@('aucune piste', $sR, 0, 8), @('total inconnu', $sR, 1, 0), @('toutes vues', $sR, 8, 8), @('une seule piste', $sR, 1, 1), @('aide', @('read', '--help'), 1, 8), @('autre commande', @('help', 'read'), 1, 8), @('casse', @('Read', '--drive=0'), 1, 8), @('commande libre', @('read --drive=0 "x.scp"'), 1, 8), @('ecriture, autre ligne', $sWr, 1, 8), @('conversion', @('convert', '"a"', '"b"'), 1, 8))) {
        Set-BlDirect ([string[]]$c[1]) 'T0.0: Raw Flux (1 flux in 1 ms)'; for ($i = 0; $i -lt $c[2]; $i++) { [void]$script:ProgSeen.Add("$i.0") }; $script:ProgTotal = $c[3]
        for ($i = 0; $i -le 1200; $i++) { if (Test-GwEraseHang $script:Now.AddMilliseconds(500 * $i)) { "$($c[0]) : arret" } }; if ($script:GwProc.Kills -or $script:GwHang -or $script:GwQuietMs -le 125000) { "$($c[0]) : $($script:GwProc.Kills) demande(s), silence $($script:GwQuietMs)" }
    }
}
Invoke-WpCase 'R3' 'une ligne a 124 s remet le compte a zero ; heure avancee de 2 h ou reculee d une heure, veille : 1 s comptee au plus, puis arret a l heure juste' {
    Start-BlCmd $sR @{ Raw = $sRl; K = 2 }; Step-BlN 620; Stop-BlSilence 5; Step-BlN 622; if ($script:BlProcs[0].Kills) { 'arret trop tot apres la ligne' }; Step-Bl; if ($script:BlProcs[0].Kills -ne 1 -or $script:GwHang.Track -cne '1.1') { "pas d arret 124,5 s apres la ligne, piste $($script:GwHang.Track)" }
    foreach ($j in @(@(7200000, 1), @(-3600000, 0))) { foreach ($ck in $false, $true) {
        Start-BlCmd $sR @{ Raw = $sRl; K = 2 }; Step-BlN 100; Step-Bl $j[0] -Clock:$ck; $n = [int]((124500 - 20000 - 1000 * $j[1]) / 200); Step-BlN ($n - 1); if ($script:BlProcs[0].Kills) { "saut de $($j[0]) ms : arret trop tot" }; Step-BlN 2; if ($script:BlProcs[0].Kills -ne 1) { "saut de $($j[0]) ms : pas d arret" }
    } }
}
Invoke-WpCase 'R4' '« Arreter » et fermeture, pendant la lecture, au passage de l arret ou juste apres : aucune commande ensuite, aucun avis, boutons rendus ; lecture suivante surveillee' {
    $n = 0
    foreach ($who in 'arreter', 'fermer') { foreach ($kill in 'now', 'late', 'never') { foreach ($rs in $false, $true) { foreach ($when in 'pendant', 'au passage', 'apres') {
        if ($kill -ceq 'now' -and $when -ceq 'apres') { continue }      # gw deja fini : la lecture est arretee et dite avant le clic
        $id = "$who, $when, Kill $kill, restauration $rs"; Start-RdCmd $rTmp @{ Raw = $sRl; K = 2; Kill = $kill } -rst $(if ($rs) { @{ Stage = 'read'; OnOriginal = $false } }); $p = $script:BlProcs[0]; $n++
        if ($when -ceq 'pendant') { Step-BlN 300 } else { if (-not (Wait-Bl { $script:GwHang } 700) -or $p.Kills -lt 1) { "$id : pas d arret" }; if ($when -ceq 'apres') { Step-Bl } }
        Invoke-BlUser $who; Step-BlN 150; if ($kill -ceq 'never') { $p.Gone = $true; $p.ExitCode = 1; Step-BlN 20 }
        if ($script:BlCmds.Count -ne 1 -or $script:GwProc -or $script:GwHangOff -or $script:GwHang -or $script:GwHangMsg -or $script:BlWhy.Contains('etape suivante') -or $script:BlMsg.Count -gt [int]($rs -and $who -ceq 'fermer') -or @($script:BlMsg | Where-Object { "$_".StartsWith('Lecture interrompue') }).Count) { "$id : $($script:BlCmds.Count) commandes, « $($script:BlMsg -join ' / ') », $($script:BlWhy -join ' , ')" }
        if ($who -ceq 'arreter' -and $btnStop.Enabled) { "$id : boutons" }
    } } } }
    if ($n -ne 32) { "$n cas" }
    Start-RdCmd $rTmp @{ Raw = $sRl; K = 2; Kill = 'late' }; Invoke-BlStop; Step-BlN 10; $script:FkLog.Clear(); $script:BlPlan = @{ 1 = $rHg }; Start-Gw $rTmp; Get-RdBad 'lecture suivante' (Get-RdMsg $tRs)
}
Invoke-WpCase 'R5' 'gw impossible a arreter : consigne de debranchement une fois a 10 s, puis l avis de la lecture a sa fin' {
    Start-RdCmd $rTmp @{ Raw = $sRl; K = 2; Kill = 'never' }; [void](Wait-Bl { $script:GwHang } 700); Step-BlN 49; if ((Get-LogCount $tK)) { 'consigne avant 10 s' }; Step-BlN 200; if ((Get-LogCount $tK) -ne 1 -or $stOp.Text -cne 'gw bloqué : débranchez le câble USB du Greaseweazle') { "consigne : $(Get-LogCount $tK), « $($stOp.Text) »" }
    $script:BlProcs[0].Gone = $true; $script:BlProcs[0].ExitCode = 1; Get-RdBad 'debranche' (Get-RdMsg $tRs); if ($script:BlWhy.Count) { "$($script:BlWhy -join ' , ')" }
}
Invoke-WpCase 'R6' 'gw fini de lui-meme (code 0) malgre la demande d arret : suite normale, aucun avis' {
    Start-RdCmd $rTmp @{ Raw = @($sRl[0..5]); K = 2; Kill = 'zero' }; $script:BlProcs[0].Lines[0] = 'Reading c=0-1:h=0-1 revs=3'; $script:ProgTotal = 4; if (-not (Wait-Bl { $script:GwHang } 700)) { 'pas de demande d arret' }; Step-BlN 20
    if ($script:BlProcs[0].Kills -ne 1 -or "$($script:BlWhy -join ' , ')" -cne 'etape suivante' -or $script:BlMsg.Count -or $script:GwLastCode -ne 0 -or @($script:FkLog | Where-Object { "$_".StartsWith('gw ne répondait plus') }).Count) { "$($script:BlProcs[0].Kills) demande(s), « $($script:BlWhy -join ' , ') », $($script:BlMsg.Count) avis" }
}
Invoke-WpCase 'R7' 'port perdu puis retrouve, puis lecture bloquee : une reprise du port, puis arret sans relance' {
    Start-RdCmd $rTmp @{ Port = $true }; $script:BlPlan[1] = $rHg; [void](Wait-Bl { $script:BlCmds.Count -eq 2 } 100); Get-RdBad 'port' (Get-RdMsg $tRs); if ($script:BlCmds.Count -ne 2 -or $script:BlCmds[0] -cne $script:BlCmds[1] -or $script:BlWhy.Count) { "$($script:BlCmds.Count) commandes, « $($script:BlWhy -join ' , ') »" }
}

# Prechauffage d une ecriture : vraie Start-WriteWarmup, duree prevue $min (minutes), etat AlignReread d une mesure manquee laisse pose
. (Export-TmFunctions (Get-FkMod $Wt '160') @('Start-WriteWarmup') 'prechauffage'); $script:BlWarmReal = ${function:Start-WriteWarmup}
function Start-WriteWarmup([string]$tspec, [bool]$noWarm) { $script:TmWarm = $tspec }
function Start-BlWarm([string]$i, [string]$rg, [double]$min, $plan, [switch]$Lib, [switch]$Stale) {
    $script:BlWarmMin = $min; $script:BlStale = [bool]$Stale; $stub = ${function:Start-WriteWarmup}; $m0 = $script:CalWarmupMinutes; $c0 = $chkWWarm.Checked
    ${function:script:Start-WriteWarmup} = { param([string]$tspec, [bool]$noWarm) $script:CalWarmupMinutes = $script:BlWarmMin; $chkWWarm.Checked = $true; if ($script:BlStale) { $script:AlignReread = @{ Keys = @('3.0'); Cmds = @(, $sR); Files = @(); Step = 1; Fault = ''; Stopped = $false } }; & $script:BlWarmReal $tspec $noWarm }
    try { if ($Lib) { Start-BlLibWrite $i $rg $plan } else { Start-BlWrite $i $rg $plan } } finally { ${function:script:Start-WriteWarmup} = $stub; $script:CalWarmupMinutes = $m0; $chkWWarm.Checked = $c0 }
    if (-not $script:WriteWarm -or -not $script:BlCmds[0].StartsWith('read')) { throw "pas de prechauffage : $($script:BlCmds[0])" }
}
Invoke-WpCase 'R8' 'lecture bloquee pendant le prechauffage d une ecriture (duree depassee, a poursuivre, derniere lecture ; avec et sans controle ; Bibliotheque ; etat d une mesure laisse pose) : ni effacement ni ecriture, dit une fois' {
    function Set-QualityStale([string]$w) { $script:BlQs += $w }
    foreach ($c in @(@{ N = 'a, controle'; M = 1; R = 'n=8' }, @{ N = 'a, sans controle'; M = 1; R = 'n=8;seule' }, @{ N = 'b, controle'; M = 5; R = 'n=8' }, @{ N = 'b, sans controle'; M = 5; R = 'n=8;seule' }, @{ N = 'c'; M = 5; R = 'n=8'; Good = $true }, @{ N = 'c, sans controle'; M = 5; R = 'n=8;seule'; Good = $true },
                     @{ N = 'd'; M = 1; R = 'n=8'; Stale = $true }, @{ N = 'Bibliotheque'; M = 1; R = 'n=8'; Lib = $true }, @{ N = 'Bibliotheque, sans controle'; M = 1; R = 'n=8;seule'; Lib = $true })) {
        $n = $c.N; $ip = $(if ($c.Good) { 1 } else { 0 }); $pl = @{ 0 = $rHg; 1 = $rHg }; $f = Join-Path $script:TempDir 'motif-essai.tmp'; [System.IO.File]::WriteAllBytes($f, (New-Object byte[] 4))
        Start-BlWarm 'k' $c.R $c.M $pl -Lib:([bool]$c.Lib) -Stale:([bool]$c.Stale); $chk = ($c.R -cne 'n=8;seule')
        if ([bool]$script:Rep -ne $chk -or -not $script:TargetWritePending -or @($script:WriteWarm.Rest).Count -eq 0) { "$n : depart, controle $([bool]$script:Rep), memoire $([bool]$script:TargetWritePending)" }
        if ($script:PatternPlan) { Remove-PatternFiles }; $script:PatternPlan = @{ File = $f; Ref = ''; Tracks = @{} }; if ($chk) { $script:Rep.Pat = $script:PatternPlan }      # table par motif : un fichier prepare
        if ($c.Good) {
            # Premiere lecture saine de 140 s : il reste plus d une demi-lecture, la seconde, bloquee, est la derniere
            Step-Bl; Step-Bl 140000; Stop-BlSilence; [void](Wait-Bl { $script:BlCmds.Count -eq 2 } 20); if ($script:BlCmds.Count -ne 2 -or -not $script:BlCmds[1].StartsWith('read')) { "$n : seconde lecture" }
        }
        $script:BlQs = ''; Get-RdBad $n (Get-RdMsg $tRw)
        if ($script:BlQs -cne $(if ($chk) { 'nowrite' } else { '' }) -or ($chk -and (Get-QualStaleText $script:BlQs '') -cne $tRw)) { "$n : page Qualite « $($script:BlQs) », « $(Get-QualStaleText $script:BlQs '') »" }
        if ($script:BlCmds.Count -ne $ip + 1 -or @($script:BlCmds | Where-Object { $_ -match '^(erase|write)' }).Count) { "$n : $($script:BlCmds -join ' , ')" }
        if ($script:WriteWarm -or $script:Rep -or $script:PatternPlan -or $script:TargetWritePending -or $script:WriteProg -or (Test-Path -LiteralPath $f)) { "$n : reste prechauffage $([bool]$script:WriteWarm), controle $([bool]$script:Rep), table $([bool]$script:PatternPlan), memoire $([bool]$script:TargetWritePending), fichier $(Test-Path -LiteralPath $f)" }
        if ((Get-LogCount 'Écriture annulée : préchauffage du lecteur interrompu.') -ne 1 -or (Get-LogCount 'Contrôle après écriture interrompu.') -or @($script:FkLog | Where-Object { "$_" -match 'Réécrivez|sans effet sur l''écriture|n''est pas vérifié' }).Count) { "$n : journal « $($script:FkLog -join ' / ') »" }
        if ([string]$lblWCal.Text -cne 'Préchauffage interrompu : écriture annulée.') { "$n : libelle « $($lblWCal.Text) »" }
        if ($c.Lib) { $script:FkLog.Clear(); Exit-OpOverride; if (-not ([string]$script:FkLog[0]).StartsWith('Bibliothèque : rien n''a été écrit. ')) { "$n : « $($script:FkLog[0]) »" } }
        $script:AlignReread = $null; $script:OpOverride = $null
    }
}
function New-RdCal([string]$stage, [int]$done, $more = @{}) {
    $c = @{ Mode = 'std'; Stage = $stage; Drive = 'A'; Family = 'dd'; PatternBits = 101344; Index = 0; Values = @(0, 50); PassesDone = $done; PassLog = @('passe de mesure 1/2'); ResumeKind = 'std'; ResumeOk = $true; Retests = 0; VerifyCount = 1; Units = @(); Cyls = @(0, 1); WriteDurs = @(); ReadDurs = @(); EstTrack = 0.7; WarmSec = 60; WarmStart = $script:Now; WarmReads = 1; WarmDurs = @(); WarmNext = 'coarse' }
    foreach ($k in $more.Keys) { $c[$k] = $more[$k] }; return $c
}
$rStopF = @('Stop-PrecompCalib', 'Set-CalibResume', 'Get-CalibStopCause', 'Restore-CalibRetestPre')
Invoke-WpCase 'R9' 'calibration : prechauffage, relecture sans et avec une passe terminee, calibration B, mesure sur l image : cause exacte, reprise gardee seulement avec une passe terminee, ecriture annulee, aucune commande' {
    . (Export-TmFunctions (Get-FkMod $Wt '270') $rStopF 'calib')
    function Resume-CalibRedo { $script:BlWhy.Add("decision A : $($script:CalRedo.Stage)"); $script:CalRedo = $null }
    foreach ($c in @(@{ N = 'prechauffage'; C = (New-RdCal 'warmup' 0) }, @{ N = 'sans passe terminee'; C = (New-RdCal 'coarse' 0) }, @{ N = 'une passe terminee'; C = (New-RdCal 'coarse' 1); Keep = $true }, @{ N = 'calibration B'; C = (New-RdCal 'coarse' 1 @{ ResumeKind = $null }); B = $true }, @{ N = 'mesure sur l image'; C = (New-RdCal 'coarse' 0 @{ Mode = 'content'; ResumeKind = $null }) })) {
        $n = $c.N; $script:CalResume = $null; Start-RdCmd $rTmp $rHg -cal $c.C; $script:BlFull = $true; $script:AfterCalib = 'write'; $script:CalRedo = $(if ($c.B) { @{ Stage = 'running'; Why = '' } })
        Get-RdBad $n (Get-RdMsg $tRs)
        if ("$($script:BlWhy -join ' , ')" -cne $(if ($c.B) { 'decision A : interrupted' } else { '' }) -or $script:Cal -or $script:AfterCalib) { "$n : « $($script:BlWhy -join ' , ') », ecriture prevue « $($script:AfterCalib) »" }
        if ((Get-LogCount 'Calibration precomp interrompue.') -ne 1 -or (Get-LogCount 'Écriture annulée : calibration interrompue.') -ne 1) { "$n : journal « $($script:FkLog -join ' / ') »" }
        $l = @($script:FkLog | Where-Object { "$_".StartsWith('Calibration interrompue à l''étape') }); if ($l.Count -ne [int][bool]$c.C.ResumeKind -or ($l.Count -and -not $l[0].Contains(") : $tRc. $(if ($c.Keep) { 'Passes faites, gardées' } else { 'Aucune passe n''était terminée' })"))) { "$n : « $($l -join ' / ') »" }
        if ([bool]$script:CalResume -ne [bool]$c.Keep -or ($c.Keep -and $script:CalResume.Cause -cne $tRc)) { "$n : reprise $([bool]$script:CalResume), « $($script:CalResume.Cause) »" }
        $script:CalResume = $null
    }
}
Invoke-WpCase 'R21' 'relecture d une passe du nouvel essai : jugement precedent garde, fin differee une fois, ecriture annulee ; l avis le dit, sans « relancez »' {
    . (Export-TmFunctions (Get-FkMod $Wt '270') $rStopF 'calib')
    function Complete-CalibRetestEnd { $script:BlWhy.Add("fin du nouvel essai, verification $($script:Cal.VerifyCount)"); $script:Cal = $null }
    foreach ($pre in $true, $false) {
        # Sans etat d avant (RtPre) : rien a garder, calibration interrompue comme une autre, et l avis ne dit pas le contraire
        $u = @{ RtPre = $(if ($pre) { @{ Verify = @{}; Witness = @() } }) }; $script:CalResume = $null
        Start-RdCmd $rTmp $rHg -cal (New-RdCal 'verify' 3 @{ Retests = 1; RtVLast = 2; VerifyCount = 3; Units = @($u) }); $script:BlFull = $true; $script:AfterCalib = 'write'
        Get-RdBad "etat d avant $pre" $(if ($pre) { Get-RdMsg $tRt '0.1' '' $tRk } else { Get-RdMsg $tRs })
        if ("$($script:BlWhy -join ' , ')" -cne $(if ($pre) { 'fin du nouvel essai, verification 2' } else { '' }) -or $script:Cal -or $script:AfterCalib -or (Get-LogCount 'Écriture annulée') -ne 1) { "etat d avant $pre : « $($script:BlWhy -join ' , ') »" }
        $script:CalResume = $null
    }
}
Invoke-WpCase 'R10' 'controle apres ecriture : premiere relecture, puis relecture d une passe de reecriture : aucune reecriture ensuite' {
    Start-BlWrite 'k' 'n=8' $null; Wait-BlEnd; if ($script:BlEnd -cne 'controle') { 'pas de relecture' }; $c0 = $script:LastCheck; Set-BlReadHang; Get-RdBad 'premiere relecture' (Get-RdMsg $tRd)
    if ($script:Rep -or $script:TargetWritePending -or (Get-LogCount 'Contrôle après écriture interrompu.') -ne 1 -or -not [object]::ReferenceEquals($c0, $script:LastCheck) -or -not $script:WriteProgLast.Wrote) { "premiere relecture : controle $([bool]$script:Rep), ecriture finie $($script:WriteProgLast.Wrote)" }
    Start-BlCheck @('1.0', '2.1') @{}; Wait-BlEnd; $w = @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count; if ($script:BlEnd -cne 'controle' -or $w -ne 2 -or [int]$script:Rep.Round -lt 1) { "passe : $w ecritures" }; Set-BlReadHang; Get-RdBad 'passe de reecriture' (Get-RdMsg $tRd)
    if ($script:Rep -or -not $script:LastCheck.GwError -or @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count -ne 2) { "passe de reecriture : bilan $($script:LastCheck.GwError)" }
}
$rRr = @(foreach ($h in 0, 1) { , [string[]]@('read', '--drive=A', '--revs=3', "--tracks=c=3,5:h=$h", "`"$(Join-Path $script:TempDir "relecture-$h.scp")`"") })
function New-RdReread([int]$step) { return @{ Keys = @('3.0', '5.0', '3.1', '5.1'); Cmds = $rRr; Files = @(); Step = $step; Fault = ''; Stopped = $false } }
Invoke-WpCase 'R11' 'relecture des pistes en erreur d une mesure, premiere commande bloquee : la seconde n est pas lancee, verdict de la premiere lecture avec la cause, aucune fenetre' {
    Reset-Bl @{ 0 = @{ Raw = @('Reading c=3,5:h=0 revs=3', 'T3.0: Raw Flux (1 flux in 1 ms)', 'T5.0: Raw Flux (1 flux in 1 ms)'); K = 1 } }; $script:QualView = @{ State = 'run'; Kind = 'measure' }; $script:AlignReread = New-RdReread 0
    foreach ($i in 0, 1) { $script:Chain.Enqueue({ Invoke-AlignRereadStep }) }; $script:Chain.Enqueue({ $rr = $script:AlignReread; $script:AlignReread = $null; $o = Complete-AlignReread $rr @{}; $script:BlWhy.Add("analyse : $($o.Fault)") }); Invoke-NextChainStep
    Get-RdBad 'relecture' '' ($tRl -f 125, '3.0'); if ("$($script:BlWhy -join ' , ')" -cne "analyse : $tRc" -or $script:BlCmds.Count -ne 1 -or (Get-LogCount 'Séquence interrompue') -or (Get-LogCount "Mesure : nouvelle lecture des pistes en erreur impossible ($tRc) ; verdict de la première lecture.") -ne 1) { "« $($script:BlWhy -join ' , ') », $($script:BlCmds.Count) commandes" }
    # Lecture « douce » d une autre operation, etat d une relecture laisse pose : la suite s arrete
    Start-RdCmd $rTmp $rHg -Soft; $script:AlignReread = New-RdReread 1; Get-RdBad 'autre lecture' (Get-RdMsg $tRs); if ($script:BlWhy.Count -or $script:AlignReread.Fault) { "autre lecture : « $($script:BlWhy -join ' , ') »" }; $script:AlignReread = $null
}
Invoke-WpCase 'R12' 'assistant d alignement, repetabilite et continu, avec et sans etat d une relecture laisse pose : remis au repos, aucun cycle suivant' {
    $chkAsLoop = New-Object System.Windows.Forms.CheckBox; $chkAsLoop.Checked = $true; $a0 = $script:AlAssist
    foreach ($m in 'repeat', 'home') { foreach ($st in $false, $true) {
        $n = "$m, etat pose $st"; Reset-Bl $null; $script:AlAssist = @{ Run = $false; Mode = ''; Pass = 1; Passes = @(); Cycles = 0; Wait = $null; NextAt = $null; Fault = $null; Loop = $false; Step = 0; Cmds = @(); Plan = $null; Scp = ''; Res = @{}; Shown = $null; StepNo = 1 }; $script:BlFull = $true
        if (-not (Start-AlignAssist $m)) { "$n : pas lance, « $($script:BlMsg -join ' / ') »"; continue }; if ($st) { $script:AlignReread = New-RdReread 1 }
        if (-not (Wait-Bl { $script:GwProc -and [string]$script:GwProc.Args[0] -ceq 'read' } 50)) { "$n : pas de lecture ; $($script:BlCmds -join ' , ')"; continue }
        Set-BlReadHang; $c = $script:BlCmds.Count; if (-not $script:BlCmds[$c - 1].Contains('--revs=1 ')) { "$n : tours, $($script:BlCmds[$c - 1])" }; Get-RdBad $n (Get-RdMsg $tRs) ($tRl -f 122, '0.1'); if ($script:AlAssist.Run -or $script:AlAssist.Cycles -or $script:BlCmds.Count -ne $c -or (Get-LogCount 'Assistant d''alignement : contrôle arrêté.') -ne 1) { "$n : en cours $($script:AlAssist.Run), cycles $($script:AlAssist.Cycles)" }
        $script:AlignReread = $null
    } }
    $script:AlAssist = $a0
}
# Restauration : vraies fonctions d arret et d attente ; reglages de l onglet, compte rendu, affichage des etapes et son remplaces
foreach ($n in 'pnlRsWait', 'lblRsWait', 'btnRsGo', 'btnRsCancel', 'btnRsForce', 'lblRsRules', 'lblRsNow', 'tabRs') { if (-not (Get-Variable -Name $n -ErrorAction SilentlyContinue)) { Set-Variable -Name $n -Value $(if ($n -ceq 'pnlRsWait') { New-Object System.Windows.Forms.Panel } elseif ($n -ceq 'tabRs') { New-Object System.Windows.Forms.TabPage } elseif ($n.StartsWith('btn')) { New-Object System.Windows.Forms.Button } else { New-Object System.Windows.Forms.Label }) } }
$rWaitF = Export-TmFunctions (Get-FkMod $Wt '300') @('Stop-Restore', 'Fail-Restore', 'Restore-ProbeFailed', 'Enter-RestoreWait') 'restauration'
$rWaitT = [System.IO.File]::ReadAllText($rWaitF); $rSnd = '[System.Media.SystemSounds]::Exclamation.Play()'; if ([regex]::Matches($rWaitT, [regex]::Escape($rSnd)).Count -ne 1) { throw 'son de Enter-RestoreWait' }; [System.IO.File]::WriteAllText($rWaitF, $rWaitT.Replace($rSnd, '$script:BlSound++'), $utf8b)
$rOrig = Join-Path $img 'original-lu.scp'
function New-RdRestore([string]$stage, [int]$cur) { return @{ Stage = $stage; Cur = $cur; Waiting = $false; Override = $false; OnOriginal = $false; Mode = 'sector'; Fmt = 'amiga.amigados'; Extras = ''; Drive = 'A'; Orig = $rOrig; Probe = (Join-Path $script:TempDir 'sonde.adf'); Read = $null; CalibDone = $false; Idle = $script:Now } }
Invoke-WpCase 'R22' 'analyse d une mesure impossible, fichier absent ou illisible, pendant la relecture des pistes en erreur : relecture oubliee ; la lecture bloquee suivante s arrete comme une autre' {
    . (Export-TmFunctions (Get-FkMod $Wt '190') @('Invoke-AlignAnalysis', 'Read-ScpFile') 'analyse'); $t0 = $script:AlignTmp; $f = Join-Path $img 'mesure-vide.scp'; [System.IO.File]::WriteAllBytes($f, (New-Object byte[] 4))
    try {
        foreach ($p in $null, (Join-Path $img 'mesure-absente.scp'), $f) {
            Reset-Bl $null; $script:AlignTmp = $p; $script:AlignReread = New-RdReread 1; Invoke-AlignAnalysis
            if ((Get-LogCount 'Mesure : ') -ne 1) { "« $p » : journal « $($script:FkLog -join ' / ') »" }; if ($null -ne $script:AlignReread) { "« $p » : relecture laissee posee" }
            $script:FkLog.Clear(); $script:BlPlan = @{ 0 = $rHg }; $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }); Start-Gw $rTmp -Soft; Get-RdBad "« $p », lecture suivante" (Get-RdMsg $tRs); if ($script:BlWhy.Count) { "« $p » : $($script:BlWhy -join ' , ')" }
        }
    } finally { $script:AlignTmp = $t0; $script:AlignReread = $null; Remove-Item -LiteralPath $f }
}
Invoke-WpCase 'R13' 'restauration : lecture de l original et relecture finale : echec avec la cause ; verification de la disquette inseree : retour a l attente, qui la dit, sans fenetre ; « Continuer » refait la verification' {
    . $rWaitF
    function Set-RsStep([int]$i, [string]$s, [string]$d = '') { $script:BlWhy.Add("etape $i $s $d".Trim()) }; function Show-Tab($t) { }
    function Write-RestoreReport([bool]$ok, [string]$v) { $script:BlWhy.Add("rapport $ok $v") }; function Show-RestoreResult([bool]$ok, [string]$t) { $script:BlRes = $t }; function Close-Restore { $script:Restore = $null }
    [System.IO.File]::WriteAllBytes($rOrig, (New-Object byte[] 0)); $ke = "RESTAURATION ÉCHOUÉE : $tRc"
    $aO = [string[]]@('read', '--drive=A', '--revs=3', "`"$rOrig`""); $fO = 'Le fichier « original-lu.scp » est vide ou incomplet : ne l''utilisez pas.'
    Start-RdCmd $aO $rHg -rst (New-RdRestore 'read' 0); $script:BlRes = ''; Get-RdBad 'original' (Get-RdMsg $tRs '0.1' $fO) (($tRl -f 125, '0.1') + " $fO")
    if ("$($script:BlWhy -join ' , ')" -cne "etape 0 fail $tRc , rapport False $ke" -or $script:Restore -or -not (Test-Path -LiteralPath $rOrig) -or $script:BlRes -cne "$ke`n`nRien n'a été écrit : la disquette de destination n'a pas été touchée." -or (Get-LogCount $ke) -ne 1) { "original : « $($script:BlWhy -join ' , ') », « $($script:BlRes) »" }
    Start-RdCmd $rTmp $rHg -rst (New-RdRestore 'compare' 7); Get-RdBad 'relecture finale' (Get-RdMsg 'La copie est écrite, mais sa comparaison à l''original n''est pas faite.'); if ("$($script:BlWhy -join ' , ')" -cne "etape 7 fail $tRc , rapport False $ke" -or $script:Restore) { "relecture finale : « $($script:BlWhy -join ' , ') »" }
    # Verification de la disquette inseree, mode secteurs (deux pistes)
    $wh = 'gw ne répondait plus pendant la vérification de la disquette insérée : Studio l''a arrêté. Vérifiez le câble USB, l''alimentation du lecteur et la disquette.'; $wo = 'Aucune disquette lisible n''a été détectée dans le lecteur de destination.'
    $pr = @{ Raw = @('Reading c=0:h=0-1 revs=3', 'T0.0: AmigaDOS (11/11 sectors)', 'T0.1: AmigaDOS (11/11 sectors)'); K = 1 }
    Reset-Bl @{ 0 = $pr; 1 = @{ Raw = @('** FATAL ERROR:', 'No Index'); Code = 1 }; 2 = $pr }; $script:Restore = New-RdRestore 'wait' 2; $script:BlSound = 0; Start-RestoreProbe
    Get-RdBad 'verification' '' ($tRl -f 125, '0.0'); $r = $script:Restore; if (-not $r -or $r.Stage -cne 'wait' -or -not $r.Waiting -or $r.Hang -or -not ([string]$lblRsWait.Text).StartsWith("$wh`n") -or $script:BlSound -ne 1 -or $script:BlCmds.Count -ne 1) { "verification : $($r.Stage), « $($lblRsWait.Text) »" }
    $r.Waiting = $false; Start-RestoreProbe; Step-BlN 20; if ($script:BlCmds.Count -ne 2 -or -not $r.Waiting -or -not ([string]$lblRsWait.Text).StartsWith("$wo`n") -or $script:BlMsg.Count) { "seconde verification : « $($lblRsWait.Text) »" }
    $script:Restore = $null
}
Invoke-WpCase 'R23' 'prechauffage de l ecriture d une restauration, sur une copie et sur la disquette d origine, avec et sans controle : ni effacement ni ecriture, un avis, echec avec la cause, ni « Controle interrompu » ni « Reecrivez l image »' {
    . $rWaitF
    function Set-RsStep([int]$i, [string]$s, [string]$d = '') { $script:BlWhy.Add("etape $i $s $d".Trim()) }; function Show-Tab($t) { }; function Set-QualityStale([string]$w) { $script:BlQs += $w }
    function Write-RestoreReport([bool]$ok, [string]$v) { $script:BlWhy.Add("rapport $ok $v") }; function Show-RestoreResult([bool]$ok, [string]$t) { }; function Close-Restore { $script:Restore = $null }
    foreach ($oo in $false, $true) { foreach ($rg in 'n=8', 'n=8;seule') {
        $n = "original $oo, $rg"; Start-BlWarm 'k' $rg 1 @{ 0 = $rHg; 1 = $rHg }; $r = New-RdRestore 'write' 5; $r.OnOriginal = $oo; $script:Restore = $r; $script:BlQs = ''
        Get-RdBad $n (Get-RdMsg $tRw)
        if ($script:BlCmds.Count -ne 1 -or @($script:BlCmds | Where-Object { $_ -match '^(erase|write)' }).Count) { "$n : $($script:BlCmds -join ' , ')" }
        if ((Get-LogCount 'Contrôle après écriture interrompu.') -or @($script:FkLog | Where-Object { "$_" -match 'Réécrivez|n''est pas vérifié' }).Count) { "$n : journal « $($script:FkLog -join ' / ') »" }
        if ("$($script:BlWhy -join ' , ')" -cne "etape 5 fail $tRc , rapport False RESTAURATION ÉCHOUÉE : $tRc" -or $script:Restore -or $script:Rep -or $script:WriteWarm -or $script:TargetWritePending) { "$n : « $($script:BlWhy -join ' , ') »" }
        if ([string]$lblWCal.Text -cne 'Préchauffage interrompu : écriture annulée.' -or $script:BlQs -cne $(if ($rg -ceq 'n=8') { 'nowrite' } else { '' })) { "$n : libelle « $($lblWCal.Text) », page Qualite « $($script:BlQs) »" }
    } }
}
Invoke-WpCase 'R24' 'restauration, lecture bloquee sans etape suivante : cause exacte, dite une fois' {
    Start-RdCmd $rTmp $rHg -rst @{ Stage = 'read'; OnOriginal = $false }; $script:Chain.Clear(); Get-RdBad 'chaine vide' (Get-RdMsg $tRs)
    if ("$($script:BlWhy -join ' , ')" -cne "restauration : $tRc") { "« $($script:BlWhy -join ' , ') »" }
}
Invoke-WpCase 'R25' 'prechauffage d une calibration, vraie Invoke-CalibWarmup, a sa derniere lecture ou a poursuivre : aucune passe, aucune autre lecture' {
    . (Export-TmFunctions (Get-FkMod $Wt '270') @($rStopF + 'Invoke-CalibWarmup') 'calib')
    function New-CalibPass { $script:BlWhy.Add('passe lancee'); Start-Gw $eOne }; function Update-CalibProgress { }
    foreach ($min in 1, 5) {
        Reset-Bl @{ 0 = $rHg; 1 = $rHg }; $c = New-RdCal 'warmup' 0 @{ WarmArgs = $rTmp; WarmScp = (Join-Path $script:TempDir 'prechauffage.scp'); WarmReads = 0; WarmFails = 0; WarmFailRun = 0; WarmReadStart = $null; WarmSkip = $false }; $c.WarmSec = 60 * $min
        $script:Cal = $c; $script:CalResume = $null; Invoke-CalibWarmup; if (-not $script:GwSoft -or $script:Chain.Count -ne 1) { "$min min : lecture douce $($script:GwSoft), etapes $($script:Chain.Count)" }
        Get-RdBad "$min min" (Get-RdMsg $tRs); if ($script:BlWhy.Count -or $script:BlCmds.Count -ne 1 -or $script:Cal -or $script:CalResume) { "$min min : « $($script:BlWhy -join ' , ') », $($script:BlCmds -join ' , ')" }
    }
    $script:CalResume = $null
}
Invoke-WpCase 'R26' 'mesure de qualite, continue comprise : boucle arretee, resultat perime, ni analyse ni mesure suivante' {
    function Set-QualityStale([string]$w) { $script:BlWhy.Add("perime $w"); $script:QualView.State = 'stale' }; function Start-AlignCycle { $script:BlWhy.Add('cycle suivant') }
    foreach ($lp in $true, $false) {
        Start-RdCmd $rTmp $rHg; $script:BlFull = $true; $script:AlignLoop = $lp; $script:QualView = @{ State = 'run'; Kind = 'measure' }
        Get-RdBad "continue $lp" (Get-RdMsg $tRs); if ("$($script:BlWhy -join ' , ')" -cne 'perime gwerror' -or $script:AlignLoop) { "continue $lp : « $($script:BlWhy -join ' , ') »" }
    }
}
Invoke-WpCase 'R27' 'restauration, gw non lance alors que l avis d un arret precedent attend encore : cause de cet arret, lecture ou effacement ; de meme quand un controle a deja un bilan ; sans avis : gw non lance' {
    # Stop-WriteCheck remplacee : la vraie arrete elle-meme la restauration ; ici, la cause que Reset-GwSequence donnerait apres elle
    function Stop-WriteCheck([switch]$GwError, [switch]$Erasing, [switch]$Warm) { $script:Rep = $null }
    foreach ($rd in $false, $true) { foreach ($c in @(@($tRc, 'avis de lecture', $tRc), @('', 'avis d effacement', $tC), @('', '', 'gw n''a pas pu être lancé'))) {
        Reset-Bl @{ 0 = @{ Fail = $true } }; $script:Restore = @{ Stage = 'write'; OnOriginal = $false }; if ($rd) { $script:Rep = @{ Round = 1 } }; $script:GwHangWhy = $c[0]; $script:GwHangMsg = $c[1]
        Start-Gw $rTmp; if ("$($script:BlWhy -join ' , ')" -cne "restauration : $($c[2])" -or $script:Restore -or $script:GwProc) { "bilan $rd, « $($c[1]) » : « $($script:BlWhy -join ' , ') »" }
    } }
    $script:GwHangMsg = ''; $script:GwHangWhy = ''
}
Invoke-WpCase 'R28' 'effacement bloque trois fois avant une ecriture pour le lecteur cible sans controle : la memoire en attente finit avec elle, dite une fois comme avec un controle, et les fichiers de la table par motif sont supprimes ; rien de cette ecriture n est dit a l arret d une lecture suivante' {
    $tI = 'Écriture pour le lecteur cible 0 interrompue : elle ne servira pas à recaler la courbe croisée A → 0.'; $h3 = @{ 0 = @{ K = 1 }; 1 = @{ K = 1 }; 2 = @{ K = 1 } }; $lw = $script:LastTargetWrites; $f = Join-Path $script:TempDir 'motif-essai.tmp'
    try {
        foreach ($c in @(@{ N = 'controle'; R = 'n=8'; P = $h3; K = 3 }, @{ N = 'sans controle'; R = 'n=8;seule'; P = $h3; K = 3 }, @{ N = 'rapide sans controle'; R = 'rapide;seule'; P = $h3; K = 3 }, @{ N = 'deuxieme passe'; R = 'n=8;seule'; P = @{ 1 = @{ K = 1 }; 2 = @{ K = 1 }; 3 = @{ K = 1 } }; K = 4 }, @{ N = 'relance reussie'; R = 'n=8;seule'; P = @{ 0 = @{ K = 1 } }; K = 0 }, @{ N = 'temoin sans blocage'; R = 'n=8;seule'; P = $null; K = 0 })) {
            $script:LastTargetWrites = @{}; Start-BlWrite 'k' $c.R $c.P; $n = $c.N; $chk = ($n -ceq 'controle'); if (-not $script:TargetWritePending -or [bool]$script:Rep -ne $chk -or $script:PatternPlan) { "$n : depart, memoire $([bool]$script:TargetWritePending), controle $([bool]$script:Rep), table $([bool]$script:PatternPlan)" }
            if ($c.K) { [System.IO.File]::WriteAllBytes($f, (New-Object byte[] 4)); $script:PatternPlan = @{ File = $f; Ref = ''; Tracks = @{} }; if ($chk) { $script:Rep.Pat = $script:PatternPlan } }      # table par motif : un fichier prepare
            Wait-BlEnd; Step-BlN 20; $l = @($script:FkLog | Where-Object { "$_" -ceq $tI }).Count
            if ($c.K) {
                if ($script:BlCmds.Count -ne $c.K -or $script:BlMsg.Count -ne 1 -or -not ([string]$script:BlMsg[0]).StartsWith("Effacement interrompu|OK|Warning|") -or (Get-LogCount 'Séquence interrompue : gw a retourné une erreur.') -ne 1) { "$n : $($script:BlCmds.Count) commandes, « $($script:BlMsg -join ' / ') »" }
                if ($script:TargetWritePending -or $l -ne 1 -or $script:LastTargetWrites.Count) { "$n : memoire en attente $([bool]$script:TargetWritePending), ligne $l fois, gardee $($script:LastTargetWrites.Count)" }
                if ($script:PatternPlan -or (Test-Path -LiteralPath $f)) { "$n : table par motif $([bool]$script:PatternPlan), fichier $(Test-Path -LiteralPath $f)" }
            } elseif ($l -or $script:TargetWritePending -or $script:LastTargetWrites.Count -ne 1 -or -not $script:LastTargetWrites.ContainsKey('A>0') -or [string]$script:LastTargetWrites['A>0'].Image -cne 'k.ipf') { "$n : ecriture finie non gardee, ligne $l fois" }
            # Lecture lancee ensuite, arretee par l utilisateur
            $script:FkLog.Clear(); $script:BlPlan = @{}; $script:BlPlan[$script:BlCmds.Count] = $rHg; Start-Gw $rTmp; Step-BlN 5; Invoke-BlStop; Step-BlN 10
            $x = @($script:FkLog | Where-Object { "$_" -match '^Écriture pour le lecteur cible' }); if ($x.Count) { "$n, lecture suivante arretee : « $($x -join ' / ') »" }
        }
    } finally { $script:LastTargetWrites = $lw }
}
# Fin en echec, sans blocage, d une ecriture pour le lecteur cible (12.16, lot b5). $c : N nom, I image, R reglages, P gw simule, K nombre
# de commandes attendu, L debut de la ligne de cause ; W prechauffage, B Bibliotheque. Un fichier de la table par motif est toujours prepare
$tIe = 'Écriture pour le lecteur cible 0 interrompue : elle ne servira pas à recaler la courbe croisée A → 0.'
function Get-EfBad($c) {
    $n = $c.N; $f = Join-Path $script:TempDir 'motif-essai.tmp'; $script:LastTargetWrites = @{}; $chk = (-not ([string]$c.R).Contains('seule'))
    if ($c.W) { Start-BlWarm $c.I $c.R 5 $c.P } elseif ($c.B) { Start-BlLibWrite $c.I $c.R $c.P } else { Start-BlWrite $c.I $c.R $c.P }
    if (-not $script:TargetWritePending -or [bool]$script:Rep -ne $chk) { "$n : depart, memoire $([bool]$script:TargetWritePending), controle $([bool]$script:Rep)"; return }
    $script:LastTargetWrites['B>1'] = @{ Image = 'autre.ipf' }      # memoire d une autre ecriture : gardee
    [System.IO.File]::WriteAllBytes($f, (New-Object byte[] 4)); $script:PatternPlan = @{ File = $f; Ref = ''; Tracks = @{} }; if ($chk) { $script:Rep.Pat = $script:PatternPlan }
    if (-not (Wait-Bl { -not $script:GwProc -and -not $script:GwPortRetry } 6000)) { "$n : sans fin" }
    if ($script:TargetWritePending -or $script:PatternPlan -or -not $script:FkLog.Contains($tIe)) { "$n : pas aussitot" }      # passage meme ou gw finit
    if (-not (Wait-BlQuiet) -or $script:BlCmds.Count -ne $c.K -or $script:Chain.Count -or $script:WriteQueue.Count -or $btnStop.Enabled) { "$n : $($script:BlCmds.Count) commandes, $($c.K) attendues, etapes $($script:Chain.Count), file $($script:WriteQueue.Count)" }
    if ((Get-LogCount $c.L) -ne 1 -or $script:GwHangMsg -or $script:BlMsg.Count) { "$n : cause $(Get-LogCount $c.L) fois, avis « $($script:BlMsg -join ' / ') »" }
    $l = @($script:FkLog | Where-Object { "$_" -ceq $tIe }).Count
    if ($script:TargetWritePending -or $l -ne 1) { "$n : memoire en attente $([bool]$script:TargetWritePending), ligne $l fois" }
    if ($script:LastTargetWrites.Count -ne 1 -or -not $script:LastTargetWrites.ContainsKey('B>1')) { "$n : memoires « $(@($script:LastTargetWrites.Keys) -join ', ') »" }
    if ($script:PatternPlan -or (Test-Path -LiteralPath $f)) { "$n : table par motif $([bool]$script:PatternPlan), fichier $(Test-Path -LiteralPath $f)" }
    # Lecture lancee ensuite, arretee par l utilisateur
    $script:OpOverride = $null; $script:FkLog.Clear(); $script:BlPlan = @{}; $script:BlPlan[$script:BlCmds.Count] = $rHg; Start-Gw $rTmp; Step-BlN 5; Invoke-BlStop; Step-BlN 10
    $x = @($script:FkLog | Where-Object { "$_" -match '^Écriture pour le lecteur cible' }); if ($x.Count) { "$n, lecture suivante arretee : « $($x -join ' / ') »" }
}
$tSq = 'Séquence interrompue : gw a retourné une erreur.'; $tPl = 'ERREUR : Greaseweazle déconnecté'; $pt2 = @{ Port = $true }
function Invoke-EfCases($cases) { $lw = $script:LastTargetWrites; try { foreach ($c in $cases) { Get-EfBad $c } } finally { $script:LastTargetWrites = $lw; $script:OpOverride = $null } }
$c1 = @{ Cut = 3; Code = 1 }; $pr = @{ Cut = 1; Last = $eP }; $cfE = @{ Cut = 30; Last = 'Command Failed: EraseFlux: No Index' }; $cfW = @{ Cut = 30; Last = 'Command Failed: WriteFlux: No Index' }
$tIn = 'ERREUR : opération incomplète'; $tEf = 'ERREUR : l''effacement a échoué'; $tE1 = '<<< Terminé (code retour : 1, '; $sL = 'n=8;seule'; $sR1 = 'rapide;seule'; $sRapNc = 'rapide;sans;seule'
$efT = 'avant une ecriture pour le lecteur cible sans controle : memoire en attente retiree et ligne ecrite aussitot, une fois, fichiers de la table par motif supprimes, aucune commande ensuite, rien de cette ecriture a l arret d une lecture suivante'
Invoke-WpCase 'R29' "effacement en echec, code non nul, $efT" {
    Invoke-EfCases @(@{ N = 'lente'; I = 'k'; R = $sL; P = @{ 0 = $c1 }; K = 1; L = $tSq }, @{ N = 'deuxieme passe'; I = 'k'; R = $sL; P = @{ 1 = $c1 }; K = 2; L = $tSq }, @{ N = 'rapide'; I = 'o'; R = $sR1; P = @{ 0 = $c1 }; K = 1; L = $tSq },
        @{ N = 'Bibliotheque'; I = 'k'; R = $sL; P = @{ 0 = $c1 }; K = 1; L = $tSq; B = $true })
}
Invoke-WpCase 'R30' "effacement en echec avec le code 0, disquette protegee ou « Command Failed », $efT" {
    Invoke-EfCases @(@{ N = 'protegee, lente'; I = 'k'; R = $sL; P = @{ 0 = $pr }; K = 1; L = $p1 }, @{ N = 'protegee, rapide'; I = 'o'; R = $sR1; P = @{ 0 = $pr }; K = 1; L = $p1 }, @{ N = 'protegee, Bibliotheque'; I = 'o'; R = $sR1; P = @{ 0 = $pr }; K = 1; L = $p1; B = $true },
        @{ N = 'autre cause, deuxieme passe'; I = 'o'; R = $sL; P = @{ 1 = $cfE }; K = 2; L = $tEf })
}
Invoke-WpCase 'R31' "port perdu deux fois a l effacement ou au prechauffage, $efT" {
    Invoke-EfCases @(@{ N = 'lente'; I = 'k'; R = $sL; P = @{ 0 = $pt2; 1 = $pt2 }; K = 2; L = $tPl }, @{ N = 'rapide'; I = 'o'; R = $sR1; P = @{ 0 = $pt2; 1 = $pt2 }; K = 2; L = $tPl }, @{ N = 'prechauffage'; I = 'k'; R = $sL; P = @{ 0 = $pt2; 1 = $pt2 }; K = 2; L = $tPl; W = $true })
}
Invoke-WpCase 'R32' 'gw write de l image en echec sans blocage et sans controle, derniere commande comprise : memoire retiree une fois, fichiers de la table par motif supprimes' {
    Start-BlWrite 'k' $sL $null; Wait-BlEnd; $z = $script:BlCmds.Count - 1; if (-not $script:BlCmds[$z].StartsWith('write') -or -not $script:BlCmds[$z - 1].StartsWith('write')) { 'deux commandes write attendues a la fin' }
    Invoke-EfCases @(@{ N = 'code 1'; I = 'o'; R = $sRapNc; P = @{ 0 = $c1 }; K = 1; L = $tE1 }, @{ N = 'code 0'; I = 'o'; R = $sRapNc; P = @{ 0 = $cfW }; K = 1; L = $tIn }, @{ N = 'port'; I = 'o'; R = $sRapNc; P = @{ 0 = $pt2; 1 = $pt2 }; K = 2; L = $tPl },
        @{ N = 'premiere tete'; I = 'k'; R = $sL; P = @{ ($z - 1) = $c1 }; K = $z; L = $tSq }, @{ N = 'seconde tete'; I = 'k'; R = $sL; P = @{ $z = $c1 }; K = $z + 1; L = $tE1 })
}
Invoke-WpCase 'R33' 'temoin : effacement en echec sans blocage avant une ecriture avec controle : memoire retiree une seule fois' {
    Invoke-EfCases @(@{ N = 'code 1'; I = 'k'; R = 'n=8'; P = @{ 0 = $c1 }; K = 1; L = $tSq }, @{ N = 'protegee'; I = 'k'; R = 'n=8'; P = @{ 0 = $pr }; K = 1; L = $p1 }, @{ N = 'port'; I = 'o'; R = 'rapide'; P = @{ 0 = $pt2; 1 = $pt2 }; K = 2; L = $tPl })
}
Invoke-WpCase 'R34' 'temoin : ecriture saine gardee, rien en attente ; ensuite, une commande en echec d une autre operation (effacement des Outils, lecture suivie d une analyse, passe d une calibration) ne la dit pas interrompue' {
    $lw = $script:LastTargetWrites
    try {
        foreach ($c in @(@{ N = 'effacement, code 1'; A = $eOne; P = $c1 }, @{ N = 'effacement, protegee'; A = $eOne; P = $pr }, @{ N = 'lecture'; A = $rTmp; P = @{ Raw = @('x'); Code = 1 }; Next = $true }, @{ N = 'calibration'; A = $eOne; P = $c1; Next = $true; Cal = $true }, @{ N = 'calibration, protegee'; A = $eOne; P = $pr; Next = $true; Cal = $true })) {
            $script:LastTargetWrites = @{}; Start-BlWrite 'k' $sL $null; Wait-BlEnd; if ($script:TargetWritePending -or -not $script:LastTargetWrites.ContainsKey('A>0') -or $script:FkLog.Contains($tIe)) { "$($c.N) : ecriture saine non gardee" }
            Reset-Bl @{ 0 = $c.P }; if ($c.Cal) { $script:Cal = @{ Mode = 'full'; PassesDone = 0 } }; $null = New-ProgPlan @(, $c.A); if ($c.Next) { $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }) }
            Start-Gw $c.A; [void](Wait-BlQuiet 60); if ($script:BlCmds.Count -ne 1 -or $script:GwProc -or $script:BlWhy.Contains('etape suivante')) { "$($c.N) : $($script:BlCmds.Count) commandes" }
            if ($script:FkLog.Contains($tIe) -or -not $script:LastTargetWrites.ContainsKey('A>0')) { "$($c.N) : ecriture dite interrompue ou memoire retiree" }
        }
    } finally { $script:LastTargetWrites = $lw; Reset-Bl $null }
}
Invoke-WpCase 'R35' 'temoin : lecture de prechauffage en erreur toleree (code 1), sans controle : table par motif et memoire gardees, ecriture faite, jamais dite interrompue' {
    $lw = $script:LastTargetWrites; $f = Join-Path $script:TempDir 'motif-essai.tmp'
    try {
        $script:LastTargetWrites = @{}; Start-BlWarm 'k' $sL 1 @{ 0 = @{ Raw = $sRl; Code = 1 } }
        [System.IO.File]::WriteAllBytes($f, (New-Object byte[] 4)); $script:PatternPlan = @{ File = $f; Ref = ''; Tracks = @{} }
        [void](Wait-Bl { $script:BlCmds.Count -ge 2 } 6000)
        if ($script:BlCmds.Count -lt 2 -or -not $script:TargetWritePending -or -not $script:PatternPlan -or -not (Test-Path -LiteralPath $f)) { "apres la lecture : $($script:BlCmds.Count) commandes, memoire $([bool]$script:TargetWritePending), table $([bool]$script:PatternPlan)" }
        [void](Wait-Bl { -not $script:GwProc -and -not $script:GwPortRetry -and $script:Chain.Count -eq 0 -and $script:WriteQueue.Count -eq 0 } 9000)      # lectures de prechauffage suivantes comprises
        $z = $script:BlCmds[$script:BlCmds.Count - 1]
        if ($script:FkLog.Contains($tIe) -or -not $script:LastTargetWrites.ContainsKey('A>0') -or -not $z.StartsWith('write') -or $script:TargetWritePending) { "fin : ligne $($script:FkLog.Contains($tIe)), gardee $($script:LastTargetWrites.ContainsKey('A>0')), derniere commande « $z »" }
    } finally { if ($script:PatternPlan) { Remove-PatternFiles }; $script:LastTargetWrites = $lw; Reset-Bl $null }
}
Invoke-WpCase 'R36' 'restauration sans controle, effacement en echec sans blocage : restauration arretee une seule fois, memoire en attente retiree et ligne ecrite aussitot' {
    $lw = $script:LastTargetWrites
    try {
        foreach ($c in @(@{ N = 'code 1'; P = @{ 0 = $c1 } }, @{ N = 'protegee'; P = @{ 0 = $pr } }, @{ N = 'port'; P = @{ 0 = $pt2; 1 = $pt2 } })) {
            $script:LastTargetWrites = @{}; Start-BlWrite 'k' $sL $c.P; $script:Restore = @{ Stage = 'write'; OnOriginal = $false }
            [void](Wait-Bl { -not $script:GwProc -and -not $script:GwPortRetry } 6000); $l = @($script:FkLog | Where-Object { "$_" -ceq $tIe }).Count
            if ($script:BlWhy.Count -ne 1 -or $script:Restore -or $script:TargetWritePending -or $l -ne 1) { "$($c.N) : « $($script:BlWhy -join ' / ') », memoire $([bool]$script:TargetWritePending), ligne $l fois" }
        }
    } finally { $script:LastTargetWrites = $lw; Reset-Bl $null }
}
Invoke-WpCase 'R37' 'temoin : autre ecriture lancee apres un effacement en echec : la precedente n est pas redite interrompue, la nouvelle est gardee' {
    $lw = $script:LastTargetWrites
    try {
        $script:LastTargetWrites = @{}; Start-BlWrite 'k' $sL @{ 0 = $c1 }; Wait-BlEnd; Start-BlWrite 'o' $sL $null; Wait-BlEnd
        if ($script:FkLog.Contains($tIe) -or -not $script:LastTargetWrites.ContainsKey('A>0') -or $script:TargetWritePending) { "ligne $($script:FkLog.Contains($tIe)), gardee $($script:LastTargetWrites.ContainsKey('A>0'))" }
    } finally { $script:LastTargetWrites = $lw; Reset-Bl $null }
}
Invoke-WpCase 'R14' 'comparaison : echec avec la cause, images jamais comparees' {
    Start-RdCmd $rTmp $rHg; $txtCmpResult.Text = 'Comparaison en cours...'; Get-RdBad 'comparaison' (Get-RdMsg $tRs); if ($txtCmpResult.Text -cne "ÉCHEC : $tRc" -or $script:BlWhy.Count) { "« $($txtCmpResult.Text) », $($script:BlWhy -join ' , ')" }; $txtCmpResult.Text = ''
}
Invoke-WpCase 'R15' 'fichier de sortie : nomme quand il est a l utilisateur, options de gw retirees, serie .raw ; tu quand il est temporaire' {
    if (-not (Get-Command Get-GwReadFileText -ErrorAction SilentlyContinue)) { 'fonction absente'; return }
    $v = 'Le fichier « {0} » est vide ou incomplet : ne l''utilisez pas.'; $td = ([string]$script:TempDir).TrimEnd('\')
    foreach ($c in @(@("`"$img\jeu lu.adf`"", ($v -f 'jeu lu.adf')), @('x.scp', ($v -f 'x.scp')), @("`"$img\x.scp::opt=1`"", ($v -f 'x.scp')), @("`"$img\disque00.0.raw`"", 'La série de fichiers « disque00.0.raw » est incomplète : ne l''utilisez pas.'), @("`"$td\x.scp`"", ''), @("`"$($td.ToUpper())\x.scp`"", ''), @("`"${td}2\x.scp`"", ($v -f 'x.scp')), @('', ''))) {
        $script:GwLastArgs = [string[]]@('read', '--drive=A', $c[0]); $t = [string](Get-GwReadFileText); if ($t -cne $c[1]) { "$($c[0]) : « $t »" }
    }
}
Invoke-WpCase 'R16' 'lecture lancee par l utilisateur : fichier nomme au journal et dans l avis, jamais supprime ; barre d etat en echec' {
    $f = Join-Path $img 'a-lire.adf'; [System.IO.File]::WriteAllBytes($f, (New-Object byte[] 0)); $a = [string[]]@('read', '--drive=A', '--revs=3', "`"$f`""); $v = 'Le fichier « a-lire.adf » est vide ou incomplet : ne l''utilisez pas.'
    Reset-Bl @{ 0 = $rHg }; $null = New-ProgPlan @(, $a); Start-Gw $a; Get-RdBad 'onglet Lecture' (Get-RdMsg $tRs '0.1' $v) (($tRl -f 125, '0.1') + " $v"); if (-not (Test-Path -LiteralPath $f) -or (Get-Item -LiteralPath $f).Length) { 'fichier touche' }; if (-not ([string]$stOp.Text).StartsWith('Lecture en échec (code -1)')) { "barre « $($stOp.Text) »" }
    Remove-Item -LiteralPath $f
}
Invoke-WpCase 'R17' 'controle d une restauration sur la disquette d origine, une piste effacee et non reecrite : pistes a retablir, sans « relancez » ni « MESURER LA DISQUETTE »' {
    Start-BlCheck @('1.0', '2.1') @{}; Wait-BlEnd; Set-BlReadHang; $script:Restore = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }; $script:EraseLog = @{ Owner = 'check'; Round = 1; Erased = @{ '2.1' = $true }; Written = @{} }
    $p = $script:GwProc; [void](Wait-Bl { $p.Kills } 1500); Step-BlN 50; $lo = "Pistes de la disquette d'origine effacées et non réécrites : 2.1. Leur contenu est dans l'image lue orig.scp : écrivez cette image sur la disquette pour les rétablir. Ne relancez pas la restauration sur cette disquette : elle relirait des pistes vierges."
    $w = Get-RdMsg $tRd '0.1' '' "$lo`n`nVérifiez le câble USB, l'alimentation du lecteur et la disquette avant de rétablir ces pistes."
    if ($p.Kills -ne 1 -or $script:BlMsg.Count -ne 1 -or $script:BlMsg[0] -cne $w -or $script:Rep) { "$($script:BlMsg.Count) avis, « $($script:BlMsg[0]) »" }; $script:Restore = $null; $script:EraseLog = $null
}
$oNo = "Ne relancez pas la restauration sur cette disquette. Le contenu de la disquette d'origine est dans l'image lue orig.scp."
$oKs = "Pour la réécrire, choisissez cette image dans l'onglet Écriture et tapez « c=0-1 » dans le champ Pistes ; n'écrivez pas les autres pistes."
$oCa = "Si la disquette d'origine est dans le lecteur, une partie de ses pistes a reçu une écriture d'essai : ne relancez pas la restauration sur elle. Son contenu est dans l'image lue orig.scp : écrivez cette image pour la rétablir."
function New-OrRst([string]$stage, [bool]$orig = $true, $more = @{}) { $r = @{ Stage = $stage; OnOriginal = $orig; Orig = 'C:\x\orig.scp' }; foreach ($k in $more.Keys) { $r[$k] = $more[$k] }; return $r }
Invoke-WpCase 'R38' 'lecture bloquee, disquette d origine d une restauration ecrite en entier (controle, comparaison) ou calibree : image lue nommee, jamais « relancez l operation » ; rien d ecrit, ou une copie : « relancez » reste permis' {
    foreach ($ks in $false, $true) {
        Start-BlCheck @('1.0', '2.1') @{}; Wait-BlEnd; Set-BlReadHang; $script:EraseLog = $null; $script:WriteOpen = ''
        $script:Restore = New-OrRst 'write' $true $(if ($ks) { @{ KeepSpec = 'c=0-1' } } else { @{} })
        Get-RdBad "controle, champ Pistes $ks" (Get-RdMsg $tRd '0.1' '' (@(@($oNo, $(if ($ks) { $oKs }), $tRk) | Where-Object { $_ }) -join "`n`n")); if ($script:Rep) { 'controle encore en cours' }; $script:Restore = $null
    }
    $w = 'La copie est écrite, mais sa comparaison à l''original n''est pas faite.'
    Start-RdCmd $rTmp $rHg -rst (New-OrRst 'compare'); Get-RdBad 'comparaison' (Get-RdMsg $w '0.1' '' "$oNo`n`n$tRk")
    Start-RdCmd $rTmp $rHg -rst (New-OrRst 'compare' $false); Get-RdBad 'comparaison, copie' (Get-RdMsg $w)
    Start-RdCmd $rTmp $rHg -cal (New-RdCal 'coarse' 0) -rst (New-OrRst 'write'); Get-RdBad 'calibration' (Get-RdMsg $tRs '0.1' '' "$oCa`n`n$tRk")
    Start-RdCmd $rTmp $rHg -cal (New-RdCal 'coarse' 0) -rst (New-OrRst 'write' $false); Get-RdBad 'calibration, copie' (Get-RdMsg $tRs)
    Start-RdCmd $rTmp $rHg -cal (New-RdCal 'warmup' 0) -rst (New-OrRst 'write'); Get-RdBad 'prechauffage de la calibration' (Get-RdMsg $tRs)
    # Texte seul : prechauffage de l ecriture, calibration deja faite sur cette disquette ou sur une disquette sacrifiee ; prechauffage
    # d une calibration B ; nouvel essai
    $rt = @{ Retests = 1; RtVLast = 2; Units = @(@{ RtPre = @{} }) }
    foreach ($c in @(@{ N = 'apres une calibration'; W = $true; R = @{ Calib = 'aucune' }; T = $oCa }, @{ N = 'apres une calibration sacrifiee'; W = $true; R = @{ Calib = 'aucune'; CalibDone = $true }; T = '' }, @{ N = 'sans calibration'; W = $true; R = @{}; T = '' },
                     @{ N = 'calibration B'; C = (New-RdCal 'warmup' 0); B = $true; R = @{}; T = $oCa }, @{ N = 'nouvel essai'; C = (New-RdCal 'verify' 1 $rt); R = @{}; T = $oCa })) {
        Reset-Bl $null; $script:Restore = New-OrRst 'write' $true $c.R; $script:Cal = $c.C; if ($c.W) { $script:WriteWarm = @{ T0 = 1 } }; if ($c.B) { $script:CalRedo = @{ Stage = 'running' } }
        $t = [string](Get-GwReadStopText @{ Track = '0.1' } ''); $e = $(if ($c.T) { "$($c.T)`n`n$tRk" } else { $tRv }); if (-not $t.EndsWith("`n`n$e") -or ($c.T -and $t.Contains($tRv))) { "$($c.N) : « $t »" }
    }
    Reset-Bl $null
}
Invoke-WpCase 'S19' 'lecture muette avant sa premiere piste, disquette d origine d une restauration ecrite ou calibree : avis de 90 s sans « relancez » ; copie, ou rien d ecrit : texte d avant' {
    $ann = 'Reading c=0-3:h=0-1 revs=3'; $nr = "gw n'a rien affiché depuis {0} s (dernière ligne reçue : « {1} »). La commande continue ; si rien ne bouge, cliquez sur « Arrêter »."
    foreach ($c in @(@{ N = 'controle'; R = (New-OrRst 'write'); O = $true }, @{ N = 'comparaison'; R = (New-OrRst 'compare'); O = $true }, @{ N = 'calibration'; R = (New-OrRst 'write'); C = @{ Mode = 'full'; Stage = 'coarse' }; O = $true },
                     @{ N = 'copie'; R = (New-OrRst 'compare' $false) }, @{ N = 'lecture de l original'; R = (New-OrRst 'read' $false) }, @{ N = 'prechauffage'; R = (New-OrRst 'write'); W = @{ T0 = 1 } })) {
        Start-BlCmd $sR @{ Raw = @($ann, 'T0.0: Raw Flux (1 flux in 1 ms)'); Ann = $true } -cal $c.C -warm $c.W -rst $c.R; $run = [string]$stOp.Text; Step-BlN 460
        Get-BlSayBad $c.N ($(if ($c.O) { $nr } else { $tNl }) -f 90, $ann) $run 'run'; Reset-Bl $null
    }
}
$oCe = "Si la disquette d'origine est dans le lecteur, la calibration a peut-être déjà effacé ou réécrit une partie de ses pistes : ne relancez pas la restauration sur elle. Son contenu est dans l'image lue orig.scp : écrivez cette image pour la rétablir."
$oEl = { param([string[]]$er, [string[]]$wr) $e = @{ Owner = 'write'; Round = 0; Erased = @{}; Written = @{} }; foreach ($k in @($er)) { if ($k) { $e.Erased[$k] = $true } }; foreach ($k in @($wr)) { if ($k) { $e.Written[$k] = $true } }; return $e }
$oT0 = @('0.0', '1.0', '2.0', '3.0')      # premiere tete, effacee puis ecrite
function Start-OrErase($plan, $rst, $cal, $el) { Reset-Bl $plan; $null = New-ProgPlan @(, $eOne); $script:Restore = $rst; $script:Cal = $cal; $script:EraseLog = $el; $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }); Start-Gw $eOne }
function Get-OrEndBad([string]$n, [string]$want, [int]$cmds = 3) {
    # Fin d un effacement abandonne : un seul avis, texte exact, rien ensuite
    [void](Wait-Bl { $script:BlMsg.Count } 2000); Step-BlN 50
    if ($script:BlMsg.Count -ne 1 -or $script:BlMsg[0] -cne "Effacement interrompu|OK|Warning|$want") { "$n : $($script:BlMsg.Count) avis, « $($script:BlMsg[0]) »" }
    if (($cmds -and $script:BlCmds.Count -ne $cmds) -or $script:BlWhy.Contains('etape suivante') -or $btnStop.Enabled -or (Get-LogCount 'gw ne répondait plus depuis 15 s pendant l''effacement') -ne 2 -or (Get-LogCount $tS) -ne 1) { "$n : $($script:BlCmds.Count) commandes, $($script:BlWhy -join ' , ')" }
}
function Get-OrSayBad([string]$n, [string]$tail) {
    # Avis « aucune piste annoncee » : $tail, ce que le journal dit de faire ('' : « relancez », texte d avant) ; gw jamais arrete
    $p = $script:GwProc; $k = $script:BlCmds.Count; Step-BlN 200; $l = @(Get-BlSay)
    $w = "gw n'a rien affiché depuis 30 s et n'a annoncé aucune piste de cet effacement : il est peut-être bloqué. Studio ne l'arrête pas de lui-même. Si rien ne bouge, cliquez sur « Arrêter »" + $(if ($tail) { ".$tail" } else { ', puis relancez l''opération.' })
    $wb = 'gw ne répond pas : cliquez sur « Arrêter »' + $(if ($tail) { '' } else { ', puis relancez' })
    if ($l.Count -ne 1 -or $l[0] -cne $w) { "$n : $($l.Count) avis, « $($l -join ' / ') »" }; if ($stOp.Text -cne $wb) { "$n : barre « $($stOp.Text) »" }
    if ([string]$p.Args[0] -cne 'erase' -or $p.Kills -or $script:BlCmds.Count -ne $k) { "$n : $($p.Args[0]), $($p.Kills) arret(s)" }
}
$oK3 = @{ 0 = @{ K = 1 }; 1 = @{ K = 1 }; 2 = @{ K = 1 } }; $oKn = @{ 0 = @{ K = -1 } }
Invoke-WpCase 'S20' 'effacement abandonne apres trois blocages, disquette d origine calibree ou deja ecrite, aucune piste a retablir connue : jamais « relancez l operation », image lue nommee' {
    $w = "$($tN -f '0.0')`n`n$($tP -f '0.0')`n`n"
    foreach ($d in 0, 2) { Start-OrErase $oK3 (New-OrRst 'write') (New-RdCal 'coarse' $d); Get-OrEndBad "calibration, $d passe(s)" "$w$oCe`n`n$tRk" }
    # Prudence : aucun chemin connu n y mene, une piste annoncee etant toujours suivie (EraseLog)
    Start-OrErase $oK3 (New-OrRst 'write'); Get-OrEndBad 'deja ecrite, sans suivi des pistes' "$w$oNo`n`n$tRk"
    Start-OrErase $oK3 (New-OrRst 'write' $true @{ KeepSpec = 'c=0-1' }); Get-OrEndBad 'de meme, cylindres preserves' "$w$oNo`n`n$oKs`n`n$tRk"
    Reset-Bl $null
}
Invoke-WpCase 'S21' 'effacement sans aucune piste annoncee, disquette d origine calibree ou deja ecrite : journal et barre d etat sans « relancez », image lue nommee' {
    foreach ($d in 0, 2) { Start-OrErase $oKn (New-OrRst 'write') (New-RdCal 'coarse' $d); Get-OrSayBad "calibration, $d passe(s)" " $oCe $tRk" }
    Start-OrErase $oKn (New-OrRst 'write' $true @{ Calib = 'aucune' }) $null (& $oEl); Get-OrSayBad 'premier effacement apres une calibration sur elle' " $oNo $tRk"
    Start-OrErase $oKn (New-OrRst 'write') $null (& $oEl $oT0 $oT0); Get-OrSayBad 'seconde tete' " $oNo $tRk"
    Start-OrErase $oKn (New-OrRst 'write' $true @{ KeepSpec = 'c=0-1' }) $null (& $oEl $oT0 $oT0); Get-OrSayBad 'seconde tete, cylindres preserves' " $oNo $oKs $tRk"
    # Reecriture du controle : premier effacement de la passe, puis second, la premiere piste etant reecrite
    foreach ($nc in 0, $i2) { Start-BlCheck @('1.0', '2.1') @{ $nc = @{ K = -1 } }; $script:Restore = New-OrRst 'write'; if (-not (Wait-Bl { $script:BlCmds.Count -eq $nc + 1 } 200)) { "controle, commande $nc jamais lancee" }; Get-OrSayBad "controle, commande $nc" " $oNo $tRk" }
    Reset-Bl $null
}
Invoke-WpCase 'S22' 'temoins, effacement bloque ou sans piste annoncee : disquette d origine intacte, pistes a retablir, copie, hors restauration : textes d avant' {
    foreach ($m in @{}, @{ Calib = 'aucune'; CalibDone = $true }) { Start-OrErase $oKn (New-OrRst 'write' $true $m) $null (& $oEl); Get-OrSayBad "originale intacte, $($m.Count)" '' }
    Start-OrErase $oKn (New-OrRst 'write' $false) (New-RdCal 'coarse' 2); Get-OrSayBad 'copie, calibration' ''
    Start-OrErase $oKn (New-OrRst 'write' $false) $null (& $oEl $oT0 $oT0); Get-OrSayBad 'copie, seconde tete' ''
    Start-OrErase $oKn $null (New-RdCal 'coarse' 2); Get-OrSayBad 'calibration hors restauration' ''
    Start-OrErase $oKn $null; Get-OrSayBad 'hors restauration' ''
    $w = "$($tN -f '0.0')`n`n$($tP -f '0.0')`n`nVérifiez le câble USB et l'alimentation du lecteur, puis relancez l'opération. Si le blocage revient, insérez une disquette déjà enregistrée, cliquez sur « MESURER LA DISQUETTE », puis remettez votre disquette et relancez."
    Start-OrErase $oK3 (New-OrRst 'write' $false) (New-RdCal 'coarse' 2); Get-OrEndBad 'abandon, copie, calibration' $w
    Start-OrErase $oK3 $null (New-RdCal 'coarse' 2); Get-OrEndBad 'abandon, calibration hors restauration' $w
    Start-OrErase $oK3 $null; Get-OrEndBad 'abandon, hors restauration' $w
    # Piste annoncee par un effacement suivi : a retablir, texte de l etape 12q, au premier effacement comme a la reecriture du controle
    $lo = "Pistes de la disquette d'origine effacées et non réécrites : {0}. Leur contenu est dans l'image lue orig.scp : écrivez cette image sur la disquette pour les rétablir.$tNr`n`n$tOr"
    Start-OrErase $oK3 (New-OrRst 'write') $null (& $oEl); Get-OrEndBad 'abandon, premier effacement' "$($tN -f '0.0')`n`n$($lo -f '0.0')"
    Start-BlCheck @('1.0', '2.1') $oK3; $script:Restore = New-OrRst 'write'; Get-OrEndBad 'abandon, reecriture du controle' "$($tN -f '1.0')`n`n$($lo -f '1.0')"
    Reset-Bl $null
}
Invoke-WpCase 'S23' 'effacement sur la disquette d origine calibree, en anglais : avis de 30 s et abandon sans un mot de francais' {
    $script:Lang = 'en'
    try {
        Start-OrErase $oKn (New-OrRst 'write') (New-RdCal 'coarse' 0); Step-BlN 200; $a = [string]@($script:FkLog | Where-Object { "$_".Contains('orig.scp') })[0]
        Start-OrErase $oK3 (New-OrRst 'write') (New-RdCal 'coarse' 0); [void](Wait-Bl { $script:BlMsg.Count } 2000); $z = [string]$script:BlMsg[0]
    } finally { $script:Lang = 'fr'; Reset-Bl $null }
    foreach ($t in $a, $z) { if (-not $t.Contains('the calibration may already have erased or rewritten some of its tracks: do not start the restoration again on it. Its content is in the image read, orig.scp') -or $t -match '[éèêàùçÉ«»]|\{\d\}|start the operation again') { "« $t »" } }
}
function Start-OrLate([double]$ms, [bool]$ck, $rst, $cal) { Start-OrErase @{ 0 = @{ K = 1 } } $rst $cal; [void](Wait-Bl { $script:GwPortRetry }); Step-Bl $ms -Clock:$ck; Step-BlN 50 }
function Get-OrLateBad([string]$n, [string]$want) {
    # Relance annulee : une seule fenetre, texte exact, une seule commande gw, rien ensuite
    if ($script:BlMsg.Count -ne 1 -or $script:BlMsg[0] -cne "Effacement interrompu|OK|Warning|$want") { "$n : $($script:BlMsg.Count) avis, « $($script:BlMsg[0]) »" }
    if ($script:BlCmds.Count -ne 1 -or $script:BlWhy.Contains('etape suivante') -or $btnStop.Enabled -or @($script:FkLog | Where-Object { "$_".Contains('Relance de l''effacement annulée') -and "$_" -cne $want }).Count) { "$n : $($script:BlCmds.Count) commandes, journal « $($script:FkLog -join ' / ') »" }
}
$oLt = @(@{ N = 'veille'; Ms = 7200000; T = 'Relance de l''effacement annulée : trop de temps a passé depuis l''arrêt de gw (ordinateur en veille ?).' }, @{ N = 'horloge reculee'; Ms = -3600000; T = 'Relance de l''effacement annulée : l''heure de l''ordinateur a changé pendant l''attente.' })
$oLt += @{ N = 'horloge avancee'; Ms = 3600000; Ck = $true; T = $oLt[1].T }
Invoke-WpCase 'S24' 'relance d un effacement annulee (veille, heure du poste changee), disquette d origine calibree ou deja ecrite : jamais « relancez l operation », image lue nommee' {
    foreach ($c in $oLt) {
        $w = "$($c.T)`n`n$($tP -f '0.0')`n`n"
        foreach ($d in 0, 2) { Start-OrLate $c.Ms ([bool]$c.Ck) (New-OrRst 'write') (New-RdCal 'coarse' $d); Get-OrLateBad "$($c.N), calibration, $d passe(s)" "$w$oCe`n`n$tRk" }
        # Prudence, comme S20 : aucun chemin connu n y mene
        Start-OrLate $c.Ms ([bool]$c.Ck) (New-OrRst 'write' $true @{ KeepSpec = 'c=0-1' }); Get-OrLateBad "$($c.N), deja ecrite, cylindres preserves" "$w$oNo`n`n$oKs`n`n$tRk"
    }
    Reset-Bl $null
}
function Start-OrFail([string[]]$a, $plan, $rst, $cal, $el) { Reset-Bl $plan; $null = New-ProgPlan @(, $a); $script:Restore = $rst; $script:Cal = $cal; $script:EraseLog = $el; $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }); Start-Gw $a; [void](Wait-Bl { -not $script:GwProc -and -not $script:GwPortRetry } 600); Step-BlN 20 }
function Get-OrFailBad([string]$n, [string]$start, [string]$tail) {
    # Ligne d erreur ($start), une fois ; $tail, la ligne qui la suit et dit quoi faire, une fois ('' : « relancer » dans la ligne, texte d avant)
    $l = @($script:FkLog | Where-Object { "$_".StartsWith($start) }); $r = @($l | Where-Object { "$_" -match 'puis relance[rz]' }).Count
    if ($l.Count -ne 1 -or $r -ne [int](-not $tail)) { "$n : $($l.Count) ligne(s), « $($l -join ' / ') »" }
    $i = $(if ($l.Count) { $script:FkLog.IndexOf([string]$l[0]) } else { -1 })
    if ($tail -and ($i -lt 0 -or $i + 1 -ge $script:FkLog.Count -or [string]$script:FkLog[$i + 1] -cne $tail)) { "$n : ligne suivante « $($script:FkLog -join ' / ') »" }
    if (@($script:FkLog | Where-Object { "$_".Contains('orig.scp') }).Count -ne [int][bool]$tail) { "$n : image lue, « $($script:FkLog -join ' / ') »" }
    if ($script:BlWhy.Contains('etape suivante') -or $script:Chain.Count) { "$n : suite lancee" }
}
$oRd = [string[]]@('read', '--drive=A', '--revs=3', '"x.scp"'); $oWr = [string[]]@('write', '--drive=A', '--no-verify', '--tracks=c=0-3:h=0', '"x.adf"')
$oFl = @(@{ N = 'port perdu'; A = $eOne; P = @{ 0 = @{ Port = $true }; 1 = @{ Port = $true } }; L = 'ERREUR : Greaseweazle déconnecté' }, @{ N = 'effacement en echec'; A = $eOne; P = @{ 0 = @{ Cut = 2; Last = 'Command Failed: EraseFlux: No Index' } }; L = 'ERREUR : l''effacement a échoué' },
         @{ N = 'ecriture incomplete'; A = $oWr; P = @{ 0 = @{ Cut = 2 } }; L = 'ERREUR : opération incomplète' }, @{ N = 'lecture incomplete'; A = $oRd; P = @{ 0 = @{ Last = 'Reading c=0-79:h=0-1 revs=3' } }; L = 'ERREUR : opération incomplète'; Rd = $true })
Invoke-WpCase 'S25' 'port perdu deux fois, effacement en echec, commande incomplete avec le code 0, disquette d origine calibree ou deja ecrite : jamais « relancer », image lue nommee a la ligne suivante' {
    foreach ($c in $oFl) { foreach ($d in 0, 2) { Start-OrFail $c.A $c.P (New-OrRst 'write') (New-RdCal 'coarse' $d); Get-OrFailBad "$($c.N), calibration, $d passe(s)" $c.L "$oCe $tRk" } }
    # Seconde tete a effacer, relecture du controle, comparaison : disquette deja ecrite, rien a retablir
    foreach ($c in $oFl[0], $oFl[3]) { foreach ($s in 'write', 'compare') { Start-OrFail $c.A $c.P (New-OrRst $s) $null (& $oEl $oT0 $oT0); Get-OrFailBad "$($c.N), $s" $c.L "$oNo $tRk" } }
    Start-OrFail $eOne $oFl[0].P (New-OrRst 'write' $true @{ Calib = 'aucune' }) $null (& $oEl); Get-OrFailBad 'port perdu, premier effacement apres une calibration sur elle' $oFl[0].L "$oNo $tRk"
    Reset-Bl $null
}
Invoke-WpCase 'S26' 'temoins des memes arrets : copie, hors restauration, originale encore intacte, pistes a retablir, disquette protegee : textes d avant' {
    foreach ($c in $oFl) {
        Start-OrFail $c.A $c.P (New-OrRst 'write' $false) (New-RdCal 'coarse' 2); Get-OrFailBad "$($c.N), copie, calibration" $c.L ''
        Start-OrFail $c.A $c.P (New-OrRst 'write' $false) $null (& $oEl $oT0 $oT0); Get-OrFailBad "$($c.N), copie" $c.L ''
        Start-OrFail $c.A $c.P $null (New-RdCal 'coarse' 2); Get-OrFailBad "$($c.N), hors restauration" $c.L ''
    }
    foreach ($m in @{}, @{ Calib = 'aucune'; CalibDone = $true }) { Start-OrFail $eOne $oFl[0].P (New-OrRst 'write' $true $m) $null (& $oEl); Get-OrFailBad "port perdu, originale intacte, $($m.Count)" $oFl[0].L '' }
    Start-OrFail $oRd $oFl[0].P (New-OrRst 'write') (New-RdCal 'warmup' 0); Get-OrFailBad 'port perdu, prechauffage de la calibration' $oFl[0].L ''
    # Pistes a retablir : dites par la fin de la restauration (Fail-Restore, 300), pas ici
    foreach ($c in $oFl[0], $oFl[1]) { Start-OrFail $c.A $c.P (New-OrRst 'write') $null (& $oEl @('3.1')); $l = @($script:FkLog | Where-Object { "$_".StartsWith($c.L) }); if ($l.Count -ne 1 -or $l[0] -match 'relance[rz]' -or @($script:FkLog | Where-Object { "$_".Contains('orig.scp') }).Count) { "$($c.N), pistes a retablir : « $($script:FkLog -join ' / ') »" } }
    Start-OrFail $eOne @{ 0 = @{ Cut = 1; Last = $eP } } (New-OrRst 'write') (New-RdCal 'coarse' 0); if (@($script:FkLog | Where-Object { "$_" -ceq $p2 }).Count -ne 1 -or @($script:FkLog | Where-Object { "$_".Contains('orig.scp') }).Count) { "protegee : « $($script:FkLog -join ' / ') »" }
    foreach ($c in $oLt) { foreach ($rst in (New-OrRst 'write' $false), $null) { Start-OrLate $c.Ms ([bool]$c.Ck) $rst (New-RdCal 'coarse' 2); Get-OrLateBad "$($c.N), restauration $([bool]$rst)" "$($c.T) Vérifiez la disquette, puis relancez l'opération.`n`n$($tP -f '0.0')" } }
    Reset-Bl $null
}
Invoke-WpCase 'R39' 'calibration rapide, puis prechauffage bloque, effacement abandonne ou disquette protegee : « operation interrompue », une fois, jamais « ecriture terminee »' {
    function Update-PrecompForImage([string]$f) { }
    $sp = $cmbWProfile.SelectedIndex
    try {
        foreach ($n in 'prechauffage', 'effacement', 'protegee') {
            if ($n -ceq 'prechauffage') { Start-BlWarm 'k' 'n=8;seule' 1 @{ 0 = $rHg } } elseif ($n -ceq 'effacement') { Start-BlWrite 'o' 'rapide;seule' @{ 0 = @{ K = 1 }; 1 = @{ K = 1 }; 2 = @{ K = 1 } } } else { Start-BlWrite 'o' 'rapide;seule' @{ 0 = @{ Cut = 1; Last = $eP } } }
            $script:BlFull = $true; $script:LevelFieldsPending = $true; $cmbWProfile.SelectedIndex = 0; if (-not (Wait-Bl { -not $script:LevelFieldsPending } 3000)) { "$n : champs jamais remis" }; Step-BlN 20
            $i = Get-LogCount 'Calibration rapide : opération interrompue, champs --precomp'; $t = Get-LogCount 'Calibration rapide : écriture'; if ($i -ne 1 -or $t -or @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count) { "$n : interrompue $i, ecriture $t, $($script:BlCmds.Count) commandes" }
        }
    } finally { $cmbWProfile.SelectedIndex = $sp; Reset-Bl $null }
}
function Get-EmBad([string]$n, [scriptblock]$do, [string]$msg) {
    # Ecriture demandee, puis premiere etape lancee : $msg, message attendu, seul, sans commande gw, calibration, mesure ni reste ; '' :
    # aucun message, une commande part
    Reset-Bl $null; Reset-FkState; Set-TmCurves $true; $script:FkTrace.Clear(); $script:WriteFactorNext = $null
    $r = & $do; $e = @(if ($r -is [hashtable]) { $r.F | Where-Object { "$_".StartsWith('ERREUR') } }); if ($e.Count) { "$n : $($e[0])" }
    if (-not $script:GwProc -and $script:Chain.Count) { Invoke-NextChainStep }
    $cal = @($script:FkTrace | Where-Object { "$_" -match '^(calibration|mesure|confirmation)' })
    if ($msg) {
        if ($script:BlMsg.Count -ne 1 -or $script:BlMsg[0] -cne "Erreur|OK|Warning|$msg") { "$n : $($script:BlMsg.Count) message(s) « $($script:BlMsg -join ' / ') »" }
        if ($script:BlCmds.Count -or $cal.Count) { "$n : lance $(@(@($cal) + @($script:BlCmds | Select-Object -First 1)) -join ' , ')" }
        if ($script:GwProc -or $script:Chain.Count -or $script:WriteQueue.Count -or $script:Rep -or $script:Cal -or $script:TargetWritePending -or $script:PatternPlan -or $script:AfterCalib -or $script:OpOverride) { "$n : reste etapes $($script:Chain.Count), file $($script:WriteQueue.Count), controle $([bool]$script:Rep)" }
    } elseif (@($script:BlMsg | Where-Object { "$_".Contains('0 octet') }).Count -or (-not $script:BlCmds.Count -and -not $cal.Count)) { "$n : $($script:BlCmds.Count) commandes, « $($script:BlMsg -join ' / ') »" }
}
function Start-EmQuick([switch]$Lib) {
    $cm = Get-Setting 'calMode'; Set-Setting 'calMode' 'level'
    try {
        if ($Lib) { Start-LibWrite 'fast' $script:EmSel }
        else { $txtWFile.Text = $script:EmF; $cmbWFmt.SelectedIndex = 0; $chkWSlow.Checked = $false; Update-WLevelUi; Start-WriteTabWrite }
    } finally { Set-Setting 'calMode' $cm }
}
$tEm = 'Le fichier image « {0} » est vide (0 octet), après une lecture interrompue par exemple. Rien n''est écrit : choisissez une autre image.'
Invoke-WpCase 'R18' 'image de 0 octet (ADF, SCP, IPF, nom avec crochets) : onglet, avec et sans mesure, « Soignee », « Test rapide », calibration automatique, Bibliotheque, ecriture sans prechauffage : un message, ni commande, ni calibration ; « Ce qui va se passer » le dit ; un octet : pas refusee ici' {
    foreach ($f in 'vide.adf', 'vide.scp', 'vide.ipf', 'vide [a1].adf') {
        $script:EmF = Join-Path $img $f; [System.IO.File]::WriteAllBytes($script:EmF, (New-Object byte[] 0)); $m = $tEm -f $f; $script:EmSel = @{ Path = $script:EmF; Source = $script:EmF; IsImage = $true }
        foreach ($rg in 'n=8', 'rapide', 'n=8;seule', 'rapide;sans;seule') { $script:EmR = $rg; Get-EmBad "$f, onglet $rg" { Invoke-TmCase @{ Img = $script:EmF; Reg = $script:EmR } '' -WriteOnly } $m }
        Get-EmBad "$f, onglet, mesure" { Invoke-TmCase @{ Img = $script:EmF; Reg = 'n=8'; Mes = $true } '' -WriteOnly } $m
        Get-EmBad "$f, onglet, lecteur cible" { Invoke-TmCase @{ Img = $script:EmF; Reg = 'n=8'; Mes = $true; Tgt = $true } '' -WriteOnly } $m
        # « Rapide » avec la calibration precomp au « Test rapide » : la mesure part de Start-WriteTabWrite ou de Start-PresetWrite
        Get-EmBad "$f, onglet, Test rapide" { Start-EmQuick } $m
        Get-EmBad "$f, Bibliotheque, Test rapide" { Start-EmQuick -Lib } $m
        Get-EmBad "$f, Soignee" { Invoke-TmCase @{ Img = $script:EmF; Reg = 'n=8'; Fn = 'slow' } '' -WriteOnly } $m
        Get-EmBad "$f, Soignee, lecteur a calibrer" { Invoke-TmCase @{ Img = $script:EmF; Reg = 'n=8'; Fn = 'slow'; NoOwn = $true } '' -WriteOnly } $m
        Get-EmBad "$f, ecriture sans prechauffage, comme a la fin d une calibration" { $txtWFile.Text = $script:EmF; Start-ImageWrite -NoWarmup } $m
        foreach ($md in 'fast', 'slow', 'custom') {
            $script:EmM = $md; $script:WTabNotice = ''; Get-EmBad "$f, Bibliotheque $md" { Start-LibWrite $script:EmM $script:EmSel } $m
            if (-not ([string]$script:WTabNotice).StartsWith('Bibliothèque : rien n''a été écrit. ')) { "$f, Bibliotheque $md : avis de fin « $($script:WTabNotice) »" }
        }
        $txtWFile.Text = $script:EmF; $p = Get-WritePlan; if ([string]$p.Refuse -cne $m) { "$f : « Ce qui va se passer » : « $($p.Refuse) »" }
        $script:Lang = 'en'; try { $t = [string](Get-WritePlan).Refuse } finally { $script:Lang = 'fr' }; if ($t -cne "The image file `"$f`" is empty (0 bytes), after an interrupted read for example. Nothing is written: choose another image.") { "$f : anglais « $t »" }
        if (-not (Test-Path -LiteralPath $script:EmF) -or (Get-Item -LiteralPath $script:EmF).Length) { "$f : fichier touche" }
    }
    $script:EmF = Join-Path $img 'un-octet.adf'; [System.IO.File]::WriteAllBytes($script:EmF, (New-Object byte[] 1))
    $script:EmSel = @{ Path = $script:EmF; Source = $script:EmF; IsImage = $true }      # « Rapide » : « Soignee » la refuse pour une autre raison (faces inconnues)
    Get-EmBad 'un octet, onglet' { Invoke-TmCase @{ Img = $script:EmF; Reg = 'rapide' } '' -WriteOnly } ''; Get-EmBad 'un octet, Bibliotheque' { Start-LibWrite 'fast' $script:EmSel } ''
    $txtWFile.Text = $script:EmF; if ([string](Get-WritePlan).Refuse) { "un octet : « $((Get-WritePlan).Refuse) »" }
    # Temoin : avec une image d un octet, « Test rapide » mene bien a une calibration rapide, par les deux chemins
    $script:EmF = Join-Path $img 'un-octet.ipf'; [System.IO.File]::WriteAllBytes($script:EmF, (New-Object byte[] 1)); $script:EmSel = @{ Path = $script:EmF; Source = $script:EmF; IsImage = $true }
    foreach ($lib in $false, $true) {
        $script:EmLib = $lib; Get-EmBad "un octet, Test rapide, Bibliotheque $lib" { Start-EmQuick -Lib:$script:EmLib } ''
        if (-not @($script:FkTrace | Where-Object { "$_".StartsWith('calibration rapide') }).Count) { "un octet, Test rapide, Bibliotheque $lib : pas de calibration rapide" }
    }
    Reset-Bl $null; Reset-FkState; $txtWFile.Text = ''; foreach ($f in 'vide.adf', 'vide.scp', 'vide.ipf', 'vide [a1].adf', 'un-octet.adf', 'un-octet.ipf') { Remove-Item -LiteralPath (Join-Path $img $f) }
}
Invoke-WpCase 'R20' 'lecture arretee, avis montre ou encore en attente, puis effacement bloque trois fois : titre, textes et cause de l effacement' {
    foreach ($wait in $false, $true) {
        Start-RdCmd $rTmp $rHg; $script:Chain.Clear(); $script:LevelFieldsPending = $wait; $p = $script:BlProcs[0]; if (-not (Wait-Bl { $p.Kills } 700)) { "attente $wait : pas d arret" }; Step-BlN 20
        if ($script:BlMsg.Count -ne [int](-not $wait) -or [bool]$script:GwHangMsg -ne $wait) { "attente $wait : $($script:BlMsg.Count) avis" }; $script:BlMsg.Clear()
        foreach ($i in 1..3) { $script:BlPlan[$i] = @{ K = 1 } }; $script:Cal = @{ Mode = 'full' }; $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }); Start-Gw $eOne; [void](Wait-Bl { -not $script:GwProc -and -not $script:GwPortRetry } 1000); $script:LevelFieldsPending = $false; Step-BlN 50
        if ($script:BlCmds.Count -ne 4 -or $script:BlMsg.Count -ne 1 -or -not ([string]$script:BlMsg[0]).StartsWith("Effacement interrompu|OK|Warning|$($tN -f '0.0')") -or "$($script:BlWhy -join ' , ')" -cne "calibration : $tC") { "attente $wait : $($script:BlCmds.Count) commandes, « $($script:BlMsg -join ' / ') », « $($script:BlWhy -join ' , ') »" }
        if ($wait -and @($script:FkLog | Where-Object { "$_".StartsWith(($tRm -f '0.1')) }).Count -ne 1) { 'avis en attente perdu' }
    }
}
Invoke-WpCase 'R19' 'lecture arretee, en anglais : aucun texte francais, tous les {n} remplaces ; couleur courante au journal' {
    $o = New-Object System.Collections.Generic.List[string]; $script:Lang = 'en'
    try {
        foreach ($c in @(@{ N = 'fichier'; A = $sR }, @{ N = 'serie'; A = [string[]]@('read', '--drive=A', '"y00.0.raw"') }, @{ N = 'prechauffage'; W = @{ T0 = 1 } }, @{ N = 'controle'; Rep = $true }, @{ N = 'copie'; Rs = @{ Stage = 'compare' } }, @{ N = 'nouvel essai'; Cal = @{ Mode = 'std'; Stage = 'verify'; Retests = 1; RtVLast = 2; Units = @(@{ RtPre = @{} }) } }, @{ N = 'original'; Rs = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' } })) {
            Reset-Bl $null; $script:GwLastArgs = $(if ($c.A) { $c.A } else { $rTmp }); $script:WriteWarm = $c.W; $script:Rep = $c.Rep; $script:Restore = $c.Rs; $script:Cal = $c.Cal; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '3.1' = $true }; Written = @{} }
            $script:GwHang = @{ Kind = 'read'; Max = 0; Track = '0.1'; Sec = 125; Disk = ''; Stuck = $false }; if (Test-GwHangEnd -1) { "$($c.N) : relance" }; if (-not $script:GwHangMsg) { "$($c.N) : aucun avis" }; $o.Add([string]$script:GwHangMsg); $o.Add([string]$script:GwHangWhy); $o.AddRange($script:FkLog)
        }
        foreach ($t in 'Lecture interrompue', 'gw ne répondait plus pendant la vérification de la disquette insérée : Studio l''a arrêté. Vérifiez le câble USB, l''alimentation du lecteur et la disquette.', 'Calibration rapide : opération interrompue, champs --precomp remis au profil de la référence (le profil décalé ne valait que pour cette disquette).') { $o.Add((T $t)) }
    } finally { $script:Lang = 'fr'; Reset-Bl $null }
    foreach ($l in $o) { if ($l -match '[éèêàùçÉ«»]|\{\d\}|\b(gw ne|piste|pendant|lecture|disquette|interrompue)\b') { $l } }
    foreach ($k in 'does not restart the read. The file "x.scp" is empty or incomplete: do not use it.', 'The file set "y00.0.raw" is incomplete', 'The planned write is cancelled: it had not started.', 'its check is not finished', 'has not been compared with the original', 'without the new trial', 'Studio erases and writes nothing afterwards.', 'the disk before restoring these tracks.', 'the disk, then start the operation again.', 'after track 0.1: Studio stopped it.', 'Read interrupted', 'while checking the inserted disk') { if (-not @($o | Where-Object { "$_".Contains($k) }).Count) { "absent : $k" } }
    $lc = $script:LogColors; $script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }
    try { foreach ($l in @(($tRl -f 125, '0.1'), [string]($script:I18n[$tRl] -f 125, '0.1'))) { $co = [string](Get-LogColor $l); if ($co -cne 'std') { "$co : « $l »" } } } finally { $script:LogColors = $lc }
}
Reset-Bl $null

# --- Y (12.16) : ecriture bloquee pendant une piste : arretee apres 120 s de silence, jamais relancee. Regle, puis suite de l arret :
# textes, minuteur, controle, calibration, restauration
$tYc = 'gw ne répondait plus pendant une écriture'; $tYi = 'Écriture interrompue : voir le journal.'
$y = @{
    a = "gw ne répondait plus depuis environ deux minutes pendant l'écriture de la piste {0}. Studio l'a arrêté et ne relance pas l'écriture."; i = 'La piste {0} est peut-être incomplète.'; s = "gw a annoncé la fin de cette commande au moment de l'arrêt."
    o = "Les autres pistes que gw n'avait pas encore atteintes gardent ce qu'elles contenaient avant cette écriture."; p = "Les autres pistes que gw n'avait pas encore atteintes gardent leur écriture précédente."; v = "Pistes effacées avant l'écriture et pas encore écrites, donc vierges : {0}."
    n = "La disquette n'est pas utilisable telle quelle."; c = "La disquette est peut-être complète, mais rien ne le garantit : ne l'utilisez pas sans la réécrire."; t = "La disquette contient une écriture d'essai incomplète."; m = "La mesure en cours est arrêtée : rien de cette passe n'est gardé."
    e = "Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis réécrivez l'image en entier."; w = "Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis relancez cette écriture avec le même champ Pistes (« {0} ») ; n'écrivez pas les autres pistes."
    r = "Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis relancez la restauration."; b = "Vérifiez le câble USB, l'alimentation du lecteur et la disquette avant de rétablir ces pistes."
    g = "Si la disquette d'origine est dans le lecteur, une partie de ses pistes a reçu une écriture d'essai : ne relancez pas la restauration sur elle. Son contenu est dans l'image lue orig.scp : écrivez cette image pour la rétablir."
    q = "Ne relancez pas la restauration sur cette disquette. Le contenu de la disquette d'origine est dans l'image lue orig.scp."; f = "Pour la réécrire, choisissez cette image dans l'onglet Écriture et tapez « {0} » dans le champ Pistes ; n'écrivez pas les autres pistes."
}
$yTmp = [string[]]@('write', '--drive=A', '--no-verify', '--tracks=c=0-3:h=0-1', "`"$(Join-Path $script:TempDir 'motif.scp')`"")
function Get-YHead([string]$k, [switch]$Sum) { return @(($y.a -f $k), $(if ($Sum) { $y.s } else { $y.i -f $k })) }
function Wait-YKill { $p = $script:GwProc; if (-not (Wait-Bl { $p.Kills } 700)) { throw "ecriture jamais arretee, piste $([string]$p.Lines[$p.Pos - 1])" } }
function Start-YWrite([string]$i, [string]$rg, [int]$nth = 1, [int]$k = 6, $late, [scriptblock]$set) {
    # Vraie ecriture, bloquee a sa $nth-ieme commande gw write, apres $k pistes (0 : toutes, bilan non recu), jusqu a l arret demande.
    # $set : etat pose au debut de cette commande. Rend la piste en cours
    Start-BlWrite $i $rg $null
    if (-not (Wait-Bl { $script:GwProc -and [string]$script:GwProc.Args[0] -ceq 'write' -and @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count -eq $nth })) { throw "$i $rg : pas de commande d ecriture $nth" }
    $p = $script:GwProc; $p.Stop = $(if ($k) { $k + 1 } else { $p.Lines.Count - 1 }); if ($late) { $p.Late = $late }; if ($set) { . $set }
    Wait-YKill; if ([string]$p.Lines[$p.Pos - 1] -match '^T(\d+\.\d+)') { return $Matches[1] }
}
function Get-YBlank([string]$trk) {
    # Pistes vierges d apres les lignes de gw : effacees, pas ecrites, sans la piste en cours ; '' : aucune
    $l = @(($script:FkLog -join "`n") -split '\r?\n'); $er = @{}; $wr = @{}
    foreach ($s in $l) { if ($s -match '^T(\d+\.\d+): Erasing') { $er[$Matches[1]] = 1 } elseif ($s -match '^T(\d+\.\d+): Writing') { $wr[$Matches[1]] = 1 } }
    $b = @($er.Keys | Where-Object { -not $wr.ContainsKey($_) -and $_ -cne $trk }); if ($b.Count) { return ($y.v -f (Format-TrackList (Sort-TrackKeys $b))) }
}
function Get-YBad([string]$n, [string]$trk, [string[]]$want, [switch]$Orig, [string]$At90 = '') {
    # Fin propre apres l arret demande : une demande, aucune commande ensuite, une ligne au journal, un avis exact, rien qui reste ; a 90 s,
    # l arret annonce une fois (-Orig : disquette d origine d une restauration ; $At90 : piste en cours alors, si gw en a annonce une autre)
    $p = @($script:BlProcs)[-1]; $c = $script:BlCmds.Count
    if (-not (Wait-BlQuiet)) { "$n : suite lancee : $(@($script:BlCmds)[$c..($script:BlCmds.Count - 1)] -join ' , ')" }
    if ($p.Kills -ne 1) { "$n : $($p.Kills) arrets" }
    $l = @($script:FkLog | Where-Object { "$_".StartsWith('gw ne répondait plus depuis') }); $x = "gw ne répondait plus depuis 120 s pendant l'écriture de la piste $trk : Studio l'a arrêté et ne relance pas l'écriture."; if ($l.Count -ne 1 -or $l[0] -cne $x) { "$n : journal « $($l -join ' / ') »" }
    $l = @(Get-BlSay); $x = $(if ($Orig) { $tNo } else { $tNw }) -f 90, $(if ($At90) { $At90 } else { $trk }), 120; if ($l.Count -ne 1 -or $l[0] -cne $x) { "$n : a 90 s « $($l -join ' / ') »" }
    $m = 'Écriture interrompue|OK|Warning|' + (@($want | Where-Object { $_ }) -join "`n`n"); if ($script:BlMsg.Count -ne 1 -or $script:BlMsg[0] -cne $m) { "$n : $($script:BlMsg.Count) avis, « $($script:BlMsg -join ' / ') »" }
    $l = @($script:FkLog | Where-Object { "$_" -cmatch 'Interrompu par l''utilisateur|Contrôle après écriture interrompu\.|Réécrivez l''image\.|relance l''effacement' }); if ($l.Count) { "$n : journal « $($l -join ' / ') »" }
    $l = @(foreach ($s in 'GwProc', 'GwPortRetry', 'GwHang', 'GwHangN', 'GwHangMsg', 'GwHangWhy', 'GwHangWr', 'GwHangShow', 'Rep', 'Cal', 'Restore', 'PatternPlan', 'TargetWritePending', 'WriteProg', 'WriteWarm', 'AfterCalib', 'GwVerifyFail', 'GwIsWrite') { if (Get-Variable -Scope Script -Name $s -ValueOnly -ErrorAction SilentlyContinue) { $s } })
    if ($l.Count -or $script:Chain.Count -or $script:WriteQueue.Count -or $btnStop.Enabled) { "$n : reste $($l -join ', '), etapes $($script:Chain.Count), file $($script:WriteQueue.Count), Arreter $($btnStop.Enabled)" }
}
Invoke-WpCase 'Y0' 'table de l application : une ligne par commande, effacement et lecture inchanges, ecriture : 120 s, aucune relance ; ecriture muette 10 min : une seule demande d arret, une commande' {
    $l = @($script:GwHangRows | ForEach-Object { "$($_.Verb) $($_.Not) $($_.Sec) $($_.PerRev) $($_.Max) $([bool]$_.Between) $([bool]$_.Open)" }); $w = @('erase --revs* 15 0 2 False False', 'read  120 1.5 0 True False', 'write --help 120 0 0 False True'); if (-not (Test-Same $l $w)) { "table : $($l -join ' / ')" }
    Start-BlCmd $sWr @{ K = 6 }; Step-BlN 3000; if ($script:BlProcs[0].Kills -ne 1 -or $script:BlCmds.Count -ne 1 -or $script:BlMsg.Count -ne 1) { "10 min : $($script:BlProcs[0].Kills) arret(s), $($script:BlCmds.Count) commande(s), $($script:BlMsg.Count) avis" }
}
Invoke-WpCase 'Y1' 'seuil : rien a 119,8 s de silence, arret a 120 s, une seule demande, repli Kill() ; regle seule : 119,9 s non, 120 s oui' {
    foreach ($kl in 'now', 'old', 'late') {
        Start-BlCmd $sWr @{ K = 6; Kill = $kl }; Step-BlN 599; if ($script:BlProcs[0].Kills) { "$kl : arret avant 120 s" }; Step-Bl; $h = $script:GwHang
        if ($script:BlProcs[0].Kills -ne 1 -or $h.Sec -ne 120 -or $h.Track -cne '2.1' -or $h.Kind -cne 'write' -or $h.Max) { "$kl : $($script:BlProcs[0].Kills) demande(s) a 120 s, $($h.Sec) s, piste $($h.Track)" }; Step-BlN 20; if ($script:BlProcs[0].Kills -ne 1 -or $script:GwProc) { "$kl : demande repetee, ou pas de fin" }
    }
    if (-not (Get-Command Get-GwHangRule -ErrorAction SilentlyContinue)) { 'fonction absente'; return }
    foreach ($c in @(@(119900.0, $false), @(119999.0, $false), @(120000.0, $true), @(600000.0, $true))) { $r = Get-GwHangRule $sWr 6 8 $c[0] "T2.1: Writing Track $sFx" $false; if ($r.Stop -ne $c[1] -or $r.Sec -ne 120 -or $r.Max -or $r.Track -cne '2.1' -or $r.Notice -cne 'write') { "regle, $($c[0]) ms : $($r.Stop), $($r.Sec) s, $($r.Max), « $($r.Notice) »" } }
}
Invoke-WpCase 'Y2' 'silence observe seulement : veille de 2 h, heure avancee ou reculee, passages manques : 1 s comptee au plus par passage ; une ligne a 119,8 s remet le compte a zero ; puis arret a l heure juste' {
    foreach ($j in @(@(7200000, 1), @(-3600000, 0))) { foreach ($ck in $false, $true) {
        Start-BlCmd $sWr @{ K = 6 }; Step-BlN 100; Step-Bl $j[0] -Clock:$ck; Step-BlN ((100 - $j[1]) * 5 - 1); if ($script:BlProcs[0].Kills) { "saut de $($j[0]) ms : arret trop tot" }; Step-BlN 2; if ($script:BlProcs[0].Kills -ne 1) { "saut de $($j[0]) ms : pas d arret" }
    } }
    Start-BlCmd $sWr @{ K = 6 }; for ($i = 0; $i -lt 119; $i++) { Step-Bl 5000 }; if ($script:BlProcs[0].Kills) { 'passages manques : arret trop tot' }; Step-Bl 5000; if ($script:BlProcs[0].Kills -ne 1) { 'passages manques : pas d arret' }
    Start-BlCmd $sWr @{ K = 6 }; Step-BlN 599; Stop-BlSilence 8; Step-BlN 599; if ($script:BlProcs[0].Kills) { 'ligne recue : arret trop tot' }; Step-Bl; if ($script:BlProcs[0].Kills -ne 1 -or $script:GwHang.Track -cne '3.0') { "ligne recue : pas d arret, piste $($script:GwHang.Track)" }
}
function Get-YIdleBad([string]$n) { if ($script:BlProcs[0].Kills -or $script:GwHang -or $script:BlMsg.Count -or $script:BlCmds.Count -ne 1 -or "$(@(Get-BlSay) -join ' ')$($stOp.Text)" -match 'arrêtera|va bientôt') { "$n : $($script:BlProcs[0].Kills) arret(s), « $(@(Get-BlSay) -join ' / ') », barre « $($stOp.Text) »" } }
Invoke-WpCase 'Y3' 'temoin : 10 min de silence avant la premiere piste (aucune ligne, annonce seule, format et precompensation) : ni arretee, ni annoncee comme allant l etre ; regle seule, aucune piste vue' {
    foreach ($c in @(@('aucune ligne', @{ K = -1 }), @('annonce', @{ Ann = $true }), @('format', @{ Raw = @('Format amiga.amigados', 'Writing c=0-3:h=0-1', 'Precomp MFM: 40-79:140ns', 'fin'); K = 2 }))) { Start-BlCmd $sWr $c[1]; Step-BlN 3000; Get-YIdleBad $c[0]; if (@(Get-BlSay).Count -ne 1) { "$($c[0]) : $(@(Get-BlSay).Count) avis" } }
    if (Get-Command Get-GwHangRule -ErrorAction SilentlyContinue) { $r = Get-GwHangRule $sWr 0 8 600000.0 'T0.0: Writing Track' $false; if ($r.Stop -or $r.Sec -or $r.Notice -ceq 'write') { 'regle seule' } }
}
Invoke-WpCase 'Y4' 'derniere piste, ecriture d une seule piste, total de pistes inconnu, pistes vides sautees sans une ligne : arretee, la bonne piste nommee' {
    foreach ($c in @(@('derniere piste', $sWr, @{ K = 8 }, '3.1', 8, 160), @('une seule piste', @('write', '--drive=A', '--tracks=c=3:h=0', '"x.ipf"'), @{ Raw = @('Writing c=3:h=0', "T3.0: Writing Track $sFx", 'No tracks verified'); K = 1 }, '3.0', 1, 1), @('total inconnu', $sWr, @{ Raw = @("T0.0: Writing Track $sFx", 'suite'); Ann = $true }, '0.0', 1, 0), @('pistes sautees', $sWr, @{ Raw = @('Writing c=0-3:h=0-1', "T0.0: Writing Track $sFx", "T2.0: Writing Track $sFx", 'No tracks verified'); K = 2 }, '2.0', 2, 8))) {
        Start-BlCmd ([string[]]$c[1]) $c[2]; if ($script:ProgSeen.Count -ne $c[4] -or [int]$script:ProgTotal -ne $c[5]) { "$($c[0]) : $($script:ProgSeen.Count) piste(s) sur $($script:ProgTotal)" }; Wait-YKill; Get-YBad $c[0] $c[3] (@(Get-YHead $c[3]) + @($y.o, $y.n, $y.e))
    }
}
Invoke-WpCase 'Y5' 'temoin : bilan de gw recu, ses trois formes, puis 10 min de silence : jamais arretee ; regle seule, bilan recu et derniere ligne d une piste' {
    foreach ($s in 'All tracks verified', 'No tracks verified (Reason: Verify disabled)', '7 tracks verified; 1 tracks *not* verified (Reason: 1 Verify unavailable)') { foreach ($tm in $false, $true) {
        $r = [string[]]@(@('Writing c=0-3:h=0-1', "T3.1: Writing Track $sFx", $s) + @($(if ($tm) { 'Time elapsed: 0:01:02' })) + @('fin') | Where-Object { $_ }); Start-BlCmd $sWr @{ Raw = $r; K = $r.Count - 2 }; if (-not $script:GwWriteSummary) { "$s : bilan pas reconnu" }; Step-BlN 3000; Get-YIdleBad "$s, duree $tm"; if (@(Get-BlSay).Count -ne 1) { "$s : $(@(Get-BlSay).Count) avis" }
    } }
    if (Get-Command Get-GwHangRule -ErrorAction SilentlyContinue) { $r = Get-GwHangRule $sWr 8 8 600000.0 "T3.1: Writing Track $sFx" $true; if ($r.Stop -or $r.Sec -or $r.Notice -cne 'done') { "regle seule : $($r.Stop) « $($r.Notice) »" } }
}
Invoke-WpCase 'Y6' 'temoin : derniere ligne qui n est pas celle d une piste en cours d ecriture (piste sautee, erreur de gw, autre) : 10 min, jamais arretee, texte general, aucun arret annonce' {
    foreach ($s in 'T80.0: WARNING: Out of range for format ''amiga.amigados'': Track skipped', 'Command Failed: Seek: Track 0 not found', 'T2.1: autre etat', 'autre ligne de gw') {
        Start-BlCmd $sWr @{ Raw = @('Writing c=0-3:h=0-1', "T0.0: Writing Track $sFx", $s, 'fin'); K = 2 }; Step-BlN 3000; Get-YIdleBad $s; $l = @(Get-BlSay); if ($l.Count -ne 1 -or $l[0] -cne ($tNl -f 90, $s)) { "$s : « $($l -join ' / ') »" }
    }
}
Invoke-WpCase 'Y7' 'toutes les formes de la ligne d une piste (effacement, ecriture, nouvel essai, lecteur decale), avec et sans « --time » : arretee, la bonne piste nommee' {
    try {
        foreach ($s in 'T2.1: Erasing Track', "T2.1: Writing Track $sFx", 'T2.1: Writing Track (Verify Failure: Retry #2)', "T2.1 -> Drive 3.0: Writing Track $sFx", 'T2.1 -> Drive 3.0: Erasing Track') { foreach ($tm in $false, $true) {
            $chkTime.Checked = $tm; Start-BlCmd $sWr @{ Raw = @('Writing c=0-3:h=0-1', "T2.0: Writing Track $sFx", $s, 'fin'); K = 2 }; if ([bool](Get-LogCount '>>> gw --time write') -ne $tm) { "$s : --time $tm" }; Wait-YKill; Get-YBad "$s, --time $tm" '2.1' (@(Get-YHead '2.1') + @($y.o, $y.n, $y.e))
        } }
    } finally { $chkTime.Checked = $false }
}
Invoke-WpCase 'Y8' 'temoin : commande libre (un seul argument, « write » seul compris), aide, casse, conversion, nettoyage, muettes 10 min apres la ligne d une piste ecrite : jamais arretees, aucun arret annonce' {
    foreach ($s in 'write --drive=A "x.ipf"', 'write', 'write --drive=A "x.ipf"|', 'write|--help', 'Write|--drive=A|"x.ipf"', 'convert|"a"|"b"', 'clean|--drive=A') {
        Set-BlDirect ([string[]]@($s -split '\|')) "T2.1: Writing Track $sFx"; [void]$script:ProgSeen.Add('2.1'); $script:ProgTotal = 8; $t = $script:Now
        for ($i = 0; $i -le 1200; $i++) { [void](Test-GwSilence $t.AddMilliseconds(500 * $i)); if (Test-GwEraseHang $t.AddMilliseconds(500 * $i)) { "$s : arret" } }; if ($script:GwProc.Kills -or $script:GwHang -or $script:GwQuietMs -lt 500000 -or "$(@(Get-BlSay) -join ' ')$($stOp.Text)" -match 'arrêtera|va bientôt') { "$s : $($script:GwProc.Kills) demande(s), « $(@(Get-BlSay) -join ' / ') »" }
    }
    Reset-Bl $null
}
Invoke-WpCase 'Y11' 'ecriture pour un lecteur cible, derniere commande, sans controle (aucune etape ensuite) : memoire en attente terminee une seule fois, comme interrompue' {
    function Complete-TargetWriteMemory([bool]$ok, $rep = $null) { $script:BlWhy.Add("memoire $ok"); $script:TargetWritePending = $null }
    foreach ($c in @(@('k', 'n=8;seule'), @('o', 'rapide;seule'))) {
        Start-BlWrite $c[0] $c[1] $null; Wait-BlEnd; $nw = @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count; if ("$($script:BlWhy -join ' , ')" -cne 'memoire True') { "$($c[1]), sans blocage : « $($script:BlWhy -join ' , ') »" }
        $k = Start-YWrite $c[0] $c[1] $nw; if ($script:Chain.Count -or -not $script:TargetWritePending) { "$($c[1]) : depart, etapes $($script:Chain.Count)" }; $bl = Get-YBlank $k; Get-YBad $c[1] $k (@(Get-YHead $k) + @($bl, $y.o, $y.n, $y.e)); if ("$($script:BlWhy -join ' , ')" -cne 'memoire False') { "$($c[1]) : « $($script:BlWhy -join ' , ') »" }
    }
}
Invoke-WpCase 'Y22' '« Arreter » et fermeture, juste avant le delai, au passage de l arret ou juste apres : une seule issue, aucune commande ensuite, aucun avis du surveillant, boutons rendus ; ecriture suivante surveillee' {
    $n = 0
    foreach ($who in 'arreter', 'fermer') { foreach ($kill in 'now', 'late', 'never') { foreach ($rs in $false, $true) { foreach ($when in 'avant', 'au passage', 'apres') {
        if ($kill -ceq 'now' -and $when -ceq 'apres') { continue }      # gw deja fini : l ecriture est arretee et dite avant le clic
        $id = "$who, $when, Kill $kill, restauration $rs"; Start-RdCmd $yTmp @{ K = 6; Kill = $kill } -rst $(if ($rs) { @{ Stage = 'write'; OnOriginal = $false } }); $p = $script:BlProcs[0]; $n++
        if ($when -ceq 'avant') { Step-BlN 599; if ($p.Kills) { "$id : arret trop tot" } } else { Wait-YKill; if ($when -ceq 'apres') { Step-Bl } }
        Invoke-BlUser $who; Step-BlN 150; if ($kill -ceq 'never') { $p.Gone = $true; $p.ExitCode = 1; Step-BlN 20 }
        if ($script:BlCmds.Count -ne 1 -or $script:GwProc -or $script:GwHangOff -or $script:GwHang -or $script:GwHangMsg -or $script:GwHangWr -or $script:BlWhy.Contains('etape suivante') -or $script:BlMsg.Count -gt [int]($rs -and $who -ceq 'fermer') -or @($script:BlMsg | Where-Object { "$_".StartsWith('Écriture interrompue') }).Count -or (Get-LogCount 'gw ne répondait plus')) { "$id : $($script:BlCmds.Count) commandes, « $($script:BlMsg -join ' / ') », $($script:BlWhy -join ' , ')" }
        if ($who -ceq 'arreter' -and ($btnStop.Enabled -or (Get-LogCount '*** Interrompu par l''utilisateur ***') -ne 1)) { "$id : boutons, ou texte d « Arreter »" }
    } } } }
    if ($n -ne 32) { "$n cas" }
    Start-RdCmd $yTmp @{ K = 6; Kill = 'late' }; Invoke-BlStop; Step-BlN 10; $script:FkLog.Clear(); $script:BlPlan = @{ 1 = @{ K = 6 } }; Start-Gw $yTmp; Wait-YKill; Get-YBad 'ecriture suivante' '2.1' (@(Get-YHead '2.1') + @($y.o, $y.n, $y.e))
}
Invoke-WpCase 'Y23' 'gw lent ou impossible a arreter : meme fin, consigne de debranchement a 10 s ; gw fini de lui-meme (code 0) malgre la demande : avec son bilan, suite normale ; sans bilan, operation incomplete, rien ensuite ; jamais d avis du surveillant alors' {
    $w = @(Get-YHead '2.1') + @($y.o, $y.n, $y.e)
    foreach ($kl in 'late', 'old') { Start-RdCmd $yTmp @{ K = 6; Kill = $kl }; Wait-YKill; Get-YBad $kl '2.1' $w; if ($script:BlWhy.Count) { "$kl : « $($script:BlWhy -join ' , ') »" } }
    # Piste suivante annoncee au moment de l arret : c est elle la piste en cours, jamais dite vierge
    Start-RdCmd $yTmp @{ K = 6; Late = @("T3.0: Writing Track $sFx") }; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '3.0' = $true; '3.1' = $true }; Written = @{} }; Wait-YKill
    Get-YBad 'piste suivante annoncee' '3.0' (@(Get-YHead '3.0') + @(($y.v -f '3.1'), $y.o, $y.n, $y.e)) -At90 '2.1'
    Start-RdCmd $yTmp @{ K = 6; Kill = 'never' }; Wait-YKill; Step-BlN 49; if (Get-LogCount $tK) { 'consigne avant 10 s' }; Step-BlN 200; if ((Get-LogCount $tK) -ne 1 -or $stOp.Text -cne 'gw bloqué : débranchez le câble USB du Greaseweazle' -or $script:BlMsg.Count) { "consigne : $(Get-LogCount $tK), « $($stOp.Text) »" }
    $script:BlProcs[0].Gone = $true; $script:BlProcs[0].ExitCode = 1; Get-YBad 'debranche' '2.1' $w; if ($script:BlWhy.Count) { "debranche : « $($script:BlWhy -join ' , ') »" }
    foreach ($sum in $true, $false) {
        Start-RdCmd $yTmp $(if ($sum) { @{ K = 8; Kill = 'zero'; Late = @('No tracks verified') } } else { @{ K = 6; Kill = 'zero' } }); Wait-YKill; Step-BlN 50; $n = "fini de lui-meme, bilan $sum"
        if ($script:BlProcs[0].Kills -ne 1 -or $script:BlCmds.Count -ne 1 -or "$($script:BlWhy -join ' , ')" -cne $(if ($sum) { 'etape suivante' } else { '' }) -or $script:BlMsg.Count -or $script:GwLastCode -ne 0 -or $script:GwHangWr -or (Get-LogCount 'gw ne répondait plus') -or (Get-LogCount 'ERREUR : opération incomplète') -ne [int](-not $sum)) { "$n : « $($script:BlWhy -join ' , ') », $($script:BlMsg.Count) avis, code $($script:GwLastCode), incomplete $(Get-LogCount 'ERREUR : opération incomplète')" }
    }
}
Invoke-WpCase 'Y26' 'ecritures saines : commandes, journal, etats et duree identiques avec et sans la ligne « write » de la table, aucun arret ; silences de 60 s, derniere piste comprise : une seule ligne de plus au journal ; de 118 s : l avis de 90 s en plus' {
    $rows = $script:GwHangRows; $tot = 0
    try {
        foreach ($x in @(@('k', 'n=8'), @('o', 'n=8'), @('o', 'n=1'), @('adf', 'n=8'), @('k', 'n=16'), @('k', 'sans'), @('k', 'rapide'))) {
            $o = @(foreach ($on in $true, $false) {
                $script:GwHangRows = @($rows | Where-Object { $on -or [string]$_.Verb -cne 'write' }); $script:Now = [datetime]'2026-01-02T10:00:00'; Start-BlWrite $x[0] $x[1] $null; Wait-BlEnd; $tot += $script:BlCmds.Count
                (@($script:BlCmds) + @($script:FkLog | ForEach-Object { ConvertTo-TmText $_ }) + @($script:BlState) + @((Get-BlFinal), "$($script:BlMsg.Count) $($script:BlBusy -join '')", "$(@($script:BlProcs | Where-Object { $_.Kills }).Count) arret", $script:Now.ToString('HH:mm:ss.fff'))) -join "`n"
            }); if ($o[0] -cne $o[1] -or -not $o[0].Contains("`n0 arret`n")) { "$($x -join ' ') : difference, ou arret" }
        }
    } finally { $script:GwHangRows = $rows }
    if ($tot -lt 120) { "$tot commandes" }
    $jr = @(foreach ($ms in 0, 300, 590) {
        $script:Now = [datetime]'2026-01-02T10:00:00'; Start-BlWrite 'o' 'rapide;sans;seule' $(if ($ms) { @{ 0 = @{ K = 1 } } }); $p = $script:GwProc; if ($ms) { foreach ($at in 41, ($p.Lines.Count - 1), -1) { Step-BlN ($ms + 3); $p.Stop = $at } }; Wait-BlEnd; Step-BlN 5
        if ($p.Kills -or $script:BlCmds.Count -ne 1 -or $script:BlMsg.Count -or $script:GwLastCode -or -not $script:WriteProgLast.Ok) { "silences de $ms passages : $($p.Kills) arret(s), $($script:BlCmds.Count) commande(s), $($script:BlMsg.Count) avis, code $($script:GwLastCode)" }
        $q = @(Get-BlLong).Count; $s = @(Get-BlSay).Count; if ($q -ne [int]($ms -gt 0) -or $s -ne $(if ($ms -eq 590) { 3 } else { 0 })) { "silences de $ms passages : $q plus long silence, $s avis de 90 s" }
        , @((@($script:FkLog | Where-Object { -not ("$_".StartsWith('Plus long silence') -or "$_".StartsWith('gw n''a rien affiché')) }) -join "`n") -split '\r?\n' | ForEach-Object { (ConvertTo-TmText $_) -replace '(<<< Terminé \(code retour : 0), [\d.,]+ s', '$1' -replace '\(02/01/2026 10:0\d, ', '(' })      # duree et heure de fin : seules a changer
    })
    $jr | Where-Object { $_ -is [string] }; $jl = @($jr | Where-Object { $_ -isnot [string] }); if ($jl.Count -ne 3 -or @($jl[0]).Count -lt 100 -or -not (Test-Same $jl[0] $jl[1]) -or -not (Test-Same $jl[0] $jl[2])) { $i = 0; while ($i -lt 1000 -and $jl[0][$i] -ceq $jl[1][$i] -and $jl[0][$i] -ceq $jl[2][$i]) { $i++ }; "journal d une ecriture avec des silences, $(@($jl[0]).Count) lignes : « $($jl[0][$i]) », « $($jl[1][$i]) », « $($jl[2][$i]) »" }
}
Invoke-WpCase 'Y27' 'sortie de gw qui n est plus lue : ni lecture ni ecriture arretee en 10 min, aucun arret annonce, suite normale si gw finit ; effacement : arrete comme avant ; regle seule' {
    foreach ($c in @(@('ecriture', $sWr, @{ K = 6; Deaf = $true }), @('lecture', $sR, @{ Raw = $sRl; K = 2; Deaf = $true }))) {
        Start-BlCmd $c[1] $c[2]; Step-BlN 3000; if ($null -ne $script:OutStderrTask) { "$($c[0]) : sortie encore lue" }; $l = @(Get-BlSay)
        if ($script:BlProcs[0].Kills -or $l.Count -ne 1 -or "$l$($stOp.Text)" -match 'arrêtera|va bientôt') { "$($c[0]) : $($script:BlProcs[0].Kills) arret(s), « $($l -join ' / ') », barre « $($stOp.Text) »" }
        if ($c[0] -ceq 'lecture' -and $l[0] -cne ($tNl -f 90, 'T0.1: Raw Flux (1 flux in 1 ms)')) { "lecture : « $($l[0]) »" }
        Stop-BlSilence; if ($script:GwProc -or $script:GwLastCode -or $script:BlMsg.Count) { "$($c[0]) : fin" }
    }
    # Sortie non lue, ecriture sur la disquette d origine d une restauration, pendant sa calibration (aucune piste suivie) : sans « relancez »
    $r = New-RdRestore 'write' 5; $r.OnOriginal = $true; Start-RdCmd $yTmp @{ K = 6; Deaf = $true } -rst $r -cal (New-RdCal 'coarse' 0 @{ ResumeKind = $null }); if ([string](Get-RestoreLostText)) { 'original : pistes suivies' }; Step-BlN 500; $l = @(Get-BlSay)
    if ($l.Count -ne 1 -or $l[0] -cne ("gw n'a rien affiché depuis {0} s (dernière ligne reçue : « {1} »). La commande continue ; si rien ne bouge, cliquez sur « Arrêter »." -f 90, "T2.1: Writing Track $sFx")) { "original : « $($l -join ' / ') »" }
    # Memes commandes, sortie lue : arretees, une fois
    foreach ($c in @(@('ecriture', $sWr, @{ K = 6 }), @('lecture', $sR, @{ Raw = $sRl; K = 2 }))) { Start-BlCmd $c[1] $c[2]; Step-BlN 700; if ($script:BlProcs[0].Kills -ne 1) { "$($c[0]), sortie lue : $($script:BlProcs[0].Kills) arret(s)" } }
    Start-BlErase $eOne @{ 0 = @{ K = 1; Deaf = $true } }; if (-not (Wait-Bl { $script:GwPortRetry } 100) -or $script:BlProcs[0].Kills -ne 1) { 'effacement non arrete' }
    foreach ($q in 10000.0, 95000.0, 600000.0) { foreach ($seen in 0, 1, 8) {
        $a = Get-GwHangRule $eOne $seen 8 $q 'T0.0: Erasing Track' $false $false; $b = Get-GwHangRule $eOne $seen 8 $q 'T0.0: Erasing Track' $false $true; if ("$($a.Stop) $($a.Notice) $($a.Sec) $($a.Max)" -cne "$($b.Stop) $($b.Notice) $($b.Sec) $($b.Max)") { "effacement, $q ms, $seen pistes" }
        foreach ($x in @($sR, $sWr)) { $b = Get-GwHangRule $x $seen 8 $q 'T0.0: Writing Track' $false $true; if ($b.Stop -or $b.Sec -or $b.Notice -ceq 'read') { "$($x[0]), $q ms, $seen pistes : $($b.Stop) $($b.Notice)" } }
        if ((Get-GwHangRule $sR $seen 8 $q 'T0.0: x' $false).Stop -ne ($q -gt 500000 -and $seen -eq 1)) { "lecture, sans l argument, $q ms, $seen pistes" }
    } }
}
Invoke-WpCase 'Y9' '« Rapide » sans controle, seule, apres un effacement et apres une reprise du port : arretee, dite, memoire de l ecriture retiree ; apres une calibration rapide : « ecriture interrompue », jamais « terminee »' {
    function Update-PrecompForImage([string]$f) { }
    $sp = $cmbWProfile.SelectedIndex; $lw = $script:LastTargetWrites
    try {
        foreach ($rg in 'rapide;sans;seule', 'rapide;seule') {
            $script:LastTargetWrites = @{}; $k = Start-YWrite 'o' $rg; $bl = Get-YBlank $k; if ([bool]$bl -ne ($rg -ceq 'rapide;seule')) { "$rg : vierges « $bl »" }; if (-not $script:TargetWritePending -or $script:Chain.Count) { "$rg : depart, etapes $($script:Chain.Count)" }
            Get-YBad $rg $k (@(Get-YHead $k) + @($bl, $y.o, $y.n, $y.e)); if ([string]$lblWCal.Text -cne $tYi -or $script:WriteProgLast.Ok -or $script:WriteProgLast.Wrote -or $script:LastTargetWrites.Count) { "$rg : « $($lblWCal.Text) »" }
            if ((Get-LogCount 'Écriture pour le lecteur cible 0 interrompue') -ne 1 -or -not ([string]$stOp.Text).StartsWith('Écriture en échec (code -1)')) { "$rg : memoire dite $(Get-LogCount 'Écriture pour le lecteur cible 0 interrompue') fois, barre « $($stOp.Text) »" }
        }
        Start-BlWrite 'o' 'rapide;sans;seule' @{ 0 = @{ Port = $true }; 1 = @{ K = 6 } }; if (-not (Wait-Bl { $script:BlCmds.Count -eq 2 -and $script:GwProc } 100)) { 'port : pas de reprise' }; Wait-YKill; Get-YBad 'port' '2.1' (@(Get-YHead '2.1') + @($y.o, $y.n, $y.e)); if ($script:BlCmds.Count -ne 2) { "port : $($script:BlCmds.Count) commandes" }
        foreach ($hg in $true, $false) {
            if ($hg) { $null = Start-YWrite 'o' 'rapide;sans;seule' } else { Start-BlWrite 'o' 'rapide;sans;seule' $null }
            $script:BlFull = $true; $script:LevelFieldsPending = $true; $cmbWProfile.SelectedIndex = 0; if (-not (Wait-Bl { -not $script:GwProc } 100)) { 'calibration rapide : pas finie' }; Step-BlN 20
            $a = Get-LogCount 'Calibration rapide : écriture interrompue, champs --precomp'; $b = Get-LogCount 'Calibration rapide : écriture terminée, champs --precomp'; if ($a -ne [int]$hg -or $b -ne [int](-not $hg) -or $script:BlMsg.Count -ne [int]$hg -or $script:LevelFieldsPending) { "calibration rapide, arret $hg : interrompue $a, terminee $b, $($script:BlMsg.Count) avis" }
        }
    } finally { $cmbWProfile.SelectedIndex = $sp; $script:LastTargetWrites = $lw }
}
Invoke-WpCase 'Y10' '« Soignee », avec et sans controle, chaque commande d ecriture, sa derniere piste comprise : fichiers et file vides, aucun mot du controle ; bilan de gw recu a l arret : « peut-etre complete » seulement s il ne restait rien a ecrire' {
    function Set-QualityStale([string]$w) { $script:BlQs += $w }
    foreach ($rg in 'n=8', 'n=8;seule') {
        Start-BlWrite 'k' $rg $null; Wait-BlEnd; $nw = @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count; if ($nw -lt 2) { "$rg : $nw ecriture(s)" }
        foreach ($i in 1..$nw) { foreach ($lt in $null, @('No tracks verified')) {
            $n = "$rg, ecriture $i sur $nw, bilan $([bool]$lt)"; $k = Start-YWrite 'k' $rg $i 0 $lt { $script:BlQs = '' }; $bl = Get-YBlank $k; if ([bool]$script:Rep -ne ($rg -ceq 'n=8')) { "$n : controle $([bool]$script:Rep)" }; if ($i -lt $nw -and -not $bl) { "$n : aucune piste vierge" }
            $full = ($lt -and $i -eq $nw); Get-YBad $n $k (@(Get-YHead $k -Sum:([bool]$lt)) + @($bl, $(if (-not $full) { $y.o }), $(if ($full) { $y.c } else { $y.n }), $y.e))
            if ([string]$lblWCal.Text -cne $tYi -or $script:WriteProgLast.Ok -or $script:BlQs -cne $(if ($rg -ceq 'n=8') { 'written' } else { '' })) { "$n : « $($lblWCal.Text) », page Qualite « $($script:BlQs) »" }
        } }
    }
    # Verification de gw non demandee : son conseil « Reecrivez l image. » ne va pas au journal (Get-YBad)
    $k = Start-YWrite 'k' 'n=8' 1 6 $null { $script:Rep.ByContent = $true }; $bl = Get-YBlank $k; Get-YBad 'sans verification de gw' $k (@(Get-YHead $k) + @($bl, $y.o, $y.n, $y.e))
    if (-not (Get-QualStaleText 'written' '')) { 'page Qualite : raison sans texte' }
}
Invoke-WpCase 'Y12' 'texte de l avis seul : pistes effacees d avance, en partie ou non, suivi d une autre operation, bilan, file, champ Pistes, calibration, nouvel essai, restauration, disquette d origine ; jamais « en entier » avec un champ Pistes' {
    if (-not (Get-Command Get-GwWriteStopText -ErrorAction SilentlyContinue)) { 'fonction absente'; return }
    function New-YEl([string]$own, [int]$r, [string[]]$er, [string[]]$wr) { $e = @{ Owner = $own; Round = $r; Erased = @{}; Written = @{} }; foreach ($k in @($er)) { $e.Erased[$k] = $true }; foreach ($k in @($wr)) { if ($k) { $e.Written[$k] = $true } }; return $e }
    $hd = @(Get-YHead '2.1'); $hs = @(Get-YHead '2.1' -Sum); $qw = @(, $sWr); $qe = @(, $eOne); $all = @('2.0', '2.1', '3.0', '3.1'); $cp = @{ Stage = 'write'; OnOriginal = $false; Orig = 'C:\x\orig.scp' }; $og = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }; $ogk = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp'; KeepSpec = 'c=0-1,3:h=0'; Preserved = @(2) }
    $rt = @{ Mode = 'std'; Stage = 'verify'; Retests = 1; RtVLast = 2; Units = @(@{ RtPre = @{} }) }; $rt0 = @{ Mode = 'std'; Stage = 'verify'; Retests = 1; RtVLast = 2; Units = @(@{ RtPre = $null }) }
    $cut = 'Pistes de la disquette d''origine effacées et non réécrites, ou en cours d''écriture à l''arrêt de gw : 2.1, 3.0, 3.1. Leur contenu est dans l''image lue orig.scp : écrivez cette image sur la disquette pour les rétablir. Ne relancez pas la restauration sur cette disquette : elle relirait des pistes vierges ou incomplètes.'
    foreach ($c in @(
        @{ N = 'sans effacement'; W = $hd + @($y.o, $y.n, $y.e) }, @{ N = 'tout efface'; El = (New-YEl 'write' 0 $all @('2.0', '2.1')); W = $hd + @(($y.v -f '3.0, 3.1'), $y.o, $y.n, $y.e) }, @{ N = 'piste en cours annoncee par son seul effacement'; El = (New-YEl 'write' 0 $all @('2.0')); W = $hd + @(($y.v -f '3.0, 3.1'), $y.o, $y.n, $y.e) },
        @{ N = 'efface en partie, rien de vierge'; El = (New-YEl 'write' 0 @('2.1') @('2.1')); W = $hd + @($y.o, $y.n, $y.e) }, @{ N = 'suivi d un controle precedent'; El = (New-YEl 'check' 1 $all @()); W = $hd + @($y.o, $y.n, $y.e) },
        @{ N = 'bilan, rien ensuite'; S = $true; W = $hs + @($y.c, $y.e) }, @{ N = 'bilan, pistes vierges'; S = $true; El = (New-YEl 'write' 0 $all @('2.0', '2.1')); W = $hs + @(($y.v -f '3.0, 3.1'), $y.c, $y.e) }, @{ N = 'bilan, une ecriture ensuite'; S = $true; Q = $qw; W = $hs + @($y.o, $y.n, $y.e) }, @{ N = 'bilan, un effacement seul ensuite'; S = $true; Q = $qe; W = $hs + @($y.c, $y.e) },
        @{ N = 'reecriture'; R = 2; El = (New-YEl 'check' 2 $all @('2.0', '2.1')); W = $hd + @(($y.v -f '3.0, 3.1'), $y.p, $y.n, $y.e) }, @{ N = 'reecriture, suivi d une autre passe, bilan'; R = 2; S = $true; El = (New-YEl 'check' 1 $all @()); W = $hs + @($y.p, $y.n, $y.e) },
        @{ N = 'champ Pistes'; Sel = 'c=0-3:h=1'; W = $hd + @($y.o, $y.n, ($y.w -f 'c=0-3:h=1')) }, @{ N = 'champ Pistes, bilan'; Sel = 'h=0'; S = $true; W = $hs + @($y.c, ($y.w -f 'h=0')) }, @{ N = 'champ Pistes, reecriture'; Sel = 'c=0-3'; R = 1; W = $hd + @($y.p, $y.n, ($y.w -f 'c=0-3')) },
        @{ N = 'calibration, suivi et champ d avant'; C = @{ Mode = 'full'; Stage = 'coarse' }; El = (New-YEl 'write' 0 $all @()); Sel = 'c=0-3'; W = $hd + @($y.t, $y.m, $tRk) }, @{ N = 'calibration, bilan, ecriture prevue'; C = @{ Mode = 'full'; Stage = 'coarse' }; S = $true; Af = 'write'; W = $hs + @($y.t, $y.m, $tRw, $tRk) },
        @{ N = 'nouvel essai'; C = $rt; Af = 'write'; W = $hd + @($y.t, $tRt, $tRw, $tRk) }, @{ N = 'nouvel essai, sans etat d avant'; C = $rt0; W = $hd + @($y.t, $y.m, $tRk) },
        @{ N = 'copie'; Rs = $cp; Sel = 'c=0-3'; W = $hd + @($y.o, $y.n, $y.r) }, @{ N = 'copie, bilan'; Rs = $cp; S = $true; W = $hs + @($y.c, $y.r) }, @{ N = 'copie, calibration'; Rs = $cp; C = @{ Mode = 'full'; Stage = 'coarse' }; W = $hd + @($y.t, $y.m, $tRk) },
        @{ N = 'original'; Rs = $og; Op = '2.1'; El = (New-YEl 'write' 0 $all @('2.0', '2.1')); W = $hd + @($cut, $y.b) }, @{ N = 'original, bilan'; Rs = $og; S = $true; W = $hs + @($y.q, $tRk) }, @{ N = 'original, cylindres preserves, bilan'; Rs = $ogk; S = $true; W = $hs + @($y.q, ($y.f -f 'c=0-1,3:h=0'), $tRk) },
        @{ N = 'original, calibration'; Rs = $og; C = @{ Mode = 'full'; Stage = 'coarse' }; Op = '2.1'; El = (New-YEl 'write' 0 $all @()); Af = 'restore'; W = $hd + @($y.t, $y.m, $tRw, $y.g, $tRk) })) {
        Reset-Bl $null; $script:EraseLog = $c.El; $script:GwWriteSummary = [bool]$c.S; foreach ($q in @($c.Q)) { if ($q) { $script:WriteQueue.Enqueue([string[]]$q) } }; if ($c.R) { $script:Rep = @{ Round = $c.R } }; $script:WriteSel = [string]$c.Sel; $script:Cal = $c.C; $script:AfterCalib = [string]$c.Af; $script:Restore = $c.Rs; $script:WriteOpen = [string]$c.Op
        $t = [string](Get-GwWriteStopText @{ Track = '2.1' }); $x = @($c.W) -join "`n`n"; if ($t -cne $x) { "$($c.N) : « $t »" }
        if ($c.Sel -and -not $c.C -and -not $c.Rs -and $t.Contains('en entier')) { "$($c.N) : « en entier »" }; if ($c.Rs -and $c.Rs.OnOriginal -and $t -match 'relancez l''opération|puis relancez la restauration|réécrivez l''image en entier|peut-être complète') { "$($c.N) : conseil dangereux" }
    }
    # Champ Pistes de la vraie ecriture : garde quand il limite cylindres ou tetes, oublie a l ecriture suivante
    foreach ($s in @(@('c=0-3', 'c=0-3'), @('h=0', 'h=0'), @(' c=0-3:h=1 ', 'c=0-3:h=1'), @('step=1:c=2', 'step=1:c=2'), @('h1.off=-8', ''), @('step=2', ''), @('', ''))) { Reset-Bl $null; $script:WriteSel = 'reste'; $tk = $txtWTracks.Text; function Get-WriteHeads { return @{ Err = 'arret de l essai' } }; try { $txtWFile.Text = $im.adf; $txtWTracks.Text = $s[0]; Start-ImageWrite } finally { $txtWTracks.Text = $tk }; if ($script:WriteSel -cne $s[1]) { "champ « $($s[0]) » : « $($script:WriteSel) » ; $($script:BlMsg -join ' / ')" } }
    Reset-Bl $null; $script:GwWriteSummary = $false
}
Invoke-WpCase 'Y13' 'reecriture du controle, premiere puis seconde piste : bilan en erreur de gw, sans refus de verification ; pistes de la passe vierges dites, sans « reecrivez l image » avec un champ Pistes ; aucune reecriture ensuite' {
    Start-BlCheck @('1.0', '2.1') @{}; Wait-BlEnd; $wi = @(for ($i = 0; $i -lt $script:BlCmds.Count; $i++) { if ($script:BlCmds[$i].StartsWith('write')) { $i } }); if ($wi.Count -ne 2) { "commandes : $($script:BlCmds -join ' , ')" }
    foreach ($x in @(@($wi[0], '1.0', $false, ''), @($wi[1], '2.1', $false, ''), @($wi[0], '1.0', $true, ''), @($wi[0], '1.0', $true, 'c=0-3'))) {
        $n = "piste $($x[1]), vierge $($x[2]), champ « $($x[3]) »"; Start-BlCheck @('1.0', '2.1') @{ $x[0] = @{ K = 1 } }; $lc = $script:LastCheck; if (-not (Wait-Bl { $script:BlCmds.Count -eq $x[0] + 1 })) { "$n : pas de commande" }; if ($x[2]) { $script:EraseLog.Erased['2.1'] = $true }
        $script:WriteSel = $x[3]; Wait-YKill; Get-YBad $n $x[1] (@(Get-YHead $x[1]) + @($(if ($x[2]) { $y.v -f '2.1' }), $y.p, $y.n, $(if ($x[3]) { $y.w -f $x[3] } else { $y.e })))
        $l = @($script:FkLog | Where-Object { "$_".Contains("non réécrite(s) après l'arrêt de gw : ") }); $w = 'après l''arrêt de gw : 2.1. Elles sont vierges sur la disquette' + $(if ($x[3]) { '.' } else { ' : réécrivez l''image.' }); if ($l.Count -ne [int]$x[2] -or ($l.Count -and -not ([string]$l[0]).EndsWith($w))) { "$n : pistes vierges au journal « $($l -join ' / ') »" }
        if ([object]::ReferenceEquals($lc, $script:LastCheck) -or -not $script:LastCheck.GwError -or $script:LastCheck.GwVerFail -or (Get-CheckKind $script:LastCheck) -cne 'redo') { "$n : bilan « $($script:LastCheck.Short) », erreur $($script:LastCheck.GwError), refus $($script:LastCheck.GwVerFail)" }
    }
    # Passe d une correction par zones (etat pose, comme Start-WriteZonePass) : meme fin, correction dite non jugee, jamais acceptee
    Start-BlCheck @('1.0', '2.1') @{ $wi[0] = @{ K = 1 } }; $rz = $script:Rep; $rz.Zones = @(@{ H = 0; C0 = 1; C1 = 1; E0 = 14.0; Dz = -7; N = 1; State = 'pending'; Tracks = @('1.0') }); $rz.ZonePass = $true; $rz.PassFix = @('1.0')
    if (-not (Wait-Bl { $script:BlCmds.Count -eq $wi[0] + 1 })) { 'zones : pas de commande' }; Wait-YKill; Get-YBad 'zones' '1.0' (@(Get-YHead '1.0') + @($y.p, $y.n, $y.e))
    $l = @($script:FkLog | Where-Object { "$_" -cmatch '\bzones?\b' }); if (-not $script:LastCheck.GwError -or (Get-CheckKind $script:LastCheck) -cne 'redo' -or $rz.Zones[0].State -cne 'pending' -or $l.Count -ne 1 -or -not ([string]$l[0]).Contains('zones écartées de l''attendu : 0 corrigée(s) sur 1, 1 non jugée(s)')) { "zones : erreur $($script:LastCheck.GwError), zone « $($rz.Zones[0].State) », journal « $($l -join ' / ') »" }
}
Invoke-WpCase 'Y14' 'table par motif, partie image puis derniere commande (flux prepare qui ne nomme pas l image), sans controle (chaine vide), puis avec : fichier supprime, memoire en attente et memoire d avant du meme couple retirees, dites une fois : rien a apprendre ; pistes non verifiees dites sans « Reecrivez l image »' {
    $lw = $script:LastTargetWrites; $f = Join-Path $script:TempDir 'motif-essai.tmp'; $script:BlF = $f; $script:LastTargetWrites = @{}
    function Get-PatternOpen($rep, [switch]$NoDiff) { return @('0.0', '79.0') }; function Save-Config { return $true }
    try {
        foreach ($rg0 in 'n=8;seule', 'n=8') { foreach ($last in $false, $true) {
            Start-BlWrite 'k' $rg0 $null; Wait-BlEnd; $nw = @($script:BlCmds | Where-Object { $_.StartsWith('write') }).Count; $rg = "$rg0, derniere commande $last"; $script:BlLast = $last
            $k = Start-YWrite 'k' $rg0 $(if ($last) { $nw } else { 1 }) 1 $null { [System.IO.File]::WriteAllBytes($script:BlF, (New-Object byte[] 4)); $script:PatternPlan = @{ File = $script:BlF; Ref = ''; Tracks = @{} }; $pd = $script:TargetWritePending; $script:LastTargetWrites["$($pd.Src)>$($pd.Tgt)"] = @{ At = ''; Date = '' }; if ($script:BlLast) { $pd.ImgPath = 'C:\x\autre.ipf' }; if ($script:Rep) { $script:Rep.Pat = $script:PatternPlan; $script:Rep.Written = @{ '0.0' = $true } } }
            if ($last -and $rg0 -ceq 'n=8;seule' -and $script:Chain.Count) { "$rg : une etape suit" }; $bl = Get-YBlank $k; Get-YBad $rg $k (@(Get-YHead $k) + @($bl, $y.o, $y.n, $y.e))
            if (Test-Path -LiteralPath $f) { "$rg : fichier garde" }; if ((Get-LogCount 'Écriture pour le lecteur cible 0 interrompue') -ne 1 -or $script:LastTargetWrites.Count) { "$rg : memoire dite $(Get-LogCount 'Écriture pour le lecteur cible 0 interrompue') fois, gardee $($script:LastTargetWrites.Count)" }
            $l = @($script:FkLog | Where-Object { "$_".Contains('écrites par le flux préparé non vérifiées') }); if ($l.Count -ne [int]($rg0 -ceq 'n=8') -or ($l.Count -and $l[0] -cne '1 piste(s) écrites par le flux préparé non vérifiées : 0.0')) { "$rg : « $($l -join ' / ') »" }
        } }
    } finally { $script:LastTargetWrites = $lw; if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f } }
}
function Send-YMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') { $script:BlMsg.Add("$title|$buttons|$icon|$text"); $script:BlWhy.Add('avis'); Step-BlN 5; $script:BlWhy.Add('avis ferme'); return 'OK' }      # le minuteur tourne pendant une boite de message
function Get-YCurves { return (@('DriveCurves', 'PrecompCurves', 'PrecompStd', 'PrecompLong', 'LevelShifts', 'LevelBrands', 'TargetRecal', 'PatternTables') | ForEach-Object { "$_ $(Format-TmValue (Get-Variable -Scope Script -Name $_ -ValueOnly))" }) -join "`n" }
Invoke-WpCase 'Y15' 'calibration (mise en condition, passes, mesure sur l image, croisee, rapide, B) : cause exacte, ecriture prevue annulee, reprise gardee comme pour une autre erreur, courbes et niveaux inchanges ; B : avis, puis decision, jamais pendant l avis' {
    $cv = Get-YCurves; if (-not $script:DriveCurves.Count) { 'aucune courbe avant' }
    . (Export-TmFunctions (Get-FkMod $Wt '270') $rStopF 'calib'); function Show-AppMessage($t, $ti, $bt, $ic) { Send-YMessage $t $ti $bt $ic }
    function Resume-CalibRedo { $script:BlWhy.Add("decision A : $($script:CalRedo.Stage)"); $script:CalRedo = $null }
    foreach ($c in @(@{ N = 'mise en condition'; C = (New-RdCal 'warmup' 0) }, @{ N = 'passe 1'; C = (New-RdCal 'coarse' 0) }, @{ N = 'passe 2'; C = (New-RdCal 'coarse' 1); Keep = $true }, @{ N = 'mesure sur l image'; C = (New-RdCal 'coarse' 0 @{ Mode = 'content'; ResumeKind = $null }) },
                     @{ N = 'croisee'; C = (New-RdCal 'coarse' 0 @{ ResumeKind = 'cross'; Cross = @{ Src = 'A'; Tgt = 'B' } }) }, @{ N = 'rapide'; C = (New-RdCal 'coarse' 0 @{ Mode = 'level'; ResumeKind = $null }) }, @{ N = 'calibration B'; C = (New-RdCal 'coarse' 1 @{ ResumeKind = $null }); B = $true })) {
        $n = $c.N; $script:CalResume = $null; Start-RdCmd $yTmp @{ K = 6 } -cal $c.C; $script:BlFull = $true; $script:AfterCalib = 'write'; $script:CalRedo = $(if ($c.B) { @{ Stage = 'running'; Why = '' } })
        Wait-YKill; Get-YBad $n '2.1' (@(Get-YHead '2.1') + @($y.t, $y.m, $tRw, $tRk)); $x = 'avis , avis ferme' + $(if ($c.B) { ' , decision A : interrupted' }); if ("$($script:BlWhy -join ' , ')" -cne $x) { "$n : « $($script:BlWhy -join ' , ') »" }
        if ((Get-LogCount 'Calibration precomp interrompue.') -ne 1 -or (Get-LogCount 'Écriture annulée : calibration interrompue.') -ne 1) { "$n : journal « $($script:FkLog -join ' / ') »" }
        $l = @($script:FkLog | Where-Object { "$_".StartsWith('Calibration interrompue à l''étape') }); if ($l.Count -ne [int][bool]$c.C.ResumeKind -or ($l.Count -and -not $l[0].Contains(") : $tYc. ")) -or [bool]$script:CalResume -ne [bool]$c.Keep) { "$n : « $($l -join ' / ') », reprise $([bool]$script:CalResume)" }
        if ((Get-YCurves) -cne $cv) { "$n : courbes ou niveaux changes" }; $script:CalResume = $null
    }
}
Invoke-WpCase 'Y16' 'nouvel essai d une calibration : jugement precedent garde ; avis, puis fin de la calibration, une fois, jamais pendant l avis ; l application est rendue' {
    . (Export-TmFunctions (Get-FkMod $Wt '270') $rStopF 'calib'); function Show-AppMessage($t, $ti, $bt, $ic) { Send-YMessage $t $ti $bt $ic }
    function Complete-CalibRetestEnd { $script:BlWhy.Add("fin du nouvel essai, verification $($script:Cal.VerifyCount)"); $script:Cal = $null }
    foreach ($bb in $false, $true) {
        Start-RdCmd $yTmp @{ K = 6 } -cal (New-RdCal 'verify' 3 @{ Retests = 1; RtVLast = 2; VerifyCount = 3; Units = @(@{ RtPre = @{ Verify = @{}; Witness = @() } }) }); $script:BlFull = $true; $script:AfterCalib = 'write'; if ($bb) { $script:CalRedo = @{ Stage = 'running'; Why = '' } }
        Wait-YKill; Get-YBad "B $bb" '2.1' (@(Get-YHead '2.1') + @($y.t, $tRt, $tRw, $tRk)); if ("$($script:BlWhy -join ' , ')" -cne 'avis , avis ferme , fin du nouvel essai, verification 2') { "B $bb : « $($script:BlWhy -join ' , ') »" }
        $script:CalRedo = $null; if (-not (Test-OpIdle)) { "B $bb : application occupee" }
    }
    $script:CalResume = $null
}
Invoke-WpCase 'Y17' 'mesure sur l image, « Failed to verify Track » recu au moment de l arret : la mesure ne continue pas, aucune ecriture ensuite ; temoin : le meme refus sans arret, elle continue' {
    . (Export-TmFunctions (Get-FkMod $Wt '270') $rStopF 'calib'); function Register-ContentWriteStop($c, $w, $v) { $script:BlWhy.Add("refus $($v.Key)") }; function Save-ContentCompanion { }
    foreach ($hg in $true, $false) {
        $td = New-Object System.Collections.ArrayList; [void]$td.Add(@{ Erase = $eOne })
        Reset-Bl @{ 0 = $(if ($hg) { @{ K = 6; Late = @('** FATAL ERROR:', 'Failed to verify Track 2.1') } } else { @{ K = 6; Cut = 6; Last = 'Failed to verify Track 2.1'; Code = 1 } }) }; if (-not $hg) { $script:BlPlan[0].K = 0 }
        $script:Cal = New-RdCal 'coarse' 0 @{ Mode = 'content'; ResumeKind = $null; Content = @{ Current = @{ H = 0 }; Todo = $td } }; $null = New-ProgPlan @(, $yTmp); $script:Chain.Enqueue({ Invoke-ContentWriteNext }); Start-Gw $yTmp; Step-Bl
        if ($hg) { Wait-YKill; Step-Bl; if (-not @($script:FkLog | Where-Object { "$_".Contains('Failed to verify Track 2.1') }).Count) { 'ligne de refus pas au journal' }; Get-YBad 'arret' '2.1' (@(Get-YHead '2.1') + @($y.t, $y.m, $tRk)); if ($script:BlCmds.Count -ne 1 -or $script:BlWhy.Count) { "arret : $($script:BlCmds.Count) commandes, « $($script:BlWhy -join ' , ') »" } }
        else { [void](Wait-Bl { $script:BlCmds.Count -gt 1 } 20); if ($script:BlCmds.Count -ne 2 -or -not ([string]$script:BlWhy[0]).StartsWith('refus')) { "temoin : $($script:BlCmds.Count) commandes, « $($script:BlWhy -join ' , ') »" } }
    }
    Reset-Bl $null; $script:CalResume = $null
}
function Get-YRestBad([string]$n, [int]$stp = 5) {
    if ("$($script:BlWhy -join ' , ')" -cne "etape $stp fail $tYc , rapport False RESTAURATION ÉCHOUÉE : $tYc" -or $script:Restore) { "$n : « $($script:BlWhy -join ' , ') »" }
}
$yRestF = Join-Path $here 'gen-y-restauration.ps1'; [System.IO.File]::WriteAllText($yRestF, @'
function Set-RsStep([int]$i, [string]$s, [string]$d = '') { $script:BlWhy.Add("etape $i $s $d".Trim()) }
function Show-Tab($t) { }
function Write-RestoreReport([bool]$ok, [string]$v) { $script:BlWhy.Add("rapport $ok $v") }
function Show-RestoreResult([bool]$ok, [string]$t) { $script:BlRes = $t }
function Close-Restore { $script:Restore = $null }
'@, $utf8b)
# Restauration : Start-WriteProgress (160) ne pose pas la barre ; avec un controle, le libelle est celui de New-WriteCheck (170), et
# Rep.Rst est pose (Set-RestoreRepRules, 300)
function Set-YRestore($yr) { $script:Restore = $yr; $script:WriteProg = $null; $script:BlVerd = ''; if ($script:Rep) { $script:Rep.Rst = @{ OnOriginal = [bool]$yr.OnOriginal } }; $lblWCal.Text = $(if ($script:Rep) { 'Écriture en cours, contrôle de toutes les pistes ensuite.' } else { '' }) }
function Get-YLblBad([string]$n, [bool]$chk) { $w = $(if ($chk) { 'Écriture interrompue|h2' } else { '|' }); if ("$($lblWCal.Text)|$($script:BlVerd)" -cne $w) { "$n : libelle « $($lblWCal.Text) », icone « $($script:BlVerd) »" } }
Invoke-WpCase 'Y18' 'restauration sur une copie, avec et sans controle, pendant l ecriture, puis pendant une reecriture : echec avec la cause, « relancez la restauration » ; libelle de l onglet « Ecriture interrompue », pas « en cours »' {
    . $rWaitF; . $yRestF; function Set-WCalVerdict([string]$t, [string]$k) { $lblWCal.Text = $t; $script:BlVerd = $k }
    foreach ($md in 'sector', 'flux') { foreach ($rg in 'n=8', 'n=8;seule', 'rapide;sans;seule') {
        $n = "$md, $rg"; $rs = New-RdRestore 'write' 5; $rs.Mode = $md; $k = Start-YWrite 'k' $rg 1 6 $null { Set-YRestore $rs }; $ck = [bool]$script:Rep; if ($ck -ne ($rg -ceq 'n=8')) { "$n : controle $ck" }; $bl = Get-YBlank $k; Get-YBad $n $k (@(Get-YHead $k) + @($bl, $y.o, $y.n, $y.r)); Get-YRestBad $n; Get-YLblBad $n $ck
    } }
    Start-BlCheck @('1.0', '2.1') @{}; if (-not (Wait-Bl { $script:GwProc -and [string]$script:GwProc.Args[0] -ceq 'write' })) { 'pas de reecriture' }; $script:GwProc.Stop = 2; $script:Restore = New-RdRestore 'write' 6; $script:Rep.Rst = $script:Restore
    Wait-YKill; Get-YBad 'reecriture' '1.0' (@(Get-YHead '1.0') + @($y.p, $y.n, $y.r)); Get-YRestBad 'reecriture' 6
}
Invoke-WpCase 'Y19' 'restauration sur la disquette d origine, ecriture, reecriture, bilan recu, cylindres preserves, calibration d avant l ecriture : pistes ou image lue nommees, jamais « relancez la restauration » ni « en entier », avis de 90 secondes compris' {
    . $rWaitF; . $yRestF; . (Export-TmFunctions (Get-FkMod $Wt '270') $rStopF 'calib'); $wh = [string[]]@('write', '--drive=A', '--tracks=c=0-3:h=1', '"x.adf"'); $s0 = 'à l''arrêt de gw : {0}. Leur contenu est dans l''image lue orig.scp'
    foreach ($c in @(@{ N = 'ecriture'; P = @{ K = 3 } }, @{ N = 'cylindres preserves'; P = @{ K = 3 }; Kp = $true }, @{ N = 'bilan'; P = @{ K = 4; Late = @('No tracks verified') }; W = @($y.q, $tRk) }, @{ N = 'bilan, cylindres preserves'; P = @{ K = 4; Late = @('No tracks verified') }; Kp = $true; W = @($y.q, ($y.f -f 'c=0-1,3'), $tRk) }, @{ N = 'calibration'; P = @{ K = 3 }; C = $true; W = @($y.t, $y.m, $tRw, $y.g, $tRk) },
                     @{ N = 'calibration, aucune piste suivie'; P = @{ K = 3 }; C = $true; NoEl = $true; W = @($y.t, $y.m, $tRw, $y.g, $tRk) })) {
        $n = $c.N; $r = New-RdRestore 'write' 5; $r.OnOriginal = $true; $r.Orig = 'C:\x\orig.scp'; if ($c.Kp) { $r.KeepSpec = 'c=0-1,3'; $r.Preserved = @(2) }
        Start-RdCmd $wh $c.P -rst $r -cal $(if ($c.C) { New-RdCal 'coarse' 0 @{ ResumeKind = $null } }); if ($c.C) { $script:AfterCalib = 'restore' }; $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '3.1' = $true }; Written = $(if ($c.P.Late) { @{ '3.1' = $true } } else { @{} }) }; $k = $(if ($c.P.Late) { '3.1' } else { '2.1' }); if ($c.NoEl) { $script:EraseLog = $null; if ([string](Get-RestoreLostText)) { "$n : pistes suivies" } }; $script:BlRes = ''      # lignes deja lues : 3.1 annoncee avec le bilan
        Wait-YKill; $want = $c.W; if (-not $want) { $lo = [string](Get-RestoreLostText); if (-not $lo.Contains(($s0 -f '2.1, 3.1')) -or ($c.Kp -and -not $lo.Contains('tapez « c=0-1,3 »'))) { "$n : pistes « $lo »" }; $want = @($lo, $y.b) }
        Get-YBad $n $k (@(Get-YHead $k -Sum:([bool]$c.P.Late)) + $want) -Orig; if ($c.C) { if ($script:Restore -or -not ([string]$script:BlWhy[-1]).StartsWith('rapport False')) { "$n : « $($script:BlWhy -join ' , ') »" } } else { Get-YRestBad $n }
        if (("$($script:BlMsg -join ' ')$($script:BlRes)$($script:FkLog -join ' ')") -cmatch 'relancez l''opération|puis relancez la restauration|réécrivez l''image en entier|peut-être complète') { "$n : « $($Matches[0]) »" }
    }
    # Ecriture suivie d un controle, barre de l onglet non posee : libelle remplace
    function Set-WCalVerdict([string]$t, [string]$k) { $lblWCal.Text = $t; $script:BlVerd = $k }
    $r = New-RdRestore 'write' 5; $r.OnOriginal = $true; $r.Orig = 'C:\x\orig.scp'; $k = Start-YWrite 'k' 'n=8' 1 6 $null { Set-YRestore $r }; $lo = [string](Get-RestoreLostText); if (-not $lo) { 'avec controle : pistes non dites' }; Get-YBad 'avec controle' $k (@(Get-YHead $k) + @($lo, $y.b)) -Orig; Get-YRestBad 'avec controle'; Get-YLblBad 'avec controle' $true
    Start-BlCheck @('1.0', '2.1') @{}; if (-not (Wait-Bl { $script:GwProc -and [string]$script:GwProc.Args[0] -ceq 'write' })) { 'pas de reecriture' }; $script:GwProc.Stop = 2; $r = New-RdRestore 'write' 6; $r.OnOriginal = $true; $r.Orig = 'C:\x\orig.scp'; $script:Restore = $r; $script:Rep.Rst = $r
    Wait-YKill; $lo = [string](Get-RestoreLostText); if (-not $lo.Contains(($s0 -f '1.0'))) { "reecriture : « $lo »" }; Get-YBad 'reecriture' '1.0' (@(Get-YHead '1.0') + @($lo, $y.b)) -Orig; Get-YRestBad 'reecriture' 6
}
Invoke-WpCase 'Y20' 'ecriture de la Bibliotheque arretee : image ecrite, fichier derive, reecriture du controle, sans calibration jamais « rien n a ete ecrit » ni « terminee » ; champ Pistes redit ; ecriture d essai : image pas ecrite ; etat rendu a la page, oublie a l operation suivante' {
    . (Export-TmFunctions (Get-FkMod $Wt '140') @('Enter-OpOverride', 'Exit-OpOverride', 'Show-LibEndNotice', 'Set-WTabNotice') 'avis'); . (Export-TmFunctions (Get-FkMod $Wt '270') $rStopF 'calib'); function Save-Config { return $true }; function Invoke-FluxWritePrep($i, $f, $o, $u) { return (& $script:BlFluxPrep $i $f $o $u) }
    # 's' : gw ecrit vraiment une copie preparee de l image SCP (Prep, et non Written)
    foreach ($c in @(@('o', 'rapide;sans;seule', ''), @('o', 'rapide;sans;seule', '', $true), @('s', 'rapide;sans;seule', ''), @('o', 'rapide;seule', 'c=0-3'), @('k', 'n=8', ''), @('k', 'n=8;seule', ''), @('calibration', '', 'c=0-3'))) {
        $n = "$($c[0]) $($c[1]) $($c[2]) $(if ($c[3]) { 'fichier derive' })"; $cal = ($c[0] -ceq 'calibration')
        if ($cal) { Start-RdCmd $yTmp @{ K = 6 } -cal (New-RdCal 'coarse' 0 @{ ResumeKind = $null }); $script:AfterCalib = 'write'; $script:OpOverride = $null; Enter-OpOverride 'library'; $script:OpOverride.Started = $true; Wait-YKill; $k = '2.1' }
        else { Start-BlLibWrite $c[0] $c[1] $null; if (-not (Wait-Bl { $script:GwProc -and [string]$script:GwProc.Args[0] -ceq 'write' })) { "$n : pas d ecriture" }; $script:GwProc.Stop = 4; if ($c[3]) { $script:OpOverride.Written = $false; $script:OpOverride.Prep = $false }; if ($c[0] -ceq 's' -and ($script:OpOverride.Written -or -not $script:OpOverride.Prep)) { "$n : pas une copie preparee" }; Wait-YKill; $k = $(if ([string]$script:GwProc.Lines[3] -match '^T(\d+\.\d+)') { $Matches[1] }) }
        $script:WriteSel = $c[2]; [void](Wait-BlQuiet); $h = $script:OpOverride.Hang; if (-not $h -or [string]$h.Track -cne $k -or [bool]$h.Cal -ne $cal) { "$n : etat « $($h.Track) $($h.Cal) »" }
        $script:FkLog.Clear(); Exit-OpOverride; $j = @($script:FkLog | Where-Object { "$_".StartsWith('Bibliothèque : ') }); $w = [string]$script:WTabNotice; if (-not $script:LibOpLast.Hang) { "$n : page pas prevenue" }
        $xj = $(if ($cal) { "Bibliothèque : opération interrompue, gw ne répondait plus pendant l'écriture d'essai de la piste $k. L'image n'a pas été écrite. L'onglet Écriture garde" } else { "Bibliothèque : opération interrompue, gw ne répondait plus pendant l'écriture de la piste $k. La disquette n'est pas utilisable en l'état. $(if ($c[2]) { 'Relancez cette écriture avec le même champ Pistes (« c=0-3 ») ; n''écrivez pas les autres pistes.' } else { 'Réécrivez l''image en entier.' }) L'onglet Écriture garde" })
        if ($j.Count -ne 1 -or -not ([string]$j[0]).StartsWith($xj) -or -not $w.Contains($(if ($cal) { "Calibration interrompue à la piste $k : " } else { "Écriture interrompue à la piste $k : " }))) { "$n : « $($j -join ' / ') », avis « $w »" }
    }
    # Reecriture du controle, bilan de l operation deja rendu : interrompue, et non « terminee, ecriture a refaire »
    Start-BlCheck @('1.0', '2.1') @{}; $script:OpOverride = $null; Enter-OpOverride 'library'; $script:OpOverride.Started = $true; $script:OpOverride.Written = $true; if (-not (Wait-Bl { $script:GwProc -and [string]$script:GwProc.Args[0] -ceq 'write' })) { 'pas de reecriture' }; $script:GwProc.Stop = 2; Wait-YKill
    [void](Wait-BlQuiet); $h = $script:OpOverride.Hang; if (-not $h -or [string]$h.Track -cne '1.0' -or $h.Cal -or [object]::ReferenceEquals($script:LastCheck, $script:OpOverride.Check0)) { "reecriture : etat « $($h.Track) $($h.Cal) »" }
    $script:FkLog.Clear(); Exit-OpOverride; $j = @($script:FkLog | Where-Object { "$_".StartsWith('Bibliothèque : ') }); if ($j.Count -ne 1 -or -not ([string]$j[0]).StartsWith('Bibliothèque : opération interrompue, gw ne répondait plus pendant l''écriture de la piste 1.0. ')) { "reecriture : « $($j -join ' / ') »" }
    # Operation suivante : etat d avant oublie, surcharge neuve ou reprise ; fin normale : textes d avant
    foreach ($re in $false, $true) { $script:OpOverride = $null; if ($re) { Enter-OpOverride 'library'; $script:OpOverride.Hang = @{ Track = '2.1' } }; Enter-OpOverride 'library'; $script:FkLog.Clear(); $script:OpOverride.Written = $true; Exit-OpOverride; if (($script:FkLog -join ' ').Contains('interrompue') -or $script:LibOpLast.Hang) { "operation suivante, reprise $re : « $($script:FkLog -join ' / ') »" } }
    $script:OpOverride = $null; $script:LibOpLast = $null; $script:FluxWrite = $null; $script:WriteSplice = $null
}
Invoke-WpCase 'Y25' 'titre et cause de chaque arret : ecriture, puis lecture ou effacement abandonne, avis deja montre ou encore en attente : l ancien avis va au journal, le nouveau a son titre' {
    foreach ($wait in $false, $true) { foreach ($v in 'read', 'erase') {
        $n = "attente $wait, puis $v"; Start-RdCmd $yTmp @{ K = 6 }; $script:LevelFieldsPending = $wait; Wait-YKill; Step-BlN 20; if ($script:BlMsg.Count -ne [int](-not $wait) -or [bool]$script:GwHangMsg -ne $wait -or [bool]$script:GwHangWr -ne $wait -or (-not $wait -and -not ([string]$script:BlMsg[0]).StartsWith('Écriture interrompue|OK|Warning|'))) { "$n : $($script:BlMsg.Count) avis, « $($script:BlMsg[0]) »" }; $script:BlMsg.Clear()
        if ($v -ceq 'read') { $script:BlPlan = @{ 1 = $rHg }; Start-Gw $rTmp } else { $script:BlPlan = @{ 1 = @{ K = 1 }; 2 = @{ K = 1 }; 3 = @{ K = 1 } }; $script:Cal = @{ Mode = 'full' }; $script:Chain.Enqueue({ $script:BlWhy.Add('etape suivante') }); Start-Gw $eOne }
        [void](Wait-Bl { -not $script:GwProc -and -not $script:GwPortRetry } 1000); $script:LevelFieldsPending = $false; Step-BlN 50
        if ($script:BlMsg.Count -ne 1 -or -not ([string]$script:BlMsg[0]).StartsWith($(if ($v -ceq 'read') { "Lecture interrompue|OK|Warning|$($tRm -f '0.1')" } else { "Effacement interrompu|OK|Warning|$($tN -f '0.0')" })) -or $script:GwHangWr) { "$n : « $($script:BlMsg -join ' / ') »" }
        if ($v -ceq 'erase' -and "$($script:BlWhy -join ' , ')" -cne "calibration : $tC") { "$n : « $($script:BlWhy -join ' , ') »" }; if (@($script:FkLog | Where-Object { "$_".StartsWith(($y.a -f '2.1')) }).Count -ne [int]$wait) { "$n : ancien avis au journal" }
    } }
}
Invoke-WpCase 'Y24' 'ecriture arretee, en anglais : aucun texte francais, tous les {n} remplaces, avis de 90 secondes et sa barre d etat compris ; couleur courante au journal' {
    $o = New-Object System.Collections.Generic.List[string]; $script:Lang = 'en'
    try {
        $og = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp' }; $ca = @{ Mode = 'full'; Stage = 'coarse' }
        foreach ($c in @(@{ N = 'image'; El = $true }, @{ N = 'bilan'; S = $true }, @{ N = 'champ'; Sel = 'c=0-3' }, @{ N = 'reecriture'; R = 1 }, @{ N = 'calibration'; C = $ca }, @{ N = 'nouvel essai'; C = @{ Mode = 'std'; Stage = 'verify'; Retests = 1; RtVLast = 2; Units = @(@{ RtPre = @{} }) } }, @{ N = 'copie'; Rs = @{ Stage = 'write'; Orig = 'C:\x\orig.scp' } }, @{ N = 'original'; Rs = $og; Op = '2.1' }, @{ N = 'original, bilan'; S = $true; Rs = @{ Stage = 'write'; OnOriginal = $true; Orig = 'C:\x\orig.scp'; KeepSpec = 'c=0-1' } }, @{ N = 'original, calibration'; Rs = $og; C = $ca })) {
            Reset-Bl $null; $script:GwLastArgs = $yTmp; $script:GwLastLine = "T2.1: Writing Track $sFx"; $script:GwWriteSummary = [bool]$c.S; $script:WriteSel = [string]$c.Sel; if ($c.R) { $script:Rep = @{ Round = 1 } }; $script:Cal = $c.C; $script:Restore = $c.Rs; $script:WriteOpen = [string]$c.Op; $script:AfterCalib = $(if ($c.C) { 'write' } else { '' }); if ($c.El) { $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{ '3.1' = $true }; Written = @{} } }
            $script:GwHang = @{ Kind = 'write'; Max = 0; Track = '2.1'; Sec = 120; Disk = ''; Stuck = $false }; if (Test-GwHangEnd -1) { "$($c.N) : relance" }; if (-not $script:GwHangWr) { "$($c.N) : pas une ecriture" }; $o.Add([string]$script:GwHangMsg); $o.Add([string]$script:GwHangWhy); $o.AddRange($script:FkLog)
        }
        foreach ($t in 'Écriture interrompue', $tYi, 'Calibration rapide : écriture interrompue, champs --precomp remis au profil de la référence (le profil décalé ne valait que pour la disquette écrite).') { $o.Add((T $t)) }
        foreach ($t in $tNw, $tNo, $tNb) { $o.Add(((T $t) -f '2.1', '2.1', '120')) }
    } finally { $script:Lang = 'fr'; $script:GwWriteSummary = $false; Reset-Bl $null }
    foreach ($l in $o) { if ($l -match '[éèêàùçÉ«»]|\{\d\}|\b(gw ne|piste|pendant|lecture|disquette|interrompue)\b') { $l } }
    foreach ($k in 'for 120 s while writing track 2.1: Studio stopped it and does not restart the write.', 'Track 2.1 may be incomplete.', 'so blank: 3.1.', 'may be complete, but nothing guarantees it', 'with the same Tracks field ("c=0-3")', 'keep their previous write', 'an incomplete test write', 'nothing from this pass is kept', 'without the new trial', 'then start the restoration again.', 'the disk before restoring these tracks.', 'type "c=0-1" in the Tracks field', 'If the original disk is in the drive', 'then write the whole image again.', 'had stopped responding during a write', 'Write interrupted', 'after 120 s of silence. Then check the USB cable and the disk, and start the operation again.', 'after 120 s of silence and tell you what to do.', 'Track 2.1: gw is not responding, Studio will soon stop this write') { if (-not @($o | Where-Object { "$_".Contains($k) }).Count) { "absent : $k" } }
    $lc = $script:LogColors; $script:LogColors = @{ cmd = 'cmd'; dim = 'dim'; std = 'std'; ok = 'ok'; warn = 'warn'; err = 'err' }; $k = "gw ne répondait plus depuis {0} s pendant l'écriture de la piste {1} : Studio l'a arrêté et ne relance pas l'écriture."
    try { foreach ($l in @(($k -f 120, '2.1'), [string]("$($script:I18n[$k])" -f 120, '2.1'))) { $co = [string](Get-LogColor $l); if ($co -cne 'std') { "$co : « $l »" } } } finally { $script:LogColors = $lc }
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
