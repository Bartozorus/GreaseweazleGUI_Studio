param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.11 : test porte dans le depot (nom dans la campagne hors depot : logic-1210-export) : en-tete commun de commun.ps1, aucun
# chemin du poste, fichiers de travail sous tests\out. Set-TestCulture vient de commun.ps1.
# 12.10 (v1210\export) : export du tableau de l onglet « Qualite & alignement » (demande du 01/11/2026). Fonctions reelles
# extraites par l arbre syntaxique (texte tel quel, fichier de travail gen-1210-export.ps1, dot-source) : 190 New-AlignRow,
# Get-AlLevel, Get-AlignTableExport, Format-CsvField, ConvertTo-AlignTableText, Get-AlignTableSep, Export-AlignTable ;
# 195 Get-QualStaleText ; affectations $script:VersionLabel (000) et $script:QualView (040). Remplacants nommes : T, Append-Log
# (journal en memoire), Get-JitterRedBound, seuils, couleurs, police, $cmbDrive. Tableau : ListView reel cree en memoire,
# aucune fenetre affichee (System.Windows.Forms charge par Import-TestWinForms, aucun Add-Type). Copy-AlignTable (presse-papiers)
# n est pas appelee. Culture fr-FR par defaut (virgule decimale, separateur de liste « ; »), en-US pour un cas.
# Aucun gw, aucune application, aucune fenetre.
# 12.11 (lot L3) : New-AlignRow appelle Format-AsymCell et l en-tete de l export porte toujours une ligne « Asymetrie »,
# avant « Pistes » (Get-AsymSummary, Get-AsymSummaryText). Charges en plus : Get-AsymSign, Format-AsymCell,
# Get-AsymSummary, Get-AsymSummaryText (190), Get-Median (230), Format-UiNum (010), $script:ScoreAsymK et
# $script:AsymSignPct (040). Adaptes : A2 (libelles de l en-tete), B1 a B7, C1, D1 et F2 (une ligne d en-tete de plus) ;
# ajoutes : A6 (valeur de la ligne « Asymetrie »), G2 (« - » sans piste lisible).
# 12.14 rc2 : piste lisible a asymetrie non mesuree (cle AsymNA des metriques, Get-TrackMetrics ; Test-AsymNA, 190, charge
# en plus) : « - » dans « Asym. », « Ecart 3T » et « Ecart 4T ». Ajoutes : J1 (ligne de l export, case de l ecran), J2
# (ligne « Asymetrie » de l en-tete, asymetrie non finie sans la cle, tableau sans piste mesuree).
# 12.14 rc2 : piste sans signal d une mesure (ligne « SANS SIGNAL », New-AlignRow -NoSig, Tag.NoSig). Ajoute : J3 (« - »
# dans Score, vs ref, Asym., Ecart 3T et Ecart 4T, autres colonnes a leur valeur, ligne « Asymetrie » de l en-tete sans
# elle, cases de l ecran).
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture 'fr-FR'
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
if (-not (Test-Path -LiteralPath (Join-Path $mods '190-fn-qualite-alignement.ps1'))) { throw "modules introuvables sous $Wt" }

function Get-ExAst([string]$path) {
    $tk = $null; $er = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message) (ligne $(@($er)[0].Extent.StartLineNumber))" }
    return $ast
}
function Get-ExFnDefs([string]$path) {
    $h = @{}
    foreach ($fd in (Get-ExAst $path).FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)) { $h[$fd.Name] = $fd }
    return $h
}
function Get-ExAssign([string]$path, [string]$left) {
    $a = Get-ExAst $path
    $st = @($a.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -eq $left })
    if ($st.Count -ne 1) { throw "affectation $left dans $path : $($st.Count) (1 attendue)" }
    return $st[0].Extent.Text
}

$parts = New-Object System.Collections.Generic.List[string]; $found = @{}
$d190 = Get-ExFnDefs (Join-Path $mods '190-fn-qualite-alignement.ps1')
$d195 = Get-ExFnDefs (Join-Path $mods '195-fn-qualite-affichage.ps1')
$d230 = Get-ExFnDefs (Join-Path $mods '230-fn-calib-courbe.ps1')
$d010 = Get-ExFnDefs (Join-Path $mods '010-i18n.ps1')
foreach ($p in @(@($d190, '190', @('New-AlignRow', 'Get-AllDevCells', 'New-AlignLastInfo', 'Get-AlignRefLabel', 'ConvertTo-AlignRefLabel', 'Get-AlLevel', 'Get-AlignTableExport', 'Format-CsvField', 'ConvertTo-AlignTableText', 'Get-AlignTableSep', 'Export-AlignTable', 'Get-AsymSign', 'Format-AsymCell', 'Get-AsymSummary', 'Get-AsymSummaryText', 'Test-AsymNA')),
                 @($d195, '195', @('Get-QualStaleText')), @($d230, '230', @('Get-Median')), @($d010, '010', @('Format-UiNum')))) {
    foreach ($n in $p[2]) {
        if (-not $p[0].ContainsKey($n)) { throw "fonction $n introuvable dans $($p[1]) (correctif pas encore applique ?)" }
        $parts.Add($p[0][$n].Extent.Text); $found[$n] = "$($p[1]):$($p[0][$n].Extent.StartLineNumber)"
    }
}
$parts.Add((Get-ExAssign (Join-Path $mods '000-entete.ps1') '$script:VersionLabel'))
# 12.11 rc3 (R7) : gestionnaire reel de « Fixer comme reference » (530), extrait par l arbre syntaxique (cas I2)
$refClick = @((Get-ExAst (Join-Path $mods '530-ui-onglets-techniques.ps1')).FindAll({ param($x) $x -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $x.Expression.Extent.Text -eq '$btnAlRef' -and $x.Member.Extent.Text -eq 'Add_Click' }, $true))
if ($refClick.Count -ne 1) { throw "gestionnaire de « Fixer comme reference » : $($refClick.Count) (1 attendu)" }
$parts.Add("function Invoke-AlRefClick {`r`n" + $refClick[0].Arguments[0].ScriptBlock.EndBlock.Extent.Text + "`r`n}")
$parts.Add((Get-ExAssign (Join-Path $mods '040-etat-formats.ps1') '$script:QualView'))
foreach ($k in '$script:ScoreAsymK', '$script:AsymSignPct', '$script:AsymJudgeMin', '$script:AsymJudgeMinHead') { $parts.Add((Get-ExAssign (Join-Path $mods '040-etat-formats.ps1') $k)) }   # 12.11
$gen = Join-Path $here 'gen-1210-export.ps1'
[System.IO.File]::WriteAllText($gen, ((@($parts) -join "`r`n`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen

# ---------------------------------------------------------------- remplacants
function T([string]$s) { return $s }
$script:RLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text) { $script:RLog.Add($text) }
function Get-JitterRedBound { return 120.0 }
$script:JitterOk = 50.0; $script:HealthErrOk = 2
$script:Lang = 'fr'                                   # 12.11 : lu par Format-UiNum (separateur decimal de la culture)
$cmbDrive = [pscustomobject]@{ Text = 'Sony (A)' }
Import-TestWinForms
try { $bold = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold) }
catch { [void][System.Reflection.Assembly]::Load('System.Drawing.Common'); $bold = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold) }
$script:AlColors = @{ 0 = [System.Drawing.Color]::FromArgb(86, 196, 108); 1 = [System.Drawing.Color]::FromArgb(188, 214, 94); 2 = [System.Drawing.Color]::FromArgb(245, 176, 66); 3 = [System.Drawing.Color]::FromArgb(233, 86, 80) }
$script:AlFg = @{ 0 = [System.Drawing.Color]::Black; 1 = [System.Drawing.Color]::Black; 2 = [System.Drawing.Color]::Black; 3 = [System.Drawing.Color]::White }
$lvAl = New-Object System.Windows.Forms.ListView
$lvAl.View = 'Details'
foreach ($c in @('Piste', 'État', 'Erreurs', 'Trous', 'Stab', 'Jitter ns', 'Score', 'vs réf', 'Asym.', 'Cell ns', 'Tous ns', '1/1000 ns')) { [void]$lvAl.Columns.Add($c, 60) }

