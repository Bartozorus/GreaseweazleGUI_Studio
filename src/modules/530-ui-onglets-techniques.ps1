# ============================== LECTURE ========================================
$tabR = New-TabPage (T 'Lecture / Dump')

$txtRFile = New-Object System.Windows.Forms.TextBox
$txtRFile.Location = '90,13'; $txtRFile.Width = 650; $txtRFile.Anchor = 'Top,Left,Right'
$btnRFile = New-Object System.Windows.Forms.Button
$btnRFile.Text = '...'; $btnRFile.Location = '745,12'; $btnRFile.Width = 30; $btnRFile.Anchor = 'Top,Right'

$cmbRFmt = New-Object System.Windows.Forms.ComboBox
$cmbRFmt.Location = '90,43'; $cmbRFmt.Width = 200
[void]$cmbRFmt.Items.AddRange($Formats)

$btnRFile.Add_Click({
    $d = New-Object System.Windows.Forms.SaveFileDialog
    $d.Filter = (T 'Flux SCP (préservation)|*.scp|ADF (AmigaDOS)|*.adf|Kryoflux stream|*.raw|HFE|*.hfe|Tous|*.*')
    if ($txtRFile.Text) { $p = Split-Path -Parent $txtRFile.Text; if ($p -and (Test-Path -LiteralPath $p)) { $d.InitialDirectory = $p } }
    elseif ($txtLibRoot.Text -and (Test-Path -LiteralPath $txtLibRoot.Text)) { $d.InitialDirectory = $txtLibRoot.Text }
    if ($d.ShowDialog() -eq 'OK') {
        $txtRFile.Text = $d.FileName
        if ($d.FileName -match '\.adf$') { $cmbRFmt.SelectedItem = 'amiga.amigados' } else { $cmbRFmt.SelectedIndex = 0 }
    }
})

$numRevs = New-Object System.Windows.Forms.NumericUpDown
$numRevs.Location = '110,74'; $numRevs.Width = 55
$numRevs.Minimum = 1; $numRevs.Maximum = 30
$tip.SetToolTip($numRevs, (T 'Tours lus par piste. 5 recommandés pour l''archivage flux (SCP).'))

$numRRetries = New-Object System.Windows.Forms.NumericUpDown
$numRRetries.Location = '255,74'; $numRRetries.Width = 55
$numRRetries.Minimum = 0; $numRRetries.Maximum = 50

$txtRTracks = New-Object System.Windows.Forms.TextBox
$txtRTracks.Location = '415,74'; $txtRTracks.Width = 160

$chkRRaw = New-Object System.Windows.Forms.CheckBox
$chkRRaw.Text = (T 'Flux brut (--raw)'); $chkRRaw.Location = '90,105'; $chkRRaw.Width = 290
$chkRRev = New-Object System.Windows.Forms.CheckBox
$chkRRev.Text = (T 'Face B flippy (--reverse)'); $chkRRev.Location = '390,105'; $chkRRev.Width = 100

$cmbRDensel = New-Object System.Windows.Forms.ComboBox
$cmbRDensel.Location = '90,135'; $cmbRDensel.Width = 60; $cmbRDensel.DropDownStyle = 'DropDownList'
[void]$cmbRDensel.Items.AddRange(@('(non)','H','L'))

$txtRDiskdefs = New-Object System.Windows.Forms.TextBox
$txtRDiskdefs.Location = '250,135'; $txtRDiskdefs.Width = 325
$btnRDiskdefs = New-Object System.Windows.Forms.Button
$btnRDiskdefs.Text = '...'; $btnRDiskdefs.Location = '580,134'; $btnRDiskdefs.Width = 30
$tip.SetToolTip($btnRDiskdefs, (T 'Choisir un fichier diskdefs (*.cfg) : définitions de formats personnalisées, passées à gw par --diskdefs.'))   # 12.11 finale (affichage) : bouton a icone seule (540)
$btnRDiskdefs.Add_Click({
    $d = New-Object System.Windows.Forms.OpenFileDialog
    $d.Filter = (T 'diskdefs|*.cfg|Tous|*.*'); $d.InitialDirectory = $script:AppDir
    if ($d.ShowDialog() -eq 'OK') { $txtRDiskdefs.Text = $d.FileName }
})

