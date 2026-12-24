# ============================== FONCTIONS : CALIBRATION : FENETRES =============

function Show-CalibReview($cal, [string[]]$issues, [bool]$toWrite, [bool]$offerFull = $false, [bool]$noFields = $false, [bool]$offerRedo = $false, $compare = $null, [bool]$warnKeep = $false, $lvl2 = $null) {
    # Calibration au resultat douteux (non convergee, limite de 0 ou CalHardNs, ecart aux mesures, forme qui ne colle pas en
    # mode rapide) : la courbe obtenue est montree et l utilisateur decide. Pas de validation automatique : la decision
    # demande de regarder la courbe. Renvoie 'keep' (conserver / ecrire), 'stop' (abandonner) ou 'full' (calibration
    # complete, mode rapide seulement). Fermeture de la fenetre : arreter avant une ecriture, conserver sinon. noFields :
    # calibration rapide de la carte Calibration de l Accueil dont le profil n est pas place dans les champs --precomp.
    # 12.8 (lot 1c, point 2) : warnKeep (calibration rapide avant une ecriture, Complete-LevelCalib : niveau non verifie et
    # forme non conforme) : « Ecrire l image » sans le style principal, avertissement lblRevWarn au-dessus des boutons.
    # 12.7 point 2 : offerRedo : bouton « Refaire sur une autre disquette » ('redo'). compare = @{ Mode = 'ab' | 'aonly' ;
    # Curves ; Zones ; Text ; Pick } : fenetre de comparaison des calibrations A et B ('keep' : courbe B, 'keepA' : courbe
    # A, 'stop' : aucune ; fermeture : 'keep') ou decision sur la courbe A seule apres une calibration B interrompue
    # ('keep' : courbe A, 'stop' : aucune ; fermeture : 'keep'). Courbes dessinees : copies de $compare.Curves.
    # Get-FamilyCurves renvoie deja un tableau protege (operateur virgule) : pas de @() autour, sinon tableau imbrique
    # 12.8 (lot 1c, § 7 et 10.1) : lvl2 = @{ WarnText ; Info ; BrandAsk ; Brand ; Brands } (Get-LevelReviewPlan) : texte de
    # l avertissement (forme non conforme ou forme adaptee avec reserve) ; fenetre « information » (courbe adaptee et
    # verifiee : en-tete propre, « Ecrire l image » principal) ; champ de marque cmbRevBrand (« Memoriser cette forme pour
    # la marque »), lu dans $script:CalReviewBrand a la fermeture. 12.8 (S3) : lvl2.OfferDisk, DiskMin : bouton
    # btnRevDisk, « Mesure complete de cette disquette » ('disk', W-M1) ; $cal.DiskOnly : textes de la mesure complete de
    # cette disquette (reference du lecteur inchangee). 12.10 (etape 2, relecture) : calibration croisee ($cal.Cross) : texte
    # « Conserver la courbe » propre au croise (courbe « source>cible » enregistree pour les ecritures destinees a la cible,
    # courbe propre de la source inchangee), les autres textes sont ceux d une calibration complete ordinaire
    if ($script:CurveForm -and -not $script:CurveForm.IsDisposed) { $script:CurveForm.Close() }   # elle dessine ces memes donnees
    if ($compare) { $script:CurveData = @($compare.Curves); $script:CurveLevel = @{}; $script:CurveZones = @($compare.Zones) }
    else {
        $script:CurveData = Get-FamilyCurves $cal.Family $cal.Slow
        if ($cal.Cross) { $script:CurveData = Get-DriveFamilyCurves (Get-CalibStoreDrive $cal) $cal.Family $cal.Slow }   # 12.10 : courbes croisees « source>cible »
        Set-CurveLevelData $script:CurveData
        $script:CurveZones = @()
    }
    $ab = [bool]($compare -and $compare.Mode -eq 'ab'); $aonly = [bool]($compare -and $compare.Mode -eq 'aonly')
    # 12.8 (lot 5, A4 R1 a R8) : fenetre de taille fixe (FixedDialog) au modele de frmClean : bandeau (pictogramme, titre et
    # texte lblRevText, Label de premier niveau), courbe de 420 px, reduite jusqu a 260 px pour tenir dans la zone de travail
    # (puis defilement, Set-DlgFit), boutons a la largeur de leur texte, sens de la fermeture ecrit sous les boutons
    # (lblRevClose, dans tous les modes), Echap par CancelButton (bouton equivalent a la fermeture), images liberees
    $CW = 964; $W = $CW - 32
    $gdi = New-Object System.Collections.Generic.List[object]
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Name = 'frmCalibReview'; $dlg.Text = (T 'Calibration precomp')
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.StartPosition = 'CenterParent'; $dlg.Icon = $form.Icon; $dlg.Font = $form.Font; $dlg.BackColor = [System.Drawing.Color]::White
    $lvl = ($cal.Mode -eq 'level')
    $infoWin = [bool]($lvl2 -and $lvl2.Info -and $lvl -and -not $compare)
    # 12.8 (FIX1C, constat 7) : « verifiee » seulement si le niveau de chaque tete adaptee a ete verifie (Verified) ; sinon
    # la reserve « niveau de la courbe adaptee non verifie » de la meme fenetre est rappelee
    # 12.10 (relecture de la RC) : lecteur cible choisi pour le lecteur calibre (Get-TargetDrive) : « Conserver la courbe »
    # dit que ses ecritures appliquent la courbe croisee, et non la courbe propre (avant : « appliquee aux prochaines
    # ecritures »)
    # 12.10 (relecture de la RC, fix1) : famille haute densite : ecritures haute densite en profil Auto refusees pour le
    # lecteur cible (Get-TargetWriteInfo, BlockKind 'hd'), et non « courbe croisee appliquee (refusees sans elle) »
    $tgtR = if ($cal.Cross -or $lvl) { '' } else { [string](Get-TargetDrive ([string]$cal.Drive)) }
    $head = if ($toWrite -and $lvl -and $infoWin -and $lvl2.Verified -ne $false) { (T "Écrire l'image : l'image est écrite avec la courbe adaptée à cette disquette, vérifiée par une écriture du motif.`nArrêter : l'image n'est pas écrite ; le niveau n'est pas conservé et les profils de la référence sont rétablis.") }
            elseif ($toWrite -and $lvl -and $infoWin) { (T "Écrire l'image : l'image est écrite avec la courbe adaptée à cette disquette ; son niveau a été décalé sans nouvelle écriture du motif (voir ci-dessus).`nArrêter : l'image n'est pas écrite ; le niveau n'est pas conservé et les profils de la référence sont rétablis.") }
            elseif ($toWrite -and $lvl) { (T "Écrire l'image : l'image est écrite avec le niveau mesuré.`nArrêter : l'image n'est pas écrite ; le niveau n'est pas conservé et les profils de la référence sont rétablis.") }
            elseif ($toWrite -and $cal.DiskOnly) { (T "Écrire l'image : l'image est écrite avec la courbe mesurée sur cette disquette.`nArrêter : l'image n'est pas écrite et cette mesure n'est pas conservée ; la référence du lecteur, inchangée, reste en place.") }
            elseif ($toWrite) { (T "Écrire l'image : la courbe est conservée et l'image est écrite avec elle.`nArrêter : l'image n'est pas écrite et cette calibration n'est pas conservée (la calibration précédente est rétablie).") }
            elseif ($lvl -and $noFields) { (T "Conserver le niveau : il est enregistré pour cette disquette et reste affiché dans la fenêtre Courbe ; les champs --precomp ne sont pas modifiés.`nAbandonner le niveau : il n'est pas enregistré.") }
            elseif ($lvl) { (T "Conserver le niveau : le profil décalé reste dans les champs --precomp, pour cette disquette seulement.`nAbandonner le niveau : les champs --precomp reprennent leurs valeurs d'avant la calibration rapide.") }
            elseif ($cal.Cross) { ((T "Conserver la courbe : elle est enregistrée pour les écritures du lecteur {0} destinées au lecteur {1} (courbe croisée « {0} → {1} »), sans modifier la courbe propre du lecteur {0}.`nAbandonner la courbe : la courbe croisée précédente, s'il y en avait une, est rétablie.") -f "$($cal.Cross.Src)", "$($cal.Cross.Tgt)") }
            elseif ($tgtR -and [string]$cal.Family -eq 'hd') { ((T "Conserver la courbe : elle est enregistrée comme courbe propre du lecteur {0}, appliquée à ses écritures haute densité sans lecteur cible ; avec le lecteur cible {1} choisi, ses écritures haute densité en profil Auto sont refusées (la calibration croisée n'existe qu'en double densité).`nAbandonner la courbe : la calibration précédente est rétablie.") -f "$($cal.Drive)", "$tgtR") }
            elseif ($tgtR) { ((T "Conserver la courbe : elle est enregistrée comme courbe propre du lecteur {0}, appliquée à ses écritures sans lecteur cible ; avec le lecteur cible {1} choisi, ses écritures appliquent la courbe croisée {0} → {1} (refusées sans elle).`nAbandonner la courbe : la calibration précédente est rétablie.") -f "$($cal.Drive)", "$tgtR") }
            elseif ($script:DriveReg.Count -gt 0 -and (Test-DriveRegistered ([string]$cal.Drive))) { ((T "Conserver la courbe : elle est enregistrée pour le lecteur {0} et appliquée à ses prochaines écritures.`nAbandonner la courbe : la calibration précédente est rétablie.") -f "$($cal.Drive)") }   # 12.11 (lot LN-b) : lecteur enregistre nomme
            else { (T "Conserver la courbe : elle est enregistrée et appliquée aux prochaines écritures.`nAbandonner la courbe : la calibration précédente est rétablie.") }
    if ($offerFull) { $head += "`n" + (T "Calibration complète : la courbe du lecteur est mesurée de nouveau en test fin, après un avertissement ; elle devient la nouvelle référence de forme.") }
    # 12.8 (S3, W-M1) : mesure complete de cette disquette proposee par la calibration rapide avant une ecriture lente
    # (Get-LevelReviewPlan, OfferDisk), a la place de « Calibration complete » ; reference du lecteur inchangee
    $offerDisk = [bool]($lvl2 -and $lvl2.OfferDisk -and $lvl -and $toWrite -and -not $compare)
    if ($offerDisk) { $head += "`n" + ((T "Mesure complète de cette disquette : la précompensation est mesurée sur tous ses cylindres (environ {0} min), après un avertissement, puis l'image est écrite ; la référence du lecteur n'est pas modifiée.") -f "$($lvl2.DiskMin)") }
    # 12.7 : ligne placee apres les autres (les fins de test n impriment que les premieres lignes, ou celles qui commencent
    # par Conserver, Abandonner ou Calibration complete)
    if ($offerRedo -and -not $compare) { $head += "`n" + $(if ($toWrite) { (T "Refaire sur une autre disquette : l'écriture est annulée ; cette courbe est mise de côté, la même calibration est refaite sur une autre disquette sacrifiée, puis vous choisissez la courbe. Relancez ensuite l'écriture depuis la Bibliothèque.") } else { (T "Refaire sur une autre disquette : cette courbe est mise de côté et la calibration précédente rétablie ; la même calibration est refaite sur une autre disquette sacrifiée, puis les deux courbes sont comparées et vous choisissez celle à conserver.") }) }
    $intro = if ($infoWin) { (T 'La calibration rapide a adapté la courbe à cette disquette :') } else { (T "La calibration ne donne pas un bon résultat :") }
    $txt = $intro + "`n" + ((@($issues) | ForEach-Object { "  - $_" }) -join "`n") + "`n`n" + $head
    if ($compare) { $txt = [string]$compare.Text }
    $warn = ($warnKeep -and $toWrite -and $lvl -and -not $compare)
    # Bandeau : information pour une comparaison ou une courbe adaptee, avertissement sinon (et sous lblRevWarn)
    $level = if ($warn) { 'warn' } elseif ($compare -or $infoWin) { 'info' } else { 'warn' }
    $heading = if ($ab) { (T 'Comparaison des calibrations A et B') } elseif ($aonly) { (T 'Calibration B interrompue : décision sur la courbe A') }
               elseif ($infoWin) { (T 'Courbe adaptée à cette disquette') } elseif ($toWrite) { (T "Résultat douteux : décidez avant l'écriture") } else { (T 'Résultat douteux : décidez de la suite') }
    $ban = New-DlgBanner $dlg 16 $W $heading $txt $level (New-DlgPicto $(if ($compare -or $infoWin) { 'curve' } else { 'warn' })) $gdi 'lblRevText'
    $tf = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    $pb = New-Object System.Windows.Forms.PictureBox
    $pb.BackColor = [System.Drawing.Color]::White
    $pb.Add_Paint({ Draw-PrecompCurve $_.Graphics $this.ClientSize })
    $bar = New-Object System.Windows.Forms.Panel
    $bar.Name = 'pnlRevButtons'; $bar.BackColor = $script:Theme.Page; $bar.Width = $CW
    # 12.8 (lot 1c, point 2) : avertissement au-dessus des boutons, boutons places dessous ($by), barre de 78 px au moins
    $by = 11
    if ($warn) {
        $lblWarn = New-Object System.Windows.Forms.Label
        $lblWarn.Name = 'lblRevWarn'; $lblWarn.AutoSize = $false; $lblWarn.UseMnemonic = $false; $lblWarn.Font = $bold; $lblWarn.ForeColor = $script:Theme.WarnInk
        $lblWarn.Text = if ($lvl2 -and $lvl2.WarnText) { [string]$lvl2.WarnText } else { (T "Attention : niveau non vérifié et forme non conforme. La courbe que « Écrire l'image » utiliserait n'a pas été vérifiée sur cette disquette ; vers le centre, elle peut s'écarter de son besoin de plusieurs dizaines de ns.") }
        $hW = [System.Windows.Forms.TextRenderer]::MeasureText($lblWarn.Text, $bold, (New-Object System.Drawing.Size(($CW - 32), 10000)), $tf).Height
        $lblWarn.Location = New-Object System.Drawing.Point(16, 8); $lblWarn.Size = New-Object System.Drawing.Size(($CW - 32), ($hW + 2))
        $bar.Controls.Add($lblWarn)
        $by = $lblWarn.Bottom + 8
    }
    # 12.8 (lot 1c, § 10.1) : fenetre « information » d une courbe adaptee et verifiee sur toutes les tetes : marque a
    # memoriser (champ libre, preremplie par la marque choisie, vide si la disquette s en ecarte), au-dessus des boutons
    $cmbBrand = $null
    if ($infoWin -and $lvl2.BrandAsk -and -not $warn) {
        $lblBrand = New-Object System.Windows.Forms.Label
        $lblBrand.Name = 'lblRevBrand'; $lblBrand.AutoSize = $true; $lblBrand.UseMnemonic = $false; $lblBrand.Text = (T 'Mémoriser cette forme pour la marque :')
        # 12.8 (FIX1C, constat 8) : police de la fenetre posee avant la mesure (la barre n est pas encore dans la fenetre :
        # sinon PreferredWidth est mesure dans la police par defaut et le libelle recouvre la liste)
        $lblBrand.Font = $dlg.Font
        $lblBrand.Location = New-Object System.Drawing.Point(16, 14)
        $bar.Controls.Add($lblBrand)
        $cmbBrand = New-Object System.Windows.Forms.ComboBox
        $cmbBrand.Name = 'cmbRevBrand'; $cmbBrand.DropDownStyle = 'DropDown'; $cmbBrand.Width = 300
        foreach ($bn in @($lvl2.Brands)) { if ($bn) { [void]$cmbBrand.Items.Add([string]$bn) } }
        $cmbBrand.Text = [string]$lvl2.Brand
        $cmbBrand.Location = New-Object System.Drawing.Point((16 + $lblBrand.PreferredWidth + 8), 10)
        $bar.Controls.Add($cmbBrand)
        if ($tip) { $tip.SetToolTip($cmbBrand, (T "Nom libre : marque, année ou lot. Une marque déjà mesurée sert de point de départ : sa forme et son niveau, mémorisés avec la référence actuelle du lecteur. La mesure reste faite sur la disquette insérée.")) }
        $by = 44
    }
    # Boutons (A4 R6) : a la largeur de leur texte, en bas a droite, espaces de 8 ; action principale avec glyphe ;
    # « Arreter » (avant une ecriture) en style danger
    $okGlyph = if ($toWrite -and -not $compare) { 'Save' } else { 'Check' }
    $stopDanger = ($toWrite -and -not $compare)
    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Name = 'btnRevKeep'
    $btnOk.Text = if ($ab) { (T 'Conserver la courbe B') } elseif ($aonly) { (T 'Conserver la courbe A') } elseif ($toWrite) { (T "Écrire l'image") } elseif ($lvl) { (T 'Conserver le niveau') } else { (T 'Conserver la courbe') }
    $btnOk.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnOk.Text $okGlyph 150), 34)
    $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $btnNo = New-Object System.Windows.Forms.Button
    $btnNo.Name = 'btnRevStop'
    $btnNo.Text = if ($ab) { (T 'Abandonner les deux') } elseif ($aonly) { (T 'Abandonner la courbe') } elseif ($toWrite) { (T 'Arrêter') } elseif ($lvl) { (T 'Abandonner le niveau') } else { (T 'Abandonner la courbe') }
    $btnNo.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnNo.Text $(if ($stopDanger) { 'Stop' } else { '' }) 110), 34)
    $btnNo.DialogResult = [System.Windows.Forms.DialogResult]::Abort
    # Comparaison : style principal pour la courbe conseillee seulement (aucune mise en avant sans courbe conseillee)
    # 12.8 (lot 1c, point 2) : avertissement : « Ecrire l image » sans le style principal
    Set-Btn $btnOk $okGlyph $(if (($ab -and $compare.Pick -ne 'B') -or $warn) { 'normal' } else { 'primary' })
    if ($stopDanger) { Set-Btn $btnNo 'Stop' 'danger' } else { Set-Btn $btnNo '' 'normal' }
    $btnNo.Location = New-Object System.Drawing.Point(($CW - 16 - $btnNo.Width), $by)
    $btnOk.Location = New-Object System.Drawing.Point(($btnNo.Left - 8 - $btnOk.Width), $by)
    $bar.Controls.AddRange(@($btnOk, $btnNo))
    if ($offerFull) {
        $btnFull = New-Object System.Windows.Forms.Button
        $btnFull.Name = 'btnRevFull'; $btnFull.Text = (T 'Calibration complète'); $btnFull.DialogResult = [System.Windows.Forms.DialogResult]::Retry
        $btnFull.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnFull.Text '' 150), 34)
        Set-Btn $btnFull '' 'normal'
        $btnFull.Location = New-Object System.Drawing.Point(($btnOk.Left - 8 - $btnFull.Width), $by)
        $bar.Controls.Add($btnFull)
    }
    # 12.8 (S3, W-M1) : « Mesure complete de cette disquette (environ N min) » ('disk'), a gauche de btnRevKeep
    if ($offerDisk) {
        $btnDisk = New-Object System.Windows.Forms.Button
        $btnDisk.Name = 'btnRevDisk'; $btnDisk.Text = ((T 'Mesure complète de cette disquette (environ {0} min)') -f "$($lvl2.DiskMin)"); $btnDisk.DialogResult = [System.Windows.Forms.DialogResult]::No
        $btnDisk.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnDisk.Text '' 150), 34)
        Set-Btn $btnDisk '' 'normal'
        $btnDisk.Location = New-Object System.Drawing.Point(($btnOk.Left - 8 - $btnDisk.Width), $by)
        $bar.Controls.Add($btnDisk)
    }
    # 12.7 point 2 : « Refaire sur une autre disquette » (reserve qui peut venir du support), a gauche de btnRevKeep ;
    # comparaison A / B : « Conserver la courbe A » a gauche de « Conserver la courbe B »
    if ($offerRedo -and -not $compare) {
        $btnRedo = New-Object System.Windows.Forms.Button
        $btnRedo.Name = 'btnRevRedo'; $btnRedo.Text = (T 'Refaire sur une autre disquette'); $btnRedo.DialogResult = [System.Windows.Forms.DialogResult]::Ignore
        $btnRedo.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnRedo.Text '' 150), 34)
        Set-Btn $btnRedo '' 'normal'
        $btnRedo.Location = New-Object System.Drawing.Point(($btnOk.Left - 8 - $btnRedo.Width), $by)
        $bar.Controls.Add($btnRedo)
    }
    if ($ab) {
        $btnKeepA = New-Object System.Windows.Forms.Button
        $btnKeepA.Name = 'btnRevKeepA'; $btnKeepA.Text = (T 'Conserver la courbe A'); $btnKeepA.DialogResult = [System.Windows.Forms.DialogResult]::Yes
        $btnKeepA.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnKeepA.Text 'Check' 150), 34)
        Set-Btn $btnKeepA 'Check' $(if ($compare.Pick -eq 'A') { 'primary' } else { 'normal' })
        $btnKeepA.Location = New-Object System.Drawing.Point(($btnOk.Left - 8 - $btnKeepA.Width), $by)
        $bar.Controls.Add($btnKeepA)
    }
    # Sens de la fermeture sous les boutons (A4 R8 ; arbitrage 3 de la 12.7 pour la comparaison : courbe B deja enregistree ;
    # decision sur A seule : courbe A retablie), dans tous les modes depuis la 12.8
    $lblClose = New-Object System.Windows.Forms.Label
    $lblClose.Name = 'lblRevClose'; $lblClose.AutoSize = $false; $lblClose.UseMnemonic = $false; $lblClose.ForeColor = $script:Theme.Muted
    $lblClose.Text = if ($ab) { (T 'Fermer la fenêtre conserve la courbe B, déjà enregistrée.') } elseif ($aonly) { (T 'Fermer la fenêtre conserve la courbe A, qui est rétablie et enregistrée.') }
                     elseif ($toWrite) { (T 'Fermer la fenêtre ou Échap équivaut à « Arrêter ».') } elseif ($lvl) { (T 'Fermer la fenêtre ou Échap conserve le niveau, comme « Conserver le niveau ».') }
                     else { (T 'Fermer la fenêtre ou Échap conserve la courbe, comme « Conserver la courbe ».') }
    $lblClose.TextAlign = 'MiddleRight'
    $lblClose.Location = New-Object System.Drawing.Point(16, ($by + 34 + 6)); $lblClose.Size = New-Object System.Drawing.Size(($CW - 32), 20)
    $bar.Controls.Add($lblClose)
    $bar.Height = $lblClose.Bottom + 8
    # Hauteurs : courbe de 420 px, reduite jusqu a 260 px si la fenetre depasse la zone de travail, puis defilement
    $wa = [System.Windows.Forms.Screen]::FromControl($form).WorkingArea
    $top = $ban.Bottom + 10; $hc = 420
    $dlg.ClientSize = New-Object System.Drawing.Size($CW, ($top + $hc + 8 + $bar.Height))
    if ($dlg.Height -gt $wa.Height) { $hc = [math]::Max(260, $hc - ($dlg.Height - $wa.Height)) }
    $pb.Location = New-Object System.Drawing.Point(16, $top); $pb.Size = New-Object System.Drawing.Size($W, $hc)
    $bar.Location = New-Object System.Drawing.Point(0, ($pb.Bottom + 8))
    $dlg.ClientSize = New-Object System.Drawing.Size($CW, $bar.Bottom)
    $dlg.Controls.Add($pb); $dlg.Controls.Add($bar)
    [void](Set-DlgFit $dlg $wa)
    # Echap : bouton equivalent a la fermeture (Arreter avant une ecriture, sinon Conserver) ; pas d AcceptButton. Focus sur
    # le champ de marque, sinon sur ce bouton : Entree ne lance pas l ecriture
    $cancelBtn = if ($stopDanger) { $btnNo } else { $btnOk }
    $dlg.CancelButton = $cancelBtn
    $dlg.ActiveControl = if ($cmbBrand) { $cmbBrand } else { $cancelBtn }
    $dlg.Add_Shown({ $this.Activate(); try { [System.Media.SystemSounds]::Exclamation.Play() } catch { } })
    # 12.7 : zone de progression de l Accueil gardee pendant la decision (Update-HomeProgress, mode 'hold')
    $script:HomeProgHold = $true
    try { $dr = $dlg.ShowDialog($form); if ($cmbBrand) { $script:CalReviewBrand = [string]$cmbBrand.Text } } finally { Clear-DlgGdi $dlg $gdi; $script:HomeProgHold = $false; $script:CurveZones = @() }
    if ($dr -eq [System.Windows.Forms.DialogResult]::OK) { return 'keep' }
    if ($dr -eq [System.Windows.Forms.DialogResult]::Retry) { return 'full' }
    if ($dr -eq [System.Windows.Forms.DialogResult]::Ignore) { return 'redo' }
    if ($dr -eq [System.Windows.Forms.DialogResult]::Yes) { return 'keepA' }
    if ($dr -eq [System.Windows.Forms.DialogResult]::No -and $offerDisk) { return 'disk' }
    if ($dr -eq [System.Windows.Forms.DialogResult]::Abort) { return 'stop' }
    if ($compare) { return 'keep' }
    return $(if ($toWrite) { 'stop' } else { 'keep' })
}

