# ============================== ACCUEIL ========================================
# Point d entree pour un debutant : une carte par tache courante, qui ouvre l onglet adapte ou lance l action.
# 12.12 rc9 : la page et son entree du rail s appellent « Accueil », premiere entree du rail (la rc8 l avait nommee
# « Aide », a tort : c est la page d accueil ; l aide en ligne reste au bouton « Aide » du bandeau et a la touche F1)
$tabH = New-TabPage (T 'Accueil')
$tabH.AutoScroll = $true

$lblHTitle = New-Object System.Windows.Forms.Label
$lblHTitle.Text = (T 'Que voulez-vous faire ?'); $lblHTitle.Location = '14,8'; $lblHTitle.AutoSize = $true
$lblHTitle.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 13); $lblHTitle.ForeColor = $script:Theme.Accent2
$lblHSub = New-Object System.Windows.Forms.Label
$lblHSub.Text = (T "Choisissez une tâche : l'application règle les options pour vous. F1 ouvre l'aide de l'onglet affiché.")
$lblHSub.Location = '16,38'; $lblHSub.AutoSize = $true; $lblHSub.ForeColor = $script:Theme.Muted

# 12.7 : zone de progression de la calibration, a la place du titre et du sous-titre (14,4, largeur des deux colonnes de
# cartes, 56 px au-dessus de la premiere rangee en 14,64) : titre et liens, barre, detail. Update-HomeProgress (minuterie)
$pnlHomeProg = New-Object System.Windows.Forms.Panel
$pnlHomeProg.Name = 'pnlHomeProg'; $pnlHomeProg.Location = '14,4'; $pnlHomeProg.Size = '756,56'; $pnlHomeProg.Visible = $false
$lblHProgTitle = New-Object System.Windows.Forms.Label
$lblHProgTitle.Name = 'lblHProgTitle'; $lblHProgTitle.AutoSize = $false; $lblHProgTitle.UseMnemonic = $false; $lblHProgTitle.Location = '0,0'; $lblHProgTitle.Size = '756,20'
$lblHProgTitle.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 10.5); $lblHProgTitle.ForeColor = $script:Theme.Accent2
$pbHProg = New-Object System.Windows.Forms.ProgressBar
$pbHProg.Name = 'pbHProg'; $pbHProg.Location = '0,22'; $pbHProg.Size = '756,12'; $pbHProg.Minimum = 0; $pbHProg.Maximum = 100
$lblHProgDetail = New-Object System.Windows.Forms.Label
$lblHProgDetail.Name = 'lblHProgDetail'; $lblHProgDetail.AutoSize = $false; $lblHProgDetail.UseMnemonic = $false; $lblHProgDetail.Location = '0,37'; $lblHProgDetail.Size = '756,19'
$lblHProgDetail.ForeColor = $script:Theme.Muted
# Titre et detail dans leurs couleurs pendant une commande gw (Set-Busy desactive les onglets : texte grise sinon)
$lblHProgTitle.Add_Paint({ Draw-HomeProgText $this $_ }); $lblHProgDetail.Add_Paint({ Draw-HomeProgText $this $_ })
$lnkHProgLog = New-Object System.Windows.Forms.LinkLabel; $lnkHProgLog.Name = 'lnkHProgLog'
$lnkHProgCurve = New-Object System.Windows.Forms.LinkLabel; $lnkHProgCurve.Name = 'lnkHProgCurve'
$lnkHProgClose = New-Object System.Windows.Forms.LinkLabel; $lnkHProgClose.Name = 'lnkHProgClose'
foreach ($lk in @($lnkHProgLog, $lnkHProgCurve, $lnkHProgClose)) { $lk.AutoSize = $true; $lk.UseMnemonic = $false; $lk.Visible = $false; $lk.Location = '0,1'; $lk.LinkColor = $script:Theme.Accent; $lk.ActiveLinkColor = $script:Theme.Accent2 }
$lnkHProgLog.Text = (T 'Afficher le journal'); $lnkHProgCurve.Text = (T 'Afficher la courbe'); $lnkHProgClose.Text = (T 'Fermer')
# Journal : affiche comme par le bouton « Afficher journal » de la barre (jamais force par la zone elle-meme)
$lnkHProgLog.Add_LinkClicked({ Set-LogVisible $true; Update-HomeProgress })
$lnkHProgCurve.Add_LinkClicked({ $d = $script:HomeProgDone; if ($d) { Show-PrecompCurve ([string]$d.Family) ([bool]$d.Slow) } })
$lnkHProgClose.Add_LinkClicked({ Clear-HomeProgress })
$pnlHomeProg.Controls.AddRange(@($lblHProgTitle, $pbHProg, $lblHProgDetail, $lnkHProgLog, $lnkHProgCurve, $lnkHProgClose))
foreach ($lk in @($lnkHProgLog, $lnkHProgCurve, $lnkHProgClose)) { $lk.BringToFront() }

$cardRestore = New-HomeCard 'History' (T 'Restaurer une disquette') (T "Copier une disquette d'origine sur une disquette vierge, avec les contrôles les plus stricts.") '14,64' { Show-Tab $tabRs }
$cardWrite   = New-HomeCard 'Save' (T 'Écrire une image sur une disquette') (T "Choisir un fichier (ADF, IPF, SCP...) dans votre bibliothèque et l'écrire sur une disquette.") '397,64' { Show-Tab $tabL }
$cardRead    = New-HomeCard 'Download' (T 'Sauvegarder une disquette') (T "Lire une disquette et l'enregistrer dans un fichier : SCP pour archiver, ADF pour un émulateur.") '14,156' { Show-Tab $tabR }
$cardCheck   = New-HomeCard 'Diagnostic' (T 'Vérifier une disquette ou un lecteur') (T 'Mesurer la qualité de lecture piste par piste, ou guider le réglage de l''alignement.') '397,156' { Show-Tab $tabAl }
# Carte Calibration a la place de l ancienne carte Courbe (courbe affichee depuis sa fenetre) ; 397,248 : carte Nettoyage
$cardCalib   = New-HomeCard 'Stopwatch' (T 'Calibrer le lecteur') (T 'Choisir un type de disquette, voir sa courbe et calibrer le lecteur : complète ou rapide.') '14,248' { Show-HomeCalib }
$cardTest    = New-HomeCard 'Usb' (T 'Tester le Greaseweazle') (T 'Vérifier que la carte répond (gw info), puis détecter les lecteurs branchés (A, B, 0 à 3).') '14,340' {
    if (Get-AppBusy) { return }                           # 12.8 (D20) : aussi pendant un prechauffage ou la mesure continue
    $script:InfoArgs = @('info'); if ($txtDev.Text.Trim()) { $script:InfoArgs += "--device=$($txtDev.Text.Trim())" }
    $script:Chain.Clear()
    $script:Chain.Enqueue({ Start-Gw $script:InfoArgs })
    $script:Chain.Enqueue({ Start-DriveDetect })
    Invoke-NextChainStep
}
$cardHelp    = New-HomeCard 'Help' (T 'Guide pas à pas') (T 'Ouvrir l''aide en ligne : premiers pas, glossaire des termes, dépannage.') '397,340' { Open-Help 'Premiers-pas' }
$cardClean   = New-HomeCard 'Repair' (T 'Nettoyer les têtes du lecteur') (T 'Procédure en images. Disquette de nettoyage uniquement, jamais une vraie disquette.') '397,248' { Show-CleanDialog }
$cardJitter  = New-HomeCard 'Setting' (T 'Régler le jitter') (T "Choisir le jitter maximal d'une piste saine : plus il est strict, plus l'écriture lente réécrit de pistes.") '14,432' { Show-JitterSettings }
$script:HomeCalDesc = $cardCalib.Controls[3].Text      # description d origine, remplacee par la progression (Update-HomeCalibCard)
# 12.10 (relecture de la RC) : description de la carte « Calibrer le lecteur » : points de suspension, texte complet en
# infobulle quand il depasse ses deux lignes (Update-HomeCalDescTip, 200) : le bilan d une calibration avec un
# avertissement (« Limite de precompensation atteinte... ») tenait sur trois lignes, la 3e coupee a mi-hauteur
$cardCalib.Controls[3].AutoEllipsis = $true
$cardCalib.Controls[3].Add_TextChanged({ Update-HomeCalDescTip })
# 12.11 (lot LN-b) : lecteurs enregistres (fenetre frmDrives, 112), dernier emplacement libre de l Accueil ; description
# de Get-DrivesCardText (fiches sans connexion comptees), mise a jour par Update-DriveList
$cardDrives  = New-HomeCard 'Pin' (T 'Lecteurs') (Get-DrivesCardText) '397,432' { Show-NavPage 'Drives' -Entry }   # 12.12 finale : page « Lecteurs »
$script:DrvDlg = $null
$tabH.Controls.AddRange(@($lblHTitle, $lblHSub, $pnlHomeProg, $cardRestore, $cardWrite, $cardRead, $cardCheck, $cardCalib, $cardClean, $cardTest, $cardHelp, $cardJitter, $cardDrives))

# ============================== RESTAURATION : INTERFACE =======================
# Assistant : lecture de l original, changement de disquette, ecriture stricte, controle et comparaison. La logique
# (machine d etats $script:Restore) est dans la section RESTAURATION : LOGIQUE.
$tabRs = New-TabPage (T 'Restauration')
$tabRs.AutoScroll = $true
$script:RsFluxItem = (T 'Copie exacte du flux (disquette protégée ou format inconnu)')
$script:RsAutoItem = (T 'Détection automatique (conseillée)')

