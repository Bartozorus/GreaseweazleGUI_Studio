param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3 (etape 12i, « apprendre sans impasse ») : parcours qui mene a une table par motif, de l ecriture a l ecriture
# suivante, et ce que l utilisateur lit quand il s arrete en route. Harnais reel de logic-table-motif-apprentissage (de $mods
# a son premier essai) ; controles et bouton « MESURER LA DISQUETTE » reels de l onglet Qualite (530), jamais affiches ;
# bouchons pour les fenetres, le journal, la mesure (Start-AlignCycle) et la reconnaissance de la disquette. Aucun gw.
#  D   reglage coche par defaut, aussi pour une configuration d avant cette cle ; champ Pat pour une image IPF seulement.
#  Q   question avant la mesure : jamais sans ecriture en attente, ni avec une selection suffisante ; toutes les ecritures en
#      attente listees ; trois reponses ; anglais ; erreur sans effet sur la mesure.
#  R   refus : fenetre et remede, ou journal seul (autre disquette, « Ne pas apprendre », table deja en place).
#  S   fin des silences : reglage decoche a la mesure, ecriture sans Pat, ecriture interrompue.
#  T   « Table apprise » : tous les couples, famille manquante, couple sur lequel agit le bouton.
#  W   ecran de fin (vraies Update-WrRun et Get-WrResult, page jamais affichee) : disquette a mesurer avec le lecteur cible,
#      ecritures qui ne feront plus rien apprendre (interruption, limite de memoires).
#  E   parcours entier : aucune table, ecriture, question, mesure complete, « Apprendre », table montree et employee.
#  N   etape 12j, ce que les pages montrent sans fenetre ni journal : fin d une ecriture lancee de l onglet « Ecriture », mesure
#      sans effet sur la table ; disquette « a refaire » ; question posee une fois par ecriture apres « Garder ma selection ».
#      Etape 12l : rappel garde tant qu une disquette attend (N7), restauration arretee (N8), mesure d une disquette « a refaire »
#      (N9), annonce de la prochaine ecriture (N10). Etape 12m : lecteur renomme ou supprime (N11), courbe refaite ou mesure
#      refusee (N12), page courte (N13), question d une disquette « a refaire » (N14), demarrage (N15), ecriture saine perdue (N16), conversion lancee d avance (N17), reecriture sans
#      empreinte (N18). Etape 12n : ligne courte d une table apprise en partie (N19), mesure d une disquette dont aucune tete ne
#      peut apprendre (N20), conversion lancee avant une ecriture sans mesure (N21). Etape 12o : reglage deja decoche (N22),
#      ligne courte tenue a la taille minimale de la fenetre (N23).
# Non couvert ici : commandes de l ecriture avec et sans table (logic-table-motif-ecriture), empreinte reelle
# (logic-recalage-rc2), rendu a l ecran, materiel.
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
function Get-Ast([string]$file) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $file : $(@($er)[0].Message)" }
    return $a
}
$st = @((Get-Ast (Join-Path $PSScriptRoot 'logic-table-motif-apprentissage.ps1')).EndBlock.Statements | ForEach-Object { $_.Extent.Text })
$i0 = -1; $i1 = -1
for ($i = 0; $i -lt $st.Count; $i++) { if ($i0 -lt 0 -and $st[$i].StartsWith('$mods = ')) { $i0 = $i }; if ($i1 -lt 0 -and $st[$i].StartsWith("'--- A : ")) { $i1 = $i } }
if ($i0 -lt 0 -or $i1 -le $i0) { throw "harnais introuvable ($i0, $i1)" }
$gen2 = Join-Path $here 'gen-parcours-harnais.ps1'
[System.IO.File]::WriteAllText($gen2, (($st[$i0..($i1 - 1)] -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen2
# Controles de l onglet Qualite, instructions reelles de 530
$tip = New-Object System.Windows.Forms.ToolTip; $bold = New-Object System.Drawing.Font('Segoe UI', 9)
$ui = @((Get-Ast (Join-Path $mods '530-ui-onglets-techniques.ps1')).EndBlock.Statements | ForEach-Object { $_.Extent.Text } | Where-Object { $_ -match '^(\[void\])?\$(cmbAlPreset|txtAlCyls|cmbAlHead|chkAlLoop|btnAlStart)\b' })
$genU = Join-Path $here 'gen-parcours-onglet.ps1'
[System.IO.File]::WriteAllText($genU, (($ui -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $genU
$script:ScpStatsOk = $true; $script:QualView = @{ Pass = 0 }
function Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null, [string]$Remember = '', [string]$HelpPage = '') {
    # Reponse : $script:PkRep[titre], 'go' a defaut
    $script:FkAsk += , @{ Heading = $Heading; Text = $Text; Go = $GoText; Alt = $AltText }
    $script:ConfirmChoice = 'go'; if ($script:PkRep.ContainsKey($Heading)) { $script:ConfirmChoice = $script:PkRep[$Heading] }
    return ($script:ConfirmChoice -ceq 'go')
}
function Start-AlignCycle { $script:PkRun += "$(@(Get-AlignCyls).Count) $($cmbAlHead.Text)"; if ($script:PkLearn) { $script:PkOut = Invoke-PatternLearn (New-FkRes) (New-PkAmk @(Get-AlignCyls) ([string]$cmbAlHead.Text)) $P1 } }
function Get-DriveIds { return , @('ALPHA', 'BETA', 'GAMMA', 'DELTA') }   # d un bloc, comme la vraie (140)
$H80 = 'Mesurer les 80 cylindres pour apprendre la table ?'
$STD = @(0, 10, 20, 30, 40, 50, 60, 70)
function New-PkAmk($cy, [string]$hd = '0+1') { $a = @{}; foreach ($c in $cy) { foreach ($h in @($hd -split '\+')) { $a["$c.$h"] = @{ Bad = $false; Level = 0; Weak = 0; Ooc = 0; Cell = $CEL0; NoSignal = $false } } }; return $a }
function Reset-Pk([int]$preset = 1, [int]$head = 2) {
    Reset-Fk; $script:PatternSaid = @{}; $script:PkRep = @{}; $script:PkRun = @(); $script:PkLearn = $false; $script:PkOut = ''; $script:GwProc = $null; $script:TargetWritePending = $null; $script:TargetDrives = @{}
    $cmbDrive.Text = 'BETA'; $chkAlLoop.Checked = $false; $cmbAlPreset.SelectedIndex = -1; $cmbAlPreset.SelectedIndex = $preset; $cmbAlHead.SelectedIndex = $head
}
function New-PkMem([string]$img, [int]$min = 0, $wf = $null, [int]$fpTn = 40) {
    # Memoire d une ecriture finie il y a $min minutes
    if (-not $wf) { $wf = New-FkWf }
    $m = New-TargetWriteMemory $tw $wf $xp $rc $true '' $img @(0, 1) $true 160 $null $null
    $m.Fp = [string[]]@("$img-1", 'b2', 'b3', 'b4'); $m.FpTn = $fpTn; $m.FpCell = 2000.0; $dt = (Get-Date).AddMinutes(-$min); $m.Date = $dt.ToString('dd/MM/yyyy HH:mm'); $m.At = $dt.ToString('yyyy-MM-dd HH:mm:ss')
    return $m
}
function New-PkTable { return @{ V = 1; At = '2026-12-20 18:00:00'; Date = '20/12/2026 17:00'; Image = 'essai.ipf'; Calc = $script:CalibCalc; Rule = $script:TargetRule; XKey = @{ '0' = 'std_h0'; '1' = 'std_h1' }; XDate = @{ '0' = $XD; '1' = $XD }; OTab = @{ '0' = -3.0; '1' = 2.0 }
        R = (ConvertTo-PatternCoefText $script:PatternR); A = (ConvertTo-PatternCoefText $script:PatternA); B = (ConvertTo-PatternCoefText $script:PatternB); D = (& { $d = @{}; foreach ($h in 0, 1) { foreach ($z in 0..3) { $d["$h.$z"] = ConvertTo-PatternNsText $want1 } }; $d }); N = @{}; P = @{}; Base = @{}; Reads = 1 } }
function End-PkWrite([string]$img, [string]$fp, [bool]$ok = $true) {
    # Fin reelle d une ecriture soignee pour BETA ; lignes du journal
    $m = New-TargetWriteMemory $tw (New-FkWf) $xp $rc $true '' $img @(0, 1) $true 160 $null $null
    Set-TargetWritePending $m; foreach ($c in 0..79) { foreach ($h in 0, 1) { $m.Written["$c.$h"] = $true } }
    if ($fp) { $m.Fp = [string[]]@(1..8 | ForEach-Object { "$fp$_" }); $m.FpTn = 40; $m.FpCell = 2000.0 }   # '' : sans empreinte
    $script:Log.Clear(); Complete-TargetWriteMemory $ok
    return (Get-FkLog)
}
$PRE = 'Table par motif ALPHA → BETA non apprise : '

'--- D : reglage et image'
try {
    Reset-Pk; Set-Setting 'patternTable' $false; Import-Settings ('{}' | ConvertFrom-Json) @('patternTable'); $d0 = [bool](Get-Setting 'patternTable')
    $pk = @(foreach ($n in 'a.ipf', 'A.IPF', 'a.adf', 'a.hfe', 'a.scp', 'a') { (New-PkMem $n).ContainsKey('Pat') }) -join ','
    Set-Setting 'patternTable' $false; $off = (New-PkMem 'a.ipf').ContainsKey('Pat')
    Chk 'D1' ($d0 -and $script:SettingDefs['patternTable'].Def -eq $true -and $pk -ceq 'True,True,False,False,False,False' -and -not $off) "reglage coche par defaut, aussi pour une configuration d avant cette cle ; champ Pat : IPF seulement ($pk) ; reglage decoche : aucun"
} catch { Chk 'D1' $false "erreur : $($_.Exception.Message)" }

'--- Q : question avant la mesure'
try {
    $bq = @()
    foreach ($c in 'aucune ecriture', 'image ADF', 'reglage decoche', 'table en place', 'sans empreinte', 'courbe refaite', 'ecriture rapide', 'autre lecteur cible', 'aucun facteur mesure', 'mesure continue', 'gw en cours', 'lecteur qui ecrit choisi', 'temoin') {
        Reset-Pk; $m = New-PkMem $(if ($c -ceq 'image ADF') { 'essai.adf' } else { 'essai.ipf' }) 5 $(if ($c -ceq 'aucun facteur mesure') { New-FkWf 'defaut' 'defaut' } else { $null })
        $script:LastTargetWrites['ALPHA>BETA'] = $m
        switch ($c) {
            'aucune ecriture' { $script:LastTargetWrites = @{} }
            'reglage decoche' { Set-Setting 'patternTable' $false }
            'table en place' { $script:PatternTables[$TK] = New-PkTable }
            'sans empreinte' { $m.Fp = $null }
            'courbe refaite' { $script:DriveCurves['ALPHA>BETA|std_h1'].Date = '20/12/2026 09:00' }
            'ecriture rapide' { $m.Slow = $false }
            'autre lecteur cible' { $script:LastTargetWrites = @{ 'ALPHA>GAMMA' = $m } }
            'mesure continue' { $chkAlLoop.Checked = $true }
            'gw en cours' { $script:GwProc = @{ HasExited = $false } }
            'lecteur qui ecrit choisi' { $cmbDrive.Text = 'ALPHA' }
        }
        $btnAlStart.PerformClick(); $n = @($script:FkAsk).Count
        if ($n -ne $(if ($c -ceq 'temoin') { 1 } else { 0 }) -or @($script:PkRun).Count -ne 1 -or ($n -eq 0 -and $script:PkRun[0] -cne '8 0+1') -or $script:Log.Count) { $bq += "$c : $n question(s), mesure « $($script:PkRun -join ' / ') », « $(Get-FkLog) »" }
    }
    Chk 'Q1' ($bq.Count -eq 0) "mesure « Standard » : aucune question sans ecriture en attente (douze cas), la mesure part telle quelle ; temoin : une question ; ecarts : $(if ($bq.Count) { $bq -join ' | ' } else { 'aucun' })"
} catch { Chk 'Q1' $false "erreur : $($_.Exception.Message)" }
try {
    $b2 = @(); $q = $null
    foreach ($c in @(@('go', '80 0+1', 2, 2), @('alt', '8 0', 1, 0), @('close', '', 1, 0))) {
        Reset-Pk 1 0; $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'essai.ipf' 5; $script:PkRep[$H80] = $c[0]; $btnAlStart.PerformClick(); $q = @($script:FkAsk)[0]
        if (@($script:FkAsk).Count -ne 1 -or ($script:PkRun -join '/') -cne $c[1] -or $cmbAlPreset.SelectedIndex -ne $c[2] -or $cmbAlHead.SelectedIndex -ne $c[3]) { $b2 += "$($c[0]) : « $($script:PkRun -join '/') », selection $($cmbAlPreset.SelectedIndex) $($cmbAlHead.SelectedIndex)" }
    }
    $w = "Disquettes écrites pour le lecteur BETA, dont la mesure peut lui apprendre la table par motif :`n- $($script:LastTargetWrites['ALPHA>BETA'].Date) : « essai.ipf », écrite par le lecteur ALPHA`n`nVotre sélection n'y suffit pas. Si la disquette insérée est l'une d'elles, mesurez les 80 cylindres des deux têtes : comptez environ 3 minutes. Sinon, gardez votre sélection."
    if ($q.Heading -cne $H80 -or $q.Text -cne $w -or $q.Go -cne 'Mesurer les 80 cylindres' -or $q.Alt -cne 'Garder ma sélection') { $b2 += "texte : $($q.Heading) / $($q.Text) / $($q.Go) / $($q.Alt)" }
    Chk 'Q2' ($b2.Count -eq 0) "« Mesurer les 80 cylindres » : 80 cylindres et deux tetes mesures ; « Garder ma selection » : selection inchangee, mesuree ; fenetre fermee : aucune mesure ; texte ; ecarts : $(if ($b2.Count) { $b2 -join ' | ' } else { 'aucun' })"
    # Plusieurs ecritures : deux images, la plus ancienne gardee dans Older, une troisieme d un autre lecteur ; une ADF ecrite apres
    Reset-Pk; $a = New-PkMem 'neuve.adf' 1; $m1 = New-PkMem 'image-B.ipf' 10; $m2 = New-PkMem 'image-A.ipf' 60; $m3 = New-PkMem 'image-C.ipf' 30
    foreach ($k in 'std_h0', 'std_h1') { $script:DriveCurves["GAMMA>BETA|$k"] = $script:DriveCurves["ALPHA>BETA|$k"] }
    $a.Older = @($m1, $m2); $script:LastTargetWrites['ALPHA>BETA'] = $a; $script:LastTargetWrites['GAMMA>BETA'] = $m3; $btnAlStart.PerformClick()
    $l3 = @(([string]@($script:FkAsk)[0].Text -split "`n") | Where-Object { $_.StartsWith('- ') }) -join '|'
    $script:PatternTables[$TK] = New-PkTable; $script:FkAsk = @(); $cmbAlPreset.SelectedIndex = 1; $btnAlStart.PerformClick(); $l4 = @(([string]@($script:FkAsk)[0].Text -split "`n") | Where-Object { $_.StartsWith('- ') }) -join '|'
    Chk 'Q3' ($l3 -ceq "- $($m1.Date) : « image-B.ipf », écrite par le lecteur ALPHA|- $($m3.Date) : « image-C.ipf », écrite par le lecteur GAMMA|- $($m2.Date) : « image-A.ipf », écrite par le lecteur ALPHA" -and $l4 -ceq "- $($m3.Date) : « image-C.ipf », écrite par le lecteur GAMMA") "toutes les ecritures en attente, de la plus recente a la plus ancienne, sans l ADF : « $l3 » ; table d un couple apprise : seule l autre reste : « $l4 »"
    # Selections : suffisante ou non
    $b4 = @(); $z6 = (@(1..6) + @(20..25) + @(44..49) + @(65..70)) -join ','
    foreach ($c in @(@('0-79, tetes 0+1', ((0..79) -join ','), 2, 40, '', 0), @('0-79, tete 0', ((0..79) -join ','), 0, 40, '', 1), @('0-79, tete 0, seule a apprendre', ((0..79) -join ','), 0, 40, 'tete1', 0), @('six par zone', $z6, 2, 40, '', 0),
                     @('six par zone, cinq dans la derniere', $z6.Substring(0, $z6.Length - 3), 2, 40, '', 1), @('six par zone, sans la piste d empreinte', $z6, 2, 60, '', 1), @('0-39', ((0..39) -join ','), 2, 40, '', 1), @('rapide', '0,20,40,60,79', 2, 40, '', 1), @('aucun cylindre', '', 2, 40, '', 0))) {
        Reset-Pk 3 $c[2]; $txtAlCyls.Text = $c[1]; $script:PkRep[$H80] = 'alt'
        $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'essai.ipf' 5 $(if ($c[4]) { New-FkWf 'mesure' 'defaut' } else { $null }) $c[3]; $btnAlStart.PerformClick()
        if (@($script:FkAsk).Count -ne $c[5]) { $b4 += "$($c[0]) : $(@($script:FkAsk).Count) question(s)" }
    }
    Chk 'Q4' ($b4.Count -eq 0) "selection suffisante (piste d empreinte, 24 pistes par tete a apprendre, 6 par zone) : aucune question ; une tete, une zone ou la piste d empreinte en moins : question ; ecarts : $(if ($b4.Count) { $b4 -join ' | ' } else { 'aucun' })"
    Reset-Pk; $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'essai.ipf' 5; $script:Lang = 'en'; $btnAlStart.PerformClick(); $q = @($script:FkAsk)[0]; $script:Lang = 'fr'
    $e5 = "$($q.Heading) / $($q.Text) / $($q.Go) / $($q.Alt)"
    Reset-Pk; $m = New-PkMem 'essai.ipf' 5; $m.H['0'] = $null; $m.H['1'] = $null; $m.Pat.KL = $null; $script:LastTargetWrites['ALPHA>BETA'] = $m; $btnAlStart.PerformClick()
    Chk 'Q5' ($e5.StartsWith('Measure all 80 cylinders to learn the table? / Disks written for drive BETA whose measurement can teach it the pattern table:') -and $e5.EndsWith(' / Measure all 80 cylinders / Keep my selection') -and $e5 -notmatch 'écrit|sélection|lecteur' -and @($script:PkRun).Count -eq 1) "anglais ; memoire illisible : la mesure part quand meme (« $(Get-FkLog) »)"
} catch { Chk 'Q2' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- R : refus, fenetre et remede'
try {
    $br = @(); $NV = 'lecteur BETA.'
    # nom ; pistes mesurees ; preparation ; fenetre ; debut ; fin
    $full = 0..79
    foreach ($c in @(@('Standard', $STD, { }, 1, "$($PRE)trop peu de pistes saines par ", $RxM), @('non saines', $full, { foreach ($x in 50..59) { $am["$x.0"].Level = 3 } }, 1, "$($PRE)10 piste(s) non saine(s), 8 au plus.", $RxB),
                     @('courbe refaite', $full, { $script:DriveCurves['ALPHA>BETA|std_h1'].Date = '20/12/2026 09:00' }, 1, "$($PRE)table ou courbe changée depuis l'écriture.", $RxE),
                     @('tetes corrigees en entier', $full, { foreach ($h in '0', '1') { $m.H[$h].Zones = [int[]]@(0..79) } }, 1, 'Table par motif, tête 0 non apprise : corrigée au contrôle', "dans la page « Paramètres », puis réécrivez l'image."),
                     @('piste d empreinte non mesuree', $STD, { $m.FpTn = 42; $script:FkDisk = '' }, 1, "$($PRE)la piste 21.0, qui permet de reconnaître la disquette de l'écriture du ", "choisissez « Complet (0-79) » et les têtes 0+1 dans l'onglet « Qualité & alignement », puis mesurez-la de nouveau avec le lecteur BETA."),
                     @('la meme dans Older', $STD, { $m.FpTn = 42; $n = New-PkMem 'neuve.ipf' 0; $n.FkOther = $true; $n.Older = @($m); $script:LastTargetWrites['ALPHA>BETA'] = $n; $script:FkDisk = '' }, 1, "$($PRE)la piste 21.0, ", $NV),
                     @('piste d empreinte illisible', $STD, { $script:FkDisk = '' }, 1, "$($PRE)la piste 20.0, qui permet de reconnaître la disquette de l'écriture du ", "n'a pas pu être lue. Si c'est cette disquette, mesurez-la de nouveau avec le lecteur BETA ; si cette piste reste illisible, réécrivez l'image en « Soignée » sur une autre disquette, mesurée avant l'écriture."),
                     @('sans empreinte', $STD, { $m.Fp = $null }, 1, "$($PRE)disquette non reconnue : la dernière écriture pour ce lecteur, du ", "« Contrôler toutes les pistes » coché, disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA."),
                     @('sans empreinte, table en place', $STD, { $m.Fp = $null; $script:PatternTables[$TK] = New-PkTable }, 0, "$($PRE)disquette non reconnue : la dernière écriture", $NV),
                     @('Standard, table sans la derniere zone', $STD, { $script:PatternTables[$TK] = New-PkTable; $script:PatternTables[$TK].D.Remove('0.3') }, 1, "$($PRE)trop peu de pistes saines par ", $RxM),
                     @('autre disquette', $STD, { $script:FkDisk = 'other' }, 0, "Table par motif non apprise : le contenu de la disquette mesurée n'est celui d'aucune des écritures qui attendent leur mesure par le lecteur BETA :`n- ", "disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA."),
                     @('autre disquette, table en place', $full, { $script:FkDisk = 'other'; $script:PatternTables[$TK] = New-PkTable }, 0, "$($PRE)ce n'est pas la disquette d'une écriture gardée en mémoire", ''), @('ne pas apprendre', $full, { $script:PkRep['Apprendre la table par motif ?'] = 'alt' }, 0, "$($PRE)non confirmé. Pour l'apprendre, mesurez de nouveau cette disquette avec le lecteur BETA, puis cliquez sur « Apprendre ».", ''),
                     @('Standard, table en place', $STD, { $script:PatternTables[$TK] = New-PkTable }, 0, "$($PRE)trop peu de pistes saines par ", $RxM), @('non saines, table en place', $full, { $script:PatternTables[$TK] = New-PkTable; foreach ($x in 50..59) { $am["$x.0"].Level = 3 } }, 1, "$($PRE)10 piste(s)", $RxB),
                     @('aucun facteur mesure', $full, { foreach ($h in '0', '1') { $m.Pat.KL[$h] = $false } }, 1, 'Table par motif, tête 0 non apprise : facteur', "disquette mesurée sur l'image à écrire avant l'écriture."),
                     @('le meme, table en place', $full, { foreach ($h in '0', '1') { $m.Pat.KL[$h] = $false }; $script:PatternTables[$TK] = New-PkTable }, 0, 'Table par motif, tête 0 non apprise : facteur', ''),
                     @('ecriture sans Pat', $STD, { $m.Remove('Pat') }, 1, "$($PRE)l'écriture de cette disquette n'a rien gardé pour cela (réglage décoché à ce moment, têtes échangées ou version antérieure).", $RxE),
                     @('la meme, table en place', $STD, { $m.Remove('Pat'); $script:PatternTables[$TK] = New-PkTable }, 0, "$($PRE)l'écriture de cette disquette n'a rien gardé", $RxE))) {
        Reset-Pk; $m = New-PkMem 'essai.ipf' 5; $script:LastTargetWrites['ALPHA>BETA'] = $m; $am = New-PkAmk $c[1]; . $c[2]
        $nt = $script:PatternTables.Count; $r = Invoke-PatternLearn (New-FkRes) $am $P1; $l = Get-FkLog; $nw = @($script:FkMsg).Count
        if ($r -cne 'refused' -or $nw -ne $c[3] -or -not $l.StartsWith($c[4]) -or -not $l.EndsWith($c[5]) -or ($nw -and $l -cne [string]$script:FkMsg[0]) -or $script:Saves -or $script:PatternTables.Count -ne $nt) { $br += "$($c[0]) : $r, $nw fenetre(s) « $l »" }
    }
    Chk 'R1' ($br.Count -eq 0) "refus : raison et remede, en fenetre quand la disquette est reconnue ou que sa piste d empreinte n a pas ete mesuree ; journal seul : autre disquette, « Ne pas apprendre », controle ordinaire avec une table en place ; ecarts : $(if ($br.Count) { $br -join ' | ' } else { 'aucun' })"
    # Une seule tete mesuree : l autre est nommee, dans la question et au journal, et l ecriture attend encore
    Reset-Pk; $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'essai.ipf' 5; $r = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full '0') $P1; $l = @($script:Log.ToArray()); $t = [string]@($script:FkAsk)[0].Text; $w = @(Get-PatternWaiting 'BETA').Count
    $r2 = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1; $w2 = @(Get-PatternWaiting 'BETA').Count
    Chk 'R2' ($r -ceq 'stored' -and $l.Count -eq 2 -and $l[1] -ceq "Table par motif, tête 1 non apprise : trop peu de pistes saines mesurées sur elle (il en faut 24).$RxM" -and $t.StartsWith("Cette mesure n'apprendra pas la tête 1 : trop peu de pistes saines mesurées sur elle.`n`n") -and $w -eq 1 -and $r2 -ceq 'stored' -and $w2 -eq 0) "tete 0 seule mesuree : apprise, l autre dite ($($l[1])) ; ecriture encore en attente ($w), plus apres les deux tetes ($w2)"
    # Disquette que rien ne reconnait : la fenetre ne revient pas a chaque mesure ; une autre ecriture la montre de nouveau
    $b3 = @()
    foreach ($c in @(@('non mesuree', { $script:FkDisk = ''; $m.FpTn = 42 }), @('illisible', { $script:FkDisk = '' }), @('sans empreinte', { $m.Fp = $null }))) {
        Reset-Pk; $n3 = @()
        foreach ($q in 5, 5, 4) { if ($n3.Count -ne 1) { $m = New-PkMem 'essai.ipf' $q; . $c[1]; $script:LastTargetWrites['ALPHA>BETA'] = $m }; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $STD) $P1); $n3 += @($script:FkMsg).Count }
        if (($n3 -join ',') -cne '1,1,2' -or $script:Log.Count -ne 3) { $b3 += "$($c[0]) : $($n3 -join ','), $($script:Log.Count) ligne(s)" }
    }
    Chk 'R3' ($b3.Count -eq 0) "disquette non reconnue, trois mesures : une fenetre par ecriture, une ligne de journal a chaque fois ; ecarts : $(if ($b3.Count) { $b3 -join ' | ' } else { 'aucun' })"
    # Derniere zone de la tete 0 trop peu mesuree : dite dans la question et au journal, l ecriture attend encore
    Reset-Pk; $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'essai.ipf' 5; $am = New-PkAmk $full; foreach ($x in 70..79) { $am.Remove("$x.0") }
    $r = Invoke-PatternLearn (New-FkRes) $am $P1; $l = @($script:Log.ToArray()); $t = [string]@($script:FkAsk)[0].Text; $w = @(Get-PatternWaiting 'BETA').Count; $z = "tête 0, cylindres $($script:PatternZones[3][0])-$($script:PatternZones[3][1])"
    $r2 = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1; $w2 = @(Get-PatternWaiting 'BETA').Count
    Chk 'R4' ($r -ceq 'stored' -and $l.Count -eq 2 -and $l[1] -ceq "Table par motif, $z : non appris, trop peu de pistes saines mesurées dans cette zone (il en faut 6).$RxM" -and $t.StartsWith("Cette mesure n'apprendra pas tout : $z ; trop peu de pistes saines mesurées.`n`n") -and $w -eq 1 -and $r2 -ceq 'stored' -and $w2 -eq 0) "zone manquante nommee ($($l[1])) ; ecriture encore en attente ($w), plus apres la mesure complete ($w2)"
    # « Mesurer les 80 cylindres » choisi, puis disquette qui n est aucune de celles qui attendent : fenetre, a chaque fois ; piste
    # d empreinte illisible : de meme ; « Garder ma selection » : journal seul, comme toute autre mesure
    $b5 = @(); $WN = "Table par motif non apprise : le contenu de la disquette mesurée n'est celui d'aucune des écritures qui attendent leur mesure par le lecteur BETA :`n- {0} : « essai.ipf », écrite par le lecteur ALPHA`nInsérez une de ces disquettes et mesurez-la de nouveau. Si vous n'en avez plus aucune, réécrivez l'image en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA."
    foreach ($c in @(@('autre disquette', 'go', 'other', '1,2', $true), @('illisible', 'go', '', '1,2', $false), @('selection gardee', 'alt', 'other', '0,0', $false), @('reconnue', 'go', 'same', '0,0', $false))) {
        Reset-Pk; $m = New-PkMem 'essai.ipf' 5; $script:LastTargetWrites['ALPHA>BETA'] = $m; $script:PkLearn = $true; $script:FkDisk = $c[2]; $script:PkRep[$H80] = $c[1]; if ($c[0] -ceq 'reconnue') { $script:PkRep['Apprendre la table par motif ?'] = 'alt' }
        $n5 = @(foreach ($q in 1, 2) { $cmbAlPreset.SelectedIndex = 1; $btnAlStart.PerformClick(); @($script:FkMsg).Count }) -join ','
        if ($n5 -cne $c[3] -or $script:PkOut -cne 'refused' -or ($c[4] -and [string]$script:FkMsg[1] -cne ($WN -f $m.Date))) { $b5 += "$($c[0]) : $n5, $($script:PkOut), « $($script:FkMsg -join ' / ') »" }
    }
    # Autre mesure ensuite, sans la question : plus de fenetre ; anglais
    Reset-Pk; $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'essai.ipf' 5; $script:PkLearn = $true; $script:FkDisk = 'other'; $script:Lang = 'en'; $btnAlStart.PerformClick(); $script:Lang = 'fr'; $e5 = [string]@($script:FkMsg)[0]; $script:FkMsg = @(); [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1)
    if (@($script:FkMsg).Count -or -not $e5.StartsWith('Pattern table not learned: the content of the measured disk matches none of the writes waiting for their measurement by drive BETA:') -or $e5 -match 'écrit|disquette') { $b5 += "suite ou anglais : $(@($script:FkMsg).Count), « $e5 »" }
    # « Complet (0-79) », tetes 0+1, choisi d avance, comme le demande l ecran de fin : aucune question, meme fenetre, une fois par
    # ecriture en attente ; journal a chaque fois ; « Standard » garde ensuite : journal seul
    Reset-Pk 2; $m = New-PkMem 'essai.ipf' 5; $script:LastTargetWrites['ALPHA>BETA'] = $m; $script:PkLearn = $true; $script:FkDisk = 'other'; $n6 = @()
    foreach ($q in 1, 2, 3, 4) {
        if ($q -eq 3) { $m2 = New-PkMem 'suite.ipf' 1; $m2.Older = @($m); $script:LastTargetWrites['ALPHA>BETA'] = $m2 }
        if ($q -eq 4) { $script:PkRep[$H80] = 'alt'; $cmbAlPreset.SelectedIndex = 1 }
        $btnAlStart.PerformClick(); $n6 += "$(@($script:FkAsk).Count) $(@($script:FkMsg).Count) $($script:Log.Count)"
    }
    if (($n6 -join ',') -cne '0 1 1,0 1 2,0 2 3,1 2 4' -or [string]$script:FkMsg[0] -cne ($WN -f $m.Date) -or -not ([string]$script:FkMsg[1]).Contains("`n- $($m2.Date) : « suite.ipf », écrite par le lecteur ALPHA`n- $($m.Date) : « essai.ipf »") -or $script:PkRun[0] -cne '80 0+1') { $b5 += "Complet deja choisi : $($n6 -join ','), « $($script:FkMsg -join ' / ') »" }
    Chk 'R5' ($b5.Count -eq 0) "mesure lancee par la question, disquette non reconnue ou illisible : le resultat est montre a chaque fois, avec les disquettes attendues et le remede ; « Complet » choisi d avance : montre une fois par ecriture en attente ($($n6 -join ',')) ; ecarts : $(if ($b5.Count) { $b5 -join ' | ' } else { 'aucun' })"
} catch { Chk 'R1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- S : fin des silences'
try {
    $bs = @(); $LO = "Cochez « Table par motif pour le lecteur cible (images IPF, essai) » dans « Paramètres », puis mesurez de nouveau la disquette : ce réglage est décoché, la table par motif ALPHA → BETA n'apprend rien de cette mesure."
    foreach ($c in @(@('decoche a la mesure', { }, $LO), @('autre disquette', { $script:FkDisk = 'other' }, ''), @('ecriture sans Pat', { $m.Remove('Pat') }, ''), @('courbe refaite', { $script:DriveCurves['ALPHA>BETA|std_h0'].Date = '20/12/2026 09:00' }, ''), @('mesure continue', { $script:AlignLoop = $true }, ''), @('memoire illisible', { $m.H = $null }, ''))) {
        Reset-Pk; $m = New-PkMem 'essai.ipf' 5; $script:LastTargetWrites['ALPHA>BETA'] = $m; Set-Setting 'patternTable' $false; . $c[1]; $r = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1
        if ($r -cne 'off' -or (Get-FkLog) -cne $c[2] -or @($script:FkMsg).Count -or @($script:FkAsk).Count -or $script:PatternTables.Count) { $bs += "$($c[0]) : $r « $(Get-FkLog) »" }
    }
    Chk 'S1' ($bs.Count -eq 0) "reglage decoche a la mesure d une disquette qui attendait : une ligne, rien d autre ; sinon : silence ; ecarts : $(if ($bs.Count) { $bs -join ' | ' } else { 'aucun' })"
    $b2 = @(); $LI = 'Écriture pour le lecteur cible BETA interrompue : elle ne servira pas à recaler la courbe croisée ALPHA → BETA.'
    $LL = 'Réécrivez {0} disquette(s) écrite(s) avant pour le lecteur BETA : la table par motif ne peut plus être apprise de leur écriture actuelle.'
    foreach ($c in @(@('deux en attente et une ADF', @('a.ipf', 'b.ipf', 'c.adf'), { }, 2), @('une', @('a.ipf'), { }, 1), @('aucune ecriture avant', @(), { }, 0), @('ADF seule', @('c.adf'), { }, 0), @('reglage decoche', @('a.ipf'), { Set-Setting 'patternTable' $false }, 0), @('table en place', @('a.ipf'), { $script:PatternTables[$TK] = New-PkTable }, 0))) {
        Reset-Pk; $i = 0; foreach ($n in $c[1]) { $i++; [void](End-PkWrite $n "x$($i)_") }; . $c[2]; $l = End-PkWrite 'coupee.ipf' 'y' $false
        $want = $LI; if ($c[3]) { $want += "`n" + ($LL -f $c[3]) }
        if ($l -cne $want -or $script:LastTargetWrites.Count) { $b2 += "$($c[0]) : « $l »" }
    }
    Reset-Pk; [void](End-PkWrite 'a.ipf' 'x'); $script:Lang = 'en'; $e = End-PkWrite 'coupee.ipf' 'y' $false; $script:Lang = 'fr'; if (-not $e.EndsWith('Rewrite 1 disk(s) written earlier for drive BETA: the pattern table can no longer be learned from their current write.')) { $b2 += "anglais : « $e »" }
    # Cinquieme ecriture : la plus ancienne en attente sort de la memoire (4 au plus par couple), c est dit
    $b5 = @(); $LT = " n'est plus gardée en mémoire (4 au plus par couple de lecteurs) et ne peut plus faire apprendre la table par motif ALPHA → BETA ({0})."
    foreach ($c in @(@('meme famille', 'std', 'std', $true), @('autre famille', 'long', 'std', $true), @('ADF', 'std', 'std', $false), @('reecrite', 'std', 'std', $false), @('table en place', 'std', 'std', $false), @('reglage decoche', 'std', 'std', $false))) {
        Reset-Pk; $f0 = $tw.Fam; $k0 = $rc.XKey; $tw.Fam = $c[1]; $rc.XKey = @{ 0 = "$($c[1])_h0"; 1 = "$($c[1])_h1" }
        [void](End-PkWrite $(if ($c[0] -ceq 'ADF') { 'a1.adf' } else { 'a1.ipf' }) 'k1_'); $d1 = [string]$script:LastTargetWrites['ALPHA>BETA'].Date; $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01'; $tw.Fam = $f0; $rc.XKey = $k0
        foreach ($i in 2..4) { $l = End-PkWrite "a$i.ipf" "k$($i)_"; $script:LastTargetWrites['ALPHA>BETA'].At = "2026-12-20 10:00:0$i"; if ($l.Contains('plus gardée')) { $b5 += "$($c[0]) : dit a l ecriture $i" } }
        if ($c[0] -ceq 'table en place') { $script:PatternTables[$TK] = New-PkTable }; if ($c[0] -ceq 'reglage decoche') { Set-Setting 'patternTable' $false }
        $l = @((End-PkWrite 'a5.ipf' $(if ($c[0] -ceq 'reecrite') { 'k1_' } else { 'k5_' })) -split "`n"); $x = @($l | Where-Object { $_.Contains('plus gardée') })
        $w = $(if ($c[1] -ceq 'std') { "Mesurez la disquette du $d1 (« a5.ipf ») avec le lecteur BETA, pas celle du $d1 (« a1.ipf ») : cette écriture" } else { "Réécrivez « a1.ipf » en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA : l'écriture du $d1" }) + ($LT -f (Get-CalibFamilyName $c[1]))
        if ($c[3] -and ($x.Count -ne 1 -or ($x[0] -replace '\d\d:\d\d', '') -cne ($w -replace '\d\d:\d\d', '')) -or (-not $c[3] -and $x.Count)) { $b5 += "$($c[0]) : « $($x -join ' / ') »" }
        if (@($script:LastTargetWrites['ALPHA>BETA'].Older).Count -ne 3) { $b5 += "$($c[0]) : $(@($script:LastTargetWrites['ALPHA>BETA'].Older).Count) plus anciennes" }
    }
    Chk 'S3' ($b5.Count -eq 0) "cinq ecritures pour le meme couple : la plus ancienne qui attendait est nommee, avec ce qu il faut faire (autre ecriture de la famille, sinon reecrire) ; ADF, disquette reecrite, table en place, reglage decoche : rien ; ecarts : $(if ($b5.Count) { $b5 -join ' | ' } else { 'aucun' })"
    # Fin d une ecriture sans empreinte : la mesure ne la reconnaitra pas
    Reset-Pk; $LN = "Table par motif ALPHA → BETA ($(Get-CalibFamilyName 'std')) : cette écriture ne la fera pas apprendre, car rien ne permettra de reconnaître sa disquette (contrôle après écriture absent ou insuffisant). Réécrivez l'image en « Soignée », « Contrôler toutes les pistes » coché"
    $n1 = (End-PkWrite 'a.ipf' '').Contains($LN); $n2 = (End-PkWrite 'b.ipf' 'x').Contains($LN); $script:PatternTables[$TK] = New-PkTable; $n3 = (End-PkWrite 'a.ipf' '').Contains($LN); $script:PatternTables = @{}; $n4 = (End-PkWrite 'a.adf' '').Contains($LN)
    Chk 'S4' ($n1 -and -not $n2 -and -not $n3 -and -not $n4) "fin d une ecriture sans empreinte : dit qu elle n apprendra rien ($n1) ; avec empreinte, table en place, ADF : rien ($n2, $n3, $n4)"
    Chk 'S2' ($b2.Count -eq 0) "ecriture interrompue : nombre des ecritures precedentes qui attendaient encore leur mesure, rien sans elles ; ecarts : $(if ($b2.Count) { $b2 -join ' | ' } else { 'aucun' })"
} catch { Chk 'S1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- T : « Table apprise »'
try {
    $script:ConfigFile = ''; $bt = @(); $fS = Get-CalibFamilyName 'std'; $fL = Get-CalibFamilyName 'long'
    # tables ; lecteur choisi ; lecteur cible courant ; couple attendu
    foreach ($c in @(@('ALPHA>BETA', 'ALPHA', 'BETA', 'ALPHA>BETA'), @('ALPHA>BETA', 'BETA', '', 'ALPHA>BETA'), @('ALPHA>BETA', 'GAMMA', '', ''), @('ALPHA>BETA', 'ALPHA', '', 'ALPHA>BETA'), @('ALPHA>BETA', 'ALPHA', 'GAMMA', 'ALPHA>BETA'), @('ALPHA>BETA,ALPHA>GAMMA', 'ALPHA', 'GAMMA', 'ALPHA>GAMMA'), @('ALPHA>BETA,ALPHA>GAMMA', 'ALPHA', '', ''),
                     @('ALPHA>BETA,BETA>GAMMA', 'BETA', '', 'BETA>GAMMA'), @('ALPHA>GAMMA,BETA>GAMMA', 'GAMMA', '', ''), @('', 'ALPHA', 'BETA', ''))) {
        Reset-Pk; foreach ($k in @($c[0] -split ',' | Where-Object { $_ })) { $script:PatternTables["$k|std"] = New-PkTable }; if ($c[2]) { $script:TargetDrives[$c[1]] = $c[2] }
        $p = Get-PatternTabPair $c[1]; $gv = ''; if ($p) { $gv = "$($p.Src)>$($p.Tgt)" }; if ($gv -cne $c[3] -or ($p -and $p.Act -cne 'forget')) { $bt += "$($c -join ' ; ') : « $gv »" }
    }
    # Copie de secours seule : « Reprendre… » pour le lecteur qui ecrit comme pour la cible
    Reset-Pk; $script:ConfigFile = 'x'; $script:PatternRescue = @{ Path = 'x.motifs'; Items = @{ 'ALPHA>BETA|long' = @{ Off = ''; Table = @{}; Prev = $null } }; Text = ''; Why = '' }
    $act = @(foreach ($d in 'ALPHA', 'BETA', 'GAMMA') { $p = Get-PatternTabPair $d; if ($p) { "$d $($p.Act)" } else { "$d -" } }) -join ', '
    if ($act -cne 'ALPHA resume, BETA resume, GAMMA -') { $bt += "copie de secours : $act" }
    # Reste d un lecteur supprime dans la copie : ne grise pas le bouton ; couple du magasin avant celui de la seule copie
    $script:PatternRescue.Items['ALPHA>OMEGA|std'] = @{ Off = ''; Table = @{}; Prev = $null }; $p = Get-PatternTabPair 'ALPHA'; if (-not $p -or [string]$p.Tgt -cne 'BETA') { $bt += "lecteur supprime : « $($p.Tgt) »" }
    $script:PatternTables['ALPHA>GAMMA|std'] = New-PkTable; $p = Get-PatternTabPair 'ALPHA'; if (-not $p -or [string]$p.Tgt -cne 'GAMMA' -or $p.Act -cne 'forget') { $bt += "magasin d abord : « $($p.Tgt) $($p.Act) »" }
    $script:ConfigFile = ''; $script:PatternRescue = $null
    $s = @(foreach ($d in 'ALPHA', 'BETA', 'GAMMA') { Reset-Pk; $cmbDrive.Text = $d; $script:PatternTables[$TK] = New-PkTable; Get-PatternStateText })
    if ($s[0] -cne "ALPHA → BETA : $fS, 8 zone(s), apprise le 20/12/2026`nALPHA → BETA : $fL, aucune" -or $s[1] -cne $s[0] -or $s[2] -cne $s[0]) { $bt += "texte : « $($s -join ' // ') »" }
    $script:PatternTables = @{}; if ((Get-PatternStateText) -cne 'aucune') { $bt += 'sans table' }
    Chk 'T1' ($bt.Count -eq 0) "etat identique quel que soit le lecteur choisi, famille manquante dite ; bouton : couple du lecteur qui ecrit, sinon seul couple dont il est la cible, sinon grise ; ecarts : $(if ($bt.Count) { $bt -join ' | ' } else { 'aucun' })"
} catch { Chk 'T1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- W : ecran de fin'
try {
    function Update-WrSteps($r) { }; function Update-WrPage { }; function Test-OpIdle { return $true }
    $tabs = @{ SelectedTab = $null }; $tabWr = @{}
    function Invoke-PkEnd([scriptblock]$write, [int]$level = 0, [bool]$stopped = $false, [string]$lang = 'fr') {
        # Suivi de la page, fin de l ecriture ($write), bilan du controle, puis vraie Update-WrRun : conseil de l ecran de fin
        $script:WrRun = @{ Sel = @{ Title = 'Essai'; DiskNo = 0; DiskTot = 0 }; Start = (Get-Date); Drive = 'ALPHA'; Target = 'BETA'; Last = $null; Done = $false }; $script:WrView = 'run'; $script:WrResult = $null; $script:OpOverride = $null; $script:WriteProg = $null; $script:Lang = $lang
        [void](. $write)
        $script:LibOpLast = @{ Written = $true; Stopped = $stopped; Refused = $false }; $script:WriteProgLast = @{ Ok = (-not $stopped) }
        $script:LastCheck = $(if ($stopped) { $null } else { @{ Level = $level; Measured = 160; Healthy = 160; Short = '160/160'; Score = $null; ScoreLvl = 0; Rewrites = 0; Map = @{} } })
        Update-WrRun; $script:Lang = 'fr'; $script:LastCheck = $null
        return [string]$script:WrResult.Advice
    }
    $LA = "Avant de rendre le lecteur BETA, mesurez cette disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle peut faire apprendre la table par motif, qu'emploieront les écritures « Soignée » suivantes pour ce lecteur."
    $LC = "Avant de rendre le lecteur BETA, mesurez cette disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle peut compléter la table par motif, à laquelle il manque : tête 0, cylindres 65-79."
    $bw = @()
    foreach ($c in @(@('aucune table', { End-PkWrite 'a.ipf' 'x' }, 0, $LA), @('table partielle', { $script:PatternTables[$TK] = New-PkTable; $script:PatternTables[$TK].D.Remove('0.3'); End-PkWrite 'a.ipf' 'x' }, 0, $LC),
                     @('table complete', { $script:PatternTables[$TK] = New-PkTable; End-PkWrite 'a.ipf' 'x' }, 0, ''), @('ADF', { End-PkWrite 'a.adf' 'x' }, 0, ''), @('sans empreinte', { End-PkWrite 'a.ipf' '' }, 0, ''), @('reglage decoche', { Set-Setting 'patternTable' $false; End-PkWrite 'a.ipf' 'x' }, 0, ''),
                     @('a verifier', { End-PkWrite 'a.ipf' 'x' }, 2, $LA), @('a verifier, table complete', { $script:PatternTables[$TK] = New-PkTable; End-PkWrite 'a.ipf' 'x' }, 2, ''), @('a refaire', { End-PkWrite 'a.ipf' 'x' }, 3, ''), @('memoire d une ecriture plus ancienne', { $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'a.ipf' 60 }, 0, ''))) {
        Reset-Pk; $a = Invoke-PkEnd $c[1] $c[2]
        if (-not $a -or ($c[3] -and -not $a.EndsWith("`n" + $c[3])) -or (-not $c[3] -and $a.Contains('Avant de rendre'))) { $bw += "$($c[0]) : « $a »" }
    }
    Reset-Pk; $e = Invoke-PkEnd { End-PkWrite 'a.ipf' 'x' } 0 $false 'en'; if (-not $e.EndsWith('Before returning drive BETA, measure this disk with it in "Quality & alignment" ("Full (0-79)", heads 0+1): it can teach the pattern table, which the next "Careful" writes for this drive will use.')) { $bw += "anglais : « $e »" }
    Chk 'W1' ($bw.Count -eq 0) "ecriture reussie ou a verifier pour un lecteur cible : l ecran de fin dit de la mesurer avec lui pour apprendre la table, ou la completer (partie manquante nommee) ; rien quand la mesure n apprendrait rien ; ecarts : $(if ($bw.Count) { $bw -join ' | ' } else { 'aucun' })"
    # Ecritures en attente perdues : a l ecran de fin de l ecriture qui les a retirees
    $b2 = @(); Reset-Pk; [void](End-PkWrite 'a.ipf' 'x1_'); [void](End-PkWrite 'b.ipf' 'x2_'); $a = Invoke-PkEnd { End-PkWrite 'coupee.ipf' 'y' $false } 0 $true
    if ([string]$script:WrResult.Kind -cne 'stop' -or -not $a.EndsWith("`nRéécrivez 2 disquette(s) écrite(s) avant pour le lecteur BETA : la table par motif ne peut plus être apprise de leur écriture actuelle.")) { $b2 += "interrompue : $($script:WrResult.Kind), « $a »" }
    Reset-Pk; $a = Invoke-PkEnd { End-PkWrite 'coupee.ipf' 'y' $false } 0 $true; if ($a -cne "Pour écrire la disquette entière, relancez l'écriture.") { $b2 += "interrompue, rien en attente : « $a »" }
    Reset-Pk; foreach ($i in 1..4) { [void](End-PkWrite "a$i.ipf" "k$($i)_"); $script:LastTargetWrites['ALPHA>BETA'].At = "2026-12-20 10:00:0$i" }
    $a = Invoke-PkEnd { End-PkWrite 'a5.ipf' 'k5_' }; if (-not $a.Contains($LA) -or -not $a.Contains("(« a1.ipf ») : cette écriture n'est plus gardée en mémoire (4 au plus par couple de lecteurs)")) { $b2 += "cinquieme ecriture : « $a »" }
    # Ecriture suivante lancee de l onglet « Ecriture » : l ecran de fin precedent ne change pas
    $script:WrRun.PatNote = $null; $script:Log.Clear(); [void](End-PkWrite 'coupee.ipf' 'y' $false); if ($script:WrRun.PatNote -or -not (Get-FkLog).Contains('ne peut plus être apprise de leur écriture')) { $b2 += 'onglet Ecriture' }
    $script:WrRun = $null; $script:WrResult = $null
    Chk 'W2' ($b2.Count -eq 0) "ecritures en attente retirees par une interruption ou par la limite de quatre : dites a l ecran de fin, pas seulement au journal ; ecarts : $(if ($b2.Count) { $b2 -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; $script:WrRun = $null; Chk 'W1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

'--- N : textes montres dans les pages'
try {
    # Etiquettes reelles de 520 et 530, lien et cadre voisins ; tableau de la page « Qualite » dans une page de 340 px
    foreach ($x in @(@('520-ui-ecriture.ps1', 'lblWPat|lnkWAdv\b(?!\.Add_|\.Name = .*Click)'), @('530-ui-onglets-techniques.ps1', 'lblAlPat|script:AlTableBottomGap|script:AlTableMinH'))) {
        $gu = Join-Path $here "gen-parcours-$($x[0])"; $l = @((Get-Ast (Join-Path $mods $x[0])).EndBlock.Statements | ForEach-Object { $_.Extent.Text } | Where-Object { $_ -match "^\`$($($x[1]))" })
        [System.IO.File]::WriteAllText($gu, (($l -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true))); . $gu
    }
    $gu = Join-Path $here 'gen-parcours-place.ps1'; $l = @((Get-Ast (Join-Path $mods '145-fn-onglet-ecriture.ps1')).EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $_.Name -ceq 'Set-PatternWLayout' } | ForEach-Object { $_.Extent.Text })
    [System.IO.File]::WriteAllText($gu, (($l -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true))); . $gu
    $grpWAdv = New-Object System.Windows.Forms.GroupBox; $grpWAdv.SetBounds(10, 367, 762, 306)
    $pnQ = New-Object System.Windows.Forms.Panel; $pnQ.Size = New-Object System.Drawing.Size(788, 340); $lvAl = New-Object System.Windows.Forms.ListView; $lvAl.SetBounds(10, 166, 768, 168); $pnQ.Controls.Add($lvAl); if ($lblAlPat) { $pnQ.Controls.Add($lblAlPat) }
    $txtWFile = New-Object System.Windows.Forms.TextBox; $txtWFile.Text = 'a.ipf'; $script:WPlanCur = $null
    # Source d avant l etape 12j (contre-epreuve) : etiquettes et fonctions absentes ; chaque essai doit alors echouer de lui-meme
    if (-not $lblWPat) { $lblWPat = New-Object System.Windows.Forms.Label }; if (-not $lblAlPat) { $lblAlPat = New-Object System.Windows.Forms.Label }
    if (-not (Get-Command 'Update-PatternNotes' -ErrorAction SilentlyContinue)) { function Update-PatternNotes { }; function Clear-PatternNotes { } }
    function Reset-Pn { Reset-Pk; $script:PatternSaid = @{}; $script:PatternEnd = $null; $script:PatternNote = ''; $script:WrRun = $null; $script:Restore = $null; $script:WPlanCur = $null; $txtWFile.Text = 'a.ipf'; Update-PatternNotes }
    function Get-PnText { return "$($lblWPat.Text)|$($lblAlPat.Text)" }
    $bn = @(); $LL2 = 'Réécrivez 2 disquette(s) écrite(s) avant pour le lecteur BETA : la table par motif ne peut plus être apprise de leur écriture actuelle.'
    $LS = "Avant de rendre le lecteur BETA, mesurez avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) les disquettes qui peuvent encore faire apprendre la table par motif :"
    function Get-PnWait([string[]]$img) { return ($LS + (@($img | ForEach-Object { "`n- <d> : « $_ », écrite par le lecteur ALPHA" }) -join '')) }
    function Get-PnBoth { $a = $lblWPat.Text; $q = [string]$lblAlPat.Text; foreach ($x in @(([string]$lblAlPat.Tag) -split "`n" | Where-Object { $_ })) { if ($q.StartsWith("$x`n")) { $q = $q.Substring($x.Length + 1); break } }; if ($a -cne $q) { return "differents : $a // $q" }; return ($a -replace '(?<=^|\n- |celle du |écriture du )\d\d/\d\d/\d{4} \d\d:\d\d', '<d>') }
    function Get-PnRedoLine([string]$img, [string]$tgt = 'BETA') { return "Réécrivez « $img » sur une autre disquette, en « Soignée », disquette mesurée avant l'écriture : l'écriture du <d> était à refaire. Si vous avez encore le lecteur $tgt, mesurez ensuite cette disquette avec lui : elle peut faire apprendre ou compléter la table par motif." }   # etape 12u
    foreach ($c in @(@('aucune table', { End-PkWrite 'a.ipf' 'x' }, $LA), @('table partielle', { $script:PatternTables[$TK] = New-PkTable; $script:PatternTables[$TK].D.Remove('0.3'); End-PkWrite 'a.ipf' 'x' }, $LC), @('table complete', { $script:PatternTables[$TK] = New-PkTable; End-PkWrite 'a.ipf' 'x' }, ''),
                     @('ADF', { End-PkWrite 'a.adf' 'x' }, ''), @('sans empreinte', { End-PkWrite 'a.ipf' '' }, ''), @('reglage decoche', { Set-Setting 'patternTable' $false; End-PkWrite 'a.ipf' 'x' }, ''), @('restauration', { $script:Restore = @{}; End-PkWrite 'a.ipf' 'x' }, ''),
                     @('page « Ecrire »', { $script:WrRun = @{ Done = $false; Start = (Get-Date) }; End-PkWrite 'a.ipf' 'x' }, (Get-PnWait 'a.ipf')), @('interrompue', { [void](End-PkWrite 'b.ipf' 'x1_'); [void](End-PkWrite 'c.ipf' 'x2_'); End-PkWrite 'a.ipf' 'y' $false }, $LL2), @('interrompue, rien en attente', { End-PkWrite 'a.ipf' 'y' $false }, ''))) {
        Reset-Pn; [void](. $c[1]); $t = Get-PnBoth; if ($t -cne $c[2] -or @($script:FkAsk).Count -or @($script:FkMsg).Count) { $bn += "$($c[0]) : « $t »" }
    }
    # Cinquieme ecriture ; nouvelle ecriture lancee ; reglage decoche puis recoche ; table apprise
    Reset-Pn; foreach ($i in 1..4) { [void](End-PkWrite "a$i.ipf" "k$($i)_"); $script:LastTargetWrites['ALPHA>BETA'].At = "2026-12-20 10:00:0$i" }; [void](End-PkWrite 'a5.ipf' 'k5_'); $t = $lblWPat.Text
    if (-not $t.StartsWith($LA + "`n") -or -not $t.Contains("(« a1.ipf ») : cette écriture n'est plus gardée en mémoire (4 au plus par couple de lecteurs)") -or (Get-PnBoth).StartsWith('differents')) { $bn += "cinquieme : « $t »" }
    Set-Setting 'patternTable' $false; Update-PatternNotes; $t0 = Get-PnText; Set-Setting 'patternTable' $true; Update-PatternNotes; if ($t0 -cne '|' -or $lblWPat.Text -cne $t) { $bn += "reglage : « $t0 »" }
    $script:LastTargetWrites = @{}; Clear-PatternNotes; if ((Get-PnText) -cne '|') { $bn += 'nouvelle ecriture' }   # rien n attend plus : N7 pour le reste
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x'); [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1); if ($script:PatternTables.Count -ne 1 -or (Get-PnText) -cne '|') { $bn += "apprise : « $(Get-PnText) »" }
    $gp = (Get-Ast (Join-Path $mods '143-fn-table-motif.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -ceq 'Get-PatternPlan' }, $true)[0].Extent.Text
    $i1 = $gp.IndexOf('Clear-PatternNotes'); if ($i1 -lt 0 -or $i1 -gt $gp.IndexOf('if (-not (Test-PatternOn)) { return $r }')) { $bn += 'lancement d une ecriture : textes gardes' }
    Reset-Pn; $script:Lang = 'en'; [void](End-PkWrite 'a.ipf' 'x'); $script:Lang = 'fr'; if (-not $lblWPat.Text.StartsWith('Before returning drive BETA, measure this disk with it')) { $bn += 'anglais' }
    Chk 'N1' ($bn.Count -eq 0) "fin d une ecriture de l onglet « Ecriture » : mesure a faire et disquettes perdues dites dans l onglet et dans la page « Qualite », sans fenetre ; rien quand la mesure n apprendrait rien ; depuis la page « Ecrire » : la disquette nommee ; effacees par la suite ; ecarts : $(if ($bn.Count) { $bn -join ' | ' } else { 'aucun' })"

    # Annonce de l ecriture suivante, et place des etiquettes
    $bp = @(); Reset-Pn; if ($lblWPat.Visible -or $grpWAdv.Top -ne 367 -or $lblAlPat.Visible -or $lvAl.Bottom -ne 334) { $bp += "sans texte : cadre a $($grpWAdv.Top), tableau jusqu a $($lvAl.Bottom)" }
    $script:WPlanCur = @{ Learn = 'ANNONCE' }; Update-PatternNotes; $a1 = Get-PnText; [void](End-PkWrite 'a.ipf' 'x'); Update-PatternNotes; $a2 = $lblWPat.Text; $txtWFile.Text = 'b.ipf'; Update-PatternNotes; $a3 = $lblWPat.Text
    if ($a1 -cne 'ANNONCE|' -or $a2 -cne $LA -or $a3 -cne "$LA`nANNONCE") { $bp += "annonce : « $a1 », « $a2 », « $a3 »" }
    $hp = $lblWPat.GetPreferredSize((New-Object System.Drawing.Size($lblWPat.Width, 0))).Height; $hq = $lblAlPat.GetPreferredSize((New-Object System.Drawing.Size($lblAlPat.Width, 0))).Height
    if ($lblWPat.Height -ne $hp -or $lblWPat.Top -lt $lnkWAdv.Top + 20 -or $grpWAdv.Top -lt $lblWPat.Bottom + 4 -or $lblAlPat.Height -ne $hq -or $lblAlPat.Bottom -ne 334 -or $lvAl.Bottom -ge $lblAlPat.Top) { $bp += "avec texte : $($lblWPat.Bounds), $($grpWAdv.Top) ; $($lblAlPat.Bounds), $($lvAl.Bottom)" }
    $h1 = $lblWPat.Height; $lblWPat.Width = 400; if ($lblWPat.Height -le $h1 -or $grpWAdv.Top -lt $lblWPat.Bottom + 4) { $bp += 'page plus etroite' }
    Chk 'N2' ($bp.Count -eq 0) "annonce avant l ecriture, cachee pour la meme image tant que sa disquette attend ; textes entiers, rien ne se recouvre, places de depart sans texte ; ecarts : $(if ($bp.Count) { $bp -join ' | ' } else { 'aucun' })"

    # Place comptee (journal affiche : pages de 301 et 266 px ; carte haute et guide : 220, 196 et 180 px) et texte le plus long :
    # tableau jamais recouvert, sa hauteur minimale gardee tant qu une ligne de texte tient avec elle, texte entier en infobulle
    $bh = @(); Reset-Pn; $script:PatternNote = (T "Écrivez une image IPF en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur {0} : aucune écriture pour lui n'est gardée en mémoire, cette mesure n'apprend pas la table par motif.") -f 'BETA'; foreach ($i in 1..5) { [void](End-PkWrite "a$i.ipf" "k$($i)_"); $script:LastTargetWrites['ALPHA>BETA'].At = "2026-12-20 10:00:0$i" }
    $script:PatternEnd = @{ Text = ("$LA`n" + (@(1..2 | ForEach-Object { 'Table par motif ALPHA → BETA : une disquette ne peut plus la faire apprendre. Mesurez plutôt la suivante avec le lecteur BETA.' }) -join "`n")); Wait = $true; Img = 'a.ipf' }
    $one = $lblAlPat.Font.Height + $lblAlPat.Padding.Vertical
    foreach ($hp in 700, 301, 266, 220, 196, 180, 301, 700) {
        $pnQ.Height = $hp; Update-PatternNotes; $txt6 = [string]$lblAlPat.Text; $tt = [string]$tip.GetToolTip($lblAlPat); $av = $hp - 6 - $lvAl.Top; $see = [bool]$lblAlPat.Visible
        if ($txt6.Length -lt 400) { $bh += "$hp : texte court" }
        if ($see -ne ($av -ge $one + 6)) { $bh += "$hp : visible $see" }
        if ($see -and ($lblAlPat.Top -lt $lvAl.Bottom -or $lblAlPat.Bottom -ne $hp - 6 -or $lblAlPat.Height -lt $one)) { $bh += "$hp : $($lblAlPat.Bounds), tableau $($lvAl.Bounds)" }
        if (-not $see -and $lvAl.Bottom -ne $hp - 6) { $bh += "$hp : sans texte, tableau $($lvAl.Bounds)" }
        if ($see -and $lvAl.Height -lt [math]::Min(90, $av - $one - 6)) { $bh += "$hp : tableau de $($lvAl.Height) px" }
        if ($hp -eq 700) { $lblAlPat.AutoEllipsis = $false; if ($tt -or $lblAlPat.Height -ne $lblAlPat.GetPreferredSize((New-Object System.Drawing.Size($lblAlPat.Width, 0))).Height) { $bh += "$hp : coupe" } } elseif ($tt -cne $txt6 -or ($see -and -not $lblAlPat.AutoEllipsis)) { $bh += "$hp : infobulle « $tt »" }
    }
    Reset-Pn; if ([string]$tip.GetToolTip($lblAlPat) -or $lblAlPat.Visible) { $bh += 'texte efface' }; $pnQ.Height = 340; Set-QualityTableHeight; if ($lvAl.Bottom -ne 334) { $bh += "place de depart : $($lvAl.Bounds)" }
    Chk 'N6' ($bh.Count -eq 0) "page « Qualite » courte et texte long : le tableau garde sa place, le texte ne le recouvre jamais et reste entier en infobulle ; page haute : texte entier ; ecarts : $(if ($bh.Count) { $bh -join ' | ' } else { 'aucun' })"

    # Mesure sans effet sur la table : dite dans la page, a chaque fois, et effacee par la mesure suivante
    $bm = @(); $LM = "Écrivez une image IPF en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA : aucune écriture pour lui n'est gardée en mémoire, cette mesure n'apprend pas la table par motif."
    foreach ($c in @(@('reglage decoche', { $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'a.ipf' 5; Set-Setting 'patternTable' $false }, $LO), @('aucune ecriture', { }, $LM), @('aucune ecriture, reglage decoche', { Set-Setting 'patternTable' $false }, ''), @('tables apprises', { foreach ($f in 'std', 'long') { $e = New-PkTable; $e.XKey = @{ '0' = "$($f)_h0"; '1' = "$($f)_h1" }; $script:PatternTables["ALPHA>BETA|$f"] = $e } }, ''),
                     @('lecteur sans calibration de cible', { $res.Ctx.Drive = 'GAMMA' }, ''), @('lecteur qui ecrit', { $res.Ctx.Drive = 'ALPHA' }, ''), @('mesure continue', { $script:AlignLoop = $true }, ''), @('controle apres ecriture', { $res.Kind = 'check' }, ''))) {
        Reset-Pn; $res = New-FkRes; . $c[1]; $q = @(foreach ($i in 1, 2) { [void](Invoke-PatternLearn $res (New-PkAmk $full) $P1); [string]$lblAlPat.Text })
        if ($q[0] -cne $c[2] -or $q[1] -cne $c[2] -or $lblWPat.Text -or @($script:FkMsg).Count -or @($script:FkAsk).Count) { $bm += "$($c[0]) : « $($q -join ' » puis « ') »" }
    }
    Reset-Pn; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1); $r = New-FkRes; $r.Ctx.Drive = 'GAMMA'; [void](Invoke-PatternLearn $r (New-PkAmk $full) $P1); if ($lblAlPat.Text) { $bm += 'mesure suivante' }
    Reset-Pn; $script:Lang = 'en'; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1); $script:Lang = 'fr'; if ($lblAlPat.Text -cne 'Write an IPF image with "Careful", with the disk measured before the write, then measure it with drive BETA: no write for that drive is kept in memory, this measurement does not learn the pattern table.') { $bm += "anglais : « $($lblAlPat.Text) »" }
    Chk 'N3' ($bm.Count -eq 0) "mesure par le lecteur cible sans effet sur la table (reglage decoche, aucune ecriture en memoire) : dite dans la page avec le remede, sans fenetre ; mesure sans rapport avec la table : rien ; ecarts : $(if ($bm.Count) { $bm -join ' | ' } else { 'aucun' })"

    # Disquette « a refaire » : n attend aucune mesure, ni perdue, ni proposee ; marque gardee par la configuration
    $br = @(); Reset-Pn; [void](End-PkWrite 'r.ipf' 'r_'); $m = $script:LastTargetWrites['ALPHA>BETA']; $w0 = @(Get-PatternWaiting 'BETA').Count; $m.Pat.Redo = $true; $w1 = @(Get-PatternWaiting 'BETA').Count
    $btnAlStart.PerformClick(); $l = End-PkWrite 'y.ipf' 'y' $false; if ($w0 -ne 1 -or $w1 -ne 0 -or @($script:FkAsk).Count -or $l.Contains('ne peut plus être apprise') -or $lblWPat.Text) { $br += "attente $w0 puis $w1, « $l », « $($lblWPat.Text) »" }
    Reset-Pn; foreach ($i in 1..4) { [void](End-PkWrite "a$i.ipf" "k$($i)_"); $script:LastTargetWrites['ALPHA>BETA'].At = "2026-12-20 10:00:0$i"; if ($i -eq 1) { $script:LastTargetWrites['ALPHA>BETA'].Pat.Redo = $true } }; $l = End-PkWrite 'a5.ipf' 'k5_'; if ($l.Contains('plus gardée')) { $br += 'cinquieme ecriture' }
    foreach ($q in 0, 0.5) { foreach ($rd in $true, $false) {
        $m = New-PkMem 'a.ipf'; if ($q) { $e = New-PkTable; $tb = @{}; foreach ($h in 0, 1) { $tb[$h] = New-PatternTab $e $h }; $m.Pat = New-PatternWriteMem @{ 0 = $true; 1 = $true } $q $tb @{ 0 = ''; 1 = '' } }
        if ($rd) { $m.Pat.Redo = $true }; $j = ConvertTo-PatternMemCfg $m.Pat | ConvertTo-Json -Depth 12; $p = ConvertFrom-PatternMemCfg ($j | ConvertFrom-Json); if ([bool]$p.Redo -ne $rd -or $j.Contains('redo') -ne $rd -or [double]$p.Q -ne $q) { $br += "configuration, part $q, $rd" }
    } }
    Reset-Pn; [void](End-PkWrite 'r.ipf' 'r_'); $script:LastTargetWrites['ALPHA>BETA'].Pat.Redo = $true; if ((Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1) -cne 'stored') { $br += 'mesuree quand meme' }
    # Fin d une ecriture « a refaire » : la mesure n est pas demandee
    Reset-Pn; $m = New-TargetWriteMemory $tw (New-FkWf) $xp $rc $true '' 'a.ipf' @(0, 1) $true 160 $null $null; Set-TargetWritePending $m; foreach ($c in 0..79) { foreach ($h in 0, 1) { $m.Written["$c.$h"] = $true } }; $m.Fp = [string[]]@(1..8 | ForEach-Object { "z$_" }); $m.FpTn = 40; $m.FpCell = 2000.0; $m.Pat.Redo = $true; Complete-TargetWriteMemory $true; if ((Get-PnText) -cne '|') { $br += "fin : « $(Get-PnText) »" }
    Chk 'N4' ($br.Count -eq 0) "disquette « a refaire » : pas en attente de mesure, ni citee comme perdue, ni proposee ; elle apprend encore si vous la mesurez ; ecarts : $(if ($br.Count) { $br -join ' | ' } else { 'aucun' })"

    # « Garder ma selection » : une fois par ecriture en attente et par seance ; « Mesurer » et fenetre fermee : la question reste
    $bk = @(); Reset-Pn; $script:PkRep[$H80] = 'alt'; $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'a.ipf' 9; $n = @(foreach ($i in 1..4) { if ($i -eq 3) { $m2 = New-PkMem 'b.ipf' 5; $m2.Older = @($script:LastTargetWrites['ALPHA>BETA']); $script:LastTargetWrites['ALPHA>BETA'] = $m2 }; $btnAlStart.PerformClick(); @($script:FkAsk).Count }) -join ','
    if ($n -cne '1,1,2,2' -or @($script:PkRun).Count -ne 4 -or -not ([string]$script:FkAsk[1].Text).Contains('« a.ipf »')) { $bk += "gardee : $n, $(@($script:PkRun).Count) mesures" }
    foreach ($a in 'go', 'close') { Reset-Pn; $script:PkRep[$H80] = $a; $script:LastTargetWrites['ALPHA>BETA'] = New-PkMem 'a.ipf' 9; $n = @(foreach ($i in 1, 2) { $cmbAlPreset.SelectedIndex = 1; $btnAlStart.PerformClick(); @($script:FkAsk).Count }) -join ','; if ($n -cne '1,2') { $bk += "$a : $n" } }
    Chk 'N5' ($bk.Count -eq 0) "« Garder ma selection » : la question ne revient que pour une nouvelle ecriture en attente ; ecarts : $(if ($bk.Count) { $bk -join ' | ' } else { 'aucun' })"

    # Etape 12l. Source d avant (contre-epreuve) : fonctions absentes, chaque essai doit echouer de lui-meme
    foreach ($n in 'Update-PatternNext', 'Get-PatternRedo', 'Get-PatternStillEnd', 'Update-PatternEarly') { if (-not (Get-Command $n -ErrorAction SilentlyContinue)) { Set-Item -Path "function:script:$n" -Value { } } }
    function End-PnRedo([string]$img, [string]$fp, [scriptblock]$do = { $m.Pat.Redo = $true }) {
        # Fin reelle d une ecriture dont la memoire est changee par $do avant la fin ($m) : a refaire, sans facteur mesure
        $m = New-TargetWriteMemory $tw (New-FkWf) $xp $rc $true '' $img @(0, 1) $true 160 $null $null; Set-TargetWritePending $m; foreach ($c in 0..79) { foreach ($h in 0, 1) { $m.Written["$c.$h"] = $true } }
        $m.Fp = [string[]]@(1..8 | ForEach-Object { "$fp$_" }); $m.FpTn = 40; $m.FpCell = 2000.0; . $do; $script:Log.Clear(); Complete-TargetWriteMemory $true
    }
    function Set-PnFam([string]$f) { $tw.Fam = $f; $rc.XKey = @{ 0 = "$($f)_h0"; 1 = "$($f)_h1" } }
    $LK = "Réécrivez « a.ipf » en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA : l'écriture qui vient de finir est à refaire, et elle remplace en mémoire celle du <d>, même faite sur une autre disquette, qui pouvait faire apprendre la table par motif."
    $b7 = @(); $wA = Get-PnWait 'a.ipf'; $wG = (Get-PnWait 'g.ipf').Replace('BETA', 'GAMMA'); $LG = $LA.Replace('BETA', 'GAMMA')
    function End-PnGamma([string]$img, [bool]$redo = $false) {
        # Fin reelle d une ecriture pour un second lecteur cible, GAMMA
        foreach ($k in 'std_h0', 'std_h1') { $script:DriveCurves["ALPHA>GAMMA|$k"] = @{ Drive = 'ALPHA'; Target = 'GAMMA'; Date = $XD; Spec = '0=60:40=44'; Family = ''; Calc = $script:CalibCalc } }
        $tw.Tgt = 'GAMMA'; try { if ($redo) { End-PnRedo $img 'g_' } else { [void](End-PkWrite $img 'g_') } } finally { $tw.Tgt = 'BETA' }
    }
    foreach ($c in @(@('saine puis a refaire', { End-PnRedo 'b.ipf' 'r_' }, $wA), @('saine puis non mesuree avant', { End-PnRedo 'b.ipf' 'r_' { $m.Pat.KL = @{ '0' = $false; '1' = $false } } }, $wA), @('saine puis ADF', { [void](End-PkWrite 'b.adf' 'r_') }, $wA), @('saine puis saine', { [void](End-PkWrite 'b.ipf' 'r_') }, $LA),
                     @('meme contenu reecrit, a refaire', { End-PnRedo 'a.ipf' 'x_' }, $LK), @('saine puis interrompue', { [void](End-PkWrite 'b.ipf' 'r_' $false) }, ($LL -f 1)), @('page « Ecrire », a refaire', { $script:WrRun = @{ Done = $false; Start = (Get-Date) }; End-PnRedo 'b.ipf' 'r_' }, $wA),
                     @('page « Ecrire », meme contenu a refaire', { $script:WrRun = @{ Done = $false; Start = (Get-Date) }; End-PnRedo 'a.ipf' 'x_' }, $LK), @('page « Ecrire », interrompue', { $script:WrRun = @{ Done = $false; Start = (Get-Date) }; [void](End-PkWrite 'b.ipf' 'r_' $false) }, ($LL -f 1)),
                     @('ecriture suivante lancee', { Clear-PatternNotes }, $wA), @('reglage decoche', { End-PnRedo 'b.ipf' 'r_'; Set-Setting 'patternTable' $false; Update-PatternNotes }, ''), @('restauration reussie', { $script:Restore = @{}; [void](End-PkWrite 'b.ipf' 'r_') }, $wA))) {
        Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); . $c[1]; $t = Get-PnBoth; if ($t -cne $c[2]) { $b7 += "$($c[0]) : « $t »" }
    }
    # Deux lecteurs cibles : la disquette de l un reste nommee quand l ecriture pour l autre finit, puis quand la suivante part
    foreach ($c in @(@('autre cible, a refaire', { End-PnGamma 'g.ipf' $true }, $wA), @('autre cible, saine', { End-PnGamma 'g.ipf' }, "$LG`n$wA"), @('autre cible, puis nouvelle ecriture', { End-PnGamma 'g.ipf'; Clear-PatternNotes }, "$wG`n$wA"), @('autre cible, ADF', { End-PnGamma 'g.adf' }, $wA),
                     @('nouvelle ecriture, puis autre cible a refaire', { Clear-PatternNotes; End-PnGamma 'g.ipf' $true }, $wA), @('autre cible en attente, celle-ci apprise', { End-PnGamma 'g.ipf'; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1) }, $wG))) {
        Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); . $c[1]; $t = Get-PnBoth; if ($t -cne $c[2]) { $b7 += "$($c[0]) : « $t »" }
    }
    # Page « Ecrire », ecriture saine : la liste nomme aussi la disquette qui vient d etre ecrite, et la garde a l ecriture suivante
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01'; $script:WrRun = @{ Done = $false; Start = (Get-Date) }; [void](End-PkWrite 'b.ipf' 'r_'); $script:WrRun = $null
    $t = Get-PnBoth; Clear-PatternNotes; $t2 = Get-PnBoth; if ($t -cne (Get-PnWait 'b.ipf', 'a.ipf') -or $t2 -cne $t) { $b7 += "page « Ecrire », saine : « $t », puis « $t2 »" }
    # Deux familles, une apprise : l autre reste nommee ; les deux apprises : rien
    Reset-Pn; $f0 = $tw.Fam; $k0 = $rc.XKey; Set-PnFam 'long'; [void](End-PkWrite 'l.ipf' 'l_'); $tw.Fam = $f0; $rc.XKey = $k0; $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01'; [void](End-PkWrite 'a.ipf' 'x_')
    $r = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1; $t = Get-PnBoth; if ($r -cne 'stored' -or $t -cne (Get-PnWait 'l.ipf')) { $b7 += "une famille apprise : $r, « $t »" }
    Clear-PatternNotes; $t = Get-PnBoth; if ($t -cne (Get-PnWait 'l.ipf')) { $b7 += "puis nouvelle ecriture : « $t »" }
    $e = New-PkTable; $e.XKey = @{ '0' = 'long_h0'; '1' = 'long_h1' }; $script:PatternTables['ALPHA>BETA|long'] = $e; Clear-PatternNotes; if ((Get-PnText) -cne '|') { $b7 += "tout appris : « $(Get-PnText) »" }
    # Deux disquettes de familles differentes en attente : les deux nommees, la plus recente d abord
    Reset-Pn; Set-PnFam 'long'; [void](End-PkWrite 'l.ipf' 'l_'); $tw.Fam = $f0; $rc.XKey = $k0; $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01'; [void](End-PkWrite 'a.ipf' 'x_'); $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:02'; End-PnRedo 'b.ipf' 'r_'; $t = Get-PnBoth; if ($t -cne (Get-PnWait 'a.ipf', 'l.ipf')) { $b7 += "deux familles : « $t »" }
    Reset-Pn; $script:Lang = 'en'; [void](End-PkWrite 'a.ipf' 'x_'); End-PnRedo 'b.ipf' 'r_'; $script:Lang = 'fr'; if ((Get-PnBoth) -cne "Before returning drive BETA, measure with it in `"Quality & alignment`" (`"Full (0-79)`", heads 0+1) the disks that can still teach the pattern table:`n- <d>: `"a.ipf`", written by drive ALPHA") { $b7 += "anglais : « $(Get-PnBoth) »" }
    Chk 'N7' ($b7.Count -eq 0) "rappel de mesure : tant qu une disquette attend encore la sienne, elle est nommee dans les deux pages (ecriture suivante a refaire, non mesuree, ADF, restauration, famille apprise, autre lecteur cible, page « Ecrire ») ; vide quand plus rien n attend ; ecarts : $(if ($b7.Count) { $b7 -join ' | ' } else { 'aucun' })"

    # Restauration arretee : disquettes perdues montrees comme apres une ecriture ; rien sans elles, ni pour un autre couple
    $b8 = @(); foreach ($c in @(@('deux en attente', 'BETA', 2, $LL2), @('une', 'BETA', 1, ($LL -f 1)), @('aucune', 'BETA', 0, ''))) {
        Reset-Pn; for ($i = 1; $i -le $c[2]; $i++) { [void](End-PkWrite "a$i.ipf" "x$($i)_") }; $script:Restore = @{ Path = 'x' }; $script:WPlanCur = $null; $l = End-PkWrite 'r.scp' 'y' $false; $script:Restore = $null; $t = Get-PnBoth
        if ($t -cne $c[3] -or ($c[3] -and -not $l.EndsWith($c[3])) -or @($script:FkMsg).Count -or @($script:FkAsk).Count) { $b8 += "$($c[0]) : « $t »" }
    }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); $t0 = Get-PnText; $script:Restore = @{ Path = 'x' }; $script:TargetWritePending = $null; Complete-TargetWriteMemory $false; $script:Restore = $null; if ((Get-PnText) -cne $t0 -or $t0 -cne "$LA|$LA") { $b8 += "restauration sans ce couple : « $(Get-PnText) »" }
    Chk 'N8' ($b8.Count -eq 0) "restauration arretee pour ce lecteur cible : les disquettes a reecrire sont dites dans les deux pages, sans fenetre ; rien sans disquette en attente ni pour une restauration sans ce couple ; ecarts : $(if ($b8.Count) { $b8 -join ' | ' } else { 'aucun' })"

    # Mesure d une disquette « a refaire » : dite dans la page de mesure, sans fenetre ; jamais pour une ecriture saine
    $b9 = @(); $RM = "Écrivez l'image sur une autre disquette, puis mesurez-la avec le lecteur BETA, si la disquette mesurée vient d'une écriture à refaire :`n- <d> : « r.ipf », écrite par le lecteur ALPHA"
    $RJ = $PRE + "la disquette mesurée n'est pas reconnue à son contenu, ce qui arrive après une écriture à refaire. " + $RM
    foreach ($c in @(@('non reconnue', 'other', { End-PnRedo 'r.ipf' 'r_' }, 'refused', $RM, $RJ), @('non reconnue, facteur non mesure', 'other', { End-PnRedo 'r.ipf' 'r_' { $m.Pat.Redo = $true; $m.Pat.KL = @{ '0' = $false; '1' = $false } } }, 'refused', $RM, $RJ), @('piste illisible', '', { End-PnRedo 'r.ipf' 'r_' }, 'refused', $RM, $null),
                     @('reconnue, apprise', 'same', { End-PnRedo 'r.ipf' 'r_' }, 'stored', '', $null), @('saine reconnue', 'same', { [void](End-PkWrite 'r.ipf' 'r_') }, 'stored', '', $null), @('saine non reconnue', 'other', { [void](End-PkWrite 'r.ipf' 'r_') }, 'refused', '', $null),
                     @('refaite depuis, saine reconnue', 'same', { End-PnRedo 'r.ipf' 'r_'; $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01'; [void](End-PkWrite 'r.ipf' 's_') }, 'stored', '', $null), @('refaite depuis, non reconnue', 'other', { End-PnRedo 'r.ipf' 'r_'; $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01'; [void](End-PkWrite 'r.ipf' 's_') }, 'refused', '', $null),
                     @('non reconnue, tables completes', 'other', { End-PnRedo 'r.ipf' 'r_'; $script:PatternTables[$TK] = New-PkTable }, 'refused', '', ($PRE + "ce n'est pas la disquette d'une écriture gardée en mémoire pour ce lecteur (4 au plus par couple de lecteurs ; une écriture interrompue retire les précédentes)."))) ) {
        Reset-Pn; . $c[2]; $script:PatternEnd = $null; Update-PatternNotes; $script:Log.Clear(); $script:FkDisk = $c[1]; $r = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1; $t = $lblAlPat.Text -replace '(?<=\n- )\d\d/\d\d/\d{4} \d\d:\d\d', '<d>'; $l = (Get-FkLog) -replace '(?<=\n- )\d\d/\d\d/\d{4} \d\d:\d\d', '<d>'
        if ($r -cne $c[3] -or $t -cne $c[4] -or $lblWPat.Text -or ($c[4] -and @($script:FkMsg).Count) -or ($null -ne $c[5] -and $l -cne $c[5])) { $b9 += "$($c[0]) : $r, « $t », « $l », $(@($script:FkMsg).Count) fenetre(s)" }
    }
    Reset-Pn; End-PnRedo 'r.ipf' 'r_'; $script:FkDisk = 'other'; $script:Log.Clear(); $script:Lang = 'en'; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1); $l = Get-FkLog; $script:Lang = 'fr'
    if (-not $lblAlPat.Text.StartsWith("Write the image to another disk, then measure that one with drive BETA, if the measured disk comes from a write to be redone:`n- ") -or -not $l.Contains('the measured disk is not recognized by its content, which happens after a write to be redone. Write the image')) { $b9 += "anglais : « $($lblAlPat.Text) », « $l »" }
    Chk 'N9' ($b9.Count -eq 0) "disquette « a refaire » mesuree par le lecteur cible : la page dit de reecrire l image sur une autre disquette et le journal ne dit plus qu elle est etrangere ; ecriture saine, image deja refaite, tables completes : rien ; ecarts : $(if ($b9.Count) { $b9 -join ' | ' } else { 'aucun' })"

    # Annonce : « cette ecriture » avant la premiere, « la prochaine » des qu une ecriture vient de finir, quelle qu elle soit
    $b10 = @(); $pl = { $script:WPlanCur = @{ Learn = 'CETTE'; LearnNext = 'PROCHAINE' }; Update-PatternNotes }
    foreach ($c in @(@('avant la premiere', { }, 'CETTE'), @('non mesuree avant', { End-PnRedo 'b.ipf' 'r_' { $m.Pat.KL = @{ '0' = $false; '1' = $false } } }, 'PROCHAINE'), @('a refaire', { End-PnRedo 'b.ipf' 'r_' }, 'PROCHAINE'), @('interrompue', { [void](End-PkWrite 'b.ipf' 'r_' $false) }, 'PROCHAINE'),
                     @('barre finie, sans lecteur cible', { $script:WriteProgLast = @{ Ok = $true }; Update-PatternNext }, 'PROCHAINE'), @('ecriture suivante lancee', { End-PnRedo 'b.ipf' 'r_'; Clear-PatternNotes }, 'CETTE'), @('barre deja vue', { $script:WriteProgLast = @{ Ok = $true }; Update-PatternNext; Clear-PatternNotes; Update-PatternNext }, 'CETTE'),
                     @('reussie, meme image', { [void](End-PkWrite 'a.ipf' 'x_') }, $LA), @('reussie, autre image', { [void](End-PkWrite 'a.ipf' 'x_'); $txtWFile.Text = 'b.ipf' }, "$LA`nPROCHAINE"))) {
        $script:PatternNext = $false; $script:WriteProgLast = $null; Reset-Pn; & $pl; . $c[1]; Update-PatternNotes; if ($lblWPat.Text -cne $c[2]) { $b10 += "$($c[0]) : « $($lblWPat.Text) »" }
    }
    $script:PatternNext = $false; $script:WriteProgLast = $null
    $t6 = [System.IO.File]::ReadAllText((Join-Path $mods '600-minuteur-demarrage.ps1')); $i1 = $t6.IndexOf('if ($script:WriteProgLast) { Update-PatternNext }'); if ($i1 -lt 0 -or $i1 -lt $t6.IndexOf('if ($script:WriteProg) { Update-WriteProgress }')) { $b10 += 'minuteur' }
    Chk 'N10' ($b10.Count -eq 0) "annonce de l onglet « Ecriture » : « la prochaine ecriture » des qu une ecriture vient de finir (a refaire, non mesuree, arretee, sans lecteur cible), « cette ecriture » avant la premiere et une fois la suivante lancee ; ecarts : $(if ($b10.Count) { $b10 -join ' | ' } else { 'aucun' })"

    # Etape 12m. Source d avant (contre-epreuve) : fonctions absentes, chaque essai doit echouer de lui-meme
    foreach ($n in 'Rename-PatternNotes', 'Show-PatternStart') { if (-not (Get-Command $n -ErrorAction SilentlyContinue)) { Set-Item -Path "function:script:$n" -Value { } } }
    $script:DriveReg = [ordered]@{}; $script:LevelShifts = @{}; $script:DriveLast = @{}; $script:PatternRescue = $null; $script:PrecompCurves = @{}
    # Lecteur renomme ou supprime (vraie Edit-DriveData, 112) : rappel refait ; disquettes perdues et derniere mesure au nouveau nom
    $b11 = @(); $wD = $wA.Replace('BETA', 'DELTA'); $LD = ($LL -f 1).Replace('BETA', 'DELTA')
    foreach ($c in @(@('cible renommee', { [void](Edit-DriveData 'BETA' 'DELTA') }, $wD), @('cible au nom qui en contient un autre', { [void](Edit-DriveData 'BETA' 'BETA 2'); [void](Edit-DriveData 'BETA 2' 'DELTA') }, $wD), @('source renommee', { [void](Edit-DriveData 'ALPHA' 'OMEGA') }, $wA.Replace('ALPHA', 'OMEGA')),
                     @('cible supprimee', { [void](Edit-DriveData 'BETA' '') }, ''), @('source supprimee', { [void](Edit-DriveData 'ALPHA' '') }, ''), @('renommee sans rappel', { $script:PatternEnd = $null; Update-PatternNotes; [void](Edit-DriveData 'BETA' 'DELTA') }, ''),
                     @('perdues, renommee', { [void](End-PkWrite 'b.ipf' 'r_' $false); [void](Edit-DriveData 'BETA' 'DELTA') }, $LD), @('perdues, supprimee', { [void](End-PkWrite 'b.ipf' 'r_' $false); [void](Edit-DriveData 'BETA' '') }, ''),
                     @('deux cibles, une supprimee', { End-PnGamma 'g.ipf'; [void](Edit-DriveData 'BETA' '') }, $wG))) {
        Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); . $c[1]; $t = Get-PnBoth; if ($t -cne $c[2]) { $b11 += "$($c[0]) : « $t »" }
    }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); $script:PatternNote = 'Mesurez avec le lecteur BETA, pas BETA 2 ; table par motif ALPHA → BETA.'; [void](Edit-DriveData 'BETA' 'DELTA'); $t1 = $script:PatternNote; [void](Edit-DriveData 'DELTA' ''); if ($t1 -cne 'Mesurez avec le lecteur DELTA, pas BETA 2 ; table par motif ALPHA → DELTA.' -or $script:PatternNote) { $b11 += "derniere mesure : « $t1 », « $($script:PatternNote) »" }
    # Un point est permis dans un nom de lecteur : « BETA.2 » n est pas « BETA »
    Reset-Pn; $script:PatternNote = 'Mesurez avec le lecteur BETA.2, puis le lecteur BETA. Fin'; [void](Edit-DriveData 'BETA' 'DELTA'); $t1 = $script:PatternNote; $script:PatternNote = 'Mesurez avec le lecteur BETA.2.'; [void](Edit-DriveData 'BETA' ''); if ($t1 -cne 'Mesurez avec le lecteur BETA.2, puis le lecteur DELTA. Fin' -or $script:PatternNote -cne 'Mesurez avec le lecteur BETA.2.') { $b11 += "nom avec un point : « $t1 », « $($script:PatternNote) »" }
    Reset-Pn; $txtWFile.Text = 'a.ipf'; $script:WPlanCur = @{ Learn = 'ANNONCE' }; [void](End-PkWrite 'a.ipf' 'x_'); [void](Edit-DriveData 'BETA' 'DELTA'); $t = $lblWPat.Text; if ($t.Contains('ANNONCE') -or -not $t.Contains('DELTA')) { $b11 += "annonce : « $t »" }
    # Etape 12u : rappel d une ecriture « a refaire », montre au demarrage ; lecteur qui a ecrit supprime : sa ligne aussi
    function Add-PnOmega([string]$img) {
        # Ecriture « a refaire » de plus pour BETA, plus ancienne, faite par un second lecteur, OMEGA
        $m = New-PkMem $img; $m.Pat.Redo = $true; $m.Date = '19/12/2026 10:00'; $m.At = '2026-12-19 10:00:00'; $script:LastTargetWrites['OMEGA>BETA'] = $m
    }
    Reset-Pn; End-PnRedo 'a.ipf' 'x_'; Add-PnOmega 'a.ipf'; $script:PatternEnd = $null; Show-PatternStart; $t0 = $lblWPat.Text; [void](Edit-DriveData 'ALPHA' ''); $t1 = $lblWPat.Text; if (-not $t0 -or $t0.Contains('19/12/2026') -or $t0.Contains("`n") -or -not $t1.Contains("l'écriture du 19/12/2026 10:00 était à refaire")) { $b11 += "a refaire, meme image par deux lecteurs : « $t0 », puis « $t1 »" }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); [void](End-PkWrite 'b.ipf' 'r_' $false); $t0 = Get-PnBoth; Add-PnOmega 'c.ipf'; [void](Edit-DriveData 'OMEGA' ''); $t1 = Get-PnBoth; if (-not $t0 -or $t1 -cne $t0) { $b11 += "perdues, autre source supprimee : « $t0 », puis « $t1 »" }
    foreach ($c in @(@('cible renommee', { [void](Edit-DriveData 'BETA' 'DELTA') }, (Get-PnRedoLine 'a.ipf' 'DELTA')), @('source renommee', { [void](Edit-DriveData 'ALPHA' 'OMEGA') }, (Get-PnRedoLine 'a.ipf')), @('cible supprimee', { [void](Edit-DriveData 'BETA' '') }, ''),
                     @('deux cibles, une supprimee', { End-PnGamma 'g.ipf' $true; Show-PatternStart; [void](Edit-DriveData 'BETA' '') }, (Get-PnRedoLine 'g.ipf' 'GAMMA')), @('renommee, puis supprimee', { [void](Edit-DriveData 'BETA' 'DELTA'); [void](Edit-DriveData 'DELTA' '') }, ''),
                     @('source supprimee', { [void](Edit-DriveData 'ALPHA' '') }, ''), @('source renommee, puis supprimee', { [void](Edit-DriveData 'ALPHA' 'OMEGA'); [void](Edit-DriveData 'OMEGA' '') }, ''), @('cible renommee, puis source supprimee', { [void](Edit-DriveData 'BETA' 'DELTA'); [void](Edit-DriveData 'ALPHA' '') }, ''),
                     @('autre source supprimee', { Add-PnOmega 'b.ipf'; Show-PatternStart; [void](Edit-DriveData 'OMEGA' '') }, (Get-PnRedoLine 'a.ipf')), @('source supprimee, une autre reste', { Add-PnOmega 'b.ipf'; Show-PatternStart; [void](Edit-DriveData 'ALPHA' '') }, (Get-PnRedoLine 'b.ipf')))) { foreach ($lg in 'fr', 'en') {
        Reset-Pn; End-PnRedo 'a.ipf' 'x_'; $script:PatternEnd = $null; $script:Lang = $lg; try { Show-PatternStart; . $c[1]; $t = Get-PnBoth } finally { $script:Lang = 'fr' }
        $w = [string]$c[2]; if ($lg -ceq 'en' -and $w) { $w = "$([regex]::Match($w, '« (.*?\.ipf) »').Groups[1].Value) drive $([regex]::Match($w, 'le lecteur (\w+),').Groups[1].Value)"; $t = $t -replace '^Rewrite "([^"]*)" on another disk, .*If you still have (drive \w+), then measure that disk with it: [^\n]*$', '$1 $2' }
        if ($t -cne $w) { $b11 += "a refaire, $($c[0]), $lg : « $t »" }
    } }
    Chk 'N11' ($b11.Count -eq 0) "rappel affiche, puis lecteur renomme ou supprime : le nouveau nom, ou plus rien pour lui ; les autres lecteurs restent nommes ; ecarts : $(if ($b11.Count) { $b11 -join ' | ' } else { 'aucun' })"

    # Courbe croisee refaite, mesure refusee : le remede a la place de la mesure
    $b12 = @(); function Get-PnCure([string]$cure, [string]$img = 'a.ipf') { return ((Get-PatternCure $cure 'BETA') + " La table par motif ne peut pas être apprise de l'écriture actuelle :`n- <d> : « $img », écrite par le lecteur ALPHA") }
    $cvN = { foreach ($k in 'std_h0', 'std_h1') { $q = $script:DriveCurves["ALPHA>BETA|$k"].Clone(); $q.Date = '24/12/2026 12:00'; Set-DriveCurve 'ALPHA>BETA' $k $q } }; $cvO = { foreach ($k in 'std_h0', 'std_h1') { $q = $script:DriveCurves["ALPHA>BETA|$k"].Clone(); $q.Date = $XD; Set-DriveCurve 'ALPHA>BETA' $k $q } }
    $am9 = { $q = New-PkAmk $full; foreach ($x in 50..59) { $q["$x.0"].Level = 3 }; $q }
    foreach ($c in @(@('courbe refaite', { . $cvN }, (Get-PnCure 'rewrite')), @('puis mesure refusee', { . $cvN; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1) }, (Get-PnCure 'rewrite')), @('puis courbe d avant retablie', { . $cvN; . $cvO }, $wA),
                     @('refusee sans rappel affiche', { $script:PatternEnd = $null; . $cvN; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1) }, (Get-PnCure 'rewrite')), @('trop de pistes non saines', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1) }, (Get-PnCure 'bad')),
                     @('les memes, puis mesure saine', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1) }, ''), @('mesure trop courte', { [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $STD) $P1) }, $LA),
                     @('courbe refaite, puis reecrite', { . $cvN; $k0 = $rc.XDate; $rc.XDate = @{ 0 = '24/12/2026 12:00'; 1 = '24/12/2026 12:00' }; try { [void](End-PkWrite 'b.ipf' 'r_') } finally { $rc.XDate = $k0 } }, $LA), @('nouvelle ecriture lancee', { . $cvN; Clear-PatternNotes }, (Get-PnCure 'rewrite')),
                     @('courbe d un autre couple', { $q = $script:DriveCurves['ALPHA>BETA|std_h0'].Clone(); Set-DriveCurve 'ALPHA>GAMMA' 'std_h0' $q }, $wA), @('courbe du lecteur seul', { Set-DriveCurve 'BETA' 'std_h0' $script:DriveCurves['ALPHA>BETA|std_h0'].Clone() }, $LA))) {
        Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); . $c[1]; $t = Get-PnBoth; if ($t -cne $c[2]) { $b12 += "$($c[0]) : « $t »" }
    }
    # Etape 12l : mesure refusee, dans la meme seance : ni question avant la mesure, ni fenetre qui demande d inserer cette disquette
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); $script:FkMsg = @(); $script:FkAsk = @(); $cmbAlPreset.SelectedIndex = 1; $btnAlStart.PerformClick(); $n = @($script:FkAsk).Count
    $script:FkDisk = 'other'; $script:Log.Clear(); $r = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1; $l = Get-FkLog; if ($n -or $r -cne 'refused' -or @($script:FkMsg).Count -or $l.Contains('mesurez-la de nouveau') -or (Get-PnBoth) -cne (Get-PnCure 'bad')) { $b12 += "refusee, puis autre disquette : $n question(s), $r, $(@($script:FkMsg).Count) fenetre(s), « $l », « $(Get-PnBoth) »" }
    $script:FkDisk = ''; $script:Log.Clear(); [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $STD) $P1); if (@($script:FkMsg).Count) { $b12 += "refusee, puis piste illisible : « $(Get-FkLog) »" }
    # Remede deja connu (mesure refusee, table apprise en partie), puis nouvelle mesure a selection courte : la fenetre et le journal
    # disent le meme que la page, jamais « Complet (0-79) » ; la mesure suivante aussi ; table complete depuis : aucune fenetre
    $pa2 = { $script:LastTargetWrites['ALPHA>BETA'].Pat.No = [string[]]@(foreach ($x in 73..79) { "$x.0"; "$x.1" }); $q = New-PkAmk $full; foreach ($x in 65, 66, 67) { $q["$x.0"].Level = 3 }; [void](Invoke-PatternLearn (New-FkRes) $q $P1) }
    foreach ($c in @(@('refusee', 'bad', { [void](End-PkWrite 'a.ipf' 'x_'); [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1) }), @('apprise en partie', 'other', { [void](End-PkWrite 'a.ipf' 'x_'); . $pa2 }), @('a refaire, refusee', 'bad', { End-PnRedo 'a.ipf' 'x_'; [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1) }))) { foreach ($lg in 'fr', 'en') {
        Reset-Pn; . $c[2]; $script:Lang = $lg; try { $cu = Get-PatternCure $c[1] 'BETA'; $p0 = $script:PatternNote; foreach ($i in 1, 2) { $script:FkMsg = @(); $script:Log.Clear(); $r = Invoke-PatternLearn (New-FkRes) (New-PkAmk @(0, 20)) $P1; $l = "$(Get-FkLog) $($script:FkMsg -join ' ')"
                if ($r -cne 'refused' -or @($script:FkMsg).Count -ne 1 -or -not $l.Contains($cu) -or $l.Contains('Complet (') -or $l.Contains('Full (') -or -not $lblAlPat.Text -or ($lg -ceq 'fr' -and -not $p0 -and -not (Get-PnBoth).StartsWith($cu))) { $b12 += "$($c[0]), puis courte, $lg, $i : $r, « $l », « $($lblAlPat.Text) »" } } } finally { $script:Lang = 'fr' }
    } }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); . $pa2; $script:Log.Clear(); $r = Invoke-PatternLearn (New-FkRes) (New-PkAmk @(0..79 | Where-Object { $_ -lt 65 -or $_ -gt 70 })) $P1; $t = Get-PnBoth; if ($r -cne 'stored' -or (Get-FkLog).Contains('Complet (') -or -not $t.StartsWith((Get-PatternCure 'other' 'BETA'))) { $b12 += "apprise en partie, puis selection plus courte apprise : $r, « $(Get-FkLog) », « $t »" }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); $script:PatternTables[$TK] = New-PkTable; $script:FkMsg = @(); [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk @(0, 20)) $P1); if (@($script:FkMsg).Count) { $b12 += "table complete depuis : « $($script:FkMsg -join ' ') »" }
    Chk 'N12' ($b12.Count -eq 0) "courbe croisee refaite ou mesure refusee : la page ne demande plus de mesurer cette disquette, elle dit de la reecrire puis de la mesurer, et les fenetres de meme, aussi apres une mesure plus courte ; mesure trop courte : la mesure reste demandee ; ecarts : $(if ($b12.Count) { $b12 -join ' | ' } else { 'aucun' })"

    # Page courte : disquettes perdues avant les listes, et tout ce qu il y a a faire sur la premiere ligne d un texte coupe
    $b13 = @(); $tm = { [void](End-PkWrite 'a.ipf' 'x_'); End-PnGamma 'g.ipf'; [void](End-PkWrite 'b.ipf' 'y_' $false) }; $LB = 'À faire : mesurez g avec GAMMA ; réécrivez des disquettes'
    Reset-Pn; . $tm; $t = Get-PnBoth; if ($t -cne "$($LL -f 1)`n$wG") { $b13 += "ordre : « $t »" }
    foreach ($hp in 700, 301, 266, 700) { $pnQ.Height = $hp; Set-QualityTableHeight; $t = [string]$lblAlPat.Text; if ($t.StartsWith("$LB`n") -ne ($hp -lt 700) -or $lvAl.Height -lt [math]::Min(90, $hp - 6 - $lvAl.Top - $one - 6) -or ($hp -lt 700 -and [string]$tip.GetToolTip($lblAlPat) -cne $t)) { $b13 += "$hp : tableau de $($lvAl.Height) px, « $t »" } }
    $pnQ.Height = 266; $script:PatternNote = "Écrivez l'image sur une autre disquette, puis mesurez-la avec le lecteur BETA"; Update-PatternNotes; $t = ([string]$lblAlPat.Text -split "`n")[0]; if ($t -cne $LB.Replace('réécrivez', "écrivez l'image sur une autre disquette ; réécrivez")) { $b13 += "avec la derniere mesure : « $t »" }
    Reset-Pn; $script:Lang = 'en'; . $tm; $script:Lang = 'fr'; $t = ([string]$lblAlPat.Text -split "`n")[0]; if ($t -cne 'To do: measure g with GAMMA; rewrite some disks') { $b13 += "anglais : « $t »" }
    # Rappel coupe : ligne courte qui nomme le lecteur et les disquettes, tenue sur une ligne ; rien quand tout tient, ni quand la premiere ligne dit deja tout
    $l1 = { ([string]$lblAlPat.Text -split "`n")[0] }; $fit = { [System.Windows.Forms.TextRenderer]::MeasureText((& $l1), $lblAlPat.Font).Width -le $lblAlPat.Width }; $sec = { $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01' }
    foreach ($c in @(@('une', { [void](End-PkWrite 'a.ipf' 'x_') }, 'À mesurer avec BETA : a', 'To measure with BETA: a'), @('deux, demarrage', { [void](End-PkWrite 'STD1.ipf' 'x_'); . $sec; [void](End-PkWrite 'LONG1.ipf' 'y_'); $script:PatternEnd = $null; Show-PatternStart }, 'À mesurer avec BETA : LONG1, STD1', 'To measure with BETA: LONG1, STD1'),
                     @('courbe refaite', { [void](End-PkWrite 'a.ipf' 'x_'); . $cvN }, 'À réécrire pour BETA : a', 'To rewrite for BETA: a'), @('courbe refaite, autre cible', { [void](End-PkWrite 'a.ipf' 'x_'); . $cvN; End-PnGamma 'g.ipf' }, 'À faire : mesurez g avec GAMMA ; réécrivez a pour BETA', 'To do: measure g with GAMMA; rewrite a for BETA'),
                     @('noms longs', { foreach ($z in 1..4) { [void](End-PkWrite "un nom d image assez long pour la ligne, disque $z.ipf" "k$($z)_"); $script:LastTargetWrites['ALPHA>BETA'].At = "2026-12-20 10:00:0$z" } }, 'À mesurer avec BETA : un nom d image assez long pour la ligne, disque 4, un nom d image assez long pour la ligne, disque 3 et 2 de plus', 'To measure with BETA: un nom d image assez long pour la ligne, disque 4, un nom d image assez long pour la ligne, disque 3 and 2 more'),
                     @('nom plus long que la ligne', { [void](End-PkWrite "$('nom tres long ' * 14).ipf" 'x_') }, 'À faire : mesurez des disquettes avec BETA', 'To do: measure some disks with BETA'))) { foreach ($i in 2, 3) {
        Reset-Pn; $pnQ.Height = 266; $script:Lang = $(if ($i -eq 3) { 'en' } else { 'fr' }); try { . $c[1] } finally { $script:Lang = 'fr' }; $t = & $l1; $ok = & $fit; $tt = [string]$tip.GetToolTip($lblAlPat); $u = [string]$lblAlPat.Text; $pnQ.Height = 700; Set-QualityTableHeight; $t7 = [string]$lblAlPat.Text; $pnQ.Height = 266; Set-QualityTableHeight
        if ($t -cne $c[$i] -or -not $ok -or $tt -cne $u -or $t7 -cne $u.Substring([math]::Min($u.Length, $t.Length + 1)) -or [string]$lblAlPat.Text -cne $u -or $lvAl.Height -lt [math]::Min(90, 266 - 6 - $lvAl.Top - $one - 6)) { $b13 += "$($c[0]) : « $t » ($($t -ceq $c[$i])), tient $ok, infobulle $($tt -ceq $u), page haute « $t7 » ($($t7.Length) sur $($u.Length)), de nouveau courte « $(([string]$lblAlPat.Text -split "`n")[0]) », tableau $($lvAl.Height) px" }
    } }
    Reset-Pn; [void](End-PkWrite 'STD1.ipf' 'x_'); . $sec; [void](End-PkWrite 'LONG1.ipf' 'y_'); $script:PatternEnd = Get-PatternStillEnd 'BETA' $script:LastTargetWrites['ALPHA>BETA']; Update-PatternNotes; $t = & $l1; if ($t -cne 'À mesurer avec BETA : STD1' -or $script:PatternEnd.Text.Contains('LONG1')) { $b13 += "ecriture exceptee du rappel : « $t »" }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); $script:LastTargetWrites = @{}; Update-PatternEnd; $script:PatternNote = "Écrivez l'image sur une autre disquette."; Update-PatternNotes; if ($lblAlPat.Tag) { $b13 += "derniere mesure seule : « $($lblAlPat.Tag) »" }
    $pnQ.Height = 340; Reset-Pn
    Chk 'N13' ($b13.Count -eq 0) "page « Qualite » courte : disquettes a reecrire avant les listes, tout ce qu il y a a faire dit sur la premiere ligne, tableau a sa hauteur minimale ; page haute : texte sans cette ligne ; ecarts : $(if ($b13.Count) { $b13 -join ' | ' } else { 'aucun' })"

    # Disquette « a refaire » reconnue : la question le dit ; apprise : plus de disquette a reecrire demandee pour cette famille
    # L avis nomme son ecriture par sa date, et dit qu il ne vaut pas pour une autre disquette du meme contenu
    $b14 = @(); $RD = "Le contrôle avait dit à refaire l'écriture du <d> : la table n'apprendra que des pistes lues saines par le lecteur BETA. Si la disquette mesurée vient de cette écriture, réécrivez-la avant de vous en servir. Studio reconnaît un contenu, pas une disquette : si elle vient d'une autre écriture de la même image, cet avis ne la concerne pas.`n`nLe lecteur BETA a mesuré"
    foreach ($c in @(@('a refaire', { End-PnRedo 'r.ipf' 'r_' }, $true), @('saine', { [void](End-PkWrite 'r.ipf' 'r_') }, $false))) { Reset-Pn; . $c[1]; $d = [string]$script:LastTargetWrites['ALPHA>BETA'].Date; $r = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1; $t = ([string]@($script:FkAsk)[0].Text).Replace("l'écriture du $d", "l'écriture du <d>"); if ($r -cne 'stored' -or $t.StartsWith($RD) -ne $c[2] -or $t.Contains('refaire') -ne $c[2] -or $lblAlPat.Text) { $b14 += "$($c[0]) : $r, « $t », « $($lblAlPat.Text) »" } }
    # Etape 12l : une seule tete apprise : la page dit le remede et ce qui manque ; refus ensuite : l autre disquette reste demandee ; complete : rien
    $M1 = $RxM.Trim() + ' Il manque encore à la table par motif ALPHA → BETA : tête 1.'
    foreach ($d in 'same', 'other') { Reset-Pn; End-PnRedo 'r.ipf' 'r_'; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full '0') $P1); $t1 = $lblAlPat.Text; $script:FkDisk = $d; $script:PkRep['Apprendre la table par motif ?'] = 'alt'; $n = $script:PatternTables.Count; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1); $t2 = $lblAlPat.Text; $script:FkDisk = 'same'; $script:PkRep = @{}; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1)
        if ($n -ne 1 -or $t1 -cne $M1 -or -not $t2.StartsWith("Écrivez l'image sur une autre disquette, puis mesurez-la") -or $lblAlPat.Text) { $b14 += "une tete apprise, puis $d : $n, « $t1 », « $t2 », « $($lblAlPat.Text) »" } }
    Reset-Pn; [void](End-PkWrite 'r.ipf' 'r_'); [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full '0') $P1); if ($lblAlPat.Text -cne $M1) { $b14 += "saine, une tete apprise : « $($lblAlPat.Text) »" }
    Reset-Pn; End-PnRedo 'r.ipf' 'r_'; $script:PkRep['Apprendre la table par motif ?'] = 'alt'; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1); if (-not $lblAlPat.Text.StartsWith("Écrivez l'image sur une autre disquette")) { $b14 += "« Ne pas apprendre » : « $($lblAlPat.Text) »" }
    Reset-Pn; End-PnRedo 'r.ipf' 'r_'; $script:Lang = 'en'; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1); $script:Lang = 'fr'; $t = [string]@($script:FkAsk)[0].Text; if ($t -cnotmatch '^The check had said the write of \d\d/\d\d/\d{4} \d\d:\d\d was to be redone: the table will learn only from tracks read as healthy by drive BETA\. If the measured disk comes from that write, rewrite it before using it\. Studio recognizes a content, not a disk: if it comes from another write of the same image, this notice does not concern it\.') { $b14 += "anglais : « $t »" }
    Chk 'N14' ($b14.Count -eq 0) "disquette « a refaire » reconnue : la question dit le verdict et ce qu il implique ; table apprise : la page ne demande plus d ecrire une autre disquette ; ecriture saine : question inchangee ; ecarts : $(if ($b14.Count) { $b14 -join ' | ' } else { 'aucun' })"

    # Demarrage : memoires relues de la configuration, rappel sans fenetre
    # Etape 12l : table apprise en partie par une mesure entiere (derniere zone de la tete 0 : cinq pistes saines sur les huit ecrites)
    $paW = { $script:LastTargetWrites['ALPHA>BETA'].Pat.No = [string[]]@(foreach ($x in 73..79) { "$x.0"; "$x.1" }); $q = New-PkAmk $full; foreach ($x in 65, 66, 67) { $q["$x.0"].Level = 3 }; if ((Invoke-PatternLearn (New-FkRes) $q $P1) -cne 'stored') { throw 'table partielle non apprise' } }
    $LP = (Get-PatternCure 'other' 'BETA') + " La table par motif ne peut pas être complétée avec l'écriture actuelle (il manque : tête 0, cylindres 65-79) :`n- <d> : « a.ipf », écrite par le lecteur ALPHA"
    $b15 = @(); foreach ($c in @(@('mesure refusee', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1) }, (Get-PnCure 'bad')), @('refusee, puis apprise', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1) }, ''), @('refusee, puis reecrite', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); [void](End-PkWrite 'a.ipf' 'x_') }, $wA),
                     @('table partielle, mesure entiere', { . $paW }, $LP), @('la meme, table oubliee depuis', { . $paW; $script:PatternTables = @{} }, $wA), @('table partielle, mesure courte', { [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full '0') $P1) }, $wA),
                     @('en attente', { }, $wA), @('deux lecteurs cibles', { End-PnGamma 'g.ipf' }, "$wA`n$wG"), @('a refaire', { $script:LastTargetWrites['ALPHA>BETA'].Pat.Redo = $true }, (Get-PnRedoLine 'a.ipf')),
                     @('a refaire, table complete', { $script:LastTargetWrites['ALPHA>BETA'].Pat.Redo = $true; $script:PatternTables[$TK] = New-PkTable }, ''), @('a refaire, table partielle', { $script:LastTargetWrites['ALPHA>BETA'].Pat.Redo = $true; $e = New-PkTable; $e.D.Remove('0.3'); $script:PatternTables[$TK] = $e }, (Get-PnRedoLine 'a.ipf')),
                     @('a refaire, reecrite saine depuis', { $script:LastTargetWrites = @{}; End-PnRedo 'a.ipf' 'r_'; $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01'; [void](End-PkWrite 'a.ipf' 's_') }, $wA), @('une a refaire, une en attente', { End-PnRedo 'b.ipf' 'r_' }, "$(Get-PnRedoLine 'b.ipf')`n$wA"),
                     @('a refaire deux fois', { $script:LastTargetWrites = @{}; End-PnRedo 'a.ipf' 'r_'; $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01'; End-PnRedo 'a.ipf' 's_' }, (Get-PnRedoLine 'a.ipf')), @('a refaire, deux lecteurs cibles', { $script:LastTargetWrites['ALPHA>BETA'].Pat.Redo = $true; End-PnGamma 'g.ipf' $true }, "$(Get-PnRedoLine 'a.ipf')`n$(Get-PnRedoLine 'g.ipf' 'GAMMA')"),
                     @('table apprise', { $script:PatternTables[$TK] = New-PkTable }, ''), @('courbe refaite, rappel jamais refait', { $script:DriveCurves['ALPHA>BETA|std_h0'].Date = '24/12/2026 12:00' }, ''), @('courbe refaite', { . $cvN }, (Get-PnCure 'rewrite')), @('courbe refaite, puis reecrite', { . $cvN; $k0 = $rc.XDate; $rc.XDate = @{ 0 = '24/12/2026 12:00'; 1 = '24/12/2026 12:00' }; try { [void](End-PkWrite 'a.ipf' 'x_') } finally { $rc.XDate = $k0 } }, $wA), @('courbe refaite, puis d avant retablie', { . $cvN; . $cvO }, $wA), @('courbe refaite, table apprise', { . $cvN; $e = New-PkTable; $e.XDate = @{ '0' = '24/12/2026 12:00'; '1' = '24/12/2026 12:00' }; $script:PatternTables[$TK] = $e }, ''), @('reglage decoche', { Set-Setting 'patternTable' $false }, ''), @('aucune ecriture', { $script:LastTargetWrites = @{} }, ''))) {
        Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); . $c[1]; $j = (Export-LastTargetWrites) | ConvertTo-Json -Depth 12; [void](Import-LastTargetWrites ($j | ConvertFrom-Json)); $script:PatternEnd = $null; $script:PatternNote = ''; $script:PatternSaid = @{}; Update-PatternNotes; $script:Log.Clear(); $script:FkMsg = @(); $script:FkAsk = @(); $j0 = (Export-LastTargetWrites) | ConvertTo-Json -Depth 12; Show-PatternStart; $t = Get-PnBoth
        if ($c[0].StartsWith('a refaire') -and ((Export-LastTargetWrites) | ConvertTo-Json -Depth 12) -cne $j0) { $b15 += "$($c[0]) : memoires changees" }
        if ($t -cne $c[2] -or $script:Log.Count -or @($script:FkMsg).Count -or @($script:FkAsk).Count) { $b15 += "$($c[0]) : « $t »" }
        if ($c[0] -ceq 'reglage decoche') { Set-Setting 'patternTable' $true; Update-PatternNotes; if ((Get-PnBoth) -cne $wA) { $b15 += "recoche : « $(Get-PnBoth) »" } }
    }
    # Etape 12u : « a refaire », reglage decoche puis recoche ; ecriture suivante lancee : rappel retire ; anglais ; page courte : la
    # ligne qui dit tout compte la disquette a reecrire
    Reset-Pn; End-PnRedo 'a.ipf' 'x_'; $script:PatternEnd = $null; Set-Setting 'patternTable' $false; Show-PatternStart; $t0 = Get-PnText; Set-Setting 'patternTable' $true; Update-PatternNotes; $t = Get-PnBoth; Clear-PatternNotes; $t1 = Get-PnText
    if ($t0 -cne '|' -or $t -cne (Get-PnRedoLine 'a.ipf') -or $t1 -cne '|') { $b15 += "a refaire, reglage decoche « $t0 », recoche « $t », ecriture suivante « $t1 »" }
    foreach ($lg in 'fr', 'en') { Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); End-PnRedo 'b.ipf' 'r_'; $script:PatternEnd = $null; $pnQ.Height = 266; $script:Lang = $lg; try { Show-PatternStart; $t = & $l1 } finally { $script:Lang = 'fr'; $pnQ.Height = 340 }; if ($t -cne $(if ($lg -ceq 'en') { 'To do: measure a with BETA; rewrite some disks' } else { 'À faire : mesurez a avec BETA ; réécrivez des disquettes' })) { $b15 += "a refaire, page courte, $lg : « $t »" } }
    Reset-Pn; End-PnRedo 'a.ipf' 'x_'; $script:PatternEnd = $null; $script:Lang = 'en'; Show-PatternStart; $script:Lang = 'fr'; $t = $lblAlPat.Text -replace '\d\d/\d\d/\d{4} \d\d:\d\d', '<d>'
    if ($t -cne 'Rewrite "a.ipf" on another disk, with "Careful", the disk measured before the write: the write of <d> had to be redone. If you still have drive BETA, then measure that disk with it: it may let the pattern table be learned or completed.') { $b15 += "a refaire, anglais : « $t »" }
    # Etat garde avec la memoire : seulement apres une courbe refaite, une mesure refusee ou une table partielle ; relu tel quel
    foreach ($c in @(@('ecrite', { }, ''), @('mesuree, apprise', { [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1) }, ''), @('mesure trop courte', { [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $STD) $P1) }, ''), @('nouvelle ecriture lancee', { Clear-PatternNotes }, ''), @('courbe d un autre couple', { Set-DriveCurve 'ALPHA>GAMMA' 'std_h0' $script:DriveCurves['ALPHA>BETA|std_h0'].Clone() }, ''), @('courbe refaite', { . $cvN }, 'rewrite'), @('mesure refusee', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1) }, 'bad'))) {
        Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); $j0 = (Export-LastTargetWrites) | ConvertTo-Json -Depth 12; . $c[1]; $j = (Export-LastTargetWrites) | ConvertTo-Json -Depth 12; $p = ConvertFrom-PatternMemCfg (ConvertTo-PatternMemCfg $script:LastTargetWrites['ALPHA>BETA'].Pat | ConvertTo-Json -Depth 12 | ConvertFrom-Json)
        if ([string]$p.Said -cne $c[2] -or (-not $c[2] -and $j -cne $j0)) { $b15 += "memoire, $($c[0]) : « $($p.Said) », inchangee $($j -ceq $j0)" }
    }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); $j = (Export-LastTargetWrites) | ConvertTo-Json -Depth 12; . $paW; if ($j.Contains('said') -or (Get-PnBoth) -cne $LP) { $b15 += "avant la relance : « $(Get-PnBoth) »" }
    Reset-Pn; $script:Lang = 'en'; [void](End-PkWrite 'a.ipf' 'x_'); . $paW; $script:Lang = 'fr'; if (-not $lblAlPat.Text.Contains('The pattern table cannot be completed with the current write (missing: head 0, cylinders 65-79):')) { $b15 += "anglais : « $($lblAlPat.Text) »" }
    $i1 = $t6.IndexOf("`nShow-PatternStart"); if ($i1 -lt $t6.IndexOf('$loaded = Load-Config') -or $i1 -gt $t6.IndexOf('$form.ShowDialog()')) { $b15 += 'appel au demarrage' }
    Chk 'N15' ($b15.Count -eq 0) "demarrage : les disquettes qui attendent leur mesure sont rappelees dans les deux pages, sans fenetre ni journal ; mesure deja refusee, ou table partielle qu une nouvelle mesure ne completerait pas : le remede a la place ; ecriture a refaire : son image est a reecrire, la mesure n est demandee que si le lecteur cible est encore la ; rien sans elles ni reglage decoche ; ecarts : $(if ($b15.Count) { $b15 -join ' | ' } else { 'aucun' })"

    # Conversion de l image lancee d avance, pendant la mesure (vraies Start-PatternEarly, Get-PatternEarlyRef, New-PatternRef) : gw convert
    # remplace par un fichier et un processus factices. Reprise une fois, sans autre conversion ; sinon conversion au lancement de
    # l ecriture, comme avant. Rien de lance sans table ; arret : processus arrete, fichier supprime
    $b17 = @(); $v0 = @{ Tmp = $script:TempDir; Conv = ${function:Start-PatternConvert}; Tw = ${function:Get-TargetWriteInfo}; Fmt = $cmbWFmt; Gw = $script:GwExe }
    try {
        $script:TempDir = Join-Path $here 'tmp-avance'; if (Test-Path -LiteralPath $script:TempDir) { Remove-Item -LiteralPath $script:TempDir -Recurse -Force }
        $im = Join-Path $here 'avance.ipf'; $cmbWFmt = @{ Text = '' }; $script:GwExe = 'gw-essai'; $script:Pq = @{ N = 0; Code = 0; Fini = $true; Tue = 0; Attente = 0 }
        function Get-TargetWriteInfo($a, $b, $c) { return $script:PqTw }
        function Start-PatternConvert([string]$image, [string]$ref) {
            $script:Pq.N++; [System.IO.File]::WriteAllText($ref, "flux $($script:Pq.N) de $([System.IO.Path]::GetFileName($image))")
            $p = [pscustomobject]@{ HasExited = $script:Pq.Fini; ExitCode = $script:Pq.Code; PriorityClass = ''; ExitTime = (Get-Date).AddMilliseconds(500) }
            $p | Add-Member ScriptMethod WaitForExit { param($ms) $script:Pq.Attente++; return ($script:Pq.Fini -or $script:Pq.Tue -gt 0) }; $p | Add-Member ScriptMethod Kill { $script:Pq.Tue++ }; $p | Add-Member ScriptMethod Dispose { }; return $p
        }
        $fx = { @(Get-ChildItem -LiteralPath $script:TempDir -File -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }) -join ',' }
        foreach ($c in @(@('reprise', { }, 1, 'flux 1 de avance.ipf', ''), @('pas encore finie, puis finie', { $script:Pq.Fini = $false; Start-PatternEarly $im; $script:Pq.Fini = $true }, 2, 'flux 2 de avance.ipf', ''), @('image changee', { [System.IO.File]::WriteAllText($im, 'autre contenu') }, 2, 'flux 2 de avance.ipf', ''), @('autre image', { $script:PqIm = Join-Path $here 'avance-2.ipf'; [System.IO.File]::WriteAllText($script:PqIm, 'x') }, 2, 'flux 2 de avance-2.ipf', ''),
                         @('conversion en echec', { $script:PatternEarly.Proc.ExitCode = 1 }, 2, 'flux 2 de avance.ipf', ''), @('fichier d une autre fenetre', { [System.IO.File]::WriteAllText($script:PatternEarly.Path, 'autre'); [System.IO.File]::SetLastWriteTimeUtc($script:PatternEarly.Path, (Get-Date).ToUniversalTime().AddMinutes(1)) }, 2, 'flux 2 de avance.ipf', ''), @('fichier supprime', { Remove-Item -LiteralPath $script:PatternEarly.Path }, 2, 'flux 2 de avance.ipf', ''),
                         @('gw change', { $script:GwExe = 'gw-autre' }, 2, 'flux 2 de avance.ipf', ''), @('jamais finie', { $script:Pq.Fini = $false; Start-PatternEarly $im }, 2, '', 'gw convert non terminé après 60 s'), @('mesure arretee', { Remove-PatternEarly }, 2, 'flux 2 de avance.ipf', ''))) {
            Reset-Pn; $script:PatternEarly = $null; $script:PatternTables[$TK] = New-PkTable; $script:PqTw = @{ Applies = $true; Xfer = $true; Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' }; $script:GwExe = 'gw-essai'; $script:Pq = @{ N = 0; Code = 0; Fini = $true; Tue = 0; Attente = 0 }; $script:PqIm = $im; [System.IO.File]::WriteAllText($im, 'image'); $script:Log.Clear()
            Start-PatternEarly $im; $n1 = $script:Pq.N; . $c[1]; $r = New-PatternRef $script:PqIm; $s = $(if ($r.Path) { [System.IO.File]::ReadAllText($r.Path) } else { '' }); $f = & $fx
            if ($n1 -ne 1 -or $script:Pq.N -ne $c[2] -or $s -cne $c[3] -or [string]$r.Why -cne $c[4] -or $script:PatternEarly -or $f -cne $(if ($c[3]) { 'motif-ref.scp' } else { '' }) -or $script:Log.Count) { $b17 += "$($c[0]) : $n1 puis $($script:Pq.N) conversion(s), « $s », « $($r.Why) », fichiers « $f »" }
        }
        foreach ($c in @(@('reglage decoche', { Set-Setting 'patternTable' $false }), @('sans table', { $script:PatternTables = @{} }), @('table perimee', { $script:DriveCurves['ALPHA>BETA|std_h0'].Date = '24/12/2026 12:00'; $script:DriveCurves['ALPHA>BETA|std_h1'].Date = '24/12/2026 12:00' }), @('sans lecteur cible', { $script:PqTw.Tgt = ''; $script:PqTw.Applies = $false }), @('restauration', { $script:Restore = @{ Path = 'x' } }), @('image ADF', { $script:PqIm = [System.IO.Path]::ChangeExtension($im, '.adf') }))) {
            Reset-Pn; Remove-PatternFiles @{ File = (Join-Path $script:TempDir 'motif-ref.scp') }; $script:PatternEarly = $null; $script:PatternTables[$TK] = New-PkTable; $script:PqTw = @{ Applies = $true; Xfer = $true; Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' }; $script:PqIm = $im; $script:Pq = @{ N = 0; Code = 0; Fini = $true; Tue = 0; Attente = 0 }; . $c[1]; Start-PatternEarly $script:PqIm; $script:Restore = $null
            if ($script:Pq.N -or $script:PatternEarly -or (& $fx)) { $b17 += "$($c[0]) : conversion lancee" }
        }
        # Arret et fermeture en cours de conversion : processus arrete, fichier supprime ; sans elle : rien
        foreach ($a in 'Remove-PatternEarly', 'Close-PatternFiles') { Reset-Pn; $script:PatternTables[$TK] = New-PkTable; $script:PqTw = @{ Applies = $true; Xfer = $true; Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' }; $script:Pq = @{ N = 0; Code = 0; Fini = $false; Tue = 0; Attente = 0 }; Start-PatternEarly $im; & $a; & $a; if ($script:Pq.N -ne 1 -or $script:Pq.Tue -ne 1 -or $script:PatternEarly -or (& $fx)) { $b17 += "$a : $($script:Pq.N) conversion, $($script:Pq.Tue) arret, « $(& $fx) »" } }
        $src = { param($f, $n) (Get-Ast (Join-Path $mods $f)).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -ceq $n }, $true)[0].Extent.Text }
        # Etape 12n : ecriture sans mesure juste avant : conversion lancee des que la page « Ecrire » (vue des choix) ou l onglet
        # « Ecriture » annonce la table pour l image choisie (vraie Update-PatternEarly, minuteur), une fois, gardee par la mesure
        # qui suit, reprise par l ecriture, retiree quand le plan ne l annonce plus ; attente pour un conversion pas finie : comme avant
        $v1 = @{ Tabs = $tabs; W = $tabW; Wr = $tabWr; V = $script:WrView; F = $txtWFile.Text }; $b21 = @(); $imB = Join-Path $here 'avance-b.ipf'
        $tabW = [pscustomobject]@{ N = 'W' }; $tabWr = [pscustomobject]@{ N = 'Wr' }; $tb = [pscustomobject]@{ N = 'autre' }; $tabs = [pscustomobject]@{ SelectedTab = $tabWr }
        function Set-P21([string]$i, [bool]$pat = $true) { $txtWFile.Text = $i; $p = @{ Refuse = ''; Segs = @() }; if ($pat) { $p.PatImg = $i }; $script:WPlanMemo = @{ Sig = 'x'; Plan = $p } }
        $tour = { foreach ($i in 1..5) { Update-PatternEarly } }
        try {
            foreach ($c in @(@('page « Ecrire »', { . $tour }, 1, 0, 1), @('onglet « Ecriture »', { $tabs.SelectedTab = $tabW; . $tour }, 1, 0, 1), @('autre page', { $tabs.SelectedTab = $tb; . $tour }, 0, 0, 0), @('page « Ecrire », ecran de fin', { $script:WrView = 'result'; . $tour }, 0, 0, 0),
                             @('annoncee, puis autre page', { . $tour; $tabs.SelectedTab = $tb; . $tour }, 1, 0, 1), @('plan sans table', { Set-P21 $im $false; . $tour }, 0, 0, 0), @('aucun plan', { $script:WPlanMemo = $null; . $tour }, 0, 0, 0), @('plan d une autre image', { $txtWFile.Text = $imB; . $tour }, 0, 0, 0),
                             @('table annoncee, mais perimee', { $script:PatternTables = @{}; . $tour }, 0, 0, 0), @('operation en cours', { $script:GwProc = @{ HasExited = $false }; . $tour }, 0, 0, 0), @('ecriture en cours', { $script:PatternPlan = @{ File = '' }; . $tour; $script:PatternPlan = $null }, 0, 0, 0),
                             @('autre image choisie', { $script:Pq.Fini = $false; . $tour; Set-P21 $imB; . $tour }, 2, 1, 1), @('plan sans table ensuite (lecteur, « Rapide »)', { $script:Pq.Fini = $false; . $tour; Set-P21 $im $false; . $tour }, 1, 1, 0), @('table oubliee ou reglage decoche ensuite', { $script:Pq.Fini = $false; . $tour; Set-Setting 'patternTable' $false; $tabs.SelectedTab = $tb; . $tour }, 1, 1, 0),
                             @('fermeture', { $script:Pq.Fini = $false; . $tour; Close-PatternFiles }, 1, 1, 0), @('mesure ensuite', { . $tour; Start-PatternEarly $im }, 1, 0, 1), @('mesure ensuite, pas finie', { $script:Pq.Fini = $false; . $tour; Start-PatternEarly $im }, 1, 0, 1), @('mesure ensuite, image modifiee', { . $tour; [System.IO.File]::WriteAllText($im, 'autre contenu'); Start-PatternEarly $im }, 2, 0, 1),
                             @('mesure ensuite, conversion en echec', { . $tour; $script:PatternEarly.Proc.ExitCode = 1; Start-PatternEarly $im }, 2, 0, 1), @('mesure ensuite, table oubliee', { . $tour; $script:PatternTables = @{}; Start-PatternEarly $im }, 1, 0, 0), @('mesure arretee, page affichee', { . $tour; Start-PatternEarly $im; Remove-PatternEarly; . $tour }, 2, 0, 1),
                             @('lancement impossible, puis autre image', { $q = ${function:Start-PatternConvert}; function Start-PatternConvert([string]$image, [string]$ref) { $script:Pq.N++; throw 'refuse' }; . $tour; Set-Item function:Start-PatternConvert $q; . $tour; Set-P21 $imB; . $tour }, 2, 0, 1))) {
                Reset-Pn; Remove-PatternFiles @{ File = (Join-Path $script:TempDir 'motif-ref.scp') }; $script:PatternEarly = $null; $script:PatternEarlyNo = ''; $script:PatternPlan = $null; $script:GwProc = $null; $script:PatternTables[$TK] = New-PkTable; $script:GwExe = 'gw-essai'; $script:PqTw = @{ Applies = $true; Xfer = $true; Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' }
                $script:Pq = @{ N = 0; Code = 0; Fini = $true; Tue = 0; Attente = 0 }; [System.IO.File]::WriteAllText($im, 'image'); [System.IO.File]::WriteAllText($imB, 'image b'); $tabs.SelectedTab = $tabWr; $script:WrView = 'form'; Set-P21 $im; $script:Log.Clear()
                . $c[1]; $script:GwProc = $null; $n = @((& $fx) -split ',' | Where-Object { $_ }).Count
                if ($script:Pq.N -ne $c[2] -or $script:Pq.Tue -ne $c[3] -or $n -ne $c[4] -or [bool]$script:PatternEarly -ne [bool]$c[4] -or $script:Log.Count) { $b21 += "$($c[0]) : $($script:Pq.N) conversion(s), $($script:Pq.Tue) arret(s), $n fichier(s), journal $($script:Log.Count)" }
                if ($c[0] -ceq 'page « Ecrire »') { $r = New-PatternRef $im; if ($script:Pq.N -ne 1 -or -not $r.Path -or [System.IO.File]::ReadAllText($r.Path) -cne 'flux 1 de avance.ipf') { $b21 += "non reprise par l ecriture : $($script:Pq.N), « $($r.Why) »" } }
                Remove-PatternEarly
            }
            # Fil : minuteur (600) ; champ du plan (145), pose seulement quand la table servira
            $s6 = [System.IO.File]::ReadAllText((Join-Path $mods '600-minuteur-demarrage.ps1')); $s7 = & $src '145-fn-onglet-ecriture.ps1' 'Get-WritePlan'
            if (@([regex]::Matches($s6, 'try \{ Update-PatternEarly \} catch')).Count -ne 1 -or -not $s7.Contains('if ($pat) { $ctp.On = $false }') -or -not $s7.Contains('if ($pat -or $ptl.None) { $r.PatImg = $img }') -or @([regex]::Matches($s7, 'PatImg = ')).Count -ne 1) { $b21 += 'fil' }
        } finally { $tabs = $v1.Tabs; $tabW = $v1.W; $tabWr = $v1.Wr; $script:WrView = $v1.V; $txtWFile.Text = $v1.F; $script:WPlanMemo = $null; $script:PatternPlan = $null; $script:PatternEarlyNo = ''; $script:GwProc = $null; $script:PqIm = $im }
        # Places des appels : apres la reponse de l utilisateur et avant la premiere commande de la mesure ; arret de la mesure ; ecriture lancee sans elle
        $s1 = & $src '276-fn-contenu-mesure.ps1' 'Start-ContentMeasure'; $s2 = & $src '270-fn-calib-complete.ps1' 'Stop-PrecompCalib'; $s3 = & $src '276-fn-contenu-mesure.ps1' 'Complete-ContentMeasure'
        if (@([regex]::Matches($s1, 'try \{ Start-PatternEarly \$img \} catch')).Count -ne 1 -or $s1.IndexOf('Start-PatternEarly') -lt $s1.IndexOf("AfterCalib = 'write'") -or $s1.IndexOf('Start-PatternEarly') -gt $s1.LastIndexOf('Start-CalibWarmup') -or $s2.IndexOf('Remove-PatternEarly') -lt 0 -or $s3.LastIndexOf('Remove-PatternEarly') -lt $s3.LastIndexOf('Start-ImageWrite')) { $b17 += 'places des appels' }
        # Comparaison du fichier relu : tableaux compares tels quels ; par $(if ...) PowerShell en recopie chaque valeur
        $s5 = & $src '143-fn-table-motif.ps1' 'Get-PatternPlan'; $u1 = $s5.IndexOf("Add-UiMark (T `"préparation du flux de l'image`")"); $u2 = $s5.IndexOf("Add-UiMark (T `"préparation de l'écriture`")"); if ($u1 -lt 0 -or $u2 -lt $u1 -or $u1 -gt $s5.IndexOf('New-PatternRef')) { $b17 += 'duree : preparation du flux non comptee a part' }
        $s4 = & $src '143-fn-table-motif.ps1' 'Save-PatternFlux'; if ($s4 -match '\[int\[\]\]\s*\$\(') { $b17 += 'relecture du flux prepare : tableau recopie valeur par valeur' }
    } catch { $b17 += "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
    finally { $script:TempDir = $v0.Tmp; Set-Item function:Start-PatternConvert $v0.Conv; if ($v0.Tw) { Set-Item function:Get-TargetWriteInfo $v0.Tw }; $cmbWFmt = $v0.Fmt; $script:GwExe = $v0.Gw; $script:PatternEarly = $null }
    Chk 'N17' ($b17.Count -eq 0) "ecriture avec la table : l image est convertie pendant la mesure qui precede, reprise une fois si rien n a change, sinon refaite au lancement ; rien sans table, en restauration, sans lecteur cible ; arret et fermeture : processus arrete, fichier supprime ; ecarts : $(if ($b17.Count) { $b17 -join ' | ' } else { 'aucun' })"

    if ($null -eq $b21) { $b21 = @('essai non fait') }
    Chk 'N21' ($b21.Count -eq 0) "ecriture sans mesure juste avant : conversion lancee des que la page « Ecrire » ou l onglet « Ecriture » annonce la table, une fois, gardee par une mesure, reprise par l ecriture ; retiree avec l image, le lecteur, la table ou a la fermeture ; rien sans table annoncee ; ecarts : $(if ($b21.Count) { $b21 -join ' | ' } else { 'aucun' })"

    # Etape 12n : remede « une autre image IPF du meme type de pistes » : son propre texte sur la ligne courte, jamais « a reecrire »
    $b19 = @(); $fO = $tw.Fam; $kO = $rc.XKey
    $lng = { Set-PnFam 'long'; try { [void](End-PkWrite 'l.ipf' 'l_') } finally { $tw.Fam = $fO; $rc.XKey = $kO } }; $old = { $script:LastTargetWrites['ALPHA>BETA'].At = '2026-12-20 10:00:01' }
    $prt = { [void](End-PkWrite 'STD1.ipf' 'x_'); . $paW }
    $dcl = { End-PnRedo 'a.ipf' 'x_' { foreach ($h in '0', '1') { $m.H[$h].Zones = [int[]]@(0..79) } }; [void](Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1) }   # reglage a decocher avant de reecrire
    $DF = "décochez un réglage (voir l'infobulle), puis réécrivez a pour BETA"; $DE = 'untick a setting (see the tooltip), then rewrite a for BETA'
    foreach ($c in @(@('seule', { . $prt }, 'À écrire pour BETA : une autre image IPF du même type de pistes', 'To write for BETA: another IPF image with the same type of tracks'),
                     @('reglage a decocher, une a mesurer', { . $lng; . $old; . $dcl }, ('À faire : mesurez l avec BETA ; ' + $DF), ('To do: measure l with BETA; ' + $DE)),
                     @('reglage a decocher, autre cible a mesurer', { . $dcl; End-PnGamma 'g.ipf' }, ('À faire : mesurez g avec GAMMA ; ' + $DF), ('To do: measure g with GAMMA; ' + $DE)),
                     @('reglage a decocher, une a reecrire', { . $lng; Set-PatternSaid $script:LastTargetWrites['ALPHA>BETA'] 'bad'; . $old; . $dcl }, ('À faire : ' + $DF + ' ; réécrivez l pour BETA'), ('To do: ' + $DE + '; rewrite l for BETA')),
                     @('reglage a decocher, a reecrire, autre cible', { . $lng; Set-PatternSaid $script:LastTargetWrites['ALPHA>BETA'] 'bad'; . $old; . $dcl; End-PnGamma 'g.ipf' }, ('À faire : mesurez g avec GAMMA ; ' + $DF + ' ; réécrivez l pour BETA'), ('To do: measure g with GAMMA; ' + $DE + '; rewrite l for BETA')),
                     @('reglage a decocher, reecrite sans mesure, autre cible', { End-PnGamma 'g.ipf'; . $dcl; $script:PatternSaid = @{}; End-PnRedo 'a.ipf' 'x_' { $m.Pat.KL = @{ '0' = $false; '1' = $false } } }, ('À faire : mesurez g avec GAMMA ; ' + $DF.Replace('a pour BETA', 'des disquettes')), ('To do: measure g with GAMMA; ' + $DE.Replace('a for BETA', 'some disks'))),
                     @('une a mesurer', { . $lng; . $old; . $prt }, 'À faire : mesurez l avec BETA ; écrivez une autre image IPF du même type pour BETA', 'To do: measure l with BETA; write another IPF image of the same type for BETA'),
                     @('une a reecrire', { . $lng; Set-PatternSaid $script:LastTargetWrites['ALPHA>BETA'] 'bad'; . $old; . $prt }, 'À faire : réécrivez l pour BETA ; écrivez une autre image IPF du même type pour BETA', 'To do: rewrite l for BETA; write another IPF image of the same type for BETA'),
                     @('deux cibles, une a mesurer', { . $prt; End-PnGamma 'g.ipf' }, 'À faire : mesurez g avec GAMMA ; écrivez une autre image IPF du même type pour BETA', 'To do: measure g with GAMMA; write another IPF image of the same type for BETA'),
                     @('a mesurer, a reecrire, autre image, deux cibles', { . $lng; Set-PatternSaid $script:LastTargetWrites['ALPHA>BETA'] 'bad'; . $old; . $prt; End-PnGamma 'g.ipf' }, 'À faire : mesurez g avec GAMMA ; réécrivez l pour BETA ; écrivez une autre image IPF du même type pour BETA', 'To do: measure g with GAMMA; rewrite l for BETA; write another IPF image of the same type for BETA'),
                     @('noms longs', { Set-PnFam 'long'; try { [void](End-PkWrite "$('nom tres long ' * 14).ipf" 'l_') } finally { $tw.Fam = $fO; $rc.XKey = $kO }; . $old; . $prt }, 'À faire : mesurez des disquettes avec BETA ; écrivez une autre image IPF du même type pour BETA', 'To do: measure some disks with BETA; write another IPF image of the same type for BETA'),
                     @('demarrage', { . $prt; $script:PatternEnd = $null; $script:PatternSaid = @{}; Show-PatternStart }, 'À écrire pour BETA : une autre image IPF du même type de pistes', 'To write for BETA: another IPF image with the same type of tracks'),
                     @('la meme image reecrite sans mesure', { . $prt; End-PnRedo 'STD1.ipf' 'x_' { $m.Pat.KL = @{ '0' = $false; '1' = $false } } }, 'À écrire pour BETA : une autre image IPF du même type de pistes', 'To write for BETA: another IPF image with the same type of tracks'),
                     @('table oubliee depuis', { . $prt; $script:PatternTables = @{}; Update-PatternEnd }, 'À mesurer avec BETA : STD1', 'To measure with BETA: STD1'))) { foreach ($i in 2, 3) {
        Reset-Pn; $pnQ.Height = 266; $script:Lang = $(if ($i -eq 3) { 'en' } else { 'fr' }); try { . $c[1]; $script:PatternNote = ''; Update-PatternNotes; $t = & $l1; $ok = & $fit } finally { $script:Lang = 'fr'; $tw.Fam = $fO; $rc.XKey = $kO }
        if ($t -cne $c[$i] -or -not $ok) { $b19 += "$($c[0]) : « $t », tient $ok" }
    } }
    $pnQ.Height = 340; Reset-Pn
    Chk 'N19' ($b19.Count -eq 0) "page « Qualite » courte, table apprise en partie : la ligne dit d ecrire une autre image, jamais de reecrire celle-ci, seule et dans tous les melanges ; reglage a decocher avant de reecrire : dit dans les melanges, la mesure a faire d abord ; ecarts : $(if ($b19.Count) { $b19 -join ' | ' } else { 'aucun' })"

    # Meme image reecrite avec le verdict « a refaire », ou sans rien qui attende une mesure : perte de l ecriture saine dite, memoires inchangees
    $b16 = @(); $LN = "Réécrivez « a.ipf » en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA : l'écriture qui vient de finir ne peut pas faire apprendre la table par motif, et elle remplace en mémoire celle du <d>, même faite sur une autre disquette, qui le pouvait."; $kl0 = { $m.Pat.KL = @{ '0' = $false; '1' = $false } }
    $LO = " L'écriture de « a.ipf » qui vient de finir ne peut pas apporter ce qui manque à la table par motif, et elle remplace en mémoire celle du <d>, qui ne le pouvait pas non plus."
    foreach ($c in @(@('non mesuree avant', { End-PnRedo 'a.ipf' 'x_' $kl0 }, $LN), @('rapide', { End-PnRedo 'a.ipf' 'x_' { $m.Slow = $false } }, $LN), @('page « Ecrire »', { $script:WrRun = @{ Done = $false; Start = (Get-Date) }; End-PnRedo 'a.ipf' 'x_' $kl0; $script:PnRun = @($script:WrRun.PatNote) -join '|' }, $LN), @('autre image, non mesuree', { End-PnRedo 'b.ipf' 'y_' $kl0 }, $wA), @('mesuree avant', { [void](End-PkWrite 'a.ipf' 'x_') }, $LA),
                     @('mesure deja refusee', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); End-PnRedo 'a.ipf' 'x_' $kl0 }, ((Get-PatternCure 'bad' 'BETA') + $LO)), @('courbe refaite', { . $cvN; End-PnRedo 'a.ipf' 'x_' $kl0; . $cvO }, ((Get-PatternCure 'rewrite' 'BETA') + $LO)), @('courbe refaite, a refaire', { . $cvN; End-PnRedo 'a.ipf' 'x_'; . $cvO }, ((Get-PatternCure 'rewrite' 'BETA') + $LO)),
                     @('refusee, une autre attend', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); [void](End-PkWrite 'b.ipf' 'y_'); End-PnRedo 'a.ipf' 'x_' $kl0 }, (Get-PnWait 'b.ipf')), @('refusee, mesuree avant', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); [void](End-PkWrite 'a.ipf' 'x_') }, $LA), @('table deja apprise', { $script:PatternTables[$TK] = New-PkTable; End-PnRedo 'a.ipf' 'x_' $kl0 }, ''))) {
        Reset-Pn; $script:PnRun = ''; [void](End-PkWrite 'a.ipf' 'x_'); . $c[1]; $t = Get-PnBoth; $l = (Get-FkLog).Contains($LN.Split(':')[1].Split('<')[0]); $n = $script:PnRun -replace '(?<=celle du )\d\d/\d\d/\d{4} \d\d:\d\d', '<d>'
        if ($t -cne $c[2] -or $l -ne ($c[2] -ceq $LN) -or @($script:FkMsg | Where-Object { $_ }).Count -gt [int]($c[0] -clike '*refusee*') -or ($c[0] -clike 'page*' -and $n -cne $LN)) { $b16 += "$($c[0]) : « $t », journal $l, ecran de fin « $n »" }
    }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); $script:Lang = 'en'; End-PnRedo 'a.ipf' 'x_' $kl0; $script:Lang = 'fr'; $t = $lblWPat.Text; if (-not $t.StartsWith('Rewrite "a.ipf" with "Careful", with the disk measured before the write, then measure it with drive BETA: the write that has just finished cannot teach the pattern table, and in memory it replaces the one of ')) { $b16 += "anglais : « $t »" } $ki = { param($f) (($script:LastTargetWrites['ALPHA>BETA'] | ForEach-Object { @($_) + @($_.Older) } | ForEach-Object { "$($_.Image) $($_.Fp[0]) $([bool]$_.Pat.Redo)" }) -join ', ') }
    foreach ($c in @(@('a refaire', { End-PnRedo 'a.ipf' 'x_' }, $true, 'a.ipf x_1 True'), @('saine', { [void](End-PkWrite 'a.ipf' 'x_') }, $false, 'a.ipf x_1 False'), @('autre image, a refaire', { End-PnRedo 'b.ipf' 'y_' }, $false, 'b.ipf y_1 True, a.ipf x_1 False'), @('a refaire deux fois', { End-PnRedo 'a.ipf' 'x_'; End-PnRedo 'a.ipf' 'x_' }, $false, 'a.ipf x_1 True'),
                     @('table deja apprise', { $script:PatternTables[$TK] = New-PkTable; End-PnRedo 'a.ipf' 'x_' }, $false, 'a.ipf x_1 True'))) {
        Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); . $c[1]; $l = (Get-FkLog).Contains("puis mesurez-la avec le lecteur BETA : l'écriture qui vient de finir est à refaire"); $q = & $ki; if ($l -ne $c[2] -or $q -cne $c[3]) { $b16 += "$($c[0]) : $l, « $q »" }
    }
    Chk 'N16' ($b16.Count -eq 0) "meme image reecrite, verdict « a refaire » ou disquette non mesuree avant l ecriture : l ecriture saine perdue est dite au journal, dans les deux pages et a l ecran de fin ; memoires gardees comme avant ; ecriture qui n apprenait deja plus rien : son remede reste montre ; rien dans les autres cas ; ecarts : $(if ($b16.Count) { $b16 -join ' | ' } else { 'aucun' })"

    # Etape 12m, cloture : la nouvelle ecriture n a pas d empreinte (vraie « Rapide », ou « Soignee » sans controle) : les ecritures de
    # la meme image qui attendaient leur mesure ne peuvent plus rien apprendre ; dit au journal et a l ecran de fin, remede dans les pages
    $b18 = @(); $RW = Get-PnCure 'rewrite'
    $FR = "Réécrivez « a.ipf » en « Soignée » avec le lecteur ALPHA, « Contrôler toutes les pistes » coché, disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA : l'écriture qui vient de finir n'a pas gardé de quoi reconnaître sa disquette. Elle a peut-être remplacé celle du <d>, dont la table par motif ne peut donc plus être apprise."
    $FM = "Mesurez la disquette du <d> (« b.ipf ») avec le lecteur BETA, pas celle du <d> (« a.ipf ») : l'écriture qui vient de finir n'a pas gardé de quoi reconnaître sa disquette. Elle a peut-être remplacé celle du <d>, dont la table par motif ne peut donc plus être apprise."
    function End-PnNoFp([string]$img, [bool]$slow = $false, [string]$src = 'ALPHA') {
        # Fin reelle d une ecriture sans controle : memoire de New-TargetWriteMemory, sans empreinte ; « Rapide » : sans champ Pat
        $tw.Src = $src
        try { $m = New-TargetWriteMemory $tw (New-FkWf) $xp $rc $slow '' $img @(0, 1) $false 160 $null $null } finally { $tw.Src = 'ALPHA' }
        Set-TargetWritePending $m; foreach ($c in 0..79) { foreach ($h in 0, 1) { $m.Written["$c.$h"] = $true } }
        $script:Log.Clear(); Complete-TargetWriteMemory $true
        if ([bool]$m.Pat -ne $slow -or @($m.Fp | Where-Object { $_ }).Count -ne 0) { $script:PnBad = 'memoire inattendue' }
    }
    foreach ($pg in $true, $false) {
        foreach ($c in @(@('rapide', { End-PnNoFp 'a.ipf' }, $RW, $FR), @('soignee sans controle', { End-PnNoFp 'a.ipf' $true }, $RW, $FR), @('ecrite par un autre lecteur', { End-PnNoFp 'a.ipf' $false 'DELTA' }, $RW, $FR),
                         @('une autre attend', { [void](End-PkWrite 'b.ipf' 'y_'); End-PnNoFp 'a.ipf' }, (Get-PnWait 'b.ipf'), $FM), @('deux rapides de suite', { End-PnNoFp 'a.ipf'; if ($script:WrRun) { $script:WrRun.PatNote = @() }; End-PnNoFp 'a.ipf' }, $RW, ''),
                         @('autre image', { End-PnNoFp 'b.ipf' }, (Get-PnWait 'a.ipf'), ''), @('mesure deja refusee', { [void](Invoke-PatternLearn (New-FkRes) (. $am9) $P1); End-PnNoFp 'a.ipf' }, $RW, ''),
                         @('table deja apprise', { $script:PatternTables[$TK] = New-PkTable; End-PnNoFp 'a.ipf' }, '', ''), @('reglage decoche', { Set-Setting 'patternTable' $false; End-PnNoFp 'a.ipf' }, '', ''))) {
            Reset-Pn; $script:PnBad = ''; [void](End-PkWrite 'a.ipf' 'x_'); if ($pg) { $script:WrRun = @{ Done = $false; Start = (Get-Date) } }; . $c[1]
            $t = Get-PnBoth; $q = '\d\d/\d\d/\d{4} \d\d:\d\d'
            $l = (@((Get-FkLog) -split "`r?`n" | Where-Object { $_.Contains("n'a pas gardé de quoi reconnaître sa disquette. Elle") }) -join '|') -replace $q, '<d>'
            $n = ''; if ($pg) { $n = (Get-PatternRunAdvice @{ Drive = 'ALPHA'; Target = 'BETA'; Start = $script:WrRun.Start.AddMinutes(9); PatNote = $script:WrRun.PatNote } 'ok') -replace $q, '<d>' }
            Set-Setting 'patternTable' $true
            if ($script:PnBad -or $t -cne $c[2] -or -not $l.EndsWith($c[3]) -or ($l -ne '') -ne ($c[3] -ne '') -or ($pg -and $n -cne $c[3])) { $b18 += "$($c[0]), page « Ecrire » $pg : « $t », journal « $l », ecran de fin « $n » $($script:PnBad)" }
        }
    }
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); $script:Lang = 'en'; End-PnNoFp 'a.ipf'; $script:Lang = 'fr'; if (-not (Get-FkLog).Contains('Rewrite "a.ipf" with "Careful" with drive ALPHA, "Check all tracks" ticked')) { $b18 += "anglais : $(Get-FkLog)" }
    # Etape 12n : disquette dont aucune tete ne peut apprendre (reecrite sans mesure avant l ecriture, ou tetes corrigees au controle),
    # application relancee, puis mesuree par le lecteur cible : la raison et le remede restent dans les deux pages ; effaces quand
    # l image est reecrite comme il faut, la table apprise ou oubliee, le reglage decoche
    $b20 = @(); $GP = 'tête 0, tête 1'; $NO = 'Cette écriture a été faite sans facteur mesuré sur sa disquette.'; $LS = "La table par motif ne peut pas être apprise de l'écriture actuelle :"
    $M20 = (Get-PatternCure 'rewrite' 'BETA') + " $NO $LS`n- <d> : « a.ipf », écrite par le lecteur ALPHA"
    $F20 = "Décochez « Corriger une tête écartée de l'attendu (lecteur cible) » dans la page « Paramètres », réécrivez l'image en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA. Le contrôle a corrigé cette écriture sur toute une tête ou presque. $LS`n- <d> : « a.ipf », écrite par le lecteur ALPHA"
    $rs = { $j = (Export-LastTargetWrites) | ConvertTo-Json -Depth 12; [void](Import-LastTargetWrites ($j | ConvertFrom-Json)); $script:PatternEnd = $null; $script:PatternNote = ''; $script:PatternSaid = @{}; Update-PatternNotes; Show-PatternStart }
    $ms = { $script:FkMsg = @(); $script:Log.Clear(); $script:Pn20 = Invoke-PatternLearn (New-FkRes) (New-PkAmk $full) $P1 }; $fu0 = { foreach ($h in '0', '1') { $m.H[$h].Zones = [int[]]@(0..79) } }
    foreach ($c in @(@('sans mesure, relance, mesuree', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms }, $M20, 'refused'), @('puis relance', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; . $rs }, $M20, 'refused'), @('puis mesuree encore', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; . $ms }, $M20, 'refused'),
                     @('avant la mesure', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs }, '', ''), @('ecriture suivante lancee', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; Clear-PatternNotes }, $M20, 'refused'),
                     @('reecrite avec mesure', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; [void](End-PkWrite 'a.ipf' 'x_') }, $LA, 'refused'), @('reecrite, apprise', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; [void](End-PkWrite 'a.ipf' 'x_'); . $ms }, '', 'stored'),
                     @('table reprise', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; $script:PatternTables[$TK] = New-PkTable; Update-PatternEnd }, '', 'refused'), @('table deja apprise', { $script:PatternTables[$TK] = New-PkTable; End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms }, '', 'refused'),
                     @('table apprise, puis oubliee', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; $script:PatternTables[$TK] = New-PkTable; [void](Invoke-PatternForget 'ALPHA' 'BETA') }, '', 'refused'), @('reglage decoche', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; Set-Setting 'patternTable' $false; Update-PatternNotes }, '', 'refused'),
                     @('a refaire', { End-PnRedo 'a.ipf' 'x_' { . $kl0; $m.Pat.Redo = $true }; . $rs; . $ms; $script:PatternNote = ''; Update-PatternNotes }, (Get-PnRedoLine 'a.ipf'), 'refused'), @('une autre attend', { End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; [void](End-PkWrite 'b.ipf' 'y_') }, $LA, 'refused'),
                     @('tetes corrigees', { End-PnRedo 'a.ipf' 'x_' $fu0; . $rs; . $ms }, $F20, 'refused'), @('tetes corrigees, puis relance', { End-PnRedo 'a.ipf' 'x_' $fu0; . $rs; . $ms; . $rs }, $F20, 'refused'), @('ADF', { [void](End-PkWrite 'a.adf' 'x_'); . $rs; . $ms }, '', 'none'))) {
        Reset-Pn; $script:Pn20 = ''; [void](End-PkWrite 'a.ipf' 'x_'); if ($c[0] -clike 'tetes*' -or $c[0] -ceq 'ADF') { $script:LastTargetWrites = @{}; $script:PatternEnd = $null }; . $c[1]; $t = Get-PnBoth; Set-Setting 'patternTable' $true
        if ($t -cne $c[2] -or $script:Pn20 -cne $c[3]) { $b20 += "$($c[0]) : $($script:Pn20), « $t »" }
    }
    # Meme seance, sans relance : la perte de l ecriture saine et le remede ne se repetent pas ; page courte ; anglais ; table partielle
    Reset-Pn; [void](End-PkWrite 'a.ipf' 'x_'); End-PnRedo 'a.ipf' 'x_' $kl0; . $ms; $t = Get-PnBoth; if ($t -cne $M20) { $b20 += "meme seance : « $t »" }; $script:PatternSaid = @{}; End-PnRedo 'a.ipf' 'x_' $kl0; $t1 = Get-PnBoth; . $ms; $t = Get-PnBoth; if ($t -cne $M20 -or $t1 -cne ((Get-PatternCure 'rewrite' 'BETA') + $LO)) { $b20 += "reecrite encore sans mesure : « $t1 », « $t »" }
    foreach ($q in @(@($kl0, 'À réécrire pour BETA : a', 'To rewrite for BETA: a', 'Rewrite the image with "Careful", with the disk measured before the write, then measure it with drive BETA. This write was made without a factor measured on its disk. '), @($fu0, $F20.Split("`n")[0], '', 'Untick "Correct a head away from the expected value (target drive)" on the "Settings" page, rewrite the image with "Careful", with the disk measured before the write, then measure it with drive BETA. The check corrected this write over a whole head or nearly so. '))) { foreach ($lg in 'fr', 'en') {
        Reset-Pn; $pnQ.Height = 266; End-PnRedo 'a.ipf' 'x_' $q[0]; $script:Lang = $lg; try { . $rs; . $ms; $t = & $l1; $u = [string]$lblWPat.Text } finally { $script:Lang = 'fr' }
        if (($q[2] -or $lg -ceq 'fr') -and $t -cne $(if ($lg -ceq 'en') { $q[2] } else { $q[1] }) -or ($lg -ceq 'en' -and -not $u.StartsWith($q[3]))) { $b20 += "page courte, $lg : « $t », « $u »" }
    } }
    $pnQ.Height = 340; Reset-Pn; $e = New-PkTable; foreach ($z in 0..3) { $e.D.Remove("1.$z") }; $script:PatternTables[$TK] = $e; End-PnRedo 'a.ipf' 'x_' $kl0; . $rs; . $ms; $t = Get-PnBoth; if (-not $t.Contains("$NO La table par motif ne peut pas être complétée avec l'écriture actuelle (il manque : tête 1) :")) { $b20 += "table partielle : « $t »" }
    # Une seule tete ne peut pas apprendre : l autre est apprise, le remede de celle-la reste dans les pages, aussi apres une relance
    $kl1 = { $m.Pat.KL = @{ '0' = $true; '1' = $false } }; $fu1 = { $m.H['1'].Zones = [int[]]@(0..79) }; $L1 = "La table par motif ne peut pas être complétée avec l'écriture actuelle (il manque : tête 1) :`n- <d> : « a.ipf », écrite par le lecteur ALPHA"
    $K1 = (Get-PatternCure 'rewrite' 'BETA') + " Cette écriture a été faite sans facteur mesuré sur la tête 1 de sa disquette. $L1"; $K2 = $F20.Replace("$LS`n- <d> : « a.ipf », écrite par le lecteur ALPHA", $L1)
    $CP = 'Avant de rendre le lecteur BETA, mesurez cette disquette avec lui dans « Qualité & alignement » (« Complet (0-79) », têtes 0+1) : elle peut compléter la table par motif, à laquelle il manque : tête 1.'
    foreach ($c in @(@('tete 1 sans facteur', { End-PnRedo 'a.ipf' 'x_' $kl1; . $ms }, $K1), @('puis relance', { End-PnRedo 'a.ipf' 'x_' $kl1; . $ms; . $rs }, $K1), @('puis mesuree encore', { End-PnRedo 'a.ipf' 'x_' $kl1; . $ms; . $ms }, $K1), @('tete 1 corrigee', { End-PnRedo 'a.ipf' 'x_' $fu1; . $ms }, $K2), @('corrigee, puis relance', { End-PnRedo 'a.ipf' 'x_' $fu1; . $ms; . $rs }, $K2),
                     @('reecrite avec mesure', { End-PnRedo 'a.ipf' 'x_' $kl1; . $ms; [void](End-PkWrite 'a.ipf' 'x_') }, $CP), @('reecrite, apprise', { End-PnRedo 'a.ipf' 'x_' $kl1; . $ms; [void](End-PkWrite 'a.ipf' 'x_'); . $ms }, ''), @('tete 1 deja apprise', { $script:PatternTables[$TK] = New-PkTable; End-PnRedo 'a.ipf' 'x_' $kl1; . $ms }, ''),
                     @('tete 1 deja apprise, zone de la tete 0 absente de l image', { $e = New-PkTable; $e.D.Remove('0.3'); $script:PatternTables[$TK] = $e; End-PnRedo 'a.ipf' 'x_' { . $kl1; $m.Pat.No = [string[]]@(65..79 | ForEach-Object { "$_.0" }) }; . $ms; . $rs }, ''))) {
        Reset-Pn; $script:Pn20 = ''; . $c[1]; $t = Get-PnBoth; if ($t -cne $c[2] -or $script:Pn20 -cne 'stored' -or @($script:FkMsg).Count) { $b20 += "une seule tete, $($c[0]) : $($script:Pn20), « $t »" }
    }
    Reset-Pn; End-PnRedo 'a.ipf' 'x_' $kl1; $script:Lang = 'en'; try { . $ms; $t = [string]$lblAlPat.Text } finally { $script:Lang = 'fr' }; if (-not $t.Contains(' This write was made without a factor measured on head 1 of its disk. ')) { $b20 += "une seule tete, anglais : « $t »" }
    # Etat garde avec la memoire, relu tel quel, retire par « Oublier »
    Reset-Pn; End-PnRedo 'a.ipf' 'x_' $kl0; . $ms; $m = $script:LastTargetWrites['ALPHA>BETA']; $p = ConvertFrom-PatternMemCfg (ConvertTo-PatternMemCfg $m.Pat | ConvertTo-Json -Depth 12 | ConvertFrom-Json); if ([string]$p.Said -cne 'miss') { $b20 += "memoire : « $($p.Said) »" }
    Reset-Pn
    Chk 'N20' ($b20.Count -eq 0) "disquette reecrite sans mesure avant l ecriture, ou tetes corrigees en entier, mesuree apres une relance : la raison et le remede restent dans les deux pages, et partent quand l image est reecrite, la table apprise ou oubliee ; de meme quand une seule tete est dans ce cas ; ecarts : $(if ($b20.Count) { $b20 -join ' | ' } else { 'aucun' })"
    Chk 'N18' ($b18.Count -eq 0) "meme image reecrite sans empreinte (« Rapide », ou sans controle) : l ecriture qui attendait sa mesure est dite perdue au journal et a l ecran de fin, son remede dans les deux pages ; une autre qui attend : la mesurer ; rien si elle n attendait plus ; ecarts : $(if ($b18.Count) { $b18 -join ' | ' } else { 'aucun' })"

    # Etape 12o : « Corriger une tete ecartee de l attendu » decoche apres la mesure : le remede ne demande plus de le decocher, dans
    # les deux pages, sur la ligne courte et apres une relance ; recoche : il le demande de nouveau ; rien d autre ne change
    $b22 = @(); $G20 = $F20.Substring($F20.IndexOf(' Le contrôle a')); $R20 = (Get-PatternCure 'rewrite' 'BETA') + $G20; $R21 = (Get-PatternCure 'rewrite' 'BETA') + $K2.Substring($K2.IndexOf(' Le contrôle a'))
    $offH = { Set-Setting 'targetHeadFix' $false }; $onH = { Set-Setting 'targetHeadFix' $true }; $d22 = { End-PnRedo 'a.ipf' 'x_' $fu0; . $ms }
    $lst = { . $d22; $script:PatternSaid = @{}; End-PnRedo 'a.ipf' 'x_' $kl0 }; $L22 = $LO; $C22 = $F20.Substring(0, $F20.IndexOf(' Le contrôle a'))
    $lsf = { . $d22; . $offH; $script:PatternSaid = @{}; End-PnRedo 'a.ipf' 'x_' $kl0; if ((Get-FkLog).Contains('Décochez') -or -not (Get-FkLog).Contains((Get-PatternCure 'rewrite' 'BETA') + $L22.Substring(0, 30))) { $b22 += "journal de la fin de l ecriture, reglage decoche : « $(Get-FkLog) »" } }
    foreach ($c in @(@('coche', { . $d22 }, $F20, ''), @('decoche ensuite', { . $d22; . $offH }, $R20, 'À réécrire pour BETA : a'), @('decoche, puis relance', { . $d22; . $offH; . $rs }, $R20, 'À réécrire pour BETA : a'), @('decoche, puis ecriture suivante lancee', { . $d22; . $offH; Clear-PatternNotes }, $R20, 'À réécrire pour BETA : a'),
                     @('recoche', { . $d22; . $offH; . $onH }, $F20, ''), @('decoche avant la mesure', { End-PnRedo 'a.ipf' 'x_' $fu0; . $offH; . $ms }, $R20, 'À réécrire pour BETA : a'), @('une seule tete', { End-PnRedo 'a.ipf' 'x_' $fu1; . $ms; . $offH }, $R21, 'À réécrire pour BETA : a'),
                     @('et une autre cible', { . $d22; End-PnGamma 'g.ipf'; . $offH }, $null, 'À faire : mesurez g avec GAMMA ; réécrivez a pour BETA'), @('reecrite sans mesure', { . $lst }, ($C22 + $L22), ''), @('reecrite sans mesure, decoche', { . $lst; . $offH }, ((Get-PatternCure 'rewrite' 'BETA') + $L22), ''),
                     @('reecrite sans mesure, decoche, recoche', { . $lst; . $offH; . $onH }, ($C22 + $L22), ''), @('decoche, reecrite sans mesure', { . $lsf }, ((Get-PatternCure 'rewrite' 'BETA') + $L22), ''), @('decoche, reecrite sans mesure, recoche', { . $lsf; . $onH }, ($C22 + $L22), ''),
                     @('ecriture qui attend sa mesure', { [void](End-PkWrite 'a.ipf' 'x_'); . $offH }, $wA, 'À mesurer avec BETA : a'), @('rien a dire', { . $offH }, '', ''))) {
        try { Reset-Pn; . $onH; . $c[1]; $t = Get-PnBoth; $k = ([string]$lblAlPat.Tag -split "`n")[0]; if (($null -ne $c[2] -and $t -cne $c[2]) -or ($c[3] -and $k -cne $c[3]) -or ($null -eq $c[2] -and $t.Contains('Décochez'))) { $b22 += "$($c[0]) : « $t », ligne courte « $k »" } } finally { . $onH }
    }
    Reset-Pn; End-PnRedo 'a.ipf' 'x_' $fu0; . $offH; . $ms; $l = "$(Get-FkLog) $($script:FkMsg -join ' ')"; . $onH; if ($l.Contains('décochez') -or -not $l.Contains("Pour l'apprendre, réécrivez l'image en « Soignée »")) { $b22 += "refus, reglage decoche : « $l »" }
    Reset-Pn; $script:Lang = 'en'; try { End-PnRedo 'a.ipf' 'x_' $fu0; . $ms; . $offH; $t = [string]$lblWPat.Text } finally { $script:Lang = 'fr'; . $onH }; if (-not $t.StartsWith('Rewrite the image with "Careful", with the disk measured before the write, then measure it with drive BETA. The check corrected this write over a whole head or nearly so. ')) { $b22 += "anglais : « $t »" }
    Reset-Pn
    Chk 'N22' ($b22.Count -eq 0) "tete corrigee en entier, reglage decoche ensuite : les pages, la ligne courte et le refus disent seulement de reecrire, aussi apres une relance ; recoche : le remede d avant ; les autres rappels restent ; ecarts : $(if ($b22.Count) { $b22 -join ' | ' } else { 'aucun' })"

    # Etape 12o : etiquette de la page « Qualite » a la taille minimale de la fenetre (780 px, police de l application) : la ligne
    # montree tient toujours, et commence par la mesure a faire quand il y en a une
    $b23 = @(); $f23 = $lblAlPat.Font; $lblAlPat.Font = New-Object System.Drawing.Font('Segoe UI', 9.75); $pnQ.Width = 800; $pnQ.Height = 266; $n23 = @{ D = 'BETA'; N = 'LONG1' }; $s23 = $script:LastTargetWrites
    $W1 = 'Lecteur WWWWWWWW numero 1'; $W2 = 'Lecteur WWWWWWWW numero 2'
    foreach ($c in @(@('decocher', @(), @('BETA'), 'BETA', '', "À faire : décochez un réglage (voir l'infobulle), puis réécrivez LONG1 pour BETA ; écrivez une autre image IPF du même type pour BETA|À faire : décochez un réglage (voir l'infobulle), puis réécrivez ; écrivez une autre image IPF pour BETA", 'To do: untick a setting (see the tooltip), then rewrite LONG1 for BETA; write another IPF image of the same type for BETA|To do: untick a setting (see the tooltip), then rewrite; write another IPF image for BETA'),
                     @('tous les remedes', @('GAMMA'), @('BETA'), 'BETA', '', "À faire : mesurez avec GAMMA ; décochez un réglage (voir l'infobulle), puis réécrivez ; écrivez une autre image IPF pour BETA", 'To do: measure with GAMMA; untick a setting (see the tooltip), then rewrite; write another IPF image for BETA'),
                     @('deux noms longs', @($W1, $W2), @($W1), $W1, '', "À faire : mesurez des disquettes ; décochez un réglage (voir l'infobulle), puis réécrivez ; écrivez une autre image IPF", 'To do: measure some disks; untick a setting (see the tooltip), then rewrite; write another IPF image'),
                     @('avec la derniere mesure', @('GAMMA'), @(), 'BETA', 'other', "À faire : mesurez des disquettes ; décochez un réglage (voir l'infobulle), puis réécrivez ; écrivez une autre image IPF", 'To do: measure some disks; untick a setting (see the tooltip), then rewrite; write another IPF image'),
                     @('derniere mesure a decocher', @($W1, $W2), @(), 'BETA', 'full', "À faire : mesurez des disquettes ; décochez un réglage (voir l'infobulle), puis réécrivez", 'To do: measure some disks; untick a setting (see the tooltip), then rewrite'))) { foreach ($lg in 'fr', 'en') {
        $script:Lang = $lg; try {
            $nt = ''; if ($c[4]) { $nt = Get-PatternCure $c[4] 'BETA' }; $n23.D = $c[3]
            $e = @{ Text = ('Texte entier. ' * 60); Ts = @($c[1]); Ot = @($c[2]); Fu = @($n23); Rn = @(); Re = $false; But = $null }
            $lblAlPat.Text = $e.Text; $lblAlPat.Tag = [string](Get-PatternBrief $nt $e); Set-QualityTableHeight; $t = ([string]$lblAlPat.Text -split "`n")[0]
            $px = [System.Windows.Forms.TextRenderer]::MeasureText($t, $lblAlPat.Font).Width; $w = @(([string]$c[$(if ($lg -ceq 'en') { 6 } else { 5 })]) -split '\|')
            if (@($w | Where-Object { $t -clike $_ }).Count -ne 1 -or $px -gt $lblAlPat.Width - 16 -or -not $tip.GetToolTip($lblAlPat).EndsWith($e.Text)) { $b23 += "$($c[0]), $lg : « $t », $px px pour $($lblAlPat.Width)" }
        } finally { $script:Lang = 'fr' }
    } }
    # Derniere mesure trop courte : la disquette en main d abord, a mesurer de nouveau ; remedes « reecrire » d un melange charge
    $n23.D = 'BETA'
    foreach ($lg in 'fr', 'en') { $script:Lang = $lg; try {
        $a = $(if ($lg -ceq 'en') { 'To do: measure this disk again, "Full (0-79)"' } else { 'À faire : mesurez de nouveau cette disquette, « Complet (0-79) »' }); $z = $(if ($lg -ceq 'en') { '; see the tooltip for the rest' } else { " ; la suite est dans l'infobulle" })
        foreach ($c in @(@('trop courte, une autre attend', 'cover', @('GAMMA'), @(), $false, $(if ($lg -ceq 'en') { "$a; measure some disks with GAMMA" } else { "$a ; mesurez des disquettes avec GAMMA" })), @('trop courte, tous les remedes', 'cover', @('GAMMA'), @('BETA'), $true, "$a$z"), @('trop courte, noms longs', 'again', @($W1, $W2), @($W1), $true, "$a$z"),
                         @('disquette en bon etat', 'bad', @('GAMMA'), @('BETA'), $true, $(if ($lg -ceq 'en') { 'To do: measure some disks; untick a setting (see the tooltip), then rewrite; write another IPF image' } else { "À faire : mesurez des disquettes ; décochez un réglage (voir l'infobulle), puis réécrivez ; écrivez une autre image IPF" })),
                         @('autre disquette', '', @('GAMMA'), @('BETA'), $true, $(if ($lg -ceq 'en') { 'To do: measure some disks; untick a setting (see the tooltip), then rewrite; write another IPF image' } else { "À faire : mesurez des disquettes ; décochez un réglage (voir l'infobulle), puis réécrivez ; écrivez une autre image IPF" })),
                         @('autre disquette, rien a reecrire', '', @('GAMMA'), @('BETA'), $false, $(if ($lg -ceq 'en') { '*another disk*' } else { "*écrivez l'image sur une autre disquette*" })))) {
            $nt = $(if ($c[1]) { Get-PatternCure $c[1] 'BETA' } else { T "Écrivez l'image sur une autre disquette, si la disquette mesurée vient d'une écriture à refaire :" })
            $e = @{ Text = ('Texte entier. ' * 60); Ts = @($c[2]); Ot = @($c[3]); Fu = @(if ($c[4]) { $n23 }); Rn = @(); Re = $false; But = $null }
            $lblAlPat.Text = $e.Text; $lblAlPat.Tag = [string](Get-PatternBrief $nt $e); Set-QualityTableHeight; $t = ([string]$lblAlPat.Text -split "`n")[0]
            $px = [System.Windows.Forms.TextRenderer]::MeasureText($t, $lblAlPat.Font).Width
            if ($t -cnotlike $c[5] -or $px -gt $lblAlPat.Width - 16) { $b23 += "$($c[0]), $lg : « $t », $px px pour $($lblAlPat.Width)" }
        }
    } finally { $script:Lang = 'fr' } }
    # Etape 12u : melange rare : trois lecteurs cibles, et une derniere mesure par un lecteur sans aucune ecriture en memoire (vrai
    # texte de Get-PatternNoMemLine) : quatre consignes differentes ; l infobulle garde le texte entier
    foreach ($lg in 'fr', 'en') { $script:Lang = $lg; try {
        $cu = $script:DriveCurves; $script:DriveCurves = @{ 'ALPHA>DELTA|std_h0' = @{ Drive = 'ALPHA'; Target = 'DELTA'; Date = $XD; Spec = '0=60:40=44'; Family = ''; Calc = $script:CalibCalc } }
        try { $nt = [string](Get-PatternNoMemLine 'DELTA' -Page) } finally { $script:DriveCurves = $cu }
        foreach ($c in @(@('GAMMA', 'BETA'), @($W1, $W2))) {
            $n23.D = $c[1]; $e = @{ Text = ('Texte entier. ' * 60); Ts = @($c[0]); Ot = @($c[1]); Fu = @($n23); Rn = @(); Re = $false; But = $null }
            $lblAlPat.Text = $e.Text; $lblAlPat.Tag = [string](Get-PatternBrief $nt $e); Set-QualityTableHeight; $t = ([string]$lblAlPat.Text -split "`n")[0]; $px = [System.Windows.Forms.TextRenderer]::MeasureText($t, $lblAlPat.Font).Width
            if (-not $nt -or -not $t.StartsWith($(if ($lg -ceq 'en') { 'To do: measure ' } else { 'À faire : mesurez ' })) -or $px -gt $lblAlPat.Width - 16 -or -not $tip.GetToolTip($lblAlPat).EndsWith($e.Text)) { $b23 += "melange rare, $($c[0]), $lg : « $t », $px px pour $($lblAlPat.Width)" }
        }
    } finally { $script:Lang = 'fr' } }
    $lblAlPat.Font = $f23; $pnQ.Width = 788; $pnQ.Height = 340; Reset-Pn
    Chk 'N23' ($b23.Count -eq 0) "ligne courte a la taille minimale, tous les remedes, deux lecteurs cibles, noms longs, derniere mesure : elle tient dans la largeur et dit d abord la mesure a faire ; texte entier en infobulle ; ecarts : $(if ($b23.Count) { $b23 -join ' | ' } else { 'aucun' })"
} catch { $script:Lang = 'fr'; $script:WrRun = $null; $script:Restore = $null; Chk 'N1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }
$lblWPat = $null; $lblAlPat = $null

'--- E : parcours entier'
try {
    # Decision reelle de l ecriture (Get-PatternPlan), arretee a la conversion de l image, faite par gw
    function Get-PatternCtxWhy { return '' }; function Get-PatternOptWhy { return '' }; function Test-ContentRefApplies { return $true }; function Test-ContentOff { return $false }
    function New-PatternRef([string]$image) { return @{ Path = ''; Why = 'essai' } }
    $stOp = @{ Text = '' }; $status = New-Object System.Windows.Forms.Control; $numWRepair = @{ Value = 3 }; $script:TempDir = $here
    function Get-PkPlan { $script:WrRun = $null; $p = Get-PatternPlan 'suite.ipf' $true $tw 'BETA' $xp $null @{ Post = $true; Blocker = '' } @(0, 1) '' @() 'hfreq' (New-FkWf); return "$($p.Why) $($null -ne $p.Tab[0]) $($null -ne $p.Tab[1])" }
    Reset-Pk; Set-Setting 'patternTable' $false; Import-Settings ('{}' | ConvertFrom-Json) @('patternTable'); $p0 = Get-PkPlan
    $l0 = End-PkWrite 'essai.ipf' 'z'; $script:Log.Clear()
    $script:PkLearn = $true; $btnAlStart.PerformClick(); $qs = @($script:FkAsk | ForEach-Object { $_.Heading }) -join ' | '; $out = $script:PkOut; $s = Get-PatternStateText; $pw = Get-PkPlan
    $script:FkAsk = @(); $script:PkLearn = $false; $cmbAlPreset.SelectedIndex = 1; $btnAlStart.PerformClick(); $q2 = @($script:FkAsk).Count
    $ok = ($p0 -ceq 'notab False False' -and $l0.EndsWith(' Cette mesure apprendra aussi la table par motif si elle porte sur les cylindres 0 à 79 des deux têtes (« Complet (0-79) », têtes 0+1).') -and $script:PkRun[0] -ceq '80 0+1' -and $qs -ceq "$H80 | Apprendre la table par motif ?" -and $out -ceq 'stored' -and
           $s.StartsWith("ALPHA → BETA : $fS, 8 zone(s), apprise le ") -and $pw -ceq 'ref True True' -and $q2 -eq 0 -and (Get-FkGap $script:PatternTables[$TK] $want1) -le 1)
    Chk 'E1' $ok "reglage par defaut, aucune table ($p0) ; ecriture soignee d un IPF ; mesure « Standard » : « $qs », 80 cylindres mesures, table apprise ($out) et montree (« $($s -replace "`n", ' / ') ») ; ecriture suivante avec elle ($pw) ; plus de question ($q2)"
    # Variante manquee puis rattrapee : selection gardee, refus en fenetre, mesure complete ensuite
    Reset-Pk; [void](End-PkWrite 'essai.ipf' 'z'); $script:PkLearn = $true; $script:PkRep[$H80] = 'alt'; $btnAlStart.PerformClick(); $o1 = $script:PkOut; $n1 = @($script:FkMsg).Count; $cmbAlPreset.SelectedIndex = 2; $btnAlStart.PerformClick()
    Chk 'E2' ($o1 -ceq 'refused' -and $n1 -eq 1 -and [string]$script:FkMsg[0] -clike "*$RxM" -and $script:PkOut -ceq 'stored' -and @($script:FkAsk | Where-Object { $_.Heading -ceq $H80 }).Count -eq 1) "selection gardee : refus en fenetre avec son remede ; remede suivi : table apprise, sans nouvelle question ($o1, $n1 fenetre, puis $($script:PkOut))"
} catch { Chk 'E1' $false "erreur : $($_.Exception.Message) $($_.InvocationInfo.ScriptLineNumber)" }

"=== bilan logic-table-motif-parcours : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
