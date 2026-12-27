# ============================== FONCTIONS : PAGE « ECRIRE » (12.12 rc9, interface lot C) =========================
# Page « Ecrire » ($tabWr, 522) : la face de l ecriture d un jeu de la Bibliotheque, d apres les maquettes validees le
# 27/11/2026. Elle ne decide rien d elle-meme. Lecteur qui ecrit (liste du bandeau), lecteur cible (liste « Lecteur
# cible » de l onglet Ecriture), marque de la disquette ($script:LevelBrand) et facon d ecrire (prereglages de
# Set-WritePreset, 140) sont poses sur les controles existants, que l ecriture lit comme avant. « Ce qui va se passer »
# est le plan de l onglet Ecriture (Get-WritePlanCached, 145), complete de la calibration automatique que fait
# l ecriture de la Bibliotheque (Get-WrCalibNote). L ecriture est celle de la Bibliotheque (Start-LibWrite, 130 :
# Start-PresetWrite pour « Rapide » et « Soignee », Start-WriteTabWrite pour « Sur mesure »).
# Trois vues ($script:WrView) : 'form' (choix), 'run' (ecriture en cours : texte et barre de l onglet Ecriture recopies,
# Update-WrRun au minuteur), 'result' (ecran de fin : verdict du controle de toutes les pistes, ou celui de gw seul pour
# une ecriture sans controle, Get-WrResult).
# rc10 : pendant l ecriture, les lignes de « Ce qui va se passer » restent affichees, chacune avec l etat de son etape
# (New-WrSteps, Update-WrSteps, Get-WrStepView) ; « Exporter le rapport » enregistre le journal et le tableau des pistes
# (Export-WrReport).

function Get-WrTitle($sel) {
    # Titre de la page (bande de titre) : « Ecrire « titre », disque 1 sur 3 » ; numero sans total : « disque 2 »
    if (-not $sel) { return (T 'Écrire') }
    $t = (T 'Écrire « {0} »') -f "$($sel.Title)"
    if ([int]$sel.DiskNo -gt 0 -and [int]$sel.DiskTot -gt 0) { $t += ((T ', disque {0} sur {1}') -f "$($sel.DiskNo)", "$($sel.DiskTot)") }
    elseif ([int]$sel.DiskNo -gt 0) { $t += ((T ', disque {0}') -f "$($sel.DiskNo)") }
    return $t
}

function Get-WrSelection {
    # Image choisie dans la Bibliotheque pour la page : @{ Path ; Source ; Title ; DiskNo ; DiskTot ; Rec ; Game } ; $null
    # si rien d ecrivable n est choisi (avis de la Bibliotheque, comme ses boutons d ecriture). Entree d archive : extraite
    # et controlee (Resolve-LibSelection) ; titre de l archive, numero de disque de l entree s il y en a un
    $t = Get-LibWriteTarget
    $sel = Resolve-LibSelection
    if (-not $sel) { return $null }
    if (-not $sel.IsImage) { Show-LibNotice (T 'Ce fichier n''est pas un format image reconnu par gw.'); return $null }
    $rec = $script:LibCur
    $info = $null
    if ($t -and $t.Kind -eq 'zipentry') { try { $info = (Get-LibEntryRecord $t).Info } catch { $info = $null } }
    elseif ($t -and $t.Info) { $info = $t.Info }
    $title = ''
    if ($rec -and $rec.Info -and [string]$rec.Info.Title) { $title = [string]$rec.Info.Title }
    elseif ($info -and [string]$info.Title) { $title = [string]$info.Title }
    else { $title = [System.IO.Path]::GetFileNameWithoutExtension([string]$sel.Path) }
    $dn = 0; $dt = 0
    foreach ($x in @($info, $(if ($rec) { $rec.Info } else { $null }))) {
        if ($x -and [int]$x.DiskNo -gt 0) { $dn = [int]$x.DiskNo; $dt = [int]$x.DiskTot; break }
    }
    return @{ Path = [string]$sel.Path; Source = [string]$sel.Source; IsImage = $true; Title = $title; DiskNo = $dn; DiskTot = $dt; Rec = $rec; Game = $script:LibGameCur }
}

function Open-WritePage {
    # Bouton « Ecrire sur disquette » de la Bibliotheque : image resolue, facon d ecrire de la seance (« Soignee » au
    # premier passage) appliquee aux reglages de l onglet Ecriture sans ligne de journal (Set-WritePreset -Quiet), profil
    # de l image calcule, page affichee. Refus (commande gw ou operation en cours) : avis de la Bibliotheque, rien ne change
    if ($script:GwProc -and -not $script:GwProc.HasExited) { return }
    if ($script:OpOverride) { Show-LibNotice (T 'Une opération est déjà en cours : attendez sa fin ou cliquez sur « Arrêter ».'); return }
    $sel = Get-WrSelection
    if (-not $sel) { return }
    $script:WrSel = $sel
    $script:WrView = 'form'; $script:WrRun = $null; $script:WrResult = $null; $script:WrNote = ''
    if (@('fast', 'slow', 'custom') -notcontains [string]$script:WrMode) { $script:WrMode = 'slow' }
    # Etape 12u : un seul calcul de « Ce qui va se passer » (Update-WritePlanUi, 145), une fois les reglages poses ; journal inchange
    $script:WPlanHold = $true
    try { Set-WrMode ([string]$script:WrMode) -NoRefresh; Update-PrecompForImage $sel.Path }
    finally { $script:WPlanHold = $false; try { Update-WritePlanUi -NoPage } catch { } }
    $tabWr.Text = Get-WrTitle $sel
    Show-Tab $tabWr
    Update-NavRail
    Update-WrPage
}

function Merge-WrTabKeep($keep, $cur) {
    # Etape 12p : reglages propres de l onglet Ecriture (Save-WriteTabState, 300), a rendre a « Sur mesure » : $keep, garde du
    # prereglage pose par la page (@{ Own : reglages d avant ; Set : juste apres }), $cur, etat actuel. Un reglage encore a la
    # valeur du prereglage reprend celle d avant ; un reglage change depuis dans l onglet garde ce choix. Image, lecteur et
    # liste de calibration : toujours ceux du moment ; format : celui d avant seulement pour la meme image ; champs --precomp :
    # avec leur profil (ils suivent l image et le lecteur, sauf en « Manuel »)
    if (-not $keep) { return $cur }
    $own = $keep.Own.Clone(); $set = $keep.Set
    $pf = ([string]$cur.Profile -cne [string]$set.Profile)
    foreach ($k in 'Slow', 'Pre', 'Empty', 'NoVer', 'Retries', 'Precomp', 'Post', 'Repair', 'Tracks', 'Profile', 'Fmt') {
        if ([string]$cur[$k] -cne [string]$set[$k]) { $own[$k] = $cur[$k]; if ($k -ceq 'Fmt') { $own.File = $cur.File; $own.Source = $cur.Source } }
    }
    if ($pf) { $own.P0 = $cur.P0; $own.P1 = $cur.P1 }
    return $own
}

function Restore-WrTabKeep([switch]$Leave) {
    # Etape 12p : « Sur mesure » choisi apres une carte « Rapide » ou « Soignee » : l onglet Ecriture retrouve ses reglages d avant
    # le prereglage (Merge-WrTabKeep), sur l image, le lecteur et le mode de calibration du moment. Etape 12r : -Leave, page
    # quittee (Sync-WrTabKeep) : l image que l onglet avait choisie hors de la page (OwnImg) revient avec eux
    $k = $script:WrTabKeep; $script:WrTabKeep = $null
    if (-not $k) { return }
    $cur = Save-WriteTabState
    $own = Merge-WrTabKeep $k $cur
    if (-not ($Leave -and $k.OwnImg)) {
        if ([string]$own.File -cne [string]$cur.File -or [string]$own.Source -cne [string]$cur.Source) { $own.Fmt = $cur.Fmt }
        $own.File = $cur.File; $own.Source = $cur.Source
    }
    $own.Drive = $cur.Drive; $own.CalMode = $cur.CalMode
    Restore-WriteTabState $own
}

function Enter-WrTabSwap { $script:WrTabSwap = 'hold' }   # etape 12s : reglages rendus ou reposes par un changement de page : calculs du profil differes (Update-PrecompForImage, 220) ; etape 12u : et ceux du plan (Update-WritePlanUi, 145)

function Exit-WrTabSwap {
    # Etape 12s : reglages en place : un seul calcul du profil, sans ligne au journal, et aucun quand rien de ce dont il depend n a
    # change depuis le dernier (Get-WProfileKey, 220). La case --precomp rendue decochee le reste (Set-PrecompFields la recoche).
    # Etape 12u : puis un seul calcul du plan, toujours (des reglages hors de cette cle ont pu changer) ; son erreur ne passe pas a
    # l appelant, qui a encore son etat a poser (Sync-WrTabKeep) ; la vue de la page est refaite par l appelant
    $script:WrTabSwap = 'quiet'
    try {
        if ([string]$script:WProfileKey) { try { if ([string]$script:WProfileKey -ceq [string](Get-WProfileKey)) { return } } catch { } }
        $pc = [bool]$chkWPrecomp.Checked
        Update-PrecompForImage $txtWFile.Text
        if ([bool]$chkWPrecomp.Checked -ne $pc) { $chkWPrecomp.Checked = $pc }
    } finally { $script:WrTabSwap = ''; try { Update-WritePlanUi -NoPage } catch { } }
}

function Sync-WrTabKeep([switch]$Closing, [switch]$Refresh, [switch]$Cancel) {
    # Etape 12r : changement de page (540) et fermeture (600, -Closing) : page « Ecrire » quittee avec « Rapide » ou « Soignee » :
    # l onglet Ecriture retrouve ses reglages (Restore-WrTabKeep) ; retour sur la page, vue des choix : le prereglage est pose de
    # nouveau (WrTabBack). Rien tant qu une operation tourne ou attend (le retour est repris au repos par le minuteur, 600,
    # -Refresh). Operation finie sans ecrire, dont l avis dit les reglages gardes (Hold, Exit-OpOverride, 140) : rien en quittant
    # la page ; a la fermeture, ils sont rendus comme les autres. Fermeture annulee (-Cancel) : reglages de l operation remis
    # (WrTabUndo), l avis reste vrai
    if ($Cancel) {
        $u = $script:WrTabUndo; $script:WrTabUndo = $null
        if ($u) { Enter-WrTabSwap; try { Restore-WriteTabState $u.Cur } finally { Exit-WrTabSwap }; $script:WrTabKeep = $u.Keep; $script:WrTabBack = $false }
        if ($script:WrSel -and $tabs.SelectedTab -eq $tabWr -and [string]$script:WrView -eq 'form') { Update-WrFormView }   # etape 12u : page restee affichee
        return
    }
    if ($Closing) { $script:WrTabUndo = $null }
    if ($script:OpOverride -or -not (Test-OpIdle)) { return }
    if (-not $Closing -and $tabs.SelectedTab -eq $tabWr) {
        if (-not $script:WrTabBack) { return }
        $script:WrTabBack = $false
        $s = $script:WrSel
        if (-not $s -or [string]$script:WrView -ne 'form' -or [string]$script:WrMode -eq 'custom' -or $script:WrTabKeep) { return }
        $other = ([string]$txtWFile.Text -cne [string]$s.Path -or [string]$script:PresetSource -cne [string]$s.Source)
        Enter-WrTabSwap
        try { Set-WrMode ([string]$script:WrMode) -NoRefresh } finally { Exit-WrTabSwap }
        $script:WrTabKeep.OwnImg = $other
        if ($Refresh) { Update-WrPage }
        return
    }
    if (-not $script:WrTabKeep -or ($script:WrTabKeep.Hold -and -not $Closing)) { return }
    if ($script:WrTabKeep.Hold) { $script:WrTabUndo = @{ Keep = $script:WrTabKeep; Cur = (Save-WriteTabState) } }
    Enter-WrTabSwap
    try { Restore-WrTabKeep -Leave } finally { Exit-WrTabSwap }
    $script:WrTabBack = $true
}

function Set-WrMode([string]$mode, [switch]$NoRefresh) {
    # Carte choisie : « Rapide » ('fast') et « Soignee » ('slow') : prereglage de la Bibliotheque sur l image de la page
    # (Set-WritePreset -Quiet : memes reglages qu au lancement, qui le rejoue avec son journal) ; « Sur mesure » ('custom') :
    # reglages de l onglet Ecriture gardes tels quels, image de la page posee dans l onglet s il en a une autre.
    # Etape 12p : ouvrir la page pose le prereglage aussitot ; les reglages que l onglet avait avant sont gardes (WrTabKeep) et
    # rendus a « Sur mesure » ; oublies apres une ecriture de la page ou de la Bibliotheque (Exit-OpOverride, 140 : l onglet garde
    # alors les siens) et quand une operation part du bouton de l onglet (520)
    if (@('fast', 'slow', 'custom') -notcontains $mode) { return }
    $script:WrMode = $mode
    $s = $script:WrSel
    if ($s) {
        if ($mode -eq 'custom') {
            Restore-WrTabKeep
            if ([string]$txtWFile.Text -cne [string]$s.Path) { $txtWFile.Text = $s.Path; $script:PresetSource = $s.Source }
        } else {
            $own = Merge-WrTabKeep $script:WrTabKeep (Save-WriteTabState)
            Set-WritePreset $mode $s.Path $s.Source -Quiet
            $script:WrTabKeep = @{ Own = $own; Set = (Save-WriteTabState); OwnImg = [bool]($script:WrTabKeep -and $script:WrTabKeep.OwnImg) }
        }
    }
    if (-not $NoRefresh) { Update-WrPage }
}

function Get-WrBrands([string]$drive) {
    # Marques deja mesurees avec le lecteur qui ecrit (memoire des marques, $script:LevelBrands), dans l ordre alphabetique,
    # sans doublon a la casse pres ; la derniere marque choisie s y ajoute si elle manque
    $seen = @{}; $out = [System.Collections.Generic.List[string]]::new()
    foreach ($en in @($script:LevelBrands)) {
        if (-not $en -or [string]$en.Drive -cne $drive) { continue }
        $n = ([string]$en.Brand).Trim()
        if (-not $n) { $n = ([string]$en.Name).Trim() }
        if ($n -and -not $seen.ContainsKey($n.ToLowerInvariant())) { $seen[$n.ToLowerInvariant()] = $true; $out.Add($n) }
    }
    $cur = ([string]$script:LevelBrand).Trim()
    if ($cur -and -not $seen.ContainsKey($cur.ToLowerInvariant())) { $out.Add($cur) }
    return @($out | Sort-Object)
}

function Set-WrBrand([string]$text) {
    # Marque saisie ou choisie : derniere marque choisie (lue par l ecriture, Get-WriteFactorPlan, 140), a la casse d une
    # marque deja connue ; vide : non precisee
    $t = ([string]$text).Trim()
    foreach ($n in @(Get-WrBrands ([string]$cmbDrive.Text))) { if ($n.ToLowerInvariant() -ceq $t.ToLowerInvariant()) { $t = $n; break } }
    if ([string]$script:LevelBrand -ceq $t) { return }
    $script:LevelBrand = $t
    $script:WPlanMemo = $null
    Update-WrPage
}

