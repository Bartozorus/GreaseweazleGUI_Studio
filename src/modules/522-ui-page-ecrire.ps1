# ============================== PAGE « ECRIRE » (12.12 rc9, interface lot C) ==============================
# Construction de la page d ecriture d un jeu de la Bibliotheque (maquettes validees le 27/11/2026) ; fonctions : 147.
# Rubrique « Bibliotheque » (540 : page entre la Bibliotheque et l onglet Ecriture, que « Sur mesure » ouvre). Trois vues
# sur la meme page : choix (sections 1 a 3), ecriture en cours, ecran de fin ; Update-WrPage montre les controles de la
# vue courante (listes $script:WrFormCtl, WrChoiceCtl, WrRunCtl, WrResCtl).
$script:WrSel = $null; $script:WrMode = 'slow'; $script:WrRun = $null; $script:WrView = 'form'; $script:WrResult = $null
$script:WrNote = ''; $script:WrSync = $false; $script:LibOpLast = $null; $script:WriteProgLast = $null
$script:WrTabKeep = $null      # etape 12p : reglages de l onglet Ecriture d avant le prereglage pose par la page (Set-WrMode, 147)
$script:WrTabBack = $false     # etape 12r : reglages rendus en quittant la page : prereglage a poser de nouveau au retour (Sync-WrTabKeep, 147)
$script:WrTabUndo = $null      # etape 12r : reglages d une operation finie sans ecrire, a remettre si la fermeture est annulee (Sync-WrTabKeep)
$script:WrTabSwap = ''         # etape 12s : changement de page en cours : 'hold', calcul du profil differe ; 'quiet', calcul sans ligne au journal (Enter- et Exit-WrTabSwap, 147)
$script:WPlanHold = $false     # etape 12u : reglages en train d etre poses a l arrivee de la Bibliotheque : calcul de « Ce qui va se passer » retenu (Open-WritePage, 147 ; Update-WritePlanUi, 145)
$script:WProfileKey = ''       # etape 12s : etat du dernier calcul du profil de l image (Get-WProfileKey, 220)

$tabWr = New-TabPage (T 'Écrire'); $tabWr.AutoScroll = $true
$script:WrBorder = [System.Drawing.Color]::FromArgb(205, 212, 224)
$script:WrFontHead = New-Object System.Drawing.Font('Segoe UI Semibold', 10.5)
$script:WrFontCard = New-Object System.Drawing.Font('Segoe UI Semibold', 11)
$script:WrFontSmall = New-Object System.Drawing.Font('Segoe UI', 9)

function New-WrBox([string]$loc, [string]$size, $back) {
    # Cadre de la page : panneau a bord fin
    $p = New-Object System.Windows.Forms.Panel
    $p.Location = $loc; $p.Size = $size; $p.BackColor = $back
    $p.Add_Paint({ $pen = New-Object System.Drawing.Pen($script:WrBorder); $_.Graphics.DrawRectangle($pen, 0, 0, ($this.Width - 1), ($this.Height - 1)); $pen.Dispose() })
    return $p
}
function New-WrLabel([string]$text, [string]$loc, $font = $null) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.Location = $loc; $l.AutoSize = $true; $l.UseMnemonic = $false
    if ($font) { $l.Font = $font }
    return $l
}

