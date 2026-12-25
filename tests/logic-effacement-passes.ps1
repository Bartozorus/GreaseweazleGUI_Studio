param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc1 (lot 1) : effacement haute frequence en N passes avant l ecriture de l image en ecriture « Soignee » (lente).
# Reglage eraseHfreqPasses (040, defaut 8, de 1 a 16, page « Parametres ») ; Get-WriteErasePasses (150) ; file de
# Start-ImageWrite (140) ; ligne « passe k sur N » (Invoke-WriteQueueNext, 160) ; segment de « Ce qui va se passer »
# (Get-WritePlan, 145) ; duree de l ecriture soignee (Get-WrModeMinutes) et texte de l etape (Get-WrEraseRunText, 147).
#  E1  N = 1 : file de commandes et journal identiques a ceux de la 12.14 (meme sortie que le reglage absent d une 12.14 :
#      les empreintes de d8d80d6 sont celles de logic-ecriture-plan, qui force 1) ; ici : N = 1 donne la file et le journal
#      d une seule passe, et N = 8 les memes commandes, le bloc d effacement repete.
#  E2  N = 8, ecriture lente : 8 blocs d effacement identiques octet pour octet au bloc de N = 1, puis les memes ecritures ;
#      journal : la ligne de l effacement dit « en 8 passes », le reste inchange ; vidage de la file par la vraie
#      Invoke-WriteQueueNext : 8 lignes « passe k sur 8 », dans l ordre, chacune juste avant la premiere commande de sa
#      passe ; trois commandes par passe (bloc synthetique) : une ligne par passe, pas par commande ; texte de l etape.
#  E3r 12.15 rc3 : restauration lente sur une autre disquette : une seule passe, quel que soit le reglage (la rc2 suivait le
#      reglage) ; sur l original : une.
#  E3  inchanges avec le reglage a 8 : ecriture rapide, restauration (sur l original, et rapide), ecriture lente sans
#      effacement et haute densite (pre-effacement) : file et journal ceux de N = 1, aucune passe comptee.
#  E4  configuration : cle absente, 0, 17, 40, 2,6, « abc », booleen, tableau, -3 ; export puis relecture.
#  E5  arret entre deux passes : apres la passe 3, file et chaine videes comme le font « Arreter » et la fin de gw en
#      echec (instructions reelles de 540 et 600, arbre syntaxique) : aucune passe 4 ni ecriture lancee ; ecriture
#      suivante : passes recomptees depuis 1.
#  E6  echec d une passe : les deux branches d echec du minuteur (code non nul, « Command Failed » avec le code 0) vident
#      la file et la chaine comme pour l effacement de la 12.14 (aucun code neuf) ; rejoue : aucune commande ne suit.
#  E7  durees : Get-WrModeMinutes reelle (soignee 8 passes - 1 passe = 7 effacements, rapide inchangee) ; barre :
#      Get-WriteProgUnits compte les 8 effacements de la file.
#  E8  ligne « Ce qui va se passer » : « effacement haute frequence des pistes, 8 passes » en ecriture lente, texte de la
#      12.14 en rapide, avec N = 1 et en restauration ; francais et anglais.
#  S   perimetre (arbre syntaxique) : seules Start-ImageWrite, Get-WritePlan et Get-WrModeMinutes lisent le nombre de passes ;
#      les autres effacements (mesure sur l image, calibrations, reecritures, outil « Effacer ») ne le lisent pas.
#  S2  12.15 rc2 (D8-13) : reecritures du controle (pistes faibles et zones, Invoke-WriteCheckAnalysis, 170) : la vraie
#      boucle (arbre syntaxique) met en file RewriteErasePasses effacements identiques avant chaque reecriture : 1 (valeur
#      de 040, comme en rc1), 3, constante absente (1) ; sans effacement (haute densite) : reecritures seules ; journal :
#      un effacement par groupe de pistes, quel que soit le nombre.
#  12.15 rc3 (etape 12g) : a partir de 8 passes (PlainEraseMinPasses, 040), les E(N/2) premieres sont des effacements simples
#  (gw erase sans --hfreq), les suivantes haute frequence (Get-ErasePassSplit et ConvertTo-PlainEraseCmds, 150) ; E2, E2b, E5
#  et E8 : attendus de N = 8 changes a dessein.
#  R1  partage pour N de 1 a 16 ; constante absente : aucune passe simple.
#  R2  file de N = 1, 2, 7 (haute frequence seulement, journal d avant), 8, 9, 15, 16 : ordre, derniere passe haute frequence,
#      memes pistes et memes options de lecteur (port, --fake-index, hswap, une tete, trois commandes par passe).
#  R3  journal de N = 7, 8, 9, 16, lignes « passe k sur N » comprises, en francais et en anglais.
#  R4  vraie Read-GwOutput pendant une passe simple puis une passe haute frequence : memes lignes de gw, EraseLog, arret
#      (vraie Get-WriteStopEraseText), « Command Failed », puis pistes ecrites.
#  R5  ecriture rapide, restauration (autre disquette, original) et haute densite avec N = 16 : aucun effacement simple ;
#      commandes de New-HfreqEraseCmds inchangees ; aucun autre effacement n appelle les deux fonctions nouvelles.
#      Les reecritures du controle n en font que par l effacement renforce (reglage hardErase : logic-effacement-renforce).
#  R6  textes de la page « Parametres » et de l infobulle : seuil dit = constante, essai sur une disquette et un couple.
#  I   textes : entrees anglaises ; D CHANGELOG (section 12.15, essai materiel mince, reglable), tests\README.
# Fonctions et instructions reelles extraites par l arbre syntaxique (comme logic-ecriture-plan), chargees par dot-source ;
# controles WinForms reels jamais affiches ; images factices sous le dossier de travail. Aucun gw, aucune fenetre, aucune
# compilation. Non couvert : le minuteur et le bouton « Arreter » executes en entier (leurs instructions de vidage sont
# lues dans l arbre syntaxique, puis rejouees), la duree reelle d une passe sur le materiel, l effet sur le jitter relu.
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-Ast([string]$file) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $file : $(@($er)[0].Message)" }
    return $a
}
function Get-List($a, [int]$max = 6) {
    $x = @($a); if ($x.Count -eq 0) { return 'aucun' }
    $t = (@($x | Select-Object -First $max) -join ' | '); if ($x.Count -gt $max) { $t += " | ... ($($x.Count))" }
    return $t
}
function Get-EpMod([string]$px) {
    $f = @(Get-ChildItem -LiteralPath (Join-Path $Wt 'src\modules') -Filter "$px-*.ps1" -File)
    if ($f.Count -ne 1) { throw "module $px introuvable" }
    return $f[0].FullName
}
$utf8b = New-Object System.Text.UTF8Encoding($true)
$tAsgA = [System.Management.Automation.Language.AssignmentStatementAst]
$tFnA = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmdA = [System.Management.Automation.Language.CommandAst]
$tVarA = [System.Management.Automation.Language.VariableExpressionAst]
function Write-EpGen([string]$path, $parts) { [System.IO.File]::WriteAllText($path, ((@($parts) -join "`r`n`r`n") + "`r`n"), $utf8b) }
$mods = Join-Path $Wt 'src\modules'
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'