function New-M([double]$ooc, [double]$dr, [double]$stab, [double]$j, [double]$r3, [double]$r4, [double]$cell, [int]$level, [switch]$Weak, [switch]$Bad, [switch]$Missing, [switch]$Unjudged) {
    $m = @{ Bad = [bool]$Bad; Missing = [bool]$Missing; J = $j; R3 = $r3; R4 = $r4; Ooc = $ooc; Dr = $dr; Cell = $cell; Stab = $stab; Asym = 0.0; Score = 9999; Level = $level; Weak = [bool]$Weak; Unjudged = [bool]$Unjudged }
    if (-not $m.Bad) { $m.Asym = [math]::Abs($r3 - 1.5) + [math]::Abs($r4 - 2.0); $m.Score = [math]::Round($j + 2000 * $m.Asym + 5 * $ooc + 50 * $dr + $stab, 0) }
    return $m
}
function Fill-Table {
    $lvAl.Items.Clear()
    [void]$lvAl.Items.Add((New-AlignRow '0.0' (New-M 0 0 1 23.4 1.512 1.987 2000 0) '' '-' -1))
    [void]$lvAl.Items.Add((New-AlignRow '1.1' (New-M 2.5 0.5 3 1180.2 1.44 2.09 1990 1 -Weak) '' '+5 %' 0))
    [void]$lvAl.Items.Add((New-AlignRow '3.1' (New-M 0 0 0 0 0 0 0 2 -Bad -Missing) ' (réécrite x2)' '-' -1))
    [void]$lvAl.Items.Add((New-AlignRow '40.0' (New-M 0 0 0 30 1.5 2.0 2000 0 -Unjudged) '' '-' -1))
}
function Set-MeasureView {
    $v = $script:QualView
    $v.State = 'result'; $v.Kind = 'measure'; $v.Reason = ''; $v.At = [datetime]::new(2026, 11, 1, 17, 49, 0); $v.Has = $true
    $v.Res = @{ Kind = 'measure'; HealthText = 'SUPPORT SAIN  -  4/4 pistes propres'; ScoreText = 'Qualité de lecture : score 100 - BON, stable'; Ctx = @{ Drive = 'Sony MPF920; A'; Heads = '0+1'; Revs = 3 } }
    $script:AlignRefLabel = 'lecteur A, tête 0, 01/11 17:49'
}
function Get-Lines([string]$text) { return ,@($text -split "`r`n") }

# ---------------------------------------------------------------- controles et sortie
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    if (-not $ok) { $script:Fail++; $script:FailIds += $id }
    '{0,-8} {1,-12} {2}' -f $id, $(if ($ok) { 'conforme' } else { 'NON CONFORME' }), $d
}

"logic-1210-export : $(@($found.Keys).Count) fonctions ($(@($found.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name) $($_.Value)" }) -join ' ; ')) ; PowerShell $($PSVersionTable.PSVersion)"
"Version $($script:VersionLabel) ; culture $([System.Globalization.CultureInfo]::CurrentCulture.Name), separateur de liste « $([System.Globalization.CultureInfo]::CurrentCulture.TextInfo.ListSeparator) »"