# --- Section 1 : les lecteurs et la disquette ---------------------------------------------------------------------------
$pnlWr1 = New-WrBox '12,6' '812,94' ([System.Drawing.Color]::White)
$pnlWr1.Name = 'pnlWr1'
$lblWr1 = New-WrLabel (T '1 · Les lecteurs et la disquette') '12,6' $script:WrFontHead
$lblWr1.ForeColor = $script:Theme.Accent2
$lblWrDrive = New-WrLabel (T 'Lecteur qui écrit :') '14,36'
$cmbWrDrive = New-Object System.Windows.Forms.ComboBox
$cmbWrDrive.Name = 'cmbWrDrive'; $cmbWrDrive.DropDownStyle = 'DropDownList'; $cmbWrDrive.Location = '168,32'; $cmbWrDrive.Width = 180
$cmbWrDrive.FormattingEnabled = $true
$cmbWrDrive.Add_Format({ $_.Value = Get-DriveLabel ([string]$_.ListItem) })
# Choix fait dans la liste deroulee : vaut confirmation du lecteur branche, comme dans le bandeau (Set-DriveHandChoice, 112)
$cmbWrDrive.Add_SelectionChangeCommitted({
    if ($script:WrSync -or $cmbWrDrive.SelectedIndex -lt 0) { return }
    $d = [string]$cmbWrDrive.SelectedItem
    if ($this.DroppedDown) { $script:DriveChecked = $d }
    if ([string]$cmbDrive.Text -cne $d) { $cmbDrive.SelectedItem = $d }
    Update-WrPage
})
$lblWrTarget = New-WrLabel (T 'La disquette sera lue par :') '364,36'
$cmbWrTarget = New-Object System.Windows.Forms.ComboBox
$cmbWrTarget.Name = 'cmbWrTarget'; $cmbWrTarget.DropDownStyle = 'DropDownList'; $cmbWrTarget.Location = '530,32'; $cmbWrTarget.Width = 160
$cmbWrTarget.FormattingEnabled = $true
$cmbWrTarget.Add_Format({ if ($cmbWrTarget.Items.IndexOf($_.ListItem) -gt 0) { $_.Value = Get-DriveLabel ([string]$_.ListItem) } })
$cmbWrTarget.Add_SelectionChangeCommitted({
    if ($script:WrSync -or $cmbWrTarget.SelectedIndex -lt 0) { return }
    if ($cmbWTarget.SelectedIndex -ne $cmbWrTarget.SelectedIndex) { $cmbWTarget.SelectedIndex = $cmbWrTarget.SelectedIndex }
    Update-WrPage
})
$tip.SetToolTip($cmbWrTarget, (T "Lecteur dans lequel la disquette sera lue (l'Amiga, par exemple). « (même lecteur) » : le lecteur qui écrit."))
$btnWrDrives = New-Object System.Windows.Forms.Button
$btnWrDrives.Name = 'btnWrDrives'; $btnWrDrives.Text = (T 'Lecteurs…'); $btnWrDrives.Location = '700,30'; $btnWrDrives.Size = '100,30'
$btnWrDrives.Add_Click({ Show-DrivesDialog; Update-WrPage })
$tip.SetToolTip($btnWrDrives, (T 'Noms, connexions et calibrations des lecteurs.'))
$lblWrBrand = New-WrLabel (T 'Marque de la disquette :') '14,66'
$cmbWrBrand = New-Object System.Windows.Forms.ComboBox
$cmbWrBrand.Name = 'cmbWrBrand'; $cmbWrBrand.DropDownStyle = 'DropDown'; $cmbWrBrand.Location = '168,62'; $cmbWrBrand.Width = 180
$cmbWrBrand.Add_SelectionChangeCommitted({ if (-not $script:WrSync -and $cmbWrBrand.SelectedIndex -ge 0) { Set-WrBrand ([string]$cmbWrBrand.SelectedItem) } })
$cmbWrBrand.Add_Leave({ if (-not $script:WrSync) { Set-WrBrand ([string]$cmbWrBrand.Text) } })
$cmbWrBrand.Add_KeyDown({ if ($_.KeyCode -eq [System.Windows.Forms.Keys]::Enter) { Set-WrBrand ([string]$cmbWrBrand.Text); $_.SuppressKeyPress = $true } })
$tip.SetToolTip($cmbWrBrand, (T "Nom libre : marque, année ou lot. Une marque déjà mesurée avec ce lecteur sert à régler l'écriture. Vide : non précisée."))
$lblWrLine = New-Object System.Windows.Forms.Label
$lblWrLine.Name = 'lblWrLine'; $lblWrLine.Location = '364,66'; $lblWrLine.Size = '436,20'; $lblWrLine.AutoEllipsis = $true; $lblWrLine.UseMnemonic = $false
$pnlWr1.Controls.AddRange(@($lblWr1, $lblWrDrive, $cmbWrDrive, $lblWrTarget, $cmbWrTarget, $btnWrDrives, $lblWrBrand, $cmbWrBrand, $lblWrLine))