# 12.8 (D10, D11) : un seul lecteur, celui du bandeau ; maquette d A1 § 2.6 (cadre 1 : lecteur et format, cadre 2 :
# calibration du lecteur, cadre 3 : sauvegarde)
$grpRsSrc = New-Group (T '1. Disquette d''origine') '10,4' '380,118'; $grpRsSrc.Anchor = 'Top,Left'
$lblRsDrive = New-Object System.Windows.Forms.Label
$lblRsDrive.Location = '78,24'; $lblRsDrive.Size = '290,20'; $lblRsDrive.AutoEllipsis = $true
$tip.SetToolTip($lblRsDrive, (T "Lecteur qui lit l'original puis écrit la copie : le lecteur choisi (page « Lecteurs »). L'application vous demande de changer de disquette entre la lecture et l'écriture."))
$cmbRsFmt = New-Object System.Windows.Forms.ComboBox
$cmbRsFmt.Location = '78,48'; $cmbRsFmt.Width = 290; $cmbRsFmt.DropDownWidth = 360; $cmbRsFmt.DropDownStyle = 'DropDownList'
# Elements dans l ordre des codes du reglage restoreFormat (D13) : l index 0 est la detection automatique, pas le flux
foreach ($rsCode in $script:SettingDefs['restoreFormat'].Codes) {
    [void]$cmbRsFmt.Items.Add($(if ($rsCode -eq 'auto') { $script:RsAutoItem } elseif ($rsCode -eq 'flux') { $script:RsFluxItem } else { $rsCode }))
}
Register-SettingCtl 'restoreFormat' $cmbRsFmt
$tip.SetToolTip($cmbRsFmt, (T "Format de la disquette d'origine.`nDétection automatique (conseillée) : le format est identifié à la lecture de l'original. Format non reconnu ou disquette protégée contre la copie : copie exacte du flux.`nAvec un format (amiga.amigados pour une disquette Amiga, par exemple) : chaque secteur est lu et vérifié, la copie est écrite avec la précompensation calibrée puis comparée secteur par secteur à l'original.`nCopie exacte du flux : pour une disquette protégée contre la copie ou d'un format absent de la liste, sans comparaison par secteur. Le signal est recopié tel quel, sans précompensation, sauf si la case « Régulariser le flux d'une copie de flux » de la page « Paramètres » est cochée. Quand l'index d'une piste tombe au milieu des données, la fin de son écriture est placée dans un espace vide de la piste (case « Placer la fin de l'écriture d'une copie de flux dans un espace vide », cochée par défaut)."))   # 12.15 rc2 (etape 7) : B4, A1
$lblRsFmtFound = New-Object System.Windows.Forms.Label
$lblRsFmtFound.Location = '12,76'; $lblRsFmtFound.Size = '360,20'; $lblRsFmtFound.AutoEllipsis = $true; $lblRsFmtFound.ForeColor = $script:Theme.Muted
$lblRsSrcHint = New-Object System.Windows.Forms.Label
$lblRsSrcHint.Text = (T 'Conseil : protégez-la en écriture avant de commencer.')
$lblRsSrcHint.Location = '12,96'; $lblRsSrcHint.Size = '360,20'; $lblRsSrcHint.ForeColor = $script:Theme.Muted
$tip.SetToolTip($lblRsSrcHint, (T 'Disquette 3,5" : fenêtre de protection ouverte. 5,25" : encoche couverte. Ainsi, même une erreur de manipulation ne peut pas l''effacer.'))
$grpRsSrc.Controls.AddRange(@((New-Label (T 'Lecteur :') '12,24'), $lblRsDrive, (New-Label (T 'Format :') '12,51'), $cmbRsFmt, $lblRsFmtFound, $lblRsSrcHint))

$grpRsCal = New-Group (T '2. Calibration du lecteur') '10,126' '380,80'; $grpRsCal.Anchor = 'Top,Left'
$lblRsCal = New-Object System.Windows.Forms.Label
$lblRsCal.Location = '12,20'; $lblRsCal.Size = '262,54'; $lblRsCal.AutoEllipsis = $true
$btnRsCurve = New-Object System.Windows.Forms.Button
$btnRsCurve.Text = (T 'Courbe'); $btnRsCurve.Location = '280,20'; $btnRsCurve.Size = '90,34'; $btnRsCurve.Anchor = 'Top,Right'; $btnRsCurve.Enabled = $false
$tip.SetToolTip($btnRsCurve, (T "Affiche la courbe de précompensation appliquée par la restauration, une courbe par tête si elle existe : haute densité pour un format haute densité choisi, double densité pour un format double densité ; en détection automatique, où le format n'est connu qu'à la lecture, double densité, à défaut haute densité ; avec un lecteur cible choisi dans l'onglet Écriture, la courbe croisée double densité que la restauration écrit ; pour une copie de flux avec la case « Régulariser le flux d'une copie de flux » de la page « Paramètres » cochée, la courbe double densité du lecteur. Inactif quand aucune courbe ne s'applique : aucune courbe de la famille du format choisi, copie exacte du flux non régularisée (écrite sans précompensation), restauration refusée pour le lecteur cible (le cadre le dit)."))   # 12.10 (relecture de la RC) : courbe croisee (Get-RsCurveSet, 300) ; fix1 : inactif sans courbe ecrite ; fix2 : familles de la copie (Get-RestorePlan)
$btnRsCurve.Add_Click({ Show-RsCurve })
$grpRsCal.Controls.AddRange(@($lblRsCal, $btnRsCurve))

$grpRsDir = New-Group (T '3. Sauvegarde (original lu, copie relue, rapport)') '10,210' '380,82'; $grpRsDir.Anchor = 'Top,Left'
$txtRsDir = New-Object System.Windows.Forms.TextBox
$txtRsDir.Location = '78,21'; $txtRsDir.Width = 256
$btnRsDir = New-Object System.Windows.Forms.Button
$btnRsDir.Text = '...'; $btnRsDir.Location = '340,20'; $btnRsDir.Width = 30
$btnRsDir.Add_Click({
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = (T 'Dossier où enregistrer la lecture de l''original, la relecture de la copie et le rapport')
    if ($txtRsDir.Text -and (Test-Path -LiteralPath $txtRsDir.Text)) { $d.SelectedPath = $txtRsDir.Text }
    if ($d.ShowDialog() -eq 'OK') { $txtRsDir.Text = $d.SelectedPath }
})
$txtRsName = New-Object System.Windows.Forms.TextBox
$txtRsName.Location = '78,51'; $txtRsName.Width = 292
# 12.15 rc2 (D4) : champ vide = dossier par defaut de ce poste, resolu a chaque restauration (Get-RestoreFolderLoaded, 300)
$tip.SetToolTip($txtRsDir, (T "Dossier où sont enregistrés la lecture de l'original, la relecture de la copie et le rapport de restauration. Vide : dossier « Restaurations » dans les Documents de ce poste. Un autre dossier choisi ici est enregistré tel quel dans la configuration ; le dossier par défaut n'y est pas gardé."))
$tip.SetToolTip($txtRsName, (T 'Nom des fichiers enregistrés, par exemple « Workbench 1.3 ». Vide : date et heure.'))
$grpRsDir.Controls.AddRange(@((New-Label (T 'Dossier :') '12,24'), $txtRsDir, $btnRsDir, (New-Label (T 'Nom :') '12,54'), $txtRsName))
Set-Cue $txtRsDir (T '…\Greaseweazle Studio\Restaurations')   # 12.11 : repere raccourci (283 px pour un champ de 256 px : il etait coupe) ; fin du dossier par defaut de Get-RestoreDefaultDir (300)
Set-Cue $txtRsName (T 'vide = date et heure')

$btnRsStart = New-Object System.Windows.Forms.Button
$btnRsStart.Text = (T 'RESTAURER LA DISQUETTE'); $btnRsStart.Location = '10,300'; $btnRsStart.Size = '250,40'; $btnRsStart.Font = $bold
$btnRsStart.Add_Click({ try { Start-UnattendedWrite -Restore; Start-Restore } catch { Append-Log ((T "ERREUR restauration : {0}") -f "$($_.Exception.Message)") } })
$lblRsRules = New-Object System.Windows.Forms.Label
# 12.10 (captures du wiki) : largeur fixe de 372 px, hauteur a la mesure du texte (Update-RsRules, 300) : a 100 px de
# haut, la fin des regles (« puis relecture et comparaison avec l'original ») etait coupee
$lblRsRules.Location = '404,232'; $lblRsRules.AutoSize = $true; $lblRsRules.MinimumSize = New-Object System.Drawing.Size(372, 0); $lblRsRules.MaximumSize = New-Object System.Drawing.Size(372, 0); $lblRsRules.ForeColor = $script:Theme.Muted
$tip.SetToolTip($btnRsStart, (T "Lit l'original, vous demande de changer de disquette, puis écrit et contrôle la copie avec les règles les plus strictes.`nDurée : de quelques minutes à plus d'une demi-heure selon la calibration et l'état des disquettes."))

$lblRsStepsTitle = New-Object System.Windows.Forms.Label
$lblRsStepsTitle.Text = (T 'Étapes'); $lblRsStepsTitle.Location = '402,8'; $lblRsStepsTitle.AutoSize = $true
$lblRsStepsTitle.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 10.5); $lblRsStepsTitle.ForeColor = $script:Theme.Accent2
$script:RsStepNames = @((T 'Lire la disquette d''origine'), (T 'Vérifier la lecture'), (T 'Changer de disquette'),
    (T 'Vérifier la disquette de destination'), (T 'Calibrer le lecteur si nécessaire'), (T 'Écrire la tête 0 puis la tête 1'),
    (T 'Contrôler toutes les pistes'), (T 'Comparer la copie à l''original'))
$script:RsStepLabels = @()
for ($i = 0; $i -lt $script:RsStepNames.Count; $i++) {
    $l = New-Object System.Windows.Forms.Label
    $l.Location = New-Object System.Drawing.Point(404, (32 + 21 * $i)); $l.Size = '372,20'; $l.AutoEllipsis = $true
    $l.ForeColor = $script:Theme.Muted; $l.Text = "○  " + $script:RsStepNames[$i]
    # 12.8 (lot 3b, D15) : icone d etat de 16 px a la place du glyphe, texte dans sa couleur meme onglets desactives
    $l.Tag = 'pending'; $l.Add_Paint({ param($s, $e) Draw-RsStepLabel $s $e })
    $script:RsStepLabels += $l
}
$lblRsNow = New-Object System.Windows.Forms.Label
$lblRsNow.Location = '404,204'; $lblRsNow.Size = '372,22'; $lblRsNow.AutoEllipsis = $true; $lblRsNow.ForeColor = $script:Theme.Accent

# Attente du changement de disquette : la sequence est en pause, sans commande gw en cours
$pnlRsWait = New-Object System.Windows.Forms.Panel
$pnlRsWait.Location = '402,230'; $pnlRsWait.Size = '374,104'; $pnlRsWait.BackColor = [System.Drawing.Color]::FromArgb(255, 246, 220); $pnlRsWait.Visible = $false
$lblRsWait = New-Object System.Windows.Forms.Label
$lblRsWait.Location = '8,6'; $lblRsWait.AutoSize = $true; $lblRsWait.MaximumSize = New-Object System.Drawing.Size(358, 0); $lblRsWait.ForeColor = [System.Drawing.Color]::FromArgb(90, 60, 0)
$btnRsGo = New-Object System.Windows.Forms.Button
# 12.8 (lot 5) : boutons de 34 px (deux hauteurs, 34 et 40 px) ; positions et hauteur de l encadre calculees par
# Enter-RestoreWait
$btnRsGo.Text = (T 'Continuer'); $btnRsGo.Location = '8,68'; $btnRsGo.Size = '120,34'
$btnRsGo.Add_Click({ try { Resume-Restore $false } catch { Append-Log ((T "ERREUR restauration : {0}") -f "$($_.Exception.Message)") } })
$btnRsForce = New-Object System.Windows.Forms.Button
$btnRsForce.Text = (T 'Écraser quand même'); $btnRsForce.Location = '134,68'; $btnRsForce.Size = '140,34'; $btnRsForce.Visible = $false
$btnRsForce.Add_Click({ try { Resume-Restore $true } catch { Append-Log ((T "ERREUR restauration : {0}") -f "$($_.Exception.Message)") } })
$btnRsCancel = New-Object System.Windows.Forms.Button
$btnRsCancel.Text = (T 'Annuler'); $btnRsCancel.Location = '280,68'; $btnRsCancel.Size = '86,34'
$btnRsCancel.Add_Click({ Stop-Restore (T 'annulée par l''utilisateur') })
$pnlRsWait.Controls.AddRange(@($lblRsWait, $btnRsGo, $btnRsForce, $btnRsCancel))