function Get-CalibSnapshot([string[]]$keys) {
    # Etat des courbes et profils (retabli par Restore-CalibState) : courbes des cles donnees, niveaux, profil, champs --precomp
    # 12.10 : cles de magasin « lecteur|cle » (fin de calibration : lecteur de la calibration) ou cles de courbe (lecteur du
    # bandeau) ; courbes du magasin rangees par cle de courbe, lecteur garde (Drive) pour Set-DriveCurve au retablissement
    $s = @{ Std = $script:PrecompStd; Long = $script:PrecompLong; Curves = @{}; Drive = [string]$cmbDrive.Text; Levels = $script:LevelShifts.Clone()
            Prof = $cmbWProfile.SelectedIndex; On = $chkWPrecomp.Checked; P0 = $txtWPrecomp.Text; P1 = $txtWPrecomp1.Text; Lbl = (Get-WProfileText)
            Owner = (Get-PrecompFieldsOwnerCopy) }   # 12.15 rc2 (C3) : couple de lecteurs des champs, retabli avec eux
    foreach ($k in @($keys)) { $p = Split-DriveCurveKey $k; $s.Drive = [string]$p.Drive; $s.Curves[$p.Key] = Get-DriveCurve $p.Drive $p.Key }
    return $s
}

function Restore-CalibState($prev) {
    # Retablit les courbes et profils d avant une calibration refusee par l utilisateur
    # 12.10 : courbes retablies dans le magasin du lecteur de la copie (Drive, sinon lecteur du bandeau), vue mise a jour
    $pd = if ($prev.Drive) { [string]$prev.Drive } else { [string]$cmbDrive.Text }
    # Profils de famille : ceux de la vue du lecteur du bandeau ; une copie d un autre lecteur (lecteur change dans le bandeau
    # pendant la calibration) ne les touche pas, Sync-PrecompCurves les tire de ses courbes au retour sur ce lecteur
    if ($pd -eq [string]$cmbDrive.Text) { $script:PrecompStd = $prev.Std; $script:PrecompLong = $prev.Long }
    foreach ($k in @($prev.Curves.Keys)) { Set-DriveCurve $pd $k $prev.Curves[$k] }
    if ($prev.Levels) { $script:LevelShifts = $prev.Levels }      # niveaux mesures avec la reference retablie
    if ($script:CurveForm -and -not $script:CurveForm.IsDisposed) { $script:CurveForm.Close() }
    # Choix du profil et champs --precomp d avant la calibration (profil Manuel compris)
    if ($null -ne $prev.Prof -and $cmbWProfile.SelectedIndex -ne $prev.Prof) { $cmbWProfile.SelectedIndex = $prev.Prof }
    Update-PrecompForImage $txtWFile.Text
    # 12.8 (FIX-PISTES-2) : Lbl $null quand le libelle portait l avis de la Bibliotheque (Get-WProfileText) : texte du
    # profil pose par Update-PrecompForImage
    if ($null -ne $prev.P0) { $chkWPrecomp.Checked = $prev.On; $txtWPrecomp.Text = $prev.P0; $txtWPrecomp1.Text = $prev.P1; if ($null -ne $prev.Lbl) { $lblWProfileInfo.Text = $prev.Lbl }; Restore-PrecompFieldsOwner $prev.Owner }   # 12.15 rc2 (C3)
    if (-not $script:Restore) { [void](Save-Config) }
}