$btnRead = New-Object System.Windows.Forms.Button
$btnRead.Text = (T 'LIRE LA DISQUETTE'); $btnRead.Location = '90,175'; $btnRead.Size = '250,40'; $btnRead.Font = $bold
$btnRead.Add_Click({
    if (-not $txtRFile.Text.Trim()) {
        [void](Show-AppMessage (T 'Indiquez un fichier de sortie.') (T 'Erreur') 'OK' 'Warning'); return
    }
    $a = @('read') + (Get-CommonArgs)
    $a += "--revs=$($numRevs.Value)"
    $a += "--retries=$($numRRetries.Value)"
    $outExt = [System.IO.Path]::GetExtension($txtRFile.Text.Trim().Trim('"')).ToLower()
    $fmtSet = ($cmbRFmt.Text -and $cmbRFmt.Text -ne '(auto)')
    $raw = $chkRRaw.Checked
    if (@('.scp', '.raw') -contains $outExt -and $fmtSet -and -not $raw) {
        # Sans --raw, gw enregistre un flux reconstitue a partir des secteurs decodes (read.py) : choix laisse a l utilisateur
        Append-Log (T 'Lecture : flux avec un format, sans « Flux brut » : gw enregistre un flux reconstitué à partir des secteurs décodés ; les pistes protégées ou illisibles ne sont pas conservées telles quelles. Cochez « Flux brut (--raw) » pour garder le flux réel.')
    }
    if (@('.adf', '.img', '.ima', '.st', '.dsk') -contains $outExt -and $raw) { $raw = $false; Append-Log (T 'Lecture : image secteur, --raw ignoré (gw le refuse pour ce type de fichier).') }
    if ($raw) { $a += '--raw' }
    if ($chkRRev.Checked) { $a += '--reverse' }
    if ($cmbRFmt.Text -and $cmbRFmt.Text -ne '(auto)') { $a += "--format=$($cmbRFmt.Text)" }
    if ($txtRTracks.Text.Trim())      { $a += "--tracks=$($txtRTracks.Text.Trim())" }
    if ($cmbRDensel.Text -ne '(non)') { $a += "--densel=$($cmbRDensel.Text)" }
    if ($txtRDiskdefs.Text.Trim())    { $a += "--diskdefs=`"$($txtRDiskdefs.Text.Trim())`"" }
    $a += "`"$($txtRFile.Text)`""
    Start-Gw $a
})

$tabR.Controls.AddRange(@((New-Label (T 'Sortie :') '10,17'), $txtRFile, $btnRFile,
    (New-Label (T 'Format :') '10,47'), $cmbRFmt,
    (New-Label (T 'Tours :') '10,77'), $numRevs,
    (New-Label (T 'Essais :') '190,77'), $numRRetries,
    (New-Label (T 'Pistes :') '355,77'), $txtRTracks,
    $chkRRaw, $chkRRev,
    (New-Label (T 'Densel :') '10,138'), $cmbRDensel,
    (New-Label (T 'Diskdefs :') '165,138'), $txtRDiskdefs, $btnRDiskdefs,
    $btnRead))

# ============================== CONVERSION =====================================
$tabCv = New-TabPage 'Conversion'

$txtCvIn = New-Object System.Windows.Forms.TextBox
$txtCvIn.Location = '90,13'; $txtCvIn.Width = 650; $txtCvIn.Anchor = 'Top,Left,Right'
$btnCvIn = New-Object System.Windows.Forms.Button
$btnCvIn.Text = '...'; $btnCvIn.Location = '745,12'; $btnCvIn.Width = 30; $btnCvIn.Anchor = 'Top,Right'
$btnCvIn.Add_Click({
    $d = New-Object System.Windows.Forms.OpenFileDialog
    $d.Filter = (T 'Images disquette|*.scp;*.raw;*.ipf;*.adf;*.hfe;*.img;*.st;*.dsk|Tous|*.*')
    if ($txtCvIn.Text) { $p = Split-Path -Parent $txtCvIn.Text; if ($p -and (Test-Path -LiteralPath $p)) { $d.InitialDirectory = $p } }
    if ($d.ShowDialog() -eq 'OK') { $txtCvIn.Text = $d.FileName }
})

$cmbCvFmt = New-Object System.Windows.Forms.ComboBox
$cmbCvFmt.Location = '90,75'; $cmbCvFmt.Width = 200
[void]$cmbCvFmt.Items.AddRange($Formats)
$tip.SetToolTip($cmbCvFmt, (T 'Format de décodage. Nécessaire pour passer d''un flux (SCP/RAW) à un format secteur (ADF).'))

$txtCvOut = New-Object System.Windows.Forms.TextBox
$txtCvOut.Location = '90,43'; $txtCvOut.Width = 650; $txtCvOut.Anchor = 'Top,Left,Right'
$btnCvOut = New-Object System.Windows.Forms.Button
$btnCvOut.Text = '...'; $btnCvOut.Location = '745,42'; $btnCvOut.Width = 30; $btnCvOut.Anchor = 'Top,Right'
$btnCvOut.Add_Click({
    $d = New-Object System.Windows.Forms.SaveFileDialog
    $d.Filter = (T 'ADF|*.adf|SCP|*.scp|HFE|*.hfe|IMG|*.img|Tous|*.*')
    if ($d.ShowDialog() -eq 'OK') {
        $txtCvOut.Text = $d.FileName
        if ($d.FileName -match '\.adf$') { $cmbCvFmt.SelectedItem = 'amiga.amigados' }
    }
})

$txtCvTracks = New-Object System.Windows.Forms.TextBox
$txtCvTracks.Location = '415,75'; $txtCvTracks.Width = 160

$btnConvert = New-Object System.Windows.Forms.Button
$btnConvert.Text = (T 'CONVERTIR'); $btnConvert.Location = '90,120'; $btnConvert.Size = '250,40'; $btnConvert.Font = $bold
$btnConvert.Add_Click({
    if (-not (Test-Path -LiteralPath $txtCvIn.Text)) {
        [void](Show-AppMessage (T 'Fichier source introuvable.') (T 'Erreur') 'OK' 'Warning'); return
    }
    if (-not $txtCvOut.Text.Trim()) {
        [void](Show-AppMessage (T 'Indiquez un fichier de destination.') (T 'Erreur') 'OK' 'Warning'); return
    }
    # convert ne pilote pas le lecteur : pas de --drive ni --device
    $a = @('convert')
    if ($cmbCvFmt.Text -and $cmbCvFmt.Text -ne '(auto)') { $a += "--format=$($cmbCvFmt.Text)" }
    if ($txtCvTracks.Text.Trim()) { $a += "--tracks=$($txtCvTracks.Text.Trim())" }
    $a += "`"$($txtCvIn.Text)`""
    $a += "`"$($txtCvOut.Text)`""
    Start-Gw $a
})

$tabCv.Controls.AddRange(@((New-Label (T 'Source :') '10,17'), $txtCvIn, $btnCvIn,
    (New-Label (T 'Destination :') '10,47'), $txtCvOut, $btnCvOut,
    (New-Label (T 'Format :') '10,78'), $cmbCvFmt,
    (New-Label (T 'Pistes :') '355,78'), $txtCvTracks, $btnConvert))

# ============================== COMPARAISON ====================================
$tabCmp = New-TabPage (T 'Comparaison')

$txtCmpRef = New-Object System.Windows.Forms.TextBox
$txtCmpRef.Location = '90,13'; $txtCmpRef.Width = 650; $txtCmpRef.Anchor = 'Top,Left,Right'
$btnCmpRef = New-Object System.Windows.Forms.Button
$btnCmpRef.Text = '...'; $btnCmpRef.Location = '745,12'; $btnCmpRef.Width = 30; $btnCmpRef.Anchor = 'Top,Right'
$btnCmpRef.Add_Click({
    $d = New-Object System.Windows.Forms.OpenFileDialog
    $d.Filter = (T 'Images disquette|*.ipf;*.adf;*.scp;*.hfe;*.img;*.st;*.dsk;*.raw;*.d64;*.imd|Tous|*.*')
    if ($txtCmpRef.Text) { $p = Split-Path -Parent $txtCmpRef.Text; if ($p -and (Test-Path -LiteralPath $p)) { $d.InitialDirectory = $p } }
    if ($d.ShowDialog() -eq 'OK') { $txtCmpRef.Text = $d.FileName }
})

# 12.8 (lot 2) : ligne du format detecte (Update-CmpFmtFound, Compare-Images), creee avant la liste liee
$lblCmpFmtFound = New-Object System.Windows.Forms.Label
# 12.15 rc2 (D8-o) : 48 px de haut depuis le haut du bouton « COMPARER LA DISQUETTE », police de 9 points : deux lignes
# entieres pour le resultat de la detection (« ADF de 901 120 octets ; disquette 22/22 secteurs... » etait coupe a la
# premiere ligne) ; points de suspension et infobulle gardes au-dela
$lblCmpFmtFound.Location = '350,80'; $lblCmpFmtFound.Size = '425,48'; $lblCmpFmtFound.Anchor = 'Top,Left,Right'
$lblCmpFmtFound.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$lblCmpFmtFound.AutoEllipsis = $true; $lblCmpFmtFound.ForeColor = $script:Theme.Muted
$cmbCmpFmt = New-Object System.Windows.Forms.ComboBox
$cmbCmpFmt.Location = '90,46'; $cmbCmpFmt.Width = 200
# 12.8 (lot 2, D13) : « (detection automatique) » en tete, puis les formats, dans l ordre des codes du reglage
# compareFormat (compare.formatChoice) ; liste modifiable : un autre format de gw peut etre saisi, comme en 12.7
$script:CmpAutoItem = (T '(détection automatique)')
foreach ($cmpCode in @($script:SettingDefs['compareFormat'].Codes | Select-Object -First (1 + @($Formats | Where-Object { $_ -ne '(auto)' }).Count))) {
    [void]$cmbCmpFmt.Items.Add($(if ($cmpCode -eq 'auto') { $script:CmpAutoItem } else { $cmpCode }))
}
Register-SettingCtl 'compareFormat' $cmbCmpFmt
# Format saisi : reglage mis a jour des que le texte est un format de gw (une saisie incomplete ou inconnue ne change pas
# le reglage ; la comparaison prend le texte affiche, Get-CmpFormatChoice) ; element choisi : meme code que la liaison
$cmbCmpFmt.Add_TextChanged({
    if ($script:SettingSync) { return }
    $v = Get-CmpFormatChoice
    if ($v -and (ConvertTo-SettingValue 'compareFormat' $v) -ceq $v) { Set-Setting 'compareFormat' $v $this }
    else { $lblCmpFmtFound.Text = ''; $tip.SetToolTip($lblCmpFmtFound, '') }
})
$tip.SetToolTip($cmbCmpFmt, (T "Format de décodage commun : la référence est convertie dans ce format,`nla disquette est lue dans ce format, puis les deux sont comparées octet par octet.`n(détection automatique) : format déduit de la référence (taille et BPB d'un ADF, d'un ST ou d'un IMG ; décodage de deux pistes d'un IPF, d'un SCP ou d'un HFE), puis vérifié sur deux pistes de la disquette avant la lecture complète."))

$numCmpRetries = New-Object System.Windows.Forms.NumericUpDown
$numCmpRetries.Location = '365,46'; $numCmpRetries.Width = 55
$numCmpRetries.Minimum = 0; $numCmpRetries.Maximum = 50

$btnCmpFromWrite = New-Object System.Windows.Forms.Button
$btnCmpFromWrite.Text = (T 'Reprendre l''image de l''onglet Écriture'); $btnCmpFromWrite.Location = '440,41'; $btnCmpFromWrite.Size = '280,34'   # 12.8 (lot 5) : 34 px ; FIX5 : ligne 2 descendue de 3 px (3 px sous le champ Reference)
$btnCmpFromWrite.Add_Click({
    if ($txtWFile.Text) {
        $txtCmpRef.Text = $txtWFile.Text
        # 12.8 (A1 § 4.2) : onglet Ecriture sur « (auto) » : detection automatique
        if ($cmbWFmt.Text -and $cmbWFmt.Text -ne '(auto)') { Set-Combo $cmbCmpFmt $cmbWFmt.Text } else { $cmbCmpFmt.SelectedIndex = 0 }
    }
})

$btnCompare = New-Object System.Windows.Forms.Button
$btnCompare.Text = (T 'COMPARER LA DISQUETTE'); $btnCompare.Location = '90,80'; $btnCompare.Size = '250,40'; $btnCompare.Font = $bold
$btnCompare.Add_Click({ try { Start-Compare } catch { Append-Log ((T "ERREUR comparaison : {0}") -f "$($_.Exception.Message)") } })

$txtCmpResult = New-Object System.Windows.Forms.TextBox
$txtCmpResult.Location = '10,130'; $txtCmpResult.Size = '768,190'
$txtCmpResult.Anchor = 'Top,Bottom,Left,Right'
$txtCmpResult.Multiline = $true; $txtCmpResult.ReadOnly = $true; $txtCmpResult.Font = $monoBig; $txtCmpResult.ForeColor = [System.Drawing.Color]::FromArgb(40,44,52)
# 12.15 rc2 (D8-o) : barre de defilement horizontale : une ligne plus large que le cadre (chemin, format detecte) se lit
# en entier au lieu d etre coupee au bord droit
$txtCmpResult.ScrollBars = 'Both'; $txtCmpResult.WordWrap = $false
$txtCmpResult.BackColor = [System.Drawing.SystemColors]::Control

$tabCmp.Controls.AddRange(@((New-Label (T 'Référence :') '10,17'), $txtCmpRef, $btnCmpRef,
    (New-Label (T 'Format :') '10,50'), $cmbCmpFmt, (New-Label (T 'Essais :') '305,50'), $numCmpRetries, $btnCmpFromWrite,
    $btnCompare, $lblCmpFmtFound, $txtCmpResult))

# ============================== QUALITE & ALIGNEMENT ===========================
$tabAl = New-TabPage (T 'Qualité & alignement')

$script:AlColors = @{
    0 = [System.Drawing.Color]::FromArgb(86, 196, 108)    # excellent (vert franc)
    1 = [System.Drawing.Color]::FromArgb(188, 214, 94)    # bon (vert-jaune)
    2 = [System.Drawing.Color]::FromArgb(245, 176, 66)    # moyen (orange)
    3 = $script:Theme.Danger                              # mauvais (rouge) ; 12.8 (D17) : texte blanc a 5,19:1 (233,86,80 : 3,55:1)
}
# texte lisible (noir ou blanc) sur chaque couleur d'etat
$script:AlFg = @{
    0 = [System.Drawing.Color]::FromArgb(14, 46, 20)
    1 = [System.Drawing.Color]::FromArgb(40, 44, 10)
    2 = [System.Drawing.Color]::FromArgb(54, 32, 0)
    3 = [System.Drawing.Color]::White
}
$script:AlNames = @{ 0='EXCELLENT'; 1=(T 'BON'); 2=(T 'MOYEN'); 3=(T 'MAUVAIS') }
# 12.11 finale (affichage) : rangee des boutons du guide et ligne du guide ou des zones instables ($lblAlReco) reservees
# seulement quand elles servent (Set-QualityRowsRoom, 195) : hauteur de chacune avec ses ecarts (boutons de 26 px et 4 px ;
# ligne de 21 px, 3 px au-dessus et 4 px au-dessous, au lieu des 4 px entre carte et tableau), place reservee courante
$script:AlGuideRowH = 30; $script:AlBannerRowH = 24
$script:AlGuideRoom = 0; $script:AlBannerRoom = 0
# 12.11 (version finale, relecture du rendu) : marge sous le tableau, fixe (Set-QualityTableHeight, 195 : bas a 334 pour
# un onglet de 340 px)
$script:AlTableBottomGap = 6
# 12.15 rc3 (etape 12j) : hauteur que le texte de la table par motif laisse au tableau tant que l onglet le permet (en-tete, deux
# lignes, barre horizontale : Set-QualityTableHeight, 195)
$script:AlTableMinH = 90

# 12.11 finale (affichage) : rangee 1 : liste a 170 px (« Standard (0-70 pas 10) » entier), champ des cylindres a 160 px,
# liste des tetes et suite decalees : aucun libelle ne touche son champ, en francais et en anglais
$cmbAlPreset = New-Object System.Windows.Forms.ComboBox
$cmbAlPreset.Location = '70,11'; $cmbAlPreset.Width = 170; $cmbAlPreset.DropDownStyle = 'DropDownList'
[void]$cmbAlPreset.Items.AddRange(@((T 'Rapide (5 cylindres)'),(T 'Standard (0-70 pas 10)'),(T 'Complet (0-79)'),(T 'Personnalisé')))
$tip.SetToolTip($cmbAlPreset, (T "Rapide : contrôle en 30 s. Standard : tri de collection. Complet : état exhaustif d'une disquette (2-3 min)."))
$cmbAlPreset.Add_SelectedIndexChanged({
    switch ($cmbAlPreset.SelectedIndex) {
        0 { $txtAlCyls.Text = '0,20,40,60,79' }
        1 { $txtAlCyls.Text = '0,10,20,30,40,50,60,70' }
        2 { $txtAlCyls.Text = (0..79) -join ',' }
    }
})
Register-SettingCtl 'alignPreset' $cmbAlPreset   # 12.8 (point 7) : enregistre par son code (align.presetCode), plus par son texte traduit

$txtAlCyls = New-Object System.Windows.Forms.TextBox
$txtAlCyls.Location = '315,11'; $txtAlCyls.Width = 160
$tip.SetToolTip($txtAlCyls, (T 'Cylindres mesurés (0-83), séparés par des virgules.'))
$txtAlCyls.Add_TextChanged({ if ($cmbAlPreset.SelectedIndex -ne 3 -and $txtAlCyls.Focused) { $cmbAlPreset.SelectedIndex = 3 } })

$cmbAlHead = New-Object System.Windows.Forms.ComboBox
$cmbAlHead.Location = '537,11'; $cmbAlHead.Width = 55; $cmbAlHead.DropDownStyle = 'DropDownList'
[void]$cmbAlHead.Items.AddRange(@('0','1','0+1'))

$numAlRevs = New-Object System.Windows.Forms.NumericUpDown
$numAlRevs.Location = '648,11'; $numAlRevs.Width = 45
$numAlRevs.Minimum = 1; $numAlRevs.Maximum = 10
$tip.SetToolTip($numAlRevs, (T "Tours lus par piste : 3 suffit, 5 pour une disquette douteuse. En double densité et à partir de 3 tours, la stabilité compare des tours alignés ; avec 2, elle compare le nombre de flux de chaque tour, que l'index de certains lecteurs fait varier."))   # 12.8.2

$chkAlLoop = New-Object System.Windows.Forms.CheckBox
$chkAlLoop.Text = (T 'Continu'); $chkAlLoop.Location = '703,12'; $chkAlLoop.Width = 75
$tip.SetToolTip($chkAlLoop, (T 'Répète la mesure en boucle (réglage mécanique). STOP pour arrêter.'))
$numAlPause = New-Object System.Windows.Forms.NumericUpDown
# 12.14 (version finale, rendu hors ecran) : sur la ligne de la reference, 6 px avant « Exporter le tableau », de y = 76
# a 101 comme lui, precede de son libelle « Pause (s) : » ; sous « Continu » (703,36), il recouvrait le texte de la case
# du guide, et au bout de la rangee du guide il coupait le texte de la position ($lblAlPos). Positions ci-dessous :
# valeurs de depart ; la place reelle est posee par Set-AlTargetLayout (195) d apres la gauche du bouton, que
# Fit-ControlText elargit. La case du lecteur cible, sur la meme ligne, est masquee avec le guide (Update-AlTargetUi, 195)
$numAlPause.Location = '597,76'; $numAlPause.Width = 45; $numAlPause.Visible = $false; $numAlPause.Anchor = 'Top,Right'
$numAlPause.Minimum = 0; $numAlPause.Maximum = 60
# 12.11 (version finale, relecture du rendu) : affiche avec le guide : infobulle qui dit ce qu il regle
$tip.SetToolTip($numAlPause, (T 'Pause entre deux mesures en continu (s).'))
$lblAlPause = New-Object System.Windows.Forms.Label
$lblAlPause.Name = 'lblAlPause'; $lblAlPause.Text = (T 'Pause (s) :'); $lblAlPause.Location = '519,78'; $lblAlPause.Size = '76,21'
$lblAlPause.TextAlign = 'MiddleRight'; $lblAlPause.Anchor = 'Top,Right'; $lblAlPause.Visible = $false
$tip.SetToolTip($lblAlPause, (T 'Pause entre deux mesures en continu (s).'))

$btnAlStart = New-Object System.Windows.Forms.Button
$btnAlStart.Text = (T 'MESURER LA DISQUETTE'); $btnAlStart.Location = '10,40'; $btnAlStart.Size = '220,40'; $btnAlStart.Font = $bold
$tip.SetToolTip($btnAlStart, (T 'Lit les cylindres choisis avec le lecteur sélectionné dans la page « Lecteurs » et évalue l''état du support et la qualité de lecture.'))
$btnAlStart.Add_Click({
    if (-not $script:ScpStatsOk) {
        [void](Show-AppMessage (T 'Le module d''analyse SCP n''a pas pu être compilé (Add-Type).') (T 'Mesure') 'OK' 'Warning'); return
    }
    $script:AlignLoop = [bool]$chkAlLoop.Checked
    if (-not (Confirm-PatternMeasure)) { return }         # 12.15 rc3 : ecritures en attente de la table par motif (143)
    $script:AlLastMove = 0
    $script:QualView.Pass = 0                             # 12.8 (lot 3a) : nouvelle serie, passes de la mesure continue depuis 1
    $script:AlignFresh = $true                            # etape 12q : disquette pas encore reconnue depuis ce clic (Invoke-AlignAnalysis, 190)
    Start-AlignCycle
})

$btnAlRef = New-Object System.Windows.Forms.Button
# 12.11 finale (affichage) : 190 px (texte francais entier sans elargissement par Fit-ControlText), « Reinitialiser » et
# la case du guide a sa suite
$btnAlRef.Text = (T 'Fixer comme référence'); $btnAlRef.Location = '240,40'; $btnAlRef.Size = '190,40'
$tip.SetToolTip($btnAlRef, (T "Mémorise la dernière mesure comme référence (ex. : lecteur Amiga sur la même disquette).`nLes mesures suivantes affichent l'écart en %."))
$btnAlRef.Add_Click({
    if (-not $script:AlignLast) { [void](Show-AppMessage (T 'Faites d''abord une mesure.') (T 'Référence') 'OK' 'Information'); return }
    $script:AlignRef = $script:AlignLast.Clone()
    $script:AlignRefLabel = Get-AlignRefLabel $script:AlignLastInfo   # 12.11 rc3 (R7) : lecteur, tetes et heure de la mesure memorisee
    $lblAlRef.Text = ((T "Référence : {0} ({1} piste(s))") -f "$($script:AlignRefLabel)", "$($script:AlignRef.Count)")
    Append-Log ((T "Mesure : référence fixée ({0}).") -f "$($script:AlignRefLabel)")
    [void](Save-Config)
})

$btnAlReset = New-Object System.Windows.Forms.Button
$btnAlReset.Text = (T 'Réinitialiser'); $btnAlReset.Location = '438,40'; $btnAlReset.Size = '120,40'
$tip.SetToolTip($btnAlReset, (T "Efface le meilleur score, la tendance, la référence et le guide.`nÀ faire aussi si vous changez de disquette en mesure continue ou en mode guide et que la carte n'affiche pas « sans comparaison »."))
$btnAlReset.Add_Click({
    $script:AlignBest = @{}; $script:AlignPrev = $null; $script:AlignRef = $null; $script:AlignLast = $null; $script:AlignLastInfo = $null
    $script:AlignDisk = $null     # 12.15 rc2 (D2) : la mesure suivante commence une serie (Set-AlignSeries, 190)
    $script:AlPos = $null; $script:AlLastMove = 0; $script:AlPosScores = @{}; $script:AlignRefLabel = ''
    $lblAlRef.Text = (T 'Aucune référence')
    $lblAlPos.Text = ''; $lblAlReco.Text = ''
    $lvAl.Items.Clear(); Set-AlExpColumns $false          # 12.11 rc6 (R14) : colonnes d un controle pour un lecteur cible retirees
    Reset-QualityView                                    # 12.8 (lot 3a) : carte vide, plus aucun resultat
})

$chkAlGuide = New-Object System.Windows.Forms.CheckBox
# 12.14 (version finale, rendu hors ecran) : 20 px de haut, de y = 52 a 72 (« Exporter le tableau » commence a 72), sous
# le lien « Assistant d'alignement… » (532, y = 36 a 52)
$chkAlGuide.Text = (T 'Mode réglage du lecteur (guide)'); $chkAlGuide.Location = '566,52'; $chkAlGuide.Size = '220,20'
$tip.SetToolTip($chkAlGuide, (T 'Affiche les boutons du guide d''alignement (positions du stepper, recommandations avancer/reculer).'))
$chkAlGuide.Add_CheckedChanged({
    $v = $chkAlGuide.Checked
    $btnAlPos0.Visible = $v; $btnAlPlus.Visible = $v; $btnAlMinus.Visible = $v; $lblAlPos.Visible = $v; $lblAlReco.Visible = $v
    $numAlPause.Visible = $v; $lblAlPause.Visible = $v
    Set-QualityRowsRoom                                  # 12.11 finale (affichage) : rangee du guide et ligne du guide
})

# 12.11 finale (affichage) : sous le bouton MESURER, sans le chevaucher (y = 78 en 12.10 : 2 px sur lui)
$lblAlRef = New-Object System.Windows.Forms.Label
$lblAlRef.Location = '10,80'; $lblAlRef.AutoSize = $true; $lblAlRef.Text = (T 'Aucune référence'); $lblAlRef.ForeColor = 'Gray'
# 12.12 rc12 (demande de l utilisateur du 30/11/2026) : mesure jugee pour le lecteur cible du lecteur du bandeau (« La
# disquette sera lue par », page « Ecrire ») : case visible seulement quand ce lecteur a un lecteur cible, inactive en
# mode reglage du lecteur (Update-AlTargetUi, 195), sur la ligne de la reference, apres elle (Set-AlTargetLayout) ;
# reglage alTargetJudge (040), cochee par defaut. 12.14 (version finale) : masquee en mode reglage du lecteur (le champ
# de la pause et son libelle prennent sa place), etat coche garde
$chkAlTarget = New-Object System.Windows.Forms.CheckBox
$chkAlTarget.Name = 'chkAlTarget'; $chkAlTarget.Text = (T 'Juger pour le lecteur cible'); $chkAlTarget.Location = '440,78'; $chkAlTarget.Size = '200,20'
$chkAlTarget.AutoEllipsis = $true; $chkAlTarget.UseMnemonic = $false; $chkAlTarget.Visible = $false
Register-SettingCtl 'alTargetJudge' $chkAlTarget
$lblAlRef.Add_SizeChanged({ Set-AlTargetLayout })
$chkAlGuide.Add_CheckedChanged({ Update-AlTargetUi })

# 12.10 : export du tableau des pistes (Export-AlignTable, 190) : bouton de 26 px a droite de la ligne de la reference, seule
# place libre (ligne des boutons pleine jusqu a x = 776, carte de resultat des y = 126), a la hauteur des boutons du guide
# (26 px, meme exception a la regle des deux hauteurs) ; menu contextuel et Ctrl+C du tableau plus bas (Copy-AlignTable).
# 12.11 finale (affichage) : sous la case du guide (y = 72), 29 px, sa hauteur preferee
$btnAlExport = New-Object System.Windows.Forms.Button
$btnAlExport.Text = (T 'Exporter le tableau'); $btnAlExport.Location = '648,72'; $btnAlExport.Size = '130,29'; $btnAlExport.Anchor = 'Top,Right'
$tip.SetToolTip($btnAlExport, (T "Enregistre le tableau des pistes dans un fichier CSV (séparateur de la langue du poste) ou texte tabulé, précédé de l'en-tête du résultat. Clic droit sur le tableau ou Ctrl+C : copie dans le presse-papiers."))
$btnAlExport.Add_Click({
    if ($lvAl.Items.Count -eq 0) { Append-Log (T 'Qualité : aucun tableau à exporter (lancez une mesure ou un contrôle).'); return }
    $d = New-Object System.Windows.Forms.SaveFileDialog
    $d.Filter = (T 'CSV|*.csv|Texte tabulé|*.txt'); $d.InitialDirectory = $script:AppDir
    $d.FileName = "gw-qualite-$(Get-Date -Format 'yyyyMMdd-HHmmss').csv"
    if ($d.ShowDialog() -eq 'OK') {
        try { [void](Export-AlignTable $d.FileName) }
        catch { Append-Log ((T "Qualité : export impossible : {0}") -f "$($_.Exception.Message)") }
    }
})

# --- Guide (visible en mode reglage). 12.8 (lot 5) : exception ecrite a la regle des deux hauteurs (34 et 40 px) : 26 px,
# seule hauteur qui tient entre la reference (y = 78) et la carte de qualite (y = 126, maquette D14 verifiee par la
# suite quality, Q0). 12.11 finale (affichage) : rangee sous la reference (y = 104) ; la carte et le tableau descendent
# de AlGuideRowH px quand elle est affichee, et seulement alors (Set-QualityRowsRoom, 195) ; largeurs du francais (texte
# entier sans elargissement par Fit-ControlText, qui les faisait se chevaucher de 4 px)
$btnAlPos0 = New-Object System.Windows.Forms.Button
$btnAlPos0.Text = (T 'Repère (position 0)'); $btnAlPos0.Location = '10,104'; $btnAlPos0.Size = '166,26'; $btnAlPos0.Visible = $false
$tip.SetToolTip($btnAlPos0, (T "Point de départ : stepper à sa position d'origine (trait de repère). Mesure la position 0 et démarre le guide."))
$btnAlPos0.Add_Click({ $script:AlPos = 0; $script:AlLastMove = 0; $script:AlPosScores = @{}; $script:AlignLoop = $false; Start-AlignCycle })
$btnAlPlus = New-Object System.Windows.Forms.Button
$btnAlPlus.Text = (T "J'ai tourné +1 cran"); $btnAlPlus.Location = '180,104'; $btnAlPlus.Size = '163,26'; $btnAlPlus.Visible = $false
$tip.SetToolTip($btnAlPlus, (T "À cliquer APRÈS avoir tourné le stepper d'un petit cran dans le sens '+'. Lance la mesure."))
$btnAlPlus.Add_Click({ if ($null -eq $script:AlPos) { $script:AlPos = 0 }; $script:AlPos += 1; $script:AlLastMove = 1; $script:AlignLoop = $false; Start-AlignCycle })
$btnAlMinus = New-Object System.Windows.Forms.Button
$btnAlMinus.Text = (T "J'ai tourné -1 cran"); $btnAlMinus.Location = '347,104'; $btnAlMinus.Size = '160,26'; $btnAlMinus.Visible = $false
$tip.SetToolTip($btnAlMinus, (T "À cliquer APRÈS avoir tourné le stepper d'un petit cran dans le sens '-'. Lance la mesure."))
$btnAlMinus.Add_Click({ if ($null -eq $script:AlPos) { $script:AlPos = 0 }; $script:AlPos -= 1; $script:AlLastMove = -1; $script:AlignLoop = $false; Start-AlignCycle })
$lblAlPos = New-Object System.Windows.Forms.Label
# 12.14 (version finale) : taille du texte (AutoSize, comme avant), seul au bout de la rangee : le texte le plus long
# (« Position -10  |  meilleure : -10 (score 9999) », francais et anglais) tient avant x = 778, bord droit de la page a
# la largeur minimale de la fenetre (cas Y10 de logic-qualite-asymetrie)
$lblAlPos.Location = '512,109'; $lblAlPos.AutoSize = $true; $lblAlPos.Text = ''; $lblAlPos.ForeColor = 'Gray'; $lblAlPos.Visible = $false

# --- Carte de resultat (12.8, lot 3b, variante A : D14) : score de lecture (barres de signal, niveau, tendance) a gauche,
# etat du support a droite, pastille « en cours » ou « perime » (D16). Remplace le bandeau d etat et la ligne de score de
# la 12.7. Dessinee dans un bitmap par Render-QualityCard (module 195), d apres $script:QualView ; textes complets dans
# l infobulle (Update-QualityView)
$pnlQualCard = New-Object System.Windows.Forms.Panel
$pnlQualCard.Name = 'pnlQualCard'
# 12.11 finale (affichage) : y = 104 sans le guide (126 en 12.10 : rangee du guide reservee meme masquee)
$pnlQualCard.Location = '10,104'; $pnlQualCard.Size = '768,58'; $pnlQualCard.Anchor = 'Top,Left,Right'
$pnlQualCard.BackColor = [System.Drawing.Color]::White; $pnlQualCard.BackgroundImageLayout = 'None'
$pnlQualCard.AccessibleRole = 'StaticText'
$pnlQualCard.Add_Resize({ Render-QualityCard })

# 12.11 finale (affichage) : ligne du guide ou des zones instables, 3 px sous la carte, 21 px (sa hauteur preferee) ; le
# tableau ne descend sous elle que quand elle sert : guide affiche, ou ligne affichee avec un texte (Set-QualityRowsRoom,
# 195, aussi a chaque changement de son texte ou de sa visibilite)
$lblAlReco = New-Object System.Windows.Forms.Label
$lblAlReco.Location = '10,165'; $lblAlReco.Size = '768,21'; $lblAlReco.Anchor = 'Top,Left,Right'
$lblAlReco.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$lblAlReco.TextAlign = 'MiddleCenter'; $lblAlReco.Text = ''; $lblAlReco.ForeColor = 'DimGray'; $lblAlReco.Visible = $false
$lblAlReco.Add_TextChanged({ Set-QualityRowsRoom })
$lblAlReco.Add_VisibleChanged({ Set-QualityRowsRoom })

# 12.10 (lot 1, D8) : graphique des scores par cylindre retire (D-Q5) : le tableau prend sa place (y = 210, 56 px de
# plus) ; bas inchange (326), donc meme marge au bas de l onglet par l ancrage. 12.11 finale (affichage) : 4 px sous la
# carte (y = 166), bas a 6 px du bas de l onglet (334) : a la taille par defaut, journal affiche, deux lignes entieres
# apres le controle d une ecriture pour un lecteur cible (carte haute de QualCardLine3H px de plus, barre horizontale)
$lvAl = New-Object System.Windows.Forms.ListView
$lvAl.Location = '10,166'; $lvAl.Size = '768,168'; $lvAl.Anchor = 'Top,Bottom,Left,Right'
$lvAl.View = 'Details'; $lvAl.FullRowSelect = $true; $lvAl.GridLines = $false; $lvAl.Font = $monoBig
$lvAl.OwnerDraw = $true; $lvAl.HeaderStyle = 'Nonclickable'
$lvAl.BackColor = [System.Drawing.Color]::White
# 12.8 (lot 3) : pinceaux, stylo et formats en cache (Get-QualBrush, Get-QualPen, Get-QualSf : plus d allocation a chaque
# dessin) ; cases grises tant que le resultat affiche n est pas le resultat courant (mesure en cours, perime : D16) ;
# icones de 16 px (D15) devant l etat et devant le score, d apres Item.Tag (New-AlignRow)
$lvAl.Add_DrawColumnHeader({
    param($s0, $e)
    $e.Graphics.FillRectangle((Get-QualBrush $script:Theme.Accent2), $e.Bounds)
    $r = [System.Drawing.RectangleF]::new($e.Bounds.X + 4, $e.Bounds.Y, $e.Bounds.Width - 8, $e.Bounds.Height)
    $e.Graphics.DrawString($e.Header.Text, $bold, [System.Drawing.Brushes]::White, $r, (Get-QualSf $(if ($e.ColumnIndex -eq 0) { 'hnear' } else { 'hcenter' })))
})
$lvAl.Add_DrawSubItem({ param($s0, $e) Draw-AlSubItem $e $lvAl.Font })
# 12.11 finale (affichage) : lignes de 22 px (image de 21 px ; 25 px avec 24), icones de 16 px inchangees : deux lignes
# entieres a la taille par defaut apres le controle d une ecriture pour un lecteur cible (voir $lvAl)
$imgRow = New-Object System.Windows.Forms.ImageList
$imgRow.ImageSize = New-Object System.Drawing.Size(1, 21)
$lvAl.SmallImageList = $imgRow
# 12.8 (lot 3b) : colonnes Etat et Score elargies pour l icone de 16 px (140 -> 162, 65 -> 80). 12.11 finale (affichage) :
# largeurs au plus juste : au moins celle de l en-tete en gras dans la langue de l interface (mesure + 8 px, ses marges de
# dessin), sinon celle des cases (texte de Consolas 10,5, marges, icone de la colonne Score) : les dix colonnes d une
# mesure tiennent dans la largeur visible du tableau a la taille par defaut (757 px, barre verticale comprise ; colonne
# Etat de 222 px, Show-AlignTable), en francais et en anglais
# 12.15 rc3 : « Tous ns » et « 1/1000 ns » (Get-AllDevCells, 190) en fin de ligne, au-dela de cette largeur : lues en faisant
# defiler le tableau ou en elargissant la fenetre
foreach ($c in @(@((T 'Piste'),50),@((T 'État'),162),@((T 'Erreurs'),56),@((T 'Trous'),54),@('Stab',46),@((T 'Jitter ns'),56),@('Score',56),@((T 'vs réf'),62),@('Asym.',64),@((T 'Cell ns'),56),@((T 'Tous ns'),56),@((T '1/1000 ns'),56))) {
    [void]$lvAl.Columns.Add($c[0], [int][math]::Max([int]$c[1], [System.Windows.Forms.TextRenderer]::MeasureText([string]$c[0], $bold).Width + 8))
}
# 12.11 (version finale, relecture du rendu) : largeurs ci-dessus gardees comme minimum des colonnes des nombres, elargies
# a leur plus longue case apres chaque remplissage (Set-AlNumColumnWidths, 195 : score de 1 000 et plus entier)
$script:AlColMin = @(@($lvAl.Columns) | ForEach-Object { [int]$_.Width })

# 12.10 : clic droit et Ctrl+C sur le tableau : copie en tabulations (Copy-AlignTable, 190) ; export aussi au menu
$mnuAl = New-Object System.Windows.Forms.ContextMenuStrip
$mnuAlCopy = $mnuAl.Items.Add((T 'Copier le tableau (tabulations)'))
$mnuAlCopy.Add_Click({ try { [void](Copy-AlignTable) } catch { Append-Log ((T "Qualité : copie impossible : {0}") -f "$($_.Exception.Message)") } })
$mnuAlExport = $mnuAl.Items.Add((T 'Exporter le tableau…'))
$mnuAlExport.Add_Click({ $btnAlExport.PerformClick() })
$lvAl.ContextMenuStrip = $mnuAl
$lvAl.Add_KeyDown({
    param($s0, $e)
    if ($e.Control -and $e.KeyCode -eq [System.Windows.Forms.Keys]::C) {
        try { [void](Copy-AlignTable) } catch { Append-Log ((T "Qualité : copie impossible : {0}") -f "$($_.Exception.Message)") }
        $e.Handled = $true; $e.SuppressKeyPress = $true
    }
})

$tabAl.Controls.AddRange(@((New-Label (T 'Mesure :') '10,14'), $cmbAlPreset, (New-Label (T 'Cylindres :') '248,14'), $txtAlCyls,
    (New-Label (T 'Têtes :') '488,14'), $cmbAlHead, (New-Label (T 'Tours :') '600,14'), $numAlRevs, $chkAlLoop, $numAlPause, $lblAlPause,
    $btnAlStart, $btnAlRef, $btnAlReset, $chkAlGuide, $lblAlRef, $btnAlExport, $chkAlTarget,
    $btnAlPos0, $btnAlPlus, $btnAlMinus, $lblAlPos, $pnlQualCard, $lblAlReco, $lvAl))
# 12.15 rc3 (etape 12j) : effet de la mesure sur la table par motif, et mesure a faire apres une ecriture (Update-PatternNotes,
# 143) : sous le tableau, qui lui laisse la hauteur de son texte, bornee (Set-QualityTableHeight, 195) ; cachee sans texte
$lblAlPat = New-Object System.Windows.Forms.Label
$lblAlPat.Name = 'lblAlPat'; $lblAlPat.Location = '10,314'; $lblAlPat.Size = '768,20'; $lblAlPat.Visible = $false
$lblAlPat.UseMnemonic = $false; $lblAlPat.Padding = '8,3,8,3'; $lblAlPat.BackColor = [System.Drawing.Color]::FromArgb(238, 243, 250)
$tabAl.Controls.Add($lblAlPat)
# 12.11 (version finale, relecture du rendu) : marge sous le tableau retablie a chaque changement de taille de l onglet
# (apres une hauteur ramenee a 0 dans un onglet trop court, l ancrage seul la gardait fausse)
$tabAl.Add_Resize({ Set-QualityTableHeight })
$tabAl.Add_Resize({ Set-AlTargetLayout })                # 12.12 rc12 : case du lecteur cible avant « Exporter le tableau »
Update-QualityView                                        # 12.8 (lot 3) : carte vide (« Aucune mesure »)

# ============================== OUTILS =========================================
$tabT = New-TabPage (T 'Outils')

$btnInfo  = New-ToolButton (T 'Tester la carte (info)')   '15,15'  { $a = @('info'); if ($txtDev.Text.Trim()) { $a += "--device=$($txtDev.Text.Trim())" }; Start-Gw $a }
$btnRpm   = New-ToolButton (T 'Mesurer la vitesse (rpm)') '15,52'  { Start-Gw (@('rpm') + (Get-CommonArgs)) }
$btnBw    = New-ToolButton (T 'Débit USB (bandwidth)')    '15,89'  { Start-Gw @('bandwidth') }
$btnReset = New-ToolButton (T 'Réinitialiser la carte (reset)') '15,126' { Start-Gw @('reset') }

$btnUpdate = New-ToolButton (T 'Mise à jour firmware') '15,163' {
    # 12.8 (D3) : confirmation par frmConfirm (materiel), sans case
    $cq = @{ Title = (T 'Mise à jour firmware'); Heading = (T 'Mettre à jour le firmware du Greaseweazle'); Level = 'warn'; Picto = 'warn'
             Text = (T "gw update installe un nouveau firmware sur la carte. Ne débranchez pas le Greaseweazle pendant l'opération."); GoText = (T 'Mettre à jour'); GoGlyph = 'Sync' }
    if (Show-AppConfirm @cq) { Start-Gw @('update') }
}

# 12.8 (lot 5, D9) : libelles en francais, nom de la commande gw entre parentheses (comme les boutons de gauche) ;
# boutons de 34 px sur les rangees des boutons de gauche (y = 15, 52, 89, 126), champs centres sur ces rangees ; colonne
# des champs calee sur le plus long libelle, mesure dans la langue de l interface
$lblTSeek   = New-Label (T 'Cylindre (seek) :') '250,23'
$lblTErase  = New-Label (T 'Pistes (erase) :') '250,60'
$lblTPasses = New-Label (T 'Passes :') '250,97'
$lblTPin    = New-Label (T 'Broche (pin) :') '250,134'
$xT = 260 + [int](@($lblTSeek, $lblTErase, $lblTPasses, $lblTPin) | ForEach-Object { [System.Windows.Forms.TextRenderer]::MeasureText($_.Text, $form.Font).Width } | Measure-Object -Maximum).Maximum

$numSeek = New-Object System.Windows.Forms.NumericUpDown
$numSeek.Location = New-Object System.Drawing.Point($xT, 20); $numSeek.Width = 60
# 12.16 : bornes de gw seek 1.23 : negatif refuse ; au-dela de 83, question au clavier, sans reponse possible d ici
$numSeek.Minimum = 0; $numSeek.Maximum = 83
$tip.SetToolTip($numSeek, (T 'Cylindre où placer la tête, de 0 à 83.'))

$btnSeek = New-Object System.Windows.Forms.Button
$btnSeek.Text = (T 'Positionner'); $btnSeek.Location = New-Object System.Drawing.Point(($xT + 70), 15); $btnSeek.Size = '80,34'
$btnSeek.Add_Click({ Start-Gw (@('seek') + (Get-CommonArgs) + @("$($numSeek.Value)")) })

$txtEraseTracks = New-Object System.Windows.Forms.TextBox
$txtEraseTracks.Location = New-Object System.Drawing.Point($xT, 57); $txtEraseTracks.Width = 150
$tip.SetToolTip($txtEraseTracks, (T 'TSPEC optionnel. Vide = toute la disquette.'))

$btnErase = New-Object System.Windows.Forms.Button
$btnErase.Text = (T 'EFFACER'); $btnErase.Location = New-Object System.Drawing.Point(($xT + 160), 52); $btnErase.Size = '100,34'
$btnErase.Add_Click({
    # 12.8 (D3) : confirmation par frmConfirm (effacement irreversible), case qui nomme le lecteur
    $tr = $txtEraseTracks.Text.Trim(); $drv = "$($cmbDrive.Text)"
    $txt = if ($tr) { (T "Les pistes {0} de la disquette du lecteur {1} seront effacées : leur contenu ne pourra pas être récupéré.") -f "$tr", $drv }
           else { (T "Toute la disquette du lecteur {0} sera effacée : son contenu ne pourra pas être récupéré.") -f $drv }
    # 12.8.2 : effacement haute frequence (gw erase --hfreq), et non plus en courant continu
    $txt += "`n`n" + (T "L'effacement se fait en haute fréquence (gw erase --hfreq). N'effacez pas en continu une disquette double densité avant de l'écrire, avec un aimant par exemple : écrite ensuite par un lecteur haute densité, elle perdrait de la marge de lecture.")
    $cq = @{ Title = (T 'Confirmation effacement'); Heading = (T 'Effacement irréversible'); Text = $txt; Level = 'danger'; Picto = 'erase'
             Check = ((T 'La disquette du lecteur {0} peut être effacée') -f $drv); GoText = (T 'Effacer la disquette'); GoGlyph = 'Delete' }
    if (Show-AppConfirm @cq) {
        $a = @('erase') + (Get-CommonArgs) + @('--hfreq')
        if ($tr) { $a += "--tracks=$tr" }
        Start-Gw $a
    }
})

$numPasses = New-Object System.Windows.Forms.NumericUpDown
$numPasses.Location = New-Object System.Drawing.Point($xT, 94); $numPasses.Width = 50
$numPasses.Minimum = 1; $numPasses.Maximum = 20

# 12.8 (lot 5, D9) : « Duree par position (ms) », terme de la fenetre de nettoyage (12.7 : « linger »)
$lblTLinger = New-Label (T 'Durée par position (ms) :') (New-Object System.Drawing.Point(($xT + 66), 97))
$numLinger = New-Object System.Windows.Forms.NumericUpDown
$numLinger.Location = New-Object System.Drawing.Point(($lblTLinger.Left + [System.Windows.Forms.TextRenderer]::MeasureText($lblTLinger.Text, $form.Font).Width + 8), 94); $numLinger.Width = 60
$numLinger.Minimum = 0; $numLinger.Maximum = 5000
$tip.SetToolTip($numLinger, (T 'Temps de contact par pas, en millisecondes.'))
# 12.8 (point 7, D9) : passes et linger enregistres (tools.passes, tools.linger), defaut 3 x 500 ms, celui du prereglage
# « Standard » de la fenetre de nettoyage (12.7 : 3 x 100 ms ici)
Register-SettingCtl 'cleanPasses' $numPasses
Register-SettingCtl 'cleanLinger' $numLinger

$btnClean = New-Object System.Windows.Forms.Button
$btnClean.Text = (T 'NETTOYER'); $btnClean.Location = New-Object System.Drawing.Point(($numLinger.Right + 10), 89); $btnClean.Size = '100,34'
# Fenetre de nettoyage de l Accueil (avertissement, procedure, case obligatoire, suivi), avec les passes et le linger
# de cet onglet en 4e duree
$btnClean.Add_Click({ Show-CleanDialog -Passes ([int]$numPasses.Value) -Linger ([int]$numLinger.Value) })

$numPin = New-Object System.Windows.Forms.NumericUpDown
$numPin.Location = New-Object System.Drawing.Point($xT, 131); $numPin.Width = 50
$numPin.Minimum = 1; $numPin.Maximum = 34

$cmbPinLvl = New-Object System.Windows.Forms.ComboBox
$cmbPinLvl.Location = New-Object System.Drawing.Point(($xT + 60), 132); $cmbPinLvl.Width = 55; $cmbPinLvl.DropDownStyle = 'DropDownList'
[void]$cmbPinLvl.Items.AddRange(@('H','L'))

$btnPin = New-Object System.Windows.Forms.Button
$btnPin.Text = (T 'Appliquer'); $btnPin.Location = New-Object System.Drawing.Point(($xT + 125), 126); $btnPin.Size = '100,34'
# 12.15 rc4 : gw 1.23 n accepte que « gw pin set [--device] broche niveau » (sans --drive) ; avant, « gw pin --drive=... » etait refuse
$btnPin.Add_Click({ $a = @('pin', 'set'); if ($txtDev.Text.Trim()) { $a += "--device=$($txtDev.Text.Trim())" }; Start-Gw ($a + @("$($numPin.Value)", $cmbPinLvl.Text)) })

$tabT.Controls.AddRange(@($btnInfo,$btnRpm,$btnBw,$btnReset,$btnUpdate,
    $lblTSeek, $numSeek, $btnSeek,
    $lblTErase, $txtEraseTracks, $btnErase,
    $lblTPasses, $numPasses, $lblTLinger, $numLinger, $btnClean,
    $lblTPin, $numPin, $cmbPinLvl, $btnPin))

# ============================== DELAIS =========================================
$tabD = New-TabPage (T 'Délais')

$delayDefs = @(
    @{Key='select';     Label=(T 'Select Delay (us) :'); Def=10},
    @{Key='step';       Label=(T 'Step Delay (us) :');   Def=10000},
    @{Key='settle';     Label=(T 'Settle Time (ms) :');  Def=15},
    @{Key='motor';      Label=(T 'Motor Delay (ms) :');  Def=750},
    @{Key='watchdog';   Label=(T 'Watchdog (ms) :');     Def=10000},
    @{Key='pre-write';  Label=(T 'Pre-Write (us) :');    Def=100},
    @{Key='post-write'; Label=(T 'Post-Write (us) :');   Def=1000},
    @{Key='index-mask'; Label=(T 'Index Mask (us) :');   Def=200}
)
$script:DelayCtrls = [ordered]@{}
$y = 15
foreach ($d in $delayDefs) {
    $tabD.Controls.Add((New-Label $d.Label "15,$($y+3)"))
    $chk = New-Object System.Windows.Forms.CheckBox
    $chk.Location = "175,$($y+2)"; $chk.Width = 18
    $num = New-Object System.Windows.Forms.NumericUpDown
    $num.Location = "200,$y"; $num.Width = 85
    $num.Minimum = 0; $num.Maximum = 1000000
    $num.Enabled = $false
    $chk.Tag = $num
    $chk.Add_CheckedChanged({ $this.Tag.Enabled = $this.Checked })
    $tabD.Controls.AddRange(@($chk,$num))
    $script:DelayCtrls[$d.Key] = @{Chk=$chk; Num=$num; Def=$d.Def}
    $y += 32
}

$btnDelaysShow = New-Object System.Windows.Forms.Button
$btnDelaysShow.Text = (T 'Afficher les délais actuels'); $btnDelaysShow.Location = '330,15'; $btnDelaysShow.Size = '230,34'
$btnDelaysShow.Add_Click({ Start-Gw @('delays') })

$btnDelaysSet = New-Object System.Windows.Forms.Button
$btnDelaysSet.Text = (T 'Appliquer les valeurs cochées'); $btnDelaysSet.Location = '330,55'; $btnDelaysSet.Size = '230,34'
$btnDelaysSet.Add_Click({
    $a = @('delays')
    foreach ($k in $script:DelayCtrls.Keys) {
        $c = $script:DelayCtrls[$k]
        if ($c.Chk.Checked) { $a += "--$k=$($c.Num.Value)" }
    }
    if ($a.Count -eq 1) {
        [void](Show-AppMessage (T 'Cochez au moins un paramètre à modifier.') (T 'Rien à faire') 'OK' 'Information'); return
    }
    Start-Gw $a
})

$lblDelayNote = New-Object System.Windows.Forms.Label
$lblDelayNote.Text = (T "Valeurs pré-remplies = défauts usine, à titre indicatif.`n") +
                     (T "Cochez une case pour transmettre le paramètre à gw.`n`n") +
                     (T "Seek en échec / Track 0 not found : augmenter Step`n") +
                     (T "(20000 à 40000 us) puis Settle (40 ms).`n`n") +
                     (T "Les modifications ne survivent pas à un reset ni à un`n") +
                     (T "débranchement du Greaseweazle.")
$lblDelayNote.Location = '330,100'; $lblDelayNote.Size = '400,150'

$tabD.Controls.AddRange(@($btnDelaysShow,$btnDelaysSet,$lblDelayNote))

# ============================== COMMANDE LIBRE =================================
$tabC = New-TabPage (T 'Commande libre')

$txtC = New-Object System.Windows.Forms.TextBox
$txtC.Location = '10,40'; $txtC.Width = 768; $txtC.Font = $mono; $txtC.Anchor = 'Top,Left,Right'

$btnC = New-Object System.Windows.Forms.Button
$btnC.Text = (T 'EXÉCUTER'); $btnC.Location = '10,75'; $btnC.Size = '150,40'; $btnC.Font = $bold
$btnC.Add_Click({ if ($txtC.Text.Trim()) { Start-Gw @($txtC.Text.Trim()) } })

$btnHelp = New-Object System.Windows.Forms.Button
$btnHelp.Text = 'gw help'; $btnHelp.Location = '175,75'; $btnHelp.Size = '110,34'
$btnHelp.Add_Click({ Start-Gw @('help') })

$cmbHelpAct = New-Object System.Windows.Forms.ComboBox
$cmbHelpAct.Location = '300,79'; $cmbHelpAct.Width = 130; $cmbHelpAct.DropDownStyle = 'DropDownList'
[void]$cmbHelpAct.Items.AddRange(@('info','read','write','convert','erase','clean','seek','delays','update','pin','reset','bandwidth','rpm'))

$btnHelpAct = New-Object System.Windows.Forms.Button
$btnHelpAct.Text = '--help'; $btnHelpAct.Location = '440,75'; $btnHelpAct.Size = '90,34'
$btnHelpAct.Add_Click({ Start-Gw @($cmbHelpAct.Text, '--help') })

$tabC.Controls.AddRange(@((New-Label (T 'Arguments passés à gw (sans "gw") :') '10,17'), $txtC, $btnC,
    $btnHelp, $cmbHelpAct, $btnHelpAct))

