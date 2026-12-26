param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2, lot B de la restauration en copie de flux : B1 (zones de cellule decalee d une piste protegee), B3c / D8-b
# (cylindres non formates au-dela de la geometrie standard), B6 (pistes faibles groupees en fin de tete).
#  Z   Get-ScpCellZones (190) sur des tours fabriques (classes MFM 2 a 4 tirees a graine fixe, memes donnees a chaque tour,
#      bruit a graine par tour, cellule de 2 000 ns, pas de 25 ns) : sans zone, deux zones (-5 % et +5,5 %), zone de 2,5 %
#      non detectee, coeur et bords (hysteresis), zones sur 60 % du tour, zone absente d un tour sur cinq, cellule de
#      4 000 ns, tour trop court.
#  M   Test-ScpZoneMatch (190) : copie identique, zones aplaties, demi-decalage, +1,5 point meme lecteur, +1,2 point meme
#      lecteur et lecteurs croises, +1,6 point lecteurs croises, zone en plus, bruit triple dans les zones, bruit double
#      partout, 20 intervalles par tour hors classe a la cellule de la piste mais pas a la cellule locale
#      (Get-ScpZoneTrackOoc), erreurs en plus dans une zone, copie non mesurable.
#  R   vraie Complete-RestoreRead (300) sur un fichier SCP ecrit par le test : piste a zones dans ZoneKeys, pas dans
#      OverKeys (« hors norme » en 12.15 rc1), saine ; piste sans zone aux memes hors classe : OverKeys comme avant ; ligne
#      du journal ; vraie Set-RestoreRepRules (ZoneRef, ZoneSame, pas dans Ignore).
#  C   vraie Set-RepZoneVerdicts (170) sur la relecture d une copie (fichier SCP) : copie aux zones reproduites et aux
#      20 hors classe par tour dans une zone : saine (a surveiller sans la regle) ; copie aplatie : faible (saine sans la
#      regle) ; lignes du journal en francais et en anglais.
#  K   cloture de l etape 2 : vraie Get-RestoreKeepCyls (300) : cylindre d une piste a zones garde (ni critique ni hors
#      norme) ; lu dans la vraie Complete-RestoreRead.
#  J   cloture de l etape 2 : jitter juge hors des zones (Get-ScpZoneTrackJ, 190) : zones de 20 ms, bruit de 80 ns,
#      jitter de la piste au-dessus du seuil SAIN (120 ns) a cause des zones seulement : original sain, copie aux zones
#      reproduites saine (a surveiller sans la regle), Get-ScpZoneTrackJ jamais au-dessus du jitter mesure.
#  W   cloture de l etape 2 : vraie Invoke-WriteCheckAnalysis (170) avec Rep.ZoneRef, relecture d une copie en SCP :
#      copie reproduite hors des pistes faibles, saine au bilan ; copie aplatie dans Rep.Weak (bouchons : contenu,
#      empreinte, zones de la correction, fin du controle).
#  P   12.15 rc3 (P8) : vraies Invoke-WriteCheckAnalysis, Get-IpfZoneDiffs et Get-ContentRef (170) sur des fichiers SCP :
#      piste protegee d un IPF relue, comparee a la conversion de l image (gw convert fabrique) : zones concordantes, ecart
#      sous et au-dessus de ScpCzDiffCross, zone absente, relecture non mesurable (P6), piste non protegee, image qui n est pas un IPF, conversion absente ou
#      en echec, piste sans zone dans l image, piste absente de la relecture, passe suivante ; une ligne au plus, bilan
#      identique avec et sans la conversion.
#  V   vraie Finish-Restore (300) : verdict « avec reserve : protection reproduite, non verifiee », icone h1 ; sans zone :
#      verdict d avant ; vraie Write-RestoreReport : ligne « Zones », ligne « Fin de tete ».
#  U11 (etape 12r) : une tete presque muette, l autre bonne : refus ; aux bornes : lecture gardee
#  U   B3c / D8-b, vraie Complete-RestoreRead, lecture et mesures bouchonnees (Read-ScpFile, Get-TrackMetrics) : 160 pistes
#      saines et 4 sans signal aux cylindres 80 et 81 (non formatees, etape « ok », toujours dans CritKeys et ignorees au
#      controle) ; plus une critique au cylindre 40 ; sans signal au cylindre 10 (critique) ; cylindre 80 avec signal
#      (saine) ; garde de refus egale a celle de la 12.15 rc1 sur trois jeux ; variante avec zone instable ; U8 (cloture
#      de l etape 2) : sans signal au cylindre 79, dernier de la geometrie standard : critique, pas non formatee.
#  E   B6, vraie Get-RestoreEdgeGroup (300) : 76.1 a 79.1 faibles, tete 0 saine (un et deux lecteurs enregistres) ; 2
#      cylindres ; les deux tetes faibles ; groupe au cylindre 30 ; groupe a zones ; non formatees 80 et 81 non comptees ;
#      original de 40 cylindres ; branchement dans Complete-RestoreRead (journal, consigne de l attente, premiere lettre en
#      capitale) ; E8 (cloture de l etape 2) : pistes sans signal (NoSigKeys) jamais dans un groupe, aussi par la vraie
#      Complete-RestoreRead.
#  EW  (etape 4, reste 4 de l etape 2) consigne reellement posee par la vraie Enter-RestoreWait (300, son retire) au bout de
#      la vraie Complete-RestoreRead, pour le groupe de E6 : texte entier du libelle de l attente (un lecteur, deux
#      lecteurs enregistres, anglais), boutons sous le texte, etat d attente ; controles WinForms crees, jamais affiches.
#  D   duree : Get-ScpCellZones sur 164 pistes fabriquees (3 tours de 200 ms) en 10 s au plus.
#  S   textes : cles traduites, placeholders, ligne de la consigne de l attente (Enter-RestoreWait) sans les non formatees.
# Donnees fabriquees seulement (lecteurs « ALPHA » et « BETA ») ; bloc C# ScpStats de 030 copie tel quel ; aucun gw,
# aucune fenetre.
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
function Get-RzAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$cs = @((Get-RzAst (Join-Path $mods '030-csharp.ps1')).FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine($cs[0].Extent.Text)
$fAll = @{}
foreach ($fd in (Get-RzAst (Join-Path $mods '190-fn-qualite-alignement.ps1')).FindAll({ param($x) $x -is $tFn }, $false)) {
    $fAll[$fd.Name] = $fd
    if ($fd.Name -match '^(Read-Scp|Set-Scp|Get-Scp|Test-Scp|Find-Scp|Undo-Scp|Get-TrackMetrics$|Get-TrackScore$|Get-HealthLevel$)') { [void]$sb.AppendLine($fd.Extent.Text) }
}
$want = @(@('150-fn-pistes-densite.ps1', 'Get-TrackKeyOrder'), @('150-fn-pistes-densite.ps1', 'Sort-TrackKeys'), @('150-fn-pistes-densite.ps1', 'Format-TrackList'),
          @('230-fn-calib-courbe.ps1', 'Format-CylList'), @('170-fn-controle-ecriture.ps1', 'Test-SrcOverErr'), @('170-fn-controle-ecriture.ps1', 'Set-RepZoneVerdicts'), @('170-fn-controle-ecriture.ps1', 'Update-RepPartial'),
          @('300-fn-restauration.ps1', 'Complete-RestoreRead'), @('300-fn-restauration.ps1', 'Set-RestoreRepRules'), @('300-fn-restauration.ps1', 'Get-RestoreEdgeGroup'),
          @('300-fn-restauration.ps1', 'Finish-Restore'), @('300-fn-restauration.ps1', 'Write-RestoreReport'), @('270-fn-calib-complete.ps1', 'Format-CalDuration'), @('170-fn-controle-ecriture.ps1', 'Get-SlipNoRewrite'), @('300-fn-restauration.ps1', 'Enter-RestoreWait'),
          @('300-fn-restauration.ps1', 'Get-RestoreKeepCyls'), @('170-fn-controle-ecriture.ps1', 'Invoke-WriteCheckAnalysis'), @('170-fn-controle-ecriture.ps1', 'Test-RepFakeIndex'),
          @('170-fn-controle-ecriture.ps1', 'Set-CopyUnstable'), @('170-fn-controle-ecriture.ps1', 'Merge-RepRetries'), @('170-fn-controle-ecriture.ps1', 'Get-TargetStrictKeys'),
          @('170-fn-controle-ecriture.ps1', 'Test-RepIgnored'), @('170-fn-controle-ecriture.ps1', 'Get-RepUncompared'), @('300-fn-restauration.ps1', 'Get-RestoreNotComparedText'), @('300-fn-restauration.ps1', 'Get-RestoreNotCountedText'),   # 12.15 rc3
          @('170-fn-controle-ecriture.ps1', 'Get-IpfZoneDiffs'), @('170-fn-controle-ecriture.ps1', 'Get-ContentRef'), @('192-fn-marge-flux.ps1', 'Read-ScpTrackRevs'), @('192-fn-marge-flux.ps1', 'Get-ScpRevTable'),   # 12.15 rc3 (P8)
          @('300-fn-restauration.ps1', 'Get-RestoreRegularInfo'), @('300-fn-restauration.ps1', 'Get-RegularPrecText'),   # 12.15 rc3 : flux regularise
          @('300-fn-restauration.ps1', 'Get-RestoreFluxDetail'), @('300-fn-restauration.ps1', 'Get-RestoreWeakOrigin'))   # 12.15 rc2 (etape 4) : appelees par Finish-Restore
$srcFn = @{}
foreach ($pair in $want) {
    $fd = @((Get-RzAst (Join-Path $mods $pair[0])).FindAll({ param($x) $x -is $tFn -and $x.Name -eq $pair[1] }, $false))
    if ($fd.Count -ne 1) { throw "fonction $($pair[1]) introuvable dans $($pair[0])" }
    $srcFn[$pair[1]] = $fd[0].Extent.Text
    if ($pair[1] -ne 'Enter-RestoreWait') { [void]$sb.AppendLine($fd[0].Extent.Text) }
}
foreach ($st in (Get-RzAst (Join-Path $mods '040-etat-formats.ps1')).EndBlock.Statements) {
    if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and $st.Left.Extent.Text -match '^\$script:(Scp|RestoreStdCyls|RestoreEdge|HealthErrOk|NoSignal|ScoreAsymK|StabFallbackOk)') { [void]$sb.AppendLine($st.Extent.Text) }
}
$gen = Join-Path $here 'gen-restauration-zones.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$script:RLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:RLog.Add($text) }
. $gen
Remove-Item -LiteralPath $gen -Force
$script:JitterOk = 120.0; $script:JitterWatch = 250.0; $script:JitterStdOk = 120.0; $script:JitterStdWatch = 250.0; $script:ScpPostFail = $null
$script:DriveReg = $null
"logic-restauration-zones : PowerShell $($PSVersionTable.PSVersion)"

'--- A : constantes'
Chk 'A1' ([int]$script:ScpCzWin -eq 512 -and [double]$script:ScpCzCore -eq 0.03 -and [double]$script:ScpCzEdge -eq 0.015 -and [int]$script:ScpCzMinWin -eq 4 -and [double]$script:ScpCzOverlap -eq 0.5 -and [double]$script:ScpCzMaxShare -eq 0.5 -and [double]$script:ScpCzDiffSame -eq 0.01 -and [double]$script:ScpCzDiffCross -eq 0.015 -and [double]$script:ScpCzDispK -eq 1.5 -and [int]$script:RestoreStdCyls -eq 80 -and [int]$script:RestoreEdgeMin -eq 3 -and [int]$script:RestoreEdgeSpan -eq 10) 'ScpCz* (512, 3 %, 1,5 %, 4, 50 %, 50 %, 1 et 1,5 point, x1,5), RestoreStdCyls 80, RestoreEdgeMin 3, RestoreEdgeSpan 10'