function Get-WrDriveLine {
    # Ligne sous les listes : refus de l ecriture pour le lecteur cible (encre d erreur) ; lecteur cible avec ses courbes
    # croisees (vert) ; lecteur cible sans effet et sa raison (gris) ; meme lecteur : calibration a jour de la famille de
    # l image (vert), rien sinon (la calibration automatique est dite dans « Ce qui va se passer »). @{ Text ; Ink }
    $r = @{ Text = ''; Ink = 'muted' }
    $img = [string]$txtWFile.Text; $fmt = [string]$cmbWFmt.Text
    if (-not $img) { return $r }
    $slow = [bool]$chkWSlow.Checked
    $tw = Get-TargetWriteInfo $img $fmt $slow
    $src = Get-DriveLabel ([string]$tw.Src)
    if ($tw.Block) { $r.Text = [string]$tw.Block; $r.Ink = 'err'; return $r }
    if ($tw.Tgt) {
        $tl = Get-DriveLabel ([string]$tw.Tgt)
        if ($tw.Applies) {
            $d = @(@($tw.Curves) | Where-Object { $_ -and [string]$_.Date } | ForEach-Object { [string]$_.Date })
            $ds = if ($d.Count -gt 0) { ([string]$d[0] -split ' ')[0] } else { '' }
            $r.Text = if ($ds) { (T 'Réglage {0} → {1} fait le {2}.') -f "$src", "$tl", "$ds" } else { (T 'Réglage {0} → {1} en place.') -f "$src", "$tl" }
            $r.Ink = 'ok'
        } elseif ($tw.Why) { $r.Text = (T 'Lecteur cible sans effet sur cette écriture : {0}.') -f "$($tw.Why)" }
        return $r
    }
    $kind = Get-WriteLevelKind $img $fmt
    if ($kind -ne 'dd') { return $r }
    $fam = Get-ImageFamily $img $fmt
    $nc = (Get-CalibCylinders $img $fmt).NCyl
    $nc = if ($null -eq $nc) { 80 } else { [math]::Max(2, [math]::Min(84, [int]$nc)) }
    if ((Get-CalibState $fam $slow $nc) -ne 'ok') { return $r }
    $k = if ($slow) { "${fam}_h0" } else { $fam }
    $cv = $script:PrecompCurves[$k]
    $ds = if ($cv -and [string]$cv.Date) { ([string]$cv.Date -split ' ')[0] } else { '' }
    if ($ds) { $r.Text = (T 'Calibration du lecteur {0} pour cette image faite le {1}.') -f "$src", "$ds"; $r.Ink = 'ok' }
    return $r
}

function Get-WrNoMeasureWhy([string]$mode, [string]$img, [string]$fmt) {
    # Etape 12u : « Rapide » et « Soignee » (Start-PresetWrite, 140) ne mesurent la disquette que si la calibration du lecteur est a
    # jour (Get-CalibState 'ok') ; sinon calibration automatique puis ecriture, ou, pour un lecteur cible avec effet, ecriture sans
    # mesure. Le plan de l onglet (Get-WritePlan, 145) n a pas cette condition : son bouton ne calibre jamais. Raison de l ecriture
    # sans mesure, '' si rien ne l empeche ici. Hors du champ : « Sur mesure » (bouton de l onglet), test rapide et restauration (la
    # mesure y precede cette condition). Memes lectures que Start-PresetWrite
    if (@('fast', 'slow') -notcontains $mode -or $script:Restore -or $cmbWCalMode.SelectedIndex -eq 2 -or (Get-WriteLevelKind $img $fmt) -ne 'dd') { return '' }
    $heads = ($mode -eq 'slow')
    $nc = (Get-CalibCylinders $img $fmt).NCyl
    $nc = if ($null -eq $nc) { 80 } else { [math]::Max(2, [math]::Min(84, [int]$nc)) }
    if ((Get-CalibState (Get-ImageFamily $img) $heads $nc) -eq 'ok') { return '' }
    if (-not (Get-TargetWriteInfo $img $fmt $heads).Applies) { return (T 'calibration automatique du lecteur à la place') }
    return ((T 'calibration {0} du lecteur absente ou à refaire') -f $(if ($heads) { (T 'par tête') } else { (T 'commune') }))
}

function Get-WrCardFmt([string]$mode, [string]$fmt) {
    # Etape 12u : format qui vaut pour la duree d une carte : celui de l onglet ($fmt) pour la facon choisie ; pour une autre, celui
    # que son prereglage poserait sur l image de la page (Set-WritePreset, 140, memes regles) : « Sur mesure » peut en garder un qui
    # n est pas celui de l image
    $s = $script:WrSel
    if (-not $s -or $mode -ceq [string]$script:WrMode) { return $fmt }
    try {
        $p = [string]$s.Path; $src = $(if ($s.Source) { [string]$s.Source } else { $p })
        if ($p -match '\.adf$') { return $(if (Test-AdfHd $p) { 'amiga.amigados_hd' } else { 'amiga.amigados' }) }
        if ([string]$txtWFile.Text -eq $p -and [string]$script:PresetSource -eq $src -and (Test-NeedsFormat $p)) { return $fmt }
        return '(auto)'
    } catch { return $fmt }
}

function Get-WrCalibNote([string]$mode) {
    # « Rapide » et « Soignee » (Start-PresetWrite, 140) : calibration automatique du lecteur avant l ecriture quand celle de
    # la famille de l image manque ou est a refaire. Memes conditions que Start-PresetWrite : image calibrable en double
    # densite (Get-WriteLevelKind, « memes regles »), sans lecteur cible avec effet (ni calibration automatique ni mesure),
    # liste « Calibration precomp » autre que le test rapide ; etat de Get-CalibState. Texte du segment, '' sinon
    if (@('fast', 'slow') -notcontains $mode) { return '' }
    $img = [string]$txtWFile.Text; $fmt = [string]$cmbWFmt.Text
    if (-not $img -or -not (Test-Path -LiteralPath $img)) { return '' }
    if ((Get-WriteLevelKind $img $fmt) -ne 'dd') { return '' }
    $tw = Get-TargetWriteInfo $img $fmt ($mode -eq 'slow')
    if ($tw.Applies -or $tw.Block) { return '' }
    if ($cmbWCalMode.SelectedIndex -eq 2) { return '' }
    $fam = Get-ImageFamily $img
    $heads = ($mode -eq 'slow')
    $nc = (Get-CalibCylinders $img $fmt).NCyl
    $nc = if ($null -eq $nc) { 80 } else { [math]::Max(2, [math]::Min(84, [int]$nc)) }
    if ((Get-CalibState $fam $heads $nc) -eq 'ok') { return '' }
    $kind = if ($heads) { (T 'par tête') } else { (T 'commune') }
    return ((T 'calibration automatique {0} du lecteur ({1}) : un motif de test est écrit sur la disquette, puis l''image') -f "$kind", (Get-CalibFamilyName $fam))
}

function Test-WrModeMeasure([string]$mode, [string]$img, [string]$fmt) {
    # 12.15 rc2 (D6) : mesure sur l image comptee dans la duree annoncee de la « Soignee ». Etape 12u : exactement quand « Ce
    # qui va se passer » l annonce : memes decisions que Get-WritePlan (145) : Get-WriteLevelPlan (140), puis
    # Get-LevelBeforeWritePlan (260 : repli, refus, reference insuffisante), fenetre de la mesure qui ne decide pas d ecrire
    # sans mesure (measureAsk) ; et calibration du lecteur a jour, sans laquelle l ecriture ne mesure pas (Get-WrNoMeasureWhy, lue
    # aussi par Get-WrPlanLines). Jamais en restauration. Erreur : non comptee
    if ($mode -ne 'slow' -or $script:Restore -or -not $img) { return $false }
    # Format du prereglage (Get-WrCardFmt), avant la signature, qui le lit ; variable locale, comme plus bas
    $fmt = Get-WrCardFmt $mode $fmt
    if ($fmt -cne [string]$cmbWFmt.Text) { $cmbWFmt = @{ Text = $fmt } }
    # Reponse gardee (elle lit l image) tant que la ligne du plan le serait : meme signature (Get-WritePlanSig, 145)
    $own = ([string]$script:WrMode -ceq 'slow')
    $sig = ''; try { $sig = "$own`n" + (Get-WritePlanSig) } catch { }
    if ($sig -and $script:WrMeasMemo -and [string]$script:WrMeasMemo.Sig -ceq $sig) { return [bool]$script:WrMeasMemo.On }
    if (-not $own) {
        # Autre facon choisie : l onglet n a pas encore ce que « Soignee » y poserait (Set-WritePreset, 140) : profil « Auto »,
        # precompensation, champ Pistes sans c= ni h=. Variables LOCALES, a la place des controles que lisent les decisions
        # appelees d ici (portee dynamique) : aucun controle n est touche
        $xt = ([string](Get-TSpecExtras $txtWTracks.Text)).TrimStart(':')
        $cmbWProfile = @{ SelectedIndex = 0 }; $chkWPrecomp = @{ Checked = $true }; $chkWSlow = @{ Checked = $true }
        $chkWEraseEmpty = @{ Checked = $false }; $txtWTracks = @{ Text = $xt }
    }
    $on = $false
    try {
        $wp = Get-WriteLevelPlan $img $fmt 'slow'
        if ($wp.Kind -ne 'none') { $on = ([string](Get-LevelBeforeWritePlan ([string]$wp.LbMode) $false ([bool]$wp.LbMeasure)).Kind -ceq 'content' -and [string](Get-Setting 'measureAsk') -cne 'nomeasure' -and -not (Get-WrNoMeasureWhy 'slow' $img $fmt)) }
    } catch { return $false }
    if ($sig) { $script:WrMeasMemo = @{ Sig = $sig; On = $on } }
    return $on
}

function Get-WrModeMinutes([string]$mode) {
    # Duree estimee d une facon d ecrire, en minutes entieres (arrondi au-dessus), d apres le poids des commandes de la
    # barre d avancement (Get-GwCmdUnits, 110 : couts par piste releves en secondes) : commandes que l ecriture lancerait,
    # sur les pistes de l image (160 si elles ne se lisent pas). Rapide : effacement haute frequence (double densite),
    # ecriture des deux tetes avec la verification de gw. Soignee : prechauffage s il est demande, effacement, une ecriture
    # par tete (sans la verification de gw quand la verification du contenu la remplace, Get-WriteContentPlan), relecture
    # du controle (3 tours) ; ni les reecritures ni la mesure de la disquette. Sur mesure, image absente : $null.
    # 12.15 rc2 (D6) : la « Soignee » compte aussi une passe de reecriture sur WrRewriteShare des pistes (effacement en
    # double densite, ecriture, relecture de 3 tours) et, quand elle precede l ecriture (Test-WrModeMeasure), la mesure sur
    # l image (Get-ContentMeasureMinutes, 276 : 40 cylindres, 80 pistes, 3 passes, sans prechauffage : celui de
    # l ecriture la precede et l ecriture qui suit le saute)
    # 12.15 rc3 : « Soignee » avec la table par motif (Test-PatternLikely, 143) : ecriture sans la verification de gw, plus une
    # minute (conversion de l image et preparation du flux) [estimation de la conception]. Champ Pistes : ce que « Soignee » en
    # garde (Set-WritePreset, 140 : pas, tetes echangees) ; limite : profil autre qu « Auto » ou precompensation decochee dans
    # l onglet, que « Soignee » remettrait, laissent la table hors du compte
    # Etape 12u : « Soignee » : controle non applicable (Get-WriteCheckBlocker, 170 : haute densite, GCR, FM, secteurs durs, TG43) : ni
    # relecture ni reecriture ; pre-effacement par gw write (Get-EraseMode, 150 : haute densite, secteurs durs, TG43, --densel) :
    # pas de passes d effacement
    $img = [string]$txtWFile.Text; $fmt = [string]$cmbWFmt.Text
    if (@('fast', 'slow') -notcontains $mode -or -not $img) { return $null }
    $fmt = Get-WrCardFmt $mode $fmt                       # etape 12u : format du prereglage de la carte ; variable locale, lue par les decisions
    if ($fmt -cne [string]$cmbWFmt.Text) { $cmbWFmt = @{ Text = $fmt } }
    $n = 160
    try { $set = Get-ImageTrackSet $img; if ($null -ne $set -and $set.Count -gt 0) { $n = $set.Count } } catch { }
    $hd = $false; try { $hd = [bool](Test-ImageHighDensity $img $fmt) } catch { }
    $u = { param($a, [int]$k) [double](Get-GwCmdUnits ([string[]]$a) $k).Units }
    $blk = ''; $noEr = $hd
    if ($mode -eq 'slow') {
        try { $blk = [string](Get-WriteCheckBlocker $img $fmt) } catch { $blk = '' }
        try { if ([string](Get-EraseMode $hd) -ceq 'pre') { $noEr = $true } } catch { }
    }
    $pre = if ($noEr) { @('--pre-erase') } else { @() }
    $sec = 0.0
    # 12.15 : effacement en N passes en ecriture lente (Get-WriteErasePasses, 150) ; rapide : un seul
    if (-not $noEr) { $sec += [int](Get-WriteErasePasses ($mode -eq 'slow')) * (& $u @('erase') $n) }
    # 12.15 rc3 : passes ajoutees aux pistes difficiles (Get-HardErasePlan, 150), une commande par groupe de pistes. Celles des
    # reecritures (regle B, 170) ne sont pas comptees : la passe prevue plus bas porte sur WrRewriteShare des pistes, au-dela
    # de HardRewriteMaxTracks pour une image de 160 pistes, ou l effacement est celui d avant
    if (-not $noEr -and $mode -eq 'slow') {
        try {
            $he = Get-HardErasePlan $img $fmt $true (Get-EraseMode $hd) ([int](Get-WriteErasePasses $true)) (Get-WriteEraseKeys $img $fmt '' ([int[]]@(0, 1))) (Get-TargetWriteInfo $img $fmt $true)
            if (@($he.Keys).Count -gt 0) { foreach ($ts in (Get-EraseTSpecs $he.Keys)) { $sec += ([int]$he.Pre + [int]$he.Post) * (& $u @('erase', "--tracks=$ts") -1) } }
        } catch { }
    }
    if ($mode -eq 'fast') { $sec += & $u (@('write') + $pre) $n }
    else {
        $by = $false
        try {
            $opts = @('write') + @(Get-CommonArgs) + @(Get-WriteFormatArgs)
            $by = [bool](Get-WriteContentPlan $img $true @{ Post = $true; Blocker = $blk } (Get-EraseMode $hd) '' $opts).On
        } catch { $by = $false }
        try {
            if (Test-PatternOn) {
                $xt = ([string](Get-TSpecExtras $txtWTracks.Text)).TrimStart(':')
                $wh = Get-WriteHeads $img $xt $true ([bool]$chkWEraseEmpty.Checked)
                if (Test-PatternLikely $img $true (Get-TargetWriteInfo $img $fmt $true) @{ Post = $true; Blocker = $blk } $wh.Heads $xt $opts (Get-EraseMode $hd) -Preset) { $by = $true; $sec += 60.0 }
            }
        } catch { }
        # Cloture de l etape 5 : flux brut ecrit tel quel (Test-RawFluxWrite, 140) : gw ne le verifie pas (journaux du
        # 19/12/2026 : 37 s par tete contre 84 s pour une ecriture verifiee) : pas de cout de verification
        $raw = $false; try { $raw = [bool](Test-RawFluxWrite $img $fmt) } catch { $raw = $false }
        $nv = if ($by -or $raw) { @('--no-verify') } else { @() }
        $h = [int][math]::Ceiling($n / 2)
        $sec += 2 * (& $u (@('write') + $pre + $nv) $h)
        if (-not $blk) { $sec += 2 * (& $u @('read', '--revs=3') $h) }
        if ($chkWWarm -and $chkWWarm.Checked -and $numWWarmMin) { $sec += 60.0 * [double]$numWWarmMin.Value }
        $q = [int][math]::Ceiling($n * [double]$script:WrRewriteShare)
        if ($q -gt 0 -and -not $blk) {
            if (-not $noEr) { $sec += & $u @('erase') $q }
            $sec += & $u (@('write') + $pre + $nv) $q
            $sec += & $u @('read', '--revs=3') $q
        }
        if (Test-WrModeMeasure $mode $img $fmt) { $sec += 60.0 * [double](Get-ContentMeasureMinutes 80 3 -NoWarmup) }
    }
    return [int][math]::Ceiling($sec / 60.0)
}