# =====================================================================================================================
'--- S : perimetre (arbre syntaxique des modules)'
$fnAst = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File)) {
    foreach ($d in (Get-Ast $f.FullName).FindAll({ param($x) $x -is $tFnA }, $false)) { $fnAst[$d.Name] = $d }
}
function Get-EpCallers([string]$cmd) {
    return ,@(@($fnAst.Keys | Where-Object { @($fnAst[$_].Body.FindAll({ param($x) $x -is $tCmdA -and [string]$x.GetCommandName() -ceq $cmd }, $true)).Count -gt 0 }) | Sort-Object)
}
function Get-EpVarReaders([string]$name) {
    return ,@(@($fnAst.Keys | Where-Object { @($fnAst[$_].Body.FindAll({ param($x) $x -is $tVarA -and [string]$x.VariablePath.UserPath -ceq "script:$name" }, $true)).Count -gt 0 }) | Sort-Object)
}
$cPass = Get-EpCallers 'Get-WriteErasePasses'
$rPass = Get-EpVarReaders 'ErasePass'
# Autres effacements : fonctions qui construisent une commande gw erase (New-HfreqEraseCmds, ou --hfreq ecrit en clair) :
# mesure sur l image, calibrations, reecritures du controle, outil « Effacer »
$cHf = Get-EpCallers 'New-HfreqEraseCmds'
$cErase = @(@($cHf) + @($fnAst.Keys | Where-Object { ([string]$fnAst[$_].Body.Extent.Text).Contains("'--hfreq'") }) | Where-Object { $_ -cne 'Start-ImageWrite' -and $_ -cne 'New-HfreqEraseCmds' } | Sort-Object -Unique)
$sOther = @($cErase | Where-Object { $cPass -contains $_ -or $rPass -contains $_ })
$siw = [string]$fnAst['Start-ImageWrite'].Extent.Text
$s1 = [ordered]@{
    'appelants de Get-WriteErasePasses' = (($cPass -join ',') -ceq 'Get-WritePlan,Get-WrModeMinutes,Set-WritePreset,Start-ImageWrite')   # 12.15 rc2 (D8-i) : Set-WritePreset (ligne de resume)
    'lecteurs de ErasePass' = (($rPass -join ',') -ceq 'Get-WriteStopEraseText,Invoke-WriteQueueNext,Start-ImageWrite,Test-WriteErased,Update-WrSteps')   # 12.15 rc2 (D8-c) : Get-WriteStopEraseText ; rc4 (etape 12p) : Test-WriteErased
    'autres effacements sans passes' = ($cErase.Count -ge 3 -and $sOther.Count -eq 0)
    'jamais --revs dans un effacement' = (-not $siw.Contains('--revs') -and -not ([string]$fnAst['New-HfreqEraseCmds'].Extent.Text).Contains('--revs'))
    'une seule mise en file par passe' = ($siw.Contains('for ($p = $nPlain + 1; $p -le $np; $p++) { foreach ($ec in $eraseCmds) { $script:WriteQueue.Enqueue([string[]]$ec) } }') -and $siw.Contains('for ($p = 1; $p -le $nPlain; $p++) { foreach ($ec in $plainCmds) { $script:WriteQueue.Enqueue([string[]]$ec) } }'))
    'appelants du partage' = (((Get-EpCallers 'Get-ErasePassSplit') -join ',') -ceq 'Get-HardErasePlan,Get-WritePlan,Set-WritePreset,Start-ImageWrite')
    'effacement simple : ecriture de l image, reecritures renforcees' = (((Get-EpCallers 'ConvertTo-PlainEraseCmds') -join ',') -ceq 'Invoke-WriteCheckAnalysis,Start-ImageWrite')   # 12.15 rc3 : effacement renforce (logic-effacement-renforce)
}
Chk 'S1' (@($s1.Keys | Where-Object { -not $s1[$_] }).Count -eq 0) "Get-WriteErasePasses lue par $($cPass -join ', ') ; ErasePass lue par $($rPass -join ', ') ; autres constructeurs d effacement ($($cErase -join ', ')) sans passes ; jamais --revs ; ecarts : $(Get-List @($s1.Keys | Where-Object { -not $s1[$_] }))"
# S2 (12.15 rc2, D8-13) : boucle des reecritures de Invoke-WriteCheckAnalysis (170), extraite telle quelle et rejouee
$tFeA = [System.Management.Automation.Language.ForEachStatementAst]
$rwLoop = @($fnAst['Invoke-WriteCheckAnalysis'].Body.FindAll({ param($x) $x -is $tFeA -and [string]$x.Variable.VariablePath.UserPath -ceq 'wt' -and [string]$x.Condition.Extent.Text -ceq '$wts' }, $true))
$rwConst = @((Get-Ast (Get-EpMod '040')).EndBlock.Statements | Where-Object { $_ -is $tAsgA -and [string]$_.Extent.Text -ceq '$script:RewriteErasePasses = 1' }).Count
$gRw = Join-Path $here 'gen-ep-reecriture.ps1'
if ($rwLoop.Count -eq 1) { Write-EpGen $gRw @("function Invoke-EpRewrite(`$wts, `$hf, `$eda, `$rep) {`r`n    `$ers = @()`r`n    $($rwLoop[0].Extent.Text)`r`n    return ,@(`$ers)`r`n}"); . $gRw }
function Get-EpRw([bool]$hf, $passes) {
    $script:RewriteErasePasses = $passes
    $rp = @{ Pending = New-Object 'System.Collections.Generic.Queue[string[]]'; Image = 'disque.adf'; WriteImage = $null }
    $wl = @(@{ Ts = 'c=0-9:h=0'; Cmd = @('write', '--drive=A') }, @{ Ts = 'c=30:h=1'; Cmd = @('write', '--drive=A') })
    $er = Invoke-EpRewrite $wl $hf @('--drive=A') $rp
    return @{ Q = @($rp.Pending.ToArray() | ForEach-Object { @($_) -join ' ' }); Ers = @($er).Count }
}
$s2 = [ordered]@{}
if ($rwLoop.Count -eq 1) {
    $e1 = 'erase --drive=A --hfreq --tracks=c=0-9:h=0'; $w1 = 'write --drive=A --tracks=c=0-9:h=0 "disque.adf"'
    $e2 = 'erase --drive=A --hfreq --tracks=c=30:h=1'; $w2 = 'write --drive=A --tracks=c=30:h=1 "disque.adf"'
    $r1 = Get-EpRw $true 1; $r3 = Get-EpRw $true 3; $rN = Get-EpRw $true $null; $rH = Get-EpRw $false 3
    Remove-Variable -Name RewriteErasePasses -Scope Script -ErrorAction SilentlyContinue
    $s2['constante de 040 a 1'] = ($rwConst -eq 1)
    $s2['1 : un effacement par reecriture (rc1)'] = (($r1.Q -join "`n") -ceq (@($e1, $w1, $e2, $w2) -join "`n") -and $r1.Ers -eq 2)
    $s2['3 : trois effacements identiques'] = (($r3.Q -join "`n") -ceq (@($e1, $e1, $e1, $w1, $e2, $e2, $e2, $w2) -join "`n") -and $r3.Ers -eq 2)
    $s2['constante absente : 1'] = (($rN.Q -join "`n") -ceq ($r1.Q -join "`n") -and $rN.Ers -eq 2)
    $s2['sans effacement : reecritures seules'] = (($rH.Q -join "`n") -ceq (@($w1, $w2) -join "`n") -and $rH.Ers -eq 0)
} else { $s2['boucle trouvee une fois'] = $false }
Chk 'S2' (@($s2.Keys | Where-Object { -not $s2[$_] }).Count -eq 0) "reecritures du controle (Invoke-WriteCheckAnalysis) : RewriteErasePasses de 040 $(if ($rwConst -eq 1) { '= 1' } else { 'absente ou autre' }) ; file a 3 : $(if ($r3) { $r3.Q.Count } else { '-' }) commandes ; ecarts : $(Get-List @($s2.Keys | Where-Object { -not $s2[$_] }))"

# =====================================================================================================================
# Construction de l onglet (comme logic-ecriture-plan) : fonctions de tous les modules fn, etat, instructions de 500, 510,
# 520, 540 et partie Ecriture de Set-Defaults
$epCtl = @('txtWFile', 'btnWFile', 'cmbWFmt', 'chkWPreErase', 'chkWSlow', 'chkWPostCheck', 'chkWUnattended', 'chkWLevel', 'cmbWLevelMode', 'cmbWTarget', 'cmbWCalMode', 'btnWCalib', 'btnWCross', 'btnWCurve', 'btnWrite',
           'chkWEraseEmpty', 'chkWNoVerify', 'numWRetries', 'numWRepair', 'cmbWProfile', 'chkWPrecomp', 'txtWPrecomp', 'txtWPrecomp1', 'txtWTracks', 'cmbWDensel', 'txtWFakeIdx', 'chkWReverse', 'txtWDiskdefs', 'btnWDiskdefs',
           'chkWHard', 'chkWTG43', 'chkWWarm', 'chkWCalWarm', 'numWWarmMin', 'btnWCalReset', 'btnWCalBack')
$fns = New-Object System.Collections.Generic.List[string]
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-4]\d\d-fn-' } | Sort-Object Name)) {
    foreach ($fd in (Get-Ast $f.FullName).FindAll({ param($x) $x -is $tFnA }, $false)) { $fns.Add($fd.Extent.Text) }
}
$gFn = Join-Path $here 'gen-ep-fonctions.ps1'; Write-EpGen $gFn $fns
$st = New-Object System.Collections.Generic.List[string]
foreach ($px in @('000', '020', '040', '550', '560', '565', '570', '580', '590')) {
    foreach ($s in (Get-Ast (Get-EpMod $px)).EndBlock.Statements) {
        $t = $s.Extent.Text
        if ($t -match 'Add-Type|EnableVisualStyles') { continue }
        if ($px -eq '020' -and -not ($s -is $tAsgA -and $t.StartsWith('$script:') -and -not $t.StartsWith('$script:AppDir'))) { continue }
        $st.Add($t)
    }
}
$gState = Join-Path $here 'gen-ep-etat.ps1'; Write-EpGen $gState $st
$gU500 = Join-Path $here 'gen-ep-500.ps1'
Write-EpGen $gU500 @((Get-Ast (Get-EpMod '500')).EndBlock.Statements | Where-Object { $_.Extent.Text -notmatch 'Add-Type' } | ForEach-Object { $_.Extent.Text })
$ban = @(); $on = $false
foreach ($s in (Get-Ast (Get-EpMod '510')).EndBlock.Statements) {
    $t = $s.Extent.Text
    if ($t.StartsWith('$pnlTop = ')) { $on = $true }
    if ($on) { $ban += $t }
    if ($t.StartsWith('$script:DriveBanner = ')) { $on = $false }
}
$gU510 = Join-Path $here 'gen-ep-510.ps1'; Write-EpGen $gU510 $ban
$gU520 = Join-Path $here 'gen-ep-520.ps1'; Write-EpGen $gU520 @((Get-Ast (Get-EpMod '520')).EndBlock.Statements | ForEach-Object { $_.Extent.Text })
$gU540 = Join-Path $here 'gen-ep-540.ps1'
Write-EpGen $gU540 @((Get-Ast (Get-EpMod '540')).EndBlock.Statements | Where-Object { $_.Extent.Text -match '^(Set-Btn\s+|Set-Cue\s+|\$tip\.SetToolTip\()\$(\w+)\b' -and $epCtl -contains $Matches[2] } | ForEach-Object { $_.Extent.Text })
$sd = @((Get-Ast (Get-EpMod '120')).FindAll({ param($x) $x -is $tFnA -and $x.Name -eq 'Set-Defaults' }, $false))
$ds = @($sd[0].Body.EndBlock.Statements | Where-Object { $_.Extent.Text -match '\$(txtW|cmbW|chkW|numW|lblW)' -or $_.Extent.Text -match '^(Reset-Settings|Update-SlowUi|Update-TargetDriveUi)$' } | ForEach-Object { $_.Extent.Text })
$gDef = Join-Path $here 'gen-ep-defauts.ps1'
Write-EpGen $gDef @("function Invoke-EpDefaults {`r`n" + ($ds -join "`r`n") + "`r`n}")