function Show-TimedConfirm([string]$name, [string]$title, [string]$text, [string]$okText, [string]$okGlyph, [string]$countFmt, [string]$checkLabel, [string]$stopOn, [string]$stopOff, [int]$Seconds = 0, [switch]$NeedCheck, $Combo = $null, [string]$Heading = '', [string]$Level = 'warn', [string]$Picto = 'warn') {
    # Fenetre d avertissement a compte a rebours : $okText / Annuler ; sans reponse, validation automatique au bout de
    # $Seconds, seulement si l appelant passe un delai (> 0 : Get-CalibConfirmSeconds, ecriture sans surveillance ; 0 par
    # defaut : aucun delai, 12.9 S1), pour qu une sequence sans surveillance ne reste pas bloquee.
    # $countFmt : ligne du decompte ({0} = secondes). $checkLabel : case facultative ; la cocher ou la decocher arrete le
    # decompte (l utilisateur est present), la ligne affiche alors $stopOn ou $stopOff. Renvoie @{ Ok ; Checked ; Auto }.
    # 12.7 : Seconds : delai propre a cette fenetre (12.9 : 0 par defaut, aucun ; > 0 : delai) ; NeedCheck : $okText inactif tant
    # que la case n est pas cochee (calibration B : la disquette inseree doit etre une autre disquette sacrifiee)
    # 12.8 (lot 5, A4 R1 a R8, modele frmClean) : bandeau ($Heading, niveau $Level, pictogramme $Picto de New-DlgPicto) qui
    # porte le texte (Label de premier niveau lblCalText), case en gras, aucun AcceptButton (focus sur la case, sinon sur
    # Annuler : Entree ne lance rien), bouton principal grise par Set-PrimaryEnabled, ligne du decompte absente sans texte
    # (frmReinsert, D7), images liberees (Clear-DlgGdi), ajustement aux petits ecrans (Set-DlgFit). Largeur de 680 px : texte
    # de l avertissement de calibration le plus long sous 720 px de haut
    $W = 680
    $gdi = New-Object System.Collections.Generic.List[object]
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Name = $name; $dlg.Text = $title
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.StartPosition = 'CenterParent'; $dlg.Icon = $form.Icon; $dlg.Font = $form.Font; $dlg.BackColor = [System.Drawing.Color]::White
    $ban = New-DlgBanner $dlg 16 $W $Heading $text $Level (New-DlgPicto $Picto) $gdi 'lblCalText'
    $tf = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    $y = $ban.Bottom + 14
    $chk = $null
    if ($checkLabel) {
        $chk = New-Object System.Windows.Forms.CheckBox
        $chk.Name = 'chkCalSwap'; $chk.Text = $checkLabel; $chk.AutoSize = $false; $chk.UseMnemonic = $false; $chk.Font = $bold
        $chk.CheckAlign = 'TopLeft'; $chk.TextAlign = 'TopLeft'
        $hc = [System.Windows.Forms.TextRenderer]::MeasureText($checkLabel, $bold, (New-Object System.Drawing.Size(($W - 24), 10000)), $tf).Height
        $chk.Size = New-Object System.Drawing.Size($W, [math]::Max(24, ($hc + 6))); $chk.Location = New-Object System.Drawing.Point(16, $y)
        $y = $chk.Bottom + 8
    }
    # 12.8 (lot 1c, § 10.1) : liste modifiable facultative ($Combo = @{ Label ; Items ; Text ; Tip }) : marque de la
    # disquette inseree (cmbCalBrand) ; saisir ou choisir arrete le compte a rebours, comme la case
    $cmb = $null; $lblCmb = $null
    if ($Combo) {
        $lblCmb = New-Object System.Windows.Forms.Label
        $lblCmb.Name = 'lblCalBrand'; $lblCmb.AutoSize = $true; $lblCmb.UseMnemonic = $false; $lblCmb.Text = [string]$Combo.Label
        # 12.8 (FIX1C, constat 8) : police de la fenetre posee avant la mesure de PreferredWidth (libelle ajoute plus tard)
        $lblCmb.Font = $dlg.Font
        $lblCmb.Location = New-Object System.Drawing.Point(16, ($y + 4))
        $cmb = New-Object System.Windows.Forms.ComboBox
        $cmb.Name = 'cmbCalBrand'; $cmb.DropDownStyle = 'DropDown'
        foreach ($it in @($Combo.Items)) { if ($it) { [void]$cmb.Items.Add([string]$it) } }
        $cmb.Text = [string]$Combo.Text
        $lx = 16 + $lblCmb.PreferredWidth + 8
        $cmb.Location = New-Object System.Drawing.Point($lx, $y); $cmb.Width = [math]::Max(160, 16 + $W - $lx)
        if ($Combo.Tip -and $tip) { $tip.SetToolTip($cmb, [string]$Combo.Tip) }
        $y = $cmb.Bottom + 10
    }
    # Ligne du decompte : hauteur du plus long de ses textes ; aucune ligne quand la fenetre n en a pas (frmReinsert)
    $lblCount = New-Object System.Windows.Forms.Label
    $lblCount.Name = 'lblCalCount'; $lblCount.AutoSize = $false; $lblCount.Font = $bold
    $lblCount.Location = New-Object System.Drawing.Point(16, $y); $lblCount.ForeColor = $script:Theme.WarnInk
    $hCount = 0
    foreach ($s in @(($countFmt -f '999'), $stopOn, $stopOff)) {
        if (-not $s) { continue }
        $lblCount.Text = $s
        $hCount = [math]::Max([math]::Max(22, $hCount), $lblCount.GetPreferredSize((New-Object System.Drawing.Size($W, 0))).Height)
    }
    $lblCount.Text = ''
    $lblCount.Size = New-Object System.Drawing.Size($W, $hCount)
    $y = if ($hCount -gt 0) { $lblCount.Bottom + 10 } else { $y + 4 }
    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Name = 'btnCalOk'; $btnOk.Text = $okText; $btnOk.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $okText $okGlyph 170), 34)
    $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $btnNo = New-Object System.Windows.Forms.Button
    $btnNo.Name = 'btnCalCancel'; $btnNo.Text = (T 'Annuler'); $btnNo.Size = New-Object System.Drawing.Size(110, 34)
    $btnNo.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    # Bouton principal : bleu et actif, sauf case obligatoire non cochee (style normal grise, Set-PrimaryEnabled)
    Set-PrimaryEnabled $btnOk (-not ($NeedCheck -and $chk)) $okGlyph; Set-Btn $btnNo '' 'normal'
    $btnNo.Location = New-Object System.Drawing.Point((16 + $W - $btnNo.Width), $y)
    $btnOk.Location = New-Object System.Drawing.Point(($btnNo.Left - 8 - $btnOk.Width), $y)
    $dlg.ClientSize = New-Object System.Drawing.Size(($W + 32), ($y + $btnOk.Height + 16))
    $dlg.CancelButton = $btnNo                        # pas d AcceptButton : Entree ne lance ni la calibration ni l ecriture
    $dlg.Controls.AddRange(@($lblCount, $btnOk, $btnNo))
    if ($chk) { $dlg.Controls.Add($chk) }
    if ($cmb) { $dlg.Controls.Add($lblCmb); $dlg.Controls.Add($cmb) }
    $dlg.ActiveControl = if ($chk) { $chk } else { $btnNo }
    [void](Set-DlgFit $dlg ([System.Windows.Forms.Screen]::FromControl($form).WorkingArea))
    $sec = [math]::Max(0, $Seconds)
    $script:CalConfirm = @{ Left = $sec; Auto = $false; Dlg = $dlg; Count = $lblCount; Tmr = $null; Fmt = $countFmt; StopOn = $stopOn; StopOff = $stopOff }
    if ($NeedCheck -and $chk) {
        $script:CalConfirm.OkBtn = $btnOk; $script:CalConfirm.Glyph = $okGlyph
        $chk.Add_CheckedChanged({ $c = $script:CalConfirm; if ($c -and $c.OkBtn) { Set-PrimaryEnabled $c.OkBtn $this.Checked $c.Glyph } })
    }
    if ($NeedCheck -and $sec -le 0 -and $stopOff) { $lblCount.Text = $stopOff }
    $tmr = $null
    if ($sec -gt 0) {
        $lblCount.Text = ($countFmt -f "$sec")
        $tmr = New-Object System.Windows.Forms.Timer
        $tmr.Interval = 1000
        $script:CalConfirm.Tmr = $tmr
        $tmr.Add_Tick({
            $c = $script:CalConfirm
            if (-not $c) { return }
            $c.Left--
            if ($c.Left -le 0) { $c.Auto = $true; $c.Dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK; return }
            $c.Count.Text = ($c.Fmt -f "$($c.Left)")
        })
    }
    if ($chk -and $tmr) {
        $chk.Add_CheckedChanged({
            $c = $script:CalConfirm
            if (-not $c) { return }
            if ($c.Tmr) { $c.Tmr.Stop() }
            $c.Count.Text = if ($this.Checked) { $c.StopOn } else { $c.StopOff }
        })
    }
    if ($cmb -and $tmr) {
        # Gestionnaires poses apres le texte initial : seule une saisie ou un choix de l utilisateur arrete le decompte
        $script:CalConfirm.Chk = $chk
        $stopCmb = {
            $c = $script:CalConfirm
            if (-not $c -or -not $c.Tmr -or -not $c.Tmr.Enabled) { return }
            $c.Tmr.Stop()
            $c.Count.Text = if ($c.Chk -and $c.Chk.Checked) { $c.StopOn } else { $c.StopOff }
        }
        $cmb.Add_TextUpdate($stopCmb); $cmb.Add_SelectionChangeCommitted($stopCmb)
    }
    $dlg.Add_Shown({ $this.Activate(); try { [System.Media.SystemSounds]::Exclamation.Play() } catch { } })
    if ($tmr) { $tmr.Start() }
    try { $dr = $dlg.ShowDialog($form) }
    finally { if ($tmr) { $tmr.Stop(); $tmr.Dispose() } }
    $res = @{ Ok = ($dr -eq [System.Windows.Forms.DialogResult]::OK); Checked = [bool]($chk -and $chk.Checked); Auto = [bool]$script:CalConfirm.Auto; ComboText = $(if ($cmb) { [string]$cmb.Text } else { $null }) }
    $script:CalConfirm = $null
    Clear-DlgGdi $dlg $gdi
    return $res
}

