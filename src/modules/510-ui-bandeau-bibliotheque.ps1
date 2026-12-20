# --- Bandeau (logo, titre, lecteur) --------------------------------------------
$pnlTop = New-Object System.Windows.Forms.Panel
$pnlTop.Size = New-Object System.Drawing.Size(790, 64)
$pnlTop.Dock = 'Top'
$pnlTop.BackgroundImageLayout = 'None'
$pnlTop.Add_Resize({ Render-Banner })

$lblGwStatus = New-BannerLabel '' '556,10'
$lblGwStatus.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
if (Test-Path -LiteralPath $script:GwExe) {
    $lblGwStatus.Text = (T '●  gw.exe prêt'); $lblGwStatus.ForeColor = [System.Drawing.Color]::FromArgb(150, 235, 160)
} else {
    $lblGwStatus.Text = (T '●  gw.exe introuvable'); $lblGwStatus.ForeColor = [System.Drawing.Color]::FromArgb(255, 160, 150)
}
$tip.SetToolTip($lblGwStatus, $script:GwExe)

$cmbDrive = New-Object System.Windows.Forms.ComboBox
$cmbDrive.Location = '556,34'; $cmbDrive.Width = 45; $cmbDrive.DropDownStyle = 'DropDownList'
$cmbDrive.Anchor = 'Top,Right'
[void]$cmbDrive.Items.AddRange(@('A','B','0','1','2','3'))
# 12.11 (version finale) : le demarrage ne cherche plus les lecteurs (rc3, R3) : l infobulle le dit, et renvoie au diagnostic
# de la carte « Tester le Greaseweazle » de l Accueil
$tip.SetToolTip($cmbDrive, (T "A/B = bus IBM-PC (nappe avec twist) - typiquement le lecteur PC`n0 à 3 = bus Shugart (nappe droite) - typiquement le lecteur Amiga`nAu démarrage, l'application ne cherche pas les lecteurs : elle reprend la connexion choisie à la session précédente.`nLa carte « Tester le Greaseweazle » de l'Accueil dit quelles connexions répondent."))
Register-SettingCtl 'drive' $cmbDrive          # 12.8 (point 7) : lecteur de toute l application (fenetre de nettoyage comprise)
# 12.11 (lot LN-b) : lecteurs enregistres (112). Seul un choix fait dans la liste deroulee vaut confirmation du lecteur
# branche (Set-DriveHandChoice) ; molette sans effet sur la liste fermee, avec ou sans lecteur enregistre (un geste
# involontaire changeait de lecteur) : evenement marque traite ; liste deroulee, la molette la fait defiler comme avant
$cmbDrive.Add_SelectionChangeCommitted({ Set-DriveHandChoice $this.DroppedDown })
$cmbDrive.Add_MouseWheel({ if (-not $this.DroppedDown -and $_ -is [System.Windows.Forms.HandledMouseEventArgs]) { $_.Handled = $true } })

$txtDev = New-Object System.Windows.Forms.TextBox
$txtDev.Location = '652,34'; $txtDev.Width = 50; $txtDev.Anchor = 'Top,Right'
$tip.SetToolTip($txtDev, (T 'Port COM du Greaseweazle. Vide = détection automatique.'))

$chkTime = New-Object System.Windows.Forms.CheckBox
$chkTime.Text = (T 'Chrono'); $chkTime.Location = '712,35'; $chkTime.Width = 70; $chkTime.Anchor = 'Top,Right'
$chkTime.BackColor = [System.Drawing.Color]::Transparent; $chkTime.ForeColor = [System.Drawing.Color]::White
$tip.SetToolTip($chkTime, (T 'Affiche le temps écoulé après chaque commande gw (option --time).'))

# Mode expert : propose aussi les pages « Delais » et « Commande libre » (12.12 : les autres pages techniques sont pour tous)
$chkExpert = New-Object System.Windows.Forms.CheckBox
$chkExpert.Text = (T 'Mode expert'); $chkExpert.Location = '404,5'; $chkExpert.AutoSize = $true; $chkExpert.Anchor = 'Top,Right'
$chkExpert.BackColor = [System.Drawing.Color]::Transparent; $chkExpert.ForeColor = [System.Drawing.Color]::White
$tip.SetToolTip($chkExpert, (T "Décoché : les pages « Délais » et « Commande libre » ne sont pas proposées.`nCoché : toutes les pages le sont.") + "`n" + (T "Coché : affiche aussi les options avancées de l'onglet Écriture."))   # 12.11 (L9) : options avancees de l onglet Ecriture (Set-WriteTabLayout, 145)