# ---------------------------------------------------------------- A : structure de l export (mesure)
"--- A : structure (mesure, 4 pistes)"
Fill-Table; Set-MeasureView
$x = Get-AlignTableExport
$labels = @($x.Head | ForEach-Object { [string]$_[0] })
$vals = @{}; foreach ($h in $x.Head) { $vals[[string]$h[0]] = [string]$h[1] }
Chk 'A1' (@($x.Rows).Count -eq 4 -and @($x.Cols).Count -eq 14 -and @($x.Rows | Where-Object { @($_).Count -ne 14 }).Count -eq 0) "$(@($x.Rows).Count) ligne(s) de $(@($x.Cols).Count) colonnes"
Chk 'A2' (($labels -join '|') -eq 'Application|Export|Résultat|Heure du résultat|Lecteur|Têtes|Tours|État du support|Score|Référence|Asymétrie|Pistes') "en-tete : $($labels -join ' | ')"
Chk 'A3' ($vals['Application'] -eq "Greaseweazle Studio $($script:VersionLabel)" -and $vals['Résultat'] -eq 'Mesure de la disquette' -and $vals['Heure du résultat'] -eq '01/11/2026 17:49:00' -and $vals['Lecteur'] -eq 'Sony MPF920; A' -and $vals['Têtes'] -eq '0+1' -and $vals['Tours'] -eq '3' -and $vals['Pistes'] -eq '4' -and $vals['Référence'] -eq 'lecteur A, tête 0, 01/11 17:49') "valeurs : $($vals['Application']) ; $($vals['Résultat']) ; $($vals['Heure du résultat']) ; $($vals['Lecteur']) ; $($vals['Têtes']) ; $($vals['Tours']) ; $($vals['Pistes'])"
Chk 'A4' ($vals['Export'] -match '^\d\d/\d\d/\d{4} \d\d:\d\d:\d\d$') "date d export : $($vals['Export'])"
Chk 'A5' ($lvAl.Items[0].Tag.M.Score -eq 74 -and $lvAl.Items[1].Tag.M.Weak -and $lvAl.Items[2].Tag.M.Bad) "Tag.M present sur les lignes (score piste 1 : $($lvAl.Items[0].Tag.M.Score))"
# 12.11 : asymetries 0,025, 0,150 et 0 (ecarts de sens opposes ou nuls) : pas de signe commun, forme courte
Chk 'A6' ($vals['Asymétrie'] -eq 'médiane 0,025, sans signe commun ; 117 point(s) du score moyen') "ligne « Asymétrie » : $($vals['Asymétrie'])"

# ---------------------------------------------------------------- B : CSV francais
"--- B : CSV fr-FR (« ; », virgule decimale)"
$sep = Get-AlignTableSep 'C:\x\gw-qualite.csv'
$txt = ConvertTo-AlignTableText $x $sep
$L = Get-Lines $txt
Chk 'B1' ($sep -eq ';' -and $L.Count -eq 18 -and $L[17] -eq '' -and -not ($txt -replace "`r`n", '').Contains("`n")) "separateur « $sep », $($L.Count - 1) lignes, CRLF seules"
Chk 'B2' ($L[4] -eq 'Lecteur;"Sony MPF920; A"') "champ avec « ; » entre guillemets : $($L[4])"
Chk 'B3' ($L[12] -eq 'Piste;État;Erreurs/tour;Trous/tour;Stabilité;Jitter ns;Score;vs réf;Asym.;Écart 3T;Écart 4T;Cellule ns;Écart tous intervalles ns;Écart 1/1000 ns') "colonnes : $($L[12])"
Chk 'B4' ($L[13] -eq '0.0;SAIN;0,0;0,0;1;23;74;-;0,025;+0,012;-0,013;2000;;') "piste saine : $($L[13])"
Chk 'B5' ($L[14] -eq '1.1;À SURVEILLER (zone instable);2,5;0,5;3;1180;1521;+5 %;0,150;-0,060;+0,090;1990;;') "piste a surveiller, score sans separateur de milliers : $($L[14])"
Chk 'B6' ($L[15] -eq '3.1;ABSENTE (réécrite x2);-;-;-;-;-;-;-;-;-;-;;') "piste absente : $($L[15])"
Chk 'B7' ($L[16] -eq '40.0;NON JUGÉE;0,0;0,0;0;30;30;-;0,000;0,000;0,000;2000;;') "piste non jugee, ecarts nuls : $($L[16])"
$shown = [string]$lvAl.Items[1].SubItems[6].Text
Chk 'B8' ($shown -ne '1521' -and $shown -match '^1.521$') "score affiche a l ecran avec separateur de milliers (« $shown »), exporte « 1521 »"

# ---------------------------------------------------------------- C : CSV anglais
"--- C : CSV en-US (« , », point decimal)"
Set-TestCulture 'en-US'
$sepE = Get-AlignTableSep 'C:\x\gw-qualite.csv'
$xe = Get-AlignTableExport
$LE = Get-Lines (ConvertTo-AlignTableText $xe $sepE)
Set-TestCulture 'fr-FR'
Chk 'C1' ($sepE -eq ',' -and $LE[13] -eq '0.0,SAIN,0.0,0.0,1,23,74,-,0.025,+0.012,-0.013,2000,,') "separateur « $sepE » : $($LE[13])"
Chk 'C2' ($LE[8] -eq 'Score,"Qualité de lecture : score 100 - BON, stable"') "texte du score avec virgule entre guillemets : $($LE[8])"

# ---------------------------------------------------------------- D : texte tabule
"--- D : texte tabule (.txt)"
$sepT = Get-AlignTableSep 'C:\x\gw-qualite.txt'
$LT = Get-Lines (ConvertTo-AlignTableText $x $sepT)
Chk 'D1' ($sepT -eq "`t" -and $LT[4] -eq "Lecteur`tSony MPF920; A" -and $LT[13] -eq "0.0`tSAIN`t0,0`t0,0`t1`t23`t74`t-`t0,025`t+0,012`t-0,013`t2000`t`t") "tabulations, « ; » non protege : $($LT[4])"