function Get-CalibConfirmSeconds([string]$afterCalib, [bool]$unattended) {
    # 12.9 (S1) : delai de l avertissement de calibration (Show-CalibConfirm). CalibConfirmSeconds seulement pour la
    # calibration de la disquette a ecrire ($afterCalib 'write') d une ecriture sans surveillance (case chkWUnattended) ;
    # 0 sinon : une calibration seule (bouton « Calibrer », carte « Calibrer le lecteur » de l Accueil) n est jamais validee
    # seule, la disquette inseree est peut-etre un original
    if ($afterCalib -eq 'write' -and $unattended) { return [int]$script:CalibConfirmSeconds }
    return 0
}

function Show-CalibConfirm([string]$text, [string]$swapLabel, $brand = $null, [int]$Seconds = 0) {
    # Avertissement avant une calibration : la disquette inseree recoit le motif de test a chaque passe, ce qui use le
    # support. $swapLabel : case « disquette sacrifiee » (la disquette a ecrire est redemandee apres la calibration),
    # absente pour une calibration seule. 12.8 (lot 1c) : $brand = @{ Label ; Items ; Text ; Tip } : champ de la marque
    # de la disquette (calibration rapide). Renvoie @{ Ok ; Swap ; Auto ; Brand }.
    # 12.9 (S1) : $Seconds (Get-CalibConfirmSeconds) : 0 par defaut, sans decompte ni ligne de decompte (comme frmReinsert) ;
    # validation automatique seulement avec un delai
    $cf = ''; $sOn = ''; $sOff = ''
    if ($Seconds -gt 0) {
        $cf = (T "Sans réponse, la calibration démarre automatiquement dans {0} s.")
        $sOn = (T "Compte à rebours arrêté : insérez la disquette sacrifiée, puis cliquez sur « Lancer la calibration ».")
        $sOff = (T "Compte à rebours arrêté : cliquez sur « Lancer la calibration » pour calibrer avec la disquette insérée.")
    }
    $r = Show-TimedConfirm 'frmCalibConfirm' (T 'Calibration precomp') $text (T 'Lancer la calibration') 'Diagnostic' $cf $swapLabel $sOn $sOff -Seconds ([math]::Max(0, $Seconds)) -Combo $brand -Heading (T 'Calibration : la disquette insérée reçoit le motif de test') -Level 'warn' -Picto 'warn'
    return @{ Ok = $r.Ok; Swap = $r.Checked; Auto = $r.Auto; Brand = $r.ComboText }
}

