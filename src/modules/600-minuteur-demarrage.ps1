$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 200
$timer.Add_Tick({
    $gwDoneTick = $false                                  # 12.8 (D4) : fin d une commande gw traitee a ce tick
    # Sortie de gw
    if ($script:GwProc) {
        if ($script:GwProc.HasExited) {
            $gwDoneTick = $true
            Read-GwOutput $true
            $code = $script:GwProc.ExitCode
            # 12.11 rc3 (R5) : port du Greaseweazle introuvable : nouvelle tentative posee, fin de la commande non traitee
            if (Test-GwPortRetry $code) { return }
            # 12.15 rc4 : effacement qui ne repondait plus, arrete par le surveillant : relance posee, fin non traitee
            if (Test-GwHangEnd $code) { return }
            # Lecture de prechauffage : code retour et pistes manquantes sans effet, l etape suivante a toujours lieu
            $soft = [bool]$script:GwSoft; $script:GwSoft = $false; $script:GwLastCode = $code
            # 12.8.1 (spec-1281.md § A.7) : mesure de la disquette sur l image, gw arrete sur une piste refusee a la
            # verification (« Failed to verify Track », Read-GwOutput), code 1 ou 0 : commande traitee comme une lecture de
            # prechauffage (ni « operation incomplete », ni arret de la sequence) ; l etape suivante (Invoke-ContentWriteNext)
            # garde la piste et reprend la tete. Toute autre erreur gw suit la regle commune. Regle : Get-GwEndRule (110)
            $eraseFailed = ([bool]$script:GwIsErase -and [bool]$script:GwCmdFailed); $script:GwIsErase = $false   # 12.8.2
            # 12.11 : total annonce lu par Get-EndRuleTotal (110) : 0 pour gw convert, dont l annonce donne maintenant un total
            # a la barre d etat ; la regle de fin reste celle de la 12.10 pour toutes les commandes
            $gwEnd = Get-GwEndRule $code $soft ([bool]$script:GwIsWrite) ([bool]$script:GwWriteSummary) (Get-EndRuleTotal) ([int]$script:ProgSeen.Count) $script:GwVerifyFail $(if ($script:Cal) { [string]$script:Cal.Mode } else { '' }) $eraseFailed
            $soft = [bool]$gwEnd.Soft
            # Activite du lecteur : seulement si le moteur a tourne (code 0, ou au moins une piste lue ou ecrite) ;
            # nouvelle serie si la commande a commence CalWarmupGapMin apres la fin de la precedente
            if ($script:GwDriveKey -and ($code -eq 0 -or ($script:ProgSeen -and $script:ProgSeen.Count -gt 0))) {
                $actNow = Get-Date; $actCur = $script:DriveActivity[$script:GwDriveKey]
                if (-not $actCur -or ($script:GwStart - $actCur.End).TotalMinutes -ge $script:CalWarmupGapMin) { $script:DriveActivity[$script:GwDriveKey] = @{ Start = $script:GwStart; End = $actNow } }
                else { $actCur.End = $actNow }
            }
            $script:GwDriveKey = $null
            $script:OutStdoutReader = $null; $script:OutStderrReader = $null
            $script:OutStdoutTask = $null; $script:OutStderrTask = $null
            Stop-Progress $code ([bool]$gwEnd.Incomplete -and -not $soft)      # etape 12r : commande incomplete avec le code 0 (« Command Failed ») : echec, comme au journal
            $wasWrite = [bool]$script:GwIsWrite
            if ($script:GwIsWrite) {
                if ($script:WriteRetries.Count -gt 0) {
                    Append-Log ((T "Pistes ayant nécessité de nouveaux essais : ") + (($script:WriteRetries.Keys | Sort-Object | ForEach-Object { ((T "{0} (x{1})") -f "$_", "$($script:WriteRetries[$_])") }) -join ', '))
                } elseif ($code -eq 0 -and $script:GwWriteSummary) { Append-Log (T 'Écriture : aucune piste n''a nécessité de nouvel essai.') }
                $script:GwIsWrite = $false
            }
            $elapsed = if ($script:GwStart -is [datetime]) { [math]::Round(((Get-Date) - $script:GwStart).TotalSeconds, 1) } else { 0 }
            if ($script:Detect) { Stop-Progress 0 }
            else { Append-Log ((T "<<< Terminé (code retour : {0}, {1} s, {2} ligne(s) reçues)") -f "$code", "$elapsed", "$($script:GwLines)") }
            # 12.16 : plus long silence observe de cette commande (Test-GwEraseHang, 110), au-dela de GwQuietLogSec secondes
            if (-not $script:Detect -and [double]$script:GwQuietMax -gt 1000.0 * [double]$script:GwQuietLogSec) {
                $qs = "$([int][math]::Floor([double]$script:GwQuietMax / 1000.0))"; $ql = [string]$script:GwQuietMaxLine
                if ($ql.Length -gt 120) { $ql = $ql.Substring(0, 117) + '...' }
                if ($ql) { Append-Log ((T "Plus long silence de gw pendant cette commande : {0} s, après la ligne « {1} ».") -f $qs, $ql) }
                else { Append-Log ((T "Plus long silence de gw pendant cette commande : {0} s, avant sa première ligne.") -f $qs) }
            }
            # Arret silencieux avec le code 0 (ex. « Command Failed: WriteProtected ») : pas de controle ni d etape suivante,
            # ils masqueraient le probleme. Ecriture : gw imprime toujours une ligne de bilan quand il va au bout (verification
            # comprise), quel que soit le nombre de pistes de l image. Autres commandes : moins de la moitie des pistes annoncees
            # (Get-GwEndRule, plus haut).
            $incomplete = [bool]$gwEnd.Incomplete
            $script:GwLastIncomplete = [bool]$incomplete
            # 12.11 rc8 (R17) : ecriture pour un lecteur cible sans controle complet : memoire gardee a la fin de la derniere
            # commande gw write, retiree sur une erreur (Update-TargetWriteMemoryGw, 172)
            if ($wasWrite) { Update-TargetWriteMemoryGw ([int]$code) ([bool]$incomplete) }
            if ($incomplete -and -not $soft) {
                # Etape 12q : disquette d origine en partie effacee : sans « relancer » (Get-RestoreLostText, 300, dit quoi faire)
                # 12.16 : de meme quand elle est deja ecrite ou calibree, sans piste a retablir connue : que faire, dit ici
                # (Get-RestoreOrigEraseText, 110) ; disquette protegee, refusee des la premiere commande : textes a part
                $ol = [bool]($script:Restore -and $script:Restore.OnOriginal -and (Get-RestoreLostText)); $oe = ''
                if (-not $ol -and $script:Restore -and -not $script:GwWrProtFirst) { $oe = [string](Get-RestoreOrigEraseText ' '); $ol = [bool]$oe }
                if ($script:GwWrProtFirst) {
                    # 12.16 : disquette protegee, refusee des la premiere commande (Read-GwOutput, 110) : rien n est efface ni ecrit.
                    # Restauration : la disquette inseree peut etre l original ; « Ecraser quand meme » : son contenu, dit
                    if ($script:Restore -and $script:Restore.OnOriginal -and -not $script:Cal) { Append-Log (T "ERREUR : disquette protégée en écriture, refusée dès la première commande : rien n'a été effacé ni écrit. Cette disquette a le contenu de l'original : ne retirez sa protection que si vous voulez vraiment l'écraser.") }
                    elseif ($script:Restore) { Append-Log (T "ERREUR : la disquette insérée est protégée en écriture, refusée dès la première commande : rien n'a été effacé ni écrit. Vérifiez que ce n'est pas la disquette d'origine avant de retirer sa protection.") }
                    else { Append-Log (T "ERREUR : disquette protégée en écriture, refusée dès la première commande : rien n'a été effacé ni écrit. Retirez la protection (disquette 3,5 pouces : déplacez la languette pour fermer la petite fenêtre), puis relancez l'opération.") }
                }
                elseif ($ol -and $eraseFailed) { Append-Log (T "ERREUR : l'effacement a échoué (« Command Failed » de gw, code 0) : la suite de l'opération n'est pas lancée. Vérifier le lecteur, le câble USB et l'alimentation.") }
                elseif ($eraseFailed) { Append-Log (T "ERREUR : l'effacement a échoué (« Command Failed » de gw, code 0) : la suite de l'opération n'est pas lancée. Vérifier le lecteur, le câble USB et l'alimentation, puis relancer.") }
                else { Append-Log ($(if ($ol) { (T "ERREUR : opération incomplète, gw s'est arrêté après {0} piste(s) sur {1} annoncées avec le code 0. Vérifier le lecteur, le câble USB et l'alimentation.") } else { (T "ERREUR : opération incomplète, gw s'est arrêté après {0} piste(s) sur {1} annoncées avec le code 0. Vérifier le lecteur, le câble USB et l'alimentation, puis relancer.") }) -f "$($script:ProgSeen.Count)", "$(Get-EndRuleTotal)") }
                if ($oe) { Append-Log $oe }
                $script:Chain.Clear(); $script:WriteQueue.Clear()
                Stop-WriteWarmup        # defensif : une lecture de prechauffage est « soft »
                $why = $(if ($script:GwWrProtFirst) { (T "disquette protégée en écriture, rien n'a été effacé ni écrit") } else { (T 'opération gw incomplète : disquette protégée en écriture, absente, ou lecteur en défaut ? Voir le journal') })
                if ($script:Restore -and $script:Restore.Stage -eq 'probe') { Restore-ProbeFailed }
                else {
                    # Restauration : raison exacte d abord, sauf si le controle a deja un bilan (il l ecrira dans le rapport)
                    if ($script:Restore -and -not ($script:Rep -and $script:Rep.Round -gt 0)) { Stop-Restore $why }
                    if ($script:Rep) { Stop-WriteCheck -GwError }
                    if ($script:Cal) { Stop-PrecompCalib -GwError }       # 12.8 (VAL01) : passe du nouvel essai : jugement garde
                    if ($script:Restore) { Stop-Restore $why }
                }
                # 12.8 (lot 3a) : mesure de qualite incomplete (pas d analyse) : erreur gw, resultat affiche perime
                if ($script:QualView.State -eq 'run' -and $script:QualView.Kind -eq 'measure') { $script:AlignLoop = $false; $script:AlignNextAt = $null; Set-QualityStale 'gwerror' }
            }
            if (-not $script:Detect) { Append-Log '' }
            $script:GwProc = $null
            Set-Busy $false
            if ($script:Detect) { Complete-DriveProbe $code }
            if ($script:Chain.Count -gt 0) {
                if ($gwEnd.Next) {
                    Invoke-NextChainStep
                } else {
                    $why = ((T "gw a retourné le code {0}, voir le journal") -f "$code")
                    $warm = [bool]$script:WriteWarm       # 12.16 : avant Stop-Restore, qui arrete le prechauffage
                    if ($script:GwHangMsg) { $why = $(if ($script:GwHangWhy) { [string]$script:GwHangWhy } else { (T 'gw ne répondait plus pendant un effacement') }) }      # 12.15 rc4 ; 12.16 : lecture
                    if ($script:Restore -and $script:Restore.Stage -eq 'probe') { Restore-ProbeFailed }
                    elseif ($script:Restore -and -not ($script:Rep -and $script:Rep.Round -gt 0)) { Stop-Restore $why }
                    $script:Chain.Clear(); $script:WriteQueue.Clear()
                    Stop-WriteWarmup    # defensif : une lecture de prechauffage est « soft »
                    Append-Log (T 'Séquence interrompue : gw a retourné une erreur.')
                    if ($txtCmpResult.Text -like ((T 'Comparaison en cours') + '*')) { $txtCmpResult.Text = $(if ($script:GwHangWhy) { ((T "ÉCHEC : {0}") -f [string]$script:GwHangWhy) } else { ((T "ÉCHEC : gw a retourné le code {0}. Voir le journal.") -f "$code") }) }
                    # 12.8 (lot 3a) : toute mesure de qualite (et non plus la seule mesure continue) : resultat affiche perime
                    if ($script:AlignLoop) { $script:AlignLoop = $false; $script:AlignNextAt = $null }
                    if ($script:QualView.State -eq 'run' -and $script:QualView.Kind -eq 'measure') { Set-QualityStale 'gwerror' }
                    if ($script:Rep) { Stop-WriteCheck -GwError -Warm:([bool]($warm -and $script:GwHangWhy)) -Writing:([bool]$script:GwHangWr) }
                    if ($script:Cal) { Stop-PrecompCalib -GwError }       # 12.8 (VAL01) : passe du nouvel essai : jugement garde
                }
            }
            # 12.16 : ecriture arretee par le surveillant, sans etape suivante (derniere commande, sans controle) : comme plus bas. Un
            # flux prepare ne nomme pas l image : Update-TargetWriteMemoryGw (172) laisse alors sa memoire en attente
            if ($script:GwHangWr -and $wasWrite) {
                if ($script:PatternPlan) { Remove-PatternFiles }
                if ($script:TargetWritePending) { Complete-TargetWriteMemory $false }
            }
            # 12.16 : toute commande en echec d une ecriture sans controle (prechauffage, effacement ou ecriture ; gw arrete par le
            # surveillant, code non nul, disquette protegee ou « Command Failed » avec le code 0, port perdu), etapes restantes ou non :
            # comme « Arreter » (540) et Reset-GwSequence (110) : fichiers de la table par motif supprimes, memoire en attente retiree.
            # Avec un controle, Stop-WriteCheck l a deja fait. Sinon, l arret d une lecture suivante disait cette ecriture interrompue
            if (($code -ne 0 -or $incomplete) -and -not $soft -and -not $script:Rep) {
                if ($script:PatternPlan) { Remove-PatternFiles }
                if ($script:TargetWritePending) { Complete-TargetWriteMemory $false }
            }
            if ($code -ne 0 -and -not $soft -and $script:Restore -and -not $script:Restore.Waiting) { Stop-Restore $(if ($script:GwHangMsg -and $script:GwHangWhy) { [string]$script:GwHangWhy } elseif ($script:GwHangMsg) { (T 'gw ne répondait plus pendant un effacement') } else { ((T "gw a retourné le code {0}, voir le journal") -f "$code") }) }
        } else {
            Read-GwOutput $false
            [void](Test-GwSilence (Get-Date))      # 12.15 rc2 (D8-k) : gw silencieux depuis GwSilentWarnSec : une ligne
            [void](Test-GwEraseHang (Get-Date))    # 12.15 rc4 : effacement qui ne repond plus : gw arrete, relance a sa fin ; 12.16 : lecture ou ecriture, arretee sans relance
        }
    }
    # 12.11 rc3 (R5) : nouvelle tentative de la commande gw sans port, a son heure (Test-GwPortRetry, 110)
    if ($script:GwPortRetry -and -not $script:GwProc -and (Get-Date) -ge $script:GwPortRetry.At) { Invoke-GwPortRetry }
    # 12.15 rc4 : relance d un effacement (Hang) : aussi des que l horloge a recule, pour l annuler au lieu d attendre
    if ($script:GwPortRetry -and $script:GwPortRetry.Hang -and -not $script:GwProc -and (Get-Date) -lt $script:GwPortRetry.From.AddSeconds(-5)) { Invoke-GwPortRetry }
    # Ecriture apres une calibration rapide de la Bibliotheque, terminee (gw, etapes, controle et calibration finis) :
    # champs --precomp remis au profil de la reference, le profil decale ne valait que pour la disquette ecrite
    if ($script:LevelFieldsPending -and -not $script:GwProc -and -not $script:GwPortRetry -and $script:Chain.Count -eq 0 -and -not $script:Rep -and -not $script:Cal -and -not $script:WriteWarm) {
        $script:LevelFieldsPending = $false
        if ($cmbWProfile.SelectedIndex -eq 0 -and -not $script:Restore) {
            Update-PrecompForImage $txtWFile.Text
            if ($script:GwHangWr) { Append-Log (T "Calibration rapide : écriture interrompue, champs --precomp remis au profil de la référence (le profil décalé ne valait que pour la disquette écrite).") }      # 12.16
            # Prechauffage bloque, effacement abandonne, disquette protegee : rien n est « termine » ; pas « ecriture » : le controle bloque la suit
            elseif ($script:GwHangMsg -or $script:GwWrProtFirst) { Append-Log (T "Calibration rapide : opération interrompue, champs --precomp remis au profil de la référence (le profil décalé ne valait que pour cette disquette).") }
            else { Append-Log (T 'Calibration rapide : écriture terminée, champs --precomp remis au profil de la référence (le profil décalé ne valait que pour la disquette écrite).') }
        }
    }
    # 12.8 (D4) : operation de la Bibliotheque ou restauration terminee (12.12 rc8 : apres la Bibliotheque, l onglet
    # Ecriture garde l image et les reglages appliques)
    if ($script:OpOverride) { Update-OpOverride $gwDoneTick }
    Update-NavOp      # 12.12 rc8 : page de l operation en cours, et entree « En cours… » du rail pour y revenir
    # 12.9 (S1) : ecriture sans surveillance terminee (fin, annulation, erreur) : case « Sans surveillance » decochee
    if ($script:UnattendedRun) { Update-CalibUnattended $gwDoneTick }
    # Calibration precomp : barre globale et temps restant ; prechauffage d une ecriture lente
    if ($script:Cal) { Update-CalibProgress } elseif ($script:WriteWarm) { Update-WriteWarmupProgress }
    # 12.11 (L11) : barre et libelle de l onglet Ecriture pendant une ecriture et son controle, puis leur etat de fin
    # (Update-WriteProgress, 160) ; avant Update-HomeProgress et Update-SeqEnd, qui retire le plan au repos
    if ($script:WriteProg) { Update-WriteProgress }
    if ($script:WrRun) { Update-WrRun }              # 12.12 rc9 : ecriture de la page « Ecrire », puis son ecran de fin (147)
    if ($script:WrTabBack -and $tabs.SelectedTab -eq $tabWr) { Sync-WrTabKeep -Refresh }   # etape 12r : page rouverte pendant une operation, prereglage pose a sa fin
    if ($script:WriteProgLast) { Update-PatternNext }     # 12.15 rc3 (etape 12l) : une ecriture vient de finir (143), affichage seul
    if ($script:WPlanMemo -or $script:PatternEarly) { try { Update-PatternEarly } catch { } }   # 12.15 rc3 (etape 12n) : image convertie d avance (143)
    if ($script:HomeCalBusy) { Update-HomeCalibCard }     # carte Calibration de l Accueil : progression, puis bilan
    # 12.7 : bareme de calibration remis a la double densite une fois l application au repos (filet de securite ; chaque
    # calibration pose le sien a son debut). Fenetre principale (ShowDialog, donc modale) exclue, comme pour Resume-CalibRedo
    if ($script:CalScaleFam -ne 'dd' -and -not (Get-AppBusy) -and -not $script:CalRedo -and @([System.Windows.Forms.Application]::OpenForms | Where-Object { $_.Modal -and $_.Visible -and -not [object]::ReferenceEquals($_, $form) }).Count -eq 0) { Set-CalibScale '' }
    # 12.16 : ecriture arretee par le surveillant pendant une calibration B ou un nouvel essai : avis AVANT la fenetre de decision
    # des deux instructions suivantes (l avis du repos, plus bas, attend la fin de la calibration). Le minuteur tourne pendant une
    # boite de message, absente d OpenForms : GwHangShow retient ces fenetres, le temps de l avis seulement
    if ($script:GwHangWr -and $script:GwHangMsg -and (($script:CalRedo -and $script:CalRedo.Stage -eq 'interrupted' -and -not (Get-AppBusy)) -or ($script:Cal -and $script:Cal.RetestEnd)) -and -not $script:GwPortRetry -and -not $script:GwProc -and $script:Chain.Count -eq 0 -and @([System.Windows.Forms.Application]::OpenForms | Where-Object { $_.Modal -and $_.Visible -and -not [object]::ReferenceEquals($_, $form) }).Count -eq 0) {
        $hgm = $script:GwHangMsg; $script:GwHangMsg = ''; $script:GwHangWhy = ''; $script:GwHangWr = $false; $script:GwHangShow = $true
        try { [void](Show-AppMessage $hgm (T 'Écriture interrompue') 'OK' 'Warning') } finally { $script:GwHangShow = $false }
    }
    # 12.7 point 2 : calibration B arretee avant sa fin (Stop-PrecompCalib) : decision sur la courbe A, ouverte ici une fois
    # l application au repos et sans autre fenetre modale (Stop-PrecompCalib est appele pendant le traitement de la fin
    # de gw, ou une fenetre modale le bloquerait). La fenetre principale, affichee par ShowDialog, est modale : exclue
    if ($script:CalRedo -and $script:CalRedo.Stage -eq 'interrupted' -and -not $script:GwHangShow -and -not (Get-AppBusy) -and @([System.Windows.Forms.Application]::OpenForms | Where-Object { $_.Modal -and $_.Visible -and -not [object]::ReferenceEquals($_, $form) }).Count -eq 0) { Resume-CalibRedo }
    # 12.8 (VAL01) : erreur gw pendant la passe du nouvel essai (Stop-PrecompCalib -GwError) : fin de la calibration sur le
    # jugement de la derniere verification, ici une fois gw fini, sans etape en attente ni autre fenetre modale (la fin peut
    # ouvrir la fenetre de decision, jamais pendant le traitement de la fin de gw). Bouton Arreter entre-temps : abandon
    if ($script:Cal -and $script:Cal.RetestEnd -and -not $script:GwHangShow -and -not $script:GwProc -and -not $script:GwPortRetry -and $script:Chain.Count -eq 0 -and @([System.Windows.Forms.Application]::OpenForms | Where-Object { $_.Modal -and $_.Visible -and -not [object]::ReferenceEquals($_, $form) }).Count -eq 0) { Complete-CalibRetestEnd }
    Update-HomeProgress                                   # 12.7 : zone de progression de l Accueil, puis bilan
    # Bouton « Passer le prechauffage » : visible pendant tout prechauffage (ecriture lente, calibration), inactif une fois
    # clique ; Enregistrer et Reinitialiser (inactifs pendant une operation) lui cedent leur place dans la barre
    $wcur = if ($script:WriteWarm) { $script:WriteWarm } elseif ($script:Cal -and $script:Cal.Stage -eq 'warmup') { $script:Cal } else { $null }
    $wshow = [bool]$wcur
    if ($script:WarmSkipShown -ne $wshow) { $script:WarmSkipShown = $wshow; $btnWarmSkip.Visible = $wshow; $btnCfgSave.Visible = -not $wshow; $btnCfgReset.Visible = -not $wshow }
    if ($wshow -and $btnWarmSkip.Enabled -eq [bool]$wcur.WarmSkip) { $btnWarmSkip.Enabled = -not [bool]$wcur.WarmSkip }
    # Restauration : etape en cours et chien de garde
    if ($script:Restore) { Update-RestoreProgress }
    # 12.11 : fin de sequence : une fois l application au repos, la barre d etat annonce le resultat de l operation
    # (Set-SeqEnd), sans compteur ni barre ; jamais sur l echec de la derniere commande gw (110)
    Update-SeqEnd
    # 12.15 rc4 : effacement abandonne par le surveillant (Test-GwHangEnd, 110) : avis montre une fois, l application au repos ;
    # 12.16 : de meme pour une lecture arretee, ou une ecriture (GwHangWr)
    if ($script:GwHangMsg -and (Test-OpIdle)) { $hgm = $script:GwHangMsg; $hgt = $(if ($script:GwHangWr) { (T 'Écriture interrompue') } elseif ($script:GwHangWhy) { (T 'Lecture interrompue') } else { (T 'Effacement interrompu') }); $script:GwHangMsg = ''; $script:GwHangWhy = ''; $script:GwHangWr = $false; [void](Show-AppMessage $hgm $hgt 'OK' 'Warning') }
    # 12.11 rc3 (R3) : plus de detection des lecteurs au demarrage (seule la carte « Tester le Greaseweazle » en lance une)
    # Alignement : passe suivante en mode continu
    if ($script:AlignLoop -and $script:AlignNextAt -and -not $script:GwProc -and -not $script:GwPortRetry -and -not $script:Cal -and -not $script:Rep -and -not $script:Restore -and $script:Chain.Count -eq 0 -and (Get-Date) -ge $script:AlignNextAt) {
        $script:AlignNextAt = $null
        Start-AlignCycle
    }
    # 12.14 : assistant d alignement (196) : cycle suivant du mode continu a son heure, retour au repos apres un arret
    if ($script:AlAssist -and $script:AlAssist.Run) { Update-AlignAssistRun }
    # 12.8 (lot 5, D20) : sans commande gw, barre de boutons dans l etat de Get-AppBusy : entree dans la pause d une mesure
    # continue (analyse faite apres la fin de gw, mesure suivante attendue) et sortie sans commande gw (Arreter, erreur
    # d analyse, autre operation)
    if (-not $script:GwProc -and [bool]$script:QualPauseBar -ne ((Get-AppBusy) -eq 'quality')) { Set-Busy $false }
    # 12.11 (lot LN-b) : liste « Lecteur : » du bandeau inactive pendant toute operation, sauf la pause d une mesure
    # continue (Update-DriveLock, 112), avec ou sans lecteur enregistre
    Update-DriveLock
    Update-HwChip     # 12.12 finale : pastille « materiel » du bandeau, redessinee quand un de ses textes change (149)
    # 12.15 rc2 (D8-q) : profil de la derniere image, puis liste de la Bibliotheque, apres l affichage de la fenetre
    if ($script:StartProfilePending -or $script:LibStartPending) { Invoke-StartDeferred }
    # Recherche bibliotheque terminee ?
    if ($script:LibAsync -and $script:LibAsync.IsCompleted) { Complete-LibSearch }
    # Indexation en cours / terminee
    if ($script:LibIndexing) {
        if ([FastIndex]::Busy) {
            $lblLibCount.Text = ((T "indexation : {0} fichiers...") -f "$('{0:N0}' -f [FastIndex]::Scanned)")
        } else {
            $script:LibIndexing = $false; $btnLibReindex.Enabled = $true
            if ([FastIndex]::Error) { Append-Log ((T "Indexation : ERREUR {0}") -f "$([FastIndex]::Error)") }
            else { Append-Log ((T "Bibliothèque : index construit, {0} fichiers en {1} s.") -f "$('{0:N0}' -f [FastIndex]::Count)", "$([math]::Round([FastIndex]::LastBuildSeconds,0))") }
            Show-LibIndexStatus
            if ($script:LibPendingSearch) { $script:LibPendingSearch = $false; Update-Library }
        }
    }
    # Recherche au fil de la frappe (seulement si l'index est pret : sinon on attend Entree)
    if ($script:LibSearchAt -and (Get-Date) -ge $script:LibSearchAt) {
        $script:LibSearchAt = $null
        if (Test-LibIndexReady $txtLibRoot.Text) { Update-Library }
    }
    # 12.8 (lot 4a) : travail differe de la Bibliotheque par tranches. 12.12 (lot B) : a chaque tour (200 ms), et seulement
    # quand aucune operation ne tourne : vignettes des jeux affiches (30 ms), puis une tranche de l analyse des noms
    # (80 ms) tant qu il en reste, sinon une tranche des lectures de fichiers (60 ms : bloc INFO des IPF, disquettes
    # manquantes, liste de reference)
    if (($script:LibCoverAsk.Count -gt 0 -or $script:LibWork.Count -gt 0 -or $script:LibGameSort.Pos -ge 0 -or ($script:LibScan -and $script:LibScan.Pos -lt $script:LibScan.Ents.Length)) -and -not (Get-AppBusy)) {
        if ($script:LibCoverAsk.Count -gt 0) { Step-LibCovers }
        # 12.12 rc8 : les lectures de fichiers (jeu choisi, lignes de l affichage « Details », « Originaux seulement »)
        # n attendent plus la fin de l analyse des noms : sur une grande collection, l etat des jeux affiches restait
        # « … » plus d une minute. Les deux se partagent le tour (50 et 40 ms ; 80 ou 60 ms quand l une est seule)
        $libScanOn = [bool]($script:LibScan -and $script:LibScan.Pos -lt $script:LibScan.Ents.Length)
        if ($libScanOn) { Step-LibScanTick $(if ($script:LibWork.Count -gt 0) { 50 } else { 80 }) }
        if ($script:LibWork.Count -gt 0) { Step-LibWork $(if ($libScanOn) { 40 } else { 60 }) }
        # 12.13 : tri par colonne de la liste des jeux : colonnes de tous les jeux, par tranches, une fois les noms analyses
        if (-not $libScanOn -and $script:LibGameSort.Pos -ge 0) { [void](Step-LibGameSort $(if ($script:LibWork.Count -gt 0) { 60 } else { 100 })) }
    }
})
$timer.Start()
# 12.12 (vitesse) : detecteur de blocage de la fenetre, pour savoir ou part le temps. Un minuteur de 250 ms mesure le
# temps ecoule depuis son battement precedent : au-dela de 750 ms, le fil de l interface est reste occupe (lecture d une
# image, calcul, analyse a la fin d une commande gw...) et la fenetre n a pas repondu. Une ligne au journal, seulement
# quand la case « Chrono » du bandeau est cochee (Add-UiTiming, 110) ; rien n est mesure ni ecrit sinon
# 12.13 : la ligne dit aussi ou le temps est passe : les fonctions longues posent un repere a leur debut (Add-UiMark,
# 110 ; horloge UiClock, liste UiMarks videe a chaque battement) et la ligne donne la part de chaque etape reperee
# (Get-UiMarkText). Le premier battement n est plus compte comme un blocage : il donne la duree du demarrage, de la
# creation de ce minuteur a la fenetre prete, avec ses etapes (« Durée : démarrage, ... »)
$script:UiBeat = [System.Diagnostics.Stopwatch]::StartNew()
$script:UiClock = [System.Diagnostics.Stopwatch]::StartNew()
$script:UiMarks = New-Object 'System.Collections.Generic.List[object]'
$script:UiStartPending = $true
$timerUi = New-Object System.Windows.Forms.Timer
$timerUi.Interval = 250
$timerUi.Add_Tick({
    $msUi = $script:UiBeat.ElapsedMilliseconds; $script:UiBeat.Restart()
    $nowUi = [double]$script:UiClock.Elapsed.TotalMilliseconds
    $mkUi = @($script:UiMarks.ToArray()); $script:UiMarks.Clear()
    if ($script:UiStartPending) {
        $script:UiStartPending = $false
        if ($chkTime.Checked) { Add-UiTiming (T 'démarrage') $nowUi (Get-UiMarkText 0 $nowUi $mkUi) }
        return
    }
    if ($msUi -ge 750 -and $chkTime.Checked) { Add-UiTiming (T 'fenêtre sans réponse') ($msUi - 250) (Get-UiMarkText ($nowUi - $msUi) $nowUi $mkUi) }
})
$timerUi.Start()