# ---------------------------------------------------------------- tours fabriques
# Classes 2 a 4 tirees par System.Random a graine fixe ($data : memes donnees a chaque tour d une piste), bruit
# approximativement gaussien (somme de trois tirages uniformes, ecart-type $noise) a graine par tour, intervalles arrondis au
# pas de 25 ns d un SCP. $zones : @(debut ms, fin ms, facteur de cellule[, bruit dans la zone]) ; $inj : @(debut ms, fin ms,
# nombre, valeur) : intervalles remplaces, a intervalles reguliers dans la fenetre
function New-CzRev([int]$data, [int]$seed, $zones = @(), [double]$noise = 50, [double]$ms = 120, [double]$cell = 2000, $inj = $null) {
    $rc = [System.Random]::new($data); $rn = [System.Random]::new($seed)
    $out = [System.Collections.Generic.List[int]]::new(40000)
    $t = 0.0; $end = $ms * 1e6; $zl = @($zones)
    while ($t -lt $end) {
        $k = $rc.Next(2, 5); $tm = $t / 1e6; $fac = 1.0; $nz = $noise
        foreach ($z in $zl) { if ($tm -ge $z[0] -and $tm -lt $z[1]) { $fac = [double]$z[2]; if (@($z).Count -gt 3) { $nz = [double]$z[3] } } }
        $v = $k * $cell * $fac + 2 * $nz * ($rn.NextDouble() + $rn.NextDouble() + $rn.NextDouble() - 1.5)
        $iv = [int]([math]::Round($v / 25) * 25)
        $out.Add($iv); $t += $iv
    }
    $f = $out.ToArray()
    if ($null -ne $inj) {
        $t = 0.0; $i0 = -1; $i1 = -1
        for ($i = 0; $i -lt $f.Length; $i++) { $tm = $t / 1e6; if ($i0 -lt 0 -and $tm -ge $inj[0]) { $i0 = $i }; if ($tm -lt $inj[1]) { $i1 = $i }; $t += $f[$i] }
        $step = [int][math]::Floor(($i1 - $i0) / ([int]$inj[2] + 1))
        for ($j = 1; $j -le [int]$inj[2]; $j++) { $f[$i0 + $j * $step] = [int]$inj[3] }
    }
    return , $f
}
function New-CzTrack([int]$data, [int]$seed0, [int]$nrev, $zones = @(), [double]$noise = 50, [double]$ms = 120, [double]$cell = 2000, $inj = $null) {
    $l = New-Object 'System.Collections.Generic.List[int[]]'
    for ($r = 0; $r -lt $nrev; $r++) { $l.Add((New-CzRev $data ($seed0 + $r) $zones $noise $ms $cell $inj)) }
    return , $l
}
function Get-CzCells($l) { return @(foreach ($f in $l) { [double]([ScpStats]::Analyze($f, 0).Cell) }) }
function Get-Cz($l) { return (Get-ScpCellZones $l (Get-CzCells $l)) }
function Format-CzZones($cz) {
    if (-not $cz.Ok) { return 'Ok faux' }
    return ((@($cz.Zones | ForEach-Object { '{0:0.0}-{1:0.0} ms {2:+0.00;-0.00} %' -f $_.T0, $_.T1, (100 * $_.Off) })) -join ' ; ')
}
$zA = @(40.0, 55.0, 0.95); $zB = @(65.0, 80.0, 1.055)

'--- Z : detection (Get-ScpCellZones)'
$plain = New-CzTrack 11 100 3
$cz1 = Get-Cz $plain
Chk 'Z1' ($cz1.Ok -and @($cz1.Zones).Count -eq 0 -and @($cz1.PerRev).Count -eq 1) "piste sans zone : Ok $($cz1.Ok), zones $(@($cz1.Zones).Count) (0), tours balayes $(@($cz1.PerRev).Count) (1 : tour 0 seul)"
$orig = New-CzTrack 11 100 4 @($zA, $zB)
$cz2 = Get-Cz $orig
$z2 = @($cz2.Zones)
# Decalages rapportes a la cellule de la piste (elle-meme tiree par les zones : environ 0,6 point ici), d ou 0,8 point de marge
$ok2 = ($cz2.Ok -and $z2.Count -eq 2 -and [math]::Abs($z2[0].Off + 0.05) -le 0.008 -and [math]::Abs($z2[1].Off - 0.055) -le 0.008 -and $z2[0].T0 -ge 36 -and $z2[0].T1 -le 59 -and $z2[1].T0 -ge 61 -and $z2[1].T1 -le 84 -and [double]$z2[0].Ooc -le 1 -and [double]$z2[1].Ooc -le 1)
Chk 'Z2' $ok2 "deux zones (-5 % de 40 a 55 ms, +5,5 % de 65 a 80 ms, 4 tours) : $(Format-CzZones $cz2) (decalages a 0,8 point pres, la cellule de la piste etant tiree par les zones)"
$cz3 = Get-Cz (New-CzTrack 11 100 3 @(, @(40.0, 55.0, 0.975)))
Chk 'Z3' ($cz3.Ok -and @($cz3.Zones).Count -eq 0) "zone de -2,5 % (sous le seuil de 3 %) : non detectee ($(@($cz3.Zones).Count) zone)"
$cz4 = Get-Cz (New-CzTrack 11 100 3 @(@(34.0, 40.0, 0.975), @(40.0, 55.0, 0.955), @(55.0, 61.0, 0.975)))
$cz4b = Get-Cz (New-CzTrack 11 100 3 @(, @(40.0, 55.0, 0.955)))
$z4 = @($cz4.Zones); $z4b = @($cz4b.Zones)
Chk 'Z4' ($cz4.Ok -and $z4.Count -eq 1 -and $z4b.Count -eq 1 -and $z4[0].T0 -lt 38 -and $z4[0].T1 -gt 57 -and $z4b[0].T0 -gt 38 -and $z4b[0].T1 -lt 57 -and [double]$z4[0].Off -lt -0.03 -and [double]$z4[0].Off -gt [double]$z4b[0].Off) "coeur de -4,5 % (40 a 55 ms) entoure de -2,5 % (34 a 40 et 55 a 61 ms, sous le seuil du coeur) : zone etendue aux bords $(Format-CzZones $cz4) ; coeur seul $(Format-CzZones $cz4b)"
$cz5 = Get-Cz (New-CzTrack 11 100 3 @(@(10.0, 46.0, 0.95), @(60.0, 96.0, 1.055)))
Chk 'Z5' (-not $cz5.Ok -and @($cz5.Zones).Count -eq 0) "zones sur 60 % du tour (-5 % de 10 a 46 ms, +5,5 % de 60 a 96 ms) : Ok $($cz5.Ok) (faux : pas des zones d une piste ordinaire)"
$l6 = New-Object 'System.Collections.Generic.List[int[]]'
for ($r = 0; $r -lt 4; $r++) { $l6.Add((New-CzRev 11 (100 + $r) @(, $zA))) }
$l6.Add((New-CzRev 11 104))
$cz6 = Get-Cz $l6
Chk 'Z6' ($cz6.Ok -and @($cz6.Zones).Count -eq 0 -and @(@($cz6.PerRev)[0]).Count -eq 1 -and @(@($cz6.PerRev)[4]).Count -eq 0) "zone presente dans 4 tours sur 5 : non reproductible ($(@($cz6.Zones).Count) zone ; zones par tour $(@($cz6.PerRev | ForEach-Object { @($_).Count }) -join '/'))"
$cz7 = Get-ScpCellZones (New-CzTrack 11 100 3 @() 50 120 4000)
Chk 'Z7' (-not $cz7.Ok) "cellule de 4 000 ns (cellule mesuree ici, hors de 1 700 a 2 300 ns) : Ok $($cz7.Ok) (faux)"
$cz8 = Get-Cz (New-CzTrack 11 100 3 @(, @(3.0, 6.0, 0.95)) 50 8)
Chk 'Z8' ($cz8.Ok -and @($cz8.Zones).Count -eq 0) "tour de 8 ms (moins de 4 fenetres dans la zone de 3 a 6 ms) : aucune zone ($(@($cz8.Zones).Count))"
$save = $script:ScpCzWin; $script:ScpCzWin = $null
$cz9 = Get-Cz $orig
$script:ScpCzWin = $save
Chk 'Z9' (-not $cz9.Ok -and @($cz9.Zones).Count -eq 0) 'sans la constante ScpCzWin (fonction chargee sans 040) : aucune zone'

'--- M : comparaison de la copie (Test-ScpZoneMatch)'
$ref = $cz2
function Test-CzCopy($zones, [bool]$same, [double]$noise = 50, $inj = $null) { $c = Get-Cz (New-CzTrack 11 200 3 $zones $noise 120 2000 $inj); return @{ Cz = $c; V = (Test-ScpZoneMatch $ref $c $same) } }
function Format-CzWhy($v) { return "Ok $($v.Ok), ecart $('{0:0.00}' -f $v.MaxDiff) point(s), $(if (@($v.Why).Count) { @($v.Why) -join ' ; ' } else { 'aucun motif' })" }
$m1 = Test-CzCopy @($zA, $zB) $true
Chk 'M1' ($m1.V.Ok -and [double]$m1.V.MaxDiff -lt 0.3) "copie identique (autre bruit, 3 tours) : $(Format-CzWhy $m1.V)"
$m2 = Test-CzCopy @() $true
Chk 'M2' (-not $m2.V.Ok -and @($m2.V.Why).Count -eq 2 -and (@($m2.V.Why) -join '|').StartsWith('zone absente de ')) "zones aplaties : $(Format-CzWhy $m2.V)"
$m3 = Test-CzCopy @(@(40.0, 55.0, 0.975), @(65.0, 80.0, 1.0275)) $true
Chk 'M3' (-not $m3.V.Ok) "decalages reduits de moitie : $(Format-CzWhy $m3.V)"
$m4 = Test-CzCopy @(@(40.0, 55.0, 0.935), @(65.0, 80.0, 1.07)) $true
Chk 'M4' (-not $m4.V.Ok -and (@($m4.V.Why) -join '|').Contains('vitesse de la zone de ') -and [double]$m4.V.MaxDiff -gt 1.2) "+1,5 point, meme lecteur : $(Format-CzWhy $m4.V)"
$m5c = Test-ScpZoneMatch $ref (Get-Cz (New-CzTrack 11 200 3 @(@(40.0, 55.0, 0.938), @(65.0, 80.0, 1.067)))) $false
$m5s = Test-ScpZoneMatch $ref (Get-Cz (New-CzTrack 11 200 3 @(@(40.0, 55.0, 0.938), @(65.0, 80.0, 1.067)))) $true
Chk 'M5' ($m5c.Ok -and -not $m5s.Ok -and [double]$m5c.MaxDiff -gt 1.0 -and [double]$m5c.MaxDiff -lt 1.4) "+1,2 point : lecteurs croises $(Format-CzWhy $m5c) ; meme lecteur $(Format-CzWhy $m5s)"
$m6 = Test-CzCopy @(@(40.0, 55.0, 0.934), @(65.0, 80.0, 1.071)) $false
Chk 'M6' (-not $m6.V.Ok -and [double]$m6.V.MaxDiff -gt 1.5) "+1,6 point, lecteurs croises : $(Format-CzWhy $m6.V)"
$m7 = Test-CzCopy @($zA, $zB, @(15.0, 30.0, 1.05)) $true
Chk 'M7' (-not $m7.V.Ok -and (@($m7.V.Why) -join '|').Contains('zone en plus de')) "zone en plus (15 a 30 ms) : $(Format-CzWhy $m7.V)"
$m8 = Test-CzCopy @(@(40.0, 55.0, 0.95, 150.0), @(65.0, 80.0, 1.055, 150.0)) $true
Chk 'M8' (-not $m8.V.Ok -and (@($m8.V.Why) -join '|').Contains('plus irrégulière')) "bruit triple dans les zones seulement : $(Format-CzWhy $m8.V)"
$m9 = Test-CzCopy @(@(40.0, 55.0, 0.95, 100.0), @(65.0, 80.0, 1.055, 100.0)) $true 100
Chk 'M9' ($m9.V.Ok) "bruit double partout (le reste de la piste suit les regles ordinaires) : $(Format-CzWhy $m9.V)"
$inj20 = @(66.0, 79.0, 20, 4800)
# L original porte les memes intervalles (copie fidele d une piste dont la zone a ces intervalles)
$refI = Get-Cz (New-CzTrack 11 100 4 @($zA, $zB) 50 120 2000 $inj20)
$czI = Get-Cz (New-CzTrack 11 200 3 @($zA, $zB) 50 120 2000 $inj20)
$m10 = @{ Cz = $czI; V = (Test-ScpZoneMatch $refI $czI $true) }
$mm10 = @{ Ooc = 20.0 }
$oz10 = Get-ScpZoneTrackOoc $mm10 $m10.Cz
$oT10 = ((@($m10.Cz.Zones) | ForEach-Object { [double]$_.OocT }) | Measure-Object -Sum).Sum
Chk 'M10' ($m10.V.Ok -and $oT10 -ge 19 -and $oz10 -le 1.0) "20 intervalles de 4 800 ns par tour dans la zone +5,5 % (hors classe a la cellule de la piste, pas a la cellule locale) : $(Format-CzWhy $m10.V) ; hors classe des zones a la cellule de la piste $oT10, hors classe juges (piste a 20 par tour) $oz10"
$czI2 = Get-Cz (New-CzTrack 11 200 3 @($zA, $zB) 50 120 2000 @(66.0, 79.0, 10, 5400))
$m11 = @{ Cz = $czI2; V = (Test-ScpZoneMatch $ref $czI2 $true) }
Chk 'M11' (-not $m11.V.Ok -and (@($m11.V.Why) -join '|').Contains('erreurs en plus dans la zone')) "10 intervalles de 5 400 ns par tour (hors classe aussi a la cellule locale) : $(Format-CzWhy $m11.V)"
$m12 = Test-ScpZoneMatch $ref $null $true
$m12b = Test-ScpZoneMatch $ref $cz7 $true
Chk 'M12' (-not $m12.Ok -and -not $m12b.Ok -and (@($m12.Why) -join '') -ceq 'zones non mesurables sur la copie') "copie non mesurable (absente, cellule hors double densite) : $(Format-CzWhy $m12) ; $(Format-CzWhy $m12b)"
$mm0 = @{ Ooc = 3.0 }
Chk 'M13' ((Get-ScpZoneTrackOoc $mm0 $cz1) -eq 3.0 -and (Get-ScpZoneTrackOoc $mm0 $null) -eq 3.0) 'Get-ScpZoneTrackOoc : piste sans zone ou sans mesure, Ooc de la piste'