# Verdict final
$lblRsResult = New-Object System.Windows.Forms.Label
$lblRsResult.Location = '402,230'; $lblRsResult.AutoSize = $true; $lblRsResult.MaximumSize = New-Object System.Drawing.Size(374, 0); $lblRsResult.MinimumSize = New-Object System.Drawing.Size(374, 64)
# 12.8 (lot 3b) : icone d etat de 48 px dans la marge gauche (Show-RestoreResult, Draw-RsResultIcon)
$lblRsResult.Visible = $false; $lblRsResult.Padding = New-Object System.Windows.Forms.Padding(64, 8, 8, 8)
$lblRsResult.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 9.75)
$lblRsResult.Add_Paint({ param($s, $e) Draw-RsResultIcon $e })

$tabRs.Controls.AddRange(@($grpRsSrc, $grpRsCal, $grpRsDir, $btnRsStart, $lblRsRules, $lblRsStepsTitle) + $script:RsStepLabels + @($lblRsNow, $pnlRsWait, $lblRsResult))
Set-Btn $btnRsStart 'History' 'primary'
Set-Btn $btnRsDir 'FolderOpen' -IconOnly
Set-Btn $btnRsCurve 'Diagnostic'
Set-Btn $btnRsGo 'Play' 'primary'
Set-Btn $btnRsForce 'Delete' 'danger'
Set-Btn $btnRsCancel 'Stop'                  # 12.8 (lot 5) : seul bouton qui n avait pas le style commun (A4 § 2.2)
# 12.8 (FIX5) : boutons de l encadre d attente et « Courbe » a la largeur de leur texte (Annuler, Ecraser quand meme et
# Courbe etaient coupes) ; Enter-RestoreWait place Annuler apres Continuer, « Ecraser quand meme » seul sur sa ligne
foreach ($fitBtn in @($btnRsGo, $btnRsForce, $btnRsCancel)) { Set-BtnFitWidth $fitBtn }
Set-BtnFitWidth $btnRsCurve -KeepRight
Set-Btn $btnHelpTop 'Help'

# Aide en ligne : page du wiki de chaque onglet (F1, bouton Aide)
$tabH.Tag = 'Premiers-pas'; $tabRs.Tag = 'Restaurer-une-disquette'; $tabL.Tag = 'Autres-onglets'; $tabW.Tag = 'Écriture'
$tabR.Tag = 'Autres-onglets'; $tabCv.Tag = 'Autres-onglets'; $tabCmp.Tag = 'Autres-onglets'; $tabAl.Tag = 'Qualité-et-alignement'
$tabT.Tag = 'Autres-onglets'; $tabD.Tag = 'Autres-onglets'; $tabC.Tag = 'Autres-onglets'

# ============================== 12.12 (interface, lot A) : RUBRIQUES ===========
# Trois pages nouvelles, atteintes par le rail : « Disquettes » (six taches, qui ouvrent les pages existantes),
# « Lecteurs » et « Parametres » (pages provisoires : les actions deja presentes sur l Accueil et dans les onglets
# techniques, en attendant leurs pages definitives). Aide de ces pages : celle des premiers pas
function New-PageTitle([string]$text, [string]$sub) {
    $a = New-Object System.Windows.Forms.Label
    $a.Text = $text; $a.Location = '14,8'; $a.AutoSize = $true; $a.UseMnemonic = $false
    $a.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 13); $a.ForeColor = $script:Theme.Accent2
    $b = New-Object System.Windows.Forms.Label
    $b.Text = $sub; $b.Location = '16,38'; $b.AutoSize = $true; $b.ForeColor = $script:Theme.Muted; $b.UseMnemonic = $false
    return @($a, $b)
}
$tabDk = New-TabPage (T 'Disquettes'); $tabDk.AutoScroll = $true; $tabDk.Tag = 'Premiers-pas'
$cardDkRead    = New-TaskCard 'Download' (T 'Sauvegarder') (T "Lire une disquette et garder son image sur l'ordinateur.") '14,66' { Show-Tab $tabR }
$cardDkRestore = New-TaskCard 'History' (T 'Restaurer') (T "Copier une disquette d'origine sur une disquette vierge, avec les contrôles les plus stricts.") '274,66' { Show-Tab $tabRs }
$cardDkCheck   = New-TaskCard 'Diagnostic' (T 'Vérifier') (T "Mesurer la qualité d'une disquette, piste par piste.") '534,66' { Show-Tab $tabAl }
$cardDkCompare = New-TaskCard 'Copy' (T 'Comparer') (T 'Dire si une disquette est identique à une image.') '14,196' { Show-Tab $tabCmp }
$cardDkConvert = New-TaskCard 'Switch' (T 'Convertir') (T "Changer le format d'une image de disquette.") '274,196' { Show-Tab $tabCv }
$cardDkClean   = New-TaskCard 'Repair' (T 'Nettoyer') (T 'Nettoyer les têtes du lecteur. Disquette de nettoyage uniquement.') '534,196' { Show-CleanDialog }
$lnkDkWrite = New-Object System.Windows.Forms.LinkLabel
$lnkDkWrite.Name = 'lnkDkWrite'; $lnkDkWrite.Text = (T 'Écrire une image choisie dans un fichier…'); $lnkDkWrite.Location = '16,330'; $lnkDkWrite.AutoSize = $true
$lnkDkWrite.LinkColor = $script:Theme.Accent; $lnkDkWrite.ActiveLinkColor = $script:Theme.Accent2; $lnkDkWrite.UseMnemonic = $false
$lnkDkWrite.Add_LinkClicked({ Show-Tab $tabW })
$tabDk.Controls.AddRange(@((New-PageTitle (T 'Que voulez-vous faire avec une disquette ?') (T 'Pour écrire un jeu sur une disquette, passez par la Bibliothèque.')) + @($cardDkRead, $cardDkRestore, $cardDkCheck, $cardDkCompare, $cardDkConvert, $cardDkClean, $lnkDkWrite)))

$tabDr = New-TabPage (T 'Lecteurs'); $tabDr.AutoScroll = $true; $tabDr.Tag = 'Premiers-pas'
# 12.12 finale (lot D, maquette ui2-01 validee le 27/11/2026) : page definitive (149). « Qui ecrit, qui lira » (listes
# miroirs de celle du bandeau et de « La disquette sera lue par »), lecteurs enregistres et fiche du lecteur choisi (memes
# fonctions que la fenetre « Lecteurs »), calibrations, carte Greaseweazle. Les cartes provisoires deviennent des boutons et
# des liens de la page
$drvPage = New-DrvPage $tabDr
$drvPage.GwTest.Tag = $cardTest.Tag
$drvPage.GwTest.Add_Click({ if ($this.Tag -and -not (Get-AppBusy)) { & $this.Tag } })
$lnkDrClean = New-Object System.Windows.Forms.LinkLabel
$lnkDrClean.Name = 'lnkDrClean'; $lnkDrClean.Text = (T 'Nettoyer les têtes du lecteur…'); $lnkDrClean.AutoSize = $true; $lnkDrClean.UseMnemonic = $false
$lnkDrClean.LinkColor = $script:Theme.Accent; $lnkDrClean.ActiveLinkColor = $script:Theme.Accent2
$lnkDrClean.Add_LinkClicked({ Show-CleanDialog })
$lnkDrCmd = New-Object System.Windows.Forms.LinkLabel
$lnkDrCmd.Name = 'lnkDrCmd'; $lnkDrCmd.Text = (T 'Commande libre…'); $lnkDrCmd.AutoSize = $true; $lnkDrCmd.UseMnemonic = $false
$lnkDrCmd.LinkColor = $script:Theme.Accent; $lnkDrCmd.ActiveLinkColor = $script:Theme.Accent2
$lnkDrCmd.Add_LinkClicked({ Show-Tab $tabC })
$drvPage.Gw.Controls.AddRange(@($lnkDrClean, $lnkDrCmd))
# 12.12 finale (pastille « materiel ») : port du Greaseweazle, miroir du champ « COM : » du bandeau, masque
$lblDrCom = New-Object System.Windows.Forms.Label
$lblDrCom.Name = 'lblDrCom'; $lblDrCom.Text = (T 'Port COM :'); $lblDrCom.AutoSize = $true; $lblDrCom.UseMnemonic = $false
$txtDrCom = New-Object System.Windows.Forms.TextBox
$txtDrCom.Name = 'txtDrCom'; $txtDrCom.Width = 90; $txtDrCom.Text = $txtDev.Text
Set-Cue $txtDrCom (T 'auto')
$tip.SetToolTip($txtDrCom, (T 'Port COM du Greaseweazle. Vide = détection automatique.'))
$txtDrCom.Add_TextChanged({ if ([string]$txtDev.Text -cne [string]$this.Text) { $txtDev.Text = $this.Text } })
$txtDev.Add_TextChanged({ if ([string]$txtDrCom.Text -cne [string]$this.Text) { $txtDrCom.Text = $this.Text } })
$drvPage.Gw.Controls.AddRange(@($lblDrCom, $txtDrCom))
$drvPage.GwCom = $txtDrCom; $drvPage.GwComLbl = $lblDrCom
$drvPage.GwClean = $lnkDrClean; $drvPage.GwCmd = $lnkDrCmd
$tabDr.Add_Resize({ Update-DrvPageLayout })
# Page montree, ou lecteur du bandeau ou lecteur cible changes pendant qu elle l est : page a jour
$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabDr) { Show-DrvPage } })
$cmbDrive.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabDr) { Show-DrvPage } })
$cmbWTarget.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabDr) { Show-DrvPage } })
# Relecture finale : fin d une operation lancee de la page (calibration, test du Greaseweazle : zone des pages reactivee,
# verrou du lecteur leve) : courbes, calibration croisee et listes a jour
$tabs.Add_EnabledChanged({ if ($tabs.Enabled -and $tabs.SelectedTab -eq $tabDr) { Show-DrvPage } })
$cmbDrive.Add_EnabledChanged({ if ($tabs.SelectedTab -eq $tabDr) { Show-DrvPage } })

