param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 (etape 12p) : fichiers de l utilisateur : un echec d ecriture ou de lecture n est jamais tenu pour une reussite. Harnais
# reel de logic-table-motif-secours (de $mods a « fin du harnais ») : vraies fonctions de tous les modules fn, controles jamais
# affiches, donnees fabriquees. Les appels eprouves tournent sous ErrorActionPreference = 'Continue', comme dans l application
# (commun.ps1 pose Stop, qui cacherait ces defauts) : Invoke-Fc.
#  F1  Save-Config en echec (dossier absent, fichier en lecture seule, fichier tenu ouvert) : faux, rien de retenu, l appel
#      suivant au meme contenu ecrit ; copie datee des lecteurs jamais perimee ; bouton « Enregistrer » ; fermeture (vrai
#      gestionnaire de 600) : question, « Non » reste, arret de Windows sans question.
#  F2  saut d enregistrement : fichier change ou disparu : reecrit ; date seule changee : rien d ecrit ; seance type comptee.
#  F1b, F1c, F1d et F2b passent aussi avant la correction sous PowerShell 7 : gardes, a lire sous Windows PowerShell 5.1 (integration
#      continue) ; F1a prouve la correction de l enregistrement.
#  F3  Load-Config : fichier vide ou sans objet garde sous .illisible ; fichier tenu ouvert : nouvelles lectures, une ligne,
#      aucun enregistrement avant sa copie ; fermeture sans enregistrement demande : fichier intact, reglages non enregistres dits ;
#      dossier absent puis revenu : jamais perdu sans un mot ; copie impossible ; fichier
#      absent ; ligne « Config » du demarrage ; anglais.
#  F4  export du journal et rapport de la page « Ecrire » : reussite dite apres l ecriture seulement, echec dit.
#  F5  « Oublier… » avec une copie de secours tronquee, tenue ouverte, puis de nouveau lisible.
# Non couvert ici : vrai partage reseau, executable signe, boites de dialogue reelles.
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
$hz = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'logic-table-motif-secours.ps1'), [System.Text.Encoding]::UTF8)
$z1 = $hz.IndexOf('function Get-Ast('); $z2 = $hz.IndexOf('# === fin du harnais')
if ($z1 -lt 0 -or $z2 -lt $z1) { throw 'harnais de logic-table-motif-secours introuvable' }
$genH = Join-Path $here 'gen-harnais.ps1'
[System.IO.File]::WriteAllText($genH, $hz.Substring($z1, $z2 - $z1), (New-Object System.Text.UTF8Encoding($true)))
. $genH

# --- Gestionnaires reels de 540 et 600 ------------------------------------------------------------------------------------
$tIf = [System.Management.Automation.Language.IfStatementAst]; $tSb = [System.Management.Automation.Language.ScriptBlockExpressionAst]
function Get-FcStmt([string]$mod, [string]$start) {
    $f = @(Get-ChildItem -LiteralPath $mods -Filter "$mod-*.ps1" -File)[0].FullName
    $s = @((Get-Ast $f).EndBlock.Statements | Where-Object { $_.Extent.Text.StartsWith($start) })
    if ($s.Count -ne 1) { throw "instruction introuvable : $mod $start ($($s.Count))" }
    return $s[0]
}
function Get-FcBody($st) { return @($st.FindAll({ param($x) $x -is $tSb }, $true))[0].Extent.Text }
$svIf = @((Get-FcStmt '540' '$btnSaveLog.Add_Click(').FindAll({ param($x) $x -is $tIf -and $x.Extent.Text.StartsWith('if ($d.ShowDialog()') }, $true)); if ($svIf.Count -ne 1) { throw 'bouton « Exporter » introuvable' }
$genG = Join-Path $here 'gen-gestionnaires.ps1'
[System.IO.File]::WriteAllText($genG, ((@(('function Invoke-FcClose ' + (Get-FcBody (Get-FcStmt '600' '$form.Add_FormClosing('))), ('function Invoke-FcSaveBtn ' + (Get-FcBody (Get-FcStmt '540' '$btnCfgSave.Add_Click('))),
    ("function Invoke-FcExportBtn(`$d) {`r`n" + $svIf[0].Extent.Text + "`r`n}"), ("function Write-FcStart(`$loaded) {`r`n" + (Get-FcStmt '600' 'if ($loaded)').Extent.Text + "`r`n}")) -join "`r`n`r`n") + "`r`n"), $utf8)