# ---------------------------------------------------------------- fichiers SCP
function Write-RzScp([string]$path, $tracks, [int]$revs) {
    # SCP minimal (comme logic-qualite-raccord) : index reel (drapeau 1), mots de 16 bits, poids fort d abord
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 0x53; $hd[1] = 0x43; $hd[2] = 0x50; $hd[5] = [byte]$revs; $hd[8] = 1
    $bw.Write($hd)
    $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $offs[[int]$tn] = [int]$ms.Position
        $list = $tracks[$tn]
        $bw.Write([byte[]]@(0x54, 0x52, 0x4B, [byte]$tn))
        [int]$doff = 4 + 12 * $revs
        for ($r = 0; $r -lt $revs; $r++) {
            $f = [int[]]$list[$r]; $t = [long]0; foreach ($v in $f) { $t += $v }
            $bw.Write([uint32]($t / 25)); $bw.Write([uint32]$f.Length); $bw.Write([uint32]$doff)
            $doff += 2 * $f.Length
        }
        for ($r = 0; $r -lt $revs; $r++) {
            $f = [int[]]$list[$r]; $b = New-Object 'byte[]' (2 * $f.Length)
            for ($i = 0; $i -lt $f.Length; $i++) { $v = [int]($f[$i] / 25); $b[2 * $i] = [byte]($v -shr 8); $b[2 * $i + 1] = [byte]($v -band 255) }
            $bw.Write($b)
        }
    }
    $bw.Flush(); $d = $ms.ToArray(); $bw.Dispose()
    foreach ($slot in @($offs.Keys)) { [array]::Copy([BitConverter]::GetBytes([uint32]$offs[$slot]), 0, $d, 16 + 4 * $slot, 4) }
    [System.IO.File]::WriteAllBytes($path, $d)
}
$script:RsCalls = New-Object System.Collections.Generic.List[string]
$script:WaitExtra = New-Object System.Collections.Generic.List[string]
function Set-RsStep([int]$i, [string]$st, [string]$d = '') { $script:RsCalls.Add("step $i $st|$d") }
function Fail-Restore([int]$i, [string]$msg) { $script:RsCalls.Add("fail $i $msg") }
function Enter-RestoreWait([string]$extra) { $script:RsCalls.Add('wait'); $script:WaitExtra.Add($extra) }
function Test-ScpHighDensity([string]$path) { return $false }

'--- R : lecture de l original (vraie Complete-RestoreRead, fichier SCP)'
$fO = Join-Path $here 'zones-original.scp'
# Tours de 200 ms, zones de 18 ms : jitter de la piste sous le seuil SAIN de 120 ns (zones a -5 % et +5,5 % comprises)
$zA2 = @(70.0, 88.0, 0.95); $zB2 = @(107.0, 125.0, 1.055); $inj2 = @(108.0, 124.0, 20, 4800)
$oZ = New-CzTrack 11 100 3 @($zA2, $zB2) 50 200 2000 $inj2
$oP = New-CzTrack 12 110 3 @() 50 200 2000 @(30.0, 170.0, 20, 4800)
$oS = New-CzTrack 13 120 3 @() 50 200
Write-RzScp $fO @{ 0 = $oZ; 1 = $oP; 2 = $oS } 3
function Invoke-RzRead([string]$path) {
    $script:RsCalls.Clear(); $script:WaitExtra.Clear(); $script:RLog.Clear(); $script:GwCapture = $null
    $script:Restore = @{ Orig = $path; Mode = 'flux'; FakeIndex = $false; Choice = 'flux'; Drive = 'ALPHA'; FluxWhy = '' }
    Complete-RestoreRead
    return $script:Restore
}
$rR = Invoke-RzRead $fO
$rd = $rR.Read
$lz = @($script:RLog | Where-Object { $_.StartsWith('Restauration : 1 piste(s) à zones de vitesse décalée') })
$iSum = [array]::IndexOf([string[]]@($script:RLog), [string](@($script:RLog | Where-Object { $_.StartsWith("Restauration : flux de l'original") })[0]))
$iZ = if ($lz.Count) { [array]::IndexOf([string[]]@($script:RLog), [string]$lz[0]) } else { -1 }
Chk 'R1' ($rd -and $rd.ZoneKeys.ContainsKey('0.0') -and $rd.ZoneKeys.Count -eq 1 -and -not $rd.OverKeys.ContainsKey('0.0') -and [int]$rd.Lv['0.0'] -eq 0 -and $rd.ZoneDrive -ceq 'ALPHA') "piste 0.0 (deux zones, 20 hors classe par tour dans la zone +5,5 %) : ZoneKeys « $(@($rd.ZoneKeys.Keys) -join ',') » (0.0), hors norme $($rd.OverKeys.ContainsKey('0.0')) (faux ; vrai en 12.15 rc1), niveau $($rd.Lv['0.0']) (0), lecteur $($rd.ZoneDrive)"
Chk 'R2' ($rd.OverKeys.ContainsKey('0.1') -and -not $rd.ZoneKeys.ContainsKey('0.1') -and -not $rd.ZoneKeys.ContainsKey('1.0') -and "$($rd.Tracks)/$($rd.Sane)/$($rd.Watch)/$($rd.Crit)" -ceq '3/2/1/0') "piste 0.1 (sans zone, memes 20 hors classe) : hors norme comme avant ($($rd.OverKeys.ContainsKey('0.1'))) ; bilan $($rd.Tracks)/$($rd.Sane)/$($rd.Watch)/$($rd.Crit) (3/2/1/0 : 0.1 a surveiller)"
Chk 'R3' ($lz.Count -eq 1 -and $iZ -gt $iSum -and $iSum -ge 0 -and [string]$lz[0] -ceq "Restauration : 1 piste(s) à zones de vitesse décalée sur l'original (0.0) : protection contre la copie probable. Ces zones seront comparées à celles de la copie ; leurs écarts de vitesse ne sont pas comptés comme erreurs.") "ligne du journal apres le bilan ($iZ > $iSum) : « $(if ($lz.Count) { $lz[0] }) »"
# 12.15 rc3 (etape 11) : calcul des zones en echec (erreur, puis calcul sans resultat) sur la piste a zones : la lecture va au
# bout, la piste est dans ZoneFail (recopiee telle quelle par le flux regularise, 140) et le journal le dit ; rien quand le
# calcul reussit (premiere lecture ci-dessus)
$realCz = ${function:Get-ScpCellZones}; $e5r = @()
if ($null -eq $rd.ZoneFail -or $rd.ZoneFail.Count -ne 0 -or @($script:RLog | Where-Object { $_ -like '*recherche de zones*' }).Count -ne 0) { $e5r += 'calcul reussi : ZoneFail ou ligne' }
foreach ($md in 'erreur', 'sans resultat') {
    $script:CzMode = $md; $script:CzCall = 0
    Set-Item -Path function:Get-ScpCellZones -Value { param($revs, $cells = $null)
        $script:CzCall++
        if ($script:CzCall -eq 1) { if ($script:CzMode -ceq 'erreur') { throw 'echec fabrique' }; return @{ Ok = $false; Zones = @(); PerRev = @() } }
        return @{ Ok = $true; Zones = @(); PerRev = @() } }
    $x = Invoke-RzRead $fO; $lf = @($script:RLog | Where-Object { $_ -ceq "Restauration : sur 1 piste(s) (0.0), la recherche de zones de vitesse décalée n'a pas pu être faite : si l'original en a, elles ne seront pas comparées à celles de la copie. Le flux de ces pistes n'est jamais régularisé." })
    if (-not $x.Read -or (@($x.Read.ZoneFail.Keys) -join ',') -cne '0.0' -or $x.Read.ZoneKeys.Count -ne 0 -or $lf.Count -ne 1 -or $script:CzCall -ne 3) { $e5r += "$md : ZoneFail $(@($x.Read.ZoneFail.Keys) -join ','), $($lf.Count) ligne(s), $($script:CzCall) appels" }
}
Set-Item -Path function:Get-ScpCellZones -Value $realCz
# Troisieme cas : fichier de l original non relu pour les zones (ouvert sans partage apres la lecture des mesures) : toutes
# les pistes non critiques dans ZoneFail, une seule ligne
$realRd = ${function:Read-ScpFile}; $script:RzReal = $realRd; $script:RzLock = $null
Set-Item -Path function:Read-ScpFile -Value { param([string]$path, [switch]$Finger, [switch]$NoIndexZone, [switch]$IdxJoin)
    $o = & $script:RzReal $path -Finger:$Finger -NoIndexZone:$NoIndexZone -IdxJoin:$IdxJoin
    if (-not $script:RzLock) { $script:RzLock = [System.IO.File]::Open($path, 'Open', 'Read', 'None') }
    return $o }
try { $x = Invoke-RzRead $fO } finally { if ($script:RzLock) { $script:RzLock.Dispose() }; Set-Item -Path function:Read-ScpFile -Value $realRd }
$lf = @($script:RLog | Where-Object { $_ -like 'Restauration : sur 3 piste(s) (0.0, 0.1, 1.0), la recherche de zones*' })
if (-not $x.Read -or (@($x.Read.ZoneFail.Keys | Sort-Object) -join ',') -cne '0.0,0.1,1.0' -or $x.Read.ZoneKeys.Count -ne 0 -or $lf.Count -ne 1) { $e5r += "fichier non relu : ZoneFail $(@($x.Read.ZoneFail.Keys | Sort-Object) -join ','), $($lf.Count) ligne(s)" }
$rR = Invoke-RzRead $fO; $rd = $rR.Read
Chk 'R5' ($e5r.Count -eq 0 -and $rd.ZoneKeys.ContainsKey('0.0')) "calcul des zones en echec sur la piste 0.0 (erreur, sans resultat) : piste dans ZoneFail et ligne au journal, autres pistes jugees ; fichier non relu : les trois pistes ; calcul reussi : ni l un ni l autre ; ecarts : $(if ($e5r.Count) { $e5r -join ' ; ' } else { 'aucun' })"
$script:Rep = @{}
Set-RestoreRepRules
Chk 'R4' ($script:Rep.ZoneRef -and $script:Rep.ZoneRef.ContainsKey('0.0') -and $script:Rep.ZoneSame -eq $true -and -not ($script:Rep.Ignore -and $script:Rep.Ignore.ContainsKey('0.0')) -and $script:Rep.Ignore.ContainsKey('0.1')) "vraie Set-RestoreRepRules : ZoneRef 0.0, ZoneSame $($script:Rep.ZoneSame), 0.0 ni ignoree ni hors norme, 0.1 ignoree (hors norme)"
$refR = $rd.ZoneKeys['0.0']
$absR = @(foreach ($z in @($refR.Zones)) { "zone absente de $([math]::Round([double]$z.T0)) à $([math]::Round([double]$z.T1)) ms" }) -join ' ; '
$absE = @(foreach ($z in @($refR.Zones)) { "zone from $([math]::Round([double]$z.T0)) to $([math]::Round([double]$z.T1)) ms missing" }) -join '; '