function Get-WrPlanLines($p, [string]$mode) {
    # Lignes de « Ce qui va se passer » : refus seul (encre d erreur) ; sinon un segment du plan par ligne (majuscule, point
    # final ; segment critique a l encre d avertissement), la calibration automatique de la Bibliotheque en tete
    # (Get-WrCalibNote), et le remplacement du contenu de la disquette en dernier. @( @{ T ; Ink ; K ; Skip ; Tie } )
    # rc10 : chaque ligne porte la cle de son segment (K, Get-WritePlan, 145 : 'calib', 'src', 'measure', 'factor', 'erase',
    # 'heads', 'target', 'check', 'verify', 'zones', 'adv', 'replace' ; 'info' sans cle), Skip (etape sans objet) et Tie
    # (verification : 'check', faite au controle, ou 'heads', par gw pendant l ecriture) ; les lignes suivent l ordre ou
    # les etapes se font (Get-WrLineRank) : le suivi de l ecriture les reprend dans le meme ordre
    # rc11 (essai de l utilisateur du 30/11/2026) : controle avec des passes de reecriture (TC, Rep du segment) : deux
    # lignes, le controle (relecture de toutes les pistes) puis les reecritures ('rewrite'), la verification du contenu
    # entre les deux : le suivi montre la relecture, son resultat, puis les passes de reecriture, dans l ordre ou elles se font
    $out = [System.Collections.Generic.List[object]]::new()
    $cap = { param($s) $s = ([string]$s).Trim(); if ($s.Length -gt 0) { $s = $s.Substring(0, 1).ToUpper() + $s.Substring(1) }; if ($s -and -not $s.EndsWith('.')) { $s += '.' }; $s }
    if (-not $p) { return @() }
    if ($p.Refuse) { $out.Add(@{ T = [string]$p.Refuse; Ink = 'err'; K = 'refuse'; Skip = $false; Tie = '' }); return @($out) }
    $cn = Get-WrCalibNote $mode
    if ($cn) { $out.Add(@{ T = (& $cap $cn); Ink = 'warn'; K = 'calib'; Skip = $false; Tie = '' }) }
    # 12.15 rc3 : table par motif (segment 'pattern', ou 'patternoff' : non employee, Get-WritePlan) : dite a la suite de la ligne du lecteur cible : une
    # ligne de plus ferait retirer « Tout ce que contient la disquette sera remplace » (Select-WrLines, huit au plus)
    # 12.15 rc3 : de meme, effacement renforce des pistes difficiles (segment 'harderase') a la suite de la ligne de l effacement
    $hds = @(@($p.Segs) | Where-Object { $_ -and [string]$_.K -ceq 'harderase' })
    $pts = @(@($p.Segs) | Where-Object { $_ -and @('pattern', 'patternoff') -ccontains [string]$_.K })
    $ptj = ($pts.Count -gt 0 -and @(@($p.Segs) | Where-Object { $_ -and [string]$_.K -ceq 'target' }).Count -gt 0)
    foreach ($s in @($p.Segs)) {
        if (-not ($s -and [string]$s.T)) { continue }
        if ([string]$s.K -ceq 'harderase') { continue }
        # Etape 12u : mesure annoncee par le plan de l onglet, que cette facon d ecrire ne ferait pas (Get-WrNoMeasureWhy)
        if ([string]$s.K -ceq 'measure' -and -not $s.Skip) {
            $nm = ''; try { $nm = [string](Get-WrNoMeasureWhy $mode ([string]$txtWFile.Text) ([string]$cmbWFmt.Text)) } catch { $nm = '' }
            if ($nm) { $s = @{ T = ((T 'sans mesure de la disquette ({0})') -f $nm); Crit = $true; K = 'measure'; Skip = $true } }
        }
        if ($hds.Count -gt 0 -and [string]$s.K -ceq 'erase') { $s = @{ T = ([string]$s.T + (T ' ; ') + [string]$hds[0].T); Crit = $s.Crit; K = 'erase'; Skip = $s.Skip; Tie = $s.Tie } }
        if ($ptj -and @('pattern', 'patternoff') -ccontains [string]$s.K) { continue }
        if ($ptj -and [string]$s.K -ceq 'target') { $s = @{ T = ([string]$s.T + (T ' ; ') + [string]$pts[0].T); Crit = $s.Crit; K = 'target'; Skip = $s.Skip; Tie = $s.Tie } }
        $ink = $(if ($s.Crit) { 'warn' } else { 'text' })
        if ([string]$s.K -ceq 'check' -and -not $s.Skip -and [string]$s.TC -and [int]$s.Rep -gt 0) {
            $out.Add(@{ T = (& $cap ([string]$s.TC)); Ink = $ink; K = 'check'; Skip = $false; Tie = '' })
            # 12.13 : correction de zones ou d une tete entiere prevue (segment 'zones', Get-WritePlan) : les passes
            # reecrivent aussi ces pistes (essai de l utilisateur du 03/12/2026 : etape annoncee « pistes faibles » seulement)
            $fxp = (@(@($p.Segs) | Where-Object { $_ -and [string]$_.K -ceq 'zones' }).Count -gt 0)
            $rwt = $(if ($fxp) { (T "réécriture des pistes faibles ou écartées de l'attendu, {0} passe(s) au plus") -f "$([int]$s.Rep)" } else { (T 'réécriture des pistes faibles, {0} passe(s) au plus') -f "$([int]$s.Rep)" })
            $out.Add(@{ T = (& $cap $rwt); Ink = 'text'; K = 'rewrite'; Skip = $false; Tie = '' })
            continue
        }
        $out.Add(@{ T = (& $cap ([string]$s.T)); Ink = $ink; K = $(if ($s.K) { [string]$s.K } else { 'info' }); Skip = [bool]$s.Skip; Tie = [string]$s.Tie })
    }
    $out.Add(@{ T = (T 'Tout ce que contient la disquette sera remplacé.'); Ink = 'text'; K = 'replace'; Skip = $false; Tie = '' })
    $sorted = [System.Collections.Generic.List[object]]::new()
    for ($rk = 0; $rk -le 13; $rk++) { foreach ($x in $out) { if ((Get-WrLineRank $x) -eq $rk) { $sorted.Add($x) } } }
    return @($sorted)
}

function Get-WrLineRank($l) {
    # rc10 : rang d une ligne de « Ce qui va se passer » dans l ordre ou les etapes se font : calibration, image, mesure
    # de la disquette (et son facteur), effacement, ecriture (et la verification de gw qu elle fait), lecteur cible,
    # controle, verification du contenu, reecritures (rc11), zones, options et autres lignes, remplacement du contenu
    switch ([string]$l.K) {
        'calib' { return 0 } 'src' { return 1 } 'measure' { return 2 } 'factor' { return 3 } 'erase' { return 4 } 'heads' { return 5 }
        'verify' { if ([string]$l.Tie -ceq 'check') { return 9 } else { return 6 } }
        'target' { return 7 } 'check' { return 8 } 'rewrite' { return 10 } 'zones' { return 11 } 'replace' { return 13 }
    }
    return 12
}

function Select-WrLines($lines, [int]$max) {
    # rc11 (essai de l utilisateur du 30/11/2026) : lignes montrees, les memes dans « Ce qui va se passer » et dans le suivi
    # de l ecriture : au plus $max (etiquettes de « Ce qui va se passer », $script:WrPlanLabels, 522) ; au-dela, lignes
    # d information retirees d abord, en partant de la fin : options avancees, zones, lecteur qui ecrit (deja dit a
    # l etape 1), autres lignes, remplacement du contenu. Jamais une etape ni une ligne a l encre d avertissement ; ce qui
    # depasse encore est laisse a l appelant (« … et N autre(s) point(s) » avant le lancement)
    $out = [System.Collections.Generic.List[object]]::new()
    foreach ($l in @($lines)) { if ($l) { $out.Add($l) } }
    foreach ($drop in @('adv', 'zones', 'src', 'info', 'replace')) {
        for ($i = $out.Count - 1; $i -ge 0 -and $out.Count -gt $max; $i--) { if ([string]$out[$i].K -ceq $drop -and [string]$out[$i].Ink -cne 'warn') { $out.RemoveAt($i) } }
    }
    return @($out)
}

function Start-WrWrite {
    # Bouton « ECRIRE LA DISQUETTE » : ecriture de la Bibliotheque avec la facon choisie (Start-LibWrite, 130 : surcharge
    # d operation, journal, prereglage rejoue, calibration automatique, ecriture), suivie sur la page (vue 'run') ; refus
    # du plan (bouton grise) ou operation deja en cours : rien
    $s = $script:WrSel
    if (-not $s) { return }
    if ($script:GwProc -and -not $script:GwProc.HasExited) { return }
    if ($script:OpOverride) { Set-WrNote (T 'Une opération est déjà en cours : attendez sa fin ou cliquez sur « Arrêter ».'); return }
    if (-not (Test-Path -LiteralPath $s.Path)) { Set-WrNote (T 'Fichier image introuvable.'); return }
    $p = $null; try { $p = Get-WritePlanCached } catch { $p = $null }
    if ($p -and $p.Refuse) { return }
    $script:WrNote = ''
    $script:WriteProgLast = $null; $script:LibOpLast = $null; $script:GwWrProtFirst = $false
    # rc10 : Steps, lignes du suivi (New-WrSteps : celles de « Ce qui va se passer ») ; Reach, rang de l etape la plus
    # avancee vue (Update-WrSteps) ; VerT, resultat de la verification du contenu une fois faite. 12.15 rc3 : table par motif
    # annoncee : StepsAlt, lignes de la meme ecriture sans elle, montrees si elle est ecartee au lancement (NoPat)
    $alt = $null
    if ($p -and @(@($p.Segs) | Where-Object { $_ -and [string]$_.K -ceq 'pattern' }).Count -gt 0) { try { $alt = @(New-WrSteps (Get-WritePlan -NoPattern) ([string]$script:WrMode)) } catch { $alt = $null } }
    $script:WrRun = @{ Start = (Get-Date); Mode = [string]$script:WrMode; Sel = $s; Last = $script:LastCheck; Done = $false; Drive = [string]$cmbDrive.Text; Target = [string](Get-TargetDrive); Text0 = [string]$lblWCal.Text
                       Steps = @(New-WrSteps $p ([string]$script:WrMode)); Reach = -1; VerT = ''; StepsAlt = $alt
                       Ctl = (Get-WrCtl $p); Erase = $script:EraseLog }
    $script:WrView = 'run'
    Update-WrPage
    Start-UnattendedWrite
    Start-LibWrite ([string]$script:WrMode) $s
}

function Get-WrCtl($p) {
    # Etape 12p : ce que l ecran de fin (Get-WrResult) doit savoir du plan au lancement : Ask, controle de toutes les pistes prevu
    # ('yes'), non demande ('no') ou non applicable ('na') ; Why, raison qui l empeche (Get-WriteCheckBlocker, 170, '' sans raison ;
    # lue meme quand il n est pas demande : « Soignee » ne le ferait pas non plus) ; NoVer, gw ne verifie aucune piste
    $c = @{ Ask = ''; Why = ''; NoVer = $false }
    if ($p) {
        foreach ($s in @($p.Segs)) {
            if (-not $s) { continue }
            if ([string]$s.K -ceq 'check') { $c.Ask = $(if (-not $s.Skip) { 'yes' } elseif ($s.Crit) { 'na' } else { 'no' }) }
            if ([string]$s.K -ceq 'verify') { $c.NoVer = [bool]($s.Skip -or [string]$s.Tie -ceq 'check') }
        }
    }
    try { $c.Why = [string](Get-WriteCheckBlocker ([string]$txtWFile.Text) ([string]$cmbWFmt.Text)) } catch { $c.Why = '' }
    return $c
}

function Set-WrNote([string]$text) {
    # Avis de la page, a droite du bouton d ecriture (vue 'form'), a la place de la consigne d insertion
    $script:WrNote = $text
    Update-WrPage
}

function Update-WrRun {
    # Minuteur principal, apres la barre de l onglet Ecriture (Update-WriteProgress) : pendant une ecriture lancee de la
    # page, texte et barre de l onglet recopies dans la vue 'run' ; a la fin (operation de la Bibliotheque levee, rien ne
    # tourne, barre de l ecriture retiree) : ecran de fin (Get-WrResult), ou retour aux choix quand rien n a ete ecrit
    $r = $script:WrRun
    if (-not $r -or $r.Done) { return }
    Update-WrSteps $r                                     # rc10 : etat des etapes, meme page non affichee
    if ($script:WrView -eq 'run' -and $tabs.SelectedTab -eq $tabWr) { Update-WrRunView }
    if ($script:OpOverride -and [string]$script:OpOverride.Kind -eq 'library') { return }
    if ($script:WriteProg -or -not (Test-OpIdle)) { return }
    $r.Done = $true
    $res = Get-WrResult $r
    # 12.15 rc3 (etape 12i) : table par motif : disquette a mesurer avec le lecteur cible, disquettes qui n apprendront plus rien
    if ($res) { try { $pa = [string](Get-PatternRunAdvice $r ([string]$res.Kind)); if ($pa) { $res.Advice = ([string]$res.Advice + "`n" + $pa).TrimStart("`n") } } catch { } }
    if (-not $res) {
        $script:WrView = 'form'
        $lo = $script:LibOpLast
        $script:WrNote = if ($lo -and $lo.Refused) { (T 'Écriture refusée : voir « Ce qui va se passer » et le journal.') } else { (T "Rien n'a été écrit : voir le journal.") }
        # 12.16 : disquette protegee, refusee des la premiere commande (110) : aucune piste n a pu etre effacee
        # ou ecriture d essai de la calibration arretee par le surveillant : ce n est pas l effacement de cette image
        if ($lo -and $lo.Hang -and -not $lo.Refused) { $script:WrNote = (T "Écriture annulée : gw ne répondait plus pendant une écriture d'essai. Voir le journal.") }
        elseif ($script:GwWrProtFirst -and -not ($lo -and $lo.Refused)) { $script:WrNote = (T "Disquette protégée en écriture : rien n'a été effacé ni écrit. Retirez la protection, puis relancez l'écriture.") }
        # Etape 12p : arret pendant l effacement de cette ecriture : l ancien contenu n est plus entier
        elseif ($script:EraseLog -and -not [object]::ReferenceEquals($script:EraseLog, $r.Erase) -and (Test-WriteErased)) { $script:WrNote += ' ' + (T 'Les pistes déjà effacées sont vierges.') }
        elseif ($script:EraseLog -and -not [object]::ReferenceEquals($script:EraseLog, $r.Erase) -and (Get-WriteErasedOne)) { $script:WrNote += ' ' + ((T 'La piste {0} a peut-être été effacée.') -f (Get-WriteErasedOne)) }   # etape 12r
        Update-WrPage
        return
    }
    $script:WrResult = $res
    $script:WrView = 'result'
    Update-WrPage
}

