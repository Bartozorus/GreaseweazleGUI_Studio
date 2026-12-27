# ============================== PAGE « ASSISTANT D ALIGNEMENT » (12.14) ==============================
# Page $tabAlign du controle $tabs, rubrique « Lecteurs » du rail (540 : AllTabs, NoviceTabs, NavPages.Drives) ;
# fonctions : 196. Acces : bouton de la page « Lecteurs » (149) et lien de la page « Qualite & alignement » (plus bas).
# Trois etapes, choisies par les trois boutons du haut : 1 capteur de piste 0, 2 alignement des tetes, 3 controle final.
# Etapes 1 et 3 : colonne de gauche (lancement, « Arreter », compteur, texte de l etape), colonne de droite (bandeau du
# verdict lisible de loin, conseil, tableau des pistes lues). Places posees par Update-AlignAssistLayout (196) a chaque
# changement de taille ; bandeau et tableau remplis par la seule Show-AlignAssistResult (196). Aucun reglage enregistre.
$tabAlign = New-TabPage (T "Assistant d'alignement")
$tabAlign.Name = 'tabAlign'; $tabAlign.Tag = "Assistant-d'alignement"      # aide en ligne (F1, bouton « Aide ») : page du wiki
$script:AsFontBig = New-Object System.Drawing.Font('Segoe UI', 22, [System.Drawing.FontStyle]::Bold)
$script:AsFontTitle = New-Object System.Drawing.Font('Segoe UI', 14.25, [System.Drawing.FontStyle]::Bold)
# Textes des etapes (Set-AlignAssistStepView, 196)
$script:AsTexts = @{
    How1   = (T "1. Insérez la disquette de référence. 2. « Contrôler le capteur » : la tête s'éloigne, revient jusqu'au capteur de piste 0, puis l'assistant lit les cylindres 0 à 3. 3. Suivez le conseil, puis testez la répétabilité.")
    Method = (T "Cochez « En continu » et lancez le contrôle. Déplacez très légèrement le capteur dans un sens jusqu'à ce que le résultat change : repérez la position. Revenez dans l'autre sens jusqu'au changement opposé : repérez-la aussi. Fixez le capteur au milieu des deux repères, puis testez la répétabilité.`n`nL'application ne mesure pas la marge du capteur à l'intérieur d'un pas : seule cette méthode la centre.")
    Heads  = (T "Si seul le circuit du capteur de piste 0 a été déplacé, le moteur pas à pas n'a pas bougé : l'alignement des têtes n'a pas à être retouché. Réglez le capteur (étape 1), puis faites le contrôle final (étape 3).`n`nUn alignement des têtes se juge sur plusieurs disquettes du commerce, jamais sur une disquette écrite par le lecteur à régler.`n`nSans disquette d'alignement analogique ni oscilloscope, l'application ne mesure pas l'alignement lui-même : le guide de réglage cherche seulement la position qui donne la meilleure lecture.")
    How3   = (T "Le contrôle final ramène la tête au capteur, puis lit les cylindres 0, 1, 2, 39, 40, 41, 78 et 79 avec les deux têtes et compare le cylindre lu au cylindre demandé.")
    Final  = (T "Faites ce contrôle une fois le capteur réglé et répétable.`n`nIl dit sur quel cylindre la tête se trouve, du bord au centre, pas la marge de lecture. La colonne « Jitter ns » est indicative (double densité seulement) : elle dépend aussi de la disquette.")
}

# --- En-tete : lecteur regle et disquette de reference ------------------------------------------------------------------
$lblAsDrive = New-Object System.Windows.Forms.Label
$lblAsDrive.Name = 'lblAsDrive'; $lblAsDrive.Location = '12,8'; $lblAsDrive.Size = '758,20'; $lblAsDrive.Font = $bold
$lblAsDrive.ForeColor = $script:Theme.Accent2; $lblAsDrive.UseMnemonic = $false; $lblAsDrive.AutoEllipsis = $true
$lblAsDrive.Text = ((T 'Lecteur réglé : {0}') -f [string][char]0x2013)
# Rappel a la suite du lecteur regle : l assistant agit sur le lecteur branche au Greaseweazle, celui de toute
# l application, choisi dans la page « Lecteurs » ; texte entier dans l infobulle (place : Update-AlignAssistLayout)
$lblAsDriveHint = New-Object System.Windows.Forms.Label
$lblAsDriveHint.Name = 'lblAsDriveHint'; $lblAsDriveHint.Location = '260,8'; $lblAsDriveHint.Size = '510,20'; $lblAsDriveHint.ForeColor = $script:Theme.Muted
$lblAsDriveHint.UseMnemonic = $false; $lblAsDriveHint.AutoEllipsis = $true
$lblAsDriveHint.Text = (T "le lecteur branché ; pour un autre, branchez-le et choisissez-le dans la page « Lecteurs »")
$tip.SetToolTip($lblAsDriveHint, [string]$lblAsDriveHint.Text)
$lblAsDisk = New-Object System.Windows.Forms.Label
$lblAsDisk.Name = 'lblAsDisk'; $lblAsDisk.Location = '12,30'; $lblAsDisk.Size = '758,36'; $lblAsDisk.UseMnemonic = $false
$lblAsDisk.Text = (T "Insérez une disquette au format standard (AmigaDOS ou PC) écrite par un lecteur bien réglé : une disquette du commerce, ou une disquette écrite par votre autre lecteur. Elle n'est pas modifiée : l'assistant ne fait que lire.")

