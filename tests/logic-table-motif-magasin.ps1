param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3 (etape 12, lot 2, premiere moitie) : magasin des tables par motif (143) et champ Pat de la memoire d une
# ecriture pour un lecteur cible (172). Fonctions reelles de tous les modules fn (arbre syntaxique, dot-source), constantes
# reelles de 040 ; bouchons pour le journal, l enregistrement et les fenetres. Aucun bloc C# compile, aucun gw. Donnees
# fabriquees : lecteurs « ALPHA » (qui ecrit) et « BETA » (lecteur cible). Textes attendus ecrits ici en toutes lettres.
#  F   textes compacts : aller-retour, bornes (200 ns, reponse de 0,4 a 1,6), nombre de valeurs, ecritures refusees.
#  V   validite (Get-PatternTable, Test-PatternStale) : calcul de calibration change, regle changee, courbe croisee refaite
#      (la tete concernee seulement) ou absente, remplacee par une calibration de l autre sorte (commune, par tete), aucune zone, autre famille ; raison en francais et en anglais.
#  10  configuration : aller-retour par le texte JSON, sans bloc, V 2, 26 valeurs et autres refus, entree saine a cote
#      gardee ; ALPHA ou BETA renomme (vraie Edit-DriveData), conflit, retrait ; oubli des deux familles ; l annulation et
#      l oubli du recalage laissent la table ; « Effacer les calibrations » : fenetre, magasin, journal.
#  7c  memoire d une ecriture faite avec la table : KLearn faux, Pat.KL vrai, raison de la relecture, ligne de fin, jamais
#      « son facteur n a pas ete mesure » ; ecriture sans table : promesse du premier apprentissage ; tete sans facteur
#      mesure ; sans empreinte ; configuration (memoires plus anciennes comprises) ; champ illisible.
#  D   reglage decoche : rien d ecrit, rien de lu : memes champs de memoire que ceux du commit 4db9e1e, meme texte de
#      configuration avec ou sans table en magasin, meme journal de fin d ecriture.
# Non couvert ici : vraies Save-Config et Load-Config (C2w et C2x de logic-lecteurs-registre), file des commandes gw
# (logic-table-motif-ecriture), emploi de la table a l ecriture et apprentissage (lots suivants), materiel.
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
$mods = Join-Path $Wt 'src\modules'
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$fns = New-Object System.Collections.Generic.List[string]
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-4]\d\d-fn-' } | Sort-Object Name)) {
    foreach ($fd in (Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)) { $fns.Add($fd.Extent.Text) }
}
foreach ($s in (Get-Ast (Join-Path $mods '000-entete.ps1')).EndBlock.Statements) { $t = $s.Extent.Text; if ($t -match '^\$script:(Version|VersionLabel|CalibCalc|CalibCalcHd|ContentCalc)\s*=') { $fns.Add($t) } }
$gen = Join-Path $here 'gen-table-motif-magasin.ps1'
[System.IO.File]::WriteAllText($gen, (($fns.ToArray() -join "`r`n`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen
. (Join-Path $mods '040-etat-formats.ps1')

# --- Bouchons et etat ---------------------------------------------------------------------------------------------------
$script:Log = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:Log.Add($text) }
$script:Saves = 0
function Save-Config { $script:Saves++; return $true }
$script:MsgText = ''
function Show-AppMessage([string]$Text, [string]$Title = '', $Buttons = 'OK', $Icon = 'Information') { $script:MsgText = $Text; return 'Yes' }
function Get-AppBusy([switch]$Text) { return '' }
function Update-PrecompForImage($p) { }
function Get-TargetWriteLearnHow($wf, [bool]$slow, [string]$img) { return '' }
function Get-IpfProtectedKeys($img) { return @{} }
$cmbDrive = New-Object System.Windows.Forms.ComboBox; $cmbDrive.Text = 'ALPHA'
$txtWFile = New-Object System.Windows.Forms.TextBox; $lblWCal = New-Object System.Windows.Forms.Label; $pbWCal = New-Object System.Windows.Forms.ProgressBar
$XD = '12/11/2026 15:20'; $NAN = [double]::NaN
function Reset-Fk([bool]$on = $true) {
    $script:Log.Clear(); $script:Saves = 0; $script:MsgText = ''; $script:Lang = 'fr'; $script:Restore = $null
    $script:TargetRecal = @{}; $script:LastTargetWrites = @{}; $script:TargetRecalSince = @{}; $script:TargetWritePending = $null; $script:TargetRecalLegacy = $null
    $script:PatternTables = @{}; $script:OldCalib = $null; $script:LevelShifts = @{}; $script:LevelBrands = @(); $script:ContentMeasures = @(); $script:TargetDrives = @{}; $script:DriveLast = @{}
    $script:DriveCurves = @{}
    foreach ($k in 'ALPHA>BETA|std_h0', 'ALPHA>BETA|std_h1', 'ALPHA>BETA|long_h0', 'ALPHA>BETA|long_h1') { $script:DriveCurves[$k] = @{ Drive = 'ALPHA'; Target = 'BETA'; Date = $XD; Spec = '0=60:40=44'; Family = 'Standard 2 us'; Calc = $script:CalibCalc } }
    Set-Setting 'patternTable' $on
}
# Table de la tete h, zone z : 27 valeurs distinctes en ns, au dixieme ; classe 5 non deplacee
function New-FkNs([int]$h, [int]$z) { $v = New-Object 'double[]' 27; for ($i = 0; $i -lt 27; $i++) { $v[$i] = [math]::Round(($i - 13) * 1.5 + 10 * $h + $z + 0.1, 1) }; $v[5] = $NAN; return , $v }
function New-FkEntry([string]$fam = 'std', [int[]]$heads = @(0, 1)) {
    $d = @{}; $n = @{}; $p = @{}
    foreach ($h in $heads) { foreach ($z in 0..3) { $d["$h.$z"] = ConvertTo-PatternNsText (New-FkNs $h $z); $n["$h.$z"] = (@(1..27 | ForEach-Object { 600 + $_ }) -join ','); $p["$h.$z"] = 15 + $z } }
    return @{ V = 1; At = '2026-11-22 11:00:00'; Date = '22/11/2026 10:00'; Image = 'essai.ipf'; Calc = $script:CalibCalc; Rule = $script:TargetRule; XKey = @{ '0' = "$($fam)_h0"; '1' = "$($fam)_h1" }; XDate = @{ '0' = $XD; '1' = $XD }
              OTab = @{ '0' = -23.0; '1' = 4.0 }; R = (ConvertTo-PatternCoefText $script:PatternR); A = (ConvertTo-PatternCoefText $script:PatternA); B = (ConvertTo-PatternCoefText $script:PatternB)
              D = $d; N = $n; P = $p; Base = @{ '0.0' = (ConvertTo-PatternNsText (New-FkNs 0 0)) }; Reads = 2 }
}
function Get-Sig($o) { return ($o | ConvertTo-Json -Depth 8 -Compress) }
function Test-SameNs($a, $b) {
    if ($null -eq $a -or $null -eq $b -or @($a).Count -ne @($b).Count) { return $false }
    for ($i = 0; $i -lt @($a).Count; $i++) { $x = [double]$a[$i]; $y = [double]$b[$i]; if ([double]::IsNaN($x) -ne [double]::IsNaN($y)) { return $false }; if (-not [double]::IsNaN($x) -and [math]::Abs($x - $y) -gt 1e-9) { return $false } }
    return $true
}

# =====================================================================================================================
'--- F : textes compacts'
Reset-Fk
$v = New-FkNs 1 2; $tx = ConvertTo-PatternNsText $v; $bk = ConvertFrom-PatternNsText $tx
$z26 = (@(1..26 | ForEach-Object { '0' }) -join ',')
Chk 'F1' ((Test-SameNs $v $bk) -and $bk -is [double[]] -and ($tx -split ',').Count -eq 27 -and ($tx -split ',')[5] -ceq 'x' -and ($tx -split ',')[0] -ceq '-74' -and ($tx -split ',')[13] -ceq '121') "27 valeurs au dixieme de ns, classe non deplacee en x : relues a l identique ($tx)"
$f2 = @(foreach ($t in @($z26, "$z26,0,0", "$z26,2001", "$z26,-2001", "$z26,1.5", "$z26,X", "$z26,", '', "$z26, 1", "$z26,NaN")) { if ($null -ne (ConvertFrom-PatternNsText $t)) { "« $t »" } })
$e200 = ConvertFrom-PatternNsText "$z26,2000"; $m200 = ConvertFrom-PatternNsText "$z26,-2000"
Chk 'F2' ($f2.Count -eq 0 -and $e200[26] -eq 200 -and $m200[26] -eq -200) "26 et 28 valeurs, +/- 200,1 ns, decimale, X, fin vide, espace, NaN : refuses ; +/- 200 ns admis ; acceptes a tort : $(if ($f2.Count) { $f2 -join ' ' } else { 'aucun' })"
$n1 = ConvertFrom-PatternCountText (ConvertTo-PatternCountText @(1..27 | ForEach-Object { 1000000 * $_ }))
$r1 = ConvertFrom-PatternCoefText (ConvertTo-PatternCoefText $script:PatternR) 0.4 1.6; $a1 = ConvertFrom-PatternCoefText (ConvertTo-PatternCoefText $script:PatternA)
$k17 = (@(1..17 | ForEach-Object { '1000' }) -join ',')
$f3 = @(foreach ($t in @($k17, "$k17,399", "$k17,1601", "$k17,1000,1000", "$k17,-1000", "$k17,1.0")) { if ($null -ne (ConvertFrom-PatternCoefText $t 0.4 1.6)) { "« $t »" } })
Chk 'F3' ($n1[26] -eq 27000000 -and $null -eq (ConvertFrom-PatternCountText "$z26,-1") -and $null -eq (ConvertFrom-PatternCountText $z26) -and (Test-SameNs $r1[0] $script:PatternR[0]) -and (Test-SameNs $r1[1] $script:PatternR[1]) -and (Test-SameNs $a1[1] $script:PatternA[1]) -and $f3.Count -eq 0 -and
          (ConvertFrom-PatternCoefText "$k17,400" 0.4 1.6)[1][8] -eq 0.4 -and (ConvertFrom-PatternCoefText "$k17,1600" 0.4 1.6)[1][8] -eq 1.6) "effectifs et reponses (18 milliemes, tete 0 puis tete 1) relus a l identique ; reponse de 0,4 a 1,6 admise, 0,399 et 1,601 refuses ; acceptes a tort : $(if ($f3.Count) { $f3 -join ' ' } else { 'aucun' })"

# =====================================================================================================================
'--- V : validite'
Reset-Fk; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry
$t0 = Get-PatternTable 'ALPHA' 'BETA' 'std' 0; $t1 = Get-PatternTable 'ALPHA' 'BETA' 'std' 1
$v1 = ($t0 -and $t1 -and $t0.D -is [double[][]] -and $t0.D.Count -eq 4 -and $t0.R -is [double[]] -and (Test-SameNs $t0.R $script:PatternR[0]) -and (Test-SameNs $t1.A $script:PatternA[1]) -and (Test-SameNs $t1.B $script:PatternB[1]) -and $t0.OTab -eq -23 -and $t1.OTab -eq 4 -and (@($t0.Has) -join ',') -ceq 'True,True,True,True')
foreach ($z in 0..3) { if (-not (Test-SameNs $t0.D[$z] (New-FkNs 0 $z)) -or -not (Test-SameNs $t1.D[$z] (New-FkNs 1 $z))) { $v1 = $false } }
Chk 'V1' ($v1 -and (Test-PatternStale 'ALPHA' 'BETA' 'std') -ceq '' -and (Test-PatternStale 'ALPHA' 'BETA' 'std' 1) -ceq '') "table valable des deux tetes : quatre zones, reponses et recalage de la bonne tete ; aucune raison"
$e = New-FkEntry; $e.D.Remove('0.1'); $e.D['0.3'] = (@(1..27 | ForEach-Object { 'x' }) -join ','); $script:PatternTables['ALPHA>BETA|std'] = $e
$t0 = Get-PatternTable 'ALPHA' 'BETA' 'std' 0
Chk 'V2' ((@($t0.Has) -join ',') -ceq 'True,False,True,False' -and [double]::IsNaN($t0.D[1][13]) -and $t0.D[1].Count -eq 27 -and [double]::IsNaN($t0.D[3][0])) "zone absente et zone dont aucune classe n est deplacee : non apprises, 27 classes non deplacees"
$M6 = "la table ne vaut plus : courbe croisée ou calcul de calibration changé depuis l'apprentissage ; réapprenez-la avec le lecteur cible"   # aucune copie de la configuration ici (avec une copie : logic-table-motif-secours, S13)
$M7 = "la table ne vaut plus : elle a été apprise avec un autre calcul que celui de cette version ; réapprenez-la avec le lecteur cible"   # courbe intacte : la retablir ne servirait a rien
$vb = @()
function Add-FkCommon([string]$date) { $script:DriveCurves['ALPHA>BETA|std'] = @{ Drive = 'ALPHA'; Target = 'BETA'; Head = $null; Date = $date; Spec = '0=61:40=45'; Family = 'Standard 2 us'; Calc = $script:CalibCalc } }
foreach ($c in 'calc', 'regle', 'calc-et-courbe1', 'courbe1', 'sans-courbe1', 'date-vide1', 'sans-zone1', 'famille', 'absente', 'commune-puis-tetes', 'tetes-puis-commune', 'commune', 'commune-plus-ancienne') {
    Reset-Fk; $e = New-FkEntry; $fam = 'std'; $script:PatternTables['ALPHA>BETA|std'] = $e
    $want = @($false, $false, $M6, $M6, $M6)   # tete 0 valable, tete 1 valable, raison tete 0, raison tete 1, raison des deux
    switch ($c) {
        'calc' { $e.Calc = '12.7'; $want = @($false, $false, $M7, $M7, $M7) }
        'regle' { $e.Rule = '1'; $want = @($false, $false, $M7, $M7, $M7) }
        'calc-et-courbe1' { $e.Calc = '12.7'; $script:DriveCurves['ALPHA>BETA|std_h1'].Date = '20/12/2026 09:00'; $want = @($false, $false, $M7, $M7, $M7) }
        'courbe1' { $script:DriveCurves['ALPHA>BETA|std_h1'].Date = '20/12/2026 09:00'; $want = @($true, $false, '', $M6, '') }
        'sans-courbe1' { $script:DriveCurves.Remove('ALPHA>BETA|std_h1') }   # une seule courbe par tete : aucune ecriture soignee ne l emploie (Get-DriveFamilyCurves)
        'date-vide1' { $e.XDate['1'] = ''; $script:DriveCurves['ALPHA>BETA|std_h1'].Date = ''; $want = @($true, $false, '', $M6, '') }
        'sans-zone1' { foreach ($z in 0..3) { $e.D.Remove("1.$z") }; $want = @($true, $false, '', '', '') }
        'famille' { $fam = 'long'; $want = @($false, $false, '', '', '') }
        'absente' { $script:PatternTables = @{}; $want = @($false, $false, '', '', '') }
        # Courbe commune et courbes par tete toutes les deux au magasin : seule compte celle qu une ecriture emploie
        'commune-puis-tetes' { Add-FkCommon '01/11/2026 09:00'; foreach ($q in '0', '1') { $e.XKey[$q] = 'std'; $e.XDate[$q] = '01/11/2026 09:00' } }
        'tetes-puis-commune' { Add-FkCommon '20/12/2026 09:00' }
        'commune' { Add-FkCommon '20/12/2026 09:00'; foreach ($q in '0', '1') { $e.XKey[$q] = 'std'; $e.XDate[$q] = '20/12/2026 09:00' }; $want = @($true, $true, '', '', '') }
        'commune-plus-ancienne' { Add-FkCommon '01/11/2026 09:00'; $want = @($true, $true, '', '', '') }
    }
    $got = @(($null -ne (Get-PatternTable 'ALPHA' 'BETA' $fam 0)), ($null -ne (Get-PatternTable 'ALPHA' 'BETA' $fam 1)), (Test-PatternStale 'ALPHA' 'BETA' $fam 0), (Test-PatternStale 'ALPHA' 'BETA' $fam 1), (Test-PatternStale 'ALPHA' 'BETA' $fam))
    if (($got -join '|') -cne ($want -join '|')) { $vb += "$c : $($got -join '|')" }
}
Reset-Fk; $e = New-FkEntry; $e.Calc = '12.7'; $script:PatternTables['ALPHA>BETA|std'] = $e; $script:Lang = 'en'; $m6e = Test-PatternStale 'ALPHA' 'BETA' 'std'; $script:Lang = 'fr'
Chk 'V3' ($vb.Count -eq 0 -and $m6e -ceq 'the table is no longer valid: it was learned with a different calculation from the one of this version; learn it again with the target drive') "calcul ou regle change : plus de table, et retablir la courbe n est pas propose ; courbe croisee refaite : la tete concernee seulement ; courbe commune et courbes par tete au magasin : table valable seulement sur celle qu une ecriture emploie ; sans zone, autre famille, sans entree : rien a dire ; anglais : « $m6e » ; ecarts : $(if ($vb.Count) { $vb -join ' ; ' } else { 'aucun' })"

# =====================================================================================================================
'--- 10 : magasin, configuration, renommage, oubli'
Reset-Fk; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry; $script:PatternTables['ALPHA>BETA|long'] = New-FkEntry 'long' @(0); $script:PatternTables['ALPHA>BETA|long'].Base = @{}
$j0 = Get-Sig (Export-PatternTables); $back = $j0 | ConvertFrom-Json
$script:PatternTables = @{ 'X>Y|std' = New-FkEntry }; $im = Import-PatternTables $back
$tb = Get-PatternTable 'ALPHA' 'BETA' 'std' 1
Chk '10a' ($im.N -eq 2 -and $im.Bad -eq 0 -and $script:PatternTables.Count -eq 2 -and (Get-Sig (Export-PatternTables)) -ceq $j0 -and (Test-SameNs $tb.D[2] (New-FkNs 1 2)) -and -not $j0.Contains('"base":{}') -and $script:PatternTables['ALPHA>BETA|std'].Reads -eq 2 -and $script:PatternTables['ALPHA>BETA|std'].P['1.3'] -eq 18) "aller-retour par le texte JSON : deux tables identiques ($($j0.Length) caracteres), l ancien contenu du magasin remplace"
$n0 = @(foreach ($x in @($null, 'texte', 5, @(1, 2))) { $script:PatternTables = @{ 'X>Y|std' = @{} }; $i = Import-PatternTables $x; "$($i.N)$($i.Bad)$($script:PatternTables.Count)" }) -join ','
$script:PatternTables = $null; $nn = (Export-PatternTables).Count; $script:PatternTables = @{}
Chk '10b' ($n0 -ceq '000,000,000,000' -and $nn -eq 0 -and (Export-PatternTables).Count -eq 0) "sans bloc (ou bloc d une autre nature) : magasin vide, rien de compte ; magasin vide ou absent : rien a ecrire"
$z17 = (@(1..17 | ForEach-Object { '0' }) -join ',')
$bads = [ordered]@{
    'a 0,401' = @{ a = "$z17,401" }; 'a -0,401' = @{ a = "$z17,-401" }; 'b 0,401' = @{ b = "$z17,401" }; 'b -0,401' = @{ b = "$z17,-401" }
    'recalage 32,1' = @{ oTab = [pscustomobject]@{ '0' = 0; '1' = 32.1 } }; 'recalage -32,1' = @{ oTab = [pscustomobject]@{ '0' = -32.1; '1' = 0 } }
    'V 2' = @{ v = 2 }; 'V absent' = @{ v = $null }; '26 valeurs' = @{ d = [pscustomobject]@{ '0.0' = $z26 } }; '200,1 ns' = @{ d = [pscustomobject]@{ '0.0' = "$z26,2001" } }; 'reponse 1,601' = @{ r = "$k17,1601" }; 'reponse 0,399' = @{ r = "$k17,399" }
    '17 reponses' = @{ a = $z17 }; 'effectifs d une zone absents' = @{ n = [pscustomobject]@{ '0.0' = (@(1..27) -join ',') } }; '26 effectifs' = @{ n = [pscustomobject]@{ '0.0' = $z26 } }; 'aucune zone' = @{ d = [pscustomobject]@{} }
    'zone 0.4' = @{ d = [pscustomobject]@{ '0.4' = "$z26,0" } }; 'table texte' = @{ d = 'x' }; 'recalage illisible' = @{ oTab = [pscustomobject]@{ '0' = 'abc'; '1' = 0 } }; 'table vue 28 valeurs' = @{ base = [pscustomobject]@{ '0.0' = "$z26,0,0" } } }
$b10 = @()
foreach ($bn in @($bads.Keys)) {
    $o = $j0 | ConvertFrom-Json
    foreach ($k in @($bads[$bn].Keys)) { $o.'ALPHA>BETA|std'.$k = $bads[$bn][$k] }
    $i = Import-PatternTables ((Get-Sig $o) | ConvertFrom-Json)
    if ($i.N -ne 1 -or $i.Bad -ne 1 -or -not $script:PatternTables.ContainsKey('ALPHA>BETA|long') -or $script:PatternTables.Count -ne 1) { $b10 += "$bn ($($i.N)/$($i.Bad))" }
}
foreach ($bk in 'ALPHA|std', 'ALPHA>BETA', 'ALPHA>BETA|hd', 'ALPHA>BETA|std_h0') { $o = New-Object PSObject; Add-Member -InputObject $o -MemberType NoteProperty -Name $bk -Value ($j0 | ConvertFrom-Json).'ALPHA>BETA|std'; $i = Import-PatternTables $o; if ($i.N -ne 0 -or $i.Bad -ne 1) { $b10 += "cle $bk" } }
Chk '10c' ($b10.Count -eq 0) "$($bads.Count) entrees refusees (V 2, 26 valeurs, au-dela de 200 ns, reponse hors de 0,4 a 1,6...) et 4 cles illisibles : ignorees et comptees une fois, l autre table gardee ; ecarts : $(if ($b10.Count) { $b10 -join ' ; ' } else { 'aucun' })"
# Aux bornes : admis et relus tels quels ; bornes = plafond du recalage et plus petite reponse R admise ; valeurs livrees dedans
$o = $j0 | ConvertFrom-Json; $o.'ALPHA>BETA|std'.a = "$z17,400"; $o.'ALPHA>BETA|std'.b = "$z17,-400"; $o.'ALPHA>BETA|std'.oTab = [pscustomobject]@{ '0' = -32; '1' = 32 }
$i = Import-PatternTables ((Get-Sig $o) | ConvertFrom-Json); $eb = $script:PatternTables['ALPHA>BETA|std']; $wide = 0.0
foreach ($h in 0, 1) { foreach ($x in @($script:PatternA[$h]) + @($script:PatternB[$h])) { $wide = [math]::Max($wide, [math]::Abs($x)) } }
Chk '10c2' ($i.N -eq 2 -and $i.Bad -eq 0 -and $eb.OTab['0'] -eq -32 -and $eb.OTab['1'] -eq 32 -and $eb.A.EndsWith(',400') -and $eb.B.EndsWith(',-400') -and $script:TargetRecalCapNs -eq 32 -and $script:PatternRMin -eq 0.4 -and $wide -lt $script:PatternRMin) "recalage de +/- 32 ns, effets des voisins de +/- 0,4 : admis ; valeurs livrees : $wide au plus"
Reset-Fk; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry; $script:PatternTables['ALPHA>BETA|long'] = New-FkEntry 'long'; $script:PatternTables['GAMMA>BETA|std'] = New-FkEntry
$s0 = Get-Sig (ConvertTo-PatternCfg $script:PatternTables['ALPHA>BETA|std'])
$ck = Edit-DriveData 'ALPHA' 'DELTA' -Check; $kc = @($script:PatternTables.Keys | Sort-Object) -join ' '
$e1 = Edit-DriveData 'ALPHA' 'DELTA'; $k1 = @($script:PatternTables.Keys | Sort-Object) -join ' '
$okD = ($null -ne (Get-PatternTable 'DELTA' 'BETA' 'std' 0) -and $null -eq (Get-PatternTable 'ALPHA' 'BETA' 'std' 0) -and (Get-Sig (ConvertTo-PatternCfg $script:PatternTables['DELTA>BETA|std'])) -ceq $s0)
$e2 = Edit-DriveData 'BETA' 'ZETA'; $k2 = @($script:PatternTables.Keys | Sort-Object) -join ' '
$script:PatternTables['OMEGA>ZETA|std'] = New-FkEntry
$e3 = Edit-DriveData 'DELTA' 'OMEGA'; $k3 = @($script:PatternTables.Keys | Sort-Object) -join ' '
$script:PatternTables.Remove('OMEGA>ZETA|std'); $e4 = Edit-DriveData 'DELTA' ''; $k4 = @($script:PatternTables.Keys | Sort-Object) -join ' '
Chk '10d' ($ck.Ok -and $kc -ceq 'ALPHA>BETA|long ALPHA>BETA|std GAMMA>BETA|std' -and $e1.Ok -and $k1 -ceq 'DELTA>BETA|long DELTA>BETA|std GAMMA>BETA|std' -and $okD -and $e2.Ok -and $k2 -ceq 'DELTA>ZETA|long DELTA>ZETA|std GAMMA>ZETA|std' -and
           -not $e3.Ok -and $e3.Why -and $k3 -ceq 'DELTA>ZETA|long DELTA>ZETA|std GAMMA>ZETA|std OMEGA>ZETA|std' -and $e4.Ok -and $k4 -ceq 'GAMMA>ZETA|std') "ALPHA renomme, puis BETA : cles traduites, table inchangee et toujours valable avec ses courbes ; controle seul : rien ; cle d arrivee prise : refus sans effet ; lecteur retire : ses tables retirees ($k4)"
Reset-Fk; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry; $script:PatternTables['ALPHA>BETA|long'] = New-FkEntry 'long'; $script:PatternTables['BETA>ALPHA|std'] = New-FkEntry
$script:TargetRecal['ALPHA>BETA|std_h0'] = @{ Ns = -3.0; N = 1; Items = @(); XDate = $XD; XKey = 'std_h0'; Calc = $script:CalibCalc; At = '' }
[void](Set-TargetRecalSince 'ALPHA' 'BETA' (Get-Date)); [void](Remove-TargetRecal 'ALPHA' 'BETA' 'std'); $nk = $script:PatternTables.Count
$r1 = Remove-PatternTable 'ALPHA' 'BETA'; $r2 = Remove-PatternTable 'ALPHA' 'BETA'; $kr = @($script:PatternTables.Keys) -join ' '; $script:PatternTables.Remove('BETA>ALPHA|std')
Chk '10e' ($script:TargetRecal.Count -eq 0 -and $nk -eq 3 -and $r1 -eq 2 -and $r2 -eq 0 -and $kr -ceq 'BETA>ALPHA|std' -and (Export-PatternTables).Count -eq 0) "recalage oublie ou annule : tables gardees ; oubli de la table : les deux familles du couple ($r1), pas le couple inverse, puis bloc absent"
Reset-Fk; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry; $script:PatternTables['ALPHA>BETA|long'] = New-FkEntry 'long'
function Get-CalibResetAfterText { return 'ensuite' }
function Backup-ConfigBeforeRef($c, [string]$w) { return '' }
function Sync-PrecompCurves($d = $null) { }
function Get-DriveIds { return @() }
$script:PrecompStd = $script:PrecompStdDefault; $script:PrecompLong = $script:PrecompLongDefault
Reset-CalibProfiles; $mg = $script:MsgText; $lg = $script:Log.ToArray() -join "`n"; $np = $script:PatternTables.Count
Reset-Fk; Reset-CalibProfiles; $mg2 = $script:MsgText; $lg2 = $script:Log.ToArray() -join "`n"
Chk '10f' ($np -eq 0 -and $mg.Contains("Les tables par motif apprises pour un lecteur cible (2) sont effacées aussi. Leur copie de secours est gardée : une table revient avec sa courbe croisée si « Revenir à une calibration précédente » la rétablit, et si la copie la garde encore (deux versions au plus).") -and $lg.Contains('Tables par motif effacées avec les calibrations (2).') -and $mg2.Length -gt 50 -and -not $mg2.Contains('motif') -and -not $lg2.Contains('motif')) "« Effacer les calibrations » : la fenetre cite les deux tables, magasin vide, une ligne de journal ; sans table : rien de plus"

# =====================================================================================================================
'--- 7c : memoire de l ecriture'
$tw = @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' }
$xp = @{ T = @{ 0 = @{ Spec = '0=50:40=40'; Recal = -3 }; 1 = @{ Spec = '0=48:40=38'; Recal = 2 } } }
$rc = @{ O = @{ 0 = -3.4; 1 = 2.0 }; XDate = @{ 0 = $XD; 1 = $XD }; XKey = @{ 0 = 'std_h0'; 1 = 'std_h1' } }
$wf2 = @{ Apply = $true; K = @{ 0 = 0.74; 1 = 0.8 }; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; FMean = 0.77 }
$wf1 = @{ Apply = $true; K = @{ 0 = 0.74; 1 = 1.0 }; Src = @{ 0 = 'mesure'; 1 = 'defaut' }; FMean = 0.87 }
$wf0 = @{ Apply = $true; K = @{ 0 = 1.0; 1 = 1.0 }; Src = @{ 0 = 'defaut'; 1 = 'defaut' }; FMean = 1.0 }
$FP = [string[]]@(1..8 | ForEach-Object { "bloc$_" })
function New-FkTab { return @{ Q = 0.8; Tab = @{ 0 = (Get-PatternTable 'ALPHA' 'BETA' 'std' 0); 1 = (Get-PatternTable 'ALPHA' 'BETA' 'std' 1) }; W = @{ 0 = '0=55:40=44'; 1 = '0=47:40=37' }; Dir = @('0.0', '0.1', '12.1') } }
function New-FkMem($wf, $pat = $null, [string]$ts = '', [bool]$slow = $true, $t = $tw) { return (New-TargetWriteMemory $t $wf $xp $rc $slow $ts 'essai.ipf' @(0, 1) $true 160 $null $pat) }
function End-FkWrite($m, [bool]$print = $true, $rep = $null) {
    # Fin reelle d une ecriture reussie, sans controle rendu ou avec ($rep) ; $print : empreinte prise par le controle. Rend les lignes, sans la date
    $script:Log.Clear(); $script:LastTargetWrites = @{}
    if ($print) { $m.Fp = $FP; $m.FpTn = 40; $m.FpCell = 2000.0 }
    $script:TargetWritePending = $m; Complete-TargetWriteMemory $true $rep
    return (@($script:Log.ToArray()) -join "`n") -replace '\d\d/\d\d/\d{4} \d\d:\d\d', 'DATE'
}
$M10 = 'tête {0} : écriture faite avec la table par motif, son asymétrie ne dit rien de la courbe croisée'
$M16 = "Écriture pour le lecteur cible BETA faite avec la table par motif et gardée en mémoire (DATE, 160 piste(s)) : la table sert déjà, sans autre mesure. Facultatif : une mesure de cette disquette par le lecteur BETA dans l'onglet « Qualité & alignement » mettra la table à jour, pas la courbe croisée ALPHA → BETA. Pour cela, elle doit porter sur les cylindres 0 à 79 des deux têtes (« Complet (0-79) », têtes 0+1)."
$M16b = "Écriture pour le lecteur cible BETA faite avec la table par motif et gardée en mémoire (DATE, 160 piste(s)) : une mesure de cette disquette par le lecteur BETA ne mettra à jour ni la table, ni la courbe croisée ALPHA → BETA."
$OLD = "Écriture pour le lecteur cible BETA gardée en mémoire (DATE, 160 piste(s)) : une mesure de cette disquette par le lecteur BETA dans l'onglet « Qualité & alignement » pourra recaler la courbe croisée ALPHA → BETA."
$OLD1 = $OLD + " La tête 1 ne servira pas à ce recalage : son facteur n'a pas été mesuré sur la disquette elle-même."
$OLD0 = "Écriture pour le lecteur cible BETA terminée (DATE, 160 piste(s)) : elle ne pourra pas recaler la courbe croisée ALPHA → BETA, car son facteur n'a pas été mesuré sur la disquette elle-même."
$M17 = ' Cette mesure apprendra aussi la table par motif si elle porte sur les cylindres 0 à 79 des deux têtes (« Complet (0-79) », têtes 0+1).'
$M18 = "Table par motif, tête {0} non apprise : facteur de la disquette non mesuré sur elle. Pour l'apprendre, réécrivez l'image en « Soignée », disquette mesurée sur l'image à écrire avant l'écriture."

Reset-Fk; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry
$m = New-FkMem $wf2 (New-FkTab)
$tUsed = Get-PatternWriteTab $m.Pat 1
$script:PatternTables['ALPHA>BETA|std'].D['1.2'] = "$z26,0"      # le magasin change : la memoire garde ses valeurs
$c1 = ($m.H['0'].KLearn -eq $false -and $m.H['1'].KLearn -eq $false -and $m.H['0'].KMeasured -and [string]$m.H['0'].KSrc -ceq 'mesure' -and $m.Pat.KL['0'] -eq $true -and $m.Pat.KL['1'] -eq $true -and $m.Pat.Q -eq 0.8 -and
       (@($m.Pat.Dir) -join ',') -ceq '0.0,0.1,12.1' -and $m.Pat.W['1'] -ceq '0=47:40=37' -and $m.Pat.OTab['0'] -eq -23 -and (Test-SameNs $tUsed.D[2] (New-FkNs 1 2)) -and (Test-SameNs (Get-PatternWriteTab $m.Pat 1).D[2] (New-FkNs 1 2)) -and (Test-SameNs $tUsed.R $script:PatternR[1]) -and [string]$m.H['1'].W -ceq '0=48:40=38')
Chk '7c1' $c1 'ecriture avec la table : KLearn faux et Pat.KL vrai pour les deux tetes, origine du facteur gardee ; table, profils, recalage et pistes directes en valeurs (un changement du magasin n y touche pas)'
$w0 = Get-TargetWriteKLearnWhy $m '0'; $nl = Get-TargetWriteNoLearn $m
$mL = New-FkMem $wf1 (New-FkTab); $w1 = Get-TargetWriteKLearnWhy $mL '1'
$m.OldRule = $true; $wo = Get-TargetWriteKLearnWhy $m '0'; $m.Remove('OldRule')
$script:Lang = 'en'; $we = Get-TargetWriteKLearnWhy $m '1'; $script:Lang = 'fr'
Chk '7c2' ($w0 -ceq ($M10 -f '0') -and $nl.All -and $w1 -ceq ($M10 -f '1') -and $wo.Contains("règle d'une version précédente") -and $we -ceq 'head 1: written with the pattern table, its asymmetry says nothing about the cross curve') "raison de la relecture : « $w0 », aussi pour une tete sans facteur mesure (avant l origine du facteur) ; une regle anterieure passe avant ; anglais : « $we »"
$l1 = End-FkWrite (New-FkMem $wf2 (New-FkTab)); $kept = $script:LastTargetWrites['ALPHA>BETA']
$l2 = End-FkWrite (New-FkMem $wf1 (New-FkTab)); $l3 = End-FkWrite (New-FkMem $wf0 (New-FkTab)); $l4 = End-FkWrite (New-FkMem $wf2 (New-FkTab)) $false
$c3 = ($l1 -ceq $M16 -and $kept.Pat.Q -eq 0.8 -and $l2 -ceq ($M16 + "`n" + ($M18 -f '1')) -and $l3 -ceq ($M16b + "`n" + ($M18 -f '0') + "`n" + ($M18 -f '1')) -and $l4 -ceq $M16b -and -not ($l1 + $l2 + $l3 + $l4).Contains("son facteur n'a pas été mesuré"))
Chk '7c3' $c3 "fin d une ecriture avec la table : une mesure mettra la table a jour ; tete 1 sans facteur mesure : nommee ; aucune tete, ou disquette sans empreinte : aucune promesse ; jamais « son facteur n a pas ete mesure »$(if (-not $c3) { " ; lignes : $l1 // $l2 // $l3 // $l4" })"
# Table incomplete au magasin : la mesure n est pas « facultative », la partie manquante est nommee (tete, zone)
$tf = New-FkTab; $M16c = "Écriture pour le lecteur cible BETA faite avec la table par motif et gardée en mémoire (DATE, 160 piste(s)) : la table sert déjà, mais il lui manque : {0}. Une mesure de cette disquette par le lecteur BETA dans l'onglet « Qualité & alignement » la complétera, sans changer la courbe croisée ALPHA → BETA ; faites-la tant que ce lecteur est branché à ce PC. Pour cela, elle doit porter sur les cylindres 0 à 79 des deux têtes (« Complet (0-79) », têtes 0+1)."
$ef = $script:PatternTables['ALPHA>BETA|std']; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry 'std' @(0); $i1 = End-FkWrite (New-FkMem $wf2 $tf); $i3 = End-FkWrite (New-FkMem $wf1 $tf); $script:Lang = 'en'; $i4 = End-FkWrite (New-FkMem $wf2 $tf); $script:Lang = 'fr'
$script:PatternTables['ALPHA>BETA|std'] = New-FkEntry; $script:PatternTables['ALPHA>BETA|std'].D.Remove('0.3'); $i2 = End-FkWrite (New-FkMem $wf2 $tf); $script:PatternTables['ALPHA>BETA|std'] = $ef
Chk '7c3b' ($i1 -ceq ($M16c -f 'tête 1') -and $i2 -ceq ($M16c -f 'tête 0, cylindres 65-79') -and $i3 -ceq ($M16 + "`n" + ($M18 -f '1')) -and $i4.Contains('the table is already in use, but it lacks: head 1. Measuring this disk')) "fin d une ecriture avec une table incomplete : ce qui manque est nomme, la mesure n est plus dite facultative ; tete manquante que cette ecriture ne peut pas apprendre : ligne d avant, et sa raison ; lignes : $i1 // $i2"
$s1 = End-FkWrite (New-FkMem $wf2); $k0 = $script:LastTargetWrites['ALPHA>BETA']; $s2 = End-FkWrite (New-FkMem $wf1); $s3 = End-FkWrite (New-FkMem $wf0); $s4 = End-FkWrite (New-FkMem $wf2) $false
$c4 = ($s1 -ceq ($OLD + $M17) -and $k0.Pat.Q -eq 0 -and $k0.Pat.KL['0'] -and $k0.Pat.KL['1'] -and $k0.Pat.Base.Count -eq 0 -and $k0.H['0'].KLearn -eq $true -and (Get-TargetWriteKLearnWhy $k0 '0') -ceq '' -and $s2 -ceq ($OLD1 + $M17 + "`n" + ($M18 -f '1')) -and $s3 -ceq ($OLD0 + "`n" + ($M18 -f '0') + "`n" + ($M18 -f '1')) -and $s4 -ceq $OLD)
Chk '7c4' $c4 "fin d une ecriture sans table, reglage coche : ligne habituelle suivie de la promesse du premier apprentissage, le recalage reste possible ; tete sans facteur nommee ; sans empreinte ou sans tete mesuree : pas de promesse$(if (-not $c4) { " ; lignes : $s1 // $s2 // $s3 // $s4" })"
$script:Lang = 'en'; $x1 = End-FkWrite (New-FkMem $wf1 (New-FkTab)); $x2 = End-FkWrite (New-FkMem $wf1); $script:Lang = 'fr'
Chk '7c5' ($x1.StartsWith('Write for target drive BETA made with the pattern table and kept in memory (DATE, 160 track(s)): the table is already in use, no further measurement is needed. Optional: measuring this disk with drive BETA in the "Quality & alignment" tab will update the table, not the cross curve ALPHA → BETA.') -and $x1.EndsWith("`nPattern table, head 1 not learned: disk factor not measured on this disk. To learn it, rewrite the image with `"Careful`", with the disk measured on the image to write before the write.") -and
            $x2.Contains(' This measurement will also learn the pattern table if it covers cylinders 0 to 79 of both heads ("Full (0-79)", heads 0+1).') -and -not ($x1 + $x2).Contains('motif')) "anglais : « $(($x1 -split "`n")[1]) »"
$ph = New-FkMem $wf2 (New-FkTab) 'hswap'; $pf = New-FkMem $wf2 $null '' $false; $phd = New-FkMem $wf2 $null '' $true @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'hd' }
Chk '7c6' (-not $ph.ContainsKey('Pat') -and $ph.H['0'].KLearn -eq $true -and -not $pf.ContainsKey('Pat') -and -not $phd.ContainsKey('Pat')) "tetes echangees (hswap), ecriture rapide, haute densite : aucun champ Pat, apprentissage du recalage inchange"
$noTab = ''; try { [void](New-FkMem $wf2 @{ Q = 0.8; Tab = @{ 0 = $null; 1 = $null }; W = @{}; Dir = @() }) } catch { $noTab = $_.Exception.Message }
$one = New-PatternWriteMem @{ 0 = $true } 0.8 @{ 0 = (Get-PatternTable 'ALPHA' 'BETA' 'std' 0); 1 = $null } @{ 0 = '0=55' } @()
Chk '7c7' ($noTab -ceq 'écriture notée avec la table par motif, sans table' -and $null -ne (Get-PatternWriteTab $one 0) -and $null -eq (Get-PatternWriteTab $one 1) -and $one.KL['1'] -eq $false -and $null -eq (Get-PatternWriteTab (New-PatternWriteMem @{ 0 = $true }) 0)) "ecriture notee avec la table mais sans table : erreur (dite au journal par l ecriture, sans memoire) ; table d une seule tete : l autre sans table"
# Configuration des memoires, plus anciennes comprises (meme profondeur que Save-Config)
Reset-Fk; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry
$ma = New-FkMem $wf1 (New-FkTab); $mb = New-FkMem $wf2; $mb.Pat = New-PatternWriteMem @{ 0 = $true; 1 = $true } 0 $null $null $null @{ '0.0' = (ConvertTo-PatternNsText (New-FkNs 0 0)) }
foreach ($x in $ma, $mb) { $x.At = '2026-11-22 10:00:00'; $x.Date = '22/11/2026 10:00' }
$mb.Id = 'W2'; $ma.Older = @($mb); $script:LastTargetWrites['ALPHA>BETA'] = $ma
$jm = Get-Sig ([ordered]@{ write = [ordered]@{ lastTargetWrite2 = (Export-LastTargetWrites) } })
$im = Import-LastTargetWrites ($jm | ConvertFrom-Json).write.lastTargetWrite2; $mr = $script:LastTargetWrites['ALPHA>BETA']
$jr = Get-Sig ([ordered]@{ write = [ordered]@{ lastTargetWrite2 = (Export-LastTargetWrites) } })
Chk '7c8' ($im.N -eq 1 -and $im.Bad -eq 0 -and $jr -ceq $jm -and $mr.Pat.Q -eq 0.8 -and $mr.Pat.KL['0'] -eq $true -and $mr.Pat.KL['1'] -eq $false -and (@($mr.Pat.Dir) -join ',') -ceq '0.0,0.1,12.1' -and (Test-SameNs (Get-PatternWriteTab $mr.Pat 1).D[2] (New-FkNs 1 2)) -and
            $mr.Older[0].Pat.Q -eq 0 -and $mr.Older[0].Pat.Base['0.0'] -ceq $mb.Pat.Base['0.0'] -and (Get-TargetWriteKLearnWhy $mr '1') -ceq ($M10 -f '1')) "memoire et memoire plus ancienne relues a l identique ($($jm.Length) caracteres), table employee comprise"
$b8 = @()
foreach ($bn in 'q', 'd', 'r', 'kl', 'a', 'b', 'o') {
    $o = $jm | ConvertFrom-Json; $po = $o.write.lastTargetWrite2.'ALPHA>BETA'.pat
    switch ($bn) { 'q' { $po.q = 1.2 }; 'd' { $po.d.'0.0' = $z26 }; 'r' { $po.r = "$k17,1601" }; 'kl' { $po.kl = $null }; 'a' { $po.a = "$z17,401" }; 'b' { $po.b = "$z17,-401" }; 'o' { $po.oTab.'1' = -32.1 } }
    $i = Import-LastTargetWrites $o.write.lastTargetWrite2; $mx = $script:LastTargetWrites['ALPHA>BETA']
    if ($i.N -ne 1 -or $mx.ContainsKey('Pat') -or $mx.H['0'].KLearn -ne $false -or -not (Get-TargetWriteKLearnWhy $mx '0')) { $b8 += $bn }
}
Chk '7c9' ($b8.Count -eq 0) "champ Pat illisible (part au-dela de 1, 26 valeurs, reponse hors bornes, facteurs absents) : memoire gardee sans lui, le recalage reste refuse ; ecarts : $(if ($b8.Count) { $b8 -join ', ' } else { 'aucun' })"
$o = $jm | ConvertFrom-Json; $po = $o.write.lastTargetWrite2.'ALPHA>BETA'.pat; $po.a = "$z17,-400"; $po.b = "$z17,400"; $po.oTab = [pscustomobject]@{ '0' = 32; '1' = -32 }
[void](Import-LastTargetWrites $o.write.lastTargetWrite2); $mx = $script:LastTargetWrites['ALPHA>BETA']
Chk '7c9b' ($mx.Pat -and $mx.Pat.OTab['0'] -eq 32 -and $mx.Pat.OTab['1'] -eq -32 -and $mx.Pat.A.EndsWith(',-400') -and -not $mx.Pat.ContainsKey('No') -and -not $jm.Contains('"no"')) 'champ Pat aux bornes : admis ; sans piste non ecrite : aucun champ de plus, ni en memoire ni dans la configuration'
# Pistes que gw n a pas ecrites, relevees a la fin de l ecriture
$wAll = @{}; foreach ($c in 0..79) { foreach ($h in 0, 1) { $wAll["$c.$h"] = $true } }; $b11 = @()
foreach ($q in 0, 1) {
    $px = $null; if ($q) { $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry; $px = New-FkTab }
    $wn = $wAll.Clone(); foreach ($k in '0.0', '12.1', '45.0') { $wn.Remove($k) }
    $m = New-FkMem $wf2 $px; $m.Written = $wn; $l = End-FkWrite $m; $m = $script:LastTargetWrites['ALPHA>BETA']
    if ((@($m.Pat.No) -join ',') -cne '45.0,12.1' -or $l.Contains('non apprise')) { $b11 += "table $q : $(@($m.Pat.No) -join ',') « $l »" }
    $j = Get-Sig (Export-LastTargetWrites); [void](Import-LastTargetWrites ($j | ConvertFrom-Json)); if ((@($script:LastTargetWrites['ALPHA>BETA'].Pat.No) -join ',') -cne '45.0,12.1' -or (Get-Sig (Export-LastTargetWrites)) -cne $j) { $b11 += "table $q : relue autrement" }
    $m = New-FkMem $wf2 $px; $m.Written = $wAll.Clone(); [void](End-FkWrite $m); if ($script:LastTargetWrites['ALPHA>BETA'].Pat.ContainsKey('No')) { $b11 += "table $q : tout ecrit, champ en trop" }
    # Champ Pistes : 23 pistes par tete, rien a apprendre et rien de promis ; 24 : promis
    foreach ($nt in 23, 24) {
        $wn = @{}; foreach ($c in 1..$nt) { foreach ($h in 0, 1) { $wn["$c.$h"] = $true } }
        $m = New-FkMem $wf2 $px; $m.Written = $wn; $l = End-FkWrite $m; $pr = ($l.Contains('mettra la table à jour') -or $l.Contains($M17) -or ($l.Contains('elle ne pourra pas recaler la courbe croisée ALPHA → BETA.') -and $l.Contains('Une mesure de cette disquette par le lecteur BETA apprendra la table par motif si elle porte')))      # etape 12q : trop peu de pistes pour recaler, assez pour la table
        if ($pr -ne ($nt -eq 24) -or $l.Contains('non apprise')) { $b11 += "table $q, $nt pistes : « $l »" }
    }
}
Chk '7c11' ($b11.Count -eq 0) "pistes 1 a 79 non ecrites par gw gardees avec la memoire, relues de la configuration ; tout ecrit : aucun champ ; 23 pistes par tete : aucune promesse, 24 : promesse ; ecarts : $(if ($b11.Count) { $b11 -join ' | ' } else { 'aucun' })"
# Tete corrigee en entier au controle (vraies Get-TargetWriteZoneCyls et Get-TargetWriteZoneDz) : aucune promesse pour elle
$MF = "Table par motif, tête {0} non apprise : corrigée au contrôle après écriture sur toute son étendue ou presque, d'une valeur que la mesure ne sait pas retirer. Pour l'apprendre, décochez « Corriger une tête écartée de l'attendu (lecteur cible) » dans la page « Paramètres », puis réécrivez l'image."
$b12 = @(); Set-Setting 'targetHeadFix' $true   # etape 12o : la raison suit ce reglage
foreach ($hs in @(@(), @(0), @(0, 1))) {
    $rep = @{ State = @{}; Round = 1; Written = $wAll.Clone(); HeadPrecompOrig = @{ 0 = '0=50:40=40'; 1 = '0=48:40=38' }; HeadPrecomp = @{ 0 = '0=60:40=50'; 1 = '0=58:40=48' }; Zones = @($hs | ForEach-Object { @{ H = $_; C0 = 0; C1 = 79; Head = $true; State = 'ok' } }) }
    $l = End-FkWrite (New-FkMem $wf2) $true $rep; $w = $OLD; if ($hs.Count -lt 2) { $w += $M17 }; foreach ($h in $hs) { $w += "`n" + ($MF -f $h) }
    if ($l -cne $w) { $b12 += "$($hs.Count) tete(s) : « $l »" }
}
# Zones locales gardees sur presque toute la tete 0, de correction connue : elle apprend toujours, promesse gardee, aucune raison
$rep = @{ State = @{}; Round = 1; Written = $wAll.Clone(); HeadPrecompOrig = @{ 0 = '0=50:40=40'; 1 = '0=48:40=38' }; HeadPrecomp = @{ 0 = '0=60:40=50'; 1 = '0=48:40=38' }; Zones = @(@{ H = 0; C0 = 0; C1 = 69; Head = $false; State = 'ok' }) }
$m = New-FkMem $wf2; $m.Pat.KL['1'] = $false; $l = End-FkWrite $m $true $rep; $nz = $script:LastTargetWrites['ALPHA>BETA'].H['0'].ZoneDz.Count
if ($nz -ne 70 -or -not $l.Contains($M17) -or $l.Contains($MF -f 0)) { $b12 += "zones locales ($nz cylindres) : « $l »" }
Chk '7c12' ($b12.Count -eq 0) "correction de tete entiere au controle : une tete, sa raison, promesse gardee pour l autre ; les deux : plus de promesse, deux raisons ; aucune : ligne d avant ; zones locales sur 70 cylindres : promesse gardee ; ecarts : $(if ($b12.Count) { $b12 -join ' | ' } else { 'aucun' })"
# Relecture par le lecteur cible (vraie Invoke-TargetRecalOffer jusqu au refus) : la raison, aucune fenetre
$script:AlignLoop = $false; $script:QualView = @{ Pass = 0 }; $script:UiMarks = $null
function Get-TargetWriteMemoryFor($d, $p = '', $t = $null) { return @{ Mem = $script:FkMem; Src = 'ALPHA'; Tgt = 'BETA'; Disk = 'same' } }
$script:FkMem = $ma; $script:Log.Clear()
$ro = Invoke-TargetRecalOffer @{ Kind = 'measure'; Ctx = @{ Drive = 'BETA' }; Health = 1; At = (Get-Date) } @{} ''
$lo = @($script:Log)[-1]
Chk '7c10' ($ro -ceq 'refused' -and $lo.Contains("ne peut pas recaler la courbe croisée ($($M10 -f '0') ; $($M10 -f '1')).") -and -not $lo.Contains('origine du facteur')) "mesure par le lecteur cible d une ecriture faite avec la table : recalage refuse, « $lo »"

# =====================================================================================================================
'--- D : reglage decoche'
Reset-Fk $false; $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry
$md = New-FkMem $wf1; $mp = New-FkMem $wf1 (New-FkTab)
$keys = (@($md.Keys | Sort-Object) -join ','); $hk = (@($md.H['0'].Keys | Sort-Object) -join ',')
$want = 'At,Brand,Calc,Check,Date,Fam,Fp,FpCell,FpTn,H,Heads,Id,Image,ImgPath,Mix,PlanTracks,Prot,Rule,Slow,Src,Tgt,Tracks,Verdict,Written' -split ','
$want = (@($want + 'How' | Sort-Object) -join ',')
Chk 'D1' ($keys -ceq $want -and $hk -ceq (@('Phys', 'W', 'O', 'ORecal', 'XDate', 'XKey', 'K', 'KSrc', 'KMeasured', 'KLearn', 'Zones', 'ZoneDz' | Sort-Object) -join ',') -and $md.H['0'].KLearn -eq $true -and $md.H['1'].KLearn -eq $false -and -not $mp.ContainsKey('Pat') -and $mp.H['0'].KLearn -eq $true) "memoire d une ecriture : champs du commit 4db9e1e, aucun de plus, KLearn inchange, meme avec une table en magasin"
$d1 = End-FkWrite $md; $cfgD = Get-Sig (Export-LastTargetWrites); $d2 = End-FkWrite (New-FkMem $wf2); $d3 = End-FkWrite (New-FkMem $wf0)
Set-Setting 'patternTable' $true; $dOn = End-FkWrite (New-FkMem $wf1); $cfgOn = Get-Sig (Export-LastTargetWrites)
Chk 'D2' ($d1 -ceq $OLD1 -and $d2 -ceq $OLD -and $d3 -ceq $OLD0 -and -not $cfgD.Contains('"pat"') -and $dOn -cne $d1 -and $cfgOn.Contains('"pat"')) "fin de l ecriture et configuration de la memoire : lignes et champs de la 12.15 rc2 ; les memes appels, reglage coche, en different"
$cfgOld = '{"ALPHA>BETA":{"id":"W1","date":"22/11/2026 10:00","at":"2026-11-22 10:00:00","image":"essai.ipf","prot":[],"mix":[],"fam":"std","slow":true,"tracks":160,"heads":[0,1],"verdict":"ok","calc":"12.10","rule":"2","h":{"0":{"phys":0,"w":"0=50","o":0,"oRecal":0.0,"xDate":"x","xKey":"std_h0","k":0.74,"kSrc":"mesure","kMeasured":true,"kLearn":true,"zones":[]}}}}'
[void](Import-LastTargetWrites ($cfgOld | ConvertFrom-Json)); $mo = $script:LastTargetWrites['ALPHA>BETA']
Chk 'D3' (-not $mo.ContainsKey('Pat') -and (Get-TargetWriteKLearnWhy $mo '0') -ceq '' -and -not (Get-Sig (Export-LastTargetWrites)).Contains('"pat"') -and $script:SettingDefs['patternTable'].Def -eq $true -and -not $script:SettingDefs['patternTable'].Contains('Var')) "memoire d une version sans la table : relue sans champ Pat, apprend comme avant ; reglage coche par defaut"

# Etape 12i : phrase de la fenetre de choix de la calibration croisee : tables qui valent encore, couple et famille nommes
Reset-Fk; $z = @((Get-PatternCrossNote 'ALPHA' @('BETA', 'GAMMA')) -ceq ''); $script:PatternTables['ALPHA>BETA|std'] = New-FkEntry
$x1 = Get-PatternCrossNote 'ALPHA' @('GAMMA', 'BETA'); $z += ($x1.StartsWith("Table par motif apprise sur la courbe actuelle : ALPHA → BETA ($(Get-CalibFamilyName 'std')). ") -and $x1.EndsWith('« Revenir à une calibration précédente » rétablit la courbe, et sa table si la copie de secours la garde encore (deux versions au plus).'))
$z += ((Get-PatternCrossNote 'ALPHA' @('GAMMA')) -ceq '' -and (Get-PatternCrossNote 'BETA' @('ALPHA')) -ceq '')
$script:Lang = 'en'; $x2 = Get-PatternCrossNote 'ALPHA' @('BETA'); $script:Lang = 'fr'; $z += ($x2.StartsWith('Pattern table learned on the current curve: ALPHA → BETA (') -and $x2.EndsWith('"Return to a previous calibration" restores the curve, and its table if the backup copy still keeps it (two versions at most).'))
$script:PatternTables['ALPHA>BETA|std'].Calc = '1.0'; $z += ((Get-PatternCrossNote 'ALPHA' @('BETA')) -ceq '')
Chk '7i' ($z -notcontains $false) "calibration croisee : « $x1 » ; anglais ; ni table, ni cible concernee, table deja perimee : rien ($($z -join ', '))"
# Etape 12i : raisons des pistes ecrites directement, une par code de Get-PatternFlux
$x1 = Get-PatternDirectText @{ '0.0' = 'cyl0'; '0.1' = 'cyl0'; '80.0' = 'cyl'; '12.1' = 'len'; '5.0' = 'den'; '4.1' = 'ref'; '6.0' = 'gap'; '7.0' = 'tab'; '9.0' = 'max'; '8.0' = 'min'; '10.0' = 'self' }
$script:Lang = 'en'; $x2 = Get-PatternDirectText @{ '0.0' = 'cyl0'; '7.0' = 'tab' }; $script:Lang = 'fr'
Chk '7j' ($x1 -ceq "Pistes écrites directement depuis l'image, par raison : cylindre 0 : 0.0, 0.1 ; au-delà du cylindre 79 : 80.0 ; précompensation adaptée à la longueur de la piste : 12.1 ; densité, flux de référence ou raccord : 4.1, 5.0, 6.0 ; zone sans table : 7.0 ; déplacement hors des limites : 8.0, 9.0, 10.0." -and
          $x2 -ceq 'Tracks written directly from the image, by reason: cylinder 0: 0.0; zone without table: 7.0.' -and (Get-PatternDirectText @{}) -ceq '') "raisons : « $x1 » ; « $x2 » ; sans piste directe : rien"

"=== bilan logic-table-motif-magasin : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
