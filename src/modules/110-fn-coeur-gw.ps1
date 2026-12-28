# ============================== FONCTIONS : COEUR, GW ET DETECTION DES LECTEURS ===

# ============================== COMPARAISON : LOGIQUE ==========================
function Invoke-NextChainStep {
    if ($script:Chain.Count -eq 0) { return }
    $step = $script:Chain.Dequeue()
    try {
        & $step
    } catch {
        $script:Chain.Clear(); $script:WriteQueue.Clear()
        Stop-WriteWarmup
        if ($script:Rep) { Stop-WriteCheck }
        if ($script:PatternPlan) { Remove-PatternFiles }   # 12.15 rc3 : table par motif : echec avant que le controle existe (143)
        if ($script:TargetWritePending) { Complete-TargetWriteMemory $false }   # 12.11 rc8 (R17) : ecriture pour un lecteur cible non gardee (172)
        Append-Log ((T "ERREUR étape : {0}") -f "$($_.Exception.Message)")
        # Etape de calibration en echec : calibration abandonnee, avec l ecriture qu elle devait preceder
        if ($script:Cal) { Stop-PrecompCalib }
        $script:AfterCalib = ''
        if ($txtCmpResult.Text -like ((T 'Comparaison en cours') + '*')) { $txtCmpResult.Text = ((T "ÉCHEC : {0}") -f "$($_.Exception.Message)") }
        if ($script:Restore) { Stop-Restore ((T "erreur interne : {0}") -f "$($_.Exception.Message)") }
        # 12.8 (lot 3a) : mesure de qualite en cours sans analyse : resultat affiche perime
        if ($script:QualView.State -eq 'run' -and $script:QualView.Kind -eq 'measure') { $script:AlignLoop = $false; Set-QualityStale 'error' }
    }
}

# --- Coeur ---------------------------------------------------------------------
function Get-CommonArgs {
    # 12.11 : la liste du bandeau porte l identite du lecteur (le code d une connexion, ou le nom d un lecteur enregistre) ;
    # --drive recoit sa connexion (Get-DriveConn, 112 : un code y rend lui-meme, un nom n atteint jamais gw)
    $a = @("--drive=$(Get-DriveConn ([string]$cmbDrive.Text))")
    if ($txtDev.Text.Trim()) { $a += "--device=$($txtDev.Text.Trim())" }
    return $a
}

function Set-Busy([bool]$busy) {
    # 12.8 (lot 5, D20) : barre alignee sur Get-AppBusy. Pause d une mesure continue de l onglet Qualite (Get-AppBusy
    # 'quality', aucune commande gw) : « Arreter » actif (il arrete la mesure continue) et « Reinitialiser » inactif,
    # comme pendant la mesure ; onglets actifs, comme en 12.7. Entree dans la pause et sortie sans commande gw : le
    # minuteur principal rappelle Set-Busy quand Get-AppBusy ne correspond plus a $script:QualPauseBar
    $loop = (-not $busy) -and (Get-AppBusy) -eq 'quality'
    $script:QualPauseBar = $loop
    # 12.12 rc12 (essai de l utilisateur du 30/11/2026 : « Arreter » de la page « Ecrire » sans effet, lignes de son suivi
    # grisees pendant chaque commande gw) : zone des pages gardee active quand la page « Ecrire » montre l ecriture en
    # cours (Test-WrRunShown, 147 : seul son bouton « Arreter » y est actif) ; $script:PagesBusy : etat repris a chaque
    # changement de page (Update-PagesEnabled)
    # 12.14 : de meme quand la page « Assistant d alignement » montre un de ses controles en cours (Test-AlignAssistShown,
    # 196 : bouton « Arreter » et bandeau de resultat, lu pendant le reglage du lecteur)
    $script:PagesBusy = $busy
    $tabs.Enabled = -not $busy -or [bool](Test-WrRunShown) -or [bool](Test-AlignAssistShown)
    $btnStop.Enabled = $busy -or $loop
    $btnCfgSave.Enabled = -not $busy -and -not $script:Restore
    $btnCfgReset.Enabled = -not $busy -and -not $script:Restore -and -not $loop
}

function Get-AppBusy([switch]$Text) {
    # 12.8 (D20) : test unique « operation en cours » de toutes les entrees qui lancent gw ou changent un reglage en cours
    # d usage. Renvoie '' au repos, sinon la raison du refus : un code (restore, calib, check, warmup, detect, gw, chain,
    # quality), ou avec -Text son libelle dans la langue de l interface (« commande gw », « calibration »...). Ordre : la
    # raison la plus precise d abord ; quality (mesure continue de l onglet Qualite) seulement quand rien d autre ne tourne.
    $k = ''
    if ($script:Restore) { $k = 'restore' }
    elseif ($script:Cal) { $k = 'calib' }
    elseif ($script:Rep) { $k = 'check' }
    elseif ($script:WriteWarm) { $k = 'warmup' }
    elseif ($script:Detect) { $k = 'detect' }
    elseif ($script:GwProc -and -not $script:GwProc.HasExited) { $k = 'gw' }
    elseif ($script:GwPortRetry) { $k = 'gw' }              # 12.11 rc3 (R5) : nouvelle tentative de gw en attente
    elseif ($script:Chain.Count -gt 0) { $k = 'chain' }
    elseif ($script:AlignLoop) { $k = 'quality' }
    if (-not $Text -or -not $k) { return $k }
    switch ($k) {
        'restore' { return (T 'restauration') }
        'calib'   { return (T 'calibration') }
        'check'   { return (T 'contrôle après écriture') }
        'warmup'  { return (T 'préchauffage du lecteur') }
        'detect'  { return (T 'détection des lecteurs') }
        'gw'      { return (T 'commande gw') }
        'chain'   { return (T 'séquence d''étapes') }
        default   { return (T 'mesure continue de la qualité') }
    }
}

function Get-LogColor([string]$line) {
    if ($line -match '^>>>') { return $script:LogColors.cmd }
    # 12.8 (lot 1c, point 1) : mesures par cylindre d une passe de calibration (« erreur-type », « standard error ») :
    # donnees, jamais une erreur (le journal masque ne s ouvre pas pour elles)
    if ($line -match '^\[[^\]]+\] (Mesures de la passe .+ \(valeur écrite -> |Pass .+ measurements \(written value -> )') { return $script:LogColors.dim }
    # 12.8.1 : mesure de la disquette sur l image : lectures par cylindre d une passe (donnees) ; arrets de gw repris,
    # pistes ecartees (« illisibles »), facteur borne, peu determine ou non mesure : reserves, jamais une erreur
    if ($line -match '^\[[^\]]+\] (Mesure sur l''image, passe |Measurement on the image, pass )') { return $script:LogColors.dim }
    if ($line -match '^Mesure sur l''image : (gw s''est arrêté|nouvel arrêt de gw|arrêt de gw annoncé|pistes écartées)|^Measurement on the image: (gw stop|tracks left out)|^\[[^\]]+\] (Optimum à la borne|Marge peu sensible|Facteur non mesuré|Optimum at the|Margin barely|Factor not measured)') { return $script:LogColors.warn }
    # Lignes de synthese du controle apres ecriture : simples comptes par etat (« 0 critique(s) » n est pas une erreur)
    if ($line -match '^(Contrôle complet|Full check|Remesure après réécriture|Re-measure after rewrite)\b') { return $script:LogColors.std }
    # 12.8 (lot 3a) : lignes de qualite, une couleur par niveau. « erreurs » / « errors » du texte de SUPPORT SAIN et
    # « critique(s) non comptee(s) » d un controle sans piste faible ne les font plus passer en rouge (motifs generaux
    # ci-dessous) : etat du support SAIN / A SURVEILLER / CRITIQUE ; score moyen EXCELLENT ou BON / MOYEN / MAUVAIS ;
    # bilan du controle apres ecriture sans piste faible
    # 12.10 (lot 1, I-5) : verdict neutre du controle (pistes encore faibles apres reecriture) rouge par son propre motif,
    # sans « support fatigue » ; libelles neutres « non distingues » (plafond, besoin, courbe adaptee) en orange, comme
    # les libelles « probablement fatigue » qu ils remplacent
    # 12.12 finale (essai de l utilisateur du 01/12/2026) : bilan sain suivi d un conseil (« -> », Complete-WriteCheck, 170) :
    # contenu non verifie ou illisible (Get-ContentVerdict, niveau 3) en rouge ; disquette deconseillee pour le lecteur cible
    # (Get-TargetStrictText, Get-TargetAsymWarn, niveau 2) en orange, comme la barre d etat et la carte de l onglet Qualite
    # (il etait vert). Ligne a part du critere renforce satisfait (« aucune erreur comptee ») : texte courant (le motif general
    # « ERREUR », sans casse, la mettait en rouge)
    # 12.15 rc3 : bilan aux pistes saines dont des pistes du flux prepare restent non verifiees (Get-PatternOpenText, 143,
    # niveau 3) : en rouge, avec ou sans conseil a la suite (il etait vert)
    if ($line -match '^(CONTRÔLE APRÈS ÉCRITURE : \d+/\d+ pistes saines|POST-WRITE CHECK: \d+/\d+ healthy tracks)\b.*(piste\(s\) écrites par le flux préparé non vérifiées|track\(s\) written from the prepared flux not verified)') { return $script:LogColors.err }
    if ($line -match '^(CONTRÔLE APRÈS ÉCRITURE : \d+/\d+ pistes saines|POST-WRITE CHECK: \d+/\d+ healthy tracks)\b.*  ->  ') {
        if ($line -match 'ILLISIBLE|UNREADABLE|vérification de gw sera gardée|gw verification will be kept') { return $script:LogColors.err }
        return $script:LogColors.warn
    }
    if ($line -match '^(Écriture pour le lecteur cible .+ : aucune erreur comptée sur les pistes|Write for the target drive .+: no error counted on the tracks)') { return $script:LogColors.std }
    if ($line -match '^(Mesure : SUPPORT SAIN|Measurement: MEDIA HEALTHY)\b|^(Mesure : score(?: moyen)?|Measurement: (?:average )?score) \d+ \((EXCELLENT|BON|GOOD)\)|^(CONTRÔLE APRÈS ÉCRITURE : \d+/\d+ pistes saines|POST-WRITE CHECK: \d+/\d+ healthy tracks)') { return $script:LogColors.ok }
    if ($line -match '^(Mesure : SUPPORT À SURVEILLER|Measurement: MEDIA TO WATCH|Mesure : AUCUNE PISTE FORMATÉE RECONNUE|Measurement: NO FORMATTED TRACK RECOGNISED)\b|^(Mesure : score(?: moyen)?|Measurement: (?:average )?score) \d+ \((MOYEN|AVERAGE)\)') { return $script:LogColors.warn }
    if ($line -match '^(Mesure : SUPPORT CRITIQUE|Measurement: MEDIA CRITICAL)\b|^(Mesure : score(?: moyen)?|Measurement: (?:average )?score) \d+ \((MAUVAIS|POOR)\)') { return $script:LogColors.err }
    if ($line -match 'FATAL|ERREUR|ERROR|ECHEC|ÉCHEC|FAILED|Command Failed|Write ?Protect|CRITIQUE|CRITICAL|ILLISIBLE|UNREADABLE|introuvable|not found|code retour : [1-9]|exit code: [1-9]|support fatigué|worn media|encore faible\(s\) après|still weak after|réécriture automatique non lancée|automatic rewrite not started|RESTAURATION ÉCHOUÉE|RESTORE FAILED') { return $script:LogColors.err }
    if ($line -match 'Verify Failure|Retry #|nécessité de nouveaux essais|needed retries|À SURVEILLER|TO WATCH|marginal|DIFF[EÉ]RENT|Interrompu|Interrupted|aborted|non applicable|not applicable|réécriture automatique désactivée|automatic rewrite disabled|Aucune réécriture automatique|No automatic rewrite|non convergée|not converged|NON CONVERGÉE|NOT CONVERGED|Valeurs peu fiables|Unreliable values|Écart à la courbe|Deviation from the curve|Giving up|zone instable|unstable zone|non jugée|not judged|probablement fatigué|probably worn|non distingués|not distinguished') { return $script:LogColors.warn }
    if ($line -match 'All tracks verified|code retour : 0|exit code: 0|SAIN|HEALTHY|IDENTIQUE|IDENTICAL|EXCELLENT|aucune piste n|no track needed|RESTAURATION RÉUSSIE|RESTORE SUCCEEDED') { return $script:LogColors.ok }
    if ($line -match '^T\d+\.\d+\b[^:]*:') { return $script:LogColors.dim }
    return $script:LogColors.std
}

function Test-LogKeepRaw([string]$line) {
    # 12.15 rc2 (D3) : ligne de gw ($raw d Append-Log) gardee pour l export d un journal tronque : commande (« >>> gw ») et
    # erreurs de gw 1.23 vues dans ses journaux (liste tiree des journaux, pas d une liste officielle de gw) ; la sortie
    # ordinaire (une ligne par piste) ne l est pas. Une ligne qui porte « Error » ailleurs (nom de fichier) est gardee aussi
    if (-not $line) { return $false }
    if ($line.StartsWith('>>> gw', [System.StringComparison]::Ordinal)) { return $true }
    return ($line -cmatch 'Command Failed|FATAL|Failed to verify|Verify Failure|Retry #|Error')
}

function Append-Log([string]$text, [bool]$raw = $false) {
    # 12.12 : lignes de l application gardees a part pour l export ($script:LogKept, 540 : @{ P ; L }, les LogKeptMax
    # dernieres ; P : position du debut de la ligne dans le journal entier, $script:LogPos, comptee comme les caracteres
    # retires de Limit-LogText). $raw : sortie de gw (Read-GwOutput) et ligne « >>> » de ses commandes (Start-Gw) ; 12.15 rc2
    # (D3) : seules la ligne « >>> gw » et les erreurs de gw en sont gardees (Test-LogKeepRaw), les lignes « <<< » de fin de
    # commande le sont toutes (ecrites sans $raw). Une ligne gardee dont la position est sous $script:LogCut.N a ete retiree
    # de l affichage : Export-LogFile la reecrit en tete du fichier. Au-dela de LogKeptMax lignes gardees, les plus
    # anciennes sont oubliees : leur position reste dans $script:LogKeptLost (540), pour que l export dise combien manquent.
    # Journal vide (« Vider », demarrage) : tout repart de zero. Sans $script:LogKept (tests qui ne chargent pas 540) : rien
    # n est garde
    $kp = $script:LogKept
    if ($null -ne $kp -and $txtLog.TextLength -eq 0) { $kp.Clear(); if ($null -ne $script:LogKeptLost) { $script:LogKeptLost.Clear() }; $script:LogPos = [long]0; if ($script:LogCut) { $script:LogCut.N = 0; $script:LogCut.Mark = '' } }
    foreach ($line in ($text -split "`r?`n")) {
        $c = Get-LogColor $line
        if ($null -ne $kp) {
            if ($line -and (-not $raw -or (Test-LogKeepRaw $line))) {
                $kp.Add(@{ P = [long]$script:LogPos; L = $line })
                $over = $kp.Count - [int]$script:LogKeptMax
                if ($over -gt 0) {
                    if ($null -ne $script:LogKeptLost) { for ($i = 0; $i -lt $over; $i++) { $script:LogKeptLost.Add([long]$kp[$i].P) } }
                    $kp.RemoveRange(0, $over)
                }
            }
            $script:LogPos = [long]$script:LogPos + $line.Length + 1
        }
        $txtLog.SelectionStart = $txtLog.TextLength; $txtLog.SelectionLength = 0
        $txtLog.SelectionColor = $c
        $txtLog.AppendText($line + "`n")
        if ($c -eq $script:LogColors.err -and $split.Panel2Collapsed) { Set-LogVisible $true }
    }
    # 12.11 : journal borne par Limit-LogText : debut retire a une fin de ligne, marque de troncature en premiere ligne
    # (avant : au-dela de 400 000 caracteres, les 150 000 premiers retires sans trace, une ligne coupee en son milieu)
    Limit-LogText
    $txtLog.SelectionStart = $txtLog.TextLength
    $txtLog.ScrollToCaret()
}