function Start-UnattendedWrite([switch]$Restore, [switch]$Running) {
    # 12.9 (S1) : debut d une sequence d ecriture (bouton ECRIRE de l onglet Ecriture, boutons d ecriture de la
    # Bibliotheque, restauration) : case « Sans surveillance » cochee : ligne de journal et sequence suivie, la case est
    # decochee a sa fin (Update-CalibUnattended). Sans la case : rien.
    # Revue de la phase B (mineur 4) : ecriture que son point d entree va refuser (commande gw en cours ; -Restore :
    # toute operation, Get-AppBusy, comme Start-Restore) : ni ligne ni sequence suivie, la case reste cochee.
    # Mineur 3 : -Running, case cochee pendant une operation (520) : sequence en cours suivie, sans ce test
    if (-not $script:CalibUnattended) { return }
    if (-not $Running) {
        if ($script:GwProc -and -not $script:GwProc.HasExited) { return }
        if ($Restore -and (Get-AppBusy)) { return }
    }
    if (-not $script:UnattendedRun) {
        Append-Log ((T "Écriture sans surveillance : l'avertissement de calibration de la disquette à écrire sera validé seul après {0} s ; une calibration seule n'est jamais concernée.") -f "$([int]$script:CalibConfirmSeconds)")
    }
    $script:UnattendedRun = $true
}

function Test-UnattendedEnd([bool]$run, [bool]$idle, [bool]$gwDone, [bool]$canFocus) {
    # 12.9 (S1) : fin de la sequence d ecriture sans surveillance : sequence suivie et application au repos (Test-OpIdle :
    # ni gw, ni etape, ni calibration, ni controle, ni prechauffage, ni restauration, aucune fenetre modale), verifiee juste
    # apres la fin d une commande gw ou quand la fenetre principale peut recevoir le focus (aucune boite de message
    # ouverte), comme Update-OpOverride. Fin, annulation et erreur passent toutes par ce repos
    return ($run -and $idle -and ($gwDone -or $canFocus))
}

function Update-CalibUnattended([bool]$gwDone) {
    # 12.9 (S1) : minuteur principal : case « Sans surveillance » decochee a la fin de la sequence d ecriture
    if (-not $script:UnattendedRun) { return }
    if (-not (Test-UnattendedEnd $true (Test-OpIdle) $gwDone ([bool]$form.CanFocus))) { return }
    $script:UnattendedRun = $false
    $script:CalibUnattended = $false
    if ($chkWUnattended.Checked) { $chkWUnattended.Checked = $false }
    Append-Log (T "Écriture sans surveillance : option décochée (fin de l'écriture).")
}