'--- C : controle de la copie (vraie Set-RepZoneVerdicts)'
function Invoke-RzCheck($copyTrack, [string]$lang = 'fr', $oocRef = $null) {
    $fc = Join-Path $here 'zones-copie.scp'
    Write-RzScp $fc @{ 0 = $copyTrack } 3
    $tr = Read-ScpFile $fc
    $m = Get-TrackMetrics $tr[0]
    $lv0 = $m.Level
    $rep = @{ ZoneRef = @{ '0.0' = $refR }; ZoneSame = $true; ZoneRes = @{}; State = @{ '0.0' = $m }; Scps = @($fc); ZoneOocRef = $oocRef }
    $script:RLog.Clear(); $script:Lang = $lang
    Set-RepZoneVerdicts $rep @('0.0') $tr
    $script:Lang = 'fr'
    Remove-Item -LiteralPath $fc -Force
    return @{ Lv0 = $lv0; Lv = $m.Level; Res = $rep.ZoneRes['0.0']; Log = @($script:RLog); Ooc = $m.Ooc; CzOoc = $m.CzOoc; Skip = [bool]$m.AllSkip }
}
$cG = Invoke-RzCheck (New-CzTrack 11 300 3 @($zA2, $zB2) 50 200 2000 $inj2)
Chk 'C1' ($cG.Res.Ok -and $cG.Lv -eq 0 -and $cG.Lv0 -ge 1 -and $cG.Log.Count -eq 1 -and ([string]$cG.Log[0]).StartsWith("Contrôle après écriture : piste 0.0 : zones de vitesse décalée de l'original reproduites (écart de 0,") -and ([string]$cG.Log[0]).EndsWith(' point(s) au plus).')) "copie aux zones reproduites, 20 hors classe par tour dans la zone : niveau $($cG.Lv) (0 ; $($cG.Lv0) sans la regle, hors classe $('{0:0.0}' -f $cG.Ooc)) ; « $(if ($cG.Log.Count) { $cG.Log[0] }) »"
$cF = Invoke-RzCheck (New-CzTrack 11 300 3 @() 50 200)
Chk 'C2' (@($refR.Zones).Count -eq 2 -and -not $cF.Res.Ok -and $cF.Lv -ge 1 -and $cF.Lv0 -eq 0 -and $cF.Log.Count -eq 1 -and [string]$cF.Log[0] -ceq "Contrôle après écriture : piste 0.0 : zones de vitesse décalée de l'original non reproduites : $absR.") "copie aplatie (copie secteur) : niveau $($cF.Lv) (au moins 1 ; $($cF.Lv0) sans la regle) ; « $(if ($cF.Log.Count) { $cF.Log[0] }) »"
$cE = Invoke-RzCheck (New-CzTrack 11 300 3 @() 50 200) 'en'
Chk 'C3' ($cE.Log.Count -eq 1 -and [string]$cE.Log[0] -ceq "Post-write check: track 0.0: shifted-speed zones of the original not reproduced: $absE.") "anglais : « $(if ($cE.Log.Count) { $cE.Log[0] }) »"
$rep0 = @{ State = @{ '0.0' = @{ Level = 1 } }; Scps = @() }
Set-RepZoneVerdicts $rep0 @('0.0') @{}
# 12.15 rc3 : ecart de tous les intervalles non montre pour une piste a zones, reproduites ou non (Get-AllDevCells, 190)
Chk 'C4b' ($cG.Skip -and $cF.Skip -and -not $rep0.State['0.0'].ContainsKey('AllSkip')) "piste a zones reproduites : $($cG.Skip) ; non reproduites : $($cF.Skip) ; sans ZoneRef : pas de marque"
# Passe de reecriture interrompue par gw (vraie Update-RepPartial) : piste a zones remesuree : marque gardee ; sans ZoneRef : aucune
$fPa = Join-Path $here 'zones-partielle.scp'; Write-RzScp $fPa @{ 0 = (New-CzTrack 11 300 3 @($zA2, $zB2) 50 200) } 3
$sk = @(foreach ($zr in $refR, $null) {
    $script:EraseLog = $null; $script:Rep = @{ Round = 1; Scps = @($fPa); Weak = @('0.0'); State = @{ '0.0' = @{ Level = 1; Content = '' } }; Rewrites = @{}; ZoneRef = $(if ($zr) { @{ '0.0' = $zr } } else { $null }) }
    Update-RepPartial; "$([int]$script:Rep.Rewrites['0.0'])/$([bool]$script:Rep.State['0.0'].AllSkip)" })
Remove-Item -LiteralPath $fPa -Force; $script:Rep = $null
Chk 'C4c' (($sk -join ' ') -ceq '1/True 1/False') "passe interrompue, piste remesuree : avec puis sans zones de l original : $($sk -join ' ; ')"
Chk 'C4' ($rep0.State['0.0'].Level -eq 1 -and -not $rep0.ContainsKey('ZoneRes')) 'sans ZoneRef (ecriture d image, restauration sans zone) : rien ne change'
# Cloture de l etape 4 : copie fidele (zones reproduites) avec 3 intervalles hors classe par tour hors des zones (5 000 ns a
# la cellule de 2 000 ns), au-dessus de HealthErrOk (2) : a surveiller sans reference ; saine quand l original, lu par le
# meme lecteur, en avait autant (Rep.ZoneOocRef, ScpCzOocTol) ; a surveiller quand l original en avait plus de
# ScpCzOocTol de moins
# hors classe a des places differentes a chaque tour (sinon reproductibles, donc deja ecartes)
function New-CzTrackX {
    $l = New-Object 'System.Collections.Generic.List[int[]]'
    for ($r = 0; $r -lt 3; $r++) { $l.Add((New-CzRev 11 (300 + $r) @($zA2, $zB2) 50 200 2000 @((20.0 + 7 * $r), (60.0 + 7 * $r), 3, 5000))) }
    return , $l
}
$c5n = Invoke-RzCheck (New-CzTrackX)
$c5o = Invoke-RzCheck (New-CzTrackX) 'fr' @{ '0.0' = 3.0 }
$c5l = Invoke-RzCheck (New-CzTrackX) 'fr' @{ '0.0' = 1.0 }
Chk 'C5' ($c5n.Res.Ok -and $c5n.Lv -ge 1 -and $c5o.Res.Ok -and $c5o.Lv -eq 0 -and $c5l.Lv -ge 1 -and [double]$c5n.CzOoc -gt 2 -and [double]$script:ScpCzOocTol -eq 1.0) "copie fidele a $('{0:0.00}' -f [double]$c5n.CzOoc) hors classe locaux par tour : niveau $($c5n.Lv) sans reference (au moins 1), $($c5o.Lv) quand l original en avait 3 (0), $($c5l.Lv) quand il en avait 1 (au moins 1) ; ScpCzOocTol $($script:ScpCzOocTol)"

'--- K : cylindres jamais reecrits sur une disquette identique a l original (vraie Get-RestoreKeepCyls)'
$script:Restore = @{ Mode = 'flux'; Read = @{ CritKeys = @{}; WeakKeys = @{}; UnstKeys = @{}; OverKeys = @{ '3.0' = $true }; ZoneKeys = @{ '5.1' = @{} } } }
$k1 = @(Get-RestoreKeepCyls)
$script:Restore = @{ Mode = 'flux'; Read = @{ CritKeys = @{}; WeakKeys = @{}; UnstKeys = @{}; OverKeys = @{ '3.0' = $true } } }
$k1b = @(Get-RestoreKeepCyls)
Chk 'K1' (($k1 -join ',') -ceq '3,5' -and ($k1b -join ',') -ceq '3') "piste a zones 5.1 (ni critique ni hors norme) : cylindres gardes $($k1 -join ',') (3,5) ; lecture sans ZoneKeys (memoire d avant) : $($k1b -join ',') (3)"

'--- J : jitter juge hors des zones (Get-ScpZoneTrackJ)'
# Zones de 20 ms a -5 % et +5,5 %, bruit de 80 ns partout : les intervalles des zones, a 5 % de la cellule de la piste,
# portent le jitter de la piste au-dessus du seuil SAIN de 120 ns ; hors des zones et dans chaque zone a sa cellule
# locale, il reste sous ce seuil
$zA3 = @(70.0, 90.0, 0.95); $zB3 = @(107.0, 127.0, 1.055)
$fJ = Join-Path $here 'zones-jitter.scp'
$oJ = New-CzTrack 31 500 3 @($zA3, $zB3) 80 200
$oJs = New-CzTrack 32 510 3 @() 80 200
Write-RzScp $fJ @{ 0 = $oJ; 2 = $oJs } 3
$mJ = Get-TrackMetrics (Read-ScpFile $fJ)[0]
$rJ = Invoke-RzRead $fJ
$czJ = $rJ.Read.ZoneKeys['0.0']
$jJ = if ($czJ) { Get-ScpZoneTrackJ $mJ $czJ } else { [double]::NaN }
Chk 'J1' ([double]$mJ.J -gt 120 -and [int]$mJ.Level -ge 1 -and $null -ne $czJ -and [int]$rJ.Read.Lv['0.0'] -eq 0 -and $jJ -lt 120 -and $jJ -le [double]$mJ.J -and -not $rJ.Read.CritKeys.ContainsKey('0.0') -and -not $rJ.Read.OverKeys.ContainsKey('0.0')) "original : jitter de la piste $('{0:0.0}' -f [double]$mJ.J) ns (niveau $($mJ.Level) sans la regle), jitter juge $('{0:0.0}' -f $jJ) ns ; zones trouvees $($null -ne $czJ), niveau $($rJ.Read.Lv['0.0']) (0)"
$kJ = @(Get-RestoreKeepCyls)
Chk 'K2' (($kJ -join ',') -ceq '0') "vraie Complete-RestoreRead puis Get-RestoreKeepCyls : cylindre de la piste a zones garde ($($kJ -join ',')), la piste n etant ni critique ni hors norme"
$mm14 = @{ J = 90.0; Cell = 2000.0 }
$j14 = Get-ScpZoneTrackJ $mm14 $czJ
Chk 'J2' ((Get-ScpZoneTrackJ $mm14 $null) -eq 90.0 -and (Get-ScpZoneTrackJ $mm14 $cz1) -eq 90.0 -and $j14 -le 90.0 -and (Get-ScpZoneTrackJ @{ J = 90.0; Cell = 0.0 } $czJ) -eq 90.0) "sans zone, sans mesure ou sans cellule : jitter mesure ; jamais au-dessus du jitter mesure ($('{0:0.0}' -f $j14) pour 90)"
$refSave = $refR; $refR = $czJ
$cJ = Invoke-RzCheck (New-CzTrack 31 520 3 @($zA3, $zB3) 80 200)
$refR = $refSave
Chk 'J3' ($cJ.Res.Ok -and $cJ.Lv -eq 0 -and $cJ.Lv0 -ge 1) "copie aux zones reproduites (bruit de 80 ns) : niveau $($cJ.Lv) (0 ; $($cJ.Lv0) sans la regle du jitter et des zones)"