# --- Section 2 : comment ecrire ? -----------------------------------------------------------------------------------------
$lblWr2 = New-WrLabel (T '2 · Comment écrire ?') '14,108' $script:WrFontHead
$lblWr2.ForeColor = $script:Theme.Accent2
function New-WrCard([string]$mode, [string]$title, [string[]]$lines, [int]$x, [switch]$Badge, [switch]$Options) {
    # Carte d une facon d ecrire : clic sur toute la carte = choix (Set-WrMode) ; rond de choix et bord dessines a
    # l etat choisi (Tag.On) ; Tag.Dur : libelle de la duree ; Tag.Ver : deuxieme ligne, celle de la verification de gw sur
    # « Rapide » (Update-WrFormView) ; etape 12u : Tag.Lab, lignes, et Tag.Badge, pastille ($null sans elle) : places dans une page
    # etroite (Set-WrFormWidth, 147)
    $b = $null
    $p = New-Object System.Windows.Forms.Panel
    $p.Name = "pnlWrCard_$mode"; $p.Location = New-Object System.Drawing.Point($x, 132); $p.Size = '264,134'; $p.BackColor = [System.Drawing.Color]::White
    $p.Cursor = [System.Windows.Forms.Cursors]::Hand
    $t = New-WrLabel $title '34,8' $script:WrFontCard
    $t.ForeColor = $script:Theme.Accent2
    $d = New-WrLabel '' '14,36' $script:WrFontHead
    $d.ForeColor = $script:Theme.Accent2
    $p.Controls.AddRange(@($t, $d))
    $y = 62; $lab = @()
    foreach ($ln in $lines) {
        $l = New-Object System.Windows.Forms.Label
        $l.Text = [string][char]0x2022 + '  ' + $ln; $l.Location = New-Object System.Drawing.Point(14, $y); $l.Size = '244,19'; $l.AutoEllipsis = $true
        $l.Font = $script:WrFontSmall; $l.ForeColor = [System.Drawing.Color]::FromArgb(50, 56, 68); $l.UseMnemonic = $false
        $p.Controls.Add($l); $y += 20
        $lab += $l
    }
    if ($Badge) {
        $b = New-Object System.Windows.Forms.Label
        $b.Text = (T 'Recommandé'); $b.Location = '160,9'; $b.Size = '94,20'; $b.TextAlign = 'MiddleCenter'; $b.UseMnemonic = $false
        $b.BackColor = $script:Theme.Accent; $b.ForeColor = [System.Drawing.Color]::White; $b.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 8.25)
        $p.Controls.Add($b)
    }
    if ($Options) {
        $o = New-Object System.Windows.Forms.Button
        $o.Name = 'btnWrOptions'; $o.Text = (T 'Régler les options…'); $o.Location = New-Object System.Drawing.Point(14, ($y + 2)); $o.Size = '176,28'
        $o.Add_Click({ Set-WrMode 'custom'; Show-Tab $tabW; Update-NavRail })
        $tip.SetToolTip($o, (T "Ouvre l'onglet Écriture : pistes, format, essais, effacement, mesure et contrôle. Revenez à cette page par la bande de titre."))
        $p.Controls.Add($o)
        $script:WrOptBtn = $o
    }
    $p.Tag = @{ Mode = $mode; On = $false; Dur = $d; Ver = $(if ($lab.Count -gt 1) { $lab[1] } else { $null }); Lab = $lab; Badge = $b }
    foreach ($c in @($p.Controls) + @($p)) {
        if ($c -is [System.Windows.Forms.Button]) { continue }
        $c.Cursor = [System.Windows.Forms.Cursors]::Hand
        $c.Add_Click({ $cd = $this; while ($cd -and -not ($cd.Tag -is [hashtable] -and $cd.Tag.ContainsKey('Mode'))) { $cd = $cd.Parent }; if ($cd) { Set-WrMode ([string]$cd.Tag.Mode) } })
    }
    $p.Add_Paint({
        $g = $_.Graphics; $on = [bool]$this.Tag.On
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $pen = New-Object System.Drawing.Pen($(if ($on) { $script:Theme.Accent } else { $script:WrBorder }), [single]$(if ($on) { 2 } else { 1 }))
        $g.DrawRectangle($pen, [single]$(if ($on) { 1 } else { 0 }), [single]$(if ($on) { 1 } else { 0 }), [single]($this.Width - $(if ($on) { 2 } else { 1 })), [single]($this.Height - $(if ($on) { 2 } else { 1 })))
        $pen.Width = 1.5; $pen.Color = $(if ($on) { $script:Theme.Accent } else { $script:Theme.Muted })
        $g.DrawEllipse($pen, 13, 14, 14, 14)
        if ($on) { $b = New-Object System.Drawing.SolidBrush($script:Theme.Accent); $g.FillEllipse($b, 17, 18, 6, 6); $b.Dispose() }
        $pen.Dispose()
    })
    return $p
}
$cardWrFast = New-WrCard 'fast' (T 'Rapide') @((T 'Écriture directe des deux faces'), (T 'Chaque piste vérifiée par gw'), (T 'Sans mesure ni contrôle de la disquette')) 12
$cardWrSlow = New-WrCard 'slow' (T 'Soignée') @((T 'Précompensation de chaque tête'), (T 'Écriture tête par tête'), (T 'Contrôle de toutes les pistes')) 286 -Badge
$cardWrCustom = New-WrCard 'custom' (T 'Sur mesure') @((T "Réglages de l'onglet Écriture"), (T 'Pistes, format, essais, effacement')) 560 -Options
$script:WrCards = @($cardWrFast, $cardWrSlow, $cardWrCustom)
$tip.SetToolTip($cardWrFast, (T "Les deux têtes ensemble, vérification de gw. La plus courte ; la qualité de lecture n'est pas mesurée."))
$tip.SetToolTip($cardWrSlow, (T "Tête 0 puis tête 1, chacune avec sa précompensation ; toutes les pistes sont ensuite relues, les pistes faibles réécrites. Durée estimée sans les réécritures ni la mesure de la disquette."))