# --- Etapes ----------------------------------------------------------------------------------------------------------
$btnAsStep1 = New-Object System.Windows.Forms.Button
$btnAsStep1.Name = 'btnAsStep1'; $btnAsStep1.Text = (T '1. Capteur de piste 0'); $btnAsStep1.Location = '12,70'; $btnAsStep1.Size = '247,30'
$btnAsStep1.Add_Click({ Show-AlignAssistStep 1 })
$btnAsStep2 = New-Object System.Windows.Forms.Button
$btnAsStep2.Name = 'btnAsStep2'; $btnAsStep2.Text = (T '2. Alignement des têtes'); $btnAsStep2.Location = '267,70'; $btnAsStep2.Size = '247,30'
$btnAsStep2.Add_Click({ Show-AlignAssistStep 2 })
$btnAsStep3 = New-Object System.Windows.Forms.Button
$btnAsStep3.Name = 'btnAsStep3'; $btnAsStep3.Text = (T '3. Contrôle final'); $btnAsStep3.Location = '522,70'; $btnAsStep3.Size = '247,30'
$btnAsStep3.Add_Click({ Show-AlignAssistStep 3 })
$lblAsHow = New-Object System.Windows.Forms.Label
$lblAsHow.Name = 'lblAsHow'; $lblAsHow.Location = '12,106'; $lblAsHow.Size = '758,36'; $lblAsHow.UseMnemonic = $false; $lblAsHow.AutoEllipsis = $true