$tabSet = New-TabPage (T 'Paramètres'); $tabSet.Tag = 'Premiers-pas'
# 12.12 finale (lot E, maquette ui2-02 validee le 27/11/2026) : page definitive. Recherche et « Retablir les reglages par
# defaut » en haut, categories a gauche, reglages de la categorie a droite ; lignes et liaisons dans 148 (Initialize-SetRows,
# Show-SetRows, Update-SetLayout). Les cartes provisoires (jitter, delais) et le cadre de la fenetre de mesure (rc12)
# deviennent des lignes ; la liste de la fenetre de mesure garde son nom ($cmbSetMeasure)
$txtSetSearch = New-Object System.Windows.Forms.TextBox
$txtSetSearch.Name = 'txtSetSearch'; $txtSetSearch.Width = 318
Set-Cue $txtSetSearch (T 'Rechercher un réglage…')
$btnSetDefaults = New-Object System.Windows.Forms.Button
$btnSetDefaults.Name = 'btnSetDefaults'; $btnSetDefaults.Text = (T 'Rétablir les réglages par défaut'); $btnSetDefaults.Height = 32
$btnSetDefaults.Width = Get-DlgButtonWidth $btnSetDefaults.Text 'Refresh' 200
Set-Btn $btnSetDefaults 'Refresh' 'normal'
$btnSetDefaults.Add_Click({ Invoke-SettingsReset })
$lstSetCat = New-Object System.Windows.Forms.ListBox
$lstSetCat.Name = 'lstSetCat'; $lstSetCat.DrawMode = 'OwnerDrawFixed'; $lstSetCat.ItemHeight = 34; $lstSetCat.IntegralHeight = $false
$lstSetCat.BorderStyle = 'FixedSingle'
foreach ($cv in @((Get-SetCategories).Values)) { [void]$lstSetCat.Items.Add($cv) }
$lstSetCat.Add_DrawItem({
    param($s, $e)
    if ($e.Index -lt 0) { return }
    $sel = ((($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0) -and -not [string]$txtSetSearch.Text.Trim())
    $bg = $(if ($sel) { [System.Drawing.Color]::FromArgb(228, 237, 250) } else { [System.Drawing.Color]::White })
    $br = New-Object System.Drawing.SolidBrush($bg); $e.Graphics.FillRectangle($br, $e.Bounds); $br.Dispose()
    $fg = $(if ($sel) { $script:Theme.Accent2 } else { [System.Drawing.Color]::FromArgb(40, 46, 58) })
    $rc = New-Object System.Drawing.Rectangle(($e.Bounds.X + 12), $e.Bounds.Y, ($e.Bounds.Width - 16), $e.Bounds.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, [string]$s.Items[$e.Index], $s.Font, $rc, $fg, $bg, ([System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis))
})
$pnlSetRows = New-Object System.Windows.Forms.Panel
$pnlSetRows.Name = 'pnlSetRows'; $pnlSetRows.AutoScroll = $true; $pnlSetRows.BackColor = [System.Drawing.Color]::White
$pnlSetRows.Add_Paint({ $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(205, 212, 224)); $_.Graphics.DrawRectangle($pen, 0, 0, $this.ClientSize.Width - 1, $this.ClientSize.Height - 1); $pen.Dispose() })
$lblSetHead = New-Object System.Windows.Forms.Label
$lblSetHead.Name = 'lblSetHead'; $lblSetHead.AutoSize = $true; $lblSetHead.UseMnemonic = $false
$lblSetHead.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 12); $lblSetHead.ForeColor = $script:Theme.Accent2
$lblSetCount = New-Object System.Windows.Forms.Label
$lblSetCount.Name = 'lblSetCount'; $lblSetCount.AutoSize = $true; $lblSetCount.UseMnemonic = $false; $lblSetCount.ForeColor = $script:Theme.Muted
$lblSetNone = New-Object System.Windows.Forms.Label
$lblSetNone.Name = 'lblSetNone'; $lblSetNone.AutoSize = $true; $lblSetNone.UseMnemonic = $false; $lblSetNone.ForeColor = $script:Theme.Muted
$lblSetNone.Text = (T 'Aucun réglage ne correspond à la recherche.'); $lblSetNone.Visible = $false
$pnlSetRows.Controls.AddRange(@($lblSetHead, $lblSetCount, $lblSetNone))
# Lignes : reglage de la table (cle) ou miroir d un controle d onglet (valeur par defaut de Set-Defaults)
$rowsSet = @()
$rowsSet += New-SetRow 'gen' (T 'Mode expert') (T "Montre les pages techniques (délais du lecteur, commande libre) et les options avancées de l'onglet Écriture.") 'chk' $chkExpert
$rowsSet += New-SetRow 'gen' (T 'Afficher les durées dans le journal') (T 'Temps écoulé après chaque commande gw, durée des analyses et des enregistrements (« Chrono » des versions précédentes).') 'chk' $chkTime $false
$rowsSet += New-SetRow 'write' (T "Effacer la disquette avant d'écrire") (T "Les pistes sont effacées avant leur écriture ; en double densité, par le lecteur qui écrit, en une ou plusieurs fois, la dernière par un effacement haute fréquence.") 'chk' $chkWPreErase $true
$rowsSet += New-SetRow 'write' (T 'Effacer les pistes vides') (T "Les pistes que l'image laisse vides sont effacées sur la disquette au lieu d'être sautées : il ne reste rien de l'ancien contenu.") 'chk' $chkWEraseEmpty $true
$rowsSet += New-SetRow 'write' (T "Nouveaux essais d'une piste mal écrite") (T 'Nombre de fois où gw réécrit une piste dont la vérification échoue.') 'num' $numWRetries 10
$rowsSet += New-SetRow 'write' (T "Contrôler toutes les pistes après l'écriture") (T 'Après une écriture lente, la disquette est relue en entier ; les pistes faibles ou illisibles sont réécrites.') 'chk' $chkWPostCheck $true
$rowsSet += New-SetRow 'write' (T 'Passes de réécriture des pistes faibles') (T 'Au plus, après le contrôle ; 0 : contrôle seul, sans réécriture.') 'num' $numWRepair 3
$rowsSet += New-SetRow 'write' (T 'Préchauffer le lecteur avant une écriture lente') (T 'Le lecteur lit quelques minutes sans écrire avant la première écriture, pour écrire dans son état habituel.') 'chk' 'warmSlowWrite'
$rowsSet += New-SetRow 'write' (T 'Durée du préchauffage, en minutes') (T 'Au plus ; 0 : aucun préchauffage. Réduit ou sauté quand le lecteur vient de servir. Vaut aussi avant une calibration complète.') 'num' 'warmMinutes'
# 12.15 : passes de l effacement avant une ecriture soignee (reglage eraseHfreqPasses, 040 ; Get-WriteErasePasses, 150) ;
# une restauration n efface qu une fois ; 12.15 rc3 : premiere moitie simple a partir de 8 (PlainEraseMinPasses, 040)
$rowsSet += New-SetRow 'write' (T "Passes d'effacement avant une écriture soignée") (T "Écriture soignée d'une disquette double densité : effacements complets de ses pistes avant l'écriture de l'image, environ 40 s chacun. À partir de 8 passes, la première moitié (arrondie à l'inférieur) se fait en effacement simple, sans signal haute fréquence, et le reste en effacement haute fréquence ; en dessous, toutes en haute fréquence. Essayé sur une seule disquette et un seul couple de lecteurs : à nombre de passes égal, il restait moins de traces de l'ancien contenu. 1 : un seul, comme avant, sauf pour les pistes difficiles si le réglage suivant est coché. Sans effet sur l'écriture rapide, la restauration, la mesure de la disquette, les calibrations et les réécritures du contrôle.") 'num' 'eraseHfreqPasses'
# 12.15 rc3 : effacement renforce des pistes difficiles (reglage hardErase, HardErasePasses et HardRewriteMaxTracks, 040)
$rowsSet += New-SetRow 'write' (T 'Effacement renforcé des pistes difficiles') (T "Écriture soignée d'une disquette double densité, avec effacement avant l'écriture : les pistes dont la marge de lecture est la plus mince reçoivent en tout 8 effacements simples puis 8 effacements haute fréquence. Avant l'écriture : pistes très longues ou protégées contre la copie d'une image IPF, les autres gardant les passes réglées ci-dessus. Au contrôle : pistes à réécrire, quand une passe en compte 16 au plus. Chaque effacement ajouté dure quelques secondes ; au contrôle, ils ajoutent le plus souvent moins d'une minute par passe, deux minutes environ quand elle réécrit 16 pistes, non comptées dans la durée annoncée. Cette recette a été mesurée meilleure que celle à 8 passes sur des pistes ordinaires d'une disquette, avec un couple de lecteurs. Essayée aussi sur les pistes difficiles de quelques disquettes, relues par le lecteur cible : gain non démontré, aucun effet nuisible établi. Le lecteur qui écrit ne voit presque pas ce que ces passes enlèvent : Studio ne détecte pas un besoin d'effacement. Sans effet sur l'écriture rapide et la restauration.") 'chk' 'hardErase'
# 12.15 rc2 (A1, A5) : point de fin d ecriture d une copie de flux (reglage fluxSplice, 040 ; Invoke-FluxWritePrep, 140)
$rowsSet += New-SetRow 'write' (T "Placer la fin de l'écriture d'une copie de flux dans un espace vide") (T "Copie de flux SCP (restauration, ou image SCP de l'onglet Écriture) : quand l'index d'une piste tombe au milieu des données, la fin de l'écriture y laisserait un petit décalage. Studio place alors cette fin dans un espace vide de la piste, si la piste en a un de façon sûre, dans une copie de l'image ; l'original n'est pas modifié. Décoché : chaque piste est écrite d'un index à l'autre, comme avant.") 'chk' 'fluxSplice'
$rowsSet += New-SetRow 'write' (T "Corriger les zones écartées de l'attendu (lecteur cible)") (T "Écriture pour un lecteur cible : des cylindres voisins dont l'asymétrie relue s'écarte dans le même sens de l'attendu sont réécrits avec une précompensation corrigée.") 'chk' $chkWZones $true
# 12.13 : correction d une tete entiere d une ecriture pour un lecteur cible (reglage targetHeadFix, 040 ; Get-WriteHeadZones, 170)
$rowsSet += New-SetRow 'write' (T "Corriger une tête écartée de l'attendu (lecteur cible)") (T "Écriture pour un lecteur cible : quand le facteur de la disquette d'une tête n'a pas pu être mesuré, ou seulement par la marge, et que toute cette tête est relue écartée de l'attendu, ses pistes sont réécrites avec une précompensation corrigée, gardée seulement si la relecture se rapproche de l'attendu.") 'chk' 'targetHeadFix'
# 12.14 : precompensation adaptee a la longueur de chaque piste d une image IPF (reglage trackLenFix, 040 ; Get-TrackLenPlan, 142) ;
# 12.15 rc2 (lot C) : infobulle de la loi prolongee au-dela de la famille long track dans toute ecriture, gain et bornes
# mesures par regime (TrackLenExt*, 040)
$rowsSet += New-SetRow 'write' (T 'Adapter la précompensation à la longueur de chaque piste (images IPF)') (T "Image IPF : une piste qui n'a pas la longueur des autres pistes de l'image (piste de longueur standard d'une image à longues pistes, ou l'inverse) est écrite avec la précompensation de sa longueur, d'après les courbes de calibration des deux familles. Une piste d'une image standard qui dépasse la longueur des autres pistes de plus que l'écart de longueur entre les deux familles reçoit davantage, selon une progression mesurée sur le matériel (plus forte dans une écriture pour un lecteur cible que pour le lecteur qui écrit pour lui-même, qui ne la reçoit que si sa courbe long track demande peu de précompensation), dans la limite de la plus grande longueur essayée et d'une précompensation maximale : la plus forte retenue par les essais pour un lecteur cible, une borne de prudence non essayée pour le lecteur qui écrit pour lui-même. Case décochée : toutes les pistes reçoivent la précompensation de la famille de l'image.") 'chk' 'trackLenFix'
$rowsSet += New-SetRow 'write' (T "Ne pas faire vérifier l'écriture par gw") (T "Déconseillé : gw ne relit plus chaque piste après l'avoir écrite. Pour un essai seulement.") 'chk' $chkWNoVerify $false
$rowsSet += New-SetRow 'measure' (T 'Mesurer la disquette avant une écriture lente') (T "Une mesure règle la précompensation pour la disquette insérée avant de l'écrire.") 'chk' 'levelBeforeWrite'
$rowsSet += New-SetRow 'measure' (T 'Type de mesure') (T "Sur l'image à écrire : 40 cylindres de l'image écrits à trois niveaux, puis relus (environ 12 min). Au motif : mesure rapide ou complète de la disquette.") 'cmb' 'levelBeforeWriteMode'
$rowsSet += New-SetRow 'measure' (T 'Fenêtre de la mesure') (T "Fenêtre qui demande la marque de la disquette et s'il faut la mesurer avant d'écrire. Sans cette fenêtre, la marque est celle choisie dans la page « Écrire ».") 'cmb' 'measureAsk' $null @((T 'Demander à chaque fois'), (T 'Mesurer la disquette, sans demander'), (T 'Écrire sans mesure, sans demander'))
$rowsSet += New-SetRow 'measure' (T 'Mesures gardées sur cet ordinateur') (T "Relectures et fichier compagnon des dernières mesures sur l'image, gardés dans le dossier temporaire de l'application pour un examen ; 0 : aucune.") 'num' 'contentKeepMeasures'
$rowsSet += New-SetRow 'precomp' (T 'Profil de précompensation') (T "Auto : la cellule de l'image est mesurée et le profil correspondant appliqué. Manuel : la valeur saisie dans l'onglet Écriture n'est jamais modifiée.") 'cmb' 'precompProfile'
$rowsSet += New-SetRow 'precomp' (T 'Calibration du lecteur') (T "Test standard ou fin : calibration complète, faite une fois puis réutilisée. Test rapide : niveau et forme mesurés pour chaque disquette.") 'cmb' 'calMode'
# 12.15 rc3 : table par motif (reglage patternTable, 040, coche par defaut ; 143) et tables apprises, tous couples
$rowsSet += New-SetRow 'precomp' (T 'Table par motif pour le lecteur cible (images IPF, essai)') (T "1. Écrivez une image IPF en « Soignée » pour le lecteur cible, disquette mesurée sur l'image à écrire avant l'écriture.`n2. Choisissez le lecteur cible dans la page « Lecteurs » (« Lecteur qui écrit les disquettes ») et mesurez cette disquette dans « Qualité & alignement » : « Complet (0-79) », têtes 0+1.`n3. Cliquez sur « Apprendre » : les écritures suivantes d'une image IPF pour ce lecteur déplacent chaque transition selon ses voisines.`nUne table sert à un type d'image, standard ou long track : apprenez les deux avant de rendre le lecteur cible, qui n'est ensuite plus nécessaire. Sans table apprise, rien ne change. Un autre lecteur peut lire ces disquettes un peu moins bien. Essayé sur un seul couple de lecteurs.") 'chk' 'patternTable'
$rowsSet += New-SetRow 'precomp' (T 'Table apprise') (T "Lecteur qui écrit → lecteur cible. Le bouton agit sur la table du lecteur choisi dans la page « Lecteurs » (« Lecteur qui écrit les disquettes »), qu'il écrive ou soit la cible. Si ce lecteur n'en a pas, ou en a plusieurs sans qu'on puisse dire laquelle, il agit sur celles de lecteurs absents de la configuration ; sans elles, il est grisé. « Oublier… » retire la table ; « Reprendre… » la rétablit depuis sa copie de secours.") 'act' $null $null @((T 'Oublier…')) 'patTab'
$rowsSet += New-SetRow 'precomp' (T 'Préchauffer le lecteur avant une calibration complète') (T 'Lectures sans écriture des cylindres de test avant la première passe, pour stabiliser la température du lecteur.') 'chk' 'warmFullCalib'
$rowsSet += New-SetRow 'quality' (T 'Jitter maximal d''une piste saine, en ns') (T "Une piste est saine sous ce jitter, si ses erreurs, ses trous et sa stabilité le sont aussi. Plus il est strict, plus le contrôle après écriture réécrit de pistes.") 'num' 'jitterOk'
$rowsSet += New-SetRow 'quality' (T 'Jitter maximal d''une piste à surveiller, en ns') (T 'Au-delà, la piste est critique. Au moins 10 ns au-dessus du jitter d''une piste saine.') 'num' 'jitterWatch'
$rowsSet += New-SetRow 'quality' (T 'Juger les mesures pour le lecteur cible') (T "Onglet « Qualité & alignement » : quand le lecteur qui mesure a un lecteur cible, la mesure est jugée pour une lecture par celui-ci.") 'chk' 'alTargetJudge'
$rowsSet += New-SetRow 'quality' (T 'Pistes mesurées') (T "Onglet « Qualité & alignement » : rapide (contrôle en 30 s), standard (tri d'une collection) ou complet (état exhaustif, 2 à 3 min).") 'cmb' 'alignPreset'
$rowsSet += New-SetRow 'read' (T 'Tours lus par piste') (T 'Sauvegarde : tours de disque lus pour chaque piste ; 5 recommandés pour garder le flux (SCP).') 'num' $numRevs 5
$rowsSet += New-SetRow 'read' (T "Nouveaux essais d'une piste mal lue") (T 'Sauvegarde dans un format : relectures d''une piste dont des secteurs manquent.') 'num' $numRRetries 10
$rowsSet += New-SetRow 'read' (T 'Format de la restauration') (T "Format de la disquette d'origine : détection automatique (conseillée), copie exacte du flux ou format imposé.") 'cmb' 'restoreFormat'
# 12.15 rc2 (B4) : flux regularise d une restauration en copie de flux (reglage restoreRegular, 040 ; New-FluxWriteImage, 192)
$rowsSet += New-SetRow 'read' (T "Régulariser le flux d'une copie de flux") (T "Restauration par copie de flux : les intervalles de l'original sont ramenés à leur longueur exacte et la précompensation du lecteur qui écrit est appliquée par l'application, comme pour une image, dans une copie de l'original. Les pistes protégées, critiques ou hors norme, à zone instable, à zones de vitesse décalée ou non cherchées, à intervalles ambigus, non mesurées ou non formatées sont recopiées telles quelles ; le raccord d'écriture près de l'index n'est pas modifié. Jamais sur une disquette reconnue comme l'original. Décoché : flux recopié tel quel, comme avant. Essayé sur un seul original, avec un seul couple de lecteurs : les pistes régularisées, pistes au raccord d'écriture comprises, y ont été relues par le lecteur cible aussi bien ou mieux que celles de l'original. La copie n'a pas encore été essayée sur la machine d'origine.") 'chk' 'restoreRegular'
$rowsSet += New-SetRow 'read' (T 'Format de la comparaison') (T 'Format dans lequel la référence et la disquette sont décodées pour être comparées ; détection automatique par défaut.') 'cmb' 'compareFormat'
$rowsSet += New-SetRow 'read' (T 'Nouveaux essais d''une piste (comparaison)') (T 'Relectures d''une piste dont des secteurs manquent, pendant une comparaison.') 'num' $numCmpRetries 10
$rowsSet += New-SetRow 'lib' (T 'Liste de référence') (T 'Fichier DAT (TOSEC, No-Intro ou clrmamepro) qui reconnaît vos images et marque les originaux dans la Bibliothèque.') 'act' $null $null @((T 'Choisir…')) 'libDat'
$rowsSet += New-SetRow 'adv' (T 'Nettoyage des têtes : passes') (T 'Allers-retours de la disquette de nettoyage sur les pistes choisies.') 'num' 'cleanPasses'
$rowsSet += New-SetRow 'adv' (T 'Nettoyage des têtes : temps de contact par pas, en ms') (T 'Temps passé sur chaque piste à chaque passe.') 'num' 'cleanLinger'
$rowsSet += New-SetRow 'adv' (T 'Délais du lecteur') (T 'Délais que le Greaseweazle applique au lecteur. Réservé au mode expert : la page les montre.') 'act' $null $null @((T 'Ouvrir…')) 'delays'
Initialize-SetRows $rowsSet $pnlSetRows
$cmbSetMeasure = @($script:SetRows | Where-Object { $_.Src -is [string] -and [string]$_.Src -ceq 'measureAsk' })[0].Ctl
$cmbSetMeasure.Name = 'cmbSetMeasure'
$txtSetSearch.Add_TextChanged({ $lstSetCat.Invalidate(); Show-SetRows })
$lstSetCat.Add_SelectedIndexChanged({ if ([string]$txtSetSearch.Text) { $txtSetSearch.Text = '' } else { Show-SetRows } })
$lstSetCat.Add_MouseDown({ if ([string]$txtSetSearch.Text) { $txtSetSearch.Text = '' } })
$tabSet.Add_Resize({ Update-SetLayout })
# Page montree : lignes et liens « modifie » a jour (une valeur a pu changer dans un onglet) ; zone des pages reactivee
# apres une commande gw : etat actif des miroirs repris
$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabSet) { Show-SetRows } })
$tabs.Add_EnabledChanged({ if ($tabs.SelectedTab -eq $tabSet) { Update-SetMods } })
$tabSet.Controls.AddRange(@($txtSetSearch, $btnSetDefaults, $lstSetCat, $pnlSetRows))
$lstSetCat.SelectedIndex = 1