$form.KeyPreview = $true
$form.Add_KeyDown({ if ($_.KeyCode -eq [System.Windows.Forms.Keys]::F1) { Open-HelpForTab; $_.Handled = $true } })
$form.Add_FormClosing({
    $rsCut = [bool]$script:Restore
    if ($script:Restore) {
        # 12.8 (lot 5, D3) : question simple, par Show-AppMessage en Oui / Non (texte ecrit au journal)
        $q = Show-AppMessage (T "Une restauration est en cours. Quitter quand même ? La disquette de destination restera incomplète.") (T 'Restauration') 'YesNo' 'Warning'
        if ($q -ne 'Yes') { $_.Cancel = $true; return }
        # 12.15 rc4 : aucun effacement relance pendant la fermeture (la fin de la restauration peut rendre la main au minuteur)
        $script:GwPortRetry = $null; $script:GwHang = $null; $script:GwHangN = 0; $script:GwHangOff = [bool]$script:GwProc
        if ($script:GwProc -and -not $script:GwProc.HasExited) { try { $script:GwProc.Kill() } catch { } }
        Stop-Restore (T 'fenêtre fermée pendant la restauration')   # rapport ecrit, onglet Ecriture et lecteur remis avant Save-Config
    }
    try { Sync-WrTabKeep -Closing } catch { }   # etape 12r : reglages de l onglet Ecriture mis de cote par la page « Ecrire » (147) rendus avant l enregistrement
    # Etape 12r : enregistrement et question avant l arret de gw : « Non » laisse l operation en cours continuer. Une restauration,
    # elle, est deja arretee (ses reglages temporaires sont retires avant l enregistrement) : la question le dit
    $svUser = ([string]$_.CloseReason -ceq 'UserClosing'); $svKeep = [bool](Test-ConfigUntouched); $hold = $script:CfgHold; $svOk = $true
    if (-not $svKeep) {
        $svOk = [bool](Save-Config)
        if (-not $svOk -and $svUser) {
            $qt = (T "La configuration n'a pas pu être enregistrée dans « {0} » (voir le journal). Quitter quand même ? Les réglages et les calibrations changés depuis le dernier enregistrement seront perdus. Répondez Non pour rester dans l'application le temps que ce fichier soit de nouveau accessible.") -f [System.IO.Path]::GetFileName([string]$script:ConfigFile)
            if ($rsCut) { $qt += ' ' + (T 'La restauration en cours a déjà été arrêtée.') }
            if ((Show-AppMessage $qt 'Greaseweazle Studio' 'YesNo' 'Warning') -ne 'Yes') { try { Sync-WrTabKeep -Cancel } catch { }; $_.Cancel = $true; return }
        }
    }
    $script:GwPortRetry = $null; $script:GwHang = $null; $script:GwHangN = 0; $script:GwHangOff = [bool]$script:GwProc      # 12.15 rc4
    if ($script:GwProc -and -not $script:GwProc.HasExited) {
        try { $script:GwProc.Kill($true) } catch { try { $script:GwProc.Kill() } catch { } }
    }
    Close-PatternFiles   # 12.15 rc3 : table par motif : fichiers temporaires de l ecriture arretee (143)
    # 12.15 : le journal disparait avec la fenetre : un enregistrement rate est dit ici, et la fermeture peut attendre.
    # Configuration non lue au demarrage et rien d enregistre depuis : elle reste telle quelle (Test-ConfigUntouched, 120), et
    # les reglages changes pendant la seance sont dits perdus ; remplacee seulement maintenant : la copie gardee est nommee
    if ($svKeep) {
        if ($svUser) { [void](Show-AppMessage ((T "La configuration « {0} » n'avait pas pu être lue au démarrage : elle est laissée telle quelle et sera relue au prochain lancement. Les réglages changés pendant cette séance ne sont pas enregistrés.") -f [System.IO.Path]::GetFileName([string]$script:ConfigFile)) 'Greaseweazle Studio' 'OK' 'Information') }
    } elseif ($svOk -and $svUser -and $hold -and ($hold.Kept -or $hold.Lost)) { [void](Show-AppMessage ([string]$hold.Line) 'Greaseweazle Studio' 'OK' 'Information') }
    Stop-LibSearch
    if ($script:LibRunspace) { try { $script:LibRunspace.Close(); $script:LibRunspace.Dispose() } catch { } }
    $timer.Stop()
})
# 12.8 (lot 3) : pinceaux, stylos, polices, formats et pictogrammes de l affichage de la qualite liberes avec la fenetre ;
# (lot 4a) vignette et badges de la Bibliotheque
$form.Add_FormClosed({ Clear-QualityGdi; Clear-LibGdi })