'--- W : vraie Invoke-WriteCheckAnalysis avec Rep.ZoneRef'
function Add-ContentCheck($rep, $keys) { }
function Set-ContentVerdicts($rep, $keys) { return @() }
function Update-TargetWriteFp($rep, $reads) { }
function Set-TargetWriteSame($rep, $reads) { }
function Find-WriteZones($rep) { return @() }
function Add-WriteZoneNote($rep, [int[]]$skipHeads = @()) { return 0 }
function Stop-WriteCheck([switch]$GwError, [switch]$Erasing) { $script:WcaEnd = -1 }
function Complete-WriteCheck([switch]$GwError) { $script:WcaEnd++ }
$script:UiMarks = $null
function Invoke-RzWca($copyTrack, $ref) {
    $fc = Join-Path $here 'zones-controle.scp'
    Write-RzScp $fc @{ 0 = $copyTrack } 3
    $script:WriteTracks = @{}; $script:WriteRetries = @{}; $script:RLog.Clear(); $script:WcaEnd = 0
    $script:Rep = @{ Round = 0; Max = 0; Scope = @{ '0.0' = $true }; Scps = @($fc); State = @{}; Retries = @{}; Rewrites = @{}; Written = @{}; Weak = @(); Ignore = @{}
                     ZoneRef = @{ '0.0' = $ref }; ZoneSame = $true; ZoneRes = @{}; ReadOpts = @(); Base = @() }
    Invoke-WriteCheckAnalysis
    Remove-Item -LiteralPath $fc -Force
    $s = $script:Rep.State['0.0']
    $mt = 'J {0:0.0} ns, jitter juge {1:0.0} ns, hors classe juges {2:0.0}, trous {3:0.0}, stabilite jugee {4:0.0}' -f [double]$s.J, [double]$s.CzJ, [double]$s.CzOoc, [double]$s.Dr, [double]$s.StabJ
    return @{ Weak = @($script:Rep.Weak); Lv = [int]$s.Level; End = $script:WcaEnd; Log = @($script:RLog); Ok = [bool]$script:Rep.ZoneRes['0.0'].Ok; Mt = $mt }
}
# Original et copie de R et C (zones de 18 ms, bruit de 50 ns, 20 hors classe par tour dans la zone +5,5 %) : la copie
# reproduite est a surveiller sans la regle des zones (hors classe), saine avec elle. Bruit tire comme en C1 (graine 300) :
# avec la graine 530, la stabilite de la copie fabriquee vaut 3 (a surveiller, regle de la stabilite inchangee par les zones)
$w1 = Invoke-RzWca (New-CzTrack 11 300 3 @($zA2, $zB2) 50 200 2000 $inj2) $refR
$w1s = @($w1.Log | Where-Object { $_.StartsWith('Contrôle complet : ') })
Chk 'W1' ($w1.Ok -and $w1.Weak.Count -eq 0 -and $w1.Lv -eq 0 -and $w1.End -eq 1 -and $w1s.Count -eq 1 -and [string]$w1s[0] -ceq 'Contrôle complet : 1 piste(s) mesurée(s), 1 saine(s), 0 à surveiller, 0 critique(s) ou illisible(s).') "copie reproduite : pistes faibles « $($w1.Weak -join ',') » (aucune), niveau $($w1.Lv) ($($w1.Mt)), zones reproduites $($w1.Ok), « $(if ($w1s.Count) { $w1s[0] }) » ; journal : $(@($w1.Log | Where-Object { $_.Contains('zones de vitesse') }) -join ' / ')"
$w2 = Invoke-RzWca (New-CzTrack 11 540 3 @() 50 200) $refR
Chk 'W2' (-not $w2.Ok -and ($w2.Weak -join ',') -ceq '0.0' -and $w2.Lv -ge 1 -and $w2.End -eq 1) "copie aplatie : pistes faibles « $($w2.Weak -join ',') » (0.0), niveau $($w2.Lv)"
Remove-Item -LiteralPath $fJ -Force
Remove-Item -LiteralPath $fO -Force

'--- P : zones de densite d une piste protegee d un IPF (P8, vraie Invoke-WriteCheckAnalysis)'
# Conversion : tours reguliers (bruit de 5 ns), zones de $zA2 et $zB2 ; relectures : memes donnees, bruit de 50 ns. $o :
# Copy (tours relus de la piste 0.1, $null : absente), Prot (pistes protegees), Ref (tours de la conversion), Conv (0 : bonne ;
# 1 : code retour 1 ; 'sans' : pas de comparaison), Round. Piste 1.0 : saine, sans zone
$script:ContentCheckWaitMs = 1000
$pS = New-CzTrack 13 120 3 @() 50 200
$pRef = New-CzTrack 11 700 2 @($zA2, $zB2) 5 200
function Invoke-RzIpf($o) {
    $fc = Join-Path $here 'ipf-controle.scp'; $fr = Join-Path $here 'ipf-reference.scp'
    $t = @{ 2 = $pS }; if ($null -ne $o.Copy) { $t[1] = $o.Copy }
    Write-RzScp $fc $t 3
    $c = $null
    if ("$($o.Conv)" -cne 'sans') {
        Write-RzScp $fr @{ 1 = $o.Ref } 2
        $pr = New-Object psobject -Property @{ ExitCode = [int]$o.Conv }
        $pr | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { param($ms) return $true }
        $c = @{ Path = $fr; Proc = $pr; Why = ''; Ref = $null; Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = $false; Gap = @{} }
    }
    $ig = @{}; foreach ($k in @($o.Prot)) { $ig[$k] = $true }
    $script:WriteTracks = @{}; $script:WriteRetries = @{}; $script:RLog.Clear(); $script:WcaEnd = 0
    $script:Rep = @{ Round = [int]$o.Round; Max = 0; Scope = @{ '0.1' = $true; '1.0' = $true }; Scps = @($fc); State = @{}; Retries = @{}; Rewrites = @{}; Written = @{}; Weak = @('0.1', '1.0'); Ignore = $ig
                     IpfProt = $(if ($o.NoIpf) { $null } else { $ig }); Content = $c; ZoneRes = @{}; ReadOpts = @(); Base = @() }
    $script:Lang = $(if ($o.En) { 'en' } else { 'fr' })
    try { Invoke-WriteCheckAnalysis } finally { $script:Lang = 'fr' }
    $er = ''; try { $null = Get-IpfZoneDiffs $script:Rep @('0.1', '1.0') } catch { $er = "$($_.Exception.Message)" }   # l appelant avale l erreur : vue ici
    foreach ($f in $fc, $fr) { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force } }
    $lz = @($script:RLog | Where-Object { $_ -like '*zones de densit*' -or $_ -like '*density zones*' })
    $st = @(foreach ($k in '0.1', '1.0') { $s = $script:Rep.State[$k]; "$k=$([int]$s.Level)/$([bool]$s.Bad)" }) -join ' '
    return @{ Z = $lz; Rest = @($script:RLog | Where-Object { $lz -notcontains $_ }); St = $st; Weak = (@($script:Rep.Weak) -join ','); End = $script:WcaEnd; Err = $er }
}
function New-IpO([double]$fb, $over = @{}) {
    $o = @{ Copy = (New-CzTrack 11 300 3 @($zA2, @(107.0, 125.0, $fb)) 50 200); Prot = @('0.1'); Ref = $pRef; Conv = 0; Round = 0; NoIpf = $false; En = $false }
    foreach ($k in $over.Keys) { $o[$k] = $over[$k] }
    return $o
}
$cRef = Get-ScpCellZones $pRef
$dOf = { param($c) (Test-ScpZoneMatch $cRef (Get-ScpCellZones $c) $false).MaxDiff }
$oEq = New-IpO 1.055; $oUn = New-IpO 1.067; $oOv = New-IpO 1.080
$dv = @((& $dOf $oEq.Copy), (& $dOf $oUn.Copy), (& $dOf $oOv.Copy))
$pEq = Invoke-RzIpf $oEq; $pUn = Invoke-RzIpf $oUn; $pOv = Invoke-RzIpf $oOv
Chk 'P1' (@($cRef.Zones).Count -eq 2 -and $dv[0] -lt 1.0 -and $dv[1] -gt 1.0 -and $dv[1] -lt 1.5 -and "$($pEq.Err)$($pUn.Err)$($pOv.Err)" -ceq '' -and $pEq.Z.Count -eq 0 -and $pUn.Z.Count -eq 0) "zones concordantes ($('{0:0.00}' -f $dv[0]) point) ou ecart sous le seuil de 1,5 ($('{0:0.00}' -f $dv[1])) : aucune ligne"
$zr = @($cRef.Zones)[1]
$exP = "Contrôle : zones de densité de 1 piste(s) protégée(s) différentes à la relecture de celles de l'image IPF : 0.1 (vitesse de la zone de $([math]::Round([double]$zr.T0)) à $([math]::Round([double]$zr.T1)) ms écartée de $(Format-UiNum $dv[2] '0.00') point(s)). Simple constat, sans effet sur le bilan ni sur les réécritures."
Chk 'P2' ($dv[2] -gt 1.5 -and $pOv.Z.Count -eq 1 -and [string]$pOv.Z[0] -ceq $exP) "ecart au-dessus du seuil : $(@($pOv.Z).Count) ligne, « $(if ($pOv.Z.Count) { $pOv.Z[0] }) »"
$flat = New-CzTrack 11 300 3 @() 50 200
$pFl = Invoke-RzIpf (New-IpO 1.055 @{ Copy = $flat }); $pEn = Invoke-RzIpf (New-IpO 1.055 @{ Copy = $flat; En = $true })
$wF = @(foreach ($z in @($cRef.Zones)) { "zone absente de $([math]::Round([double]$z.T0)) à $([math]::Round([double]$z.T1)) ms" }) -join ' ; '
$wE = @(foreach ($z in @($cRef.Zones)) { "zone from $([math]::Round([double]$z.T0)) to $([math]::Round([double]$z.T1)) ms missing" }) -join '; '
Chk 'P3' ($pFl.Z.Count -eq 1 -and ([string]$pFl.Z[0]).Contains(" : 0.1 ($wF). Simple constat") -and $pEn.Z.Count -eq 1 -and [string]$pEn.Z[0] -ceq "Check: density zones of 1 protected track(s) differ on read-back from those of the IPF image: 0.1 ($wE). For information only, no effect on the result or on the rewrites.") "zones absentes de la relecture, en francais et en anglais : « $(if ($pEn.Z.Count) { $pEn.Z[0] }) »"
# Memes relectures sans conversion : etat des pistes, reecritures, fin du controle et autres lignes identiques
$nOv = Invoke-RzIpf (New-IpO 1.080 @{ Conv = 'sans' }); $nFl = Invoke-RzIpf (New-IpO 1.055 @{ Copy = $flat; Conv = 'sans' })
$same = { param($a, $b) $a.St -ceq $b.St -and $a.Weak -ceq $b.Weak -and $a.End -eq $b.End -and ($a.Rest -join "`n") -ceq ($b.Rest -join "`n") }
Chk 'P4' ($nOv.Z.Count -eq 0 -and $nFl.Z.Count -eq 0 -and (& $same $pOv $nOv) -and (& $same $pFl $nFl) -and $pOv.Weak -ceq '' -and $pOv.End -eq 1 -and @($pOv.Rest | Where-Object { $_.StartsWith('Contrôle complet : 2 piste(s) mesurée(s), 1 saine(s)') }).Count -eq 1) "constat seul : etat ($($pOv.St)), reecritures « $($pOv.Weak) » et autres lignes identiques avec et sans la conversion ; sans conversion : aucune ligne"
$q = [ordered]@{
    'piste non protegee'                  = (New-IpO 1.080 @{ Prot = @('1.0') })
    'image qui n est pas un IPF'          = (New-IpO 1.080 @{ NoIpf = $true })
    'conversion en echec'                 = (New-IpO 1.080 @{ Conv = 1 })
    'piste sans zone dans l image'        = (New-IpO 1.080 @{ Ref = (New-CzTrack 11 700 2 @() 5 200) })
    'piste absente de la relecture'       = (New-IpO 1.080 @{ Copy = $null })
    'passe suivante'                      = (New-IpO 1.080 @{ Round = 1 })
}
$qb = @(foreach ($n in $q.Keys) { $x = Invoke-RzIpf $q[$n]; if ($x.Z.Count -ne 0 -or $x.Rest.Count -eq 0 -or $x.Err) { "$n : $($x.Z.Count) ligne(s) $($x.Err)" } })
Chk 'P5' ($qb.Count -eq 0) "aucune ligne : $(@($q.Keys) -join ', ')$(if ($qb.Count) { ' ; ECARTS : ' + ($qb -join ' ; ') })"
# Relecture non mesurable (cellule hors de 1 700 a 2 300 ns) : rien n a ete compare, la ligne ne dit pas « differentes »
$dead = New-CzTrack 11 300 3 @() 50 200 3000
$oNm = New-IpO 1.055 @{ Copy = $dead }; $pNm = Invoke-RzIpf $oNm; $oNm.En = $true; $pNe = Invoke-RzIpf $oNm
Chk 'P6' (-not (Get-ScpCellZones $dead).Ok -and "$($pNm.Err)$($pNe.Err)" -ceq '' -and $pNm.Z.Count -eq 1 -and [string]$pNm.Z[0] -ceq "Contrôle : zones de densité de 1 piste(s) protégée(s) de l'image IPF non mesurables à la relecture : 0.1. Simple constat, sans effet sur le bilan ni sur les réécritures." -and $pNe.Z.Count -eq 1 -and [string]$pNe.Z[0] -ceq 'Check: density zones of 1 protected track(s) of the IPF image cannot be measured on read-back: 0.1. For information only, no effect on the result or on the rewrites.' -and $pNm.Weak -ceq '') "relecture non mesurable : « $(@($pNm.Z) -join ' | ') » ; en anglais : « $(@($pNe.Z) -join ' | ') »"
$script:Rep = $null