function Show-CalibSurface($opt, [string]$text) {
    # Controle de surface : disquette de calibration douteuse a la premiere passe (Invoke-CalibAnalysis). Pas de compte a
    # rebours ni de decision automatique : la disquette inseree est peut-etre celle a ecrire. Fermeture (croix, Echap) :
    # Arreter. Renvoie @{ Choice = 'change' | 'continue' | 'stop' ; Swap }. 12.7 point 5 : $opt.Title, $opt.GoText (titre
    # et bouton « Continuer » de la variante 'level' : « Disquette a ecrire defectueuse », « Ecrire quand meme »)
    # 12.8 (lot 5, A4 R1 a R8, D15) : bandeau dont le pictogramme porte l icone d etat du lot 3, texte lblSurfText (Label de
    # premier niveau) ; etats du controle ($opt.States, Get-CalibSurfaceStates : faces, vitesse du lecteur, densite relue)
    # en icones ✓ / ! / ✗ ; cases en gras ; « Changer de disquette » en action principale, bleue et active seulement case
    # cochee (Set-PrimaryEnabled) ; sans elle, aucune action conseillee : « Continuer » ou « Ecrire quand meme » restent en
    # style normal (comme « Ecrire l image » sous l avertissement de frmCalibReview) ; « Arreter » en style danger ; images
    # liberees (Clear-DlgGdi) ; ajustement aux petits ecrans (Set-DlgFit). $opt.Speed : defaut de vitesse seul
    $W = 680
    $gdi = New-Object System.Collections.Generic.List[object]
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Name = 'frmCalibSurface'; $dlg.Text = $(if ($opt.Title) { [string]$opt.Title } else { (T 'Contrôle de surface') })
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.StartPosition = 'CenterParent'; $dlg.Icon = $form.Icon; $dlg.Font = $form.Font; $dlg.BackColor = [System.Drawing.Color]::White
    $spd = [bool]$opt.Speed
    $heading = if ($spd) { (T 'Vitesse du lecteur hors tolérance') } elseif ([string]$opt.Variant -eq 'level') { (T 'Disquette à écrire défectueuse') } else { (T 'Disquette de calibration douteuse') }
    $ban = New-DlgBanner $dlg 16 $W $heading $text 'warn' (New-DlgPicto $(if ($spd) { 'drive' } else { 'disk' }) 'h2') $gdi 'lblSurfText'
    $tf = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    $y = $ban.Bottom + 12
    # Etats du controle, deux par ligne : icone d etat de 16 px (cache Get-QualityIcon, jamais liberee ici) et texte dans
    # l encre de son niveau (Get-QualInk) ; texte complet en infobulle s il est coupe (AutoEllipsis)
    $states = @(@($opt.States) | Where-Object { $_ })
    if ($states.Count -gt 0) {
        $pnlSt = New-Object System.Windows.Forms.Panel
        $pnlSt.Name = 'pnlSurfStates'; $pnlSt.Location = New-Object System.Drawing.Point(16, $y); $pnlSt.BackColor = [System.Drawing.Color]::White
        $colW = [int]($W / 2)
        for ($i = 0; $i -lt $states.Count; $i++) {
            $st = $states[$i]; $x = ($i % 2) * $colW; $ry = [int][math]::Floor($i / 2) * 24
            $ic = New-Object System.Windows.Forms.PictureBox
            $ic.Image = Get-QualityIcon ([string]$st.Kind) 16; $ic.Location = New-Object System.Drawing.Point($x, ($ry + 3)); $ic.Size = New-Object System.Drawing.Size(16, 16)
            $lt = New-Object System.Windows.Forms.Label
            $lt.Name = "lblSurfState$i"; $lt.Text = [string]$st.Text; $lt.AutoSize = $false; $lt.UseMnemonic = $false; $lt.AutoEllipsis = $true
            $lt.ForeColor = Get-QualInk $(switch ([string]$st.Kind) { 'h0' { 0 } 'h1' { 2 } default { 3 } })
            $lt.Location = New-Object System.Drawing.Point(($x + 22), ($ry + 2)); $lt.Size = New-Object System.Drawing.Size(($colW - 30), 20)
            $pnlSt.Controls.AddRange(@($ic, $lt))
        }
        $pnlSt.Size = New-Object System.Drawing.Size($W, ([int][math]::Ceiling($states.Count / 2) * 24))
        $dlg.Controls.Add($pnlSt)
        $y = $pnlSt.Bottom + 10
    }
    $chkNew = $null; $chkSwap = $null
    if ($opt.Change) {
        $chkNew = New-Object System.Windows.Forms.CheckBox
        $chkNew.Name = 'chkSurfNew'; $chkNew.Text = (T "J'ai inséré une autre disquette"); $chkNew.AutoSize = $true; $chkNew.UseMnemonic = $false; $chkNew.Font = $bold
        $chkNew.Location = New-Object System.Drawing.Point(16, $y); $dlg.Controls.Add($chkNew); $y += 28
        if ($opt.SwapBox) {
            $sl = (T "J'ai inséré une disquette sacrifiée : me redemander {0} après la calibration") -f (T 'la disquette à écrire')
            $chkSwap = New-Object System.Windows.Forms.CheckBox
            $chkSwap.Name = 'chkSurfSwap'; $chkSwap.Text = $sl; $chkSwap.AutoSize = $false; $chkSwap.UseMnemonic = $false; $chkSwap.Enabled = $false; $chkSwap.Font = $bold
            $chkSwap.CheckAlign = 'TopLeft'; $chkSwap.TextAlign = 'TopLeft'
            $hs = [System.Windows.Forms.TextRenderer]::MeasureText($sl, $bold, (New-Object System.Drawing.Size(($W - 44), 10000)), $tf).Height
            $chkSwap.Size = New-Object System.Drawing.Size(($W - 20), [math]::Max(24, ($hs + 6))); $chkSwap.Location = New-Object System.Drawing.Point(36, $y)
            $dlg.Controls.Add($chkSwap); $y = $chkSwap.Bottom + 4
        }
        $y += 6
    }
    $btnStop = New-Object System.Windows.Forms.Button
    $btnStop.Name = 'btnSurfStop'; $btnStop.Text = (T 'Arrêter'); $btnStop.DialogResult = [System.Windows.Forms.DialogResult]::Abort
    $btnStop.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnStop.Text 'Stop' 110), 34)
    $btnGo = New-Object System.Windows.Forms.Button
    $btnGo.Name = 'btnSurfContinue'; $btnGo.Text = $(if ($opt.GoText) { [string]$opt.GoText } else { (T 'Continuer') }); $btnGo.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $btnGo.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth $btnGo.Text '' 130), 34)
    Set-Btn $btnStop 'Stop' 'danger'; Set-Btn $btnGo '' 'normal'
    $btnStop.Location = New-Object System.Drawing.Point((16 + $W - $btnStop.Width), $y)
    $btnGo.Location = New-Object System.Drawing.Point(($btnStop.Left - 8 - $btnGo.Width), $y)
    $dlg.Controls.AddRange(@($btnGo, $btnStop))
    if ($opt.Change) {
        $btnCh = New-Object System.Windows.Forms.Button
        $btnCh.Name = 'btnSurfChange'; $btnCh.Text = (T 'Changer de disquette'); $btnCh.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth (T 'Changer de disquette') 'Refresh' 170), 34)
        $btnCh.DialogResult = [System.Windows.Forms.DialogResult]::Retry
        Set-PrimaryEnabled $btnCh $false 'Refresh'
        $btnCh.Location = New-Object System.Drawing.Point(($btnGo.Left - 8 - $btnCh.Width), $y)
        $dlg.Controls.Add($btnCh)
        $chkNew.Add_CheckedChanged({
            $f = $this.FindForm()
            $b = $f.Controls.Find('btnSurfChange', $true); if ($b.Count) { Set-PrimaryEnabled $b[0] $this.Checked 'Refresh' }
            $s = $f.Controls.Find('chkSurfSwap', $true); if ($s.Count) { $s[0].Enabled = $this.Checked; if (-not $this.Checked) { $s[0].Checked = $false } }
        })
    }
    $dlg.ClientSize = New-Object System.Drawing.Size(($W + 32), ($y + 34 + 16))
    $dlg.CancelButton = $btnStop                   # Echap : Arreter ; croix : DialogResult Cancel, traite comme Arreter
    [void](Set-DlgFit $dlg ([System.Windows.Forms.Screen]::FromControl($form).WorkingArea))
    $dlg.Add_Shown({ $this.Activate(); $b = $this.Controls.Find('btnSurfStop', $true); if ($b.Count) { $this.ActiveControl = $b[0] }; try { [System.Media.SystemSounds]::Exclamation.Play() } catch { } })
    $swap = $false
    try { $dr = $dlg.ShowDialog($form); $swap = [bool]($chkSwap -and $chkSwap.Checked) } finally { Clear-DlgGdi $dlg $gdi }
    if ($dr -eq [System.Windows.Forms.DialogResult]::Retry) { return @{ Choice = 'change'; Swap = $swap } }
    if ($dr -eq [System.Windows.Forms.DialogResult]::OK) { return @{ Choice = 'continue'; Swap = $false } }
    return @{ Choice = 'stop'; Swap = $false }
}

