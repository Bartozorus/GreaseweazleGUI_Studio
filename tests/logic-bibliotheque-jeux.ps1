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
#  G17 (12.13, memoire) : textes des fiches partages par valeur ($script:LibStrPool : dossier, jeu de disquettes, champs
#      communs de l analyse du nom), memes valeurs avec et sans la table (casse comprise), Pend pose a la creation de la
#      fiche, table videe quand le dossier de la Bibliotheque change.
#  G18 (12.13, memoire, etape 2) : fiches compactes (GwRec, 030) : meme empreinte de la Bibliotheque d essai qu avec des
#      tables, memes acces depuis PowerShell, textes toujours partages, repli sur les tables sans schema.
#  G19 (12.13) : tri de la liste des jeux par colonne, affichage « Details » : fleche dans l en-tete, ordre inverse au
#      second clic, ordre des titres a valeur egale, jeu choisi garde ; etat trie par le rang du meilleur fichier ; tri
#      propre a cet affichage ; colonnes de tous les jeux calculees par tranches avant le tri, apres l analyse des noms.
#  G20 (12.13) : touche de deplacement tenue dans la liste des jeux : le panneau attend le relachement de la touche (ou
#      la perte du focus), pour le seul jeu alors choisi.
#  Revue de la rc1 (12.13) : G19f, tri par « Etat » avec des etats pas encore lus : lectures demandees pour tous les
#      jeux, liste triee a leur fin seulement ; G19g, lectures demandees d avance en nombre limite, lectures reelles ;
#      G20c, liste refaite pendant qu une touche est tenue : la ligne choisie le reste, le focus suit la ligne choisie.
#  G21 (12.13 rc3) : file des lectures en attente remise en tete d un bloc (fenetre figee avec « Originaux seulement » sur
#      une collection entiere) : ordre, total, demande d identification en double lue une seule fois, duree de la remise
#      en tete avec 100 000 lectures en attente.
#  Seconde revue de la rc1 (12.13) : G19h, tri par « Etat » avec « Originaux seulement » et une liste de reference : le
#      tri attend les identifications, puis les blocs INFO des jeux arrives ; G19i, fiche qui rejoint un jeu deja
#      parcouru par la preparation du tri ; G20d, liste reconstruite pendant la touche tenue, jeu de la ligne choisie
#      pas encore revenu.
# Aucun gw, aucune fenetre affichee ; aucun bloc C# compile avant G18, qui compile celui de la Bibliotheque (les classes
# seules : l index rapide n est pas utilise).
# Non couvert ici : l index rapide et sa recherche, le rendu a l ecran (controle hors depot, image par image), le temps
# d analyse et la memoire d une grande bibliotheque (mesures hors depot).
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
# Dossier aux chemins longs (G11) laisse par une execution interrompue : supprime par la forme etendue
try { $bjLong = '\\?\' + (Join-Path $bib 'Longs'); if ([System.IO.Directory]::Exists($bjLong)) { [System.IO.Directory]::Delete($bjLong, $true) } } catch { }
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
foreach ($v in 'large', 'small', 'details', 'tree') {
    Set-LibView $v
    $rows += ('{0}:{1}/{2}/{3}/{4}{5}/{6}/{7}' -f $v, $lvGames.View, $lvGames.SmallImageList.ImageSize.Width, $(if ($v -eq 'small') { $lvGames.Columns[0].Width } else { '-' }), $(if ($lvGames.Visible) { 'L' } else { '-' }), $(if ($treeLib.Visible) { 'A' } else { '-' }), $cmbLibView.SelectedIndex, $(if ($chkLibOrig.Enabled -and $cmbLibFmt.Enabled) { 'f' } else { '-' }))
}
$got5 = $rows -join ' '
$want5 = 'large:LargeIcon/16/-/L-/0/f small:List/24/160/L-/1/f details:Details/16/-/L-/2/f tree:Details/16/-/-A/3/-'
Chk 'G5a' ($got5 -ceq $want5 -and $lvGames.LargeImageList.ImageSize.Width -eq 140 -and $script:LibIconW -eq 104 -and $lvGames.VirtualMode -and -not $lvGames.MultiSelect -and $cmbLibView.Items.Count -eq 4 -and (@($cmbLibView.Items) -join ',') -ceq 'Grandes icônes,Petites icônes,Détails,Dossiers') "chaque affichage : vue, taille des petites images, largeur de colonne des listes, liste (L) ou arborescence (A), rang dans « Affichage », filtres actifs (f) : $got5"
Set-LibView 'inconnu'
$unk = $script:LibView
# « Liste » de la rc7 : retire, vaut « Petites icones »
Set-LibView 'list'; $old5 = $script:LibView; Set-LibView 'tree'
$txtLibFilter.Text = ''
Set-LibSearchView
$stay = $script:LibView
$txtLibFilter.Text = 'quete'
$back = "$($script:LibView)/$($script:LibListMode)"
$txtLibFilter.Text = ''
Chk 'G5b' ($unk -ceq 'large' -and $old5 -ceq 'small' -and $stay -ceq 'tree' -and $back -ceq 'small/True' -and $script:LibViewGames -ceq 'small') "code inconnu : grandes icones ; ancien code « list » : petites icones ; « Dossiers » sans recherche : inchange ; recherche saisie depuis « Dossiers » : retour au dernier affichage en liste de jeux ($back)"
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
            $vis = @($txtLibFilter, $btnLibFilter, $cmbLibFmt, $cmbLibLang, $btnLibFolder, $chkLibOrig, $chkLibHideMod, $lblLibView, $cmbLibView, $list, $lblLibCount, $lblLibTitle, $btnLibOpen, $btnLibExplore, $btnLibSlow, $splLibV)   # 12.12 rc9 : « Ecriture rapide » masque, un seul bouton d ecriture
            if ($splLibH.Visible) { $vis += $splLibH }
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
            if ($sz[0] -eq 852 -and $lvGames.Width -lt 519) { $bad6 += "$tag : liste de $($lvGames.Width) px (519 px au moins a la taille par defaut : deux grandes icones de 202 px par rangee)" }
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
Chk 'G7e' ($script:LibCur -and $script:LibCur.Kind -ceq 'zip' -and $zr -and $zr.IsImage -and $zr.Source -match '\.zip\|Tour de garde' -and (Test-Path -LiteralPath $zr.Path) -and [System.IO.Path]::GetFileName([System.IO.Path]::GetDirectoryName($zr.Path)) -match '^zip-[0-9A-F]{10}$') "archive ZIP : son entree image est la cible de l ecriture, extraite dans un dossier propre a l archive ($([System.IO.Path]::GetFileName([System.IO.Path]::GetDirectoryName($zr.Path)))\$([System.IO.Path]::GetFileName($zr.Path)))"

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
$blk600 = @('if (($script:LibCoverAsk.Count -gt 0 -or $script:LibWork.Count -gt 0 -or $script:LibGameSort.Pos -ge 0 -or ($script:LibScan -and $script:LibScan.Pos -lt $script:LibScan.Ents.Length)) -and -not (Get-AppBusy)) {',
    'if ($script:LibCoverAsk.Count -gt 0) { Step-LibCovers }',
    '$libScanOn = [bool]($script:LibScan -and $script:LibScan.Pos -lt $script:LibScan.Ents.Length)',
    'if ($libScanOn) { Step-LibScanTick $(if ($script:LibWork.Count -gt 0) { 50 } else { 80 }) }',
    'if ($script:LibWork.Count -gt 0) { Step-LibWork $(if ($libScanOn) { 40 } else { 60 }) }',
    'if (-not $libScanOn -and $script:LibGameSort.Pos -ge 0) { [void](Step-LibGameSort $(if ($script:LibWork.Count -gt 0) { 60 } else { 100 })) }')
$pos600 = -1; $ord600 = $true
foreach ($ln in $blk600) { $p = $t600.IndexOf($ln, [math]::Max(0, $pos600)); if ($p -lt 0 -or $p -lt $pos600) { $ord600 = $false; break }; $pos600 = $p + $ln.Length }
Chk 'G10b' ($ord600 -and [regex]::Matches($t600, 'Step-LibWork').Count -eq 1 -and [regex]::Matches($t600, 'Step-LibScanTick').Count -eq 1 -and [regex]::Matches($t600, 'Step-LibGameSort').Count -eq 1) 'minuteur (600) : rien pendant une operation ; sinon vignettes, puis une tranche de l analyse des noms tant qu il en reste, ET une tranche des lectures de fichiers au meme tour (rc8 : elles n attendent plus la fin de l analyse) ; 12.13 : une fois les noms analyses, une tranche de la preparation du tri par colonne'
$t120 = [System.IO.File]::ReadAllText((Get-BjMod '120'), [System.Text.Encoding]::UTF8)
$t130 = [System.IO.File]::ReadAllText((Get-BjMod '130'), [System.Text.Encoding]::UTF8)
$cfg = ($t120 -match [regex]::Escape('view = [string]$script:LibView') -and $t120 -match [regex]::Escape("`$libViewCfg = [string](Get-Cfg `$l 'view' 'large')") -and $t120 -match [regex]::Escape("if (`$libViewCfg -eq 'list') { `$libViewCfg = 'small' }") -and $t120 -match [regex]::Escape("`$script:LibView = `$(if (@('large', 'small', 'details', 'tree') -contains `$libViewCfg) { `$libViewCfg } else { 'large' })") -and ((Get-LibViewCodes) -join ',') -ceq 'large,small,details,tree' -and $t120 -match [regex]::Escape('paneW = [int]$script:LibPaneW; filesH = [int]$script:LibFilesH') -and $t120 -match [regex]::Escape("`$script:LibPaneW = `$(if (`$libPaneCfg -ge 260 -and `$libPaneCfg -le 4000) { `$libPaneCfg } else { 0 })") -and $t120 -match [regex]::Escape("`$script:LibFilesH = `$(if (`$libFilesCfg -ge 46 -and `$libFilesCfg -le 4000) { `$libFilesCfg } else { 0 })"))
$empty = ($t130 -match [regex]::Escape('[FastIndex]::Search($filter, ([bool]$chkLibImgOnly.Checked -or -not $filter), [int]::MaxValue)') -and $t130 -match [regex]::Escape('Start-LibSearch $root $filter ([bool]$chkLibImgOnly.Checked -or -not $filter)'))
Chk 'G10c' ($cfg -and $empty) 'configuration (120) : affichage enregistre et relu, valeur inconnue ramenee aux grandes icones, ancien « list » aux petites icones ; largeur du panneau et hauteur de la liste des fichiers enregistrees et relues (hors bornes : automatique) ; recherche vide (130) : images et archives seulement, par l index comme par la recherche de repli'

'--- G11. chemins longs (rc8)'
# Forme etendue donnee aux lectures de .NET a partir de 248 caracteres ; fiches et affichage gardent la forme courante
$shortP = 'C:\court\jeu.zip'
# Partage factice, compose ici : le controle de source (P1) refuse tout chemin de partage ecrit en clair
$longU = ('\' * 2) + 'serveur' + '\' + 'partage' + '\' + (('d' * 60 + '\') * 4) + 'jeu.zip'
$longL = 'C:\' + (('d' * 60 + '\') * 4) + 'jeu.zip'
$e1 = Get-IoPath $longU; $e2 = Get-IoPath $longL
Chk 'G11a' ($script:IoPathExt -eq $true -and (Get-IoPath $shortP) -ceq $shortP -and $e1 -ceq ('\\?\UNC\' + $longU.Substring(2)) -and $e2 -ceq ('\\?\' + $longL) -and (Get-IoPath $e1) -ceq $e1 -and (Get-PlainPath $e1) -ceq $longU -and (Get-PlainPath $e2) -ceq $longL -and (Get-PlainPath $shortP) -ceq $shortP -and (Get-IoPath '') -ceq '') "forme etendue acceptee par .NET ($($script:IoPathExt)) ; chemin court inchange ; partage de $($longU.Length) caracteres : $($e1.Substring(0, 8))... ; disque local : $($e2.Substring(0, 9))... ; deja etendu : inchange ; retour a la forme courante exact"
# Vrais fichiers au chemin de plus de 260 caracteres, crees par la forme etendue (les commandes de fichiers de Windows
# PowerShell 5.1 ne les atteignent pas toutes) ; candidats donnes a la liste comme l index les rend
function Get-BjExt([string]$p) { if ($p.StartsWith('\\')) { return '\\?\UNC\' + $p.Substring(2) }; return '\\?\' + $p }
$deepRel = 'Longs'
while (($bib.Length + 1 + $deepRel.Length) -lt 236) { $deepRel += '\' + ('Dossier au nom long ' + $deepRel.Length).PadRight(46, 'x') }
$deepDir = Join-Path $bib $deepRel
[void][System.IO.Directory]::CreateDirectory((Get-BjExt $deepDir))
$zipName = 'Voyage au long cours (1991)(Lagon)(fr)[cr ABC].zip'; $entName = 'Voyage au long cours (1991)(Lagon)(fr)[cr ABC].adf'
$zl = Join-Path $deepDir $zipName
$zs = [System.IO.Compression.ZipFile]::Open((Get-BjExt $zl), [System.IO.Compression.ZipArchiveMode]::Create)
try { $ze = $zs.CreateEntry($entName); $zst = $ze.Open(); try { $zb = New-Object 'byte[]' 2000; $zb[0] = 68; $zb[1] = 79; $zb[2] = 83; $zst.Write($zb, 0, $zb.Length) } finally { $zst.Dispose() } } finally { $zs.Dispose() }
$al = Join-Path $deepDir 'Voyage au long cours (1991)(Lagon)(fr).adf'
$ab = New-Object 'byte[]' 1500; $ab[10] = 7
[System.IO.File]::WriteAllBytes((Get-BjExt $al), $ab)
$pl = Join-Path $deepDir 'Voyage au long cours (1991)(Lagon)(fr).png'
$bmpL = New-Object System.Drawing.Bitmap(60, 80)
try { $msL = New-Object System.IO.MemoryStream; $bmpL.Save($msL, [System.Drawing.Imaging.ImageFormat]::Png); [System.IO.File]::WriteAllBytes((Get-BjExt $pl), $msL.ToArray()); $msL.Dispose() } finally { $bmpL.Dispose() }
$entsL = @(Get-ZipEntries $zl)
$dirL = Read-LibZipDir $zl
$crcL = Get-LibFileCrc32 $al
$bmL = Read-LibCoverBitmaps $pl
$bmN = if ($bmL) { @($bmL).Count } else { 0 }
if ($bmL) { foreach ($x in $bmL) { $x.Dispose() } }
$logL = @($script:BjLog | Where-Object { $_ -match 'ZIP illisible' }).Count
Chk 'G11b' ($zl.Length -ge 262 -and $al.Length -ge 260 -and $entsL.Count -eq 1 -and $entsL[0].FullName -ceq $entName -and $entsL[0].Kind -ceq 'image' -and $dirL -and @($dirL).Count -eq 1 -and [long]@($dirL)[0].Size -eq 2000 -and $crcL -match '^[0-9A-F]{8}$' -and $bmN -eq 3 -and $logL -eq 0) "archive au chemin de $($zl.Length) caracteres : entrees lues ($($entsL.Count)), repertoire central lu, aucune ligne « ZIP illisible » ; image disque de $($al.Length) caracteres : CRC-32 $crcL ; image de boite : $bmN vignettes"
# La liste : fiches aux chemins courants, panneau, documents associes, extraction
$candL = @([pscustomobject]@{ Rel = "$deepRel\$zipName"; Size = [long](New-Object System.IO.FileInfo((Get-BjExt $zl))).Length; Kind = 'zip' },
           [pscustomobject]@{ Rel = "$deepRel\Voyage au long cours (1991)(Lagon)(fr).adf"; Size = [long]1500; Kind = 'image' })
Set-LibResults $bib $candL ([string[]]@($candL | ForEach-Object { [string]$_.Rel }))
Complete-BjScan
$gL = Get-BjGame 'Voyage au long cours'
Set-LibView 'details'
$lvGames.SelectedIndices.Clear(); [void]$lvGames.SelectedIndices.Add([Array]::IndexOf($script:LibGames, $gL))
if (-not [object]::ReferenceEquals($script:LibGameCur, $gL)) { Show-LibGame $gL }
Invoke-BjWork
$recZ = $null; foreach ($r in $gL.Recs) { if ($r.Kind -eq 'zip') { $recZ = $r } }
foreach ($it in $lvLib.Items) { if ($it.Tag.Kind -eq 'zip') { $it.Selected = $true } }
if (-not $script:LibCur -or $script:LibCur.Kind -ne 'zip') { Show-LibDetails $recZ }
$infoL = [string]$txtLibInfo.Text
$docsL = Get-LibRelatedDocs $recZ
$docP = @($docsL | ForEach-Object { [string]$_.Path })
$zrL = Resolve-LibSelection
$exOk = [bool]($zrL -and $zrL.IsImage -and (Test-Path -LiteralPath $zrL.Path) -and (New-Object System.IO.FileInfo($zrL.Path)).Length -eq 2000 -and $zrL.Path.Length -lt 248)
Chk 'G11c' ($gL -and $gL.Recs.Count -eq 2 -and $recZ.Path -ceq $zl -and $infoL -match 'Archive ZIP' -and $infoL -match '1 entrée' -and $infoL -notmatch '\\\\\?\\' -and $docP.Count -eq 1 -and $docP[0] -ceq $pl -and $exOk) "jeu d un dossier profond : fiche au chemin courant ; panneau « $(($infoL -split "`r?`n" | Where-Object { $_ -match 'Archive ZIP' } | Select-Object -First 1)) » ; document associe au chemin courant ($($docP.Count)) ; entree extraite pour l ecriture dans le dossier temporaire ($exOk)"
# Deux archives, meme nom d entree : deux fichiers extraits distincts (l onglet Ecriture garde l image d une operation)
New-BjZip "$J\Jumelle A (1990)(Plume)(fr).zip" 'jeu.adf'
New-BjZip "$J\Jumelle B (1990)(Plume)(fr).zip" 'jeu.adf'
$xa = Expand-ZipEntry (Join-Path $bib "$J\Jumelle A (1990)(Plume)(fr).zip") 'jeu.adf'
$xb = Expand-ZipEntry (Join-Path $bib "$J\Jumelle B (1990)(Plume)(fr).zip") 'jeu.adf'
$xa2 = Expand-ZipEntry (Join-Path $bib "$J\Jumelle A (1990)(Plume)(fr).zip") 'jeu.adf'
Chk 'G11d' ($xa -cne $xb -and $xa -ceq $xa2 -and (Test-Path -LiteralPath $xa) -and (Test-Path -LiteralPath $xb) -and [System.IO.Path]::GetFileName($xa) -ceq 'jeu.adf' -and [System.IO.Path]::GetDirectoryName([System.IO.Path]::GetDirectoryName($xa)) -ceq $script:TempDir) "deux archives qui contiennent « jeu.adf » : deux fichiers extraits ($([System.IO.Path]::GetFileName([System.IO.Path]::GetDirectoryName($xa))), $([System.IO.Path]::GetFileName([System.IO.Path]::GetDirectoryName($xb)))) ; la meme archive : le meme fichier"
foreach ($x in "$J\Jumelle A (1990)(Plume)(fr).zip", "$J\Jumelle B (1990)(Plume)(fr).zip") { [System.IO.File]::Delete((Join-Path $bib $x)) }
# Statique : aucune lecture de la Bibliotheque ne contourne Get-IoPath
$io130 = @(); $nIo = 0
foreach ($px in '130', '136') {
    $ln = 0
    foreach ($line in [System.IO.File]::ReadAllLines((Get-BjMod $px), [System.Text.Encoding]::UTF8)) {
        $ln++
        if ($line -notmatch 'ZipFile\]::OpenRead\(|System\.IO\.FileInfo\(|IO\.File\]::Open\(|IO\.File\]::ReadAllBytes\(|Directory\]::EnumerateFiles\(|Directory\]::Exists\(') { continue }
        if ($line -match 'Directory\]::Exists\(\$dir\)' -or $line -match 'FileInfo\(\$file\)') { continue }      # dossier de l index, fichier extrait : chemins locaux courts
        $nIo++
        if ($line -notmatch 'Get-IoPath') { $io130 += "$px`:$ln" }
    }
}
Chk 'G11e' ($io130.Count -eq 0 -and $nIo -ge 20) "modules 130 et 136 : $nIo lectures de fichiers ou de dossiers, toutes par Get-IoPath$(if ($io130.Count) { ' ; SANS : ' + ($io130 -join ', ') })"
try { [System.IO.Directory]::Delete((Get-BjExt (Join-Path $bib 'Longs')), $true) } catch { "  dossier long non supprime : $($_.Exception.Message)" }

'--- G12. vignette cherchee dans tous les dossiers du jeu (rc8)'
# « Vol de nuit » : une copie dans un dossier partage (son fichier vient en premier), a cote d une image a son titre et
# de celle d un autre jeu ; une reedition sans image ; une publication avec la boite
New-BjFile "$O\Vol de nuit (1993)(Lagon)[budget][0800]\VolDeNuit.ipf" 1500 5
New-BjFile "$O\Vol de nuit (1991)(Lagon)[0700]\VolDeNuit.ipf" 1500 6
New-BjPicture "$O\Vol de nuit (1991)(Lagon)[0700]\Box_back.png" 90 90 90
New-BjPicture "$O\Vol de nuit (1991)(Lagon)[0700]\Box_front.png" 30 60 150
New-BjFile "$J\Vol de nuit (1991)(Lagon)(fr)[cr ABC].adf"
New-BjPicture "$J\Vol de nuit (1991)(Lagon)(fr).png" 150 60 30
New-BjPicture "$J\Tennis Pro (1989)(Filet)(en).png" 10 10 10
Invoke-BjSearch '' $true
$gV = Get-BjGame 'Vol de nuit'
$first12 = ''; foreach ($r in $gV.Recs) { if ($r.Kind -eq 'image') { $first12 = [string]$r.RelDir; break } }
$rootT = $bib.TrimEnd('\')
[string[]]$relsV = @(Get-ChildItem -LiteralPath $bib -Recurse -File | ForEach-Object { $_.FullName.Substring($rootT.Length + 1) })
$mapV = New-LibPicMap $relsV
$cv1 = Find-LibCoverPath $gV $mapV $rootT
$mapV2 = New-LibPicMap ([string[]]@($relsV | Where-Object { $_ -notmatch 'Box_' }))
$cv2 = Find-LibCoverPath $gV $mapV2 $rootT
$mapV3 = New-LibPicMap ([string[]]@($relsV | Where-Object { $_ -notmatch 'Vol de nuit' }))
$cv3 = Find-LibCoverPath $gV $mapV3 $rootT
$mapV5 = New-LibPicMap ([string[]]@($relsV | Where-Object { $_ -notmatch '\(fr\)\.png$' }))
$cv5 = Find-LibCoverPath $gV $mapV5 $rootT
$cv4 = Find-LibCoverPath (Get-BjGame 'Course 3000') $mapV $rootT
$nDir = $mapV.Count
Chk 'G12a' ($gV -and $gV.Recs.Count -eq 3 -and $first12 -ceq $J -and $cv1 -ceq "$rootT\$O\Vol de nuit (1991)(Lagon)[0700]\Box_front.png" -and $cv5 -ceq $cv1 -and $cv2 -ceq "$rootT\$J\Vol de nuit (1991)(Lagon)(fr).png" -and $cv3 -ceq '' -and $cv4 -ceq "$rootT\media\Course 3000\boxFront.png" -and $mapV.ContainsKey(("$O\Vol de nuit (1991)(Lagon)[0700]").ToLowerInvariant())) "jeu en trois dossiers, premier fichier dans « $first12 » : face avant de la boite d un autre de ses dossiers ($([System.IO.Path]::GetFileName($cv1))), que le premier dossier ait une image ou non ; sans la boite, l image a son titre du dossier partage, jamais celle d un autre jeu ($([System.IO.Path]::GetFileName($cv2))) ; aucune image : aucune vignette ; medias a la racine ($([System.IO.Path]::GetFileName($cv4))) ; carte de $nDir dossiers"
# Sans index (ce test) : la recherche de repli lit les dossiers du jeu sur le disque, plus seulement le premier ; elle
# s arrete a la premiere image trouvee (ici celle du dossier partage, deuxieme dossier du jeu)
$script:LibCoverInfo = @{}; $script:LibCoverSlots.Clear(); $script:LibCoverAsk.Clear()
Set-LibGameCover $gV
$ciV = $script:LibCoverInfo[[string]$gV.Key]
Chk 'G12b' ($null -eq (Get-LibPicMap) -and $ciV -and [string]$ciV.Path -ceq "$rootT\$J\Vol de nuit (1991)(Lagon)(fr).png" -and $ciV.Slot -ge 0 -and $gV.Slot -eq $ciV.Slot) "sans index : vignette trouvee dans le deuxieme dossier du jeu ($([System.IO.Path]::GetFileName([string]$ciV.Path))) et chargee (place $($ciV.Slot))"
foreach ($x in "$O\Vol de nuit (1993)(Lagon)[budget][0800]", "$O\Vol de nuit (1991)(Lagon)[0700]") { Remove-Item -LiteralPath (Join-Path $bib $x) -Recurse -Force }
foreach ($x in "$J\Vol de nuit (1991)(Lagon)(fr)[cr ABC].adf", "$J\Vol de nuit (1991)(Lagon)(fr).png", "$J\Tennis Pro (1989)(Filet)(en).png") { [System.IO.File]::Delete((Join-Path $bib $x)) }
$script:LibCoverInfo = @{}; $script:LibCoverSlots.Clear(); $script:LibCoverAsk.Clear(); $script:LibRecCache = @{}

'--- G13. petites icones : colonne a la largeur des titres (rc8)'
Invoke-BjSearch '' $true
Set-LibView 'small'; Set-BjPage 1772 484
$maxT = 0; $longT = ''
foreach ($g in $script:LibGames) { $wd = [System.Windows.Forms.TextRenderer]::MeasureText([string]$g.Title, $lvGames.Font, [System.Drawing.Size]::new(8000, 100), [System.Windows.Forms.TextFormatFlags]::NoPrefix).Width; if ($wd -gt $maxT) { $maxT = $wd; $longT = [string]$g.Title } }
$c13a = $lvGames.Columns[0].Width
# Un titre long arrive : la colonne s elargit pour lui
$rLong = Get-LibRecord 'Jeux\Expedition polaire dans les glaces du grand nord et retour par la banquise (1992)(Banquise)(fr).adf' 1500 'image'
[void](Add-LibGameRec $rLong); Update-LibGameList
$wLong = [System.Windows.Forms.TextRenderer]::MeasureText([string]$rLong.Info.Title, $lvGames.Font, [System.Drawing.Size]::new(8000, 100), [System.Windows.Forms.TextFormatFlags]::NoPrefix).Width
$c13b = $lvGames.Columns[0].Width
$script:LibSmallColMax = 300; Update-LibGameColumn
$c13c = $lvGames.Columns[0].Width
$script:LibSmallColMax = 520; Update-LibGameColumn
$c13d = $lvGames.Columns[0].Width
# Grande collection : 98 % des titres decident, pas le plus long
$keepN = $script:LibTitleN; $keepW = $script:LibTitleW; $keepH = [int[]]$script:LibTitleLens.Clone()
[Array]::Clear($script:LibTitleLens, 0, 160); $script:LibTitleLens[20] = 990; $script:LibTitleLens[100] = 10; $script:LibTitleN = 1000; $script:LibTitleW = 700
$fitA = Get-LibTitleFitWidth
$script:LibTitleLens[100] = 30; $script:LibTitleLens[20] = 970
$fitB = Get-LibTitleFitWidth
$script:LibTitleN = 99
$fitC = Get-LibTitleFitWidth
$script:LibTitleN = $keepN; $script:LibTitleW = $keepW; [Array]::Copy($keepH, $script:LibTitleLens, 160)
Chk 'G13' ($script:LibTitleN -eq $script:LibGames.Length -and $c13a -eq [math]::Max(160, $maxT + 36) -and $wLong -gt 300 -and $script:LibTitleW -eq $wLong -and $c13b -eq ($wLong + 36) -and $c13c -eq 300 -and $c13d -eq $c13b -and $fitA -eq 128 -and $fitB -eq 640 -and $fitC -eq 700) "colonne des petites icones : $c13a px pour des titres de $maxT px au plus (« $longT ») ; un titre de $wLong px arrive : $c13b px ; largeur maximale de 300 px : $c13c px ; 1 000 jeux dont 10 au titre tres long : $fitA px (98 % des titres) ; dont 30 : $fitB px ; moins de 100 jeux : le plus long ($fitC px)"
$script:LibRecCache = @{}
Invoke-BjSearch '' $true

'--- G14. panneau du jeu redimensionnable (rc8)'
Set-LibView 'details'; Set-BjPage 1772 484
$script:LibPaneW = 0; $script:LibFilesH = 0
$iq = [Array]::IndexOf($script:LibGames, (Get-BjGame 'Quete du Dragon, La'))
$lvGames.SelectedIndices.Clear(); [void]$lvGames.SelectedIndices.Add($iq)
if (-not [object]::ReferenceEquals($script:LibGameCur, $script:LibGames[$iq])) { Show-LibGame $script:LibGames[$iq] }
Update-LibLayout
$pw = { [int]($btnLibSlow.Right - $lblLibTitle.Left) }
$pAuto = & $pw; $hAuto = $lvLib.Height
$lastRow = $lvLib.GetItemRect($lvLib.Items.Count - 1)
$allRows = ($lastRow.Bottom -le $lvLib.ClientSize.Height)
Set-LibPaneWidth 700; $p700 = & $pw; $gap = $lblLibTitle.Left - $lvGames.Right; $sv = "$($splLibV.Left - $lvGames.Right)/$($lblLibTitle.Left - $splLibV.Right)/$($splLibV.Height -eq $lvGames.Height)"
Set-LibPaneWidth 5000; $pMax = & $pw; $lMin = $lvGames.Width
Set-LibPaneWidth 100; $pMin = & $pw
Set-LibPaneWidth 0; $pBack = & $pw
Set-LibFilesHeight 200; $h200 = $lvLib.Height; $sh = "$($splLibH.Visible)/$($splLibH.Top - $lvLib.Bottom)/$($txtLibInfo.Top - $splLibH.Bottom)"
Set-LibFilesHeight 5000; $hMax = $lvLib.Height; $tMin = $txtLibInfo.Height
Set-LibFilesHeight 0; $hBack = $lvLib.Height
$drag = ($t510 -match [regex]::Escape('if ($script:LibDrag) { Set-LibPaneWidth ') -and $t510 -match [regex]::Escape('if ($script:LibDrag) { Set-LibFilesHeight ') -and [regex]::Matches($t510, [regex]::Escape('if ($script:LibDrag -and [System.Windows.Forms.Control]::MouseButtons -ne [System.Windows.Forms.MouseButtons]::Left) { $script:LibDrag = $null }')).Count -eq 2 -and $t510 -match [regex]::Escape('$splLibV.Add_DoubleClick({ $script:LibDrag = $null; Set-LibPaneWidth 0 })') -and $t510 -match [regex]::Escape('$splLibH.Add_DoubleClick({ $script:LibDrag = $null; Set-LibFilesHeight 0 })'))
Chk 'G14' ($pAuto -eq 560 -and $lvLib.Items.Count -eq 6 -and $allRows -and $p700 -eq 700 -and $gap -eq 8 -and $sv -ceq '1/1/True' -and $pMax -eq ($tabL.ClientSize.Width - 248) -and $lMin -ge 200 -and $pMin -eq 260 -and $pBack -eq 560 -and $h200 -eq 200 -and $sh -ceq 'True/0/1' -and $hMax -gt 200 -and $tMin -ge 34 -and $hBack -eq $hAuto -and $drag -and $script:LibPaneW -eq 0 -and $script:LibFilesH -eq 0) "panneau automatique de $pAuto px, liste des fichiers de $hAuto px : ses $($lvLib.Items.Count) lignes sont toutes visibles ($allRows) ; regle a 700 px : $p700 (separateur entre la liste et le panneau : $sv) ; trop large : $pMax px (liste de $lMin px) ; trop etroit : $pMin px ; double-clic : $pBack px ; liste des fichiers reglee a 200 px : $h200 (separateur : $sh) ; trop haute : $hMax px, le texte garde $tMin px ; automatique : $hBack px ; glissement et double-clic cables (510)"

'--- G15. liste sans clignotement, lectures pendant l analyse des noms (rc8)'
$dbl = $false; try { $dbl = [bool]$libDblProp.GetValue($lvGames, $null) -and [bool]$libDblProp.GetValue($lvLib, $null) } catch { }
$fnAdd = [regex]::Match($t130, '(?s)\nfunction Add-LibGameRec\(.*?\n\}\r?\n').Value
$fnList = [regex]::Match($t130, '(?s)\nfunction Update-LibGameList\(.*?\n\}\r?\n').Value
# Analyse en cours : une lecture finie ne relance pas la liste ; a la fin de l analyse, la liste a refaire est refaite
Invoke-BjSearch '' $true
$script:LibScan.Pos = $script:LibScan.Ents.Length - 1
$script:LibOrigPending = $true
$wasR = $script:LibRendering; $script:LibRendering = $true; $chkLibOrig.Checked = $true; $script:LibRendering = $wasR
$scanRef = $script:LibScan
Step-LibWork 10
$mid = "$([object]::ReferenceEquals($script:LibScan, $scanRef))/$($script:LibOrigPending)"
$script:LibScanShownAt = (Get-Date).AddSeconds(-5)
Step-LibScanTick 1000
$end15 = "$([object]::ReferenceEquals($script:LibScan, $scanRef))/$($script:LibOrigPending)"
$wasR = $script:LibRendering; $script:LibRendering = $true; $chkLibOrig.Checked = $false; $script:LibRendering = $wasR
Chk 'G15' ($dbl -and $fnAdd -and $fnAdd -notmatch '\$lvGames\.Invalidate\(\)' -and $fnAdd -match 'Update-LibGameRow \$g' -and $fnList -match [regex]::Escape('if (-not $same) { $lvGames.VirtualListSize = $arr.Length }') -and $mid -ceq 'True/True' -and $end15 -ceq 'False/False') "double tampon des deux listes ($dbl) ; un fichier de plus dans un jeu affiche : sa seule ligne est redessinee ; la liste n est redimensionnee que si son nombre de jeux change ; lecture finie pendant l analyse des noms : liste pas relancee ($mid) ; fin de l analyse : liste a refaire refaite ($end15)"
Invoke-BjSearch '' $true

'--- G16. nettoyage au demarrage des entrees d archive extraites (rc9)'
$tz = $script:TempDir
foreach ($d in 'zip-0123456789', 'zip-ABCDEF0123', 'zip-court', 'zip-0123456789-autre', 'autre', 'mesures-image') { [void](New-Item -ItemType Directory -Path (Join-Path $tz $d) -Force); [System.IO.File]::WriteAllText((Join-Path (Join-Path $tz $d) 'jeu.adf'), 'x') }
[System.IO.File]::WriteAllText((Join-Path $tz 'zip-FFFFFFFFFF'), 'fichier, pas dossier')
$zipBefore = @(Get-ChildItem -LiteralPath $tz -Directory | Where-Object { $_.Name -match '^zip-[0-9A-F]{10}$' }).Count
$txtWFile = [pscustomobject]@{ Text = (Join-Path (Join-Path $tz 'zip-ABCDEF0123') 'jeu.adf') }
$gone1 = Clear-ZipTemp
$left1 = (@(Get-ChildItem -LiteralPath $tz | Sort-Object Name | ForEach-Object { $_.Name }) -join ',')
$txtWFile.Text = ''
$gone2 = Clear-ZipTemp
$left2 = (@(Get-ChildItem -LiteralPath $tz | Sort-Object Name | ForEach-Object { $_.Name }) -join ',')
$keepT = $script:TempDir; $script:TempDir = (Join-Path $tz 'absent'); $gone3 = Clear-ZipTemp; $script:TempDir = $keepT
Chk 'G16' ($zipBefore -ge 2 -and $gone1 -eq ($zipBefore - 1) -and $left1 -match '(^|,)zip-ABCDEF0123(,|$)' -and $left1 -notmatch 'zip-0123456789(,|$)' -and $left1 -match 'autre' -and $left1 -match 'mesures-image' -and $left1 -match 'zip-court' -and $left1 -match 'zip-0123456789-autre' -and $left1 -match 'zip-FFFFFFFFFF' -and $gone2 -eq 1 -and $left2 -notmatch '(^|,)zip-ABCDEF0123(,|$)' -and $gone3 -eq 0) "dossiers zip-<10 chiffres hexadecimaux> supprimes ($gone1 sur $zipBefore), sauf celui de l image de l onglet Ecriture ; onglet sans image : celui-la aussi ($gone2) ; rien d autre n est touche (autres dossiers, noms voisins, fichier du meme nom : $left2) ; dossier temporaire absent : rien ($gone3)"

'--- G17. memoire : textes partages entre les fiches, Pend des la creation (12.13)'
# Deux disquettes d un meme jeu dans un meme dossier, puis une fiche d un autre jeu, d un autre dossier
$script:LibRecCache = @{}; $script:LibStrPool.Clear()
$rA = Get-LibRecord 'Jeux\Course 3000 (1991)(Vitesse)(Disk 1 of 2).adf' 901120 'image'
$rB = Get-LibRecord 'Jeux\Course 3000 (1991)(Vitesse)(Disk 2 of 2).adf' 901120 'image'
$rC = Get-LibRecord 'Autres\Tennis Pro (1990)(Balle)(fr)[cr Groupe].ipf' 1000 'image'
$kShared = @('Title', 'Key', 'SortKey', 'SetKey', 'Variant', 'SetVariant', 'Prefix', 'Publisher', 'Date', 'Ext')
$notShared = @($kShared | Where-Object { -not [object]::ReferenceEquals($rA.Info[$_], $rB.Info[$_]) })
$shareR = [object]::ReferenceEquals($rA.RelDir, $rB.RelDir) -and [object]::ReferenceEquals($rA.SetId, $rB.SetId) -and [object]::ReferenceEquals($rA.Ext, $rB.Ext)
$apart = -not [object]::ReferenceEquals($rA.Info.Title, $rC.Info.Title) -and $rA.Info.Title -ceq 'Course 3000' -and $rC.Info.Title -ceq 'Tennis Pro' -and $rC.Info.FlagText -ceq '[cr Groupe]'
# Memes valeurs avec et sans la table : fiches et analyses de noms (dossier de publication SPS compris), cle par cle
function Get-BjDump($h) { return (@($h.Keys | Sort-Object | ForEach-Object { $v = $h[$_]; if ($v -is [array]) { $v = '@(' + ($v -join ',') + ')' } elseif ($v -is [hashtable]) { $v = '{' + (Get-BjDump $v) + '}' }; "$_=$v" }) -join ';') }
$n17 = @(@('Course 3000 (1991)(Vitesse)(Disk 1 of 2).adf', ''), @('ZipNZap_Disk1.ipf', "Zip 'n' Zap (1993)(Editeur Fictif)[0749]"), @('Tennis Pro (1990)(Balle)(fr)[cr Groupe].ipf', ''), @('jeu_d2.adf', ''), @('Balle (1992)(BALLE).adf', ''))
$withP = @(foreach ($p in $n17) { Get-BjDump (Get-LibNameInfo $p[0] $p[1]) }) + @(Get-BjDump $rA) + @(Get-BjDump $rC)
$keepP = $script:LibStrPool; $script:LibStrPool = $null; $script:LibRecCache = @{}
$noP = @(foreach ($p in $n17) { Get-BjDump (Get-LibNameInfo $p[0] $p[1]) }) + @(Get-BjDump (Get-LibRecord 'Jeux\Course 3000 (1991)(Vitesse)(Disk 1 of 2).adf' 901120 'image')) + @(Get-BjDump (Get-LibRecord 'Autres\Tennis Pro (1990)(Balle)(fr)[cr Groupe].ipf' 1000 'image'))
$script:LibStrPool = $keepP
$sameV = (($withP -join "`n") -ceq ($noP -join "`n")) -and $withP.Count -eq 7
# Pend pose a la creation (une cle ajoutee ensuite agrandissait la table) ; table videe quand le dossier change
$pend = $rA.ContainsKey('Pend') -and $rA.Pend -eq $false -and $rA.Count -eq 13
$before = $script:LibStrPool.Count
$keepRoot = $script:LibRoot
Set-LibResults (Join-Path $bib 'ailleurs') $null @()
$after = $script:LibStrPool.Count
$script:LibRoot = $keepRoot
Chk 'G17' ($notShared.Count -eq 0 -and $shareR -and $apart -and $sameV -and $pend -and $before -gt 0 -and $after -eq 0) "deux disquettes d un jeu : champs non partages [$($notShared -join ',')], dossier, jeu de disquettes et extension partages ($shareR), autre jeu a part ($apart) ; memes valeurs avec et sans la table, $($withP.Count) fiches et analyses ($sameV) ; Pend des la creation, 13 cles ($pend) ; table : $before texte(s), $after apres un changement de dossier"
$script:LibRecCache = @{}
Invoke-BjSearch '' $true

'--- G18. memoire, etape 2 : fiches compactes, memes valeurs et memes acces que les tables (12.13)'
# Empreinte de la Bibliotheque d essai : jeux, colonnes, puis chaque fiche cle par cle (valeur et type ; « Item », la ligne
# de la liste : presence seule)
function Get-BjDump2($h) {
    return (@(@($h.Keys) | Sort-Object | ForEach-Object {
        $bjV = $h[$_]
        if ($_ -ceq 'Item') { $bjV = [bool]$bjV }
        elseif ($null -eq $bjV) { $bjV = '<nul>' }
        elseif ($bjV -is [array]) { $bjV = '@(' + ($bjV -join ',') + ')' }
        elseif ($bjV -is [System.Collections.IDictionary]) { $bjV = '{' + (Get-BjDump2 $bjV) + '}' }
        else { $bjV = "$($bjV.GetType().Name):$bjV" }
        "$_=$bjV" }) -join ';')
}
function Get-BjLibPrint {
    $script:LibRecCache = @{}; $script:LibStrPool.Clear()
    Invoke-BjSearch '' $true
    Invoke-BjWork
    $bjO = New-Object System.Collections.Generic.List[string]
    foreach ($bjG in $script:LibGames) {
        $bjS = Get-LibGameSummary $bjG
        $bjO.Add("JEU $($bjG.Title) | $($bjS.Disks) | $($bjS.Fmt) | $($bjS.Langs) | $($bjS.State) | $($bjS.Images) | $($bjG.Recs.Count)")
        foreach ($bjR in $bjG.Recs) { $bjO.Add('  ' + (Get-BjDump2 $bjR)) }
    }
    return ($bjO -join "`n")
}
$bjPrint0 = Get-BjLibPrint
$bjTab0 = ($script:LibGames[0].Recs[0] -is [hashtable] -and $script:LibGames[0].Recs[0].Info -is [hashtable] -and $null -eq $script:LibRecSchema)
# Bloc C# de la Bibliotheque (030) et schemas (040), tels qu ils sont dans les modules, par un fichier de travail
$bjTk = $null; $bjEr = $null
$bj030 = [System.Management.Automation.Language.Parser]::ParseFile((Get-BjMod '030'), [ref]$bjTk, [ref]$bjEr)
$bjAdd = @($bj030.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class FastIndex*' }, $true))
$bjSch = @(Get-BjStatements '040' | Where-Object { $_ -match '^if \(\$script:FastIndexOk\) \{' -and $_ -match 'LibRecSchema' })
if ($bjAdd.Count -ne 1 -or $bjSch.Count -ne 1) { throw "bloc C# de la Bibliotheque : $($bjAdd.Count) ; instruction des schemas : $($bjSch.Count)" }
$bjGen = Join-Path $here 'gen-bj-fiches.ps1'
[System.IO.File]::WriteAllText($bjGen, ($bjAdd[0].Extent.Text + "`r`n" + $bjSch[0] + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
$script:FastIndexOk = $true
. $bjGen
$script:FastIndexOk = $false
Remove-Item -LiteralPath $bjGen -Force
$bjPrint1 = Get-BjLibPrint
$bjR0 = $script:LibGames[0].Recs[0]
$bjN0 = @($bjPrint0 -split "`n").Count
Chk 'G18a' ($bjTab0 -and $null -ne $script:LibRecSchema -and $null -ne $script:LibInfoSchema -and $bjR0 -is [GwRec] -and $bjR0.Info -is [GwRec] -and $bjPrint1 -ceq $bjPrint0 -and $bjN0 -gt 30 -and $script:LibRecSchema.Names.Length -eq 13 -and $script:LibInfoSchema.Names.Length -eq 29) "Bibliotheque d essai : $bjN0 lignes d empreinte (jeux, colonnes, fiches cle par cle, valeurs et types) identiques avec des tables et avec des fiches compactes ($($bjPrint1 -ceq $bjPrint0)) ; fiche et analyse du nom compactes ; schemas de 13 et 29 cles"

# G18b : une fiche compacte se lit et s ecrit comme une table
$bjS3 = [GwSchema]::new([string[]]@('Un', 'Deux', 'Trois'))
$bjF = [GwRec]::From($bjS3, @{ Un = 1; Deux = 'b'; Autre = @(1, 2) })
$bjB = [ordered]@{}
$bjB['lecture par point et par indice, casse indifferente'] = ($bjF.Un -eq 1 -and $bjF['Deux'] -ceq 'b' -and $bjF.deux -ceq 'b' -and $bjF['UN'] -eq 1 -and $bjF.Un -is [int])
$bjB['cle du schema non posee : nulle et non comptee'] = ($null -eq $bjF.Trois -and -not $bjF.ContainsKey('Trois') -and $bjF.Count -eq 3)
$bjB['cle hors du schema gardee'] = ($bjF.ContainsKey('Autre') -and @($bjF.Autre).Count -eq 2 -and $bjF.Autre[1] -eq 2 -and $bjF.Contains('autre'))
$bjB['cle inconnue : nulle'] = ($null -eq $bjF.Inconnue -and $null -eq $bjF['Inconnue'] -and -not $bjF.ContainsKey('Inconnue') -and -not $bjF.Contains('Inconnue'))
$bjF.Trois = $null; $bjF.Nouveau = 'n'; $bjF['Un'] = 10
$bjB['ecriture : cle du schema posee a nul comptee, cle ajoutee apres coup, valeur remplacee'] = ($bjF.ContainsKey('Trois') -and $null -eq $bjF.Trois -and $bjF.Nouveau -ceq 'n' -and $bjF.Un -eq 10 -and $bjF.Count -eq 5)
$bjB['cles : celles du schema dans son ordre, puis les autres'] = ((@($bjF.Keys | Select-Object -First 3) -join ',') -ceq 'Un,Deux,Trois' -and (@($bjF.Keys | Sort-Object) -join ',') -ceq 'Autre,Deux,Nouveau,Trois,Un' -and @($bjF.Values).Count -eq 5 -and @($bjF.GetEnumerator() | ForEach-Object { $_.Key }).Count -eq 5)
$bjC = $bjF.Clone(); $bjC.Un = 99; $bjC.Nouveau = 'z'; $bjC.Encore = 1
$bjB['copie independante'] = ($bjC -is [GwRec] -and $bjF.Un -eq 10 -and $bjF.Nouveau -ceq 'n' -and -not $bjF.ContainsKey('Encore') -and $bjC.Un -eq 99 -and $bjC.Count -eq 6 -and $bjC.Deux -ceq 'b' -and $null -eq $bjC.Trois -and $bjC.ContainsKey('Trois') -and $bjC.Autre[1] -eq 2)
$bjF.Remove('Deux'); $bjF.Remove('Autre'); $bjF.Remove('Absente')
$bjB['retrait'] = (-not $bjF.ContainsKey('Deux') -and $null -eq $bjF.Deux -and -not $bjF.ContainsKey('Autre') -and $bjF.Count -eq 3)
$bjN = 0; foreach ($bjX in $bjF) { $bjN++ }
$bjB['un seul objet pour foreach, le pipeline et @()'] = ($bjN -eq 1 -and @($bjF).Count -eq 1 -and @($bjF | ForEach-Object { $_ }).Count -eq 1 -and [object]::ReferenceEquals(@($bjF | ForEach-Object { $_ })[0], $bjF))
$bjB['vraie meme vide, dictionnaire sans etre une Hashtable'] = ([bool]$bjF -and [bool]([GwRec]::new($bjS3)) -and $bjF -is [System.Collections.IDictionary] -and $bjF -isnot [hashtable])
$bjJ = ConvertTo-Json $bjF -Compress
$bjB['ConvertTo-Json : ses cles'] = ($bjJ -match '"Un":10' -and $bjJ -match '"Nouveau":"n"' -and $bjJ -match '"Trois":null')
$bjErrs = @()
foreach ($bjT in @({ [GwSchema]::new([string[]]@()) }, { [GwSchema]::new([string[]]@(1..33 | ForEach-Object { "k$_" })) }, { [GwSchema]::new([string[]]@('a', 'A')) }, { [GwRec]::new($null) }, { $bjF.Add('Un', 2) })) { try { [void](& $bjT); $bjErrs += 'accepte' } catch { $bjErrs += 'refuse' } }
$bjF.Add('Plus', 7); $bjS32 = [GwSchema]::new([string[]]@(1..32 | ForEach-Object { "k$_" })); $bjF32 = [GwRec]::new($bjS32); $bjF32.k32 = 'fin'; $bjF32.k1 = 'debut'
$bjB['refus : schema vide, de 33 cles, cles en double, schema absent, Add d une cle presente ; 32 cles admises'] = (($bjErrs -join ',') -ceq 'refuse,refuse,refuse,refuse,refuse' -and $bjF.Plus -eq 7 -and $bjF32.k32 -ceq 'fin' -and $bjF32.k1 -ceq 'debut' -and $bjF32.Count -eq 2 -and -not $bjF32.ContainsKey('k31'))
$bjF.Clear()
$bjB['Clear'] = ($bjF.Count -eq 0 -and $null -eq $bjF.Un -and @($bjF.Keys).Count -eq 0)
# textes partages a la creation : texte deja connu, la fiche prend l exemplaire de la table ; sinon la table prend le sien
$bjPool = New-Object System.Collections.Hashtable ([System.StringComparer]::Ordinal)
$bjT1a = [string]::new([char[]]'texte'); $bjT1b = [string]::new([char[]]'texte'); $bjT2 = [string]::new([char[]]'Texte'); $bjT3 = [string]::new([char[]]'libre')
$bjPk = [string[]]@('Un', 'Deux', 'Absente')
$bjP1 = [GwRec]::From($bjS3, @{ Un = $bjT1a; Deux = ''; Trois = $bjT3 }, $bjPool, $bjPk)
$bjP2 = [GwRec]::From($bjS3, @{ Un = $bjT1b; Deux = 12; Trois = [string]::new([char[]]'libre') }, $bjPool, $bjPk)
$bjP3 = [GwRec]::From($bjS3, @{ Un = $bjT2 }, $bjPool, $bjPk)
$bjP4 = [GwRec]::From($bjS3, @{ Un = [string]::new([char[]]'texte') }, $null, $bjPk)
$bjP5 = [GwRec]::From($bjS3, @{ Un = [string]::new([char[]]'texte') }, $bjPool, $null)
$bjB['textes partages a la creation : par valeur, casse comprise, pour les seules cles nommees ; texte vide, valeur d un autre type, cle absente, table ou cles non donnees : rien'] = (
    -not [object]::ReferenceEquals($bjT1a, $bjT1b) -and [object]::ReferenceEquals($bjP1.Un, $bjT1a) -and [object]::ReferenceEquals($bjP2.Un, $bjT1a) -and [object]::ReferenceEquals($bjP3.Un, $bjT2) -and
    -not [object]::ReferenceEquals($bjP1.Trois, $bjP2.Trois) -and $bjP2.Trois -ceq 'libre' -and $bjP1.Deux -ceq '' -and $bjP2.Deux -eq 12 -and $bjP2.Deux -is [int] -and $bjPool.Count -eq 2 -and
    -not $bjP1.ContainsKey('Absente') -and $bjP1.Count -eq 3 -and -not [object]::ReferenceEquals($bjP4.Un, $bjT1a) -and -not [object]::ReferenceEquals($bjP5.Un, $bjT1a) -and $bjP4.Un -ceq 'texte' -and $bjP5.Un -ceq 'texte')
$bjBBad = @($bjB.Keys | Where-Object { -not $bjB[$_] })
Chk 'G18b' ($bjBBad.Count -eq 0) "fiche compacte : $(@($bjB.Keys) -join ' ; ') (en defaut : $(if ($bjBBad.Count) { $bjBBad -join ' | ' } else { 'aucun' }))"

# G18c : textes toujours partages entre les fiches (G17), Pend et le nombre de cles, fiche gardee en cache, cle ajoutee
# apres coup ; sans schema (bloc C# non compile) : des tables, comme avant
$script:LibRecCache = @{}; $script:LibStrPool.Clear()
$bjA = Get-LibRecord 'Jeux\Course 3000 (1991)(Vitesse)(Disk 1 of 2).adf' 901120 'image'
$bjB2 = Get-LibRecord 'Jeux\Course 3000 (1991)(Vitesse)(Disk 2 of 2).adf' 901120 'image'
$bjNot = @($kShared | Where-Object { -not [object]::ReferenceEquals($bjA.Info[$_], $bjB2.Info[$_]) })
$bjSame = [object]::ReferenceEquals((Get-LibRecord 'Jeux\Course 3000 (1991)(Vitesse)(Disk 1 of 2).adf' 901120 'image'), $bjA)
$bjA.Essai = 5; $bjA.Info.Essai = 'x'; $bjA.StateText = 'vu'; $bjA.Pend = $true
$bjC1 = ($bjA -is [GwRec] -and $bjNot.Count -eq 0 -and [object]::ReferenceEquals($bjA.RelDir, $bjB2.RelDir) -and [object]::ReferenceEquals($bjA.SetId, $bjB2.SetId) -and $bjSame -and $bjA.ContainsKey('Pend') -and $bjA.Pend -eq $true -and $bjB2.Pend -eq $false -and
          $null -eq $bjB2.Item -and $null -eq $bjB2['Item'] -and $bjB2.ContainsKey('Item') -and $bjB2.Count -eq 13 -and $bjB2.Info.Count -eq 29 -and $bjA.Essai -eq 5 -and $bjA.Count -eq 14 -and $bjA.Info.Essai -ceq 'x' -and $bjA.StateText -ceq 'vu' -and $bjA.Size -is [long] -and $bjA.Info.Title -ceq 'Course 3000' -and (Get-LibDiskText $bjB2.Info) -ceq '2/2')
$bjKeep = @($script:LibRecSchema, $script:LibInfoSchema); $script:LibRecSchema = $null; $script:LibInfoSchema = $null; $script:LibRecCache = @{}
$bjT1 = Get-LibRecord 'Jeux\Course 3000 (1991)(Vitesse)(Disk 1 of 2).adf' 901120 'image'
$script:LibRecSchema = $bjKeep[0]; $script:LibInfoSchema = $bjKeep[1]; $script:LibRecCache = @{}
Chk 'G18c' ($bjC1 -and $bjT1 -is [hashtable] -and $bjT1.Info -is [hashtable]) "fiches compactes : champs non partages entre deux disquettes d un jeu [$($bjNot -join ',')], dossier et jeu de disquettes partages, fiche rendue par le cache ($bjSame), 13 et 29 cles, cle ajoutee apres coup admise ($bjC1) ; sans schema : des tables"
$script:LibRecCache = @{}; $script:LibStrPool.Clear()

'--- G19. tri de la liste des jeux par colonne, affichage « Details » (12.13)'
function Get-BjHeads { return (@($lvGames.Columns | ForEach-Object { $_.Text }) -join '|') }
function Get-BjIx([string]$title) { return [Array]::IndexOf($script:LibGames, (Get-BjGame $title)) }
function Test-BjOrder([scriptblock]$val, [bool]$desc) {
    # Liste dans l ordre de la valeur rendue par $val (croissant, ou decroissant), et dans l ordre des titres a valeur egale
    for ($i = 1; $i -lt $script:LibGames.Length; $i++) {
        $a = & $val $script:LibGames[$i - 1]; $b = & $val $script:LibGames[$i]
        $c = [string]::CompareOrdinal([string]$a, [string]$b); if ($desc) { $c = -$c }
        if ($c -gt 0 -or ($c -eq 0 -and $bsRank[[string]$script:LibGames[$i - 1].Title] -gt $bsRank[[string]$script:LibGames[$i].Title])) { return $false }
    }
    return $true
}
$script:BjDat = ''
Set-LibView 'details'
Invoke-BjSearch '' $true
$bsHead0 = Get-BjHeads; $bsOrder0 = Get-BjTitles; $bsN = $script:LibGames.Length
$bsRank = @{}; for ($i = 0; $i -lt $bsN; $i++) { $bsRank[[string]$script:LibGames[$i].Title] = $i }      # rang dans l ordre des titres
$bsW1 = $lvGames.Columns[1].Width
$lvGames.SelectedIndices.Clear(); [void]$lvGames.SelectedIndices.Add((Get-BjIx 'Grand Prix 2'))
$bsDisk = { param($g) ([int](Get-LibGameSummary $g).Disks).ToString('D5') }
Set-LibGameSort 1
$bsA1 = (Test-BjOrder $bsDisk $false); $bsT1 = Get-BjTitles
$bsSel = ($lvGames.SelectedIndices.Count -eq 1 -and [int]$lvGames.SelectedIndices[0] -eq (Get-BjIx 'Grand Prix 2') -and [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Grand Prix 2')))
$bsChain1 = ((Get-BjIx 'Tour de garde') -lt (Get-BjIx 'Grand Prix 2') -and (Get-BjIx 'Grand Prix 2') -lt (Get-BjIx 'Expedition polaire') -and (Get-BjIx 'Expedition polaire') -lt (Get-BjIx 'Quete du Dragon, La'))
Chk 'G19a' ($bsHead0 -ceq 'Jeu|Disquettes|Format|Langues|État' -and $bsN -ge 10 -and (Get-BjHeads) -ceq 'Jeu|Disquettes ▲|Format|Langues|État' -and $bsA1 -and $bsChain1 -and $bsT1 -cne $bsOrder0 -and $bsSel -and $script:LibGameSort.Applied -and $script:LibGameSort.Pos -eq -1 -and $lvGames.Columns[1].Width -ge $bsW1) "clic sur « Disquettes » : en-tetes « $(Get-BjHeads) », $bsN jeux par nombre croissant de disquettes ($bsA1), dans l ordre des titres a nombre egal (une, « Tour de garde » ; deux, « Grand Prix 2 » ; trois, « Expedition polaire » puis « Quete du Dragon, La » : $bsChain1) ; le jeu choisi le reste a son nouveau rang ($bsSel)"
Set-LibGameSort 1
$bsD1 = (Test-BjOrder $bsDisk $true)
$bsChain2 = ((Get-BjIx 'Expedition polaire') -lt (Get-BjIx 'Quete du Dragon, La') -and (Get-BjIx 'Quete du Dragon, La') -lt (Get-BjIx 'Grand Prix 2') -and (Get-BjIx 'Grand Prix 2') -lt (Get-BjIx 'Tour de garde'))
Chk 'G19b' ((Get-BjHeads) -ceq 'Jeu|Disquettes ▼|Format|Langues|État' -and $bsD1 -and $bsChain2 -and $script:LibGameSort.Applied) "second clic : « $(Get-BjHeads) », nombre decroissant ($bsD1), toujours l ordre des titres a nombre egal ($bsChain2)"
# G19c et G19f : les blocs INFO des trois IPF ne sont pas lus (etat « … ») : le tri par « Etat » demande leur lecture et
# ne s applique qu a sa fin
$script:LibIpfCache = @{}; Stop-LibWork
foreach ($bsG in $script:LibGameList) { $bsG.Sum = $null; $bsG.Item = $null }
Set-LibGameSort 4
$bsAsk = @($script:LibWork.ToArray() | Where-Object { $_.T -eq 'ipf' } | ForEach-Object { [string]$_.Rec.Name }) -join ','
$bsHold = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)/$($script:LibGameSort.Wait)"; $bsHoldT = Get-BjTitles; $bsHoldTxt = [string]$lblLibCount.Text
$bsStill = "$(Step-LibGameSort 100)/$($script:LibGameSort.Pos)/$($script:LibGameSort.Applied)"     # lectures pas finies : le tri attend
# Autre colonne pendant cette attente : triee aussitot, sans attendre ces lectures ; retour a « Etat » : les lectures,
# deja demandees et pas finies, sont de nouveau attendues
Set-LibGameSort 1; $bsOther = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)/$([bool]$script:LibGameSort.Wait)"
Set-LibGameSort 4; $bsAgain = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)/$([bool]$script:LibGameSort.Wait)/$(Get-BjHeads)"
# Blocs « lus » comme en G3d (le vrai lecteur trouverait ces faux fichiers illisibles) : structure SPS, sauf « Corail »
foreach ($w in @($script:LibWork.ToArray())) {
    if ($w.T -ne 'ipf') { continue }
    $script:LibIpfCache[(Get-LibIpfKey $w.Rec)] = @{ Kind = $(if ($w.Rec.Name -match 'Corail') { 'user' } else { 'sps' }); DiskNumber = 0 }
    Update-LibRowState $w.Rec
}
$script:LibWork.Clear()
$bsPass = @(); for ($i = 0; $i -lt 5; $i++) { $bsM = Step-LibGameSort 100; $bsPass += "$bsM/$($script:LibGameSort.Pos)"; if (-not $bsM) { break } }
$bsIpfSt = "$((Get-BjSum 'Jardin secret').State)|$((Get-BjSum 'Jardin secret').Rank)|$((Get-BjSum 'Operation Corail').State)|$((Get-BjSum 'Operation Corail').Rank)"
$bsChainF = ((Get-BjIx 'Jardin secret') -eq 0 -and (Get-BjIx 'Course 3000') -eq 1 -and (Get-BjIx 'Operation Corail') -eq 2)
$bsStates = "$((Get-BjSum 'Course 3000').State)/$((Get-BjSum 'Quete du Dragon, La').State)/$((Get-BjSum 'Zone interdite').State)/$((Get-BjSum 'Echecs Maitre').State)/$((Get-BjSum 'Tennis Pro').State)"
$bsRk = { param($g) $s = Get-LibGameSummary $g; ([int]$s.Rank).ToString('D2') + ([string]$s.State).ToLowerInvariant() }
$bsA4 = (Test-BjOrder $bsRk $false)
$bsChain4 = ((Get-BjIx 'Course 3000') -lt (Get-BjIx 'Quete du Dragon, La') -and (Get-BjIx 'Quete du Dragon, La') -lt (Get-BjIx 'Zone interdite') -and (Get-BjIx 'Zone interdite') -lt (Get-BjIx 'Echecs Maitre') -and (Get-BjIx 'Echecs Maitre') -lt (Get-BjIx 'Tennis Pro') -and (Get-BjIx 'Tennis Pro') -eq ($bsN - 1))
Chk 'G19c' ((Get-BjHeads) -ceq 'Jeu|Disquettes|Format|Langues|État ▲' -and $bsStates -ceq '[!]//[cr XYZ]/[m]/[b]' -and $bsA4 -and $bsChain4 -and $lvGames.Columns[1].Width -eq $bsW1 -and (Get-BjSum 'Course 3000').Rank -eq 3 -and (Get-BjSum 'Tennis Pro').Rank -eq 8) "clic sur « Etat » : « $(Get-BjHeads) », largeur de « Disquettes » rendue ; du meilleur etat au pire ($bsStates) : image verifiee, sans mention, copies modifiees (par leur texte), image defectueuse a la fin ($bsChain4)"
Chk 'G19f' ($bsAsk -ceq 'JardinSecret_Disk1.ipf,JardinSecret_Disk2.ipf,OperationCorail.ipf' -and $bsHold -ceq "False/$bsN/True" -and $bsHoldT -ceq $bsOrder0 -and $bsHoldTxt -match "tri $bsN/$bsN" -and $bsStill -ceq "True/$bsN/False" -and $bsOther -ceq 'True/-1/False' -and $bsAgain -ceq "False/$bsN/True/Jeu|Disquettes|Format|Langues|État ▲" -and ($bsPass -join ' ') -ceq 'True/0 False/-1' -and $script:LibGameSort.Applied -and -not $script:LibGameSort.Wait -and $bsIpfSt -ceq 'SPS|2|utilisateur|4' -and $bsChainF -and [string]$lblLibCount.Text -notmatch 'tri ') "tri par « Etat », blocs INFO de trois IPF pas encore lus : lectures demandees ($bsAsk), liste laissee dans l ordre des titres ($bsHold, compteur « $bsHoldTxt »), encore au tour suivant ($bsStill) ; autre colonne entre-temps : triee aussitot ($bsOther), puis « Etat » de nouveau en attente ($bsAgain) ; lectures finies : nouveau passage puis tri ($($bsPass -join ' ')), structure SPS en tete, IPF utilisateur apres l image verifiee ($bsIpfSt, $bsChainF)"
# G19d : tri propre a l affichage « Details » ; nouvelle recherche ; colonnes calculees par tranches avant le tri
$bsT4 = Get-BjTitles
Set-LibView 'large'; $bsLarge = Get-BjTitles; $bsLargeSt = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)"
Set-LibView 'details'; $bsBackSt = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)"; $bsBackT = Get-BjTitles
$bsMore0 = Step-LibGameSort 100
$bsBack2 = Get-BjTitles
Invoke-BjSearch '' $true
$bsNew = "$(Get-BjTitles)" -ceq $bsT4 -and $script:LibGameSort.Applied
Clear-LibGames; $bsClr = [int]$script:LibGameSort.Pos      # liste videe : tri a preparer de nouveau
Invoke-BjSearch '' $true
# 40 jeux d essai ajoutes (52 jeux) : tranches de 16 jeux avec un budget nul ; analyse des noms en cours : rien
$bsSrc = Get-BjGame 'Grand Prix 2'
for ($i = 0; $i -lt 40; $i++) {
    $bsG = @{ Key = ('zz essai {0:D2}' -f $i); Title = ('Zz essai {0:D2}' -f $i); Sort = ('zz essai {0:D2}' -f $i); Recs = $bsSrc.Recs; Sum = $null; Item = $null; Slot = -1; CoverAsked = $false }
    $script:LibGameByKey[$bsG.Key] = $bsG; $script:LibGameKeys.Add($bsG.Sort + [char]1 + $bsG.Key); $script:LibGameList.Add($bsG); $bsRank[$bsG.Title] = 100 + $i
}
foreach ($bsG in $script:LibGameList) { $bsG.Sum = $null; $bsG.Item = $null }
$script:LibGameSort.Pos = 0; Update-LibGameList -Force
$bsWait = "$($script:LibGameSort.Applied)/$($script:LibGames.Length)/$($script:LibGames[0].Title)"
$bsScanPos = $script:LibScan.Pos; $script:LibScan.Pos = 0
$bsScan = "$(Step-LibGameSort 0)/$($script:LibGameSort.Pos)"
$script:LibScan.Pos = $bsScanPos
$bsSteps = @(); $bsTxt = ''
for ($i = 0; $i -lt 10; $i++) { $bsM = Step-LibGameSort 0; $bsSteps += "$bsM/$($script:LibGameSort.Pos)"; if ($i -eq 0) { $bsTxt = [string]$lblLibCount.Text; $bsMid = [bool]$script:LibGameSort.Applied }; if (-not $bsM) { break } }
$bsEnd = (Test-BjOrder $bsRk $false) -and $script:LibGameSort.Applied -and $script:LibGames.Length -eq ($bsN + 40) -and @($script:LibGameList | Where-Object { -not $_.Sum }).Count -eq 0
Chk 'G19d' ($bsLarge -ceq $bsOrder0 -and $bsLargeSt -ceq 'False/-1' -and $bsBackSt -ceq 'False/0' -and $bsBackT -ceq $bsOrder0 -and -not $bsMore0 -and $bsBack2 -ceq $bsT4 -and $bsNew -and $bsClr -eq 0 -and $bsWait -ceq "False/$($bsN + 40)/1943 Escadrille" -and $bsScan -ceq 'True/0' -and ($bsSteps -join ' ') -ceq 'True/16 True/32 True/48 False/-1' -and $bsTxt -match 'tri 16/52' -and -not $bsMid -and $bsEnd -and [string]$lblLibCount.Text -notmatch 'tri ') "grandes icones : ordre des titres ($bsLargeSt) ; retour aux details : tri a preparer ($bsBackSt), puis applique ; nouvelle recherche : liste triee d emblee ($bsNew) ; 52 jeux aux colonnes inconnues : ordre des titres d ici la ($bsWait), rien pendant l analyse des noms ($bsScan), tranches $($bsSteps -join ' ') avec « tri 16/52 » au compteur, liste triee a la fin ($bsEnd)"
# G19e : colonne « Jeu » : ordre des titres, puis inverse, sans colonne a calculer
Invoke-BjSearch '' $true
Set-LibGameSort 0; $bsJ1 = "$(Get-BjHeads)"; $bsJ1T = Get-BjTitles; $bsJ1St = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)"
foreach ($bsG in $script:LibGameList) { $bsG.Sum = $null; $bsG.Item = $null }
Set-LibGameSort 0; $bsJ2 = "$(Get-BjHeads)"; $bsJ2T = Get-BjTitles
$bsRev = @($bsOrder0 -split ' \| '); [Array]::Reverse($bsRev)
$bsNoSum = @($script:LibGameList | Where-Object { $_.Sum }).Count
Set-LibGameSort 9; $bsBadCol = Get-BjHeads
# nombre de disquettes compare en nombre (9 avant 10), jeu sans image de disquette (colonne vide) d abord
$script:LibGameSort.Col = 1; $script:LibGameSort.Desc = $false
$bsK = Get-LibGameSortKeys ([string[]]@('b', 'a', 'c')) @(@{ Sum = @{ Disks = '10' } }, @{ Sum = @{ Disks = '9' } }, @{ Sum = @{ Disks = '' } })
$bsNum = ([string]::CompareOrdinal($bsK[2], $bsK[1]) -lt 0 -and [string]::CompareOrdinal($bsK[1], $bsK[0]) -lt 0)
$script:LibGameSort = @{ Col = -1; Desc = $false; Pos = -1; Applied = $false }
for ($i = 0; $i -lt $lvGames.Columns.Count; $i++) { $lvGames.Columns[$i].Text = $script:LibGameColTitles[$i] }
Invoke-BjSearch '' $true
Chk 'G19e' ($bsJ1 -ceq 'Jeu ▲|Disquettes|Format|Langues|État' -and $bsJ1T -ceq $bsOrder0 -and $bsJ1St -ceq 'False/-1' -and $bsJ2 -ceq 'Jeu ▼|Disquettes|Format|Langues|État' -and $bsJ2T -ceq ($bsRev -join ' | ') -and $bsNoSum -eq 0 -and $bsBadCol -ceq $bsJ2 -and $bsNum -and (Get-BjTitles) -ceq $bsOrder0 -and (Get-BjHeads) -ceq $bsHead0) "clic sur « Jeu » : « $bsJ1 », ordre des titres ; second clic : « $bsJ2 », ordre inverse exact, sans calculer les colonnes d aucun jeu ($bsNoSum) ; colonne inconnue : rien ; disquettes comparees en nombre, 9 avant 10 ($bsNum) ; etat de depart : ordre des titres"
# G19g : nouvelle recherche avec le tri par « Etat » demande et des etats a lire : une seule lecture demandee d avance
# (LibSortAhead a 1), lectures reelles (Step-LibWork : ces faux IPF sont illisibles), tri a la fin
Set-LibGameSort 4
$script:LibIpfCache = @{}; $script:LibSortAhead = 1
Invoke-BjSearch '' $true
$bgIx = $script:LibGameList.IndexOf((Get-BjGame 'Operation Corail'))
$bgA = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)/$($script:LibGameSort.Wait)"
$bgAsk = @($script:LibWork.ToArray() | Where-Object { $_.T -eq 'ipf' } | ForEach-Object { [string]$_.Rec.Name }) -join ','
$bgLog = @()
for ($i = 0; $i -lt 8; $i++) { Invoke-BjWork; $bgM = Step-LibGameSort 100; $bgLog += "$bgM/$($script:LibGameSort.Pos)/$($script:LibWork.Count)"; if (-not $bgM) { break } }
$bgSt = "$((Get-BjSum 'Jardin secret').State)|$((Get-BjSum 'Jardin secret').Rank)|$((Get-BjSum 'Jardin secret').Pending)|$((Get-BjSum 'Operation Corail').Rank)"
$bgEnd = ((Test-BjOrder $bsRk $false) -and $script:LibGameSort.Applied -and (Get-BjIx 'Quete du Dragon, La') -lt (Get-BjIx 'Jardin secret') -and (Get-BjIx 'Jardin secret') -lt (Get-BjIx 'Operation Corail') -and (Get-BjIx 'Operation Corail') -lt (Get-BjIx 'Zone interdite'))
$script:LibSortAhead = 64; $script:LibIpfCache = @{}
$script:LibGameSort = @{ Col = -1; Desc = $false; Pos = -1; Applied = $false; Wait = $false }
for ($i = 0; $i -lt $lvGames.Columns.Count; $i++) { $lvGames.Columns[$i].Text = $script:LibGameColTitles[$i] }
Invoke-BjSearch '' $true
Chk 'G19g' ($bgIx -gt 0 -and $bgA -ceq "False/$bgIx/True" -and $bgAsk -ceq 'JardinSecret_Disk1.ipf,JardinSecret_Disk2.ipf' -and ($bgLog -join ' ') -ceq "True/$bsN/1 True/0/0 False/-1/0" -and $bgSt -ceq '?|6|False|6' -and $bgEnd -and (Get-BjTitles) -ceq $bsOrder0) "nouvelle recherche, tri par « Etat » demande, une lecture d avance : la preparation s arrete au jeu suivant qui en demande ($bgA, lectures $bgAsk) ; lectures reelles puis tranches $($bgLog -join ' ') ; blocs INFO illisibles ($bgSt) ranges apres les jeux sans mention et avant les copies modifiees ($bgEnd)"
# G19h (seconde revue de la rc1) : « Originaux seulement » avec une liste de reference, tri par « Etat » demande : les
# fiches a identifier sont masquees et la liste est vide a la fin de l analyse des noms. Le tri attend la fin des
# identifications, demande les blocs INFO des jeux arrives entre-temps, et ne s applique qu apres leur lecture
$bhRoms = @()
foreach ($bhR in 'Jardin secret (1991)(Lagon)[0123]\JardinSecret_Disk1.ipf', 'Jardin secret (1991)(Lagon)[0123]\JardinSecret_Disk2.ipf', 'Operation Corail (1992)(Lagon)[0456]\OperationCorail.ipf') {
    $bhP = Join-Path $bib "$O\$bhR"; $bhName = [System.IO.Path]::GetFileName($bhP)
    $bhRoms += "game (`n`tname `"$([System.IO.Path]::GetFileNameWithoutExtension($bhP))`"`n`trom ( name $bhName size $(([System.IO.FileInfo]$bhP).Length) crc $(Get-LibFileCrc32 $bhP) )`n)`n"
}
[System.IO.File]::WriteAllText($dat, ("clrmamepro (`n`tname `"Liste d essai`"`n`tversion 2`n)`n`n" + ($bhRoms -join "`n")), (New-Object System.Text.UTF8Encoding($false)))
$script:BjDat = $dat
$script:LibDat = $null; $script:LibDatState = @{}; $script:LibDatZip = @{}; $script:LibIpfCache = @{}
$bhDatOk = [bool](Get-LibDat)
$script:LibWorkMax = 0
Set-LibGameSort 4
$chkLibOrig.Checked = $true
Complete-BjScan
$bh0 = "$($script:LibGames.Length)/$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)/$($script:LibGameSort.Wait)/$([int]($script:LibScan.Pending -ge 3))/$(@($script:LibWork.ToArray() | Where-Object { $_.T -ne 'dat' }).Count)"
$bh0Txt = [string]$lblLibCount.Text
$bhM0 = "$(Step-LibGameSort 100)/$($script:LibGameSort.Pos)/$($script:LibGameSort.Wait)"      # identifications pas finies : le tri attend
# Autre colonne pendant cette attente : triee aussitot ; retour a « Etat » : les identifications sont de nouveau attendues
Set-LibGameSort 1; $bhOther = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)/$([bool]$script:LibGameSort.Wait)"
Set-LibGameSort 4; $bhAgain = "$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)/$([bool]$script:LibGameSort.Wait)"
Invoke-BjWork                                   # identifications reelles (CRC-32) : les deux jeux arrivent
$bh1 = "$(Get-BjTitles)/$($script:LibGameSort.Applied)/$($script:LibGameSort.Pos)/$($script:LibScan.Pending)/$($script:LibWork.Count)"
$bhM1 = Step-LibGameSort 100                    # jeux arrives : leurs blocs INFO sont demandes
$bhAsk = @($script:LibWork.ToArray() | Where-Object { $_.T -eq 'ipf' } | ForEach-Object { [string]$_.Rec.Name }) -join ','
$bh2 = "$bhM1/$($script:LibGameSort.Pos)/$($script:LibGameSort.Wait)/$($script:LibGameSort.Applied)"; $bh2Txt = [string]$lblLibCount.Text
# Blocs « lus » comme en G19f : structure SPS pour « Corail », IPF utilisateur pour les deux autres
foreach ($w in @($script:LibWork.ToArray())) {
    if ($w.T -ne 'ipf') { continue }
    $script:LibIpfCache[(Get-LibIpfKey $w.Rec)] = @{ Kind = $(if ($w.Rec.Name -match 'Corail') { 'sps' } else { 'user' }); DiskNumber = 0 }
    Update-LibRowState $w.Rec
}
$script:LibWork.Clear()
$bhPass = @(); for ($i = 0; $i -lt 5; $i++) { $bhM = Step-LibGameSort 100; $bhPass += "$bhM/$($script:LibGameSort.Pos)"; if (-not $bhM) { break } }
$bh3 = "$(Get-BjTitles)/$($script:LibGameSort.Applied)/$((Get-BjSum 'Operation Corail').Rank)/$((Get-BjSum 'Jardin secret').Rank)"
$bh3Txt = [string]$lblLibCount.Text
# Garde : une fiche restee en attente sans lecture en file ne fait pas attendre le tri sans fin
$script:LibScan.Pending = 1; Reset-LibGameSort
$bhStuck = @(); for ($i = 0; $i -lt 4; $i++) { $bhM = Step-LibGameSort 100; $bhStuck += "$bhM/$($script:LibGameSort.Pos)"; if (-not $bhM) { break } }
$script:LibScan.Pending = 0
# Lectures en file sans rapport avec le tri (aucune fiche masquee en attente, aucun etat a lire) : tri applique aussitot
$script:LibWork.Enqueue(@{ T = 'set'; Rec = (Get-BjGame 'Operation Corail').Recs[0] }); Reset-LibGameSort
$bhBusy = "$(Step-LibGameSort 100)/$($script:LibGameSort.Pos)"; $script:LibWork.Clear()
Chk 'G19h' ($bhDatOk -and $bh0 -ceq '0/False/0/True/1/0' -and $bh0Txt -notmatch 'tri ' -and $bhM0 -ceq 'True/0/True' -and $bhOther -ceq 'True/-1/False' -and $bhAgain -ceq 'False/0/True' -and $bh1 -ceq 'Jardin secret | Operation Corail/False/0/0/0' -and $bhAsk -ceq 'JardinSecret_Disk1.ipf,JardinSecret_Disk2.ipf,OperationCorail.ipf' -and $bh2 -ceq 'True/2/True/False' -and $bh2Txt -match 'tri 2/2' -and ($bhPass -join ' ') -ceq 'True/0 False/-1' -and $bh3 -ceq 'Operation Corail | Jardin secret/True/0/1' -and $bh3Txt -notmatch 'tri ' -and ($bhStuck -join ' ') -ceq 'False/-1' -and $bhBusy -ceq 'False/-1') "« Originaux seulement », liste de reference, tri par « Etat » : liste vide a la fin de l analyse des noms, le tri attend les identifications ($bh0, $bhM0, compteur « $bh0Txt ») ; autre colonne entre-temps : triee aussitot ($bhOther), puis « Etat » de nouveau en attente ($bhAgain) ; jeux arrives dans l ordre des titres ($bh1), blocs INFO demandes ($bhAsk ; $bh2) ; lus : nouveau passage puis tri ($($bhPass -join ' ')), structure SPS devant ($bh3) ; fiche restee en attente sans lecture en file : pas d attente sans fin ($($bhStuck -join ' ')) ; lectures en file sans rapport avec le tri : tri applique aussitot ($bhBusy)"
# G19i : la meme liste refaite, une identification retardee : sa fiche rejoint un jeu deja parcouru par la preparation
# du tri (tranches de 16 jeux, 40 jeux d essai ajoutes). Le tri attend cette lecture, puis un nouveau passage demande
# le bloc INFO de la fiche arrivee ; le jeu est classe d apres elle
[void]$script:LibIpfCache.Remove((Get-LibIpfKey (@((Get-BjGame 'Jardin secret').Recs | Where-Object { $_.Name -match 'Disk2' })[0])))
$script:LibDatState = @{}
Show-LibResults; Complete-BjScan
$biItems = $script:LibWork.ToArray(); $script:LibWork.Clear()
foreach ($w in $biItems) { if ([string]$w.Rec.Name -notmatch 'Disk2') { $script:LibWork.Enqueue($w) } }
Invoke-BjWork
foreach ($w in $biItems) { if ([string]$w.Rec.Name -match 'Disk2') { $script:LibWork.Enqueue($w) } }
$bi0 = "$(Get-BjTitles)/$((Get-BjGame 'Jardin secret').Recs.Count)/$($script:LibScan.Pending)/$($script:LibWork.Count)"
$biSrc = Get-BjGame 'Operation Corail'
for ($i = 0; $i -lt 40; $i++) {
    $biG = @{ Key = ('zz essai {0:D2}' -f $i); Title = ('Zz essai {0:D2}' -f $i); Sort = ('zz essai {0:D2}' -f $i); Recs = $biSrc.Recs; Sum = $null; Item = $null; Slot = -1; CoverAsked = $false }
    $script:LibGameByKey[$biG.Key] = $biG; $script:LibGameKeys.Add($biG.Sort + [char]1 + $biG.Key); $script:LibGameList.Add($biG)
}
Reset-LibGameSort; Update-LibGameList -Force
$bi1 = "$(Step-LibGameSort 0)/$($script:LibGameSort.Pos)/$($script:LibGameSort.Wait)"       # premiere tranche : aucun jeu a lire, une fiche attendue
Invoke-BjWork                                   # la fiche est identifiee et rejoint « Jardin secret », deja parcouru
$bi2 = "$((Get-BjGame 'Jardin secret').Recs.Count)/$($script:LibScan.Pending)/$($script:LibWork.Count)"
$biLog = @(); for ($i = 0; $i -lt 8; $i++) { $biM = Step-LibGameSort 0; $biLog += "$biM/$($script:LibGameSort.Pos)/$([int]($script:LibWork.Count -gt 0))"; if (-not $biM -or $script:LibWork.Count -gt 0) { break } }
$biAsk = @($script:LibWork.ToArray() | Where-Object { $_.T -eq 'ipf' } | ForEach-Object { [string]$_.Rec.Name }) -join ','
foreach ($w in @($script:LibWork.ToArray())) { if ($w.T -eq 'ipf') { $script:LibIpfCache[(Get-LibIpfKey $w.Rec)] = @{ Kind = 'sps'; DiskNumber = 0 }; Update-LibRowState $w.Rec } }
$script:LibWork.Clear()
$biEnd = @(); for ($i = 0; $i -lt 8; $i++) { $biM = Step-LibGameSort 60000; $biEnd += "$biM/$($script:LibGameSort.Pos)"; if (-not $biM) { break } }
$bi3 = "$((Get-BjSum 'Jardin secret').Rank)/$(Get-BjIx 'Jardin secret')/$($script:LibGameSort.Applied)/$($script:LibGames.Length)"
$wasR = $script:LibRendering; $script:LibRendering = $true; $chkLibOrig.Checked = $false; $script:LibRendering = $wasR
$script:LibWorkMax = 2000; $script:BjDat = ''; $script:LibDat = $null; $script:LibDatState = @{}; $script:LibDatZip = @{}; $script:LibIpfCache = @{}
$script:LibGameSort = @{ Col = -1; Desc = $false; Pos = -1; Applied = $false; Wait = $false }
for ($i = 0; $i -lt $lvGames.Columns.Count; $i++) { $lvGames.Columns[$i].Text = $script:LibGameColTitles[$i] }
Invoke-BjSearch '' $true
$biBack = ((Get-BjTitles) -ceq $bsOrder0)
Chk 'G19i' ($bi0 -ceq 'Jardin secret | Operation Corail/1/1/1' -and $bi1 -ceq 'True/16/True' -and $bi2 -ceq '2/0/0' -and ($biLog -join ' ') -ceq 'True/32/0 True/0/0 True/16/1' -and $biAsk -ceq 'JardinSecret_Disk2.ipf' -and ($biEnd -join ' ') -ceq 'True/0 False/-1' -and $bi3 -ceq '0/0/True/42' -and $biBack) "fiche encore masquee pendant la preparation du tri ($bi0) : la premiere tranche note l attente ($bi1) ; la fiche rejoint son jeu, deja parcouru ($bi2) ; fin du passage, lectures finies, nouveau passage qui demande son bloc INFO ($($biLog -join ' ') ; $biAsk) ; lu : tri applique ($($biEnd -join ' ')), jeu classe d apres cette fiche ($bi3) ; etat de depart rendu ($biBack)"

'--- G20. panneau du jeu et touche de deplacement tenue (12.13)'
function Send-BjEvent([string]$name, $arg) {
    # Evenement reel de la liste des jeux (methode protegee On<nom> de Control) : ses gestionnaires de la page s executent
    $m = [System.Windows.Forms.Control].GetMethod("On$name", [System.Reflection.BindingFlags]'NonPublic, Instance')
    [void]$m.Invoke($lvGames, @(, $arg))
}
function Select-BjGame([string]$title) { $lvGames.SelectedIndices.Clear(); [void]$lvGames.SelectedIndices.Add((Get-BjIx $title)) }
$bnK = [System.Windows.Forms.Keys]
Select-BjGame 'Course 3000'
$bn0 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Course 3000')) -and -not $script:LibPanePending -and -not $script:LibNavKey
Send-BjEvent 'KeyDown' ([System.Windows.Forms.KeyEventArgs]::new($bnK::A)); $bnLetter = [bool]$script:LibNavKey
Select-BjGame 'Atelier de dessin'
$bn0b = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Atelier de dessin'))
Send-BjEvent 'KeyDown' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Down)); $bnDown = [bool]$script:LibNavKey
foreach ($bnT in 'Course 3000', 'Echecs Maitre', 'Expedition polaire', 'Grand Prix 2') { Select-BjGame $bnT }
$bn1 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Atelier de dessin')) -and $script:LibPanePending -and $lblLibTitle.Text -match 'Atelier de dessin'
Send-BjEvent 'KeyUp' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Down))
$bn2 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Grand Prix 2')) -and -not $script:LibPanePending -and -not $script:LibNavKey -and $lblLibTitle.Text -match 'Grand Prix 2'
$bnKeys = @($script:LibNavKeys | ForEach-Object { [string]$_ }) -join ','
Chk 'G20a' ($bn0 -and -not $bnLetter -and $bn0b -and $bnDown -and $bn1 -and $bn2 -and $bnKeys -ceq 'Up,Down,Left,Right,PageUp,Next,Home,End') "sans touche tenue, et a la frappe d une lettre : panneau rempli aussitot ($bn0, $bn0b) ; fleche tenue sur quatre jeux : le panneau garde le jeu de depart ($bn1), puis prend le dernier au relachement ($bn2) ; touches de deplacement : $bnKeys"
# G20b : relachement non vu (liste qui perd le focus), clic, selection videe pendant l attente
Send-BjEvent 'KeyDown' ([System.Windows.Forms.KeyEventArgs]::new($bnK::PageDown))
Select-BjGame 'Tennis Pro'
$bn3 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Grand Prix 2')) -and $script:LibPanePending
Send-BjEvent 'LostFocus' ([System.EventArgs]::Empty)
$bn4 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Tennis Pro')) -and -not $script:LibPanePending -and -not $script:LibNavKey
Send-BjEvent 'KeyDown' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Home))
Select-BjGame 'Zone interdite'; $lvGames.SelectedIndices.Clear()
Send-BjEvent 'KeyUp' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Home))
$bn5 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Tennis Pro')) -and -not $script:LibPanePending
Invoke-LibGamePick -Flush
Select-BjGame 'Zone interdite'
$bn6 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Zone interdite'))
$bnWire = @($page510 | Where-Object { $_ -match '^\$lvGames\.Add_(KeyDown|KeyUp|LostFocus|MouseDown|ColumnClick|SelectedIndexChanged)\(' }).Count
$bnMouse = @($page510 | Where-Object { $_ -ceq '$lvGames.Add_MouseDown({ $script:LibNavKey = $false })' }).Count
Chk 'G20b' ($bn3 -and $bn4 -and $bn5 -and $bn6 -and $bnWire -eq 6 -and $bnMouse -eq 1) "touche tenue puis liste qui perd le focus : panneau rempli alors ($bn3, $bn4) ; plus aucune ligne choisie au relachement : le panneau garde son jeu et n attend plus rien ($bn5) ; choix suivant : aussitot ($bn6) ; gestionnaires de la liste dans la page : $bnWire, dont le clic qui remet l etat a zero ($bnMouse)"
# G20c (revue de la rc1) : liste refaite pendant qu une touche de deplacement est tenue : la ligne choisie le reste (et
# non le jeu que montre le panneau), la ligne qui a le focus la suit ; au relachement, le panneau prend ce jeu. De meme
# quand la liste est reconstruite (Show-LibResults -Keep). Sans touche : apres un tri, le focus suit le jeu choisi
function Get-BjFocus { $it = $lvGames.FocusedItem; if ($it -and $it.Tag) { return [string]$it.Tag.Title }; return '' }
function Test-BjSel([string]$title) { return ($lvGames.SelectedIndices.Count -eq 1 -and [int]$lvGames.SelectedIndices[0] -eq (Get-BjIx $title)) }
Select-BjGame 'Course 3000'
Send-BjEvent 'KeyDown' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Down))
Select-BjGame 'Grand Prix 2'
$bn7 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Course 3000')) -and $script:LibPanePending
Update-LibGameList -Force
$bn8 = (Test-BjSel 'Grand Prix 2')
Set-LibGameSort 0; Set-LibGameSort 0          # « Jeu », puis ordre inverse : le rang de chaque jeu change
$bn9 = ((Test-BjSel 'Grand Prix 2') -and (Get-BjIx 'Grand Prix 2') -eq ($script:LibGames.Length - 1 - $bsRank['Grand Prix 2']) -and (Get-BjFocus) -ceq 'Grand Prix 2' -and [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Course 3000')) -and $script:LibPanePending)
Send-BjEvent 'KeyUp' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Down))
$bn10 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Grand Prix 2')) -and -not $script:LibPanePending -and $lblLibTitle.Text -match 'Grand Prix 2'
Send-BjEvent 'KeyDown' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Up))
Select-BjGame 'Echecs Maitre'
Show-LibResults -Keep; Complete-BjScan
$bn11 = ((Test-BjSel 'Echecs Maitre') -and [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Echecs Maitre')) -and (Get-BjFocus) -ceq 'Echecs Maitre')
Send-BjEvent 'KeyUp' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Up))
$bn12 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Echecs Maitre')) -and -not $script:LibPanePending -and -not $script:LibNavKey
Select-BjGame 'Tennis Pro'
Set-LibGameSort 0                               # retour a l ordre des titres, sans touche tenue
$bn13 = ((Test-BjSel 'Tennis Pro') -and (Get-BjIx 'Tennis Pro') -eq $bsRank['Tennis Pro'] -and (Get-BjFocus) -ceq 'Tennis Pro')
$script:LibGameSort = @{ Col = -1; Desc = $false; Pos = -1; Applied = $false; Wait = $false }
for ($i = 0; $i -lt $lvGames.Columns.Count; $i++) { $lvGames.Columns[$i].Text = $script:LibGameColTitles[$i] }
Chk 'G20c' ($bn7 -and $bn8 -and $bn9 -and $bn10 -and $bn11 -and $bn12 -and $bn13) "touche tenue, autre ligne choisie ($bn7), liste refaite : la ligne choisie le reste ($bn8), meme quand l ordre s inverse, et le focus la suit ($bn9) ; relachement : le panneau prend ce jeu ($bn10) ; liste reconstruite pendant la touche : jeu de la ligne choisie retrouve ($bn11, $bn12) ; sans touche, apres un tri : focus sur le jeu choisi ($bn13)"
# G20d (seconde revue de la rc1) : liste reconstruite pendant la touche tenue (Show-LibResults -Keep) alors que le jeu
# de la ligne choisie n est pas encore revenu (analyse des noms en cours) : la ligne que la touche choisit entre-temps
# ne le remplace pas, et il est rechoisi des qu il reparait ; panneau rempli, ou analyse finie sans lui : la ligne
# choisie prime de nouveau
Select-BjGame 'Course 3000'
Send-BjEvent 'KeyDown' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Down))
Select-BjGame 'Grand Prix 2'
Show-LibResults -Keep; Complete-BjScan
$bnP = Get-BjGame 'Grand Prix 2'
$bn14 = ([bool]$script:LibScan.KeepPick -and -not $script:LibScan.KeepKey -and (Test-BjSel 'Grand Prix 2') -and [object]::ReferenceEquals($script:LibGameCur, $bnP))
# Etat pose a la main : le jeu retire de la liste comme s il n etait pas encore revenu, analyse des noms inachevee,
# panneau vide ; la touche tenue choisit une ligne du haut de la liste
$bnIx = $script:LibGameList.IndexOf($bnP); $bnKeyP = [string]$script:LibGameKeys[$bnIx]
$script:LibGameList.RemoveAt($bnIx); $script:LibGameKeys.RemoveAt($bnIx); [void]$script:LibGameByKey.Remove([string]$bnP.Key)
$script:LibGameCur = $null
$bnPos = $script:LibScan.Pos; $script:LibScan.Pos = $script:LibScan.Ents.Length - 1
$script:LibScan.KeepKey = [string]$bnP.Key
$lvGames.SelectedIndices.Clear()
Update-LibGameList -Force
Select-BjGame 'Atelier de dessin'
Update-LibGameList -Force
$bn15 = ($lvGames.SelectedIndices.Count -eq 0 -and [string]$script:LibScan.KeepKey -ceq [string]$bnP.Key -and -not $script:LibGameCur -and $script:LibPanePending)
# Le jeu reparait (comme Add-LibGameRec) : rechoisi, focus et panneau compris, malgre la ligne choisie entre-temps
$script:LibGameByKey[[string]$bnP.Key] = $bnP; $script:LibGameKeys.Add($bnKeyP); $script:LibGameList.Add($bnP); $script:LibGameDirty = $true
Select-BjGame 'Atelier de dessin'
Update-LibGameList
$bn16 = ((Test-BjSel 'Grand Prix 2') -and (Get-BjFocus) -ceq 'Grand Prix 2' -and [object]::ReferenceEquals($script:LibGameCur, $bnP) -and -not $script:LibScan.KeepKey -and $script:LibPanePending)
# Ensuite, touche toujours tenue : la ligne choisie prime de nouveau, meme avec un jeu a retrouver reste note
Select-BjGame 'Echecs Maitre'; Update-LibGameList -Force
$bn17 = ((Test-BjSel 'Echecs Maitre') -and [object]::ReferenceEquals($script:LibGameCur, $bnP))
$script:LibScan.KeepKey = 'jeu absent'
Select-BjGame 'Tennis Pro'; Update-LibGameList -Force
$bn18 = (Test-BjSel 'Tennis Pro')
# Analyse des noms finie sans que le jeu a retrouver reparaisse (panneau vide) : plus rien a retrouver
$script:LibGameCur = $null; $script:LibScan.Pos = $bnPos
Select-BjGame 'Zone interdite'; Update-LibGameList -Force
$bn19 = (-not $script:LibScan.KeepKey)
Select-BjGame 'Zone interdite'; Update-LibGameList -Force
$bn19 = ($bn19 -and (Test-BjSel 'Zone interdite'))
Send-BjEvent 'KeyUp' ([System.Windows.Forms.KeyEventArgs]::new($bnK::Down))
$bn20 = [object]::ReferenceEquals($script:LibGameCur, (Get-BjGame 'Zone interdite')) -and -not $script:LibPanePending -and -not $script:LibNavKey
# Sans touche tenue : la liste reconstruite garde le jeu du panneau, sans priorite a noter
Show-LibResults -Keep; Complete-BjScan
$bn21 = (-not $script:LibScan.KeepPick -and (Test-BjSel 'Zone interdite') -and (Get-BjTitles) -ceq $bsOrder0)
Chk 'G20d' ($bn14 -and $bn15 -and $bn16 -and $bn17 -and $bn18 -and $bn19 -and $bn20 -and $bn21) "liste reconstruite pendant la touche tenue : jeu de la ligne choisie note a retrouver ($bn14) ; pas encore revenu : la ligne choisie entre-temps ne le remplace pas ($bn15) ; il reparait : rechoisi, focus et panneau compris ($bn16) ; ensuite la ligne choisie prime de nouveau ($bn17, $bn18) ; analyse finie sans lui : plus rien a retrouver ($bn19) ; relachement ($bn20) ; sans touche tenue : rien de note ($bn21)"