. $genG
$timer = New-Object PSObject; $timer | Add-Member ScriptMethod Stop { $script:FcStopped++ }
function Stop-LibSearch { }
function Close-PatternFiles { }
$script:FcSleep = 0; $script:FcFree = 0; $script:FcLock = $null; $script:FcStopped = 0
function Start-Sleep([int]$Milliseconds = 0, [int]$Seconds = 0) { $script:FcSleep++; if ($script:FcFree -gt 0 -and $script:FcSleep -ge $script:FcFree) { Close-Fc } }   # attente comptee ; FcFree : verrou leve a cette attente
function Open-Fc([string]$p) { $script:FcLock = [System.IO.File]::Open($p, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None) }
function Close-Fc { if ($script:FcLock) { $script:FcLock.Dispose(); $script:FcLock = $null } }
function Invoke-Fc([scriptblock]$do) {
    # Comme dans l application : une erreur de commande n est pas bloquante ; elle n est pas affichee ici
    $eap = $ErrorActionPreference
    try { $ErrorActionPreference = 'Continue'; return (& $do 2>$null) } finally { $ErrorActionPreference = $eap }
}
function Save-Fc { return [bool](Invoke-Fc { Save-Config }) }
function Close-FcApp([string]$reason, [string]$answer) {
    # Fermeture de la fenetre : @{ Cancel ; Stopped ; Msg }
    $script:Answer = $answer; $script:MsgText = @(); $script:FcStopped = 0; $ev = New-Object PSObject -Property @{ Cancel = $false; CloseReason = $reason }
    [void](Invoke-Fc { $ev | ForEach-Object { Invoke-FcClose } }); $script:Answer = 'OK'
    return @{ Cancel = [bool]$ev.Cancel; Stopped = $script:FcStopped; Msg = @($script:MsgText) }
}
function Reset-Fc([string]$tag) { Close-Fc; Reset-Sk $tag; $script:CfgHold = $null; $script:FcSleep = 0; $script:FcFree = 0; $script:FcDir = Split-Path -Parent $script:ConfigFile; Set-Setting 'cleanPasses' 2 }
function Get-FcPasses { return [int](Read-Sk $script:ConfigFile).tools.passes }
function Get-FcText([string]$p) { if (-not [System.IO.File]::Exists($p)) { return '(absent)' }; return [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) }
function Step-Fc { $script:TNow = $script:TNow.AddMinutes(1) }
$errS = 'ERREUR sauvegarde configuration : *'