# --- Colonne de gauche : lancement, arret, compteur, texte de l etape ------------------------------------------------------
$btnAsHome = New-Object System.Windows.Forms.Button
$btnAsHome.Name = 'btnAsHome'; $btnAsHome.Text = (T 'Contrôler le capteur'); $btnAsHome.Location = '12,148'; $btnAsHome.Size = '222,34'
$tip.SetToolTip($btnAsHome, (T "Éloigne la tête de la piste 0, remet le Greaseweazle à l'état de mise sous tension (gw reset) pour qu'il cherche de nouveau le capteur, puis lit les cylindres 0 à 3. Rien n'est écrit sur la disquette."))
$btnAsHome.Add_Click({ [void](Start-AlignAssist 'home') })
$btnAsStop = New-Object System.Windows.Forms.Button
$btnAsStop.Name = 'btnAsStop'; $btnAsStop.Text = (T 'Arrêter'); $btnAsStop.Location = '242,148'; $btnAsStop.Size = '110,34'; $btnAsStop.Enabled = $false
# Hors de la navigation au clavier, comme « Arreter » de la page « Ecrire » (522) : la zone des pages reste active
# pendant un controle, et un appui sur Entree ne doit pas l arreter
$btnAsStop.TabStop = $false
$btnAsStop.Add_Click({ Stop-AlignAssist })
$chkAsLoop = New-Object System.Windows.Forms.CheckBox
$chkAsLoop.Name = 'chkAsLoop'; $chkAsLoop.Text = (T 'En continu'); $chkAsLoop.Location = '12,192'; $chkAsLoop.AutoSize = $true
$tip.SetToolTip($chkAsLoop, (T "Relance le contrôle après la pause, jusqu'à « Arrêter » : le bandeau se met à jour pendant que vous déplacez le capteur. Décochée pendant la pause : le contrôle s'arrête."))
$lblAsPause = New-Object System.Windows.Forms.Label
$lblAsPause.Name = 'lblAsPause'; $lblAsPause.Text = (T 'Pause (s) :'); $lblAsPause.Location = '130,194'; $lblAsPause.AutoSize = $true
$numAsPause = New-Object System.Windows.Forms.NumericUpDown
$numAsPause.Name = 'numAsPause'; $numAsPause.Location = '206,190'; $numAsPause.Width = 48
$numAsPause.Minimum = 0; $numAsPause.Maximum = [int]$script:AlignPauseMax; $numAsPause.Value = [int]$script:AlignPauseDef
$tip.SetToolTip($numAsPause, (T 'Pause entre deux contrôles en continu, en secondes (0 à 30).'))
$btnAsRepeat = New-Object System.Windows.Forms.Button
$btnAsRepeat.Name = 'btnAsRepeat'; $btnAsRepeat.Text = (T 'Tester la répétabilité (10 retours)'); $btnAsRepeat.Location = '12,222'; $btnAsRepeat.Size = '340,34'
$tip.SetToolTip($btnAsRepeat, (T "Dix retours au capteur de suite, depuis des cylindres de départ différents (2, 5, 10, 20, 40, 79, 1, 3, 60, 30) : la tête doit revenir chaque fois au cylindre 0."))
$btnAsRepeat.Add_Click({ [void](Start-AlignAssist 'repeat') })
$btnAsFinal = New-Object System.Windows.Forms.Button
$btnAsFinal.Name = 'btnAsFinal'; $btnAsFinal.Text = (T 'Lancer le contrôle final'); $btnAsFinal.Location = '12,148'; $btnAsFinal.Size = '222,34'; $btnAsFinal.Visible = $false
$btnAsFinal.Add_Click({ [void](Start-AlignAssist 'final') })
$lblAsCount = New-Object System.Windows.Forms.Label
$lblAsCount.Name = 'lblAsCount'; $lblAsCount.Location = '12,264'; $lblAsCount.Size = '340,20'; $lblAsCount.ForeColor = $script:Theme.Muted
$lblAsCount.UseMnemonic = $false; $lblAsCount.AutoEllipsis = $true
$lblAsMethodT = New-Object System.Windows.Forms.Label
$lblAsMethodT.Name = 'lblAsMethodT'; $lblAsMethodT.Text = (T 'Méthode pour centrer le capteur'); $lblAsMethodT.Location = '12,288'; $lblAsMethodT.Size = '340,20'
$lblAsMethodT.Font = $bold; $lblAsMethodT.ForeColor = $script:Theme.Accent2; $lblAsMethodT.UseMnemonic = $false
# Texte de l etape dans un panneau defilant : entier a la taille par defaut de la fenetre, defile dans une page basse
$pnlAsText = New-Object System.Windows.Forms.Panel
$pnlAsText.Name = 'pnlAsText'; $pnlAsText.Location = '12,310'; $pnlAsText.Size = '340,24'; $pnlAsText.AutoScroll = $true
$lblAsText = New-Object System.Windows.Forms.Label
$lblAsText.Name = 'lblAsText'; $lblAsText.Location = '0,0'; $lblAsText.Size = '320,200'; $lblAsText.UseMnemonic = $false
$pnlAsText.Controls.Add($lblAsText)
$btnAsGuide = New-Object System.Windows.Forms.Button
$btnAsGuide.Name = 'btnAsGuide'; $btnAsGuide.Text = (T 'Ouvrir le guide de réglage'); $btnAsGuide.Location = '12,260'; $btnAsGuide.Size = '240,34'; $btnAsGuide.Visible = $false
$tip.SetToolTip($btnAsGuide, (T "Montre la page « Qualité & alignement » avec la case « Mode réglage du lecteur (guide) » cochée."))
$btnAsGuide.Add_Click({ Show-AlignAssistGuide })