# Position du separateur : appliquee une fois la fenetre affichee (taille connue)
$script:PendingSplit = 0
$script:PendingLogVisible = $true
$form.Add_Shown({
    $script:UiReady = $true
    Add-UiMark (T 'démarrage, fenêtre affichée')
    Render-Banner
    Apply-Cues
    Set-LogVisible $script:PendingLogVisible
    if ($script:PendingSplit -gt 0) {
        $max = $split.Height - $split.Panel2MinSize - $split.SplitterWidth
        if ($script:PendingSplit -ge $split.Panel1MinSize -and $script:PendingSplit -le $max) {
            $split.SplitterDistance = $script:PendingSplit
        }
    }
    # 12.15 rc2 (D8-q) : profil de la derniere image et liste de la Bibliotheque (racine reseau possible) faits apres
    # l affichage de la fenetre, par le minuteur principal (Invoke-StartDeferred, 130) : profil au premier tour, boutons
    # d ecriture inactifs jusqu a sa fin ; liste au premier affichage de la page de la Bibliotheque
    $script:LibStartPending = $true
    $script:StartProfilePending = $true
    Set-StartProfileButtons
    # Calibrations d un autre calcul : choix de l utilisateur. 12.11 rc3 (R3) : plus de detection des lecteurs ensuite
    Add-UiMark (T "démarrage, calibrations d'un autre calcul")
    Resolve-OldCalibrations
    Add-UiMark (T 'démarrage, fin')
})
Add-UiMark (T 'démarrage, mise en page')
Fit-ControlText $form
# 12.11 (L9) : onglet Ecriture : controles a la suite de leur libelle ou de la case qui les precede, cadre des options
# avancees selon « Mode expert », lien (Set-WriteTabLayout, 145) ; apres Fit-ControlText, qui fixe la largeur des cases
Set-WriteTabLayout