# --- Images factices
$epImg = Join-Path $here 'img'
if (-not (Test-Path -LiteralPath $epImg)) { [void](New-Item -ItemType Directory -Path $epImg -Force) }
function New-EpFile([string]$name, [byte[]]$bytes) { $p = Join-Path $epImg $name; [System.IO.File]::WriteAllBytes($p, $bytes); return $p }
$imAdf = New-EpFile 'jeu.adf' (New-Object byte[] 901120)
$imHd = New-EpFile 'hd.adf' (New-Object byte[] 1802240)
function Get-EpNorm([string]$x) { return $x.Replace($epImg, '<img>') }

# --- Courbes factices du lecteur A (motif, communes et par tete)
function New-EpCurve([string]$drive, [int]$n = 80, [string]$date = '01/11/2026 10:00') {
    $v = [int[]]@(for ($c = 0; $c -lt $n; $c++) { 120 + [int][math]::Floor($c / 2) })
    $cy = [int[]]@(for ($c = 0; $c -lt $n; $c += 4) { $c })
    return @{ Values = $v; Cyls = $cy; Kinds = [string[]]@($cy | ForEach-Object { 'interp' }); Res = [double[]]@($cy | ForEach-Object { 0.5 }); Ys = [double[]]@($cy | ForEach-Object { [double]$v[$_] })
              Sig = [double[]]@($cy | ForEach-Object { 1.0 }); Breaks = @(); Date = $date; Test = 'fine'; Drive = $drive; Method = 'motif'; Bits = 101344; Slope = -1.0; Converged = $true; MaxNs = 400
              Spec = "0=120:$($n - 1)=$($v[$n - 1])"; Calc = '12.10' }
}

# --- Bouchons : gw, fenetres, journal, prechauffage, controle, mesures ; commandes dans EpTrace, journal dans EpLog
$script:EpTrace = New-Object System.Collections.Generic.List[string]
$script:EpLog = New-Object System.Collections.Generic.List[string]
function Set-EpStubs {
    function script:Start-Gw([string[]]$gwArgs, [switch]$Soft) { [void]$script:EpTrace.Add('gw ' + ($gwArgs -join ' ')) }
    function script:Invoke-NextChainStep { [void]$script:EpTrace.Add('etapes ' + $script:Chain.Count) }
    function script:Start-WriteWarmup([string]$tspec, [bool]$noWarm) { [void]$script:EpTrace.Add("prechauffage ; etapes $($script:Chain.Count)") }
    function script:New-WriteCheck([string[]]$base, [string]$image, [string]$userTSpec, [int]$max, [string[]]$readOpts, $headPrecomp, [string]$eraseMode = '') {
        [void]$script:EpTrace.Add("controle effacement $eraseMode"); $script:Rep = @{}
    }
    function script:Start-LevelCalib($lr, [switch]$NoConfirm, [switch]$NoFallback, $Geom = $null) { [void]$script:EpTrace.Add('calibration rapide') }
    function script:Start-DiskMeasure($lr, $brand) { [void]$script:EpTrace.Add('mesure complete') }
    function script:Start-ContentMeasure($chk) { [void]$script:EpTrace.Add('mesure sur l image') }
    function script:Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') { [void]$script:EpTrace.Add("message $title"); [void]$script:EpLog.Add($text); if ($buttons -eq 'YesNo') { return 'No' }; return 'OK' }
    function script:Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null) { [void]$script:EpTrace.Add("confirmation $Title"); return $true }
    function script:Show-Tab($t) { }
    function script:Append-Log($t) { [void]$script:EpLog.Add([string]$t) }
    function script:Update-PrecompForImage($p) { [void]$script:EpTrace.Add('profil recalcule') }
    function script:Update-DriveChoice { }
    function script:Update-CurveButton($p) { }
    function script:Update-RsDrive { }
    function script:Update-RsRules { }
    function script:Update-RsFmtFound { }
    function script:Update-RsCalib { }
    function script:Update-CmpFmtFound { }
    function script:Reset-LibDat { }
    function script:Save-Config { return $true }
    function script:Set-QualityStale($w) { }
    function script:Render-Banner { }
    function script:Start-ContentRef($r) { }
    function script:Stop-WriteCheck([switch]$GwError) { }
}
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel; $status = New-Object System.Windows.Forms.StatusStrip
$script:AppDir = $here
. $gState
. $gFn
Set-EpStubs
$script:UiReady = $false; $script:ScpStatsOk = $true
. $gU500
. $gU510
. $gU520
. $gU540
. $gDef
$tabW.Font = $form.Font
Fit-ControlText $tabW
Set-WriteTabLayout
Invoke-EpDefaults
$script:UiReady = $true

function Reset-EpState([int]$passes) {
    $script:Restore = $null; $script:GwProc = $null; $script:Cal = $null; $script:AfterCalib = ''; $script:LevelPostForce = $false; $script:WriteFactorNext = $null
    $script:ScpStatsOk = $true; $script:ScpWeakCache = $null; $script:OpOverride = $null
    $script:DriveReg = [ordered]@{}; $script:TargetDrives = @{}; $script:DriveCurves = @{}; $script:LevelShifts = @{}
    $cmbDrive.SelectedItem = 'A'
    Invoke-EpDefaults
    Set-Setting 'eraseHfreqPasses' $passes
    $script:DriveCurves['A|std'] = New-EpCurve 'A'
    foreach ($h in 0, 1) { $script:DriveCurves["A|std_h$h"] = New-EpCurve 'A' 80 '01/11/2026 11:00' }
    Sync-PrecompCurves
}
function Set-EpScenario([string]$id) {
    # Reglages de l onglet de chaque cas (aucun bloc de code tenu dans une variable)
    $txtWFile.Text = $imAdf; $cmbWFmt.SelectedItem = 'amiga.amigados'
    switch ($id) {
        'lente'          { $chkWSlow.Checked = $true }
        'lente-h1'       { $chkWSlow.Checked = $true; $txtWTracks.Text = 'h=1' }
        'lente-c'        { $chkWSlow.Checked = $true; $txtWTracks.Text = 'c=0-39' }
        'lente-sans'     { $chkWSlow.Checked = $true; $chkWPreErase.Checked = $false }
        'lente-hd'       { $chkWSlow.Checked = $true; $txtWFile.Text = $imHd; $cmbWFmt.SelectedItem = 'amiga.amigados_hd' }
        'lente-controle' { $chkWSlow.Checked = $true; $chkWPostCheck.Checked = $false }
        'rapide'         { }
        'rapide-c'       { $txtWTracks.Text = 'c=0-39' }
        'restau-orig'    { $chkWSlow.Checked = $true; $script:Restore = @{ OnOriginal = $true; Saved = $null } }
        'restau-autre'   { $chkWSlow.Checked = $true; $script:Restore = @{ OnOriginal = $false; Saved = $null } }
        'restau-rapide'  { $script:Restore = @{ OnOriginal = $false; Saved = $null } }
    }
}
function Invoke-EpWrite([string]$id, [int]$passes) {
    # Un cas : etat remis, reglage du nombre de passes, reglages de l onglet, puis la vraie Start-ImageWrite. Rend la file
    # (avant tout lancement), la chaine, l ecriture rapide, le journal, les traces et ErasePass
    Reset-EpState $passes
    Set-EpScenario $id
    $script:EpTrace.Clear(); $script:EpLog.Clear()
    $script:WriteQueue.Clear(); $script:Chain.Clear(); $script:WriteArgs = $null; $script:Rep = $null; $script:ErasePass = 'reste'
    $err = ''
    try { Start-ImageWrite } catch { $err = $_.Exception.Message }
    $q = @($script:WriteQueue.ToArray() | ForEach-Object { Get-EpNorm (@($_) -join ' ') })
    return @{ Q = $q; Chain = $script:Chain.Count; Fast = $(if ($script:WriteArgs) { Get-EpNorm (@($script:WriteArgs) -join ' ') } else { '' }); Log = @($script:EpLog | ForEach-Object { Get-EpNorm $_ })
              Trace = @($script:EpTrace | ForEach-Object { Get-EpNorm $_ }); EP = $script:ErasePass; Err = $err }
}
function Test-EpSame($a, $b) { return ((@($a) -join "`n") -ceq (@($b) -join "`n")) }
$lineOne = (T "Effacement haute fréquence avant l'écriture (disquette double densité, lecteur {0}) : pistes {1}, puis écriture sans pré-effacement.")
$lineN = (T "Effacement haute fréquence avant l'écriture (disquette double densité, lecteur {0}) : pistes {1}, en {2} passes, puis écriture sans pré-effacement.")

