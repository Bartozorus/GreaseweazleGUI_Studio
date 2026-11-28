param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.12 (interface, lot B) : Bibliotheque, liste des jeux en quatre affichages (040, 130, 510, 600).
# Page construite par les instructions reelles de 510 ; fonctions reelles de 100, 130, 135, 136, 195 et 210 ; bibliotheque
# factice ecrite par le test (noms inventes, a la facon TOSEC et SPS) ; candidats fournis comme le fait l index.
#  G1  regroupement : un jeu par titre (variantes, langues et disquettes ensemble ; dossier de publication au nom du jeu),
#      ordre des titres, archive ZIP, document rattache a son jeu, jeu sans image de disquette.
#  G2  colonnes d un jeu : disquettes (plus grand jeu de disquettes, « Disk 1 of 3 » seul compris), formats, langues, etat
#      du meilleur fichier ; disquettes manquantes apres la lecture du dossier.
#  G3  filtres : langue, copies modifiees, format ; compteur ; « Originaux seulement » sans liste de reference (bloc INFO
#      lu en differe : fiche masquee puis rangee dans son jeu) et avec une liste (identification reelle par CRC-32),
#      archives ZIP examinees dans la limite fixee.
#  G4  analyse par tranches : memes jeux, meme ordre et memes compteurs qu en une fois ; le jeu choisi le reste quand
#      des jeux arrivent ; -Keep garde le jeu et le fichier choisis apres un filtre.
#  G5  affichages : vue, liste d images et largeur de colonne de chaque affichage, liste ou arborescence visible, filtres
#      inactifs dans « Dossiers », code inconnu, recherche saisie depuis « Dossiers ».
#  G6  mise en place de la page (Update-LibLayout) a cinq tailles, bandeau replie et deplie : tout dans la page, rien
#      ne se recouvre, panneau de 304 a 560 px, liste des fichiers visible seulement avec un jeu choisi.
#  G7  liste virtuelle et panneau : lignes rendues a la demande, jeu choisi par la liste, fichiers du jeu dans l ordre,
#      fichier choisi par defaut (le meilleur etat), cible de l ecriture, ligne des disquettes manquantes a la suite de
#      son jeu, tri de la liste des fichiers sans effet sur la liste des jeux.
#  G8  vignettes : face avant de la boite choisie, chargee dans les trois listes d images, place reprise a la moins
#      recemment affichee au-dela de la limite, image fixe par initiale (titre a article, chiffre, document).
#  G9  frappe d une lettre dans la liste (Find-LibGameIndex).
#  G10 statique : aucun ancrage dans la page (510), tour de minuteur (600 : vignettes, noms, lectures, rien pendant une
#      operation), affichage enregistre et relu (120), recherche vide limitee aux images (130).
# Aucun gw, aucune fenetre affichee, aucun bloc C# compile (l index rapide n est pas utilise).
# Non couvert ici : l index rapide et sa recherche, le rendu a l ecran (controle hors depot, image par image), le temps
# d analyse d une grande bibliotheque (mesure hors depot).
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
Import-TestWinForms
[void][System.Reflection.Assembly]::LoadWithPartialName('System.IO.Compression')
[void][System.Reflection.Assembly]::LoadWithPartialName('System.IO.Compression.FileSystem')
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Get-BjMod([string]$px) { return @(Get-ChildItem -LiteralPath $mods -Filter "$px-*.ps1" -File)[0].FullName }
function Get-BjStatements([string]$px) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile((Get-BjMod $px), [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans le module $px : $(@($er)[0].Message)" }
    return @($a.EndBlock.Statements | ForEach-Object { [string]$_.Extent.Text })
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
. (Get-BjMod '040')
foreach ($px in '100', '130', '135', '136', '195', '210') { . (Get-BjMod $px) }
# Ce que le test remplace : journal, reglage de la liste de reference
$script:BjLog = New-Object System.Collections.Generic.List[string]
function Append-Log($text, $raw) { $script:BjLog.Add([string]$text) }
$script:BjDat = ''
function Get-Setting([string]$k) { if ($k -eq 'libDat') { return $script:BjDat }; return '' }
# Instructions reelles : extensions (020), theme et taille de conception des pages (500), page Bibliotheque (510)
$st020 = Get-BjStatements '020'; $st500 = Get-BjStatements '500'; $st510 = Get-BjStatements '510'
$pick = @($st020 | Where-Object { $_ -match '^\$script:(ImgExt|DocExt) = ' })
$pick += @($st500 | Where-Object { $_ -match '^\$script:(Theme|PageW|PageH) = ' })
$i510 = -1
for ($i = 0; $i -lt $st510.Count; $i++) { if ($st510[$i] -match '^\$tabL = New-TabPage ') { $i510 = $i; break } }
if ($pick.Count -ne 5 -or $i510 -lt 0) { throw "instructions introuvables : $($pick.Count) sur 5, page $i510" }
$page510 = @($st510[$i510..($st510.Count - 1)])
$gen = Join-Path $here 'gen-bibliotheque-jeux.ps1'
[System.IO.File]::WriteAllText($gen, ((@($pick) + @($page510)) -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
$form = New-Object System.Windows.Forms.Form
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$tip = New-Object System.Windows.Forms.ToolTip
$bold = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold)
$tabs = New-Object System.Windows.Forms.TabControl
$script:CueText = @{}; $script:CueOk = $false
. $gen
$script:TempDir = Join-Path $here 'tmp'
$script:IndexDir = Join-Path $here 'index'
foreach ($d in $script:TempDir, $script:IndexDir) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force } }
# Page dans un controle d onglets, dans un panneau jamais affiche : poignees creees
$hostP = New-Object System.Windows.Forms.Panel
$hostP.Font = $form.Font; $hostP.Size = New-Object System.Drawing.Size(1000, 600)
$tabs.Size = New-Object System.Drawing.Size(900, 420)
$tabs.TabPages.Add($tabL)
$hostP.Controls.Add($tabs)
$hostP.CreateControl()
function Set-BjPage([int]$w, [int]$h) {
    # Page mise a une taille donnee (zone de page du controle d onglets)
    foreach ($pass in 1, 2) { $dr = $tabs.DisplayRectangle; $tabs.Size = New-Object System.Drawing.Size(($w + $tabs.Width - $dr.Width), ($h + $tabs.Height - $dr.Height)) }
    Update-LibLayout
}

# --- Bibliotheque factice ------------------------------------------------------------------------------------------
$bib = Join-Path $here 'bib'
if (Test-Path -LiteralPath $bib) { Remove-Item -LiteralPath $bib -Recurse -Force }
function New-BjFile([string]$rel, [int]$size = 1500, [int]$seed = 0) {
    $p = Join-Path $bib $rel
    $d = Split-Path -Parent $p
    if (-not (Test-Path -LiteralPath $d)) { [void](New-Item -ItemType Directory -Path $d -Force) }
    $b = New-Object 'byte[]' $size
    for ($i = 0; $i -lt $size; $i += 53) { $b[$i] = [byte](($i + $rel.Length + $seed) % 251) }
    [System.IO.File]::WriteAllBytes($p, $b)
}
function New-BjZip([string]$rel, [string]$entry) {
    $p = Join-Path $bib $rel
    $z = [System.IO.Compression.ZipFile]::Open($p, [System.IO.Compression.ZipArchiveMode]::Create)
    try { $e = $z.CreateEntry($entry); $s = $e.Open(); try { $b = New-Object 'byte[]' 2000; $s.Write($b, 0, $b.Length) } finally { $s.Dispose() } } finally { $z.Dispose() }
}
function New-BjPicture([string]$rel, [int]$r, [int]$g, [int]$b) {
    $p = Join-Path $bib $rel
    $d = Split-Path -Parent $p
    if (-not (Test-Path -LiteralPath $d)) { [void](New-Item -ItemType Directory -Path $d -Force) }
    $bmp = New-Object System.Drawing.Bitmap(60, 80)
    $gr = [System.Drawing.Graphics]::FromImage($bmp)
    try { $gr.Clear([System.Drawing.Color]::FromArgb($r, $g, $b)) } finally { $gr.Dispose() }
    try { $bmp.Save($p, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $bmp.Dispose() }
}
$J = 'Jeux'
foreach ($n in 1..3) { New-BjFile "$J\Quete du Dragon, La (1992)(Atelier Nord)(fr)(Disk $n of 3).adf" }
foreach ($n in 1..3) { New-BjFile "$J\Quete du Dragon, La (1992)(Atelier Nord)(en)(Disk $n of 3)[cr ABC].adf" }
New-BjFile "$J\Quete du Dragon, La (1992)(Atelier Nord)(fr)(notice).pdf" 600
New-BjFile "$J\Atelier de dessin (1990)(Plume)(fr).adf"
New-BjFile "$J\Course 3000 (1993)(Piston)(en)[!].adf"
New-BjFile "$J\Echecs Maitre (1990)(Tour Noire)(fr)[m].scp"
New-BjFile "$J\Expedition polaire (1992)(Banquise)(fr)(Disk 1 of 3).adf"
New-BjFile "$J\Expedition polaire (1992)(Banquise)(fr)(Disk 3 of 3).adf"
foreach ($n in 1..2) { New-BjFile "$J\Grand Prix 2 (1994)(Piston)(fr-en-de)(Disk $n of 2).adf" }
New-BjFile "$J\Tennis Pro (1989)(Filet)(en)[b].adf"
New-BjFile "$J\Zone interdite (1993)(Ombre)(fr)[cr XYZ].adf"
New-BjFile "$J\1943 Escadrille (1988)(Ombre)(en).adf"
New-BjZip "$J\Tour de garde (1990)(Tour Noire)(fr).zip" 'Tour de garde (1990)(Tour Noire)(fr).adf'
New-BjFile "$J\Lisez-moi.txt" 300
$O = 'Originaux'
New-BjFile "$O\Jardin secret (1991)(Lagon)[0123]\JardinSecret_Disk1.ipf" 1500 1
New-BjFile "$O\Jardin secret (1991)(Lagon)[0123]\JardinSecret_Disk2.ipf" 1500 2
New-BjPicture "$O\Jardin secret (1991)(Lagon)[0123]\Box_back.png" 90 90 90
New-BjPicture "$O\Jardin secret (1991)(Lagon)[0123]\Box_front_left.png" 40 40 160
New-BjPicture "$O\Jardin secret (1991)(Lagon)[0123]\Box_front.png" 46 120 86
New-BjFile "$O\Operation Corail (1992)(Lagon)[0456]\OperationCorail.ipf" 1700 3
New-BjPicture "$O\Operation Corail (1992)(Lagon)[0456]\Box_front.png" 196 96 60
New-BjPicture "media\Course 3000\boxFront.png" 170 60 120
New-BjPicture "media\Atelier de dessin\boxFront.png" 60 90 170
$txtLibRoot.Text = $bib

function Get-BjCand([bool]$imgOnly) {
    # Candidats comme les rend l index : chemin relatif, taille, nature ; ordre des chemins, sans casse
    $rootT = $bib.TrimEnd('\')
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($f in @(Get-ChildItem -LiteralPath $bib -Recurse -File)) {
        $k = Get-FileKind $f.Name
        if ($imgOnly -and $k -ne 'image' -and $k -ne 'zip') { continue }
        $list.Add([pscustomobject]@{ Rel = $f.FullName.Substring($rootT.Length + 1); Size = [long]$f.Length; Kind = $k })
    }
    $arr = $list.ToArray()
    [string[]]$keys = @($arr | ForEach-Object { $_.Rel })
    [Array]::Sort([Array]$keys, [Array]$arr, [System.Collections.IComparer][System.StringComparer]::OrdinalIgnoreCase)
    return ,$arr
}
function Complete-BjScan { while (Step-LibScan 1000) { }; Update-LibGameList; Update-LibScanLangs; Update-LibCountText }
function Invoke-BjWork { $n = 0; while ($script:LibWork.Count -gt 0 -and $n -lt 2000) { Step-LibWork 1000; $n++ } }
function Invoke-BjSearch([string]$filter, [bool]$imgOnly) {
    # Recherche : candidats, regle des mots reelle, liste reelle ; analyse des noms menee a son terme
    $cand = Get-BjCand ($imgOnly -or -not $filter)
    [string[]]$rels = @($cand | ForEach-Object { [string]$_.Rel })
    Set-LibResults $bib $cand (Select-LibMatches $rels $filter $false)
    Complete-BjScan
}
function Get-BjTitles { return (@($script:LibGames | ForEach-Object { $_.Title }) -join ' | ') }
function Get-BjGame([string]$title) { foreach ($g in $script:LibGames) { if ($g.Title -ceq $title) { return $g } }; return $null }
function Get-BjSum([string]$title) { $g = Get-BjGame $title; if (-not $g) { return $null }; return (Get-LibGameSummary $g) }

'--- G1. regroupement par jeu'
Set-LibView 'details'
Invoke-BjSearch '' $true
$t1 = Get-BjTitles
$want1 = '1943 Escadrille | Atelier de dessin | Course 3000 | Echecs Maitre | Expedition polaire | Grand Prix 2 | Jardin secret | Operation Corail | Quete du Dragon, La | Tennis Pro | Tour de garde | Zone interdite'
$gq = Get-BjGame 'Quete du Dragon, La'; $gj = Get-BjGame 'Jardin secret'
$nq = if ($gq) { $gq.Recs.Count } else { -1 }; $nj = if ($gj) { $gj.Recs.Count } else { -1 }
Chk 'G1a' ($t1 -ceq $want1 -and $script:LibGames.Length -eq 12 -and $lvGames.VirtualListSize -eq 12 -and $nq -eq 6 -and $nj -eq 2 -and $script:LibScan.Shown -eq 20 -and $script:LibScan.Hidden -eq 0) "recherche vide (images et archives) : $($script:LibGames.Length) jeux pour $($script:LibScan.Shown) fichiers, dans l ordre des titres ($t1) ; « Quete du Dragon, La » reunit ses deux variantes de trois disquettes ($nq fichiers) ; « Jardin secret », nomme par son dossier de publication, ses deux disquettes ($nj)"
Invoke-BjSearch 'quete' $false
$gq2 = Get-BjGame 'Quete du Dragon, La'
$docs = if ($gq2) { @($gq2.Recs | Where-Object { $_.Kind -eq 'doc' }).Count } else { -1 }
Chk 'G1b' ($script:LibGames.Length -eq 1 -and $gq2 -and $gq2.Recs.Count -eq 7 -and $docs -eq 1 -and (Get-LibGameSummary $gq2).Images -eq 6) "recherche « quete » avec les documents : un jeu, $($gq2.Recs.Count) fichiers dont $docs document (la notice rejoint son jeu), $((Get-LibGameSummary $gq2).Images) images de disquette"
Invoke-BjSearch 'lisez' $false
$gl = if ($script:LibGames.Length -eq 1) { $script:LibGames[0] } else { $null }
$sl = if ($gl) { Get-LibGameSummary $gl } else { $null }
Chk 'G1c' ($gl -and $sl.Images -eq 0 -and $sl.Disks -ceq '' -and $sl.Fmt -ceq 'TXT' -and (Get-LibTileIndex $gl $sl) -eq 27) "document seul : un jeu sans image de disquette (colonne « Disquettes » vide, format $($sl.Fmt), image fixe du document)"

'--- G2. colonnes d un jeu'
Invoke-BjSearch '' $true
$sq = Get-BjSum 'Quete du Dragon, La'; $sg = Get-BjSum 'Grand Prix 2'; $sc3 = Get-BjSum 'Course 3000'; $st = Get-BjSum 'Tennis Pro'; $se = Get-BjSum 'Echecs Maitre'
$sz = Get-BjSum 'Zone interdite'; $stg = Get-BjSum 'Tour de garde'; $sx = Get-BjSum 'Expedition polaire'
Chk 'G2a' ($sq.Disks -ceq '3' -and $sq.Fmt -ceq 'ADF' -and $sq.Langs -ceq 'en, fr' -and $sq.State -ceq '' -and $sq.Best.Info.Langs -ceq 'fr' -and $sg.Disks -ceq '2' -and $sg.Langs -ceq 'de, en, fr' -and $stg.Fmt -ceq 'ZIP' -and $stg.Disks -ceq '1') "« Quete du Dragon, La » : $($sq.Disks) disquettes, $($sq.Fmt), langues $($sq.Langs), etat « $($sq.State) » (celui de la variante sans mention, en $($sq.Best.Info.Langs), pas de la copie [cr]) ; « Grand Prix 2 » : $($sg.Disks) disquettes, $($sg.Langs) ; archive seule : $($stg.Fmt), $($stg.Disks) disquette"
Chk 'G2b' ($sc3.State -ceq '[!]' -and $sc3.Icon -ceq 'h0' -and $st.State -ceq '[b]' -and $st.Icon -ceq 'h2' -and $se.State -ceq '[m]' -and $se.Icon -ceq 'h1' -and $se.Fmt -ceq 'SCP' -and $sz.State -ceq '[cr XYZ]' -and $sz.Icon -ceq 'h1') "etat du meilleur fichier : image verifiee « $($sc3.State) », image defectueuse « $($st.State) », copie modifiee « $($se.State) » et « $($sz.State) » quand le jeu n a rien d autre"
$rk = @(@{ Icon = 'h0'; Dat = 'ok'; Ipf = 'sps' }, @{ Icon = 'h0'; Dat = 'ok'; Ipf = '' }, @{ Icon = 'sps'; Dat = ''; Ipf = 'sps' }, @{ Icon = 'h0'; Dat = ''; Ipf = '' }, @{ Icon = 'user'; Dat = ''; Ipf = 'user' },
        @{ Icon = ''; Dat = ''; Ipf = '' }, @{ Icon = 'hq'; Dat = ''; Ipf = 'none' }, @{ Icon = 'h1'; Dat = 'mod'; Ipf = '' }, @{ Icon = 'h2'; Dat = ''; Ipf = 'crc' })
$ranks = (@($rk | ForEach-Object { Get-LibStateRank $_ }) -join ',')
Chk 'G2c' ($ranks -ceq '0,1,2,3,4,5,6,7,8') "rang des etats, du meilleur au pire : officiel de structure SPS, officiel, structure SPS, verifie [!], IPF utilisateur, sans mention, bloc INFO illisible, copie modifiee, image defectueuse ($ranks)"
$gx = Get-BjGame 'Expedition polaire'
$before = "$($sx.Disks)/$($sx.State)/$($sx.NeedSet)"
Request-LibGameWork $gx
$asked = @($script:LibWork.ToArray() | ForEach-Object { $_.T }) -join ','
Invoke-BjWork
$sx2 = Get-LibGameSummary $gx
Chk 'G2d' ($before -ceq '3//True' -and $asked -match 'set' -and $sx2.State -ceq 'manque 2' -and $sx2.Color.ToArgb() -eq $script:Theme.WarnInk.ToArgb() -and -not $sx2.NeedSet) "« Expedition polaire » (disquettes 1 et 3 sur 3) : $($sx.Disks) disquettes annoncees, dossier pas encore lu ; lecture demandee ($asked), puis etat « $($sx2.State) » en couleur d avertissement"

'--- G3. filtres'
$chkLibHideMod.Checked = $true
Complete-BjScan
$t3 = Get-BjTitles; $q3 = Get-BjGame 'Quete du Dragon, La'
$c3 = "$($script:LibScan.Shown)/$($script:LibScan.Hidden)"
Chk 'G3a' ($script:LibGames.Length -eq 10 -and $t3 -notmatch 'Zone interdite|Echecs Maitre' -and $q3.Recs.Count -eq 3 -and $c3 -ceq '15/5' -and $lblLibCount.Text -ceq '10 jeu(x), 15 fichier(s) affiché(s), 5 masqué(s)') "« Masquer les copies modifiées » : $($script:LibGames.Length) jeux (les jeux qui n ont que des copies modifiees disparaissent), « Quete du Dragon, La » garde ses $($q3.Recs.Count) originaux ; compteur « $($lblLibCount.Text) »"
$chkLibHideMod.Checked = $false
Complete-BjScan
$langs = (@($cmbLibLang.Items | ForEach-Object { [string]$_ }) -join ',')
$cmbLibLang.SelectedIndex = $cmbLibLang.Items.IndexOf('de')
Complete-BjScan
$tDe = Get-BjTitles
$cmbLibLang.SelectedIndex = 0
Complete-BjScan
Chk 'G3b' ($langs -ceq 'Toutes les langues,de,en,fr' -and $tDe -ceq 'Grand Prix 2' -and $script:LibGames.Length -eq 12) "liste « Langue » : $langs ; « de » : $tDe ; « Toutes les langues » : $($script:LibGames.Length) jeux"
$fmts = (@($cmbLibFmt.Items | ForEach-Object { [string]$_ }) -join ',')
$cmbLibFmt.SelectedIndex = $cmbLibFmt.Items.IndexOf('IPF')
Complete-BjScan
$tIpf = Get-BjTitles; $cIpf = $lblLibCount.Text
$cmbLibFmt.SelectedIndex = 0
Complete-BjScan
Chk 'G3c' ($fmts -ceq 'Tous les formats,ADF,IPF,SCP,ZIP' -and $tIpf -ceq 'Jardin secret | Operation Corail' -and $cIpf -ceq '2 jeu(x), 3 fichier(s) affiché(s), 17 masqué(s)') "liste « Format » : $fmts ; « IPF » : $tIpf, compteur « $cIpf »"
# « Originaux seulement » sans liste de reference : IPF de structure SPS, bloc INFO lu en differe
$kJ1 = Get-LibIpfKey (Get-BjGame 'Jardin secret').Recs[0]
$script:LibIpfCache = @{}; $script:LibIpfCache[$kJ1] = @{ Kind = 'sps'; DiskNumber = 1 }
$chkLibOrig.Checked = $true
Complete-BjScan
$o1 = "$(Get-BjTitles) ; $($script:LibScan.Shown) affiche, $($script:LibScan.Pending) en attente, $($script:LibWork.Count) lecture(s)"
$ok1 = ((Get-BjTitles) -ceq 'Jardin secret' -and $script:LibScan.Shown -eq 1 -and $script:LibScan.Pending -eq 2 -and $script:LibWork.Count -eq 2 -and @($script:LibWork.ToArray() | Where-Object { $_.T -ne 'ipf' }).Count -eq 0)
# Les deux blocs INFO restants sont « lus » : l un de structure SPS, l autre non (le vrai lecteur trouverait ces faux
# fichiers illisibles) ; les fiches sont remises comme resolues, comme le fait Step-LibWork
foreach ($w in @($script:LibWork.ToArray())) {
    $k = Get-LibIpfKey $w.Rec
    $script:LibIpfCache[$k] = @{ Kind = $(if ($w.Rec.Name -match 'Corail') { 'user' } else { 'sps' }); DiskNumber = 0 }
    $script:LibResolved.Add($w.Rec)
}
$script:LibWork.Clear()
Update-LibPending -Force
$o2 = "$(Get-BjTitles) ; $($script:LibScan.Shown) affiches, $($script:LibScan.Pending) en attente, $($script:LibScan.Hidden) masques"
$ok2 = ((Get-BjTitles) -ceq 'Jardin secret' -and (Get-BjGame 'Jardin secret').Recs.Count -eq 2 -and $script:LibScan.Shown -eq 2 -and $script:LibScan.Pending -eq 0 -and $script:LibScan.Hidden -eq 18 -and $lvGames.VirtualListSize -eq 1)
Chk 'G3d' ($ok1 -and $ok2) "« Originaux seulement » sans liste de reference : d abord $o1 (seuls les IPF attendent leur bloc INFO) ; blocs lus : $o2 (l IPF de structure SPS rejoint son jeu, l IPF utilisateur reste masque)"
# Avec une liste de reference : identification reelle (CRC-32 du fichier), archives ZIP dans la limite fixee
$chkLibOrig.Checked = $false
$fJ1 = Join-Path $bib "$O\Jardin secret (1991)(Lagon)[0123]\JardinSecret_Disk1.ipf"
$crc = Get-LibFileCrc32 $fJ1
$dat = Join-Path $here 'reference.dat'
$datText = "clrmamepro (`n`tname `"Liste d essai`"`n`tversion 1`n)`n`ngame (`n`tname `"Jardin secret`"`n`trom ( name JardinSecret_Disk1.ipf size 1500 crc $crc )`n)`n"
[System.IO.File]::WriteAllText($dat, $datText, (New-Object System.Text.UTF8Encoding($false)))
$script:BjDat = $dat
$script:LibDat = $null; $script:LibDatState = @{}; $script:LibDatZip = @{}; $script:LibIpfCache = @{}
$datOk = [bool](Get-LibDat)
$script:LibWorkMax = 0
$chkLibOrig.Checked = $true
Complete-BjScan
$d1 = "$($script:LibGames.Length) jeu, $($script:LibScan.Pending) en attente, $($script:LibWork.Count) lecture(s), $($script:LibZipSkipped) archive laissee"
$okD1 = ($datOk -and $script:LibGames.Length -eq 0 -and $script:LibScan.Pending -ge 1 -and $script:LibZipSkipped -eq 1 -and @($script:LibWork.ToArray() | Where-Object { $_.T -ne 'dat' }).Count -eq 0 -and $lblLibCount.Text -match '1 archive\(s\) ZIP non examinée\(s\)')
Invoke-BjWork
$d2 = "$(Get-BjTitles) ($(if (Get-BjGame 'Jardin secret') { (Get-BjGame 'Jardin secret').Recs.Count } else { 0 }) fichier), $($script:LibScan.Pending) en attente"
$sJ = Get-BjSum 'Jardin secret'
$okD2 = ((Get-BjTitles) -ceq 'Jardin secret' -and (Get-BjGame 'Jardin secret').Recs.Count -eq 1 -and $script:LibScan.Pending -eq 0 -and $sJ.State -match '^officiel' -and $sJ.Icon -ceq 'h0')
Chk 'G3e' ($okD1 -and $okD2) "« Originaux seulement » avec une liste de reference (CRC-32 $crc) : d abord $d1 ; lectures faites : $d2, etat « $($sJ.State) »"
$chkLibOrig.Checked = $false
$script:LibWorkMax = 2000; $script:BjDat = ''; $script:LibDat = $null; $script:LibDatState = @{}; $script:LibDatZip = @{}; $script:LibIpfCache = @{}
Complete-BjScan

'--- G4. analyse par tranches'
Invoke-BjSearch '' $true
$one = "$(Get-BjTitles) # $($script:LibScan.Shown)/$($script:LibScan.Hidden) # $(@($script:LibGames | ForEach-Object { $_.Recs.Count }) -join ',')"
# Meme liste, analysee par tranches de 32 fiches (budget nul), fiches en cache videes : jeux visibles des la premiere
$script:LibRecCache = @{}
$cand = Get-BjCand $true
[string[]]$rels = @($cand | ForEach-Object { [string]$_.Rel })
# Assez de fiches pour plusieurs tranches : la liste est fournie trois fois sous trois racines relatives
$big = New-Object System.Collections.Generic.List[object]
foreach ($pre in '', 'b\', 'c\') { foreach ($e in $cand) { $big.Add([pscustomobject]@{ Rel = ($pre + $e.Rel); Size = $e.Size; Kind = $e.Kind }) } }
[string[]]$bigRels = @($big | ForEach-Object { [string]$_.Rel })
$script:LibRoot = ''
Stop-LibWork
$script:LibCand = $big.ToArray(); $script:LibAll = $bigRels
$script:LibRoot = $bib.TrimEnd('\'); $script:LibRootLeaf = 'bib'
Clear-LibGames
$script:LibFilter = @{ Lang = ''; HideMod = $false; Orig = $false; DatOn = $false }
$script:LibScan = New-LibScan $script:LibCand $bigRels
$slices = 0; $firstGames = -1; $kept = $true; $pickG = $null
while ($true) {
    $more = Step-LibScan 0
    $slices++
    Update-LibGameList
    if ($slices -eq 1) {
        $firstGames = $script:LibGames.Length
        $pickG = $script:LibGames[$script:LibGames.Length - 1]
        $lvGames.SelectedIndices.Clear(); [void]$lvGames.SelectedIndices.Add($script:LibGames.Length - 1)
    } elseif ($pickG) {
        $ix = [Array]::IndexOf($script:LibGames, $pickG)
        if (-not [object]::ReferenceEquals($script:LibGameCur, $pickG) -or $lvGames.SelectedIndices.Count -ne 1 -or [int]$lvGames.SelectedIndices[0] -ne $ix) { $kept = $false }
    }
    if (-not $more) { break }
}
$names = (@($script:LibScan.Ents | ForEach-Object { ([string]$_.Rel) -replace '^.*\\', '' }) -join '|')
$sorted = [string[]]@($script:LibScan.Ents | ForEach-Object { ([string]$_.Rel) -replace '^.*\\', '' })
$inOrder = $true
for ($i = 1; $i -lt $sorted.Length; $i++) { if ([string]::Compare($sorted[$i - 1], $sorted[$i], [System.StringComparison]::OrdinalIgnoreCase) -gt 0) { $inOrder = $false } }
$tSl = Get-BjTitles
Chk 'G4a' ($slices -ge 2 -and $firstGames -ge 1 -and $firstGames -lt 12 -and $script:LibGames.Length -eq 12 -and $tSl -ceq $want1 -and $script:LibScan.Shown -eq 60 -and $inOrder -and [object]::ReferenceEquals($script:LibCand[0], $big[0])) "60 fichiers en $slices tranches : $firstGames jeux apres la premiere, 12 a la fin, memes titres dans le meme ordre qu en une fois ; candidats analyses dans l ordre des noms de fichier, liste des candidats laissee dans son ordre"
Chk 'G4b' ($kept -and $pickG -and $script:LibGameCur.Title -ceq $pickG.Title) "le jeu choisi apres la premiere tranche (« $($pickG.Title) ») reste choisi a chaque rafraichissement, a son nouveau rang"
Invoke-BjSearch '' $true
$again = "$(Get-BjTitles) # $($script:LibScan.Shown)/$($script:LibScan.Hidden) # $(@($script:LibGames | ForEach-Object { $_.Recs.Count }) -join ',')"
$iq = [Array]::IndexOf($script:LibGames, (Get-BjGame 'Quete du Dragon, La'))
$lvGames.SelectedIndices.Clear(); [void]$lvGames.SelectedIndices.Add($iq)
$fileSel = $null
foreach ($it in $lvLib.Items) { if ($it.Tag.Name -match 'Disk 2 of 3\)\.adf$') { $fileSel = $it } }
if ($fileSel) { $lvLib.SelectedItems.Clear(); $fileSel.Selected = $true }
$chkLibHideMod.Checked = $true
Complete-BjScan
$keptG = if ($script:LibGameCur) { $script:LibGameCur.Title } else { '' }
$keptF = if ($lvLib.SelectedItems.Count -eq 1) { [string]$lvLib.SelectedItems[0].Tag.Name } else { '' }
$selIx = if ($lvGames.SelectedIndices.Count -eq 1) { [int]$lvGames.SelectedIndices[0] } else { -1 }
$selOk = ($selIx -ge 0 -and $selIx -eq [Array]::IndexOf($script:LibGames, (Get-BjGame 'Quete du Dragon, La')) -and $script:LibGames.Length -eq 10)
$chkLibHideMod.Checked = $false
Complete-BjScan
Chk 'G4c' ($one -ceq $again -and $keptG -ceq 'Quete du Dragon, La' -and $keptF -match 'Disk 2 of 3\)\.adf$' -and $selOk -and $lvLib.Items.Count -eq 6) "meme resultat a chaque recherche ; apres un filtre, le jeu choisi (« $keptG ») et son fichier choisi ($keptF) le restent ; filtre retire : ses $($lvLib.Items.Count) fichiers reviennent"

'--- G5. affichages'
$rows = @()
foreach ($v in 'large', 'small', 'list', 'details', 'tree') {
    Set-LibView $v
    $rows += ('{0}:{1}/{2}/{3}/{4}{5}/{6}/{7}' -f $v, $lvGames.View, $lvGames.SmallImageList.ImageSize.Width, $(if ($v -eq 'small' -or $v -eq 'list') { $lvGames.Columns[0].Width } else { '-' }), $(if ($lvGames.Visible) { 'L' } else { '-' }), $(if ($treeLib.Visible) { 'A' } else { '-' }), $cmbLibView.SelectedIndex, $(if ($chkLibOrig.Enabled -and $cmbLibFmt.Enabled) { 'f' } else { '-' }))
}
$got5 = $rows -join ' '
$want5 = 'large:LargeIcon/16/-/L-/0/f small:List/24/210/L-/1/f list:List/16/200/L-/2/f details:Details/16/-/L-/3/f tree:Details/16/-/-A/4/-'
Chk 'G5a' ($got5 -ceq $want5 -and $lvGames.LargeImageList.ImageSize.Width -eq 104 -and $lvGames.VirtualMode -and -not $lvGames.MultiSelect -and $cmbLibView.Items.Count -eq 5 -and (@($cmbLibView.Items) -join ',') -ceq 'Grandes icônes,Petites icônes,Liste,Détails,Dossiers') "chaque affichage : vue, taille des petites images, largeur de colonne des listes, liste (L) ou arborescence (A), rang dans « Affichage », filtres actifs (f) : $got5"
Set-LibView 'inconnu'
$unk = $script:LibView
Set-LibView 'list'; Set-LibView 'tree'
$txtLibFilter.Text = ''
Set-LibSearchView
$stay = $script:LibView
$txtLibFilter.Text = 'quete'
$back = "$($script:LibView)/$($script:LibListMode)"
$txtLibFilter.Text = ''
Chk 'G5b' ($unk -ceq 'large' -and $stay -ceq 'tree' -and $back -ceq 'list/True' -and $script:LibViewGames -ceq 'list') "code inconnu : grandes icones ; « Dossiers » sans recherche : inchange ; recherche saisie depuis « Dossiers » : retour au dernier affichage en liste de jeux ($back)"
Set-LibView 'details'
$script:LibSearchAt = $null

'--- G6. mise en place de la page'
function Get-BjRect($c) {
    # Rectangle d un controle dans la page (les controles du bandeau sont ramenes a la page)
    $r = $c.Bounds
    if ([object]::ReferenceEquals($c.Parent, $pnlLibRoot)) { $r.Offset($pnlLibRoot.Left, $pnlLibRoot.Top) }
    return $r
}
$iq = [Array]::IndexOf($script:LibGames, (Get-BjGame 'Quete du Dragon, La'))
$lvGames.SelectedIndices.Clear(); [void]$lvGames.SelectedIndices.Add($iq)
$bad6 = @(); $n6 = 0; $pws = @()
foreach ($sz in @(@(816, 266), @(816, 300), @(852, 346), @(1772, 484), @(1756, 834))) {
    foreach ($strip in $false, $true) {
        foreach ($v in 'large', 'details', 'tree') {
            Set-LibRootShown $strip
            Set-LibView $v
            Set-BjPage $sz[0] $sz[1]
            $n6++
            $tag = "$($sz[0])x$($sz[1])/$(if ($strip) { 'deplie' } else { 'replie' })/$v"
            $page = New-Object System.Drawing.Rectangle(0, 0, $tabL.ClientSize.Width, $tabL.ClientSize.Height)
            if ($page.Width -ne $sz[0] -or $page.Height -ne $sz[1]) { $bad6 += "$tag : page $($page.Width)x$($page.Height)" }
            $list = if ($v -eq 'tree') { $treeLib } else { $lvGames }
            $vis = @($txtLibFilter, $btnLibFilter, $cmbLibFmt, $cmbLibLang, $btnLibFolder, $chkLibOrig, $chkLibHideMod, $lblLibView, $cmbLibView, $list, $lblLibCount, $lblLibTitle, $btnLibOpen, $btnLibExplore, $btnLibFast, $btnLibSlow)
            if ($txtLibInfo.Visible) { $vis += $txtLibInfo } elseif ($sz[1] -ge 300) { $bad6 += "$tag : texte du panneau masque" }
            if ($strip) { $vis += @($pnlLibRoot, $txtLibRoot, $btnLibRoot, $btnLibRefresh, $btnLibReindex, $btnLibDat, $lblLibDat, $chkLibInDirs, $chkLibImgOnly) }
            if ($v -ne 'tree') { $vis += $lvLib }
            if ($lstLibDocs.Visible) { $vis += $lstLibDocs }
            foreach ($c in $vis) {
                $r = Get-BjRect $c
                if ($r.Width -le 0 -or $r.Height -le 0 -or -not $page.Contains($r)) { $bad6 += "$tag : $($c.Name)$($c.GetType().Name) hors de la page ($($r.X),$($r.Y),$($r.Width),$($r.Height))" }
            }
            # Aucun recouvrement entre les controles de la page (le bandeau contient les siens)
            $flat = @($vis | Where-Object { -not [object]::ReferenceEquals($_.Parent, $pnlLibRoot) })
            for ($a = 0; $a -lt $flat.Count; $a++) {
                for ($b = $a + 1; $b -lt $flat.Count; $b++) {
                    if ($flat[$a].Bounds.IntersectsWith($flat[$b].Bounds)) { $bad6 += "$tag : $($flat[$a].GetType().Name) ($($flat[$a].Bounds)) et $($flat[$b].GetType().Name) ($($flat[$b].Bounds)) se recouvrent" }
                }
            }
            if ($strip) {
                $in = @($txtLibRoot, $btnLibRoot, $btnLibRefresh, $btnLibReindex, $btnLibDat, $lblLibDat, $chkLibInDirs, $chkLibImgOnly)
                for ($a = 0; $a -lt $in.Count; $a++) { for ($b = $a + 1; $b -lt $in.Count; $b++) { if ($in[$a].Bounds.IntersectsWith($in[$b].Bounds)) { $bad6 += "$tag : bandeau, $($in[$a].GetType().Name) et $($in[$b].GetType().Name) se recouvrent" } } }
                foreach ($c in $in) { if ($c.Right -gt $pnlLibRoot.ClientSize.Width -or $c.Bottom -gt $pnlLibRoot.ClientSize.Height) { $bad6 += "$tag : bandeau, $($c.GetType().Name) depasse" } }
            } elseif ($pnlLibRoot.Visible) { $bad6 += "$tag : bandeau visible" }
            $pw = $btnLibSlow.Right - $lblLibTitle.Left
            if ($pw -lt 304 -or $pw -gt 560) { $bad6 += "$tag : panneau de $pw px" }
            if ($sz[0] -eq 852 -and -not $strip -and $v -eq 'large') { $pws += "liste de $($lvGames.Width) px, panneau de $pw px" }
            if ($sz[0] -eq 852 -and $lvGames.Width -lt 519) { $bad6 += "$tag : liste de $($lvGames.Width) px (trois grandes icones demandent 519 px)" }
            if (($v -eq 'tree') -eq [bool]$lvLib.Visible) { $bad6 += "$tag : liste des fichiers du jeu visible = $($lvLib.Visible)" }
            # Page basse : le texte garde deux lignes tant que la liste des fichiers a plus que son en-tete et une ligne
            if ($lvLib.Visible -and $lvLib.Height -gt 46 -and (-not $txtLibInfo.Visible -or $txtLibInfo.Height -lt 34)) { $bad6 += "$tag : texte de $(if ($txtLibInfo.Visible) { $txtLibInfo.Height } else { 0 }) px a cote d une liste des fichiers de $($lvLib.Height) px" }
        }
    }
}
Chk 'G6a' ($bad6.Count -eq 0 -and $n6 -eq 30) "$n6 situations (cinq tailles de page, bandeau replie et deplie, grandes icones, details et dossiers) : tout dans la page, aucun recouvrement, panneau de 304 a 560 px ; a la taille par defaut : $($pws -join ', ')$(if ($bad6.Count) { ' ; DEFAUTS : ' + (($bad6 | Select-Object -First 4) -join ' ; ') })"
Set-LibRootShown $false; Set-LibView 'details'; Set-BjPage 852 346
$jw = $lvGames.Columns[0].Width; $sum = 0; foreach ($c in $lvGames.Columns) { $sum += $c.Width }
$script:LibRendering = $false
$lvGames.Columns[0].Width = 300
$user = "$($script:LibGameColUser)/$($script:LibGameColW)"
Set-BjPage 1772 484
$kept6 = $lvGames.Columns[0].Width
$script:LibGameColUser = $false; $script:LibGameColW = 0
Set-BjPage 852 346
Chk 'G6b' ($jw -ge 150 -and $sum -le $lvGames.Width - 21 -and $user -ceq 'True/300' -and $kept6 -eq 300 -and $lvGames.Columns[0].Width -eq $jw) "affichage « Details » : la colonne « Jeu » prend la place restante ($jw px, colonnes $sum px dans une liste de $($lvGames.Width) px) ; reglee a la main (300 px), elle ne suit plus la largeur de la liste ; reglage oublie : elle la suit de nouveau"

'--- G7. liste virtuelle et panneau'
Invoke-BjSearch '' $true
$it0 = $lvGames.Items[0]; $itQ = $lvGames.Items[[Array]::IndexOf($script:LibGames, (Get-BjGame 'Quete du Dragon, La'))]
$subQ = (@($itQ.SubItems | ForEach-Object { $_.Text }) -join '|')
Chk 'G7a' ($it0.Text -ceq '1943 Escadrille' -and $subQ -ceq 'Quete du Dragon, La|3|ADF|en, fr|' -and [object]::ReferenceEquals($itQ.Tag, (Get-BjGame 'Quete du Dragon, La')) -and $itQ.ToolTipText -ceq 'Quete du Dragon, La  ·  6 fichier(s)' -and [object]::ReferenceEquals($lvGames.Items[0], $it0)) "lignes rendues a la demande : « $($it0.Text) » au premier rang ; « Quete du Dragon, La » : $subQ, infobulle « $($itQ.ToolTipText) » ; la meme ligne est rendue a chaque demande"
$lvGames.SelectedIndices.Clear()
[void]$lvGames.SelectedIndices.Add([Array]::IndexOf($script:LibGames, (Get-BjGame 'Quete du Dragon, La')))
$files = (@($lvLib.Items | ForEach-Object { "$($_.Tag.Info.Langs)$($_.Tag.Info.DiskNo)$(if ($_.Tag.Info.Modified) { '*' })" }) -join ' ')
$selF = if ($lvLib.SelectedItems.Count -eq 1) { $lvLib.SelectedItems[0].Tag } else { $null }
$tgt = Get-LibWriteTarget; $res = Resolve-LibSelection
Chk 'G7b' ([object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Quete du Dragon, La')) -and $files -ceq 'en1* en2* en3* fr1 fr2 fr3' -and $selF -and $selF.Info.Langs -ceq 'fr' -and $selF.Info.DiskNo -eq 1 -and [object]::ReferenceEquals($tgt, $selF) -and $res.IsImage -and $res.Path -ceq $selF.Path -and $lblLibTitle.Text -ceq 'Quete du Dragon, La' -and $btnLibFast.Enabled -and $btnLibSlow.Enabled -and $lvLib.Visible) "jeu choisi dans la liste : ses fichiers dans le panneau ($files ; * copie modifiee), fichier choisi par defaut : la disquette 1 de l original (pas la copie [cr], premiere dans l ordre) ; cible de l ecriture : ce fichier ; boutons d ecriture actifs"
$lvGames.SelectedIndices.Clear()
$still = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Quete du Dragon, La')) -and $lvLib.Items.Count -eq 6
[void]$lvGames.SelectedIndices.Add([Array]::IndexOf($script:LibGames, (Get-BjGame 'Expedition polaire')))
Invoke-BjWork
$rowsX = (@($lvLib.Items | ForEach-Object { if ($_.Tag.Kind -eq 'missing') { 'M:' + $_.SubItems[4].Text } else { 'D' + $_.Tag.Info.DiskNo } }) -join ' ')
Invoke-BjWork
$rowsX2 = (@($lvLib.Items | ForEach-Object { if ($_.Tag.Kind -eq 'missing') { 'M' } else { 'D' } }) -join '')
Chk 'G7c' ($still -and $rowsX -ceq 'D1 D3 M:manque 2' -and $rowsX2 -ceq 'DDM' -and (Get-BjSum 'Expedition polaire').State -ceq 'manque 2') "plus aucune ligne choisie : le panneau garde le dernier jeu ; « Expedition polaire » : $rowsX (ligne des disquettes manquantes a la suite de son jeu, une seule fois), colonne « Etat » du jeu « $((Get-BjSum 'Expedition polaire').State) »"
[void]$lvGames.SelectedIndices.Clear()
[void]$lvGames.SelectedIndices.Add([Array]::IndexOf($script:LibGames, (Get-BjGame 'Quete du Dragon, La')))
$orderG = Get-BjTitles
Set-LibSort 1; Set-LibSort 1
$filesDesc = (@($lvLib.Items | ForEach-Object { "$($_.Tag.Info.Langs)$($_.Tag.Info.DiskNo)" }) -join ' ')
$script:LibSort = @{ Col = -1; Desc = $false }
Chk 'G7d' ($filesDesc -ceq 'en3 fr3 en2 fr2 en1 fr1' -and (Get-BjTitles) -ceq $orderG -and [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Quete du Dragon, La'))) "tri de la liste des fichiers par disquette, ordre inverse : $filesDesc ; la liste des jeux garde son ordre et son jeu choisi"
[void]$lvGames.SelectedIndices.Clear()
[void]$lvGames.SelectedIndices.Add([Array]::IndexOf($script:LibGames, (Get-BjGame 'Tour de garde')))
$zr = Resolve-LibSelection
Chk 'G7e' ($script:LibCur -and $script:LibCur.Kind -ceq 'zip' -and $zr -and $zr.IsImage -and $zr.Source -match '\.zip\|Tour de garde' -and (Test-Path -LiteralPath $zr.Path)) "archive ZIP : son entree image est la cible de l ecriture, extraite ($([System.IO.Path]::GetFileName($zr.Path)))"

'--- G8. vignettes'
$gJ = Get-BjGame 'Jardin secret'
$docsJ = Get-LibRelatedDocs $gJ.Recs[0]
$thumbJ = [System.IO.Path]::GetFileName((Select-LibThumb $docsJ))
$mk = { param([string[]]$n) $l = @(); foreach ($x in $n) { $l += @{ Kind = 'doc'; Path = "X:\j\$x"; Name = $x } }; [System.IO.Path]::GetFileName((Select-LibThumb $l)) }
$t8 = "$(& $mk @('Box_back.jpg', 'Box_front_left.jpg', 'Box_front.jpg')) $(& $mk @('ecran.png', 'boxFront.png', 'Box_front.png')) $(& $mk @('Disk1.jpg', 'Box_back.jpg')) $(& $mk @('Disk1.jpg', 'Disk2.jpg')) [$(& $mk @('notice.pdf'))]"
Chk 'G8a' ($thumbJ -ceq 'Box_front.png' -and $t8 -ceq 'Box_front.jpg boxFront.png Box_back.jpg Disk1.jpg []') "image choisie pour un jeu : la face avant de sa boite ($thumbJ, devant le dos et les faces de cote) ; boxFront des medias d abord ; a defaut une image de la boite, sinon la premiere image, aucune sans image ($t8)"
$script:LibCoverInfo = @{}; $script:LibCoverSlots.Clear(); $script:LibCoverAsk.Clear(); $script:LibCoverMax = 2
Set-LibView 'large'
# Listes d images detachees de la liste des jeux pendant ce cas : sinon elle redemande ses lignes visibles a chaque image
# ajoutee, et d autres vignettes se chargent (ce que fait l application, mais pas ce que mesurent ces cas)
$lvGames.LargeImageList = $null; $lvGames.SmallImageList = $null
$script:LibCoverAsk.Clear()
foreach ($g in $script:LibGames) { $g.Item = $null; $g.Slot = -1; $g.CoverAsked = $false }
$tiles = $script:LibTileCount
$ixA = [Array]::IndexOf($script:LibGames, (Get-BjGame 'Atelier de dessin')); $ixC = [Array]::IndexOf($script:LibGames, (Get-BjGame 'Course 3000')); $ixJ = [Array]::IndexOf($script:LibGames, $gJ); $ixQ = [Array]::IndexOf($script:LibGames, (Get-BjGame 'Quete du Dragon, La'))
$i0 = "$($lvGames.Items[$ixA].ImageIndex),$($lvGames.Items[$ixQ].ImageIndex),$($lvGames.Items[0].ImageIndex)"
$tiles = $script:LibTileCount
$asked8 = $script:LibCoverAsk.Count
while ($script:LibCoverAsk.Count -gt 0) { Step-LibCovers 1000 }
$i1 = "$($lvGames.Items[$ixA].ImageIndex),$($lvGames.Items[$ixQ].ImageIndex)"
$n1 = "$($imgLibGameL.Images.Count)/$($imgLibGameM.Images.Count)/$($imgLibGameS.Images.Count)"
Chk 'G8b' ($tiles -eq 28 -and $i0 -ceq '0,16,26' -and $asked8 -eq 3 -and $i1 -ceq '28,16' -and $n1 -ceq '29/29/29' -and $script:LibCoverSlots.Count -eq 1) "images fixes : $tiles (26 lettres, « # », document) ; avant le chargement : « Atelier de dessin » sous A, « Quete du Dragon, La » sous Q (pas sous L), « 1943 Escadrille » sous « # » ($i0) ; vignette d « Atelier de dessin » chargee dans les trois listes ($n1), jeu sans image : son initiale ($i1)"
# Deux places : « Atelier de dessin » en tient une ; « Course 3000 » prend l autre ; « Atelier de dessin » est reaffiche ;
# « Jardin secret » arrive : vignette affichee a l instant jamais reprise (delai de garde), puis, delai annule, il prend la
# place de la moins recemment affichee (« Course 3000 »)
$script:LibCoverKeepMs = 600000
[void]$lvGames.Items[$ixC]; while ($script:LibCoverAsk.Count -gt 0) { Step-LibCovers 1000 }
[void]$lvGames.Items[$ixA]
[void]$lvGames.Items[$ixJ]; while ($script:LibCoverAsk.Count -gt 0) { Step-LibCovers 1000 }
$i2 = "A=$($lvGames.Items[$ixA].ImageIndex) C=$($lvGames.Items[$ixC].ImageIndex) J=$($lvGames.Items[$ixJ].ImageIndex)"
$full = "$($gJ.CoverAsked)/$($script:LibCoverAsk.Count)/$($imgLibGameL.Images.Count)"
$script:LibCoverKeepMs = 0
$gJ.Item = $null; $gJ.CoverAsked = $false
[void]$lvGames.Items[$ixA]
[void]$lvGames.Items[$ixJ]; while ($script:LibCoverAsk.Count -gt 0) { Step-LibCovers 1000 }
$i3 = "A=$($lvGames.Items[$ixA].ImageIndex) C=$($lvGames.Items[$ixC].ImageIndex) J=$($lvGames.Items[$ixJ].ImageIndex)"
$n3 = "$($imgLibGameL.Images.Count)/$($imgLibGameM.Images.Count)/$($imgLibGameS.Images.Count)"
$reask = "$((Get-BjGame 'Course 3000').CoverAsked)/$($script:LibCoverAsk.Count)"
Chk 'G8c' ($i2 -ceq 'A=28 C=29 J=9' -and $full -ceq 'True/0/30' -and $i3 -ceq 'A=28 C=2 J=29' -and $n3 -ceq '30/30/30' -and $reask -ceq 'True/1' -and $script:LibCoverSlots.Count -eq 2) "deux places : $i2 (« Jardin secret » garde son initiale tant que les deux vignettes viennent d etre affichees, sans redemander : $full) ; delai de garde passe : $i3 (il prend la place de « Course 3000 », la moins recemment affichee, qui reprend son initiale et redemande sa vignette : $reask) ; les listes d images ne grandissent plus ($n3)"
$script:LibCoverAsk.Clear()
$lvGames.LargeImageList = $imgLibGameL; $lvGames.SmallImageList = $imgLibGameS
$script:LibCoverMax = 240; $script:LibCoverKeepMs = 3000

'--- G9. frappe d une lettre'
$f9 = "$(Find-LibGameIndex 'q' 0),$(Find-LibGameIndex 'E' 0),$(Find-LibGameIndex 'e' 4),$(Find-LibGameIndex 'zz' 0),$(Find-LibGameIndex '' 0),$(Find-LibGameIndex 'a' 5)"
Chk 'G9' ($f9 -ceq '8,3,4,-1,-1,1') "premier jeu dont le titre commence par le texte tape, a partir du rang donne puis depuis le debut : $f9"

'--- G10. statique'
$t510 = $page510 -join "`n"
$anch = [regex]::Matches($t510, '\.Anchor\s*=').Count
$resize = @($page510 | Where-Object { $_ -match '^\$tabL\.Add_Resize\(\{ Update-LibLayout \}\)' }).Count
Chk 'G10a' ($anch -eq 0 -and $resize -eq 1 -and $t510 -notmatch '\$flpLib') "page Bibliotheque (510) : aucun ancrage ($anch), toute la page placee par Update-LibLayout au changement de taille"
$t600 = [System.IO.File]::ReadAllText((Get-BjMod '600'), [System.Text.Encoding]::UTF8)
$m600 = [regex]::Match($t600, '(?s)if \(\(\$script:LibCoverAsk\.Count -gt 0 -or \$script:LibWork\.Count -gt 0 -or \(\$script:LibScan -and \$script:LibScan\.Pos -lt \$script:LibScan\.Ents\.Length\)\) -and -not \(Get-AppBusy\)\) \{\s+if \(\$script:LibCoverAsk\.Count -gt 0\) \{ Step-LibCovers \}\s+if \(\$script:LibScan -and \$script:LibScan\.Pos -lt \$script:LibScan\.Ents\.Length\) \{ Step-LibScanTick \}\s+elseif \(\$script:LibWork\.Count -gt 0\) \{ Step-LibWork \}\s+\}')
Chk 'G10b' ($m600.Success -and [regex]::Matches($t600, 'Step-LibWork').Count -eq 1) 'minuteur (600) : rien pendant une operation ; sinon vignettes, puis une tranche de l analyse des noms tant qu il en reste, sinon une tranche des lectures de fichiers'
$t120 = [System.IO.File]::ReadAllText((Get-BjMod '120'), [System.Text.Encoding]::UTF8)
$t130 = [System.IO.File]::ReadAllText((Get-BjMod '130'), [System.Text.Encoding]::UTF8)
$cfg = ($t120 -match [regex]::Escape('view = [string]$script:LibView') -and $t120 -match [regex]::Escape("`$libViewCfg = [string](Get-Cfg `$l 'view' 'large')") -and $t120 -match [regex]::Escape("`$script:LibView = `$(if (@('large', 'small', 'list', 'details', 'tree') -contains `$libViewCfg) { `$libViewCfg } else { 'large' })") -and ((Get-LibViewCodes) -join ',') -ceq 'large,small,list,details,tree')
$empty = ($t130 -match [regex]::Escape('[FastIndex]::Search($filter, ([bool]$chkLibImgOnly.Checked -or -not $filter), [int]::MaxValue)') -and $t130 -match [regex]::Escape('Start-LibSearch $root $filter ([bool]$chkLibImgOnly.Checked -or -not $filter)'))
Chk 'G10c' ($cfg -and $empty) 'configuration (120) : affichage enregistre et relu, valeur inconnue ramenee aux grandes icones ; recherche vide (130) : images et archives seulement, par l index comme par la recherche de repli'

Stop-LibWork
Clear-LibGdi
try { $hostP.Dispose(); $form.Dispose() } catch { }
"=== bilan logic-bibliotheque-jeux : $($script:NChk - $script:Fail) conformes sur $($script:NChk) ; $([math]::Round($sw.Elapsed.TotalSeconds, 1)) s"
if ($script:Fail -gt 0) { "non conformes : $($script:FailIds -join ', ')"; exit 1 }
exit 0
