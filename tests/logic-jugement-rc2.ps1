param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2, etape 2 (jugements sans ecriture) : C4b, D5 (fonctions sans interface) et D8-q.
#  SJ1 a SJ6 C4b : vraie Get-TrackMetrics sur des tours factices. Repli (tours non alignes, StabFallback) avec un ecart du
#           nombre de flux de 5 : SAINE (StabJ 0, Stab garde 5) ; 6 (borne) : SAINE ; 7 : « a surveiller » ; repli sans
#           ecart et 25 erreurs par tour : niveau des erreurs ; tours alignes et ecart de 3 : « a surveiller » (inchange) ;
#           sans StabFallbackOk (fonction chargee sans 040) : regle d avant ; propriete : 500 pistes fabriquees sans
#           repli, niveau egal a celui de la regle d avant (Get-HealthLevel sur Stab).
#  SJ7      source (arbre syntaxique de tous les modules) : aucun appel de Get-HealthLevel dont la stabilite est « .Stab »
#           brut ; appels de 140, 170 (deux), 185 (deux), 190, 300 (deux) presents.
#  RD1 a RD4 D5 : Get-AlignRereadKeys (illisible et critique relues ; sans signal, protegee d un IPF, a surveiller : non) ;
#           Get-AlignRereadCmds (une commande par groupe de tetes, forme c=73:h=1, lecteur, port et tours de la mesure,
#           aucune autre option ni piste) ; branchements lus dans la source (bouton « Arreter » de 540, Start-AlignCycle,
#           Invoke-AlignAnalysis seule a lancer une relecture, constante de 040). Deroulement dans la vraie
#           Invoke-AlignAnalysis : logic-qualite-asymetrie, serie RR.
#  DQ1 a DQ7 D8-q : vraies Set-StartProfileButtons et Invoke-StartDeferred (130) : bouton « ECRIRE LA DISQUETTE » inactif
#           tant que le profil de la derniere image n est pas calcule (et pendant son calcul), actif ensuite, meme si le
#           calcul echoue ; rien avant l affichage de la fenetre ni pendant une operation ; liste de la Bibliotheque un tour
#           plus tard, seulement si sa page est affichee ; sans image : bouton de la courbe ; branchements lus dans 600,
#           510, 147, 130 et 040.
# Non couvert ici : le dessin de la fenetre et le temps reel gagne au demarrage (mesure sur le poste, case « Chrono »).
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
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
$tAsg = [System.Management.Automation.Language.AssignmentStatementAst]
function Get-JgAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
function Get-JgMod([string]$px) {
    $f = @(Get-ChildItem -LiteralPath $mods -Filter "$px-*.ps1" -File)
    if ($f.Count -ne 1) { throw "module $px introuvable" }
    return $f[0].FullName
}
function Get-JgFns([string]$px, [string[]]$names) {
    $have = @{}
    foreach ($fd in (Get-JgAst (Get-JgMod $px)).FindAll({ param($x) $x -is $tFn }, $false)) { $have[$fd.Name] = $fd }
    $out = @()
    foreach ($n in $names) { if (-not $have.ContainsKey($n)) { throw "fonction $n introuvable dans $px" }; $out += $have[$n].Extent.Text }
    return $out
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$parts = New-Object System.Collections.Generic.List[string]
foreach ($t in (Get-JgFns '190' @('Get-TrackMetrics', 'Get-TrackScore', 'Get-HealthLevel', 'Get-AlignRereadKeys', 'Get-AlignRereadCmds'))) { $parts.Add($t) }
foreach ($t in (Get-JgFns '150' @('Get-TrackKeyOrder', 'Sort-TrackKeys', 'Format-TrackList', 'Get-EraseTSpecs'))) { $parts.Add($t) }
foreach ($t in (Get-JgFns '276' @('Format-CylRanges'))) { $parts.Add($t) }
foreach ($t in (Get-JgFns '130' @('Set-StartProfileButtons', 'Invoke-StartDeferred'))) { $parts.Add($t) }
$s040 = @((Get-JgAst (Get-JgMod '040')).EndBlock.Statements | Where-Object { $_ -is $tAsg })
$want040 = @('$script:HealthErrOk', '$script:ScoreAsymK', '$script:StabFallbackOk', '$script:AlignRereadMax', '$script:AlignReread', '$script:LibStartPending', '$script:StartProfilePending')
$v040 = @{}
foreach ($l in $want040) {
    $hit = @($s040 | Where-Object { $_.Left.Extent.Text -eq $l })
    if ($hit.Count -ne 1) { throw "affectation $l dans 040 : $($hit.Count)" }
    $parts.Add($hit[0].Extent.Text); $v040[$l] = $hit[0].Right.Extent.Text
}
$gen = Join-Path $here 'gen-jugement-rc2.ps1'
[System.IO.File]::WriteAllText($gen, ((@($parts) -join "`r`n`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
$script:RLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:RLog.Add($text) }
. $gen
$script:JitterOk = 120.0; $script:JitterWatch = 250.0
"logic-jugement-rc2 : $Wt ; StabFallbackOk $($script:StabFallbackOk), AlignRereadMax $($script:AlignRereadMax) ; PowerShell $($PSVersionTable.PSVersion)"

# ---------------------------------------------------------------- C4b
'--- SJ : piste aux tours non alignes jugee sans sa stabilite jusqu a StabFallbackOk flux (C4b)'
function New-JgRev([int]$nflux, [double]$ooc = 0, [double]$j = 55.0) {
    return [pscustomobject]@{ Jitter = $j; R3 = 1.5; R4 = 2.0; OutOfClass = $ooc; Dropouts = 0.0; Cell = 2000.0; NFlux = $nflux; Blocks = 0; Unstable = 0; MaxRun = 0; RunPos = -1 }
}
function New-JgTrack([int]$d, [string]$mode, [double]$ooc = 0, [double]$j = 55.0) {
    # Trois tours, ecart du nombre de flux $d entre le plus long et le plus court. $mode : 'repli' (alignement tente sans
    # ancres communes : StabAl -1, Tried), 'aligne' (StabAl = $d), 'sans' (pas de post-traitement)
    $revs = @((New-JgRev 43690 $ooc $j), (New-JgRev (43690 + $d) $ooc $j), (New-JgRev (43690 + [int]($d / 2)) $ooc $j))
    if ($mode -eq 'repli') { $revs[0] | Add-Member -NotePropertyName Post -NotePropertyValue @{ ZoneOoc = 0; ZoneFarNs = 0; StabAl = -1; Tried = $true } }
    elseif ($mode -eq 'aligne') { $revs[0] | Add-Member -NotePropertyName Post -NotePropertyValue @{ ZoneOoc = 0; ZoneFarNs = 0; StabAl = $d; Tried = $true } }
    return , $revs
}
$m5 = Get-TrackMetrics (New-JgTrack 5 'repli')
$m6 = Get-TrackMetrics (New-JgTrack 6 'repli')
$m7 = Get-TrackMetrics (New-JgTrack 7 'repli')
Chk 'SJ1' ($m5.StabFallback -and [int]$m5.Stab -eq 5 -and [double]$m5.StabJ -eq 0 -and [int]$m5.Level -eq 0 -and [int]$m6.Level -eq 0 -and [double]$m6.StabJ -eq 0 -and [int]$m7.Level -eq 1 -and [double]$m7.StabJ -eq 7) "repli, ecart 5 : niveau $($m5.Level) (0), StabJ $($m5.StabJ), Stab $($m5.Stab) ; ecart 6 (borne) : $($m6.Level) (0) ; ecart 7 : $($m7.Level) (1), StabJ $($m7.StabJ)"
$mE = Get-TrackMetrics (New-JgTrack 0 'repli' 25.0)
$mE2 = Get-TrackMetrics (New-JgTrack 4 'repli' 2.0 130.0)
Chk 'SJ2' ([int]$mE.Level -eq 2 -and [int]$mE2.Level -eq 1) "repli sans ecart, 25 erreurs par tour : niveau $($mE.Level) (2) ; repli, ecart 4, jitter 130 ns : $($mE2.Level) (1, jitter)"
$mA = Get-TrackMetrics (New-JgTrack 3 'aligne')
$mS = Get-TrackMetrics (New-JgTrack 3 'sans')
Chk 'SJ3' ($mA.StabAligned -and -not $mA.StabFallback -and [int]$mA.Level -eq 1 -and [double]$mA.StabJ -eq 3 -and [int]$mS.Level -eq 1 -and [double]$mS.StabJ -eq 3) "tours alignes, ecart 3 : niveau $($mA.Level) (1), StabJ $($mA.StabJ) ; sans post-traitement, ecart 3 : $($mS.Level) (1)"
$keepOk = $script:StabFallbackOk; $script:StabFallbackOk = $null
$m5n = Get-TrackMetrics (New-JgTrack 5 'repli')
$script:StabFallbackOk = $keepOk
Chk 'SJ4' ([int]$m5n.Level -eq 1 -and [double]$m5n.StabJ -eq 5) "sans StabFallbackOk : repli d ecart 5 juge comme avant ($($m5n.Level), 1)"
# Propriete : 500 pistes sans repli (alignees ou non post-traitees), erreurs, jitter et ecarts varies : meme niveau que la
# regle d avant, Get-HealthLevel sur Stab
[long]$x = 12345; $diff = @()
for ($i = 0; $i -lt 500; $i++) {
    $x = ($x * 48271) % 2147483647; $d = [int]($x % 14)
    $x = ($x * 48271) % 2147483647; $oo = [double]($x % 5) * $(if ($i % 7 -eq 0) { 6 } else { 1 })
    $x = ($x * 48271) % 2147483647; $jj = 40.0 + [double]($x % 260)
    $mode = if ($i % 2) { 'aligne' } else { 'sans' }
    $mm = Get-TrackMetrics (New-JgTrack $d $mode $oo $jj)
    $old = Get-HealthLevel $mm.Ooc $mm.Dr $mm.Stab $mm.J
    if ([int]$mm.Level -ne [int]$old -or [double]$mm.StabJ -ne [double]$mm.Stab) { $diff += "$i" }
}
Chk 'SJ5' ($diff.Count -eq 0) "500 pistes sans repli : niveau et stabilite jugee egaux a la regle d avant ; ecarts : $(if ($diff.Count) { $diff -join ', ' } else { 'aucun' })"
Chk 'SJ6' ($v040['$script:StabFallbackOk'] -eq '6') "040 : StabFallbackOk = $($v040['$script:StabFallbackOk']) (6)"
$calls = @()
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-5]\d\d-' })) {
    foreach ($c in (Get-JgAst $f.FullName).FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Get-HealthLevel' }, $true)) {
        $el = @($c.CommandElements)
        $calls += @{ Mod = $f.Name.Substring(0, 3); Third = $(if ($el.Count -gt 3) { $el[3].Extent.Text } else { '' }) }
    }
}
$raw = @($calls | Where-Object { [regex]::IsMatch([string]$_.Third, '^\$\w+\.Stab$') })
$byMod = (@($calls | ForEach-Object { $_.Mod } | Sort-Object) -join ' ')
$okMods = ($byMod -ceq '140 170 170 170 185 185 190 300 300')   # 12.15 rc3 : Get-SrcLimitNoRewrite (170) en plus
Chk 'SJ7' ($raw.Count -eq 0 -and $okMods) "appels de Get-HealthLevel : $($calls.Count) ($byMod ; attendu 140 170 170 170 185 185 190 300 300) ; stabilite « .Stab » brute : $(if ($raw.Count) { @($raw | ForEach-Object { "$($_.Mod) $($_.Third)" }) -join ', ' } else { 'aucune' })"

# ---------------------------------------------------------------- D5
'--- RD : relecture des pistes en erreur avant « SUPPORT CRITIQUE » (D5), fonctions sans interface'
$amk = @{
    '0.0' = @{ Bad = $false; NoSignal = $true; Level = 2 }
    '1.0' = @{ Bad = $true; NoSignal = $false; Level = 2 }
    '2.0' = @{ Bad = $false; NoSignal = $false; Level = 2 }
    '3.0' = @{ Bad = $false; NoSignal = $false; Level = 1 }
    '4.0' = @{ Bad = $false; NoSignal = $false; Level = 2 }
    '10.1' = @{ Bad = $false; NoSignal = $false; Level = 2 }
    '5.1' = @{ Bad = $false; NoSignal = $false; Level = 0 }
}
$k1 = Get-AlignRereadKeys $amk @{ '4.0' = $true }
$k2 = Get-AlignRereadKeys @{ '5.1' = @{ Level = 0 } }
Chk 'RD1' (($k1 -join ' ') -ceq '1.0 2.0 10.1' -and $k2.Count -eq 0) "pistes relues : $($k1 -join ' ') (1.0 2.0 10.1 : illisible et critiques ; ni sans signal, ni protegee d un IPF, ni a surveiller) ; aucune piste en erreur : $($k2.Count)"
$ma = @('read', '--drive=0', '--device=COM9', '--revs=3', '--tracks=c=0-79:h=0-1', '"mesure.scp"')
$p1 = Get-AlignRereadCmds @('73.1') $ma 'TMP'
$p2 = Get-AlignRereadCmds @('3.1', '5.0', '5.1', '70.1') $ma 'TMP'
$c1 = @(@($p1.Cmds) | ForEach-Object { @($_) -join ' ' })
$c2 = @(@($p2.Cmds) | ForEach-Object { @($_) -join ' ' })
$f1 = Join-Path 'TMP' 'align-relecture-1.scp'; $f2 = Join-Path 'TMP' 'align-relecture-2.scp'
$e1 = "read --drive=0 --device=COM9 --revs=3 --tracks=c=73:h=1 `"$f1`""
$e2a = "read --drive=0 --device=COM9 --revs=3 --tracks=c=5:h=0-1 `"$f1`""
$e2b = "read --drive=0 --device=COM9 --revs=3 --tracks=c=3,70:h=1 `"$f2`""
Chk 'RD2' ($c1.Count -eq 1 -and $c1[0] -ceq $e1 -and @($p1.Files).Count -eq 1 -and $c2.Count -eq 2 -and $c2[0] -ceq $e2a -and $c2[1] -ceq $e2b -and (@($p2.Files) -join '|') -ceq "$f1|$f2") "une piste : « $(@($c1) -join ' | ') » ; quatre pistes, deux groupes de tetes : « $(@($c2) -join ' | ') »"
$a190 = Get-JgAst (Get-JgMod '190')
$callers = @(); foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-5]\d\d-' })) {
    $ast = Get-JgAst $f.FullName
    foreach ($c in $ast.FindAll({ param($x) $x -is $tCmd -and @('Start-AlignReread', 'Stop-AlignReread') -contains $x.GetCommandName() }, $true)) {
        $p = $c.Parent; while ($p -and -not ($p -is $tFn)) { $p = $p.Parent }
        $callers += "$($f.Name.Substring(0, 3)):$($c.GetCommandName()):$(if ($p) { $p.Name } else { '-' })"
    }
}
$fnI = @($a190.FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Invoke-AlignAnalysis' }, $false))[0].Extent.Text
$fnC = @($a190.FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Start-AlignCycle' }, $false))[0].Extent.Text
$iComp = $fnI.IndexOf('Complete-AlignReread $rrRun $amk', [System.StringComparison]::Ordinal); $iTj = $fnI.IndexOf('$tj = $null', [System.StringComparison]::Ordinal)
Chk 'RD3' ((($callers | Sort-Object) -join ' ') -ceq '190:Start-AlignReread:Invoke-AlignAnalysis 540:Stop-AlignReread:-' -and $iComp -gt 0 -and $iTj -gt $iComp -and $fnC.Contains('$script:AlignReread = $null')) "appels : $(($callers | Sort-Object) -join ' ') (relecture lancee par la seule analyse de la mesure, arret par le bouton du bas) ; relecture completee avant le jugement pour le lecteur cible ($iComp < $iTj) ; Start-AlignCycle oublie une relecture precedente"
$s540 = [System.IO.File]::ReadAllText((Get-JgMod '540'))
$iStop = $s540.IndexOf('if ($rrStop) { try { Stop-AlignReread }', [System.StringComparison]::Ordinal)
$iStale = $s540.IndexOf("if (`$script:QualView.State -eq 'run') { Set-QualityStale", [System.StringComparison]::Ordinal)
$iRr = $s540.IndexOf("`$rrStop = [bool](`$script:AlignReread -and `$script:QualView.State -eq 'run' -and `$script:QualView.Kind -eq 'measure')", [System.StringComparison]::Ordinal)
$iKill = $s540.IndexOf('$script:GwProc.Kill($true)', [System.StringComparison]::Ordinal)
Chk 'RD4' ($iRr -gt 0 -and $iKill -gt $iRr -and $iStop -gt $iKill -and $iStale -gt $iStop -and $v040['$script:AlignRereadMax'] -eq '8' -and $v040['$script:AlignReread'] -eq '$null') "bouton « Arreter » (540) : relecture en cours notee avant l arret de gw ($iRr < $iKill), verdict de la premiere lecture apres lui et avant le resultat perime ($iStop < $iStale) ; 040 : AlignRereadMax $($v040['$script:AlignRereadMax']) (8), etat initial $($v040['$script:AlignReread'])"

# ---------------------------------------------------------------- D8-q
'--- DQ : demarrage plus rapide (D8-q)'
$btnWrite = [pscustomobject]@{ Enabled = $true }
$lblWProfileInfo = [pscustomobject]@{ Text = '' }
$txtWFile = [pscustomobject]@{ Text = 'image-factice.adf' }
$tabL = 'page-bibliotheque'; $tabWr = 'page-ecrire'; $tabA = 'page-accueil'
$tabs = [pscustomobject]@{ SelectedTab = $tabA }
$script:Busy = ''; $script:Calls = New-Object System.Collections.Generic.List[string]; $script:ProfFail = $false
function Get-AppBusy([switch]$Text) { return $script:Busy }
function Update-PrecompForImage([string]$path) { $script:Calls.Add("profil $path bouton=$($btnWrite.Enabled)"); if ($script:ProfFail) { throw 'echec factice' } }
function Update-CurveButton([string]$path) { $script:Calls.Add("courbe '$path'") }
function Update-Library { $script:Calls.Add('bibliotheque'); $script:LibStartPending = $false }
function Update-WrPage { $script:Calls.Add('page ecrire') }
# Etat que pose le gestionnaire Shown (600)
$script:UiReady = $false; $script:LibStartPending = $true; $script:StartProfilePending = $true
Set-StartProfileButtons
$q1 = (-not $btnWrite.Enabled -and [string]$lblWProfileInfo.Text -ceq "Calcul du profil de l'image en cours..." -and $script:Calls.Count -eq 0)
Invoke-StartDeferred
$q1b = ($script:Calls.Count -eq 0 -and $script:StartProfilePending -and -not $btnWrite.Enabled)
Chk 'DQ1' ($q1 -and $q1b) "fenetre pas encore affichee : bouton Ecrire inactif ($(-not $btnWrite.Enabled)), libelle « $($lblWProfileInfo.Text) », rien de calcule ($($script:Calls.Count) appel)"
$script:UiReady = $true; $script:Busy = 'gw'
Invoke-StartDeferred
$q2 = ($script:Calls.Count -eq 0 -and $script:StartProfilePending -and -not $btnWrite.Enabled)
$script:Busy = ''; $tabs.SelectedTab = $tabL
Invoke-StartDeferred
$q3 = ((@($script:Calls) -join ' | ') -ceq 'profil image-factice.adf bouton=False' -and -not $script:StartProfilePending -and $btnWrite.Enabled -and $script:LibStartPending)
Chk 'DQ2' ($q2 -and $q3) "operation en cours : rien ($q2) ; puis profil calcule bouton inactif pendant le calcul, actif apres, liste de la Bibliotheque pas dans le meme tour : $(@($script:Calls) -join ' | ')"
$script:Calls.Clear(); $tabs.SelectedTab = $tabA
Invoke-StartDeferred
$q4 = ($script:Calls.Count -eq 0 -and $script:LibStartPending)
$tabs.SelectedTab = $tabL
Invoke-StartDeferred; Invoke-StartDeferred
Chk 'DQ3' ($q4 -and (@($script:Calls) -join ' | ') -ceq 'bibliotheque' -and -not $script:LibStartPending) "page de la Bibliotheque non affichee : liste attendue ($q4) ; affichee : liste faite une fois ($(@($script:Calls) -join ' | '))"
$script:Calls.Clear(); $txtWFile.Text = ''; $script:StartProfilePending = $true; Set-StartProfileButtons
Invoke-StartDeferred
$q5 = ((@($script:Calls) -join ' | ') -ceq "courbe ''" -and $btnWrite.Enabled -and [string]$lblWProfileInfo.Text -ceq 'Choisissez une image : le format et la précompensation seront déduits automatiquement.')
$script:Calls.Clear(); $txtWFile.Text = 'image-factice.adf'; $script:StartProfilePending = $true; $script:ProfFail = $true; Set-StartProfileButtons
$err = ''; try { Invoke-StartDeferred } catch { $err = "$($_.Exception.Message)" }
$q6 = ($err -ceq 'echec factice' -and $btnWrite.Enabled -and -not $script:StartProfilePending -and [string]$lblWProfileInfo.Text -ceq '')
$script:ProfFail = $false
# Profil calcule : le libelle pose par le calcul (Update-PrecompForImage, 220) n est pas touche
$script:Calls.Clear(); $script:StartProfilePending = $true; Set-StartProfileButtons; $lblWProfileInfo.Text = 'profil calcule'
$script:StartProfilePending = $false; Set-StartProfileButtons
$q6b = ([string]$lblWProfileInfo.Text -ceq 'profil calcule')
Chk 'DQ4' ($q5 -and $q6 -and $q6b) "sans image : bouton de la courbe, bouton Ecrire actif, libelle d accueil de l onglet ($q5) ; calcul du profil en echec : bouton Ecrire actif ensuite, rien a refaire, libelle vide et non « en cours » ($q6) ; profil calcule : libelle du calcul garde ($q6b)"
$script:Calls.Clear(); $tabs.SelectedTab = $tabWr; $script:StartProfilePending = $true
Set-StartProfileButtons
$q7a = ((@($script:Calls) -join ' | ') -ceq 'page ecrire')
$script:Calls.Clear(); Invoke-StartDeferred
Chk 'DQ5' ($q7a -and (@($script:Calls) -join ' | ') -ceq 'profil image-factice.adf bouton=False | page ecrire') "page « Ecrire » affichee : remise a jour quand le bouton change d etat (bouton « ECRIRE LA DISQUETTE » de la page) : $q7a ; $(@($script:Calls) -join ' | ')"
$s600 = [System.IO.File]::ReadAllText((Get-JgMod '600'))
$iSh = $s600.IndexOf('$form.Add_Shown({', [System.StringComparison]::Ordinal); $iShEnd = $s600.IndexOf('})', $iSh, [System.StringComparison]::Ordinal)
$shown = $s600.Substring($iSh, $iShEnd - $iSh)
$q8a = ($shown.Contains('$script:LibStartPending = $true') -and $shown.Contains('$script:StartProfilePending = $true') -and $shown.Contains('Set-StartProfileButtons') -and -not $shown.Contains('Update-Library') -and -not $shown.Contains('Update-PrecompForImage'))
$q8b = $s600.Contains('if ($script:StartProfilePending -or $script:LibStartPending) { Invoke-StartDeferred }')
$s510 = [System.IO.File]::ReadAllText((Get-JgMod '510'))
$q8c = $s510.Contains('$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabL) { [void](Get-LibDat); if ($script:LibStartPending -and $script:UiReady) { Update-Library } } })')
Chk 'DQ6' ($q8a -and $q8b -and $q8c) "600 : gestionnaire Shown sans liste ni profil, etats poses et boutons grises ($q8a) ; minuteur principal ($q8b) ; 510 : liste au premier affichage de la page ($q8c)"
$a147 = Get-JgAst (Get-JgMod '147'); $a130 = Get-JgAst (Get-JgMod '130')
$wp = @($a147.FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Update-WrFormView' }, $false))[0].Extent.Text
$ul = @($a130.FindAll({ param($x) $x -is $tFn -and $x.Name -eq 'Update-Library' }, $false))[0].Extent.Text
$ulL = @($ul -split "`r?`n")
Chk 'DQ7' ($wp.Contains('-and -not $script:StartProfilePending)') -and $wp.Contains('Set-PrimaryEnabled $btnWrGo $ok') -and $ulL[2].Trim().StartsWith('$script:LibStartPending = $false') -and $v040['$script:LibStartPending'] -eq '$false' -and $v040['$script:StartProfilePending'] -eq '$false') "page « Ecrire » (Update-WrFormView, appelee par Update-WrPage) : bouton inactif pendant le calcul du profil ; Update-Library : liste faite, plus rien en attente (« $($ulL[2].Trim()) ») ; 040 : etats initiaux faux"

$nk = ''; if ($script:Fail) { $nk = ' ; non conformes : ' + (@($script:FailIds) -join ', ') }
"=== bilan logic-jugement-rc2 : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