function New-WrSteps($p, [string]$mode) {
    # rc10 (demande de l utilisateur du 29/11/2026) : lignes du suivi d une ecriture lancee de la page : celles de « Ce qui
    # va se passer » (Get-WrPlanLines), dans le meme ordre, chacune avec son etat (State : 'todo', 'run', 'done', 'skip' ;
    # Update-WrSteps) et ses textes pendant (RunT) et apres (DoneT) l etape. rc11 : les lignes que « Ce qui va se passer »
    # montre (Select-WrLines, au plus autant que ses etiquettes et que celles du suivi, $script:WrStepLabels, 522) ; au-dela
    # des etiquettes du suivi, les dernieres retirees
    # rc11 (essai de l utilisateur du 30/11/2026) : seules les etapes (calibration, mesure, effacement, ecriture, controle,
    # verification, reecritures) changent d etat ; les lignes d information (lecteur qui ecrit, facteur, lecteur cible,
    # zones, options, remplacement du contenu) gardent leur puce ('info'), comme avant le lancement. MissT : texte d une
    # etape prevue que l ecriture a passee sans la faire (etat 'miss', Update-WrSteps)
    $out = [System.Collections.Generic.List[object]]::new()
    $act = @('calib', 'measure', 'erase', 'heads', 'check', 'verify', 'rewrite')
    $nf = if ($script:WrPlanLabels) { @($script:WrPlanLabels).Count } else { 8 }
    $ns = if ($script:WrStepLabels) { @($script:WrStepLabels).Count } else { 10 }
    foreach ($l in @(Select-WrLines @(Get-WrPlanLines $p $mode) ([math]::Min($nf, $ns)))) {
        $k = [string]$l.K
        $st = if ($l.Skip) { 'skip' } elseif ($act -contains $k) { 'todo' } else { 'info' }
        $s = @{ K = $k; T = [string]$l.T; Ink = [string]$l.Ink; Skip = [bool]$l.Skip; Tie = [string]$l.Tie; State = $st; RunT = ''; DoneT = ''; DoneInk = ''; MissT = '' }
        switch ($k) {
            'calib'   { $s.RunT = (T 'Calibration du lecteur…'); $s.DoneT = (T 'Lecteur calibré.'); $s.MissT = (T 'Calibration du lecteur non faite.') }
            'measure' { $s.RunT = (T 'Mesure de la disquette…'); $s.DoneT = (T 'Disquette mesurée.'); $s.MissT = (T 'Mesure de la disquette non faite.') }
            'erase'   { $s.RunT = (T 'Effacement des pistes…'); $s.DoneT = (T 'Pistes effacées.') }
            'heads'   { $s.RunT = (T "Écriture de l'image…"); $s.DoneT = (T "Image écrite sur la disquette.") }
            'check'   { $s.RunT = (T 'Relecture et contrôle de toutes les pistes…'); $s.DoneT = (T 'Toutes les pistes relues et contrôlées.') }
            'verify'  { if ([string]$l.Tie -cne 'check') { $s.RunT = (T 'Vérification de chaque piste par gw…'); $s.DoneT = (T 'Chaque piste vérifiée par gw.') } }
            'rewrite' { $s.RunT = (T 'Réécriture des pistes faibles…') }
        }
        $out.Add($s)
    }
    while ($out.Count -gt $ns) { $out.RemoveAt($out.Count - 1) }
    return @($out)
}

function Get-WrPhase {
    # rc10 : etape en cours d une ecriture lancee de la page, lue dans l etat de l application (affichage seulement : rien
    # n est lance ni arrete) : @{ K ; Round ; Head }. K : 'calib' (calibration du lecteur, $script:Cal en mode complet),
    # 'measure' (mesure de la disquette : Cal en mode 'content', sur l image, ou 'level', test rapide), 'check' (barre de
    # l ecriture a l etape du controle ; Round : passe de reecriture, 0 a la relecture de toutes les pistes), 'warm'
    # (prechauffage), 'erase' ou 'heads' (commande gw en cours : effacement ou ecriture ; Head : tete de son --tracks, -1
    # sans h= seul) ; '' sinon (entre deux commandes, avant la premiere)
    $r = @{ K = ''; Round = 0; Head = -1 }
    $cal = $script:Cal
    if ($cal) { $r.K = $(if (@('content', 'level') -contains [string]$cal.Mode) { 'measure' } else { 'calib' }); return $r }
    $wp = $script:WriteProg
    if (-not $wp) { return $r }
    if ([string]$wp.Seg -ceq 'check') { $r.K = 'check'; if ($script:Rep) { $r.Round = [int]$script:Rep.Round }; return $r }
    if ($script:WriteWarm) { $r.K = 'warm'; return $r }
    if (-not ($script:GwProc -and -not $script:GwProc.HasExited)) { return $r }
    $a = @(@($script:GwLastArgs) | ForEach-Object { [string]$_ })
    if ($a.Count -eq 0) { return $r }
    if ($a[0] -ceq 'erase') { $r.K = 'erase' }
    elseif ($a[0] -ceq 'write') {
        $r.K = 'heads'
        foreach ($x in $a) { if ($x -match '^--tracks=(?:.*:)?h=([01])(?::|$)') { $r.Head = [int]$Matches[1] } }
    }
    return $r
}

function Update-WrSteps($r) {
    # rc10 : etat de chaque ligne du suivi (Run.Steps) d apres l etape en cours (Get-WrPhase) ; les etapes ne font
    # qu avancer (Run.Reach : rang de la plus avancee vue ; calibration 0, mesure 2, effacement 4, ecriture 5, controle 7,
    # reecritures 8). Prechauffage : rang de l etape d ecriture qui le suit (effacement, s il a lieu, sinon ecriture).
    # Etape d un rang inferieur : faite ; egal : en cours ; superieur : a venir ; sans objet : le reste. Verification par
    # gw : avec l ecriture.
    # rc11 (essai de l utilisateur du 30/11/2026) : une seule etape en cours a la fois. Controle : relecture de toutes les
    # pistes (passe 0), puis passes de reecriture (Rep.Round, ligne 'rewrite' ; sans elle, ligne du controle). Verification
    # du contenu : faite a la premiere analyse du controle (Rep.Measured), avec son resultat (Run.VerT,
    # Get-WrVerifyDoneText) ; jamais en meme temps que la relecture. Calibration et mesure (tenues par $script:Cal du debut
    # a la fin, Run.Seen) depassees sans avoir ete vues : non faites ('miss' : ecriture sans mesure choisie a la
    # confirmation). Mesure : son resultat (Get-WrMeasureDone). Lignes d information : inchangees. 12.15 rc3 : table par motif
    # annoncee puis ecartee au lancement (NoPat, Get-PatternPlan, 143) : lignes de l ecriture sans elle (StepsAlt)
    if (-not $r -or -not $r.Steps) { return }
    # etape 12i : la raison (PatWhy), a la suite de la ligne du lecteur cible comme avant l ecriture (Get-WrPlanLines)
    if ($r.NoPat -and $r.StepsAlt) {
        $r.Steps = @($r.StepsAlt); $r.StepsAlt = $null
        if ($r.PatWhy) { foreach ($s in @($r.Steps)) { if ([string]$s.K -ceq 'target') { $s.T = ([string]$s.T).TrimEnd('.') + (T ' ; ') + ((T 'table par motif non employée : {0}') -f [string]$r.PatWhy) + '.'; break } } }
    }
    $rk = @{ calib = 0; measure = 2; erase = 4; heads = 5; check = 7; rewrite = 8 }
    $ph = Get-WrPhase
    $k = [string]$ph.K
    if ($k -ceq 'warm') { $k = $(if (@(@($r.Steps) | Where-Object { [string]$_.K -ceq 'erase' -and -not $_.Skip }).Count -gt 0) { 'erase' } else { 'heads' }) }
    if ($k -ceq 'check' -and [int]$ph.Round -gt 0) { $k = 'rewrite' }
    if ($rk.ContainsKey($k)) {
        if ([int]$rk[$k] -gt [int]$r.Reach) { $r.Reach = [int]$rk[$k] }
        if (-not $r.Seen) { $r.Seen = @{} }
        $r.Seen[$k] = $true
    }
    $reach = [int]$r.Reach
    $rep = $script:Rep
    if (-not $r.VerT -and $reach -ge 7 -and $rep -and [int]$rep.Measured -gt 0) { $r.VerT = Get-WrVerifyDoneText $rep }
    $md = Get-WrMeasureDone $r
    foreach ($s in @($r.Steps)) {
        $sk = [string]$s.K
        if ($s.Skip) { $s.State = 'skip'; continue }
        if ([string]$s.State -ceq 'info') { continue }
        if ($rk.ContainsKey($sk)) {
            $n = [int]$rk[$sk]
            $s.State = $(if ($n -lt $reach) { 'done' } elseif ($n -eq $reach) { 'run' } else { 'todo' })
            if ($s.State -ceq 'done' -and @('calib', 'measure') -contains $sk -and -not ($r.Seen -and $r.Seen[$sk])) { $s.State = 'miss' }
            if ($sk -ceq 'measure') { $s.DoneT = $(if ($md) { [string]$md.T } else { (T 'Disquette mesurée.') }); $s.DoneInk = $(if ($md) { [string]$md.Ink } else { '' }) }
            # 12.15 : effacement en N passes (ErasePass, Start-ImageWrite, 140) : passe en cours dans l etape
            if ($sk -ceq 'erase' -and $s.State -ceq 'run') { $s.RunT = Get-WrEraseRunText $script:ErasePass }
            # 12.13 : passe qui reecrit autre chose que des pistes faibles (Get-RepPassWhat, 170) : dit dans l etape
            if ($sk -ceq 'rewrite' -and $s.State -ceq 'run' -and $rep) {
                $pw = [string](Get-RepPassWhat $rep)
                $s.RunT = $(if ($pw) { (T 'Réécriture, passe {0}/{1} : {2}…') -f "$($rep.Round)", "$($rep.Max)", $pw } else { (T 'Réécriture des pistes faibles, passe {0}/{1}…') -f "$($rep.Round)", "$($rep.Max)" })
            }
            continue
        }
        if ($sk -ceq 'verify') {
            if ([string]$s.Tie -ceq 'check') {
                $s.State = $(if ($r.VerT) { 'done' } else { 'todo' })
                if ($r.VerT) { $s.DoneT = [string]$r.VerT }
            } else { $s.State = $(if ($reach -gt 5) { 'done' } elseif ($reach -eq 5) { 'run' } else { 'todo' }) }
        }
    }
}

function Get-WrEraseRunText($ep) {
    # 12.15 : texte de l etape de l effacement en cours (Update-WrSteps) : passe k sur N d un effacement en N passes
    # (ErasePass, Start-ImageWrite, 140 ; Done : commandes d effacement lancees), sinon le texte de la 12.14
    if ($ep -and $ep.Hard -and $ep.Hard.In) { return (T 'Effacement renforcé des pistes difficiles…') }   # 12.15 rc3 : hors du compte des passes
    if ($ep -and [int]$ep.N -gt 1 -and [int]$ep.Per -gt 0 -and [int]$ep.Done -gt 0) {
        $k = [int][math]::Min([int]$ep.N, [math]::Ceiling([int]$ep.Done / [double]$ep.Per))
        return ((T 'Effacement des pistes, passe {0} sur {1}…') -f "$k", "$($ep.N)")
    }
    return (T 'Effacement des pistes…')
}

function Get-WrMeasureDone($r) {
    # rc11 (essai de l utilisateur du 30/11/2026 : « Disquette mesurée » alors que la mesure n avait pas determine le
    # facteur) : texte de la ligne de la mesure une fois faite, d apres le resume de la mesure sur l image
    # ($script:ContentMeasureSum, Complete-ContentMeasure, 276) posee apres le lancement de cette ecriture : facteur mesure
    # sur les deux tetes, sinon le facteur retenu pour chaque tete, a l encre d avertissement. @{ T ; Ink } ; $null sans
    # mesure sur l image de cette ecriture (test rapide, mesure complete : texte du plan)
    $m = $script:ContentMeasureSum
    if (-not $m -or -not $r -or -not ($m.At -is [datetime]) -or -not ($r.Start -is [datetime]) -or [datetime]$m.At -lt [datetime]$r.Start) { return $null }
    if ([string]$m.Src[0] -ceq 'mesure' -and [string]$m.Src[1] -ceq 'mesure') { return @{ T = (T 'Disquette mesurée : facteur mesuré sur cette disquette.'); Ink = '' } }
    return @{ T = ((T 'Disquette mesurée : tête 0 {0} ; tête 1 {1}.') -f "$($m.Sum[0])", "$($m.Sum[1])"); Ink = 'warn' }
}

function Get-WrVerifyDoneText($rep) {
    # rc10 : resultat de la verification du contenu a la premiere analyse du controle, pour sa ligne du suivi : aucune
    # difference, pistes differentes (illisibles tant qu une reecriture ne les corrige pas), ou comparaison non faite
    # 12.15 rc3 : pistes du flux prepare que rien n a pu comparer ('nocmp', 143) : nommees a la suite
    $c = $rep.Content; $x = ''
    if ($rep.Pat) { $nc = @(Get-PatternNoCmp $rep); if ($nc.Count -gt 0) { $x = ' ' + ((T "{0} piste(s) non vérifiée(s) : {1}.") -f "$($nc.Count)", "$(Format-TrackList $nc)") } }
    if (-not $c) { return (T "Contenu non comparé à l'image.") + $x }
    if ($c.Why) { return ((T "Contenu non comparé à l'image ({0}).") -f "$($c.Why)") + $x }
    $d = Sort-TrackKeys @(@($rep.State.Keys) | Where-Object { $rep.State[$_] -and [string]$rep.State[$_].Content -ceq 'diff' })
    if ($d.Count -eq 0) { if ($x) { return (T "Contenu comparé à l'image.") + $x }; return (T "Contenu comparé à l'image : aucune différence.") }
    return ((T "Contenu comparé à l'image : {0} piste(s) différente(s) : {1}.") -f "$($d.Count)", "$(Format-TrackList $d)") + $x
}