function Add-UiTiming([string]$what, [double]$ms, [string]$detail = '') {
    # 12.12 (vitesse) : duree d une action de l interface au journal, pour savoir ou part le temps quand la fenetre fige.
    # Seulement quand la case « Chrono » du bandeau est cochee (elle ajoute deja --time aux commandes gw), et a partir de
    # UiTimingMinMs (100 ms sans cette constante) : rien sinon, ni dans les tests (case absente)
    if (-not $chkTime -or -not $chkTime.Checked) { return }
    $min = if ([double]$script:UiTimingMinMs -gt 0) { [double]$script:UiTimingMinMs } else { 100.0 }
    if ($ms -lt $min) { return }
    $d = if ($detail) { ' (' + $detail + ')' } else { '' }
    Append-Log ((T 'Durée : {0}, {1} s{2}') -f $what, (Format-UiNum ($ms / 1000.0) '0.00'), $d)
}

function Add-UiMark([string]$name) {
    # 12.13 : repere d etape pour le detecteur de blocage de la fenetre (600) : nom de l etape qui commence et instant.
    # Quand la fenetre n a pas repondu, la ligne « fenêtre sans réponse » dit la part de chaque etape (Get-UiMarkText).
    # Appele par « if ($null -ne $script:UiMarks) { Add-UiMark ... } » : la liste n existe que dans l application (600),
    # rien dans les tests. Liste videe a chaque battement du detecteur, 200 reperes au plus
    if ($null -eq $script:UiMarks -or $null -eq $script:UiClock -or $script:UiMarks.Count -ge 200) { return }
    $script:UiMarks.Add(@{ N = $name; T = [double]$script:UiClock.Elapsed.TotalMilliseconds })
}

function Get-UiMarkText([double]$fromMs, [double]$toMs, $marks) {
    # 12.13 : detail d une duree sans reponse, de $fromMs a $toMs (ms de l horloge des reperes) : temps passe depuis le
    # debut de chaque etape reperee (Add-UiMark) jusqu a la suivante, etapes de meme nom additionnees, dans l ordre ou
    # elles ont commence ; avant le premier repere : « autre ». Parts de UiTimingMinMs au moins (100 ms sans cette
    # constante). Sans repere dans l intervalle, ou sans part a montrer : ''
    $ms = @(@($marks) | Where-Object { $_ -and [double]$_.T -ge $fromMs -and [double]$_.T -le $toMs })
    if ($ms.Count -eq 0) { return '' }
    $min = if ([double]$script:UiTimingMinMs -gt 0) { [double]$script:UiTimingMinMs } else { 100.0 }
    $acc = [ordered]@{}
    $acc[(T 'autre')] = [double]$ms[0].T - $fromMs
    for ($i = 0; $i -lt $ms.Count; $i++) {
        $end = if ($i + 1 -lt $ms.Count) { [double]$ms[$i + 1].T } else { $toMs }
        $n = [string]$ms[$i].N
        $acc[$n] = $(if ($acc.Contains($n)) { [double]$acc[$n] } else { 0.0 }) + ($end - [double]$ms[$i].T)
    }
    $parts = @(foreach ($k in @($acc.Keys)) { if ([double]$acc[$k] -ge $min) { '{0} {1} s' -f $k, (Format-UiNum ([double]$acc[$k] / 1000.0) '0.00') } })
    if ($parts.Count -eq 0) { return '' }
    return ((T 'par étape : {0}') -f ($parts -join (T ' ; ')))
}

function Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') {
    # 12.7 : boite de message du code nouveau ou modifie depuis la 12.7 : message ecrit dans le journal, puis affiche. Point
    # unique que les fins de test redefinissent (message enregistre sans affichage : aucune boite modale sur le bureau
    # pendant un banc). Renvoie le DialogResult de la boite.
    Append-Log $text
    return [System.Windows.Forms.MessageBox]::Show($text, $title, $buttons, $icon)
}

function Get-SpecCount([string]$spec) {
    $n = 0
    foreach ($part in ($spec -split ',')) {
        if ($part -match '^(\d+)-(\d+)$') { $n += [int]$Matches[2] - [int]$Matches[1] + 1 }
        elseif ($part -match '^\d+$') { $n++ }
    }
    return $n
}

function Start-Progress([string]$verb, [string[]]$gwArgs = $null) {
    $script:ProgOp = $verb; $script:ProgTotal = 0
    $script:ProgSeen = New-Object 'System.Collections.Generic.HashSet[string]'
    # 12.11 : etat de la commande remis a zero (progression par piste) ; une commande suit : etat de fin de sequence en
    # attente annule (calibration puis ecriture, Set-SeqEnd), commande comptee dans la sequence (Update-SeqEnd)
    $script:ProgHead = ''; $script:ProgKey = ''; $script:ProgRetry = ''; $script:ProgDone = 0
    $script:ProgDirty = $false; $script:ProgFailed = $false
    # 12.16 : effacements et ecritures lances (SeqWrites), remis a zero au debut d une operation (aucune commande comptee), sauf
    # pour la relance d un effacement bloque, qui a pu effacer sa piste
    if ([int]$script:SeqCmds -le 0 -and [int]$script:GwHangN -le 0) { $script:SeqWrites = 0 }
    if ($gwArgs -and $gwArgs.Count -gt 0 -and @('erase', 'write') -ccontains ([string]$gwArgs[0] -split ' ')[0]) { $script:SeqWrites = 1 + [int]$script:SeqWrites }
    $script:SeqEnd = $null; $script:SeqCmds = 1 + [int]$script:SeqCmds
    # 12.11 : poids de la commande dans le plan de l etape en cours (New-ProgPlan), d apres ses arguments ; second parametre
    # absent (appels a un argument, lecture de prechauffage, detection des lecteurs) : commande hors de tout plan
    $script:ProgCmd = $null
    if ($script:ProgPlan -and $gwArgs -and $gwArgs.Count -gt 0) {
        $pc = Get-GwCmdUnits $gwArgs
        # 12.11 (L11) : commande prevue dont le plan estime les pistes, absentes de ses arguments (New-ProgPlan, $tracks :
        # ecriture d une image sans c= dans --tracks) : poids de l estimation, corrige par l annonce de gw (Update-Progress)
        $pe = if ([int]$script:ProgPlan.Got -lt @($script:ProgPlan.Cmds).Count) { @($script:ProgPlan.Cmds)[[int]$script:ProgPlan.Got] } else { $null }
        if ($pe -and $pe.Est -and [int]$pc.Tracks -le 0 -and [double]$pc.Per -gt 0) { $pc = Get-GwCmdUnits $gwArgs ([int]$pe.Tracks); $pc.Est = $true }
        $script:ProgCmd = $pc; $script:ProgPlan.Got = 1 + [int]$script:ProgPlan.Got
    }
    $stOp.Text = ((T "{0} en cours...") -f "$verb"); $stTrack.Text = ''; $stOp.Image = $script:StIcons.run
    $stBar.Style = 'Marquee'; $stBar.Visible = $true
}

function Update-Progress([string]$line, [switch]$Defer) {
    # Nettoyage des tetes (Start-HeadClean) : « Pass N: ... » a la fin de chaque passe (passes faites) ; une ligne de passe
    # interrompue par « Command Failed » et les autres lignes sont gardees pour le bilan (Complete-HeadClean)
    if ($script:CleanRun) {
        if ($line -match '^Pass (\d+):') {
            $pn = [int]$Matches[1]
            if ($line -notmatch 'Command Failed|FATAL') { $script:CleanRun.Done = [math]::Max([int]$script:CleanRun.Done, $pn + 1); return }
        }
        $script:CleanRun.Lines.Add($line)
        return
    }
    # 12.11 : etat de la commande d apres la seule lecture de la ligne (Get-GwLineInfo), sans toucher a l interface ;
    # affichage par Show-GwProgress : aussitot, ou une fois par lot de lignes avec -Defer (Read-GwOutput). ProgTotal et
    # ProgSeen gardent leur sens (regle de fin d une commande, 600) ; l annonce « Converting » donne aussi un total, que
    # la regle de fin ne compte pas (Get-EndRuleTotal)
    $i = Get-GwLineInfo $line
    if ($null -ne $i) {
        if ($i.Kind -eq 'head') {
            $script:ProgHead = [string]$i.Verb; $script:ProgTotal = [int]$i.Total
            # Commande d un plan dont les arguments ne donnaient pas les pistes (--tracks=h=0, ou pas de --tracks) : poids
            # complete par l annonce de gw, dans la commande et dans le total du plan si elle y etait prevue. 12.11 (L11) :
            # pistes estimees par le plan (Est, Start-Progress) : poids corrige de l ecart entre l annonce et l estimation
            $pc = $script:ProgCmd
            if ($pc -and ([int]$pc.Tracks -le 0 -or $pc.Est) -and [int]$i.Total -gt 0 -and [double]$pc.Per -gt 0) {
                $add = ([int]$i.Total - [int]$pc.Tracks) * [double]$pc.Per
                $pc.Tracks = [int]$i.Total; $pc.Units = [double]$pc.Units + $add; $pc.Est = $false
                if ($script:ProgPlan -and [int]$script:ProgPlan.Got -le @($script:ProgPlan.Cmds).Count) { $script:ProgPlan.Units = [double]$script:ProgPlan.Units + $add }
            }
        } else {
            [void]$script:ProgSeen.Add([string]$i.Key)
            $script:ProgKey = [string]$i.Key; $script:ProgRetry = [string]$i.Retry
            # Pistes terminees : gw read et gw convert impriment la ligne apres la piste, gw write et gw erase avant de
            # l ecrire ou de l effacer (piste commencee, non finie) ; jamais decroissant pendant une commande
            $d = $script:ProgSeen.Count; if ([string]$i.Op -ne 'read') { $d-- }
            if ($d -gt [int]$script:ProgDone) { $script:ProgDone = $d }
        }
        $script:ProgDirty = $true
    }
    if (-not $Defer) { Show-GwProgress }
}

function Stop-Progress([int]$code, [bool]$failed = $false) {
    # Etape 12r : $failed, commande incomplete avec le code 0 (Get-GwEndRule : « Command Failed ») : echec, comme un code non nul
    $stBar.Style = 'Continuous'
    # 12.11 : fin de la commande. Echec garde pour la fin de sequence (Update-SeqEnd ne remplace pas « ... en echec ») ;
    # poids de la commande credite au plan de l etape : entier avec le code 0, sinon sa part fixe et ses pistes terminees.
    # Second appel pour la detection des lecteurs (600) : plus de poids a crediter
    $script:ProgFailed = ($code -ne 0 -or $failed)
    $pc = $script:ProgCmd; $script:ProgCmd = $null
    if ($pc -and $script:ProgPlan) {
        $u = [double]$pc.Fixed + (Get-GwProgress).Done * [double]$pc.Per
        if (-not $script:ProgFailed -and $u -lt [double]$pc.Units) { $u = [double]$pc.Units }
        $script:ProgPlan.Done = [double]$script:ProgPlan.Done + $u
    }
    if ($code -eq 0 -and $failed) {
        $stOp.Text = ((T "{0} en échec, voir le journal  -  {1}") -f "$($script:ProgOp)", "$(Get-Date -Format 'HH:mm:ss')"); $stOp.Image = $script:StIcons.err
    } elseif ($code -eq 0) {
        # 12.11 : commande terminee, la derniere piste vue est finie : pistes terminees = pistes vues (« (82/82, 100 %) »
        # apres une ecriture ou un effacement complets ; image plus courte que l annonce : compte reel, barre pleine)
        if ($script:ProgSeen -and $script:ProgSeen.Count -gt [int]$script:ProgDone) { $script:ProgDone = $script:ProgSeen.Count; $script:ProgDirty = $true }
        Show-GwProgress
        if ($script:ProgTotal -gt 0) { $stBar.Value = $stBar.Maximum }
        $stOp.Text = ((T "{0} terminé(e)  -  {1}") -f "$($script:ProgOp)", "$(Get-Date -Format 'HH:mm:ss')"); $stOp.Image = $script:StIcons.ok
    } else {
        $stOp.Text = ((T "{0} en échec (code {1})  -  {2}") -f "$($script:ProgOp)", "$code", "$(Get-Date -Format 'HH:mm:ss')"); $stOp.Image = $script:StIcons.err
    }
    $stBar.Visible = (-not $script:ProgFailed -and $script:ProgTotal -gt 0)
}

function Reset-GwSequence {
    # gw n a pas pu etre lance : la sequence en cours (ecriture controlee, calibration, comparaison)
    # est abandonnee, sinon le prochain gw termine avec le code 0 reprendrait ses etapes, ecritures comprises.
    $script:Chain.Clear(); $script:WriteQueue.Clear(); $script:Detect = $null; $script:GwPortRetry = $null   # 12.11 rc3 (R5)
    # 12.15 rc4 : surveillant des effacements : compte des relances a zero ; un gw encore en cours ne sera pas relance
    $script:GwHangN = $(if ($script:GwProc) { [int]$script:GwHangMax } else { 0 })
    Stop-WriteWarmup
    # 12.15 rc4 : relance venue trop tard pendant une restauration : cause exacte d abord, comme le minuteur (600), sauf si le
    # controle a deja un bilan (il l ecrira dans le rapport)
    if ($script:GwHangMsg -and $script:Restore -and -not ($script:Rep -and $script:Rep.Round -gt 0)) { Stop-Restore $(if ($script:GwHangWhy) { [string]$script:GwHangWhy } else { (T 'gw ne répondait plus pendant un effacement') }) }
    if ($script:Rep) { Stop-WriteCheck }
    if ($script:PatternPlan) { Remove-PatternFiles }   # 12.15 rc3 : table par motif (143)
    if ($script:TargetWritePending) { Complete-TargetWriteMemory $false }   # 12.11 rc8 (R17) : ecriture pour un lecteur cible non gardee (172)
    # 12.11 rc4 (R5, partie 2, relecture) : StopBy 'launch' : cause dite par le message d interruption (Get-CalibStopCause,
    # 270), que l etat de la commande gw precedente (code retour, commande incomplete) ne doit pas remplacer
    if ($script:Cal) { $script:Cal.StopBy = 'launch'; Stop-PrecompCalib -GwError }       # 12.8 (VAL01) : passe du nouvel essai : jugement garde
    if ($txtCmpResult.Text -like ((T 'Comparaison en cours') + '*')) { $txtCmpResult.Text = ((T "ÉCHEC : {0}") -f (T 'gw n''a pas pu être lancé.')) }
    if ($script:Restore) { Stop-Restore $(if ($script:GwHangMsg -and $script:GwHangWhy) { [string]$script:GwHangWhy } elseif ($script:GwHangMsg) { (T 'gw ne répondait plus pendant un effacement') } else { (T 'gw n''a pas pu être lancé') }) }   # 12.15 rc4 : relance venue trop tard
    # 12.8 (lot 3a) : mesure de qualite sans lecture : erreur gw, resultat affiche perime
    if ($script:QualView.State -eq 'run' -and $script:QualView.Kind -eq 'measure') { $script:AlignLoop = $false; $script:AlignNextAt = $null; Set-QualityStale 'gwerror' }
}