# Pages attachees : toutes en mode expert. 12.12 (interface, lot A) : sans le mode expert, seules les pages « Delais »
# et « Commande libre » manquent (les six taches de la page « Disquettes » sont pour tous) ; Show-Tab active le mode
# expert pour montrer l une d elles
# 12.12 rc9 : page « Ecrire » ($tabWr, 522) apres la Bibliotheque, pour tous
$tabWr.Tag = $tabW.Tag
# 12.14 : page « Assistant d alignement » ($tabAlign, 532), pour tous, dans la rubrique « Lecteurs »
$script:AllTabs = @($tabH, $tabRs, $tabL, $tabWr, $tabW, $tabR, $tabCv, $tabCmp, $tabAl, $tabT, $tabD, $tabC, $tabDk, $tabDr, $tabSet, $tabAlign)
$script:NoviceTabs = @($tabH, $tabRs, $tabL, $tabWr, $tabW, $tabR, $tabCv, $tabCmp, $tabAl, $tabT, $tabDk, $tabDr, $tabSet, $tabAlign)
# Rubriques du rail : pages de chacune, la premiere etant sa page d entree (Get-NavKey, Show-NavPage, 100)
$script:NavPages = [ordered]@{
    Home = @($tabH); Lib = @($tabL, $tabWr, $tabW); Disk = @($tabDk, $tabR, $tabRs, $tabAl, $tabCmp, $tabCv); Drives = @($tabDr, $tabT, $tabC, $tabAlign)
    Set = @($tabSet, $tabD)
}
$chkExpert.Add_CheckedChanged({ Update-TabSet })