function Get-WrStepView($s) {
    # rc10 : presentation d une ligne du suivi (Update-WrRunView) : @{ Text (signe, deux espaces, texte) ; Ink ; Bold }.
    # 'done' : coche, texte au passe (DoneT, sinon celui du plan), vert (rc11 : DoneInk s il est donne) ; 'run' : triangle,
    # texte de l etape en cours (RunT, sinon celui du plan), en gras, couleur d accent ; 'skip' : tiret ; 'todo' : rond ;
    # rc11 : 'miss' (etape prevue non faite) : tiret et MissT ; 'info' (ligne qui n est pas une etape) : puce, comme avant
    # le lancement. Texte du plan en gris pour ces quatre derniers (encre d avertissement gardee pour un segment critique)
    $st = [string]$s.State
    $g = [char]0x25CB; $t = [string]$s.T; $ink = $(if ([string]$s.Ink -ceq 'warn') { 'warn' } else { 'muted' })
    if ($st -ceq 'done') { $g = [char]0x2713; $ink = $(if ([string]$s.DoneInk) { [string]$s.DoneInk } else { 'ok' }); if ($s.DoneT) { $t = [string]$s.DoneT } }
    elseif ($st -ceq 'run') { $g = [char]0x25B6; $ink = 'accent'; if ($s.RunT) { $t = [string]$s.RunT } }
    elseif ($st -ceq 'skip') { $g = [char]0x2013 }
    elseif ($st -ceq 'miss') { $g = [char]0x2013; if ($s.MissT) { $t = [string]$s.MissT } }
    elseif ($st -ceq 'info') { $g = [char]0x2022 }
    return @{ Text = ([string]$g + '  ' + $t); Ink = $ink; Bold = ($st -ceq 'run') }
}

function Export-WrReport([string]$path = '') {
    # rc10 : bouton « Exporter le rapport » de l ecran de fin. La rc9 cliquait le bouton « Exporter le tableau » de
    # l onglet Qualite (PerformClick) : sans effet, Windows ignore ce clic tant que l onglet n est pas affiche. Ici : une
    # boite d enregistrement (dossier de l application, « gw-log-AAAAMMJJ-HHMMSS.txt »), puis le tableau des pistes du
    # controle de cette ecriture (ecran de fin avec carte : Export-AlignTable, 190) a cote, meme date et heure
    # (« gw-qualite-… .csv »), le journal (Export-LogFile, 110), puis une ligne de journal, ecrite seulement quand le fichier
    # l est (12.15 : elle le precedait, et restait apres un echec) : le fichier exporte ne la contient donc pas.
    # $path (tests) : sans boite. Rend @{ Log ; Table } : chemins ecrits, '' sinon
    $r = @{ Log = ''; Table = '' }
    if (-not $path) {
        $d = New-Object System.Windows.Forms.SaveFileDialog
        $d.Filter = (T 'Texte|*.txt'); $d.InitialDirectory = $script:AppDir
        $d.FileName = "gw-log-$(Get-Date -Format 'yyyyMMdd-HHmmss').txt"
        if ($d.ShowDialog() -ne 'OK') { return $r }
        $path = $d.FileName
    }
    try {
        $dir = [System.IO.Path]::GetDirectoryName($path); $nm = [System.IO.Path]::GetFileNameWithoutExtension($path)
        $tn = if ($nm -like 'gw-log-*') { 'gw-qualite-' + $nm.Substring(7) } else { $nm + '-pistes' }
        $tp = Join-Path $dir ($tn + '.csv')
        if ($script:WrResult -and $script:WrResult.Map -and $lvAl.Items.Count -gt 0) { if ([int](Export-AlignTable $tp) -gt 0) { $r.Table = $tp } }
        # 12.15 rc3 : pistes finalement ecrites avec la table par motif, ou raison de son absence (PatT, PatWhy : Get-WrResult)
        if ($script:WrResult -and $script:WrResult.PatT) { Append-Log ((T 'Rapport : ') + [string]$script:WrResult.PatT) }
        elseif ($script:WrResult -and $script:WrResult.PatWhy) { Append-Log ((T 'Rapport : ') + ((T 'table par motif non employée : {0}') -f [string]$script:WrResult.PatWhy)) }
        Export-LogFile $path
        $r.Log = $path
        if ($r.Table) { Append-Log ((T 'Rapport : journal enregistré dans {0} ; tableau des pistes dans {1}.') -f "$path", "$($r.Table)") }
        else { Append-Log ((T 'Rapport : journal enregistré dans {0} (aucun tableau de pistes pour cette écriture).') -f "$path") }
    } catch { Append-Log ((T 'Rapport : enregistrement impossible : {0}') -f "$($_.Exception.Message)") }
    return $r
}

function Format-WrDuration([TimeSpan]$d) {
    # « 5 min 48 s », « 48 s », « 1 h 02 min »
    $s = [int][math]::Floor($d.TotalSeconds)
    if ($s -lt 60) { return ((T '{0} s') -f "$s") }
    if ($s -lt 3600) { return ((T '{0} min {1} s') -f "$([int][math]::Floor($s / 60))", ('{0:00}' -f ($s % 60))) }
    return ((T '{0} h {1} min') -f "$([int][math]::Floor($s / 3600))", ('{0:00}' -f ([int][math]::Floor(($s % 3600) / 60))))
}

function Get-WrScoreWord([int]$lvl) {
    # Qualite de lecture d un score (niveaux de Get-AlLevel, 190 ; 12.12 : celui de la pire piste), accordee a « qualite »
    switch ($lvl) { 0 { return (T 'excellente') } 1 { return (T 'bonne') } 2 { return (T 'moyenne') } default { return (T 'mauvaise') } }
}

function Get-WrNextDisk($run) {
    # Disque suivant du meme jeu de disquettes que l image ecrite (fiche de la Bibliotheque : numero + 1, meme jeu), $null
    # sans lui
    $s = $run.Sel
    if (-not $s -or [int]$s.DiskNo -le 0 -or -not $s.Game -or -not $s.Rec) { return $null }
    $want = [int]$s.DiskNo + 1
    foreach ($x in @($s.Game.Recs)) {
        if (-not $x -or -not $x.Info -or [int]$x.Info.DiskNo -ne $want) { continue }
        if ([string]$s.Rec.SetId -and [string]$x.SetId -cne [string]$s.Rec.SetId) { continue }
        if (@('image', 'zip') -notcontains [string]$x.Kind) { continue }
        return $x
    }
    return $null
}

function Get-CheckKind($chk) {
    # 12.16 : verdict d un bilan de controle (LastCheck, 170) : 'ok', 'watch', 'redo' ; '' sans bilan. Ecran de fin
    # (Get-WrResult) et avis de fin de la Bibliotheque (Show-LibEndNotice, 140)
    if (-not $chk) { return '' }
    if ($chk.GwError -or [int]$chk.Level -ge 3) { return 'redo' }
    if ([int]$chk.Level -gt 0) { return 'watch' }
    # Regle de l utilisateur du 30/11/2026 (« c'est le score le plus élevé qui définit si une disquette est viable ») :
    # pistes saines, mais pire piste de qualite mauvaise : a verifier, pas reussie
    if ($null -ne $chk.Score -and [int]$chk.ScoreLvl -ge 3) { return 'watch' }
    return 'ok'
}