try {
'--- F1 : enregistrement en echec'
foreach ($c in 'dossier absent', 'lecture seule', 'tenu ouvert') {
    $e = @(); Reset-Fc 'f1'; if (-not (Save-Fc)) { $e += 'premier enregistrement' }
    Set-Setting 'cleanPasses' 4; Step-Fc; $away = $script:FcDir + '-parti'
    if ($c -ceq 'dossier absent') { if (Test-Path -LiteralPath $away) { Remove-Item -LiteralPath $away -Recurse -Force }; [System.IO.Directory]::Move($script:FcDir, $away) }
    elseif ($c -ceq 'lecture seule') { [System.IO.File]::SetAttributes($script:ConfigFile, 'ReadOnly') } else { Open-Fc $script:ConfigFile }
    $script:Log.Clear(); $r1 = Save-Fc; $r2 = Save-Fc; $nl = Get-LogN $errS; $last = $script:LastCfgSave
    [void](Invoke-Fc { Invoke-FcSaveBtn }); $btn = Get-LogN 'Paramètres enregistrés : *'
    if ($c -ceq 'dossier absent') { [System.IO.Directory]::Move($away, $script:FcDir) } elseif ($c -ceq 'lecture seule') { [System.IO.File]::SetAttributes($script:ConfigFile, 'Normal') } else { Close-Fc }
    if ($r1 -or $r2) { $e += "echec rendu vrai ($r1, $r2)" }; if ($null -ne $last) { $e += 'echec retenu' }; if ($nl -ne 2) { $e += "$nl ligne(s) d erreur" }; if ($btn) { $e += 'bouton : « Paramètres enregistrés »' }
    $r3 = Save-Fc; $p = 0; try { $p = Get-FcPasses } catch { $p = -1 }
    if (-not $r3 -or $p -ne 4) { $e += "meme contenu, obstacle leve : $r3, passes $p" }
    Chk "F1$(@{ 'dossier absent' = 'a'; 'lecture seule' = 'b'; 'tenu ouvert' = 'c' }[$c])" ($e.Count -eq 0) "$c : faux, une ligne par essai, rien de retenu, « Enregistrer » n annonce rien ; obstacle leve : le meme contenu est ecrit ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"
}
# Copie datee avant une modification des lecteurs : faite d un fichier a jour, meme apres un enregistrement rate
Reset-Fc 'f1d'; [void](Save-Fc); Set-Setting 'cleanPasses' 4; $away = $script:FcDir + '-parti'; if (Test-Path -LiteralPath $away) { Remove-Item -LiteralPath $away -Recurse -Force }
[System.IO.Directory]::Move($script:FcDir, $away); [void](Save-Fc); [System.IO.Directory]::Move($away, $script:FcDir)
$pr = Invoke-Fc { Protect-DriveData @('A') }; $pb = 0; if ($pr.Bak) { $pb = [int](Read-Sk ([string]$pr.Bak)).tools.passes }
Chk 'F1d' ($pr.Ok -and $pr.Copy -and $pb -eq 4) "copie datee des lecteurs apres un enregistrement rate : reglages du moment (passes $pb), pas le fichier perime"
# Fermeture
$e = @(); Reset-Fc 'f1e'; [void](Save-Fc); Set-Setting 'cleanPasses' 4; [System.IO.File]::SetAttributes($script:ConfigFile, 'ReadOnly')
$no = Close-FcApp 'UserClosing' 'No'; $yes = Close-FcApp 'UserClosing' 'Yes'; $win = Close-FcApp 'WindowsShutDown' 'No'
[System.IO.File]::SetAttributes($script:ConfigFile, 'Normal'); $ok = Close-FcApp 'UserClosing' 'No'
$qx = "La configuration n'a pas pu être enregistrée dans « GreaseweazleGUI.json » (voir le journal). Quitter quand même ? Les réglages et les calibrations changés depuis le dernier enregistrement seront perdus. Répondez Non pour rester dans l'application le temps que ce fichier soit de nouveau accessible."
if (-not $no.Cancel -or $no.Stopped -or ($no.Msg -join '|') -cne $qx) { $e += "Non : annulee $($no.Cancel), « $($no.Msg -join '|') »" }
if ($yes.Cancel -or $yes.Stopped -ne 1 -or $yes.Msg.Count -ne 1) { $e += "Oui : annulee $($yes.Cancel)" }
if ($win.Cancel -or $win.Stopped -ne 1 -or $win.Msg.Count) { $e += 'arret de Windows : question' }
if ($ok.Cancel -or $ok.Stopped -ne 1 -or $ok.Msg.Count -or (Get-FcPasses) -ne 4) { $e += 'fermeture ordinaire' }
Chk 'F1e' ($e.Count -eq 0) "fermeture, enregistrement en echec : question, « Non » reste ouverte, « Oui » ferme ; arret de Windows : aucune question ; enregistrement reussi : ferme sans rien dire ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"

'--- F2 : enregistrement omis seulement si le fichier est encore celui de Studio'
$e = @(); Reset-Fc 'f2'; [void](Save-Fc); $t0 = Get-FcText $script:ConfigFile
Step-Fc; [System.IO.File]::WriteAllText($script:ConfigFile, $t0.Replace('"passes":', '"passes" :'), $utf8); $r = Save-Fc; $t1 = Get-FcText $script:ConfigFile
if (-not $r -or $t1.Contains('"passes" :') -or $t1 -ceq $t0) { $e += 'fichier change, autre taille : pas reecrit' }
Step-Fc; [System.IO.File]::WriteAllText($script:ConfigFile, $t1.Replace('"passes":', '"passeZ":'), $utf8); [System.IO.File]::SetLastWriteTimeUtc($script:ConfigFile, [datetime]::UtcNow.AddMinutes(3)); $r = Save-Fc
if (-not $r -or (Get-FcText $script:ConfigFile).Contains('passeZ')) { $e += 'fichier change, meme taille : pas reecrit' }
Step-Fc; [System.IO.File]::Delete($script:ConfigFile); $r = Save-Fc; if (-not $r -or -not (Test-Path -LiteralPath $script:ConfigFile)) { $e += 'fichier disparu : pas reecrit' }
$t2 = Get-FcText $script:ConfigFile; $dt = [datetime]::UtcNow.AddMinutes(-7); Step-Fc; [System.IO.File]::SetLastWriteTimeUtc($script:ConfigFile, $dt); $r = (Save-Fc) -and (Save-Fc)
if (-not $r -or (Get-FcText $script:ConfigFile) -cne $t2 -or [math]::Abs(([System.IO.File]::GetLastWriteTimeUtc($script:ConfigFile) - $dt).TotalSeconds) -gt 3) { $e += 'date seule changee : reecrit' }
Chk 'F2a' ($e.Count -eq 0) "contenu inchange pour Studio : fichier change par ailleurs (autre taille ; meme taille) ou disparu : reecrit ; date seule changee, meme texte : rien d ecrit ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"
# Seance type : 40 appels (commandes gw), reglages changes 3 fois : 4 ecritures ; la date _saved change a chaque appel
Reset-Fc 'f2b'; [void](Save-Fc); Clear-Sk; $script:CfgHold = $null; [void](Invoke-Fc { Load-Config }); $nw = 0; $was = Get-FcText $script:ConfigFile
foreach ($i in 1..40) { Step-Fc; if (@(11, 21, 31) -contains $i) { Set-Setting 'cleanPasses' (2 + [int](($i - 1) / 10)) }; [void](Save-Fc); $t = Get-FcText $script:ConfigFile; if ($t -cne $was) { $nw++; $was = $t } }
"         seance type : $nw ecriture(s) pour 40 appels"
Chk 'F2b' ($nw -eq 4) "seance type : 40 appels, 3 changements : $nw ecritures (4 attendues : la premiere apres le chargement, puis une par changement)"

'--- F3 : lecture de la configuration'
$e = @(); $bads = [ordered]@{ 'vide' = ''; 'blancs' = "  `r`n "; 'liste vide' = '[]'; 'null' = 'null'; 'texte' = '"abc"'; 'nombre' = '12' }
foreach ($k in $bads.Keys) {
    Reset-Fc 'f3a'; $ill = $script:ConfigFile + '.illisible'; [System.IO.File]::WriteAllText($script:ConfigFile, [string]$bads[$k], $utf8); $script:Log.Clear()
    $l = [bool](Invoke-Fc { Load-Config }); $n1 = Get-LogN 'Configuration illisible, valeurs par défaut conservées : *'; $n2 = Get-LogN 'Configuration illisible gardée sous le nom GreaseweazleGUI.json.illisible ; *'
    if ($l -or $n1 -ne 1 -or $n2 -ne 1 -or -not (Test-Path -LiteralPath $ill) -or (Get-FcText $ill) -cne [string]$bads[$k]) { $e += "$k : lue $l, lignes $n1 et $n2" }
    if (-not (Save-Fc) -or -not (Read-Sk $script:ConfigFile).write) { $e += "$k : enregistrement suivant" }
}
Chk 'F3a' ($e.Count -eq 0) "fichier sans objet ($(@($bads.Keys) -join ', ')) : illisible, copie gardee, deux lignes, puis enregistrement normal ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"
$e = @(); Reset-Fc 'f3b'; Set-Setting 'cleanPasses' 4; [void](Save-Fc); $good = Get-FcText $script:ConfigFile; $ill = $script:ConfigFile + '.illisible'
Clear-Sk; Set-Setting 'cleanPasses' 2; $l = [bool](Invoke-Fc { Load-Config }); if (-not $l -or $script:FcSleep -ne 0 -or [int](Get-Setting 'cleanPasses') -ne 4 -or $script:Log.Count) { $e += "lecture ordinaire : $l, $($script:FcSleep) attente(s), $($script:Log.Count) ligne(s)" }
Clear-Sk; Set-Setting 'cleanPasses' 2; Open-Fc $script:ConfigFile; $script:FcSleep = 0; $script:FcFree = 2; $l = [bool](Invoke-Fc { Load-Config }); Close-Fc
if (-not $l -or [int](Get-Setting 'cleanPasses') -ne 4 -or $script:Log.Count -or $script:FcSleep -ne 2) { $e += "verrou bref : $l, passes $(Get-Setting 'cleanPasses'), $($script:Log.Count) ligne(s)" }
Chk 'F3b' ($e.Count -eq 0) "lecture reussie du premier coup : aucune attente ; verrou leve pendant les nouvelles lectures : configuration chargee, aucune ligne ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"
$e = @(); Clear-Sk; Set-Setting 'cleanPasses' 2; Open-Fc $script:ConfigFile; $script:FcSleep = 0; $script:FcFree = 0; $l = [bool](Invoke-Fc { Load-Config }); $lg = @($script:Log)
if ($l -or $lg.Count -ne 1 -or $lg[0] -cnotlike "Configuration « GreaseweazleGUI.json » présente mais impossible à lire (*) : valeurs par défaut pour l'instant. Studio n'y enregistre rien tant qu'elle reste inaccessible, *" -or $script:FcSleep -ne 3) { $e += "chargement : $l, $($script:FcSleep) attente(s), « $($lg -join '|') »" }
$s = @(foreach ($i in 1..3) { Set-Setting 'cleanPasses' (2 + $i % 2); Save-Fc }); if ($s -contains $true -or $script:Log.Count -ne 1) { $e += "enregistrements pendant le verrou : $($s -join ','), $($script:Log.Count) ligne(s)" }
[void](Invoke-Fc { Invoke-FcSaveBtn }); if ($script:Log.Count -ne 2 -or $script:Log[1] -cne $lg[0]) { $e += 'bouton « Enregistrer » : raison pas redite' }
Close-Fc; if ((Get-FcText $script:ConfigFile) -cne $good -or (Test-Path -LiteralPath $ill)) { $e += 'fichier touche pendant le verrou' }
$script:Log.Clear(); $r = Save-Fc
if (-not $r -or -not (Test-Path -LiteralPath $ill) -or (Get-FcText $ill) -cne $good -or (Get-FcPasses) -ne 3 -or $script:Log.Count -ne 1 -or $script:Log[0] -cnotlike 'Configuration « GreaseweazleGUI.json » de nouveau accessible : gardée sous le nom « GreaseweazleGUI.json.illisible » *') { $e += "verrou leve : $r, « $(@($script:Log) -join '|') »" }
Set-Setting 'cleanPasses' 4; $script:Log.Clear(); if (-not (Save-Fc) -or $script:Log.Count -or (Get-FcText $ill) -cne $good) { $e += 'enregistrement suivant : copie refaite ou ligne' }
Chk 'F3c' ($e.Count -eq 0) "fichier tenu ouvert au demarrage : une seule ligne, aucun enregistrement, fichier intact ; libere : garde sous .illisible, puis enregistrements normaux ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"
$e = @()
$um = "La configuration « GreaseweazleGUI.json » n'avait pas pu être lue au démarrage : elle est laissée telle quelle et sera relue au prochain lancement. Les réglages changés pendant cette séance ne sont pas enregistrés."
foreach ($c in 'rien fait', 'enregistrement refuse') {
    Reset-Fc 'f3d'; Set-Setting 'cleanPasses' 4; [void](Save-Fc); $good = Get-FcText $script:ConfigFile; Clear-Sk; Set-Setting 'cleanPasses' 2; Open-Fc $script:ConfigFile; [void](Invoke-Fc { Load-Config })
    if ($c -cne 'rien fait') { [void](Save-Fc) }; Close-Fc; Step-Fc; $k = Close-FcApp 'UserClosing' 'OK'; $now = Get-FcText $script:ConfigFile; $ill = Test-Path -LiteralPath ($script:ConfigFile + '.illisible')
    if ($c -ceq 'rien fait') { if ($k.Cancel -or ($k.Msg -join '|') -cne $um -or $now -cne $good -or $ill) { $e += "$c : fichier remplace a la fermeture, ou « $($k.Msg -join '|') »" } }
    elseif ($k.Cancel -or $k.Msg.Count -ne 1 -or $k.Msg[0] -cnotlike '*gardée sous le nom « GreaseweazleGUI.json.illisible »*' -or -not $ill -or (Get-FcText ($script:ConfigFile + '.illisible')) -cne $good) { $e += "$c : $($k.Msg.Count) message(s)" }
}
# Dossier absent au chargement et au premier enregistrement, puis revenu : la fermeture enregistre, l ancien fichier garde de cote
Reset-Fc 'f3d2'; Set-Setting 'cleanPasses' 4; [void](Save-Fc); $good = Get-FcText $script:ConfigFile; $away = $script:FcDir + '-parti'; if (Test-Path -LiteralPath $away) { Remove-Item -LiteralPath $away -Recurse -Force }
[System.IO.Directory]::Move($script:FcDir, $away); Clear-Sk; $script:CfgHold = $null; Set-Setting 'cleanPasses' 2; [void](Invoke-Fc { Load-Config }); Set-Setting 'cleanPasses' 3; $s = Save-Fc; [System.IO.Directory]::Move($away, $script:FcDir)
$k = Close-FcApp 'UserClosing' 'OK'; $ill = $script:ConfigFile + '.illisible'
if ($s -or $k.Cancel -or $k.Msg.Count -ne 1 -or $k.Msg[0] -cnotlike '*gardée sous le nom « GreaseweazleGUI.json.illisible »*' -or (Get-FcPasses) -ne 3 -or (Get-FcText $ill) -cne $good) { $e += "dossier revenu : $s, $($k.Msg.Count) message(s), passes $(Get-FcPasses)" }
# Verrou au demarrage, leve, reglage change, aucun enregistrement : dit a la fermeture par l utilisateur ; arret de Windows : rien
foreach ($why in 'UserClosing', 'WindowsShutDown') {
    Reset-Fc 'f3d3'; Set-Setting 'cleanPasses' 4; [void](Save-Fc); $good = Get-FcText $script:ConfigFile; Clear-Sk; Set-Setting 'cleanPasses' 2; Open-Fc $script:ConfigFile; [void](Invoke-Fc { Load-Config }); Close-Fc; Set-Setting 'cleanPasses' 3
    $k = Close-FcApp $why 'OK'; if ($k.Cancel -or ($k.Msg -join '|') -cne $(if ($why -ceq 'UserClosing') { $um } else { '' }) -or (Get-FcText $script:ConfigFile) -cne $good) { $e += "reglage change, $why : « $($k.Msg -join '|') »" }
}
Chk 'F3d' ($e.Count -eq 0) "configuration non lue, puis fermeture : aucun enregistrement demande : fichier intact, reglages dits non enregistres, un nouveau demarrage le relit ; dossier revenu apres un enregistrement rate : enregistre, ancien fichier garde ; sinon : garde de cote, et la fenetre nomme la copie ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"
$e = @(); Reset-Fc 'f3e'; $ill = $script:ConfigFile + '.illisible'; [void](New-Item -ItemType Directory -Path $ill); [System.IO.File]::WriteAllText($script:ConfigFile, '{ tronque', $utf8); $script:Log.Clear(); $l = [bool](Invoke-Fc { Load-Config }); $n0 = $script:Log.Count
$s1 = Save-Fc; $s2 = Save-Fc; if ($l -or $s1 -or $s2 -or (Get-FcText $script:ConfigFile) -cne '{ tronque' -or $script:Log.Count -ne $n0 -or $script:Log[$n0 - 1] -cnotlike "Configuration illisible non gardée : * Studio n'enregistre rien tant qu'elle n'a pas pu être gardée sous le nom « GreaseweazleGUI.json.illisible » : si ce nom est déjà pris, déplacez ce qui le porte.") { $e += "copie impossible : $s1, $s2, « $(@($script:Log) -join '|') »" }
[System.IO.Directory]::Delete($ill); if (-not (Save-Fc) -or (Get-FcText $ill) -cne '{ tronque' -or -not (Read-Sk $script:ConfigFile).write) { $e += 'copie possible : pas gardee ou pas enregistree' }
Reset-Fc 'f3e2'; [void](New-Item -ItemType Directory -Path ($script:ConfigFile + '.illisible')); [System.IO.File]::WriteAllText($script:ConfigFile, '', $utf8); [void](Invoke-Fc { Load-Config }); if (-not (Save-Fc)) { $e += 'fichier vide, copie impossible : bloque' }
Reset-Fc 'f3e3'; $script:Log.Clear(); $l = [bool](Invoke-Fc { Load-Config }); $s = Save-Fc; if ($l -or -not $s -or $script:Log.Count -or $script:FcSleep -or (Test-Path -LiteralPath ($script:ConfigFile + '.illisible'))) { $e += "premier lancement : $l, $s, $($script:Log.Count) ligne(s)" }
Reset-Fc 'f3e4'; [void](Invoke-Fc { Load-Config }); [System.IO.File]::WriteAllText($script:ConfigFile, $good, $utf8); $s = Save-Fc; $x = $script:ConfigFile + '.illisible'; if (-not $s -or -not (Test-Path -LiteralPath $x) -or (Get-FcText $x) -cne $good) { $e += 'fichier absent puis revenu : ecrase' }
Chk 'F3e' ($e.Count -eq 0) "illisible et copie impossible : rien d enregistre avant la copie ; fichier vide : pas de blocage ; premier lancement : aucun avis, enregistre ; fichier absent au demarrage puis revenu : garde de cote ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"
$e = @(); Reset-Fc 'f3f'; $script:Log.Clear(); Write-FcStart $false; [System.IO.File]::WriteAllText($script:ConfigFile, '', $utf8); Write-FcStart $false; Write-FcStart $true
$x = @('Config      : aucune, valeurs par défaut', 'Config      : présente mais non lue, valeurs par défaut', 'Config      : chargée depuis GreaseweazleGUI.json') -join '|'
if ((@($script:Log) -join '|') -cne $x) { $e += "« $(@($script:Log) -join '|') »" }
$script:Lang = 'en'; $en = @((T $qx.Replace('« GreaseweazleGUI.json »', '« {0} »')), (T "Studio n'enregistre rien tant qu'elle n'a pas pu être gardée sous le nom « {0} » : si ce nom est déjà pris, déplacez ce qui le porte."), (T $um.Replace('« GreaseweazleGUI.json »', '« {0} »')), (T 'Journal non exporté dans {0} : {1}'), (T 'Config      : présente mais non lue, valeurs par défaut'))
Open-Fc $script:ConfigFile; $script:Log.Clear(); [void](Invoke-Fc { Load-Config }); Close-Fc; [void](Save-Fc); $en += @($script:Log); $script:Lang = 'fr'
if ($en.Count -ne 7) { $e += "anglais : $($en.Count) textes" }; foreach ($t in $en) { if ($t -match 'présente|séance|gardée|enregistre|exporté|réglages') { $e += "anglais : « $t »" } }
Chk 'F3f' ($e.Count -eq 0) "ligne « Config » du demarrage : absente, presente mais non lue, chargee ; textes anglais ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"

'--- F4 : exports du journal'
$e = @(); Reset-Fc 'f4'; $txtLog = New-Object System.Windows.Forms.TextBox; $txtLog.Text = 'ligne du journal'; $lvAl = New-Object System.Windows.Forms.ListView; $script:LogKept = $null; $script:LogCut = $null; $script:WrResult = $null
$px = Join-Path $script:FcDir 'gw-log-essai.txt'
$script:Log.Clear(); $r = Invoke-Fc { Export-WrReport $px }
if ($r.Log -cne $px -or $script:Log.Count -ne 1 -or $script:Log[0] -cne "Rapport : journal enregistré dans $px (aucun tableau de pistes pour cette écriture)." -or -not (Get-FcText $px).Contains('ligne du journal')) { $e += "rapport ecrit : « $(@($script:Log) -join '|') »" }
foreach ($c in 'lecture seule', 'tenu ouvert', 'dossier absent') {
    $p = $px; if ($c -ceq 'dossier absent') { $p = Join-Path (Join-Path $script:FcDir 'absent') 'gw-log-essai.txt' } elseif ($c -ceq 'lecture seule') { [System.IO.File]::SetAttributes($px, 'ReadOnly') } else { Open-Fc $px }
    $script:Log.Clear(); $r = Invoke-Fc { Export-WrReport $p }; $w = @($script:Log)
    $d = New-Object PSObject -Property @{ FileName = $p }; $d | Add-Member ScriptMethod ShowDialog { 'OK' }; $script:Log.Clear(); $er = ''; try { [void](Invoke-Fc { Invoke-FcExportBtn $d }) } catch { $er = 'erreur levee' }
    $b = @($script:Log); if ($c -ceq 'lecture seule') { [System.IO.File]::SetAttributes($px, 'Normal') } else { Close-Fc }
    if ($r.Log -cne '' -or $w.Count -ne 1 -or $w[0] -cnotlike 'Rapport : enregistrement impossible : *') { $e += "rapport, $c : « $($w -join '|') »" }
    if ($er -or $b.Count -ne 1 -or $b[0] -cnotlike "Journal non exporté dans $p : *") { $e += "bouton, $c : $er « $($b -join '|') »" }
}
$script:Log.Clear(); $d = New-Object PSObject -Property @{ FileName = $px }; $d | Add-Member ScriptMethod ShowDialog { 'OK' }; $txtLog.Text = 'autre texte'; [void](Invoke-Fc { Invoke-FcExportBtn $d }); if ($script:Log.Count -or -not (Get-FcText $px).Contains('autre texte')) { $e += 'bouton, export reussi' }
Chk 'F4' ($e.Count -eq 0) "rapport et bouton « Exporter » : fichier en lecture seule, tenu ouvert, dossier absent : echec dit, aucune reussite annoncee ; reussite dite apres l ecriture ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"

'--- F5 : « Oublier… » et copie de secours illisible'
$no9 = "La copie de secours des tables par motif n'a pas pu être écrite (voir le journal) : rien n'est oublié."
$e = @(); $bothS = 'A>0|long=2026-12-21 18:00:00 A>0|std=2026-12-20 18:00:00'
foreach ($c in 'tronquee', 'vide') {
    Reset-Fc 'f5'; Set-SkBoth; [void](Save-Fc); $t = $(if ($c -ceq 'vide') { '' } else { '{ "tables": { tronque' }); [System.IO.File]::WriteAllText($script:Resc, $t, $utf8); Clear-Sk; $script:CfgHold = $null; [void](Invoke-Fc { Load-Config }); $why = [string]$script:PatternRescue.Why
    $script:Go = $true; $n = Invoke-Fc { Invoke-PatternForget 'A' '0' }; $q = $null; try { $q = Get-SkCopy 'A>0|std' } catch { $q = $null }
    if (-not $why -or $n -ne 2 -or (Get-SkStore) -or -not $q -or -not [string]$q.forgotten -or [string]$q.table.at -cne '2026-12-20 18:00:00' -or (Get-FcText ($script:Resc + '.illisible')) -cne $t) { $e += "$c : $n oubliee(s), gardee $([bool]$q)" }
    $n = Invoke-Fc { Resume-PatternRescue 'A' '0' -Forgotten }; if ($n -ne 2 -or (Get-SkStore) -cne $bothS) { $e += "$c : « Reprendre… » $n" }
}
Reset-Fc 'f5b'; Set-SkBoth; Set-DriveCurve '1>0' 'std_h0' (New-SkCurve 'std' 0 $XD); $script:PatternTables['1>0|std'] = New-SkTable 'std' '2026-12-19 18:00:00'; [void](Save-Fc); $script:PatternTables.Remove('1>0|std'); [void](Save-Fc); $t0 = Get-FcText $script:Resc; Clear-Sk; $script:CfgHold = $null
Open-Fc $script:Resc; [void](Invoke-Fc { Load-Config }); $script:Go = $true; $script:MsgText = @(); $n = Invoke-Fc { Invoke-PatternForget 'A' '0' }; $st = Get-SkStore; Close-Fc
if ($n -ne 0 -or $st -cne $bothS -or ($script:MsgText -join '|') -cne $no9 -or (Get-LogN '*oubliée*') -or (Get-FcText $script:Resc) -cne $t0) { $e += "tenue ouverte : $n, « $st », « $($script:MsgText -join '|') »" }
$n = Invoke-Fc { Invoke-PatternForget 'A' '0' }; if ($n -ne 2 -or -not (Get-SkCopy '1>0|std') -or -not [string](Get-SkCopy 'A>0|std').forgotten -or [string](Get-SkCopy '1>0|std').forgotten) { $e += "de nouveau lisible : $n, table de l autre couple perdue ou marquee" }
Chk 'F5' ($e.Count -eq 0) "copie tronquee ou vide : mise de cote, table gardee et marquee, « Reprendre… » la rend ; tenue ouverte : refus, rien n est oublie, fichier intact ; de nouveau lisible : l autre couple garde sa table ; ecarts : $(if ($e.Count) { $e -join ' ; ' } else { 'aucun' })"
} finally { Close-Fc }

"=== bilan logic-fichiers-configuration : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