function Test-GwPortRetry([int]$code) {
    # 12.11 rc3 (R5, partie 1) : fin d une commande gw, appele par le minuteur principal (600) apres la lecture de sa sortie.
    # gw n a pas pu ouvrir le port du Greaseweazle (« could not open port », Read-GwOutput) : la commande n a rien lu ni
    # ecrit. Premiere fois : une seule nouvelle tentative de la meme commande apres GwPortRetryMs, posee ici et lancee par le
    # minuteur (Invoke-GwPortRetry : aucune attente sur le fil de l interface) ; la fin de la commande n est pas traitee
    # (sequence, chaine et operation gardees) : $true. Seconde fois de suite : cause et etape atteinte au journal, puis la
    # regle commune arrete la sequence : $false. Toute autre fin, et la detection des lecteurs (regle propre,
    # Complete-DriveProbe) : $false, rien n est touche
    # 12.15 rc4 : « Arreter » ou fermeture deja demandes (GwHangOff), fin de gw vue ensuite : rien n est relance
    if ($code -eq 0 -or -not $script:GwPortLost -or $script:Detect -or $script:GwHangOff) { return $false }
    $cmd = 'gw ' + (@($script:GwLastArgs) -join ' ')
    if ($script:GwPortRetried) {
        $step = if ($script:Cal -and $lblWCal.Visible -and [string]$lblWCal.Text) { ([string]$lblWCal.Text) + (T ' ; ') + $cmd } else { $cmd }
        # Etape 12q : disquette d origine en partie effacee : sans « relancez » (Get-RestoreLostText, 300, dit quoi faire)
        # 12.16 : de meme quand elle est deja ecrite ou calibree, sans piste a retablir connue : que faire, dit ici (Get-RestoreOrigEraseText)
        $ol = [bool]($script:Restore -and $script:Restore.OnOriginal -and (Get-RestoreLostText)); $oe = ''
        if (-not $ol -and $script:Restore) { $oe = [string](Get-RestoreOrigEraseText ' ') }
        Append-Log ($(if ($ol -or $oe) { (T "ERREUR : Greaseweazle déconnecté : gw n'a pas pu ouvrir son port, ni à la commande ni à la nouvelle tentative. Vérifiez le câble USB, le concentrateur USB et l'alimentation des lecteurs. Étape atteinte : {0}") } else { (T "ERREUR : Greaseweazle déconnecté : gw n'a pas pu ouvrir son port, ni à la commande ni à la nouvelle tentative. Vérifiez le câble USB, le concentrateur USB et l'alimentation des lecteurs, puis relancez l'opération. Étape atteinte : {0}") }) -f "$step")
        if ($oe) { Append-Log $oe }
        # Corrections de relecture : lecture de prechauffage (GwSoft) comprise : la regle commune arrete la sequence, au lieu
        # de passer a l etape suivante, qui se heurterait au meme port. 12.15 rc4 (etape 12p) : sauf la relecture des pistes en
        # erreur d une mesure (AlignReread, 190) : sa premiere lecture est complete, la suite donne le verdict de celle-ci, avec
        # la cause (Invoke-AlignRereadStep : aucune autre commande gw n est lancee apres un echec)
        if (-not $script:AlignReread) { $script:GwSoft = $false }
        return $false
    }
    $el = if ($script:GwStart -is [datetime]) { [math]::Round(((Get-Date) - $script:GwStart).TotalSeconds, 1) } else { 0 }
    Append-Log ((T "<<< Terminé (code retour : {0}, {1} s, {2} ligne(s) reçues)") -f "$code", "$el", "$($script:GwLines)")   # 12.15 rc2 (D3) : gardee, comme a la fin ordinaire (600)
    Append-Log ((T "gw n'a pas pu ouvrir le port du Greaseweazle (carte déconnectée ou réinitialisée ?) : rien n'a été lu ni écrit. Nouvelle tentative de la même commande dans {0} s.") -f "$([math]::Round([double]$script:GwPortRetryMs / 1000, 0))")
    $er = [bool]$script:GwIsErase
    Undo-GwCommand
    $script:GwPortRetry = @{ Args = [string[]]@($script:GwLastArgs); Soft = [bool]$script:GwLastSoft; At = (Get-Date).AddMilliseconds([double]$script:GwPortRetryMs); Code = $code }
    # 12.15 rc4 (etape 12p) : effacement en attente de sa nouvelle tentative : « Arreter » dit que des pistes sont vierges
    # (Get-WriteStopEraseText, 170) s il y en a deja, et la mesure garde la phase « effacement » (Update-CalibProgress, 270).
    # Etape 12r : toujours : sans piste effacee, « Arreter » dit que rien ne l est
    if ($er) { $script:GwIsErase = $true }
    # 12.15 rc4 : port perdu par un effacement deja relance apres un blocage : memes gardes que cette relance
    if ([int]$script:GwHangN -gt 0) { Add-GwHangGuard $script:GwPortRetry $null }
    return $true
}

function Undo-GwCommand {
    # Commande gw finie qui va etre relancee (Test-GwPortRetry ; 12.15 rc4 : Test-GwHangEnd) : sa fin n est pas traitee.
    # Suivi de la commande defait comme a une fin ordinaire, sans activite du lecteur (moteur arrete) ; commande decomptee
    # du plan de l etape, que Start-Progress recompte a la relance ; corrections de relecture : de meme du compte des
    # commandes de la sequence (SeqCmds : une commande isolee relancee garde l affichage d une commande isolee, Update-SeqEnd),
    # et code retour garde pour la barre d etat si « Arreter » abandonne la tentative (540)
    $script:GwProc = $null; $script:GwDriveKey = $null; $script:GwIsWrite = $false; $script:GwIsErase = $false
    $script:OutStdoutReader = $null; $script:OutStderrReader = $null; $script:OutStdoutTask = $null; $script:OutStderrTask = $null
    if ($script:ProgCmd -and $script:ProgPlan -and [int]$script:ProgPlan.Got -gt 0) { $script:ProgPlan.Got = [int]$script:ProgPlan.Got - 1 }
    if ([int]$script:SeqCmds -gt 0) { $script:SeqCmds = [int]$script:SeqCmds - 1 }
    $script:GwHang = $null
}

function Invoke-GwPortRetry {
    # 12.11 rc3 (R5) : nouvelle tentative posee par Test-GwPortRetry, lancee par le minuteur principal (600) a son heure,
    # aucun gw en cours. Une seule : GwPortRetried pose apres Start-Gw, qui le remet a faux
    # 12.15 rc4 : aussi relance d un effacement qui ne repondait plus (Hang, Test-GwHangEnd) : rien n est relance si l operation a
    # ete abandonnee depuis l arret (etapes ou file changees, autre commande gw lancee), ni trop tard (GwHangLateSec), ni apres un
    # recul de l horloge (le temps passe n est plus connu ; le minuteur, 600, n attend pas alors l heure prevue) ; Fresh :
    # premiere tentative apres un blocage, une reprise de port reste possible ensuite. Etape 12u : l annulation dit sa vraie
    # raison (veille, ou heure de l ordinateur changee) d apres un compteur du systeme (Tick, Get-GwTick)
    $r = $script:GwPortRetry; $script:GwPortRetry = $null
    if (-not $r) { return }
    $disk = ''
    if ($r.Hang -or (Test-WriteErased)) { $disk = [string](Get-WriteStopEraseText) }      # avant que la file soit videe
    if ($r.Hang) {
        $orphan = ([int]$r.Chain -ne $script:Chain.Count -or [int]$r.Queue -ne $script:WriteQueue.Count -or $r.Start -ne $script:GwStart)
        $dt = ((Get-Date) - $r.From).TotalSeconds
        # Etape 12u : l heure a change : recul, ou avance que le compteur du systeme ne confirme pas
        $clk = ($dt -lt -5)
        if (-not $clk -and $null -ne $r.Tick -and $dt -gt [double]$script:GwHangLateSec) { $clk = ((Get-GwTick) - [double]$r.Tick) -le [double]$script:GwHangLateSec }
        if ($orphan -or $dt -gt [double]$script:GwHangLateSec -or $dt -lt -5) {
            $script:GwHangN = 0
            if ($orphan) { Append-Log (T "Relance de l'effacement annulée : l'opération a été abandonnée entre-temps.") }
            else {
                # Etape 12q : disquette d origine d une restauration en partie effacee : ni « relancez l operation », ni l etat
                # general, mais les pistes a retablir et ce qu il faut faire (Get-RestoreLostText, 300). 12.16 : deja ecrite ou
                # calibree, sans piste a retablir connue : etat general, puis que faire, comme Test-GwHangEnd
                $lost = [string](Get-GwHangOrigText)
                if (-not $lost -and $script:Restore) { $lost = [string](Get-RestoreOrigEraseText "`n`n"); if ($lost) { $lost = [string](Get-GwHangDiskText) + "`n`n" + $lost } }
                if ($lost) { $script:GwHangMsg = $(if ($clk) { (T "Relance de l'effacement annulée : l'heure de l'ordinateur a changé pendant l'attente.") } else { (T "Relance de l'effacement annulée : trop de temps a passé depuis l'arrêt de gw (ordinateur en veille ?).") }) + "`n`n" + $lost }
                else { $script:GwHangMsg = $(if ($clk) { (T "Relance de l'effacement annulée : l'heure de l'ordinateur a changé pendant l'attente. Vérifiez la disquette, puis relancez l'opération.") } else { (T "Relance de l'effacement annulée : trop de temps a passé depuis l'arrêt de gw (ordinateur en veille ?). Vérifiez la disquette, puis relancez l'opération.") }) + "`n`n" + (Get-GwHangDiskText) }
                Reset-GwSequence
            }
            # Abandon par une autre operation, qui tourne encore : son affichage n est pas touche
            if (-not $orphan -or -not (Get-AppBusy)) { Stop-Progress ([int]$r.Code); Set-Busy $false }
            return
        }
    }
    Start-Gw ([string[]]$r.Args) -Soft:([bool]$r.Soft)
    $script:GwPortRetried = -not $r.Fresh
    if (-not $script:GwProc) {
        # gw pas relance (cause dite par Start-Gw, sequence videe) : etat de la disquette, et barre de boutons rendue si
        # Start-Gw ne l a pas fait (gw.exe introuvable, partage reseau perdu par exemple). Etape 12p : reprise de port comprise
        if ($disk) { Append-Log $disk }
        if ($btnStop.Enabled) { Stop-Progress ([int]$r.Code); Set-Busy $false }
        # Relecture des pistes en erreur d une mesure (AlignReread, 190) : verdict de la premiere lecture, avec la cause, comme
        # Invoke-AlignRereadStep ; sans cela, son etat restait pose et une lecture de prechauffage passait pour elle
        if ($script:AlignReread) { $script:AlignReread.Fault = (T 'gw n''a pas pu être lancé'); Invoke-AlignAnalysis }
    }
}

function Start-DriveDetect {
    # Carte « Tester le Greaseweazle » (540), seule a lancer une detection depuis la 12.11 rc3 (R3 : plus de detection
    # au demarrage) : toutes les connexions, celle du lecteur du bandeau d abord ; diagnostic seulement (Complete-DriveDetect)
    if (-not (Test-Path -LiteralPath $script:GwExe)) { return }
    if (Get-AppBusy) { return }                           # 12.8 (D20) : aussi pendant un prechauffage ou la mesure continue
    $cur = Get-DriveConn ([string]$cmbDrive.Text)         # 12.11 : la detection sonde des connexions (celle du lecteur du bandeau d abord)
    $order = @(@($cur) + @($script:DriveIds | Where-Object { $_ -ne $cur }) | Where-Object { $_ })
    $script:Detect = @{ Queue = (New-Object System.Collections.Queue); Found = @(); Tried = @(); Cur = $cur; Drive = '' }
    foreach ($d in $order) { $script:Detect.Queue.Enqueue($d) }
    Append-Log ((T "Détection des lecteurs : recherche de la piste 0 sur {0} (gw seek : la tête se déplace, sans rotation ni écriture).") -f "$($order -join ', ')")
    Invoke-DriveProbe
}

function Invoke-DriveProbe {
    $dt = $script:Detect
    if (-not $dt) { return }
    if ($dt.Queue.Count -eq 0) { Complete-DriveDetect; return }
    $d = [string]$dt.Queue.Dequeue(); $dt.Drive = $d; $dt.Tried += $d
    $script:GwCapture = New-Object System.Collections.Generic.List[string]
    $a = @('seek', "--drive=$d")
    if ($txtDev.Text.Trim()) { $a += "--device=$($txtDev.Text.Trim())" }
    $a += '0'
    Start-Gw $a
}

function Complete-DriveProbe([int]$code) {
    # Fin d un gw seek de la detection (appele par le timer, quel que soit le code retour)
    $dt = $script:Detect
    if (-not $dt) { return }
    $lines = @(); if ($script:GwCapture) { $lines = @($script:GwCapture) }
    $script:GwCapture = $null
    $txt = $lines -join "`n"
    if ($code -eq 0 -and $txt -notmatch 'Command Failed|FATAL|Track ?0') {
        $dt.Found += $dt.Drive
    } elseif ($txt -match 'Invalid unit number') {
        # Firmware ACK_BAD_UNIT : ligne de selection non cablee sur cette carte (V4 Slim, F7 Slim, F1 de base, F7 v1)
        Append-Log ((T "Lecteur {0} : non pris en charge par cette carte (ligne de sélection absente).") -f "$($dt.Drive)")
    } elseif ($txt -notmatch 'Track 0 not found|Track0 signal') {
        # Erreur sans rapport avec le lecteur (carte absente, port occupe...) : detection abandonnee, cause en clair
        $why = (@($lines | Where-Object { $_.Trim() } | Select-Object -Last 2) -join ' / ') -replace 'FATAL ERROR:?|Command Failed:?', '' -replace '\*', ''
        Append-Log ((T "Détection des lecteurs interrompue : {0}") -f "$($why.Trim())")
        if ($dt.Found.Count -gt 0) { Complete-DriveDetect } else { $script:Detect = $null }
        return
    }
    Invoke-DriveProbe
}

function Complete-DriveDetect {
    $dt = $script:Detect; $script:Detect = $null
    if (-not $dt) { return }
    # 12.11 : barre d etat apres la recherche des lecteurs : « Pret. », sans heure (avant : « gw seek termine(e) »)
    Set-SeqEnd (T 'Prêt.') 'idle' -NoTime
    # A et 2 (broche 14), B et 1 (broche 12) partagent une ligne de selection : gw seek, sans moteur, ne les distingue
    # pas. Une seule entree par paire : A ou B, sauf si 2 ou 1 etait deja le reglage ; l identifiant prefere qui a ete
    # sonde sans repondre cede la place a celui de la paire qui a repondu
    $found = @($dt.Found)
    foreach ($pp in @(@('A', '2'), @('B', '1'))) {
        if (-not (($found -contains $pp[0]) -or ($found -contains $pp[1]))) { continue }
        $keepId = if ($dt.Cur -eq $pp[1]) { $pp[1] } else { $pp[0] }
        $other = if ($keepId -eq $pp[0]) { $pp[1] } else { $pp[0] }
        if ($found -notcontains $keepId -and @($dt.Tried) -contains $keepId) { $sw = $keepId; $keepId = $other; $other = $sw }
        $found = @($found | Where-Object { $_ -ne $other })
        if ($found -notcontains $keepId) { $found += $keepId }
        Append-Log ((T "{0} et {1} utilisent la même ligne de sélection : la détection ne peut pas les distinguer (A ou B : nappe PC avec twist ; 0 à 3 : nappe droite).") -f $pp[0], $pp[1])
    }
    $dt.Found = $found
    if ($dt.Found.Count -eq 0) {
        Append-Log (T "Aucun lecteur détecté : vérifiez l'alimentation du lecteur, la nappe et son sens, puis le type de nappe (A ou B : nappe PC avec twist ; 0 à 3 : nappe droite).")
        return
    }
    # 12.11 rc3 (R3) : diagnostic seulement : les connexions qui repondent, et si celle du lecteur du bandeau n en est pas ;
    # le lecteur du bandeau ne change pas (gw seek ne reconnait pas le lecteur branche, ni A de 2 ni B de 1)
    Append-Log ((T 'Connexions qui répondent : {0}.') -f "$($dt.Found -join ', ')")
    if ($dt.Found -notcontains $dt.Cur) {
        Append-Log ((T 'La connexion {0} du lecteur choisi ne répond pas. Le lecteur choisi reste « {1} » : branchez-le, ou choisissez le lecteur branché dans la page « Lecteurs ».') -f "$($dt.Cur)", "$($cmbDrive.Text)")
    }
}

function Get-GwDriveKey([string[]]$gwArgs) {
    # Lecteur d une commande gw qui fait tourner le moteur (read, write, erase, clean, rpm) : 'peripherique|lecteur' ;
    # $null pour les autres commandes (seek, info...) ou sans --drive
    $line = ' ' + (($gwArgs | Where-Object { $null -ne $_ }) -join ' ')
    $verb = @($line.Trim() -split '\s+')[0]
    if (@('read', 'write', 'erase', 'clean', 'rpm') -notcontains $verb) { return $null }
    if ($line -notmatch '\s--drive=(\S+)') { return $null }
    $drv = $Matches[1]
    $dev = if ($line -match '\s--device=(\S+)') { $Matches[1] } else { '' }
    return "$dev|$drv"
}