function Get-WrResult($run) {
    # Ecran de fin d une ecriture lancee de la page : @{ Kind ('ok', 'watch', 'redo', 'stop', 'fail', 'done') ; Title ;
    # Text ; Tiles (quatre @{ Cap ; Val ; Ink }) ; Map (cle de piste -> etat, controle seulement) ; Advice ; Primary
    # (@{ Text ; Act : 'next', 'again' }) ; Next (fiche du disque suivant) }. $null quand rien n a ete ecrit (refus, calibration
    # annulee, image introuvable) : la page revient aux choix. Controle de toutes les pistes : son verdict
    # ($script:LastCheck pose pendant l ecriture : niveau 0 reussie, 2 a verifier, 3 a refaire, erreur de gw a refaire) ;
    # sans controle : verdict de gw seul (fin de la barre de l onglet, $script:WriteProgLast : terminee ou interrompue) ; etape
    # 12p : controle prevu, ecriture finie mais aucun bilan (gw en erreur pendant la relecture) : a verifier, controle interrompu
    $lo = $script:LibOpLast
    # 12.16 : gw arrete par le surveillant pendant l ecriture de l image (Hang, sans Cal) : ecran de fin aussi
    if (-not $lo -or $lo.Refused -or (-not $lo.Written -and -not $lo.Stopped -and -not ($lo.Hang -and -not $lo.Hang.Cal))) { return $null }
    $s = $run.Sel
    $dur = Format-WrDuration ((Get-Date) - [datetime]$run.Start)
    $chk = if ($script:LastCheck -and -not [object]::ReferenceEquals($script:LastCheck, $run.Last)) { $script:LastCheck } else { $null }
    $who = Get-DriveLabel ([string]$run.Drive)
    $what = (T '« {0} »') -f "$($s.Title)"
    if ([int]$s.DiskNo -gt 0 -and [int]$s.DiskTot -gt 0) { $what += ((T ', disque {0} sur {1}') -f "$($s.DiskNo)", "$($s.DiskTot)") }
    elseif ([int]$s.DiskNo -gt 0) { $what += ((T ', disque {0}') -f "$($s.DiskNo)") }
    $by = if ($run.Target) { (T '{0}, écrit par le lecteur {1} pour le lecteur {2}') -f "$what", "$who", (Get-DriveLabel ([string]$run.Target)) } else { (T '{0}, écrit par le lecteur {1}') -f "$what", "$who" }
    $r = @{ Kind = ''; Title = ''; Text = ''; Tiles = @(); Map = $null; Advice = ''; Primary = $null; Next = $null }
    # Etape 12i : le couple a une table que cette ecriture n a pas employee (Get-PatternPlan, 143) : raison en fin de texte,
    # apres le verdict du controle, que l etiquette (deux lignes) montre toujours ; texte entier en infobulle et au rapport
    $pno = ''
    if ($run.PatWhy) { $r.PatWhy = [string]$run.PatWhy; $pno = ((T 'table par motif non employée : {0}') -f $r.PatWhy); $pno = ' ' + $pno.Substring(0, 1).ToUpper() + $pno.Substring(1) + '.' }
    if ($lo.Stopped -and -not $chk) {
        $r.Kind = 'stop'; $r.Title = (T 'Écriture arrêtée')
        $r.Text = (T "{0} : l'écriture a été arrêtée, la disquette n'est peut-être pas entièrement écrite.") -f "$by"
        # Etape 12r : arret pendant l effacement (EraseStop, 540) : rien n est ecrit, sans « ecrit par »
        if ($lo.EraseStop) { $r.Text = "$what. $($lo.EraseStop)" }
        $r.Tiles = @(@{ Cap = (T 'Contrôle'); Val = (T 'non fait'); Ink = 'muted' }, @{ Cap = (T 'Vérification'); Val = $(if ($lo.EraseStop) { (T 'non faite') } else { (T 'incomplète') }); Ink = 'muted' }, @{ Cap = (T 'Pistes réécrites'); Val = '0'; Ink = 'text' }, @{ Cap = (T 'Durée'); Val = $dur; Ink = 'text' })
        $r.Advice = (T 'Pour écrire la disquette entière, relancez l''écriture.')
        $r.Primary = @{ Text = (T 'RÉÉCRIRE LA DISQUETTE'); Act = 'again' }
        return $r
    }
    if ($chk) {
        $n = [int]$chk.Measured; $ok = [int]$chk.Healthy
        $lvl = [int]$chk.Level
        if ($chk.GwError) { $lvl = 3 }
        $r.Kind = Get-CheckKind $chk
        $badQ = ($r.Kind -ceq 'watch' -and $lvl -le 0)      # pistes saines, pire piste de qualite mauvaise
        $r.Title = switch ($r.Kind) { 'ok' { (T 'Écriture réussie') } 'watch' { (T 'Écriture à vérifier') } default { (T 'Écriture à refaire') } }
        # 12.15 rc3 : pistes finalement ecrites avec la table par motif (Complete-WriteCheck, 170) ; etape 12i : « sur M » quand
        # des reecritures sans elle en ont retire (PatN : pistes ecrites avec elle au lancement), meme toutes
        $np = [int]$chk.Pat; $nm = [int]$chk.PatN
        if ($nm -gt $np) { $r.PatT = ((T 'table par motif : {0} piste(s) sur {1}') -f "$np", "$nm") } elseif ($np -gt 0) { $r.PatT = ((T 'table par motif : {0} piste(s)') -f "$np") }
        if ($r.PatT) { $r.PatT += [string]$run.PatGap; $r.Pat = $np; $by += (T ' ; ') + [string]$r.PatT }   # PatGap : table partielle
        $r.Text = ((T '{0}. Contrôle : {1}.') -f "$by", "$($chk.Short)") + $pno
        $q = if ($null -ne $chk.Score) { '{0} · {1}' -f "$($chk.Score)", (Get-WrScoreWord ([int]$chk.ScoreLvl)) } else { (T 'non mesurée') }
        # rc10 : ecriture a refaire : score des pistes lisibles, sans qualificatif (« bonne » laissait croire le resultat
        # acceptable)
        $qc = (T 'Qualité de lecture'); $qi = 'text'
        # 12.12 (demande de l utilisateur du 30/11/2026) : score de la pire piste lisible, sa piste dans le titre de la case,
        # encre de son niveau quand il est moyen ou mauvais
        if ($chk.Worst -and $null -ne $chk.Score) {
            $qc = (T 'Qualité, pire piste {0}') -f "$($chk.Worst)"
            $qi = $(if ([int]$chk.ScoreLvl -ge 3) { 'err' } elseif ([int]$chk.ScoreLvl -eq 2) { 'warn' } else { 'text' })
        }
        if ($r.Kind -eq 'redo' -and $null -ne $chk.Score) {
            $qc = $(if ($chk.Worst) { (T 'Pire piste lisible, {0}') -f "$($chk.Worst)" } else { (T 'Qualité des pistes lisibles') }); $q = "$($chk.Score)"; $qi = 'muted'
        }
        $r.Tiles = @(@{ Cap = (T 'Pistes saines'); Val = ((T '{0} sur {1}') -f "$ok", "$n"); Ink = $(if ($ok -ge $n -and $n -gt 0) { 'ok' } else { 'err' }) },
                     @{ Cap = $qc; Val = $q; Ink = $qi },
                     @{ Cap = (T 'Pistes réécrites'); Val = "$([int]$chk.Rewrites)"; Ink = 'text' },
                     @{ Cap = (T 'Durée'); Val = $dur; Ink = 'text' })
        $r.Map = $chk.Map
        if ($r.Kind -eq 'ok') {
            $r.Advice = if ($run.Target) { (T "La disquette est prête pour le lecteur {0}. Le détail de chaque piste est dans « Qualité & alignement ».") -f (Get-DriveLabel ([string]$run.Target)) } else { (T 'La disquette est prête. Le détail de chaque piste est dans « Qualité & alignement ».') }
            $nx = Get-WrNextDisk $run
            if ($nx) { $r.Next = $nx; $r.Primary = @{ Text = ((T 'ÉCRIRE LE DISQUE {0}') -f "$([int]$s.DiskNo + 1)"); Act = 'next' } }
            else { $r.Primary = @{ Text = (T 'ÉCRIRE UNE AUTRE DISQUETTE'); Act = 'again' } }
        } else {
            $r.Advice = (T "Que faire ? Prenez une autre disquette : c'est le plus sûr. Le détail de chaque piste est dans « Qualité & alignement ».")
            if ($badQ) { $r.Advice = ((T 'Toutes les pistes sont saines, mais la piste {0} a une mauvaise qualité de lecture (score {1}).') -f "$($chk.Worst)", "$($chk.Score)") + "`n" + $r.Advice }
            # 12.15 rc3 : copie de flux dont les seules pistes en cause sont a la limite de la source : la disquette n est pas
            # accusee ; a refaire (une de ces pistes est critique a la relecture) : refaire la capture, pas essayer cette disquette
            if ($chk.LimOnly) {
                $lmT = if ($r.Kind -eq 'redo') { (T "Piste(s) {0} : le jitter était déjà élevé dans l'image, et la relecture trouve au moins une de ces pistes critique. Une autre disquette n'y changerait probablement rien : refaites la capture de l'original, têtes nettoyées, puis écrivez cette nouvelle image. Le détail de chaque piste est dans « Qualité & alignement ».") }
                       else { (T "Piste(s) {0} : le jitter était déjà élevé dans l'image. Une autre disquette n'y changerait probablement rien : essayez celle-ci sur sa machine, ou refaites la capture de l'original, têtes nettoyées. Le détail de chaque piste est dans « Qualité & alignement ».") }
                $r.Advice = $lmT -f "$(Format-TrackList @($chk.SrcLim))"
            }
            # 12.15 rc3 : seule raison : pistes de la table par motif non comparees a l image, sans autre defaut (PatOnly,
            # Complete-WriteCheck, 170) : la disquette n est pas accusee, a reecrire telle quelle. Pire piste mauvaise : conseil habituel
            $pto = [bool]($chk.PatOnly -and ($null -eq $chk.Score -or [int]$chk.ScoreLvl -lt 3))
            if ($pto) { $r.Advice = (T "Que faire ? Réécrivez l'image sur cette même disquette : rien ne la met en cause, mais le contenu d'une partie de ses pistes n'a pas pu être vérifié. Le détail de chaque piste est dans « Qualité & alignement ».") }
            if ($r.Kind -eq 'redo' -and $ok -gt 0 -and $ok -lt $n -and -not $chk.GwError -and -not $pto) { $r.Advice += "`n" + ((T 'Les {0} autres pistes sont saines : la disquette peut servir à un essai, pas à une copie de conservation.') -f "$ok") }
            $r.Primary = @{ Text = (T 'RÉESSAYER, AUTRE DISQUETTE'); Act = 'again' }
            # Etape 12p : gw arrete pendant le controle (blocage, erreur, port perdu) : la disquette n est pas accusee ; une piste
            # refusee a la verification de gw (GwVerFail) garde le conseil habituel, la disquette peut en etre la cause
            if ($chk.GwError -and -not $chk.GwVerFail) {
                $r.Advice = (T "Que faire ? Relancez l'écriture : gw s'est arrêté pendant le contrôle, la disquette n'est pas forcément en cause. Le journal dit ce qui s'est passé. Le détail de chaque piste est dans « Qualité & alignement ».")
                $r.Primary = @{ Text = (T 'RÉÉCRIRE LA DISQUETTE'); Act = 'again' }
            }
            if ($chk.LimOnly) { $r.Primary = @{ Text = (T 'ÉCRIRE UNE AUTRE DISQUETTE'); Act = 'again' } }
            if ($pto) { $r.Primary = @{ Text = (T 'RÉÉCRIRE LA DISQUETTE'); Act = 'again' } }
        }
        # 12.13 : ecriture pour un lecteur cible : la qualite affichee est celle relue par le lecteur qui a ecrit
        if ($run.Target -and $null -ne $chk.Score) { $r.Advice += "`n" + ((T "Qualité relue par le lecteur {0} et jugée pour le lecteur {1}, dont la lecture n'est pas mesurée.") -f "$who", (Get-DriveLabel ([string]$run.Target))) }
        return $r
    }
    $wp = $script:WriteProgLast
    # Etape 12p : verification dite par gw lui-meme (bilan « All / No / N tracks verified », WriteProgLast.Ver, 110) ; sans bilan
    # releve : d apres le plan. Une image de flux, une piste protegee ou « Sans verification » : gw ne verifie rien
    $cl = $run.Ctl; $ask = $(if ($cl) { [string]$cl.Ask } else { '' }); $why = $(if ($cl) { [string]$cl.Why } else { '' })
    $nov = [bool]($cl -and $cl.NoVer)
    $ver = $(if ($wp -and [string]$wp.Ver) { [string]$wp.Ver } elseif ($nov) { 'none' } else { 'all' })
    $vt = switch ($ver) { 'all' { @{ Val = (T 'réussie'); Ink = 'ok' } } 'some' { @{ Val = (T 'partielle'); Ink = 'warn' } } default { @{ Val = (T 'non faite'); Ink = 'muted' } } }
    if ($lo.Hang -and -not $lo.Hang.Cal -and -not $lo.Stopped) {
        # 12.16 : ecriture arretee par le surveillant (un bilan de controle, plus haut, garde ses textes)
        $r.Kind = 'fail'; $r.Title = (T 'Écriture interrompue')
        $r.Text = ((T "{0} : gw ne répondait plus pendant l'écriture de la piste {1}. La disquette n'est pas utilisable telle quelle.") -f "$by", "$($lo.Hang.Track)") + $pno
        $hc = $(if ($ask -ceq 'yes' -or ($wp -and $wp.Check)) { (T 'non fait') } elseif ($ask -ceq 'na') { (T 'non applicable') } else { (T 'non demandé') })
        $hv = $(if ($nov) { @{ Val = (T 'non faite'); Ink = 'muted' } } else { @{ Val = (T 'incomplète'); Ink = 'err' } })
        $r.Tiles = @(@{ Cap = (T 'Contrôle'); Val = $hc; Ink = 'muted' }, @{ Cap = (T 'Vérification gw'); Val = $hv.Val; Ink = $hv.Ink },
                     @{ Cap = (T 'Pistes réécrites'); Val = '0'; Ink = 'text' }, @{ Cap = (T 'Durée'); Val = $dur; Ink = 'text' })
        $r.Advice = $(if ($lo.Hang.Sel) { (T "Que faire ? Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis relancez cette écriture avec le même champ Pistes (« {0} ») ; n'écrivez pas les autres pistes.") -f [string]$lo.Hang.Sel } else { (T "Que faire ? Vérifiez le câble USB, l'alimentation du lecteur et la disquette, puis réécrivez l'image en entier.") })
        $r.Primary = @{ Text = (T 'RÉÉCRIRE LA DISQUETTE'); Act = 'again' }
        return $r
    }
    if ($wp -and $wp.Check -and $wp.Wrote -and -not $lo.Stopped) {
        # Ecriture finie, controle prevu et sans bilan : relecture interrompue (Seg 'check'), ou controle pas commence
        $cut = ([string]$wp.Seg -ceq 'check')
        $r.Kind = 'watch'; $r.Title = (T 'Écriture à vérifier')
        $r.Text = $(if ($cut) { (T '{0}. Écriture terminée, mais contrôle interrompu : voir le journal.') -f "$by" } else { (T '{0}. Écriture terminée, mais contrôle non fait : voir le journal.') -f "$by" }) + $pno
        $r.Tiles = @(@{ Cap = (T 'Contrôle'); Val = $(if ($cut) { (T 'interrompu') } else { (T 'non fait') }); Ink = 'warn' }, @{ Cap = (T 'Vérification gw'); Val = $vt.Val; Ink = $vt.Ink },
                     @{ Cap = (T 'Pistes réécrites'); Val = '0'; Ink = 'text' }, @{ Cap = (T 'Durée'); Val = $dur; Ink = 'text' })
        $r.Advice = $(if ($cut) { (T "Que faire ? Relancez l'écriture pour que toutes les pistes soient contrôlées : la disquette n'est pas mise en cause, mais sa lecture n'a pas été jugée.") } else { (T "La qualité de lecture n'a pas été mesurée : le journal dit pourquoi le contrôle n'a pas eu lieu.") })
        $r.Primary = @{ Text = $(if ($cut) { (T 'RÉÉCRIRE LA DISQUETTE') } else { (T 'ÉCRIRE UNE AUTRE DISQUETTE') }); Act = 'again' }
        return $r
    }
    $good = [bool]($wp -and $wp.Ok -and -not $lo.Stopped)
    $mw = switch ([string]$run.Mode) { 'slow' { (T 'Écriture soignée') } 'custom' { (T 'Écriture sur mesure') } default { (T 'Écriture rapide') } }
    $gt = switch ($ver) { 'all' { (T '{0}. {1} : chaque piste vérifiée par gw.') } 'some' { (T '{0}. {1} : seule une partie des pistes a été vérifiée par gw.') } default { (T '{0}. {1} : aucune piste vérifiée par gw.') } }
    $ct = if (-not $good -and ($ask -ceq 'yes' -or ($wp -and $wp.Check))) { (T 'non fait') } elseif ($ask -ceq 'na') { (T 'non applicable') } else { (T 'non demandé') }
    $r.Kind = if ($good) { 'done' } else { 'fail' }
    $r.Title = if ($good) { (T 'Écriture terminée') } else { (T 'Écriture interrompue') }
    $r.Text = if ($good) { $gt -f "$by", "$mw" } else { (T "{0}. L'écriture n'est pas allée à son terme : voir le journal.") -f "$by" }
    $r.Text += $pno
    if (-not $good -and -not $nov) { $vt = @{ Val = (T 'en échec'); Ink = 'err' } }
    $r.Tiles = @(@{ Cap = (T 'Contrôle'); Val = $ct; Ink = 'muted' },
                 @{ Cap = (T 'Vérification gw'); Val = $vt.Val; Ink = $vt.Ink },
                 @{ Cap = (T 'Pistes réécrites'); Val = '0'; Ink = 'text' },
                 @{ Cap = (T 'Durée'); Val = $dur; Ink = 'text' })
    # Etape 12p : « Soignee » conseillee seulement quand elle controlerait les pistes de cette image
    $r.Advice = if ($good -and $why) { (T "La qualité de lecture n'a pas été mesurée : le contrôle de toutes les pistes ne s'applique pas à cette écriture ({0}).") -f "$why" } elseif ($good) { (T "La qualité de lecture n'a pas été mesurée : choisissez « Soignée » pour un contrôle de toutes les pistes.") } else { (T "Que faire ? Relancez l'écriture, ou prenez une autre disquette.") }
    $r.Primary = @{ Text = $(if ($good) { (T 'ÉCRIRE UNE AUTRE DISQUETTE') } else { (T 'RÉESSAYER, AUTRE DISQUETTE') }); Act = 'again' }
    if ($good) { $nx = Get-WrNextDisk $run; if ($nx) { $r.Next = $nx; $r.Primary = @{ Text = ((T 'ÉCRIRE LE DISQUE {0}') -f "$([int]$s.DiskNo + 1)"); Act = 'next' } } }
    if (-not $good -and $script:GwWrProtFirst) {
        # 12.16 : disquette protegee, refusee des la premiere commande (110) : rien n est efface ni ecrit, sans « ecrit par »
        $r.Text = ((T "{0}. Disquette protégée en écriture : rien n'a été effacé ni écrit.") -f "$what") + $pno
        $r.Tiles[1] = @{ Cap = (T 'Vérification gw'); Val = (T 'non faite'); Ink = 'muted' }
        $r.Advice = (T "Que faire ? Retirez la protection de la disquette, puis relancez l'écriture.")
        $r.Primary = @{ Text = (T 'RÉÉCRIRE LA DISQUETTE'); Act = 'again' }
    }
    return $r
}

function Invoke-WrPrimary {
    # Bouton principal de l ecran de fin : 'again', meme image, retour aux choix ; 'next', disque suivant choisi dans la
    # Bibliotheque (fiche du meme jeu ; archive : sa premiere image, Show-LibDetails), puis page ouverte sur lui ; s il ne se
    # resout pas : Bibliotheque affichee sur lui
    $res = $script:WrResult
    if ($res -and $res.Primary -and [string]$res.Primary.Act -eq 'next' -and $res.Next) {
        $it = $null
        foreach ($x in $lvLib.Items) { if ([object]::ReferenceEquals($x.Tag, $res.Next)) { $it = $x; break } }
        if ($it) {
            foreach ($x in @($lvLib.SelectedItems)) { $x.Selected = $false }
            $it.Selected = $true; $it.Focused = $true
            Show-LibDetails $it.Tag
            $before = $script:WrSel
            Open-WritePage
            if ([object]::ReferenceEquals($script:WrSel, $before)) { Show-NavPage 'Lib' -Entry }
            return
        }
        Show-NavPage 'Lib' -Entry
        return
    }
    $script:WrView = 'form'; $script:WrRun = $null; $script:WrResult = $null; $script:WrNote = ''
    Update-WrPage
}

# --- Affichage de la page ----------------------------------------------------------------------------------------------
function Get-WrInk([string]$ink) {
    switch ($ink) { 'ok' { return $script:Theme.Ok } 'err' { return $script:Theme.Danger } 'warn' { return $script:Theme.WarnInk } 'muted' { return $script:Theme.Muted } 'accent' { return $script:Theme.Accent } default { return [System.Drawing.Color]::FromArgb(40, 46, 58) } }
}