# =====================================================================================================================
'--- E1, E2 : ecriture lente, une passe et huit passes'
$e2 = @()
$e1 = @()
# Premiere ecriture du test : les champs --precomp de l onglet y passent de leurs valeurs par defaut a celles des courbes
# factices (etat du banc, gardé d un cas a l autre) ; ecriture d amorce, non comparee
$null = Invoke-EpWrite 'lente' 1
foreach ($id in @('lente', 'lente-h1', 'lente-c', 'lente-controle')) {
    $r1 = Invoke-EpWrite $id 1
    $r8 = Invoke-EpWrite $id 8
    if ($r1.Err -or $r8.Err) { $e2 += "$id : erreur $($r1.Err)$($r8.Err)"; continue }
    $er1 = @($r1.Q | Where-Object { $_.StartsWith('erase ') }); $wr1 = @($r1.Q | Where-Object { -not $_.StartsWith('erase ') })
    $nE = $er1.Count
    # E1 : N = 1, effacement en tete de file, une seule fois, ligne de la 12.14, aucune passe comptee
    if ($nE -lt 1 -or -not (Test-EpSame @($r1.Q | Select-Object -First $nE) $er1)) { $e1 += "$id : effacement de N = 1" }
    if ($null -ne $r1.EP) { $e1 += "$id : ErasePass pose avec N = 1" }
    $l1 = @($r1.Log | Where-Object { $_.StartsWith(($lineOne -split '\{0\}')[0]) })
    if ($l1.Count -ne 1 -or $l1[0].Contains(' passes')) { $e1 += "$id : ligne de journal de N = 1" }
    # E2 : N = 8 : 4 blocs du bloc de N = 1 sans --hfreq, 4 blocs identiques a lui, puis les memes ecritures
    $erP = @($er1 | ForEach-Object { $_.Replace(' --hfreq', '') })
    $exp = @(for ($p = 1; $p -le 4; $p++) { $erP }) + @(for ($p = 1; $p -le 4; $p++) { $er1 }) + $wr1
    if (-not (Test-EpSame $r8.Q $exp)) { $e2 += "$id : file ($($r8.Q.Count) commandes, $($exp.Count) attendues)" }
    if ($r8.Chain -ne $r1.Chain + 7 * $nE) { $e2 += "$id : chaine $($r8.Chain) au lieu de $($r1.Chain + 7 * $nE)" }
    if (-not $r8.EP -or [int]$r8.EP.N -ne 8 -or [int]$r8.EP.Per -ne $nE -or [int]$r8.EP.Done -ne 0 -or [int]$r8.EP.Plain -ne 4) { $e2 += "$id : ErasePass" }
    $exL = @($r1.Log | ForEach-Object { if ($_ -ceq $l1[0]) { ($_ -replace ', puis écriture sans pré-effacement\.$', ', en 8 passes, 4 en effacement simple puis 4 en effacement haute fréquence, puis écriture sans pré-effacement.') -replace '^Effacement haute fréquence avant', 'Effacement avant' } else { $_ } })
    if (-not (Test-EpSame $r8.Log $exL)) { $e2 += "$id : journal ($(Get-List @(Compare-Object $r8.Log $exL | ForEach-Object { $_.InputObject }) 2))" }
    if (-not (Test-EpSame @($r8.Trace | Where-Object { $_ -notlike 'prechauffage*' -and $_ -notlike 'etapes*' }) @($r1.Trace | Where-Object { $_ -notlike 'prechauffage*' -and $_ -notlike 'etapes*' }))) { $e2 += "$id : traces" }
    if (@($r8.Trace | Where-Object { $_ -like 'gw *' }).Count -ne 0) { $e2 += "$id : gw lance par Start-ImageWrite" }
}
Chk 'E1' ($e1.Count -eq 0) "N = 1 (lente, h=1, c=0-39, sans controle) : effacement en tete de file une seule fois, ligne de journal de la 12.14, aucune passe comptee (empreintes de la 12.14 : logic-ecriture-plan P1, P2, reglage a 1) ; ecarts : $(Get-List $e1)"
Chk 'E2' ($e2.Count -eq 0) "N = 8 : 4 blocs d effacement simple (bloc de N = 1 sans --hfreq), 4 blocs identiques a celui de N = 1, puis les memes ecritures ; chaine allongee de 7 blocs ; journal identique sauf la ligne de l effacement ; ecarts : $(Get-List $e2)"

# --- E2b : vidage de la file par la vraie Invoke-WriteQueueNext
function Invoke-EpDrain([int]$max) {
    # Commandes de la file lancees une a une (vraie Invoke-WriteQueueNext, Start-Gw relevee) ; rend la suite des lignes de
    # journal et des commandes, et les textes de l etape d effacement apres chaque lancement
    $out = New-Object System.Collections.Generic.List[string]; $run = New-Object System.Collections.Generic.List[string]
    $script:EpTrace.Clear(); $script:EpLog.Clear()
    $i = 0
    while ($script:WriteQueue.Count -gt 0 -and $i -lt $max) {
        $nl = $script:EpLog.Count; $nt = $script:EpTrace.Count
        Invoke-WriteQueueNext
        for ($j = $nl; $j -lt $script:EpLog.Count; $j++) { $out.Add('log ' + $script:EpLog[$j]) }
        for ($j = $nt; $j -lt $script:EpTrace.Count; $j++) { $out.Add(($script:EpTrace[$j] -split ' ')[1]) }
        $run.Add((Get-WrEraseRunText $script:ErasePass))
        $i++
    }
    return @{ Seq = $out.ToArray(); Run = $run.ToArray() }
}
$b = @()
$r8 = Invoke-EpWrite 'lente' 8
$d8 = Invoke-EpDrain 100
$exp = @(for ($k = 1; $k -le 8; $k++) { "log Effacement $(if ($k -le 4) { 'simple' } else { 'haute fréquence' }) : passe $k sur 8."; 'erase' }) + @('write', 'write')
if (-not (Test-EpSame $d8.Seq $exp)) { $b += "lente : $(Get-List $d8.Seq 4)" }
$expRun = @(for ($k = 1; $k -le 8; $k++) { "Effacement des pistes, passe $k sur 8…" }) + @('Effacement des pistes, passe 8 sur 8…', 'Effacement des pistes, passe 8 sur 8…')
if (-not (Test-EpSame $d8.Run $expRun)) { $b += "texte de l etape : $(Get-List $d8.Run 3)" }
# Trois commandes par passe (tetes differentes selon les cylindres : bloc synthetique de New-HfreqEraseCmds), 4 passes
$script:EpTrace.Clear(); $script:WriteQueue.Clear()
$blk = New-HfreqEraseCmds @('0.0', '0.1', '1.0', '2.1') '' @('--drive=A')
foreach ($p in 1..4) { foreach ($c in $blk) { $script:WriteQueue.Enqueue([string[]]$c) } }
$script:WriteQueue.Enqueue([string[]]@('write', '--drive=A', '--tracks=h=0', 'x.adf'))
$script:ErasePass = @{ N = 4; Per = @($blk).Count; Done = 0 }
$d3 = Invoke-EpDrain 100
$exp3 = @(for ($k = 1; $k -le 4; $k++) { "log Effacement haute fréquence : passe $k sur 4."; 'erase'; 'erase'; 'erase' }) + @('write')
if (@($blk).Count -ne 3) { $b += "bloc synthetique de $(@($blk).Count) commandes" }
if (-not (Test-EpSame $d3.Seq $exp3)) { $b += "trois commandes par passe : $(Get-List $d3.Seq 5)" }
if ($d3.Run[2] -cne 'Effacement des pistes, passe 1 sur 4…' -or $d3.Run[3] -cne 'Effacement des pistes, passe 2 sur 4…') { $b += "texte de l etape, trois commandes : $($d3.Run[2]) / $($d3.Run[3])" }
# Sans ErasePass (N = 1) : aucune ligne de passe, texte de l etape de la 12.14
$r1 = Invoke-EpWrite 'lente' 1
$d1 = Invoke-EpDrain 100
if (@($d1.Seq | Where-Object { $_.StartsWith('log ') }).Count -ne 0 -or @($d1.Run | Where-Object { $_ -cne 'Effacement des pistes…' }).Count -ne 0) { $b += 'N = 1 : ligne de passe ou texte d etape' }
Chk 'E2b' ($b.Count -eq 0) "vraie Invoke-WriteQueueNext : 8 lignes « passe k sur 8 » dans l ordre, chacune juste avant la premiere commande de sa passe, puis les deux ecritures ; trois commandes par passe : une ligne par passe ; texte de l etape « passe k sur N » ; N = 1 : rien de neuf ; ecarts : $(Get-List $b)"