# ---------------------------------------------------------------- E : etats du resultat
"--- E : resultat perime, controle apres ecriture"
$script:QualView.State = 'stale'; $script:QualView.Reason = 'written'
$xs = Get-AlignTableExport; $vs = @{}; foreach ($h in $xs.Head) { $vs[[string]$h[0]] = [string]$h[1] }
Chk 'E1' ($vs['Résultat'] -eq 'Mesure de la disquette (périmé) : Disquette écrite depuis la mesure') "perime : $($vs['Résultat'])"
$v = $script:QualView; $v.State = 'result'; $v.Kind = 'check'; $v.Reason = ''
$v.Res = @{ Kind = 'check'; HealthText = 'COPIE SAINE'; ScoreText = 'Contrôle après écriture : score moyen 80 (BON) sur 4 piste(s) lisible(s)' }
$script:AlignRefLabel = ''
$xc = Get-AlignTableExport; $vc = @{}; foreach ($h in $xc.Head) { $vc[[string]$h[0]] = [string]$h[1] }
$lc = @($xc.Head | ForEach-Object { [string]$_[0] })
Chk 'E2' ($vc['Résultat'] -eq 'Contrôle après écriture' -and $vc['Lecteur'] -eq 'Sony (A)' -and -not $vc.ContainsKey('Têtes') -and -not $vc.ContainsKey('Tours') -and -not $vc.ContainsKey('Référence') -and $vc['État du support'] -eq 'COPIE SAINE') "controle : $($lc -join ' | ') ; lecteur $($vc['Lecteur'])"
Set-MeasureView