# Aide en ligne (wiki) pour l onglet affiche ; touche F1. 12.8 (lot 5) : hauteur de 34 px (deux hauteurs de bouton, 34 et
# 40 px), centree sur la rangee du lecteur ; case « Mode expert » remontee de 4 px au-dessus
$btnHelpTop = New-Object System.Windows.Forms.Button
$btnHelpTop.Text = (T 'Aide'); $btnHelpTop.Location = '404,28'; $btnHelpTop.Size = '84,34'; $btnHelpTop.Anchor = 'Top,Right'
$btnHelpTop.Add_Click({ Open-HelpForTab })
$tip.SetToolTip($btnHelpTop, (T 'Ouvre le guide en ligne de l''onglet affiché (touche F1).'))
# 12.11 rc4 (R1, maquette 01a approuvee) : bouton en texte « Lecteurs... » sur la premiere rangee du bandeau, qui ne
# deplace aucun controle : en haut a droite sans lecteur nomme (bord droit de « Chrono »), sinon a droite de « Mode
# expert » (Set-DriveBannerLayout, 112) ; ouvre la fenetre « Lecteurs » (Show-DrivesDialog, 112)
$btnDrivesTop = New-Object System.Windows.Forms.Button
$btnDrivesTop.Name = 'btnDrivesTop'; $btnDrivesTop.Text = (T 'Lecteurs…'); $btnDrivesTop.Location = '694,5'; $btnDrivesTop.Size = '88,24'; $btnDrivesTop.Anchor = 'Top,Right'
$btnDrivesTop.FlatStyle = 'Flat'; $btnDrivesTop.FlatAppearance.BorderSize = 1; $btnDrivesTop.UseVisualStyleBackColor = $false
$btnDrivesTop.BackColor = [System.Drawing.Color]::White; $btnDrivesTop.ForeColor = [System.Drawing.Color]::FromArgb(40, 46, 58)
$btnDrivesTop.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(196, 204, 216)
$btnDrivesTop.Add_Click({ Show-NavPage 'Drives' -Entry })   # 12.12 finale : page « Lecteurs » (la page « Écrire » garde la fenêtre)
$tip.SetToolTip($btnDrivesTop, (T 'Lecteurs : noms, connexions et calibrations de chaque lecteur'))

# 12.11 (lot LN-b) : libelles nommes : texte et place du libelle du lecteur, place de « COM : » selon les lecteurs
# enregistres (Set-DriveBannerLayout, 112 : positions de la 12.10 sans lecteur enregistre ayant une connexion)
$lblDrive = New-BannerLabel (T 'Lecteur :') '500,37'
$lblCom = New-BannerLabel (T 'COM :') '612,37'
$pnlTop.Controls.AddRange(@($lblGwStatus, $lblDrive, $cmbDrive,
    $lblCom, $txtDev, $chkTime, $chkExpert, $btnHelpTop, $btnDrivesTop))
$script:DriveBanner = $null      # 12.11 (lot LN-b) : positions de la 12.10, relevees au premier appel de Set-DriveBannerLayout
# 12.12 finale (demande de l utilisateur du 30/11/2026, maquettes validees le 27/11) : pastille « materiel » (« Aide »,
# etat de gw.exe, lecteur qui ecrit, lecteur qui lira, « Changer ») a la place des controles ci-dessus, masques mais lies (149)
New-HwChip

# --- Separateur onglets / journal ----------------------------------------------
$split = New-Object System.Windows.Forms.SplitContainer
$split.Orientation = 'Horizontal'
$split.Size = New-Object System.Drawing.Size(790, 644)
$split.Panel1MinSize = 300
$split.Panel2MinSize = 80
$split.SplitterWidth = 6
# 12.12 (interface, lot A) : 380 px (372 auparavant) : la bande de titre des pages (34 px) remplace la rangee des
# onglets ; le bouton « ECRIRE LA DISQUETTE » tient encore dans une zone de cette hauteur
$split.SplitterDistance = 380
$split.Dock = 'Fill'

$tabs = New-Object System.Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$tabs.Padding = New-Object System.Drawing.Point(12, 5)
# 12.11 (L9) : onglets sur plusieurs rangees plutot que des fleches : en mode expert, les onze onglets sur deux rangees a la
# taille par defaut de la fenetre (26 px de hauteur en moins pour chaque onglet) ; les six onglets courants tiennent sur une
# rangee. Comportement de Windows : la rangee de l onglet choisi passe devant
$tabs.Multiline = $true

# ============================== BIBLIOTHEQUE ===================================
$tabL = New-TabPage (T 'Bibliothèque')

$txtLibRoot = New-Object System.Windows.Forms.TextBox
$txtLibRoot.Location = '85,3'; $txtLibRoot.Width = 240

$btnLibRoot = New-Object System.Windows.Forms.Button
$btnLibRoot.Text = (T 'Choisir le dossier racine'); $btnLibRoot.Location = '330,2'; $btnLibRoot.Width = 36
$btnLibRoot.Add_Click({
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = (T 'Répertoire racine de la bibliothèque d''images')
    if ($txtLibRoot.Text -and (Test-Path -LiteralPath $txtLibRoot.Text)) { $d.SelectedPath = $txtLibRoot.Text }
    if ($d.ShowDialog() -eq 'OK') { $txtLibRoot.Text = $d.SelectedPath; Update-Library }
})

$btnLibRefresh = New-Object System.Windows.Forms.Button
$btnLibRefresh.Text = (T 'Actualiser la Bibliothèque'); $btnLibRefresh.Location = '372,2'; $btnLibRefresh.Width = 36
$btnLibRefresh.Add_Click({ Update-Library })

# 12.8 (lot 4b, D19, A3 § 3.4 B) : liste de reference (DAT) choisie par l utilisateur sur son ordinateur ; etat a cote du
# bouton (aucune, nom et nombre d entrees, illisible) ; retrait par la croix (le fichier n est pas supprime)
$btnLibDat = New-Object System.Windows.Forms.Button
$btnLibDat.Text = (T 'Liste de référence…'); $btnLibDat.Location = '4,32'; $btnLibDat.Width = 168
$tip.SetToolTip($btnLibDat, (T "Choisit une liste de référence (fichier DAT) sur votre ordinateur : format Logiqx XML (TOSEC, No-Intro) ou clrmamepro.`nLes images et les archives ZIP sont identifiées par leur taille puis leur empreinte (CRC-32, MD5 ou SHA-1) :`nofficiel (identique à une entrée de la liste), modifié (même nom qu'une entrée, contenu différent) ou inconnu.`nAucune liste n'est fournie ni téléchargée par l'application."))
$btnLibDat.Add_Click({ Select-LibDatFile })