# =====================================================================================================================
'--- E3 : cas inchanges avec le reglage a 8'
$e3 = @()
# 12.15 rc3 : restauration, sur l original ou sur une autre disquette : file et journal du reglage a 1, comme en rc1
foreach ($id in @('rapide', 'rapide-c', 'restau-orig', 'restau-autre', 'restau-rapide', 'lente-sans', 'lente-hd')) {
    $r1 = Invoke-EpWrite $id 1
    $r8 = Invoke-EpWrite $id 8
    if ($r1.Err -or $r8.Err) { $e3 += "$id : erreur $($r1.Err)$($r8.Err)"; continue }
    if (-not (Test-EpSame $r8.Q $r1.Q) -or $r8.Chain -ne $r1.Chain -or $r8.Fast -cne $r1.Fast) { $e3 += "$id : file" }
    if (-not (Test-EpSame $r8.Log $r1.Log)) { $e3 += "$id : journal" }
    if ($null -ne $r8.EP) { $e3 += "$id : passes comptees" }
    $ne = @($r8.Q | Where-Object { $_.StartsWith('erase ') }).Count
    if ($id -like 'rapide*' -and $ne -lt 1) { $e3 += "$id : l ecriture rapide n efface plus" }
    if ($id -like 'lente-*' -and $ne -ne 0) { $e3 += "$id : effacement haute frequence inattendu" }
}
Chk 'E3' ($e3.Count -eq 0) "reglage a 8 : ecriture rapide (une passe, comme avant), restauration (sur l original : tete par tete ; autre disquette, en lente et en rapide), lente sans effacement, haute densite (pre-effacement) : file, chaine et journal ceux du reglage a 1 ; ecarts : $(Get-List $e3)"

# 12.15 rc3 (attendu inverse de celui de la rc2) : restauration lente sur une autre disquette : un seul effacement avec le
# reglage a 8, ligne de journal sans « passes », alors que la meme ecriture lente hors restauration en fait 8
$e3r = @()
$rr1 = Invoke-EpWrite 'restau-autre' 1; $rr8 = Invoke-EpWrite 'restau-autre' 8; $ro8 = Invoke-EpWrite 'restau-orig' 8
$rl8 = Invoke-EpWrite 'lente' 8; $el8 = @($rl8.Q | Where-Object { $_.StartsWith('erase ') })
$er1 = @($rr1.Q | Where-Object { $_.StartsWith('erase ') }); $er8 = @($rr8.Q | Where-Object { $_.StartsWith('erase ') })
if ($rr1.Err -or $rr8.Err -or $ro8.Err) { $e3r += "erreur $($rr1.Err)$($rr8.Err)$($ro8.Err)" }
if ($er1.Count -lt 1 -or $er8.Count -ne $er1.Count -or $el8.Count -ne 8 * $er1.Count) { $e3r += "effacements : $($er1.Count) puis $($er8.Count), hors restauration $($el8.Count)" }
if (-not (Test-EpSame $rr8.Q $rr1.Q)) { $e3r += 'files differentes' }
if ($null -ne $rr8.EP) { $e3r += 'passes comptees' }
$lr1 = @($rr1.Log | Where-Object { $_ -like 'Effacement haute fréquence avant l''écriture*' }); $lr8 = @($rr8.Log | Where-Object { $_ -like 'Effacement haute fréquence avant l''écriture*' })
$lo8 = @($ro8.Log | Where-Object { $_ -like 'Effacement haute fréquence avant l''écriture*' })
if ($lr1.Count -ne 1 -or $lr1[0].Contains(' passes') -or $lr8.Count -ne 1 -or $lr8[0].Contains(' passes') -or $lo8.Count -ne 1 -or $lo8[0].Contains(' passes')) { $e3r += "journal : $(Get-List (@($lr1) + @($lr8) + @($lo8)))" }
Chk 'E3r' ($e3r.Count -eq 0) "restauration lente sur une autre disquette, reglage a 8 : un seul bloc d effacement ($($er8.Count) commande(s), comme avec 1 ; $($el8.Count) hors restauration), memes commandes, ligne de l effacement sans « passes » ; sur l original : une passe ; ecarts : $(Get-List $e3r)"

# =====================================================================================================================
'--- E4 : configuration'
$c4 = [ordered]@{ 'absente' = @($null, 8); '0' = @(0, 1); '1' = @(1, 1); '16' = @(16, 16); '17' = @(17, 16); '40' = @('40', 16); '2,6 (2.6)' = @('2.6', 3); 'abc' = @('abc', 8); 'booleen' = @($true, 8); '-3' = @(-3, 1); 'vide' = @('', 8) }
$e4 = @()
foreach ($k in @($c4.Keys)) { $v = ConvertTo-SettingValue 'eraseHfreqPasses' $c4[$k][0]; if ($v -isnot [int] -or $v -ne $c4[$k][1]) { $e4 += "$k -> $v" } }
$va = ConvertTo-SettingValue 'eraseHfreqPasses' @(3, 4); if ($va -ne 8) { $e4 += "tableau -> $va" }
$d4 = $script:SettingDefs['eraseHfreqPasses']
if (-not $d4 -or $d4.Sec -cne 'write' -or $d4.Key -cne 'eraseHfreqPasses' -or $d4.Type -cne 'int' -or $d4.Def -ne 8 -or $d4.Min -ne 1 -or $d4.Max -ne 16) { $e4 += 'table' }
Set-Setting 'eraseHfreqPasses' 5
# Aller-retour par le JSON, comme Save-Config et Load-Config (objets relus par ConvertFrom-Json)
$cfg = @{}; Export-Settings $cfg
$ex5 = $cfg['write']['eraseHfreqPasses']
Set-Setting 'eraseHfreqPasses' 8
Import-Settings ($cfg | ConvertTo-Json -Depth 6 | ConvertFrom-Json); $im5 = Get-Setting 'eraseHfreqPasses'
Set-Setting 'eraseHfreqPasses' 5
Import-Settings ('{ "write": { "trackLenFix": true } }' | ConvertFrom-Json); $imAbs = Get-Setting 'eraseHfreqPasses'
Import-Settings ('{ "write": { "eraseHfreqPasses": 99 } }' | ConvertFrom-Json); $im99 = Get-Setting 'eraseHfreqPasses'
if ($ex5 -ne 5 -or $im5 -ne 5 -or $imAbs -ne 8 -or $im99 -ne 16) { $e4 += "export $ex5, relecture $im5, cle absente $imAbs, 99 relu $im99" }
# Get-WriteErasePasses : lente -> reglage ; rapide, restauration -> 1
$script:Restore = $null; Set-Setting 'eraseHfreqPasses' 6
$g4 = "$(Get-WriteErasePasses $true)/$(Get-WriteErasePasses $false)"
$script:Restore = @{ OnOriginal = $false }; $g4 += "/$(Get-WriteErasePasses $true)"; $script:Restore = $null
$script:Restore = @{ OnOriginal = $true }; $g4 += "/$(Get-WriteErasePasses $true)"
$script:Restore = @{ OnOriginal = $false }; $g4 += "/$(Get-WriteErasePasses $false)"; $script:Restore = $null
if ($g4 -cne '6/1/1/1/1') { $e4 += "Get-WriteErasePasses lente/rapide/restauration lente/restauration sur l original/restauration rapide : $g4" }
Set-Setting 'eraseHfreqPasses' 8
Chk 'E4' ($e4.Count -eq 0) "valeur bornee de 1 a 16, arrondie, illisible ou absente : 8 ; cle write.eraseHfreqPasses exportee puis relue, cle absente : 8, 99 : 16 ; lente : reglage ; rapide et restauration (autre disquette, original) : 1 ; ecarts : $(Get-List $e4)"