# Textes indicatifs des champs vides et infobulles des champs qui n en avaient pas
Set-Cue $txtLibRoot   (T 'Dossier de vos images disque'); $tip.SetToolTip($txtLibRoot, (T 'Dossier qui contient vos images disque (bouton à droite pour le choisir)'))   # 12.11 : repere raccourci (429 px pour un champ de 240 px : il etait coupe), son texte complet passe en infobulle
Set-Cue $txtLibFilter (T 'Rechercher un jeu…')
Set-Cue $txtWFile     (T 'Image à écrire : ADF, IPF, SCP, HFE, IMG... (bouton à droite)')
Set-Cue $txtWTracks   (T 'vide = toutes les pistes')
Set-Cue $txtWFakeIdx  (T 'vide = lecteur normal')
Set-Cue $txtWDiskdefs (T 'vide = formats intégrés à gw')
Set-Cue $txtDev       (T 'auto')
Set-Cue $txtRFile     (T 'Fichier à créer : .scp pour archiver, .adf pour un émulateur')
Set-Cue $txtRTracks   (T 'vide = toutes')
Set-Cue $txtRDiskdefs (T 'vide = formats intégrés à gw')
Set-Cue $txtCvIn      (T 'Fichier à convertir')
Set-Cue $txtCvOut     (T 'Fichier à créer (son extension fixe le type)')
Set-Cue $txtCvTracks  (T 'vide = toutes')
Set-Cue $txtCmpRef    (T 'Image de référence : ADF, IPF, SCP...')
Set-Cue $txtEraseTracks (T 'vide = toutes les pistes')
$tip.SetToolTip($txtRFile, (T "Fichier où enregistrer la disquette lue.`n.scp : flux exact, pour archiver (protections comprises).`n.adf, .img, .st : secteurs décodés, pour un émulateur (un format est alors nécessaire)."))
$tip.SetToolTip($cmbRFmt, (T "Format de la disquette. (auto) : flux sans décodage.`nAvec un format, gw vérifie chaque secteur et relit les pistes incomplètes (Essais)."))
$tip.SetToolTip($numRRetries, (T 'Nombre de relectures d''une piste dont des secteurs manquent (avec un format seulement).'))
$tip.SetToolTip($txtRTracks, (T 'Pistes à lire, par exemple c=0-79:h=0-1. Vide : toutes les pistes du format.'))
$tip.SetToolTip($chkRRaw, (T "Enregistre le flux réel du disque ; avec un format, celui-ci sert alors au contrôle des secteurs et aux relectures.`nSans cette case, un .scp lu avec un format contient un flux reconstitué à partir des secteurs décodés.`nAvec des essais, les tours relus sont ajoutés après les premiers, mais la plupart des logiciels ne lisent que les premiers tours."))
$tip.SetToolTip($chkRRev, (T 'Face B d''une disquette flippy (5,25" retournée) : le flux est lu à l''envers.'))
$tip.SetToolTip($cmbRDensel, (T 'Force le signal de densité du lecteur (H = haute, L = basse). (non) : laissé au lecteur.'))
$tip.SetToolTip($txtRDiskdefs, (T 'Fichier de définitions de formats personnalisés. Vide : formats intégrés à gw.'))
$tip.SetToolTip($btnRead, (T 'Lit la disquette insérée et enregistre le fichier.'))
$tip.SetToolTip($btnWrite, (T 'Écrit l''image sur la disquette insérée avec les options de cet onglet. Tout le contenu de la disquette est remplacé.'))
# 12.12 (interface, lot A, rc6) : taille du controle d onglets avant que ses pages lui soient attachees. Il n a pas encore
# de parent (il rejoint son panneau hote plus bas) et vaudrait 200 x 100 : les instructions qui masquent ses en-tetes, puis
# Update-PageHost, lui font creer sa poignee et ramener chaque page a cette taille. Un controle ancre a gauche et a
# droite (ou en haut et en bas) y tombe a une taille nulle, puis reste trop grand de ce qui lui a manque quand la page
# retrouve sa place (rc4 et rc5 : champ « Racine » sur ses boutons, liste de la Bibliotheque sur le panneau de detail).
# Avec la taille de conception des pages et de la marge pour les en-tetes, aucune page ne passe sous cette taille
$tabs.Size = New-Object System.Drawing.Size(($script:PageW + 40), ($script:PageH + 120))
$tabs.TabPages.AddRange([System.Windows.Forms.TabPage[]]$script:AllTabs)   # tous attaches : Fit-ControlText les ajuste ; Update-TabSet apres la configuration
# 12.12 (interface, lot A) : les en-tetes des onglets ne sont plus affiches (onglets en boutons de hauteur nulle) : le rail
# de gauche mene aux rubriques, la bande de titre dit quelle page est affichee et ramene a la page d entree de sa rubrique
$tabs.Multiline = $false; $tabs.Appearance = 'FlatButtons'; $tabs.SizeMode = 'Fixed'; $tabs.ItemSize = New-Object System.Drawing.Size(0, 1)
# 12.13 : en-tetes masques hors du parcours de la touche Tab : le focus n y passe plus (il y restait invisible, et les
# fleches changeaient alors de page sans passer par le rail)
$tabs.TabStop = $false
$script:NavBack = [System.Drawing.Color]::FromArgb(243, 245, 249); $script:NavSel = [System.Drawing.Color]::FromArgb(226, 236, 250)
$pnlRail = New-Object System.Windows.Forms.Panel
$pnlRail.Name = 'pnlRail'; $pnlRail.Dock = 'Left'; $pnlRail.Width = 148; $pnlRail.BackColor = $script:NavBack
$flowRail = New-Object System.Windows.Forms.FlowLayoutPanel
$flowRail.Name = 'flowRail'; $flowRail.Dock = 'Fill'; $flowRail.FlowDirection = 'TopDown'; $flowRail.WrapContents = $false
$flowRail.Padding = New-Object System.Windows.Forms.Padding(0, 10, 0, 0); $flowRail.BackColor = $script:NavBack
$btnNavHome = New-NavButton 'Home' 'Home' (T 'Accueil')
$btnNavLib = New-NavButton 'Lib' 'Library' (T 'Bibliothèque'); $btnNavDisk = New-NavButton 'Disk' 'Save' (T 'Disquettes')
$btnNavDrives = New-NavButton 'Drives' 'Usb' (T 'Lecteurs'); $btnNavSet = New-NavButton 'Set' 'Setting' (T 'Paramètres')
$btnNavLog = New-NavButton 'Log' 'Page' (T 'Journal'); $btnNavLog.Dock = 'Bottom'
$tip.SetToolTip($btnNavLog, (T 'Affiche ou masque le journal.'))
$script:NavButtons = @($btnNavHome, $btnNavLib, $btnNavDisk, $btnNavDrives, $btnNavSet)
$flowRail.Controls.AddRange($script:NavButtons)
# 12.12 rc8 : entree « En cours… », montree pendant une operation quand une autre page est affichee : elle ramene a la
# page de l operation (Update-NavOp au minuteur, Show-NavPage 'Op'). Sans elle, quitter la page d ecriture pendant une
# ecriture ne laissait aucun moyen d y revenir
$btnNavOp = New-NavButton 'Op' 'Play' (T 'En cours…')
$btnNavOp.Visible = $false; $btnNavOp.Tag.Shown = $false
$btnNavOp.ForeColor = $script:Theme.Accent2; $btnNavOp.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 10); $btnNavOp.Image = New-GlyphBitmap 'Play' 20 $script:Theme.Accent
$tip.SetToolTip($btnNavOp, (T "Revient à la page de l'opération en cours (écriture, lecture, mesure, calibration)."))
$flowRail.Controls.Add($btnNavOp)
$pnlRail.Controls.Add($flowRail); $pnlRail.Controls.Add($btnNavLog)
$pnlRail.Add_Paint({ $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(214, 219, 228)); $_.Graphics.DrawLine($pen, ($this.Width - 1), 0, ($this.Width - 1), $this.Height); $pen.Dispose() })
$pnlPageBar = New-Object System.Windows.Forms.Panel
$pnlPageBar.Name = 'pnlPageBar'; $pnlPageBar.Dock = 'Top'; $pnlPageBar.Height = 34; $pnlPageBar.BackColor = $script:Theme.Page
$lnkPageBack = New-Object System.Windows.Forms.LinkLabel
$lnkPageBack.Name = 'lnkPageBack'; $lnkPageBack.Location = '12,8'; $lnkPageBack.AutoSize = $true; $lnkPageBack.Visible = $false; $lnkPageBack.UseMnemonic = $false
$lnkPageBack.LinkColor = $script:Theme.Accent; $lnkPageBack.ActiveLinkColor = $script:Theme.Accent2; $lnkPageBack.LinkBehavior = 'HoverUnderline'
$lnkPageBack.Add_LinkClicked({ Show-NavPage ([string]$this.Tag) -Entry })
$lblPageTitle = New-Object System.Windows.Forms.Label
$lblPageTitle.Name = 'lblPageTitle'; $lblPageTitle.Location = '12,6'; $lblPageTitle.AutoSize = $true; $lblPageTitle.UseMnemonic = $false
$lblPageTitle.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 11); $lblPageTitle.ForeColor = $script:Theme.Accent2
$pnlPageBar.Controls.AddRange(@($lnkPageBack, $lblPageTitle))
$pnlPageBar.Add_Paint({ $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(214, 219, 228)); $_.Graphics.DrawLine($pen, 0, ($this.Height - 1), $this.Width, ($this.Height - 1)); $pen.Dispose() })
# 12.12 (interface, lot A, rc5) : panneau hote des pages. Le controle d onglets n y est plus ancre : Update-PageHost (100)
# le fait deborder du panneau pour que ses en-tetes sortent de la zone visible, a chaque changement de taille
$pnlPages = New-Object System.Windows.Forms.Panel
$pnlPages.Name = 'pnlPages'; $pnlPages.Dock = 'Fill'; $pnlPages.BackColor = $script:Theme.Page
$tabs.Dock = 'None'; $pnlPages.Controls.Add($tabs)
$pnlPages.Add_Resize({ Update-PageHost })
# Ordre des ancrages : la bande de titre prend le haut du volet, les pages le reste ; le rail est ancre a la fenetre
# (plus bas), sur toute la hauteur entre le bandeau et la barre de boutons
$split.Panel1.Controls.Add($pnlPages); $split.Panel1.Controls.Add($pnlPageBar)
$tabs.Add_SelectedIndexChanged({ Update-NavRail; Update-PagesEnabled })   # 12.12 rc12 : zone des pages active selon la page (147)
$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab) { Sync-WrTabKeep } })   # etape 12r : reglages de l onglet Ecriture rendus en quittant la page « Ecrire » (147) ; avant la ligne suivante
$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabWr) { Update-WrPage } })   # 12.12 rc9 : page « Ecrire » a jour a son retour
# 12.8 (lot 2) : onglet Restauration : cadre « 2. Calibration du lecteur » a jour a l entree dans l onglet
$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabRs) { Update-RsCalib } })
# Onglet Ecriture defilant (fenetre basse) : il s ouvre en haut, sur l image. Selectionne par le code (bibliotheque),
# WinForms y place le focus sur un controle du bas et fait defiler jusqu a lui. Reprise une fois ce focus pose.
$tabs.Add_SelectedIndexChanged({
    if ($tabs.SelectedTab -ne $tabW -or -not $form.IsHandleCreated) { return }
    [void]$form.BeginInvoke([System.Action]{
        if ($tabs.SelectedTab -ne $tabW -or -not $tabW.VerticalScroll.Visible) { return }
        if ($tabW.ContainsFocus) { [void]$txtWFile.Focus() }
        $tabW.AutoScrollPosition = New-Object System.Drawing.Point(0, 0)
    })
})