# --- Section 3 : ce qui va se passer ------------------------------------------------------------------------------------
$pnlWr3 = New-WrBox '12,276' '812,154' ([System.Drawing.Color]::FromArgb(238, 243, 250))
$pnlWr3.Name = 'pnlWr3'
$lblWr3 = New-WrLabel (T '3 · Ce qui va se passer') '12,6' $script:WrFontHead
$lblWr3.ForeColor = $script:Theme.Accent2
$pnlWr3.Controls.Add($lblWr3)
# 12.12 rc11 : huit lignes au plus ; le suivi de l ecriture montre les memes (Select-WrLines, 147). 12.15 (etape 9) : largeur,
# hauteur et place posees par Set-WrPlanLayout (147), refaites quand la page change de taille
$script:WrPlanLabels = @()
for ($i = 0; $i -lt 8; $i++) {
    $l = New-Object System.Windows.Forms.Label
    $l.Location = New-Object System.Drawing.Point(16, (30 + 18 * $i)); $l.Size = '786,18'; $l.AutoEllipsis = $true; $l.UseMnemonic = $false; $l.Visible = $false
    $pnlWr3.Controls.Add($l); $script:WrPlanLabels += $l
}
$btnWrGo = New-Object System.Windows.Forms.Button
$btnWrGo.Name = 'btnWrGo'; $btnWrGo.Text = (T 'ÉCRIRE LA DISQUETTE'); $btnWrGo.Location = '12,436'; $btnWrGo.Size = '300,42'
$btnWrGo.Add_Click({ Start-WrWrite })
$tip.SetToolTip($btnWrGo, (T "Écrit l'image sur la disquette insérée, de la façon choisie. Tout le contenu de la disquette est remplacé."))
$btnWrCancel = New-Object System.Windows.Forms.Button
$btnWrCancel.Name = 'btnWrCancel'; $btnWrCancel.Text = (T 'Annuler'); $btnWrCancel.Location = '322,436'; $btnWrCancel.Size = '112,42'
$btnWrCancel.Add_Click({ Show-NavPage 'Lib' -Entry })
$lblWrHint = New-Object System.Windows.Forms.Label
$lblWrHint.Name = 'lblWrHint'; $lblWrHint.Location = '446,436'; $lblWrHint.Size = '378,42'; $lblWrHint.TextAlign = 'MiddleLeft'; $lblWrHint.UseMnemonic = $false; $lblWrHint.AutoEllipsis = $true