function Start-Gw([string[]]$gwArgs, [switch]$Soft) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'lancement de gw') }
    # Soft : lecture de prechauffage d une ecriture lente (Invoke-WriteWarmup), marquee par appel
    $exe = $script:GwExe
    if (-not (Test-Path -LiteralPath $exe)) {
        Reset-GwSequence
        [void](Show-AppMessage ((T "gw.exe introuvable : {0}`n`nPlacez ce script dans le même répertoire que gw.exe.") -f "$exe") (T 'Erreur') 'OK' 'Error'); return
    }
    if ($script:GwProc -and -not $script:GwProc.HasExited) {
        Append-Log ((T "gw déjà en cours : commande ignorée ({0}).") -f "$($gwArgs -join ' ')")
        if ($script:Chain.Count -gt 0 -or $script:Rep -or $script:Cal -or $script:WriteWarm) { Reset-GwSequence }
        return
    }

    # 12.11 rc3 (R5) : commande gardee pour une nouvelle tentative si gw ne peut pas ouvrir le port (Test-GwPortRetry), avant
    # l ajout de --time ; GwPortRetried remis a faux ici, pose par Invoke-GwPortRetry apres la relance
    $script:GwLastArgs = [string[]]@($gwArgs); $script:GwLastSoft = [bool]$Soft; $script:GwPortLost = $false; $script:GwPortRetried = $false

    # 12.10 (lot 1, R1-corrections-revue, constat d) : premier gw write de l image d une operation de la Bibliotheque
    # (Set-LibImageWritten) : pose avant Save-Config (configuration de la fin de l operation, E9-3), retire si gw ne demarre pas
    $libWr = Set-LibImageWritten $gwArgs
    if (-not $script:Restore -and -not $script:Detect) { [void](Save-Config) }      # restauration : reglages temporaires ; detection : pas d ecriture a chaque sonde

    $script:GwIsWrite = ($gwArgs.Count -gt 0 -and $gwArgs[0] -eq 'write')
    $verbs = @{ write=(T 'Écriture'); read=(T 'Lecture'); erase=(T 'Effacement'); convert='Conversion'; clean=(T 'Nettoyage'); rpm=(T 'Mesure de vitesse'); update=(T 'Mise à jour firmware') }
    $first = if ($gwArgs.Count -gt 0) { ($gwArgs[0] -split ' ')[0] } else { '' }
    # Lecture de prechauffage (calibration : etape 'warmup' ; ecriture lente : -Soft) : son code retour n arrete pas la
    # sequence ; lecteur de la commande pour DriveActivity (serie d activite mise a jour par le minuteur a la fin de la
    # commande, seulement si le moteur a tourne). Nom distinct du parametre Soft (PowerShell ignore la casse).
    $warmRead = [bool]([bool]$Soft -or ($script:Cal -and $script:Cal.Stage -eq 'warmup' -and $first -eq 'read'))
    # 12.11 : arguments transmis a la progression (poids de la commande dans le plan de l etape, New-ProgPlan), sauf pour
    # une lecture de prechauffage et pour la detection des lecteurs, qui n entrent dans aucun plan
    # Etape 12q : relecture des pistes en erreur d une mesure (AlignReread, 190), -Soft elle aussi, relancee apres un port perdu
    # comprise (Invoke-GwPortRetry) : son nom, et non « Prechauffage »
    Start-Progress $(if ($Soft -and $script:AlignReread) { (T 'Nouvelle lecture des pistes en erreur') } elseif ($warmRead) { (T 'Préchauffage') } elseif ($verbs.ContainsKey($first)) { $verbs[$first] } else { "gw $first" }) $(if ($warmRead -or $script:Detect) { $null } else { $gwArgs })
    # 12.8.1 (spec-1281.md § A.7) : arret « Failed to verify Track C.H » de la commande, pose par Read-GwOutput (ecriture)
    $script:GwVerifyFail = $null
    if ($script:GwIsWrite) { $script:WriteRetries = @{}; $script:WriteTracks = @{} }
    $script:GwWriteSummary = $false
    # Revue 12.8.2 : gw erase 1.23 intercepte l erreur du Greaseweazle, imprime « Command Failed: ... » et rend le code 0
    # (tools/erase.py) : drapeau pose par Read-GwOutput, lu par la regle de fin (Get-GwEndRule : commande incomplete)
    $script:GwIsErase = ($first -eq 'erase'); $script:GwCmdFailed = $false; $script:GwWrProtFirst = $false
    $driveKey = if ($script:Detect) { $null } else { Get-GwDriveKey $gwArgs }
    if ($chkTime.Checked) { $gwArgs = @('--time') + $gwArgs }
    $argLine = $gwArgs -join ' '
    if (-not $script:Detect) { Append-Log ">>> gw $argLine" $true }
    $script:GwStart = Get-Date; $script:GwLines = 0
    $script:GwLastOut = $script:GwStart; $script:GwLastLine = ''; $script:GwSilentWarned = $false; $script:GwNoLine = $false   # 12.15 rc2 (D8-k)
    $script:GwQuietMax = 0.0; $script:GwQuietMaxLine = ''      # 12.16 : plus long silence de cette commande (Test-GwEraseHang, 600)

    # gw.exe est appele directement (aucun cmd.exe intermediaire) ; sa sortie est redirigee
    # dans le processus et lue par des gestionnaires d'evenements qui remplissent une file
    # thread-safe, videe par le timer de l'interface. Pas de fichier temporaire.
    $script:OutPending = ''
    $script:OutQueue = [System.Collections.Queue]::Synchronized((New-Object System.Collections.Queue))

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName  = $exe
    $psi.Arguments = $argLine
    $psi.WorkingDirectory       = $script:AppDir
    $psi.UseShellExecute        = $false
    $psi.CreateNoWindow         = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding  = [System.Text.Encoding]::UTF8
    $psi.EnvironmentVariables['PYTHONUNBUFFERED'] = '1'
    $psi.EnvironmentVariables['PYTHONIOENCODING'] = 'utf-8'

    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi

    # 12.11 : lancement en trois temps. Jusqu a la 12.10, un seul try couvrait Process.Start et la suite du demarrage :
    # une exception apres le demarrage (flux, Set-Busy, onglet Qualite) passait pour un echec du lancement, et gw
    # tournait sans suivi (sortie non lue, fin non traitee, « Arreter » sans effet, autre commande possible).
    # Temps 1 : Process.Start seul ; son echec est le seul cas « gw n a pas pu etre lance »
    try {
        [void]$p.Start()
    } catch {
        Append-Log ((T "ERREUR lancement : {0}") -f "$($_.Exception.Message)")
        # 12.16 : 'Prep' : la commande ecrivait un fichier prepare pour l image (Set-LibImageWritten)
        if ($libWr -and $script:OpOverride) { if ($libWr -ceq 'Prep') { $script:OpOverride.Prep = $false } else { $script:OpOverride.Written = $false } }
        $script:GwProc = $null; $script:GwSoft = $false; $script:GwDriveKey = $null
        Reset-GwSequence
        Set-GwLaunchFailedStatus
        Set-Busy $false
        return
    }
    # 12.11 (temps 2) : gw tourne ; suivi du processus pose aussitot, hors de tout try : Start-Gw ne le defait plus
    $script:GwProc = $p
    $script:GwSoft = $warmRead; $script:GwDriveKey = $driveKey
    # 12.11 (temps 3) : suite du demarrage. Une exception ici n est pas un echec du lancement : une ligne au journal,
    # sans toucher au suivi, a la sequence en cours ni a la barre d etat (« ... en cours... »). Le minuteur suit la
    # commande jusqu a sa fin et applique sa regle de fin, « Arreter » l interrompt, Get-AppBusy refuse toute autre
    # operation. Si les flux ont echoue, la sortie de gw n est pas lue (Drain-GwReader accepte une tache nulle)
    try {
        # Lecture asynchrone des deux flux : chaque ReadLineAsync rend une Task que le timer
        # inspecte sans bloquer l'interface. Pas de bloc -Action (inactif sous ShowDialog).
        $script:OutStdoutReader = $p.StandardOutput
        $script:OutStderrReader = $p.StandardError
        $script:OutStdoutTask = $script:OutStdoutReader.ReadLineAsync()
        $script:OutStderrTask = $script:OutStderrReader.ReadLineAsync()
        Set-Busy $true
        # 12.8 (lot 3a) : disquette ecrite ou effacee hors d un controle apres ecriture (calibration, ecriture sans controle,
        # effacement) : le resultat de l onglet Qualite ne la decrit plus
        # 12.8 (FIX3) : verdict du controle precedent (onglet Ecriture) masque
        if (($first -eq 'write' -or $first -eq 'erase') -and -not $script:Rep) { Set-QualityStale 'written'; Hide-WCalVerdict }
    } catch {
        Append-Log ((T "gw est lancé, mais une erreur a suivi son démarrage : {0}. La commande reste suivie jusqu'à sa fin ; « Arrêter » l'interrompt.") -f "$($_.Exception.Message)")
        try { Set-Busy $true } catch { }
        try { $btnStop.Enabled = $true } catch { }   # 12.11 : « Arreter » actif meme si Set-Busy a leve avant de l activer (sa deuxieme instruction)
    }
}

function Set-GwLaunchFailedStatus {
    # 12.10 (relecture de la RC10) : gw.exe n a pas pu etre lance (Process.Start en echec, apres Start-Progress) : barre
    # d etat de l echec, comme Stop-Progress pour un code non nul, au lieu de « … en cours... » avec l icone run et la barre
    # animee. Appelee apres Reset-GwSequence (fin de la sequence, dont Close-Restore) : la cause est au journal
    $stOp.Text = ((T "{0} : gw n'a pas pu être lancé, voir le journal  -  {1}") -f "$($script:ProgOp)", "$(Get-Date -Format 'HH:mm:ss')"); $stOp.Image = $script:StIcons.err
    $stTrack.Text = ''; $stBar.Style = 'Continuous'; $stBar.Visible = $false
    # 12.11 : etat d echec : l etat de fin de sequence pose par Reset-GwSequence (restauration, calibration, controle) est
    # annule, et Update-SeqEnd ne remplace pas cet affichage, qui dit la cause
    $script:SeqEnd = $null; $script:ProgFailed = $true; $script:ProgCmd = $null
}

function Drain-GwReader($reader, [ref]$task) {
    # Vide les lignes disponibles d'un flux ; relance une tache tant qu'elle se complete tout de suite.
    if (-not $reader -or $null -eq $task.Value) { return }
    while ($task.Value.IsCompleted) {
        $line = $null
        try { $line = $task.Value.Result } catch { $task.Value = $null; return }
        if ($null -eq $line) { $task.Value = $null; return }   # fin de flux
        if ($line -ne '') { $script:OutQueue.Enqueue($line) }
        $task.Value = $reader.ReadLineAsync()
    }
}

function Get-GwHangRule([string[]]$a, [int]$seen, [int]$total, [double]$quietMs, [string]$last, [bool]$sum, [bool]$deaf = $false) {
    # 12.16 : decision pour la commande gw en cours, d apres ses arguments ($a), ses pistes vues et annoncees, le silence observe
    # (ms), sa derniere ligne et son bilan d ecriture recu ou non. Sans effet. Rend @{ Verb ; Track : piste de la derniere ligne ;
    # Sec : delai avant l arret, 0 si aucun ; Max : relances ; Stop : delai atteint (table GwHangRows, 040) ; Notice : avis de
    # GwSilentWarnSec, '' (aucun), 'log' (texte general), 'read', 'save', 'write', 'prep', 'start' ou 'done' (Test-GwSilence) }
    # $deaf : la sortie d erreur de gw, ou il ecrit tout, n est plus lue (Drain-GwReader : tache abandonnee) : son silence ne prouve
    # rien ; ni arret, ni arret annonce, sauf pour un effacement, dont la regle ne change pas
    $a = @($a | Where-Object { $null -ne $_ })
    $r = @{ Verb = $(if ($a.Count -ge 2) { [string]$a[0] } else { '' }); Track = ''; Sec = 0.0; Max = 0; Stop = $false; Notice = '' }
    if ($last -match '^T(\d+)\.(\d+)\b') { $r.Track = "$($Matches[1]).$($Matches[2])" }
    # Sans --revs : 3 tours supposes, valeur de reserve (avec un format, gw prend le nombre de tours du format)
    $rv = 3; foreach ($x in $a) { if ($x -match '^--revs=(\d+)$') { $rv = [int]$Matches[1] } }
    $hit = $false      # une ligne de la table s applique : l avis peut annoncer l arret
    foreach ($w in @($script:GwHangRows)) {
        if ($null -eq $w -or [string]$w.Verb -cne $r.Verb) { continue }
        if ($w.Not -and @($a -like [string]$w.Not).Count -gt 0) { continue }
        if ($w.Line -and $last -notmatch [string]$w.Line) { continue }
        if ($w.Between -and ($deaf -or $a -ccontains '--help' -or -not ($total -gt 0 -and $seen -ge 1 -and $seen -lt $total))) { continue }
        if ($w.Open -and ($deaf -or $sum -or $seen -lt 1)) { continue }
        $hit = $true
        $r.Sec = [double]$w.Sec + [double]$w.PerRev * $rv; $r.Max = [int]$w.Max
        $r.Stop = ($quietMs -ge 1000.0 * $r.Sec)
    }
    if ($quietMs -lt 1000.0 * [double]$script:GwSilentWarnSec) { return $r }
    $r.Notice = 'log'
    # Commande libre comprise (un seul argument) : « gw update » ne s arrete pas, « gw clean » n affiche rien pendant une passe
    if ($a.Count -gt 0 -and $a[0] -match '^\s*(--\S+\s+)*(update|clean)(\s|$)') { $r.Notice = '' }
    elseif ($a -ccontains '--help') { }
    elseif ($r.Verb -ceq 'read' -and $total -gt 0 -and $seen -ge 1) { $r.Notice = $(if ($seen -ge $total) { 'save' } elseif ($deaf) { 'log' } else { 'read' }) }
    elseif ($r.Verb -ceq 'write') {
        if ($sum) { $r.Notice = 'done' }
        elseif ($seen -eq 0) { $r.Notice = $(if ($total -gt 0) { 'start' } else { 'prep' }) }
        elseif ($hit) { $r.Notice = 'write' }
    }
    return $r
}