# --- Barre de boutons + barre d'etat (hors du separateur : toujours visibles) ---
$flowButtons = New-Object System.Windows.Forms.FlowLayoutPanel
$flowButtons.Size = New-Object System.Drawing.Size(790, 44)
$flowButtons.BackColor = $script:Theme.Window; $flowButtons.Dock = 'Bottom'; $flowButtons.Padding = New-Object System.Windows.Forms.Padding(6,4,6,2); $flowButtons.WrapContents = $false

$btnStop = New-BarButton (T 'Arrêter') 105
$btnStop.Enabled = $false; $btnStop.Font = $bold
$btnStop.Add_Click({
    $script:Detect = $null
    # 12.8 (D20) : Get-AppBusy ; la mesure continue seule (quality) s arrete plus bas, sans « Interrompu ». $script:GwProc
    # seul : gw termine mais pas encore traite par le minuteur, chaine et operations arretees quand meme
    $busy = Get-AppBusy
    # 12.11 rc3 (R5) : nouvelle tentative de gw en attente (Test-GwPortRetry) abandonnee ; aucun gw ne finira pour remettre
    # la barre de boutons au repos : Set-Busy plus bas ; corrections de relecture : ni la barre d etat (« ... en cours ») :
    # Stop-Progress avec le code de la commande sans port, comme a la fin d un gw arrete
    $portWait = $script:GwPortRetry; $script:GwPortRetry = $null
    # 12.15 rc4 : surveillant des effacements (110) : gw peut finir plus tard que les 200 ms attendues plus bas : GwHangOff,
    # jusqu a sa fin constatee, interdit toute relance (effacement comme reprise de port)
    $script:GwHang = $null; $script:GwHangN = 0; $script:GwHangOff = [bool]$script:GwProc
    # 12.15 rc2 (D5) : relecture des pistes en erreur d une mesure unique en cours (Start-AlignReread, 190)
    $rrStop = [bool]($script:AlignReread -and $script:QualView.State -eq 'run' -and $script:QualView.Kind -eq 'measure')
    if ($script:GwProc -or ($busy -and $busy -ne 'quality')) {
        if ($script:GwProc -and -not $script:GwProc.HasExited) {
            try { $script:GwProc.Kill($true) } catch { try { $script:GwProc.Kill() } catch { } }
            # 12.15 rc2 (D8-d) : sortie de gw encore dans le tube lue maintenant (attente de 200 ms au plus), pour qu elle
            # precede les lignes de l interruption au lieu de les suivre (minuteur, 600). Lecture au mieux : seules les
            # lignes deja recues (taches de lecture terminees, Drain-GwReader) sont lues ici ; une fin de sortie plus
            # tardive suit encore la ligne de l interruption (affichage seulement, sans effet sur l ecriture)
            try { [void]$script:GwProc.WaitForExit(200) } catch { }
            try { Read-GwOutput $false } catch { }
        }
        $eraseStop = Get-WriteStopEraseText   # 12.15 rc2 (D8-c) : arret pendant l effacement qui precede l ecriture (170), file encore pleine
        $script:Chain.Clear(); $script:WriteQueue.Clear()
        # 12.8 (FIX-PISTES) : operation de la Bibliotheque arretee : l avis de fin dit comment la reprendre (Show-LibEndNotice)
        # Etape 12r : EraseStop, phrase de l arret pendant l effacement, rien d ecrit : avis de fin et ecran de fin (147)
        if ($script:OpOverride) { $script:OpOverride.Stopped = $true; $script:OpOverride.EraseStop = [string]$eraseStop }
        Stop-WriteWarmup       # prechauffage d une ecriture lente : chaine d ecriture mise de cote abandonnee, rien n est ecrit
        if ($script:Restore) { Stop-Restore (T 'interrompue par l''utilisateur') }
        if ($script:Rep) { Stop-WriteCheck -Erasing:([bool]$eraseStop) }
        if ($eraseStop) { Append-Log $eraseStop }
        if ($script:TargetWritePending) { Complete-TargetWriteMemory $false }   # 12.11 rc8 (R17) : ecriture pour un lecteur cible non gardee (172)
        # 12.11 rc4 (R5, partie 2) : StopBy 'user' : arret demande, cause reconnue par Set-CalibResume (270), qui garde les
        # passes faites d une calibration complete ou croisee pour la reprise
        if ($script:Cal) { $script:Cal.StopBy = 'user'; Stop-PrecompCalib }
        Append-Log (T '*** Interrompu par l''utilisateur ***')
        # 12.15 rc2 (D5) : arret pendant la relecture des pistes en erreur : verdict de la premiere lecture (Stop-AlignReread,
        # 190), resultat affiche au lieu d un resultat perime
        if ($rrStop) { try { Stop-AlignReread } catch { Append-Log ((T "ERREUR étape : {0}") -f "$($_.Exception.Message)") } }
        # 12.8 (lot 3a) : mesure de qualite interrompue : resultat affiche perime (le controle l est par Stop-WriteCheck)
        if ($script:QualView.State -eq 'run') { Set-QualityStale $(if ($script:QualView.Kind -eq 'check') { 'checkabort' } else { 'stop' }) }
    }
    if ($script:AlignLoop) { $script:AlignLoop = $false; $script:AlignNextAt = $null; Append-Log (T 'Mesure continue arrêtée.') }
    if ($portWait -and -not $script:GwProc) { Stop-Progress ([int]$portWait.Code); Set-Busy $false }
})

$btnLogToggle = New-BarButton (T 'Masquer journal') 140
$btnLogToggle.Add_Click({ Set-LogVisible ($split.Panel2Collapsed) })

$btnClear = New-BarButton (T 'Vider') 95
$btnClear.Add_Click({ $txtLog.Clear() })

$btnSaveLog = New-BarButton (T 'Exporter') 100
$btnSaveLog.Add_Click({
    $d = New-Object System.Windows.Forms.SaveFileDialog
    $d.Filter = (T 'Texte|*.txt'); $d.InitialDirectory = $script:AppDir
    $d.FileName = "gw-log-$(Get-Date -Format 'yyyyMMdd-HHmmss').txt"
    if ($d.ShowDialog() -eq 'OK') {
        try { Export-LogFile $d.FileName }   # 12.11 : en-tete (version, date, lecteur, lecteur cible) puis journal (110)
        catch { Append-Log ((T 'Journal non exporté dans {0} : {1}') -f "$($d.FileName)", "$($_.Exception.Message)") }
    }
})

$btnCfgSave = New-BarButton (T 'Enregistrer') 115
$btnCfgSave.Add_Click({
    if (Save-Config) { Append-Log ((T "Paramètres enregistrés : {0}") -f "$($script:ConfigFile)") }
    elseif ($script:CfgHold -and $script:CfgHold.Line -and -not $script:CfgHold.Kept) { Append-Log ([string]$script:CfgHold.Line) }   # 12.15 : configuration inaccessible : raison redite a chaque clic
})

$btnCfgReset = New-BarButton (T 'Réinitialiser') 120
$btnCfgReset.Add_Click({
    # 12.12 finale : meme geste que « Retablir les reglages par defaut » de la page « Parametres » (148)
    Invoke-SettingsReset
})

# Prechauffage en cours (ecriture lente ou calibration) : fin apres la lecture en cours, sans tuer gw. Visible pendant
# tout prechauffage (minuteur) ; Enregistrer et Reinitialiser, inactifs pendant une operation, lui cedent leur place
# (la barre ne passe pas a la ligne)
$btnWarmSkip = New-BarButton (T 'Passer le préchauffage') 175
$btnWarmSkip.Visible = $false
$btnWarmSkip.Add_Click({
    $w = if ($script:WriteWarm) { $script:WriteWarm } elseif ($script:Cal -and $script:Cal.Stage -eq 'warmup') { $script:Cal } else { $null }
    if (-not $w -or $w.WarmSkip) { return }
    $w.WarmSkip = $true; $btnWarmSkip.Enabled = $false
    Append-Log ((T "Préchauffage du lecteur {0} passé à votre demande après {1} : la lecture en cours se termine, puis l'opération continue.") -f "$($w.Drive)", (Format-CalDuration ([math]::Round(((Get-Date) - $w.WarmStart).TotalSeconds))))
    if ($script:WriteWarm) { Update-WriteWarmupProgress } else { Update-CalibProgress }
})

$flowButtons.Controls.AddRange(@($btnStop, $btnWarmSkip, $btnLogToggle, $btnClear, $btnSaveLog, $btnCfgSave, $btnCfgReset))