'--- V : verdict et rapport (vraies Finish-Restore et Write-RestoreReport)'
$script:VRes = $null
function Show-RestoreResult([bool]$ok, [string]$text, [string]$icon = '') { $script:VRes = @{ Ok = $ok; Text = $text; Icon = $icon } }
function Close-Restore { }
$script:VersionLabel = '0.0'; $script:RestoreRules = @{ ReadRevs = 3; RepairPasses = 5 }; $script:RsStepNames = @('Lecture')
function Invoke-RzFinish($zones, [bool]$edge = $false) {
    $script:RLog.Clear()
    $rdx = @{ WeakKeys = @{}; ZoneKeys = @{ '0.0' = $refR }; Edge = $null }
    if ($edge) { $rdx.Edge = @{ Report = 'Fin de tête : pistes faibles groupées en fin de tête 1 : 76.1, 77.1, 78.1' } }
    $script:Restore = @{ Mode = 'flux'; Drive = 'ALPHA'; Read = $rdx; Preserved = @(); Name = 'essai'; Start = (Get-Date); Steps = @{}; Plan = 'flux'; Report = (Join-Path $here 'zones-rapport.txt'); Choice = 'flux' }
    $script:LastCheck = @{ Ok = $true; Short = ''; Text = 'CONTROLE'; Zones = $zones }
    Finish-Restore
    $rp = [System.IO.File]::ReadAllLines((Join-Path $here 'zones-rapport.txt'), [System.Text.Encoding]::UTF8)
    Remove-Item -LiteralPath (Join-Path $here 'zones-rapport.txt') -Force
    return @{ Res = $script:VRes; Report = $rp }
}
$vZ = Invoke-RzFinish @{ '0.0' = @{ Ok = $true } } $true
$vZt = [string]$vZ.Res.Text
# Etape 5 (reste de l etape 4) : copie de flux : conseil « machine d'origine » dit une fois (texte de la copie de flux), la
# phrase des zones finit sans lui
Chk 'V1' ($vZ.Res.Ok -and $vZ.Res.Icon -ceq 'h1' -and $vZt.StartsWith('RESTAURATION RÉUSSIE (avec réserve : protection reproduite, non vérifiée)') -and $vZt.EndsWith("1 piste(s) à zones de vitesse décalée (protection contre la copie probable) : la copie reproduit ces zones, mesurées par le lecteur ALPHA. L'application ne peut pas vérifier que la protection fonctionnera.") -and ([regex]::Matches($vZt, "machine d'origine")).Count -eq 1) "zones reproduites : icone $($vZ.Res.Icon) (h1), « $($vZt.Split("`n")[0]) » ; conseil « machine d'origine » $(([regex]::Matches($vZt, "machine d'origine")).Count) fois (1)"
$vN = Invoke-RzFinish @{}
Chk 'V2' ($vN.Res.Ok -and $vN.Res.Icon -ceq '' -and ([string]$vN.Res.Text).StartsWith("RESTAURATION RÉUSSIE`n")) "sans piste a zones jugee : verdict d avant, icone « $($vN.Res.Icon) »"
$rz = @($vZ.Report | Where-Object { $_.StartsWith('Zones       : ') }); $re = @($vZ.Report | Where-Object { $_.StartsWith('Fin de tête : ') })
Chk 'V3' ($rz.Count -eq 1 -and $rz[0] -ceq "Zones       : 0.0 (zones de vitesse décalée, protection contre la copie probable : jugées par comparaison à l'original)" -and $re.Count -eq 1) "rapport : « $(if ($rz.Count) { $rz[0] }) » ; ligne de fin de tete $($re.Count) (1)"

'--- U : cylindres non formates (B3c / D8-b, mesures bouchonnees)'
$fDummy = Join-Path $here 'zones-factice.scp'
[System.IO.File]::WriteAllText($fDummy, 'factice', (New-Object System.Text.UTF8Encoding($false)))
function Read-ScpFile([string]$path, [int]$cellsPerRev = 0, [switch]$Finger, [switch]$NoIndexZone, [switch]$IdxJoin) { return $script:FakeT }
function Read-ScpTrackFlux([string]$path, [int]$tn, [byte[]]$data = $null) { return , (New-Object 'System.Collections.Generic.List[int[]]') }
function Get-TrackMetrics($st) { $o = @($st)[0]; return $script:FakeM[[int]$o.Tn].Clone() }
function New-FkM([string]$kind) {
    $m = @{ Bad = $false; JoinDrop = 0; Dr = 0.0; Ooc = 0.0; Stab = 0.0; J = 60.0; Weak = $false; ShortUnstable = $false; Blocks = 10; NoSignal = $false }
    switch ($kind) { 'watch' { $m.J = 150.0 } 'crit' { $m.Ooc = 50.0 } 'nosig' { $m.Ooc = 9000.0; $m.J = 300.0; $m.NoSignal = $true } 'weak' { $m.Weak = $true } }
    return $m
}
function Set-FkDisk([int]$cyls, $over = @{}, [int]$from = 0) {
    $script:FakeT = @{}; $script:FakeM = @{}
    for ($c = $from; $c -lt $cyls; $c++) { foreach ($h in 0, 1) {
        $k = "$c.$h"; $tn = 2 * $c + $h; $kind = if ($over.ContainsKey($k)) { [string]$over[$k] } else { 'sane' }
        $script:FakeT[$tn] = @([pscustomobject]@{ Tn = $tn; Cell = 2000.0; Finger = $null; Rich = 0 }); $script:FakeM[$tn] = New-FkM $kind
    } }
}
function Get-FkStep { $s = @($script:RsCalls | Where-Object { $_.StartsWith('step 1 ') -and -not $_.StartsWith('step 1 run') }); if ($s.Count) { return [string]$s[-1] }; return '' }
$o80 = @{ '80.0' = 'nosig'; '80.1' = 'nosig'; '81.0' = 'nosig'; '81.1' = 'nosig' }
Set-FkDisk 82 $o80
$u1 = Invoke-RzRead $fDummy
$script:Rep = @{}; Set-RestoreRepRules
$u1s = Get-FkStep
Chk 'U1' ($u1.Read.UnfKeys.Count -eq 4 -and $u1.Read.UnfKeys.ContainsKey('81.1') -and [int]$u1.Read.Crit -eq 4 -and $u1.Read.CritKeys.ContainsKey('80.0') -and $script:Rep.Ignore.ContainsKey('80.0') -and $u1s -ceq 'step 1 ok|164 pistes : 160 saines, 0 à surveiller, 0 critiques, 4 non formatées (cylindres 80-81)' -and @($script:RsCalls)[-1] -ceq 'wait') "160 saines et 4 sans signal aux cylindres 80-81 : UnfKeys $($u1.Read.UnfKeys.Count) (4), Crit $($u1.Read.Crit) (4, garde), CritKeys et Rep.Ignore avec 80.0 ; etape « $u1s »"
$o2 = $o80.Clone(); $o2['40.0'] = 'crit'
Set-FkDisk 82 $o2; $u2 = Invoke-RzRead $fDummy; $u2s = Get-FkStep
Chk 'U2' ($u2s -ceq 'step 1 warn|164 pistes : 159 saines, 0 à surveiller, 1 critiques, 4 non formatées (cylindres 80-81)' -and -not $u2.Read.UnfKeys.ContainsKey('40.0')) "plus une critique au cylindre 40 : « $u2s »"
Set-FkDisk 80 @{ '10.0' = 'nosig' }; $u3 = Invoke-RzRead $fDummy; $u3s = Get-FkStep
Chk 'U3' ($u3.Read.UnfKeys.Count -eq 0 -and $u3.Read.CritKeys.ContainsKey('10.0') -and $u3s -ceq 'step 1 warn|160 pistes : 159 saines, 0 à surveiller, 1 critiques') "sans signal au cylindre 10 : critique comme avant, « $u3s »"
Set-FkDisk 81 @{ '80.1' = 'nosig' }; $u4 = Invoke-RzRead $fDummy; $u4s = Get-FkStep
Chk 'U4' (-not $u4.Read.CritKeys.ContainsKey('80.0') -and [int]$u4.Read.Lv['80.0'] -eq 0 -and $u4.Read.UnfKeys.Count -eq 1 -and $u4s -ceq 'step 1 ok|162 pistes : 161 saines, 0 à surveiller, 0 critiques, 1 non formatées (cylindres 80)') "cylindre 80 avec signal : sain ; 80.1 sans signal : non formatee, « $u4s »"
# Garde de refus de la 12.15 rc1 (300:657 de la rc1) : aucune saine, ou critiques (non formatees comprises) x 2 > pistes
$g = @()
foreach ($case in @(@(2, 80, 'nosig'), @(5, 80, 'nosig'), @(3, 80, 'crit'))) {
    $ov = @{}; for ($c = 80; $c -lt 80 + [int]$case[0]; $c++) { $ov["$c.0"] = $case[2]; $ov["$c.1"] = $case[2] }
    Set-FkDisk (80 + [int]$case[0]) $ov 77
    $x = Invoke-RzRead $fDummy
    $n = 2 * (3 + [int]$case[0]); $crit = 2 * [int]$case[0]
    $rc1Refuse = ($crit * 2 -gt $n)
    $refused = (@($script:RsCalls | Where-Object { $_.StartsWith('fail 1 lecture sans données exploitables') }).Count -eq 1)
    $g += "$($case[0])x$($case[2]):$refused/$rc1Refuse"
}
Chk 'U5' (($g -join ' ') -ceq '2xnosig:False/False 5xnosig:True/True 3xcrit:False/False') "garde de refus egale a celle de la rc1 (3 cylindres sains, puis N cylindres sans signal ou critiques au-dela de 79) : $($g -join ' ') (obtenu/rc1)"
$o6 = $o80.Clone(); $o6['5.1'] = 'weak'
Set-FkDisk 82 $o6; $u6 = Invoke-RzRead $fDummy; $u6s = Get-FkStep
Chk 'U6' ($u6s -ceq 'step 1 warn|164 pistes : 160 saines, 0 à surveiller, 0 critiques, 1 à zone instable, 4 non formatées (cylindres 80-81)') "variante avec zone instable : « $u6s »"
$script:Lang = 'en'; Set-FkDisk 82 $o80; $null = Invoke-RzRead $fDummy; $u7s = Get-FkStep; $script:Lang = 'fr'
Chk 'U7' ($u7s -ceq 'step 1 ok|164 tracks: 160 healthy, 0 to watch, 0 critical, 4 unformatted (cylinders 80-81)') "anglais : « $u7s »"
Set-FkDisk 80 @{ '79.1' = 'nosig' }; $u8 = Invoke-RzRead $fDummy; $u8s = Get-FkStep
Chk 'U8' ($u8.Read.UnfKeys.Count -eq 0 -and $u8.Read.CritKeys.ContainsKey('79.1') -and $u8s -ceq 'step 1 warn|160 pistes : 159 saines, 0 à surveiller, 1 critiques') "sans signal au cylindre 79 (dernier de la geometrie standard) : critique, pas non formatee, « $u8s »"

# U9 (12.15, etape 12p) : refus dont les critiques, fin de disque mise a part, sont d une seule tete, l autre ayant des pistes
# saines : disquette simple face ou tete sale ; critiques des deux tetes, ou autre tete sans piste saine : texte d avant
$g9 = @()
$w9f = 'fail 1 lecture sans données exploitables : 84 piste(s) critique(s) sur 164, toutes sur la tête 1 (fin du disque mise à part). Disquette simple face, que la restauration ne prend pas en charge, ou tête 1 encrassée ?'
$w9e = 'fail 1 read without usable data: 84 critical track(s) out of 164, all on head 1 (end of the disk aside). Single-sided disk, which the restoration does not support, or dirty head 1?'
$w9o = "fail 1 lecture sans données exploitables : {0} piste(s) critique(s) sur 164. Disquette vierge, original dans un autre lecteur que le lecteur ALPHA, ou têtes sales ?"
foreach ($c in @(@('simple face', 'fr', 'nosig', '', $w9f), @('anglais', 'en', 'nosig', '', $w9e), @('critique sans etre sans signal', 'fr', 'crit', '', $w9f), @('une critique sur l autre tete', 'fr', 'nosig', 'crit', ($w9o -f 85)), @('autre tete a surveiller', 'fr', 'nosig', 'watch', ($w9o -f 84)))) {
    $o9 = $o80.Clone(); foreach ($i in 0..79) { $o9["$i.1"] = $c[2] }
    if ($c[3] -ceq 'crit') { $o9['7.0'] = 'crit' } elseif ($c[3] -ceq 'watch') { foreach ($i in 0..79) { $o9["$i.0"] = 'watch' } }
    $script:Lang = $c[1]; Set-FkDisk 82 $o9; $null = Invoke-RzRead $fDummy; $script:Lang = 'fr'
    $x9 = @($script:RsCalls | Where-Object { $_.StartsWith('fail 1 ') })
    if ($x9.Count -ne 1 -or $x9[0] -cne $c[4]) { $g9 += "$($c[0]) : « $($x9 -join ' | ') »" }
}
Chk 'U9' ($g9.Count -eq 0) "refus d une disquette simple face (82 cylindres) : la cause dite est la bonne, en francais et en anglais ; deux tetes critiques ou autre tete sans piste saine : texte d avant ; ecarts : $(if ($g9.Count) { $g9 -join ' // ' } else { 'aucun' })"

