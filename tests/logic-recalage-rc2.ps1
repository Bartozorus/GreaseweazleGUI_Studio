param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 (lot C, groupe « e2c-recalage ») : garde a double sens des champs --precomp (C3) et restes du recalage par le
# lecteur cible (C5). Fonctions reelles de tous les modules fn (arbre syntaxique, dot-source), constantes reelles de 040,
# vrai bloc C# ScpStats (030, copie tel quel : Fingerprint, Match) pour l empreinte ; bouchons pour le journal,
# l enregistrement, les fenetres et le lecteur cible. Donnees fabriquees seulement : lecteurs « ALPHA » (qui ecrit) et
# « BETA » (lecteur cible), relectures synthetiques, SCP de deux « disquettes » de flux MFM synthetiques. Attentes
# ecrites ici d apres la regle, sans les fonctions testees.
#  C3  proprietaire des champs (Set-PrecompFieldsOwner, Get-PrecompFieldsOwnerChange) : meme couple, rien (cas ordinaire) ;
#      autre lecteur cible ou autre lecteur qui ecrit : changement et ligne de journal (francais, anglais) ; inconnu :
#      rien (garde de la 12.15 rc1) ; copie et retablissement ; C3-g branchement statique dans Start-ImageWrite ; C3-b
#      liste « lecteur cible » sans effet pendant une operation ; C3-j toutes les affectations des champs (arbre
#      syntaxique de tous les modules, rien n est execute) sont dans une fonction connue qui pose le proprietaire.
#  C51 pistes des zones corrigees comptees, correction retiree : Get-TargetWriteZoneDz (zones gardees, carte par
#      cylindre, zone non gardee exclue) ; estimation exacte (Est = ecart vrai) avec les zones, et propriete sur 24 jeux
#      tires (O, ecart, corrections) ; le signe oppose donnerait une autre estimation ; memoire sans ZoneDz : zones
#      exclues comme avant ; ligne de la fenetre ; configuration.
#  C52 relectures oubliees : Select-TargetRecalItems, Set-TargetRecalSince (historique garde, recalage 0), application,
#      relecture d une ecriture relue avant la date, resume, configuration (aller-retour, entree illisible).
#  C53 decalage corrigible : Get-ReadOffset egal a la mediane de l estimation d une relecture, pistes ecartees, tete non
#      mesuree, textes.
#  C54 memoires par couple (D8-l) : Update-TargetWriteFp (premier controle, passe suivante), Test-TargetWriteFpSame,
#      Get-TargetWriteOlder (meme disquette retiree, sans empreinte retiree, plafond), Get-TargetWriteMemoryFor (disquette
#      reconnue, plus ancienne reconnue, autre disquette, sans empreinte), Invoke-TargetRecalOffer (« autre disquette » :
#      rien propose, une ligne ; « reconnue » : une ligne), configuration (aller-retour ; champs de la 12.14 inchanges et
#      champs nouveaux seulement en plus).
#  C51f (cloture de l etape 2) correction de tete entiere (zone Head) jamais retiree : ni ses cylindres ni ceux d une zone
#      locale qu elle recouvre dans ZoneDz (exclus comme en 12.15 rc1) ; zone locale de l autre tete comptee.
#  C53c (cloture de l etape 2, C5.8 n 59) gain de lecture par tete (Get-ReadGainText) : mesure, valeur par defaut, anglais.
#  C53d (etape 4, reste 2 de l etape 2) mesure rapprochee de l ecriture de la disquette reconnue (Get-ReadOffset avec la
#      memoire) : pistes des zones corrigees comptees, correction retiree, et zones sans correction connue (en attente,
#      tete entiere) ecartees, comme le recalage : decalage affiche = ecart median du recalage (Get-TargetRecalReadback),
#      zones comprises ; sans memoire : pistes des zones brutes, comme avant ; phrase de l infobulle (francais, anglais).
#  C54h (etape 4, reste 1 de l etape 2) SCP de la mesure lu une fois par analyse (Start-TargetWriteScpCache,
#      Get-TargetWriteScpBytes, Stop-TargetWriteScpCache) : six appels (memoire, pistes protegees, pistes adaptees,
#      memoire du decalage, recalage) : memes resultats que sans lecture gardee, une seule lecture ; autre fichier : lu a
#      part ; fichier change pendant l analyse : relu ; apres la fin : lecture directe. C54i Get-ReadOffsetMem : memoire
#      de la disquette reconnue seulement.
#  C54g (cloture de l etape 2) configuration ecrite par les vraies fonctions d export de la rc2 (fichier
#      config-rc2-export.json du dossier de travail, relu hors depot par les fonctions de la 12.14), relue par la rc2.
#  C54j a C54o (etape 12u) meme image reecrite, debut du tour a une autre place : une ecriture entiere jouee par les vraies
#      instructions du controle (170) et la vraie fin d ecriture ; l ancienne est remplacee (C54j), jamais une autre image, un
#      autre nom, une autre piste d empreinte, ni sans relecture (C54k) ; seulement si toutes ses pistes sont reecrites (C54l) ;
#      passes suivantes du controle (C54m) ; lignes des disquettes perdues (C54n) ; configuration et memoire choisie par la
#      mesure (C54o) ; pistes non ecrites d une mesure, ecriture faite par un autre lecteur (C54p).
#  C56 union des pistes ecartees aux deux echelles dans Test-ContentMeasurable : texte de la fonction, puis (cloture de
#      l etape 2) ses deux blocs extraits par l arbre syntaxique et executes avec des echelles bouchonnees : avec un
#      lecteur cible, union ; sans lecteur cible ou sans courbe croisee, echelle propre seule ; echelle croisee en echec,
#      echelle propre gardee ; piste deja ecartee pour une autre raison et cylindre hors des blocs inchanges.
#  C58 (etape 12q) offre du recalage pour la marque de la disquette relue (Invoke-TargetRecalOffer reelle, fenetre
#      bouchonnee) : decision, fenetre et journal = valeur que l ecriture suivante emploiera (Get-TargetRecalPlan), sur le
#      scenario B, B, A puis A et sur 40 magasins tires ; propose aussi quand seule la valeur de toutes les marques change ;
#      sans marque : comme avant.
#  C57j (etape 12u) phrase de la marque au journal : relectures de la marque comptees par tete (une seule tete, nombres differents,
#      tete non appliquee, ecriture rapide) ; valeurs du recalage calculees a la main.
#  C59l (etapes 12r et 12u) memoire ancienne sans la liste des pistes : au-dela du cylindre 79, exactement « Complet (0-79) », ou
#      moins de pistes (les deux cas possibles sont dits) ; mesure simple et continue, francais et anglais.
#  C59 (etape 12q) liste des pistes ecrites (Wrote) : forme, configuration, taille ; image au-dela du cylindre 79 et image a
#      pistes vides mesurees de 0 a 79 : recalage propose, pistes non ecrites hors du jugement ; mesure incomplete : refus ;
#      memoire sans liste et cas nominal : comme avant ; pistes protegees et adaptees d une disquette reconnue.
#  C57 marque : Select-TargetRecalItems, application (Get-TargetRecalPlan : deux relectures de la marque ou plus, sinon
#      toutes ; phrase du journal), marque gardee par la relecture, configuration.
#  C61 (etape 12t) valeur d une marque : part de celle de toutes les disquettes et s en ecarte avec les relectures de la
#      marque ; magasins d une seule marque, marque de meme moyenne, valeurs a la main, 80 magasins tires juges par un calcul
#      ecrit ici, textes, configuration inchangee, courbe ecrite et memoire de l ecriture.
# Non couvert ici : une ecriture et une mesure reelles, la fenetre « Lecteurs » affichee (geste « Oublier les relectures
# passees » : effet couvert par Set-TargetRecalSince), Start-ImageWrite execute (branchement verifie sur le texte), la
# mesure sur l image executee (C56 : verifie sur le texte).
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
$utf8b = New-Object System.Text.UTF8Encoding($true)
$mods = Join-Path $Wt 'src\modules'
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$fns = New-Object System.Collections.Generic.List[string]
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-4]\d\d-fn-' } | Sort-Object Name)) {
    foreach ($fd in (Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)) { $fns.Add($fd.Extent.Text) }
}
$st = New-Object System.Collections.Generic.List[string]
foreach ($s in (Get-Ast (Join-Path $mods '000-entete.ps1')).EndBlock.Statements) { $t = $s.Extent.Text; if ($t -match '^\$script:(Version|VersionLabel|CalibCalc|CalibCalcHd|ContentCalc)\s*=') { $st.Add($t) } }
# Bloc C# ScpStats de 030, copie tel quel (instruction Add-Type existante, aucune autre)
$cs = @((Get-Ast (Join-Path $mods '030-csharp.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "instruction Add-Type ScpStats : $($cs.Count)" }
$gen = Join-Path $here 'gen-recalage-rc2.ps1'
[System.IO.File]::WriteAllText($gen, ($cs[0].Extent.Text + "`r`n`r`n" + (@($fns) -join "`r`n`r`n") + "`r`n`r`n" + (@($st) -join "`r`n") + "`r`n"), $utf8b)
. $gen
. (Join-Path $mods '040-etat-formats.ps1')
$script:ScpStatsOk = $true

# --- Bouchons et etat ---------------------------------------------------------------------------------------------------
$script:Log = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:Log.Add($text) }
$script:Saves = 0
function Save-Config { $script:Saves++; return $true }
$script:ConfirmAns = $false; $script:ConfirmArgs = $null; $script:ConfirmN = 0
function Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null, [string]$Remember = '') {
    $script:ConfirmN++; $script:ConfirmArgs = @{ Title = $Title; Heading = $Heading; Text = $Text; GoText = $GoText; AltText = $AltText }
    $script:ConfirmChoice = 'close'
    return [bool]$script:ConfirmAns
}
$script:FkBusy = ''
function Get-AppBusy([switch]$Text) { return [string]$script:FkBusy }
function Protect-DriveData([string[]]$drives) { return @{ Ok = $true; Bak = ''; Copy = $true; Why = '' } }
function Update-PrecompForImage($p) { }
$script:Manual = $false
function Test-ManualPrecomp { return [bool]$script:Manual }
$script:FkTgt = 'BETA'
function Get-TargetDrive([string]$src = '') { return [string]$script:FkTgt }
$script:UpdTgtUi = 0
function Update-TargetDriveUi { $script:UpdTgtUi++ }
$cmbDrive = New-Object System.Windows.Forms.ComboBox; $cmbDrive.Text = 'ALPHA'
$script:AlignLoop = $false; $script:QualView = @{ Pass = 0 }
$script:JitterOk = 120.0; $script:JitterWatch = 250.0; $script:HealthErrOk = 2; $script:ScpPostFail = $null
$XD = '12/11/2026 15:20'
function New-FkCurve([string]$drive, [string]$tgt, $head, [string]$spec, [string]$date = $XD) {
    return @{ Drive = $drive; Target = $tgt; Head = $head; Date = $date; Spec = $spec; Values = @(); Method = 'motif'; Calc = $script:CalibCalc; Test = 'fine'; Family = 'Standard 2 us' }
}
function Reset-Fk {
    $script:Log.Clear(); $script:Saves = 0; $script:ConfirmN = 0; $script:ConfirmArgs = $null; $script:ConfirmAns = $false; $script:Manual = $false
    $script:TargetRecal = @{}; $script:LastTargetWrites = @{}; $script:TargetRecalSince = @{}; $script:TargetWritePending = $null
    $script:AlignLoop = $false; $script:QualView = @{ Pass = 0 }; $script:FkTgt = 'BETA'; $cmbDrive.Text = 'ALPHA'
    $script:DriveCurves = @{
        'ALPHA|std_h0' = (New-FkCurve 'ALPHA' '' 0 '0=40:40=30:70=26' '15/11/2026 10:00'); 'ALPHA|std_h1' = (New-FkCurve 'ALPHA' '' 1 '0=38:40=28:70=24' '15/11/2026 10:00')
        'ALPHA>BETA|std_h0' = (New-FkCurve 'ALPHA' 'BETA' 0 '0=60:40=44:70=36'); 'ALPHA>BETA|std_h1' = (New-FkCurve 'ALPHA' 'BETA' 1 '0=58:40=42:70=34') }
    $script:ContentMeasures = @(
        @{ Drive = 'BETA'; Family = 'std'; Head = 0; Date = '20/11/2026 09:00'; ContentCalc = $script:ContentCalc; Calc = $script:CalibCalc; SRelAsym = 0.70; Method = 'asym' },
        @{ Drive = 'BETA'; Family = 'std'; Head = 1; Date = '20/11/2026 09:00'; ContentCalc = $script:ContentCalc; Calc = $script:CalibCalc; SRelAsym = 0.80; Method = 'asym' })
}
function New-FkMem([string]$id = 'W20261122100000', [string]$at = '2026-11-22 10:00:00', [int]$o0 = 0, [int]$o1 = 0) {
    return @{ Id = $id; Date = '22/11/2026 10:00'; At = $at; Image = 'essai.adf'; Fam = 'std'; Slow = $true; Tracks = 160; Heads = [int[]]@(0, 1); Verdict = 'ok'; Calc = $script:CalibCalc
              Brand = ''; Fp = $null; FpTn = -1; FpCell = 0.0
              H = @{ '0' = @{ Phys = 0; W = '0=40:40=32:70=24'; O = $o0; ORecal = [double]$o0; XDate = $XD; XKey = 'std_h0'; K = 0.74; KSrc = 'mesure'; KMeasured = $true; Zones = [int[]]@(); ZoneDz = @{} }
                     '1' = @{ Phys = 1; W = '0=38:40=30:70=22'; O = $o1; ORecal = [double]$o1; XDate = $XD; XKey = 'std_h1'; K = 0.74; KSrc = 'mesure'; KMeasured = $true; Zones = [int[]]@(); ZoneDz = @{} } } }
}
# Relecture synthetique : e(c) = e0 + ((c mod 5) - 2) x 0,5 ns + add[h][c], rapports tels que (d3 + d4) x cellule / g = e
function New-FkRead([hashtable]$e0, [hashtable]$g, [int]$nCyl = 80, [int[]]$heads = @(0, 1), $add = $null, [double]$cell = 2000) {
    $t = @{}
    foreach ($h in $heads) {
        for ($c = 0; $c -lt $nCyl; $c++) {
            $e = [double]$e0[$h] + (($c % 5) - 2) * 0.5
            if ($add -and $add.ContainsKey($h) -and $add[$h].ContainsKey($c)) { $e += [double]$add[$h][$c] }
            $d = $e * [double]$g[$h] / $cell / 2
            $t["$c.$h"] = @{ Bad = $false; Weak = $false; Level = 0; Ooc = 0.0; R3 = 1.5 + $d; R4 = 2.0 + $d; Cell = $cell }
        }
    }
    return $t
}
function Near([double]$a, [double]$b, [double]$tol = 1e-6) { return ([math]::Abs($a - $b) -le $tol) }
$AT = [datetime]::ParseExact('2026-11-22 11:00:00', 'yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)
Reset-Fk
$GB = @{ 0 = [double](Get-TargetReadGain 'BETA' 'std' 0).G; 1 = [double](Get-TargetReadGain 'BETA' 'std' 1).G }

# =====================================================================================================================
'--- C3 : proprietaire des champs --precomp'
Reset-Fk
Set-PrecompFieldsOwner
$o = $script:PrecompFieldsOwner
$c3a = ($o.Known -and [string]$o.Src -ceq 'ALPHA' -and [string]$o.Tgt -ceq 'BETA' -and $null -eq (Get-PrecompFieldsOwnerChange))
Chk 'C3a' $c3a "champs poses pour ALPHA > BETA, ecriture ALPHA > BETA : aucun changement (cas ordinaire, garde de la rc1 seule)"
$script:FkTgt = ''
$ch = Get-PrecompFieldsOwnerChange
$tf = Get-PrecompOwnerLogText $ch
$script:Lang = 'en'; $te = Get-PrecompOwnerLogText $ch; $script:Lang = 'fr'
$c3b = ($ch -and [string]$ch.Src -ceq 'ALPHA' -and [string]$ch.Tgt -ceq 'BETA' -and [string]$ch.NewSrc -ceq 'ALPHA' -and [string]$ch.NewTgt -ceq '' -and
        $tf -ceq "Précompensation recalculée avant l'écriture : les valeurs affichées avaient été préparées pour le lecteur ALPHA pour le lecteur cible BETA, et cette écriture est faite par le lecteur ALPHA." -and
        $te -ceq 'Precompensation recalculated before writing: the values shown had been prepared for drive ALPHA for target drive BETA, and this write is made by drive ALPHA.')
Chk 'C3b' $c3b "courbes croisees restees dans les champs, ecriture du lecteur pour lui-meme : changement ; « $tf » / « $te »"
$script:FkTgt = 'BETA'; $cmbDrive.Text = 'BETA'
$ch2 = Get-PrecompFieldsOwnerChange
$t2 = Get-PrecompOwnerLogText $ch2
$cmbDrive.Text = 'ALPHA'
$c3c = ($ch2 -and $t2 -ceq "Précompensation recalculée avant l'écriture : les valeurs affichées avaient été préparées pour le lecteur ALPHA pour le lecteur cible BETA, et cette écriture est faite par le lecteur BETA pour le lecteur cible BETA.")
Set-PrecompFieldsOwner -Unknown
$c3c = ($c3c -and -not $script:PrecompFieldsOwner.Known -and $null -eq (Get-PrecompFieldsOwnerChange))
Chk 'C3c' $c3c "autre lecteur qui ecrit : changement (« $t2 ») ; proprietaire inconnu (configuration relue) : aucun changement"
Set-PrecompFieldsOwner; $cp = Get-PrecompFieldsOwnerCopy
$script:FkTgt = ''; Set-PrecompFieldsOwner
$mid = (-not [string]$script:PrecompFieldsOwner.Tgt)
Restore-PrecompFieldsOwner $cp
$r1 = ($script:PrecompFieldsOwner.Known -and [string]$script:PrecompFieldsOwner.Tgt -ceq 'BETA')
Restore-PrecompFieldsOwner $null
Chk 'C3d' ($mid -and $r1 -and -not $script:PrecompFieldsOwner.Known) 'copie gardee avec les champs puis retablie avec eux ; retablissement sans copie : inconnu'
# C3-g : branchement dans Start-ImageWrite (texte de la fonction, rien n est execute)
$a140 = Get-Ast (Join-Path $mods '140-fn-ecriture.ps1')
$fsw = @($a140.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Start-ImageWrite' }, $false))[0].Extent.Text
$fst = @($a140.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Set-TargetDriveFromUi' }, $false))[0].Extent.Text
$c3g = ($fsw.Contains('$pfo = if ($pAuto) { Get-PrecompFieldsOwnerChange } else { $null }') -and $fsw.Contains('Append-Log (Get-PrecompOwnerLogText $pfo)') -and
        $fsw.Contains('} elseif ($tgtDrive -and $tc.Count -gt 0) {') -and $fsw.Contains('if ($txtWPrecomp.Text.Trim() -ne [string]$tc[0].Spec') -and
        $fst.Contains("if ([bool]`$b -and `$b -ne 'quality') { Update-TargetDriveUi; return }"))
Chk 'C3g' $c3g 'Start-ImageWrite : recalcul quand le couple change, garde de la rc1 gardee sinon ; Set-TargetDriveFromUi : garde « operation en cours »'
# C3-b : liste « lecteur cible » changee pendant un controle d ecriture : choix memorise inchange, liste remise
$cmbWTarget = New-Object System.Windows.Forms.ComboBox
[void]$cmbWTarget.Items.Add('(même lecteur)'); [void]$cmbWTarget.Items.Add('BETA'); $cmbWTarget.SelectedIndex = 0
$script:SettingSync = $false; $script:TargetDrives = @{ 'ALPHA' = 'BETA' }; $script:UpdTgtUi = 0
$script:FkBusy = 'check'
Set-TargetDriveFromUi
$c3k = ([string]$script:TargetDrives['ALPHA'] -ceq 'BETA' -and $script:UpdTgtUi -eq 1)
$script:FkBusy = ''
Chk 'C3k' $c3k "pendant un controle d ecriture : lecteur cible memorise inchange (BETA), liste remise ($($script:UpdTgtUi) appel)"
# C3-j : toutes les affectations de $txtWPrecomp.Text et $txtWPrecomp1.Text de tous les modules (arbre syntaxique)
$owners = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Sort-Object Name)) {
    $as = (Get-Ast $f.FullName).FindAll({ param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] -and $x.Left.Extent.Text -match '^\$txtWPrecomp1?\.Text$' }, $true)
    foreach ($a in $as) {
        $p = $a.Parent
        while ($p -and -not ($p -is [System.Management.Automation.Language.FunctionDefinitionAst])) { $p = $p.Parent }
        $nm = if ($p) { $p.Name } else { "(module $($f.Name))" }
        $owners[$nm] = $p
    }
}
$known = @('Set-Defaults', 'Load-Config', 'Set-PrecompFields', 'Update-PrecompForImage', 'Resolve-OldCalibrations', 'Restore-CalibState', 'Set-LevelFields', 'Complete-LevelCalib', 'Complete-DiskMeasure', 'Restore-WriteTabState')
$bad = @(); $noOwn = @()
foreach ($n in @($owners.Keys)) {
    if ($known -notcontains $n) { $bad += $n; continue }
    $tx = $owners[$n].Extent.Text
    if (-not ($tx.Contains('Set-PrecompFieldsOwner') -or $tx.Contains('Restore-PrecompFieldsOwner'))) { $noOwn += $n }
}
Chk 'C3j' ($bad.Count -eq 0 -and $noOwn.Count -eq 0 -and $owners.Count -ge 8) "fonctions qui ecrivent les champs : $((@($owners.Keys) | Sort-Object) -join ', ') ; hors liste : $(if ($bad.Count) { $bad -join ', ' } else { 'aucune' }) ; sans proprietaire pose : $(if ($noOwn.Count) { $noOwn -join ', ' } else { 'aucune' })"

# =====================================================================================================================
'--- C51 : pistes des zones corrigees, correction retiree'
Reset-Fk
$orig = @{ 0 = '0=40:40=32:70=24'; 1 = '0=38:40=30:70=22' }
$dm = @{}; for ($c = 20; $c -le 34; $c++) { $dm[$c] = $(if ($c -le 27) { -6 } else { -3 }) }
$zOk = @{ H = 0; C0 = 20; C1 = 34; State = 'ok'; Dz = 0; DzMap = $dm }
$zPend = @{ H = 0; C0 = 50; C1 = 54; State = 'pending'; Dz = -5 }
$rep = @{ Round = 1; Zones = @($zOk, $zPend); HeadPrecompOrig = @{ 0 = $orig[0]; 1 = $orig[1] }; HeadPrecomp = @{ 0 = (Get-WriteZoneSpec $orig[0] @($zOk)); 1 = $orig[1] } }
$zd = Get-TargetWriteZoneDz $rep 0
$zc = Get-TargetWriteZoneCyls $rep 0
$okd = ($zd.Count -eq 15 -and [int]$zd[20] -eq -6 -and [int]$zd[27] -eq -6 -and [int]$zd[28] -eq -3 -and [int]$zd[34] -eq -3 -and -not $zd.ContainsKey(50) -and (Get-TargetWriteZoneDz $rep 1).Count -eq 0 -and @($zc).Count -eq 20)
Chk 'C51a' $okd "correction ecrite par cylindre (profil final - profil d origine) : $($zd.Count) cylindres de la zone gardee (-6 puis -3), zone en attente exclue ; cylindres exclus d avant : $(@($zc).Count)"
# Modele : piste hors zone e = O - D + bruit ; piste de zone ecrite avec W + Dz : e = O - D + Dz + bruit ; zone en attente :
# valeur quelconque (+40). Estimation attendue : D (ecart vrai), sans les fonctions testees
function New-ZoneCase([int]$o0, [double]$dTrue, $dzMap, [int[]]$pend) {
    $add = @{ 0 = @{}; 1 = @{} }
    foreach ($c in @($dzMap.Keys)) { $add[0][[int]$c] = [double]$dzMap[$c] }
    foreach ($c in $pend) { $add[0][$c] = 40.0 }
    return (New-FkRead @{ 0 = ($o0 - $dTrue); 1 = 1.0 } $GB 80 @(0, 1) $add)
}
$mem = New-FkMem -o0 3
$mem.H['0'].Zones = $zc; $mem.H['0'].ZoneDz = $zd
$rb = New-ZoneCase 3 -8.0 $zd @(50, 51, 52, 53, 54)
$ev = Get-TargetRecalReadback $mem $rb 0 $AT 'BETA' 'BETA'
$h0 = $ev.Heads['0']
$memOld = New-FkMem -o0 3; $memOld.H['0'].Zones = $zc
$evOld = Get-TargetRecalReadback $memOld $rb 0 $AT 'BETA' 'BETA'
# Signe oppose (e + Dz) calcule a la main : 60 pistes a 11 +/- 1, 15 a 11 - 12 et 11 - 6 : mediane 10,5, estimation -7,5
$wrong = New-Object System.Collections.Generic.List[double]
for ($c = 0; $c -lt 80; $c++) { if ($c -ge 50 -and $c -le 54) { continue }; $e = 11.0 + (($c % 5) - 2) * 0.5; if ($zd.ContainsKey($c)) { $e += 2 * [double]$zd[$c] }; $wrong.Add($e) }
$wa = $wrong.ToArray(); [array]::Sort($wa); $wm = ($wa[37])
# Signe oppose par le code (cloture de l etape 2) : memoire dont ZoneDz est de signe inverse, l estimation s ecarte de l ecart vrai
$memInv = New-FkMem -o0 3; $memInv.H['0'].Zones = $zc; $memInv.H['0'].ZoneDz = @{}; foreach ($q in @($zd.Keys)) { $memInv.H['0'].ZoneDz[[int]$q] = -[double]$zd[$q] }
$evInv = Get-TargetRecalReadback $memInv $rb 0 $AT 'BETA' 'BETA'
Chk 'C51b' ((Near ([double]$h0.Est) -8.0) -and [int]$h0.N -eq 75 -and [int]$h0.NZ -eq 15 -and (Near ([double]$evOld.Heads['0'].Est) -8.0) -and [int]$evOld.Heads['0'].N -eq 60 -and [int]$evOld.Heads['0'].NZ -eq 0 -and -not (Near (3 - $wm) -8.0) -and -not (Near ([double]$evInv.Heads['0'].Est) -8.0) -and [int]$evInv.Heads['0'].NZ -eq 15) "ecart vrai -8 : estimation $($h0.Est) sur $($h0.N) pistes dont $($h0.NZ) de zone ; memoire sans ZoneDz : $($evOld.Heads['0'].Est) sur $($evOld.Heads['0'].N) pistes ; signe oppose : $(3 - $wm) a la main, $($evInv.Heads['0'].Est) par le code"
# Propriete : 24 jeux tires (Park-Miller) : O de -5 a 5, ecart vrai de -8 a 8 au demi-ns, zone de 5 a 30 cylindres, correction
# par cylindre de -8 a 0 ; estimation = ecart vrai a 1e-6 pres ; zone ecrite par la vraie Get-WriteZoneSpec
[long]$x = 7919; $allOk = $true; $worst = ''
for ($i = 0; $i -lt 24; $i++) {
    $x = ($x * 48271) % 2147483647; $o0 = [int]($x % 11) - 5
    $x = ($x * 48271) % 2147483647; $dt = ([int]($x % 33) - 16) / 2.0
    $x = ($x * 48271) % 2147483647; $c0 = 5 + [int]($x % 30)
    $x = ($x * 48271) % 2147483647; $len = 5 + [int]($x % 26)
    $m2 = @{}; for ($c = $c0; $c -lt [math]::Min(80, $c0 + $len); $c++) { $x = ($x * 48271) % 2147483647; $m2[$c] = -[int]($x % 9) }
    $z2 = @{ H = 0; C0 = $c0; C1 = [math]::Min(79, $c0 + $len - 1); State = 'ok'; Dz = 0; DzMap = $m2 }
    $rp2 = @{ Round = 1; Zones = @($z2); HeadPrecompOrig = @{ 0 = $orig[0]; 1 = $orig[1] }; HeadPrecomp = @{ 0 = (Get-WriteZoneSpec $orig[0] @($z2)); 1 = $orig[1] } }
    $mm = New-FkMem -o0 $o0; $mm.H['0'].Zones = Get-TargetWriteZoneCyls $rp2 0; $mm.H['0'].ZoneDz = Get-TargetWriteZoneDz $rp2 0
    $ee = Get-TargetRecalReadback $mm (New-ZoneCase $o0 $dt $mm.H['0'].ZoneDz @()) 0 $AT 'BETA' 'BETA'
    if (-not (Near ([double]$ee.Heads['0'].Est) $dt) -or [int]$ee.Heads['0'].N -ne 80) { $allOk = $false; $worst = "jeu $i : O $o0, ecart $dt, estimation $($ee.Heads['0'].Est), $($ee.Heads['0'].N) pistes" }
}
Chk 'C51c' $allOk "propriete sur 24 jeux : estimation = ecart vrai, toutes les pistes comptees $(if ($worst) { "($worst)" })"
# Fenetre de la proposition : ligne par tete des pistes de zone comptees
$script:LastTargetWrites['ALPHA>BETA'] = $mem
$script:ConfirmAns = $false
$of = Invoke-TargetRecalOffer @{ Kind = 'measure'; Health = 0; At = $AT; Ctx = @{ Drive = 'BETA'; Heads = '0+1'; Revs = 3 } } $rb
$wt = [string]$script:ConfirmArgs.Text
Chk 'C51d' ($of -ceq 'declined' -and $wt.Contains('Tête 0 : 15 piste(s) des zones corrigées comptée(s), leur correction retirée.') -and @([regex]::Matches($wt, 'des zones corrigées comptée')).Count -eq 1) "proposition ($of) : ligne de la tete 0 dans la fenetre"
# Configuration : zoneDz ecrit et relu ; memoire sans zone : pas de cle
$script:LastTargetWrites = @{ 'ALPHA>BETA' = $mem }
$j = (Export-LastTargetWrites) | ConvertTo-Json -Depth 8
$ii = Import-LastTargetWrites ($j | ConvertFrom-Json)
$zr = $script:LastTargetWrites['ALPHA>BETA'].H['0'].ZoneDz
# Correction de tete entiere (Get-WriteHeadZones, 170 : Head = $true) : jamais retiree, cylindres exclus comme en rc1
$zHd = @{ H = 0; C0 = 0; C1 = 79; State = 'ok'; Head = $true; Dz = -10; DzMap = @{} }
$zOk1 = @{ H = 1; C0 = 20; C1 = 34; State = 'ok'; Dz = 0; DzMap = $dm }
$repH = @{ Round = 1; Zones = @($zHd, $zOk, $zOk1); HeadPrecompOrig = @{ 0 = $orig[0]; 1 = $orig[1] }; HeadPrecomp = @{ 0 = '0=30:40=22:70=14'; 1 = (Get-WriteZoneSpec $orig[1] @($zOk1)) } }
$zdH0 = Get-TargetWriteZoneDz $repH 0; $zdH1 = Get-TargetWriteZoneDz $repH 1; $zcH0 = Get-TargetWriteZoneCyls $repH 0
$memH = New-FkMem -o0 3; $memH.H['0'].Zones = $zcH0; $memH.H['0'].ZoneDz = $zdH0
$evH = Get-TargetRecalReadback $memH (New-FkRead @{ 0 = 11.0; 1 = 1.0 } $GB) 0 $AT 'BETA' 'BETA'
Chk 'C51f' ($zdH0.Count -eq 0 -and $zdH1.Count -eq 15 -and @($zcH0).Count -eq 80 -and [int]$evH.Heads['0'].NZ -eq 0 -and [int]$evH.Heads['0'].N -eq 0) "tete 0 corrigee en entier (-10 ns) et zone locale 20-34 : $($zdH0.Count) cylindre(s) a correction retiree (0), $(@($zcH0).Count) exclus (80), relecture : $($evH.Heads['0'].N) piste(s) comptee(s) ; tete 1, zone locale seule : $($zdH1.Count) (15)"
Chk 'C51e' ([int]$ii.N -eq 1 -and $zr.Count -eq 15 -and [int]$zr[20] -eq -6 -and [int]$zr[34] -eq -3 -and $script:LastTargetWrites['ALPHA>BETA'].H['1'].ZoneDz.Count -eq 0 -and $j.Contains('"zoneDz"') -and @([regex]::Matches($j, '"zoneDz"')).Count -eq 1) 'configuration : correction des zones ecrite pour la tete qui en a, relue'

# =====================================================================================================================
'--- C52 : relectures oubliees sans etre supprimees'
Reset-Fk
function New-FkItem([string]$id, [double]$est, [string]$read, [string]$brand = '', [int]$nr = 1) { return @{ WriteId = $id; Date = '01/12/2026 10:00'; Est = $est; Tracks = 80; NR = $nr; Read = $read; K = 0.74; Brand = $brand } }
$its = @((New-FkItem 'W1' -6.0 '2026-12-01 10:00:00'), (New-FkItem 'W2' -4.0 '2026-12-05 10:00:00'), (New-FkItem 'W3' -2.0 '2026-12-10 10:00:00'))
$sel = Select-TargetRecalItems $its '2026-12-06 00:00:00'
$c52a = (@($sel.Items).Count -eq 1 -and [string]$sel.Items[0].WriteId -ceq 'W3' -and [int]$sel.Old -eq 2 -and (Near (Get-TargetRecalNs $its '2026-12-06 00:00:00') (Get-TargetRecalNs @($its[2]))) -and (Near (Get-TargetRecalNs $its '') (Get-TargetRecalNs $its)) -and @((Select-TargetRecalItems $its '').Items).Count -eq 3)
Chk 'C52a' $c52a "relectures d avant le 06/12 non comptees : 1 sur 3 ($(Get-TargetRecalNs $its '2026-12-06 00:00:00') ns contre $(Get-TargetRecalNs $its) ns) ; sans date : toutes"
foreach ($h in 0, 1) { $script:TargetRecal["ALPHA>BETA|std_h$h"] = @{ Ns = (Get-TargetRecalNs $its); N = 3; Items = $its; XDate = $XD; XKey = "std_h$h"; Calc = $script:CalibCalc; At = '2026-12-10 10:00:00' } }
$script:TargetRecal['ALPHA>GAMMA|std_h0'] = @{ Ns = -3.0; N = 1; Items = @((New-FkItem 'W9' -4.0 '2026-12-01 10:00:00')); XDate = $XD; XKey = 'std_h0'; Calc = $script:CalibCalc; At = '2026-12-01 10:00:00' }
$now = [datetime]::ParseExact('2026-12-20 09:30:00', 'yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)
$stt = Set-TargetRecalSince 'ALPHA' 'BETA' $now
$c52b = ($stt -ceq '2026-12-20 09:30:00' -and [string]$script:TargetRecalSince['ALPHA>BETA'] -ceq $stt -and (Near ([double]$script:TargetRecal['ALPHA>BETA|std_h0'].Ns) 0) -and @($script:TargetRecal['ALPHA>BETA|std_h0'].Items).Count -eq 3 -and (Near ([double]$script:TargetRecal['ALPHA>GAMMA|std_h0'].Ns) -3.0))
Chk 'C52b' $c52b 'geste « Oublier » : date posee pour le couple, recalage 0, trois relectures gardees (historique) ; autre couple inchange'
$wf = @{ Apply = $true; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; Brand = '' }
$xc = @(@{ Date = $XD; Head = 0; Spec = '0=60:40=44:70=36' }, @{ Date = $XD; Head = 1; Spec = '0=58:40=42:70=34' })
$pl = Get-TargetRecalPlan @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' } $wf $xc $true
$sum = Get-TargetRecalSummaryText 'ALPHA' 'BETA' 'std'
Chk 'C52c' (-not $pl.Used -and (Near ([double]$pl.O[0]) 0) -and [string]$pl.Text -ceq '' -and $sum -ceq "Recalage de la courbe croisée ALPHA → BETA (Standard 2 us) : relectures d'avant le 20/12/2026 non comptées, aucune relecture depuis.") "ecriture suivante : aucun recalage ; resume : « $sum »"
# Relecture apres la date d une ecriture deja relue avant (W3) : son estimation repart de cette relecture seule
$m3 = New-FkMem -id 'W3' -at '2026-12-10 09:00:00'
$ev3 = Get-TargetRecalReadback $m3 (New-FkRead @{ 0 = 1.0; 1 = 1.0 } $GB) 0 $now 'BETA' 'BETA'
$up = Get-TargetRecalUpdate 'ALPHA' 'BETA' $m3 $ev3 $now.AddMinutes(5)   # tableau protege par la virgule : pas de @()
$u0 = @($up | Where-Object { [int]$_.Head -eq 0 })[0]
$hit = @($u0.New.Items | Where-Object { [string]$_.WriteId -ceq 'W3' })[0]
$c52d = ($hit -and [int]$hit.NR -eq 1 -and (Near ([double]$hit.Est) ([double]$ev3.Heads['0'].Est) 0.01) -and @($u0.New.Items).Count -eq 3 -and (Near ([double]$u0.New.Ns) (Get-TargetRecalNs @($hit))))
Chk 'C52d' $c52d "relecture de W3 apres la date : estimation $($hit.Est) (cette relecture seule, NR $($hit.NR)), recalage $($u0.New.Ns) ns sur elle seule ; historique de 3 ecritures"
$script:TargetRecal["ALPHA>BETA|std_h0"] = $u0.New
$sum2 = Get-TargetRecalSummaryText 'ALPHA' 'BETA' 'std'
Chk 'C52e' ($sum2.Contains('1 relecture(s)') -and $sum2.Contains("Relectures d'avant le 20/12/2026 non comptées.")) "resume apres une relecture : « $sum2 »"
$rs = Export-TargetRecalSince
$jr = $rs | ConvertTo-Json -Depth 4
$script:TargetRecalSince = @{}
$ri = Import-TargetRecalSince ($jr | ConvertFrom-Json)
$rb2 = Import-TargetRecalSince ('{"ALPHA>BETA":"2026-12-20 09:30:00","pas une cle":"2026-12-20 09:30:00","ALPHA>GAMMA":"illisible"}' | ConvertFrom-Json)
$script:Lang = 'en'; $le = (T "Recalage de la courbe croisée {0} → {1} : relectures d'avant le {2} non comptées."); $ce = (T "Après une réparation ou un réglage du lecteur {0}, oubliez les relectures passées : le recalage repartira des prochaines relectures, et l'historique reste gardé."); $ae = (T 'Oublier les relectures passées'); $script:Lang = 'fr'
Chk 'C52f' ([int]$ri.N -eq 1 -and [int]$rb2.N -eq 1 -and [int]$rb2.Bad -eq 2 -and [string]$script:TargetRecalSince['ALPHA>BETA'] -ceq '2026-12-20 09:30:00' -and $le -ceq 'Cross-curve adjustment {0} → {1}: read-backs before {2} not counted.' -and $ae -ceq 'Forget past read-backs' -and $ce.StartsWith('After a repair or a mechanical alignment of drive {0}, forget past read-backs: the adjustment will start again')) "configuration : aller-retour, 2 entrees illisibles ignorees ; textes anglais"

# =====================================================================================================================
'--- C57 : recalage par marque de disquettes'
Reset-Fk
$itb = @((New-FkItem 'W1' -6.0 '2026-12-01 10:00:00' 'KAO'), (New-FkItem 'W2' -2.0 '2026-12-05 10:00:00' 'SONY'), (New-FkItem 'W3' -5.0 '2026-12-10 10:00:00' ' kao '))
$sk = Select-TargetRecalItems $itb '' 'KAO'
$ss = Select-TargetRecalItems $itb '' 'SONY'
Chk 'C57a' (@($sk.Items).Count -eq 2 -and [string]$sk.Brand -ceq 'KAO' -and @($ss.Items).Count -eq 3 -and [string]$ss.Brand -ceq '' -and @((Select-TargetRecalItems $itb '' '').Items).Count -eq 3) 'deux relectures KAO (casse et espaces ignores) : elles seules ; une seule SONY : toutes'
foreach ($h in 0, 1) { $script:TargetRecal["ALPHA>BETA|std_h$h"] = @{ Ns = (Get-TargetRecalNs $itb); N = 3; Items = $itb; XDate = $XD; XKey = "std_h$h"; Calc = $script:CalibCalc; At = '2026-12-10 10:00:00' } }
$pk = Get-TargetRecalPlan @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' } @{ Apply = $true; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; Brand = 'KAO' } $xc $true
$ps = Get-TargetRecalPlan @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' } @{ Apply = $true; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; Brand = 'SONY' } $xc $true
$p0 = Get-TargetRecalPlan @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' } @{ Apply = $true; Src = @{ 0 = 'mesure'; 1 = 'mesure' } } $xc $true
# Etape 12t : KAO part de toutes les disquettes : 0,9 x (-13/3 + 6/7 x (-5,5 + 13/3)) = -4,8 ; nombre de toutes les relectures
$c57b = ((Near ([double]$pk.O[0]) -4.8) -and [string]$pk.BrandText -ceq 'Recalage des disquettes KAO : celui de toutes les disquettes, rapproché des 2 relecture(s) de cette marque.' -and [int]$pk.Reads -eq 3 -and
         (Near ([double]$ps.O[0]) (Get-TargetRecalNs $itb)) -and (Near ([double]$ps.O[0]) -3.9) -and [string]$ps.BrandText -ceq '' -and (Near ([double]$p0.O[0]) ([double]$script:TargetRecal['ALPHA>BETA|std_h0'].Ns)) -and [string]$p0.BrandText -ceq '')
$script:Lang = 'en'; $bt = (T 'Recalage des disquettes {1} : celui de toutes les disquettes, rapproché des {0} relecture(s) de cette marque.'); $script:Lang = 'fr'
Chk 'C57b' ($c57b -and $bt -ceq 'Adjustment for {1} disks: that of all disks, moved towards the {0} read-back(s) of this brand.') "KAO : $($pk.O[0]) ns (« $($pk.BrandText) ») ; SONY : $($ps.O[0]) ns, toutes ; sans marque : $($p0.O[0]) ns, valeur du magasin"
$mb = New-FkMem -id 'W4' -at '2026-12-11 09:00:00'; $mb.Brand = 'KAO'
$evb = Get-TargetRecalReadback $mb (New-FkRead @{ 0 = 1.0; 1 = 1.0 } $GB) 0 $now 'BETA' 'BETA'
$ub = Get-TargetRecalUpdate 'ALPHA' 'BETA' $mb $evb $now
$nb = @(@($ub | Where-Object { [int]$_.Head -eq 0 })[0].New.Items | Where-Object { [string]$_.WriteId -ceq 'W4' })[0]
$script:TargetRecal['ALPHA>BETA|std_h0'] = @($ub | Where-Object { [int]$_.Head -eq 0 })[0].New
$jt = (Export-TargetRecal) | ConvertTo-Json -Depth 8
$it2 = Import-TargetRecal ($jt | ConvertFrom-Json)
$rbr = @($script:TargetRecal['ALPHA>BETA|std_h0'].Items | ForEach-Object { [string]$_.Brand }) -join ','
Chk 'C57c' ($nb -and [string]$nb.Brand -ceq 'KAO' -and $rbr -ceq 'KAO,SONY, kao ,KAO' -and [int]$it2.Bad -eq 0) "marque de l ecriture relue gardee ($($nb.Brand)) ; configuration : $rbr"

# =====================================================================================================================
'--- C53 : decalage corrigible'
Reset-Fk
$rd = New-FkRead @{ 0 = 6.0; 1 = -4.0 } $GB
$rd['12.0'].Ooc = 0.7; $rd['13.0'].Weak = $true
$of = Get-ReadOffset $rd 'BETA'
$evo = Get-TargetRecalReadback (New-FkMem) $rd 0 $AT 'BETA' 'BETA'
$tx = Get-ReadOffsetText $of
$sg = '+0.0;-0.0;0.0'
$exp = "Décalage corrigible : tête 0 $((6.0).ToString($sg, [System.Globalization.CultureInfo]::CurrentCulture)) ns, tête 1 $((-4.0).ToString($sg, [System.Globalization.CultureInfo]::CurrentCulture)) ns (signe + : précompensation trop forte)."
Chk 'C53a' ([string]$of.Fam -ceq 'std' -and (Near ([double]$of.H[0].Med) 6.0) -and (Near ([double]$of.H[1].Med) -4.0) -and [int]$of.H[0].N -eq 78 -and (Near ([double]$of.H[0].Med) ([double]$evo.Heads['0'].Med)) -and (Near ([double]$of.H[1].Med) ([double]$evo.Heads['1'].Med)) -and $tx -ceq $exp) "decalage +6 / -4 (mediane de l estimation d une relecture : $($evo.Heads['0'].Med) / $($evo.Heads['1'].Med)) ; « $tx »"
$sk3 = @{}; for ($c = 0; $c -lt 40; $c++) { $sk3["$c.0"] = $true }
$ad2 = @{}; for ($c = 0; $c -le 40; $c++) { $ad2[$c] = 30.0 }
$rd2 = New-FkRead @{ 0 = 6.0; 1 = -4.0 } $GB 80 @(0, 1) @{ 0 = $ad2 }
$of2 = Get-ReadOffset $rd2 'BETA' $sk3
$of2n = Get-ReadOffset $rd2 'BETA'
$of1 = Get-ReadOffset (New-FkRead @{ 0 = 6.0; 1 = -4.0 } $GB 80 @(0)) 'BETA'
# C53c (C5.8 n 59) : gain de lecture par tete, ligne « Gain de lecture » de l export ; attendu ecrit d apres la regle
$gE0 = 2 * [math]::Max([double]$script:ContentAsymSRelMin, [math]::Min([double]$script:ContentAsymSRelMax, 0.70))
$gE1 = 2 * [math]::Max([double]$script:ContentAsymSRelMin, [math]::Min([double]$script:ContentAsymSRelMax, 0.80))
$cc = [System.Globalization.CultureInfo]::CurrentCulture
$gt = Get-ReadGainText $of
$gtA = Get-ReadGainText (Get-ReadOffset $rd 'ALPHA')
$script:Lang = 'en'; $gtE = Get-ReadGainText $of; $script:Lang = 'fr'
$gtX = Get-ReadGainText @{ Fam = ''; H = @{} }
$expG = "tête 0 : $($gE0.ToString('0.00', $cc)) (d'après la mesure sur l'image) ; tête 1 : $($gE1.ToString('0.00', $cc)) (d'après la mesure sur l'image)"
$expA = "tête 0 : $(([double]$script:AsymExpGainFallback).ToString('0.00', $cc)) (valeur par défaut) ; tête 1 : $(([double]$script:AsymExpGainFallback).ToString('0.00', $cc)) (valeur par défaut)"
$expE = "head 0: $($gE0.ToString('0.00', [System.Globalization.CultureInfo]::InvariantCulture)) (from the measurement on the image); head 1: $($gE1.ToString('0.00', [System.Globalization.CultureInfo]::InvariantCulture)) (from the measurement on the image)"
Chk 'C53c' ($gt -ceq $expG -and $gtA -ceq $expA -and $gtE -ceq $expE -and $gtX -ceq '') "lecteur cible mesure : « $gt » ; lecteur sans mesure sur l image : « $gtA » ; anglais : « $gtE » ; sans famille : vide"
$t1 = Get-ReadOffsetText $of1
$script:Lang = 'en'; $t1e = Get-ReadOffsetText $of1; $tee = Get-ReadOffsetText $of; $script:Lang = 'fr'
Chk 'C53b' ([int]$of2.H[0].N -eq 40 -and (Near ([double]$of2.H[0].Med) 6.0) -and -not (Near ([double]$of2n.H[0].Med) 6.0) -and [int]$of1.H[1].N -eq 0 -and $t1.EndsWith('ns, tête 1 non mesuré (signe + : précompensation trop forte).') -and $t1e.EndsWith('ns, head 1 not measured (+ sign: precompensation too strong).') -and $tee -ceq 'Correctable offset: head 0 +6.0 ns, head 1 -4.0 ns (+ sign: precompensation too strong).' -and (Get-ReadOffsetText (Get-ReadOffset @{} 'BETA')) -ceq '') "pistes ecartees hors du calcul ($($of2.H[0].N) pistes) ; tete 1 non lue : « $t1 » ; anglais : « $tee »"
# C53d (etape 4, reste 2 de l etape 2) : memoire de C51 ($mem : recalage O = 3 sur la tete 0, zone gardee 20-34 corrigee de
# -6 puis -3 ns, zone en attente 50-54 ; relecture $rb : ecart vrai -8, donc ecart relu hors zone 3 - (-8) = 11 ns sur la
# tete 0, 1 ns sur la tete 1). Attendus ecrits d apres la regle : 80 - 5 = 75 pistes comptees dont 15 de zone, mediane 11 ;
# memoire de la tete entiere ($memH, C51f) : aucune piste de la tete 0
$ofZ = Get-ReadOffset $rb 'BETA' $null $mem
$evZ = Get-TargetRecalReadback $mem $rb 0 $AT 'BETA' 'BETA'
$ofZ0 = Get-ReadOffset $rb 'BETA'
$rbH = New-FkRead @{ 0 = 11.0; 1 = 1.0 } $GB
$ofH = Get-ReadOffset $rbH 'BETA' $null $memH
$evH2 = Get-TargetRecalReadback $memH $rbH 0 $AT 'BETA' 'BETA'
$c53d = ((Near ([double]$ofZ.H[0].Med) 11.0) -and (Near ([double]$ofZ.H[0].Med) ([double]$evZ.Heads['0'].Med)) -and [int]$ofZ.H[0].N -eq 75 -and [int]$ofZ.H[0].N -eq [int]$evZ.Heads['0'].N -and
         [int]$ofZ.H[0].NZ -eq 15 -and [int]$ofZ.H[0].NZ -eq [int]$evZ.Heads['0'].NZ -and [int]$ofZ.H[0].NX -eq 5 -and (Near ([double]$ofZ.H[1].Med) ([double]$evZ.Heads['1'].Med)) -and [int]$ofZ.H[1].NZ -eq 0 -and
         [int]$ofZ0.H[0].N -eq 80 -and [int]$ofZ0.H[0].NZ -eq 0 -and [int]$ofZ0.H[0].NX -eq 0 -and [string]$ofZ0.MemDate -ceq '' -and
         [int]$ofH.H[0].N -eq 0 -and $null -eq $ofH.H[0].Med -and [int]$ofH.H[0].NX -eq 80 -and [int]$evH2.Heads['0'].N -eq 0 -and (Near ([double]$ofH.H[1].Med) ([double]$evH2.Heads['1'].Med)))
$cc = [System.Globalization.CultureInfo]::CurrentCulture
$txZ = Get-ReadOffsetText $ofZ; $txZ0 = Get-ReadOffsetText $ofZ0; $txH = Get-ReadOffsetText $ofH
$script:Lang = 'en'; $txZe = Get-ReadOffsetText $ofZ; $script:Lang = 'fr'
$expZ = "Décalage corrigible : tête 0 $((11.0).ToString($sg, $cc)) ns, tête 1 $((1.0).ToString($sg, $cc)) ns (signe + : précompensation trop forte). Disquette reconnue (écriture du 22/11/2026 10:00), pistes comptées comme pour le recalage : 15 piste(s) des zones corrigées, leur correction retirée ; 5 piste(s) d'une correction de tête entière ou d'une zone non gardée écartée(s)."
$expH = "Décalage corrigible : tête 0 non mesuré, tête 1 $((1.0).ToString($sg, $cc)) ns (signe + : précompensation trop forte). Disquette reconnue (écriture du 22/11/2026 10:00), pistes comptées comme pour le recalage : 80 piste(s) d'une correction de tête entière ou d'une zone non gardée écartée(s)."
$expZe = 'Correctable offset: head 0 +11.0 ns, head 1 +1.0 ns (+ sign: precompensation too strong). Disk recognised (write of 22/11/2026 10:00), tracks counted as for the adjustment: 15 track(s) from corrected zones, their correction removed; 5 track(s) from a whole-head correction or from a zone not kept, left out.'
Chk 'C53d' ($c53d -and $txZ -ceq $expZ -and $txH -ceq $expH -and $txZe -ceq $expZe -and -not $txZ0.Contains('Disquette reconnue')) "avec la memoire : tete 0 $($ofZ.H[0].Med) ns sur $($ofZ.H[0].N) pistes ($($ofZ.H[0].NZ) de zone, $($ofZ.H[0].NX) ecartees), ecart median du recalage $($evZ.Heads['0'].Med) sur $($evZ.Heads['0'].N) ; sans memoire : $($ofZ0.H[0].Med) sur $($ofZ0.H[0].N) (zones brutes) ; tete entiere : $($ofH.H[0].N) piste ; « $txZ »"

# =====================================================================================================================
'--- C54 : memoires par couple, disquette reconnue (D8-l)'
Reset-Fk
function Write-FkScp([string]$path, $tracks, [int]$revs) {
    # SCP minimal (comme logic-qualite-serie) : en-tete de 16 octets, table de 168 decalages, par piste « TRK », numero, puis
    # par tour duree (tics de 25 ns), nombre d intervalles et decalage des donnees ; mots de 16 bits, poids fort d abord
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 83; $hd[1] = 67; $hd[2] = 80; $hd[5] = [byte]$revs; $hd[8] = 1
    $bw.Write($hd)
    $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $offs[[int]$tn] = [int]$ms.Position
        $list = $tracks[$tn]
        $bw.Write([byte[]]@(84, 82, 75, [byte]$tn))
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
function New-FkRev([long]$seed, [int]$cell = 2000) {
    $nb = 500; $nd = 20000; $n = 2 * $nb + $nd
    $f = [int[]]::new($n)
    for ($i = 0; $i -lt $nb; $i++) { $f[$i] = 2 * $cell; $f[$n - 1 - $i] = 2 * $cell }
    [long]$x = $seed
    for ($i = 0; $i -lt $nd; $i++) { $x = ($x * 48271) % 2147483647; $f[$nb + $i] = $cell * (2 + [int]($x % 3)) }
    return , $f
}
function New-FkDisk([string]$name, [long]$disk, [int]$nTracks) {
    $t = @{}
    for ($tn = 0; $tn -lt $nTracks; $tn++) { $r = New-FkRev ($disk * 1000 + 7 * $tn + 1); $t[$tn] = @($r, $r, $r) }
    $p = Join-Path $here $name; Write-FkScp $p $t 3; return $p
}
function Get-FkMetrics($tracks) { $m = @{}; foreach ($tn in @($tracks.Keys)) { $m["$([math]::Floor($tn / 2)).$($tn % 2)"] = Get-TrackMetrics $tracks[$tn] }; return $m }
$pA = New-FkDisk 'disque-a.scp' 11 4; $pB = New-FkDisk 'disque-b.scp' 23 4
$tA = Read-ScpFile $pA -IdxJoin; $mA = Get-FkMetrics $tA
$tB = Read-ScpFile $pB -IdxJoin; $mB = Get-FkMetrics $tB
# Update-TargetWriteFp : premier controle, puis passe qui relit la piste de l empreinte (autre flux : empreinte reprise)
$script:TargetWritePending = New-FkMem -id 'WA'
Update-TargetWriteFp @{ Round = 0; State = $mA; IpfProt = $null } @(@{ Path = $pA; Tracks = $tA })
$fpA = [string[]]@($script:TargetWritePending.Fp)
$c54a = ($fpA.Count -eq 8 -and [int]$script:TargetWritePending.FpTn -eq 0 -and [double]$script:TargetWritePending.FpCell -gt 1900)
Update-TargetWriteFp @{ Round = 1; State = $mA; IpfProt = $null } @(@{ Path = $pB; Tracks = @{ 1 = $tB[1] } })
$same1 = ((@($script:TargetWritePending.Fp) -join ',') -ceq ($fpA -join ','))
Update-TargetWriteFp @{ Round = 1; State = $mA; IpfProt = $null } @(@{ Path = $pB; Tracks = $tB })
$fpB = [string[]]@($script:TargetWritePending.Fp)
$script:TargetWritePending = New-FkMem -id 'WP'
Update-TargetWriteFp @{ Round = 0; State = $mA; IpfProt = @{ '0.0' = $true } } @(@{ Path = $pA; Tracks = $tA })
$c54a = ($c54a -and $same1 -and $fpB.Count -eq 8 -and ($fpB -join ',') -cne ($fpA -join ',') -and [int]$script:TargetWritePending.FpTn -eq 1)
Chk 'C54a' $c54a "empreinte du premier controle (piste 0, $($fpA.Count) blocs) ; passe sans cette piste : inchangee ; passe qui la relit : reprise ; piste protegee d un IPF ecartee (piste $($script:TargetWritePending.FpTn))"
$memA = New-FkMem -id 'WA' -at '2026-12-01 10:00:00'; $memA.Fp = $fpA; $memA.FpTn = 0; $memA.FpCell = 2000.0; $memA.Image = 'disque-a.adf'
$memB = New-FkMem -id 'WB' -at '2026-12-02 10:00:00'; $memB.Fp = $fpB; $memB.FpTn = 0; $memB.FpCell = 2000.0; $memB.Image = 'disque-b.adf'
$memB.Fp = [string[]]@((Get-AlignDiskId $tB $pB '' $mB).Fp)
$memC = New-FkMem -id 'WC' -at '2026-12-03 10:00:00'
function New-FkFpMem([string]$id, [string]$at, [string]$tag) { $m = New-FkMem -id $id -at $at; $m.Fp = [string[]]@(1..8 | ForEach-Object { "$tag$_" }); $m.FpTn = 0; $m.FpCell = 2000.0; return $m }
$memD = New-FkFpMem 'WD' '2026-11-28 10:00:00' 'd'; $memE = New-FkFpMem 'WE' '2026-11-27 10:00:00' 'e'; $memF = New-FkFpMem 'WF' '2026-11-26 10:00:00' 'f'
$memA2 = New-FkMem -id 'WA2' -at '2026-11-29 10:00:00'; $memA2.Fp = $fpA; $memA2.FpTn = 0; $memA2.FpCell = 2000.0
$prev = $memB.Clone(); $prev.Older = @($memA2, $memC, $memD, $memE, $memF)
$old = Get-TargetWriteOlder $memA $prev
$ids = @($old | ForEach-Object { [string]$_.Id }) -join ','
$sixth = $memA.Clone(); $sixth.Fp = [string[]]@($fpA[0], $fpA[1], $fpA[2], $fpA[3], $fpA[4], $fpA[5], 'x', 'y')
Chk 'C54b' ($ids -ceq 'WB,WD,WE' -and -not ($old | Where-Object { $_.ContainsKey('Older') }) -and (Test-TargetWriteFpSame $memA $memA2) -and (Test-TargetWriteFpSame $sixth $memA) -and -not (Test-TargetWriteFpSame $memA $memB) -and -not (Test-TargetWriteFpSame $memA $memC)) "memoires gardees avec la nouvelle : $ids (meme disquette WA2 et sans empreinte WC retirees, plafond de $($script:TargetWriteMemMax) en tout) ; 6 blocs sur 8 : meme disquette"
# Get-TargetWriteMemoryFor : la plus recente (B) puis A plus ancienne
$script:LastTargetWrites = @{ 'ALPHA>BETA' = $memB }; $memB.Older = @($memA)
$wA = Get-TargetWriteMemoryFor 'BETA' $pA $mA
$wB = Get-TargetWriteMemoryFor 'BETA' $pB $mB
$memB.Older = @()
$wO = Get-TargetWriteMemoryFor 'BETA' $pA $mA
$w0 = Get-TargetWriteMemoryFor 'BETA'
$script:LastTargetWrites = @{ 'ALPHA>BETA' = $memC }
$wU = Get-TargetWriteMemoryFor 'BETA' $pA $mA
$c54c = ([string]$wA.Mem.Id -ceq 'WA' -and [string]$wA.Disk -ceq 'same' -and -not $wA.Latest -and [string]$wB.Mem.Id -ceq 'WB' -and [string]$wB.Disk -ceq 'same' -and $wB.Latest -and
         [string]$wO.Mem.Id -ceq 'WB' -and [string]$wO.Disk -ceq 'other' -and [string]$w0.Mem.Id -ceq 'WB' -and [string]$w0.Disk -ceq '' -and [string]$wU.Mem.Id -ceq 'WC' -and [string]$wU.Disk -ceq '')
Chk 'C54c' $c54c "mesure de A : memoire plus ancienne WA reconnue ; de B : WB ; A sans memoire de A : WB « autre disquette » ; sans fichier : WB comme avant ; memoire sans empreinte : comme avant"
$memB.Prot = [string[]]@('0.1'); $script:LastTargetWrites = @{ 'ALPHA>BETA' = $memB }
$script:Log.Clear(); $script:ConfirmN = 0
$oo = Invoke-TargetRecalOffer @{ Kind = 'measure'; Health = 0; At = $AT; Ctx = @{ Drive = 'BETA' } } $mA $pA
$lo = [string]@($script:Log)[-1]
$po = Get-TargetWriteProt 'BETA' $mA $pA
$memB.Older = @($memA); $script:Log.Clear()
[void](Invoke-TargetRecalOffer @{ Kind = 'measure'; Health = 0; At = $AT; Ctx = @{ Drive = 'BETA' } } $mA $pA)
$ls = [string]@($script:Log)[0]
$script:Lang = 'en'; $lE = (T 'Mesure par le lecteur {0} : disquette différente de la dernière écriture gardée en mémoire ({1}) ; ni pistes protégées ni recalage repris de cette écriture.'); $script:Lang = 'fr'
Chk 'C54d' ($oo -ceq 'other' -and $script:ConfirmN -eq 0 -and $lo -ceq 'Mesure par le lecteur BETA : disquette différente de la dernière écriture gardée en mémoire (écriture du 22/11/2026 10:00, image « disque-b.adf ») ; ni pistes protégées ni recalage repris de cette écriture.' -and $null -eq $po -and
          $ls -ceq "Relecture rapprochée de l'écriture du 22/11/2026 10:00 pour le lecteur BETA (disquette reconnue)." -and $lE -ceq 'Measurement by drive {0}: disk differs from the last write kept in memory ({1}); neither protected tracks nor adjustment taken from that write.') "autre disquette : rien propose, « $lo » ; pistes protegees non reprises ; reconnue : « $ls »"
# C54h (etape 4, reste 1 de l etape 2) : lectures du SCP de la mesure pendant une analyse. Resultats sans lecture gardee
# d abord (references), puis les memes appels apres Start-TargetWriteScpCache
function Get-FkWm($w) { if (-not $w) { return '-' }; return "$([string]$w.Mem.Id)/$([string]$w.Disk)/$([bool]$w.Latest)" }
function Invoke-FkSix([string]$p, $m) {
    $script:Log.Clear(); $script:ConfirmN = 0
    $o = @((Get-FkWm (Get-TargetWriteMemoryFor 'BETA' $p $m)), (Get-FkWm (Get-TargetWriteMemoryFor 'BETA' $p $m)))
    $pp = Get-TargetWriteProt 'BETA' $m $p; $o += $(if ($pp) { (@($pp.Prot.Keys) | Sort-Object) -join ',' } else { '-' })
    $o += (@((Get-TargetWriteMix 'BETA' $m $p).Keys) | Sort-Object) -join ','
    $om = Get-ReadOffsetMem 'BETA' $p $m; $o += $(if ($om) { [string]$om.Id } else { '-' })
    $o += [string](Invoke-TargetRecalOffer @{ Kind = 'measure'; Health = 0; At = $AT; Ctx = @{ Drive = 'BETA' } } $m $p)
    $o += (@($script:Log) -join ' | ')
    return ($o -join ' # ')
}
$memB.Older = @($memA); $script:LastTargetWrites = @{ 'ALPHA>BETA' = $memB }
$script:TargetWriteScpCache = $null
$refA = Invoke-FkSix $pA $mA; $refB = Invoke-FkSix $pB $mB
Start-TargetWriteScpCache $pA
$gotA = Invoke-FkSix $pA $mA; $nA = [int]$script:TargetWriteScpCache.Reads
$gotB = Invoke-FkSix $pB $mB; $nB = [int]$script:TargetWriteScpCache.Reads
Stop-TargetWriteScpCache
$offA = (-not $script:TargetWriteScpCache.On -and $null -eq $script:TargetWriteScpCache.Data)
$aft = Invoke-FkSix $pA $mA; $nAft = [int]$script:TargetWriteScpCache.Reads
# Fichier de la mesure change pendant l analyse (taille identique, date changee) : relu, resultat de la nouvelle disquette
$pC = Join-Path $here 'disque-c.scp'
[System.IO.File]::WriteAllBytes($pC, [System.IO.File]::ReadAllBytes($pA)); [System.IO.File]::SetLastWriteTimeUtc($pC, [datetime]::new(2026, 12, 1, 10, 0, 0, [System.DateTimeKind]::Utc))
Start-TargetWriteScpCache $pC
$c1 = Get-FkWm (Get-TargetWriteMemoryFor 'BETA' $pC $mA)
[System.IO.File]::WriteAllBytes($pC, [System.IO.File]::ReadAllBytes($pB)); [System.IO.File]::SetLastWriteTimeUtc($pC, [datetime]::new(2026, 12, 1, 10, 5, 0, [System.DateTimeKind]::Utc))
$c2 = Get-FkWm (Get-TargetWriteMemoryFor 'BETA' $pC $mB); $nC = [int]$script:TargetWriteScpCache.Reads
Stop-TargetWriteScpCache
$c54h = ($gotA -ceq $refA -and $gotB -ceq $refB -and $nA -eq 1 -and $nB -eq 1 -and $offA -and $aft -ceq $refA -and $nAft -eq 1 -and $refA.StartsWith('WA/same/False # WA/same/False') -and $refB.StartsWith('WB/same/True') -and
         $c1 -ceq 'WA/same/False' -and $c2 -ceq 'WB/same/True' -and $nC -eq 2)
Chk 'C54h' $c54h "six appels pendant l analyse de A : resultats egaux ($($gotA -ceq $refA)), $nA lecture ; mesure B pendant ce temps : egaux ($($gotB -ceq $refB)), lue a part ($nB) ; apres la fin : lecture directe ($nAft) ; fichier change : $c1 puis $c2, $nC lectures ; « $refA »"
$c54i = ([string](Get-ReadOffsetMem 'BETA' $pA $mA).Id -ceq 'WA' -and $null -eq (Get-ReadOffsetMem 'BETA' '' $mA) -and $null -eq (Get-ReadOffsetMem '' $pA $mA))
$memB.Older = @(); $c54i = ($c54i -and $null -eq (Get-ReadOffsetMem 'BETA' $pA $mA))
$script:LastTargetWrites = @{ 'ALPHA>BETA' = $memC }; $c54i = ($c54i -and $null -eq (Get-ReadOffsetMem 'BETA' $pA $mA))
Chk 'C54i' $c54i 'Get-ReadOffsetMem : memoire de la disquette reconnue ; sans fichier, sans lecteur, autre disquette ou memoire sans empreinte : aucune'
# Configuration : memoires plus anciennes, empreinte, marque ; champs de la 12.14 inchanges, nouveaux en plus seulement
$memB.Brand = 'KAO'; $memB.Older = @($memA, $memD)
$script:LastTargetWrites = @{ 'ALPHA>BETA' = $memB; 'ALPHA>GAMMA' = (New-FkMem -id 'WG') }
$ex = Export-LastTargetWrites
$jx = $ex | ConvertTo-Json -Depth 10
$keys1214 = 'id,date,at,image,prot,mix,fam,slow,tracks,heads,verdict,calc,rule,h'
$hk1214 = 'phys,w,o,oRecal,xDate,xKey,k,kSrc,kMeasured,kLearn,zones'
$kG = (@($ex['ALPHA>GAMMA'].Keys) -join ','); $kB = @($ex['ALPHA>BETA'].Keys)
$hG = (@($ex['ALPHA>GAMMA'].h['0'].Keys) -join ',')
$extra = @($kB | Where-Object { (',' + $keys1214 + ',') -notlike "*,$_,*" }) -join ','
$ix = Import-LastTargetWrites ($jx | ConvertFrom-Json)
$rB = $script:LastTargetWrites['ALPHA>BETA']
$c54e = ($kG -ceq $keys1214 -and $hG -ceq $hk1214 -and (@($kB)[0..13] -join ',') -ceq $keys1214 -and $extra -ceq 'brand,fp,fpTn,fpCell,older' -and [int]$ix.N -eq 2 -and [int]$ix.Bad -eq 0 -and
         @($rB.Older).Count -eq 2 -and [string]$rB.Older[0].Id -ceq 'WA' -and (@($rB.Older[0].Fp) -join ',') -ceq ($fpA -join ',') -and [string]$rB.Brand -ceq 'KAO' -and (@($rB.Fp) -join ',') -ceq (@($memB.Fp) -join ',') -and [int]$rB.FpTn -eq 0 -and @($script:LastTargetWrites['ALPHA>GAMMA'].Older).Count -eq 0 -and $null -eq $script:LastTargetWrites['ALPHA>GAMMA'].Fp)
Chk 'C54e' $c54e "memoire sans champ nouveau : cles de la 12.14 seules ($kG) ; avec : memes cles d abord, puis $extra ; relue : $(@($rB.Older).Count) memoires plus anciennes, empreinte, marque"
$bad1 = Import-LastTargetWrites ('{"ALPHA>BETA":{"id":"W1","at":"2026-12-01 10:00:00","fam":"std","h":{"0":{"phys":0,"w":"0=40"}},"fp":["a","b"],"fpTn":0,"fpCell":2000,"older":[{"id":"","at":"x"},"texte"]}}' | ConvertFrom-Json)
Chk 'C54f' ([int]$bad1.N -eq 1 -and $null -eq $script:LastTargetWrites['ALPHA>BETA'].Fp -and @($script:LastTargetWrites['ALPHA>BETA'].Older).Count -eq 0) 'empreinte de moins de 6 blocs ignoree, memoires plus anciennes illisibles ignorees sans perdre la memoire'

# =====================================================================================================================
# =====================================================================================================================
'--- C54g : configuration de la rc2 ecrite par les vraies fonctions d export'
# Etat fabrique complet : memoire avec memoires plus anciennes, empreinte, marque, correction des zones ; relectures avec
# marque (C57) ; date « relectures oubliees ». Fichier relu hors depot par les fonctions de la 12.14 (lecture seule
# d une 12.14 qui retrouve la configuration de la rc2)
$memB.H['0'].Zones = [int[]]@(20, 21, 22); $memB.H['0'].ZoneDz = @{ 20 = -6.0; 21 = -6.0; 22 = -3.0 }
$script:LastTargetWrites = @{ 'ALPHA>BETA' = $memB; 'ALPHA>GAMMA' = (New-FkMem -id 'WG') }
$script:TargetRecal = @{}; $null = Import-TargetRecal ($jt | ConvertFrom-Json)
$script:TargetRecalSince = @{}; $null = Set-TargetRecalSince 'ALPHA' 'BETA' ([datetime]'2026-12-20 09:30:00')
$cfgW = [ordered]@{ targetRecal2 = (Export-TargetRecal); lastTargetWrite2 = (Export-LastTargetWrites); targetRecalSince = (Export-TargetRecalSince) }
$jw = [ordered]@{ write = $cfgW } | ConvertTo-Json -Depth 8
$fw = Join-Path $here 'config-rc2-export.json'
[System.IO.File]::WriteAllText($fw, $jw, $utf8b)
$ow = [System.IO.File]::ReadAllText($fw) | ConvertFrom-Json
$script:TargetRecal = @{}; $script:LastTargetWrites = @{}; $script:TargetRecalSince = @{}
$iS = Import-TargetRecalSince $ow.write.targetRecalSince; $iR = Import-TargetRecal $ow.write.targetRecal2; $iW = Import-LastTargetWrites $ow.write.lastTargetWrite2
$rW = $script:LastTargetWrites['ALPHA>BETA']
Chk 'C54g' ([int]$iS.N -eq 1 -and [int]$iS.Bad -eq 0 -and [int]$iR.N -ge 1 -and [int]$iR.Bad -eq 0 -and [int]$iW.N -eq 2 -and [int]$iW.Bad -eq 0 -and @($rW.Older).Count -eq 2 -and [string]$rW.Brand -ceq 'KAO' -and $rW.H['0'].ZoneDz.Count -eq 3 -and $jw.Contains('"targetRecalSince"') -and $jw.Contains('"zoneDz"') -and $jw.Contains('"older"')) "fichier $([System.IO.Path]::GetFileName($fw)) ($($jw.Length) caracteres) relu par la rc2 : depuis $($iS.N), recalages $($iR.N), memoires $($iW.N), illisibles $([int]$iS.Bad + [int]$iR.Bad + [int]$iW.Bad)"

# =====================================================================================================================
'--- C54j a C54o : meme image reecrite, debut du tour a une autre place (etape 12u)'
Reset-Fk
# Instructions de Invoke-WriteCheckAnalysis (170) qui emploient les fichiers relus pour l empreinte, extraites telles quelles
$fWca = @((Get-Ast (Join-Path $mods '170-fn-controle-ecriture.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Invoke-WriteCheckAnalysis' }, $true))[0]
$tryF = @($fWca.FindAll({ param($x) $x -is [System.Management.Automation.Language.TryStatementAst] -and $x.Body.Extent.Text.Contains('$fpReads') }, $true) | ForEach-Object { $_.Extent.Text })
$genF = Join-Path $here 'gen-empreinte.ps1'
[System.IO.File]::WriteAllText($genF, ("function Invoke-FkFpCheck(`$rep, `$fpReads) {`r`n" + ($tryF -join "`r`n") + "`r`n}`r`n"), $utf8b)
. $genF
function New-FkTurn([string]$name, [long]$disk, [int]$k) {
    # Disquette $disk (2 pistes) dont chaque tour commence $k intervalles plus loin
    $t = @{}
    foreach ($tn in 0, 1) { $f = New-FkRev ($disk * 1000 + 7 * $tn + 1); if ($k -gt 0) { $f = [int[]]@($f[$k..($f.Length - 1)] + $f[0..($k - 1)]) }; $t[$tn] = @($f, $f, $f) }
    $p = Join-Path $here $name; Write-FkScp $p $t 3; return $p
}
function New-FkSpan([int]$c0, [int]$c1, [int[]]$heads = @(0, 1)) { $k = @{}; foreach ($h in $heads) { for ($c = $c0; $c -le $c1; $c++) { $k["$c.$h"] = $true } }; return $k }
$stF = @{}; foreach ($k in @((New-FkSpan 0 79).Keys)) { $stF[$k] = @{ Bad = $false; Weak = $false; Level = 0; Ooc = 0.0; R3 = 1.5; R4 = 2.0; Cell = 2000; Asym = 0.0; Score = 60; J = 40 } }
$WF = '0:0-79;1:0-79'; $IMG = 'jeu.ipf'
function New-FkOld([string]$id, [string]$at, [string]$path, [int]$tn = 0, [string]$wrote = $WF, [string]$image = $IMG) {
    # Memoire d une ecriture d avant, empreinte prise sur la piste $tn du fichier $path
    $m = New-FkMem -id $id -at $at; $m.Image = $image; $m.Wrote = $wrote; $m.Tracks = (ConvertFrom-TrackSpans $wrote).Count; $m.Date = $at.Substring(0, 16)
    $t = Read-ScpFile $path -IdxJoin; $i = Get-AlignDiskId $t $path '' $stF $(if ($tn -eq 1) { @{ '0.0' = $true } } else { $null })
    $m.Fp = [string[]]$i.Fp; $m.FpTn = [int]$i.Tn; $m.FpCell = [double]$i.Cell
    return $m
}
function End-FkW([string]$path, $prev, $o = @{}) {
    # Ecriture entiere jouee : memoire en attente, premier controle ($path), autres passes ($o.More : fichiers, pistes 0 et 1
    # relues, ou la seule $o.MoreOnly ; $o.Bad : niveau de la piste 0.0 a ces passes), fin. Rend les identifiants gardes, le plus
    # recent d abord
    $script:Log.Clear(); $script:LastTargetWrites = @{}; if ($prev) { $script:LastTargetWrites['ALPHA>BETA'] = $prev }
    if ($o.Also) { $script:LastTargetWrites['GAMMA>BETA'] = $o.Also }
    $p = New-FkMem -id 'WN'; $p.Src = 'ALPHA'; $p.Tgt = 'BETA'; $p.Image = $(if ($null -ne $o.Image) { $o.Image } else { $IMG }); $p.Rule = $script:TargetRule; if ($o.Pat) { $p.Pat = $o.Pat }
    Set-TargetWritePending $p
    $t = Read-ScpFile $path -IdxJoin
    Invoke-FkFpCheck @{ Round = 0; State = $stF; IpfProt = $o.Prot } @(@{ Path = $path; Tracks = $t })
    # Empreinte deja prise, fichier devenu illisible a la recherche des anciennes
    if ($o.Lost) { & { function Update-TargetWriteFp($rep, $reads) { }; Invoke-FkFpCheck @{ Round = 1; State = $stF; IpfProt = $o.Prot } @(@{ Path = [string]$o.Lost; Tracks = $t }) } }
    foreach ($q in @($o.More)) { if ($q) { $tq = Read-ScpFile $q -IdxJoin; if ($null -ne $o.MoreOnly) { $tq = @{ ([int]$o.MoreOnly) = $tq[[int]$o.MoreOnly] } }; Invoke-FkFpCheck @{ Round = 1; State = $(if ($o.Bad) { @{ '0.0' = @{ Bad = $false; Weak = $false; Level = [int]$o.Bad; Cell = 2000 } } } else { $stF }); IpfProt = $o.Prot } @(@{ Path = $q; Tracks = $tq }) } }
    $wr = $(if ($o.Wr) { $o.Wr } else { New-FkSpan 0 79 })
    Complete-TargetWriteMemory $true @{ State = $stF; Written = $wr; HeadPrecomp = @{ 0 = '0=40'; 1 = '0=38' }; Zones = @() }
    $n = $script:LastTargetWrites['ALPHA>BETA']
    return (@(@($n) + @($n.Older) | Where-Object { $_ } | ForEach-Object { [string]$_.Id }) -join ',')
}
$A0 = New-FkTurn 'tour-a0.scp' 31 0; $D1 = '2026-12-01 10:00:00'; $D2 = '2026-12-02 10:00:00'; $D3 = '2026-12-03 10:00:00'
$B0 = New-FkTurn 'tour-b0.scp' 47 0
# C54j : meme contenu, tour commence 1, 2, 4 et 37 intervalles plus loin : les empreintes n ont presque rien de commun
$bj = @(); $dj = @(); $tour = @{}
foreach ($k in 1, 2, 4, 37) {
    $tour[$k] = New-FkTurn "tour-a$k.scp" 31 $k
    $old = New-FkOld 'WO' $D1 $A0; $r = End-FkW $tour[$k] $old; $n = $script:LastTargetWrites['ALPHA>BETA']
    $com = @(@($old.Fp) | Where-Object { @($n.Fp) -ccontains $_ }).Count
    $dj += "$k : $com bloc(s) commun(s) sur $(@($old.Fp).Count), garde $r"
    if ($com -ge 6 -or @($n.Fp).Count -lt 6 -or $r -cne 'WN') { $bj += "$k" }
}
# L ancienne au milieu des autres : elle seule part, l ordre reste
$pj = New-FkOld 'WX' $D3 $B0 0 $WF 'autre.ipf'; $pj.Older = @((New-FkOld 'WO' $D2 $A0), (New-FkOld 'WY' $D1 $B0 0 $WF 'tiers.ipf'))
$rj = End-FkW $tour[4] $pj; if ($rj -cne 'WN,WX,WY') { $bj += "au milieu : $rj" }
Chk 'C54j' ($bj.Count -eq 0) "meme image reecrite, debut du tour decale : l ancienne est remplacee ; $($dj -join ' ; ') ; au milieu des autres : $rj ; ecarts : $(if ($bj.Count) { $bj -join ', ' } else { 'aucun' })"
# C54k : temoins, l ancienne est gardee
$bk = @(); $kk = @(
    @('autre image de meme nom', $B0, (New-FkOld 'WO' $D1 $A0), @{}),
    @('meme contenu, autre nom', $tour[4], (New-FkOld 'WO' $D1 $A0 0 $WF 'copie.ipf'), @{}),
    @('image sans nom', $tour[4], (New-FkOld 'WO' $D1 $A0 0 $WF ''), @{ Image = '' }),
    @('ancienne reconnue sur une autre piste', $tour[4], (New-FkOld 'WO' $D1 $A0 1), @{}),
    @('nouvelle reconnue sur une autre piste', $tour[4], (New-FkOld 'WO' $D1 $A0), @{ Prot = @{ '0.0' = $true } }),
    @('fichier relu illisible', $tour[4], (New-FkOld 'WO' $D1 $A0), @{ Lost = (Join-Path $here 'absent.scp') }))
foreach ($q in $kk) { $r = ''; try { $r = End-FkW $q[1] $q[2] $q[3] } catch { $r = "erreur : $($_.Exception.Message)" }; if ($r -cne 'WN,WO') { $bk += "$($q[0]) : $r" } }
Chk 'C54k' ($bk.Count -eq 0) "ancienne ecriture gardee : $(@($kk | ForEach-Object { $_[0] }) -join ', ') ; ecarts : $(if ($bk.Count) { $bk -join ' // ' } else { 'aucun' })"
# C54l : la nouvelle doit couvrir toutes les pistes de l ancienne ; ancienne sans liste (version anterieure) : cylindres 0 a 79 de
# ses tetes, et autant de pistes ; le meme nombre ne suffit pas, meme si l image a des pistes vides : il ne dit pas lesquelles
$not = New-FkSpan 0 79; $not.Remove('40.1')
$bl = @(); $kl = @(
    @('reecriture des cylindres 0 a 9', $WF, 160, @(0, 1), (New-FkSpan 0 9), $false),
    @('une piste de l ancienne non reecrite', $WF, 160, @(0, 1), $not, $false),
    @('ancienne partielle, nouvelle entiere', '0:0-39;1:0-39', 80, @(0, 1), (New-FkSpan 0 79), $true),
    @('meme etendue partielle', '0:0-39;1:0-39', 80, @(0, 1), (New-FkSpan 0 39), $true),
    @('autant de pistes, mais d autres', '0:0-79', 80, @(0), (New-FkSpan 0 39), $false),
    @('sans liste, 160 et 160', '', 160, @(0, 1), (New-FkSpan 0 79), $true),
    @('sans liste, 160 et 80', '', 160, @(0, 1), (New-FkSpan 0 39), $false),
    @('sans liste, 80 sur une tete et 80 sur deux', '', 80, @(0), (New-FkSpan 0 39), $false),
    @('sans liste, 164 et 160', '', 164, @(0, 1), (New-FkSpan 0 79), $false),
    @('sans liste, 82 sur une tete et 160 sur deux', '', 82, @(0), (New-FkSpan 0 79), $false),
    @('sans liste, 164 et 164', '', 164, @(0, 1), (New-FkSpan 0 81), $true),
    @('avec liste, image aux cylindres 70 a 79 vides, memes pistes', '0:0-69;1:0-69', 140, @(0, 1), (New-FkSpan 0 69), $true),
    @('sans liste, image aux cylindres 70 a 79 vides, memes pistes', '', 140, @(0, 1), (New-FkSpan 0 69), $false),
    @('sans liste, 80 et 80, etendue inconnue', '', 80, @(0, 1), (New-FkSpan 0 39), $false))
foreach ($q in $kl) {
    $old = New-FkOld 'WO' $D1 $A0; $old.Wrote = $q[1]; $old.Tracks = $q[2]; $old.Heads = [int[]]$q[3]; if (-not $q[1]) { $old.Remove('Wrote') }
    $r = End-FkW $tour[4] $old @{ Wr = $q[4] }; $w = $(if ($q[5]) { 'WN' } else { 'WN,WO' }); if ($r -cne $w) { $bl += "$($q[0]) : $r" }
}
Chk 'C54l' ($bl.Count -eq 0) "$($kl.Count) etendues : remplacee seulement si toutes ses pistes sont reecrites ; ecarts : $(if ($bl.Count) { $bl -join ' // ' } else { 'aucun' })"
# C54m : passes suivantes : piste relue avec le meme contenu ou non relue : remplacee ; relue autre, sans empreinte ou encore
# faible : gardee
$V0 = Join-Path $here 'tour-vide.scp'; $fv = [int[]]::new(21000); for ($i = 0; $i -lt 21000; $i++) { $fv[$i] = 4000 }; Write-FkScp $V0 @{ 0 = @($fv, $fv, $fv); 1 = @($fv, $fv, $fv) } 3
$bm = @(); $dm2 = @(foreach ($q in @(@('meme contenu', @{ More = @($tour[37]) }, 'WN'), @('piste non relue', @{ More = @($B0); MoreOnly = 1 }, 'WN'), @('autre contenu', @{ More = @($B0) }, 'WN,WO'),
                                     @('empreinte perdue', @{ More = @($V0) }, 'WN,WO'), @('piste encore faible', @{ More = @($tour[37]); Bad = 1 }, 'WN,WO'), @('autre contenu puis le bon', @{ More = @($B0, $tour[2]) }, 'WN'))) {
    $r = End-FkW $tour[4] (New-FkOld 'WO' $D1 $A0) $q[1]; if ($r -cne $q[2]) { $bm += "$($q[0]) : $r" }; "$($q[0]) : $r" })
Chk 'C54m' ($bm.Count -eq 0) "passes suivantes du controle : $($dm2 -join ' ; ')"
# C54n : lignes des disquettes perdues : quatre ecritures en attente, la premiere reecrite : jamais « 4 au plus » ; la nouvelle qui
# n apprendra rien : la perte est dite
& {
    function Test-PatternOn { return $true }
    $mk = { param($id, $at, $path, $img) $m = New-FkOld $id $at $path 0 $WF $img; $m.Rule = $script:TargetRule; $m.Pat = New-PatternWriteMem @{ 0 = $true; 1 = $true }; $m }
    $four = { $m = & $mk 'W4' '2026-12-04 10:00:00' $B0 'b4.ipf'; $m.Older = @((& $mk 'W3' $D3 $B0 'b3.ipf'), (& $mk 'W2' $D2 $B0 'b2.ipf'), (& $mk 'WO' $D1 $A0 $IMG)); $m }
    $pr = & $four; $wt = @(@($pr) + @($pr.Older) | Where-Object { Test-PatternWaits $_ 'ALPHA' 'BETA' }).Count
    $rn = @(foreach ($q in @(@($IMG, $true, $tour[4]), @($IMG, $false, $tour[4]), @('b5.ipf', $true, $tour[4]))) {
        $r = End-FkW $q[2] (& $four) @{ Image = $q[0]; Pat = (New-PatternWriteMem @{ 0 = $q[1]; 1 = $q[1] }) }
        @{ R = $r; Max = @($script:Log | Where-Object { $_.Contains("n'est plus gardée en mémoire (4 au plus") }).Count; Rep = @($script:Log | Where-Object { $_.Contains('elle remplace en mémoire celle du 2026-12-01 10:00') }).Count }
    })
    $tn = @($rn | ForEach-Object { "$($_.R) $($_.Max) $($_.Rep)" }) -join ' ; '
    Chk 'C54n' ($wt -eq 4 -and $tn -ceq 'WN,W4,W3,W2 0 0 ; WN,W4,W3,W2 0 1 ; WN,W4,W3,W2 1 0') "ecritures gardees, lignes « 4 au plus », lignes « remplace en memoire » ($wt en attente) : meme image, puis meme image sans rien a apprendre, puis autre image (limite atteinte) : $tn"
}
# C54o : configuration : memes champs, rien de plus ; une configuration relue garde ses doublons ; memoire choisie par la mesure :
# la plus recente, doublon garde ou non ; mesure de la seule piste de l ancienne : l ancienne, d ou la condition sur la piste
[void](End-FkW $tour[4] (New-FkOld 'WO' $D1 $A0)); $nO = $script:LastTargetWrites['ALPHA>BETA']; $cO = Export-LastTargetWrites
$kO = @($cO['ALPHA>BETA'].Keys) -join ','; $jO = $cO | ConvertTo-Json -Depth 10
$okC = ($kO -ceq "$keys1214,fp,fpTn,fpCell,wrote" -and -not $nO.ContainsKey('Same') -and -not $nO.ContainsKey('Prev') -and $jO -notmatch '(?i)"same"')
$nO.Older = @((New-FkOld 'WO' $D1 $A0)); $iO = Import-LastTargetWrites ((Export-LastTargetWrites | ConvertTo-Json -Depth 10) | ConvertFrom-Json); $okI = ([int]$iO.N -eq 1 -and @($script:LastTargetWrites['ALPHA>BETA'].Older).Count -eq 1)
$wO1 = Get-FkWm (Get-TargetWriteMemoryFor 'BETA' $A0 $stF); $script:LastTargetWrites['ALPHA>BETA'].Older = @(); $wO2 = Get-FkWm (Get-TargetWriteMemoryFor 'BETA' $A0 $stF)
[void](End-FkW $tour[4] (New-FkOld 'WO' $D1 $A0 1)); $P1 = Join-Path $here 'tour-piste1.scp'; $f1 = New-FkRev (31 * 1000 + 8); Write-FkScp $P1 @{ 1 = @($f1, $f1, $f1) } 3
$wO3 = Get-FkWm (Get-TargetWriteMemoryFor 'BETA' $P1 $stF)
Chk 'C54o' ($okC -and $okI -and $wO1 -ceq 'WN/same/True' -and $wO2 -ceq $wO1 -and $wO3 -ceq 'WO/same/False') "configuration : $kO ; doublon d une configuration relue garde ($okI) ; mesure : $wO1 avec le doublon, $wO2 sans ; mesure de la seule piste 0.1 : $wO3"
# C54p : pistes 80 et 81 mesurees et non ecrites (Get-TargetWriteUnwritten). Ancienne sans liste remplacee : elles ne sont plus jugees ;
# avec la liste : comme avant. Reecriture de 0 a 69 : l ancienne reste et dit d ou viennent les cylindres 70 a 79. Meme image ecrite par
# un autre lecteur (GAMMA) : gardee
$sP = @{}; foreach ($k in @((New-FkSpan 0 81).Keys)) { $sP[$k] = $stF['0.0'] }
$dP = @(foreach ($q in @(@('sans liste', '', (New-FkSpan 0 79), $false), @('avec liste', $WF, (New-FkSpan 0 79), $false), @('0 a 69', $WF, (New-FkSpan 0 69), $false), @('autre lecteur', $WF, (New-FkSpan 0 79), $true))) {
    $old = New-FkOld 'WO' $D1 $A0; if (-not $q[1]) { $old.Remove('Wrote') }
    $r = $(if ($q[3]) { End-FkW $tour[4] $null @{ Wr = $q[2]; Also = $old } } else { End-FkW $tour[4] $old @{ Wr = $q[2] } })
    $u = Get-TargetWriteUnwritten 'BETA' $sP $tour[4]
    "$($q[0]) : $r $([string]$script:LastTargetWrites['GAMMA>BETA'].Id) $(if ($u) { @($u.Keys.Keys | Sort-Object) -join ' ' } else { 'aucune' })"
}) -join ' ; '
Chk 'C54p' ($dP -ceq 'sans liste : WN  80.0 80.1 81.0 81.1 ; avec liste : WN  80.0 80.1 81.0 81.1 ; 0 a 69 : WN,WO  80.0 80.1 81.0 81.1 ; autre lecteur : WN WO 80.0 80.1 81.0 81.1') "ecritures gardees et pistes non ecrites : $dP"
Reset-Fk

# =====================================================================================================================
'--- C56 : pistes ecartees aux deux echelles'
$a276 = Get-Ast (Join-Path $mods '276-fn-contenu-mesure.ps1')
$ftc = @($a276.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Test-ContentMeasurable' }, $false))[0].Extent.Text
Chk 'C56' ($ftc.Contains('$tlx = Get-TrackLenMeasureSkip $img $fam $xcv @(Get-TargetCurves (Get-TrackLenOther $fam) $true)') -and $ftc.Contains('$xcv = if ($tgtM) { @(Get-TargetCurves $fam $true) } else { @() }') -and @([regex]::Matches($ftc, '= Get-TrackLenMeasureSkip ')).Count -eq 2) 'Test-ContentMeasurable : echelle propre puis, avec un lecteur cible, echelle croisee ajoutee (union)'
# Comportement : les deux blocs « try » de la fonction qui appellent Get-TrackLenMeasureSkip, extraits tels quels par l arbre
# syntaxique, executes dans une fonction d essai avec les variables de Test-ContentMeasurable ; echelles bouchonnees :
# propre -> 5.0 ; croisee -> 5.0, 6.0, 7.1 et 9.0 (cylindre 9 hors des blocs mesures)
$fA = @($a276.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Test-ContentMeasurable' }, $false))[0]
$tries = @($fA.Body.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.TryStatementAst] -and $_.Extent.Text.Contains('Get-TrackLenMeasureSkip') })
$genC = Join-Path $here 'gen-c56.ps1'
[System.IO.File]::WriteAllText($genC, ("function Invoke-C56Block(`$img, `$fam, `$cvs, `$pre, `$bl) {`r`n" + (@($tries | ForEach-Object { $_.Extent.Text }) -join "`r`n") + "`r`n    return `$pre`r`n}`r`n"), $utf8b)
. $genC
Remove-Item -LiteralPath $genC -Force
$script:C56X = $true; $script:C56Throw = $false
function Get-FamilyCurves([string]$family, [bool]$preferHeads) { return , @(@{ Tag = 'propre' }) }
function Get-TargetCurves([string]$fam, [bool]$slow, [string]$src = '', [string]$tgt = '') { if ($script:C56X) { return , @(@{ Tag = 'croisee' }) }; return , @() }
function Get-TrackLenOther([string]$fam) { return 'long' }
function Get-TrackLenMeasureSkip([string]$img, [string]$fam, $curvesF, $curvesG) {
    $s = @{}
    if ([string]@($curvesF)[0].Tag -ceq 'propre') { $s['5.0'] = 1 }
    else { if ($script:C56Throw) { throw 'echelle croisee en echec (essai)' }; foreach ($k in '5.0', '6.0', '7.1', '9.0') { $s[$k] = 1 } }
    return $s
}
function Invoke-C56([string]$tgt) {
    $script:FkTgt = $tgt
    $p = Invoke-C56Block 'image.adf' 'std' @(Get-FamilyCurves 'std' $true) @{ '6.0' = 'protegee' } @{ Cyls = @(5, 6, 7) }
    return (@($p.Keys | Sort-Object | ForEach-Object { "$_=$($p[$_])" }) -join ',')
}
$p1 = Invoke-C56 'BETA'
$p2 = Invoke-C56 ''
$script:C56X = $false; $p3 = Invoke-C56 'BETA'; $script:C56X = $true
$script:C56Throw = $true; $p4 = Invoke-C56 'BETA'; $script:C56Throw = $false
$script:FkTgt = 'BETA'
Chk 'C56b' ($tries.Count -eq 2 -and $p1 -ceq '5.0=longueur,6.0=protegee,7.1=longueur' -and $p2 -ceq '5.0=longueur,6.0=protegee' -and $p3 -ceq $p2 -and $p4 -ceq $p2) "lecteur cible : $p1 (union, 9.0 hors des blocs) ; sans lecteur cible : $p2 ; sans courbe croisee : $p3 ; echelle croisee en echec : $p4"

# =====================================================================================================================
'--- C58 : recalage propose, montre et journalise pour la marque de la disquette relue (12.15, etape 12q)'
# Magasin d avant ($list : @(estimation, marque)), memoire de l ecriture relue (marque, recalage deja ecrit $o), relecture
# d ecart $o - $est : l estimation de cette relecture vaut $est
function Set-FkStore($list) {
    $i = 0
    $its = @(foreach ($x in $list) { $i++; New-FkItem "V$i" ([double]$x[0]) ('2026-11-{0:00} 10:00:00' -f $i) ([string]$x[1]) })
    foreach ($h in 0, 1) { $script:TargetRecal["ALPHA>BETA|std_h$h"] = @{ Ns = (Get-TargetRecalNs $its); N = $its.Count; Items = $its; XDate = $XD; XKey = "std_h$h"; Calc = $script:CalibCalc; At = '2026-11-20 10:00:00' } }
}
function Invoke-FkOffer([string]$brand, [double]$est, [int]$o, [bool]$ans, [string]$id = 'WN') {
    $m = New-FkMem -id $id -o0 $o -o1 $o; $m.Brand = $brand
    $script:LastTargetWrites = @{ 'ALPHA>BETA' = $m }; $script:Log.Clear(); $script:ConfirmN = 0; $script:ConfirmArgs = $null; $script:ConfirmAns = $ans
    return [string](Invoke-TargetRecalOffer @{ Kind = 'measure'; Health = 0; At = $AT; Ctx = @{ Drive = 'BETA' } } (New-FkRead @{ 0 = ($o - $est); 1 = ($o - $est) } $GB))
}
# Recalage que l ecriture suivante emploie (calcul de l ecriture lui-meme)
function Get-FkWriteNs([string]$brand, [int]$h = 0) { return [double](Get-TargetRecalPlan @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' } @{ Apply = $true; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; Brand = $brand } $xc $true).O[$h] }
Reset-Fk
Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY'))
$r1 = Invoke-FkOffer 'KAO' 4.0 10 $true 'WK1'
$n1 = Get-FkWriteNs 'KAO'
$r2 = Invoke-FkOffer 'KAO' 4.0 8 $true 'WK2'
$w2 = if ($script:ConfirmArgs) { [string]$script:ConfirmArgs.Text } else { '' }; $l2 = [string]@($script:Log)[-1]
$n2 = Get-FkWriteNs 'KAO'; $nS = Get-FkWriteNs 'SONY'; $nG = Get-FkWriteNs 'TDK'
# Etape 12t : m = 8 ; KAO 12/13 x (8 - 6/7 x 4) = 4,22 ; SONY 12/13 x (8 + 6/7 x 4) = 10,55
Chk 'C58a' ($r1 -ceq 'stored' -and (Near $n1 8.4) -and $r2 -ceq 'stored' -and (Near $n2 4.2) -and (Near $nS 10.5) -and (Near $nG 7.4) -and (Near ([double]$script:TargetRecal['ALPHA>BETA|std_h0'].Ns) 7.4)) "deux relectures SONY puis deux KAO : seconde KAO $r2 (pas de 1 ns toutes marques, de 4 ns pour KAO) ; ecriture suivante KAO $n2 ns, SONY $nS ns, autre marque $nG ns ; magasin toutes marques"
$c58b = ($w2.Contains('recalage +4,2 ns, au lieu de +8,4 ns sur 3 relecture(s)') -and $w2.Contains('Valeurs des disquettes KAO ; pour une marque dont moins de deux écritures ont été relues : +7,4 ns, au lieu de +8,4 ns (la fenêtre « Lecteurs » montre la valeur en vigueur, et celle de chaque marque qui a la sienne).') -and
         $w2 -match ': −4[^ ]ns par rapport à cette écriture')
Chk 'C58b' $c58b "fenetre : valeur que l ecriture KAO emploiera, effet sur la courbe, valeur des marques peu relues"
Chk 'C58c' ($l2 -ceq "Courbe croisée ALPHA → BETA recalée sur la relecture de l'écriture du 22/11/2026 10:00 : tête 0 +4,2 ns ; tête 1 +4,2 ns ; ajouté aux prochaines écritures pour le lecteur BETA (courbe croisée inchangée). Tête 0, 1 : valeurs des disquettes KAO ; pour une marque dont moins de deux écritures ont été relues : tête 0 +7,4 ns ; tête 1 +7,4 ns.") "journal : « $l2 »"
# Valeur de la marque inchangee, valeur de toutes les marques changee d au moins 2 ns (la plus ancienne relecture sort du magasin)
Reset-Fk
Set-FkStore @(@(20.0, 'SONY'), @(4.0, 'KAO'), @(4.0, 'KAO'), @(4.0, 'KAO'), @(4.0, 'KAO'))
$gA = Get-FkWriteNs 'TDK'
$r3 = Invoke-FkOffer 'KAO' 4.0 4 $false; $w3 = if ($script:ConfirmArgs) { [string]$script:ConfirmArgs.Text } else { '' }
Chk 'C58d' ($r3 -ceq 'declined' -and (Near $gA 6.8) -and $w3.Contains('recalage +3,8 ns, au lieu de +4,0 ns sur 5 relecture(s)') -and $w3.Contains('ont été relues : +3,8 ns, au lieu de +6,8 ns')) "recalage KAO presque inchange, celui des autres marques change de 3 ns : propose ($r3), les deux valeurs montrees"
# Ni la marque ni toutes les marques : rien propose, valeurs de la marque au journal
Reset-Fk
Set-FkStore @(@(7.0, 'SONY'), @(4.0, 'KAO'), @(4.0, 'KAO'))
$r4 = Invoke-FkOffer 'KAO' 4.0 3 $true; $l4 = [string]@($script:Log)[-1]
Chk 'C58e' ($r4 -ceq 'small' -and $script:ConfirmN -eq 0 -and @($script:TargetRecal['ALPHA>BETA|std_h0'].Items).Count -eq 3 -and $l4.Contains('recalage en vigueur +3,7 ns, +3,8 ns avec cette relecture') -and $l4.EndsWith("rien n'est enregistré. Tête 0, 1 : valeurs des disquettes KAO.")) "variation sous 2 ns dans les deux cas : « $l4 »"
# Sans marque, ou premiere relecture d une marque deja proche du recalage en vigueur : comme avant (toutes les marques,
# textes sans marque)
$c58f = $true
foreach ($x5 in @(@('', 4.0, '+7,4'), @('TDK', 7.0, '+8,1'))) {
    Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY'), @(4.0, 'KAO'))
    $r5 = Invoke-FkOffer $x5[0] $x5[1] 8 $true; $l5 = [string]@($script:Log)[-1]
    $c58f = ($c58f -and $r5 -ceq 'small' -and $l5.Contains("recalage en vigueur +8,4 ns, $($x5[2]) ns avec cette relecture") -and $l5.EndsWith("rien n'est enregistré."))
}
Chk 'C58f' $c58f "disquette sans marque, ou marque neuve proche du recalage en vigueur : recalage de toutes les marques, texte d avant ; dernier : « $l5 »"
# Marque neuve, magasin plein d une autre : premiere relecture proposee et gardee malgre un petit pas, la seconde donne a la
# marque son propre recalage ; la meme disquette mesuree encore n est pas reproposee
Reset-Fk
Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY'), @(12.0, 'SONY'), @(12.0, 'SONY'), @(12.0, 'SONY'))
$tFst = 'Disquettes KAO : première relecture gardée ; elle compte avec celles des autres disquettes, et cette marque aura sa propre valeur dès que deux relectures seront gardées.'
$q1 = Invoke-FkOffer 'KAO' 4.0 ([int][math]::Round((Get-FkWriteNs 'KAO'))) $true 'WI1'
$t1 = [string]$script:ConfirmArgs.Text; $j1i = [string]@($script:Log)[-1]; $v1 = Get-FkWriteNs 'KAO'
$q1b = Invoke-FkOffer 'KAO' 4.0 ([int][math]::Round($v1)) $true 'WI1'
$q2 = Invoke-FkOffer 'KAO' 4.0 ([int][math]::Round($v1)) $true 'WI2'
$t2 = [string]$script:ConfirmArgs.Text; $v2 = Get-FkWriteNs 'KAO'
Chk 'C58i' ($q1 -ceq 'stored' -and @([regex]::Matches($t1, [regex]::Escape($tFst))).Count -eq 1 -and $j1i.EndsWith(' ' + $tFst) -and $q1b -ceq 'small' -and $q2 -ceq 'stored' -and -not $t2.Contains('première relecture gardée') -and (Near $v2 4.4)) "cinq relectures SONY, disquettes KAO : premiere $q1 (ecriture suivante $v1 ns), remesuree $q1b, seconde $q2 (ecriture suivante $v2 ns)"
# Marque qui perd son tri : une de ses deux relectures sort du magasin ; dit dans la fenetre et au journal
Reset-Fk
Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY'), @(2.0, 'KAO'), @(2.0, 'KAO'), @(2.0, 'KAO'))
$s0 = Get-FkWriteNs 'SONY'; $q3 = Invoke-FkOffer 'KAO' 2.0 2 $true 'WJ'; $s1 = Get-FkWriteNs 'SONY'
$t3 = [string]$script:ConfirmArgs.Text; $j3 = [string]@($script:Log)[-1]; $sg3 = '+0.0;-0.0;0.0'
$tLost = "disquettes SONY : $(Format-UiNum $s1 $sg3) ns au lieu de $(Format-UiNum $s0 $sg3) ns, car il en reste moins de deux relectures gardées."
$script:Lang = 'en'; $e58j = @(Get-TargetRecalNotes @(@{ Head = 0; Phys = 1; First = 'KAO'; Lost = @(@{ Name = 'SONY'; Old = 10.3; New = 3.8 }) }) -Phys); $script:Lang = 'fr'
Chk 'C58j' ($q3 -ceq 'stored' -and [math]::Abs($s0 - $s1) -ge 2 -and $t3.Contains("Tête 0, $tLost") -and $t3.Contains("Tête 1, $tLost") -and $j3.Contains(" Tête 0, $tLost Tête 1, $tLost") -and $e58j.Count -eq 2 -and $e58j[0] -ceq 'Head 1, SONY disks: +3.8 ns instead of +10.3 ns, because fewer than two of their read-backs are still kept.' -and $e58j[1].StartsWith('KAO disks: first read-back kept;')) "SONY perd son tri : $s0 -> $s1 ns, dit ; journal « $j3 »"
# Propriete : valeur annoncee (avant, apres) = valeur du calcul de l ecriture (avant, apres), marques et dates d oubli tirees
[long]$xs = 77; $bad58 = @(); $nBr = 0
for ($k = 0; $k -lt 40; $k++) {
    Reset-Fk; $l = @()
    $xs = ($xs * 48271) % 2147483647; $nI = 1 + [int]($xs % 5)
    for ($i = 0; $i -lt $nI; $i++) { $xs = ($xs * 48271) % 2147483647; $l += , @(([double]([int]($xs % 300) - 150) / 10), @('KAO', 'SONY', '')[[int](($xs -shr 9) % 3)]) }
    Set-FkStore $l
    $xs = ($xs * 48271) % 2147483647
    if ($xs % 3 -eq 0) { [void](Set-TargetRecalSince 'ALPHA' 'BETA' ([datetime]::ParseExact(('2026-11-{0:00}' -f (1 + [int](($xs -shr 5) % 6))), 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture))) }
    $bn = @('KAO', 'SONY')[$k % 2]
    $m = New-FkMem -id 'WP'; $m.Brand = $bn
    $bf = Get-FkWriteNs $bn
    $up = Get-TargetRecalUpdate 'ALPHA' 'BETA' $m (Get-TargetRecalReadback $m (New-FkRead @{ 0 = -5.0; 1 = 3.0 } $GB) 0 $AT 'BETA' 'BETA') ([datetime]::ParseExact('2026-12-01', 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture))
    $st0 = Get-TargetRecalStep $up[0]
    foreach ($u in $up) { $script:TargetRecal[[string]$u.Key] = $u.New }
    if ($up[0].Br) { $nBr++ }
    if ([int]$st0.Old -ne [int][math]::Round($bf) -or [int]$st0.New -ne [int][math]::Round((Get-FkWriteNs $bn))) { $bad58 += $k }
}
Chk 'C58g' ($bad58.Count -eq 0 -and $nBr -ge 8) "40 magasins tires ($nBr tries par marque) : valeurs annoncees = valeurs de l ecriture, avant et apres ; ecarts : $($bad58.Count)"
$script:Lang = 'en'
$e58 = @((T 'Tête {0} : valeurs des disquettes {1}.'), (T 'Tête {0} : valeurs des disquettes {1} ; pour une marque dont moins de deux écritures ont été relues : {2}.'), (T 'Valeurs des disquettes {0} ; pour une marque dont moins de deux écritures ont été relues : {1} ns, au lieu de {2} ns (la fenêtre « Lecteurs » montre la valeur en vigueur, et celle de chaque marque qui a la sienne).'))
$script:Lang = 'fr'
Chk 'C58h' ($e58[0] -ceq 'Head {0}: values for {1} disks.' -and $e58[1] -ceq 'Head {0}: values for {1} disks; for a brand with fewer than two writes read back: {2}.' -and $e58[2] -ceq 'Values for {0} disks; for a brand with fewer than two writes read back: {1} ns, instead of {2} ns (the "Drives" window shows the value in force, and that of each brand that has its own).') 'textes anglais'

# =====================================================================================================================
'--- C59 : relecture jugee sur la liste des pistes ecrites (12.15, etape 12q)'
function New-FkKeys([int]$n, [string[]]$not = @()) { $k = @{}; foreach ($h in 0, 1) { for ($c = 0; $c -lt $n; $c++) { if ($not -notcontains "$c.$h") { $k["$c.$h"] = $true } } }; return $k }
function New-FkWrote([string]$wrote, [int]$n) { $m = New-FkMem -id 'WL'; $m.Tracks = $n; if ($wrote) { $m.Wrote = $wrote }; return $m }
function Invoke-FkRead($m, $rd, [int]$health = 0, [string]$path = '') {
    $script:LastTargetWrites = @{ 'ALPHA>BETA' = $m }; $script:Log.Clear(); $script:ConfirmN = 0; $script:ConfirmAns = $false
    return [string](Invoke-TargetRecalOffer @{ Kind = 'measure'; Health = $health; At = $AT; Ctx = @{ Drive = 'BETA' } } $rd $path)
}
Reset-Fk
$c59a = $false; $d59 = ''
try {
    $sp = ConvertTo-TrackSpans @((New-FkKeys 82 @('40.1', '5.0')).Keys); $bk = ConvertFrom-TrackSpans $sp
    $no = @(foreach ($q in '', '0-79', '2:0-79', '0:9-2', '0:0-999', '0:0-79;', '0:0-79;x', '0:,1') { (ConvertFrom-TrackSpans $q).Count })
    $d59 = $sp; $c59a = ($sp -ceq '0:0-4,6-81;1:0-39,41-81' -and $bk.Count -eq 162 -and -not $bk.ContainsKey('40.1') -and $bk.ContainsKey('81.1') -and (ConvertTo-TrackSpans @()) -ceq '' -and (ConvertTo-TrackSpans @('3.1')) -ceq '1:3' -and @($no | Where-Object { $_ -ne 0 }).Count -eq 0)
} catch { $d59 = "$($_.Exception.Message)" }
Chk 'C59a' $c59a "liste des pistes en texte court, aller-retour : $d59 ; textes illisibles : aucune liste"
# Fin d une ecriture : liste gardee, configuration (aller-retour), taille ; sans piste annoncee par gw : pas de champ
$script:TargetWritePending = New-FkMem -id 'WE1'; $script:TargetWritePending.Src = 'ALPHA'; $script:TargetWritePending.Tgt = 'BETA'
$stE = @{}; foreach ($k in @((New-FkKeys 82).Keys)) { $stE[$k] = @{ Bad = $false; Weak = $false; Level = 0; Ooc = 0.0; R3 = 1.5; R4 = 2.0; Cell = 2000; Asym = 0.0; Score = 60; J = 40 } }
$repE = @{ State = $stE; Written = (New-FkKeys 82 @('40.1')); HeadPrecomp = @{ 0 = '0=40'; 1 = '0=38' }; Zones = @() }
Complete-TargetWriteMemory $true $repE
$mE = $script:LastTargetWrites['ALPHA>BETA']
$j1 = Export-LastTargetWrites | ConvertTo-Json -Depth 12; $z1 = (Export-LastTargetWrites | ConvertTo-Json -Depth 12 -Compress).Length
$iE = Import-LastTargetWrites ($j1 | ConvertFrom-Json); $wE = [string]$script:LastTargetWrites['ALPHA>BETA'].Wrote
[void](Import-LastTargetWrites (($j1 -replace '"tracks":\s*163', '"tracks": 160') | ConvertFrom-Json)); $wBad = [string]$script:LastTargetWrites['ALPHA>BETA'].Wrote
$mE.Remove('Wrote'); $script:LastTargetWrites = @{ 'ALPHA>BETA' = $mE }; $z0 = (Export-LastTargetWrites | ConvertTo-Json -Depth 12 -Compress).Length
$hasW = (Export-LastTargetWrites | ConvertTo-Json -Depth 12).Contains('wrote')
$script:TargetWritePending = New-FkMem -id 'WE2'; $script:TargetWritePending.Src = 'ALPHA'; $script:TargetWritePending.Tgt = 'BETA'; $repE.Written = @{}
Complete-TargetWriteMemory $true $repE
$c59b = ($wE -ceq '0:0-81;1:0-39,41-81' -and [int]$iE.Bad -eq 0 -and $wBad -ceq '' -and -not $hasW -and -not $script:LastTargetWrites['ALPHA>BETA'].ContainsKey('Wrote') -and ($z1 - $z0) -gt 0 -and ($z1 - $z0) -lt 60)
Chk 'C59b' $c59b "memoire : « $wE », $($z1 - $z0) caracteres de plus dans la configuration ($z0 -> $z1) ; liste en desaccord avec le nombre de pistes, ou pistes inconnues de gw : pas de liste"
# Image au-dela du cylindre 79 : 164 pistes ecrites, mesure des cylindres 0 a 79
Reset-Fk
$rd80 = New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB
$m164 = New-FkWrote '0:0-81;1:0-81' 164
$tBey = "{0} piste(s) relue(s), l'écriture en a écrit {1}, au-delà du cylindre 79, avec une version précédente : réécrivez la disquette avec cette version, puis mesurez « Complet (0-79) », têtes 0+1"
$a1 = Invoke-FkRead $m164 $rd80; $cn1 = $script:ConfirmN
$evL = Get-TargetRecalReadback $m164 $rd80 0 $AT 'BETA' 'BETA'
$a2 = Invoke-FkRead $m164 (New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB 82)
$a3 = Invoke-FkRead (New-FkWrote '' 164) $rd80; $l3 = [string]@($script:Log)[-1]
Chk 'C59c' ($a1 -ceq 'declined' -and $cn1 -eq 1 -and (Near ([double]$evL.Heads['0'].Est) -6.0) -and [int]$evL.Heads['0'].N -eq 80 -and $a2 -ceq 'declined' -and $a3 -ceq 'refused' -and
              $l3.EndsWith('non proposé : ' + ($tBey -f '160', '164') + '.')) "164 pistes ecrites, 0 a 79 mesures : fenetre proposee ($a1), estimation $($evL.Heads['0'].Est) ns ; 0 a 81 mesures : proposee ; memoire sans liste : refus qui dit de reecrire (etape 12r)"
# Image a pistes vides : relues illisibles, sans signal ou avec un ancien contenu ; etat de la mesure critique
$rdV = New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB
$rdV['0.0'] = @{ Bad = $true; Weak = $false; Level = 2; Ooc = 0.0; R3 = 0.0; R4 = 0.0; Cell = 0.0 }
$rdV['40.1'] = @{ Bad = $false; NoSignal = $true; Weak = $false; Level = 0; Ooc = 0.0; R3 = 1.9; R4 = 2.6; Cell = 900 }
for ($c = 61; $c -lt 80; $c++) { $rdV["$c.0"].R3 = 1.6; $rdV["$c.0"].R4 = 2.1 }
$mV = New-FkWrote '0:1-60;1:0-39,41-79' 139
$b1 = Invoke-FkRead $mV $rdV 2; $lb = (@($script:Log) -join ' | ')
$evV = Get-TargetRecalReadback $mV $rdV 2 $AT 'BETA' 'BETA'
Chk 'C59d' ($b1 -ceq 'declined' -and [int]$evV.Heads['0'].N -eq 60 -and $evV.Ok -and $evV.Heads['0'].Ok -and $evV.Heads['1'].Ok -and [int]$evV.Heads['1'].N -eq 79 -and [math]::Abs([double]$evV.Heads['0'].Est + 6.0) -le 0.5 -and (Near ([double]$evV.Heads['1'].Est) -4.0)) "pistes non ecrites (illisible, sans signal, ancien contenu) hors du jugement malgre l etat critique de la mesure : $b1, $($evV.Heads['0'].N) et $($evV.Heads['1'].N) pistes retenues$(if ($lb) { ' ; ' + $lb })"
# Une piste ECRITE en defaut refuse toujours, elle seule nommee
$rdV['10.1'] = @{ Bad = $true; Weak = $false; Level = 2; Ooc = 0.0; R3 = 0.0; R4 = 0.0; Cell = 0.0 }
$b2 = Invoke-FkRead $mV $rdV 2; $lb2 = [string]@($script:Log)[-1]
$rdN = New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB; $rdN['12.0'] = @{ Bad = $false; NoSignal = $true; Weak = $false; Level = 0; Ooc = 0.0; R3 = 1.9; R4 = 2.6; Cell = 900 }
$b3 = Invoke-FkRead $m164 $rdN; $lb3 = [string]@($script:Log)[-1]
Chk 'C59e' ($b2 -ceq 'refused' -and $lb2.Contains('en erreur ou instable(s) : 10.1)') -and -not $lb2.Contains('40.1') -and $b3 -ceq 'refused' -and $lb3.Contains('piste(s) relue(s) sans signal : 12.0)')) "piste ecrite illisible : « $lb2 » ; piste ecrite sans signal : refus"
# Mesure incomplete : refus qui dit quoi mesurer ; image ordinaire : texte d avant ; autant de pistes, mais d autres : refus
$rd40 = New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB 78
$d1 = Invoke-FkRead $m164 $rd40; $ld1 = [string]@($script:Log)[-1]
$d2 = Invoke-FkRead (New-FkWrote '0:0-79;1:0-79' 160) $rd40; $ld2 = [string]@($script:Log)[-1]
$rdO = @{}; for ($c = 20; $c -lt 60; $c++) { foreach ($h in 0, 1) { $rdO["$c.$h"] = $rd80["$c.$h"] } }
$d3 = Invoke-FkRead (New-FkWrote '0:0-39;1:0-39' 80) $rdO
$script:Lang = 'en'; $te = (T "la mesure ne contient pas {0} piste(s) écrite(s) ({1}) : mesurez « Complet (0-79) », têtes 0+1"); $script:Lang = 'fr'
Chk 'C59f' ($d1 -ceq 'refused' -and $ld1.EndsWith('non proposé : la mesure ne contient pas 4 piste(s) écrite(s) (78.0, 78.1, 79.0, 79.1) : mesurez « Complet (0-79) », têtes 0+1.') -and $d2 -ceq 'refused' -and
              $ld2.EndsWith("non proposé : 156 piste(s) relue(s), l'écriture en a écrit 160 : mesurez les mêmes cylindres et les mêmes têtes.") -and $d3 -ceq 'refused' -and $te -ceq 'the measurement lacks {0} written track(s) ({1}): measure "Full (0-79)", heads 0+1') "mesure incomplete : « $ld1 » ; image ordinaire : texte d avant ; 80 pistes mesurees qui ne sont pas les 80 ecrites : $d3"
# Cas nominal : memes pistes, avec ou sans liste : meme jugement, meme fenetre, meme journal
$nom = @(foreach ($wr in '', '0:0-79;1:0-79') { $rg = Invoke-FkRead (New-FkWrote $wr 160) $rd80; "$rg # $($script:ConfirmArgs.Text) # $(@($script:Log) -join ' | ') # $(Get-TargetRecalReadback (New-FkWrote $wr 160) $rd80 1 $AT 'BETA' 'BETA' | ForEach-Object { "$($_.Ok) $($_.Fam) $(@($_.Why | ForEach-Object { $_.Text }) -join ' ') $($_.Heads['0'].Est) $($_.Heads['1'].N)" })" })
Chk 'C59g' ($nom[0].StartsWith('declined') -and $nom[0] -ceq $nom[1]) 'mesure et ecriture sur les memes pistes : resultat, fenetre et journal identiques avec et sans la liste'
# Mesure continue : etendue a mesurer selon l image
$lt = @(foreach ($m in (New-FkWrote '' 160), (New-FkWrote '0:0-79;1:0-79' 160), $m164, $mV) { $script:AlignLoop = $true; $script:QualView = @{ Pass = 1 }; [void](Invoke-FkRead $m $rd80); [string]@($script:Log)[-1] }); $script:AlignLoop = $false
Chk 'C59h' ($lt[0] -ceq $lt[1] -and $lt[0].EndsWith("(mêmes cylindres et mêmes têtes que l'écriture).") -and $lt[2] -ceq $lt[3] -and $lt[2].EndsWith('Faites une mesure simple de la disquette écrite le 22/11/2026 10:00 (« Complet (0-79) », têtes 0+1).')) "mesure continue : « $($lt[2]) » ; image ordinaire : texte d avant"
# Pistes protegees et adaptees : disquette reconnue (SCP synthetique de 4 pistes), etendue differente de l ecriture
$mP = New-FkWrote '0:0-81;1:0-81' 164; $mP.Fp = $fpA; $mP.FpTn = 0; $mP.FpCell = 2000.0; $mP.Prot = [string[]]@('0.1', '81.0'); $mP.Mix = [string[]]@('1.0')
$script:LastTargetWrites = @{ 'ALPHA>BETA' = $mP }
$k1 = Get-TargetWriteProt 'BETA' $mA $pA; $x1 = Get-TargetWriteMix 'BETA' $mA $pA
$mP.Wrote = '0:0-81;1:1-81'; $mP.Tracks = 163; $k2 = Get-TargetWriteProt 'BETA' $mA $pA
$mP.Remove('Wrote'); $k3 = Get-TargetWriteProt 'BETA' $mA $pA; $x3 = Get-TargetWriteMix 'BETA' $mA $pA
$mP.Wrote = '0:0-81;1:0-81'; $mP.Tracks = 164; $mP.Fp = $null; $k4 = Get-TargetWriteProt 'BETA' $mA $pA
Chk 'C59i' ($k1 -and (@($k1.Prot.Keys) -join ',') -ceq '0.1' -and (@($x1.Keys) -join ',') -ceq '1.0' -and $null -eq $k2 -and $null -eq $k3 -and $x3.Count -eq 0 -and $null -eq $k4) 'disquette reconnue : pistes protegees et adaptees ecartees quelle que soit l etendue ; protegee non ecrite, memoire sans liste ou disquette non reconnue : comme avant'

# Cylindres 80 et 81 mesures aussi, l un illisible, puis l autre manquant : ils ne sont pas exiges
$rd82 = New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB 82
$rd82['81.1'] = @{ Bad = $true; Weak = $false; Level = 2; Ooc = 0.0; R3 = 0.0; R4 = 0.0; Cell = 0.0 }
$g1 = Invoke-FkRead $m164 $rd82 2; $rd82.Remove('80.1'); $g2 = Invoke-FkRead $m164 $rd82 2
$rd82['10.0'] = $rd82['81.1']; $g3 = Invoke-FkRead $m164 $rd82 2; $lg3 = [string]@($script:Log)[-1]
Chk 'C59j' ($g1 -ceq 'declined' -and $g2 -ceq 'declined' -and $g3 -ceq 'refused' -and $lg3.Contains(': 10.0)') -and -not $lg3.Contains('81.1')) "0 a 81 mesures, 81.1 illisible : $g1 ; sans 80.1 : $g2 ; 10.0 illisible : « $lg3 »"
# Fin d une ecriture aux pistes trop peu nombreuses : pas de promesse que la relecture refuserait ; seuil exact
function Invoke-FkEnd([string]$wrote, [string[]]$prot = @(), [string]$ks0 = 'mesure') {
    $script:LastTargetWrites = @{}; $script:Log.Clear(); $p = New-FkMem -id 'WF1'; $p.Src = 'ALPHA'; $p.Tgt = 'BETA'; $p.Prot = $prot; $p.H['0'].KSrc = $ks0; $script:TargetWritePending = $p
    $wk = ConvertFrom-TrackSpans $wrote; $st = @{}; foreach ($k in @($wk.Keys)) { $st[$k] = $stE['1.0'] }
    Complete-TargetWriteMemory $true @{ State = $st; Written = $wk; HeadPrecomp = @{ 0 = '0=40'; 1 = '0=38' }; Zones = @() }
    return (@($script:Log) -join ' | ')
}
$mn = [int]$script:TargetRecalMinTracks; $tFew = 'La tête {0} ne servira pas à ce recalage : trop peu de pistes y ont été écrites (il en faut ' + $mn + ' sur les cylindres 0 à 79, sans compter les pistes protégées ou adaptées à leur longueur).'
$f1 = Invoke-FkEnd "0:0-79;1:0-$($mn - 1)"; $f2 = Invoke-FkEnd "0:0-79;1:0-$($mn - 2)"; $f3 = Invoke-FkEnd "0:0-79;1:0-$($mn - 1)" @('5.1')
$f4 = Invoke-FkEnd "0:$(82 - $mn)-81;1:0-30"; $f5 = Invoke-FkEnd "0:0-79;1:0-30" @() 'lecteur'
$f6 = Invoke-FkRead $script:LastTargetWrites['ALPHA>BETA'] $rd80; $l6 = [string]@($script:Log)[-1]
$c59k = ($f1.Contains('pourra recaler') -and -not $f1.Contains('ne servira pas') -and $f2.Contains('pourra recaler') -and $f2.Contains(($tFew -f '1')) -and $f3.Contains(($tFew -f '1')) -and
         $f4.Contains('elle ne pourra pas recaler la courbe croisée ALPHA → BETA.') -and $f4.Contains(($tFew -f '0, 1')) -and -not $f4.Contains('pourra recaler') -and
         $f5.Contains("La tête 0 ne servira pas à ce recalage : son facteur n'a pas été mesuré") -and $f5.Contains(($tFew -f '1')) -and -not $f5.Contains('pourra recaler') -and $f6 -ceq 'refused' -and $l6.Contains('tête 1 : 31 piste(s) écrite(s) sur les cylindres 0 à 79'))
Chk 'C59k' $c59k "$mn pistes par tete : promesse ; une de moins ou une protegee : tete nommee ; aucune tete : « $f4 » ; relecture : « $l6 »"

# C59l (etape 12r) : memoire sans liste au-dela de « Complet (0-79) » : jamais « memes cylindres » ; bornes 160 / 161 pistes sur
# deux tetes, 80 / 82 sur une ; meme etendue relue : pas de refus sur le compte ; image ordinaire et liste connue : textes d avant.
# Etape 12u : moins de pistes que « Complet (0-79) » (B 'v') : cylindres choisis, ou image a pistes vides qui peut depasser le
# cylindre 79 : les deux cas sont dits ; bornes 159 / 160 et 79 / 80 ; nombre de pistes inconnu (0) : texte d avant
$tOrd = "{0} piste(s) relue(s), l'écriture en a écrit {1} : mesurez les mêmes cylindres et les mêmes têtes"
$tLpB = 'Recalage de la courbe croisée ALPHA → BETA : non proposé pendant une mesure continue. La disquette a été écrite le 22/11/2026 10:00 avec une version précédente, au-delà du cylindre 79 : réécrivez-la avec cette version, puis faites une mesure simple (« Complet (0-79) », têtes 0+1).'
$tVag = "{0} piste(s) relue(s), l'écriture en a écrit {1}, mais Studio n'a pas gardé lesquelles : si vous aviez choisi à l'écriture une partie des cylindres 0 à 79, mesurez ces mêmes cylindres et les mêmes têtes ; sinon (image à pistes vides ou au-delà du cylindre 79, par exemple), réécrivez la disquette avec cette version, puis mesurez « Complet (0-79) », têtes 0+1"
$tLpV = "Recalage de la courbe croisée ALPHA → BETA : non proposé pendant une mesure continue. Studio n'a pas gardé la liste des pistes écrites le 22/11/2026 10:00 : si vous aviez choisi à l'écriture une partie des cylindres 0 à 79, faites une mesure simple de ces mêmes cylindres et des mêmes têtes ; sinon (image à pistes vides ou au-delà du cylindre 79, par exemple), réécrivez la disquette avec cette version, puis faites une mesure simple (« Complet (0-79) », têtes 0+1)."
$b59 = @(); Reset-Fk
foreach ($c in @(@{ T = 160; H = @(0, 1); B = 'o' }, @{ T = 161; H = @(0, 1); B = 'b' }, @{ T = 164; H = @(0, 1); B = 'b' }, @{ T = 80; H = @(0); B = 'o' }, @{ T = 82; H = @(0); B = 'b' }, @{ T = 82; H = @(0, 1); B = 'v' }, @{ T = 162; H = @(); B = 'b' },
                 @{ T = 159; H = @(0, 1); B = 'v' }, @{ T = 154; H = @(0, 1); B = 'v' }, @{ T = 79; H = @(0); B = 'v' }, @{ T = 159; H = @(); B = 'v' }, @{ T = 0; H = @(0, 1); B = 'o' })) {
    $m = New-FkWrote '' $c.T; $m.Heads = [int[]]$c.H; $q = "$($c.T) pistes, $(@($c.H).Count) tete(s)"
    $why = @((Get-TargetRecalReadback $m $rd40 0 $AT 'BETA' 'BETA').Why | Where-Object { $_.Code -ceq 'tracks' } | ForEach-Object { [string]$_.Text })
    if ($why.Count -ne 1 -or $why[0] -cne (@{ o = $tOrd; b = $tBey; v = $tVag }[$c.B] -f '156', "$($c.T)")) { $b59 += "refus, $q" }
    $script:AlignLoop = $true; $script:QualView = @{ Pass = 1 }; [void](Invoke-FkRead $m $rd80); $lq = [string]@($script:Log)[-1]; $script:AlignLoop = $false
    if (($c.B -ceq 'b') -ne ($lq -ceq $tLpB) -or ($c.B -ceq 'v') -ne ($lq -ceq $tLpV) -or ($c.B -ceq 'b' -and $lq.Contains('mêmes cylindres')) -or ($c.B -ceq 'o' -and -not $lq.EndsWith("(mêmes cylindres et mêmes têtes que l'écriture)."))) { $b59 += "continue, $q" }
}
# Image de 82 cylindres a 10 pistes vides ecrite par une version anterieure : « Complet (0-79) » relit 160 pistes, plus que les 154 ecrites
if ((Invoke-FkRead (New-FkWrote '' 154) $rd80) -cne 'refused' -or -not ([string]@($script:Log)[-1]).EndsWith('non proposé : ' + ($tVag -f '160', '154') + '.')) { $b59 += "154 pistes, 0 a 79 relus : $(@($script:Log)[-1])" }
# Cylindres 0 a 39 choisis a l ecriture : les memes relus, aucun refus sur le compte ; toute la disquette relue : les deux cas
$rdH = New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB 40
if (@((Get-TargetRecalReadback (New-FkWrote '' 80) $rdH 0 $AT 'BETA' 'BETA').Why | Where-Object { $_.Code -ceq 'tracks' }).Count) { $b59 += '80 pistes, memes cylindres relus' }
$rdH = New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB 60; if ((Invoke-FkRead (New-FkWrote '' 120) $rdH) -cne 'declined') { $b59 += "120 pistes, memes cylindres relus : $(@($script:Log)[-1])" }
if (-not (@((Get-TargetRecalReadback (New-FkWrote '' 80) $rd80 0 $AT 'BETA' 'BETA').Why | Where-Object { $_.Code -ceq 'tracks' } | ForEach-Object { [string]$_.Text }) -join '|').Equals(($tVag -f '160', '80'))) { $b59 += '80 pistes, tout relu' }
# Memoire avec la liste : jamais le texte des deux cas
foreach ($m in (New-FkWrote '0:0-59;1:0-59' 120), (New-FkWrote '0:1-60;1:0-39,41-79' 139)) {
    if (@((Get-TargetRecalReadback $m $rdO 0 $AT 'BETA' 'BETA').Why | Where-Object { ([string]$_.Text).Contains('lesquelles') }).Count) { $b59 += "liste connue, $($m.Tracks) pistes" }
    $script:AlignLoop = $true; $script:QualView = @{ Pass = 1 }; [void](Invoke-FkRead $m $rd80); $lq = [string]@($script:Log)[-1]; $script:AlignLoop = $false
    if (-not $lq.Contains('non proposé pendant une mesure continue') -or $lq.Contains('pas gardé la liste')) { $b59 += "liste connue, continue, $($m.Tracks) pistes" }
}
if ((Invoke-FkRead (New-FkWrote '' 164) (New-FkRead @{ 0 = 6.0; 1 = 4.0 } $GB 82)) -cne 'declined') { $b59 += 'meme etendue relue' }
$script:Lang = 'en'; $eB = @((T $tBey), (T $tLpB.Replace('ALPHA', '{0}').Replace('BETA', '{1}').Replace('22/11/2026 10:00', '{2}'))); $script:Lang = 'fr'
if ($eB[0] -cne '{0} track(s) read back, the write wrote {1}, beyond cylinder 79, with an earlier version: write the disk again with this version, then measure "Full (0-79)", heads 0+1' -or -not $eB[1].EndsWith('with an earlier version, beyond cylinder 79: write it again with this version, then make a single measurement ("Full (0-79)", heads 0+1).')) { $b59 += 'anglais' }
$script:Lang = 'en'; $eV = @((T $tVag), (T $tLpV.Replace('ALPHA', '{0}').Replace('BETA', '{1}').Replace('22/11/2026 10:00', '{2}'))); $script:Lang = 'fr'
if ($eV[0] -cne '{0} track(s) read back, the write wrote {1}, but Studio did not keep which ones: if you had chosen part of cylinders 0 to 79 for the write, measure those same cylinders and the same heads; otherwise (image with empty tracks or beyond cylinder 79, for example), write the disk again with this version, then measure "Full (0-79)", heads 0+1' -or
    $eV[1] -cne 'Cross curve adjustment {0} → {1}: not offered during a continuous measurement. Studio did not keep the list of tracks written on {2}: if you had chosen part of cylinders 0 to 79 for the write, make a single measurement of those same cylinders and the same heads; otherwise (image with empty tracks or beyond cylinder 79, for example), write the disk again with this version, then make a single measurement ("Full (0-79)", heads 0+1).') { $b59 += 'anglais, deux cas' }
Chk 'C59l' ($b59.Count -eq 0) "memoire sans liste d une image au-dela du cylindre 79 : reecrire puis « Complet (0-79) » ; moins de pistes : les deux cas possibles ; image ordinaire : textes d avant ; ecarts : $(if ($b59.Count) { $b59 -join ' ; ' } else { 'aucun' })"

# =====================================================================================================================
'--- C60 : valeur de chaque marque a la page « Lecteurs » (12.15, etape 12r)'
# Texte de Get-TargetRecalSummaryText (page et fenetre « Lecteurs ») : valeur montree = valeur du calcul de l ecriture
# (Get-TargetRecalPlan), par tete ; aucune marque avec sa propre valeur : texte d avant, mot pour mot
# (espaces insecables lues comme des espaces, sauf dans le controle qui les cherche)
$sgM = '+0.0;-0.0;0.0'
$pBr = "Pour une marque dont au moins deux écritures ont été relues, l'écriture emploie sa propre valeur : "
function Get-FkSum { return ([string](Get-TargetRecalSummaryText 'ALPHA' 'BETA' 'std') -replace '\s', ' ') }
function Get-FkBrTxt([string]$b, [int[]]$hs = @(0, 1)) { return ($b + ' (' + (@(foreach ($h in $hs) { "tête $h " + (Format-UiNum (Get-FkWriteNs $b $h) $sgM).Replace('-', '−') + ' ns' }) -join ', ') + ')') }
$b60 = @(); $t60 = @()
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(4.0, 'KAO'), @(3.0, ''), @(3.0, ''))
$s0 = Get-FkSum; if ($s0.Contains('marque') -or -not $s0.EndsWith('4 relecture(s), dernière le 20/11/2026.')) { $b60 += "aucune marque : $s0" }
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(-6.0, 'KAO'), @(-6.0, 'KAO'))
$s1 = Get-FkSum; $t60 += $s1
if (-not $s1.EndsWith('dernière le 20/11/2026. ' + $pBr + (Get-FkBrTxt 'KAO') + '.') -or -not $s1.Contains('−') -or (Get-FkWriteNs 'KAO') -ge 0 -or (Get-TargetRecalSummaryText 'ALPHA' 'BETA' 'std') -notmatch 'KAO \(tête\u00A00\u00A0\u22124,6\u00A0ns, tête\u00A01') { $b60 += "une marque : $s1" }
# Trois marques : les magasins des deux tetes different ; la tete ou la marque n a pas deux relectures n est pas dite (elle recoit la valeur de toutes les marques)
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY'), @(4.0, 'KAO'), @(4.0, 'KAO'))
$itT = @((New-FkItem 'V1' 9.0 '2026-11-01 10:00:00' 'TDK'), (New-FkItem 'V2' 9.0 '2026-11-02 10:00:00' 'TDK'), (New-FkItem 'V3' 2.0 '2026-11-03 10:00:00' 'KAO'), (New-FkItem 'V4' 2.0 '2026-11-04 10:00:00' 'KAO'))
$eT = $script:TargetRecal['ALPHA>BETA|std_h1']; $eT.Items = $itT; $eT.N = 4; $eT.Ns = (Get-TargetRecalNs $itT)
$s3 = Get-FkSum; $t60 += $s3
if (-not $s3.EndsWith($pBr + (Get-FkBrTxt 'KAO') + ' ; ' + (Get-FkBrTxt 'SONY' @(0)) + ' ; ' + (Get-FkBrTxt 'TDK' @(1)) + '.') -or -not (Near (Get-FkWriteNs 'SONY' 1) ([double]$eT.Ns)) -or (Near (Get-FkWriteNs 'KAO' 1) ([double]$eT.Ns))) { $b60 += "trois marques : $s3" }
$script:Lang = 'en'; $s3e = Get-FkSum; $script:Lang = 'fr'
if (-not $s3e.Contains("For a brand with at least two writes read back, the write uses its own value: KAO (head 0") -or $s3e.Contains('tête')) { $b60 += "anglais : $s3e" }
# Une seule tete recalee ; relectures oubliees : la marque n a plus sa valeur ; courbe recalibree : « Sans effet » reste en dernier
$script:TargetRecal.Remove('ALPHA>BETA|std_h1'); $s4 = Get-FkSum
if (-not $s4.EndsWith((Get-FkBrTxt 'KAO' @(0)) + ' ; ' + (Get-FkBrTxt 'SONY' @(0)) + '.')) { $b60 += "une tete : $s4" }
$script:TargetRecal['ALPHA>BETA|std_h0'].XDate = '01/01/2026 10:00'; $s5 = Get-FkSum
# Etape 12s : sans effet sur toutes ses tetes : l ecriture n emploie aucune valeur de marque, la phrase des marques n est pas dite
if (-not $s5.EndsWith('dernière le 20/11/2026. Sans effet : courbe croisée recalibrée ou calcul changé depuis.') -or $s5.Contains('marque') -or (Get-FkWriteNs 'KAO') -ne 0 -or (Get-FkWriteNs 'SONY') -ne 0) { $b60 += "sans effet : $s5" }
# Une tete sur deux sans effet : la phrase des marques ne donne que la valeur de l autre, et la tete sans effet est nommee
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY')); $script:TargetRecal['ALPHA>BETA|std_h0'].XDate = '01/01/2026 10:00'; $s7 = Get-FkSum
if (-not $s7.EndsWith($pBr + (Get-FkBrTxt 'SONY' @(1)) + '. Tête 0 : sans effet, courbe croisée recalibrée ou calcul changé depuis.') -or (Get-FkWriteNs 'SONY' 0) -ne 0 -or (Get-FkWriteNs 'SONY' 1) -eq 0) { $b60 += "une tete sans effet : $s7" }
$script:Lang = 'en'; $s7e = Get-FkSum; $script:Lang = 'fr'
if (-not $s7e.EndsWith('Head 0: no effect, cross curve recalibrated or calculation changed since.')) { $b60 += "une tete sans effet, anglais : $s7e" }
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY'), @(4.0, 'KAO'), @(4.0, 'KAO'))
[void](Set-TargetRecalSince 'ALPHA' 'BETA' ([datetime]::ParseExact('2026-11-03', 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)))
$s6 = Get-FkSum
if ($s6.Contains('SONY') -or -not $s6.EndsWith($pBr + (Get-FkBrTxt 'KAO') + '.')) { $b60 += "relectures oubliees : $s6" }
Chk 'C60' ($b60.Count -eq 0) "aucune marque : texte d avant ; une, trois marques : « $($t60 -join ' » / « ') » ; ecarts : $(if ($b60.Count) { $b60 -join ' // ' } else { 'aucun' })"

# =====================================================================================================================
'--- C61 : la valeur d une marque part de celle de toutes les disquettes (12.15, etape 12t)'
# Attentes calculees ici d apres la regle, sans les fonctions testees : f(n) = n / (n + 1/3) = 3n / (3n + 1) ; toutes les
# disquettes f(n) x m ; marque a deux relectures ou plus f(n) x (m + f(nb) x (mb - m)) ; plafond 32 ns. Calcul en [decimal],
# compare avant l arrondi (0,05 ns) : aucune moitie de decimale ne depend du sens de l arrondi. $l : @(@(estimation, marque))
function Get-ExpMean($l) { [decimal]$s = 0; foreach ($x in $l) { $s += [decimal]$x[0] }; return $s / @($l).Count }
function Get-ExpNs($l, [string]$brand) {
    $l = @($l); if ($l.Count -eq 0) { return [decimal]0 }
    $b = @($l | Where-Object { $brand -and [string]$_[1] -eq $brand }); [decimal]$n = $l.Count; [decimal]$nb = $b.Count
    [decimal]$m = Get-ExpMean $l; $v = $m
    if ($nb -ge 2) { $v = $m + ((Get-ExpMean $b) - $m) * 3 * $nb / (3 * $nb + 1) }
    return [math]::Max([decimal]-32, [math]::Min([decimal]32, $v * 3 * $n / (3 * $n + 1)))
}
function Test-Exp([double]$got, [decimal]$want) { return ([math]::Abs($got - [double]$want) -le 0.05 + 1e-9 -and (Near ($got * 10) ([math]::Round($got * 10)) 1e-6)) }
# Magasin d une tete ($l), relectures du 01/11/2026 et des jours suivants
function Set-FkHead([int]$h, $l) {
    $i = 0; $its = @(foreach ($x in $l) { $i++; New-FkItem "V$i" ([double]$x[0]) ('2026-11-{0:00} 10:00:00' -f $i) ([string]$x[1]) })
    $script:TargetRecal["ALPHA>BETA|std_h$h"] = @{ Ns = (Get-TargetRecalNs $its); N = $its.Count; Items = $its; XDate = $XD; XKey = "std_h$h"; Calc = $script:CalibCalc; At = '2026-11-20 10:00:00' }
}
function Get-FkNs([int]$h = 0) { return [double]$script:TargetRecal["ALPHA>BETA|std_h$h"].Ns }
# C61a : le defaut. Relectures KAO de meme moyenne (28,2) que les autres : a la seconde, le seul tri rapprochait la valeur KAO de
# zero de 2 ns (6/7 au lieu de 15/16 de la moyenne) et ouvrait la fenetre
Reset-Fk; Set-FkStore @(@(30.2, ''), @(26.2, ''), @(28.2, ''), @(28.2, 'KAO'))
$a0 = Get-FkWriteNs 'KAO'; $ra = Invoke-FkOffer 'KAO' 28.2 26 $false 'WA2'; $la = [string]@($script:Log)[-1]
Set-FkStore @(@(30.2, ''), @(26.2, ''), @(28.2, ''), @(28.2, 'KAO'), @(28.2, 'KAO')); $a1 = Get-FkWriteNs 'KAO'
Chk 'C61a' ($ra -ceq 'small' -and $script:ConfirmN -eq 0 -and $la.Contains('recalage en vigueur +26,0 ns, +26,4 ns avec cette relecture') -and (Near $a0 26.0) -and (Near $a1 26.4) -and $a1 -eq (Get-FkNs)) "seconde relecture KAO egale aux autres : $ra, ecriture KAO $a0 -> $a1 ns, toutes les disquettes $(Get-FkNs) ns"
# C61b : toutes les relectures qui comptent sont de la marque : valeur de toutes les disquettes, egalite stricte des nombres
$b61 = 0; $n61 = 0; [long]$xs = 4242
for ($k = 0; $k -lt 40; $k++) {
    $l = @(); $nI = 2 + ($k % 4)
    for ($i = 0; $i -lt $nI; $i++) { $xs = ($xs * 48271) % 2147483647; $l += , @(([double]([int]($xs % 8000) - 4000) / 100), @('KAO', ' kao ')[$i % 2]) }
    Reset-Fk; Set-FkStore $l; $n61++
    if ((Get-FkWriteNs 'KAO') -ne (Get-FkNs) -or -not (Test-Exp (Get-FkNs) (Get-ExpNs @($l) ''))) { $b61++ }
}
Chk 'C61b' ($b61 -eq 0 -and $n61 -eq 40) "$n61 magasins d une seule marque : valeur de la marque strictement egale a celle de toutes les disquettes ; ecarts : $b61"
# C61c : moyenne de la marque egale a la moyenne de toutes : egalite stricte aussi, sans pas propre au tri
$b61 = 0; $n61 = 0
for ($k = 0; $k -lt 40; $k++) {
    $xs = ($xs * 48271) % 2147483647; $m = [double]([int]($xs % 5000) - 2500) / 100
    $xs = ($xs * 48271) % 2147483647; $d = [double]($xs % 700) / 100; $xs = ($xs * 48271) % 2147483647; $e = [double]($xs % 700) / 100
    $l = @(@([math]::Round($m + $d, 2), 'KAO'), @([math]::Round($m - $e, 2), 'SONY'), @([math]::Round($m - $d, 2), 'KAO'), @([math]::Round($m + $e, 2), ''))
    if ($k % 2) { $l += , @($m, 'TDK') }
    Reset-Fk; Set-FkStore $l; $n61++
    if ((Get-FkWriteNs 'KAO') -ne (Get-FkNs)) { $b61++ }
}
Chk 'C61c' ($b61 -eq 0 -and $n61 -eq 40) "$n61 magasins ou la marque a la moyenne de toutes : meme valeur, aucun saut ; ecarts : $b61"
# C61d : valeurs a la main. SONY 12, 12, 9 et KAO 4, 3 : m = 8 ; KAO 15/16 x (8 + 6/7 x (3,5 - 8)) = 3,88 ; SONY
# 15/16 x (8 + 9/10 x 3) = 10,03 ; TDK, sans relecture, et sans marque : 7,5. Une seule relecture TDK : toutes
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(4.0, 'KAO'), @(12.0, 'SONY'), @(3.0, 'KAO'), @(9.0, 'SONY'))
$d1 = @((Get-FkWriteNs 'KAO'), (Get-FkWriteNs 'SONY'), (Get-FkWriteNs 'TDK'), (Get-FkWriteNs ''))
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(4.0, 'KAO'), @(-3.0, 'TDK')); $d2 = @((Get-FkWriteNs 'KAO'), (Get-FkWriteNs 'TDK'), (Get-FkNs))
Chk 'C61d' ((Near $d1[0] 3.9) -and (Near $d1[1] 10.0) -and (Near $d1[2] 7.5) -and (Near $d1[3] 7.5) -and $d2[0] -eq $d2[2] -and $d2[1] -eq $d2[2] -and (Near $d2[2] 3.9)) "KAO $($d1[0]), SONY $($d1[1]), marque sans relecture $($d1[2]), sans marque $($d1[3]) ; marques a une seule relecture : $($d2[0]), $($d2[1])"
# C61e : 80 magasins tires, deux tetes differentes, dates d oubli, estimations fortes (plafond). Partout la valeur du calcul de
# l essai : ecriture, page « Lecteurs », relecture (avant, apres, marque qui perd son tri) ; entre la valeur de toutes les
# disquettes et f(n) x moyenne de la marque ; sans tri : valeur de toutes, a la decimale
[long]$xs = 90210; $b61 = @(); $nTri = 0; $nCap = 0; $nSince = 0; $nLost = 0; $nNo = 0
for ($k = 0; $k -lt 80; $k++) {
    Reset-Fk; $L = @{}; $big = $(if ($k % 4 -eq 0) { 45.0 } else { 0.0 })
    foreach ($h in 0, 1) {
        $l1 = @(); $xs = ($xs * 48271) % 2147483647; $nI = $(if ($k % 2) { 5 } else { 1 + [int]($xs % 5) })   # magasin plein une fois sur deux
        for ($i = 0; $i -lt $nI; $i++) { $xs = ($xs * 48271) % 2147483647; $l1 += , @([math]::Round($big + ([int]($xs % 3000) - 1500) / 100, 2), @('KAO', 'SONY', '')[[int](($xs -shr 9) % 3)]) }
        $L[$h] = $l1; Set-FkHead $h $l1
    }
    $d0 = 0; $xs = ($xs * 48271) % 2147483647
    if ($xs % 3 -eq 0) { $d0 = 1 + [int](($xs -shr 5) % 5); $nSince++; [void](Set-TargetRecalSince 'ALPHA' 'BETA' ([datetime]::ParseExact(('2026-11-{0:00}' -f $d0), 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture))) }
    $sum = Get-FkSum; $live = @{}
    foreach ($h in 0, 1) {
        $live[$h] = @(for ($i = 0; $i -lt $L[$h].Count; $i++) { if ($i + 1 -ge $d0) { , $L[$h][$i] } })
        $g = Get-ExpNs $live[$h] ''
        foreach ($b in 'KAO', 'SONY', 'TDK', '') {
            $w = Get-FkWriteNs $b $h; $ex = Get-ExpNs $live[$h] $b; $bi = @($live[$h] | Where-Object { $b -and [string]$_[1] -eq $b })
            if (-not (Test-Exp $w $ex)) { $b61 += "$k tete $h $b : ecriture $w, attendu $ex" }
            if ($bi.Count -ge 2) {
                if ($bi.Count -lt $live[$h].Count) { $nTri++; if ([math]::Abs($ex) -eq 32) { $nCap++ } }
                [decimal]$n = $live[$h].Count; $q = [math]::Max([decimal]-32, [math]::Min([decimal]32, (Get-ExpMean $bi) * 3 * $n / (3 * $n + 1)))
                if ($w -lt [double][math]::Min($g, $q) - 0.05 - 1e-9 -or $w -gt [double][math]::Max($g, $q) + 0.05 + 1e-9) { $b61 += "$k tete $h $b : $w hors de [$g ; $q]" }
                if (-not $sum.Contains("tête $h " + (Format-UiNum $w $sgM).Replace('-', '−') + ' ns')) { $b61 += "$k tete $h $b : page « Lecteurs » $sum" }
            } else { $nNo++; if ($w -ne (Get-FkNs $h)) { $b61 += "$k tete $h $b : $w sans tri, magasin $(Get-FkNs $h)" } }
        }
    }
    $bn = @('KAO', 'SONY')[$k % 2]; $m = New-FkMem -id 'WP'; $m.Brand = $bn
    $up = Get-TargetRecalUpdate 'ALPHA' 'BETA' $m (Get-TargetRecalReadback $m (New-FkRead @{ 0 = -5.0; 1 = 3.0 } $GB) 0 $AT 'BETA' 'BETA') ([datetime]::ParseExact('2026-12-01', 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture))
    foreach ($u in $up) {
        $h = [int]$u.Phys; $all = @($L[$h]) + , @(([double]@($u.New.Items)[-1].Est), $bn)
        $kept = @(for ($i = [math]::Max(0, $all.Count - 5); $i -lt $all.Count; $i++) { if ($i + 1 -ge $d0 -or $i -eq $all.Count - 1) { , $all[$i] } })
        $x0 = Get-ExpNs $live[$h] $bn; $x1 = Get-ExpNs $kept $bn
        $v0 = $(if ($u.Br) { [double]$u.Br.Old } else { [double]$u.Old.Ns }); $v1 = $(if ($u.Br) { [double]$u.Br.New } else { [double]$u.New.Ns })
        if (-not (Test-Exp $v0 $x0) -or -not (Test-Exp $v1 $x1)) { $b61 += "$k tete $h $bn : relecture $v0 -> $v1, attendu $x0 -> $x1" }
        foreach ($lo in @($u.Lost | Where-Object { $_ })) { $nLost++; if (-not (Test-Exp ([double]$lo.Old) (Get-ExpNs $live[$h] ([string]$lo.Name))) -or -not (Test-Exp ([double]$lo.New) (Get-ExpNs $kept '')) -or [double]$lo.Old -eq [double]$lo.New) { $b61 += "$k tete $h : $($lo.Name) perd son tri, $($lo.Old) -> $($lo.New)" } }
        $script:TargetRecal[[string]$u.Key] = $u.New
        if (-not (Test-Exp (Get-FkWriteNs $bn $h) $x1)) { $b61 += "$k tete $h $bn : ecriture suivante $(Get-FkWriteNs $bn $h), attendu $x1" }
    }
}
Chk 'C61e' ($b61.Count -eq 0 -and $nTri -ge 8 -and $nCap -ge 1 -and $nSince -ge 8 -and $nLost -ge 1 -and $nNo -ge 8) "80 magasins, $nTri valeurs de marque triees dont $nCap au plafond, $nNo sans tri, $nSince dates d oubli, $nLost tris perdus ; ecarts : $($b61.Count) $(@($b61)[0..2] -join ' // ')"
# C61f : textes. Journal de l ecriture : nombre de toutes les relectures, puis celles de la marque ; fenetre : d ou part la valeur
# d une marque, une fois, seulement avec un tri ; marque qui perd son tri sans changer de valeur : pas de phrase
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(4.0, 'KAO'), @(12.0, 'SONY'), @(3.0, 'KAO'), @(9.0, 'SONY'))
$pf = Get-TargetRecalPlan @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' } @{ Apply = $true; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; Brand = 'KAO' } $xc $true
$tBr = "La valeur des disquettes d'une marque part de celle de toutes les disquettes et s'en écarte à mesure que les relectures de cette marque s'ajoutent."
$rf = Invoke-FkOffer 'KAO' -4.0 4 $false 'WF'; $wf1 = [string]$script:ConfirmArgs.Text
Reset-Fk; Set-FkStore @(, @(12.0, 'SONY')); $rg = Invoke-FkOffer 'KAO' 4.0 9 $false 'WG'; $wg1 = [string]$script:ConfirmArgs.Text
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY'), @(12.0, 'KAO'), @(12.0, 'KAO'), @(12.0, 'KAO'))
$mL = New-FkMem -id 'WL' -o0 11 -o1 11; $mL.Brand = 'KAO'
$uL = Get-TargetRecalUpdate 'ALPHA' 'BETA' $mL (Get-TargetRecalReadback $mL (New-FkRead @{ 0 = -1.0; 1 = -1.0 } $GB) 0 $AT 'BETA' 'BETA') $AT
$nL = @(Get-TargetRecalNotes $uL).Count
$script:Lang = 'en'; $f61 = @((T 'Recalage des disquettes {1} : celui de toutes les disquettes, rapproché des {0} relecture(s) de cette marque.'), (T $tBr)); $script:Lang = 'fr'
Chk 'C61f' ([string]$pf.BrandText -ceq 'Recalage des disquettes KAO : celui de toutes les disquettes, rapproché des 2 relecture(s) de cette marque.' -and [string]$pf.Text -clike '*(5 relecture(s), dernière le 20/11/2026)*' -and $rf -ceq 'declined' -and @([regex]::Matches($wf1, [regex]::Escape($tBr))).Count -eq 1 -and $wf1.Contains('au lieu de +3,9 ns sur 5 relecture(s)') -and
            $rg -ceq 'declined' -and -not $wg1.Contains($tBr) -and $nL -eq 0 -and $f61[0] -ceq 'Adjustment for {1} disks: that of all disks, moved towards the {0} read-back(s) of this brand.' -and $f61[1] -ceq 'The value for the disks of a brand starts from that of all disks and moves away from it as the read-backs of this brand add up.') "journal de l ecriture : « $($pf.Text) » « $($pf.BrandText) » ; fenetre avec tri $rf, sans tri $rg"