$lblLibDat = New-Object System.Windows.Forms.Label
$lblLibDat.Location = '178,37'; $lblLibDat.Size = '190,18'; $lblLibDat.AutoEllipsis = $true
$lblLibDat.Font = New-Object System.Drawing.Font('Segoe UI', 9); $lblLibDat.ForeColor = $script:Theme.Muted; $lblLibDat.Text = (T 'aucune')

$btnLibDatClear = New-Object System.Windows.Forms.Button
$btnLibDatClear.Text = (T 'Retirer la liste de référence (le fichier n''est pas supprimé).'); $btnLibDatClear.Location = '372,32'; $btnLibDatClear.Width = 26
$btnLibDatClear.Visible = $false
$btnLibDatClear.Add_Click({ Set-LibDatPath '' })

$txtLibFilter = New-Object System.Windows.Forms.TextBox
$txtLibFilter.Location = '10,9'; $txtLibFilter.Width = 260
$tip.SetToolTip($txtLibFilter, (T "Recherche sur le nom des fichiers : plusieurs mots = tous requis (ex. : pirate 2 fr). La casse est ignorée ; la ponctuation compte : tom quest trouve TomsQuest et Tom's Quest, toms ne trouve pas Tom's.`nCase « Aussi dans les dossiers » : les mots peuvent aussi être dans le nom des dossiers.`nRésultats au fil de la frappe une fois l'index construit. Vide = tous les jeux du dossier."))
$txtLibFilter.Add_KeyDown({ if ($_.KeyCode -eq 'Enter') { $script:LibSearchAt = $null; Set-LibSearchView; Update-Library } })
$txtLibFilter.Add_TextChanged({ $script:LibSearchAt = (Get-Date).AddMilliseconds(350); Set-LibSearchView })

$btnLibFilter = New-Object System.Windows.Forms.Button
$btnLibFilter.Text = (T 'Chercher'); $btnLibFilter.Location = '274,8'; $btnLibFilter.Width = 36
$btnLibFilter.Add_Click({ $script:LibSearchAt = $null; Set-LibSearchView; Update-Library })

# 12.8 (lot 4a, A3 § 4.2 n° 8) : recherche sur le nom du fichier par defaut ; ancienne regle (chemin complet) sur demande
$chkLibInDirs = New-Object System.Windows.Forms.CheckBox
$chkLibInDirs.Text = (T 'Aussi dans les dossiers'); $chkLibInDirs.Location = '412,35'; $chkLibInDirs.Width = 170
$tip.SetToolTip($chkLibInDirs, (T 'Cherche aussi les mots dans le nom des dossiers (chemin complet depuis la racine), comme avant la version 12.8.'))
$chkLibInDirs.Add_CheckedChanged({ if ($txtLibFilter.Text.Trim()) { Update-Library } })

$chkLibImgOnly = New-Object System.Windows.Forms.CheckBox
$chkLibImgOnly.Text = (T 'Images seulement'); $chkLibImgOnly.Location = '590,35'; $chkLibImgOnly.Width = 140
$chkLibImgOnly.Add_CheckedChanged({ Update-Library })

$btnLibReindex = New-Object System.Windows.Forms.Button
$btnLibReindex.Text = (T 'Réindexer'); $btnLibReindex.Location = '414,2'; $btnLibReindex.Width = 95
$tip.SetToolTip($btnLibReindex, (T "Reconstruit l'index de la racine (en arrière-plan). À faire après l'ajout ou le déplacement de fichiers."))
$btnLibReindex.Add_Click({ Start-LibIndex $true })

# 12.8 (lot 4a, A3 § 4.2 n° 7) : filtres de la liste (inactifs dans l affichage « Dossiers »). 12.12 (lot B) : places par
# Update-LibLayout (130), sans panneau en ligne ; le premier choix de chaque liste dit ce qu elle filtre
$cmbLibFmt = New-Object System.Windows.Forms.ComboBox
$cmbLibFmt.DropDownStyle = 'DropDownList'; $cmbLibFmt.Width = 130; $cmbLibFmt.Location = '318,9'
[void]$cmbLibFmt.Items.Add((T 'Tous les formats')); $cmbLibFmt.SelectedIndex = 0
$tip.SetToolTip($cmbLibFmt, (T 'Formats présents dans les résultats de la recherche.'))
$cmbLibFmt.Add_SelectedIndexChanged({ Update-LibFilters })

$cmbLibLang = New-Object System.Windows.Forms.ComboBox
$cmbLibLang.DropDownStyle = 'DropDownList'; $cmbLibLang.Width = 140; $cmbLibLang.Location = '454,9'
[void]$cmbLibLang.Items.Add((T 'Toutes les langues')); $cmbLibLang.SelectedIndex = 0
$tip.SetToolTip($cmbLibLang, (T "Langues indiquées dans le nom (TOSEC : (fr), (en-de) ; No-Intro : (En,Fr)), ou langue du pays (TOSEC : (DE) ; en gris dans la liste). « M3 » : trois langues, non détaillées."))
$cmbLibLang.Add_SelectedIndexChanged({ Update-LibFilters })