# =====================================================================================================================
'--- E5, E6 : arret et echec entre deux passes'
# Instructions de vidage reelles : bouton « Arreter » (540) et les deux branches d echec de la fin de gw (600)
$a540 = [string](Get-Content -LiteralPath (Get-EpMod '540') -Raw -Encoding UTF8)
$mStop = [regex]::Match($a540, '(?s)\$btnStop\.Add_Click\(\{.*?\$script:Chain\.Clear\(\); \$script:WriteQueue\.Clear\(\)')
$a600 = [string](Get-Content -LiteralPath (Get-EpMod '600') -Raw -Encoding UTF8)
$mInc = [regex]::Match($a600, '(?s)if \(\$eraseFailed\) \{.*?\n\s*\$script:Chain\.Clear\(\); \$script:WriteQueue\.Clear\(\)')
$mCode = [regex]::Match($a600, "(?s)\`$why = \(\(T `"gw a retourné le code \{0\}, voir le journal`"\).*?\`$script:Chain\.Clear\(\); \`$script:WriteQueue\.Clear\(\).*?Séquence interrompue")
$e5 = @()
if (-not $mStop.Success) { $e5 += 'bouton Arreter : vidage introuvable' }
if (-not $mInc.Success) { $e6s = 'echec « Command Failed » : vidage introuvable' } else { $e6s = '' }
# Rejeu : passes 1 a 3 lancees par la vraie chaine (Invoke-WriteQueueNext), puis l arret vide file et chaine
$r8 = Invoke-EpWrite 'lente' 8
$d = Invoke-EpDrain 3
$script:Chain.Clear(); $script:WriteQueue.Clear()          # instructions de vidage lues ci-dessus
$after = Invoke-EpDrain 100
if (@($d.Seq | Where-Object { $_ -ceq 'erase' }).Count -ne 3 -or @($d.Seq | Where-Object { $_.StartsWith('log ') })[-1] -cne 'log Effacement simple : passe 3 sur 8.') { $e5 += "passes 1 a 3 : $(Get-List $d.Seq 3)" }
if (@($after.Seq).Count -ne 0) { $e5 += "apres l arret : $(Get-List $after.Seq 3)" }
# Ecriture suivante : passes recomptees depuis 1 (ErasePass remis a chaque Start-ImageWrite)
$rn = Invoke-EpWrite 'lente' 8
$dn = Invoke-EpDrain 1
if ($dn.Seq[0] -cne 'log Effacement simple : passe 1 sur 8.') { $e5 += "ecriture suivante : $($dn.Seq[0])" }
$rf = Invoke-EpWrite 'rapide' 8
if ($null -ne $rf.EP) { $e5 += 'ecriture rapide suivante : passes d avant gardees' }
Chk 'E5' ($e5.Count -eq 0) "arret apres la passe 3 : vidage de la file et de la chaine par « Arreter » (540, instruction reelle) ; ni passe 4 ni ecriture lancee ; ecriture suivante recomptee depuis la passe 1, ecriture rapide sans passes ; ecarts : $(Get-List $e5)"
$e6 = @()
if ($e6s) { $e6 += $e6s }
if (-not $mCode.Success) { $e6 += 'echec par code non nul : vidage introuvable' }
$r8 = Invoke-EpWrite 'lente' 8
$d = Invoke-EpDrain 3
$script:Chain.Clear(); $script:WriteQueue.Clear()          # branches d echec de la fin de gw (600)
$after = Invoke-EpDrain 100
if (@($after.Seq).Count -ne 0 -or $script:Chain.Count -ne 0) { $e6 += 'commande lancee apres l echec' }
Chk 'E6' ($e6.Count -eq 0) "echec de la passe 3 (code non nul : « Sequence interrompue » ; « Command Failed » avec le code 0 : message de l effacement) : file et chaine videes par les instructions de la 12.14 (600), aucune commande ne suit, controle non lance ; ecarts : $(Get-List $e6)"

# =====================================================================================================================
'--- R1 a R6 : passes simples puis haute frequence (12.15 rc3)'
$bad = @()
$wantP = @{ 1 = 0; 2 = 0; 3 = 0; 6 = 0; 7 = 0; 8 = 4; 9 = 4; 10 = 5; 11 = 5; 12 = 6; 13 = 6; 14 = 7; 15 = 7; 16 = 8 }
foreach ($n in $wantP.Keys) {
    $s = Get-ErasePassSplit $n
    if ([int]$s.Plain -ne $wantP[$n] -or [int]$s.Plain + [int]$s.Hf -ne $n -or [int]$s.Hf -lt [int]$s.Plain -or [int]$s.Hf -lt 1) { $bad += "$n : $($s.Plain) + $($s.Hf)" }
}
if ([int]$script:PlainEraseMinPasses -ne 8) { $bad += "constante $($script:PlainEraseMinPasses)" }
$kp = $script:PlainEraseMinPasses; $script:PlainEraseMinPasses = $null; $s = Get-ErasePassSplit 16; if ([int]$s.Plain -ne 0 -or [int]$s.Hf -ne 16) { $bad += 'constante absente' }; $script:PlainEraseMinPasses = $kp
Chk 'R1' ($bad.Count -eq 0) "partage : 1 a 7 toutes haute frequence, 8 : 4 et 4, 9 : 4 et 5, 15 : 7 et 8, 16 : 8 et 8, jamais plus de simples que de haute frequence ; constante absente : aucune simple ; ecarts : $(Get-List $bad)"

# Files attendues ecrites en toutes lettres : options de lecteur et pistes de chaque nature
function Get-EpQueue([string]$id, [int]$n) {
    Reset-EpState $n; Set-EpScenario $id
    if ($id -ceq 'lente-c') { $txtWTracks.Text = 'c=0-39:hswap'; $txtWFakeIdx.Text = '300' }
    $script:EpTrace.Clear(); $script:EpLog.Clear(); $script:WriteQueue.Clear(); $script:Chain.Clear(); $script:WriteArgs = $null; $script:Rep = $null
    try { Start-ImageWrite } catch { return @{ E = @("erreur $($_.Exception.Message)"); W = @(); L = @() } }
    $txtWFakeIdx.Text = ''
    $q = @($script:WriteQueue.ToArray() | ForEach-Object { Get-EpNorm (@($_) -join ' ') })
    return @{ E = @($q | Where-Object { $_.StartsWith('erase ') }); W = @($q | Where-Object { -not $_.StartsWith('erase ') }); L = @($script:EpLog); First = [string]($q[0]); Q = $q }
}
$r2 = @(); $r2n = 0
$opt = @{ 'lente' = @('erase --drive=A', '--tracks=c=0-79:h=0-1'); 'lente-h1' = @('erase --drive=A', '--tracks=c=0-79:h=1'); 'lente-c' = @('erase --drive=A --fake-index=300', '--tracks=c=0-39:h=0-1:hswap') }
foreach ($id in 'lente', 'lente-h1', 'lente-c') {
    $w1 = $null
    foreach ($n in 1, 2, 7, 8, 9, 15, 16) {
        $r = Get-EpQueue $id $n; $r2n++
        if ($null -eq $w1) { $w1 = $r.W; if (@($w1).Count -lt 1) { $r2 += "$id : aucune ecriture" } }
        $np = [int]$wantP[$n]
        $want = @(for ($k = 1; $k -le $n; $k++) { if ($k -le $np) { "$($opt[$id][0]) $($opt[$id][1])" } else { "$($opt[$id][0]) --hfreq $($opt[$id][1])" } }) + @($w1)
        if (-not (Test-EpSame $r.Q $want)) { $r2 += "$id N=$n : $(Get-List $r.Q 9)" }
        elseif (-not $r.E[-1].Contains(' --hfreq ')) { $r2 += "$id N=$n : derniere passe" }
        elseif (@($r.Q | Where-Object { $_ -match '--revs|--pre-erase' }).Count) { $r2 += "$id N=$n : option en trop" }
    }
}
# Trois commandes par passe (cylindres aux tetes differentes) : memes commandes, meme ordre, bloc recu inchange
$blk = New-HfreqEraseCmds @('0.0', '0.1', '1.0', '2.1') ':step=2' @('--drive=A', '--device=COM9')
$b0 = @($blk | ForEach-Object { @($_) -join ' ' }); $pl = ConvertTo-PlainEraseCmds $blk
$t3 = 'erase --drive=A --device=COM9 --tracks=c=0:h=0-1:step=2|erase --drive=A --device=COM9 --tracks=c=1:h=0:step=2|erase --drive=A --device=COM9 --tracks=c=2:h=1:step=2'
if ((@($pl | ForEach-Object { @($_) -join ' ' }) -join '|') -cne $t3 -or @($pl | Where-Object { $_ -isnot [string[]] }).Count) { $r2 += "trois commandes : $(@($pl | ForEach-Object { @($_) -join ' ' }) -join '|')" }
if (-not (Test-EpSame @($blk | ForEach-Object { @($_) -join ' ' }) $b0) -or $b0[0] -cne 'erase --drive=A --device=COM9 --hfreq --tracks=c=0:h=0-1:step=2') { $r2 += 'bloc haute frequence change' }
$one = ConvertTo-PlainEraseCmds (New-HfreqEraseCmds @('0.0') '' @('--drive=A')); if (@($one).Count -ne 1 -or (@($one[0]) -join ' ') -cne 'erase --drive=A --tracks=c=0:h=0') { $r2 += 'une seule commande' }
Chk 'R2' ($r2.Count -eq 0 -and $r2n -eq 21) "$r2n files (deux tetes ; h=1 ; c=0-39 avec hswap et --fake-index) pour 1, 2, 7, 8, 9, 15 et 16 passes, comparees a des commandes ecrites en toutes lettres : passes simples d abord, derniere haute frequence, memes pistes et options, memes ecritures ; port et step, trois commandes par passe ; ecarts : $(Get-List $r2)"

$r3 = @()
$jHf = "Effacement haute fréquence avant l'écriture (disquette double densité, lecteur A) : pistes c=0-79:h=0-1, en {0} passes, puis écriture sans pré-effacement."
$jMx = "Effacement avant l'écriture (disquette double densité, lecteur A) : pistes c=0-79:h=0-1, en {0} passes, {1} en effacement simple puis {2} en effacement haute fréquence, puis écriture sans pré-effacement."
$jMxE = 'Erase before writing (double-density disk, drive A): tracks c=0-79:h=0-1, in {0} passes, {1} plain erase then {2} high-frequency erase, then write without pre-erase.'
foreach ($n in 2, 7, 8, 9, 16) {
    $np = [int]$wantP[$n]; $r = Get-EpQueue 'lente' $n
    $l = @($r.L | Where-Object { $_ -match "^Effacement .*avant l'écriture" }); $w = if ($np) { $jMx -f $n, $np, ($n - $np) } else { $jHf -f $n }
    if ($l.Count -ne 1 -or $l[0] -cne $w) { $r3 += "N=$n : $(Get-List $l)" }
    $d = Invoke-EpDrain 100; $lk = @($d.Seq | Where-Object { $_.StartsWith('log ') })
    if (-not (Test-EpSame $lk @(for ($k = 1; $k -le $n; $k++) { if ($k -le $np) { "log Effacement simple : passe $k sur $n." } else { "log Effacement haute fréquence : passe $k sur $n." } }))) { $r3 += "N=$n passes : $(Get-List $lk 3)" }
}
$script:Lang = 'en'; $r = Get-EpQueue 'lente' 8; $d = Invoke-EpDrain 100; $script:Lang = 'fr'
if (@($r.L | Where-Object { $_ -ceq ($jMxE -f 8, 4, 4) }).Count -ne 1) { $r3 += "anglais : $(Get-List $r.L 2)" }
$lk = @($d.Seq | Where-Object { $_.StartsWith('log ') }); if ($lk[3] -cne 'log Plain erase: pass 4 of 8.' -or $lk[4] -cne 'log High-frequency erase: pass 5 of 8.') { $r3 += "anglais, passes : $($lk[3]) / $($lk[4])" }
Chk 'R3' ($r3.Count -eq 0) "journal : 2 et 7 passes, lignes d avant ; 8, 9 et 16 : partage dit, puis « Effacement simple » ou « Effacement haute fréquence : passe k sur N » a chaque passe ; anglais ; ecarts : $(Get-List $r3)"

# R4 : lignes de gw lues par la vraie Read-GwOutput pendant les passes 4 (simple) et 5 (haute frequence), puis l ecriture
function Show-GwProgress { }   # barre d etat, absente de ce harnais
function Invoke-EpLines([string[]]$lines) {
    $script:ProgSeen = New-Object 'System.Collections.Generic.HashSet[string]'
    $script:OutQueue = New-Object System.Collections.Queue; $script:OutStdoutReader = $null; $script:OutStderrReader = $null; $script:OutStdoutTask = $null; $script:OutStderrTask = $null
    foreach ($x in $lines) { $script:OutQueue.Enqueue($x) }
    Read-GwOutput $false
}
function Set-EpRunning([string]$verb) { $script:GwIsErase = ($verb -ceq 'erase'); $script:GwIsWrite = ($verb -ceq 'write'); $script:GwCmdFailed = $false; $script:GwVerifyFail = $null; $script:WriteTracks = @{}; $script:WriteRetries = @{} }
$r4 = @(); $seen = @{}
$gl = @('Erasing c=0-79:h=0-1, revs=1', 'T0.0: Erasing Track', 'T0.1: Erasing Track', 'T5.0: Erasing Track')
foreach ($stop in 4, 5) {
    $r = Get-EpQueue 'lente' 8; $d = Invoke-EpDrain $stop; $cmd = @($script:EpTrace)[-1]
    if ($cmd.Contains('--hfreq') -ne ($stop -eq 5)) { $r4 += "passe $stop : $cmd" }
    Set-EpRunning 'erase'; Invoke-EpLines $gl
    $seen[$stop] = "$(@($script:EraseLog.Erased.Keys | Sort-Object) -join ',') / $($script:EraseLog.Written.Count) / $($script:GwCmdFailed)"
    $tx = Get-WriteStopEraseText
    if ($tx -cne "Écriture arrêtée pendant l'effacement (passe $stop sur 8) : rien n'a été écrit ; les pistes déjà effacées sont vierges.") { $r4 += "arret passe $stop : « $tx »" }
    Invoke-EpLines @('Command Failed: GetFluxStatus: No Index'); if (-not $script:GwCmdFailed) { $r4 += "echec passe $stop non vu" }
}
if ($seen[4] -cne '0.0,0.1,5.0 / 0 / False' -or $seen[5] -cne $seen[4]) { $r4 += "EraseLog : $($seen[4]) ; $($seen[5])" }
# Passe simple, puis piste ecrite : comptee effacee et ecrite ; les autres restent effacees et non ecrites
$r = Get-EpQueue 'lente' 8; $null = Invoke-EpDrain 1; Set-EpRunning 'erase'; Invoke-EpLines $gl
$null = Invoke-EpDrain 100; Set-EpRunning 'write'; Invoke-EpLines @('T0.0: Writing Track (Bitcell: 2.000us, 200.0ms total)')
$left = (@($script:EraseLog.Erased.Keys | Where-Object { -not $script:EraseLog.Written.ContainsKey($_) } | Sort-Object) -join ',')
if ($left -cne '0.1,5.0') { $r4 += "effacees et non ecrites : $left" }
$script:GwIsErase = $false; $script:GwIsWrite = $false; $script:GwCmdFailed = $false; $script:OutQueue = $null
Chk 'R4' ($r4.Count -eq 0) "vraie Read-GwOutput : une passe simple (4) et une passe haute frequence (5) comptent les memes pistes effacees, meme texte d arret, « Command Failed » vu ; piste ecrite ensuite retiree des pistes effacees et non reecrites ($left) ; ecarts : $(Get-List $r4)"

$r5 = @()
foreach ($id in 'rapide', 'restau-autre', 'restau-orig', 'restau-rapide', 'lente-hd', 'lente-sans') {
    $a = Invoke-EpWrite $id 16; $e = @($a.Q | Where-Object { $_.StartsWith('erase ') })
    if ($a.Err) { $r5 += "$id : $($a.Err)" }
    if (@($e | Where-Object { -not $_.Contains(' --hfreq ') }).Count) { $r5 += "$id : effacement simple" }
    $nw = switch ($id) { 'rapide' { 1 } 'restau-autre' { 1 } 'restau-rapide' { 1 } 'restau-orig' { 2 } default { 0 } }
    if ($e.Count -ne $nw) { $r5 += "$id : $($e.Count) effacements ($nw attendus)" }
    if ($id -ceq 'lente-hd' -and @($a.Q | Where-Object { $_ -match '^write .*--pre-erase' }).Count -lt 1) { $r5 += 'haute densite sans --pre-erase' }
    if (@($a.Log | Where-Object { $_ -match 'simple' }).Count) { $r5 += "$id : journal" }
}
$hx = @(Get-EpCallers 'Get-ErasePassSplit') + @(Get-EpCallers 'ConvertTo-PlainEraseCmds')
$r5 += @($cErase | Where-Object { $hx -contains $_ -and $_ -cne 'Invoke-WriteCheckAnalysis' })   # reecritures : effacement simple seulement si Rep.HardErase (logic-effacement-renforce, B1)
# Outil « Effacer » (530) : gestionnaire au niveau du module, hors des fonctions de $cErase : sa seule commande, lue dans le texte
$s530 = [System.IO.File]::ReadAllText((Get-EpMod '530'), [System.Text.Encoding]::UTF8); $e530 = @([regex]::Matches($s530, "(?m)^.*@\('erase'\).*$") | ForEach-Object { $_.Value.Trim() })
if ($e530.Count -ne 1 -or $e530[0] -cne "`$a = @('erase') + (Get-CommonArgs) + @('--hfreq')" -or $s530 -match 'Get-ErasePassSplit|ConvertTo-PlainEraseCmds|PlainEraseMinPasses|HardErasePasses') { $r5 += "outil Effacer : $($e530 -join ' | ')" }
Chk 'R5' ($r5.Count -eq 0) "reglage a 16 : ecriture rapide, restauration (autre disquette, original tete par tete, rapide), haute densite (--pre-erase) et sans effacement : aucun effacement simple, nombre d effacements de la 12.14 ; mesure sur l image, calibrations ($($cErase -join ', ')) et outil « Effacer » (530) sans passe simple ; ecarts : $(Get-List $r5)"

$r6 = @()
$s540 = [System.IO.File]::ReadAllText((Get-EpMod '540'), [System.Text.Encoding]::UTF8); $s520 = [System.IO.File]::ReadAllText((Get-EpMod '520'), [System.Text.Encoding]::UTF8)
$dS = @([regex]::Matches($s540, 'T "(Écriture soignée d''une disquette double densité : [^"]+)"') | ForEach-Object { $_.Groups[1].Value })
$dT = @([regex]::Matches($s520, 'T "(Écriture « Soignée » : [^"]+)"') | ForEach-Object { $_.Groups[1].Value })
$dE = @([regex]::Matches($s540, 'T "(Les pistes sont effacées avant leur écriture [^"]+)"') | ForEach-Object { $_.Groups[1].Value })
if ($dS.Count -ne 1 -or $dT.Count -ne 1 -or $dE.Count -ne 1) { $r6 += "textes trouves : $($dS.Count), $($dT.Count), $($dE.Count)" }
else {
    foreach ($x in "partir de $($script:PlainEraseMinPasses) passes, la première moitié (arrondie à l'inférieur) se fait en effacement simple, sans signal haute fréquence", 'une seule disquette et un seul couple de lecteurs', "l'écriture rapide, la restauration") { if (-not $dS[0].Contains($x)) { $r6 += "reglage : « $x »" } }
    if (-not $dT[0].Contains("partir de $($script:PlainEraseMinPasses) passes")) { $r6 += 'infobulle' }
    foreach ($x in $dS[0], $dT[0], $dE[0]) { $e = [string]$script:I18n[$x]; if (-not $e -or $e -match '[éèàê]' -or -not $e.Contains('high-frequency')) { $r6 += "anglais : $e" } }
    foreach ($x in $dS[0], $dT[0]) { if (-not ([string]$script:I18n[$x]).Contains('plain erase')) { $r6 += 'anglais sans « plain erase »' } }
}
Chk 'R6' ($r6.Count -eq 0) "description du reglage, infobulle et ligne « Effacer la disquette avant d'écrire » : seuil dit = constante ($($script:PlainEraseMinPasses)), essai sur une disquette et un couple de lecteurs dit, entrees anglaises ; ecarts : $(Get-List $r6)"

# =====================================================================================================================
'--- E7 : durees et barre'
Reset-EpState 1; Set-EpScenario 'lente'
$m1s = Get-WrModeMinutes 'slow'; $m1f = Get-WrModeMinutes 'fast'
Set-Setting 'eraseHfreqPasses' 8
$m8s = Get-WrModeMinutes 'slow'; $m8f = Get-WrModeMinutes 'fast'
$eu = [double](Get-GwCmdUnits ([string[]]@('erase')) 160).Units
$r1 = Invoke-EpWrite 'lente' 1; $r8 = Invoke-EpWrite 'lente' 8
$u1 = Get-WriteProgUnits @($r1.Q | ForEach-Object { ,([string[]]($_ -split ' ')) }) $true
$u8 = Get-WriteProgUnits @($r8.Q | ForEach-Object { ,([string[]]($_ -split ' ')) }) $true
$ue = [double](Get-GwCmdUnits ([string[]]($r1.Q[0] -split ' '))).Units
$e7 = @()
if ($m8f -ne $m1f) { $e7 += "rapide $m1f puis $m8f min" }
if ($m8s - $m1s -lt [math]::Floor(7 * $eu / 60) -or $m8s - $m1s -gt [math]::Ceiling(7 * $eu / 60) + 1) { $e7 += "soignee $m1s puis $m8s min (7 x $eu s)" }
if ([math]::Abs(([double]$u8.Write - [double]$u1.Write) - 7 * $ue) -gt 0.001 -or [double]$u8.Check -ne [double]$u1.Check) { $e7 += "barre : $($u1.Write) puis $($u8.Write) (7 x $ue attendus)" }
Chk 'E7' ($e7.Count -eq 0) "duree de la soignee, 160 pistes : $m1s min avec 1 passe, $m8s min avec 8 (7 effacements de $([math]::Round($eu, 1)) s de plus) ; rapide : $m1f min, inchangee ; barre de l ecriture : poids des 8 effacements de la file ($([math]::Round([double]$u8.Write, 1)) contre $([math]::Round([double]$u1.Write, 1))), controle inchange ; ecarts : $(Get-List $e7)"

# =====================================================================================================================
'--- E8 : ligne « Ce qui va se passer »'
function Get-EpEraseSeg([string]$id, [int]$passes) {
    Reset-EpState $passes; Set-EpScenario $id
    $p = Get-WritePlan
    $s = @(@($p.Segs) | Where-Object { [string]$_.K -ceq 'erase' })
    if ($s.Count -ne 1) { return "($($s.Count) segments)" }
    return [string]$s[0].T
}
$e8 = @()
foreach ($lang in 'fr', 'en') {
    $script:Lang = $lang
    $one = T 'effacement haute fréquence des pistes'
    # 12.15 rc3 : textes en toutes lettres ; a partir de 8 passes, partage dit
    if ($lang -ceq 'fr') { $w7 = 'effacement haute fréquence des pistes, 7 passes'; $many = '8 effacements des pistes : 4 simples puis 4 haute fréquence'; $w9 = '9 effacements des pistes : 4 simples puis 5 haute fréquence'; $w16 = '16 effacements des pistes : 8 simples puis 8 haute fréquence'; if ($one -cne 'effacement haute fréquence des pistes') { $e8 += 'texte de 1 passe' } }
    else { $w7 = 'high-frequency erase of the tracks, 7 passes'; $many = '8 erases of the tracks: 4 plain then 4 high-frequency'; $w9 = '9 erases of the tracks: 4 plain then 5 high-frequency'; $w16 = '16 erases of the tracks: 8 plain then 8 high-frequency'; if ($one -cne 'high-frequency erase of the tracks') { $e8 += 'texte anglais de 1 passe' } }
    # 12.15 rc3 : restauration, sur l original ou une autre disquette : une seule
    $got = [ordered]@{ 'lente 7' = @((Get-EpEraseSeg 'lente' 7), $w7); 'lente 9' = @((Get-EpEraseSeg 'lente' 9), $w9); 'lente 16' = @((Get-EpEraseSeg 'lente' 16), $w16); 'lente 8' = @((Get-EpEraseSeg 'lente' 8), $many); 'lente 1' = @((Get-EpEraseSeg 'lente' 1), $one); 'rapide 8' = @((Get-EpEraseSeg 'rapide' 8), $one); 'restauration 8' = @((Get-EpEraseSeg 'restau-autre' 8), $one); 'restauration original 8' = @((Get-EpEraseSeg 'restau-orig' 8), $one) }
    foreach ($k in @($got.Keys)) { if ($got[$k][0] -cne $got[$k][1]) { $e8 += "$lang $k : « $($got[$k][0]) »" } }
}
$script:Lang = 'fr'
$en8 = $script:I18n['effacement haute fréquence des pistes, {0} passes']
Chk 'E8' ($e8.Count -eq 0 -and $en8 -ceq 'high-frequency erase of the tracks, {0} passes') "segment de l effacement en lente : 7 passes, texte d avant (anglais « $($en8 -f 7) ») ; 8, 9 et 16 : « 8 effacements des pistes : 4 simples puis 4 haute fréquence », et l anglais ; texte de la 12.14 avec 1 passe, en rapide et en restauration (original, autre disquette) ; ecarts : $(Get-List $e8)"

# =====================================================================================================================
'--- I, D : textes, CHANGELOG, README des tests'
$iBad = @()
foreach ($fn in @('Start-ImageWrite', 'Invoke-WriteQueueNext', 'Get-WritePlan', 'Get-WrEraseRunText', 'Get-WriteErasePasses', 'Set-WritePreset')) {
    foreach ($c in $fnAst[$fn].Body.FindAll({ param($x) $x -is $tCmdA -and $x.GetCommandName() -eq 'T' }, $true)) {
        $k = [string]$c.CommandElements[1].Value
        if (-not $script:I18n.ContainsKey($k)) { $iBad += "« $k » ($fn)" }
    }
}
$st540 = @((Get-Ast (Get-EpMod '540')).EndBlock.Statements | ForEach-Object { $_.Extent.Text } | Where-Object { $_ -match "'num' 'eraseHfreqPasses'" })
if ($st540.Count -ne 1) { $iBad += "ligne de la page Parametres : $($st540.Count)" }
else { $tk9 = $null; $er9 = $null; foreach ($c in ([System.Management.Automation.Language.Parser]::ParseInput($st540[0], [ref]$tk9, [ref]$er9)).FindAll({ param($x) $x -is $tCmdA -and $x.GetCommandName() -eq 'T' }, $true)) { $k = [string]$c.CommandElements[1].Value; if (-not $script:I18n.ContainsKey($k)) { $iBad += "« $k » (540)" } } }
Chk 'I1' ($iBad.Count -eq 0) "textes de Start-ImageWrite, Invoke-WriteQueueNext, Get-WritePlan, Get-WrEraseRunText et de la ligne de la page « Parametres » : entree anglaise ; ecarts : $(Get-List $iBad 3)"
$ch = [System.IO.File]::ReadAllText((Join-Path $Wt 'CHANGELOG.md'), [System.Text.Encoding]::UTF8)
$sec = ''; $mm = [regex]::Match($ch, '(?s)## \[12\.15\].*?(?=\n## \[)'); if ($mm.Success) { $sec = $mm.Value }
$trd = [System.IO.File]::ReadAllText((Join-Path $Wt 'tests\README.md'), [System.Text.Encoding]::UTF8)
$d1 = [ordered]@{
    'section 12.15 en tete' = ($mm.Success -and $ch.IndexOf('## [12.15]') -lt $ch.IndexOf('## [12.14]'))
    # 12.15 rc3 : libelle de la rc1 ; restauration : un seul effacement, gain mesure insuffisant dit (jamais « aucun effet »)
    'reglage nomme' = ($sec.Contains("« Passes d'effacement avant une écriture soignée »") -and -not $sec.Contains('soignée ou une restauration'))
    'essai materiel mince' = ($sec.Contains('une seule disquette') -and $sec.Contains('pas de gain suffisant mesuré sur une copie de flux') -and -not $sec.Contains('aucun effet mesuré'))
    'duree' = $sec.Contains('5 minutes')
    'pas de --revs' = (-not $sec.Contains('--revs'))
    'README des tests' = $trd.Contains('| `logic-effacement-passes` |')
}
Chk 'D1' (@($d1.Keys | Where-Object { -not $d1[$_] }).Count -eq 0) "CHANGELOG 12.15 (en tete, reglage nomme, essai materiel d une seule disquette, restauration a un seul effacement, duree, aucun detail interne) ; README des tests ; ecarts : $(Get-List @($d1.Keys | Where-Object { -not $d1[$_] }))"

$nk = ''; if ($script:Fail) { $nk = ' ; non conformes : ' + (@($script:FailIds) -join ', ') }
"=== bilan logic-effacement-passes : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