function Show-CrossCalibDialog([string]$src, [string[]]$targets, [string]$family, [bool]$fine, [string]$imgInfo, [bool]$slow, [int]$minSwaps, [int]$maxSwaps, [string]$preselect = '') {
    # 12.10 : fenetre de choix d une calibration croisee (bouton de l onglet Ecriture, Start-CrossCalib, 270) : lecteur cible
    # (lecteurs du bandeau sauf la source $src), famille (standard ou long track, preselectionnee d apres l image de
    # l onglet Ecriture), test (standard ou fin, preselectionne d apres la liste « Calibration precomp »). Bandeau au
    # modele de frmClean (New-DlgBanner), trois listes, « Continuer » (principal) et « Annuler » (CancelButton : Echap et
    # la croix refusent ; aucun AcceptButton). L avertissement de la calibration (usure du support, case « disquette
    # sacrifiee dans la source » obligatoire) suit dans Start-PrecompCalib. Renvoie @{ Ok ; Target ; Family ('std' ou
    # 'long') ; Fine }. Banc : Name frmCrossCalib, cmbCrossTarget, cmbCrossFamily, cmbCrossTest, btnCrossOk, btnCrossCancel
    $W = 680
    $gdi = New-Object System.Collections.Generic.List[object]
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Name = 'frmCrossCalib'; $dlg.Text = (T 'Calibration precomp')
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.StartPosition = 'CenterParent'; $dlg.Icon = $form.Icon; $dlg.Font = $form.Font; $dlg.BackColor = [System.Drawing.Color]::White
    $txt = ((T "Le lecteur qui écrit, {0}, écrit le motif de test sur une disquette sacrifiée ; le lecteur cible relit chaque passe. À chaque demande de l'application, vous déplacez la disquette d'un lecteur à l'autre : {1} échanges au moins, {2} au plus si la courbe demande des passes supplémentaires. La courbe obtenue est enregistrée pour les écritures du lecteur {0} destinées au lecteur cible ; la courbe propre du lecteur {0} n'est pas modifiée.") -f "$src", "$minSwaps", "$maxSwaps")
    $txt += "`n" + $imgInfo
    $txt += "`n" + ((T "Courbes : {0} (case « Écriture lente » de l'onglet).") -f $(if ($slow) { (T 'une courbe par tête') } else { (T 'courbe commune') }))
    $ban = New-DlgBanner $dlg 16 $W (T 'Calibration croisée : écrire avec ce lecteur pour un autre lecteur') $txt 'info' (New-DlgPicto 'drive') $gdi 'lblCrossText'
    $y = $ban.Bottom + 14
    $rows = @(@{ Name = 'cmbCrossTarget'; Label = (T 'Lecteur cible :'); Items = @($targets); Index = (Get-CrossTargetIndex $targets $preselect) },   # 12.11 : $preselect, lecteur cible de l onglet Ecriture, preselectionne (240) ; sinon le premier
              @{ Name = 'cmbCrossFamily'; Label = (T 'Famille :'); Items = @((Get-CalibFamilyName 'std'), (Get-CalibFamilyName 'long')); Index = $(if ($family -eq 'long') { 1 } else { 0 }) },
              @{ Name = 'cmbCrossTest'; Label = (T 'Test :'); Items = @((T 'Test standard : 1 cylindre sur 10'), (T 'Test fin : tous les cylindres')); Index = $(if ($fine) { 1 } else { 0 }) })
    $lw = 0
    foreach ($r in $rows) { $lw = [math]::Max($lw, [System.Windows.Forms.TextRenderer]::MeasureText([string]$r.Label, $dlg.Font).Width) }
    $cmbs = @{}
    foreach ($r in $rows) {
        $lbl = New-Object System.Windows.Forms.Label
        $lbl.AutoSize = $true; $lbl.UseMnemonic = $false; $lbl.Text = [string]$r.Label; $lbl.Font = $dlg.Font
        $lbl.Location = New-Object System.Drawing.Point(16, ($y + 4))
        $cmb = New-Object System.Windows.Forms.ComboBox
        $cmb.Name = [string]$r.Name; $cmb.DropDownStyle = 'DropDownList'; $cmb.Width = 300
        foreach ($it in @($r.Items)) { if ($null -ne $it) { [void]$cmb.Items.Add([string]$it) } }
        if ($cmb.Items.Count -gt 0) { $cmb.SelectedIndex = [math]::Min([int]$r.Index, $cmb.Items.Count - 1) }
        $cmb.Location = New-Object System.Drawing.Point((16 + $lw + 12), $y)
        $dlg.Controls.Add($lbl); $dlg.Controls.Add($cmb)
        $cmbs[[string]$r.Name] = $cmb
        $y = $cmb.Bottom + 10
    }
    $y += 4
    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Name = 'btnCrossOk'; $btnOk.Text = (T 'Continuer'); $btnOk.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth (T 'Continuer') 'Diagnostic' 170), 34)
    $btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $btnNo = New-Object System.Windows.Forms.Button
    $btnNo.Name = 'btnCrossCancel'; $btnNo.Text = (T 'Annuler'); $btnNo.Size = New-Object System.Drawing.Size(110, 34)
    $btnNo.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    Set-Btn $btnOk 'Diagnostic' 'primary'; Set-Btn $btnNo '' 'normal'
    $btnNo.Location = New-Object System.Drawing.Point((16 + $W - $btnNo.Width), $y)
    $btnOk.Location = New-Object System.Drawing.Point(($btnNo.Left - 8 - $btnOk.Width), $y)
    $dlg.ClientSize = New-Object System.Drawing.Size(($W + 32), ($y + $btnOk.Height + 16))
    $dlg.CancelButton = $btnNo                        # pas d AcceptButton : Entree ne lance rien
    $dlg.Controls.AddRange(@($btnOk, $btnNo))
    $dlg.ActiveControl = $cmbs['cmbCrossTarget']
    [void](Set-DlgFit $dlg ([System.Windows.Forms.Screen]::FromControl($form).WorkingArea))
    $dlg.Add_Shown({ $this.Activate() })
    $res = @{ Ok = $false; Target = ''; Family = 'std'; Fine = $false }
    try {
        $dr = $dlg.ShowDialog($form)
        $res.Ok = ($dr -eq [System.Windows.Forms.DialogResult]::OK -and $cmbs['cmbCrossTarget'].SelectedIndex -ge 0)
        $res.Target = [string]$cmbs['cmbCrossTarget'].Text
        $res.Family = $(if ($cmbs['cmbCrossFamily'].SelectedIndex -eq 1) { 'long' } else { 'std' })
        $res.Fine = ($cmbs['cmbCrossTest'].SelectedIndex -eq 1)
    } finally { Clear-DlgGdi $dlg $gdi }
    return $res
}