$chkLibHideMod = New-Object System.Windows.Forms.CheckBox
$chkLibHideMod.Text = (T 'Masquer les copies modifiées'); $chkLibHideMod.AutoSize = $true; $chkLibHideMod.Location = '170,41'
$tip.SetToolTip($chkLibHideMod, (T 'Masque les copies dont le nom porte une mention TOSEC de modification : [cr] déplombée, [f] corrigée, [h] et [m] modifiée, [p] pirate, [t] entraîneur, [tr] traduite.'))
$chkLibHideMod.Add_CheckedChanged({ Update-LibFilters })

$chkLibOrig = New-Object System.Windows.Forms.CheckBox
$chkLibOrig.Text = (T 'Originaux seulement'); $chkLibOrig.AutoSize = $true; $chkLibOrig.Location = '10,41'
$tip.SetToolTip($chkLibOrig, (T "Sans liste de référence : ne garde que les IPF de structure SPS (bloc INFO lu dans le fichier : publication, révision, disquette). C'est un indice d'origine, pas une preuve.`nAvec une liste de référence (bouton « Liste de référence… ») : ne garde que les fichiers officiels, identiques à une entrée de la liste."))
$chkLibOrig.Add_CheckedChanged({ Update-LibFilters })

# FIX4B (revue du lot 4) : compteur sous la liste, sur toute sa largeur (dans la ligne des filtres, il ne restait que
# 142 px a 800 px de large : « 2 affiché(s), 3 masqué(s) » et l avancement de l analyse etaient coupes)
$lblLibCount = New-Object System.Windows.Forms.Label
$lblLibCount.Location = '10,316'; $lblLibCount.Size = '448,18'; $lblLibCount.AutoEllipsis = $true
$lblLibCount.Text = ''; $lblLibCount.ForeColor = 'DimGray'

$treeLib = New-Object System.Windows.Forms.TreeView
$treeLib.Location = '10,68'; $treeLib.Size = '448,244'; $treeLib.Visible = $false
$treeLib.HideSelection = $false
$treeLib.Add_BeforeExpand({ Expand-LibNode $_.Node })
$treeLib.Add_AfterSelect({ Show-LibSelection $_.Node })

# 12.8 (lot 4a, A3 § 4.2 n° 2 et 3, D18) : liste des fichiers, colonnes et tri par colonne ; badge de format et d etat
# (pictogrammes du lot 3) dans la premiere colonne. 12.12 (lot B) : cette liste est celle des fichiers du jeu choisi
# (variantes et disquettes), dans le panneau de droite, sans groupes ; la liste des jeux est $lvGames, plus bas
$imgLibBadge = New-Object System.Windows.Forms.ImageList
$imgLibBadge.ColorDepth = [System.Windows.Forms.ColorDepth]::Depth32Bit
$imgLibBadge.ImageSize = New-Object System.Drawing.Size(42, 16)

$lvLib = New-Object System.Windows.Forms.ListView
$lvLib.Location = '466,90'; $lvLib.Size = '312,84'
$lvLib.View = [System.Windows.Forms.View]::Details
$lvLib.FullRowSelect = $true; $lvLib.HideSelection = $false; $lvLib.MultiSelect = $false
$lvLib.ShowGroups = $false; $lvLib.ShowItemToolTips = $true; $lvLib.Visible = $false
$lvLib.SmallImageList = $imgLibBadge
$script:LibColTitles = @((T 'Variante'), (T 'Disq.'), (T 'Version'), (T 'Langue'), (T 'État'), (T 'Format'), (T 'Taille'), (T 'Dossier'))
# FIX4B (revue du lot 4) : largeur au moins celle du titre (« Language » en anglais ; colonne triee : Set-LibSort) ;
# « Etat » de 100 px (« officiel SPS », « manque 3 ») ; les cinq premieres colonnes tiennent a 800 px de large
$libColW = @(150, 44, 56, 50, 100, 50, 62, 140)
for ($libColI = 0; $libColI -lt $script:LibColTitles.Count; $libColI++) { [void]$lvLib.Columns.Add($script:LibColTitles[$libColI], (Get-LibColumnWidth $script:LibColTitles[$libColI] $libColW[$libColI])) }
$script:LibColW = @($lvLib.Columns | ForEach-Object { $_.Width })      # largeurs de depart, rendues par Set-LibSort
$lvLib.Columns[6].TextAlign = [System.Windows.Forms.HorizontalAlignment]::Right
$lvLib.Add_SelectedIndexChanged({
    if ($lvLib.SelectedItems.Count -gt 0) { Show-LibDetails $lvLib.SelectedItems[0].Tag }
    elseif (-not $script:LibRendering) { Clear-LibDetails }
})
$lvLib.Add_ColumnClick({ Set-LibSort $_.Column })

# 12.8 (lot 4a, A3 § 4.1) : panneau de details : titre, vignette, informations, documents associes et entrees d archive
$lblLibTitle = New-Object System.Windows.Forms.Label
$lblLibTitle.Location = '466,68'; $lblLibTitle.Size = '312,18'
$lblLibTitle.Font = $bold; $lblLibTitle.AutoEllipsis = $true; $lblLibTitle.ForeColor = $script:Theme.Accent2

# FIX4B (revue du lot 4) : position et taille de la vignette, du texte et de la liste du bas calculees d apres la hauteur
# de la page (Update-LibPanelLayout) ; vignette de 72 px reduite au besoin
$picLibThumb = New-Object System.Windows.Forms.PictureBox
$picLibThumb.Location = '466,121'; $picLibThumb.Size = '72,72'; $picLibThumb.Visible = $false
$picLibThumb.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom

$txtLibInfo = New-Object System.Windows.Forms.TextBox
$txtLibInfo.Location = '466,121'; $txtLibInfo.Size = '312,97'
$txtLibInfo.Multiline = $true; $txtLibInfo.ReadOnly = $true; $txtLibInfo.Font = New-Object System.Drawing.Font('Segoe UI', 9); $txtLibInfo.ForeColor = [System.Drawing.Color]::FromArgb(40,44,52)
$txtLibInfo.ScrollBars = 'Vertical'
$txtLibInfo.BackColor = [System.Drawing.SystemColors]::Control

$lstLibDocs = New-Object System.Windows.Forms.ListBox
$lstLibDocs.Location = '466,222'; $lstLibDocs.Size = '312,36'
$lstLibDocs.IntegralHeight = $false; $lstLibDocs.HorizontalScrollbar = $true
$lstLibDocs.Font = New-Object System.Drawing.Font('Segoe UI', 9)      # FIX4B : comme le texte ; deux lignes entieres en 36 px
$tip.SetToolTip($lstLibDocs, (T "Documents associés au jeu (même titre, dossier du jeu, ou media\<titre>\) et entrées d'une archive ZIP.`nDouble-clic : ouvre le document. Entrée image d'une archive : choisie pour l'écriture."))
$lstLibDocs.Add_SelectedIndexChanged({ Show-LibSubSelection })
$lstLibDocs.Add_DoubleClick({ if (Get-LibOpenTarget) { Open-LibDoc } })

$btnLibFast = New-Object System.Windows.Forms.Button
$btnLibFast.Text = (T 'Écriture rapide'); $btnLibFast.Location = '466,262'; $btnLibFast.Size = '154,34'; $btnLibFast.Font = $bold
$btnLibFast.Enabled = $false; $btnLibFast.Visible = $false
$tip.SetToolTip($btnLibFast, (T "Écrit l'image sélectionnée en une passe, les deux têtes ensemble : image entière, profil de précompensation Auto,`neffacement avant l'écriture (haute fréquence en double densité, pré-effacement en haute densité), effacement des pistes vides, vérification gw, 10 essais, sans contrôle complet des pistes.`nSans calibration commune pour la famille de l'image, le lecteur est d'abord calibré : la disquette reçoit le motif de test, puis l'image."))
# 12.10 (relecture de la RC) : cas sans calibration automatique (Start-PresetWrite : lecteur cible, Test rapide, haute
# densite, image que la calibration ne mesure pas)
$tip.SetToolTip($btnLibFast, $tip.GetToolTip($btnLibFast) + "`n" + (T "Pas de calibration automatique avec un lecteur cible choisi dans l'onglet Écriture (écriture avec la courbe croisée, ou refus sans elle), au « Test rapide » (mesure de la disquette à la place, écriture refusée sans référence), en haute densité, ni pour une image que la calibration ne mesure pas (flux, FM, GCR, densité non établie)."))
$tip.SetToolTip($btnLibFast, $tip.GetToolTip($btnLibFast) + "`n" + (T 'Test rapide choisi dans l''onglet Écriture : avant l''écriture, le niveau de la courbe est mesuré sur la disquette à écrire (4 à 9 cylindres par tête, 1 à 3 écritures du motif par piste).'))
$btnLibFast.Add_Click({ Start-UnattendedWrite; Start-LibWrite 'fast' })   # 12.9 (S1) : ecriture sans surveillance
$btnLibSlow = New-Object System.Windows.Forms.Button
# 12.12 rc9 (interface lot C) : un seul bouton, « Ecrire sur disquette », qui ouvre la page « Ecrire » (522, 147) ; le choix
# rapide, soignee ou sur mesure s y fait. « Ecriture rapide » ($btnLibFast) reste construit, masque (Update-LibLayout)
$btnLibSlow.Text = (T 'Écrire sur disquette'); $btnLibSlow.Location = '624,262'; $btnLibSlow.Size = '154,34'; $btnLibSlow.Font = $bold
$btnLibSlow.Enabled = $false
$tip.SetToolTip($btnLibSlow, (T "Écrit la tête 0 puis la tête 1, chacune avec sa précompensation, puis contrôle toutes les pistes`net réécrit les pistes faibles, 3 passes au plus. Mêmes paramètres que l'écriture rapide.`nSans calibration par tête pour la famille de l'image, chaque tête est d'abord calibrée : la disquette reçoit le motif de test, puis l'image."))
$tip.SetToolTip($btnLibSlow, $tip.GetToolTip($btnLibSlow) + "`n" + (T "Pas de calibration automatique avec un lecteur cible choisi dans l'onglet Écriture (écriture avec la courbe croisée, ou refus sans elle), au « Test rapide » (mesure de la disquette à la place, écriture refusée sans référence), en haute densité, ni pour une image que la calibration ne mesure pas (flux, FM, GCR, densité non établie)."))   # 12.10 (relecture de la RC) : comme btnLibFast
$tip.SetToolTip($btnLibSlow, $tip.GetToolTip($btnLibSlow) + "`n" + (T 'Test rapide choisi dans l''onglet Écriture : avant l''écriture, le niveau de la courbe est mesuré sur la disquette à écrire (4 à 9 cylindres par tête, 1 à 3 écritures du motif par piste).'))
# 12.10 (relecture de la RC) : ecriture lente, liste « Mesure » a « complete, au motif » : mesure complete de cette disquette
# (Get-LevelBeforeWriteKind, Start-LevelBeforeWrite)
$tip.SetToolTip($btnLibSlow, $tip.GetToolTip($btnLibSlow) + "`n" + (T "Avec « complète, au motif » dans la liste « Mesure : » de l'onglet Écriture, cette mesure est une mesure complète de cette disquette, sur tous ses cylindres (26 à 31 min)."))
# 12.11 (L12a) : la case du prechauffage est dans les options avancees de l onglet Ecriture (lot L9) : l infobulle le dit
$tip.SetToolTip($btnLibSlow, $tip.GetToolTip($btnLibSlow) + "`n" + (T "Écriture lente : le lecteur est d'abord préchauffé par des lectures sans écriture (case « Préchauffer le lecteur avant l'écriture lente », dans les options avancées de l'onglet Écriture ; bouton « Passer le préchauffage » pendant l'attente)."))
$tip.SetToolTip($btnLibSlow, (T "Ouvre la page d'écriture de l'image sélectionnée : lecteurs, façon d'écrire (rapide, soignée ou sur mesure), ce qui va se passer, puis ÉCRIRE LA DISQUETTE."))
$btnLibSlow.Add_Click({ Open-WritePage })                  # 12.12 rc9 : page « Ecrire » ; l ecriture sans surveillance part de son bouton