function Update-WrDrives {
    # Listes de la section 1 recopiees de celles qu elles representent : lecteurs du bandeau ($cmbDrive ; texte de chaque
    # lecteur par Get-DriveLabel, a l affichage), lecteur cible ($cmbWTarget), marques du lecteur qui ecrit (Get-WrBrands) ;
    # sous la garde $script:WrSync (leurs gestionnaires ne repassent pas ces choix au bandeau ni a l onglet)
    if (-not $cmbWrDrive) { return }
    $script:WrSync = $true
    try {
        $want = @($cmbDrive.Items | ForEach-Object { [string]$_ })
        $have = @($cmbWrDrive.Items | ForEach-Object { [string]$_ })
        if (($want -join "`n") -cne ($have -join "`n")) { $cmbWrDrive.Items.Clear(); foreach ($d in $want) { [void]$cmbWrDrive.Items.Add($d) } }
        $i = $cmbWrDrive.Items.IndexOf([string]$cmbDrive.Text)
        if ($cmbWrDrive.SelectedIndex -ne $i) { $cmbWrDrive.SelectedIndex = $i }
        $want = @($cmbWTarget.Items | ForEach-Object { [string]$_ })
        $have = @($cmbWrTarget.Items | ForEach-Object { [string]$_ })
        if (($want -join "`n") -cne ($have -join "`n")) { $cmbWrTarget.Items.Clear(); foreach ($d in $want) { [void]$cmbWrTarget.Items.Add($d) } }
        if ($cmbWrTarget.SelectedIndex -ne $cmbWTarget.SelectedIndex) { $cmbWrTarget.SelectedIndex = $cmbWTarget.SelectedIndex }
        $cmbWrTarget.Enabled = [bool]$cmbWTarget.Enabled
        $want = @(Get-WrBrands ([string]$cmbDrive.Text))
        $have = @($cmbWrBrand.Items | ForEach-Object { [string]$_ })
        if (($want -join "`n") -cne ($have -join "`n")) { $cmbWrBrand.Items.Clear(); foreach ($d in $want) { [void]$cmbWrBrand.Items.Add($d) } }
        if (-not $cmbWrBrand.Focused -and [string]$cmbWrBrand.Text -cne [string]$script:LevelBrand) { $cmbWrBrand.Text = [string]$script:LevelBrand }
    } finally { $script:WrSync = $false }
}

function Update-WrPage {
    # Page a jour pour la vue courante : 'form' (sections 1 a 3, bouton d ecriture), 'run' (section 1 inactive,
    # avancement), 'result' (ecran de fin). Page jamais ouverte : rien
    if (-not $tabWr -or -not $script:WrSel) { return }
    $v = [string]$script:WrView
    $tabWr.Text = Get-WrTitle $script:WrSel
    if ($tabs.SelectedTab -eq $tabWr -and $lblPageTitle) { $lblPageTitle.Text = $tabWr.Text }
    $tabWr.SuspendLayout()
    try {
        foreach ($c in @($script:WrFormCtl)) { $vis = ($v -ne 'result'); if ($c.Visible -ne $vis) { $c.Visible = $vis } }
        foreach ($c in @($script:WrChoiceCtl)) { $vis = ($v -eq 'form'); if ($c.Visible -ne $vis) { $c.Visible = $vis } }
        foreach ($c in @($script:WrRunCtl)) { $vis = ($v -eq 'run'); if ($c.Visible -ne $vis) { $c.Visible = $vis } }
        foreach ($c in @($script:WrResCtl)) { $vis = ($v -eq 'result'); if ($c.Visible -ne $vis) { $c.Visible = $vis } }
        $pnlWr1.Enabled = ($v -eq 'form')
        if ($v -eq 'form') { Update-WrFormView }
        elseif ($v -eq 'run') { Update-WrRunView }
        else { Show-WrResultView $script:WrResult }
    } finally { $tabWr.ResumeLayout() }
}

function Get-WrLineWidth([int]$max) {
    # 12.15 (etape 9) : largeur d une ligne de « Ce qui va se passer » (section 3 ou suivi de l ecriture) : $max, moins quand
    # la page est plus etroite que ses cadres de 812 px (taille minimale de la fenetre) : la ligne reste lisible sans
    # defilement horizontal. Marges : bord du cadre 12 px, texte 16 px, 12 px a droite, barre de defilement verticale
    return [int][math]::Max(420, [math]::Min($max, [int]$tabWr.Width - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth - 40))
}

function Set-WrLineSize($l, [int]$w, [int]$min) {
    # Etiquette d une ligne a la largeur $w : $min px de haut quand son texte tient sur une ligne, sinon la hauteur que le
    # libelle demande a cette largeur ; rend sa hauteur
    $h = if ($l.PreferredWidth -le $w) { $min } else { [math]::Max($min, [int]$l.GetPreferredSize((New-Object System.Drawing.Size($w, 0))).Height) }
    if ($l.Width -ne $w -or $l.Height -ne $h) { $l.Size = New-Object System.Drawing.Size($w, $h) }
    return $h
}

function Set-WrFormWidth {
    # Etape 12u : cadres, cartes et suivi bornes a la partie visible de la page, comme l ecran de fin (Show-WrResultView) ; page
    # assez large pour 812 px : places de 522. Bords minimaux (80 px) : fenetre reduite, page sans largeur
    $w = (Get-WrLineWidth 788) + 24
    if ($pnlWr1.Width -eq $w -and $pnlWr3.Width -eq $w -and $pnlWrRun.Width -eq $w) { return }
    $full = ($w -ge 812); $h = [int][math]::Floor((812 - $w) / 2)
    $pnlWr1.Width = $w; $pnlWr3.Width = $w; $pnlWrRun.Width = $w; $pbWrRun.Width = $w - 28; $lblWrRunText.Width = $w - 54
    $btnWrDrives.Left = $w - 112
    # Ligne de la calibration : ses 436 px de 522 gardes, la liste des marques (168 px) lui laisse la place
    $cmbWrDrive.Width = [math]::Max(80, 180 - $h); $lblWrTarget.Left = 364 - $h
    $lblWrLine.Left = [math]::Max(256, $w - 448); $lblWrLine.Width = $w - 12 - $lblWrLine.Left; $cmbWrBrand.Width = $lblWrLine.Left - 168 - $(if ($full) { 16 } else { 8 })
    if ($full) { $cmbWrTarget.Left = 530; $cmbWrTarget.Width = 160 }
    else { $cmbWrTarget.Left = $lblWrTarget.Right + 4; $cmbWrTarget.Width = [math]::Max(80, $btnWrDrives.Left - 10 - $cmbWrTarget.Left) }
    $gap = $(if ($full) { 10 } else { 6 }); $cw = [int][math]::Floor(($w - 2 * $gap) / 3); $x = $pnlWr1.Left
    $lx = $(if ($full) { 14 } else { [math]::Max(6, [math]::Min(14, $cw - 240)) })   # carte de 246 px : 238 px pour la ligne la plus longue
    foreach ($cd in @($script:WrCards)) {
        $cd.Left = $x; $cd.Width = $cw; $x += $cw + $gap
        foreach ($l in @($cd.Tag.Lab)) { $l.Left = $lx; $l.Width = $(if ($full) { 244 } else { $cw - $lx - 2 }) }
        $cd.Tag.Dur.Left = $lx
        if ($cd.Tag.Badge) { $cd.Tag.Badge.Left = $cw - 104 }
        $cd.Invalidate()
    }
    foreach ($p in $pnlWr1, $pnlWr3, $pnlWrRun) { $p.Invalidate() }
}

function Set-WrCardDur($cd) {
    # Etape 12u : duree d une carte : forme entiere (Tag.DurT), ou forme courte (Tag.DurS, avec la mesure) quand l entiere ne tient
    # pas dans la carte, bord de la carte choisie (2 px) compris. Largeur du libelle lui-meme : quelques px de plus que TextRenderer
    if (-not $cd.Tag.Dur -or -not $cd.Tag.DurS) { return }
    $cd.Tag.Dur.Text = [string]$cd.Tag.DurT
    if ($cd.Tag.Dur.PreferredWidth -gt $cd.Width - 2 - $cd.Tag.Dur.Left) { $cd.Tag.Dur.Text = [string]$cd.Tag.DurS }
}

function Set-WrPlanLayout {
    # 12.15 (etape 9) : place des lignes montrees de « Ce qui va se passer » ($script:WrPlanShown, pose par
    # Update-WrFormView), hauteur du cadre, boutons et consigne sous lui. Une ligne trop longue (lecteur cible aux noms
    # longs) passe sur plusieurs lignes ; avant : 786 x 18 px fixes, fin de la ligne cachee. Consigne : largeur bornee aussi
    # a la partie visible de la page, 42 px de haut ou la hauteur de son texte. Etape 12u : cadres et cartes d abord (Set-WrFormWidth)
    Set-WrFormWidth
    foreach ($cd in @($script:WrCards)) { Set-WrCardDur $cd }
    $w = Get-WrLineWidth 786
    $y = 30
    for ($i = 0; $i -lt [int]$script:WrPlanShown; $i++) {
        $l = $script:WrPlanLabels[$i]
        $l.Top = $y
        $y += Set-WrLineSize $l $w 18
    }
    $pnlWr3.Height = [math]::Max(48, $y) + 6
    $t = $pnlWr3.Bottom + 12
    foreach ($c in @($btnWrGo, $btnWrCancel, $lblWrHint)) { $c.Top = $t }
    [void](Set-WrLineSize $lblWrHint ([math]::Max(200, [math]::Min(378, $pnlWr3.Left + $w + 26 - $lblWrHint.Left))) 42)
}

function Update-WrFormView {
    # Vue des choix : listes, ligne du lecteur, cartes (choisie, durees), « Ce qui va se passer », bouton et consigne.
    # rc10 : puce neutre devant chaque ligne (la coche est celle d une etape faite, dans le suivi de l ecriture)
    Update-WrDrives
    $dl = Get-WrDriveLine
    $lblWrLine.Text = [string]$dl.Text; $lblWrLine.ForeColor = Get-WrInk ([string]$dl.Ink)
    $tip.SetToolTip($lblWrLine, [string]$dl.Text)
    foreach ($cd in @($script:WrCards)) {
        $m = [string]$cd.Tag.Mode
        if ($cd.Tag.Dur) {
            $mn = Get-WrModeMinutes $m
            $ms = ($null -ne $mn -and (Test-WrModeMeasure $m ([string]$txtWFile.Text) ([string]$cmbWFmt.Text)))
            $cd.Tag.Dur.Text = if ($null -eq $mn) { (T 'Durée selon vos choix') } elseif ($ms) { (T 'Environ {0} min (mesure comprise)') -f "$mn" } else { (T 'Environ {0} min') -f "$mn" }
            $cd.Tag.DurT = [string]$cd.Tag.Dur.Text; $cd.Tag.DurS = $(if ($ms) { (T 'Env. {0} min (mesure comprise)') -f "$mn" } else { '' })   # etape 12u : page etroite (Set-WrCardDur)
        }
        # Etape 12q : image flux ecrite telle quelle (Test-RawFluxWrite, 140, comme « Ce qui va se passer ») : gw ne la verifie pas ;
        # format du prereglage de la carte, comme sa duree (Get-WrCardFmt) : « Sur mesure » peut en garder un autre
        if ($m -ceq 'fast' -and $cd.Tag.Ver) {
            $raw = [bool](Test-RawFluxWrite ([string]$txtWFile.Text) (Get-WrCardFmt $m ([string]$cmbWFmt.Text)))
            $cd.Tag.Ver.Text = '•  ' + $(if ($raw) { (T 'Aucune piste vérifiée par gw (image flux)') } else { (T 'Chaque piste vérifiée par gw') })
            $tip.SetToolTip($cd, $(if ($raw) { (T "Les deux têtes ensemble. La plus courte ; gw ne vérifie pas une image flux et la qualité de lecture n'est pas mesurée.") } else { (T "Les deux têtes ensemble, vérification de gw. La plus courte ; la qualité de lecture n'est pas mesurée.") }))
        }
        $sel = ($m -ceq [string]$script:WrMode)
        if ([bool]$cd.Tag.On -ne $sel) { $cd.Tag.On = $sel; $cd.BackColor = $(if ($sel) { [System.Drawing.Color]::FromArgb(234, 241, 251) } else { [System.Drawing.Color]::White }); $cd.Invalidate() }
    }
    $p = $null
    try { $p = Get-WritePlanCached } catch { $p = @{ Refuse = ((T "Calcul de « Ce qui va se passer » impossible : {0}") -f "$($_.Exception.Message)"); Segs = @() } }
    # rc11 : lignes choisies comme pour le suivi de l ecriture (Select-WrLines)
    $lines = @(Select-WrLines @(Get-WrPlanLines $p ([string]$script:WrMode)) $script:WrPlanLabels.Count)
    $max = $script:WrPlanLabels.Count
    for ($i = 0; $i -lt $max; $i++) {
        $l = $script:WrPlanLabels[$i]
        if ($i -lt $lines.Count) {
            $t = [string]$lines[$i].T
            if ($i -eq $max - 1 -and $lines.Count -gt $max) { $t = (T "… et {0} autre(s) point(s) : voir la ligne « Ce qui va se passer » de l'onglet Écriture.") -f "$($lines.Count - $max + 1)" }
            $l.Text = [string][char]0x2022 + '  ' + $t; $l.ForeColor = Get-WrInk ([string]$lines[$i].Ink); $l.Visible = $true
            $tip.SetToolTip($l, $t)
        } elseif ($l.Visible) { $l.Visible = $false }
    }
    $script:WrPlanShown = [math]::Min($lines.Count, $max)
    # 12.15 rc2 (D8-q) : inactif aussi tant que le profil de la derniere image n est pas calcule au demarrage (130)
    $ok = [bool]($p -and -not $p.Refuse -and -not ($script:GwProc -and -not $script:GwProc.HasExited) -and -not $script:StartProfilePending)
    Set-PrimaryEnabled $btnWrGo $ok 'Save'
    $hd = $false; try { $hd = [bool](Test-ImageHighDensity ([string]$txtWFile.Text) ([string]$cmbWFmt.Text)) } catch { }
    if ($script:WrNote) { $lblWrHint.Text = [string]$script:WrNote; $lblWrHint.ForeColor = $script:Theme.WarnInk }
    else {
        $lblWrHint.Text = if ($hd) { (T 'Insérez une disquette haute densité dans le lecteur, protection en écriture levée.') } else { (T 'Insérez une disquette double densité dans le lecteur, protection en écriture levée.') }
        $lblWrHint.ForeColor = $script:Theme.Muted
    }
    Set-WrPlanLayout   # apres le texte de la consigne, dont la hauteur depend
}