# C57j (etape 12u) : la phrase de la marque dit la tete et le nombre de relectures de chacune. Valeurs a la main, f(n) = 3n / (3n + 1) :
# SONY 12, KAO 4 et 3 : 0,9 x (19/3 + 6/7 x (3,5 - 19/3)) = 3,5 ; SONY 12, KAO 4 (une relecture : pas de tri) : 6/7 x 8 = 6,9 ;
# SONY 12, KAO 4, 3 et 5 : 12/13 x (6 + 0,9 x (4 - 6)) = 3,9
$b57 = @(); $d57 = @()
$k2 = @(@(12.0, 'SONY'), @(4.0, 'KAO'), @(3.0, 'KAO')); $k1 = @(@(12.0, 'SONY'), @(4.0, 'KAO')); $k3 = $k2 + @(, @(5.0, 'KAO'))
$tOne = 'Recalage des disquettes KAO, tête {0} seulement : celui de toutes les disquettes, rapproché des 2 relecture(s) de cette marque.'
$tTwo = 'Recalage des disquettes KAO : celui de toutes les disquettes, rapproché des relectures de cette marque ({0} pour la tête 0, {1} pour la tête 1).'
$tSam = 'Recalage des disquettes KAO : celui de toutes les disquettes, rapproché des 2 relecture(s) de cette marque.'
foreach ($c in @(@{ N = 'tete 0 seule'; L = $k2, $k1; O = 3.5, 6.9; T = ($tOne -f 0) }, @{ N = 'tete 1 seule'; L = $k1, $k2; O = 6.9, 3.5; T = ($tOne -f 1) },
                 @{ N = '3 et 2'; L = $k3, $k2; O = 3.9, 3.5; T = ($tTwo -f 3, 2) }, @{ N = '2 et 3'; L = $k2, $k3; O = 3.5, 3.9; T = ($tTwo -f 2, 3) }, @{ N = 'meme nombre'; L = $k2, $k2; O = 3.5, 3.5; T = $tSam },
                 @{ N = 'tete 1 non mesuree'; L = $k2, $k2; O = 3.5, 0; T = ($tOne -f 0); K1 = 'defaut' }, @{ N = 'tete 0 recalibree'; L = $k2, $k3; O = 0, 3.9; T = $tOne.Replace('des 2', 'des 3') -f 1; X0 = '20/11/2026 08:00' },
                 @{ N = 'aucune tete appliquee'; L = $k2, $k2; O = 0, 0; T = ''; K0 = 'defaut'; K1 = 'defaut' }, @{ N = 'aucun tri'; L = $k1, $k1; O = 6.9, 6.9; T = '' }, @{ N = 'profil Manuel'; L = $k2, $k1; O = 0, 0; T = ''; Man = $true },
                 @{ N = 'rapide, tete 0 seule'; L = $k2, $k1; O = 5.2, 5.2; T = ($tOne -f 0); Fast = $true }, @{ N = 'rapide, 3 et 2'; L = $k3, $k2; O = 3.7, 3.7; T = ($tTwo -f 3, 2); Fast = $true })) {
    Reset-Fk; Set-FkHead 0 $c.L[0]; Set-FkHead 1 $c.L[1]; $script:Manual = [bool]$c.Man
    $xj = @(@{ Date = $(if ($c.X0) { $c.X0 } else { $XD }); Head = 0; Spec = '0=60:40=44:70=36' }, @{ Date = $XD; Head = 1; Spec = '0=58:40=42:70=34' })
    $pj = Get-TargetRecalPlan @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std' } @{ Apply = $true; Src = @{ 0 = $(if ($c.K0) { $c.K0 } else { 'mesure' }); 1 = $(if ($c.K1) { $c.K1 } else { 'mesure' }) }; Brand = 'KAO' } $xj (-not $c.Fast)
    $script:Manual = $false; $d57 += "$($c.N) $($pj.O[0]) / $($pj.O[1])"
    if ([string]$pj.BrandText -cne $c.T) { $b57 += "$($c.N) : « $($pj.BrandText) »" }
    if (-not (Near ([double]$pj.O[0]) $c.O[0]) -or -not (Near ([double]$pj.O[1]) $c.O[1]) -or [bool]$pj.Used -ne [bool]($c.O[0] -or $c.O[1]) -or [bool]$pj.Text -ne $true -or [string]$pj.XDate[0] -cne $xj[0].Date -or [string]$pj.XDate[1] -cne $XD) { $b57 += "$($c.N) : valeurs $($pj.O[0]) / $($pj.O[1]), « $($pj.Text) »" }
}
$script:Lang = 'en'; $e57 = @((T 'Recalage des disquettes {1}, tête {2} seulement : celui de toutes les disquettes, rapproché des {0} relecture(s) de cette marque.'), (T 'Recalage des disquettes {1} : celui de toutes les disquettes, rapproché des relectures de cette marque ({0} pour la tête 0, {2} pour la tête 1).')); $script:Lang = 'fr'
if ($e57[0] -cne 'Adjustment for {1} disks, head {2} only: that of all disks, moved towards the {0} read-back(s) of this brand.' -or $e57[1] -cne 'Adjustment for {1} disks: that of all disks, moved towards the read-backs of this brand ({0} for head 0, {2} for head 1).') { $b57 += 'anglais' }
Chk 'C57j' ($b57.Count -eq 0) "phrase de la marque au journal, tete par tete ; valeurs (ns) : $($d57 -join ' ; ') ; ecarts : $(if ($b57.Count) { $b57 -join ' // ' } else { 'aucun' })"
# C61g : configuration : memes champs qu avant pour un magasin trie par marque ; valeur du magasin = toutes les disquettes
Reset-Fk; Set-FkStore @(@(12.0, 'SONY'), @(12.0, 'SONY'), @(4.0, 'KAO'), @(4.0, 'KAO'))
$jg = (Export-TargetRecal) | ConvertTo-Json -Depth 8; $og = $jg | ConvertFrom-Json; $eg = $og.'ALPHA>BETA|std_h0'
$gk = @($eg.PSObject.Properties | ForEach-Object { $_.Name }) -join ','; $gi = @($eg.items[0].PSObject.Properties | ForEach-Object { $_.Name }) -join ','
$kg = Get-FkWriteNs 'KAO'; $ig = Import-TargetRecal $og
Chk 'C61g' ($gk -ceq 'ns,n,xDate,xKey,calc,rule,at,items' -and $gi -ceq 'writeId,date,est,pistes,nr,read,k,brand' -and (Near ([double]$eg.ns) 7.4) -and [int]$ig.N -eq 2 -and [int]$ig.Bad -eq 0 -and (Near $kg 4.2) -and (Get-FkWriteNs 'KAO') -eq $kg) "champs $gk ; ecriture relue $gi ; ns $($eg.ns) ; KAO $kg ns avant et apres rechargement"
# C61h : courbe ecrite et memoire de l ecriture (H.O, le recalage que reprend la table par motif, 143) : meme valeur arrondie
$tw61 = @{ Src = 'ALPHA'; Tgt = 'BETA'; Fam = 'std'; Own = @($script:DriveCurves['ALPHA|std_h0'], $script:DriveCurves['ALPHA|std_h1']); Curves = @($script:DriveCurves['ALPHA>BETA|std_h0'], $script:DriveCurves['ALPHA>BETA|std_h1']) }
$h61 = @(foreach ($b in 'KAO', 'TDK') {
    $wfh = @{ Apply = $true; F0 = 1.0; F1 = 1.0; FMean = 1.0; Hard = 400; K = @{ 0 = 1.0; 1 = 1.0 }; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; SrcText = @{ 0 = 'mesure'; 1 = 'mesure' }; Brand = $b }
    $xh = Get-TargetTransferPlan $tw61 $wfh @{ P0 = '0=40:40=30:70=26'; P1 = '0=38:40=28:70=24'; Kind = @{ 0 = 'own'; 1 = 'own' } } $true
    $mh = New-TargetWriteMemory $tw61 $wfh $xh $xh.Recal $true '' 'essai.adf' @(0, 1) $false 160
    "$b $($xh.T[0].Recal) $($xh.T[1].Recal) $($mh.H['0'].O) $($mh.H['1'].O) $($mh.H['0'].W.Split(':')[0])"
}) -join ' ; '
Chk 'C61h' ($h61 -ceq 'KAO 4 4 4 4 0=64 ; TDK 7 7 7 7 0=67') "courbe ecrite et memoire de l ecriture : $h61"

"=== bilan logic-recalage-rc2 : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail -gt 0) { exit 1 }
exit 0