# --- Ecriture en cours ---------------------------------------------------------------------------------------------------
# rc10 : une etiquette par ligne de « Ce qui va se passer » ($script:WrStepLabels : etat de chaque etape, Update-WrRunView,
# 147), le detail de l etape en cours sous elle ($lblWrRunText), puis la barre et la duree ; positions et hauteur du cadre
# posees a chaque mise a jour
$pnlWrRun = New-WrBox '12,108' '812,150' ([System.Drawing.Color]::White)
$pnlWrRun.Name = 'pnlWrRun'
$lblWrRunHead = New-WrLabel (T 'Écriture en cours') '12,10' $script:WrFontCard
$lblWrRunHead.ForeColor = $script:Theme.Accent2
$script:WrFontStep = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
$script:WrFontStepN = New-Object System.Drawing.Font('Segoe UI', 9)
$script:WrStepLabels = @()
for ($i = 0; $i -lt 10; $i++) {
    $l = New-Object System.Windows.Forms.Label
    $l.Location = New-Object System.Drawing.Point(16, (40 + 20 * $i)); $l.Size = '782,20'; $l.AutoEllipsis = $true; $l.UseMnemonic = $false; $l.Visible = $false
    $l.Font = $script:WrFontStepN
    $pnlWrRun.Controls.Add($l); $script:WrStepLabels += $l
}
$lblWrRunText = New-Object System.Windows.Forms.Label
$lblWrRunText.Location = '40,60'; $lblWrRunText.Size = '758,20'; $lblWrRunText.UseMnemonic = $false; $lblWrRunText.AutoEllipsis = $true
$lblWrRunText.ForeColor = $script:Theme.Muted; $lblWrRunText.Font = $script:WrFontStepN
$pbWrRun = New-Object System.Windows.Forms.ProgressBar
$pbWrRun.Location = '14,86'; $pbWrRun.Size = '784,20'; $pbWrRun.Minimum = $pbWCal.Minimum; $pbWrRun.Maximum = $pbWCal.Maximum
$lblWrRunTime = New-WrLabel '' '14,116'
$lblWrRunTime.ForeColor = $script:Theme.Muted
$pnlWrRun.Controls.AddRange(@($lblWrRunHead, $lblWrRunText, $pbWrRun, $lblWrRunTime))
$btnWrStop = New-Object System.Windows.Forms.Button
$btnWrStop.Name = 'btnWrStop'; $btnWrStop.Text = (T 'Arrêter'); $btnWrStop.Location = '12,270'; $btnWrStop.Size = '150,42'; $btnWrStop.Enabled = $false
# rc12 : Invoke-WrStop (147) : gestionnaire du bouton du bas, aussi entre deux commandes gw. Hors de la navigation au
# clavier (TabStop) : la zone des pages reste active pendant l ecriture (Set-Busy, 110) et le bouton d ecriture, masque
# au lancement, lui passerait le focus : un appui sur Entree arreterait l ecriture
$btnWrStop.TabStop = $false
$btnWrStop.Add_Click({ Invoke-WrStop })