function Update-WrRunView {
    # Vue de l ecriture en cours. rc10 (demande de l utilisateur du 29/11/2026) : les lignes de « Ce qui va se passer »,
    # dans le meme ordre (Run.Steps : New-WrSteps au lancement ; etat pose par Update-WrSteps au minuteur), presentees par
    # Get-WrStepView : coche verte et texte au passe une fois l etape faite ; triangle et texte en gras pendant qu elle se
    # fait, avec le detail de l avancement sous elle ; rond gris a venir ; tiret sans objet ou non faite ; puce pour une
    # ligne d information (rc11). Detail : texte de l onglet
    # Ecriture (ecriture, calibration, mesure, controle), repris des qu il change apres le lancement (Run.Text0 : texte
    # d avant ; l onglet n est pas affiche, la visibilite de ses controles ne se lit pas). Puis la barre (pendant
    # l ecriture ou une calibration : WriteProg, Cal), la duree ecoulee, le bouton « Arreter » (rc12 : actif aussi entre
    # deux commandes gw tant que l operation continue, Invoke-WrStop) ; hauteurs posees ici. 12.15 (etape 9) : une ligne trop
    # longue passe sur plusieurs lignes, comme avant l ecriture (Set-WrLineSize)
    Set-WrFormWidth                                        # etape 12u
    $r = $script:WrRun
    $t0 = if ($r) { [string]$r.Text0 } else { '' }
    $t = if ([string]$lblWCal.Text -and [string]$lblWCal.Text -cne $t0) { [string]$lblWCal.Text } else { (T "Préparation de l'écriture…") }
    $steps = if ($r -and $r.Steps) { @($r.Steps) } else { @() }
    $y = 40; $dy = -1; $lw = Get-WrLineWidth 782
    for ($i = 0; $i -lt @($script:WrStepLabels).Count; $i++) {
        $l = $script:WrStepLabels[$i]
        if ($i -ge $steps.Count) { $l.Visible = $false; continue }
        $v = Get-WrStepView $steps[$i]
        $l.Top = $y
        if ($l.Text -cne [string]$v.Text) { $l.Text = [string]$v.Text; $tip.SetToolTip($l, [string]$v.Text) }
        $l.ForeColor = Get-WrInk ([string]$v.Ink)
        $fn = if ($v.Bold) { $script:WrFontStep } else { $script:WrFontStepN }
        if (-not [object]::ReferenceEquals($l.Font, $fn)) { $l.Font = $fn }
        $l.Visible = $true
        $y += Set-WrLineSize $l $lw 20
        if ($v.Bold -and $dy -lt 0) { $dy = $y; $y += 20 }
    }
    if ($dy -lt 0) { $dy = $y; $y += 20 }
    $lblWrRunText.Top = $dy
    if ($lblWrRunText.Text -cne $t) { $lblWrRunText.Text = $t; $tip.SetToolTip($lblWrRunText, $t) }
    $pbWrRun.Top = $y + 6
    $pv = [bool]($script:WriteProg -or $script:Cal)
    if ($pbWrRun.Visible -ne $pv) { $pbWrRun.Visible = $pv }
    if ($pv) { $x = [math]::Max($pbWrRun.Minimum, [math]::Min($pbWrRun.Maximum, [int]$pbWCal.Value)); if ($pbWrRun.Value -ne $x) { $pbWrRun.Value = $x } }
    $lblWrRunTime.Top = $pbWrRun.Top + $pbWrRun.Height + 8
    if ($r) { $e = (T 'Écoulé : {0}') -f (Format-WrDuration ((Get-Date) - [datetime]$r.Start)); if ($lblWrRunTime.Text -cne $e) { $lblWrRunTime.Text = $e } }
    $pnlWrRun.Height = $lblWrRunTime.Top + 30
    $btnWrStop.Top = $pnlWrRun.Top + $pnlWrRun.Height + 12
    $on = [bool]$btnStop.Enabled -or (@('', 'quality') -notcontains [string](Get-AppBusy))
    if ($btnWrStop.Enabled -ne $on) { $btnWrStop.Enabled = $on }
}

function Invoke-WrStop {
    # rc12 (essai de l utilisateur du 30/11/2026 : « Arreter » de la page sans effet) : arret par le gestionnaire du bouton
    # « Arreter » de la barre du bas ($btnStop, 540), le meme pour les deux boutons. Entre deux commandes gw, ce bouton est
    # inactif (Set-Busy) alors que l operation continue (mesure, controle, sequence d etapes : Get-AppBusy) : il est active
    # le temps du clic, puis remis inactif. Rien a arreter : rien
    $was = [bool]$btnStop.Enabled
    if (-not $was -and @('', 'quality') -contains [string](Get-AppBusy)) { return }
    if (-not $was) { $btnStop.Enabled = $true }
    try { $btnStop.PerformClick() } finally { if (-not $was) { $btnStop.Enabled = $false } }
}

function Test-WrRunShown {
    # rc12 : la page « Ecrire » est affichee et montre une ecriture lancee d elle, pas encore finie (vue 'run') : la zone
    # des pages reste active pendant les commandes gw (Set-Busy, 110 ; Update-PagesEnabled), pour son bouton « Arreter » et
    # pour les couleurs des lignes du suivi (grisees par une zone inactive). Rien d autre n y est actif : section 1 inactive
    # (Update-WrPage), choix et ecran de fin masques
    return [bool]($tabWr -and [string]$script:WrView -eq 'run' -and $script:WrRun -and -not $script:WrRun.Done -and $tabs.SelectedTab -eq $tabWr)
}

function Update-PagesEnabled {
    # rc12 : changement de page (gestionnaire de $tabs, 540) : zone des pages active au repos ; pendant une commande gw
    # ($script:PagesBusy, Set-Busy), seulement sur la page « Ecrire » qui montre l ecriture en cours
    # 12.14 : ou sur la page « Assistant d alignement » pendant un de ses controles (Test-AlignAssistShown, 196)
    $on = -not $script:PagesBusy -or (Test-WrRunShown) -or (Test-AlignAssistShown)
    if ($tabs.Enabled -ne $on) { $tabs.Enabled = $on }
}

function Show-WrResultView($res) {
    # Ecran de fin (Get-WrResult) : bandeau a la couleur du verdict, quatre cases, carte des pistes (controle seulement),
    # conseil, boutons ; positions recalculees (sans carte, le conseil et les boutons remontent ; texte du bandeau de plus de
    # deux lignes, 12.15 rc3 : le bandeau grandit et la suite descend)
    if (-not $res) { return }
    $pnlWrBanner.Tag = [string]$res.Kind
    $lblWrResTitle.Text = [string]$res.Title
    $lblWrResTitle.ForeColor = switch ([string]$res.Kind) { 'ok' { $script:Theme.Ok } 'done' { $script:Theme.Ok } 'watch' { $script:Theme.WarnInk } default { $script:Theme.Danger } }
    $lblWrResText.Text = [string]$res.Text
    $tip.SetToolTip($lblWrResText, [string]$res.Text)
    # Etape 12n : bandeau et texte bornes a la partie visible de la page, comme le conseil plus bas (812 et 712 px au plus) ;
    # etape 12o : cases, carte, boutons et note de bas de page aussi ($w, 812 px au plus : places de 522)
    $aw = Get-WrLineWidth 788; $w = $aw + 24; $x0 = $pnlWrBanner.Left; $pnlWrBanner.Width = $w; $lblWrResText.Width = $aw - 76
    $lblWrResText.Height = [math]::Max(38, [int]$lblWrResText.GetPreferredSize((New-Object System.Drawing.Size($lblWrResText.Width, 0))).Height)
    $pnlWrBanner.Height = $lblWrResText.Bottom + 4
    $pnlWrBanner.Invalidate()
    for ($i = 0; $i -lt 4; $i++) {
        $tl = $script:WrTiles[$i]; $tl.Top = $pnlWrBanner.Bottom + 10; $d = @($res.Tiles)[$i]
        $tx = [int][math]::Floor(($w + 8) * $i / 4); $tl.Left = $x0 + $tx; $tw = [int][math]::Floor(($w + 8) * ($i + 1) / 4) - $tx - 8
        if ($tl.Width -ne $tw) { $tl.Width = $tw; $tl.Invalidate() }
        if ($d) { $tl.Tag.Cap.Text = [string]$d.Cap; $tl.Tag.Val.Text = [string]$d.Val; $tl.Tag.Val.ForeColor = Get-WrInk ([string]$d.Ink) }
    }
    $y = $script:WrTiles[0].Bottom + 10
    $hasMap = [bool]($res.Map)
    $pnlWrMap.Tag = $res.Map
    $pnlWrMap.Visible = $hasMap
    if ($hasMap) { $pnlWrMap.Top = $y; $pnlWrMap.Width = $w; $pnlWrMap.Invalidate(); $y = $pnlWrMap.Bottom + 10 }
    $pnlWrAdvice.Top = $y
    $lblWrAdvice.Text = [string]$res.Advice
    # 12.15 rc3 : texte entier : largeur bornee a la partie visible de la page (Get-WrLineWidth), hauteur sans plafond (la page
    # defile) ; avant : 788 px fixes, bord droit cache a la taille minimale, et 200 px au plus
    $ah = [math]::Max(20, [int]$lblWrAdvice.GetPreferredSize((New-Object System.Drawing.Size($aw, 0))).Height)
    $lblWrAdvice.Size = New-Object System.Drawing.Size($aw, $ah); $pnlWrAdvice.Size = New-Object System.Drawing.Size(($aw + 24), ($ah + 20))
    $y = $pnlWrAdvice.Bottom + 12
    $btnWrPrimary.Text = [string]$res.Primary.Text
    $glyph = if ([string]$res.Primary.Act -eq 'next') { 'Save' } else { 'Refresh' }
    Set-Btn $btnWrPrimary $glyph 'primary'
    foreach ($c in @($btnWrPrimary, $btnWrDetail, $btnWrExport, $btnWrLib)) { $c.Top = $y }
    # Page etroite : 15 px de moins au plus sur les trois autres boutons, pour que le texte du premier tienne sur une ligne
    $k = [int][math]::Min(15, [math]::Ceiling((812 - $w) / 3)); $btnWrDetail.Width = 160 - $k; $btnWrExport.Width = 180 - $k; $btnWrLib.Width = 160 - $k
    $btnWrPrimary.Width = [math]::Max(200, [math]::Min(260, $w - $btnWrDetail.Width - $btnWrExport.Width - $btnWrLib.Width - 30))
    $btnWrDetail.Left = $btnWrPrimary.Right + 10; $btnWrExport.Left = $btnWrDetail.Right + 10; $btnWrLib.Left = [math]::Max($btnWrExport.Right + 10, $x0 + $w - $btnWrLib.Width)
    $btnWrDetail.Enabled = $hasMap; $btnWrExport.Enabled = $true   # rc10 : le journal s enregistre toujours
    $lblWrFoot.Top = $btnWrPrimary.Bottom + 8; $lblWrFoot.Width = $w
    $lblWrFoot.Height = $(if ($w -lt 812) { [math]::Max(20, [int]$lblWrFoot.GetPreferredSize((New-Object System.Drawing.Size($w, 0))).Height) } else { 20 })
    $lblWrFoot.Visible = $hasMap
}

function Invoke-WrMapPaint($g, $map, [int]$w) {
    # Carte des pistes : deux rangees (tete 0, tete 1), une case par cylindre (80 au moins ; au-dela, les cases se
    # resserrent), a la couleur de l etat de la piste (Get-CheckTrackMap, 170) ; piste absente du controle : case claire ;
    # graduations et legende. $g : Graphics du panneau, $w : sa largeur. rc10 : piste illisible (contenu different de
    # l image, ou piste sans flux), rouge fonce. 12.15 rc3 (etape 12g) : piste du flux prepare au contenu non verifie, violet ;
    # sa legende seulement quand la carte en a une
    $nc = 80
    if ($map) { foreach ($k in @($map.Keys)) { $c = [int](([string]$k -split '\.')[0]); if ($c + 1 -gt $nc) { $nc = $c + 1 } } }
    $x0 = 66.0; $x1 = [double]$w - 16; $cw = ($x1 - $x0) / $nc
    $col = @{ ok = $script:Theme.Ok; rew = [System.Drawing.Color]::FromArgb(140, 200, 160); watch = $script:Theme.Warn; weak = $script:Theme.Danger; bad = [System.Drawing.Color]::FromArgb(120, 16, 16); nocmp = [System.Drawing.Color]::FromArgb(112, 88, 168); skip = [System.Drawing.Color]::FromArgb(170, 178, 192); none = [System.Drawing.Color]::FromArgb(232, 236, 242) }
    $f = New-Object System.Drawing.Font('Segoe UI', 8.25)
    $ink = New-Object System.Drawing.SolidBrush($script:Theme.Muted)
    try {
        foreach ($h in 0, 1) {
            $y = 30 + 26 * $h
            $g.DrawString(((T 'Tête {0}') -f "$h"), $f, $ink, [single]12, [single]($y + 3))
            for ($c = 0; $c -lt $nc; $c++) {
                $st = if ($map -and $map.ContainsKey("$c.$h")) { [string]$map["$c.$h"] } else { 'none' }
                if (-not $col.ContainsKey($st)) { $st = 'none' }
                $b = New-Object System.Drawing.SolidBrush($col[$st])
                $g.FillRectangle($b, [single]($x0 + $c * $cw), [single]$y, [single][math]::Max(1.0, $cw - 1.5), [single]20)
                $b.Dispose()
            }
        }
        foreach ($c in @(0, 20, 40, 60, ($nc - 1))) { $g.DrawString("$c", $f, $ink, [single]($x0 + $c * $cw - 2), [single]80) }
        $lx = 66
        $lgs = @(@('ok', (T 'saine')), @('rew', (T 'réécrite, puis saine')), @('watch', (T 'à surveiller')), @('weak', (T 'faible')), @('bad', (T 'illisible')), @('skip', (T 'non jugée')))
        if ($map -and @($map.Values) -ccontains 'nocmp') { $lgs += , @('nocmp', (T 'contenu non vérifié')) }
        foreach ($lg in $lgs) {
            $b = New-Object System.Drawing.SolidBrush($col[$lg[0]]); $g.FillRectangle($b, $lx, 102, 12, 12); $b.Dispose()
            $g.DrawString([string]$lg[1], $f, $ink, [single]($lx + 16), [single]100)
            $lx += 22 + [int]$g.MeasureString([string]$lg[1], $f).Width
        }
    } finally { $f.Dispose(); $ink.Dispose() }
}

function Invoke-WrBannerPaint($g, [string]$kind, [int]$w, [int]$h) {
    # Bandeau de l ecran de fin : fond et bord a la couleur du verdict, pictogramme (coche, ou point d exclamation cercle)
    $good = (@('ok', 'done') -contains $kind)
    $warn = ($kind -eq 'watch')
    $edge = if ($good) { $script:Theme.Ok } elseif ($warn) { $script:Theme.Warn } else { $script:Theme.Danger }
    $back = if ($good) { [System.Drawing.Color]::FromArgb(236, 247, 240) } elseif ($warn) { [System.Drawing.Color]::FromArgb(253, 244, 228) } else { [System.Drawing.Color]::FromArgb(252, 236, 230) }
    $b = New-Object System.Drawing.SolidBrush($back); $g.FillRectangle($b, 0, 0, $w, $h); $b.Dispose()
    $p = New-Object System.Drawing.Pen($edge, [single]2); $g.DrawRectangle($p, 1, 1, ($w - 3), ($h - 3))
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    if ($good) {
        $p.Width = 4
        $g.DrawLines($p, [System.Drawing.Point[]]@((New-Object System.Drawing.Point(24, 44)), (New-Object System.Drawing.Point(38, 58)), (New-Object System.Drawing.Point(64, 28))))
    } else {
        $p.Width = 3; $g.DrawEllipse($p, 20, 20, 44, 44)
        $p.Width = 4; $g.DrawLine($p, 42, 30, 42, 46)
        $bb = New-Object System.Drawing.SolidBrush($edge); $g.FillEllipse($bb, 39, 51, 6, 6); $bb.Dispose()
    }
    $p.Dispose()
}