# U10 (etape 12q) : une face entiere illisible, exactement la moitie des pistes (lecture de 80 cylindres, ou de 82 dont les
# deux derniers se lisent) : refus, meme texte ; une piste de moins, la moitie repartie sur les deux tetes, ou une lecture de
# quelques cylindres seulement : lecture gardee
$g10 = @(); $w10f = 'fail 1 lecture sans données exploitables : {0} piste(s) critique(s) sur {1}, toutes sur la tête {2} (fin du disque mise à part). Disquette simple face, que la restauration ne prend pas en charge, ou tête {2} encrassée ?'
$w10e = 'fail 1 read without usable data: {0} critical track(s) out of {1}, all on head {2} (end of the disk aside). Single-sided disk, which the restoration does not support, or dirty head {2}?'
foreach ($c in @(@('80 cylindres', 'fr', 80, 1, 80, 'nosig', $w10f), @('anglais', 'en', 80, 1, 80, 'nosig', $w10e), @('tete 0, critiques', 'fr', 80, 0, 80, 'crit', $w10f), @('82 cylindres', 'fr', 82, 1, 82, 'nosig', $w10f),
                 @('deux tetes, 80 sur 160', 'fr', 80, -1, 40, 'nosig', ''), @('40 cylindres', 'fr', 40, 1, 40, 'nosig', $w10f), @('5 cylindres', 'fr', 5, 1, 5, 'nosig', ''))) {
    $o10 = @{}; foreach ($i in 0..([int]$c[4] - 1)) { if ([int]$c[3] -ge 0) { $o10["$i.$($c[3])"] = $c[5] } else { $o10["$i.0"] = $c[5]; $o10["$i.1"] = $c[5] } }
    $script:Lang = $c[1]; Set-FkDisk ([int]$c[2]) $o10; $null = Invoke-RzRead $fDummy; $script:Lang = 'fr'
    $x10 = @($script:RsCalls | Where-Object { $_.StartsWith('fail 1 ') }) -join ' | '; $w10 = $(if ($c[6]) { $c[6] -f $c[4], (2 * [int]$c[2]), $c[3] } else { '' })
    if ($x10 -cne $w10) { $g10 += "$($c[0]) : « $x10 »" }
}
Chk 'U10' ($g10.Count -eq 0) "une face entiere illisible, moitie exacte des pistes : refus et cause, en francais et en anglais ; la moitie sur les deux tetes, ou une lecture de quelques cylindres : lecture gardee ; ecarts : $(if ($g10.Count) { $g10 -join ' // ' } else { 'aucun' })"

# U11 (etape 12r) : une tete presque muette (trois quarts au moins de ses pistes critiques), l autre bonne (moins d un quart),
# 40 pistes lues au moins par chacune : refus qui nomme la tete ; aux bornes : lecture gardee. K : critiques de la tete H, O : de l autre
$g11 = @(); $w11f = "fail 1 lecture sans données exploitables sur la tête {0} : {1} piste(s) critique(s) sur les {2} lues par cette tête, {3} sur {4} par l'autre. Tête {0} encrassée, ou lecteur en défaut ? Nettoyez les têtes, puis relancez la restauration. Cette face est peut-être vide ou non formatée sur l'original : dans ce cas, copiez la disquette par la page « Lecture / Dump » (rubrique « Disquettes », carte « Sauvegarder »), puis par l'onglet « Écriture »."   # etape 12s : autre cause et autre parcours
$w11e = 'fail 1 read without usable data on head {0}: {1} critical track(s) out of the {2} read by this head, {3} out of {4} by the other one. Dirty head {0}, or faulty drive? Clean the heads, then start the restoration again. This side may be empty or unformatted on the original: in that case, copy the disk with the "Read / Dump" page ("Disks" section, "Back up" card), then the "Write" tab.'
foreach ($c in @(@{ N = '79 sur 160'; H = 1; K = 79; O = 0; R = $true }, @{ N = '60 sur 80'; H = 1; K = 60; O = 0; R = $true }, @{ N = '59 sur 80'; H = 1; K = 59; O = 0 }, @{ N = 'anglais'; H = 1; K = 60; O = 0; R = $true; L = 'en' }, @{ N = 'tete 0'; H = 0; K = 60; O = 3; R = $true; W = 'crit' },
                 @{ N = 'autre tete 19'; H = 1; K = 60; O = 19; R = $true }, @{ N = 'autre tete 20'; H = 1; K = 60; O = 20 }, @{ N = '40 lues'; C = 40; H = 1; K = 30; O = 0; R = $true }, @{ N = '39 lues'; C = 39; H = 1; K = 30; O = 0 },
                 @{ N = 'cylindres 80 et 81 non formates : hors du compte'; C = 82; H = 1; K = 60; O = 15; Z = $true; R = $true }, @{ N = 'de meme, 59'; C = 82; H = 1; K = 59; O = 0; Z = $true }, @{ N = 'a surveiller : pas critiques'; H = 1; K = 60; O = 0; W = 'watch' })) {
    $cy = $(if ($c.C) { [int]$c.C } else { 80 }); $kd = $(if ($c.W) { $c.W } else { 'nosig' }); $n1 = [Math]::Min($cy, 80); $o11 = $(if ($c.Z) { $o80.Clone() } else { @{} })
    for ($i = 0; $i -lt $c.K; $i++) { $o11["$i.$($c.H)"] = $kd }; for ($i = 0; $i -lt $c.O; $i++) { $o11["$i.$(1 - $c.H)"] = $kd }
    if ($c.L) { $script:Lang = $c.L }; Set-FkDisk $cy $o11; $null = Invoke-RzRead $fDummy; $script:Lang = 'fr'
    $x11 = @($script:RsCalls | Where-Object { $_.StartsWith('fail 1 ') }) -join ' | '; $w11 = $(if ($c.R) { $(if ($c.L) { $w11e } else { $w11f }) -f $c.H, $c.K, $n1, $c.O, $n1 } else { '' })
    if ($x11 -cne $w11) { $g11 += "$($c.N) : « $x11 »" }
}
Chk 'U11' ($g11.Count -eq 0) "une tete presque muette, l autre bonne : refus qui nomme la tete, en francais et en anglais ; aux bornes (59 sur 80 ; 20 sur l autre ; 39 pistes lues) : lecture gardee ; ecarts : $(if ($g11.Count) { $g11 -join ' // ' } else { 'aucun' })"

'--- E : pistes faibles en fin de tete (B6, vraie Get-RestoreEdgeGroup)'
function New-EdgeRead([int]$cyls, $lvOver = @{}, $extra = @{}) {
    $lv = @{}; for ($c = 0; $c -lt $cyls; $c++) { foreach ($h in 0, 1) { $lv["$c.$h"] = 0 } }
    foreach ($k in $lvOver.Keys) { $lv[$k] = [int]$lvOver[$k] }
    $rd = @{ Lv = $lv; UnfKeys = @{}; ZoneKeys = @{}; WeakKeys = @{}; UnstKeys = @{} }
    foreach ($k in $extra.Keys) { $rd[$k] = $extra[$k] }
    return @{ Drive = 'ALPHA'; Read = $rd }
}
$l4 = @{ '76.1' = 2; '77.1' = 2; '78.1' = 1; '79.1' = 2 }
$e1 = Get-RestoreEdgeGroup (New-EdgeRead 80 $l4)
$script:DriveReg = [ordered]@{ 'ALPHA' = @{ Name = 'ALPHA'; Conn = 'A' }; 'BETA' = @{ Name = 'BETA'; Conn = '0' } }
$e1b = Get-RestoreEdgeGroup (New-EdgeRead 80 $l4)
$script:DriveReg = $null
Chk 'E1' ($e1 -and $e1.Head -eq 1 -and (@($e1.Keys) -join ',') -ceq '76.1,77.1,78.1,79.1' -and -not $e1.Two -and $e1.Text -ceq "les pistes 76.1, 77.1, 78.1, 79.1 (tête 1, fin du disque) sont faibles à la lecture alors que l'autre tête est saine sur la plupart des mêmes cylindres : le lecteur ALPHA peine sur cette zone." -and $e1.Advice -ceq "Contrôlez le lecteur ALPHA avec l'assistant d'alignement (page « Lecteurs ») avant d'écrire la copie.") "76.1 a 79.1 faibles, tete 0 saine, un lecteur : $(if ($e1) { $e1.Text + ' ' + $e1.Advice })"
Chk 'E2' ($e1b -and $e1b.Two -and $e1b.Advice -ceq "Relisez l'original avec l'autre lecteur avant d'écrire la copie, ou contrôlez le lecteur ALPHA avec l'assistant d'alignement (page « Lecteurs »)." -and $e1b.Report -ceq 'Fin de tête : pistes faibles groupées en fin de tête 1 : 76.1, 77.1, 78.1, 79.1') "deux lecteurs enregistres (ALPHA, BETA) : « $(if ($e1b) { $e1b.Advice }) » ; rapport « $(if ($e1b) { $e1b.Report }) »"
$e3 = Get-RestoreEdgeGroup (New-EdgeRead 80 @{ '78.1' = 2; '79.1' = 2 })
$l4b = $l4.Clone(); foreach ($c in 76..79) { $l4b["$c.0"] = 2 }
$e4 = Get-RestoreEdgeGroup (New-EdgeRead 80 $l4b)
$e5 = Get-RestoreEdgeGroup (New-EdgeRead 80 @{ '30.1' = 2; '31.1' = 2; '32.1' = 2; '33.1' = 2 })
$e6 = Get-RestoreEdgeGroup (New-EdgeRead 80 $l4 @{ ZoneKeys = @{ '77.1' = @{} } })
Chk 'E3' ($null -eq $e3 -and $null -eq $e4 -and $null -eq $e5 -and $null -eq $e6) "rien : 2 cylindres ($($null -eq $e3)) ; les deux tetes faibles ($($null -eq $e4)) ; groupe aux cylindres 30 a 33 ($($null -eq $e5)) ; 77.1 a zones, suite coupee en 76 et 78-79 ($($null -eq $e6))"
$l7 = $l4.Clone(); foreach ($k in '80.0', '80.1', '81.0', '81.1') { $l7[$k] = 2 }
$r7 = New-EdgeRead 82 $l7 @{ UnfKeys = @{ '80.0' = $true; '80.1' = $true; '81.0' = $true; '81.1' = $true } }
$e7 = Get-RestoreEdgeGroup $r7
$e8 = Get-RestoreEdgeGroup (New-EdgeRead 40 @{ '30.1' = 2; '31.1' = 2; '32.1' = 2 })
$e8b = Get-RestoreEdgeGroup (New-EdgeRead 40 @{ '29.1' = 2; '28.1' = 2; '27.1' = 2 })
Chk 'E4' ($e7 -and (@($e7.Keys) -join ',') -ceq '76.1,77.1,78.1,79.1' -and $e8 -and (@($e8.Keys) -join ',') -ceq '30.1,31.1,32.1' -and $null -eq $e8b) "non formatees 80 et 81 non comptees (groupe $(if ($e7) { @($e7.Keys) -join ',' })) ; original de 40 cylindres : 30 a 32 retenus ($(if ($e8) { @($e8.Keys) -join ',' })), 27 a 29 hors des 10 derniers ($($null -eq $e8b))"
$script:RestoreEdgeMin = 0
$e9 = Get-RestoreEdgeGroup (New-EdgeRead 80 $l4)
$script:RestoreEdgeMin = 3
Chk 'E5' ($null -eq $e9) 'sans RestoreEdgeMin (fonction chargee sans 040) : aucun conseil'
$oE = @{ '76.1' = 'crit'; '77.1' = 'crit'; '78.1' = 'watch'; '79.1' = 'crit' }
Set-FkDisk 80 $oE; $rE = Invoke-RzRead $fDummy
$lE = @($script:RLog | Where-Object { $_.StartsWith('Restauration : les pistes 76.1') -or $_.StartsWith("Restauration : Contrôlez le lecteur ALPHA") })
$wE = [string]@($script:WaitExtra)[-1]
Chk 'E6' ($rE.Read.Edge -and $lE.Count -eq 2 -and $wE.StartsWith('Les pistes 76.1, 77.1, 78.1, 79.1 (tête 1') -and $wE -ceq ('L' + ([string]$rE.Read.Edge.Text).Substring(1) + ' ' + $rE.Read.Edge.Advice) -and [int]$rE.Read.Lv['78.1'] -eq 1) "branchement dans Complete-RestoreRead : 2 lignes « Restauration : » ($($lE.Count)), consigne de l attente « $wE »"
Set-FkDisk 80 @{}; $rE0 = Invoke-RzRead $fDummy
Chk 'E7' ($null -eq $rE0.Read.Edge -and @($script:WaitExtra)[-1] -ceq '') 'original sain : ni ligne ni consigne de plus'
$e8a = Get-RestoreEdgeGroup (New-EdgeRead 80 $l4 @{ NoSigKeys = @{ '76.1' = $true; '77.1' = $true; '78.1' = $true; '79.1' = $true } })
$e8m = Get-RestoreEdgeGroup (New-EdgeRead 80 $l4 @{ NoSigKeys = @{ '76.1' = $true; '77.1' = $true } })
Set-FkDisk 80 @{ '76.1' = 'nosig'; '77.1' = 'nosig'; '78.1' = 'nosig'; '79.1' = 'nosig' }; $rE8 = Invoke-RzRead $fDummy
Chk 'E8' ($null -eq $e8a -and $null -eq $e8m -and $null -eq $rE8.Read.Edge -and $rE8.Read.NoSigKeys.Count -eq 4 -and @($script:WaitExtra)[-1] -ceq '') "pistes sans signal (fin de face jamais formatee) : aucun conseil ($($null -eq $e8a)) ; deux sans signal et deux critiques : suite de 2, aucun conseil ($($null -eq $e8m)) ; vraie Complete-RestoreRead : NoSigKeys $($rE8.Read.NoSigKeys.Count) (4), aucun conseil ($($null -eq $rE8.Read.Edge))"

