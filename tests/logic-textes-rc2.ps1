param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 (groupe e1b-textes : D8-i, D8-j, D8-k, D8-n, D8-o, D8-p, B3a, B3b, B3d, C4a, C4c) : textes du journal et de
# l interface plus exacts.
#  TR1 vraie Set-WritePreset (140) avec la vraie Get-WriteErasePasses (150) et le vrai reglage eraseHfreqPasses (040,
#      120) : resume de l ecriture lente suivi du nombre de passes de l effacement haute frequence (1 : singulier, 8, 16,
#      20 ramene a 16), anglais ;
#  TR2 B3a : -NoSummary (restauration) : pas de resume (ni « 3 passes de reecriture », ni « 10 essais »), lignes vraies
#      gardees (faces inconnues) ; -Quiet : rien ; appel de Start-RestoreWrite (300) avec -NoSummary ; B3d : commentaire
#      de 300 corrige ;
#  TR3 B3b : vraie Get-WriteFactorPlan (140) : image flux ecrite sans format, raison propre (ligne « Facteur mesure du
#      lecteur ... non applique ») ; flux avec un format, haute densite, autre image : raisons d avant ; anglais ;
#  TR4 C4a : vraie Get-WriteFactorPlan : origine de la pente par tete (SRelBy : image, autre tete, lecteur) ; vraies
#      Get-AsymGainSrc et Get-AsymGainText (170) : trois textes, ancien appel booleen, anglais ; appel de 140 ;
#  TR5 C4c : vraie Get-TrackLenValuesText (142) : 1, 8 et 9 pistes adaptees, ecriture rapide, plan inactif ou vide,
#      anglais ; Get-TrackLenWrite la rend (Values) et Start-ImageWrite l ecrit apres la ligne de l adaptation ;
#  TR6 D8-j : vraies Start-WriteWarmup (160) et Start-CalibWarmup (270) : duree annoncee « environ », pleine et reduite,
#      trois modes de la calibration, anglais ;
#  TR7 D8-k : vraies Test-GwSilence et Read-GwOutput (110) : rien avant 90 s, une ligne a 90 s, une seule par silence,
#      rearmee par une nouvelle ligne de gw, sans ligne recue, ligne longue tronquee, sans gw ou pendant la detection :
#      rien ; anglais ; appel du minuteur (600) et pose au lancement (Start-Gw) ;
#  TR8 D8-n : vraie Update-AlTargetUi (195) : infobulle sans « Inactive en mode reglage du lecteur », anglais ;
#  TR9 D8-o : libelle du format detecte de l onglet Comparaison (instructions reelles de 530) : textes de detection
#      longs mesures dans le libelle (francais, anglais) sans coupure ; resultat : barres de defilement, format et
#      detection sur deux lignes (180) ; vraie Get-CurveHeaderLayout (230) : mentions rouges sous le titre quand elles
#      depasseraient le bord droit ;
#  TR10 D8-p : infobulle de la recherche de la Bibliotheque (instruction reelle de 510) : exemples fabriques en francais
#      et en anglais (tables 010 et 011). La recherche des titres reels retires se fait hors du depot (la liste des
#      titres n est ecrite ni ici ni sous forme d empreinte).
#  TR11 etape 9 : cadre « 2. Calibration du lecteur » de la restauration (instructions reelles de 540, vraie
#      Update-RsCalib de 300) : phrases du lecteur cible avec des noms de 24 caracteres entieres, cadre 3 et bouton de
#      lancement sous lui ; texte court : places d avant ;
#  TR12 etape 9 : toute la table de traduction : aucune espace avant « : », « ; », « ! » ou « ? » dans une entree
#      anglaise, hors colonne d intitules alignes d un rapport (« : » en 11e ou 13e position de la ligne) ;
#  TR13 etape 9 : separateurs ecrits hors d une phrase : aucun « : » ni « ; » precede d une espace hors de T() dans les
#      modules (hors expressions de reconnaissance du journal, 110) ; « RESTORE FAILED: » par les instructions reelles.
# Fonctions reelles extraites par l arbre syntaxique ; bouchons pour le reste ; donnees fabriquees (lecteurs ALPHA et
# BETA). Aucun gw, aucune fenetre affichee. Non couvert : le rendu a l ecran (fenetre ouverte), le minuteur execute en
# entier, la page « Lecteurs » (logic-lecteurs-bandeau, G11 et G12).
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-Bad($h) { $b = @($h.Keys | Where-Object { -not $h[$_] }); if ($b.Count) { return ($b -join ', ') }; return 'aucun' }
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$mods = Join-Path $Wt 'src\modules'
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tAsg = [System.Management.Automation.Language.AssignmentStatementAst]
function Get-TrAst([string]$px) {
    $f = @(Get-ChildItem -LiteralPath $mods -Filter "$px-*.ps1" -File)
    if ($f.Count -ne 1) { throw "module $px introuvable" }
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($f[0].FullName, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $($f[0].Name) : $(@($er)[0].Message)" }
    return $a
}
$fns = @{}; $asts = @{}
foreach ($m in '040', '100', '110', '120', '140', '142', '150', '160', '170', '180', '195', '230', '270', '274', '300', '510', '530', '540', '600') {
    $asts[$m] = Get-TrAst $m
    foreach ($fd in $asts[$m].FindAll({ param($x) $x -is $tFn }, $true)) { $fns[$fd.Name] = $fd }
}
function Get-FnText([string]$n) { if (-not $fns.ContainsKey($n)) { return '' }; return [string]$fns[$n].Extent.Text }
# Reglages reels (040) : definitions et seuil du silence de gw
$set040 = @($asts['040'].FindAll({ param($x) $x -is $tAsg -and @('$script:SettingDefs', '$script:GwSilentWarnSec', '$script:PlainEraseMinPasses') -ccontains $x.Left.Extent.Text }, $true) | ForEach-Object { $_.Extent.Text })
$load = @('ConvertTo-SettingValue', 'Get-Setting', 'Get-WriteErasePasses', 'Get-ErasePassSplit', 'Get-TSpecExtras', 'Set-WritePreset', 'Get-WriteFactorPlan', 'Test-FluxImage',
          'Test-RawFluxWrite', 'Get-WriteHeadSpecs', 'Limit-WriteFactor', 'Get-AsymGainSrc', 'Get-AsymGainText', 'Get-TrackLenValuesText', 'Format-CalDuration',
          'Start-WriteWarmup', 'Start-CalibWarmup', 'Get-GwHangRule', 'Test-GwSilence', 'Read-GwOutput', 'Update-AlTargetUi', 'Get-CurveHeaderLayout', 'New-Group', 'Update-RsCalib')
$miss = @($load | Where-Object { -not $fns.ContainsKey($_) })
$gen = Join-Path $here 'gen-textes-rc2.ps1'
[System.IO.File]::WriteAllText($gen, ((@($set040) + @($load | Where-Object { $fns.ContainsKey($_) } | ForEach-Object { $fns[$_].Extent.Text })) -join "`r`n`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
. $gen
Chk 'TR0' ($miss.Count -eq 0 -and $set040.Count -eq 3 -and [int]$script:GwSilentWarnSec -eq 90) "fonctions extraites : $($load.Count - $miss.Count) sur $($load.Count) (absentes : $(if ($miss.Count) { $miss -join ', ' } else { 'aucune' })) ; seuil du silence de gw : $($script:GwSilentWarnSec) s"
$script:JLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:JLog.Add($text) }
function Get-Log { $a = @($script:JLog); $script:JLog.Clear(); return ,$a }

# =====================================================================================================================
'--- TR1 / TR2 : resume de l ecriture lente (D8-i, B3a)'
$script:Settings = @{}; $script:Restore = $null; $script:PresetSource = ''; $script:SettingSync = $false; $script:FacesUnknown = $false
$txtWFile = @{ Text = '' }; $txtWTracks = @{ Text = '' }; $cmbWFmt = @{ SelectedItem = $null; SelectedIndex = 0 }; $cmbWProfile = @{ SelectedIndex = 0 }
$chkWPreErase = @{ Checked = $false }; $chkWEraseEmpty = @{ Checked = $false }; $chkWNoVerify = @{ Checked = $true }; $chkWPrecomp = @{ Checked = $false }
$chkWSlow = @{ Checked = $false }; $chkWPostCheck = @{ Checked = $false }; $numWRetries = @{ Value = 0 }; $numWRepair = @{ Value = 0 }
function Test-AdfHd([string]$p) { return $false }
function Test-NeedsFormat([string]$p) { return $false }
function Get-ImageFaces([string]$p) { return @{ Unknown = $script:FacesUnknown } }
function Get-FaceSafeWrite($fc, [bool]$slow, [string]$extras, [bool]$empty) { return @{ Empty = $true; Tracks = ''; Head = $null } }
$img = Join-Path $here 'image-fabriquee.adf'
$kSlow = "Écriture lente : image entière, profil Auto, effacement avant l'écriture (haute fréquence en double densité, pré-effacement en haute densité), effacement des pistes vides, tête 0 puis tête 1, contrôle de toutes les pistes, 3 passes de réécriture ; vérification du contenu par l'application quand elle s'applique, sinon vérification gw, 10 essais."
function Invoke-TrPreset($passes, [switch]$NoSummary, [switch]$Quiet, [bool]$unknown = $false) {
    $script:Settings['eraseHfreqPasses'] = $passes; $script:FacesUnknown = $unknown; $script:JLog.Clear()
    Set-WritePreset 'slow' $img '' -NoSummary:$NoSummary -Quiet:$Quiet
    return ,(Get-Log)
}
$tr1 = [ordered]@{}
# 12.15 rc3 (attendu change a dessein) : a partir de 8 passes, la ligne dit le partage simple / haute frequence ; 1 et 7 : texte d avant
$kSlowP = $kSlow.Replace('(haute fréquence en double densité', '(simple puis haute fréquence en double densité')
$l7 = Invoke-TrPreset 7; $l9 = Invoke-TrPreset 9
$tr1['7 passes : texte d avant'] = ($l7.Count -eq 1 -and $l7[0] -ceq ($kSlow + ' Effacement haute fréquence (double densité) en 7 passes.'))
$tr1['9 passes'] = ($l9.Count -eq 1 -and $l9[0] -ceq ($kSlowP + ' Effacement (double densité) en 9 passes : 4 en effacement simple, puis 5 en effacement haute fréquence.'))
$l8 = Invoke-TrPreset 8; $l1 = Invoke-TrPreset 1; $l16 = Invoke-TrPreset 16; $l20 = Invoke-TrPreset 20
$tr1['8 passes'] = ($l8.Count -eq 1 -and $l8[0] -ceq ($kSlowP + ' Effacement (double densité) en 8 passes : 4 en effacement simple, puis 4 en effacement haute fréquence.'))
$tr1['1 passe (singulier)'] = ($l1.Count -eq 1 -and $l1[0] -ceq ($kSlow + ' Effacement haute fréquence (double densité) en 1 passe.'))
$tr1['16 passes'] = ($l16.Count -eq 1 -and $l16[0].EndsWith(' en 16 passes : 8 en effacement simple, puis 8 en effacement haute fréquence.'))
$tr1['20 ramene a 16 (borne du reglage)'] = ($l20.Count -eq 1 -and $l20[0] -ceq $l16[0])
$tr1['reglages poses'] = ($chkWSlow.Checked -and $chkWPostCheck.Checked -and $numWRepair.Value -eq 3 -and $numWRetries.Value -eq 10)
$script:Lang = 'en'; $e8 = Invoke-TrPreset 8; $e1 = Invoke-TrPreset 1; $script:Lang = 'fr'
$tr1['anglais'] = ($e8.Count -eq 1 -and $e8[0].EndsWith('. Erase (double density) in 8 passes: 4 plain erase, then 4 high-frequency erase.') -and $e8[0].Contains('(plain then high frequency for double density,') -and $e1[0].EndsWith('. High-frequency erase (double density) in 1 pass.') -and -not ($e8[0] + $e1[0]).Contains('é'))
Chk 'TR1' ((Get-Bad $tr1) -ceq 'aucun') "$(@($tr1.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr1) ; « $(if ($l8.Count) { $l8[0].Substring([math]::Max(0, $l8[0].Length - 70)) }) »"
$tr2 = [ordered]@{}
$n1 = Invoke-TrPreset 8 -NoSummary; $n2 = Invoke-TrPreset 8 -NoSummary -unknown $true; $q1 = Invoke-TrPreset 8 -Quiet -unknown $true
$tr2['NoSummary : aucune ligne'] = ($n1.Count -eq 0 -and $chkWSlow.Checked -and $numWRepair.Value -eq 3)
$tr2['NoSummary : faces inconnues dites'] = ($n2.Count -eq 1 -and $n2[0].StartsWith("Nombre de faces de l'image inconnu") -and -not $n2[0].Contains('3 passes'))
$tr2['Quiet : rien'] = ($q1.Count -eq 0)
$rw = Get-FnText 'Start-RestoreWrite'
$tr2['300 : appel avec -NoSummary'] = ($rw.Contains("Set-WritePreset 'slow' `$r.Orig (`"restore|`" + `$r.Orig) -NoSummary") -and $rw.Contains('$script:RestoreRules.RepairPasses'))
$s300 = [string]$asts['300'].Extent.Text
$tr2['B3d : commentaire de 300'] = (-not $s300.Contains('ne porte pas ce trou') -and $s300.Contains('reproduit ce raccord (meme position, aucun bloc absent)'))
Chk 'TR2' ((Get-Bad $tr2) -ceq 'aucun') "$(@($tr2.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr2)"

# =====================================================================================================================
'--- TR3 / TR4 : facteur de l ecriture (B3b, C4a)'
$cmbDrive = @{ Text = 'ALPHA' }; $cmbWProfile = @{ SelectedIndex = 0; Text = 'Auto' }; $chkWPrecomp = @{ Checked = $true }
$script:CalHardNsUser = 140; $script:CalHardNs = 140; $script:ContentFMax = 2.0; $script:CalHardAuto = $false; $script:CalHardMaxNs = 470; $script:LevelBrand = 'Marque fictive'
$script:KindTr = @{}
function Get-TargetWriteInfo($img, $fmt, $slow) { return @{ Applies = $false } }
function Get-WriteLevelKind([string]$img, [string]$fmt) { return [string]$script:KindTr[[System.IO.Path]::GetExtension($img)] }
function Get-HighDensityReason([string]$img, [string]$fmt) { return $null }
function Get-ImageFamily([string]$img, [string]$fmt) { return 'std' }
function Get-FamilyCurves([string]$fam, [bool]$slow) { return ,@(@{ Drive = 'ALPHA' }) }
$script:DriveKTr = @{ K = 1.2; Src = 'lecteur'; SRel = 0.03 }
function Get-DriveK([string]$drive, [string]$fam, $h, $brand = $null) { return $script:DriveKTr }
function Get-WriteFactorSrcText { return 'origine' }
function Get-WriteFactorHint { return '' }
$fx = @{}
foreach ($e in '.scp', '.hfe', '.d64', '.adf') { $fx[$e] = Join-Path $here ("fabrique" + $e); [System.IO.File]::WriteAllBytes($fx[$e], [byte[]]@(1, 2, 3)) }
$script:KindTr = @{ '.scp' = 'flux'; '.hfe' = 'hd'; '.d64' = 'gcr'; '.adf' = 'dd' }
$kFlux = "image flux écrite telle quelle, à laquelle gw n'applique pas la précompensation"
$pS = Get-WriteFactorPlan $fx['.scp'] '(auto)' $true; $pS2 = Get-WriteFactorPlan $fx['.scp'] '' $true
$pSf = Get-WriteFactorPlan $fx['.scp'] 'amiga.amigados' $true
$pH = Get-WriteFactorPlan $fx['.hfe'] '(auto)' $true; $pG = Get-WriteFactorPlan $fx['.d64'] '(auto)' $true
$script:Lang = 'en'; $pSe = Get-WriteFactorPlan $fx['.scp'] '(auto)' $true; $script:Lang = 'fr'
$tr3 = [ordered]@{}
$tr3['flux sans format : raison propre'] = (-not $pS.Apply -and [string]$pS.Why -ceq $kFlux -and [string]$pS2.Why -ceq $kFlux)
$tr3['ligne du facteur non applique'] = ([string]$pS.Line -ceq "Facteur mesuré du lecteur ALPHA (tête 0 × 1,20, tête 1 × 1,20) non appliqué à cette écriture : $kFlux.")
$tr3['flux avec un format : raison d avant'] = ([string]$pSf.Why -ceq 'image non calibrable en double densité')
$tr3['haute densite'] = ([string]$pH.Why -ceq 'image haute densité')
$tr3['autre image'] = ([string]$pG.Why -ceq 'image non calibrable en double densité')
$tr3['anglais'] = ([string]$pSe.Why -ceq 'flux image written as is, to which gw applies no precompensation' -and ([string]$pSe.Line).EndsWith(': flux image written as is, to which gw applies no precompensation.'))
Chk 'TR3' ((Get-Bad $tr3) -ceq 'aucun') "$(@($tr3.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr3) ; « $($pS.Line) »"
# C4a : mesure sur l image qui precede : tete 0 mesuree avec sa pente, tete 1 reprise de la tete 0 (Src 'tete')
$nxt = @{ Drive = 'ALPHA'; Fam = 'std'; Img = $fx['.adf']; K = @{ 0 = 1.1; 1 = 1.1 }; Src = @{ 0 = 'mesure'; 1 = 'tete' }; SRel = @{ 0 = 0.02; 1 = $null }; Brand = 'Marque fictive' }
$pI = Get-WriteFactorPlan $fx['.adf'] '(auto)' $true $nxt -Peek
$script:DriveKTr = @{ K = 1.2; Src = 'lecteur'; SRel = 0.03 }
$pL = Get-WriteFactorPlan $fx['.adf'] '(auto)' $true $null -Peek
$script:DriveKTr = @{ K = 1.0; Src = 'defaut'; SRel = $null }
$pD = Get-WriteFactorPlan $fx['.adf'] '(auto)' $true $null -Peek
$gains = @{ 0 = 0.04; 1 = 0.06 }
$tI = Get-AsymGainText $gains @{ 0 = (Get-AsymGainSrc $pI 0); 1 = (Get-AsymGainSrc $pI 1) }
$tL = Get-AsymGainText $gains @{ 0 = (Get-AsymGainSrc $pL 0); 1 = (Get-AsymGainSrc $pL 1) }
$tD = Get-AsymGainText $gains @{ 0 = (Get-AsymGainSrc $pD 0); 1 = (Get-AsymGainSrc $pD 1) }
$tB = Get-AsymGainText $gains @{ 0 = $true; 1 = $false }
$script:Lang = 'en'; $tIe = Get-AsymGainText $gains @{ 0 = 'image'; 1 = 'tete' }; $tLe = Get-AsymGainText $gains @{ 0 = 'lecteur'; 1 = '' }; $script:Lang = 'fr'
$tr4 = [ordered]@{}
$tr4['plan : image, autre tete'] = ($pI.Apply -and [string]$pI.SRelBy[0] -ceq 'image' -and [string]$pI.SRelBy[1] -ceq 'tete' -and $pI.SRel[1] -eq 0.02)
$tr4['plan : lecteur'] = ([string]$pL.SRelBy[0] -ceq 'lecteur' -and [string]$pL.SRelBy[1] -ceq 'lecteur' -and $pL.SRel[0] -eq 0.03)
$tr4['plan : sans pente'] = ([string]$pD.SRelBy[0] -ceq '' -and $null -eq $pD.SRel[0] -and (Get-AsymGainSrc $pD 0) -ceq '')
$tr4['plan sans SRelBy (avant la rc2) : image'] = ((Get-AsymGainSrc @{ SRel = @{ 0 = 0.01; 1 = $null } } 0) -ceq 'image' -and (Get-AsymGainSrc @{ SRel = @{ 0 = 0.01; 1 = $null } } 1) -ceq '' -and (Get-AsymGainSrc $null 0) -ceq '')
$tr4['texte image + autre tete'] = ($tI.Contains("tête 0 : g = 0,04, deux fois la pente mesurée sur l'image") -and $tI.Contains("tête 1 : g = 0,06, deux fois la pente mesurée sur l'image pour l'autre tête"))
$tr4['texte lecteur'] = ($tL.Contains('tête 0 : g = 0,04, deux fois la pente gardée pour ce lecteur et cette marque de disquette') -and -not $tL.Contains("sur l'image"))
$tr4['texte sans pente'] = ($tD.Contains('tête 0 : g = 0,04 par défaut, pente non mesurée') -and $tD.Contains('tête 1 : g = 0,06 par défaut, pente non mesurée'))
$tr4['appel booleen d avant'] = ($tB.Contains("tête 0 : g = 0,04, deux fois la pente mesurée sur l'image") -and -not $tB.Contains("l'autre tête") -and $tB.Contains('tête 1 : g = 0,06 par défaut'))
$tr4['anglais'] = ($tIe.Contains('head 1: g = 0.06, twice the slope measured on the image for the other head') -and $tLe.Contains('head 0: g = 0.04, twice the slope kept for this drive and disk brand') -and -not ($tIe + $tLe).Contains('tête'))
$tr4['140 : origine passee a la ligne'] = ((Get-FnText 'Start-ImageWrite').Contains('Get-WriteHeadSpecs $userTs (Get-AsymGainSrc $wf 0) (Get-AsymGainSrc $wf 1)'))
Chk 'TR4' ((Get-Bad $tr4) -ceq 'aucun') "$(@($tr4.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr4) ; « $tI » ; « $tL »"

# =====================================================================================================================
'--- TR5 : precompensation ecrite par piste (C4c)'
function New-TrPlan([int]$n, [bool]$on = $true) {
    $t = @{}; $mix = @()
    for ($i = 0; $i -lt $n; $i++) { $k = "$($i * 5).$($i % 2)"; $mix += $k; $t[$k] = @{ T = 0.5; Cyl = ($i * 5); Phys = ($i % 2); Old = (60 + $i); New = (90 + 2 * $i); Ext = $false } }
    return @{ On = $on; Mix = $mix; Tracks = $t; Concerned = $mix }
}
$v1 = Get-TrackLenValuesText (New-TrPlan 1); $v8 = Get-TrackLenValuesText (New-TrPlan 8); $v9 = Get-TrackLenValuesText (New-TrPlan 9)
$pf = @{ On = $true; Mix = @('0.0', '0.1'); Tracks = @{ '0.0' = @{ Old = 95; New = 114 }; '0.1' = @{ Old = 95; New = 114 } }; Concerned = @('0.0', '0.1') }
$vf = Get-TrackLenValuesText $pf
$script:Lang = 'en'; $v9e = Get-TrackLenValuesText (New-TrPlan 9); $script:Lang = 'fr'
$tr5 = [ordered]@{}
$tr5['1 piste'] = ($v1 -ceq 'Précompensation écrite par piste adaptée : piste 0.0 : 60 → 90 ns.')
$tr5['8 pistes, toutes nommees'] = ($v8.StartsWith('Précompensation écrite par piste adaptée : piste 0.0 : 60 → 90 ns ; piste 5.1 : 61 → 92 ns ;') -and $v8.EndsWith('piste 35.1 : 67 → 104 ns.') -and -not $v8.Contains('autre'))
$tr5['9 pistes : 8 puis « et 1 autre(s) »'] = ($v9.EndsWith('piste 35.1 : 67 → 104 ns ; et 1 autre(s) piste(s).') -and -not $v9.Contains('piste 40.0'))
$tr5['ecriture rapide : valeur du cylindre'] = ($vf -ceq 'Précompensation écrite par piste adaptée : piste 0.0 : 95 → 114 ns ; piste 0.1 : 95 → 114 ns.')
$tr5['plan inactif, vide ou absent : rien'] = ((Get-TrackLenValuesText (New-TrPlan 3 $false)) -ceq '' -and (Get-TrackLenValuesText (New-TrPlan 0)) -ceq '' -and (Get-TrackLenValuesText $null) -ceq '')
$tr5['anglais'] = ($v9e.StartsWith('Precompensation written per adapted track: track 0.0: 60 → 90 ns; track 5.1: 61 → 92 ns;') -and $v9e.EndsWith('; and 1 other track(s).'))
$tr5['142 et 140 : ligne a part ecrite'] = ((Get-FnText 'Get-TrackLenWrite').Contains('Values = (Get-TrackLenValuesText $plan)') -and (Get-FnText 'Start-ImageWrite').Contains('if ($tl.Line) { Append-Log $tl.Line }; if ($tl.Values) { Append-Log $tl.Values }'))
Chk 'TR5' ((Get-Bad $tr5) -ceq 'aucun') "$(@($tr5.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr5) ; « $v9 »"

# =====================================================================================================================
'--- TR6 : duree du prechauffage (D8-j)'
$script:UiMarks = $null; $script:CalWarmupMinutes = 5; $chkWWarm = @{ Checked = $true }; $chkWHard = @{ Checked = $false }; $chkWTG43 = @{ Checked = $false }
$script:TempDir = $here; $script:Chain = New-Object System.Collections.Generic.List[object]
$lblWCal = @{ Text = ''; Visible = $false }; $pbWCal = @{ Value = 0; Visible = $false }
$script:WarmPlanTr = $null
function Get-CalWarmupPlan([string]$key, [double]$minutes) { return $script:WarmPlanTr }
function Get-GwDriveKey($a) { return 'ALPHA' }
function Get-CommonArgs { return @() }
function Get-DriveReadArgs { return @() }
function Get-CalibDriveArgsFor([string]$s) { return @() }
function Invoke-NextChainStep { }
function Hide-WCalVerdict { }
function Invoke-WriteWarmup { }
function Invoke-CalibWarmup { }
function New-CalibPass { }
function Add-UiMark([string]$s) { }
$full = @{ Skip = $false; Reduced = $false; Sec = 300.0; Active = 0; Idle = 0 }
$red = @{ Skip = $false; Reduced = $true; Sec = 150.4; Active = 200; Idle = 30 }
$tr6 = [ordered]@{}
$script:WarmPlanTr = $full; $script:JLog.Clear(); Start-WriteWarmup 'c=0-79' $false; $w1 = Get-Log
$tr6['ecriture, pleine'] = ($w1.Count -eq 1 -and $w1[0] -ceq "Préchauffage du lecteur ALPHA : environ 5 min 00 s de lecture sans écriture avant l'écriture lente, pour stabiliser sa température.")
$script:WarmPlanTr = $red; Start-WriteWarmup 'c=0-79' $false; $w2 = Get-Log
$tr6['ecriture, reduite'] = ($w2.Count -eq 1 -and $w2[0].StartsWith('Préchauffage du lecteur ALPHA : environ 2 min 30 s de lecture sans écriture') -and $w2[0].Contains('durée réduite'))
$cw = @()
foreach ($md in 'full', 'level', 'content') {
    $script:WarmPlanTr = $full; $script:Cal = @{ Drive = 'ALPHA'; NoWarmup = $false; Mode = $md; Stage = 'pass'; TSpec = 'c=0-1' }
    Start-CalibWarmup; $cw += @(Get-Log)
}
$tr6['calibration, trois modes'] = ($cw.Count -eq 3 -and @($cw | Where-Object { $_.StartsWith('Préchauffage du lecteur ALPHA : environ 5 min 00 s de lecture sans écriture avant ') }).Count -eq 3)
$script:Lang = 'en'; $script:WarmPlanTr = $full; Start-WriteWarmup 'c=0-79' $false; $we = Get-Log; $script:Lang = 'fr'
$tr6['anglais'] = ($we.Count -eq 1 -and $we[0].Contains('about 5 min 00 s') -and -not $we[0].Contains('environ'))
Chk 'TR6' ((Get-Bad $tr6) -ceq 'aucun') "$(@($tr6.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr6) ; « $(if ($w1.Count) { $w1[0] }) »"

# =====================================================================================================================
'--- TR7 : gw silencieux (D8-k)'
function Drain-GwReader($rd, $task) { }
function Update-Progress([string]$l, [switch]$Defer) { }
function Show-GwProgress { }
$script:OutQueue = New-Object System.Collections.Queue
$script:OutStdoutReader = $null; $script:OutStdoutTask = $null; $script:OutStderrReader = $null; $script:OutStderrTask = $null
$script:GwIsWrite = $false; $script:GwIsErase = $false; $script:GwCapture = $null; $script:Detect = $null; $script:GwLines = 0
$t0 = [datetime]'2026-12-20T10:00:00'
$script:GwProc = [pscustomobject]@{ HasExited = $false }
$script:GwLastOut = $t0; $script:GwLastLine = 'T40.1: Writing Track (ligne fabriquee)'; $script:GwSilentWarned = $false
$tr7 = [ordered]@{}
# 12.16 : silence OBSERVE, compte par Test-GwEraseHang (non chargee ici) : pose avant chaque appel
function Set-TrQuiet([double]$s) { $script:GwQuietRef = $script:GwLastOut; $script:GwQuietMs = 1000.0 * $s }
Set-TrQuiet 89.9; $a89 = Test-GwSilence $t0.AddSeconds(89.9); $g89 = Get-Log
Set-TrQuiet 90; $a90 = Test-GwSilence $t0.AddSeconds(90); $g90 = Get-Log
Set-TrQuiet 300; $a300 = Test-GwSilence $t0.AddSeconds(300); $g300 = Get-Log
$tr7['rien avant 90 s'] = (-not $a89 -and $g89.Count -eq 0)
$tr7['une ligne a 90 s'] = ($a90 -and $g90.Count -eq 1 -and $g90[0] -ceq "gw n'a rien affiché depuis 90 s (dernière ligne reçue : « T40.1: Writing Track (ligne fabriquee) »). La commande continue ; si rien ne bouge, cliquez sur « Arrêter » puis relancez l'opération.")
$tr7['une seule par silence'] = (-not $a300 -and $g300.Count -eq 0)
$script:OutQueue.Enqueue('T41.0: Writing Track (ligne fabriquee)')
$before = Get-Date; Read-GwOutput $false; [void](Get-Log)
$tr7['nouvelle ligne : rearmee'] = (-not $script:GwSilentWarned -and $script:GwLastLine -ceq 'T41.0: Writing Track (ligne fabriquee)' -and $script:GwLastOut -ge $before)
Set-TrQuiet 95; $a2 = Test-GwSilence $script:GwLastOut.AddSeconds(95); $g2 = Get-Log
$tr7['nouveau silence : nouvelle ligne'] = ($a2 -and $g2.Count -eq 1 -and $g2[0].StartsWith("gw n'a rien affiché depuis 95 s (dernière ligne reçue : « T41.0:"))
$script:GwLastOut = $t0; $script:GwLastLine = ''; $script:GwSilentWarned = $false
Set-TrQuiet 120.7; $a3 = Test-GwSilence $t0.AddSeconds(120.7); $g3 = Get-Log
$tr7['aucune ligne recue'] = ($a3 -and $g3.Count -eq 1 -and $g3[0] -ceq "gw n'a rien affiché depuis 120 s (aucune ligne reçue de cette commande). La commande continue ; si rien ne bouge, cliquez sur « Arrêter » puis relancez l'opération.")
$script:GwLastLine = ('x' * 200); $script:GwSilentWarned = $false
Set-TrQuiet 91; [void](Test-GwSilence $t0.AddSeconds(91)); $g4 = Get-Log
$tr7['ligne longue tronquee a 120 signes'] = ($g4.Count -eq 1 -and $g4[0].Contains('« ' + ('x' * 117) + '... »'))
$script:GwSilentWarned = $false; $script:GwProc = $null
Set-TrQuiet 500; $a5 = Test-GwSilence $t0.AddSeconds(500); $script:GwProc = [pscustomobject]@{ HasExited = $false }; $script:Detect = @{ Queue = $null }
Set-TrQuiet 500; $a6 = Test-GwSilence $t0.AddSeconds(500); $script:Detect = $null; $g56 = Get-Log
$tr7['sans gw ou pendant la detection : rien'] = (-not $a5 -and -not $a6 -and $g56.Count -eq 0)
$script:GwLastLine = 'T0.0: ligne fabriquee'; $script:Lang = 'en'; Set-TrQuiet 90; [void](Test-GwSilence $t0.AddSeconds(90)); $script:Lang = 'fr'; $g7 = Get-Log
$tr7['anglais'] = ($g7.Count -eq 1 -and $g7[0] -ceq 'gw has shown no output for 90 s (last line received: "T0.0: ligne fabriquee"). The command goes on; if nothing moves, click "Stop" then start the operation again.')
$s600 = [string]$asts['600'].Extent.Text; $i1 = $s600.IndexOf('Read-GwOutput $false'); $i2 = $s600.IndexOf('[void](Test-GwSilence (Get-Date))')
$tr7['600 : apres la lecture de la sortie ; Start-Gw : pose'] = ($i1 -gt 0 -and $i2 -gt $i1 -and ($i2 - $i1) -lt 120 -and (Get-FnText 'Start-Gw').Contains('$script:GwLastOut = $script:GwStart; $script:GwLastLine = '''''))
Chk 'TR7' ((Get-Bad $tr7) -ceq 'aucun') "$(@($tr7.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr7)"

# =====================================================================================================================
'--- TR8 : infobulle « Juger pour le lecteur cible » (D8-n)'
$chkAlTarget = New-Object System.Windows.Forms.CheckBox; $chkAlGuide = New-Object System.Windows.Forms.CheckBox; $tip = New-Object System.Windows.Forms.ToolTip
function Get-TargetDrive([string]$src) { return 'BETA' }
function Set-AlTargetLayout { }
Update-AlTargetUi; $tt = $tip.GetToolTip($chkAlTarget)
$script:Lang = 'en'; Update-AlTargetUi; $tte = $tip.GetToolTip($chkAlTarget); $script:Lang = 'fr'
Chk 'TR8' ($tt.EndsWith("`nDécochée : mesure jugée pour le lecteur ALPHA lui-même. Prise en compte à la prochaine mesure.") -and -not $tt.Contains('Inactive') -and
          $tte.EndsWith("`nUnchecked: measurement judged for drive ALPHA itself. Applies to the next measurement.") -and -not $tte.Contains('Inactive') -and
          @($script:I18n.Keys | Where-Object { ([string]$_).Contains('Inactive en mode réglage du lecteur') }).Count -eq 0) "infobulle : « ...$($tt.Substring([math]::Max(0, $tt.Length - 90))) » ; anglais : « ...$($tte.Substring([math]::Max(0, $tte.Length - 80))) »"
$tip.Dispose(); $chkAlTarget.Dispose(); $chkAlGuide.Dispose()

# =====================================================================================================================
'--- TR9 : textes coupes au bord droit (D8-o)'
$script:Theme = @{ Muted = [System.Drawing.Color]::Gray }
$monoBig = New-Object System.Drawing.Font('Consolas', 10.5)
$lblCmpFmtFound = New-Object System.Windows.Forms.Label; $txtCmpResult = New-Object System.Windows.Forms.TextBox; $txtCmpResult.Multiline = $true
$ui530 = @($asts['530'].EndBlock.Statements | Where-Object { $_ -is $tAsg -and ($_.Left.Extent.Text.StartsWith('$lblCmpFmtFound.') -or $_.Left.Extent.Text.StartsWith('$txtCmpResult.')) } | ForEach-Object { $_.Extent.Text })
$gen530 = Join-Path $here 'gen-textes-rc2-530.ps1'
[System.IO.File]::WriteAllText($gen530, (($ui530 -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen530
$flags = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
function Get-TrSamples {
    $d22 = (T "{0}/{1} secteurs sur les pistes 0.0 et 0.1") -f '22', '22'
    $d36 = ((T "{0}/{1} secteurs sur les pistes 0.0 et 0.1") -f '36', '36') + (T ' ; ') + ((T "format {0} détecté ensuite") -f 'ibm.1440')
    return @(
        ((T "{0} : {1} ; disquette {2}") -f 'amiga.amigados_hd', ((T "référence {0} de {1} octets") -f 'ADF', '1 802 240'), $d22),
        ((T "{0} : {1} ; disquette {2}") -f 'ibm.1440', ((T "référence {0} de {1} octets, BPB {2} x {3} x {4}") -f 'IMG', '1 474 560', '80', '2', '18'), $d36),
        ((T "{0} : {1} ; disquette {2}") -f 'amiga.amigados', ((T "référence {0} de {1} octets, décodée par gw sur les pistes 0.0 et 0.1") -f 'SCP', '12 345 678'), $d22),
        ((T "{0} : {1} ; disquette {2}") -f 'ibm.720', ((T "référence {0} de {1} octets : taille et BPB non reconnus") -f 'IMG', '1 234 567'), $d36))
}
$lw = $lblCmpFmtFound.Width; $lh = $lblCmpFmtFound.Height
$hs = @(); $samples = @(Get-TrSamples); $script:Lang = 'en'; $samples += @(Get-TrSamples); $script:Lang = 'fr'
foreach ($s in $samples) { $hs += [System.Windows.Forms.TextRenderer]::MeasureText($s, $lblCmpFmtFound.Font, (New-Object System.Drawing.Size($lw, 100000)), $flags).Height }
$hMax = ($hs | Measure-Object -Maximum).Maximum
$tr9 = [ordered]@{}
$tr9['libelle : textes de detection entiers (francais, anglais)'] = ($lw -ge 425 -and $hMax -le $lh -and $lblCmpFmtFound.AutoEllipsis)
$tr9['resultat : barres de defilement'] = ([string]$txtCmpResult.ScrollBars -ceq 'Both' -and -not $txtCmpResult.WordWrap)
$s180 = [string]$asts['180'].Extent.Text
$tr9['resultat : format et detection sur deux lignes'] = (-not $s180.Contains('Format    : {0} (détecté : {1} ; disquette {2})') -and ([regex]::Matches($s180, [regex]::Escape('(T "Détection : {0} ; disquette {1}")'))).Count -eq 2 -and
                                                     (T 'Détection : {0} ; disquette {1}') -ceq 'Détection : {0} ; disquette {1}' -and $script:I18n['Détection : {0} ; disquette {1}'] -ceq 'Detection : {0}; disk {1}')
$bmp = New-Object System.Drawing.Bitmap(8, 8); $g = [System.Drawing.Graphics]::FromImage($bmp); $fB = New-Object System.Drawing.Font('Segoe UI Semibold', 9.75)
$ttl = (T "{0} : lecteur {1}, calibrations A ({2}) et B ({3})") -f 'Standard 2 us', 'ALPHA', '19/12/2026 21:40', '20/12/2026 10:05'
$nts = [string[]]@((T 'A NON CONVERGÉE'), (T 'B NON CONVERGÉE'), (T 'FORME NON CONFORME'))
$hW = Get-CurveHeaderLayout $g $fB $ttl $nts 56 700 $true
$ttlW = [double]$g.MeasureString($ttl, $fB).Width
$okW = ($hW.Extra -eq 20 -and @($hW.Items).Count -eq 4 -and $hW.Items[1].X -eq 56 -and $hW.Items[1].Y -eq 28 -and $hW.Items[1].Red -and -not $hW.Items[0].Red -and
        @($hW.Items | Where-Object { [double]$_.X + [double]$g.MeasureString([string]$_.T, $fB).Width -gt 700 }).Count -eq 0)
$hN = Get-CurveHeaderLayout $g $fB $ttl $nts 56 2000 $true
$okN = ($hN.Extra -eq 0 -and $hN.Items[1].Y -eq 8 -and [math]::Abs([double]$hN.Items[1].X - (56 + 12 + $ttlW)) -lt 0.01)
$hC = Get-CurveHeaderLayout $g $fB $ttl $nts 56 700 $false
$h0 = Get-CurveHeaderLayout $g $fB $ttl ([string[]]@()) 56 100 $true
$tr9['graphique : mentions sous le titre quand elles depassent'] = $okW
$tr9['graphique : sur la ligne du titre quand elles tiennent'] = $okN
$tr9['graphique : sans place (petit graphique) ou sans mention : rien ne bouge'] = ($hC.Extra -eq 0 -and $hC.Items[1].Y -eq 8 -and $h0.Extra -eq 0 -and @($h0.Items).Count -eq 1)
$dp = Get-FnText 'Draw-PrecompCurve'
$tr9['graphique : Draw-PrecompCurve descend la legende et le trace'] = ($dp.Contains('$hdr = Get-CurveHeaderLayout $g $fontB $title') -and $dp.Contains('$Tp += $hy; $ph -= $hy') -and $dp.Contains('$ly = 30 + $hy') -and $dp.Contains('$ly = 50 + $hy') -and -not $dp.Contains('$g.DrawString($title, $fontB, $txt, $L, 8)'))
$g.Dispose(); $bmp.Dispose(); $fB.Dispose()
Chk 'TR9' ((Get-Bad $tr9) -ceq 'aucun') "$(@($tr9.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr9) ; libelle $lw x $lh px, hauteurs mesurees : $($hs -join ', ') ; titre de comparaison : $([int]$ttlW) px"

# =====================================================================================================================
'--- TR10 : titres de jeux retires (D8-p)'
# Texte de l infobulle tel que 510 le passe a T (chaine de l instruction reelle, sequences `n comprises), puis sa
# traduction anglaise (derniere entree chargee : 011 redefinit la cle de 010 quand elle est la meme)
$tMem = [System.Management.Automation.Language.InvokeMemberExpressionAst]
$tt510 = @($asts['510'].FindAll({ param($x) $x -is $tMem -and $x.Expression.Extent.Text -ceq '$tip' -and $x.Member.Extent.Text -ceq 'SetToolTip' -and @($x.Arguments).Count -eq 2 -and $x.Arguments[0].Extent.Text -ceq '$txtLibFilter' }, $true))
$help = ''
if ($tt510.Count -eq 1) {
    $sc = @($tt510[0].Arguments[1].FindAll({ param($x) $x -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $x.StringConstantType -eq 'DoubleQuoted' }, $true))
    if ($sc.Count -eq 1) { $help = [string]$sc[0].Value }
}
$helpF = T $help; $script:Lang = 'en'; $helpE = T $help; $script:Lang = 'fr'
$tr10 = [ordered]@{}
$tr10['510 : une infobulle de la recherche'] = ($tt510.Count -eq 1 -and $help.Length -gt 100)
$tr10['francais : exemples fabriques'] = ($helpF -ceq $help -and $helpF.Contains('(ex. : pirate 2 fr)') -and $helpF.Contains("tom quest trouve TomsQuest et Tom's Quest, toms ne trouve pas Tom's."))
$tr10['anglais : traduite, memes exemples'] = ($helpE -cne $help -and $helpE.StartsWith('Search on file names: several words = all required (e.g. pirate 2 fr).') -and $helpE.Contains("tom quest finds TomsQuest and Tom's Quest, toms does not find Tom's."))
Chk 'TR10' ((Get-Bad $tr10) -ceq 'aucun') "$(@($tr10.Keys) -join ' ; ') ; ecarts : $(Get-Bad $tr10) ; « $(if ($helpE) { ($helpE -split "`n")[0] }) »"

# =====================================================================================================================
'--- TR11 : cadre de la calibration du lecteur, page de restauration (etape 9)'
$cmbDrive = [pscustomobject]@{ Text = 'ALPHA' }
function Get-TargetDrive([string]$d) { return 'BETA' }
function Get-RestoreFormat { return 'auto' }
function Get-RestorePlan([string]$a, [string]$b, [string]$c) { return @{ Kind = 'target' } }
function Get-RsCurveSet { return ,@(1) }
function Update-RsRules { }
function Get-RsCalibText { return $script:TrCal }
$tip = New-Object System.Windows.Forms.ToolTip
$own = @('$grpRsCal', '$lblRsCal', '$btnRsCurve', '$grpRsDir', '$btnRsStart')
$prop = @('Location', 'Size', 'AutoEllipsis', 'Anchor', 'AutoSize')
$ui540 = @($asts['540'].EndBlock.Statements | Where-Object { $_ -is $tAsg } | Where-Object { $lx = $_.Left.Extent.Text; $o = @($lx -split '\.'); $own -ccontains $o[0] -and ($o.Count -eq 1 -or $prop -ccontains $o[1]) } | ForEach-Object { $_.Extent.Text })
$ui540 += '$grpRsCal.Controls.AddRange(@($lblRsCal, $btnRsCurve))'
$gen540 = Join-Path $here 'gen-textes-rc2-540.ps1'
[System.IO.File]::WriteAllText($gen540, (($ui540 -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen540
$pg = New-Object System.Windows.Forms.Panel; $pg.Font = New-Object System.Drawing.Font('Segoe UI', 9.75); $pg.Size = '835,900'
$pg.Controls.AddRange([System.Windows.Forms.Control[]]@($grpRsCal, $grpRsDir, $btnRsStart))
$b11 = @(); $i11 = @(); $nA = 'ALPHA atelier du fond 01'; $nB = 'BETA atelier du fond 002'
$geo = { "$($lblRsCal.Height) $($grpRsCal.Height) $($grpRsDir.Top) $($btnRsStart.Top)" }
foreach ($lg in 'fr', 'en') {
    $script:Lang = $lg
    $fam = ((T "{0} : {1}.") -f (T 'Double densité'), ((@((T 'par tête'), '15/11/2026', ((T 'lecteur {0}') -f $nA), (T 'non convergée'))) -join ', ')) + ' ' + ((T "{0} : aucune courbe.") -f (T 'Haute densité'))
    foreach ($t in @((((T "Lecteur cible {0} : courbe croisée {1} → {0} ({2}), à la place de celle du lecteur {1}, sans calibration.") -f $nB, $nA, ((T 'par tête') + ', 16/11/2026')) + ' ' + $fam),
                     (((T "Lecteur cible {0} : aucune courbe croisée standard {1} → {0}, la restauration sera refusée au lancement.") -f $nB, $nA) + ' ' + $fam))) {
        $script:TrCal = $t; Update-RsCalib
        $need = $lblRsCal.GetPreferredSize((New-Object System.Drawing.Size($lblRsCal.Width, 0))).Height
        $i11 += "$lg $need px"
        if ($need -le 54) { $b11 += "$lg texte trop court pour l essai ($need px)" }
        if ($lblRsCal.Text -cne $t -or $lblRsCal.Height -lt $need) { $b11 += "$lg coupe : $($lblRsCal.Height) px pour $need" }
        if ($grpRsCal.Height -lt $lblRsCal.Bottom + 4 -or $grpRsDir.Top -lt $grpRsCal.Bottom -or $btnRsStart.Top -lt $grpRsDir.Bottom) { $b11 += "$lg cadres : $(& $geo)" }
    }
    $script:TrCal = (T "{0} : aucune courbe.") -f (T 'Double densité'); Update-RsCalib
    if ((& $geo) -cne '54 80 210 300') { $b11 += "$lg texte court : $(& $geo) (54 80 210 300 attendus)" }
}
$script:Lang = 'fr'
Chk 'TR11' ($b11.Count -eq 0) "hauteurs demandees : $($i11 -join ', ') ; texte court : $(& $geo) ; ecarts : $(if ($b11.Count) { $b11 -join ' ; ' } else { 'aucun' })"
$tip.Dispose(); $pg.Dispose()

# =====================================================================================================================
'--- TR12 / TR13 : ponctuation anglaise (etape 9)'
# Intitules alignes, liste fermee : comparaison (« : » en 11e position), rapport de la restauration et lignes de demarrage
# (en 13e). Un intitule nouveau s ajoute ici ; un texte ordinaire dont le titre a la meme longueur est vu
$rxCol = New-Object regex('^(?:(?=.{10}: )(?:Reference|Format|Size|SHA1 disk|SHA1 ref|Disk|Detection) +: |(?=.{12}: )(?:Folder|gw\.exe|Config|Incomplete|Detection|Drive|Unstable|Preserved|Date|Disk|Mode|Original|Read-back|Rules|Verdict|Report|Level|Head end|Zones|Write end|Extraction|Index|Flux) +: )'); $rxSp = New-Object regex('[\s\u00A0\u202F][:;!?]')
function Get-TrSpaced([string]$v) { return @(@($v -split '\r?\n') | Where-Object { $rxSp.IsMatch($rxCol.Replace($_, '')) }) }
$b12 = @(); $n12 = 0
foreach ($k in $script:I18n.Keys) { $n12++; if (@(Get-TrSpaced ([string]$script:I18n[$k])).Count -gt 0) { $b12 += [string]$script:I18n[$k] } }
$c12 = [ordered]@{
    'texte a la francaise vu' = (@(Get-TrSpaced 'RESTORE FAILED : x').Count -eq 1 -and @(Get-TrSpaced ' ; content').Count -eq 1 -and @(Get-TrSpaced "ok`r`nDone !").Count -eq 1 -and @(Get-TrSpaced 'DISK ERASED : x').Count -eq 1 -and @(Get-TrSpaced 'Disk full : x').Count -eq 1)
    'deuxieme deux-points d une ligne alignee vu' = (@(Get-TrSpaced 'Rules       : a : b').Count -eq 1 -and @(Get-TrSpaced 'Write end  : a').Count -eq 1)
    'intitule aligne et texte anglais admis' = (@(Get-TrSpaced 'Rules       : a: b; c').Count -eq 0 -and @(Get-TrSpaced 'Reference : a').Count -eq 0)
}
Chk 'TR12' ($n12 -gt 3000 -and $b12.Count -eq 0 -and (Get-Bad $c12) -ceq 'aucun') "$n12 entrees anglaises ; espace avant une ponctuation : $(if ($b12.Count) { "$($b12.Count) : " + (@($b12 | Select-Object -First 8 | ForEach-Object { '« ' + $_.Substring(0, [math]::Min(60, $_.Length)) + ' »' }) -join ' ; ') } else { 'aucune' }) ; controle du controle : $(Get-Bad $c12)"
$tStr = [System.Management.Automation.Language.StringConstantExpressionAst]; $tExp = [System.Management.Automation.Language.ExpandableStringExpressionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
$b13 = @(); $n13 = 0
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-6]\d\d-' -and $_.Name -notlike '110-*' } | Sort-Object Name)) {
    $a = Get-TrAst $f.Name.Substring(0, 3)
    foreach ($s in $a.FindAll({ param($x) $x -is $tStr -or $x -is $tExp }, $true)) {
        $n13++
        $tx = [string]$s.Value   # texte propre d une chaine a variables : sans ses expressions (leurs chaines sont vues a part)
        if ($s -is $tExp) { foreach ($ne in $s.NestedExpressions) { $tx = $tx.Replace([string]$ne.Extent.Text, '$') } }
        if ($tx -cnotmatch '(^|[^\s]) [:;!?]( |$)') { continue }
        if ($s.Parent -is $tCmd -and $s.Parent.GetCommandName() -ceq 'T') { continue }
        $b13 += "$($f.Name.Substring(0, 3)):$($s.Extent.StartLineNumber)"
    }
}
$vd = @($asts['300'].FindAll({ param($x) $x -is $tAsg -and $x.Left.Extent.Text -ceq '$verdict' -and $x.Right.Extent.Text.StartsWith("(T 'RESTAURATION ÉCHOUÉE')") }, $true) | ForEach-Object { $_.Extent.Text })
$genVd = Join-Path $here 'gen-textes-rc2-verdict.ps1'
$v13 = @(); $why = 'raison'; $reasons = @('un', 'deux')
foreach ($x in $vd) {
    [System.IO.File]::WriteAllText($genVd, $x, (New-Object System.Text.UTF8Encoding($true)))
    foreach ($lg in 'fr', 'en') { $script:Lang = $lg; . $genVd; $v13 += $verdict }
}
$script:Lang = 'fr'
Chk 'TR13' ($n13 -gt 5000 -and $b13.Count -eq 0 -and ($v13 -join '|') -ceq 'RESTAURATION ÉCHOUÉE : un ; deux|RESTORE FAILED: un; deux|RESTAURATION ÉCHOUÉE : raison|RESTORE FAILED: raison') "$n13 chaines des modules ; ponctuation francaise hors de T() : $(if ($b13.Count) { $b13 -join ', ' } else { 'aucune' }) ; verdicts : $($v13 -join ' | ')"

$nk = if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" } else { '' }
"=== bilan logic-textes-rc2 : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