function Test-GwSilence([datetime]$now) {
    # 12.15 rc2 (D8-k) : commande gw en cours sans aucune ligne depuis GwSilentWarnSec secondes (depuis son lancement ou sa
    # derniere ligne) : une ligne de journal, une seule par silence (une nouvelle ligne de gw rearme) ; aucun arret ici.
    # Appelee par le minuteur (600) tant que gw tourne, juste avant Test-GwEraseHang. Rend vrai quand la ligne est ecrite
    # 12.16 : silence OBSERVE (GwQuietMs, Test-GwEraseHang), et non plus l heure du poste : une veille n est pas du silence. Texte
    # d apres ce que gw est en train de faire (Get-GwHangRule), aussi dans la barre d etat entre deux pistes d une lecture ou
    # d une ecriture et a la fin d une lecture (GwNoLine : retablie a la ligne suivante de gw) ; rien pendant « gw update » (la
    # ligne invitait a l arreter) ni « gw clean »
    if (-not $script:GwProc -or $script:GwSilentWarned -or $script:GwLastOut -isnot [datetime] -or $script:Detect) { return $false }
    if ($script:GwHangOff) { return $false }                              # « Arreter » deja demande
    if ($script:GwQuietRef -ne $script:GwLastOut) { return $false }       # ligne recue depuis le dernier comptage : GwQuietMs date d avant elle
    $hr = Get-GwHangRule ([string[]]@($script:GwLastArgs)) $(if ($script:ProgSeen) { $script:ProgSeen.Count } else { 0 }) ([int]$script:ProgTotal) ([double]$script:GwQuietMs) ([string]$script:GwLastLine) ([bool]$script:GwWriteSummary) ($null -eq $script:OutStderrTask)
    if (-not $hr.Notice) { return $false }
    $script:GwSilentWarned = $true
    $sec = "$([int][math]::Floor([double]$script:GwQuietMs / 1000.0))"
    $ll = [string]$script:GwLastLine
    if ($ll.Length -gt 120) { $ll = $ll.Substring(0, 117) + '...' }
    # Etape 12q : disquette d origine d une restauration en partie effacee : sans « relancez » (Get-RestoreLostText, 300). 12.16 :
    # de meme pendant toute ecriture sur elle, calibration comprise, ou Get-RestoreLostText ne dit rien
    # et de meme quand elle est deja ecrite, lectures du controle et de la comparaison comprises (Get-RestoreOrigState)
    $ol = [bool]($script:Restore -and $script:Restore.OnOriginal -and ([string]$hr.Verb -ceq 'write' -or (Get-RestoreOrigState) -or (Get-RestoreLostText)))
    $warm = [bool]($script:WriteWarm -or ($script:Cal -and [string]$script:Cal.Stage -eq 'warmup'))
    $st = ''; $ic = 'err'; $n = [string]$hr.Notice
    if ($n -ceq 'read') {
        Append-Log ((T "gw n'a rien affiché depuis {0} s (dernière ligne reçue : « {1} »). Si rien ne vient, Studio arrêtera cette lecture après {2} s de silence.") -f $sec, $ll, "$([int][math]::Ceiling($hr.Sec))")
        $st = (T "gw ne répond pas : Studio va bientôt arrêter cette lecture")
    }
    elseif ($n -ceq 'save' -and $warm) {
        Append-Log ((T "gw n'a rien affiché depuis {0} s : gw finit une lecture de préchauffage. Si rien ne change après plusieurs minutes, cliquez sur « Arrêter » : l'opération sera annulée.") -f $sec)
        $st = (T "gw finit une lecture de préchauffage : attendez"); $ic = 'run'
    }
    elseif ($n -ceq 'save') {
        Append-Log ((T "gw n'a rien affiché depuis {0} s. Toutes les pistes ont été vues : gw finit la dernière ou enregistre l'image. Ne l'arrêtez pas, la lecture serait perdue. Si rien ne change après plusieurs minutes, cliquez sur « Arrêter » : la lecture sera à refaire.") -f $sec)
        $st = (T "gw finit la lecture et enregistre l'image : attendez"); $ic = 'run'
    }
    elseif ($n -ceq 'write') {
        $mx = "$([int][math]::Ceiling($hr.Sec))"
        if ($ol) { Append-Log ((T "gw n'a rien affiché depuis {0} s pendant l'écriture de la piste {1} : il est peut-être bloqué. Si rien ne vient, Studio arrêtera cette écriture après {2} s de silence et vous dira quoi faire.") -f $sec, $hr.Track, $mx) }
        else { Append-Log ((T "gw n'a rien affiché depuis {0} s pendant l'écriture de la piste {1} : il est peut-être bloqué. Si rien ne vient, Studio arrêtera cette écriture après {2} s de silence. Vérifiez alors le câble USB et la disquette, puis relancez l'opération.") -f $sec, $hr.Track, $mx) }
        $st = ((T "Piste {0} : gw ne répond pas, Studio va bientôt arrêter cette écriture") -f $hr.Track)
    }
    elseif ($n -ceq 'prep') { Append-Log ((T "gw n'a rien affiché depuis {0} s et n'a annoncé aucune piste de cette écriture : il prépare peut-être l'image, ce qui peut être long. Cette commande n'a encore rien écrit. Attendez ; si rien ne change après plusieurs minutes, cliquez sur « Arrêter ».") -f $sec) }
    elseif ($n -ceq 'start') { Append-Log ((T "gw n'a rien affiché depuis {0} s : l'écriture est annoncée, mais la première piste n'est pas commencée. Si rien ne bouge, cliquez sur « Arrêter ».") -f $sec) }
    elseif ($n -ceq 'done') { Append-Log ((T "gw n'a rien affiché depuis {0} s, mais son bilan est reçu : l'écriture est finie et gw se ferme. Si rien ne change, cliquez sur « Arrêter ».") -f $sec) }
    elseif ($ll -and $ol) { Append-Log ((T "gw n'a rien affiché depuis {0} s (dernière ligne reçue : « {1} »). La commande continue ; si rien ne bouge, cliquez sur « Arrêter ».") -f $sec, $ll) }
    elseif ($ol) { Append-Log ((T "gw n'a rien affiché depuis {0} s (aucune ligne reçue de cette commande). La commande continue ; si rien ne bouge, cliquez sur « Arrêter ».") -f $sec) }
    elseif ($ll) { Append-Log ((T "gw n'a rien affiché depuis {0} s (dernière ligne reçue : « {1} »). La commande continue ; si rien ne bouge, cliquez sur « Arrêter » puis relancez l'opération.") -f $sec, $ll) }
    else { Append-Log ((T "gw n'a rien affiché depuis {0} s (aucune ligne reçue de cette commande). La commande continue ; si rien ne bouge, cliquez sur « Arrêter » puis relancez l'opération.") -f $sec) }
    if ($st) { $stOp.Text = $st; $stOp.Image = $script:StIcons[$ic]; $script:GwNoLine = $true }
    return $true
}

function Get-GwHangDiskText {
    # 12.15 rc4 : etat de la disquette pour l avis d un effacement abandonne. Effacement avant une ecriture : ligne d « Arreter »
    # (Get-WriteStopEraseText, 170) ; passe de reecriture du controle : la disquette est ecrite, seules les pistes de la passe
    # effacees et pas encore reecrites sont vierges, nommees comme au journal (Get-RepBlankText, 170) ; sinon (Outils,
    # calibration) : pistes effacees. A appeler avant que la file soit videe et le controle arrete
    $d = [string](Get-WriteStopEraseText); if ($d) { return $d }
    $rep = $script:Rep; $el = $script:EraseLog
    if ($rep -and [int]$rep.Round -gt 0 -and $el -and [string]$el.Owner -eq 'check' -and [int]$el.Round -eq [int]$rep.Round) {
        $b = @($el.Erased.Keys | Where-Object { -not $el.Written.ContainsKey([string]$_) })
        if ($b.Count -gt 0) { return ((Get-RepBlankText $rep) -f "$(Format-TrackList (Sort-TrackKeys $b))") }
    }
    # Etape 12r : premiere piste d un effacement seul (GwHangMany, Test-GwEraseHang) : elle seule a pu etre effacee
    if (-not $script:GwHangMany -and [string]$script:GwLastLine -match '^T(\d+)\.(\d+)\b[^:]*: Erasing Track') { return ((T 'La piste {0} a peut-être été effacée.') -f "$($Matches[1]).$($Matches[2])") }
    return (T 'Les pistes déjà effacées sont vierges.')
}

function Get-GwHangOrigText {
    # Etape 12q : fin de l avis d un effacement abandonne sur la disquette d origine d une restauration (« Ecraser quand meme ») :
    # pistes effacees et non reecrites, comment les retablir (Get-RestoreLostText, 300), puis le remede du blocage, sans
    # « relancez l operation » : la restauration relirait des pistes vierges. '' pour toute autre operation. A appeler avant
    # l arret de la restauration
    if (-not $script:Restore -or -not $script:Restore.OnOriginal) { return '' }
    $t = [string](Get-RestoreLostText); if (-not $t) { return '' }
    return ($t + "`n`n" + (T "Vérifiez le câble USB et l'alimentation du lecteur avant de rétablir ces pistes. Si le blocage revient, insérez une disquette déjà enregistrée, cliquez sur « MESURER LA DISQUETTE », puis remettez la disquette d'origine et recommencez."))
}