# --- Colonne de droite : bandeau du verdict, conseil, tableau --------------------------------------------------------------
$pnlAsBanner = New-Object System.Windows.Forms.Panel
$pnlAsBanner.Name = 'pnlAsBanner'; $pnlAsBanner.Location = '364,148'; $pnlAsBanner.Size = '406,76'
$lblAsBig = New-Object System.Windows.Forms.Label
$lblAsBig.Name = 'lblAsBig'; $lblAsBig.Location = '0,0'; $lblAsBig.Size = '112,76'; $lblAsBig.Font = $script:AsFontBig; $lblAsBig.TextAlign = 'MiddleCenter'
$lblAsBig.BackColor = [System.Drawing.Color]::Transparent; $lblAsBig.UseMnemonic = $false
$lblAsTitle = New-Object System.Windows.Forms.Label
$lblAsTitle.Name = 'lblAsTitle'; $lblAsTitle.Location = '112,0'; $lblAsTitle.Size = '288,76'; $lblAsTitle.Font = $script:AsFontTitle; $lblAsTitle.TextAlign = 'MiddleLeft'
$lblAsTitle.BackColor = [System.Drawing.Color]::Transparent; $lblAsTitle.UseMnemonic = $false; $lblAsTitle.AutoEllipsis = $true
$pnlAsBanner.Controls.AddRange(@($lblAsBig, $lblAsTitle))
$lblAsAdvice = New-Object System.Windows.Forms.Label
$lblAsAdvice.Name = 'lblAsAdvice'; $lblAsAdvice.Location = '364,228'; $lblAsAdvice.Size = '406,56'; $lblAsAdvice.UseMnemonic = $false; $lblAsAdvice.AutoEllipsis = $true
$lvAs = New-Object System.Windows.Forms.ListView
$lvAs.Name = 'lvAs'; $lvAs.Location = '364,288'; $lvAs.Size = '406,46'; $lvAs.View = 'Details'; $lvAs.FullRowSelect = $true; $lvAs.MultiSelect = $false
$lvAs.HeaderStyle = 'Nonclickable'; $lvAs.Font = $script:WrFontSmall
[void]$lvAs.Columns.Add((T 'Cylindre demandé'), 116); [void]$lvAs.Columns.Add((T 'Tête'), 46); [void]$lvAs.Columns.Add((T 'Cylindre lu'), 80)
[void]$lvAs.Columns.Add((T 'En-têtes'), 96); [void]$lvAs.Columns.Add((T 'Écart'), 52); [void]$lvAs.Columns.Add((T 'Jitter ns'), 0)

$tabAlign.Controls.AddRange(@($lblAsDrive, $lblAsDriveHint, $lblAsDisk, $btnAsStep1, $btnAsStep2, $btnAsStep3, $lblAsHow, $btnAsHome, $btnAsStop, $chkAsLoop, $lblAsPause,
    $numAsPause, $btnAsRepeat, $btnAsFinal, $lblAsCount, $lblAsMethodT, $pnlAsText, $btnAsGuide, $pnlAsBanner, $lblAsAdvice, $lvAs))
Set-Btn $btnAsHome 'Play' 'primary'
Set-Btn $btnAsStop 'Stop' 'danger'
Set-Btn $btnAsRepeat 'Sync'
Set-Btn $btnAsFinal 'Check' 'primary'
Set-Btn $btnAsGuide 'Diagnostic'
$tabAlign.Add_Resize({ Update-AlignAssistLayout })
$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabAlign) { Update-AlignAssistPage } })
Set-AlignAssistStepView 1
Show-AlignAssistResult $null

# --- Acces depuis la page « Qualite & alignement » (530) : lien au-dessus de la case « Mode reglage du lecteur (guide) »,
# dans la bande libre entre la rangee des champs (y = 11 a 36) et la case (y = 52 depuis la 12.14) ; ajoute ici, apres les controles de la
# page (dessous dans l ordre d empilement), sans en deplacer aucun
$lnkAlAssist = New-Object System.Windows.Forms.LinkLabel
# 12.14 (version finale, rendu hors ecran) : 16 px de haut (13 px coupaient le bas du texte), de y = 36 a 52, case du guide
# en dessous (y = 52, 530) ; le champ de la pause n est plus a cote (ligne de la reference, avant « Exporter le
# tableau », 530)
$lnkAlAssist.Name = 'lnkAlAssist'; $lnkAlAssist.Text = (T "Assistant d'alignement…"); $lnkAlAssist.Location = '568,36'; $lnkAlAssist.Size = '150,16'
$lnkAlAssist.Font = New-Object System.Drawing.Font('Segoe UI', 8.25); $lnkAlAssist.UseMnemonic = $false
$lnkAlAssist.LinkColor = $script:Theme.Accent; $lnkAlAssist.ActiveLinkColor = $script:Theme.Accent2
$tip.SetToolTip($lnkAlAssist, (T "Capteur de piste 0, alignement des têtes et contrôle final, pas à pas, après un démontage du lecteur."))
$lnkAlAssist.Add_LinkClicked({ Show-Tab $tabAlign; Update-NavRail })
$tabAl.Controls.Add($lnkAlAssist)