'--- G21. file des lectures en attente remise en tete d un bloc (12.13 rc3)'
# Fenetre figee avec « Originaux seulement » sur une collection entiere sans filtre de nom (essai du 05/12/2026) : la
# remise en tete de la file la parcourait en entier en PowerShell, a chaque ligne de jeu construite en « Details », a
# chaque jeu choisi et a chaque fichier de son panneau. G21a : Request-LibGameWork, lectures demandees en tete, celles
# qui attendaient a la suite dans leur ordre, total a jour ; G21b : Request-LibDatWork, identification en tete, demande
# en double laissee a sa place, puis une seule lecture du fichier (CRC-32 compte) pour les deux ; G21c : 100 000
# identifications en attente (file de « Originaux seulement ») : la part de chaque remise en tete qui depend de la
# longueur de la file (duree avec la file pleine moins duree avec la file vide, meilleur de 3) reste sous 15 ms (la
# rc2 la parcourait en PowerShell, et Request-LibDatWork calculait la cle de chaque element : plusieurs secondes)
$chkLibOrig.Checked = $false
Invoke-BjSearch '' $true
Stop-LibWork; $script:LibIpfCache = @{}; $script:LibSetCache = @{}
$gJ = Get-BjGame 'Jardin secret'
for ($i = 0; $i -lt 50; $i++) { $script:LibWork.Enqueue(@{ T = 'x'; I = $i }) }
$script:LibWorkDone = 7
Request-LibGameWork $gJ
$qa = @($script:LibWork.ToArray()); $na = $qa.Count - 50
$headOk = ($na -ge 1 -and @($qa[0..($na - 1)] | Where-Object { $_.T -eq 'x' -or $gJ.Recs -notcontains $_.Rec }).Count -eq 0)
$tailOk = ($na -ge 1 -and (@($qa[$na..($qa.Count - 1)] | ForEach-Object { if ($_.T -eq 'x') { [int]$_.I } else { -1 } }) -join ',') -ceq ((0..49) -join ','))
Chk 'G21a' ($headOk -and $tailOk -and $script:LibWork -is [System.Collections.Queue] -and $script:LibWorkTotal -eq 7 + $qa.Count) "jeu « Jardin secret » : $na lecture(s) demandee(s) en tete ($headOk), les 50 qui attendaient a la suite dans leur ordre ($tailOk), file $($script:LibWork.GetType().Name), total $($script:LibWorkTotal) ($(7 + $qa.Count) attendu)"
Stop-LibWork
[System.IO.File]::WriteAllText($dat, $datText, (New-Object System.Text.UTF8Encoding($false)))
$script:BjDat = $dat; $script:LibDat = $null; $script:LibDatState = @{}; $script:LibDatZip = @{}
$datOn = [bool](Get-LibDat)
$script:LibHashCache = [System.Collections.Generic.Dictionary[string, object]]::new()   # empreinte du fichier oubliee : elle sera lue
$rJ = @($gJ.Recs | Where-Object { [string]$_.Name -ceq 'JardinSecret_Disk1.ipf' })[0]
$script:LibWork.Enqueue(@{ T = 'x'; I = 0 }); $script:LibWork.Enqueue(@{ T = 'dat'; Rec = $rJ }); $script:LibWork.Enqueue(@{ T = 'x'; I = 1 })
Request-LibDatWork $rJ
$qb = @($script:LibWork.ToArray())
$ordB = (@($qb | ForEach-Object { if ($_.T -eq 'x') { "x$($_.I)" } elseif ([object]::ReferenceEquals($_.Rec, $rJ)) { [string]$_.T } else { '?' } }) -join ',')
# Lectures reelles des deux demandes du meme fichier, reperes retires : le CRC-32 n est calcule qu une fois
$script:LibWork = [System.Collections.Queue]::new([object[]]@($qb | Where-Object { $_.T -ne 'x' }))
$crcReal = ${function:Get-LibFileCrc32}; $script:BjCrcN = 0
${function:Get-LibFileCrc32} = { param($p) $script:BjCrcN++; & $crcReal $p }
try { Invoke-BjWork } finally { ${function:Get-LibFileCrc32} = $crcReal }
$stB = $script:LibDatState[(Get-LibIpfKey $rJ)]
Chk 'G21b' ($datOn -and $rJ -and $ordB -ceq 'dat,x0,dat,x1' -and $script:BjCrcN -eq 1 -and $stB -and [string]$stB.State -ceq 'ok' -and $script:LibWork.Count -eq 0) "identification de JardinSecret_Disk1.ipf : file $ordB (dat,x0,dat,x1 : en tete, demande en double laissee a sa place) ; lectures faites : CRC-32 calcule $($script:BjCrcN) fois (1), etat « $(if ($stB) { $stB.State }) » (ok)"
$rO = @{ Kind = 'image'; Path = 'X:\Autre\Autre_Disk1.ipf'; Size = 901120 }   # autre fichier : rien a retirer de la file
$bigQ = [System.Collections.ArrayList]::new(100000)
for ($i = 0; $i -lt 100000; $i++) { [void]$bigQ.Add(@{ T = 'dat'; Rec = $rO }) }
$t21 = @{}
foreach ($full in @($false, $true)) {
    $tDat = [double]::MaxValue; $tGame = [double]::MaxValue
    for ($k = 0; $k -lt 3; $k++) {
        if ($full) { $script:LibWork = [System.Collections.Queue]::new($bigQ) } else { $script:LibWork = [System.Collections.Queue]::new() }
        [GC]::Collect(); [GC]::WaitForPendingFinalizers()   # pas de ramasse-miettes pendant la mesure
        $sw21 = [System.Diagnostics.Stopwatch]::StartNew(); Request-LibDatWork $rJ; $sw21.Stop(); $tDat = [math]::Min($tDat, $sw21.Elapsed.TotalMilliseconds)
        $okDat = "$($script:LibWork.Count - [int]$full * 100000)$([int][object]::ReferenceEquals($script:LibWork.Peek().Rec, $rJ))"
        if ($full) { $script:LibWork = [System.Collections.Queue]::new($bigQ) } else { $script:LibWork = [System.Collections.Queue]::new() }
        $script:LibWorkAsked = @{}; $script:LibIpfCache = @{}; $script:LibSetCache = @{}
        [GC]::Collect(); [GC]::WaitForPendingFinalizers()
        $sw21 = [System.Diagnostics.Stopwatch]::StartNew(); Request-LibGameWork $gJ; $sw21.Stop(); $tGame = [math]::Min($tGame, $sw21.Elapsed.TotalMilliseconds)
        $okGame = "$($script:LibWork.Count - [int]$full * 100000)$([int]($gJ.Recs -contains $script:LibWork.Peek().Rec))"
    }
    $t21[$full] = @($tDat, $tGame, "$okDat/$okGame")
}
# File vide : 1 identification, lectures du jeu en tete ; file pleine : les memes, puis les 100 000 qui attendaient
$q21 = ($t21[$false][2] -ceq $t21[$true][2] -and $t21[$true][2] -match '^11/[1-9]\d*1$')
$dDat = $t21[$true][0] - $t21[$false][0]; $dGame = $t21[$true][1] - $t21[$false][1]
Chk 'G21c' ($q21 -and $dDat -lt 15 -and $dGame -lt 15) "100 000 identifications en attente : part due a la file $([math]::Round($dDat, 1)) ms pour remettre une identification en tete ($([math]::Round($t21[$true][0], 1)) ms, file vide $([math]::Round($t21[$false][0], 1))), $([math]::Round($dGame, 1)) ms pour les lectures d un jeu ($([math]::Round($t21[$true][1], 1)) ms, file vide $([math]::Round($t21[$false][1], 1))) ; moins de 15 attendu ; files (nombre ajoute, demande en tete ; identification/jeu) : vide $($t21[$false][2]), pleine $($t21[$true][2]) (memes valeurs, 11/n1 attendu)"
$script:BjDat = ''; $script:LibDat = $null; $script:LibDatState = @{}; $script:LibDatZip = @{}; $script:LibIpfCache = @{}

Stop-LibWork
Clear-LibGdi
try { $hostP.Dispose(); $form.Dispose() } catch { }
"=== bilan logic-bibliotheque-jeux : $($script:NChk - $script:Fail) conformes sur $($script:NChk) ; $([math]::Round($sw.Elapsed.TotalSeconds, 1)) s"
if ($script:Fail -gt 0) { "non conformes : $($script:FailIds -join ', ')"; exit 1 }
exit 0
