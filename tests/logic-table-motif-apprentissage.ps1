param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc3 (etape 12, lot 2, seconde moitie) : apprentissage de la table par motif par une mesure du lecteur cible
# (Invoke-PatternLearn, 143). Fonctions reelles de tous les modules fn, constantes de 040, bloc C# SCP de 030 (ScpPattern) ;
# bouchons pour le journal, l enregistrement et la reconnaissance de la disquette (couverte par logic-recalage-rc2). Aucun
# gw. La mesure est un vrai fichier SCP fabrique (160 pistes, 2 tours, 30 000 intervalles par tour, au pas de 25 ns) dont les
# transitions portent des deplacements connus ; lecteurs « ALPHA » (qui ecrit) et « BETA » (lecteur cible).
#  A1-A3  premier apprentissage (ecriture sans table), configuration, anglais ; correction de zone (dose en plus) ; pistes
#         ecartees d office.
#  A4-A6  second apprentissage (ecriture avec la table, pistes ecrites depuis l image) : changement de 50 ns ramene a 30.
#  A10    piste saine a dose adaptee ecartee.  A11 : reponses du lecteur autres que celles livrees (table ecrite, magasin).
#  A7-A9  zone de 5 pistes, tete de moins de 24 pistes, 8 et 9 pistes non saines.
#  F      tete dont le facteur n est pas mesure sur la disquette (tete, lecteur, defaut), sans puis avec table.
#  R      refus et leurs raisons, francais et anglais ; erreur de lecture.
#  N      sans effet : reglage decoche, memoire sans Pat, mesure continue, autre lecteur, autre operation.
#  U      mise a jour des classes : 499 et 500 intervalles, zone voisine, 200 ns ; courbe refaite avant l ecriture, ou
#         courbe commune remplacee par des courbes par tete ; recalage change sous une table en place.
#  P      place de l appel dans l analyse d une mesure (190).
#  C      (lot 4) confirmation avant d enregistrer : textes francais et anglais, une seule question, refus sans effet,
#         question seulement quand une table peut etre apprise. Ailleurs, la fenetre repond « Apprendre » ($script:FkGo).
#  W      ecriture plus recente pour le meme lecteur : sans empreinte (refus), autre contenu, plus ancienne, autre lecteur cible, autre image.
#         W2 : la meme, remplacee ensuite par la memoire d une troisieme ecriture (vraies Set-TargetWritePending,
#         Complete-TargetWriteMemory, Get-TargetWriteOlder et configuration).
#  T      tetes corrigees au controle sur toute leur etendue ou presque : une, les deux, 23 et 24 pistes restantes.
#  E      pistes que gw n a pas ecrites : jamais apprises, jamais comptees comme non saines.
# Non couvert ici : emploi de la table a l ecriture (lot suivant), vraie Save-Config, materiel.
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
$cs = @((Get-Ast (Join-Path $mods '030-csharp.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$gen = Join-Path $here 'gen-table-motif-apprentissage.ps1'
[System.IO.File]::WriteAllText($gen, ((@($cs[0].Extent.Text) + $fns.ToArray()) -join "`r`n`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
. $gen
. (Join-Path $mods '040-etat-formats.ps1')

# --- Bouchons et etat ---------------------------------------------------------------------------------------------------
$script:Log = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:Log.Add($text) }
function Save-Config { $script:Saves++; return $true }
function Update-WritePlanUi { $script:FkPlan++ }   # « Ce qui va se passer » de l onglet Ecriture
function Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null, [string]$Remember = '', [string]$HelpPage = '') {
    # Aucune fenetre : question relevee, reponse de $script:FkGo (vrai : « Apprendre »)
    $script:FkAsk += , @{ Title = $Title; Heading = $Heading; Text = $Text; Go = $GoText; Alt = $AltText; Stored = $script:PatternTables.Count; Saves = $script:Saves }
    return $script:FkGo
}
function Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') { $script:FkMsg += $text; $script:Log.Add($text); return 'OK' }   # fenetre relevee ; la vraie (110) ecrit aussi au journal
function Test-TargetWriteSameDisk($mem, $data, $tracks) { if ($mem.FkOther) { return 'other' }; return $script:FkDisk }   # FkOther : empreinte d un autre contenu
$cmbDrive = New-Object System.Windows.Forms.ComboBox; $cmbDrive.Text = 'ALPHA'
$XD = '12/11/2026 15:20'; $NAN = [double]::NaN; $CEL0 = 2003.7
function Reset-Fk {
    $script:FkAsk = @(); $script:FkGo = $true; $script:FkMsg = @(); $script:PatternTold = @{}
    $script:Log.Clear(); $script:Saves = 0; $script:Lang = 'fr'; $script:FkDisk = 'same'; $script:AlignLoop = $false; $script:TargetWriteScpCache = $null
    $script:TargetRecal = @{}; $script:LastTargetWrites = @{}; $script:PatternTables = @{}; $script:DriveCurves = @{}
    foreach ($k in 'std_h0', 'std_h1', 'long_h0', 'long_h1') { $script:DriveCurves["ALPHA>BETA|$k"] = @{ Drive = 'ALPHA'; Target = 'BETA'; Date = $XD; Spec = '0=60:40=44'; Family = ''; Calc = $script:CalibCalc } }
    Set-Setting 'patternTable' $true; Set-Setting 'targetHeadFix' $true
    $script:FkPlan = 0                                     # apres le reglage, qui la refait aussi (Update-SettingDependents)
}
$tw = @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' }
$xp = @{ T = @{ 0 = @{ Spec = '0=50:40=40'; Recal = -3 }; 1 = @{ Spec = '0=48:40=38'; Recal = 2 } } }
$rc = @{ O = @{ 0 = -3.4; 1 = 2.0 }; XDate = @{ 0 = $XD; 1 = $XD }; XKey = @{ 0 = 'std_h0'; 1 = 'std_h1' } }
function New-FkWf([string]$s0 = 'mesure', [string]$s1 = 'mesure') { return @{ Apply = $true; K = @{ 0 = 0.74; 1 = 0.8 }; Src = @{ 0 = $s0; 1 = $s1 }; FMean = 0.77 } }
function Set-FkWrite($wf, $pat = $null) {
    # Memoire reelle d une ecriture soignee, sans table ($pat absent) ou avec
    $m = New-TargetWriteMemory $tw $wf $xp $rc $true '' 'essai.ipf' @(0, 1) $true 160 $null $pat
    $m.Fp = [string[]]@('b1', 'b2', 'b3', 'b4'); $m.FpTn = 40; $m.FpCell = 2000.0; $dt = Get-Date; $m.Date = $dt.ToString('dd/MM/yyyy HH:mm'); $m.At = $dt.ToString('yyyy-MM-dd HH:mm:ss')
    $script:LastTargetWrites['ALPHA>BETA'] = $m
    return $m
}
function New-FkRes { return @{ Kind = 'measure'; At = (Get-Date).AddMinutes(5); Ctx = @{ Drive = 'BETA' } } }
function New-FkAmk([double]$cell = $CEL0) { $a = @{}; foreach ($c in 0..79) { foreach ($h in 0, 1) { $a["$c.$h"] = @{ Bad = $false; Level = 0; Weak = 0; Ooc = 0; Cell = $cell; NoSignal = $false } } }; return $a }

# --- Flux fabrique : suite tiree par un generateur lineaire, transitions deplacees de la table du lecteur ($drv) et de ce
# que l ecriture obtient (table ecrite $tab a la part $q, dose $dose, reponse de la tete $h), positions au pas de 25 ns
$nI = 30000; $k = New-Object int[] $nI; [long]$g = 1
for ($i = 0; $i -lt $nI; $i++) { $g = ($g * 1103515245 + 12345) % 2147483648; $k[$i] = 2 + [int][math]::Floor(3 * $g / 2147483648) }
$cls = New-Object int[] $nI; $cnt = New-Object double[] 27
for ($i = 0; $i -lt $nI; $i++) { $i2 = $i + 1; if ($i2 -eq $nI) { $i2 = 0 }; $cls[$i] = [ScpPattern]::Cls27($k[$i - 1], $k[$i], $k[$i2]); $cnt[$cls[$i]]++ }
function New-FkFlux([double[]]$drv, [int]$h = 0, $tab = $null, [double]$q = 0, [double]$dose = 0, $rs = $null) {
    # $rs : @{ R ; A ; B } par tete, reponses du lecteur autres que celles de 040
    $cr = $script:PatternR[$h]; $ca = $script:PatternA[$h]; $cb = $script:PatternB[$h]; if ($rs) { $cr = $rs.R[$h]; $ca = $rs.A[$h]; $cb = $rs.B[$h] }
    $w = $null; if ($tab -or $dose) { $w = [ScpPattern]::Shift($k, $dose, $tab, $cr, $ca, $cb, $q) }
    $f = New-Object int[] $nI; $t = 0.0; $p = 0
    for ($i = 0; $i -lt $nI; $i++) {
        $t += $k[$i] * $CEL0; $d = $drv[$cls[$i]]
        if ($w) { $j = $cls[$i] % 9; $i2 = $i + 1; if ($i2 -eq $nI) { $i2 = 0 }; $d += $cr[$j] * $w[$i] + $ca[$j] * $w[$i - 1] + $cb[$j] * $w[$i2] }
        $x = [int][math]::Floor(($t + $d) / 25 + 0.5); $f[$i] = $x - $p; $p = $x
    }
    return , $f
}
function New-FkScp([string]$name, $flux, $map) {
    # $flux : nom -> intervalles en pas de 25 ns ; $map : fonction de la piste (cylindre, tete) -> nom. Une piste de chaque
    # flux est ecrite une fois ; la table des pistes la designe autant de fois qu il faut
    $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([byte[]]@(83, 67, 80, 0, 128, 2, 0, 159, 3, 0, 0, 0, 0, 0, 0, 0)); $bw.Write((New-Object byte[] 672)); $at = @{}
    foreach ($n in @($flux.Keys)) {
        $f = [int[]]$flux[$n]; $at[$n] = [uint32]$ms.Position; $dur = 0; foreach ($v in $f) { $dur += $v }
        $bw.Write([byte[]]@(84, 82, 75, 0)); foreach ($r in 0, 1) { $bw.Write([uint32]$dur); $bw.Write([uint32]$f.Length); $bw.Write([uint32]28) }
        $b = New-Object byte[] (2 * $f.Length); for ($i = 0; $i -lt $f.Length; $i++) { $b[2 * $i] = [byte][math]::Floor($f[$i] / 256); $b[2 * $i + 1] = [byte]($f[$i] % 256) }
        $bw.Write($b)
    }
    foreach ($c in 0..79) { foreach ($h in 0, 1) { [void]$ms.Seek((16 + 4 * (2 * $c + $h)), 'Begin'); $bw.Write([uint32]$at[[string](& $map $c $h)]) } }
    $bw.Flush(); $p = Join-Path $here $name; [System.IO.File]::WriteAllBytes($p, $ms.ToArray()); $bw.Dispose()
    return $p
}
function Get-FkCentre($d) { $s = 0.0; for ($i = 0; $i -lt 27; $i++) { $s += $cnt[$i] * $d[$i] }; $o = New-Object double[] 27; for ($i = 0; $i -lt 27; $i++) { $o[$i] = $d[$i] - $s / $nI }; return , $o }
function Get-FkGap($e, $want, $zones = @('0.0', '0.1', '0.2', '0.3', '1.0', '1.1', '1.2', '1.3')) {
    # Plus grand ecart (ns) des tables de l entree a la table attendue ; 999 : zone absente ou classe non deplacee
    $x = 0.0
    foreach ($z in $zones) { $v = $null; if ($e -and $e.D[$z]) { $v = ConvertFrom-PatternNsText $e.D[$z] }; if ($null -eq $v) { return 999 }; for ($i = 0; $i -lt 27; $i++) { if ([double]::IsNaN($v[$i])) { return 999 }; $x = [math]::Max($x, [math]::Abs($v[$i] - $want[$i])) } }
    return $x
}
function Get-FkLog { return ($script:Log.ToArray() -join "`n") }
function F1([double]$v) { return $v.ToString('0.0', [System.Globalization.CultureInfo]::CurrentCulture) }

$tabI = New-Object double[] 27; for ($i = 0; $i -lt 27; $i++) { $tabI[$i] = 3 * ((5 * $i) % 27 - 13) }
$want1 = Get-FkCentre $tabI; $big = 0.0; foreach ($v in $want1) { $big = [math]::Max($big, [math]::Abs($v)) }
$fxN = New-FkFlux $tabI
$fx = @{ n = $fxN; d0 = (New-FkFlux $tabI 0 $null 0 10); court = [int[]](@(160) * 400 + @(240) * 200 + @(320) * 200) }
$P1 = New-FkScp 'mesure-1.scp' $fx { param($c, $h) 'n' }
$P2 = New-FkScp 'mesure-2.scp' $fx { param($c, $h) if ($h -eq 0 -and $c -ge 30 -and $c -le 35) { 'd0' } else { 'n' } }
$P3 = New-FkScp 'mesure-3.scp' $fx { param($c, $h) if ($c -ge 44 -and $c -le 49) { 'court' } else { 'n' } }
$TK = 'ALPHA>BETA|std'
$M18 = "Table par motif, tête {0} non apprise : facteur de la disquette non mesuré sur elle. Pour l'apprendre, réécrivez l'image en « Soignée », disquette mesurée sur l'image à écrire avant l'écriture."
# Remedes des refus (Get-PatternCure) : mesure trop courte ou a refaire, trop de pistes non saines, ecriture a refaire
$RxM = " Dans l'onglet « Qualité & alignement », choisissez « Complet (0-79) » et les têtes 0+1, puis mesurez de nouveau cette disquette avec le lecteur BETA."
$RxB = " Réécrivez l'image en « Soignée » sur une disquette en bon état, mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA."
$RxE = " Réécrivez l'image en « Soignée », disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA."
$RxEe = ' Rewrite the image with "Careful", with the disk measured before the write, then measure it with drive BETA.'

# =====================================================================================================================
'--- A : apprentissage'
Reset-Fk; $m = Set-FkWrite (New-FkWf); $m.Pat.Base = @{ '0.0' = (@(1..27 | ForEach-Object { '15' }) -join ','); '1.2' = (@(1..27 | ForEach-Object { '-4' }) -join ',') }
$r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e = $script:PatternTables[$TK]; $gap = Get-FkGap $e $want1
$mx = 0.0; foreach ($z in @($e.D.Keys)) { foreach ($v in (ConvertFrom-PatternNsText $e.D[$z])) { $mx = [math]::Max($mx, [math]::Abs($v)) } }
$l1 = "Table par motif ALPHA → BETA (standard) apprise sur une disquette reconnue à son contenu (écriture du $($m.Date)) : 8 zone(s), 158 pistes, changement maximal $(F1 $mx) ns. Elle servira aux prochaines écritures soignées pour le lecteur BETA."
$famT = Get-CalibFamilyName 'std'; $l1 = $l1.Replace('(standard)', "($famT)")
Chk 'A1' ($r -ceq 'stored' -and $gap -le 1 -and (Get-FkLog) -ceq $l1 -and $script:Saves -eq 1) "ecriture sans table : rend $r ; table du lecteur (jusqu a $(F1 $big) ns) retrouvee a $($gap.ToString('0.00')) ns dans les 8 zones ; une ligne, une configuration enregistree : « $(Get-FkLog) »"
$imp = Import-PatternTables ((Export-PatternTables | ConvertTo-Json -Depth 8 -Compress) | ConvertFrom-Json); $e2 = $script:PatternTables[$TK]; $n00 = ConvertFrom-PatternCountText $e.N['0.0']
Chk 'A1b' ($imp.N -eq 1 -and $imp.Bad -eq 0 -and $e2.D['1.3'] -ceq $e.D['1.3'] -and $e.OTab['0'] -eq -3 -and $e.OTab['1'] -eq 2.0 -and $e.XKey['1'] -ceq 'std_h1' -and $e.XDate['0'] -ceq $XD -and $e.Reads -eq 1 -and $e.P['0.0'] -eq 19 -and $e.P['1.3'] -eq 15 -and
            [math]::Abs($n00[4] - 38 * $cnt[4]) -le 80 -and $e.Base['0.0'].StartsWith('15,') -and $e.Base['1.2'].StartsWith('-4,') -and $e.Image -ceq 'essai.ipf' -and $e.R -ceq (ConvertTo-PatternCoefText $script:PatternR) -and $e.B -ceq (ConvertTo-PatternCoefText $script:PatternB) -and
            $null -ne (Get-PatternTable 'ALPHA' 'BETA' 'std' 0) -and $null -ne (Get-PatternTable 'ALPHA' 'BETA' 'std' 1)) "entree complete : recalage de l ecriture ($($e.OTab['0']) et $($e.OTab['1'])), courbe, reponses livrees, table vue recopiee, pistes et effectifs ($($n00[4])) ; relue de la configuration, valable pour les deux tetes"
Reset-Fk; $m = Set-FkWrite (New-FkWf); $script:Lang = 'en'; $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $l1e = Get-FkLog; $famE = Get-CalibFamilyName 'std'; $script:Lang = 'fr'
$enN = $mx.ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture)
Chk 'A1c' ($l1e -ceq "Pattern table ALPHA → BETA ($famE) learned from a disk recognised by its content (write of $($m.Date)): 8 zone(s), 158 tracks, largest change $enN ns. It will be used by the next careful writes for drive BETA.") "anglais : « $l1e »"
# Correction de zone : 10 ns de dose en plus sur 30 a 35 (tete 0)
Reset-Fk; $m = Set-FkWrite (New-FkWf); $m.H['0'].Zones = @(30..35); $m.H['0'].ZoneDz = @{}; foreach ($c in 30..35) { $m.H['0'].ZoneDz["$c"] = 10.0 }
$r1 = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P2; $g1 = Get-FkGap $script:PatternTables[$TK] $want1; $n1 = $script:PatternTables[$TK].P['0.1']
$m.H['0'].ZoneDz = $null; $script:PatternTables = @{}; $r2 = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P2; $g2 = Get-FkGap $script:PatternTables[$TK] $want1; $n2 = $script:PatternTables[$TK].P['0.1']
$m.H['0'].Zones = @(); $script:PatternTables = @{}; [void](Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P2); $g3 = Get-FkGap $script:PatternTables[$TK] $want1 @('0.1')
Chk 'A2' ($r1 -ceq 'stored' -and $g1 -le 1 -and $n1 -eq 24 -and $r2 -ceq 'stored' -and $g2 -le 1 -and $n2 -eq 18 -and $g3 -gt 1.5) "zone corrigee de 10 ns : dose retiree, table a $($g1.ToString('0.00')) ns ; correction inconnue : 6 pistes ecartees ($n2 pistes) ; dose non retiree : $($g3.ToString('0.00')) ns"
Reset-Fk; $m = Set-FkWrite (New-FkWf); $m.Prot = [string[]]@('70.0', '71.0'); $m.Mix = [string[]]@('72.0'); $am = New-FkAmk
foreach ($x in '0.0', '0.1', '70.0', '71.0', '72.0') { $am[$x].Level = 3 }; foreach ($c in 44..49) { foreach ($h in 0, 1) { $am["$c.$h"].Level = 2 } }
$am['80.0'] = @{ Bad = $true; Level = 3; Weak = 0; Ooc = 0; Cell = 0; NoSignal = $false }
$r = Invoke-PatternLearn (New-FkRes) $am $P3; $e = $script:PatternTables[$TK]; $gap = Get-FkGap $e $want1
Chk 'A3' ($r -ceq 'stored' -and $gap -le 1 -and $e.P['0.3'] -eq 12 -and $e.P['1.3'] -eq 15 -and $e.P['0.2'] -eq 15 -and $e.P['1.2'] -eq 15) "18 pistes en mauvais etat, toutes ecartees d office (cylindre 0, cylindre 80, protegees, dose adaptee, 200 intervalles de 3 cellules) : aucune comptee, $($e.P['0.3']) + $($e.P['0.2']) pistes"

# Second apprentissage : ecriture avec la table ; le lecteur a change de 50 ns sur une classe
$ix = 13; $tab2 = [double[]]$tabI.Clone(); $tab2[$ix] += 50; $want2 = Get-FkCentre $tab2
Reset-Fk; $m = Set-FkWrite (New-FkWf); [void](Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1); $eA = $script:PatternTables[$TK]; $sA = $eA | ConvertTo-Json -Depth 8 -Compress
$eA.Base = @{ '0.0' = (@(1..27 | ForEach-Object { '7' }) -join ',') }
$t0 = Get-PatternTable 'ALPHA' 'BETA' 'std' 0; $t1 = Get-PatternTable 'ALPHA' 'BETA' 'std' 1
$pat = @{ Q = 0.8; Tab = @{ 0 = $t0; 1 = $t1 }; W = @{ 0 = '0=44:40=34'; 1 = '0=48:40=38' }; Dir = @('12.0', '13.0') }   # direct (tete 0) : 6 ns de dose en plus
$fx2 = @{ a0 = (New-FkFlux $tab2 0 $t0.D[1] 0.8); a1 = (New-FkFlux $tab2 1 $t1.D[1] 0.8); dir = (New-FkFlux $tab2 0 $null 0 6) }
$P4 = New-FkScp 'mesure-4.scp' $fx2 { param($c, $h) if ($h -eq 0 -and ($c -eq 12 -or $c -eq 13)) { 'dir' } elseif ($h) { 'a1' } else { 'a0' } }
$script:Log.Clear(); $script:Saves = 0; $m = Set-FkWrite (New-FkWf) $pat; $m.H['0'].O = 9.0
$r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P4; $eB = $script:PatternTables[$TK]; $w = [double[]]$want2.Clone(); $stepBad = 0; $oB = 0.0
foreach ($z in @($eB.D.Keys)) { $a = ConvertFrom-PatternNsText $eA.D[$z]; $b = ConvertFrom-PatternNsText $eB.D[$z]; if ([math]::Abs($b[$ix] - $a[$ix] - 30) -gt 0.11) { $stepBad++ }; for ($i = 0; $i -lt 27; $i++) { if ($i -ne $ix) { $oB = [math]::Max($oB, [math]::Abs($b[$i] - $w[$i])) } } }
Chk 'A4' ($r -ceq 'stored' -and $stepBad -eq 0 -and $oB -le 1.2 -and (Get-FkLog).Contains(" : 8 zone(s), 158 pistes, changement maximal $(F1 30) ns.") -and $script:Saves -eq 1) "ecriture avec la table, une classe a + 50 ns : + 30 dans les 8 zones ; autres classes a $($oB.ToString('0.00')) ns de la table du lecteur (deplacement obtenu retire, deux pistes ecrites depuis l image comprises)"
Chk 'A5' ($eB.OTab['0'] -eq -3 -and $eB.OTab['1'] -eq 2.0 -and $eB.Reads -eq 2 -and $eB.Base['0.0'].StartsWith('7,') -and $eB.R -ceq $eA.R -and ($eA.D['0.0'] -cne $eB.D['0.0']) -and $eA.Reads -eq 1) "recalage de la table employee garde ($($eB.OTab['0']), non celui de l ecriture, 9), table vue gardee, deux mesures ; ancienne entree non modifiee"
$m2 = Set-FkWrite (New-FkWf) $pat; $script:PatternTables = @{}; $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P4; $g6 = Get-FkGap $script:PatternTables[$TK] $want2
$script:PatternTables = @{}; $m2.Pat.Dir = [string[]]@(); [void](Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P4); $g6b = Get-FkGap $script:PatternTables[$TK] $want2 @('0.0')
Chk 'A6' ($r -ceq 'stored' -and $g6 -le 1 -and $g6b -gt $g6) "table oubliee depuis l ecriture : la mesure rend la table entiere du lecteur a $($g6.ToString('0.00')) ns (+ 50 compris) ; pistes ecrites depuis l image prises pour des pistes a table : $($g6b.ToString('0.00')) ns"

# Piste saine a dose adaptee (Mix) : ecartee d office, comme une piste protegee
Reset-Fk; $m = Set-FkWrite (New-FkWf); $m.Mix = [string[]]@('70.0', '71.0'); $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e = $script:PatternTables[$TK]
Chk 'A10' ($r -ceq 'stored' -and $e.P['0.3'] -eq 13 -and $e.P['1.3'] -eq 15) "deux pistes saines a dose adaptee a leur longueur : ecartees ($($e.P['0.3']) pistes dans leur zone, $($e.P['1.3']) sur l autre tete)"
# Reponses autres que celles de 040 : le deplacement obtenu se calcule avec celles de la table ECRITE ; l entree garde celles
# de la table en place, a defaut celles de l ecriture, jamais les constantes
$rs = @{ R = @(); A = @(); B = @() }
foreach ($h in 0, 1) { $rs.R += , [double[]]@($script:PatternR[$h] | ForEach-Object { $_ + 0.15 }); $rs.A += , [double[]]@($script:PatternA[$h] | ForEach-Object { $_ + 0.1 }); $rs.B += , [double[]]@($script:PatternB[$h] | ForEach-Object { $_ - 0.1 }) }
$eR = New-Object hashtable $eA; $eR.R = ConvertTo-PatternCoefText $rs.R; $eR.A = ConvertTo-PatternCoefText $rs.A; $eR.B = ConvertTo-PatternCoefText $rs.B
Reset-Fk; $script:PatternTables[$TK] = $eR; $r0 = Get-PatternTable 'ALPHA' 'BETA' 'std' 0; $r1 = Get-PatternTable 'ALPHA' 'BETA' 'std' 1
$patR = @{ Q = 0.8; Tab = @{ 0 = $r0; 1 = $r1 }; W = @{ 0 = '0=40:40=30'; 1 = '0=48:40=38' }; Dir = [string[]]@(1..19 | ForEach-Object { "$_.0" }) }   # zone 0 (tete 0) ecrite depuis l image, 10 ns de dose en plus : seule la dose laisse voir la reponse employee (une table est corrigee de la reponse avant l ecriture)
$P5 = New-FkScp 'mesure-5.scp' @{ dir = (New-FkFlux $tabI 0 $null 0 10 $rs); a0 = (New-FkFlux $tabI 0 $r0.D[1] 0.8 0 $rs); a1 = (New-FkFlux $tabI 1 $r1.D[1] 0.8 0 $rs) } { param($c, $h) if ($h) { 'a1' } elseif ($c -ge 1 -and $c -le 19) { 'dir' } else { 'a0' } }
$b11 = @(); $g11 = @()
foreach ($c in @(@('table en place', $eR, $eR), @('table oubliee', $null, $eR), @('table en place aux reponses livrees', $eA, $eA))) {
    Reset-Fk; if ($c[1]) { $script:PatternTables[$TK] = $c[1] }; $m = Set-FkWrite (New-FkWf) $patR; $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P5; $e = $script:PatternTables[$TK]; $gp = Get-FkGap $e $want1; $g11 += $gp.ToString('0.00')
    if ($r -cne 'stored' -or $gp -gt 1 -or $e.R -cne $c[2].R -or $e.A -cne $c[2].A -or $e.B -cne $c[2].B) { $b11 += "$($c[0]) : $r, $($gp.ToString('0.00')) ns" }
}
Chk 'A11' ($b11.Count -eq 0 -and $eR.R -cne $eA.R) "reponses du lecteur autres que celles livrees : table retrouvee a $($g11 -join ', ') ns, reponses de l entree en place (ou de l ecriture) gardees ; ecarts : $(if ($b11.Count) { $b11 -join ' ; ' } else { 'aucun' })"

# Nombre de pistes
Reset-Fk; $m = Set-FkWrite (New-FkWf); $script:PatternTables[$TK] = $eA; $m.Prot = [string[]]@(70..79 | ForEach-Object { "$_.0" })
$r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e = $script:PatternTables[$TK]; $lg = Get-FkLog
$script:PatternTables = @{}; [void](Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1); $e0 = $script:PatternTables[$TK]
$m.Prot = [string[]]@(71..79 | ForEach-Object { "$_.0" }); $script:PatternTables = @{}; [void](Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1); $e6 = $script:PatternTables[$TK]
Chk 'A7' ($r -ceq 'stored' -and $e.D['0.3'] -ceq $eA.D['0.3'] -and $e.P['0.3'] -eq 15 -and $lg.Contains(' : 7 zone(s), 143 pistes,') -and -not $e0.D.ContainsKey('0.3') -and $e0.D.Count -eq 7 -and $e6.P['0.3'] -eq 6) "5 pistes dans une zone : zone inchangee (gardee, ou absente sans table) ; 6 pistes : apprise"
Reset-Fk; $m = Set-FkWrite (New-FkWf); $am = New-FkAmk; foreach ($c in 25..79) { $am.Remove("$c.0") }
$r = Invoke-PatternLearn (New-FkRes) $am $P1; $z23 = @($script:PatternTables[$TK].D.Keys | Where-Object { $_ -like '0.*' }).Count
$am.Remove('24.0'); $script:PatternTables = @{}; $r23 = Invoke-PatternLearn (New-FkRes) $am $P1; $c23 = @($script:PatternTables[$TK].D.Keys | Where-Object { $_ -like '0.*' }).Count
foreach ($c in 1..79) { $am.Remove("$c.1") }; $script:PatternTables = @{}; $script:Log.Clear(); $rh = Invoke-PatternLearn (New-FkRes) $am $P1; $lh = Get-FkLog
foreach ($c in 6..79) { $am.Remove("$c.0") }; $script:Log.Clear(); $rz = Invoke-PatternLearn (New-FkRes) $am $P1; $lz = Get-FkLog
Chk 'A8' ($z23 -eq 1 -and $r23 -ceq 'stored' -and $c23 -eq 0 -and $rh -ceq 'refused' -and $lh -ceq "Table par motif ALPHA → BETA non apprise : trop peu de pistes saines par tête (il en faut 24).$RxM" -and $rz -ceq 'refused' -and $lz -ceq "Table par motif ALPHA → BETA non apprise : trop peu de pistes saines par zone (il en faut 6).$RxM") "24 pistes sur la tete 0 : sa seule zone fournie est apprise ; 23 : tete inchangee ; plus rien a apprendre : « $lh » ; « $lz »"
$st = @(foreach ($kd in 'Level', 'Weak', 'Ooc', 'Bad', 'NoSignal') {
        foreach ($n in 8, 9) {
            Reset-Fk; $m = Set-FkWrite (New-FkWf); $am = New-FkAmk
            foreach ($c in 50..(49 + $n)) { $v = 1; if ($kd -eq 'Bad' -or $kd -eq 'NoSignal') { $v = $true }; $am["$c.0"][$kd] = $v; if ($kd -eq 'NoSignal') { $am["$c.0"].Level = 3 } }
            $r = Invoke-PatternLearn (New-FkRes) $am $P1
            if ($n -eq 8 -and ($r -cne 'stored' -or $script:PatternTables[$TK].P['0.2'] -ne 13)) { "$kd 8 : $r" }
            if ($n -eq 9 -and ($r -cne 'refused' -or $script:PatternTables.Count -ne 0 -or $script:Saves -ne 0 -or (Get-FkLog) -cne "Table par motif ALPHA → BETA non apprise : 9 piste(s) non saine(s), 8 au plus.$RxB")) { "$kd 9 : $r $(Get-FkLog)" }
        } })
Chk 'A9' ($st.Count -eq 0) "8 pistes non saines (niveau, instabilite, hors classe, illisible, sans signal) : apprise sans elles ; 9 : refus, rien d enregistre ; ecarts : $(if ($st.Count) { $st -join ' ; ' } else { 'aucun' })"

# =====================================================================================================================
'--- F : facteur de la disquette'
$bf = @()
foreach ($s in 'tete', 'lecteur', 'defaut') {
    foreach ($q in 0, 1) {
        Reset-Fk; $script:PatternTables[$TK] = $eA; $p = $null; $f = $P1; $o1 = $eA.D['1.1']; if ($q) { $p = $pat; $f = $P4 }
        $m = Set-FkWrite (New-FkWf 'mesure' $s) $p; $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $f; $e = $script:PatternTables[$TK]; $l = @($script:Log.ToArray())
        if ($r -cne 'stored' -or $e.D['1.1'] -cne $o1 -or $e.P['1.1'] -ne $eA.P['1.1'] -or ($q -and $e.D['0.1'] -ceq $eA.D['0.1']) -or $l.Count -ne 2 -or $l[0] -cne ($M18 -f 1) -or -not $l[1].Contains(' : 4 zone(s), 79 pistes, ')) { $bf += "$s $q : $r $($l -join ' / ')" }
        $script:PatternTables = @{}; $script:Log.Clear(); [void](Invoke-PatternLearn (New-FkRes) (New-FkAmk) $f); $e = $script:PatternTables[$TK]
        if (@($e.D.Keys | Where-Object { $_ -like '1.*' }).Count -or $e.D.Count -ne 4 -or $e.XDate['1'] -or $null -ne (Get-PatternTable 'ALPHA' 'BETA' 'std' 1)) { $bf += "$s $q sans table en magasin" }
    } }
Chk 'F1' ($bf.Count -eq 0) "facteur de la tete 1 venu de la tete 0, du lecteur ou par defaut, ecriture sans puis avec table : tete 0 apprise, tete 1 inchangee et dite ; ecarts : $(if ($bf.Count) { $bf -join ' ; ' } else { 'aucun' })"
Reset-Fk; $m = Set-FkWrite (New-FkWf 'defaut' 'defaut'); $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1
Chk 'F2' ($r -ceq 'refused' -and $script:PatternTables.Count -eq 0 -and $script:Saves -eq 0 -and (Get-FkLog) -ceq (($M18 -f 0) + "`n" + ($M18 -f 1))) "aucune tete a facteur mesure : $r, une ligne par tete, rien d appris"

# =====================================================================================================================
'--- R : refus'
$pre = 'Table par motif ALPHA → BETA non apprise : '; $chg = "table ou courbe changée depuis l'écriture.$RxE"; $chE = "table or curve changed since the write.$RxEe"
$cases = [ordered]@{
    'sans empreinte' = @({ $m.Fp = [string[]]@() }, "disquette non reconnue : la dernière écriture pour ce lecteur, du *, n'a pas laissé de quoi reconnaître la sienne (contrôle après écriture absent ou insuffisant). Réécrivez l'image en « Soignée », « Contrôler toutes les pistes » coché, disquette mesurée avant l'écriture, puis mesurez-la avec le lecteur BETA.", 'disk not recognised: the last write for this drive, of *, left nothing to recognise its disk by (post-write check missing or insufficient). Rewrite the image with "Careful", "Check all tracks" ticked, *')
    'empreinte illisible' = @({ $script:FkDisk = '' }, "la piste 20.0, qui permet de reconnaître la disquette de l'écriture du *, n'a pas pu être lue. Si c'est cette disquette, mesurez-la de nouveau avec le lecteur BETA ; si cette piste reste illisible, réécrivez l'image en « Soignée » sur une autre disquette, mesurée avant l'écriture.", 'track 20.0, by which the disk of the write of * is recognised, could not be read. If it is that disk, *')
    'ancienne regle' = @({ $m.OldRule = $true }, $chg, $chE)
    'calcul' = @({ $m.Calc = '12.7' }, $chg, $chE)
    'regle' = @({ $m.Rule = '1' }, $chg, $chE)
    'courbe tete 1' = @({ $script:DriveCurves['ALPHA>BETA|std_h1'].Date = '20/12/2026 09:00' }, $chg, $chE)
    'courbe retiree' = @({ $script:DriveCurves.Remove('ALPHA>BETA|std_h0') }, $chg, $chE)
    'courbe commune plus recente' = @({ $script:DriveCurves['ALPHA>BETA|std'] = @{ Drive = 'ALPHA'; Target = 'BETA'; Date = '20/12/2026 09:00'; Spec = '0=61:40=45'; Family = ''; Calc = $script:CalibCalc } }, $chg, $chE)
    'mesure avant' = @({ $res.At = (Get-Date).AddHours(-3) }, "relecture antérieure à l'écriture du $((Get-Date).ToString('dd/MM/yyyy'))*$RxM", '*')
    'famille' = @({ foreach ($x in @($am.Keys)) { $am[$x].Cell = 1890.0 } }, "famille de la relecture : * (cellule médiane 1890 ns), celle de l'écriture : *$RxM", '*')
}
$br = @()
foreach ($cn in @($cases.Keys)) {
    Reset-Fk; $m = Set-FkWrite (New-FkWf); $res = New-FkRes; $am = New-FkAmk; . $cases[$cn][0]
    $r = Invoke-PatternLearn $res $am $P1; $l = Get-FkLog; $script:Log.Clear(); $script:Lang = 'en'; [void](Invoke-PatternLearn $res $am $P1); $en = Get-FkLog; $script:Lang = 'fr'
    if ($r -cne 'refused' -or $l -cnotlike ($pre + $cases[$cn][1]) -or $en -cnotlike ('Pattern table ALPHA → BETA not learned: ' + $cases[$cn][2]) -or $en -cmatch 'relecture|écriture|cellule' -or $script:PatternTables.Count -or $script:Saves) { $br += "$cn : $r « $l » « $en »" }
}
Chk 'R1' ($br.Count -eq 0) "$($cases.Count) refus, une ligne chacun, rien d enregistre (dont mesure faite avant l ecriture et famille lue differente de la famille ecrite) ; ecarts : $(if ($br.Count) { $br -join ' ; ' } else { 'aucun' })"
# Autre disquette : l ecriture attend sa mesure (la disquette attendue et le remede), ou sa table est complete (la raison seule)
$bo = @()
foreach ($c in @(@('attend', "Table par motif non apprise : le contenu de la disquette mesurée n'est celui d'aucune des écritures qui attendent leur mesure par le lecteur BETA :`n- *« essai.ipf », écrite par le lecteur ALPHA`nInsérez une de ces disquettes *", 'Pattern table not learned: the content of the measured disk matches none of the writes waiting for their measurement by drive BETA:*'),
                 @('table complete', "$($pre)ce n'est pas la disquette d'une écriture gardée en mémoire pour ce lecteur (4 au plus par couple de lecteurs ; une écriture interrompue retire les précédentes).", 'Pattern table ALPHA → BETA not learned: this is not the disk of a write kept in memory for this drive (at most 4 per pair of drives; an interrupted write removes the earlier ones).'))) {
    Reset-Fk; $m = Set-FkWrite (New-FkWf); if ($c[0] -cne 'attend') { $script:PatternTables[$TK] = $eA }; $script:FkDisk = 'other'; $n0 = $script:PatternTables.Count
    $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $l = Get-FkLog; $script:Log.Clear(); $script:Lang = 'en'; [void](Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1); $en = Get-FkLog; $script:Lang = 'fr'
    if ($r -cne 'refused' -or $l -cnotlike $c[1] -or $en -cnotlike $c[2] -or $en -cmatch 'écriture|disquette' -or $script:PatternTables.Count -ne $n0 -or $script:Saves) { $bo += "$($c[0]) : $r « $l » « $en »" }
}
Chk 'R1b' ($bo.Count -eq 0) "autre disquette : celles qui attendent et le remede, ou la raison seule quand la table est complete, francais et anglais, rien d enregistre ; ecarts : $(if ($bo.Count) { $bo -join ' ; ' } else { 'aucun' })"
Reset-Fk; $m = Set-FkWrite (New-FkWf 'mesure' 'tete'); $script:DriveCurves['ALPHA>BETA|std_h1'].Date = '20/12/2026 09:00'; $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1
Chk 'R2' ($r -ceq 'stored' -and $script:PatternTables[$TK].D.Count -eq 4) "courbe refaite pour une tete qui n apprendrait pas : l autre tete est apprise"
$bad = Join-Path $here 'mesure-abimee.scp'; [System.IO.File]::WriteAllBytes($bad, [System.Text.Encoding]::ASCII.GetBytes('XYZ' + ('0' * 900)))
Reset-Fk; $m = Set-FkWrite (New-FkWf); $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $bad
Chk 'R3' ($r -ceq 'refused' -and $script:PatternTables.Count -eq 0 -and $script:Log.Count -eq 1 -and (Get-FkLog).StartsWith($pre) -and (Get-FkLog).Contains('Fichier SCP invalide')) "fichier de mesure illisible : dit au journal, sans exception : « $(Get-FkLog) »"

# =====================================================================================================================
'--- N : sans effet'
$script:NRead = 0
$realSums = ${function:Get-PatternLearn}; function Get-PatternLearn($mem, [string]$src, [string]$tgt, $amk, [string]$path) { $script:NRead++; return (& $realSums $mem $src $tgt $amk $path) }
$bn = @()
foreach ($c in @(@('decoche', 'off'), @('memoire sans Pat', 'none'), @('continue', 'none'), @('autre lecteur', 'none'), @('autre operation', 'none'), @('sans ecriture', 'none'), @('sans resultat', 'none'), @('memoire sans Pat, autre disquette', 'none'), @('ecriture rapide', 'none'), @('temoin', 'stored'))) {
    Reset-Fk; $m = Set-FkWrite (New-FkWf); $res = New-FkRes; $script:NRead = 0
    switch ($c[0]) {
        'decoche' { Set-Setting 'patternTable' $false; $m.Remove('Pat') }
        'memoire sans Pat' { $m.Remove('Pat'); $m.Image = 'essai.adf' }   # IPF : logic-table-motif-parcours, S
        'continue' { $script:AlignLoop = $true }
        'autre lecteur' { $res.Ctx.Drive = 'ALPHA' }
        'autre operation' { $res.Kind = 'writecheck' }
        'sans ecriture' { $script:LastTargetWrites = @{} }
        'sans resultat' { $res = $null }
        'memoire sans Pat, autre disquette' { $m.Remove('Pat'); $script:FkDisk = 'other' }
        'ecriture rapide' { $m.Slow = $false }
    }
    $r = @(Invoke-PatternLearn $res (New-FkAmk) $P1)
    if ($c[0] -ceq 'sans ecriture') {   # dit une fois par seance et par lecteur, tant qu une famille calibree n a pas de table
        [void](Invoke-PatternLearn $res (New-FkAmk) $P1); $ls = Get-FkLog
        if ($script:Log.Count -ne 1 -or -not $ls.StartsWith("Table par motif : aucune écriture pour le lecteur BETA n'est gardée en mémoire, cette mesure n'apprend rien. Sans table : ALPHA → BETA ($(Get-CalibFamilyName 'long')), ALPHA → BETA ($famT). Une écriture interrompue, ou l'application fermée pendant une écriture, retire cette mémoire. ")) { $bn += "sans ecriture : « $ls »" }
        $script:Log.Clear(); $script:PatternTold = @{}; $eL = New-Object hashtable $eA; $eL.XKey = @{ '0' = 'long_h0'; '1' = 'long_h1' }; $script:PatternTables['ALPHA>BETA|std'] = $eA; $script:PatternTables['ALPHA>BETA|long'] = $eL
        [void](Invoke-PatternLearn $res (New-FkAmk) $P1); if ($script:Log.Count) { $bn += "sans ecriture, deux tables : « $(Get-FkLog) »" }
        $script:PatternTables = @{}; $script:DriveCurves = @{}; [void](Invoke-PatternLearn $res (New-FkAmk) $P1)   # aucune courbe croisee : silence
    }
    $quiet = ($script:Log.Count -eq 0 -and $script:Saves -eq 0 -and $script:NRead -eq 0 -and $script:PatternTables.Count -eq 0)
    if ($r.Count -ne 1 -or $r[0] -cne $c[1] -or $quiet -ne ($c[0] -ne 'temoin')) { $bn += "$($c[0]) : $($r -join ',') $(Get-FkLog)" }
}
Chk 'N1' ($bn.Count -eq 0) "reglage decoche a l ecriture et a la mesure : aucune ligne, resultat off ; ecriture d une autre image qu un IPF, ecriture rapide, mesure continue, autre lecteur, autre operation : aucune ligne, aucun calcul, resultat none ; ecarts : $(if ($bn.Count) { $bn -join ' ; ' } else { 'aucun' })"

# =====================================================================================================================
'--- U : classes'
function New-FkMeas([double]$v, [long]$n) { return @{ D = [double[]](@($v) * 27); N = [long[]](@($n) * 27); P = 6 } }
$old = @{ D = [double[][]]@((New-Object double[] 27), (New-Object double[] 27), (New-Object double[] 27), (New-Object double[] 27)); Has = [bool[]]@($true, $false, $true, $false) }
for ($i = 0; $i -lt 27; $i++) { $old.D[0][$i] = 10; $old.D[2][$i] = 5; $old.D[1][$i] = $NAN; $old.D[3][$i] = $NAN }; $old.D[0][3] = $NAN; $old.D[2][3] = $NAN; $old.D[2][4] = $NAN
$me = @{ 0 = (New-FkMeas 60 500); 1 = (New-FkMeas 60 500) }
$me[0].N[0] = 400; $me[0].N[1] = 499; $me[0].D[2] = -60; $me[0].N[3] = 499; $me[0].D[5] = 201; $me[0].D[6] = $NAN; $me[1].N[1] = 499; $me[1].N[3] = 499; $me[1].N[4] = 0; $me[1].D[7] = 200; $me[1].D[8] = -201
$u = Get-PatternHeadUpdate $me $old; $a = $u.D[0]; $b = $u.D[1]
Chk 'U1' ($a[0] -eq 10 -and $a[1] -eq 10 -and $a[2] -eq -20 -and $a[4] -eq 40 -and $a[5] -eq 10 -and $a[6] -eq 10 -and $a[9] -eq 40 -and $u.D.Count -eq 2) "ancienne valeur 10 : 400 et 499 intervalles, gardee ; 500, + 50 ramene a + 30, - 70 a - 30 ; au-dela de 200 ns ou non chiffre : gardee ; zones 2 et 3 non rendues"
Chk 'U2' ([double]::IsNaN($a[3]) -and [double]::IsNaN($b[3]) -and $b[0] -eq 60 -and $b[1] -eq 10 -and $b[4] -eq 40 -and $b[7] -eq 200 -and $b[8] -eq 40 -and $u.Max -eq 200) "zone jamais apprise : valeur entiere ; classe peu vue : celle de la zone voisine la plus proche, la plus basse a egalite ; aucune : non deplacee"
$me2 = @{ 0 = (New-FkMeas 7 499) }; $u2 = Get-PatternHeadUpdate $me2 $null
Chk 'U3' ($u2.D.Count -eq 0 -and $u2.Max -eq 0) 'aucune classe assez vue et aucune ancienne valeur : zone non rendue'
# Courbe de la tete 1 refaite apres la table, avant l ecriture : ses anciennes zones ne passent pas sous la nouvelle courbe
Reset-Fk; $script:PatternTables[$TK] = $eA; $XN = '20/12/2026 09:00'; $script:DriveCurves['ALPHA>BETA|std_h1'].Date = $XN; $keepX = $rc.XDate[1]; $rc.XDate[1] = $XN
$m = Set-FkWrite (New-FkWf); $rc.XDate[1] = $keepX; $m.Prot = [string[]]@(70..79 | ForEach-Object { "$_.0"; "$_.1" })
$r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e = $script:PatternTables[$TK]
Chk 'U4' ($r -ceq 'stored' -and $e.D.ContainsKey('0.3') -and -not $e.D.ContainsKey('1.3') -and -not $e.N.ContainsKey('1.3') -and $e.D.ContainsKey('1.2') -and $e.XDate['1'] -ceq $XN -and $null -ne (Get-PatternTable 'ALPHA' 'BETA' 'std' 1)) "zone 3 non mesuree : gardee pour la tete 0, retiree pour la tete 1 dont la courbe a change ; nouvelle courbe notee"
Reset-Fk; $eC = New-Object hashtable $eA; $eC.Calc = '12.7'; $script:PatternTables[$TK] = $eC; $m = Set-FkWrite (New-FkWf 'mesure' 'tete'); $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e = $script:PatternTables[$TK]
Chk 'U5' ($r -ceq 'stored' -and $e.D.Count -eq 4 -and $e.Reads -eq 1 -and $e.Calc -ceq $script:CalibCalc) 'table d un autre calcul de calibration : entree neuve, rien de l ancienne'

# Table apprise sur la courbe commune, puis courbes par tete (la commune reste au magasin) : ni base, ni zone gardee
Reset-Fk; $XO = '01/11/2026 09:00'; $script:DriveCurves['ALPHA>BETA|std'] = @{ Drive = 'ALPHA'; Target = 'BETA'; Date = $XO; Spec = '0=61:40=45'; Family = ''; Calc = $script:CalibCalc }
$eO = New-Object hashtable $eA; $eO.XKey = @{ '0' = 'std'; '1' = 'std' }; $eO.XDate = @{ '0' = $XO; '1' = $XO }; $eO.D = @{}; foreach ($z in @($eA.D.Keys)) { $eO.D[$z] = (@(1..27 | ForEach-Object { '1500' }) -join ',') }
$script:PatternTables[$TK] = $eO; $m = Set-FkWrite (New-FkWf); $m.Prot = [string[]]@(70..79 | ForEach-Object { "$_.0" })
$r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e = $script:PatternTables[$TK]; $gp = Get-FkGap $e $want1 @('0.0', '0.1', '0.2', '1.0', '1.1', '1.2', '1.3')
Chk 'U6' ($r -ceq 'stored' -and $gp -le 1 -and -not $e.D.ContainsKey('0.3') -and $e.D.Count -eq 7 -and $e.XKey['0'] -ceq 'std_h0' -and $e.XDate['0'] -ceq $XD) "table de 150 ns apprise sur la courbe commune, ecriture sur les courbes par tete : valeurs mesurees entieres ($($gp.ToString('0.00')) ns), zone non mesuree retiree, courbe de la tete notee"
# Ecriture sans table au recalage 9 (tete 0, avant : -3), 2 inchange (tete 1), zone 3 non mesuree des deux tetes
Reset-Fk; $script:PatternTables[$TK] = $eA; $m = Set-FkWrite (New-FkWf); $m.H['0'].O = 9; $m.Prot = [string[]]@(70..79 | ForEach-Object { "$_.0"; "$_.1" })
$r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e = $script:PatternTables[$TK]
Chk 'U7' ($r -ceq 'stored' -and $e.OTab['0'] -eq 9 -and $e.OTab['1'] -eq 2 -and -not $e.D.ContainsKey('0.3') -and -not $e.N.ContainsKey('0.3') -and $e.D.ContainsKey('0.2') -and $e.D['1.3'] -ceq $eA.D['1.3'] -and $eA.D.ContainsKey('0.3')) "recalage change sous la table en place : zone non mesuree de cette tete retiree, elle avait ete apprise au-dessus de l ancien ; tete au recalage inchange : zone gardee"

# =====================================================================================================================
'--- C : confirmation (lot 4)'
$cz = @()
foreach ($lg in 'fr', 'en') {
    Reset-Fk; $script:Lang = $lg; $script:FkGo = $false
    $m = Set-FkWrite (New-FkWf); $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $q = @($script:FkAsk)[0]
    $wl = "Table par motif ALPHA → BETA non apprise : non confirmé. Pour l'apprendre, mesurez de nouveau cette disquette avec le lecteur BETA, puis cliquez sur « Apprendre »."; $wh = 'Apprendre la table par motif ?'; $wg = 'Apprendre'; $wa = 'Ne pas apprendre'
    $wt = "Confirmez seulement si la disquette mesurée est bien celle de cette écriture et n'a pas été réécrite depuis : une autre disquette du même contenu, ou une réécriture, donnerait une table fausse."
    if ($lg -ceq 'en') { $wl = 'Pattern table ALPHA → BETA not learned: not confirmed. To learn it, measure this disk again with drive BETA, then click "Learn".'; $wh = 'Learn the pattern table?'; $wg = 'Learn'; $wa = 'Do not learn'; $wt = [string]$script:I18n[$wt] }
    if ($r -cne 'refused' -or (Get-FkLog) -cne $wl -or $script:PatternTables.Count -ne 0 -or $script:Saves -ne 0 -or @($script:FkAsk).Count -ne 1) { $cz += "$lg refus : $r, « $(Get-FkLog) », $($script:PatternTables.Count) table(s), $(@($script:FkAsk).Count) question(s)" }
    if ($q.Heading -cne $wh -or $q.Go -cne $wg -or $q.Alt -cne $wa -or -not $wt -or -not $q.Text.EndsWith($wt) -or -not $q.Text.Contains('ALPHA → BETA') -or -not $q.Text.Contains('essai.ipf') -or -not $q.Text.Contains([string]$m.Date)) { $cz += "$lg texte : $($q.Heading) / $($q.Text) / $($q.Go) / $($q.Alt)" }
}
Chk 'C1' ($cz.Count -eq 0) "refus : rien d enregistre, une ligne, une question ; titre, couple, image, date et heure de l ecriture, avertissement, boutons, francais et anglais ; ecarts : $(if ($cz.Count) { $cz -join ' | ' } else { 'aucun' })"
Reset-Fk; [void](Set-FkWrite (New-FkWf)); $r1 = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $q1 = @($script:FkAsk); $e1 = $script:PatternTables[$TK]; $a1 = [string]$e1.Reads; $d1 = [string]$e1.D['0.0']; $s1 = $script:Saves; $u1 = $script:FkPlan
$script:Log.Clear(); $script:FkAsk = @(); $script:FkGo = $false; [void](Set-FkWrite (New-FkWf)); $r2 = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e2 = $script:PatternTables[$TK]
Chk 'C2' ($r1 -ceq 'stored' -and $u1 -eq 1 -and $script:FkPlan -eq 1 -and $q1.Count -eq 1 -and $q1[0].Stored -eq 0 -and $q1[0].Saves -eq 0 -and $s1 -eq 1 -and $r2 -ceq 'refused' -and @($script:FkAsk).Count -eq 1 -and [object]::ReferenceEquals($e1, $e2) -and [string]$e2.Reads -ceq $a1 -and [string]$e2.D['0.0'] -ceq $d1 -and $script:Saves -eq 1) "« Apprendre » : question avant l enregistrement, table gardee ; mise a jour refusee : table en place inchangee ($r2) ; phrase de l onglet Ecriture refaite une fois, a l enregistrement seul"
Reset-Fk; [void](Set-FkWrite (New-FkWf)); $script:FkDisk = 'other'; $r3 = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $n3 = @($script:FkAsk).Count
Reset-Fk; [void](Set-FkWrite (New-FkWf 'defaut' 'defaut')); $r4 = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $n4 = @($script:FkAsk).Count
Reset-Fk; Set-Setting 'patternTable' $false; [void](Set-FkWrite (New-FkWf)); $r5 = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $n5 = @($script:FkAsk).Count
Chk 'C3' ($r3 -cne 'stored' -and $r4 -ceq 'refused' -and $r5 -ceq 'off' -and ($n3 + $n4 + $n5) -eq 0) "aucune question sans table a apprendre : autre disquette ($r3), facteurs non mesures ($r4), reglage decoche ($r5)"

# =====================================================================================================================
'--- W : ecriture plus recente'
$bw2 = @()
foreach ($c in @(@('plus recente sans empreinte', 'ALPHA>BETA', 1, $false, 'refused'), @('plus recente, autre contenu', 'ALPHA>BETA', 1, $true, 'stored'), @('autre lecteur qui ecrit, plus recente sans empreinte', 'GAMMA>BETA', 1, $false, 'refused'),
                 @('autre lecteur qui ecrit, plus ancienne sans empreinte', 'GAMMA>BETA', -60, $false, 'stored'), @('autre lecteur cible, plus recente sans empreinte', 'ALPHA>ZETA', 1, $false, 'stored'), @('aucune autre', '', 0, $true, 'stored'),
                 @('autre image, plus recente sans empreinte', 'ALPHA>BETA', 1, $false, 'stored', 'autre.ipf'), @('autre lecteur qui ecrit, autre image sans empreinte', 'GAMMA>BETA', 1, $false, 'stored', 'autre.ipf'),
                 @('meme image, autre casse, sans empreinte', 'ALPHA>BETA', 1, $false, 'refused', 'ESSAI.IPF'), @('image inconnue, sans empreinte', 'ALPHA>BETA', 1, $false, 'refused', ''))) {
    Reset-Fk; $m = Set-FkWrite (New-FkWf); $n = $null
    if ($c[1]) {
        $n = New-Object hashtable $m; $dn = (Get-Date).AddMinutes($c[2]); $n.At = $dn.ToString('yyyy-MM-dd HH:mm:ss'); $n.Date = $dn.ToString('dd/MM/yyyy HH:mm')
        if ($c[3]) { $n.Fp = [string[]]@('x1', 'x2', 'x3', 'x4'); $n.FkOther = $true } else { $n.Fp = $null }
        if ($c.Count -gt 5) { $n.Image = $c[5] }
        if ($c[1] -ceq 'ALPHA>BETA') { $n.Older = @($m) }      # meme couple : la memoire mesuree est gardee avec la plus recente
        $script:LastTargetWrites[$c[1]] = $n
    }
    $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $l = Get-FkLog
    if ($r -cne $c[4] -or ($r -ceq 'stored') -ne ($script:PatternTables.Count -eq 1)) { $bw2 += "$($c[0]) : $r « $l »" }
    if ($c[4] -ceq 'refused') {
        if ($l -cne ($pre + "une écriture plus récente pour ce lecteur ($($n.Date)) n'a pas gardé de quoi reconnaître sa disquette : celle-ci a peut-être été réécrite depuis.$RxE") -or @($script:FkAsk).Count -ne 0 -or $script:Saves -ne 0) { $bw2 += "$($c[0]) : « $l », $(@($script:FkAsk).Count) question(s)" }
        $script:Log.Clear(); $script:Lang = 'en'; [void](Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1); $l = Get-FkLog; $script:Lang = 'fr'
        if ($l -cne "Pattern table ALPHA → BETA not learned: a more recent write for this drive ($($n.Date)) kept nothing to recognise its disk by: this one may have been rewritten since.$RxEe") { $bw2 += "$($c[0]), anglais : « $l »" }
    }
}
Chk 'W1' ($bw2.Count -eq 0) "ecriture plus recente pour le meme lecteur cible dont la memoire n a pas d empreinte : refus, raison au journal, aucune question ; empreinte d un autre contenu, plus ancienne, autre lecteur cible, autre image, aucune : apprise ; ecarts : $(if ($bw2.Count) { $bw2 -join ' | ' } else { 'aucun' })"

# W2 : suites d ecritures reelles. Une ecriture : @( lecteur qui ecrit, lecteur cible, image, empreinte : '' aucune, 'b' celle de
# la disquette mesuree, 'x' un autre contenu ). La premiere est celle de la disquette mesuree
$DOV = '11/12/2026 10:00'
function Invoke-FkSeq($seq, [bool]$cfg) {
    Reset-Fk; $m0 = $null; $i = 0
    foreach ($s in $seq) {
        $m = New-TargetWriteMemory @{ Src = $s[0]; Tgt = $s[1]; Fam = 'std' } (New-FkWf) $xp $rc $true '' $s[2] @(0, 1) $true 160 $null $null
        Set-TargetWritePending $m; foreach ($c in 0..79) { foreach ($h in 0, 1) { $m.Written["$c.$h"] = $true } }
        if ($s[3]) { $m.Fp = [string[]]@(1..8 | ForEach-Object { "$($s[3])$(if ($s[3] -ceq 'x') { $i })$_" }); $m.FpTn = 40; $m.FpCell = 2000.0; if ($s[3] -ceq 'x') { $m.FkOther = $true } }
        Complete-TargetWriteMemory $true; if ($i -eq 0) { $m0 = $m }; $i++
    }
    $script:FkOver = [string]$m0.Pat.Over
    if ($cfg) {   # configuration enregistree puis relue ; FkOther, propre au test, remis
        $j = (Export-LastTargetWrites) | ConvertTo-Json -Depth 8; $script:FkJson = $j; [void](Import-LastTargetWrites ($j | ConvertFrom-Json))
        foreach ($k in @($script:LastTargetWrites.Keys)) { $w = $script:LastTargetWrites[$k]; foreach ($o in @(@($w) + @($w.Older))) { if ($o -and @($o.Fp)[0] -like 'x*') { $o.FkOther = $true } } }
    }
    $script:Log.Clear(); $script:FkAsk = @(); $script:Saves = 0
    return (Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1)
}
$bw3 = @(); $A = 'ALPHA'; $B = 'BETA'; $E = 'essai.ipf'; $W1s = @($A, $B, $E, 'b')
foreach ($c in @(@('meme couple', 'refused', @($W1s, @($A, $B, $E, ''), @($A, $B, 'autre.ipf', 'x'))), @('meme couple, image en majuscules', 'refused', @($W1s, @($A, $B, 'ESSAI.IPF', ''), @($A, $B, 'autre.ipf', 'x'))),
                 @('autre lecteur qui ecrit', 'refused', @($W1s, @('GAMMA', $B, $E, ''), @('GAMMA', $B, 'autre.ipf', 'x'))), @('deux autres ensuite', 'refused', @($W1s, @($A, $B, $E, ''), @($A, $B, 'autre.ipf', 'x'), @($A, $B, 'encore.ipf', 'x'))),
                 @('autre image avec empreinte', 'stored', @($W1s, @($A, $B, 'autre.ipf', 'x'))), @('autre image sans empreinte, puis une troisieme', 'stored', @($W1s, @($A, $B, 'autre.ipf', ''), @($A, $B, 'encore.ipf', 'x'))),
                 @('autre lecteur cible', 'stored', @($W1s, @($A, 'ZETA', $E, ''), @($A, 'ZETA', 'autre.ipf', 'x'))), @('meme image, autre contenu avec empreinte', 'stored', @($W1s, @($A, $B, $E, 'x'))),
                 @('reecrite sans empreinte, puis de nouveau avec', 'stored', @($W1s, @($A, $B, $E, ''), $W1s)))) {
    foreach ($cfg in $false, $true) {
        $r = Invoke-FkSeq $c[2] $cfg; $l = Get-FkLog; $ov = $script:FkOver; $id = "$($c[0])$(if ($cfg) { ', configuration relue' })"
        if ($r -cne $c[1] -or ($r -ceq 'stored') -ne ($script:PatternTables.Count -eq 1)) { $bw3 += "$id : $r « $l »" }
        if ($c[1] -ceq 'refused' -and ($ov -notmatch '^\d\d/\d\d/\d{4} \d\d:\d\d$' -or $l -cne ($pre + "une écriture plus récente pour ce lecteur ($ov) n'a pas gardé de quoi reconnaître sa disquette : celle-ci a peut-être été réécrite depuis.$RxE") -or @($script:FkAsk).Count -ne 0 -or $script:Saves -ne 0)) { $bw3 += "$id : date « $ov », « $l »" }
        if ($cfg -and ($script:FkJson -match '"over"') -ne ($c[1] -ceq 'refused')) { $bw3 += "$id : champ over dans la configuration" }
    }
}
# Image inconnue d un cote, lue dans la configuration ; date illisible ignoree
$ov0 = ConvertFrom-PatternMemCfg (([ordered]@{ q = 0; kl = @{ '0' = $true; '1' = $true }; over = $DOV } | ConvertTo-Json) | ConvertFrom-Json); $ov1 = ConvertFrom-PatternMemCfg (([ordered]@{ q = 0; kl = @{ '0' = $true; '1' = $true }; over = 'hier' } | ConvertTo-Json) | ConvertFrom-Json)
if ($ov0.Over -cne $DOV -or $ov1.ContainsKey('Over')) { $bw3 += "champ over lu : « $($ov0.Over) », illisible « $($ov1.Over) »" }
Chk 'W2' ($bw3.Count -eq 0) "ecriture plus recente sans empreinte, de la meme image, remplacee par une troisieme : refus garde, date dite, aussi apres relecture de la configuration ; autre image, autre lecteur cible, contenu reconnu : apprise, aucun champ en plus ; ecarts : $(if ($bw3.Count) { $bw3 -join ' | ' } else { 'aucun' })"

'--- T : tetes corrigees en entier au controle'
$MF = "Table par motif, tête {0} non apprise : corrigée au contrôle après écriture sur toute son étendue ou presque, d'une valeur que la mesure ne sait pas retirer. Pour l'apprendre, décochez « Corriger une tête écartée de l'attendu (lecteur cible) » dans la page « Paramètres », puis réécrivez l'image."
$bt = @()
foreach ($c in @(@('une tete', @(0), 79, 'stored', 4), @('les deux', @(0, 1), 79, 'refused', 0), @('aucune', @(), 79, 'stored', 8), @('23 pistes restantes', @(0), 56, 'stored', 4), @('24 pistes restantes', @(0), 55, 'stored', 6))) {   # 56 a 79 : 9 pistes dans une zone, 15 dans l autre
    Reset-Fk; $m = Set-FkWrite (New-FkWf); foreach ($h in $c[1]) { $m.H["$h"].Zones = [int[]]@(0..$c[2]) }
    $st = Get-PatternMemState $m; $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $nz = 0; if ($script:PatternTables[$TK]) { $nz = $script:PatternTables[$TK].D.Count }
    $ex = @(); if ($c[2] -ge 56) { $ex = @($c[1] | ForEach-Object { $MF -f $_ }) }; $l = @((Get-FkLog) -split "`n"); $lf = @($l | Where-Object { $_.Contains(', tête ') })
    if ($r -cne $c[3] -or $nz -ne $c[4] -or ($lf -join '|') -cne ($ex -join '|') -or $st.Learn -ne ($c[3] -ceq 'stored') -or @($st.Full).Count -ne $ex.Count -or $st.Miss.Count -ne 0) { $bt += "$($c[0]) : $r, $nz zone(s), Learn $($st.Learn), Full $(@($st.Full) -join ',') « $($l -join ' / ') »" }
    if ($c[3] -ceq 'refused' -and ($l.Count -ne 2 -or @($script:FkAsk).Count -ne 0 -or $script:Saves -ne 0)) { $bt += "$($c[0]) : $($l.Count) ligne(s), $(@($script:FkAsk).Count) question(s)" }
}
# Une tete corrigee en entier, l autre sans facteur mesure sur la disquette : chacune sa raison
Reset-Fk; $m = Set-FkWrite (New-FkWf 'mesure' 'defaut'); $m.H['0'].Zones = [int[]]@(0..79); $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1
if ($r -cne 'refused' -or (Get-FkLog) -cne (($M18 -f 1) + "`n" + ($MF -f 0))) { $bt += "corrigee et sans facteur : $r « $(Get-FkLog) »" }
$script:Lang = 'en'; $le = @(Get-PatternMemLines @{ Miss = @(); Full = @('1') }); $script:Lang = 'fr'
if ($le.Count -ne 1 -or $le[0] -cne 'Pattern table, head 1 not learned: corrected at the post-write check over all or nearly all of its extent, by a value that the measurement cannot take out. To learn it, untick "Correct a head away from the expected value (target drive)" on the "Settings" page, then rewrite the image.') { $bt += "anglais : « $le »" }
Chk 'T1' ($bt.Count -eq 0) "correction de tete entiere de valeur inconnue : cette tete n est pas apprise et sa raison est dite, l autre l est ; les deux : refus, deux lignes, aucune question ; 23 pistes restantes : non apprise, 24 : ses deux zones fournies le sont ; ecarts : $(if ($bt.Count) { $bt -join ' | ' } else { 'aucun' })"

'--- E : pistes non ecrites'
$be = @()
Reset-Fk; $m = Set-FkWrite (New-FkWf); $m.Pat.No = [string[]]@('70.0', '71.0'); $r = Invoke-PatternLearn (New-FkRes) (New-FkAmk) $P1; $e = $script:PatternTables[$TK]
if ($r -cne 'stored' -or $e.P['0.3'] -ne 13 -or $e.P['1.3'] -ne 15) { $be += "saines : $r, $($e.P['0.3'])/$($e.P['1.3']) pistes" }
Reset-Fk; $m = Set-FkWrite (New-FkWf); $m.Pat.No = [string[]]@(20..31 | ForEach-Object { "$_.1" }); $am = New-FkAmk; foreach ($c in 20..31) { $am["$c.1"].Level = 3 }; $r = Invoke-PatternLearn (New-FkRes) $am $P1; $e = $script:PatternTables[$TK]
if ($r -cne 'stored' -or $e.P['1.1'] -ne 12) { $be += "12 non saines : $r « $(Get-FkLog) »" }
$m.Pat.Remove('No'); $script:PatternTables = @{}; $r = Invoke-PatternLearn (New-FkRes) $am $P1; if ($r -cne 'refused') { $be += "temoin, les memes ecrites : $r" }
Chk 'E1' ($be.Count -eq 0) "pistes que gw n a pas ecrites : saines, ecartees de la table ; 12 non saines, non comptees (ecrites, elles feraient refuser la mesure) ; ecarts : $(if ($be.Count) { $be -join ' | ' } else { 'aucun' })"

# =====================================================================================================================
'--- P : appel'
$fa = @((Get-Ast (Join-Path $mods '190-fn-qualite-alignement.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Invoke-AlignAnalysis' }, $false))[0].Extent.Text
$nc = 0; foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File)) { $nc += @((Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -ceq 'Invoke-PatternLearn' }, $true)).Count }
$i1 = $fa.IndexOf('[void](Invoke-PatternLearn $res $amk ([string]$script:AlignTmp))'); $i2 = $fa.IndexOf('[void](Invoke-TargetRecalOffer $res $amk ([string]$script:AlignTmp))'); $i0 = $fa.IndexOf('Set-QualityResult'); $i3 = $fa.IndexOf('} finally { Stop-TargetWriteScpCache }')
Chk 'P1' ($nc -eq 1 -and $i0 -gt 0 -and $i1 -gt $i0 -and $i2 -gt $i1 -and $i3 -gt $i2) 'un seul appel, dans l analyse d une mesure, avant la proposition du recalage et pendant la lecture unique du fichier'

foreach ($p in @($P1, $P2, $P3, $P4, $P5, $bad, $gen)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$nk = if ($script:Fail) { ' ; NON CONFORMES : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-table-motif-apprentissage : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