# ---------------------------------------------------------------- F : fichier
"--- F : fichier CSV (UTF-8 avec BOM) et tableau vide"
$out = Join-Path $here 'out-export.csv'
if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Force }
$n0 = $script:RLog.Count
$n = Export-AlignTable $out
$bytes = [System.IO.File]::ReadAllBytes($out)
$body = [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
$new = @($script:RLog | Select-Object -Skip $n0)
Chk 'F1' ($n -eq 4 -and $bytes.Length -gt 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) "4 pistes, BOM UTF-8 ($($bytes.Length) octets)"
Chk 'F2' ($body -eq (ConvertTo-AlignTableText (Get-AlignTableExport) ';') -or ($body -split "`r`n")[13] -eq '0.0;SAIN;0,0;0,0;1;23;74;-;0,025;+0,012;-0,013;2000;;') "contenu du fichier = texte « ; »"
Chk 'F3' ($new.Count -eq 1 -and $new[0] -eq "Qualité : tableau de 4 piste(s) exporté dans $out.") "journal : $($new -join ' / ')"
Remove-Item -LiteralPath $out -Force
$lvAl.Items.Clear()
$n0 = $script:RLog.Count
$n = Export-AlignTable $out
$new = @($script:RLog | Select-Object -Skip $n0)
Chk 'F4' ($n -eq 0 -and -not (Test-Path -LiteralPath $out) -and $new.Count -eq 1 -and $new[0] -eq 'Qualité : aucun tableau à exporter (lancez une mesure ou un contrôle).') "tableau vide : $n piste, fichier absent, journal : $($new -join ' / ')"

# ---------------------------------------------------------------- G : ligne sans Tag.M (repli sur le texte affiche)
"--- G : ligne sans metriques"
$it = New-Object System.Windows.Forms.ListViewItem('5.0')
foreach ($s in @('SAIN', '0,0', '0,0', '1', '23', '1 521', '-', '0,025', '2000')) { [void]$it.SubItems.Add($s) }
[void]$lvAl.Items.Add($it)
$xg = Get-AlignTableExport
Chk 'G1' ((@($xg.Rows[0]) -join ';') -eq '5.0;SAIN;0,0;0,0;1;23;1 521;-;0,025;-;-;2000;;') "repli : $(@($xg.Rows[0]) -join ';')"
$vg = @{}; foreach ($h in $xg.Head) { $vg[[string]$h[0]] = [string]$h[1] }
Chk 'G2' ($vg['Asymétrie'] -eq '-') "12.11 : aucune piste lisible avec ses metriques : ligne « Asymétrie » : $($vg['Asymétrie'])"

# ---------------------------------------------------------------- H : cablage (530) et textes anglais (018)
"--- H : cablage de l onglet et traductions"
$s530 = [System.IO.File]::ReadAllText((Join-Path $mods '530-ui-onglets-techniques.ps1'))
Chk 'H1' ($s530.Contains('$btnAlExport = New-Object System.Windows.Forms.Button') -and $s530.Contains('$lblAlRef, $btnAlExport,') -and $s530.Contains('$lvAl.ContextMenuStrip = $mnuAl') -and $s530.Contains('$lvAl.Add_KeyDown(') -and $s530.Contains('Export-AlignTable $d.FileName') -and $s530.Contains('[void](Copy-AlignTable)')) 'bouton dans l onglet, menu contextuel, Ctrl+C, appels Export/Copy'
$p018 = Join-Path $mods '018-i18n-1210.ps1'
$b018 = [System.IO.File]::ReadAllBytes($p018)
$t018 = [System.Text.Encoding]::UTF8.GetString($b018, 3, $b018.Length - 3)
Chk 'H2' ($b018[0] -eq 0xEF -and $b018[1] -eq 0xBB -and $b018[2] -eq 0xBF -and -not ($t018 -replace "`r`n", '').Contains("`n") -and $t018.EndsWith("`r`n")) '018 : BOM UTF-8, CRLF seules, fin de ligne finale'
# cles T() des nouvelles fonctions (190) et du bloc 530 : toutes traduites dans 010-018
$keys = New-Object System.Collections.Generic.HashSet[string]
foreach ($f in (Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1')) {
    $t = [System.IO.File]::ReadAllText($f.FullName)
    foreach ($mm in [regex]::Matches($t, "\`$script:I18n\['((?:[^']|'')*)'\]")) { [void]$keys.Add($mm.Groups[1].Value.Replace("''", "'")) }
    foreach ($mm in [regex]::Matches($t, "\`$script:I18n\[`"([^`"]*)`"\]")) { [void]$keys.Add($mm.Groups[1].Value) }
}
$newCode = (@('Get-AlignTableExport', 'Export-AlignTable', 'Copy-AlignTable') | ForEach-Object { $d190[$_].Extent.Text }) -join "`n"
$i0 = $s530.IndexOf('$btnAlExport = New-Object'); $i1 = $s530.IndexOf('$tabAl.Controls.AddRange')
$newCode += "`n" + $s530.Substring($i0, $i1 - $i0)
$used = New-Object System.Collections.Generic.HashSet[string]
foreach ($mm in [regex]::Matches($newCode, "\(T '((?:[^']|'')*)'\)")) { [void]$used.Add($mm.Groups[1].Value.Replace("''", "'")) }
foreach ($mm in [regex]::Matches($newCode, "\(T `"([^`"]*)`"\)")) { [void]$used.Add($mm.Groups[1].Value) }
$missing = @($used | Where-Object { -not $keys.Contains($_) })
Chk 'H3' ($used.Count -ge 25 -and $missing.Count -eq 0) "$($used.Count) cles T() dans le nouveau code, $($missing.Count) sans traduction$(if ($missing.Count) { ' : ' + ($missing -join ' ; ') })"

# ================================================================ I. 12.11 rc3 (R7) : etiquette de la reference
# I1 lecteur, tetes et heure de la mesure memorisee (vraie New-AlignLastInfo) ; I2 vrai gestionnaire de « Fixer comme
# reference » (530) apres un changement du lecteur du bandeau et de la liste « Tetes » : etiquette de la mesure (la rc2.2
# prenait le bandeau, la liste et l heure du clic) ; I3 les deux mesures memorisees (190, 170) posent l information,
# « Reinitialiser » l efface
function Save-Config { return $true }
function Show-AppMessage { }
$i1a = New-AlignLastInfo @{ '2.0' = 1; '2.1' = 1; '40.1' = 1 } 'Sony (A)'; $i1b = New-AlignLastInfo @{ '3.1' = 1 } 'Teac (0)'
Chk 'I1' ($i1a.Drive -ceq 'Sony (A)' -and $i1a.Heads -ceq '0+1' -and $i1b.Heads -ceq '1' -and $i1a.At -is [datetime] -and ((Get-Date) - $i1a.At).TotalSeconds -lt 60) "mesure de 2.0, 2.1, 40.1 : tetes « $($i1a.Heads) » ; de 3.1 : « $($i1b.Heads) »"
$script:AlignLast = @{ '0.0' = @{ Score = 169 }; '0.1' = @{ Score = 170 } }
$script:AlignLastInfo = New-AlignLastInfo $script:AlignLast 'Sony (A)'; $script:AlignLastInfo.At = [datetime]'2026-11-15T18:48:00'
$cmbDrive.Text = 'Teac (0)'; $cmbAlHead = [pscustomobject]@{ Text = '0' }; $lblAlRef = [pscustomobject]@{ Text = '' }
$script:RLog.Clear()
Invoke-AlRefClick
Chk 'I2' ($script:AlignRefLabel -ceq 'lecteur Sony (A), tête 0+1, 15/11 18:48' -and $lblAlRef.Text -ceq 'Référence : lecteur Sony (A), tête 0+1, 15/11 18:48 (2 piste(s))' -and $script:RLog.Count -eq 1 -and $script:RLog[0] -ceq 'Mesure : référence fixée (lecteur Sony (A), tête 0+1, 15/11 18:48).') "bandeau passe a Teac (0), liste Tetes a 0, clic apres la mesure : « $($script:AlignRefLabel) »"
$s170 = [System.IO.File]::ReadAllText((Join-Path $mods '170-fn-controle-ecriture.ps1')); $s190 = [System.IO.File]::ReadAllText((Join-Path $mods '190-fn-qualite-alignement.ps1'))
$rxL = '\$script:AlignLast = \$last\r?\n\s*\$script:AlignLastInfo = New-AlignLastInfo \$last '
Chk 'I3' ([regex]::Matches($s170, '\$script:AlignLast = ').Count -eq 1 -and [regex]::IsMatch($s170, $rxL) -and [regex]::Matches($s190, '\$script:AlignLast = ').Count -eq 1 -and [regex]::IsMatch($s190, $rxL) -and $s530.Contains('$script:AlignLast = $null; $script:AlignLastInfo = $null')) 'controle apres ecriture (170) et mesure (190) : AlignLastInfo pose avec AlignLast ; Reinitialiser (530) l efface'

# I4 (12.15, etape 9) : etiquette relue de la configuration (vraie ConvertTo-AlignRefLabel) dans la langue de l interface :
# francais -> anglais, anglais -> francais, meme langue inchangee, nom de lecteur qui contient « , tête », autre texte
# inchange. rc2 : etiquette gardee en francais dans l interface anglaise
$k4 = 'lecteur {0}, tête {1}, {2}'; $i18n4 = $script:I18n
$script:I18n = @{}; foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' -File | Sort-Object Name)) { . $f.FullName }
$en4 = [string]$script:I18n[$k4]
function T([string]$s) { return $s }
$f4 = @('drive ALPHA (A), head 0+1, 15/11 18:48', 'lecteur ALPHA (A), tête 0+1, 15/11 18:48', 'ancienne étiquette', '' | ForEach-Object { ConvertTo-AlignRefLabel $_ })
function T([string]$s) { if ($script:I18n.ContainsKey($s)) { return $script:I18n[$s] }; return $s }
$e4 = @('lecteur ALPHA (A), tête 0+1, 15/11 18:48', 'drive ALPHA (A), head 0+1, 15/11 18:48', 'lecteur BETA, tête neuve, tête 1, 02/01 09:05', 'ancienne étiquette' | ForEach-Object { ConvertTo-AlignRefLabel $_ })
function T([string]$s) { return $s }
$script:I18n = $i18n4; $script:Lang = 'fr'
Chk 'I4' ($en4 -ceq 'drive {0}, head {1}, {2}' -and ($f4 -join '|') -ceq 'lecteur ALPHA (A), tête 0+1, 15/11 18:48|lecteur ALPHA (A), tête 0+1, 15/11 18:48|ancienne étiquette|' -and
          ($e4 -join '|') -ceq 'drive ALPHA (A), head 0+1, 15/11 18:48|drive ALPHA (A), head 0+1, 15/11 18:48|drive BETA, tête neuve, head 1, 02/01 09:05|ancienne étiquette') "etiquette relue : en francais « $($f4 -join ' | ') » ; en anglais « $($e4 -join ' | ') »"

# ================================================================ J. 12.14 rc2 : piste a asymetrie non mesuree
# Piste lisible presque sans intervalle de 3 ou de 4 cellules : ses metriques portent AsymNA, des rapports NaN et une
# asymetrie de 0 (Get-TrackMetrics, 190). Export : « - » dans « Asym. », « Ecart 3T » et « Ecart 4T », autres colonnes a
# leur valeur. Metriques fictives : jitter 40 ns, 1 erreur par tour, stabilite 2 : score 40 + 5 + 2 = 47. Ligne
# « Asymetrie » de l en-tete : sur les deux pistes mesurees (0,025 de sens opposes ; +0,020 et +0,031, soit 0,051, score
# 30 + 102 = 132) : mediane 0,038, sans signe commun, part du score 2 000 x 0,076 / 3 pistes lisibles = 50,7 -> 51 (76
# si elle etait rapportee aux deux pistes mesurees)
"--- J : piste a asymetrie non mesuree (12.14 rc2)"
function New-MNa([double]$ooc, [double]$stab, [double]$j, [double]$cell) {
    $m = New-M $ooc 0 $stab $j 1.5 2.0 $cell 0
    $m.AsymNA = $true; $m.R3 = [double]::NaN; $m.R4 = [double]::NaN
    return $m
}
Set-MeasureView
$lvAl.Items.Clear()
[void]$lvAl.Items.Add((New-AlignRow '0.0' (New-M 0 0 1 23.4 1.512 1.987 2000 0) '' '-' -1))
[void]$lvAl.Items.Add((New-AlignRow '0.1' (New-MNa 1 2 40 2000) '' '-' -1))
[void]$lvAl.Items.Add((New-AlignRow '1.0' (New-M 0 0 0 30 1.52 2.031 2000 0) '' '-' -1))
[void]$lvAl.Items.Add((New-AlignRow '1.1' (New-M 0 0 0 0 0 0 0 2 -Bad) '' '-' -1))
$xj = Get-AlignTableExport
$LJ = Get-Lines (ConvertTo-AlignTableText $xj ';')
$cj = $lvAl.Items[1].SubItems
$j1 = ($LJ[14] -eq '0.1;SAIN;1,0;0,0;2;40;47;-;-;-;-;2000;;' -and $LJ[13] -eq '0.0;SAIN;0,0;0,0;1;23;74;-;0,025;+0,012;-0,013;2000;;' -and $LJ[15] -eq '1.0;SAIN;0,0;0,0;0;30;132;-;0,051;+0,020;+0,031;2000;;' -and $LJ[16] -eq '1.1;ILLISIBLE;-;-;-;-;-;-;-;-;-;-;;' -and
       [string]$cj[8].Text -eq '-' -and $cj[8].BackColor.ToArgb() -eq $cj[9].BackColor.ToArgb() -and $cj[8].ForeColor.ToArgb() -eq $cj[9].ForeColor.ToArgb() -and [string]$cj[6].Text -eq '47' -and
       $lvAl.Items[2].SubItems[8].BackColor.ToArgb() -eq $script:AlColors[2].ToArgb() -and [string]$lvAl.Items[2].SubItems[8].Text -eq '+0,051')
Chk 'J1' $j1 "piste a asymetrie non mesuree : $($LJ[14]) ; a l ecran : case « $($cj[8].Text) » sans couleur de niveau, score « $($cj[6].Text) » ; piste mesuree : $($LJ[15])"
$vj = @{}; foreach ($h in $xj.Head) { $vj[[string]$h[0]] = [string]$h[1] }
# Asymetrie NaN dans des metriques sans la cle AsymNA (precaution de Test-AsymNA) : meme ligne ; tableau sans piste mesuree
$mjN = New-M 1 0 2 40 1.5 2.0 2000 0; $mjN.Asym = [double]::NaN; $mjN.R4 = [double]::NaN; $mjN.Score = 47
$lvAl.Items.Clear()
[void]$lvAl.Items.Add((New-AlignRow '0.1' $mjN '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '2.0' (New-MNa 0 0 30 2000) '' '-' -1))
$xj2 = Get-AlignTableExport
$vj2 = @{}; foreach ($h in $xj2.Head) { $vj2[[string]$h[0]] = [string]$h[1] }
$j2 = ($vj['Asymétrie'] -eq 'médiane 0,038, sans signe commun ; 51 point(s) du score moyen' -and $vj['Pistes'] -eq '4' -and (@($xj2.Rows[0]) -join ';') -eq '0.1;SAIN;1,0;0,0;2;40;47;-;-;-;-;2000;;' -and (@($xj2.Rows[1]) -join ';') -eq '2.0;SAIN;0,0;0,0;0;30;30;-;-;-;-;2000;;' -and
       $vj2['Asymétrie'] -eq '-' -and $vj2['Pistes'] -eq '2')
Chk 'J2' $j2 "ligne « Asymétrie » sur les pistes mesurees : $($vj['Asymétrie']) ; asymetrie NaN sans la cle : $(@($xj2.Rows[0]) -join ';') ; tableau sans piste mesuree : « $($vj2['Asymétrie']) »"
$lvAl.Items.Clear()
# J3 : piste sans signal (bruit relu) : metriques fictives, 12 000 erreurs par tour, stabilite 3, jitter 401 ns, rapports
# 1,56 et 2,07 (asymetrie 0,13, score 60 664) ; la meme a l asymetrie non mesuree (rapport 4T/2T NaN). Export : « - »
# dans Score, vs ref, Asym., Ecart 3T et Ecart 4T ; erreurs « 12000,0 », trous « 0,0 », stabilite « 3 », jitter « 401 »,
# cellule « 2000 ». Ligne « Asymetrie » de l en-tete sur la seule piste 0.0 (0,025 de sens opposes) : part
# 2 000 x 0,025 / 1 = 50 ; avec elles : mediane (0,025 + 0,13) / 2 = 0,078, part 2 000 x 0,155 / 3 = 103
"--- J3 : piste sans signal (12.14 rc2)"
Set-MeasureView
$mjS = New-M 12000 0 3 401 1.56 2.07 2000 2; $mjS.NoSignal = $true
$mjSn = New-MNa 12000 3 401 2000; $mjSn.NoSignal = $true; $mjSn.Level = 2
[void]$lvAl.Items.Add((New-AlignRow '0.0' (New-M 0 0 1 23.4 1.512 1.987 2000 0) '' '-' -1))
[void]$lvAl.Items.Add((New-AlignRow '79.0' $mjS '' '-' -1 -NoSig))
[void]$lvAl.Items.Add((New-AlignRow '79.1' $mjSn '' '-' -1 -NoSig))
$xj3 = Get-AlignTableExport
$LJ3 = Get-Lines (ConvertTo-AlignTableText $xj3 ';')
$vj3 = @{}; foreach ($h in $xj3.Head) { $vj3[[string]$h[0]] = [string]$h[1] }
$cj3 = $lvAl.Items[1].SubItems
$j3 = ($LJ3[13] -eq '0.0;SAIN;0,0;0,0;1;23;74;-;0,025;+0,012;-0,013;2000;;' -and $LJ3[14] -eq '79.0;SANS SIGNAL;12000,0;0,0;3;401;-;-;-;-;-;2000;;' -and $LJ3[15] -eq '79.1;SANS SIGNAL;12000,0;0,0;3;401;-;-;-;-;-;2000;;' -and
       $mjS.Score -eq 60664 -and $vj3['Asymétrie'] -eq 'médiane 0,025, sans signe commun ; 50 point(s) du score moyen' -and $vj3['Pistes'] -eq '3' -and
       [string]$cj3[1].Text -eq 'SANS SIGNAL' -and [string]$cj3[6].Text -eq '-' -and [string]$cj3[8].Text -eq '-' -and $cj3[6].BackColor.ToArgb() -eq $cj3[9].BackColor.ToArgb() -and $cj3[8].BackColor.ToArgb() -eq $cj3[9].BackColor.ToArgb() -and
       $cj3[1].BackColor.ToArgb() -eq $script:AlColors[1].ToArgb())
Chk 'J3' $j3 "piste sans signal : $($LJ3[14]) ; a l asymetrie non mesuree : $($LJ3[15]) ; ligne « Asymétrie » : $($vj3['Asymétrie'])"
$lvAl.Items.Clear()

# K1 (12.15 rc2, C5.8 n 59) : gain de lecture de chaque tete (Res.GainText, Invoke-AlignAnalysis) : ligne « Gain de lecture »
# de l en-tete, apres « Reference » et avant « Asymetrie » ; sans lui (mesure d avant, controle) : pas de ligne
"--- K : gain de lecture (12.15 rc2)"
Fill-Table; Set-MeasureView
$script:QualView.Res.GainText = "tête 0 : 1,40 (d'après la mesure sur l'image) ; tête 1 : 1,70 (valeur par défaut)"
$xk = Get-AlignTableExport
$lk = @($xk.Head | ForEach-Object { [string]$_[0] })
$vk = @{}; foreach ($h in $xk.Head) { $vk[[string]$h[0]] = [string]$h[1] }
$tK = Get-Lines (ConvertTo-AlignTableText $xk ';')
$script:QualView.Res.Remove('GainText')
$lk0 = @((Get-AlignTableExport).Head | ForEach-Object { [string]$_[0] })
Chk 'K1' (($lk -join '|') -eq 'Application|Export|Résultat|Heure du résultat|Lecteur|Têtes|Tours|État du support|Score|Référence|Gain de lecture|Asymétrie|Pistes' -and $vk['Gain de lecture'] -ceq "tête 0 : 1,40 (d'après la mesure sur l'image) ; tête 1 : 1,70 (valeur par défaut)" -and $tK[10] -ceq "Gain de lecture;`"tête 0 : 1,40 (d'après la mesure sur l'image) ; tête 1 : 1,70 (valeur par défaut)`"" -and ($lk0 -join '|') -eq 'Application|Export|Résultat|Heure du résultat|Lecteur|Têtes|Tours|État du support|Score|Référence|Asymétrie|Pistes') "en-tete : $($lk -join ' | ') ; ligne « $($tK[10]) » ; sans gain : $($lk0.Count) lignes"
$lvAl.Items.Clear()

# L1 a L4 (12.15 rc3) : ecart de tous les intervalles (AllRms et AllP999 des metriques, Get-AllDevCells) : deux dernieres
# colonnes du tableau (entiers, sans couleur) et de l export (une decimale puis entier, sans separateur de milliers) ; vides
# pour une piste protegee (-Prot, illisible ou non), sans signal, illisible, a zones de vitesse decalee (AllSkip) ou sans
# mesure (NaN). Memes lignes sans ces metriques : tout le reste identique (texte, couleurs, icones)
"--- L : ecart de tous les intervalles (12.15 rc3)"
function New-MAll([double]$rms, [double]$p) { $m = New-M 0 0 1 23.4 1.512 1.987 2000 0; $m.AllRms = $rms; $m.AllP999 = $p; return $m }
function Add-RowsL([bool]$with) {
    $lvAl.Items.Clear()
    $nan = [double]::NaN; $a = @((New-MAll 71.24 243.6), (New-MAll 1180.62 2345.4), (New-MAll 71.24 243.6), (New-MAll 71.24 243.6), (New-MAll 71.24 243.6), (New-MAll $nan $nan))
    if (-not $with) { foreach ($m in $a) { $m.Remove('AllRms'); $m.Remove('AllP999') } }
    $a[4].AllSkip = $true
    $b = New-M 0 0 0 0 0 0 0 2 -Bad
    [void]$lvAl.Items.Add((New-AlignRow '0.0' $a[0] '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '0.1' $a[1] '' '-' -1))
    [void]$lvAl.Items.Add((New-AlignRow '1.0' $a[2] '' '-' -1 -Prot)); [void]$lvAl.Items.Add((New-AlignRow '1.1' $a[3] '' '-' -1 -NoSig))
    [void]$lvAl.Items.Add((New-AlignRow '2.0' $a[4] '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '2.1' $a[5] '' '-' -1))
    [void]$lvAl.Items.Add((New-AlignRow '3.0' $b '' '-' -1)); [void]$lvAl.Items.Add((New-AlignRow '3.1' $b '' '-' -1 -Prot))
}
function Get-RowsL { return (@(@($lvAl.Items) | ForEach-Object { $i = $_; ((0..9 | ForEach-Object { "$($i.SubItems[$_].Text)/$($i.SubItems[$_].BackColor.ToArgb())/$($i.SubItems[$_].ForeColor.ToArgb())" }) -join '|') + "|$($i.Tag.State)|$($i.Tag.Score)" }) -join "`n") }
Set-MeasureView
Add-RowsL $false; $l0 = Get-RowsL; $xl0 = Get-AlignTableExport
$e0 = @(@($lvAl.Items) | Where-Object { $_.SubItems.Count -ne 12 -or [string]$_.SubItems[10].Text -cne '' -or [string]$_.SubItems[11].Text -cne '' }).Count
Add-RowsL $true; $l1 = Get-RowsL; $xl1 = Get-AlignTableExport
$scr = (@(@($lvAl.Items) | ForEach-Object { "$($_.SubItems[10].Text)/$($_.SubItems[11].Text)" }) -join ' ')
$colL = @(@($lvAl.Items) | Where-Object { $_.SubItems.Count -ne 12 -or $_.SubItems[10].BackColor.ToArgb() -ne $_.SubItems[9].BackColor.ToArgb() -or $_.SubItems[11].BackColor.ToArgb() -ne $_.SubItems[9].BackColor.ToArgb() }).Count
$nsL = New-MAll 71.24 243.6; $nsL.NoSignal = $true; $nsT = ((New-AlignRow '4.0' $nsL '' '-' -1).SubItems[10].Text + '/' + (@(Get-AllDevCells $nsL $false) -join '/'))   # sans signal au controle d une ecriture : ligne sans -NoSig
Chk 'L1' ($nsT -ceq '//' -and $scr -ceq '71/244 1181/2345 / / / / / /' -and $colL -eq 0 -and $e0 -eq 0) "ecran, fr-FR : « $scr » (piste, piste a forte dispersion, protegee, sans signal, zones decalees, non mesuree, illisible, protegee illisible) ; cases colorees : $colL ; metriques sans la mesure : $e0 case(s) remplie(s)"
$p0 = (@($xl0.Rows | ForEach-Object { @($_)[0..11] -join ';' }) -join "`n"); $p1 = (@($xl1.Rows | ForEach-Object { @($_)[0..11] -join ';' }) -join "`n")
$hd0 = (@($xl0.Head | Where-Object { $_[0] -ne 'Export' } | ForEach-Object { $_ -join '=' }) -join "`n"); $hd1 = (@($xl1.Head | Where-Object { $_[0] -ne 'Export' } | ForEach-Object { $_ -join '=' }) -join "`n")
Chk 'L2' ($l0 -ceq $l1 -and $p0 -ceq $p1 -and $hd0 -ceq $hd1 -and @($xl1.Cols).Count -eq 14 -and (@($xl1.Cols)[0..11] -join ';') -ceq 'Piste;État;Erreurs/tour;Trous/tour;Stabilité;Jitter ns;Score;vs réf;Asym.;Écart 3T;Écart 4T;Cellule ns') "dix premieres cases (texte, couleurs, icones), douze premiers champs de l export et en-tete : les memes avec et sans la mesure"
# L3 : fichier ecrit puis relu, en fr-FR (« ; », virgule) et en en-US (« , », point) ; meme texte tabule
$okL = @()
foreach ($cu in @(@('fr-FR', ';', '71,2 244', '1180,6 2345'), @('en-US', ',', '71.2 244', '1180.6 2345'))) {
    Set-TestCulture $cu[0]
    if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Force }
    $nl = Export-AlignTable $out
    $fl = @([System.IO.File]::ReadAllLines($out, [System.Text.Encoding]::UTF8))
    $i = [array]::IndexOf(@($fl | ForEach-Object { $_.StartsWith('Piste' + $cu[1]) }), $true)
    $rd = @($fl[$i..($fl.Count - 1)] | ConvertFrom-Csv -Delimiter $cu[1])
    $got = @($rd | ForEach-Object { "$($_.'Écart tous intervalles ns') $($_.'Écart 1/1000 ns')" })
    $okL += [bool]($nl -eq 8 -and $rd.Count -eq 8 -and $got[0] -ceq $cu[2] -and $got[1] -ceq $cu[3] -and @($got[2..7] | Where-Object { $_ -cne ' ' }).Count -eq 0 -and [string]$rd[0].'Cellule ns' -ceq '2000')
    Remove-Item -LiteralPath $out -Force
}
Set-TestCulture 'fr-FR'
$lt = Get-Lines (ConvertTo-AlignTableText $xl1 "`t")
Chk 'L3' ($okL.Count -eq 2 -and $okL -notcontains $false -and $lt[13].EndsWith("`t2000`t71,2`t244") -and $lt[15].EndsWith("`t2000`t`t")) "fichier relu : fr-FR $($okL[0]), en-US $($okL[1]) ; texte tabule : « $($lt[13]) »"
# L4 : colonnes de 530 (les deux dernieres de la liste) ; en-tetes traduits (I18n de 010 a 019)
$iL = $s530.IndexOf("@((T 'Cell ns'),56),@((T 'Tous ns'),56),@((T '1/1000 ns'),56))) {", [System.StringComparison]::Ordinal)
$noL = @('Tous ns', '1/1000 ns', 'Écart tous intervalles ns', 'Écart 1/1000 ns' | Where-Object { -not $keys.Contains($_) })
Chk 'L4' ($iL -ge 0 -and $noL.Count -eq 0) "colonnes en fin de liste dans 530 : $($iL -ge 0) ; en-tetes sans traduction : $($noL.Count)"
$lvAl.Items.Clear()

$lvAl.Dispose(); $bold.Dispose()
$nk = if ($script:Fail) { ' ; non conformes : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-1210-export : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