$btnLibOpen = New-Object System.Windows.Forms.Button
# 12.12 (lot B) : « Ouvrir » et « Ouvrir le dossier » en icones sur la ligne du titre (une rangee de boutons en moins
# dans le panneau) ; leur texte est dans leur infobulle
$btnLibOpen.AccessibleName = (T 'Ouvrir'); $btnLibOpen.Location = '714,66'; $btnLibOpen.Size = '30,24'
$btnLibOpen.Enabled = $false
$tip.SetToolTip($btnLibOpen, (T 'Ouvre le document sélectionné (liste ou documents associés) avec l''application par défaut.'))
$btnLibOpen.Add_Click({ Open-LibDoc })

$btnLibExplore = New-Object System.Windows.Forms.Button
$btnLibExplore.Text = (T 'Ouvrir le dossier'); $btnLibExplore.Location = '748,66'; $btnLibExplore.Size = '30,24'
$btnLibExplore.Add_Click({
    # 12.8 (lot 4a) : element du panneau de details (liste des resultats ou arborescence) ; entree d archive : l archive
    $c = $script:LibCur
    if (-not $c) { return }
    $p = if ($c.Kind -eq 'zipentry') { $c.ZipPath } else { $c.Path }
    if ($p -and (Test-Path -LiteralPath $p)) {
        if ((Get-Item -LiteralPath $p).PSIsContainer) { Start-Process explorer.exe "`"$p`"" }
        else { Start-Process explorer.exe "/select,`"$p`"" }
    } elseif ($p) {
        # 12.12 rc8 : fichier au chemin de 260 caracteres et plus, que ces commandes n atteignent pas : son dossier
        $libExpDir = [System.IO.Path]::GetDirectoryName($p)
        if ($libExpDir -and (Test-Path -LiteralPath $libExpDir)) { Start-Process explorer.exe "`"$libExpDir`"" }
    }
})

# 12.12 (interface, lot B) : liste des jeux en trois affichages, comme l Explorateur de Windows (grandes icones, petites
# icones, details ; rc8 : « Liste » retire) ; l arborescence devient l affichage « Dossiers ». Liste virtuelle : une ligne n est creee que
# pour un jeu affiche (Get-LibGameItem, 130). Trois listes d images de meme rang : initiales, puis vignettes des jeux
# affiches (Initialize-LibTiles, Set-LibGameCover)
$imgLibGameL = New-Object System.Windows.Forms.ImageList
$imgLibGameL.ColorDepth = [System.Windows.Forms.ColorDepth]::Depth32Bit; $imgLibGameL.ImageSize = New-Object System.Drawing.Size([int]$script:LibIconCellW, 78)      # rc8 : image plus large que le pave dessine (Initialize-LibTiles)
$imgLibGameM = New-Object System.Windows.Forms.ImageList
$imgLibGameM.ColorDepth = [System.Windows.Forms.ColorDepth]::Depth32Bit; $imgLibGameM.ImageSize = New-Object System.Drawing.Size(24, 24)
$imgLibGameS = New-Object System.Windows.Forms.ImageList
$imgLibGameS.ColorDepth = [System.Windows.Forms.ColorDepth]::Depth32Bit; $imgLibGameS.ImageSize = New-Object System.Drawing.Size(16, 16)

$lvGames = New-Object System.Windows.Forms.ListView
$lvGames.Location = '10,68'; $lvGames.Size = '448,244'
$lvGames.VirtualMode = $true; $lvGames.MultiSelect = $false; $lvGames.HideSelection = $false; $lvGames.FullRowSelect = $true
$lvGames.ShowItemToolTips = $true
$lvGames.LargeImageList = $imgLibGameL; $lvGames.SmallImageList = $imgLibGameS
[void]$lvGames.Columns.Add((T 'Jeu'), 230)
$libGameCol = $lvGames.Columns.Add((T 'Disquettes'), (Get-LibColumnWidth (T 'Disquettes') 70)); $libGameCol.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Center
[void]$lvGames.Columns.Add((T 'Format'), (Get-LibColumnWidth (T 'Format') 70))
[void]$lvGames.Columns.Add((T 'Langues'), (Get-LibColumnWidth (T 'Langues') 70))
[void]$lvGames.Columns.Add((T 'État'), (Get-LibColumnWidth (T 'État') 110))
# 12.13 : tri par colonne (Set-LibGameSort, 130) : titres et largeurs de depart des colonnes, clic sur un en-tete
$script:LibGameColTitles = @($lvGames.Columns | ForEach-Object { [string]$_.Text })
$script:LibGameColW0 = @($lvGames.Columns | ForEach-Object { [int]$_.Width })
$lvGames.Add_ColumnClick({ Set-LibGameSort $_.Column })
# Colonne « Jeu » : elle prend la place restante (Update-LibLayout) tant que l utilisateur ne l a pas reglee lui-meme
$lvGames.Add_ColumnWidthChanged({
    if ($script:LibRendering -or $_.ColumnIndex -ne 0 -or $script:LibView -ne 'details') { return }
    $script:LibGameColUser = $true; $script:LibGameColW = [int]$lvGames.Columns[0].Width
})
$lvGames.View = [System.Windows.Forms.View]::LargeIcon
# 12.12 rc8 : double tampon des deux listes (LVS_EX_DOUBLEBUFFER) : la liste des jeux, redessinee a chaque arrivee de
# jeux pendant l analyse des noms, clignotait. Propriete protegee de Control, posee par reflexion (ni classe derivee ni
# Add-Type) ; sans elle, les listes restent comme avant
try {
    $libDblProp = [System.Windows.Forms.Control].GetProperty('DoubleBuffered', [System.Reflection.BindingFlags]'NonPublic, Instance')
    foreach ($libDblList in @($lvGames, $lvLib)) { $libDblProp.SetValue($libDblList, $true, $null) }
} catch { }
$lvGames.Add_RetrieveVirtualItem({
    $libI = $_.ItemIndex
    if ($libI -ge 0 -and $libI -lt $script:LibGames.Length) { $_.Item = Get-LibGameItem $script:LibGames[$libI] }
    else { $_.Item = [System.Windows.Forms.ListViewItem]::new('') }
})
$lvGames.Add_SelectedIndexChanged({
    # Jeu choisi : ses fichiers dans le panneau de droite. Plus aucune ligne choisie (clic dans le vide, passage d un jeu
    # a un autre) : le panneau garde le dernier jeu choisi (Invoke-LibGamePick, 130)
    Invoke-LibGamePick
})
# 12.13 : touche de deplacement tenue dans la liste des jeux : le panneau de droite n est plus rempli a chaque ligne
# traversee, mais au relachement de la touche, pour le seul jeu alors choisi. Relachement que la liste ne voit pas
# (fenetre quittee touche tenue) : le panneau est rempli quand la liste perd le focus, et un clic remet l etat a zero
$script:LibNavKeys = @([System.Windows.Forms.Keys]::Up, [System.Windows.Forms.Keys]::Down, [System.Windows.Forms.Keys]::Left, [System.Windows.Forms.Keys]::Right,
                       [System.Windows.Forms.Keys]::PageUp, [System.Windows.Forms.Keys]::PageDown, [System.Windows.Forms.Keys]::Home, [System.Windows.Forms.Keys]::End)
$lvGames.Add_KeyDown({ if ($script:LibNavKeys -contains $_.KeyCode) { $script:LibNavKey = $true } })
$lvGames.Add_KeyUp({ if ($script:LibNavKey) { $script:LibNavKey = $false; Invoke-LibGamePick -Flush } })
$lvGames.Add_LostFocus({ if ($script:LibNavKey -or $script:LibPanePending) { $script:LibNavKey = $false; Invoke-LibGamePick -Flush } })
$lvGames.Add_MouseDown({ $script:LibNavKey = $false })
# Frappe d une lettre : premier jeu dont le titre commence ainsi
$lvGames.Add_SearchForVirtualItem({ if ($_.IsTextSearch) { $_.Index = Find-LibGameIndex ([string]$_.Text) ([int]$_.StartIndex) } })

$lblLibView = New-Label (T 'Affichage :') '560,43'
$cmbLibView = New-Object System.Windows.Forms.ComboBox
$cmbLibView.DropDownStyle = 'DropDownList'; $cmbLibView.Width = 150; $cmbLibView.Location = '628,39'
foreach ($libViewText in @((T 'Grandes icônes'), (T 'Petites icônes'), (T 'Détails'), (T 'Dossiers'))) { [void]$cmbLibView.Items.Add($libViewText) }
$cmbLibView.SelectedIndex = 0
$tip.SetToolTip($cmbLibView, (T "Affichage de la Bibliothèque : les jeux en grandes icônes, en petites icônes ou avec leurs colonnes (Détails).`n« Dossiers » montre l'arborescence des dossiers, des fichiers et du contenu des archives ZIP."))
$cmbLibView.Add_SelectedIndexChanged({
    if ($script:LibRendering) { return }
    $libV = (Get-LibViewCodes)[[math]::Max(0, $cmbLibView.SelectedIndex)]
    if ($libV -eq $script:LibView) { return }
    $libWasList = $script:LibListMode
    Set-LibView $libV
    # Entre la liste des jeux et l arborescence : contenu a charger ; entre deux affichages de la liste : rien a relire
    if ($libWasList -ne $script:LibListMode -or ($script:LibListMode -and $null -eq $script:LibScan)) { Update-Library }
})

# Bandeau « Dossier et options » : dossier de la Bibliotheque, actualisation, index, liste de reference et options de la
# recherche ; replie par defaut, deplie par son bouton, ou de lui-meme tant qu aucun dossier n est regle (Set-LibRootShown)
$btnLibFolder = New-Object System.Windows.Forms.Button
$btnLibFolder.Text = (T 'Dossier et options'); $btnLibFolder.Location = '622,8'; $btnLibFolder.Size = '156,26'
$tip.SetToolTip($btnLibFolder, (T "Montre ou masque le bandeau du dossier de la Bibliothèque : dossier des images, actualisation, index, liste de référence et options de la recherche."))
$btnLibFolder.Add_Click({ Set-LibRootShown (-not $script:LibRootShown) })
$pnlLibRoot = New-Object System.Windows.Forms.Panel
$pnlLibRoot.Location = '6,8'; $pnlLibRoot.Size = '770,62'; $pnlLibRoot.Visible = $false; $pnlLibRoot.BackColor = $script:Theme.Window
$lblLibRoot = New-Label (T 'Dossier :') '4,7'
$pnlLibRoot.Controls.AddRange(@($lblLibRoot, $txtLibRoot, $btnLibRoot, $btnLibRefresh, $btnLibReindex, $btnLibDat, $lblLibDat, $btnLibDatClear, $chkLibInDirs, $chkLibImgOnly))

# 12.12 rc8 : deux separateurs a faire glisser : entre la liste des jeux et le panneau du jeu (largeur du panneau), sous
# la liste des fichiers du jeu (sa hauteur). Double-clic : taille automatique. Glissement abandonne si le bouton n est plus
# tenu (relachement recu par une autre fenetre). La page est placee a la main (Update-LibLayout,
# sans ancrage ni SplitContainer) : chaque separateur est un panneau etroit qui suit la souris tant que le bouton est tenu
$splLibV = New-Object System.Windows.Forms.Panel
$splLibV.Size = '6,100'; $splLibV.Cursor = [System.Windows.Forms.Cursors]::VSplit
$tip.SetToolTip($splLibV, (T 'Faites glisser pour élargir ou rétrécir le panneau du jeu. Double-clic : largeur automatique.'))
$splLibV.Add_MouseDown({ if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $script:LibDrag = @{ At = [int][System.Windows.Forms.Cursor]::Position.X; From = [int]($btnLibSlow.Right - $lblLibTitle.Left) } } })
$splLibV.Add_MouseMove({ if ($script:LibDrag -and [System.Windows.Forms.Control]::MouseButtons -ne [System.Windows.Forms.MouseButtons]::Left) { $script:LibDrag = $null }; if ($script:LibDrag) { Set-LibPaneWidth ([int]($script:LibDrag.From - ([System.Windows.Forms.Cursor]::Position.X - $script:LibDrag.At))) } })
$splLibV.Add_MouseUp({ $script:LibDrag = $null })
$splLibV.Add_DoubleClick({ $script:LibDrag = $null; Set-LibPaneWidth 0 })
$splLibH = New-Object System.Windows.Forms.Panel
$splLibH.Size = '100,5'; $splLibH.Cursor = [System.Windows.Forms.Cursors]::HSplit; $splLibH.Visible = $false
$tip.SetToolTip($splLibH, (T 'Faites glisser pour agrandir ou réduire la liste des fichiers du jeu. Double-clic : hauteur automatique.'))
$splLibH.Add_MouseDown({ if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $script:LibDrag = @{ At = [int][System.Windows.Forms.Cursor]::Position.Y; From = [int]$lvLib.Height } } })
$splLibH.Add_MouseMove({ if ($script:LibDrag -and [System.Windows.Forms.Control]::MouseButtons -ne [System.Windows.Forms.MouseButtons]::Left) { $script:LibDrag = $null }; if ($script:LibDrag) { Set-LibFilesHeight ([int][math]::Max(46, $script:LibDrag.From + ([System.Windows.Forms.Cursor]::Position.Y - $script:LibDrag.At))) } })
$splLibH.Add_MouseUp({ $script:LibDrag = $null })
$splLibH.Add_DoubleClick({ $script:LibDrag = $null; Set-LibFilesHeight 0 })

$tabL.Controls.AddRange(@($splLibV, $splLibH, $pnlLibRoot, $txtLibFilter, $btnLibFilter, $cmbLibFmt, $cmbLibLang, $btnLibFolder, $chkLibOrig, $chkLibHideMod, $lblLibView, $cmbLibView,
    $lvGames, $treeLib, $lblLibCount, $lblLibTitle, $lvLib, $picLibThumb, $txtLibInfo, $lstLibDocs, $btnLibFast, $btnLibSlow, $btnLibOpen, $btnLibExplore))
# 12.12 (lot B) : toute la page est placee d apres sa taille (Update-LibLayout, 130), sans ancrage
$tabL.Add_Resize({ Update-LibLayout })
# 12.8 (lot 4b) : liste de reference enregistree, lue a la premiere ouverture de l onglet (etat affiche a cote du bouton)
# 12.15 rc2 (D8-q) : liste de la Bibliotheque faite au premier affichage de sa page apres le demarrage (Invoke-StartDeferred, 130)
$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabL) { [void](Get-LibDat); if ($script:LibStartPending -and $script:UiReady) { Update-Library } } })