function New-CalibBackDialog($items, [int]$nFiles, [string[]]$skipped) {
    # 12.11 (L7) : fenetre « Revenir a une calibration precedente » (frmCalibBack), construite sans etre affichee
    # (Show-CalibBackDialog l affiche), au modele de frmCrossCalib : bandeau (New-DlgBanner, lblCalBackText), liste
    # lvCalBack (une ligne par calibration, une seule selection), detail lblCalBackInfo, pied lblCalBackSkip (copies
    # illisibles ou sans courbe), « Retablir cette calibration » (btnCalBackGo, principal, inactif sans selection et pour
    # une ligne qui ne peut pas etre retablie) et « Fermer » (btnCalBackClose : CancelButton et focus initial ; aucun
    # AcceptButton, Entree ne retablit rien). Colonnes « Lecteur » et « Calcul », detail et bouton viennent de Get-CalibBackInfo (240), la
    # fonction qui decide : la fenetre ne decide rien. Rend @{ Dlg ; Lv ; Info ; Skip ; Go ; Close ; Items ; Infos ; Gdi }
    $W = 966
    $gdi = New-Object System.Collections.Generic.List[object]
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Name = 'frmCalibBack'; $dlg.Text = (T 'Revenir à une calibration précédente')
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.StartPosition = 'CenterParent'; $dlg.Icon = $form.Icon; $dlg.Font = $form.Font; $dlg.BackColor = [System.Drawing.Color]::White
    $leaf = [System.IO.Path]::GetFileName([string]$script:ConfigFile)
    $txt = (T "Calibrations complètes trouvées dans {0} copie(s) de la configuration, différentes des courbes en place. Choisissez une ligne, puis « Rétablir cette calibration ». Seules les courbes de cette ligne changent, avec, pour une courbe croisée, la table par motif apprise sur elle, sauf si vous l'avez oubliée ou si elle n'a pas été gardée ; l'état actuel est d'abord copié dans un fichier « {1}.ref-….bak », d'où ce retour s'annule de la même façon.") -f "$nFiles", "$leaf"
    $ban = New-DlgBanner $dlg 16 $W (T 'Quelle calibration rétablir ?') $txt 'info' (New-DlgPicto 'curve') $gdi 'lblCalBackText'
    $y = $ban.Bottom + 14
    $lv = New-Object System.Windows.Forms.ListView
    $lv.Name = 'lvCalBack'; $lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.MultiSelect = $false; $lv.HideSelection = $false
    $lv.HeaderStyle = 'Nonclickable'; $lv.Font = $dlg.Font
    $lv.Location = New-Object System.Drawing.Point(16, $y); $lv.Size = New-Object System.Drawing.Size($W, 200)
    # Colonnes : la derniere (« Copie », nom de la copie sans celui du fichier de configuration) prend la largeur qui reste
    # quand la barre verticale parait (213 px : « ref-long+std-<date>.bak » entier). Largeurs mesurees en Segoe UI 9.75, marge
    # de 12 px : date, nom de lecteur le plus large admis, familles, tests, calcul « v12.10 (other calculation) » entiers ; un
    # texte plus long (lecteur avec son nom de l epoque, courbe conservee, copie a suffixe -r) est coupe dans la liste et se
    # lit en entier dans le detail
    $cols = @(@((T 'Calibration du'), 122), @((T 'Lecteur'), 138), @((T 'Famille'), 128), @((T 'Courbes'), 80), @((T 'Test'), 98), @((T 'Calcul'), 166))
    $used = 0
    foreach ($c in $cols) { [void]$lv.Columns.Add([string]$c[0], [int]$c[1]); $used += [int]$c[1] }
    [void]$lv.Columns.Add((T 'Copie'), [int][math]::Max(120, $W - 4 - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth - $used))
    $infos = @()
    foreach ($it in @($items)) {
        $inf = Get-CalibBackInfo $it
        $infos += ,$inf
        $calc = [string]$inf.CalcText   # 12.11 (relecture) : texte decide par Get-CalibBackInfo
        $copy = [string]$it.FileName
        if ($leaf -and $copy.StartsWith($leaf + '.', [System.StringComparison]::OrdinalIgnoreCase)) { $copy = $copy.Substring($leaf.Length + 1) }
        $row = New-Object System.Windows.Forms.ListViewItem([string]$it.Date)
        foreach ($s in @([string]$inf.DriveText, (Get-CalibFamilyName ([string]$it.Family)), (Get-CalibBackHeadsText @($it.CurveKeys)), (Get-CalibBackTestText ([string]$it.Test)), $calc, $copy)) { [void]$row.SubItems.Add([string]$s) }
        if (-not $inf.Ok) { $row.ForeColor = [System.Drawing.Color]::Gray }
        [void]$lv.Items.Add($row)
    }
    $y = $lv.Bottom + 10
    # Detail : hauteur du plus long des textes, pour que rien ne bouge d une ligne a l autre
    $tf = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    $h = 3 * [System.Windows.Forms.TextRenderer]::MeasureText('X', $dlg.Font).Height
    foreach ($inf in $infos) { $h = [math]::Max($h, [System.Windows.Forms.TextRenderer]::MeasureText([string]$inf.Text, $dlg.Font, (New-Object System.Drawing.Size($W, 10000)), $tf).Height) }
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Name = 'lblCalBackInfo'; $lbl.AutoSize = $false; $lbl.UseMnemonic = $false; $lbl.Font = $dlg.Font
    $lbl.Location = New-Object System.Drawing.Point(16, $y); $lbl.Size = New-Object System.Drawing.Size($W, ($h + 4))
    $y = $lbl.Bottom + 8
    $skip = New-Object System.Windows.Forms.Label
    $skip.Name = 'lblCalBackSkip'; $skip.AutoSize = $false; $skip.UseMnemonic = $false; $skip.Font = $dlg.Font; $skip.ForeColor = [System.Drawing.Color]::DimGray
    $skip.Location = New-Object System.Drawing.Point(16, $y)
    if (@($skipped).Count -gt 0) {
        $skip.Text = (T 'Copies illisibles ou sans courbe, non listées : {0}.') -f ((@($skipped) | ForEach-Object { [string]$_ }) -join ', ')
        $skip.Size = New-Object System.Drawing.Size($W, ([System.Windows.Forms.TextRenderer]::MeasureText($skip.Text, $dlg.Font, (New-Object System.Drawing.Size($W, 10000)), $tf).Height + 4))
        $y = $skip.Bottom + 8
    } else { $skip.Size = New-Object System.Drawing.Size($W, 0); $skip.Visible = $false }
    $y += 4
    $btnGo = New-Object System.Windows.Forms.Button
    $btnGo.Name = 'btnCalBackGo'; $btnGo.Text = (T 'Rétablir cette calibration'); $btnGo.Size = New-Object System.Drawing.Size((Get-DlgButtonWidth (T 'Rétablir cette calibration') 'History' 170), 34)
    $btnGo.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $btnCl = New-Object System.Windows.Forms.Button
    $btnCl.Name = 'btnCalBackClose'; $btnCl.Text = (T 'Fermer'); $btnCl.Size = New-Object System.Drawing.Size(110, 34)
    $btnCl.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    Set-Btn $btnCl '' 'normal'
    Set-PrimaryEnabled $btnGo $false 'History'
    $btnCl.Location = New-Object System.Drawing.Point((16 + $W - $btnCl.Width), $y)
    $btnGo.Location = New-Object System.Drawing.Point(($btnCl.Left - 8 - $btnGo.Width), $y)
    $dlg.ClientSize = New-Object System.Drawing.Size(($W + 32), ($y + 34 + 16))
    $dlg.Controls.AddRange(@($lv, $lbl, $skip, $btnGo, $btnCl))
    $dlg.CancelButton = $btnCl; $dlg.ActiveControl = $btnCl   # pas d AcceptButton : Entree ne retablit rien
    $st = @{ Dlg = $dlg; Lv = $lv; Info = $lbl; Skip = $skip; Go = $btnGo; Close = $btnCl; Items = @($items); Infos = $infos; Gdi = $gdi }
    $lv.Tag = $st
    $lv.Add_SelectedIndexChanged({ Update-CalibBackDialog $this.Tag (Get-CalibBackDialogIndex $this) })
    return $st
}

function Get-CalibBackDialogIndex($lv) {
    # 12.11 (L7) : rang de la ligne selectionnee de lvCalBack, -1 sans selection ; lu sur les lignes elles-memes (Selected),
    # juste que la liste ait ou non son handle (SelectedIndices reste vide tant que la liste n a pas ete affichee)
    if (-not $lv) { return -1 }
    for ($i = 0; $i -lt $lv.Items.Count; $i++) { if ($lv.Items[$i].Selected) { return $i } }
    return -1
}

function Update-CalibBackDialog($st, [int]$i) {
    # 12.11 (L7) : selection de la liste de frmCalibBack : detail et bouton « Retablir cette calibration » de la ligne $i
    # (-1 : aucune), tires de Get-CalibBackInfo
    if (-not $st) { return }
    $infos = @($st.Infos)
    if ($i -ge 0 -and $i -lt $infos.Count) { $st.Info.Text = [string]$infos[$i].Text; Set-PrimaryEnabled $st.Go ([bool]$infos[$i].Ok) 'History' }
    else { $st.Info.Text = ''; Set-PrimaryEnabled $st.Go $false 'History' }
}

function Get-CalibBackDialogPick($st, $dr) {
    # 12.11 (L7) : ligne choisie dans frmCalibBack : « Retablir cette calibration » (OK) sur une ligne selectionnee que
    # Get-CalibBackInfo dit retablissable ; sinon $null (« Fermer », Echap, croix)
    if (-not $st -or $dr -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
    $i = Get-CalibBackDialogIndex $st.Lv
    $items = @($st.Items); $infos = @($st.Infos)
    if ($i -lt 0 -or $i -ge $items.Count -or -not [bool]$infos[$i].Ok) { return $null }
    return $items[$i]
}

function Show-CalibBackDialog($items, [int]$nFiles, [string[]]$skipped) {
    # 12.11 (L7) : affiche frmCalibBack (New-CalibBackDialog) ; rend la ligne choisie ou $null
    $st = New-CalibBackDialog $items $nFiles $skipped
    $dlg = $st.Dlg
    [void](Set-DlgFit $dlg ([System.Windows.Forms.Screen]::FromControl($form).WorkingArea))
    $dlg.Add_Shown({ $this.Activate() })
    $pick = $null
    try {
        $dr = $dlg.ShowDialog($form)
        $pick = Get-CalibBackDialogPick $st $dr
    } finally { Clear-DlgGdi $dlg $st.Gdi }
    return $pick
}