$status = New-Object System.Windows.Forms.StatusStrip
$status.SizingGrip = $false
$status.BackColor = [System.Drawing.Color]::FromArgb(222, 227, 235)
$status.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
$status.ImageScalingSize = New-Object System.Drawing.Size(18, 18)
$status.Padding = New-Object System.Windows.Forms.Padding(6, 0, 6, 0)
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel
$stOp.Spring = $true; $stOp.TextAlign = 'MiddleLeft'; $stOp.Text = (T 'Prêt.')
$stOp.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 9.75)
$stTrack = New-Object System.Windows.Forms.ToolStripStatusLabel
$stTrack.Text = ''; $stTrack.AutoSize = $true; $stTrack.ForeColor = $script:Theme.Accent2
$stTrack.Font = New-Object System.Drawing.Font('Consolas', 9.75, [System.Drawing.FontStyle]::Bold)
$stBar = New-Object System.Windows.Forms.ToolStripProgressBar
$stBar.Size = New-Object System.Drawing.Size(280, 18); $stBar.MarqueeAnimationSpeed = 30
[void]$status.Items.AddRange(@($stOp, $stTrack, $stBar))
# 12.11 : hauteur de la barre d etat independante de $stBar, masquee au repos (110, 300) : la barre de progression et ses
# marges depassent les libelles d un pixel, et la barre d etat raccourcie au repos deplacait tous les onglets d un pixel au
# debut et a la fin de chaque operation. Hauteur minimale = hauteur preferee mesuree ici, avec les vrais elements, avant
# tout masquage de la barre (hors fenetre, une barre masquee puis montree n est plus comptee) : celle que la barre visible
# donne pendant une operation. La taille reste automatique (tests/logic-barre-etat-hauteur.ps1).
$status.MinimumSize = New-Object System.Drawing.Size(0, $status.GetPreferredSize([System.Drawing.Size]::Empty).Height)
$stBar.Visible = $false

# --- Journal (panneau bas du separateur, repliable) ---
$txtLog = New-Object System.Windows.Forms.RichTextBox
$txtLog.Dock = 'Fill'; $txtLog.ReadOnly = $true; $txtLog.DetectUrls = $false; $txtLog.WordWrap = $false
$txtLog.Font = $monoBig; $txtLog.BorderStyle = 'None'
$txtLog.BackColor = [System.Drawing.Color]::FromArgb(24, 26, 31)
$txtLog.ForeColor = [System.Drawing.Color]::FromArgb(232, 234, 238)
$script:LogColors = @{
    cmd  = [System.Drawing.Color]::FromArgb(130, 190, 255)
    err  = [System.Drawing.Color]::FromArgb(255, 110, 95)
    warn = [System.Drawing.Color]::FromArgb(255, 200, 100)
    ok   = [System.Drawing.Color]::FromArgb(120, 230, 130)
    dim  = [System.Drawing.Color]::FromArgb(165, 170, 178)
    std  = [System.Drawing.Color]::FromArgb(232, 234, 238)
}
# 12.11 : journal borne (Limit-LogText, 110) : au-dela de LogMaxChars caracteres, le debut est retire pour n en garder que
# LogKeepChars, et une marque en premiere ligne le dit (LogCut : caracteres retires depuis le dernier « Vider », marque en place)
$script:LogMaxChars = 400000; $script:LogKeepChars = 250000; $script:LogCut = @{ N = 0; Mark = '' }
# 12.12 : lignes de l application gardees pour l export du journal tronque (Append-Log, Export-LogFile, 110) : les
# LogKeptMax dernieres, chacune avec la position de son debut dans le journal entier (LogPos : caracteres ajoutes depuis
# le dernier journal vide). 12.15 rc2 (D3) : 2 000 lignes (commandes gw et erreurs de gw gardees aussi) ; LogKeptLost :
# positions des lignes gardees puis oubliees au-dela de LogKeptMax (compte de l export)
$script:LogKept = New-Object System.Collections.Generic.List[object]; $script:LogKeptMax = 2000; $script:LogPos = [long]0
$script:LogKeptLost = New-Object System.Collections.Generic.List[long]
$split.Panel2.Controls.Add($txtLog)

# ============================== HABILLAGE (icones) =============================
$form.Icon = [System.Drawing.Icon]::FromHandle($script:LogoIcon.GetHicon())

# Onglets
$imgTabs = New-Object System.Windows.Forms.ImageList
$imgTabs.ColorDepth = [System.Windows.Forms.ColorDepth]::Depth32Bit
$imgTabs.ImageSize = New-Object System.Drawing.Size(16, 16)
foreach ($n in @('Home','History','Library','Save','Download','Switch','Copy','Diagnostic','Repair','Stopwatch','Cmd')) {
    $imgTabs.Images.Add($n, (New-GlyphBitmap $n 16 $script:Theme.Accent))
}
$tabs.ImageList = $imgTabs
$tabH.ImageKey = 'Home'; $tabRs.ImageKey = 'History'
$tabL.ImageKey = 'Library'; $tabW.ImageKey = 'Save'; $tabR.ImageKey = 'Download'; $tabCv.ImageKey = 'Switch'
$tabCmp.ImageKey = 'Copy'; $tabAl.ImageKey = 'Diagnostic'; $tabT.ImageKey = 'Repair'; $tabD.ImageKey = 'Stopwatch'; $tabC.ImageKey = 'Cmd'

# Arborescence de la bibliotheque
$imgTree = New-Object System.Windows.Forms.ImageList
$imgTree.ColorDepth = [System.Windows.Forms.ColorDepth]::Depth32Bit
$imgTree.ImageSize = New-Object System.Drawing.Size(16, 16)
$imgTree.Images.Add('blank', (New-Object System.Drawing.Bitmap(16, 16)))
$imgTree.Images.Add('dir',   (New-GlyphBitmap 'Folder'   16 $script:Theme.Folder))
$imgTree.Images.Add('zip',   (New-GlyphBitmap 'Package'  16 $script:Theme.Zip))
$imgTree.Images.Add('image', (New-GlyphBitmap 'Save'     16 $script:Theme.Accent))
$imgTree.Images.Add('doc',   (New-GlyphBitmap 'Document' 16 $script:Theme.Muted))
$imgTree.Images.Add('other', (New-GlyphBitmap 'Page'     16 ([System.Drawing.Color]::FromArgb(170, 175, 185))))
$treeLib.ImageList = $imgTree
$treeLib.ItemHeight = 20

# Boutons : actions principales en bleu, action destructive en rouge, parcours en icone seule
Set-Btn $btnLibRoot    'FolderOpen' -IconOnly
Set-Btn $btnLibRefresh 'Refresh'    -IconOnly
Set-Btn $btnLibDat     'Check'
Set-Btn $btnLibDatClear 'Delete'    -IconOnly
Set-Btn $btnLibFilter  'Search'     -IconOnly
Set-Btn $btnLibReindex 'Sync'
Set-Btn $btnLibFolder  'FolderOpen'
Set-Btn $btnLibFast    'Save' 'primary'
Set-Btn $btnLibSlow    'Save' 'primary'
Set-Btn $btnLibOpen    'OpenFile'   -IconOnly
Set-Btn $btnLibExplore 'FolderOpen' -IconOnly
Set-Btn $btnWFile      'FolderOpen' -IconOnly
Set-Btn $btnWDiskdefs  'FolderOpen' -IconOnly
Set-Btn $btnWrite      'Save' 'primary'
Set-Btn $btnWCalib     'Diagnostic'
Set-Btn $btnWCalReset  'Delete' 'danger'
Set-Btn $btnWCurve     'Diagnostic'
Set-Btn $btnRFile      'FolderOpen' -IconOnly
Set-Btn $btnRDiskdefs  'FolderOpen' -IconOnly
Set-Btn $btnRead       'Download' 'primary'
Set-Btn $btnCvIn       'FolderOpen' -IconOnly
Set-Btn $btnCvOut      'FolderOpen' -IconOnly
Set-Btn $btnConvert    'Switch' 'primary'
Set-Btn $btnCmpRef     'FolderOpen' -IconOnly
Set-Btn $btnCmpFromWrite 'Save'
Set-Btn $btnCompare    'Copy' 'primary'
Set-Btn $btnAlStart    'Diagnostic' 'primary'
Set-Btn $btnAlRef      'Pin'
Set-Btn $btnAlReset    'Refresh'
Set-Btn $btnAlPos0     'Pin'
Set-Btn $btnAlPlus     'Add'
Set-Btn $btnAlMinus    'Remove'
Set-Btn $btnInfo       'Info'
Set-Btn $btnRpm        'Stopwatch'
Set-Btn $btnBw         'Usb'
Set-Btn $btnReset      'Refresh'
Set-Btn $btnUpdate     'Download'
Set-Btn $btnSeek       'Play'
Set-Btn $btnErase      'Delete' 'danger'
Set-Btn $btnClean      'Repair'
Set-Btn $btnPin        'Pin'
# 12.8 (FIX5) : boutons des Outils a la largeur de leur texte (« Positionner », EFFACER, NETTOYER et « Appliquer » etaient
# coupes en francais) ; ils finissent chaque rangee : rien a decaler
foreach ($fitBtn in @($btnSeek, $btnErase, $btnClean, $btnPin)) { Set-BtnFitWidth $fitBtn }
Set-Btn $btnDelaysShow 'Stopwatch'
Set-Btn $btnDelaysSet  'Check'
Set-Btn $btnC          'Play' 'primary'
Set-Btn $btnHelp       'Info'
Set-Btn $btnHelpAct    'Info'
Set-Btn $btnStop       'Stop' -IconColor $script:Theme.Danger
Set-Btn $btnWarmSkip   'Play'
Set-Btn $btnLogToggle  'Page'
Set-Btn $btnClear      'Delete'
Set-Btn $btnSaveLog    'Save'
Set-Btn $btnCfgSave    'Setting'
Set-Btn $btnCfgReset   'Refresh'
$tip.SetToolTip($btnClear,   (T 'Effacer le contenu du journal.'))
$tip.SetToolTip($btnSaveLog, (T 'Exporter le journal dans un fichier texte.'))
$tip.SetToolTip($btnCfgSave, (T 'Enregistrer maintenant tous les paramètres de l''interface.'))
$tip.SetToolTip($btnCfgReset,(T 'Remettre les paramètres de l''interface à leurs valeurs par défaut.'))
$tip.SetToolTip($btnStop, (T 'Arrête la commande ou la séquence en cours.'))
$tip.SetToolTip($btnWarmSkip, (T "Termine le préchauffage du lecteur après la lecture en cours : l'écriture lente (ou la calibration) commence aussitôt."))
$tip.SetToolTip($btnLogToggle, (T 'Affiche ou masque le journal des commandes gw.'))

# Barre d'etat : pictogramme d'etat
$script:StIcons = @{
    idle = New-GlyphBitmap 'Info'  16 $script:Theme.Muted
    run  = New-GlyphBitmap 'Play'  16 $script:Theme.Accent
    ok   = New-GlyphBitmap 'Check' 16 $script:Theme.Ok
    err  = New-GlyphBitmap 'Error' 16 $script:Theme.Danger
}
$stOp.Image = $script:StIcons.idle

$form.Controls.Add($pnlRail)       # 12.12 (interface, lot A) : ajoute en premier : ancre apres le bandeau et les barres du bas, a gauche des pages
$form.Controls.Add($flowButtons)
$form.Controls.Add($status)
$form.Controls.Add($pnlTop)
$form.Controls.Add($split)
$split.BringToFront()