# --- Demarrage -----------------------------------------------------------------
Add-UiMark (T 'démarrage, réglages par défaut')
Set-Defaults
Add-UiMark (T 'démarrage, configuration')
$loaded = Load-Config
Add-UiMark (T 'démarrage, pages')
Update-TabSet
# 12.12 (interface, lot A) : l application s ouvre sur la Bibliotheque quand son dossier est regle, sinon sur l Accueil ;
# rail accorde a la page
if ($txtLibRoot.Text.Trim()) { $tabs.SelectedTab = $tabL }
Update-NavRail
Update-PageHost
Update-CurveButton ''
Show-PatternStart                                          # 12.15 rc3 (etape 12m) : disquettes qui attendent leur mesure (143)

Append-Log "Greaseweazle Studio v$($script:VersionLabel)"
Append-Log ((T "Répertoire  : {0}") -f "$($script:AppDir)")
if (Test-Path -LiteralPath $script:GwExe) { Append-Log (T 'gw.exe      : trouvé') }
else { Append-Log (T 'gw.exe      : ABSENT - placez ce script dans le répertoire de gw.exe') }
if ($loaded) { Append-Log (T 'Config      : chargée depuis GreaseweazleGUI.json') }
elseif (Test-Path -LiteralPath $script:ConfigFile) { Append-Log (T 'Config      : présente mais non lue, valeurs par défaut') }   # 12.15 : raison dite par Load-Config
else         { Append-Log (T 'Config      : aucune, valeurs par défaut') }
Append-Log ((T "Extraction  : {0}") -f "$($script:TempDir)")
# 12.12 rc9 : entrees d archive extraites lors des seances precedentes supprimees du dossier temporaire (Clear-ZipTemp, 130)
$zipGone = Clear-ZipTemp
if ($zipGone -gt 0) { Append-Log ((T "Dossier temporaire : {0} dossier(s) d'archives extraites lors de séances précédentes supprimé(s).") -f "$zipGone") }
Append-Log ((T "Index       : {0}") -f "$(if ($script:FastIndexOk) { $script:IndexDir } else { (T 'module indisponible, recherche directe') })")
Append-Log ''

Add-UiMark (T 'démarrage, création de la fenêtre')
[void]$form.ShowDialog()