function Get-GwReadFileText {
    # 12.16 : fichier de sortie d une lecture arretee par le surveillant (dernier argument de gw read), pour le journal et l avis :
    # gw l ouvre au lancement et ne l ecrit qu a la fin : il est vide, ou incomplet pour une serie .raw (un fichier par piste). Studio
    # ne le supprime pas. '' pour un fichier temporaire de Studio. Options gw (« nom.ext::opt=... ») retirees
    $f = (([string]@($script:GwLastArgs)[-1]).Trim('"') -split '::')[0]
    if (-not $f -or $f.StartsWith((([string]$script:TempDir).TrimEnd('\') + '\'), [System.StringComparison]::OrdinalIgnoreCase)) { return '' }
    $n = [System.IO.Path]::GetFileName($f)
    if ([System.IO.Path]::GetExtension($f) -eq '.raw') { return ((T "La série de fichiers « {0} » est incomplète : ne l'utilisez pas.") -f $n) }
    return ((T "Le fichier « {0} » est vide ou incomplet : ne l'utilisez pas.") -f $n)
}

function Get-RestoreOrigState {
    # 12.16 : disquette d origine d une restauration (« Ecraser quand meme »), etape d ecriture ou de comparaison : 'write', elle est
    # ecrite, ou en train de l etre ; 'test', elle a pu recevoir les ecritures d essai d une calibration, en cours ou finie avant le
    # prechauffage de l ecriture (Calib ; CalibDone : faite sur une disquette sacrifiee) ; '' : rien d ecrit, ou autre operation.
    # Relancer la restauration la relirait comme si elle etait encore l original
    $r = $script:Restore; $cal = $script:Cal
    if (-not $r -or -not $r.OnOriginal -or @('write', 'compare') -cnotcontains [string]$r.Stage) { return '' }
    if ($script:WriteWarm) { return $(if ($r.Calib -and -not $r.CalibDone) { 'test' } else { '' }) }
    if ($cal) { return $(if ([string]$cal.Stage -ceq 'warmup' -and -not $script:CalRedo) { '' } else { 'test' }) }      # CalRedo : calibration B, la premiere a ecrit
    return 'write'
}

function Get-RestoreOrigText([bool]$test) {
    # 12.16 : que faire de cette disquette, sans « relancez » : lignes communes aux avis d une lecture et d une ecriture arretees.
    # $test : ecritures d essai d une calibration, sur une disquette sacrifiee ou sur l originale, Studio ne le sait pas
    $r = $script:Restore; $img = [System.IO.Path]::GetFileName([string]$r.Orig)
    if ($test) { (T "Si la disquette d'origine est dans le lecteur, une partie de ses pistes a reçu une écriture d'essai : ne relancez pas la restauration sur elle. Son contenu est dans l'image lue {0} : écrivez cette image pour la rétablir.") -f $img }
    else {
        (T "Ne relancez pas la restauration sur cette disquette. Le contenu de la disquette d'origine est dans l'image lue {0}.") -f $img
        if ($r.KeepSpec) { (T "Pour la réécrire, choisissez cette image dans l'onglet Écriture et tapez « {0} » dans le champ Pistes ; n'écrivez pas les autres pistes.") -f [string]$r.KeepSpec }
    }
    (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette.")
}

function Get-RestoreOrigEraseText([string]$sep) {
    # 12.16 : effacement qui ne repond plus sur la disquette d origine d une restauration (« Ecraser quand meme »), aucune piste a
    # retablir connue (Get-RestoreLostText vide) : que faire, sans « relancez », phrases separees par $sep ; '' : elle est intacte a
    # coup sur (premier effacement de l ecriture, aucune piste annoncee ni ecrite, aucune calibration faite sur elle), ou autre
    # operation : relancer est juste. Get-RestoreOrigState rend 'write' des le debut de l etape d ecriture. Calibration : Studio ne
    # sait ni si la disquette est l originale ou une sacrifiee, ni si sa premiere ecriture d essai a deja commence
    $r = $script:Restore; $os = [string](Get-RestoreOrigState); if (-not $os) { return '' }
    if ($os -ceq 'test') { return ((T "Si la disquette d'origine est dans le lecteur, la calibration a peut-être déjà effacé ou réécrit une partie de ses pistes : ne relancez pas la restauration sur elle. Son contenu est dans l'image lue {0} : écrivez cette image pour la rétablir.") -f [System.IO.Path]::GetFileName([string]$r.Orig)) + $sep + (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette.") }
    $el = $script:EraseLog
    if ([string]$r.Stage -ceq 'write' -and -not ($r.Calib -and -not $r.CalibDone) -and -not $script:WriteOpen -and
        $el -and [string]$el.Owner -ceq 'write' -and $el.Erased.Count -eq 0 -and $el.Written.Count -eq 0) { return '' }
    return (@(Get-RestoreOrigText $false) -join $sep)
}

function Get-GwReadStopText($h, [string]$file) {
    # 12.16 : avis d une lecture arretee par le surveillant ($h : GwHang ; $file : Get-GwReadFileText) : cause, fichier, ou en est
    # l operation, que faire. A appeler avant que la suite soit videe. Prechauffage d une ecriture avant le controle : Rep est cree
    # avant lui (140). Nouvel essai d une calibration : memes conditions que Restore-CalibRetestPre (270), qui garde le jugement.
    # Disquette d origine d une restauration en partie effacee : pistes a retablir, sans « relancez » (Get-RestoreLostText, 300) ;
    # deja ecrite, ou calibree : de meme (Get-RestoreOrigState)
    $cal = $script:Cal; $os = [string](Get-RestoreOrigState)
    $retest = [bool]($cal -and [string]$cal.Stage -eq 'verify' -and [int]$cal.Retests -gt 0 -and $null -ne $cal.RtVLast -and @($cal.Units | Where-Object { $_.RtPre }).Count -gt 0)
    $p = @((T "gw ne répondait plus pendant une lecture, après la piste {0} : Studio l'a arrêté.") -f "$($h.Track)")
    if ($file) { $p += $file }
    if ($script:WriteWarm) { $p += (T "L'écriture prévue est annulée : elle n'avait pas commencé.") }
    elseif ($script:Rep) { $p += (T "La disquette est écrite, mais son contrôle n'est pas terminé.") }
    elseif ($script:Restore -and [string]$script:Restore.Stage -eq 'compare') { $p += (T "La copie est écrite, mais sa comparaison à l'original n'est pas faite.") }
    elseif ($retest) { $p += (T "Le résultat déjà obtenu par la calibration est gardé, sans le nouvel essai. Studio n'efface et n'écrit rien de lui-même ensuite.") }
    else { $p += (T "L'opération est arrêtée : Studio n'efface et n'écrit rien ensuite.") }
    $lost = ''; if ($script:Restore) { $lost = [string](Get-RestoreLostText) }
    if ($lost) { $p += $lost; $p += (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette avant de rétablir ces pistes.") }
    elseif ($os) { $p += @(Get-RestoreOrigText ($os -ceq 'test')) }
    elseif ($retest) { $p += (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette.") }
    else { $p += (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis relancez l'opération.") }
    return ($p -join "`n`n")
}

function Get-GwWriteStopText($h) {
    # 12.16 : avis d une ecriture arretee par le surveillant ($h : GwHang) : piste en cours, etat des autres, que faire. A appeler
    # avant que la suite soit videe. Ecriture limitee par le champ Pistes (WriteSel) : jamais « l image en entier », qui ecraserait
    # des pistes laissees intactes expres ; disquette d origine d une restauration : jamais « relancez ». Le bilan de gw ne vaut que
    # pour UNE commande : une autre ecriture dans la file (autre tete, flux prepare), et la disquette n est pas complete. EraseLog et
    # WriteSel peuvent dater d une ecriture precedente pendant une calibration : pas lus. EraseLog.Written est rempli a l ANNONCE d une
    # piste (Read-GwOutput) : la piste en cours est dite a part, jamais vierge. Nouvel essai : comme Get-GwReadStopText
    $cal = $script:Cal; $rep = $script:Rep; $el = $script:EraseLog; $rst = $script:Restore; $trk = [string]$h.Track
    $orig = [bool]($rst -and $rst.OnOriginal); $sum = [bool]$script:GwWriteSummary
    $rnd = $(if ($rep) { [int]$rep.Round } else { 0 })
    $more = @($script:WriteQueue.ToArray() | Where-Object { [string]@($_)[0] -ceq 'write' }).Count -gt 0
    $full = [bool]($sum -and -not $more -and -not $cal -and $rnd -eq 0 -and -not $orig)
    $retest = [bool]($cal -and [string]$cal.Stage -eq 'verify' -and [int]$cal.Retests -gt 0 -and $null -ne $cal.RtVLast -and @($cal.Units | Where-Object { $_.RtPre }).Count -gt 0)
    $p = @((T "gw ne répondait plus depuis environ deux minutes pendant l'écriture de la piste {0}. Studio l'a arrêté et ne relance pas l'écriture.") -f $trk)
    if ($sum) { $p += (T "gw a annoncé la fin de cette commande au moment de l'arrêt.") }
    else { $p += ((T 'La piste {0} est peut-être incomplète.') -f $trk) }
    if ($cal) {
        $p += (T "La disquette contient une écriture d'essai incomplète.")
        if ($retest) { $p += (T "Le résultat déjà obtenu par la calibration est gardé, sans le nouvel essai. Studio n'efface et n'écrit rien de lui-même ensuite.") }
        else { $p += (T "La mesure en cours est arrêtée : rien de cette passe n'est gardé.") }
        if ($script:AfterCalib) { $p += (T "L'écriture prévue est annulée : elle n'avait pas commencé.") }
    } elseif (-not $orig) {
        $own = $(if ($rnd -gt 0) { 'check' } else { 'write' }); $blank = @()
        if ($el -and [string]$el.Owner -ceq $own -and ($rnd -eq 0 -or [int]$el.Round -eq $rnd)) { $blank = Sort-TrackKeys @(@($el.Erased.Keys) | Where-Object { [string]$_ -cne $trk -and -not $el.Written.ContainsKey([string]$_) }) }
        if (@($blank).Count -gt 0) { $p += ((T "Pistes effacées avant l'écriture et pas encore écrites, donc vierges : {0}.") -f "$(Format-TrackList $blank)") }
        # Vrai que toutes les pistes, une partie ou aucune aient ete effacees avant
        if ($rnd -gt 0) { $p += (T "Les autres pistes que gw n'avait pas encore atteintes gardent leur écriture précédente.") }
        elseif (-not $full) { $p += (T "Les autres pistes que gw n'avait pas encore atteintes gardent ce qu'elles contenaient avant cette écriture.") }
    }
    if ($orig) {
        $lost = $(if ($cal) { '' } else { [string](Get-RestoreLostText) })      # '' aussi quand tout est ecrit (bilan recu)
        if ($lost) { $p += $lost; $p += (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette avant de rétablir ces pistes.") }
        else { $p += @(Get-RestoreOrigText ([bool]$cal)) }
    } elseif ($cal) { $p += (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette.") }
    else {
        if ($full) { $p += (T "La disquette est peut-être complète, mais rien ne le garantit : ne l'utilisez pas sans la réécrire.") }
        else { $p += (T "La disquette n'est pas utilisable telle quelle.") }
        if ($rst) { $p += (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis relancez la restauration.") }
        elseif ($script:WriteSel) { $p += ((T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis relancez cette écriture avec le même champ Pistes (« {0} ») ; n'écrivez pas les autres pistes.") -f [string]$script:WriteSel) }
        else { $p += (T "Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis réécrivez l'image en entier.") }
    }
    return ($p -join "`n`n")
}

function Test-GwEraseHang([datetime]$now) {
    # 12.15 rc4 : minuteur (600), gw en cours, apres la lecture de sa sortie : effacement qui ne repond plus. Commande dont le
    # premier argument est exactement « erase », sans --revs, derniere ligne recue « Tc.h: Erasing Track », GwHangSec secondes de
    # silence : gw est arrete comme par « Arreter » ; la suite est decidee a sa fin (Test-GwHangEnd). 12.16 : de meme une lecture
    # (premier argument exactement « read ») muette entre deux pistes, 120 s et 1,5 s par tour, et une ecriture (« write ») muette
    # 120 s pendant une piste, avant le bilan de gw : conditions et delais dans la table GwHangRows (040), lue par Get-GwHangRule.
    # Aucune autre commande n est arretee : ni une lecture d une seule piste, ni la commande libre, un seul argument. Le silence est
    # OBSERVE : 1 s comptee au plus par passage du minuteur, la veille du PC et une fenetre figee ne comptent pas. Rend vrai quand
    # l arret est demande
    if (-not $script:GwProc -or $script:GwHangOff) { return $false }
    if ($null -eq $script:GwQuietAt -or $script:GwQuietRef -ne $script:GwLastOut) {
        $script:GwQuietRef = $script:GwLastOut; $script:GwQuietAt = $now; $script:GwQuietMs = 0.0
        return $false
    }
    $d = [math]::Max(0.0, [math]::Min(1000.0, ($now - $script:GwQuietAt).TotalMilliseconds))
    $script:GwQuietAt = $now; $script:GwQuietMs += $d
    if (-not $script:Detect -and $script:GwQuietMs -gt [double]$script:GwQuietMax) { $script:GwQuietMax = $script:GwQuietMs; $script:GwQuietMaxLine = [string]$script:GwLastLine }      # 12.16 ; pas une detection : « Arreter » vide Detect avant la fin de gw
    $h = $script:GwHang
    if ($h) {
        # arret deja demande, gw toujours la : le port reste tenu, rien ne peut etre relance
        $h.WaitMs += $d
        if ($h.WaitMs -ge 1000.0 * [double]$script:GwHangStuckSec -and -not $h.Stuck) {
            $h.Stuck = $true
            Append-Log (T "gw ne répond plus et Studio n'a pas pu l'arrêter. Débranchez le câble USB du Greaseweazle, attendez quelques secondes et rebranchez-le ; l'opération sera abandonnée.")
            $stOp.Text = (T 'gw bloqué : débranchez le câble USB du Greaseweazle'); $stOp.Image = $script:StIcons.err
        }
        return $false
    }
    $a = @($script:GwLastArgs)
    $hr = Get-GwHangRule ([string[]]$a) $(if ($script:ProgSeen) { $script:ProgSeen.Count } else { 0 }) ([int]$script:ProgTotal) ([double]$script:GwQuietMs) ([string]$script:GwLastLine) ([bool]$script:GwWriteSummary) ($null -eq $script:OutStderrTask)
    $er = ($a.Count -ge 2 -and [string]$a[0] -ceq 'erase' -and @($a -like '--revs*').Count -eq 0)
    # Etape 12r : aucune piste annoncee par cet effacement (rien du tout, ou seulement sa ligne « Erasing c=... ») : dit une fois par
    # silence au journal et dans la barre d etat (retablie a la ligne suivante, Read-GwOutput) ; gw n est pas arrete. Meme temoin que
    # Test-GwSilence, qui ne le redit pas
    if ($er -and [int]$script:ProgSeen.Count -eq 0 -and -not $script:GwSilentWarned -and $script:GwQuietMs -ge 1000.0 * [double]$script:GwNoLineSec) {
        $script:GwSilentWarned = $true; $script:GwNoLine = $true
        $s0 = "$([int][math]::Floor($script:GwQuietMs / 1000.0))"
        # Disquette d origine d une restauration en partie effacee : sans « relancez » (Get-RestoreLostText, 300). 12.16 : de meme
        # quand elle est deja ecrite ou calibree, sans piste a retablir connue : que faire, dit ici (Get-RestoreOrigEraseText)
        $lo = [bool]($script:Restore -and $script:Restore.OnOriginal -and (Get-RestoreLostText)); $oe = ''
        if (-not $lo -and $script:Restore) { $oe = [string](Get-RestoreOrigEraseText ' ') }
        if ($lo -or $oe) {
            $stOp.Text = (T "gw ne répond pas : cliquez sur « Arrêter »")
            Append-Log (((T "gw n'a rien affiché depuis {0} s et n'a annoncé aucune piste de cet effacement : il est peut-être bloqué. Studio ne l'arrête pas de lui-même. Si rien ne bouge, cliquez sur « Arrêter ».") -f $s0) + $(if ($oe) { ' ' + $oe } else { '' }))
        } else {
            $stOp.Text = (T "gw ne répond pas : cliquez sur « Arrêter », puis relancez")
            Append-Log ((T "gw n'a rien affiché depuis {0} s et n'a annoncé aucune piste de cet effacement : il est peut-être bloqué. Studio ne l'arrête pas de lui-même. Si rien ne bouge, cliquez sur « Arrêter », puis relancez l'opération.") -f $s0)
        }
        $stOp.Image = $script:StIcons.err
    }
    if (-not $hr.Stop) { return $false }
    # Etape 12r : plus d une piste annoncee depuis le premier blocage de cet effacement, ou d autres commandes avant lui
    if ($er) { $script:GwHangMany = [bool](([int]$script:GwHangN -gt 0 -and $script:GwHangMany) -or $script:ProgSeen.Count -gt 1 -or [int]$script:SeqCmds -gt 1) }
    # Etat de la disquette, etapes et file releves maintenant : une operation abandonnee avant la relance se verra. Lecture, ecriture
    # (12.16) : duree dite, le delai de l avis de 90 secondes (Test-GwSilence) ; etat de la disquette dit a la fin (Test-GwHangEnd)
    $script:GwHang = @{ Kind = [string]$hr.Verb; Max = [int]$hr.Max; Track = $(if ($hr.Track) { [string]$hr.Track } else { '?' })
                        Sec = $(if ($er) { [int][math]::Floor($script:GwQuietMs / 1000.0) } else { [int][math]::Ceiling($hr.Sec) })
                        Disk = $(if ($er) { [string](Get-GwHangDiskText) } else { '' }); At = $now; Tick = (Get-GwTick)
                        Chain = $script:Chain.Count; Queue = $script:WriteQueue.Count; WaitMs = 0.0; Stuck = $false }
    $script:GwSilentWarned = $true      # pas de « La commande continue » (Test-GwSilence) apres l arret demande
    try { $script:GwProc.Kill($true) } catch { try { $script:GwProc.Kill() } catch { } }
    return $true
}

function Get-GwTick {
    # Etape 12u : secondes d un compteur du systeme qui ne suit pas l heure du poste : choisit la RAISON d une annulation
    # (Invoke-GwPortRetry), jamais l annulation elle-meme. Compteur de performance de Windows, qui compte aussi le temps passe
    # en veille et en veille prolongee (documentation de Microsoft, « Acquiring high-resolution time stamps ») : apres une
    # vraie veille, il a avance comme l heure
    return ([double][System.Diagnostics.Stopwatch]::GetTimestamp() / [double][System.Diagnostics.Stopwatch]::Frequency)
}

function Add-GwHangGuard($r, $h) {
    # 12.15 rc4 : relance posee ($r, GwPortRetry) d un effacement qui ne repondait plus : ce qu Invoke-GwPortRetry controle avant
    # de le relancer ; $h : etat releve a l arret (Test-GwEraseHang), $null : maintenant. GwIsErase garde pendant l attente :
    # « Arreter » dit alors que des pistes sont vierges (Get-WriteStopEraseText, 170)
    $r.Hang = $true; $r.Start = $script:GwStart
    $r.From = $(if ($h) { $h.At } else { Get-Date })
    $r.Tick = $(if ($h) { $h.Tick } else { Get-GwTick })      # etape 12u
    $r.Chain = $(if ($h) { [int]$h.Chain } else { $script:Chain.Count })
    $r.Queue = $(if ($h) { [int]$h.Queue } else { $script:WriteQueue.Count })
    $script:GwIsErase = $true
}

function Test-GwHangEnd([int]$code) {
    # 12.15 rc4 : fin d une commande gw (600), apres Test-GwPortRetry. Vrai : effacement arrete par le surveillant et relance
    # posee, memes arguments, dans GwPortRetryMs (Invoke-GwPortRetry) ; la fin n est pas traitee, comme pour une reprise de port.
    # Faux : la regle de fin commune s applique ; quand l effacement est abandonne (GwHangMax relances faites, gw qu il a fallu
    # debrancher, ou --fake-index : aucune lecture de mesure avant l effacement, la relance bloquerait de meme), GwHangMsg dit la
    # cause, l etat de la disquette et le remede, montres au repos (600). 12.16 : lecture arretee : jamais relancee, GwSoft faux :
    # rien n est efface ni ecrit ensuite (Get-GwEndRule, 600) ; GwHangWhy dit la cause ; ecriture : de meme, et GwHangWr
    if ($script:GwHangMsg) { Append-Log $script:GwHangMsg; $script:GwHangMsg = '' }      # avis d une operation precedente pas encore montre
    $script:GwHangWhy = ''; $script:GwHangWr = $false
    $h = $script:GwHang; $script:GwHang = $null
    # 12.16 : « Arreter » a deja dit l etat de la disquette (540) : la fin ne dit pas en plus « rien n a ete efface » (600)
    if ($script:GwHangOff) { $script:GwHangOff = $false; $script:GwHangN = 0; $script:GwWrProtFirst = $false; return $false }
    if (-not $h -or $code -eq 0) {
        # Effacement relance apres un blocage, puis arrete par une autre erreur (port perdu...) : etat de la disquette. Etape
        # 12p : de meme pour tout effacement en echec avant une ecriture (code non nul, ou « Command Failed » avec le code 0),
        # des qu une piste au moins est effacee a coup sur (Test-WriteErased, 170) ; etape 12r : ou une seule annoncee
        # (Get-WriteErasedOne) : peut-etre effacee ; aucune annoncee : rien n est dit. 12.16 : disquette protegee, refusee des la
        # premiere commande (GwWrProtFirst) : rien n est efface, dit par la ligne d erreur (600)
        if (-not $script:GwWrProtFirst -and (($code -ne 0 -and [int]$script:GwHangN -gt 0) -or (($code -ne 0 -or $script:GwCmdFailed) -and ((Test-WriteErased) -or (Get-WriteErasedOne))))) { $d = [string](Get-WriteStopEraseText); if ($d) { Append-Log $d } }
        $script:GwHangN = 0
        return $false
    }
    $script:GwQuietMax = 0.0      # 12.16 : arretee par le surveillant : ses lignes disent deja la duree du silence (600)
    $a = [string[]]@($script:GwLastArgs)
    if ([int]$script:GwHangN -lt [int]$h.Max -and -not $h.Stuck -and @($a -like '--fake-index*').Count -eq 0) {
        $script:GwHangN = [int]$script:GwHangN + 1
        $el = if ($script:GwStart -is [datetime]) { [math]::Round(((Get-Date) - $script:GwStart).TotalSeconds, 1) } else { 0 }
        Append-Log ((T "<<< Terminé (code retour : {0}, {1} s, {2} ligne(s) reçues)") -f "$code", "$el", "$($script:GwLines)")
        Append-Log ((T "gw ne répondait plus depuis {0} s pendant l'effacement de la piste {1} : Studio l'a arrêté et relance l'effacement (essai {2} sur {3}). Laissez la disquette en place.") -f "$($h.Sec)", "$($h.Track)", "$($script:GwHangN)", "$($script:GwHangMax)")
        Undo-GwCommand
        $script:GwPortRetry = @{ Args = $a; Soft = [bool]$script:GwLastSoft; At = (Get-Date).AddMilliseconds([double]$script:GwPortRetryMs); Code = $code; Fresh = $true }
        Add-GwHangGuard $script:GwPortRetry $h
        return $true
    }
    if ([string]$h.Kind -ceq 'read') {
        $script:GwHangN = 0
        $why = (T 'gw ne répondait plus pendant une lecture'); $f = [string](Get-GwReadFileText)
        Append-Log (((T "gw ne répondait plus depuis {0} s pendant une lecture, après la piste {1} : Studio l'a arrêté et ne la relance pas.") -f "$($h.Sec)", "$($h.Track)") + $(if ($f) { ' ' + $f } else { '' }))
        # Seule lecture qui reste « soft » : relecture des pistes en erreur d une mesure (190) : la suite donne, sans gw, le verdict
        # de la premiere lecture. Reconnue par sa commande exacte, pour ne jamais prendre un prechauffage ou l assistant
        # d alignement (196) pour elle si AlignReread est reste pose
        $rr = $script:AlignReread
        if ($rr -and $script:GwLastSoft -and [int]$rr.Step -gt 0 -and -not $script:WriteWarm -and -not $script:Cal -and -not $script:Restore -and
            ((@($script:GwLastArgs) -join ' ') -ceq (@($rr.Cmds[[int]$rr.Step - 1]) -join ' '))) { $rr.Fault = $why; return $false }
        $script:GwSoft = $false
        # Restauration, verification de la disquette inseree : retour a l attente, qui dit la cause (Restore-ProbeFailed, 300)
        if ($script:Restore -and [string]$script:Restore.Stage -eq 'probe') { $script:Restore.Hang = $true; return $false }
        $script:GwHangWhy = $why; $script:GwHangMsg = [string](Get-GwReadStopText $h $f)
        return $false
    }
    if ([string]$h.Kind -ceq 'write') {
        # Ecriture arretee, jamais relancee (ligne « write » de la table GwHangRows, 040)
        $script:GwHangN = 0; $script:GwSoft = $false
        # « Failed to verify Track » recu a la derniere lecture : Get-GwEndRule laisserait continuer, donc ecrire, une mesure sur l image
        $script:GwVerifyFail = $null
        if ([string]$script:GwLastLine -match '^T(\d+)\.(\d+)\b[^:]*: (?:Erasing|Writing) Track') { $h.Track = "$($Matches[1]).$($Matches[2])" }
        Append-Log ((T "gw ne répondait plus depuis {0} s pendant l'écriture de la piste {1} : Studio l'a arrêté et ne relance pas l'écriture.") -f "$($h.Sec)", "$($h.Track)")
        $script:GwHangWhy = (T "gw ne répondait plus pendant une écriture"); $script:GwHangWr = $true
        if ($script:OpOverride) { $script:OpOverride.Hang = @{ Track = [string]$h.Track; Cal = [bool]$script:Cal; Sel = [string]$script:WriteSel } }
        $script:GwHangMsg = [string](Get-GwWriteStopText $h)
        return $false
    }
    $script:GwHangN = 0; $script:GwSoft = $false
    $lost = [string](Get-GwHangOrigText)      # etape 12q
    if (-not $lost -and $script:Restore) { $lost = [string](Get-RestoreOrigEraseText "`n`n"); if ($lost) { $lost = [string]$h.Disk + "`n`n" + $lost } }      # 12.16 : disquette d origine deja ecrite ou calibree
    if ($lost) { $script:GwHangMsg = ((T "gw ne répondait plus pendant l'effacement de la piste {0} : l'opération est interrompue.") -f "$($h.Track)") + "`n`n" + $lost }
    else { $script:GwHangMsg = ((T "gw ne répondait plus pendant l'effacement de la piste {0} : l'opération est interrompue.") -f "$($h.Track)") + "`n`n" + [string]$h.Disk + "`n`n" +
        (T "Vérifiez le câble USB et l'alimentation du lecteur, puis relancez l'opération. Si le blocage revient, insérez une disquette déjà enregistrée, cliquez sur « MESURER LA DISQUETTE », puis remettez votre disquette et relancez.") }
    Append-Log (T "gw ne répondait plus pendant l'effacement : l'opération est arrêtée.")
    return $false
}

function Read-GwOutput([bool]$flush) {
    if (-not $script:OutQueue) { return }
    if ($flush) {
        # Processus termine : attendre la fin de flux (EOF) de stdout puis stderr, sinon les dernieres
        # lignes (dont un eventuel message d erreur de gw) restent dans le tube et sont perdues.
        $deadline = (Get-Date).AddSeconds(5)
        foreach ($which in 'out', 'err') {
            while ((Get-Date) -lt $deadline) {
                $t = if ($which -eq 'out') { $script:OutStdoutTask } else { $script:OutStderrTask }
                if ($null -eq $t) { break }
                try { [void]$t.Wait(500) } catch { break }
                if (-not $t.IsCompleted) { continue }
                if ($which -eq 'out') { Drain-GwReader $script:OutStdoutReader ([ref]$script:OutStdoutTask) }
                else                  { Drain-GwReader $script:OutStderrReader ([ref]$script:OutStderrTask) }
            }
        }
    }
    Drain-GwReader $script:OutStdoutReader ([ref]$script:OutStdoutTask)
    Drain-GwReader $script:OutStderrReader ([ref]$script:OutStderrTask)
    $lines = @()
    while ($script:OutQueue.Count -gt 0) {
        $l = [string]$script:OutQueue.Dequeue()
        if ($l -ne '') { $lines += $l }
    }
    if ($lines.Count -eq 0) { return }
    $script:GwLines += $lines.Count
    $script:GwLastOut = Get-Date; $script:GwLastLine = [string]$lines[-1]; $script:GwSilentWarned = $false   # 12.15 rc2 (D8-k)
    if ($script:GwNoLine) { $script:GwNoLine = $false; $stOp.Text = ((T "{0} en cours...") -f "$($script:ProgOp)"); $stOp.Image = $script:StIcons.run }   # etape 12r : gw repond (Test-GwEraseHang, Test-GwSilence)
    # 12.11 rc3 (R5) : port du Greaseweazle introuvable a l ouverture (carte deconnectee ou reinitialisee cote USB), lu par
    # Test-GwPortRetry a la fin de la commande
    if (@($lines | Where-Object { $_ -match 'could not open port' }).Count -gt 0) { $script:GwPortLost = $true }
    # 12.11 : etat de la progression mis a jour ligne par ligne, barre d etat peinte une seule fois pour le lot
    foreach ($l in $lines) { Update-Progress $l -Defer }
    Show-GwProgress
    if ($null -ne $script:GwCapture) { foreach ($l in $lines) { $script:GwCapture.Add($l) } }
    if ($script:Detect) { return }                      # detection des lecteurs : sortie analysee, pas affichee
    if ($script:GwIsWrite) {
        foreach ($l in $lines) {
            # Etape 12u : gw 1.23 annonce une piste avant de l effacer (--pre-erase) et de l ecrire (tools/write.py) : seules
            # l annonce de la suivante et la ligne de bilan prouvent qu elle est finie (Get-RestoreLostText, 300)
            if (-not $script:Cal -and $l -match '^T(\d+)\.(\d+)\b[^:]*: (?:Erasing|Writing) Track') { $script:WriteOpen = "$($Matches[1]).$($Matches[2])" }
            if ($l -match '^T(\d+)\.(\d+)\b[^:]*:.*Retry #(\d+)') {
                $k = "$($Matches[1]).$($Matches[2])"; $n = [int]$Matches[3]
                if (-not $script:WriteRetries.ContainsKey($k) -or $n -gt $script:WriteRetries[$k]) { $script:WriteRetries[$k] = $n }
            }
            # 12.15 rc2 (A1) : fin de l ecriture d une piste de flux dite par gw 1.23 (« Write all » : point du bloc WRSP suivi ;
            # « Terminate at index »), lue par Test-FluxWriteGwSplice (170)
            if ($null -ne $script:WriteSplice -and $l -match '^T(\d+)\.(\d+)\b[^:]*: Writing Track \(.*\b(Write all|Terminate at index)\)') { $script:WriteSplice["$($Matches[1]).$($Matches[2])"] = [string]$Matches[3] }
            if ($l -match '^T(\d+)\.(\d+)\b[^:]*: Writing Track') {
                $script:WriteTracks["$($Matches[1]).$($Matches[2])"] = $true
                if ($script:EraseLog) { $script:EraseLog.Written["$($Matches[1]).$($Matches[2])"] = $true }   # 12.8.2 (Start-ImageWrite, 170)
            }
            if ($l -match '^(All tracks verified|No tracks verified|\d+ tracks verified)') {
                $script:GwWriteSummary = $true; $script:WriteOpen = ''
                # Etape 12p : bilan de gw garde pour l ecran de fin (Get-WrResult, 147) : 'all', 'none' ou 'some', toutes les
                # commandes d ecriture de l image ensemble, reecritures du controle exclues
                $wp = $script:WriteProg
                if ($wp -and [string]$wp.Seg -cne 'check' -and -not $script:Cal) {
                    $v = $(if ($l.StartsWith('All')) { 'all' } elseif ($l.StartsWith('No')) { 'none' } else { 'some' })
                    $wp.Ver = $(if (-not $wp.Ver -or [string]$wp.Ver -ceq $v) { $v } else { 'some' })
                }
            }
        }
        # 12.8.1 (A.7) : gw 1.23 arrete la commande sur une piste refusee a la verification apres les nouveaux essais
        # (« ** FATAL ERROR: » puis « Failed to verify Track C.H », sur stderr) : premiere occurrence gardee, lue par la
        # mesure sur l image (Invoke-ContentWriteNext) et par la regle douce du minuteur principal (600)
        $vs = Get-GwVerifyStop $lines
        if ($vs -and -not $script:GwVerifyFail) { $script:GwVerifyFail = $vs }
    }
    if ($script:GwIsErase) {
        # Revue 12.8.2 : gw erase imprime « Tc.h: Erasing Track » avant d effacer chaque piste (pistes logiques, comme
        # « Writing Track ») : pistes touchees par l effacement de l operation en cours (EraseLog) ; « Command Failed » :
        # echec avec le code 0
        foreach ($l in $lines) {
            if ($l -match '^Command Failed') { $script:GwCmdFailed = $true }
            elseif ($script:EraseLog -and $l -match '^T(\d+)\.(\d+)\b[^:]*: Erasing Track') { $script:EraseLog.Erased["$($Matches[1]).$($Matches[2])"] = $true }
        }
    }
    if ($lines.Count -gt 0) { Append-Log ($lines -join [Environment]::NewLine) $true }
    # 12.16 : disquette protegee en ecriture, refusee des la premiere commande d effacement ou d ecriture de l operation, une piste
    # annoncee au plus : le Greaseweazle lit la protection avant d ecrire, rien n est donc efface ni ecrit. Au moindre doute, faux :
    # calibration qui a deja des passes, reecriture du controle, plusieurs tours, nouvel essai, piste deja effacee par la commande.
    # Ecrit ici, apres le journal et sans fonction a part : des suites d essais chargent Read-GwOutput seule
    if (($script:GwIsErase -or $script:GwIsWrite) -and [int]$script:SeqWrites -eq 1 -and $script:ProgSeen.Count -le 1 -and
        -not ($script:Cal -and [int]$script:Cal.PassesDone -gt 0) -and -not ($script:Rep -and [int]$script:Rep.Round -gt 0)) {
        $wpArgs = @($script:GwLastArgs) -join ' '
        foreach ($l in $lines) {
            if ([string]$l -notmatch '^Command Failed: (EraseFlux|WriteFlux): Disk is Write Protected') { continue }
            $wpKind = [string]$Matches[1]
            if ($script:GwIsErase) { $script:GwWrProtFirst = ($wpArgs -notmatch '(^|\s)--r') }                 # --revs : premier tour peut-etre fait
            elseif ($script:WriteRetries.Count -gt 0) { $script:GwWrProtFirst = $false }                       # piste deja ecrite
            elseif ($wpKind -ceq 'EraseFlux') { $script:GwWrProtFirst = ($script:WriteTracks.Count -eq 0) }    # effacement d un nouvel essai
            else { $script:GwWrProtFirst = ($wpArgs -notmatch '(^|\s)--pre-') }                                # --pre-erase : piste deja effacee
        }
    }
}

function Get-GwEndRule([int]$code, [bool]$soft, [bool]$isWrite, [bool]$summary, [int]$progTotal, [int]$progSeen, $verifyFail, [string]$calMode, [bool]$cmdFailed = $false) {
    # Regle de fin d une commande gw (minuteur principal, 600), sans etat : arguments releves par le minuteur apres le
    # dernier Read-GwOutput. Soft : lecture de prechauffage ($soft), ou 12.8.1 (spec-1281.md § A.7) ecriture de la mesure
    # sur l image ($calMode 'content') arretee sur une piste refusee a la verification ($verifyFail, Read-GwOutput), quel
    # que soit le code retour (1 en gw 1.23 ; 0 admis : revue 12.8.1, point 1). Incomplete : arret silencieux avec le code 0
    # (ecriture sans ligne de bilan ; autre commande : moins de la moitie des pistes annoncees), sans effet si Soft.
    # Next : etape suivante de la chaine (code 0 ou Soft). Revue 12.8.2 : $cmdFailed, gw erase arrete par « Command
    # Failed » avec le code 0 (Read-GwOutput) : incomplete quel que soit le nombre de pistes vues (effacement d une ou deux
    # pistes, ou echec sur la derniere) ; l ecriture qui suit n est pas lancee
    if (-not $soft -and $isWrite -and $verifyFail -and $calMode -eq 'content') { $soft = $true }
    $inc = if ($isWrite) { $code -eq 0 -and -not $summary } else { $code -eq 0 -and (($progTotal -gt 0 -and $progSeen * 2 -lt $progTotal) -or $cmdFailed) }
    return @{ Soft = $soft; Incomplete = [bool]$inc; Next = ($code -eq 0 -or $soft) }
}

# --- Journal : borne et export (12.11) -----------------------------------------

function Limit-LogText {
    # 12.11 : journal borne a $script:LogMaxChars caracteres (400 000, 540), appelee par Append-Log apres chaque ajout.
    # Au-dela, le debut est retire pour n en garder que $script:LogKeepChars (250 000 : les 150 000 premiers caracteres au
    # premier depassement, comme avant), mais la coupe est ramenee au debut d une ligne (derniere fin de ligne de la partie
    # retiree ; sans fin de ligne dans cette partie : coupe au caractere) et une marque, premiere ligne du journal, dit
    # combien de caracteres ont ete retires. Depassements suivants : la marque en place est retiree avec le debut sans etre
    # comptee, et son compte est cumule ($script:LogCut : N caracteres retires, Mark marque en place) ; si elle n est plus
    # en tete (journal vide par « Vider »), le compte repart de zero. Seule fonction qui ecrit la marque
    $max = [int]$script:LogMaxChars
    if ($txtLog.TextLength -le $max) { return }
    $t = [string]$txtLog.Text
    $st = $script:LogCut
    $old = 0
    if ($st.Mark -and $t.StartsWith([string]$st.Mark + "`n", [System.StringComparison]::Ordinal)) { $old = ([string]$st.Mark).Length + 1 } else { $st.N = 0 }
    $cut = [math]::Max($old, $t.Length - [int]$script:LogKeepChars)
    # Debut de ligne : derniere fin de ligne de la partie retiree, marque precedente exclue ; ecartee si le journal garde
    # depassait alors la borne, marque comprise (ligne de plus de 150 000 caracteres) : coupe au caractere
    $p = $t.LastIndexOf([char]10, $cut - 1)
    if ($p + 1 -gt $old -and ($t.Length - $p - 1) -le ($max - 1000)) { $cut = $p + 1 }
    $st.N = [int]$st.N + ($cut - $old)
    $st.Mark = (T "[Journal tronqué : les {0} premiers caractères ont été retirés (400 000 au plus sont gardés). Exportez le journal après chaque opération longue.]") -f "$($st.N)"
    $txtLog.ReadOnly = $false
    $txtLog.Select(0, $cut); $txtLog.SelectedText = ''
    $txtLog.Select(0, 0); $txtLog.SelectionColor = $script:LogColors.warn; $txtLog.SelectedText = [string]$st.Mark + "`n"
    $txtLog.ReadOnly = $true
}

function Get-LogExportHeader([datetime]$when = (Get-Date)) {
    # 12.11 : en-tete du journal exporte (Export-LogFile), deux lignes ecrites en tete du fichier seulement, jamais dans le
    # journal affiche : date de l export et versions (application, calcul de calibration, mesure sur l image), puis lecteur
    # du bandeau et lecteur cible de ses ecritures (Get-TargetDrive, 140 ; « (meme lecteur) » sans lecteur cible). Apres
    # « Vider », la ligne de version du demarrage n est plus dans le journal : l en-tete la remplace. Ni chemin, ni nom de
    # compte, ni nom de poste. Tableau protege par la virgule (pas de @() autour de l appel). Date en culture invariante :
    # « / » et « : » d un format .NET sont sinon les separateurs de la culture du poste (13.11.2026 en de-DE, 14.05.09 en
    # fi-FI) ; la ligne s ecrit de la meme facon sur tout poste
    $tgt = Get-TargetDrive
    $src = "$($cmbDrive.Text)"
    # 12.11 (lot LN-b) : avec des lecteurs enregistres, les deux lecteurs avec leur connexion (Get-DriveLabel, 112 :
    # « Sony MPF920 (A) ») : deux journaux faits sur A avec deux lecteurs n ont pas le meme en-tete
    if ($script:DriveReg.Count -gt 0) { $src = Get-DriveLabel $src; if ($tgt) { $tgt = Get-DriveLabel $tgt } }
    $l1 = (T "Journal exporté le {0} par Greaseweazle Studio v{1} ; calcul de calibration v{2}, mesure sur l'image v{3}.") -f $when.ToString('dd/MM/yyyy HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture), "$($script:VersionLabel)", "$($script:CalibCalc)", "$($script:ContentCalc)"
    $l2 = (T "Lecteur qui écrit : {0} ; lecteur cible de ses écritures : {1}.") -f $src, $(if ($tgt) { $tgt } else { (T '(même lecteur)') })
    return ,@($l1, $l2)
}

function Export-LogFile([string]$path) {
    # 12.11 : export du journal (bouton « Exporter », 540) : les deux lignes de Get-LogExportHeader, puis le texte du
    # journal tel qu il est affiche (marque de troncature comprise, Limit-LogText), avec ses fins de ligne ; codage
    # inchange (Set-Content -Encoding UTF8). 12.12 : journal tronque : entre l en-tete et le journal affiche, les lignes de
    # l application retirees de l affichage ($script:LogKept, Append-Log : position sous $script:LogCut.N), entre deux
    # lignes entre crochets ; resultats et raisons d une longue seance y restent lisibles, sans le trafic de gw. Journal
    # non tronque, ou aucune ligne gardee retiree : fichier comme avant
    # 12.15 rc2 (D3) : commandes gw et erreurs de gw gardees aussi (Test-LogKeepRaw) ; lignes gardees puis oubliees (au-dela
    # de LogKeptMax, $script:LogKeptLost) et retirees de l affichage : comptees dans une seconde ligne
    # 12.15 : echec d ecriture leve (-ErrorAction Stop) : l appelant le dit, il n annonce la reussite qu apres le retour
    $gone = @(); $lost = 0
    if ($null -ne $script:LogKept -and $script:LogCut -and [long]$script:LogCut.N -gt 0) {
        $gone = @($script:LogKept | Where-Object { [long]$_.P -lt [long]$script:LogCut.N } | ForEach-Object { [string]$_.L })
        if ($null -ne $script:LogKeptLost) { $lost = @($script:LogKeptLost | Where-Object { [long]$_ -lt [long]$script:LogCut.N }).Count }
    }
    $mid = ''
    if ($gone.Count -gt 0 -or $lost -gt 0) {
        $mid = ((T "[Lignes retirées du journal affiché et gardées ici : {0} ligne(s) de l'application, commandes gw et erreurs de gw comprises ; la sortie ordinaire de gw (une ligne par piste) n'est pas gardée.]") -f (Format-UiNum ([double]$gone.Count) '#,0')) + "`n"
        if ($lost -gt 0) { $mid += ((T "[{0} ligne(s) plus anciennes ne sont plus disponibles (au plus {1} lignes sont gardées).]") -f (Format-UiNum ([double]$lost) '#,0'), (Format-UiNum ([double]$script:LogKeptMax) '#,0')) + "`n" }
        if ($gone.Count -gt 0) { $mid += ($gone -join "`n") + "`n" }
        $mid += (T '[Fin des lignes retirées. Suite : journal affiché.]') + "`n"
    }
    (((Get-LogExportHeader) -join "`n") + "`n" + $mid + $txtLog.Text) | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop
}

# --- Progression par piste : ligne de gw, commande, plan d une etape, fin de sequence (12.11) ---
# Une source, trois niveaux. La ligne : Get-GwLineInfo, seule lecture d une ligne de gw pour la progression. La commande :
# Update-Progress tient l etat (040), Show-GwProgress le peint dans la barre d etat. Le plan : une etape de plusieurs
# commandes (passe de calibration, conditionnement, passe de la mesure sur l image) declare ses commandes par New-ProgPlan ;
# Get-ProgPlanFrac rend son avancement d apres les pistes annoncees par gw, lu par Update-CalibProgress (270) a la place
# du temps ecoule. Affichage seulement : rien ici ne lance, n arrete ni ne juge une operation.

function Get-GwLineInfo([string]$line) {
    # Lecture d une ligne de gw 1.23, sans etat ni interface. $null : ligne sans effet sur la progression. Annonce du jeu
    # de pistes : @{ Kind = 'head' ; Verb = Reading, Writing, Erasing ou Converting ; Total = pistes annoncees }. Ligne de
    # piste « Tc.h...: » : @{ Kind = 'track' ; Key = 'c.h' ; Op = 'erase' (« Erasing Track »), 'write' (« Writing Track »)
    # ou 'read' (toute autre : lecture, conversion, piste sautee) ; Retry = numero d essai, ou '' }. Premier caractere
    # teste avant toute expression ; memes expressions que la 12.10, plus « Converting ». Piste renumerotee (« T1.0 ->
    # Drive 2.0: ») : cle de la piste de l image
    if ($line.Length -lt 5) { return $null }
    $c = $line[0]
    if ($c -ceq 'T') {
        if ($line -notmatch '^T(\d+)\.(\d+)\b[^:]*: ?(Erasing Track|Writing Track)?') { return $null }
        $key = $Matches[1] + '.' + $Matches[2]
        $op = if ($Matches[3] -ceq 'Erasing Track') { 'erase' } elseif ($Matches[3]) { 'write' } else { 'read' }
        $retry = ''
        if ($line.IndexOf('Retry #') -ge 0 -and $line -match 'Retry #(\d+)(?:\.(\d+))?') { $retry = [string]$(if ($Matches[2]) { $Matches[2] } else { $Matches[1] }) }
        return @{ Kind = 'track'; Key = $key; Op = $op; Retry = $retry }
    }
    if ($c -ceq 'R' -or $c -ceq 'W' -or $c -ceq 'E' -or $c -ceq 'C') {
        if ($line -match '^(Reading|Writing|Erasing|Converting)\s+c=([\d,\-]+):h=([\d,\-]+)') {
            return @{ Kind = 'head'; Verb = [string]$Matches[1]; Total = ((Get-SpecCount $Matches[2]) * (Get-SpecCount $Matches[3])) }
        }
    }
    return $null
}

function Get-GwProgress {
    # Etat de la commande gw en cours, ou de la derniere : @{ Known (total annonce par gw) ; Total ; Seen (pistes
    # distinctes vues) ; Done (pistes terminees, au plus le total annonce) ; Key (derniere piste vue) ; Retry (numero
    # d essai, ou '') }. Pour l affichage seulement : la regle de fin d une commande lit ProgTotal et ProgSeen (600)
    $t = [int]$script:ProgTotal
    $d = [int]$script:ProgDone
    if ($t -gt 0 -and $d -gt $t) { $d = $t }
    return @{ Known = ($t -gt 0); Total = $t; Seen = $(if ($script:ProgSeen) { [int]$script:ProgSeen.Count } else { 0 }); Done = $d; Key = [string]$script:ProgKey; Retry = [string]$script:ProgRetry }
}

function Show-GwProgress {
    # Peint la barre et le compteur de la barre d etat d apres l etat de la commande, seulement s il a change (ProgDirty) :
    # une fois par lot de lignes de gw, et non a chaque ligne. Compteur « piste {0}  ({1}/{2}, {3} %) » : {0} piste en
    # cours, {1} et {3} pistes terminees (une ecriture ou un effacement n affiche plus 100 % pendant sa derniere piste).
    # Plus de pistes vues qu annoncees : barre et compteur restent au total annonce, la piste en cours continue de
    # s afficher. Sans annonce reconnue : barre animee, « piste {0} » seul, comme en 12.10
    if (-not $script:ProgDirty) { return }
    $script:ProgDirty = $false
    $g = Get-GwProgress
    if ($g.Known) {
        if ([string]$stBar.Style -ne 'Continuous' -or $stBar.Maximum -ne $g.Total) { $stBar.Style = 'Continuous'; $stBar.Minimum = 0; $stBar.Maximum = $g.Total }
        if ($stBar.Value -ne $g.Done) { $stBar.Value = $g.Done }
    }
    if (-not $g.Key) { return }
    $txt = if ($g.Known) { (T "piste {0}  ({1}/{2}, {3} %)") -f "$($g.Key)", "$($g.Done)", "$($g.Total)", "$([math]::Round(100 * $g.Done / $g.Total, 0))" }
           else { (T "piste {0}") -f "$($g.Key)" }
    if ($g.Retry) { $txt += ((T "  -  essai {0}") -f "$($g.Retry)") }
    if ([string]$stTrack.Text -ne $txt) { $stTrack.Text = $txt }
}

function Get-EndRuleTotal {
    # Total des pistes annoncees que le minuteur principal (600) passe a la regle de fin d une commande (Get-GwEndRule :
    # « moins de la moitie des pistes annoncees » = operation incomplete). 0 pour gw convert : son annonce donne depuis
    # la 12.11 un total a la barre d etat, mais une image peut porter moins de pistes que le jeu annonce ; la regle reste
    # celle de la 12.10, ou ce total n etait pas lu. Autres commandes : $script:ProgTotal, inchange
    if ([string]$script:ProgHead -ceq 'Converting') { return 0 }
    return [int]$script:ProgTotal
}

function Get-GwCmdUnits([string[]]$gwArgs, [int]$tracks = -1) {
    # Poids estime d une commande gw dans le plan d une etape, d apres ses arguments (tableau, ou une seule chaine) :
    # @{ Fixed ; Per ; Tracks ; Units }, Units = Fixed + Tracks x Per, en secondes estimees ($script:ProgCost, 040 :
    # proportions relevees sur les lecteurs d un seul utilisateur, jamais affichees comme des durees ; 12.12 rc9 : sauf les
    # durees « environ » des cartes de la page « Ecrire », Get-WrModeMinutes, 147). Par piste :
    # effacement ; ecriture, plus le pre-effacement (--pre-erase), plus la verification (sans --no-verify) ; relecture selon
    # --revs. Pistes : c= et h= de --tracks (Get-SpecCount), 0 si elles ne s y lisent pas (l annonce de gw complete alors
    # le poids, Update-Progress) ; $tracks >= 0 : nombre impose. Autre commande (clean, rpm, seek, info...) : poids nul
    $c = $script:ProgCost
    $line = ' ' + ((@($gwArgs) | Where-Object { $null -ne $_ }) -join ' ') + ' '
    $verb = ''
    foreach ($t in @($line.Trim() -split '\s+')) { if ($t -and -not $t.StartsWith('--')) { $verb = $t; break } }
    $per = -1.0
    if ($verb -ceq 'erase') { $per = [double]$c.Erase }
    elseif ($verb -ceq 'write') {
        $per = [double]$c.Write
        if ($line -match '\s--pre-erase\s') { $per += [double]$c.PreErase }
        if ($line -notmatch '\s--no-verify\s') { $per += [double]$c.Verify }
    }
    elseif ($verb -ceq 'read') {
        $per = if ($line -match '\s--revs=(\d+)\s') { [double]$c.ReadBase + [double]$c.ReadRev * [int]$Matches[1] } else { [double]$c.ReadNoRevs }
    }
    if ($per -lt 0) { return @{ Fixed = 0.0; Per = 0.0; Tracks = 0; Units = 0.0 } }
    $n = $tracks
    if ($n -lt 0) {
        $n = 0
        if ($line -match '\s--tracks=(\S+)') {
            $ts = [string]$Matches[1]
            if ($ts -match '(?:^|:)c=([\d,\-]+)') {
                $nc = Get-SpecCount $Matches[1]
                if ($ts -match '(?:^|:)h=([\d,\-]+)') { $n = $nc * (Get-SpecCount $Matches[1]) }
            }
        }
    }
    return @{ Fixed = [double]$c.Fixed; Per = $per; Tracks = [int]$n; Units = ([double]$c.Fixed + [int]$n * $per) }
}

function New-ProgPlan($cmds, $tracks = $null) {
    # Plan d une etape faite de plusieurs commandes gw ($cmds : tableaux d arguments, dans l ordre de leur lancement) :
    # $script:ProgPlan = @{ Units (poids prevu) ; Done (poids des commandes finies) ; Max (plus grande fraction rendue) ;
    # Cmds (poids prevus, par commande) ; Got (commandes recues de Start-Progress) }. Pose la ou l etape construit ses
    # commandes (New-CalibPass, Start-CalibCondition, New-ContentPass ; 12.11, L11 : Start-WriteProgress, Step-WriteProgress,
    # 160) ; retire quand la passe est comptee, a l arret d une calibration, a la fin d une ecriture et au repos
    # (Update-SeqEnd). Ne lance rien et ne modifie aucune commande.
    # 12.11 (L11) : $tracks (facultatif, un nombre par commande, -1 : pistes lues dans ses arguments) : pistes estimees d une
    # commande dont --tracks ne les donne pas (ecriture d une image) ; sans elles, son poids ne serait que sa part fixe
    # jusqu a l annonce de gw, et l etape avancerait trop vite avant elle. Entree marquee Est, corrigee par l annonce
    $u = 0.0
    $l = New-Object System.Collections.Generic.List[object]
    $ti = -1
    foreach ($c in @($cmds)) {
        $ti++
        if ($null -eq $c) { continue }
        $n = if ($null -ne $tracks -and $ti -lt @($tracks).Count) { [int]@($tracks)[$ti] } else { -1 }
        $w = Get-GwCmdUnits ([string[]]@($c)) $n
        if ($n -ge 0) { $w.Est = $true }
        $u += [double]$w.Units
        $l.Add($w)
    }
    $script:ProgPlan = @{ Units = $u; Done = 0.0; Max = 0.0; Cmds = $l.ToArray(); Got = 0 }
    $script:ProgCmd = $null
}

function Get-ProgPlanFrac {
    # Avancement de l etape en cours, de 0 a 1 ; $null sans plan, ou tant que le plan n a recu aucune commande (Start-Gw
    # remplace par un banc de test : l appelant garde alors son calcul par le temps). (poids fini + part de la commande en
    # cours) / max(poids prevu, poids fini + poids de la commande en cours). Part de la commande en cours : des sa
    # premiere ligne de piste, part fixe + pistes terminees x cout par piste ; avant (4 a 6 s en pratique, ou toute la
    # commande si gw n imprime aucune ligne de piste), temps ecoule depuis son lancement, borne a 98 % de son poids.
    # Jamais decroissant dans un plan (Max), 1 au plus : une commande non prevue (reprise d une tete), ou plus de pistes
    # vues que prevu, allonge le plan sans faire reculer la barre, qui attend alors sur place
    $p = $script:ProgPlan
    if (-not $p -or [int]$p.Got -le 0) { return $null }
    $done = [double]$p.Done; $cur = 0.0; $w = 0.0
    $pc = $script:ProgCmd
    if ($pc) {
        $w = [double]$pc.Units
        if ($script:ProgSeen -and $script:ProgSeen.Count -gt 0) {
            $cur = [double]$pc.Fixed + (Get-GwProgress).Done * [double]$pc.Per
            if ($cur -gt $w) { $w = $cur }
        } else {
            $el = if ($script:GwStart -is [datetime]) { ((Get-Date) - $script:GwStart).TotalSeconds } else { 0.0 }
            $cur = [math]::Max(0.0, [math]::Min($el, 0.98 * $w))
        }
    }
    $den = [math]::Max([double]$p.Units, $done + $w)
    $f = if ($den -gt 0) { [math]::Min(1.0, ($done + $cur) / $den) } else { 0.0 }
    if ($f -lt [double]$p.Max) { $f = [double]$p.Max } else { $p.Max = $f }
    return [double]$f
}

function Set-SeqEnd([string]$text, [string]$icon = 'idle', [switch]$NoTime, [switch]$IfNone) {
    # Etat de la barre d etat a poser a la fin de la sequence en cours : le resultat de l operation (restauration,
    # calibration, controle apres ecriture, recherche des lecteurs), sans compteur ni barre. En attente seulement :
    # Update-SeqEnd l applique au repos ; une commande gw qui suit l annule (Start-Progress), un echec du lancement aussi
    # (Set-GwLaunchFailedStatus). Icone : idle, ok ou err ($script:StIcons, 540). Sans -NoTime, l heure suit le texte
    # 12.11 : -IfNone : ne remplace pas un etat deja en attente (arret d une calibration juste apres le verdict d une
    # restauration : Stop-Restore puis Stop-PrecompCalib dans le minuteur et dans le bouton Arreter)
    if ($IfNone -and $null -ne $script:SeqEnd) { return }
    $script:SeqEnd = @{ Text = $text; Icon = $icon; NoTime = [bool]$NoTime }
}

function Clear-SeqEnd {
    # Etat de fin de sequence en attente annule sans qu une commande gw suive : la barre d etat vient de recevoir une
    # consigne qui le remplace (attente de la disquette de destination d une restauration, Enter-RestoreWait, apres une
    # calibration sur une disquette sacrifiee : sans cela, « Annuler » pendant l attente afficherait « Pret. », puis au
    # repos le titre de la calibration)
    $script:SeqEnd = $null
}

function Update-SeqEnd {
    # Minuteur principal (600) : fin de sequence, une fois l application au repos (Get-AppBusy vide) et la fin de la
    # derniere commande gw traitee ($script:GwProc nul, 12.11 L12b). Etat pose par
    # Set-SeqEnd : texte (suivi de l heure), icone, compteur de piste efface, barre masquee. Sans etat pose, apres une
    # sequence de deux commandes gw ou plus : compteur efface et barre masquee, texte de la derniere commande garde ; une
    # commande isolee garde l affichage de la 12.10. Jamais sur un etat d echec de la derniere commande (« ... en echec
    # (code N) », gw non lance : ProgFailed), qui dit la cause : l attente est abandonnee, la barre d etat laissee.
    # Plan de l etape retire. Cout par passage : trois variables, puis Get-AppBusy tant qu une sequence est en cours
    if ($null -eq $script:SeqEnd -and [int]$script:SeqCmds -le 0 -and $null -eq $script:ProgPlan) { return }
    # 12.11 (L12b) : gw sorti mais sa fin pas encore traitee par le minuteur ($script:GwProc pose, HasExited vrai : sortie
    # entre le debut du passage et cette instruction) : sequence pas finie, comme pour le bouton Arreter (540). Sinon plan
    # et commande retires avant que Stop-Progress credite la commande : « Ecriture interrompue » apres une ecriture reussie
    if ($script:GwProc -or (Get-AppBusy)) { return }
    $e = $script:SeqEnd; $n = [int]$script:SeqCmds
    $script:SeqEnd = $null; $script:SeqCmds = 0; $script:ProgPlan = $null; $script:ProgCmd = $null
    if ($script:ProgFailed) { return }
    if ($e) {
        $stOp.Text = $(if ($e.NoTime) { [string]$e.Text } else { [string]$e.Text + '  -  ' + (Get-Date -Format 'HH:mm:ss') })
        $stOp.Image = $(if ($script:StIcons.ContainsKey([string]$e.Icon)) { $script:StIcons[[string]$e.Icon] } else { $script:StIcons.idle })
        $stTrack.Text = ''; $stBar.Visible = $false
    } elseif ($n -ge 2) { $stTrack.Text = ''; $stBar.Visible = $false }
}
