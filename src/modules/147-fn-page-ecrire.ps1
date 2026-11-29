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
    Set-WrMode ([string]$script:WrMode) -NoRefresh
    Update-PrecompForImage $sel.Path
    $tabWr.Text = Get-WrTitle $sel
    Show-Tab $tabWr
    Update-NavRail
    Update-WrPage
}

function Set-WrMode([string]$mode, [switch]$NoRefresh) {
    # Carte choisie : « Rapide » ('fast') et « Soignee » ('slow') : prereglage de la Bibliotheque sur l image de la page
    # (Set-WritePreset -Quiet : memes reglages qu au lancement, qui le rejoue avec son journal) ; « Sur mesure » ('custom') :
    # reglages de l onglet Ecriture gardes tels quels, image de la page posee dans l onglet s il en a une autre
    if (@('fast', 'slow', 'custom') -notcontains $mode) { return }
    $script:WrMode = $mode
    $s = $script:WrSel
    if ($s) {
        if ($mode -eq 'custom') {
            if ([string]$txtWFile.Text -cne [string]$s.Path) { $txtWFile.Text = $s.Path; $script:PresetSource = $s.Source }
        } else { Set-WritePreset $mode $s.Path $s.Source -Quiet }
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

function Get-WrModeMinutes([string]$mode) {
    # Duree estimee d une facon d ecrire, en minutes entieres (arrondi au-dessus), d apres le poids des commandes de la
    # barre d avancement (Get-GwCmdUnits, 110 : couts par piste releves en secondes) : commandes que l ecriture lancerait,
    # sur les pistes de l image (160 si elles ne se lisent pas). Rapide : effacement haute frequence (double densite),
    # ecriture des deux tetes avec la verification de gw. Soignee : prechauffage s il est demande, effacement, une ecriture
    # par tete (sans la verification de gw quand la verification du contenu la remplace, Get-WriteContentPlan), relecture
    # du controle (3 tours) ; ni les reecritures ni la mesure de la disquette. Sur mesure, image absente : $null
    $img = [string]$txtWFile.Text; $fmt = [string]$cmbWFmt.Text
    if (@('fast', 'slow') -notcontains $mode -or -not $img) { return $null }
    $n = 160
    try { $set = Get-ImageTrackSet $img; if ($null -ne $set -and $set.Count -gt 0) { $n = $set.Count } } catch { }
    $hd = $false; try { $hd = [bool](Test-ImageHighDensity $img $fmt) } catch { }
    $u = { param($a, [int]$k) [double](Get-GwCmdUnits ([string[]]$a) $k).Units }
    $pre = if ($hd) { @('--pre-erase') } else { @() }
    $sec = 0.0
    if (-not $hd) { $sec += & $u @('erase') $n }
    if ($mode -eq 'fast') { $sec += & $u (@('write') + $pre) $n }
    else {
        $by = $false
        try {
            $opts = @('write') + @(Get-CommonArgs) + @(Get-WriteFormatArgs)
            $by = [bool](Get-WriteContentPlan $img $true @{ Post = $true; Blocker = (Get-WriteCheckBlocker $img $fmt) } (Get-EraseMode $hd) '' $opts).On
        } catch { $by = $false }
        $nv = if ($by) { @('--no-verify') } else { @() }
        $h = [int][math]::Ceiling($n / 2)
        $sec += 2 * (& $u (@('write') + $pre + $nv) $h)
        $sec += 2 * (& $u @('read', '--revs=3') $h)
        if ($chkWWarm -and $chkWWarm.Checked -and $numWWarmMin) { $sec += 60.0 * [double]$numWWarmMin.Value }
    }
    return [int][math]::Ceiling($sec / 60.0)
}

function Get-WrPlanLines($p, [string]$mode) {
    # Lignes de « Ce qui va se passer » : refus seul (encre d erreur) ; sinon un segment du plan par ligne (majuscule, point
    # final ; segment critique a l encre d avertissement), la calibration automatique de la Bibliotheque en tete
    # (Get-WrCalibNote), et le remplacement du contenu de la disquette en dernier. @( @{ T ; Ink } )
    $out = [System.Collections.Generic.List[object]]::new()
    $cap = { param($s) $s = ([string]$s).Trim(); if ($s.Length -gt 0) { $s = $s.Substring(0, 1).ToUpper() + $s.Substring(1) }; if ($s -and -not $s.EndsWith('.')) { $s += '.' }; $s }
    if (-not $p) { return @() }
    if ($p.Refuse) { $out.Add(@{ T = [string]$p.Refuse; Ink = 'err' }); return @($out) }
    $cn = Get-WrCalibNote $mode
    if ($cn) { $out.Add(@{ T = (& $cap $cn); Ink = 'warn' }) }
    foreach ($s in @($p.Segs)) { if ($s -and [string]$s.T) { $out.Add(@{ T = (& $cap ([string]$s.T)); Ink = $(if ($s.Crit) { 'warn' } else { 'text' }) }) } }
    $out.Add(@{ T = (T 'Tout ce que contient la disquette sera remplacé.'); Ink = 'text' })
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
    $script:WriteProgLast = $null; $script:LibOpLast = $null
    $script:WrRun = @{ Start = (Get-Date); Mode = [string]$script:WrMode; Sel = $s; Last = $script:LastCheck; Done = $false; Drive = [string]$cmbDrive.Text; Target = [string](Get-TargetDrive); Text0 = [string]$lblWCal.Text }
    $script:WrView = 'run'
    Update-WrPage
    Start-UnattendedWrite
    Start-LibWrite ([string]$script:WrMode) $s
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
    if ($script:WrView -eq 'run' -and $tabs.SelectedTab -eq $tabWr) { Update-WrRunView }
    if ($script:OpOverride -and [string]$script:OpOverride.Kind -eq 'library') { return }
    if ($script:WriteProg -or -not (Test-OpIdle)) { return }
    $r.Done = $true
    $res = Get-WrResult $r
    if (-not $res) {
        $script:WrView = 'form'
        $lo = $script:LibOpLast
        $script:WrNote = if ($lo -and $lo.Refused) { (T 'Écriture refusée : voir « Ce qui va se passer » et le journal.') } else { (T "Rien n'a été écrit : voir le journal.") }
        Update-WrPage
        return
    }
    $script:WrResult = $res
    $script:WrView = 'result'
    Update-WrPage
}

function Format-WrDuration([TimeSpan]$d) {
    # « 5 min 48 s », « 48 s », « 1 h 02 min »
    $s = [int][math]::Floor($d.TotalSeconds)
    if ($s -lt 60) { return ((T '{0} s') -f "$s") }
    if ($s -lt 3600) { return ((T '{0} min {1} s') -f "$([int][math]::Floor($s / 60))", ('{0:00}' -f ($s % 60))) }
    return ((T '{0} h {1} min') -f "$([int][math]::Floor($s / 3600))", ('{0:00}' -f ([int][math]::Floor(($s % 3600) / 60))))
}

function Get-WrScoreWord([int]$lvl) {
    # Qualite de lecture d un score moyen (niveaux de Get-AlLevel, 190), accordee a « qualite »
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

function Get-WrResult($run) {
    # Ecran de fin d une ecriture lancee de la page : @{ Kind ('ok', 'watch', 'redo', 'stop', 'fail', 'done') ; Title ;
    # Text ; Tiles (quatre @{ Cap ; Val ; Ink }) ; Map (cle de piste -> etat, controle seulement) ; Advice ; Primary
    # (@{ Text ; Act : 'next', 'again' }) ; Next (fiche du disque suivant) }. $null quand rien n a ete ecrit (refus, calibration
    # annulee, image introuvable) : la page revient aux choix. Controle de toutes les pistes : son verdict
    # ($script:LastCheck pose pendant l ecriture : niveau 0 reussie, 2 a verifier, 3 a refaire, erreur de gw a refaire) ;
    # sans controle : verdict de gw seul (fin de la barre de l onglet, $script:WriteProgLast : terminee ou interrompue)
    $lo = $script:LibOpLast
    if (-not $lo -or $lo.Refused -or (-not $lo.Written -and -not $lo.Stopped)) { return $null }
    $s = $run.Sel
    $dur = Format-WrDuration ((Get-Date) - [datetime]$run.Start)
    $chk = if ($script:LastCheck -and -not [object]::ReferenceEquals($script:LastCheck, $run.Last)) { $script:LastCheck } else { $null }
    $who = Get-DriveLabel ([string]$run.Drive)
    $what = (T '« {0} »') -f "$($s.Title)"
    if ([int]$s.DiskNo -gt 0 -and [int]$s.DiskTot -gt 0) { $what += ((T ', disque {0} sur {1}') -f "$($s.DiskNo)", "$($s.DiskTot)") }
    elseif ([int]$s.DiskNo -gt 0) { $what += ((T ', disque {0}') -f "$($s.DiskNo)") }
    $by = if ($run.Target) { (T '{0}, écrit par le lecteur {1} pour le lecteur {2}') -f "$what", "$who", (Get-DriveLabel ([string]$run.Target)) } else { (T '{0}, écrit par le lecteur {1}') -f "$what", "$who" }
    $r = @{ Kind = ''; Title = ''; Text = ''; Tiles = @(); Map = $null; Advice = ''; Primary = $null; Next = $null }
    if ($lo.Stopped -and -not $chk) {
        $r.Kind = 'stop'; $r.Title = (T 'Écriture arrêtée')
        $r.Text = (T "{0} : l'écriture a été arrêtée, la disquette n'est peut-être pas entièrement écrite.") -f "$by"
        $r.Tiles = @(@{ Cap = (T 'Contrôle'); Val = (T 'non fait'); Ink = 'muted' }, @{ Cap = (T 'Vérification'); Val = (T 'incomplète'); Ink = 'muted' }, @{ Cap = (T 'Pistes réécrites'); Val = '0'; Ink = 'text' }, @{ Cap = (T 'Durée'); Val = $dur; Ink = 'text' })
        $r.Advice = (T 'Pour écrire la disquette entière, relancez l''écriture.')
        $r.Primary = @{ Text = (T 'RÉÉCRIRE LA DISQUETTE'); Act = 'again' }
        return $r
    }
    if ($chk) {
        $n = [int]$chk.Measured; $ok = [int]$chk.Healthy
        $lvl = [int]$chk.Level
        if ($chk.GwError) { $lvl = 3 }
        $r.Kind = if ($lvl -le 0) { 'ok' } elseif ($lvl -ge 3) { 'redo' } else { 'watch' }
        $r.Title = switch ($r.Kind) { 'ok' { (T 'Écriture réussie') } 'watch' { (T 'Écriture à vérifier') } default { (T 'Écriture à refaire') } }
        $r.Text = (T '{0}. Contrôle : {1}.') -f "$by", "$($chk.Short)"
        $q = if ($null -ne $chk.Score) { '{0} · {1}' -f "$($chk.Score)", (Get-WrScoreWord ([int]$chk.ScoreLvl)) } else { (T 'non mesurée') }
        $r.Tiles = @(@{ Cap = (T 'Pistes saines'); Val = ((T '{0} sur {1}') -f "$ok", "$n"); Ink = $(if ($ok -ge $n -and $n -gt 0) { 'ok' } else { 'err' }) },
                     @{ Cap = (T 'Qualité de lecture'); Val = $q; Ink = 'text' },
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
            if ($r.Kind -eq 'redo' -and $ok -gt 0 -and $ok -lt $n -and -not $chk.GwError) { $r.Advice += "`n" + ((T 'Les {0} autres pistes sont saines : la disquette peut servir à un essai, pas à une copie de conservation.') -f "$ok") }
            $r.Primary = @{ Text = (T 'RÉESSAYER, AUTRE DISQUETTE'); Act = 'again' }
        }
        return $r
    }
    $wp = $script:WriteProgLast
    $good = [bool]($wp -and $wp.Ok -and -not $lo.Stopped)
    $r.Kind = if ($good) { 'done' } else { 'fail' }
    $r.Title = if ($good) { (T 'Écriture terminée') } else { (T 'Écriture interrompue') }
    $r.Text = if ($good) { (T '{0}. Écriture rapide : chaque piste vérifiée par gw.') -f "$by" } else { (T "{0}. L'écriture n'est pas allée à son terme : voir le journal.") -f "$by" }
    $r.Tiles = @(@{ Cap = (T 'Contrôle'); Val = (T 'non demandé'); Ink = 'muted' },
                 @{ Cap = (T 'Vérification gw'); Val = $(if ($good) { (T 'réussie') } else { (T 'en échec') }); Ink = $(if ($good) { 'ok' } else { 'err' }) },
                 @{ Cap = (T 'Pistes réécrites'); Val = '0'; Ink = 'text' },
                 @{ Cap = (T 'Durée'); Val = $dur; Ink = 'text' })
    $r.Advice = if ($good) { (T "La qualité de lecture n'a pas été mesurée : choisissez « Soignée » pour un contrôle de toutes les pistes.") } else { (T "Que faire ? Relancez l'écriture, ou prenez une autre disquette.") }
    $r.Primary = @{ Text = $(if ($good) { (T 'ÉCRIRE UNE AUTRE DISQUETTE') } else { (T 'RÉESSAYER, AUTRE DISQUETTE') }); Act = 'again' }
    if ($good) { $nx = Get-WrNextDisk $run; if ($nx) { $r.Next = $nx; $r.Primary = @{ Text = ((T 'ÉCRIRE LE DISQUE {0}') -f "$([int]$s.DiskNo + 1)"); Act = 'next' } } }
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
    switch ($ink) { 'ok' { return $script:Theme.Ok } 'err' { return $script:Theme.Danger } 'warn' { return $script:Theme.WarnInk } 'muted' { return $script:Theme.Muted } default { return [System.Drawing.Color]::FromArgb(40, 46, 58) } }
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

function Update-WrFormView {
    # Vue des choix : listes, ligne du lecteur, cartes (choisie, durees), « Ce qui va se passer », bouton et consigne
    Update-WrDrives
    $dl = Get-WrDriveLine
    $lblWrLine.Text = [string]$dl.Text; $lblWrLine.ForeColor = Get-WrInk ([string]$dl.Ink)
    $tip.SetToolTip($lblWrLine, [string]$dl.Text)
    foreach ($cd in @($script:WrCards)) {
        $m = [string]$cd.Tag.Mode
        if ($cd.Tag.Dur) {
            $mn = Get-WrModeMinutes $m
            $cd.Tag.Dur.Text = if ($null -ne $mn) { (T 'Environ {0} min') -f "$mn" } else { (T 'Durée selon vos choix') }
        }
        $sel = ($m -ceq [string]$script:WrMode)
        if ([bool]$cd.Tag.On -ne $sel) { $cd.Tag.On = $sel; $cd.BackColor = $(if ($sel) { [System.Drawing.Color]::FromArgb(234, 241, 251) } else { [System.Drawing.Color]::White }); $cd.Invalidate() }
    }
    $p = $null
    try { $p = Get-WritePlanCached } catch { $p = @{ Refuse = ((T "Calcul de « Ce qui va se passer » impossible : {0}") -f "$($_.Exception.Message)"); Segs = @() } }
    $lines = @(Get-WrPlanLines $p ([string]$script:WrMode))
    $max = $script:WrPlanLabels.Count
    for ($i = 0; $i -lt $max; $i++) {
        $l = $script:WrPlanLabels[$i]
        if ($i -lt $lines.Count) {
            $t = [string]$lines[$i].T
            if ($i -eq $max - 1 -and $lines.Count -gt $max) { $t = (T "… et {0} autre(s) point(s) : voir la ligne « Ce qui va se passer » de l'onglet Écriture.") -f "$($lines.Count - $max + 1)" }
            $l.Text = [string][char]0x2713 + '  ' + $t; $l.ForeColor = Get-WrInk ([string]$lines[$i].Ink); $l.Visible = $true
            $tip.SetToolTip($l, $t)
        } elseif ($l.Visible) { $l.Visible = $false }
    }
    $n = [math]::Min($lines.Count, $max)
    $pnlWr3.Height = 30 + 18 * [math]::Max(1, $n) + 6
    $y = $pnlWr3.Bottom + 12
    foreach ($c in @($btnWrGo, $btnWrCancel, $lblWrHint)) { $c.Top = $y }
    $ok = [bool]($p -and -not $p.Refuse -and -not ($script:GwProc -and -not $script:GwProc.HasExited))
    Set-PrimaryEnabled $btnWrGo $ok 'Save'
    $hd = $false; try { $hd = [bool](Test-ImageHighDensity ([string]$txtWFile.Text) ([string]$cmbWFmt.Text)) } catch { }
    if ($script:WrNote) { $lblWrHint.Text = [string]$script:WrNote; $lblWrHint.ForeColor = $script:Theme.WarnInk }
    else {
        $lblWrHint.Text = if ($hd) { (T 'Insérez une disquette haute densité dans le lecteur, protection en écriture levée.') } else { (T 'Insérez une disquette double densité dans le lecteur, protection en écriture levée.') }
        $lblWrHint.ForeColor = $script:Theme.Muted
    }
}

function Update-WrRunView {
    # Vue de l ecriture en cours : texte et barre de l onglet Ecriture (ecriture, calibration, mesure, controle), duree
    # ecoulee, bouton « Arreter » actif comme celui de la barre du bas. L onglet Ecriture n est pas affiche : la
    # visibilite de ses controles ne se lit pas (toujours fausse) ; texte repris des qu il change apres le lancement
    # (Run.Text0 : texte d avant), barre montree pendant l ecriture ou une calibration (WriteProg, Cal)
    $r = $script:WrRun
    $t0 = if ($r) { [string]$r.Text0 } else { '' }
    $t = if ([string]$lblWCal.Text -and [string]$lblWCal.Text -cne $t0) { [string]$lblWCal.Text } else { (T "Préparation de l'écriture…") }
    if ($lblWrRunText.Text -cne $t) { $lblWrRunText.Text = $t }
    $pv = [bool]($script:WriteProg -or $script:Cal)
    if ($pbWrRun.Visible -ne $pv) { $pbWrRun.Visible = $pv }
    if ($pv) { $x = [math]::Max($pbWrRun.Minimum, [math]::Min($pbWrRun.Maximum, [int]$pbWCal.Value)); if ($pbWrRun.Value -ne $x) { $pbWrRun.Value = $x } }
    if ($r) { $e = (T 'Écoulé : {0}') -f (Format-WrDuration ((Get-Date) - [datetime]$r.Start)); if ($lblWrRunTime.Text -cne $e) { $lblWrRunTime.Text = $e } }
    $on = [bool]$btnStop.Enabled
    if ($btnWrStop.Enabled -ne $on) { $btnWrStop.Enabled = $on }
}

function Show-WrResultView($res) {
    # Ecran de fin (Get-WrResult) : bandeau a la couleur du verdict, quatre cases, carte des pistes (controle seulement),
    # conseil, boutons ; positions recalculees (sans carte, le conseil et les boutons remontent)
    if (-not $res) { return }
    $pnlWrBanner.Tag = [string]$res.Kind
    $lblWrResTitle.Text = [string]$res.Title
    $lblWrResTitle.ForeColor = switch ([string]$res.Kind) { 'ok' { $script:Theme.Ok } 'done' { $script:Theme.Ok } 'watch' { $script:Theme.WarnInk } default { $script:Theme.Danger } }
    $lblWrResText.Text = [string]$res.Text
    $tip.SetToolTip($lblWrResText, [string]$res.Text)
    $pnlWrBanner.Invalidate()
    for ($i = 0; $i -lt 4; $i++) {
        $tl = $script:WrTiles[$i]; $d = @($res.Tiles)[$i]
        if ($d) { $tl.Tag.Cap.Text = [string]$d.Cap; $tl.Tag.Val.Text = [string]$d.Val; $tl.Tag.Val.ForeColor = Get-WrInk ([string]$d.Ink) }
    }
    $y = $script:WrTiles[0].Bottom + 10
    $hasMap = [bool]($res.Map)
    $pnlWrMap.Tag = $res.Map
    $pnlWrMap.Visible = $hasMap
    if ($hasMap) { $pnlWrMap.Top = $y; $pnlWrMap.Invalidate(); $y = $pnlWrMap.Bottom + 10 }
    $pnlWrAdvice.Top = $y
    $lblWrAdvice.Text = [string]$res.Advice
    $ah = $lblWrAdvice.GetPreferredSize((New-Object System.Drawing.Size($lblWrAdvice.Width, 0))).Height
    $lblWrAdvice.Height = [math]::Max(20, [math]::Min(64, $ah)); $pnlWrAdvice.Height = $lblWrAdvice.Height + 20
    $y = $pnlWrAdvice.Bottom + 12
    $btnWrPrimary.Text = [string]$res.Primary.Text
    $glyph = if ([string]$res.Primary.Act -eq 'next') { 'Save' } else { 'Refresh' }
    Set-Btn $btnWrPrimary $glyph 'primary'
    foreach ($c in @($btnWrPrimary, $btnWrDetail, $btnWrExport, $btnWrLib)) { $c.Top = $y }
    $btnWrDetail.Enabled = $hasMap; $btnWrExport.Enabled = $hasMap
    $lblWrFoot.Top = $btnWrPrimary.Bottom + 8
    $lblWrFoot.Visible = $hasMap
}

function Invoke-WrMapPaint($g, $map, [int]$w) {
    # Carte des pistes : deux rangees (tete 0, tete 1), une case par cylindre (80 au moins ; au-dela, les cases se
    # resserrent), a la couleur de l etat de la piste (Get-CheckTrackMap, 170) ; piste absente du controle : case claire ;
    # graduations et legende. $g : Graphics du panneau, $w : sa largeur
    $nc = 80
    if ($map) { foreach ($k in @($map.Keys)) { $c = [int](([string]$k -split '\.')[0]); if ($c + 1 -gt $nc) { $nc = $c + 1 } } }
    $x0 = 66.0; $x1 = [double]$w - 16; $cw = ($x1 - $x0) / $nc
    $col = @{ ok = $script:Theme.Ok; rew = [System.Drawing.Color]::FromArgb(140, 200, 160); watch = $script:Theme.Warn; weak = $script:Theme.Danger; skip = [System.Drawing.Color]::FromArgb(170, 178, 192); none = [System.Drawing.Color]::FromArgb(232, 236, 242) }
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
        foreach ($lg in @(@('ok', (T 'saine')), @('rew', (T 'réécrite, puis saine')), @('watch', (T 'à surveiller')), @('weak', (T 'faible')), @('skip', (T 'non jugée')))) {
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