# --- Ecran de fin --------------------------------------------------------------------------------------------------------
$pnlWrBanner = New-Object System.Windows.Forms.Panel
$pnlWrBanner.Name = 'pnlWrBanner'; $pnlWrBanner.Location = '12,8'; $pnlWrBanner.Size = '812,88'; $pnlWrBanner.Tag = 'ok'
$pnlWrBanner.Add_Paint({ Invoke-WrBannerPaint $_.Graphics ([string]$this.Tag) $this.Width $this.Height })
$lblWrResTitle = New-WrLabel '' '86,12' (New-Object System.Drawing.Font('Segoe UI Semibold', 15))
$lblWrResTitle.BackColor = [System.Drawing.Color]::Transparent
$lblWrResText = New-Object System.Windows.Forms.Label
$lblWrResText.Location = '88,46'; $lblWrResText.Size = '712,38'; $lblWrResText.UseMnemonic = $false; $lblWrResText.AutoEllipsis = $true
$lblWrResText.BackColor = [System.Drawing.Color]::Transparent
$pnlWrBanner.Controls.AddRange(@($lblWrResTitle, $lblWrResText))
$script:WrTiles = @()
for ($i = 0; $i -lt 4; $i++) {
    $p = New-WrBox ("$(12 + 205 * $i),106") '197,72' ([System.Drawing.Color]::White)
    $cap = New-WrLabel '' '12,8' $script:WrFontSmall
    $cap.ForeColor = $script:Theme.Muted
    $val = New-WrLabel '' '12,32' (New-Object System.Drawing.Font('Segoe UI Semibold', 14))
    $p.Controls.AddRange(@($cap, $val))
    $p.Tag = @{ Cap = $cap; Val = $val }
    $script:WrTiles += $p
}
$pnlWrMap = New-WrBox '12,188' '812,124' ([System.Drawing.Color]::White)
$pnlWrMap.Name = 'pnlWrMap'
$lblWrMap = New-WrLabel (T 'Carte des pistes') '12,6' $script:WrFontHead   # 12.16 : au-dessus de la premiere rangee (y = 30, Invoke-WrMapPaint, 147)
$lblWrMap.ForeColor = $script:Theme.Accent2
$pnlWrMap.Controls.Add($lblWrMap)
$pnlWrMap.Add_Paint({ Invoke-WrMapPaint $_.Graphics $this.Tag $this.Width })
$pnlWrAdvice = New-WrBox '12,322' '812,74' ([System.Drawing.Color]::FromArgb(238, 243, 250))
$lblWrAdvice = New-Object System.Windows.Forms.Label
$lblWrAdvice.Location = '12,10'; $lblWrAdvice.Size = '788,56'; $lblWrAdvice.UseMnemonic = $false; $lblWrAdvice.AutoEllipsis = $true
$pnlWrAdvice.Controls.Add($lblWrAdvice)
$btnWrPrimary = New-Object System.Windows.Forms.Button
$btnWrPrimary.Name = 'btnWrPrimary'; $btnWrPrimary.Location = '12,408'; $btnWrPrimary.Size = '260,46'
$btnWrPrimary.Add_Click({ Invoke-WrPrimary })
$btnWrDetail = New-Object System.Windows.Forms.Button
$btnWrDetail.Name = 'btnWrDetail'; $btnWrDetail.Text = (T 'Détail par piste'); $btnWrDetail.Location = '282,408'; $btnWrDetail.Size = '160,46'
$btnWrDetail.Add_Click({ Show-Tab $tabAl; Update-NavRail })
$btnWrExport = New-Object System.Windows.Forms.Button
$btnWrExport.Name = 'btnWrExport'; $btnWrExport.Text = (T 'Exporter le rapport'); $btnWrExport.Location = '452,408'; $btnWrExport.Size = '180,46'
# rc10 : la fonction elle-meme (la rc9 cliquait le bouton de l onglet Qualite, sans effet quand cet onglet n est pas affiche)
$btnWrExport.Add_Click({ [void](Export-WrReport) })
$tip.SetToolTip($btnWrExport, (T 'Enregistre le journal et le tableau des pistes du contrôle (gw-log-… .txt et gw-qualite-… .csv, même date et heure), dans le dossier choisi.'))
$btnWrLib = New-Object System.Windows.Forms.Button
$btnWrLib.Name = 'btnWrLib'; $btnWrLib.Text = (T 'Bibliothèque'); $btnWrLib.Location = '664,408'; $btnWrLib.Size = '160,46'
$btnWrLib.Add_Click({ Show-NavPage 'Lib' -Entry })
$lblWrFoot = New-Object System.Windows.Forms.Label
$lblWrFoot.Text = (T "Ce résultat reste affiché dans la rubrique « Disquettes », « Qualité & alignement », avec le détail de chaque piste.")
$lblWrFoot.Location = '12,462'; $lblWrFoot.Size = '812,20'; $lblWrFoot.ForeColor = $script:Theme.Muted; $lblWrFoot.UseMnemonic = $false

$script:WrFormCtl = @($pnlWr1)
$script:WrChoiceCtl = @($lblWr2, $cardWrFast, $cardWrSlow, $cardWrCustom, $pnlWr3, $btnWrGo, $btnWrCancel, $lblWrHint)
$script:WrRunCtl = @($pnlWrRun, $btnWrStop)
$script:WrResCtl = @($pnlWrBanner) + @($script:WrTiles) + @($pnlWrMap, $pnlWrAdvice, $btnWrPrimary, $btnWrDetail, $btnWrExport, $btnWrLib, $lblWrFoot)
foreach ($c in @($script:WrRunCtl) + @($script:WrResCtl)) { $c.Visible = $false }
$tabWr.Controls.AddRange(@($script:WrFormCtl) + @($script:WrChoiceCtl) + @($script:WrRunCtl) + @($script:WrResCtl))
$tabWr.Add_SizeChanged({ if ([string]$script:WrView -eq 'form' -and $script:WrPlanShown) { Set-WrPlanLayout } elseif ([string]$script:WrView -eq 'run') { Update-WrRunView } elseif ([string]$script:WrView -eq 'result' -and $script:WrResult -and $lblWrAdvice.Width -ne (Get-WrLineWidth 788)) { Show-WrResultView $script:WrResult } })
Set-Btn $btnWrDrives 'Usb'
Set-Btn $script:WrOptBtn 'Setting'
Set-Btn $btnWrGo 'Save' 'primary'
Set-Btn $btnWrCancel ''
Set-Btn $btnWrStop 'Stop' 'danger'
Set-Btn $btnWrPrimary 'Save' 'primary'
Set-Btn $btnWrDetail 'Diagnostic'
Set-Btn $btnWrExport 'Page'
Set-Btn $btnWrLib 'Library'