'--- EW : consigne de l attente posee par la vraie Enter-RestoreWait (B6)'
# Vraie Enter-RestoreWait (son retire, comme logic-barre-etat-restauration) a la place du bouchon ; controles WinForms
# reels crees et jamais affiches ; attendus ecrits d apres la regle (3 pistes critiques : 76.1, 77.1, 79.1)
Import-TestWinForms
$sndW = '[System.Media.SystemSounds]::Exclamation.Play()'
$ewS = [string]$srcFn['Enter-RestoreWait']
if (([regex]::Matches($ewS, [regex]::Escape($sndW))).Count -ne 1) { throw 'son de Enter-RestoreWait introuvable' }
$genW = Join-Path $here 'gen-attente.ps1'
[System.IO.File]::WriteAllText($genW, ($ewS.Replace($sndW, '$script:Sound++') + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $genW
Remove-Item -LiteralPath $genW -Force
$script:Sound = 0
function Show-Tab($t) { }
function Clear-SeqEnd { }
$stStrip = New-Object System.Windows.Forms.StatusStrip
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel; $stTrack = New-Object System.Windows.Forms.ToolStripStatusLabel; $stBar = New-Object System.Windows.Forms.ToolStripProgressBar
[void]$stStrip.Items.AddRange(@($stOp, $stTrack, $stBar))
$script:StIcons = @{ idle = New-Object System.Drawing.Bitmap(16, 16) }
$tabRs = New-Object System.Windows.Forms.TabPage; $tabRs.AutoScroll = $true; $tabRs.Size = New-Object System.Drawing.Size(800, 500)
$pnlRsWait = New-Object System.Windows.Forms.Panel; $pnlRsWait.Size = New-Object System.Drawing.Size(760, 120); $tabRs.Controls.Add($pnlRsWait)
$lblRsWait = New-Object System.Windows.Forms.Label; $lblRsWait.Size = New-Object System.Drawing.Size(740, 60); $pnlRsWait.Controls.Add($lblRsWait)
$btnRsGo = New-Object System.Windows.Forms.Button; $btnRsCancel = New-Object System.Windows.Forms.Button; $btnRsForce = New-Object System.Windows.Forms.Button
$pnlRsWait.Controls.AddRange(@($btnRsGo, $btnRsCancel, $btnRsForce))
$lblRsRules = New-Object System.Windows.Forms.Label; $lblRsNow = New-Object System.Windows.Forms.Label
$expW1 = "3 piste(s) critique(s) dans la lecture : normal pour une protection, sinon nettoyez le lecteur et relancez.`nLes pistes 76.1, 77.1, 78.1, 79.1 (tête 1, fin du disque) sont faibles à la lecture alors que l'autre tête est saine sur la plupart des mêmes cylindres : le lecteur ALPHA peine sur cette zone. Contrôlez le lecteur ALPHA avec l'assistant d'alignement (page « Lecteurs ») avant d'écrire la copie.`nRetirez l'ORIGINAL du lecteur ALPHA et rangez-le. Insérez la disquette de DESTINATION : tout son contenu sera remplacé. Puis cliquez sur « Continuer »."
$expW2 = "3 piste(s) critique(s) dans la lecture : normal pour une protection, sinon nettoyez le lecteur et relancez.`nLes pistes 76.1, 77.1, 78.1, 79.1 (tête 1, fin du disque) sont faibles à la lecture alors que l'autre tête est saine sur la plupart des mêmes cylindres : le lecteur ALPHA peine sur cette zone. Relisez l'original avec l'autre lecteur avant d'écrire la copie, ou contrôlez le lecteur ALPHA avec l'assistant d'alignement (page « Lecteurs »).`nRetirez l'ORIGINAL du lecteur ALPHA et rangez-le. Insérez la disquette de DESTINATION : tout son contenu sera remplacé. Puis cliquez sur « Continuer »."
$expWe = "3 critical track(s) in the read: normal for a copy protection, otherwise clean the drive and try again.`nTracks 76.1, 77.1, 78.1, 79.1 (head 1, end of the disk) are weak when read while the other head is healthy on most of the same cylinders: drive ALPHA struggles in this area. Check drive ALPHA with the alignment assistant (`"Drives`" page) before writing the copy.`nRemove the ORIGINAL from drive ALPHA and put it away. Insert the DESTINATION disk: all its content will be replaced. Then click `"Continue`"."
Set-FkDisk 80 $oE
$rW1 = Invoke-RzRead $fDummy; $w1 = [string]$lblRsWait.Text
$w1ok = ($w1 -ceq $expW1 -and $rW1.Waiting -and [string]$rW1.Stage -ceq 'wait' -and $btnRsGo.Top -eq $lblRsWait.Bottom + 8 -and $btnRsCancel.Left -eq $btnRsGo.Right + 8 -and $pnlRsWait.Height -eq $btnRsGo.Bottom + 8 -and
         -not $btnRsForce.Visible -and [string]$stOp.Text -ceq 'Restauration : changez de disquette, puis cliquez sur « Continuer ».' -and $script:Sound -eq 1 -and @($script:RLog)[-1] -ceq 'Restauration : en attente de la disquette de destination dans le lecteur ALPHA.')
$script:DriveReg = [ordered]@{ 'ALPHA' = @{ Name = 'ALPHA'; Conn = 'A' }; 'BETA' = @{ Name = 'BETA'; Conn = '0' } }
$null = Invoke-RzRead $fDummy; $w2 = [string]$lblRsWait.Text
$script:DriveReg = $null
$script:Lang = 'en'; $null = Invoke-RzRead $fDummy; $we = [string]$lblRsWait.Text; $script:Lang = 'fr'
Set-FkDisk 80 @{}; $null = Invoke-RzRead $fDummy; $w0 = [string]$lblRsWait.Text
Chk 'EW1' $w1ok "un lecteur enregistre : consigne « $w1 » ; boutons sous le texte, attente posee"
Chk 'EW2' ($w2 -ceq $expW2 -and $we -ceq $expWe -and $w0 -ceq "Retirez l'ORIGINAL du lecteur ALPHA et rangez-le. Insérez la disquette de DESTINATION : tout son contenu sera remplacé. Puis cliquez sur « Continuer ».") "deux lecteurs enregistres : conseil de relire avec l autre lecteur ; anglais « $we » ; original sain : consigne d avant « $w0 »"
foreach ($c in @($stStrip, $tabRs, $lblRsRules, $lblRsNow)) { $c.Dispose() }
$script:StIcons.idle.Dispose()
Remove-Item -LiteralPath $fDummy -Force

'--- D : duree (Get-ScpCellZones, 164 pistes)'
# Vraies fonctions de 190 rechargees (les bouchons de U les remplacaient) ; 3 tours de 200 ms par piste : 160 pistes sans
# zone (tour 0 seul balaye) faites de trois tirages reutilises, 4 pistes a zones
$pl = @((New-CzTrack 21 400 3 @() 50 200), (New-CzTrack 22 410 3 @() 50 200), (New-CzTrack 23 420 3 @() 50 200))
$zt = New-CzTrack 24 430 3 @(@(70.0, 90.0, 0.95), @(107.0, 127.0, 1.055)) 50 200
$cP = @(foreach ($x in $pl) { , (Get-CzCells $x) }); $cZ = Get-CzCells $zt
$sw = [System.Diagnostics.Stopwatch]::StartNew(); $nz = 0
for ($i = 0; $i -lt 164; $i++) {
    if ($i % 40 -eq 7) { $c = Get-ScpCellZones $zt $cZ } else { $c = Get-ScpCellZones $pl[$i % 3] $cP[$i % 3] }
    if (@($c.Zones).Count -gt 0) { $nz++ }
}
$sw.Stop()
Chk 'D1' ($sw.Elapsed.TotalSeconds -le 10 -and $nz -eq 4) "164 pistes de 3 tours de 200 ms (4 a zones) : $('{0:0.00}' -f $sw.Elapsed.TotalSeconds) s (10 s au plus), pistes a zones $nz (4)"

'--- S : textes et source'
$keys = @('zones non mesurables sur la copie', 'zone absente de {0} à {1} ms', 'zone en plus de {0} à {1} ms', 'vitesse de la zone de {0} à {1} ms écartée de {2} point(s)',
          "zone de {0} à {1} ms plus irrégulière que sur l'original", 'erreurs en plus dans la zone de {0} à {1} ms',
          "{0} pistes : {1} saines, {2} à surveiller, {3} critiques, {4} à zone instable, {5} non formatées (cylindres {6})",
          "{0} pistes : {1} saines, {2} à surveiller, {3} critiques, {4} non formatées (cylindres {5})",
          ' (avec réserve : protection reproduite, non vérifiée)',
          "Contrôle après écriture : piste {0} : zones de vitesse décalée de l'original reproduites (écart de {1} point(s) au plus, mesurées par deux lecteurs différents).",
          "Contrôle : zones de densité de {0} piste(s) protégée(s) différentes à la relecture de celles de l'image IPF : {1}. Simple constat, sans effet sur le bilan ni sur les réécritures.",
          "Contrôle : zones de densité de {0} piste(s) protégée(s) de l'image IPF non mesurables à la relecture : {1}. Simple constat, sans effet sur le bilan ni sur les réécritures.")
$bad = @()
foreach ($k in $keys) {
    $v = [string]$script:I18n[$k]
    if (-not $v) { $bad += "absente : $k"; continue }
    foreach ($mm in [regex]::Matches($k, '\{\d\}')) { if (-not $v.Contains($mm.Value)) { $bad += "$($mm.Value) : $k" } }
}
Chk 'S1' ($bad.Count -eq 0) "cles nouvelles traduites, placeholders presents : $(if ($bad.Count) { $bad -join ' | ' } else { 'toutes' })"
$ew = [string]$srcFn['Enter-RestoreWait']
Chk 'S2' ($ew.Contains('$nCr = [int]$r.Read.Crit; if ($r.Read.UnfKeys) { $nCr -= $r.Read.UnfKeys.Count }') -and $ew.Contains('if ($nCr -gt 0) { $msg = ((T "{0} piste(s) critique(s) dans la lecture') -and -not $ew.Contains('-f "$($r.Read.Crit)")')) 'consigne de l attente (Enter-RestoreWait, non executee : controles WinForms) : pistes critiques citees sans les non formatees'
$crr = [string]$srcFn['Complete-RestoreRead']
Chk 'S3' ($crr.Contains('if ($sane -eq 0 -or $crit * 2 -gt $n -or ($oneHead -and $crit * 2 -eq $n -and $n -ge $std)) {') -and $crr.Contains('if ($lv -ge 2) { $crit++; $critKeys[$key] = $true }')) 'garde de refus et comptage des critiques ecrits comme en 12.15 rc1 ; etape 12q : en plus, une face entiere illisible (U10)'

$sw2 = $null
"=== bilan logic-restauration-zones : $($script:NChk - $script:Fail) conformes sur $($script:NChk)"
if ($script:Fail -gt 0) { "NON CONFORMES : $($script:FailIds -join ', ')"; exit 1 }
exit 0
